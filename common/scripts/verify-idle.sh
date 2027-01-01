#!/usr/bin/env bash
# verify-idle.sh — check Phase 9 (idle, lock and lid rule) + the Phase 11
# in-shell lock screen
#
# Decisions: D-06 (hypridle → lock → suspend), D-41 (idle timings, lid rule),
# D-50 (no OSK), D-72 (idle inhibitors), D-79 (power button),
# D-161…D-163 (Phase 9 HOW decisions), D-336 (lock screen designs), D-180 (in-shell Quickshell lock screen,
# hyprlock fallback — Phase 11).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash verify.sh                            # entry point — Phases 1–9
#   bash common/scripts/verify-idle.sh        # this script directly
#   # inside the Hyprland session the live checks run too
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero
# if any fail. Checks IDLE-1 (hypridle timeline 120/300/900 s in one place),
# IDLE-2/3/4/10 (in-shell lock screen config/theme, Super+L, control center
# Lock, PAM, masked field, inline error), IDLE-5/8 (lock-before-sleep), IDLE-6
# (lid rule and logind drop-in), IDLE-11 (idle inhibitors) and IDLE-12 (power
# button).
# Lists the interactive checks that remain (idle-checks.sh).
#
# Output is also saved to docs/reports/<date>-verify-idle.txt in the checkout,
# so the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/idle.txt"
STOW_DIR="${COMMON_DIR}/config"
STATE_DIR="${HOME}/.config/quickshell-state"
LOGIND_DROPIN="/etc/systemd/logind.conf.d/90-my-arch-linux.conf"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — the session checks need your runtime directory"
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"
[[ -d "${STOW_DIR}/hypr" ]] ||
    die "missing hypr config package in ${STOW_DIR} — run this from a checkout of the repo"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE9_IDLE_VERIFY_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-idle.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 9 — verify idle and lock\n'
            printf 'generated: %s\nscript: common/scripts/verify-idle.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE9_IDLE_VERIFY_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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

printf 'Verifying Phase 9 — idle, lock and lid rule\n'
echo

HYPR_REPO="${STOW_DIR}/hypr/.config/hypr"
HYPRIDLE_CONF="${HYPR_REPO}/hypridle.conf"
HYPRLOCK_CONF="${HYPR_REPO}/hyprlock.conf"
LID_SCRIPT="${HYPR_REPO}/scripts/lid.sh"
LOCK_SCRIPT="${HYPR_REPO}/scripts/lock.sh"
DPMS_SCRIPT="${HYPR_REPO}/scripts/idle-dpms.sh"
THEME_APPLY="${HYPR_REPO}/scripts/theme-apply.sh"
KEYBINDS="${HYPR_REPO}/modules/keybinds.lua"
AUTOSTART="${HYPR_REPO}/modules/autostart.lua"
SHELL_REPO="${STOW_DIR}/quickshell/.config/quickshell/shell"
LOCK_QML="${SHELL_REPO}/Lock.qml"
LOCK_CONTEXT="${SHELL_REPO}/LockContext.qml"
LOCK_SURFACE="${SHELL_REPO}/LockSurface.qml"
# The lock screen is LockSurface plus the designs and shared parts it loads (D-336).
LOCK_UI=("${LOCK_SURFACE}" "${SHELL_REPO}/LockHorizon.qml"
    "${SHELL_REPO}/LockCookie.qml" "${SHELL_REPO}/LockBackdrop.qml"
    "${SHELL_REPO}/LockPasswordField.qml" "${SHELL_REPO}/LockPasswordBar.qml"
    "${SHELL_REPO}/LockPowerButtons.qml" "${SHELL_REPO}/LockStatus.qml"
    "${SHELL_REPO}/LockCapsHint.qml")
PASSWORD_DOTS="${SHELL_REPO}/PasswordDots.qml"
CLOCK_CONTENT="${SHELL_REPO}/ClockContent.qml"
CLOCK_DIGITAL="${SHELL_REPO}/ClockDigital.qml"
CLOCK_TEXT="${SHELL_REPO}/BackgroundClockText.qml"
PAM_FILE="/etc/pam.d/hyprlock"
LOCK_PAM_FILE="/etc/pam.d/quickshell-lock"

# --- Dependency list and packages -------------------------------------------

echo
echo "Dependencies and packages:"
if [[ -f "${DEPS}" ]]; then
    ok "idle dependency list present (common/dependencies/idle.txt)"
else
    bad "idle dependency list present (common/dependencies/idle.txt)"
fi
if command -v pacman >/dev/null 2>&1; then
    check "idle packages installed (hypridle, hyprlock)" pacman -T hypridle hyprlock
else
    note "pacman not available — skipped the package check"
