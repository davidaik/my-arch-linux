# Phase 12 — Files (Quickshell-native file manager) — HOW

**Status:** implemented (slices 12a–12g in the repo, 2027-01-01, D-287…D-291);
static validation passes; installation (`files.sh`, needs sudo for the new
packages) and the guided acceptance checks on the Dell Latitude 5300 are the
remaining step.

**WHAT:** [files.md](../what/files.md) (FILES-1…FILES-70, D-247…D-286)

## Implementation decisions

| Decision | Choice |
| --- | --- |
| **D-287** | **Files surface architecture.** `shell/files.qml` is a standalone `ApplicationWindow` (`//@ pragma UseQApplication`, title `Files`) launched by `files-open.sh` (`qs -p …/files.qml`) and floated by the Hyprland window rule `^(Files)$`. Components live next to it in the shell config root: `FilesSidebar.qml`, `FilesContextMenu.qml`, `FilesSettingsDialog.qml`, `FilesPropertiesDialog.qml`, `FilesThumbnail.qml` and the `FilesState` singleton (`files-state.json`). Helpers under `shell/scripts/` run one-shot through `Process` only while the window is open: `files-list.py` (directory/places/recent/trash/devices/MTP/scripts/starred paths), `files-ops.py`, `files-search.py`, `files-props.py`, `files-trash.py`, `files-thumb.sh`, `files-openwith.py`. Preferences are the new `files*` keys in `ShellSettings`/`settings.json`; runtime state (bookmarks, starred, last view, per-view zoom, sort mirror, recent removals) lives in `FilesState`/`files-state.json` written atomically. Closing the window quits the process (no watcher, timer or helper while closed). |
| **D-288** | **Operations engine.** `files-ops.py` streams one JSON event per line (`progress`, `conflict`, `error`, `done`) parsed by a `SplitParser`; the UI shows the inline progress card with Stop (setting `Process.running = false`), per-item errors and a completion notice. Copy/move/copy-to/move-to/paste first run `files-ops.py preflight` and show the conflict dialog (Replace/Skip/Rename/Cancel + apply-to-all switch) when a target exists; the chosen policy is passed as `--policy` so conflicts are resolved without blocking the helper on stdin. Symlinks are copied as symlinks and never followed; special files are reported. Compress/extract use `bsdtar` (zip/tar.*), `unzip` for zip when present and `7z` for 7z. |
| **D-289** | **Search, thumbnails, preview.** Quick filter is QML-only over the loaded entries (instant). Deep search runs `files-search.py` (fd → `rg --files` → `os.walk` fallback), streamed with `SplitParser`, capped at 5000 results and cancelled by stopping the Process; filter chips map to `--files-only`/`--dirs-only`/`--type`/`--everywhere`. Thumbnails: Qt `Image` for images (png/jpeg/webp/gif/svg/bmp/tiff); `files-thumb.sh` for video (`ffmpegthumbnailer`), PDF (`pdftoppm`) and audio cover (`ffmpeg`), cached in `~/.cache/files/thumbnails/` keyed by path+mtime+size with `.fail` negative markers. The preview pane shows images with dimensions, text/code up to 64 KiB (capped at 12000 characters, monospace) via a read-only `FileView`, and metadata; media opens externally. |
| **D-290** | **Integration.** `files-open.sh` (stow package `files`, `~/.local/bin`) focuses an existing Hyprland client titled `Files` and, with a path argument, writes it to `~/.cache/files/open-request` (watched by `files.qml`); with no window it launches `qs -p …/files.qml` with `FILES_OPEN_PATH` set. `files.desktop` uses an `sh -c` wrapper to run it with `%U` and declares `inode/directory;inode/mount-point;`; `files.sh` registers it as the default via `xdg-mime` and updates the dock pin list to `foot`, `google-chrome`, `files`. `Super+E` binds `files-open.sh`; `rules.lua` floats `^(Files)$`. `files-dbus.py` owns `org.freedesktop.FileManager1` with `python-gobject` Gio and forwards `ShowItems`/`ShowFolders`/`Open`/`ShowItemProperties` to `files-open.sh` (systemd user unit `files-dbus.service` in the stow package). Play/Paste clipboard: internal model + `x-special/gnome-copied-files` written with `wl-copy --type`, `text/uri-list`/gnome-copied-files read back with `wl-paste`; `Copy Path` uses `wl-copy`. |
| **D-303** (window mode) | `filesWindowMode` `floating`/`tiling`. `files-open.sh` re-evaluates the named rule `files-window` (`hyprctl eval`) before launch; `files.qml` `applyWindowMode()` switches the open window and, for floating, restores 1180 × 760 and centres it. A Hyprland config reload resets the rule to floating until the next `files-open.sh` launch sets it again. |
| **D-304** (shape bitmaps) | `FilesThumbnail` draws the file-type shape as an `Image` of `MaterialShapes.svgSource(shape, colour)`, a data URI that Qt's image cache shares between items; `svgPath()` records the `drawShape()` calls as path data, so outlines have one source. `retainWhileLoading` avoids a blank frame when the colour changes. |
| **D-301** (icon style) | `filesIconStyle` `default`/`system`; `FilesThumbnail.systemIcon` resolves icon-theme names through the `FilesIcons` singleton (`Quickshell.iconPath`, plus `files-icons.py` renders for SVGs Qt draws wrongly), `files-open.sh` exports `QS_ICON_THEME`. See the decision register. |
| **D-300** (redesign) | Material 3 Expressive layout and component split — see the decision register. Checked on the Dell: dark/light/compact screenshots of grid, list, menus, dialogs, search, empty and progress states, and a synthetic-input run (QtTest events in a throwaway copy: click/Ctrl/Shift, rubber band, menus, keyboard, rename, dialogs). Drag & drop and a real touchscreen were not exercised. |
| **D-302** (drag drift; supersedes the D-297/D-298 move model) | Window-local mouse coordinates lag behind dispatched moves (Hyprland animates them), so `local + appliedMove` drifted. `dispatchHeaderDrag()` now sends a Lua function to Hyprland: `hl.get_cursor_pos()` minus the grab point, absolute, once per 16 ms, with `no_anim` set during the drag. Touch sends plain finger deltas, because Hyprland keeps touch coordinates relative to the touch-down position. Checked on the Dell with ydotool and a virtual uinput touchscreen: drift after a fast mouse drag 145 px → at most 1 px (rounding), touch 520 px → 0. |
| **D-297** (1:1 drag) | On Wayland `mapToGlobal()` is window-relative, so local pointer deltas change when the window moves (feedback → ~half-speed drag). The header drag now tracks the pointer as `local mouse + appliedMoveX/Y` (the window displacement already dispatched since the press) and calls `hl.dsp.window.move({ x, y, relative = true })` directly — `Hyprland.usingLua` reads false right after process start, which broke the first event via the legacy `moveactive` fallback. Verified on the Dell: pointer +55/+27 → window +56/+28; pointer −96/−48 → window −96/−48; zero dispatch warnings. |
| **D-298** (fast-drag rubber banding) | One `window.move` dispatch per pointer event queued moves faster than Hyprland applied them, so the `local + appliedMove` feedback corrected backwards (rubber banding) on fast drags. Native `startSystemMove()` is smooth and 1:1 but Hyprland's move grab eats the button release; QtWayland then ignores the next press (every second drag failed), and overlay/leave resets were unreliable. Final: keep the Lua relative move but coalesce pointer motion to one dispatch per 16 ms frame with a dirty flag (`dragMoveTimer`, `headerDragDirty`). Verified on the Dell: burst drag pointer +103/+41 → window +104/+41; stepped drag +28/+11 → +28/+11; repeated drags all work and double-click toggles maximise. |
| **D-296** (window drag, supersedes D-295 grip) | Whole-header drag: a backdrop `MouseArea` behind the toolbar controls (3 px threshold) moves the window through Hyprland's relative move; double-click the header toggles maximise/restore. Buttons/fields/breadcrumb segments still take their own clicks; the breadcrumb ListView is non-interactive so blank breadcrumb space also drags. Verified with a real pointer drag (window moved 370,180 → 420,205) and max/restore dispatch. |
| **D-295** (window drag — superseded by D-296) | Originally a 44 px drag grip at the start of the toolbar; replaced by the whole-header drag surface in D-296. |
| **D-294** (UI fix) | Icons blinked every 2 s: `refreshQuiet()` called `loadLocation()` which set `loading = true` (grid hidden, spinner shown) and replaced `entries` with a new array each poll, resetting the view models and reloading every thumbnail; places/devices were also reassigned every 4 s. Fixed with a `quietRefresh` flag (no loading state), a JSON-equality check before replacing `entries`/`places`/`devices`, and `loadLocation(true)` from the poll. Verified: two screenshots 2.3 s apart are pixel-identical. |
| **D-293** (UI fix) | Opening the Files window on the Dell showed huge arrow glyphs and a giant ripple: the shared `ToolbarButton`/`IconToolbarButton` sets `Layout.fillHeight: true`, so the toolbar `RowLayout` stretched to the full window height (it was a direct child of the window `ColumnLayout` without a fixed height). Fixed by pinning each Files `IconToolbarButton` (`Layout.fillHeight: false`, `Layout.preferredWidth/Height: Tokens.touchTarget`) and giving the toolbar row `Layout.preferredHeight: Tokens.touchTarget`; the preview pane's `entry`/`isImage` moved to the outer `previewPane` item to remove the `ReferenceError: entry is not defined` warnings. Verified by launching `files-open.sh ~` and screenshotting the window (normal toolbar, sidebar, grid, status). Regression checks added to `verify-files.sh`. |
| **D-292** (run findings) | The first full run on the Dell (2027-01-01, reports `2027-01-01-files.txt`, `-verify-files.txt`, `-files-checks.txt`) showed that `pacman -Rns` also removed reverse-dependency packages needed by earlier phases: `qt6-5compat` (the Files window failed to load — `Ripple.qml` needs `Qt5Compat.GraphicalEffects`), `ripgrep` and `poppler`. `files.sh` now re-checks every `common/dependencies/*.txt` after the removal and reinstalls anything missing; `verify-files.sh` accepts the stow-folded `~/.config/quickshell` directory for the `files.qml` link check. Re-run `files.sh` (sudo) on the Dell, then verify + checks. |
| **D-291** | **Slice 12g cleanup.** `hyprland.txt` drops Dolphin, Konsole, plasma-integration, breeze, breeze-icons, Kvantum, kvantum-qt5 and qt5ct/qt6ct; `hyprland-aur.txt` no longer lists darkly-bin/breeze-plus; the `theme` stow package drops `dolphinrc`, `konsolerc`, the Konsole profile, `darklyrc` and the bundled Kvantum themes; the matugen `kdeglobals` template and config entry are removed; `theme-apply.sh`/`palette-tool.py` no longer generate kdeglobals, Konsole/KDE colour schemes or qt5ct/qt6ct configs; `env.lua` drops `QT_QPA_PLATFORMTHEME=kde` and `XDG_MENU_PREFIX=plasma-`; the Advanced Qt apps switch (dead with no Qt apps) is removed from Settings/ShellSettings; `files.sh` removes the Dolphin/KDE packages and the stale generated KDE/qt*ct files. `verify-hyprland.sh`, `verify-control-center.sh`, `control-center-checks.sh`, `hyprland-checks.sh`, `verify-dock.sh`, `dock.sh`, `dock-checks.sh` and `control-center.sh` are updated to the new state (asserting the removal where they used to assert Dolphin/Konsole/Kvantum/qt6ct). |

