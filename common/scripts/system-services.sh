#!/usr/bin/env bash
# system-services.sh — Phase 3: System services
#
# Decisions: D-08 (NetworkManager, BlueZ, PipeWire + WirePlumber), D-83 (polkit
# agent), D-84 (portals), D-85 (audio packages), D-86 (udisks2 + udiskie),
# D-87 (device audio mixer quirk), D-88 (gnome-keyring packages now, PAM unlock
# in Phase 5), D-90 (BlueZ + bluetoothctl), D-91 (layout).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash common/scripts/system-services.sh   (or: bash install.sh)
#
# Installs the common service packages, enables NetworkManager, BlueZ, udisks2
# and systemd-timesyncd at boot, enables the PipeWire/WirePlumber user units for
# the invoking user, applies the device audio-mixer quirk when the device
# overlay provides one (D-87), and prints the checks that remain. Idempotent:
# re-running is safe. System-level steps use sudo; user audio units use
# systemctl --user.
#
# Output is also saved to docs/reports/<date>-system-services.txt in the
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

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE3_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-system-services.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 3 — system services\n'
            printf 'generated: %s\nscript: common/scripts/system-services.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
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

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — system steps use sudo and the audio units need systemctl --user"
command -v pacman >/dev/null 2>&1 || die "pacman not found — not an Arch system?"
command -v systemctl >/dev/null 2>&1 || die "systemctl not found — systemd is required"

echo "Phase 3 — System services"
echo

# --- Packages (D-83…D-90) ---------------------------------------------------

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

(( ${#packages[@]} > 0 )) || die "no packages listed in ${DEPS}"

echo "Installing common service packages from common/dependencies/system-services.txt (${#packages[@]}):"
printf '  %s\n' "${packages[@]}"
echo

sudo pacman -Syu --needed "${packages[@]}"

# --- System services --------------------------------------------------------

echo
echo "Enabling system services at boot (NetworkManager, BlueZ, udisks2, systemd-timesyncd):"
system_units=(
    NetworkManager.service
    bluetooth.service
    udisks2.service
    systemd-timesyncd.service
)
sudo systemctl enable --now "${system_units[@]}"
systemctl --no-pager --plain list-units --no-legend "${system_units[@]}" 2>/dev/null |
    sed 's/^/  /' || true

# --- Bluetooth rfkill (BLUE-1, D-90) ----------------------------------------

if command -v rfkill >/dev/null 2>&1; then
    if rfkill list bluetooth 2>/dev/null | grep -q 'Soft blocked: yes'; then
        echo
        echo "Unblocking Bluetooth (rfkill soft-blocked):"
        sudo rfkill unblock bluetooth
    fi
fi

# --- Device audio-mixer quirk (D-87) ----------------------------------------

vendor="$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || true)"
product="$(cat /sys/class/dmi/id/product_name 2>/dev/null || true)"
device=""
case "${vendor}:${product}" in
    "Dell Inc.:Latitude 5300"*) device="dell-latitude-5300" ;;
esac

mixer_script="${REPO_ROOT}/hardware/${device}/scripts/audio-mixer.sh"
echo
if [[ -n "${device}" && -f "${mixer_script}" ]]; then
    echo "Applying device audio-mixer quirk (${device}, D-87):"
    NO_REPORT=1 bash "${mixer_script}"
else
    echo "No device audio-mixer quirk for this machine (${vendor:-unknown} ${product:-unknown}) — skipping (D-87)."
fi

# --- Audio user services (AUD-1, D-85) --------------------------------------

echo
echo "Enabling PipeWire + WirePlumber user units for $(id -un):"
if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi
user_units=(
    pipewire.socket
    pipewire-pulse.socket
    wireplumber.service
)
# After installing the packages the user manager may not know the new units yet.
systemctl --user daemon-reload ||
    die "cannot reach the user systemd instance — log in at the TTY as $(id -un) and re-run"
systemctl --user enable --now "${user_units[@]}"
systemctl --user --no-pager --plain list-units --no-legend "${user_units[@]}" 2>/dev/null |
    sed 's/^/  /' || true

# --- Next steps -------------------------------------------------------------

echo
echo "System services installed and enabled."
echo
echo "Checks still required to close Phase 3 (docs/how/03-system-services.md):"
echo "  - Wi-Fi: connect with nmcli/nmtui (NET-1, NET-3) — bash common/scripts/verify-system-services.sh checks the connection"
echo "  - Bluetooth pairing, connect/disconnect (BLUE-1, D-90): bash common/scripts/services-checks.sh"
echo "  - Headphone plug/unplug hotplug (AUD-3): bash common/scripts/services-checks.sh"
echo "  - gnome-keyring PAM unlock is configured with greetd in Phase 5 (D-88)"
echo "  - hyprpolkitagent and udiskie start with the Hyprland session in Phase 4 (D-83, D-86)"
echo
echo "Automated verification: bash verify.sh"
