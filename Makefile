# Recipes run quietly; use V=1 to echo commands.
XDG_CONFIG_HOME ?= $(HOME)/.config

# DRY_RUN is passed explicitly so it survives sudo's environment reset.
DOT := $(if $(DRY_RUN),env DRY_RUN=1 )sh lib/dot.sh
SUDO ?= sudo
STAMPS := .stamps
Q := $(if $(V),,@)

# Directories scanned by 'clean-links' for broken links into this repo.
# Optional ':<depth>' suffix limits search depth (passed through to 'dot prune').
PRUNE_DIRS := $(HOME):1 $(XDG_CONFIG_HOME)

# Directories scanned by 'clean-backups' for '*~' backups (same ':<depth>' syntax).
BACKUP_DIRS := $(PRUNE_DIRS) $(HOME)/.local:2

# Distro from ID in /etc/os-release; override with DISTRO=<id>.
ifeq ($(origin DISTRO),undefined)
DISTRO := $(shell . /etc/os-release 2>/dev/null; echo $$ID)
endif

# Prefix for commands run directly by recipes: prints them instead under DRY_RUN.
RUN := $(if $(DRY_RUN),echo would:)

PKGS := sh lib/pkgs.sh packages.conf $(DISTRO)

PLUG_URL := https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim

.PHONY: help config vars git nvim opencode sway alacritty nano \
	nvidia intel network polkit grub zram sudo clean \
	clean-links clean-backups packages-cli config-cli cli \
	packages-desktop config-desktop desktop packages-optional fonts fontconfig

# Distro fragment: defines PKG_INSTALL and distro-only targets.
-include distro/$(DISTRO).mk

# Fallback without a fragment: package targets fail instead of running package names.
PKG_INSTALL ?= sh -c 'echo "no package install command for DISTRO=$(DISTRO)" >&2; exit 1' --

help: ## print this help message
	$(Q) echo "Usage: make [V=1] TARGET..."
	$(Q) echo ""
	$(Q) echo "Available targets:"
	$(Q) awk '/^[[:alnum:]_.-]+:.*## / { \
		t = substr($$0, 1, index($$0, ":") - 1); \
		d = substr($$0, index($$0, "## ") + 3); \
		printf "  %-18s %s\n", t, d }' $(firstword $(MAKEFILE_LIST)) $(wildcard distro/$(DISTRO).mk)

$(STAMPS):
	$(Q) mkdir -p $@

sudo:
	$(Q) $(if $(SUDO),$(RUN) $(SUDO) -v)

# --- tiers ------------------------------------------------------------------

# Shell snippet: install the names in $$pkgs, skipping if empty.
pkg_install = [ -z "$$pkgs" ] || $(RUN) $(PKG_INSTALL) $$pkgs

packages-cli: ## install [cli] packages for $(DISTRO)
	$(Q) pkgs=$$($(PKGS) cli) || exit 1; $(pkg_install)

config-cli: config vars git nvim ## portable CLI configs

cli: packages-cli config-cli ## CLI packages and configs

packages-desktop: packages-cli ## install [desktop] packages
	$(Q) pkgs=$$($(PKGS) desktop) || exit 1; $(pkg_install)

config-desktop: config-cli fontconfig sway alacritty ## desktop configs

desktop: cli packages-desktop config-desktop fonts ## desktop packages, configs and fonts

packages-optional: ## interactively install [optional] packages
	$(Q) list=$$($(PKGS) optional) || exit 1; [ -n "$$list" ] || exit 0; \
		pkgs=$$(printf '%s\n' "$$list" | $(DOT) pick) || exit 1; $(pkg_install)

# --- config -----------------------------------------------------------------

config: $(STAMPS)/config $(XDG_CONFIG_HOME)/htop/htoprc ## common rc files in $HOME

$(STAMPS)/config: | $(STAMPS)
	$(Q) $(DOT) link config/bashrc $(HOME)/.bashrc
	$(Q) $(DOT) link config/profile $(HOME)/.profile
	$(Q) $(DOT) link config/inputrc $(XDG_CONFIG_HOME)/readline/inputrc
	$(Q) $(DOT) link config/screenrc $(XDG_CONFIG_HOME)/screen/screenrc
	$(Q) $(DOT) link config/tmux.conf $(XDG_CONFIG_HOME)/tmux/tmux.conf
	$(Q) $(RUN) touch $@

$(XDG_CONFIG_HOME)/htop/htoprc: config/htoprc
	$(Q) $(DOT) install $< $@

# --- vars -------------------------------------------------------------------

vars: $(STAMPS)/vars ## environment variables

$(STAMPS)/vars: | $(STAMPS)
	$(Q) $(DOT) link vars/00-xdg-init.conf $(XDG_CONFIG_HOME)/environment.d/00-xdg-init.conf
	$(Q) $(DOT) link vars/05-xdg-dirs.conf $(XDG_CONFIG_HOME)/environment.d/05-xdg-dirs.conf
	$(Q) $(DOT) link vars/mozilla.conf $(XDG_CONFIG_HOME)/environment.d/mozilla.conf
	$(Q) $(DOT) link vars/qt.conf $(XDG_CONFIG_HOME)/environment.d/qt.conf
	$(Q) $(DOT) link vars/pyenv.conf $(XDG_CONFIG_HOME)/environment.d/pyenv.conf
	$(Q) $(RUN) touch $@

