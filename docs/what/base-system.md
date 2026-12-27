# Base system

**Status:** options open — bootloader, filesystem, encryption, swap and kernel are open decisions (O-01…O-05)
**Applies to:** hardware-agnostic core (CPU microcode and firmware are device-specific)

## Purpose

The base Arch Linux installation everything else is built on — the state of the machine after Phase 1 of the roadmap: a bootable, minimal Arch system.

## Requirements

| ID | Requirement |
| --- | --- |
| BASE-1 | Arch Linux is installed fresh from the official Arch ISO. Arch is the only OS on the machine (no dual boot, D-01). |
| BASE-2 | The system boots in UEFI mode with a GPT partition layout. (UEFI assumed; confirmed by the device inventory.) |
| BASE-3 | A single regular user with `sudo` privileges; root is not used daily. Username, hostname, timezone are placeholders (`<user>`, `<host>`, `<timezone>`) until O-11. |
| BASE-4 | Console and desktop keyboard layout `us` (D-12). Locale `en_US.UTF-8` (proposed, P-10). |
| BASE-5 | Essential packages only: `base`, a kernel, `linux-firmware`, `networkmanager`, `sudo`, bootloader, and device-specific microcode. Exact list lives in the dependency manifest when written. |
| BASE-6 | System clock synchronized via `systemd-timesyncd` (proposed, P-10). |
| BASE-7 | After Phase 1 the machine reaches a TTY login prompt with working keyboard, network (`ping`) and `sudo` — before any graphical software is added. |
| BASE-8 | The install is documented so it can be repeated identically on a new machine. |

## Decisions to make (open)

### Bootloader — O-01

| Option | Notes |
| --- | --- |
| systemd-boot | Native UEFI, simple text config, no extra tooling; natural fit for a single-OS machine. |
| GRUB | More features, familiar; mainly useful for multi-OS (not needed here). |

### Root filesystem — O-02

| Option | Notes |
| --- | --- |
| ext4 | Simple, mature, easy recovery. |
| btrfs | Subvolumes + snapshots (good for pre-upgrade rollbacks), compression; more setup. |

### Encryption — O-03

| Option | Notes |
| --- | --- |
| LUKS2 full-disk encryption | Protects data at rest; passphrase asked by bootloader/initramfs before greetd (LOGIN-10). |
| No encryption | Simplest; no at-rest protection. |

Fingerprint cannot unlock LUKS at early boot; PAM fingerprint later applies only to login/lock/sudo.

### Swap / hibernation — O-04

| Option | Notes |
| --- | --- |
| zram | RAM compression; no disk space; no hibernation. |
| swapfile | Hibernation possible (needs kernel/initramfs support); space on root fs. |
| swap partition | Traditional; hibernation possible. |

Also decides whether hibernation is in scope (IDLE-9).

### Kernel — O-05

| Option | Notes |
| --- | --- |
| linux | Latest stable; default candidate. |
| linux-lts | Older, conservative; safer against regressions. |

## Target partition layout (once decided)

UEFI/GPT, roughly:

- EFI System Partition (FAT32, ~1 GiB)
- Root partition — chosen filesystem, rest of the disk

Exact sizes, mount points and commands are HOW (Phase 1).

## Boot flow

Bootloader (→ LUKS unlock if enabled) → kernel + initramfs → systemd → TTY (Phase 1) → greetd (once [login.md](login.md) is implemented).

## Out of scope

- Dual boot, Secure Boot, custom kernels/initramfs — not in v1.
- Swap tuning and hibernation until O-04 decides.

## Acceptance

- Cold boot reaches TTY login without errors; login succeeds; `ping` works; `timedatectl` shows synchronized time; `sudo` works; keymap is `us`.
- Once the login phase is done, cold boot lands on the greeter instead of the TTY.
