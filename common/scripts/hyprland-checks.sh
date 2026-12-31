#!/usr/bin/env bash
# hyprland-checks.sh — Phase 4: interactive Hyprland session checks
#
# Decisions: D-03 (external right), D-12/D-41/D-65 (input), D-42/D-51/D-52/D-53
# (screenshots), D-44/D-73/D-93 (keybinds), D-66/D-67 (monitors), D-75 (app
# theming), D-83/D-84/D-86 (session services), D-100 (layout), D-241 (starship
# prompt).
#
# Run INSIDE the Hyprland session as your normal user, from a checkout of the repo:
#   bash common/scripts/hyprland-checks.sh                        # all sections
#   bash common/scripts/hyprland-checks.sh input windows          # only these sections
#   bash common/scripts/hyprland-checks.sh --only float,volume    # only these tests
#   bash common/scripts/hyprland-checks.sh --list                 # section names
#   bash common/scripts/hyprland-checks.sh --list-tests           # test names
#
# Sections: monitors, windows, screenshots, clipboard, polkit, media, input,
# appearance. Tests inside sections: tiling, float, keys (windows); touch,
# volume, brightness (input). With no arguments every section runs; with section
# names only those run; with --only only the named tests run (in their sections).
#
# Walks through the Phase 4 acceptance checks that verify-hyprland.sh cannot do
# by itself: window tiling/floating, external monitor hotplug, the screenshot
# keybinds, polkit and portal dialogs, USB auto-mount, touch/touchpad and the
# hardware keys.
#
# Interactive: it runs commands, asks for what only a person can do (plug a
# monitor or USB drive, press a keybind) and offers to skip any check. Safe to
# re-run.
#
# Output is also saved to docs/reports/<date>-hyprland-checks.txt in the checkout,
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
    die "hyprland-checks.sh is interactive — run it in a terminal (stdin is not a TTY)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root)"
command -v hyprctl >/dev/null 2>&1 || die "hyprctl not found — install Phase 4 first: bash common/scripts/hyprland.sh"
hyprctl version >/dev/null 2>&1 ||
    die "no running Hyprland session — start it from the TTY with: start-hyprland, then run this script in a terminal inside the session"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE4_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    case " $* " in
        *" --list "*|*" --list-tests "*|*" --help "*|*" -h "*) : ;; # listing only — no report
        *)
            report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
            if mkdir -p "${report_dir}" 2>/dev/null; then
                # With arguments the report gets a suffix, so a partial
                # re-run does not overwrite the full report of the same day.
                suffix=""
                if (( $# > 0 )); then
                    suffix="-$(printf '%s-' "$@" | tr -c 'A-Za-z0-9' '-' | sed -e 's/--*/-/g' -e 's/-$//')"
                fi
                report_file="${report_dir}/$(date +%F)-hyprland-checks${suffix}.txt"
                commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
                set +e
                {
                    printf 'Phase 4 — interactive Hyprland session checks\n'
                    printf 'generated: %s\nscript: common/scripts/hyprland-checks.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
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

ask_yn() { # $1 = question; default no; returns 0 yes, 1 no/EOF
    local ans
    while true; do
        printf '%s [y/N]: ' "$1"
        if ! read -r ans; then
            printf '\n'
            return 1
        fi
        case "${ans,,}" in
            y|yes) return 0 ;;
            n|no|"") return 1 ;;
            *) printf '  please answer y or n\n' ;;
        esac
    done
}

