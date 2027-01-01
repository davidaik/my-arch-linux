#!/usr/bin/env bash
# dock.sh — Phase 8: bottom auto-hiding dock
#
# Decisions: D-07 (Quickshell UIs), D-10 (bottom, auto-hide), D-41 (dock on the
# primary display, P-02), D-71 (hidden while fullscreen), D-146…D-151 (Phase 8
# HOW decisions).
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo:
#   bash common/scripts/dock.sh   (or: bash install.sh)
#
# The dock is a Quickshell surface in the existing shell config package, so it
# needs no new packages (common/dependencies/dock.txt): this script restows the
# `quickshell` package to link the new Dock.qml/DockMenuItem.qml files, writes
# the default pinned apps into ~/.config/quickshell-state/settings.json when
# they are missing (DOCK-6, D-146), and reports which default pins resolve to
# installed apps. Idempotent: re-running is safe.
#
# Output is also saved to docs/reports/<date>-dock.txt in the checkout, so the
# run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/dock.txt"
STOW_DIR="${COMMON_DIR}/config"
QS_SRC="${STOW_DIR}/quickshell/.config/quickshell/shell"
STATE_DIR="${HOME}/.config/quickshell-state"
DEFAULT_PINS='["foot","google-chrome","files"]'

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE8_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-dock.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 8 — dock\n'
            printf 'generated: %s\nscript: common/scripts/dock.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE8_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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
[[ -f "${QS_SRC}/Dock.qml" && -f "${QS_SRC}/DockMenuItem.qml" ]] ||
    die "missing Phase 8 dock QML in ${QS_SRC} — run this from a checkout of the repo"
[[ -f "${COMMON_DIR}/config/quickshell/.config/quickshell/shell/shared/Tokens.js" ]] ||
    die "missing shared token module — run this from a checkout of the repo"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root)"
command -v stow >/dev/null 2>&1 || die "stow is missing — install it (part of hyprland.txt)"
command -v jq >/dev/null 2>&1 || die "jq is missing — install it (part of hyprland.txt)"

echo "Phase 8 — dock"
echo

# --- Packages ---------------------------------------------------------------

echo "Packages:"
echo "  none — the dock is a Quickshell surface in the existing shell package"
echo "  (common/dependencies/dock.txt; quickshell and the desktop entries come"
echo "  from Phases 1, 4 and 6)."
echo

# --- Stow package -----------------------------------------------------------

echo "Linking the stow package 'quickshell' into ${HOME} (Dock.qml, DockMenuItem.qml):"
mkdir -p "${HOME}/.config"
stow --restow --target="${HOME}" --dir="${STOW_DIR}" quickshell
printf '  %s -> %s\n' "${HOME}/.config/quickshell/shell/Dock.qml" \
    "$(readlink -f "${HOME}/.config/quickshell/shell/Dock.qml")"
printf '  %s -> %s\n' "${HOME}/.config/quickshell/shell/DockMenuItem.qml" \
    "$(readlink -f "${HOME}/.config/quickshell/shell/DockMenuItem.qml")"
printf '  %s -> %s\n' "${HOME}/.config/quickshell/shell/ShellSettings.qml" \
    "$(readlink -f "${HOME}/.config/quickshell/shell/ShellSettings.qml")"

# --- Runtime state: default pins (DOCK-6, D-146) ----------------------------

