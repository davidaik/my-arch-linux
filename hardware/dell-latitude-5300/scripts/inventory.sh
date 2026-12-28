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
product_version="$(cat /sys/class/dmi/id/product_version 2>/dev/null || true)"
row "Vendor / model" "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?') / $(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')${product_version:+ (version ${product_version})}"
row "UEFI mode" "$([[ -d /sys/firmware/efi ]] && echo 'UEFI' || echo 'BIOS')"
row "Disks" "$(lsblk -dnro NAME,SIZE,MODEL,TYPE 2>/dev/null | awk '$NF == "disk" && $1 !~ /^zram/ { printf "%s (%s, %s) ", $1, $2, $3 }' | sed 's/\\x20/ /g' || true)"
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
if compgen -G '/usr/lib/firmware/iwlwifi-9000-pu-b0-jf-b0-*' >/dev/null; then
    row "Wi-Fi firmware" "iwlwifi-9000-pu-b0-jf-b0-* installed ($(compgen -G '/usr/lib/firmware/iwlwifi-9000-pu-b0-jf-b0-*' | wc -l) files, e.g. $(basename "$(compgen -G '/usr/lib/firmware/iwlwifi-9000-pu-b0-jf-b0-*' | head -n 1)"))"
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
    bt_info="$(bluetoothctl show 2>/dev/null | awk -F': ' '/^[[:space:]]*Controller|^[[:space:]]*Name:/{gsub(/^[[:space:]]+/,"",$0); printf "%s; ", $0}' || true)"
    if [[ -z "${bt_info}" ]]; then
        bt_info="$(bluetoothctl list 2>/dev/null | head -n 1 || true)"
    fi
    row "Bluetooth adapter" "hci0 — ${bt_info:-present}"
else
    row "Bluetooth adapter" "not present (check BIOS → Wireless Devices → Bluetooth, D-62)"
fi
if compgen -G '/usr/lib/firmware/intel/ibt-17-16-1.*' >/dev/null; then
    row "Bluetooth firmware" "intel/ibt-17-16-1.* installed"
else
    row "Bluetooth firmware" "MISSING (linux-firmware-intel)"
fi
usb_bt=""
for dev in /sys/bus/usb/devices/*; do
    [[ -f "${dev}/idVendor" ]] || continue
    if [[ "$(cat "${dev}/idVendor" 2>/dev/null)" == "8087" && "$(cat "${dev}/idProduct" 2>/dev/null)" == "0aaa" ]]; then
        usb_bt="$(basename "${dev}") 8087:0aaa"
        break
    fi
done
row "USB Bluetooth" "${usb_bt:-not found}"

section "Input"
touch_dev="$(hid_dev 1FD2 8001 'SAPS2101' || true)"
if [[ -n "${touch_dev}" ]]; then
    row "Touchscreen" "1FD2:8001 ($(basename "${touch_dev}")), driver $(hid_driver_of "${touch_dev}")"
else
    row "Touchscreen" "not detected"
fi
touchpad_dev="$(hid_dev 044E 120A 'DELL08B7' || true)"
if [[ -n "${touchpad_dev}" ]]; then
    row "Touchpad" "044E:120A ($(basename "${touchpad_dev}")), driver $(hid_driver_of "${touchpad_dev}")"
else
    row "Touchpad" "not detected"
fi
row "Input events" "$(input_names 'SAPS2101|1FD2:8001|DELL08B7|044E:120A')"

section "Audio"
for dev in $(pci_by_class 0x0403); do
    row "Audio controller" "$(pci_name "${dev}") [$(pci_ids "${dev}")] driver $(pci_driver "${dev}")"
done
codec_lines="$(grep -hs '^Codec:' /proc/asound/card*/codec* 2>/dev/null | sed 's/^Codec: //' | tr '\n' '; ' || true)"
row "Audio codec" "${codec_lines:-not detected}"
sof_bound="$(ls /sys/bus/pci/drivers/sof-audio-pci-intel-cnl 2>/dev/null | grep -E '^[0-9a-f]{4}:' || true)"
if [[ -n "${sof_bound}" ]]; then
    row "SOF binding" "bound to ${sof_bound}"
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
    row "eDP-1 modes" "$(sort -u "${modes}" | head -n 3 | tr '\n' ' ')"
done

section "rfkill and hotkeys"
row "rfkill" "$(rfkill list 2>/dev/null | grep -E '^[0-9]+:' | tr '\n' '; ' || true)"
row "Hotkey devices" "$(input_names 'Dell WMI hotkeys|Intel HID events|Video Bus')"
row "micmute LED" "$(ls /sys/class/leds/ 2>/dev/null | grep -i micmute || echo 'not present')"