# --- nano -------------------------------------------------------------------

nano: $(STAMPS)/nano ## nano config

$(STAMPS)/nano: | $(STAMPS)
	$(Q) $(DOT) link config/nanorc $(HOME)/.nanorc
	$(Q) $(RUN) touch $@

# --- git --------------------------------------------------------------------

git: $(STAMPS)/git $(XDG_CONFIG_HOME)/git/git-user ## git config and template

$(STAMPS)/git: | $(STAMPS)
	$(Q) $(DOT) link git/gitconfig $(XDG_CONFIG_HOME)/git/config
	$(Q) $(DOT) link git/git-template $(XDG_CONFIG_HOME)/git/git-template
	$(Q) $(DOT) link git/ctags-hook $(XDG_CONFIG_HOME)/git/ctags-hook
	$(Q) $(RUN) touch $@

$(XDG_CONFIG_HOME)/git/git-user:
	$(Q) $(RUN) XDG_CONFIG_HOME=$(XDG_CONFIG_HOME) sh git/git-user.sh

# --- opencode ---------------------------------------------------------------

opencode: $(STAMPS)/opencode ## opencode config

$(STAMPS)/opencode: | $(STAMPS)
	$(Q) $(DOT) link opencode/AGENTS.md $(XDG_CONFIG_HOME)/opencode/AGENTS.md
	$(Q) $(DOT) link opencode/opencode.jsonc $(XDG_CONFIG_HOME)/opencode/opencode.jsonc
	$(Q) $(DOT) link opencode/cli.json $(XDG_CONFIG_HOME)/opencode/cli.json
	$(Q) $(DOT) link opencode/skills/ $(XDG_CONFIG_HOME)/opencode/skills/
	$(Q) $(DOT) link opencode/agents/ $(XDG_CONFIG_HOME)/opencode/agents/
	$(Q) $(DOT) link opencode/plugins/ $(XDG_CONFIG_HOME)/opencode/plugins/
	$(Q) $(DOT) link opencode/opencode.conf $(XDG_CONFIG_HOME)/environment.d/opencode.conf
	$(Q) $(RUN) touch $@

# --- nvim -------------------------------------------------------------------

nvim: $(STAMPS)/nvim $(XDG_CONFIG_HOME)/nvim/autoload/plug.vim ## nvim config

$(STAMPS)/nvim: | $(STAMPS)
	$(Q) $(DOT) link nvim/init.lua $(XDG_CONFIG_HOME)/nvim/init.lua
	$(Q) $(DOT) link nvim/bindings.vim $(XDG_CONFIG_HOME)/nvim/bindings.vim
	$(Q) $(DOT) link nvim/color.vim $(XDG_CONFIG_HOME)/nvim/color.vim
	$(Q) $(DOT) link nvim/commands.vim $(XDG_CONFIG_HOME)/nvim/commands.vim
	$(Q) $(DOT) link nvim/options.vim $(XDG_CONFIG_HOME)/nvim/options.vim
	$(Q) $(DOT) link nvim/plugins.vim $(XDG_CONFIG_HOME)/nvim/plugins.vim
	$(Q) $(DOT) link nvim/statusline.vim $(XDG_CONFIG_HOME)/nvim/statusline.vim
	$(Q) $(DOT) link nvim/lua $(XDG_CONFIG_HOME)/nvim/lua
	$(Q) $(DOT) link nvim/colors $(XDG_CONFIG_HOME)/nvim/colors
	$(Q) $(DOT) link nvim/after $(XDG_CONFIG_HOME)/nvim/after
	$(Q) $(RUN) touch $@

$(XDG_CONFIG_HOME)/nvim/autoload/plug.vim:
	$(Q) $(DOT) fetch $(PLUG_URL) $@

# --- alacritty --------------------------------------------------------------

alacritty: $(STAMPS)/alacritty ## alacritty terminal config

$(STAMPS)/alacritty: | $(STAMPS)
	$(Q) $(DOT) link config/alacritty.toml $(XDG_CONFIG_HOME)/alacritty/alacritty.toml
	$(Q) $(RUN) touch $@

# --- fontconfig -------------------------------------------------------------

fontconfig: $(STAMPS)/fontconfig ## monospace fontconfig alias (Nerd fonts, DejaVu fallback)

$(STAMPS)/fontconfig: | $(STAMPS)
	$(Q) $(DOT) link config/fontconfig/50-monospace.conf $(XDG_CONFIG_HOME)/fontconfig/conf.d/50-monospace.conf
	$(Q) $(RUN) touch $@

# --- fonts ------------------------------------------------------------------
# Pulled in by 'desktop'; without them the fontconfig alias falls back to DejaVu Sans Mono.
# Bump NERD_FONT_VERSION to reinstall ('dot font' skips unchanged urls).

