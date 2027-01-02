#!/usr/bin/env bash
# verify-hyprland.sh — check Phase 4 (Hyprland session)
#
# Decisions: D-11 (foot), D-13 (stow), D-41/D-65 (input), D-42/D-51/D-52/D-53
# (screenshots), D-44/D-73/D-93 (keybinds), D-66/D-67 (monitors), D-75 (app
# theming), D-83 (polkit agent), D-84 (portals), D-86 (udiskie), D-92…D-100
# (Phase 4 HOW decisions), D-241 (starship prompt).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash verify.sh                                 # entry point — Phases 1–4
#   bash common/scripts/verify-hyprland.sh         # this script directly
#   # inside the Hyprland session (foot): the live SESSION checks run too
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero if
# any fail. Checks the session packages, the stow symlinks into the repo, the
# screenshot directory, the tools, the static configuration (monitors, input,
# decoration/animation mapping, screenshot and Alt+Tab binds, autostart, dark
# app theme, portal preference). Inside a running Hyprland session it also
# checks config errors, monitors, live options, grim capture, clipboard, the
# polkit agent process, the udiskie unit and the session environment.
# Lists the interactive checks that remain (hyprland-checks.sh).
#
# Output is also saved to docs/reports/<date>-verify-hyprland.txt in the
# checkout, so the run can be committed and reviewed. NO_REPORT=1 skips this;
# REPORT_DIR overrides the directory.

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

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — the session checks need your runtime directory"
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE4_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-hyprland.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 4 — verify Hyprland session\n'
            printf 'generated: %s\nscript: common/scripts/verify-hyprland.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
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

printf 'Verifying Phase 4 — Hyprland session\n'
echo

HOME_CFG="${HOME}/.config"
HYPR_DIR="${HOME_CFG}/hypr"

# --- Packages (D-92) --------------------------------------------------------

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

echo "Packages:"
if ! command -v pacman >/dev/null 2>&1; then
    bad "pacman available (not an Arch system?)"
