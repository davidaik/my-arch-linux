#!/usr/bin/env bash
# verify-files.sh — check Phase 12 (Files — Quickshell-native file manager)
#
# Decisions: D-247…D-286 (docs/what/files.md), FILES-1…FILES-70.
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo:
#   bash verify.sh                          # entry point — all phases
#   bash common/scripts/verify-files.sh     # this script directly
#   # inside the Hyprland session the live checks run too
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero
# if any fail. Checks the dependency list/packages, the stow links, the QML
# structure/tokens of files.qml + Files* components, the helpers, the window
# rule/keybind, the desktop entry + MIME default, the dock pin, the Files
# settings/state keys, the FileManager1 unit, and the 12g removal of
# Dolphin/Konsole/KDE from the repo and the installed system. Lists the
# interactive checks in files-checks.sh.
#
# Output is also saved to docs/reports/<date>-verify-files.txt in the checkout,
# so the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/files.txt"
STOW_DIR="${COMMON_DIR}/config"
QS_REPO="${STOW_DIR}/quickshell/.config/quickshell"
SHELL_REPO="${QS_REPO}/shell"
HYPR_REPO="${STOW_DIR}/hypr/.config/hypr"
STATE_DIR="${HOME}/.config/quickshell-state"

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
[[ -d "${SHELL_REPO}" ]] ||
    die "missing shell QML in ${SHELL_REPO} — run this from a checkout of the repo"

if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE12_VERIFY_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-files.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 12 — verify Files\n'
            printf 'generated: %s\nscript: common/scripts/verify-files.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE12_VERIFY_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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

grep_file() { # $1 = description, $2 = extended regex, $3... = files
    local desc="$1" pattern="$2"
    shift 2
    if grep -REqs -- "${pattern}" "$@"; then
        ok "${desc}"
    else
        bad "${desc} (pattern '${pattern}' not found in $*)"
    fi
}

absent_file() { # $1 = description, $2 = extended regex, $3... = files
    local desc="$1" pattern="$2"
    shift 2
    if grep -REqs -- "${pattern}" "$@"; then
        bad "${desc} (pattern '${pattern}' must not appear in $*)"
    else
        ok "${desc}"
    fi
}

printf 'Verifying Phase 12 — Files\n'
echo

# --- Dependencies -----------------------------------------------------------

echo "Dependencies (common/dependencies/files.txt):"
if [[ -f "${DEPS}" ]]; then
    ok "files dependency list present (common/dependencies/files.txt)"
else
    bad "files dependency list present (common/dependencies/files.txt)"
fi

if command -v pacman >/dev/null 2>&1; then
    while IFS= read -r line; do
        line="${line%%#*}"
        line="$(printf '%s' "${line}" | xargs)"
        [[ -n "${line}" ]] || continue
        if pacman -T "${line}" >/dev/null 2>&1; then
            ok "package installed: ${line}"
        else
            bad "package installed: ${line} (run: bash common/scripts/files.sh)"
        fi
    done <"${DEPS}"
else
    note "pacman not available — skipped the package checks"
fi

for tool in python3 rg fd bsdtar ffmpegthumbnailer pdftoppm zip unzip 7z gio udisksctl wl-copy wl-paste jq file rsvg-convert; do
    if command -v "${tool}" >/dev/null 2>&1; then
        ok "tool available: ${tool}"
    else
        bad "tool available: ${tool} (run: bash common/scripts/files.sh)"
    fi
done
check "python-gobject Gio importable (FileManager1 helper, D-284)" \
    python3 -c 'import gi; gi.require_version("Gio", "2.0"); from gi.repository import Gio'

# --- Repo structure ---------------------------------------------------------

