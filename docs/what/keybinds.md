# Keybinds

**Status:** proposed scheme (P-09) — confirm or amend
**Applies to:** hardware-agnostic core

## Purpose

The keyboard shortcut scheme. Main modifier is **Super**; layout is `us` (D-12). All bindings live in the Hyprland config stow package; this table is the reference and is kept in sync with it.

## Requirements

| ID | Requirement |
| --- | --- |
| KEYS-1 | Every action below has exactly one keybinding; the bindings live in the repo's Hyprland config (not hand-edited on the machine). |
| KEYS-2 | Launcher, terminal, control center, notification history, lock and screenshots are all reachable from the keyboard. |
| KEYS-3 | Hardware/media keys adjust volume, microphone mute and brightness with OSD feedback (OSD-1). |
| KEYS-4 | New bindings must be checked against this table for conflicts first. |
| KEYS-5 | No single-modifier-only bindings; nothing that breaks normal Super usage in apps. |

## Shell and session

| Action | Keybind | Notes |
| --- | --- | --- |
| App launcher | Super + Space | toggle; LAUNCH-1 |
| Terminal (foot) | Super + Return | starts `foot` |
| Control center | Super + C | toggle |
| Notification history | Super + N | toggle |
| Lock screen | Super + L | hyprlock (IDLE-3) |
| Screenshot — region | Print | save + clipboard (P-06, SESSION-7) |
| Screenshot — full screen | Super + Print | save + clipboard |
| Screenshot — active window | Super + Shift + Print | save + clipboard |
| Logout / suspend / reboot / shutdown | — | from the control center (CC-6) |

## Windows and workspaces

| Action | Keybind | Notes |
| --- | --- | --- |
| Close active window | Super + Q | |
| Toggle fullscreen | Super + F | |
| Toggle floating | Super + V | |
| Move focus | Super + Arrow keys | left/right/up/down |
| Move window | Super + Shift + Arrow keys | |
| Move window (mouse) | Super + left-drag | |
| Resize window (mouse) | Super + right-drag | |
| Switch workspace | Super + 1…0 | |
| Move window to workspace | Super + Shift + 1…0 | |
| Switch workspace (mouse) | click workspace pill in bar | BAR-2 |

## Hardware / media keys

| Action | Keysym | Notes |
| --- | --- | --- |
| Volume down / up / mute | XF86AudioLowerVolume / XF86AudioRaiseVolume / XF86AudioMute | OSD shown |
| Microphone mute | XF86AudioMicMute | OSD shown |
| Brightness down / up | XF86MonBrightnessDown / XF86MonBrightnessUp | OSD shown |
| Play/pause, next, previous | XF86AudioPlay / XF86AudioNext / XF86AudioPrevious | nice-to-have (needs a player control tool) |

Exact Fn-key mapping (which Fn key emits which keysym) is device-specific — recorded in `hardware/<device>/inventory.md`.

## Acceptance

- Each binding in the tables performs exactly the listed action.
- Super + Space opens the launcher; Super + Return opens foot; Super + L locks; screenshot keys save and copy.
- Volume/mic/brightness keys change the value and show the OSD.
