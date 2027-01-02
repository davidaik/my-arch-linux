#!/usr/bin/env bash
# verify-shell.sh — check Phase 6 (Quickshell shell core)
#
# Decisions: D-07, D-09, D-20, D-26, D-28, D-35, D-37, D-71, D-112…D-123
# (Phase 6 HOW decisions), D-186 (bundled icon set, Phase 11).
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash verify.sh                                 # entry point — Phases 1–6
#   bash common/scripts/verify-shell.sh            # this script directly
#   # inside the Hyprland session (foot): the live shell checks run too
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero if
# any fail. Checks the shell packages, tools, UPower service, stow symlinks into
# the repo, the shared design-token module and widget primitives, the static
# properties of every shell QML surface (bar, fullscreen hiding, launcher,
# notification daemon + popups + history, OSD, overview, cheatsheet, media
# controls, clipboard), the Hyprland keybinds/autostart/media-key and shell
# start scripts. Inside a running Hyprland session it also checks the shell
# process, IPC target, notification daemon ownership, bar layer surfaces and
# the clipboard watchers.
# Lists the interactive checks that remain (shell-checks.sh).
#
# Output is also saved to docs/reports/<date>-verify-shell.txt in the
# checkout, so the run can be committed and reviewed. NO_REPORT=1 skips this;
# REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/shell.txt"
STOW_DIR="${COMMON_DIR}/config"
QS_REPO="${STOW_DIR}/quickshell/.config/quickshell"
QS_HOME="${HOME}/.config/quickshell"
HYPR_DIR="${HOME}/.config/hypr"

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

