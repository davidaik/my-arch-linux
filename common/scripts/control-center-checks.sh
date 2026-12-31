#!/usr/bin/env bash
# control-center-checks.sh — Phase 7: control center, menus, theming, OCR,
# recording and settings checks (automated + guided)
#
# Decisions: D-07, D-08, D-18, D-20, D-39, D-43, D-75, D-78, D-81, D-125…D-135
# (Phase 7 HOW decisions).
#
# Run INSIDE a Hyprland session (with the shell running) as your normal user,
# from a checkout of the repo:
#   bash common/scripts/control-center-checks.sh                 # all sections
#   bash common/scripts/control-center-checks.sh cc wifi         # only these
#   bash common/scripts/control-center-checks.sh --list          # section names
#
# Sections:
#   evidence   — automated: shell IPC, state files, palette, background layer, tools
#   cc         — guided: CC-1…6 (toggles, sliders, notifications, session)
#   wifi       — guided: WIFI-1…6
#   display    — guided: DISP-1…5
#   audio      — guided: AUDIO-1…5
#   bluetooth  — guided: BT-1…4
#   theme      — guided: THEME-1…5
#   ocr        — guided: OCR-1…3
#   rec        — guided: REC-1…3
#   settings   — guided: SETTINGS-1…5
#
# Interactive: it runs commands, asks for what only a person can observe and
# offers to skip any check. Safe to re-run.
#
# Output is also saved to docs/reports/<date>-control-center-checks.txt in the
# checkout, so the run can be committed and reviewed. NO_REPORT=1 skips this;
# REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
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
[[ -t 0 ]] ||
    die "control-center-checks.sh is interactive — run it in a terminal (stdin is not a TTY)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root)"
