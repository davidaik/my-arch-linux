#!/usr/bin/env bash
# verify-power.sh — check Phase 9 (power)
#
# Decisions: D-05 (power-profiles-daemon), D-41 (80% charge threshold),
# D-80 (low-battery warning), D-158…D-160 (Phase 9 HOW decisions).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash verify.sh                            # entry point — Phases 1–9
#   bash common/scripts/verify-power.sh       # this script directly
#   # inside the Hyprland session the live checks run too
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero
# if any fail. Checks POWER-1/2 (PPD is the single profile manager, profile
# switching in the control center and the bar indicator), POWER-3/5 (the
# charge-threshold systemd service applies 80% at boot and after resume, no-op
# on hardware without the sysfs file), POWER-4 (battery details in the bar and
# control center) and POWER-6 (low-battery warning in the shell, thresholds in
# one place). Lists the interactive checks that remain (power-checks.sh).
#
# Output is also saved to docs/reports/<date>-verify-power.txt in the checkout,
# so the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/power.txt"
STOW_DIR="${COMMON_DIR}/config"
QS_REPO="${STOW_DIR}/quickshell/.config/quickshell"
STATE_DIR="${HOME}/.config/quickshell-state"

# shell.log from the last successful load of the shell on. The shell reloads on
# every saved file, so older errors are from edits that are fixed by now; a
# failed reload after that load is still included.
current_shell_log() {
    awk '/Launching config|Reloading configuration/ { start = NR }
        /Configuration Loaded/ { from = start }
        { line[NR] = $0 }
        END { for (i = (from ? from : 1); i <= NR; i++) print line[i] }' \
        "${STATE_DIR}/shell.log" 2>/dev/null
}
THRESHOLD_SCRIPT="/usr/local/lib/my-arch-linux/battery-charge-threshold.sh"
THRESHOLD_UNIT="/etc/systemd/system/battery-charge-threshold.service"
THRESHOLD_POLICY="/usr/share/polkit-1/actions/org.my-arch-linux.charge-limit.policy"
THRESHOLD_CONFIG="/etc/my-arch-linux/charge-limit"
SYSTEM_DIR="${COMMON_DIR}/system"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root)"
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"
[[ -d "${QS_REPO}/shell" ]] ||
    die "missing shell QML in ${QS_REPO}/shell — run this from a checkout of the repo"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE9_POWER_VERIFY_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-power.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 9 — verify power\n'
            printf 'generated: %s\nscript: common/scripts/verify-power.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE9_POWER_VERIFY_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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

file_grep() { # $1 = description, $2 = extended regex, $3... = files/dirs
    local desc="$1" pattern="$2"
    shift 2
    if grep -REqs -- "${pattern}" "$@"; then
        ok "${desc}"
    else
        bad "${desc} (pattern '${pattern}' not found in $*)"
    fi
}

printf 'Verifying Phase 9 — power\n'
echo

# --- Dependency list and packages -------------------------------------------

echo
echo "Dependencies and packages:"
if [[ -f "${DEPS}" ]]; then
    ok "power dependency list present (common/dependencies/power.txt)"
else
    bad "power dependency list present (common/dependencies/power.txt)"
fi
if command -v pacman >/dev/null 2>&1; then
    check "power packages installed (power-profiles-daemon, upower, libnotify)" \
        pacman -T power-profiles-daemon upower libnotify
else
    note "pacman not available — skipped the package check"
fi

# --- POWER-1: PPD is the single power-profile manager -----------------------

echo
echo "POWER-1 — power-profiles-daemon is the single profile manager:"
if command -v powerprofilesctl >/dev/null 2>&1; then
    check "powerprofilesctl available (POWER-1)" powerprofilesctl get
    if powerprofilesctl list 2>/dev/null | grep -q 'power-saver' &&
        powerprofilesctl list 2>/dev/null | grep -q 'balanced' &&
        powerprofilesctl list 2>/dev/null | grep -q 'performance'; then
        ok "PPD lists the three profiles: power-saver, balanced, performance"
    else
        bad "PPD lists the three profiles: power-saver, balanced, performance"
    fi
    profile="$(powerprofilesctl get 2>/dev/null || true)"
    case "${profile}" in
        power-saver|balanced|performance) ok "active PPD profile is valid (${profile})" ;;
        *) bad "active PPD profile is valid (got '${profile:-unknown}')" ;;
    esac
else
    bad "powerprofilesctl available (install power-profiles-daemon)"