if [[ -z "${PHASE6_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-shell.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 6 — verify Quickshell shell core\n'
            printf 'generated: %s\nscript: common/scripts/verify-shell.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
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

printf 'Verifying Phase 6 — Quickshell shell core\n'
echo

# --- Packages (D-112) -------------------------------------------------------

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
        ok "shell packages installed (${#packages[@]} from shell.txt)"
    else
        bad "shell packages installed (missing: ${missing_pkgs} — run: bash common/scripts/shell.sh)"
    fi
fi

echo
echo "Tools and services:"
for tool in quickshell qs cliphist playerctl wl-paste wl-copy notify-send hyprctl wpctl brightnessctl nmcli bluetoothctl stow btop; do
    check "tool available: ${tool}" command -v "${tool}"
done
if systemctl is-enabled --quiet upower.service 2>/dev/null; then
    ok "upower.service enabled (battery indicator, BAR-11)"
else
    bad "upower.service enabled (run: bash common/scripts/shell.sh)"
fi
if systemctl is-active --quiet upower.service 2>/dev/null; then
    ok "upower.service active"
else
    bad "upower.service active (run: sudo systemctl enable --now upower.service)"
fi
if systemctl is-enabled --quiet power-profiles-daemon.service 2>/dev/null; then
    ok "power-profiles-daemon.service enabled (active profile in the bar, BAR-11)"
else
    note "power-profiles-daemon.service not enabled yet (it is configured in Phase 9; the bar shows the default balanced profile until then)"
fi

# --- Stow links (D-13, D-112, D-113) ----------------------------------------

echo
echo "Stow packages (quickshell, hypr) linked into \$HOME:"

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
    ".config/quickshell/shell/shell.qml|common/config/quickshell/.config/quickshell/shell/shell.qml"
    ".config/quickshell/shell/ShellState.qml|common/config/quickshell/.config/quickshell/shell/ShellState.qml"
    ".config/quickshell/shell/BarWindow.qml|common/config/quickshell/.config/quickshell/shell/BarWindow.qml"
    ".config/quickshell/shell/Bar.qml|common/config/quickshell/.config/quickshell/shell/Bar.qml"
    ".config/quickshell/shell/BarGroup.qml|common/config/quickshell/.config/quickshell/shell/BarGroup.qml"
    ".config/quickshell/shell/BarButton.qml|common/config/quickshell/.config/quickshell/shell/BarButton.qml"
    ".config/quickshell/shell/BarLogoButton.qml|common/config/quickshell/.config/quickshell/shell/BarLogoButton.qml"
    ".config/quickshell/shell/ResourceEntry.qml|common/config/quickshell/.config/quickshell/shell/ResourceEntry.qml"
    ".config/quickshell/shell/UtilButtons.qml|common/config/quickshell/.config/quickshell/shell/UtilButtons.qml"
    ".config/quickshell/shell/IndicatorsButton.qml|common/config/quickshell/.config/quickshell/shell/IndicatorsButton.qml"
    ".config/quickshell/shell/NotificationIndicator.qml|common/config/quickshell/.config/quickshell/shell/NotificationIndicator.qml"
    ".config/quickshell/shell/NetworkIndicator.qml|common/config/quickshell/.config/quickshell/shell/NetworkIndicator.qml"
    ".config/quickshell/shell/BluetoothIndicator.qml|common/config/quickshell/.config/quickshell/shell/BluetoothIndicator.qml"
    ".config/quickshell/shell/XkbIndicator.qml|common/config/quickshell/.config/quickshell/shell/XkbIndicator.qml"
    ".config/quickshell/shell/ScrollHint.qml|common/config/quickshell/.config/quickshell/shell/ScrollHint.qml"
    ".config/quickshell/shell/WorkspaceStrip.qml|common/config/quickshell/.config/quickshell/shell/WorkspaceStrip.qml"
    ".config/quickshell/shell/ActiveWindow.qml|common/config/quickshell/.config/quickshell/shell/ActiveWindow.qml"
    ".config/quickshell/shell/Clock.qml|common/config/quickshell/.config/quickshell/shell/Clock.qml"
    ".config/quickshell/shell/Stats.qml|common/config/quickshell/.config/quickshell/shell/Stats.qml"
    ".config/quickshell/shell/Tray.qml|common/config/quickshell/.config/quickshell/shell/Tray.qml"
    ".config/quickshell/shell/BatteryProfile.qml|common/config/quickshell/.config/quickshell/shell/BatteryProfile.qml"
    ".config/quickshell/shell/BatteryTooltip.qml|common/config/quickshell/.config/quickshell/shell/BatteryTooltip.qml"
    ".config/quickshell/shell/BarTooltip.qml|common/config/quickshell/.config/quickshell/shell/BarTooltip.qml"
    ".config/quickshell/shell/BarTooltipRow.qml|common/config/quickshell/.config/quickshell/shell/BarTooltipRow.qml"
    ".config/quickshell/shell/BarTooltipPage.qml|common/config/quickshell/.config/quickshell/shell/BarTooltipPage.qml"
    ".config/quickshell/shell/ResourceTooltip.qml|common/config/quickshell/.config/quickshell/shell/ResourceTooltip.qml"
    ".config/quickshell/shell/scripts/resource-details.sh|common/config/quickshell/.config/quickshell/shell/scripts/resource-details.sh"
    ".config/quickshell/shell/Launcher.qml|common/config/quickshell/.config/quickshell/shell/Launcher.qml"
    ".config/quickshell/shell/LauncherAppIcon.qml|common/config/quickshell/.config/quickshell/shell/LauncherAppIcon.qml"
    ".config/quickshell/shell/LauncherAppTile.qml|common/config/quickshell/.config/quickshell/shell/LauncherAppTile.qml"
    ".config/quickshell/shell/LauncherHistory.qml|common/config/quickshell/.config/quickshell/shell/LauncherHistory.qml"
    ".config/quickshell/shell/LauncherSectionLabel.qml|common/config/quickshell/.config/quickshell/shell/LauncherSectionLabel.qml"
    ".config/quickshell/shell/LauncherAppRow.qml|common/config/quickshell/.config/quickshell/shell/LauncherAppRow.qml"
    ".config/quickshell/shell/LauncherChip.qml|common/config/quickshell/.config/quickshell/shell/LauncherChip.qml"
    ".config/quickshell/shell/LauncherHero.qml|common/config/quickshell/.config/quickshell/shell/LauncherHero.qml"
    ".config/quickshell/shell/LauncherInput.qml|common/config/quickshell/.config/quickshell/shell/LauncherInput.qml"
    ".config/quickshell/shell/LauncherModel.qml|common/config/quickshell/.config/quickshell/shell/LauncherModel.qml"
    ".config/quickshell/shell/LauncherResultRow.qml|common/config/quickshell/.config/quickshell/shell/LauncherResultRow.qml"
    ".config/quickshell/shell/LauncherResults.qml|common/config/quickshell/.config/quickshell/shell/LauncherResults.qml"
    ".config/quickshell/shell/LauncherShape.qml|common/config/quickshell/.config/quickshell/shell/LauncherShape.qml"
    ".config/quickshell/shell/LauncherShelf.qml|common/config/quickshell/.config/quickshell/shell/LauncherShelf.qml"
    ".config/quickshell/shell/LauncherStage.qml|common/config/quickshell/.config/quickshell/shell/LauncherStage.qml"
    ".config/quickshell/shell/SettingsLauncherPreview.qml|common/config/quickshell/.config/quickshell/shell/SettingsLauncherPreview.qml"
    ".config/quickshell/shell/AppWindows.qml|common/config/quickshell/.config/quickshell/shell/AppWindows.qml"
    ".config/quickshell/shell/NotificationEntry.qml|common/config/quickshell/.config/quickshell/shell/NotificationEntry.qml"
    ".config/quickshell/shell/NotificationPopups.qml|common/config/quickshell/.config/quickshell/shell/NotificationPopups.qml"
    ".config/quickshell/shell/DateTimePanel.qml|common/config/quickshell/.config/quickshell/shell/DateTimePanel.qml"
    ".config/quickshell/shell/NotificationsCard.qml|common/config/quickshell/.config/quickshell/shell/NotificationsCard.qml"
    ".config/quickshell/shell/Osd.qml|common/config/quickshell/.config/quickshell/shell/Osd.qml"
    ".config/quickshell/shell/Overview.qml|common/config/quickshell/.config/quickshell/shell/Overview.qml"
    ".config/quickshell/shell/Cheatsheet.qml|common/config/quickshell/.config/quickshell/shell/Cheatsheet.qml"
    ".config/quickshell/shell/Clipboard.qml|common/config/quickshell/.config/quickshell/shell/Clipboard.qml"
    ".config/quickshell/shell/MediaBar.qml|common/config/quickshell/.config/quickshell/shell/MediaBar.qml"
    ".config/quickshell/shell/MediaControls.qml|common/config/quickshell/.config/quickshell/shell/MediaControls.qml"
    ".config/quickshell/shell/SessionMenu.qml|common/config/quickshell/.config/quickshell/shell/SessionMenu.qml"
    ".config/quickshell/shell/shared/Tokens.js|common/config/quickshell/.config/quickshell/shell/shared/Tokens.js"
    ".config/quickshell/shell/shared/Theme.qml|common/config/quickshell/.config/quickshell/shell/shared/Theme.qml"
    ".config/quickshell/shell/shared/AppIcons.qml|common/config/quickshell/.config/quickshell/shell/shared/AppIcons.qml"
    ".config/quickshell/shell/shared/Icons.qml|common/config/quickshell/.config/quickshell/shell/shared/Icons.qml"
    ".config/quickshell/shell/shared/BundledIcon.qml|common/config/quickshell/.config/quickshell/shell/shared/BundledIcon.qml"
    ".config/quickshell/shell/assets/icons/arch-symbolic.svg|common/config/quickshell/.config/quickshell/shell/assets/icons/arch-symbolic.svg"
    ".config/quickshell/shell/assets/icons/fluent/settings.svg|common/config/quickshell/.config/quickshell/shell/assets/icons/fluent/settings.svg"
    ".config/quickshell/shell/shared/Icon.qml|common/config/quickshell/.config/quickshell/shell/shared/Icon.qml"
    ".config/quickshell/shell/shared/ShellButton.qml|common/config/quickshell/.config/quickshell/shell/shared/ShellButton.qml"
    ".config/quickshell/shell/shared/Card.qml|common/config/quickshell/.config/quickshell/shell/shared/Card.qml"
    ".config/quickshell/shell/shared/Switch.qml|common/config/quickshell/.config/quickshell/shell/shared/Switch.qml"
    ".config/quickshell/shell/shared/Slider.qml|common/config/quickshell/.config/quickshell/shell/shared/Slider.qml"
    ".config/quickshell/shell/shared/ListRow.qml|common/config/quickshell/.config/quickshell/shell/shared/ListRow.qml"
    ".config/quickshell/greeter/shell.qml|common/config/quickshell/.config/quickshell/greeter/shell.qml"
    ".config/hypr/modules/keybinds.lua|common/config/hypr/.config/hypr/modules/keybinds.lua"
    ".config/hypr/modules/autostart.lua|common/config/hypr/.config/hypr/modules/autostart.lua"
    ".config/hypr/scripts/media-keys.sh|common/config/hypr/.config/hypr/scripts/media-keys.sh"
    ".config/hypr/scripts/shell-start.sh|common/config/hypr/.config/hypr/scripts/shell-start.sh"
)
stow_bad=0
for entry in "${stow_files[@]}"; do
    rel="${entry%%|*}"
    src="${entry#*|}"
    if ! link_ok "${rel}" "${src}"; then
        bad "symlink ${rel} -> ${src} (run: bash common/scripts/shell.sh)"
        stow_bad=1
    fi
done
(( stow_bad == 0 )) && ok "all ${#stow_files[@]} shell, shared-token and Phase 6 Hyprland config files are stow symlinks into the repo"

if [[ -d "${HOME}/.config/quickshell-state" ]]; then
    ok "~/.config/quickshell-state exists for runtime state (theme, dnd, bar style)"
else
    bad "~/.config/quickshell-state exists (run: bash common/scripts/shell.sh)"
fi

# --- Shared token module and widgets (DESIGN-2, D-27, D-113) ----------------

echo
echo "Design tokens and shared widgets (DESIGN-2, D-27, D-113):"

check "shared token module exists: common/config/quickshell/.../shell/shared/Tokens.js" \
    test -f "${QS_REPO}/shell/shared/Tokens.js"
check "shared Theme singleton exists: shared/Theme.qml" test -f "${QS_REPO}/shell/shared/Theme.qml"
check "shared AppIcons singleton exists: shared/AppIcons.qml (BAR-3, D-179)" \
    test -f "${QS_REPO}/shell/shared/AppIcons.qml"
qml_grep "AppIcons resolves desktop entries before guessing (BAR-3, D-179)" \
    'DesktopEntries\.byId' "${QS_REPO}/shell/shared/AppIcons.qml"
qml_grep "AppIcons maps known window classes (Code, footclient, steam_app, BAR-3, D-179)" \
    'visual-studio-code|steam_icon_' "${QS_REPO}/shell/shared/AppIcons.qml"
qml_grep "AppIcons checks the icon theme before returning a name (BAR-3, D-179)" \
    'Quickshell\.iconPath\(name, true\)' "${QS_REPO}/shell/shared/AppIcons.qml"
qml_grep "shared/qmldir declares the AppIcons singleton (D-144, D-179)" \
    'singleton AppIcons 1\.0 AppIcons\.qml' "${QS_REPO}/shell/shared/qmldir"

# --- Bundled icon set (D-186) -----------------------------------------------

echo
echo "Bundled icon set (D-186):"

ICONS="${QS_REPO}/shell/assets/icons"
check "bundled fluent icon directory exists: shell/assets/icons/fluent" test -d "${ICONS}/fluent"
fluent_count="$(find "${ICONS}/fluent" -maxdepth 1 -name '*.svg' 2>/dev/null | wc -l | tr -d ' ')"
if (( fluent_count >= 232 )); then
    ok "bundled fluent SVG icons: ${fluent_count} files (dots-hyprland set, D-186)"
else
    bad "bundled fluent SVG icons: ${fluent_count} found, expected at least 232 (D-186)"
fi
logo_bad=""
for logo in arch fedora nixos cachyos ubuntu debian gentoo manjaro endeavouros linux spark github flatpak; do
    [[ -f "${ICONS}/${logo}-symbolic.svg" ]] || logo_bad+=" ${logo}-symbolic.svg"
done
if [[ -z "${logo_bad}" ]]; then
    ok "bundled distro/brand logos: arch, fedora, nixos, cachyos, ubuntu, debian, gentoo, manjaro, endeavouros, linux, spark, github, flatpak (D-186)"
else
    bad "bundled distro/brand logos missing:${logo_bad} (D-186)"
fi
check "icon set attribution/licence notes: assets/icons/README.md + LICENSE-Fluent-MIT.txt" \
    test -f "${ICONS}/README.md" -a -f "${ICONS}/LICENSE-Fluent-MIT.txt"
check "shared Icons singleton exists: shared/Icons.qml (D-186)" \
    test -f "${QS_REPO}/shell/shared/Icons.qml"
qml_grep "Icons resolves bundled icons inside the shell config root (D-121, D-186)" \
    'Quickshell\.shellPath\("assets/icons"\)' "${QS_REPO}/shell/shared/Icons.qml"
qml_grep "Icons maps the distro logo from /etc/os-release (arch → arch-symbolic, D-186)" \
    'arch-symbolic' "${QS_REPO}/shell/shared/Icons.qml"
qml_grep "Icons accepts the dots topLeftIcon forms: distro or a base name (D-186)" \
    'function logoName' "${QS_REPO}/shell/shared/Icons.qml"
qml_grep "Icons ports dots fluentFromMaterial / guessIconForName for the fluent set (D-186)" \
    'function fluentFromMaterial' "${QS_REPO}/shell/shared/Icons.qml"
qml_grep "Icons guesses a fluent icon for free-form names (D-186)" \
    'function guessIconForName' "${QS_REPO}/shell/shared/Icons.qml"
check "shared BundledIcon widget exists: shared/BundledIcon.qml (D-186)" \
    test -f "${QS_REPO}/shell/shared/BundledIcon.qml"
qml_grep "BundledIcon renders assets/icons SVGs (D-186)" \
    'assets/icons' "${QS_REPO}/shell/shared/BundledIcon.qml"
qml_grep "BundledIcon tints the SVG with the current content colour (D-186)" \
    'colorizationColor' "${QS_REPO}/shell/shared/BundledIcon.qml"
qml_grep "BundledIcon falls back when the logo name is missing (D-186)" \
    'fallback' "${QS_REPO}/shell/shared/BundledIcon.qml"
qml_grep "shared/qmldir declares the Icons singleton (D-144, D-186)" \
    'singleton Icons 1\.0 Icons\.qml' "${QS_REPO}/shell/shared/qmldir"
qml_grep "shared/qmldir declares the BundledIcon widget (D-144, D-186)" \
    'BundledIcon 1\.0 BundledIcon\.qml' "${QS_REPO}/shell/shared/qmldir"
qml_grep "bar logo button shows a bundled logo (D-186)" \
    'BundledIcon' "${QS_REPO}/shell/BarLogoButton.qml"
qml_grep "bar logo button follows ShellSettings.topLeftIcon (D-186)" \
    'Icons\.logoName\(ShellSettings\.topLeftIcon\)' "${QS_REPO}/shell/BarLogoButton.qml"
qml_absent "bar logo button no longer uses the fixed auto_awesome glyph (D-186)" \
    'auto_awesome' "${QS_REPO}/shell/BarLogoButton.qml"
qml_grep "settings persist topLeftIcon with a distro default (D-186)" \
    'topLeftIcon: "distro"' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "settings load and save topLeftIcon (D-186)" \
    'topLeftIcon: topLeftIcon' "${QS_REPO}/shell/ShellSettings.qml"
qml_absent "settings UI has no top-left icon control — config-only, like dots (D-186, D-197)" \
    'setTopLeftIcon|topLeftIconDraft' "${QS_REPO}/shell/settings.qml"

for widget in Icon ShellButton Card Switch Slider ListRow; do
    check "shared widget primitive: shared/${widget}.qml" test -f "${QS_REPO}/shell/shared/${widget}.qml"
done

# --- Shared widget library (D-219) ------------------------------------------

echo
echo "Shared widget library (D-219):"

shared_lib_missing=""
for widget in AbstractOverlayWidget AbstractWidget AddressBar AddressBreadcrumb \
    AppIcon Box BoxLayout ButtonGroup ButtonMouseArea CalendarView Circle \
    CircularProgress CliphistImage ClippedFilledCircularProgress \
    ClippedProgressBar Colorizer ContentPage ContentSection ContentSubsection \
    ContentSubsectionLabel CustomIcon DashedBorder DialogButton DialogListItem \
    DirectoryIcon DragManager ErrorShakeAnimation FadeLoader Favicon \
    FloatingActionButton FlowButtonGroup FocusedScrollMouseArea \
    FullscreenPolkitWindow Graph GroupButton IconAndTextToolbarButton \
    IconToolbarButton KeyboardKey LightDarkPreferenceButton MaskMultiEffect \
    MaterialCookie MaterialLoadingIndicator MaterialShape \
    MaterialShapeWrappedMaterialSymbol MaterialSymbol MaterialTextArea \
    MaterialTextField MenuButton MorphButton NavigationRail NavigationRailButton \
    NavigationRailExpandButton NavigationRailTabArray NotificationActionButton \
    NotificationAppIcon NotificationGroup NotificationGroupExpandButton \
    NotificationItem NotificationListView OptionalMaterialSymbol PagePlaceholder \
    Pill PointingHandInteraction PointingHandLinkHover PopupToolTip Revealer \
    RippleButton RippleButtonWithIcon RoundCorner ScrollEdgeFade SecondaryTabBar \
    SecondaryTabButton SelectionDialog SelectionGroupButton SineCookie \
    SwipeDismiss SqueezedAnnotationStyledText StateLayer StateOverlay StyledBlurEffect \
    StyledComboBox StyledDropShadow StyledFlickable StyledImage \
    StyledIndeterminateProgressBar StyledListView StyledProgressBar \
    StyledRadioButton StyledRectangle StyledRectangularShadow StyledScrollBar \
    StyledSlider StyledSpinBox StyledSwitch StyledText StyledTextArea \
    StyledTextInput StyledToolTipContent ThumbnailImage Toolbar ToolbarButton \
    ToolbarPairedFab ToolbarTabBar ToolbarTabButton ToolbarTextField \
    VerticalButtonGroup VibrantToolbarButton WaveVisualizer WavyLine WeekRow \
    WidgetCanvas WindowDialog; do
    [[ -f "${QS_REPO}/shell/shared/${widget}.qml" ]] || shared_lib_missing+=" ${widget}.qml"
done
if [[ -z "${shared_lib_missing}" ]]; then
    ok "shared widget library covers every dots-hyprland modules/common/widgets widget (D-219)"
else
    bad "shared widget library missing:${shared_lib_missing} (D-219)"
fi
check "shared MaterialShapes.js geometry module exists (D-219)" \
    test -f "${QS_REPO}/shell/shared/MaterialShapes.js"
shared_count="$(find "${QS_REPO}/shell/shared" -maxdepth 1 -name '*.qml' | wc -l | tr -d ' ')"
if (( shared_count >= 139 )); then
    ok "shared widget count: ${shared_count} QML components declared in shared/qmldir (D-219)"
else
    bad "shared widget count: ${shared_count} found, expected at least 139 (D-219)"
fi
qmldir_missing=""
while IFS= read -r qmlfile; do
    base="$(basename "${qmlfile}")"
    grep -qE "[[:space:]]${base}([[:space:]]|$)" "${QS_REPO}/shell/shared/qmldir" \
        || qmldir_missing+=" ${base}"
done < <(find "${QS_REPO}/shell/shared" -maxdepth 1 -name '*.qml' | sort)
if [[ -z "${qmldir_missing}" ]]; then
    ok "shared/qmldir declares every shared component (D-144, D-219)"
else
    bad "shared/qmldir missing:${qmldir_missing} (D-144, D-219)"
fi

# Root duplicates were moved into the shared library (D-219).
for dup in RoundCorner FadeLoader ShapeCookie ShapeSineCookie RingProgress BackgroundShapes.js; do
    check "superseded root copy removed: shell/${dup} (D-219)" \
        test ! -e "${QS_REPO}/shell/${dup}"
done

# Same widget usage as dots-hyprland across the shell surfaces (D-219).
qml_grep "settings pages use SettingsPage and SettingsGroup (D-316)" \
    'SettingsGroup \{' "${QS_REPO}/shell/settings.qml"
qml_grep "settings navigation uses SettingsNavItem (D-316)" \
    'SettingsNavItem \{' "${QS_REPO}/shell/settings.qml"
qml_grep "settings buttons use the shared MorphButton (D-308, D-316)" \
    'MorphButton \{' "${QS_REPO}/shell/settings.qml"
qml_grep "settings uses the compact dark/light tiles like dots QuickConfig SmallLightDarkPreferenceButton (D-219)" \
    'component LightDarkButton|dark_mode' "${QS_REPO}/shell/settings.qml"
qml_grep "settings hides the rail labels inside visualWidth (D-219)" \
    'implicitWidth: root\.baseSize' "${QS_REPO}/shell/shared/NavigationRailButton.qml"
qml_grep "settings page column is capped at 720 px (D-316)" \
    'Tokens\.settingsColumnWidth' "${QS_REPO}/shell/settings.qml"
qml_grep "ConfigSelectionArray builds on SelectionGroupButton (D-219)" \
    'SelectionGroupButton' "${QS_REPO}/shell/shared/ConfigSelectionArray.qml"
qml_grep "StyledSlider end dot follows the slider maximum (D-219)" \
    'stopIndicatorValues: \[to\]' "${QS_REPO}/shell/shared/StyledSlider.qml"
qml_grep "ConfigSlider builds on StyledSlider (D-219)" \
    'StyledSlider' "${QS_REPO}/shell/shared/ConfigSlider.qml"
qml_grep "ConfigSection/ConfigSubsection delegate to ContentSection/ContentSubsection (D-219)" \
    'ContentSection' "${QS_REPO}/shell/shared/ConfigSection.qml"
qml_grep "control-center uses StyledRectangularShadow (D-219)" \
    'StyledRectangularShadow' "${QS_REPO}/shell/ControlCenter.qml"
qml_grep "notification list uses NotificationListView (D-219, D-311)" \
    'NotificationListView' "${QS_REPO}/shell/NotificationsCard.qml"
qml_grep "notification popups use NotificationListView (D-219, D-313)" \
    'NotificationListView' "${QS_REPO}/shell/NotificationPopups.qml"
qml_grep "left sidebar toolbar uses Toolbar/ToolbarTabBar (D-219)" \
    'ToolbarTabBar' "${QS_REPO}/shell/SidebarLeftContent.qml"
qml_grep "calendar card uses CalendarView (D-219)" \
    'CalendarView' "${QS_REPO}/shell/CalendarCard.qml"
qml_grep "OSD and media controls use StyledProgressBar (D-219)" \
    'StyledProgressBar' "${QS_REPO}/shell/Osd.qml"
qml_grep "media controls use StyledProgressBar (D-219)" \
    'StyledProgressBar' "${QS_REPO}/shell/MediaControls.qml"
qml_grep "password dots use MaterialShape (D-219)" \
    'MaterialShape' "${QS_REPO}/shell/PasswordDots.qml"
qml_grep "bar resource/media rings use ClippedFilledCircularProgress (D-219)" \
    'ClippedFilledCircularProgress' "${QS_REPO}/shell/ResourceEntry.qml"
qml_grep "translator selection dialog uses SelectionDialog (D-219)" \
    'SelectionDialog' "${QS_REPO}/shell/TranslatorSelectionDialog.qml"
qml_grep "clipboard uses CliphistImage (D-219)" \
    'CliphistImage' "${QS_REPO}/shell/Clipboard.qml"
qml_grep "cookie clock uses MaterialCookie/SineCookie (D-219)" \
    'MaterialCookie' "${QS_REPO}/shell/CookieClock.qml"
qml_grep "settings forces the dots Basic Qt Quick Controls style (D-219)" \
    'QT_QUICK_CONTROLS_STYLE=Basic' "${QS_REPO}/shell/settings.qml"
qml_grep "shell forces the dots Basic Qt Quick Controls style (D-219)" \
    'QT_QUICK_CONTROLS_STYLE=Basic' "${QS_REPO}/shell/shell.qml"
qml_grep "SelectionGroupButton gap is boolean, not 4 px per label character (D-219)" \
    '4 \* \(root\.buttonText && root\.buttonText\.length > 0 \? 1 : 0\)' "${QS_REPO}/shell/shared/SelectionGroupButton.qml"
qml_grep "NavigationRailButton expanded highlight spans the full button (D-219)" \
    'anchors\.top: buttonContent\.top' "${QS_REPO}/shell/shared/NavigationRailButton.qml"
check "RippleButton inherits the Basic button padding like dots (D-219)" \
    bash -c "! grep -qE '^[[:space:]]*padding: 0' '${QS_REPO}/shell/shared/RippleButton.qml'"
check "GroupButton inherits the Basic button padding like dots (D-219)" \
    bash -c "! grep -qE '^[[:space:]]*padding: 0' '${QS_REPO}/shell/shared/GroupButton.qml'"
check "BatteryProfile avoids a signal-like property name (D-120)" \
    bash -c "! grep -qE '^[[:space:]]*(readonly )?property [A-Za-z0-9_]+ on[A-Z]' '${QS_REPO}/shell/BatteryProfile.qml'"
check "greeter uses the shared token module (no local Tokens.js copy)" \
    test ! -f "${QS_REPO}/greeter/Tokens.js"

qml_grep "greeter imports shared/Tokens.js (inside its config root — D-121)" \
    'import "shared/Tokens\.js" as Tokens' "${QS_REPO}/greeter"
qml_grep "shell imports shared/Tokens.js (inside its config root — D-121)" \
    'import "shared/Tokens\.js" as Tokens' "${QS_REPO}/shell"
qml_grep "shell imports the shared widgets from inside its config root (D-121)" \
    'import "shared"' "${QS_REPO}/shell"
qml_grep "tokens: Material 3 role set (m3primary…)" 'm3primary' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: layered surface aliases (colLayer0/1/2)" 'colLayer2Border' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: default primary #8FCFD9 (D-95)" 'primary: "#8FCFD9"' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: light palette generated too (DESIGN-4)" 'lightRoles' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: auto transparency formula (D-48)" '0\.5768' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: radii 12/17/23/30/full (D-23)" 'radiusFull = 9999' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: touch target 44 px (DESIGN-15)" 'touchTarget = 44' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: main font Google Sans Flex (D-24, D-171)" \
    'fontMain = "Google Sans Flex"' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: title font Google Sans Flex (D-24, D-171)" \
    'fontTitle = "Google Sans Flex"' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: numbers font Google Sans Flex (D-24, D-171)" \
    'fontNumbers = "Google Sans Flex"' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: expressive font Space Grotesk (D-24, D-171)" \
    'fontExpressive = "Space Grotesk"' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: reading font Readex Pro (D-24, D-171)" \
    'fontReading = "Readex Pro"' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: monospace font JetBrains Mono NF (D-24)" \
    'fontMono = "JetBrainsMono NF"' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: icon font Material Symbols Rounded (D-24)" \
    'fontIcon = "Material Symbols Rounded"' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: bar 40 px + 5 px gap / popup 410 / OSD 180 / media 440×160 / search 360 (D-46)" \
    'popupWidth = 410' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: motion durations 200/350/400/500/650 ms (D-47)" \
    'durationSlowSpatial = 650' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: expressive curves end in the Qt BezierSpline endpoint (D-220)" \
    'curveExpressiveFastSpatial = \[0\.42, 1\.67, 0\.21, 0\.90, 1, 1\]' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "tokens: emphasized half curves for the settings page transition (D-220)" \
    'curveEmphasizedFirstHalf|curveEmphasizedLastHalf' "${QS_REPO}/shell/shared/Tokens.js"
check "tokens: every curve token has the full Qt BezierSpline point list (>= 6 values — D-220)" \
    bash -c 'awk -F"[][]" "/^var curve/ { n = split(\$2, a, \",\"); if (n < 6) { print \$0; bad = 1 } } END { exit bad }" "$1"' _ "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "Theme reads the generated palette files (palette-dark/light.json, DESIGN-4)" \
    'palette-dark\.json' "${QS_REPO}/shell/shared/Theme.qml"
qml_grep "Theme defaults to dark (D-18)" 'property bool isDark: true' "${QS_REPO}/shell/shared/Theme.qml"
if grep -REqs -- '(color|Color)[[:space:]]*:[[:space:]]*"#' "${QS_REPO}/shell"; then
    bad "no literal colours in shell components (use Theme.c.* tokens only — DESIGN-2)"
else
    ok "no literal colours in shell components (use Theme.c.* tokens only — DESIGN-2)"
fi

# --- QML structural checks --------------------------------------------------

echo
echo "QML structural checks:"
qml_bad=0
for qml in "${QS_REPO}"/shell/*.qml "${QS_REPO}"/shell/shared/*.qml "${QS_REPO}"/greeter/*.qml; do
    [[ -f "${qml}" ]] || continue
    opens="$(tr -cd '{' <"${qml}" | wc -c)"
    closes="$(tr -cd '}' <"${qml}" | wc -c)"
    if [[ "${opens}" != "${closes}" ]]; then
        bad "balanced braces in $(basename "${qml}") ({=${opens} }=${closes})"
        qml_bad=1
    fi
done
(( qml_bad == 0 )) && ok "braces balanced in every shell, shared and greeter QML file"

# D-140: a stray suffix glued after a call (e.g. `Theme.fs(...)r`) is a QML
# syntax error that blackholes the whole shell (Failed to load configuration).
if grep -rnE '\)[a-z]{1,4}([[:space:]]*[];},]|[[:space:]]*$)' \
    "${QS_REPO}"/shell/*.qml "${QS_REPO}"/shell/shared/*.qml "${QS_REPO}"/greeter/*.qml 2>/dev/null |
    grep -vE '^[^:]+:[0-9]+:[[:space:]]*(//|\*)' >/dev/null; then
    bad "QML: stray suffix glued to a token (D-140)"
else
    ok "QML: no stray suffix glued to a token (D-140)"
fi

# Positioner items (Row, Column, Flow, Grid) compute implicitWidth/implicitHeight
# as read-only properties; assigning them fails to load the file (D-122).
positioner_bad=0
for qml in "${QS_REPO}"/shell/*.qml "${QS_REPO}"/shell/shared/*.qml "${QS_REPO}"/greeter/*.qml; do
    [[ -f "${qml}" ]] || continue
    if ! awk '
        /^[[:space:]]*(Row|Column|Flow|Grid)[[:space:]]*\{$/ {
            match($0, /^[[:space:]]*/)
            base = substr($0, 1, RLENGTH)
            inblock = 1
            next
        }
        inblock {
            if ($0 == base "}") { inblock = 0; next }
            if (index($0, base "    implicitWidth:") == 1 \
                || index($0, base "    implicitHeight:") == 1) {
                printf "  %s[%d]: read-only implicit size on a positioner: %s\n", FILENAME, FNR, $0
                bad = 1
            }
        }
        END { exit bad }
    ' "${qml}" >&2; then
        positioner_bad=1
    fi
