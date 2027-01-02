# 07 — Control center and menus (Quickshell + Hyprland)

**Roadmap phase:** [Phase 7](../roadmap.md#phase-7--control-center-and-menus)
**Status:** implementation complete (D-125…D-135) — **device verification pending**, first device run failed at package install (D-136: `python-pil` is not an Arch package; fixed to `python-pillow`). Static validation on the dev host passed (`bash -n` on all scripts, `Tokens.js` JS syntax, QML brace / literal-colour / import / positioner / signal-like-property checks, `control-center-checks.sh --list`). First device run, 2026-12-29 on the Dell Latitude 5300: `control-center.sh` aborted in pacman with `error: target not found: python-pil` before installing any Phase 7 package, so `verify-control-center.sh` reported 194 PASS / 27 FAIL — all 27 failures cascade from that one missing package name (packages, tools, `matugen` stow links, state JSON, palettes, wallpapers, generated qt6ct, shell IPC functions, hyprpaper running). A second run with the corrected package name aborted on a locked pacman database, and a run after clearing the lock and rebooting still stalled at `:: Synchronizing package databases...` (mirror/DNS hang, not a lock); `control-center.sh` now prints a verbose pacman preflight (lock, DNS, mirror reachability probe; D-137) and accepts `--verbose`/`VERBOSE=1`. A third run on a different Wi-Fi (2026-12-29 16:21, commit `3ceb519`) installed all 23 packages and stowed everything; `verify-control-center.sh` reported 225 PASS / 5 FAIL: the two palette files (matugen 4.2.0's interactive colour picker — fixed by `--source-color-index 0`, D-139) and the live session checks — quickshell shell not running (bar gone; `shell.log` showed a QML parse error in `Cheatsheet.qml`, fixed in D-140) and hyprpaper not running. Fourth run after pulling D-139/D-140 (2026-12-29 17:42, commit `ebbccf1`, reports committed in `0a3d80b`): `control-center.sh` clean, `verify-control-center.sh` **238 PASS / 1 FAIL** — both palettes generate, the shell runs and all six IPC functions answer; the one failure is `hyprpaper running` (the running session had not been restarted since the Phase 7 stow, so `autostart.lua` never launched it — re-login or `hyprpaper >/dev/null 2>&1 &`). The script also exposed its own bug: `hyprpaper has an active wallpaper` passed on `hyprctl`'s error reply because that error goes to stdout (fixed, D-142). Remaining on the Dell: re-login, confirm `hyprpaper running` + active wallpaper, run `control-center-checks.sh` (all sections) and the real `qml-lint.sh --require-qt` run, commit the reports. Fifth run (17:55, commit `0a3d80b`): `verify-control-center.sh` **239 PASS / 0 FAIL** (hyprpaper running, active wallpaper `eDP-1: ~/.local/share/wallpapers/aurora.png`); `control-center-checks.sh` **62 PASS / 6 FAIL / 0 SKIP** — evidence 23/23, cc 5/6 (CC-6 session actions), wifi 6/6, display 5/5, audio 5/5, bluetooth 3/4 (BT-3 scan/pair), theme 4/5 (THEME-4 directory), ocr 3/3, rec 0/3 (REC-1/2/3), settings 8/8. The checks report records only p/f, so the causes are not in it; D-143 fixes the two the code shows — `~` in the wallpaper folder is now expanded (THEME-4) and `record.sh` keeps wf-recorder's output in `~/.config/quickshell-state/wf-recorder.log` and shows it on failure (REC). Still to close on the device: BT-3, CC-6 (Lock needs hyprlock, Phase 9 — deferral decision pending) and a REC re-run with the log.

This note records the Phase 7 implementation approach: the control center and the four bar menus, the wallpaper selector and wallpaper-derived palette, OCR/translation, screen recording and the in-shell settings UI, with the scripts and verification that cover CC, WIFI, DISP, AUDIO, BT, THEME, OCR, REC and SETTINGS.

## Files

| File | Role |
| --- | --- |
| [`common/dependencies/control-center.txt`](../../common/dependencies/control-center.txt) | Phase 7 packages (D-125, D-136; hyprpaper removed D-201): `matugen`, `python-pillow`, `tesseract` + `tesseract-data-eng`, `translate-shell`, `wf-recorder`, `xdg-utils`, `glib2`, plus the services/tools the menus use (`quickshell`, `networkmanager`, `bluez`, `bluez-utils`, `pipewire*`, `wireplumber`, `upower`, `power-profiles-daemon`, `brightnessctl`, `jq`, `libnotify`, `wl-clipboard`) |
| [`common/assets/wallpapers/`](../../common/assets/wallpapers) | Bundled default wallpaper set (D-39): five original 1920×1080 PNGs installed to `~/.local/share/wallpapers` |
| [`common/config/matugen/.config/matugen/`](../../common/config/matugen/.config/matugen) | Stow package `matugen`: `config.toml` + templates writing `~/.cache/quickshell/palette-{dark,light}.json` from the documented colour keywords (D-131) |
| [`common/config/quickshell/.config/quickshell/shell/Background.qml`](../../common/config/quickshell/.config/quickshell/shell/Background.qml) + `BackgroundWidget.qml`, `BackgroundClock.qml`, `BackgroundWeather.qml`, `ClockContent.qml`, `ClockDigital.qml`, `BackgroundClockText.qml`, `FadeLoader.qml`, `CookieClock*.qml`, `CookieQuote.qml`, `ShapeCookie.qml`, `ShapeSineCookie.qml`, `BackgroundShapes.js`, `Weather.qml`, `scripts/least-busy-region.py` | Background page parity (D-201): shell-rendered wallpaper replacing hyprpaper (bottom layer `quickshell:background` per monitor, parallax, zoom, hide-when-fullscreen), background widget canvas (cookie/digital clock + quote, weather pill), placement strategies free/leastBusy/mostBusy, the Weather service (wttr.in, GPS/city, SI/US, interval) and the shared clock content used by the lock screen |
| [`common/config/hypr/.config/hypr/scripts/theme-apply.sh`](../../common/config/hypr/.config/hypr/scripts/theme-apply.sh) | Wallpaper path + palette + appearance (D-131; hyprpaper state/IPC removed D-201): saves the wallpaper path to settings.json for the shell Background layer, `matugen`, Pillow vibrancy, Hyprland accent, gsettings (GTK/portal/a11y), generated `qt5ct`/`qt6ct` configs |
| [`common/config/hypr/.config/hypr/scripts/session-apply.sh`](../../common/config/hypr/.config/hypr/scripts/session-apply.sh) | Applies persisted session state (D-130/D-134): monitors (`display-apply.sh`), Hyprland input/touchpad/animations/blur/cursor through `hyprctl eval` (`hl.config`/`hl.env`), appearance |
| [`common/config/hypr/.config/hypr/scripts/display-apply.sh`](../../common/config/hypr/.config/hypr/scripts/display-apply.sh) | Applies saved monitor rules from `monitors.json` with `hyprctl eval 'hl.monitor({...})'` (D-95, D-43) |
| [`common/config/hypr/.config/hypr/scripts/ocr.sh`](../../common/config/hypr/.config/hypr/scripts/ocr.sh) | Screen-region OCR (tesseract → clipboard) and translation (translate-shell → translation overlay) (D-132) |
| [`common/config/hypr/.config/hypr/scripts/record.sh`](../../common/config/hypr/.config/hypr/scripts/record.sh) | wf-recorder start/stop with region/full screen and optional audio; writes `recording.json`; notifies the saved path (D-133) |
| [`common/config/hypr/.config/hypr/modules/keybinds.lua`](../../common/config/hypr/.config/hypr/modules/keybinds.lua) | Phase 7 keybinds: Super+Comma settings, Super+Shift+W wallpaper, Ctrl+Super+Shift+D dark/light, Super+Shift+X OCR, Super+Shift+T translate, Super+Shift+R recording |
| [`common/config/hypr/.config/hypr/modules/autostart.lua`](../../common/config/hypr/.config/hypr/modules/autostart.lua) | Starts the shell (which draws the wallpaper from D-201) and `session-apply.sh` with the session |
| [`common/config/hypr/.config/hypr/modules/rules.lua`](../../common/config/hypr/.config/hypr/modules/rules.lua) | Dots-style `hl.layer_rule` blur for the Quickshell layer namespaces, including `quickshell-panel` (the control center sidebar) and `quickshell-bar` (D-172) |
| [`common/config/theme/`](../../common/config/theme) | `theme` stow package (amended, D-131): GTK `settings.ini` files keep only icon/cursor theme names; static Qt configs removed (now generated live by `theme-apply.sh`) |
| [`shell/PanelHost.qml`](../../common/config/quickshell/.config/quickshell/shell/PanelHost.qml) | Panel host replacing `PanelPlaceholder.qml`: the control center renders as the dots-hyprland right sidebar (445 px layer-0 surface, 5 px margins, 19 px radius, no header, D-172), while Wi-Fi/Bluetooth/audio/display stay anchored popups below the bar; keeps SHELL-2 behaviour and grants keyboard focus only for the Wi-Fi password prompt (D-126/D-127) |
| [`shell/ControlCenter.qml`](../../common/config/quickshell/.config/quickshell/shell/ControlCenter.qml) | Dots-hyprland `ii` right-sidebar control center body (D-172): system row (uptime + reload/settings/power), quick sliders, quick toggles + power-profile chips, notifications card with status row, media card, calendar (CC-1…6, POWER-2, MEDIA-4); no battery card since D-178; no session card since D-182 — the power button opens the session screen |
| [`shell/BatteryTooltip.qml`](../../common/config/quickshell/.config/quickshell/shell/BatteryTooltip.qml) | Tooltip on the bar battery indicator (D-178, D-344): dots `StyledPopup` window in the look of our panels, next to the bar and centred on the indicator — header with the state, time to empty/full, charging/discharging rate and battery health (BAR-11, POWER-4) |
| [`shell/QuickSlider.qml`](../../common/config/quickshell/.config/quickshell/shell/QuickSlider.qml) | Dots `QuickSlider` wrapper over the shared M3 slider (configuration M): 30 px track radius 9, 39 px handle 3 px (1.5 pressed), 20 px icon near the right end (clickable mute), optional secondary icon at 30 % (`wb_twilight` for brightness), divider gaps, stop dots and tooltip (CC-3, D-172, D-175) |
| [`shell/QuickToggle.qml`](../../common/config/quickshell/.config/quickshell/shell/QuickToggle.qml) | Dots AndroidQuickToggleButton: 56 px rows, 2/1 column spans, alt-action expanded toggles keep the layer-2 background with a primary icon box, pressed radius 17, name + status text, extra action from the text area (CC-2, D-170 entries, D-172, D-175) |
| [`shell/CalendarCard.qml`](../../common/config/quickshell/.config/quickshell/shell/CalendarCard.qml) | Dots BottomWidgetGroup/CalendarWidget bottom card: collapsible, Monday-first 6 × 7 grid of 38 px day cells, 50 px collapsed date row, month arrows/month pill with shifted-month prefix, today primary (D-172, D-175) |
| [`shell/Osd.qml`](../../common/config/quickshell/.config/quickshell/shell/Osd.qml) | Dots OsdValueIndicator OSD (D-175): 180 px layer-0 pill inside a 10 px elevation margin, icon box with brightness scaling/rotation, name + value row, dots progress bar, 1.5 s dismiss (OSD-1…3) |
| [`shell/MediaControls.qml`](../../common/config/quickshell/.config/quickshell/shell/MediaControls.qml) | Media card with dots StyledProgressBar (secondary-container remainder + gap + stop dot) and 44 px play/pause (primary rounded square playing / secondary-container pill paused) (MEDIA-1…4, D-175) |
| [`shell/WifiMenu.qml`](../../common/config/quickshell/.config/quickshell/shell/WifiMenu.qml), [`BluetoothMenu.qml`](../../common/config/quickshell/.config/quickshell/shell/BluetoothMenu.qml), [`AudioMenu.qml`](../../common/config/quickshell/.config/quickshell/shell/AudioMenu.qml) | The three bar menus (WIFI, BT, AUDIO; D-127…D-129) |
| [`shell/DisplayPage.qml`](../../common/config/quickshell/.config/quickshell/shell/DisplayPage.qml) | Display page of the settings window (DISP; D-130, D-327; was the popup `DisplayMenu.qml`) |
| [`shell/WallpaperSelector.qml`](../../common/config/quickshell/.config/quickshell/shell/WallpaperSelector.qml) | Wallpaper thumbnail grid overlay (THEME-1/4) |
| [`shell/settings.qml`](../../common/config/quickshell/.config/quickshell/shell/settings.qml), [`ShellSettings.qml`](../../common/config/quickshell/.config/quickshell/shell/ShellSettings.qml) | Standalone settings window (SETTINGS-1…5; real Hyprland floating `ApplicationWindow` since D-202, launched with `qs -p`), 8 dots-hyprland pages (D-188) styled as the dots settings window (nav rail, FAB, surfaceContainerLow card, page transition — D-189), and its persisted JSON state (D-134) |
| [`shell/shared/ConfigSection.qml`](../../common/config/quickshell/.config/quickshell/shell/shared/ConfigSection.qml) + `ConfigSubsection`, `ConfigRow`, `ConfigSwitch`, `ConfigSpinBox`, `ConfigSelectionArray`, `ConfigSlider`, `ConfigButton`, `FilledTextField`, `NoticeBox` | Dots-hyprland settings widget ports (D-189): section/subsection headings, switch and spin-box rows, pill selection groups, XS slider row, 35 px buttons, filled text field and the primaryContainer notice box |
| [`shell/TranslationOverlay.qml`](../../common/config/quickshell/.config/quickshell/shell/TranslationOverlay.qml), [`RecordingChooser.qml`](../../common/config/quickshell/.config/quickshell/shell/RecordingChooser.qml), [`RecordingIndicator.qml`](../../common/config/quickshell/.config/quickshell/shell/RecordingIndicator.qml) | Translation result overlay (OCR-2), recording chooser and recording indicator (REC-1/2) |
| [`shell/ShellState.qml`](../../common/config/quickshell/.config/quickshell/shell/ShellState.qml), [`shell.qml`](../../common/config/quickshell/.config/quickshell/shell/shell.qml), [`shell/Clock.qml`](../../common/config/quickshell/.config/quickshell/shell/Clock.qml) | Phase 7 state (overlays `wallpaper`/`translation`/`record` — `settings` is the standalone `settings.qml` window since D-202, `panelKeyboardFocus`, recording + translation files, `setBarFloating`, `setDark`/`toggleTheme` + appearance apply), IPC (`open`, new `toggle` cases, `state` with `recording=`/`focus=`), 12/24-hour clock |
| [`shell/shared/Theme.qml`](../../common/config/quickshell/.config/quickshell/shell/shared/Theme.qml), [`Tokens.js`](../../common/config/quickshell/.config/quickshell/shell/shared/Tokens.js) | Live palette merge with derived container roles, live `fontScale`/`reduceMotion`/`highContrast`/`transparency` from `settings.json`, `Theme.fs()`/`Theme.motion()`, `contrastRoles`/`deriveRoles`, new size tokens |
| [`shell/shared/MenuRow.qml`](../../common/config/quickshell/.config/quickshell/shell/shared/MenuRow.qml), [`TextField.qml`](../../common/config/quickshell/.config/quickshell/shell/shared/TextField.qml), [`Switch.qml`](../../common/config/quickshell/.config/quickshell/shell/shared/Switch.qml), [`Slider.qml`](../../common/config/quickshell/.config/quickshell/shell/shared/Slider.qml) | Shared interactive row, text input, and controlled switch/slider (`Switch`/`Slider` no longer write their own bound value); `Slider` is the dots `StyledSlider` port (configurations XS…XL, divider gaps, stop dots, tooltip) and `Switch` the dots `StyledSwitch` (39 × 24, 18/12/21 px thumb) — D-175 |
| [`common/scripts/control-center.sh`](../../common/scripts/control-center.sh) | Phase 7 installer (packages, stows, bundled wallpapers, state defaults, first palette/appearance; idempotent) |
| [`common/scripts/verify-control-center.sh`](../../common/scripts/verify-control-center.sh), [`common/scripts/control-center-checks.sh`](../../common/scripts/control-center-checks.sh) | Automated static + live verification and the interactive checks (`evidence cc wifi display audio bluetooth theme ocr rec settings`) |
| [`install.sh`](../../install.sh), [`verify.sh`](../../verify.sh) | Phase 7 runs after Phase 6 / is verified after Phase 6 |
| [`common/scripts/qml-lint.sh`](../../common/scripts/qml-lint.sh) | QML linter (D-141): built-in checks (braces, D-140 stray suffix, `Tokens.*` references) plus Qt `qmllint` over a staging copy that mirrors deployment; `--strict`, `--require-qt`, `--no-qt`, `--staged`; honours `NO_REPORT=1` |
| [`common/config/quickshell/.config/quickshell/.qmllint.ini`](../../common/config/quickshell/.config/quickshell/.qmllint.ini) | qmllint severity settings (D-141): bug-finding categories at warning, `UnqualifiedAccess`/`LintPluginWarnings` info, `CompilerWarnings` disable |
| [`.githooks/pre-commit`](../../.githooks/pre-commit) | Pre-commit hook (D-141): runs `qml-lint.sh` when Quickshell QML is staged (`git config core.hooksPath .githooks`; mode 755 because git needs the executable bit) |
| [`common/config/quickshell/.config/quickshell/shell/shared/qmldir`](../../common/config/quickshell/.config/quickshell/shell/shared/qmldir) | Type declarations for the `shared/` module (D-144): `singleton Theme` plus the shared widgets so qmllint/qmlls resolve them; `qml-lint.sh` fails when a `shared/*.qml` is missing |

## Decisions (D-125…D-145, D-172, D-175, D-176, D-178, D-183)

Full text in the [decision register](../what/decisions.md). Summary:

| Decision | Choice |
| --- | --- |
| D-125 | Phase 7 layout: `control-center.txt`, new shell QML + shared helpers, `matugen` stow package, bundled wallpapers, five new hypr scripts + `hyprpaper.conf`, `control-center.sh` / `verify-control-center.sh` / `control-center-checks.sh`, wired into `install.sh`/`verify.sh` |
| D-126 | `PanelHost.qml` + `ControlCenter.qml`: CC-1…6, power-profile chips, media card, inline logout/reboot/shutdown confirmation; controlled shared `Switch`/`Slider` |
| D-127 | Wi-Fi menu on `Quickshell.Networking`: radio switch, sorted live network list with periodic rescan, inline password prompt (`connectWithPsk`, show password, inline failures/retry), disconnect/forget, Ethernet status; prompt is the only panel that takes keyboard focus (`ShellState.panelKeyboardFocus`) |
| D-128 | Bluetooth menu on `Quickshell.Bluetooth`: adapter switch, paired devices connect/disconnect, Scan (`discovering`) + discovered devices Pair with inline feedback/errors |
| D-129 | Audio menu on `Quickshell.Services.Pipewire`: sink/source lists, active marked, click sets preferred default, volume/mute sliders synced live (hotplug) |
| D-130 | Display menu: `hyprctl -j monitors all` polling, per-output enable/mode/scale/position/mirror/brightness, `monitors.json` state, `display-apply.sh` via `hyprctl eval hl.monitor` (Lua), `session-apply.sh` at login → persistence (D-43) |
| D-131 | `hyprpaper` + generated state config; `matugen` templates + derived roles + Pillow vibrancy; `theme-apply.sh` applies appearance (Hyprland accent, gsettings, **generated** qt5ct/qt6ct configs) — amends D-98: static Qt configs removed from stow, GTK `settings.ini` trimmed to icon/cursor theme; `hyprland.sh`/`verify-hyprland.sh` updated |
| D-132 | `ocr.sh` + tesseract + translate-shell + `TranslationOverlay.qml`; Super+Shift+X copies OCR text, Super+Shift+T (new binding in `keybinds.md`) translates to `ocrTargetLang` in the overlay |
| D-133 | `record.sh` (wf-recorder, region/full, optional `--audio`, timestamped MP4, `recording.json`, notification) + `RecordingChooser.qml` + `RecordingIndicator.qml`; Super+Shift+R opens the chooser or stops |
| D-134 | `ShellSettings.qml` + `settings.json`; `Settings.qml` searchable categories (shell/Hyprland, touchpad/keyboard, date & time, default apps, accessibility, About); live application through Theme (`fs`/`motion`/`contrastRoles`/transparency), `session-apply.sh --settings` (`hyprctl eval hl.config`), `timedatectl`, `xdg-mime`; overlay takes keyboard focus for search |
| D-135 | Verification plumbing: `verify-control-center.sh` (static + live) and `control-center-checks.sh` (dated reports); `verify-shell.sh` PanelHost update; `verify-hyprland.sh` D-131 adjustment; device run pending |
| D-136 | Dependency-list bug from the first device run: `python-pil` is the Debian name — Arch ships Pillow as `python-pillow`. `control-center.sh` runs `pacman -S` under `set -euo pipefail`, so the unknown target aborted the whole transaction and no Phase 7 package was installed (27 cascade FAILs in `verify-control-center.sh`, 194 PASS). Fixed in `control-center.txt` and the docs; no script change |
| D-137 | `control-center.sh` pacman preflight (`--verbose`/`VERBOSE=1` adds `--debug`): prints lock state + holder, nameservers, and a 5 s DNS + TCP probe of the first five configured mirrors before syncing, exiting with fix hints when no mirror is reachable (mirror/DNS stall after the lock was cleared); `SKIP_PACMAN_PREFLIGHT=1` skips the probe |
| D-138 | Preflight refinement after the 2026-12-29 15:29 run reported false DNS failures (curl 404 on `/core.db` was the expected wrong path — the real one is `/core/os/x86_64/core.db`, 200): DNS timeout 10 s with TIMEOUT/NXDOMAIN distinction, HTTP `core.db` probe via `curl --range 0-0` (TCP fallback), >30-mirror note. Root cause on the Dell: a dead first nameserver slows every lookup and the 425-entry mirrorlist makes pacman walk them one by one |
| D-139 | matugen 4.0+ colour-picker prompt: `theme-apply.sh` passes `--source-color-index 0` (non-interactive dominant colour) and prints matugen's error on failure; `verify-control-center.sh` prints the last `shell.log` lines when the shell is down. Device run 2026-12-29 16:21 (on the fixed Wi-Fi, 225 PASS / 5 FAIL: palettes, shell process/IPC, hyprpaper) — palette failures fixed by this; the shell being down is still under diagnosis |
| D-140 | Why the bar disappeared: `Cheatsheet.qml` carried two corrupted tokens from the Phase 7 `Theme.fs(...)` edit — `Theme.fs(Tokens.fontSizeLarge)r` (line 249) and `Theme.fs(Tokens.fontSizeSmall)est` (line 258), leaving the QML parser at `Expected token ','` and failing the whole config (`Failed to load configuration` → shell exits, bar gone). Fixed to `Tokens.fontSizeLarger` / `Tokens.fontSizeSmallest`; `verify-shell.sh` and `verify-control-center.sh` now fail on a stray suffix glued after a call. (The separate `Quickshell built against Qt 6.12.0 / system 6.12.1` warning is an Arch package rebuild lag, tracked since D-124, not the cause.) |
| D-141 | QML lint in the repo, at commit time and in `verify.sh`: `qml-lint.sh` — built-in checks (balanced braces, D-140 stray suffix with the bracket class fixed to `[];},]`, `Tokens.*` references against `shared/Tokens.js`) and `qmllint` (qt6-declarative) over a staging copy that mirrors deployment (greeter `shared/Tokens.js` staged, `.qmllint.ini` applied), errors always fail, `--strict` adds warnings, `--require-qt` for `verify.sh`; `.qmllint.ini` categories; `.githooks/pre-commit` (`git config core.hooksPath .githooks`). Real qmllint run on the Dell pending |
| D-142 | hyprpaper active-wallpaper checks rejected an IPC error reply | `hyprctl hyprpaper listactive` writes its connection error to stdout, so both `verify-control-center.sh` and `control-center-checks.sh` passed on `error: can't send: failed to connect to hyprpaper`; now an error reply is rejected and the reply must name an existing file; `theme-apply.sh`'s guard inspects the reply too |
| D-143 | Interactive checks 62/6: `~` wallpaper folder + recorder diagnostics | `setWallpaperDir` expands `~`/`~/` to `$HOME` and strips a trailing slash (placeholder suggested `~/Pictures/Wallpapers`, `sh` does not expand it); selector snippet expands `~` defensively; `record.sh` logs wf-recorder output to state `wf-recorder.log` and reports the reason via stderr/notification (chooser error line) instead of swallowing it; `verify-control-center.sh` checks both |
| D-144 | Real `qmllint` baseline on the Dell | Qt 6-only `find_qmllint` (Arch's `/usr/bin/qmllint` is Qt 5 and rejected `: void`), `.qmllint.ini` with real category names + `Syntax=error`, new `shell/shared/qmldir` (Theme singleton + shared widgets, checked by the linter), QML fixes (`Switch`/`Slider` `enabled` override, `BarWindow` id shadow, layout `width`/`height`); empty `quickshell-hyprland.qmltypes` noted (372 warnings, 0 errors) — `--strict` still off |
| D-145 | Phase 7 close-out device run: battery fraction, BT discovery, `display-apply` IFS, hyprpaper 0.8 config, polkit dir, CC-6 Lock wording | `UPowerDevice.percentage` × 100 in `BatteryProfile.qml`/`ControlCenter.qml`; `BluetoothMenu.startDiscovery()` runs on adapter change and only when enabled; `display-apply.sh` uses the 0x1f field separator (tab IFS collapsed empty `position`); `theme-apply.sh` writes hyprpaper 0.8 blocks with `monitor` first and an unquoted path; `greeter.sh` keeps `/etc/polkit-1/rules.d` 0755 and `verify-greeter.sh` falls back to `sudo -n cat`; CC-6 text scopes Lock to Phase 9 (IDLE-3/4). `verify-control-center.sh` 249/0, all interactive sections PASS; defaults restored (`monitors.json` removed, blur true) → `verify-hyprland.sh` 73/0 |
| D-172 | Dots-hyprland control center parity (supersedes D-21) | Control center rebuilt as the dots `ii` right sidebar: full-height layer-0 surface (460 px window → 445 px surface, 5 px top/bottom/right margin, 10 px elevation margin left, 19 px radius), blurred behind via new `rules.lua` layer rules; `PanelHost` renders the sidebar for `control` and keeps the anchored popups for Wi-Fi/Bluetooth/audio/display; `ControlCenter.qml` composed like dots `SidebarRightContent` — uptime pill + reload/settings/power system row, `QuickSlider` M3 sliders (brightness/volume/mic, icon click mutes), `QuickToggle` Android-style grid (Wi-Fi, Bluetooth, DND, History, Dark Mode, Audio output, Wallpaper, Displays + Saver/Balanced/Performance chips; expanded toggles open their panel from the text area), notifications card with DND/count/Clear all status row, media card, compact battery card, collapsible `CalendarCard` and session actions with inline confirmation; layer-3 surface roles added to the token module; `verify-control-center.sh` 260/0, `verify-hyprland.sh` 76/0, `verify-shell.sh` 251/0, `verify-idle.sh` 95/0, `qml-lint.sh` 5/5 (0 errors) on the Dell — interactive `control-center-checks.sh cc` run pending |
| D-175 | Dots-hyprland slider/widget parity audit | `shared/Slider.qml` ported from dots `StyledSlider` (configuration track widths, split fill/track, unsharpen corners, dividers, stop dots, tooltip, smoothed value); `QuickSlider` uses configuration M with dots icons and `wb_twilight`; brightness slider is the dots hybrid brightness/hyprsunset-gamma control (hyprsunset added to `control-center.txt`, daemon started on demand with IPC retry); Audio/Display/Settings sliders moved to dots configurations S/S/XS; `Switch` → dots `StyledSwitch`; `QuickToggle` → dots `AndroidQuickToggleButton` behaviour (alt-action expanded layer-2 bg, pressed radius, no outer card); `CalendarCard` → dots 38 px day cells and 50 px collapsed row; `MediaControls` → dots progress bar and 44 px play/pause; `Osd.qml` → dots `OsdValueIndicator`; `verify-control-center.sh` **270/0**, `verify-shell.sh` **257/0**, `qml-lint.sh --require-qt` 5/5 — see [D-175 section](#dots-hyprland-widget-parity-review-d-175) |
| D-178 | Battery tooltip on the bar, no control-center battery card | Removed the compact battery card from `ControlCenter.qml` and ported dots-hyprland `BatteryPopup` as `BatteryTooltip.qml` (hover on `BatteryProfile`: time to empty/full, charge/discharge rate, health) — see [Battery tooltip on the bar (D-178)](#battery-tooltip-on-the-bar-d-178) |

## State files

All runtime state stays in `~/.config/quickshell-state/` (never in the stowed repo tree, D-112):

| File | Owner | Content |
| --- | --- | --- |
| `settings.json` | `ShellSettings.qml`, `theme-apply.sh` (wallpaper field) | transparency, blur, blurSize (D-322), blurWindows (D-319), settingsWindowMode (D-323), transparencyAuto, transparencyAmount (D-320), reduceMotion, highContrast, fontScale, cursorSize, clock24, wallpaperDir, wallpaper, ocrTargetLang, touchpadTapToClick, touchpadNaturalScroll, sensitivity, repeatRate, repeatDelay |
| `monitors.json` | `DisplayPage.qml` → `display-apply.sh` | `{"outputs":{"<name>":{"enabled","mode","position","scale","mirror"}}}` — absent output = config default rule |
| `recording.json` | `record.sh` | `{"recording","mode","audio","path","started"}` (written in place) |
| `translation.json` | `ocr.sh` | `{"text","target","source"}` (written in place) |
| `settings.json` background keys | `ShellSettings.qml`, `theme-apply.sh` (wallpaper) | `bg*` parallax/clock/cookie/digital/quote/weather keys and `weather*` service keys; the shell Background layer reads `wallpaper` (D-201 — hyprpaper state removed) |
| `shell.json` | `ShellState.setBarFloating` | `{"barStyle":"floating"|"solid"}` (D-115) |
| `theme`, `dnd` | `Theme.qml`, `ShellState` | dark/light and DND (Phase 6) |
| `device.json` | `DeviceState.qml` | `{"session","nightLight","gamma","bluetooth"}` (D-307) |
| `settings.json.bak`, `settings.json.corrupt` | `ShellSettings.qml` | last settings that loaded correctly; the unreadable file, if there was one (D-307) |

Generated appearance: `~/.cache/quickshell/palette-{dark,light}.json` (matugen roles + `vibrancy`), `~/.config/qt{5,6}ct/qt*ct.conf` (generated by `theme-apply.sh`, D-131), gsettings (`color-scheme`, `gtk-theme`, cursor/font/contrast).

## Procedure (on the installed system)

From the repo checkout, as your normal user (inside the session after Phase 6 is running):

1. Install and deploy (add `--verbose` / `VERBOSE=1` for pacman diagnostics — preflight of lock, DNS and mirror reachability, and `pacman --debug` — D-137):

   ```bash
   bash install.sh        # Phases 1–7 in order
   # or, from an existing installation:
   bash common/scripts/control-center.sh --verbose
   ```

   Installs `control-center.txt`, stows `quickshell`, `hypr`, `matugen` and `theme` (removing old Qt stow symlinks), copies the bundled wallpapers to `~/.local/share/wallpapers`, creates the state defaults, generates the first palette with matugen for `aurora.png` and applies the appearance. Writes `docs/reports/<date>-control-center.txt`. Log out and back in (or `hyprctl reload; hyprpaper >/dev/null 2>&1 &; bash ~/.config/hypr/scripts/session-apply.sh`) so the new keybinds, hyprpaper and session-apply start.

2. Inside the session, run the automated checks:

   ```bash
   bash common/scripts/verify-control-center.sh
   # or: bash verify.sh   (Phases 1–7; live checks run inside the session)
   ```

   Static checks cover packages, tools/services, stow links, script syntax and patterns, state JSON, generated palettes, wallpaper set, generated qt6ct, QML structure and every CC/WIFI/DISP/AUDIO/BT/THEME/OCR/REC/SETTINGS requirement, keybinds and autostart. Live checks cover shell IPC (`open`, new toggles, `state` recording/focus), hyprpaper + active wallpaper, gsettings scheme vs theme state, and the menu data sources (`hyprctl`, `wpctl`, `nmcli`, `bluetoothctl`, `brightnessctl`). Saves `docs/reports/<date>-verify-control-center.txt`.

3. Run the interactive checks:

   ```bash
   bash common/scripts/control-center-checks.sh
   # or sections, e.g.:
   bash common/scripts/control-center-checks.sh evidence cc wifi theme settings
   ```

   `evidence` is automated; the other sections (`cc wifi display audio bluetooth theme ocr rec settings`) print steps and record `p`/`f`/`s` answers. Saves `docs/reports/<date>-control-center-checks.txt`.

4. Fix anything the device run exposes (new decisions go to the decision register, `verify-shell.sh`/`verify-control-center.sh` checks stay in sync), commit the reports, and record the outcome in the roadmap below this note.

## QML lint (D-141)

```bash
bash common/scripts/qml-lint.sh            # built-in checks + qmllint
bash common/scripts/qml-lint.sh --strict   # warnings fail too
bash common/scripts/qml-lint.sh --no-qt    # built-in checks only (no Qt host)
NO_REPORT=1 bash common/scripts/qml-lint.sh
```

`qml-lint.sh` runs anywhere (it needs no Arch system state): the built-in checks (balanced braces, the D-140 stray-suffix lookahead, every `Tokens.*` reference against `shared/Tokens.js`) and, when `qmllint` is installed (qt6-declarative; `/usr/lib/qt6/bin/qmllint` is found even when not on `PATH`), Qt's linter over a temporary staging copy that mirrors deployment — `shell/`, `greeter/` and `shell/shared` copied into `greeter/shared` — with `.config/quickshell/.qmllint.ini` applied and diagnostics mapped back to repo paths. Errors (syntax, type) always fail; warnings are printed and only fail with `--strict`. `verify.sh` runs it with `--require-qt` after the Phase 7 checks.

To catch QML errors at commit time, enable the versioned hook once per clone:

```bash
git config core.hooksPath .githooks
```

`.githooks/pre-commit` is executable (mode 755) because git only runs hooks with the executable bit (D-13 otherwise keeps scripts mode 644 and run via `bash`). It lints only when Quickshell QML is staged; `QML_LINT_STRICT=1 git commit …` adds `--strict`, `git commit --no-verify` bypasses. In an editor, `.qmllint.ini` in the config root is picked up by `qmlls`/`qmllint` automatically (VS Code Qt QML extension or any LSP client pointed at `qmlls6`).

### Tuning `.qmllint.ini`

The first real `qmllint` run on the Dell (2026-12-29, Qt 6.12.1, quickshell 0.3.2-1) is the baseline (D-144): 0 errors in 49 files, 372 warnings, all reported but not failing:

| Category | Count | Notes |
| --- | --- | --- |
| `missing-property` | 201 | cascades from the empty `quickshell-hyprland.qmltypes` (`ShellState.*`); the package has no Hyprland type info |
| `block-scope-var-declaration` | 142 | `var` inside JS blocks in the hand-written QML functions — use `let`/`const` |
| `uncreatable-type` | 14 | `PanelWindow` (Quickshell Wayland window) is window-derived in the qmltypes |
| `import` | 11 | `Quickshell.Hyprland` (empty qmltypes) plus unrelated imports |
| `unresolved-type` | 2 | `BluetoothAdapter` (same qmltypes gap) |
| `incompatible-type` | 2 | `Connections { target: ShellState }` singleton binding |
| `unqualified` / `unused-imports` | 154 / 8 | info-level: `QualifiedAccess` style not followed everywhere |

`--strict` is deliberately off: clear the `BlockScopeVarDeclaration` backlog first, and re-check once a quickshell package ships real Hyprland qmltypes (the linter prints a NOTE while the file is empty). Then set `QML_LINT_STRICT=1` in the hook and `--strict` in `verify.sh`.

## Recovery

After pulling commits that add or rename QML files, re-run `bash common/scripts/control-center.sh` before restarting the shell: stow links files individually, so a new type such as `TranslationOverlay` stays unlinked until the package is restowed ("TranslationOverlay is not a type" in the popup or `~/.config/quickshell-state/shell.log`). `verify-control-center.sh` checks the stow links and catches this.

The session stays usable if the shell misbehaves: `pkill -f shell-start.sh; pkill -f 'quickshell -c shell'` then `bash common/scripts/control-center.sh` redeploys; QML errors appear in `~/.config/quickshell-state/shell.log`. If a display change leaves you without a usable output, switch VT (Ctrl+Alt+F2), log in as your normal user, delete or edit `~/.config/quickshell-state/monitors.json` and run `bash ~/.config/hypr/scripts/session-apply.sh --display`, or remove the entry. If the palette looks wrong, `bash ~/.config/hypr/scripts/theme-apply.sh --palette <wallpaper>` regenerates it; without the palette files the built-in dark/light baseline is used. Recording: `bash ~/.config/hypr/scripts/record.sh stop`; translation output is in `~/.config/quickshell-state/translation.json`.

## Outcome (device run 2026-12-29)

All Phase 7 checks pass on the Dell Latitude 5300 (commit `fa0dca2` + D-144/D-145):

| Check | Result | Report |
| --- | --- | --- |
| `verify-control-center.sh` | **249 PASS / 0 FAIL** | `docs/reports/2026-12-29-verify-control-center.txt` |
| `control-center-checks.sh` sections | cc 6/6, wifi 6/6, display 5/5, audio 5/5, bluetooth 4/4, theme 5/5, ocr 3/3, rec 3/3, settings 8/8, evidence 23 | `2026-12-29-control-center-checks-cc.txt`, `…-bluetooth.txt`, `…-theme-rec.txt`, `…-evidence.txt`, and the 17:55 full run `2026-12-29-control-center-checks.txt` |
| `qml-lint.sh --require-qt` | 5/5 (qmllint 0 errors, 372 warnings — D-144) | `docs/reports/2026-12-29-qml-lint.txt` |
| `verify-shell.sh` | 216 PASS / 0 FAIL | `docs/reports/2026-12-29-verify-shell.txt` |
| `verify-hyprland.sh` | 73 PASS / 0 FAIL | `docs/reports/2026-12-29-verify-hyprland.txt` |

Notes from the run: CC-6 **Lock** runs `loginctl lock-session`, which shows nothing until `hyprlock` exists in Phase 9 (IDLE-3/IDLE-4) — CC-6 is recorded for logout/suspend/reboot/shutdown and Lock is deferred, like MEDIA-1…4 (D-124). **Phase 9 follow-up (D-165):** hyprlock is installed, but the first Phase 9 guided run showed the control center's Lock and Suspend doing nothing: the action ran through an in-panel `Process` that was destroyed when `ShellState.closePanel()` unloaded the panel body; all session actions now use `Quickshell.execDetached([...])` (CC-6 Lock/Suspend now work). The interactive display/Settings tests left `monitors.json` at 48 Hz/scale 1.25 and blur off; the defaults were restored (`monitors.json` removed, blur true) so the Phase 4 checks pass again. `matugen` palettes contain the Material 3 roles (`primary`, `surface`, … and `vibrancy`) with the installed matugen 4.2.0; `hyprctl eval hl.monitor`/`hl.config` accepted the runtime changes on Hyprland 0.57; the `Quickshell.Networking`/`Bluetooth`/Pipewire menus were exercised by the interactive sections.

## Dots-hyprland control-center parity (D-172)

**Date:** 2026-12-30 — user request “I need the control center to match
dots-hyprland”. Supersedes D-21 / the anchored control-center panel (CC-1); the
Wi-Fi, Bluetooth, audio and display menus keep their anchored popup geometry.

**What changed**

- **Right sidebar geometry (dots `SidebarRight`):** `PanelHost.qml` renders the
  `control` panel as a full-height layer-0 surface on the right edge — 460 px
  window, 445 px surface (5 px top/bottom/right margin, 10 px elevation margin
  left), 19 px radius, 1 px `colLayer0Border`, no header. Click-outside scrim,
  Esc through the global shortcut and `WlrKeyboardFocus.None` are unchanged
  (SHELL-2; the Wi-Fi password prompt still takes focus, WIFI-3).
- **Blur:** `common/config/hypr/.config/hypr/modules/rules.lua` (required from
  `hyprland.lua` after `decoration`) adds dots `hl.layer_rule` blur behind the
  bar and — with `ignore_alpha = 0.5` — behind the control center sidebar and
  the dock (D-173: both are full-screen layer windows, so a plain blur would
  blur the whole screen).
  - **D-173 regression note:** the first version of `rules.lua` applied plain
    `blur = true` to every `quickshell-*` namespace. Hyprland blurs the entire
    layer window geometry, and the dock window is a full-screen masked layer
    (D-157) that is always visible, so the whole screen stayed blurred
    underneath the control center, pointer and OSD. `ignore_alpha = 0.5` makes
    Hyprland skip pixels below the alpha threshold — the transparent scrim and
    the masked-out dock area — so only the painted dock/sidebar surfaces are
    blurred. The overlays that were never blurred before D-172 are left
    unruled. `verify-hyprland.sh` guards against a plain-blur full-screen
    namespace returning.
- **`ControlCenter.qml` (dots `SidebarRightContent`):**
  - system row: uptime pill (“Up 1h, 37m”, `/proc/uptime`, dots
    `DateTime.uptime` format) + 40 px reload / settings / power circle buttons
    (power opens the full-screen session screen, CC-6, D-182);
  - `QuickSlider.qml`: dots M3 configuration M sliders — 30 px track radius 9,
    39 px handle 3 px (1.5 while dragging), 20 px icon inside the track moving
    onto the fill at ≥ 90 %, percent tooltip on drag; brightness, output volume
    and microphone, with the volume/mic icon clickable for mute (CC-3);
  - `QuickToggle.qml`: dots Android-style grid — 56 px rows, 6 px gaps/padding,
    4 columns default (configurable 1–8 in Settings → Interface → Sidebars →
    Quick toggles, D-224; dots defaults to 5),
    2/1 spans, radius 23 when on / height/2 off, 44 px layer-3 icon box with
    filled icon, name + status text. Rows: Wi-Fi, Bluetooth, DND, History |
    Dark Mode, Audio output, Wallpaper, Displays. Wi-Fi/Bluetooth/Audio are
    expanded toggles with an extra action: the icon toggles, the text area opens
    the matching panel (dots behaviour, D-170 entries). The power-profile
    chips (Saver / Balanced / Performance) sit below the grid (CC-2, POWER-2);
  - notifications card: `ShellState.history.slice(0, 30)` list matching the
    history panel entries, dots “Nothing” placeholder and the 36 px status row
    (DND toggle, “N notifications”, Clear all — CC-5);
  - `MediaControls` card (MEDIA-4), `CalendarCard.qml`
    (collapsible, Monday-first 6 × 7 grid of 30 px cells, month arrows/month
    pill, today primary; collapsed date row by default so the notification list
    keeps room on 1080p); no session card (D-182: the power button opens the
    session screen; the session actions and their confirmation dialog live
    there — SESS-1, D-41);
  - no battery card (D-178): battery details are the hover tooltip on the bar
    battery indicator (`BatteryTooltip.qml`);
  - `Tokens.js`: `controlSidebar*` / `controlSlider*` / `controlToggle*` /
    `controlCalendar*` metrics and layer-3 roles (`colLayer3`,
    `colLayer3Hover/Active`, `colOnLayer3`, `colLayer3Border`).
- **Guided checks:** `control-center-checks.sh cc` steps and questions now
  describe the sidebar, toggles, sliders, notification status row, calendar and
  session actions; the interactive run at the machine is pending.

**Verification on the Dell Latitude 5300 (2026-12-30)**

| Check | Result | Report |
| --- | --- | --- |
| `verify-control-center.sh` | **260 PASS / 0 FAIL** | `docs/reports/2026-12-30-verify-control-center.txt` |
| `verify-hyprland.sh` | **78 PASS / 0 FAIL** (76 after D-172 + 2 `ignore_alpha` guards from D-173) | `docs/reports/2026-12-30-verify-hyprland.txt` |
| `verify-shell.sh` | **251 PASS / 0 FAIL** | `docs/reports/2026-12-30-verify-shell.txt` |
| `verify-idle.sh` | **95 PASS / 0 FAIL** | `docs/reports/2026-12-30-verify-idle.txt` |
| `qml-lint.sh --require-qt` | 5/5 (qmllint 0 errors, 496 warnings — new QML adds warnings, no errors) | `docs/reports/2026-12-30-qml-lint.txt` |

Live checks: shell loads/auto-reloads cleanly, sidebar renders with frosted
blur on 1920 × 1080, calendar collapsed and expanded screenshots verified,
month grid correct for December 2026 (today 30 highlighted). Interactive
`control-center-checks.sh cc` run is pending — the agent cannot click through
touch/mouse interactions; it was verified statically and visually only.

`verify-greeter.sh` reports 94/1 after the token addition until the deployed
greeter `shared/Tokens.js` copy is refreshed: run
`sudo bash common/scripts/greeter.sh` (password prompt at the terminal — user
step, as in D-170) and re-run `verify-greeter.sh`.

## Dots-hyprland widget parity review (D-175)

**Date:** 2026-12-30 — user request “the sliders like the one for the
brightness in the Control Center are not the same as dots-hyprland. Please fix.
Please review all UI components.”

**What changed**

- **Shared Material 3 slider (`shared/Slider.qml`):** controlled port of dots
  `StyledSlider` — configuration = track width (XS 12, S 18, M 30, L 42, XL 72),
  3 px handle (1.5 px pressed), 4 px side margins, fill (primary) / track
  (secondary container) split around the handle and `dividerValues` with 2 px
  unsharpen inner corners, 3 px `stopIndicatorValues` dots, value smoothing
  (SmoothedAnimation velocity 650), 10 × 5 px tooltip while dragging. One
  shared implementation for every slider; still controlled (`moved`/`released`/
  `committed`, no internal value assignment).
- **Quick sliders (`QuickSlider.qml`):** configuration M wrapper with dots'
  20 px icons (right end → on the fill at ≥ 90 %), optional secondary icon at
  30 % with a divider gap (`wb_twilight`), tooltip override, clickable mute
  icon. Brightness is the dots hybrid control: upper 70 % backlight
  (brightnessctl, minimum 1 % so the panel never blacks out), lower 30 % gamma
  25…100 through `hyprctl hyprsunset gamma`, stop indicator at the backlight
  position when gamma is active, `N%` / `Gamma N%` tooltip. `hyprsunset` was
  added to `common/dependencies/control-center.txt` and installed by
  `control-center.sh`; the QML starts the daemon on demand and retries the IPC
  until its socket is ready.
- **Menus/settings sliders:** `AudioMenu` output/input follow dots
  `VolumeMixerEntry` (36 px mute button + configuration S slider, no persistent
  percentage); `DisplayMenu` brightness is the dots `WindowDialogSlider` row
  (icon + configuration S); `Settings` sensitivity/repeat sliders use
  configuration XS (`ConfigSlider`).
- **Other widgets:** `Switch` = dots `StyledSwitch` (39 × 24, 1.5 px border,
  18/12/21 px thumb); `QuickToggle` = dots `AndroidQuickToggleButton`
  (alt-action expanded keeps layer-2 background + primary icon box, pressed
  radius 17, −2 px text spacing) and the grid sits directly on the layer-0
  sidebar like dots `AndroidQuickPanel`; `CalendarCard` = dots
  `CalendarDayButton` 38 px cells and 50 px collapsed row (“Tuesday, December
  30”, no “Calendar” label, “• ” shifted-month prefix); `MediaControls` = dots
  `StyledProgressBar` (secondary-container remainder, gap, stop dot) and 44 px
  play/pause button; `Osd.qml` = dots `OsdValueIndicator` (180 px pill, 48 px
  tall, 10 px elevation margin, 30 px icon box, brightness icon scales +10 px
  and rotates 180°, name + value row, dots progress bar, bottom margin 40 +
  10 px).
- **Audit of the remaining components:** bar (D-170), fonts (D-171) and control
  center shell (D-172) already had parity; the other overlays (launcher,
  overview, cheatsheet, clipboard, notifications, wallpaper, settings,
  translation, recording, battery alert) were reviewed and already use the
  shared token palette, radii and type; Wi-Fi/Bluetooth/audio/display keep
  their anchored-popup geometry (D-126/D-172) while their controls use the dots
  widgets.
- **Tokens:** slider configuration/margins/dots/tooltip, switch metrics,
  progress bar metrics, OSD metrics, gamma split/limit (D-175).

**Verification on the Dell Latitude 5300 (2026-12-30)**

| Check | Result | Report |
| --- | --- | --- |
| `qml-lint.sh --require-qt` | 5/5 (0 errors) | `docs/reports/2026-12-30-qml-lint.txt` |
| `verify-shell.sh` | **257 PASS / 0 FAIL** | `docs/reports/2026-12-30-verify-shell.txt` |
| `verify-control-center.sh` | **270 PASS / 0 FAIL** | `docs/reports/2026-12-30-verify-control-center.txt` |
| `control-center.sh` | hyprsunset 0.4.0-3 installed, stows clean | `docs/reports/2026-12-30-control-center.txt` |

Shell reload clean; the control center was opened and a 1920 × 1080 screenshot
checked: brightness shows the `wb_twilight` divider at 30 % and the
`light_mode` icon on the fill, volume/mic icons at the right end, dot-separated
track segments, handles at the value, and the quick-toggle grid without a card.
`hyprctl hyprsunset gamma 100` returned `ok` after starting the daemon;
interactive dragging of the gamma zone remains part of
`control-center-checks.sh cc` (pending like D-172).

## Brightness OSD value fix (D-176)

**Date:** 2026-12-30 — reported after the D-175 widget parity work.

The brightness OSD did not update when brightness changed: it always showed
100 % with a full bar. `Osd.qml`, `ControlCenter.qml` and `DisplayMenu.qml` all
parsed `brightnessctl -m` as `device,class,current,max,percent`, but on the
Dell Latitude 5300 it prints `device,class,current,percent,max`
(`intel_backlight,backlight,54000,45%,120000`), so `parseFloat` read `45%` as
max and `current / max` ≈ 1200 was clamped to 1. The same bug pinned both
brightness sliders (control center and display menu) at 100 %.

- **Parse (dots parity):** like dots-hyprland `services/Brightness.qml`, all
  three files now run `brightnessctl g` and `brightnessctl m` and divide
  current by max; the `-m` machine line is no longer parsed.
- **OSD on slider changes:** dots shows the brightness OSD whenever its
  brightness service changes (quick sliders, night-light dialog). The control
  center and display-menu brightness sliders now call
  `ShellState.showOsd("brightness")` when their `brightnessctl set` exits, so
  moving a slider shows and refreshes the OSD with the landed value.
- **Verification:** `verify-shell.sh` asserts the `g`/`m` query, the
  `cur / max` division, rejects `brightnessctl -m` in `Osd.qml` and checks both
  sliders request the OSD; `verify-control-center.sh` checks the `g`/`m` read
  and OSD request in the control center (CC-3) and display menu (DISP-4).

**Verification on the Dell Latitude 5300 (2026-12-30):** shell restarted and
screenshots checked — the OSD showed **Brightness 35 %** after
`brightnessctl set 35%` and **Brightness 45 %** after two
`media-keys.sh brightness-up` presses (bar and rotated/scaled icon matched),
and the control-center brightness handle sat at 45 % (0.3 + 0.45 × 0.7) with
the `wb_twilight` divider and `light_mode` icon. `qml-lint.sh --require-qt`
5/5 (0 errors), `verify-shell.sh` **261 PASS / 0 FAIL**
(`docs/reports/2026-12-30-verify-shell.txt`), `verify-control-center.sh`
**274 PASS / 0 FAIL** (`docs/reports/2026-12-30-verify-control-center.txt`).

## Battery tooltip on the bar (D-178)

Window, placement and look were changed by [D-344](#d-344--battery-tooltip-window-and-look-2027-01-02).

**Date:** 2026-12-30 — user request: dots-hyprland has no battery row in its
control center, and its bar battery indicator shows a tooltip; remove ours and
add that tooltip.

- **Control center:** the compact single-row battery card (percentage, state,
  time, charge limit) and everything it needed — the `UPower` import, the
  battery/percentage/charging/chargeLimit properties, `batteryStateText()`,
  `batteryTimeText()`, `fmtDuration()`, `chargeProc` and the
  `controlBatteryPad` token — are removed from `ControlCenter.qml`/`Tokens.js`.
  CC-4/POWER-4 now state there is no battery card.
- **Tooltip (`BatteryTooltip.qml`):** port of dots `BatteryPopup` inside
  `StyledPopup`. `BatteryProfile.qml` gained a hover-only MouseArea
  (`acceptedButtons: Qt.NoButton`, so the right-group click still opens the
  control center) that reports the indicator centre and its monitor to
  `ShellState` (`batteryTooltipOpen/AnchorX/Screen`). The overlay is a
  full-screen transparent `PanelWindow` on that screen (layer Overlay,
  `WlrKeyboardFocus.None`, namespace `quickshell-popup`) masked to the card,
  positioned below the bar (`barExclusiveZone + gapSmall`) and clamped to the
  screen. Card: `colSurfaceContainer`, `radiusSmall` (12), 1 px
  `colLayer0Border`, 10 px padding, 4 px row gap; header `battery_android_full`
  + "Battery" (DemiBold 16 px); dots rows — `schedule` "Time to full/empty:"
  (`Xh, Ym`/`Ym`, hidden when full, rate ≤ 0.01 W or no time reported), `bolt`
  "Fully charged" / "Charging:" / "Discharging:" with `changeRate` in W, and
  `heart_check` "Health:" from the first health-supported laptop battery
  (`healthPercentage` ×100 when a fraction, 0.01 floor). Tokens:
  `batteryTooltipPad`, `batteryTooltipGap`, `batteryTooltipHeaderGap`.
- **Checks:** `verify-shell.sh` (stow link, shell-root instantiation, hover
  wiring, time/rate/health/row patterns, anchor/screen, mask, no focus),
  `verify-control-center.sh` (no battery card patterns; BatteryTooltip
  instantiated), `verify-power.sh` (POWER-4 rows, hover wiring, no CC card);
  guided text updated in `control-center-checks.sh`, `shell-checks.sh` (bar
  step 10) and `power-checks.sh` (POWER-4).

**Verification on the Dell Latitude 5300 (2026-12-30):** the shell reloaded
cleanly. Hovering the bar battery (pointer at the 30 × 18 px bar) and capturing
the bar region showed the tooltip card below the bar, centred on the
indicator: "Battery", "Fully charged" (battery at 100 %, no time row) and
"Health: 57.0 %"; moving the pointer away hid it. Opening the control center
showed the sidebar with no battery row between the media card and the
calendar. `qml-lint.sh --require-qt` 5/5 (0 errors, 514 warnings),
`verify-shell.sh` **271 PASS / 0 FAIL**, `verify-control-center.sh` **273 PASS /
0 FAIL**, `verify-power.sh` **74 PASS / 0 FAIL** (reports committed:
`docs/reports/2026-12-30-verify-{shell,control-center,power}.txt`,
`2026-12-30-qml-lint.txt`). Interactive `shell-checks.sh`/`power-checks.sh`
bar/POWER-4 steps remain for the user's next guided run.

## Power-profile chips regression (D-183)

**Date:** 2026-12-30 — first `control-center-checks.sh cc` run after the
session-screen work reported **6 PASS / 1 FAIL / 0 SKIP**
(`docs/reports/2026-12-30-control-center-checks-cc.txt`, 15:42, commit
`9e4398a`): **CC-2 FAIL** (quick toggles work and reflect state live incl.
power profiles; Wi-Fi/Bluetooth/Audio text opens their panel).

**Cause.** The D-178 battery-card removal (commit `2fc7e80`) deleted both the
battery card and `import Quickshell.Services.UPower` from `ControlCenter.qml`.
The D-178 negative guards (`verify-control-center.sh` CC-4 and `verify-power.sh`
POWER-4) matched the bare word `UPower`, so the import had to go with the card
— but `PowerProfiles` and `PowerProfile` (also from `Quickshell.Services.UPower`)
are still used by the Saver / Balanced / Performance chips. They threw
`ReferenceError: PowerProfiles is not defined` at runtime (in `shell.log` since
D-178; qmllint only emitted a warning) and the chips did nothing.

**Fix.** Restore `import Quickshell.Services.UPower` in `ControlCenter.qml`;
narrow both D-178 guards from `UPower` to `UPower\.` (a battery use like
`UPower.displayDevice` is still rejected, the import is allowed); add a guard
in `verify-control-center.sh` (CC-2) and `verify-power.sh` (POWER-2) that the
import is present in `ControlCenter.qml`.

**Verified on the Dell Latitude 5300 (2026-12-30).** Shell restart clean — the
`PowerProfiles is not defined` warnings are gone (only the pre-existing
`MediaControls` no-player warnings remain); the control center opens
(`panel=control`) and closes. `verify-control-center.sh` **271 PASS / 0 FAIL**
(`docs/reports/2026-12-30-verify-control-center.txt`), `verify-power.sh`
**75 PASS / 0 FAIL** (`docs/reports/2026-12-30-verify-power.txt`). The re-run
of `bash common/scripts/control-center-checks.sh cc` at the machine
(2026-12-30 15:48, commit `9e4398a`, report
`docs/reports/2026-12-30-control-center-checks-cc.txt`, overwritten in place)
gave **7 PASS / 0 FAIL / 0 SKIP** — CC-2 (power-profile chips) now PASS, plus
the D-182 power-button/no-session-card item; so the regression is confirmed
fixed on the device.

## Palette generation parity (D-184, Phase 11)

User request: make the "Palette generation" parity row close to/at
dots-hyprland.

- **Schemes and accent:** `theme-apply.sh` reads `paletteScheme`
  (`auto`, `content`, `expressive`, `fidelity`, `fruit-salad`, `monochrome`,
  `neutral`, `rainbow`, `tonal-spot`; `scheme-` prefixes accepted) and
  `paletteAccent` (`#RRGGBB`) from `settings.json`. `auto` resolves through
  `palette-tool.py auto` with the Pillow colourfulness metric (threshold 40:
  `< 40` → `neutral`, else `tonal-spot`). The accent runs
  `matugen color hex <#RRGGBB>`; otherwise matugen runs on the wallpaper with
  `--source-color-index 0` (D-139). Matugen receives the active dark/light
  mode so the active-mode templates follow the theme.
- **Matugen templates:** the two palette JSONs now emit the full Material 3
  role set (containers, inverse roles, error containers). New templates render
  GTK3/4 CSS, `hyprland-colors.lua`, `fuzzel_theme.ini`, `kdeglobals` and
  `wallpaper-path.txt` into `~/.config/quickshell-state/`; `theme-apply.sh`
  copies them into `~/.config` (`gtk-3.0/gtk.css`, `gtk-4.0/gtk.css`,
  `fuzzel/fuzzel_theme.ini`, `kdeglobals`) so generated state never lands in
  the stowed repo checkout (D-131). The `theme` package is stowed
  `--no-folding` by `hyprland.sh`/`control-center.sh` so `gtk.css` can sit
  beside `settings.ini`.
- **Terminal palettes:** `palette-tool.py terminal` derives `term0…term15`
  from an ANSI base palette (dark/light) harmonised toward the palette primary
  (HSL hue rotation capped at the settings-driven `terminalHarmonizeThreshold`
  default 100° (D-213), `terminalHarmony` default 0.6, `terminalFgBoost`
  default 0.35, `terminalForceDark`; monochrome keeps the
  base ANSI hues), rewrites both palette JSONs in place, writes
  `foot-colors.ini` with `initial-color-theme` + `[colors-dark]`/
  `[colors-light]` and `terminal/sequences.txt` (OSC 4/10/11/12/17/19).
  The 256-colour prompt indices 232…255 (starship prompt styles, D-242) are
  mapped to Material roles in both foot and kitty and sent as OSC 4.
  `theme-apply.sh` signals running foot with SIGUSR1/SIGUSR2 and writes the
  sequences to open terminals (guarded by `PALETTE_NO_TTY`/`PALETTE_NO_SIGNALS`
  for sandboxed tests). The new `foot` stow package includes the generated
  colours. Hyprlock colours keep the D-162 writer; Hyprland colours are applied
  from the generated Lua through `hyprctl eval`.
- **Shell:** `ShellSettings.qml` adds `paletteScheme`, `paletteAccent`,
  `enableAppsAndShell`, `enableQtApps`, `enableTerminal` (D-213), `terminalForceDark`,
  `terminalHarmony`, `terminalHarmonizeThreshold` (D-213), `terminalFgBoost` (load/payload,
  validators, debounced `theme-apply.sh --palette` regeneration); `Settings.qml`
  adds the 9 scheme chips, accent Apply/Clear field and the terminal controls;
  `ShellState` runs `--appearance` on the dark/light toggle so active-mode
  templates follow without re-running matugen (D-225); `Tokens.js` merges
  `term0…term15` into `Theme.c`.
- **Verification:** `verify-control-center.sh` covers the new stow links,
  palette-tool syntax, schemes/accent/terminal code paths, generated GTK CSS,
  foot colours/include, OSC sequences, Hyprland Lua, kdeglobals, fuzzel theme
  and wallpaper path; `control-center-checks.sh` adds a guided item for the
  scheme/accent/terminal workflow and automated checks for terminal roles/foot/
  GTK CSS. Sandbox runs (throwaway `HOME`/`XDG_CACHE_HOME`, fake
  `gsettings`/`hyprctl`/`pkill`, `PALETTE_NO_TTY=1 PALETTE_NO_SIGNALS=1`) verified
  the palette pipeline, auto detection, accent override, monochrome/light modes,
  foot config validation and all generated files. On the Dell: `verify-control-
  center.sh` **305 PASS / 0 FAIL**, `verify-shell.sh` 321/0, `verify-hyprland.sh`
  79/0, `verify-power.sh` 75/0, `verify-idle.sh` 157/0, `qml-lint.sh` 5/5 and
  `control-center-checks.sh evidence` 27/0; the live dark/light toggle was
  exercised through the shell IPC (Theme.qml now reloads the theme file on
  `onFileChanged` and applies it in `onLoaded` so a toggle is not undone by the
  previous file contents). Because `shell/shared/Tokens.js` and `Theme.qml`
  changed, the deployed greeter shared module was refreshed with
  `sudo bash common/scripts/greeter.sh` (2026-12-30 16:16) — `verify-greeter.sh`
  then **95 PASS / 0 FAIL** and `greeter.sh` shows the redeployed
  `/etc/xdg/quickshell/greeter/shared/AppIcons.qml`
  (`docs/reports/2026-12-30-verify-greeter.txt`, `2026-12-30-greeter.txt`).

## Dark/light toggle without palette regeneration (D-225, Phase 11)

User report: "When I toggle dark/light mode, the color of the bar and the
control center change to light or dark, but it also changes shades or
transparency a little bit after the color change and then it normalizes."

- **Cause:** `ShellState.setDark()` flips `Theme` at once, then 150 ms later
  ran `theme-apply.sh --palette`. That re-ran `matugen image --mode <active>`,
  which rewrites `~/.cache/quickshell/palette-{dark,light}.json` from the
  `palette-*.json` templates — both hard-code `"vibrancy": 0`. The real
  vibrancy is patched back by `compute_vibrancy` + `jq` a moment later, and
  `term0…term15` only return with the `palette-tool.py terminal` rewrite after
  that. `Theme.qml`'s `FileView` watchers load every rewrite, so
  `Theme.rebuild()` briefly derived `autoBackgroundTransparency(0, light)`:
  with vibrancy 0.3411, layer-0 alpha moved 0.90 → 0.78 (dark) and
  1.00 → 0.83 (light), and the `Behavior on color` animations animated that
  intermediate state in and back out — the visible transparency jump.
- **Fix:** the toggle only re-applies appearance, it never regenerates the
  palette. `ShellState.applyAppearance()` runs `theme-apply.sh --appearance`.
  `apply_appearance` calls the new `render_active_outputs()`:
  - `palette-tool.py render <dark.json> <light.json> <mode> <template>
    <output> …` renders the stowed matugen templates (gtk-3.0/gtk-4.0 CSS,
    fuzzel, kdeglobals, hyprland colours) by substituting
    `{{ colors.<role>.<default|dark|light>.<hex|hex_stripped|red|green|blue> }}`
    from the cached palette JSONs — same template files, other mode, no
    matugen;
  - `palette-tool.py terminal` gains an optional `write-json` argument
    (`0` = keep the palette files untouched) and refreshes foot colours + OSC
    sequences for the active mode; `palette-tool.py apps` refreshes the
    kitty/Konsole/KDE colour schemes.
  Everything else in `apply_appearance` (gsettings, Hyprland accent, qt5ct/
  qt6ct, hyprlock colours, foot/kitty signals) already reads the active mode
  from the palette JSONs. Wallpaper selection, palette scheme, accent colour
  and the Advanced switches still run `theme-apply.sh --palette` (matugen).
- **Verification:** `verify-control-center.sh` checks the `--appearance`
  toggle in `ShellState.qml`, `palette-tool.py render`, the `write-json`
  argument, `render_active_outputs`, and that `apply_appearance` does not
  reference `generate_palette`; the HOW note, decision register and comparison
  row are updated. On the Dell Latitude 5300 (2026-12-31): `palette-tool.py`
  renders all five template outputs byte-identical to matugen's own files for
  the active mode; a sandbox `theme-apply.sh --appearance` switched every
  active-mode output while leaving `palette-{dark,light}.json` untouched
  (`vibrancy` 0.3411 kept); the live shell IPC toggle (dark → light → dark)
  switched GTK3/fuzzel/Hyprland colours, foot `initial-color-theme`, kitty and
  gsettings with the palette JSONs' checksums and mtime unchanged; `qml-lint.sh`
  5/5 and `verify-control-center.sh` **624 PASS / 0 FAIL**
  (`docs/reports/2026-12-31-verify-control-center.txt`,
  `docs/reports/2026-12-31-qml-lint.txt`).

## Animated dark/light colour transition (D-226, Phase 11)

User request: "Is it possible to animate this color change?" then "Okay let's
add it please".

- **Tokens:** `Tokens.js` adds `durationThemeTransition` (300 ms),
  `lerpColor(a, b, t)` (linear RGBA interpolation between 6- or 8-digit hex
  colours) and `lerpPalette(from, to, t)` (interpolates every `#` colour token
  and numeric tokens such as `backgroundTransparency`, copies the rest).
- **Theme:** `Theme.rebuild(animate)` keeps the palette currently on screen as
  `transitionFrom`, the new palette as `transitionTo`, and runs a
  `NumberAnimation` on `transitionProgress` (0 → 1, `Easing.BezierSpline` with
  `Tokens.curveStandard`, duration `Theme.motion(Tokens.durationThemeTransition)`
  so `reduceMotion` snaps). `onTransitionProgressChanged` publishes
  `Tokens.lerpPalette(from, to, progress)` as `c` every frame, so every bound
  colour fades from the old theme to the new one; an interrupted toggle starts
  from the mid-transition palette. Only `setDark()`/`toggleDark()` pass
  `animate = true`; initial load, settings changes and palette-file updates
  stay instant.
- **Theme-file reload guard:** `setDark()` writes `~/.config/quickshell-state/theme`,
  whose `FileView` reloads and fires `onLoaded`; that handler now rebuilds only
  when the file's mode differs from `isDark` (and animates an external change),
  so our own write no longer cuts the transition short.
- **Verification:** `verify-control-center.sh` checks `lerpPalette` and
  `durationThemeTransition` in `Tokens.js`, the `transitionProgress`
  interpolation, `rebuild(true)` and the `root.isDark !== dark` reload guard in
  `Theme.qml`. On the Dell Latitude 5300 (2026-12-31): shell reloaded and
  toggled through `qs -c shell ipc call shell toggleTheme` with `shell.log`
  free of Theme/QML errors; `qml-lint.sh` 5/5, `verify-control-center.sh`
  **629 PASS / 0 FAIL**, `verify-shell.sh` **614 PASS / 0 FAIL**
  (`docs/reports/2026-12-31-verify-control-center.txt`,
  `2026-12-31-verify-shell.txt`, `2026-12-31-qml-lint.txt`). Because
  `shell/shared/Tokens.js` changed, the deployed greeter shared module was
  refreshed with `sudo bash common/scripts/greeter.sh` (19:48) and
  `sudo bash common/scripts/verify-greeter.sh` then reported **109 PASS /
  0 FAIL** (`docs/reports/2026-12-31-greeter.txt`,
  `2026-12-31-verify-greeter.txt`).

## Application appearance parity (D-187, Phase 11)

User request: make the "Application appearance" parity row 100 % or close to
dots-hyprland.

- **GTK:** `adw-gtk-theme` added to `common/dependencies/hyprland.txt`;
  `hyprland.sh` and `theme-apply.sh` set gsettings `gtk-theme` to
  `adw-gtk3-dark` / `adw-gtk3` (HighContrast / HighContrastInverse kept for
  the accessibility toggle). The generated GTK3/4 `gtk.css` still carries the
  palette colours (D-184).
- **Qt / KDE:** `env.lua` now sets `QT_QPA_PLATFORMTHEME=kde` and
  `XDG_MENU_PREFIX=plasma-`; `plasma-integration` is installed so Qt 6 apps
  read `~/.config/kdeglobals`. The matugen `kdeglobals` template emits the
  full palette roles plus `[KDE] widgetStyle=kvantum`, `[Icons] Theme=breeze-dark`,
  `ColorScheme=MaterialYou`, `XftHintStyle` and `[WM]` colours. `kvantum` and
  `kvantum-qt5` are installed; the `theme` stow package bundles the
  dots-hyprland `MaterialAdw` and `Colloid` Kvantum themes with
  `kvantum.kvconfig` (`theme=MaterialAdw`) and `darklyrc`. The qt5ct/qt6ct
  configs are still generated as a fallback.
- **Generated schemes:** `palette-tool.py apps` derives, from the same
  `term0…term15` / role palette as the terminals:
  `~/.config/kitty/kitty-theme.conf` (included by the stowed `kitty.conf`,
  reloaded with SIGUSR1), `~/.local/share/konsole/MaterialYou.colorscheme`
  (selected by the stowed Konsole profile) and
  `~/.local/share/color-schemes/MaterialYou.colors` — the per-app outputs
  dots-hyprland gets from the AUR `kde-material-you-colors` package.
  `theme-apply.sh` writes them to `~/.config/quickshell-state/` and copies
  them into place like the D-184 outputs, so the stowed config tree stays
  clean.
- **Stowed configs:** `dolphinrc`, `konsolerc`, `konsole/Profile 1.profile`
  (bash, `ColorScheme=MaterialYou`, `COLORTERM=truecolor`), `kitty/kitty.conf`
  (kittens search, margins, JetBrains Mono NF 11, generated theme include),
  `darklyrc`, `chrome-flags.conf` and `code-flags.conf` (Wayland ozone, GTK 4,
  `gnome-libsecret`, IME, touchpad overscroll) live in the `theme` package.
  `kitty`, `dolphin` and `konsole` are added to `hyprland.txt`; foot stays the
  default terminal (D-11). The AUR `darkly-bin` (Darkly widget style) and
  `breeze-plus` (breeze-plus-dark/breeze-plus icons) packages are installed
  by `hyprland.sh` from `common/dependencies/hyprland-aur.txt` through yay
  (D-245) — the dots-hyprland style and icon theme, replacing the D-244
  Kvantum MaterialAdw/breeze-dark fallback in kdeglobals — and the AUR
  `kde-material-you-colors` package is replaced by the palette pipeline above.
- **Checks:** `verify-hyprland.sh` checks the new stow symlinks,
  `QT_QPA_PLATFORMTHEME=kde`, `XDG_MENU_PREFIX`, adw-gtk3 theme availability,
  the Kvantum config/themes, Dolphin/Konsole/kitty config and the
  `adw-gtk3-dark` gsettings baseline; `verify-control-center.sh` checks the
  new stow links, palette-tool app writers, installed `kdeglobals`, kitty
  theme, Konsole scheme, KDE colour scheme, Kvantum config and flag files plus
  light/dark gtk-theme matching; `control-center-checks.sh` and
  `hyprland-checks.sh` gained evidence/guided checks.

- **Validation (repo only):** all shell scripts pass `bash -n`;
  `palette-tool.py` parses with `ast`; the static verification patterns all
  match. A throwaway `mktemp -d` sandbox run of
  `theme-apply.sh <wallpaper>` (`HOME`, `XDG_CONFIG_HOME`, `XDG_CACHE_HOME`,
  `XDG_DATA_HOME`, `XDG_STATE_HOME`, `XDG_RUNTIME_DIR` in the sandbox; fake
  `gsettings`, `dconf`, `hyprctl`, `pkill`, `notify-send`, `hyprpaper`,
  `systemctl` and `qs` executables) produced `palette-{dark,light}.json` with
  `term0…term15`, `kdeglobals` with `[KDE] widgetStyle=kvantum`, the KDE
  colour scheme, Konsole scheme, kitty theme, GTK3/4 CSS, foot colours/OSC
  sequences and logged `gsettings … gtk-theme adw-gtk3-dark` plus
  `pkill -USR1 -x kitty`; a second light-mode run with `PALETTE_NO_TTY=1`
  `PALETTE_NO_SIGNALS=1` logged `color-scheme default` / `gtk-theme adw-gtk3`
  and produced the light kitty/Konsole/KDE schemes. The first sandbox run was
  started without `PALETTE_NO_TTY=1`, so the script also wrote its generated
  OSC colour sequences to the user's writable `/dev/pts/*` entries (no files
  or services changed; a new terminal resets the palette).
- **Verified on the Dell Latitude 5300 (2026-12-30 16:58–17:00, commit
  `83bb898`):** `bash common/scripts/hyprland.sh` installed
  `plasma-integration`, `kvantum`, `kvantum-qt5`, `adw-gtk-theme`, `kitty`,
  `dolphin`, `konsole` (with their KDE deps — 175 packages with `-Syu
  --needed`; `docs/reports/2026-12-30-hyprland.txt`), stowed the new `theme`
  package files, set gsettings `gtk-theme` to `adw-gtk3-dark` and printed the
  D-187 note. `bash common/scripts/control-center.sh`
  (`docs/reports/2026-12-30-control-center.txt`) reported
  `kdeglobals: widgetStyle=kvantum`, `gtk theme: 'adw-gtk3-dark'`,
  `kitty: theme generated`, `konsole: MaterialYou scheme generated`.
  `verify-hyprland.sh` **91 PASS / 0 FAIL**
  (`docs/reports/2026-12-30-verify-hyprland.txt`) and
  `verify-control-center.sh` **330 PASS / 0 FAIL**
  (`docs/reports/2026-12-30-verify-control-center.txt`) — every D-187 check
  PASS (adw-gtk3 themes installed, KDE platform theme + plasma menu prefix,
  Kvantum MaterialAdw/Colloid, kitty/Konsole/KDE generated schemes, dark/light
  gtk-theme matching); `verify-shell.sh` 343/0, `verify-greeter.sh` 109/0 and
  `qml-lint.sh` 5/5.

## Settings UI parity (D-188, Phase 11)

- **Pages in dots-hyprland order:** `Settings.qml` now has the same 8 pages as
  dots `settings.qml` — Quick, General, Bar, Background, Interface, Services,
  Advanced, About — as the sidebar categories, each rendered with icon+title
  `SectionHeader` rows. The overlay stays in-shell (overlay layer, Super+Comma,
  control center, Esc/outside/close; D-134, SETTINGS-1/5) and keeps the search
  filter; Ctrl+PageUp/PageDown (and Ctrl+Tab/Backtab) cycle pages like the dots
  settings window.
- **Page contents (supported options only):**
  - **Quick** — wallpaper preview card + Choose… (opens the selector), dark/light
    theme, palette scheme chips (9 options), transparency, blur, bar style
    hug/float/plain (D-20, D-170, D-184).
  - **General** — low/critical battery thresholds (new sliders exposing
    `setBatteryLowThreshold`/`setBatteryCriticalThreshold`, D-160),
    timezone + NTP, 24-hour clock.
  - **Bar** — bar style, top-left logo icon (D-186), Do Not Disturb.
  - **Background** — choose wallpaper, wallpaper folder, accent colour,
    Regenerate palette button (`ShellSettings.regeneratePalette`).
  - **Interface** — text size, reduce motion, high contrast, cursor size;
    touchpad & keyboard (tap-to-click, natural scrolling, sensitivity, repeat
    rate/delay); keybind cheatsheet; dock pins (new Edit pins… list using
    `ShellSettings.togglePin`/`isPinned`).
  - **Services** — default apps (web/file manager via xdg-mime, D-76); OCR
    target language field (`setOcrTargetLang`).
  - **Advanced** — dots AdvancedConfig parity (D-213): Color generation
alone with Shell & utilities / Qt apps / Terminal / Force dark mode switches
    and Harmony / Harmonize threshold / Foreground boost spin boxes; state path
    copy is on the Quick NoticeBox and the rail FAB (`Quickshell.clipboardText`).
  - **About** — bundled distro logo (`BundledIcon`/`Icons.logoName`), project
    blurb, OS/kernel/hostname/hardware/CPU/graphics/memory.
- **Shared picker:** the app list moved from the old Default-apps page to a
  shared panel below the active page, used by the default-app pickers
  (Services) and the dock-pin list (Interface).
- **Checks:** `verify-control-center.sh` adds D-188 checks (8 page keys in
  order, page cycling, section headers, Quick wallpaper preview, About logo,
  battery thresholds, dock pins, OCR language, state path copy) and the guided
  `control-center-checks.sh settings` instructions/results now walk the 8 pages.
- **Verified on the Dell Latitude 5300 (2026-12-30):** the shell was restarted
  and loaded the QML cleanly (`Configuration Loaded`), the settings overlay was
  opened via IPC and screenshotted (8-page sidebar, Quick wallpaper preview,
  scheme chips, section headers rendered); `qml-lint.sh --require-qt` 5/5
  (0 errors in 70 files), `verify-control-center.sh` **339 PASS / 0 FAIL**
  (`docs/reports/2026-12-30-verify-control-center.txt`) and `verify-shell.sh`
  **343 PASS / 0 FAIL** (`docs/reports/2026-12-30-verify-shell.txt`).

## Settings UI styling parity (D-189, Phase 11)

The D-188 rework matched the dots page *structure* but not yet its *styling*.
This pass ports the dots settings window look into the in-shell overlay (D-134
still keeps it an overlay, 1100 × 750 like the dots window, 8 px padding):

- **Layout:** titlebar row (Settings title, search field, 35 px circle close
  button), a navigation rail (56 px collapsed / 150 px expanded via the 40 px
  `menu_open`/`menu` expand button) holding a 56 px primaryContainer
  Config-path FAB (`RailFab`) and 56 px `RailButton`s — 24 px filled-when-
  toggled icons in a 56 × 32 px area, 14 px labels beside the icon when
  expanded and below it when collapsed, behind a sliding secondaryContainer
  pill (`railHighlight`, 56 px expanded / 32 px collapsed, 350 ms). The rail
  bottom shows the no-match hint and error/info feedback. The content is a
  `colSurfaceContainerLow` card (10 px radius) holding a 600 px page column
  centred with 20 px margins, 30 px section spacing and 100 px bottom padding.
- **Page transition:** the dots fade/slide — fade out 100 ms, swap the page at
  the midpoint while offset 20 px down, fade in 200 ms sliding up (ScriptAction
  sets `pageKey`/`pageTopMargin`; reduced motion makes durations 0).
- **Dots widgets (new `shell/shared/` ports, listed in `qmldir`):**
  `ConfigSection` (23 px symbol + 19 px Medium title in
  colOnSecondaryContainer, 6 px gap), `ConfigSubsection`, `ConfigRow`,
  `ConfigSwitch` (full-width row: 19 px icon, 15 px label, trailing switch,
  layer-1 hover), `ConfigSpinBox` (35 px layer-2 box with 35 px −/+ indicator
  columns, 2 px inner corners, editable centered number in the numbers font),
  `ConfigSelectionArray` (2 px-gap Flow of secondaryContainer pills, selected
  primary with onPrimary content, full-radius line ends), `ConfigSlider` (XS
  slider with 120 px label), `ConfigButton` (35 px layer-2 button, `flat`
  variant for the notice box), `FilledTextField` (surface fill, 4 px top
  corners, 1 px underline) and `NoticeBox` (17 px radius primaryContainer).
  Tokens for the dots metrics live in a new `Settings overlay` block in
  `Tokens.js`, plus `colPrimaryContainerHover/Active` and `weightMedium`.
- **Pages restyled:** Quick — 340 × 200 wallpaper preview, Choose file button,
  Light/Dark preference tiles (30 px sun/moon + 12 px label, selected primary),
  scheme pills, Transparency/Blur switch rows, Bar style pills and a
  NoticeBox with Copy path; General — low/critical battery spin boxes, 24-hour
  and NTP switch rows, timezone filled field + Apply; Bar — bar style pills,
  top-left icon field + preview-less Apply, DND switch row; Background —
  wallpaper button/folder, accent field + Apply/Clear, Regenerate button;
  Interface — text size spin box (80–160 %), reduce-motion/high-contrast switch
  rows, cursor pills, touchpad switches, XS sensitivity slider, repeat
  spin boxes, cheatsheet/dock-pin buttons; Services — default-app subsections
  with Choose buttons and OCR language field; Advanced — Color generation
  switches (Shell & utilities, Qt apps, Terminal, Force dark mode) and
  harmony/harmonize-threshold/foreground-boost spin boxes (D-213); About —
  80 px distro logo header and system info rows.
- **Fixes found while verifying live:** the rail `ColumnLayout` needed an
  explicit `Layout.fillWidth: false` (without it Qt's layout gave the rail the
  whole row and squeezed the content card to 6 px); the page-swap
  `PropertyAction` kept a stale `pageKey` on restart and was replaced by a
  `ScriptAction`; the `RailButton` icon area was a default-white `Rectangle`
  and is now an `Item`.
- **Checks:** `verify-control-center.sh` now asserts the 1100 × 750 card, the
  rail/highlight/expand/FAB components, the surfaceContainerLow card, the
  600 px/30 px page metrics, the page transition, the Light/Dark buttons, the
  NoticeBox, the Config* widgets and their files + `qmldir` entries, and the new
  tokens; the guided `control-center-checks.sh settings` steps describe the
  dots layout and spin boxes.
- **Verified on the Dell Latitude 5300 (2026-12-30):** the shell reloaded
  cleanly and the overlay was screenshotted page by page (Quick, General,
  Interface, About) — rail with expand button, Config path FAB and sliding
  pill, 340 × 200 preview, spin boxes, pill selectors, switch rows, notice box
  and distro header all rendered; `qml-lint.sh --require-qt` 5/5 (0 errors in
  80 files), `verify-control-center.sh` **373 PASS / 0 FAIL** and
  `verify-shell.sh` **343 PASS / 0 FAIL**.

## Settings titlebar fix (D-190, Phase 11)

User report: "the header don't match". The D-189 titlebar was a `RowLayout`
whose title stretched across it (`Layout.fillWidth: true`) with a 360 px search
field before the close button, while dots `settings.qml`'s titlebar is only a
centred 22 px title (title font, 550 weight, `colOnLayer0`, `centerTitle: true`)
and a 35 px circular close button on the right (20 px `close` symbol), height
`max(title, 35)`.

- **Fix:** the header is now that dots `Item` — no leading icon, no divider,
title anchored `horizontalCenter`/`verticalCenter` with no extra margins. The
SETTINGS-1 search field moved to the top row of the `surfaceContainerLow`
content card (`searchRow`, `FilledTextField` 35 px tall, up to 600 px wide,
centred) and the `Flickable` starts below it, so the titlebar is identical to
dots while search stays available.
- **Checks:** `verify-control-center.sh` adds D-190 assertions (centred title
anchors, no `Layout.fillWidth`/left anchor, no `FilledTextField`/`searchField`
in the titlebar block, search in `searchRow`); the guided
`control-center-checks.sh settings` step 1 describes the dots titlebar.
- **Verified on the Dell Latitude 5300 (2026-12-30):** shell reloaded and the
overlay captured — measured title runs centre on the card (959 px vs card
centre 962 px), close circle at the right, search row at the top of the
content card; `qml-lint.sh --require-qt` 5/5 (0 errors in 80 files),
`verify-control-center.sh` **377 PASS / 0 FAIL**, `verify-shell.sh`
**343 PASS / 0 FAIL**.

## Settings search removed (D-191, Phase 11)

User request: "Remove the settings search if dots-hyprland doesn't have it".
Verified the reference: dots `settings.qml` and `modules/settings/*.qml` have no
settings search (only text areas for values); navigation is the rail plus
Ctrl+PageUp/PageDown.

- **Removed:** the `searchRow`/`searchField` (`FilledTextField`) added in
  D-190, the `query` property, `filteredCategories`, `onQueryChanged`, the
  "No settings match" hint and the `terms` metadata in `categoryIndex`; the
  rail and `selectedRailIndex`/`cycleCategory` read `categoryIndex` directly.
- **Focus:** with no text input, the card now holds keyboard focus (`id:
  settingsCard`, `focus: true`, `forceActiveFocus()` on open) and handles
  `Qt.Key_Escape` (SHELL-2); Ctrl+PageUp/PageDown cycling is unchanged.
- **Docs/checks:** SETTINGS-1 in `docs/what/quickshell.md` now reads "8 pages
  with page cycling and no search field, matching dots"; `verify-control-center.sh`
  replaces the old "searchable categories" check with D-191 assertions (no
  search symbols in `Settings.qml`, card focus + Esc handler present); guided
  `control-center-checks.sh settings` step 1 and its result no longer mention
  typing a query.
- **Verified on the Dell Latitude 5300 (2026-12-30):** shell reloaded, overlay
  captured without a search row, Esc closes the overlay through the card
  focus; `qml-lint.sh --require-qt` 5/5 (0 errors in 80 files),
  `verify-control-center.sh` **376 PASS / 0 FAIL**, `verify-shell.sh`
  **343 PASS / 0 FAIL**.

## Settings selection state fix (D-194, Phase 11)

User report: picking `Auto`, `Content`, `Expressive`, … in Settings did not
update the chip immediately — it took two clicks.

- **Cause:** the shell writes `~/.config/quickshell-state/settings.json` with
  `FileView.setText()` and watched it with
  `onFileChanged: { reload(); root.load(settingsFile.text()) }`. `text()`
  immediately after `reload()` returns the previous state (the queued write
  finishes without emitting `loaded()`), so the handler reverted the just-set
  `paletteScheme`; the second click hit `setText()`'s identical-data early
  return, so no write happened and the reverted value stuck. dots-hyprland
  uses a `JsonAdapter` (`Config.qml`), so its bindings update synchronously.
- **Fix:** self-written watched files call only `reload()` in `onFileChanged`
  and apply the fresh text in `onLoaded` (the `Theme.qml` theme-file pattern
  from D-184): `ShellSettings.qml` (settings.json), `ShellState.qml`
  (shell.json, lock.json, dnd, recording.json, translation.json),
  `DisplayMenu.qml` (monitors.json), `Theme.qml` (settings.json).
- **Checks/docs:** `verify-control-center.sh` asserts the `onFileChanged: reload()`
  watcher pattern on `ShellSettings.qml` and `ShellState.qml`; SETTINGS-2 in
  `docs/what/quickshell.md` and the Settings UI row in
  `docs/feature-comparison-with-dots-hyprland.md` updated.
- **Validated on the dev host only:** `qml-lint.sh --no-qt` (4/4),
  `bash -n verify-control-center.sh`. Not run in a live session.

## Quick page missing features (D-195, Phase 11)

User request: "In 'Settings UI', For 'Quick', I want the features that are
missing but are in dots-hyprland."

- **Gap found** against dots `modules/settings/QuickConfig.qml`: bar position
  (Top/Left/Bottom/Right), screen round corner (No/Yes/When not fullscreen),
  the Random Konachan / osu! seasonal wallpaper buttons (gated by
  `policies.weeb`) and the `Ctrl+Super+T` keycap hints on Choose file. Bar
  position conflicted with BAR-1's top-only rule and D-174's bottom-only hug
  corners; Random wallpapers need runtime network scripts and a new `weeb`
  policy, so the user chose to defer them.
- **Changes:**
  - `shared/Tokens.js`: bar position tokens (`top`/`bottom`/`left`/`right`) and
    `barIsVertical`/`barIsBottom`/`barIsRight`.
  - `ShellState.qml`: `barPosition` persisted with `barStyle` in `shell.json`,
    `setBarPosition` (also accepts dots' 4-way numeric values).
  - `BarWindow.qml`: anchors on the selected edge; vertical positions use the
    content thickness as `implicitWidth` and anchor both top and bottom so the
    layer surface fills the screen height (the first version left `bottom`
    false, giving a 0 px-high surface — fixed after the user reported left and
    right did not work; `verify-shell.sh` now checks the vertical anchor). `Bar.qml`: surface on the chosen
    edge (positioned with x/y/size rather than a bool `anchors` binding, which
    Qt 6.12's `QQuickAnchorLine` rejects at runtime), hug decorators on the
    inner edge with position-dependent corner caps,
    and a vertical layout (logo, vertical workspaces, compact clock, util
    buttons, indicators, tray, battery). `BarGroup`, `WorkspaceStrip`,
    `Clock`, `UtilButtons`, `IndicatorsButton`, `Tray` gained a `vertical`
    mode; `PanelHost` popup/sidebar geometry follows the bar edge.
  - `ShellSettings.qml`: `fakeScreenRounding` (default 2, dots default) +
    `setFakeScreenRounding`; new `ScreenCorners.qml` (four black `RoundCorner`
    overlay `PanelWindow`s per monitor, empty `Region` mask, hidden per monitor
    while fullscreen) instantiated in `shell.qml`.
  - Shared `KeyCap.qml` (declared in `shared/qmldir`) + `ConfigButton`
    `shortcutKeys`; Quick's Choose file shows `Super Shift W` (our wallpaper
    keybind, not dots' Ctrl+Super+T).
  - `Settings.qml`: Quick's Bar & screen section has the bar position +
    bar style row and the screen round corner row; shortcut keycaps on Choose
    file.
- **Checks/docs:** `verify-shell.sh` replaces the top-only bar assertions and
  adds position/ScreenCorners checks; `verify-control-center.sh` adds the
  selectors/keycaps checks; `control-center-checks.sh` Quick text updated;
  `docs/what/quickshell.md` (BAR-1, SETTINGS-2/4), decision D-195 and the
  comparison rows updated (Settings shell/Hyprland options 68 %, Screen
  rounding overlay 75 %, Bar layout 95 %, Vertical bar 70 %).
- **Validation:** `bash -n` on the modified scripts; `qml-lint.sh --require-qt`
  5/5 (0 errors, 84 files); `NO_REPORT=1 verify-control-center.sh` **418 PASS /
  0 FAIL** and `NO_REPORT=1 verify-shell.sh` **360 PASS / 0 FAIL** on the Dell
  Latitude 5300. The running shell auto-reloaded the symlinked config through
  Quickshell's watcher and `shell.log` showed `Configuration Loaded` with no
  QML errors (the first reload surfaced the Qt 6.12 anchor binding and final
  property overwrite issues, both fixed above). On the Dell session the
  bar edges were then exercised live via `shell.json`: left `63×1080` at `0,0`
  (reserved `40 0 0 0`), right `63×1080` at `1857,0` (reserved `0 0 40 0`),
  bottom `1920×63` at `0,1017` (reserved `0 0 0 40`), top restored; the left
  bar was also captured with `grim` (vertical column renders).

## General page parity (D-196, Phase 11)

User request: more dots-hyprland parity on Settings → General, excluding Policies,
Work safety and Pomodoro; the remaining Sounds switch moves into Battery as
"Sounds".

- **Gap found** against dots `modules/settings/GeneralConfig.qml`: Audio
  (Earbang protection, Max allowed increase, Volume limit), Battery extras
  (Automatic suspend + at, Full warning), Language (Interface Language, Generate
  translation with Gemini), the battery Sounds toggle and Time (Second precision,
  Format pills 24h / 12h am/pm / 12h AM/PM). Policies, Work safety and Pomodoro
  were explicitly excluded; the lone Sounds switch was placed in the Battery
  section and labelled `Sounds`.
- **Audio protection:** `ShellSettings` gains `audioProtection` (default off),
  `audioProtectionMaxIncrease` (10 %) and `audioProtectionMaxAllowed` (99 %);
  new `AudioProtection.qml` (instantiated in `shell.qml`) tracks the default
  PipeWire sink's volume (dots `Audio.qml`), rewinds abrupt jumps above the
  allowed increase, clamps levels above the cap or 200 %, and shows a
  message-only OSD (`ShellState.showOsdMessage`, `Osd.qml` message mode) —
  "Illegal increment" / "Exceeded max allowed". The baseline resets on sink or
  protection-setting changes so resuming/hotplugging does not trip it.
- **Battery:** `ShellSettings` gains `batteryFullThreshold` (101 = off, dots
  default), `batteryAutomaticSuspend` (true) and `batterySuspendThreshold` (3 %),
  plus `batterySounds` (false). `BatteryAlert.qml` now warns when charging at or
  above the full threshold, suspends at/below the suspend threshold while
  discharging (`systemctl suspend || loginctl suspend`, lock-before-sleep still
  via hypridle), and plays freedesktop sounds (`pw-play`,
  `sound-theme-freedesktop` added to `common/dependencies/power.txt`) for
  low/critical/full and charger plug/unplug when Sounds is on.
- **Language:** `uiLanguage` (default `auto` = system locale) + new
  `Translation.qml` singleton loading bundled
  `shell/translations/<locale>.json`; `Translation.tr()` wraps the Settings
  title, rail labels and General page strings (bundled `en_US.json`). Language
  shows Interface Language pills (Auto + bundled locales). The original
  Gemini generator added here was later removed (D-200, below).
- **Time:** `timeFormat` ("hh:mm", "h:mm ap", "h:mm AP") and
  `secondPrecision` persist in settings.json; `clock24` stays synced for older
  files and `clockFormat` appends `:ss` when seconds are on. Settings shows
  Second precision and Format pills; `Clock.qml` and `LockSurface.qml` use
  `ShellSettings.clockFormat` and `SystemClock.Seconds` when enabled; NTP and
  timezone stay.
- **State/checks/docs:** `control-center.sh`, `dock.sh` and `power.sh` write the
  new defaults; `verify-control-center.sh` checks the new state keys and
  General/Audio/Battery/Language/Time controls, the AudioProtection/BatteryAlert/
  Translation/clock wiring, en_US.json and the absence of Policies/Work
  safety/Pomodoro (the Gemini script check was replaced by absence checks in
  D-200); `control-center-checks.sh` settings step 3 and its result are
  updated; SETTINGS-2, decision D-196 and the comparison rows (Settings UI
  99 %, Settings shell/Hyprland options 72 %, Settings input/date 100 %,
  Battery thresholds 90 %, Translations tooling 60 %) are updated.
- **Validation on the Dell Latitude 5300 (2026-12-30):** `qml-lint.sh
  --require-qt` 5/5 (0 errors, 86 files); `bash -n` on the modified scripts;
  `verify-control-center.sh` **443 PASS / 0 FAIL**, `verify-shell.sh` **360 PASS /
  0 FAIL**, `verify-power.sh` **79 PASS / 0 FAIL**. The new state keys were added
  to the live `~/.config/quickshell-state/settings.json` and the shell was
  restarted cleanly (`Configuration Loaded`, no QML errors). **Not** exercised
  live: audio protection clamping, auto-suspend, the Gemini call (needs an API
  key/network) and generated translations beyond bundled en_US.

## Gemini translation generator removed (D-200, Phase 11)

User request: "Remove the 'Generate Translation with Gemini' feature
completely. I will never need it."

- **Removed:** `hypr/scripts/ui-translate.sh`; the Settings → General →
  Language "Generate translation with Gemini" subsection (locale field,
  Generate button, `translateLocaleDraft`/`translating` state, `generateTranslation()`
  and `translateProc`); generated-locale scanning/loading in `Translation.qml`
  (`~/.config/quickshell-state/translations`, `availableGeneratedLanguages`,
  `generatedTranslations`, `scanGenerated`, `generatedFile`); the
  `Generate translation with Gemini` and `Generate` keys in `en_US.json`.
- **Kept:** the Interface Language selector and bundled `en_US.json` loading
  via `Translation.qml` (now lists bundled locales only, sorted).
- **Checks/docs:** `verify-control-center.sh` Language and Translation checks
  updated, the Gemini script check replaced by absence checks (`qml_absent` for
  the UI/script/token references, `test ! -e` for `ui-translate.sh`);
  `control-center-checks.sh` settings text/result updated; D-196 amended,
  SETTINGS-2 and comparison rows updated (Translations tooling 60 % → 40 %).
- **Validation on the Dell Latitude 5300 (2026-12-30):** `bash -n` on the
  modified scripts; `qml-lint.sh --require-qt` 5/5 (0 errors in 88 files);
  `verify-control-center.sh` 481 PASS / 0 FAIL; shell restarted cleanly
  (`Configuration Loaded`, no QML errors).

## Bar page parity (D-197, Phase 11)

User request: "In 'Settings UI', I need parity of the Bar tab with
dots-hyprland". Compared our `Settings.qml` Bar page with dots
`modules/settings/BarConfig.qml` and ported its sections in dots order:
Notifications (unread count; our DND switch stays in the section),
Positioning (bar position, automatically hide, corner style, group style), Tray
(pinned by default, tint icons), Utility
buttons (six visibility switches), Workspaces (always show numbers, show app
icons, tint app icons, workspaces shown, Super number delay) and
Tooltips (click to show; removed by D-333). Weather and the keyboard toggle are not offered:
weather is out of scope for v1 and the on-screen keyboard was skipped (D-50).
The old top-left icon field was removed on user request ("I don't need the
'Top-left icon' option. Is it even in dots-hyprland?"): dots declares
`Config.options.bar.topLeftIcon` in `Config.qml` but exposes no control for it
in `BarConfig.qml`; `ShellSettings.topLeftIcon` stays config-only in
`settings.json` (D-186).

- **Settings state:** `ShellSettings` adds `barAutoHide`, `barBorderless`,
  `barUnreadCount`, `barTooltipsClickToShow` (removed by D-333), `trayMonochromeIcons`,
  `trayInvertPinnedItems`, `trayPinnedItems` (`["Fcitx"]`),
  `barUtilShow{ScreenSnip,ColorPicker,MicToggle,DarkModeToggle,PerformanceProfileToggle,ScreenRecord}`
  (dots defaults: snip/dark on, rest off), `workspaceShown` (1–30, default 10),
  `workspaceShowAppIcons`, `workspaceMonochromeIcons`,
  `workspaceAlwaysShowNumbers`, `workspaceShowNumberDelay` (0–1000, default
  300), with load/payload and setters. `control-center.sh`/`dock.sh` write the
  defaults into a fresh `settings.json`. On follow-up user request the Number
  style selector and its setting were removed — workspace numbers are always
  normal (old `han`/`roman` values in settings.json are ignored).
- **Bar behaviour:** `BarWindow.qml` auto-hide (`barAutoHide`) translates the
  bar offscreen with a `Behavior`, drops the exclusive zone to 0, and swaps the
  input mask to a 2 px edge `hideStrip` until a parent `MouseArea` (dots
  `Bar.qml` `hoverRegion`, `acceptedButtons: Qt.NoButton`, `hoverEnabled` only
  while auto-hide is on) sees hover on the strip or the revealed bar; while
  revealed the mask is a stationary `revealedMask` at the bar's resting edge
  footprint (the translated bar's own mask would move offscreen). When
  auto-hide is off the mask is the same stationary `revealedMask` (`revealed`
  is true); it covers the bar surface footprint (`barSurfaceTop` inset for
  float, otherwise the edge zone) and never the moving `barSurface`.
  **Regression fix (1):** the first version used a window-wide `HoverHandler`,
  which grabbed exclusive hover and stopped the bar's MouseAreas from working
  (user report "I'm not able to click the top bar now"); the no-`HoverHandler`
  rule is now checked by `verify-shell.sh`. **Regression fix (2):** the follow-up
  version pointed the mask at `bar.maskItem` (`barSurface`) when auto-hide was
  off; Quickshell's `Region` only rebuilds when the mask item's own
  x/y/width/height change (its `build()` maps the item to scene and it connects
  only to that item's geometry signals), so when auto-hide was turned off while
  the bar was translated by `barHolder`, the mask was built at the offscreen
  rest position and never updated — the bar slid in but was unclickable (user
  report "After I turn bar auto-hide off, I can't click anything in it").
  `Bar.qml` no longer exposes `maskItem`; `BarWindow.qml` masks with the
  stationary `autoHideMaskItem` in both modes and `verify-shell.sh` checks that
  the mask never references the moving surface. `BarGroup.qml` becomes
  transparent and `Bar.qml` draws 1 px `colOutlineVariant` separators when
  `barBorderless` (Line-separated). `IndicatorsButton.qml` shows a dynamic
  count badge instead of the 8 px dot when `barUnreadCount` is on.
  `Tray.qml` derives pinned/unpinned lists from `trayPinnedItems` +
  `trayInvertPinnedItems`; icons moved into the new `TrayItem.qml` (monochrome
  effect toggled by `trayMonochromeIcons`, original image when off), and
  unpinned items open `TrayOverflow.qml` through `PanelHost`'s `tray` panel
  (`expand_more` `BarButton`). `UtilButtons.qml` binds each button's `visible`
  to its switch and adds `hyprpicker -a` (colour picker) and
  `wpctl set-mute @DEFAULT_SOURCE@ toggle` (mic) with muted icon tracking.
  `WorkspaceStrip.qml` uses `ShellSettings.workspaceShown` slots, shows app
  icons or dots, softens tint when `workspaceMonochromeIcons` is off, renders
  numbers for `workspaceAlwaysShowNumbers`/empty occupied slots and while Super
  is held (after `workspaceShowNumberDelay`), and maps labels through
  `Tokens.barWorkspaceNumberMap`. `ShellState.superDown` is driven by the
  `quickshell:workspaceNumber` `GlobalShortcut` in `shell.qml` and the
  `SUPER_L`/`SUPER_R` binds in `keybinds.lua` (dots
  `GlobalStates.superDown`). `BatteryProfile.qml` toggles the battery tooltip
  on click when `barTooltipsClickToShow` is on (removed by D-333).
- **Chrome/deps/checks/docs:** `Tokens.js` gains auto-hide strip, borderless
  separator, tray overflow, soft tint and workspace number tokens/maps;
  `hyprpicker` is added to `common/dependencies/hyprland.txt`; `en_US.json` has
  the new Bar labels; `Settings.qml` uses `Rect` for the style option like dots;
  `verify-control-center.sh`/`verify-shell.sh` gain D-197 checks;
  `control-center-checks.sh` settings step 4 describes the new page;
  SETTINGS-2/BAR-3/4/5/11/12, decision D-197 and the comparison rows (Settings
  UI 99 %, Settings options 85 %, Bar layout 97 %, auto-hide 60 %, workspaces
  95 %, util buttons 90 %, indicators 90 %, tray 80 %, tooltips 55 %, colour
  picker 40 %) are updated.
- **Validation on the Dell Latitude 5300:** `qml-lint.sh --require-qt`
  5/5 (0 errors in 88 files), `bash -n` on the modified scripts;
  `verify-control-center.sh` **470 PASS / 0 FAIL**, `verify-shell.sh` **378
  PASS / 0 FAIL**, `verify-power.sh` **79 PASS / 0 FAIL**. The shell
  auto-reloaded cleanly (`Configuration Loaded`, no QML errors) and the Bar page
  was captured showing all sections; live state tests applied borderless groups
  + 15 Roman-numbered workspace slots, and auto-hide hid the bar with its space
  released and revealed it when the cursor entered the top 2 px strip (settings
  and cursor restored afterwards). `verify-hyprland.sh` currently has one fail:
  the new `hyprpicker` dependency is listed but not yet installed (needs
  `bash common/scripts/hyprland.sh` with sudo); tray overflow with live tray
  items, the click-to-show battery tooltip and the mic/colour-picker clicks
  were not exercised interactively.

## Settings row padding/dimension parity (D-198, Phase 11)

User report: "In the Settings UI, some options are toggles. These show hover
highlight. Some are increase/decrease options with no hover effect. The
alignment of these is different due to padding difference. Please check in
dots-hyprland and make these paddings and dimensions have parity."

Checked dots-hyprland's sources: its settings use
`QT_QUICK_CONTROLS_STYLE=Basic`, where `Button` has `padding: 6` and
`horizontalPadding: padding + 2`, i.e. 8 px left/right content padding.
`ConfigSwitch` is a `RippleButton` (a `Button`) whose background fills the row
(the hover highlight) while its `contentItem` `RowLayout` is inset by that 8 px.
`ConfigSpinBox` and `ConfigSlider` are plain `RowLayout`s with
`Layout.leftMargin: 8` / `Layout.rightMargin: 8` instead (no row hover), and
`ConfigSpinBox` is 35 px tall while the switch row is 24 px content + 8 × 2 =
40 px.

Our `ConfigSwitch` kept the full-width hover/ripple background but omitted the
horizontal content inset, so toggle icons/labels started at x = 0 and the
switch ended at the section edge, 8 px off from the spin-box/slider rows.
**Fix:** `ConfigSwitch.qml` anchors its content `RowLayout` with
`leftMargin`/`rightMargin: Tokens.settingsRowPadding` (8 px) and sets
`implicitWidth: row.implicitWidth + Tokens.settingsRowPadding * 2` (dots
`implicitContentWidth + leftPadding + rightPadding`). Vertical dimensions are
unchanged and match dots: 40 px switch row, 35 px spin box, 48 px slider.
`verify-control-center.sh` adds two D-198 checks; decision D-198 and the
comparison row were updated. Validation on the Dell Latitude 5300:
`qml-lint.sh --require-qt` 5/5 (0 errors in 88 files),
`verify-control-center.sh` **474 PASS / 0 FAIL**, shell restarted cleanly
(`Configuration Loaded`, no QML errors). Reports
`docs/reports/2026-12-30-qml-lint.txt` and
`docs/reports/2026-12-30-verify-control-center.txt` refreshed.

## Settings UI left-alignment consistency (D-199, Phase 11)

User report: "There's an inconsistency in the entire Settings UI. Some titles
and options are aligned correctly. In some areas, the section titles and the
options are not aligned, as if the options are indented. Make the alignment
similar for everything. The section titles should be left aligned with the
options."

Cause: after D-198 the switch rows (8 px content inset), spin-box/slider rows
(`Layout.leftMargin: 8`) and subsection labels (`gapTiny` 2) started further
right than `ConfigSection` headings and the rows without left padding
(`ConfigSelectionArray` chips, buttons, fields, Quick preview) at 0. A first
attempt added matching left margins to headings/rows and shifted titles to
8 px, but the Quick preview row lost 16 px and its `Choose file` button
truncated, so the opposite direction was used.

**Fix:** every title and option shares the existing 0 edge.
`ConfigSwitch.qml` drops the left content inset and keeps the right 8 px inset
(`anchors.rightMargin: Tokens.settingsRowPadding`) and the full-width
hover/ripple background, with
`implicitWidth: row.implicitWidth + Tokens.settingsRowPadding`.
`ConfigSpinBox.qml` and `ConfigSlider.qml` drop `Layout.leftMargin` and keep
`Layout.rightMargin: Tokens.settingsRowPadding`. `ConfigSubsection.qml` drops
the header's `Layout.leftMargin: Tokens.gapTiny`, and `InfoRow` in
`Settings.qml` drops its `Layout.leftMargin`. Section headings and selection
arrays were already flush left. Vertical metrics are unchanged (40 px switch
row, 35 px spin box, 48 px slider). `verify-control-center.sh` replaces the
two D-198 insets checks with D-199 flush-left checks.

Validated on the Dell Latitude 5300 (2026-12-30): settings Quick page
screenshot shows the section heading, preview, chips, switches, subsection
labels and notice sharing the same left edge, and `Choose file` renders fully;
shell restarted cleanly (`Configuration Loaded`); `qml-lint.sh --require-qt`
5/5 (0 errors in 88 files); `verify-control-center.sh` **480 PASS / 0 FAIL**;
reports refreshed in `docs/reports/`.

## Background page parity (D-201, Phase 11)

User request: "In 'Settings UI', I need parity of the Background tab with
dots-hyprland. Let me know if any feature requires discussion." Compared with
dots `modules/settings/BackgroundConfig.qml`, the Background page was missing
Parallax, Widget: Clock (cookie/digital + quote) and Widget: Weather; those
widgets need the shell to draw the wallpaper, which hyprpaper currently owned.
Discussed and confirmed with the user: replace hyprpaper with a Quickshell
background layer; implement the Weather service + widget; omit the cookie
clock's Gemini AI styling (D-200); initially keep the existing Wallpaper
folder / Accent colour / Regenerate palette sections (later removed — see
amendment below); integrate the clock with the lock screen.

**Implementation:** `Background.qml` renders one bottom-layer panel per screen
(shared wallpaper path from `ShellSettings.wallpaper`, cover scale, vertical /
workspace / sidebar parallax, workspace zoom, hidden while fullscreen) and hosts
the widget canvas. `BackgroundWidget.qml` handles free dragging (saves x/y)
and leastBusy/mostBusy placement via `scripts/least-busy-region.py` (Pillow
sliding-window variance + dominant colour; no OpenCV). `CookieClock.qml` and
its components port the cookie clock (Canvas rounded-star `ShapeCookie`
replacing the uninitialised dots rounded-polygon submodule, sine cookie, marks,
digits, hands, date styles, quote); `ClockDigital.qml` ports the digital clock
with Google Sans Flex `wdth`/`ROND` axes, vertical split, date, quote and
animate-change. `Weather.qml` fetches wttr.in with curl+jq (QtPositioning GPS or
city, SI/US, interval) for `BackgroundWeather.qml`. `ShellSettings` gains and
persists the `bg*` and weather keys (setters `save(false)`); `control-center.sh`
and `dock.sh` defaults updated; `qt6-positioning` and `python-pillow` added to
`shell.txt`. `Settings.qml` adds the dots sections in dots order, using the new shared
`FilledTextArea`, and moves the weather service controls (GPS, Fahrenheit,
City name, Polling interval (m) 5–50 step 5) to a Weather section on the
Services page like dots `ServicesConfig.qml` (Background → Widget: Weather
keeps only Enable + placement); `LockSurface.qml`
renders `ClockContent` with `locked: true`. hyprpaper is removed
(`hyprpaper.conf`, autostart, theme-apply state/IPC, dependency, old state and
symlink cleanup). `verify-control-center.sh` / `control-center-checks.sh` /
`verify-shell.sh` assert the shell background layer, the Background controls,
the weather service and the absence of hyprpaper.

**Validation on the Dell Latitude 5300 (2026-12-30):** live screenshots of the
Background page, cookie clock + quote, digital clock + date + quote, weather
pill and workspace parallax on an empty workspace with no new QML warnings;
`qml-lint.sh --require-qt` 5/5 (0 errors in 112 files);
`verify-control-center.sh` **528 PASS / 0 FAIL**;
`verify-shell.sh` **397 PASS / 0 FAIL**; reports committed in
`docs/reports/2026-12-30-{qml-lint,verify-control-center,verify-shell}.txt`.
Not exercised interactively: locking to check the locked clock style, the GPS
path, and drag-save.

## Standalone floating settings window (D-202, Phase 11)

User request: "IN dots-hyprland, is the Settings UI a real Hyprland floating
window? ... I need ours to be the same." In dots-hyprland the settings UI is
`settings.qml` — a separate Quickshell app (`//@ pragma UseQApplication`,
`ApplicationWindow`, title `illogical-impulse Settings`) launched with
`qs -p ~/.config/quickshell/ii/settings.qml` from Super+I and the sidebar
settings button, and floated by
`hl.window_rule({ match = { title = "^(illogical-impulse Settings)$" }, float = true })`.
Ours was an in-shell layer-shell overlay (`Settings.qml` `PanelWindow` +
`ShellState.overlay === "settings"`).

**Implementation:** renamed `Settings.qml` → `settings.qml` and converted the
root to `ApplicationWindow` (`UseQApplication`, title `my-arch-linux Settings`,
1100×750, min 750×500, `color: Theme.c.colLayer0`, `onClosing: Qt.quit()`);
the scrim and `WlrLayershell` properties are gone, Esc/close call `root.close()`,
and the wallpaper/cheatsheet buttons delegate to the shell through
`qs -c shell ipc call shell open wallpaper|cheatsheet` (the standalone process
has its own `ShellState`; theme/bar/DND setters still write the watched state
files). `shell.qml` no longer instantiates `Settings {}` or handles `case
"settings"`; Super+Comma (`keybinds.lua`, `local settingsApp`) and the control
center settings button (`Quickshell.execDetached(["qs", "-p",
Quickshell.shellPath("settings.qml")])`, sidebar closed first like dots) launch
the window; `modules/rules.lua` gains the float window rule. `verify-control-center.sh`,
`verify-shell.sh` and `verify-hyprland.sh` assert the new architecture and
reject the old overlay; SETTINGS-1/5, DESIGN-14, roadmap and the comparison row
(99 % → 100 %) updated.

**Validation on the Dell Latitude 5300 (2026-12-31):** restowed (`stow
--restow ... quickshell hypr`), `hyprctl reload` ok; `qs -p
~/.config/quickshell/shell/settings.qml` loads cleanly (`Configuration Loaded`,
no QML warnings), `hyprctl clients` shows title `my-arch-linux Settings`, class
`org.quickshell`, `floating: true`, 1100×750; closing it exits the process;
`qml-lint.sh --require-qt` 5/5 (0 errors in 112 files);
`verify-control-center.sh` **539 PASS / 0 FAIL**; `verify-shell.sh` **397 PASS /
0 FAIL**; `verify-hyprland.sh` 91 pass / 1 fail (pre-existing missing
`hyprpicker` package, unrelated). Reports refreshed in `docs/reports/`.

## Control center container, animation, shadow and lifecycle parity (D-204, Phase 11)

User question: "Does our control center differ from the dots-hyprland one in
terms of the container, open, close animations, etc.? Not the content." then
"Make these identical", confirmed as full dots parity (including dots'
`HyprlandFocusGrab` + `OnDemand` focus, amending SHELL-2/D-123). The geometry
already matched D-172, but the container and behaviour did not: ours was a
`Rectangle` inside the full-screen `quickshell-panel` window (no animation, no
shadow, unloaded on close, `WlrKeyboardFocus.None`, no click-outside grab) while
dots `SidebarRight.qml` is a dedicated 460 px right-anchored layer window
(`quickshell:sidebarRight`) animated by Hyprland's
`hl.layer_rule({ match = { namespace = "quickshell:sidebarRight" }, animation =
"slide right" })`, with `StyledRectangularShadow`, a keep-loaded Loader
(`keepRightSidebarLoaded` default true), `OnDemand` keyboard focus + Esc and
`GlobalFocusGrab` (`HyprlandFocusGrab`).

**Implementation:** new `shell/SidebarRight.qml` (Scope + `PanelWindow`
`quickshell:sidebarRight`, 460 px right/top/bottom, 5 px margins + 10 px left
margin, `WlrKeyboardFocus.OnDemand` while open, `GlobalFocusGrab`
add/remove/dismissed, keep-loaded `Loader` with `ShellSettings.sidebarKeepLoaded`
and Esc handling, `IpcHandler target: "sidebarRight"` `toggle`/`close`/`open`,
global shortcuts `sidebarRightToggle`/`Open`/`Close`); new
`shell/GlobalFocusGrab.qml` (dots `services/GlobalFocusGrab.qml` port);
`ControlCenter.qml` now draws the layer-0 surface + `RectangularShadow` (blur
0.9 × elevationMargin, offset (0, 1), spread 1, `colShadow`, cached) and keeps
its content column; `PanelHost.qml` loses the control-center branch/geometry
(now anchored popups only, `isOpen` excludes `control`); `shell.qml` instantiates
`SidebarRight {}`; `ShellSettings.sidebarKeepLoaded` (default true) with the
Settings → Quick → Bar & screen switch "Keep right sidebar loaded";
`modules/rules.lua` adds blur + `slide right` for `quickshell:sidebarRight`;
`keybinds.lua` binds Super+C to `quickshell:sidebarRightToggle` (the `shell
toggle control` IPC alias stays). `verify-control-center.sh`,
`verify-hyprland.sh`, `verify-shell.sh` and `control-center.sh` updated
(stow links, SidebarRight/content split, slide-right/blur rules, shadow, focus
grab, keep-loaded, IPC/global shortcuts, keybind). SHELL-2, D-123, D-172
amended; D-204 recorded; design-system and comparison row (92 % → 95 %) updated.

**Follow-up fix:** the `quickshell:sidebarRight` blur rule initially lacked `ignore_alpha`, so the layer blur also hit the window's transparent 5/10 px margins and the elevation-shadow pixels — a pale halo around the panel. Dots sets `ignore_alpha = 0.79` on every `quickshell:.*`; ours now uses `blur = true, ignore_alpha = 0.5` (same as bar/panel/dock, so the colLayer0 surface still blurs at max auto transparency). Verified live with `grim` crops before/after; `verify-hyprland.sh` asserts the threshold and its generic transparent-area guard now includes the sidebar namespace.

## Interface page parity (D-205, Phase 11)

User request: "In the Settings UI, I need the 'Interface' tab to have 100%
parity or close." Scope confirmed in discussion: implement everything including
Google Lens and Translator, do what dots-hyprland does for the region selector,
left corners and power-password default, and follow dots defaults.

- `settings.qml` Interface page rebuilt in dots `InterfaceConfig.qml` order
  (Cheat sheet, Dock, Lock screen, Notifications, Overlay: General/Crosshair/
  Floating Image, Region selector, Sidebars, On-screen display, Overview,
  Wallpaper selector, Fonts) followed by our Appearance & accessibility,
  Touchpad & keyboard and Shell sections; `sidebarKeepLoaded` moved from Quick
  to Interface → Sidebars.
- `ShellSettings.qml` gains all `Interface` keys (load/payload/setters,
  `save(false)`; font changes schedule a shell reload); `Tokens.js` reads the
  seven font families from `settings.json` at shell start (XHR file read
  enabled in `shell-start.sh`) and the new `shell` IPC `reload` calls
  `Quickshell.reload(true)`; `cheatsheetSuperKey`, symbol maps, split keycaps
  and font sizes wired into `Cheatsheet.qml`; Dock switches wired into
  `Dock.qml` (enable, hover-to-reveal/empty workspace, pinned, tint icons);
  `NotificationPopups.qml` uses `notifTimeout`/force monitor; `Osd.qml` uses
  `osdTimeout`; `Overview.qml` uses enable/center/scale/columns/orders;
  `WallpaperSelector.qml` opens a native `FileDialog` when the system picker is
  on.
- Lock: `Lock.qml`/`LockSurface.qml`/`ClockContent.qml`/`LockContext.qml`
  consume all nine lock settings; `lockUseHyprlock` is respected in `Lock.qml`
  and `lock.sh` (dots default false; `lockRequirePasswordToPower` default false,
  amending IDLE-4); `lockUnlockKeyring` runs `shell/scripts/keyring-unlock.sh`
  with `UNLOCK_PASSWORD`; `lockLaunchOnStartup` uses the new persisted
  `~/.config/quickshell-state/instance` check in `ShellState.qml`.
- Overlay: new `Overlay.qml`, `OverlayContent.qml`, `OverlayFrame.qml`,
  `OverlayTaskbar.qml`, `Crosshair.qml`/`CrosshairContent.qml`,
  `FloatingImage.qml`/`ImageDownloaderProcess.qml` (layer `quickshell:overlay`,
  Super+G/`overlay` IPC, persisted `overlay.json`, curl/file); instantiated in
  `shell.qml`; rules.lua `no_anim` + `ignore_alpha = 1`.
- Region selector: new `RegionSelector.qml`, `RegionSelection.qml`,
  `RegionFunctions.qml`, `TargetRegion.qml`,
  `RectCornersSelectionDetails.qml`, `CircleSelectionDetails.qml`,
  `CursorGuide.qml`, `OptionsToolbar.qml`, `ScreenshotAction.qml`,
  `TempScreenshotProcess.qml`, plus `scripts/find_regions.py`,
  `find-regions-venv.sh`, `lens-search.sh`; `region` IPC + `region*` shortcuts;
  keybinds route Print/Super+Shift+S/X/A/R and Super+Alt+R through it with
  script fallbacks; `record.sh` accepts a `geometry` region; `imagemagick`,
  `swappy`, `python-opencv`, `python-numpy` added to `control-center.txt`.
- Sidebars: new `SidebarLeft.qml`, `SidebarLeftContent.qml`,
  `TranslatorSidebar.qml` (translator tab; AI/Anime excluded),
  `ShellState.sidebarLeftOpen` + toggle helpers, Super+A/B/O and
  `sidebarLeft*` shortcuts/IPC, `quickshell:sidebarLeft` blur + `slide left`
  rule; corner-open interaction in `ScreenCorners.qml` (hover/click/corner-end,
  scroll brightness/volume with OSD, visualize, bottom placement, fullscreen
  skip; left corners toggle the left sidebar, right corners the control
  centre); `ControlCenter.qml` sliders/quick toggles become config-driven
  (Android and Classic styles, columns, supported toggle types).
- Deps/checks: `curl`, `file` added to `shell.txt`; `verify-shell.sh`,
  `verify-idle.sh`, `shell-checks.sh` updated; comparison rows and parity
  adjusted.
- Validation on the Dell Latitude 5300 (2026-12-31): `bash -n` on changed
  scripts; `python3 -m py_compile` on `find_regions.py`; `qml-lint.sh` 5/5
  (0 errors in 135 files); packages installed and restowed by `shell.sh` /
  `control-center.sh`; reload fixes — missing `Quickshell.Hyprland` import for
  `GlobalShortcut` in `SidebarLeft.qml`, `Overview.qml` root `parent`
  reference replaced with `root.width`, unused `RegionSelection.onBorderColor`
  removed (D-120); shell restarted cleanly and `qs -c shell ipc call shell
  reload` verified; `verify-shell.sh` 451/0, `verify-control-center.sh`
  552/0, `verify-idle.sh` 166/0, `verify-hyprland.sh` 96/1 (pre-existing
  missing `hyprpicker`); stale checks updated for the configurable OSD timeout
  (default 1000 ms, dots) and the D-201/D-205 clock/dock/quick-toggle layout.
  Interactive checks remain (`shell-checks.sh interface`).

## Interface tab trimmed to dots options only (D-206, Phase 11)

User request: "On the Interface tab in Settings UI, make the options same as
dots-hyprland. Maybe ours has too many options compared to dots-hyprland."

After D-205 the Interface page carried three extra sections dots does not have
anywhere in its settings: Appearance & accessibility, Touchpad & keyboard and
Shell (cheatsheet and dock-pins buttons). Removed all three from `settings.qml`
so the page matches dots `InterfaceConfig.qml` exactly in sections and order;
the `ShellSettings` keys remain persisted and config-only (`settings.json`),
cheatsheet stays on Super+/ and dock pins stay in the dock context menu. The
dead pointer/key-repeat drafts and the dock branch of the shared app picker
were removed. `verify-control-center.sh` asserts the extra titles are absent and
dock pin editing lives in `Dock.qml`; `control-center-checks.sh` and the
comparison row were updated; D-206 amends D-205, SETTINGS-2 and SETTINGS-6.
Validated on the Dell Latitude 5300 (2026-12-31): `qml-lint.sh` 5/5 (0
errors), Settings window loads cleanly, `verify-shell.sh` 451/0 and
`verify-control-center.sh` 555/0.

## ConfigSelectionArray chip height (D-211, Phase 11)

User report: "Under the 'Cheat Sheet' section, one of the buttons has a wrong
height. Particularly the macc icon." The Super key symbol chips sized
themselves from their label glyphs, and the ⌘ glyph (fallback font) has taller
metrics than the Nerd Font icons, making that chip taller. Ported the dots
`SelectionGroupButton` trick: the label is now inside an `Item` whose height
comes from a `TextMetrics` of "Abc" using the label font, with the `Text`
centred inside. Every chip now has the same height. A follow-up fixed the
vertical position of the ⌘ glyph: centring the `Text` line box centred its
26 px fallback-font line height (vs 18.8 px for regular text), leaving the ink
~2 px high. The label is now positioned from a `TextMetrics` on the actual
text so the centre of the glyph's ink (`tightBoundingRect`) lands on the chip's
vertical centre — verified with a Qt probe across all Super-key symbols and
text labels.

Follow-up (2026-12-31): ink-centring every label shifted word labels with
descenders (`Expressive`, `Fidelity`, `Tonal Spot` in Quick > Wallpaper &
Colors) above the chip centre, unlike dots' line-box centring. The formula now
applies only when `symbolOnlyLabel` is true (no ASCII letter or digit, covering
`⌘` and Nerd Font icons); word labels use `(parent.height - height) / 2`, the
same result as dots' `anchors.centerIn: parent`. Other shared settings widgets
were checked — none has a similar custom text-y formula, they all use
`Qt.AlignVCenter`/`anchors.centerIn`.

## Overview section info tooltip (D-210, Phase 11)

User request: "Can we add a (i) icon tooltip teaching how to open it? It'll be
more user friendly. The tooltip content would match the keyboard shortcut no
matter what it's changed to". `ConfigSection.qml` gained the same optional
tooltip info icon as `ConfigSubsection.qml` (colSubtext `info` symbol,
`WhatsThisCursor`, `StyledToolTip`). The Interface → Overview section passes
`tooltip: root.overviewTooltip`; `settings.qml` reads `hyprctl binds -j` at
startup, when the Interface page opens and on window activation, matches the
bind whose `arg` contains `toggle overview` (fallback: description contains
`overview`), and formats `modmask` + key the same way as `Cheatsheet.qml`, so
the tooltip follows any keybind change after a Hyprland reload. No bind found
falls back to generic wording. The tooltip also notes the workspace-strip
right-click. `verify-shell.sh` checks the ConfigSection tooltip support and
the live lookup; `shell-checks.sh interface` asks the reviewer to verify the
tooltip follows a changed keybind.

## Force-monitor picker (D-207, Phase 11)

User feedback: "it's weird having to type in a monitor." The Interface →
Notifications → Force specific monitor option now shows a
`ConfigSelectionArray` picker of the live Hyprland monitors (`hyprctl monitors
-j`, fallback `Quickshell.screens`) instead of dots' free-text
`MaterialTextArea`; the stored key/behavior (`notifForceMonitorEnable`,
`notifForceMonitorName`) is unchanged, and the setting can still be edited in
`settings.json`. Deliberate deviation from dots recorded as D-207; validated on
the Dell: `qml-lint.sh` 5/5, Settings window loads cleanly, picker lists
`eDP-1`.

## Fonts as installed-font dropdowns (D-208, Phase 11)

User request: "Can the fonts be dropdowns in ours?" Added shared
`ConfigDropdown.qml` (M3 filled field + popup with filter/search and
scrollable list, keyboard navigation) and replaced the seven Fonts
`FilledTextArea` fields with it; options come from `fc-list : family`
(refreshed on startup and when Interface opens), with the configured family
always included. Same `setFontFamily` keys and shell-reload behavior.
Deliberate deviation from dots' free-text fields, recorded as D-208;
validated on the Dell: `qml-lint.sh` 5/5, Settings window loads cleanly.

## Corner value scroll: sidebar covers the bar (D-209, Phase 11)

User report: with corner-open "Value scroll" off, scrolling the top-left corner
still changed brightness. The corner wheel handler was already gated by
`cornerOpenValueScroll`; the scroll reached the bar's unconditional left-side
wheel handler because the left sidebar started below the bar. Dots' sidebar
spans the full screen height and covers the bar (dots' bar is
`ExclusionMode.Ignore`). Removed `exclusiveZone: 0` from `SidebarLeft.qml`
(setting it resets exclusionMode to Normal) and set
`exclusionMode: ExclusionMode.Ignore`; verified `hyprctl layers` now reports
`0 0 460 1080` and the sidebar absorbers wheel events at the top-left corner.
`verify-shell.sh` checks added; D-209 recorded.

## Services page parity with dots ServicesConfig (D-212, Phase 11)

User request: "Now let's make Settings > Services match dots-hyprland".
Clarified scope: remove the extra Default apps and OCR & translation sections
(config-only), skip AI and Music Recognition (no backing service), and
implement the Search settings in the launcher. The Services page now follows
dots `ServicesConfig.qml`: Networking (`networkingUserAgent` sent as curl `-A`
by Weather and ImageDownloader), Resources (`resourcesUpdateInterval`, default
3000 ms, drives `Stats.qml`), Save paths (`screenRecordSavePath` read by
`record.sh` from `settings.json`; `screenSnipSavePath` UI field), Search
(`searchSloppy`, prefix fields, `searchEngineBaseUrl`, config-only
`searchExcludedSites`) and Weather (D-201). Default apps stay configured
through `mimeapps.list`/`xdg-mime` and `ocrTargetLang` stays in `settings.json`.

`Launcher.qml` gained dots `LauncherSearch.qml` parity: configurable prefixes
(actions `/`, apps `>` fixed, clipboard `;`, emojis `:`, math `=`, shell
command `$`, web search `?`), default command/math/web results without a
prefix, launcher actions (`dark`, `light`, `wallpaper`, `wipeclipboard`,
`reload`), and sloppy Levenshtein scoring via the ported `shared/Levendist.js`.
Emoji data lives in `shell/assets/emoji.txt` (dots `fuzzel-emoji.sh` data);
math uses `qalc` (`libqalculate` added to `shell.txt`).

Validation on the Dell: `qml-lint.sh` 5/5, shell restarted cleanly, Settings
window and launcher overlay loaded without QML errors, `verify-shell.sh`
465/0, `verify-control-center.sh` 584/0. Interactive checks still pending for
the launcher prefixes and new Settings fields (`shell-checks.sh launcher`,
`control-center-checks.sh`). Note: the host `settings.json` was re-written once
through `ShellSettings` to add the new keys; the wallpaper selection was
restored with `theme-apply.sh` afterwards — other values are at defaults.

## Settings → Advanced parity (D-213, Phase 11)

User request: make Settings → Advanced 100 % parity with dots-hyprland.

- **UI:** the Advanced page now matches dots `AdvancedConfig.qml` exactly —
  one Color generation section with Shell & utilities, Qt apps, Terminal and
  Force dark mode in terminal switches plus Terminal Harmony, Harmonize
  threshold and Foreground boost spin boxes (same icons, order, ranges, steps,
  tooltips and translation keys). The extra Configuration / State file section
  is gone; the state path copy remains on the Quick NoticeBox and the rail FAB.
- **Settings:** `ShellSettings.qml` persists `enableAppsAndShell`,
  `enableQtApps`, `enableTerminal` (all default true) and
  `terminalHarmonizeThreshold` (default 100) with setters that trigger a
  debounced `theme-apply.sh --palette`; `control-center.sh` seeds the same
  defaults.
- **Pipeline:** `theme-apply.sh` honours the switches like dots
  `switchwall.sh`/`applycolor.sh` — the master switch skips palette generation,
  `enableQtApps` skips `kdeglobals`/Konsole colour scheme/qt*ct configs,
  `enableTerminal` skips foot colours + OSC sequences + kitty theme and the
  foot/kitty reload signals. `palette-tool.py terminal` takes an optional 11th
  `apply` flag (0 derives terminal roles for Qt outputs without writing foot /
  sequence files) and the threshold is passed from settings instead of the
  hardcoded 100. Terminals also require the master switch, matching the dots
  tooltip.
- **Checks/docs:** `verify-control-center.sh` asserts the new settings, page
  wiring/labels, theme-apply handling and absence of the extra Configuration
  section; `control-center-checks.sh` step 8 rewritten; SETTINGS-2 and the
  comparison/HOW rows updated.
- **Validation on the Dell Latitude 5300 (2026-12-31):** `bash -n` clean,
  `palette-tool.py` and `en_US.json` parse, `qml-lint.sh` 5/5 (0 errors in 136
  files), `verify-control-center.sh` 591/0, and a throwaway sandbox run of
  `theme-apply.sh --palette` exercised all switch combinations plus the
  harmonize-threshold argument.

## Sidebar translator dots parity (D-214, Phase 11)

User request: the translator panel opened from the top-left corner must look
identical to dots-hyprland.

- **UI:** `TranslatorSidebar.qml` now mirrors dots `sidebarLeft/Translator.qml`
  instead of the previous custom design (side-by-side language row, two
  `FilledTextArea`s with underlines, hard-coded 17-language list, separate
  paste/clear/copy rows and error label). It has a target-language
  `TranslatorLanguageSelectorButton` at the top, a `TranslatorTextCanvas`
  output card with copy and web-search `TranslatorGroupButton`s, a
  source-language button, and a `TranslatorTextCanvas` input card with
  paste/clear `TranslatorGroupButton`s and a `%1 characters` counter. The
  vertical order is target → output → source → input inside a `Flickable`, with
  dots padding 4 and the `colLayer2` cards at least 150 px tall. The widgets
  live in `TranslatorLanguageSelectorButton.qml`, `TranslatorTextCanvas.qml`,
  `TranslatorGroupButton.qml`, `TranslatorSelectionDialog.qml` and
  `TranslatorDialogButton.qml`, reproducing dots styling with Theme/Tokens
  (ripple, radius, layer3 dialog buttons, radio rows). `SidebarLeftContent.qml`
  now draws the dots `sidebarLeftBackground` surface the transparent layer
  window was missing: `colLayer0` rectangle with 19 px radius and 1 px
  `colLayer0Border`, plus the elevation shadow, so the panel is opaque like
  dots instead of showing the desktop through it. The language picker
  (`TranslatorSelectionDialog.qml`) uses the dots translucent scrim
  (`colScrim50`, i.e. 50 % black) instead of opaque `colScrim`, and its list
  rows use the dots delegate left/right anchors with 15 px margins and 28 px
  row height instead of an ignored `x` offset, fixing the flush rows and the
  solid-black backdrop.
- **Behaviour:** languages come from `trans -list-languages -no-bidi` (sorted,
  `auto` first) and are chosen in a dots-style `SelectionDialog`; both
  languages default to `auto` like dots, translation is debounced 300 ms
  (`trans -brief -no-bidi -source … -target …`), paste uses the clipboard,
  clear empties the input, copy writes the output to the clipboard, and the
  search action opens `ShellSettings.searchEngineBaseUrl` with the configured
  excluded sites. `ShellSettings` persists `translatorSourceLanguage` and
  `translatorTargetLanguage` (default `auto`, `settings.json`), matching dots
  saving the languages in `config.json`.
- **Checks/docs:** `verify-shell.sh` asserts the dots translator components,
  the `trans -list-languages` command and the saved language settings; the
  comparison row and D-214 were updated. No dependency changes were needed.
- **Validation on the Dell Latitude 5300 (2026-12-31):** `qml-lint.sh` 5/5
  (0 errors in 141 files), `verify-shell.sh` 478/0, and a live shell reload
  (`qs -c shell ipc call shell reload`) reported "Configuration Loaded" with no
  `TranslatorSidebar` warnings or errors; a screenshot of the opened top-left
  panel confirmed the opaque layer-0 surface.

## AI chat and AI settings dots parity (D-215, Phase 11)

User request: implement the dots-hyprland AI feature (settings, panel, etc.) in
this project. Confirmed scope: full dots parity with the AI chat service and
left-sidebar tab, the dots AI policy selector on General, API keys in the login
keyring, and LaTeX/MicroTeX rendering deferred.

- **Service:** `shell/Ai.qml` (singleton) and `shell/ai/` (`ApiStrategy.qml`,
  `AiModel.qml`, `AiMessageData.qml`, `OpenAiApiStrategy.qml`,
  `GeminiApiStrategy.qml`, `MistralApiStrategy.qml`) port dots `services/Ai.qml`
  and its strategies. Requests are streamed with a generated bash curl script;
  the OpenAI-compatible, Gemini and Mistral formats are supported. Models:
  Gemini 2.5 Flash, Gemini 3 Flash, Mistral Medium 3, custom OpenAI-compatible
  models from `ShellSettings.aiExtraModels` (OpenRouter example), and local
  Ollama models discovered by `shell/scripts/ai/show-installed-ollama-models.sh`.
  System prompts come from `shell/defaults/ai/prompts` with
  `{DISTRO}`/`{DATETIME}`/`{WINDOWCLASS}`/`{DE}` substitutions. Function tools:
  `get_shell_config`, `set_shell_config` (new `ShellSettings.setField`),
  `run_shell_command` with Approve/Reject, `switch_to_search_mode`. Chat save/load
  and `/prompt` loading are included.
- **Keyring:** `shell/KeyringStorage.qml` stores the JSON record in gnome-keyring
  through `secret-tool` (`application=my-arch-linux`) like dots
  `KeyringStorage`; `libsecret` and `jq` were added to
  `common/dependencies/shell.txt`.
- **State:** `ShellSettings` persists `aiChatPolicy` (0 No / 1 Yes / 2 Local
  only), `aiSystemPrompt`, `aiTool`, `aiExtraModels`, `aiModel` and
  `aiTemperature` in `settings.json` (dots keeps these in config.json +
  `Persistent` states.json). Per D-112 the runtime data lives outside the
  stowed config: prompts and saved chats in `~/.config/quickshell-state/ai/`,
  the request script in `~/.cache/quickshell/ai/request.sh`.
- **UI:** `shell/AiChat.qml` is the left-sidebar Intelligence tab (dots order:
  Intelligence when the policy is not No, then Translator when enabled) and
  `SidebarLeftContent.qml` gates it on `aiChatPolicy !== 0`. Message rendering
  uses `AiMessage.qml` with `AiMessageTextBlock` (Qt `Text.MarkdownText`),
  `AiMessageCodeBlock` (language header, copy/save, Approve/Reject for a pending
  shell command) and `AiMessageThinkBlock` (collapsible), split by
  `AiMarkdown.js`; `AiMessageControlButton`, `AiAttachedFileIndicator`,
  `AiAnnotationSourceButton` and `AiSearchQueryButton` cover the remaining dots
  widgets. The chat has a status row (key/temperature/tokens), slash commands
  with suggestions (`/model`, `/prompt`, `/tool`, `/key`, `/save`, `/load`,
  `/clear`, `/temp`, `/attach`), Esc detach and `file://` clipboard attach.
  Code-block syntax highlighting and LaTeX rendering are not ported.
- **Settings:** General → Policies → AI (No / Yes / Local only, dots
  `policies.ai`) and Services → AI system prompt (dots `ServicesConfig`). This
  amends D-196 (Policies included, only the AI selector; Work safety/Pomodoro
  still excluded) and D-212 (AI section added; Music Recognition still skipped).
  Extra models, tool, temperature and model stay config-only in `settings.json`
  like dots.
- **Checks/docs:** `verify-shell.sh` adds 36 D-215 checks, `verify-control-center.sh`
  asserts the Services AI section and General AI policy selector and narrows the
  General exclusion check, `shell-checks.sh` describes the new interactive
  checks; comparison rows and D-215 were updated.
- **Validation on the Dell Latitude 5300 (2026-12-31):** `qml-lint.sh` 5/5
  (0 errors in 152 files), `verify-shell.sh` 513/0, `verify-control-center.sh`
  596/0; the shell reloaded cleanly (`Configuration Loaded`, no new QML
  warnings), the left sidebar opened, the AI service created its state/cache
  directories and seeded the keyring entry, the standalone settings window
  loaded cleanly, and a throwaway harness rendered `AiMessage` (Markdown/code/
  think blocks) and `AiChat` without errors (removed afterwards). Real
  API/Ollama responses and the interactive controls were not exercised (no API
  key or Ollama model on the host; run `shell-checks.sh interface`).
- **Follow-up fix (2026-12-31):** tooltips inside the AI panel were cut off at
  the panel/card/window borders because `shared/StyledToolTip.qml` was an
  in-window `Item` (D-193), while dots-hyprland uses a `QtQuick.Controls.ToolTip`
  popup (rendered above the window content and unaffected by `clip: true` or
  the 460 px layer window bounds). Verified a `ToolTip` popup does work in a
  Quickshell layer panel on the Dell, then rewrote `StyledToolTip.qml` as the
  dots ToolTip + `colTooltip`/`colOnTooltip` bubble with the same `shown` /
  `extraVisibleCondition` / `alternativeVisibleCondition` API (Qt positions and
  clamps the popup; `placement` kept for API compatibility only). Restored the
  `AiChat` input wrapper clip. `qml-lint.sh` 5/5 (0 errors in 152 files), shell
  reloaded cleanly (`Configuration Loaded`), and a temporary layer-panel harness
  confirmed the tooltip renders outside a clipped 460 px panel at the border
  (harness removed). Tooltip grow-in animation matched to dots
  `StyledToolTipContent`: the outer content Item reserves the full size while
  the bubble grows from 0 × 0 and fades in/out driven by the visibility
  condition, with 200 ms `expressiveEffects` bezier animations (was static
  before — the width/height Behaviors never fired because the bubble size did
  not depend on visibility). Harness screenshots confirmed the shown/hidden
  states.

## AI feature final QA vs dots-hyprland (D-216, Phase 11)

User request: a final QA run of the AI feature comparing every UI/UX aspect
with dots-hyprland.

- **Chat panel:** the status row became the dots top-center overlay pill
  (`statusBg`, border/shadow, `colLayer2` → `colLayer2Base` background change
  when scrolled) with `AiStatusItem.qml` tooltips for the API key, temperature
  and token input/output; scroll edge fades (gradient overlays) and a floating
  `AiScrollToBottomButton.qml`; the dots placeholder layout (secondaryContainer
  shaped icon with fade/offset/rotation, title, description) replaces the old
  plain column; `AiDescriptionBox.qml` shows the selected suggestion description
  with ↑/↓/Tab `KeyCap` hints above horizontal Flow suggestion chips; the input
  area animates its height, the send button has ripple/hover/pressed states,
  `/` and `/clear` command chips use the dots ApiCommandButton style, the
  model/tool indicators are plain icon+text rows with `service_toolbox` for the
  tool, `/test` was added, suggestions use fuzzy matching, and Ctrl+V probes
  cliphist for image/file entries (decoding into `Quickshell.cachePath`, with a
  plain-text fallback); Shift+Ctrl+V stays plain paste.
- **Messages:** `AiLoadingIndicator.qml` (rotating `progress_activity`) replaces
  the loading text; `AiMessageCodeBlock` gained the dots line-number column and
  command→bash label; `AiMessageThinkBlock` has the dots expand button and
  height/opacity collapse animation; Ctrl+S saves an edit; text links close the
  sidebar; `AiAttachedFileIndicator` detects the mime type with `file` and shows
  the matching icon plus a rounded image preview (`identify` + OpacityMask);
  message cards use the dots `radiusNormal` + `colLayer1`.
- **Sidebar and bar:** `SidebarLeftContent` now uses the dots `Toolbar` metrics
  (56 px `colSurfaceContainer` pill, 8 px padding, 40 px tabs, sliding
  `colSecondaryContainer` indicator driven by a reactive `targetItem`), keeps
  both tab pages loaded so state survives tab switches, switches tabs on wheel
  and Ctrl+PageUp/PageDown, and shows the dots empty placeholder text
  ("Enjoy your empty sidebar..."). `BarLogoButton` shows the dots `showPing`
  dot on the previous icon when an AI response finishes while the sidebar is
  closed.
- **Service:** `Ai.rebuildModels()` rebuilds the model maps when the AI policy,
  `aiExtraModels` or the Ollama list changes; under Local only online models are
  dropped while local custom/Ollama models remain selectable.
- **Not ported:** sidebar expand/pin/detach (Ctrl+O/P/D) and swipe tab gesture,
  code-block syntax highlighting, LaTeX/MicroTeX, `sidebar.ai.textFadeIn` chunk
  animation, web favicons in annotation source chips.
- **Validation on the Dell Latitude 5300 (2026-12-31):** `qml-lint.sh` 5/5
  (0 errors in 156 files), `verify-shell.sh` 536/0 (23 new D-216 checks),
  `verify-control-center.sh` 596/0; shell restarted cleanly; layer-panel
  harness screenshots confirmed the placeholder, status pill, message blocks
  (Markdown/code line numbers/think), suggestion description + keycap chips,
  Scroll to Bottom button and attached image preview; a real sidebar screenshot
  confirmed the toolbar pill with the active indicator and the placeholder.
  Real streaming replies and interactive hover/key checks were not exercised
  (no API key/Ollama; run `shell-checks.sh interface`).

## Built-in AI model list refreshed (D-217, Phase 11)

User request: replace the outdated dots-hyprland built-in models with current
Gemini, OpenAI and DeepSeek variants. Researched the provider docs on
2026-12-31 (Gemini `aistudio.google.com/docs/models`, OpenAI
`developers.openai.com/api/docs/models`, DeepSeek
`api-docs.deepseek.com/quick_start/pricing`); the user picked:

- **Gemini Helium** (`gemini-helium`) — Gemini API format, key slot `gemini`,
  endpoint `generativelanguage.googleapis.com/v1beta/models/gemini-helium:streamGenerateContent`.
- **GPT-6.2 Sol** (`gpt-6.2-sol`) — OpenAI-compatible, key slot `openai`,
  endpoint `api.openai.com/v1/chat/completions`.
- **DeepSeek Flash** (`deepseek-flash`, served by DeepSeek-V4.1-Flash-1214) and
  **DeepSeek V4 Pro** (`deepseek-v4-pro`, DeepSeek-V4-Pro-0813) —
  OpenAI-compatible, key slot `deepseek`, endpoint
  `api.deepseek.com/chat/completions`.

Removed: `gemini-2.5-flash` (deprecated, auto-routed to `gemini-3.5-flash-lite`),
`gemini-3-flash-preview` (legacy preview) and `mistral-medium-2505` (Mistral
left the built-in list; the `MistralApiStrategy` and its tool set stay for
custom `api_format: "mistral"` models). The OpenRouter `aiExtraModels` example
and Ollama discovery are unchanged. Icons reuse the already bundled
`google-gemini-symbolic`, `openai-symbolic` and `deepseek-symbolic`. The
default model becomes `gemini-helium` in `ShellSettings.aiModel` and the
`Ai.currentModelId` fallback.

- **Checks/docs:** `verify-shell.sh` adds 10 D-217 checks (four models present,
  Gemini/OpenAI/DeepSeek endpoints, `openai`/`deepseek` key slots, old models
  absent, default model), `shell-checks.sh` describes the new models, D-215
  amended, comparison AI chat row updated.
- **Validation on the Dell Latitude 5300 (2026-12-31):** `qml-lint.sh` 5/5
  (0 errors in 156 files), `verify-shell.sh` 546/0 (includes the 10 new D-217
  checks); reports committed in `docs/reports/2026-12-31-qml-lint.txt` and
  `docs/reports/2026-12-31-verify-shell.txt`. Live chat replies were not
  exercised (no OpenAI/DeepSeek/Gemini API key entered for the new models).

## Temperature omitted for built-in reasoning models (D-218, Phase 11)

User asked whether temperature is needed for the added online models. The
provider docs (2026-12-31) confirm not: DeepSeek thinking mode ignores
`temperature`, OpenAI GPT-6.2 Sol is a reasoning model whose sampling fields
must be omitted, and Gemini Helium is steered by `thinking_level`.

- **Code:** `AiModel.supports_temperature` (default `true`) is set `false` on
  the four built-in models; `OpenAiApiStrategy`, `GeminiApiStrategy` (no
  `generationConfig`) and `MistralApiStrategy` add `temperature` only when the
  flag is not `false`, so the provider default applies. Custom `aiExtraModels`,
  Mistral-format custom models and local Ollama models keep our temperature.
- **UI:** `Ai.currentModelSupportsTemperature` makes the status pill show
  `auto` (tooltip: provider default) and `/temp` print "provider default" for
  the built-in models; the stored value still applies when switching to a
  model that uses it.
- **Checks/docs:** 7 D-218 checks in `verify-shell.sh`, `shell-checks.sh` text,
  D-218 in the register and the comparison AI chat row.
- **Validation on the Dell Latitude 5300 (2026-12-31):** `qml-lint.sh` 5/5,
  `verify-shell.sh` 0 failures (reports committed in `docs/reports/`); the
  shell restarted cleanly.

## Control Center Edit icon and quick-toggle edit mode (D-222, Phase 11)

Ported dots-hyprland's Control Center "Edit quick toggles" button and the
Android quick-panel edit mode.

- **Edit button:** `ControlCenter.qml` system button row gains an `edit`
  `CircleButton` (first in the row, Android style only, `toggled: root.editMode`,
  tooltip "Edit quick toggles" plus the dots `\nLMB to enable/disable\nRMB to
  toggle size\nScroll to swap position` hint while active). `CircleButton` gained
  an optional `tooltipText` and `hovered` exposing `StyledToolTip`.
- **Edit interactions (`QuickToggle.qml`):** `editMode`, `buttonIndex`,
  `toggleType` and signals `editToggleEnabled`/`editToggleSize`/
  `editMovePosition`; a blocking `MouseArea` on top of the normal action areas
  implements the dots `AndroidQuickToggleButton` semantics — LMB toggles whether
  the type is in the configured list, RMB or press-and-hold alternates its size
  between 1× and 2×, the wheel swaps its position with the neighbour (down =
  right, up = left). Normal body/alt-action clicks are disabled while editing.
- **Unused toggles:** `ControlCenter.qml` computes `availableToggleTypes` from
  the `ShellSettings.normalizeQuickToggles` allowlist and `unusedToggleRows` via
  `computeAndroidRows`; while `editMode` is on, the Android grid shows a
  `colOutlineVariant` divider (inset `controlToggleHeight / 2` each side, like
  dots' `baseCellHeight / 2`) followed by the unused types as 1× cells so LMB
  adds them. Height follows the added rows automatically (Column layout).
- **Persistence:** all edits go through `ShellSettings.setSidebarQuickToggles`
  (`normalizeQuickToggles` + `save(false)`); `normalizeQuickToggles` now treats
  an empty array as valid so disabling every toggle persists (the Android panel
  then lists all types as unused), keeping the default fallback only for
  non-empty input that fails the allowlist.
- **Checks:** `verify-control-center.sh` adds D-222 checks (Edit button, Android-
  only visibility, editMode state, QuickToggle edit signals/MouseArea, unused
  toggles, divider, empty-list normalization); feature-comparison rows updated.
- **Tooltips (D-223):** the option tooltips port dots' `QuickToggleModel`
  `tooltipText` strings (`"<network> | Right-click to configure"`,
  `"Audio output | Right-click for volume mixer & device selector"`, `"Dark
  Mode"`, `"Click to cycle through power profiles"`, …) in
  `ControlCenter.qml` `toggleData` and render them from `QuickToggle.qml` via a
  `StyledToolTip` gated on `extraVisibleCondition: root.editMode && !root.expanded`
  (edit mode only, unexpanded icon-only toggles only — expanded 2× cells
  already show name + status). The Edit
  button tooltip is likewise empty outside edit mode (full LMB/RMB/scroll hints
  while editing) and the classic quick-toggle hover tooltip was removed, so
  normal use shows no hover tooltips in the Control Center at all.
- **Validation on the Dell Latitude 5300 (2026-12-31):** `qml-lint.sh` clean
  (0 errors in 267 files) and `verify-control-center.sh` run after the change
  (see the committed report); the live edit-mode interaction in the running
  shell is a guided check (`shell-checks.sh interface`).

## Control center elements parity with dots-hyprland (D-227, Phase 11)

User request: the control center should carry the same elements dots-hyprland
has; our extra toggles stay. Scope confirmed: everything except music
recognition (D-212). Decision text: [D-227](../what/decisions.md).

### Files added (stow package `quickshell`, except the shaders)

| File | Role |
| --- | --- |
| `shell/SidebarBottomGroup.qml` | Dots `BottomWidgetGroup`: collapsed date • task-count row + expand; expanded 360 px card with a `NavigationRailTabArray` (Calendar / To Do / Timer) and collapse button; tab/collapsed state in `~/.config/quickshell-state/sidebar.json` (`ShellState.sidebarBottomTab`/`sidebarBottomCollapsed`) |
| `shell/TodoWidget.qml`, `shell/TodoTaskList.qml`, `shell/Todo.qml` | Dots `TodoWidget`/`TaskList`: Unfinished/Done `SecondaryTabBar` + `SwipeView`, task rows with check/remove_done + delete, empty placeholder, + FAB, add dialog (N opens, Enter adds, Esc closes). State `todo.json` |
| `shell/TimerWidget.qml`, `shell/TimerService.qml` | Dots `PomodoroWidget`/`Stopwatch` + `TimerService`: Pomodoro 1500/300/900 s × 4 cycles with circular progress, cycle badge, Start/Pause/Resume/Reset and notify-send on phase change; Stopwatch with laps and Start/Lap/Reset; Space/S pause, R reset, L lap; state `timer.json` (stopwatch resets on shell start like dots) |
| `shell/NightLightDialog.qml` | Dots `NightLightDialog`: Eye protection — Enable now / Automatic / Intensity (6500→1200 K, 5000 K stop dot), Anti-flashbang content-adjustment switch + brightness-adjustment switch, Brightness and Gamma sliders, Done. Instantiated in `ControlCenter.qml`; opened by the Night Light and Anti-flashbang toggle extra action |
| `shell/NightLight.qml` | Dots `Hyprsunset`: hyprsunset temperature toggle (identity 6000 K), automatic schedule from `nightLightFrom`/`nightLightTo` (minute tick), manual override released when the schedule flips, daemon started on demand with IPC retry |
| `shell/GameMode.qml` | Dots `GameModeToggle`: `hyprctl eval 'hl.config({...})'` disables animations/shadow/blur/gaps/rounding and allows tearing; turning off restores modules 4/5/18/1, shadow/blur/animations on and tearing off |
| `shell/AntiFlashbang.qml` + `config/hypr/.config/hypr/shaders/anti-flashbang{,-weak}.glsl` | Dots `HyprlandAntiFlashbangShader` + the brightness-adjustment half of dots `Brightness`: `decoration:screen_shader` + `debug:damage_tracking`, weak/strong cycle, and brightness dimming from a grim+magick mean-lightness sample with the dots exponential curve |
| `shell/IdleInhibit.qml` | Dots `Idle`: Quickshell `IdleInhibitor` on a masked zero-size `PanelWindow`, driven by `ShellState.idleInhibited` (`idle.json`) |
| `shell/OnScreenKeyboard.qml`, `shell/OskContent.qml`, `shell/OskKey.qml`, `shell/shared/OskLayouts.js`, `shell/Ydotool.qml` | Dots on-screen keyboard: bottom `quickshell:osk` overlay with pin/hide buttons, key rows from the bundled layouts (English US, German, Russian), ydotool key events with latched Shift/Ctrl/Alt and caps lock, `osk` IPC + oskToggle/Open/Close shortcuts |

### Wiring

- `ControlCenter.qml`: `availableToggleTypes` and the `ShellSettings`
  normalize allowlist gain `idleInhibitor`, `nightLight`, `gameMode`,
  `onScreenKeyboard`, `antiFlashbang`; `toggleData`,
  `activateToggle` and `altActivateToggle` cover them; state probes run in
  `Component.onCompleted`; the calendar card is replaced by
  `SidebarBottomGroup`; the eye protection dialog overlays the sidebar and
  closes when the sidebar closes; brightness changes feed
  `AntiFlashbang.setBaseBrightness`.
- `ShellSettings.qml`: `nightLightAutomatic` (true), `nightLightFrom` (19:00),
  `nightLightTo` (06:30), `nightLightColorTemperature` (5000),
  `antiFlashbangBrightness` (false), `oskLayout` ("English (US)"),
  `oskPinnedOnStartup` (false) with load/payload/setters.
- `ShellState.qml`: `oskOpen`, `idleInhibited`, `sidebarBottomTab`,
  `sidebarBottomCollapsed` plus `idle.json` / `sidebar.json` files.
- `shell.qml`: `IdleInhibit {}` and `OnScreenKeyboard {}`.
- `control-center.txt`: `ydotool`; `control-center.sh` enables the
  `ydotool.service` user unit.
- `verify-control-center.sh`: package/tool/ydotool checks, new stow links,
  and D-227 QML checks; `control-center-checks.sh` cc guidance extended.

### Defaults and behaviour notes

- Night light defaults follow dots: automatic on 19:00–06:30 at 5000 K, so a
  shell started in that window enables hyprsunset temperature 5000 K; turn
  Automatic off (or toggle Enable now) in the eye protection dialog to stop it.
- Game mode restores the repo's `modules/decoration.lua`/`animations.lua`
  values (gaps 4/5, border 1, rounding 18, shadow/blur/animations on).
- Anti-flashbang brightness adjustment tracks the brightness chosen in the
  control center / display menu as its base; hyprland's own brightness keys
  bypass that base until the shell sets it again.
- The new quick toggles are available in edit mode's unused-toggles grid (the
  persisted toggle list is unchanged).
- The control center still uses anchored panel menus for Wi-Fi / Bluetooth /
  audio instead of dots' in-sidebar dialogs (kept as our existing behaviour).

### Validation

- Static: `bash -n control-center.sh control-center-checks.sh
  verify-control-center.sh`, `qml-lint.sh --require-qt` (0 errors, 284 files),
  `verify-control-center.sh` static checks pass.
- Live on the Dell Latitude 5300 (2026-12-31): shell reload clean, control
  center renders the bottom widget group (Calendar / To Do / Timer rail) and
  the eye protection dialog; `hyprctl eval hl.config` verified for the game
  mode and screen-shader paths (both restored afterwards).
- Pending: `ydotool` install needs the sudo password — run
  `bash common/scripts/control-center.sh` (the verify script's package/tool/
  ydotool checks fail until then).

## On-screen keyboard did not type — ydotool missing (D-228, Phase 11)

User report after D-227: the on-screen keyboard opened but typing in VS Code
did nothing. Diagnosis on the Dell Latitude 5300: `command -v ydotool` failed
and `systemctl --user status ydotool.service` had no such unit — the D-227
`ydotool` package had not been installed yet because `control-center.sh`
needs the sudo password, and the
`ydotool key …` calls from `Ydotool.qml` failed silently through
`Quickshell.execDetached`.

Changes:
- `Ydotool.qml`: `available`/`checked`/`warned` state, `refresh()` probe
  (`command -v ydotool`), `warnUnavailable()` one-shot `notify-send` naming the
  fix, and key functions become no-ops while unavailable.
- `OnScreenKeyboard.qml`: calls `Ydotool.refresh()` whenever the OSK opens so
  fixing the daemon does not require a shell restart.
- `modules/env.lua`: `YDOTOOL_SOCKET=/tmp/.ydotool_socket` (dots env parity).
- `control-center.sh`: symlinks the system ydotool unit into the user unit
  directory when only the system unit exists (dots setup), enables/starts the
  user service, and prints a clear message when ydotool is missing.
- `verify-control-center.sh`: D-228 checks for the env, probe, notification,
  re-probe and installer behaviour.

Action still required on the machine: run `bash common/scripts/control-center.sh`
to install `ydotool` and enable `ydotool.service`; the OSK works after that (the shell no longer fails
silently, it notifies when ydotool is unavailable).

## ydotoold start-limit-hit: uinput permissions and socket path (D-229, Phase 11)

Follow-up to D-228. `systemctl --user status ydotool.service` showed
`Active: failed (Result: start-limit-hit)`; `journalctl --user -u
ydotool.service` gave `ydotoold: failed to open uinput device: Permission
denied`.

Diagnosis on the Dell Latitude 5300:
- `/dev/uinput` was `root:root 0600`; `/usr/lib/udev/rules.d/80-uinput.rules`
  (`KERNEL=="uinput", GROUP="input", MODE="0660"`) was installed after the
  boot-time device creation, so the node was never re-processed.
- The `input` group exists (gid 992) but the user was not a member.
- `ydotoold` ignores `YDOTOOL_SOCKET` (it only looks at `XDG_RUNTIME_DIR`) —
  the D-228 pin `/tmp/.ydotool_socket` in `modules/env.lua` therefore made the
  client and daemon disagree; removed.
- The restart loop left the unit in `start-limit-hit`; `reset-failed` is needed
  before re-enabling.

Changes:
- `modules/env.lua`: `YDOTOOL_SOCKET` pin removed (both sides default to
  `$XDG_RUNTIME_DIR/.ydotool_socket`).
- `control-center.sh`: adds the user to `input` when missing (re-login note),
  reloads udev rules + `udevadm trigger --sysname-match=uinput`, falls back to
  `chgrp input`/`chmod 0660` on the existing node, `reset-failed` before
  `enable --now`, prints the `/dev/uinput` ownership.
- `verify-control-center.sh`: input-group membership, `/dev/uinput` as
  `input:660` or writable, no `YDOTOOL_SOCKET` pin, and the installer steps.

Action on the machine: run `bash common/scripts/control-center.sh`, then log
out and back in (group membership reaches the session on login — like dots).
After that `systemctl --user status ydotool.service` is active and the
on-screen keyboard sends keys.

## ydotoold start-limit-hit after re-login: stale systemd --user groups (D-230, Phase 11)

After D-229 the user was in the `input` group and `/dev/uinput` was
`root:input 660`, but `ydotool.service` was still `start-limit-hit` with
`failed to open uinput device: Permission denied`. The greeting/login shell
had `Groups: 992 998 1000`, while the systemd **user manager** (PID 701,
started 19:20 before the group change and still alive across the re-login)
had `Groups: 998 1000` in `/proc/701/status`. A user manager's supplementary
groups are fixed when it starts, and every service it spawns inherits them.

- Manual check: `ydotoold` from a shell that has the `input` group creates
  `/run/user/1000/.ydotool_socket` and opens `/dev/uinput` fine — the only
  problem is the stale manager.
- Fix on the host: restart the user manager — `systemctl --user exit` and
  log in again, `loginctl terminate-user david`, or reboot.
- Repo: `control-center.sh` detects the mismatch (compares the
  `systemctl --user show --property=MainPID` manager's `/proc/PID/status`
  Groups with the `input` gid) and prints the restart command;
  `verify-control-center.sh` has a D-230 check for the same condition.
- systemd 263 follow-up (2027-01-01): `systemctl --user show --property=MainPID
  --value` returns empty for the user manager, so the check could never see the
  PID and always failed. Both scripts now fall back to the `manager` logind
  session's leader PID (`loginctl list-sessions`) and then
  `pgrep -u "$USER" -x systemd`; `verify-control-center.sh` 674/0 on the Dell
  (`docs/reports/2027-01-01-verify-control-center.txt`).

## Fresh install: input group from Phase 1 (D-231, Phase 11)

Audit of the fresh-install path for the on-screen keyboard after the D-229/D-230
debugging:

- `base.sh` archinstall creds now list `"groups": ["input"]` (alongside
  `sudo: True` → wheel), so the user is created in the `input` group and the
  first login's systemd user manager has uinput access from the start.
- `verify-base.sh` checks the `input` group next to `wheel`.
- Phase 7 `control-center.sh` still installs `ydotool`, applies the
  `80-uinput.rules` udev rule to `/dev/uinput` (trigger/reload + `chgrp`/`chmod`
  fallback), enables `ydotool.service`, and keeps the `usermod -aG input`
  fallback for existing installs (with the re-login note).
- On a fresh install the user manager already carries `input` when Phase 7
  enables the unit, so `systemctl --user status ydotool.service` should be
  active on the next login/reboot without any manual step; `install.md` notes
  the reboot.

## Control center media card visible only while playing (D-232, Phase 11)

User request: the "No media playing" section should not show in the Control
Center; the media section should be visible only when media is playing.

- `ControlCenter.qml` imports `Quickshell.Services.Mpris` and exposes
  `readonly property bool mediaPlaying`, true when any player in
  `Mpris.players.values` has `playbackState === MprisPlaybackState.Playing`.
- The `MediaControls` card is `visible: root.mediaPlaying`; in the
  `ColumnLayout` an invisible item is excluded from layout, so the card and
  its 160 px height disappear entirely when nothing is playing.
- `MediaControls.qml` is unchanged — the MEDIA-3 empty state still exists in
  the component (bar/standalone use stays as designed).
- `verify-control-center.sh` adds the D-232 checks; comparison row updated.

## Removed quick toggles (D-234, Phase 11)

User request: remove the audio-effects and VPN quick toggles from the repo
completely. Changes:
- Deleted their QML service files and all `ControlCenter.qml` toggle cases,
  alt actions, startup probes and panel-open refreshes.
- Removed both entries from the `ShellSettings.qml` allowlist and
  `ControlCenter.availableToggleTypes`.
- Removed the audio-effects package from `control-center.txt`, deleted the
  now-empty the AUR dependency list and the AUR install block in
  `control-center.sh`, and removed the VPN daemon enable step.
- Removed the corresponding `verify-control-center.sh` tool, service and
  static checks (and the removed toggles from the toggle lists); updated
  `control-center-checks.sh`, `docs/install.md` and the comparison row.

## D-237 — Qt theming baseline: KDE platform theme with qt6ct fallback (2027-01-01)

**Superseded by D-244.**

- Qt/KDE apps are themed through the KDE platform theme: `plasma-integration`
  in `common/dependencies/hyprland.txt`, `QT_QPA_PLATFORMTHEME=kde` and
  `XDG_MENU_PREFIX=plasma-` in `env.lua`, reading the generated `kdeglobals`
  (D-187).
- `qt6ct`/`qt5ct` stay installed and `theme-apply.sh` writes their configs as a
  fallback (colour scheme follows the dark/light state, dots fonts, `breeze-dark`
  icons).
- `konsole` and the `theme` stow package's `konsolerc` + `Profile 1.profile`
  are installed; `palette-tool.py apps` writes
  `~/.local/share/konsole/MaterialYou.colorscheme`.
- The greeter keeps the D-235 KDE/Plasma session filter so `plasma.desktop`
  (from `plasma-workspace`, pulled in via `xdg-desktop-portal-kde`) is never
  offered at login.

## D-238 — Fallback Qt config styling aligned with dots-hyprland (2027-01-01)

User request: align the generated Qt styling with dots-hyprland.

- `theme-apply.sh` writes `qt6ct.conf`/`qt5ct.conf` with the dots typography:
  `[Fonts]` `general="Google Sans Flex,11,-1,5,500,0,0,0,0,0,0,0,0,0,0,1,Medium"`
  and `fixed="JetBrainsMono Nerd Font,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,Regular"`
  (fontScale keeps scaling, base 11), `[Appearance]` `color_scheme=<dark|light>`,
  `icon_theme=breeze-dark`, `standard_dialogs=default`, `style=Fusion`, and
  `[Interface]` the dots values (`activate_item_on_single_click=1`,
  `buttonbox_layout=0`, `cursor_flash_time=1000`, `dialog_buttons_have_icons=1`,
  `double_click_interval=400`, `keyboard_scheme=2`, `menus_have_icons=true`,
  `show_shortcuts_in_context_menus=true`, `toolbutton_style=4`,
  `underline_shortcut=1`, `wheel_scroll_lines=3`).
- The generated `kdeglobals` template uses the same dots typography:
  Google Sans Flex Medium 500 for font/menu/toolbar/smallest and
  JetBrainsMono Nerd Font Regular 400 for fixed, `[KDE] widgetStyle=kvantum`
  (bundled MaterialAdw theme) and `[Icons] Theme=breeze-dark` (dots' Breeze
  icon theme; the AUR `darkly-bin`/`breeze-plus` packages are not installed).
- `gsettings font-name` and the `hyprland.sh` default become
  `Google Sans Flex Medium 11 @opsz=11,wght=500` (dots `2.setups.sh`).
- Checks updated: `verify-control-center.sh`, `control-center-checks.sh`,
  `verify-hyprland.sh` verify the colour scheme, breeze-dark icons, the
  MaterialYou scheme files and the Google Sans Flex 500 font line.

## D-239 — Fix invisible foot cursor (2027-01-01)

User report: foot shows no cursor at all (the beam is configured with
`blink=no` and `beam-thickness=1.5` in `foot.ini`, which was not the problem).

- Cause: `palette-tool.py` `write_foot_colors` wrote
  `cursor=<term7> <term0>` (foreground, background). foot.ini(5) defines
  `cursor=<text colour> <cursor colour>`, so the cursor itself was painted in
  the background colour (`cursor=F6D6F3 1E1B1B` on the dark theme).
- Fix: write the inverted pair `cursor=<term0> <term7>` — background-coloured
  text under the cursor, foreground-coloured cursor (foot's default behaviour).
- `verify-control-center.sh` checks both the `palette-tool.py` line and the
  live generated `foot-colors.ini` (`cursor=` = `<background> <foreground>`);
  `control-center-checks.sh` runs the live check too.
- Deploy on the Dell: `bash ~/.config/hypr/scripts/theme-apply.sh --palette`
  regenerates `~/.config/quickshell-state/foot-colors.ini`; foot picks up the
  colours live via SIGUSR1 (or reopen foot).

## D-242 — Starship prompt colours follow the wallpaper palette (2027-01-01)

User question: “is it possible to make the prompt color match the color
palette of the system?”

- Cause: the dots-hyprland `starship.toml` styles the prompt with 256-colour
  indices 235/240/243/244/245/252/255. The generated kitty theme already
  overrode 232…255 with Material roles (`primary`, `secondary_container`,
  `error`, `outline_variant`, …), but foot's generated colours only set
  0…15, so foot fell back to the fixed xterm grey ramp and the prompt stayed
  grey there.
- Fix: `palette-tool.py` adds `prompt_palette_overrides(terms, roles)` (the
  same dots kitty mapping) and uses it in `write_kitty_theme`,
  `write_foot_colors` (`232…255=<hex>` keys in `[colors-dark]` and
  `[colors-light]`) and `write_sequences` (OSC 4 for the same indices, so
  open terminals update live). `starship.toml` itself is unchanged.
- Checks: `verify-hyprland.sh` checks the prompt styles use the mapped
  indices; `verify-control-center.sh` checks the static helper and that
  foot's 235/240/243/244/245/252/255 equal kitty's colours, plus the OSC
  sequences; `control-center-checks.sh` checks the foot keys and sequences.
- Deploy: `bash ~/.config/hypr/scripts/theme-apply.sh --palette` regenerates
  `foot-colors.ini`, `kitty-theme.conf` and `sequences.txt`; foot reloads its
  include on SIGUSR1 (or open a new foot). Verified in a sandbox that
  `foot --check-config` accepts the generated colours and the OSC sequences
  include all prompt indices. On the Dell Latitude 5300 (2027-01-01):
  `theme-apply.sh --palette` regenerated the outputs,
  `verify-control-center.sh` 680 PASS / 0 FAIL, `verify-hyprland.sh`
  114 PASS / 0 FAIL (reports in `docs/reports/`).

## D-243 — Top-bar typography and metric parity with dots-hyprland (2027-01-01)

User request: "In our top bar, please check against dots-hyprland and ensure the
fonts, font weights, icons, sizes, paddings, text alignments, text vertical
alignments, dimensions are identical?"

Compared the bar modules file by file with dots `modules/ii/bar/*` and
`modules/common/widgets/{StyledText,MaterialSymbol,ClippedProgressBar}.qml`:

- **Shared text:** `shared/StyledText.qml` now matches dots `StyledText`
  exactly — NativeRendering, vertical AlignVCenter, main text variable axes
  `wght 450 / wdth 100`, and numeric-only strings using the numbers family with
  empty variable axes (so explicit `font.weight` works, e.g. battery
  Medium/DemiBold). Bar labels switched from raw `Text` to `StyledText` in
  `ActiveWindow`, `Clock`, `MediaBar`, `IndicatorsButton`, `Tray`,
  `XkbIndicator`, `WorkspaceStrip`, `ResourceEntry` and `BatteryProfile`.
- **Active window:** column spacing is dots `-4` px via new
  `Tokens.barActiveWindowGap` (was -5).
- **Resources:** percentage column fixed to the width of `100` with
  `TextMetrics`, ring animation disabled and `accountForLightBleeding` follows
  the warning state (as dots `Resource.qml`); media ring animation disabled.
- **Battery:** `BatteryProfile.qml` now uses the shared dots `ClippedProgressBar`
  (`30×18` pill, 13 px Medium/DemiBold cut-out mask, bolt margins -2).
- **Util buttons / tray / workspaces / XKB:** util buttons use the dots small
  radius 12 (`CircleUtilButton` default); tray overflow arrow rotates like dots
  (`180` open, `-90` vertical, `+180` bottom via `invertSide`); workspace numbers
  use the dots shrink formula through `StyledText`; XKB layout text uses
  `StyledText.animateChange`.
- **Scroll hint:** flush at the bar edges (the extra 5 px edge margin was
  removed).
- **Checks / validation:** `verify-shell.sh` adds 14 D-243 checks. On the Dell
  Latitude 5300 (2027-01-01): `qml-lint.sh --require-qt` 5/5 (0 errors, 282
  files), `verify-shell.sh` **628 PASS / 0 FAIL**, live shell reloaded
  `Configuration Loaded` with no new QML errors. Reports:
  `docs/reports/2027-01-01-{qml-lint,verify-shell}.txt`.

## D-244 — Restore the KDE platform theme and Konsole for Dolphin parity (2027-01-01)

User report: Dolphin looked unlike dots-hyprland. Causes found on the Dell:
Dolphin is a KDE Frameworks app, but `QT_QPA_PLATFORMTHEME=qt6ct` gave it no
KDE platform theme (two disagreeing palettes: white Info-panel comment field,
invisible breadcrumb), `[Icons] Theme=Adwaita` gave GNOME icons and missing
KDE icon names, and the Dolphin terminal dock reported `konsolepart` missing.

- `common/dependencies/hyprland.txt`: add `plasma-integration`, `konsole` and
  `breeze-icons` back.
- `env.lua`: `QT_QPA_PLATFORMTHEME=kde`, `XDG_MENU_PREFIX=plasma-`.
- `kdeglobals` template: `[Icons] Theme=breeze-dark`, `[KDE]
  widgetStyle=kvantum` (MaterialAdw) kept.
- `theme` stow package: restore `konsolerc` and
  `.local/share/konsole/Profile 1.profile`; `palette-tool.py apps` writes the
  Konsole `MaterialYou.colorscheme` again and `theme-apply.sh` installs it.
- `theme-apply.sh`: qt6ct/qt5ct configs stay as generated fallback with the
  dots fonts (D-238), `breeze-dark` icons and the dark/light colour scheme.
- Greeter (D-235): the KDE/Plasma session filter stays, so the Plasma session
  shipped by `plasma-workspace` never appears at login even with the stack
  installed.
- Checks updated: `verify-hyprland.sh`, `verify-control-center.sh`,
  `control-center-checks.sh`, `hyprland-checks.sh`, `control-center.sh` and
  `hyprland.sh`; docs: `docs/what/{decisions,apps,design-system}.md`,
  `docs/install.md` and the comparison rows.
- Validation on the Dell Latitude 5300 (2027-01-01): `bash common/scripts/
  hyprland.sh` installed `plasma-integration` 6.8.4-1, `konsole` 26.12.0-1 and
  `breeze-icons` 6.33.0-1 and stowed `konsolerc` + `Profile 1.profile`;
  `theme-apply.sh --appearance` regenerated `kdeglobals` (breeze-dark),
  `qt5ct.conf`/`qt6ct.conf` fallback and `MaterialYou.colorscheme`;
  `verify-hyprland.sh` 115/0 and `verify-control-center.sh` 683/0. A Dolphin
  screenshot launched with `QT_QPA_PLATFORMTHEME=kde XDG_MENU_PREFIX=plasma-`
  shows the dark Comment field, readable breadcrumb and a working Konsole
  terminal panel. `env.lua` changes only reach new processes after Hyprland
  restarts (relogin).

## D-245 — 100 % dots-hyprland Qt/KDE parity: Darkly style and breeze-plus icons (2027-01-01)

User request: make the Qt/KDE appearance (Dolphin) 100 % like dots-hyprland.
Dots uses the `Darkly` widget style (AUR `darkly-bin`, darklyrc
`[Style] WidgetDrawShadow=false`) and the `breeze-plus` icon theme (AUR
`breeze-plus`: `breeze-plus-dark` in dark mode, `breeze-plus` in light mode).

- `common/dependencies/hyprland-aur.txt`: `darkly-bin`, `breeze-plus`;
  `hyprland.sh` installs these with `yay -S --needed` (D-177) and
  `verify-hyprland.sh` checks them with `pacman -T`.
- `common/dependencies/hyprland.txt`: adds extra `breeze` (breeze-plus base);
  keeps `breeze-icons`/`kvantum`/`kvantum-qt5` as fallbacks.
- `kdeglobals` template: `[KDE] widgetStyle=Darkly`, `[Icons]
  Theme=breeze-plus-dark`, plus the dots keys (`XftSubPixel=none`,
  `[KFileDialog Settings]`, `[Sounds] Theme=freedesktop`, `[WM] activeFont`,
  JetBrainsMono fixed font without the `Regular` suffix).
- `theme-apply.sh`: `sync_kde_icon_theme` swaps `[Icons] Theme` to
  `breeze-plus` in light mode; the qt6ct/qt5ct fallback uses
  `icon_theme=breeze-plus-dark`/`breeze-plus` and `style=Darkly`.
- Checks updated in `verify-hyprland.sh`, `verify-control-center.sh`,
  `control-center-checks.sh` and `hyprland-checks.sh`; docs and comparison
  rows updated (Application appearance 100 %, Qt/KDE theming 100 %).
- Deployment: `bash common/scripts/hyprland.sh` (installs the AUR packages
  through yay) then `bash ~/.config/hypr/scripts/theme-apply.sh --appearance`.
  The running session must be restarted (relogin) for the `env.lua`
  platform theme to reach newly started apps.
- Validation on the Dell Latitude 5300 (2027-01-01): `hyprland.sh` installed
  `darkly-bin 0.6.4-1`, `breeze-plus 6.28.0-1` and `breeze 6.8.4-1`;
  post-relogin `quickshell` has `QT_QPA_PLATFORMTHEME=kde` /
  `XDG_MENU_PREFIX=plasma-`; `verify-hyprland.sh` **119/0**,
  `verify-control-center.sh` **684/0**; Dolphin matches dots-hyprland
  (Darkly widgets, breeze-plus-dark icons, tinted folders, places sidebar).

## D-246 — Clean Dolphin first-run layout (2027-01-01)

User report: Dolphin still looked wrong. Cause: the stowed `dolphinrc` carried
`[General] Version=202` (copied from dots-hyprland), and Dolphin's
`setupDockWidgets()` only hides the Folders, Information and Terminal panels
when `GeneralSettings::version() < 200`. With no saved window state the app
opened all four docks: the Folders tree stacked above Places, a bare
Information panel on the right and a tiny terminal panel at the bottom — the
"backend developer UI" look.

- `common/config/theme/.config/dolphinrc`: drop `[General] Version=202` so the
  first launch is treated as fresh and keeps only the Places sidebar; Dolphin
  then writes `Version=202`/`ViewPropsTimestamp` back into the stowed file on
  close (local diff only) and saves the clean dock layout in
  `~/.local/state/dolphinstaterc`.
- `verify-hyprland.sh` / `verify-control-center.sh`: check the clean layout
  (no `Version=2xx` before the state file exists, or the state file is
  present); HOW 07 and `apps.md` note the behaviour.
- Validation on the Dell Latitude 5300 (2027-01-01): removed
  `~/.local/state/dolphinstaterc` and launched Dolphin — Places sidebar only
  (Home/Trash/Pictures/Videos, Remote, Recent, Devices), breadcrumb, view and
  status bar, matching dots-hyprland; layout restored on relaunch.

## Remaining follow-ups (later phases)

- Phase 9 (IDLE-3/IDLE-4): add `hyprlock`; the control center **Lock** action and Super+L then show the lock screen.
- Phase 11 (D-14, DESIGN-17): greeter and hyprlock palette/accessibility follow the same tokens — not changed in Phase 7, so DESIGN-17 "everywhere" for those two surfaces is verified there.
- Quickshell package lag: built against Qt 6.12.0 while the system has 6.12.1 (tracked since D-124); the Arch quickshell 0.3.2-1 also ships an empty `quickshell-hyprland.qmltypes` (D-144) — re-check the qmllint warnings and consider `--strict` when a rebuilt package lands.
- If a Qt app still needs a restart after the live dark/light toggle (D-131), record it; THEME-3 passed.

## D-305 — Window decorations match dots-hyprland (2027-01-01)

- Cause of the earlier mismatch: D-36 was compared with the fixed teal border in
  dots `general.lua`, but dots loads the palette-based `colors.lua` after it.
- Cause of the wrong live colour: the palette was applied only with
  `hyprctl eval`, which a config reload discards. `modules/colors.lua` now loads
  the generated file; the pinned-border rule is named so that re-applying it
  replaces the rule.
- Checks: `verify-hyprland.sh` checks the rules and that the live border colours
  equal the generated ones; `verify-control-center.sh` checks the template.
- On the Dell Latitude 5300: `theme-apply.sh --appearance`, `hyprctl reload` and
  `session-apply.sh` run; colours survived the reload, and tiled, floating and
  pinned windows reported the expected properties through `hyprctl getprop`.

## D-306 — Saved settings survive Hyprland config reloads (2027-01-01)

| Saved in `~/.config/quickshell-state/` | Generated for Hyprland | Loaded by |
| --- | --- | --- |
| `settings.json` (input, animations, blur, cursor size) | `hyprland-settings.lua` (`session-apply.sh`) | `modules/state.lua` |
| `monitors.json` | `hyprland-monitors.lua` (`display-apply.sh`, accepted rules only) | `modules/state.lua` |
| palette | `hyprland-colors.lua` (`theme-apply.sh`) | `modules/colors.lua` (D-305) |

- The generated files hold only validated numbers and booleans, or monitor rules
  that Hyprland accepted.
- The old in-place write of `settings.json` assumed FileView watchers lose a
  replaced file. A two-process Quickshell test showed they follow both atomic
  `setText` and `mv`.

## D-307 — Settings management (2027-01-01)

Design and file list: [settings.md](../what/settings.md).

- `DeviceState.start()` runs from `shell.qml`. Before, `NightLight` was created
  only with the control center, which is not kept loaded by default, so the
  automatic schedule did not start until the control center was opened.
- `device.json` stores the Hyprland instance that last applied it: a new
  instance re-applies the values, a shell restart does not.
- BlueZ powers adapters on at boot, so a saved "off" is applied once the adapter
  is powered, for up to 15 s after the shell starts.
- Tested on the Dell in throwaway homes with fake `hyprctl`/`hyprsunset`: new
  session, same session, damaged `settings.json`, first run and active schedule.
  Restoring Bluetooth "off" was tested against the real adapter. A real reboot
  is not tested yet.

## D-308 — Control center in Material 3 Expressive (2027-01-01)

- `shared/MorphButton.qml` is the base of every button in the panel: separate
  left and right corner radii, a pressed radius and a state layer. Sizes and
  radii are `control*` tokens in `Tokens.js`.
- Buttons and rows use the opaque `colLayerNBase` colours. The plain
  `colLayerN` tokens are thin overlays for the layer directly below; on layer 0
  or on the media card they were almost invisible.
- `colOnLayer1Muted` is new, for days outside the month: 6.9:1 in dark and
  5.0:1 in light with the current palette. The outline colour used before was
  below 2:1.
- The joined notification rows are opt-in (`connected` on
  `NotificationListView`), so popups and the history panel are unchanged.
- The calendar now always starts weeks on Monday. It used the system locale
  under a fixed Monday-first weekday row, which put 1 January 2027 under
  Saturday instead of Friday.
- `MediaSession.qml` stores the dismissal in `$XDG_RUNTIME_DIR`.
  `PersistentProperties` was tried first, but the reload button does a hard
  reload, which discards it and brought the card back.
- A stop shorter than 1 s does not count as a new start, because some players
  stop briefly between tracks.
- Tested on the Dell Latitude 5300 with a fake MPRIS player: pause, dismiss while
  playing and while paused, reload while dismissed, play again, a second player
  starting; also edit mode, collapse, all three tabs, dark and light mode. Cover
  art and a real player were not tested.

## D-311 — Calendar, To Do, Timer and notifications leave the control center (2027-01-01)

They are now in the panel of the bar clock, see
[06-shell-core.md](06-shell-core.md#date-and-time-panel-d-311).

The control center window is as tall as its content (`SidebarRight.qml`), capped
at the screen height without the bar. It sits at the top right, or bottom right
with a bottom bar. The eye protection dialog is taller than the content, so the
window grows to fit it while it is open.

## D-316 — Settings window in Material 3 Expressive, with search (2027-01-01)

- `settings.qml` holds the window, navigation, search field and page contents.
  A `SettingsPage` contains `SettingsGroup`s of `Settings*Row` items
  (switch, number, choice, slider, text, dropdown, scheme, info; the
  tiles were replaced by switch rows, D-339). Sizes are the `settings*` tokens in `Tokens.js`.
- Search needs no index. Each row compares the query with its title,
  description, choices and group title and hides itself; groups and pages count
  their shown rows. Position and Style on Quick set `searchable: false`, because
  the Bar page has the same rows. A group that does not apply (the clock style
  not in use) is hidden, but a search shows its rows disabled with the reason.
- `colSettingsWindow`, `colSettingsCard`, `colSettingsRow` and `colSettingsField`
  are new, because rows must be darker than the card in one mode and lighter in
  the other. In light mode the shell background equals the row colour, and the
  search field was invisible on it.
- `theme-apply.sh --previews` takes about 2 s for eight schemes and does nothing
  when wallpaper and accent are unchanged. Until it has run, the swatches show
  the current palette.
- A text field copies its setting only while it has no focus. Otherwise a
  setting that trims its value removes the space being typed.
- A hidden `ColumnLayout` does not measure its rows again, so a group that a
  search had emptied stayed empty. The rows area is now shown whenever the group
  is open, not only when it has a height.
- `import "shared"` has its own `TextField` and `Slider`, which hide the Qt
  Quick Controls ones; the new files import those as `Basic`.
- Tested on the Dell Latitude 5300 with a copy of the shell and its own state
  folder: all pages in dark and light, 1100 x 750 and 750 x 500, collapsed
  navigation, search, and synthetic mouse and keyboard input for every row type.
  Not tested: a second monitor and a font scale other than the current one.

## D-319 — Behind panels: wallpaper or windows (2027-01-01)

`blurWindows` in `settings.json` (default false) is applied by
`session-apply.sh --settings` as `decoration.blur.xray = not blurWindows`, and
written to `hyprland-settings.lua` so it survives config reloads (D-306). It is
both the global option and a named layer rule (`behind-panels`): Hyprland 0.57.2
uses only the rule for an open layer and only the option while it fades out
(D-318). Application windows are not affected, they
have `no_blur` (D-305). Live blur costs more GPU time than the cached wallpaper
blur, and the effect is subtle because panels are at most 22% transparent.

## D-320 — Transparency amount (2027-01-01)

`transparencyAuto` (default true) and `transparencyAmount` (0–1, default 0.25)
in `settings.json` are read by `Theme.qml`, which uses the amount instead of
`Tokens.autoBackgroundTransparency`. Only the shell palette changes, so the
setters skip `session-apply.sh`. Hyprland blurs only pixels above
`ignore_alpha`, so `rules.lua` uses 0.02 (was 0.5) and blurred surfaces keep at
least 0.03 alpha (`minBlurredAlpha`). The 0.3 panel shadow is above that and would
get a blurred halo, so the calendar panel and both sidebars limit the blur to the
panel with `BackgroundEffect.blurRegion` (ext-background-effect-v1).

Two problems found while testing it:

- Panels got darker instead of more transparent, and "Behind panels" changed
  nothing in the calendar panel. `StyledRectangularShadow` was opaque black, and a
  `RectangularShadow` also fills the area behind its target. Dots uses
  30%; ours does now too, for every panel, dialog and menu with this shadow.
- The settings window was hard to read at 40%, because windows have no blur
  (D-305). Surfaces without a blur rule use `colLayer0NoBlur`, which is capped at
  the automatic amount.

## D-321 — Blur behind the settings and files windows (2027-01-01)

A second window rule sets `no_blur = false` for the titles of the two windows; the later
rule wins. `decoration.blur.xray` applies to floating windows without a rule of
their own, so "Behind panels" works here too. This replaces the D-320 cap for
these windows, except while Blur is off.

Follow-up to D-320: the bar popups in `PanelHost.qml` used `colLayer1`, which is
90% transparent by itself and ignored the amount; they use `colLayer0` now.

Follow-up to D-321: a settings or files window created or reloaded at 0%
transparency (or with Transparency off) stayed without blur after the amount was
raised, until it was reopened. Qt sets the opaque region and alpha channel when it
creates the window and does not update them when the colour becomes translucent,
and Hyprland does not blur behind an opaque region. Both windows now stay at
254/255 alpha at most (`maxWindowAlpha`).

## D-322 — Blur amount (2027-01-01)

`blurSize` (1–20, default 10) in `settings.json` is applied by `session-apply.sh`
as `decoration.blur.size` and written to `hyprland-settings.lua` (D-306). Settings
shows it as 5–100%. Only the size changes: every extra pass doubles the blur, too
coarse for a slider. `verify-hyprland.sh` compares the live size with the saved one.

## D-323 — Settings window mode (2027-01-01)

`settingsWindowMode` (`floating`/`tiling`) in `settings.json` is applied by
`session-apply.sh`, which writes the named rule `settings-window` to
`hyprland-settings.lua` (D-306). It replaces the default rule of the same name in
`rules.lua`, also after a config reload. Files sets its rule in `files-open.sh`
instead (D-303), because it already has a launcher. A rule only applies to a new
window, so `settings.qml` `applyWindowMode()` switches the open one.

Follow-up to D-193 (2027-01-01): some slider values (51, 61, 71, ...) wrapped in
their tooltip. `StyledToolTip` took its width from `TextMetrics.boundingRect`, the
drawn ink, which is narrower than the line for digits such as "1". It now uses the
label's `implicitWidth`, rounded up. This covers every `StyledToolTip` in the shell,
settings and files; the other tooltips already sized themselves from the label.

## D-326 — Settings page icons from dots-hyprland (2027-01-01)

User request: icons added today stay, older ones become the dots-hyprland
ones. Comparing `settings.qml` before and after 2027-01-01 left only the page
icons: seven of the eight changed in `categoryIndex` (About was already the
same). Every option icon that differs from dots came with D-316 or later.

Dots turns the Bar icon (`toast`) by 180°, so `categoryIndex` entries can have
an `iconRotation`, used by `SettingsNavItem` and by the page title.
`verify-control-center.sh` checks the icon of each page.

## D-327 — Display settings in Settings (2027-01-01)

`DisplayMenu.qml`, the popup body in `PanelHost.qml`, became `DisplayPage.qml`, a
`SettingsPage` with one group per output. State file, apply script and rules are
unchanged (D-130). What differs from the popup:

- The rows are rebuilt only when an output really changes. The popup replaced its
  model on every 2 s poll, which would close an open dropdown here.
- It polls only while the page or a search is on screen.
- Settings is its own process, so the brightness OSD is requested over IPC
  (`qs -c shell ipc call shell osd brightness`).
- `ShellState.openSettings(page)` starts the window with `SETTINGS_PAGE=<key>`;
  `settings.qml` selects that page first. As with Super+Comma, a second window
  opens if one is already open.

Tested on the Dell with the built-in panel, and with a faked second output in a
sandbox (mode, scale, mirror, disabling, unplugging). Not tested with a real
external monitor: run the display section of `control-center-checks.sh`.

## D-328 — No Displays toggle (2027-01-01)

The `display` type is gone from `ControlCenter.qml` and from the
`normalizeQuickToggles()` allowlist in `ShellSettings.qml`, which drops a saved
entry on load. The IPC command still opens Settings → Display.

## D-329 — Arrange displays by dragging (2027-01-01)

`DisplayArrangement.qml` draws the map, `DisplayLayout.js` holds the placement
rules and `DisplayPage.qml` saves the result to `monitors.json`.

- `snap()` tries every edge of the other displays and takes the nearest free
  place; `settle()` joins displays one by one, so moving the middle one of three
  leaves no gap. At least a quarter of the shorter edge stays shared, so the
  pointer can cross.
- All positions are saved together, with the scale they were computed for. The
  laptop is moved back to 0,0, so unplugging the others changes nothing for it.
- Coordinates do not follow a new size. After a change made on the page, the
  first poll that started after `display-apply.sh` ended runs `settle()`.
- A display that was not connected during a drag keeps its old coordinates and
  can overlap when it comes back; dragging any box fits them together again.
- `hl.monitor()` merges with the earlier rule for the output. `display-apply.sh`
  left out `disabled` and an empty `mirror`, so turning a display on again and
  Mirror → Off did nothing. The D-327 test used a fake `hyprctl` and missed it.

Tested on the Dell in a nested Hyprland with three headless outputs: synthetic
drags on the real page, scale, mirror and on/off changes, positions read back
from `hyprctl monitors`; the placement rules with 12,000 random layouts. Not
tested with a real external monitor or by hand: run the display section of
`control-center-checks.sh`.

## D-340 — Wi-Fi and Bluetooth panels (2027-01-02)

`PanelHost.qml` has the surface and shadow for all four popups; `WifiMenu.qml`
and `BluetoothMenu.qml` are `PanelBody` items with their own header, and keep
the service code of D-127 and D-128.

- The rows use `ScriptModel`, so a rescan moves rows instead of creating them
  again. Otherwise the 5 s refresh would clear a password being typed.
- `PanelBody` scrolls as one list and gets its `maxHeight` from the host. An
  opened row is scrolled into view while it grows.
- If the opened network goes out of range its row closes, which also gives the
  keyboard focus back.
- BlueZ reports no reason for a failed connection; the error comes from the
  state going from Connecting to Disconnected.
- The network rows are a shared `Component`, not an inline `component`: added to
  a file that the running shell has loaded, an inline component fails with "is
  not a type" on every reload until the shell restarts.
- `MaterialSwitch.qml` is the switch of the Settings rows, moved to `shared/`.

Tested on the Dell in a nested Hyprland with simulated networks and devices:
all states, wrong password, pairing, dark and light, 20% and 100% transparency
with blur, font scale 1.5 and high contrast. Connecting with a real password and
pairing a real device are for the wifi and bluetooth sections of
`control-center-checks.sh`.

## D-341 — Connections page (2027-01-02)

- **Files**: `ConnectionsPage.qml` (page), `SavedNetworkGroup.qml`, `HiddenNetworkGroup.qml`, `SettingsFoldList.qml` (titled list of collapsible groups), `SettingsCopyRow.qml`, `PasswordField.qml` (shared with the Wi-Fi panel), `BluetoothDevices.js` (names and icons, shared with the Bluetooth panel), `scripts/network-settings.py`.
- **Helper**: `watch` prints the state as JSON whenever it changes and runs only while the page is used. Every other command reads one JSON line from stdin, so a password never appears in the process list. Needs `python-gobject` (now in `control-center.txt`; before, only `files.txt` had it).
- **Apply and restore**: the profile is saved and the network reconnected. If it does not activate, or had internet access and name lookup before and has not within 15 s after, the old profile is written back and activated. The change runs in its own session, so closing Settings does not stop the restore. A changed password works the same way.
- **Login page**: opens `http://ping.archlinux.org/nm-check.txt`, the address of NetworkManager's own check. It is plain HTTP, so a public network can redirect it.
- **Checked**: the page, its messages and the panels with simulated networks and devices in a nested Hyprland (light, dark, 100% transparency, high contrast, text size 150%, search); the helper against the real NetworkManager with temporary profiles on a dummy interface: save, apply, restore after a failed DHCP, password, forget.
- **Not checked**: Apply on the real Wi-Fi, joining a real hidden network, a real public login page, and the Bluetooth options with a real device. `control-center-checks.sh wifi bluetooth settings` guides through most of them.

## D-344 — Battery tooltip window and look (2027-01-02)

- **Cause**: the layer animations already matched dots-hyprland, but the window
  was full-screen. Hyprland's `popin` scales the whole window around its centre,
  so the card also moved about 40 px sideways and some px down or up.
- **Window**: card size plus 10 px for the shadow, anchored to the edge of the
  bar and placed with margins. `ShellState.batteryTooltipAnchorX/Y` is the
  indicator centre in the bar window; only the one along the bar is used.
- **Look**: parts and tokens of the Wi-Fi and Bluetooth panels (D-340). The
  state moved to the header, so "Fully charged" has no row of its own, and
  the health row is hidden when the battery reports none.
- **Not changed**: other surfaces with a full-screen window (`PanelHost`,
  `DateTimePanel`) have the same effect.

Tested on the Dell in a nested Hyprland with simulated battery states, by
recording the animation 10 times slower: the horizontal centre of the old card
moved 42 px on open and 45 px on close, the new one stays within 1 px. Also all
four bar positions, hug and islands, light and dark, font scale 1.5, 20% and
100% transparency, both "Behind panels" modes and blur off. On the real bar the
hover was only checked to open the tooltip at the right place.

## D-345 — Dropdown menu look and optional filter (2027-01-02)

- **Files**: `shared/ConfigDropdown.qml`, `SettingsSelectRow.qml` (passes
  `filterable` on), `PowerPage.qml` (turns it off).
- **Keyboard**: without the filter box the list has the focus. Up, Down, Enter
  and Esc work in both forms.
- **Field**: hover tint and ripple instead of the hover outline, which only the
  text fields keep.
- **Fixed on the way**: clicking the field of an open dropdown closes it; before,
  the press closed the menu and the click opened it again.
- A choice is reported after the click has finished, because saving can rebuild
  the options and destroy the clicked row.

Tested on the Dell in a separate headless compositor with a copy of the
settings: mouse, keyboard, filter, outside click, a list near the window edge,
dark and light, and high contrast with font scale 1.5.

## D-346 — A press outside a text field ends typing (2027-01-02)

- **File**: `settings.qml`, the `MouseArea` in `settingsCard` (`z: 1`).
- **Cause**: the area lay below the content, and the page's `Flickable` accepts
  every press, so it only worked in the gaps around the page.
- It only moves the focus away from an item with a text cursor, and leaves every
  press unaccepted, so buttons, scrolling and text selection work as before.

Tested with `qmltestrunner` offscreen, using this handler in a small page: press
inside the field, on empty space, on a button, and a drag that scrolls.
