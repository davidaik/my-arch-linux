# 08 — Dock (Quickshell)

**Roadmap phase:** [Phase 8](../roadmap.md#phase-8--dock)
**Status:** done (D-146…D-157) — verified on the Dell Latitude 5300 (2026-12-29): `dock.sh` clean, `verify-dock.sh` **138 PASS / 0 FAIL**, `dock-checks.sh evidence` 8/8 PASS, `qml-lint.sh --require-qt` 5/5 (qmllint 0 errors, 437 warnings — D-152). Guided `dock-checks.sh dock` (DOCK-1…7 with the real pointer): first run 6 PASS / 1 FAIL (DOCK-5 — class-less windows, fixed by D-153), re-run **7 PASS / 0 FAIL / 0 SKIP** (D-154) — Phase 8 exit criteria met. Follow-ups: D-155 right-click menu dismisses on an outside click (full-screen scrim while `menuOpen`); D-156 reveal slide runs on `revealOffset` (not `y`) and `menuItem` is refreshed imperatively; **D-157** reworked the dock after reviewing the dots-hyprland reference: the window is now a constant full-screen masked surface (never resized by the menu), the app delegates come from a keyed `ScriptModel`, and hover is read from the live MouseAreas.

This note records how the bottom auto-hiding dock was built: the Quickshell surface, the app model and actions, the pin setting, and the scripts and checks that cover DOCK-1…7.

## Files

| File | Role |
| --- | --- |
| [`common/config/quickshell/.config/quickshell/shell/Dock.qml`](../../common/config/quickshell/.config/quickshell/shell/Dock.qml) | The dock `PanelWindow` (DOCK-1…7, D-146…D-151, D-153): primary-display bottom layer window with a 4 px hover strip, slide/fade reveal animation, input `mask` that lets hidden-dock clicks pass through, app model from `Hyprland.workspaces[].toplevels` + `DesktopEntries` (`windowKeyEntry`: app id → exact title match → per-window key), icon/running dot/focus indicator, click launch/focus/cycle, hover tooltip, right-click menu, fullscreen hiding (D-71) |
| [`common/config/quickshell/.config/quickshell/shell/DockMenuItem.qml`](../../common/config/quickshell/.config/quickshell/shell/DockMenuItem.qml) | Right-click menu row: icon + label, 44 px touch height, hover highlight, exposes `hovered` so the dock stays revealed while the pointer is on the menu |
| [`common/config/quickshell/.config/quickshell/shell/shell.qml`](../../common/config/quickshell/.config/quickshell/shell/shell.qml) | Instantiates `Dock {}` alongside the bar and overlays (Phase 8) |
| [`common/config/quickshell/.config/quickshell/shell/ShellState.qml`](../../common/config/quickshell/.config/quickshell/shell/ShellState.qml) | `dockMenu` (open menu app key, D-147), `setDockMenu` / `closeDockMenu`; `closeAll()` (Esc global shortcut) and opening any panel/overlay reset it |
| [`common/config/quickshell/.config/quickshell/shell/ShellSettings.qml`](../../common/config/quickshell/.config/quickshell/shell/ShellSettings.qml) | `pinnedApps` (default `foot`, `google-chrome`, `org.kde.dolphin` — D-146/D-151), `canonicalPin`, `isPinned`, `pin`, `unpin`, `togglePin`, `setPinnedApps`; persisted in `settings.json` with `save(false)` |
| [`common/config/quickshell/.config/quickshell/shell/shared/Tokens.js`](../../common/config/quickshell/.config/quickshell/shell/shared/Tokens.js) | Dock tokens (D-146): `dockHeight = 56`, `dockPadding = 6`, `dockButtonSize = 44`, `dockIconSize = 28`, `dockTooltipHeight = 26`, `dockTooltipGap = 6`, `dockHoverStrip = 4`, `dockHideDelay = 250`, `dockMenuWidth = 220`, `dockMenuHeight = 100`, `dockWindowHeight = 168`, indicator sizes |
| [`common/dependencies/dock.txt`](../../common/dependencies/dock.txt) | Dependency list for the component: no packages (the dock is a Quickshell surface using Phases 1/4/6); notes the default pin apps and Phase 10 |
| [`common/scripts/dock.sh`](../../common/scripts/dock.sh) | Phase 8 installer (D-152): restows `quickshell`, creates/normalizes `pinnedApps` in `~/.config/quickshell-state/settings.json`, reports which default pins resolve; report `docs/reports/<date>-dock.txt` |
| [`common/scripts/verify-dock.sh`](../../common/scripts/verify-dock.sh), [`common/scripts/dock-checks.sh`](../../common/scripts/dock-checks.sh) | Automated static + live verification (DOCK-1…7 patterns, settings, stow links, tokens, layer surface, clean log) and the checks script (`evidence` automated + guided `dock` section); reports `docs/reports/<date>-verify-dock.txt`, `…-dock-checks[-evidence].txt` |
| [`common/scripts/control-center.sh`](../../common/scripts/control-center.sh) | `settings.json` defaults now include `pinnedApps` with the canonical default pins |
| [`install.sh`](../../install.sh), [`verify.sh`](../../verify.sh) | Phase 8 runs after Phase 7 / is verified after Phase 7, before the QML lint |

## Decisions (D-146…D-153)

Full text in the [decision register](../what/decisions.md). Summary:

| Decision | Choice |
| --- | --- |
| D-146 | Layout and default pins: dock inside the existing `quickshell` package (no new packages), `Dock.qml` + `DockMenuItem.qml`, dock tokens; default pins **Foot, Google Chrome, Dolphin** from [apps.md](../what/apps.md) (`foot`, `google-chrome`, `org.kde.dolphin`); scripts wired into `install.sh`/`verify.sh` |
| D-147 | Surface and auto-hide: one `PanelWindow` on the primary display (monitor id 0), bottom/left/right anchors, layer `Top`, no keyboard focus, `ExclusionMode.Ignore`, namespace `quickshell-dock`; 4 px edge hover strip reveals, slide `Theme.motion(durationMenu)`/`Easing.OutCubic` + fade; `dockHideDelay` hide timer; `mask: Region` (hidden: bottom strip only; revealed: dock + menu + strip); `ShellState.dockMenu` for the context menu; `DockMenuItem` rows |
| D-148 | App model and actions: `Hyprland.workspaces[].toplevels` + `DesktopEntries`; pinned first in config order, then running unpinned sorted by name; icon via `Quickshell.iconPath` with `apps` fallback; running dot + focus pill + focus background; left click launches (`entry.execute`, `Terminal=true` → `foot -e`) or cycles windows via the `ShellState` focus helpers (D-123) + `workspace.activate()`; hover tooltip with the app name; right-click menu Pin/Unpin + Close all windows (`wayland.close()` in try/catch); live rebuilds with null guards |
| D-149 | Pins without an installed desktop entry are skipped (no placeholder) unless a window of that app is running — Chrome and Dolphin appear once Phase 10 packages them |
| D-150 | Hyprland 0.57 live findings: Wayland toplevel `appId` is empty for Electron windows while `.wayland.appId` carries the WM class; `HyprlandToplevel.activated` is false for the focused window while `.wayland.activated` is true; `Hyprland.activeToplevel` is null; so the model uses workspace `HyprlandToplevel`s, reads app id and focus through `.wayland`, focuses by `.address` and closes through `.wayland.close()` |
| D-151 | Pin keys are canonical desktop entry ids (no `.desktop` suffix — Quickshell `DesktopEntry.id`): `pinnedApps` stores `foot`, `google-chrome`, `org.kde.dolphin`; `canonicalPin` strips a `.desktop` suffix on load; `dock.sh` normalizes existing `settings.json`; rows keep `pinKey` (configured) + `key` (resolved); `pin`/`unpin` save with `save(false)` |
| D-152 | Verification: `dock.sh`, `verify-dock.sh` (111/0 on the Dell), `dock-checks.sh` (evidence 8/8 + guided `dock`), install/verify wiring; qml-lint 5/5 with 0 errors / 437 warnings (Dock.qml adds 65 warnings — Hyprland `MissingProperty` cascades + `BlockScopeVarDeclaration`) |
| D-153 | Guided run fix (DOCK-5): class-less windows (no app id / empty Hyprland class, e.g. `vkcube`) were skipped — `exactEntry` (id/`StartupWMClass`) + `windowKeyEntry` (app id → exact title match → `win:<address>` per-window key), title as fallback name, no pin for entry-less rows; stale `hoveredKey` cleared in `onAppsChanged`; `verify-dock.sh` 118/0 after the new patterns |
| D-154 | Close-out: guided `dock-checks.sh dock` re-run **7 PASS / 0 FAIL / 0 SKIP** after D-153; default pins restored, `shell.log` 0 errors, `verify-dock.sh` 118/0 — DOCK acceptance met |
| D-155 | Outside-click dismissal: the dock window becomes full screen while the right-click menu is open (`anchors.top: menuOpen`, full-screen mask, `menuScrim` MouseArea behind the dock/menu closes the menu on `onPressed`), a 150 ms resize grace keeps the dock revealed, the scrim's hover keeps the leave-to-hide behaviour; mask `Region` emits `changed()` on geometry changes |
| D-156 | D-155 regression fix: slide animates `revealOffset` (not `y`), surface `y` derived from it; `menuItem` refreshed imperatively (`refreshMenuItem()` + `Connections` on `ShellState.onDockMenuChanged`) to stop the binding-loop warning and the stuck failed menu |
| D-157 | dots-hyprland-style rework: window spans the screen permanently (never resizes when the menu opens), the mask switches between edge strip / dock surface / full screen; `ScriptModel` keyed by app key reuses delegates; hover read live from `containsMouse` + `dockRepeater.itemAt(i).hovered` (no `hoveredKey`); `onMenuOpenChanged` calls `maybeHide()` on close; `refreshMenuItem()` closes the menu when its app disappears |

## State files

Runtime state stays in `~/.config/quickshell-state/` (never in the stowed repo tree, D-112):

| File / key | Owner | Content |
| --- | --- | --- |
| `settings.json` → `pinnedApps` | `ShellSettings.qml`, `dock.sh` (defaults/normalize) | ordered array of canonical desktop entry ids, default `["foot","google-chrome","org.kde.dolphin"]` |
| `ShellState.dockMenu` (in memory) | `Dock.qml` / `ShellState.qml` | key of the app whose right-click menu is open, `""` when closed (Esc/`closeAll()` resets) |

## How the dock behaves

- **Reveal/hide (DOCK-1, D-157):** the layer window always covers the whole primary display with `ExclusionMode.Ignore`; a `mask: Region` decides the pointer input region — hidden: only the bottom 4 px edge strip (nested `Region`, full width), so clicks reach windows below; revealed: the dock surface rect + the edge strip; menu open: the whole screen. Pointer enters the strip → `revealed = true`: the 56 px floating dock surface slides up (350 ms, `Behavior on revealOffset`, menu motion role) and fades in. The slide animates `revealOffset` (0 revealed / `dockHeight + dockOuterGap + gapSmall` hidden) and the surface's `y` is derived from it (D-156). Pointer leaves the surface/menu → hide timer (250 ms, `Theme.motion`-independent) hides it. Because the window never resizes, the pointer hover state is never invalidated (D-157).
- **Order and indicators (DOCK-2):** pinned apps in `pinnedApps` order first (only pins that resolve to an installed desktop entry or a running window, D-149), then running unpinned apps grouped by app id, sorted by name. Icons come from the desktop entry (`Quickshell.iconPath(icon, true)`), with the `apps` glyph when there is no entry/icon. A small `runningDot` shows for apps with windows and a `focusIndicator` pill (primary colour) for apps whose window is activated; the focused button also gets the active background.
- **Clicks and hover (DOCK-3):** left click on a stopped app launches its desktop entry (`entry.execute()`; `Terminal=true` opens `foot -e …` like the launcher); on a running app it focuses the next window, cycling `(cur + 1) % windows.length`, through `ShellState.focusMonitor` / `focusWindow` (Lua dispatchers, D-123) and `workspace.activate()`. Hover shows a tooltip above the button with the app name.
- **Right-click menu (DOCK-4, D-155, D-157):** opened at the button's X (`menuAnchorX`), clamped to the screen; rows "Pin to dock"/"Unpin from dock" (uses `ShellSettings.pin`/`unpin`, D-151) and "Close all windows" (closes each of the app's windows through the Wayland handle). The menu closes on an item click, **on an outside click** (while `menuOpen` the mask covers the screen and a transparent `menuScrim` MouseArea behind the dock surface and menu closes the menu on `onPressed`; outside clicks are consumed by the scrim, D-155), Esc (`ShellState.closeAll` via the non-consuming global shortcut), when the pointer leaves the dock/menu area (the scrim's hover calls `maybeHide()`), or when the app disappears (`refreshMenuItem()` closes `ShellState.dockMenu` when the menu's app is gone). `onMenuOpenChanged` stops the hide timer and reveals the dock when the menu opens, and calls `maybeHide()` when it closes so the dock hides again if the pointer is not on it (D-157). The window does not change size at any point (D-157).
- **Live updates (DOCK-5, D-157):** `apps` is a binding over `Hyprland.workspaces[].toplevels`, `ShellSettings.pinnedApps` and `DesktopEntries.applications` (via `appsRevision` + `onApplicationsChanged`); the `Repeater` renders a `ScriptModel` keyed by `key` (`objectProp: "key"`) so buttons are only created/removed for apps that actually appear or disappear and the hovered button keeps its hover state (dots-hyprland pattern). Null toplevels/items are skipped, closes are wrapped in try/catch, an empty app list hides the dock. Every window gets a row (D-153): `windowKeyEntry` resolves the app id first (`.wayland.appId`, then Hyprland class — D-150), then matches the window title exactly against desktop entries (no heuristic), else uses a per-window key `win:<address>` with the window title as name and the `apps` glyph (such rows cannot be pinned). Hover is never tracked as state: the tooltip binds to `buttonMouse.containsMouse` and `pointerOverDock()` asks the live delegate items (`dockRepeater.itemAt(i).hovered`), so a disappearing app cannot leave a stale hover behind (D-157).
- **Reference comparison (dots-hyprland):** the dots-hyprland dock (`dots/.config/quickshell/ii/modules/ii/dock/`) uses a small fixed-height `PanelWindow` with `mask: Region { item: dockMouseArea }`, slides the dock by animating that item's `topMargin`, derives reveal state from `containsMouse` (plus the open preview popup), renders window previews in a separate `PopupWindow`, and builds its app model from `ToplevelManager.toplevels` in a `ScriptModel` keyed by `appId`. Ours keeps our WHAT behaviour (auto-hide, tooltip, right-click pin/unpin + close-all menu, default pins — DOCK-1…7, D-146) and adopts the same structural ideas: never resize the layer window, keep the mask as the only changing input geometry, use a keyed `ScriptModel`, and derive hover from live MouseAreas (D-157).
- **Fullscreen (DOCK-7, D-71):** `visible: ShellSettings.dockEnable && !fullscreenOnMonitor` (the Dock switch was added by D-205) hides the whole layer window (so the hover strip no longer exists) when the dock monitor's active workspace has a fullscreen window; leaving fullscreen restores it. `onFullscreenOnMonitorChanged` also resets `revealed`, `hoveredKey` and closes the menu.