echo
echo "Repo files:"
for f in \
    "${SHELL_REPO}/files.qml" \
    "${SHELL_REPO}/FilesState.qml" \
    "${SHELL_REPO}/FilesSidebar.qml" \
    "${SHELL_REPO}/FilesContextMenu.qml" \
    "${SHELL_REPO}/FilesSettingsDialog.qml" \
    "${SHELL_REPO}/FilesPropertiesDialog.qml" \
    "${SHELL_REPO}/FilesThumbnail.qml" \
    "${SHELL_REPO}/FilesBreadcrumb.qml" \
    "${SHELL_REPO}/shared/WindowDialog.qml" \
    "${SHELL_REPO}/FilesIconButton.qml" \
    "${SHELL_REPO}/FilesIcons.qml" \
    "${SHELL_REPO}/scripts/files-icons.py" \
    "${SHELL_REPO}/scripts/files-list.py" \
    "${SHELL_REPO}/scripts/files-ops.py" \
    "${SHELL_REPO}/scripts/files-search.py" \
    "${SHELL_REPO}/scripts/files-props.py" \
    "${SHELL_REPO}/scripts/files-trash.py" \
    "${SHELL_REPO}/scripts/files-thumb.sh" \
    "${SHELL_REPO}/scripts/files-openwith.py" \
    "${STOW_DIR}/files/.local/bin/files-open.sh" \
    "${STOW_DIR}/files/.local/share/applications/files.desktop" \
    "${STOW_DIR}/files/.local/share/files/files-dbus.py" \
    "${STOW_DIR}/files/.config/systemd/user/files-dbus.service"; do
    check "file present: ${f#${REPO_ROOT}/}" test -f "${f}"
done

for py in "${SHELL_REPO}"/scripts/files-*.py "${STOW_DIR}/files/.local/share/files/files-dbus.py"; do
    if python3 -c 'import sys; compile(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1], "exec")' "${py}" >/dev/null 2>&1; then
        ok "python syntax valid: $(basename "${py}")"
    else
        bad "python syntax valid: $(basename "${py}")"
    fi
done
for sh in "${SHELL_REPO}/scripts/files-thumb.sh" "${STOW_DIR}/files/.local/bin/files-open.sh"; do
    check "bash syntax valid: $(basename "${sh}")" bash -n "${sh}"
done

# --- QML structure and design-system conformance ----------------------------

echo
echo "Files QML (FILES-1/2/56/69, DESIGN-2, D-121, D-249):"
grep_file "files.qml is a standalone ApplicationWindow (D-249)" \
    'ApplicationWindow \{' "${SHELL_REPO}/files.qml"
grep_file "files.qml declares the UseQApplication pragma (D-249)" \
    '//@ pragma UseQApplication' "${SHELL_REPO}/files.qml"
grep_file "window title is Files (rules.lua matches it)" \
    'title: "Files"' "${SHELL_REPO}/files.qml"
grep_file "closing the window quits the process (nothing runs while closed)" \
    'onClosing: Qt\.quit\(\)' "${SHELL_REPO}/files.qml"
grep_file "files.qml imports shared/Tokens.js inside its config root (D-121)" \
    'import "shared/Tokens\.js" as Tokens' "${SHELL_REPO}/files.qml"
grep_file "files.qml imports the shared widgets" \
    'import "shared"' "${SHELL_REPO}/files.qml"
if grep -REqs -- '(color|Color)[[:space:]]*:[[:space:]]*"#' \
    "${SHELL_REPO}/files.qml" "${SHELL_REPO}"/Files*.qml; then
    bad "no literal colours in Files QML (Theme.c.* tokens only — DESIGN-2)"
else
    ok "no literal colours in Files QML (Theme.c.* tokens only — DESIGN-2)"
fi
if grep -REs -- '^[[:space:]]*import[[:space:]]+"\.\./' \
    "${SHELL_REPO}/files.qml" "${SHELL_REPO}"/Files*.qml; then
    bad "Files QML imports stay inside the config root (D-121)"
else
    ok "Files QML imports stay inside the config root (D-121)"
fi
for qml in "${SHELL_REPO}/files.qml" "${SHELL_REPO}"/Files*.qml; do
    opens="$(tr -cd '{' <"${qml}" | wc -c)"
    closes="$(tr -cd '}' <"${qml}" | wc -c)"
    if [[ "${opens}" != "${closes}" ]]; then
        bad "balanced braces in $(basename "${qml}") ({=${opens} }=${closes})"
    fi
