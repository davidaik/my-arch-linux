#!/usr/bin/env bash
# files.sh — Phase 12: Files, the Quickshell-native file manager
#
# Decisions: D-247…D-286 (Phase 12 plan in docs/what/files.md), D-248 (replace
# Dolphin and remove the KDE/Qt theming stack), D-249 (real Hyprland window),
# D-252 (files.desktop default for inode/directory + dock pin `files`), D-254
# (MTP via gvfs-mtp), D-284 (org.freedesktop.FileManager1 helper).
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo:
#   bash common/scripts/files.sh   (or: bash install.sh)
#
# Installs the packages in common/dependencies/files.txt, stows the `files`
# package (files-open.sh, files.desktop, files-dbus.py + user unit) and restows
# `quickshell` + `hypr`, registers files.desktop as the default directory
# handler, seeds the files* settings and ~/.local/share/files/scripts, enables
# the FileManager1 user unit, and (slice 12g) removes the KDE/Qt theming stack
# that only existed for Dolphin/Konsole. Idempotent: re-running is safe.
#
# Output is also saved to docs/reports/<date>-files.txt in the checkout, so the
# run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/files.txt"
STOW_DIR="${COMMON_DIR}/config"
QS_SRC="${STOW_DIR}/quickshell/.config/quickshell/shell"
STATE_DIR="${HOME}/.config/quickshell-state"

# Packages that only existed for Dolphin/Konsole and the KDE/Qt theming stack
# (D-248, FILES-64). Removed with pacman -Rns so the KDE dependency closure
# goes too.
REMOVED_PACKAGES=(
    dolphin konsole plasma-integration breeze breeze-icons kvantum kvantum-qt5
    qt5ct qt6ct darkly-bin breeze-plus
)

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE12_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-files.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 12 — Files\n'
            printf 'generated: %s\nscript: common/scripts/files.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE12_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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
[[ -f "${QS_SRC}/files.qml" ]] ||
    die "missing Phase 12 Files QML in ${QS_SRC} — run this from a checkout of the repo"
[[ -f "${STOW_DIR}/files/.local/bin/files-open.sh" ]] ||
    die "missing the files stow package — run this from a checkout of the repo"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root)"
command -v stow >/dev/null 2>&1 || die "stow is missing — install it (part of hyprland.txt)"
command -v jq >/dev/null 2>&1 || die "jq is missing — install it (part of hyprland.txt)"
command -v python3 >/dev/null 2>&1 || die "python3 is missing — install it (part of files.txt)"
command -v xdg-mime >/dev/null 2>&1 || die "xdg-mime is missing — install xdg-utils"

echo "Phase 12 — Files"
echo

# --- Packages (common/dependencies/files.txt) ------------------------------

echo "Packages (common/dependencies/files.txt):"
missing=()
while IFS= read -r line; do
    line="${line%%#*}"
    line="$(printf '%s' "${line}" | xargs)"
    [[ -n "${line}" ]] || continue
    pkg="${line%% *}"
    if pacman -T "${pkg}" >/dev/null 2>&1 || pacman -T "${line}" >/dev/null 2>&1; then
        echo "  installed: ${line}"
    else
        echo "  missing:   ${line}"
        missing+=("${line}")
    fi
done <"${DEPS}"

