#!/usr/bin/env bash
# shell.sh — Phase 6: Quickshell shell core
#
# Decisions: D-07 (Quickshell UIs), D-09, D-20, D-26, D-28, D-35, D-37, D-71,
# D-112…D-117 (Phase 6 HOW decisions).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash common/scripts/shell.sh   (or: bash install.sh)
#
# Installs the Phase 6 packages from common/dependencies/shell.txt, enables the
# UPower service (battery indicator), stows the `quickshell` package into $HOME
# (shell config with the shared design-token module and reusable widgets inside
# its config root — D-121), ensures the
# user config directory for shell state exists and checks that the Hyprland
# config (keybinds, cliphist autostart, media-keys/shell-start scripts) is
# stowed. Idempotent: re-running is safe. System steps use sudo.
#
# Output is also saved to docs/reports/<date>-shell.txt in the checkout, so the
# run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/shell.txt"
STOW_DIR="${COMMON_DIR}/config"
SHELL_SRC="${COMMON_DIR}/config/quickshell/.config/quickshell/shell"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE6_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-shell.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 6 — Quickshell shell core\n'
            printf 'generated: %s\nscript: common/scripts/shell.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE6_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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
[[ -f "${SHELL_SRC}/shell.qml" ]] ||
    die "missing shell QML in ${SHELL_SRC} — run this from a checkout of the repo"
[[ -f "${COMMON_DIR}/config/quickshell/.config/quickshell/shell/shared/Tokens.js" ]] ||
    die "missing shared token module — run this from a checkout of the repo"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — system steps use sudo"
command -v pacman >/dev/null 2>&1 || die "pacman not found — not an Arch system?"
command -v sudo >/dev/null 2>&1 || die "sudo not found — run this as the sudo user"

echo "Phase 6 — Quickshell shell core"
echo

# --- Packages (D-112) -------------------------------------------------------

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

(( ${#packages[@]} > 0 )) || die "no packages listed in ${DEPS}"

echo "Installing shell packages from common/dependencies/shell.txt (${#packages[@]}):"
printf '  %s\n' "${packages[@]}"
echo

sudo pacman -Syu --needed "${packages[@]}"

# --- UPower service (BAR-11) ------------------------------------------------

echo
echo "Enabling the UPower service for the battery indicator (BAR-11):"
if systemctl list-unit-files upower.service >/dev/null 2>&1; then
    sudo systemctl enable --now upower.service
    systemctl is-enabled upower.service | sed 's/^/  upower.service: /'
    systemctl is-active upower.service | sed 's/^/  upower.service (active): /'
else
    echo "  [warn] upower.service unit not found — is upower installed?"
fi
if systemctl list-unit-files power-profiles-daemon.service >/dev/null 2>&1; then
    sudo systemctl enable --now power-profiles-daemon.service
    systemctl is-enabled power-profiles-daemon.service | sed 's/^/  power-profiles-daemon.service: /'
    systemctl is-active power-profiles-daemon.service | sed 's/^/  power-profiles-daemon.service (active): /'
else
    echo "  [warn] power-profiles-daemon.service unit not found — is power-profiles-daemon installed?"
fi

# --- Stow packages (D-112, D-113, D-116) ------------------------------------

command -v stow >/dev/null 2>&1 || die "stow is missing — install it (part of hyprland.txt)"

echo
echo "Linking stow packages 'quickshell' and 'hypr' into ${HOME}:"
mkdir -p "${HOME}/.config"
# Restow quickshell (shell/, shell/shared/, greeter/ and state files) and hypr
# (the Phase 6 keybinds, autostart and media-keys/shell-start scripts live
# there). The shared design-token module sits INSIDE the shell config root
# (~/.config/quickshell/shell/shared): Quickshell blackholes QML imports that
# leave the config directory (D-121).
stow --restow --target="${HOME}" --dir="${STOW_DIR}" quickshell hypr
printf '  %s -> %s\n' "${HOME}/.config/quickshell/shell/shell.qml" "$(readlink -f "${HOME}/.config/quickshell/shell/shell.qml")"
printf '  %s -> %s\n' "${HOME}/.config/quickshell/shell/shared/Tokens.js" "$(readlink -f "${HOME}/.config/quickshell/shell/shared/Tokens.js")"
printf '  %s -> %s\n' "${HOME}/.config/hypr/scripts/media-keys.sh" "$(readlink -f "${HOME}/.config/hypr/scripts/media-keys.sh")"
printf '  %s -> %s\n' "${HOME}/.config/hypr/scripts/shell-start.sh" "$(readlink -f "${HOME}/.config/hypr/scripts/shell-start.sh")"

# The deployed greeter (/etc/xdg/quickshell/greeter, written by greeter.sh) has
# its own copy of the shared tokens. Phase 6 changed its imports (D-121): if
# the deployed copy is stale, the greeter would fail to load at the next login.
GREETER_SRC="${COMMON_DIR}/config/quickshell/.config/quickshell/greeter"
GREETER_DST="/etc/xdg/quickshell/greeter"
if [[ -d "${GREETER_DST}" ]] && ! diff -rq --exclude=shared "${GREETER_SRC}" "${GREETER_DST}" >/dev/null 2>&1; then
    echo
    echo "[warn] the deployed greeter in ${GREETER_DST} is stale (it imports shared/"
    echo "       tokens with an old path and would fail at login) — run:"
    echo "         bash common/scripts/greeter.sh"
    echo "       before logging out (verify-greeter.sh confirms it)."
fi

# --- User state directory for the shell (DND, theme, bar style) --------------

echo
echo "Creating ~/.config/quickshell-state for shell runtime state:"
# State (DND, bar style, theme choice) lives outside the stowed ~/.config/quickshell
# so writing it never touches the repo checkout (D-112, D-113).
mkdir -p "${HOME}/.config/quickshell-state"
[[ -f "${HOME}/.config/quickshell-state/dnd" ]] || printf 'off\n' >"${HOME}/.config/quickshell-state/dnd"
[[ -f "${HOME}/.config/quickshell-state/theme" ]] || printf 'dark\n' >"${HOME}/.config/quickshell-state/theme"
ls -ld "${HOME}/.config/quickshell-state" | sed 's/^/  /'

# --- Next steps -------------------------------------------------------------

echo
echo "Shell installed."
echo
echo "Log out and back in (or restart Hyprland) so the session autostart runs"
echo "~/.config/hypr/scripts/shell-start.sh and the clipboard watchers:"
echo "  hyprctl dispatch 'hl.dsp.exit()'   # logout to the greeter, then log in again"
echo "  # or, to start the shell now in the running session:"
echo "  bash ${HOME}/.config/hypr/scripts/shell-start.sh >/dev/null 2>&1 &"
echo
echo "Then verify (from foot, Super+Return):"
echo "  cd $(printf '%q' "${REPO_ROOT}")"
echo "  bash common/scripts/verify-shell.sh    # automated checks (incl. live session checks)"
echo "  bash common/scripts/shell-checks.sh    # interactive checks (SHELL, BAR, LAUNCH, …)"
echo
echo "Notes:"
echo "  - keybinds: Super+Space launcher, Super+Tab overview, Super+V clipboard,"
echo "    Super+/ cheatsheet, Super+N notifications, Super+C control center"
echo "  - Phase 7 fills the control center / Wi-Fi / Bluetooth / audio / display panels"
echo "  - live wallpaper palette is generated in Phase 7; dark baseline until then"
