#!/usr/bin/env bash
# verify-hardware.sh — check Phase 2 (Dell Latitude 5300 hardware enablement)
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash verify.sh                               (entry point — runs Phase 1 then this)
#   bash hardware/dell-latitude-5300/scripts/verify-hardware.sh   (this script directly)
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero if
# any fail. Lists the manual checks that cannot be automated (audio playback,
# suspend/resume, Fn keys, external monitor) as TODO items.
# No root needed; prompts for sudo only if sudo is needed for anything
# (this script reads sysfs/procfs and installed package metadata only).
#
# Output is also saved to docs/hardware/dell-latitude-5300/reports/<date>-verify-hardware.txt
# in the checkout, so the run can be committed and reviewed. NO_REPORT=1 skips
# this; REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEVICE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
DEPS="${DEVICE_DIR}/dependencies/hardware.txt"

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE2_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    repo_root="$(cd "${DEVICE_DIR}/../.." && pwd)"
    report_dir="${REPORT_DIR:-${repo_root}/docs/hardware/dell-latitude-5300/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-hardware.txt"
        commit="$(git -C "${repo_root}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 2 — verify hardware (Dell Latitude 5300)\n'
            printf 'generated: %s\nscript: hardware/dell-latitude-5300/scripts/verify-hardware.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE2_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
        } 2>&1 | tee "${report_file}"
        status=${PIPESTATUS[0]}
        set -e
        printf '\nReport saved: %s\n' "${report_file}"
        printf 'Commit it and share for review.\n'
        exit "${status}"
    fi
fi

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