done
(( positioner_bad == 0 )) && ok "no read-only implicitWidth/implicitHeight on Row/Column/Flow/Grid (D-122)"

# Quickshell blackholes QML imports that leave the config directory (D-121):
# every relative import must stay inside its own config root.
if grep -REs -- '^[[:space:]]*import[[:space:]]+"\.\./' \
    "${QS_REPO}/shell" "${QS_REPO}/greeter" >/dev/null 2>&1; then
    bad "QML imports never leave the config directory (D-121 — no ../ imports)"
else
    ok "QML imports never leave the config directory (D-121 — no ../ imports)"
fi
check "shared design tokens live inside the shell config root (D-121)" \
    test -f "${QS_REPO}/shell/shared/Tokens.js"

# --- Shell root / process (SHELL-1, D-114) ----------------------------------

echo
echo "Shell process and IPC (SHELL-1, SHELL-2, D-114):"

qml_grep "shell entry point is a ShellRoot" 'ShellRoot' "${QS_REPO}/shell/shell.qml"
qml_grep "notification server instantiated (NOTIF-1)" 'NotificationServer' "${QS_REPO}/shell/shell.qml"
qml_grep "notification handler adds notifications to ShellState" 'addNotification\(notification\)' "${QS_REPO}/shell/shell.qml"
qml_grep "IPC target 'shell' for keybinds/scripts" 'target: "shell"' "${QS_REPO}/shell/shell.qml"
qml_grep "IPC toggle exposes the shell surfaces" 'function toggle\(name: string\)' "${QS_REPO}/shell/shell.qml"
qml_grep "IPC osd function (OSD-1)" 'function osd\(kind: string\)' "${QS_REPO}/shell/shell.qml"
qml_grep "one bar per active monitor via Variants over Quickshell.screens (SHELL-3)" \
    'model: Quickshell\.screens' "${QS_REPO}/shell/shell.qml"
for surface in Launcher Overview Cheatsheet Clipboard Osd NotificationPopups DateTimePanel BatteryTooltip ResourceTooltip PanelHost SidebarRight SessionMenu; do
    qml_grep "shell root instantiates ${surface}" "^[[:space:]]*${surface} \{" "${QS_REPO}/shell/shell.qml"
done
qml_grep "shell restart loop runs quickshell -c shell (SHELL-1)" 'quickshell -c shell' "${HOME}/.config/hypr/scripts/shell-start.sh"
qml_grep "shell restart loop restarts after failures while Hyprland runs" 'while true' "${HOME}/.config/hypr/scripts/shell-start.sh"
qml_grep "shell restart loop waits between restarts" 'sleep 1' "${HOME}/.config/hypr/scripts/shell-start.sh"
qml_grep "Hyprland autostart starts the shell (SESSION-5, SHELL-1)" \
    'shell-start\.sh' "${HYPR_DIR}/modules/autostart.lua"
check "shell-start.sh passes bash syntax check" \
    bash -n "${HOME}/.config/hypr/scripts/shell-start.sh"

# --- Bar (BAR-1…14, SHELL-3, D-20, D-71, D-170) -----------------------------

echo
echo "Bar (BAR-1…14, D-170 — dots-hyprland bar):"
qml_grep "bar is a layer-shell PanelWindow anchored to the top edge" \
    'anchors \{' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "bar anchors follow the configured edge (top default, bottom/left/right — D-195)" \
    'win.vertical \? true : !win.bottom' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "vertical bar anchors top and bottom so it fills the screen height (D-195)" \
    'bottom: win.vertical \? true : win.bottom' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "bar position tokens top/bottom/left/right (SETTINGS-2, D-195)" \
    'barPositionTop = "top"' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "bar position lives in ShellState (SETTINGS-2, D-195)" \
    'barPosition: Tokens\.barDefaultPosition' "${QS_REPO}/shell/ShellState.qml"
qml_grep "bar position persists in shell.json (SETTINGS-3, D-195)" \
    'barPosition: barPosition' "${QS_REPO}/shell/ShellState.qml"
qml_grep "vertical bar layout is in Bar.qml (SETTINGS-2, D-195)" \
    'verticalContent' "${QS_REPO}/shell/Bar.qml"
qml_grep "bar components support the vertical layout (D-195)" \
    'property bool vertical' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "popup panels follow the bar edge (D-195)" \
    'barZone' "${QS_REPO}/shell/PanelHost.qml"
qml_grep "bar reserves its space with exclusiveZone (BAR-1)" \
    'exclusiveZone' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "bar window height follows the hug/float/plain style tokens (BAR-1, D-170)" \
    'barWindowHeight\(ShellState\.barStyle, ShellState\.barCompact\)' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "bar exclusive zone follows the corner style (BAR-1, D-170)" \
    'barExclusiveZone\(ShellState\.barStyle, ShellState\.barCompact\)' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "bar input mask covers only the surface (BAR-1, D-170)" \
    'mask: Region' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "bar hides while a window is fullscreen on that monitor (BAR-14, D-71)" \
    'hasFullscreen' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "bar exclusive zone drops to 0 while hidden (BAR-14)" \
    'fullscreenOnMonitor \? 0' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "bar style (hug default, float, plain) lives in ShellState (D-20, D-170)" \
    'barStyle: Tokens\.barDefaultStyle' "${QS_REPO}/shell/ShellState.qml"
qml_grep "bar corner styles hug/float/plain are tokens (BAR-1, D-170)" \
    'barStyleHug = "hug"' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "islands bar style is a token (BAR-1, D-324)" \
    'barStyleIslands = "islands"' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "islands style draws no bar surface (BAR-1, D-324)" \
    'visible: !bar\.islands' "${QS_REPO}/shell/Bar.qml"
qml_grep "islands style draws every group as a layer-0 pill (BAR-1, D-324)" \
    'root\.hovered \? Theme\.c\.colLayer0Hover : Theme\.c\.colLayer0$' "${QS_REPO}/shell/BarGroup.qml"
qml_grep "compact islands apply to the islands style only (BAR-1, D-331)" \
    'barCompact: Tokens\.barIsIslands\(barStyle\)' "${QS_REPO}/shell/ShellState.qml"
qml_grep "compact islands have the height of a Float group (BAR-1, D-331)" \
    'return compact \? barGroupHeight : barHeight' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "islands have circular ends, compact too (BAR-1, D-324, D-331)" \
    'radius: root\.island \? root\.thickness / 2' "${QS_REPO}/shell/BarGroup.qml"
qml_grep "compact islands hide the app name in the title (BAR-2, D-331)" \
    'visible: !ShellState\.barCompact' "${QS_REPO}/shell/ActiveWindow.qml"
for file in Bar.qml BarGroup.qml; do
    qml_grep "${file}: the border follows its setting (BAR-1, D-325)" \
        'border\.width: .*ShellSettings\.barBorder$' "${QS_REPO}/shell/${file}"
done
qml_grep "hug style draws 23 px rounded bottom corners (BAR-1, D-170)" \
    'RoundCorner' "${QS_REPO}/shell/Bar.qml"
qml_grep "hug corner decorators below the bar use the strip's TopLeft/TopRight corners (D-174)" \
    'RoundCorner\.Corner\.TopLeft' "${QS_REPO}/shell/Bar.qml"
qml_grep "hug corner decorators on the right use TopRight (D-174)" \
    'RoundCorner\.Corner\.TopRight' "${QS_REPO}/shell/Bar.qml"
qml_grep "hug corner decorators cover all four bar edges (D-174, D-195)" \
    'hugCornerStart|hugCornerEnd' "${QS_REPO}/shell/Bar.qml"
qml_grep "hug corners swap to BottomLeft/BottomRight for a bottom bar (D-195)" \
    'RoundCorner\.Corner\.Bottom' "${QS_REPO}/shell/Bar.qml"
qml_grep "screen corners overlay is instantiated by the shell (SETTINGS-2, D-195)" \
    '^[[:space:]]*ScreenCorners \{' "${QS_REPO}/shell/shell.qml"
for corner in TopLeft TopRight BottomLeft BottomRight; do
    qml_grep "screen corners draw the ${corner} corner (D-195)" \
        "corner: RoundCorner\\.Corner\\.${corner}" "${QS_REPO}/shell/ScreenCorners.qml"
done
qml_grep "screen corners follow fakeScreenRounding and hide while fullscreen (SETTINGS-2, D-195)" \
    'fakeScreenRounding === 2' "${QS_REPO}/shell/ScreenCorners.qml"
qml_grep "screen corners sit on the overlay layer with an empty input mask (D-195)" \
    'WlrLayer\.Overlay' "${QS_REPO}/shell/ScreenCorners.qml"
qml_grep "screen corners mask the corner-open interaction area (D-195, D-205)" \
    'mask: Region|cornerOpenEnable|toggleSidebarLeft' "${QS_REPO}/shell/ScreenCorners.qml"
qml_grep "fakeScreenRounding setting lives in ShellSettings (SETTINGS-2, D-195)" \
    'fakeScreenRounding: 2' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "bar uses grouped panels (BAR-4, D-170)" \
    'BarGroup \{' "${QS_REPO}/shell/Bar.qml"
qml_grep "media + resources group is 360 px wide (BAR-4, D-170, D-309)" \
    'barGroupSideWidth' "${QS_REPO}/shell/Bar.qml"
qml_grep "left side is a logo button that opens the launcher (BAR-2, D-170)" \
    'toggleOverlay\("launcher"\)' "${QS_REPO}/shell/Bar.qml"
qml_grep "shell dispatches through Lua when Hyprland runs a Lua config (BAR-3, OV-2, D-123)" \
    'Hyprland\.usingLua' "${QS_REPO}/shell/ShellState.qml"
qml_grep "workspace focus uses the Lua focus dispatcher (BAR-3, D-123)" \
    'hl\.dsp\.focus\(\{ workspace' "${QS_REPO}/shell/ShellState.qml"
qml_grep "workspace wheel switches the bar's own monitor (BAR-3, D-330)" \
    'focusMonitorWorkspace\(root\.monitor, slot\)' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "monitor focus uses the Lua focus dispatcher (BAR-3, OV-2, D-123)" \
    'hl\.dsp\.focus\(\{ monitor' "${QS_REPO}/shell/ShellState.qml"
qml_grep "window focus uses the Lua focus dispatcher (OV-2, D-123)" \
    'hl\.dsp\.focus\(\{ window' "${QS_REPO}/shell/ShellState.qml"
qml_grep "window address gets the 0x prefix Hyprland expects (OV-2, D-123)" \
    '"0x" \+ addr' "${QS_REPO}/shell/ShellState.qml"
# The legacy hyprlang fallbacks live in ShellState.qml only (used when the
# Hyprland config is not Lua); no surface may bypass the ShellState helpers.
if grep -REqs --exclude='ShellState.qml' -- \
    'Hyprland\.dispatch\("(workspace|focusmonitor|focuswindow) ' \
    "${QS_REPO}/shell"; then
    bad "shell surfaces dispatch focus only through ShellState helpers (D-123)"
else
    ok "shell surfaces dispatch focus only through ShellState helpers (D-123)"
fi
qml_grep "workspace strip has one slot per workspace on every monitor (BAR-3, SHELL-3)" \
    'monitor\.activeWorkspace' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "workspace strip renders ten 26 px slots (BAR-3, D-170)" \
    'barWorkspaceCount = 10' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "workspace slot click switches workspace (BAR-3)" \
    'ShellState\.focusMonitorWorkspace\(' "${QS_REPO}/shell/WorkspaceStrip.qml"
for f in WorkspaceStrip ActiveWindow Overview Background; do
    qml_grep "${f} shows the monitor's own workspace numbers (SHELL-3, D-330)" \
        'ShellState\.workspaceSlot\(' "${QS_REPO}/shell/${f}.qml"
done
qml_grep "workspace slots show the biggest-window app icon or a dot (BAR-3, D-170)" \
    'appIconFor' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "workspace biggest window is picked by client area (BAR-3, D-179)" \
    'Number\(size\[0\]\) \* Number\(size\[1\]\)' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "workspace app icons resolve the class through AppIcons.guessIcon (BAR-3, D-179)" \
    'AppIcons\.guessIcon\(' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "occupied workspaces share a merged pill and active a primary pill (BAR-3, D-170)" \
    'colSecondaryContainerMuted' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "active workspace pill and hover highlight stretch to their slot (BAR-3, D-332)" \
    'barWorkspaceTrailDuration' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "occupied workspace pills are persistent, so they animate (BAR-3, D-332)" \
    'root\.occupiedSlots\[index - 1\]' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "dots and numbers turn on-primary under the active pill (BAR-3, D-332)" \
    'maskSource: labels' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "workspace app icons shrink into the corner while Super is held (BAR-3, D-332)" \
    'barWorkspaceIconShrunkMargin' "${QS_REPO}/shell/WorkspaceStrip.qml"
if grep -E 'duration:' "${QS_REPO}/shell/WorkspaceStrip.qml" | grep -qv 'Theme\.motion('; then
    bad "workspace animations respect Reduce motion (BAR-3, D-332)"
else
    ok "workspace animations respect Reduce motion (BAR-3, D-332)"
fi
qml_grep "workspace right click toggles the overview (BAR-3, D-170)" \
    'toggleOverlay\("overview"\)' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "active window shows the app id and title on two lines (BAR-2, D-170)" \
    'appId' "${QS_REPO}/shell/ActiveWindow.qml"
qml_grep "active window title follows the toplevel title (BAR-2)" \
    '\.title' "${QS_REPO}/shell/ActiveWindow.qml"
qml_grep "active window uses the dots -4 px line spacing token (BAR-2, D-170, D-243)" \
    'barActiveWindowGap = -4' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "active window column uses the -4 px token (BAR-2, D-170, D-243)" \
    'Tokens\.barActiveWindowGap' "${QS_REPO}/shell/ActiveWindow.qml"
qml_grep "bar text uses StyledText vertical alignment and NativeRendering (D-243)" \
    'verticalAlignment: Text\.AlignVCenter' "${QS_REPO}/shell/shared/StyledText.qml"
qml_grep "StyledText numeric text leaves variable axes empty for dots weight parity (D-243)" \
    '\? \(\{\}\)' "${QS_REPO}/shell/shared/StyledText.qml"
qml_grep "clock uses StyledText for time and date (BAR-4, D-243)" \
    'StyledText \{' "${QS_REPO}/shell/Clock.qml"
qml_grep "clock honours the configured time format and date (BAR-4, D-196)" \
    'clockFormat|timeFormat' "${QS_REPO}/shell/Clock.qml"
qml_grep "clock date shows weekday, day/month (BAR-4, D-170)" \
    'ddd, dd/MM' "${QS_REPO}/shell/Clock.qml"
qml_grep "clock separates time and date with a bullet (BAR-4, D-170)" \
    '"•"' "${QS_REPO}/shell/Clock.qml"
qml_grep "system tray uses SystemTray.items (BAR-5)" \
    'SystemTray\.items' "${QS_REPO}/shell/Tray.qml"
qml_grep "tray click opens the item menu (BAR-5)" \
    '\.display\(' "${QS_REPO}/shell/TrayItem.qml"
qml_grep "tray uses 20 px icons with 15 px spacing and a bullet separator (BAR-5, D-170)" \
    'barTrayIconSize' "${QS_REPO}/shell/TrayItem.qml"
qml_grep "tray icon spacing and bullet separator (BAR-5, D-170)" \
    'barTrayGap|"•"' "${QS_REPO}/shell/Tray.qml"
qml_grep "resources polling follows the Services interval setting (BAR-6, D-212)" \
    'resourcesUpdateInterval|interval: Math.max\(100' "${QS_REPO}/shell/Stats.qml"
qml_grep "resources have the memory ring (BAR-6, D-170)" \
    'iconName: "memory"' "${QS_REPO}/shell/Stats.qml"
qml_grep "resources have the CPU ring (BAR-6, D-170)" \
    'iconName: "planner_review"' "${QS_REPO}/shell/Stats.qml"
qml_grep "network speed shows the faster direction (BAR-6, D-347)" \
    'root\.showUpload = root\.uploadSpeed > root\.downloadSpeed' "${QS_REPO}/shell/Stats.qml"
qml_grep "network speed has an upload arrow (BAR-6, D-347)" \
    'name: "arrow_upward_alt"' "${QS_REPO}/shell/Stats.qml"
