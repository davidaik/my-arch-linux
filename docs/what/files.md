# Files — Quickshell-native file manager (plan + feature Q&A)

**Status:** implemented (slices 12a–12g, 2027-01-01, D-287…D-291) — direction
decided (D-247): Dolphin is replaced by a file manager built inside the
Quickshell shell; all Q&A rounds answered (Q-01…Q-40 → D-248…D-286); HOW and
validation in [../how/12-files.md](../how/12-files.md); hardware acceptance
checks in `files-checks.sh` pending the Dell run
**Applies to:** common core

## Purpose

A file manager that looks and moves like the rest of the shell: Material 3
Expressive surfaces built from the shell's own `Tokens.js` (colour roles, shapes,
motion curves, ripples, elevation) and the live wallpaper palette — something
neither Dolphin nor Nautilus can be, because they are Qt/GTK applications with
their own toolkits. It replaces Dolphin (D-49) and is lazy-loaded from the shell
so it costs nothing while closed.

## Does the switch reach the repo?

- A file manager written in the shell's QML shares the shell's palette, tokens
  and widgets — it follows the dark/light toggle and wallpaper change live, like
  the launcher, control centre and wallpaper selector do.
- It is the only path to **Material 3 Expressive** file browsing (ripples, state
  layers, shapes, spatial motion).
- The KDE/Qt theming stack exists **only** for Dolphin and Konsole:
  `dolphin`, `konsole`, `plasma-integration` (→ `plasma-workspace`, `kwin`, …),
  `breeze`, `breeze-icons`, AUR `breeze-plus`, `darkly-bin`, `kvantum`,
  `kvantum-qt5` — a measured `pacman -Rns` closure of 159 packages / ~760 MiB
  installed, plus the `dolphinrc` / `konsolerc` / `kdeglobals` / Konsole-profile
  configs and the generated KDE/Konsole/qt6ct schemes. The Files surface needs
  none of it.
- The shell's `LazyLoader` keeps the closed cost at ~0 RAM and no processes
  (measured plan; contrast with a GTK/Qt app or a background indexer).

## Decided so far

| Date | Decision | Effect |
| --- | --- | --- |
| 2027-01-01 | **D-247** — direction: replace Dolphin with a Quickshell-native **Files** surface; **no network/remote locations** (FTP, SFTP, SMB, NFS, WebDAV, connect-to-server). Dolphin stays installed until the Files surface reaches acceptance. | This document is the WHAT plan; answers to Q-01…Q-40 become D-entries |
| 2027-01-01 | **D-248** (Q-01) — replace Dolphin completely; once Files reaches acceptance, remove Dolphin, Konsole and the whole KDE/Qt theming stack | FILES-64 |
| 2027-01-01 | **D-249** (Q-02 D) — real Hyprland floating window: standalone `qs -p ~/.config/quickshell/shell/files.qml` `ApplicationWindow` floated by a window rule (the `settings.qml` model, D-202) — nothing runs while closed | FILES-1, FILES-61, architecture |
| 2027-01-01 | **D-250** (Q-03) — no tabs: one view per window in v1 | FILES-6 |
| 2027-01-01 | **D-251** (Q-04) — `Super+E` toggles Files | FILES-60 |
| 2027-01-01 | **D-252** (Q-05) — `files.desktop` becomes the default `inode/directory` handler (amends D-76) and the dock pin replaces `org.kde.dolphin` with `files` (amends D-146) | FILES-58, FILES-59 |
| 2027-01-01 | **D-253** (Q-06, Q-07) — start at Home; sidebar defaults on: Home, XDG dirs, Bookmarks, Trash, Devices, Recent, Starred (all hideable) | FILES-7, FILES-10 |
| 2027-01-01 | **D-254** (Q-38) — MTP (phones over USB) is **included**, unlike network locations: `gvfs` + `gvfs-mtp` backends, an MTP device appears in Devices | FILES-70, dependencies |
| 2027-01-01 | **D-255** (Q-08) — Devices section: list volumes, Mount / Unmount / Eject via `udisksctl` | FILES-12 |
| 2027-01-01 | **D-256** (Q-09) — full Trash view (list, restore, delete permanently, empty trash) on the `gio trash` backend | FILES-13 |
| 2027-01-01 | **D-257** (Q-10) — Recent section reading `~/.local/share/recently-used.xbel` | FILES-14 |
| 2027-01-01 | **D-258** (Q-11) — Starred: star/unstar, stored in `files-state.json` keyed by path, Starred section | FILES-15 |
| 2027-01-01 | **D-259** (Q-12) — default view is **grid (icons)**; list via `Ctrl+1` and the toolbar | FILES-18 |
| 2027-01-01 | **D-260** (Q-13) — double-click opens / single-click selects, with a setting to switch | FILES-56 |
| 2027-01-01 | **D-261** (Q-39) — single pane (no split view) | FILES-2 |
| 2027-01-01 | **D-262** (Q-14) — default sort: folders first, name A→Z | FILES-19 |
| 2027-01-01 | **D-263** (Q-15) — default list columns: Name, Size, Modified (Type and others selectable in the chooser) | FILES-20 |
| 2027-01-01 | **D-264** (Q-16) — grid captions: name only by default (size/date selectable) | FILES-21 |
| 2027-01-01 | **D-265** (Q-17) — zoom: 4 discrete steps per view (`Ctrl+=`/`Ctrl+-`/`Ctrl+0`) | FILES-22 |
| 2027-01-01 | **D-266** (Q-18) — type-ahead selection + live name filter | FILES-23 |
| 2027-01-01 | **D-267** (Q-19) — context-menu action set: the full list in this document minus email/send-to and duplicate | FILES-27, FILES-28 |
| 2027-01-01 | **D-268** (Q-20) — Open With… app chooser, remember per MIME (writes `mimeapps.list`) | FILES-29 |
| 2027-01-01 | **D-269** (Q-21) — inline rename in v1; batch-rename dialog deferred | FILES-34 |
| 2027-01-01 | **D-270** (Q-22) — clipboard interop: internal + `x-special/gnome-copied-files` / `text/uri-list` via `wl-copy`/`wl-paste` | FILES-35 |
| 2027-01-01 | **D-271** (Q-23) — compress/extract via `bsdtar` (libarchive) + `zip`/`unzip`/`7zip` | FILES-39 |
| 2027-01-01 | **D-272** (Q-24) — full Properties dialog incl. recursive size and permissions (chmod) | FILES-40 |
| 2027-01-01 | **D-273** (Q-25) — Scripts submenu from `~/.local/share/files/scripts/` | FILES-42 |
| 2027-01-01 | **D-274** (Q-26) — drag & drop inside the view (move/copy); cross-app drag-out out of scope | FILES-43 |
| 2027-01-01 | **D-275** (Q-27) — progress card with Stop + conflict dialog (replace/skip/rename/apply all) | FILES-44, FILES-45 |
| 2027-01-01 | **D-276** (Q-28) — trash restore covers deletes; no undo for copy/move/rename in v1 | FILES-48 |
| 2027-01-01 | **D-277** (Q-29) — auto-refresh: poll every 2 s while open + `F5` (no inotify dependency) | FILES-47 |
| 2027-01-01 | **D-278** (Q-30) — search: live name filter + deep search (`rg`/`fd`) + filter chips | FILES-49, FILES-50, FILES-51 |
| 2027-01-01 | **D-279** (Q-31) — thumbnails: images + video (`ffmpegthumbnailer`) + PDF (`pdftoppm`) + audio cover | FILES-52 |
| 2027-01-01 | **D-280** (Q-32) — right-side preview pane: image preview, text/code preview (capped), metadata | FILES-53 |
| 2027-01-01 | **D-281** (Q-33) — icons: icon-theme lookup (system theme) + bundled fallback | FILES-54 |
| 2027-01-01 | **D-282** (Q-34) — Files settings live **inside the Files window** (menu / settings dialog), not a `settings.qml` page | FILES-56 |
| 2027-01-01 | **D-283** (Q-35) — settings in `settings.json` (`ShellSettings`), runtime state in `files-state.json` | FILES-57 |
| 2027-01-01 | **D-284** (Q-36) — implement `org.freedesktop.FileManager1` (helper DBus service, `python-gobject` Gio) | FILES-62 |
| 2027-01-01 | **D-285** (Q-37) — no folder/file results in the app launcher | FILES-63 |
| 2027-01-01 | **D-286** (Q-40) — build the full feature set (12a–12f) before removing Dolphin; 12g does the switch and the KDE-stack removal | Phase 12, FILES-64 |

