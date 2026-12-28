#!/usr/bin/env bash
# services-checks.sh — Phase 3: interactive system-service checks
#
# Decisions: D-08 (NetworkManager, BlueZ, PipeWire), D-86 (udisks2 + udiskie),
# D-90 (Bluetooth pairing via bluetoothctl), D-91 (layout).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash common/scripts/services-checks.sh
#
# Walks through the checks that verify-system-services.sh cannot do by itself:
# Wi-Fi connection overview via nmcli, Bluetooth pairing/connect/disconnect with
# bluetoothctl (BLUE-1, D-90), Bluetooth rfkill soft-block/unblock, and the
# headphone plug/unplug hotplug check (AUD-3).
#
# Interactive: it runs the commands, asks for what only a person can do (put the
# device in pairing mode, plug headphones) and offers to skip any check. Needs
# sudo for the optional rfkill test (prompted when needed). Safe to re-run.
#
# Output is also saved to docs/reports/<date>-services-checks.txt in the
# checkout, so the run can be committed and reviewed. NO_REPORT=1 skips this;
# REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ -t 0 ]] ||
    die "services-checks.sh is interactive — run it in a terminal (stdin is not a TTY)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — system steps use sudo"

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE3_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-services-checks.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 3 — interactive system-service checks\n'
            printf 'generated: %s\nscript: common/scripts/services-checks.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE3_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
        } 2>&1 | tee "${report_file}"
        status=${PIPESTATUS[0]}
        set -e
        printf '\nReport saved: %s\n' "${report_file}"
        printf 'Commit it and share for review.\n'
        exit "${status}"
    fi
fi

# --- Result helpers ---------------------------------------------------------

pass=0
fail=0
skip=0

section() {
    printf '\n=== %s ===\n' "$*"
}

ok() {
    printf '  [PASS] %s\n' "$*"
    pass=$((pass + 1))
}

bad() {
    printf '  [FAIL] %s\n' "$*"
    fail=$((fail + 1))
}

skipped() {
    printf '  [SKIP] %s\n' "$*"
    skip=$((skip + 1))
}

note() {
    printf '  [NOTE] %s\n' "$*"
}

ask_yn() { # $1 = question; default no; returns 0 yes, 1 no/EOF
    local ans
    while true; do
        printf '%s [y/N]: ' "$1"
        if ! read -r ans; then
            printf '\n'
            return 1
        fi
        case "${ans,,}" in
            y|yes) return 0 ;;
            n|no|"") return 1 ;;
            *) printf '  please answer y or n\n' ;;
        esac
    done
}

ask_result() { # $1 = description of what the user observed
    local ans
    while true; do
        printf '  Result for "%s" — [p]ass / [f]ail / [s]kip (default skip): ' "$1"
        if ! read -r ans; then
            printf '\n'
            skipped "$1"
            return 0
        fi
        case "${ans,,}" in
            p|pass) ok "$1"; return 0 ;;
            f|fail) bad "$1"; return 0 ;;
            s|skip|"") skipped "$1"; return 0 ;;
            *) printf '  please answer p, f or s\n' ;;
        esac
    done
}

ask_text() { # $1 = prompt; prints only the answer (prompt goes to stderr)
    local ans
    printf '  %s: ' "$1" >&2
    if ! read -r ans; then
        printf '\n' >&2
        return 0
    fi
    printf '%s' "${ans}"
}

ensure_sudo() {
    sudo -v || die "sudo is required for the rfkill test"
}

# --- Prerequisites: tools ---------------------------------------------------

for tool in nmcli bluetoothctl wpctl pactl rfkill; do
    command -v "${tool}" >/dev/null 2>&1 ||
        die "${tool} is missing — run: bash common/scripts/system-services.sh"
done

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

echo "Phase 3 — interactive system-service checks"
echo

# --- Network overview (NET-1, NET-3) ----------------------------------------

section "Network overview (NET-1, NET-3)"

echo "  Active connections (nmcli):"
nmcli -t -f NAME,TYPE,DEVICE connection show --active 2>/dev/null | sed 's/^/    /' || true
echo "  Devices (nmcli):"
nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device status 2>/dev/null | sed 's/^/    /' || true

if [[ "$(nmcli -t -f STATE general 2>/dev/null || true)" == "connected" ]]; then
    ok "NetworkManager reports connected"
else
    bad "NetworkManager reports connected — connect with: nmcli device wifi connect \"<SSID>\" --ask (or nmtui)"
fi

echo
echo "  Wi-Fi profiles stored by NetworkManager:"
nmcli -t -f NAME,TYPE connection show 2>/dev/null | grep ':802-11-wireless' | sed 's/^/    /' || echo "    (none)"
note "Wi-Fi connect test by hand: nmcli device wifi list; nmcli device wifi connect \"<SSID>\" --ask (NET-3: secrets stay with NetworkManager)"