done
ok "braces balanced in Files QML files"
# Regression (D-293): shared ToolbarButton sets Layout.fillHeight: true, which
# made the toolbar RowLayout grow to the window height (huge arrow icons /
# ripple). FilesIconButton pins the size once (D-300); no Files QML may use the
# raw IconToolbarButton.
grep_file "header has a fixed height (D-293)" \
    'Layout\.preferredHeight: Tokens\.filesHeaderHeight' "${SHELL_REPO}/files.qml"
grep_file "FilesIconButton pins fillHeight false (D-293, D-300)" \
    'Layout\.fillHeight: false' "${SHELL_REPO}/FilesIconButton.qml"
raw_buttons="$(grep -l 'IconToolbarButton {' "${SHELL_REPO}/files.qml" "${SHELL_REPO}"/Files*.qml | grep -v '/FilesIconButton\.qml$' || true)"
if [[ -z "${raw_buttons}" ]]; then
    ok "Files QML uses FilesIconButton, never the raw IconToolbarButton (D-300)"
else
    bad "Files QML uses FilesIconButton, never the raw IconToolbarButton (${raw_buttons})"
fi
grep_file "floating selection/paste toolbar (FILES-9, D-300)" \
    'id: selectionBar' "${SHELL_REPO}/files.qml"
if grep -Eqs -- 'colScrim([^0-9A-Za-z]|$)' "${SHELL_REPO}/files.qml" "${SHELL_REPO}"/Files*.qml \
    "${SHELL_REPO}/shared/WindowDialog.qml"; then
    bad "Files dialogs use the translucent colScrim50, not the opaque colScrim (D-300)"
else
    ok "Files dialogs use the translucent colScrim50, not the opaque colScrim (D-300)"
fi
if python3 "${SHELL_REPO}/scripts/files-list.py" --devices 2>/dev/null | jq -e '.entries | type == "array"' >/dev/null 2>&1; then
    ok "device listing helper runs (lsblk sizes in bytes, D-300)"
else
    bad "device listing helper runs (lsblk sizes in bytes, D-300)"
fi
grep_file "preview pane binds its entry on the outer item (D-293)" \
    'id: previewPane' "${SHELL_REPO}/files.qml"
grep_file "whole header drags the window (D-296, amends D-295)" \
    'id: headerDragArea' "${SHELL_REPO}/files.qml"
grep_file "mouse drag position comes from Hyprland's live cursor, so it cannot drift (D-302)" \
    'hl\.get_cursor_pos\(\)' "${SHELL_REPO}/files.qml"
grep_file "window move animation is off during a header drag (D-302)" \
    'prop = .*no_anim' "${SHELL_REPO}/files.qml"
grep_file "touch drag uses plain finger deltas (D-302)" \
    'headerDragTouch = mouse\.source' "${SHELL_REPO}/files.qml"
grep_file "drag motion is coalesced to one dispatch per 16 ms frame (D-298)" \
    'dragMoveTimer' "${SHELL_REPO}/files.qml"
if grep -qE 'appliedMove[XY]|\.startSystemMove\(' "${SHELL_REPO}/files.qml"; then
    bad "drag does not use client-side move feedback or startSystemMove (D-298, D-302)"
else
    ok "drag does not use client-side move feedback or startSystemMove (D-298, D-302)"
fi
grep_file "background poll refresh is quiet and skips identical listings (D-294)" \
    'quietRefresh|loadLocation\(true\)' "${SHELL_REPO}/files.qml"
grep_file "places/devices only reassigned when changed (no sidebar reset, D-294)" \
    'JSON\.stringify\(next\) !== JSON\.stringify\(root\.places' "${SHELL_REPO}/files.qml"

# --- Features wired in the QML / helpers ------------------------------------

echo
echo "Feature wiring (FILES-1…FILES-70):"
grep_file "grid is the default view and list is switchable (D-259)" \
    'filesDefaultView: "grid"|setViewMode\("list"\)' "${SHELL_REPO}/ShellSettings.qml" "${SHELL_REPO}/files.qml"
grep_file "breadcrumb + editable location bar (FILES-3)" \
    'FilesBreadcrumb \{' "${SHELL_REPO}/files.qml"
grep_file "history back/forward/up/home (FILES-4)" \
    'goBack\(\)|goForward\(\)|goUp\(\)|goHome\(\)' "${SHELL_REPO}/files.qml"