## Scope

### In scope (proposed — confirmed by the Q&A answers)

- Local files and folders, XDG user directories, removable volumes (udisks),
  MTP devices over USB (Q-38/D-254), Trash, bookmarks, Starred, Recent.
- Grid and list views, sorting, columns, zoom, selection, keyboard navigation.
- Context menus, file operations (copy/cut/paste, rename, new folder, trash,
  delete, symlink, compress/extract, properties), conflict handling, progress.
- On-demand search (quick filter + deep search via `rg`/`fd`).
- Thumbnails, preview pane, properties dialog.
- A Files settings dialog inside the Files window (D-282), persistence in
  `~/.config/quickshell-state/` (`settings.json` + `files-state.json`), default
  folder handler (`files.desktop`), entry point `files-open.sh` (`Super+E`,
  `xdg-open`, dock pin), `org.freedesktop.FileManager1` (D-284).

### Out of scope

| Feature | Status | Note |
| --- | --- | --- |
| Network / remote locations: FTP, SFTP, SMB, NFS, WebDAV, "Connect to Server" | **decided — excluded (D-247)** | no `gvfs`/`kio` network backend, no address bar for URLs |
| MTP / phones over USB | **decided in — D-254 (Q-38)** | via `gvfs` + `gvfs-mtp` (pulls `libcdio`, `libcdio-paranoia`); the device appears in the Devices section |
| Nautilus C extension ABI (`libnautilus-extension`) | out | replaced by the "Scripts" folder custom actions (Q-25) |
| GNOME Shell search provider DBus | out | the shell's own launcher can add a folder result type instead (Q-37) |
| `localsearch` full-text index daemon | out | replaced by on-demand `rg` search (Q-30); no background indexer |
| Desktop icons, autorun-software on media insert | out | udiskie already mounts and notifies |
| Cross-app drag & drop (drag a file out of the Files window into another app) | out (proposed, Q-26) | Quickshell layer-shell surfaces do not implement Wayland DnD; workaround: "Copy path" + paste, or open-with |
| Media playback inside the previewer | out (proposed, Q-32) | opens in the external player (`xdg-open`) |

## Architecture (proposed — recorded in `docs/how/12-files.md` when the phase starts)

| Piece | Where | Role |
| --- | --- | --- |
| `files.qml` (+ `Files*` components) | `common/config/quickshell/.config/quickshell/shell/` | the standalone window (D-249, `settings.qml` model D-202): `//@ pragma UseQApplication` + `ApplicationWindow`, launched with `qs -p …/files.qml`, floated by a Hyprland window rule (`rules.lua`, title `Files`); closing quits the process, so nothing runs while closed |<br>`files-open.sh` (+ `files.desktop`, stow package `files`) | `common/config/files/` | the single entry point: if a Hyprland client titled `Files` exists, focus it; otherwise `qs -p ~/.config/quickshell/shell/files.qml` (optional path argument opens that folder). Used by the `Super+E` keybind and the desktop entry `Exec` |
| `Scripts/FilesModel` helpers (`scripts/files-list.py`, `files-ops.py`, `files-search.py`, `files-props.py`, `files-trash.py`, `files-thumb.sh`) | `shell/scripts/` | one-shot Python/shell helpers run through `Process` — listing (stat/mime JSON per directory), operations with progress NDJSON, search, properties, trash, thumbnails. Run only while the overlay is open |
| `files-dbus.py` + `files-dbus.service` | stow package `files` (`~/.local/share/files/` + systemd user unit) | `org.freedesktop.FileManager1` (`ShowItems`/`Open`) helper — `python-gobject` Gio; forwards to `files-open.sh <path>` (D-284) |
| Shared widgets | `shell/shared/` | `StyledText`, `RippleButton`, `Ripple`, `Card`, `ListRow`, `NavigationRail`, `AddressBreadcrumb`, `Toolbar`, `ToolbarTextField`, `IconToolbarButton`, `MenuRow`, `MenuButton`, `StyledListItem`-style rows, `StyledImage`/`ThumbnailImage`, `NoticeBox`, `WindowDialog`, `ConfigRow`… (already ported in D-219) |
| State | `~/.config/quickshell-state/` | `files-state.json` (bookmarks, starred, last directory, per-view zoom) — settings in `ShellSettings`/`settings.json` (Q-34/Q-35) |
| `files.desktop` | stow package `files` (new) | `Exec=files-open.sh %U`; `MimeType=inode/directory;inode/mount-point;` registered as the default for `inode/directory` (D-252, supersedes the directory row of D-76) |
| Dependencies | `common/dependencies/files.txt` | Q dependencies only: `udisks2`/`udiskie` (present), `ripgrep` (present in shell.txt), `libarchive` (bsdtar, present), `ffmpegthumbnailer`/`poppler` for thumbnails (Q-31), `zip`/`unzip`/`7zip` for archives (Q-23) |