fi
check "power-profiles-daemon.service enabled" systemctl is-enabled power-profiles-daemon.service
check "power-profiles-daemon.service active" systemctl is-active power-profiles-daemon.service
if systemctl is-active --quiet tlp.service 2>/dev/null; then
    bad "no TLP running alongside PPD (POWER-1)"
else
    ok "no TLP running alongside PPD (POWER-1)"
fi
if systemctl is-active --quiet auto-cpufreq.service 2>/dev/null; then
    bad "no auto-cpufreq running alongside PPD (POWER-1)"
else
    ok "no auto-cpufreq running alongside PPD (POWER-1)"
fi
check "upower.service enabled (battery state, POWER-4)" systemctl is-enabled upower.service
check "upower.service active (battery state, POWER-4)" systemctl is-active upower.service

# --- POWER-2: profile switching in the control center and bar ---------------

echo
echo "POWER-2 — profile switch in the control center and bar indicator:"
CC="${QS_REPO}/shell/ControlCenter.qml"
BAR="${QS_REPO}/shell/BatteryProfile.qml"
BAR_UTIL="${QS_REPO}/shell/UtilButtons.qml"
file_grep "control center sets the PPD profile (POWER-2)" \
    'PowerProfiles\.profile = PowerProfile\.PowerSaver' "${CC}"
file_grep "control center imports Quickshell.Services.UPower for PowerProfiles (POWER-2, D-183)" \
    '^import Quickshell\.Services\.UPower$' "${CC}"
file_grep "control center offers balanced" \
    'PowerProfiles\.profile = PowerProfile\.Balanced' "${CC}"
file_grep "control center offers performance (gated by hasPerformanceProfile)" \
    'PowerProfiles\.hasPerformanceProfile' "${CC}"
file_grep "control center marks the active profile" \
    'PowerProfiles\.profile === PowerProfile\.Balanced' "${CC}"
file_grep "bar profile toggle reads the active PPD profile (BAR-11, POWER-2, D-170)" \
    'PowerProfiles\.profile' "${BAR_UTIL}"

# --- POWER-3/5: charge-threshold service ------------------------------------

echo
echo "POWER-3/5 — charge threshold applied at boot and after resume (D-41, D-159):"
if [[ -f "${THRESHOLD_SCRIPT}" ]]; then
    ok "threshold script installed (${THRESHOLD_SCRIPT})"
    check "threshold script is executable" test -x "${THRESHOLD_SCRIPT}"
    check "threshold script matches the repo (POWER-10, D-343)" \
        cmp "${SYSTEM_DIR}/battery-charge-threshold.sh" "${THRESHOLD_SCRIPT}"
else
    bad "threshold script installed (${THRESHOLD_SCRIPT}) — run: bash common/scripts/power.sh"
fi
check "polkit action for the charge limit matches the repo (POWER-10, D-343)" \
    cmp "${SYSTEM_DIR}/org.my-arch-linux.charge-limit.policy" "${THRESHOLD_POLICY}"
limit="$(cat "${THRESHOLD_CONFIG}" 2>/dev/null || true)"
if [[ "${limit}" == "off" || "${limit}" =~ ^[5-9][0-9]$ ]]; then
    ok "charge limit saved in ${THRESHOLD_CONFIG} (${limit})"
else
    bad "charge limit saved in ${THRESHOLD_CONFIG} (got '${limit:-none}') — run: bash common/scripts/power.sh"
fi
if [[ -f "${THRESHOLD_UNIT}" ]]; then
    ok "threshold unit installed (${THRESHOLD_UNIT})"
    file_grep "unit runs the threshold script" \
        "ExecStart=${THRESHOLD_SCRIPT} apply" "${THRESHOLD_UNIT}"
    file_grep "unit is ordered after suspend/hibernate targets (re-apply on resume)" \
        '^After=.*suspend\.target' "${THRESHOLD_UNIT}"
    file_grep "unit runs at boot (multi-user.target)" \
        'WantedBy=.*multi-user\.target' "${THRESHOLD_UNIT}"
    file_grep "unit is re-run after suspend/hibernate (suspend.target)" \
        'WantedBy=.*suspend\.target' "${THRESHOLD_UNIT}"
    file_grep "unit is a no-op without a threshold file (ConditionPathExistsGlob)" \
        'ConditionPathExistsGlob=/sys/class/power_supply/BAT\*/charge_control_end_threshold' "${THRESHOLD_UNIT}"
    check "threshold unit enabled" systemctl is-enabled battery-charge-threshold.service
    if [[ -L /etc/systemd/system/multi-user.target.wants/battery-charge-threshold.service ]]; then
        ok "boot wants link present (multi-user.target.wants)"
    else
        bad "boot wants link present (multi-user.target.wants)"
    fi
    if [[ -L /etc/systemd/system/suspend.target.wants/battery-charge-threshold.service ]]; then
        ok "resume wants link present (suspend.target.wants)"
    else
        bad "resume wants link present (suspend.target.wants)"
    fi
