#!/usr/bin/env bash
# idle.sh — Phase 9: idle timeline, lock screen and lid/power-button rule
#
# Decisions: D-06 (hypridle → lock → suspend), D-41 (idle timings, lid rule),
# D-50 (no on-screen keyboard), D-72 (idle inhibitors), D-79 (power button),
# D-161…D-163 (Phase 9 HOW decisions), D-180 (in-shell Quickshell lock screen,
# hyprlock fallback — Phase 11).
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo:
#   bash common/scripts/idle.sh   (or: bash install.sh)
#
# Installs the Phase 9 idle packages from common/dependencies/idle.txt, stows
# the `hypr` package (hypridle.conf, hyprlock.conf, scripts/lid.sh,
# scripts/idle-dpms.sh, scripts/lock.sh, Super+L and lid switch keybinds,
# hypridle autostart), writes the logind drop-in
# /etc/systemd/logind.conf.d/90-my-arch-linux.conf (HandleLidSwitch=ignore —
# Hyprland owns the lid rule; HandlePowerKey=suspend,
# HandlePowerKeyLongPress=poweroff), ensures the PAM services
# /etc/pam.d/quickshell-lock (the in-shell lock screen, D-180) and
# /etc/pam.d/hyprlock (fallback) exist, and generates the hyprlock palette
# file through theme-apply.sh. Idempotent: re-running is safe. System steps
# use sudo.
#
# Output is also saved to docs/reports/<date>-idle.txt in the checkout, so the
# run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/idle.txt"
STOW_DIR="${COMMON_DIR}/config"
STATE_DIR="${HOME}/.config/quickshell-state"
LOGIND_DROPIN="/etc/systemd/logind.conf.d/90-my-arch-linux.conf"
PAM_FILE="/etc/pam.d/hyprlock"
LOCK_PAM_FILE="/etc/pam.d/quickshell-lock"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Root guard (before report capture) -------------------------------------

# Checked before the report capture block: a `sudo bash common/scripts/idle.sh`
# run would otherwise create a root-owned report file that a later normal-user
# run cannot overwrite (the report captures the output of a subshell run).
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — system steps use sudo"

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE9_IDLE_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-idle.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 9 — idle, lock and lid rule\n'
            printf 'generated: %s\nscript: common/scripts/idle.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE9_IDLE_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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
[[ -f "${STOW_DIR}/hypr/.config/hypr/hypridle.conf" && -f "${STOW_DIR}/hypr/.config/hypr/hyprlock.conf" ]] ||
    die "missing hypridle.conf/hyprlock.conf in ${STOW_DIR}/hypr — run this from a checkout of the repo"
[[ -f "${STOW_DIR}/hypr/.config/hypr/scripts/lid.sh" ]] ||
    die "missing hypr/scripts/lid.sh — run this from a checkout of the repo"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — system steps use sudo"
command -v pacman >/dev/null 2>&1 || die "pacman not found — not an Arch system?"
command -v sudo >/dev/null 2>&1 || die "sudo not found — run this as the sudo user"

echo "Phase 9 — idle, lock and lid rule"
echo

# --- Packages (D-161, D-162) ------------------------------------------------

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

