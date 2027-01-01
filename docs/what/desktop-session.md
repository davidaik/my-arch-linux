# Desktop session (Hyprland)

**Status:** decided — clipboard history D-28, screenshot tool D-51…D-53, display persistence D-43; secrets service D-74; removable media D-77
**Applies to:** common core

## Purpose

The graphical session: Hyprland started by greetd at login, its base configuration, inputs, monitor behaviour, session services and the small set of session tools every desktop needs.

## Visual style (whole desktop, D-14, D-17)

Everything visual follows the [design system](design-system.md): wallpaper-derived Material You palette (dark default, light theme toggle), rounded corners with squircle weighting, blurred translucent surfaces, floating popups for menus and panels, expressive bezier motion. Hyprland window decorations (gaps, borders, blur, shadows, animations, rounding) mirror the design-system tokens via its documented mapping; the Quickshell shell, greeter and hyprlock share the same token module.

## Requirements

| ID | Requirement |
| --- | --- |
| SESSION-1 | The session is a Hyprland Wayland session named `Hyprland`, started by greetd at login ([login.md](login.md)). It is also startable manually from a TTY before the greeter exists. |
| SESSION-2 | Dynamic tiling with gaps, rounded borders, blur and expressive animations per the [design system](design-system.md); floating windows styled consistently. No custom layout scripts beyond the keybinds in [keybinds.md](keybinds.md). |
| SESSION-3 | Monitors: the internal laptop display is primary at its preferred mode, scale 1 (exact mode in the device inventory). An external display extends to the right of the laptop by default (D-03); each has its own workspaces and top bar; the windows of an unplugged display move to the same workspace numbers on the remaining one (D-330). Manual changes made in Settings → Display are saved and persist across reboots (D-43; [quickshell.md](quickshell.md), DISP-5). |
| SESSION-4 | Input: keyboard layout `us` (D-12); touchpad with tap-to-click (D-41); touchscreen handled by Hyprland/libinput. No custom touch gestures in v1. |
| SESSION-5 | Session services start automatically with the session: the Quickshell shell, hypridle, the polkit agent, the Hyprland XDG desktop portal, NetworkManager's secret agent (provided by the shell), the secrets service (gnome-keyring, D-74) and the removable-media automount service (D-77). |
| SESSION-6 | Polkit authentication (a GUI app asking for an admin password) shows the agent dialog and completes; XDG portals work (file picker, screen sharing, screenshots). |
| SESSION-7 | Screenshots: region, full-screen and active-window capture using `grim` + `slurp` (D-51), each saved directly as PNG to `~/Pictures/Screenshots/` and copied to the clipboard (D-42, D-52); a notification confirms the saved path (D-53). `satty` is available for optional manual annotation. Keys in [keybinds.md](keybinds.md). |
| SESSION-8 | Clipboard history is recorded and browsable through the shell's Clipboard history UI ([quickshell.md](quickshell.md), CLIP-1…CLIP-4; D-28), opened by keybind per [keybinds.md](keybinds.md). |
| SESSION-9 | Exiting Hyprland (logout from the session screen — Ctrl+Alt+Delete or the control center power button, SESS-1/D-182) returns to the greeter; a clean session shutdown stops the shell and session services. |
| SESSION-10 | All Hyprland configuration is versioned in this repo and deployed via stow (D-13); the installed config is not edited by hand. |
| SESSION-11 | A Secret Service (gnome-keyring, D-74) runs in the session and is unlocked by PAM at login, so apps using libsecret (e.g. Google Chrome) store and retrieve passwords without a separate unlock prompt or plaintext fallback. |
| SESSION-12 | Removable storage: inserted USB drives are auto-mounted through udisks2 and a shell notification offers to open the volume in Dolphin (D-77); unmount/eject works from Dolphin. |

## Out of scope (v1)

Night light, per-app window rules beyond defaults, scratchpad/special workspaces, window layout scripts, custom touch gestures, screen casting UI.

## Acceptance

- `Hyprland` starts from a TTY, and later from the greeter.
- Two windows tile side by side with gaps/rounding/blur; one window can float and move (Super + drag).
- Plugging in an external monitor extends the desktop to the right without manual steps; unplugging returns to the laptop display.
- Screenshot keybinds save a file and put the image on the clipboard.
- Copying text and an image makes both appear in the shell's clipboard history; selecting an entry copies it back.
- Hyprland decorations (rounding 18, blur, gaps, shadows, animations) match the design-system Hyprland mapping.
- A polkit prompt appears for an admin action; a portal file picker opens.
- Chrome stores a password without a keyring error and retrieves it after logout/login (D-74).
- Plugging in a USB drive auto-mounts it and shows a notification that opens it in Dolphin; unmount/eject works (D-77).
- Logout returns to the greeter.