else
    bad "threshold unit installed (${THRESHOLD_UNIT}) — run: bash common/scripts/power.sh"
fi
threshold_found=0
for bat in /sys/class/power_supply/BAT*; do
    [[ -d "${bat}" ]] || continue
    file="${bat}/charge_control_end_threshold"
    [[ -r "${file}" ]] || continue
    threshold_found=1
    value="$(cat "${file}" 2>/dev/null || true)"
    types="$(cat "${bat}/charge_types" 2>/dev/null || true)"
    if [[ "${limit}" == "off" ]]; then
        note "$(basename "${bat}"): charge limit is off in Settings → Power"
        continue
    fi
    if [[ "${value}" == "${limit}" ]]; then
        ok "$(basename "${bat}") charge_control_end_threshold = ${limit} (POWER-3)"
    else
        bad "$(basename "${bat}") charge_control_end_threshold = ${value:-unknown}, expected ${limit:-a saved limit}"
    fi
    if [[ "${types}" == *Custom* ]]; then
        # Dell firmware ignores the threshold in every other mode (D-343).
        if [[ "${types}" == *"[Custom]"* ]]; then
            ok "$(basename "${bat}") charging mode is Custom, so the limit is followed (D-343)"
        else
            bad "$(basename "${bat}") charging mode is Custom (got: ${types}) — run: bash common/scripts/power.sh"
        fi
    fi
done
if (( threshold_found == 0 )); then
    note "no battery exposes charge_control_end_threshold — the service is a no-op on this hardware (POWER-3: record it in the device README)"
fi

# --- POWER-4: battery details in the bar and its tooltip --------------------

echo
echo "POWER-4 — battery details in the bar and the battery tooltip:"
TOOLTIP="${QS_REPO}/shell/BatteryTooltip.qml"
file_grep "bar shows battery percentage from UPower" \
    'battery\.percentage \* 100' "${BAR}"
file_grep "bar shows charging state" \
    'UPowerDeviceState\.Charging' "${BAR}"
file_grep "battery tooltip reads UPower.displayDevice (POWER-4, D-178)" \
    'UPower\.displayDevice' "${TOOLTIP}"
file_grep "battery tooltip shows time to empty/full" \
    'timeToEmpty|timeToFull' "${TOOLTIP}"
file_grep "battery tooltip shows the charge/discharge rate" \
    'changeRate' "${TOOLTIP}"
file_grep "battery tooltip shows battery health" \
    'healthPercentage|Health:' "${TOOLTIP}"
file_grep "battery tooltip mirrors the dots rows (Fully charged/Charging/Discharging)" \
    'Fully charged|Charging:|Discharging:' "${TOOLTIP}"
file_grep "bar battery indicator hover opens the tooltip (D-178)" \
    'showBatteryTooltip' "${BAR}"
file_grep "battery tooltip opens on the hovered bar's screen (D-178)" \
    'batteryTooltipScreen' "${QS_REPO}/shell/ShellState.qml"
if grep -Eqs 'UPower\.|batteryStateText|batteryTimeText|charge_control_end_threshold|Charge limit' "${CC}"; then
    bad "control center no longer shows a battery details card (POWER-4, D-178, D-183)"
else
    ok "control center no longer shows a battery details card (POWER-4, D-178, D-183)"
fi

# --- POWER-6: low-battery warning (D-80, D-160) -----------------------------