(( ${#packages[@]} > 0 )) || die "no packages listed in ${DEPS}"

echo "Installing idle packages from common/dependencies/idle.txt (${#packages[@]}):"
printf '  %s\n' "${packages[@]}"
echo

sudo pacman -Syu --needed "${packages[@]}"

# --- Stow the hypr package (hypridle.conf, hyprlock.conf, scripts, binds) ----

command -v stow >/dev/null 2>&1 || die "stow is missing — install it (part of hyprland.txt)"

echo
echo "Linking the stow package 'hypr' into ${HOME} (hypridle.conf, hyprlock.conf, scripts, binds):"
mkdir -p "${HOME}/.config"
stow --restow --target="${HOME}" --dir="${STOW_DIR}" hypr
printf '  %s -> %s\n' "${HOME}/.config/hypr/hypridle.conf" "$(readlink -f "${HOME}/.config/hypr/hypridle.conf")"
printf '  %s -> %s\n' "${HOME}/.config/hypr/hyprlock.conf" "$(readlink -f "${HOME}/.config/hypr/hyprlock.conf")"
printf '  %s -> %s\n' "${HOME}/.config/hypr/scripts/lid.sh" "$(readlink -f "${HOME}/.config/hypr/scripts/lid.sh")"
printf '  %s -> %s\n' "${HOME}/.config/hypr/scripts/idle-dpms.sh" "$(readlink -f "${HOME}/.config/hypr/scripts/idle-dpms.sh")"
printf '  %s -> %s\n' "${HOME}/.config/hypr/scripts/lock.sh" "$(readlink -f "${HOME}/.config/hypr/scripts/lock.sh")"

# --- logind: lid and power button (IDLE-6, IDLE-12, D-41, D-79, D-163) -------

echo
echo "Writing ${LOGIND_DROPIN} (lid owned by Hyprland; power button locks + suspends):"
sudo install -d -m 0755 /etc/systemd/logind.conf.d
sudo tee "${LOGIND_DROPIN}" >/dev/null <<'EOF'
# /etc/systemd/logind.conf.d/90-my-arch-linux.conf — written by
# common/scripts/idle.sh (Phase 9, IDLE-6/12, D-41, D-79, D-163).
#
# Lid close is handled by Hyprland switch binds (modules/keybinds.lua ->
# scripts/lid.sh) because the rule depends on the connected displays (IDLE-6:
# external display -> stay awake with the internal panel off; otherwise lock +
# suspend). logind must therefore ignore the lid switch while logind would
# otherwise suspend unconditionally.
#
# Power button press: suspend; hypridle locks the session before every sleep
# (IDLE-5, IDLE-12, D-79). Holding the power button for a forced power-off
# remains firmware/logind behaviour (HandlePowerKeyLongPress=poweroff).
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
HandlePowerKey=suspend
HandlePowerKeyLongPress=poweroff
EOF
sudo chmod 0644 "${LOGIND_DROPIN}"
# logind re-reads its configuration on SIGHUP (no session is logged out).
sudo systemctl kill -s HUP systemd-logind || true
for prop in HandleLidSwitch HandleLidSwitchExternalPower HandleLidSwitchDocked HandlePowerKey HandlePowerKeyLongPress; do
    value="$(busctl get-property org.freedesktop.login1 /org/freedesktop/login1 \
        org.freedesktop.login1.Manager "${prop}" 2>/dev/null || echo '?')"
    printf '  %s=%s\n' "${prop}" "${value}"
done

# --- PAM for the lock screen (IDLE-4, D-180) --------------------------------

echo
echo "Ensuring the lock-screen PAM services (${LOCK_PAM_FILE} for the in-shell lock, ${PAM_FILE} for the hyprlock fallback):"
if [[ -f "${LOCK_PAM_FILE}" ]]; then
    echo "  ${LOCK_PAM_FILE} already present"
else
    # Same login stack as the hyprlock service: the login password with
    # pam_faillock, so failed attempts are shared with sudo/login (IDLE-4).
    sudo tee "${LOCK_PAM_FILE}" >/dev/null <<'EOF'
#%PAM-1.0
# /etc/pam.d/quickshell-lock — written by common/scripts/idle.sh (IDLE-4, D-180).
# PAM service of the in-shell Quickshell lock screen (LockContext.qml).
auth        include     login
EOF
    sudo chmod 0644 "${LOCK_PAM_FILE}"
    echo "  ${LOCK_PAM_FILE} written (system-auth)"
fi
if [[ -f "${PAM_FILE}" ]]; then
    echo "  ${PAM_FILE} already present"
else
    # Same content as the file the Arch hyprlock package ships (IDLE-4): the
    # login stack authenticates with the login password and keeps pam_faillock.
    sudo tee "${PAM_FILE}" >/dev/null <<'EOF'
#%PAM-1.0
# /etc/pam.d/hyprlock — written by common/scripts/idle.sh (Phase 9, IDLE-4).
# The hyprlock package normally ships this file; this fallback matches it.
auth        include     login
EOF
    sudo chmod 0644 "${PAM_FILE}"
    echo "  ${PAM_FILE} written (system-auth)"
fi

# --- hyprlock palette file (IDLE-4, D-162) ----------------------------------

echo
echo "Generating the hyprlock palette file (${STATE_DIR}/hyprlock-colors.conf):"
mkdir -p "${STATE_DIR}"
if [[ -f "${HOME}/.config/hypr/scripts/theme-apply.sh" ]]; then
    bash "${HOME}/.config/hypr/scripts/theme-apply.sh" --appearance || true
fi
if [[ -f "${STATE_DIR}/hyprlock-colors.conf" ]]; then
    sed 's/^/  /' "${STATE_DIR}/hyprlock-colors.conf"
else
    echo "  [warn] ${STATE_DIR}/hyprlock-colors.conf was not generated — hyprlock.conf sources it"
fi

# --- Session state ----------------------------------------------------------

echo
echo "Session state:"
if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
    if pgrep -x hypridle >/dev/null 2>&1; then
        echo "  hypridle is running"
    else
        echo "  hypridle is not running yet — it starts at the next login (modules/autostart.lua)"
        echo "  start it now in this session:  bash ~/.config/hypr/scripts/idle-apply.sh"
    fi
    if pgrep -x hyprlock >/dev/null 2>&1; then
        echo "  hyprlock is running (fallback lock screen)"
    else
        echo "  hyprlock not running (fallback only; the in-shell lock is the default)"
    fi
else
    echo "  no Hyprland session — hypridle starts at the next login"
fi

# --- Next steps -------------------------------------------------------------

echo
echo "Idle, lock and the lid rule installed."
echo
echo "Log out and back in (or reload Hyprland and start hypridle) so the new"
echo "keybinds, the lid switch binds and hypridle are active:"
echo "  hyprctl reload"
echo "  bash ~/.config/hypr/scripts/idle-apply.sh"
echo "  # or log out to the greeter and back in"
echo
echo "Then verify (from foot, Super+Return):"
echo "  cd $(printf '%q' "${REPO_ROOT}")"
echo "  bash common/scripts/verify-idle.sh    # automated checks (incl. live session checks)"
echo "  bash common/scripts/idle-checks.sh    # interactive checks (IDLE-1…12)"
echo
echo "Behaviour (D-41, IDLE-1…12):"
echo "  - idle: 2 min screens off · 5 min lock screen · 15 min lock + suspend by"
echo "    default; change it in Settings → Power (D-342)"
echo "  - Super+L and the session screen Lock tile show the same lock screen"
echo "    (in-shell Quickshell lock; hyprlock only when the shell is not running)"
echo "  - before every suspend the session locks first; wake shows the lock screen"
echo "  - lid: no external display -> lock + suspend; external display -> stay"
echo "    awake with the internal panel off"
echo "  - power button: lock + suspend (long press remains poweroff)"
echo "  - application idle inhibitors pause the timeline (e.g. video playback)"