echo
echo "Ensuring the dock pin list in ${STATE_DIR}/settings.json:"
mkdir -p "${STATE_DIR}"
if [[ ! -f "${STATE_DIR}/settings.json" ]]; then
    jq -n --argjson pins "${DEFAULT_PINS}" '{
        transparency: true,
        blur: true,
        reduceMotion: false,
        highContrast: false,
        fontScale: 1.0,
        cursorSize: 24,
        clock24: true,
        timeFormat: "hh:mm",
        secondPrecision: false,
        audioProtection: false,
        audioProtectionMaxIncrease: 10,
        audioProtectionMaxAllowed: 99,
        batteryFullThreshold: 101,
        batteryAutomaticSuspend: true,
        batterySuspendThreshold: 3,
        batterySounds: false,
        uiLanguage: "auto",
        topLeftIcon: "distro",
        barAutoHide: false,
        barBorderless: false,
        barBorder: false,
        barCompactIslands: false,
        barUnreadCount: false,
        barTooltipsClickToShow: false,
        trayMonochromeIcons: true,
        trayInvertPinnedItems: true,
        trayPinnedItems: ["Fcitx"],
        barUtilShowScreenSnip: true,
        barUtilShowColorPicker: false,
        barUtilShowMicToggle: false,
        barUtilShowDarkModeToggle: true,
        barUtilShowPerformanceProfileToggle: false,
        barUtilShowScreenRecord: false,
        workspaceShown: 10,
        workspaceShowAppIcons: true,
        workspaceMonochromeIcons: true,
        workspaceAlwaysShowNumbers: false,
        workspaceShowNumberDelay: 300,
        bgParallaxVertical: false,
        bgParallaxAutoVertical: false,
        bgParallaxEnableWorkspace: false,
        bgParallaxEnableSidebar: false,
        bgParallaxWorkspaceZoom: 1.07,
        bgParallaxWidgetsFactor: 1.2,
        bgClockEnable: true,
        bgClockShowOnlyWhenLocked: false,
        bgClockPlacementStrategy: "leastBusy",
        bgClockX: 100,
        bgClockY: 100,
        bgClockStyle: "cookie",
        bgClockStyleLocked: "cookie",
        bgCookieAiStyling: false,
        bgCookieSides: 14,
        bgCookieDialNumberStyle: "full",
        bgCookieHourHandStyle: "fill",
        bgCookieMinuteHandStyle: "medium",
        bgCookieSecondHandStyle: "dot",
        bgCookieDateStyle: "bubble",
        bgCookieTimeIndicators: true,
        bgCookieHourMarks: false,
        bgCookieDateInClock: true,
        bgCookieConstantlyRotate: false,
        bgCookieUseSineCookie: false,
        bgDigitalAdaptiveAlignment: true,
        bgDigitalShowDate: true,
        bgDigitalAnimateChange: true,
        bgDigitalVertical: false,
        bgDigitalFontFamily: "Google Sans Flex",
        bgDigitalFontWeight: 350,
        bgDigitalFontSize: 90,
        bgDigitalFontWidth: 100,
        bgDigitalFontRoundness: 0,
        bgClockQuoteEnable: false,
        bgClockQuoteText: "",
        bgWeatherEnable: false,
        bgWeatherPlacementStrategy: "free",
        bgWeatherX: 400,
        bgWeatherY: 100,
        weatherEnableGPS: true,
        weatherCity: "",
        weatherUseUSCS: false,
        weatherFetchInterval: 10,
        wallpaperDir: "'"${HOME}"'/.local/share/wallpapers",
        wallpaper: "",
        ocrTargetLang: "en",
        batteryLowThreshold: 15,
        batteryCriticalThreshold: 7,
        touchpadTapToClick: true,
        touchpadNaturalScroll: true,
        sensitivity: 0,
        repeatRate: 40,
        repeatDelay: 300,
        pinnedApps: $pins
    }' >"${STATE_DIR}/settings.json"
    echo "  settings.json created with the default pins"
elif jq -e 'has("pinnedApps")' "${STATE_DIR}/settings.json" >/dev/null 2>&1; then
    # Pins are stored as desktop entry ids without the `.desktop` suffix
    # (D-151); normalize an older list that still has the suffix.
    current_pins="$(jq -c '.pinnedApps' "${STATE_DIR}/settings.json")"
    normalized_pins="$(jq -c '.pinnedApps | map(sub("\\.desktop$"; ""))' "${STATE_DIR}/settings.json")"
    if [[ "${current_pins}" != "${normalized_pins}" ]]; then
        updated="$(jq '.pinnedApps |= map(sub("\\.desktop$"; ""))' "${STATE_DIR}/settings.json")"
        printf '%s\n' "${updated}" >"${STATE_DIR}/settings.json"
        echo "  pinnedApps normalized to desktop entry ids: ${normalized_pins}"
    else
        echo "  pinnedApps already present: ${current_pins}"
    fi
else
    # In-place write (same inode) so the shell's FileView watcher sees it.
    updated="$(jq --argjson pins "${DEFAULT_PINS}" '.pinnedApps = $pins' "${STATE_DIR}/settings.json")"
    printf '%s\n' "${updated}" >"${STATE_DIR}/settings.json"
    echo "  pinnedApps added with the defaults: ${DEFAULT_PINS}"
fi

# --- Default pins vs installed apps (D-146, D-149) --------------------------

echo
echo "Default pins (docs/what/apps.md, D-146):"
while IFS= read -r pin; do
    [[ -n "${pin}" ]] || continue
    if [[ -f "/usr/share/applications/${pin}.desktop" || -f "${HOME}/.local/share/applications/${pin}.desktop" ]]; then
        echo "  ${pin}: installed — shown in the dock"
    else
        echo "  ${pin}: desktop entry not installed yet — skipped by the dock until installed (D-149, Phase 10)"
    fi
done < <(jq -r '.pinnedApps[]' "${STATE_DIR}/settings.json")

# --- Next steps -------------------------------------------------------------

echo
echo "Dock installed."
echo
echo "Restart the shell so it loads Dock.qml (the shell-start.sh loop restarts"
echo "it automatically while Hyprland runs — D-114):"
echo "  pkill -f 'quickshell -c shell'"
echo "  # or log out and back in"
echo
echo "Then verify (from foot, Super+Return):"
echo "  cd $(printf '%q' "${REPO_ROOT}")"
echo "  bash common/scripts/verify-dock.sh   # automated checks (incl. live session checks)"
echo "  bash common/scripts/dock-checks.sh   # interactive checks (DOCK-1…7)"
echo
echo "Dock behaviour:"
echo "  - move the pointer to the bottom edge of the primary display to reveal it;"
echo "    it hides again when the pointer leaves"
echo "  - left click launches a stopped app or focuses/cycles its windows;"
echo "    right click pins/unpins or closes all windows of the app"
echo "  - it stays hidden while a window is fullscreen on its monitor (D-71)"