NERD_FONT_VERSION ?= v3.5.1
NERD_FONT_URL = https://github.com/ryanoasis/nerd-fonts/releases/download/$(NERD_FONT_VERSION)
FONT_DIR := $(HOME)/.local/share/fonts

fonts: ## Nerd fonts (patched DejaVu + symbols) in ~/.local/share/fonts
	$(Q) $(DOT) font $(NERD_FONT_URL)/DejaVuSansMono.tar.xz $(FONT_DIR)/nerd-dejavu
	$(Q) $(DOT) font $(NERD_FONT_URL)/NerdFontsSymbolsOnly.tar.xz $(FONT_DIR)/nerd-symbols

# --- sway -------------------------------------------------------------------

SWAY_FILES := \
	$(HOME)/.local/bin/i3status-run \
	$(XDG_CONFIG_HOME)/sway/config.d/output.conf \
	$(XDG_CONFIG_HOME)/sway/config.d/input.conf \
	$(HOME)/.desktop

sway: $(STAMPS)/sway $(SWAY_FILES) ## sway desktop config files

$(STAMPS)/sway: | $(STAMPS)
	$(Q) $(DOT) link sway/config $(XDG_CONFIG_HOME)/sway/config
	$(Q) $(DOT) link sway/swaylock $(XDG_CONFIG_HOME)/swaylock/config
	$(Q) $(DOT) link sway/swayidle $(XDG_CONFIG_HOME)/swayidle/config
	$(Q) $(DOT) link config/mako $(XDG_CONFIG_HOME)/mako/config
	$(Q) $(DOT) link i3status/i3status.conf $(XDG_CONFIG_HOME)/i3status/config
	$(Q) $(DOT) link sway/env/sway.conf $(XDG_CONFIG_HOME)/environment.d/sway.conf
	$(Q) $(RUN) mkdir -p $(XDG_CONFIG_HOME)/sway/quirks
	$(Q) $(RUN) touch $@

$(HOME)/.local/bin/i3status-run: i3status/i3status-run
	$(Q) $(DOT) install $< $@

$(XDG_CONFIG_HOME)/sway/config.d/output.conf: sway/output.conf
	$(Q) $(DOT) install $< $@

$(XDG_CONFIG_HOME)/sway/config.d/input.conf: sway/input.conf
	$(Q) $(DOT) install $< $@

$(HOME)/.desktop: sway/desktop
	$(Q) $(DOT) install $< $@

# --- graphics ---------------------------------------------------------------
# nvidia/intel share one stamp; GRAPHICS_SRC is a target-specific variable
# inherited by the stamp. Use 'make -B nvidia' / 'make -B intel' to switch.

nvidia: GRAPHICS_SRC := sway/env/nvidia.conf
nvidia: $(STAMPS)/graphics ## nvidia specific config

intel: GRAPHICS_SRC := sway/env/intel.conf
intel: $(STAMPS)/graphics ## intel specific config

$(STAMPS)/graphics: | $(STAMPS)
	$(Q) $(if $(GRAPHICS_SRC),,$(error use 'make nvidia' or 'make intel'))
	$(Q) $(DOT) link $(GRAPHICS_SRC) $(XDG_CONFIG_HOME)/environment.d/graphics.conf
	$(Q) $(RUN) touch $@

# --- /etc -------------------------------------------------------------------

network: /etc/systemd/network/wired.network /etc/systemd/network/wireless.network ## systemd-networkd config

polkit: /etc/polkit-1/rules.d/wheel.rules ## polkit rules

grub: /etc/default/grub ## install grub config

/etc/systemd/network/wired.network: etc/network/wired.network | sudo
	$(Q) $(SUDO) $(DOT) install $< $@

/etc/systemd/network/wireless.network: etc/network/wireless.network | sudo
	$(Q) $(SUDO) $(DOT) install $< $@

/etc/polkit-1/rules.d/wheel.rules: etc/polkit/wheel.rules | sudo
	$(Q) $(SUDO) $(DOT) install $< $@

/etc/default/grub: etc/grub | sudo
	$(Q) $(SUDO) $(DOT) install $< $@

# --- zram -------------------------------------------------------------------

zram: /etc/udev/rules.d/99-zram.rules | sudo ## zram config
	$(Q) $(SUDO) $(DOT) append /etc/modules-load.d/zram.conf "zram"
	$(Q) $(SUDO) $(DOT) append /etc/fstab "/dev/zram0 none swap sw,pri=100 0 0"
	$(Q) $(RUN) $(SUDO) modprobe zram && $(RUN) sleep 0.5 && $(RUN) $(SUDO) swapon -a # sleep lets udev initialize the device

/etc/udev/rules.d/99-zram.rules: | sudo
	$(Q) $(RUN) $(SUDO) sh etc/zram-rule.sh $@

# --- clean ------------------------------------------------------------------

clean: ## remove stamp files
	$(Q) rm -rf $(STAMPS)

clean-links: ## remove broken links pointing into this repo
	$(Q) $(DOT) prune $(CURDIR) $(PRUNE_DIRS)

clean-backups: ## interactively remove *~ backups
	$(Q) $(DOT) unbackup $(BACKUP_DIRS)