qml_grep "network speed has a download arrow (BAR-6, D-347)" \
    'name: "arrow_downward_alt"' "${QS_REPO}/shell/Stats.qml"
qml_grep "network speed arrows sit in a disc like the rings (BAR-6, D-347)" \
    'barNetworkArrowDimmed' "${QS_REPO}/shell/Stats.qml"
if awk '/name: "arrow_upward_alt"/ { net = NR } /iconName: "planner_review"/ { cpu = NR }
        /iconName: "memory"/ { mem = NR }
        END { exit !(net && cpu && mem && net < cpu && cpu < mem) }' "${QS_REPO}/shell/Stats.qml"; then
    ok "order is network speed, CPU, RAM (BAR-6, D-347, D-349)"
else
    bad "order is network speed, CPU, RAM (BAR-6, D-347, D-349)"
fi
qml_grep "resource rings show the usage number (BAR-6, D-170)" \
    'Math\.round\(root\.usage \* 100\)' "${QS_REPO}/shell/ResourceEntry.qml"
qml_grep "CPU percentage reserves the width of two digits (BAR-6, D-349)" \
    'reservedText: "00"' "${QS_REPO}/shell/Stats.qml"
qml_grep "resource percentage applies the reserved width (BAR-6, D-349)" \
    'reservedTextMetrics\.advanceWidth' "${QS_REPO}/shell/ResourceEntry.qml"
for file in Stats ResourceEntry; do
    qml_grep "${file} values share one weight (BAR-6, D-349)" \
        'font\.variableAxes: Tokens\.barResourceNumberAxes' "${QS_REPO}/shell/${file}.qml"
    qml_grep "${file} values have digits of equal width (BAR-6, D-349)" \
        'font\.features: Tokens\.barResourceNumberFeatures' "${QS_REPO}/shell/${file}.qml"
    qml_grep "${file} animates width changes (BAR-6, D-350)" \
        'Behavior on implicitWidth' "${QS_REPO}/shell/${file}.qml"
done
qml_grep "network speed unit is smaller than the value (BAR-6, D-349)" \
    'font\.pixelSize: Theme\.fs\(Tokens\.barResourceUnitSize\)' "${QS_REPO}/shell/Stats.qml"
qml_grep "network speed unit sits on a whole-pixel baseline (BAR-6, D-349)" \
    'y: Math\.round\(speedValue\.baselineOffset\)' "${QS_REPO}/shell/Stats.qml"
qml_grep "resource percentage sits next to its ring (BAR-6, D-349)" \
    'anchors\.left: parent\.left' "${QS_REPO}/shell/ResourceEntry.qml"
qml_grep "resource rings disable progress animation like dots (BAR-6, D-243)" \
    'enableAnimation: false' "${QS_REPO}/shell/ResourceEntry.qml"
qml_grep "media ring disables progress animation like dots (MEDIA-1, D-243)" \
    'enableAnimation: false' "${QS_REPO}/shell/MediaBar.qml"
qml_grep "workspace numbers use the dots shrinking formula via StyledText (BAR-3, D-243)" \
    'barWorkspaceNumberShrink' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "XKB layout code animates changes like dots (BAR-8, D-170, D-243)" \
    'animateChange: true' "${QS_REPO}/shell/XkbIndicator.qml"
qml_grep "util buttons use the dots 12 px small radius (BAR-4, D-170, D-243)" \
    'radius: Tokens\.radiusSmall' "${QS_REPO}/shell/UtilButtons.qml"
qml_grep "tray overflow arrow flips and follows the bar edge like dots (BAR-5, D-243)" \
    'invertSide|rotation: \(ShellState\.panel' "${QS_REPO}/shell/Tray.qml"
qml_grep "battery uses the shared dots ClippedProgressBar (BAR-11, D-170, D-243)" \
    'ClippedProgressBar \{' "${QS_REPO}/shell/BatteryProfile.qml"
qml_grep "battery percentage mask sits inside the 30x18 bar (BAR-11, D-243)" \
    'batteryBar\.valueBarWidth' "${QS_REPO}/shell/BatteryProfile.qml"
qml_grep "battery percentage and charging state from UPower (BAR-11)" \
    'UPower\.displayDevice' "${QS_REPO}/shell/BatteryProfile.qml"
qml_grep "UPower percentage fraction scaled to 0…100 (BAR-11, D-145)" \
    'battery\.percentage \* 100' "${QS_REPO}/shell/BatteryProfile.qml"
qml_grep "battery is a rounded progress bar with a bolt while charging (BAR-11, D-170)" \
    'batteryBar|bolt' "${QS_REPO}/shell/BatteryProfile.qml"
qml_grep "power profile toggle uses PowerProfiles (BAR-11, POWER-2, D-170)" \
    'PowerProfiles\.profile' "${QS_REPO}/shell/UtilButtons.qml"
qml_grep "clock click opens the calendar and notifications panel (BAR-15, D-311)" \
    'openPanel\("notifications", clockGroup\)' "${QS_REPO}/shell/Bar.qml"
qml_grep "vertical clock click opens the same panel (BAR-15, D-311)" \
    'openPanel\("notifications", verticalClock\)' "${QS_REPO}/shell/Bar.qml"
qml_grep "date and time panel has the calendar (BAR-15, D-311)" \
    'CalendarCard \{' "${QS_REPO}/shell/DateTimeTabs.qml"
qml_grep "calendar has a Today button for other months (BAR-15, D-317)" \
    'calendarView\.scrollToToday\(\)' "${QS_REPO}/shell/CalendarCard.qml"
qml_grep "month jumps start from the scroll target (D-317)" \
    'focusedDateAt\(Math\.trunc\(root\.targetWeekDiff\)\)' "${QS_REPO}/shell/shared/CalendarView.qml"
qml_grep "clock panel tabs are connected MorphButtons (D-308, D-317)" \
    'component PanelTabButton: MorphButton' "${QS_REPO}/shell/DateTimeTabs.qml"
qml_grep "date and time panel has the notification list (NOTIF-3, D-311)" \
    'NotificationsCard \{' "${QS_REPO}/shell/DateTimePanel.qml"
qml_grep "battery hover opens the dots BatteryPopup tooltip (BAR-11, POWER-4, D-178)" \
    'showBatteryTooltip' "${QS_REPO}/shell/BatteryProfile.qml"
qml_grep "battery tooltip shows time to empty/full (POWER-4, D-178)" \
    'timeToEmpty|timeToFull' "${QS_REPO}/shell/BatteryTooltip.qml"
qml_grep "battery tooltip shows the charge/discharge rate (POWER-4, D-178)" \
    'changeRate' "${QS_REPO}/shell/BatteryTooltip.qml"
qml_grep "battery tooltip shows battery health (POWER-4, D-178)" \
    'healthPercentage|Health:' "${QS_REPO}/shell/BatteryTooltip.qml"
qml_grep "battery tooltip names the state (Fully charged/Charging/Discharging, D-178)" \
    '"Fully charged"|"Charging"|"Discharging"' "${QS_REPO}/shell/BatteryTooltip.qml"
qml_grep "bar tooltip window has room for its largest page (D-358)" \
    'implicitHeight: largest\("implicitHeight"\)' "${QS_REPO}/shell/BarTooltip.qml"
# The window fills the screen if all four edges are anchored.
if grep -Eqs '^[[:space:]]*(top|bottom|left|right): true' "${QS_REPO}/shell/BarTooltip.qml"; then
    bad "bar tooltip is anchored to the bar edge only (D-344)"
else
    ok "bar tooltip is anchored to the bar edge only (D-344)"
fi
for glide in anchor cardWidth cardHeight; do
    qml_grep "bar tooltip glides to the hovered item: ${glide} (D-358)" \
        "Behavior on ${glide} \{ enabled: root\.gliding" "${QS_REPO}/shell/BarTooltip.qml"
done
qml_grep "bar tooltip glide follows Reduce motion (D-358)" \
    'Theme\.motion\(Tokens\.durationMenu\)' "${QS_REPO}/shell/BarTooltip.qml"
qml_grep "bar tooltip follows the bar position (D-195, D-344)" \
    'barPositionBottom' "${QS_REPO}/shell/BarTooltip.qml"
qml_grep "bar tooltip has the shared shadow (D-344)" \
    'StyledRectangularShadow' "${QS_REPO}/shell/BarTooltip.qml"
qml_grep "bar tooltip blurs its card only (D-320, D-344)" \
    'BackgroundEffect\.blurRegion' "${QS_REPO}/shell/BarTooltip.qml"
for surface in BarTooltip DateTimePanel PanelHost Launcher SidebarRight SidebarLeft; do
    qml_grep "${surface} animates itself (D-357)" \
        'visible: motion\.shown' "${QS_REPO}/shell/${surface}.qml"
    qml_grep "${surface} fades its blur with the surface (D-357)" \
        'HyprlandWindow\.opacity: motion\.fade' "${QS_REPO}/shell/${surface}.qml"
    qml_grep "${surface} blur follows the animated surface (D-357)" \
        'motion\.drawn\(' "${QS_REPO}/shell/${surface}.qml"
done
qml_grep "surface motion follows Reduce motion (D-357)" \
    'Theme\.motion\(open' "${QS_REPO}/shell/shared/SurfaceMotion.qml"
qml_grep "battery tooltip is centred on the indicator (D-178)" \
    'batteryTooltipAnchorX' "${QS_REPO}/shell/BatteryTooltip.qml"
qml_grep "battery tooltip opens on the hovered bar's screen (D-178)" \
    'batteryTooltipScreen' "${QS_REPO}/shell/ShellState.qml"
qml_grep "bar tooltip is masked to its card and never takes focus (SHELL-2, D-178)" \
    'mask: Region' "${QS_REPO}/shell/BarTooltip.qml"
qml_grep "bar tooltip takes no keyboard focus (SHELL-2, D-178)" \
    'WlrKeyboardFocus\.None' "${QS_REPO}/shell/BarTooltip.qml"
for tooltip in BatteryTooltip ResourceTooltip; do
    qml_grep "${tooltip} uses the shared bar tooltip (D-344, D-348)" \
        '^BarTooltip \{' "${QS_REPO}/shell/${tooltip}.qml"
done
qml_grep "hovering the resource group opens its tooltip (BAR-6, D-348, D-358)" \
    'showResourceTooltip' "${QS_REPO}/shell/Stats.qml"
qml_grep "network tooltip shows the download speed (BAR-6, D-348)" \
    'formatSpeed\(root\.stats\.downloadSpeed\)' "${QS_REPO}/shell/ResourceTooltip.qml"
qml_grep "network tooltip shows the upload speed (BAR-6, D-348)" \
    'formatSpeed\(root\.stats\.uploadSpeed\)' "${QS_REPO}/shell/ResourceTooltip.qml"
qml_grep "network tooltip shows the total downloaded (BAR-6, D-348)" \
    'formatBytes\(root\.stats\.lastRxBytes\)' "${QS_REPO}/shell/ResourceTooltip.qml"
qml_grep "network tooltip shows the total uploaded (BAR-6, D-348)" \
    'formatBytes\(root\.stats\.lastTxBytes\)' "${QS_REPO}/shell/ResourceTooltip.qml"
for page in network cpu memory; do
    qml_grep "resource tooltip has a ${page} page (BAR-6, D-358)" \
        "sideOf\(\"${page}\"\)" "${QS_REPO}/shell/ResourceTooltip.qml"
done
qml_grep "resource details are read only while the tooltip is open (BAR-6, D-358)" \
    'running: root\.open' "${QS_REPO}/shell/ResourceTooltip.qml"
check "resource-details.sh passes bash syntax check (D-358)" \
    bash -n "${QS_REPO}/shell/scripts/resource-details.sh"
# Captured first: with pipefail, grep -q would end the script early.
resource_sample="$(bash "${QS_REPO}/shell/scripts/resource-details.sh" 2>/dev/null || true)"
if grep -Eq $'^cpu\t[0-9]+$' <<<"${resource_sample}" \
    && grep -Eq $'^proc\t[0-9]+\t[0-9]+\t[0-9]+\t' <<<"${resource_sample}"; then
    ok "resource-details.sh reports CPU time and processes (BAR-6, D-358)"
else
    bad "resource-details.sh reports CPU time and processes (BAR-6, D-358)"
fi
qml_grep "right indicator cluster shows unread notifications (BAR-12, NOTIF-4, D-170)" \
    'ShellState\.unread' "${QS_REPO}/shell/NotificationIndicator.qml"
qml_grep "notification icon reflects Do Not Disturb (BAR-12, NOTIF-4, D-170)" \
    'notifications_paused' "${QS_REPO}/shell/NotificationIndicator.qml"
qml_grep "unread notification badge can show the count (BAR-12, D-197)" \
    'barUnreadCount|unreadCountText' "${QS_REPO}/shell/NotificationIndicator.qml"
qml_grep "bar auto-hide shifts the bar offscreen from an edge strip (SETTINGS-2, D-197)" \
    'autoHide|hideStrip' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "bar always masks with a stationary item, never the translated bar surface (D-197)" \
    'item: win\.autoHideMaskItem' "${QS_REPO}/shell/BarWindow.qml"
qml_absent "bar mask never points at the moving bar surface (D-197)" \
    'maskItem|item:.*barSurface|maskItem.*barSurface' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "revealed mask sits at the bar resting footprint for both modes (D-197)" \
    'Tokens\.barSurfaceTop|revealedMask' "${QS_REPO}/shell/BarWindow.qml"
qml_absent "bar does not grab input with a window-wide HoverHandler (D-197)" \
    '^[[:space:]]*HoverHandler[[:space:]]*\{' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "auto-hide uses stationary reveal and edge masks (D-197)" \
    'revealedMask|hideStrip' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "auto-hide hover tracking is a NoButton MouseArea enabled with auto-hide (D-197)" \
    'hoverEnabled: win\.autoHide|Qt\.NoButton' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "auto-hide drops the bar's exclusive zone (SETTINGS-2, D-197)" \
    'autoHide \? 0' "${QS_REPO}/shell/BarWindow.qml"
qml_grep "borderless group style turns the group panel transparent (SETTINGS-2, D-197)" \
    'barBorderless' "${QS_REPO}/shell/BarGroup.qml"
qml_grep "borderless bar draws group separators (SETTINGS-2, D-197)" \
    'barBorderless' "${QS_REPO}/shell/Bar.qml"
qml_grep "tray pins items and toggles the overflow panel (BAR-5, SETTINGS-2, D-197)" \
    'unpinnedItems|"tray"' "${QS_REPO}/shell/Tray.qml"
qml_grep "tray overflow panel is hosted by PanelHost (BAR-5, D-197)" \
    'TrayOverflow' "${QS_REPO}/shell/PanelHost.qml"
qml_grep "tray icon monochrome setting (BAR-5, SETTINGS-2, D-197)" \
    'trayMonochromeIcons' "${QS_REPO}/shell/TrayItem.qml"
qml_grep "tray overflow grid (BAR-5, D-197)" \
    'TrayItem' "${QS_REPO}/shell/TrayOverflow.qml"
qml_grep "util buttons show per setting and offer colour picker/mic (BAR-4, D-197)" \
    'barUtilShowScreenSnip|hyprpicker|set-mute' "${QS_REPO}/shell/UtilButtons.qml"
qml_grep "workspace strip follows count, icons, numbers and delay settings (BAR-3, D-197)" \
    'workspaceShown|workspaceShowAppIcons|workspaceMonochromeIcons|workspaceAlwaysShowNumbers|workspaceShowNumberDelay|numberLabel' "${QS_REPO}/shell/WorkspaceStrip.qml"
qml_grep "Super-hold workspace numbers global shortcut (BAR-3, SETTINGS-2, D-197)" \
    'workspaceNumber|superDown' "${QS_REPO}/shell/shell.qml"
qml_grep "battery indicator leaves clicks to the status group (BAR-11, CC-1, D-333)" \
    'acceptedButtons: Qt\.NoButton' "${QS_REPO}/shell/BatteryProfile.qml"
qml_absent "battery tooltip has no click-to-show mode (BAR-11, D-333)" \
    'barTooltipsClickToShow' "${QS_REPO}/shell/BatteryProfile.qml"

# Background layer, parallax and background widgets (SETTINGS-2, THEME-1/5, D-201)
qml_grep "shell renders the wallpaper on a bottom layer named quickshell:background (THEME-1/5, D-201)" \
    'WlrLayer\.Bottom|quickshell:background|ShellSettings\.wallpaper' "${QS_REPO}/shell/Background.qml"
qml_grep "background layer starts with the configured wallpaper and hides while fullscreen (THEME-1/5, D-201)" \
    'fullscreenOnMonitor|visible: !fullscreenOnMonitor' "${QS_REPO}/shell/Background.qml"
qml_grep "parallax supports vertical, workspace, sidebar and zoom (SETTINGS-2, D-201)" \
    'bgParallaxVertical|bgParallaxEnableWorkspace|bgParallaxEnableSidebar|bgParallaxWorkspaceZoom|usedFractionX' "${QS_REPO}/shell/Background.qml"
qml_grep "background widget canvas hosts weather and clock widgets (D-201)" \
    'BackgroundClock|BackgroundWeather|parallaxFactor' "${QS_REPO}/shell/Background.qml"