## Files and scripts

| Path | Role |
| --- | --- |
| `common/config/quickshell/.config/quickshell/shell/files.qml` | window, navigation, views, selection, menus, dialogs, progress, polling |
| `shell/FilesSidebar.qml` | Places, Bookmarks, Starred, Recent, Trash, Devices/MTP |
| `shell/FilesContextMenu.qml` | context menu card (submenus replace the list) |
| `shell/FilesSettingsDialog.qml` | in-window Files settings (FILES-56) |
| `shell/FilesPropertiesDialog.qml` | properties + chmod (FILES-40) |
| `shell/FilesThumbnail.qml` | folder art, rounded thumbnail or file-type shape |
| `shell/FilesBreadcrumb.qml` | breadcrumb / page title |
| `shell/shared/WindowDialog.qml` | shared modal dialog frame (D-335, was `FilesDialog.qml`) |
| `shell/FilesIcons.qml`, `scripts/files-icons.py` | icon-theme lookup and SVG repairs (System icons) |
| `shell/FilesIconButton.qml` | round icon button with tooltip |
| `shell/FilesState.qml` | runtime state singleton (`files-state.json`) |
| `shell/scripts/files-*.py`, `files-thumb.sh` | one-shot helpers |
| `common/config/files/.local/bin/files-open.sh` | single entry point |
| `common/config/files/.local/share/applications/files.desktop` | directory handler |
| `common/config/files/.local/share/files/files-dbus.py` + `.config/systemd/user/files-dbus.service` | FileManager1 service |
| `common/dependencies/files.txt` | packages |
| `common/scripts/files.sh`, `verify-files.sh`, `files-checks.sh` | install, verify, guided checks |