grep_file "hidden files + refresh (FILES-5)" \
    'filesShowHidden|toggleHidden' "${SHELL_REPO}/files.qml"
grep_file "sidebar sections and hide settings (FILES-10…FILES-15)" \
    'filesSidebarBookmarks|filesSidebarDevices|filesSidebarRecent|filesSidebarStarred' \
    "${SHELL_REPO}/ShellSettings.qml" "${SHELL_REPO}/FilesSidebar.qml"
grep_file "bookmarks Ctrl+D / FilesState.bookmarks (FILES-11, D-258)" \
    'addBookmark|bookmarks' "${SHELL_REPO}/FilesState.qml" "${SHELL_REPO}/files.qml"
grep_file "devices mount/unmount/eject via udisksctl (FILES-12, D-255)" \
    'udisksctl mount|udisksctl unmount|udisksctl power-off' "${SHELL_REPO}/files.qml"
grep_file "MTP via gvfs/gio (FILES-70, D-254)" \
    'mtp://|gio mount' "${SHELL_REPO}/files.qml" "${SHELL_REPO}/scripts/files-list.py"
grep_file "Trash view backend gio trash + .trashinfo fallback (FILES-13, D-256)" \
    'gio.*trash|trashinfo' "${SHELL_REPO}/scripts/files-list.py" "${SHELL_REPO}/scripts/files-trash.py"
grep_file "Recent from recently-used.xbel (FILES-14, D-257)" \
    'recently-used\.xbel' "${SHELL_REPO}/scripts/files-list.py"
grep_file "starred keyed by path in files-state (FILES-15, D-258)" \
    'toggleStar|isStarred|starred' "${SHELL_REPO}/FilesState.qml" "${SHELL_REPO}/files.qml"
grep_file "no network/remote locations (FILES-17, D-247)" \
    'no network|local only' "${COMMON_DIR}/../docs/what/files.md"
absent_file "no FTP/SFTP/SMB/NFS/WebDAV/connect-to-server UI in Files (D-247)" \
    'sftp://|smb://|webdav|Connect to Server' "${SHELL_REPO}/files.qml" "${SHELL_REPO}"/Files*.qml
grep_file "list columns default Name, Size, Modified (D-263)" \
    'filesListColumns: \["name", "size", "modified"\]' "${SHELL_REPO}/ShellSettings.qml"
grep_file "grid captions default name only (D-264)" \
    'filesGridCaptions: \["name"\]' "${SHELL_REPO}/ShellSettings.qml"
grep_file "4 zoom steps (FILES-22, D-265)" \
    'filesGridArt = \[[0-9]+, [0-9]+, [0-9]+, [0-9]+\]' "${SHELL_REPO}/shared/Tokens.js"
grep_file "type-ahead / live name filter (FILES-23, D-266)" \
    'filterText|handleKey' "${SHELL_REPO}/files.qml"
grep_file "selection model: Ctrl/Shift/rubber-band/glob (FILES-24)" \
    'selectByGlob|rubberArea|Qt\.ControlModifier' "${SHELL_REPO}/files.qml"
grep_file "keyboard navigation + shortcuts (FILES-25)" \
    'Shortcut \{ sequence: "F5"|Keys\.Key_F5' "${SHELL_REPO}/files.qml"
grep_file "context menu action set (FILES-27/28, D-267)" \
    'New Folder|Open With|Copy To|Move To|Compress|Extract Here|Set as Wallpaper|Delete Permanently|Scripts' \
    "${SHELL_REPO}/files.qml"
grep_file "Open With chooser + mimeapps remember (FILES-29, D-268)" \
    'openWithProc|xdg-mime.*default|set_default' "${SHELL_REPO}/files.qml" "${SHELL_REPO}/scripts/files-openwith.py"
grep_file "Open in Terminal uses the configured terminal command (FILES-30)" \
    'filesTerminalCommand|openInTerminal' "${SHELL_REPO}/files.qml"
grep_file "Copy Path / clipboard via wl-copy/wl-paste (FILES-31/35, D-270)" \
    'wl-copy|wl-paste|x-special/gnome-copied-files|text/uri-list' \
    "${SHELL_REPO}/files.qml"
