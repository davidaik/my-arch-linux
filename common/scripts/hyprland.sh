#!/usr/bin/env bash
# hyprland.sh — Phase 4: Hyprland session
#
# Decisions: D-11 (foot), D-12 (keyboard us), D-13 (stow), D-41 (tap-to-click),
# D-42/D-51/D-52/D-53 (screenshots), D-44/D-73/D-93 (keybinds), D-65 (natural
# scrolling), D-66/D-67 (monitor rules), D-75 (app theming), D-83 (polkit
# agent), D-84 (portals), D-86 (udiskie), D-92…D-100 (Phase 4 HOW decisions),
# D-187 (application appearance parity: adw-gtk3, KDE platform theme, Darkly,
# kitty/Konsole/Dolphin configs), D-241 (starship prompt + repo-owned bashrc),
# D-245 (Darkly/breeze-plus AUR packages from hyprland-aur.txt).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash common/scripts/hyprland.sh   (or: bash install.sh)
#
# Installs the Hyprland session packages from common/dependencies/hyprland.txt,
# links the stow packages `hypr`, `theme`, `udiskie`, `starship` and `bash` into
# $HOME, creates ~/Pictures/Screenshots, applies the dark app appearance with
# gsettings (D-75)
# and enables the stowed udiskie user unit (D-86, D-101). Idempotent: re-running
# is safe. System-level steps use sudo; the udiskie unit uses systemctl --user.
#
# Output is also saved to docs/reports/<date>-hyprland.txt in the checkout, so
# the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/hyprland.txt"
DEPS_AUR="${COMMON_DIR}/dependencies/hyprland-aur.txt"
STOW_DIR="${COMMON_DIR}/config"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE4_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-hyprland.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 4 — Hyprland session\n'
            printf 'generated: %s\nscript: common/scripts/hyprland.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE4_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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
[[ -d "${STOW_DIR}/hypr" && -d "${STOW_DIR}/theme" && -d "${STOW_DIR}/udiskie" &&
    -d "${STOW_DIR}/starship" && -d "${STOW_DIR}/bash" ]] ||
    die "missing stow packages in ${STOW_DIR} — run this from a checkout of the repo"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — system steps use sudo and udiskie needs systemctl --user"
command -v pacman >/dev/null 2>&1 || die "pacman not found — not an Arch system?"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

echo "Phase 4 — Hyprland session"
echo

# --- Packages (D-92) --------------------------------------------------------

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

