#!/usr/bin/env bash
# power.sh — Phase 9: power profiles, charge threshold and low-battery warning
#
# Decisions: D-05 (power-profiles-daemon), D-41 (80% charge threshold),
# D-80 (low-battery warning), D-117 (PPD/UPower from Phase 6),
# D-158…D-160 (Phase 9 HOW decisions).
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo:
#   bash common/scripts/power.sh   (or: bash install.sh)
#
# Installs the Phase 9 power packages from common/dependencies/power.txt,
# ensures upower.service and power-profiles-daemon.service are enabled, installs
# the charge-threshold service (POWER-3/5: applies the limit of
# /etc/my-arch-linux/charge-limit, 80% by default, at boot and after resume on
# any battery that exposes charge_control_end_threshold, no-op otherwise) with
# the polkit action Settings → Power changes it through (POWER-10, D-343),
# adds the configurable low-battery thresholds to
# ~/.config/quickshell-state/settings.json (POWER-6, D-160) and restows the
# `quickshell` package so BatteryAlert.qml is linked. Idempotent: re-running is
# safe. System steps use sudo.
#
# Output is also saved to docs/reports/<date>-power.txt in the checkout, so the
# run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/power.txt"
STOW_DIR="${COMMON_DIR}/config"
STATE_DIR="${HOME}/.config/quickshell-state"

THRESHOLD_LIMIT=80
THRESHOLD_SCRIPT="/usr/local/lib/my-arch-linux/battery-charge-threshold.sh"
THRESHOLD_UNIT="/etc/systemd/system/battery-charge-threshold.service"
THRESHOLD_POLICY="/usr/share/polkit-1/actions/org.my-arch-linux.charge-limit.policy"
THRESHOLD_CONFIG="/etc/my-arch-linux/charge-limit"
SYSTEM_DIR="${COMMON_DIR}/system"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE9_POWER_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-power.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 9 — power (profiles, charge threshold, low-battery warning)\n'
            printf 'generated: %s\nscript: common/scripts/power.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE9_POWER_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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
[[ -f "${SYSTEM_DIR}/battery-charge-threshold.sh" ]] ||
    die "missing common/system — run this from a checkout of the repo"
[[ -f "${COMMON_DIR}/config/quickshell/.config/quickshell/shell/BatteryAlert.qml" ]] ||
    die "missing BatteryAlert.qml — run this from a checkout of the repo"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — system steps use sudo"
command -v pacman >/dev/null 2>&1 || die "pacman not found — not an Arch system?"
command -v sudo >/dev/null 2>&1 || die "sudo not found — run this as the sudo user"

echo "Phase 9 — power"
echo

# --- Packages (POWER-1/4/6, D-158) ------------------------------------------

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

