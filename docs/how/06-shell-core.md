# 06 — Shell core (Quickshell)

**Roadmap phase:** [Phase 6](../roadmap.md#phase-6--shell-core)
**Status:** done — implementation complete and verified on the Dell Latitude 5300 (2026-12-29, D-112…D-124). Device runs (reports `2026-12-29-{shell,verify-shell,shell-checks*,verify-greeter}.txt`): `shell.sh` PASS; `verify-shell.sh` 187 → 189 → 192 → 191 → 201 → **214 PASS / 0 FAIL** (shell running, live checks included, all 13 D-123 checks pass); `verify-greeter.sh` 89 PASS / 0 FAIL; `shell-checks.sh` 49 PASS / 3 FAIL on the first full run, **52 PASS / 0 FAIL / 0 SKIP** on the final full run at commit `2cdbe09` — with **MEDIA-1…4 deferred** (the four media answers were given without an MPRIS player; treated as skipped, D-124). Fixed from the device runs: Hyprland `XF86AudioPrevious` keysym (D-119), `BatteryProfile`'s signal-like `onBattery` property (D-120), QML imports leaving the config directory (D-121), `Tray`'s read-only `implicitHeight` on `Row` plus a stale-greeter warning in `shell.sh` (D-122), and the three interactive failures — Lua focus dispatchers, a non-consuming Escape global shortcut replacing `HyprlandFocusGrab`, and closing `cliphist delete`'s stdin (D-123). Static checks on the dev host (2026-12-29, after D-123): `bash -n` on all scripts, `Tokens.js` JS syntax, Qt 6.12 `qmllint` over all QML, a config-root import checker, and a `verify-shell.sh` static dry-run with a mock `$HOME` — **191 static checks PASS, 0 static FAIL** (the 11 remaining failures are packages/tools/systemd checks that need the Arch machine). Open follow-ups: MEDIA-1…4 end-to-end verification once an MPRIS player is installed (D-124); the Arch `quickshell` package rebuild for Qt 6.12.1.

This note records the Phase 6 implementation approach: the shared design-token module, the Quickshell shell process and IPC, the bar/overlay surfaces, notification daemon, OSD, launcher, overview, cheatsheet, media controls, clipboard history, the Hyprland wiring and the verification scripts.

## Files

| File | Role |
| --- | --- |
| [`common/dependencies/shell.txt`](../../common/dependencies/shell.txt) | Shell package list: `quickshell`, `upower`, `power-profiles-daemon`, `cliphist`, `wl-clipboard`, `playerctl`, `libnotify` (D-117), `btop` (session screen Task Manager — D-181) |
| [`common/config/quickshell/.config/quickshell/shell/shared/Tokens.js`](../../common/config/quickshell/.config/quickshell/shell/shared/Tokens.js) | **Single design-token source** (DESIGN-2, D-113): Material 3 role set + layered surface aliases + radii/typography/spacing/sizes/motion + dark/light palettes + D-48 mixes/auto-transparency; flat default-dark values for the greeter |
| [`common/config/quickshell/.config/quickshell/shell/shared/Theme.qml`](../../common/config/quickshell/.config/quickshell/shell/shared/Theme.qml) | `Theme` singleton: dark default, merges `~/.cache/quickshell/palette-{dark,light}.json` when generated (Phase 7), live `isDark` toggle persisted in `~/.config/quickshell-state/theme` |
| [`common/config/quickshell/.config/quickshell/shell/shared/`](../../common/config/quickshell/.config/quickshell/shell/shared) | Shared widget library: the original primitives (`Icon`, `BundledIcon`, `ShellButton`, `Card`, `Switch`, `Slider`, `ListRow`, DESIGN-2/12, D-113, D-186) plus the full dots-hyprland `modules/common/widgets` port — 143 QML components and `MaterialShapes.js` (D-219), including StyledText/MaterialSymbol, StyledSlider/Switch/SpinBox/ComboBox/ProgressBar, RippleButton/GroupButton/FAB, WindowDialog/DialogButton/SelectionDialog, Toolbar/NavigationRail/ContentPage, MaterialShape/Cookie, CalendarView, Notification* (adapted to `ShellState`), and the moved root widgets `RoundCorner`/`FadeLoader`. They sit **inside** the shell config root because Quickshell blackholes QML imports outside the config directory (D-121); `qmldir` declares every component explicitly (D-144) |
| [`common/config/quickshell/.config/quickshell/shell/shared/Icons.qml`](../../common/config/quickshell/.config/quickshell/shell/shared/Icons.qml), `BundledIcon.qml` | Bundled icon set access (D-186): `Icons` resolves names under `assets/icons`, maps the `/etc/os-release` distro logo and the `topLeftIcon` forms, and ports dots `fluentFromMaterial`/`guessIconForName`; `BundledIcon` renders a bundled SVG tinted to the content colour |
| [`common/config/quickshell/.config/quickshell/shell/assets/icons/`](../../common/config/quickshell/.config/quickshell/shell/assets/icons) | Bundled dots-hyprland icon set (D-186): 232 `fluent/` entries (Microsoft Fluent UI System Icons, MIT) and 25 distro/brand `*-symbolic.svg` logos, with provenance `README.md` and `LICENSE-Fluent-MIT.txt` |
| [`common/config/quickshell/.config/quickshell/shell/shell.qml`](../../common/config/quickshell/.config/quickshell/shell/shell.qml) | Shell entry point (`ShellRoot`, `ShellId shell`): notification server, `IpcHandler` target `shell`, per-monitor bars, overlays and panels |
| [`common/config/quickshell/.config/quickshell/shell/ShellState.qml`](../../common/config/quickshell/.config/quickshell/shell/ShellState.qml) | Shared state singleton: open panel/overlay, notification history + unread + DND, active monitor/fullscreen, bar style, OSD signal |
| [`common/config/quickshell/.config/quickshell/shell/BarWindow.qml`](../../common/config/quickshell/.config/quickshell/shell/BarWindow.qml), `Bar.qml`, `BarGroup.qml`, `BarButton.qml`, `BarLogoButton.qml`, `RoundCorner.qml`, `RingProgress.qml`, `ResourceEntry.qml`, `ScrollHint.qml`, `WorkspaceStrip.qml`, `ActiveWindow.qml`, `Clock.qml`, `Stats.qml`, `MediaBar.qml`, `UtilButtons.qml`, `IndicatorsButton.qml`, `XkbIndicator.qml`, `NetworkIndicator.qml`, `BluetoothIndicator.qml`, `Tray.qml`, `BatteryProfile.qml` | Top bar per monitor, dots-hyprland look (D-170): hug/float/plain geometry with rounded bottom corners, three grouped panels (resource rings + media | workspaces | clock + util buttons + battery), logo + two-line active window, indicator cluster + tray, hover scroll hints, fullscreen hide (BAR-1…14, D-20, D-71, D-170) |
| [`common/config/quickshell/.config/quickshell/shell/Launcher.qml`](../../common/config/quickshell/.config/quickshell/shell/Launcher.qml) | App launcher overlay: `DesktopEntries`, fuzzy filter, alphabetical empty state, keyboard/mouse, `Terminal=true` → `foot` (LAUNCH-1…5) |
| [`common/config/quickshell/.config/quickshell/shell/NotificationPopups.qml`](../../common/config/quickshell/.config/quickshell/shell/NotificationPopups.qml), `DateTimePanel.qml`, `NotificationsCard.qml` | Notification popups (urgency, timeout/critical, actions, no focus) and, since D-311, the calendar and notifications panel (newest-first, dismiss, clear all, DND toggle) (NOTIF-1…6) |
| [`common/config/quickshell/.config/quickshell/shell/Osd.qml`](../../common/config/quickshell/.config/quickshell/shell/Osd.qml) | Bottom-centre OSD for volume/mute/mic mute/brightness, 1.5 s timeout, above fullscreen, no focus (OSD-1…3); brightness read via `brightnessctl g`/`m` since D-176 |
| [`common/config/quickshell/.config/quickshell/shell/shared/AppIcons.qml`](../../common/config/quickshell/.config/quickshell/shell/shared/AppIcons.qml) | `AppIcons` singleton — desktop-entry / icon-theme resolution of a window class to an icon name, port of dots `AppSearch.guessIcon` (BAR-3, D-179) |
| [`common/config/quickshell/.config/quickshell/shell/BatteryTooltip.qml`](../../common/config/quickshell/.config/quickshell/shell/BatteryTooltip.qml) | Hover tooltip on the bar battery indicator — dots `StyledPopup` window in the look of our panels (D-178, D-344): card next to the bar with the state, time to empty/full, charge/discharge rate and health (BAR-11, POWER-4) |
| [`common/config/quickshell/.config/quickshell/shell/ResourceTooltip.qml`](../../common/config/quickshell/.config/quickshell/shell/ResourceTooltip.qml), `BarTooltip.qml`, `BarTooltipPage.qml`, `BarTooltipRow.qml`, `scripts/resource-details.sh` | Hover tooltip of the network speed, CPU and memory (BAR-6, D-348, D-358); `BarTooltip` is the window and card shared with `BatteryTooltip`, `BarTooltipPage` the header and rows, `BarTooltipRow` one value row |
| [`common/config/quickshell/.config/quickshell/shell/Overview.qml`](../../common/config/quickshell/.config/quickshell/shell/Overview.qml) | Workspace/window overview with rounded live `ScreencopyView` thumbnails and keyboard/mouse selection (OV-1…4) |
| [`common/config/quickshell/.config/quickshell/shell/Cheatsheet.qml`](../../common/config/quickshell/.config/quickshell/shell/Cheatsheet.qml) | Keybind cheatsheet generated from `hyprctl binds -j`, grouped by description category, filterable (CHEAT-1…3) |
| [`common/config/quickshell/.config/quickshell/shell/SessionMenu.qml`](../../common/config/quickshell/.config/quickshell/shell/SessionMenu.qml) | Session screen (SESS-1, D-181, D-182): dots-hyprland full-screen session menu (Ctrl+Alt+Delete / global `quickshell:sessionToggle`, control-center power button, IPC) — 4-column grid of Lock/Sleep/Logout/Task Manager/Shutdown/Reboot/firmware tiles (+ Hibernate only with a real swap target), arrow-key navigation, focus subtitle pill, package-manager/download warnings, dots-style confirmation dialog for destructive actions |
| [`common/config/quickshell/.config/quickshell/shell/MediaBar.qml`](../../common/config/quickshell/.config/quickshell/shell/MediaBar.qml), `MediaControls.qml` | MPRIS media module (bar) and 440×160 media card component (MEDIA-1…4, D-35) |
| [`common/config/quickshell/.config/quickshell/shell/Clipboard.qml`](../../common/config/quickshell/.config/quickshell/shell/Clipboard.qml) | Clipboard history overlay backed by `cliphist`: text previews + image thumbnails, filter, copy back, delete/clear (CLIP-1…4, D-28) |
| `common/config/quickshell/.config/quickshell/shell/PanelPlaceholder.qml` | Anchored panel shell with SHELL-2 behaviour (Phase 6); **replaced by `PanelHost.qml`** with the real CC/Wi-Fi/Bluetooth/audio/display bodies in Phase 7 ([07-control-center.md](07-control-center.md)) |
| [`common/config/quickshell/.config/quickshell/greeter/`](../../common/config/quickshell/.config/quickshell/greeter) | Greeter imports `shared/Tokens.js`; `greeter.sh` deploys `shared/` into its config root (`/etc/xdg/quickshell/greeter/shared`) (D-113, D-121) |
| [`common/config/hypr/.config/hypr/scripts/shell-start.sh`](../../common/config/hypr/.config/hypr/scripts/shell-start.sh) | Starts `quickshell -c shell` with the session and restarts it while Hyprland runs (SHELL-1, D-114) |
| [`common/config/hypr/.config/hypr/scripts/media-keys.sh`](../../common/config/hypr/.config/hypr/scripts/media-keys.sh) | Volume/mute/mic/brightness changes + `qs ... osd`; `playerctl` for media keys (KEYS-3, OSD-1, MEDIA-2, D-114) |
| [`common/config/hypr/.config/hypr/modules/keybinds.lua`](../../common/config/hypr/.config/hypr/modules/keybinds.lua) | Phase 6 binds: Super+Space launcher, Super+C control center, Super+N notifications, Super+Tab overview, Super+V clipboard, Super+/ cheatsheet, media keys; descriptions carry cheatsheet categories (D-114) |
| [`common/config/hypr/.config/hypr/modules/autostart.lua`](../../common/config/hypr/.config/hypr/modules/autostart.lua) | Shell start script + `wl-paste --type text\|image --watch cliphist store` watchers (D-114, D-116) |
| [`common/scripts/shell.sh`](../../common/scripts/shell.sh) | Installs `shell.txt`, enables/starts `upower.service` + `power-profiles-daemon.service`, stows `quickshell` + `hypr`, creates `~/.config/quickshell-state` with `dnd`/`theme` defaults — idempotent |
| [`common/scripts/verify-shell.sh`](../../common/scripts/verify-shell.sh) | Automated static checks + live session checks (process, IPC, notification owner, bar layers, clipboard watchers) |
| [`common/scripts/shell-checks.sh`](../../common/scripts/shell-checks.sh) | Interactive checks: `evidence bar launcher notifications osd overview cheatsheet media clipboard session fullscreen` |
| [`install.sh`](../../install.sh), [`verify.sh`](../../verify.sh) | Entry points now run Phase 6 after Phase 5 |
| [`docs/reports/`](../reports/README.md) | Dated reports written by the Phase 6 scripts |

## Decisions (D-112…D-124)

| Decision | Choice |
| --- | --- |
| D-112 Phase 6 layout | `common/dependencies/shell.txt`; shell QML in the `quickshell` stow package under `common/config/quickshell/.config/quickshell/{shell,greeter}/` with the shared design-token module inside the shell config root (`shell/shared/`, D-121); `common/scripts/{shell,verify-shell,shell-checks}.sh`; wired into `install.sh` and `verify.sh`; dated reports in `docs/reports/` — Phase 6 HOW decision |
| D-113 Design tokens, theme and shared widgets | **One** token module (`shared/Tokens.js`): Material 3 role set + `colLayer0/1/2` aliases + radii (12/17/23/30/9999), spacing/sizes (bar 40+5, popup 410, OSD 180, media 440×160, search 360, touch 44), typography (Rubik / Space Grotesk / JetBrains Mono NF / Material Symbols Rounded), type scale 10–22 px weights 450/550, motion curves/durations, D-48 state mixes + content opacity 0.90 + auto-transparency formula; both dark (default) and light role sets are built from it. `shared/Theme.qml` is the live colour surface (`Theme.c.<token>`): it merges `~/.cache/quickshell/palette-dark.json` / `palette-light.json` (material-you role JSON, optional `vibrancy`; written by the Phase 7 generator) over the built-in baselines and swaps the whole palette object so bindings update live; dark/light choice persists in `~/.config/quickshell-state/theme` (`setDark`/`toggleDark`, shell IPC `toggleTheme`). Shared primitives `Icon`, `ShellButton`, `Card`, `Switch`, `Slider`, `ListRow` in `shell/shared/`; shell components use `Theme.c.*`/`Tokens.*` only (no literal colours; static check enforces). The greeter imports `shared/Tokens.js` and `greeter.sh` deploys `shared/` into the greeter config root (`/etc/xdg/quickshell/greeter/shared`). Quickshell synthesizes the per-directory `qmldir` (D-121). Runtime state lives in `~/.config/quickshell-state/` so writing DND/theme/bar style never touches the stowed `~/.config/quickshell`. Live palette generation, wallpaper selector, dark/light for GTK/Qt apps (DESIGN-16/THEME) remain Phase 7 — Phase 6 provides the consuming side and the dark baseline — Phase 6 HOW decision |
| D-114 Shell process, IPC and keybinds | The shell starts with the Hyprland session from `modules/autostart.lua` via `bash ~/.config/hypr/scripts/shell-start.sh`: it checks `quickshell` exists, avoids a second copy, then runs `quickshell -c shell` in a loop (`sleep 1` between restarts, exits when Hyprland is gone), inheriting Hyprland's `WAYLAND_DISPLAY`/`HYPRLAND_INSTANCE_SIGNATURE`/`XDG_RUNTIME_DIR` (no systemd user environment import needed) — SHELL-1. One file `shell/shell.qml` owns every surface and one `IpcHandler` target `shell`: `toggle <launcher|overview|cheatsheet|clipboard|notifications|control|wifi|bluetooth|audio|display>`, `close`, `osd <volume|mic|brightness>`, `dnd <bool>`, `toggleDnd`, `toggleTheme`, `state`. Keybinds (Super+Space/C/N/Tab/V/slash) call `qs -c shell ipc call shell toggle …`; volume/mic/brightness keys run `hyprland/scripts/media-keys.sh` (wpctl/brightnessctl then `qs … osd`); play/pause/pause/next/previous keys run `playerctl` through the same helper; all binds carry category-prefixed descriptions (`Shell:`, `Windows:`, `Workspaces:`, `Media:`, `Utilities:`) for the cheatsheet. Clipboard watchers `wl-paste --type text|image --watch cliphist store` start from the same autostart. Settings/wallpaper/theme/OCR/recording binds stay for Phase 7, Super+L for Phase 9 — Phase 6 HOW decision |
| D-115 Bar and fullscreen behaviour | One `PanelWindow` bar per screen via `Variants { model: Quickshell.screens }` (`SHELL-3`). Default floating pill: 40 px content, 5 px outer gap, pill radius, layer 0 surface + Hyprland blur, `exclusiveZone` 50 so tiled windows never overlap; solid full-width style: no gaps/radius, 40 px zone, selected live by `~/.config/quickshell-state/shell.json` (`{"barStyle":"solid"}`, read with `FileView` watchChanges; settings UI in Phase 7 writes it). Fullscreen: `monitor.activeWorkspace.hasFullscreen` hides that monitor's bar (`visible: false`, `exclusiveZone: 0`, `exclusionMode: Ignore`) and returns when fullscreen ends (BAR-14, D-71); other monitors keep their bar. Content: WorkspaceStrip (10 numbered pills per monitor from `Hyprland.workspaces`, active/occupied/empty, click dispatches `focusmonitor` + `workspace`), ActiveWindow title from that workspace's activated toplevel, MediaBar, Clock (`SystemClock`, 24-hour `HH:mm` + `ddd, d MMM`). Right cluster in BAR-4 order: Tray (`SystemTray.items`, click `activate()` / menu `display(barWindow, …)`), Stats (one 1 s `sh` poll of `/proc/stat`, `/proc/meminfo`, i915 `gpu_busy_percent`), Bluetooth (`bluetoothctl` 5 s poll), Wi-Fi (`nmcli` 5 s poll), Audio (PipeWire `defaultAudioSink` bound with `PwObjectTracker`), Display, Battery+profile (UPower `displayDevice` + `PowerProfiles.profile`), Bell (unread badge, DND icon, opens history), Control center (opens panel). Panels close on Esc/outside/button without stealing keyboard focus: `HyprlandFocusGrab` + click-outside scrim, `keyboardFocus: None`, anchored under the clicked button using the screen-space X computed from the bar button (`ShellState.panelAnchorX`). Phase 6 ships the anchored panel shell with placeholder bodies for control/Wi-Fi/Bluetooth/audio/display; Phase 7 replaces their content — Phase 6 HOW decision |
| D-116 Notifications, OSD, launcher, overview, cheatsheet, media, clipboard | **Notifications:** `NotificationServer` in `shell.qml`; every notification is `tracked = true` and pushed to `ShellState.history` newest-first with app, summary, body, time, unread count; popups (410 px, top-right on the active monitor, `keyboardFocus: None`) show app icon/name/summary/body, urgency styling (critical uses error colours), close button, click invokes the first action then dismisses; normal popups time out (`expireTimeout` or 5 s default), critical stay until dismissed; DND (persisted in `~/.config/quickshell-state/dnd`, toggled in the history panel now and the control center in Phase 7) and a fullscreen window on the active monitor suppress popups while history still records them (D-41, D-71, NOTIF-4/6). History panel: Clear all, DND `Switch`, individual dismiss, invoke on click, closes on Esc/outside/bell, unread resets on open. **OSD:** IPC `osd` shows a bottom-centre 180 px card on the active monitor (layer Overlay above fullscreen, no focus), queries `wpctl get-volume @DEFAULT_AUDIO_SINK@` / `@DEFAULT_AUDIO_SOURCE@` / `brightnessctl -m`, updates in place on repeated changes, hides 1.5 s after the last change. **Launcher:** `DesktopEntries.applications` (NoDisplay/Hidden filtered by Quickshell), alphabetical empty query, subsequence fuzzy score over name/generic/comment/keywords, `Terminal=true` parsed from `Exec` and run as `foot -e …`, icons via `Quickshell.iconPath(icon, true)` with fallback, overlay with exclusive keyboard focus and focused search field. **Overview:** cards from `Hyprland.workspaces` (sorted, positive ids) with live `ScreencopyView` thumbnails of each `HyprlandToplevel.wayland`, focused workspace/window highlighted, click dispatches `focusmonitor` + `workspace`/`focuswindow address:…`, arrows/Tab + Enter, Esc/outside closes and closes after selection. **Cheatsheet:** runs `hyprctl binds -j` when opened, formats modmask+key, groups by description prefix (Shell/Windows/Workspaces/Media/Utilities) with a fallback heuristic, filters by key/action/dispatcher, Esc closes. **Media:** `Mpris.players` selection (playing, then paused, then first); bar module shows art/title/artist/progress line and prev/play-pause/next; `MediaControls.qml` provides the 440×160 card component (the control-center card lands with CC in Phase 7 — MEDIA-4); position ticks 1 s while playing; empty state "No media". **Clipboard:** backend `cliphist` (D-28 candidate) with its default persistent database `~/.cache/cliphist/db`; `cliphist list` parsed as `id<TAB>preview` (up to 100, newest first), image entries (`[[ binary`/`image/`) decoded to cache PNGs per row for thumbnails, filter query, selecting runs `cliphist decode <id> \| wl-copy`, delete feeds the original list line to `cliphist delete` (stdin), Clear all runs `cliphist wipe` — Phase 6 HOW decision |
| D-117 Phase 6 dependencies and services | `shell.txt`: `quickshell` (again for self-containment), `upower` (battery via `Quickshell.Services.UPower`), `power-profiles-daemon` (installed/enabled now so BAR-11 can show the active profile; profile switching stays in Phase 7 CC and Phase 9 power work), `cliphist` + `wl-clipboard` (clipboard history), `playerctl` (hardware media keys), `libnotify` (notify-send feedback/checks). `shell.sh` enables and starts `upower.service` and `power-profiles-daemon.service` (when their units exist) and stows `quickshell` + `hypr` — Phase 6 HOW decision |
| D-118 Phase 6 verification plumbing | `verify-shell.sh`: packages/tools/services, stow links into the repo, shared token/widgets/QML structure and static QML/config properties for every requirement, plus live checks inside Hyprland (shell process, `qs -c shell ipc show` functions, IPC `state`, notification daemon ownership and no other daemon, one `quickshell-bar` layer surface per monitor, clipboard watchers, palette-file note); exits 1 when the live checks did not run and 1 on failures. `shell-checks.sh`: automated `evidence` section + guided observation sections `bar launcher notifications osd overview cheatsheet media clipboard fullscreen` with `--list` and section selection, writing a dated report. Reports go to `docs/reports/` — Phase 6 HOW decision |
| D-119 Media keysym and shell failure diagnostics (first device run) | Hyprland 0.57 rejected `XF86AudioPrevious` at `keybinds.lua:90` (`Unknown key: XF86AudioPrevious`, shown as a config-error notification at login); the XKB keysym is **`XF86AudioPrev`**. Fixed in `keybinds.lua`, corrected `docs/what/keybinds.md` and `docs/what/quickshell.md`, and `verify-shell.sh` checks the valid name and rejects `XF86AudioPrevious`. `shell-start.sh` writes the latest `quickshell -c shell` output to `~/.config/quickshell-state/shell.log` and prints its last 20 lines on each exit; `verify-shell.sh`/`shell-checks.sh` show that tail when the shell process is missing, since the first device reports showed a restart loop with no captured QML error — Phase 6 HOW decision |
| D-120 Shell QML load error: signal-like property name | Qt 6.12 `qmllint` flagged `BatteryProfile.qml`'s `property bool onBattery`: QML parses it as a handler for the existing `battery` property ("Cannot assign a value to a signal"), so the file fails to load. Renamed to `runningOnBattery`; `WifiButton.state` renamed `wifiState` (shadowed `QQuickItem.state`). `verify-shell.sh` rejects signal-like `onX` property declarations in `BatteryProfile.qml`. The `qmldir` files added on the same lead were analyzer noise (Quickshell synthesizes a `qmldir` per config directory) and were removed again in D-121 — Phase 6 HOW decision |
| D-121 QML imports stay inside the config directory | The captured `shell.log` from the 2026-12-29 02:25 device run showed the real load failure: `caused by @shell.qml[22:1]: Script qrc:/qs-blackhole unavailable` — Quickshell 0.3.2's `QsUrlInterceptor` blackholes any QML import that resolves outside the config directory (`~/.config/quickshell/shell` for `quickshell -c shell`). `import "../shared/Tokens.js"` and `import "../shared"` (and the greeter's `../shared/Tokens.js`) resolved to `qs:@/shared` and became `qrc:/qs-blackhole`. Fix: the shared token module and widgets moved **inside** the shell config root (`shell/shared/`, stowed to `~/.config/quickshell/shell/shared/`), shell QML imports `shared/Tokens.js` and `shared`, and `greeter.sh` deploys `shared/` into `/etc/xdg/quickshell/greeter/shared` (removing the stale `/etc/xdg/quickshell/shared`) where the greeter imports `shared/Tokens.js`. Hand-written `qmldir` files removed again (a real `qmldir` disables Quickshell's synthesis). `verify-shell.sh` checks that no import in either config root starts with `../`, that the shared module lives inside the shell root, and the import patterns; `verify-greeter.sh` checks the deployed copy and the absent stale directory. Same log: Quickshell warns it was built against Qt 6.12.0 while the system has Qt 6.12.1 ("likely to cause crashes, so the quickshell package must be rebuilt") — an Arch rebuild matter, noted by `verify-shell.sh` if present in `shell.log` — Phase 6 HOW decision |
| D-122 Read-only implicitHeight on Row (Tray) and stale deployed greeter | The 2026-12-29 02:38 `shell.log` showed the next load chain: `@shell.qml[101:9]: Type BarWindow unavailable` → `@BarWindow.qml[50:5]: Type Bar unavailable` → `@Bar.qml[78:17]: Type Tray unavailable` → `@Tray.qml[17:21]: Invalid property assignment: "implicitHeight" is a read-only property`. `Tray` is a `Row` (Positioner): Positioners compute `implicitWidth`/`implicitHeight` read-only, so `Tray.qml` now sets `height: Tokens.barHeight`. `verify-shell.sh` checks that no `Row`/`Column`/`Flow`/`Grid` block in shell, shared or greeter QML assigns `implicitWidth`/`implicitHeight`. The `verify-greeter.sh` report from the same session (commit `cced37a`) failed the deployed-copy checks because `greeter.sh` had not been re-run after D-121: the deployed `/etc/xdg/quickshell/greeter` still had the old `../shared/Tokens.js` imports and no `shared/` directory — it would have failed at the next login. `shell.sh` now warns when the deployed greeter is stale and prints `bash common/scripts/greeter.sh`; run `greeter.sh` before logging out — Phase 6 HOW decision |
| D-123 Esc closes bar panels, Lua focus dispatchers, cliphist delete closes stdin | The fifth device report (`shell-checks.txt`, 49 PASS / 3 FAIL) failed BAR-2, SHELL-2 and CLIP-2. (1) Hyprland 0.57 evaluates `dispatch <arg>` as Lua (`hl.dispatch(<arg>)`) in a Lua config (D-95), so `"workspace 2"`, `"focusmonitor NAME"` and `"focuswindow address:0x…"` fail there. `ShellState.qml` gained `focusMonitor`/`focusWorkspace`/`focusWindow`, which send `hl.dsp.focus({ … })` when `Hyprland.usingLua` (from `j/status` `configProvider`) and keep the old strings only for hyprlang; `HyprlandToplevel.address` is hex without `0x` while Hyprland's `address:` selector compares the exact `0x<hex>`, so the prefix is added. `WorkspaceStrip.qml` and `Overview.qml` use the helpers. (2) Panels had no Esc handler and `HyprlandFocusGrab` grabbed the keyboard, contradicting SHELL-2: the grab is removed (panels stay `WlrKeyboardFocus.None`, close on a fullscreen scrim click) and `keybinds.lua` binds `Escape` non-consumingly to `hl.dsp.global("quickshell:shell-close")`; `shell.qml` registers a `GlobalShortcut` (`appid: "quickshell"`, `name: "shell-close"`) calling `ShellState.closeAll()`. (3) `cliphist delete` reads stdin to EOF (`io.ReadAll`); a Quickshell `Process` with `stdinEnabled: true` never closes the write channel, so `Clipboard.qml` now sets `stdinEnabled = false` right after writing the entry line. `verify-shell.sh` checks all three (Lua dispatchers, `0x` prefix, no legacy dispatch strings or `HyprlandFocusGrab`, Escape global bind, clipboard stdin close) — Phase 6 HOW decision |
| D-124 MEDIA-1…4 deferred (no MPRIS player yet) | The full `shell-checks.sh` run at 12:20 reported 52 PASS / 0 FAIL / 0 SKIP, but the four media answers were given without a media player: no MPRIS-capable player is installed (media player "Later" in `apps.md`, Chrome in Phase 10). `MediaBar.qml` / `MediaControls.qml` exist and are statically checked, and the "No media" empty state works on the device, but MEDIA-1…3 were not exercised. Treated as skipped and deferred: verify MEDIA-1…4 end to end with the first MPRIS player on the Dell and record it in the Phase 11 final acceptance pass. Phase 6 closes with this single deferred verification — Phase 6 HOW decision |

## Config mapping (design system → shell, D-113/D-115)

| Token / requirement | Shell value |
| --- | --- |
| Palette | Built-in dark baseline (primary `#8FCFD9`, M3 roles + layers) and derived light set in `Tokens.js`; live palette from `~/.cache/quickshell/palette-{dark,light}.json` merged by `Theme.qml` (generator Phase 7) |
| Surface treatment | Bar/panel layer 0 (`colLayer0` at 0.90), nested cards/rows layer 1 (0.95), dialogs/selected layer 2; 1 px `colLayerNBorder`; scrim 50 %; content reads `Theme.c.*` only |
| Shape | Bar pill radius `full` (solid style 0), panels/cards `normal` 17, popups/history `large` 23, cards/dialogs `veryLarge` 30, rows/buttons/fields `small` 12, chips `verySmall` 8 |
| Typography | Google Sans Flex 19–23 px weight 550 titles; Google Sans Flex 10–16 px body 450; Google Sans Flex for clock/numbers/stats/combos; JetBrains Mono NF 10–16 px monospace/nerd glyphs; Readex Pro long-form reading; Space Grotesk expressive; Material Symbols Rounded 20/24 px icons (D-171) |
| Motion | Hover/active colour 200 ms, progress/knob 350 ms, OSD opacity 200 ms, launcher/overlay surfaces use the motion roles from `Tokens.js` |
| Sizes | Bar 40 px content + 5 px gap = 50 px zone; popup/history 410 px; OSD 180 px; launcher card 560 (search field max 360); overview card 1180×680; touch targets 44 px; media card 440×160 |
| States | Hover `mix(layer, on, 0.90)`, active `mix(layer, on, 0.80)`, border `outlineVariant` 40 %, focus ring 2 px primary |

## Procedure (on the installed system)

From the repo checkout, as your normal user, connected to the network:

1. Install the shell and re-login so the session autostart starts it:

   ```bash
   bash install.sh                          # Phase 2, 3, 4, 5, then Phase 6
   # or: bash common/scripts/shell.sh
   ```

   Installs `common/dependencies/shell.txt`, enables `upower.service` and `power-profiles-daemon.service`, stows `quickshell` and `hypr`, creates `~/.config/quickshell-state/` with `dnd`/`theme` defaults. Writes `docs/reports/<date>-shell.txt`. Then log out and back in (`hyprctl dispatch 'hl.dsp.exit()'`, log in through the greeter) so `shell-start.sh` and the cliphist watchers start. To start the shell in the current session without logging out: `bash ~/.config/hypr/scripts/shell-start.sh >/dev/null 2>&1 &`.

2. Inside the session (from `foot`, Super+Return), run the automated checks:

   ```bash
   cd ~/my-arch-linux
   bash common/scripts/verify-shell.sh
   # or: bash verify.sh  (Phases 1–6; run inside the session for the live shell checks)
   ```

   The static checks cover packages, tools, services, stow links, token module, shared widgets, every shell surface's static wiring and the Hyprland binds/scripts. Inside the session the live checks verify the shell process, IPC target/functions, notification daemon ownership, bar layer surfaces per monitor and the clipboard watchers. Output is saved to `docs/reports/<date>-verify-shell.txt`.

3. Run the interactive checks:

   ```bash
   bash common/scripts/shell-checks.sh
   # or only some sections, e.g.:
   bash common/scripts/shell-checks.sh evidence bar notifications
   ```

   `evidence` is automated; the other sections (`bar launcher notifications osd overview cheatsheet media clipboard fullscreen`) print observation steps and record p/f/s answers. Output is saved to `docs/reports/<date>-shell-checks.txt`.

4. Commit the reports, update the roadmap status and record the outcome below (any check fixes get the next decision ID).

## Recovery — if the shell misbehaves

The shell does not own tty1 (the greeter does) and the session stays usable without it. From a terminal in the session:

```bash
# close whatever overlay/panel is open
qs -c shell ipc call shell close
# check the shell state
qs -c shell ipc call shell state
# stop a misbehaving shell (the restart loop brings it back cleanly)
pkill -f 'quickshell -c shell'
# or stop the whole loop for this session, fix, redeploy:
pkill -f shell-start.sh
cd ~/my-arch-linux && bash common/scripts/shell.sh
```

If the session is unusable (no terminal reachable), switch VT with Ctrl+Alt+Fn+F2, log in as your normal user, stop the loop (`pkill -f shell-start.sh; pkill -f 'quickshell -c shell'`), fix/redeploy with `bash common/scripts/shell.sh`, or log out/in through the greeter to restart the session autostart. QML errors appear in the journal (`journalctl --user -f` or the quickshell stderr captured by `shell-start.sh`).

## Verification (Phase 6 exit criteria)

| Criterion | How it is verified |
| --- | --- |
| SHELL-1 shell starts with the Hyprland session and restarts on failure | `verify-shell.sh`: autostart hook, `shell-start.sh` restart loop, bash -n; live: `quickshell -c shell` process running. `shell-checks.sh evidence` |
| SHELL-2 popup behaviour (anchored, one at a time, Esc/outside/button, never steals focus except launcher) | `verify-shell.sh`: `ShellState.panel/overlay`, `togglePanel` closes on same button, `HyprlandFocusGrab`, click-outside, `WlrKeyboardFocus.None` on panels/popups, launcher focus; `shell-checks.sh bar/launcher`: observed |
| SHELL-3 one top bar per active monitor; workspace strip per monitor; popups on the clicked monitor | `verify-shell.sh`: `Variants { model: Quickshell.screens }`, per-monitor monitor binding, `panelScreen`; live: one `quickshell-bar` layer surface per monitor; `shell-checks.sh bar`: observed |
| SHELL-4 state live from the service | `verify-shell.sh`: Hyprland workspaces/toplevels, PipeWire default sink, UPower/PowerProfiles, `SystemTray.items`, polling timers (1 s stats, 5 s Wi-Fi/Bluetooth), MPRIS players/position; `shell-checks.sh bar/media/notifications`: observed live changes |
| SHELL-5 consistent look, readable at scale 1 | `verify-shell.sh`: shared `Tokens.js`/`Theme.qml`, no literal colours in shell components, token values; `shell-checks.sh bar/launcher/…`: appearance observed |
| BAR-1…6, 11…13 (bar style, workspaces, title, clock, cluster order, tray, stats, battery/profile, bell, CC button) | `verify-shell.sh`: floating/solid styles, exclusiveZone, workspace strip 10 pills + click dispatch, active title, clock format, BAR-4 order checker, SystemTray/display, Stats 1 s CPU/RAM/GPU, UPower/PowerProfiles, bell badge/DND, CC button; `shell-checks.sh bar` |
| BAR-14 bar hidden while fullscreen and returns (D-71) | `verify-shell.sh`: `hasFullscreen` visibility + exclusiveZone 0; `shell-checks.sh fullscreen` |
| LAUNCH-1…5 | `verify-shell.sh`: `DesktopEntries.applications`, fuzzy score, alphabetical sort, Up/Down/Enter, Esc, focus, `runInTerminal`/foot, icon fallback, Super+Space bind; `shell-checks.sh launcher` |
| NOTIF-1…6 | `verify-shell.sh`: `NotificationServer`, tracking/newest-first history, popup fields/close/action/timeout/critical/urgency, history time/dismiss/clear, DND, fullscreen suppression, no focus, Super+N bind; live: `org.freedesktop.Notifications` owned and no other daemon; `shell-checks.sh notifications` |
| OSD-1…3 | `verify-shell.sh`: bottom-centre layout, wpctl/brightnessctl queries, label/bar, 1500 ms timer, Overlay layer, no focus, 180 px, media-keys.sh + binds; `shell-checks.sh osd` |
| OV-1…4 | `verify-shell.sh`: `Hyprland.workspaces`, `ScreencopyView`, `ws.focused`, `focuswindow address:`, `ws.activate()`, Tab/Esc keys, close on select, Super+Tab bind; `shell-checks.sh overview` |
| CHEAT-1…3 | `verify-shell.sh`: `hyprctl binds -j` command, five categories, filter, Esc, Super+/ bind, category descriptions; `shell-checks.sh cheatsheet` |
| MEDIA-1…4 | `verify-shell.sh`: `Mpris.players`, title/artist/art/progress, `togglePlaying/next/previous`, live position, empty state, 440×160 card component, bar module, hardware keys + playerctl; `shell-checks.sh media` |
| CLIP-1…4 | `verify-shell.sh`: `cliphist list`/decode/wl-copy/delete/wipe, filter, text/image watchers, Super+V bind, persistence note; `shell-checks.sh clipboard` |
| DESIGN-2/D-27 shared token module + widgets (Phase 6 roadmap item) | `verify-shell.sh`: single `Tokens.js`, `Theme.qml` palette merge + dark default, widget list, greeter shared import/no local copy, no literal colours, tokens inside the config root and no `../` imports (D-121) |

## Outcome

**Implementation — 2026-12-29 (dev host, Zorin OS 18.2, not the Arch machine):**

- Added the shared `Tokens.js`, `Theme.qml` and widgets (`Icon`, `ShellButton`, `Card`, `Switch`, `Slider`, `ListRow`) and the full shell surface set (bar, launcher, notifications, OSD, overview, cheatsheet, media, clipboard, anchored panel shell) under `common/config/quickshell/.config/quickshell/shell/`; the shared module lives in `shell/shared/` inside the shell config root (D-121).
- The greeter imports `shared/Tokens.js`; `greeter.sh` deploys the shared directory into the greeter's config root (`/etc/xdg/quickshell/greeter/shared`, removing the stale `/etc/xdg/quickshell/shared`), `verify-greeter.sh` checks the copy (identical, world-readable, root-owned) and its token patterns.
- Hyprland: added the Phase 6 keybinds, category-prefixed descriptions, `media-keys.sh` OSD helper, `shell-start.sh` restart loop, cliphist autostart watchers.
- Added `common/dependencies/shell.txt`, `common/scripts/{shell,verify-shell,shell-checks}.sh`; wired into `install.sh` and `verify.sh`.
- **Checks run on the dev host (updated 2026-12-29 after D-123):** `bash -n` on `install.sh`, `verify.sh`, every `common/scripts/*.sh` and the two Hyprland scripts — pass; `Tokens.js` evaluated with Node — pass; Qt 6.12 `qmllint` (PySide6) over all shell/shared/greeter QML — no syntax errors; a Python checker mirroring Quickshell's scanner confirmed every QML/JS import in the simulated shell and greeter config roots resolves inside its root and exists; `verify-shell.sh` static sections run against a mock `$HOME` symlinked to the repo — **191 static PASS, 0 static FAIL** (11 failures are only the Arch-only packages/tools/service checks on this Zorin host). The shell QML itself still cannot be loaded with real Quickshell here and no hardware check ran.
- **Next on the Dell Latitude 5300:** `git pull` → `bash common/scripts/shell.sh` → log out/in through the greeter → `bash common/scripts/verify-shell.sh` (expect 0 FAIL, live checks included) → `bash common/scripts/shell-checks.sh` (walk all sections; fix any QML/runtime issues found, redeploy with `shell.sh`, record findings and decisions here) → commit the dated reports and close Phase 6 in the roadmap.
- Things to watch on the first device run: Quickshell 0.3.2 QML API details (`HyprlandFocusGrab`, `ScreencopyView` captureSource on `HyprlandToplevel.wayland`, `PopupWindow`/`PanelWindow` anchor behaviour, `NotificationServer` signal/fields, `PowerProfiles`/`UPowerDevice` enum names, `PwObjectTracker`); the bar's right cluster width against the 1920 px panel; `qs -c shell ipc call shell` syntax in the keybinds; `cliphist delete` stdin line format on the Arch package version.

**First device run — 2026-12-29 (Dell Latitude 5300, reports `2026-12-29-{shell,verify-shell,shell-checks}.txt`):**

- `shell.sh` installed the packages, enabled `upower`/`power-profiles-daemon`, stowed `quickshell` + `hypr` and created the state directory — PASS.
- `verify-shell.sh`: **187 PASS, 4 FAIL** — all static checks pass; the live checks failed because the shell process was not running (`quickshell shell process running`, IPC, `org.freedesktop.Notifications` owner, bar layer surfaces). `shell-checks.sh evidence` reports the same and shows a restart loop of dead quickshell instances. The cliphist watchers were running, so `autostart.lua` did execute.
- Hyprland reported a config error: `keybinds.lua:90: hl.bind: failed to create bind: Unknown key: XF86AudioPrevious`. Cause: the XKB keysym is `XF86AudioPrev`; fixed and recorded in **D-119**, with a `verify-shell.sh` regression check. `quickshell` still needs its own error output: `shell-start.sh` now logs it to `~/.config/quickshell-state/shell.log` (D-119), which `verify-shell.sh`/`shell-checks.sh` show when the shell is not running.
- **Second device report (2026-12-29 02:12, commit `1c6d588`):** 189 PASS / 4 FAIL — both new keysym checks pass, but the shell still is not running and no `shell.log` tail appeared (the session had not been restarted, so the old `shell-start.sh` loop without logging was still active). Static analysis with Qt 6.12 `qmllint` then found the shell load errors: the missing `shell/qmldir` for the `ShellState` singleton (fatal to `Connections { target: ShellState }` in `NotificationPopups`/`Osd`) and the signal-like `onBattery` property in `BatteryProfile` ("Cannot assign a value to a signal"). Both fixed (D-120) with `verify-shell.sh` regression checks. **Next:** `git pull` → `bash common/scripts/shell.sh` → **log out and back in** (so the new `shell-start.sh` runs and writes `shell.log`) → `bash common/scripts/verify-shell.sh` → `bash common/scripts/shell-checks.sh`; if the shell still fails, the captured log tail is now printed by the verify script.

**Third device report (2026-12-29 02:25, commit `2cb95e7`, `verify-shell.txt` + `shell.txt`):** 192 PASS / 4 FAIL, and the captured `~/.config/quickshell-state/shell.log` finally shows the failure:

```
WARN: Quickshell was built against Qt 6.12.0 but the system has updated to Qt 6.12.1 without rebuilding the package. ... the quickshell package must be rebuilt.
INFO: Launching config: "/home/david/.config/quickshell/shell/shell.qml"
ERROR: Failed to load configuration
ERROR:   caused by @shell.qml[22:1]: Script qrc:/qs-blackhole unavailable
```

- **Cause:** Quickshell 0.3.2's `QsUrlInterceptor` (`src/core/qsintercept.cpp`) replaces any QML import that resolves outside the config directory (`~/.config/quickshell/shell` for `quickshell -c shell`) with `qrc:/qs-blackhole`. Line 22 was `import "../shared/Tokens.js" as Tokens` (and line 21 `import "../shared"`), which resolved to `qs:@/shared` — outside the root — so the load aborted.
- **Fix (D-121):** the shared tokens and widgets moved inside the shell config root (`shell/shared/`), all shell QML imports `shared/Tokens.js` / `shared`; `greeter.sh` deploys the shared directory inside the greeter root (`/etc/xdg/quickshell/greeter/shared`) and cleans up the stale `/etc/xdg/quickshell/shared`; greeter QML imports `shared/Tokens.js`. Hand-written `qmldir` files removed (Quickshell synthesizes one per scanned directory; a real one disables synthesis). `verify-shell.sh` gained D-121 checks (no `../` imports in either config root; shared module inside the shell root; import patterns), `verify-greeter.sh` checks its deployed copy and the absent stale directory.
- **Qt mismatch:** the warning says the Arch `quickshell` package was built against Qt 6.12.0 while the system now has 6.12.1 and "must be rebuilt" (likely to cause crashes). It did not cause the config load failure, but it must be resolved by an Arch package rebuild (`pacman -Syu quickshell` once the repo rebuild lands; otherwise rebuild the package). `verify-shell.sh` now prints a note when `shell.log` contains that warning.
- **Next:** `git pull` → `bash common/scripts/greeter.sh` (re-deploy the greeter with `shared/` inside its root) → `bash common/scripts/shell.sh` (re-stow) → **log out and back in** → `bash common/scripts/verify-shell.sh` and `verify-greeter.sh` → if the shell starts, `bash common/scripts/shell-checks.sh`; if not, the verify script prints the new `shell.log` tail.

**Fourth device report (2026-12-29 02:38, commit `cced37a`, shell + verify-shell + verify-greeter):** 191 PASS / 4 FAIL, and the `shell.log` tail shows the next load chain:

```
ERROR: Failed to load configuration
ERROR:   caused by @shell.qml[101:9]: Type BarWindow unavailable
ERROR:   caused by @BarWindow.qml[50:5]: Type Bar unavailable
ERROR:   caused by @Bar.qml[78:17]: Type Tray unavailable
ERROR:   caused by @Tray.qml[17:21]: Invalid property assignment: "implicitHeight" is a read-only property
```

- **Cause:** `Tray` is a `Row`, and Positioners (`Row`/`Column`/`Flow`/`Grid`) compute `implicitWidth`/`implicitHeight` as read-only properties.
- **Fix (D-122):** `Tray.qml` sets `height: Tokens.barHeight` instead. A `verify-shell.sh` awk check now rejects `implicitWidth`/`implicitHeight` assigned directly inside a `Row`/`Column`/`Flow`/`Grid` block in shell, shared and greeter QML (the Tray line trips it; the fixed file does not).
- **Stale greeter deploy:** the same session's `verify-greeter.sh` report (commit `cced37a`) failed the deployed-config checks (`shared/Tokens.js` missing, deployed copy differs, greeter patterns not found): `greeter.sh` had not been re-run, so `/etc/xdg/quickshell/greeter` still imported `../shared/Tokens.js` and had no `shared/` directory — that would fail at the next login. `shell.sh` now warns when the deployed greeter is stale and prints the command. **Run `bash common/scripts/greeter.sh` before logging out** (it re-deploys the greeter + `shared/` and removes the stale `/etc/xdg/quickshell/shared`), then `verify-greeter.sh` must pass again.
- **Next:** `git pull` → `bash common/scripts/greeter.sh` → `bash common/scripts/shell.sh` → log out and back in → `bash common/scripts/verify-shell.sh` and `verify-greeter.sh` → then `shell-checks.sh`.

**Fifth device report (2026-12-29 02:58, commit `cf6de9f`, `verify-shell.txt` + `verify-greeter.txt` + `shell-checks.txt`):** the shell now loads and runs: `verify-shell.sh` **201 PASS / 0 FAIL** (live checks included), `verify-greeter.sh` **89 PASS / 0 FAIL**, `shell-checks.sh` **49 PASS / 3 FAIL**:

```
[FAIL] Workspace pills click-switch workspaces (BAR-2)
[FAIL] Anchored panels open from their button, only one at a time, close on Esc/outside/button without stealing keyboard focus (SHELL-2)
[FAIL] Individual delete and Clear all work (CLIP-2)
```

- **Cause 1 (BAR-2, and monitor/window focus in the overview):** Hyprland 0.57 evaluates `dispatch <arg>` as Lua (`return hl.dispatch(<arg>)`) when the config is Lua (D-95), so the hyprlang strings the shell sent (`"workspace 2"`, `"focusmonitor NAME"`, `"focuswindow address:0x…"`) are rejected there. Quickshell's own `HyprlandWorkspace::activate()` already switches on Hyprland's `configProvider`, but the shell's hand-written dispatches did not.
- **Cause 2 (SHELL-2):** the bar panels had no Esc handler at all, and `HyprlandFocusGrab` grabbed the keyboard for the open panel — the opposite of "never steals keyboard focus". Pressing Esc did not clear a grab either (Hyprland's `hyprland-focus-grab-v1` keeps the grab until released; a `WlrKeyboardFocus.None` layer surface cannot take keys itself).
- **Cause 3 (CLIP-2):** `cliphist delete` reads stdin to EOF (`io.ReadAll`) before parsing the ids, and a Quickshell `Process` with `stdinEnabled: true` keeps the write channel open — the process never saw EOF and never exited. "Clear all" (`cliphist wipe`) does not read stdin, which is why only individual delete failed.
- **Fix (D-123):** `ShellState.qml` gained `luaString`/`focusMonitor`/`focusWorkspace`/`focusWindow`: they send `hl.dsp.focus({ monitor = … })`, `{ workspace = … }` or `{ window = "address:0x…" }` when `Hyprland.usingLua` (read from `j/status` `configProvider == "lua"`) and fall back to the old strings otherwise; `HyprlandToplevel.address` is hex without `0x` while Hyprland's `address:` selector compares the exact `0x<hex>` string, so the prefix is added. `WorkspaceStrip.qml` and `Overview.qml` call these helpers. The focus grab is removed from `NotificationHistory.qml` and `PanelPlaceholder.qml` (both stay `WlrKeyboardFocus.None`; click-outside is the fullscreen scrim `MouseArea`), Esc closes through a global shortcut: `keybinds.lua` binds `Escape` to `hl.dsp.global("quickshell:shell-close")` with `non_consuming = true` (the key still reaches the focused app and Hyprland only consumes a bind that is not non-consuming), and `shell.qml` registers a `GlobalShortcut` (`appid: "quickshell"`, `name: "shell-close"`, `onPressed: ShellState.closeAll()`). `Clipboard.qml` closes stdin (`stdinEnabled = false`) right after writing the entry line. `verify-shell.sh` checks the Lua dispatchers and the `0x` prefix, forbids legacy dispatch strings outside `ShellState.qml` and forbids `HyprlandFocusGrab`, and checks the Escape global-shortcut bind (non-consuming), the `shell-close` shortcut and the clipboard stdin close — 13 new checks (191 static PASS on the dev host).
- **Next:** `git pull` → `bash common/scripts/shell.sh` (re-stow; run `greeter.sh` too if it warns the deploy is stale) → log out and back in (the new `Escape` bind and `GlobalShortcut` only exist after the config reload) → `bash common/scripts/verify-shell.sh` → `bash common/scripts/shell-checks.sh`; BAR-2, SHELL-2 and CLIP-2 must pass before Phase 6 can be closed. The Qt 6.12.1 "quickshell must be rebuilt" log warning is still expected until the Arch package rebuild lands.

**Sixth device run (2026-12-29 11:57–12:14, commit `cc15755`/`71b028b`, reports `2026-12-29-{shell,verify-shell,shell-checks,shell-checks-bar,shell-checks-clipboard-overview}.txt`):** the D-123 deploy is verified on the Dell.

- `shell.sh`: PASS — packages current, `upower` and `power-profiles-daemon` enabled + active, stow links in `$HOME` (including `shell/shared/Tokens.js` and `shell/shell.qml`) present.
- `verify-shell.sh`: **214 PASS / 0 FAIL** — all 13 new D-123 static checks pass and every live check passes (shell process, IPC, `org.freedesktop.Notifications` owner, one bar per monitor, both cliphist watchers). Notes: no palette JSON yet (Phase 7); the Qt 6.12.0 vs 6.12.1 build-mismatch note on the Arch `quickshell` package is still present (unrelated rebuild).
- `shell-checks.sh bar`: **5 PASS / 0 FAIL** — including **BAR-2** (workspace pills click-switch workspaces via `hl.dsp.focus({ workspace = … })`) and **SHELL-2** (anchored panels open from their button, only one at a time, close on Esc/outside/the button, and never steal keyboard focus via the non-consuming `Escape` bind + `GlobalShortcut`, with `HyprlandFocusGrab` removed).
- `shell-checks.sh clipboard overview`: **9 PASS / 0 FAIL** — including **CLIP-2** (individual delete works now that `Clipboard.qml` closes `cliphist delete`'s stdin) and all four overview checks OV-1…4 (`ShellState.focusWindow` with the `0x` prefix works on the device).
- The full run saved in `2026-12-29-shell-checks.txt` (12:03) stopped at the first bar prompt and was replaced by the section runs above; the complete 49 PASS / 3 FAIL run from 02:58 is kept in git at commit `96dd2b8`.
- **Still to re-run at the final commit:** the launcher, notifications, OSD, cheatsheet, media and fullscreen sections (all PASS on `cf6de9f`, before D-123; D-123 did change the notification-history / placeholder panel and added the global Escape bind). Done in the seventh run below.

**Seventh device run (2026-12-29 12:20, commit `2cdbe09`, report `2026-12-29-shell-checks.txt`):** the full interactive script was run again at the final commit (its code is identical to `cc15755`; only docs/reports changed in `2cdbe09`) and reported **52 PASS / 0 FAIL / 0 SKIP**:

```
evidence 11 PASS · bar 5 PASS · launcher 5 PASS · notifications 6 PASS · osd 5 PASS
overview 4 PASS · cheatsheet 3 PASS · media 4 PASS* · clipboard 5 PASS · fullscreen 4 PASS
```

- Everything that previously passed on `cf6de9f` (launcher, notifications, OSD, cheatsheet, fullscreen) still passes after the D-123 changes to the notification-history / placeholder panels and the global Escape bind, and the D-123 fixes (BAR-2, SHELL-2, CLIP-2) and the overview (OV-1…4) pass again in the same run.
- **\*MEDIA-1…4 were answered PASS but not actually exercised:** no MPRIS-capable player is installed on the machine yet (media player "Later" in `apps.md`; Chrome arrives in Phase 10), so there was nothing playing during the run. The media module exists (`MediaBar.qml`, `MediaControls.qml`), `verify-shell.sh` statically checks it, and the "No media" empty state is live; but title/artist/album art/progress, controls, hardware media keys and live updates are unverified. Per **D-124** they are treated as skipped and deferred to the first MPRIS player (Chrome or an ad-hoc player) and recorded in the Phase 11 final acceptance pass. Effective verified result of this run: **48 PASS, 4 deferred (MEDIA-1…4)**.
- **Phase 6 is done** (2026-12-29): SHELL-1…5, BAR-1…6/11…13, LAUNCH, NOTIF, OSD, OV, CHEAT and CLIP acceptance pass on the Dell; MEDIA-1…4 carry the single deferred verification above (D-124). Standing non-blocking note: the Arch `quickshell` package was built against Qt 6.12.0 while the system has 6.12.1 and a package rebuild is due.

## Dots-hyprland bar parity (D-170)

The group order below was changed by [D-309](#bar-group-order-d-309).

**Date:** 2026-12-30 — after Phase 9, before Phase 10. The bar was rebuilt to
match the dots-hyprland `ii` bar (user request: the setup looked nothing like
dots-hyprland; the top bar first, aspect by aspect).

### Aspect-by-aspect adoption

| Aspect | dots-hyprland `ii` | adopted in our bar |
| --- | --- | --- |
| Window | 40 px surface + 23 px `screenRounding`; hug (default) / float (5 px inset, radius 18, 1 px border) / plain | `BarWindow.qml`: `Tokens.barWindowHeight(ShellState.barStyle)` = 63 / 73 / 63 px, exclusive zone 40 / 45 / 40, `mask: Region` to the surface |
| Surface | `colLayer0`, hug bottom corners 23 px via `RoundCorner`, no border | `Bar.qml` + `RoundCorner.qml` (Shape), `colLayer0`; float = `colLayer0Border` |
| Layer colours | layer0 = mix(background, primary, 0.99); layer1/2 = solved overlays at 1 − contentTransparency (0.90); hover/active/border dots formulas; subtext = outline; on-layer1 = onSurfaceVariant | `Tokens.layersFor` + `solveOverlayColor`, `Theme.rebuild` passes background/content transparency; `colOnLayer1Inactive`, `colSecondaryContainerMuted/Hover/Active`, `colLayer1Base` added |
| Groups | three `BarGroup`s: 40 px tall, bg inset 4 (32 px), radius 12, `colLayer1`, padding 5, gap 4; sides 360 px | `BarGroup.qml`; left = `Stats` + `MediaBar`, middle = `WorkspaceStrip`, right = `Clock` + `UtilButtons` + `BatteryProfile` |
| Left | 29.5 px logo button (5 padding + 19.5 icon), left margin 23; two-line active window (12 px appId subtext, 15 px title onLayer0, spacing −4, indent 10, right margin 23) | `BarLogoButton.qml` (`auto_awesome`, opens the launcher), `ActiveWindow.qml` |
| Resources / media | network speed (D-347), then 20 px rings, 2 px line, 16 px filled icons `planner_review`/`memory`, 15 px number (weight 500, `tnum`), 12 px speed unit, gaps 4 / 10 (D-349), animated text widths (D-350); media ring with `pause`/`music_note` and centered `Title • Artist` | `RingProgress.qml`, `ResourceEntry.qml`, `Stats.qml` (RAM/CPU/network speed), `MediaBar.qml` |
| Workspaces | 10 × 26 px slots, 22 px primary active pill, merged occupied pill, 18 px colorized biggest-window app icon or 4.7 px dot, hover state layer, click / wheel / right-click overview | `WorkspaceStrip.qml` + `ShellState.focusWorkspaceRelative` |
| Clock / util buttons / battery | 17 px time • 15 px date (`ddd, dd/MM`) gap 4; 26 px circles with 17 px icons gap 4; 30 × 18 progress bar with 13 px cut-out text + bolt; hovering the battery shows the dots tooltip (time, rate, health — D-178) | `Clock.qml`, `UtilButtons.qml` (screenshot, record, dark/light, profile cycle — no OSK, D-50), `BatteryProfile.qml`, `BatteryTooltip.qml` |
| Right | indicator cluster circle (row + 10 high, + 20 wide, radius full, right margin 23; 19 px icons, gap 15: muted sink/source, XKB, notifications + 8 px dot / `notifications_paused`, network signal icons, Bluetooth); tray 20 px icons, gap 15, bullet separator | `IndicatorsButton.qml`, `XkbIndicator.qml`, `NetworkIndicator.qml`, `BluetoothIndicator.qml`, `Tray.qml` |
| Edges | hover scroll hints (14 px ×3), wheel = brightness (left) / volume (right), side clicks open the sidebars | `ScrollHint.qml`, `Bar.qml` wheel via `media-keys.sh`, left click = launcher, right click group = control center |

### Functional mapping

- Indicator cluster → control center (user choice “exact dots”); Wi-Fi, Bluetooth,
  audio, display and notification panels are reached from the new Networks /
  Devices / Audio / Displays / History buttons in `ControlCenter.qml`
  (`openPanelFromCenter`, same anchor, only one panel open — SHELL-2).
- Right group (clock/battery) click → control center; indicator cluster toggled
  state follows `ShellState.panel === "control"`.
- Hovering the battery indicator (not click; no click-to-show option, D-333) → `BatteryTooltip` overlay on the
  hovered bar's screen (`ShellState.batteryTooltipOpen`, D-178).
- Logo button → launcher (`ShellState.toggleOverlay("launcher")`).
- Util buttons → existing actions: `screenshot.sh region`, `toggleRecording`,
  `setDark`, PPD profile cycle.
- Removed the old separate bar components (`AudioButton`, `Bell`,
  `BluetoothButton`, `ControlCenterButton`, `DisplayButton`, `WifiButton`).

### Outcome and verification (Dell Latitude 5300, 2026-12-30)

- Live: shell loads clean with the new bar (`shell.log` no errors); hug (default),
  float and plain styles captured with `grim`; control center opens under the bar
  and shows the new panel entry buttons.
- `verify-shell.sh` **245 PASS / 0 FAIL** (`docs/reports/2026-12-30-verify-shell.txt`);
  `verify-power.sh` **71/0**; `verify-control-center.sh` **250/0**;
  `verify-hyprland.sh` 73/0; `qml-lint.sh --require-qt` **5/5** (0 errors, 485
  warnings — new baseline).
- `verify-greeter.sh` 82/2: deployed `shared/Tokens.js` copy is stale until
  `bash common/scripts/greeter.sh` is re-run, and the polkit rules dir is
  readable only after that run (needs sudo — user step).
- `shell-checks.sh bar` guided text updated to the dots bar (hug view, groups,
  workspaces, indicator cluster, control center entries, util buttons); the
  guided run is still to be done.

## Dots-hyprland font parity (D-171)

**Date:** 2026-12-30 — after the bar parity pass (D-170). The typography now
matches the dots-hyprland `ii` appearance defaults (`Config.qml`
`appearance.fonts`) and every non-package font is bundled in the repo.

### Families

| Role | Family | Where |
| --- | --- | --- |
| main / UI, title, numbers | Google Sans Flex | `Tokens.js` `fontMain`/`fontTitle`/`fontNumbers`; `hyprlock.conf` clock, date, user and input field; GTK `font-name` (`theme-apply.sh`, `hyprland.sh`); Qt `qt5ct`/`qt6ct` font |
| expressive | Space Grotesk | `Tokens.js` `fontExpressive` (kept from the old title role) |
| reading | Readex Pro | `Tokens.js` `fontReading` |
| monospace, nerd icons | JetBrains Mono NF | `Tokens.js` `fontMono`; package `ttf-jetbrains-mono-nerd` |
| material icons | Material Symbols Rounded | `Tokens.js` `fontIcon`; package `ttf-material-symbols-variable` |

### Bundled in the repo

`common/assets/fonts/` now holds the same files dots-hyprland downloads, with
pinned commits, `OFL.txt` and sha256 in its `README.md`:

- `GoogleSansFlex/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf`
  — `end-4/google-sans-flex` `251aa5ab…` (`sdata/subcmd-install/3.files.sh`
  `install_google_sans_flex` pulls the same file);
- `ReadexPro/ReadexPro[HEXP,wght].ttf` — `google/fonts` `edd5662b…`
  (`ofl/readexpro`);
- `SpaceGrotesk/SpaceGrotesk[wght].ttf` — unchanged.

`Rubik/` is removed (no longer a design-system family). `greeter.sh` sha256-checks
all three and installs them plus `OFL-<Family>.txt` into
`/usr/local/share/fonts/greeter/`, then runs `fc-cache -fs`; nothing is
downloaded on the machine. `ttf-twemoji` (AUR in the reference) is not added.
(D-185 later restores `Rubik/` as the legacy fallback and bundles Twemoji +
`75-twemoji.conf` — see "Typography families completion (D-185)" below.)

### Verification

`verify-greeter.sh`, `verify-shell.sh` and `verify-idle.sh` assert the new
families, the bundled asset list, the installed copies and the hyprlock/config
font names.

- Static: `bash -n` on the touched scripts; `qml-lint.sh --no-qt` 4/4 (0 failed).
- On the Dell Latitude 5300 (2026-12-30):
  `bash common/scripts/greeter.sh` installed `GoogleSansFlex` and `ReadexPro`,
  kept `SpaceGrotesk`, removed the retired `Rubik[wght].ttf` / `OFL-Rubik.txt`
  from `/usr/local/share/fonts/greeter/`, and `fc-list` now lists Google Sans
  Flex, Readex Pro, Space Grotesk, Material Symbols Rounded and JetBrainsMono
  Nerd Font (`docs/reports/2026-12-30-greeter.txt`).
- `verify-greeter.sh` **95 PASS / 0 FAIL**
  (`docs/reports/2026-12-30-verify-greeter.txt`), `verify-shell.sh`
  **251 PASS / 0 FAIL** (`docs/reports/2026-12-30-verify-shell.txt`),
  `verify-idle.sh` **95 PASS / 0 FAIL**
  (`docs/reports/2026-12-30-verify-idle.txt`).

## Typography families completion (D-185)

**Date:** 2026-12-30 — after the palette parity pass (D-184). The parity row for
typography was at 95 % because D-171 deliberately left out the AUR-only families
the reference still installs: `ttf-rubik-vf` (Rubik, legacy) and `ttf-twemoji`
(Twemoji colour emoji fallback).

- `common/assets/fonts/Rubik/`: `Rubik[wght].ttf`, `Rubik-Italic[wght].ttf`,
  `OFL.txt` (`googlefonts/rubik` `e337a5f6…`, same files as the AUR package).
- `common/assets/fonts/Twemoji/`: `Twemoji-17.0.2.ttf`,
  `75-twemoji.conf` (upstream fontconfig fallback), `LICENSE-GRAPHICS.txt`
  (CC-BY-4.0), `LICENSE-BUILD.txt` (Apache-2.0).
- `greeter.sh` sha256-checks and installs both families into
  `/usr/local/share/fonts/greeter/` with their licenses and installs
  `75-twemoji.conf` into `/etc/fonts/conf.d/` (the AUR package leaves that
  symlink to the user). The design-system roles stay as set by D-171: Rubik and
  Twemoji are fallbacks only.
- `verify-greeter.sh` checks the new assets, installed copies, licenses,
  fontconfig snippet, `fc-list` families, `fc-match emoji` → Twemoji, and the
  `Material Symbols` Rounded/Outlined/Sharp + `JetBrainsMono Nerd Font`
  packages. The comparison row is 100 %.
- Verification: `bash -n` on the touched scripts (static). On the Dell
  Latitude 5300 (2026-12-30 16:22, commit `c7fc5d4` +
  working tree): `bash common/scripts/greeter.sh` installed
  `Rubik[wght].ttf`, `Rubik-Italic[wght].ttf`, `Twemoji-17.0.2.ttf` into
  `/usr/local/share/fonts/greeter/` and `75-twemoji.conf` into
  `/etc/fonts/conf.d/`; `fc-list` now lists Rubik and Twemoji
  (`docs/reports/2026-12-30-greeter.txt`). `verify-greeter.sh`
  **109 PASS / 0 FAIL**, including the Rubik/Twemoji assets, installed
  copies, licenses, fontconfig snippet, `fc-list` families and
  `fc-match emoji` → `Twemoji` (`docs/reports/2026-12-30-verify-greeter.txt`).

## Bar regression fix (D-174)

**Date:** 2026-12-30 — reported right after the control-center parity / blur
work (D-172, D-173).

Two bar bugs were visible: a blurred band across the whole width below the bar
and a rounded corner shape sticking out below the bar.

1. **Corner orientation.** The `RoundCorner` decorators in the 23 px strip
   below the bar surface (`Bar.qml`) used `Corner.BottomLeft` /
   `Corner.BottomRight`. That rotates the quarter-circle complement 180° and
   draws the rounded blob below the bar; dots-hyprland `Bar.qml`
   (`RoundDecorators`) uses `TopLeft` / `TopRight` for the decorators under a
   top bar, so the strip's own top corners complete the bar's bottom corners.
   Fixed to `TopLeft` / `TopRight`.
2. **Bar layer blur.** The bar layer window is 63 px tall — the 40 px surface
   plus the 23 px transparent corner strip (`Tokens.barWindowHeight`, D-170).
   The `quickshell-bar` layer rule used a plain `blur = true`, so Hyprland
   blurred the whole 63 px window, including the transparent strip: a blurred
   23 px band under the bar. The bar rule now sets `ignore_alpha = 0.5` like the
   sidebar and dock (D-173); `colLayer0` is alpha ≥ 0.78 even at maximum auto
   background transparency, so the surface and corner decorators are still
   frosted while the transparent strip is left alone.

`verify-shell.sh` asserts the `TopLeft` / `TopRight` decorators and rejects
`BottomLeft` / `BottomRight` in `Bar.qml`; `verify-hyprland.sh` asserts
`ignore_alpha = 0.5` on the bar rule and the generic guard now covers
`quickshell-bar`. Verified live on the Dell Latitude 5300: bottom corners round
inward with the wallpaper visible and no band below — `verify-shell.sh`
**254/0**, `verify-hyprland.sh` **79/0**, `verify-control-center.sh`
**260/0**.

## Workspace app icons (D-179)

**Date:** 2026-12-30 — the workspace slots in the top bar showed dots instead of
app icons.

**Cause.** `WorkspaceStrip.qml` passed the raw Hyprland app id straight to
`Quickshell.iconPath(appId)`. That only succeeds when the id happens to equal an
icon-theme name, so `com.microsoft.VSCode`, `org.telegram.desktop`,
`footclient`, `steam_app_N` etc. all resolved to an empty path and fell back to
the dot. The slot also chose the activated (else first) window, not the largest
like dots-hyprland (`HyprlandData.biggestWindowForWorkspace`).

**Fix.** `shell/shared/AppIcons.qml` is a Quickshell singleton (declared in
`shared/qmldir`) porting dots `AppSearch.guessIcon`, layers in order:

1. desktop entry by id, with or without the `.desktop` suffix;
2. literal substitutions (`Code`, `code-url-handler`, `footclient`,
   `pavucontrol-qt`, `gnome-tweaks`, `wps`/`wpsoffice`) and regex substitutions
   (`steam_app_N` → `steam_icon_N`, `Minecraft*` → `minecraft`, `*polkit*` and
   `gcr.prompter` → `system-lock-screen`);
3. icon-theme variants: raw, lowercase, reverse-domain tail, spaces or
   underscores to dashes — each checked with `iconExists()`;
4. the closest installed desktop entry by normalized id, name, icon or
   StartupWMClass (a small normalized substring/equality match standing in for
   dots' fuzzysort pass);
5. `DesktopEntries.heuristicLookup()`;
6. `application-x-executable`.

`iconExists()` uses `Quickshell.iconPath(name, true)` and rejects
`image-missing`, so a guessed name never renders as a missing icon.

`WorkspaceStrip.qml` now picks the biggest window by client area from each
toplevel's Hyprland IPC object (`lastIpcObject.size[0] * size[1]`, the same
comparison as dots), reads the class from that IPC object (`class`, then the
Wayland app id) and resolves it through `AppIcons.guessIcon` in `appIconFor`.

**Checks.** `verify-shell.sh` asserts the AppIcons file/stow symlink, the qmldir
declaration, the desktop-entry lookup and substitution rules, the icon-theme
check, the area-based window pick and the `AppIcons.guessIcon` call in
`WorkspaceStrip.qml`; `shell-checks.sh` bar text and ask result mention real
app icons.

**Verified on the Dell Latitude 5300 (2026-12-30).** Shell reload clean; bar
screenshots show the VS Code icon on workspace 1 (`com.microsoft.VSCode` →
reverse-domain tail `vscode`) and the foot icon on workspace 2;
`qml-lint.sh --require-qt` 5/5 (0 errors, 527 warnings unchanged);
`verify-shell.sh` **278 PASS / 0 FAIL** (`docs/reports/2026-12-30-verify-shell.txt`).

## Session screen (D-181)

**Date:** 2026-12-30 — dots-hyprland session menu parity (SESS-1).

**What.** A full-screen session screen (`shell/SessionMenu.qml`) is now a
shell overlay opened with **Ctrl + Alt + Delete**
(`hl.bind("CTRL + ALT + Delete", hl.dsp.exec_cmd(shell .. " toggle session"))`
in `keybinds.lua`) or `qs -c shell ipc call shell toggle session`.

- **Layout (dots `SessionScreen.qml` / `SessionActionButton.qml`):**
  full-screen overlay-layer surface on the active monitor
  (`WlrLayershell.namespace: "quickshell-session"`, `WlrLayer.Overlay`,
  exclusive keyboard focus while open), layer-0 background at 95 % dark / 88 %
  light alpha (dots `transparentize(background, 0.05 / 0.12)`); centred
  "Session" title (22 px title font/weight) and the arrow-key hint; a
  4-column grid of 120 px action tiles with 15 px gaps and 45 px Material
  symbols in dots order — Lock, Sleep, Logout, Task Manager, Hibernate,
  Shutdown, Reboot, Reboot to firmware. A tile is a 30 px radius
  `colSecondaryContainer` square with a `colOnLayer0` symbol; focused or
  hovered it animates to a circle in `colPrimary` with a `colOnPrimary`
  symbol. The focused or hovered action's name is the tooltip-styled subtitle
  pill below the grid; arrow keys move the focus (no row wrap), Enter/Space or
  a click runs the action, Esc or clicking anywhere closes the overlay; the
  overlay also closes when the screen locks.
- **Actions** use `Quickshell.execDetached` like the control-center session
  card (D-165): Lock → `loginctl lock-session` (same path as Super+L →
  hypridle `lock.sh` → in-shell lock, IDLE-3/D-180), Sleep →
  `systemctl suspend`, Logout → `hl.dsp.exit()` (Lua) / `exit`, Shutdown →
  `systemctl poweroff`, Reboot → `systemctl reboot`, Reboot to firmware →
  `systemctl reboot --firmware-setup`, Hibernate → `systemctl hibernate ||
  loginctl hibernate`.
- **Task Manager = `btop` in `foot`** (`foot -e btop`; added to
  `common/dependencies/shell.txt`, recorded in `apps.md`): dots opens
  `plasma-systemmonitor`, which would pull the KDE stack into the minimal app
  set.
- **Hibernate is gated:** the tile is shown only when `/sys/power/state`
  contains `disk` and `/proc/swaps` lists a non-zram swap. The Dell uses zram
  only (D-32), so the tile is hidden there; on any machine with a real swap it
  appears in dots' position (second row, first tile).
- **Session warnings** (dots `SessionWarnings`): on open the screen probes
  `pidof pacman yay paru || test -e /var/lib/pacman/db.lck` and
  `pidof curl wget aria2c yt-dlp || ls ~/Downloads | grep -E '\.crdownload$|\.part$'`
  and shows "Your package manager is running" / "There might be a download in
  progress. Check your Downloads folder." as error-container pills below the
  subtitle.
- **Not ported:** dots' wlogout fallback config — the hyprlock fallback
  (D-180) and the shell restart loop (D-114) already cover a dead shell.
- **Entry points and confirmation (D-182, dots parity):** Ctrl+Alt+Delete is
  bound to the dots global shortcut `hl.dsp.global("quickshell:sessionToggle")`
  (`shell.qml` registers `sessionToggle`, `sessionOpen` and `sessionClose` in
  appid `quickshell`; only toggle is bound by default, like dots). The shell
  IPC (`shell toggle session`, `shell open session`, `shell close`) stays, and
  the control center's power circle button now calls
  `ShellState.toggleOverlay("session")` — the dots `SidebarRightContent`
  behaviour. The control-center session card (CC-6) is **removed** along with
  its `sessionOpen` / `pendingAction` / `askAction` / `confirmQuestion` /
  `runAction` / `ActionButton` code and the unused `controlCardPad` /
  `controlSessionButtonHeight` / `controlSessionConfirmPad` tokens; session
  actions live only in the session screen. The D-41 confirmation is kept and
  moved into the session screen (look and tokens since D-335, see below):
  Logout, Shutdown, Reboot and Reboot to firmware ask first (Lock, Sleep, Task
  Manager and Hibernate act immediately). Focus starts on
  Cancel; Left/Right/Tab switch, Enter/Space activates, Esc or a click outside
  the card cancels back to the grid, and the tiles ignore keys/clicks while
  the dialog is open.

**Tokens.** `shared/Tokens.js`: `sessionOverlayAlphaDark 0.95`,
`sessionOverlayAlphaLight 0.88`, `sessionActionSize 120`,
`sessionActionIconSize 45`, `sessionGridColumns 4`, `sessionGap 15`,
`sessionSubtitlePad 10`, `sessionSubtitlePadX 15`, `sessionWarningGap 10`.

**Checks.** `verify-shell.sh` adds the `SessionMenu.qml` stow link, the shell
root instantiation, 24 session-screen checks (overlay state, layer/namespace,
exclusive keyboard focus, overlay alpha tokens, 4-column 120 px grid, every
action, detached spawning, hibernate gating, warning probes, keyboard / Esc /
outside-click / lock closing, IPC toggle, keybind, tokens) and the `btop` tool
check; `shell-checks.sh` gains a guided `session` section (section list, usage
and `--list` updated); the keybind presence list adds
`Ctrl+Alt+Delete -> quickshell:sessionToggle`.

**D-182 checks.** `verify-shell.sh` adds 16 more session-screen checks (the
`sessionToggle` / `sessionOpen` / `sessionClose` global shortcuts, the dots
`hl.dsp.global("quickshell:sessionToggle")` bind, the control-center power
button and the absent card, `needsConfirmation` / `confirmQuestion`, the
`colSurfaceContainerHigh` / `colScrim50` dialog, the `colLayer3Hover` /
`colLayer3Active` DialogButton states, Cancel-first focus, Esc cancelling the
dialog and the 350 px / 36 px dialog tokens); `verify-control-center.sh`
replaces its five CC-6 action checks with the power-button entry point and a
no-card guard; `shell-checks.sh` (`session`) and `control-center-checks.sh`
(`cc`) guided texts cover the confirmation dialog and the removed card.

**Verified on the Dell Latitude 5300 (2026-12-30, D-181 and D-182).** `bash -n`
on the touched scripts; `qml-lint.sh --require-qt` 5/5 (qmllint 0 errors in 68
files, 575 warnings); `hyprctl reload` applied the Ctrl+Alt+Delete bind with no
config errors; shell restart clean (Configuration Loaded, no SessionMenu
warnings); `qs -c shell ipc call shell toggle session` mapped a 1920×1080
`quickshell-session` overlay surface (`overlay=session`); the user then ran
`bash common/scripts/shell.sh` (installed `btop` 1.4.8, restowed, report
`docs/reports/2026-12-30-shell.txt`), `bash common/scripts/shell-checks.sh
session` (**5 PASS / 0 FAIL / 0 SKIP**,
`docs/reports/2026-12-30-shell-checks-session.txt`) and
`bash common/scripts/verify-shell.sh`. D-182 live probes: the three global
shortcuts via `hyprctl dispatch 'hl.dsp.global("quickshell:sessionToggle")'`
(open / `sessionToggle` close / `sessionOpen` / `sessionClose` — all flipped
`overlay=` as expected); the confirmation dialog was rendered and checked from
a screenshot (temporary `pendingAction = "logout"` on open, reverted — the
`Log out` title, `Log out of the session?` paragraph, the focused `Cancel`
pill on the left and `Log out` on the right on the surface card over the
scrimmed grid). Final reports: `verify-shell.sh` **321 PASS / 0 FAIL**
(`docs/reports/2026-12-30-verify-shell.txt`), `verify-control-center.sh` **270
PASS / 0 FAIL** (`docs/reports/2026-12-30-verify-control-center.txt`),
`verify-hyprland.sh` **79 PASS / 0 FAIL**
(`docs/reports/2026-12-30-verify-hyprland.txt`) and `qml-lint.sh --require-qt`
5/5 (`docs/reports/2026-12-30-qml-lint.txt`), and `verify-idle.sh` **157 PASS
/ 0 FAIL** (`docs/reports/2026-12-30-verify-idle.txt` — its IDLE-3 / D-165
checks now point at `SessionMenu.qml` and the control center power button).
The guided `bash common/scripts/shell-checks.sh session` re-run at the machine
(2026-12-30 15:41, commit `9e4398a`, report
`docs/reports/2026-12-30-shell-checks-session.txt`, overwritten in place) gave
**6 PASS / 0 FAIL / 0 SKIP** — the D-182 confirmation item (Log out / Shut
down / Reboot / Reboot to firmware ask first in the dots-style dialog, Cancel
focused, Left/Right switch, Esc/outside cancels to the grid) PASS, plus the
five earlier items (Ctrl+Alt+Delete / power button opens the grid, arrow-key
navigation, Lock/Sleep/Task Manager with Hibernate hidden, Esc/close,
package-manager/download warnings). The `control-center-checks.sh cc` run
(15:42) failed its power-profile item (CC-2) — a D-178 regression, fixed in
D-183 (see [07-control-center.md](07-control-center.md#power-profile-chips-regression-d-183));
the confirming re-run at 15:48 gave **7 PASS / 0 FAIL / 0 SKIP** (CC-2 PASS).

## Bundled icon set (D-186)

**Date:** 2026-12-30 — user request: make the "Icon set" parity row close to /
at 100% and bundle the icons in the repo. The row was at 55% (Material Symbols
Rounded only, no bundled SVG pack or distro logos).

- **Assets.** `common/config/quickshell/.config/quickshell/shell/assets/icons/`
  is a verbatim copy of the dots-hyprland reference set (inside the stow
  package, so `Quickshell.shellPath` finds it inside the config root — D-121):
  `fluent/` with 232 SVG entries (230 files + 2 symlinks; Microsoft Fluent UI
  System Icons, MIT) and 25 `*-symbolic.svg` distro/brand logos (23 files + 2
  symlinks: Arch, CachyOS, Debian, EndeavourOS, Fedora, Flatpak, Gentoo, Linux,
  Manjaro, NixOS, Ubuntu/Nyarch, GitHub, Microsoft, Cloudflare DNS,
  OpenAI/Gemini/spark, DeepSeek, Mistral, Ollama, OpenRouter). `README.md`
  records provenance and `LICENSE-Fluent-MIT.txt` carries the MIT text; the
  CC BY 4.0 notice for the `start-here`/`system-search`/`task-view` derivatives
  stays in `fluent/README.md` as upstream.
- **`shared/Icons.qml`** (singleton, declared in `shared/qmldir`): resolves
  names under `assets/icons`, reads `/etc/os-release` for the distro logo with
  the dots `SystemInfo.distroIcon` map (arch → `arch-symbolic`), turns
  `ShellSettings.topLeftIcon` into an icon name like dots
  `Config.options.bar.topLeftIcon` (`distro` → detected logo, `spark` →
  `spark-symbolic`), and ports dots `WIcons.fluentFromMaterial` /
  `guessIconForName`.
- **`shared/BundledIcon.qml`**: renders a bundled SVG with `Image` and
  tints it to `color` through `QtQuick.Effects` `MultiEffect` (`colorization:
  1`). The first attempt copied dots `Colorizer`'s
  `brightness: 1 - color.hslLightness`; with the dark `#000000`/`#212121` SVGs
  the logo rendered nearly black (screenshot check), so `brightness: 1` lifts
  the luminance uniformly and colorization paints the exact requested tint.
  A `fallback` name renders when the file is missing: the source is set
  imperatively from the `Image.status` (`Error`) handler — a declarative
  binding through the fallback triggered a binding loop on the error path — and
  refreshes when `Icons.distroIcon` arrives from `/etc/os-release` after the
  first failed load.
- **Bar logo + setting.** `BarLogoButton.qml` shows `BundledIcon` with
  `Icons.logoName(ShellSettings.topLeftIcon)` instead of the fixed
  `auto_awesome` glyph; `ShellSettings` persists `topLeftIcon` (default
  `distro`) with a `setTopLeftIcon` setter, and Settings → Shell & Hyprland
  has a "Top-left icon" text field with Apply. No new package:
  `QtQuick.Effects` ships with `qt6-declarative`, already pulled by
  `quickshell` (`common/dependencies/shell.txt` comment updated).

**Checks.** `verify-shell.sh` adds 24 D-186 checks: the asset dirs/counts
(≥ 232 fluent SVGs), the distro/brand logo list, the attribution files, the
`Icons`/`BundledIcon` files, qmldir declarations, the distro map, the
`topLeftIcon` forms, the logo button call and absence of `auto_awesome`, the
`topLeftIcon` persistence in `ShellSettings` and the Settings UI, plus four new
stow links (Icons, BundledIcon, `arch-symbolic.svg`, `fluent/settings.svg`).

**Verified on the Dell Latitude 5300 (2026-12-30, working tree on top of
`c7fc5d4`).** `bash -n common/scripts/verify-shell.sh`; `qml-lint.sh
--require-qt` 5/5 (qmllint 0 errors in 70 files, 599 warnings;
`docs/reports/2026-12-30-qml-lint.txt`); `stow --restow --target=$HOME
--dir=common/config quickshell hypr` (the `shell.sh` stow step — `shell.sh`
itself was not re-run because its `pacman -Syu --needed` step needs sudo and
no package list changed; it stays idempotent for the next run); shell restart
clean (`Configuration Loaded`, no scene warnings; the old
`~/.config/quickshell-state/shell.log` Media Controls null-player warnings are
pre-existing from a player closing and not from this change). Live: the bar
left button renders the white Arch logo (`Icons.distroIcon` →
`arch-symbolic`), `topLeftIcon: "spark"` in settings.json flips it to the
spark logo and reverting to `distro` restores Arch; an invalid name
(`doesnotexist`) falls back to the distro logo (Tux first, then Arch once
`/etc/os-release` loads); the Settings overlay shows the "Top-left icon" row
(default `distro`). `verify-shell.sh` **343 PASS / 0 FAIL**
(`docs/reports/2026-12-30-verify-shell.txt`) and `verify-control-center.sh` **305
PASS / 0 FAIL** (`docs/reports/2026-12-30-verify-control-center.txt`, since
Settings/ShellSettings changed). Comparison rows: Icon set
**100%**, Logo / left button **90%** (configurable icon done; the click opens
the launcher, not a left sidebar).

## Shared widget library (D-219)

- **Source of the port:** `dots-hyprland/dots/.config/quickshell/ii/modules/common/widgets` (119 QML widgets + `widgetCanvas/`). Every widget now has an own-code counterpart in `common/config/quickshell/.config/quickshell/shell/shared/` (D-17 — no dots code copied), styled only through `Theme.c.*` and `Tokens.*`, declared in `shared/qmldir` (D-144) and checked by `common/scripts/qml-lint.sh` and `verify-shell.sh`. There are 143 QML components in `shared/` after the port.
- **Tokens:** `Tokens.js` gained the dots layer-4 aliases (`colLayer4`/hover/active/border/on) and `colBackgroundSurfaceContainer*` used by `StyledRectangle`/`NotificationActionButton`/`NotificationGroup`; `Theme.c` exposes them live.
- **Material shapes:** `shared/MaterialShapes.js` draws the Material shape presets (circle/square/slanted/arch/fan/arrow/semi-circle/oval/pill/triangle/diamond/clam-shell/pentagon/gem/sunny/very-sunny/cookie 4/6/7/9/12/ghostish/clover 4/8/burst/soft-burst/boom/soft-boom/flower/puffy/puffy-diamond/pixel circle/pixel triangle/bun/heart) on Canvas with rounded polygon corners — approximate geometry because dots' `rounded-polygon-qmljs` submodule is not vendored (same approach as the earlier `BackgroundShapes.js`, now removed).
- **Notifications:** dots' `NotificationGroup`/`Item`/`ListView` expect the dots `Notifications` service; ours take `ShellState.history` entry lists and emit `dismissRequested(entry)`/`invokeRequested(entry)` signals, wired to `ShellState.dismissEntry`/`invokeEntry` in the control center and history panel.
- **Moved root widgets:** `RoundCorner.qml`, `FadeLoader.qml`, `ShapeCookie.qml`, `ShapeSineCookie.qml`, `RingProgress.qml` and `BackgroundShapes.js` were removed from the shell root; callers use `shared/RoundCorner`, `shared/FadeLoader`, `shared/MaterialCookie`, `shared/SineCookie` and `shared/ClippedFilledCircularProgress`.
- **Same widget usage as dots:** settings (`ContentPage`, `ContentSection`/`ContentSubsection` via the Config* wrappers, `NavigationRail`, `NavigationRailButton`, `NavigationRailExpandButton`, `NavigationRailTabArray`, `FloatingActionButton`, the compact `LightDarkButton` tiles (dots QuickConfig `SmallLightDarkPreferenceButton` — the shared `LightDarkPreferenceButton` is kept for dots' `welcome.qml`), `StyledSlider` via ConfigSlider, `SelectionGroupButton` via ConfigSelectionArray), ContentPage with `forceWidth: true` like every dots settings page (keeps the 600 px column from being widened by a wrapping `Flow`), control center (`NotificationListView`, `PagePlaceholder`, `StyledRectangularShadow`), notification history (`NotificationListView`), notification popups (`NotificationAppIcon`, `RippleButton`), session screen (`WindowDialog` + `WindowDialogTitle`/`Paragraph`/`ButtonRow`, `DialogButton`), left sidebar and lock screen (`Toolbar`/`ToolbarTabBar`/`ToolbarTabButton`/`ToolbarButton`), calendar (`CalendarView`), OSD/media (`StyledProgressBar`), lock dots (`MaterialShape`), bar rings (`ClippedFilledCircularProgress`), translator (`SelectionDialog`), clipboard (`CliphistImage`), cookie clock (`MaterialCookie`/`SineCookie`).
- **Verification:** `bash common/scripts/qml-lint.sh` — built-in checks 4/4, qmllint 0 errors in 267 files (report in `docs/reports/2026-12-31-qml-lint.txt`); `verify-shell.sh` checks the library completeness (>= 140 components), the qmldir listing, the removed root duplicates and the dots-style usage in each surface.
- **Pixel/metric parity pass (follow-up to D-219):** the first ported settings window looked wrong in three ways, each traced against dots-hyprland:
  - `settings.qml` and `shell.qml` were missing dots' `//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic` (plus `QS_NO_RELOAD_POPUP=1` and `QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000`), so Qt Quick Controls ran under the Fusion style (Button padding 4, Slider implicit height 13) instead of Basic (Button padding 6 / horizontalPadding 8, TabButton padding 6, Slider padding 6) which the D-192/D-198 metric tokens assume. The pragmas are now at the top of both files, like dots.
  - `SelectionGroupButton` computed its icon/label spacing as `4 * buttonText.length` instead of `4 * (buttonText.length > 0)`, so chips with the longest label padded their content; the spacing is now boolean — the "Bar position" / "When not fullscreen" chips hug their content.
  - `NavigationRailButton` now mirrors dots' expanded state: the active `itemBackground` anchors to `buttonContent` top/left/bottom (full 56 px highlight) and the label moves beside the icon; `NavigationRailTabArray` binds the pill directly to the active button's `visualWidth`/`baseSize` instead of polling a function.
  - An audit of the settings widgets against dots also removed the `padding: 0` overrides on `RippleButton`/`GroupButton` (inherit Basic padding like dots), restored `GroupButton` pressed radius to `radiusSmall` (12), dropped the extra `implicitHeight` on icon-only `SelectionGroupButton`/`OptionalMaterialSymbol` icons, added `NoticeBox.implicitWidth`, made `SecondaryTabButton`'s `Layout.rightMargin: 5` unconditional and kept `NavigationRailTabArray`'s pill margin animated with a `Behavior`. `ConfigSlider`'s 48 px settings row stays a deliberate divergence (D-192 token; dots uses 45 px).

## Animation curve tokens (D-220)

- **Symptom:** the Settings left rail's option click effect (pill slide, press
  colour) animated linearly instead of dots-hyprland's expressive overshoot.
- **Cause:** the curve constants in `shell/shared/Tokens.js` were 4-value
  arrays (`[0.42, 1.67, 0.21, 0.90]`). Qt's `Easing.BezierSpline` expects the
  full point list ending in the endpoint pair `(1, 1)`; with 4 values Qt falls
  back to linear without a warning (checked with a QML probe: 4 values tracks
  `t` linearly, 6 values reproduces dots' overshoot). That affected every
  widget animation using `Tokens.curve*` (rail pill 350 ms, rail button
  pressed/hover colour and icon fill 200 ms, tooltips, list rows, …). The
  Settings page transition (`pageSwitchAnim`) additionally had no easing set.
- **Fix:** each `curve*` token now mirrors the dots
  `Appearance.animationCurves` value list (trailing `1, 1`, the emphasized
  family `curveEmphasized`/`FirstHalf`/`LastHalf` and `curveStandardAccel`
  added). `settings.qml` fades the page out with `curveEmphasizedFirstHalf` and
  fades/slides in with `curveEmphasizedLastHalf`, like dots `settings.qml`.
- **Checks:** `verify-shell.sh` asserts the curve token shape (>= 6 values, the
  expressive endpoint and the emphasized half curves); `verify-control-center.sh`
  asserts the page-transition easings.

## App launcher (D-221)

- **Request and scope:** "Make our app launcher same as dots-hyprland". The
  user chose the dots `ii` launcher (overview SearchWidget/SearchBar/SearchItem)
  over the waffle StartMenu, as a standalone Super+Space overlay (not embedded
  in our Overview.qml), and keeping LAUNCH-3's alphabetical app list on an empty
  query (dots hides results until typing; changed LAUNCH-3 was rejected).
- **Reference files:** `dots/.config/quickshell/ii/modules/ii/overview/
  SearchWidget.qml`, `SearchBar.qml`, `SearchItem.qml`,
  `modules/common/models/LauncherSearchResult.qml`,
  `services/LauncherSearch.qml`, `services/AppSearch.qml`,
  `services/Cliphist.qml`, `services/Emojis.qml`.
- **Port (`shell/Launcher.qml`):** own-code rewrite of the overlay and result
  model. Removed: scrim, centred card, search `Rectangle`/`TextInput`, old
  two-line result delegate and "No results" text. Added: transparent click-outside
  layer, floating `searchWidget` (elevation shadow, surface container pill,
  radius `searchBar.height / 2 + 4`, animated height, `OpacityMask` clip),
  `searchBar` `RowLayout` (prefix shape badge, `ToolbarTextField`, Google Lens
  `IconToolbarButton` + `StyledToolTip`, separator) and `appResults` `ListView`
  with a dots-style `RippleButton` row delegate (icon Loader, type label,
  copied checkmark, link favicons, highlighted name, clipboard image preview,
  verb hint, action buttons + tooltips). `LauncherSearchResult`-shaped entry
  builders (`appEntry` with desktop `actions`, `clipboardEntry` `#id` with
  Copy/Delete, `emojiEntry`, `mathEntry`, `commandEntry`, `webEntry`,
  `actionEntry`) replace the old `kind` switch; `activate(entry)` closes then
  runs `entry.execute`. Clipboard delete reuses the D-123 stdin-to-EOF
  `cliphist delete` pattern and refreshes the list.
- **Tokens (`shell/shared/Tokens.js`):** `launcherResultsLimit` 15,
  `launcherResultsMaxHeight` 600, `launcherResultsMargin` 10,
  `launcherResultSpacing` 2, `launcherItemHorizontalMargin` 10,
  `launcherItemPadH` 10, `launcherItemPadV` 6, `launcherItemGap` 10,
  `launcherSystemIconSize` 35, `launcherMaterialIconSize` 30,
  `launcherActionButtonSize` 34, `launcherActionButtonGap` 4,
  `launcherActionIconSize` 23, `launcherClipboardImageMaxHeight` 140,
  `launcherSearchIconSize` 22.
- **Deliberate deviations:** SongRec/music-recognition button omitted (no
  backing service, D-212); empty query lists the first 15 apps (LAUNCH-3)
  instead of hiding results; clipboard work-safety image blur, Recents/pinned
  apps, app categories, user action scripts and `superpaste` are not ported;
  command `sudo` still opens `foot` (D-212).
- **Validation on this host (dev host, not the Dell target):**
  `bash common/scripts/qml-lint.sh` (built-in checks + qmllint: 5/5, 0 errors in
  267 files; warnings only the pre-existing `var` hoisting and dynamic
  `ShellState`/`ShellSettings` singleton lookups; report
  `docs/reports/2026-12-31-qml-lint.txt`); `bash -n` on `verify-shell.sh` and
  `shell-checks.sh`; all 32 launcher `qml_grep` patterns in `verify-shell.sh`
  matched against the files with `grep -Eq`. Runtime/live checks (shell reload,
  launcher open/typing/prefix/action-row screenshots, `verify-shell.sh`,
  `shell-checks.sh launcher`) must be run on the Dell Latitude 5300.

## Bar group order (D-309)

- Order in `Bar.qml`: logo, workspaces, active window | clock | tray, resources
  + media, status group (`UtilButtons`, `IndicatorsButton`, `BatteryProfile`).
- The status group is one `MouseArea` that opens the control center. Util
  buttons sit above it and take their own clicks. `IndicatorsButton` is now
  plain icons despite its name: no background, hover or toggled state.
- The clock is anchored to the centre of the bar; the two side areas fill the
  space up to it, so neither can push it off centre.
- The active window comes after the workspaces and is at most 400 px wide
  (`Tokens.barActiveWindowMaxWidth`); longer titles are elided. The first version had it before them in a fixed 260 px slot, which left
  a gap of varying size beside the workspaces. A slot sized to the title would
  move the workspaces under the pointer on every title change.
- On narrow displays the active window and the media text shrink first.
- The Line-separated group style draws its lines after the workspaces and
  between the two right groups.
- An inline `component` for that line failed to load in the running shell
  ("GroupSeparator is not a type"), so it is written out twice.
- The vertical bar is unchanged.

## Bar media visibility (D-310)

- `MediaBar.qml` no longer picks its own player; it uses `MediaSession.player`
  and `MediaSession.shown` (renamed from `cardVisible`), so the bar and the
  control-center card always agree.
- Without media the resources group takes its implicit width instead of 360 px.
- `MediaBar` comes before `Stats` in the group, so the rings stay in place when
  media appears or disappears.

## Bar network speed (D-347)

- `Stats.qml` shows the network speed instead of the swap ring. It sums
  `rx_bytes` and `tx_bytes` of the adapters that have a `device` in
  `/sys/class/net`, so VPN traffic is not counted twice. Traffic in the local
  network counts too.
- Only the faster direction is shown. On a tie the last direction stays.
- Both arrows are the mask of a `ClippedFilledCircularProgress` with value 0, so
  they are cut out of a disc like the icons of the rings. The arrow of the other
  direction has a lower opacity (`barNetworkArrowDimmed`).
- The value is the average since the previous poll (Settings → Services →
  Resource polling interval, default 3 s). 1 KB is 1000 bytes.
- It comes before the rings and its text has no reserved width. The rings stay
  in place; with media the title absorbs the change, without media the tray
  (left of the group) moves.

## Network tooltip (D-348)

- `NetworkTooltip.qml` reads its values from the hovered `Stats` item
  (`ShellState.networkTooltipStats`), so it needs no polling of its own.
- The totals are the raw `rx_bytes`/`tx_bytes` sums. They restart at boot, and
  also when a driver is reloaded or an adapter is unplugged.
- `BarTooltip.qml` and `BarTooltipRow.qml` were split out of
  `BatteryTooltip.qml`; placement, shadow, blur and mask are unchanged (D-344).
  The `batteryTooltip*` tokens are now `barTooltip*`.
- **Restart the shell after updating**, for the reason given under D-332 ("... is
  not a type").

## CPU and memory tooltips (D-358)

- `NetworkTooltip.qml` became `ResourceTooltip.qml` with three `BarTooltipPage`.
  `ShellState.resourceTooltipKind` selects the page; `resourceTooltipStats`
  replaces `networkTooltipStats`.
- `Stats` has one `HoverHandler` for the whole group and finds the item from the
  pointer position. With one per item the tooltip started to close in the gaps.
- The window of `BarTooltip` now spans the screen edge and is as high as its
  largest page; only the card moves in it. Moving and resizing the window itself
  would need a round trip to Hyprland in every frame. Mask and blur region
  follow the card. This includes the battery tooltip.
- Changes are animated only while the tooltip is visible (`gliding`), so it
  opens directly at the right item.
- The pages crossfade: both use opacity `min(1, 1.5 × presence)` and the new page
  lies on top, so together they always cover the rows. Fading one after the
  other left a blank moment.
- `scripts/resource-details.sh` takes one sample in about 20 ms and runs only while
  the tooltip is open, at the resource polling interval (at least 1 s). CPU per
  app needs two samples, so the second one follows after 0.5 s; until then the
  rows show "…".
- Processes are grouped by program file, or by process name for scripts. Programs
  of other users have no readable path and also go by process name.
- Memory per app is resident minus shared pages from `/proc/<pid>/statm`. The real
  share (PSS) would be more exact, but is slow to read for every process.
- **Restart the shell after updating**, for the reason given under D-332.

## Date and time panel (D-311)

- `DateTimePanel.qml` replaces `NotificationHistory.qml`. The panel id stays
  `notifications`, so the IPC, Super+N and the History toggle did not change.
- `CalendarCard.qml` is reused; `NotificationsCard.qml` is the former
  control-center card. The list shows the whole history, not only 30 entries.
- `DateTimeTabs.qml` (formerly `SidebarBottomGroup.qml`) has the tabs, without
  the collapsed state. It is loaded on open, so the calendar starts at today's
  month. Its size is fixed, so switching tabs does not resize the panel.
- Keyboard focus is `OnDemand` on To Do and Timer, `None` on Calendar. The
  window covers the screen, so `OnDemand` can take focus on mouse movement.
- The layer namespace is `quickshell-datetime`. The window is a full-screen
  scrim, so its blur rule needs `ignore_alpha` like `quickshell-panel` (D-173).
- The tab index (0 calendar, 1 to do, 2 timer) is still `bottomTab` in
  `sidebar.json`.
- The vertical bar's clock opens the same panel, beside the bar.

### Calendar tab (D-317)

- `CalendarView.qml` counted weeks from the 1st of today's month, whatever its
  weekday, and rounded month jumps to whole weeks. Opened in February 2027, May
  started on the 3rd and hid the 1st and 2nd. Weeks now count from the start of
  the week that holds the 1st, in calendar days, so daylight saving cannot move a
  row either.
- A month jump started from the animated position but was added to the scroll
  target, so a second click during the animation could skip a month. It now
  starts from the target.
- `DateTimeTabs.qml` uses `MorphButton` segments instead of the
  `NavigationRail` widgets, which stay in `shared/` for the other windows.
- Quickshell's hot reload reported the new inline component as "not a type";
  after a restart of the shell it loaded.
- Tested on the Dell Latitude 5300: 60 months forward and back in the New York,
  Sydney and Kolkata time zones, four quick jumps, all tabs, dark and light mode,
  125 % text and the longest date. Not tested: real clicks and the wheel.

## Notification group (D-312)

- `NotificationIndicator.qml` is the icon and unread marker taken out of
  `IndicatorsButton.qml`. In `Bar.qml` its group is anchored to the right of the
  clock, outside the clock group, so the clock stays centred. The right side area
  starts after it, so the tray and media never overlap it.

## Notification cards and fixes (D-313)

`NotificationPopups.qml` and `NotificationsCard.qml` show the same
`NotificationListView`; `ShellState.popupEntries` is the part of the history that
is on screen. Causes worth remembering:

- **Dismissed notifications stayed in history.** Entries were plain JS objects.
  QML copies those when a delegate reads them from an array model, so comparing
  with `===` never matched. Entries are now `NotificationEntry` objects.
- **Popups did not time out.** `Notification.expireTimeout` is in milliseconds
  (-1: up to us, 0: never), not seconds. Any popup change also rebuilt all
  popups and restarted their timers; the timer now belongs to the entry.
- **Replaced or closed notifications were stale.** The server does not emit
  `notification` again for a replaced one, it changes the existing object. An
  entry binds to that object and listens to `closed`.
- **Popups returned after a reload.** With `keepOnReload` the server delivers
  open notifications again with `lastGeneration` set. They are matched with the
  saved entries by server id.
- **Groups collapsed.** The list model is now the app names, so a card survives
  changes to its notifications.
- **Off-centre circle.** The QML Canvas `ellipse()` takes a bounding box, not the
  centre and radii of the HTML one. This also changes the circle in the lock
  screen password dots.
- **Missing icons.** `notify-send -i` arrives as `image`, not `appIcon`.
- `SwipeDismiss.qml` (on `DragManager`) moves the card. A press that moved 8 px
  is no longer a click, and only expanded items take the pointer themselves.

## Notification cards in Material 3 Expressive (D-314)

- `NotificationGroup` holds the app line, icon, expand pill and the card colour;
  `NotificationItem` holds title, body and buttons, also for a single
  notification. Only the group's height is animated: animating the items too
  made the card chase a moving target.
- `ShellState.clearHistory()` moves the entries to `clearedEntries` and leaves
  the D-Bus notifications open; `commitClear()` dismisses them after 5 s or at
  the next Clear all. A shell reload within that time brings the ones that were
  still open back into the list.
- Checked in a sandbox (private D-Bus, temporary `HOME`, offscreen): clear,
  undo, the delayed dismissal, and `dismissAppNotifications` on cleared entries.

## Islands bar style (D-324)

- `barStyle: "islands"` in `shell.json`. `Tokens.barStyles` is the list of valid
  styles; `Tokens.barIsInset()` covers Float and Islands, which share the window
  height, exclusive zone and input mask.
- `BarGroup` draws the pill. `islandOnly` groups draw nothing and add no padding
  in the other styles, so wrapping the logo, title, tray and vertical items in
  them leaves those styles unchanged.
- `ShellSettings.barBorder` (default off) sets the border of the Float surface and the pills
  (D-325).
- The title pill follows its text width in 150 ms (`Tokens.barIslandResizeDuration`),
  through `Theme.motion()`.
- The island paddings in `Tokens.js` keep round items concentric with the pill
  ends: a group with only an icon is a circle.
- The pills use `colLayer0`, so the existing `quickshell-bar` layer rule blurs
  them and skips the gaps (`ignore_alpha = 0.02`). They have no shadow for the
  same reason.
- Checked on the Dell Latitude 5300 with screenshots: top and left edge, Hug
  before and after, the notification pill, transparency at 100 % with both
  "Behind panels" modes, with Blur off, and without transparency. Not tested:
  bottom and right edge, media and tray pills, real clicks and the wheel.

## Compact Islands (D-331)

- `ShellSettings.barCompactIslands` (default off) is the setting;
  `ShellState.barCompact` is true only while the style is Islands too. Everything
  that places itself by the bar passes it to `Tokens.barExclusiveZone()`.
- `BarGroup` uses `compactPadding`, by default the Float group padding. The items
  inside keep their 40 px height and are centred in the 32 px pill.
- The pill ends are circular in both sizes: the radius is half of
  `BarGroup.thickness` (first version: 12 px corners when compact).
- `SettingsRow.relevant` hides a row that belongs to a choice that is not
  selected, also from the search. Groups uses it too: hidden with Islands (D-324).
- Checked on the Dell Latitude 5300 with screenshots: top and left edge, next to
  Float and normal Islands. Not tested: bottom and right edge, media, tray and
  notification pills.

## Workspace strip animations (D-332)

- Ported from dots-hyprland `bar/Workspaces.qml` to `WorkspaceStrip.qml`.
- Occupied pills: one per slot, always there, stretched half a slot under each
  occupied neighbour. The earlier list of runs was a new array on every change,
  so the `Repeater` recreated the pills and their animations never ran. The pills
  are drawn opaque into one layer with the alpha of `colSecondaryContainerMuted`,
  so overlaps do not show (dots uses a mask for this).
- `TrailingPill` is the active pill and the hover highlight. At rest the highlight
  lies on the active pill in the same colour and cannot be seen.
- The colour sweep draws the pill again in `colOnPrimary`, masked by the labels.
- `lastIconPath` keeps the icon while it fades out after its window closed.
- **Restart the shell after updating to this version**; a reload
  (`qs -c shell ipc call shell reload`) fails with "SpatialAnimation is not a type"
  and keeps the old shell running. Qt does not pick up inline components added to
  a file that the running process has already loaded. Later reloads work.
- Checked on the Dell Latitude 5300 by recording a separate test window with a
  horizontal and a vertical strip: switching, a window opening and closing next to
  occupied slots, hover, Super held. Not tested: moving the pointer from slot to
  slot, pressing, Reduce motion, light theme, a second monitor.

## Dialogs (D-335)

The rules are in [design-system.md](../what/design-system.md#dialogs-d-335).

- `shared/WindowDialog.qml` is the frame: `show`, `icon`, `title`, `text`,
  `centered`, `danger`, `dialogWidth`/`dialogHeight`, `initialFocus`, `actions`
  and `dismiss()`. It replaces `FilesDialog.qml` and the `WindowDialogTitle`,
  `Paragraph`, `ButtonRow`, `SectionHeader`, `Separator` and `Slider` parts.
  Sizes are the `dialog*` tokens, which replace `sessionConfirm*`,
  `sessionDialogButton*` and `sessionButtonRowGap`.
- `radius` of the dialog is the corner radius of the surface below the scrim
  (28 px in the control center).
- Two invisible focus guards at both ends of the card keep Tab inside.
- The layout ignores a negative margin on an empty item, so each section sets its
  own top margin instead of a common spacing.
- `SettingsGroup.rowColor` exists because the settings rows have the colour of
  the dialog card in dark mode.
- `shownAction` in `SessionMenu.qml` and in the greeter keeps the text while the
  dialog closes.
- **Restart the shell after updating to this version**, for the reason given
  under D-332 ("DialogWarning is not a type"). Run `greeter.sh` to update the
  greeter.

## Launcher: recent apps, grid, windows, menu (D-351…D-353)

- `LauncherHistory.qml` keeps the last start and a decaying score per app in
  `~/.config/quickshell-state/launcher-history.json`. Settings is a process of
  its own, so the file is watched.
- `AppWindows.qml` is the window and desktop entry lookup that was in `Dock.qml`
  (D-150, D-153), now shared with the launcher.
- `LauncherAppTile.qml` is used by the recent apps and the grid,
  `LauncherAppIcon.qml` also by the list and the hidden apps in Settings.
- The menu is drawn in the launcher window, with the rows of the dock menu.
- The launcher keeps its opaque surface without blur, an existing exception
  (`rules.lua`).
- An inline `component` in `Launcher.qml` failed with "is not a type", hence the
  separate `LauncherSectionLabel.qml`.
- Tested on the Dell with key presses and screenshots, light theme: recent apps,
  list, grid, menu by key and right-click, hiding, switching to a window on
  another workspace, starting a terminal app, the Settings group. Not tested:
  the switches and buttons of the group by mouse, dark theme, larger font scale,
  a second monitor.

## Launcher: Shelf, Stage and categories (D-354)

- `LauncherModel.qml` holds results, selection, keys' actions and the menu rows;
  `Launcher.qml` is only the window, the style loader and the menu. A style gets
  the model as `launcher` and gives it `itemAt(recent, index)` and
  `reveal(recent, index)`. Up and Down look for the nearest item on screen, so
  they work in any layout.
- Shared parts: `LauncherInput` (all keys), `LauncherResults` and
  `LauncherResultRow`, `LauncherAppTile`, `LauncherAppRow`, `LauncherChip`.
- `LauncherShape` has its own outlines: a radius per angle, so two of them can
  blend. `MaterialShape` draws fixed outlines on a canvas and cannot morph.
- Settings draws the real styles with a model that never becomes active. The
  picker is the lock screen's `SettingsLockDesignRow` with another `preview`.
- Background: `colLauncher`, the card colour with the transparency of
  blurred windows, at most 25%. Not `colLayer0`: in the light theme rows have
  almost that colour and would disappear.
- Blur (D-355): a `quickshell-launcher` rule in `rules.lua`, and
  `BackgroundEffect.blurRegion` in `Launcher.qml` for the surfaces or the whole
  screen. Around Shelf nothing is painted, and `ignore_alpha` would skip it, so
  a 12% shade lies there while the toggle is on.
- The text field must not bind `text` after the first edit; `LauncherInput`
  copies changes of `query` (mode buttons, Tab) back instead.

## Surfaces that animate themselves (D-356, D-357)

- Why: Hyprland's `CLayerFadeout` draws a snapshot of the closed layer with the
  rule's `ignore_alpha`, without `BackgroundEffect.blurRegion`, so the shadow in
  it was blurred.
- `shared/SurfaceMotion.qml` has the animation: `reveal` (size and movement),
  `fade`, and `shown` for the window and for content loaded only while open. Used
  by `BarTooltip`, `DateTimePanel`, `PanelHost`, `Launcher` and both sidebars
  (`slide`), whose layer rules have `no_anim`. `shared/MovingItem.qml` applies it to the surface and shadow.
- `HyprlandWindow.opacity` fades the window with its blur. Item opacity would
  fall below `ignore_alpha` and drop the blur at once.
- A `Region` ignores the transforms of its item, so the blur region comes from
  `motion.drawn(...)`, rounded inwards.
- `PanelHost` keeps the name, anchor and screen of its last panel until it has
  closed.
- Stage draws its background past the edges (`bleed`), or the zoom would show
  the desktop around it.
- A sidebar stops one pixel before the edge of its window: Hyprland blurs the
  whole surface when the region lies outside it. Its focus grab ends at once, or
  a late dismissal would close the panel opened after it.