## Validation

- `NO_REPORT=1 bash common/scripts/qml-lint.sh --no-qt` — 4/4 PASS (braces,
  token references, shared qmldir).
- `bash -n` clean on `files.sh`, `verify-files.sh`, `files-checks.sh`,
  `files-open.sh`, `files-thumb.sh`, and the edited verify/install scripts;
  Python helpers compile (`py_compile`) and `palette-tool.py` parses.
- Helper smoke test in a throwaway `mktemp -d` (deleted afterwards): listing,
  mkdir, copy with rename policy, rename, symlink, tar.gz compress, extract,
  properties, deep search and Open With scan all returned the expected JSON.
- Dell run 2027-01-01 (reports `2027-01-01-files.txt`, `2027-01-01-verify-files.txt`
  **147 PASS / 5 FAIL**, `2027-01-01-files-checks.txt` evidence PASS, guided
  skipped): `files.sh` installed the 9 missing packages, stowed `files`, set
  `files.desktop` as the default `inode/directory`/`inode/mount-point` handler,
  created `files-state.json`, activated `files-dbus.service`, and `pacman -Rns`
  removed 163 KDE/Qt packages (~767 MiB). Findings (D-292):
  - `pacman -Rns` cascaded to reverse dependencies `qt6-5compat`, `ripgrep` and
    `poppler`. Without `qt6-5compat` the Files window cannot load
    (`shared/Ripple.qml`: "module Qt5Compat.GraphicalEffects is not installed"),
    which is why `files-open.sh ~` did not produce a Hyprland client titled
    `Files` in the guided run. `files.sh` now restores every dependency-list
    package after the removal; re-run it on the Dell (sudo).
  - The `files.qml` stow-link check failed because `~/.config/quickshell` is a
    folded stow symlink to the repo checkout; `verify-files.sh` now accepts a
    parent symlink resolving into the repo (like `verify-hyprland.sh`).
  - `org.freedesktop.FileManager1` is owned on the session bus, the closed-cost
    check passed (no Files process), and all 11 removed KDE packages plus the
    generated KDE/qt*ct files are gone.

## Outcome

All seven slices (12a–12g) are implemented in the repo. The Dolphin/Konsole/KDE
theming stack is removed from the repo and `files.sh` removes it from the
machine; `xdg-open ~`, `Super+E`, the dock pin and
`org.freedesktop.FileManager1` route to Files. Hardware acceptance is pending
`bash common/scripts/files.sh` and `bash common/scripts/files-checks.sh` on the
Dell.
