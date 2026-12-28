#!/usr/bin/env bash
# audio-mixer.sh — Phase 3 device overlay: persist the ALC3254 mixer quirk (D-87)
#
# Decisions: D-61 (kernel-default HDA + ALC3254; Master 100 % + Auto-Mute Mode
# Disabled required), D-87 (quirk persisted by the device overlay).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash hardware/dell-latitude-5300/scripts/audio-mixer.sh
#   (called by common/scripts/system-services.sh with NO_REPORT=1)
#
# Applies the mixer settings the ALC3254 needs (Master 100 %, Auto-Mute Mode
# Disabled), stores them with `alsactl store` so alsa-restore.service restores
# them at every boot, and reports the resulting state. Idempotent; needs sudo
# for alsactl store and enabling alsa-restore.service.
#
# Output is also saved to docs/hardware/dell-latitude-5300/reports/<date>-audio-mixer.txt
# in the checkout, so the run can be committed and reviewed. NO_REPORT=1 skips
# this; REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEVICE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
command -v amixer >/dev/null 2>&1 && command -v alsactl >/dev/null 2>&1 ||
    die "alsa-utils (amixer, alsactl) is missing — run: bash common/scripts/system-services.sh"

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE3_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${DEVICE_DIR}/../../docs/hardware/dell-latitude-5300/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-audio-mixer.txt"
        commit="$(git -C "${DEVICE_DIR}/../.." rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 3 — audio mixer quirk (Dell Latitude 5300, D-87)\n'
            printf 'generated: %s\nscript: hardware/dell-latitude-5300/scripts/audio-mixer.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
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

# --- ALC3254 card -----------------------------------------------------------

card=""
for c in /proc/asound/card*; do
    [[ -d "${c}" ]] || continue
    if grep -qs 'ALC3254' "${c}"/codec* 2>/dev/null; then
        card="${c##*card}"
        break
    fi
done

[[ -n "${card}" ]] || die "no Realtek ALC3254 sound card found under /proc/asound (D-61)"
echo "Phase 3 — audio mixer quirk (Dell Latitude 5300, card ${card}, D-61/D-87)"
echo

# --- Apply the quirk --------------------------------------------------------

if amixer -c "${card}" sset Master 100% unmute >/dev/null 2>&1; then
    echo "  [SET] Master → 100%, unmuted"
else
    die "could not set Master to 100% on card ${card}"
fi

if amixer -c "${card}" sset 'Auto-Mute Mode' Disabled >/dev/null 2>&1; then
    echo "  [SET] Auto-Mute Mode → Disabled"
else
    die "could not set 'Auto-Mute Mode' to Disabled on card ${card}"
fi

# --- Persist the state (alsactl store + alsa-restore.service) ---------------

echo
echo "Storing the mixer state with sudo alsactl store (restored at boot by alsa-restore.service):"
sudo alsactl store

if systemctl list-unit-files alsa-restore.service >/dev/null 2>&1; then
    if systemctl is-enabled --quiet alsa-restore.service 2>/dev/null; then
        echo "  alsa-restore.service already enabled"
    elif sudo systemctl enable alsa-restore.service >/dev/null 2>&1; then
        echo "  alsa-restore.service enabled"
    else
        echo "  note: alsa-restore.service could not be enabled (static unit — started by sysinit.target)"
    fi
else
    echo "  warning: alsa-restore.service not found — the stored mixer state may not be restored at boot" >&2
fi

# --- Verify the current state -----------------------------------------------

echo
master_state="$(amixer -c "${card}" sget Master 2>/dev/null || true)"
automute_state="$(amixer -c "${card}" sget 'Auto-Mute Mode' 2>/dev/null || true)"

if grep -q '\[100%\]' <<<"${master_state}" && grep -q '\[on\]' <<<"${master_state}"; then
    echo "  [PASS] Master is 100% and unmuted"
    status=0
else
    echo "  [FAIL] Master is not 100% unmuted"
    status=1
fi

if grep -q 'Disabled' <<<"${automute_state}"; then
    echo "  [PASS] Auto-Mute Mode is Disabled"
else
    echo "  [FAIL] Auto-Mute Mode is not Disabled"
    status=1
fi

if sudo test -f /var/lib/alsa/asound.state; then
    echo "  [PASS] /var/lib/alsa/asound.state written (persisted state)"
else
    echo "  [FAIL] /var/lib/alsa/asound.state missing"
    status=1
fi

echo
if [[ "${status}" -eq 0 ]]; then
    echo "Audio mixer quirk applied and persisted (D-61, D-87)."
else
    echo "Audio mixer quirk is not in the expected state — check the mixer controls above." >&2
fi
exit "${status}"
