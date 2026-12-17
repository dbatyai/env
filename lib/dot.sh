#!/bin/sh
# Dotfile helper operations, invoked as: sh lib/dot.sh <op> args...
#
# Set DRY_RUN=1 to print actions instead of performing them.

set -eu

usage() {
	cat >&2 <<EOF
Usage: $0 <op> args...

Ops:
  link    <src> <dest>          symlink dest -> abs(src), backing up dest to dest~
  install <src> <dest> [mode]   copy src to dest with parent dirs, backing up dest
  append  <file> <line>         append line to file unless already present
  fetch   <url> <dest>          download url to dest, creating parent dirs
  font    <url> <dir>           download a .tar.xz font archive, extract into dir, refresh font cache
  prune   <repo> <dir[:depth]>...
                                remove broken symlinks under dirs pointing into repo
  unbackup <dir[:depth]>...     interactively remove *~ backups under dirs
  pick                          ask per stdin line on /dev/tty, print accepted ones

Environment:
  DRY_RUN=1                     print actions without performing them
EOF
	exit 2
}

# Print an action; return non-zero (skip it) under DRY_RUN.
act() {
	if [ -n "${DRY_RUN:-}" ]; then
		echo "would: $*"
		return 1
	fi
	return 0
}

strip_slash() {
	s=$1
	while [ "${#s}" -gt 1 ] && [ "${s%/}" != "$s" ]; do
		s=${s%/}
	done
	printf '%s\n' "$s"
}

# Print the numeric ':<depth>' suffix of a <dir[:depth]> argument, or nothing.
arg_depth() {
	case $1 in
	*:*)
		d=${1##*:}
		case $d in
		'' | *[!0-9]*) ;;
		*) printf '%s
' "$d" ;;
		esac
		;;
	esac
}

# Print a <dir[:depth]> argument with a valid ':<depth>' suffix stripped.
arg_dir() {
	d=$(arg_depth "$1")
	if [ -n "$d" ]; then
		printf '%s
' "${1%:*}"
	else
		printf '%s
' "$1"
	fi
}

