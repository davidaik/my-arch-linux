# my-arch-linux

A reproducible **Arch Linux + Hyprland + Quickshell** setup for a laptop — everything from the base install to a fully custom desktop shell, kept in one repo.

Current device: **Dell Latitude 5300 (touchscreen)**. The setup is layered so another machine can be added without touching the common parts.

> **Status:** Phase 1 (Arch base install) works today. The desktop (Hyprland, greeter, shell, power management) is specified and planned — see [docs/roadmap.md](docs/roadmap.md).

## Install

Do this on the machine you are setting up, from the official Arch Linux ISO.

```bash
# 1. Boot the Arch ISO in UEFI mode and connect to the network (iwctl for Wi-Fi)

# 2. Get the repo on the live system
pacman -Sy --needed git
git clone <repo-url> my-arch-linux
cd my-arch-linux

# 3. Run the installer — it prompts for disk, username, password, hostname, timezone
bash install.sh

# 4. Reboot and log in at the TTY
reboot
```

**Warning:** the installer wipes the whole target disk. Phase 1 installs a minimal Arch system: GPT with a 1 GiB ESP at `/boot` and an ext4 root, systemd-boot, zram swap, no encryption, NetworkManager, `en_US.UTF-8`, keymap `us`, NTP.

The full walkthrough — BIOS prep, network setup, verification commands, device-specific quirks — is in the **[install guide](docs/install.md)**.

## What's in the repo

| Path | What it is |
| --- | --- |
| `install.sh` | Entry point — run this to install a machine |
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