fi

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
    ".config/hypr/hypridle.conf|common/config/hypr/.config/hypr/hypridle.conf"
    ".config/hypr/hyprlock.conf|common/config/hypr/.config/hypr/hyprlock.conf"
    ".config/hypr/scripts/lid.sh|common/config/hypr/.config/hypr/scripts/lid.sh"
    ".config/hypr/scripts/lock.sh|common/config/hypr/.config/hypr/scripts/lock.sh"
    ".config/hypr/scripts/idle-dpms.sh|common/config/hypr/.config/hypr/scripts/idle-dpms.sh"
    ".config/hypr/scripts/idle-apply.sh|common/config/hypr/.config/hypr/scripts/idle-apply.sh"
    ".config/hypr/scripts/power-button.sh|common/config/hypr/.config/hypr/scripts/power-button.sh"
    ".config/hypr/scripts/charge-limit.sh|common/config/hypr/.config/hypr/scripts/charge-limit.sh"
    ".config/hypr/modules/keybinds.lua|common/config/hypr/.config/hypr/modules/keybinds.lua"
    ".config/hypr/modules/autostart.lua|common/config/hypr/.config/hypr/modules/autostart.lua"
)
stow_bad=0
for entry in "${stow_files[@]}"; do
    rel="${entry%%|*}"
    src="${entry#*|}"
    if ! link_ok "${rel}" "${src}"; then
        bad "symlink ${rel} -> ${src} (run: bash common/scripts/idle.sh)"
        stow_bad=1
    fi
done
(( stow_bad == 0 )) && ok "all ${#stow_files[@]} idle/lock hypr config files are stow symlinks into the repo"

# --- IDLE-1: hypridle timeline ----------------------------------------------

echo
echo "IDLE-1 — hypridle idle timeline in one place (D-41, D-161):"
file_grep "hypridle starts with the session through idle-apply.sh (autostart.lua, D-342)" \
    'scripts/idle-apply\.sh"\)' "${AUTOSTART}"
file_grep "timeout 120 s: screens off (DPMS) after ~2 min" \
    'timeout = 120' "${HYPRIDLE_CONF}"
file_grep "timeout 300 s: lock screen after ~5 min" \
    'timeout = 300' "${HYPRIDLE_CONF}"
file_grep "timeout 900 s: suspend after ~15 min" \
    'timeout = 900' "${HYPRIDLE_CONF}"
file_grep "2-minute listener turns displays off via idle-dpms.sh" \
    'on-timeout = bash ~/\.config/hypr/scripts/idle-dpms\.sh off' "${HYPRIDLE_CONF}"
file_grep "2-minute listener resumes displays" \
    'on-resume = bash ~/\.config/hypr/scripts/idle-dpms\.sh on' "${HYPRIDLE_CONF}"
file_grep "5-minute listener locks via logind (IDLE-3)" \
    'on-timeout = loginctl lock-session' "${HYPRIDLE_CONF}"
file_grep "15-minute listener suspends" \
    'on-timeout = systemctl suspend' "${HYPRIDLE_CONF}"
if [[ "$(grep -c '^listener {' "${HYPRIDLE_CONF}" 2>/dev/null || echo 0)" == "3" ]]; then
    ok "exactly three listeners (DPMS, lock, suspend) — fallback timings in hypridle.conf"
else
    bad "exactly three listeners (DPMS, lock, suspend) — fallback timings in hypridle.conf"
fi
file_grep "idle-dpms.sh dispatches Hyprland Lua DPMS" \
    'hl\.dsp\.dpms\(\{ action = "(disable|enable)" \}\)' "${DPMS_SCRIPT}"

# --- IDLE-13/14: Settings → Power (D-342) ------------------------------------

echo
echo "IDLE-13/14 — timeouts, lid and power button from Settings → Power (D-342):"
SETTINGS_QML="${SHELL_REPO}/ShellSettings.qml"
for key in idleScreenOffAc idleLockAc idleSuspendAc idleScreenOffBattery idleLockBattery \
    idleSuspendBattery lidCloseAction powerButtonAction; do
    file_grep "${key} is saved in settings.json" "${key}: ${key}," "${SETTINGS_QML}"
done
file_grep "defaults stay 2, 5 and 15 minutes (D-41)" \
    'property int idleSuspendAc: 900' "${SETTINGS_QML}"
file_grep "the shell applies changed timeouts and power sources" \
    'scripts/idle-apply\.sh' "${SHELL_REPO}/PowerPolicy.qml"
file_grep "the shell takes over the power button from logind when needed" \
    'what=handle-power-key' "${SHELL_REPO}/PowerPolicy.qml"
file_grep "power button bind runs power-button.sh" \
    'hl\.bind\("XF86PowerOff"' "${KEYBINDS}"
file_grep "lid.sh follows the lid setting" 'lidCloseAction' "${LID_SCRIPT}"

