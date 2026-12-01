# Debian/Ubuntu fragment, included by the Makefile when DISTRO=debian.

# apt-get has a stable CLI (unlike apt); asks to confirm like pacman and skips installed packages.
PKG_INSTALL := $(SUDO) apt-get install
