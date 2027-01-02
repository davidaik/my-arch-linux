#!/usr/bin/env bash
# verify-dock.sh — check Phase 8 (dock)
#
# Decisions: D-07, D-10, D-41, D-71, D-146…D-151 (Phase 8 HOW decisions).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash verify.sh                            # entry point — Phases 1–8
#   bash common/scripts/verify-dock.sh        # this script directly
#   # inside the Hyprland session (foot): the live dock checks run too
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero if
# any fail. Checks the dock QML (Dock.qml, DockMenuItem.qml), the dock design
# tokens, the pinned-apps setting in ShellSettings, the dock menu state in
# ShellState, the shell root wiring, and every DOCK-1…7 property (bottom
# primary auto-hide dock, pinned + running order, indicators, click/tooltip/
# cycling, pin/unpin + close-all menu, live updates, pins in config, hidden
# while fullscreen). Inside a running Hyprland session it also checks the shell
# process, the quickshell-dock layer surface and the state file.
# Lists the interactive checks that remain (dock-checks.sh).
#
# Output is also saved to docs/reports/<date>-verify-dock.txt in the checkout,
# so the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/dock.txt"
STOW_DIR="${COMMON_DIR}/config"
QS_REPO="${STOW_DIR}/quickshell/.config/quickshell"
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
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — the session checks need your runtime directory"
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"
[[ -d "${QS_REPO}/shell" ]] ||
    die "missing shell QML in ${QS_REPO}/shell — run this from a checkout of the repo"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE8_VERIFY_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-dock.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 8 — verify dock\n'
            printf 'generated: %s\nscript: common/scripts/verify-dock.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE8_VERIFY_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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

printf 'Verifying Phase 8 — dock\n'
echo

# --- Dependency list and packages -------------------------------------------

echo
echo "Dependencies:"
if [[ -f "${DEPS}" ]]; then
    ok "dock dependency list present (common/dependencies/dock.txt — no packages needed)"
else
    bad "dock dependency list present (common/dependencies/dock.txt)"
fi
if command -v pacman >/dev/null 2>&1; then
    check "quickshell installed (dock is a Quickshell surface)" pacman -T quickshell
else
    note "pacman not available — skipped the package check"
fi
for pin in foot google-chrome files; do
    if [[ -f "/usr/share/applications/${pin}.desktop" || -f "${HOME}/.local/share/applications/${pin}.desktop" ]]; then
        ok "desktop entry present: ${pin}.desktop"
    else
        note "desktop entry not installed yet: ${pin}.desktop — default pin skipped by the dock until Phase 10 (D-149)"
    fi
done

# --- Stow links (D-13, D-146) -----------------------------------------------

echo
echo "Stow links into the repo checkout:"
repo_real="$(readlink -f "${REPO_ROOT}")"

stow_link_in_repo() { # $1 = path relative to $HOME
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
    ".config/quickshell/shell/Dock.qml|common/config/quickshell/.config/quickshell/shell/Dock.qml"
    ".config/quickshell/shell/DockMenuItem.qml|common/config/quickshell/.config/quickshell/shell/DockMenuItem.qml"
    ".config/quickshell/shell/AppWindows.qml|common/config/quickshell/.config/quickshell/shell/AppWindows.qml"
    ".config/quickshell/shell/shell.qml|common/config/quickshell/.config/quickshell/shell/shell.qml"
    ".config/quickshell/shell/ShellState.qml|common/config/quickshell/.config/quickshell/shell/ShellState.qml"
    ".config/quickshell/shell/ShellSettings.qml|common/config/quickshell/.config/quickshell/shell/ShellSettings.qml"
    ".config/quickshell/shell/shared/Tokens.js|common/config/quickshell/.config/quickshell/shell/shared/Tokens.js"
)
stow_bad=0
for entry in "${stow_files[@]}"; do
    rel="${entry%%|*}"
    src="${entry#*|}"
    if ! link_ok "${rel}" "${src}"; then
        bad "symlink ${rel} -> ${src} (run: bash common/scripts/dock.sh)"
        stow_bad=1
    fi
done
(( stow_bad == 0 )) && ok "all ${#stow_files[@]} dock shell files are stow symlinks into the repo"

# --- Design tokens and settings (D-146, D-151) ------------------------------

