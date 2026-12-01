# Arch Linux fragment, included by the Makefile when DISTRO=arch.

# --needed skips already installed packages; pacman still asks to confirm.
PKG_INSTALL := $(SUDO) pacman -S --needed

.PHONY: pacman yay

pacman: /etc/pacman.conf ## pacman config (arch)

/etc/pacman.conf: etc/pacman.conf | sudo
	$(Q) $(SUDO) $(DOT) install $< $@

yay: $(STAMPS)/yay /usr/bin/yay ## install yay pacman wrapper (arch)

$(STAMPS)/yay: | $(STAMPS)
	$(Q) $(DOT) link config/yay.json $(XDG_CONFIG_HOME)/yay/config.json
	$(Q) $(RUN) touch $@

# makepkg elevates itself via sudo for -si; left interactive to confirm deps.
/usr/bin/yay:
	$(Q) $(RUN) rm -rf /tmp/yay
	$(Q) $(RUN) git clone https://aur.archlinux.org/yay /tmp/yay
	$(Q) $(RUN) cd /tmp/yay && $(RUN) makepkg -sircC
