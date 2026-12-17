# env

Prerequisites: `make`, `git`, `curl`.

## Supported distros

Arch and Debian, detected from `ID` in `/etc/os-release`.

## Setup

```sh
make help                 # list targets
make cli                  # minimal setup: CLI packages + configs
make desktop              # desktop setup (pulls in cli)
make packages-cli         # packages or configs on their own:
make config-cli           #   packages-cli, config-cli,
make packages-desktop     #   packages-desktop, config-desktop
make config-desktop
make fonts                # Nerd fonts in ~/.local/share/fonts (part of desktop)
make packages-optional    # extra packages, asks per package
```

- `V=1` shows executed commands; `DRY_RUN=1` prints actions and commands instead of running them.
- `SUDO=` runs without sudo (e.g. already root).
- Link groups are tracked by stamp files in `.stamps/`; re-run with `make -B <target>` or `make clean`.

## Optional targets

| Target | Purpose |
|---|---|
| `opencode` | opencode config |
| `nano` | nano config |
| `network` | systemd-networkd config in `/etc` |
| `polkit` | polkit rules in `/etc` |
| `zram` | zram swap (udev rule, module, fstab) |
| `grub` | install `/etc/default/grub` |
| `nvidia` / `intel` | graphics-specific sway environment |
| `pacman` | `/etc/pacman.conf` (Arch only) |
| `yay` | build yay from AUR and link its config (Arch only) |
| `clean-links` | remove broken links pointing into this repo |
| `clean-backups` | interactively remove `*~` backups |

## Package manifest

`packages.conf` lists packages in `[group]` sections (`cli`, `desktop`, `optional`). Each entry is a
default (Arch) name, optionally followed by `:` and comma-separated `distro=name` overrides; an empty name skips the
package on that distro. `#` starts a comment.

```
[cli]
fd:            debian=fd-find
bluetui:       debian=
```
