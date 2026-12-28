#!/usr/bin/env bash
# greeter-checks.sh — Phase 5: greeter and login checks (automated + guided)
#
# Decisions: D-04 (greetd + Quickshell greeter), D-41 (power confirmation),
# D-50 (no OSK), D-74/D-88 (gnome-keyring PAM unlock), D-105 (PAM stacks), D-107
# (polkit rule), D-108 (checks layout).
#
# Run INSIDE the Hyprland session (logged in through the greeter) as your normal
# user, from a checkout of the repo:
#   bash common/scripts/greeter-checks.sh                    # all sections
#   bash common/scripts/greeter-checks.sh evidence powerauth # only these sections
#   bash common/scripts/greeter-checks.sh --list             # section names
#   bash common/scripts/greeter-checks.sh --install-test-session   # prepare the session-selector test
#
# Sections:
#   evidence   — automated: greetd active, journal errors, rejected-password
#                evidence, logind session type wayland, login keyring unlocked
#   powerauth  — automated: the greeter user is authorised by polkit for
#                suspend/reboot/power-off (no action is performed)
#   greeter    — guided observations: greeter appearance, wrong password inline
#                error/clear/refocus/retry, login starts Hyprland, logout returns
#                to the greeter, keyboard-only, touch, no on-screen keyboard
#   sessions   — guided: the session selector lists installed Wayland sessions
#                with Hyprland preselected, and another session starts
#   power      — guided: suspend, restart and shut down from the greeter
#
# The greeter tests happen outside Hyprland (at the login screen), so the guided
# sections RECORD what you observed there: each prints the steps to perform at
# the greeter; log out (hyprctl dispatch 'hl.dsp.exit()') or reboot, do them, log back in
# through the greeter, open foot (Super+Return) and run the section to answer
# the observation prompts. Nothing is changed on the system except the
# temporary test session entry created by --install-test-session (removed again
# by the sessions section).
#
# Interactive: it runs commands, asks for what only a person can observe and
# offers to skip any check. Safe to re-run.
#
# Output is also saved to docs/reports/<date>-greeter-checks.txt in the checkout,
# so the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
TEST_SESSION="/usr/local/share/wayland-sessions/greeter-test.desktop"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ -t 0 ]] ||
    die "greeter-checks.sh is interactive — run it in a terminal (stdin is not a TTY)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root)"
command -v hyprctl >/dev/null 2>&1 || die "hyprctl not found — install Phase 4 first: bash common/scripts/hyprland.sh"
hyprctl version >/dev/null 2>&1 ||
    die "no running Hyprland session — log in through the greeter, then run this script in foot (Super+Return)"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE5_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    case " $* " in
        *" --list "*|*" --help "*|*" -h "*) : ;; # listing only — no report
        *)
            report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
            if mkdir -p "${report_dir}" 2>/dev/null; then
                suffix=""
                if (( $# > 0 )); then
                    suffix="-$(printf '%s-' "$@" | tr -c 'A-Za-z0-9' '-' | sed -e 's/--*/-/g' -e 's/-$//')"
                fi
                report_file="${report_dir}/$(date +%F)-greeter-checks${suffix}.txt"
                commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
                set +e
                {
                    printf 'Phase 5 — greeter and login checks\n'
                    printf 'generated: %s\nscript: common/scripts/greeter-checks.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                        "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                        "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                        "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
                    PHASE5_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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

usage() {
    printf 'usage: bash %s [section ...]\nsections: evidence powerauth greeter sessions power\nflags: --install-test-session  --list  --help\n' \
        "${BASH_SOURCE[0]}"
}

# --- Section selection ------------------------------------------------------

SECTIONS=(evidence powerauth greeter sessions power)
selected_sections=()
install_test_session=0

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
        --install-test-session)
            install_test_session=1
            shift
            ;;
        -?*)
            usage >&2
            die "unknown option '$1'"
            ;;
        *)
            known=0
            for s in "${SECTIONS[@]}"; do
                [[ "${s}" == "$1" ]] && known=1
            done
            (( known == 1 )) || die "unknown section '$1' — sections: ${SECTIONS[*]} (see --list)"
            selected_sections+=("$1")
            shift
            ;;
    esac
