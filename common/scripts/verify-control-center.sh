#!/usr/bin/env bash
# verify-control-center.sh — check Phase 7 (control center, menus, theming,
# OCR, recording, settings)
#
# Decisions: D-07, D-08, D-18, D-20, D-39, D-43, D-75, D-78, D-81, D-125…D-135
# (Phase 7 HOW decisions).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash verify.sh                                   # entry point — Phases 1–7
#   bash common/scripts/verify-control-center.sh     # this script directly
#   # inside the Hyprland session (foot): the live checks run too
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero if
# any fail. Checks the Phase 7 packages and tools, the stow links, the runtime
# state defaults and generated palette files, the QML structure of the new
# surfaces (control center, Wi-Fi, Bluetooth, audio, display, wallpaper
# selector, settings, translation, recording), the Hyprland scripts, keybinds
# and autostart. Inside a running Hyprland session it also checks the live shell
# IPC, the shell-rendered background layer (D-201) and the applied appearance.
#
# Output is also saved to docs/reports/<date>-verify-control-center.txt in the
# checkout, so the run can be committed and reviewed. NO_REPORT=1 skips this;
# REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/control-center.txt"
STOW_DIR="${COMMON_DIR}/config"
QS_REPO="${STOW_DIR}/quickshell/.config/quickshell"
HYPR_REPO="${STOW_DIR}/hypr/.config/hypr"
HYPR_DIR="${HOME}/.config/hypr"
STATE_DIR="${HOME}/.config/quickshell-state"
CACHE_DIR="${HOME}/.cache/quickshell"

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
[[ -f "${QS_REPO}/shell/ControlCenter.qml" ]] ||
    die "missing Phase 7 shell QML in ${QS_REPO}/shell — run this from a checkout of the repo"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE7_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-control-center.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 7 — verify control center, menus, theming, OCR, recording, settings\n'
            printf 'generated: %s\nscript: common/scripts/verify-control-center.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE7_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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

check() { # $1 = description, rest = command
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        ok "${desc}"
    else
        bad "${desc}"
    fi
}

file_grep() { # $1 = description, $2 = extended regex, $3... = files
    local desc="$1" pattern="$2"
    shift 2
    if grep -Eqs -- "${pattern}" "$@"; then
        ok "${desc}"
    else
        bad "${desc} (pattern '${pattern}' not found in $*)"
    fi
}

file_absent() { # $1 = description, $2 = extended regex, $3... = files
    local desc="$1" pattern="$2"
    shift 2
    if grep -Eqs -- "${pattern}" "$@"; then
        bad "${desc} (pattern '${pattern}' must not appear in $*)"
    else
        ok "${desc}"
    fi
}

qml_grep() { # $1 = description, $2 = extended regex, $3... = files/dirs
    local desc="$1" pattern="$2"
    shift 2
    if grep -REqs -- "${pattern}" "$@"; then
        ok "${desc}"
    else
        bad "${desc} (pattern '${pattern}' not found in $*)"
    fi
}

qml_absent() { # $1 = description, $2 = extended regex, $3... = files/dirs
    local desc="$1" pattern="$2"
    shift 2
    if grep -REqs -- "${pattern}" "$@"; then
        bad "${desc} (pattern '${pattern}' must not appear in $*)"
    else
        ok "${desc}"
    fi
}

printf 'Verifying Phase 7 — control center, menus, theming, OCR, recording, settings\n'
echo

# --- Packages (D-125) -------------------------------------------------------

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
        ok "Phase 7 packages installed (${#packages[@]} from control-center.txt)"
    else
        bad "Phase 7 packages installed (missing: ${missing_pkgs} — run: bash common/scripts/control-center.sh)"
    fi
fi

echo
echo "Tools and services:"
for tool in matugen tesseract trans wf-recorder xdg-mime gsettings jq \
    hyprctl qs nmcli wpctl bluetoothctl brightnessctl hyprsunset grim slurp \
    wl-copy notify-send kitty \
    ydotool; do
    check "tool available: ${tool}" command -v "${tool}"
done
check "ydotool user daemon active (on-screen keyboard — D-227)" \
    systemctl --user is-active --quiet ydotool.service
check "${USER} is in the input group (ydotoold /dev/uinput access — D-229)" \
    bash -c "id -nG \"\${USER}\" | tr ' ' '\\n' | grep -qx input"
ydotool_manager_groups_check() {
    local manager_pid input_gid
    manager_pid="$(systemctl --user show --property=MainPID --value 2>/dev/null | tr -d '[:space:]' || true)"
    if [[ -z "${manager_pid}" || "${manager_pid}" == "0" ]]; then
        # systemd 263 reports MainPID 0/empty for the user manager; the
        # manager session's leader PID from loginctl is the same process.
        manager_pid="$(loginctl list-sessions --no-legend 2>/dev/null |
            awk -v u="${USER}" '$3 == u && $6 == "manager" { print $5; exit }' || true)"
    fi
    if [[ -z "${manager_pid}" || "${manager_pid}" == "0" ]]; then
        manager_pid="$(pgrep -u "${USER}" -x systemd 2>/dev/null | head -n 1 || true)"
    fi
    input_gid="$(getent group input 2>/dev/null | cut -d: -f3 || true)"
    [[ -n "${manager_pid}" && "${manager_pid}" != "0" && -n "${input_gid}" ]] || return 1
    [[ -r "/proc/${manager_pid}/status" ]] || return 1
    awk -v gid="${input_gid}" '/^Groups:/ { for (i = 2; i <= NF; i++) if ($i == gid) found = 1 } END { exit !found }' \
        "/proc/${manager_pid}/status"
}
if ydotool_manager_groups_check; then
    ok "systemd --user manager has the input group (ydotoold can open /dev/uinput — D-230)"
else
    bad "systemd --user manager has the input group (it predates the group change — run: systemctl --user exit, then log in again, or reboot — D-230)"
fi
if [[ -e /dev/uinput ]]; then
    uinput_ok=0
    if [[ "$(stat -c '%G' /dev/uinput 2>/dev/null)" == "input" \
        && "$(stat -c '%a' /dev/uinput 2>/dev/null)" == "660" ]]; then
        uinput_ok=1
    fi
    if [[ "${uinput_ok}" == "1" ]] || [[ -w /dev/uinput ]]; then
        ok "/dev/uinput is input:0660 or writable by ${USER} (ydotoold — D-229)"
    else
        bad "/dev/uinput is $(stat -c '%U:%G %a' /dev/uinput 2>/dev/null) — expected input:660 (run: bash common/scripts/control-center.sh; udev rule 80-uinput.rules — D-229)"
    fi
else
    bad "/dev/uinput exists (load the uinput module — ydotoold — D-229)"
fi
check "python3 with Pillow (wallpaper vibrancy — D-48/D-131)" \
    python3 -c 'import PIL'
for svc in NetworkManager bluetooth upower power-profiles-daemon; do
    if systemctl is-active --quiet "${svc}.service" 2>/dev/null; then
        ok "${svc}.service active"
    else
        bad "${svc}.service active (run: bash common/scripts/system-services.sh; shell.sh for upower/power-profiles-daemon)"
    fi
done

# --- Stow links (D-13, D-125) ------------------------------------------------

echo
echo "Stow packages (quickshell, hypr, matugen, theme) linked into \$HOME:"

repo_real="$(readlink -f "${REPO_ROOT}")"

stow_link_in_repo() {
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
    ".config/quickshell/shell/PanelHost.qml|common/config/quickshell/.config/quickshell/shell/PanelHost.qml"
    ".config/quickshell/shell/SidebarRight.qml|common/config/quickshell/.config/quickshell/shell/SidebarRight.qml"
    ".config/quickshell/shell/GlobalFocusGrab.qml|common/config/quickshell/.config/quickshell/shell/GlobalFocusGrab.qml"
    ".config/quickshell/shell/ControlCenter.qml|common/config/quickshell/.config/quickshell/shell/ControlCenter.qml"
    ".config/quickshell/shell/WifiMenu.qml|common/config/quickshell/.config/quickshell/shell/WifiMenu.qml"
    ".config/quickshell/shell/BluetoothMenu.qml|common/config/quickshell/.config/quickshell/shell/BluetoothMenu.qml"
    ".config/quickshell/shell/AudioMenu.qml|common/config/quickshell/.config/quickshell/shell/AudioMenu.qml"
    ".config/quickshell/shell/DisplayPage.qml|common/config/quickshell/.config/quickshell/shell/DisplayPage.qml"
    ".config/quickshell/shell/DisplayArrangement.qml|common/config/quickshell/.config/quickshell/shell/DisplayArrangement.qml"
    ".config/quickshell/shell/DisplayLayout.js|common/config/quickshell/.config/quickshell/shell/DisplayLayout.js"
    ".config/quickshell/shell/WallpaperSelector.qml|common/config/quickshell/.config/quickshell/shell/WallpaperSelector.qml"
    ".config/quickshell/shell/settings.qml|common/config/quickshell/.config/quickshell/shell/settings.qml"
    ".config/quickshell/shell/TranslationOverlay.qml|common/config/quickshell/.config/quickshell/shell/TranslationOverlay.qml"
    ".config/quickshell/shell/RecordingChooser.qml|common/config/quickshell/.config/quickshell/shell/RecordingChooser.qml"
    ".config/quickshell/shell/RecordingIndicator.qml|common/config/quickshell/.config/quickshell/shell/RecordingIndicator.qml"
    ".config/quickshell/shell/MediaSession.qml|common/config/quickshell/.config/quickshell/shell/MediaSession.qml"
    ".config/quickshell/shell/MediaControls.qml|common/config/quickshell/.config/quickshell/shell/MediaControls.qml"
    ".config/quickshell/shell/shared/MorphButton.qml|common/config/quickshell/.config/quickshell/shell/shared/MorphButton.qml"
    ".config/quickshell/shell/DeviceState.qml|common/config/quickshell/.config/quickshell/shell/DeviceState.qml"
    ".config/quickshell/shell/ShellSettings.qml|common/config/quickshell/.config/quickshell/shell/ShellSettings.qml"
    ".config/quickshell/shell/shared/MenuRow.qml|common/config/quickshell/.config/quickshell/shell/shared/MenuRow.qml"
    ".config/quickshell/shell/shared/TextField.qml|common/config/quickshell/.config/quickshell/shell/shared/TextField.qml"
    ".config/matugen/config.toml|common/config/matugen/.config/matugen/config.toml"
    ".config/matugen/templates/palette-dark.json|common/config/matugen/.config/matugen/templates/palette-dark.json"
    ".config/matugen/templates/palette-light.json|common/config/matugen/.config/matugen/templates/palette-light.json"
    ".config/matugen/templates/gtk-3.0/gtk.css|common/config/matugen/.config/matugen/templates/gtk-3.0/gtk.css"
    ".config/matugen/templates/gtk-4.0/gtk.css|common/config/matugen/.config/matugen/templates/gtk-4.0/gtk.css"
    ".config/matugen/templates/hyprland/colors.lua|common/config/matugen/.config/matugen/templates/hyprland/colors.lua"
    ".config/matugen/templates/fuzzel/fuzzel_theme.ini|common/config/matugen/.config/matugen/templates/fuzzel/fuzzel_theme.ini"
    ".config/matugen/templates/wallpaper.txt|common/config/matugen/.config/matugen/templates/wallpaper.txt"
    ".config/foot/foot.ini|common/config/foot/.config/foot/foot.ini"
    ".config/kitty/kitty.conf|common/config/theme/.config/kitty/kitty.conf"
    ".config/chrome-flags.conf|common/config/theme/.config/chrome-flags.conf"
    ".config/code-flags.conf|common/config/theme/.config/code-flags.conf"
    ".config/quickshell/shell/Background.qml|common/config/quickshell/.config/quickshell/shell/Background.qml"
    ".config/hypr/scripts/theme-apply.sh|common/config/hypr/.config/hypr/scripts/theme-apply.sh"
    ".config/hypr/scripts/palette-tool.py|common/config/hypr/.config/hypr/scripts/palette-tool.py"
    ".config/hypr/scripts/session-apply.sh|common/config/hypr/.config/hypr/scripts/session-apply.sh"
    ".config/hypr/scripts/display-apply.sh|common/config/hypr/.config/hypr/scripts/display-apply.sh"
    ".config/hypr/scripts/ocr.sh|common/config/hypr/.config/hypr/scripts/ocr.sh"
    ".config/hypr/scripts/record.sh|common/config/hypr/.config/hypr/scripts/record.sh"
    ".config/hypr/modules/keybinds.lua|common/config/hypr/.config/hypr/modules/keybinds.lua"
    ".config/hypr/modules/autostart.lua|common/config/hypr/.config/hypr/modules/autostart.lua"
    ".config/quickshell/shell/NightLightDialog.qml|common/config/quickshell/.config/quickshell/shell/NightLightDialog.qml"
    ".config/quickshell/shell/DateTimeTabs.qml|common/config/quickshell/.config/quickshell/shell/DateTimeTabs.qml"
    ".config/quickshell/shell/TodoWidget.qml|common/config/quickshell/.config/quickshell/shell/TodoWidget.qml"
    ".config/quickshell/shell/TimerWidget.qml|common/config/quickshell/.config/quickshell/shell/TimerWidget.qml"
    ".config/quickshell/shell/OnScreenKeyboard.qml|common/config/quickshell/.config/quickshell/shell/OnScreenKeyboard.qml"
    ".config/quickshell/shell/OskKey.qml|common/config/quickshell/.config/quickshell/shell/OskKey.qml"
    ".config/quickshell/shell/OskContent.qml|common/config/quickshell/.config/quickshell/shell/OskContent.qml"
    ".config/quickshell/shell/shared/OskLayouts.js|common/config/quickshell/.config/quickshell/shell/shared/OskLayouts.js"
    ".config/hypr/shaders/anti-flashbang.glsl|common/config/hypr/.config/hypr/shaders/anti-flashbang.glsl"
    ".config/hypr/shaders/anti-flashbang-weak.glsl|common/config/hypr/.config/hypr/shaders/anti-flashbang-weak.glsl"
)
stow_bad=0
for entry in "${stow_files[@]}"; do
    rel="${entry%%|*}"
    src="${entry#*|}"
    if ! link_ok "${rel}" "${src}"; then
        bad "symlink ${rel} -> ${src} (run: bash common/scripts/control-center.sh)"
        stow_bad=1
    fi
done
(( stow_bad == 0 )) && ok "all ${#stow_files[@]} Phase 7 shell, matugen and Hyprland files are stow symlinks into the repo"

# --- Scripts syntax (D-13) --------------------------------------------------

echo
echo "Hyprland scripts:"
script_bad=0
for script in theme-apply.sh session-apply.sh display-apply.sh ocr.sh record.sh; do
    if bash -n "${HYPR_REPO}/scripts/${script}" 2>/dev/null; then
        ok "bash -n ${script}"
    else
        bad "bash -n ${script} (syntax error)"
        script_bad=1
    fi
done
(( script_bad == 0 )) || note "fix the syntax of the scripts above and re-run control-center.sh"

file_grep "display-apply.sh uses hyprctl eval hl.monitor (Lua config, D-95/D-130)" \
    'hyprctl eval' "${HYPR_REPO}/scripts/display-apply.sh"
file_grep "display-apply.sh reads monitors.json (DISP-5)" \
    'monitors\.json' "${HYPR_REPO}/scripts/display-apply.sh"
file_grep "display-apply.sh supports disabled outputs (DISP-2)" \
    'disabled = true' "${HYPR_REPO}/scripts/display-apply.sh"
file_grep "display-apply.sh can turn an output on again (DISP-2, D-329)" \
    'disabled = false' "${HYPR_REPO}/scripts/display-apply.sh"
file_grep "display-apply.sh always sends mirror, so it can be turned off (DISP-3, D-329)" \
    '^ *fields=.*mirror = ' "${HYPR_REPO}/scripts/display-apply.sh"
file_grep "display-apply.sh keeps empty fields with a non-whitespace IFS (D-145)" \
    'IFS="[$]{FS}" read' "${HYPR_REPO}/scripts/display-apply.sh"
file_grep "theme-apply.sh runs matugen and writes palette-dark/light (THEME-2)" \
    'matugen image' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh computes wallpaper vibrancy with Pillow (D-48, D-131)" \
    'colorsys\.rgb_to_hls' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh patches the vibrancy field into both palettes (D-48)" \
    'vibrancy: \$v' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh saves the wallpaper path to settings.json (THEME-1, D-201)" \
    'save_wallpaper' "${HYPR_REPO}/scripts/theme-apply.sh"
qml_absent "theme-apply.sh no longer drives hyprpaper (D-201)" \
    'hyprpaper' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh writes gsettings dark/light for GTK + portal (DESIGN-16)" \
    'color-scheme' "${HYPR_REPO}/scripts/theme-apply.sh"
file_absent "theme-apply.sh drops the qt5ct/qt6ct generation (D-248, FILES-64)" \
    'qt6ct|qt5ct' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh applies the generated Hyprland colours live (D-36, D-305)" \
    'hyprctl eval .*HYPRLAND_COLORS' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "palette-tool.py is valid Python (D-184)" \
    '^def main' "${HYPR_REPO}/scripts/palette-tool.py"