echo
echo "Dock tokens, settings and state (D-146, D-147, D-151):"
qml_grep "tokens: dock surface height 56 px" 'dockHeight = 56' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: 4 px screen-edge hover strip (DOCK-1)" 'dockHoverStrip = 4' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: dock window height covers tooltip, menu, gap and surface" \
    'dockWindowHeight = dockMenuHeight' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: dock menu width" 'dockMenuWidth = ' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: auto-hide delay" 'dockHideDelay = ' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: running dot and focus indicator sizes" 'dockFocusIndicator = ' "${QS_REPO}/shell/shared/Tokens.js"
if grep -REqs -- '(color|Color)[[:space:]]*:[[:space:]]*"#' \
    "${QS_REPO}/shell/Dock.qml" "${QS_REPO}/shell/DockMenuItem.qml"; then
    bad "no literal colours in Dock.qml/DockMenuItem.qml (Theme.c.* tokens only — DESIGN-2)"
else
    ok "no literal colours in Dock.qml/DockMenuItem.qml (Theme.c.* tokens only — DESIGN-2)"
fi
qml_grep "ShellSettings owns the pinned list (DOCK-6)" \
    'property var pinnedApps: \["foot", "google-chrome", "files"\]' \
    "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "ShellSettings loads pinnedApps from settings.json" \
    'p\.pinnedApps' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "ShellSettings persists pinnedApps in the settings payload" \
    'pinnedApps: \(pinnedApps \|\| \[\]\)\.slice\(\)' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "ShellSettings pins are canonical desktop entry ids (D-151)" \
    'function canonicalPin\(id\)' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "ShellSettings has pin (DOCK-4)" 'function pin\(id\)' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "ShellSettings has unpin (DOCK-4)" 'function unpin\(id\)' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "ShellSettings has togglePin" 'function togglePin\(id\)' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "ShellSettings has isPinned" 'function isPinned\(id\)' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "pin changes save settings.json without side effects (save(false))" \
    'save\(false\)' "${QS_REPO}/shell/ShellSettings.qml"
if [[ -f "${STATE_DIR}/settings.json" ]]; then
    if jq -e '.pinnedApps | type == "array" and index("foot") != null' \
        "${STATE_DIR}/settings.json" >/dev/null 2>&1; then
        ok "settings.json holds pinnedApps as desktop entry ids with the foot default pin"
    else
        bad "settings.json holds pinnedApps as desktop entry ids with the foot default pin (run: bash common/scripts/dock.sh)"
    fi
else
    bad "settings.json exists in ${STATE_DIR} (run: bash common/scripts/dock.sh)"
fi
qml_grep "ShellState holds the open dock context menu (DOCK-4, D-147)" \
    'property string dockMenu' "${QS_REPO}/shell/ShellState.qml"
qml_grep "ShellState exposes setDockMenu" 'function setDockMenu\(key\)' "${QS_REPO}/shell/ShellState.qml"
qml_grep "ShellState exposes closeDockMenu" 'function closeDockMenu\(\)' "${QS_REPO}/shell/ShellState.qml"
if awk '/function closeAll\(\)/,/^    }/' "${QS_REPO}/shell/ShellState.qml" | grep -q 'dockMenu = ""'; then
    ok "closeAll resets dockMenu (Esc closes the dock menu with other surfaces)"
else
    bad "closeAll resets dockMenu (Esc closes the dock menu with other surfaces)"
fi
qml_grep "opening a panel/overlay closes the dock menu" \
    'dockMenu = ""' "${QS_REPO}/shell/ShellState.qml"

# --- Shell root wiring (D-146) ----------------------------------------------

echo
echo "Shell root wiring (D-146):"
qml_grep "shell root instantiates Dock" '^[[:space:]]*Dock \{' "${QS_REPO}/shell/shell.qml"
qml_grep "Dock is a layer-shell PanelWindow" '^PanelWindow \{' "${QS_REPO}/shell/Dock.qml"
qml_grep "Dock.qml does not grab the keyboard (SHELL-2)" \
    'WlrKeyboardFocus\.None' "${QS_REPO}/shell/Dock.qml"
check "DockMenuItem.qml exists" test -f "${QS_REPO}/shell/DockMenuItem.qml"