## QML lint (D-152)

`bash common/scripts/qml-lint.sh --require-qt` on the Dell (2026-12-29): 5/5 checks, `qmllint` 0 errors in 51 files, **437 warnings**. The 65 new warnings come from `Dock.qml`/`DockMenuItem.qml`: Hyprland `MissingProperty`/`Import` cascades from the empty `quickshell-hyprland.qmltypes` in the Arch package (D-144) and `BlockScopeVarDeclaration` for `var` inside JS blocks, consistent with the D-144 baseline (372). `--strict` stays off; the D-144 backlog note still applies.

## Procedure (on the installed system)

From the repo checkout, as your normal user (inside the session):

1. Install and deploy:

   ```bash
   bash common/scripts/dock.sh        # or: bash install.sh (Phases 1–8)
   ```

   Restows `quickshell`, creates/normalizes `pinnedApps` in `settings.json`, reports pin resolution, writes `docs/reports/<date>-dock.txt`. Restart the shell: `pkill -f 'quickshell -c shell'` (the `shell-start.sh` loop restarts it while Hyprland runs) or log out and back in.

2. Inside the session, run the automated checks:

   ```bash
   bash common/scripts/verify-dock.sh
   # or: bash verify.sh (Phases 1–8)
   ```

   Static checks cover the dock QML, tokens, settings, state and every DOCK-1…7 property; live checks cover the shell process, IPC, a clean `shell.log`, the primary monitor, the `quickshell-dock` layer surface + window height and the live `pinnedApps` list. Saves `docs/reports/<date>-verify-dock.txt`.