qml_grep "clock widget renders the cookie clock with digits, marks, hands and date (D-201)" \
    'MaterialCookie|SineCookie|CookieClockTimeColumn|CookieClockMarks|CookieClockHourHand|CookieClockMinuteHand|CookieClockSecondHand|CookieClockDate' "${QS_REPO}/shell/CookieClock.qml"
qml_grep "cookie clock shape is a Canvas rounded star (D-201, D-219)" \
    'fillStar|rounded' "${QS_REPO}/shell/shared/MaterialCookie.qml"
qml_grep "digital clock uses Google Sans Flex variable axes and quote (D-201)" \
    'variableAxes|wdth|ROND|bgClockQuoteText' "${QS_REPO}/shell/ClockDigital.qml"
qml_grep "clock widget switches cookie/digital and quote in ClockContent (D-201)" \
    'bgClockStyle|CookieQuote|ClockDigital' "${QS_REPO}/shell/ClockContent.qml"
qml_grep "weather widget reads the Weather service and weather icons (D-201)" \
    'Weather\.data|getWeatherIcon' "${QS_REPO}/shell/BackgroundWeather.qml"
qml_grep "Weather service fetches wttr.in with curl/jq and GPS position (D-201)" \
    'wttr\.in|PositionSource|weatherEnableGPS|weatherCity|weatherUseUSCS' "${QS_REPO}/shell/Weather.qml"
qml_grep "background widget placement uses leastBusy/mostBusy and free drag (D-201)" \
    'leastBusy|mostBusy|least-busy-region\.py|drag\.target' "${QS_REPO}/shell/BackgroundWidget.qml"
qml_grep "least-busy-region helper uses Pillow and supports --busiest (D-201)" \
    'from PIL import Image|--busiest' "${QS_REPO}/shell/scripts/least-busy-region.py"
qml_grep "background layer is instantiated in the shell (D-201)" \
    'Background \{\}' "${QS_REPO}/shell/shell.qml"
qml_grep "ShellSettings persists the Background tab options (SETTINGS-2, D-201)" \
    'bgParallaxVertical|bgClockStyle|bgWeatherEnable|weatherCity' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "shared FilledTextArea widget for the Quote / Font fields (D-201)" \
    'FilledTextArea' "${QS_REPO}/shell/shared/qmldir"
qml_grep "weather icon map added to Icons (D-201)" \
    'weatherIconMap|getWeatherIcon' "${QS_REPO}/shell/shared/Icons.qml"
qml_absent "hyprpaper removed from autostart (THEME-1/5, D-201)" \
    'hyprpaper' "${STOW_DIR}/hypr/.config/hypr/modules/autostart.lua"
qml_grep "indicator cluster shows muted volume and mic (BAR-8, D-170)" \
    'volume_off|mic_off' "${QS_REPO}/shell/IndicatorsButton.qml"
qml_grep "indicator cluster shows the network and bluetooth state (BAR-7/10, D-170)" \
    'NetworkIndicator|BluetoothIndicator' "${QS_REPO}/shell/IndicatorsButton.qml"
qml_grep "the whole status group opens the control center (BAR-13, D-309)" \
    'onClicked: bar\.openControlCenter\(statusGroup\)' "${QS_REPO}/shell/Bar.qml"
qml_grep "control center opens its panel (BAR-13)" \
    'openPanel\("control"' "${QS_REPO}/shell/Bar.qml"
qml_grep "control center has entry points to the dedicated panels (BAR-7…10/12, D-170)" \
    'openPanelFromCenter' "${QS_REPO}/shell/ControlCenter.qml"
qml_grep "left side wheel changes brightness and right side wheel volume (D-170)" \
    'brightness-up' "${QS_REPO}/shell/Bar.qml"
qml_grep "right side wheel changes volume (D-170)" \
    'volume-up' "${QS_REPO}/shell/Bar.qml"
qml_grep "hover scroll hints are drawn at both bar edges (D-170)" \
    'ScrollHint \{' "${QS_REPO}/shell/Bar.qml"

# Dots layout order: logo · active window · resources · media · workspaces ·
# clock · util buttons · battery · indicator cluster · tray
# --- Interface page parity (SETTINGS-2, SETTINGS-6, D-205) ------------------
echo "Interface page parity checks (SETTINGS-2, SETTINGS-6, D-205):"
for f in Overlay.qml OverlayContent.qml OverlayFrame.qml OverlayTaskbar.qml \
    Crosshair.qml CrosshairContent.qml FloatingImage.qml \
    ImageDownloaderProcess.qml RegionSelector.qml RegionSelection.qml \
    RegionFunctions.qml TargetRegion.qml RectCornersSelectionDetails.qml \
    CircleSelectionDetails.qml CursorGuide.qml OptionsToolbar.qml \
    ScreenshotAction.qml TempScreenshotProcess.qml SidebarLeft.qml \
    SidebarLeftContent.qml TranslatorSidebar.qml; do
    check "D-205 shell file exists: shell/${f}" test -f "${QS_REPO}/shell/${f}"
done
for f in find_regions.py find-regions-venv.sh lens-search.sh keyring-unlock.sh; do
    check "D-205 helper script exists: shell/scripts/${f}" test -f "${QS_REPO}/shell/scripts/${f}"
done
qml_grep "widget overlay is instantiated in the shell (D-205)" \
    'Overlay \{\}' "${QS_REPO}/shell/shell.qml"
qml_grep "region selector is instantiated in the shell (D-205)" \
    'RegionSelector \{\}' "${QS_REPO}/shell/shell.qml"
qml_grep "left sidebar is instantiated in the shell (D-205)" \
    'SidebarLeft \{\}' "${QS_REPO}/shell/shell.qml"
qml_grep "shell exposes a reload IPC for font changes (D-205)" \
    'function reload\(\)|Quickshell\.reload' "${QS_REPO}/shell/shell.qml"
qml_grep "ShellSettings persists the Interface tab options (SETTINGS-6, D-205)" \
    'cheatsheetSuperKey|overlayOpeningZoomAnimation|regionTargetWindows|cornerOpenEnable|fontMainFamily' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "ShellSettings persists the lock, dock, notification and overview options (D-205)" \
    'dockMonochromeIcons|lockUseHyprlock|notifTimeout|osdTimeout|overviewEnable|wallpaperSelectorUseSystemFileDialog' "${QS_REPO}/shell/ShellSettings.qml"
check "Interface page has all its groups (SETTINGS-6, D-205, D-316)" \
    bash -c 'for t in "Settings window" "Cheat sheet" Dock "Popups and on-screen display" Overlay "Region selector" Sidebars Overview "Wallpaper selector" Fonts; do grep -qF "title: Translation.tr(\"$t\")" "$1" || exit 1; done' _ "${QS_REPO}/shell/settings.qml"
qml_grep "cheatsheet uses the symbol maps and font sizes (D-205)" \
    'cheatsheetSuperKey|cheatsheetSplitButtons|cheatsheetKeyFontSize' "${QS_REPO}/shell/Cheatsheet.qml"
qml_grep "dock switches are wired (D-205)" \
    'dockEnable|dockHoverToReveal|dockPinnedOnStartup|dockMonochromeIcons' "${QS_REPO}/shell/Dock.qml"
qml_grep "notifications use the timeout and force monitor settings (D-205)" \
    'notifTimeout|notifForceMonitorEnable|notifForceMonitorName' "${QS_REPO}/shell/NotificationPopups.qml"
qml_grep "OSD uses the timeout setting (D-205)" \
    'ShellSettings\.osdTimeout' "${QS_REPO}/shell/Osd.qml"
qml_grep "overview uses the overview settings (D-205)" \
    'overviewEnable|overviewColumns|overviewOrderRightLeft|overviewScale' "${QS_REPO}/shell/Overview.qml"
qml_grep "ContentSection supports an info tooltip on the section title (D-210, D-219)" \
    'property string tooltip|WhatsThisCursor' "${QS_REPO}/shell/shared/ContentSection.qml"
qml_grep "ConfigSection delegates to the shared ContentSection (D-219)" \
    'ContentSection' "${QS_REPO}/shell/shared/ConfigSection.qml"
qml_grep "Overview hint follows the live keybind (D-210)" \
    'description: root\.overviewHint' "${QS_REPO}/shell/settings.qml"
qml_grep "wallpaper selector opens a native file dialog when configured (D-205)" \
    'FileDialog|wallpaperSelectorUseSystemFileDialog' "${QS_REPO}/shell/WallpaperSelector.qml"
qml_grep "region selector reads its ShellSettings keys (D-205)" \
    'regionTargetWindows|regionSearchUseCircleSelection|regionShowAimLines' "${QS_REPO}/shell/RegionSelection.qml"
qml_grep "control center quick toggles/sliders are config-driven (D-205)" \
    'sidebarQuickToggles|sidebarQuickSlidersEnable|sidebarQuickTogglesStyle' "${QS_REPO}/shell/ControlCenter.qml"
qml_grep "screen corners implement corner-open interaction (D-205)" \
    'cornerOpenEnable|toggleSidebarLeft|cornerOpenClickless' "${QS_REPO}/shell/ScreenCorners.qml"
qml_grep "left sidebar exposes IPC and global shortcuts (D-205)" \
    'target: "sidebarLeft"|sidebarLeftToggle' "${QS_REPO}/shell/SidebarLeft.qml"
qml_grep "left sidebar covers the bar at full height like dots (D-209)" \
    'exclusionMode: ExclusionMode\.Ignore' "${QS_REPO}/shell/SidebarLeft.qml"
qml_absent "left sidebar does not set exclusiveZone (resets exclusionMode to Normal, D-209)" \
    '^[[:space:]]*exclusiveZone:' "${QS_REPO}/shell/SidebarLeft.qml"
for f in TranslatorLanguageSelectorButton.qml TranslatorGroupButton.qml \
    TranslatorTextCanvas.qml TranslatorSelectionDialog.qml \
    TranslatorDialogButton.qml; do
    check "D-214 translator widget exists: shell/${f}" test -f "${QS_REPO}/shell/${f}"
done
qml_grep "translator uses the dots TextCanvas/LanguageSelectorButton/GroupButton widgets (D-214)" \
    'Translator(TextCanvas|LanguageSelectorButton|GroupButton)' "${QS_REPO}/shell/TranslatorSidebar.qml"
qml_grep "translator language picker is a dots SelectionDialog fed by trans -list-languages (D-214)" \
    'trans.*-list-languages|TranslatorSelectionDialog' "${QS_REPO}/shell/TranslatorSidebar.qml"
qml_grep "translator has target/output/source/input order and char counter (D-214)" \
    'targetLanguageButton|outputCanvas|sourceLanguageButton|inputCanvas|charCount' "${QS_REPO}/shell/TranslatorSidebar.qml"
qml_absent "translator no longer uses FilledTextArea or a hard-coded language list (D-214)" \
    'FilledTextArea|languageOptions' "${QS_REPO}/shell/TranslatorSidebar.qml"
qml_grep "ShellSettings persists the translator languages (D-214)" \
    'translatorSourceLanguage|translatorTargetLanguage' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "language picker wraps the shared SelectionDialog (D-214, D-219)" \
    'SelectionDialog \{' "${QS_REPO}/shell/TranslatorSelectionDialog.qml"
qml_grep "Ai service supports Gemini, OpenAI-compatible and Mistral strategies (D-215)" \
    'geminiApiStrategy|openaiApiStrategy|mistralApiStrategy' "${QS_REPO}/shell/Ai.qml"
qml_grep "Ai service reads/writes API keys through KeyringStorage (D-215)" \
    'KeyringStorage\.(keyringData|setNestedField|fetchKeyringData)' "${QS_REPO}/shell/Ai.qml"
qml_grep "KeyringStorage uses secret-tool (libsecret) (D-215)" \
    'secret-tool' "${QS_REPO}/shell/KeyringStorage.qml"
qml_grep "Ai service exposes system prompt, tools, chat persistence and prompt loading (D-215)" \
    'get_shell_config|set_shell_config|run_shell_command' "${QS_REPO}/shell/Ai.qml"
qml_grep "Ai service persists models, temperature and chat state via ShellSettings paths (D-215)" \
    'ShellSettings\.aiModel|ShellSettings\.aiTemperature|ShellSettings\.aiChatPolicy' "${QS_REPO}/shell/Ai.qml"
qml_grep "left sidebar gates the Intelligence (AI Chat) tab on the AI policy (D-215)" \
    'aiChatEnabled|aiChatPolicy.*!==.*0' "${QS_REPO}/shell/SidebarLeftContent.qml"
qml_grep "left sidebar loads the AiChat component (D-215)" \
    'AiChat \{\}' "${QS_REPO}/shell/SidebarLeftContent.qml"
qml_grep "Settings General page has the AI policy selector (D-215)" \
    'Policies|setAiChatPolicy|aiChatPolicy' "${QS_REPO}/shell/settings.qml"
qml_grep "Settings Services page has the AI system prompt section (D-215)" \
    'aiSystemPromptDraft|setAiSystemPrompt' "${QS_REPO}/shell/settings.qml"
qml_grep "ShellSettings persists the AI options (D-215)" \
    'aiChatPolicy|aiSystemPrompt|aiExtraModels|aiModel|aiTemperature' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "ShellSettings has AI setters and a setField tool target (D-215)" \
    'function setAiChatPolicy|function setAiTemperature|function setField' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "shell dependencies include libsecret for secret-tool (D-215)" \
    '^libsecret$' "${DEPS}"
qml_grep "AI chat renders markdown, code and think blocks (D-215)" \
    'AiMessage(Text|Code|Think)Block' "${QS_REPO}/shell/AiMessage.qml"
qml_grep "AI chat has slash commands and status row (D-215)" \
    'allCommands|/key|/model|/temp' "${QS_REPO}/shell/AiChat.qml"
qml_grep "AI markdown splitter handles text, code and think blocks (D-215)" \
    'splitMarkdownBlocks' "${QS_REPO}/shell/AiMarkdown.js"
# --- AI feature QA parity pass (D-216) --------------------------------------
echo "AI feature QA parity checks (D-216):"
for f in AiLoadingIndicator.qml AiStatusItem.qml AiDescriptionBox.qml \
    AiScrollToBottomButton.qml; do
    check "D-216 AI widget exists: shell/${f}" test -f "${QS_REPO}/shell/${f}"
done
qml_grep "AI status pill overlays the list with per-item tooltips (D-216)" \
    'statusBg|AiStatusItem|Total token count' "${QS_REPO}/shell/AiChat.qml"
qml_grep "AI chat has scroll edge fades and scroll-to-bottom button (D-216)" \
    'scrollEdgeFade|AiScrollToBottomButton' "${QS_REPO}/shell/AiChat.qml"
qml_grep "AI chat placeholder matches the dots structure (D-216)" \
    'Large language models|placeholder' "${QS_REPO}/shell/AiChat.qml"
qml_grep "AI suggestions use description box, flow chips and keycap hints (D-216)" \
    'AiDescriptionBox|suggestionFlow|KeyCap' "${QS_REPO}/shell/AiChat.qml"
qml_grep "AI chat supports /test, the / shortcut and cliphist paste (D-216)" \
    'name: "test"|cliphist|slashText' "${QS_REPO}/shell/AiChat.qml"
qml_grep "AI chat send button has ripple and hover/press states (D-216)" \
    'sendRipple|sendButton' "${QS_REPO}/shell/AiChat.qml"
qml_grep "AI message shows a loading spinner while streaming (D-216)" \
    'AiLoadingIndicator' "${QS_REPO}/shell/AiMessage.qml"
qml_grep "AI message edit saves with Ctrl+S (D-216)" \
    'Qt\.Key_S' "${QS_REPO}/shell/AiMessage.qml"
qml_grep "AI text links close the sidebar (D-216)" \
    'closeSidebarLeft' "${QS_REPO}/shell/AiMessageTextBlock.qml"
qml_grep "AI code block has line numbers (D-216)" \
    'lineNumber|Repeater' "${QS_REPO}/shell/AiMessageCodeBlock.qml"
qml_grep "AI think block has an expand button and collapse animation (D-216)" \
    'expandMouse|Behavior on implicitHeight' "${QS_REPO}/shell/AiMessageThinkBlock.qml"
qml_grep "AI attached file shows mime icon and image preview (D-216)" \
    'file.*--mime-type|identify|OpacityMask' "${QS_REPO}/shell/AiAttachedFileIndicator.qml"
qml_grep "AI message card matches dots radius and layer colour (D-216)" \
    'radius: Tokens\.radiusNormal' "${QS_REPO}/shell/AiMessage.qml"
qml_grep "left sidebar uses the shared Toolbar with animated active indicator (D-216, D-219)" \
    'ToolbarTabBar' "${QS_REPO}/shell/SidebarLeftContent.qml"
qml_grep "shared ToolbarTabBar draws the animated secondaryContainer indicator (D-219)" \
    'activeIndicator|targetItem' "${QS_REPO}/shell/shared/ToolbarTabBar.qml"
qml_grep "left sidebar keeps tab pages loaded across switches (D-216)" \
    'aiChatLoader|translatorLoader|placeholderLoader' "${QS_REPO}/shell/SidebarLeftContent.qml"