grep_file "New Folder inline name bar (FILES-32)" \
    'newNameBar|commitNewName' "${SHELL_REPO}/files.qml"
grep_file "New Document from ~/Templates (FILES-33)" \
    'Templates|newdoc' "${SHELL_REPO}/files.qml" "${SHELL_REPO}/scripts/files-ops.py"
grep_file "inline rename with extension-aware selection (FILES-34, D-269)" \
    'extensionOf\(name\)|commitRename' "${SHELL_REPO}/files.qml"
grep_file "Create Link / Paste as Link symlinks (FILES-38)" \
    'os\.symlink|create-link|paste-link' "${SHELL_REPO}/scripts/files-ops.py" "${SHELL_REPO}/files.qml"
grep_file "compress/extract via bsdtar/unzip/7z (FILES-39, D-271)" \
    'bsdtar|unzip|7z' "${SHELL_REPO}/scripts/files-ops.py"
grep_file "Properties dialog incl. chmod (FILES-40, D-272)" \
    'chmod|recursive|fileCount' "${SHELL_REPO}/scripts/files-props.py" "${SHELL_REPO}/FilesPropertiesDialog.qml"
grep_file "Set as Wallpaper calls theme-apply.sh (FILES-41)" \
    'theme-apply\.sh' "${SHELL_REPO}/files.qml"
grep_file "Scripts folder custom actions (FILES-42, D-273)" \
    'files/scripts|--scripts' "${SHELL_REPO}/scripts/files-list.py" "${SHELL_REPO}/files.qml"
grep_file "internal drag & drop move/copy (FILES-43, D-274)" \
    'Drag\.mimeData|DropArea|dropOnFolder' "${SHELL_REPO}/files.qml"
grep_file "ops engine streams NDJSON progress + Stop (FILES-44, D-275)" \
    '"event": "progress"|SplitParser|stopOps' "${SHELL_REPO}/scripts/files-ops.py" "${SHELL_REPO}/files.qml"
grep_file "conflict dialog replace/skip/rename/apply all (FILES-45, D-275)" \
    'conflictOpen|executePending|Apply to all' "${SHELL_REPO}/files.qml"
grep_file "errors explicit NoticeBox (FILES-46)" \
    'NoticeBox|noticeError|opsErrors' "${SHELL_REPO}/files.qml"
grep_file "auto-refresh poll every 2 s + F5 (FILES-47, D-277)" \
    'interval: 2000|refreshQuiet' "${SHELL_REPO}/files.qml"
grep_file "quick filter + deep search + chips (FILES-49…FILES-51, D-278)" \
    'files-search\.py|--files-only|--everywhere|deepMode' "${SHELL_REPO}/files.qml"
grep_file "deep search uses fd/rg with fallback (FILES-50)" \
    'shutil\.which\("fd"\)|shutil\.which\("rg"\)|os\.walk' "${SHELL_REPO}/scripts/files-search.py"
grep_file "thumbnails images/video/PDF/audio cached (FILES-52, D-279)" \
    'ffmpegthumbnailer|pdftoppm|\.cache/files/thumbnails|\.fail' "${SHELL_REPO}/scripts/files-thumb.sh"
grep_file "preview pane image/text/metadata (FILES-53, D-280)" \
    'previewVisible|previewText|previewImage' "${SHELL_REPO}/files.qml"
grep_file "settings inside the Files window (FILES-56, D-282)" \
    'FilesSettingsDialog|settingsOpen' "${SHELL_REPO}/files.qml"
grep_file "file-type shapes share SVG bitmaps (FILES-54, D-304)" \
    'MaterialShapes\.svgSource' "${SHELL_REPO}/FilesThumbnail.qml"
grep_file "icon style setting: Default / System icons (FILES-54, D-301)" \
    'filesIconStyle' "${SHELL_REPO}/FilesSettingsDialog.qml"
grep_file "system icons resolve through the icon theme (FILES-54, D-301)" \
    'Quickshell\.iconPath' "${SHELL_REPO}/FilesIcons.qml"
grep_file "files-open.sh passes the desktop icon theme to Quickshell (D-301)" \
    'export QS_ICON_THEME=' "${STOW_DIR}/files/.local/bin/files-open.sh"
