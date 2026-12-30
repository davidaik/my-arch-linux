# Login UI

**Status:** decided — greetd + Quickshell greeter (D-04); look follows the [design system](design-system.md) (D-17…D-25); power actions confirmed (D-41); no on-screen keyboard (D-50); implemented and verified in [docs/how/05-greeter.md](../how/05-greeter.md) (D-103…D-111)
**Applies to:** common core (touch/fingerprint capability is device-specific)

## Purpose

The system login experience: what greets the user after boot and how it hands over to Hyprland.

## Flow

1. UEFI → systemd-boot → kernel → systemd → greetd (no encryption, D-31).
2. greetd starts the greeter: a graphical UI built in Quickshell.
3. The user picks a session (Hyprland preselected) and enters username + password.
4. PAM authenticates; greetd starts the selected session as that user.
5. Logging out of the session ends Hyprland and returns to the greeter.

## Requirements

| ID | Requirement |
| --- | --- |
| LOGIN-1 | System login is **greetd** with a graphical greeter built in **Quickshell**. It appears after boot on the connected display(s) and replaces the TTY login as the default entry point. |
| LOGIN-2 | Look follows the [design system](design-system.md) (shared tokens: wallpaper-derived palette with dark/light, rounded, blurred/floating, expressive motion). Layout: hostname/branding, user selection, password entry, session selector, power actions. |
| LOGIN-3 | Authentication through PAM with username + password: Enter submits; a wrong password shows an inline error, clears and refocuses the password field, and allows retry. |
| LOGIN-4 | Session selector lists installed Wayland sessions and preselects Hyprland; another session can be chosen before logging in. |
| LOGIN-5 | Keyboard-only operation: type, Tab/arrows to navigate, Enter to log in. Mouse and touch work too; no on-screen keyboard is provided (D-50). |
| LOGIN-6 | Power actions on the greeter: suspend, restart, shutdown (D-41). |
| LOGIN-7 | Successful login starts the selected session as the user with the user's environment; when the session ends greetd regains control. |
| LOGIN-8 | Logging out of Hyprland (control center or Hyprland exit) returns to the greeter — never to a black screen or a TTY. |
| LOGIN-9 | No auto-login (D-04). Locking during a session is the in-shell Quickshell lock screen ([lock-idle.md](lock-idle.md), D-180), not the greeter. |
| LOGIN-10 | No early-boot decryption step: the root filesystem is not encrypted (D-31), so greetd starts directly after systemd. |

## Optional / future

- Fingerprint authentication through PAM (only if the device has a reader; see `docs/hardware/dell-latitude-5300/README.md`, HW-DELL5300-8).
- User avatars.

## Out of scope

Multi-seat, remote login, avatar themes, greeter display-manager switching (SDDM, GDM, …).

## Dependencies (WHAT level)

greetd · Quickshell runtime · PAM. Exact packages are chosen when the phase starts.

## Acceptance

- Cold boot lands on the greeter.
- Wrong password: inline error, still on the greeter, retry works.
- Correct password: Hyprland starts.
- Selecting another installed session starts that session.
- Logout returns to the greeter.
- Suspend / restart / shutdown from the greeter work.
- Keyboard, mouse and touch all usable on the greeter.
