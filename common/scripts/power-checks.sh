#!/usr/bin/env bash
# power-checks.sh — Phase 9: power checks (automated + guided)
#
# Decisions: D-05, D-41, D-80, D-158…D-160 (Phase 9 HOW decisions).
#
# Run INSIDE a Hyprland session (with the shell running) as your normal user,
# from a checkout of the repo:
#   bash common/scripts/power-checks.sh                # all sections
#   bash common/scripts/power-checks.sh power          # only one section
#   bash common/scripts/power-checks.sh --list         # section names
#
# Sections:
#   evidence  — automated: PPD profiles/services, threshold service/value,
#               low-battery thresholds in settings.json, shell IPC/log
#   power     — guided: POWER-1…6 (profiles, bar/CC, threshold after boot/
#               resume, battery details, low/critical warning, charger)
#
# Interactive: it runs commands, asks for what only a person can observe and
# offers to skip any check. Safe to re-run (thresholds are restored on exit).
#
# Output is also saved to docs/reports/<date>-power-checks.txt in the checkout,
# so the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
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
SETTINGS="${STATE_DIR}/settings.json"
# The limit chosen in Settings → Power (D-343); "off" has no value to compare.
THRESHOLD_LIMIT="$(cat /etc/my-arch-linux/charge-limit 2>/dev/null || echo 80)"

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
command -v powerprofilesctl >/dev/null 2>&1 ||
    die "powerprofilesctl not found — install Phase 9 power first: bash common/scripts/power.sh"
