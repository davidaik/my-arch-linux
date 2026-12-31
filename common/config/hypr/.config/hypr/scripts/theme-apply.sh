#!/usr/bin/env bash
# theme-apply.sh — wallpaper, wallpaper-derived palette and app appearance
# (THEME-1…5, DESIGN-4, DESIGN-16, DESIGN-17; Phase 7, D-131, D-187).
#
# Usage (run through bash — scripts are non-executable, D-13):
#   bash theme-apply.sh <wallpaper>     set the wallpaper (shared by every
#                                       monitor, THEME-5), regenerate the
#                                       dark/light Material 3 palette files
#                                       with matugen (THEME-2), then apply the
#                                       appearance live
#   bash theme-apply.sh --appearance    re-apply appearance only (dark/light
#                                       toggle, settings and accessibility
#                                       changes, session start). Re-renders the
#                                       active-mode template outputs and the
#                                       terminal/app colour files from the
#                                       cached palette JSONs; never runs
#                                       matugen (D-225).
#   bash theme-apply.sh --wallpaper     re-apply the saved wallpaper only
#                                       (monitor layout changed / hotplug)
#   bash theme-apply.sh --palette       regenerate the palette from the saved
#                                       wallpaper (scheme + accent settings)
#                                       and re-apply appearance
#
# Palette generation (THEME-2, DESIGN-4, D-184):
#   settings.json keys: paletteScheme (auto, content, expressive, fidelity,
#   fruit-salad, monochrome, neutral, rainbow, tonal-spot), paletteAccent
#   (#RRGGBB overrides the wallpaper source colour), enableAppsAndShell,
#   enableQtApps, enableTerminal (the dots-hyprland AdvancedConfig switches,
#   D-213), terminalForceDark, terminalHarmony (0…1),
#   terminalHarmonizeThreshold (0…180 °, default 100), terminalFgBoost (0…1).
#   matugen writes palette-{dark,light}.json, GTK3/4 CSS, Hyprland colours,
#   fuzzel theme, kdeglobals and the wallpaper path through the stowed
#   matugen templates; palette-tool.py derives term0…term15 and writes the
#   foot colours + terminal escape sequences; theme-apply installs the
#   generated outputs outside the repo checkout.
#
# State:
#   ~/.config/quickshell-state/settings.json   wallpaper path, palette scheme /
#                                              accent, accessibility
#   ~/.config/quickshell-state/theme           "dark" | "light" (Theme.qml)
# (The wallpaper itself is rendered by the shell's Background layer since
# D-201 — the old wallpaper daemon was removed; the wallpaper path is
# persisted in settings.json and watched by the shell.)
#   ~/.config/quickshell-state/hyprlock-colors.conf  generated hyprlock palette
#                                              variables sourced by hyprlock.conf
#                                              (Phase 9, D-162)
#   ~/.config/quickshell-state/hyprland-colors.lua   generated Hyprland accent
#   ~/.config/quickshell-state/foot-colors.ini       [colors-dark]/[colors-light]
#   ~/.config/quickshell-state/kitty-theme.conf      kitty colour theme (D-187)
#   ~/.config/quickshell-state/MaterialYou.colorscheme  Konsole colour scheme (D-187)
#   ~/.config/quickshell-state/MaterialYou.colors    KDE colour scheme (D-187, Dolphin)
#   ~/.config/quickshell-state/terminal/sequences.txt  OSC colour sequences
#   ~/.config/quickshell-state/wallpaper-path.txt    current wallpaper path
#   ~/.config/quickshell-state/{gtk-3.0.css,gtk-4.0.css,fuzzel_theme.ini,kdeglobals}
#                                              matugen template outputs, copied
#                                              to ~/.config (not into stowed
#                                              config dirs — D-131, D-184)
#   ~/.cache/quickshell/palette-{dark,light}.json   roles + term0…15 + vibrancy
#
# Appearance applied live:
#   - Hyprland active border accent = current palette primary at 0x55 alpha
#     (D-36) through `hyprctl eval` (Lua config, D-95), using the generated
#     hyprland-colors.lua
#   - GTK / xdg-desktop-portal via gsettings (color-scheme, adw-gtk3 theme,
#     icon/cursor, font size, high contrast — DESIGN-16/17, D-187) plus the
#     generated GTK3/4 gtk.css colour definitions (D-184)
#   - Qt apps: QT_QPA_PLATFORMTHEME=kde (plasma-integration) reads the generated
#     kdeglobals (Material 3 roles + Darkly widget style + breeze-plus-dark
#     icons — D-131, D-187, D-245); theme-apply swaps the icon theme to
#     breeze-plus in light mode; the qt6ct/qt5ct configs are kept as a fallback
#     and follow the live dark/light + font-scale state (D-98)
#   - foot follows the theme through its generated [colors-dark]/[colors-light]
#     sections and SIGUSR1/SIGUSR2; open terminals also get the OSC sequences
#   - kitty reloads its generated theme include on SIGUSR1; Dolphin/Konsole read
#     the generated kdeglobals + KDE/Konsole colour schemes (D-187)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR="${QUICKSHELL_STATE_DIR:-$HOME/.config/quickshell-state}"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell"
SETTINGS="${STATE_DIR}/settings.json"
THEME_FILE="${STATE_DIR}/theme"
HYPRLOCK_COLORS="${STATE_DIR}/hyprlock-colors.conf"
HYPRLAND_COLORS="${STATE_DIR}/hyprland-colors.lua"
FOOT_COLORS="${STATE_DIR}/foot-colors.ini"
KITTY_THEME="${STATE_DIR}/kitty-theme.conf"
KONSOLE_SCHEME="${STATE_DIR}/MaterialYou.colorscheme"
KDE_COLOR_SCHEME="${STATE_DIR}/MaterialYou.colors"
TERMINAL_SEQ="${STATE_DIR}/terminal/sequences.txt"
WALLPAPER_PATH="${STATE_DIR}/wallpaper-path.txt"
PALETTE_TOOL="${SCRIPT_DIR}/palette-tool.py"
PALETTE_DARK="${CACHE_DIR}/palette-dark.json"
PALETTE_LIGHT="${CACHE_DIR}/palette-light.json"