(( ${#packages[@]} > 0 )) || die "no packages listed in ${DEPS}"

echo "Installing power packages from common/dependencies/power.txt (${#packages[@]}):"
printf '  %s\n' "${packages[@]}"
echo

sudo pacman -Syu --needed "${packages[@]}"

# --- Services (POWER-1/4) ---------------------------------------------------

echo
echo "Ensuring UPower and power-profiles-daemon are enabled and running (POWER-1/4):"
for unit in upower.service power-profiles-daemon.service; do
    if systemctl list-unit-files "${unit}" >/dev/null 2>&1; then
        sudo systemctl enable --now "${unit}"
        printf '  %s: %s / %s\n' "${unit}" \
            "$(systemctl is-enabled "${unit}" 2>/dev/null || echo unknown)" \
            "$(systemctl is-active "${unit}" 2>/dev/null || echo unknown)"
    else
        echo "  [warn] ${unit} not found — is the package installed?"
    fi
done
if command -v powerprofilesctl >/dev/null 2>&1; then
    echo "  active PPD profile: $(powerprofilesctl get 2>/dev/null || echo unknown)"
fi

# --- Charge threshold service (POWER-3/5, D-41, D-159) ----------------------

echo
echo "Installing the charge-threshold service (D-41, D-343):"

sudo install -D -m 0755 "${SYSTEM_DIR}/battery-charge-threshold.sh" "${THRESHOLD_SCRIPT}"
echo "  ${THRESHOLD_SCRIPT}"
# Lets Settings → Power change the limit without a password (POWER-10, D-343).
sudo install -D -m 0644 "${SYSTEM_DIR}/org.my-arch-linux.charge-limit.policy" "${THRESHOLD_POLICY}"
echo "  ${THRESHOLD_POLICY}"
# The limit chosen in Settings is kept on a re-run.
if [[ ! -f "${THRESHOLD_CONFIG}" ]]; then
    sudo install -d -m 0755 "$(dirname "${THRESHOLD_CONFIG}")"
    echo "${THRESHOLD_LIMIT}" | sudo tee "${THRESHOLD_CONFIG}" >/dev/null
    sudo chmod 0644 "${THRESHOLD_CONFIG}"
fi
echo "  ${THRESHOLD_CONFIG}: $(cat "${THRESHOLD_CONFIG}")"

sudo tee "${THRESHOLD_UNIT}" >/dev/null <<EOF
# ${THRESHOLD_UNIT} — written by common/scripts/power.sh
# (Phase 9, POWER-3/5, D-41, D-159).
#
# Runs at boot and again after suspend/hibernate so the limit survives a
# firmware reset on resume. ConditionPathExistsGlob makes it a no-op on
# hardware without a charge threshold.
[Unit]
Description=Apply the battery charge limit (POWER-3, D-41)
ConditionPathExistsGlob=/sys/class/power_supply/BAT*/charge_control_end_threshold
After=multi-user.target suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target

[Service]
Type=oneshot
ExecStart=${THRESHOLD_SCRIPT} apply

[Install]
WantedBy=multi-user.target suspend.target hibernate.target hybrid-sleep.target suspend-then-hibernate.target
EOF
sudo chmod 0644 "${THRESHOLD_UNIT}"
echo "  ${THRESHOLD_UNIT}"

sudo systemctl daemon-reload
sudo systemctl enable battery-charge-threshold.service
sudo systemctl start battery-charge-threshold.service ||
    echo "  [warn] the limit could not be applied — see: systemctl status battery-charge-threshold" >&2
echo "  enabled: $(systemctl is-enabled battery-charge-threshold.service 2>/dev/null || echo unknown)"

echo
echo "Charge threshold on this machine:"
threshold_found=0
for bat in /sys/class/power_supply/BAT*; do
    [[ -d "${bat}" ]] || continue
    file="${bat}/charge_control_end_threshold"
    if [[ -r "${file}" ]]; then
        threshold_found=1
        echo "  $(basename "${bat}") end = $(cat "${file}" 2>/dev/null || echo '?'), mode: $(cat "${bat}/charge_types" 2>/dev/null || echo n/a)"
    fi
done
if (( threshold_found == 0 )); then
    echo "  no battery exposes charge_control_end_threshold — the service is a no-op"
    echo "  here (record this for the device in docs/hardware/<device>/README.md, POWER-3)"
fi

# --- Low-battery thresholds in settings.json (POWER-6, D-160) ---------------

echo
echo "Ensuring the low-battery thresholds in ${STATE_DIR}/settings.json (POWER-6, D-160):"
mkdir -p "${STATE_DIR}"
if [[ ! -f "${STATE_DIR}/settings.json" ]]; then
    printf '{\n  "batteryLowThreshold": 15,\n  "batteryCriticalThreshold": 7,\n  "batteryFullThreshold": 101,\n  "batteryAutomaticSuspend": true,\n  "batterySuspendThreshold": 3,\n  "batterySounds": false\n}\n' \
        >"${STATE_DIR}/settings.json"
    echo "  settings.json created with defaults 15% / 7% (auto-suspend 3%, full 101%)"
elif command -v jq >/dev/null 2>&1; then
    before="$(jq -c '{batteryLowThreshold, batteryCriticalThreshold, batteryFullThreshold, batteryAutomaticSuspend, batterySuspendThreshold, batterySounds}' "${STATE_DIR}/settings.json" 2>/dev/null || true)"
    updated="$(jq '.batteryLowThreshold //= 15 | .batteryCriticalThreshold //= 7 | .batteryFullThreshold //= 101 | .batteryAutomaticSuspend //= true | .batterySuspendThreshold //= 3 | .batterySounds //= false' "${STATE_DIR}/settings.json")"
    # In-place write (same inode) so the shell's FileView watcher sees it.
    printf '%s\n' "${updated}" >"${STATE_DIR}/settings.json.tmp" &&
        cat "${STATE_DIR}/settings.json.tmp" >"${STATE_DIR}/settings.json" &&
        rm -f "${STATE_DIR}/settings.json.tmp"
    after="$(jq -c '{batteryLowThreshold, batteryCriticalThreshold, batteryFullThreshold, batteryAutomaticSuspend, batterySuspendThreshold, batterySounds}' "${STATE_DIR}/settings.json" 2>/dev/null || true)"
    if [[ "${before}" == "${after}" ]]; then
        echo "  battery settings already present: low $(jq -r '.batteryLowThreshold' "${STATE_DIR}/settings.json")%, critical $(jq -r '.batteryCriticalThreshold' "${STATE_DIR}/settings.json")%, auto-suspend $(jq -r '.batteryAutomaticSuspend' "${STATE_DIR}/settings.json") at $(jq -r '.batterySuspendThreshold' "${STATE_DIR}/settings.json")%, full $(jq -r '.batteryFullThreshold' "${STATE_DIR}/settings.json")%, sounds $(jq -r '.batterySounds' "${STATE_DIR}/settings.json")"
    else
        echo "  thresholds added: ${after}"
    fi
else
    echo "  [warn] jq not found — cannot update settings.json (install it from shell.txt)"
fi

# --- Stow the shell package (BatteryAlert.qml, ShellSettings.qml) -----------

command -v stow >/dev/null 2>&1 || die "stow is missing — install it (part of hyprland.txt)"
echo
echo "Linking the stow package 'quickshell' into ${HOME} (BatteryAlert.qml):"
mkdir -p "${HOME}/.config"
stow --restow --target="${HOME}" --dir="${STOW_DIR}" quickshell
printf '  %s -> %s\n' "${HOME}/.config/quickshell/shell/BatteryAlert.qml" \
    "$(readlink -f "${HOME}/.config/quickshell/shell/BatteryAlert.qml")"

# --- Next steps -------------------------------------------------------------

echo
echo "Power installed."
echo
echo "Restart the shell so it loads BatteryAlert.qml (the shell-start.sh loop"
echo "restarts it automatically while Hyprland runs — D-114):"
echo "  pkill -f 'quickshell -c shell'"
echo "  # or log out and back in"
echo
echo "Then verify (from foot, Super+Return):"
echo "  cd $(printf '%q' "${REPO_ROOT}")"
echo "  bash common/scripts/verify-power.sh   # automated checks (incl. live session checks)"
echo "  bash common/scripts/power-checks.sh   # interactive checks (POWER-1…6)"
echo
echo "Notes:"
echo "  - battery-charge-threshold.service runs at boot and after every resume;"
echo "    limit in ${THRESHOLD_CONFIG} (Settings → Power), no-op without the sysfs file"
echo "  - low-battery warning thresholds live in ~/.config/quickshell-state/settings.json"
echo "    (batteryLowThreshold 15, batteryCriticalThreshold 7 — D-160)"
echo "  - PPD stays the only power-profile manager; switch profiles in the control center"