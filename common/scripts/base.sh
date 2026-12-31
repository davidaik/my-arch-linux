#!/usr/bin/env bash
# base.sh — Phase 1: Arch base install (D-54…D-58)
#
# Run on the official Arch ISO (UEFI mode, as root), from a checkout of this repo:
#   bash install.sh                 (entry point)
#   bash common/scripts/base.sh     (this script directly)
#
# Prompts only for: target disk, username, password, hostname, timezone.
# Everything else is fixed by common/archinstall/config.json (D-54).
# Full-disk install only — the selected disk is wiped (D-56).
# GPT: 1 GiB FAT32 ESP at /boot + ext4 root at / (D-58); no encryption (D-31);
# zram swap (D-32); linux kernel (D-33); systemd-boot (D-29); root locked,
# one sudo user (D-57).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CONFIG="${REPO_ROOT}/common/archinstall/config.json"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ ${EUID} -eq 0 ]] || die "run as root (on the Arch ISO: bash install.sh)"
[[ -d /sys/firmware/efi ]] || die "not booted in UEFI mode — boot the Arch ISO in UEFI mode (D-29)"
[[ -f "${CONFIG}" ]] || die "missing ${CONFIG} — run this from a checkout of the repo"
command -v archinstall >/dev/null || die "archinstall not found — is this the official Arch ISO?"
command -v python3 >/dev/null || die "python3 not found — is this the official Arch ISO?"

ping -c 1 -W 3 -q archlinux.org >/dev/null 2>&1 ||
    die "no network — connect first (e.g. iwctl), then re-run"

# --- Disk -------------------------------------------------------------------

echo "Available disks:"
lsblk -dn -o NAME,SIZE,MODEL,TYPE | awk '$NF == "disk" { printf "  /dev/%-10s %8s  %s\n", $1, $2, $3 }'
echo

