#!/usr/bin/env bash
# verify-base.sh — check Phase 1 (BASE acceptance, D-29…D-33, D-45, D-57, D-58)
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash install.sh                       (entry point on an installed system)
#   bash common/scripts/verify-base.sh    (this script directly)
#
# Non-destructive: prints PASS/FAIL per BASE criterion and exits non-zero if any
# check fails. Needs the network (ping check) and prompts once for sudo.

set -euo pipefail

pass=0
fail=0

ok() {
    printf '  [PASS] %s\n' "$*"
    pass=$((pass + 1))
}

bad() {
    printf '  [FAIL] %s\n' "$*"
    fail=$((fail + 1))
}

check() {
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        ok "${desc}"
    else
        bad "${desc}"
    fi
}

echo "Verifying Phase 1 — BASE acceptance"
echo

# --- Boot and layout (BASE-2, BASE-9, BASE-10) ------------------------------

check "booted in UEFI mode" test -d /sys/firmware/efi

esp_fstype="$(findmnt -no FSTYPE /boot 2>/dev/null || true)"
if [[ "${esp_fstype}" == "vfat" ]]; then
    ok "ESP is FAT32 at /boot"
else
    bad "ESP is FAT32 at /boot (found: '${esp_fstype:-not mounted}')"
fi

root_fstype="$(findmnt -no FSTYPE / 2>/dev/null || true)"
if [[ "${root_fstype}" == "ext4" ]]; then
    ok "root filesystem is ext4 (no encryption)"
else
    bad "root filesystem is ext4 (found: '${root_fstype:-unknown}')"
fi

# BASE-10: zram only — no disk swap partition or swap file. zram devices report
# FSTYPE=swap and appear in swapon too, so exclude them before flagging.
disk_swap="$(lsblk -rnro TYPE,FSTYPE 2>/dev/null | awk '$1 == "part" && $2 == "swap" { print $1 }' || true)"
disk_swap+="$(swapon --show=NAME --noheadings 2>/dev/null | grep -v zram || true)"
if [[ -n "${disk_swap}" ]]; then
    bad "no disk swap partition or file (found a disk swap)"
else
    ok "no disk swap partition or file"
fi

if swapon --show=NAME --noheadings 2>/dev/null | grep -q zram; then
    ok "zram swap active"
else
    bad "zram swap active (no zram device in swapon)"
fi

# --- Bootloader and kernel (BASE-2, BASE-5) ---------------------------------

# The ESP is mounted root-only on Arch, so bootctl needs sudo to read /boot.
if [[ ${EUID} -eq 0 ]]; then
    sudo_ok=1
else
    sudo_ok=0
    echo
    echo "  ESP check needs root to read /boot — enter your password when prompted:"
    sudo -v || true
    sudo -n true >/dev/null 2>&1 && sudo_ok=1 || sudo_ok=0
fi

if [[ "${sudo_ok}" -eq 1 ]] && sudo -n bootctl is-installed --quiet 2>/dev/null; then
    ok "systemd-boot installed"
else
    bad "systemd-boot installed"
fi

cmdline="$(cat /proc/cmdline)"
if grep -q 'root=PARTUUID=' <<<"${cmdline}"; then
    ok "kernel cmdline uses root=PARTUUID="
else
    bad "kernel cmdline uses root=PARTUUID="
fi
if grep -q 'resume=' <<<"${cmdline}"; then
    bad "no resume= on kernel cmdline (hibernation disabled)"
else
    ok "no resume= on kernel cmdline"
fi

missing_pkgs="$(pacman -T base linux linux-firmware networkmanager sudo openssh 2>/dev/null || true)"
if [[ -z "${missing_pkgs}" ]]; then
    ok "essential packages installed (base, linux, linux-firmware, networkmanager, sudo, openssh)"
else
    bad "essential packages installed (missing: ${missing_pkgs})"
fi

# --- Locale and keymap (BASE-4) ---------------------------------------------

if grep -qx 'LANG=en_US.UTF-8' /etc/locale.conf 2>/dev/null; then
    ok "locale en_US.UTF-8"
else
    bad "locale en_US.UTF-8 (check /etc/locale.conf)"
fi

if grep -qx 'KEYMAP=us' /etc/vconsole.conf 2>/dev/null; then
    ok "console keymap us"
else
    bad "console keymap us (check /etc/vconsole.conf)"
fi

# --- Time sync (BASE-6) -----------------------------------------------------

if [[ "$(timedatectl show -p NTPSynchronized --value 2>/dev/null || true)" == "yes" ]]; then
    ok "clock synchronized (NTP)"
else
    bad "clock synchronized (NTP)"
fi
if systemctl is-active --quiet systemd-timesyncd 2>/dev/null; then
    ok "systemd-timesyncd active"
else
    bad "systemd-timesyncd active"
fi

# --- Network (BASE-7) -------------------------------------------------------

if systemctl is-active --quiet NetworkManager 2>/dev/null; then
    ok "NetworkManager active"
else
    bad "NetworkManager active"
fi
if systemctl is-enabled --quiet NetworkManager 2>/dev/null; then
    ok "NetworkManager enabled at boot"
else
    bad "NetworkManager enabled at boot"
fi
if ping -c 1 -W 3 -q archlinux.org >/dev/null 2>&1; then
    ok "ping archlinux.org"
else
    bad "ping archlinux.org"
fi

# --- Identity and sudo (BASE-3, BASE-7) -------------------------------------

user="${SUDO_USER:-${USER:-$(id -un)}}"
if id -nG "${user}" 2>/dev/null | tr ' ' '\n' | grep -qx wheel; then
    ok "user '${user}' is in the wheel group"
else
    bad "user '${user}' is in the wheel group"
fi
# input group from the start (base.sh creds, D-231): ydotoold opens
# /dev/uinput as the user (on-screen keyboard — D-227…D-230).
if id -nG "${user}" 2>/dev/null | tr ' ' '\n' | grep -qx input; then
    ok "user '${user}' is in the input group (uinput / on-screen keyboard — D-231)"
else
    bad "user '${user}' is in the input group (add with: sudo usermod -aG input ${user}; log out and back in — D-231)"
fi

if [[ "${sudo_ok}" -eq 1 ]]; then
    ok "sudo works for '${user}'"
else
    bad "sudo works for '${user}'"
fi

if [[ "${sudo_ok}" -eq 1 ]]; then
    root_state="$(sudo -n passwd -S root 2>/dev/null | awk '{print $2}' || true)"
    if [[ "${root_state}" == "L" ]]; then
        ok "root account is locked"
    else
        bad "root account is locked (state: '${root_state:-unknown}')"
    fi
fi

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} passed, 0 failed — Phase 1 BASE acceptance met."
    exit 0
fi
echo "Done: ${pass} passed, ${fail} failed — Phase 1 base install is not complete yet."
exit 1
