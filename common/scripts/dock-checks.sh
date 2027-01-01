#!/usr/bin/env bash
# dock-checks.sh — Phase 8: dock checks (automated + guided)
#
# Decisions: D-07, D-10, D-41, D-71, D-146…D-151 (Phase 8 HOW decisions).
#
# Run INSIDE a Hyprland session (with the shell running) as your normal user,
# from a checkout of the repo:
#   bash common/scripts/dock-checks.sh                # all sections
#   bash common/scripts/dock-checks.sh dock           # only one section
#   bash common/scripts/dock-checks.sh --list         # section names
#
# Sections:
#   evidence  — automated: shell IPC, state file, quickshell-dock layer, log
#   dock      — guided: DOCK-1…7 (auto-hide, order, indicators, click, tooltip,
#               right-click menu, live updates, pins, fullscreen)
#
# Interactive: it runs commands, asks for what only a person can observe and
# offers to skip any check. Safe to re-run.
#
# Output is also saved to docs/reports/<date>-dock-checks.txt in the checkout,
# so the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
STATE_DIR="${HOME}/.config/quickshell-state"

# shell.log from the last successful load of the shell on. The shell reloads on
# every saved file, so older errors are from edits that are fixed by now; a
# failed reload after that load is still included.
current_shell_log() {
    awk '/Launching config|Reloading configuration/ { start = NR }
        /Configuration Loaded/ { from = start }
        { line[NR] = $0 }
        END { for (i = (from ? from : 1); i <= NR; i++) print line[i] }' \
        "${STATE_DIR}/shell.log" 2>/dev/null
}

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ -t 0 ]] ||
    die "dock-checks.sh is interactive — run it in a terminal (stdin is not a TTY)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root)"