# --- DOCK-1: bottom auto-hide dock on the primary display -------------------

echo
echo "DOCK-1 — bottom, primary display, auto-hide, slide animation (D-10, D-41):"
qml_grep "Dock anchors to the bottom edge" 'bottom: true' "${QS_REPO}/shell/Dock.qml"
qml_grep "Dock spans the bottom (left/right anchors)" 'left: true' "${QS_REPO}/shell/Dock.qml"
qml_grep "Dock reserves no work area while hidden (exclusionMode Ignore)" \
    'ExclusionMode\.Ignore' "${QS_REPO}/shell/Dock.qml"
qml_grep "Dock layer namespace quickshell-dock" 'quickshell-dock' "${QS_REPO}/shell/Dock.qml"
qml_grep "Dock picks the primary display (Hyprland monitor id 0, D-41)" \
    'Number\(m\.id\) === 0' "${QS_REPO}/shell/Dock.qml"
qml_grep "Dock reveals from the screen-edge hover strip (DOCK-1)" \
    'id: hoverStrip' "${QS_REPO}/shell/Dock.qml"
qml_grep "hover strip uses the dockHoverStrip token" \
    'height: Tokens\.dockHoverStrip' "${QS_REPO}/shell/Dock.qml"
qml_grep "pointer entering the strip reveals the dock" \
    'win\.revealed = true' "${QS_REPO}/shell/Dock.qml"
qml_grep "pointer leaving hides the dock after a short delay" \
    'hideTimer\.restart\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "hide delay uses the token" 'interval: Tokens\.dockHideDelay' "${QS_REPO}/shell/Dock.qml"
qml_grep "auto-hide state property" 'property bool revealed: false' "${QS_REPO}/shell/Dock.qml"
qml_grep "slide animates the reveal offset, not y (D-156)" \
    'Behavior on revealOffset' "${QS_REPO}/shell/Dock.qml"
qml_grep "surface y is derived from the reveal offset (D-156)" \
    'win\.height - Tokens\.dockHeight - Tokens\.dockOuterGap \+ win\.revealOffset' "${QS_REPO}/shell/Dock.qml"
qml_absent "surface y is not animated directly (D-156)" \
    'Behavior on y' "${QS_REPO}/shell/Dock.qml"
qml_grep "slide duration uses the motion role and accessibility scaling" \
    'duration: Theme\.motion\(Tokens\.durationMenu\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "slide uses the menu easing" 'Easing\.OutCubic' "${QS_REPO}/shell/Dock.qml"
qml_grep "surface fades with the motion scale" \
    'duration: Theme\.motion\(Tokens\.durationEffects\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "input mask keeps hidden dock clicks passing through" 'mask: Region' "${QS_REPO}/shell/Dock.qml"
qml_grep "edge strip region stays active when revealed" \
    'y: win\.height - Tokens\.dockHoverStrip' "${QS_REPO}/shell/Dock.qml"
qml_grep "floating rounded surface with layer-0 tokens" \
    'radius: Tokens\.radiusLarge' "${QS_REPO}/shell/Dock.qml"
qml_grep "surface uses layer-0 colour and border tokens" \
    'color: Theme\.c\.colLayer0' "${QS_REPO}/shell/Dock.qml"

# --- DOCK-2: order, icons, running dot, focus indicator ---------------------

echo
echo "DOCK-2 — pinned then running, icon, running dot, focus indicator:"
qml_grep "pinned apps are built before running unpinned apps" \
    'Pinned apps in the fixed config order' "${QS_REPO}/shell/Dock.qml"
pinned_line="$(grep -n 'Pinned apps in the fixed config order' "${QS_REPO}/shell/Dock.qml" | head -n1 | cut -d: -f1 || true)"
running_line="$(grep -n 'Running unpinned apps, grouped by their dock key' "${QS_REPO}/shell/Dock.qml" | head -n1 | cut -d: -f1 || true)"
if [[ -n "${pinned_line}" && -n "${running_line}" ]] && (( pinned_line < running_line )); then
    ok "pinned apps are ordered before running unpinned apps in buildApps"
else
    bad "pinned apps are ordered before running unpinned apps in buildApps"
fi
qml_grep "running unpinned apps are sorted by name for a stable order" \
    'runningOut\.sort' "${QS_REPO}/shell/Dock.qml"
