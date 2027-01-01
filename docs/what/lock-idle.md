# Idle and lock

**Status:** decided — hypridle → lock screen → suspend (D-06); timings and lid behaviour confirmed (D-41); hibernation out of scope (D-32); no on-screen keyboard (D-50); idle inhibitors D-72; power button D-79. Implemented and verified in Phase 9 (D-161…D-163, D-168) — timings 120/300/900 s in `hypr/hypridle.conf`, lock screen themed from the generated palette, lid rule via Hyprland switch binds + logind drop-in; idle guided checks all PASS on the Dell (2026-12-30); see [09-power-idle.md](../how/09-power-idle.md). **In-shell lock screen (Phase 11, D-180):** the lock is now a Quickshell `WlSessionLock` surface inside the shell process (dots-hyprland lock parity), with the hyprlock config kept as the fallback when the shell is not running.
**Applies to:** common core (suspend mechanism per device)

## Purpose

What happens when the laptop is left alone, when the screen is locked manually, and when it suspends.

## Requirements

| ID | Requirement |
| --- | --- |
| IDLE-1 | **hypridle** runs for the whole session and follows the idle timeline (D-41): ~2 min → screens off (DPMS); ~5 min → lock with the lock screen; ~15 min → lock if not already locked, then suspend. These are the defaults; the timings are settings (IDLE-13). |
| IDLE-2 | Any input resets the idle countdown while unlocked. After locking, unlocking requires authentication. |
| IDLE-3 | The session can be locked manually at any time with the keybind (Super+L) and from the session screen (Lock tile; Ctrl+Alt+Delete or the control center power button — SESS-1, CC-6, D-182); both use the same lock screen. |
| IDLE-4 | Lock screen (in-shell Quickshell `WlSessionLock`, D-180; hyprlock available as fallback and as the selectable primary backend via `lockUseHyprlock` — D-205; optional launch on startup and keyring unlock; style configurable — D-205): style follows the [design system](design-system.md) (shared tokens, wallpaper-derived palette, blur, rounded, expressive motion); two designs chosen in Settings → Lock Screen (D-336, D-337) — Horizon (default) and Cookie window — each with its own background (desktop, wallpaper, image from a picker (D-338) or colour, blur, dimming), and switches for date, user, layout, battery and power buttons; large clock and date, avatar/user name, keyboard layout, battery; masked password field with material-shape dots (or native glyphs when `materialShapeChars` is off); Caps Lock hint; a wrong password shows an inline error ("Wrong password — try again (N)") with error shake and refocuses the field; sleep button; power and reboot buttons that require the password before acting when `requirePasswordToPower` is enabled (default off like dots — D-205); Enter unlocks; it cannot be dismissed without authenticating. While locked the desktop workspace is moved to a hidden workspace (slid out of view) and restored on unlock. |
| IDLE-5 | Before every suspend the session is locked first (lock-before-sleep) — also for manual suspend from the session screen and for lid close — so wake always lands on the lock screen. |
| IDLE-6 | Lid close (D-41): no external display connected → lock + suspend by default (IDLE-14); external display connected → stay awake and display on the external output (internal panel off). |
| IDLE-7 | Suspend and resume work on the device (mechanism recorded in the device inventory); wake via power button / keyboard / opening the lid returns to the lock screen. |
| IDLE-8 | Manual suspend from the session screen behaves like idle suspend: lock, then suspend. |
| IDLE-9 | Hibernation is out of scope on this machine: swap is zram only (D-32). The session screen only offers its Hibernate tile when a real swap and a `disk` target in `/sys/power/state` exist (D-181). |
| IDLE-10 | Touch input works on the lock screen; no on-screen keyboard is provided (D-50). |
| IDLE-11 | Idle inhibitors: while an application holds an idle inhibitor (e.g. video playback or a presentation in fullscreen), hypridle does not turn off the screen, lock or suspend; the normal timeline resumes when the inhibitor is released (D-72). |
| IDLE-12 | Power button: pressing the power button locks the session and suspends by default (IDLE-5, IDLE-14); holding it for a forced power-off remains firmware/logind behaviour (D-79). |
| IDLE-13 | The three timeouts are set in Settings → Power, separately for plugged in and battery, each from 1 minute to 2 hours or Never. A change applies at once; defaults are those of IDLE-1 (D-342). |
| IDLE-14 | Settings → Power selects what closing the lid does without an external display (suspend, lock and screen off, screen off, nothing) and what the power button does (suspend, lock, session menu, power off, nothing). Suspend is the default for both (D-342). |

## Out of scope (v1)

Screensaver video/animation, custom lock-screen media controls, hibernate, lid-close behaviour with an external display other than the D-41 rule.

## Acceptance

- Wait through the timeline: screens go off, then the lock screen appears, then the system suspends; any input before locking resets the countdown.
- Wrong lock-screen password stays locked (inline error, error shake, field refocused); correct one unlocks.
- Both designs (Horizon, Cookie window) take the password, show the error and Caps Lock hint, and keep the clock readable on a light and a dark wallpaper in both themes (D-336).
- Super+L and the session screen's Lock tile show the lock screen immediately, sliding the desktop workspace away; unlocking slides it back.
- Power and reboot on the lock screen act immediately by default (`requirePasswordToPower` off, like dots); when the setting is enabled they only act after the password is accepted; sleep suspends directly.
- Close the lid on battery: system locks and suspends; wake lands on the lock screen.
- Close the lid with an external display attached: session stays awake on the external display.
- Manual suspend from the session screen: locks then suspends; wake shows the lock screen.
- `systemctl suspend` from a TTY aside: wake works and returns to the lock screen (because IDLE-5 locks before sleep).
- A fullscreen video holds an idle inhibitor: no blank/lock/suspend during playback; the timeline resumes afterwards.
- Pressing the power button locks the session then suspends.