echo
echo "POWER-6 — low-battery warning in the shell (D-80, D-160):"
ALERT="${QS_REPO}/shell/BatteryAlert.qml"
SETTINGS_QML="${QS_REPO}/shell/ShellSettings.qml"
if [[ -f "${ALERT}" ]]; then
    ok "BatteryAlert.qml present"
    file_grep "warning reads UPower.displayDevice" 'UPower\.displayDevice' "${ALERT}"
    file_grep "UPower percentage fraction scaled to 0…100" 'battery\.percentage \* 100' "${ALERT}"
    file_grep "thresholds come from ShellSettings.batteryLowThreshold" \
        'ShellSettings\.batteryLowThreshold' "${ALERT}"
    file_grep "thresholds come from ShellSettings.batteryCriticalThreshold" \
        'ShellSettings\.batteryCriticalThreshold' "${ALERT}"
    file_grep "low warning title" '"Low battery"' "${ALERT}"
    file_grep "critical warning title" '"Battery critical"' "${ALERT}"
    file_grep "warnings warn to connect the charger" 'connect the charger' "${ALERT}"
    file_grep "warnings go through notify-send (shell notification server/history)" \
        '"notify-send"' "${ALERT}"
    file_grep "critical uses critical urgency" '"critical"' "${ALERT}"
    file_grep "charging resets/re-arms the warning (POWER-6 acceptance)" \
        'warnedLevel = ""' "${ALERT}"
    file_grep "charger/above-threshold clears the warning (clearWarning, D-167)" \
        'function clearWarning\(' "${ALERT}"
    file_grep "clearWarning dismisses the Power notifications (POWER-6, D-167)" \
        'ShellState\.dismissAppNotifications\("Power"\)' "${ALERT}"
    file_grep "charging branch calls clearWarning" \
        'if \(charging \|\| !discharging\) \{' "${ALERT}"
    file_grep "one warning per level (no repeat per percentage tick)" \
        'warnedLevel !== "critical"' "${ALERT}"
else
    bad "BatteryAlert.qml present (${ALERT}) — run: bash common/scripts/power.sh"
fi
file_grep "ShellState dismisses an app's notifications (D-167)" \
    'function dismissAppNotifications\(appName\)' "${QS_REPO}/shell/ShellState.qml"
file_grep "popups come from history, so a dismissed warning closes its popup (D-167, D-313)" \
    'popupEntries: history\.filter' "${QS_REPO}/shell/ShellState.qml"
file_grep "ShellSettings default low threshold 15% (D-160)" \
    'property int batteryLowThreshold: 15' "${SETTINGS_QML}"
file_grep "ShellSettings default critical threshold 7% (D-160)" \
    'property int batteryCriticalThreshold: 7' "${SETTINGS_QML}"
file_grep "ShellSettings loads the low threshold from settings.json" \
    'p\.batteryLowThreshold' "${SETTINGS_QML}"
file_grep "ShellSettings loads the critical threshold from settings.json" \
    'p\.batteryCriticalThreshold' "${SETTINGS_QML}"
file_grep "ShellSettings persists the thresholds in settings.json" \
    'batteryLowThreshold: batteryLowThreshold' "${SETTINGS_QML}"
file_grep "shell root instantiates BatteryAlert" \
    '^[[:space:]]*BatteryAlert \{' "${QS_REPO}/shell/shell.qml"
file_grep "full-charge warning reads ShellSettings.batteryFullThreshold (D-196)" \
    'batteryFullThreshold|fullThreshold' "${ALERT}"
file_grep "automatic suspend reads the ShellSettings battery switches (D-196)" \
    'batteryAutomaticSuspend|batterySuspendThreshold|suspendProc' "${ALERT}"
file_grep "battery Sounds switch plays freedesktop sounds via pw-play (D-196)" \
    'batterySounds|pw-play' "${ALERT}"
file_grep "power.txt lists sound-theme-freedesktop for battery sounds (D-196)" \
    '^sound-theme-freedesktop$' "${DEPS}"

if [[ -f "${STATE_DIR}/settings.json" ]]; then
    if command -v jq >/dev/null 2>&1 &&
        jq -e '(.batteryLowThreshold | type == "number") and (.batteryCriticalThreshold | type == "number")' \
            "${STATE_DIR}/settings.json" >/dev/null 2>&1; then
        ok "settings.json holds thresholds: low $(jq -r '.batteryLowThreshold' "${STATE_DIR}/settings.json")%, critical $(jq -r '.batteryCriticalThreshold' "${STATE_DIR}/settings.json")%"
    else
        bad "settings.json holds numeric thresholds (run: bash common/scripts/power.sh)"
    fi
else
    bad "settings.json exists in ${STATE_DIR} (run: bash common/scripts/power.sh)"
fi

# --- Settings → Power (D-342, D-343) ----------------------------------------