qml_grep "final list is pinned order followed by running apps" \
    'return pinnedOut\.concat\(runningOut\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "dock resolves desktop entries for icons and names" \
    'DesktopEntries' "${QS_REPO}/shell/Dock.qml"
qml_grep "app icon rendered from the desktop entry icon with a fallback" \
    'Quickshell\.iconPath' "${QS_REPO}/shell/Dock.qml"
qml_grep "missing icons fall back gracefully" \
    'name: "apps"' "${QS_REPO}/shell/Dock.qml"
qml_grep "running indicator dot (DOCK-2)" 'id: runningDot' "${QS_REPO}/shell/Dock.qml"
qml_grep "running dot only shown for running apps" \
    'visible: appButton\.running' "${QS_REPO}/shell/Dock.qml"
qml_grep "focus indicator (DOCK-2)" 'id: focusIndicator' "${QS_REPO}/shell/Dock.qml"
qml_grep "focus indicator follows the active window" \
    'visible: appButton\.focused' "${QS_REPO}/shell/Dock.qml"
qml_grep "focus state follows the Wayland toplevel activated flag (D-150)" \
    'w\.wayland && w\.wayland\.activated' "${QS_REPO}/shell/Dock.qml"

# --- DOCK-3: click behaviour, focus/cycle, tooltip --------------------------

echo
echo "DOCK-3 — left click launches or focuses/cycles, hover tooltip:"
qml_grep "left click routes through activateApp" \
    'win\.activateApp\(appButton\.modelData\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "stopped app is launched through its desktop entry" \
    'app\.execute\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "Terminal=true apps start in foot (LAUNCH-4)" \
    'app\.runInTerminal' "${QS_REPO}/shell/Dock.qml"
qml_grep "Terminal=true apps use foot -e (LAUNCH-4)" \
    '"foot", "-e"' "${QS_REPO}/shell/Dock.qml"
qml_grep "running app cycles through its windows" \
    '\(cur \+ 1\) % wins\.length' "${QS_REPO}/shell/Dock.qml"
qml_grep "focus goes through the ShellState focus helpers (D-123)" \
    'ShellState\.focusWindow\(' "${QS_REPO}/shell/Dock.qml"
qml_grep "window focus also activates its workspace/monitor" \
    'win\.workspace\.activate\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "hover tooltip element (DOCK-3)" 'id: tooltip' "${QS_REPO}/shell/Dock.qml"
qml_grep "tooltip shows while the app button is hovered (live, D-157)" \
    'buttonMouse\.containsMouse && !win\.menuOpen' "${QS_REPO}/shell/Dock.qml"
qml_grep "tooltip shows the app name" \
    'text: String\(appButton\.modelData\.name' "${QS_REPO}/shell/Dock.qml"
qml_grep "button hover is the live MouseArea state (D-157)" \
    'readonly property bool hovered: buttonMouse\.containsMouse' "${QS_REPO}/shell/Dock.qml"

# --- DOCK-4: right-click menu ------------------------------------------------

echo
echo "DOCK-4 — right-click menu: pin/unpin and close all windows:"
qml_grep "right click opens the dock context menu" \
    'mouse\.button === Qt\.RightButton' "${QS_REPO}/shell/Dock.qml"