ask_result() { # $1 = description of what the user observed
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

pause() { # $1 = prompt text
    printf '  %s — press Enter when done: ' "$1"
    read -r _ || true
}

# --- Section selection ------------------------------------------------------
# No arguments: run every section. With arguments: run only the named sections.

SECTIONS=(monitors windows screenshots clipboard polkit media input appearance)
TESTS=(tiling float keys touch volume brightness)
selected_sections=()
only_tests=()

usage() {
    printf 'usage: bash %s [section ...] [--only test[,test...]]\nsections: %s\ntests: %s\n' \
        "${BASH_SOURCE[0]}" "${SECTIONS[*]}" "${TESTS[*]}"
}

while (( $# > 0 )); do
    case "$1" in
        --list)
            printf '%s\n' "${SECTIONS[@]}"
            exit 0
            ;;
        --list-tests)
            printf '%s\n' "${TESTS[@]}"
            exit 0
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        --only)
            [[ $# -ge 2 ]] || die "--only needs a comma-separated test list — tests: ${TESTS[*]}"
            arg_list="$2"
            shift 2
            IFS=, read -ra add <<< "${arg_list}"
            for t in "${add[@]}"; do
                known=0
                for s in "${TESTS[@]}"; do
                    [[ "${s}" == "${t}" ]] && known=1
                done
                (( known == 1 )) || die "unknown test '${t}' — tests: ${TESTS[*]} (see --list-tests)"
                only_tests+=("${t}")
            done
            ;;
        --only=*)
            arg_list="${1#--only=}"
            shift
            IFS=, read -ra add <<< "${arg_list}"
            for t in "${add[@]}"; do
                known=0
                for s in "${TESTS[@]}"; do
                    [[ "${s}" == "${t}" ]] && known=1
                done
                (( known == 1 )) || die "unknown test '${t}' — tests: ${TESTS[*]} (see --list-tests)"
                only_tests+=("${t}")
            done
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

test_section() { # $1 = test id; prints the section it lives in
    case "$1" in
        tiling|float|keys) printf 'windows' ;;
        touch|volume|brightness) printf 'input' ;;
    esac
}

