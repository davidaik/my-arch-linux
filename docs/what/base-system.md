# Base system

**Status:** decided — systemd-boot, ext4, no encryption, zram only, `linux` kernel (D-29…D-33); identity chosen at install (D-34); locale `en_US.UTF-8` and `systemd-timesyncd` (D-45)
**Applies to:** common core (CPU microcode and firmware are device-specific)

## Purpose

The base Arch Linux installation everything else is built on — the state of the machine after Phase 1 of the roadmap: a bootable, minimal Arch system.

## Requirements

| ID | Requirement |
| --- | --- |
| BASE-1 | Arch Linux is installed fresh from the official Arch ISO. Arch is the only OS on the machine (no dual boot, D-01). |
| BASE-2 | The system boots in UEFI mode with a GPT partition layout: an EFI System Partition (FAT32) and an ext4 root partition (D-30). |
| BASE-3 | A single regular user with `sudo` privileges; root is locked (no root password, D-57). Username, hostname and timezone are chosen interactively during the install (D-34) — hostname defaults to `arch` and timezone to `UTC` (D-55) — and recorded in the install run, not fixed in the repo. |
| BASE-4 | Console and desktop keyboard layout `us` (D-12). Locale `en_US.UTF-8` (D-45). |
| BASE-5 | Essential packages only: `base`, the `linux` kernel (D-33), `linux-firmware`, `networkmanager`, `sudo`, `systemd-boot`, `openssh` (for `ssh-keygen`; `sshd` is not enabled — D-82), and device-specific microcode. Exact list lives in the dependency manifest when written. |
| BASE-6 | System clock synchronized via `systemd-timesyncd` (D-45). |
| BASE-7 | After Phase 1 the machine reaches a TTY login prompt with working keyboard, network (`ping`) and `sudo` — before any graphical software is added. |
| BASE-8 | The install is documented so it can be repeated identically on a new machine: Phase 1 uses **archinstall** with a config JSON committed in the repo (`common/archinstall/config.json`) driven by a wrapper script (`common/scripts/base.sh`) that prompts only disk, username, password, hostname and timezone (D-34, D-54, D-55); Phase 1 supports full-disk install only (D-56). |
| BASE-9 | No disk encryption: the root filesystem is plain ext4, unlocked automatically by the bootloader (D-31). |
| BASE-10 | Swap is zram only (compressed RAM); no disk swap partition/file, so hibernation is not supported (D-32, IDLE-9). |

## Decided install choices

| Choice | Decision | Notes |
| --- | --- | --- |
| Bootloader | **systemd-boot** (D-29) | Single-OS UEFI; kernels and loader entries in the ESP |
| Root filesystem | **ext4** (D-30) | ESP (FAT32) + ext4 root, rest of the disk |
| Encryption | **None** (D-31) | No LUKS; boot goes straight to the kernel and greetd (LOGIN-10 does not apply) |
| Swap | **zram only** (D-32) | No hibernation (IDLE-9) |
| Kernel | **linux** (D-33) | `linux-firmware` alongside |
| Identity | **Chosen during the install** (D-34, D-55) | Username, hostname (default `arch`), timezone (default `UTC`) prompted at install time |
| Root account | **Locked, sudo user only** (D-57) | No root password; the created user has sudo |
| Locale / clock | **en_US.UTF-8 + systemd-timesyncd** (D-45) | Keyboard layout `us` (D-12) |
| Install flow | **Wrapper script + archinstall config** (D-54, D-55) | Prompts only disk, username, password, hostname, timezone; everything else fixed in `common/archinstall/config.json`; runs `archinstall --config … --creds … --silent` |
| Storage modes | **Full disk only** (D-56) | Installs into free space deferred |
| Partition layout | **1 GiB ESP at `/boot` + ext4 root** (D-58) | GPT; no swap partition (zram only, D-32) |

## Partition layout

UEFI/GPT (D-58):

- EFI System Partition (FAT32, 1 GiB) — mounted at `/boot`, holds systemd-boot and kernels
- Root partition — ext4, remaining space, mounted at `/`

No swap partition (zram only, D-32). Exact commands are HOW (Phase 1, `docs/how/01-base-install.md`).

## Boot flow

UEFI → systemd-boot → kernel + initramfs → systemd → TTY (Phase 1) → greetd (once [login.md](login.md) is implemented).

There is no early-boot decryption step (D-31).

## Out of scope

- Dual boot, Secure Boot, custom kernels/initramfs — not in v1.
- Hibernation, disk swap, LUKS, btrfs snapshots — not in v1 (D-31, D-32).

## Acceptance

- Cold boot reaches TTY login without errors; login succeeds; `ping` works; `timedatectl` shows synchronized time; `sudo` works; keymap is `us`.
- `lsblk` shows ESP (FAT32) + ext4 root and no swap partition; `swapon --show` shows zram.
- Once the login phase is done, cold boot lands on the greeter instead of the TTY.
