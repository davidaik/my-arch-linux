#!/usr/bin/env bash
# hardware.sh — Phase 2: Hardware enablement (Dell Latitude 5300)
#
# Decisions: D-59 (firmware/microcode), D-60 (graphics), D-61 (HDA audio),
# D-62 (Bluetooth), D-63 (s2idle), D-64 (charge threshold), D-69 (package location).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash hardware/dell-latitude-5300/scripts/hardware.sh
#
# Installs the device package list (D-69), applies the charge threshold
# (charge_control_end_threshold = 80 only, D-64) and prints the manual hardware
# checks that still have to be run by hand. Idempotent: re-running is safe.
# System-level steps use sudo.
#
# Output is also saved to docs/hardware/dell-latitude-5300/reports/<date>-hardware.txt
# in the checkout, so the run can be committed and reviewed. NO_REPORT=1 skips
# this; REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEVICE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
DEPS="${DEVICE_DIR}/dependencies/hardware.txt"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE2_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    repo_root="$(cd "${DEVICE_DIR}/../.." && pwd)"
    report_dir="${REPORT_DIR:-${repo_root}/docs/hardware/dell-latitude-5300/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-hardware.txt"
        commit="$(git -C "${repo_root}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 2 — hardware enablement (Dell Latitude 5300)\n'
            printf 'generated: %s\nscript: hardware/dell-latitude-5300/scripts/hardware.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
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

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"

# --- Packages (D-59, D-60, D-61, D-69) --------------------------------------

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

(( ${#packages[@]} > 0 )) || die "no packages listed in ${DEPS}"

echo "Phase 2 — Hardware enablement (Dell Latitude 5300)"
echo
echo "Installing device packages from hardware/$(basename "${DEVICE_DIR}")/dependencies/hardware.txt (${#packages[@]}):"
printf '  %s\n' "${packages[@]}"
echo

sudo pacman -Syu --needed "${packages[@]}"

# --- Charge threshold (D-64) ------------------------------------------------

echo
battery=""
for candidate in /sys/class/power_supply/BAT*; do
    [[ -d "${candidate}" ]] || continue
    if [[ -f "${candidate}/charge_control_end_threshold" ]]; then
        battery="${candidate}"
        break
    fi
done

if [[ -f /etc/my-arch-linux/charge-limit ]]; then
    # Set by power.sh and Settings → Power from then on (D-343).
    echo "Charge limit already managed by power.sh: $(cat /etc/my-arch-linux/charge-limit)"
elif [[ -z "${battery}" ]]; then
    echo "warning: no battery with charge_control_end_threshold found — skipping threshold (D-64)" >&2
else
    end_file="${battery}/charge_control_end_threshold"
    current="$(cat "${end_file}" 2>/dev/null || true)"
    if [[ "${current}" == "80" ]]; then
        echo "Charge threshold already set: $(basename "${battery}") end = 80 (D-64)."
    else
        echo "Setting charge threshold: $(basename "${battery}") end = 80 (was '${current:-unknown}', D-64)."
        echo 80 | sudo tee "${end_file}" >/dev/null
    fi
    echo "  (start threshold left at firmware default: $(cat "${battery}/charge_control_start_threshold" 2>/dev/null || echo 'n/a'); persistence is Phase 9)"
fi

# --- Next steps -------------------------------------------------------------

echo
echo "Packages installed and charge threshold applied."
echo
echo "Manual checks still required (docs/how/02-hardware.md):"
echo "  - audio: speaker playback, headphone jack detection, microphone recording"
echo "  - suspend/resume: systemctl suspend; wake via lid, keyboard and power button"
echo "  - Fn keys: capture volume, mic-mute and brightness key events (wev or libinput debug-events)"
echo "  - external monitor: plug one in and note the connector (HDMI-A-1 / DP-1 / HDMI-A-2)"
echo "  - battery replacement: re-check health, supply name and threshold files after fitting it"
echo
echo "Automated verification: bash verify.sh"
echo "Current hardware facts: bash hardware/dell-latitude-5300/scripts/inventory.sh"