3. Run the checks script:

   ```bash
   bash common/scripts/dock-checks.sh evidence   # automated, no input needed
   bash common/scripts/dock-checks.sh dock       # guided: DOCK-1…7 with the pointer
   ```

   The guided section asks you to reveal/hide the dock, hover, click-launch/cycle, use the right-click pin/unpin and close-all-windows menu, start/close apps and test fullscreen hiding. Saves `docs/reports/<date>-dock-checks-*.txt`.

## Outcome (device run 2026-12-29)

All automated Phase 8 checks pass on the Dell Latitude 5300:

| Check | Result | Report |
| --- | --- | --- |
| `dock.sh` | clean — pins defaulted/normalized to `["foot","google-chrome","org.kde.dolphin"]`; foot installed, Chrome/Dolphin skipped until Phase 10 | `docs/reports/2026-12-29-dock.txt` |
| `verify-dock.sh` | **138 PASS / 0 FAIL** (129 before D-157, 126 before D-156, 118 before D-155, 111 before D-153; after restarting the shell on a clean `shell.log`) | `docs/reports/2026-12-29-verify-dock.txt` |
| `dock-checks.sh evidence` | 8 PASS / 0 FAIL / 0 SKIP | `docs/reports/2026-12-29-dock-checks-evidence.txt` |
| `dock-checks.sh dock` (guided, first run 21:52) | **6 PASS / 1 FAIL** — DOCK-1, 2, 3, 4, 6, 7 PASS; DOCK-5 FAIL (D-153) | `docs/reports/2026-12-29-dock-checks-dock.txt` |
| `dock-checks.sh dock` (guided re-run 22:18, commit `a86ae6a`) | **7 PASS / 0 FAIL / 0 SKIP** — DOCK-1…7 all PASS (D-154) | `docs/reports/2026-12-29-dock-checks-dock.txt` |
| `qml-lint.sh --require-qt` | 5/5 (qmllint 0 errors, 437 warnings — D-152) | `docs/reports/2026-12-29-qml-lint.txt` |