Toolchain rules it must keep: **tokens only** — no literal colours in QML
(DESIGN-2, `verify-shell.sh` enforces it); QML imports stay inside the config
root (D-121); scripts are mode 644 run with `bash`/`python3`; every surface is
keyboard reachable and touch-sized (DESIGN-15/17).

## Requirements (`FILES-…`)

Status: **Decided** (recorded), **Proposed** (default in the Q&A, confirm or
amend), **Open** (Q pending).

### Window and navigation

| ID | Requirement | Status |
| --- | --- | --- |
| FILES-1 | **Files** is a real Hyprland window, floating by default or tiled (Files settings → Window mode, `filesWindowMode`, D-303): a standalone `qs -p ~/.config/quickshell/shell/files.qml` `ApplicationWindow` floated or tiled by a window rule (the `settings.qml` model, D-202). It opens from `Super+E`, the desktop entry and the dock/launcher; Esc or its close button closes the window and quits the process. **Nothing runs while closed.** | **Decided (D-249, D-303, D-251)** |
| FILES-2 | Window content (D-300), the settings-window anatomy: a header (New button, back/forward/up group, breadcrumb title, search pill, close) that drags the window, navigation directly on the window background, one borderless content card with a view bar (item count, sort, grid/list, details toggle, view options) above the main view, and a floating toolbar for the selection or clipboard. Narrow windows (< 900 px) collapse the navigation to an icon rail. Single pane — no split view. | **Decided (D-261)**; layout D-300 |
| FILES-3 | Breadcrumb path bar (each segment clickable) and an editable location bar: `Ctrl+L` (or `/`) opens it with the path selected; `~` and env expansion; Enter navigates; Esc returns to the breadcrumb (DOT: `AddressBreadcrumb` + `ToolbarTextField`). | Proposed |
| FILES-4 | History: back/forward (`Alt+Left`/`Alt+Right`, mouse side buttons), go up (`Alt+Up`/`Backspace`), go home (`Alt+Home`). | Proposed |
| FILES-5 | Refresh (`F5`/`Ctrl+R`), toggle hidden files (`Ctrl+H`, persisted), toggle sidebar (Q-07). | Proposed |
| FILES-6 | Tabs: none — a single view per window in v1. | **Decided (D-250)** |
| FILES-7 | On open, start at Home (`$HOME`); a path argument (`files.desktop %U`, `files-open.sh <path>`) opens that folder instead. | **Decided (D-253)** |
| FILES-8 | Empty folder, loading and permission-denied states are explicit (`NoticeBox`, skeleton rows, retry); a failed listing never leaves a blank surface. | Proposed |
| FILES-9 | The view bar shows the entry count ("4 folders, 1 file"; "2 matches" while filtering). With a selection a floating toolbar shows "3 selected · 1.2 MiB" and the actions copy, cut, rename, star, trash (restore / delete permanently in Trash) and more; with files on the clipboard and nothing selected it offers Paste here / Move here. | Implemented (D-300) |

### Places and sidebar

| ID | Requirement | Status |
| --- | --- | --- |
| FILES-10 | Sidebar places on by default: Home, the configured XDG user directories (Pictures, Videos, Documents, Downloads, Music — read from `user-dirs.dirs`), **Bookmarks**, Trash, Devices, Recent and Starred — all hideable. Selection follows the current folder. | **Decided (D-253)** |
| FILES-11 | Bookmarks: `Ctrl+D` bookmarks the current folder; right-click a bookmark or sidebar row to rename/remove; drag a folder onto the sidebar to bookmark it; order persisted in `files-state.json`. | Proposed |
| FILES-12 | Devices and removable volumes: list from `lsblk --json` / `udisksctl status`, show mount state; **Mount**, **Unmount**, **Eject** through `udisksctl` (`udisks2` + `udiskie` already in the session, D-86); opening an unmounted volume mounts it first; errors surface as a notice. | **Decided (D-255)** |
| FILES-13 | Trash view: list `~/.local/share/Trash` (via `gio list trash://`, falling back to reading `files/*.trashinfo`), with original location; **Restore**, **Delete Permanently**, **Empty Trash** (confirmation) via `gio trash --restore` / `--empty`. | **Decided (D-256)** |
| FILES-14 | Recent view: parse `~/.local/share/recently-used.xbel` (most recent first, missing files greyed); per-item **Remove from Recent**. | **Decided (D-257)** |
| FILES-15 | Starred: star/unstar an item; stored in `files-state.json` keyed by path; the Starred section lists it. | **Decided (D-258)** |
| FILES-16 | Sidebar context menu: Open, Open in Terminal, Mount/Unmount/Eject, Remove bookmark, Empty Trash (on Trash), Hide section. | Proposed |
| FILES-17 | **No** network or remote locations (D-247): no FTP/SFTP/SMB/NFS/WebDAV/Connect to Server UI and no URL entry in the location bar. | **Decided (D-247)** |
| FILES-70 | MTP devices (phones over USB): enumerated via `gvfs-mtp` (`gio list mtp://…`, `gio mount`), browsed and copied like local items; the phone appears under Devices while connected. Requires `gvfs` + `gvfs-mtp`. | **Decided (D-254)** |

### Views, sorting, columns