echo
echo "POWER-7…10 — Settings → Power:"
PAGE="${QS_REPO}/shell/PowerPage.qml"
POLICY="${QS_REPO}/shell/PowerPolicy.qml"
file_grep "Power is a page of the Settings window" 'PowerPage \{' "${QS_REPO}/shell/settings.qml"
file_grep "shell root instantiates PowerPolicy" '^[[:space:]]*PowerPolicy \{' "${QS_REPO}/shell/shell.qml"
file_grep "the page switches the power mode" 'PowerProfiles\.profile = ' "${PAGE}"
file_grep "a mode per power source (POWER-7)" 'powerProfileBattery : ShellSettings\.powerProfileAc' "${POLICY}"
file_grep "Power saver at low battery (POWER-8)" 'powerSaverOnLow' "${POLICY}"
file_grep "the charge limit goes through charge-limit.sh (POWER-10)" 'charge-limit\.sh' "${PAGE}"
file_grep "battery warnings are on the Power page" 'setBatteryLowThreshold' "${PAGE}"
for key in powerProfileAc powerProfileBattery powerSaverOnLow powerSaverThreshold; do
    file_grep "${key} is saved in settings.json" "${key}: ${key}," "${SETTINGS_QML}"
done

# --- Stow links (D-13, D-158) -----------------------------------------------

echo
echo "Stow links into the repo checkout:"
repo_real="$(readlink -f "${REPO_ROOT}")"

stow_link_in_repo() { # $1 = path relative to $HOME
    local p="${HOME}/$1" t
    while [[ -n "${p}" && "${p}" != "/" ]]; do
        if [[ -L "${p}" ]]; then
            t="$(readlink -f "${p}" 2>/dev/null || true)"
            [[ -n "${t}" && ( "${t}" == "${repo_real}" || "${t}" == "${repo_real}"/* ) ]]
            return
        fi
        p="$(dirname "${p}")"
    done
    return 1
}

link_ok() { # $1 = path relative to $HOME, $2 = path relative to repo root
    local link="${HOME}/$1"
    local src="${REPO_ROOT}/$2"
    [[ -e "${link}" ]] || return 1
    [[ "$(readlink -f "${link}")" == "$(readlink -f "${src}")" ]] || return 1
    stow_link_in_repo "$1"
}

stow_files=(
    ".config/quickshell/shell/BatteryAlert.qml|common/config/quickshell/.config/quickshell/shell/BatteryAlert.qml"
    ".config/quickshell/shell/PowerPage.qml|common/config/quickshell/.config/quickshell/shell/PowerPage.qml"
    ".config/quickshell/shell/PowerPolicy.qml|common/config/quickshell/.config/quickshell/shell/PowerPolicy.qml"
    ".config/quickshell/shell/ShellSettings.qml|common/config/quickshell/.config/quickshell/shell/ShellSettings.qml"
    ".config/quickshell/shell/shell.qml|common/config/quickshell/.config/quickshell/shell/shell.qml"
)
stow_bad=0
for entry in "${stow_files[@]}"; do
    rel="${entry%%|*}"
    src="${entry#*|}"
    if ! link_ok "${rel}" "${src}"; then
        bad "symlink ${rel} -> ${src} (run: bash common/scripts/power.sh)"
        stow_bad=1
    fi
done
(( stow_bad == 0 )) && ok "all ${#stow_files[@]} power shell files are stow symlinks into the repo"

# --- Live session checks ----------------------------------------------------

echo
echo "Live session checks:"
if command -v systemctl >/dev/null 2>&1; then
    if systemctl is-active --quiet upower.service 2>/dev/null; then
        ok "upower.service active"
    else
        bad "upower.service active"
    fi
    if systemctl is-active --quiet power-profiles-daemon.service 2>/dev/null; then
        ok "power-profiles-daemon.service active"
    else
        bad "power-profiles-daemon.service active"
    fi
fi
if command -v qs >/dev/null 2>&1 && qs -c shell ipc show >/dev/null 2>&1; then
    ok "shell IPC reachable (BatteryAlert is loaded by the shell)"
    if [[ -f "${STATE_DIR}/shell.log" ]] &&
        grep -qE 'BatteryAlert\.qml:[0-9]+|BatteryAlert is not a type|Failed to load configuration' \
            <(current_shell_log); then
        bad "shell.log has no BatteryAlert errors"
    else
        ok "shell.log has no BatteryAlert errors"
    fi
else
    note "shell not running or IPC unreachable — restart the shell (pkill -f 'quickshell -c shell')"
fi
if command -v powerprofilesctl >/dev/null 2>&1; then
    active_profile="$(powerprofilesctl get 2>/dev/null || true)"
    note "PPD active profile now: ${active_profile:-unknown}"
fi

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} checks passed, 0 failed — Phase 9 power checks complete."
    echo "Interactive checks: bash common/scripts/power-checks.sh (POWER-1…6)."
    exit 0
fi
echo "Done: ${pass} checks passed, ${fail} failed — Phase 9 power is not complete yet."
exit 1