Live observations on the Dell: one `quickshell-dock` layer surface (1920×168 at the bottom of eDP-1) from the shell; dock revealed from the bottom edge showing pinned **foot** (no dot) and running **Visual Studio Code** (focus background + primary focus pill, icon from the `.wayland.appId` class — D-150); the hover tooltip ("Visual Studio Code") and the right-click menu ("Pin to dock", "Close all windows") rendered correctly above the icon (confirmed from screenshots; the menu was forced open via state because Hyprland's `hl.dsp.cursor.move` warp resets pointer hover, so real pointer/mouse behaviour belongs to the guided `dock-checks.sh dock` pass).

Bugs found and fixed during the device run: `Hyprland.toplevels` app ids empty for Electron and `HyprlandToplevel.activated` unreliable → workspace toplevels + `.wayland.appId`/`.wayland.activated` (D-150); pin keys stored with `.desktop` suffix vs `DesktopEntry.id` without → canonical ids + `canonicalPin` + `pinKey` (D-151); initial `buildApps` saw only the pinned foot before Hyprland data arrived (live binding fills the running apps once toplevels appear — DOCK-5).

From the guided run (D-153): a window that reports **no app id at all** (Vulkan Cube, `vkcube`: Hyprland class `""`, `wayland.appId` empty) was skipped by the dock and never appeared — `windowKeyEntry` now falls back to the exact window title against desktop entries, then to a per-window key; verified live (vkcube shows its icon with running dot and focus pill, disappears when closed, no `shell.log` errors). While fixing that, the stale-hover case was also closed: an app disappearing while hovered destroyed its button without an exit event, leaving `hoveredKey` set so the dock could never hide again — `onAppsChanged` now clears a hover key whose app is gone. The interactive run had also unpinned `foot`; the D-146 default pins were restored in `settings.json`.

## Remaining follow-ups

- Phase 8 is closed on the Dell (D-154: guided 7/0/0, `verify-dock.sh` 118/0); `docs/reports/2026-12-29-dock-checks-dock.txt` holds the passing re-run.
- D-149: `google-chrome` and `org.kde.dolphin` default pins show up once Phase 10 packages those apps.
- D-144/D-152: re-check the qmllint warnings (and consider `--strict`) when a quickshell package with real Hyprland qmltypes lands.
- Keep the dock on the shell's `Theme`/`Tokens` so the Phase 11 palette/accessibility pass (DESIGN-17) covers it automatically (`Theme.fs`, `Theme.motion`, `Theme.c.*` are already used).