done

section_enabled() { # $1 = section id
    local id="$1" s hit=0
    (( ${#selected_sections[@]} == 0 )) && return 0
    for s in "${selected_sections[@]}"; do
        [[ "${s}" == "${id}" ]] && hit=1
    done
    (( hit == 1 ))
}

# --- --install-test-session: temporary second Wayland session --------------

if (( install_test_session == 1 )); then
    echo "Installing a temporary Wayland session for the session-selector test:"
    echo "  ${TEST_SESSION}  (Name=Test session (cage), Exec=cage -- foot)"
    sudo install -d -m 0755 "$(dirname "${TEST_SESSION}")"
    sudo tee "${TEST_SESSION}" >/dev/null <<'EOF'
[Desktop Entry]
Name=Test session (cage)
Comment=Temporary session for the Phase 5 session-selector check (greeter-checks.sh)
Exec=cage -- foot
Type=Application
DesktopNames=TestSession
EOF
    sudo chmod 0644 "${TEST_SESSION}"
    cat <<'EOF'

Next, test the session selector at the greeter:
  1. Log out to the greeter:   hyprctl dispatch 'hl.dsp.exit()'
  2. The session list shows Hyprland (selected) and "Test session (cage)".
  3. Select "Test session (cage)" and log in — cage + foot starts.
  4. Close foot (type `exit` or Ctrl+D) — the session ends and the greeter returns.
  5. Log back into Hyprland, open foot (Super+Return) and run:
       bash common/scripts/greeter-checks.sh sessions
     to record the result; the temporary session entry is removed there.
EOF
    exit 0
fi

printf 'Phase 5 — greeter and login checks\n'

# --- evidence ---------------------------------------------------------------

if section_enabled evidence; then
    section "evidence (automated)"
    if systemctl is-active --quiet greetd.service 2>/dev/null; then
        ok "greetd.service active (session started through the greeter)"
    else
        bad "greetd.service active (session not started through greetd — reboot into the greeter)"
    fi
    if command -v journalctl >/dev/null 2>&1 && journalctl -b -n 1 >/dev/null 2>&1; then
        greetd_errors="$(journalctl -b -u greetd.service --no-pager 2>/dev/null | grep -c "unable to start greeter" || true)"
        if [[ "${greetd_errors}" -eq 0 ]]; then
            ok "journal: no 'unable to start greeter' errors this boot"
        else
            bad "journal: no 'unable to start greeter' errors this boot (${greetd_errors} found)"
        fi
        pam_failures="$(journalctl -b --no-pager 2>/dev/null | grep -c 'pam_unix(greetd:auth): authentication failure' || true)"
        if (( pam_failures > 0 )); then
            ok "journal: ${pam_failures} rejected greeter password attempt(s) recorded (LOGIN-3 evidence)"
        else
            note "journal: no rejected greeter password this boot — test a wrong password at the greeter (LOGIN-3)"
        fi
    else
        note "system journal not readable as $(id -un) — check with: sudo journalctl -b -u greetd.service"
    fi
    session_id="${XDG_SESSION_ID:-}"
    if [[ -z "${session_id}" ]] && command -v loginctl >/dev/null 2>&1; then
        session_id="$(loginctl --no-legend list-sessions 2>/dev/null | awk -v u="$(id -un)" '$3 == u { print $1; exit }' || true)"
    fi
    if [[ -n "${session_id}" ]]; then
        session_type="$(loginctl show-session "${session_id}" -p Type --value 2>/dev/null || true)"
        session_class="$(loginctl show-session "${session_id}" -p Class --value 2>/dev/null || true)"
        if [[ "${session_type}" == "wayland" && "${session_class}" == "user" ]]; then
            ok "logind session ${session_id} is a wayland user session (greeter passed XDG_SESSION_TYPE)"
        else
            bad "logind session ${session_id} is a wayland user session (got type '${session_type}', class '${session_class}')"
        fi
    else
        bad "logind session id found (loginctl list-sessions)"
    fi
    if pgrep -u "$(id -u)" -f 'gnome-keyring-daemon' >/dev/null 2>&1; then
        ok "gnome-keyring-daemon running in the session (D-88)"
    else
        bad "gnome-keyring-daemon running in the session (D-88)"
    fi
    if command -v busctl >/dev/null 2>&1; then
        locked="$(busctl --user get-property org.freedesktop.secrets \
            /org/freedesktop/secrets/collection/login \
            org.freedesktop.Secret.Collection Locked 2>/dev/null || true)"
        if [[ "${locked}" == *"false"* ]]; then
            ok "login keyring unlocked by PAM at login (Locked=false — D-74, D-88)"
        else
            bad "login keyring unlocked by PAM at login (got '${locked:-no reply}')"
        fi
    else
        bad "busctl available for the keyring check"
    fi
fi

# --- powerauth --------------------------------------------------------------

if section_enabled powerauth; then
    section "powerauth (automated)"
    if ! command -v pkcheck >/dev/null 2>&1; then
        bad "pkcheck available (polkit package)"
    elif ! id greeter >/dev/null 2>&1; then
        bad "greeter user exists"
    else
        printf '  sudo is used once to start a short-lived process as the greeter user\n'
        sudo -v
        pidfile="/tmp/greeter-pkcheck-$$.pid"
        rm -f "${pidfile}"
        sudo -u greeter sh -c 'echo $$ > "$1"; exec sleep 60' _ "${pidfile}" &
        sudo_pid=$!
        sleep 0.5
        greeter_pid="$(cat "${pidfile}" 2>/dev/null || true)"
        start_time="$(awk '{ print $22 }' "/proc/${greeter_pid}/stat" 2>/dev/null || true)"
        uid_num="$(id -u greeter 2>/dev/null || true)"
        if [[ -n "${greeter_pid}" && -n "${start_time}" && -n "${uid_num}" ]]; then
            for action in org.freedesktop.login1.power-off org.freedesktop.login1.reboot org.freedesktop.login1.suspend; do
                if pkcheck --action-id "${action}" \
                    --process "${greeter_pid},${start_time},${uid_num}" >/dev/null 2>&1; then
                    ok "greeter user is authorised for ${action} (D-107)"
                else
                    bad "greeter user is authorised for ${action} (D-107 — /etc/polkit-1/rules.d/49-greeter-power.rules)"
                fi
            done
        else
            bad "could start a process as the greeter user for the polkit check"
        fi
        [[ -n "${greeter_pid}" ]] && kill "${greeter_pid}" 2>/dev/null || true
        kill "${sudo_pid}" 2>/dev/null || true
        wait "${sudo_pid}" 2>/dev/null || true
        rm -f "${pidfile}"
    fi
fi

# --- greeter ----------------------------------------------------------------

if section_enabled greeter; then
    section "greeter (record — perform these steps at the greeter, then log back in and run this section)"
    cat <<'EOF'
  Steps to perform at the greeter BEFORE recording this section (log out with:
  hyprctl dispatch 'hl.dsp.exit()', or reboot; then log back in through the greeter and
  run this script from foot, Super+Return):
   1. The greeter appears on the internal display (no TTY prompt, no black screen):
      hostname branding, the user account, the password field, the Session list
      with Hyprland selected, and Suspend / Restart / Shut down buttons. No
      on-screen keyboard is shown (D-50).
   2. Type a wrong password and press Enter: an inline error appears below the
      field, the field is cleared and focused again; the greeter stays up.
   3. Enter another wrong password and press Enter: same inline error (retry works).
   4. Type the correct password and press Enter: Hyprland starts as your user.
   5. From Hyprland, log out (hyprctl dispatch 'hl.dsp.exit()'): the greeter returns (never
      a black screen or a TTY).
   6. At the greeter, keyboard-only: Tab / Shift+Tab moves between the user
      selector, password field, Sign in, session buttons and power buttons;
      Left/Right changes the session; Enter in the password field submits;
      Enter/Space activates the focused button; Esc closes a dialog / clears the
      field. Mouse clicks and the touchscreen (tap field, tap buttons) work too.
  Record what you observed with the prompts below.
EOF
    ask_result "Greeter appears with hostname branding, user, password field, session selector and power buttons (no TTY, no OSK)"
    ask_result "Wrong password shows an inline error, clears and refocuses the field, stays on the greeter; retry works (LOGIN-3)"
    ask_result "Correct password starts Hyprland as the user (LOGIN-7)"
    ask_result "Logging out of Hyprland returns to the greeter (LOGIN-8)"
    ask_result "Keyboard-only operation: Tab/arrows navigate, Enter logs in, Enter/Space activates buttons (LOGIN-5)"
    ask_result "Mouse and touch work on the greeter (tap password field, session buttons, power buttons; no on-screen keyboard, D-50)"
fi

# --- sessions ---------------------------------------------------------------

if section_enabled sessions; then
    section "sessions (record — perform these steps at the greeter, then log back in and run this section)"
    if [[ -f "${TEST_SESSION}" ]]; then
        note "temporary test session is installed: ${TEST_SESSION}"
    else
        note "no temporary test session installed — run with --install-test-session first to test another session"
    fi
    cat <<'EOF'
  Steps to perform at the greeter BEFORE recording this section:
   1. The Session list shows the installed Wayland sessions with Hyprland selected
      (preselected, LOGIN-4).
   2. Pick another installed session and log in: that session starts instead of
      Hyprland (to have one, run: bash common/scripts/greeter-checks.sh --install-test-session).
   3. When that session ends, greetd returns to the greeter (never a black screen).
  Record what you observed with the prompts below.
EOF
    ask_result "Session selector lists installed Wayland sessions with Hyprland preselected (LOGIN-4)"
    ask_result "Selecting another installed session starts that session; when it ends the greeter returns"
    if [[ -f "${TEST_SESSION}" ]]; then
        printf '  Remove the temporary test session %s? [Y/n]: ' "${TEST_SESSION}"
        ans=""
        read -r ans || true
        if [[ "${ans,,}" != "n" && "${ans,,}" != "no" ]]; then
            sudo rm -f "${TEST_SESSION}"
            note "removed ${TEST_SESSION}"
        else
            note "kept ${TEST_SESSION} — remove it later with: sudo rm -f ${TEST_SESSION}"
        fi
    fi
fi

# --- power ------------------------------------------------------------------

if section_enabled power; then
    section "power (record — perform these steps at the greeter, then log back in and run this section)"
    cat <<'EOF'
  Steps to perform at the greeter BEFORE recording this section:
   1. Suspend: click Suspend, confirm in the dialog — the system suspends; wake it
      (keyboard/lid) and the greeter is shown again.
   2. Cancel: click Restart, press Esc (or click Cancel) — nothing happens.
   3. Restart: click Restart, confirm — the system reboots and lands on the greeter.
   4. Shut down: click Shut down, confirm — the system powers off (power it on again).
  Log back through the greeter into Hyprland, then answer below (skip what you did not test).
EOF
    ask_result "Suspend from the greeter works; waking returns to the greeter (LOGIN-6)"
    ask_result "Cancel/Esc dismisses the confirmation dialog without acting (D-41)"
    ask_result "Restart asks confirmation, reboots and lands on the greeter (LOGIN-6)"
    ask_result "Shut down asks confirmation and powers the system off (LOGIN-6)"
fi

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 ]]; then
    if (( skip > 0 )); then
        echo "Done: ${pass} passed, 0 failed, ${skip} skipped — run the skipped checks to close Phase 5."
        exit 0
    fi
    echo "Done: ${pass} passed, 0 failed — Phase 5 greeter and login checks complete."
    exit 0
fi
echo "Done: ${pass} passed, ${fail} failed, ${skip} skipped — fix the failures before closing Phase 5."
exit 1