disk=""
while true; do
    read -rp "Target disk (e.g. /dev/nvme0n1): " disk
    [[ -n "${disk}" ]] || continue
    [[ "${disk}" == /dev/* ]] || disk="/dev/${disk}"
    [[ -b "${disk}" ]] || { echo "  not a block device: ${disk}"; disk=""; continue; }
    [[ "$(lsblk -dnro TYPE "${disk}")" == "disk" ]] || { echo "  not a whole disk: ${disk}"; disk=""; continue; }
    if [[ -n "$(lsblk -rnro MOUNTPOINTS "${disk}" | tr -d '[:space:]')" ]]; then
        echo "  disk is mounted or in use: ${disk}"
        disk=""
        continue
    fi
    break
done

disk_size_human="$(lsblk -dnro SIZE "${disk}")"
disk_size_bytes="$(lsblk -bdnro SIZE "${disk}")"

# --- Identity ---------------------------------------------------------------

username=""
while true; do
    read -rp "Username: " username
    [[ "${username}" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || {
        echo "  lowercase letters, digits, '_' and '-'; start with a letter or '_' (max 32)"
        continue
    }
    [[ "${username}" != "root" ]] || { echo "  do not use 'root'"; continue; }
    break
done

while true; do
    read -rsp "Password for ${username}: " password
    echo
    [[ -n "${password}" ]] || { echo "  password must not be empty"; continue; }
    read -rsp "Repeat password: " password_repeat
    echo
    [[ "${password}" == "${password_repeat}" ]] || { echo "  passwords do not match"; continue; }
    break
done
unset password_repeat

read -rp "Hostname [arch]: " hostname
hostname="${hostname:-arch}"
[[ "${hostname}" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]] ||
    die "invalid hostname: ${hostname}"

read -rp "Timezone [UTC]: " timezone
timezone="${timezone:-UTC}"
[[ -f "/usr/share/zoneinfo/${timezone}" ]] ||
    die "unknown timezone: ${timezone} (look under /usr/share/zoneinfo)"

# --- Generate the runtime config + credentials ------------------------------

workdir="$(mktemp -d)"
cleanup() {
    rm -rf "${workdir}"
    unset password
}
trap cleanup EXIT

root_gib="$(python3 - "${CONFIG}" "${disk}" "${disk_size_bytes}" "${hostname}" "${timezone}" "${workdir}/config.json" <<'PY'
import json
import sys

config_path, disk, size_bytes, hostname, timezone, out_path = sys.argv[1:7]

MIB = 1024 * 1024
GIB = 1024 * MIB
total = int(size_bytes)

# D-58: GPT, 1 GiB ESP starting at 1 MiB, ext4 root for the rest of the disk.
ESP_START = 1 * MIB
ESP_SIZE = 1 * GIB
ROOT_START = ESP_START + ESP_SIZE
# keep the last MiB free for the backup GPT header, aligned down to 1 MiB
ROOT_SIZE = ((total - MIB) // MIB) * MIB - ROOT_START
if ROOT_SIZE < 8 * GIB:
    sys.exit(f"disk too small: root would be {ROOT_SIZE // GIB} GiB (need at least 9 GiB)")

SECTOR = {"value": 512, "unit": "B"}


def size_mib(num_bytes: int) -> dict:
    return {"value": num_bytes // MIB, "unit": "MiB", "sector_size": SECTOR}


def partition(obj_id: str, start: int, length: int, fs_type: str, mountpoint: str, flags: list[str]) -> dict:
    return {
        "obj_id": obj_id,
        "status": "create",
        "type": "primary",
        "start": size_mib(start),
        "size": size_mib(length),
        "fs_type": fs_type,
        "mountpoint": mountpoint,
        "mount_options": [],
        "flags": flags,
        "btrfs": [],
        "dev_path": None,
    }


with open(config_path) as f:
    config = json.load(f)

config["hostname"] = hostname
config["timezone"] = timezone
config["disk_config"] = {
    "config_type": "manual_partitioning",
    "device_modifications": [
        {
            "device": disk,
            "wipe": True,
            "partitions": [
                partition("esp", ESP_START, ESP_SIZE, "fat32", "/boot", ["boot", "esp"]),
                partition("root", ROOT_START, ROOT_SIZE, "ext4", "/", []),
            ],
        }
    ],
}

with open(out_path, "w") as f:
    json.dump(config, f, indent=4)
    f.write("\n")

print(ROOT_SIZE // GIB)
PY
)"

CREDS_USER="${username}" CREDS_PASS="${password}" python3 - "${workdir}/creds.json" <<'PY'
import json
import os
import sys

creds = {
    "users": [
        {
            "username": os.environ["CREDS_USER"],
            "!password": os.environ["CREDS_PASS"],
            "sudo": True,
            # input: /dev/uinput access for ydotoold (on-screen keyboard,
            # D-227…D-231) — granted at user creation so the first login
            # already has the group instead of needing a re-login after
            # Phase 7 adds it.
            "groups": ["input"],
        }
    ]
}

with open(sys.argv[1], "w") as f:
    json.dump(creds, f, indent=4)
    f.write("\n")
PY
chmod 600 "${workdir}/creds.json"

# --- Preflight (non-destructive) --------------------------------------------

echo
echo "Validating the generated configuration with archinstall --dry-run ..."
if ! archinstall --config "${workdir}/config.json" --creds "${workdir}/creds.json" \
    --silent --dry-run >"${workdir}/preflight.log" 2>&1; then
    tail -n 30 "${workdir}/preflight.log" >&2
    die "archinstall rejected the generated configuration (see output above)"
fi
echo "  ok"

# --- Summary + destructive confirmation -------------------------------------

cat <<EOF

About to install Arch Linux with:
  disk        ${disk} (${disk_size_human}) — ALL DATA ON THIS DISK WILL BE WIPED
  layout      GPT: 1 GiB FAT32 ESP at /boot + ext4 root (${root_gib} GiB) at /; no swap partition (zram)
  bootloader  systemd-boot (UEFI)
  identity    user ${username} (sudo, root locked), hostname ${hostname}, timezone ${timezone}
  system      linux kernel, NetworkManager, systemd-timesyncd, locale en_US.UTF-8, keymap us
  config      ${CONFIG} (disk layout and credentials filled in at runtime)

EOF

read -rp "This destroys everything on ${disk}. Type the disk path to confirm: " confirm
[[ "${confirm}" == "${disk}" ]] || die "aborted — disk path did not match"

# --- Install ----------------------------------------------------------------

echo
echo "Running archinstall (silent) ..."
archinstall --config "${workdir}/config.json" --creds "${workdir}/creds.json" --silent

echo
echo "Install finished. Reboot:  reboot"
echo "Then log in as ${username} and verify BASE acceptance:"
echo "  bash verify.sh"
echo "(runs common/scripts/verify-base.sh — or follow the commands in docs/install.md)"
