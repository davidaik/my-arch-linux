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
    auto "KDE/Konsole/qt*ct outputs removed with the KDE stack (D-248, FILES-64)" \
        bash -c "! test -e '${HOME}/.config/kdeglobals' && ! test -e '${HOME}/.config/qt6ct/qt6ct.conf' && ! test -e '${HOME}/.local/share/konsole/MaterialYou.colorscheme'"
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
    if [[ ! -e "${HOME}/.config/qt6ct/qt6ct.conf" && ! -e "${HOME}/.config/kdeglobals" ]]; then
        ok "KDE/Qt theming outputs removed (D-248, FILES-64)"
    else
        bad "KDE/Qt theming outputs removed (run: bash common/scripts/files.sh)"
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
  Click the status group at the right end of the bar (not its util buttons),
  or press Super+C:
    1. The control center opens as the dots-hyprland right sidebar: a surface
       on the right edge, only as tall as its content (D-311) (5 px margins, 19 px radius, frosted blur);
       Esc or a click outside closes it (D-172).
    2. System row: uptime pill (dots format "Up 1h, 37m") and the reload,
       settings and power buttons (power opens the full-screen session screen —
       Ctrl+Alt+Delete does the same, SESS-1, D-181/D-182).
    3. Quick toggles (dots Android-style grid): Wi-Fi on/off, Bluetooth on/off,
       Do Not Disturb, dark/light theme, audio mute, Wallpaper (opens the
       selector), History and the power profile chips (Saver /
       Balanced / Performance — the bar's profile button follows). Wi-Fi,
       Bluetooth and Audio are split buttons: the icon part toggles, the text
       part with the arrow opens that dedicated panel (only one panel is open
       at a time). Pressed buttons change shape. The pencil button opens the
       toggle editor: a hint line explains the gestures and the panel
       grows to show the unused toggles (D-308, D-311).
    4. Sliders (40 px track, icon at the start, D-308): output volume, microphone and brightness;
       clicking the volume/mic icon inside the track toggles mute. The volume
       keys move the output slider and show the OSD; dragging changes the value
       (check wpctl/brightnessctl).
    5. No calendar, To Do, Timer or notification list: they are in the panel
       of the bar clock (D-311).
       Media card (D-308): start playback, then pause — the card stays. Its X
       hides it, also across the reload button; it returns when playback
       starts again from any player. Hiding does not stop playback.
    6. No battery card: battery details are not in the control center — they
       are the hover tooltip on the bar's battery indicator (hover the bar
       battery; dots BatteryPopup, D-178).
    7. Click the bar clock: its panel has Calendar / To Do / Timer tabs on the
       left (D-311). To Do: + FAB adds a task (type it, Enter adds), check/delete
       act on rows, Unfinished/Done tabs. Timer: Pomodoro (start/pause/reset,
       25/5/15 min cycles) and Stopwatch (start/lap/reset). Calendar: month
       arrows (also clicked quickly), Today button in other months, today
       highlighted (D-317). The selected tab survives a shell restart.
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
       Reboot to firmware) ask first in a dialog (D-335) — Cancel has focus
       initially, Left/Right switch, Enter confirms, Esc or clicking outside
       the card cancels back to the grid; Lock, Sleep and Task Manager act
       immediately.
EOF
    ask_result "Control center opens as the right sidebar and closes on Esc / outside click (CC-1, D-172)"
    ask_result "Quick toggles work and reflect state live incl. power profiles; Wi-Fi/Bluetooth/Audio text opens their panel (CC-2)"
    ask_result "Sliders: volume/mic (icon toggles mute) and brightness work (CC-3)"
    ask_result "No battery card in the control center; battery details are the bar indicator tooltip (CC-4, D-178)"
    ask_result "Control center fits its content; no calendar, To Do, Timer or notifications in it (CC-1, CC-5, D-311)"
    ask_result "Media card stays while paused; X hides it until playback starts again (MEDIA-4, D-308)"
    ask_result "Clock panel: Calendar / To Do / Timer tabs, tasks add/toggle/delete and timers run (D-227, D-311)"
    ask_result "New toggles work: Keep awake, Night Light, Game mode, Anti-flashbang, Virtual Keyboard (D-227)"
    ask_result "Eye protection dialog: Enable now / Automatic / Intensity / anti-flashbang / Brightness / Gamma (D-227)"
    ask_result "Power button opens the full-screen session screen; no session card remains in the sidebar (CC-6, SESS-1, D-182)"
fi

# --- wifi -------------------------------------------------------------------

