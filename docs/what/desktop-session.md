# Desktop session (Hyprland)

**Status:** core decided; proposed details marked; open: clipboard manager (O-08), screenshot tool (O-09)
**Applies to:** hardware-agnostic core

## Purpose

The graphical session: Hyprland started by greetd at login, its base configuration, inputs, monitor behaviour, session services and the small set of session tools every desktop needs.

## Visual style (whole desktop, D-14)

Dark theme; rounded corners; blurred translucent surfaces; floating popups for menus and panels; subtle animations. A single look across Hyprland decorations, the Quickshell shell, the greeter and hyprlock. Exact colours and palette are chosen during the theme step of the roadmap.

## Requirements

| ID | Requirement |
| --- | --- |
| SESSION-1 | The session is a Hyprland Wayland session named `Hyprland`, started by greetd at login ([login.md](login.md)). It is also startable manually from a TTY before the greeter exists. |
| SESSION-2 | Dynamic tiling with gaps and rounded borders; blur and animations enabled; floating windows styled consistently. No custom layout scripts beyond the keybinds in [keybinds.md](keybinds.md). |
| SESSION-3 | Monitors: the internal laptop display is primary at its preferred mode, scale 1 (exact mode in the device inventory). An external display extends to the right of the laptop by default (D-03); workspaces and the top bar exist on both. |
| SESSION-4 | Input: keyboard layout `us` (D-12); touchpad with tap-to-click (proposed, P-12); touchscreen handled by Hyprland/libinput. No custom touch gestures in v1. |
| SESSION-5 | Session services start automatically with the session: the Quickshell shell, hypridle, the polkit agent, the Hyprland XDG desktop portal, and NetworkManager's secret agent (provided by the shell). |
| SESSION-6 | Polkit authentication (a GUI app asking for an admin password) shows the agent dialog and completes; XDG portals work (file picker, screen sharing, screenshots). |
| SESSION-7 | Screenshots: region, full-screen and active-window capture, each saved as PNG to `~/Pictures/Screenshots/` (proposed) and copied to the clipboard. Keys in [keybinds.md](keybinds.md); tool open (O-09). |
| SESSION-8 | Clipboard: copied text/image history is available from the desktop (tool open, O-08) and wired to a keybind if chosen. |
| SESSION-9 | Exiting Hyprland (logout from the control center) returns to the greeter; a clean session shutdown stops the shell and session services. |
| SESSION-10 | All Hyprland configuration is versioned in this repo and deployed via stow (D-13); the installed config is not edited by hand. |

## Out of scope (v1)

Night light, per-app window rules beyond defaults, scratchpad/special workspaces, window layout scripts, custom touch gestures, screen casting UI.

## Acceptance

- `Hyprland` starts from a TTY, and later from the greeter.
- Two windows tile side by side with gaps/rounding/blur; one window can float and move (Super + drag).
- Plugging in an external monitor extends the desktop to the right without manual steps; unplugging returns to the laptop display.
- Screenshot keybinds save a file and put the image on the clipboard.
- A polkit prompt appears for an admin action; a portal file picker opens.
- Logout returns to the greeter.
