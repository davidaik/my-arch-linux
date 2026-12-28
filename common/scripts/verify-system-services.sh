#!/usr/bin/env bash
# verify-system-services.sh — check Phase 3 (system services)
#
# Decisions: D-08 (NetworkManager, BlueZ, PipeWire + WirePlumber), D-45
# (systemd-timesyncd), D-74/D-88 (gnome-keyring), D-77/D-86 (udisks2/udiskie),
# D-83 (hyprpolkitagent), D-84 (portals), D-85 (audio packages), D-87 (device
# mixer quirk), D-89 (audio routing test), D-90 (BlueZ), D-91 (layout).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash verify.sh                             (entry point — runs Phase 1, 2, then this)
#   bash common/scripts/verify-system-services.sh   (this script directly)
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero if
# any fail. Checks the service packages and system units, NetworkManager
# connection, Bluetooth adapter + rfkill, the PipeWire/WirePlumber user units and
# devices, and runs a short scripted audio routing test (tone + microphone peak,
# D-89). Lists the interactive checks that remain (D-90 Bluetooth pairing, AUD-3
# hotplug) as TODO items. Run as your normal user so systemctl --user works.
#
# Output is also saved to docs/reports/<date>-verify-system-services.txt in the
# checkout, so the run can be committed and reviewed. NO_REPORT=1 skips this;
# REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/system-services.txt"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — the audio checks need systemctl --user"
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE3_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-system-services.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 3 — verify system services\n'
            printf 'generated: %s\nscript: common/scripts/verify-system-services.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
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

service_ok() { # $1 = system unit
    local unit="$1"
    if systemctl is-active --quiet "${unit}" 2>/dev/null && systemctl is-enabled --quiet "${unit}" 2>/dev/null; then
        ok "${unit} active and enabled at boot"
    elif systemctl is-active --quiet "${unit}" 2>/dev/null; then
        bad "${unit} active and enabled at boot (active but not enabled — run: sudo systemctl enable ${unit})"
    else
        bad "${unit} active and enabled at boot (not active — run: bash common/scripts/system-services.sh)"
    fi
}

user_service_ok() { # $1 = user unit
    local unit="$1"
    if systemctl --user is-active --quiet "${unit}" 2>/dev/null && systemctl --user is-enabled --quiet "${unit}" 2>/dev/null; then
        ok "user unit ${unit} active and enabled"
    elif systemctl --user is-active --quiet "${unit}" 2>/dev/null; then
        bad "user unit ${unit} active and enabled (active but not enabled — run: bash common/scripts/system-services.sh)"
    else
        bad "user unit ${unit} active and enabled (not active — run: bash common/scripts/system-services.sh)"
    fi
}

echo "Verifying Phase 3 — system services"
echo

# --- Packages (D-83…D-90) ---------------------------------------------------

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
        ok "service packages installed (${#packages[@]} from system-services.txt)"
    else
        bad "service packages installed (missing: ${missing_pkgs})"
    fi
fi

# --- System services --------------------------------------------------------

echo
echo "System services:"
for unit in NetworkManager.service bluetooth.service udisks2.service systemd-timesyncd.service; do
    service_ok "${unit}"
done

# --- Network (NET-1, NET-3) -------------------------------------------------

echo
echo "Network:"
if command -v nmcli >/dev/null 2>&1; then
    state="$(nmcli -t -f STATE general 2>/dev/null | head -n 1 || true)"
    if [[ "${state}" == "connected" ]]; then
        ok "NetworkManager reports connected"
    else
        bad "NetworkManager reports connected (state: '${state:-unknown}') — nmcli device wifi connect \"<SSID>\" --ask"
    fi

    if nmcli -t -f TYPE device status 2>/dev/null | grep -qx 'wifi'; then
        ok "Wi-Fi device managed by NetworkManager"
    else
        bad "Wi-Fi device managed by NetworkManager"
    fi

    active="$(nmcli -t -f NAME,TYPE,DEVICE connection show --active 2>/dev/null | tr '\n' ';' || true)"
    if [[ -n "${active}" ]]; then
        note "active connections: ${active}"
    fi
else
    bad "nmcli available (networkmanager)"
fi

# --- Time sync (D-45) -------------------------------------------------------

echo
echo "Time sync:"
if [[ "$(timedatectl show -p NTPSynchronized --value 2>/dev/null || true)" == "yes" ]]; then
    ok "clock synchronized (NTP)"
else
    bad "clock synchronized (NTP)"
fi

# --- Bluetooth (BLUE-1, D-90) -----------------------------------------------

echo
echo "Bluetooth:"
if command -v bluetoothctl >/dev/null 2>&1; then
    if bluetoothctl list 2>/dev/null | grep -q 'Controller'; then
        ok "Bluetooth adapter visible to bluetoothctl"
    else
        bad "Bluetooth adapter visible to bluetoothctl (check service and rfkill)"
    fi
else
    bad "bluetoothctl available (bluez-utils)"
fi

if command -v rfkill >/dev/null 2>&1; then
    rfkill_bt="$(rfkill list bluetooth 2>/dev/null || true)"
    if [[ -n "${rfkill_bt}" ]] && ! grep -q 'blocked: yes' <<<"${rfkill_bt}"; then
        ok "Bluetooth rfkill not blocked"
    else
        bad "Bluetooth rfkill not blocked (run: sudo rfkill unblock bluetooth)"
    fi
    note "$(printf '%s' "${rfkill_bt}" | tr '\n' ' ')"
else
    bad "rfkill available"
fi

# --- Audio user services (AUD-1, D-85) --------------------------------------