| ID | Requirement | Status |
| --- | --- | --- |
| FILES-18 | Grid (icon) view and List (details) view, switched with `Ctrl+1` (list) / `Ctrl+2` (grid) and in the toolbar; **grid is the default view**; the last used view is restored. | **Decided (D-259)** |
| FILES-19 | Sorting: criteria name A→Z / Z→A, last/first modified, size (largest/smallest), type; **default: folders first, name A→Z**; folders-first toggle; persisted; list view also sorts by clicking a column header. | **Decided (D-262)** |
| FILES-20 | List columns: default **Name, Size, Modified**; a column chooser (dialog or settings) adds Type, Owner, Group, Permissions, MIME type, Location, Accessed, Created; widths persisted. | **Decided (D-263)** |
| FILES-21 | Grid captions: default **name only**; the caption chooser can add size and date modified. | **Decided (D-264)** |
| FILES-22 | Zoom: `Ctrl+=`, `Ctrl+-`, `Ctrl+0` cycle 4 icon sizes (grid) / row heights (list), per view, persisted. | **Decided (D-265)** |
| FILES-23 | Type-ahead: typing a letter selects the first matching item and opens a name-filter field; Esc clears it. | **Decided (D-266)** |
| FILES-24 | Selection model: click selects; `Ctrl+click` toggles; `Shift+click` range; rubber-band drag on empty background; `Ctrl+A` all; `Ctrl+Shift+I` invert; `Ctrl+S` select-by-glob dialog; `Ctrl+Space` toggles the focused item; clicking empty space clears. | Proposed |
| FILES-25 | Keyboard navigation: arrows, Home/End, PageUp/PageDown, Enter opens, Backspace up, `F2` rename, `Del` trash, `Shift+Del` delete permanently, `F5` refresh, `Ctrl+H` hidden, `Ctrl+L` location, `Ctrl+F` search, `Shift+F10` context menu, `Ctrl+C/X/V` copy/cut/paste. | Proposed |
| FILES-26 | Large folders stay responsive: `ListView`/`GridView` delegate virtualisation, listings computed asynchronously in the helper (never on the UI thread), thumbnails requested only for visible cells; target 10 000 entries in a folder without freezing. | Proposed |

### Context menus and actions