# idle-apply.sh in a throwaway HOME with fake commands: a timeout per source,
# 0 leaves its listener out, and the general block is kept.
sandbox="$(mktemp -d)"
mkdir -p "${sandbox}/bin" "${sandbox}/.config/hypr" "${sandbox}/.config/quickshell-state"
cp "${HYPRIDLE_CONF}" "${sandbox}/.config/hypr/"
printf '{"idleScreenOffAc":60,"idleLockAc":0,"idleSuspendAc":0,"idleSuspendBattery":600}\n' \
    >"${sandbox}/.config/quickshell-state/settings.json"
for cmd in setsid pkill hyprctl; do printf '#!/bin/sh\n' >"${sandbox}/bin/${cmd}"; done
printf '#!/bin/sh\nexit 1\n' >"${sandbox}/bin/pgrep"
chmod +x "${sandbox}"/bin/*
idle_timeouts() { # $1 = OnBattery value; prints the generated timeouts
    printf '#!/bin/sh\necho "b %s"\n' "$1" >"${sandbox}/bin/busctl"
    chmod +x "${sandbox}/bin/busctl"
    env HOME="${sandbox}" XDG_RUNTIME_DIR="${sandbox}" PATH="${sandbox}/bin:${PATH}" \
        bash "${HYPR_REPO}/scripts/idle-apply.sh" >/dev/null 2>&1 || true
    sed -n 's/^ *timeout = //p' "${sandbox}/.config/quickshell-state/hypridle.conf" 2>/dev/null |
        tr '\n' ' '
}
if [[ "$(idle_timeouts false)" == "60 " ]]; then
    ok "idle-apply.sh: plugged-in timeouts, 0 means never"
else
    bad "idle-apply.sh: plugged-in timeouts, 0 means never"
fi
if [[ "$(idle_timeouts true)" == "120 300 600 " ]]; then
    ok "idle-apply.sh: battery timeouts, defaults for missing ones"
else
    bad "idle-apply.sh: battery timeouts, defaults for missing ones"
fi
file_grep "idle-apply.sh keeps lock-before-sleep" \
    'before_sleep_cmd = loginctl lock-session' "${sandbox}/.config/quickshell-state/hypridle.conf"
rm -rf "${sandbox}"

# --- IDLE-5/8/12: lock-before-sleep -----------------------------------------

echo
echo "IDLE-5/8/12 — lock before every suspend (hypridle):"
file_grep "lock_cmd runs lock.sh (in-shell lock, hyprlock fallback — D-180)" \
    'lock_cmd = bash ~/\.config/hypr/scripts/lock\.sh' "${HYPRIDLE_CONF}"
file_grep "lock.sh asks the shell for its lock screen (qs IPC, D-180)" \
    'qs -c shell ipc call shell lock' "${LOCK_SCRIPT}"
file_grep "lock.sh falls back to hyprlock when the shell is down" \
    'exec hyprlock' "${LOCK_SCRIPT}"
file_grep "lock.sh only uses the in-shell lock when its PAM service exists" \
    '/etc/pam\.d/quickshell-lock' "${LOCK_SCRIPT}"
file_grep "lock.sh keeps a single hyprlock instance via pidof" \
    'pidof hyprlock' "${LOCK_SCRIPT}"
file_grep "before_sleep_cmd locks the session (every suspend path)" \
    'before_sleep_cmd = loginctl lock-session' "${HYPRIDLE_CONF}"
file_grep "after_sleep_cmd turns displays back on" \
    'after_sleep_cmd = bash ~/\.config/hypr/scripts/idle-dpms\.sh on' "${HYPRIDLE_CONF}"
file_grep "suspend waits until the session is locked (inhibit_sleep = 3)" \
    'inhibit_sleep = 3' "${HYPRIDLE_CONF}"

# --- IDLE-11: idle inhibitors (D-72) ----------------------------------------

echo
echo "IDLE-11 — application idle inhibitors respected (D-72):"
file_grep "respects D-Bus/logind idle inhibitors" 'ignore_dbus_inhibit = false' "${HYPRIDLE_CONF}"
file_grep "respects systemd-inhibit idle inhibitors" 'ignore_systemd_inhibit = false' "${HYPRIDLE_CONF}"
file_grep "respects Wayland idle inhibitors" 'ignore_wayland_inhibit = false' "${HYPRIDLE_CONF}"
if grep -Eqs 'ignore_inhibit = true' "${HYPRIDLE_CONF}"; then
    bad "no listener overrides idle inhibitors (ignore_inhibit not set)"
else
    ok "no listener overrides idle inhibitors (ignore_inhibit not set)"
fi

# --- IDLE-2/3/4/10: lock screen ---------------------------------------------

echo
echo "IDLE-2/3/4/10 — in-shell Quickshell lock screen (Phase 11, D-180):"
for f in "${LOCK_QML}" "${LOCK_CONTEXT}" "${LOCK_UI[@]}" "${PASSWORD_DOTS}"; do
    if [[ -f "${f}" ]]; then
        ok "${f##*/} present in the shell stow package"
    else
        bad "${f##*/} present in the shell stow package (${f})"
    fi
