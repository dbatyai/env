#!/bin/sh
# Resolve package names from a manifest, invoked as: sh lib/pkgs.sh <manifest> <distro> <group>
#
# Prints resolved names one per line in manifest order. No side effects.

set -eu

usage() {
	echo "Usage: $0 <manifest> <distro> <group>" >&2
	exit 2
}

fail() {
	echo "pkgs: $*" >&2
	exit 1
}

# Print <1> with leading and trailing whitespace removed.
trim() {
	t=$1
	t=${t#"${t%%[![:space:]]*}"}
	t=${t%"${t##*[![:space:]]}"}
	printf '%s' "$t"
}

# Succeed if <1> is a valid name: non-empty, no ':', ',', '=', '[', ']' or whitespace.
valid_name() {
	case $1 in
	'' | *[:,=[:space:]]* | *[][]*) return 1 ;;
	esac
	return 0
}

# Print the name of package <1> with overrides <2> (may be empty) for <distro>;
# print nothing if skipped. Return 1 if an override is malformed.
resolve_entry() {
	name=$1
	rest=$2
	result=$name
	while [ -n "$rest" ]; do
		case $rest in
		*,*)
			ov=${rest%%,*}
			rest=${rest#*,}
			[ -n "$rest" ] || return 1
			;;
		*)
			ov=$rest
			rest=
			;;
		esac
		case $ov in
		*=*) ;;
		*) return 1 ;;
		esac
		key=$(trim "${ov%%=*}")
		val=$(trim "${ov#*=}")
		valid_name "$key" || return 1
		[ -z "$val" ] || valid_name "$val" || return 1
		[ "$key" = "$distro" ] && result=$val
	done
	[ -z "$result" ] || printf '%s\n' "$result"
}

# Print the resolved names of <group> for <distro> from <manifest>.
resolve() {
	manifest=$1
	distro=$2
	group=$3
	lineno=0
	current=
	found=
	out=
	while IFS= read -r line || [ -n "$line" ]; do
		lineno=$((lineno + 1))
		line=$(trim "$line")
		case $line in
		'' | '#'*) continue ;;
		'['*']')
			current=$(trim "${line#[}")
			current=$(trim "${current%]}")
			valid_name "$current" || fail "$manifest:$lineno: invalid section: $line"
			[ "$current" != "$group" ] || found=1
			continue
			;;
		esac
		[ -n "$current" ] || fail "$manifest:$lineno: entry before any section: $line"
		case $line in
		*:*)
			pkg=$(trim "${line%%:*}")
			ovs=$(trim "${line#*:}")
			[ -n "$ovs" ] || fail "$manifest:$lineno: missing overrides after ':': $line"
			;;
		*)
			pkg=$line
			ovs=
			;;
		esac
		valid_name "$pkg" || fail "$manifest:$lineno: invalid package name: $line"
		name=$(resolve_entry "$pkg" "$ovs") || fail "$manifest:$lineno: malformed override: $line"
		if [ "$current" = "$group" ] && [ -n "$name" ]; then
			out="$out$name
"
		fi
	done <"$manifest"
	[ -n "$found" ] || fail "$manifest: unknown group: $group"
	printf '%s' "$out"
}

[ $# -eq 3 ] || usage
if [ ! -f "$1" ]; then
	echo "pkgs: manifest does not exist: $1" >&2
	exit 1
fi
resolve "$@"