echo
echo "Audio user services (PipeWire + WirePlumber):"
for unit in pipewire.socket pipewire-pulse.socket wireplumber.service; do
    user_service_ok "${unit}"
done

if command -v pactl >/dev/null 2>&1; then
    sinks="$(pactl list short sinks 2>/dev/null || true)"
    sources="$(pactl list short sources 2>/dev/null || true)"
    if grep -q 'alsa_output' <<<"${sinks}"; then
        ok "PipeWire exposes an ALSA output sink"
    else
        bad "PipeWire exposes an ALSA output sink (pactl list short sinks: '${sinks:-empty}')"
    fi
    if grep -q 'alsa_input' <<<"${sources}"; then
        ok "PipeWire exposes an ALSA input source (microphone)"
    else
        bad "PipeWire exposes an ALSA input source (pactl list short sources: '${sources:-empty}')"
    fi
else
    bad "pactl available (libpulse via pipewire-pulse)"
fi

if command -v wpctl >/dev/null 2>&1 && wpctl status >/dev/null 2>&1; then
    ok "wpctl reaches the PipeWire graph"
    default_sink="$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || true)"
    [[ -n "${default_sink}" ]] && note "default sink volume: ${default_sink}"
else
    bad "wpctl reaches the PipeWire graph"
fi

# --- Audio routing test (AUD-1/AUD-3, D-89) ---------------------------------
# The hardware itself was verified in Phase 2; this proves ALSA clients and the
# microphone pass through PipeWire/WirePlumber. Uses the ALSA "pipewire" device
# provided by pipewire-alsa.

echo
echo "Audio routing test (through PipeWire):"
if command -v speaker-test >/dev/null 2>&1 && command -v arecord >/dev/null 2>&1; then
    echo "  Playing a 1-second 440 Hz tone through the pipewire ALSA device..."
    if timeout 10s speaker-test -D pipewire -c 2 -t sine -f 440 -l 1 >/dev/null 2>&1; then
        ok "playback through PipeWire accepted and completed (speaker-test -D pipewire)"
    else
        bad "playback through PipeWire accepted and completed (speaker-test -D pipewire)"
    fi

    mic_raw="$(mktemp)"
    echo "  Recording 3 seconds from the microphone — speak or make a sound now..."
    if timeout 12s arecord -D pipewire -f cd -d 3 -t raw "${mic_raw}" >/dev/null 2>&1; then
        peak="$(od -An -v -td2 "${mic_raw}" 2>/dev/null |
            awk '{ for (i = 1; i <= NF; i++) { v = $i; if (v < 0) v = -v; if (v > m) m = v } } END { printf "%d", m + 0 }')"
        dbfs="$(awk -v p="${peak}" 'BEGIN { if (p <= 0) print "-inf"; else printf "%.1f", 20 * log(p / 32768) / log(10) }')"
        echo "  Captured peak: ${peak} (${dbfs} dBFS)"
        if [[ "${peak}" -ge 100 ]]; then
            ok "microphone captured a signal through PipeWire (peak ${peak}, ${dbfs} dBFS)"
        elif [[ "${peak}" -eq 0 ]]; then
            bad "microphone captured a signal through PipeWire (silence — check the input source is not muted: wpctl status)"
        else
            bad "microphone captured a signal through PipeWire (very low — peak ${peak}, ${dbfs} dBFS)"
        fi
    else
        bad "microphone capture through PipeWire (arecord -D pipewire failed)"
    fi
    rm -f "${mic_raw}"
else
    bad "alsa-utils tools available (speaker-test, arecord)"
fi

# --- Secrets, polkit, portals, removable media ------------------------------

echo
echo "Secrets, polkit, portals and removable media:"
if command -v gnome-keyring-daemon >/dev/null 2>&1; then
    ok "gnome-keyring-daemon available (PAM unlock in Phase 5, D-88)"
else
    bad "gnome-keyring-daemon available (gnome-keyring)"
fi
check "polkit agent installed (hyprpolkitagent, starts in Phase 4, D-83)" \
    pacman -Q hyprpolkitagent
check "portals installed (xdg-desktop-portal, -hyprland, -gtk; used in Phase 4, D-84)" \
    pacman -Q xdg-desktop-portal xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
check "removable-media helper installed (udiskie; starts with the session in Phase 4, D-86)" \
    pacman -Q udiskie

# --- Manual checks still required -------------------------------------------

echo
echo "Interactive checks still required (docs/how/03-system-services.md):"
echo "  [ ] Bluetooth pairing, connect and disconnect via bluetoothctl (BLUE-1, D-90):"
echo "        bash common/scripts/services-checks.sh"
echo "  [ ] Bluetooth rfkill soft-block/unblock (D-62 follow-up):"
echo "        bash common/scripts/services-checks.sh"
echo "  [ ] Headphone plug/unplug hotplug updates PipeWire devices (AUD-3):"
echo "        bash common/scripts/services-checks.sh"
echo "  [ ] Wi-Fi connect via nmcli/nmtui with a stored profile (NET-1, NET-3):"
echo "        nmcli device wifi connect \"<SSID>\" --ask"
echo "  [ ] gnome-keyring PAM unlock: configured with greetd in Phase 5 (D-88)"
echo "  [ ] hyprpolkitagent and udiskie start with the Hyprland session in Phase 4 (D-83, D-86)"

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} automated checks passed, 0 failed — complete the interactive checks above to close Phase 3."
    exit 0
fi
echo "Done: ${pass} automated checks passed, ${fail} failed — Phase 3 system services are not complete yet."
exit 1