if section_enabled wifi; then
    section "Wi-Fi menu (WIFI-1…6)"
    cat <<'EOF'
  Click the Wi-Fi button in the bar (or open the Wi-Fi toggle state):
    1. The header shows "Connected", "Not connected" or "Off"; the connected
       network is a card with its name, security and signal. The switch toggles the radio (compare with nmcli radio wifi).
    2. Saved and available networks are listed below it with name, signal and
       security, each group sorted by signal.
       Leave the panel open a few seconds — new networks appear (rescan).
    3. Connect to an open or saved network: click it. For a secured new
       network its row opens with a password prompt (Connect / Cancel /
       show password). Enter a wrong password first: an inline error appears
       and you can retry; then the right password connects. The bar icon
       updates.
    4. The card has Disconnect and Forget buttons; the arrow of a saved
       network opens Connect and Forget.
    5. Plug in an Ethernet cable (or note an existing link): an Ethernet
       row appears.
    6. Turn Wi-Fi off: the panel shows "Wi-Fi is off" inline and stays
       responsive.
EOF
    ask_result "State and radio switch work (WIFI-1)"
    ask_result "Networks listed, current marked, sorted, rescans while open (WIFI-2)"
    ask_result "Password prompt connects; wrong password shows inline error and retry works (WIFI-3)"
    ask_result "Disconnect current network and forget saved network work (WIFI-4)"
    ask_result "The gear opens Settings > Connections; a public network has Open login page (WIFI-7, WIFI-8)"
    ask_result "Ethernet status shown when a cable is connected (WIFI-5)"
    ask_result "Errors/no-adapter/radio-off states shown inline, panel never crashes (WIFI-6)"
fi

# --- display ----------------------------------------------------------------

if section_enabled display; then
    section "Display settings (DISP-1…5)"
    cat <<'EOF'
  Connect an external monitor, then open Settings (Super+Comma) -> Display:
    1. Both outputs are listed with recognisable names (Built-in Display vs
       external) and enabled state.
    2. Change resolution/refresh and scale for the external output; disable the
       external output, then enable it again. The switch of the
       only enabled output must be greyed out.
    3. Under Arrangement, drag the external output to the left, right, top and
       bottom of the laptop: an outline shows where it lands, and the pointer
       crosses between the screens there. Change its scale: no gap or overlap
       is left. Choose a display under Mirror, then set it to Off again.
    4. The Built-in Display group has a brightness slider; external outputs have no
       brightness slider.
    5. Changes apply immediately. Reboot (or log out/in): the arrangement,
       resolution and scale are still applied (monitors.json + session-apply.sh).
    6. Attach a monitor never configured before: it gets the default rule
       (right of the laptop, native mode, scale 1) until changed.
EOF
    ask_result "Outputs listed with recognisable names and enabled marks (DISP-1)"
    ask_result "Enable/disable with last-output guard; mode and scale selection work (DISP-2)"
    ask_result "Arrangement by dragging and mirror work (DISP-3, D-329)"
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
    2. Connected devices are cards with battery, Disconnect and Forget; a click
       on a paired device connects it, its arrow opens Connect and Forget; the
       bar icon follows. Connecting to a device that is off shows an error.
    3. The panel scans when it opens (Scan / Stop button); put a device in pairing mode; it appears
       under Available devices. Click Pair (the row shows Pairing…), then
       the device is paired and connects. Failure feedback appears inline.
    4. Turn the adapter off: the panel shows "Bluetooth is turned off" inline
       and stays responsive.
EOF
    ask_result "Adapter state shown and on/off switch works (BT-1)"
    ask_result "Paired devices connect, disconnect and can be forgotten, with live state (BT-2)"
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
       GTK apps (Chrome) follow live (portal color-scheme, adw-gtk3 /
       adw-gtk3-dark, generated GTK3/4 CSS).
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
       (kitty-theme.conf) uses the same palette. The KDE/Konsole/qt*ct outputs
       were removed with Dolphin (D-248/FILES-64).
