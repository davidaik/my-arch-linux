# 09 — Power, idle and lock

**Roadmap phase:** [Phase 9](../roadmap.md#phase-9--power-idle-and-lock)
**Status:** in progress (D-158…D-164) — implemented and automatically verified on the Dell Latitude 5300 (2026-12-29): `power.sh` and `idle.sh` clean, `verify-power.sh` **63 PASS / 0 FAIL**, `verify-idle.sh` **92 PASS / 0 FAIL** (after the PAM check was relaxed to accept the package-shipped `/etc/pam.d/hyprlock`), `power-checks.sh evidence` 12/12, `idle-checks.sh evidence` 14/14, threshold service re-apply verified (set 100 → service run → 80), hypridle started with sleep inhibition until the session locks, hyprlock config parses cleanly in a nested cage session. Guided checks (`power-checks.sh power`, `idle-checks.sh lock idle lid sleep` — wrong password, timeline waits, lid, power button, suspend/resume) are **pending a run by the user at the machine**.

This note records how power profiles, the charge-threshold service, the low-battery warning, the idle timeline, the lock screen and the lid/power-button rule were built, and the scripts and checks that cover POWER-1…6 and IDLE-1…12.

## Files

| File | Role |
| --- | --- |
| [`common/dependencies/power.txt`](../../common/dependencies/power.txt) | POWER packages: `power-profiles-daemon`, `upower`, `libnotify` (D-158) |
| [`common/dependencies/idle.txt`](../../common/dependencies/idle.txt) | IDLE packages: `hypridle`, `hyprlock` (D-161, D-162) |
| [`common/scripts/power.sh`](../../common/scripts/power.sh) | Phase 9 power installer (D-158): installs the power packages, enables `upower`/`power-profiles-daemon`, installs the threshold script + unit (D-159), ensures the low-battery thresholds in `settings.json` (D-160), restows `quickshell`; report `docs/reports/<date>-power.txt` |
| [`common/scripts/idle.sh`](../../common/scripts/idle.sh) | Phase 9 idle/lock installer (D-161…D-163): installs `hypridle`/`hyprlock`, restows `hypr`, writes the logind drop-in, ensures `/etc/pam.d/hyprlock`, generates the hyprlock palette file; report `docs/reports/<date>-idle.txt` |
| [`common/config/hypr/.config/hypr/hypridle.conf`](../../common/config/hypr/.config/hypr/hypridle.conf) | Idle timeline 120 / 300 / 900 s, lock-before-sleep, idle inhibitors, `inhibit_sleep = 3` (D-161) |
| [`common/config/hypr/.config/hypr/hyprlock.conf`](../../common/config/hypr/.config/hypr/hyprlock.conf) | Lock screen (blurred screenshot, clock/date/user, masked input field, inline error, expressive motion) — sources the generated palette (D-162) |
| [`common/config/hypr/.config/hypr/scripts/idle-dpms.sh`](../../common/config/hypr/.config/hypr/scripts/idle-dpms.sh) | Turns displays off/on via the Hyprland Lua `hl.dsp.dpms` dispatcher (D-161) |
| [`common/config/hypr/.config/hypr/scripts/lid.sh`](../../common/config/hypr/.config/hypr/scripts/lid.sh) | Lid rule (D-163): external display → stay awake on external + internal panel off; otherwise lock + suspend |
| [`common/config/hypr/.config/hypr/modules/keybinds.lua`](../../common/config/hypr/.config/hypr/modules/keybinds.lua) | Phase 9 binds: Super+L (`loginctl lock-session`, "Shell: lock screen") and the two `switch:*:Lid Switch` binds ("Power: lid closed/opened", `locked = true`) |
| [`common/config/hypr/.config/hypr/modules/autostart.lua`](../../common/config/hypr/.config/hypr/modules/autostart.lua) | Starts `hypridle` with the session (D-161) |
| [`common/config/hypr/.config/hypr/scripts/theme-apply.sh`](../../common/config/hypr/.config/hypr/scripts/theme-apply.sh) | Generates `~/.config/quickshell-state/hyprlock-colors.conf` from the active dark/light palette + high contrast (D-162) |
| [`common/config/quickshell/.config/quickshell/shell/BatteryAlert.qml`](../../common/config/quickshell/.config/quickshell/shell/BatteryAlert.qml) | Low-battery warning at the low and critical thresholds (POWER-6, D-160) |
| [`common/config/quickshell/.config/quickshell/shell/ShellSettings.qml`](../../common/config/quickshell/.config/quickshell/shell/ShellSettings.qml) | `batteryLowThreshold` (15) / `batteryCriticalThreshold` (7) in `settings.json` (D-160) |
| [`common/config/quickshell/.config/quickshell/shell/shell.qml`](../../common/config/quickshell/.config/quickshell/shell/shell.qml) | Instantiates `BatteryAlert {}` |
| [`common/scripts/verify-power.sh`](../../common/scripts/verify-power.sh), [`common/scripts/power-checks.sh`](../../common/scripts/power-checks.sh) | Automated verification (63 checks) and the checks script (`evidence` automated + guided `power` section) |
| [`common/scripts/verify-idle.sh`](../../common/scripts/verify-idle.sh), [`common/scripts/idle-checks.sh`](../../common/scripts/idle-checks.sh) | Automated verification (92 checks) and the checks script (`evidence` automated + guided `lock`, `idle`, `lid`, `sleep` sections) |
| [`install.sh`](../../install.sh), [`verify.sh`](../../verify.sh) | Phase 9 runs after Phase 8 (`power.sh`, `idle.sh`) and is verified after Phase 8 (`verify-power.sh`, `verify-idle.sh`), before the QML lint |

## Decisions (D-158…D-164)

Full text in the [decision register](../what/decisions.md). Summary:

| Decision | Choice |
| --- | --- |
| D-158 | Power component: `power.txt` (`power-profiles-daemon`, `upower`, `libnotify`), `power.sh` (packages, services enabled+active, threshold service, thresholds in `settings.json`, restow `quickshell`); PPD switching and the bar/CC indicators from Phases 6/7 are verified, not rebuilt (POWER-1/2) |
| D-159 | Charge-threshold service: `/usr/local/lib/my-arch-linux/battery-charge-threshold.sh` (LIMIT=80, walks `BAT*`, writes only when different, exit 0) + `/etc/systemd/system/battery-charge-threshold.service` (oneshot, `ConditionPathExistsGlob`, `After=`/`WantedBy=` multi-user + suspend/hibernate/hybrid-sleep/suspend-then-hibernate) |
| D-160 | Low-battery warning: `BatteryAlert.qml` in the shell root; thresholds in `ShellSettings` (`batteryLowThreshold` 15, `batteryCriticalThreshold` 7, one place in `settings.json`); one warning per level at low then critical through `notify-send` (shell notification server/history, DND/fullscreen respected); charging or going above low re-arms |
| D-161 | hypridle: three listeners 120/300/900 s (D-41), `lock_cmd = pidof hyprlock \|\| hyprlock`, `before_sleep_cmd = loginctl lock-session`, `after_sleep_cmd = idle-dpms.sh on`, all inhibitor flags false (D-72), `inhibit_sleep = 3`; `idle-dpms.sh` via `hl.dsp.dpms`; hypridle autostart; Super+L bind; per-monitor DPMS probing findings |
| D-162 | hyprlock: config with `source = ~/.config/quickshell-state/hyprlock-colors.conf`, blurred screenshot, clock/date/user labels, masked input field with inline error (`fail_timeout = 2500`), design-system motion curves; `theme-apply.sh` writes the palette variables from the active palette (+ high contrast); the package-shipped `/etc/pam.d/hyprlock` is used as-is |
| D-163 | Lid and power button: logind drop-in `/etc/systemd/logind.conf.d/90-my-arch-linux.conf` (HandleLidSwitch*=ignore, HandlePowerKey=suspend, HandlePowerKeyLongPress=poweroff — D-79); Hyprland `switch:on/off:Lid Switch` binds → `lid.sh` (external display → external on + internal panel off; otherwise lock + suspend); marker file restores the internal panel on lid open |
| D-164 | Phase 9 verification plumbing and device run: the six scripts, install/verify wiring, live evidence (verify-power 63/0, verify-idle 92/0, evidence 12/12 + 14/14, threshold re-apply, nested-cage hyprlock parse check), no regressions (verify-shell 216/0, CC 249/0, hyprland 73/0, dock 138/0, qml-lint 5/5, 0 errors / 446 warnings), guided checks pending the user |

## State files

| File / system | Owner | Content |
| --- | --- | --- |
| `~/.config/quickshell-state/settings.json` → `batteryLowThreshold`, `batteryCriticalThreshold` | `ShellSettings.qml`, `power.sh` (defaults) | low/critical warning thresholds in percent (defaults 15 / 7) |
| `~/.config/quickshell-state/hyprlock-colors.conf` | `theme-apply.sh` | `$lock*` hyprlang colour variables from the active palette |
| `~/.config/quickshell-state/lid-internal-off` | `lid.sh` | marker: the lid rule turned the internal panel off (removed on lid open) |
| `/etc/systemd/logind.conf.d/90-my-arch-linux.conf` | `idle.sh` | system file: lid ignored by logind, power button = suspend, long press = poweroff |
| `/usr/local/lib/my-arch-linux/battery-charge-threshold.sh`, `/etc/systemd/system/battery-charge-threshold.service` | `power.sh` | threshold script and unit |

## How it behaves

- **Power profiles (POWER-1/2):** PPD is the only profile manager (`tlp`/`auto-cpufreq` absent). The control center chips set `PowerProfiles.profile` (Phase 7, D-126); the bar indicator (`BatteryProfile.qml`) reads `PowerProfiles.profile` and updates live.
- **Charge threshold (POWER-3/5, D-41, D-159):** `battery-charge-threshold.service` runs at boot and is wanted by `suspend.target`, `hibernate.target`, `hybrid-sleep.target` and `suspend-then-hibernate.target`, so it re-applies 80 % after every resume. On a battery without `charge_control_end_threshold` the unit's `ConditionPathExistsGlob` skips it entirely and the script itself exits 0 — a no-op. Verified live on the Dell: writing 100 to `BAT0/charge_control_end_threshold` and starting the unit returned it to 80.
- **Low-battery warning (POWER-6, D-80, D-160):** `BatteryAlert.qml` watches `UPower.displayDevice` while discharging. At the low threshold it sends one notification ("Low battery", "N% remaining — connect the charger", normal urgency) and at the critical threshold one more ("Battery critical", critical urgency). Charging or rising above the low threshold re-arms the warning. Both thresholds live in `settings.json` (the one place) and are read through `ShellSettings`; `power.sh` adds the defaults and `control-center.sh`/`dock.sh` write them for new setups.
- **Idle timeline (IDLE-1/2, D-41, D-161):** all timings in `~/.config/hypr/hypridle.conf`: 120 s → `idle-dpms.sh off` (displays off; the listener's `on-resume` runs `idle-dpms.sh on` and any input resets the countdown), 300 s → `loginctl lock-session` → `lock_cmd` starts `hyprlock`, 900 s → `systemctl suspend` (and `before_sleep_cmd` always locks first). Hyprland 0.57 probes: `hl.dsp.dpms({ action = "disable" })` turns every monitor off; a per-monitor call `hl.dsp.dpms({ monitor = "eDP-1", action = ... })` works, but an **unknown** monitor name falls back to all monitors — `lid.sh` therefore checks that the internal monitor exists before using a per-monitor call.
- **Idle inhibitors (IDLE-11, D-72):** `ignore_dbus_inhibit`, `ignore_systemd_inhibit` and `ignore_wayland_inhibit` stay `false` and no listener overrides them (`ignore_inhibit` absent), so a video player or `systemd-inhibit --what=idle` pauses the whole timeline until released.
- **Lock screen (IDLE-2/3/4/10, D-162):** Super+L, the control center Lock button, the 5-minute listener and before-sleep all go through `loginctl lock-session`; hypridle's `lock_cmd` runs hyprlock. The lock surface is `ext-session-lock` (cannot be dismissed without authenticating; Esc clears the buffer). `hyprlock.conf` sources the generated palette (wallpaper-derived primary/error/surface, dark/light, high contrast), shows a blurred screenshot (3 passes, size 10), a large `$TIME` clock in Space Grotesk, a date label refreshed every minute, `$USER`, and a masked rounded input field (17 radius, Rubik) with `fail_text` showing the attempts after a wrong password and `fail_timeout = 2500` resetting the field. Motion uses the design-system curves (emphasizedDecel for entering, expressiveEffects for exit/dots). No on-screen keyboard (D-50). The `hyprlock` Arch package ships `/etc/pam.d/hyprlock` (`auth include login`, which includes `pam_faillock`); `idle.sh` leaves it alone and only writes the same content when missing. Arch's `pam_faillock` defaults apply (3 failures → 10-minute timeout shared with sudo/login) — the guided script notes this before the wrong-password test.
- **Lock before sleep (IDLE-5/7/8/12, D-161):** every suspend path (`systemctl suspend` from the shell, the 15-minute listener, lid close, the power button, a TTY) reaches logind, which emits `PrepareForSleep`; hypridle's `before_sleep_cmd = loginctl lock-session` asks for the lock and `inhibit_sleep = 3` holds the suspend until hyprlock has the session locked (startup log: *Sleep inhibition enabled - inhibiting until the wayland session gets locked*). `after_sleep_cmd` turns the displays back on so wake does not need a second keypress.
- **Lid rule (IDLE-6, D-41, D-163):** logind's own lid handling is disabled in the drop-in, so Hyprland's `switch:*:Lid Switch` binds (marked `locked = true`) run `lid.sh`: with an external monitor present (any non-`eDP-1` output that is not disabled) it enables the external output, turns the internal panel off with per-monitor DPMS and writes the marker; otherwise it runs `loginctl lock-session` + `systemctl suspend`. Opening the lid re-enables the internal panel if the marker exists. The lid switch is reported by Hyprland as *Lid Switch* (`hyprctl devices`).
- **Power button (IDLE-12, D-79, D-163):** `HandlePowerKey=suspend` in the drop-in; the same `PrepareForSleep` path locks before sleeping; `HandlePowerKeyLongPress=poweroff` keeps the forced power-off with firmware/logind.
- **Lid/Power in the cheatsheet:** the binds carry "Power: lid closed" / "Power: lid opened" descriptions; Super+L carries "Shell: lock screen" (CHEAT-1/2 categories unchanged).

## Verification

`verify-power.sh` (63 PASS / 0 FAIL on the Dell, 2026-12-29) checks: dependency list and packages; PPD available, three profiles, valid active profile, unit enabled/active, no TLP/auto-cpufreq; upower unit; control center/bar profile wiring; threshold script contents and permissions, unit contents (Wants/After/ConditionPathExistsGlob), enabled state and boot/resume wants links, the live `BAT0` value = 80; bar and control center battery details (percentage, state, time to empty/full, charge limit); `BatteryAlert.qml` patterns (UPower source, ×100 scaling, thresholds from `ShellSettings`, both warning titles, charger hint, critical urgency, one warning per level, re-arm on charging); `ShellSettings` defaults/load/persist; shell root instantiation; `settings.json` thresholds; stow links; services active; shell IPC and clean `shell.log`.

`verify-idle.sh` (92 PASS / 0 FAIL on the Dell) checks: dependency list and packages; stow links for all six idle config files; hypridle autostart, three listeners and their commands, idle-dpms dispatch; lock-before-sleep lines and `inhibit_sleep = 3`; inhibitor flags and no `ignore_inhibit`; Super+L bind and description; control center lock path; hyprlock config (palette `source`, screenshot background, blur 3/10, `$TIME`, Space Grotesk, minute-refreshed date, `$USER`, input-field 17/Rubik, palette colours, `fail_text`, `fail_timeout`, `fade_on_empty = false`, motion curves, no OSK, not `hide_input`); `theme-apply.sh` palette writer and the generated variables; PAM service with login/system-auth; lid binds and `lid.sh` branches (external detection, per-monitor disable/enable, lock+suspend, unknown-monitor guard, marker); logind drop-in lines **and** the live logind properties; live session: Hyprland reachable, no config errors, hypridle running, hyprlock not running, the three live binds, session unlocked.

`power-checks.sh` (`evidence` 12/12 PASS; guided `power` section for POWER-1…6 with a temporary threshold change that is restored on exit) and `idle-checks.sh` (`evidence` 14/14 PASS; guided `lock`/`idle`/`lid`/`sleep` sections; the `idle` section starts a `systemd-inhibit --what=idle` stand-in for the IDLE-11 test for ~7 minutes, released on exit).

Config parse evidence without locking the real session: `hypridle -v` printed the three registered rules and *Sleep inhibition enabled - inhibiting until the wayland session gets locked*; `hyprlock -v` inside a nested `cage` session parsed the config with no "Config has errors" and stopped only at `Couldn't bind to ext-session-lock-v1` (cage does not implement the protocol).

## Outcome (device run 2026-12-29)

| Check | Result | Report |
| --- | --- | --- |
| `power.sh` | clean — packages up to date, upower/PPD enabled+active, threshold service installed and enabled, thresholds added (`15`/`7`), quickshell restowed | `docs/reports/2026-12-29-power.txt` |
| `idle.sh` | clean — hypridle 0.1.8 + hyprlock 0.9.8 installed, hypr restowed, logind drop-in written and reloaded, `/etc/pam.d/hyprlock` kept (package), palette file generated | `docs/reports/2026-12-29-idle.txt` |
| `verify-power.sh` | **63 PASS / 0 FAIL** | `docs/reports/2026-12-29-verify-power.txt` |
| `verify-idle.sh` | **92 PASS / 0 FAIL** (first run 91/1: the check required `system-auth` but the package ships `include login` — check relaxed, D-164) | `docs/reports/2026-12-29-verify-idle.txt` |
| `power-checks.sh evidence` | 12 PASS / 0 FAIL / 0 SKIP | `docs/reports/2026-12-29-power-checks-evidence.txt` |
| `idle-checks.sh evidence` | 14 PASS / 0 FAIL / 0 SKIP | `docs/reports/2026-12-29-idle-checks-evidence.txt` |
| Threshold re-apply | `charge_control_end_threshold` set to 100 → `systemctl start battery-charge-threshold.service` → 80 (exit 0) | (in the run above) |
| Regressions | `verify-shell.sh` 216/0, `verify-control-center.sh` 249/0, `verify-hyprland.sh` 73/0, `verify-dock.sh` 138/0, `qml-lint.sh --require-qt` 5/5 (1 new file, qmllint 0 errors, 446 warnings — D-158 baseline 437 + 9 from BatteryAlert.qml) | refreshed reports |

Live observations on the Dell: `hypridle` runs with the three listeners and sleep inhibition until locked; Hyprland reload registers "Shell: lock screen" (key `L`) and both lid switch binds translated with `locked = true`; logind live properties after the HUP read `HandleLidSwitch=ignore`, `HandleLidSwitchExternalPower=ignore`, `HandleLidSwitchDocked=ignore`, `HandlePowerKey=suspend`, `HandlePowerKeyLongPress=poweroff`; the shell restarted without errors and loads `BatteryAlert.qml`.

## Remaining follow-ups

- Run the guided checks at the machine: `bash common/scripts/power-checks.sh power` (POWER-1…6, including the low/critical warning while discharging) and `bash common/scripts/idle-checks.sh` (`lock` IDLE-2/3/4/10 — remember `pam_faillock`: one wrong password only; `idle` IDLE-1/11 with the 2/5/15-minute waits and the inhibitor stand-in; `lid` IDLE-6/7 closed with and without an external display; `sleep` IDLE-5/8/12 manual suspend, `systemctl suspend`, power button) — then record the results here and close Phase 9.
- The lid rule was not exercised with a real external monitor yet (IDLE-6); the per-monitor DPMS fallback guard is in place from the probing in D-161.
- D-163/D-164: the guided `lid` test leaves the internal panel off only while the lid is closed (marker file); if a test is interrupted, `bash ~/.config/hypr/scripts/lid.sh opened` clears it.
