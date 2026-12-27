# Quickshell shell

**Status:** decided — scope D-07, D-09, D-10, D-14; details proposed/links open
**Applies to:** hardware-agnostic core

## Purpose

All desktop shell surfaces built with Quickshell: the top bar, control center, Wi-Fi / Bluetooth / display / audio menus, app launcher, dock, notification daemon + history, and OSD popups. The login greeter is also a Quickshell UI but is specified in [login.md](login.md).

Surfaces share one visual style (dark, rounded, blurred/floating, D-14), one configuration project (stow package `quickshell`), and read/write state through the system services ([network-audio.md](network-audio.md), [power.md](power.md), Hyprland).

## General behaviour

| ID | Requirement |
| --- | --- |
| SHELL-1 | The shell starts automatically with the Hyprland session (SESSION-5) and restarts cleanly on failure. |
| SHELL-2 | Standard popup behaviour for every bar menu/panel: opened by clicking its bar button, anchored to that button, only one open at a time, closed by Esc, by clicking outside, or by clicking the button again. Menus never steal keyboard focus — except the launcher, which deliberately does. |
| SHELL-3 | One top bar per active monitor (P-01); the workspace strip shows that monitor's workspaces; popups open on the monitor whose bar was clicked. |
| SHELL-4 | All state comes from the underlying service; changes made elsewhere (CLI, hotplug, other tools) show up live in the shell — icons, lists and switches. |
| SHELL-5 | Consistent look across all surfaces; readable at scale 1 on both the internal and an external display. |

## Top bar

| ID | Requirement |
| --- | --- |
| BAR-1 | A bar sits at the top edge of every active display and reserves its space — tiled windows do not overlap it. |
| BAR-2 | Left: workspace indicator for that monitor — one pill per workspace 1–10 showing active / occupied / empty; clicking a pill switches to that workspace. Next to it, the active window's title (truncated). |
| BAR-3 | Center: clock — 24-hour time and date (weekday, day month). |
| BAR-4 | Right cluster, in this order: system tray · CPU/RAM/GPU stats · Bluetooth button · Wi-Fi button · audio button · display button · battery + power profile · notification bell · control center button. |
| BAR-5 | System tray: StatusNotifierItem icons; clicking an icon opens its menu; icons appear and disappear live. No overflow handling in v1. |
| BAR-6 | Stats: CPU %, RAM % and GPU % as compact text or mini meters, refreshed about once per second with negligible CPU load. |
| BAR-7 | Wi-Fi button: icon reflects state (connected, disconnected, radio off); click opens the Wi-Fi menu. |
| BAR-8 | Audio button: icon reflects volume/mute; click opens the audio menu. |
| BAR-9 | Display button: click opens the display menu. |
| BAR-10 | Bluetooth button: icon reflects adapter/connection state; click opens the Bluetooth menu. |
| BAR-11 | Battery + power profile: shows battery percentage and charging state, and the active PPD profile; click opens the control center. |
| BAR-12 | Notification bell: click opens/toggles the notification history panel; a badge/count shows new notifications since the panel was last opened; the icon reflects Do-Not-Disturb when on. |
| BAR-13 | Control center button: click opens the control center. |

## Control center

| ID | Requirement |
| --- | --- |
| CC-1 | Opens below the bar (from the control center button or the battery indicator) on that monitor; standard popup behaviour (SHELL-2). |
| CC-2 | Quick toggles: Wi-Fi on/off, Bluetooth on/off, Do Not Disturb on/off, and power profile selector (power-saver / balanced / performance). |
| CC-3 | Sliders: output volume (with mute), microphone volume (with mute), screen brightness. |
| CC-4 | Battery details: percentage, charging/discharging, time to empty/full when available, and the active charge threshold when supported. |
| CC-5 | Recent notifications with a "Clear all" button (same data as the history panel). |
| CC-6 | Session actions: lock, logout, suspend, reboot, shutdown; logout/reboot/shutdown ask for confirmation (proposed, P-03). |

## Wi-Fi menu

| ID | Requirement |
| --- | --- |
| WIFI-1 | Shows Wi-Fi state (connected SSID + signal, disconnected, radio off) and toggles the radio on/off. |
| WIFI-2 | Lists visible networks — name, signal, security; current connection marked; rescans on open and periodically while open; sorted: connected first, then by signal. |
| WIFI-3 | Selecting an open or saved network connects it. Selecting a secured new network shows a password field inside the panel (connect / cancel / show password); on success the prompt closes, on failure an inline error appears and retry is possible. |
| WIFI-4 | The current network can be disconnected; saved networks can be forgotten. |
| WIFI-5 | Wired (Ethernet) status is shown when a cable is connected. |
| WIFI-6 | Errors (no adapter, radio off, auth failure, timeout) appear inline; the panel stays responsive and never crashes. |

## Display menu

| ID | Requirement |
| --- | --- |
| DISP-1 | Lists connected outputs with recognisable names (internal panel, external) and marks which are enabled. |
| DISP-2 | Per output: enable/disable (all outputs cannot be disabled), resolution and refresh rate selection, scale selection. |
| DISP-3 | Arrangement: set the relative position of outputs (left / right / above / below) and mirror mode. |
| DISP-4 | Brightness slider for outputs that support brightness control (the internal panel); hidden for others. |
| DISP-5 | Changes apply immediately and last for the session; the default rule (external right of laptop, D-03) is re-applied at boot/hotplug (proposed, P-07). |

