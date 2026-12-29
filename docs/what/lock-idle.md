# Idle and lock

**Status:** decided — hypridle → hyprlock → suspend (D-06); timings and lid behaviour confirmed (D-41); hibernation out of scope (D-32); no on-screen keyboard (D-50); idle inhibitors D-72; power button D-79. Implemented and verified in Phase 9 (D-161…D-163, D-168) — timings 120/300/900 s in `hypr/hypridle.conf`, hyprlock theme from the generated palette, lid rule via Hyprland switch binds + logind drop-in; idle guided checks all PASS on the Dell (2026-12-30); see [09-power-idle.md](../how/09-power-idle.md).
**Applies to:** common core (suspend mechanism per device)

## Purpose

What happens when the laptop is left alone, when the screen is locked manually, and when it suspends.

## Requirements

| ID | Requirement |
| --- | --- |
| IDLE-1 | **hypridle** runs for the whole session and follows the idle timeline (D-41): ~2 min → screens off (DPMS); ~5 min → lock with **hyprlock**; ~15 min → lock if not already locked, then suspend. All timings live in one place in config. |
| IDLE-2 | Any input resets the idle countdown while unlocked. After locking, unlocking requires authentication. |
| IDLE-3 | The session can be locked manually at any time with the keybind (Super+L) and from the control center; both use the same hyprlock screen. |
| IDLE-4 | Lock screen (hyprlock): style follows the [design system](design-system.md) (shared tokens, wallpaper-derived palette, blur, rounded, expressive motion); large clock and date, user name, masked password field; Enter unlocks; a wrong password shows an inline error and refocuses the field. It cannot be dismissed without authenticating. |
| IDLE-5 | Before every suspend the session is locked first (lock-before-sleep) — also for manual suspend from the control center and for lid close — so wake always lands on hyprlock. |
| IDLE-6 | Lid close (D-41): no external display connected → lock + suspend; external display connected → stay awake and display on the external output (internal panel off). |
| IDLE-7 | Suspend and resume work on the device (mechanism recorded in the device inventory); wake via power button / keyboard / opening the lid returns to the lock screen. |
| IDLE-8 | Manual suspend from the control center behaves like idle suspend: lock, then suspend. |
| IDLE-9 | Hibernation is out of scope: swap is zram only (D-32). |
| IDLE-10 | Touch input works on the lock screen; no on-screen keyboard is provided (D-50). |
| IDLE-11 | Idle inhibitors: while an application holds an idle inhibitor (e.g. video playback or a presentation in fullscreen), hypridle does not turn off the screen, lock or suspend; the normal timeline resumes when the inhibitor is released (D-72). |
| IDLE-12 | Power button: pressing the power button locks the session and suspends (same rule as lid close, IDLE-5); holding it for a forced power-off remains firmware/logind behaviour (D-79). |

## Out of scope (v1)

Screensaver video/animation, custom lock-screen media controls, hibernate, lid-close behaviour other than the D-41 rule.

## Acceptance

- Wait through the timeline: screens go off, then hyprlock appears, then the system suspends; any input before locking resets the countdown.
- Wrong lock-screen password stays locked and shows an error; correct one unlocks.
- Super+L and control-center lock show hyprlock immediately.
- Close the lid on battery: system locks and suspends; wake lands on hyprlock.
- Close the lid with an external display attached: session stays awake on the external display.
- Manual suspend from the control center: locks then suspends; wake shows hyprlock.
- `systemctl suspend` from a TTY aside: wake works and returns to the lock screen (because IDLE-5 locks before sleep).
- A fullscreen video holds an idle inhibitor: no blank/lock/suspend during playback; the timeline resumes afterwards.
- Pressing the power button locks the session then suspends.
