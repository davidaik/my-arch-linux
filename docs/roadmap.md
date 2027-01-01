# Roadmap — from the Arch ISO to a finished desktop

The **HOW and WHEN** of the project. Each phase turns part of the [WHAT](what/README.md) into working system state, scripts, configs and `docs/how/` notes. For the step-by-step commands, follow the [install guide](install.md).

Rules:

- A phase starts only when the previous phase's exit criteria pass.
- The implementation approach for a phase is decided at its start and recorded in `docs/how/` next to the scripts.
- A phase is done when its exit criteria pass **and** the WHAT acceptance criteria it references pass.
- Each phase ends with docs updated: [decision register](what/decisions.md), the relevant WHAT doc, and this roadmap's status.

```mermaid
flowchart LR
    P0["0 Foundations"] --> P1["1 Arch base install"]
    P1 --> P2["2 Hardware enablement"]
    P2 --> P3["3 System services"]
    P3 --> P4["4 Hyprland session"]
    P4 --> P5["5 Greeter & login"]
    P5 --> P6["6 Shell core"]
    P6 --> P7["7 Control center & menus"]
    P7 --> P8["8 Dock"]
    P8 --> P9["9 Power, idle & lock"]
    P9 --> P10["10 Packaging & reproducibility"]
    P10 --> P11["11 Polish & final acceptance"]
    P11 --> P12["12 Files (Quickshell file manager)"]
```

## Status