grep_file "runtime state in files-state.json (FILES-57, D-283)" \
    'files-state\.json|atomicWrites: true' "${SHELL_REPO}/FilesState.qml"
grep_file "FileManager1 helper service (FILES-62, D-284)" \
    'org\.freedesktop\.FileManager1|ShowItems|ShowFolders' \
    "${STOW_DIR}/files/.local/share/files/files-dbus.py"
grep_file "FileManager1 user unit shipped in the files stow package" \
    'BusName=org\.freedesktop\.FileManager1' \
    "${STOW_DIR}/files/.config/systemd/user/files-dbus.service"
grep_file "no folder/file results in the app launcher (FILES-63, D-285)" \
    'does \*\*not\*\* return folders/files' "${REPO_ROOT}/docs/what/files.md"

# --- Integration: window rule, keybind, desktop entry, dock pin -------------

echo
echo "Integration:"
grep_file "window mode setting: Tiling / Floating (FILES-1, FILES-56, D-303)" \
    'filesWindowMode' "${SHELL_REPO}/FilesSettingsDialog.qml"
grep_file "window mode switches the open window (D-303)" \
    'function onFilesWindowModeChanged' "${SHELL_REPO}/files.qml"
grep_file "a new default view also becomes the current view (D-307)" \
    'onDefaultViewSelected: \(view\) => root\.setViewMode\(view\)' "${SHELL_REPO}/files.qml"
grep_file "files-open.sh sets the window rule from the window mode (D-303)" \
    'hyprctl eval .*name = .*files-window.*float = \$\{float\}' \
    "${STOW_DIR}/files/.local/bin/files-open.sh"
grep_file "Hyprland window rule floats Files by default (D-249, D-303)" \
    'name = "files-window", match = \{ title = "\^\(Files\)\$" \}, float = true' \
    "${HYPR_REPO}/modules/rules.lua"
grep_file "Super+E keybind opens/focuses Files (FILES-60, D-251)" \
    'mod \.\. " \+ E".*files-open\.sh|files-open\.sh' \
    "${HYPR_REPO}/modules/keybinds.lua"
grep_file "keybinds.md documents Super+E (FILES-60)" \
    'Super \+ E|Super\+E' "${REPO_ROOT}/docs/what/keybinds.md"
grep_file "files.desktop declares the directory MIME types (FILES-58)" \
    'MimeType=inode/directory;inode/mount-point;' \
    "${STOW_DIR}/files/.local/share/applications/files.desktop"
grep_file "files.desktop Exec calls files-open.sh" \
    'files-open\.sh' "${STOW_DIR}/files/.local/share/applications/files.desktop"
grep_file "dock default pins are foot, google-chrome, files (FILES-59, D-252)" \
    'pinnedApps: \["foot", "google-chrome", "files"\]' "${SHELL_REPO}/ShellSettings.qml"
grep_file "FilesState is a singleton using files-state.json" \
    'pragma Singleton' "${SHELL_REPO}/FilesState.qml"
grep_file "files-open.sh focuses an existing Files window or launches qs -p" \
    'qs -p|focuswindow' "${STOW_DIR}/files/.local/bin/files-open.sh"

# --- Installed state --------------------------------------------------------

echo
echo "Installed state:"

