# Keybinds

**Status:** decided — Super-based scheme confirmed (D-44); new-feature bindings confirmed (D-37); screenshots (D-42); direct window switcher (D-73); toggle-floating moved to Super+Alt+Space because Super+V is clipboard history (D-93); session screen on Ctrl + Alt + Delete (D-181)
**Applies to:** common core

## Purpose

The keyboard shortcut scheme. Main modifier is **Super**; layout is `us` (D-12). All bindings live in the Hyprland config stow package; this table is the reference and is kept in sync with it.

## Requirements

| ID | Requirement |
| --- | --- |
| KEYS-1 | Every action below has exactly one keybinding; the bindings live in the repo's Hyprland config (not hand-edited on the machine). |
| KEYS-2 | Launcher, terminal, control center, calendar and notifications, lock and screenshots are all reachable from the keyboard. |
| KEYS-3 | Hardware/media keys adjust volume, microphone mute and brightness with OSD feedback (OSD-1). |
| KEYS-4 | New bindings must be checked against this table for conflicts first. |
| KEYS-5 | No single-modifier-only bindings; nothing that breaks normal Super usage in apps. |

## Shell and session

| Action | Keybind | Notes |
| --- | --- | --- |
| App launcher | Super + Space | toggle; LAUNCH-1 |
| Terminal (foot) | Super + Return | starts `foot` |
| Files | Super + E | opens/focuses the Quickshell Files window via `files-open.sh` (FILES-60, D-251) |
| Control center | Super + C | toggles the right sidebar (`quickshell:sidebarRightToggle`; D-204) |
| Calendar and notifications | Super + N | toggle |
| Lock screen | Super + L | in-shell lock screen (IDLE-3, D-180) |
| Overview / task switcher | Super + Tab | toggle (OV-1; D-37) |
| Clipboard history | Super + V | CLIP-2 (D-37) |
| Keybind cheatsheet | Super + / | CHEAT-1 (D-37) |
| Session screen | Ctrl + Alt + Delete | full-screen session menu (SESS-1, D-181) |
| Close open shell panel / overlay | Esc | non-consuming bind to the shell's global shortcut, so the focused app still receives Esc (SHELL-2, D-123); the control-center sidebar also handles Esc inside its loader (D-204) |
| Settings UI | Super + Comma | SETTINGS-5 (D-37) |
| Wallpaper selector | Super + Shift + W | THEME-1 (D-37) |
| Toggle dark / light theme | Ctrl + Super + Shift + D | THEME-3 (D-37) |
| OCR — region → clipboard | Super + Shift + X | OCR-1 (D-37) |
| Translate — region → overlay | Super + Shift + T | OCR-2 (added in Phase 7, D-132) |
| Screen recording | Super + Shift + R | open the chooser / stop an active recording (REC-1/2; D-37, D-133) |
| Screenshot — region | Print | save + clipboard (D-42, SESSION-7) |
| Screenshot — region (alternate) | Super + Shift + S | save + clipboard (D-42) |
| Screenshot — full screen | Super + Print | save + clipboard (D-42) |
| Screenshot — active window | Super + Shift + Print | save + clipboard (D-42) |
| Logout / suspend / reboot / shutdown | — | from the session screen (Ctrl + Alt + Delete or the control center power button, SESS-1, CC-6); destructive actions ask for confirmation (D-182) |

## Windows and workspaces

| Action | Keybind | Notes |
| --- | --- | --- |
| Close active window | Super + Q | |
| Window switcher | Alt + Tab | cycle windows; Shift + Alt + Tab reverse (D-73) |
| Toggle fullscreen | Super + F | |
| Toggle floating | Super + Alt + Space | D-93 (Super+V is clipboard history) |
| Move focus | Super + Arrow keys | left/right/up/down |
| Move window | Super + Shift + Arrow keys | |
| Move window (mouse) | Super + left-drag | middle-drag does the same (dots parity, D-240) |
| Resize window (mouse) | Super + right-drag | |
| Resize tiled split (mouse) | left-drag the border / gap between two tiled windows | `general.resize_on_border = true`, no modifier needed (D-240) |
| Switch workspace | Super + 1…0 | on the focused monitor; each monitor has its own 1–10 (D-330) |
| Move window to workspace | Super + Shift + 1…0 | on the same monitor (D-330) |
| Switch workspace (mouse) | click workspace pill in bar | BAR-2 |

## Hardware / media keys

| Action | Keysym | Notes |
| --- | --- | --- |
| Volume down / up / mute | XF86AudioLowerVolume / XF86AudioRaiseVolume / XF86AudioMute | OSD shown |
| Microphone mute | XF86AudioMicMute | OSD shown |
| Brightness down / up | XF86MonBrightnessDown / XF86MonBrightnessUp | OSD shown |
| Media: play/pause, next, previous | XF86AudioPlay / XF86AudioPause / XF86AudioNext / XF86AudioPrev | controls the active MPRIS player (MEDIA-2) |

Exact Fn-key mapping (which Fn key emits which keysym) is device-specific — recorded in `docs/hardware/<device>/inventory.md`.

## Laptop lid

The lid switch is not a keybind in the table above but follows the same rule: the Hyprland config owns it (`switch:on:Lid Switch` / `switch:off:Lid Switch` → `hypr/scripts/lid.sh`, logind `HandleLidSwitch=ignore`) so the D-41 rule can look at the connected displays (IDLE-6, D-163). The power button is handled by logind (`HandlePowerKey=suspend`, D-79) unless Settings → Power selects another action, which the `XF86PowerOff` bind runs through `hypr/scripts/power-button.sh` (D-342).

## Acceptance

- Each binding in the tables performs exactly the listed action.
- Super + Space opens the launcher; Super + Return opens foot; Super + E opens Files; Super + L locks; screenshot keys (Print, Super+Shift+S, Super+Print, Super+Shift+Print) save to `~/Pictures/Screenshots/` and copy to the clipboard.
- Super + Tab opens the overview; Super + V opens clipboard history; Super + / opens the cheatsheet; Super + Comma opens settings; Super + Shift + W opens the wallpaper selector; Ctrl + Super + Shift + D toggles dark/light; Super + Shift + X starts OCR; Super + Shift + T translates a region; Super + Shift + R opens the recording chooser or stops an active recording.
- Volume/mic/brightness keys change the value and show the OSD; play/pause/next/previous control the active player.
- Alt + Tab cycles windows and Shift + Alt + Tab reverses.
- Esc closes an open bar panel or overlay and still reaches the focused app (SHELL-2, D-123).
- Ctrl + Alt + Delete opens the session screen; Esc or clicking anywhere closes it (SESS-1, D-181).
- No two bindings conflict.
