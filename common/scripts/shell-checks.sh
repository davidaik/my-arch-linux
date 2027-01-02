#!/usr/bin/env bash
# shell-checks.sh — Phase 6: Quickshell shell core checks (automated + guided)
#
# Decisions: D-07, D-09, D-20, D-26, D-28, D-35, D-37, D-71, D-112…D-117
# (Phase 6 HOW decisions).
#
# Run INSIDE a Hyprland session (with the shell running) as your normal user,
# from a checkout of the repo:
#   bash common/scripts/shell-checks.sh                 # all sections
#   bash common/scripts/shell-checks.sh bar launcher    # only these sections
#   bash common/scripts/shell-checks.sh --list          # section names
#
# Sections:
#   evidence       — automated: shell process, IPC state, notification daemon,
#                    bar layer surfaces, clipboard watchers, UPower
#   bar            — guided: bar modules, workspaces, anchors/popups, live state
#   launcher       — guided: LAUNCH-1…12
#   notifications  — guided: NOTIF-1…6 (popups, urgency, history, DND, fullscreen)
#   osd            — guided: OSD-1…3 with the hardware keys
#   overview       — guided: OV-1…4
#   cheatsheet     — guided: CHEAT-1…3
#   media          — guided: MEDIA-1…4
#   clipboard      — guided: CLIP-1…4
#   session        — guided: session screen (SESS-1, D-181, D-182)
#   fullscreen     — guided: BAR-14, NOTIF-6, D-71 (bar hides, popups suppressed, OSD stays)
#   interface      — guided: Settings → Interface parity (SETTINGS-6, D-205)
#
# Interactive: it runs commands, asks for what only a person can observe and
# offers to skip any check. Safe to re-run.
#
# Output is also saved to docs/reports/<date>-shell-checks.txt in the checkout,
# so the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ -t 0 ]] ||
    die "shell-checks.sh is interactive — run it in a terminal (stdin is not a TTY)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root)"