if python3 -c 'import ast, sys; ast.parse(open(sys.argv[1], encoding="utf-8").read())' \
    "${HYPR_REPO}/scripts/palette-tool.py" 2>/dev/null; then
    ok "palette-tool.py parses with python3 (D-184)"
else
    bad "palette-tool.py parses with python3 (syntax error)"
fi
file_grep "theme-apply.sh accepts all 9 palette schemes including auto (D-184)" \
    'fruit-salad|monochrome|tonal-spot' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh detects the auto scheme from the image (D-184)" \
    'PALETTE_TOOL.*auto' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh supports an accent colour override (D-184)" \
    'matugen color hex' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh derives terminal colours with palette-tool.py (D-184)" \
    'PALETTE_TOOL.*terminal' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh writes foot colours (D-184)" \
    'FOOT_COLORS=' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "palette-tool.py writes foot cursor as inverted fg/bg (D-239)" \
    "cursor={to_plain_hex\\(terms\\['term0'\\]\\)}" \
    "${HYPR_REPO}/scripts/palette-tool.py"
file_grep "theme-apply.sh applies the OSC terminal sequences (D-184)" \
    'apply_terminal_sequences' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh installs the generated matugen outputs outside the repo (D-184)" \
    'install_generated_file' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh switches foot dark/light theme with signals (D-184)" \
    'reload_foot_theme' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh sets the adw-gtk3 GTK theme (D-187)" \
    'adw-gtk3-dark' "${HYPR_REPO}/scripts/theme-apply.sh"
file_absent "env.lua drops the KDE platform theme (D-248, FILES-64)" \
    'hl\.env\("QT_QPA_PLATFORMTHEME' "${HYPR_REPO}/modules/env.lua"
file_absent "env.lua drops XDG_MENU_PREFIX=plasma- (D-248, FILES-64)" \
    'hl\.env\("XDG_MENU_PREFIX' "${HYPR_REPO}/modules/env.lua"
file_grep "palette-tool.py writes the kitty theme (D-187; Konsole/KDE dropped by D-248)" \
    'def write_kitty_theme' "${HYPR_REPO}/scripts/palette-tool.py"
file_grep "theme-apply.sh calls palette-tool.py apps (D-187)" \
    'PALETTE_TOOL.*apps' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "palette-tool.py renders matugen templates from the palette JSONs (D-225)" \
    'def cmd_render' "${HYPR_REPO}/scripts/palette-tool.py"
file_grep "palette-tool.py maps the prompt palette 232…255 to Material roles (D-242)" \
    'def prompt_palette_overrides' "${HYPR_REPO}/scripts/palette-tool.py"
file_grep "palette-tool.py writes the prompt palette into foot colours and sequences (D-242)" \
    'prompt_palette_overrides\(terms, roles\)' "${HYPR_REPO}/scripts/palette-tool.py"
file_grep "theme-apply.sh re-renders active templates from the cached palettes (D-225)" \
    'PALETTE_TOOL.*render' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "palette-tool.py terminal can keep the palette files untouched (D-225)" \
    'write_json = len\(argv\) < 12' "${HYPR_REPO}/scripts/palette-tool.py"
file_grep "theme-apply.sh --appearance switches terminal/app colours to the active mode (D-225)" \
    'render_active_outputs' "${HYPR_REPO}/scripts/theme-apply.sh"
if awk '/^apply_appearance\(\)/,/^}/' "${HYPR_REPO}/scripts/theme-apply.sh" | grep -q 'generate_palette'; then
    bad "apply_appearance does not regenerate the palette with matugen (D-225)"
else
    ok "apply_appearance does not regenerate the palette with matugen (D-225)"
fi
file_grep "Tokens.js interpolates palettes for the theme transition (D-226)" \
    'function lerpPalette' "${QS_REPO}/shell/shared/Tokens.js"
file_grep "Tokens.js exposes the theme transition duration token (D-226)" \
    'durationThemeTransition' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "D-226 theme rebuild interpolates the palette during a transition" \
    'lerpPalette\(transitionFrom, transitionTo, transitionProgress\)' "${QS_REPO}/shell/shared/Theme.qml"
qml_grep "D-226 dark/light toggle starts the palette colour transition" \
    'rebuild\(true\)' "${QS_REPO}/shell/shared/Theme.qml"
qml_grep "D-226 theme-file reload skips rebuild when the mode already matches" \
    'root\.isDark !== dark' "${QS_REPO}/shell/shared/Theme.qml"
file_grep "theme-apply.sh installs the kitty theme (D-187)" \
    'kitty-theme\.conf' "${HYPR_REPO}/scripts/theme-apply.sh"
file_absent "theme-apply.sh drops the Konsole/KDE colour schemes (D-248, FILES-64)" \
    'MaterialYou\.colorscheme|MaterialYou\.colors' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh reloads kitty after a theme change (D-187)" \
    'reload_kitty_theme' "${HYPR_REPO}/scripts/theme-apply.sh"
file_absent "matugen kdeglobals template removed with the KDE stack (D-248, FILES-64)" \
    'templates\.kde|templates/kde/kdeglobals' "${STOW_DIR}/matugen/.config/matugen/config.toml"
file_grep "session-apply.sh applies input/animations/blur through hyprctl eval (SETTINGS-4)" \
    'hl\.config' "${HYPR_REPO}/scripts/session-apply.sh"
file_grep "session-apply.sh generates hyprland-settings.lua (SETTINGS-3, D-306)" \
    'hyprland-settings\.lua' "${HYPR_REPO}/scripts/session-apply.sh"
file_grep "display-apply.sh generates hyprland-monitors.lua (DISP-5, D-306)" \
    'hyprland-monitors\.lua' "${HYPR_REPO}/scripts/display-apply.sh"
file_grep "session-apply.sh calls display-apply.sh (DISP-5)" \
    'display-apply\.sh' "${HYPR_REPO}/scripts/session-apply.sh"
file_grep "ocr.sh captures with grim + slurp and reads with tesseract (OCR-1)" \
    'tesseract' "${HYPR_REPO}/scripts/ocr.sh"
file_grep "ocr.sh copies the text with wl-copy (OCR-1)" \
    'wl-copy' "${HYPR_REPO}/scripts/ocr.sh"
file_grep "ocr.sh translates with translate-shell and writes translation.json (OCR-2)" \
    'translation\.json' "${HYPR_REPO}/scripts/ocr.sh"
file_grep "ocr.sh reads the configurable target language from settings.json (OCR-2)" \
    'ocrTargetLang' "${HYPR_REPO}/scripts/ocr.sh"
file_grep "ocr.sh shows progress and error notifications (OCR-1)" \
    'Reading text' "${HYPR_REPO}/scripts/ocr.sh"
file_grep "record.sh records with wf-recorder, region or full, optional audio (REC-1/3)" \
    'wf-recorder' "${HYPR_REPO}/scripts/record.sh"
file_grep "record.sh supports optional audio (REC-1)" \
    '\-\-audio' "${HYPR_REPO}/scripts/record.sh"
file_grep "record.sh writes the recording state for the indicator (REC-2)" \
    'recording\.json' "${HYPR_REPO}/scripts/record.sh"
file_grep "record.sh stops on SIGINT and notifies the saved path (REC-2)" \
    'Recording saved' "${HYPR_REPO}/scripts/record.sh"

# --- State defaults and generated palette (THEME-2, D-134) ------------------

echo
echo "Runtime state and generated palette:"
if [[ -d "${STATE_DIR}" ]]; then
    ok "~/.config/quickshell-state exists"
else
    bad "~/.config/quickshell-state exists (run: bash common/scripts/control-center.sh)"
fi
for f in settings.json monitors.json recording.json shell.json; do
    if [[ -f "${STATE_DIR}/${f}" ]] && jq empty "${STATE_DIR}/${f}" >/dev/null 2>&1; then
        ok "state file valid JSON: ${f}"
    else
        bad "state file valid JSON: ${f} (run: bash common/scripts/control-center.sh)"
    fi
done
if [[ -f "${STATE_DIR}/settings.json" ]]; then
    for key in transparency blur reduceMotion highContrast fontScale cursorSize clock24 \
        timeFormat secondPrecision audioProtection audioProtectionMaxIncrease \
        audioProtectionMaxAllowed batteryFullThreshold batteryAutomaticSuspend \
        batterySuspendThreshold batterySounds uiLanguage \
        wallpaperDir wallpaper ocrTargetLang touchpadTapToClick touchpadNaturalScroll \
        sensitivity repeatRate repeatDelay \
        bgParallaxVertical bgParallaxEnableWorkspace bgParallaxEnableSidebar \
        bgParallaxWorkspaceZoom bgClockEnable bgClockPlacementStrategy bgClockStyle \
        bgCookieSides bgCookieDialNumberStyle bgCookieHourHandStyle \
        bgCookieMinuteHandStyle bgCookieSecondHandStyle bgCookieDateStyle \
        bgDigitalFontFamily bgDigitalFontWeight bgDigitalFontSize bgDigitalFontWidth \
        bgDigitalFontRoundness bgClockQuoteEnable bgClockQuoteText bgWeatherEnable \
        bgWeatherPlacementStrategy weatherEnableGPS weatherCity weatherUseUSCS \
        weatherFetchInterval networkingUserAgent resourcesUpdateInterval \
        screenRecordSavePath searchSloppy searchPrefixAction searchPrefixClipboard \
        searchPrefixEmojis searchPrefixMath searchPrefixShellCommand \
        searchPrefixWebSearch searchEngineBaseUrl searchExcludedSites; do
        if jq -e "has(\"${key}\")" "${STATE_DIR}/settings.json" >/dev/null 2>&1; then
            ok "settings.json has the key '${key}'"
        else
            bad "settings.json has the key '${key}'"
        fi
    done
    wp="$(jq -r '.wallpaper // empty' "${STATE_DIR}/settings.json")"
    if [[ -n "${wp}" && -f "${wp}" ]]; then
        ok "selected wallpaper exists: ${wp}"
    else
        bad "selected wallpaper exists (got '${wp:-empty}' — run: bash common/scripts/control-center.sh)"
    fi
fi
if [[ -f "${STATE_DIR}/hyprpaper.conf" ]]; then
    bad "obsolete hyprpaper state config removed (D-201 — wallpaper is shell-rendered; run: bash ~/.config/hypr/scripts/theme-apply.sh --wallpaper)"
else
    ok "hyprpaper state config removed — wallpaper is shell-rendered (THEME-1, D-201)"
fi
for pal in palette-dark.json palette-light.json; do
    if [[ -f "${CACHE_DIR}/${pal}" ]] && jq empty "${CACHE_DIR}/${pal}" >/dev/null 2>&1; then
        ok "generated palette file valid JSON: ${pal}"
        if jq -e '.roles.primary and (.vibrancy | type == "number")' "${CACHE_DIR}/${pal}" >/dev/null 2>&1; then
            ok "${pal}: roles.primary and numeric vibrancy present (THEME-2, D-48)"
        else
            bad "${pal}: roles.primary and numeric vibrancy present (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
        fi
        if jq -e '.roles.term0 and .roles.term15 and .roles.surface_container_low' "${CACHE_DIR}/${pal}" >/dev/null 2>&1; then
            ok "${pal}: terminal roles term0…term15 present (D-184)"
        else
            bad "${pal}: terminal roles term0…term15 present (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
        fi
    else
        bad "generated palette file valid JSON: ${pal} (run: bash ~/.config/hypr/scripts/theme-apply.sh \"$(jq -r '.wallpaper // empty' "${STATE_DIR}/settings.json" 2>/dev/null)\")"
    fi
done
wallpaper_count=0
if [[ -d "${HOME}/.local/share/wallpapers" ]]; then
    wallpaper_count="$(find "${HOME}/.local/share/wallpapers" -maxdepth 1 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) 2>/dev/null | wc -l)"
fi
if (( wallpaper_count >= 3 )); then
    ok "bundled wallpapers installed in ~/.local/share/wallpapers (${wallpaper_count} images — D-39)"
else
    bad "bundled wallpapers installed in ~/.local/share/wallpapers (found ${wallpaper_count}, expected >= 3 — run: bash common/scripts/control-center.sh)"
fi

echo
echo "Generated palette outputs (D-184):"
if [[ -d "${HOME}/.config/gtk-3.0" && ! -L "${HOME}/.config/gtk-3.0" ]] &&
    grep -q '@define-color accent_color' "${HOME}/.config/gtk-3.0/gtk.css" 2>/dev/null; then
    ok "GTK3 gtk.css generated beside the stowed settings.ini (theme unfolded)"
else
    bad "GTK3 gtk.css generated in ~/.config/gtk-3.0 (run: bash common/scripts/control-center.sh, then theme-apply.sh --palette)"
fi
if grep -q '@media (prefers-color-scheme: dark)' "${HOME}/.config/gtk-4.0/gtk.css" 2>/dev/null &&
    grep -q '@media (prefers-color-scheme: light)' "${HOME}/.config/gtk-4.0/gtk.css" 2>/dev/null; then
    ok "GTK4 gtk.css defines light and dark colour blocks"
else
    bad "GTK4 gtk.css defines light and dark colour blocks (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi
if grep -q '^initial-color-theme=' "${STATE_DIR}/foot-colors.ini" 2>/dev/null &&
    grep -q '^\[colors-dark\]' "${STATE_DIR}/foot-colors.ini" &&
    grep -q '^\[colors-light\]' "${STATE_DIR}/foot-colors.ini"; then
    ok "foot colours define dark and light themes (D-184)"
else
    bad "foot colours define dark and light themes (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi
