# 01 — Arch base install

**Roadmap phase:** [Phase 1](../roadmap.md#phase-1--arch-base-install)
**Status:** done — installed on the Dell Latitude 5300; `bash verify.sh` passes all BASE acceptance checks

The base install is **archinstall in silent mode**: a committed config JSON holds everything that is fixed (D-54), and a small wrapper fills in the disk layout and the identity, then runs `archinstall --config … --creds … --silent` (D-55).

## Files

| File | Role |
| --- | --- |
| [`common/archinstall/config.json`](../../common/archinstall/config.json) | Everything fixed by decisions: kernel, bootloader, zram, network, locale, NTP, default hostname/timezone |
| [`common/scripts/base.sh`](../../common/scripts/base.sh) | Prompts disk, username, password, hostname, timezone; generates the disk layout + credentials; validates with `--dry-run`; shows a summary; runs archinstall |
| [`common/scripts/verify-base.sh`](../../common/scripts/verify-base.sh) | Runs the BASE acceptance checks on the installed system: PASS/FAIL per check, exits non-zero on failure |
| [`install.sh`](../../install.sh) | Entry point — on the live ISO it runs `base.sh` |
| [`verify.sh`](../../verify.sh) | Entry point — on the installed system it runs `verify-base.sh` |

## Fixed configuration

`common/archinstall/config.json` (archinstall's `user_configuration.json` key names):

| Key | Value | Decision |
| --- | --- | --- |
| `kernels` | `["linux"]` | D-33 |
| `bootloader_config` | `Systemd-boot`, `uki: false`, `removable: false` | D-29 — plain BLS loader entries, no UKI |
| `swap` | zram enabled, `zstd` | D-32 — no swap partition, no hibernation |
| `network_config` | `type: nm` | D-08 — NetworkManager + `wpa_supplicant` |
| `locale_config` | `kb_layout: us`, `sys_lang: en_US.UTF-8`, `sys_enc: UTF-8`, `console_font: default8x16` | D-12, D-45 |
| `ntp` | `true` — enables `systemd-timesyncd` | D-45 |
| `hostname`, `timezone` | defaults `arch`, `UTC`; overridden by the wrapper | D-34, D-55 |
| `packages` | `["openssh"]` — OpenSSH client tools (`ssh-keygen`); `sshd` not enabled (D-82) | BASE-5 |
| `services` | empty — nothing beyond archinstall's own enabled services | BASE-5 |

What is **not** in the committed file, and why:

- **`disk_config`** — depends on the disk (size → root partition length), so the wrapper generates it (below).
- **users / credentials** — go into a temporary `--creds` file (plaintext `!password`, chmod 600, deleted on exit). No root password is given, so root stays locked (D-57); the single user has `sudo: true`.
- **`profile_config` / `app_config`** — no desktop profile and no extra apps (audio, Bluetooth, printing, firewall, fonts): those are Phase 3+.
- **`mirror_config`** — left at the ISO's mirrorlist.

## Generated disk layout (wrapper)

`manual_partitioning` on the selected disk with `wipe: true` (GPT, full disk, D-56, D-58):

| Partition | FS | Flags | Mount | Size |
| --- | --- | --- | --- | --- |
| 1 | `fat32` | `boot`, `esp` | `/boot` | 1 GiB (1024 MiB), starts at 1 MiB |
| 2 | `ext4` | — | `/` | rest of the disk, aligned down to 1 MiB, last MiB left for the backup GPT header |

Sizes are computed from `lsblk -bdnro SIZE`; a disk too small for an 8 GiB root is rejected.

## What archinstall ends up with

Packages (archinstall's own base set plus what the config triggers): `base`, `sudo`, `linux-firmware`, `mkinitcpio`, `linux`, device microcode (`intel-ucode` — picked automatically from the CPU vendor), `efibootmgr` (systemd-boot), `networkmanager`, `wpa_supplicant`, `zram-generator`, `openssh` (from `config.json` packages, D-82).

Enabled: `NetworkManager.service`, `systemd-zram-setup@zram0.service`, `systemd-timesyncd`, `fstrim.timer`. Written: `systemd-boot` via `bootctl install` with loader entries, `/etc/systemd/zram-generator.conf` (`zstd`, kernel param `zswap.enabled=0`), `/etc/locale.conf`, `vconsole.conf` keymap `us`, `fstab` via `genfstab`, `/etc/sudoers.d/00_<user>`.

There is no `common/dependencies/base.txt`: the Phase 1 package set is expressed by `config.json` plus archinstall's built-in base set.

## Procedure (on the live ISO)

1. Boot the official Arch ISO in **UEFI** mode; confirm with `test -d /sys/firmware/efi && echo UEFI`.
2. Connect the network: `iwctl station wlan0 connect <SSID>` (or wired). archinstall needs it.
3. Get the repo onto the live environment, e.g. `git clone <repo> && cd my-arch-linux` (install `git` with `pacman -Sy --needed git` if the ISO lacks it, or copy the checkout from a USB stick).
4. Optionally run the live-environment inventory checks and record them in [inventory.md](../hardware/dell-latitude-5300/inventory.md).
5. `bash install.sh` (or `bash common/scripts/base.sh`) — answer the five prompts, confirm by typing the disk path, wait for archinstall.
6. `reboot`.

The wrapper runs `archinstall … --silent --dry-run` first as a non-destructive preflight of the generated JSON (archinstall exits non-zero on schema errors).

## Verification (BASE acceptance)

After reboot, on the installed system, run the check script (non-destructive; prints PASS/FAIL per criterion, exits non-zero on failure; prompts once for sudo, needs the network for the ping):

```bash
bash verify.sh                   # runs common/scripts/verify-base.sh
# or: bash common/scripts/verify-base.sh
```

The same checks by hand, if you want to see the raw output:

- `lsblk -f` and `findmnt /boot /` — GPT, FAT32 ESP at `/boot`, ext4 at `/`.
- `bootctl status`, `cat /proc/cmdline` — systemd-boot, `root=PARTUUID=…`, `zswap.enabled=0`, no `resume=`.
- `free -h` and `lsblk` — zram swap, no swap partition.
- `localectl status` / `cat /etc/vconsole.conf` — keymap `us`; `cat /etc/locale.conf` — `LANG=en_US.UTF-8`.
- `timedatectl` — `System clock synchronized: yes`, service `systemd-timesyncd`.
- `ping archlinux.org`, `sudo -v`, `systemctl is-enabled NetworkManager`.
- `sudo passwd -S root` — locked (`L`).

## Outcome

Phase 1 is done — installed on the Dell Latitude 5300 and verified with `bash verify.sh` (all BASE checks PASS, 2026-12-28). Two verify-script fixes came out of the first run:

- **Disk swap check** — `lsblk` reports the active zram device with `FSTYPE=swap` and `swapon` lists `/dev/zram0`, so the check now looks only at real partitions (`TYPE=part`) and `swapon` entries that are not `zram`. `swapon --show` shows only `/dev/zram0`.
- **systemd-boot check** — the ESP at `/boot` is mounted root-only, so `bootctl is-installed` fails as a normal user; the script now prompts for sudo once before this check and runs `sudo -n bootctl is-installed`.
