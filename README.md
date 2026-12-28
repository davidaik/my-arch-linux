# my-arch-linux

A reproducible **Arch Linux + Hyprland + Quickshell** setup for a laptop — everything from the base install to a fully custom desktop shell, kept in one repo.

Current device: **Dell Latitude 5300 (touchscreen)**. The setup is layered so another machine can be added without touching the common parts.

> **Status:** Phase 1 (Arch base install), Phase 2 (hardware enablement) and Phase 3 (system services) are done — installed and verified on the Dell Latitude 5300. Phase 4 (Hyprland session) is implemented — scripts, stow packages and docs are in the repo, verification on the Dell pending. The rest of the desktop (greeter, shell, power management) is specified and planned — see [docs/roadmap.md](docs/roadmap.md).

## Install

Do this on the machine you are setting up, from the official Arch Linux ISO.

**Before you boot:** in the BIOS, make sure **UEFI boot mode** and **Bluetooth** are enabled (Bluetooth does not enumerate on the Dell with it off — D-62), and Secure Boot is off.

```bash
# 1. Boot the Arch ISO in UEFI mode, confirm with:
test -d /sys/firmware/efi && echo UEFI

# 2. Connect to the network (iwctl for Wi-Fi), confirm with:
iwctl
station list
station wlan0 get-networks
station wlan0 connect <SSID>
exit
ping -c 1 archlinux.org

# 3. Get the repo on the live system
pacman -Sy --needed git
git clone https://github.com/davidaik/my-arch-linux.git my-arch-linux
cd my-arch-linux

# 4. Run the installer — it prompts for disk, username, password, hostname, timezone
bash install.sh

# 5. Reboot and log in at the TTY
reboot

# 6. Connect to the network on the installed system (NetworkManager)
nmcli device wifi list
nmcli device wifi connect "<SSID>" --ask
ping -c 1 archlinux.org

# 7. On the installed system, get the repo again (clone or copy from USB) and verify
#    Phase 1 — PASS/FAIL per check, prompts once for sudo, needs network for the ping
sudo pacman -S --needed git
git clone https://github.com/davidaik/my-arch-linux.git my-arch-linux
cd my-arch-linux
bash verify.sh
```

**Warning:** the installer wipes the whole target disk. Phase 1 installs a minimal Arch system: GPT with a 1 GiB ESP at `/boot` and an ext4 root, systemd-boot, zram swap, no encryption, NetworkManager, `en_US.UTF-8`, keymap `us`, NTP.

The full walkthrough — BIOS prep, network setup, verification commands, device-specific quirks — is in the **[install guide](docs/install.md)**.

## What's in the repo

| Path | What it is |
| --- | --- |
| `install.sh` | Entry point — run this to install a machine |
| `verify.sh` | Check an installed machine against the roadmap requirements (Phase 1 base, Phase 2 device hardware, Phase 3 system services, Phase 4 Hyprland session) |
| `common/` | What every machine gets: `archinstall/` config, `config/` (GNU stow packages), `dependencies/` (package lists), `scripts/` (setup scripts) |
| `hardware/<device>/` | Device overlay — only what a specific machine needs beyond `common/` (current: `dell-latitude-5300/`) |
| `docs/` | Everything about the project — install guide, spec, decisions, roadmap, implementation notes, device facts |

New here? Start with the [install guide](docs/install.md) to build a machine, or [docs/what/README.md](docs/what/README.md) to see what it is meant to become.

## Documentation

| Document | Contents |
| --- | --- |
| [docs/install.md](docs/install.md) | Step-by-step install and verification |
| [docs/what/](docs/what/README.md) | The WHAT spec — what the system contains and how it must behave, per subsystem |
| [docs/what/design-system.md](docs/what/design-system.md) | Design system — visual tokens and rules for every UI surface |
| [docs/what/decisions.md](docs/what/decisions.md) | Decision register — every choice with an ID |
| [docs/roadmap.md](docs/roadmap.md) | Phased build order from the Arch ISO to a finished desktop |
| [docs/how/](docs/how/README.md) | Implementation notes per roadmap phase |
| [docs/hardware/](docs/hardware/README.md) | Per-device facts, requirements, inventory |
| [docs/reference/](docs/reference/README.md) | External projects used as reference only (e.g. dots-hyprland) |

## Working on the repo

Conventions — stow packages, script rules, dependency lists, the WHAT/HOW workflow — are in [docs/what/deployment.md](docs/what/deployment.md). In short: prose lives in `docs/`, everything applied to a machine lives in `common/` or `hardware/`; scripts are stored non-executable and run as `bash <script>.sh`.