if awk '
    /^\[colors-dark\]$/ { insec = 1; next }
    /^\[/ { insec = 0 }
    insec && /^foreground=/ { fg = substr($0, 12) }
    insec && /^background=/ { bg = substr($0, 12) }
    insec && /^cursor=/ { split(substr($0, 8), c, " "); okc = (c[1] == bg && c[2] == fg) }
    END { exit !(okc && fg != "" && bg != "") }
' "${STATE_DIR}/foot-colors.ini" 2>/dev/null; then
    ok "foot cursor colour is the foreground, not the background (D-239)"
else
    bad "foot cursor colour is the foreground, not the background (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi
# D-242: the starship prompt's 232…255 colours must resolve to the same
# Material roles in foot as in the generated kitty theme.
if awk '
    BEGIN { split("235 240 243 244 245 252 255", idx, " ") }
    FNR == NR {
        if ($0 == "[colors-dark]") { insec = 1; next }
        if ($0 ~ /^\[/) { insec = 0 }
        if (insec && $0 ~ /^(235|240|243|244|245|252|255)=/) {
            split($0, a, "="); foot[a[1]] = tolower(a[2])
        }
        next
    }
    /^color(235|240|243|244|245|252|255) / {
        v = tolower($2); sub(/^#/, "", v); kitty[substr($1, 6)] = v
    }
    END {
        for (i = 1; i <= 7; i++) {
            n = idx[i]
            if (foot[n] == "" || kitty[n] == "" || foot[n] != kitty[n]) exit 1
        }
        exit 0
    }
' "${STATE_DIR}/foot-colors.ini" "${HOME}/.config/kitty/kitty-theme.conf" 2>/dev/null; then
    ok "prompt palette indices 235…255 map to the palette roles in foot and kitty (D-242)"
else
    bad "prompt palette indices 235…255 map to the palette roles in foot and kitty (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi
if grep -q '^include = ~/.config/quickshell-state/foot-colors.ini' "${HOME}/.config/foot/foot.ini" 2>/dev/null; then
    ok "foot.ini includes the generated palette colours"
else
    bad "foot.ini includes the generated palette colours (run: bash common/scripts/control-center.sh)"
fi
if grep -qx 'indicator-format=percentage' "${HOME}/.config/foot/foot.ini" 2>/dev/null; then
    ok "foot.ini shows the scroll position as a percentage (D-334)"
else
    bad "foot.ini shows the scroll position as a percentage (D-334)"
fi
# Primary text (same role as index 243) on the background of the active theme, in
# both sections: foot 1.29 reads the key from [colors-dark] in light mode too.
if awk '
    /^initial-color-theme=/ { act = "[colors-" substr($0, 21) "]" }
    /^\[/ { sec = $0 }
    /^background=/ { bg[sec] = substr($0, 12) }
    /^243=/ { pri[sec] = substr($0, 5) }
    /^scrollback-indicator=/ { ind[sec] = substr($0, 22) }
    END {
        d = "[colors-dark]"; l = "[colors-light]"
        want = pri[act] " " bg[act]
        exit !(pri[act] != "" && bg[act] != "" && ind[d] == want && ind[l] == want)
    }
' "${STATE_DIR}/foot-colors.ini" 2>/dev/null; then
    ok "foot scroll position uses the primary colour without a chip (D-334)"
else
    bad "foot scroll position uses the primary colour without a chip (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi
if [[ -f "${STATE_DIR}/terminal/sequences.txt" ]] && grep -q $'\033]4;0;' "${STATE_DIR}/terminal/sequences.txt"; then
    ok "OSC terminal colour sequences generated (D-184)"
else
    bad "OSC terminal colour sequences generated (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi
if [[ -f "${STATE_DIR}/terminal/sequences.txt" ]] &&
    grep -q $'\033]4;243;' "${STATE_DIR}/terminal/sequences.txt" &&
    grep -q $'\033]4;255;' "${STATE_DIR}/terminal/sequences.txt"; then
    ok "OSC sequences include the starship prompt palette indices (D-242)"
else
    bad "OSC sequences include the starship prompt palette indices (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi
if [[ ! -f "${STATE_DIR}/settings.json" || -f "${STATE_DIR}/hyprland-settings.lua" ]] &&
    [[ ! -f "${STATE_DIR}/monitors.json" || -f "${STATE_DIR}/hyprland-monitors.lua" ]]; then
    ok "saved settings and monitor layout generated for config reloads (D-306)"
else
    bad "saved settings and monitor layout generated for config reloads (run: bash ~/.config/hypr/scripts/session-apply.sh)"
fi
if grep -q 'pinned-border' "${STATE_DIR}/hyprland-colors.lua" 2>/dev/null; then
    ok "generated Hyprland colours Lua present and current (D-184, D-305)"
else
    bad "generated Hyprland colours Lua present (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi
if [[ -f "${HOME}/.config/kitty/kitty-theme.conf" ]] &&
    grep -q '^background ' "${HOME}/.config/kitty/kitty-theme.conf" &&
    grep -q '^color15 ' "${HOME}/.config/kitty/kitty-theme.conf"; then
    ok "generated kitty theme installed with the palette colours (D-187)"
else
    bad "generated kitty theme installed (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi
if grep -q '^include ~/.config/kitty/kitty-theme.conf' "${HOME}/.config/kitty/kitty.conf" 2>/dev/null; then
    ok "kitty.conf includes the generated palette theme (D-187)"
else
    bad "kitty.conf includes the generated palette theme (run: bash common/scripts/hyprland.sh)"
fi
if grep -q '^\[colors\]' "${HOME}/.config/fuzzel/fuzzel_theme.ini" 2>/dev/null &&
    grep -q '^\[colors\]' "${STATE_DIR}/fuzzel_theme.ini" 2>/dev/null; then
    ok "generated fuzzel theme installed (D-184)"
else
    bad "generated fuzzel theme installed (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi
if [[ -f "${STATE_DIR}/wallpaper-path.txt" ]] &&
    [[ "$(tr -d '\n' <"${STATE_DIR}/wallpaper-path.txt")" == "$(jq -r '.wallpaper // empty' "${STATE_DIR}/settings.json" 2>/dev/null)" ]]; then
    ok "wallpaper path file matches the selected wallpaper (D-184)"
else
    bad "wallpaper path file matches the selected wallpaper (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi

# --- QML structural checks (D-121, D-122) ----------------------------------

echo
echo "QML structural checks:"
qml_bad=0
for qml in "${QS_REPO}"/shell/*.qml "${QS_REPO}"/shell/shared/*.qml; do
    [[ -f "${qml}" ]] || continue
    opens="$(tr -cd '{' <"${qml}" | wc -c)"
    closes="$(tr -cd '}' <"${qml}" | wc -c)"
    if [[ "${opens}" != "${closes}" ]]; then
        bad "balanced braces in $(basename "${qml}") ({=${opens} }=${closes})"
        qml_bad=1
    fi
done
(( qml_bad == 0 )) && ok "braces balanced in every shell and shared QML file"

if grep -REqs -- '(color|Color)[[:space:]]*:[[:space:]]*"#' "${QS_REPO}/shell"; then
    bad "no literal colours in shell components (use Theme.c.* tokens only — DESIGN-2)"
else
    ok "no literal colours in shell components (use Theme.c.* tokens only — DESIGN-2)"
fi
if grep -REs -- '^[[:space:]]*import[[:space:]]+"\.\./' "${QS_REPO}/shell" "${QS_REPO}/greeter" >/dev/null 2>&1; then
    bad "QML imports stay inside the config directory (D-121)"
else
    ok "QML imports stay inside the config directory (D-121)"
fi
if grep -rnE '^[[:space:]]*(readonly )?property [A-Za-z0-9_]+ on[A-Z]' \
    "${QS_REPO}"/shell/*.qml "${QS_REPO}"/shell/shared/*.qml >/dev/null 2>&1; then
    bad "no signal-like onX property names (D-120)"
else
    ok "no signal-like onX property names (D-120)"
fi
# D-140: a stray suffix glued after a call (e.g. `Theme.fs(...)r`) is a QML
# syntax error that blackholes the whole shell (Failed to load configuration).
if grep -rnE '\)[a-z]{1,4}([[:space:]]*[];},]|[[:space:]]*$)' \
    "${QS_REPO}"/shell/*.qml "${QS_REPO}"/shell/shared/*.qml 2>/dev/null |
    grep -vE '^[^:]+:[0-9]+:[[:space:]]*(//|\*)' >/dev/null; then
    bad "QML: stray suffix glued to a token (D-140)"
else
    ok "QML: no stray suffix glued to a token (D-140)"
fi
qml_absent "Slider is a controlled component (no internal value assignment — Phase 7)" \
    'value = next' "${QS_REPO}/shell/shared/Slider.qml"
qml_absent "Switch is a controlled component (no internal checked assignment — Phase 7)" \
    'root\.checked = !root\.checked' "${QS_REPO}/shell/shared/Switch.qml"
qml_grep "ShellState imports the shared Theme singleton (D-126/D-131)" \
    'import "shared"' "${QS_REPO}/shell/ShellState.qml"
qml_grep "Theme merges the generated palette roles (THEME-2)" \
    'mergeRoles' "${QS_REPO}/shell/shared/Theme.qml"
qml_grep "Theme derives the container roles (D-131)" \
    'Tokens\.deriveRoles' "${QS_REPO}/shell/shared/Theme.qml"
qml_grep "Theme exposes live font scaling fm (DESIGN-17)" \
    'function fs\(' "${QS_REPO}/shell/shared/Theme.qml"
qml_grep "Theme exposes reduce-motion durations (DESIGN-17)" \
    'function motion\(' "${QS_REPO}/shell/shared/Theme.qml"
qml_grep "Theme highlights high contrast (DESIGN-17)" \
    'highContrast' "${QS_REPO}/shell/shared/Theme.qml"
qml_grep "Theme reads the live settings.json (D-134)" \
    'settings\.json' "${QS_REPO}/shell/shared/Theme.qml"
qml_grep "Tokens: high-contrast role variant (DESIGN-17)" \
    'function contrastRoles' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "Tokens: wallpaper palette container derivation (D-131)" \
    'function deriveRoles' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "Tokens: settings card (dots 1100 x 750) and wallpaper selector sizes (D-46/D-134/D-189)" \
    'settingsWidth = 1100' "${QS_REPO}/shell/shared/Tokens.js"

# --- Shell root and Phase 7 surfaces (D-125/D-126) --------------------------

echo
echo "Shell root and surfaces:"
for surface in PanelHost SidebarRight WallpaperSelector TranslationOverlay RecordingChooser RecordingIndicator; do
    qml_grep "shell root instantiates ${surface}" "^[[:space:]]*${surface} \{" "${QS_REPO}/shell/shell.qml"
done
# Settings UI (D-202): a standalone Quickshell ApplicationWindow like
# dots-hyprland `settings.qml`, not a shell overlay.
qml_grep "settings.qml opts into Qt Quick application mode (SETTINGS-5, D-202)" \
    '^//@ pragma UseQApplication' "${QS_REPO}/shell/settings.qml"
qml_grep "settings.qml is a real ApplicationWindow (SETTINGS-5, D-202)" \
    'ApplicationWindow \{' "${QS_REPO}/shell/settings.qml"
qml_grep "settings.qml sets the window title matched by the Hyprland float rule (D-202)" \
    'title: "my-arch-linux Settings"' "${QS_REPO}/shell/settings.qml"
qml_grep "settings.qml closes and quits the standalone window (D-202)" \
    'onClosing: Qt\.quit\(\)' "${QS_REPO}/shell/settings.qml"
qml_absent "settings.qml is no longer a layer-shell overlay (D-202)" \
    'PanelWindow \{|WlrLayershell' "${QS_REPO}/shell/settings.qml"
qml_absent "shell root no longer instantiates an in-shell Settings overlay (D-202)" \
    '^[[:space:]]*Settings \{' "${QS_REPO}/shell/shell.qml"
qml_absent "shell IPC no longer toggles a settings overlay (D-202)" \
    'case "settings"' "${QS_REPO}/shell/shell.qml"
qml_grep "IPC toggle handles the wallpaper overlay" \
    'case "wallpaper"' "${QS_REPO}/shell/shell.qml"
qml_grep "IPC toggle handles the translation overlay" \
    'case "translation"' "${QS_REPO}/shell/shell.qml"
qml_grep "IPC toggle handles recording start/stop" \
    'case "record"' "${QS_REPO}/shell/shell.qml"
qml_grep "IPC open function for ocr.sh translation results (OCR-2)" \
    'function open\(name: string\)' "${QS_REPO}/shell/shell.qml"
qml_grep "IPC toggleTheme uses the shell theme action (THEME-3, DESIGN-16)" \
    'ShellState\.toggleTheme\(\)' "${QS_REPO}/shell/shell.qml"
qml_grep "PanelHost hosts the three anchored Phase 7 panel bodies (D-126, D-204)" \
    'WifiMenu|BluetoothMenu|AudioMenu' "${QS_REPO}/shell/PanelHost.qml"
for body in WifiMenu BluetoothMenu AudioMenu; do
    qml_grep "PanelHost loads ${body}" "${body}" "${QS_REPO}/shell/PanelHost.qml"
done
qml_grep "SidebarRight hosts the control-center body (D-204)" \
    'ControlCenter' "${QS_REPO}/shell/SidebarRight.qml"
qml_absent "PanelHost no longer hosts the control center (D-204)" \
    'ControlCenter|isControl' "${QS_REPO}/shell/PanelHost.qml"
qml_grep "PanelHost keeps panels without keyboard focus by default (SHELL-2)" \
    'WlrKeyboardFocus\.None' "${QS_REPO}/shell/PanelHost.qml"
qml_grep "PanelHost grants focus only for the Wi-Fi password prompt (WIFI-3, D-127)" \
    'panelKeyboardFocus' "${QS_REPO}/shell/PanelHost.qml"
qml_absent "no leftover PanelPlaceholder references" \
    'PanelPlaceholder' "${QS_REPO}/shell"

# --- Control center (CC-1…6) ------------------------------------------------

echo
echo "Control center (CC-1…6):"
CC="${QS_REPO}/shell/ControlCenter.qml"
qml_grep "CC-1 anchored menu panels below the bar (PanelHost)" 'panelY' "${QS_REPO}/shell/PanelHost.qml"
qml_grep "CC-1 control center is the dedicated dots right sidebar window (D-172, D-204)" \
    'quickshell:sidebarRight' "${QS_REPO}/shell/SidebarRight.qml"
qml_grep "CC-1 dedicated 460 px right-anchored sidebar window (D-204)" \
    'implicitWidth: Tokens\.sidebarWidth' "${QS_REPO}/shell/SidebarRight.qml"
qml_grep "CC-1 sidebar open/close uses the dots slide-right layer animation (D-204)" \
    'namespace = "quickshell:sidebarRight".*animation = "slide right"' \
    "${HYPR_REPO}/modules/rules.lua"
qml_grep "CC-1 dots sidebar geometry tokens (D-172)" \
    'controlSidebarSurfaceWidth = sidebarWidth - elevationMargin - barOuterGap' \
    "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "CC-1 control center 28 px panel radius token (D-308)" \
    'controlPanelRadius = 28' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "CC-1 control center uses the panel radius (D-308)" \
    'radius: Tokens\.controlPanelRadius' "${CC}"
qml_grep "D-308 pressed buttons change shape (MorphButton)" \
    'pressedRadius' "${QS_REPO}/shell/shared/MorphButton.qml"
qml_grep "D-308 connected power-profile group" \
    'component ProfileButton: MorphButton' "${CC}"
qml_grep "CC-1 dots sidebar layer-0 surface with border (D-172)" \
    'Theme\.c\.colLayer0' "${CC}"
qml_grep "CC-1 dots sidebar elevation shadow (D-204)" \
    'RectangularShadow' "${CC}"
qml_grep "CC-1 dots sidebar keeps content loaded while closed (D-204)" \
    'ShellSettings\.sidebarKeepLoaded' "${QS_REPO}/shell/SidebarRight.qml"
qml_grep "CC-1 dots sidebar click-outside GlobalFocusGrab (D-204)" \
    'GlobalFocusGrab' "${QS_REPO}/shell/SidebarRight.qml"
qml_grep "CC-1 dots sidebar OnDemand keyboard focus while open (D-204)" \
    'WlrKeyboardFocus\.OnDemand' "${QS_REPO}/shell/SidebarRight.qml"
qml_grep "CC-1 dots sidebar Esc closes from the content loader (D-204)" \
    'Qt\.Key_Escape' "${QS_REPO}/shell/SidebarRight.qml"
qml_grep "CC-1 dots sidebarRight IPC handler (D-204)" \
    'target: "sidebarRight"' "${QS_REPO}/shell/SidebarRight.qml"
qml_grep "CC-1 dots sidebarRight global shortcuts (D-204)" \
    'name: "sidebarRightToggle"' "${QS_REPO}/shell/SidebarRight.qml"
qml_grep "D-204 GlobalFocusGrab uses HyprlandFocusGrab like dots" \
    'HyprlandFocusGrab' "${QS_REPO}/shell/GlobalFocusGrab.qml"
qml_grep "CC-2 dots Android-style quick toggle component (D-172)" \
    'QuickToggle' "${CC}"
qml_grep "CC-2 dots quick toggle rows are config-driven with per-toggle cell sizes (D-172, D-205)" \
    'cellSize: modelData\.size' "${CC}"
qml_grep "CC-3 dots Material 3 slider component (D-172)" \
    'QuickSlider' "${CC}"
qml_grep "CC-3 dots brightness slider secondary icon and stop indicator (D-175)" \
    'secondaryIcon: "wb_twilight"' "${CC}"
qml_grep "CC-3 dots brightness slider gamma via hyprsunset (D-175)" \
    'hyprctl hyprsunset gamma' "${QS_REPO}/shell/DeviceState.qml"
qml_grep "D-175 shared Slider is the dots M3 slider (configurations)" \
    'sliderTrackRadius|sliderConfigM' "${QS_REPO}/shell/shared/Slider.qml"
qml_grep "D-175 dots slider stop indicators and divider gaps" \
    'stopIndicatorValues|dividerValues' "${QS_REPO}/shell/shared/Slider.qml"
qml_grep "D-308 QuickSlider uses the 40 px expressive track" \
    'sliderConfigExpressive' "${QS_REPO}/shell/QuickSlider.qml"
qml_grep "D-175 dots StyledSwitch metrics in shared Switch" \
    'switchThumbPressed|switchWidth' "${QS_REPO}/shell/shared/Switch.qml"
qml_grep "D-308 quick toggles with a panel are split buttons" \
    'altExpanded' "${QS_REPO}/shell/QuickToggle.qml"
qml_grep "D-205 quick toggles support Android and Classic styles from settings" \
    'sidebarQuickTogglesStyle === "android"|sidebarQuickTogglesStyle === "classic"' "${CC}"
qml_grep "D-222 Control Center Edit button uses the dots edit icon" \
    'icon: "edit"' "${CC}"
qml_grep "D-222 Edit button is Android-style only (dots SidebarRightContent)" \
    'visible: ShellSettings\.sidebarQuickTogglesStyle === "android"' "${CC}"
qml_grep "D-222 Edit button toggles the quick-toggle editor" \
    'Edit quick toggles' "${CC}"
qml_grep "D-222 edit mode lists available/unused toggle types (dots AndroidQuickPanel)" \
    'availableToggleTypes|unusedToggleRows' "${CC}"
qml_grep "D-222 edit mode persists through ShellSettings.setSidebarQuickToggles" \
    'ShellSettings\.setSidebarQuickToggles' "${CC}"
qml_grep "D-222 QuickToggle edit interactions: LMB enable/disable, RMB/hold size, wheel swap" \
    'editToggleEnabled|editToggleSize|editMovePosition' "${QS_REPO}/shell/QuickToggle.qml"
qml_grep "D-222 QuickToggle blocking edit-mode MouseArea (dots AndroidQuickToggleButton)" \
    'onPressAndHold|angleDelta' "${QS_REPO}/shell/QuickToggle.qml"
qml_grep "D-308 edit mode explains its gestures in a hint line" \
    'Click to add or remove, right-click to resize, scroll to move' "${CC}"
qml_grep "D-222 empty quick-toggle list is a valid state" \
    'out\.length > 0 \|\| src\.length === 0' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "D-224 quick toggles grid defaults to 4 columns" \
    'sidebarQuickTogglesColumns: 4' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "D-224 quick-toggle columns clamp fallback is 4 (1–8 range kept)" \
    'num\(p\.sidebarQuickTogglesColumns, 4, 1, 8\)' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "D-223 QuickToggle option tooltips come from the dots model texts" \
    'Right-click to configure|volume mixer & device selector|Click to cycle through power profiles' "${CC}"
qml_grep "D-223 QuickToggle tooltip renders only in edit mode and on unexpanded toggles" \
    'extraVisibleCondition: root\.editMode && !root\.expanded' "${QS_REPO}/shell/QuickToggle.qml"
qml_grep "D-223 QuickToggle exposes the hover state for its tooltip" \
    'property string tooltipText|property bool hovered' "${QS_REPO}/shell/QuickToggle.qml"
qml_absent "D-223 classic quick toggles have no hover tooltip in normal use" \
    'tooltipText: toggleInfo\.name|classicButton\.tooltipText' "${CC}"
qml_absent "CC-5 no calendar, To Do, Timer or notification list in the control center (D-311)" \
    'CalendarCard|NotificationListView|NotificationsCard|TodoWidget|TimerWidget|DateTimeTabs \{' "${CC}"
qml_grep "CC-1 the control center is as tall as its content (D-311)" \
    'sidebarContentLoader\.implicitHeight' "${QS_REPO}/shell/SidebarRight.qml"
qml_grep "D-311 the clock panel has the Calendar / To Do / Timer tabs" \
    'DateTimeTabs \{' "${QS_REPO}/shell/DateTimePanel.qml"
for widget in CalendarCard TodoWidget TimerWidget; do
    qml_grep "D-311 clock panel tab: ${widget}" \
        "${widget} \\{" "${QS_REPO}/shell/DateTimeTabs.qml"
done
qml_grep "D-311 the selected tab persists" \
    'bottomTab: dateTimeTab' "${QS_REPO}/shell/ShellState.qml"
qml_grep "D-227 To Do widget with add dialog and FAB" \
    'Todo\.addTask|showAddDialog' "${QS_REPO}/shell/TodoWidget.qml"
qml_grep "D-227 To Do list persisted in state dir" \
    'stateDir.*todo\.json|todo\.json' "${QS_REPO}/shell/Todo.qml"
qml_grep "D-227 Timer widget has Pomodoro and Stopwatch tabs" \
    'Pomodoro.*Stopwatch|TimerService\.togglePomodoro' "${QS_REPO}/shell/TimerWidget.qml"
qml_grep "D-227 TimerService ports the dots timer state" \
    'focusTime|pomodoroLapDuration|stopwatchRecordLap' "${QS_REPO}/shell/TimerService.qml"
qml_grep "D-227 eye protection dialog instantiated and opened by toggles" \
    'NightLightDialog' "${CC}"
qml_grep "D-227 eye protection dialog: Night Light, Anti-flashbang, Brightness, Gamma" \
    'Eye protection|Anti-flashbang|Night Light|Gamma' "${QS_REPO}/shell/NightLightDialog.qml"
qml_grep "D-227 night light service uses hyprsunset temperature" \
    'hyprctl.*hyprsunset temperature|hyprsunset temperature' "${QS_REPO}/shell/NightLight.qml"
qml_grep "D-227 night light schedule settings (automatic/from/to/color temperature)" \
    'nightLightAutomatic|nightLightFrom|nightLightTo|nightLightColorTemperature' \
    "${QS_REPO}/shell/ShellSettings.qml"
for toggle in idleInhibitor nightLight gameMode \
    onScreenKeyboard antiFlashbang; do
    qml_grep "D-227 quick toggle type '${toggle}' has a Control Center case" \
        "case \"${toggle}\":" "${CC}"
done
qml_grep "D-227 keep awake toggle drives the idle inhibitor" \
    'ShellState\.idleInhibited|IdleInhibitor' "${CC}" "${QS_REPO}/shell/IdleInhibit.qml"
qml_grep "D-227 game mode toggles Hyprland config" \
    'hl\.config|hyprctl.*eval' "${QS_REPO}/shell/GameMode.qml"
qml_grep "D-227 anti-flashbang shader service" \
    'anti-flashbang\.glsl|decoration = \{ screen_shader' "${QS_REPO}/shell/AntiFlashbang.qml"
qml_grep "D-227 anti-flashbang shaders bundled in the hypr package" \
    'overlayOpacityForBrightness' "${HYPR_REPO}/shaders/anti-flashbang.glsl" \
    "${HYPR_REPO}/shaders/anti-flashbang-weak.glsl"
qml_grep "D-227 on-screen keyboard instantiated in the shell root" \
    'OnScreenKeyboard \{' "${QS_REPO}/shell/shell.qml"
qml_grep "D-227 on-screen keyboard bottom overlay layer and ydotool keys" \
    'quickshell:osk|Ydotool\.press' "${QS_REPO}/shell/OnScreenKeyboard.qml" "${QS_REPO}/shell/OskKey.qml"
qml_absent "D-229 no YDOTOOL_SOCKET pin in the session env (ydotoold ignores it; both default to \$XDG_RUNTIME_DIR/.ydotool_socket)" \
    'YDOTOOL_SOCKET' "${HYPR_REPO}/modules/env.lua"
file_grep "D-229 control-center.sh adds the user to the input group" \
    'usermod -aG input' "${COMMON_DIR}/scripts/control-center.sh"
file_grep "D-229 control-center.sh applies the uinput udev rule (udevadm trigger)" \
    'udevadm trigger --sysname-match=uinput' "${COMMON_DIR}/scripts/control-center.sh"
file_grep "D-229 control-center.sh clears the start-limit-hit before enabling" \
    'reset-failed ydotool\.service' "${COMMON_DIR}/scripts/control-center.sh"
qml_grep "D-228 Ydotool probes the ydotool binary and reports missing keys" \
    'command -v ydotool|warnUnavailable' "${QS_REPO}/shell/Ydotool.qml"
qml_grep "D-228 Ydotool notifies when ydotool is unavailable (no silent no-op)" \
    'notify-send.*On-screen keyboard|On-screen keyboard.*notify-send' "${QS_REPO}/shell/Ydotool.qml"
qml_grep "D-228 OSK re-probes ydotool on every open" \
    'Ydotool\.refresh\(\)' "${QS_REPO}/shell/OnScreenKeyboard.qml" "${QS_REPO}/shell/Ydotool.qml"
file_grep "D-228 control-center.sh links a system ydotool unit into the user dir when missing" \
    'ln -sf /usr/lib/systemd/system/ydotool.service' "${COMMON_DIR}/scripts/control-center.sh"
file_grep "D-228 control-center.sh reports a missing ydotool" \
    'ydotool: not installed' "${COMMON_DIR}/scripts/control-center.sh"
qml_grep "D-227 on-screen keyboard IPC and global shortcuts" \
    'target: "osk"|name: "oskToggle"' "${QS_REPO}/shell/OnScreenKeyboard.qml"
qml_grep "D-227 OSK layout data shipped in the shared module" \
    'English \(US\)|German' "${QS_REPO}/shell/shared/OskLayouts.js"
for toggle in idleInhibitor nightLight gameMode \
    onScreenKeyboard antiFlashbang; do
    qml_grep "D-227 ShellSettings allowlist includes '${toggle}'" \
        "\"${toggle}\"" "${QS_REPO}/shell/ShellSettings.qml"
done
qml_grep "D-204 dots sidebar blur layer rule (Hyprland)" \
    'namespace = "quickshell:sidebarRight".*blur = true.*ignore_alpha = 0\.02' "${HYPR_REPO}/modules/rules.lua"
qml_grep "CC-2 Wi-Fi toggle via NetworkManager" 'Networking\.wifiEnabled' "${CC}"
qml_grep "CC-2 Bluetooth toggle via BlueZ adapter" 'btAdapter\.enabled' "${CC}"
qml_grep "CC-2 Do Not Disturb toggle" 'ShellState\.setDnd' "${CC}"
qml_grep "CC-2 dark/light theme toggle" 'ShellState\.setDark' "${CC}"
qml_grep "CC-2 wallpaper selector entry" 'openOverlay\("wallpaper"\)' "${CC}"
qml_grep "CC-2 power profile selector (POWER-2)" 'PowerProfiles\.profile = PowerProfile\.PowerSaver' "${CC}"
qml_grep "CC-2 power profiles import Quickshell.Services.UPower (D-183)" \
    '^import Quickshell\.Services\.UPower$' "${CC}"
qml_grep "CC-3 output volume slider + mute" 'sinkAudio\.volume|sinkAudio\.muted' "${CC}"
qml_grep "CC-3 microphone volume slider + mute" 'sourceAudio\.volume|sourceAudio\.muted' "${CC}"
qml_grep "CC-3 brightness slider via brightnessctl" 'brightnessctl set' "${CC}"
qml_grep "CC-3 brightness read with brightnessctl g/m like dots (D-176)" \
    'brightnessctl g' "${CC}"
qml_grep "CC-3 brightness slider refreshes the OSD (D-176)" \
    'ShellState\.showOsd\("brightness"\)' "${CC}"
qml_absent "CC-4 no battery card in the control center (D-178, D-183)" \
    'UPower\.|batteryStateText|batteryTimeText|charge_control_end_threshold|Charge limit' "${CC}"
qml_grep "CC-4 battery details are the bar indicator tooltip (BAR-11, D-178)" \
    'BatteryTooltip \{' "${QS_REPO}/shell/shell.qml"
qml_grep "CC-4 tooltip reads UPower and shows time to empty/full (D-178)" \
    'UPower\.displayDevice|timeToEmpty|timeToFull' "${QS_REPO}/shell/BatteryTooltip.qml"
qml_grep "CC-6 power button opens the session screen (SESS-1, D-182)" \
    'toggleOverlay\("session"\)' "${CC}"
qml_absent "CC-6 no duplicated session card in the control center (D-182)" \
    'askAction|confirmQuestion|pendingAction|root\.sessionOpen' "${CC}"
qml_grep "MEDIA-4 media card in the control center (D-35)" 'MediaControls' "${CC}"
qml_grep "MEDIA-4 media card stays while paused, until dismissed (D-308)" \
    'visible: MediaSession\.shown' "${CC}"
qml_grep "MEDIA-4 media card has a dismiss button (D-308)" \
    'MediaSession\.dismiss\(\)' "${QS_REPO}/shell/MediaControls.qml"
qml_grep "MEDIA-4 a dismissed card returns when playback starts (D-308)" \
    'root\.setDismissed\(false\)' "${QS_REPO}/shell/MediaSession.qml"
qml_grep "MEDIA-4 the dismissal survives shell reloads (D-308)" \
    'quickshell-media-dismissed' "${QS_REPO}/shell/MediaSession.qml"
qml_grep "MEDIA-4 playback is followed from shell start (D-308)" \
    'MediaSession\.start\(\)' "${QS_REPO}/shell/shell.qml"

# --- Wi-Fi (WIFI-1…6) -------------------------------------------------------

echo
echo "Wi-Fi menu (WIFI-1…6):"
WIFI="${QS_REPO}/shell/WifiMenu.qml"
qml_grep "WIFI-1 radio switch + connected state" 'Networking\.wifiEnabled' "${WIFI}"
qml_grep "WIFI-2 scanner enabled on open and periodically" 'scannerEnabled' "${WIFI}"
qml_grep "WIFI-2 networks sorted connected first then signal" 'connected \? -1 : 1' "${WIFI}"
qml_grep "WIFI-2 security and signal shown" 'signalStrength|securityLabel' "${WIFI}"
qml_grep "WIFI-3 password prompt with connectWithPsk" 'connectWithPsk' "${WIFI}"
qml_grep "WIFI-3 show password toggle" 'revealed' "${QS_REPO}/shell/PasswordField.qml"
qml_grep "WIFI-3 the prompt returns when a saved password stopped working (D-341)" \
    'The saved password does not work any more' "${WIFI}"
qml_grep "WIFI-7 login page of public networks (D-341)" 'NetworkConnectivity\.Portal' "${WIFI}"
qml_grep "WIFI-8, BT-5 panels open Settings > Connections (D-341)" \
    'openSettings\("connections"\)' "${QS_REPO}/shell/PanelBody.qml"
qml_grep "WIFI-3 inline error and retry on connectionFailed" 'onConnectionFailed|connectionFailed' "${WIFI}"
qml_grep "WIFI-4 disconnect current network" '\.disconnect\(\)' "${WIFI}"
qml_grep "WIFI-4 forget saved network" '\.forget\(\)' "${WIFI}"
qml_grep "WIFI-5 Ethernet status when connected" 'hasLink|Ethernet connected' "${WIFI}"
qml_grep "WIFI-6 no adapter / radio off states inline" 'No Wi-Fi adapter' "${WIFI}"
qml_grep "WIFI-6 auth/timeout failure reasons mapped" 'WifiAuthTimeout|NoSecrets' "${WIFI}"
qml_grep "WIFI-3 prompt requests keyboard focus" 'panelKeyboardFocus = true' "${WIFI}"
qml_grep "WIFI-2 rows, and a typed password, survive a rescan (D-340)" 'model: ScriptModel' "${WIFI}"
qml_grep "WIFI-3 prompt releases focus on close" 'panelKeyboardFocus = false' "${WIFI}"

# --- Bluetooth (BT-1…4) -----------------------------------------------------

echo
echo "Bluetooth menu (BT-1…4):"
BT="${QS_REPO}/shell/BluetoothMenu.qml"
qml_grep "BT-1 adapter power switch" 'adapter\.enabled = value|root\.adapter\.enabled' "${BT}"
qml_grep "BT-2 paired devices listed with state" 'pairedDevices|stateLabel' "${BT}"
qml_grep "BT-2 click connects / disconnects" 'toggleConnect|\.connect\(\)|\.disconnect\(\)' "${BT}"
qml_grep "BT-3 scan mode (discovering)" 'discovering' "${BT}"
qml_grep "BT-3 discovery retried when the adapter arrives (D-145)" 'onAdapterChanged: startDiscovery' "${BT}"
qml_grep "BT-3 pairing of discovered devices with feedback" 'pairDevice|Pairing failed' "${BT}"
qml_grep "BT-2 paired devices can be forgotten (D-340)" '\.forget\(\)' "${BT}"
qml_grep "BT-2 failed connection shown inline (D-340)" 'Could not connect to' "${BT}"
qml_grep "BT-4 no adapter / off state inline" 'No Bluetooth adapter|Bluetooth is turned off' "${BT}"

echo
echo "Wi-Fi and Bluetooth panel design (D-340):"
for part in PanelBody PanelSection PanelRow PanelCard PanelButton PanelNotice PanelEmpty PanelSpinner; do
    if [[ -f "${QS_REPO}/shell/${part}.qml" ]]; then
        ok "${part}.qml exists"
    else
        bad "${part}.qml exists"
    fi
done
for menu in WifiMenu BluetoothMenu; do
    qml_grep "${menu} uses the shared panel frame" '^PanelBody \{' "${QS_REPO}/shell/${menu}.qml"
    qml_absent "${menu} has no old menu parts" 'MenuRow|ShellButton' "${QS_REPO}/shell/${menu}.qml"
done
for part in PanelBody PanelSection PanelRow PanelEmpty; do
    qml_grep "${part} text sits on a solid surface, readable at 100% transparency" \
        'color: Theme\.c\.colLayer3Base' "${QS_REPO}/shell/${part}.qml"
done

# --- Connections (CONN-1…6) -------------------------------------------------

echo
echo "Connections page in Settings (CONN-1…6, D-341):"
CONN="${QS_REPO}/shell/ConnectionsPage.qml"
SAVED_NET="${QS_REPO}/shell/SavedNetworkGroup.qml"
NET_HELPER="${QS_REPO}/shell/scripts/network-settings.py"
check "python3 with libnm (D-341)" \
    python3 -c 'import gi; gi.require_version("NM", "1.0"); from gi.repository import NM'
check "network-settings.py compiles" \
    python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read())' "${NET_HELPER}"
qml_grep "Connections is a page of the Settings window" 'ConnectionsPage \{' "${QS_REPO}/shell/settings.qml"
qml_grep "CONN-1 connection values can be copied" 'SettingsCopyRow \{' "${CONN}"
qml_grep "CONN-2 saved networks listed" 'SavedNetworkGroup \{' "${CONN}"
qml_grep "CONN-2 forgetting asks first" 'confirmRequested' "${CONN}"
qml_grep "CONN-3 address and DNS wait for Apply" 'changeRequested\("address"' "${SAVED_NET}"
file_grep "CONN-3 old settings restored when the network does not come back" \
    'Failure\("reverted"' "${NET_HELPER}"
file_grep "CONN-3 a change outlives the Settings window" 'os\.setsid' "${NET_HELPER}"
qml_grep "CONN-2 passwords go to the helper on stdin" 'stdinEnabled: true' "${CONN}"
qml_grep "CONN-4 hidden networks can be joined" 'HiddenNetworkGroup \{' "${CONN}"
qml_grep "CONN-5 Bluetooth name and visibility" 'adapter\.discoverable = ' "${CONN}"
qml_grep "CONN-6 automatic connection and wake-up per device" 'wakeAllowed = ' "${CONN}"

# --- Display (DISP-1…5) -----------------------------------------------------

echo
echo "Display page in Settings (DISP-1…5, D-327):"
DISP="${QS_REPO}/shell/DisplayPage.qml"
qml_grep "DISP-1 outputs listed with built-in / external names" 'Translation\.tr\("Built-in Display"\)' "${DISP}"
qml_grep "DISP-1 no heading when the built-in display is the only one (D-327)" \
    'isInternalOut && root\.outputNames\.length === 1' "${DISP}"
qml_grep "DISP-1 enabled state marked" 'effEnabled' "${DISP}"
qml_grep "DISP-2 enable/disable toggle with last-output guard" 'At least one output must stay enabled' "${DISP}"
qml_grep "DISP-2 the switch of the only display in use is disabled (D-327)" \
    'available: !output\.enabledState \|\| output\.hasOthers' "${DISP}"
qml_grep "DISP-2 resolution/refresh from availableModes" 'availableModes' "${DISP}"
qml_grep "DISP-2 scale selection" 'scaleOptions|effScale' "${DISP}"
qml_grep "DISP-3 displays are arranged by dragging (D-329)" 'DisplayArrangement \{' "${DISP}"
qml_grep "DISP-3 a drag does not scroll the page (D-329)" 'preventStealing: true' "${QS_REPO}/shell/DisplayArrangement.qml"
qml_grep "DISP-3 dropped displays snap to a neighbour (D-329)" 'DisplayLayout\.moved' "${QS_REPO}/shell/DisplayArrangement.qml"
qml_grep "DISP-3 gaps are closed after a resolution or scale change (D-329)" 'DisplayLayout\.settle' "${DISP}"
qml_grep "DISP-3 mirror mode" 'mirror' "${DISP}"
qml_grep "DISP-4 brightness slider internal only" 'isInternalOut' "${DISP}"
qml_grep "DISP-4 brightness read with brightnessctl g/m like dots (D-176)" \
    'brightnessctl g' "${DISP}"
qml_grep "DISP-4 brightness slider refreshes the OSD (D-176)" \
    'ipc call shell osd brightness' "${DISP}"
qml_grep "DISP-5 changes saved to monitors.json and applied" 'monitors\.json|session-apply\.sh' "${DISP}"
qml_grep "DISP-5 polls monitors while open (hotplug)" 'hyprctl.*monitors.*all' "${DISP}"
qml_grep "BAR-9 display settings are a page of the Settings window (D-327)" \
    'DisplayPage \{' "${QS_REPO}/shell/settings.qml"
qml_absent "the display popup is gone (D-327)" 'DisplayMenu|displayComponent' "${QS_REPO}/shell/PanelHost.qml"
qml_absent "CC-2 no Displays toggle in the control center (D-328)" \
    '"display"' "${QS_REPO}/shell/ControlCenter.qml" "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "BAR-9 IPC toggle display opens the Display page (D-327)" \
    'ShellState\.openSettings\("display"\)' "${QS_REPO}/shell/shell.qml"
qml_grep "settings.qml opens the page named in SETTINGS_PAGE (D-327)" \
    'Quickshell\.env\("SETTINGS_PAGE"\)' "${QS_REPO}/shell/settings.qml"

# --- Audio (AUDIO-1…5) ------------------------------------------------------

echo
echo "Audio menu (AUDIO-1…5):"
AUDIO="${QS_REPO}/shell/AudioMenu.qml"
qml_grep "AUDIO-1 sinks listed, active marked, click selects default" 'preferredDefaultAudioSink' "${AUDIO}"
qml_grep "AUDIO-2 output volume + mute" 'sinkAudio\.volume|sinkAudio\.muted' "${AUDIO}"
qml_grep "AUDIO-3 sources listed, active marked, click selects default" 'preferredDefaultAudioSource' "${AUDIO}"
qml_grep "AUDIO-4 input volume + mute" 'sourceAudio\.volume|sourceAudio\.muted' "${AUDIO}"
qml_grep "AUDIO-2/4 dots M3 slider rows (configuration S, D-175)" \
    'sliderConfigS' "${AUDIO}"
qml_grep "AUDIO-5 hotplug updates live (PwObjectTracker binds all nodes)" 'PwObjectTracker' "${AUDIO}"

# --- Wallpaper and theme (THEME-1…5) ----------------------------------------

echo
echo "Wallpaper selector and theme (THEME-1…5):"
WS="${QS_REPO}/shell/WallpaperSelector.qml"
qml_grep "THEME-1 thumbnail grid with current marked" 'isCurrent|GridView' "${WS}"
qml_grep "THEME-1 selecting sets wallpaper through ShellSettings" 'setWallpaper' "${WS}"
qml_grep "THEME-4 configurable wallpaper directory" 'wallpaperDir' "${WS}"
qml_grep "THEME-4 ~ in the wallpaper directory expands to HOME (D-143)" \
    'indexOf\("~/") === 0' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "THEME-4 selector expands a ~ path defensively (D-143)" \
    '\$HOME/\$\{dir#\\\\~/\}' "${WS}"
qml_grep "THEME-2 palette regenerated via theme-apply" 'theme-apply\.sh' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "THEME-2 palette scheme setting with 9 options (D-184)" \
    'paletteSchemeOptions|fruit-salad' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "THEME-2 optional accent colour setting (D-184)" \
    'paletteAccent|normalizeAccent' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "THEME-2 terminal harmony/fg-boost/force-dark settings (D-184)" \
    'terminalHarmony|terminalFgBoost|terminalForceDark' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "SETTINGS-2 dots AdvancedConfig enable switches and threshold settings (D-213, D-248: Qt apps switch removed)" \
    'enableAppsAndShell|enableTerminal|terminalHarmonizeThreshold' \
    "${QS_REPO}/shell/ShellSettings.qml"
qml_absent "SETTINGS-2 Advanced page drops the Qt apps switch with the KDE stack (D-248)" \
    'enableQtApps|setEnableQtApps' "${QS_REPO}/shell/ShellSettings.qml" "${QS_REPO}/shell/settings.qml"
qml_grep "SETTINGS-2 Advanced page Color generation switches wired (D-213)" \
    'setEnableAppsAndShell|setEnableTerminal' "${QS_REPO}/shell/settings.qml"
qml_grep "SETTINGS-2 Advanced page has the color generation and terminal color groups (D-213, D-316)" \
    'title: Translation\.tr\("Terminal colors"\)' "${QS_REPO}/shell/settings.qml"
qml_grep "SETTINGS-2 Advanced page terminal harmony/threshold/force-dark controls (D-213)" \
    'setTerminalHarmony|setTerminalHarmonizeThreshold|setTerminalForceDark' \
    "${QS_REPO}/shell/settings.qml"
qml_absent "SETTINGS-2 Advanced page has no extra Configuration section (D-213)" \
    '"Configuration"|"State file"' "${QS_REPO}/shell/settings.qml"
file_grep "theme-apply.sh honours the Advanced enable switches (D-213)" \
    'enableAppsAndShell|enableTerminal' "${HYPR_REPO}/scripts/theme-apply.sh"
file_absent "theme-apply.sh drops the Qt apps switch (D-248, FILES-64)" \
    'enableQtApps' "${HYPR_REPO}/scripts/theme-apply.sh"
file_grep "theme-apply.sh passes terminalHarmonizeThreshold to palette-tool (D-213)" \
    'terminalHarmonizeThreshold' "${HYPR_REPO}/scripts/theme-apply.sh"
qml_grep "SETTINGS-2 palette scheme control on the Quick page (D-184, D-316)" \
    'SettingsSchemeRow \{' "${QS_REPO}/shell/settings.qml"
qml_grep "SETTINGS-2 palette scheme row sets the scheme (D-184, D-316)" \
    'setPaletteScheme' "${QS_REPO}/shell/SettingsSchemeRow.qml"
file_grep "theme-apply.sh --previews writes the scheme swatches without applying them (D-316)" \
    'type "scheme-\$\{scheme\}" --dry-run' "${HYPR_REPO}/scripts/theme-apply.sh"
qml_grep "SETTINGS-2 palette accent persists config-only (D-184, D-201)" \
    'paletteAccent|setPaletteAccent|normalizeAccent' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "SETTINGS-2 settings watcher applies reloaded text via onLoaded (D-194)" \
    'onFileChanged: reload\(\)' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "SETTINGS-2 shell config watcher applies reloaded text via onLoaded (D-194)" \
    'onFileChanged: reload\(\)' "${QS_REPO}/shell/ShellState.qml"
qml_grep "THEME-2 dark/light toggle re-renders active templates without matugen (D-225)" \
    'theme-apply\.sh", "--appearance' "${QS_REPO}/shell/ShellState.qml"
qml_grep "THEME-3 dark/light toggle in control center and keybind" 'toggleTheme' "${HYPR_REPO}/modules/keybinds.lua"
qml_grep "THEME-5 shell Background renders one shared wallpaper per monitor (D-201)" \
    'ShellSettings\.wallpaper|model: Quickshell\.screens' "${QS_REPO}/shell/Background.qml"
qml_grep "THEME-1 shell Background layer is a bottom layer named quickshell:background (D-201)" \
    'WlrLayer\.Bottom|quickshell:background' "${QS_REPO}/shell/Background.qml"
file_grep "matugen config writes palette-dark.json (THEME-2)" \
    'palette-dark\.json' "${STOW_DIR}/matugen/.config/matugen/config.toml"
file_grep "matugen config writes palette-light.json (THEME-2)" \
    'palette-light\.json' "${STOW_DIR}/matugen/.config/matugen/config.toml"
file_grep "matugen templates map the material 3 roles (D-131)" \
    'colors\.primary\.dark\.hex' "${STOW_DIR}/matugen/.config/matugen/templates/palette-dark.json"
file_grep "matugen templates write the full role set including containers (D-184)" \
    'surface_container_low' "${STOW_DIR}/matugen/.config/matugen/templates/palette-dark.json"
file_grep "matugen config renders GTK3/4 CSS (D-184)" \
    'gtk-3\.0\.css' "${STOW_DIR}/matugen/.config/matugen/config.toml"
file_grep "matugen config renders Hyprland colours (D-184)" \
    'hyprland-colors\.lua' "${STOW_DIR}/matugen/.config/matugen/config.toml"
file_grep "matugen config renders the fuzzel theme (D-184)" \
    'fuzzel_theme\.ini' "${STOW_DIR}/matugen/.config/matugen/config.toml"
file_absent "matugen config drops the kdeglobals template (D-248, FILES-64)" \
    'templates\.kde|templates/kde/kdeglobals' "${STOW_DIR}/matugen/.config/matugen/config.toml"
file_grep "matugen config renders the wallpaper path (D-184)" \
    'wallpaper-path\.txt' "${STOW_DIR}/matugen/.config/matugen/config.toml"
file_grep "GTK4 template defines light and dark media blocks (D-184)" \
    'prefers-color-scheme: dark' "${STOW_DIR}/matugen/.config/matugen/templates/gtk-4.0/gtk.css"
file_grep "Hyprland colours template uses the dots active border role (D-36, D-305)" \
    'active_border.*colors\.outline_variant\.default\.hex_stripped \}\}77' "${STOW_DIR}/matugen/.config/matugen/templates/hyprland/colors.lua"
bundled="$(find "${COMMON_DIR}/assets/wallpapers" -maxdepth 1 -type f -iname '*.png' 2>/dev/null | wc -l)"
if (( bundled >= 3 )); then
    ok "bundled wallpaper set in the repo (${bundled} images — D-39)"
else
    bad "bundled wallpaper set in the repo (found ${bundled}, expected >= 3)"
fi

# --- OCR and recording (OCR-1…3, REC-1…3) -----------------------------------

echo
echo "OCR, translation and recording:"
qml_grep "OCR-2 translation overlay shows the result" 'ShellState\.translationText' "${QS_REPO}/shell/TranslationOverlay.qml"
qml_grep "OCR-2 copy button in the translation overlay" 'wl-copy' "${QS_REPO}/shell/TranslationOverlay.qml"
qml_grep "REC-2 recording chooser (region / full screen, optional audio)" 'Record region|Full screen' "${QS_REPO}/shell/RecordingChooser.qml"
qml_grep "REC-2 recording indicator follows ShellState.recording" 'ShellState\.recording' "${QS_REPO}/shell/RecordingIndicator.qml"
qml_grep "REC-2 stop button in the indicator" 'toggleRecording' "${QS_REPO}/shell/RecordingIndicator.qml"
qml_grep "ShellState reads recording.json (REC-2)" 'recording\.json' "${QS_REPO}/shell/ShellState.qml"
qml_grep "ShellState exposes recording state via IPC (state)" 'recording=' "${QS_REPO}/shell/shell.qml"
file_grep "record.sh keeps wf-recorder output in a log (D-143)" \
    'wf-recorder\.log' "${HYPR_REPO}/scripts/record.sh"
file_grep "record.sh reports a start failure on stderr for the chooser (D-143)" \
    '^fail\(\)' "${HYPR_REPO}/scripts/record.sh"

# --- Settings (SETTINGS-1…5) ------------------------------------------------

echo
echo "Settings UI (SETTINGS-1…5):"
SET="${QS_REPO}/shell/settings.qml"
qml_grep "SETTINGS-1 title row: menu button, title, search and close (D-316)" 'id: searchPill' "${SET}"
check "SETTINGS-1 search: Ctrl+F, Esc clears it first, results are counted (D-316)" \
    bash -c 'grep -q "StandardKey.Find" "$1" && grep -q "root.clearSearch()" "$1" && grep -q "matchTotal" "$1"' _ "${SET}"
check "SETTINGS-1 rows filter themselves by title, description and choices (D-316)" \
    bash -c 'grep -q "readonly property bool matches" "$1/SettingsRow.qml" && grep -q "keywords:" "$1/SettingsChoiceRow.qml"' _ "${QS_REPO}/shell"
check "SETTINGS-1 keyboard focus lives on the settings card for cycling/Esc (D-191)" \
    bash -c 'grep -q "id: settingsCard" "$1" && grep -q "settingsCard.forceActiveFocus" "$1" && grep -q "Qt.Key_Escape" "$1"' _ "${SET}"
check "SETTINGS-1 12 pages in order: Quick, General, Display, Connections, Power, Bar, Background, Lock Screen, Interface, Services, Advanced, About (D-188, D-327, D-336, D-341, D-342)" \
    bash -c 'keys=$(grep -oE "key: \"[a-z]+\"" "$1" | head -12 | tr "\n" " "); [[ "$keys" == "key: \"quick\" key: \"general\" key: \"display\" key: \"connections\" key: \"power\" key: \"bar\" key: \"background\" key: \"lock\" key: \"interface\" key: \"services\" key: \"advanced\" key: \"about\" " ]]' _ "${SET}"
qml_grep "SETTINGS-1 page cycling Ctrl+PageUp/PageDown/Ctrl+Tab (D-188)" 'cycleCategory|Key_PageDown' "${SET}"
qml_grep "SETTINGS-2 pages are built from titled groups (D-188, D-316)" 'SettingsGroup \{' "${SET}"
qml_grep "SETTINGS-2 Quick wallpaper preview (D-188)" 'PreserveAspectCrop' "${SET}"
qml_grep "SETTINGS-2 bar style hug/float/plain (D-20, D-170)" 'setBarStyle' "${SET}"
qml_grep "SETTINGS-2 bar border toggle for Float and Islands (D-325)" 'setBarBorder\(value\)' "${SET}"
qml_grep "SETTINGS-2 bar border setting is saved (D-325)" 'barBorder: barBorder' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "SETTINGS-2 Compact Islands toggle (D-331)" 'setBarCompactIslands\(value\)' "${SET}"
qml_grep "SETTINGS-2 Compact Islands row only with Islands (D-331)" 'relevant: Tokens\.barIsIslands' "${SET}"
qml_grep "SETTINGS-2 Compact Islands is saved, off by default (D-331)" 'property bool barCompactIslands: false' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "SETTINGS-2 bar style Islands, Groups row hidden with it (D-324)" 'relevant: !Tokens\.barIsIslands' "${SET}"
qml_grep "SETTINGS-2 bar position top/left/bottom/right selector (D-195)" 'setBarPosition|barPositionOptions' "${SET}"
qml_grep "SETTINGS-2 screen round corner selector No/Yes/When not fullscreen (D-195)" 'setFakeScreenRounding|screenRoundingOptions' "${SET}"
qml_grep "SETTINGS-2 Change wallpaper shows its shortcut (D-195, D-316)" 'Super \+ Shift \+ W' "${SET}"
file_grep "shared/KeyCap.qml (D-195)" 'property string key' "${QS_REPO}/shell/shared/KeyCap.qml"
file_grep "shared/qmldir declares KeyCap (D-195)" '^KeyCap 1\.0 KeyCap\.qml' "${QS_REPO}/shell/shared/qmldir"
qml_grep "SETTINGS-2 fakeScreenRounding persisted in settings.json (D-195)" 'fakeScreenRounding' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "SETTINGS-2 bar position persisted in shell.json (D-195)" 'setBarPosition' "${QS_REPO}/shell/ShellState.qml"
qml_grep "SETTINGS-2 dark/light theme" 'ShellState\.setDark' "${SET}"
qml_grep "SETTINGS-2 transparency/blur toggles" 'setTransparency|setBlur' "${SET}"
qml_grep "SETTINGS-2 transparency amount: automatic switch (D-320)" 'ShellSettings\.setTransparencyAuto' "${SET}"
qml_grep "SETTINGS-2 transparency amount slider (D-320)" 'ShellSettings\.setTransparencyAmount' "${SET}"
qml_grep "Theme uses the saved transparency amount (D-320)" 'transparencyAmount : autoT' "${QS_REPO}/shell/shared/Theme.qml"
file_grep "settings window is blurred like the panels (D-321)" \
    'my-arch-linux Settings.*no_blur = false' "${HYPR_REPO}/modules/rules.lua"
file_grep "files window is blurred like the panels (D-321)" \
    '\(Files\).*no_blur = false' "${HYPR_REPO}/modules/rules.lua"
qml_grep "settings and files windows are never created opaque (D-321)" \
    'Math\.min\(maxWindowAlpha' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "settings and files windows keep the automatic amount while blur is off (D-320, D-321)" \
    'windowTransparency: blur \? bgT' "${QS_REPO}/shell/shared/Theme.qml"
qml_grep "panel shadow is translucent like dots, so the blur stays visible (D-320)" \
    'withAlpha\(Theme\.c\.colShadow, 0\.3\)' "${QS_REPO}/shell/shared/StyledRectangularShadow.qml"
qml_grep "blurred surfaces stay above the layer rules' ignore_alpha 0.02 (D-320)" \
    'minBlurredAlpha = 0\.03$' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "Wi-Fi, Bluetooth, audio and tray popups follow the amount (D-320)" \
    '^        color: Theme\.c\.colLayer0$' "${QS_REPO}/shell/PanelHost.qml"
for surface in DateTimePanel SidebarRight SidebarLeft PanelHost; do
    qml_grep "${surface} blurs the panel without its shadow (D-320)" \
        'BackgroundEffect\.blurRegion: Region' "${QS_REPO}/shell/${surface}.qml"
done
qml_grep "SETTINGS-2 blur amount slider (D-322)" 'ShellSettings\.setBlurSize' "${SET}"
file_grep "session-apply.sh applies the blur amount (D-322)" \
    'size = \$\{blur_size\}' "${HYPR_REPO}/scripts/session-apply.sh"
qml_grep "SETTINGS-2 Behind panels choice: wallpaper or windows (D-319)" 'ShellSettings\.setBlurWindows' "${SET}"
file_grep "session-apply.sh applies Behind panels as blur xray (D-319)" \
    'blur = .*xray = \$\{xray\}' "${HYPR_REPO}/scripts/session-apply.sh"
file_grep "session-apply.sh applies Behind panels to the open layers (D-319)" \
    'name = "behind-panels".*xray = \$\{xray\}' "${HYPR_REPO}/scripts/session-apply.sh"
file_grep "rules.lua sets xray on every layer, the option alone is ignored (D-319)" \
    'name = "behind-panels".*xray = true' "${HYPR_REPO}/modules/rules.lua"
qml_grep "SETTINGS-2 Settings window mode: Tiling / Floating (D-323)" 'ShellSettings\.setSettingsWindowMode' "${SET}"
qml_grep "window mode switches the open Settings window (D-323)" 'function onSettingsWindowModeChanged' "${SET}"
file_grep "session-apply.sh sets the settings window rule from the window mode (D-323)" \
    'name = "settings-window".*float = \$\{settings_float\}' "${HYPR_REPO}/scripts/session-apply.sh"
file_grep "rules.lua floats the settings window by default (D-202, D-323)" \
    'name = "settings-window".*float = true' "${HYPR_REPO}/modules/rules.lua"
qml_grep "SETTINGS-2 fonts: Fonts family dropdowns bound to setFontFamily (D-205, D-208)" 'setFontFamily|updateFontDraft' "${SET}"
qml_grep "SETTINGS-2 font scale stays a config-only preference (D-206)" 'fontScale: 1\.0' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "SETTINGS-2 wallpaper & palette" '"ipc", "call", "shell", "open", "wallpaper"' "${SET}"
qml_grep "SETTINGS-2 notification DND behaviour" 'setDnd' "${SET}"
file_grep "SETTINGS-2 keybind cheatsheet access via Super+/ (CHEAT-1, D-206)" 'toggle cheatsheet' "${HYPR_REPO}/modules/keybinds.lua"
qml_grep "SETTINGS-2 touchpad/keyboard stay config-only preferences (D-206)" 'touchpadTapToClick|touchpadNaturalScroll|sensitivity|repeatRate|repeatDelay' "${QS_REPO}/shell/ShellSettings.qml"
qml_absent "D-206 touchpad/keyboard UI controls removed from Interface (D-206)" 'setTouchpadTapToClick|setSensitivity|setRepeatRate' "${SET}"
qml_grep "SETTINGS-2 timezone through timedatectl" 'timedatectl set-timezone' "${SET}"
qml_grep "SETTINGS-2 NTP status and switch" 'timedatectl set-ntp' "${SET}"
qml_grep "SETTINGS-2 time format pills and second precision (D-196)" 'setTimeFormat|timeFormatOptions|setSecondPrecision' "${SET}"
qml_absent "D-212 default-apps picker removed from Services (config-only mimeapps.list, D-76)" 'xdg-mime default|xdg-mime query|installApps|pickerFor|pickerChoose' "${SET}"
qml_grep "SETTINGS-2 About / system information" 'hostnamectl|Operating system' "${SET}"
qml_grep "SETTINGS-2 About shows Graphics from lspci (SETTINGS-2)" 'label: "Graphics"|lspci -mm' "${SET}"
file_grep "SETTINGS-2 pciutils dependency for the About Graphics row" '^pciutils$' "${DEPS}"
qml_grep "SETTINGS-2 About shows the bundled distro logo (D-188)" 'Icons\.logoName|BundledIcon' "${SET}"
qml_grep "SETTINGS-2 accessibility (reduce motion/high contrast/cursor) stays config-only (D-206)" 'reduceMotion|highContrast|cursorSize' "${QS_REPO}/shell/ShellSettings.qml"
qml_absent "D-206 accessibility UI controls removed from Interface (D-206)" 'setReduceMotion|setHighContrast|setCursorSize' "${SET}"
qml_grep "SETTINGS-2 battery warning thresholds in settings UI (D-188)" 'setBatteryLowThreshold|setBatteryCriticalThreshold' "${QS_REPO}/shell/PowerPage.qml"
qml_grep "SETTINGS-2 General Audio: earbang protection switch and limits (D-196)" 'setAudioProtection|audioProtectionMaxIncrease|audioProtectionMaxAllowed' "${SET}"
qml_grep "SETTINGS-2 General Audio labels (D-196)" 'Earbang protection|Max allowed increase|Volume limit' "${SET}"
qml_grep "SETTINGS-2 Power battery: automatic suspend, full warning and sounds (D-196)" 'setBatteryAutomaticSuspend|setBatterySuspendThreshold|setBatteryFullThreshold|setBatterySounds' "${QS_REPO}/shell/PowerPage.qml"
qml_grep "SETTINGS-2 Power battery labels incl. Sounds switch (D-196)" 'Automatic suspend|Full warning|notification_sound' "${QS_REPO}/shell/PowerPage.qml"
qml_grep "SETTINGS-2 General Language: interface language selector (D-196, D-200)" 'setUiLanguage|Interface Language|languageOptions' "${SET}"
qml_grep "D-215 General has the dots AI policy selector (No/Yes/Local only)" \
    'setAiChatPolicy|aiChatPolicy' "${SET}"
qml_absent "SETTINGS-2 General excludes Work safety and Pomodoro (D-196; Policies holds only the AI selector, D-215)" 'Work safety|Pomodoro' "${SET}"
qml_grep "SETTINGS-2 General Time shows Second precision and Format pills (D-196)" 'Second precision|timeFormatOptions' "${SET}"
qml_grep "SETTINGS-2 audio protection prevents abrupt jumps and caps output (D-196)" 'audioProtectionMaxIncrease|lastVolume|hardMaxValue' "${QS_REPO}/shell/AudioProtection.qml"
qml_grep "SETTINGS-2 audio protection is instantiated by the shell (D-196)" 'AudioProtection' "${QS_REPO}/shell/shell.qml"
qml_grep "SETTINGS-2 BatteryAlert full warning, auto-suspend and sounds (D-196)" 'fullThreshold|suspendProc|playSound' "${QS_REPO}/shell/BatteryAlert.qml"
qml_grep "SETTINGS-2 clocks use the configured format and seconds (D-196)" 'clockFormat|secondPrecision' "${QS_REPO}/shell/Clock.qml"
qml_grep "SETTINGS-2 Translation singleton loads bundled locales (D-196, D-200)" 'availableLanguages|function tr' "${QS_REPO}/shell/Translation.qml"
qml_grep "SETTINGS-2 shell settings persist the new General options (D-196)" 'audioProtection|batteryAutomaticSuspend|batterySounds|timeFormat|secondPrecision|uiLanguage' "${QS_REPO}/shell/ShellSettings.qml"
qml_absent "SETTINGS-2 Gemini translation generator removed (D-200)" 'Generate translation with Gemini|ui-translate|gemini-key|GEMINI_API_KEY|generatedTranslations' "${SET}" "${QS_REPO}/shell/Translation.qml" "${QS_REPO}/shell/translations/en_US.json"
check "SETTINGS-2 Gemini translation script removed (D-200)" test ! -e "${HYPR_REPO}/scripts/ui-translate.sh"
file_grep "SETTINGS-2 bundled en_US translation file (D-196)" 'Earbang protection' "${QS_REPO}/shell/translations/en_US.json"
# D-201 Background page parity (dots BackgroundConfig.qml).
qml_grep "SETTINGS-2 Background Parallax controls (D-201)" \
    'setBgParallaxVertical|setBgParallaxEnableWorkspace|setBgParallaxEnableSidebar|setBgParallaxWorkspaceZoom' "${SET}"
qml_grep "SETTINGS-2 Background Clock widget controls (D-201)" \
    'setBgClockEnable|setBgClockPlacementStrategy|setBgClockStyle' "${SET}"
qml_grep "SETTINGS-2 Background Digital clock settings (D-201)" \
    'setBgDigitalVertical|setBgDigitalAnimateChange|setBgDigitalShowDate|setBgDigitalAdaptiveAlignment|setBgDigitalFontFamily|setBgDigitalFontWeight|setBgDigitalFontSize|setBgDigitalFontWidth|setBgDigitalFontRoundness' "${SET}"
qml_grep "SETTINGS-2 Background Cookie clock settings (D-201)" \
    'setBgCookieUseSineCookie|setBgCookieSides|setBgCookieConstantlyRotate|setBgCookieHourMarks|setBgCookieTimeIndicators|setBgCookieDialNumberStyle|setBgCookieHourHandStyle|setBgCookieMinuteHandStyle|setBgCookieSecondHandStyle|setBgCookieDateStyle' "${SET}"
qml_grep "SETTINGS-2 Background Quote controls (D-201)" \
    'setBgClockQuoteEnable|setBgClockQuoteText' "${SET}"
qml_grep "SETTINGS-2 Background Weather widget controls (D-201)" \
    'setBgWeatherEnable|setBgWeatherPlacementStrategy' "${SET}"
qml_grep "SETTINGS-2 Services Weather section controls (D-201, dots ServicesConfig)" \
    'setWeatherEnableGPS|setWeatherUseUSCS|setWeatherCity|setWeatherFetchInterval' "${SET}"
qml_grep "SETTINGS-2 Services Weather labels (D-201, D-316)" \
    'GPS based location' "${SET}"
# D-212 Services page parity (dots ServicesConfig.qml): Networking, Resources,
# Save paths, Search, Weather; Music Recognition skipped. AI was added later by
# D-215 (system prompt).
check "D-212 Services groups: AI, Search, Weather, Save paths, System (D-316)" \
    bash -c 'for t in AI Search Weather "Save paths" System; do grep -qF "title: Translation.tr(\"$t\")" "$1" || exit 1; done' _ "${SET}"
qml_grep "D-215 Services AI system prompt section (dots ServicesConfig)" \
    'title: Translation\.tr\("AI"\)|aiSystemPromptDraft|setAiSystemPrompt' "${SET}"
qml_grep "D-215 General Policies section with the AI selector (dots GeneralConfig)" \
    'title: Translation\.tr\("Policies"\)|setAiChatPolicy|aiChatPolicy' "${SET}"
qml_absent "D-212 Services skips Music Recognition (no backing service; D-215 adds AI)" \
    'title: Translation\.tr\("Music Recognition"\)|title: "Music Recognition"|musicRecognition\.' "${SET}"
qml_grep "D-212 Services Networking user agent field (dots ServicesConfig)" \
    'setNetworkingUserAgent|updateNetworkingUserAgent|User agent \(for services that require it\)' "${SET}"
qml_grep "D-212 Services Resources polling interval spin box (dots range)" \
    'setResourcesUpdateInterval|Polling interval \(ms\)' "${SET}"
qml_grep "D-212 Services Save paths fields (dots labels)" \
    'Video Recording Path|Screenshot Path \(leave empty to just copy\)|setScreenRecordSavePath|updateScreenSnipSavePath' "${SET}"
qml_grep "D-212 Services Search sloppy switch, prefixes and base URL" \
    'setSearchSloppy|Use Levenshtein distance-based algorithm instead of fuzzy|updateSearchPrefix|updateSearchEngineBaseUrl' "${SET}"
check "D-212 Services has all six search prefixes (D-316)" \
    bash -c 'for p in action clipboard emojis math shellCommand webSearch; do grep -qF "setSearchPrefix(\"$p\"" "$1" || exit 1; done' _ "${SET}"
qml_grep "D-212 shell settings persist the Services options" \
    'networkingUserAgent|resourcesUpdateInterval|screenRecordSavePath|searchSloppy|searchPrefixAction|searchPrefixClipboard|searchEngineBaseUrl' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "D-212 Stats polling interval follows the Resources setting" \
    'resourcesUpdateInterval' "${QS_REPO}/shell/Stats.qml"
qml_grep "D-212 Weather sends the Networking user agent" \
    'networkingUserAgent' "${QS_REPO}/shell/Weather.qml"
qml_grep "D-212 ImageDownloader sends the Networking user agent" \
    'networkingUserAgent' "${QS_REPO}/shell/ImageDownloaderProcess.qml"
file_grep "D-212 record.sh reads the Video Recording Path setting" \
    'screenRecordSavePath' "${HYPR_REPO}/scripts/record.sh"
file_grep "D-212 libqalculate dependency for launcher math" \
    '^libqalculate$' "${COMMON_DIR}/dependencies/shell.txt"
qml_absent "D-212 OCR & translation section removed from Services (config-only, D-212)" \
    'OCR & translation|Tesseract language|applyOcrLang|setOcrTargetLang' "${SET}"
qml_grep "D-212 OCR target language stays persisted config-only" \
    'ocrTargetLang' "${QS_REPO}/shell/ShellSettings.qml"
qml_absent "SETTINGS-2 Background has no Weather service subsection (D-201, dots ServicesConfig)" \
    'Weather service' "${SET}"
qml_absent "SETTINGS-2 Background omits Gemini cookie AI styling (D-201, D-200)" \
    'Auto styling with Gemini|aiStyling' "${SET}"
qml_absent "SETTINGS-2 Background has no Wallpaper folder / Accent colour / Regenerate palette controls (D-201, dots BackgroundConfig)" \
    'Wallpaper folder|Accent colour|Regenerate palette' "${SET}"
qml_grep "SETTINGS-2 shell renders the wallpaper Background layer (THEME-1/5, D-201)" \
    'quickshell:background|bgParallaxWorkspaceZoom|widgetCanvas' "${QS_REPO}/shell/Background.qml"
qml_grep "SETTINGS-2 Background layer is instantiated by the shell (D-201)" \
    'Background \{\}' "${QS_REPO}/shell/shell.qml"
qml_grep "SETTINGS-2 parallax follows workspace/sidebar/zoom settings (D-201)" \
    'bgParallaxEnableWorkspace|bgParallaxEnableSidebar|bgParallaxWorkspaceZoom' "${QS_REPO}/shell/Background.qml"
qml_grep "SETTINGS-2 background clock widget cookie/digital/quote (D-201)" \
    'CookieClock|ClockDigital|bgClockQuoteEnable' "${QS_REPO}/shell/ClockContent.qml" "${QS_REPO}/shell/BackgroundClock.qml"
qml_grep "SETTINGS-2 cookie clock components (D-201)" \
    'ShapeCookie|ShapeSineCookie|CookieClockTimeColumn|CookieClockMarks|CookieClockHourHand|CookieClockMinuteHand|CookieClockSecondHand|CookieClockDate' "${QS_REPO}/shell/CookieClock.qml"
qml_grep "SETTINGS-2 digital clock variable axes and quote (D-201)" \
    'variableAxes|wdth|ROND|animateChange' "${QS_REPO}/shell/ClockDigital.qml"
qml_grep "SETTINGS-2 cookie clock uses sides/dial/hands/date settings (D-201)" \
    'bgCookieSides|bgCookieDialNumberStyle|bgCookieHourHandStyle|bgCookieMinuteHandStyle|bgCookieSecondHandStyle|bgCookieDateStyle' "${QS_REPO}/shell/CookieClock.qml"
qml_grep "SETTINGS-2 Weather service fetches wttr.in with GPS/city/units (D-201)" \
    'wttr\.in|weatherEnableGPS|weatherCity|weatherUseUSCS|weatherFetchInterval' "${QS_REPO}/shell/Weather.qml"
qml_grep "SETTINGS-2 Weather widget uses the service and icons (D-201)" \
    'Weather\.data|getWeatherIcon|bgWeatherEnable' "${QS_REPO}/shell/BackgroundWeather.qml"
qml_grep "SETTINGS-2 widget placement strategies free/leastBusy/mostBusy (D-201)" \
    'leastBusy|mostBusy|least-busy-region\.py|drag\.target' "${QS_REPO}/shell/BackgroundWidget.qml"
qml_grep "SETTINGS-2 least-busy placement helper is Pillow based (D-201)" \
    'from PIL import Image|--busiest' "${QS_REPO}/shell/scripts/least-busy-region.py"
qml_grep "SETTINGS-2 settings persist the Background options (D-201)" \
    'bgParallaxVertical|bgClockStyle|bgWeatherEnable|weatherCity' "${QS_REPO}/shell/ShellSettings.qml"
qml_absent "SETTINGS-2 hyprpaper removed from autostart (D-201)" \
    'hyprpaper' "${HYPR_REPO}/modules/autostart.lua"
check "SETTINGS-2 hyprpaper config removed (D-201)" test ! -e "${HYPR_REPO}/hyprpaper.conf"
# D-197 Bar page parity (dots BarConfig.qml).
qml_grep "SETTINGS-2 Bar Notifications: unread count switch (D-197)" 'setBarUnreadCount|barUnreadCount' "${SET}"
qml_grep "SETTINGS-2 Bar Notifications label (D-197, D-316)" 'Show unread count' "${SET}"
qml_grep "SETTINGS-2 Bar Positioning: position, auto-hide, corner style, group style (D-197)" 'setBarAutoHide|autoHideOptions|groupStyleOptions|setBarBorderless' "${SET}"
qml_grep "SETTINGS-2 Bar Positioning labels (D-197)" 'Automatically hide|Corner style|Group style|Line-separated' "${SET}"
qml_grep "SETTINGS-2 Bar Tray: pinned default and tint icons (D-197)" 'setTrayInvertPinnedItems|setTrayMonochromeIcons' "${SET}"
qml_grep "SETTINGS-2 Bar Tray labels (D-197)" 'Make icons pinned by default|Tint icons' "${SET}"
qml_grep "SETTINGS-2 Bar Utility buttons: visibility switches (D-197)" 'setBarUtilShowScreenSnip|setBarUtilShowColorPicker|setBarUtilShowMicToggle|setBarUtilShowDarkModeToggle|setBarUtilShowPerformanceProfileToggle|setBarUtilShowScreenRecord' "${SET}"
qml_grep "SETTINGS-2 Bar Utility buttons labels (D-197)" 'Screen snip|Color picker|Mic toggle|Dark/Light toggle|Performance profile toggle' "${SET}"
qml_absent "SETTINGS-2 Bar excludes Keyboard toggle with the skipped OSK (D-50, D-197)" 'Keyboard toggle' "${SET}"
qml_grep "SETTINGS-2 Bar Workspaces: numbers, icons, tint, count, delay, number style (D-197)" 'setWorkspaceAlwaysShowNumbers|setWorkspaceShowAppIcons|setWorkspaceMonochromeIcons|setWorkspaceShown|setWorkspaceShowNumberDelay|setWorkspaceNumberStyle' "${SET}"
qml_grep "SETTINGS-2 Bar Workspaces labels (D-197)" 'Always show numbers|Show app icons|Tint app icons|Workspaces shown|Number show delay when pressing Super' "${SET}"
qml_absent "SETTINGS-2 Bar has no Number style selector (D-197)" 'Number style|workspaceNumberStyle|Han chars|Roman' "${SET}"
qml_absent "SETTINGS-2 Bar has no click-to-show tooltips switch (D-333)" 'TooltipsClickToShow|Click to show tooltips' "${SET}" "${QS_REPO}/shell/ShellSettings.qml"
qml_absent "SETTINGS-2 Bar page has no weather toggle (D-197; Weather service/background widget D-201)" 'barWeather|setBarWeatherEnable' "${SET}"
qml_grep "SETTINGS-2 shell settings persist the Bar options (D-197)" 'barAutoHide|barBorderless|barUnreadCount|trayMonochromeIcons|trayInvertPinnedItems|trayPinnedItems|barUtilShowScreenSnip|workspaceShown|workspaceShowAppIcons|workspaceMonochromeIcons|workspaceAlwaysShowNumbers|workspaceShowNumberDelay' "${QS_REPO}/shell/ShellSettings.qml"
qml_absent "SETTINGS-2 workspace number style removed — numbers always normal (D-197)" 'workspaceNumberStyle|barWorkspaceNumberMap|barWorkspaceNumbersHan|barWorkspaceNumbersRoman' "${QS_REPO}/shell" "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "SETTINGS-2 bar auto-hide uses an edge strip and drops its exclusive zone (D-197)" 'barAutoHide|hideStrip|autoHide \? 0' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "SETTINGS-2 bar borderless group style (D-197)" 'barBorderless' "${QS_REPO}/shell/BarGroup.qml"
qml_grep "SETTINGS-2 borderless bar separates the groups (D-197)" 'barBorderless' "${QS_REPO}/shell/Bar.qml"
qml_grep "SETTINGS-2 notification badge can show the unread count (D-197)" 'barUnreadCount|unreadCountText' "${QS_REPO}/shell/NotificationIndicator.qml"
qml_grep "SETTINGS-2 tray pins items and has an overflow button (D-197)" 'pinnedItems|unpinnedItems|\"tray\"' "${QS_REPO}/shell/Tray.qml"
file_grep "SETTINGS-2 tray icon tint follows the setting (D-197)" 'trayMonochromeIcons' "${QS_REPO}/shell/TrayItem.qml"
file_grep "SETTINGS-2 tray overflow popup exists (D-197)" 'TrayOverflow' "${QS_REPO}/shell/PanelHost.qml"
qml_grep "SETTINGS-2 utility buttons hide per setting and add picker/mic (D-197)" 'barUtilShowScreenSnip|barUtilShowColorPicker|barUtilShowMicToggle|hyprpicker|set-mute' "${QS_REPO}/shell/UtilButtons.qml"
qml_grep "SETTINGS-2 workspace indicator options and Super-hold numbers (D-197)" 'workspaceShown|workspaceShowAppIcons|workspaceMonochromeIcons|workspaceAlwaysShowNumbers|workspaceShowNumberDelay|numberLabel|superPressAndHeld' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "SETTINGS-2 Super-hold workspace-number global shortcut (D-197)" 'workspaceNumber|superDown' "${QS_REPO}/shell/shell.qml"
file_grep "SETTINGS-2 Super key binds for workspace numbers (D-197)" 'quickshell:workspaceNumber' "${HYPR_REPO}/modules/keybinds.lua"
file_grep "SETTINGS-2 hyprpicker dependency for the colour-picker button (D-197)" '^hyprpicker$' "${COMMON_DIR}/dependencies/hyprland.txt"
qml_grep "SETTINGS-2 dock pins edited from the dock right-click menu, not the Settings UI (D-188, D-206)" 'togglePin|isPinned' "${QS_REPO}/shell/Dock.qml"
qml_absent "D-206 Interface page has no extra non-dots sections (Appearance & accessibility, Touchpad & keyboard, Shell)" 'title: "(Appearance & accessibility|Touchpad & keyboard|Shell)"' "${SET}"
qml_grep "SETTINGS-2 config file and copy path buttons below the navigation (D-188, D-316)" 'copySettingsPath|clipboardText' "${SET}"
# D-316 Material 3 Expressive settings window. The dots Config* widgets
# (D-189) stay in shared/: the Files window and the night light dialog use some.
for widget in SettingsPage SettingsGroup SettingsRow SettingsSwitchRow SettingsNumberRow \
    SettingsChoiceRow SettingsSliderRow SettingsTextRow SettingsSelectRow \
    SettingsInfoRow SettingsSchemeRow SettingsField SettingsButton SettingsNavItem \
    SettingsBarPreview SettingsClockPreview; do
    file_grep "${widget}.qml (D-316)" 'D-316' "${QS_REPO}/shell/${widget}.qml"
done
qml_grep "SETTINGS-2 dropdown filter box is optional (D-345)" 'visible: root.filterable' "${QS_REPO}/shell/shared/ConfigDropdown.qml"
qml_grep "SETTINGS-2 dropdown field has a hover tint (D-345)" 'fieldMouse.containsMouse \? Tokens.stateHoverOpacity' "${QS_REPO}/shell/shared/ConfigDropdown.qml"
qml_grep "SETTINGS-2 dropdown menu has the shared shadow (D-345)" 'StyledRectangularShadow \{' "${QS_REPO}/shell/shared/ConfigDropdown.qml"
check "SETTINGS-2 no dropdown on the Power page has a filter box (D-345)" \
    bash -c '[[ "$(grep -c "SettingsSelectRow {" "$1")" -eq "$(grep -c "filterable: false" "$1")" ]]' _ "${QS_REPO}/shell/PowerPage.qml"
qml_grep "SETTINGS-2 a press outside a text field ends typing (D-346)" 'field\.contains\(mapToItem\(field' "${SET}"
qml_grep "SETTINGS-2 navigation expands and collapses (D-316)" 'railExpanded' "${SET}"
for page_icon in quick:instant_mix general:browse bar:toast background:texture \
    interface:bottom_app_bar services:settings advanced:construction about:info; do
    qml_grep "SETTINGS-2 ${page_icon%%:*} page has the dots icon (D-326)" \
        "key: \"${page_icon%%:*}\", .*icon: \"${page_icon#*:}\"" "${SET}"
done
qml_grep "SETTINGS-2 bar and clock previews follow the settings (D-316)" 'preview: SettingsBarPreview' "${SET}"
qml_grep "SETTINGS-2 clock preview uses the real clock widgets (D-316)" 'CookieClock \{' "${QS_REPO}/shell/SettingsClockPreview.qml"
check "SETTINGS-6 the eleven Interface groups are collapsible (D-316, D-323, D-336, D-351)" \
    bash -c '[[ "$(grep -c "foldable: true" "$1")" -eq 11 ]]' _ "${SET}"
qml_grep "SETTINGS-2 Lock Screen page: design picker with live previews (D-336)" 'SettingsLockDesignRow \{' "${SET}"
qml_grep "SETTINGS-2 Lock Screen background per design (D-336)" 'setLockLook\("source"' "${SET}"
qml_grep "SETTINGS-2 Lock Screen picture is chosen in the thumbnail picker (D-338)" \
    'ImagePickerDialog \{' "${SET}"
qml_grep "SETTINGS-2 picture picker lists image files and folders (D-338)" \
    'nameFilters: \["\*\.png"' "${QS_REPO}/shell/ImagePickerDialog.qml"
qml_grep "SETTINGS-2 picture row shows a thumbnail, no path field (D-338)" \
    'signal chooseClicked' "${QS_REPO}/shell/SettingsImageRow.qml"
qml_grep "SETTINGS-2 Lock Screen content switches (D-336)" 'setLockShowBattery' "${SET}"
qml_absent "SETTINGS-2 on/off options are switch rows, no toggle tiles (D-339)" 'SettingsTile' "${QS_REPO}/shell"
qml_grep "SETTINGS-2 page transition fade/slide (D-189)" 'pageSwitchAnim|ScriptAction' "${SET}"
qml_grep "SETTINGS-2 page transition uses the emphasized half curves (D-220)" 'curveEmphasizedFirstHalf' "${SET}"
qml_grep "SETTINGS-2 page transition slide uses the emphasized last half (D-220)" 'curveEmphasizedLastHalf' "${SET}"
qml_grep "SETTINGS-2 dark/light preference buttons (D-189, D-316)" 'component LightDarkButton' "${SET}"
for widget in ConfigRow ConfigSwitch ConfigSpinBox ConfigSelectionArray ConfigSlider ConfigButton FilledTextField NoticeBox; do
    file_grep "shared/${widget}.qml (D-189)" 'import "Tokens.js" as Tokens' "${QS_REPO}/shell/shared/${widget}.qml"
    file_grep "shared/qmldir declares ${widget} (D-189)" "^${widget} 1.0 ${widget}.qml" "${QS_REPO}/shell/shared/qmldir"
done
for widget in ContentSection ContentSubsection; do
    file_grep "shared/${widget}.qml (D-189, D-219)" 'import "Tokens.js" as Tokens' "${QS_REPO}/shell/shared/${widget}.qml"
done
for widget in ConfigSection ConfigSubsection; do
    file_grep "shared/qmldir declares ${widget} (D-189, D-219)" "^${widget} 1.0 ${widget}.qml" "${QS_REPO}/shell/shared/qmldir"
done
file_grep "shared/ConfigSection.qml delegates to ContentSection (D-219)" 'ContentSection' "${QS_REPO}/shell/shared/ConfigSection.qml"
file_grep "shared/ConfigSubsection.qml delegates to ContentSubsection (D-219)" 'ContentSubsection' "${QS_REPO}/shell/shared/ConfigSubsection.qml"
qml_grep "Tokens: dots settings metrics (D-189)" 'settingsRailButtonSize = 56' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "Tokens: settings card radius and joined row corners (D-316)" 'settingsContentRadius = 28' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "Tokens: dots ConfigButton height 35 and spin box height 35 (D-189)" 'settingsButtonHeight = 35' "${QS_REPO}/shell/shared/Tokens.js"
# D-192 measurements of the dots Config* widgets in shared/.
qml_grep "Tokens: dots 48 px settings slider row (D-192)" 'settingsSliderHeight = 48' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "SETTINGS-2 ConfigSwitch row uses the 39 × 24 px dots switch footprint (D-192)" 'implicitHeight: Tokens.switchHeight' "${QS_REPO}/shell/shared/ConfigSwitch.qml"
qml_grep "SETTINGS-2 ConfigSpinBox width has no extra padding (D-192)" 'Math\.max\(Tokens\.settingsSpinBoxMinWidth, numberInput\.implicitWidth\)' "${QS_REPO}/shell/shared/ConfigSpinBox.qml"
# D-199 left alignment: section headings, subsection labels, selection arrays
# and every option row share the same flush-left edge; switch/spin-box/slider
# rows keep only the 8 px right inset.
check "SETTINGS-2 ConfigSection heading is flush left with option rows (D-199)" \
    bash -c '! grep -qF "Layout.leftMargin" "$1"' _ "${QS_REPO}/shell/shared/ConfigSection.qml"
check "SETTINGS-2 ConfigSubsection label is flush left with option rows (D-199)" \
    bash -c '! grep -qF "Layout.leftMargin" "$1"' _ "${QS_REPO}/shell/shared/ConfigSubsection.qml"
check "SETTINGS-2 ConfigSelectionArray is flush left with section headings (D-199)" \
    bash -c '! grep -qF "Layout.leftMargin" "$1"' _ "${QS_REPO}/shell/shared/ConfigSelectionArray.qml"
check "SETTINGS-2 ConfigSwitch content is flush left and keeps the 8 px right inset (D-199)" \
    bash -c '! grep -qF "anchors.leftMargin: Tokens.settingsRowPadding" "$1" && grep -qF "anchors.rightMargin: Tokens.settingsRowPadding" "$1"' _ "${QS_REPO}/shell/shared/ConfigSwitch.qml"
check "SETTINGS-2 ConfigSwitch implicitWidth includes the right inset (D-199)" \
    bash -c 'grep -qF "implicitWidth: row.implicitWidth + Tokens.settingsRowPadding" "$1"' _ "${QS_REPO}/shell/shared/ConfigSwitch.qml"
check "SETTINGS-2 ConfigSpinBox row is flush left with an 8 px right inset (D-199)" \
    bash -c '! grep -qF "Layout.leftMargin" "$1" && grep -qF "Layout.rightMargin: Tokens.settingsRowPadding" "$1"' _ "${QS_REPO}/shell/shared/ConfigSpinBox.qml"
check "SETTINGS-2 ConfigSlider row is flush left with an 8 px right inset (D-199)" \
    bash -c '! grep -qF "Layout.leftMargin" "$1" && grep -qF "Layout.rightMargin: Tokens.settingsRowPadding" "$1"' _ "${QS_REPO}/shell/shared/ConfigSlider.qml"
# D-193 interaction parity: dots RippleButton click ripples, hover / active
# states, animated border radii and StyledToolTip hover tooltips.
for widget in Ripple StyledToolTip; do
    file_grep "shared/${widget}.qml (D-193)" 'import "Tokens.js" as Tokens' "${QS_REPO}/shell/shared/${widget}.qml"
    file_grep "shared/qmldir declares ${widget} (D-193)" "^${widget} 1.0 ${widget}.qml" "${QS_REPO}/shell/shared/qmldir"
done
qml_grep "Ripple: dots RadialGradient + OpacityMask clipping (D-193)" 'RadialGradient|OpacityMask' "${QS_REPO}/shell/shared/Ripple.qml"
qml_grep "Ripple: fire/release API and ripple duration (D-193)" 'function fire|function release|durationRipple' "${QS_REPO}/shell/shared/Ripple.qml"
qml_grep "StyledToolTip: dots tooltip colours, padding and placement (D-193)" 'colTooltip|colOnTooltip|root\.placement|tooltipPadH' "${QS_REPO}/shell/shared/StyledToolTip.qml"
file_grep "StyledToolTip: width from the label, so short texts do not wrap (D-193)" 'Math\.ceil\(label\.implicitWidth\)' "${QS_REPO}/shell/shared/StyledToolTip.qml"
qml_absent "No text width taken from TextMetrics ink bounds (D-193)" 'boundingRect\.width' "${QS_REPO}/shell"
qml_grep "Tokens: ripple duration and tooltip metrics (D-193)" 'durationRipple = 1200|tooltipPadH = 10|tooltipMaxWidth' "${QS_REPO}/shell/shared/Tokens.js"
file_grep "shell.txt declares qt6-5compat for GraphicalEffects (D-193)" '^qt6-5compat$' "${COMMON_DIR}/dependencies/shell.txt"
for widget in ConfigButton ConfigSwitch ConfigSpinBox MenuRow ListRow ShellButton; do
    file_grep "shared/${widget}.qml uses the Ripple click effect (D-193)" 'Ripple \{' "${QS_REPO}/shell/shared/${widget}.qml"
done
file_grep "shared/ConfigSelectionArray.qml builds on SelectionGroupButton (D-193, D-219)" 'SelectionGroupButton \{' "${QS_REPO}/shell/shared/ConfigSelectionArray.qml"
file_grep "shared/ConfigSlider.qml holds a row tooltip (D-193)" 'StyledToolTip \{' "${QS_REPO}/shell/shared/ConfigSlider.qml"
file_grep "shared/ContentSubsection.qml holds the tooltip info icon (D-193, D-219)" 'StyledToolTip \{' "${QS_REPO}/shell/shared/ContentSubsection.qml"
file_grep "shared/ConfigSubsection.qml delegates to ContentSubsection (D-219)" 'ContentSubsection' "${QS_REPO}/shell/shared/ConfigSubsection.qml"
qml_grep "SETTINGS-2 ConfigButton/ConfigSwitch expose tooltip props (D-193)" 'property string tooltip' "${QS_REPO}/shell/shared/ConfigButton.qml"
qml_grep "SETTINGS-2 ConfigSwitch row tooltip prop (D-193)" 'property string tooltip' "${QS_REPO}/shell/shared/ConfigSwitch.qml"
qml_grep "SETTINGS-2 ConfigSelectionArray option tooltips (D-193)" 'chip\.modelData\.tooltip|chip\.tooltip' "${QS_REPO}/shell/shared/ConfigSelectionArray.qml"
qml_grep "SETTINGS-2 SelectionGroupButton/GroupButton animate border radii (D-193, D-219)" 'Behavior on leftRadius|Behavior on rightRadius' "${QS_REPO}/shell/shared/GroupButton.qml"
qml_grep "SETTINGS-2 ConfigSelectionArray chips force regular text height like dots (D-211)" 'TextMetrics \{|labelMetrics\.height' "${QS_REPO}/shell/shared/ConfigSelectionArray.qml"
qml_grep "SETTINGS-2 SelectionGroupButton ink-centres only symbol-only labels (D-211, D-219)" 'symbolOnlyLabel' "${QS_REPO}/shell/shared/SelectionGroupButton.qml"
qml_grep "SETTINGS-2 SelectionGroupButton centres word labels on the line box like dots (D-211, D-219)" '\(parent\.height - height\) / 2' "${QS_REPO}/shell/shared/SelectionGroupButton.qml"
qml_grep "SETTINGS-2 SelectionGroupButton keeps ink centring for fallback symbols (D-211, D-219)" 'glyphMetrics\.tightBoundingRect' "${QS_REPO}/shell/shared/SelectionGroupButton.qml"
qml_grep "SETTINGS-2 ContentSubsection holds the dots tooltip info icon (D-193, D-219)" 'WhatsThisCursor|root\.tooltip' "${QS_REPO}/shell/shared/ContentSubsection.qml"
qml_grep "SETTINGS-2 rows show their explanation as text (D-316)" 'description: Translation\.tr' "${SET}"
qml_grep "SETTINGS-3 preferences persisted in settings.json" 'settings\.json' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "SETTINGS-3 settings.json written atomically (D-306)" 'atomicWrites: true' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "SETTINGS-3 settings.json restored from its backup when unreadable (D-307)" \
    'restoring settings\.json\.bak' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "SETTINGS-3 device states restored from shell start (D-307)" \
    '^ +DeviceState\.start\(\)' "${QS_REPO}/shell/shell.qml"
qml_grep "SETTINGS-3 night light, dimming and Bluetooth saved in device.json (D-307)" \
    '/device\.json' "${QS_REPO}/shell/DeviceState.qml"
saved_keys="$(sed -n '/^    function payload()/,/^    }/p' "${QS_REPO}/shell/ShellSettings.qml" | sed -nE 's/^ {12}([A-Za-z0-9]+):.*/\1/p' | sort -u)"
loaded_keys="$(sed -n '/^    function load(text)/,/^    }/p' "${QS_REPO}/shell/ShellSettings.qml" | grep -oE '\bp\.[A-Za-z0-9]+' | cut -c3- | sort -u)"
if [[ -n "${saved_keys}" && "${saved_keys}" == "${loaded_keys}" ]]; then
    ok "SETTINGS-3 every saved setting is loaded back ($(wc -l <<<"${saved_keys}") keys, D-307)"
else
    bad "SETTINGS-3 every saved setting is loaded back (differs: $(comm -3 <(printf '%s\n' "${saved_keys}") <(printf '%s\n' "${loaded_keys}") | tr -d '\t' | tr '\n' ' '))"
fi
for state in settings device; do
    if [[ ! -f "${STATE_DIR}/${state}.json" ]] || jq -e . "${STATE_DIR}/${state}.json" >/dev/null 2>&1; then
        ok "SETTINGS-3 ${state}.json is valid JSON (D-307)"
    else
        bad "SETTINGS-3 ${state}.json is valid JSON (restart the shell to restore it)"
    fi
done
qml_grep "SETTINGS-3 Hyprland settings applied through session-apply.sh" 'session-apply\.sh' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "SETTINGS-4 live shell appearance from settings.json" 'applySettingsText' "${QS_REPO}/shell/shared/Theme.qml"
qml_grep "SETTINGS-5 reachable from the control center — launches the settings window (D-202)" \
    'ShellState\.openSettings\(""\)' "${CC}"
qml_grep "SETTINGS-5 openSettings starts the settings window (D-202, D-327)" \
    '"qs", "-p", Quickshell\.shellPath\("settings\.qml"\)' "${QS_REPO}/shell/ShellState.qml"
qml_grep "SETTINGS-5 clock honours the configured time format (D-196)" 'ShellSettings\.clockFormat' "${QS_REPO}/shell/Clock.qml"

# --- Hyprland keybinds and autostart ----------------------------------------

echo
echo "Hyprland keybinds and autostart:"
KB="${HYPR_REPO}/modules/keybinds.lua"
file_grep "keybind: Super+Comma opens the settings window (SETTINGS-5, D-202)" \
    'local settingsApp = "qs -p \$HOME/\.config/quickshell/shell/settings\.qml"' "${KB}"
file_grep "keybind: Super+Comma runs the settings app (SETTINGS-5, D-202)" \
    'comma.*exec_cmd\(settingsApp\)' "${KB}"
file_grep "Hyprland floats the settings window by title (SETTINGS-5, D-202)" \
    'title = "\^\(my-arch-linux Settings\)\$".*float = true' "${HYPR_REPO}/modules/rules.lua"
file_grep "keybind: Super+Shift+W wallpaper selector (THEME-1)" \
    'SHIFT \+ W.*toggle wallpaper' "${KB}"
file_grep "keybind: Ctrl+Super+Shift+D dark/light toggle (THEME-3)" \
    'CTRL \+ " \.\. mod \.\. " \+ SHIFT \+ D.*toggleTheme' "${KB}"
file_grep "keybind: OCR script path (OCR-1)" \
    'local ocr = "bash \$HOME/\.config/hypr/scripts/ocr\.sh"' "${KB}"
file_grep "keybind: Super+Shift+X routes OCR through the region selector (OCR-1, D-205)" \
    'region \.\. " ocr 2>/dev/null \|\| " \.\. ocr' "${KB}"
file_grep "keybind: Super+Shift+X bound (OCR-1)" \
    'SHIFT \+ X", hl\.dsp\.exec_cmd\(' "${KB}"
file_grep "keybind: Super+Shift+T translate region (OCR-2)" \
    'SHIFT \+ T", hl\.dsp\.exec_cmd\(ocr \.\. " translate"\)' "${KB}"
file_grep "keybind: Super+Shift+R routes recording through the region selector with fallback (REC-1/2, D-205)" \
    'region \.\. " record 2>/dev/null \|\| bash .*record\.sh toggle region no' "${KB}"
file_grep "keybind: Escape still closes overlays (SHELL-2)" \
    'quickshell:shell-close' "${KB}"
qml_absent "autostart: hyprpaper removed (THEME-1/5, D-201)" \
    'hyprpaper' "${HYPR_REPO}/modules/autostart.lua"
file_grep "autostart: session-apply.sh applies persisted state (DISP-5, SETTINGS-3)" \
    'session-apply\.sh' "${HYPR_REPO}/modules/autostart.lua"

# --- Live checks (inside the Hyprland session) ------------------------------

echo
echo "Live session:"
in_session=0
if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
    in_session=1
fi

if (( in_session == 0 )); then
    note "no running Hyprland session found — live Phase 7 checks skipped"
    note "log in, then run this script from foot (Super+Return)"
else
    if pgrep -u "$(id -u)" -f 'quickshell -c shell' >/dev/null 2>&1; then
        ok "quickshell shell process running (SHELL-1)"
    else
        bad "quickshell shell process running (run: bash ~/.config/hypr/scripts/shell-start.sh & / re-login)"
        if [[ -s "${HOME}/.config/quickshell-state/shell.log" ]]; then
            note "last quickshell output (${HOME}/.config/quickshell-state/shell.log):"
            tail -n 12 "${HOME}/.config/quickshell-state/shell.log" | sed 's/^/      /'
        fi
    fi
    if command -v qs >/dev/null 2>&1 && qs -c shell ipc show >/dev/null 2>&1; then
        ipc_show="$(qs -c shell ipc show 2>/dev/null || true)"
        for fn in toggle open close osd state toggleTheme; do
            if grep -q "function ${fn}(" <<<"${ipc_show}"; then
                ok "IPC function registered: ${fn}"
            else
                bad "IPC function registered: ${fn}"
            fi
        done
        state_out="$(qs -c shell ipc call shell state 2>/dev/null || true)"
        if [[ "${state_out}" == *"recording="* && "${state_out}" == *"panel="* ]]; then
            ok "shell state reachable via IPC (${state_out})"
        else
            bad "shell state reachable via IPC (got '${state_out:-no reply}')"
        fi
    else
        bad "shell IPC reachable (qs -c shell ipc show — is quickshell -c shell running?)"
    fi

    if pgrep -u "$(id -u)" -x hyprpaper >/dev/null 2>&1; then
        bad "hyprpaper is no longer running (D-201 — the shell Background layer renders the wallpaper)"
    else
        ok "hyprpaper stopped / removed — wallpaper rendered by the shell (THEME-1/5, D-201)"
    fi
    bg_layers="$(hyprctl layers -j 2>/dev/null |
        jq '[.. | objects | select(.namespace? == "quickshell:background")] | length' 2>/dev/null || echo 0)"
    if (( bg_layers >= 1 )); then
        ok "quickshell:background layer surface present (THEME-1/5, D-201)"
    else
        bad "quickshell:background layer surface present (THEME-1/5, D-201 — check the shell is running)"
    fi
    bg_wp="$(jq -r '.wallpaper // empty' "${STATE_DIR}/settings.json" 2>/dev/null || true)"
    if [[ -n "${bg_wp}" && -f "${bg_wp}" ]]; then
        ok "shell background renders the configured wallpaper (${bg_wp} — THEME-1)"
    else
        bad "shell background renders the configured wallpaper (got '${bg_wp:-empty}' — run: bash ~/.config/hypr/scripts/theme-apply.sh --wallpaper)"
    fi

    if command -v gsettings >/dev/null 2>&1 &&
        gsettings list-schemas 2>/dev/null | grep -qx 'org.gnome.desktop.interface'; then
        theme_mode="$(tr -d '[:space:]' <"${STATE_DIR}/theme" 2>/dev/null || echo dark)"
        scheme="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | tr -d "'" || true)"
        if [[ "${theme_mode}" == "light" && "${scheme}" == "default" ]] ||
            [[ "${theme_mode}" != "light" && "${scheme}" == "prefer-dark" ]]; then
            ok "gsettings color-scheme matches the theme state (${theme_mode} -> '${scheme}')"
        else
            bad "gsettings color-scheme matches the theme state (${theme_mode} -> '${scheme}' — run: bash ~/.config/hypr/scripts/theme-apply.sh --appearance)"
        fi
        gtk_theme="$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null | tr -d "'" || true)"
        if [[ "${theme_mode}" == "light" ]]; then
            case "${gtk_theme}" in
                adw-gtk3|HighContrastInverse)
                    ok "gsettings gtk-theme matches the light theme (${gtk_theme})"
                    ;;
                *)
                    bad "gsettings gtk-theme matches the light theme (adw-gtk3/HighContrastInverse, got '${gtk_theme:-empty}' — D-187)"
                    ;;
            esac
        else
            case "${gtk_theme}" in
                adw-gtk3-dark|HighContrast)
                    ok "gsettings gtk-theme matches the dark theme (${gtk_theme})"
                    ;;
                *)
                    bad "gsettings gtk-theme matches the dark theme (adw-gtk3-dark/HighContrast, got '${gtk_theme:-empty}' — D-187)"
                    ;;
            esac
        fi
    else
        note "gsettings not available — skipped the portal colour-scheme check"
    fi

    if command -v jq >/dev/null 2>&1; then
        mon_count="$(hyprctl -j monitors all 2>/dev/null | jq 'length' 2>/dev/null || echo 0)"
        if (( mon_count >= 1 )); then
            ok "hyprctl monitors all reports ${mon_count} output(s) for the Display page"
        else
            bad "hyprctl monitors all reports outputs (display menu data source)"
        fi
    fi

    if wpctl get-volume @DEFAULT_AUDIO_SINK@ >/dev/null 2>&1; then
        ok "wpctl reports the default audio sink (audio menu data source)"
    else
        bad "wpctl reports the default audio sink (PipeWire/WirePlumber running?)"
    fi
    if nmcli -t -f STATE general >/dev/null 2>&1; then
        ok "nmcli responds (Wi-Fi menu data source: $(nmcli -t -f STATE general 2>/dev/null))"
    else
        bad "nmcli responds (NetworkManager running?)"
    fi
    if bluetoothctl show >/dev/null 2>&1; then
        ok "bluetoothctl responds (Bluetooth menu data source)"
    else
        bad "bluetoothctl responds (bluetoothd running?)"
    fi
    if brightnessctl -m >/dev/null 2>&1; then
        ok "brightnessctl reports the internal backlight (CC-3, DISP-4)"
    else
        bad "brightnessctl reports the internal backlight (CC-3, DISP-4)"
    fi
fi

# --- Manual checks still required -------------------------------------------

echo
echo "Interactive checks still required (docs/how/07-control-center.md):"
echo "  [ ] Control center, Wi-Fi, display, audio, Bluetooth, wallpaper/theme,"
echo "      OCR, recording and settings behaviour:"
echo "        bash common/scripts/control-center-checks.sh"
echo "  [ ] Display arrangement persists after a reboot (DISP-5, D-43)"
echo "  [ ] Wrong Wi-Fi password shows an inline error (WIFI-3)"
echo "  [ ] Wallpaper selection regenerates the palette live (THEME-2)"
echo "  [ ] Settings: bar style, touchpad/keyboard, date/time, default apps,"
echo "      About and accessibility apply live and persist (SETTINGS-4)"

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 && "${in_session}" -eq 1 ]]; then
    echo "Done: ${pass} automated checks passed, 0 failed — complete the interactive checks above to close Phase 7."
    exit 0
elif [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} static checks passed, 0 failed — the live Phase 7 checks did not run."
    echo "Log in, then run this script inside Hyprland to complete Phase 7 verification."
    exit 1
fi
echo "Done: ${pass} automated checks passed, ${fail} failed — Phase 7 is not complete yet."
exit 1