qml_grep "left sidebar switches tabs by wheel and Ctrl+PageUp/PageDown (D-216)" \
    'onWheel|Key_PageDown|function switchTab' "${QS_REPO}/shell/SidebarLeftContent.qml"
qml_grep "bar logo shows an AI response ping dot while sidebar closed (D-216)" \
    'showPing|onResponseFinished' "${QS_REPO}/shell/BarLogoButton.qml"
qml_grep "Ai service rebuilds models on policy/extra/Ollama changes (D-216)" \
    'rebuildModels|ollamaModelNames' "${QS_REPO}/shell/Ai.qml"
# --- Built-in AI models refreshed (D-217) -----------------------------------
echo "Built-in AI model list checks (D-217):"
qml_grep "built-in models include Gemini Helium (D-217)" \
    '"gemini-helium": aiModelComponent' "${QS_REPO}/shell/Ai.qml"
qml_grep "built-in models include GPT-6.2 Sol (D-217)" \
    '"gpt-6\.2-sol": aiModelComponent' "${QS_REPO}/shell/Ai.qml"
qml_grep "built-in models include DeepSeek Flash (D-217)" \
    '"deepseek-flash": aiModelComponent' "${QS_REPO}/shell/Ai.qml"
qml_grep "built-in models include DeepSeek V4 Pro (D-217)" \
    '"deepseek-v4-pro": aiModelComponent' "${QS_REPO}/shell/Ai.qml"
qml_grep "Gemini model uses the Gemini endpoint format (D-217)" \
    'generativelanguage\.googleapis\.com/v1beta/models/gemini-helium:streamGenerateContent' "${QS_REPO}/shell/Ai.qml"
qml_grep "OpenAI and DeepSeek models use the OpenAI-compatible format (D-217)" \
    'api\.openai\.com/v1/chat/completions|api\.deepseek\.com/chat/completions' "${QS_REPO}/shell/Ai.qml"
qml_grep "built-in models use gemini, openai and deepseek key slots (D-217)" \
    '"key_id": "openai"|"key_id": "deepseek"' "${QS_REPO}/shell/Ai.qml"
qml_absent "outdated Gemini 2.5/3 and Mistral built-in models removed (D-217)" \
    'gemini-2\.5-flash|gemini-3-flash-preview|mistral-medium-2505' "${QS_REPO}/shell/Ai.qml"
qml_grep "default AI model is gemini-helium (D-217)" \
    'aiModel: "gemini-helium"' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "Ai service falls back to gemini-helium when no model is saved (D-217)" \
    'ShellSettings\.aiModel \|\| "gemini-helium"' "${QS_REPO}/shell/Ai.qml"
# --- Reasoning models manage their own temperature (D-218) ------------------
echo "Temperature setting checks (D-218):"
qml_grep "AiModel has the supports_temperature flag (D-218)" \
    'property bool supports_temperature: true' "${QS_REPO}/shell/ai/AiModel.qml"
qml_grep "built-in online models disable our temperature setting (D-218)" \
    '"supports_temperature": false' "${QS_REPO}/shell/Ai.qml"
qml_grep "Gemini strategy omits temperature when unsupported (D-218)" \
    'model\.supports_temperature !== false' "${QS_REPO}/shell/ai/GeminiApiStrategy.qml"
qml_grep "OpenAI strategy omits temperature when unsupported (D-218)" \
    'model\.supports_temperature !== false' "${QS_REPO}/shell/ai/OpenAiApiStrategy.qml"
qml_grep "Mistral strategy omits temperature when unsupported (D-218)" \
    'model\.supports_temperature !== false' "${QS_REPO}/shell/ai/MistralApiStrategy.qml"
qml_grep "Ai service exposes the current model's temperature support (D-218)" \
    'currentModelSupportsTemperature' "${QS_REPO}/shell/Ai.qml"
qml_grep "status pill shows the provider default for reasoning models (D-218)" \
    'currentModelSupportsTemperature' "${QS_REPO}/shell/AiChat.qml"
qml_grep "Tokens include secondary hover/active roles (D-216)" \
    'colSecondaryHover|colSecondaryActive' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "left sidebar draws the dots layer-0 surface with border and shadow (D-205, D-214)" \
    'sidebarBackground|RectangularShadow' "${QS_REPO}/shell/SidebarLeftContent.qml"
qml_grep "left sidebar surface uses layer 0 colour, radius and border (D-205, D-214)" \
    'color: Theme\.c\.colLayer0$' "${QS_REPO}/shell/SidebarLeftContent.qml"
qml_grep "corner value scroll is gated by cornerOpenValueScroll (D-205)" \
    'if \(!ShellSettings\.cornerOpenValueScroll\)' "${QS_REPO}/shell/ScreenCorners.qml"
qml_grep "Tokens.js reads font families from settings.json (D-205)" \
    'fontMainFamily|XMLHttpRequest' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "shell-start enables XHR file read for font loading (D-205)" \
    'QML_XHR_ALLOW_FILE_READ=1' "${REPO_ROOT}/common/config/hypr/.config/hypr/scripts/shell-start.sh"
qml_grep "keybinds include overlay, left sidebar and region selector actions (D-205)" \
    'overlayToggle|sidebarLeftToggle|regionScreenshot|regionOcr|regionSearch' "${REPO_ROOT}/common/config/hypr/.config/hypr/modules/keybinds.lua"
qml_grep "layer rules cover overlay, region selector, left sidebar and screen corners (D-205)" \
    'quickshell:overlay|quickshell:regionSelector|quickshell:sidebarLeft|quickshell:screenCorners' "${REPO_ROOT}/common/config/hypr/.config/hypr/modules/rules.lua"
qml_grep "shell dependencies include curl and file for the overlay (D-205)" \
    '^curl$|^file$' "${DEPS}"
qml_grep "region selector dependencies include imagemagick, swappy and OpenCV/numpy (D-205)" \
    '^imagemagick$|^swappy$|^python-opencv$|^python-numpy$' \
    "${REPO_ROOT}/common/dependencies/control-center.txt"
qml_grep "record.sh accepts region geometry from the selector (D-205)" \
    'geometry' "${REPO_ROOT}/common/config/hypr/.config/hypr/scripts/record.sh"

