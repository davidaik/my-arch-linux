#!/usr/bin/env bash
# idle-checks.sh — Phase 9: idle, lock and lid checks (automated + guided)
#
# Decisions: D-06, D-41, D-50, D-72, D-79, D-161…D-163 (Phase 9 HOW decisions),
# D-180 (in-shell Quickshell lock screen — Phase 11).
#
# Run INSIDE a Hyprland session (with hypridle running and the shell up) as
# your normal user, from a checkout of the repo:
#   bash common/scripts/idle-checks.sh                # all sections
#   bash common/scripts/idle-checks.sh lock           # only one section
#   bash common/scripts/idle-checks.sh --list         # section names
#
# Sections:
#   evidence  — automated: hypridle process, config, logind properties, binds,
#               palette file, config errors
#   lock      — guided: IDLE-2/3/4/10 (Super+L, wrong password, Esc, touch,
#               session screen Lock tile — D-182)
#   idle      — guided: IDLE-1/2 (timeline, input resets) and IDLE-11
#               (idle inhibitors pause the timeline)
#   lid       — guided: IDLE-6/7 (lid close without/with external display)
#   sleep     — guided: IDLE-5/7/8/12 (lock-before-sleep, manual suspend,
#               systemctl suspend, power button)
#
# Interactive: it runs commands, asks for what only a person can observe and
# offers to skip any check. Safe to re-run.
#
# Output is also saved to docs/reports/<date>-idle-checks.txt in the checkout,
# so the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
STATE_DIR="${HOME}/.config/quickshell-state"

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
command -v hyprctl >/dev/null 2>&1 || die "hyprctl not found — install Phase 4 first: bash common/scripts/hyprland.sh"
hyprctl version >/dev/null 2>&1 ||
    die "no running Hyprland session — log in, then run this script in foot (Super+Return)"