## Audio menu

| ID | Requirement |
| --- | --- |
| AUDIO-1 | Lists output devices (sinks) with the active one marked; click selects the default output. |
| AUDIO-2 | Output volume slider and mute toggle. |
| AUDIO-3 | Lists input devices (sources) with the active one marked; click selects the default input. |
| AUDIO-4 | Input volume slider and mute toggle. |
| AUDIO-5 | Hotplug and changes made elsewhere (headphones in, HDMI monitor attached) update the menu and bar icon live. |
| AUDIO-6 | Per-app volume control is out of scope for v1. |

## Bluetooth menu

| ID | Requirement |
| --- | --- |
| BT-1 | Shows adapter state and toggles Bluetooth on/off. |
| BT-2 | Lists paired devices with state (connected / paired / disconnected); click connects or disconnects. |
| BT-3 | Scan mode discovers new devices; discovered devices can be paired; pairing feedback and errors are shown. |
| BT-4 | No adapter or adapter off: shows the state/error inline and never crashes. |

## Notification daemon

| ID | Requirement |
| --- | --- |
| NOTIF-1 | The shell is the session's notification server: it implements `org.freedesktop.Notifications`; no other daemon (dunst, mako, swaync) runs. |
| NOTIF-2 | New notifications appear as popups on the active monitor, stacked; each shows app icon, app name, summary, body, urgency styling and a close button; click invokes the default action and dismisses; normal popups time out, critical ones stay until dismissed; popups never take keyboard focus. |
| NOTIF-3 | History panel (bell): newest-first list of received notifications with app, summary, body and time; individual dismiss and clear-all; opens/closes from the bell. |
| NOTIF-4 | Do Not Disturb (control center): while on, no popups appear; notifications are still recorded in history (proposed, P-11); the bell shows DND state. |
| NOTIF-5 | Action buttons on popups are nice-to-have, not required in v1. |

## App launcher

| ID | Requirement |
| --- | --- |
| LAUNCH-1 | Opens as a centered overlay on the active monitor from the global keybind ([keybinds.md](keybinds.md)); closes on Esc, click outside, or after launching. |
| LAUNCH-2 | The search field is focused on open; typing fuzzy-filters installed applications (`.desktop` entries, respecting `NoDisplay=true`); each result shows icon and name (+ comment). |
| LAUNCH-3 | Empty query lists applications alphabetically; Up/Down select, Enter launches, mouse click launches. |
| LAUNCH-4 | Terminal applications (`Terminal=true`) start in `foot`; missing icons fall back gracefully. |
| LAUNCH-5 | Applications only — no file search or web search in v1. |

## Dock

| ID | Requirement |
| --- | --- |
| DOCK-1 | Sits at the bottom of the primary display (P-02), auto-hides: appears when the pointer reaches the bottom edge, hides when it leaves; smooth slide animation (D-10). |
| DOCK-2 | Order: pinned apps (fixed order), then running unpinned apps; each shows its icon, a running indicator dot and a focus indicator. |
| DOCK-3 | Left click: launches (not running) or focuses/cycles the app's windows (running). Hover shows the app name. |
| DOCK-4 | Right-click menu: pin/unpin and close all windows of the app. |
| DOCK-5 | Updates live as apps start and exit; an app disappearing never crashes the dock. |
| DOCK-6 | The pinned list is fixed in config; default pins are decided when [apps.md](apps.md) is complete. |

## OSD popups

| ID | Requirement |
| --- | --- |
| OSD-1 | Shown on output volume change, output mute, microphone mute and brightness change from the hardware/media keys. |
| OSD-2 | Bottom-center overlay on the active monitor: icon, level bar and percentage (volume/brightness); dismisses about 1.5 s after the last change; repeated changes update it in place. |
| OSD-3 | Appears above fullscreen apps and never takes focus. |

## Out of scope (v1)

Media player widget, weather, calendar popup, per-app volume, tray overflow, night light, screen-cast UI, drag-to-reorder dock pins, file/web search in the launcher.

## Acceptance

- Every bar module shows state matching its source of truth (`hyprctl`, `nmcli`, `wpctl`, `powerprofilesctl`, `/sys/class/power_supply`, `bluetoothctl`) and updates live when that state changes.
- Each menu/popup opens from its button, anchors correctly on a second monitor, and closes on Esc / click outside; only one is ever open.
- Launcher: keybind opens it focused; typing filters; Enter launches; Esc closes.
- Wi-Fi: connect to a WPA2 network from the menu; wrong password shows an error.
- Audio: switch output to headphones and back; volume keys move the slider and show the OSD.
- Display: change scale/resolution, arrange external right, mirror and back.
- Bluetooth: toggle adapter; pair and connect a device.
- Notifications: send with `notify-send`; popup appears; history lists it; DND suppresses popups.
- Dock: hover reveals; pinned and running apps behave as DOCK-2…DOCK-5.