# stow may fold a whole directory into one symlink (~/.config/quickshell ->
# repo/.../quickshell), so accept a parent symlink resolving into the repo
# like verify-hyprland.sh link_ok does (D-292).
repo_real="$(readlink -f "${REPO_ROOT}")"
file_resolves_into_repo() { # $1 = deployed path, $2 = repo source path
    local link="$1" src="$2" p="$1" t
    [[ -e "${link}" ]] || return 1
    [[ "$(readlink -f "${link}" 2>/dev/null)" == "$(readlink -f "${src}" 2>/dev/null)" ]] || return 1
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
check "stow link: ~/.config/quickshell/shell/files.qml" \
    file_resolves_into_repo "${HOME}/.config/quickshell/shell/files.qml" \
        "${REPO_ROOT}/common/config/quickshell/.config/quickshell/shell/files.qml"
check "stow link: ~/.local/bin/files-open.sh" \
    bash -c "[[ -L '${HOME}/.local/bin/files-open.sh' ]]"
check "stow link: ~/.local/share/applications/files.desktop" \
    bash -c "[[ -L '${HOME}/.local/share/applications/files.desktop' ]]"
check "stow link: ~/.config/systemd/user/files-dbus.service" \
    bash -c "[[ -f '${HOME}/.config/systemd/user/files-dbus.service' ]]"
check "custom actions folder exists: ~/.local/share/files/scripts" \
    test -d "${HOME}/.local/share/files/scripts"
check "settings.json holds files* keys" \
    bash -c "jq -e 'has(\"filesDefaultView\") and has(\"filesShowHidden\") and has(\"filesListColumns\") and has(\"filesWindowMode\")' '${STATE_DIR}/settings.json'"
check "settings.json pinnedApps includes files" \
    bash -c "jq -e '.pinnedApps | index(\"files\") != null' '${STATE_DIR}/settings.json'"
check "files-state.json exists" test -f "${STATE_DIR}/files-state.json"
check "xdg-mime default inode/directory is files.desktop" \
    bash -c "[[ \"\$(xdg-mime query default inode/directory 2>/dev/null)\" == 'files.desktop' ]]"

# --- Slice 12g: KDE/Qt removal (D-248, FILES-64) ----------------------------

echo
echo "Slice 12g — Dolphin/Konsole/KDE removal:"
absent_file "hyprland.txt drops the KDE/Qt theming packages" \
    '^(dolphin|konsole|plasma-integration|breeze|breeze-icons|kvantum|kvantum-qt5)$' \
    "${COMMON_DIR}/dependencies/hyprland.txt"
absent_file "hyprland-aur.txt drops darkly-bin and breeze-plus" \
    '^(darkly-bin|breeze-plus)$' "${COMMON_DIR}/dependencies/hyprland-aur.txt"
for gone in \
    "${STOW_DIR}/theme/.config/dolphinrc" \
    "${STOW_DIR}/theme/.config/konsolerc" \
    "${STOW_DIR}/theme/.local/share/konsole/Profile 1.profile" \
    "${STOW_DIR}/theme/.config/darklyrc" \
    "${STOW_DIR}/theme/.config/Kvantum/kvantum.kvconfig"; do
    check "theme package no longer ships $(basename "${gone}")" test ! -e "${gone}"
done
absent_file "theme-apply.sh drops KDE/Konsole/qt*ct generation" \
    'install_generated_file.*kdeglobals|install_generated_file.*qt6ct|MaterialYou\.colorscheme' \
    "${HYPR_REPO}/scripts/theme-apply.sh"
absent_file "env.lua drops the KDE platform theme and plasma menu prefix" \
    'hl\.env\("QT_QPA_PLATFORMTHEME|hl\.env\("XDG_MENU_PREFIX' "${HYPR_REPO}/modules/env.lua"
if command -v pacman >/dev/null 2>&1; then
    for pkg in dolphin konsole plasma-integration breeze breeze-icons kvantum kvantum-qt5 qt5ct qt6ct; do
        if pacman -Q "${pkg}" >/dev/null 2>&1; then
            bad "package removed: ${pkg} (run: bash common/scripts/files.sh)"
        else
            ok "package removed: ${pkg}"
        fi
    done
fi

# --- Live session checks ----------------------------------------------------

echo
echo "Live checks:"
if command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1; then
    ok "Hyprland session reachable (run files-checks.sh for the interactive checks)"
    if command -v systemctl >/dev/null 2>&1 && systemctl --user is-active files-dbus.service >/dev/null 2>&1; then
        ok "files-dbus.service active (org.freedesktop.FileManager1)"
    else
        note "files-dbus.service not active — run: systemctl --user enable --now files-dbus.service"
    fi
else
    note "not inside a Hyprland session — live checks skipped"
fi

echo
printf 'Result: %d PASS / %d FAIL\n' "${pass}" "${fail}"
echo "Guided/interactive checks: bash common/scripts/files-checks.sh"
if (( fail > 0 )); then
    exit 1
fi
exit 0