mkdir -p "${STATE_DIR}" "${CACHE_DIR}"

have_hypr() {
    command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1
}

settings_get() { # $1 = jq path, $2 = default
    if [[ -f "${SETTINGS}" ]] && command -v jq >/dev/null 2>&1; then
        local v
        v="$(jq -r "$1 // empty" "${SETTINGS}" 2>/dev/null || true)"
        [[ -n "${v}" ]] && { printf '%s' "${v}"; return; }
    fi
    printf '%s' "$2"
}

settings_true() { # $1 = jq path, $2 = default; true only when the value is true
    # Read the raw JSON value: settings_get uses `// empty`, which turns a
    # literal `false` into the fallback — wrong for the default-true switches.
    local v
    if [[ -f "${SETTINGS}" ]] && command -v jq >/dev/null 2>&1; then
        v="$(jq -r "$1" "${SETTINGS}" 2>/dev/null || true)"
        [[ "${v}" == "true" ]] && return 0
        [[ "${v}" == "false" ]] && return 1
    fi
    [[ "$2" == "true" ]]
}

active_theme_mode() { # prints "dark" or "light"
    if [[ "$(tr -d '[:space:]' <"${THEME_FILE}" 2>/dev/null || true)" == "light" ]]; then
        printf 'light'
    else
        printf 'dark'
    fi
}

palette_scheme_short() { # normalised short name (auto, content, …)
    local s
    s="$(settings_get '.paletteScheme' 'auto' | tr '[:upper:]' '[:lower:]')"
    s="${s#scheme-}"
    case "${s}" in
        auto|content|expressive|fidelity|fruit-salad|monochrome|neutral|rainbow|tonal-spot)
            printf '%s' "${s}"
            ;;
        *)
            printf 'auto'
            ;;
    esac
}

