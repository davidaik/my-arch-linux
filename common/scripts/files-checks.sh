#!/usr/bin/env bash
# files-checks.sh — Phase 12: Files checks (automated + guided)
#
# Decisions: D-247…D-286 (docs/what/files.md; FILES-1…FILES-70).
#
# Run INSIDE a Hyprland session (with the shell running) as your normal user,
# from a checkout of the repo:
#   bash common/scripts/files-checks.sh                # all sections
#   bash common/scripts/files-checks.sh evidence       # only one section
#   bash common/scripts/files-checks.sh --list         # section names
#
# Sections:
#   evidence    — automated: helpers, state files, desktop/MIME, unit, window
#   window      — guided: Super+E window, float, Esc closes/quits, start at Home
#   browse      — guided: grid/list, sort, columns, zoom, breadcrumb/Ctrl+L,
#                 history, hidden, sidebar places, bookmarks, devices, Trash,
#                 Recent, Starred, MTP
#   menus       — guided: context menus, Open With, Open in Terminal, Copy
#                 Path, Properties/chmod, Set as Wallpaper, Scripts
#   operations  — guided: new folder/document, rename, copy/cut/paste, move,
#                 trash/restore/empty/delete, link, compress/extract, conflict
#                 dialog, progress card, auto-refresh
#   search      — guided: quick filter, deep search, chips, thumbnails, preview
#   settings    — guided: settings dialog persistence, files-state.json
#   integration — guided: xdg-open ~, dock pin, launcher, FileManager1
#   cleanup     — automated: Dolphin/KDE stack gone
#
# Interactive: it runs commands, asks for what only a person can observe and
# offers to skip any check. Safe to re-run.
#
# Output is also saved to docs/reports/<date>-files-checks.txt in the checkout,
# so the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
STATE_DIR="${HOME}/.config/quickshell-state"
FILES_OPEN="${HOME}/.local/bin/files-open.sh"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Arguments / report capture --------------------------------------------