command -v jq >/dev/null 2>&1 || die "jq not found — install it (part of hyprland.txt)"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE9_POWER_CHECKS_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    case " $* " in
        *" --list "*|*" --help "*|*" -h "*) : ;; # listing only — no report
        *)
            report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
            if mkdir -p "${report_dir}" 2>/dev/null; then
                suffix=""
                if (( $# > 0 )); then
                    suffix="-$(printf '%s-' "$@" | tr -c 'A-Za-z0-9' '-' | sed -e 's/--*/-/g' -e 's/-$//')"
                fi
                report_file="${report_dir}/$(date +%F)-power-checks${suffix}.txt"
                commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
                set +e
                {
                    printf 'Phase 9 — power checks\n'
                    printf 'generated: %s\nscript: common/scripts/power-checks.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                        "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                        "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                        "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
                    PHASE9_POWER_CHECKS_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
                } 2>&1 | tee "${report_file}"
                status=${PIPESTATUS[0]}
                set -e
                printf '\nReport saved: %s\n' "${report_file}"
                printf 'Commit it and share for review.\n'
                exit "${status}"
            fi
            ;;
    esac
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

ask_result() { # $1 = what the user observed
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

auto() { # $1 = description, rest = command
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        ok "${desc}"
    else
        bad "${desc}"
    fi
}

wait_enter() {
    local ans
    printf '  Press Enter when ready to continue… '
    read -r ans || true
}

usage() {
    printf 'usage: bash %s [section ...]\nsections: evidence power\nflags: --list  --help\n' \
        "${BASH_SOURCE[0]}"
}

# --- Section selection ------------------------------------------------------

SECTIONS=(evidence power)
selected_sections=()

while (( $# > 0 )); do
    case "$1" in
        --list)
            printf '%s\n' "${SECTIONS[@]}"
            exit 0
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            selected_sections+=("$1")
            ;;
    esac
    shift
done

if (( ${#selected_sections[@]} == 0 )); then
    selected_sections=("${SECTIONS[@]}")
fi

section_enabled() {
    local want="$1" s
    for s in "${selected_sections[@]}"; do
        [[ "${s}" == "${want}" ]] && return 0
    done
    return 1
}

section_known() {
    local want="$1" s
    for s in "${SECTIONS[@]}"; do
        [[ "${s}" == "${want}" ]] && return 0
    done
    return 1
}

for s in "${selected_sections[@]}"; do
    section_known "${s}" || die "unknown section '${s}' (see --list)"
done

needs_tty=0
for s in "${selected_sections[@]}"; do
    [[ "${s}" == "evidence" ]] || needs_tty=1
done
if (( needs_tty == 1 )) && [[ ! -t 0 ]]; then
    die "power-checks.sh is interactive — run it in a terminal (or run only: power-checks.sh evidence)"
fi

printf 'Phase 9 power checks — %s\n' "$(date -Iseconds)"
echo

# --- evidence (automated) ---------------------------------------------------

if section_enabled evidence; then
    section "evidence (automated)"

    if powerprofilesctl list 2>/dev/null | grep -q 'power-saver' &&
        powerprofilesctl list 2>/dev/null | grep -q 'balanced' &&
        powerprofilesctl list 2>/dev/null | grep -q 'performance'; then
        ok "PPD lists the three profiles (POWER-1)"
    else
        bad "PPD lists the three profiles (POWER-1)"
    fi
    profile="$(powerprofilesctl get 2>/dev/null || true)"
    case "${profile}" in
        power-saver|balanced|performance) ok "PPD active profile valid: ${profile}" ;;
        *) bad "PPD active profile valid (got '${profile:-unknown}')" ;;
    esac
    auto "power-profiles-daemon.service active" systemctl is-active power-profiles-daemon.service
    auto "upower.service active" systemctl is-active upower.service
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

    auto "battery-charge-threshold.service enabled (POWER-3/5)" \
        systemctl is-enabled battery-charge-threshold.service
    threshold_found=0
    for bat in /sys/class/power_supply/BAT*; do
        [[ -d "${bat}" ]] || continue
        file="${bat}/charge_control_end_threshold"
        [[ -r "${file}" ]] || continue
        threshold_found=1
        value="$(cat "${file}" 2>/dev/null || true)"
        if [[ "${THRESHOLD_LIMIT}" == "off" ]]; then
            note "$(basename "${bat}"): charge limit is off in Settings → Power"
        elif [[ "${value}" == "${THRESHOLD_LIMIT}" ]]; then
            ok "$(basename "${bat}") charge_control_end_threshold = ${THRESHOLD_LIMIT}% (POWER-3)"
        else
            bad "$(basename "${bat}") charge_control_end_threshold = ${value:-unknown}%, expected ${THRESHOLD_LIMIT}%"
        fi
    done
    if (( threshold_found == 0 )); then
        note "no battery exposes charge_control_end_threshold — the service is a no-op on this hardware (POWER-3)"
    fi

    if [[ -f "${SETTINGS}" ]]; then
        auto "settings.json is valid JSON" jq empty "${SETTINGS}"
        if jq -e '(.batteryLowThreshold | type == "number") and (.batteryCriticalThreshold | type == "number")' \
            "${SETTINGS}" >/dev/null 2>&1; then
            ok "low-battery thresholds present: low $(jq -r '.batteryLowThreshold' "${SETTINGS}")%, critical $(jq -r '.batteryCriticalThreshold' "${SETTINGS}")% (POWER-6)"
        else
            bad "low-battery thresholds in settings.json (run: bash common/scripts/power.sh)"
        fi
    else
        bad "settings.json present in ${STATE_DIR} (run: bash common/scripts/power.sh)"
    fi

    if command -v qs >/dev/null 2>&1 && qs -c shell ipc show >/dev/null 2>&1; then
        ok "shell IPC reachable (BatteryAlert loaded)"
        if [[ -f "${STATE_DIR}/shell.log" ]] &&
            grep -qE 'BatteryAlert\.qml:[0-9]+|BatteryAlert is not a type|Failed to load configuration' \
                <(current_shell_log); then
            bad "shell.log has no BatteryAlert errors"
        else
            ok "shell.log has no BatteryAlert errors"
        fi
    else
        bad "shell IPC reachable (is quickshell -c shell running?)"
    fi

    if [[ -r /sys/class/power_supply/BAT0/capacity ]]; then
        note "battery now: $(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null || echo '?')% ($(cat /sys/class/power_supply/BAT0/status 2>/dev/null || echo '?'))"
    fi
fi

# --- power (guided) ---------------------------------------------------------

if section_enabled power; then
    section "power (POWER-1…6)"

    cat <<'EOF'
  POWER-1 — power-profiles-daemon is the single profile manager:
    1. powerprofilesctl lists power-saver, balanced and performance.
    2. No TLP or other tool manages the same knobs (checked above).
EOF
    powerprofilesctl list 2>/dev/null | sed 's/^/    /' || true
    ask_result "POWER-1: PPD is the only power-profile manager and lists the three profiles"

    cat <<'EOF'
  POWER-2 — profile switch from the control center and bar indicator:
    1. Open the control center (click the battery in the bar or Super+C).
    2. Pick "Saver": the chip is highlighted, the bar indicator shows saver.
    3. Pick "Performance" (if offered): the chip and bar show performance.
    4. Pick "Balanced": both show balanced again.
EOF
    wait_enter
    active_profile="$(powerprofilesctl get 2>/dev/null || echo unknown)"
    printf '  active PPD profile after the switch: %s\n' "${active_profile}"
    ask_result "POWER-2: switching in the control center changes the PPD profile and the bar indicator follows"
    if [[ "${active_profile}" != "balanced" ]]; then
        powerprofilesctl set balanced >/dev/null 2>&1 || true
        printf '  (restored balanced: %s)\n' "$(powerprofilesctl get 2>/dev/null || echo unknown)"
    fi
    wait_enter

    cat <<'EOF'
  POWER-3/5 — charge threshold applied at boot and after resume (80%, D-41):
    The systemd service battery-charge-threshold.service owns the limit and
    runs at boot and again after suspend/hibernate. To check it is re-applied:
      echo 100 | sudo tee /sys/class/power_supply/BAT0/charge_control_end_threshold
      sudo systemctl start battery-charge-threshold.service
      cat /sys/class/power_supply/BAT0/charge_control_end_threshold   # must be your limit (Settings → Power)
    Optional: reboot (or suspend + wake) and read the value again — it must be 80.
    If this hardware has no charge_control_end_threshold file, the service is a
    no-op — record that in the device README and answer p.
EOF
    for bat in /sys/class/power_supply/BAT*; do
        [[ -r "${bat}/charge_control_end_threshold" ]] || continue
        printf '  %s end = %s\n' "$(basename "${bat}")" "$(cat "${bat}/charge_control_end_threshold" 2>/dev/null)"
    done
    ask_result "POWER-3/5: threshold is 80% now and returns to 80% after a reboot/resume (or is a no-op without the sysfs file)"
    wait_enter

    cat <<'EOF'
  POWER-4 — bar battery indicator and tooltip match the system:
    1. The bar's battery bar shows the percentage; hover the battery indicator:
       a tooltip appears below the bar with time to empty/full (when reported),
       "Charging:"/"Discharging:" with the rate in W (or "Fully charged") and
       the battery "Health:" percentage (dots BatteryPopup, D-178).
    2. Compare with: cat /sys/class/power_supply/BAT0/capacity and status, and
       upower -i /org/freedesktop/UPower/devices/battery_BAT0
       (percentage, state, time/energy-rate, capacity/health).
EOF
    printf '  BAT0 now: capacity=%s status=%s end_threshold=%s\n' \
        "$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null || echo '?')" \
        "$(cat /sys/class/power_supply/BAT0/status 2>/dev/null || echo '?')" \
        "$(cat /sys/class/power_supply/BAT0/charge_control_end_threshold 2>/dev/null || echo 'n/a')"
    ask_result "POWER-4: bar battery and hover tooltip match UPower/sysfs (percentage, state, time, rate, health)"
    wait_enter

    cat <<'EOF'
  POWER-6 — low-battery warning (D-80):
    This test temporarily sets the thresholds in settings.json just above the
    current battery percentage while discharging, then restores them on exit.
    Unplug the charger first and wait until the battery reports "Discharging".
EOF
    capacity=0
    status="$(cat /sys/class/power_supply/BAT0/status 2>/dev/null || echo '')"
    capacity="$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null || echo 0)"
    if [[ ! "${capacity}" =~ ^[0-9]+$ ]]; then
        capacity=0
    fi
    if [[ "${status}" != "Discharging" ]]; then
        printf '  Battery status is "%s". Unplug the charger and wait for "Discharging"...\n' "${status:-unknown}"
        if [[ -r /sys/class/power_supply/AC*/online ]] &&
            grep -q '^1$' /sys/class/power_supply/AC*/online 2>/dev/null; then
            printf '  charger still connected (AC online)\n'
        fi
        # The status can take a few seconds to flip to Discharging at 100 %.
        for _ in $(seq 1 30); do
            sleep 2
            status="$(cat /sys/class/power_supply/BAT0/status 2>/dev/null || echo '')"
            [[ "${status}" == "Discharging" ]] && break
        done
        if [[ "${status}" != "Discharging" ]]; then
            printf '  still "%s". Press Enter to re-check, or type s to skip: ' "${status:-unknown}"
            read -r ans || true
            if [[ "${ans,,}" != "s" ]]; then
                status="$(cat /sys/class/power_supply/BAT0/status 2>/dev/null || echo '')"
            fi
        fi
        capacity="$(cat /sys/class/power_supply/BAT0/capacity 2>/dev/null || echo 0)"
        [[ "${capacity}" =~ ^[0-9]+$ ]] || capacity=0
    fi
    if [[ "${status}" != "Discharging" ]]; then
        note "battery is not discharging (${status:-unknown}) — skipping the low-battery warning test"
        skipped "POWER-6: low/critical warning while discharging"
    else
        settings_backup="$(mktemp)"
        cp "${SETTINGS}" "${settings_backup}"
        restore_settings() {
            if [[ -n "${settings_backup:-}" && -f "${settings_backup}" ]]; then
                cat "${settings_backup}" >"${SETTINGS}"
                rm -f "${settings_backup}"
                settings_backup=""
            fi
        }
        trap restore_settings EXIT
        set_thresholds() { # $1 = low, $2 = critical
            local tmp
            tmp="$(mktemp)"
            jq --argjson low "$1" --argjson crit "$2" \
                '.batteryLowThreshold = $low | .batteryCriticalThreshold = $crit' \
                "${SETTINGS}" >"${tmp}"
            cat "${tmp}" >"${SETTINGS}"
            rm -f "${tmp}"
        }

        # Set the thresholds just ABOVE the reading on screen so the shell's
        # (rounded) percentage is at or below the threshold — setting it exactly
        # to capacity left the unrounded UPower fraction just above it (D-165).
        above_threshold=$((capacity + 1))
        (( above_threshold > 100 )) && above_threshold=100
        printf '  setting low threshold to %s%% (battery at %s%%), critical below it...\n' "${above_threshold}" "${capacity}"
        set_thresholds "${above_threshold}" 1
        sleep 2
        ask_result "POWER-6: low-battery notification appears at the low threshold (popup + history, warns to connect the charger)"

        printf '  setting critical threshold to %s%%...\n' "${above_threshold}"
        set_thresholds "${above_threshold}" "${above_threshold}"
        sleep 2
        ask_result "POWER-6: critical-battery notification appears at the critical threshold"

        # Keep the temporary thresholds for the charger step: restoring them
        # first would raise the effective threshold back below the battery
        # level and dismiss the warning on its own (above the low threshold is
        # also a "warning stops" condition — D-167), so the charger would not
        # really be what stopped it.
        cat <<'EOF'
    Now connect the charger (the thresholds are still raised): the warning stops
    — the "Battery critical" popup (and the low-battery popup, if still shown)
    disappears on its own and the "Power" notification is removed from history;
    no new warnings appear while charging.
EOF
        wait_enter
        ask_result "POWER-6: connecting the charger stops the warning"

        restore_settings
        trap - EXIT
        printf '  thresholds restored: low %s%%, critical %s%%\n' \
            "$(jq -r '.batteryLowThreshold' "${SETTINGS}")" \
            "$(jq -r '.batteryCriticalThreshold' "${SETTINGS}")"
    fi
fi

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 && "${skip}" -eq 0 ]]; then
    echo "Done: ${pass} checks passed, 0 failed, 0 skipped — Phase 9 power checks complete."
    exit 0
fi
if [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} checks passed, 0 failed, ${skip} skipped — re-run or finish the skipped observations to close Phase 9."
    exit 0
fi
echo "Done: ${pass} checks passed, ${fail} failed, ${skip} skipped — Phase 9 power is not complete yet."
exit 1