note() {
    printf '  [NOTE] %s\n' "$*"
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

pci_driver() { # $1 = /sys/bus/pci/devices/... path
    local dev="$1"
    if [[ -L "${dev}/driver" ]]; then
        basename "$(readlink -f "${dev}/driver")"
    else
        echo "none"
    fi
}

pci_by_class() { # $1 = class prefix, e.g. 0x0300
    local dev
    for dev in /sys/bus/pci/devices/*; do
        if [[ "$(cat "${dev}/class" 2>/dev/null || true)" == "$1"* ]]; then
            echo "${dev}"
        fi
    done
    return 0
}

hid_dev() { # $1 = 4-hex vendor, $2 = 4-hex product, $3 = optional HID_NAME ERE
    local u
    for u in /sys/bus/hid/devices/*/uevent; do
        [[ -f "${u}" ]] || continue
        if grep -qiE "^HID_ID=[0-9A-F]+:0*${1}:0*${2}[[:space:]]*$" "${u}" 2>/dev/null ||
            { [[ -n "${3:-}" ]] && grep -qiE "^HID_NAME=.*(${3})" "${u}" 2>/dev/null; }; then
            dirname "${u}"
            return 0
        fi
    done
    return 1
}

hid_driver_of() { # $1 = HID device dir
    local dev="$1"
    if [[ -L "${dev}/driver" ]]; then
        basename "$(readlink -f "${dev}/driver")"
    else
        echo "none"
    fi
}

has_firmware() { # $1 = glob (matches compressed .zst firmware too)
    compgen -G "$1" >/dev/null
}

echo "Verifying Phase 2 — Dell Latitude 5300 hardware enablement"
echo

# --- Packages (HW-DELL5300-1, HW-DELL5300-2, HW-DELL5300-4; D-59, D-60, D-69) -

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

if ! command -v pacman >/dev/null 2>&1; then
    bad "pacman available (not an Arch system?)"
else
    missing_pkgs="$(pacman -T "${packages[@]}" 2>/dev/null || true)"
    if [[ -z "${missing_pkgs}" ]]; then
        ok "device packages installed (${packages[*]})"
    else
        bad "device packages installed (missing: ${missing_pkgs})"
    fi
fi

# --- Microcode (HW-DELL5300-1; D-59) ---------------------------------------

microcode="$(awk -F: '/^microcode/{gsub(/[[:space:]]/,"",$2); print $2; exit}' /proc/cpuinfo 2>/dev/null || true)"
if [[ -n "${microcode}" && "${microcode}" != "0xffffffff" && "${microcode}" != "0x0" ]]; then
    ok "CPU microcode loaded (revision ${microcode})"
else
    bad "CPU microcode loaded (revision '${microcode:-unknown}')"
fi

# --- Graphics stack (HW-DELL5300-1; D-60) ----------------------------------

vga_dev="$(pci_by_class 0x0300 | head -n 1 || true)"
if [[ -n "${vga_dev}" ]] && [[ "$(pci_driver "${vga_dev}")" == "i915" ]]; then
    ok "GPU bound to i915 ($(basename "${vga_dev}"))"
else
    bad "GPU bound to i915 (found: '${vga_dev:+$(pci_driver "${vga_dev}")}')"
fi

if command -v vainfo >/dev/null 2>&1; then
    if vainfo 2>/dev/null | grep -q 'iHD'; then
        ok "VA-API driver iHD present (vainfo)"
    else
        bad "VA-API driver iHD present (vainfo)"
    fi
else
    note "vainfo not installed (optional libva-utils) — VA-API not runtime-checked"
fi

if command -v vulkaninfo >/dev/null 2>&1; then
    if vulkaninfo --summary 2>/dev/null | grep -qi 'Intel'; then
        ok "Vulkan Intel device present (vulkaninfo)"
    else
        bad "Vulkan Intel device present (vulkaninfo)"
    fi
else
    note "vulkaninfo not installed (optional vulkan-tools) — Vulkan not runtime-checked"
fi

# --- Wi-Fi (HW-DELL5300-2; D-59, D-62) --------------------------------------

wifi_dev="$(pci_by_class 0x0280 | head -n 1 || true)"
if [[ -n "${wifi_dev}" ]] && [[ "$(pci_driver "${wifi_dev}")" == "iwlwifi" ]]; then
    ok "Wi-Fi bound to iwlwifi ($(basename "${wifi_dev}"))"
else
    bad "Wi-Fi bound to iwlwifi (found: '${wifi_dev:+$(pci_driver "${wifi_dev}")}')"
fi

if has_firmware '/usr/lib/firmware/iwlwifi-9000-pu-b0-jf-b0-*'; then
    ok "iwlwifi 9560 firmware files installed"
else
    bad "iwlwifi 9560 firmware files installed (linux-firmware-intel)"
fi

if rfkill list wlan 2>/dev/null | grep -q '[0-9]'; then
    ok "Wi-Fi rfkill device present"
else
    bad "Wi-Fi rfkill device present"
fi

# --- Bluetooth (HW-DELL5300-2; D-62) ---------------------------------------

if [[ -d /sys/class/bluetooth/hci0 ]]; then
    ok "Bluetooth adapter hci0 present"
else
    bad "Bluetooth adapter hci0 present (check BIOS → Wireless Devices → Bluetooth, D-62)"
fi

if has_firmware '/usr/lib/firmware/intel/ibt-17-16-1.*'; then
    ok "Intel Bluetooth firmware ibt-17-16-1 installed"
else
    bad "Intel Bluetooth firmware ibt-17-16-1 installed (linux-firmware-intel)"
fi

if rfkill list bluetooth 2>/dev/null | grep -q '[0-9]'; then
    ok "Bluetooth rfkill device present"
else
    bad "Bluetooth rfkill device present"
fi

# --- Audio (HW-DELL5300-4; D-61) -------------------------------------------

if [[ -d /sys/module/snd_hda_intel ]]; then
    ok "snd_hda_intel loaded"
else
    bad "snd_hda_intel loaded"
fi

if grep -qs 'ALC3254' /proc/asound/card*/codec* 2>/dev/null; then
    ok "audio codec Realtek ALC3254 detected"
else
    bad "audio codec Realtek ALC3254 detected"
fi

# Mixer quirk persisted by the device overlay (D-61, D-87; applied in Phase 3).
# Only Auto-Mute Mode is checked: Master level follows the PipeWire volume.
alc_card=""
for c in /proc/asound/card*; do
    [[ -d "${c}" ]] || continue
    if grep -qs 'ALC3254' "${c}"/codec* 2>/dev/null; then
        alc_card="${c##*card}"
        break
    fi
done
if command -v amixer >/dev/null 2>&1 && [[ -n "${alc_card}" ]]; then
    if amixer -c "${alc_card}" sget 'Auto-Mute Mode' 2>/dev/null | grep -q 'Disabled'; then
        ok "ALC3254 Auto-Mute Mode Disabled (D-61/D-87)"
    else
        bad "ALC3254 Auto-Mute Mode Disabled (run: bash hardware/dell-latitude-5300/scripts/audio-mixer.sh)"
    fi
elif command -v amixer >/dev/null 2>&1; then
    bad "ALC3254 Auto-Mute Mode Disabled (ALC3254 capture card not found)"
else
    note "amixer not installed (alsa-utils from Phase 3) — ALC3254 Auto-Mute Mode not checked"
fi

# --- Touchscreen and touchpad (HW-DELL5300-3) ------------------------------
# Match the HID devices by their vendor/product IDs (HID_ID in uevent): the
# sysfs device names are bus:VENDOR:PRODUCT.NNNN, not the old i2c-SAPS2101:00
# style.

touch_dev="$(hid_dev 1FD2 8001 'SAPS2101' || true)"
if [[ -n "${touch_dev}" ]]; then
    drv="$(hid_driver_of "${touch_dev}")"
    if [[ "${drv}" == "hid-multitouch" ]]; then
        ok "touchscreen detected (1FD2:8001, hid-multitouch)"
    else
        bad "touchscreen detected (1FD2:8001, driver: '${drv}')"
    fi
else
    bad "touchscreen detected (1FD2:8001 / SAPS2101)"
fi

touchpad_dev="$(hid_dev 044E 120A 'DELL08B7' || true)"
if [[ -n "${touchpad_dev}" ]]; then
    drv="$(hid_driver_of "${touchpad_dev}")"
    if [[ "${drv}" == "hid-multitouch" ]]; then
        ok "touchpad detected (044E:120A, hid-multitouch)"
    else
        bad "touchpad detected (044E:120A, driver: '${drv}')"
    fi
else
    bad "touchpad detected (044E:120A / DELL08B7)"
fi

# --- Suspend, battery and backlight (HW-DELL5300-5, HW-DELL5300-6; D-63, D-64) -

if grep -q 's2idle' /sys/power/mem_sleep 2>/dev/null; then
    ok "suspend mode s2idle available"
else
    bad "suspend mode s2idle available"
fi

if [[ -f /sys/class/power_supply/BAT0/charge_control_end_threshold ]]; then
    ok "BAT0 charge threshold files present (end = $(cat /sys/class/power_supply/BAT0/charge_control_end_threshold), start = $(cat /sys/class/power_supply/BAT0/charge_control_start_threshold 2>/dev/null || echo 'n/a'))"
    if [[ "$(cat /sys/class/power_supply/BAT0/charge_control_end_threshold)" != "80" ]]; then
        note "charge threshold end is not 80 — run hardware.sh to apply D-64 (until the Phase 9 service persists it)"
    fi
else
    bad "BAT0 charge threshold files present"
fi

charge_full="$(cat /sys/class/power_supply/BAT0/charge_full 2>/dev/null || true)"
charge_design="$(cat /sys/class/power_supply/BAT0/charge_full_design 2>/dev/null || true)"
if [[ -n "${charge_full}" && -n "${charge_design}" && "${charge_design}" -gt 0 ]]; then
    health="$(awk -v f="${charge_full}" -v d="${charge_design}" 'BEGIN { printf "%.0f%%", (f / d) * 100 }')"
    note "battery health: ${health} (${charge_full} / ${charge_design}) — re-check after the replacement battery"
fi

if [[ -d /sys/class/backlight/intel_backlight ]]; then
    ok "backlight device intel_backlight present"
else
    bad "backlight device intel_backlight present"
fi

# --- Displays (HW-DELL5300-7; D-66, D-67) ----------------------------------

if compgen -G '/sys/class/drm/*-eDP-1' >/dev/null; then
    edp_status="$(cat /sys/class/drm/*-eDP-1/status 2>/dev/null | head -n 1 || true)"
    if [[ "${edp_status}" == "connected" ]]; then
        ok "internal display eDP-1 connected"
    else
        bad "internal display eDP-1 connected (found: '${edp_status:-unknown}')"
    fi
else
    bad "internal display eDP-1 present"
fi

if compgen -G '/sys/class/drm/*-eDP-1/modes' >/dev/null &&
    grep -q '1920x1080' /sys/class/drm/*-eDP-1/modes 2>/dev/null; then
    ok "eDP-1 mode 1920x1080 available"
else
    bad "eDP-1 mode 1920x1080 available"
fi

for connector in DP-1 HDMI-A-1 HDMI-A-2; do
    if compgen -G "/sys/class/drm/*-${connector}" >/dev/null; then
        ok "external connector ${connector} present"
    else
        bad "external connector ${connector} present"
    fi
done

# --- Manual checks still required -------------------------------------------

echo
echo "Manual checks still required (docs/how/02-hardware.md):"
echo "  [ ] Audio: speaker playback, headphone jack detection, microphone recording (PipeWire in Phase 3)"
echo "  [ ] Suspend/resume on s2idle; wake via lid, keyboard and power button (systemctl suspend)"
echo "  [ ] Fn keys: capture volume, mic-mute and brightness key events; brightness moves intel_backlight"
echo "  [ ] External monitor: plug one in; confirm HDMI-A-1 / DP-1 connector name and hotplug"
echo "  [ ] Battery replacement: re-check health, supply name and threshold files after fitting it"
echo "  [ ] Touchscreen and touchpad interaction in Hyprland (Phase 4, HW-DELL5300-3)"

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} automated checks passed, 0 failed — complete the manual checks above to close Phase 2."
    exit 0
fi
echo "Done: ${pass} automated checks passed, ${fail} failed — Phase 2 hardware enablement is not complete yet."
exit 1