(( ${#packages[@]} > 0 )) || die "no packages listed in ${DEPS}"

echo "Installing Hyprland session packages from common/dependencies/hyprland.txt (${#packages[@]}):"
printf '  %s\n' "${packages[@]}"
echo

sudo pacman -Syu --needed "${packages[@]}"

# --- AUR packages (D-177, D-187, D-245) --------------------------------------

aur_packages=()
if [[ -f "${DEPS_AUR}" ]]; then
    while IFS= read -r line; do
        line="${line%%#*}"
        read -r pkg _ <<<"${line}" || true
        [[ -n "${pkg}" ]] && aur_packages+=("${pkg}")
    done <"${DEPS_AUR}"
fi

if (( ${#aur_packages[@]} > 0 )); then
    echo "Installing Hyprland AUR packages from common/dependencies/hyprland-aur.txt (${#aur_packages[@]}):"
    printf '  %s\n' "${aur_packages[@]}"
    echo
    command -v yay >/dev/null 2>&1 ||
        die "yay is required for the AUR packages (${aur_packages[*]}) — run: bash common/scripts/yay.sh first"
    yay -S --needed "${aur_packages[@]}"
fi

# --- Stow packages (D-13, D-95, D-98) ---------------------------------------

command -v stow >/dev/null 2>&1 || die "stow is missing — install it (part of ${DEPS})"

echo
echo "Linking stow packages 'hypr', 'theme', 'udiskie', 'starship' and 'bash' into ${HOME}:"
mkdir -p "${HOME}/.config" "${HOME}/.config/systemd/user"
# D-241: the repo owns ~/.bashrc (starship init). A pre-existing regular file
# (Arch's skeleton .bashrc) makes stow refuse — back it up once, then let stow
# link the repo copy.
if [[ -e "${HOME}/.bashrc" && ! -L "${HOME}/.bashrc" ]]; then
    bashrc_backup="${HOME}/.bashrc.before-my-arch-linux"
    if [[ ! -e "${bashrc_backup}" ]]; then
        cp -p "${HOME}/.bashrc" "${bashrc_backup}"
        echo "  backed up existing ~/.bashrc to ${bashrc_backup}"
    fi
    rm -f "${HOME}/.bashrc"
fi
stow --restow --target="${HOME}" --dir="${STOW_DIR}" hypr udiskie starship bash
# D-184: unfold the theme package so generated gtk.css files can live beside
# the stowed settings.ini files without writing into the repo checkout.
stow --restow --no-folding --target="${HOME}" --dir="${STOW_DIR}" theme
# Phase 7 (D-131): the Qt 5/6 appearance configs are generated live by
# hypr/scripts/theme-apply.sh and no longer stowed — drop an old stow symlink
# if one is still present.
for qtcfg in "${HOME}/.config/qt5ct/qt5ct.conf" "${HOME}/.config/qt6ct/qt6ct.conf"; do
    [[ -L "${qtcfg}" ]] && rm -f "${qtcfg}"
done
printf '  %s -> %s\n' "${HOME}/.config/hypr/hyprland.lua" "$(readlink -f "${HOME}/.config/hypr/hyprland.lua")"
printf '  %s -> %s\n' "${HOME}/.config/gtk-3.0/settings.ini" "$(readlink -f "${HOME}/.config/gtk-3.0/settings.ini")"
printf '  %s -> %s\n' "${HOME}/.config/systemd/user/udiskie.service" "$(readlink -f "${HOME}/.config/systemd/user/udiskie.service")"
printf '  %s -> %s\n' "${HOME}/.config/starship.toml" "$(readlink -f "${HOME}/.config/starship.toml")"
printf '  %s -> %s\n' "${HOME}/.bashrc" "$(readlink -f "${HOME}/.bashrc")"

# --- Screenshot directory (SESSION-7, D-42) ---------------------------------

echo
echo "Creating ~/Pictures/Screenshots:"
mkdir -p "${HOME}/Pictures/Screenshots"
printf '  %s\n' "${HOME}/Pictures/Screenshots"

# --- App appearance (DESIGN-16, D-75, D-98) ---------------------------------

echo
echo "Applying dark app appearance with gsettings (D-75):"
if command -v gsettings >/dev/null 2>&1 &&
    gsettings list-schemas 2>/dev/null | grep -qx 'org.gnome.desktop.interface'; then
    gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
    gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark'
    gsettings set org.gnome.desktop.interface icon-theme 'Adwaita'
    gsettings set org.gnome.desktop.interface cursor-theme 'Adwaita'
    gsettings set org.gnome.desktop.interface cursor-size 24
    gsettings set org.gnome.desktop.interface font-name 'Google Sans Flex Medium 11 @opsz=11,wght=500'
    echo "  color-scheme: $(gsettings get org.gnome.desktop.interface color-scheme)"
    echo "  gtk-theme:    $(gsettings get org.gnome.desktop.interface gtk-theme)"
    echo "  font-name:    $(gsettings get org.gnome.desktop.interface font-name)"
    echo "  cursor:       $(gsettings get org.gnome.desktop.interface cursor-theme) $(gsettings get org.gnome.desktop.interface cursor-size)"
    echo "  (the Phase 7 theme-apply service makes dark/light live, D-131/DESIGN-16)"
    echo "  Qt uses QT_QPA_PLATFORMTHEME=kde (plasma-integration) + the generated kdeglobals"
    echo "  (Kvantum MaterialAdw, breeze-dark icons); Dolphin/Konsole/kitty configs are"
    echo "  stowed in the theme package (D-187)."
else
    echo "  gsettings or the org.gnome.desktop.interface schema is unavailable — skipping."
    echo "  The GTK theme files are stowed in ~/.config/gtk-3.0 and gtk-4.0; the Qt"
    echo "  theme configs are generated live by hypr/scripts/theme-apply.sh (D-131)."
fi

# --- udiskie user unit (D-86, D-99, D-101) ----------------------------------
# The Arch udiskie package ships no systemd unit: our stowed
# ~/.config/systemd/user/udiskie.service is pulled in by graphical-session.target,
# which Hyprland starts on login. Enable it for future sessions and start it now
# when this script runs inside a running session.

echo
echo "Enabling the stowed udiskie user unit for $(id -un) (D-86, D-101):"
systemctl --user daemon-reload ||
    die "cannot reach the user systemd instance — log in at the TTY as $(id -un) and re-run"
if [[ ! -f "${HOME}/.config/systemd/user/udiskie.service" ]]; then
    die "~/.config/systemd/user/udiskie.service is missing — stow the udiskie package (run: bash common/scripts/hyprland.sh)"
fi
systemctl --user enable udiskie.service
if systemctl --user is-active --quiet graphical-session.target 2>/dev/null; then
    systemctl --user start udiskie.service
fi
systemctl --user --no-pager --plain list-unit-files --no-legend udiskie.service 2>/dev/null |
    sed 's/^/  /' || true
systemctl --user is-active --quiet udiskie.service 2>/dev/null &&
    systemctl --user --no-pager --plain list-units --no-legend udiskie.service 2>/dev/null |
    sed 's/^/  /' || true

# --- Next steps -------------------------------------------------------------

echo
echo "Hyprland session installed and configuration stowed."
echo
echo "Start Hyprland from the TTY (SESSION-1):"
echo "  start-hyprland"
echo
echo "Then, from a terminal inside the session (e.g. Super+Return opens foot):"
echo "  cd $(printf '%q' "${REPO_ROOT}")"
echo "  bash common/scripts/verify-hyprland.sh     # automated checks, incl. live session checks"
echo "  bash common/scripts/hyprland-checks.sh     # interactive checks (SESSION-1…4, 7, 10)"
echo
echo "Notes:"
echo "  - hyprpolkitagent and gnome-keyring-daemon start with the session (modules/autostart.lua, D-83, D-88)"
echo "  - gnome-keyring PAM unlock is configured with greetd in Phase 5 (D-88)"
echo "  - hypridle, hyprlock, the Quickshell shell and the remaining keybinds arrive in Phases 6 and 9"