command -v jq >/dev/null 2>&1 || die "jq not found — install it (part of hyprland.txt)"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE9_IDLE_CHECKS_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    case " $* " in
        *" --list "*|*" --help "*|*" -h "*) : ;; # listing only — no report
        *)
            report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
            if mkdir -p "${report_dir}" 2>/dev/null; then
                suffix=""
                if (( $# > 0 )); then
                    suffix="-$(printf '%s-' "$@" | tr -c 'A-Za-z0-9' '-' | sed -e 's/--*/-/g' -e 's/-$//')"
                fi
                report_file="${report_dir}/$(date +%F)-idle-checks${suffix}.txt"
                commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
                set +e
                {
                    printf 'Phase 9 — idle, lock and lid checks\n'
                    printf 'generated: %s\nscript: common/scripts/idle-checks.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                        "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                        "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                        "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
                    PHASE9_IDLE_CHECKS_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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
    printf 'usage: bash %s [section ...]\nsections: evidence lock idle lid sleep\nflags: --list  --help\n' \
        "${BASH_SOURCE[0]}"
}

# --- Section selection ------------------------------------------------------

SECTIONS=(evidence lock idle lid sleep)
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
    die "idle-checks.sh is interactive — run it in a terminal (or run only: idle-checks.sh evidence)"
fi

printf 'Phase 9 idle/lock checks — %s\n' "$(date -Iseconds)"
echo

# --- evidence (automated) ---------------------------------------------------

if section_enabled evidence; then
    section "evidence (automated)"

    if pgrep -x hypridle >/dev/null 2>&1; then
        ok "hypridle running (IDLE-1)"
    else
        bad "hypridle running (start it: bash ~/.config/hypr/scripts/idle-apply.sh)"
    fi
    if pgrep -x hyprlock >/dev/null 2>&1; then
        note "hyprlock (fallback lock screen) is running right now"
    else
        ok "hyprlock not running while unlocked (fallback; in-shell lock is the default)"
    fi

    for f in Lock.qml LockContext.qml LockSurface.qml PasswordDots.qml; do
        if [[ -f "${HOME}/.config/quickshell/shell/${f}" ]]; then
            ok "in-shell lock screen component present: ${f} (D-180)"
        else
            bad "in-shell lock screen component present: ${f} (run: bash common/scripts/shell.sh)"
        fi
    done
    if command -v qs >/dev/null 2>&1 && qs -c shell ipc call shell state >/dev/null 2>&1; then
        shell_state="$(qs -c shell ipc call shell state 2>/dev/null || true)"
        if grep -q 'locked=' <<<"${shell_state}"; then
            ok "shell IPC reports the lock state (${shell_state})"
        else
            bad "shell IPC reports the lock state (${shell_state:-no output})"
        fi
    else
        bad "shell IPC reachable for the in-shell lock (start the shell — Lock.qml)"
    fi
    if [[ -f /etc/pam.d/quickshell-lock ]]; then
        ok "in-shell lock PAM service present (/etc/pam.d/quickshell-lock)"
    else
        bad "in-shell lock PAM service present (run: bash common/scripts/idle.sh)"
    fi
    if [[ -f "${HOME}/.config/hypr/scripts/lock.sh" ]]; then
        ok "lock.sh deployed (hypridle lock_cmd → shell lock, hyprlock fallback)"
    else
        bad "lock.sh deployed (run: bash common/scripts/idle.sh)"
    fi

    if hyprctl configerrors 2>/dev/null | grep -q .; then
        bad "no Hyprland config errors"
        hyprctl configerrors 2>/dev/null | tail -n 8 | sed 's/^/      /'
    else
        ok "no Hyprland config errors"
    fi

    binds="$(hyprctl binds -j 2>/dev/null || true)"
    for desc in "Shell: lock screen" "Power: lid closed" "Power: lid opened"; do
        if jq -e --arg d "${desc}" 'any(.[]; .description == $d)' <<<"${binds}" >/dev/null 2>&1; then
            ok "live bind registered: ${desc}"
        else
            bad "live bind registered: ${desc} (reload: hyprctl reload)"
        fi
    done

    if command -v busctl >/dev/null 2>&1; then
        logind_prop() {
            busctl get-property org.freedesktop.login1 /org/freedesktop/login1 \
                org.freedesktop.login1.Manager "$1" 2>/dev/null | sed -E 's/^s "(.*)"$/\1/'
        }
        for pair in "HandleLidSwitch:ignore" "HandleLidSwitchExternalPower:ignore" \
            "HandleLidSwitchDocked:ignore" "HandlePowerKey:suspend" \
            "HandlePowerKeyLongPress:poweroff"; do
            prop="${pair%%:*}"
            want="${pair#*:}"
            got="$(logind_prop "${prop}" || true)"
            if [[ "${got}" == "${want}" ]]; then
                ok "logind ${prop}=${want}"
            else
                bad "logind ${prop}=${want} (got '${got:-unset}')"
            fi
        done
    else
        note "busctl not available — skipped logind property checks"
    fi

    if [[ -f "${STATE_DIR}/hyprlock-colors.conf" ]]; then
        ok "hyprlock palette file present"
    else
        bad "hyprlock palette file present (run: bash common/scripts/idle.sh)"
    fi

    if [[ -f "${HOME}/.config/hypr/hypridle.conf" && -f "${HOME}/.config/hypr/hyprlock.conf" ]]; then
        ok "hypridle.conf and hyprlock.conf deployed"
    else
        bad "hypridle.conf and hyprlock.conf deployed (run: bash common/scripts/idle.sh)"
    fi

    if command -v systemd-inhibit >/dev/null 2>&1; then
        note "idle inhibitors (logind/systemd-inhibit/Wayland) are respected by hypridle (IDLE-11)"
    fi
    if loginctl show-session "${XDG_SESSION_ID:-self}" -p LockedHint 2>/dev/null | grep -q 'LockedHint=yes'; then
        note "session currently locked (logind LockedHint=yes)"
    else
        ok "session unlocked (logind LockedHint=no)"
    fi
fi

# --- lock (guided) ----------------------------------------------------------

if section_enabled lock; then
    section "lock (IDLE-2/3/4/10)"

    cat <<'EOF'
  IDLE-3 — Super+L:
    1. Press Super+L.
    2. The in-shell lock screen (Quickshell lock, D-180) appears immediately
       after a short slide: large clock and date, your user name, keyboard
       layout, battery, and a masked password field with material-shape dots, in
       the design chosen in Settings (Horizon by default, D-337). The desktop
       workspace slides out of view behind it.
    3. Type your password and press Enter to unlock: the desktop workspace
       slides back.
EOF
    ask_result "IDLE-3: Super+L shows the lock screen immediately and Enter with the correct password unlocks"
    wait_enter

    cat <<'EOF'
  IDLE-4 — lock screen designs (D-336):
    1. In Settings -> Lock Screen choose Horizon, press Super+L and unlock.
    2. Do the same with Cookie window, then choose the design you want to keep.
    The lock screen looks like the preview, the clock is readable on your
    wallpaper, and your password unlocks it.
EOF
    ask_result "IDLE-4: Horizon and Cookie window look like their previews and unlock"
    wait_enter

    cat <<'EOF'
  IDLE-2/4 — wrong password:
    1. Press Super+L.
    2. Type a wrong password and press Enter.
    3. The lock screen stays locked, the password field shakes, the field turns error
       red and shows "Wrong password — try again (N)". Try again with the
       correct password to unlock.
    Note: pam_faillock counts failures (Arch default: 3 failures -> 10 min
    timeout shared with sudo/login). Enter a wrong password only once; if the
    counter is already high, reset it first with: sudo faillock --user $USER
    --reset
EOF
    ask_result "IDLE-2/4: a wrong password stays locked, shakes the field, shows an inline error and refocuses"
    wait_enter

    cat <<'EOF'
  IDLE-4 — cannot be dismissed without authenticating:
    1. Press Super+L.
    2. Press Esc a few times and try clicking outside / Super shortcuts: the
       lock screen does not close (Esc only clears the password buffer), and
       the desktop stays on its hidden workspace.
    3. Unlock with your password.
EOF
    ask_result "IDLE-4: the lock screen cannot be dismissed without authenticating"
    wait_enter

    cat <<'EOF'
  IDLE-4 — lock-screen actions (D-180):
    1. Press Super+L.
    2. Click the power and reboot buttons: each turns red and the confirm
       button shows the action; nothing happens until the password is entered
       (click the button again to cancel).
    3. Try the sleep button: the machine suspends without asking for a
       password; wake it and unlock.
    4. Type the password and press Enter to cancel any chosen action and
       unlock normally.
EOF
    ask_result "IDLE-4: power/reboot need the password, sleep does not, and cancelling restores unlock"
    wait_enter

    cat <<'EOF'
  IDLE-10 — touch input, no on-screen keyboard:
    1. Press Super+L.
    2. Tap the lock screen and the password field with the touchscreen: the tap
       stays inside the lock screen (nothing behind it reacts), no on-screen
       keyboard appears and the lock screen does not close or break. The lock
       screen always takes the keyboard — there is nothing to focus first.
    3. Unlock with the keyboard.
EOF
    ask_result "IDLE-10: touch input works on the lock screen and no on-screen keyboard appears"
    wait_enter

    cat <<'EOF'
  IDLE-3 — session screen Lock tile:
    1. Open the session screen (Ctrl+Alt+Delete, or the control center power
       button).
    2. Choose "Lock" (it acts immediately): the same lock screen appears.
    3. Unlock with your password.
EOF
    ask_result "IDLE-3: the session screen Lock tile shows the same lock screen"
    wait_enter
fi

# --- idle (guided) ----------------------------------------------------------

if section_enabled idle; then
    section "idle (IDLE-1/2, IDLE-11)"

    cat <<'EOF'
  IDLE-1/2 — idle timeline (default timings; yours are in Settings → Power):
    1. Make sure the session is unlocked and visible (e.g. an empty foot).
    2. 2-minute step: leave the machine alone until the displays turn off.
       Move the mouse / press a key: displays come back on WITHOUT locking, and
       the countdown resets (repeat: moving now should postpone the next step).
    3. 5-minute step: leave it idle again (~5 min): the lock screen appears.
       Any input before that resets the countdown.
EOF
    ask_result "IDLE-1/2: screens turn off at ~2 min and return on input without locking; the lock screen appears at ~5 min and input resets the countdown"
    wait_enter

    cat <<'EOF'
  IDLE-1/5 — 15-minute step (lock + suspend):
    Unlock if needed and leave the machine idle for ~15 minutes. When the
    15-minute timeout fires the session locks (if not already) and suspends.
    Wake the machine (keyboard or power button): the lock screen is shown again.
EOF
    ask_result "IDLE-1/5: at ~15 min the session locks and suspends, and wake lands on the lock screen"
    wait_enter

    cat <<'EOF'
  IDLE-11 — idle inhibitors (D-72):
    This starts a stand-in idle inhibitor (systemd-inhibit --what=idle) for
    several minutes — a fullscreen video player or browser holds the same kind
    of inhibitor.
    1. The inhibitor starts now. Stay idle for at least 2.5 minutes: the screen
       must NOT turn off and nothing may lock or suspend.
    2. Press Enter here after that; the script releases the inhibitor and the
       normal timeline resumes (after ~2 min idle the screen turns off again).
EOF
    if command -v systemd-inhibit >/dev/null 2>&1; then
        systemd-inhibit --what=idle --who="idle-checks" \
            --why="IDLE-11 idle inhibitor test" --mode=block sleep 420 &
        inhibitor_pid=$!
        cleanup_inhibitor() {
            if [[ -n "${inhibitor_pid:-}" ]] && kill -0 "${inhibitor_pid}" 2>/dev/null; then
                kill "${inhibitor_pid}" 2>/dev/null || true
                wait "${inhibitor_pid}" 2>/dev/null || true
            fi
            inhibitor_pid=""
        }
        trap cleanup_inhibitor EXIT
        sleep 1
        systemd-inhibit --list 2>/dev/null | grep -i 'IDLE-11 idle inhibitor test' | sed 's/^/    /' || true
        ask_result "IDLE-11: the idle inhibitor pauses the timeline — no screen off, lock or suspend while held"
        cleanup_inhibitor
        trap - EXIT
        cat <<'EOF'
    3. After releasing the inhibitor the normal timeline resumes (leave idle
       ~2 minutes: the screen turns off again).
EOF
        ask_result "IDLE-11: the timeline resumes after the inhibitor is released"
    else
        skipped "IDLE-11: idle inhibitor test (systemd-inhibit not installed)"
    fi
    wait_enter
fi

# --- lid (guided) -----------------------------------------------------------

if section_enabled lid; then
    section "lid (IDLE-6/7)"

    cat <<'EOF'
  IDLE-6 — lid close without an external display:
    1. Disconnect any external monitor.
    2. Right before closing the lid the session should be unlocked; close the
       lid: the session locks and suspends.
    3. Open the lid or press a key to wake: the lock screen is shown (IDLE-7).
    4. Unlock with your password, then come back here.
EOF
    ask_result "IDLE-6/7: lid close without an external display locks + suspends and wake lands on the lock screen"
    wait_enter

    cat <<'EOF'
  IDLE-6 — lid close with an external display connected:
    1. Connect an external monitor (HDMI/DP) and wait until it shows the desktop
       (it extends to the right of eDP-1 by default).
    2. Close the lid: the system stays awake, the external display stays on and
       the internal panel turns off (~/.config/quickshell-state/lid-internal-off
       is created).
    3. Open the lid: the internal panel comes back (eDP-1 lit again) and the
       marker file is removed.
EOF
    ask_result "IDLE-6: with an external display the laptop stays awake on the external output and the internal panel turns off while the lid is closed (and returns on open)"
    wait_enter
fi

# --- sleep (guided) ---------------------------------------------------------

if section_enabled sleep; then
    section "sleep and wake (IDLE-5/7/8/12)"

    cat <<'EOF'
  IDLE-8 — manual suspend from the session screen:
    1. Open the session screen (Ctrl+Alt+Delete, or the control center power
       button).
    2. Choose "Sleep" (it acts immediately, no confirmation): the session
       locks and suspends.
    3. Wake the machine: the lock screen is shown, unlock with your password.
EOF
    ask_result "IDLE-8: session screen Sleep locks first, suspends, and wake shows the lock screen"
    wait_enter

    cat <<'EOF'
  IDLE-5 — suspend outside the session (e.g. from a terminal):
    1. Open a terminal (foot) and run: systemctl suspend
    2. The session locks before sleeping; wake the machine: the lock screen is
       shown.
    3. Unlock with your password, return here.
EOF
    ask_result "IDLE-5: systemctl suspend locks before sleeping and wake lands on the lock screen"
    wait_enter

    cat <<'EOF'
  IDLE-12 — power button (D-79):
    1. Press the power button briefly: the session locks, then suspends.
    2. Wake with the keyboard or the power button again: the lock screen is
       shown; unlock with your password.
    (Holding the power button for a forced power-off remains firmware/logind
    behaviour and is not part of this test.)
EOF
    ask_result "IDLE-12: pressing the power button locks the session then suspends; wake lands on the lock screen"
    wait_enter
fi

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 && "${skip}" -eq 0 ]]; then
    echo "Done: ${pass} checks passed, 0 failed, 0 skipped — Phase 9 idle/lock checks complete."
    exit 0
fi
if [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} checks passed, 0 failed, ${skip} skipped — re-run or finish the skipped observations to close Phase 9."
    exit 0
fi
echo "Done: ${pass} checks passed, ${fail} failed, ${skip} skipped — Phase 9 idle/lock is not complete yet."
exit 1