# Symlink <dest> -> absolute path of <src>, backing up a non-link dest to dest~.
dot_link() {
	[ $# -eq 2 ] || usage
	src=$(strip_slash "$1")
	dest=$(strip_slash "$2")
	if [ ! -e "$src" ]; then
		echo "link: source does not exist: $src" >&2
		exit 1
	fi
	abs=$(readlink -f "$src")
	if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$abs" ]; then
		return 0
	fi
	if [ -e "$dest" ] && [ ! -L "$dest" ]; then
		if act "backup '$dest' -> '$dest~'"; then
			mv -fT "$dest" "$dest~"
			echo "backup '$dest' -> '$dest~'"
		fi
	fi
	if act "link '$dest' -> '$abs'"; then
		mkdir -p "$(dirname "$dest")"
		ln -sfnT "$abs" "$dest"
		echo "link '$dest' -> '$abs'"
	fi
}

# Copy <src> to <dest>, backing up dest to dest~; apply [mode] or keep src mode.
dot_install() {
	case $# in 2 | 3) ;; *) usage ;; esac
	src=$1
	dest=$2
	mode=${3:-}
	if [ ! -f "$src" ]; then
		echo "install: source does not exist: $src" >&2
		exit 1
	fi
	if [ -f "$dest" ] && cmp -s "$src" "$dest"; then
		return 0
	fi
	if act "install '$src' -> '$dest'${mode:+ (mode $mode)}"; then
		mkdir -p "$(dirname "$dest")"
		cp -T --backup=simple --suffix='~' --preserve=mode "$src" "$dest"
		[ -z "$mode" ] || chmod "$mode" "$dest"
		echo "install '$src' -> '$dest'${mode:+ (mode $mode)}"
	fi
}

# Append <line> to <file> unless an exact full-line match exists.
dot_append() {
	[ $# -eq 2 ] || usage
	file=$1
	line=$2
	if [ -f "$file" ] && grep -Fqx -- "$line" "$file"; then
		return 0
	fi
	if act "append '$line' >> '$file'"; then
		mkdir -p "$(dirname "$file")"
		printf '%s\n' "$line" >>"$file"
		echo "append '$line' >> '$file'"
	fi
}

# Download <url> to <dest> via a temp file in the same dir.
dot_fetch() {
	[ $# -eq 2 ] || usage
	url=$1
	dest=$2
	act "fetch '$url' -> '$dest'" || return 0
	dir=$(dirname "$dest")
	mkdir -p "$dir"
	tmp=$(mktemp "$dir/.dot-fetch.XXXXXX")
	trap 'rm -f "$tmp"' EXIT INT TERM
	curl -fL -o "$tmp" "$url"
	mv -fT "$tmp" "$dest"
	trap - EXIT INT TERM
	echo "fetch '$url' -> '$dest'"
}

# Download a .tar.xz font archive from <url> and replace <dir> with its contents.
# <dir>/.source records the url; an unchanged url skips the download.
dot_font() {
	[ $# -eq 2 ] || usage
	url=$1
	dir=$(strip_slash "$2")
	if [ -f "$dir/.source" ] && [ "$(cat "$dir/.source")" = "$url" ]; then
		return 0
	fi
	act "font '$url' -> '$dir'" || return 0
	parent=$(dirname "$dir")
	mkdir -p "$parent"
	tmp=$(mktemp -d "$parent/.dot-font.XXXXXX")
	trap 'rm -rf "$tmp"' EXIT INT TERM
	curl -fL -o "$tmp/archive.tar.xz" "$url"
	mkdir "$tmp/out"
	tar -xJf "$tmp/archive.tar.xz" -C "$tmp/out"
	printf '%s\n' "$url" >"$tmp/out/.source"
	rm -rf "$dir"
	mv -T "$tmp/out" "$dir"
	rm -rf "$tmp"
	trap - EXIT INT TERM
	fc-cache -f "$parent"
	echo "font '$url' -> '$dir'"
}

# Remove broken symlinks under each <dir[:depth]> whose target lies inside <repo>.
dot_prune() {
	[ $# -ge 2 ] || usage
	repo=$(readlink -f "$(strip_slash "$1")")
	shift
	for arg in "$@"; do
		dir=$(arg_dir "$arg")
		depth=$(arg_depth "$arg")
		[ -d "$dir" ] || continue
		find "$dir" ${depth:+-maxdepth "$depth"} -xtype l -print |
			while IFS= read -r l; do
				t=$(readlink "$l")
				case $t in
				"$repo" | "$repo"/*)
					if act "remove '$l' -> '$t'"; then
						rm -f "$l"
						echo "remove '$l' -> '$t'"
					fi
					;;
				esac
			done
	done
}

# Interactively remove '*~' backups (files, links, dirs) under each <dir[:depth]>.
dot_unbackup() {
	[ $# -ge 1 ] || usage
	if ! (: </dev/tty) 2>/dev/null; then
		echo "unbackup: /dev/tty not readable, cannot prompt" >&2
		exit 1
	fi
	for arg in "$@"; do
		dir=$(arg_dir "$arg")
		depth=$(arg_depth "$arg")
		[ -d "$dir" ] || continue
		find "$dir" ${depth:+-maxdepth "$depth"} -name '*~' -print -prune |
			while IFS= read -r b; do
				printf "remove '%s'? [y/N] " "$b" >/dev/tty
				ans=
				read -r ans </dev/tty || :
				case $ans in
				y | Y)
					act "remove '$b'" || continue
					rm -rf "$b"
					;;
				esac
			done
	done
}

# Read candidates from stdin, ask for each on /dev/tty, print the accepted ones.
dot_pick() {
	[ $# -eq 0 ] || usage
	if ! (: </dev/tty) 2>/dev/null; then
		echo "pick: /dev/tty not readable, cannot prompt" >&2
		exit 1
	fi
	while IFS= read -r name; do
		[ -n "$name" ] || continue
		printf "install '%s'? [y/N] " "$name" >/dev/tty
		ans=
		read -r ans </dev/tty || :
		case $ans in
		y | Y) printf '%s\n' "$name" ;;
		esac
	done
}

[ $# -ge 1 ] || usage
op=$1
shift

case $op in
link) dot_link "$@" ;;
install) dot_install "$@" ;;
append) dot_append "$@" ;;
fetch) dot_fetch "$@" ;;
font) dot_font "$@" ;;
prune) dot_prune "$@" ;;
unbackup) dot_unbackup "$@" ;;
pick) dot_pick "$@" ;;
*) usage ;;
esac