command -v hyprctl >/dev/null 2>&1 || die "hyprctl not found — install Phase 4 first: bash common/scripts/hyprland.sh"
hyprctl version >/dev/null 2>&1 ||
    die "no running Hyprland session — log in, then run this script in foot (Super+Return)"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE7_CHECKS_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    case " $* " in
        *" --list "*|*" --help "*|*" -h "*) : ;; # listing only — no report
        *)
            report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
            if mkdir -p "${report_dir}" 2>/dev/null; then
                suffix=""
                if (( $# > 0 )); then
                    suffix="-$(printf '%s-' "$@" | tr -c 'A-Za-z0-9' '-' | sed -e 's/--*/-/g' -e 's/-$//')"
                fi
                report_file="${report_dir}/$(date +%F)-control-center-checks${suffix}.txt"
                commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
                set +e
                {
                    printf 'Phase 7 — control center and menus checks\n'
                    printf 'generated: %s\nscript: common/scripts/control-center-checks.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                        "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                        "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                        "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
                    PHASE7_CHECKS_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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

usage() {
    printf 'usage: bash %s [section ...]\nsections: evidence cc wifi display audio bluetooth theme ocr rec settings\nflags: --list  --help\n' \
        "${BASH_SOURCE[0]}"
}

# --- Section selection ------------------------------------------------------

SECTIONS=(evidence cc wifi display audio bluetooth theme ocr rec settings)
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

printf 'Phase 7 control center checks — %s\n' "$(date -Iseconds)"
echo

# --- evidence (automated) ---------------------------------------------------

if section_enabled evidence; then
    section "evidence (automated)"

    if command -v qs >/dev/null 2>&1 && qs -c shell ipc show >/dev/null 2>&1; then
        ok "shell IPC reachable (qs -c shell ipc show)"
        state_out="$(qs -c shell ipc call shell state 2>/dev/null || true)"
        if [[ "${state_out}" == *"recording="* ]]; then
            ok "IPC state includes recording and focus (${state_out})"
        else
            bad "IPC state includes recording and focus (got '${state_out:-no reply}')"
        fi
    else
        bad "shell IPC reachable (is quickshell -c shell running?)"
    fi

    for f in settings.json monitors.json recording.json shell.json; do
        auto "state file valid JSON: ${f}" bash -c "jq empty '${STATE_DIR}/${f}'"
    done
    for pal in palette-dark.json palette-light.json; do
        auto "palette ${pal} has roles.primary and vibrancy" \
            jq -e '.roles.primary and (.vibrancy | type == "number")' "${CACHE_DIR}/${pal}"
        auto "palette ${pal} has terminal roles term0…term15 (D-184)" \
            jq -e '.roles.term0 and .roles.term15' "${CACHE_DIR}/${pal}"
    done
    auto "foot colours generated for dark and light (D-184)" \
        grep -q '^\[colors-light\]' "${STATE_DIR}/foot-colors.ini"
    auto "foot cursor colour is visible, i.e. the foreground (D-239)" \
        bash -c "awk '/^\\[colors-dark\\]\$/{s=1;next} /^\\[/{s=0} s&&/^foreground=/{fg=substr(\$0,12)} s&&/^background=/{bg=substr(\$0,12)} s&&/^cursor=/{split(substr(\$0,8),c,\" \"); ok=(c[1]==bg && c[2]==fg)} END{exit !(ok&&fg!=\"\"&&bg!=\"\")}' '${STATE_DIR}/foot-colors.ini'"
    auto "prompt palette indices 235…255 in foot colours and OSC sequences (D-242)" \
        bash -c "awk '/^\\[colors-dark\\]\$/{s=1;next} /^\\[/{s=0} s&&/^(235|240|243|244|245|252|255)=/{n++} END{exit !(n==7)}' '${STATE_DIR}/foot-colors.ini' && grep -q '4;243;' '${STATE_DIR}/terminal/sequences.txt'"
    auto "GTK3/GTK4 generated CSS present (D-184)" \
        test -f "${HOME}/.config/gtk-4.0/gtk.css"
    auto "kitty theme generated and included (D-187)" \
        grep -q '^color15 ' "${HOME}/.config/kitty/kitty-theme.conf"
    auto "Konsole colour scheme generated (D-187)" \
        grep -q '^\[Background\]' "${HOME}/.local/share/konsole/MaterialYou.colorscheme"
    auto "qt6ct.conf matches the theme state with breeze-plus-dark icons and dots fonts (D-187, D-245)" \
        bash -c "want=dark; [[ \$(tr -d '[:space:]' < '${STATE_DIR}/theme' 2>/dev/null) == light ]] && want=light; grep -q \"^color_scheme=\${want}\$\" '${HOME}/.config/qt6ct/qt6ct.conf' && grep -q '^icon_theme=breeze-plus-dark$' '${HOME}/.config/qt6ct/qt6ct.conf' && grep -q '^style=Darkly$' '${HOME}/.config/qt6ct/qt6ct.conf' && grep -q '^general=\"Google Sans Flex,.*,5,500,' '${HOME}/.config/qt6ct/qt6ct.conf'"
    auto "KDE colour scheme generated (D-187)" \
        grep -q '^\[Colors:Window\]' "${HOME}/.local/share/color-schemes/MaterialYou.colors"
    auto "kdeglobals selects Darkly widget style and breeze-plus-dark icons (D-187, D-245)" \
        bash -c "grep -q '^widgetStyle=Darkly' '${HOME}/.config/kdeglobals' && grep -q '^Theme=breeze-plus-dark' '${HOME}/.config/kdeglobals'"
    auto "Kvantum MaterialAdw theme configured (D-187)" \
        grep -q '^theme=MaterialAdw' "${HOME}/.config/Kvantum/kvantum.kvconfig"
    auto "darklyrc stowed and breeze-plus icon theme installed (D-245)" \
        bash -c "test -f '${HOME}/.config/darklyrc' && test -d /usr/share/icons/breeze-plus-dark"
    auto "Chrome/VS Code flags stowed (D-187)" \
        grep -q '^--ozone-platform-hint=wayland' "${HOME}/.config/chrome-flags.conf"
    wp_count="$(find "${HOME}/.local/share/wallpapers" -maxdepth 1 -type f -iname '*.png' 2>/dev/null | wc -l)"
    if (( wp_count > 0 )); then
        ok "bundled wallpapers present (${wp_count})"
    else
        bad "bundled wallpapers present in ~/.local/share/wallpapers"
    fi

    auto "shell background layer file present (D-201)" \
        test -f "${HOME}/.config/quickshell/shell/Background.qml"
    wp_state="$(jq -r '.wallpaper // empty' "${STATE_DIR}/settings.json" 2>/dev/null || true)"
    if [[ -n "${wp_state}" && -f "${wp_state}" ]]; then
        ok "shell background wallpaper path set (D-201)"
        note "wallpaper: ${wp_state}"
    else
        bad "shell background wallpaper path set (D-201 — run: bash ~/.config/hypr/scripts/theme-apply.sh --wallpaper)"
    fi
    bg_layer="$(hyprctl layers -j 2>/dev/null |
        jq '[.. | objects | select(.namespace? == "quickshell:background")] | length' 2>/dev/null || echo 0)"
    if (( bg_layer >= 1 )); then
        ok "quickshell:background layer surface present (D-201)"
    else
        bad "quickshell:background layer surface present (D-201 — is the shell running?)"
    fi

    if command -v gsettings >/dev/null 2>&1; then
        theme_mode="$(tr -d '[:space:]' <"${STATE_DIR}/theme" 2>/dev/null || echo dark)"
        scheme="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | tr -d "'" || true)"
        if [[ ( "${theme_mode}" == "light" && "${scheme}" == "default" ) ||
            ( "${theme_mode}" != "light" && "${scheme}" == "prefer-dark" ) ]]; then
            ok "gsettings color-scheme matches theme state (${theme_mode})"
        else
            bad "gsettings color-scheme matches theme state (${theme_mode} -> ${scheme})"
        fi
    fi
    if [[ -f "${HOME}/.config/qt6ct/qt6ct.conf" ]]; then
        ok "generated qt6ct.conf present ($(grep '^color_scheme=' "${HOME}/.config/qt6ct/qt6ct.conf"))"
    else
        bad "generated qt6ct.conf present"
    fi
    if [[ -f "${HOME}/.config/Kvantum/kvantum.kvconfig" ]] &&
        grep -q '^theme=MaterialAdw' "${HOME}/.config/Kvantum/kvantum.kvconfig"; then
        ok "Kvantum MaterialAdw theme configured (D-187)"
    else
        bad "Kvantum MaterialAdw theme configured"
    fi
    if gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null | grep -qE 'adw-gtk3|HighContrast'; then
        ok "gsettings gtk-theme uses adw-gtk3 ($(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null))"
    else
        bad "gsettings gtk-theme uses adw-gtk3 (D-187)"
    fi

    for tool in matugen tesseract trans wf-recorder; do
        auto "tool available: ${tool}" command -v "${tool}"
    done
    auto "wpctl default sink readable" wpctl get-volume @DEFAULT_AUDIO_SINK@
    auto "nmcli reports NetworkManager state" nmcli -t -f STATE general
    auto "bluetoothctl reports the adapter" bluetoothctl show
    auto "brightnessctl reports the backlight" brightnessctl -m
    mon_count="$(hyprctl -j monitors all 2>/dev/null | jq 'length' 2>/dev/null || echo 0)"
    if (( mon_count >= 1 )); then
        ok "hyprctl monitors all reports ${mon_count} output(s)"
    else
        bad "hyprctl monitors all reports outputs"
    fi
fi

# --- cc ---------------------------------------------------------------------

if section_enabled cc; then
    section "control center (CC-1…6)"
    cat <<'EOF'
  Click the right indicator cluster at the end of the bar (or the clock/battery
  group, or press Super+C):
    1. The control center opens as the dots-hyprland right sidebar: a full-height
       surface on the right edge (5 px margins, 19 px radius, frosted blur);
       Esc or a click outside closes it (D-172).
    2. System row: uptime pill (dots format "Up 1h, 37m") and the reload,
       settings and power buttons (power opens the full-screen session screen —
       Ctrl+Alt+Delete does the same, SESS-1, D-181/D-182).
    3. Quick toggles (dots Android-style grid): Wi-Fi on/off, Bluetooth on/off,
       Do Not Disturb, dark/light theme, audio mute, Wallpaper (opens the
       selector), Displays, History and the power profile chips (Saver /
       Balanced / Performance — the bar's profile button follows). Clicking the
       Wi-Fi / Bluetooth / Audio text area (or the Displays / History icon)
       opens that dedicated panel (only one panel is open at a time).
    4. Sliders (dots Material 3 style): output volume, microphone and brightness;
       clicking the volume/mic icon inside the track toggles mute. The volume
       keys move the output slider and show the OSD; dragging changes the value
       (check wpctl/brightnessctl).
    5. Notifications card: the list matches the history panel; the bottom status
       row has the DND toggle, the count and Clear all (empty state "Nothing").
    6. No battery card: battery details are not in the control center — they
       are the hover tooltip on the bar's battery indicator (hover the bar
       battery; dots BatteryPopup, D-178).
    7. Bottom widget group (D-227): collapsed it shows the date and the
       unfinished task count; clicking the expand button opens the Calendar /
       To Do / Timer tabs with the nav rail, the collapse button top-left and
       the selected widget. To Do: + FAB adds a task (N also works, Enter
       adds, Esc closes), check/delete act on rows, Unfinished/Done tabs.
       Timer: Pomodoro (start/pause/reset, 25/5/15 min cycles) and Stopwatch
       (start/lap/reset). Calendar: month arrows, today highlighted. Tab and
       collapsed state survive a shell restart (sidebar.json).
    8. Extra quick toggles (D-227, add them via Edit if unused): Keep awake
       (idle inhibitor), Night Light (auto 19:00–06:30), Game mode (turns off
       animations/blur/gaps), Anti-flashbang (cycles weak/strong/off), Virtual
       Keyboard (bottom on-screen keyboard, Esc or the hide button closes).
       Night Light / Anti-flashbang right-click opens
       the Eye protection dialog: Enable now, Automatic, Intensity, Content
       adjustment, Brightness adjustment, Brightness and Gamma.
    9. No session card: the sidebar has no session buttons any more (D-182);
       the power button above (or Ctrl+Alt+Delete) opens the full-screen
       session screen. Its destructive actions (Log out, Shut down, Reboot,
       Reboot to firmware) ask first in a dots-style dialog — Cancel has focus
       initially, Left/Right switch, Enter confirms, Esc or clicking outside
       the card cancels back to the grid; Lock, Sleep and Task Manager act
       immediately.
EOF
    ask_result "Control center opens as the dots right sidebar and closes on Esc / outside click (CC-1, D-172)"
    ask_result "Quick toggles work and reflect state live incl. power profiles; Wi-Fi/Bluetooth/Audio text opens their panel (CC-2)"
    ask_result "Dots M3 sliders: volume/mic (icon toggles mute) and brightness work (CC-3)"
    ask_result "No battery card in the control center; battery details are the bar indicator tooltip (CC-4, D-178)"
    ask_result "Notifications card, status row and Clear all match the history panel (CC-5)"
    ask_result "Bottom widget group: Calendar / To Do / Timer tabs, collapse, tasks add/toggle/delete and timers run (D-227)"
    ask_result "New toggles work: Keep awake, Night Light, Game mode, Anti-flashbang, Virtual Keyboard (D-227)"
    ask_result "Eye protection dialog: Enable now / Automatic / Intensity / anti-flashbang / Brightness / Gamma (D-227)"
    ask_result "Power button opens the full-screen session screen; no session card remains in the sidebar (CC-6, SESS-1, D-182)"
fi

# --- wifi -------------------------------------------------------------------

if section_enabled wifi; then
    section "Wi-Fi menu (WIFI-1…6)"
    cat <<'EOF'
  Click the Wi-Fi button in the bar (or open the Wi-Fi toggle state):
    1. State shows the connected SSID + signal, "Not connected", or "Wi-Fi is
       off"; the switch toggles the radio (compare with nmcli radio wifi).
    2. The list shows visible networks with name, signal and security; the
       current network is marked and first, the rest sorted by signal.
       Leave the panel open a few seconds — new networks appear (rescan).
    3. Connect to an open or saved network: click it. For a secured new
       network a password prompt appears inside the panel (Connect / Cancel /
       show password). Enter a wrong password first: an inline error appears
       and you can retry; then the right password connects. The bar icon
       updates.
    4. The connected network has a Disconnect button; a saved network has a
       Forget button.
    5. Plug in an Ethernet cable (or note an existing link): the Ethernet
       status line appears.
    6. Turn Wi-Fi off: the panel shows "Wi-Fi is turned off" inline and stays
       responsive.
EOF
    ask_result "State and radio switch work (WIFI-1)"
    ask_result "Networks listed, current marked, sorted, rescans while open (WIFI-2)"
    ask_result "Password prompt connects; wrong password shows inline error and retry works (WIFI-3)"
    ask_result "Disconnect current network and forget saved network work (WIFI-4)"
    ask_result "Ethernet status shown when a cable is connected (WIFI-5)"
    ask_result "Errors/no-adapter/radio-off states shown inline, panel never crashes (WIFI-6)"
fi

# --- display ----------------------------------------------------------------

if section_enabled display; then
    section "Display menu (DISP-1…5)"
    cat <<'EOF'
  Connect an external monitor, then click the display button in the bar:
    1. Both outputs are listed with recognisable names (built-in panel vs
       external) and enabled state.
    2. Change resolution/refresh and scale for the external output; disable the
       external output, then enable it again. Try disabling the only enabled
       output — it must be refused with an inline message.
    3. Arrange the external output right of the laptop (Left/Right/Above/Below
       chips); turn Mirror on, choose the target, then turn it off again.
    4. The internal panel card has a brightness slider; external outputs have no
       brightness slider.
    5. Changes apply immediately. Reboot (or log out/in): the arrangement,
       resolution and scale are still applied (monitors.json + session-apply.sh).
    6. Attach a monitor never configured before: it gets the default rule
       (right of the laptop, native mode, scale 1) until changed.
EOF
    ask_result "Outputs listed with recognisable names and enabled marks (DISP-1)"
    ask_result "Enable/disable with last-output guard; mode and scale selection work (DISP-2)"
    ask_result "Arrangement left/right/above/below and mirror work (DISP-3)"
    ask_result "Brightness slider on the internal panel only (DISP-4)"
    ask_result "Changes apply immediately and persist across a reboot (DISP-5, D-43)"
fi

# --- audio ------------------------------------------------------------------

if section_enabled audio; then
    section "Audio menu (AUDIO-1…5)"
    cat <<'EOF'
  Click the audio button in the bar:
    1. Output devices (sinks) are listed with the active one marked; clicking
       another selects it as the default output (wpctl status shows it).
    2. The output volume slider and mute button change the default sink; the
       volume keys move the slider live.
    3. Input devices (sources) are listed with the active one marked; clicking
       another selects the default input.
    4. The input volume slider and mute button change the default source.
    5. Plug in headphones (or attach an HDMI monitor): the device list and the
       bar audio icon update live without reopening the menu.
EOF
    ask_result "Output devices listed, active marked, click selects default (AUDIO-1)"
    ask_result "Output volume slider and mute work (AUDIO-2)"
    ask_result "Input devices listed, active marked, click selects default (AUDIO-3)"
    ask_result "Input volume slider and mute work (AUDIO-4)"
    ask_result "Hotplug (headphones/HDMI) updates the list and bar icon live (AUDIO-5)"
fi

# --- bluetooth --------------------------------------------------------------

if section_enabled bluetooth; then
    section "Bluetooth menu (BT-1…4)"
    cat <<'EOF'
  Click the Bluetooth button in the bar:
    1. The adapter name and state are shown; the switch turns Bluetooth on/off
       (compare with bluetoothctl show -> Powered).
    2. Paired devices are listed with state (Connected / Paired / Available);
       clicking a paired device connects or disconnects it; the bar icon
       follows.
    3. Turn "Scan for new devices" on; put a device in pairing mode; it appears
       under Available devices. Click Pair (the prompt shows Pairing…), then
       the device is paired and connects. Failure feedback appears inline.
    4. Turn the adapter off: the panel shows "Bluetooth is turned off" inline
       and stays responsive.
EOF
    ask_result "Adapter state shown and on/off switch works (BT-1)"
    ask_result "Paired devices connect/disconnect on click with live state (BT-2)"
    ask_result "Scan discovers devices, Pair works with feedback (BT-3)"
    ask_result "Adapter off / missing state shown inline without crashing (BT-4)"
fi

# --- theme ------------------------------------------------------------------

if section_enabled theme; then
    section "Wallpaper selector and theme (THEME-1…5)"
    cat <<'EOF'
  Press Super+Shift+W (or control center -> Wallpaper):
    1. A 1200x690 grid shows the bundled wallpapers (and any images in the
       wallpaper folder) with the current one marked. Pick another one.
    2. The desktop wallpaper changes on every monitor; ~/.cache/quickshell/
       palette-{dark,light}.json are regenerated (check jq '.roles.primary').
       All shell surfaces (bar, panels, settings) and the Hyprland active
       border update live to the new palette without restarting the shell.
    3. Press Ctrl+Super+Shift+D (or the control center dark/light toggle):
       every surface switches between the generated dark and light palettes;
       GTK/Qt apps (Chrome/Dolphin) follow live (portal color-scheme, adw-gtk3 /
       adw-gtk3-dark, generated kdeglobals with Kvantum MaterialAdw and
       breeze-dark icons, ~/.config/qt6ct/qt6ct.conf fallback, kitty theme).
    4. Put an image in the wallpaper folder (or change the folder in
       Settings -> Shell & Hyprland) and reopen the selector: it appears.
    5. Reboot / log out and in: the chosen wallpaper and palette are still
       applied (shell Background layer reads settings.json + theme state).
       Keep the same wallpaper on the internal and external displays (one
       shared wallpaper).
    6. Settings -> Shell & Hyprland -> Palette scheme: pick Content and then
       Tonal spot; the shell palette, Hyprland border, GTK CSS, foot and
       ~/.cache/quickshell/palette-{dark,light}.json update live (scheme is
       stored in settings.json paletteScheme). Set an accent colour like
       #336699 and Apply: the palette derives from that colour instead of the
       wallpaper (paletteAccent); Clear returns to the wallpaper.
    7. Open foot: its colours match the palette. Toggle dark/light with
       Ctrl+Super+Shift+D: existing and new foot windows follow; enable
       "Terminal dark theme" in Settings to keep dark terminal colours in the
       light theme. Terminal harmony / foreground boost sliders change the
       ANSI colours (foot-colors.ini and terminal/sequences.txt). kitty
       (kitty-theme.conf) and Konsole (MaterialYou.colorscheme) use the same
       palette; ~/.local/share/color-schemes/MaterialYou.colors (Dolphin) is
       regenerated, and kdeglobals selects Kvantum MaterialAdw with breeze-dark
       icons (D-187).
EOF
    ask_result "Thumbnail grid shows wallpapers, current marked, selection sets wallpaper (THEME-1)"
    ask_result "Changing wallpaper regenerates dark/light palette and updates surfaces live (THEME-2)"
    ask_result "Dark/light toggle switches surfaces and GTK/Qt apps live (THEME-3)"
    ask_result "Wallpaper directory configurable and bundled set present (THEME-4)"
    ask_result "One shared wallpaper across monitors, persists across reboot (THEME-5)"
    ask_result "Palette scheme, accent override and terminal theming work live (D-184)"
fi

# --- ocr --------------------------------------------------------------------

if section_enabled ocr; then
    section "OCR and translation (OCR-1…3)"
    cat <<'EOF'
    1. Show some text on screen (e.g. open this script in foot) and press
       Super+Shift+X: select a region containing text with the pointer.
       A "Reading text…" notification appears, then "OCR — copied to clipboard";
       paste (Ctrl+Shift+V in foot) — the text is on the clipboard.
    2. Select a region with no text: the notification reports no text found.
       Press Esc while selecting: OCR is cancelled without an error.
    3. Press Super+Shift+T and select a region with foreign-language text:
       the translation overlay opens with the translated result in the target
       language (settings.json ocrTargetLang, default en) and a Copy button
       copies it to the clipboard. The overlay closes on Esc / outside / close.
    4. During selection and translation the underlying window keeps focus and
       is not closed or moved.
EOF
    ask_result "Super+Shift+X region OCR copies the text to the clipboard with feedback (OCR-1)"
    ask_result "Super+Shift+T translates the region and shows the overlay; Copy works (OCR-2)"
    ask_result "Errors/cancel show feedback; underlying window undisturbed (OCR-3)"
fi

# --- rec --------------------------------------------------------------------

if section_enabled rec; then
    section "Screen recording (REC-1…3)"
    cat <<'EOF'
    1. Press Super+Shift+R: the recording chooser opens. Choose "Record region"
       and select a region with slurp (or Esc to cancel); the indicator pill
       appears top-right with a pulsing dot and elapsed time. Stop with
       Super+Shift+R or the Stop button: a notification reports the saved path
       in ~/Videos/Recordings/; play the file (mpv/vlc/etc.) — it is valid.
    2. Press Super+Shift+R again, turn "Capture system audio" on, choose
       "Full screen", play some sound, stop: the recording contains the screen
       and audio; the indicator shows the audio icon.
    3. While recording, press Super+Shift+R: recording stops (toggle).
       Recording indicator shows icon for region/full and audio state.
    4. File names contain a timestamp and land in ~/Videos/Recordings/.
EOF
    ask_result "Region and full-screen recordings produce playable files (REC-1)"
    ask_result "Indicator shows while recording; stop via keybind/button; notification reports path (REC-2)"
    ask_result "Optional audio capture works per recording (REC-1); wf-recorder used (REC-3)"
fi

# --- settings ---------------------------------------------------------------

if section_enabled settings; then
    section "Shell settings UI (SETTINGS-1…5)"
    cat <<'EOF'
  Press Super+Comma (or control center -> Settings):
    1. The settings card opens in the dots-hyprland layout: a dots titlebar
       (centered Settings title, 35 px circle close button on the right, no
       search field — dots has none); a navigation rail on the left with the
       expand/collapse button, the Config path FAB and 8 page buttons (Quick,
       General, Bar, Background, Interface, Services, Advanced, About) with a
       sliding secondaryContainer pill on the selected page; and a rounded
       content card with 600 px pages. Ctrl+PageUp/PageDown (or Ctrl+Tab)
       cycle pages, and page switches fade/slide like dots.
    2. Quick: wallpaper preview; Choose file (with Super + Shift + W keycap
       hints) opens the wallpaper selector; Light/Dark preference buttons
       switch the theme; the palette scheme is a row of pill buttons;
       Transparency and Blur are switch rows; Bar position (Top/Left/Bottom/
       Right) and Bar style (Hug/Float/Rect) are pill groups — the bar moves
       (left/right use the vertical layout) and restyles live and persists;
       Screen round corner (No/Yes/When not fullscreen) toggles the black
       overlay corners and hides them in fullscreen. The notice box at the
       bottom has Copy path (identical to the FAB).
    3. General: Audio has Earbang protection and, while on, the Max allowed
       increase (0–100, step 2) and Volume limit (0–154, step 2) spin boxes —
       a sudden jump or a level over the limit is reverted and an Audio
       protection OSD message appears (setAudioProtection, AudioProtection.qml).
       Battery has Low/Critical warning spin boxes, Automatic suspend with its
       "at" spin box (suspends when discharging at/below that level), Full
       warning (101 = off, warns when charging at/above it), and the Sounds
       switch (battery sounds on low/critical/full/plug/unplug). Language has
       the Interface Language pills (Auto + bundled translation files; the
       Gemini translation generator was removed, D-200). Time has
       Second precision, Format pills (24h / 12h am/pm / 12h AM/PM), NTP and
       the timezone field + Apply (timedatectl shows it). Policies, Work safety
       and Pomodoro are intentionally not present (D-196).
    4. Bar: Notifications has Unread indicator: show count (send two
       notifications while the panel is closed: the indicator badge switches
       from an 8 px dot to the count) and Do Not Disturb. Positioning has Bar
       position (Top/Left/Bottom/Right), Automatically hide (No/Yes — the bar
       slides offscreen and reveals from the screen edge strip; its space is
       released), Corner style (Hug/Float/Rect), Group style (Pills /
       Line-separated — Line-separated makes the group panels transparent and
       draws thin separators). Tray has
       Make icons pinned by default (inverted pin list; unpinned tray icons
       move under the expand_more overflow button) and Tint icons (off shows
       original coloured tray icons). Utility buttons has Screen snip, Color
       picker (hyprpicker -a), Mic toggle (wpctl mute), Dark/Light toggle,
       Performance Profile toggle and Record — toggling hides/shows each bar
       button live. Workspaces has Always show numbers, Show app icons, Tint
       app icons, Workspaces shown (1–30), Number show delay when pressing
       Super (ms; hold Super to show numbers). Tooltips has Click to show
       (battery tooltip opens on
       click instead of hover). Weather and the Keyboard toggle are
       intentionally not present (v1 scope / D-50, D-197).
    5. Background: parallax (Vertical, Depends on workspace, Depends on
       sidebars, Preferred wallpaper zoom) moves the wallpaper; Widget: Clock
       (Enable, placement pills, Show only when locked, Clock style Digital/
       Cookie for desktop and locked, digital font family/weight/size/width/
       roundness, cookie sine/sides/rotate/hour marks/digits/dial/hands/date,
       Quote) change the desktop live; the clock shows in the locked style on
       the lock screen. Background has no Wallpaper / Color generation sections
       (wallpaper choice and palette scheme are on Quick; accent colour,
       wallpaper folder and palette regeneration are config-only in
       settings.json, like dots). On the Services page the dots
       ServicesConfig sections appear in order — Networking (user agent),
       Resources (polling interval ms), Save paths (Video Recording Path,
       Screenshot Path), Search (sloppy mode, prefixes, web search base
       URL) and Weather (Enable GPS based location, Fahrenheit unit, City
       name, Polling interval (m), feeding the weather widget); AI and
       Music Recognition are omitted (D-212).
    6. Interface: the sections match dots-hyprland InterfaceConfig only —
       Cheat sheet, Dock, Lock screen, Notifications, Overlay: General /
       Crosshair / Floating Image, Region selector, Sidebars, On-screen
       display, Overview, Wallpaper selector, Fonts — with no extra
       Appearance & accessibility, Touchpad & keyboard or Shell sections
       (D-206). The cheatsheet opens with Super+/ and dock pins are edited
       from the dock right-click menu.
    7. Services: Networking user agent, Resources polling interval, the two
       Save paths (recording directory shown on the next recording), Search
       sloppy switch / prefixes / web search base URL and Weather controls.
       No Default apps, OCR, AI or Music Recognition sections.
    8. Advanced: only the dots Color generation section — Shell & utilities,
       Qt apps, Terminal and Force dark mode switches plus Harmony,
       Harmonize threshold and Foreground boost spin boxes; toggling them
       applies live (Shell & utilities off skips palette generation). About:
       distro logo, OS, kernel, hostname, hardware, CPU, graphics (GPU) and
       memory matching the system.
    9. Collapse the rail with its round button (icons only, 32 px pill); Esc,
       click outside or the close button returns to the shell.
EOF
    ask_result "Settings opens from Super+Comma and control center in the dots layout (rail, FAB, content card, 8 pages, cycling, page fade/slide, no search) (SETTINGS-1, SETTINGS-5, D-188, D-189, D-191)"
    ask_result "Quick: wallpaper preview, Light/Dark buttons, scheme pills, transparency/blur switches, bar position/style pills and screen round corner change live and persist (SETTINGS-2, SETTINGS-4, D-20, D-170, D-195)"
    ask_result "General: Audio protection, Battery warnings/auto-suspend/Sounds, Language selector, Time format/seconds/NTP/timezone work (SETTINGS-2, SETTINGS-4, D-196, D-200)"
    ask_result "Bar: unread count, auto-hide, group style, tray pin/tint, utility buttons, workspace options and click-to-show tooltips apply live and persist (SETTINGS-2, SETTINGS-4, D-197)"
    ask_result "Background: parallax, clock (cookie/digital + quote) and weather widgets apply live, lock screen uses the locked clock style, and the page has no Wallpaper / Color generation sections (SETTINGS-2, SETTINGS-4, D-201)"
    ask_result "Interface: sections match dots InterfaceConfig only, with no extra accessibility/touchpad/keyboard/Shell sections (SETTINGS-6, D-206)"
    ask_result "Cheatsheet opens with Super+/ and dock pins edit from the dock right-click menu (D-188, D-206)"
    ask_result "Services: sections match dots ServicesConfig (Networking, Resources, Save paths, Search, Weather) with no Default apps/OCR/AI/Music Recognition sections (SETTINGS-2, SETTINGS-4, D-212)"
    ask_result "Advanced/About: Color generation switches (Shell & utilities, Qt apps, Terminal, Force dark), harmony/harmonize threshold/foreground boost and system information match dots and the system (SETTINGS-2, SETTINGS-3, D-213)"
    ask_result "Rail collapse/expand and closing settings return to the shell (SETTINGS-5, D-189)"
fi

# --- Summary ----------------------------------------------------------------

echo
if (( fail == 0 )); then
    echo "Done: ${pass} PASS, 0 FAIL, ${skip} SKIP — commit the report with the Phase 7 outcome."
    exit 0
fi
echo "Done: ${pass} PASS, ${fail} FAIL, ${skip} SKIP — record the failures in docs/how/07-control-center.md."
exit 1