if (( ${#missing[@]} > 0 )); then
    echo
    echo "Installing ${#missing[@]} missing package(s) with sudo pacman -S --needed:"
    printf '  %s\n' "${missing[@]}"
    sudo pacman -S --needed --noconfirm "${missing[@]}"
else
    echo "  all packages already installed"
fi
echo

# --- Stow packages ----------------------------------------------------------

echo "Stowing packages 'files', 'quickshell' and 'hypr' into ${HOME}:"
mkdir -p "${HOME}/.config" "${HOME}/.local/share/applications" \
    "${HOME}/.local/bin" "${HOME}/.local/share/files/scripts" \
    "${HOME}/.config/systemd/user"
stow --restow --target="${HOME}" --dir="${STOW_DIR}" files
stow --restow --target="${HOME}" --dir="${STOW_DIR}" quickshell
stow --restow --target="${HOME}" --dir="${STOW_DIR}" hypr
printf '  %s -> %s\n' "${HOME}/.config/quickshell/shell/files.qml" \
    "$(readlink -f "${HOME}/.config/quickshell/shell/files.qml")"
printf '  %s -> %s\n' "${HOME}/.local/bin/files-open.sh" \
    "$(readlink -f "${HOME}/.local/bin/files-open.sh")"
printf '  %s -> %s\n' "${HOME}/.local/share/applications/files.desktop" \
    "$(readlink -f "${HOME}/.local/share/applications/files.desktop")"
chmod 755 "${HOME}/.local/share/files/scripts" 2>/dev/null || true
echo "  custom actions folder: ${HOME}/.local/share/files/scripts"
echo

# Ensure the deployed greeter's shared copy is not stale when shared/ changed
# (tokens/widgets are copied by greeter.sh — needs sudo; warn only).
echo "Note: if common/config/quickshell/.../shell/shared changed, re-run"
echo "      bash common/scripts/greeter.sh so the deployed greeter copy matches."
echo

# --- Files settings + runtime state (D-283) --------------------------------

echo "Settings:"
mkdir -p "${STATE_DIR}"
if [[ ! -f "${STATE_DIR}/settings.json" ]]; then
    jq -n --argjson pins '["foot","google-chrome","files"]' '{
        pinnedApps: $pins,
        filesDefaultView: "grid",
        filesSingleClickOpen: false,
        filesSortKey: "name",
        filesSortReverse: false,
        filesFoldersFirst: true,
        filesShowHidden: false,
        filesDateFormat: "iso",
        filesWindowMode: "floating",
        filesSidebarHome: true,
        filesSidebarXdg: true,
        filesSidebarBookmarks: true,
        filesSidebarTrash: true,
        filesSidebarDevices: true,
        filesSidebarRecent: true,
        filesSidebarStarred: true,
        filesThumbnails: true,
        filesPreviewPane: true,
        filesConfirmTrash: false,
        filesConfirmDelete: true,
        filesConfirmEmptyTrash: true,
        filesTerminalCommand: "foot -d",
        filesListColumns: ["name", "size", "modified"],
        filesGridCaptions: ["name"]
    }' >"${STATE_DIR}/settings.json"
    echo "  settings.json created with the Files defaults"
else
    updated="$(jq '
        .pinnedApps = ((.pinnedApps // ["foot", "google-chrome", "files"])
            | map(if . == "org.kde.dolphin" then "files" else . end)
            | unique)
        | .filesDefaultView = (.filesDefaultView // "grid")
        | .filesSingleClickOpen = (.filesSingleClickOpen // false)
        | .filesSortKey = (.filesSortKey // "name")
        | .filesSortReverse = (.filesSortReverse // false)
        | .filesFoldersFirst = (.filesFoldersFirst // true)
        | .filesShowHidden = (.filesShowHidden // false)
        | .filesDateFormat = (.filesDateFormat // "iso")
        | .filesWindowMode = (.filesWindowMode // "floating")
        | .filesSidebarHome = (.filesSidebarHome // true)
        | .filesSidebarXdg = (.filesSidebarXdg // true)
        | .filesSidebarBookmarks = (.filesSidebarBookmarks // true)
        | .filesSidebarTrash = (.filesSidebarTrash // true)
        | .filesSidebarDevices = (.filesSidebarDevices // true)
        | .filesSidebarRecent = (.filesSidebarRecent // true)
        | .filesSidebarStarred = (.filesSidebarStarred // true)
        | .filesThumbnails = (.filesThumbnails // true)
        | .filesPreviewPane = (.filesPreviewPane // true)
        | .filesConfirmTrash = (.filesConfirmTrash // false)
        | .filesConfirmDelete = (.filesConfirmDelete // true)
        | .filesConfirmEmptyTrash = (.filesConfirmEmptyTrash // true)
        | .filesTerminalCommand = (.filesTerminalCommand // "foot -d")
        | .filesListColumns = (.filesListColumns // ["name", "size", "modified"])
        | .filesGridCaptions = (.filesGridCaptions // ["name"])
    ' "${STATE_DIR}/settings.json")"
    printf '%s\n' "${updated}" >"${STATE_DIR}/settings.json"
    echo "  settings.json updated (files* keys + pinnedApps: $(jq -c '.pinnedApps' "${STATE_DIR}/settings.json"))"
fi

if [[ ! -f "${STATE_DIR}/files-state.json" ]]; then
    jq -n '{
        bookmarks: [], starred: [], lastView: "", gridZoom: 1, listZoom: 1,
        sortKey: "", sortReverse: false, foldersFirst: true, recentRemoved: []
    }' >"${STATE_DIR}/files-state.json"
    echo "  files-state.json created"
else
    echo "  files-state.json already present"
fi
echo

# --- Default directory handler (FILES-58, D-252, supersedes D-76 dir row) ---

echo "Desktop entry and MIME association:"
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "${HOME}/.local/share/applications" >/dev/null 2>&1 || true
fi
xdg-mime default files.desktop inode/directory
xdg-mime default files.desktop inode/mount-point
echo "  inode/directory  -> $(xdg-mime query default inode/directory 2>/dev/null || echo '?')"
echo "  inode/mount-point -> $(xdg-mime query default inode/mount-point 2>/dev/null || echo '?')"
echo

# --- FileManager1 DBus user unit (FILES-62, D-284) --------------------------

echo "org.freedesktop.FileManager1 user unit:"
if command -v systemctl >/dev/null 2>&1 && systemctl --user show-environment >/dev/null 2>&1; then
    systemctl --user daemon-reload
    systemctl --user enable --now files-dbus.service
    echo "  files-dbus.service: $(systemctl --user is-active files-dbus.service 2>/dev/null || echo unknown)"
else
    echo "  no user session bus — enable later with: systemctl --user enable --now files-dbus.service"
fi
echo

# --- Slice 12g: remove Dolphin/Konsole and the KDE/Qt theming stack (D-248) -

echo "KDE/Qt theming stack removal (D-248, FILES-64):"
present=()
for pkg in "${REMOVED_PACKAGES[@]}"; do
    if pacman -Q "${pkg}" >/dev/null 2>&1; then
        present+=("${pkg}")
    fi
done
if (( ${#present[@]} > 0 )); then
    echo "  removing: ${present[*]}"
    sudo pacman -Rns --noconfirm "${present[@]}" || \
        echo "  note: some packages could not be removed automatically — run pacman -Rns manually"
else
    echo "  none of the Dolphin/KDE stack packages are installed"
fi

# D-292 (FILES-64 run): pacman -Rns cascades to reverse dependencies that
# other phases need — the 2027-01-01 Dell run also removed `qt6-5compat`
# (shell Ripple/IconToolbarButton → Files window failed to load), `ripgrep`
# and `poppler` (Files search/thumbnails), via KDE packages depending on them.
# Re-check every dependency list and reinstall whatever the removal took out.
echo "  re-checking every dependency list after the removal:"
restore=()
while IFS= read -r depfile; do
    while IFS= read -r line; do
        line="${line%%#*}"
        line="$(printf '%s' "${line}" | xargs)"
        [[ -n "${line}" ]] || continue
        pkg="${line%% *}"
        if ! pacman -T "${pkg}" >/dev/null 2>&1; then
            restore+=("${pkg}")
        fi
    done <"${depfile}"
done < <(find "${COMMON_DIR}/dependencies" -name '*.txt' -type f | sort)
if (( ${#restore[@]} > 0 )); then
    mapfile -t restore < <(printf '%s\n' "${restore[@]}" | sort -u)
    echo "  re-installing packages removed by the dependency cascade: ${restore[*]}"
    sudo pacman -S --needed --noconfirm "${restore[@]}"
else
    echo "  every dependency list is still satisfied"
fi

# Remove generated KDE/Konsole/qt*ct outputs that theme-apply.sh used to write.
for stale in \
    "${HOME}/.config/kdeglobals" \
    "${HOME}/.config/qt6ct/qt6ct.conf" \
    "${HOME}/.config/qt5ct/qt5ct.conf" \
    "${HOME}/.local/share/konsole/MaterialYou.colorscheme" \
    "${HOME}/.local/share/color-schemes/MaterialYou.colors" \
    "${STATE_DIR}/MaterialYou.colorscheme" \
    "${STATE_DIR}/MaterialYou.colors" \
    "${STATE_DIR}/kdeglobals"; do
    if [[ -f "${stale}" && ! -L "${stale}" ]]; then
        rm -f "${stale}"
        echo "  removed generated file: ${stale}"
    fi
done
echo

echo "Verification:"
echo "  bash common/scripts/verify-files.sh"
echo "  bash common/scripts/files-checks.sh (inside the Hyprland session)"
echo
echo "Done."