qml_grep "openMenu stores the app key in ShellState" \
    'ShellState\.setDockMenu\(item\.key\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "menu item resolved from the ShellState dockMenu key (D-156)" \
    'function refreshMenuItem\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "menu item follows ShellState.dockMenu changes (D-156)" \
    'function onDockMenuChanged\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "menu row component used" 'DockMenuItem \{' "${QS_REPO}/shell/Dock.qml"
qml_grep "menu offers pin/unpin depending on the current pin state" \
    'Unpin from dock.*Pin to dock|Pin to dock.*Unpin from dock' "${QS_REPO}/shell/Dock.qml"
qml_grep "unpinning goes through ShellSettings.unpin (DOCK-4/6)" \
    'ShellSettings\.unpin\(item\.pinKey \|\| item\.key\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "pinning an unpinned app adds its desktop entry id" \
    'ShellSettings\.pin\(item\.key\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "menu offers Close all windows (DOCK-4)" \
    'title: "Close all windows"' "${QS_REPO}/shell/Dock.qml"
qml_grep "close all windows closes every window of the app" \
    'w\.wayland\.close\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "menu closes on item click" \
    'ShellState\.closeDockMenu\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "menu row exposes hover so the dock stays revealed over it" \
    'readonly property bool hovered: rowMouse\.containsMouse' "${QS_REPO}/shell/DockMenuItem.qml"
qml_grep "menu is hidden when its app is gone" \
    'visible: win\.menuItem !== null' "${QS_REPO}/shell/Dock.qml"
qml_grep "menuOpen state property (D-155)" \
    'readonly property bool menuOpen: ShellState\.dockMenu !== ""' "${QS_REPO}/shell/Dock.qml"
qml_grep "window spans the screen with a fixed height — never resized by the menu (D-157)" \
    'top: true' "${QS_REPO}/shell/Dock.qml"
qml_absent "the window does not grow when the menu opens (D-157)" \
    'top: win\.menuOpen' "${QS_REPO}/shell/Dock.qml"
qml_grep "mask covers the whole screen while the menu is open (D-155)" \
    'x: win\.menuOpen \? 0' "${QS_REPO}/shell/Dock.qml"
qml_grep "full-screen scrim catches outside clicks (D-155)" \
    'id: menuScrim' "${QS_REPO}/shell/Dock.qml"
qml_grep "outside click closes the dock menu (D-155)" \
    'onPressed: ShellState\.closeDockMenu\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "scrim leave triggers the hide timer like before (DOCK-4)" \
    'onContainsMouseChanged: if \(containsMouse\) win\.maybeHide\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "closing the menu lets the dock hide when the pointer is away (D-157)" \
    'onMenuOpenChanged' "${QS_REPO}/shell/Dock.qml"
qml_grep "menu close schedules the hide check (D-157)" \
    'maybeHide\(\)' "${QS_REPO}/shell/Dock.qml"
qml_absent "no resize grace timer is needed any more (D-157)" \
    'menuResizeGrace' "${QS_REPO}/shell/Dock.qml"
qml_grep "region changes are pushed to the compositor (D-155)" \
    'onXChanged: changed\(\)' "${QS_REPO}/shell/Dock.qml"

# --- DOCK-5: live updates and crash safety ----------------------------------

echo
echo "DOCK-5 — live updates, never crashes when an app disappears:"
qml_grep "app list built from the live Hyprland workspace toplevels (D-150)" \
    'Hyprland\.workspaces \? Hyprland\.workspaces\.values : \[\]' "${QS_REPO}/shell/AppWindows.qml"
qml_grep "toplevels come from each workspace (D-150)" \
    'ws && ws\.toplevels \? ws\.toplevels\.values : \[\]' "${QS_REPO}/shell/AppWindows.qml"
qml_grep "app id read from the Wayland handle (XWayland safe — D-150)" \
    'win\.wayland \? String\(win\.wayland\.appId' "${QS_REPO}/shell/AppWindows.qml"
qml_grep "the dock uses the shared window lookup (D-352)" \
    'AppWindows\.currentToplevels\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "dock starts are recorded for the recent apps (LAUNCH-7, D-351)" \
    'LauncherHistory\.record\(app\.id\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "app list follows desktop entry changes" \
    'onApplicationsChanged' "${QS_REPO}/shell/Dock.qml"
qml_grep "null toplevels are skipped" 'if \(t && out\.indexOf\(t\) < 0\)' "${QS_REPO}/shell/AppWindows.qml"
qml_grep "null items are guarded in actions" 'if \(!item\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "window close is guarded against already-gone windows" \
    'try \{' "${QS_REPO}/shell/Dock.qml"
qml_grep "an empty app list hides the dock" 'if \(apps\.length === 0\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "window key/entry resolution helper (D-153)" \
    'function windowKeyEntry\(win\)' "${QS_REPO}/shell/AppWindows.qml"
qml_grep "desktop entry matched exactly by id or StartupWMClass (D-153)" \
    'function exactEntry\(text\)' "${QS_REPO}/shell/AppWindows.qml"
qml_grep "class-less windows fall back to an exact title match (D-153)" \
    'exactEntry\(title\)' "${QS_REPO}/shell/AppWindows.qml"
qml_grep "class-less windows without an entry get a per-window key (D-153)" \
    'return \{ key: "win:" \+ addr, entry: null \}' "${QS_REPO}/shell/AppWindows.qml"
qml_grep "fallback row name is the window title" \
    'String\(tl\.title \|\| ""\)\.trim\(\) \|\| "Window"' "${QS_REPO}/shell/Dock.qml"
qml_grep "app list delegates come from a keyed ScriptModel (D-157)" \
    'ScriptModel \{' "${QS_REPO}/shell/Dock.qml"
qml_grep "ScriptModel is keyed by the app key (D-157)" \
    'objectProp: "key"' "${QS_REPO}/shell/Dock.qml"
qml_grep "repeater uses the keyed model (D-157)" \
    'model: appsModel' "${QS_REPO}/shell/Dock.qml"
qml_grep "hover is read from the live delegate items (D-157)" \
    'function anyButtonHovered\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "button hover is queried through itemAt (D-157)" \
    'dockRepeater\.itemAt\(i\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "stale hover state is not tracked any more (D-157)" \
    'hoverStrip\.containsMouse \|\| surfaceMouse\.containsMouse' "${QS_REPO}/shell/Dock.qml"
qml_grep "menu closes when its app disappears (D-157)" \
    'if \(found === null && ShellState\.dockMenu !== ""\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "pin row hidden for windows without a desktop entry (D-153)" \
    'menu\.item\.entry !== null \|\| menu\.item\.pinned' "${QS_REPO}/shell/Dock.qml"
qml_grep "entry-less unpinned rows cannot be pinned (D-153)" \
    'else if \(item\.entry !== null\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "focus cycling tolerates a window with no Wayland handle" \
    'w && \(\(w\.wayland && w\.wayland\.activated\) \|\| w\.activated\)' "${QS_REPO}/shell/Dock.qml"

# --- DOCK-6: pins in config -------------------------------------------------

echo
echo "DOCK-6 — pinned list fixed in config, default pins decided:"
qml_grep "default pins: foot, Google Chrome, Files (D-146, D-252/FILES-59)" \
    'foot.*google-chrome.*files' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "pinned entries are resolved in config order" \
    'for \(var i = 0; i < pinned\.length; i\+\+\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "pins without an installed entry are skipped (D-149)" \
    'if \(!entry && wins\.length === 0\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "pinned rows remember their configured pin key (D-151)" \
    'pinKey: pinId' "${QS_REPO}/shell/Dock.qml"
qml_grep "duplicate pins do not add duplicate rows" \
    'if \(byKey\[resolvedKey\]\)' "${QS_REPO}/shell/Dock.qml"

# --- DOCK-7: hidden while fullscreen ----------------------------------------

echo
echo "DOCK-7 — hidden while fullscreen on the dock monitor (D-71):"
qml_grep "dock window hidden while a window is fullscreen" \
    'visible: ShellSettings\.dockEnable && !fullscreenOnMonitor' "${QS_REPO}/shell/Dock.qml"
qml_grep "fullscreen detected from the monitor's active workspace" \
    'ws \? !!ws\.hasFullscreen : false' "${QS_REPO}/shell/Dock.qml"
qml_grep "fullscreen resets reveal, hover and the menu" \
    'onFullscreenOnMonitorChanged' "${QS_REPO}/shell/Dock.qml"
qml_grep "fullscreen closes the dock menu" \
    'ShellState\.closeDockMenu\(\)' "${QS_REPO}/shell/Dock.qml"
qml_grep "dock reserves no exclusive zone (auto-hide)" \
    'exclusionMode: ExclusionMode\.Ignore' "${QS_REPO}/shell/Dock.qml"

# --- Live checks (inside the Hyprland session) ------------------------------

echo
echo "Live dock session:"
in_session=0
if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
    in_session=1
fi

if (( in_session == 0 )); then
    note "no running Hyprland session found — live dock checks skipped"
    note "log in, then run this script from foot (Super+Return)"
else
    if pgrep -u "$(id -u)" -f 'quickshell -c shell' >/dev/null 2>&1; then
        ok "quickshell shell process running (quickshell -c shell)"
    else
        bad "quickshell shell process running (run: bash ~/.config/hypr/scripts/shell-start.sh & / re-login)"
        if [[ -s "${STATE_DIR}/shell.log" ]]; then
            note "last quickshell output (${STATE_DIR}/shell.log):"
            tail -n 12 "${STATE_DIR}/shell.log" | sed 's/^/      /'
        fi
    fi

    if command -v qs >/dev/null 2>&1 && qs -c shell ipc show >/dev/null 2>&1; then
        ok "shell IPC reachable (qs -c shell ipc show)"
    else
        bad "shell IPC reachable (qs -c shell ipc show — is quickshell -c shell running?)"
    fi

    if [[ -f "${STATE_DIR}/shell.log" ]] &&
        grep -qE 'Dock(Item)? is not a type|Dock\.qml:[0-9]+|Failed to load configuration' \
            <(current_shell_log); then
        bad "shell.log has no Dock load errors"
        grep -nE 'Dock(Item)? is not a type|Dock\.qml:[0-9]+|Failed to load configuration' \
            <(current_shell_log) | tail -n 8 | sed 's/^/      /'
    else
        ok "shell.log has no Dock load errors"
    fi

    if command -v jq >/dev/null 2>&1; then
        monitors="$(hyprctl monitors -j 2>/dev/null | jq 'length' 2>/dev/null || echo 0)"
        primary="$(hyprctl monitors -j 2>/dev/null | jq '[.[] | select(.id == 0)] | length' 2>/dev/null || echo 0)"
        if (( primary == 1 )); then
            ok "primary monitor present (Hyprland monitor id 0)"
        else
            bad "primary monitor present (Hyprland monitor id 0)"
        fi
        dock_layers="$(hyprctl layers -j 2>/dev/null | jq '[.. | objects | select(.namespace? == "quickshell-dock")] | length' 2>/dev/null || echo 0)"
        fullscreen="$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.hasfullscreen // false' 2>/dev/null || echo false)"
        if (( dock_layers == 1 )); then
            ok "one quickshell-dock layer surface on the primary monitor (${dock_layers} on ${monitors} monitor(s) — DOCK-1)"
        elif [[ "${fullscreen}" == "true" ]]; then
            note "quickshell-dock layer surface hidden while the active workspace is fullscreen (DOCK-7, D-71)"
        else
            bad "one quickshell-dock layer surface on the primary monitor (${dock_layers} layers on ${monitors} monitor(s) — restart the shell: pkill -f 'quickshell -c shell')"
        fi
        if (( dock_layers >= 1 )); then
            dock_h="$(hyprctl layers -j 2>/dev/null | jq '[.. | objects | select(.namespace? == "quickshell-dock")][0].h // 0' 2>/dev/null || echo 0)"
            if (( dock_h >= 56 )); then
                ok "dock layer window is at least the dock surface height (${dock_h} px — tooltip/menu room)"
            else
                bad "dock layer window is at least the dock surface height (${dock_h} px)"
            fi
        fi
    else
        note "jq not available — skipped the live layer checks"
    fi

    if command -v jq >/dev/null 2>&1 && [[ -f "${STATE_DIR}/settings.json" ]]; then
        if jq -e '.pinnedApps | type == "array" and length >= 1' "${STATE_DIR}/settings.json" >/dev/null 2>&1; then
            ok "settings.json pinnedApps live: $(jq -c '.pinnedApps' "${STATE_DIR}/settings.json")"
        else
            bad "settings.json pinnedApps live (run: bash common/scripts/dock.sh)"
        fi
    fi
fi

# --- Manual checks still required -------------------------------------------

echo
echo "Interactive checks still required (docs/how/08-dock.md):"
echo "  [ ] Dock reveal/hide, order, indicators, click, tooltip, menu, fullscreen:"
echo "        bash common/scripts/dock-checks.sh"

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 && "${in_session}" -eq 1 ]]; then
    echo "Done: ${pass} automated checks passed, 0 failed — complete the interactive checks above to close Phase 8."
    exit 0
elif [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} static checks passed, 0 failed — the live dock checks did not run."
    echo "Log in, then run this script inside Hyprland to complete Phase 8 verification."
    exit 1
fi
echo "Done: ${pass} automated checks passed, ${fail} failed — Phase 8 dock is not complete yet."
exit 1