else
    missing_pkgs="$(pacman -T "${packages[@]}" 2>/dev/null || true)"
    if [[ -z "${missing_pkgs}" ]]; then
        ok "session packages installed (${#packages[@]} from hyprland.txt)"
    else
        bad "session packages installed (missing: ${missing_pkgs})"
    fi
    if [[ -f "${DEPS_AUR}" ]]; then
        aur_packages=()
        while IFS= read -r line; do
            line="${line%%#*}"
            read -r pkg _ <<<"${line}" || true
            [[ -n "${pkg}" ]] && aur_packages+=("${pkg}")
        done <"${DEPS_AUR}"
        if (( ${#aur_packages[@]} > 0 )); then
            missing_aur="$(pacman -T "${aur_packages[@]}" 2>/dev/null || true)"
            if [[ -z "${missing_aur}" ]]; then
                ok "session AUR packages installed (${#aur_packages[@]} from hyprland-aur.txt)"
            else
                bad "session AUR packages installed (missing: ${missing_aur} — run: bash common/scripts/hyprland.sh)"
            fi
        fi
    fi
fi

# --- Stow links (SESSION-10, D-13) ------------------------------------------

echo
echo "Stow packages (hypr, theme, udiskie, starship, bash) linked into \$HOME:"

repo_real="$(readlink -f "${REPO_ROOT}")"

stow_link_in_repo() { # $1 = path relative to $HOME; true when the path itself
                      # or a parent directory is a symlink resolving into the repo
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
    # GNU stow may link the file itself or fold a whole directory into one
    # symlink (~/.config/hypr -> repo/.../hypr), so accept either: the file must
    # resolve to the repo source and be reached through a symlink into the repo.
    [[ -e "${link}" ]] || return 1
    [[ "$(readlink -f "${link}")" == "$(readlink -f "${src}")" ]] || return 1
    stow_link_in_repo "$1"
}

stow_files=(
    ".config/hypr/hyprland.lua|common/config/hypr/.config/hypr/hyprland.lua"
    ".config/hypr/modules/colors.lua|common/config/hypr/.config/hypr/modules/colors.lua"
    ".config/hypr/modules/env.lua|common/config/hypr/.config/hypr/modules/env.lua"
    ".config/hypr/modules/monitors.lua|common/config/hypr/.config/hypr/modules/monitors.lua"
    ".config/hypr/modules/input.lua|common/config/hypr/.config/hypr/modules/input.lua"
    ".config/hypr/modules/decoration.lua|common/config/hypr/.config/hypr/modules/decoration.lua"
    ".config/hypr/modules/rules.lua|common/config/hypr/.config/hypr/modules/rules.lua"
    ".config/hypr/modules/state.lua|common/config/hypr/.config/hypr/modules/state.lua"
    ".config/hypr/modules/animations.lua|common/config/hypr/.config/hypr/modules/animations.lua"
    ".config/hypr/modules/workspaces.lua|common/config/hypr/.config/hypr/modules/workspaces.lua"
    ".config/hypr/modules/keybinds.lua|common/config/hypr/.config/hypr/modules/keybinds.lua"
    ".config/hypr/modules/autostart.lua|common/config/hypr/.config/hypr/modules/autostart.lua"
    ".config/hypr/scripts/screenshot.sh|common/config/hypr/.config/hypr/scripts/screenshot.sh"
    ".config/xdg-desktop-portal/portals.conf|common/config/hypr/.config/xdg-desktop-portal/portals.conf"
    ".config/gtk-3.0/settings.ini|common/config/theme/.config/gtk-3.0/settings.ini"
    ".config/gtk-4.0/settings.ini|common/config/theme/.config/gtk-4.0/settings.ini"
    ".config/chrome-flags.conf|common/config/theme/.config/chrome-flags.conf"
    ".config/code-flags.conf|common/config/theme/.config/code-flags.conf"
    ".config/kitty/kitty.conf|common/config/theme/.config/kitty/kitty.conf"
    ".config/systemd/user/udiskie.service|common/config/udiskie/.config/systemd/user/udiskie.service"
    ".config/starship.toml|common/config/starship/.config/starship.toml"
    ".bashrc|common/config/bash/.bashrc"
)
stow_bad=0
for entry in "${stow_files[@]}"; do
    rel="${entry%%|*}"
    src="${entry#*|}"
    if ! link_ok "${rel}" "${src}"; then
        bad "symlink ${rel} -> ${src} (run: bash common/scripts/hyprland.sh)"
        stow_bad=1
    fi
done
(( stow_bad == 0 )) && ok "all ${#stow_files[@]} Hyprland, theme, udiskie, starship and bash config files are stow symlinks into the repo"

# --- Screenshot directory and tools (SESSION-7, D-42, D-51, D-52) -----------

echo
echo "Screenshot directory and tools:"
check "~/Pictures/Screenshots exists and is writable" \
    test -w "${HOME}/Pictures/Screenshots"

for tool in start-hyprland Hyprland hyprctl foot starship grim slurp satty wl-copy wl-paste notify-send jq brightnessctl wpctl stow gsettings udiskie; do
    check "tool available: ${tool}" command -v "${tool}"
done
check "starship config stowed with the dots-hyprland prompt layout (D-241)" \
    grep -qs '^format = ' "${HOME}/.config/starship.toml"
check "starship prompt styles use the palette-mapped 256-colour indices (D-242)" \
    grep -qsE 'fg:(243|244)|bg:(252|255)' "${HOME}/.config/starship.toml"
check "~/.bashrc initialises starship for interactive shells (D-241)" \
    grep -qs 'starship init bash' "${HOME}/.bashrc"
check "starship renders the prompt (D-241)" starship prompt
check "polkit agent binary present: /usr/lib/hyprpolkitagent/hyprpolkitagent" \
    test -x /usr/lib/hyprpolkitagent/hyprpolkitagent
check "screenshot helper passes bash syntax check" bash -n "${HYPR_DIR}/scripts/screenshot.sh"

# --- Static configuration checks (SESSION-2/3/4, D-42, D-47, D-66/D-67) -----

echo
echo "Configuration files (static checks):"

config_grep() { # $1 = description, $2 = extended regex
    if grep -REqs -- "$2" "${HYPR_DIR}" "${HOME_CFG}/xdg-desktop-portal/portals.conf"; then
        ok "$1"
    else
        bad "$1 (pattern '$2' not found in ~/.config/hypr or ~/.config/xdg-desktop-portal/portals.conf)"
    fi
}

config_grep "monitor rule for internal eDP-1 (preferred, 0x0, scale 1 — D-66)" \
    'output = "eDP-1", *mode = "preferred", *position = "0x0", *scale = 1'
config_grep "external monitor rule positioned right of the laptop (D-03, D-67)" \
    'position = "auto-right"'
config_grep "keyboard layout us (SESSION-4, D-12)" \
    'kb_layout *= "us"'
config_grep "touchpad tap-to-click enabled (D-41)" \
    'tap_to_click *= true'
config_grep "touchpad natural scrolling enabled (D-65)" \
    'natural_scroll *= true'
config_grep "no blur behind application windows (D-305)" \
    'class = "\.\*".*no_blur = true'
config_grep "no shadow on tiled windows (D-305)" \
    'float = false.*no_shadow = true'
config_grep "special workspace outer gap 30 (D-305)" \
    'special:special.*gaps_out = 30'
config_grep "pinned window border rule (D-305)" \
    'name *= "pinned-border"'
config_grep "generated palette colours loaded on config load (D-305)" \
    'loadfile\(.*hyprland-colors\.lua'
config_grep "saved shell settings loaded on config load (SETTINGS-3, D-306)" \
    'require\("modules\.state"\)'
config_grep "window rounding 18 and squircle power 2.5 (design system)" \
    'rounding *= 18'
config_grep "rounding_power 2.5 (design system)" \
    'rounding_power *= 2.5'
config_grep "gaps_in 4 / gaps_out 5 (design system)" \
    'gaps_in *= 4'
config_grep "gaps_out 5 (design system)" \
    'gaps_out *= 5'
config_grep "border_size 1 (design system)" \
    'border_size *= 1'
config_grep "border-drag resize of tiled windows (resize_on_border — D-240)" \
    'resize_on_border *= true'
config_grep "window snap block present (D-240)" \
    'snap *= *\{'
config_grep "snap window_gap 4 (D-240)" \
    'window_gap *= 4'
config_grep "snap monitor_gap 5 (D-240)" \
    'monitor_gap *= 5'
config_grep "snap respect_gaps true (D-240)" \
    'respect_gaps *= true'
config_grep "mouse move bind Super+left-drag (D-240)" \
    'mouse:272", *hl\.dsp\.window\.drag\(\)'
config_grep "mouse move bind Super+middle-drag (D-240)" \
    'mouse:274", *hl\.dsp\.window\.drag\(\)'
config_grep "mouse resize bind Super+right-drag (D-240)" \
    'mouse:273", *hl\.dsp\.window\.resize\(\)'
config_grep "blur enabled with size 10 and 3 passes (design system)" \
    'size *= 10'
config_grep "blur passes 3 (design system)" \
    'passes *= 3'
config_grep "hyprland.lua loads the layer rules module (D-172)" \
    'require\("modules\.rules"\)'
config_grep "bar layer blurred (D-172)" \
    'namespace = "quickshell-bar".*blur = true'
# D-173/D-174/D-204: shell layer windows that carry transparent areas
# (PanelHost scrim, masked Dock window, the bar's 23 px hug-corner strip, the
# sidebar's 5/10 px margins around the 445 px surface) must only blur their
# painted surface, i.e. blur with ignore_alpha — a plain blur blurs the whole
# layer window (the whole screen / a blurred band under the bar / a halo around
# the control center).
config_grep "anchored panel scrim blur ignores the transparent scrim (D-172, D-173)" \
    'namespace = "quickshell-panel".*blur = true.*ignore_alpha = 0\.02.*no_anim = true'
config_grep "calendar and notifications panel blur ignores the transparent scrim (D-311)" \
    'namespace = "quickshell-datetime".*blur = true.*ignore_alpha = 0\.02.*no_anim = true'
config_grep "app launcher is blurred (D-355)" \
    'namespace = "quickshell-launcher".*blur = true.*ignore_alpha = 0\.02.*no_anim = true'
config_grep "battery tooltip blur ignores its transparent margins (D-344)" \
    'namespace = "quickshell-popup".*blur = true.*ignore_alpha = 0\.02.*no_anim = true'
config_grep "control center sidebar is blurred (D-204)" \
    'namespace = "quickshell:sidebarRight".*blur = true'
config_grep "control center sidebar blur ignores the transparent margins/shadow (D-204)" \
    'namespace = "quickshell:sidebarRight".*blur = true.*ignore_alpha = 0\.02'
config_grep "control center sidebar slides by itself (D-204, D-357)" \
    'namespace = "quickshell:sidebarRight".*no_anim = true'
config_grep "dock blur ignores the masked-out screen area (D-173)" \
    'namespace = "quickshell-dock".*blur = true.*ignore_alpha = 0\.02'
config_grep "bar blur ignores the transparent corner strip below the surface (D-174)" \
    'namespace = "quickshell-bar".*blur = true.*ignore_alpha = 0\.02'
# D-202: the settings UI is a real application window (ApplicationWindow,
# settings.qml launched with `qs -p`), floated by a window rule like dots.
config_grep "settings window is floated by default by a window rule (SETTINGS-5, D-202, D-323)" \
    'title = "\^\(my-arch-linux Settings\)\$".*float = true'
if grep -REqs -- 'namespace = "quickshell-(panel|dock|bar)|namespace = "quickshell:sidebarRight"' "${HYPR_DIR}" &&
    ! grep -REqs -- 'namespace = "(quickshell-(panel|dock|bar)|quickshell:sidebarRight)".*ignore_alpha' "${HYPR_DIR}"; then
    bad "shell layers with transparent areas never use blur without ignore_alpha (D-173, D-174, D-204)"
else
    ok "shell layers with transparent areas never use blur without ignore_alpha (D-173, D-174, D-204)"
fi
config_grep "Super+1…0 act on the focused monitor's own workspaces (SESSION-3, D-330)" \
    'workspaces\.focus\(i\)'
# Hyprland and the shell must agree on the ids per monitor.
block_lua="$(sed -n 's/^local BLOCK = \([0-9]*\)$/\1/p' "${HYPR_DIR}/modules/workspaces.lua" 2>/dev/null || true)"
block_qml="$(sed -n 's/.*int workspaceBlock: \([0-9]*\)$/\1/p' "${REPO_ROOT}/common/config/quickshell/.config/quickshell/shell/ShellState.qml" 2>/dev/null || true)"
if [[ -n "${block_lua}" && "${block_lua}" == "${block_qml}" ]]; then
    ok "workspaces per monitor: same block size in Hyprland and the shell (D-330)"
else
    bad "workspaces per monitor: same block size in Hyprland and the shell (D-330) — '${block_lua}' / '${block_qml}'"
fi
config_grep "animation leaves (windowsIn, workspaces) present (D-47)" \
    'leaf = "windowsIn"'
config_grep "workspace animation leaf present (D-47)" \
    'leaf = "workspaces"'
# D-203: the Hyprland animation leaf set matches dots-hyprland
# (hyprland/general.lua) so window open/close fades with the popin like dots.
config_grep "window fade leaves match dots (fadeIn 3, fadeOut 2 — D-203)" \
    'leaf = "fadeIn", *enabled = true, *speed = 3, *bezier = "emphasizedDecel"'
config_grep "window fade-out leaf matches dots (fadeOut 2 — D-203)" \
    'leaf = "fadeOut", *enabled = true, *speed = 2, *bezier = "emphasizedDecel"'
config_grep "special workspace animation leaves match dots (D-203)" \
    'leaf = "specialWorkspaceIn", *enabled = true, *speed = 2\.8, *bezier = "emphasizedDecel", *style = "slidevert"'
config_grep "special workspace out leaf matches dots (D-203)" \
    'leaf = "specialWorkspaceOut", *enabled = true, *speed = 1\.2, *bezier = "emphasizedAccel", *style = "slidevert"'
config_grep "zoom factor animation leaf matches dots (D-203)" \
    'leaf = "zoomFactor", *enabled = true, *speed = 3, *bezier = "standardDecel"'
config_grep "screenshot binds Print / Super+Print / Super+Shift+S / Super+Shift+Print (D-42)" \
    'hl\.bind\("Print",'
config_grep "full-screen screenshot bind Super+Print (D-42)" \
    'mod \.\. " \+ Print"'
config_grep "active-window screenshot bind Super+Shift+Print (D-42)" \
    'mod \.\. " \+ SHIFT \+ Print"'
config_grep "alternate region screenshot bind Super+Shift+S (D-42)" \
    'mod \.\. " \+ SHIFT \+ S"'
config_grep "Alt+Tab window switcher binds (D-73)" \
    'hl\.bind\("ALT \+ Tab"'
config_grep "Shift+Alt+Tab reverse switcher bind (D-73)" \
    'hl\.bind\("ALT \+ SHIFT \+ Tab"'
config_grep "autostart hyprpolkitagent (D-83)" \
    '/usr/lib/hyprpolkitagent/hyprpolkitagent'
config_grep "autostart gnome-keyring secrets service (D-74, D-88)" \
    'gnome-keyring-daemon --start --components=secrets'
config_grep "portal preference: hyprland default with gtk file chooser (D-84)" \
    'default=hyprland;gtk'
config_grep "portal preference: FileChooser=gtk (D-84)" \
    'org\.freedesktop\.impl\.portal\.FileChooser=gtk'

check "GTK 3 settings: stowed icon/cursor theme (D-75, D-98)" \
    grep -q '^gtk-icon-theme-name=Adwaita' "${HOME_CFG}/gtk-3.0/settings.ini"
check "adw-gtk3-dark GTK theme installed (adw-gtk-theme, D-187)" \
    test -d /usr/share/themes/adw-gtk3-dark
check "adw-gtk3 light GTK theme installed (adw-gtk-theme, D-187)" \
    test -d /usr/share/themes/adw-gtk3
check "kitty includes the generated palette theme (D-187)" \
    grep -q '^include ~/.config/kitty/kitty-theme.conf' "${HOME_CFG}/kitty/kitty.conf"
check "Chrome browser flags stowed (D-187)" \
    grep -q '^--ozone-platform-hint=wayland' "${HOME_CFG}/chrome-flags.conf"
check "VS Code flags stowed (D-187)" \
    grep -q '^--ozone-platform-hint=wayland' "${HOME_CFG}/code-flags.conf"
# Phase 12 (D-248/FILES-64): the KDE/Qt theming stack configs
# (kdeglobals, darklyrc, breeze-plus, Kvantum, qt6ct, Dolphin, Konsole) were
# removed with Dolphin/Konsole; verify-files.sh checks their removal.
check "udiskie user unit starts with graphical-session.target (D-101)" \
    grep -q '^WantedBy=graphical-session.target' "${HOME_CFG}/systemd/user/udiskie.service"
check "udiskie user unit stops with the session (PartOf, D-101)" \
    grep -q '^PartOf=graphical-session.target' "${HOME_CFG}/systemd/user/udiskie.service"

# --- App appearance settings (DESIGN-16, D-75) ------------------------------

echo
echo "App appearance (gsettings, D-75):"
if command -v gsettings >/dev/null 2>&1 &&
    gsettings list-schemas 2>/dev/null | grep -qx 'org.gnome.desktop.interface'; then
    scheme="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | tr -d "'" || true)"
    if [[ "${scheme}" == "prefer-dark" ]]; then
        ok "portal color-scheme is prefer-dark (DESIGN-16)"
    else
        bad "portal color-scheme is prefer-dark (got '${scheme:-empty}' — run: bash common/scripts/hyprland.sh)"
    fi
    gtk_theme="$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null | tr -d "'" || true)"
    [[ "${gtk_theme}" == "adw-gtk3-dark" ]] && ok "GTK theme is adw-gtk3-dark (D-187)" ||
        bad "GTK theme is adw-gtk3-dark (got '${gtk_theme:-empty}' — run: bash common/scripts/hyprland.sh)"
else
    bad "gsettings with the org.gnome.desktop.interface schema available (gsettings-desktop-schemas)"
fi

# --- Session services (udiskie user unit, D-86) -----------------------------

echo
echo "Session services:"
if systemctl is-active --quiet udisks2.service 2>/dev/null &&
    systemctl is-enabled --quiet udisks2.service 2>/dev/null; then
    ok "udisks2.service active and enabled at boot (D-86 prerequisite)"
else
    bad "udisks2.service active and enabled at boot (run: bash common/scripts/system-services.sh)"
fi
if systemctl --user is-enabled --quiet udiskie.service 2>/dev/null; then
    ok "udiskie.service user unit enabled (D-86)"
else
    bad "udiskie.service user unit enabled (run: bash common/scripts/hyprland.sh)"
fi

# --- Live session checks (SESSION-1…4, 7, D-84, D-83) -----------------------

echo
echo "Live Hyprland session:"
in_session=0
if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
    in_session=1
fi

if (( in_session == 0 )); then
    note "no running Hyprland session found — live checks skipped"
    note "start it from the TTY with: start-hyprland"
    note "then run this script again from a terminal inside the session (Super+Return opens foot)"
else
    ok "hyprctl reaches a running Hyprland session ($(hyprctl version 2>/dev/null | head -n 1))"

    # Config errors
    errors="$(hyprctl configerrors 2>/dev/null | tr -d '[:space:]' || true)"
    if [[ -z "${errors}" || "${errors,,}" == "noerrors" ]]; then
        ok "Hyprland reports no config errors"
    else
        bad "Hyprland reports no config errors (${errors})"
    fi

    # Monitors (SESSION-3, D-66)
    if command -v jq >/dev/null 2>&1; then
        mon="$(hyprctl -j monitors 2>/dev/null || true)"
        if [[ -n "${mon}" ]]; then
            edp="$(jq -r '.[] | select(.name == "eDP-1") | "\(.width)x\(.height)@\(.refreshRate | round) scale \(.scale)"' <<<"${mon}" 2>/dev/null || true)"
            if [[ "${edp}" == "1920x1080@60 scale 1" ]]; then
                ok "eDP-1 at 1920x1080@60 scale 1 (SESSION-3, D-66)"
            else
                bad "eDP-1 at 1920x1080@60 scale 1 (got '${edp:-eDP-1 not listed}')"
            fi
            externals="$(jq -r --argjson edp_x "$(jq -r '.[] | select(.name == "eDP-1") | .x' <<<"${mon}" 2>/dev/null || echo 0)" \
                '.[] | select(.name != "eDP-1" and .x > $edp_x) | .name' <<<"${mon}" 2>/dev/null || true)"
            if [[ -n "${externals}" ]]; then
                ok "external monitor positioned to the right of eDP-1 (${externals//$'\n'/, }) (D-03)"
            else
                note "no external monitor connected right now (hotplug is checked in hyprland-checks.sh)"
            fi
        else
            bad "hyprctl -j monitors returned monitor data"
        fi
    else
        bad "jq available for monitor checks"
    fi

    # Live options (design-system Hyprland mapping, input)
    hypr_cfg() { # $1 = description, $2 = Lua expression, $3 = expected value
        local desc="$1" expr="$2" want="$3" got
        got="$(hyprctl repl "${expr}" 2>/dev/null | head -n 1 | tr -d '\r' || true)"
        if [[ "${got}" == "${want}" ]]; then
            ok "${desc}"
        elif [[ "${got}" =~ ^-?[0-9.]+$ && "${want}" =~ ^-?[0-9.]+$ ]] &&
            awk -v a="${got}" -v b="${want}" 'BEGIN { d = a - b; if (d < 0) d = -d; exit !(d < 0.001) }'; then
            ok "${desc}"
        else
            bad "${desc} (got '${got:-no value}', expected '${want}')"
        fi
    }

    hypr_cfg "live: keyboard layout us (SESSION-4)" \
        'hl.get_config("input.kb_layout")' "us"
    hypr_cfg "live: touchpad tap-to-click on (D-41)" \
        'hl.get_config("input.touchpad.tap_to_click")' "true"
    hypr_cfg "live: touchpad natural scrolling on (D-65)" \
        'hl.get_config("input.touchpad.natural_scroll")' "true"
    hypr_cfg "live: decoration rounding 18" \
        'hl.get_config("decoration.rounding")' "18"
    hypr_cfg "live: decoration rounding_power 2.5" \
        'hl.get_config("decoration.rounding_power")' "2.5"
    hypr_cfg "live: gaps_in 4" \
        'hl.get_config("general.gaps_in").top' "4"
    hypr_cfg "live: gaps_out 5" \
        'hl.get_config("general.gaps_out").top' "5"
    hypr_cfg "live: border_size 1" \
        'hl.get_config("general.border_size")' "1"
    hypr_cfg "live: resize on border on (D-240)" \
        'hl.get_config("general.resize_on_border")' "true"
    hypr_cfg "live: window snapping enabled (D-240)" \
        'hl.get_config("general.snap.enabled")' "true"
    hypr_cfg "live: blur enabled" \
        'hl.get_config("decoration.blur.enabled")' "true"
    blur_size="$(jq -r '.blurSize // 10' "${HOME}/.config/quickshell-state/settings.json" 2>/dev/null || echo 10)"
    hypr_cfg "live: blur size ${blur_size}, as saved in Settings (D-322)" \
        'hl.get_config("decoration.blur.size")' "${blur_size}"
    hypr_cfg "live: blur passes 3" \
        'hl.get_config("decoration.blur.passes")' "3"
    hypr_cfg "live: blur fades with its surface (D-318)" \
        'hl.get_config("decoration.blur.ignore_opacity")' "false"

    # Border colour: generated palette, or the static default without one. It
    # must survive config reloads (D-36, D-305). Generated rgba(RRGGBBAA) is
    # reported by hyprctl as AARRGGBB.
    colours_lua="${HOME}/.config/quickshell-state/hyprland-colors.lua"
    [[ -f "${colours_lua}" ]] || colours_lua="${HOME}/.config/hypr/modules/colors.lua"
    for key in active_border inactive_border; do
        want="$(sed -nE "s/^ *${key} *= \"rgba\\(([0-9a-fA-F]{6})([0-9a-fA-F]{2})\\)\".*/\\2\\1/p" "${colours_lua}" 2>/dev/null | head -n 1)"
        got="$(hyprctl getoption "general:col.${key}" 2>/dev/null | sed -nE 's/^.*gradient data: ([0-9a-fA-F]+) .*/\1/p' | head -n 1)"
        if [[ -n "${want}" && -n "${got}" ]] && (( 16#${want} == 16#${got} )); then
            ok "live: ${key} matches the palette (D-36, D-305)"
        else
            bad "live: ${key} matches the palette (got '${got:-no value}', expected '${want:-none}'; run: bash ~/.config/hypr/scripts/theme-apply.sh --appearance)"
        fi
    done

    # Session environment (D-84). hl.env() applies to processes started by
    # Hyprland (not to Hyprland's own /proc environ), so inspect a session
    # client (foot) or the systemd user environment, falling back to Hyprland.
    xdg_ok=0
    for pid in $(pgrep -u "$(id -u)" -x foot 2>/dev/null || true) \
        $(pgrep -u "$(id -u)" -x Hyprland 2>/dev/null || true); do
        if tr '\0' '\n' <"/proc/${pid}/environ" 2>/dev/null | grep -qx 'XDG_CURRENT_DESKTOP=Hyprland'; then
            xdg_ok=1
            break
        fi
    done
    if (( xdg_ok == 0 )) && systemctl --user show-environment 2>/dev/null | grep -qx 'XDG_CURRENT_DESKTOP=Hyprland'; then
        xdg_ok=1
    fi
    if (( xdg_ok == 1 )); then
        ok "XDG_CURRENT_DESKTOP=Hyprland set in the session (D-84)"
    else
        bad "XDG_CURRENT_DESKTOP=Hyprland set in the session (D-84 — check modules/env.lua)"
    fi

    # Capture and clipboard (SESSION-7, D-42, D-51)
    tmp_png="$(mktemp --suffix=.png)"
    if grim "${tmp_png}" >/dev/null 2>&1 && [[ -s "${tmp_png}" ]]; then
        ok "grim captures the session (full output, ${tmp_png##*/})"
    else
        bad "grim captures the session (grim failed)"
    fi
    rm -f "${tmp_png}"

    token="phase4-verify-$$"
    if printf '%s' "${token}" | wl-copy --type text/plain >/dev/null 2>&1 &&
        [[ "$(wl-paste --no-newline 2>/dev/null || true)" == "${token}" ]]; then
        ok "wl-copy / wl-paste clipboard round-trip works (D-42)"
    else
        bad "wl-copy / wl-paste clipboard round-trip works (D-42, D-51)"
    fi

    # Session processes (D-83, D-86, D-101)
    if systemctl --user is-active --quiet graphical-session.target 2>/dev/null; then
        ok "graphical-session.target active in the session (starts udiskie.service, D-101)"
    else
        bad "graphical-session.target active in the session (Hyprland starts it on login — check that HYPRLAND_NO_SD_TARGET is not set)"
    fi
    if pgrep -f 'hyprpolkitagent' >/dev/null 2>&1; then
        ok "hyprpolkitagent is running (D-83)"
    else
        bad "hyprpolkitagent is running (D-83 — check modules/autostart.lua)"
    fi
    if systemctl --user is-active --quiet udiskie.service 2>/dev/null; then
        ok "udiskie.service active (D-86)"
    elif pgrep -u "$(id -u)" -f udiskie >/dev/null 2>&1; then
        note "udiskie process running outside udiskie.service — check: systemctl --user status udiskie.service"
    else
        bad "udiskie.service active (D-86 — run: bash common/scripts/hyprland.sh, then log in again)"
    fi
fi

# --- Manual checks still required -------------------------------------------

echo
echo "Interactive checks still required (docs/how/04-hyprland.md):"
echo "  [ ] Hyprland session checks — tiling/floating, monitors hotplug, screenshot keybinds,"
echo "      polkit prompt, portal file picker, USB automount, touch/tap, hardware keys:"
echo "        bash common/scripts/hyprland-checks.sh"
echo "  [ ] Start the session from the TTY (SESSION-1): start-hyprland"
echo "  [ ] Alt+Tab / Shift+Alt+Tab window switcher (D-73) — in hyprland-checks.sh"
echo "  [ ] gnome-keyring PAM unlock is configured with greetd in Phase 5 (D-88)"
echo "  [ ] Shell, hypridle and hyprlock arrive in Phases 6 and 9"

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 && "${in_session}" -eq 1 ]]; then
    echo "Done: ${pass} automated checks passed, 0 failed — complete the interactive checks above to close Phase 4."
    exit 0
elif [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} static checks passed, 0 failed — the live session checks did not run."
    echo "Start Hyprland from the TTY (start-hyprland) and run this script inside the session to complete Phase 4 verification."
    exit 1
fi
echo "Done: ${pass} automated checks passed, ${fail} failed — Phase 4 Hyprland session is not complete yet."
exit 1