palette_accent() { # optional #RRGGBB, empty when unset/invalid
    local a
    a="$(settings_get '.paletteAccent' '' | tr -d '[:space:]')"
    if [[ ! "${a}" =~ ^#?[0-9A-Fa-f]{6}$ ]]; then
        return 0
    fi
    [[ "${a}" == \#* ]] || a="#${a}"
    printf '%s' "${a}"
}

resolve_scheme_short() { # $1 = short scheme, $2 = wallpaper path
    local s="$1" wp="$2"
    if [[ "${s}" == "auto" ]]; then
        if [[ -n "${wp}" && -f "${wp}" ]] && command -v python3 >/dev/null 2>&1 &&
            [[ -f "${PALETTE_TOOL}" ]]; then
            # scheme_for_image rule: low-colour images -> neutral, else
            # tonal-spot (D-184).
            s="$(python3 "${PALETTE_TOOL}" auto "${wp}" 2>/dev/null || true)"
        fi
        case "${s}" in
            neutral|tonal-spot) ;;
            *) s="tonal-spot" ;;
        esac
    fi
    printf '%s' "${s}"
}

install_generated_file() { # $1 = generated file, $2 = destination
    # Runtime-generated config must not land in the stowed config tree
    # (D-131): copy the matugen output from the state/cache dir to the real
    # ~/.config path. A folded stow symlink is left alone with a note — run
    # the installer to unfold the theme package (D-184).
    local src="$1" dst="$2" dir
    [[ -f "${src}" ]] || return 0
    dir="$(dirname "${dst}")"
    if [[ -L "${dir}" ]]; then
        printf 'theme-apply: %s is a stow symlink — run the installer to unfold it, skipping %s\n' \
            "${dir}" "${dst}" >&2
        return 0
    fi
    mkdir -p "${dir}"
    cat "${src}" >"${dst}.tmp" && mv "${dst}.tmp" "${dst}"
}

kde_icon_theme() { # prints the dots-hyprland icon theme for the active mode
    if [[ "$(active_theme_mode)" == "light" ]]; then
        printf 'breeze-plus'
    else
        printf 'breeze-plus-dark'
    fi
}

sync_kde_icon_theme() { # $1 = kdeglobals file; rewrite [Icons] Theme= for mode
    local f="$1" icon
    [[ -f "${f}" ]] || return 0
    icon="$(kde_icon_theme)"
    awk -v icon="${icon}" '
        /^\[/ { sec = $0 }
        sec == "[Icons]" && /^Theme=/ { print "Theme=" icon; next }
        { print }
    ' "${f}" >"${f}.tmp" && mv "${f}.tmp" "${f}"
}

apply_terminal_sequences() {
    # Send the generated OSC colour sequences to open terminals (D-184).
    # PALETTE_NO_TTY=1 disables this for sandboxed tests.
    [[ -z "${PALETTE_NO_TTY:-}" && -f "${TERMINAL_SEQ}" ]] || return 0
    local pts
    for pts in /dev/pts/[0-9]*; do
        [[ -w "${pts}" ]] || continue
        cat "${TERMINAL_SEQ}" >"${pts}" 2>/dev/null || true
    done
}

reload_foot_theme() {
    local sig="USR1"
    if [[ "$(settings_get '.terminalForceDark' false)" != "true" ]] &&
        [[ "$(active_theme_mode)" == "light" ]]; then
        sig="USR2"
    fi
    if [[ -z "${PALETTE_NO_SIGNALS:-}" ]] && command -v pkill >/dev/null 2>&1; then
        pkill "-${sig}" -x foot 2>/dev/null || true
        pkill "-${sig}" -x footclient 2>/dev/null || true
    fi
}

reload_kitty_theme() {
    # kitty reloads its config (and the generated theme include) on SIGUSR1.
    if [[ -z "${PALETTE_NO_SIGNALS:-}" ]] && command -v pkill >/dev/null 2>&1; then
        pkill -USR1 -x kitty 2>/dev/null || true
    fi
}

save_wallpaper() {
    # Written in place (cat over the same inode) so the shell's FileView
    # watchers see the change (watchChanges follows the file, not a rename).
    local wp="$1"
    if [[ -f "${SETTINGS}" ]] && command -v jq >/dev/null 2>&1; then
        jq --arg wp "${wp}" '.wallpaper = $wp' "${SETTINGS}" >"${SETTINGS}.tmp" &&
            cat "${SETTINGS}.tmp" >"${SETTINGS}" && rm -f "${SETTINGS}.tmp"
    elif command -v jq >/dev/null 2>&1; then
        jq -n --arg wp "${wp}" '{wallpaper: $wp}' >"${SETTINGS}.tmp" &&
            cat "${SETTINGS}.tmp" >"${SETTINGS}" && rm -f "${SETTINGS}.tmp"
    fi
}

hex_to_rgba() { # $1 = #RRGGBB (or RRGGBB), $2 = alpha (default 1.0)
    local h="${1#\#}" a="${2:-1.0}"
    if [[ ${#h} -ne 6 ]]; then
        h="8FCFD9"
    fi
    printf 'rgba(%d, %d, %d, %s)' "0x${h:0:2}" "0x${h:2:2}" "0x${h:4:2}" "${a}"
}

write_hyprlock_colors() {
    # hyprlock palette variables sourced by the stowed hyprlock.conf
    # (Phase 9, IDLE-4, D-162): wallpaper-derived Material 3 roles from the
    # active dark/light palette, with the static Tokens.js baseline as fallback
    # and a high-contrast override (DESIGN-17).
    local dark=1
    [[ "$(tr -d '[:space:]' <"${THEME_FILE}" 2>/dev/null || true)" == "light" ]] && dark=0
    local pal="${PALETTE_DARK}"
    local surface="#101416" on_surface="#E0E3E5" on_surface_variant="#BFC8CA"
    local primary="#8FCFD9" on_primary="#00363D" error="#FFB4AB"
    local outline_variant="#3F484A" theme_name="dark"
    if [[ "${dark}" -eq 0 ]]; then
        surface="#F6FAFB" on_surface="#171D1E" on_surface_variant="#3F484A"
        primary="#316471" on_primary="#FFFFFF" error="#BA1A1A"
        outline_variant="#BFC8CA" theme_name="light"
        pal="${PALETTE_LIGHT}"
    fi
    if [[ -f "${pal}" ]] && command -v jq >/dev/null 2>&1; then
        local v
        v="$(jq -r '.roles.surface // .surface // empty' "${pal}" 2>/dev/null || true)"
        [[ -n "${v}" ]] && surface="${v}"
        v="$(jq -r '.roles.on_surface // .on_surface // empty' "${pal}" 2>/dev/null || true)"
        [[ -n "${v}" ]] && on_surface="${v}"
        v="$(jq -r '.roles.on_surface_variant // .on_surface_variant // empty' "${pal}" 2>/dev/null || true)"
        [[ -n "${v}" ]] && on_surface_variant="${v}"
        v="$(jq -r '.roles.primary // .primary // empty' "${pal}" 2>/dev/null || true)"
        [[ -n "${v}" ]] && primary="${v}"
        v="$(jq -r '.roles.on_primary // .on_primary // empty' "${pal}" 2>/dev/null || true)"
        [[ -n "${v}" ]] && on_primary="${v}"
        v="$(jq -r '.roles.error // .error // empty' "${pal}" 2>/dev/null || true)"
        [[ -n "${v}" ]] && error="${v}"
        v="$(jq -r '.roles.outline_variant // .outline_variant // empty' "${pal}" 2>/dev/null || true)"
        [[ -n "${v}" ]] && outline_variant="${v}"
    fi
    if [[ "$(settings_get '.highContrast' false)" == "true" ]]; then
        if [[ "${dark}" -eq 1 ]]; then
            on_surface="#FFFFFF" on_surface_variant="#F4F4F4" outline_variant="#C8C8C8"
        else
            on_surface="#000000" on_surface_variant="#101010" outline_variant="#3A3A3A"
        fi
    fi
    mkdir -p "${STATE_DIR}"
    {
        printf '# hyprlock-colors.conf — generated by hypr/scripts/theme-apply.sh\n'
        printf '# (Phase 9, IDLE-4, D-162). Do not edit: rewritten on every wallpaper,\n'
        printf '# dark/light theme or high-contrast change (theme = %s).\n' "${theme_name}"
        printf '$lockBackground = %s\n' "$(hex_to_rgba "${surface}")"
        printf '$lockSurface = %s\n' "$(hex_to_rgba "${surface}" 0.92)"
        printf '$lockOnSurface = %s\n' "$(hex_to_rgba "${on_surface}")"
        printf '$lockSubtext = %s\n' "$(hex_to_rgba "${on_surface_variant}")"
        printf '$lockPrimary = %s\n' "$(hex_to_rgba "${primary}")"
        printf '$lockOnPrimary = %s\n' "$(hex_to_rgba "${on_primary}")"
        printf '$lockError = %s\n' "$(hex_to_rgba "${error}")"
        printf '$lockOutline = %s\n' "$(hex_to_rgba "${outline_variant}")"
        printf '$lockShadow = rgba(0, 0, 0, 0.45)\n'
    } >"${HYPRLOCK_COLORS}.tmp" && mv "${HYPRLOCK_COLORS}.tmp" "${HYPRLOCK_COLORS}"
}

compute_vibrancy() { # $1 = wallpaper path → (hslSaturation + hslLightness) / 2
    python3 - "$1" <<'PY' 2>/dev/null || echo 0
import colorsys
import sys
try:
    from PIL import Image
    im = Image.open(sys.argv[1]).convert("RGB")
    im.thumbnail((64, 64))
    pixels = list(im.getdata())
    if not pixels:
        raise ValueError
    s = l = 0.0
    for r, g, b in pixels:
        _, hls_s, hls_l = colorsys.rgb_to_hls(r / 255.0, g / 255.0, b / 255.0)
        s += hls_s
        l += hls_l
    n = len(pixels)
    print(round((s / n + l / n) / 2.0, 4))
except Exception:
    print(0)
PY
}

generate_palette() { # $1 = wallpaper path
    local wp="${1:-}"
    local accent scheme_short scheme_type active_mode matugen_err=""
    # Shell & utilities master switch (D-213, dots enableAppsAndShell): when
    # off, skip matugen and colour generation like switchwall.sh.
    if ! settings_true '.enableAppsAndShell' 'true'; then
        printf 'theme-apply: app and shell theming disabled — skipping palette generation\n' >&2
        return 0
    fi
    local qt_on=0 term_on=0
    settings_true '.enableQtApps' 'true' && qt_on=1
    settings_true '.enableTerminal' 'true' && term_on=1
    if ! command -v matugen >/dev/null 2>&1; then
        printf 'theme-apply: matugen is missing — keeping the built-in palette\n' >&2
        return 0
    fi
    accent="$(palette_accent)"
    active_mode="$(active_theme_mode)"
    scheme_short="$(resolve_scheme_short "$(palette_scheme_short)" "${wp}")"
    scheme_type="scheme-${scheme_short}"
    if [[ -z "${accent}" && ( -z "${wp}" || ! -f "${wp}" ) ]]; then
        printf 'theme-apply: no wallpaper to read\n' >&2
        return 0
    fi

    # Matugen renders the stowed templates into state/cache paths; the shell
    # state dir and terminal dir must exist before the first run.
    mkdir -p "${STATE_DIR}/terminal"

    if [[ -n "${accent}" ]]; then
        # Optional accent colour override (D-184): generate directly from the
        # hex source colour instead of the wallpaper image.
        if ! matugen_err="$(matugen color hex "${accent}" --mode "${active_mode}" --type "${scheme_type}" 2>&1)"; then
            printf 'theme-apply: matugen failed for accent %s — keeping the current palette\n' "${accent}" >&2
            if [[ -n "${matugen_err}" ]]; then
                printf '  matugen: %s\n' "${matugen_err}" >&2
            fi
            return 0
        fi
    else
        # matugen 4.0 added an interactive colour picker; --source-color-index 0
        # selects the dominant colour non-interactively (D-139).
        if ! matugen_err="$(matugen image "${wp}" --mode "${active_mode}" --type "${scheme_type}" --source-color-index 0 2>&1)"; then
            if ! matugen_err="$(matugen image "${wp}" --mode "${active_mode}" --source-color-index 0 2>&1)"; then
                printf 'theme-apply: matugen failed for %s — keeping the current palette\n' "${wp}" >&2
                if [[ -n "${matugen_err}" ]]; then
                    printf '  matugen: %s\n' "${matugen_err}" >&2
                fi
                return 0
            fi
        fi
    fi

    local vib=0
    if [[ -n "${wp}" && -f "${wp}" ]]; then
        vib="$(compute_vibrancy "${wp}")"
    fi
    local f
    for f in "${PALETTE_DARK}" "${PALETTE_LIGHT}"; do
        if [[ -f "${f}" ]] && command -v jq >/dev/null 2>&1; then
            # In place so Theme.qml's FileView watchChanges updates live.
            jq --argjson v "${vib}" '. + {vibrancy: $v}' "${f}" >"${f}.tmp" &&
                cat "${f}.tmp" >"${f}" && rm -f "${f}.tmp"
        fi
    done

    # Install the matugen-rendered per-app outputs from state into ~/.config
    # (skipping folded stow symlinks so the repo checkout stays clean).
    # Qt app outputs follow enableQtApps; terminal outputs follow enableTerminal
    # (D-213).
    install_generated_file "${STATE_DIR}/gtk-3.0.css" "${HOME}/.config/gtk-3.0/gtk.css"
    install_generated_file "${STATE_DIR}/gtk-4.0.css" "${HOME}/.config/gtk-4.0/gtk.css"
    install_generated_file "${STATE_DIR}/fuzzel_theme.ini" "${HOME}/.config/fuzzel/fuzzel_theme.ini"
    if [[ "${qt_on}" -eq 1 ]]; then
        sync_kde_icon_theme "${STATE_DIR}/kdeglobals"
        install_generated_file "${STATE_DIR}/kdeglobals" "${HOME}/.config/kdeglobals"
    fi
    [[ "${term_on}" -eq 1 ]] && install_generated_file "${KITTY_THEME}" "${HOME}/.config/kitty/kitty-theme.conf"
    [[ "${qt_on}" -eq 1 ]] && install_generated_file "${KONSOLE_SCHEME}" "${HOME}/.local/share/konsole/MaterialYou.colorscheme"
    [[ "${qt_on}" -eq 1 ]] && install_generated_file "${KDE_COLOR_SCHEME}" "${HOME}/.local/share/color-schemes/MaterialYou.colors"

    # The wallpaper path file (matugen's {{ image }} is Null for `color hex`).
    printf '%s\n' "${wp:-}" >"${WALLPAPER_PATH}.tmp" &&
        mv "${WALLPAPER_PATH}.tmp" "${WALLPAPER_PATH}"

    # Terminal roles (term0…term15), foot colours and the OSC sequences
    # (D-184). Written in place into both palette files.
    if [[ -f "${PALETTE_DARK}" && -f "${PALETTE_LIGHT}" ]] &&
        command -v python3 >/dev/null 2>&1 && [[ -f "${PALETTE_TOOL}" ]]; then
        local harmony fg_boost threshold force_dark=0
        harmony="$(settings_get '.terminalHarmony' '0.6')"
        threshold="$(settings_get '.terminalHarmonizeThreshold' '100')"
        fg_boost="$(settings_get '.terminalFgBoost' '0.35')"
        [[ "$(settings_get '.terminalForceDark' false)" == "true" ]] && force_dark=1
        python3 "${PALETTE_TOOL}" terminal \
            "${PALETTE_DARK}" "${PALETTE_LIGHT}" "${active_mode}" \
            "${FOOT_COLORS}" "${TERMINAL_SEQ}" "${scheme_short}" \
            "${harmony}" "${threshold}" "${fg_boost}" "${force_dark}" \
            "${term_on}" || true
        # Per-app outputs for the active theme (D-187): kitty theme include,
        # Konsole colour scheme and KDE colour scheme file.
        local app_mode="${active_mode}"
        if [[ "${force_dark}" -eq 1 ]]; then
            app_mode="dark"
        fi
        if [[ "${term_on}" -eq 1 || "${qt_on}" -eq 1 ]]; then
            python3 "${PALETTE_TOOL}" apps \
                "${PALETTE_DARK}" "${PALETTE_LIGHT}" "${app_mode}" \
                "${KITTY_THEME}" "${KONSOLE_SCHEME}" "${KDE_COLOR_SCHEME}" || true
        fi
    fi

    write_hyprlock_colors
}

render_active_outputs() { # $1 = apps&shell on, $2 = qt on, $3 = terminal on
    # Switch the active-mode generated outputs to the current dark/light
    # palette without matugen (D-225): render the stowed matugen templates
    # from the cached palette JSONs (gtk-3.0/gtk-4.0, fuzzel, kdeglobals,
    # hyprland-colors.lua), then re-derive the active mode's foot colours, OSC
    # sequences, kitty theme, Konsole and KDE colour schemes. A full palette
    # regeneration here (matugen) rewrites the palette JSONs, which resets
    # vibrancy/term roles and makes the bar and panels visibly change
    # transparency before settling.
    local apps_shell="$1" qt_on="$2" term_on="$3"
    # Shell & utilities master switch off: appearance generation is skipped
    # like in generate_palette (D-213).
    [[ "${apps_shell}" -eq 1 ]] || return 0
    [[ -f "${PALETTE_DARK}" && -f "${PALETTE_LIGHT}" ]] || return 0
    command -v python3 >/dev/null 2>&1 || return 0
    [[ -f "${PALETTE_TOOL}" ]] || return 0
    local mode tpl
    mode="$(active_theme_mode)"
    tpl="${HOME}/.config/matugen/templates"
    local pairs=()
    [[ -f "${tpl}/gtk-3.0/gtk.css" ]] &&
        pairs+=("${tpl}/gtk-3.0/gtk.css" "${STATE_DIR}/gtk-3.0.css")
    [[ -f "${tpl}/gtk-4.0/gtk.css" ]] &&
        pairs+=("${tpl}/gtk-4.0/gtk.css" "${STATE_DIR}/gtk-4.0.css")
    [[ -f "${tpl}/fuzzel/fuzzel_theme.ini" ]] &&
        pairs+=("${tpl}/fuzzel/fuzzel_theme.ini" "${STATE_DIR}/fuzzel_theme.ini")
    [[ -f "${tpl}/kde/kdeglobals" ]] &&
        pairs+=("${tpl}/kde/kdeglobals" "${STATE_DIR}/kdeglobals")
    [[ -f "${tpl}/hyprland/colors.lua" ]] &&
        pairs+=("${tpl}/hyprland/colors.lua" "${HYPRLAND_COLORS}")
    if (( ${#pairs[@]} > 0 )); then
        python3 "${PALETTE_TOOL}" render "${PALETTE_DARK}" "${PALETTE_LIGHT}" \
            "${mode}" "${pairs[@]}" || true
    fi

    local harmony threshold fg_boost force_dark=0 scheme_short
    harmony="$(settings_get '.terminalHarmony' '0.6')"
    threshold="$(settings_get '.terminalHarmonizeThreshold' '100')"
    fg_boost="$(settings_get '.terminalFgBoost' '0.35')"
    [[ "$(settings_get '.terminalForceDark' false)" == "true" ]] && force_dark=1
    # Only the monochrome scheme changes the term derivation; the stored short
    # name is enough (no image analysis on a toggle).
    scheme_short="$(palette_scheme_short)"
    # write-json = 0: the terminal roles/vibrancy in the palette JSONs are
    # already current for both modes, so keep those files untouched.
    python3 "${PALETTE_TOOL}" terminal \
        "${PALETTE_DARK}" "${PALETTE_LIGHT}" "${mode}" \
        "${FOOT_COLORS}" "${TERMINAL_SEQ}" "${scheme_short}" \
        "${harmony}" "${threshold}" "${fg_boost}" "${force_dark}" \
        "${term_on}" 0 || true
    local app_mode="${mode}"
    [[ "${force_dark}" -eq 1 ]] && app_mode="dark"
    if [[ "${term_on}" -eq 1 || "${qt_on}" -eq 1 ]]; then
        python3 "${PALETTE_TOOL}" apps \
            "${PALETTE_DARK}" "${PALETTE_LIGHT}" "${app_mode}" \
            "${KITTY_THEME}" "${KONSOLE_SCHEME}" "${KDE_COLOR_SCHEME}" || true
    fi
}

apply_appearance() {
    local dark=1
    [[ "$(tr -d '[:space:]' <"${THEME_FILE}" 2>/dev/null || true)" == "light" ]] && dark=0

    # dots AdvancedConfig switches (D-213): Qt and terminal theming also
    # require the Shell & utilities master switch.
    local apps_shell=0 qt_on=0 term_on=0
    settings_true '.enableAppsAndShell' 'true' && apps_shell=1
    settings_true '.enableQtApps' 'true' && qt_on=1
    settings_true '.enableTerminal' 'true' && term_on=1
    if [[ "${apps_shell}" -eq 0 ]]; then
        qt_on=0
        term_on=0
    fi
    render_active_outputs "${apps_shell}" "${qt_on}" "${term_on}"

    local high_contrast cursor_scale cursor_size
    high_contrast="$(settings_get '.highContrast' false)"
    cursor_scale="$(settings_get '.fontScale' 1)"
    cursor_size="$(settings_get '.cursorSize' 24)"
    local font_px
    # Dots-hyprland app typography: Google Sans Flex Medium 11 (weight 500) and
    # JetBrainsMono Nerd Font 11 (weight 400); fontScale keeps the text-size
    # accessibility multiplier (DESIGN-17).
    font_px="$(awk -v s="${cursor_scale}" 'BEGIN { printf "%d", (11 * s) + 0.5 }')"
    [[ -n "${font_px}" ]] || font_px=11

    # Hyprland active border accent from the current palette's primary (D-36)
    local primary="8fcfd9"
    local pal="${PALETTE_DARK}"
    [[ "${dark}" -eq 0 ]] && pal="${PALETTE_LIGHT}"
    if [[ -f "${pal}" ]] && command -v jq >/dev/null 2>&1; then
        primary="$(jq -r '(.roles.primary // .primary // empty)' "${pal}" 2>/dev/null | tr -d '#' || true)"
        [[ -n "${primary}" ]] || primary="8fcfd9"
    fi
    if have_hypr; then
        if [[ "${apps_shell}" -eq 1 ]]; then
            if [[ -f "${HYPRLAND_COLORS}" ]]; then
                hyprctl eval "$(grep -v '^[[:space:]]*--' "${HYPRLAND_COLORS}" | tr '\n' ' ')" \
                    >/dev/null 2>&1 || true
            else
                hyprctl eval "hl.config({ general = { col = { active_border = \"rgba(${primary}55)\" } } })" \
                    >/dev/null 2>&1 || true
            fi
        fi
        hyprctl eval "hl.env(\"XCURSOR_SIZE\", \"${cursor_size}\")" >/dev/null 2>&1 || true
    fi

    # GTK and xdg-desktop-portal appearance (DESIGN-16/17)
    if command -v gsettings >/dev/null 2>&1; then
        gset() { gsettings set "$@" >/dev/null 2>&1 || true; }
        if [[ "${dark}" -eq 1 ]]; then
            gset org.gnome.desktop.interface color-scheme 'prefer-dark'
            if [[ "${high_contrast}" == "true" ]]; then
                gset org.gnome.desktop.interface gtk-theme 'HighContrast'
            else
                # adw-gtk3 GTK3 theme (adw-gtk-theme package, D-187)
                gset org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark'
            fi
        else
            gset org.gnome.desktop.interface color-scheme 'default'
            if [[ "${high_contrast}" == "true" ]]; then
                gset org.gnome.desktop.interface gtk-theme 'HighContrastInverse'
            else
                gset org.gnome.desktop.interface gtk-theme 'adw-gtk3'
            fi
        fi
        gset org.gnome.desktop.interface icon-theme 'Adwaita'
        gset org.gnome.desktop.interface cursor-theme 'Adwaita'
        gset org.gnome.desktop.interface cursor-size "${cursor_size}"
        gset org.gnome.desktop.interface font-name "Google Sans Flex Medium ${font_px} @opsz=${font_px},wght=500"
        gset org.gnome.desktop.a11y.interface high-contrast "${high_contrast}"
    fi

    # Qt 5/6 apps (Dolphin, Qt tools): the KDE platform theme (plasma-integration)
    # themes Qt apps from kdeglobals; the generated qt*ct configs (D-131) stay as
    # a fallback and follow the dark/light toggle and font scale, with the dots
    # fonts (Google Sans Flex Medium / JetBrainsMono Nerd Font) and the breeze-plus
    # icon theme. If an old stowed symlink is still present it is replaced by
    # the generated file.
    local scheme="dark" icon_theme="breeze-plus-dark"
    [[ "${dark}" -eq 0 ]] && scheme="light" && icon_theme="breeze-plus"
    if [[ "${qt_on}" -eq 1 ]]; then
        local qt
        for qt in qt5ct qt6ct; do
            local cfg="${HOME}/.config/${qt}/${qt}.conf"
            mkdir -p "$(dirname "${cfg}")"
            [[ -L "${cfg}" ]] && rm -f "${cfg}"
            cat >"${cfg}.tmp" <<EOF
[Appearance]
color_scheme=${scheme}
custom_palette=false
icon_theme=${icon_theme}
standard_dialogs=default
style=Darkly

[Fonts]
fixed="JetBrainsMono Nerd Font,${font_px},-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular"
general="Google Sans Flex,${font_px},-1,5,500,0,0,0,0,0,0,0,0,0,0,1,Medium"

[Interface]
activate_item_on_single_click=1
buttonbox_layout=0
cursor_flash_time=1000
dialog_buttons_have_icons=1
double_click_interval=400
keyboard_scheme=2
menus_have_icons=true
show_shortcuts_in_context_menus=true
toolbutton_style=4
underline_shortcut=1
wheel_scroll_lines=3
EOF
            mv "${cfg}.tmp" "${cfg}"
        done
    fi

    # Generated per-app outputs written by matugen/palette-tool (D-184, D-187):
    # keep ~/.config and ~/.local/share in sync when appearance is re-applied
    # on its own. Qt outputs follow enableQtApps, terminal outputs follow
    # enableTerminal (D-213).
    install_generated_file "${STATE_DIR}/gtk-3.0.css" "${HOME}/.config/gtk-3.0/gtk.css"
    install_generated_file "${STATE_DIR}/gtk-4.0.css" "${HOME}/.config/gtk-4.0/gtk.css"
    install_generated_file "${STATE_DIR}/fuzzel_theme.ini" "${HOME}/.config/fuzzel/fuzzel_theme.ini"
    if [[ "${qt_on}" -eq 1 ]]; then
        sync_kde_icon_theme "${STATE_DIR}/kdeglobals"
        install_generated_file "${STATE_DIR}/kdeglobals" "${HOME}/.config/kdeglobals"
    fi
    [[ "${term_on}" -eq 1 ]] && install_generated_file "${KITTY_THEME}" "${HOME}/.config/kitty/kitty-theme.conf"
    [[ "${qt_on}" -eq 1 ]] && install_generated_file "${KONSOLE_SCHEME}" "${HOME}/.local/share/konsole/MaterialYou.colorscheme"
    [[ "${qt_on}" -eq 1 ]] && install_generated_file "${KDE_COLOR_SCHEME}" "${HOME}/.local/share/color-schemes/MaterialYou.colors"

    # Terminal escape sequences for open terminals, foot's dark/light colour
    # theme signal and kitty's config-reload signal (D-184, D-187, D-213).
    if [[ "${term_on}" -eq 1 ]]; then
        apply_terminal_sequences
        reload_foot_theme
        reload_kitty_theme
    fi

    # Hyprlock palette variables (Phase 9, D-162) follow the dark/light theme
    # and high-contrast setting.
    write_hyprlock_colors
}

mode="${1:---appearance}"
case "${mode}" in
    --appearance)
        apply_appearance
        ;;
    --wallpaper)
        # The shell's Background layer renders the persisted wallpaper path
        # (D-201); re-save the current path so a missing settings.json key is
        # restored for the watcher.
        wp="$(settings_get '.wallpaper' '')"
        if [[ -n "${wp}" && -f "${wp}" ]]; then
            save_wallpaper "${wp}"
        fi
        ;;
    --palette)
        wp="${2:-$(settings_get '.wallpaper' '')}"
        if [[ -z "$(palette_accent)" && ( -z "${wp}" || ! -f "${wp}" ) ]]; then
            printf 'theme-apply: no wallpaper to read\n' >&2
            exit 1
        fi
        generate_palette "${wp}"
        apply_appearance
        ;;
    -h|--help)
        printf 'usage: bash theme-apply.sh [<wallpaper> | --appearance | --wallpaper | --palette [<wallpaper>]]\n'
        ;;
    *)
        wp="${mode}"
        if [[ ! -f "${wp}" ]]; then
            printf 'theme-apply: wallpaper not found: %s\n' "${wp}" >&2
            exit 1
        fi
        save_wallpaper "${wp}"
        generate_palette "${wp}"
        apply_appearance
        ;;
esac