section_enabled() { # $1 = section id; true when this section should run
    local id="$1" s t
    if (( ${#selected_sections[@]} > 0 )); then
        local hit=0
        for s in "${selected_sections[@]}"; do
            [[ "${s}" == "${id}" ]] && hit=1
        done
        (( hit == 1 )) || return 1
    fi
    (( ${#only_tests[@]} == 0 )) && return 0
    for t in "${only_tests[@]}"; do
        [[ "$(test_section "${t}")" == "${id}" ]] && return 0
    done
    return 1
}

run_test() { # $1 = test id; true unless --only named other tests
    local id="$1" t
    (( ${#only_tests[@]} == 0 )) && return 0
    for t in "${only_tests[@]}"; do
        [[ "${t}" == "${id}" ]] && return 0
    done
    note "test skipped (not selected): ${id}"
    return 1
}

# --- Prerequisites: tools ---------------------------------------------------

for tool in hyprctl jq grim slurp wl-copy wl-paste brightnessctl wpctl; do
    command -v "${tool}" >/dev/null 2>&1 ||
        die "${tool} is missing — run: bash common/scripts/hyprland.sh"
done

echo "Phase 4 — interactive Hyprland session checks"
(( ${#selected_sections[@]} > 0 )) &&
    echo "Running sections: ${selected_sections[*]}"
(( ${#only_tests[@]} > 0 )) &&
    echo "Running tests: ${only_tests[*]}"
echo

if section_enabled monitors; then
# --- Session and monitors (SESSION-1, SESSION-3) ----------------------------

section "Session and monitors (SESSION-1, SESSION-3, D-03, D-66, D-67)"

echo "  $(hyprctl version 2>/dev/null | head -n 1)"
ok "Hyprland session is running and reachable via hyprctl (SESSION-1)"

monitors_json="$(hyprctl -j monitors 2>/dev/null || true)"
edp="$(jq -r '.[] | select(.name == "eDP-1") | "\(.width)x\(.height)@\(.refreshRate | round) scale \(.scale) at \(.x),\(.y)"' <<<"${monitors_json}" 2>/dev/null || true)"
if [[ "${edp}" == "1920x1080@60 scale 1 at 0,0" ]]; then
    ok "internal display eDP-1 1920x1080@60 scale 1 at 0,0 (D-66)"
else
    bad "internal display eDP-1 1920x1080@60 scale 1 at 0,0 (got '${edp:-not found}')"
fi

if ask_yn "Test external monitor hotplug now? (have an external monitor ready)"; then
    pause "Plug in the external monitor (HDMI-A-1, DP-1 or HDMI-A-2) and wait a few seconds"
    monitors_json="$(hyprctl -j monitors 2>/dev/null || true)"
    ext="$(jq -r --argjson edp_x "$(jq -r '.[] | select(.name == "eDP-1") | .x' <<<"${monitors_json}" 2>/dev/null || echo 0)" \
        '.[] | select(.name != "eDP-1") | "\(.name) at \(.x),\(.y) (\(.width)x\(.height))"' <<<"${monitors_json}" 2>/dev/null || true)"
    ext_right="$(jq -r --argjson edp_w "$(jq -r '.[] | select(.name == "eDP-1") | .width' <<<"${monitors_json}" 2>/dev/null || echo 1920)" \
        '.[] | select(.name != "eDP-1" and .x >= $edp_w) | .name' <<<"${monitors_json}" 2>/dev/null || true)"
    echo "  Detected: ${ext//$'\n'/; }"
    if [[ -n "${ext_right}" ]]; then
        ok "external monitor extends the desktop to the right without manual steps (${ext_right//$'\n'/, }) (SESSION-3, D-03)"
    else
        bad "external monitor appears to the right of eDP-1 (SESSION-3, D-03)"
    fi
    ask_result "the external monitor shows the desktop to the right of the laptop (workspaces can be used on it)"

    pause "Unplug the external monitor and wait a few seconds"
    count="$(hyprctl -j monitors 2>/dev/null | jq 'length' 2>/dev/null || echo 0)"
    if [[ "${count}" == "1" ]]; then
        ok "unplugging returns to the laptop display only (SESSION-3)"
    else
        bad "unplugging returns to the laptop display only (hyprctl -j monitors length: ${count})"
    fi
    ask_result "the desktop returns to the laptop display after unplugging"
else
    skipped "external monitor hotplug check"
fi
else
    note "section skipped (not selected): monitors"
fi

if section_enabled windows; then
# --- Tiling, floating and keybinds (SESSION-2, KEYS) ------------------------

section "Tiling, floating and keybinds (SESSION-2, D-44, D-73, D-93)"

if run_test tiling; then
echo "  Open two terminals: press Super+Return twice."
pause "two foot windows are open"
ask_result "two windows tile side by side with gaps, rounding and blur (SESSION-2)"
echo "  With the two windows tiled, hover the border/gap between them and"
echo "  left-drag it: the tiling split resizes without any modifier (D-240)."
ask_result "dragging the border/gap between two tiled windows resizes the tiling (D-240)"
fi

if run_test float; then
echo "  In one window: Super+Alt+Space to float it (toggle floating, D-93);"
echo "  Super+left-drag to move it, Super+right-drag to resize it."
pause "a window is floating and moved"
# Count floating windows from the JSON, falling back to (or taking the larger of)
# the text output "floating: 1" that hyprctl clients prints.
floating_json="$(hyprctl -j clients 2>/dev/null | jq '[.[] | select((.floating? // .isFloating? // false) == true or .floating? == 1 or .isFloating? == 1)] | length' 2>/dev/null || echo 0)"
[[ "${floating_json}" =~ ^[0-9]+$ ]] || floating_json=0
floating_text="$(hyprctl clients 2>/dev/null | grep -c 'floating: 1' || true)"
[[ "${floating_text}" =~ ^[0-9]+$ ]] || floating_text=0
floating="${floating_json}"
(( floating_text > floating )) && floating="${floating_text}"
if (( floating >= 1 )); then
    ok "a window can float (hyprctl reports ${floating} floating window(s))"
else
    bad "a window can float — Super+Alt+Space (D-93, D-44)"
fi
ask_result "a floating window moves with Super+left-drag and resizes with Super+right-drag"
fi

if run_test keys; then
echo "  Test the window switcher: Alt+Tab cycles windows, Shift+Alt+Tab reverses (D-73)."
ask_result "Alt+Tab cycles windows and Shift+Alt+Tab reverses (D-73)"

echo "  Test workspaces: Super+1…0 switches workspace, Super+Shift+1…0 moves the window (D-44)."
ask_result "Super+1…0 switches workspaces and Super+Shift+1…0 moves a window to a workspace"

echo "  Test focus/move: Super+arrows moves focus, Super+Shift+arrows moves the active window;"
echo "  Super+Q closes it, Super+F toggles fullscreen."
ask_result "Super+arrows moves focus, Super+Shift+arrows moves the window, Super+Q closes, Super+F toggles fullscreen"
fi
else
    note "section skipped (not selected): windows"
fi

if section_enabled screenshots; then
# --- Screenshots (SESSION-7, D-42, D-51, D-52, D-53) ------------------------

section "Screenshots (SESSION-7, D-42, D-51, D-52, D-53)"

shot_dir="${XDG_PICTURES_DIR:-${HOME}/Pictures}/Screenshots"
mkdir -p "${shot_dir}"

count_shots() {
    find "${shot_dir}" -maxdepth 1 -name '*.png' 2>/dev/null | wc -l
}

clipboard_has_image() {
    wl-paste --list-types 2>/dev/null | grep -q '^image/png'
}

check_shot() { # $1 = description, $2 = key instructions
    local desc="$1" keys="$2" before after latest
    before="$(count_shots)"
    echo "  ${keys}"
    pause "screenshot taken"
    sleep 1
    after="$(count_shots)"
    if (( after > before )); then
        latest="$(find "${shot_dir}" -maxdepth 1 -name '*.png' -printf '%T@ %p\n' 2>/dev/null |
            sort -n | tail -n 1 | cut -d' ' -f2- || true)"
        if [[ -n "${latest}" && -s "${latest}" ]]; then
            ok "${desc} saves a PNG (${latest##*/})"
        else
            bad "${desc} saves a non-empty PNG"
        fi
        if clipboard_has_image; then
            ok "${desc} copies the image to the clipboard (D-42)"
        else
            bad "${desc} copies the image to the clipboard (wl-paste --list-types has no image/png)"
        fi
    else
        bad "${desc} saves a PNG to ~/Pictures/Screenshots (no new file)"
    fi
}

check_shot "region screenshot — Print" "Press Print, drag a region with slurp, release."
check_shot "region screenshot — Super+Shift+S" "Press Super+Shift+S, drag a region, release."
check_shot "full-screen screenshot — Super+Print" "Press Super+Print."
check_shot "active-window screenshot — Super+Shift+Print" "Focus a window and press Super+Shift+Print."

note "the save-path notification (D-53) is shown when the notification daemon arrives with the shell in Phase 6"
note "satty is installed for optional manual annotation (D-52): satty --filename <shot.png>"
note "screenshot clipboard history is the shell's clipboard UI (CLIP-1…4, Phase 6)"
else
    note "section skipped (not selected): screenshots"
fi

if section_enabled clipboard; then
# --- Clipboard (SESSION-7) --------------------------------------------------

section "Clipboard (wl-clipboard)"

token="phase4-check-$$"
if printf '%s' "${token}" | wl-copy --type text/plain >/dev/null 2>&1 &&
    [[ "$(wl-paste --no-newline 2>/dev/null || true)" == "${token}" ]]; then
    ok "text copies and pastes through wl-copy / wl-paste"
else
    bad "text copies and pastes through wl-copy / wl-paste"
fi
else
    note "section skipped (not selected): clipboard"
fi

if section_enabled polkit; then
# --- Polkit and portals (SESSION-6, D-83, D-84) -----------------------------

section "Polkit agent and XDG portals (SESSION-6, D-83, D-84)"

if pgrep -f 'hyprpolkitagent' >/dev/null 2>&1; then
    ok "hyprpolkitagent is running (D-83)"
else
    bad "hyprpolkitagent is running (D-83 — check modules/autostart.lua)"
fi

if command -v pkexec >/dev/null 2>&1; then
    echo "  Starting 'pkexec true' in the background to trigger an admin prompt..."
    pkexec true >/dev/null 2>&1 &
    ask_result "a polkit authentication dialog appears for pkexec (hyprpolkitagent); cancel or authenticate it"
else
    skipped "polkit prompt (pkexec not found)"
fi

if command -v gdbus >/dev/null 2>&1; then
    echo "  Opening the portal file chooser via org.freedesktop.portal.FileChooser..."
    gdbus call --session \
        --dest org.freedesktop.portal.Desktop \
        --object-path /org/freedesktop/portal/desktop \
        --method org.freedesktop.portal.FileChooser.OpenFile \
        "" "Pick a file" "{}" >/dev/null 2>&1 &
    ask_result "a file chooser dialog opens through xdg-desktop-portal (D-84); close it when done"
else
    skipped "portal file picker (gdbus not found)"
fi

if pgrep -f 'xdg-desktop-portal' >/dev/null 2>&1; then
    ok "xdg-desktop-portal is running in the session (D-84)"
else
    bad "xdg-desktop-portal is running in the session — used by the polkit/portal checks above (D-84)"
fi
else
    note "section skipped (not selected): polkit"
fi

if section_enabled media; then
# --- Removable media (SESSION-12, D-77, D-86) -------------------------------

section "Removable media (SESSION-12, D-77, D-86)"

if ask_yn "Test USB auto-mount now? (have a USB drive ready)"; then
    pause "plug in the USB drive and wait a few seconds"
    if findmnt -rn -o TARGET 2>/dev/null | grep -q "^/run/media/${USER}/"; then
        mounted="$(findmnt -rn -o TARGET,SOURCE 2>/dev/null | grep "^/run/media/${USER}/" || true)"
        ok "USB drive auto-mounted under /run/media/${USER} (${mounted//$'\n'/; }) (D-86)"
    else
        bad "USB drive auto-mounted under /run/media/${USER} — is udiskie.service running? (D-86)"
    fi
    ask_result "the volume is usable in a file manager and can be unmounted/ejected (file manager arrives in a later phase)"
    note "the notification offering to open the volume arrives with the shell in Phase 6 (D-77)"
else
    skipped "USB auto-mount check"
fi
else
    note "section skipped (not selected): media"
fi

if section_enabled input; then
# --- Touch, touchpad and hardware keys (SESSION-4, KEYS-3) ------------------

section "Touchscreen, touchpad and hardware keys (SESSION-4, KEYS-3, D-41, D-65)"

if run_test touch; then
echo "  Touchscreen: tap a window (should click)."
ask_result "touchscreen tap/click works in Hyprland (HW-DELL5300-3 follow-up)"

echo "  Touchpad: tap-to-click (D-41), two-finger natural scroll (D-65)."
ask_result "touchpad tap-to-click and natural scrolling work"

echo "  Press the mute key (XF86AudioMute) and the mic-mute key (XF86AudioMicMute)."
ask_result "mute and mic-mute keys toggle the sink and microphone mute state (wpctl status shows them)"
fi

if run_test volume; then
# The volume-up bind is capped at 100 % (wpctl set-volume -l 1.0), so start from
# 50 % or the key cannot change anything when the sink is already at maximum.
wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.5 >/dev/null 2>&1 || true
vol_before="$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{print $2}' || echo 0)"
echo "  Sink set to ${vol_before} — press the volume-up key (XF86AudioRaiseVolume)."
pause "volume key pressed"
vol_after="$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{print $2}' || echo 0)"
if awk -v a="${vol_before}" -v b="${vol_after}" 'BEGIN { exit !(b != a) }'; then
    ok "volume key changes the PipeWire sink volume (${vol_before} -> ${vol_after})"
else
    bad "volume key changes the PipeWire sink volume (${vol_before} -> ${vol_after})"
fi
fi

if run_test brightness; then
br_value() { # current backlight value (brightnessctl, falling back to sysfs)
    local v
    v="$(brightnessctl get 2>/dev/null || true)"
    if [[ ! "${v}" =~ ^[0-9]+$ ]]; then
        v="$(cat /sys/class/backlight/intel_backlight/brightness 2>/dev/null || echo 0)"
    fi
    printf '%s' "${v}"
}

if command -v brightnessctl >/dev/null 2>&1; then
    br_before="$(br_value)"
    echo "  Press a brightness key once (XF86MonBrightnessUp or XF86MonBrightnessDown)."
    pause "brightness key pressed"
    br_after="$(br_value)"
    # Either direction counts: pressing up then down would return to the start.
    if [[ "${br_before}" =~ ^[0-9]+$ && "${br_after}" =~ ^[0-9]+$ ]] && (( br_after != br_before )); then
        ok "brightness key changes intel_backlight (${br_before} -> ${br_after})"
    else
        bad "brightness key changes intel_backlight (${br_before} -> ${br_after})"
    fi
else
    bad "brightnessctl available"
fi
fi
note "the OSD popups arrive with the shell in Phase 6 (OSD-1…3)"
else
    note "section skipped (not selected): input"
fi

if section_enabled appearance; then
# --- App appearance (DESIGN-16, D-75) ---------------------------------------

section "App appearance (D-75, DESIGN-16)"

if command -v starship >/dev/null 2>&1; then
    ok "starship prompt available (D-241)"
else
    bad "starship prompt available (run: bash common/scripts/hyprland.sh)"
fi
if [[ -f "${HOME}/.config/starship.toml" ]] &&
    grep -q '^format = ' "${HOME}/.config/starship.toml"; then
    ok "starship prompt config stowed at ~/.config/starship.toml (D-241)"
else
    bad "starship prompt config stowed at ~/.config/starship.toml (run: bash common/scripts/hyprland.sh)"
fi
if grep -q 'starship init bash' "${HOME}/.bashrc" 2>/dev/null; then
    ok "~/.bashrc initialises starship (D-241)"
else
    bad "~/.bashrc initialises starship (run: bash common/scripts/hyprland.sh)"
fi
ask_result "open a new foot terminal — the bash prompt shows the starship two-line prompt (D-241)"

scheme="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null | tr -d "'" || true)"
[[ "${scheme}" == "prefer-dark" ]] && ok "portal color-scheme is prefer-dark (dark default, D-18)" ||
    bad "portal color-scheme is prefer-dark (got '${scheme:-empty}')"
gtk_theme="$(gsettings get org.gnome.desktop.interface gtk-theme 2>/dev/null | tr -d "'" || true)"
[[ "${gtk_theme}" == "adw-gtk3-dark" ]] && ok "GTK theme is adw-gtk3-dark (D-187)" ||
    bad "GTK theme is adw-gtk3-dark (got '${gtk_theme:-empty}' — run: bash common/scripts/hyprland.sh)"
if [[ -f "${HOME}/.config/kdeglobals" ]] &&
    grep -q '^widgetStyle=Darkly' "${HOME}/.config/kdeglobals" &&
    grep -q '^Theme=breeze-plus-dark' "${HOME}/.config/kdeglobals"; then
    ok "Dolphin uses the generated kdeglobals with the Darkly style and breeze-plus-dark icons (D-187, D-245)"
else
    bad "Dolphin uses the generated kdeglobals with the Darkly style and breeze-plus-dark icons (run: bash ~/.config/hypr/scripts/theme-apply.sh --palette)"
fi

note "dark/light live toggle for apps follows with the shell theme service in Phase 6 (DESIGN-16)"
else
    note "section skipped (not selected): appearance"
fi

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} interactive checks passed, 0 failed, ${skip} skipped."
    exit 0
fi
echo "Done: ${pass} interactive checks passed, ${fail} failed, ${skip} skipped — Phase 4 Hyprland session is not complete yet."
exit 1