command -v hyprctl >/dev/null 2>&1 || die "hyprctl not found — install Phase 4 first: bash common/scripts/hyprland.sh"
hyprctl version >/dev/null 2>&1 ||
    die "no running Hyprland session — log in, then run this script in foot (Super+Return)"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE6_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    case " $* " in
        *" --list "*|*" --help "*|*" -h "*) : ;; # listing only — no report
        *)
            report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
            if mkdir -p "${report_dir}" 2>/dev/null; then
                suffix=""
                if (( $# > 0 )); then
                    suffix="-$(printf '%s-' "$@" | tr -c 'A-Za-z0-9' '-' | sed -e 's/--*/-/g' -e 's/-$//')"
                fi
                report_file="${report_dir}/$(date +%F)-shell-checks${suffix}.txt"
                commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
                set +e
                {
                    printf 'Phase 6 — shell core checks\n'
                    printf 'generated: %s\nscript: common/scripts/shell-checks.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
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

wait_enter() {
    local ans
    printf '  Press Enter when ready to continue… '
    read -r ans || true
}

usage() {
    printf 'usage: bash %s [section ...]\nsections: evidence bar launcher notifications osd overview cheatsheet media clipboard session fullscreen interface\nflags: --list  --help\n' \
        "${BASH_SOURCE[0]}"
}

# --- Section selection ------------------------------------------------------

SECTIONS=(evidence bar launcher notifications osd overview cheatsheet media clipboard session fullscreen interface)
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

run_cmd() { # run a command with a PASS/FAIL quick check
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        ok "${desc}"
    else
        bad "${desc}"
    fi
}

# --- evidence: automated checks ---------------------------------------------

if section_enabled evidence; then
    section "evidence (automated)"
    if pgrep -u "$(id -u)" -f 'quickshell -c shell' >/dev/null 2>&1; then
        ok "shell process running: quickshell -c shell"
    else
        bad "shell process running: quickshell -c shell"
        if [[ -s "${HOME}/.config/quickshell-state/shell.log" ]]; then
            note "last quickshell output (${HOME}/.config/quickshell-state/shell.log):"
            tail -n 12 "${HOME}/.config/quickshell-state/shell.log" | sed 's/^/      /'
        fi
    fi

    if qs -c shell ipc show >/dev/null 2>&1; then
        ok "shell IPC target reachable: qs -c shell ipc show"
    else
        bad "shell IPC target reachable: qs -c shell ipc show"
    fi

    state_text="$(qs -c shell ipc call shell state 2>/dev/null || true)"
    if [[ "${state_text}" == *"overlay="* ]]; then
        ok "shell IPC state: ${state_text}"
        if [[ "${state_text}" == *"overlay= "* && "${state_text}" == *"panel= "* ]]; then
            ok "no surface left open before the interactive checks"
        else
            note "a surface is open (${state_text}); qs -c shell ipc call shell close closes it"
        fi
    else
        bad "shell IPC state reachable (got '${state_text:-no reply}')"
    fi

    if busctl --user --no-pager call org.freedesktop.DBus /org/freedesktop/DBus \
        org.freedesktop.DBus NameHasOwner s org.freedesktop.Notifications 2>/dev/null | grep -q true; then
        ok "notification server owned (org.freedesktop.Notifications — NOTIF-1)"
    else
        bad "notification server owned (org.freedesktop.Notifications — NOTIF-1)"
    fi

    if command -v jq >/dev/null 2>&1; then
        mon_count="$(hyprctl monitors -j 2>/dev/null | jq 'length' 2>/dev/null || echo 0)"
        bar_count="$(hyprctl layers -j 2>/dev/null | jq '[.. | objects | select(.namespace? == "quickshell-bar")] | length' 2>/dev/null || echo 0)"
        if (( mon_count > 0 && bar_count >= mon_count )); then
            ok "bar layer surface per monitor (${bar_count}/${mon_count})"
        else
            bad "bar layer surface per monitor (${bar_count}/${mon_count})"
        fi
    fi

    pgrep -u "$(id -u)" -f 'wl-paste --type text --watch cliphist store' >/dev/null 2>&1 &&
        ok "cliphist text watcher running" || bad "cliphist text watcher running"
    pgrep -u "$(id -u)" -f 'wl-paste --type image --watch cliphist store' >/dev/null 2>&1 &&
        ok "cliphist image watcher running" || bad "cliphist image watcher running"

    systemctl is-active --quiet upower.service 2>/dev/null &&
        ok "upower.service active" || bad "upower.service active"
    if command -v playerctl >/dev/null 2>&1; then
        ok "playerctl available (MEDIA-2)"
    else
        bad "playerctl available (MEDIA-2)"
    fi
    if command -v cliphist >/dev/null 2>&1; then
        ok "cliphist available (CLIP)"
    else
        bad "cliphist available (CLIP)"
    fi
fi

# --- bar --------------------------------------------------------------------

if section_enabled bar; then
    section "bar (BAR-1…14, SHELL-3, SHELL-4, D-170, D-309)"
    cat <<'EOF'
  Observe on the internal display (and an external one if connected):
    1. Top bar: full-width 40 px surface with 23 px rounded bottom corners
       (hug default) and a subtle layer-0 background; it sits on every active
       monitor and tiled windows do not overlap it. In Settings → Shell &
       Hyprland switch Rect → Hug → Float → Islands: the bar geometry changes live and
       survives a shell restart. Islands has no bar background: every group is
       its own pill, also on the left and right edges (D-324). "Border"
       works with Float and Islands only (D-325). "Compact Islands" is listed
       below Style with Islands only: the pills shrink to the size of the Float
       groups and the title pill shows no app name (D-331).
    2. Left: the 29.5 px sparkle logo button (opens the launcher on hover/click)
       then the workspaces group: 26 px slots (22 px primary active pill,
       merged occupied pill, 18 px monochrome biggest-window app icon or a small
       dot — the icon comes from the app's desktop entry, so Telegram, Code,
       Chromium, Firefox, foot… show their real icon, not just a dot; D-179).
       Switching stretches the active pill towards the new slot; the hover
       highlight glides the same way; opening or closing a window grows or
       shrinks the occupied pill and fades the icon; holding Super fades in
       the numbers and shrinks the icons into the corner (D-332).
       Then the active window on two lines — app id (small, muted) and title,
       at most 400 px wide (longer titles end in "…"). The gap between the workspaces and the
       title stays the same, and the workspaces do not move, when the title
       changes (D-309).
    3. Centre: the clock group (17 px time • 15 px date). With unread
       notifications or DND on, a notification icon appears in its own group
       right of it; the clock does not move (D-312).
    4. Right, in this order (D-309): tray icons (20 px) with a bullet separator |
       network speed (D-347; hover it for the tooltip with both speeds
       and totals, D-348), CPU/RAM resource rings and media ring + "Title • Artist" (or "No
       media") | the status group: util buttons enabled in Settings → Bar
       (screenshot, recording, dark/light, power profile), the
       indicator cluster (muted volume/mic, keyboard layout, network,
       Bluetooth) and, rightmost, the 30 × 18
       battery bar.
    5. Click a workspace slot: that workspace becomes active; right-click opens
       the overview; the wheel cycles workspaces. Hover the bar edges for the
       scroll hint; the wheel changes brightness (left) and volume (right).
    6. Click anywhere in the status group except its util buttons (the
       indicators have no hover effect of their own): the control center opens
       on the right. Click the clock: the calendar and notifications panel
       opens below it (D-311). Inside the control center,
       Networks/Devices/Audio/History open the dedicated panels. Only one panel is open at a
       time; Esc / outside / the same button closes it; typing in the window
       below keeps focus (menus do not steal keyboard focus).
    7. Util buttons: screenshot region saves to ~/Pictures/Screenshots,
       recording toggles the recorder, dark/light switches the theme, the
       profile button cycles PPD (match powerprofilesctl get).
    8. Resource rings refresh about once per second; the battery bar matches
       `upower -d` / the power LED; charging shows a bolt; low battery turns the
       bar red.
    9. Tray icons appear live (start/quit a tray app) and clicking an icon opens its menu.
   10. Hover the battery bar: a tooltip appears next to the bar, centred on the
       indicator — "Battery" with the state, time to empty/full and the rate in
       W (while charging/discharging) and "Health" in percent (compare with
       upower -i; D-178). It grows and shrinks in place without moving
       sideways (D-344).
EOF
    ask_result "Bar layout, geometry and group order on every monitor (BAR-1…4, D-170, D-309)"
    ask_result "Workspace slots click-switch workspaces; right-click overview; wheel cycles (BAR-3)"
    ask_result "Occupied workspace slots show the app's real icon (Telegram, Code, Chromium, foot…), empty slots a dot (BAR-3, D-179)"
    ask_result "Hug/float/plain/islands bar styles switch live in Settings and persist (BAR-1, SETTINGS-4)"
    ask_result "Control center opens from the whole status group, the calendar and notifications panel from the clock (BAR-15, D-311); the control center's Networks/Devices/Audio/History entries open those panels; one panel at a time; Esc/outside closes without stealing focus (BAR-13, SHELL-2)"
    ask_result "Util buttons work; resource rings refresh ~1/s; battery bar/profile match UPower/PPD live; battery hover tooltip shows time, rate and health (BAR-6, BAR-11, SHELL-4, POWER-4, D-178)"
    ask_result "System tray shows live icons and clicking opens the item's menu (BAR-5)"
fi

# --- launcher ---------------------------------------------------------------

if section_enabled launcher; then
    section "launcher (LAUNCH-1…12)"
    cat <<'EOF'
  Press Super+Space and test, with the Shelf style (D-354):
    1. A search bar floats above a panel at the top centre of the active
       monitor; the search field is focused. The panel has mode buttons, recent
       apps on Material shapes, categories and all apps.
    2. With an empty field all installed applications are listed
       alphabetically, below a row of recent apps once one was started. Type
       letters: the best app is a large card with its actions, then come open
       windows, other apps and "Use the text". Rows have an icon, category and
       matched letters underlined; the selected row shows "Open".
    3. Up/Down changes the selection; Tab completes the first result into the
       field; Enter launches the selected app; a mouse click launches its row.
       The launcher closes after launching.
    4. Launch a Terminal=true application (if installed): it starts inside foot.
       An app with desktop actions shows up to four action buttons (tooltips)
       on its row.
    5. Search prefixes (dots LauncherSearch, D-212) switch the badge shape and
       symbol: `:` lists emojis as big-text rows (Copy), `;` searches clipboard
       history with the `#id` type label, image previews, a copied checkmark
       and Copy/Delete action buttons (Shift+Delete deletes the selected
       entry), `=2+2` or `2+2` shows the monospace qalc math result, `$` shows
       the command row (Run), `?` shows the web-search row (Search), `/` lists
       actions (dark, light, wallpaper, wipeclipboard, reload) and `>` filters
       applications only. Without a prefix the default command/math/web-search
       rows appear below apps. Enable "Use Levenshtein distance-based algorithm
       instead of fuzzy" in Settings → Services → Search and check typo results.
    6. The Google Lens button right of the field closes the launcher and opens
       the region selector in Search mode.
    7. Esc, clicking outside the widget, or launching closes the overlay. No
       file search.
    8. Arrow keys move between the recent apps and the list or grid; Page
       Up/Down, Home and End move through the list.
    9. Type the name of an open app: its windows come below the app, with the
       workspace; Enter on one switches to it. Running apps have a dot.
   10. Right-click an app, or press Menu or Shift+F10: pin, remove from recent
       apps, hide. Esc closes the menu first, then the launcher.
   11. Settings > Interface > App launcher: switch to Grid, change the number of
       recent apps, restore the hidden app, clear the history.
   12. Mode buttons switch between apps, windows, clipboard, emoji, math and
       command, and keep the typed text. Backspace leaves Windows.
   13. Categories filter the apps, by click and with Ctrl+Tab; empty ones are not
       shown. Typing searches all apps.
   14. Settings > Interface > App launcher > Style: both previews look like the
       launcher. Choose Stage: full screen, the text is the headline, and an open
       category shows its apps on large shapes. Repeat steps 3 and 7 to 13.
   15. Blur on (Settings > Quick): the bar and panel of Shelf and all of Stage
       are frosted, without a pale edge around them. "Blur everything behind"
       blurs the desktop around Shelf too. Also check Transparency at 100%, both
       Behind panels modes and Blur off: text stays readable.
EOF
    ask_result "Super+Space opens the launcher with search focus (LAUNCH-1/2, D-354)"
    ask_result "Typing fuzzy-filters; empty query is alphabetical; rows show icon + highlighted name, type label, verb and fallback (LAUNCH-2/4, D-221)"
    ask_result "Up/Down + Enter and mouse click launch; Tab completes; the overlay closes after launch (LAUNCH-3, D-221)"
    ask_result "Esc and clicking outside close the launcher (LAUNCH-1)"
    ask_result "A Terminal=true application starts inside foot; app action buttons show tooltips and run (LAUNCH-4, D-221)"
    ask_result "Prefixes work: : emojis, ; clipboard (preview + Copy/Delete + Shift+Delete), = math, $ command, ? web search, / actions, > apps; sloppy mode enables Levenshtein scoring (LAUNCH-5, D-212)"
    ask_result "Google Lens button opens the region selector in Search mode (D-221)"
    ask_result "Recent apps, list and grid, and the navigation keys work (LAUNCH-3/7, D-351)"
    ask_result "Open windows are found and switched to; running apps have a dot (LAUNCH-8, D-352)"
    ask_result "The app menu pins, removes and hides; Settings restores and clears (LAUNCH-10, D-353)"
    ask_result "Mode buttons and categories work, by mouse and keyboard (LAUNCH-11/12, D-354)"
    ask_result "Shelf and Stage look right in the light and dark theme; the previews match (LAUNCH-11, D-354)"
    ask_result "Launcher blur follows the blur and transparency settings (D-355)"
fi

# --- notifications ----------------------------------------------------------

if section_enabled notifications; then
    section "notifications (NOTIF-1…6)"
    cat <<'EOF'
  Run these while watching the active monitor:
    A.  notify-send "Hello" "Normal popup body"
    B.  notify-send -u critical "Critical" "Stays until dismissed"
    C.  notify-send -i dialog-information "App" "Click me"   (then click the popup)
    D.  notify-send -A yes=Reply -A no=Later "Actions" "Two buttons"
  Observe:
    1. A normal popup appears top-right on the active monitor: icon, app,
       time, title and body; it times out after a few seconds, but not under the pointer.
    2. The critical popup stays until you dismiss it; the whole card
       has the error colours and its icon the spiky urgency shape.
    3. Clicking a popup invokes its default action and dismisses it. Swiping it
       sideways or middle-clicking dismisses it; the chevron or a right-click
       expands it with action, copy and close buttons. Popup D shows Reply
       (filled) and Later without expanding. Popups never take keyboard focus.
    4. Press Super+N (or click the clock): a panel opens below the clock with the
       Calendar / To Do / Timer tabs on the left and notifications
       on the right, newest first with summary, body and time; dismiss one
       entry; use Clear all (empty state "You're all caught up"), then Undo
       clear within 5 s: the list returns. Clear all is dimmed on an empty list.
    5. In that panel turn on Do Not Disturb (bell button bottom left); repeat notify-send A: no
       popup appears, the notification is still in history, the bell shows the
       DND icon; turn DND off.
EOF
    ask_result "Normal popup appears with icon/summary/body/time and times out, not under the pointer (NOTIF-2, D-313)"
    ask_result "Critical popup stays until dismissed; urgency styling visible (NOTIF-2)"
    ask_result "Clicking a popup invokes the default action and dismisses; swipe and the expanded Close button dismiss; no focus stolen (NOTIF-2, D-313)"
    ask_result "Calendar left, notifications right: newest first with summary/body/time, individual dismiss, Clear all; history survives a shell restart (BAR-15, NOTIF-3, D-311, D-313)"
    ask_result "Popup actions are visible without expanding; Clear all can be undone for 5 s (NOTIF-3, NOTIF-5, D-314)"
    ask_result "DND suppresses popups while history still records; bell reflects DND (NOTIF-4)"
    ask_result "Only the shell owns org.freedesktop.Notifications (no dunst/mako/swaync — NOTIF-1)"
fi

# --- osd --------------------------------------------------------------------

if section_enabled osd; then
    section "osd (OSD-1…3, KEYS-3)"
    cat <<'EOF'
  Press the hardware/media keys (Fn as needed on the Dell):
    volume down / up, mute, microphone mute, brightness down / up.
  Observe:
    1. Each change shows the bottom-centre OSD on the active monitor with an
       icon, a level bar and a percentage.
    2. Repeated presses update the OSD in place and it disappears about 1.5 s
       after the last change.
    3. The value matches `wpctl get-volume @DEFAULT_AUDIO_SINK@`,
       `wpctl get-volume @DEFAULT_AUDIO_SOURCE@` (mic mute) and
       `brightnessctl get` / brightness percentage.
    4. The OSD never takes keyboard focus (typing in a window keeps working).
    5. With a fullscreen window the OSD still appears above it (checked again
       in the fullscreen section).
EOF
    ask_result "Volume up/down/mute show the bottom-centre OSD with icon, bar and % (OSD-1/2)"
    ask_result "Microphone mute shows the mic OSD (OSD-1)"
    ask_result "Brightness up/down show the brightness OSD (OSD-1)"
    ask_result "Repeated changes update in place and it hides ~1.5 s after the last change (OSD-2)"
    ask_result "OSD values match wpctl/brightnessctl and it never takes focus (OSD-2/3)"
fi

# --- overview ---------------------------------------------------------------

if section_enabled overview; then
    section "overview (OV-1…4)"
    cat <<'EOF'
  Open a couple of windows on different workspaces and an external monitor if
  available, then press Super+Tab:
    1. A centred overlay shows all workspaces as cards with rounded live
       window thumbnails in a grid; the current workspace and focused window
       are highlighted.
    2. Click a window thumbnail: it focuses that window (switching workspace
       if needed) and the overview closes. Re-open and click a workspace card:
       the workspace switches and the overview closes.
    3. Use arrows / Tab to move the selection and Enter to activate it; Esc or
       clicking outside closes without changing anything.
    4. Works across both monitors (workspaces from both appear; selecting one on
       the other monitor focuses it there).
EOF
    ask_result "Super+Tab shows workspaces with rounded live window thumbnails; current workspace/window highlighted (OV-1/2)"
    ask_result "Clicking a window focuses it (switching workspace); clicking a workspace switches to it; closes after selecting (OV-2/4)"
    ask_result "Arrows/Tab move the selection, Enter activates, Esc/outside closes (OV-3)"
    ask_result "Works with multiple monitors (OV-4)"
fi

# --- cheatsheet -------------------------------------------------------------

if section_enabled cheatsheet; then
    section "cheatsheet (CHEAT-1…3)"
    cat <<'EOF'
  Press Super+/ and compare with the live Hyprland config:
    1. The overlay lists the current keybindings grouped by category (shell,
       windows, workspaces, media, utilities) with the key combination and its
       description.
    2. The list matches `hyprctl binds -j` — no separately maintained duplicate
       (e.g. a bind you see in hyprctl appears with the same key and action).
    3. Typing filters by action or key; clearing shows everything again; Esc
       closes the overlay.
EOF
    ask_result "Super+/ lists all current keybinds grouped by category (CHEAT-1)"
    ask_result "Content matches hyprctl binds -j (CHEAT-2)"
    ask_result "Typing filters by action or key; Esc closes (CHEAT-3)"
fi

# --- media ------------------------------------------------------------------

if section_enabled media; then
    section "media (MEDIA-1…4, D-35)"
    cat <<'EOF'
  Start playback in an MPRIS-capable player (a browser tab / mpv / etc.), then:
    1. The bar media module shows album art (when available), title, artist and
       playback progress.
    2. The prev / play-pause / next controls change the player; the hardware
       media keys (play/pause, next, previous) control the same active player.
    3. Track changes and switching to another player update the bar live.
    4. Pause: the module stays. Press X on the control-center media card: the
       module disappears too; start playback again and it comes back.
    5. Close the player: the module disappears, the group shrinks to the
       resource rings and the shell does not crash.
EOF
    ask_result "Bar media module shows title, artist, album art and progress (MEDIA-1)"
    ask_result "Bar controls and hardware media keys play/pause/next/previous the active player (MEDIA-2)"
    ask_result "Track change / player switch updates live (MEDIA-3)"
    ask_result "Module stays while paused and hides when dismissed or without a player (MEDIA-3, MEDIA-4, D-310)"
fi

# --- clipboard --------------------------------------------------------------

if section_enabled clipboard; then
    section "clipboard history (CLIP-1…4)"
    cat <<'EOF'
  Copy a line of text (Ctrl+C in foot/a browser) and a screenshot image
  (Print), then:
    1. Press Super+V: the overlay lists the copied entries with a text preview
       for text and a thumbnail for images.
    2. Type in the filter field: only matching entries remain.
    3. Select a text entry: it is copied back to the clipboard (paste it in
       foot to verify). Select the image entry: paste it into an image app or
       `wl-paste --list-types` shows image/png.
    4. Delete one entry with its delete button; use Clear all.
    5. Copy something new, log out and back in (or restart the shell); the
       history still contains the entry (persists across sessions).
EOF
    ask_result "Super+V lists text previews and image thumbnails (CLIP-1)"
    ask_result "Selecting an entry copies it back to the clipboard (CLIP-2)"
    ask_result "Typing filters the history (CLIP-3)"
    ask_result "Individual delete and Clear all work (CLIP-2)"
    ask_result "History persists across sessions (cliphist db — CLIP-4)"
fi

# --- session ----------------------------------------------------------------

if section_enabled session; then
    section "session screen (SESS-1, D-181, D-182)"
    cat <<'EOF'
  Press Ctrl+Alt+Delete (or the control center power button, or run:
  qs -c shell ipc call shell toggle session):
    1. A full-screen overlay shows the "Session" title, the arrow-key hint and
       a 4-column grid of tiles: Lock, Sleep, Logout, Task Manager, Shutdown,
       Reboot and Reboot to firmware. (Hibernate only appears when a real
       swap partition exists — this machine is zram-only, D-32.)
    2. Arrow keys move the highlight: the focused tile becomes a circle in the
       primary colour and its name appears in the subtitle pill under the
       grid; hovering a tile shows its name too.
    3. Lock, Sleep and Task Manager act immediately (Task Manager opens btop in
       foot); Hibernate too when it is shown. Log out, Shut down, Reboot and
       Reboot to firmware first show a confirmation dialog
       (D-335): an icon badge, the question, "Unsaved work will be lost" and two
       equally wide buttons, Cancel on the left. The grid stays visible behind
       it. Cancel has a focus ring initially (Left/Right/Tab switch, Enter
       activates, Esc or clicking outside the card cancels back to the grid,
       not out of the overlay). Confirming Log out returns to the greeter,
       Shutdown / Reboot / Reboot to firmware act directly. (Skip the actions
       you do not want to test now.)
    4. Esc or clicking anywhere outside the tiles closes the overlay without
       acting.
    5. While a pacman/yay/paru process or /var/lib/pacman/db.lck exists, the
       screen shows "Your package manager is running"; while curl/wget/yt-dlp
       runs or ~/Downloads has a .part/.crdownload file it shows the download
       warning — both as error-container pills below the subtitle.
    6. The control center (Super+C) has no session card; its power button opens
       this same screen (D-182).
EOF
    ask_result "Ctrl+Alt+Delete (or the control center power button) opens the full-screen session screen with the 4-column tile grid (SESS-1, D-182)"
    ask_result "Arrow keys move the highlight, Enter runs the focused action, subtitle follows focus/hover (SESS-1)"
    ask_result "Lock, Sleep, Task Manager (btop in foot) work; Hibernate hidden without swap (D-32, D-181)"
    ask_result "Log out / Shut down / Reboot / Reboot to firmware ask first in the confirmation dialog; Cancel focused, Left/Right switch, Esc/outside cancels to the grid (D-182)"
    ask_result "Esc or clicking anywhere closes the overlay without acting (SESS-1)"
    ask_result "Package-manager and download warnings appear in error colour when active (D-181)"
fi

# --- fullscreen -------------------------------------------------------------

if section_enabled fullscreen; then
    section "fullscreen behaviour (BAR-14, NOTIF-6, D-71)"
    cat <<'EOF'
  Open a window on the internal display and press Super+F to make it fullscreen:
    1. The bar on that monitor disappears and the window takes the full screen;
       the other monitor's bar (if any) stays.
    2. While fullscreen, run:  notify-send "Fullscreen" "Should not pop up"
       — no popup appears, but the notification is in the history (bell badge /
       Super+N).
    3. Press the volume/brightness keys: the OSD still appears above the
       fullscreen window.
    4. Leave fullscreen (Super+F): the bar returns and new notifications pop up
       again.
EOF
    ask_result "Bar hides on the fullscreen monitor and returns when fullscreen ends (BAR-14, D-71)"
    ask_result "New notifications during fullscreen produce no popup but are recorded in history (NOTIF-6, D-71)"
    ask_result "OSD still appears above the fullscreen window (OSD-3, D-71)"
    ask_result "Popups resume after leaving fullscreen (NOTIF-6)"
fi

# --- interface --------------------------------------------------------------

if section_enabled interface; then
    section "Settings Interface tab parity (SETTINGS-6, D-205)"
    cat <<'EOF'
  Open the Settings window (Super+Comma), Interface tab, then check:
    Cheat sheet: pick another Super key symbol, toggle macOS/fn/mouse symbols
    and Split buttons, then open the cheatsheet (Super+/) — keycaps follow.
    Dock: Enable toggles the dock, Hover to reveal off hides the edge reveal
    (empty-workspace only), Pinned on startup keeps it shown, Tint app icons
    desaturates/tints the icons.
    Lock screen: Use Hyprlock uses hyprlock (lock.sh/Lock.qml), Launch on
    startup locks on a new Hyprland instance, Require password to power/restart
    (default off) makes power/reboot ask, Also unlock keyring unlocks the login
    collection, Center clock / Show "Locked" text / varying password shapes /
    blur and extra zoom apply to the lock surface.
    Notifications: Timeout controls the default popup timeout; Force specific
    monitor + name moves popups to that screen.
    Overlay: Super+G opens the widget overlay; the crosshair (Valorant code, also
    via Open editor) and floating image (source URL, wheel scale) can be toggled
    and pinned; opening zoom and darken screen follow the switches.
    Region selector: Print / Super+Shift+S open the selector; target hints for
    windows/layers/content, aim lines, circle mode/stroke/padding, copy/edit
    (satty or swappy), Super+Shift+X OCR, Super+Shift+A Google Lens, and
    Super+Shift+R / Super+Alt+R recording follow the settings and save path.
    Sidebars: Super+A / left corners open the left sidebar with the
    Intelligence (AI Chat) tab when General → Policies → AI is Yes/Local only
    and the Translator tab when enabled; right corners/control centre quick
    toggles follow style, columns and the configured list; Edit quick toggles
    (Android style only) shows the edit button in the system row: LMB on a
    toggle removes it, LMB on an unused toggle adds it (below the divider),
    RMB/press-and-hold switches 1×/2×, scrolling swaps its position, and the
    list persists after reopening the sidebar and shell; hovering an unexpanded
    (icon-only) toggle in edit mode shows its tooltip (e.g. "Dark Mode",
    "Audio output | Right-click for volume mixer & device selector") while
    expanded toggles (name + status shown) get none and normal mode shows no
    tooltips; sliders obey
    Enable/Brightness/Volume/Mic; corner open follows all switches/sizes/
    fullscreen skip and scrolls values with the OSD.
    AI chat: General → Policies → AI = No hides the Intelligence tab; Yes shows
    Gemini Helium, GPT-6.2 Sol and DeepSeek Flash/V4 Pro plus the OpenRouter
    custom model;
    /key YOUR_API_KEY stores the key in the login keyring; /model picks a model;
    /temp, /tool, /prompt (load a template), /save, /load and /test work; send a
    message and check streaming markdown/code/think rendering (code line numbers,
    think expand button/animation, loading spinner), the Approve/Reject prompt
    for a run_shell_command request, and the status pill key/temperature/token
    tooltips (the temperature item shows "auto" / provider default for the
    built-in online models and the /temp value for Ollama/custom models); scroll the history for the edge fades and Scroll to Bottom button;
    type /model for description box + suggestion chips (↑/↓/Tab); the "/" and
    /clear command chips; attach a copied image/file (cliphist) and check the
    type icon + image preview; edit a message and save with Ctrl+S; a link closes
    the sidebar; Settings → Services → AI system prompt persists; a response
    while the sidebar is closed shows a ping dot on the bar logo. With Local only
    online models are rejected but local Ollama models are listed if installed.
    Left sidebar toolbar switches tabs with the wheel / Ctrl+PageUp/PageDown and
    keeps each tab's state.
    On-screen display: timeout changes OSD duration.
    Overview: Super+Tab obeys Enable, Center icons, Scale, Columns, order
    left/right and bottom-up (layout is approximate). Hover the (i) next to the
    Overview heading: the tooltip names the live overview keybind (change it in
    keybinds.lua, reload Hyprland, reopen Settings and check it follows).
    Wallpaper selector: Use system file picker opens the native file dialog.
    Fonts: change a family and confirm the shell reloads with the new font.
EOF
    ask_result "Interface tab shows every dots section and our existing sections (SETTINGS-6, D-205)"
    ask_result "Cheat sheet symbols, split buttons and font sizes apply live (D-205)"
    ask_result "Dock enable/hover/pinned/tint work (D-205)"
    ask_result "Lock screen settings apply (hyprlock, startup, power password, keyring, clock/Locked/shapes/blur/zoom; D-205)"
    ask_result "Notification timeout and force monitor work (D-205)"
    ask_result "Overlay opens with Super+G and crosshair/floating image settings apply (D-205)"
    ask_result "Region selector supports hints/aim lines/circle/copy/edit/OCR/Lens/record with settings (D-205)"
    ask_result "Left sidebar AI Chat/Translator tabs, quick toggle style/columns/list, slider switches and corner open work (D-205, D-215)"
    ask_result "Control center Edit quick toggles: LMB enable/disable, RMB/hold size, wheel swap, unused toggles and persistence (D-222)"
    ask_result "Quick-toggle tooltips appear only while edit mode is on and only on unexpanded icons; normal hovering shows none (D-223)"
    ask_result "AI chat models, keyring API key, slash commands, markdown/code/think rendering and Services AI prompt work (D-215)"
    ask_result "OSD timeout, overview layout settings and wallpaper system picker work (D-205)"
    ask_result "Font family change reloads the shell with the new fonts (D-205)"
fi

# --- Summary ----------------------------------------------------------------

echo
if (( fail == 0 )); then
    echo "Done: ${pass} PASS, 0 FAIL, ${skip} SKIP — commit the report with the Phase 6 outcome."
    exit 0
fi
echo "Done: ${pass} PASS, ${fail} FAIL, ${skip} SKIP — record the failures in docs/how/06-shell-core.md."
exit 1