done
file_grep "lock screen uses ext-session-lock (WlSessionLock)" \
    'WlSessionLock \{' "${LOCK_QML}"
file_grep "lock surfaces are a WlSessionLockSurface with a LockSurface per monitor" \
    'WlSessionLockSurface \{' "${LOCK_QML}"
file_grep "shell.qml instantiates the Lock component" \
    '^    Lock \{\}' "${SHELL_REPO}/shell.qml"
file_grep "shell IPC exposes lock (hypr/scripts/lock.sh target)" \
    'function lock\(\): void' "${SHELL_REPO}/shell.qml"
file_grep "IPC lock routes to ShellState.requestLock" \
    'ShellState\.requestLock\(\)' "${SHELL_REPO}/shell.qml"
file_grep "ShellState persists the locked state + hidden workspaces (D-180)" \
    'lockStatePath' "${SHELL_REPO}/ShellState.qml"
file_grep "lock state is keyed by the Hyprland instance signature (no stale lock)" \
    'HYPRLAND_INSTANCE_SIGNATURE' "${SHELL_REPO}/ShellState.qml"
file_grep "lock PAM authentication via PamContext (Quickshell.Services.Pam)" \
    'PamContext \{' "${LOCK_CONTEXT}"
file_grep "PAM service is quickshell-lock" \
    'config: "quickshell-lock"' "${LOCK_CONTEXT}"
file_grep "lock hides each monitor's workspace while locked (dots slide)" \
    'hiddenWorkspaceBase: 2147483647' "${LOCK_QML}"
file_grep "lock restores the moved workspaces on unlock" \
    'function restoreWorkspaces' "${LOCK_QML}"
file_grep "lock captures the desktop with grim before locking" \
    'grim -o' "${LOCK_QML}"
file_grep "background blur is controlled by the lock blur setting (D-205)" \
    'blurEnabled: root\.look\.blur' "${LOCK_UI[@]}"
file_grep "background zooms in on entry using the configurable extra zoom (D-205)" \
    'root\.look\.blur \? ShellSettings\.lockBlurExtraZoom' "${LOCK_UI[@]}"
# downAction & co. are `property var`: without an arrow function the call is a
# binding that runs whenever something it reads changes. On the lock screen that
# submitted the password after the first typed character (IDLE-4).
file_grep "unlock button submits the password on click only (IDLE-4)" \
    'onClicked: root\.surface\.context\.tryUnlock\(\)' "${SHELL_REPO}/LockPasswordBar.qml"
if grep -rEn --include='*.qml' \
    '\b(downAction|releaseAction|altAction|middleClickAction): *[A-Za-z_.]+\(' "${SHELL_REPO}"; then
    bad "button actions are functions, not calls run as bindings (IDLE-4)"
else
    ok "button actions are functions, not calls run as bindings (IDLE-4)"
fi
file_grep "password dots flash primary then settle at colOnLayer1 (dots PasswordChars)" \
    'property color color: Theme\.c\.colOnLayer1' "${PASSWORD_DOTS}"
file_grep "large clock and date (IDLE-4, D-336)" \
    'Qt\.formatDateTime\(clock\.date, "dddd d' "${LOCK_UI[@]}"
file_grep "clock uses the configurable background clock font (default weight 350, D-201/D-205)" \
    'weight: ShellSettings\.bgDigitalFontWeight' "${CLOCK_DIGITAL}"
file_grep "background clock time uses the expressive font (dots ClockText, D-171)" \
    'family: Tokens\.fontExpressive' "${CLOCK_TEXT}"
file_grep "keyboard layout indicator (dots Xkb parity, always visible on lock)" \
    'alwaysVisible: ShellSettings\.lockShowLayout' "${LOCK_UI[@]}"
file_grep "masked password field (IDLE-4)" \
    'echoMode: TextInput\.Password' "${LOCK_UI[@]}"
file_grep "native TextInput caret hidden while shape dots are drawn (D-180, D-205)" \
    'cursorVisible: !ShellSettings\.lockMaterialShapeChars' "${LOCK_UI[@]}"
file_grep "material-shape password dots (dots PasswordChars parity)" \
    'PasswordDots \{' "${LOCK_UI[@]}"
file_grep "password dots are left-aligned from the text start" \
    'readonly property real rowX: row\.implicitWidth' "${PASSWORD_DOTS}"
file_grep "password caret sits right after the last shape (dots PasswordChars cursor)" \
    'x: row\.x \+ row\.implicitWidth \+ root\.caretGap' "${PASSWORD_DOTS}"