EOF
    ask_result "Thumbnail grid shows wallpapers, current marked, selection sets wallpaper (THEME-1)"
    ask_result "Changing wallpaper regenerates dark/light palette and updates surfaces live (THEME-2)"
    ask_result "Dark/light toggle switches surfaces and GTK apps live (THEME-3)"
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
    1. A Material 3 Expressive window opens (D-316): title row with a menu
       button, the search field and a close button; eleven pages on the left
       (Quick, General, Display, Connections, Bar, Background, Lock Screen, Interface,
       Services, Advanced, About);
       joined rows in rounded groups. Ctrl+PageUp/PageDown or Ctrl+Tab switch
       pages. The menu button collapses the navigation to icons above labels.
    2. Search: press Ctrl+F and type "blur". The rows of all pages that match
       appear as working controls under "Page > Group" links, the pages show
       how many they have, and the link opens the page at that group. Esc
       clears the search; a second Esc closes the window. "printer" shows the
       "Nothing matches" card.
    3. Quick: Change wallpaper opens the selector (also Super+Shift+W); Light
       and Dark switch the theme; the color scheme swatches show the colors of
       each scheme for this wallpaper and change after a new wallpaper;
       Transparency, Blur, bar position, bar style and rounded corners apply
       live, and the small screen shows the same bar. Behind panels switches
       between blurred wallpaper and blurred windows behind an open panel, and
       is disabled while Transparency or Blur is off (D-319). With Automatic
       transparency amount off, the slider changes the panels live, up to
       100%; with it on, the slider shows the automatic amount (D-320).
       Blur amount changes the blur of all panels shortly after moving (D-322).
    4. General: Earbang protection enables its two limits (a sudden jump or a
       level over the limit is reverted with a message); battery warnings,
       Automatic suspend and its level, Full warning (101% = off) and Sounds;
       language, AI (No/Yes/Local only), time format, seconds, NTP and the time
       zone with Apply (timedatectl shows it).
    5. Bar: groups as pills or line-separated, Automatically hide, the utility
       button tiles, workspace options, unread count, Do Not Disturb, tray and
       tooltip options apply live (D-197).
    6. Background: the clock preview and the desktop follow the settings;
       the Cookie clock and Digital clock groups appear only for a style in
       use; quote, weather and parallax work; the lock screen uses the locked
       style (D-201).
    7. Interface: eleven groups open and close: Settings window (first, D-323),
       App launcher (D-351…D-353),
       Cheat sheet, Dock, Popups and on-screen display, Overlay,
       Region selector, Sidebars, Overview, Wallpaper selector, Fonts (D-205).
       The cheat sheet opens with Super+/ and dock pins are edited from the dock
       right-click menu. Settings window > Window mode: Tiling tiles this window
       at once, Floating centres it at the default size; the choice still
       applies after reopening Settings (D-323).
    8. Services: AI system prompt, search matching and prefixes, weather, save
       paths, polling interval and user agent (D-212, D-215). Advanced: color
       generation switches and the three terminal color sliders (D-213). About:
       the system information is right.
    9. Connections (D-341): the connection values are right and can be copied;
       an opened saved network takes a custom DNS server with Apply and
       reconnects; a wrong one (192.0.2.1) is undone after about half a minute
       with a message; Forget asks first; a hidden network can be joined; a
       Bluetooth device can be renamed.
   10. "Config file" opens settings.json; the copy button beside it copies the
       path and shows a message. The close button quits the window.
EOF
    ask_result "Settings opens from Super+Comma and the control center; navigation, page keys and collapsing work (SETTINGS-1, SETTINGS-5, D-316)"
    ask_result "Search finds rows on all pages, links open the right group, Ctrl+F and Esc work (SETTINGS-1, D-316)"
    ask_result "Quick: wallpaper, Light/Dark, scheme swatches, transparency/blur, behind panels, bar position/style and corners change live and persist (SETTINGS-2, SETTINGS-4, D-20, D-195, D-316)"
    ask_result "General: audio protection, battery, language, AI and time settings work (SETTINGS-2, SETTINGS-4, D-196, D-215)"
    ask_result "Bar: layout, utility buttons, workspaces, notifications, tray and tooltips apply live and persist (SETTINGS-2, SETTINGS-4, D-197)"
    ask_result "Background: clock, quote, weather and parallax apply live; preview and lock screen match (SETTINGS-2, SETTINGS-4, D-201)"
    ask_result "Interface: the eleven groups open and close, and their settings apply (SETTINGS-6, D-205)"
    ask_result "Settings window mode Tiling/Floating applies live and on reopen (SETTINGS-5, D-323)"
    ask_result "Cheatsheet opens with Super+/ and dock pins edit from the dock right-click menu (D-188, D-206)"
    ask_result "Services, Advanced and About work and show the right values (SETTINGS-2, SETTINGS-3, D-212, D-213)"
    ask_result "Config file, copy path and close work (SETTINGS-5, D-316)"
fi

# --- Summary ----------------------------------------------------------------

echo
if (( fail == 0 )); then
    echo "Done: ${pass} PASS, 0 FAIL, ${skip} SKIP — commit the report with the Phase 7 outcome."
    exit 0
fi
echo "Done: ${pass} PASS, ${fail} FAIL, ${skip} SKIP — record the failures in docs/how/07-control-center.md."
exit 1
