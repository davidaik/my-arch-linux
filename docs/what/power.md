# Power management

**Status:** decided (D-05); threshold 80% confirmed (D-41); low-battery warning (D-80). Implemented and verified in Phase 9 (D-158…D-160, D-168) — charge-threshold service at boot and after resume, low-battery warning thresholds 15 % / 7 % in `~/.config/quickshell-state/settings.json`; `power-checks.sh power` 7/0/0 on the Dell (2026-12-30); see [09-power-idle.md](../how/09-power-idle.md).
**Applies to:** common core (threshold support is device-specific)

## Purpose

How the laptop's power profiles and battery charging are managed and shown.

## Requirements

| ID | Requirement |
| --- | --- |
| POWER-1 | **power-profiles-daemon (PPD)** is the single power-profile manager — no TLP and no other tool managing the same knobs. Profiles: power-saver, balanced, performance; the active profile is always what PPD reports. |
| POWER-2 | The active profile can be switched from the control center ([quickshell.md](quickshell.md)); the bar indicator shows the current profile. Persistence follows PPD's own behaviour. |
| POWER-3 | Battery charge threshold: on any battery exposing `/sys/class/power_supply/<BAT>/charge_control_end_threshold`, the configured limit (80% by default, D-41; chosen in Settings, POWER-10) is applied automatically at boot, and re-applied after resume if the firmware resets it. On hardware without that file this is a no-op, recorded in the device folder. |
| POWER-4 | The bar shows battery percentage, charging/discharging state and the active PPD profile. Hovering the bar's battery indicator shows a tooltip with the state, time to empty/full when available, the charge/discharge rate and battery health (D-178, D-344). The control center has no battery card. |
| POWER-5 | Applying the threshold requires no manual action each boot — it is done by a system service/script owned by this repo (HOW decided in Phase 9). |
| POWER-6 | Low-battery warning (D-80): the shell shows a notification at a low battery threshold and again at a critical threshold, warning to connect the charger; thresholds are configurable in one place (defaults decided in HOW — 15 % low, 7 % critical, `settings.json`, D-160). |
| POWER-7 | Settings → Power switches the power mode and can set one mode for plugged in and one for battery. They are applied when the power source changes; a mode picked by hand stays until then. Default: do not change (D-342). |
| POWER-8 | Optional: switch to power-saver at a chosen battery level. The earlier mode returns when the charger is connected (D-342). |
| POWER-9 | Settings → Power shows battery level and state, time left or until full, power use and health, and holds the battery warnings (D-342). |
| POWER-10 | The charge limit can be changed or turned off in Settings without a password. On a battery with charging modes the limit also selects `Custom`, without which Dell firmware ignores it (D-343). |

## Out of scope

TLP, fan control, undervolting, CPU governor tuning, custom suspend hooks beyond [lock-idle.md](lock-idle.md).

## Device notes (link, not content)

Threshold support and the actual battery supply name (`BAT0`/`BAT1`) are recorded per device, e.g. [hardware/dell-latitude-5300/README.md](../hardware/dell-latitude-5300/README.md) (HW-DELL5300-5).

## Acceptance

- `powerprofilesctl` lists the three profiles; switching in the control center changes the PPD profile and is reflected in the bar.
- If the battery exposes a threshold: after a reboot the value equals the configured limit; if unsupported, the device doc says so and nothing fails.
- The bar battery indicator and its hover tooltip match `/sys/class/power_supply/` / `upower`.
- At the low-battery threshold a notification appears; connecting the charger stops the warning.
- With the charge limit on, charging stops at the limit, and it is still set after a reboot.
- Plugging the charger in or out switches to the mode chosen for that source.