file_grep "password caret blinks" \
    'id: blinkTimer' "${PASSWORD_DOTS}"
file_grep "wrong password shows the inline error (IDLE-4)" \
    'Wrong password — try again' "${LOCK_UI[@]}"
file_grep "wrong password shakes the toolbar (dots ErrorShake parity)" \
    'id: shake' "${LOCK_UI[@]}"
file_grep "Caps Lock hint (polled from hyprctl devices)" \
    'keyboard_capslock' "${LOCK_UI[@]}"
file_grep "battery indicator from UPower (dots right toolbar)" \
    'UPower\.displayDevice' "${LOCK_UI[@]}"
file_grep "sleep button suspends without a password" \
    'execDetached\(\["systemctl", "suspend"\]\)' "${LOCK_UI[@]}"
file_grep "power button requires the password when enabled and acts directly when off (D-205)" \
    'action: LockContext\.Action\.Poweroff' "${LOCK_UI[@]}"
file_grep "reboot button requires the password when enabled and acts directly when off (D-205)" \
    'action: LockContext\.Action\.Reboot' "${LOCK_UI[@]}"
file_grep "power buttons go through the optional password step (D-205)" \
    'root\.surface\.powerAction\(action\)' "${SHELL_REPO}/LockPowerButtons.qml"
file_grep "power/reboot actions run after PAM success (systemctl)" \
    'execDetached\(\["systemctl", "poweroff"\]\)' "${LOCK_QML}"
if grep -Eiqs 'onboard|squeekboard|osk|virtualkeyboard' "${LOCK_UI[@]}" "${LOCK_QML}" "${LOCK_CONTEXT}"; then
    bad "lock screen starts no on-screen keyboard (IDLE-10, D-50)"
else
    ok "lock screen starts no on-screen keyboard (IDLE-10, D-50)"
fi
file_grep "Super+L locks through loginctl lock-session (IDLE-3)" \
    'hl\.bind\(mod \.\. " \+ L", hl\.dsp\.exec_cmd\("loginctl lock-session"\)' "${KEYBINDS}"
file_grep "Super+L has a cheatsheet description" \
    'description = "Shell: lock screen"' "${KEYBINDS}"
file_grep "session screen Lock tile also locks through logind (IDLE-3, D-182)" \
    '"loginctl", "lock-session"' "${SHELL_REPO}/SessionMenu.qml"
file_grep "session screen actions spawn detached (D-165)" \
    'Quickshell\.execDetached' "${SHELL_REPO}/SessionMenu.qml"
file_grep "control center power button opens the session screen (CC-6, D-182)" \
    'toggleOverlay\("session"\)' "${SHELL_REPO}/ControlCenter.qml"
if [[ -f "${LOCK_PAM_FILE}" ]]; then
    ok "in-shell lock PAM service present (${LOCK_PAM_FILE})"
    file_grep "quickshell-lock PAM stack includes login (pam_faillock)" \
        'include[[:space:]]+(system-auth|login)' "${LOCK_PAM_FILE}"
else
    bad "in-shell lock PAM service present (${LOCK_PAM_FILE}) — run: bash common/scripts/idle.sh"
fi

echo
# --- Lock screen settings parity (IDLE-4, D-205) ----------------------------
echo "IDLE-4 — lock screen settings parity (D-205):"
file_grep "ShellSettings has the lock settings with dots defaults (D-205)" \
    'lockRequirePasswordToPower: false|lockUseHyprlock: false' "${SHELL_REPO}/ShellSettings.qml"
file_grep "LockSurface uses blur, zoom and shape character settings (D-205)" \
    'lockLookFor|lockBlurExtraZoom|lockMaterialShapeChars' "${LOCK_UI[@]}"
file_grep "LockSurface makes power/reboot password optional (D-205)" \
    'lockRequirePasswordToPower' "${LOCK_UI[@]}"
file_grep "Lock.qml supports the Hyprlock backend and launch on startup (D-205)" \
    'lockUseHyprlock|lockLaunchOnStartup|isNewHyprlandInstance' "${LOCK_QML}"
file_grep "Lock.qml unlocks the keyring on unlock when enabled (D-205)" \
    'lockUnlockKeyring|keyring-unlock\.sh|UNLOCK_PASSWORD' "${LOCK_QML}"
file_grep "keyring unlock helper exists (D-205)" \
    'gnome-keyring-daemon|org\.freedesktop\.secrets' "${SHELL_REPO}/scripts/keyring-unlock.sh"
file_grep "lock.sh selects the Hyprlock backend from settings.json (D-205)" \
    'lockUseHyprlock' "${LOCK_SCRIPT}"