bar_order_check() {
    local names=(BarLogoButton WorkspaceStrip ActiveWindow Clock NotificationIndicator Tray MediaBar Stats UtilButtons IndicatorsButton BatteryProfile)
    local last=0 name line
    for name in "${names[@]}"; do
        line="$(grep -n "^[[:space:]]*${name} {" "${QS_REPO}/shell/Bar.qml" | head -n1 | cut -d: -f1 || true)"
        if [[ -z "${line}" ]]; then
            bad "D-309 order: ${name} missing from the bar"
            return
        fi
        if (( line <= last )); then
            bad "D-309 order: ${name} is out of order in the bar"
            return
        fi
        last="${line}"
    done
    ok "D-309 bar order: logo · workspaces · active window · clock · notifications · tray · media · resources · util buttons · indicator cluster · battery"
}
bar_order_check
qml_grep "clock group is centred in the bar (BAR-4, D-309)" \
    'id: clockGroup' "${QS_REPO}/shell/Bar.qml"
qml_grep "notification group sits right of the clock only while needed (BAR-12, D-312)" \
    'visible: notificationIndicator\.shown' "${QS_REPO}/shell/Bar.qml"
qml_absent "no notification icon in the status group (BAR-12, D-312)" \
    'notifications' "${QS_REPO}/shell/IndicatorsButton.qml"
qml_grep "util buttons, battery and indicators share the status group (BAR-4, D-309)" \
    'id: statusGroup' "${QS_REPO}/shell/Bar.qml"
qml_grep "active window width is limited (BAR-2, D-309)" \
    'islandWidth : Tokens\.barActiveWindowMaxWidth' "${QS_REPO}/shell/Bar.qml"
qml_grep "title island resizes with its own duration token (BAR-2, D-324)" \
    'Theme\.motion\(Tokens\.barIslandResizeDuration\)' "${QS_REPO}/shell/Bar.qml"
check "indicators have no button background or hover effect (BAR-13, D-309)" \
    bash -c "! grep -qE 'BarButton|hovered|showHover|toggled' '${QS_REPO}/shell/IndicatorsButton.qml'"
for mod in WorkspaceStrip ActiveWindow Clock MediaBar Stats Tray BatteryProfile UtilButtons IndicatorsButton BarLogoButton; do
    qml_grep "bar includes ${mod}" "${mod} \{" "${QS_REPO}/shell/Bar.qml"
done

# --- Shell-2 panel behaviour ------------------------------------------------

echo
echo "Panel behaviour and fullscreen suppression (SHELL-2, NOTIF-6, D-71):"
qml_grep "only one overlay open at a time (ShellState.overlay)" \
    'property string overlay' "${QS_REPO}/shell/ShellState.qml"
qml_grep "only one bar panel open at a time (ShellState.panel)" \
    'property string panel' "${QS_REPO}/shell/ShellState.qml"
qml_grep "togglePanel closes the panel when the same button is clicked again (SHELL-2)" \
    'if \(panel === name\)' "${QS_REPO}/shell/ShellState.qml"
qml_grep "clock panel takes no keyboard focus on the calendar tab (SHELL-2, D-311)" \
    'WlrKeyboardFocus\.None' "${QS_REPO}/shell/DateTimePanel.qml"
qml_grep "bar-panel popups never take keyboard focus (SHELL-2)" \
    'WlrKeyboardFocus\.None' "${QS_REPO}/shell/PanelHost.qml"
qml_absent "anchored bar panels do not grab the keyboard (SHELL-2, D-123)" \
    'HyprlandFocusGrab' "${QS_REPO}/shell/PanelHost.qml"
qml_grep "control-center sidebar uses the dots GlobalFocusGrab (SHELL-2, D-204)" \
    'HyprlandFocusGrab' "${QS_REPO}/shell/GlobalFocusGrab.qml"
qml_grep "control-center sidebar takes keyboard focus on demand only (D-204)" \
    'WlrKeyboardFocus\.OnDemand' "${QS_REPO}/shell/SidebarRight.qml"
qml_grep "shell closes its surfaces on the global shortcut (SHELL-2, D-123)" \
    'name: "shell-close"' "${QS_REPO}/shell/shell.qml"
qml_grep "global shortcut runs ShellState.closeAll() (SHELL-2, D-123)" \
    'onPressed: ShellState\.closeAll\(\)' "${QS_REPO}/shell/shell.qml"
qml_grep "Escape is bound non-consumingly to the shell global shortcut (SHELL-2, D-123)" \
    'hl\.bind\("Escape", hl\.dsp\.global\("quickshell:shell-close"\)' "${HYPR_DIR}/modules/keybinds.lua"
qml_grep "the Escape bind does not consume the key (SHELL-2, D-123)" \
    'non_consuming = true' "${HYPR_DIR}/modules/keybinds.lua"
qml_grep "panels close on click outside (SHELL-2)" \
    'onClicked: ShellState\.closePanel\(\)' "${QS_REPO}/shell/DateTimePanel.qml"
qml_grep "fullscreen suppresses notification popups (NOTIF-6, D-71)" \
    '!dnd && !activeFullscreen' "${QS_REPO}/shell/ShellState.qml"
qml_grep "notification popups never take keyboard focus (NOTIF-2)" \
    'WlrKeyboardFocus\.None' "${QS_REPO}/shell/NotificationPopups.qml"

# --- Launcher (LAUNCH-1…12) -------------------------------------------------

echo
echo "App launcher (LAUNCH-1…12):"
qml_grep "launcher lists DesktopEntries applications (LAUNCH-2)" \
    'DesktopEntries\.applications' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher fuzzy-filters on typing (LAUNCH-2)" \
    'function fuzzyScore' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher empty query lists alphabetically (LAUNCH-3)" \
    'localeCompare' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher Up/Down selection and Enter launch (LAUNCH-3)" \
    'Keys\.onDownPressed' "${QS_REPO}/shell/LauncherInput.qml"
qml_grep "launcher Enter launches the selected app (LAUNCH-3)" \
    'onAccepted' "${QS_REPO}/shell/LauncherInput.qml"
qml_grep "launcher closes on Esc (LAUNCH-1)" \
    'onEscapePressed: model\.dismiss\(\)' "${QS_REPO}/shell/LauncherInput.qml"
qml_grep "launcher search field focused on open (LAUNCH-2)" \
    'forceActiveFocus' "${QS_REPO}/shell/LauncherInput.qml"
qml_grep "Terminal=true apps start in foot (LAUNCH-4)" \
    'runInTerminal' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "Terminal=true apps use foot (LAUNCH-4)" \
    '"foot", "-e"' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "missing icons fall back gracefully (LAUNCH-4)" \
    'iconPath' "${QS_REPO}/shell/LauncherResultRow.qml"
qml_grep "launcher keybind Super+Space calls the shell IPC (LAUNCH-1)" \
    'toggle launcher' "${HYPR_DIR}/modules/keybinds.lua"
qml_grep "launcher search prefixes follow the Search settings (LAUNCH-5, D-212)" \
    'searchPrefixAction|searchPrefixClipboard|searchPrefixEmojis|searchPrefixMath|searchPrefixShellCommand|searchPrefixWebSearch' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher sloppy mode uses Levenshtein scoring (LAUNCH-5, D-212)" \
    'searchSloppy|Levendist' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher clipboard prefix queries cliphist (LAUNCH-5, D-212)" \
    'cliphist list|cliphist decode' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher emoji prefix loads the bundled emoji data (LAUNCH-5, D-212)" \
    'assets/emoji\.txt|emojiLines' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher math prefix evaluates with qalc (LAUNCH-5, D-212)" \
    'qalc' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher web search uses the base URL and excluded sites (LAUNCH-5, D-212)" \
    'searchEngineBaseUrl|searchExcludedSites|openUrlExternally' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher shell command and action prefixes (LAUNCH-5, D-212)" \
    'runCommand|actionNames|wipeclipboard' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher surfaces have elevation shadows (D-221, D-354)" \
    'StyledRectangularShadow' "${QS_REPO}/shell/LauncherShelf.qml"
qml_grep "both styles share one search field (D-354)" \
    'LauncherInput \{' "${QS_REPO}/shell/LauncherShelf.qml"
qml_grep "launcher badge shows the mode (D-221, D-354)" \
    'launcher\.modeIcon' "${QS_REPO}/shell/LauncherShelf.qml"
qml_grep "launcher has the dots Google Lens button (D-221)" \
    'image_search|"region", "search"' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher result rows are RippleButtons (D-221)" \
    'RippleButton' "${QS_REPO}/shell/LauncherResultRow.qml"
qml_grep "launcher result rows show the dots type label and verb hint (D-221)" \
    'entry\.type|entry\.verb' "${QS_REPO}/shell/LauncherResultRow.qml"
qml_grep "launcher highlights matched letters like dots SearchItem (D-221)" \
    'highlightContent|<u><font' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher rows use dots icons, favicons, checkmark and clipboard preview (D-221)" \
    'IconImage|Favicon|CliphistImage|isCopiedClipboard' "${QS_REPO}/shell/LauncherResultRow.qml"
qml_grep "launcher has per-result action buttons with tooltips (D-221)" \
    'entry\.actions|StyledToolTip' "${QS_REPO}/shell/LauncherResultRow.qml"
qml_grep "launcher Tab-completes (D-221)" 'Key_Tab' "${QS_REPO}/shell/LauncherInput.qml"
qml_absent "launcher results are not capped (LAUNCH-3, D-351)" \
    'launcherResultsLimit|typingResultLimit' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher browses apps as a list or a grid (LAUNCH-3, D-351)" \
    'launcherLayout === "grid"' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher shows recent apps (LAUNCH-7, D-351)" \
    'LauncherHistory\.recentIds' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher records starts (LAUNCH-7, D-351)" \
    'LauncherHistory\.record\(app\.id\)' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher history stops with both settings off (LAUNCH-7, D-351)" \
    'if \(!enabled' "${QS_REPO}/shell/LauncherHistory.qml"
qml_grep "launcher finds open windows (LAUNCH-8, D-352)" \
    'function windowEntries' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher reads windows when it opens, not live (LAUNCH-8, D-352)" \
    '^        readWindows\(\)' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher ranks by usage (LAUNCH-9, D-352)" \
    'LauncherHistory\.usage\(' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher app menu opens from the keyboard (LAUNCH-10, D-353)" \
    'onMenuPressed: model\.openSelectedMenu\(\)' "${QS_REPO}/shell/LauncherInput.qml"
qml_grep "launcher leaves out hidden apps (LAUNCH-10, D-353)" \
    'launcherHiddenApps\.indexOf' "${QS_REPO}/shell/LauncherModel.qml"
for setter in setLauncherBlurBackground setLauncherStyle setLauncherLayout setLauncherShowRecent setLauncherRecentCount \
    setLauncherRankByUsage setLauncherShowWindows setLauncherAppHidden; do
    qml_grep "Settings has ${setter} (SETTINGS-6, D-351…D-353)" \
        "ShellSettings\\.${setter}\\(" "${QS_REPO}/shell/settings.qml"
done
qml_grep "launcher has the Shelf and Stage styles (LAUNCH-11, D-354)" \
    'launcherModel\.style === "stage" \? stage : shelf' "${QS_REPO}/shell/Launcher.qml"
qml_grep "launcher style defaults to Shelf (LAUNCH-11, D-354)" \
    'property string launcherStyle: "shelf"' "${QS_REPO}/shell/ShellSettings.qml"
qml_grep "launcher modes have buttons (LAUNCH-11, D-354)" \
    'onClicked: root\.launcher\.setMode\(modelData\)' "${QS_REPO}/shell/LauncherShelf.qml"
qml_grep "launcher hides empty categories (LAUNCH-12, D-354)" \
    'categoryGroups\.filter\(group => apps\.some' "${QS_REPO}/shell/LauncherModel.qml"
for style in Shelf Stage; do
    qml_grep "${style} shows the categories (LAUNCH-12, D-354)" \
        'model: root\.launcher\.categories' "${QS_REPO}/shell/Launcher${style}.qml"
done
qml_grep "launcher blurs its surfaces or the whole screen (D-355)" \
    'BackgroundEffect\.blurRegion: blurAll \? wholeScreen : surfaces' "${QS_REPO}/shell/Launcher.qml"
qml_grep "launcher background follows the transparency (D-355)" \
    'color: Theme\.c\.colLauncher$' "${QS_REPO}/shell/LauncherShelf.qml"
qml_grep "launcher shapes follow Reduce motion (D-354)" \
    'Theme\.motion' "${QS_REPO}/shell/LauncherShape.qml"
qml_grep "Settings previews the real launcher (SETTINGS-6, D-354)" \
    'LauncherStage \{' "${QS_REPO}/shell/SettingsLauncherPreview.qml"
qml_grep "launcher clipboard Copy/Delete actions and Shift+Delete (D-221)" \
    'deleteClipboardEntry|Key_Delete' "${QS_REPO}/shell/LauncherModel.qml"
qml_grep "launcher tokens carry the dots SearchItem metrics (D-221)" \
    'launcherResultsMaxHeight|launcherSystemIconSize|launcherClipboardImageMaxHeight' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "Levenshtein scoring helper ported from dots (D-212)" \
    'computeTextMatchScore' "${QS_REPO}/shell/shared/Levendist.js"
qml_grep "bundled emoji data for the launcher (D-212)" \
    'grinning face' "${QS_REPO}/shell/assets/emoji.txt"

# --- Notifications (NOTIF-1…6) ----------------------------------------------

echo
echo "Notifications (NOTIF-1…6):"
qml_grep "shell is the org.freedesktop.Notifications server (NOTIF-1)" \
    'NotificationServer' "${QS_REPO}/shell/shell.qml"
qml_grep "notifications tracked for history (NOTIF-2/3)" \
    'n\.tracked = true' "${QS_REPO}/shell/ShellState.qml"
qml_grep "history keeps newest first (NOTIF-3)" \
    'history = \[entry\]\.concat\(history\)' "${QS_REPO}/shell/ShellState.qml"
qml_grep "history entries are objects, so dismissing finds them (NOTIF-3, D-313)" \
    'NotificationEntry \{' "${QS_REPO}/shell/ShellState.qml"
qml_grep "history is saved to disk (NOTIF-3, D-313)" \
    'historyFile\.setText' "${QS_REPO}/shell/ShellState.qml"
qml_grep "notifications open before a shell reload do not pop up again (D-313)" \
    'n\.lastGeneration' "${QS_REPO}/shell/ShellState.qml"
qml_grep "entries follow the live notification and its closing (D-313)" \
    'function onClosed' "${QS_REPO}/shell/NotificationEntry.qml"
qml_grep "popup cards show icon, summary and body (NOTIF-2, D-313)" \
    'popup: true' "${QS_REPO}/shell/NotificationPopups.qml"
qml_grep "popups and list can dismiss (NOTIF-2)" \
    'dismissEntry' "${QS_REPO}/shell/NotificationPopups.qml"
qml_grep "popup click invokes the default action (NOTIF-2)" \
    'invokeEntry' "${QS_REPO}/shell/NotificationPopups.qml"
qml_grep "popup action buttons (NOTIF-5, D-313)" \
    'invokeAction' "${QS_REPO}/shell/NotificationPopups.qml"
qml_grep "normal popups time out (NOTIF-2)" \
    'expireTimeout' "${QS_REPO}/shell/NotificationEntry.qml"
qml_absent "expireTimeout is milliseconds, not seconds (D-313)" \
    '\* 1000' "${QS_REPO}/shell/NotificationEntry.qml"
qml_grep "popup timeout waits under the pointer (D-313)" \
    '!root\.hovered' "${QS_REPO}/shell/NotificationEntry.qml"
qml_grep "critical notifications stay until dismissed (NOTIF-2)" \
    'NotificationUrgency\.Critical' "${QS_REPO}/shell/NotificationEntry.qml"
qml_grep "urgency styling on notification cards (NOTIF-2)" \
    'urgentShapes' "${QS_REPO}/shell/shared/NotificationAppIcon.qml"
qml_grep "critical cards use the error container (NOTIF-2, D-314)" \
    'criticalCard \? Theme\.c\.colErrorContainer' "${QS_REPO}/shell/shared/NotificationGroup.qml"
qml_grep "single popups show their actions without expanding (NOTIF-5, D-314)" \
    'root\.popup && root\.onlyNotification' "${QS_REPO}/shell/shared/NotificationItem.qml"
qml_grep "notification buttons are corner-morphing buttons (D-314)" \
    '^MorphButton \{' "${QS_REPO}/shell/shared/NotificationActionButton.qml"
qml_grep "Clear all can be undone (NOTIF-3, D-314)" \
    'undoClear' "${QS_REPO}/shell/NotificationsCard.qml"
qml_grep "notification images are never fetched from the body (D-313)" \
    'name === "img"' "${QS_REPO}/shell/shared/NotificationText.js"
qml_grep "cards follow the pointer when swiped (D-313)" \
    'SwipeDismiss' "${QS_REPO}/shell/shared/NotificationGroup.qml"
qml_grep "history panel lists notifications newest first with time (NOTIF-3, D-219)" \
    'NotificationListView' "${QS_REPO}/shell/NotificationsCard.qml"
qml_grep "shared NotificationGroup shows the friendly time (NOTIF-3, D-219)" \
    'friendlyTime\(' "${QS_REPO}/shell/shared/NotificationGroup.qml"
qml_grep "history has individual dismiss and clear-all (NOTIF-3)" \
    'dismissEntry' "${QS_REPO}/shell/NotificationsCard.qml"
qml_grep "history has Clear all (NOTIF-3)" \
    'clearHistory' "${QS_REPO}/shell/NotificationsCard.qml"
qml_grep "DND state suppresses popups while recording history (NOTIF-4)" \
    'setDnd' "${QS_REPO}/shell/ShellState.qml"
qml_grep "notification list exposes the DND toggle state (NOTIF-4)" \
    'setDnd' "${QS_REPO}/shell/NotificationsCard.qml"
qml_grep "notification history keybind Super+N (BAR-12, SHELL-2)" \
    'toggle notifications' "${HYPR_DIR}/modules/keybinds.lua"

# --- OSD (OSD-1…3) ----------------------------------------------------------

echo
echo "OSD (OSD-1…3, KEYS-3):"
qml_grep "OSD is bottom-centre on the active monitor (OSD-2)" \
    'anchors\.horizontalCenter: parent\.horizontalCenter' "${QS_REPO}/shell/Osd.qml"
qml_grep "OSD shown on volume, mic and brightness changes (OSD-1)" \
    'wpctl get-volume' "${QS_REPO}/shell/Osd.qml"
qml_grep "OSD reads brightness as brightnessctl g/m like dots (OSD-1, D-176)" \
    'brightnessctl g' "${QS_REPO}/shell/Osd.qml"
qml_grep "OSD brightness divides current by max (OSD-1, D-176)" \
    'cur / max' "${QS_REPO}/shell/Osd.qml"
check "OSD does not parse the brightnessctl -m field order (D-176)" \
    bash -c "! grep -q 'brightnessctl -m' '${QS_REPO}/shell/Osd.qml'"
qml_grep "OSD refreshes once the brightness sliders land (OSD-1, D-176)" \
    'ShellState\.showOsd\("brightness"\)' "${QS_REPO}/shell/ControlCenter.qml"
qml_grep "display page brightness slider refreshes the OSD (OSD-1, D-176, D-327)" \
    'ipc call shell osd brightness' "${QS_REPO}/shell/DisplayPage.qml"
qml_grep "OSD shows icon, level bar and percentage (OSD-2)" \
    'root\.label' "${QS_REPO}/shell/Osd.qml"
qml_grep "OSD dismisses after the configurable timeout, dots default 1000 ms (OSD-2, D-205)" \
    'interval: ShellSettings\.osdTimeout' "${QS_REPO}/shell/Osd.qml"
qml_grep "OSD appears above fullscreen apps (OSD-3, layer Overlay)" \
    'WlrLayer\.Overlay' "${QS_REPO}/shell/Osd.qml"
qml_grep "OSD never takes focus (OSD-3)" \
    'WlrKeyboardFocus\.None' "${QS_REPO}/shell/Osd.qml"
qml_grep "OSD width 180 px (D-46)" \
    'Tokens\.osdWidth' "${QS_REPO}/shell/Osd.qml"
qml_grep "OSD is the dots OsdValueIndicator pill (D-175)" \
    'Tokens\.radiusFull|osdIconBox|osdElevationMargin' "${QS_REPO}/shell/Osd.qml"
qml_grep "OSD brightness icon scales/rotates like dots (D-175)" \
    'scaleIcon|rotateIcon' "${QS_REPO}/shell/Osd.qml"
qml_grep "OSD uses the shared StyledProgressBar with a stop dot (D-175, D-219)" \
    'StyledProgressBar' "${QS_REPO}/shell/Osd.qml"
qml_grep "shared StyledProgressBar draws the gap, remainder pill and stop dot (D-175, D-219)" \
    'valueBarGap|valueBarWidth' "${QS_REPO}/shell/shared/StyledProgressBar.qml"
qml_grep "media-keys helper calls the shell OSD (OSD-1)" \
    'ipc call shell osd' "${HYPR_DIR}/scripts/media-keys.sh"
qml_grep "keybinds define the media-keys.sh helper (KEYS-3, OSD-1)" \
    'scripts/media-keys\.sh' "${HYPR_DIR}/modules/keybinds.lua"
qml_grep "keybinds use the media-keys helper for volume/mic/brightness (KEYS-3, OSD-1)" \
    'mediaKeys \.\. " (volume-up|mic-mute|brightness-up)' "${HYPR_DIR}/modules/keybinds.lua"
qml_grep "media keys bind the XKB keysym XF86AudioPrev (MEDIA-2, D-119)" \
    'hl\.bind\("XF86AudioPrev"' "${HYPR_DIR}/modules/keybinds.lua"
check "keybinds do not use the invalid keysym XF86AudioPrevious (D-119)" \
    bash -c "! grep -q 'XF86AudioPrevious' '${HYPR_DIR}/modules/keybinds.lua'"
check "media-keys.sh passes bash syntax check" \
    bash -n "${HYPR_DIR}/scripts/media-keys.sh"

# --- Overview (OV-1…4) ------------------------------------------------------

echo
echo "Overview / task switcher (OV-1…4):"
qml_grep "overview shows Hyprland workspaces (OV-1)" \
    'Hyprland\.workspaces' "${QS_REPO}/shell/Overview.qml"
qml_grep "overview renders rounded live window thumbnails (OV-1)" \
    'ScreencopyView' "${QS_REPO}/shell/Overview.qml"
qml_grep "overview highlights the focused workspace/window (OV-2)" \
    'ws\.focused' "${QS_REPO}/shell/Overview.qml"
qml_grep "clicking a window focuses it (OV-2)" \
    'ShellState\.focusWindow\(' "${QS_REPO}/shell/Overview.qml"
qml_grep "clicking a workspace switches to it (OV-2)" \
    'ws\.activate\(\)' "${QS_REPO}/shell/Overview.qml"
qml_grep "keyboard navigation with arrows/Tab and Enter (OV-3)" \
    'Keys\.onTabPressed' "${QS_REPO}/shell/Overview.qml"
qml_grep "overview closes on Esc (OV-3)" \
    'Keys\.onEscapePressed: ShellState\.closeOverlay\(\)' "${QS_REPO}/shell/Overview.qml"
qml_grep "overview closes after selecting (OV-4)" \
    'ShellState\.closeOverlay\(\)' "${QS_REPO}/shell/Overview.qml"
qml_grep "overview keybind Super+Tab (OV-1, D-37)" \
    'toggle overview' "${HYPR_DIR}/modules/keybinds.lua"

# --- Cheatsheet (CHEAT-1…3) -------------------------------------------------

echo
echo "Keybind cheatsheet (CHEAT-1…3):"
qml_grep "cheatsheet generated from hyprctl binds -j (CHEAT-2)" \
    '"hyprctl", "binds", "-j"' "${QS_REPO}/shell/Cheatsheet.qml"
qml_grep "cheatsheet categories: Shell, Windows, Workspaces, Media, Utilities (CHEAT-1)" \
    '\["Shell", "Windows", "Workspaces", "Media", "Utilities"\]' "${QS_REPO}/shell/Cheatsheet.qml"
qml_grep "cheatsheet filterable by action or key (CHEAT-3)" \
    'onTextEdited: root\.query' "${QS_REPO}/shell/Cheatsheet.qml"
qml_grep "cheatsheet closes on Esc (CHEAT-3)" \
    'onEscapePressed: ShellState\.closeOverlay\(\)' "${QS_REPO}/shell/Cheatsheet.qml"
qml_grep "cheatsheet keybind Super+/ (CHEAT-1, D-37)" \
    'toggle cheatsheet' "${HYPR_DIR}/modules/keybinds.lua"
qml_grep "keybind descriptions carry the cheatsheet categories (CHEAT-1/2)" \
    'description = "Shell: launcher"' "${HYPR_DIR}/modules/keybinds.lua"

# --- Session screen (SESS-1, D-181, D-182) -----------------------------------

echo
echo "Session screen (SESS-1, D-181, D-182):"
SESSION_QML="${QS_REPO}/shell/SessionMenu.qml"
qml_grep "session screen is the shell overlay 'session' (SESS-1)" \
    'ShellState\.overlay === "session"' "${SESSION_QML}"
qml_grep "session screen is a full-screen overlay layer surface (SESS-1)" \
    'WlrLayershell\.namespace: "quickshell-session"' "${SESSION_QML}"
qml_grep "session screen takes the keyboard while open (SESS-1)" \
    'WlrKeyboardFocus\.Exclusive' "${SESSION_QML}"
qml_grep "session screen uses the dots overlay alpha tokens (D-181)" \
    'sessionOverlayAlphaDark' "${SESSION_QML}"
qml_grep "session screen 4-column tile grid (SESS-1, D-181)" \
    'Tokens\.sessionGridColumns' "${SESSION_QML}"
qml_grep "session screen tiles are 120 px with 45 px symbols (D-181)" \
    'Tokens\.sessionActionSize' "${SESSION_QML}"
qml_grep "session screen Lock via logind (IDLE-3, D-180)" \
    '"loginctl", "lock-session"' "${SESSION_QML}"
qml_grep "session screen Sleep action (IDLE-5)" \
    '"systemctl", "suspend"' "${SESSION_QML}"
qml_grep "session screen Logout action" \
    'hl\.dsp\.exit\(\)' "${SESSION_QML}"
qml_grep "session screen Task Manager launches btop in foot (D-181)" \
    '"foot", "-e", "btop"' "${SESSION_QML}"
qml_grep "session screen Shutdown/Reboot actions" \
    '"systemctl", "(poweroff|reboot)"' "${SESSION_QML}"
qml_grep "session screen Reboot to firmware (SESS-1)" \
    '"--firmware-setup"' "${SESSION_QML}"
qml_grep "session screen Hibernate gated on a real (non-zram) swap target (D-32)" \
    'NR > 1 && \$1 !~ /zram/' "${SESSION_QML}"
qml_grep "session screen actions spawn detached (D-165)" \
    'Quickshell\.execDetached' "${SESSION_QML}"
qml_grep "session screen warns about a running package manager (D-181)" \
    '/var/lib/pacman/db\.lck' "${SESSION_QML}"
qml_grep "session screen warns about downloads (D-181)" \
    'crdownload' "${SESSION_QML}"
qml_grep "session screen arrow-key navigation and Enter (SESS-1)" \
    'Keys\.onLeftPressed' "${SESSION_QML}"
qml_grep "session screen closes on Esc (SHELL-2)" \
    'onEscapePressed: ShellState\.closeOverlay\(\)' "${SESSION_QML}"
qml_grep "session screen closes on clicking anywhere (SESS-1)" \
    'onClicked: ShellState\.closeOverlay\(\)' "${SESSION_QML}"
qml_grep "session screen closes when the screen locks (IDLE-3)" \
    'onScreenLockedChanged' "${SESSION_QML}"
qml_grep "IPC toggle exposes the session screen (SESS-1)" \
    'case "session":' "${QS_REPO}/shell/shell.qml"
qml_grep "session screen keybind Ctrl+Alt+Delete (SESS-1, D-181)" \
    'CTRL \+ ALT \+ Delete' "${HYPR_DIR}/modules/keybinds.lua"
qml_grep "session screen tokens: 120 px tiles, 4-column grid, 45 px symbols (D-181)" \
    'sessionActionSize = 120' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "session screen tokens: 4 columns and 45 px icon (D-181)" \
    'sessionGridColumns = 4' "${QS_REPO}/shell/shared/Tokens.js"
qml_grep "session screen global shortcut sessionToggle (SESS-1, D-182)" \
    'name: "sessionToggle"' "${QS_REPO}/shell/shell.qml"
qml_grep "session screen global shortcut sessionOpen (D-182)" \
    'name: "sessionOpen"' "${QS_REPO}/shell/shell.qml"
qml_grep "session screen global shortcut sessionClose (D-182)" \
    'name: "sessionClose"' "${QS_REPO}/shell/shell.qml"
qml_grep "Ctrl+Alt+Delete uses the dots global shortcut (D-182)" \
    'hl\.dsp\.global\("quickshell:sessionToggle"\)' "${HYPR_DIR}/modules/keybinds.lua"
qml_grep "control center power button opens the session screen (D-182)" \
    'toggleOverlay\("session"\)' "${QS_REPO}/shell/ControlCenter.qml"
qml_absent "no duplicated session card in the control center (D-182)" \
    'askAction|confirmQuestion|pendingAction|root\.sessionOpen' "${QS_REPO}/shell/ControlCenter.qml"
qml_grep "session screen asks before destructive actions (D-41, D-182)" \
    'needsConfirmation' "${SESSION_QML}"
qml_grep "session screen says what is lost (D-335)" \
    'function confirmText' "${SESSION_QML}"
qml_grep "session confirmation is a centred shared WindowDialog (D-182, D-335)" \
    'centered: true' "${SESSION_QML}"
qml_grep "session confirmation repeats the running-task warnings (D-335)" \
    'DialogWarning \{' "${SESSION_QML}"
qml_grep "session confirmation Esc / click outside returns to the grid (D-182)" \
    'onDismiss: root\.cancelConfirmation\(\)' "${SESSION_QML}"

# --- Dialogs (D-335) --------------------------------------------------------
DIALOG_QML="${QS_REPO}/shell/shared/WindowDialog.qml"
DIALOG_BUTTON_QML="${QS_REPO}/shell/shared/DialogButton.qml"
qml_grep "dialog scrim is translucent (D-335)" 'color: Theme\.c\.colScrim50' "${DIALOG_QML}"
qml_absent "no dialog uses the opaque scrim (D-335)" \
    'colScrim([^0-9A-Za-z]|$)' "${DIALOG_QML}" "${QS_REPO}/shell/shared/SelectionDialog.qml" \
    "${QS_REPO}/shell/TodoWidget.qml"
qml_grep "confirm dialog focuses its first button (D-182, D-335)" \
    'root\.centered && actionRow\.children\.length > 0' "${DIALOG_QML}"
qml_grep "dialog gives the keyboard focus back (D-335)" \
    'returnFocus\.forceActiveFocus' "${DIALOG_QML}"
qml_grep "dialog button shows the keyboard focus (D-335)" \
    'visible: root\.activeFocus' "${DIALOG_BUTTON_QML}"
qml_grep "dialog button changes shape when pressed (D-335)" \
    'buttonRadiusPressed: Tokens\.controlRadiusPressed' "${DIALOG_BUTTON_QML}"
qml_grep "dialog buttons are at least 44 px (DESIGN-15, D-335)" \
    'var dialogButtonHeight = touchTarget' "${QS_REPO}/shell/shared/Tokens.js"
for f in SessionMenu NightLightDialog TodoWidget FilesPropertiesDialog FilesSettingsDialog \
    files shared/SelectionDialog; do
    qml_grep "${f}.qml uses the shared WindowDialog (D-335)" \
        'WindowDialog \{' "${QS_REPO}/shell/${f}.qml"
done

# --- Media controls (MEDIA-1…4) ---------------------------------------------

echo
echo "Media controls (MEDIA-1…4, D-35):"
qml_grep "media module shows the MediaSession player (MEDIA-1, D-310)" \
    'MediaSession\.player' "${QS_REPO}/shell/MediaBar.qml"
qml_grep "media module shows title and artist (MEDIA-1)" \
    'trackTitle' "${QS_REPO}/shell/MediaBar.qml"
qml_grep "media card shows album art (MEDIA-1)" \
    'trackArtUrl' "${QS_REPO}/shell/MediaControls.qml"
qml_grep "media bar module shows the shared filled progress ring (MEDIA-1, D-170, D-219)" \
    'ClippedFilledCircularProgress' "${QS_REPO}/shell/MediaBar.qml"
qml_grep "media module shows playback progress (MEDIA-1)" \
    'position / player\.length' "${QS_REPO}/shell/MediaBar.qml"
qml_grep "media controls play/pause, next, previous (MEDIA-2)" \
    'togglePlaying\(\)' "${QS_REPO}/shell/MediaBar.qml"
qml_grep "media module updates position live (MEDIA-3)" \
    'positionChanged\(\)' "${QS_REPO}/shell/MediaBar.qml"
qml_grep "media module hidden without media or when dismissed (MEDIA-3, MEDIA-4, D-310)" \
    'visible: MediaSession\.shown' "${QS_REPO}/shell/MediaBar.qml"
qml_grep "resources group shrinks without media (BAR-4, D-310)" \
    'Layout\.fillWidth: MediaSession\.shown' "${QS_REPO}/shell/Bar.qml"
qml_grep "media controls card 440×160 for the control center (MEDIA-4, D-35, D-46)" \
    'Tokens\.mediaWidth' "${QS_REPO}/shell/MediaControls.qml"
qml_grep "bar module shown in the bar (MEDIA-4)" \
    'MediaBar \{' "${QS_REPO}/shell/Bar.qml"
qml_grep "hardware media keys control the active player (MEDIA-2)" \
    'play-pause|next track|previous track' "${HYPR_DIR}/modules/keybinds.lua"
qml_grep "media keys use playerctl (MEDIA-2)" \
    'playerctl play-pause' "${HYPR_DIR}/scripts/media-keys.sh"

# --- Clipboard history (CLIP-1…4) -------------------------------------------

echo
echo "Clipboard history (CLIP-1…4, SESSION-8, D-28):"
qml_grep "clipboard overlay lists cliphist entries (CLIP-1)" \
    'cliphist", "list"' "${QS_REPO}/shell/Clipboard.qml"
qml_grep "clipboard entries decode to thumbnails (CLIP-1)" \
    'cliphist decode' "${QS_REPO}/shell/Clipboard.qml"
qml_grep "selecting an entry copies it back with wl-copy (CLIP-2)" \
    'wl-copy' "${QS_REPO}/shell/Clipboard.qml"
qml_grep "individual clipboard delete (CLIP-2)" \
    'cliphist", "delete"' "${QS_REPO}/shell/Clipboard.qml"
qml_grep "clipboard delete closes stdin so cliphist finishes (CLIP-2, D-123)" \
    'stdinEnabled = false' "${QS_REPO}/shell/Clipboard.qml"
qml_grep "clear all clipboard entries (CLIP-2)" \
    'cliphist", "wipe"' "${QS_REPO}/shell/Clipboard.qml"
qml_grep "typing filters the clipboard history (CLIP-3)" \
    'root\.query = text' "${QS_REPO}/shell/Clipboard.qml"
qml_grep "clipboard recording via wl-paste watch cliphist store (CLIP-1/4)" \
    'wl-paste --type text --watch cliphist store' "${HYPR_DIR}/modules/autostart.lua"
qml_grep "clipboard image recording via wl-paste watch cliphist store (CLIP-1)" \
    'wl-paste --type image --watch cliphist store' "${HYPR_DIR}/modules/autostart.lua"
qml_grep "clipboard history keybind Super+V (CLIP-2, D-37)" \
    'toggle clipboard' "${HYPR_DIR}/modules/keybinds.lua"
qml_grep "cliphist keeps its persistent database across sessions (CLIP-4)" \
    'persists across sessions' "${QS_REPO}/shell/Clipboard.qml"

# --- Keybinds presence ------------------------------------------------------

echo
echo "Phase 6 keybindings in the Hyprland config (KEYS-1, D-37):"
for pair in \
    "Super+Space|toggle launcher" \
    "Super+C|sidebarRightToggle" \
    "Super+N|toggle notifications" \
    "Super+Tab|toggle overview" \
    "Super+V|toggle clipboard" \
    "Super+/|toggle cheatsheet" \
    "Ctrl+Alt+Delete|quickshell:sessionToggle"; do
    combo="${pair%%|*}"
    arg="${pair#*|}"
    if grep -qs -- "${arg}" "${HYPR_DIR}/modules/keybinds.lua"; then
        ok "keybind ${combo} -> ${arg}"
    else
        bad "keybind ${combo} -> ${arg} (pattern '${arg}' not found in keybinds.lua)"
    fi
done
qml_grep "shell keybind helper runs qs -c shell ipc call shell" \
    'qs -c shell ipc call shell' "${HYPR_DIR}/modules/keybinds.lua"
qml_grep "Super+V stays clipboard history, float on Super+Alt+Space (D-93)" \
    'mod \.\. " \+ ALT \+ Space"' "${HYPR_DIR}/modules/keybinds.lua"

# --- Live checks (inside the Hyprland session) ------------------------------

echo
echo "Live shell session:"
in_session=0
if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
    in_session=1
fi

if (( in_session == 0 )); then
    note "no running Hyprland session found — live shell checks skipped"
    note "log in, then run this script from foot (Super+Return)"
else
    if pgrep -u "$(id -u)" -f 'quickshell -c shell' >/dev/null 2>&1; then
        ok "quickshell shell process running (quickshell -c shell — SHELL-1)"
    else
        bad "quickshell shell process running (run: bash ~/.config/hypr/scripts/shell-start.sh & / re-login)"
        if [[ -s "${HOME}/.config/quickshell-state/shell.log" ]]; then
            note "last quickshell output (${HOME}/.config/quickshell-state/shell.log):"
            tail -n 12 "${HOME}/.config/quickshell-state/shell.log" | sed 's/^/      /'
        fi
    fi

    if command -v qs >/dev/null 2>&1 && qs -c shell ipc show >/dev/null 2>&1; then
        ok "shell IPC reachable (qs -c shell ipc show)"
        ipc_show="$(qs -c shell ipc show 2>/dev/null || true)"
        for fn in toggle close osd state; do
            if grep -q "function ${fn}(" <<<"${ipc_show}"; then
                ok "IPC function registered: ${fn}"
            else
                bad "IPC function registered: ${fn}"
            fi
        done
        state_out="$(qs -c shell ipc call shell state 2>/dev/null || true)"
        if [[ "${state_out}" == *"overlay="* && "${state_out}" == *"panel="* ]]; then
            ok "shell state reachable via IPC (${state_out})"
        else
            bad "shell state reachable via IPC (got '${state_out:-no reply}')"
        fi
    else
        bad "shell IPC reachable (qs -c shell ipc show — is quickshell -c shell running?)"
    fi

    # Notification daemon: the shell owns org.freedesktop.Notifications and no
    # other daemon (dunst/mako/swaync) runs (NOTIF-1).
    if command -v busctl >/dev/null 2>&1; then
        owner="$(busctl --user --no-pager call org.freedesktop.DBus /org/freedesktop/DBus \
            org.freedesktop.DBus NameHasOwner s org.freedesktop.Notifications 2>/dev/null || true)"
        if [[ "${owner}" == *"true"* ]]; then
            ok "org.freedesktop.Notifications has an owner (NOTIF-1)"
        else
            bad "org.freedesktop.Notifications has an owner (got '${owner:-no reply}')"
        fi
    else
        bad "busctl available for the notification daemon check"
    fi
    other_daemon=0
    for daemon in dunst mako swaync; do
        if pgrep -u "$(id -u)" -x "${daemon}" >/dev/null 2>&1; then
            bad "no other notification daemon runs (found ${daemon} — NOTIF-1)"
            other_daemon=1
        fi
    done
    (( other_daemon == 0 )) && ok "no other notification daemon (dunst/mako/swaync) is running (NOTIF-1)"

    # One bar layer surface per monitor (SHELL-3, BAR-1)
    if command -v jq >/dev/null 2>&1; then
        monitors="$(hyprctl monitors -j 2>/dev/null | jq 'length' 2>/dev/null || echo 0)"
        bars="$(hyprctl layers -j 2>/dev/null | jq '[.. | objects | select(.namespace? == "quickshell-bar")] | length' 2>/dev/null || echo 0)"
        if (( monitors > 0 && bars >= monitors )); then
            ok "one quickshell-bar layer surface per monitor (${bars} bars on ${monitors} monitor(s) — SHELL-3, BAR-1)"
        else
            bad "one quickshell-bar layer surface per monitor (${bars} bars on ${monitors} monitor(s) — check the shell and that nothing is fullscreen)"
        fi
        bg_layers="$(hyprctl layers -j 2>/dev/null | jq '[.. | objects | select(.namespace? == "quickshell:background")] | length' 2>/dev/null || echo 0)"
        if (( monitors > 0 && bg_layers >= monitors )); then
            ok "one quickshell:background layer surface per monitor (${bg_layers} on ${monitors} monitor(s) — THEME-1/5, D-201)"
        else
            bad "one quickshell:background layer surface per monitor (${bg_layers} on ${monitors} monitor(s) — check the shell Background layer, D-201)"
        fi
    else
        note "jq not available — skipped the bar layer count"
    fi

    # Clipboard watchers (CLIP-1/4)
    if pgrep -u "$(id -u)" -f 'wl-paste --type text --watch cliphist store' >/dev/null 2>&1; then
        ok "cliphist text watcher running (SESSION-8, CLIP-1/4)"
    else
        bad "cliphist text watcher running (autostart — re-login or run: wl-paste --type text --watch cliphist store &)"
    fi
    if pgrep -u "$(id -u)" -f 'wl-paste --type image --watch cliphist store' >/dev/null 2>&1; then
        ok "cliphist image watcher running (CLIP-1)"
    else
        bad "cliphist image watcher running (autostart — re-login or run: wl-paste --type image --watch cliphist store &)"
    fi

    # Palette files (Phase 7 generates them; Phase 6 uses the built-in baseline)
    if [[ -f "${HOME}/.cache/quickshell/palette-dark.json" ]]; then
        note "palette-dark.json present — wallpaper palette loaded live (Phase 7)"
    else
        note "no palette-dark.json yet — shell uses the built-in dark/light baseline (palette generator is Phase 7)"
    fi

    # Quickshell must be built against the installed Qt release (D-121, D-315).
    qt_line="$(quickshell --version --verbose 2>/dev/null | grep -m1 '^Qt:' || true)"
    if [[ "${qt_line}" =~ ^Qt:\ ([0-9.]+)\ \(built\ against\ ([0-9.]+)\) ]]; then
        if [[ "${BASH_REMATCH[1]}" == "${BASH_REMATCH[2]}" ]]; then
            ok "quickshell is built against the installed Qt ${BASH_REMATCH[1]} (D-315)"
        else
            bad "quickshell is built against Qt ${BASH_REMATCH[2]}, installed is ${BASH_REMATCH[1]} — run: bash common/scripts/rebuild-quickshell.sh (D-315)"
        fi
    else
        bad "quickshell reports its Qt versions (D-315)"
    fi
fi

qml_grep "install.sh rebuilds quickshell for the installed Qt (D-315)" \
    'rebuild-quickshell\.sh' "${REPO_ROOT}/install.sh"
qml_grep "quickshell source falls back to the upstream git tag (D-315)" \
    'archive --format=tar.gz --prefix=quickshell/' "${SCRIPT_DIR}/rebuild-quickshell.sh"
qml_absent "quickshell rebuild never skips the source checksum (D-315)" \
    'skipchecksums|skipinteg' "${SCRIPT_DIR}/rebuild-quickshell.sh"

# --- Manual checks still required -------------------------------------------

echo
echo "Interactive checks still required (docs/how/06-shell-core.md):"
echo "  [ ] Bar, launcher, notifications, OSD, overview, cheatsheet, media,"
echo "      clipboard, session screen, fullscreen behaviour:"
echo "        bash common/scripts/shell-checks.sh"
echo "  [ ] Notifications: notify-send popup, history, DND suppression, fullscreen suppression"
echo "  [ ] Hardware keys show the OSD; media keys control the active player"
echo "  [ ] Phase 7 panels (control center, Wi-Fi, Bluetooth, audio, display) are not part of Phase 6"

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 && "${in_session}" -eq 1 ]]; then
    echo "Done: ${pass} automated checks passed, 0 failed — complete the interactive checks above to close Phase 6."
    exit 0
elif [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} static checks passed, 0 failed — the live shell checks did not run."
    echo "Log in, then run this script inside Hyprland to complete Phase 6 verification."
    exit 1
fi
echo "Done: ${pass} automated checks passed, ${fail} failed — Phase 6 shell core is not complete yet."
exit 1
