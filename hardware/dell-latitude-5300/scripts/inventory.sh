#!/usr/bin/env bash
# inventory.sh — collect Dell Latitude 5300 hardware facts (read-only)
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash hardware/dell-latitude-5300/scripts/inventory.sh
#
# Prints the current value behind every row of
# docs/hardware/dell-latitude-5300/inventory.md so the recorded facts can be
# re-verified on the fresh install (Phase 2). Non-destructive; no root needed.
#
# Output is also saved to docs/hardware/dell-latitude-5300/reports/<date>-inventory.md
# in the checkout, so the run can be committed and reviewed. NO_REPORT=1 skips
# this; REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEVICE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

section() {
    printf '\n## %s\n' "$*"
}

row() {
    printf '%-28s %s\n' "$1:" "$2"
}

pci_driver() { # $1 = /sys/bus/pci/devices/... path
    local dev="$1"
    if [[ -L "${dev}/driver" ]]; then
        basename "$(readlink -f "${dev}/driver")"
    else
        echo "none"
    fi
}

pci_name() { # $1 = /sys/bus/pci/devices/... path
    local addr
    addr="$(basename "$1")"
    lspci -nn -s "${addr}" 2>/dev/null | sed 's/^[^ ]* //' || echo "${addr}"
}

pci_ids() { # $1 = /sys/bus/pci/devices/... path
    local dev="$1"
    printf 'vendor %s device %s' "$(cat "${dev}/vendor" 2>/dev/null || echo '?')" "$(cat "${dev}/device" 2>/dev/null || echo '?')"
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

hid_driver() { # $1 = HID device match
    local dev
    for dev in /sys/bus/hid/devices/*${1}*; do
        [[ -d "${dev}" ]] || continue
        if [[ -L "${dev}/driver" ]]; then
            basename "$(readlink -f "${dev}/driver")"
            return 0
        fi
    done
    echo "none"
    return 0
}

input_names() { # $1 = extended regex on the device Name
    awk -v re="$1" '
        BEGIN { RS = ""; FS = "\n" }
        {
            name = ""; handlers = ""
            for (i = 1; i <= NF; i++) {
                if ($i ~ /^N: Name=/) { name = $i; sub(/^N: Name=/, "", name); gsub(/"/, "", name) }
                if ($i ~ /^H: Handlers=/) { handlers = $i; sub(/^H: Handlers=/, "", handlers) }
            }
            if (name ~ re) print name " [" handlers "]"
        }' /proc/bus/input/devices 2>/dev/null || true
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE2_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    repo_root="$(cd "${DEVICE_DIR}/../.." && pwd)"
    report_dir="${REPORT_DIR:-${repo_root}/docs/hardware/dell-latitude-5300/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-inventory.md"
        commit="$(git -C "${repo_root}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf '<!-- Phase 2 inventory report — generated %s; script hardware/dell-latitude-5300/scripts/inventory.sh; checkout commit %s; kernel %s; machine %s %s -->\n\n' \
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

printf '# Dell Latitude 5300 hardware inventory — %s\n' "$(date +%F)"

section "Device"
row "Vendor / model" "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?') / $(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?') (version $(cat /sys/class/dmi/id/product_version 2>/dev/null || echo '?'))"
row "UEFI mode" "$([[ -d /sys/firmware/efi ]] && echo 'UEFI' || echo 'BIOS')"
row "Disks" "$(lsblk -dnro NAME,SIZE,MODEL,TYPE 2>/dev/null | awk '$NF == "disk" { printf "%s (%s, %s) ", $1, $2, $3 }' | sed 's/\\x20/ /g' || true)"
row "CPU" "$(lscpu 2>/dev/null | awk -F: '/^Model name/{gsub(/^[[:space:]]+/,"",$2); print $2}') ($(nproc 2>/dev/null || echo '?') threads)"
row "RAM" "$(awk '/^MemTotal:/{printf "%.1f GiB", $2/1024/1024}' /proc/meminfo 2>/dev/null)"
row "Microcode" "$(awk -F: '/^microcode/{gsub(/[[:space:]]/,"",$2); print $2; exit}' /proc/cpuinfo 2>/dev/null || echo 'unknown') ($(pacman -Q intel-ucode 2>/dev/null || echo 'intel-ucode not installed'))"

section "GPU"
for dev in $(pci_by_class 0x0300); do
    row "GPU" "$(pci_name "${dev}") [$(pci_ids "${dev}")] driver $(pci_driver "${dev}")"
done
row "Mesa / Vulkan / VA-API" "$(pacman -Q mesa vulkan-intel intel-media-driver 2>/dev/null | tr '\n' '; ' || true)"

section "Network and Bluetooth"
for dev in $(pci_by_class 0x0280); do
    row "Wi-Fi chip + driver" "$(pci_name "${dev}") [$(pci_ids "${dev}")] driver $(pci_driver "${dev}")"
done
if compgen -G '/usr/lib/firmware/iwlwifi-9000-pu-b0-jf-b0-*.ucode' >/dev/null; then
    row "Wi-Fi firmware" "iwlwifi-9000-pu-b0-jf-b0-*.ucode installed ($(compgen -G '/usr/lib/firmware/iwlwifi-9000-pu-b0-jf-b0-*.ucode' | wc -l) files)"
else
    row "Wi-Fi firmware" "MISSING (linux-firmware-intel)"
fi
for iface in /sys/class/net/*; do
    [[ -e "${iface}/device" ]] || continue
    if [[ "$(pci_driver "$(readlink -f "${iface}/device")")" == "iwlwifi" ]]; then
        row "Wi-Fi interface" "$(basename "${iface}")"
    fi
done
if [[ -d /sys/class/bluetooth/hci0 ]]; then
    row "Bluetooth adapter" "hci0 — $(cat /sys/class/bluetooth/hci0/name 2>/dev/null || echo '?'), $(cat /sys/class/bluetooth/hci0/address 2>/dev/null || echo '?')"
else
    row "Bluetooth adapter" "not present (check BIOS → Wireless Devices → Bluetooth, D-62)"
fi
if compgen -G '/usr/lib/firmware/intel/ibt-17-16-1.*' >/dev/null; then
    row "Bluetooth firmware" "intel/ibt-17-16-1.* installed"
else
    row "Bluetooth firmware" "MISSING (linux-firmware-intel)"
fi
row "USB Bluetooth" "$(lsusb 2>/dev/null | grep -i '8087:0aaa' || echo 'not found')"

section "Input"
if compgen -G '/sys/bus/hid/devices/*SAPS2101*' >/dev/null; then
    row "Touchscreen" "SAPS2101, driver $(hid_driver SAPS2101)"
else
    row "Touchscreen" "not detected"
fi
if compgen -G '/sys/bus/hid/devices/*DELL08B7*' >/dev/null; then
    row "Touchpad" "DELL08B7, driver $(hid_driver DELL08B7)"
else
    row "Touchpad" "not detected"
fi
row "Input events" "$(input_names 'Touchscreen|Touchpad')"

section "Audio"
for dev in $(pci_by_class 0x0403); do
    row "Audio controller" "$(pci_name "${dev}") [$(pci_ids "${dev}")] driver $(pci_driver "${dev}")"
done
codec_lines="$(grep -hs '^Codec:' /proc/asound/card*/codec* 2>/dev/null | sed 's/^Codec: //' | tr '\n' '; ' || true)"
row "Audio codec" "${codec_lines:-not detected}"
if [[ -d /sys/module/snd_sof_pci_intel_cnl ]]; then
    row "SOF binding" "snd_sof_pci_intel_cnl loaded"
else
    row "SOF binding" "not bound (kernel-default HDA, D-61)"
fi

section "Power, thermal and backlight"
row "Battery supplies" "$(ls /sys/class/power_supply/ 2>/dev/null | tr '\n' ' ')"
for p in /sys/class/power_supply/BAT*; do
    [[ -d "${p}" ]] || continue
    name="$(basename "${p}")"
    if [[ -f "${p}/charge_control_end_threshold" ]]; then
        row "Charge threshold ${name}" "end=$(cat "${p}/charge_control_end_threshold" 2>/dev/null || echo '?') start=$(cat "${p}/charge_control_start_threshold" 2>/dev/null || echo 'n/a') (policy: end 80 only, D-64)"
    else
        row "Charge threshold ${name}" "not supported"
    fi
    full="$(cat "${p}/charge_full" 2>/dev/null || true)"
    design="$(cat "${p}/charge_full_design" 2>/dev/null || true)"
    if [[ -n "${full}" && -n "${design}" && "${design}" -gt 0 ]]; then
        row "Battery health ${name}" "$(awk -v f="${full}" -v d="${design}" 'BEGIN { printf "%.0f%%", (f / d) * 100 }') (${full} / ${design} µAh)"
    fi
done
row "Suspend mode" "$(cat /sys/power/mem_sleep 2>/dev/null | tr -d '\n' || echo 'unknown')"
row "Backlight" "$(ls /sys/class/backlight/ 2>/dev/null | tr '\n' ' ') (max $(cat /sys/class/backlight/intel_backlight/max_brightness 2>/dev/null || echo '?'))"

section "Displays"
for status in /sys/class/drm/card*-*/status; do
    [[ -f "${status}" ]] || continue
    row "Output" "$(basename "$(dirname "${status}")"): $(cat "${status}")"
done
for modes in /sys/class/drm/*-eDP-1/modes; do
    [[ -f "${modes}" ]] || continue
    row "eDP-1 modes" "$(head -n 3 "${modes}" | tr '\n' ' ')"
done

section "rfkill and hotkeys"
row "rfkill" "$(rfkill list 2>/dev/null | grep -E '^[0-9]+:' | tr '\n' '; ' || true)"
row "Hotkey devices" "$(input_names 'Dell WMI hotkeys|Intel HID events|Video Bus')"
row "micmute LED" "$(ls /sys/class/leds/ 2>/dev/null | grep -i micmute || echo 'not present')"