echo "IDLE-4 — lock screen designs (D-336):"
for design in horizon:LockHorizon cookie:LockCookie; do
    file_grep "design ${design%%:*} is drawn by ${design#*:}.qml" \
        "${design#*:} \{ surface: root \}" "${LOCK_SURFACE}"
    file_grep "${design#*:}.qml takes the password" \
        'Lock(PasswordField|PasswordBar) \{' "${SHELL_REPO}/${design#*:}.qml"
done
file_grep "Horizon is the default design (D-337)" \
    'property string lockDesign: "horizon"' "${SHELL_REPO}/ShellSettings.qml"
if [[ -e "${SHELL_REPO}/LockClassic.qml" ]] \
    || grep -Eqs 'LockClassic|lockDesigns:.*classic' "${SHELL_REPO}"/*.qml; then
    bad "the Classic design is removed (D-337)"
else
    ok "the Classic design is removed (D-337)"
fi
file_grep "design and its background are saved" \
    'lockLooks: lockLooks' "${SHELL_REPO}/ShellSettings.qml"
file_grep "pictures are dimmed until the clock is readable" \
    'Math\.max\(look\.dim / 100, neededScrim\)' "${SHELL_REPO}/LockBackdrop.qml"
file_grep "a missing or broken picture falls back to the wallpaper (D-338)" \
    'imagePath === failedPath' "${SHELL_REPO}/LockBackdrop.qml"
file_grep "no desktop screenshot when the design does not show it" \
    'lockLook\.source !== "screenshot"' "${LOCK_QML}"
file_grep "Settings previews use a context that cannot authenticate" \
    'context: LockPreviewContext' "${SHELL_REPO}/SettingsLockPreview.qml"
if grep -Eqs 'Pam|execDetached|Process' "${SHELL_REPO}/LockPreviewContext.qml"; then
    bad "the preview context has no PAM, process or power action"
else
    ok "the preview context has no PAM, process or power action"
fi

echo "IDLE-4 — hyprlock fallback lock screen and theme (D-162):"
file_grep "hyprlock.conf sources the generated palette file" \
    '^source = ~/\.config/quickshell-state/hyprlock-colors\.conf' "${HYPRLOCK_CONF}"
file_grep "lock screen background is the blurred screenshot (DESIGN-4/7)" \
    'path = screenshot' "${HYPRLOCK_CONF}"
file_grep "background blur passes 3 (design system)" 'blur_passes = 3' "${HYPRLOCK_CONF}"
file_grep "background blur size 10 (design system)" 'blur_size = 10' "${HYPRLOCK_CONF}"
file_grep "large clock label from \$TIME" 'text = \$TIME' "${HYPRLOCK_CONF}"
file_grep "clock uses the main/UI font Google Sans Flex (D-24, D-171)" \
    'font_family = Google Sans Flex' "${HYPRLOCK_CONF}"
file_grep "date label refreshed every minute (IDLE-4)" \
    'cmd\[update:60000\] date' "${HYPRLOCK_CONF}"
file_grep "user name label (IDLE-4)" 'text = \$USER' "${HYPRLOCK_CONF}"
file_grep "masked password input field" 'input-field \{' "${HYPRLOCK_CONF}"
file_grep "input field is rounded with radiusNormal 17 (D-23)" \
    'rounding = 17' "${HYPRLOCK_CONF}"
file_grep "input field uses Google Sans Flex (D-24, D-171)" \
    'font_family = Google Sans Flex' "${HYPRLOCK_CONF}"
file_grep "input field border uses the palette primary" \
    'outer_color = \$lockPrimary' "${HYPRLOCK_CONF}"
file_grep "input field surface uses the palette surface" \
    'inner_color = \$lockSurface' "${HYPRLOCK_CONF}"
file_grep "wrong password inline error uses the palette error (IDLE-4)" \
    'fail_color = \$lockError' "${HYPRLOCK_CONF}"
file_grep "wrong password shows an inline message with attempts" \
    'fail_text = Wrong password' "${HYPRLOCK_CONF}"
file_grep "input field stays visible (masked field, not faded away)" \
    'fade_on_empty = false' "${HYPRLOCK_CONF}"
file_grep "failed auth resets after fail_timeout (refocus/retry)" \
    'fail_timeout = 2500' "${HYPRLOCK_CONF}"
file_grep "lock animations enabled (expressive motion)" '^[[:space:]]*enabled = true' "${HYPRLOCK_CONF}"
file_grep "emphasizedDecel curve from the design system (D-25)" \
    'bezier = lockEnter, 0\.05, 0\.70, 0\.10, 1\.00' "${HYPRLOCK_CONF}"
file_grep "expressiveEffects curve from the design system (D-25)" \
    'bezier = lockEffects, 0\.34, 0\.80, 0\.34, 1\.00' "${HYPRLOCK_CONF}"
file_grep "no on-screen keyboard on the lock screen (IDLE-10, D-50)" \
    '^general \{' "${HYPRLOCK_CONF}"
if grep -Eiqs 'onboard|squeekboard|osk|virtualkeyboard' "${HYPRLOCK_CONF}"; then
    bad "lock screen starts no on-screen keyboard (IDLE-10, D-50)"
else
    ok "lock screen starts no on-screen keyboard (IDLE-10, D-50)"
fi
# hyprlock 0.9.8 drops pointer/touch clicks while hide_cursor is on (Seat.cpp
# returns before setting m_focusedOutput when HIDECURSOR — D-166), so the
# cursor must stay visible for touch input to reach the lock screen (IDLE-10).
file_grep "touch/pointer clicks dispatched: hide_cursor is off (IDLE-10, D-166)" \
    '^[[:space:]]*hide_cursor[[:space:]]*=[[:space:]]*false' "${HYPRLOCK_CONF}"
if grep -Eqs '^[[:space:]]*hide_cursor[[:space:]]*=[[:space:]]*true' "${HYPRLOCK_CONF}"; then
    bad "hide_cursor is not true (it drops all touch/pointer clicks in hyprlock 0.9.8 — IDLE-10, D-166)"
else
    ok "hide_cursor is not true (it drops all touch/pointer clicks in hyprlock 0.9.8 — IDLE-10, D-166)"
fi
if grep -REqs -- 'hide_input = true' "${HYPRLOCK_CONF}"; then
    bad "password field is masked with dots, not hide_input mode (IDLE-4)"
else
    ok "password field is masked with dots, not hide_input mode (IDLE-4)"
fi

echo
echo "Hyprlock palette generation (D-162):"
file_grep "theme-apply.sh writes the hyprlock palette file" \
    'HYPRLOCK_COLORS=' "${THEME_APPLY}"
file_grep "theme-apply.sh maps wallpaper palette roles to \$lock* variables" \
    '\$lockPrimary = %s' "${THEME_APPLY}"
file_grep "theme-apply.sh applies high contrast to the lock colours (DESIGN-17)" \
    'on_surface="#FFFFFF" on_surface_variant="#F4F4F4"' "${THEME_APPLY}"
file_grep "palette file written on appearance changes" \
    'write_hyprlock_colors$' "${THEME_APPLY}"
if [[ -f "${STATE_DIR}/hyprlock-colors.conf" ]]; then
    ok "hyprlock-colors.conf generated (${STATE_DIR}/hyprlock-colors.conf)"
    for var in lockBackground lockSurface lockOnSurface lockSubtext lockPrimary lockError lockShadow; do
        if grep -qE "^\\\$${var} = rgba\(" "${STATE_DIR}/hyprlock-colors.conf"; then
            ok "hyprlock-colors.conf defines \$${var}"
        else
            bad "hyprlock-colors.conf defines \$${var} (run: bash ~/.config/hypr/scripts/theme-apply.sh --appearance)"
        fi
    done
else
    bad "hyprlock-colors.conf generated in ${STATE_DIR} (run: bash common/scripts/idle.sh)"
fi
if [[ -f "${PAM_FILE}" ]]; then
    ok "hyprlock PAM service present (${PAM_FILE})"
    # The hyprlock package ships `auth include login`; the idle.sh fallback
    # (only written when the package ships none) uses `include system-auth` —
    # both are the Arch stack whose login auth includes pam_faillock.
    file_grep "hyprlock PAM stack includes login/system-auth" \
        'include[[:space:]]+(system-auth|login)' "${PAM_FILE}"
else
    bad "hyprlock PAM service present (${PAM_FILE}) — run: bash common/scripts/idle.sh"
fi

# --- IDLE-6/12: lid and power button rule -----------------------------------

echo
echo "IDLE-6/12 — lid rule and power button (D-41, D-79, D-163):"
file_grep "lid switch on binds lid.sh closed" \
    'hl\.bind\("switch:on:Lid Switch", hl\.dsp\.exec_cmd\(lid \.\. " closed"\)' "${KEYBINDS}"
file_grep "lid switch off binds lid.sh opened" \
    'hl\.bind\("switch:off:Lid Switch", hl\.dsp\.exec_cmd\(lid \.\. " opened"\)' "${KEYBINDS}"
file_grep "lid binds work while locked (locked = true)" \
    'description = "Power: lid closed" \}\)' "${KEYBINDS}"
file_grep "lid binds are in the cheatsheet (Power: descriptions)" \
    'description = "Power: lid (closed|opened)"' "${KEYBINDS}"
file_grep "lid.sh handles closed" 'closed\)' "${LID_SCRIPT}"
file_grep "lid.sh handles opened" 'opened\)' "${LID_SCRIPT}"
file_grep "lid.sh detects an external display (any non-internal monitor)" \
    'select\(\.name != \$m' "${LID_SCRIPT}"
file_grep "lid.sh turns the internal panel off per-monitor when external (IDLE-6)" \
    'hl\.dsp\.dpms\(\{ monitor = .*action = \\"disable\\" \}\)' "${LID_SCRIPT}"
file_grep "lid.sh turns the external output on" \
    'action = \\"enable\\"' "${LID_SCRIPT}"
file_grep "lid.sh locks and suspends with no external display (IDLE-6)" \
    'lock_and_suspend\(\)' "${LID_SCRIPT}"
file_grep "lid.sh guards against an unknown internal monitor name" \
    'any\(\.\[\]; \.name == \$m\)' "${LID_SCRIPT}"
file_grep "lid.sh re-enables the internal panel on lid open" \
    'marker' "${LID_SCRIPT}"
if [[ -f "${LOGIND_DROPIN}" ]]; then
    ok "logind drop-in present (${LOGIND_DROPIN})"
    file_grep "logind ignores the lid switch (Hyprland owns IDLE-6)" \
        '^HandleLidSwitch=ignore' "${LOGIND_DROPIN}"
    file_grep "logind ignores the lid switch on external power" \
        '^HandleLidSwitchExternalPower=ignore' "${LOGIND_DROPIN}"
    file_grep "logind ignores the lid switch when docked" \
        '^HandleLidSwitchDocked=ignore' "${LOGIND_DROPIN}"
    file_grep "power button suspends (lock-before-sleep via hypridle — IDLE-12)" \
        '^HandlePowerKey=suspend' "${LOGIND_DROPIN}"
    file_grep "power button long press stays poweroff (D-79)" \
        '^HandlePowerKeyLongPress=poweroff' "${LOGIND_DROPIN}"
else
    bad "logind drop-in present (${LOGIND_DROPIN}) — run: bash common/scripts/idle.sh"
fi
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
            ok "logind live property ${prop}=${want} (reloaded)"
        else
            bad "logind live property ${prop}=${want} (got '${got:-unset}' — run: sudo systemctl kill -s HUP systemd-logind)"
        fi
    done
else
    note "busctl not available — skipped live logind property checks"
fi

# --- Live session checks ----------------------------------------------------

echo
echo "Live session checks:"
if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
    ok "Hyprland session reachable"
    if hyprctl configerrors 2>/dev/null | grep -q .; then
        bad "no Hyprland config errors"
        hyprctl configerrors 2>/dev/null | sed 's/^/      /'
    else
        ok "no Hyprland config errors"
    fi
    if pgrep -x hypridle >/dev/null 2>&1; then
        ok "hypridle running in the session (IDLE-1)"
    else
        bad "hypridle running in the session (start it: hypridle >/dev/null 2>&1 &)"
    fi
    if pgrep -x hyprlock >/dev/null 2>&1; then
        note "hyprlock (fallback lock screen) is running right now"
    else
        ok "hyprlock not running while unlocked (fallback; in-shell lock is the default)"
    fi
    if command -v qs >/dev/null 2>&1 && qs -c shell ipc call shell state >/dev/null 2>&1; then
        shell_state="$(qs -c shell ipc call shell state 2>/dev/null || true)"
        if grep -q 'locked=' <<<"${shell_state}"; then
            ok "shell IPC reports the lock state (${shell_state})"
        else
            bad "shell IPC reports the lock state (${shell_state:-no output})"
        fi
    else
        note "shell IPC not reachable — skipped the lock-state check (start the shell)"
    fi
    if command -v jq >/dev/null 2>&1; then
        binds="$(hyprctl binds -j 2>/dev/null || true)"
        for desc in "Shell: lock screen" "Power: lid closed" "Power: lid opened"; do
            if jq -e --arg d "${desc}" 'any(.[]; .description == $d)' <<<"${binds}" >/dev/null 2>&1; then
                ok "live bind registered: ${desc}"
            else
                bad "live bind registered: ${desc} (reload: hyprctl reload)"
            fi
        done
    else
        note "jq not available — skipped live bind checks"
    fi
    if command -v systemd-inhibit >/dev/null 2>&1; then
        note "hypridle idle-inhibit handling: systemd-inhibit --list shows inhibitors; see idle-checks.sh"
    fi
else
    note "no running Hyprland session — live checks skipped"
fi
if loginctl show-session "${XDG_SESSION_ID:-self}" -p LockedHint 2>/dev/null | grep -q 'LockedHint=yes'; then
    note "logind reports the session locked right now"
else
    ok "logind reports the session unlocked (running verification inside it)"
fi

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} checks passed, 0 failed — Phase 9 idle/lock checks complete."
    echo "Interactive checks: bash common/scripts/idle-checks.sh (IDLE-1…12)."
    exit 0
fi
echo "Done: ${pass} checks passed, ${fail} failed — Phase 9 idle/lock is not complete yet."
exit 1