| ID | Requirement | Status |
| --- | --- | --- |
| FILES-27 | Background right-click menu: New Folder…, New Document (submenu from `~/Templates`), Paste, Paste as Link, Select All, Open in Terminal, Properties. | **Decided (D-267)** |
| FILES-28 | Item right-click menu: Open, Open With…, Open in Terminal, Open Item Location, Copy Path, Copy, Cut, Paste Into Folder, Copy To…, Move To…, Rename…, Create Link, Compress…, Extract Here, Extract To…, Set as Wallpaper (images), Star/Unstar, Move to Trash, Delete Permanently, Restore from Trash, Remove from Recent, Properties, Scripts (submenu). Email/send-to and duplicate are **not** in the menu. Items hide when not applicable. | **Decided (D-267)** |
| FILES-29 | Open With…: chooser listing applications from `DesktopEntries` (Quickshell singleton) able to open the item's MIME type; the chosen app can be remembered (writes the `mimeapps.list` association). | **Decided (D-268)** |
| FILES-30 | Open in Terminal runs `foot -d <directory>` (the repo's terminal, D-11) at the folder (or the selected folder). | Proposed |
| FILES-31 | Copy Path / Copy Location puts the path(s) on the Wayland clipboard (`wl-copy`). | Proposed |
| FILES-32 | New Folder: inline name field in the view with validation (empty, separators, existing name), Enter creates, Esc cancels; `Ctrl+Shift+N`. | Proposed |
| FILES-33 | New Document: submenu of `~/Templates` entries, copied into the current folder; the folder is created if missing. | Proposed |
| FILES-34 | Rename (`F2`): inline edit with the name pre-selected and extension-aware selection; validation and conflict handling. Batch-rename dialog (find/replace, numbering, date) deferred to later. | **Decided (D-269)** |
| FILES-35 | Copy / Cut / Paste: internal clipboard plus `x-special/gnome-copied-files` and `text/uri-list` on the Wayland clipboard via `wl-copy`/`wl-paste`, so copy/paste interops with other file managers/terminals; icons dim for cut items; Paste Into Folder / Paste as Link. | **Decided (D-270)** |
| FILES-36 | Copy To… / Move To…: folder-picker dialog (a small file tree) then the operation. | Proposed |
| FILES-37 | Trash / Delete / Restore: `Del` → `gio trash`; `Shift+Del` → permanent delete behind a confirmation dialog; in Trash, Restore and Delete Permanently; Empty Trash (confirmation, shows count). | Proposed |
| FILES-38 | Create Link (`Ctrl+Shift+M`): symlink in the current folder named "Link to <name>", conflict checked; Paste as Link from the clipboard path. | Proposed |
| FILES-39 | Compress… / Extract Here / Extract To…: zip, tar (gz/xz/zst), 7z through `bsdtar` (package `libarchive`, already present), `zip`/`unzip`/`7zip`; progress through the operations queue. | **Decided (D-271)** |
| FILES-40 | Properties dialog: name, path, type, size (recursive, computed asynchronously), dates (modified/accessed/created), owner, group, permissions with a change-permissions control (`chmod`), file count for folders; multi-selection shows totals. | **Decided (D-272)** |
| FILES-41 | Set as Wallpaper on an image calls the existing `theme-apply.sh <file>` (THEME-1/2) through the shell IPC / `execDetached`. | Proposed |
| FILES-42 | Scripts folder: `~/.local/share/files/scripts/` executables appear in the "Scripts" submenu with the selected paths as arguments. | **Decided (D-273)** |
| FILES-43 | Drag & drop within the view: dragging an item onto a folder moves or copies (Ctrl copies); external drag-out is out of scope. | **Decided (D-274)** |

### File operations engine

| ID | Requirement | Status |
| --- | --- | --- |
| FILES-44 | Operations run through one helper (`files-ops.py`) that streams progress (current name, items done/total, bytes) and takes a cancel signal; the UI shows an inline progress card with a Stop button; the UI never blocks. | **Decided (D-275)** |
| FILES-45 | Conflict dialog: when a target exists — Replace, Skip, Rename, Cancel, "apply to all" checkbox; symlink targets never followed. | **Decided (D-275)** |
| FILES-46 | Errors are explicit: permission denied, file disappeared, partial failure — a `NoticeBox` lists what failed and what succeeded; no silent data loss. | Proposed |
| FILES-47 | Auto-refresh: the open folder re-lists after operations and **polls every 2 s while open** (plus `F5`), so external changes appear without manual refresh; no inotify dependency. | **Decided (D-277)** |
| FILES-48 | Undo/redo: trash restore covers deletes; no undo for copy/move/rename in v1 (an operation log is optional later). | **Decided (D-276)** |

### Search

| ID | Requirement | Status |
| --- | --- | --- |
| FILES-49 | Quick filter (`Ctrl+F`): live filter of the current folder's listed entries by name (instant, no helper process), clearable with Esc. | **Decided (D-278)** |
| FILES-50 | Deep search (`Ctrl+Shift+F`): recursive search of the current folder (or Home/all local) via `rg --files`/`fd`, streamed and cancellable; results grouped by folder; opening a result navigates to its folder. | **Decided (D-278)** |
| FILES-51 | Search filter chips: files/folders only, type group, "this folder" vs "everywhere". | **Decided (D-278)** |

### Thumbnails and previews

| ID | Requirement | Status |
| --- | --- | --- |
| FILES-52 | Thumbnails: images (PNG/JPEG/WebP/SVG/GIF via Qt image loading and `Image`), video first frame (`ffmpegthumbnailer`), PDF first page (`pdftoppm`, `poppler` already present), audio cover art; cached in `~/.cache/files/thumbnails/` keyed by path + mtime + size, generated asynchronously with a placeholder, failures cached negatively. | **Decided (D-279)** |
| FILES-53 | Preview pane: right-side pane with image preview + dimensions, text/code preview for small text files (size cap, monospace, first N KiB), and metadata; media opens externally. With nothing selected it describes the current folder, so the pane never appears or disappears on a click (D-300). | **Decided (D-280)** |
| FILES-54 | File and folder icons come in two styles, chosen in the Files settings (`filesIconStyle`). **Default**: art drawn from palette roles — two-tone folders with an emblem on the XDG folders and a Material shape per file type (D-300), the shapes as shared SVG bitmaps (D-304). **System icons**: the desktop icon theme (GTK `icon-theme`, passed to Quickshell by `files-open.sh`); a name the theme lacks falls back to a generic one, then to the drawn art. Thumbnails show in both styles. | **Decided (D-281, D-300, D-301, D-304)** |
| FILES-55 | Open / default application: double-click or Enter opens a folder (navigate) or file (`xdg-open`, honouring our `mimeapps.list` — Chrome for web formats, D-76). | Proposed |

### Settings, persistence, integration

| ID | Requirement | Status |
| --- | --- | --- |
| FILES-56 | Settings are edited **inside the Files window** — a settings dialog / menu opened from the toolbar menu (no `settings.qml` page): window mode (Tiling / Floating, D-303), default view, zoom, click policy (D-260), sort + folders-first, show hidden, date format, sidebar sections visibility, icon style (Default / System icons, D-301), thumbnails on/off, preview pane on/off, confirmations (trash / delete permanently / empty trash), terminal command. | **Decided (D-282, D-303)** |
| FILES-57 | Persistence: user settings in `ShellSettings`/`settings.json` (new `files*` keys), runtime state (bookmarks, starred, per-view zoom, sort overrides) in `~/.config/quickshell-state/files-state.json`; written atomically (`FileView`). | **Decided (D-283)** |
| FILES-58 | Default folder handler: stow package `files` with `files-open.sh` and `files.desktop` (`MimeType=inode/directory`), registered as the default for `inode/directory` (supersedes the directory row of D-76); `xdg-open ~` opens Files. | **Decided (D-252)** |
| FILES-59 | Dock pin: replace `org.kde.dolphin` with the Files entry in the default pins (`foot`, `google-chrome`, `files`) — D-146 amended. | **Decided (D-252)** |
| FILES-60 | Keybind: `Super+E` opens/focuses Files (`keybinds.md` + `keybinds.lua`), plus a cheatsheet row. | **Decided (D-251)** |
| FILES-61 | Entry points: `Super+E`, `files.desktop`, the dock/launcher entry → `files-open.sh`, which focuses the open Files window or launches `qs -p …/files.qml` (with an optional path). Files is not a shell layer overlay — no `ShellState.overlay` state (D-249). | **Decided (D-249, D-251, D-252)** |
| FILES-62 | `org.freedesktop.FileManager1` DBus (`ShowItems`/`Open` used by browsers' "Show in folder"): implemented by a small helper service (`files-dbus.py`, `python-gobject` Gio) that calls `files-open.sh <path>` — a systemd user unit shipped in the `files` stow package, started with the session (or DBus-activated). | **Decided (D-284)** |
| FILES-63 | The app launcher does **not** return folders/files as result types (apps/clipboard/etc. stay as they are). | **Decided (D-285)** |
| FILES-64 | Removal after the switch: `hyprland.txt` drops `dolphin`, `konsole`, `plasma-integration`, `breeze`, `breeze-icons`, `kvantum`, `kvantum-qt5`; `hyprland-aur.txt` drops `darkly-bin`, `breeze-plus`; the `theme` package drops `dolphinrc`, `konsolerc`, the Konsole profile; `theme-apply.sh` drops the KDE/Konsole/qt6ct generation (or keeps only what other Qt apps need — none in the default set); `pacman -Rns` on the Dell removes the 159-package KDE closure. | **Decided (D-248)** |
| FILES-65 | Scripts and checks: `common/dependencies/files.txt`, `common/scripts/files.sh` (stows the `files` package, registers the desktop entry/MIME, restows `quickshell`, checks `python3`/helpers), `verify-files.sh`, `files-checks.sh` (guided), wired into `install.sh` and `verify.sh`; `verify-shell.sh` covers `Files.qml` tokens/imports; reports in `docs/reports/`. | **Implemented (D-287…D-291)** |

### Performance and accessibility

| ID | Requirement | Status |
| --- | --- | --- |
| FILES-66 | Closed-cost budget: no Files process, helper, inotify watch or timer exists while the window is closed (0 RSS contribution); while open, memory is the single `qs -p` process — measured in the 12a prototype. | Proposed |
| FILES-67 | No background daemon: no indexer, no watcher, no file-service process while Files is closed; `udisks2`/`udiskie` are the existing session services (D-86). | Proposed |
| FILES-68 | Accessibility (DESIGN-15, DESIGN-17): every action is reachable by keyboard, a visible focus ring, touch targets ≥ 44 px, `fontScale` text scaling, high-contrast palette, no hover-only actions. | Proposed |
| FILES-69 | Design-system conformance (DESIGN-2, D-121): tokens only (no literal colours/radii), QML imports inside the shell config root, M3 Expressive motion curves (`Tokens.js`), ripple/state layers on all interactive rows; `qml-lint.sh` and `verify-shell.sh` pass. | Proposed |

## Feature Q&A

Each question closes one feature decision. **Answer** is filled in as the
decision is made; the answer becomes a `D-<n>` entry in
[decisions.md](decisions.md). Where a recommendation is given, it is what the
`Proposed` requirements above assume.

### Round 1 — product shape

| Q | Decision question | Options | Proposed | Answer |
| --- | --- | --- | --- | --- |
| Q-01 | Replace Dolphin completely and remove the KDE/Qt stack? (FILES-64) | A replace + remove stack · B replace, keep Dolphin installed as fallback · C keep Dolphin default, Files secondary | A | **Decided — A (D-248)** |
| Q-02 | What form does the surface take? (FILES-1/2) | A shell overlay: floating rounded card in a layer window, toggled by IPC/keybind, lazy-loaded · B fullscreen layer overlay · C standalone `qs -p files.qml` process · D real Hyprland floating window with a window rule | A | **Decided — D (D-249)**: real Hyprland floating window; in Quickshell that is the `qs -p` `ApplicationWindow` + window rule (settings.qml model, D-202) |
| Q-03 | Tabs? (FILES-6) | A single view, no tabs · B tabs (Ctrl+T, close, Alt+1…9, restore closed) | A | **Decided — A (D-250)** |
| Q-04 | Keybind? (FILES-60) | A `Super+E` · B `Super+Shift+E` · C none (launcher + desktop entry only) | A | **Decided — A (D-251)** |
| Q-05 | Default folder handler and dock pin? (FILES-58/59) | A `files.desktop` default for `inode/directory` + dock pin replaces `org.kde.dolphin` · B handler only · C neither | A | **Decided — A (D-252)** |
| Q-06 | Starting directory on open? (FILES-7) | A last visited · B Home · C configurable | A | **Decided — B (D-253)**: Home (`$HOME`); a path argument opens that folder |
| Q-07 | Sidebar contents by default? (FILES-10) | Home, XDG dirs (Pictures, Videos, Documents, Downloads, Music), Bookmarks, Trash, Recent, Starred, Devices — all toggleable/hideable | all on for `home`, `xdg dirs`, `bookmarks`, `trash`, `devices`; `recent`, `starred` follow Q-10/Q-11 | **Decided — all on (D-253)**: Home, XDG dirs, Bookmarks, Trash, Devices, Recent, Starred |

### Round 2 — views and layout

| Q | Decision question | Options | Proposed | Answer |
| --- | --- | --- | --- | --- |
| Q-08 | Devices/volumes in the sidebar? (FILES-12) | A yes — list, mount, unmount, eject via `udisksctl` · B no — automount notification only (udiskie) | A | **Decided — A (D-255)** |
| Q-09 | Trash view? (FILES-13) | A yes — list, restore, delete permanently, empty · B no view, only "Move to Trash" action | A | **Decided — A (D-256)** |
| Q-10 | Recent view? (FILES-14) | A yes — read `recently-used.xbel` · B no | A | **Decided — A (D-257)** |
| Q-11 | Starred view + starring? (FILES-15) | A yes — own metadata store · B no | A | **Decided — A (D-258)** |
| Q-12 | Default view mode? (FILES-18) | A grid (icons) · B list (details) | A (Nautilus-like) | **Decided — A (D-259)** |
| Q-13 | Click policy? (FILES-56) | A double-click opens, single selects · B single-click opens · setting toggle | A, with a setting | **Decided — A (D-260)**: double-click default, setting to switch |
| Q-14 | Default sort? (FILES-19) | A folders first, name A→Z · B folders first, last modified · C plain name | A | **Decided — A (D-262)** |
| Q-15 | Default list columns? (FILES-20) | A Name, Size, Type, Modified · B Name, Size, Modified · C Name, Modified · extra columns selectable in a chooser | A | **Decided — B (D-263)**: Name, Size, Modified; Type and others in the chooser |
| Q-16 | Grid captions by default? (FILES-21) | A name only · B name + size · C name + size + date · chooser for the rest | A | **Decided — A (D-264)** |
| Q-17 | Zoom control? (FILES-22) | A 4 discrete steps per view (Ctrl+= / Ctrl+- / Ctrl+0) · B continuous slider | A | **Decided — A (D-265)** |
| Q-18 | Type-ahead selection? (FILES-23) | A yes — typing selects and shows a name filter · B no | A | **Decided — A (D-266)** |
| Q-39 | Single or dual pane? (FILES-2) | A single pane (Nautilus-like) · B dual pane split (Dolphin/Nemo-like) | A | **Decided — A (D-261)** |

### Round 3 — menus and actions

| Q | Decision question | Options | Proposed | Answer |
| --- | --- | --- | --- | --- |
| Q-19 | Context-menu action set? (FILES-27/28) | all of: new folder, new document (templates), open, open with…, open in terminal, open item location, copy path, copy/cut/paste, paste into folder, copy/move to…, rename, create link, compress/extract, set as wallpaper, star/unstar, trash, delete permanently, restore, remove from recent, properties, scripts — minus: email/send-to, duplicate | all listed above; email/send-to and duplicate excluded | **Decided — A (D-267)**: the full list minus email/send-to and duplicate |
| Q-20 | Open With… chooser? (FILES-29) | A yes — app chooser from desktop entries, remember per MIME (writes `mimeapps.list`) · B only the default app | A | **Decided — A (D-268)** |
| Q-21 | Batch rename? (FILES-34) | A yes — find/replace, numbering, date dialog · B inline rename only in v1, batch rename later | B | **Decided — B (D-269)**: inline rename in v1, batch later |
| Q-22 | Clipboard interop? (FILES-35) | A internal + `x-special/gnome-copied-files` / `text/uri-list` via `wl-copy`/`wl-paste` · B internal only | A | **Decided — A (D-270)** |
| Q-23 | Compress / extract? (FILES-39) | A yes — zip, tar.*, 7z through `bsdtar` (package `libarchive`, already present), `zip`/`unzip`/`7zip` · B no | A | **Decided — A (D-271)** |
| Q-24 | Properties dialog? (FILES-40) | A full — info, recursive size, owner/group, permissions (chmod) · B read-only info | A | **Decided — A (D-272)** |
| Q-25 | Scripts folder custom actions? (FILES-42) | A yes — `~/.local/share/files/scripts/` in the context menu · B no | A | **Decided — A (D-273)** |
| Q-26 | Drag & drop inside the view? (FILES-43) | A yes — move/copy inside the view; cross-app drag-out out of scope · B no DnD, cut/paste only | A | **Decided — A (D-274)** |

### Round 4 — operations, search, media

| Q | Decision question | Options | Proposed | Answer |
| --- | --- | --- | --- | --- |
| Q-27 | Progress and conflict handling? (FILES-44/45) | A yes — progress card with Stop, conflict dialog (replace/skip/rename/apply to all) · B simple, no cancel | A | **Decided — A (D-275)** |
| Q-28 | Undo / redo? (FILES-48) | A trash-restore covers deletes; copy/move/rename not undoable in v1 · B full undo log for rename/copy/move/new folder · C none at all | A | **Decided — A (D-276)** |
| Q-29 | Auto-refresh while open? (FILES-47) | A poll every 2 s while open + `F5` · B `inotifywait` watcher (package `inotify-tools`) · C manual `F5` only | A | **Decided — A (D-277)** |
| Q-30 | Search? (FILES-49/50/51) | A live name filter + deep search via `rg`/`fd` (installed) + filter chips · B live filter only · C none | A | **Decided — A (D-278)** |
| Q-31 | Thumbnails? (FILES-52) | A images + video (`ffmpegthumbnailer`) + PDF (`pdftoppm` from `poppler`, installed) + audio cover · B images only (no new packages) · C none | A | **Decided — A (D-279)** |
| Q-32 | Preview pane? (FILES-53) | A right-side pane: image preview, text/code preview (capped), metadata · B none (metadata in Properties only) · C external player only | A | **Decided — A (D-280)** |
| Q-33 | File/folder icons source? (FILES-54) | A icon-theme lookup (system theme, e.g. `breeze-plus-dark` if installed) + bundled fallback · B bundled fluent/Material set only | A | **Decided — A (D-281)** |

### Round 5 — settings, integration, roll-out

| Q | Decision question | Options | Proposed | Answer |
| --- | --- | --- | --- | --- |
| Q-34 | Where do Files settings live? (FILES-56) | A a Files page in `settings.qml` · B a section on an existing page · C inside the Files window only | A | **Decided — C (D-282)**: a settings dialog / menu inside the Files window |
| Q-35 | Persistence layout? (FILES-57) | A settings in `settings.json` (`ShellSettings`), runtime state in `files-state.json` · B everything in `files-state.json` | A | **Decided — A (D-283)** |
| Q-36 | `org.freedesktop.FileManager1` DBus service ("Show in folder" from browsers)? (FILES-62) | A skip in v1 · B implement | A | **Decided — B (D-284)**: implement via a small DBus helper service |
| Q-37 | Folder/file results in the app launcher? (FILES-63) | A no · B yes — folders as an extra result type | A | **Decided — A (D-285)** |
| Q-38 | MTP (phones over USB) also excluded? (Scope) | A yes — excluded like network (D-247) · B include via `gvfs-mtp`/libmtp | A | **Decided — B (D-254)**: include MTP (`gvfs` + `gvfs-mtp`, pulls `libcdio`, `libcdio-paranoia`) |
| Q-40 | Roll-out order (Phase 12 slices)? | A 12a prototype first, then navigation, menus, operations, search/thumbnails, integration, KDE removal · B build the full feature set before removing Dolphin | A | **Decided — B (D-286)**: Dolphin stays default and installed through 12a–12f; 12g switches and removes it |

## Decision ledger

| Q | Decision | Date | Notes |
| --- | --- | --- | --- |
| — | **D-247** — Quickshell-native Files surface; no network/remote locations | 2027-01-01 | Q-17 scope; supersedes D-49 and the directory row of D-76 once the surface lands |
| Q-01 | **D-248** — replace Dolphin completely, then remove Konsole and the KDE/Qt theming stack | 2027-01-01 | FILES-64 |
| Q-02 | **D-249** — real Hyprland floating window (`qs -p files.qml` `ApplicationWindow` + window rule, settings.qml model) | 2027-01-01 | FILES-1, FILES-61; nothing runs while closed |
| Q-03 | **D-250** — no tabs, single view per window in v1 | 2027-01-01 | FILES-6 |
| Q-04 | **D-251** — `Super+E` toggles Files | 2027-01-01 | FILES-60 |
| Q-05 | **D-252** — `files.desktop` default for `inode/directory` (amends D-76) + dock pin replaces `org.kde.dolphin` (amends D-146) | 2027-01-01 | FILES-58, FILES-59 |
| Q-06 | **D-253** — start at Home; path argument opens that folder | 2027-01-01 | FILES-7 |
| Q-07 | **D-253** — sidebar defaults: Home, XDG dirs, Bookmarks, Trash, Devices, Recent, Starred (all hideable) | 2027-01-01 | FILES-10 |
| Q-38 | **D-254** — MTP (phones over USB) included via `gvfs` + `gvfs-mtp` | 2027-01-01 | FILES-70 |
| Q-08 | **D-255** — Devices section: list, mount, unmount, eject (`udisksctl`) | 2027-01-01 | FILES-12 |
| Q-09 | **D-256** — full Trash view (`gio trash` backend) | 2027-01-01 | FILES-13 |
| Q-10 | **D-257** — Recent from `recently-used.xbel` | 2027-01-01 | FILES-14 |
| Q-11 | **D-258** — Starred in `files-state.json` | 2027-01-01 | FILES-15 |
| Q-12 | **D-259** — default view: grid (icons) | 2027-01-01 | FILES-18 |
| Q-13 | **D-260** — double-click opens with a setting to switch | 2027-01-01 | FILES-56 |
| Q-14 | **D-262** — sort default: folders first, name A→Z | 2027-01-01 | FILES-19 |
| Q-39 | **D-261** — single pane | 2027-01-01 | FILES-2 |
| Q-15 | **D-263** — list columns: Name, Size, Modified | 2027-01-01 | FILES-20 |
| Q-16 | **D-264** — grid captions: name only | 2027-01-01 | FILES-21 |
| Q-17 | **D-265** — zoom: 4 discrete steps | 2027-01-01 | FILES-22 |
| Q-18 | **D-266** — type-ahead + live name filter | 2027-01-01 | FILES-23 |
| Q-19 | **D-267** — context menu: full list minus email/send-to and duplicate | 2027-01-01 | FILES-27, FILES-28 |
| Q-20 | **D-268** — Open With… chooser, remember per MIME | 2027-01-01 | FILES-29 |
| Q-21 | **D-269** — inline rename in v1, batch rename later | 2027-01-01 | FILES-34 |
| Q-22 | **D-270** — clipboard interop via `wl-copy`/`wl-paste` | 2027-01-01 | FILES-35 |
| Q-23 | **D-271** — compress/extract (zip, tar.*, 7z) | 2027-01-01 | FILES-39 |
| Q-24 | **D-272** — full Properties dialog with chmod | 2027-01-01 | FILES-40 |
| Q-25 | **D-273** — Scripts submenu | 2027-01-01 | FILES-42 |
| Q-26 | **D-274** — in-app drag & drop (move/copy) | 2027-01-01 | FILES-43 |
| Q-27 | **D-275** — progress card with Stop + conflict dialog | 2027-01-01 | FILES-44, FILES-45 |
| Q-28 | **D-276** — trash restore only, no undo log in v1 | 2027-01-01 | FILES-48 |
| Q-29 | **D-277** — poll every 2 s while open + F5 | 2027-01-01 | FILES-47 |
| Q-30 | **D-278** — live filter + deep search (rg/fd) + chips | 2027-01-01 | FILES-49…FILES-51 |
| Q-31 | **D-279** — images + video + PDF + audio thumbnails | 2027-01-01 | FILES-52 |
| Q-32 | **D-280** — right-side preview pane | 2027-01-01 | FILES-53 |
| Q-33 | **D-281** — icon-theme lookup + bundled fallback | 2027-01-01 | FILES-54 |
| Q-34 | **D-282** — Files settings inside the Files window | 2027-01-01 | FILES-56 |
| Q-35 | **D-283** — settings in `settings.json`, runtime state in `files-state.json` | 2027-01-01 | FILES-57 |
| Q-36 | **D-284** — `org.freedesktop.FileManager1` helper service | 2027-01-01 | FILES-62 |
| Q-37 | **D-285** — no launcher folder results | 2027-01-01 | FILES-63 |
| Q-40 | **D-286** — full feature set before removing Dolphin | 2027-01-01 | Phase 12 slices |

## Phase 12 — implementation slices (implemented, see [roadmap](../roadmap.md) and [how/12-files.md](../how/12-files.md))

| Slice | Content | Exit |
| --- | --- | --- |
| **Note** | D-286 (Q-40): Dolphin stays installed through 12a–12f; the user chose all slices in one pass (implementation 2027-01-01, D-287…D-291), so 12g ships in the same change: `files.desktop` becomes the default handler, the dock pin becomes `files`, Dolphin/Konsole and the KDE stack are removed. Hardware acceptance still uses `files-checks.sh`. | — |
| 12a | `files.qml` standalone window (`qs -p` + window rule, D-249), `files-open.sh` toggle, `Super+E`, `files.desktop` stub; skeleton (toolbar, sidebar, view, status), listing helper, grid + list views, breadcrumb, open/launch | Prototype on the Dell; read-only browsing works; memory measured while open (zero while closed) |
| 12b | Places and sidebar: XDG dirs, bookmarks, devices (mount/unmount/eject), MTP (D-254), Trash, Recent, Starred; hidden files, refresh, history, editable location | Navigation acceptance |
| 12c | Selection model, keyboard navigation, context menus (open with, open in terminal, copy path, properties), properties dialog | Menu/keyboard acceptance |
| 12d | Operations engine: new folder/document, rename (inline, batch if Q-21 = A), copy/cut/paste, copy/move-to, trash/restore/empty, delete permanently, symlink, compress/extract, conflict/progress dialogs, auto-refresh | Operations acceptance |
| 12e | Search (quick filter + deep), thumbnails + cache, preview pane | Search/preview acceptance |
| 12f | Files page in `settings.qml`, state files, icon theme lookup, scripts folder, `FileManager1`/launcher bits if decided | Settings acceptance |
| 12g | Switch: default handler, dock pin, remove Dolphin/Konsole and the KDE stack (`hyprland.txt`, `hyprland-aur.txt`, `theme` package, `theme-apply.sh`), checks/docs/reports | `verify-files.sh` + `files-checks.sh` pass; `xdg-open ~` opens Files; KDE packages gone |

## Acceptance (proposed)

- `Super+E` (or the desktop entry / launcher) opens the Files window
  (floating, or tiled with Window mode: Tiling, D-303);
  Esc or its close button closes it and quits the process. It starts at Home
  (or at the path passed on the command line).
- While closed, no Files process, helper, timer or watcher exists; memory while
  open is measured in the 12a prototype.
- Browsing: breadcrumb and `Ctrl+L` navigation, history, hidden files, grid and
  list views with the decided defaults, sorting and columns, selection and
  keyboard paths all work.
- Context menus offer the decided action set; Open With…, Open in Terminal,
  Copy Path, Properties and Set as Wallpaper work.
- File operations (copy, cut, paste, move, rename, new folder, trash, restore,
  empty trash, delete permanently, symlink, compress/extract) work with progress,
  cancel and conflict handling; failures are reported, never silent.
- Search (quick filter, deep search), thumbnails and preview pane work as decided.
- The Files settings dialog (inside the Files window) persists its values in
  `settings.json`; `files-state.json` holds bookmarks, starred and view state.
- `org.freedesktop.FileManager1.ShowItems`/`Open` opens the Files window at the
  given path (e.g. a browser's "Show in folder").
- `xdg-open ~` opens Files; dock pin opens Files; launcher opens Files for a
  folder; `verify-files.sh`, `files-checks.sh`, `verify-shell.sh` and
  `qml-lint.sh` pass on the Dell; reports committed.
- After 12g: Dolphin, Konsole and the KDE/Qt theming closure are no longer in
  `hyprland.txt`/`hyprland-aur.txt`, the `theme` package or installed on the
  Dell; no shell surface regressed (`verify-control-center.sh`,
  `verify-hyprland.sh` still 0 failures).
