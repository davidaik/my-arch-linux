# 04 — Hyprland session

**Roadmap phase:** [Phase 4](../roadmap.md#phase-4--hyprland-session)
**Status:** done — verified on the Dell Latitude 5300 (2026-12-28): `hyprland.sh` PASS, `verify-hyprland.sh` 73/73 PASS inside the session, `hyprland-checks.sh` all sections PASS (reports in `docs/reports/`, outcome below). Follow-ups carried forward: greetd launches this session in Phase 5 (`gnome-keyring` PAM unlock, D-88); Quickshell shell, OSD, clipboard history and live dark/light toggle in Phase 6; display-menu persistence in Phase 7 (D-43); hypridle/hyprlock and Super+L in Phase 9.

This note records the Phase 4 implementation approach: the compositor, the configuration that mirrors the design system, the session tools, screenshots and the app appearance baseline.

## Files

| File | Role |
| --- | --- |
| [`common/dependencies/hyprland.txt`](../../common/dependencies/hyprland.txt) | Session package list (D-92) |
| [`common/config/hypr/.config/hypr/hyprland.lua`](../../common/config/hypr/.config/hypr/hyprland.lua) | Hyprland entry config — loads the modules (D-95) |
| [`common/config/hypr/.config/hypr/modules/`](../../common/config/hypr/.config/hypr/modules) | `colors.lua`, `env.lua`, `monitors.lua`, `input.lua`, `decoration.lua`, `rules.lua` (D-172/D-173 layer blur rules: bar, and sidebar/dock with `ignore_alpha` because those windows are full-screen), `animations.lua`, `keybinds.lua`, `autostart.lua` |
| [`common/config/hypr/.config/hypr/scripts/screenshot.sh`](../../common/config/hypr/.config/hypr/scripts/screenshot.sh) | `region` / `full` / `window` screenshot helper (D-97) |
| [`common/config/hypr/.config/xdg-desktop-portal/portals.conf`](../../common/config/hypr/.config/xdg-desktop-portal/portals.conf) | Portal backend preference: hyprland default, GTK file chooser (D-84, D-99) |
| [`common/config/theme/.config/`](../../common/config/theme/.config) | GTK 3/4 `settings.ini`, `qt5ct`/`qt6ct` dark theme config (D-75, D-98) |
| [`common/config/udiskie/.config/systemd/user/udiskie.service`](../../common/config/udiskie/.config/systemd/user/udiskie.service) | Removable-media automounter user unit, pulled in by `graphical-session.target` (D-86, D-101) |
| [`common/config/starship/.config/starship.toml`](../../common/config/starship/.config/starship.toml) | Starship prompt configuration in the dots-hyprland layout, stow package `starship` (D-241) |
| [`common/config/bash/.bashrc`](../../common/config/bash/.bashrc) | Repo-owned bash startup file (starship init, default aliases/PS1), stow package `bash` (D-241) |
| [`common/scripts/hyprland.sh`](../../common/scripts/hyprland.sh) | Installs the packages, stows `hypr` + `theme` + `udiskie` + `starship` + `bash` (backing up a pre-existing `~/.bashrc` once), creates `~/Pictures/Screenshots`, applies gsettings dark appearance, enables the `udiskie` user unit — idempotent |
| [`common/scripts/verify-hyprland.sh`](../../common/scripts/verify-hyprland.sh) | Automated Phase 4 checks: packages, stow symlinks, tools, static config, appearance; live session checks (config errors, monitors, live options, grim capture, clipboard, session services) when run inside Hyprland |
| [`common/scripts/hyprland-checks.sh`](../../common/scripts/hyprland-checks.sh) | Interactive checks: tiling/floating, keybinds, monitor hotplug, screenshot keybinds, polkit/portal dialogs, USB auto-mount, touch/touchpad, hardware keys |
| [`install.sh`](../../install.sh) | Entry point — on the installed system runs Phase 2 → Phase 3 → Phase 4 (`hyprland.sh`) |
| [`verify.sh`](../../verify.sh) | Entry point — runs Phase 1, 2, 3 and Phase 4 checks |
| [`docs/reports/`](../reports/README.md) | Dated reports written by the Phase 4 scripts |

## Decisions (D-92…D-100)

| Decision | Choice |
| --- | --- |
| D-92 Session packages | `hyprland` from `extra` (tagged release, not `-git`); `common/dependencies/hyprland.txt` lists it with the session tools (`foot`, `grim`, `slurp`, `satty`, `wl-clipboard`, `libnotify`, `jq`, `brightnessctl`, `qt5-wayland`, `qt6-wayland`, `qt5ct`, `qt6ct`, `adwaita-cursors`, `adwaita-icon-theme`, `gsettings-desktop-schemas`, `stow`) and the Phase 3 session services (`hyprpolkitagent`, `xdg-desktop-portal-hyprland`, `udiskie`) so the component is self-contained. Hardware volume/mic/brightness keys are bound to `wpctl`/`brightnessctl` now; OSD goes with the shell in Phase 6 |
| D-93 Keybind conflict | `Super+V` is clipboard history (D-37, CLIP-2), so toggle floating moves to `Super+Alt+Space` (also the dots-hyprland reference binding); [keybinds.md](../what/keybinds.md) updated |
| D-94 Session start | Manual start from the TTY with `start-hyprland` (the 0.57 launcher; avoids the watchdog warning); greetd launches the same session in Phase 5 |
| D-95 Config format and layout | Hyprland 0.57 loads Lua config: `~/.config/hypr/hyprland.lua` requiring `modules/{colors,env,monitors,input,decoration,rules,animations,state,keybinds,autostart}.lua` (stow package `hypr`). Border colours are palette-dependent and isolated in `colors.lua` — static Material 3 dark defaults, then the generated `~/.config/quickshell-state/hyprland-colors.lua` (DESIGN-4, D-36, D-305). The design-system mapping's blur `ignorealpha` is `input_methods_ignorealpha` in 0.57. Monitor rules: `eDP-1` preferred at `0x0` scale 1 (D-66); `HDMI-A-1`, `DP-1`, `HDMI-A-2` preferred `auto-right` scale 1 (D-03, D-67); catch-all fallback |
| D-96 Window switcher | Alt+Tab cycles windows directly with `hl.dsp.window.cycle_next()`, Shift+Alt+Tab reverses (`next = false`) — both are plain binds (D-73) |
| D-97 Screenshots | `~/.config/hypr/scripts/screenshot.sh region\|full\|window` — `slurp` geometry + `grim`, active-window geometry from `hyprctl -j activewindow` + `jq`, saves `<date>_<time>_<mode>.png` directly to `~/Pictures/Screenshots/` (no auto annotation, D-52), copies PNG with `wl-copy` (D-42), `notify-send` with the path (D-53; daemon in Phase 6, failure ignored). Binds: Print and Super+Shift+S region, Super+Print full screen, Super+Shift+Print active window (D-42). Run via `bash` (scripts stored non-executable, D-13) |
| D-98 App appearance | Stow package `theme`: GTK 3/4 `settings.ini`, `qt5ct`/`qt6ct` config — static dark default (Adwaita-dark, Adwaita icons/cursors 24, Rubik UI font, DESIGN-16). `hyprland.sh` applies the same with `gsettings` (`color-scheme prefer-dark`, `gtk-theme`, `icon-theme`, `cursor-theme`, `cursor-size`, `font-name`); `QT_QPA_PLATFORMTHEME=qt6ct` and cursor env in `env.lua`. Live dark/light for apps follows with the shell theme service in Phase 6 (DESIGN-16, D-75) |
| D-99 Session services | `hyprpolkitagent` (`/usr/lib/hyprpolkitagent/hyprpolkitagent`) and `gnome-keyring-daemon --start --components=secrets` started from `hl.on("hyprland.start")` (D-83, D-74/D-88); `udiskie.service` enabled as a systemd user unit by `hyprland.sh` (D-86, unit shipped by the repo — D-101); portal preference `~/.config/xdg-desktop-portal/portals.conf` (`default=hyprland;gtk`, Screenshot/ScreenCast `hyprland`, FileChooser `gtk`) and `XDG_CURRENT_DESKTOP=Hyprland` in `env.lua` (D-84). hypridle/hyprlock and the shell arrive in Phases 6 and 9 |
| D-100 Phase 4 layout and verification | `common/scripts/hyprland.sh`, `verify-hyprland.sh`, `hyprland-checks.sh`; wired into `install.sh` and `verify.sh`; dated reports in `docs/reports/` |
| D-102 Phase 4 verification fixes | Check bugs found by the first verification runs (not config bugs): `verify-hyprland.sh` rounds eDP-1 refresh instead of flooring 59.99 to @59; checks `XDG_CURRENT_DESKTOP` in a session client (`foot`) or `systemctl --user show-environment`, not Hyprland's own environ; accepts GNU stow folded directory symlinks (`~/.config/hypr` is a directory symlink when it did not exist, so the files inside are not symlinks). `hyprland-checks.sh` takes sections or `--only tiling,float,keys,touch,volume,brightness` (partial runs get a suffixed report), counts floating windows from JSON and text `floating: 1`, reads brightness with `brightnessctl get` accepting either direction, and sets the sink to 50 % before the volume-key test (vol-up is capped at 100 %) |
| D-101 udiskie user unit | The Arch `udiskie` package ships no systemd unit, so the repo ships `common/config/udiskie/.config/systemd/user/udiskie.service` (`ExecStart=/usr/bin/udiskie --automount --notify --no-tray`; `WantedBy=`/`PartOf=`/`After=graphical-session.target`); `hyprland.sh` stows the `udiskie` package, enables the unit and starts it when run inside a running session. Hyprland starts `graphical-session.target` on login (manual `start-hyprland`, no UWSM — D-94); `WantedBy` creates `graphical-session.target.wants/` (pull in), `PartOf` propagates stop on logout. No ordering constraints in the unit: `udisks2` is D-Bus activated and enabled at boot, `hyprpolkitagent` starts from the Hyprland config, and the notification daemon (Quickshell) arrives in Phase 6 — until then `--notify` has no server and its notifications are silently dropped; `verify-hyprland.sh` checks `graphical-session.target` active, `udisks2.service` active+enabled and `udiskie.service` active |
| D-241 Starship prompt | `starship` is in `hyprland.txt`; stow package `starship` ships the dots-hyprland `starship.toml` to `~/.config/starship.toml`, and stow package `bash` owns `~/.bashrc` with `eval "$(starship init bash)"` for interactive shells (skipped for `TERM=linux`). `hyprland.sh` backs up an existing non-symlink `~/.bashrc` to `~/.bashrc.before-my-arch-linux` once, then stows both packages; the repo owns the bashrc and all edits go through `common/config/bash/.bashrc`. `verify-hyprland.sh`/`hyprland-checks.sh` check the package, tool, symlinks, config, hook and rendered prompt. The prompt's colour indices (232…255) follow the wallpaper palette through the generated terminal themes (D-242, HOW 07). |

## Config mapping (design system → Hyprland, D-95)

| Token / requirement | Hyprland setting |
| --- | --- |
| `general.gaps_in` / `gaps_out` / `gaps_workspaces` | 4 / 5 / 50 |
| `general.border_size` | 1 |
| `general.col.active_border` / `inactive_border` | static defaults `rgba(3f484a77)` / `rgba(181c1e33)`, replaced by the generated palette (`outline_variant` 0x77 / `surface_container_low` 0x33) — `colors.lua` (D-36, D-305) |
| pinned border / `misc.background_color` | `primary` 0xAA focused, 0x77 unfocused / dark `surface` — `colors.lua` (D-305) |
| window and workspace decoration rules | `no_blur` on all windows, `no_shadow` on tiled windows, `special:special` outer gap 30 — `rules.lua` (D-305) |
| `decoration.rounding` / `rounding_power` | 18 / 2.5 |
| `decoration.blur.*` | enabled, xray, ignore_opacity false (D-318), size 10, passes 3, brightness 1, noise 0.05, contrast 0.89, vibrancy 0.5 / 0.5, popups false / 0.6, input_methods true / `input_methods_ignorealpha` 0.8 |
| `decoration.shadow.*` | enabled, range 20, offset (0, 2), render_power 4, color `rgba(00000020)` |
| `decoration.dim_inactive` / `dim_strength` / `dim_special` | true / 0.05 / 0.2 |
| `animations.*` | curves and leaves exactly as the mapping table (D-47): windowsIn/Out/Move popin 80/90%, slide; layersIn/Out popin 93/94%; fadeLayersIn/Out; border; workspaces slide |
| `input.kb_layout` | `us` (D-12) |
| `input.touchpad.tap_to_click` / `natural_scroll` | true / true (D-41, D-65) |
| `monitor` rules | `eDP-1` preferred 0x0 scale 1 (D-66); `HDMI-A-1`/`DP-1`/`HDMI-A-2` preferred auto-right scale 1 (D-67); catch-all |

## Procedure (on the installed system)

From the repo checkout, as your normal user, connected to the network:

1. Install the session and stow the configuration:

   ```bash
   bash install.sh                          # Phase 2, Phase 3, then Phase 4
   # or: bash common/scripts/hyprland.sh
   ```

   Installs `common/dependencies/hyprland.txt`, links the `hypr`, `theme`, `udiskie`, `starship` and `bash` stow packages into `$HOME`, creates `~/Pictures/Screenshots`, sets the dark app appearance with `gsettings` and enables `udiskie.service` (user). Writes `docs/reports/<date>-hyprland.txt`.

2. Start Hyprland from the TTY:

   ```bash
   start-hyprland
   ```

   The first window is opened with **Super+Return** (`foot`).

3. Inside the session (from `foot`), run the automated checks — these include the live SESSION checks (config errors, monitors, live options, grim capture, clipboard, session services):

   ```bash
   cd ~/my-arch-linux
   bash common/scripts/verify-hyprland.sh
   # or: bash verify.sh  (Phases 1–4; run it inside the session for the live Phase 4 checks)
   ```

   Outside a session the script checks the static setup only and exits non-zero, telling you to re-run inside the session.

4. Run the interactive checks (tiling/floating, keybinds, monitor hotplug, screenshot keybinds, polkit/portal dialogs, USB auto-mount, touch/touchpad, hardware keys):

   ```bash
   bash common/scripts/hyprland-checks.sh
   # re-run only some sections (monitors windows screenshots clipboard polkit media input appearance):
   bash common/scripts/hyprland-checks.sh input windows
   # re-run only single tests (tiling float keys touch volume brightness):
   bash common/scripts/hyprland-checks.sh --only float,volume,brightness
   ```

5. Commit the reports, update the roadmap status and the WHAT notes, and record any findings here.

## Verification (Phase 4 exit criteria)

| Criterion | How it is verified |
| --- | --- |
| SESSION-1 Hyprland Wayland session starts from a TTY | `hyprland-checks.sh` / `verify-hyprland.sh` inside the session: `hyprctl version`; manual `start-hyprland` |
| SESSION-2 tiling with gaps, rounded borders, blur, animations; floating windows | Live options (`decoration.rounding` 18, `rounding_power` 2.5, `gaps_in` 4, `gaps_out` 5, `border_size` 1, `blur` enabled/size 10/passes 3); `hyprland-checks.sh`: two windows tile, Super+Alt+Space floats |
| SESSION-3 monitors: internal primary preferred scale 1; external extends right; hotplug | Live monitors: `eDP-1` 1920x1080@60 scale 1 at 0,0; `hyprland-checks.sh` hotplug: external at `x >= eDP width`, unplug returns to one monitor |
| SESSION-4 input: `us` layout, tap-to-click, natural scroll, touchscreen | Live options `input.kb_layout` us, `input.touchpad.tap_to_click` true, `natural_scroll` true; `hyprland-checks.sh` touch/tap observation (HW-DELL5300-3) |
| SESSION-7 screenshots: region/full/window to `~/Pictures/Screenshots/` + clipboard | Static binds; `verify-hyprland.sh`: `grim` capture, `wl-copy`/`wl-paste` round-trip; `hyprland-checks.sh`: each keybind produces a PNG and `image/png` on the clipboard |
| SESSION-10 config versioned in the repo via stow | `verify-hyprland.sh`: every stowed file resolves to the repo checkout and is reached through a symlink into the repo (the file itself or a GNU stow folded parent directory); `git diff` shows edits only in `common/config/` |
| SESSION-5/6 session services wired (polkit, portals, keyring daemon, udiskie) | `verify-hyprland.sh`: `hyprpolkitagent` running, `graphical-session.target` active, `udisks2.service` active+enabled, `udiskie.service` enabled/active, `XDG_CURRENT_DESKTOP=Hyprland`; `hyprland-checks.sh`: `pkexec` prompt, portal file chooser dialog |
| DESIGN-16/D-75 dark appearance baseline | `verify-hyprland.sh`: gsettings `prefer-dark`, GTK theme `Adwaita-dark`, Qt `color_scheme=dark`, stowed GTK/Qt files |
| D-241 starship prompt | `verify-hyprland.sh`: `starship` package/tool, `~/.config/starship.toml` and `~/.bashrc` stow symlinks, config format line, palette-mapped prompt style indices (D-242), bashrc init hook, `starship prompt` renders; `hyprland-checks.sh`: appearance section checks config/hook and asks to confirm the prompt in a new foot terminal |

## Outcome

**Run 1 — 2026-12-28** (`docs/reports/2026-12-28-hyprland.txt`, checkout `6c46a1c`, Dell Latitude 5300, kernel 7.3.11):

- Packages: 20/20 resolved, 49 installed/upgraded (Hyprland 0.57.2-5, foot 1.29.0, grim 1.5.0, slurp 1.5.0, satty 0.23.1, qt5/6-wayland + qt5ct/qt6ct, stow 2.4.1 …): **PASS**.
- Stow: `hypr` and `theme` linked into `/home/david` (`hyprland.lua`, `gtk-3.0/settings.ini`, `qt6ct/qt6ct.conf` shown): **PASS**.
- `~/Pictures/Screenshots` created: **PASS**.
- gsettings: `color-scheme 'prefer-dark'`, `gtk-theme 'Adwaita-dark'`, `font-name 'Rubik 10'`, `cursor 'Adwaita' 24`: **PASS**.
- **FAIL — cause found and fixed:** `error: udiskie.service not found`. The Arch `udiskie` package ships no systemd unit (its file list has only `/usr/bin/udiskie*`, the Python module and completions), so `systemctl --user enable udiskie.service` could not find one. Fixed by shipping our own user unit in a new stow package `udiskie` (`common/config/udiskie/.config/systemd/user/udiskie.service`, `WantedBy=graphical-session.target`, D-101) and updating `hyprland.sh` to stow and enable it; `verify-hyprland.sh` checks the symlink and unit directives.
- **Next:** re-run `bash common/scripts/hyprland.sh` on the Dell (idempotent — stow restows, then the udiskie unit is linked and enabled), start `start-hyprland` from the TTY, then run `bash common/scripts/verify-hyprland.sh` and `bash common/scripts/hyprland-checks.sh` inside the session and commit the dated reports (`docs/reports/2026-12-28-verify-hyprland.txt`, `2026-12-28-hyprland-checks.txt`).
- Things to watch on the first session run: Shift+Alt+Tab uses `hl.dsp.window.cycle_next({ next = false })` — if Hyprland 0.57 rejects the argument it shows as a config error (`hyprctl configerrors`) and in `verify-hyprland.sh`; the active-window screenshot geometry depends on the `hyprctl -j activewindow` `at`/`size` fields; the config-error popup/emergency keybinds if a Lua runtime error occurs.
**Run 2 — 2026-12-28** (`docs/reports/2026-12-28-hyprland.txt`, checkout `50193a3`):

- All 20 packages reported up to date; stow linked `hypr`, `theme` **and `udiskie`**; `udiskie.service` enabled (`graphical-session.target.wants/udiskie.service` symlink created); screenshots directory and gsettings as in Run 1 — no failures.

**Session verification — 2026-12-28** (inside the Hyprland session, `start-hyprland` from the TTY):

- `hyprland-checks.sh` full run (`docs/reports/2026-12-28-hyprland-checks.txt`): monitors and hotplug (HDMI-A-1 at 1920,0), tiling, drag/resize, Alt+Tab / Shift+Alt+Tab, workspaces, focus/move, all four screenshot binds (PNG saved + `image/png` on the clipboard), clipboard round-trip, polkit prompt, portal file chooser, USB auto-mount (`/run/media/david/Ventoy`, `VTOYEFI`), touchscreen tap, touchpad tap-to-click + natural scroll, mute/mic-mute — PASS; three check bugs fixed under D-102 (eDP-1 refresh floored to @59, float count field, brightness read and direction).
- Re-run `hyprland-checks.sh --only float,volume,brightness` (`docs/reports/2026-12-28-hyprland-checks--only-float-volume-brightness.txt`): float PASS, volume 0.50 → 1.00 PASS, brightness 116500 → 114000 PASS.
- `verify-hyprland.sh` (`docs/reports/2026-12-28-verify-hyprland.txt`, checkout `fbb1474`): **73 PASS, 0 FAIL** — packages, 16 stow files (folded directory symlinks accepted), tools, static config, dark appearance, `udisks2` active+enabled, `udiskie.service` enabled+active, live options, no config errors, eDP-1 1920x1080@60 scale 1, `XDG_CURRENT_DESKTOP=Hyprland`, grim capture, clipboard round-trip, `graphical-session.target` active, `hyprpolkitagent` running.

**Phase 4 closed 2026-12-28** — exit criteria SESSION-1…4, 7, 10 met on the Dell Latitude 5300.
## Window animation parity with dots-hyprland (D-203, Phase 11)

Follow-up after the standalone settings window (D-202): `modules/animations.lua`
gained the dots-hyprland leaves that were missing — `fadeIn` (speed 3,
`emphasizedDecel`) and `fadeOut` (speed 2, `emphasizedDecel`) beside
`windowsIn`/`windowsOut`, `specialWorkspaceIn`/`specialWorkspaceOut` (slidevert,
2.8 `emphasizedDecel` / 1.2 `emphasizedAccel`) and `zoomFactor` (speed 3,
`standardDecel`). `windowsIn`/`windowsOut`/`windowsMove`/`border`, the layer
leaves, `workspaces` and the bezier points already matched dots
`hyprland/general.lua`; the extra `expressiveEffects`/`standard` curves stay
(used by QML motion tokens, not by Hyprland leaves). `verify-hyprland.sh`
asserts the new leaves. Validated on the Dell (2026-12-31): restow + `hyprctl
reload`, `hyprctl animations -j` reports the new leaves `overridden: true` with
the dots values; `verify-hyprland.sh` 96 pass / 1 fail (pre-existing missing
`hyprpicker`).

## Border-drag resize and window snapping parity with dots-hyprland (D-240, Phase 11)

User question: does dots-hyprland allow dragging between windows to resize the
tiling? Yes — `resize_on_border = true` in `hyprland/general.lua` plus the
`SUPER + mouse:272/273/274` drag/resize binds in `keybinds.lua`, and the `snap`
block (window_gap 4, monitor_gap 5, respect_gaps). Adopted all of it in
`modules/decoration.lua` and `modules/keybinds.lua` (D-240). `verify-hyprland.sh`
checks the static values and binds and the live options `general.resize_on_border`
and `general.snap.enabled`; `hyprland-checks.sh` adds a guided check for dragging
the gap between two tiled windows. Applied on the Dell Latitude 5300 with
`stow --restow` of the `hypr`/`udiskie` packages (the same step `hyprland.sh`
runs — the script's `sudo pacman -Syu` step was not re-run, no packages
changed) + `hyprctl reload`: `hyprctl configerrors` clean, `general:resize_on_border`
true, `general:snap:enabled` true with `window_gap` 4 / `monitor_gap` 5 /
`respect_gaps` true; `verify-hyprland.sh`
(`docs/reports/2027-01-01-verify-hyprland.txt`) **109 pass / 0 fail** including
the 10 new static + live D-240 checks. The guided border-drag check in
`hyprland-checks.sh` was not run interactively.

## Blur fades with its surface (D-318)

When the calendar and notifications panel closed, a panel-shaped patch of
blurred wallpaper stayed over the windows. Hyprland 0.57.2 fades a snapshot of
a closing layer and draws the blur behind it at the square root of the
snapshot's opacity (`LayerFadeout.cpp`). With the default
`decoration.blur.ignore_opacity = true` the snapshot's own opacity is not
applied to the blur, so at 25% panel opacity the blur was still at 50%. With
`ignore_opacity = false` the two are multiplied (12.5% at the same point).

The patch showed the wallpaper although the open panel had blurred the windows:
an open layer uses `xray` only if a layer rule sets it, while the fade-out only
knows the global option. Option and rule must therefore agree, which D-319 does.
`verify-hyprland.sh` checks the live value of `ignore_opacity`.

## D-330 — Workspaces per monitor (2027-01-01)

`modules/workspaces.lua` gives monitor id N the workspaces N * 100 + 1, 2, 3….
`keybinds.lua` looks up the focused monitor when a key is pressed. In the shell,
`ShellState.workspaceBase()` and `workspaceSlot()` convert between the id and the
number shown; `verify-hyprland.sh` checks that both use the same block size.

- After a monitor or config change, `tidy()` moves windows and monitors that are
  on a workspace of another block. Hyprland itself starts a new monitor on the
  lowest free id and hands the workspaces of an unplugged one to another monitor.
- Which windows came from an absent monitor is kept in memory. After a config
  reload they stay where they are when the monitor returns.
- The lock screen's ids (INT_MAX - id) are left alone. Unlocking skips a monitor
  that was unplugged while locked.

Tested on the Dell in a nested Hyprland with a headless second output: switching,
moving windows, unplugging and replugging, mirroring, turning the first monitor
off, a new monitor while on a lock screen id, and windows left on the old shared
numbers. On the real session with an Acer on HDMI-A-1: the reload, the shell's
dispatches and the bars of both monitors. Not tested: a mouse click or the wheel
on the second bar, pulling the real cable, and unlocking with two monitors.