| Phase | Name | Status |
| --- | --- | --- |
| 0 | Foundations (WHAT & decisions) | **done** — all decisions closed |
| 1 | Arch base install | **done** — installed on the Dell Latitude 5300; `bash verify.sh` passes all BASE acceptance checks ([01-base-install.md](how/01-base-install.md)) |
| 2 | Hardware enablement — Dell Latitude 5300 | **done** — verified on the fresh Arch install: `verify-hardware.sh` 21/21 PASS, manual checks and audio diagnosis passed ([02-hardware.md](how/02-hardware.md)); battery replacement re-check is an open follow-up |
| 3 | System services | **done** — verified on the Dell Latitude 5300 (2026-12-28): `verify-system-services.sh` 22/22 PASS, `services-checks.sh` 13/13 PASS (Bluetooth pair/connect/disconnect, rfkill, headphone hotplug); reports in `docs/reports/` ([03-system-services.md](how/03-system-services.md)) |
| 4 | Hyprland session | **done** — verified on the Dell Latitude 5300 (2026-12-28): `verify-hyprland.sh` 73/73 PASS inside the session, `hyprland-checks.sh` all sections PASS (full run + `--only float,volume,brightness` re-run); reports in `docs/reports/` ([04-hyprland.md](how/04-hyprland.md)) |
| 5 | Greeter & login | **done** — verified on the Dell Latitude 5300 (2026-12-29): `verify-greeter.sh` 83/83 PASS, `greeter-checks.sh` evidence+powerauth 9/9, greeter/sessions/power 12/12 ([05-greeter.md](how/05-greeter.md)) |
| 6 | Shell core (bar, launcher, notifications, OSD) | **done** — verified on the Dell Latitude 5300 (2026-12-29, D-112…D-124): `verify-shell.sh` 214/0, `verify-greeter.sh` 89/0, full `shell-checks.sh` run 52 PASS / 0 FAIL / 0 SKIP with MEDIA-1…4 deferred (no MPRIS player yet); reports in `docs/reports/` ([06-shell-core.md](how/06-shell-core.md)); the top bar was rebuilt to the dots-hyprland bar on 2026-12-30 (D-170, `verify-shell.sh` 245/0, [Dots-hyprland bar parity](how/06-shell-core.md#dots-hyprland-bar-parity-d-170)); workspace app icons resolved through desktop entries on 2026-12-30 (D-179, `verify-shell.sh` 278/0, [Workspace app icons](how/06-shell-core.md#workspace-app-icons-d-179)) |
| 7 | Control center & menus | **done** — verified on the Dell Latitude 5300 (2026-12-29, D-125…D-145): `verify-control-center.sh` **249 PASS / 0 FAIL**; `control-center-checks.sh` all sections PASS (cc 6/6, wifi 6/6, display 5/5, audio 5/5, bluetooth 4/4, theme 5/5, ocr 3/3, rec 3/3, settings 8/8, evidence 23); `qml-lint.sh --require-qt` 5/5 (qmllint 0 errors, 372 warnings); `verify-shell.sh` 216/0, `verify-hyprland.sh` 73/0; reports in `docs/reports/` ([07-control-center.md](how/07-control-center.md)). CC-6 Lock deferred to Phase 9 (hyprlock, IDLE-3/4); D-144 real qmllint baseline, D-145 battery fraction / BT discovery / display-apply IFS / hyprpaper 0.8 config |
| 8 | Dock | **done** — verified on the Dell Latitude 5300 (2026-12-29, D-146…D-157): `dock.sh` clean, `verify-dock.sh` **138 PASS / 0 FAIL**, `dock-checks.sh evidence` 8/8 PASS, `qml-lint.sh --require-qt` 5/5 (qmllint 0 errors, 437 warnings — D-152); guided `dock-checks.sh dock` first run 6 PASS / 1 FAIL (DOCK-5: class-less windows like `vkcube` never got an entry — fixed by D-153 and live re-verified), re-run **7 PASS / 0 FAIL / 0 SKIP** (D-154); default pins restored; outside-click menu dismissal (D-155) + its slide/menuItem fix (D-156); dots-hyprland-style rework — constant full-screen masked window, keyed ScriptModel, live hover (D-157) ([08-dock.md](how/08-dock.md)) |
| 9 | Power, idle & lock | **done** — verified on the Dell Latitude 5300 (2026-12-29/30, D-158…D-168): `verify-power.sh` **71/0**, `verify-idle.sh` **95/0**, `verify-control-center.sh` **250/0**, evidence 12/12 + 14/14, threshold re-apply 100→80. Guided runs (2026-12-30): run 4 `power-checks.sh power` **7 PASS / 0 FAIL / 0 SKIP** (POWER-1…6 incl. low, critical and charger-stops-warning); idle `lock` **5/0/0** (IDLE-10 touch PASS), `idle` IDLE-11 resume PASS; D-165…D-167 fixes (control-center actions spawn detached, `hide_cursor = false` for lock-screen touch, battery warning dismisses its own notifications); the lid, sleep, power-button and 15-min timeline observations PASS in the earlier runs; every POWER/IDLE acceptance observation has a PASS ([09-power-idle.md](how/09-power-idle.md)) |
| 10 | Packaging & reproducibility | **in progress** — AUR helper bootstrap (yay) installed from the AUR by the setup first on the installed system (`verify-yay.sh` 14/0, 2026-12-30, D-177 supersedes D-169); default apps + MIME package (D-38, D-49, D-76) next ([10-packaging.md](how/10-packaging.md)) |
| 11 | Polish & final acceptance | not started |
| 12 | Files — Quickshell file manager | **in progress** — slices 12a–12g implemented in the repo (2027-01-01, D-287…D-291, [12-files.md](how/12-files.md)); Dolphin/Konsole/KDE stack removed from the repo and by `files.sh`; pending run of `files.sh` (sudo packages) + guided `files-checks.sh` on the Dell |

---

## Phase 0 — Foundations (WHAT and decisions)

**Status:** done — all WHAT decisions closed (no proposed or open items left)

**Goal:** agree the WHAT and close the install decisions before touching a disk.

**References:** all of `docs/what/`

- [x] Repository layout and conventions ([deployment.md](what/deployment.md))
- [x] WHAT specification written (`docs/what/`)
- [x] Decision register created ([decisions.md](what/decisions.md))
- [x] dots-hyprland reviewed as reference only ([docs/reference/dots-hyprland.md](reference/dots-hyprland.md); D-16, D-17)
- [x] Design system spec created ([design-system.md](what/design-system.md); D-17…D-27)
- [x] Close install decisions: systemd-boot, ext4, no encryption, zram, linux, identity at install (D-29…D-34)
- [x] Close O-06 (Chrome), O-08 (clipboard history), O-12 (media controls placement) (D-28, D-35, D-38)
- [x] Confirm earlier defaults P-01…P-05, P-08, P-11…P-13; P-16, P-17 (D-36, D-37, D-41)
- [x] Resolve P-06, P-07, P-09, P-10, P-14, P-15, P-18 (D-42…D-48); O-07 → Dolphin (D-49); O-10 → skip OSK (D-50)
- [x] Decide P-19 (display reset): rejected — no reset action; display changes persist (D-43)
- [x] Resolve O-09: screenshot tool `grim` + `slurp`, no auto annotation, satty optional (D-51…D-53)

**Exit criteria:** all WHAT decisions closed — met.

---

## Phase 1 — Arch base install

**Status:** done — installed on the Dell Latitude 5300 and verified with `bash verify.sh` (all BASE checks PASS; [01-base-install.md](how/01-base-install.md))

**Goal:** a bootable minimal Arch system with TTY login, network, time sync, sudo.

**References:** [base-system.md](what/base-system.md), [inventory.md](hardware/dell-latitude-5300/inventory.md) (UEFI check); install method D-54…D-58; HOW: [01-base-install.md](how/01-base-install.md)

- [x] Boot the official Arch ISO; confirm UEFI mode
- [ ] Run the inventory checks available from the live environment; record in `inventory.md` (optional — hardware facts collected on the device, re-verified in Phase 2)
- [x] Write the archinstall config JSON in the repo at `common/archinstall/config.json` (no encryption, zram, `linux` kernel, systemd-boot, locale `en_US.UTF-8`, keymap `us`, NetworkManager, NTP; disk layout and identity filled by the wrapper — D-54…D-58)
- [x] Write `common/scripts/base.sh`: prompts only disk (full-disk install, GPT, 1 GiB ESP at `/boot` + ext4 root), username, password, hostname (default `arch`) and timezone (default `UTC`); repeats the password, shows a summary and destructive confirm, then runs `archinstall --config … --creds … --silent` (D-54…D-58)
- [x] Write `common/scripts/verify-base.sh` (BASE acceptance checks: PASS/FAIL per criterion); `bash verify.sh` runs it on an installed system
- [x] Run `bash install.sh` from the live ISO; verify the result with `bash verify.sh` on the installed system — matches D-29…D-33, D-45 and D-57…D-58
- [x] Reboot

**Exit criteria:** BASE acceptance — cold boot to TTY, login, `ping`, `timedatectl` synced, `sudo`, keymap `us` — **met** (`bash verify.sh` all PASS on the Dell Latitude 5300).

---

## Phase 2 — Hardware enablement (Dell Latitude 5300)

**Status:** done — verified on the fresh Arch install (2026-12-28, kernel 7.3.11-arch1-2) with [`verify-hardware.sh`](../hardware/dell-latitude-5300/scripts/verify-hardware.sh) (21/21 PASS), the interactive [`manual-checks.sh`](../hardware/dell-latitude-5300/scripts/manual-checks.sh) and [`audio-checks.sh`](../hardware/dell-latitude-5300/scripts/audio-checks.sh); reports under [`docs/hardware/dell-latitude-5300/reports/`](hardware/dell-latitude-5300/reports/README.md). Follow-ups carried forward: battery replacement re-check (D-64); Hyprland touch/tap interaction was closed in Phase 4 (`hyprland-checks.sh`); Bluetooth pairing + `rfkill` toggling was closed in Phase 3 by [`services-checks.sh`](../common/scripts/services-checks.sh).

**Goal:** every piece of the laptop works under Arch; all device facts verified and recorded.

**References:** [hardware/dell-latitude-5300/README.md](hardware/dell-latitude-5300/README.md), [inventory.md](hardware/dell-latitude-5300/inventory.md)

- [x] Complete the inventory on the installed system; fill every row — re-verified on the fresh install 2026-12-28 (`inventory.sh`, report in `reports/`)
- [x] HW-DELL5300-1: Intel microcode + integrated graphics stack (Mesa, Vulkan, video decode) — microcode `0x100`, `i915`, VA-API iHD (vainfo), Vulkan Intel UHD 620 (vulkaninfo)
- [x] HW-DELL5300-2: Wi-Fi/Bluetooth firmware and driver verified; rfkill behaves — `iwlwifi` + firmware, `hci0` + `ibt-17-16-1`, rfkill devices present; pairing + `rfkill` toggling pending Phase 3 (BLUE-1)
- [x] HW-DELL5300-3: touchscreen and touchpad verified (in a test compositor or after Phase 4) — devices + input events verified (191/544 events in 15 s); Hyprland interaction in Phase 4
- [x] HW-DELL5300-4: speakers, headphones, microphone verified; record any audio quirk — kernel-default HDA + ALC3254 works; mixer needs `Master` 100 % + `Auto-Mute Mode` Disabled (no module options)
- [x] HW-DELL5300-5: charge threshold support checked; suspend/resume and wake sources verified — `BAT0` threshold end = 80 applied, s2idle resume (wake via keyboard) and `deep` fallback verified; battery replacement re-check is an open follow-up
- [x] HW-DELL5300-6: brightness + Fn volume/mic keys verified — all six Fn keys captured (`KEY_MUTE`/`VOLUMEDOWN`/`VOLUMEUP`, `KEY_MICMUTE`, `KEY_BRIGHTNESSDOWN`/`UP`); brightness moves `intel_backlight`
- [x] HW-DELL5300-7: panel resolution/refresh/scale recorded; external output port name recorded — `eDP-1` 1920x1080@60 scale 1 (D-66); externals `HDMI-A-1`/`DP-1`/`HDMI-A-2` (D-67)
- [x] Update device `README.md` statuses from *unverified* to verified
- [x] Draft device dependency list / scripts notes where needed — `dependencies/hardware.txt`, D-69

**Exit criteria:** all HW-DELL5300 requirements resolved or documented as unsupported; inventory complete — **met** (2026-12-28).

---

## Phase 3 — System services

**Status:** done — verified on the Dell Latitude 5300 (2026-12-28): `verify-system-services.sh` 22/22 PASS, `services-checks.sh` 13/13 PASS; reports under [`docs/reports/`](reports/README.md), details in [03-system-services.md](how/03-system-services.md)

**Goal:** networking, Bluetooth, audio, polkit and portals running as services, without any shell yet.

**References:** [network-audio.md](what/network-audio.md), SESSION-5/6; HOW: [03-system-services.md](how/03-system-services.md)

- [x] NetworkManager enabled; wired + Wi-Fi working (`nmtui`/`nmcli`) — connected on `Haven 5`, Wi-Fi profile stored by NetworkManager
- [x] BlueZ enabled; adapter visible (`hci0`) + pairing/connect/disconnect (`OnePlus 11R 5G`) and `rfkill` toggle verified
- [x] PipeWire + WirePlumber user services; sound out/in working — sink and microphone source live, tone + mic capture through the `pipewire` ALSA device
- [x] Polkit agent available; portals installed — `hyprpolkitagent`, `xdg-desktop-portal` (+ `-hyprland`, `-gtk`), wired in Phase 4 (D-83, D-84)
- [x] gnome-keyring installed; secrets service ready (D-74) — PAM unlock configured with greetd in Phase 5 (D-88)
- [x] udisks2 and removable-media automount prepared (D-77) — `udisks2` enabled, `udiskie` installed (user service starts with the session in Phase 4, D-86)
- [x] `systemd-timesyncd` active, clock NTP synchronized
- [x] Draft `dependencies/system-services.txt` — `common/dependencies/system-services.txt` (D-85, D-90)
- [x] Scripts written and run: `common/scripts/system-services.sh`, `verify-system-services.sh`, `services-checks.sh`; device `audio-mixer.sh` (D-83…D-91)
- [x] Reports committed: `docs/reports/`; exit criteria NET-1/3, BLUE-1, AUD-1/3 verified via CLI

**Exit criteria:** NET-1/3, BLUE-1, AUD-1/3 verified via CLI; services enabled at boot.

---

## Phase 4 — Hyprland session

**Status:** done — verified on the Dell Latitude 5300 (2026-12-28, kernel 7.3.11-arch1-2): `hyprland.sh` PASS, `verify-hyprland.sh` 73/73 PASS inside the session, `hyprland-checks.sh` all sections PASS; reports in [`docs/reports/`](reports/README.md), details in [04-hyprland.md](how/04-hyprland.md). Follow-ups carried forward: greetd launches this session in Phase 5 (`gnome-keyring` PAM unlock, D-88); shell, OSD, clipboard history and live dark/light toggle in Phase 6; display-menu persistence in Phase 7 (D-43); hypridle/hyprlock and Super+L in Phase 9

**Goal:** a working Hyprland session started from a TTY with base config.

**References:** [desktop-session.md](what/desktop-session.md), [keybinds.md](what/keybinds.md), HOW: [04-hyprland.md](how/04-hyprland.md)

- [x] Write `common/dependencies/hyprland.txt` — Hyprland 0.57 from `extra` + session tools (`foot`, `grim`, `slurp`, `satty`, `wl-clipboard`, `libnotify`, `jq`, `brightnessctl`, Qt Wayland/theme packages, stow) + session services; D-92
- [x] Write `common/scripts/hyprland.sh`, `verify-hyprland.sh`, `hyprland-checks.sh`; wired into `install.sh` and `verify.sh` (D-100)
- [x] Install Hyprland (+ dependencies) and screenshot tools `grim` + `slurp` + optional `satty` (D-51, D-52) — Hyprland 0.57.2-5, foot, grim, slurp, satty, wl-clipboard, qt5/6 + qt5ct/qt6ct, stow installed on the Dell
- [x] Create stow package `common/config/hypr/` (Lua config, D-95) — monitor rules (internal preferred 0x0 scale 1; external extend right), input `us` + tap-to-click/natural scroll, tiling/gaps/rounding/blur/shadow/animations per design mapping, keybind skeleton from keybinds.md (incl. Alt+Tab / Shift+Alt+Tab, D-73; toggle floating Super+Alt+Space, D-93), screenshot helper (D-97), autostart hooks (D-99)
- [x] System appearance config for GTK/Qt apps + portal color-scheme — static dark baseline via stow package `theme` and gsettings (DESIGN-16, D-75, D-98); live dark/light follows with the shell theme service in Phase 6
- [x] Start `Hyprland` from TTY (`start-hyprland`, D-94); verify windows, external monitor hotplug, screenshots — `verify-hyprland.sh` 73/73 PASS and `hyprland-checks.sh` all sections PASS on the Dell (tiling/floating, hotplug, all four screenshot binds + clipboard, workspaces, polkit/portal, USB automount, touch/touchpad, volume/brightness keys)

**Exit criteria:** SESSION-1…4, 7, 10 acceptance pass from a TTY — **met** (2026-12-28).

---

## Phase 5 — Greeter and login

**Status:** done — verified on the Dell Latitude 5300 (2026-12-29): `verify-greeter.sh` 83/83 PASS in a session started through the greeter, `greeter-checks.sh evidence powerauth` 9/9 PASS, `greeter-checks.sh greeter sessions power` 12/12 PASS; reports in [`docs/reports/`](reports/README.md), details in [05-greeter.md](how/05-greeter.md). Fixes from the device runs: 3 QML fixes (placeholderText, D-109 auth flow, D-111 cancel error), 2 check fixes (D-110). Follow-ups carried forward: shell/token module in Phase 6; hypridle/hyprlock and Super+L in Phase 9

**Goal:** replace the TTY login with greetd + the Quickshell greeter.

**References:** [login.md](what/login.md); HOW: [05-greeter.md](how/05-greeter.md), D-103…D-111

- [x] Install greetd; Quickshell runtime dependencies — `common/dependencies/greeter.txt` (greetd, quickshell, cage, gnome-keyring, fonts, fontconfig; D-103, D-106), Google Sans Flex, Readex Pro, Space Grotesk, Rubik and Twemoji bundled in `common/assets/fonts/` (D-171, D-185)
- [x] Build the greeter QML (style, user/password, session selector, power actions, PAM integration) — `common/config/quickshell/.config/quickshell/greeter/` (shell.qml, Tokens.js, GreeterButton.qml, Icon.qml; D-104, D-107, D-108)
- [x] Configure `/etc/greetd/config.toml` via script (system file, not stowed) — `common/scripts/greeter.sh` (cage + Quickshell, no auto-login; D-104)
- [x] PAM login unlocks gnome-keyring (D-74) — `/etc/pam.d/greetd` patched, `/etc/pam.d/greetd-greeter` written (D-105)
- [x] No on-screen keyboard (D-50); verify touch input works on the greeter — no OSK in the QML; touch recorded PASS in `greeter-checks.sh` on the Dell
- [x] Test on the Dell: cold boot → greeter; wrong password; correct password → Hyprland; logout → greeter; power buttons; touch — `greeter-checks.sh greeter sessions power` 12 PASS and `verify-greeter.sh` 83/83 PASS in a session started through the greeter; reports in `docs/reports/`
- [x] Draft `dependencies/greeter.txt`, `config/quickshell/` (greeter part) — plus `greeter.sh`, `verify-greeter.sh`, `greeter-checks.sh`, wired into `install.sh` and `verify.sh`

**Exit criteria:** LOGIN acceptance criteria all pass — **met** (2026-12-29).

---

## Phase 6 — Shell core

**Status:** done — verified on the Dell Latitude 5300 (2026-12-29, D-112…D-124, [06-shell-core.md](how/06-shell-core.md)): `shell.sh` PASS, `verify-shell.sh` 214 PASS / 0 FAIL, `verify-greeter.sh` 89 PASS / 0 FAIL, full `shell-checks.sh` at commit `2cdbe09` **52 PASS / 0 FAIL / 0 SKIP** — with **MEDIA-1…4 deferred** (the four media answers were not exercised: no MPRIS player is installed yet, D-124) — so the effective verified result is 48 PASS and 4 deferred. Fixed from the device runs: Hyprland `XF86AudioPrevious` keysym (D-119), `BatteryProfile`'s signal-like `onBattery` property (D-120), shared tokens moved inside the shell/greeter config roots (D-121), read-only `implicitHeight` on `Row` in `Tray.qml` plus a stale-deployed-greeter warning in `shell.sh` (D-122), Lua focus dispatchers for workspace/monitor/window, a non-consuming `Escape` global shortcut instead of `HyprlandFocusGrab`, and closing `cliphist delete`'s stdin (D-123). Follow-ups carried forward: MEDIA-1…4 end-to-end verification with the first MPRIS player (D-124; Phase 11 final acceptance); the Arch `quickshell` package was built against Qt 6.12.0 while the system has 6.12.1 — a package rebuild is due (non-blocking)

**Goal:** the Quickshell shell's core: design tokens and shared widgets, bar, launcher, notifications, OSD, overview, cheatsheet, media controls, clipboard history, stats.

**References:** [quickshell.md](what/quickshell.md) — SHELL, BAR, LAUNCH, NOTIF, OSD, OV, CHEAT, MEDIA, CLIP; [design-system.md](what/design-system.md); HOW: [06-shell-core.md](how/06-shell-core.md), D-112…D-124

- [x] Design-system QML token module + shared widget primitives (D-27, DESIGN-2) — `shared/Tokens.js`, `shared/Theme.qml`, `Icon`/`ShellButton`/`Card`/`Switch`/`Slider`/`ListRow` (D-113); greeter switched to the shared module
- [x] Quickshell package + session autostart — stow package `quickshell` (`shell/`, `shared/`, `greeter/`), Hyprland autostart `shell-start.sh` restart loop, `qs -c shell ipc call shell` (D-114)
- [x] Bar: workspace strip, active window, clock, tray, stats, battery/profile indicator (+ hover tooltip, D-178), notification bell, control center button (menu buttons wired in Phase 7) — `BarWindow.qml` + `Bar.qml` modules (BAR-1…6/11…13, D-115); control center/Wi-Fi/Bluetooth/audio/display panels are anchored placeholders until Phase 7
- [x] Fullscreen behaviour: bar hidden and notification popups suppressed to history (BAR-14, NOTIF-6, D-71) — `hasFullscreen` bar hiding, `activeFullscreen` popup suppression (D-115, D-116)
- [x] App launcher (LAUNCH-1…5) + keybind — `Launcher.qml`, Super+Space (D-116)
- [x] Notification daemon + popups + history panel (NOTIF-1…5) + DND toggle state (full CC toggle in Phase 7) — `NotificationPopups.qml`, `NotificationHistory.qml`, `NotificationServer` + `ShellState` (D-116)
- [x] OSD popups + media/brightness/volume keybinds (OSD-1…3) — `Osd.qml`, `hyprland/scripts/media-keys.sh`, keybinds (D-114, D-116)
- [x] Overview / task switcher (OV-1…4) + Super+Tab — `Overview.qml` (D-116)
- [x] Keybind cheatsheet generated from Hyprland config (CHEAT-1…3) — `Cheatsheet.qml` from `hyprctl binds -j` (D-116)
- [x] Media controls widget (MEDIA-1…3; bar module + control center card per D-35) — `MediaBar.qml` + `MediaControls.qml` card component for the Phase 7 control center (D-116)
- [x] Clipboard history UI (CLIP-1…4; backend chosen in HOW) — `Clipboard.qml` backed by `cliphist` with `wl-paste` watchers (D-116)
- [x] Draft `dependencies/shell.txt` — `common/dependencies/shell.txt` (D-117); `shell.sh`, `verify-shell.sh`, `shell-checks.sh` wired into `install.sh`/`verify.sh` (D-118)
- [x] Device runs (2026-12-29): `shell.sh` PASS, `verify-shell.sh` 187 → 189 → 192 → 191 PASS / 4 live FAIL, then 201 PASS / 0 FAIL with the shell running and `verify-greeter.sh` 89 PASS / 0 FAIL; `shell-checks.sh` 49 PASS / 3 interactive FAIL; Hyprland keysym error fixed (D-119); `BatteryProfile` `onBattery` property rename (D-120); imports leaving the config root are blackholed — shared tokens/widgets moved inside the shell and greeter config roots (D-121); `Tray` `Row` read-only `implicitHeight` fixed and `shell.sh` now warns when the deployed greeter is stale (D-122); workspace pills/overview focus use the Lua `hl.dsp.focus` dispatchers, Esc closes bar panels through a non-consuming `Escape` global shortcut (focus grab removed) and `cliphist delete` closes stdin (D-123)
- [x] Device re-run after D-123 (2026-12-29, commit `cc15755`/`71b028b`): `shell.sh` PASS, `verify-shell.sh` 214 PASS / 0 FAIL (all 13 D-123 checks + live checks), `shell-checks.sh bar` 5 PASS (BAR-2, SHELL-2), `shell-checks.sh clipboard overview` 9 PASS (CLIP-2, OV-1…4)
- [x] One full `bash common/scripts/shell-checks.sh` run at the final commit (2026-12-29 12:20, `2cdbe09`, report `2026-12-29-shell-checks.txt`): 52 PASS / 0 FAIL / 0 SKIP — bar 5, launcher 5, notifications 6, osd 5, overview 4, cheatsheet 3, media 4*, clipboard 5, fullscreen 4, evidence 11; *MEDIA-1…4 answered PASS without an MPRIS player and treated as deferred (D-124) — effective 48 PASS, 4 deferred; outcome recorded in [06-shell-core.md](how/06-shell-core.md)

**Exit criteria:** SHELL-1…5, BAR-1…6/11…13, LAUNCH, NOTIF, OSD, OV, CHEAT and CLIP acceptance pass on the Dell (2026-12-29, full `shell-checks.sh` 52/0/0) — **met**; MEDIA-1…4 are **deferred** (no MPRIS player installed yet, D-124) and are verified with the first player in the Phase 11 final acceptance pass.

---

## Phase 7 — Control center and menus

**Status:** done — verified on the Dell Latitude 5300 (2026-12-29, D-125…D-145, [07-control-center.md](how/07-control-center.md)): `verify-control-center.sh` **249 PASS / 0 FAIL**; `control-center-checks.sh` all sections PASS — cc 6/6, wifi 6/6, display 5/5, audio 5/5, bluetooth 4/4, theme 5/5, ocr 3/3, rec 3/3, settings 8/8, evidence 23 PASS; `qml-lint.sh --require-qt` 5/5 (qmllint 0 errors in 49 files, 372 warnings — D-144); `verify-shell.sh` 216/0, `verify-hyprland.sh` 73/0. Fixed from the device runs: `python-pillow` (D-136), pacman preflight (D-137/D-138), matugen `--source-color-index 0` (D-139), QML parse error (D-140), linter (D-141), hyprpaper error reply (D-142), `~` wallpaper folder + recorder diagnostics (D-143), real qmllint baseline with `shared/qmldir` and QML fixes (D-144), UPower percentage fraction / Bluetooth scan start / `display-apply.sh` field separator / hyprpaper 0.8 config / polkit rules dir (D-145). CC-6 **Lock** is deferred to Phase 9 (no hyprlock yet — IDLE-3/IDLE-4)

**Goal:** control center, the Wi-Fi / Bluetooth / display / audio menus, wallpaper/theming, OCR and recording utilities and the in-shell settings UI, fully wired.

**References:** [quickshell.md](what/quickshell.md) — CC, WIFI, DISP, AUDIO, BT, THEME, OCR, REC, SETTINGS; HOW: [07-control-center.md](how/07-control-center.md), D-125…D-145

- [x] Control center: toggles (incl. dark/light theme), sliders, recent notifications, session actions with confirmation — `ControlCenter.qml` inside `PanelHost.qml` (D-126); battery details are the bar indicator tooltip since D-178
- [x] Wi-Fi menu via NetworkManager (incl. inline password prompt) — `WifiMenu.qml` on `Quickshell.Networking`; prompt is the only panel that takes keyboard focus while shown (D-127)
- [x] Display settings via Hyprland output control (DISP-1…5) — `DisplayPage.qml` (Settings → Display since D-327) + `monitors.json` + `display-apply.sh`/`session-apply.sh` via `hyprctl eval hl.monitor` (D-130, D-43)
- [x] Audio menu via PipeWire (AUDIO-1…5) — `AudioMenu.qml` on `Quickshell.Services.Pipewire` (D-129)
- [x] Bluetooth menu via BlueZ (BT-1…4) — `BluetoothMenu.qml` on `Quickshell.Bluetooth` (D-128)
- [x] Wire bar buttons and their state icons (BAR-7…10) — panels open from the existing bar buttons through `PanelHost`; button state icons live (D-126)
- [x] Wallpaper selector + theme switcher: palette generation from wallpaper, dark/light toggle (THEME-1…5) — bundled wallpapers, `matugen` stow package, `theme-apply.sh`, `WallpaperSelector.qml`, `Theme.qml` derived roles + vibrancy; live GTK/Qt appearance (D-131)
- [x] OCR and translation utilities (OCR-1…3) — `ocr.sh`, `TranslationOverlay.qml`, Super+Shift+X and Super+Shift+T (D-132)
- [x] Screen recording UI + indicator (REC-1…3) — `record.sh` (wf-recorder), `RecordingChooser.qml`, `RecordingIndicator.qml`, Super+Shift+R (D-133)
- [x] Settings UI (SETTINGS-1…5) incl. bar style floating pill / solid full-width, theme toggle, touchpad/keyboard, date & time, default apps, About and accessibility pages (D-78, D-81) — `settings.qml` (standalone floating Hyprland window since D-202) + `ShellSettings.qml` + live `Theme.fs`/`motion`/contrast (D-134)
- [x] Device verification on the Dell: `control-center.sh`, `verify-control-center.sh` (249/0), `control-center-checks.sh` (all sections PASS — cc 6/6, wifi 6/6, display 5/5, audio 5/5, bluetooth 4/4, theme 5/5, ocr 3/3, rec 3/3, settings 8/8, evidence 23), `qml-lint.sh --require-qt` 5/5; reports committed and the outcome recorded in [07-control-center.md](how/07-control-center.md)

**Exit criteria:** CC, WIFI, DISP, AUDIO, BT, THEME, OCR, REC, SETTINGS acceptance pass — **met** (2026-12-29); CC-6 Lock is deferred to Phase 9 (hyprlock, IDLE-3/IDLE-4).

---

## Phase 8 — Dock

**Status:** done — verified on the Dell Latitude 5300 (2026-12-29, D-146…D-157, [08-dock.md](how/08-dock.md)): `dock.sh` clean, `verify-dock.sh` **138 PASS / 0 FAIL**, `dock-checks.sh evidence` 8/8 PASS, `qml-lint.sh --require-qt` 5/5 (qmllint 0 errors, 437 warnings — D-152). Live on the Dell: one `quickshell-dock` layer window (1920×168) on the primary display eDP-1, pinned foot + running VS Code with the focus indicator, hover tooltip and right-click menu rendering confirmed from screenshots (D-150). Guided `dock-checks.sh dock` first run (2026-12-29 21:52, commit `1ee0b7d`): DOCK-1, 2, 3, 4, 6, 7 **PASS**, DOCK-5 **FAIL** — a window with no app id at all (Vulkan Cube, `vkcube`) never got a dock entry; fixed in `Dock.qml` (`windowKeyEntry`: app id → exact title match → `win:<address>` per-window key; stale `hoveredKey` cleared when its app disappears; entry-less rows cannot be pinned — **D-153**) and re-verified live on the Dell (vkcube shows its icon, running dot and focus pill; disappears when closed; no `shell.log` errors). Guided re-run (22:18, commit `a86ae6a`, `docs/reports/2026-12-29-dock-checks-dock.txt`): **7 PASS / 0 FAIL / 0 SKIP** (D-154); default pins `["foot","google-chrome","org.kde.dolphin"]` restored in `settings.json`, `shell.log` 0 errors, `verify-dock.sh` 118/0.

**Goal:** bottom auto-hiding dock.

**References:** [quickshell.md](what/quickshell.md) — DOCK-1…7, [apps.md](what/apps.md) for default pins; HOW: [08-dock.md](how/08-dock.md), D-146…D-157

- [x] Dock QML: pinned + running, indicators, hover tooltip, right-click menu, auto-hide, hidden while fullscreen — `common/config/quickshell/.config/quickshell/shell/Dock.qml` + `DockMenuItem.qml`, instantiated in `shell.qml`; tokens in `Tokens.js`; `ShellState.dockMenu`; pins in `ShellSettings` (D-146…D-151)
- [x] Decide default pins — Foot, Google Chrome, Dolphin (`pinnedApps`: `foot`, `google-chrome`, `org.kde.dolphin`; D-146, recorded in [apps.md](what/apps.md); Chrome/Dolphin resolve once Phase 10 packages them — D-149)
- [x] Scripts and checks: `common/scripts/dock.sh`, `verify-dock.sh` (118/0), `dock-checks.sh` (`evidence` 8/8; guided `dock` section), `common/dependencies/dock.txt`, wired into `install.sh` and `verify.sh` (D-152)
- [x] Guided `dock-checks.sh dock` run 1 (2026-12-29 21:52): 6 PASS / 1 FAIL (DOCK-5) → class-less windows fixed (D-153), live re-verified, `verify-dock.sh` 118/0
- [x] Guided `dock-checks.sh dock` re-run on the Dell after D-153 (2026-12-29 22:18, commit `a86ae6a`) — **7 PASS / 0 FAIL / 0 SKIP**, DOCK-1…7 all PASS; default pins restored, `shell.log` 0 errors, `verify-dock.sh` 118/0 (D-154)

**Exit criteria:** DOCK acceptance passes — **met** (2026-12-29).

---

## Phase 9 — Power, idle and lock

**Status:** done — verified on the Dell Latitude 5300 (2026-12-29/30, D-158…D-168, [09-power-idle.md](how/09-power-idle.md)): `power.sh` and `idle.sh` clean; `verify-power.sh` **71/0**, `verify-idle.sh` **95/0**, `verify-control-center.sh` **250/0**, `verify-shell.sh` 216/0; evidence 12/12 + 14/14; threshold service re-apply verified live (100 → 80); `hypridle` started with sleep inhibition until the session locks; `hyprlock` config parsed cleanly in a nested cage session; `qml-lint.sh` 5/5 (0 errors). Guided runs (2026-12-30): run 1 → D-165; run 2 → D-166 (control-center Lock/Suspend PASS); run 3 → IDLE-10 touch PASS, IDLE-11 resume PASS, D-167; **run 4** → `power-checks.sh power` **7 PASS / 0 FAIL / 0 SKIP** (POWER-1…6 incl. low, critical and charger-stops-warning). Lid without/with external display, `systemctl suspend`, control-center Suspend, the power button and the 2/5/15-minute timeline PASS in the earlier runs; IDLE-1…12 and POWER-1…6 all PASS — Phase 9 exit criteria **met**.

**Goal:** power profiles, charge threshold, idle timeline, lock screen, lid behaviour.

**References:** [power.md](what/power.md), [lock-idle.md](what/lock-idle.md); HOW: [09-power-idle.md](how/09-power-idle.md), D-158…D-168

- [x] PPD installed (package and service were installed/enabled in Phase 6 for the bar profile indicator — D-117); profile switch wired to control center/bar (if not done in Phase 7); 80% threshold (D-41) — PPD 0.30, `power-profiles-daemon.service` enabled+active, control center chips + bar profile from Phase 7 verified (D-158)
- [x] Charge threshold service/script for supported hardware (POWER-3…5) — `battery-charge-threshold.service` + `/usr/local/lib/my-arch-linux/battery-charge-threshold.sh` (80 %, boot + after resume, no-op without the sysfs file; re-apply verified 100 → 80, D-159)
- [x] hypridle config (idle timings D-41), hyprlock config/theme (IDLE-4) — hypridle 0.1.8 three listeners 120/300/900 s (D-161); hyprlock 0.9.8 config with generated palette (`hyprlock-colors.conf`), blurred screenshot, clock/date/user, masked field + inline error (D-162)
- [x] Idle inhibitors respected (IDLE-11, D-72); power button locks + suspends (IDLE-12, D-79); low-battery warning (POWER-6, D-80) — `ignore_*_inhibit = false` and no `ignore_inhibit` listener; `HandlePowerKey=suspend`/`HandlePowerKeyLongPress=poweroff`; `BatteryAlert.qml` with thresholds 15 % / 7 % in `settings.json` (D-160, D-163)
- [x] Lock-before-sleep, lid rule (D-41), manual suspend from control center — `before_sleep_cmd = loginctl lock-session` + `inhibit_sleep = 3`; lid switch binds → `lid.sh` with logind `HandleLidSwitch=ignore`; control center Suspend goes through logind (D-161, D-163)
- [x] Scripts and checks: `power.sh`, `idle.sh`, `verify-power.sh`, `verify-idle.sh`, `power-checks.sh`, `idle-checks.sh`, `dependencies/power.txt`, `dependencies/idle.txt`, wired into `install.sh`/`verify.sh` (D-158…D-164)
- [x] Guided checks at the machine: `bash common/scripts/power-checks.sh power` (POWER-1…6 — run 4 **7 PASS / 0 FAIL / 0 SKIP**, D-168) and `bash common/scripts/idle-checks.sh` (lock, idle, lid, sleep — IDLE-1…12; lock 5/0/0, IDLE-10 touch PASS, IDLE-11 resume PASS, lid without/with external display PASS, systemctl suspend PASS, control-center Suspend PASS, power button PASS, 2/5/15-min timeline PASS — all 2026-12-30); D-165…D-167 fixed the control-center Lock/Suspend, the lock-screen touch and the battery-warning dismissal during the runs

**Exit criteria:** POWER and IDLE acceptance pass — **met** (2026-12-30).

---

## Phase 10 — Packaging and reproducibility

**Status:** in progress — AUR helper bootstrap (yay) landed and verified on the Dell (2026-12-30, D-177 supersedes D-169): `common/dependencies/yay.txt`, `common/scripts/yay.sh` installs yay from the AUR (not packaged with the repo) and runs first in `install.sh` before Phase 2, `verify-yay.sh` 14/0 ([10-packaging.md](how/10-packaging.md)); default apps component landed (2027-01-01, D-299): `common/dependencies/apps-aur.txt` (`google-chrome`), `common/scripts/apps.sh` and `verify-apps.sh` wired into `install.sh`/`verify.sh`; the `mimeapps.list` stow package (D-76) is next

**Goal:** the whole setup reproducible from this repo on a fresh Arch install.

**References:** [deployment.md](what/deployment.md)

- [x] AUR helper bootstrap: yay installed from the AUR by the setup (not packaged with the repo) and installed first on the installed system, before Phase 2 (D-177, supersedes D-169)
- [x] Default app package — Google Chrome from the AUR: `common/dependencies/apps-aur.txt`, `common/scripts/apps.sh` (via yay), `verify-apps.sh`, wired into `install.sh` (Phase 10) and `verify.sh`; installed and verified on the Dell (2027-01-01, D-38, D-299)
- [x] Quickshell rebuild for the installed Qt: `common/scripts/rebuild-quickshell.sh`, run last by `install.sh`, checked by `verify-shell.sh` (D-315)
- [ ] Consolidate stow packages, dependency lists and per-component scripts (non-executable; `bash script.sh`)
- [ ] Default app / MIME associations stow package (D-76)
- [ ] Write system scripts (`/etc`, services)
- [ ] Write `docs/how/` notes per phase
- [ ] Dry run: fresh install → follow roadmap scripts → desktop matching the WHAT (reinstall or spare disk where hardware-specific parts can't be virtualised)
- [ ] Confirm every script is idempotent

**Exit criteria:** a fresh machine reaches the full WHAT in roadmap order using only this repo; no manual steps undocumented.

---

## Phase 11 — Polish and final acceptance

**Status:** not started

**Goal:** consistent look and a final pass over the whole WHAT.

- [ ] Theme/palette pass across Hyprland, shell, greeter, hyprlock (D-14) — palette generation parity done (9 schemes, accent override, terminal roles/foot/kitty/OSC sequences, GTK3/4 CSS, Hyprland colours, fuzzel theme, kdeglobals, KDE colour scheme, Konsole scheme, wallpaper path — D-184, D-187); application appearance parity done (adw-gtk3, KDE platform theme, Kvantum MaterialAdw/Colloid, Dolphin/Konsole/kitty configs, browser/editor flags — D-187)
- [ ] Dots-hyprland parity passes, one surface at a time — top bar done (D-170, [06-shell-core.md](how/06-shell-core.md#dots-hyprland-bar-parity-d-170)); control center done (D-172, [07-control-center.md](how/07-control-center.md#dots-hyprland-control-center-parity-d-172)); fonts matched and bundled (D-171, [06-shell-core.md](how/06-shell-core.md#dots-hyprland-font-parity-d-171)); shared Material 3 widgets and control-center/OSD/media components audited and aligned (D-175, [07-control-center.md](how/07-control-center.md#dots-hyprland-widget-parity-review-d-175)); brightness OSD value and slider read matched to dots (D-176, [07-control-center.md](how/07-control-center.md#brightness-osd-value-fix-d-176)); **lock screen done** — in-shell Quickshell lock (WlSessionLock + PAM + material dots + workspace-hiding slide, hyprlock fallback; D-180, [09-power-idle.md](how/09-power-idle.md#in-shell-quickshell-lock-screen-phase-11-d-180)); **session screen done** — full-screen session menu with task manager (`btop`), firmware reboot, hibernate gating, package-manager/download warnings and a dots-style confirmation dialog, opened by Ctrl+Alt+Delete, global shortcuts and the control-center power button (D-181, D-182, [06-shell-core.md](how/06-shell-core.md#session-screen-d-181)); **icon set done** — dots-hyprland icon set bundled in the repo (232 fluent SVGs + 25 distro/brand logos), `BundledIcon`/`Icons` widgets and configurable bar logo `topLeftIcon` (D-186, [06-shell-core.md](how/06-shell-core.md#bundled-icon-set-d-186)); **application appearance done** — adw-gtk3, KDE platform theme, Kvantum MaterialAdw/Colloid, kitty/Konsole/KDE schemes, Dolphin/Konsole/kitty configs, browser/editor flags (D-187, [07-control-center.md](how/07-control-center.md#application-appearance-parity-d-187-phase-11)); **settings UI done** — 8-page dots structure with search/cycling, wallpaper preview, shared app picker and new battery/dock-pin/OCR/state-path controls (D-188), then restyled to the dots settings window — navigation rail with FAB/expand and sliding pill, surfaceContainerLow content card, 600 px pages, page fade/slide and the Config* widget ports (D-189, [07-control-center.md](how/07-control-center.md#settings-ui-styling-parity-d-189-phase-11)), then spacing corrections (D-192) and interaction parity — ripples, hover/active states, animated radii and hover tooltips via shared `Ripple`/`StyledToolTip` (D-193) — then Quick, General and Bar page parity (bar position/screen round corner, audio protection/battery/language/time, unread count/auto-hide/group style/tray/util buttons/workspaces/tooltips — D-195, D-196, D-197), then **Background page parity** — shell-rendered wallpaper replacing hyprpaper, parallax, cookie/digital clock + quote, weather service + widget and lock-screen clock integration (D-201), and **floating settings window** — `settings.qml` is a standalone `ApplicationWindow` launched with `qs -p` and floated by a Hyprland window rule like dots (D-202, [07-control-center.md](how/07-control-center.md#standalone-floating-settings-window-d-202-phase-11)), and **shared widget library done** — every dots `modules/common/widgets` widget ported into `shell/shared/` (143 components, `qmldir`) and the shell surfaces switched to the same widget usage (D-219, [06-shell-core.md](how/06-shell-core.md#shared-widget-library-d-219)) — remaining: shell overlays/menu geometry and greeter
- [ ] Verify MEDIA-1…4 end to end with an MPRIS player (deferred from Phase 6, D-124) and the Arch `quickshell` Qt 6.12.1 rebuild
- [ ] Animations/blur tuned for the Intel iGPU
- [ ] Walk through every acceptance section in `docs/what/*` and tick them
- [ ] Device folders documented for adding a second machine ([hardware/README.md](hardware/README.md))

**Exit criteria:** all WHAT acceptance criteria pass; project documentation reflects the final system.

---

## Phase 12 — Files (Quickshell file manager)

**Status:** decided — WHAT plan and the full feature Q&A are closed
(Q-01…Q-40 → D-247…D-286) — [files.md](what/files.md); no code yet.
D-286: the full feature set (12a–12f) is built and verified while Dolphin stays
installed and the default; 12g performs the switch and the KDE-stack removal.

**Goal:** replace Dolphin with a Quickshell-native file manager that matches
the shell's Material 3 Expressive look — a real Hyprland floating window
(`qs -p files.qml` + window rule, D-249) that runs only while open — and
remove the KDE/Qt theming stack that only Dolphin and Konsole needed.

**References:** [files.md](what/files.md) — FILES-1…FILES-70, Q-01…Q-40;
[design-system.md](what/design-system.md); D-247…D-286, D-49, D-76, D-146

- [x] Close the feature Q&A in [files.md](what/files.md) — Q-01…Q-40 answered
  and recorded as D-247…D-286 (2027-01-01)
- [ ] 12a prototype: `files.qml` standalone window (`qs -p` + window rule, D-249),
  `files-open.sh` toggle, `Super+E` (D-251), `files.desktop` stub; listing helper,
  grid and list views, breadcrumb, open/launch, start at Home (D-253) — read-only
  browsing; measure memory while open (zero while closed)
- [ ] 12b places: sidebar (XDG dirs, bookmarks, devices + MTP (D-254), Trash,
  Recent, Starred — all on by default, D-253), hidden files, refresh, history,
  editable location
- [ ] 12c selection, keyboard navigation, context menus (Open With…, Open in
  Terminal, Copy Path, Properties)
- [ ] 12d operations: new folder/document, rename, copy/cut/paste, copy/move-to,
  trash/restore/empty, delete permanently, symlink, compress/extract,
  conflict/progress dialogs, auto-refresh
- [ ] 12e search (quick filter + deep `rg`/`fd`), thumbnails + cache, preview pane
- [ ] 12f settings dialog inside the Files window (D-282), `ShellSettings` keys +
  `files-state.json` (D-283), icon theme lookup (D-281), scripts folder (D-273),
  `org.freedesktop.FileManager1` helper service (D-284); no launcher results
  (D-285); no `settings.qml` Files page
- [ ] 12g switch: `files.desktop` default for `inode/directory` (D-252, amends
  D-76), dock pin replaces `org.kde.dolphin` (D-252, amends D-146), remove
  Dolphin/Konsole and the KDE stack (D-248) from `hyprland.txt`,
  `hyprland-aur.txt`, the `theme` package and the Dell, checks
  (`dependencies/files.txt`, `files.sh`, `verify-files.sh`, `files-checks.sh`),
  docs, reports

**Exit criteria:** the FILES acceptance in [files.md](what/files.md) passes;
`xdg-open ~` opens Files; Dolphin/Konsole and the KDE/Qt stack are gone from the
repo and the machine; `verify-shell.sh`, `verify-hyprland.sh` and
`verify-control-center.sh` still pass.