if [[ $# -gt 0 && ( "$1" == "--list" || "$1" == "-h" || "$1" == "--help" ) ]]; then
    printf '%s\n' evidence window browse menus operations search settings integration cleanup
    exit 0
fi

if [[ -z "${PHASE12_CHECKS_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        suffix=""
        if (( $# > 0 )); then
            suffix="-$(printf '%s-' "$@" | tr -c 'A-Za-z0-9' '-' | sed -e 's/--*/-/g' -e 's/-$//')"
        fi
        report_file="${report_dir}/$(date +%F)-files-checks${suffix}.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 12 — Files checks\n'
            printf 'generated: %s\nscript: common/scripts/files-checks.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE12_CHECKS_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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
[[ -t 0 ]] || die "files-checks.sh is interactive — run it in a terminal (stdin is not a TTY)"
[[ ${EUID} -ne 0 ]] || die "run as your normal user (not root)"
[[ -f "${FILES_OPEN}" ]] || die "missing ${FILES_OPEN} — run: bash common/scripts/files.sh"
if [[ -z "${XDG_RUNTIME_DIR:-}" && -d "/run/user/$(id -u)" ]]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
fi

# --- Result helpers ---------------------------------------------------------

pass=0
fail=0
skip=0

section() { printf '\n=== %s ===\n' "$*"; }
ok() { printf '  [PASS] %s\n' "$*"; pass=$((pass + 1)); }
bad() { printf '  [FAIL] %s\n' "$*"; fail=$((fail + 1)); }
skipped() { printf '  [SKIP] %s\n' "$*"; skip=$((skip + 1)); }
note() { printf '  [NOTE] %s\n' "$*"; }

ask_result() { # $1 = what the user observed
    local ans
    while true; do
        printf '  Result for "%s" — [p]ass / [f]ail / [s]kip (default skip): ' "$1"
        if ! read -r ans; then
            printf '\n'
            skipped "$1"
            return
        fi
        case "${ans:-s}" in
            p|P) ok "$1"; return ;;
            f|F) bad "$1"; return ;;
            *) skipped "$1"; return ;;
        esac
    done
}

want_section() {
    (( $# == 0 )) && return 0
    local want
    for want in "$@"; do
        [[ "${want}" == "${current_section}" ]] && return 0
    done
    return 1
}

section_names=("$@")
current_section=""

# --- evidence ---------------------------------------------------------------

current_section="evidence"
if want_section "${section_names[@]}"; then
    section "evidence"
    for tool in python3 rg fd bsdtar ffmpegthumbnailer pdftoppm 7z gio udisksctl wl-copy; do
        if command -v "${tool}" >/dev/null 2>&1; then
            ok "tool available: ${tool}"
        else
            bad "tool available: ${tool}"
        fi
    done
    if jq -e 'has("filesDefaultView")' "${STATE_DIR}/settings.json" >/dev/null 2>&1; then
        ok "settings.json has the files* keys"
    else
        bad "settings.json has the files* keys"
    fi
    if [[ -f "${STATE_DIR}/files-state.json" ]]; then
        ok "files-state.json present: $(jq -c '{bookmarks: (.bookmarks|length), starred: (.starred|length), lastView}' "${STATE_DIR}/files-state.json" 2>/dev/null || echo '?')"
    else
        bad "files-state.json present"
    fi
    if [[ "$(xdg-mime query default inode/directory 2>/dev/null || true)" == "files.desktop" ]]; then
        ok "inode/directory default handler is files.desktop"
    else
        bad "inode/directory default handler is files.desktop"
    fi
    if systemctl --user is-active files-dbus.service >/dev/null 2>&1; then
        ok "files-dbus.service active"
    else
        note "files-dbus.service not active"
    fi
    if command -v busctl >/dev/null 2>&1 && busctl --user status org.freedesktop.FileManager1 >/dev/null 2>&1; then
        ok "org.freedesktop.FileManager1 owned on the session bus"
    else
        note "org.freedesktop.FileManager1 not owned on the session bus"
    fi
    if grep -q 'org.freedesktop.FileManager1' "${HOME}/.config/systemd/user/files-dbus.service" 2>/dev/null; then
        ok "FileManager1 unit deployed"
    else
        bad "FileManager1 unit deployed"
    fi
    if pgrep -f 'quickshell.*files\.qml' >/dev/null 2>&1; then
        note "a Files qs -p process is currently running"
    else
        ok "no Files process running while the window is closed (closed-cost budget)"
    fi
fi

# --- window -----------------------------------------------------------------

current_section="window"
if want_section "${section_names[@]}"; then
    section "window"
    echo "  1. Press Super+E (FILES-60) — the Files window should open as a floating"
    echo "     rounded window (tiled when Window mode is Tiling, D-303) titled Files, starting at Home (FILES-1/7)."
    bash "${FILES_OPEN}" "${HOME}" >/dev/null 2>&1 || true
    sleep 2
    ask_result "Super+E opens the Files window in the chosen window mode at Home (FILES-1, FILES-7, FILES-60)"
    if hyprctl clients -j 2>/dev/null | grep -q '"title": "Files"'; then
        ok "Hyprland client titled Files exists"
    else
        bad "Hyprland client titled Files exists"
    fi
    echo "  2. Press Esc with nothing selected: the window should close and the qs -p"
    echo "     process should exit (nothing runs while closed, FILES-1)."
    ask_result "Esc closes Files and quits its qs -p process (FILES-1)"
    echo "  3. Right-click the dock pin / run 'files-open.sh ~/Documents': the window"
    echo "     should open at Documents (FILES-7, FILES-58)."
    ask_result "files-open.sh <path> opens that folder (FILES-7)"
fi

# --- browse -----------------------------------------------------------------

current_section="browse"
if want_section "${section_names[@]}"; then
    section "browse"
    bash "${FILES_OPEN}" "${HOME}" >/dev/null 2>&1 || true
    sleep 1
    echo "  1. Grid is the default view; Ctrl+1 list, Ctrl+2 grid (FILES-18, D-259)."
    ask_result "Grid/list switcher and Ctrl+1/Ctrl+2 work; grid is default (FILES-18)"
    echo "  2. Sort by clicking headers; folders first, name A→Z default (FILES-19)."
    ask_result "Sorting, reverse and folders-first work (FILES-19)"
    echo "  3. List columns are Name, Size, Modified; chooser adds more (FILES-20)."
    ask_result "List columns + column chooser work (FILES-20)"
    echo "  4. Ctrl+= / Ctrl+- / Ctrl+0 change zoom in 4 steps per view (FILES-22)."
    ask_result "Zoom works and persists per view (FILES-22)"
    echo "  5. Ctrl+L opens editable location; ~ expands; breadcrumb segments navigate;"
    echo "     Alt+Left/Right, Alt+Up/Backspace, Alt+Home work (FILES-3/4)."
    ask_result "Breadcrumb, Ctrl+L, history, up and home work (FILES-3/4)"
    echo "  6. Ctrl+H toggles hidden files; F5 refreshes (FILES-5)."
    ask_result "Ctrl+H and F5 work (FILES-5)"
    echo "  7. Sidebar: Home, XDG dirs, Bookmarks (Ctrl+D), Starred, Recent, Trash,";
    echo "     Devices (mount/unmount/eject); a phone appears under Devices (FILES-10/70)."
    ask_result "Sidebar sections, bookmarks, starred, Trash, Recent and Devices/MTP work (FILES-10…15, FILES-70)"
    echo "  8. Selection: click, Ctrl+click, Shift+click, rubber-band, Ctrl+A,"
    echo "     Ctrl+Shift+I, Ctrl+S glob (FILES-24)."
    ask_result "Selection model works (FILES-24)"
    echo "  9. Arrow keys, Home/End/PageUp/PageDown, Enter, Backspace, F2, Del,"
    echo "     Shift+Del, type-ahead letters (FILES-23/25)."
    ask_result "Keyboard navigation and type-ahead work (FILES-23/25)"
fi

# --- menus ------------------------------------------------------------------

current_section="menus"
if want_section "${section_names[@]}"; then
    section "menus"
    echo "  1. Background right-click: New Folder, New Document (Templates), Paste,"
    echo "     Paste as Link, Select All, Open in Terminal, Properties (FILES-27)."
    ask_result "Background context menu actions work (FILES-27)"
    echo "  2. Item right-click: Open, Open With…, Open in Terminal, Open Item"
    echo "     Location, Copy Path, Copy/Cut/Paste, Copy/Move To…, Rename, Create"
    echo "     Link, Compress/Extract, Set as Wallpaper, Star/Unstar, Trash, Delete"
    echo "     Permanently, Properties, Scripts (FILES-28)."
    ask_result "Item context menu actions work, inapplicable items hidden (FILES-28)"
    echo "  3. Open With… lists apps, remembering writes mimeapps.list (FILES-29)."
    ask_result "Open With chooser + remember work (FILES-29)"
    echo "  4. Copy Path puts the path on the clipboard; Open in Terminal starts foot"
    echo "     in the folder; Properties shows recursive size + chmod (FILES-31/40)."
    ask_result "Copy Path, Open in Terminal, Properties/chmod work (FILES-31, FILES-40)"
    echo "  5. Scripts submenu runs an executable from ~/.local/share/files/scripts/."
    ask_result "Scripts submenu runs with selected paths as arguments (FILES-42)"
fi

# --- operations -------------------------------------------------------------

current_section="operations"
if want_section "${section_names[@]}"; then
    section "operations"
    echo "  1. Ctrl+Shift+N new folder inline; New Document from Templates (FILES-32/33)."
    ask_result "New folder + New document work (FILES-32/33)"
    echo "  2. F2 inline rename validates names and conflicts; Esc cancels (FILES-34)."
    ask_result "Inline rename with extension-aware selection works (FILES-34)"
    echo "  3. Copy/Cut/Paste (Ctrl+C/X/V), Paste Into Folder, Copy To…, Move To…;"
    echo "     clipboard interops with another file manager/terminal (FILES-35/36)."
    ask_result "Copy/cut/paste, copy/move-to and clipboard interop work (FILES-35/36)"
    echo "  4. Del moves to Trash; in Trash Restore / Delete Permanently / Empty Trash;"
    echo "     Shift+Del permanent delete asks for confirmation (FILES-37)."
    ask_result "Trash, restore, empty trash and permanent delete work (FILES-37)"
    echo "  5. Create Link + Paste as Link create symlinks (FILES-38)."
    ask_result "Create Link and Paste as Link work (FILES-38)"
    echo "  6. Compress… (zip/tar.gz/tar.xz/tar.zst/7z) and Extract Here/To… (FILES-39)."
    ask_result "Compress and extract work with progress (FILES-39)"
    echo "  7. Copy onto an existing name opens the conflict dialog (Replace/Skip/"
    echo "     Rename/Cancel, Apply to all); the progress card has Stop; failures"
    echo "     appear in a notice (FILES-44…46)."
    ask_result "Conflict dialog, progress card with Stop and error notices work (FILES-44…46)"
    echo "  8. The view refreshes automatically after operations and every 2 s for"
    echo "     external changes (FILES-47)."
    ask_result "Auto-refresh (2 s poll) and F5 work (FILES-47)"
    echo "  9. Drag a file onto a folder in the view: moves; with Ctrl copies (FILES-43)."
    ask_result "Drag & drop inside the view moves/copies (FILES-43)"
fi

# --- search -----------------------------------------------------------------

current_section="search"
if want_section "${section_names[@]}"; then
    section "search"
    echo "  1. Ctrl+F filters the current folder live; Esc clears (FILES-49)."
    ask_result "Quick live name filter works (FILES-49)"
    echo "  2. Ctrl+Shift+F or the search button runs deep search (fd/rg); results"
    echo "     open their folder; chips narrow files/folders/type/scope; Stop cancels (FILES-50/51)."
    ask_result "Deep search, result navigation and filter chips work (FILES-50/51)"
    echo "  3. Thumbnails for images/video/PDF/audio appear and are cached under"
    echo "     ~/.cache/files/thumbnails/ (FILES-52)."
    ask_result "Thumbnails appear and cache (FILES-52)"
    echo "  4. Preview pane shows images with dimensions, text/code capped and"
    echo "     metadata; media opens externally (FILES-53)."
    ask_result "Preview pane works (FILES-53)"
fi

# --- settings ---------------------------------------------------------------

current_section="settings"
if want_section "${section_names[@]}"; then
    section "settings"
    echo "  1. Settings (bottom of the sidebar) edits default view, click policy, sort, hidden"
    echo "     files, date format, sidebar sections, thumbnails, preview pane,"
    echo "     confirmations, terminal command, columns and captions (FILES-56)."
    ask_result "Files settings dialog works and persists in settings.json (FILES-56/57)"
    echo "  2. Closing and reopening Files restores the last view, per-view zoom and"
    echo "     bookmarks/starred from files-state.json (FILES-57, D-283)."
    ask_result "View, zoom, bookmarks and starred persist in files-state.json (FILES-57)"
    echo "  3. Window mode: Tiling tiles the open window at once, Floating centres it at"
    echo "     the default size; the choice still applies after reopening Files (D-303)."
    ask_result "Window mode Tiling/Floating applies live and on reopen (FILES-1, D-303)"
fi

# --- integration ------------------------------------------------------------

current_section="integration"
if want_section "${section_names[@]}"; then
    section "integration"
    echo "  1. Run 'xdg-open ~' in foot — Files should open at Home (FILES-58)."
    ask_result "xdg-open ~ opens Files (FILES-58)"
    echo "  2. Click the Files pin in the dock — Files opens/focuses (FILES-59)."
    ask_result "Dock Files pin opens/focuses Files (FILES-59)"
    echo "  3. Run: busctl --user call org.freedesktop.FileManager1"
    echo "     /org/freedesktop/FileManager1 org.freedesktop.FileManager1 ShowFolders as 1 file://$HOME ''"
    echo "     — Files should open at Home (FILES-62)."
    ask_result "FileManager1 ShowFolders/Open opens Files at the path (FILES-62)"
    echo "  4. The app launcher has no folder/file result type (FILES-63)."
    ask_result "Launcher has no folder/file results (FILES-63)"
    if ! pgrep -f 'quickshell.*files\.qml' >/dev/null 2>&1; then
        ok "no Files process while closed (FILES-66/67)"
    else
        note "close the Files window before checking the closed-cost budget"
    fi
fi

# --- cleanup ----------------------------------------------------------------

current_section="cleanup"
if want_section "${section_names[@]}"; then
    section "cleanup (12g, D-248)"
    for pkg in dolphin konsole plasma-integration breeze breeze-icons kvantum kvantum-qt5 qt5ct qt6ct darkly-bin breeze-plus; do
        if pacman -Q "${pkg}" >/dev/null 2>&1; then
            bad "removed: ${pkg}"
        else
            ok "removed: ${pkg}"
        fi
    done
    if [[ -e "${HOME}/.config/kdeglobals" || -e "${HOME}/.config/qt6ct/qt6ct.conf" ]]; then
        note "stale generated KDE/qt*ct files still exist — run: bash common/scripts/files.sh"
    else
        ok "generated KDE/qt*ct files removed"
    fi
fi

echo
printf 'Result: %d PASS / %d FAIL / %d SKIP\n' "${pass}" "${fail}" "${skip}"
if (( fail > 0 )); then
    exit 1
fi
exit 0