command -v hyprctl >/dev/null 2>&1 || die "hyprctl not found — install Phase 4 first: bash common/scripts/hyprland.sh"
hyprctl version >/dev/null 2>&1 ||
    die "no running Hyprland session — log in, then run this script in foot (Super+Return)"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE8_CHECKS_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    case " $* " in
        *" --list "*|*" --help "*|*" -h "*) : ;; # listing only — no report
        *)
            report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
            if mkdir -p "${report_dir}" 2>/dev/null; then
                suffix=""
                if (( $# > 0 )); then
                    suffix="-$(printf '%s-' "$@" | tr -c 'A-Za-z0-9' '-' | sed -e 's/--*/-/g' -e 's/-$//')"
                fi
                report_file="${report_dir}/$(date +%F)-dock-checks${suffix}.txt"
                commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
                set +e
                {
                    printf 'Phase 8 — dock checks\n'
                    printf 'generated: %s\nscript: common/scripts/dock-checks.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                        "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                        "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                        "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
                    PHASE8_CHECKS_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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

wait_enter() {
    local ans
    printf '  Press Enter when ready to continue… '
    read -r ans || true
}

usage() {
    printf 'usage: bash %s [section ...]\nsections: evidence dock\nflags: --list  --help\n' \
        "${BASH_SOURCE[0]}"
}

# --- Section selection ------------------------------------------------------

SECTIONS=(evidence dock)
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

printf 'Phase 8 dock checks — %s\n' "$(date -Iseconds)"
echo

# --- evidence (automated) ---------------------------------------------------

if section_enabled evidence; then
    section "evidence (automated)"

    if command -v qs >/dev/null 2>&1 && qs -c shell ipc show >/dev/null 2>&1; then
        ok "shell IPC reachable (qs -c shell ipc show)"
        state_out="$(qs -c shell ipc call shell state 2>/dev/null || true)"
        if [[ "${state_out}" == *"overlay="* && "${state_out}" == *"panel="* ]]; then
            ok "shell state reachable via IPC (${state_out})"
        else
            bad "shell state reachable via IPC (got '${state_out:-no reply}')"
        fi
    else
        bad "shell IPC reachable (is quickshell -c shell running?)"
    fi

    if [[ -f "${STATE_DIR}/settings.json" ]]; then
        auto "state file valid JSON: settings.json" jq empty "${STATE_DIR}/settings.json"
        if jq -e '.pinnedApps | type == "array" and length >= 1' \
            "${STATE_DIR}/settings.json" >/dev/null 2>&1; then
            ok "settings.json pinnedApps: $(jq -c '.pinnedApps' "${STATE_DIR}/settings.json")"
        else
            bad "settings.json pinnedApps present (run: bash common/scripts/dock.sh)"
        fi
    else
        bad "state file present: ${STATE_DIR}/settings.json (run: bash common/scripts/dock.sh)"
    fi

    if command -v jq >/dev/null 2>&1; then
        primary="$(hyprctl monitors -j 2>/dev/null | jq '[.[] | select(.id == 0)] | length' 2>/dev/null || echo 0)"
        if (( primary == 1 )); then
            ok "primary monitor present (Hyprland monitor id 0 — D-41)"
        else
            bad "primary monitor present (Hyprland monitor id 0 — D-41)"
        fi
        dock_layers="$(hyprctl layers -j 2>/dev/null | jq '[.. | objects | select(.namespace? == "quickshell-dock")] | length' 2>/dev/null || echo 0)"
        fullscreen="$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.hasfullscreen // false' 2>/dev/null || echo false)"
        if (( dock_layers == 1 )); then
            ok "one quickshell-dock layer surface (DOCK-1)"
        elif [[ "${fullscreen}" == "true" ]]; then
            note "quickshell-dock hidden while the active workspace is fullscreen (DOCK-7, D-71)"
        else
            bad "one quickshell-dock layer surface (${dock_layers} found — restart the shell: pkill -f 'quickshell -c shell')"
        fi
    else
        bad "jq available for the live layer checks"
    fi

    if [[ -f "${STATE_DIR}/shell.log" ]] &&
        grep -qE 'Dock(Item)? is not a type|Dock\.qml:[0-9]+|Failed to load configuration' \
            <(current_shell_log); then
        bad "shell.log has no Dock errors"
        grep -nE 'Dock(Item)? is not a type|Dock\.qml:[0-9]+|Failed to load configuration' \
            <(current_shell_log) | tail -n 8 | sed 's/^/      /'
    else
        ok "shell.log has no Dock errors"
    fi

    for pin in foot google-chrome files; do
        if [[ -f "/usr/share/applications/${pin}.desktop" || -f "${HOME}/.local/share/applications/${pin}.desktop" ]]; then
            ok "desktop entry present: ${pin}.desktop"
        else
            note "desktop entry not installed yet: ${pin}.desktop — default pin skipped by the dock until Phase 10 (D-149)"
        fi
    done
fi

# --- dock (guided) ----------------------------------------------------------

if section_enabled dock; then
    section "dock (DOCK-1…7)"

    cat <<'EOF'
  DOCK-1 — bottom auto-hide dock on the primary display:
    1. Move the pointer to the bottom edge of the primary screen: the dock
       slides up smoothly; move the pointer away (off the dock) and it hides
       again after a moment.
    2. Open an application window (e.g. Super+Return for foot); when the dock is
       hidden, clicks near the bottom of a window still reach the window
       (only the thin edge strip reveals the dock).
EOF
    ask_result "DOCK-1: dock appears from the bottom edge with a smooth slide and hides when the pointer leaves"
    if (( $(hyprctl monitors -j 2>/dev/null | jq 'length' 2>/dev/null || echo 0) > 1 )); then
        ask_result "DOCK-1/D-41: dock appears on the primary monitor only (not on the external monitor)"
    else
        note "single monitor — skipped the primary-display-only observation"
    fi
    wait_enter

    cat <<'EOF'
  DOCK-2 — order and indicators:
    1. Reveal the dock. Pinned apps come first in their fixed order (foot and
       any other installed default pins), then running unpinned apps.
    2. Each entry shows its app icon.
    3. Start an app (Super+Return -> foot): it appears in the dock with a
       running dot under the icon.
    4. Focus another window (e.g. a second foot window or Super+Tab): the
       focus indicator follows the app with the active window.
EOF
    ask_result "DOCK-2: pinned order ✓, running dot ✓, focus indicator follows the active window ✓"
    wait_enter

    cat <<'EOF'
  DOCK-3 — click and hover:
    1. Hover over an app icon: a tooltip shows the app name.
    2. Left-click a pinned app that is not running (e.g. foot): it launches.
    3. With two windows of the same app open (two foot windows), left-click
       its dock icon repeatedly: focus cycles through its windows.
    4. Left-click a running app whose window is on another workspace/behind:
       it focuses that window (switching workspace/monitor if needed).
EOF
    ask_result "DOCK-3: hover shows the app name; left click launches, focuses and cycles windows"
    wait_enter

    cat <<'EOF'
  DOCK-4 — right-click menu:
    1. Right-click an app that is NOT pinned (a running app): the menu offers
       "Pin to dock" and "Close all windows".
    2. Right-click a pinned app: the menu offers "Unpin from dock" (and
       "Close all windows" when it is running).
    3. Choose Pin/Unpin: the dock order updates and ~/.config/quickshell-state/
       settings.json shows the new pinnedApps list; the choice survives a shell
       restart (pkill -f 'quickshell -c shell').
    4. With two windows of an app open, right-click it and choose
       "Close all windows": all its windows close; the dock stays stable.
    5. With the menu open, click outside it (on another window or empty desktop):
       the menu closes immediately. Esc or moving the pointer away also closes it.
EOF
    ask_result "DOCK-4: right-click menu pins/unpins (persisted) and closes all windows; Esc closes the menu"
    wait_enter

    cat <<'EOF'
  DOCK-5 — live updates and stability:
    1. Start several apps and close them again: icons appear and disappear
       live, order stays stable (pinned first, running sorted by name).
    2. Close the last window of an unpinned app: its dock icon disappears; the
       dock does not crash or flicker (check ~/.config/quickshell-state/shell.log
       has no new errors).
EOF
    ask_result "DOCK-5: dock updates live on app start/exit and never crashes when an app disappears"
    wait_enter

    cat <<'EOF'
  DOCK-6 — pins in config:
    1. The pinned list is fixed in config (settings.json pinnedApps, defaults:
       foot, google-chrome, files — desktop entry ids).
    2. Installed default pins show in the dock; pins whose app is not installed
       yet are skipped without an empty slot.
    3. A pinned order you set with right-click is kept across restarts and is
       the order the dock shows.
EOF
    ask_result "DOCK-6: pinned list from config, fixed order, missing default pins skipped cleanly"
    wait_enter

    cat <<'EOF'
  DOCK-7 — fullscreen:
    1. Make a window fullscreen on the dock's monitor (Super+F).
    2. Move the pointer to the bottom edge and try to reveal the dock: it must
       stay completely hidden.
    3. Toggle fullscreen off (Super+F) and move the pointer to the bottom edge:
       the dock returns.
EOF
    ask_result "DOCK-7: dock stays hidden while fullscreen (even at the bottom edge) and returns when fullscreen ends"
    wait_enter
fi

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 && "${skip}" -eq 0 ]]; then
    echo "Done: ${pass} checks passed, 0 failed, 0 skipped — Phase 8 dock checks complete."
    exit 0
fi
if [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} checks passed, 0 failed, ${skip} skipped — re-run or finish the skipped observations to close Phase 8."
    exit 0
fi
echo "Done: ${pass} checks passed, ${fail} failed, ${skip} skipped — Phase 8 dock is not complete yet."
exit 1