# --- Bluetooth pairing (BLUE-1, D-90) ---------------------------------------

section "Bluetooth adapter and pairing (BLUE-1, D-90)"

if bluetoothctl show 2>/dev/null | grep -q 'Controller'; then
    ok "Bluetooth controller visible to bluetoothctl"
    bluetoothctl show 2>/dev/null | grep -E 'Controller|Powered|Discoverable|Pairable' | sed 's/^/    /' || true
else
    bad "Bluetooth controller visible to bluetoothctl (run: bash common/scripts/system-services.sh)"
fi

if ask_yn "Run the Bluetooth pairing test now? (put the device in pairing mode when asked)"; then
    echo "  Scanning for 10 seconds..."
    bluetoothctl --timeout 10 scan on 2>/dev/null | sed 's/^/    /' || true

    # Parse `bluetoothctl devices` lines: "Device AA:BB:CC:DD:EE:FF Name".
    dev_macs=()
    dev_names=()
    while IFS= read -r line; do
        [[ "${line}" =~ ^Device[[:space:]]+([0-9A-Fa-f:]{17})[[:space:]]*(.*)$ ]] || continue
        dev_macs+=("${BASH_REMATCH[1]^^}")
        dev_names+=("${BASH_REMATCH[2]}")
    done < <(bluetoothctl devices 2>/dev/null || true)

    if (( ${#dev_macs[@]} == 0 )); then
        echo "  No devices seen — make sure the device is in pairing mode and close to the laptop,"
        echo "  scan again with 'bluetoothctl scan on' (Ctrl+C to stop), then re-run this check."
    else
        echo "  Devices seen:"
        for i in "${!dev_macs[@]}"; do
            printf '    %d) %s  %s\n' "$((i + 1))" "${dev_macs[i]}" "${dev_names[i]}"
        done
    fi

    mac=""
    while true; do
        candidate="$(ask_text "Device to test — list number, MAC (AA:BB:CC:DD:EE:FF) or name (blank to skip)")"
        # strip surrounding whitespace and a stray CR
        candidate="${candidate#"${candidate%%[![:space:]]*}"}"
        candidate="${candidate%"${candidate##*[![:space:]]}"}"
        candidate="${candidate//$'\r'/}"
        if [[ -z "${candidate}" ]]; then
            break
        fi
        if [[ "${candidate}" =~ ^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$ ]]; then
            mac="${candidate^^}"
            break
        fi
        if [[ "${candidate}" =~ ^[0-9]+$ ]] && (( candidate >= 1 && candidate <= ${#dev_macs[@]} )); then
            mac="${dev_macs[candidate - 1]}"
            break
        fi
        # Match a device name: exact (case-insensitive) first, then unique substring.
        matched=""
        for i in "${!dev_names[@]}"; do
            if [[ "${dev_names[i],,}" == "${candidate,,}" ]]; then
                matched="${dev_macs[i]}"
                break
            fi
        done
        if [[ -z "${matched}" ]]; then
            for i in "${!dev_names[@]}"; do
                if [[ "${dev_names[i],,}" == *"${candidate,,}"* ]]; then
                    if [[ -n "${matched}" && "${matched}" != "${dev_macs[i]}" ]]; then
                        matched="AMBIGUOUS"
                        break
                    fi
                    matched="${dev_macs[i]}"
                fi
            done
        fi
        if [[ -n "${matched}" && "${matched}" != "AMBIGUOUS" ]]; then
            mac="${matched}"
            break
        fi
        if [[ "${matched}" == "AMBIGUOUS" ]]; then
            printf '  "%s" matches several devices — use the list number or the MAC address\n' "${candidate}"
        elif (( ${#dev_macs[@]} == 0 )); then
            printf '  no devices seen yet — enter a MAC address (AA:BB:CC:DD:EE:FF), or blank to skip\n'
        else
            printf '  "%s" is not in the list — enter the list number, the MAC, or the device name\n' "${candidate}"
        fi
    done

    if [[ -z "${mac}" ]]; then
        skipped "Bluetooth pairing test"
    else
        echo "  Pairing ${mac} — confirm the pairing request on the device if asked..."
        if bluetoothctl pair "${mac}" >/dev/null 2>&1; then
            ok "Paired with ${mac} (bluetoothctl pair)"
        else
            bad "Paired with ${mac} (bluetoothctl pair failed — is the device in pairing mode?)"
        fi

        echo "  Connecting ${mac}..."
        bluetoothctl connect "${mac}" >/dev/null 2>&1 || true
        if bluetoothctl info "${mac}" 2>/dev/null | grep -q 'Connected: yes'; then
            ok "Connected to ${mac} (bluetoothctl connect)"
            ask_result "${mac} works as expected (audio/input usable)"
        else
            bad "Connected to ${mac} (bluetoothctl info shows not connected)"
        fi

        if ask_yn "Disconnect ${mac} and verify it disconnects?"; then
            bluetoothctl disconnect "${mac}" >/dev/null 2>&1 || true
            sleep 1
            if bluetoothctl info "${mac}" 2>/dev/null | grep -q 'Connected: no'; then
                ok "Disconnected from ${mac} (bluetoothctl disconnect)"
            else
                bad "Disconnected from ${mac} (bluetoothctl info still shows connected)"
            fi
        else
            skipped "Bluetooth disconnect test"
        fi

        if ask_yn "Remove ${mac} from the paired devices list? (only for a test pairing)"; then
            # Cleanup of a test pairing, not a Phase 3 criterion (BLUE-1 covers
            # pair/connect/disconnect): retry once after disconnect settles and
            # report the BlueZ error as a note if it still refuses.
            if remove_err="$(bluetoothctl remove "${mac}" 2>&1)"; then
                ok "Removed ${mac} from paired devices"
            else
                sleep 1
                if remove_err="$(bluetoothctl remove "${mac}" 2>&1)"; then
                    ok "Removed ${mac} from paired devices (succeeded on retry)"
                else
                    remove_err="$(printf '%s' "${remove_err}" | tr '\n' ' ')"
                    note "could not remove ${mac} (${remove_err:-bluetoothctl remove failed}) — remove it by hand with: bluetoothctl remove ${mac}"
                fi
            fi
        else
            note "kept ${mac} paired"
        fi
    fi
else
    skipped "Bluetooth pairing test"
fi

# --- Bluetooth rfkill toggle (follow-up from Phase 2, D-62) -----------------

section "Bluetooth rfkill toggle (D-62 follow-up)"

if ask_yn "Test Bluetooth rfkill soft-block and unblock? (briefly powers Bluetooth off; needs sudo)"; then
    ensure_sudo
    if sudo rfkill block bluetooth; then
        if rfkill list bluetooth 2>/dev/null | grep -q 'Soft blocked: yes'; then
            ok "rfkill block bluetooth soft-blocks the adapter"
        else
            bad "rfkill block bluetooth soft-blocks the adapter"
        fi
        if sudo rfkill unblock bluetooth; then
            if rfkill list bluetooth 2>/dev/null | grep -q 'Soft blocked: yes'; then
                bad "rfkill unblock bluetooth unblocks the adapter"
            else
                ok "rfkill unblock bluetooth unblocks the adapter"
            fi
        else
            bad "rfkill unblock bluetooth unblocks the adapter"
        fi
        if [[ -d /sys/class/bluetooth/hci0 ]]; then
            ok "adapter hci0 present again after unblock"
        else
            bad "adapter hci0 present again after unblock"
        fi
    else
        bad "rfkill block bluetooth soft-blocks the adapter"
    fi
else
    skipped "Bluetooth rfkill toggle"
fi

# --- Audio hotplug (AUD-3) --------------------------------------------------

section "Audio hotplug: headphone plug/unplug (AUD-3)"

if wpctl status >/dev/null 2>&1; then
    ok "PipeWire is reachable (wpctl status)"
else
    bad "PipeWire is reachable (wpctl status) — run: bash common/scripts/system-services.sh"
fi

show_audio_ports() {
    pactl list sinks 2>/dev/null |
        grep -E '^\s*(Name:|Active Port:|analog-output)' | sed 's/^/    /' || true
}

echo "  Current output sinks and active ports:"
show_audio_ports

if ask_yn "Plug headphones into the audio jack now?"; then
    ask_text "Press Enter after the headphones are plugged in" >/dev/null
    sleep 1
    echo "  Output sinks and active ports after plug:"
    show_audio_ports
    ask_result "Headphone plug updated the audio device/port in PipeWire without restarting anything (AUD-3)"

    if ask_yn "Now unplug the headphones?"; then
        ask_text "Press Enter after the headphones are unplugged" >/dev/null
        sleep 1
        echo "  Output sinks and active ports after unplug:"
        show_audio_ports
        ask_result "Headphone unplug updated the audio device/port in PipeWire without restarting anything (AUD-3)"
    else
        skipped "Headphone unplug hotplug"
    fi
else
    skipped "Headphone plug hotplug"
fi

# --- Summary ----------------------------------------------------------------

echo
echo "=== Summary ==="
echo "  passed: ${pass}, failed: ${fail}, skipped: ${skip}"
echo

if [[ "${fail}" -eq 0 ]]; then
    echo "System-service interactive checks: no failures reported."
    if [[ "${skip}" -gt 0 ]]; then
        echo "  ${skip} check(s) were skipped — complete them before closing Phase 3."
    fi
    exit 0
fi
echo "System-service interactive checks: ${fail} failure(s) — Phase 3 is not complete yet."
exit 1
