# Install guide

How to build a machine from the official Arch ISO using this repo — the step-by-step, commands-first counterpart to [roadmap.md](roadmap.md).

**Status:** Phase 1 (Arch base install) is implemented and verified on the Dell Latitude 5300 (`bash verify.sh` all PASS). Later phases are documented in the roadmap but their scripts do not exist yet; this guide grows as each one lands.

## What you need

- A machine to install on (UEFI, x86-64).
- A USB stick with the official **Arch Linux ISO** — [archlinux.org/download](https://archlinux.org/download/), written with `dd` or Ventoy.
- This repo on the live system — either cloned over the network during the install, or copied to a second USB stick.
- The device's own notes under [`docs/hardware/<device>/`](hardware/README.md) for machine-specific prep and quirks. Current device: [Dell Latitude 5300](hardware/dell-latitude-5300/README.md).

> **Anything on the target disk will be destroyed.** The Phase 1 installer wipes the whole disk.

## Before you boot

Do this on the device, before starting the installation:

- **BIOS:** UEFI boot mode, **Bluetooth enabled** (on the Dell it does not enumerate with Bluetooth off — D-62), and no boot-order entry for the old OS that you care about.
- **Secure Boot:** not required by this setup; leave it disabled unless the ISO boots with it on.
- Read the device's *Known points of attention* in `docs/hardware/<device>/README.md`.

## Phase 1 — Arch base install

### 1. Boot the ISO in UEFI mode

At the firmware boot menu, pick the UEFI entry for the USB stick. In the live shell, confirm:

```bash
test -d /sys/firmware/efi && echo UEFI
```

### 2. Connect the network

archinstall needs internet for packages.

```bash
iwctl
station list
station wlan0 get-networks
station wlan0 connect <SSID>
exit
ping -c 1 archlinux.org
```

Use the wired interface instead if you have one (it works automatically).

### 3. Get the repo

```bash
pacman -Sy --needed git
git clone https://github.com/davidaik/my-arch-linux.git my-arch-linux
cd my-arch-linux
```

No network yet, or no git? Copy this repo from a USB stick instead and `cd` into it.

Optional: run the machine checks available from the live environment and record them in the device's `inventory.md` — see the checks column in `docs/hardware/<device>/inventory.md`.

### 4. Run the base installer

```bash
bash install.sh
```

It asks only for:

| Prompt | Notes |
| --- | --- |
| Target disk | A whole disk like `/dev/nvme0n1` — **wiped** |
| Username | `sudo` user; root stays locked |
| Password | Entered twice, not echoed |
| Hostname | Default `arch` |
| Timezone | Default `UTC`, e.g. `Asia/Kolkata` |

Then it generates the layout (GPT, 1 GiB FAT32 ESP at `/boot`, ext4 root at `/`), validates the config with `archinstall --dry-run`, prints a summary and asks you to type the disk path to confirm. Everything else — kernel `linux`, systemd-boot, zram swap, no encryption, NetworkManager, `en_US.UTF-8`, keymap `us`, NTP — is fixed by [`common/archinstall/config.json`](../common/archinstall/config.json) (D-29…D-33, D-45, D-54…D-58).

### 5. Reboot and verify

```bash
reboot
```

Log in at the TTY as the user you created. The installed system uses NetworkManager and has no Wi-Fi profile yet, so connect first:

```bash
nmcli device wifi list
nmcli device wifi connect "<SSID>" --ask
ping -c 1 archlinux.org
```

The repo was only on the live ISO, so get it back onto the installed system (clone it again over the network, or copy it from a USB stick), then run the verification script:

```bash
sudo pacman -S --needed git
git clone https://github.com/davidaik/my-arch-linux.git my-arch-linux
cd my-arch-linux
bash verify.sh
```

`verify.sh` runs `common/scripts/verify-base.sh` — non-destructive, prints PASS/FAIL for every BASE check and exits non-zero if anything fails. It checks UEFI boot, the FAT32 ESP at `/boot`, ext4 root, zram-only swap, systemd-boot, kernel cmdline (`root=PARTUUID=`, no `resume=`), essential packages, locale `en_US.UTF-8`, keymap `us`, NTP sync, NetworkManager, `ping archlinux.org`, the `wheel` group, `sudo`, and that root is locked. It prompts once for your password (sudo checks) and needs the network for the ping.

To inspect a check by hand, the equivalent commands are:

```bash
lsblk -f && findmnt /boot /                 # FAT32 ESP at /boot, ext4 at /
bootctl status && cat /proc/cmdline         # systemd-boot; no resume=
free -h                                     # zram swap, no swap partition
localectl status && cat /etc/locale.conf    # keymap us, en_US.UTF-8
timedatectl                                 # clock synchronized
ping -c 3 archlinux.org && sudo -v          # network + sudo
sudo passwd -S root                         # root locked (L)
```

All checks passing means Phase 1 is done — the BASE acceptance criteria in [base-system.md](what/base-system.md) are met.

## After Phase 1

Later phases are not scripted yet. Their order, scope and acceptance criteria are in [roadmap.md](roadmap.md):

| Phase | What it adds |
| --- | --- |
| 2 — [Hardware enablement](how/02-hardware.md) | Device drivers, firmware, microcode, suspend and Fn keys on the Dell |
| 3 — System services | NetworkManager, BlueZ, PipeWire/WirePlumber, polkit, portals |
| 4 — Hyprland session | Hyprland config, monitors, keybinds, screenshots |
| 5 — Greeter & login | greetd + Quickshell greeter |
| 6–8 — Shell | Quickshell bar, launcher, notifications, OSD, control center, dock |
| 9 — Power, idle & lock | Charge threshold service, hypridle, hyprlock |
| 10 — Packaging | Reproducible packaging of everything above |

## Where to look next

- Something failed? Each phase has a HOW note with the reasoning and the commands — start with [`docs/how/01-base-install.md`](how/01-base-install.md) for Phase 1.
- Want to know *why* a choice was made? Every requirement has a decision ID — see [decisions.md](what/decisions.md).
- Using a different machine? Read [`docs/hardware/README.md`](hardware/README.md) and add its folder before installing.
