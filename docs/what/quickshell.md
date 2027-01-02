# Quickshell shell

**Status:** decided — scope D-07, D-09, D-10, D-14, D-20, D-21, D-26; visual rules in [design-system.md](design-system.md); fullscreen D-71; settings scope D-78; details proposed/links open. Phase 6 (SHELL/BAR/LAUNCH/NOTIF/OSD/OV/CHEAT/MEDIA/CLIP) implemented and verified on the Dell (2026-12-29) per D-112…D-124 — see [06-shell-core.md](../how/06-shell-core.md); MEDIA-1…4 deferred until an MPRIS player exists (D-124); shared tokens/widgets live inside each config directory (`~/.config/quickshell/shell/shared/`, `/etc/xdg/quickshell/greeter/shared/` — QML imports must stay inside the config root, D-121); the shell `shared/` directory carries the full dots-hyprland widget library (139 components, D-219); runtime state in `~/.config/quickshell-state/`, live palette JSON in `~/.cache/quickshell/palette-{dark,light}.json`. Phase 7 (CC/WIFI/DISP/AUDIO/BT/THEME/OCR/REC/SETTINGS) implemented per D-125…D-145 — see [07-control-center.md](../how/07-control-center.md); the control center was rebuilt to the dots-hyprland `ii` right sidebar on 2026-12-30 (D-172, supersedes D-21); the sliders, switch, quick toggles, calendar, media progress and OSD were aligned with the dots-hyprland widgets in D-175. The full-screen session screen (SESS-1, dots-hyprland session menu parity) was added on 2026-12-30 (D-181); in D-182 the control-center session card was removed — the control center's power button now opens the session screen and the destructive actions ask for confirmation in a dots-style dialog (D-182 supersedes the CC-6 card).
**Applies to:** common core

## Purpose

All desktop shell surfaces built with Quickshell: the bar (top by default, bottom/left/right selectable — D-195), full-screen fake screen rounding overlay, control center, Wi-Fi / Bluetooth / audio menus, app launcher, dock, notification daemon + history, OSD popups, overview, keybind cheatsheet, session screen, media controls, clipboard history UI, wallpaper selector + theme switcher, OCR/translation, screen recording UI and the standalone settings window (`settings.qml`, a real Hyprland floating application window since D-202). The login greeter is also a Quickshell UI but is specified in [login.md](login.md).

Surfaces follow the [design system](design-system.md) (tokens, dark/light, wallpaper-derived palette, motion), share one configuration project (stow package `quickshell`), and read/write state through the system services ([network-audio.md](network-audio.md), [power.md](power.md), Hyprland).

## General behaviour

| ID | Requirement |
| --- | --- |
| SHELL-1 | The shell starts automatically with the Hyprland session (SESSION-5) and restarts cleanly on failure. |
| SHELL-2 | Standard popup behaviour for every bar menu/panel: opened by clicking its bar button, anchored to that button (except the control center, which opens as the right sidebar — CC-1, D-172, D-204), only one open at a time, closed by Esc, by clicking outside, or by clicking the button again. Menus never steal keyboard focus — except the launcher, which deliberately does, and the control-center right sidebar, which takes keyboard focus `OnDemand` and uses the dots `HyprlandFocusGrab` for click-outside dismissal (D-204, amends D-123). |
| SHELL-3 | One top bar per active monitor (D-41); each monitor has its own workspaces, shown by its workspace strip (D-330); popups open on the monitor whose bar was clicked. |
| SHELL-4 | All state comes from the underlying service; changes made elsewhere (CLI, hotplug, other tools) show up live in the shell — icons, lists and switches. |
| SHELL-5 | Consistent look across all surfaces per the [design system](design-system.md); readable at scale 1 on both the internal and an external display. |

## Top bar

| ID | Requirement |
| --- | --- |
| BAR-1 | A bar sits on the configured edge of every active display — **top** by default (D-195; bottom, left or right selectable in the shell settings UI, left/right using a vertical layout) — and reserves its space — tiled windows do not overlap it. It follows the dots-hyprland bar look (D-170): a 40 px surface, default style **hug** — full width with 23 px rounded inner corners on the bar's screen-facing edge and no border; **float** (40 px surface inset 5 px, radius 18) **plain** (full-width square) and **islands** (no bar surface, every group is its own 40 px pill, inset 5 px — D-324; **Compact Islands**, off by default, makes them 32 px like the float groups and hides the app name in the window title — D-331; float and islands with an optional border, off by default, D-325) are selectable in the shell settings UI (D-20, SETTINGS-4) and the edge and style persist. **Automatically hide** (D-197) slides the bar offscreen and releases its space until the pointer enters a 2 px edge strip; **group style** toggles the default `Pills` panel backgrounds and the `Line-separated` transparent/separator look. |
| BAR-2 | Left: a 29.5 px circular logo button (opens the launcher) showing the bundled distro logo — or another bundled logo chosen by `topLeftIcon` (default `distro`; D-186) — then the workspaces (BAR-3) and the active window of that monitor's active workspace on two lines — app id (12 px, subtext) and title (15 px, truncated), at most 400 px wide and after the workspaces, so the gap beside the workspaces is constant and nothing moves when the title changes (D-309). |
| BAR-3 | Workspace indicator, between the logo button and the active window (D-309): **Workspaces shown** 26 px slots (default 10, selectable 1–30 — D-197); the active workspace is a 22 px primary pill, contiguous occupied workspaces share a merged 26 px-high secondary-container pill, each occupied slot shows the 18 px app icon of its biggest window (resolved from the window class through the app's desktop entry / icon theme, not used as a raw icon name — D-179; monochrome by default, **Tint app icons** off uses the softer colourisation), empty slots a 4.7 px dot; **Show app icons** off hides icons, **Always show numbers** shows plain workspace numbers, and holding Super shows numbers after **Number show delay** (ms), with the app icons small in the corner; changes are animated like in dots-hyprland (D-332); clicking a slot switches that bar's monitor to the workspace, the wheel steps through the workspaces shown, both without changing the other monitor (D-330); right click toggles the overview (D-197). |
| BAR-4 | Group layout (D-309) — grouped panels (40 px tall, a layer-1 rounded background inset 4 px so 32 px high, radius 12, 5 px padding, 4 px gap; **Group style** Line-separated makes them transparent with 1 px outline-variant separators — D-197): workspaces before the active window; clock in the centre of the bar, with the notification group to its right when needed (BAR-12); on the right the tray, then media + resource rings (media on the left, D-310; 360 px, down to 200 px on narrow displays; only as wide as the rings while no media is shown — D-310), then the status group at the far right with util buttons, the indicator cluster and, rightmost, the battery. Clock: time (17 px) • date (15 px, weekday, day/month). Util buttons are 26 px circles whose visibility is configurable (D-197, dots defaults): screen snip (on), recording (off), colour picker `hyprpicker -a` (off), mic toggle `wpctl` (off), dark/light (on), power-profile cycle (off); the on-screen-keyboard toggle is excluded with the skipped OSK (D-50). |
| BAR-5 | System tray: 20 px StatusNotifierItem icons with 15 px spacing and a bullet separator; clicking an icon opens its menu; icons appear and disappear live. **Tint icons** toggles the monochrome tint (default on) and **Make icons pinned by default** inverts the pin list (default `Fcitx`); unpinned icons move to an expand_more overflow popup (D-197). |
| BAR-6 | Resources: the network speed (KB/s or MB/s) of the faster direction, with an up and a down arrow in a 20 px disc like the rings: the shown direction solid, the other dimmed (D-347), and the unit smaller and dimmer than the value (D-349), then CPU and RAM as 20 px circular progress rings (2 px line, 16 px icons planner_review / memory; D-349; width changes are animated, D-350) with the 15 px usage number next to the ring, refreshed at the resource polling interval (default 3 s, D-212) with negligible CPU load. Hovering the group shows one tooltip that glides between its items (D-358): network with the download and upload speed and the totals since startup (D-348); CPU with usage, temperature, clock speed, fan and the three apps using the most; memory with used, available, swap when in use and the three apps using the most. |
| BAR-7 | Wi-Fi: a 19 px indicator in the right indicator cluster reflects state (connected with signal strength, disconnected, radio off; ethernet shows `lan`); the network list is reached from the control center. |
| BAR-8 | Audio: the indicator cluster shows muted volume and microphone icons; volume/mute control lives in the control center and the OSD. |
| BAR-9 | Display: display controls are the Display page of Settings (D-327); neither the bar nor the control center has a button for them (D-328). |
| BAR-10 | Bluetooth: a 19 px indicator in the indicator cluster reflects adapter/connection state; devices are reached from the control center. |
| BAR-11 | Battery + power profile: a 30 × 18 px rounded progress bar in the status group shows percentage and charging state (bolt while charging, error colour when low); the util-buttons profile toggle shows and cycles the active PPD profile; clicking the battery opens the control center; hovering the battery indicator shows a tooltip next to the bar (state, time to empty/full when available, charge/discharge rate, battery health — D-178, D-344); there is no click-to-show option (D-333). |
| BAR-12 | Notifications: a group of its own right of the clock, which stays centred (D-312), shows the notifications icon (`notifications_paused` while DND is on) with an 8 px unread dot — or the unread count in a badge when **Unread indicator: show count** is on (D-197) — only while unread notifications exist or DND is on; the list opens with a click on this group or the clock, Super+N or the control center's History entry (BAR-15). |
| BAR-13 | Control center: the whole status group at the right end of the bar opens the control center — the dots-hyprland right sidebar (CC-1, D-172); util buttons in the group keep their own action, and the indicators have no background or hover effect (D-309); the control center hosts the entry points to the Wi-Fi, Bluetooth, audio, display and notification panels. |
| BAR-14 | Fullscreen: while a window is fullscreen on a monitor, that monitor's bar is hidden and returns when fullscreen ends (D-71). |
| BAR-15 | Clock: clicking the time and date opens the date and time panel (`DateTimePanel.qml`, D-311), centred under the bar: Calendar / To Do / Timer tabs on the left (the selected tab persists), notification list on the right (NOTIF-3). The Calendar tab shows today's full date and a month view with previous/next buttons, wheel scrolling and a Today button while another month is shown (D-317). Super+N and the control center's History entry open the same panel. It closes on Esc, on a click outside or on the clock. It takes no keyboard focus on the Calendar tab; To Do and Timer take it on demand for typing and shortcuts. |

## Control center

| ID | Requirement |
| --- | --- |
| CC-1 | Opens as the dots-hyprland `ii` right sidebar (D-172, D-204, supersedes D-21): a dedicated 460 px right-edge layer window, as tall as its content (D-311) (`SidebarRight.qml`, namespace `quickshell:sidebarRight`, anchored to the top right, or bottom right with a bottom bar) that slides in from and out to the right edge by itself (D-357), a 445 px surface with 5 px top/bottom/right margins and a 10 px elevation margin on the left, 28 px radius (D-308), layer-0 with border, elevation shadow, blurred behind — opened from the status group on that monitor with `sidebarRight` IPC / `sidebarRightToggle`/`Open`/`Close` global shortcuts, content kept loaded by default (`sidebarKeepLoaded`, dots `keepRightSidebarLoaded`), `OnDemand` keyboard focus with Esc close, and click-outside dismissal through the dots `HyprlandFocusGrab` (`GlobalFocusGrab`). |
| CC-2 | Quick toggles (Android-style grid; toggles that open a panel are split buttons, D-308): Wi-Fi on/off, Bluetooth on/off, Do Not Disturb on/off, dark/light theme toggle, audio mute, wallpaper selector entry, History entry and power profile selector (power-saver / balanced / performance). |
| CC-3 | Sliders (Material 3 Expressive, 40 px track, D-175, D-308): output volume (with mute), microphone volume (with mute), screen brightness. The brightness slider is the dots hybrid brightness/gamma control — upper 70 % of the track is the backlight, the lower 30 % dims with hyprsunset gamma (25…100), with the `wb_twilight` secondary icon at 30 %, a divider gap, a stop indicator at the backlight position and a `N%` / `Gamma N%` drag tooltip. |
| CC-4 | Battery details are not a control-center card (D-178): the control center has no battery row. They are the hover tooltip on the bar battery indicator (BAR-11) — time to empty/full when available, charge/discharge rate (or "Fully charged") and battery health. |
| CC-5 | No notification list, calendar, To Do or Timer: they are in the date and time panel (BAR-15, D-311). |
| CC-6 | Session actions live in the session screen (SESS-1, D-182, supersedes the session card): the system row's power button opens the full-screen session screen (dots `SidebarRightContent` power button); no session buttons remain in the sidebar. Logout, shutdown, reboot and reboot-to-firmware ask for confirmation there (D-41). |

Layout follows the dots-hyprland right sidebar (D-172) in Material 3 Expressive shapes (D-308): system row (uptime pill + edit/reload/settings/power buttons), quick sliders card, quick-toggle grid directly on the sidebar surface (no card — D-175) with the connected power-profile group, and media controls card (MEDIA-4) — no session card (D-182). Battery details are the hover tooltip on the bar battery indicator, not a card in the sidebar (CC-4, D-178).

## Session screen

| ID | Requirement |
| --- | --- |
| SESS-1 | The session screen opens as a full-screen overlay on the active monitor (the dots-hyprland session screen, D-181): Ctrl + Alt + Delete (global shortcut `quickshell:sessionToggle`), the control center's power button (CC-6, D-182), the `sessionToggle`/`sessionOpen`/`sessionClose` global shortcuts and the shell IPC (`shell toggle session`). Title, arrow-key hint and a 4-column grid of 120 px action tiles — Lock, Sleep, Logout, Task Manager, Hibernate, Shutdown, Reboot and Reboot to firmware. Arrow keys move the focus (the focused tile turns into a primary-colour circle, Enter runs it, the focused/hovered action's name is shown in the subtitle pill under the grid); Esc or clicking anywhere closes without acting. Lock, Sleep, Task Manager and Hibernate act immediately; Logout, Shutdown, Reboot and Reboot to firmware ask for confirmation first (D-41, D-182) in the shared confirm dialog (D-335), which says what will be lost and repeats the warnings; Cancel is focused first, Esc or clicking outside the card returns to the grid. Hibernate is only offered when a hibernation-capable target exists (a real swap and `disk` in `/sys/power/state` — D-32: zram only, so hidden on the Dell). Before acting it warns when a package manager or a download is running. |

## Wi-Fi menu

| ID | Requirement |
| --- | --- |
| WIFI-1 | Shows Wi-Fi state (connected SSID + signal, disconnected, radio off) and toggles the radio on/off. |
| WIFI-2 | Lists visible networks — name, signal, security; rescans on open and periodically while open; the current connection is a card at the top, then the saved and the other networks, each sorted by signal (D-340). |
| WIFI-3 | Selecting an open or saved network connects it. Selecting a secured new network shows a password field inside its row (connect / cancel / show password); on success the prompt closes, on failure an inline error appears and retry is possible. The prompt also returns when the password of a saved network stopped working (D-341). |
| WIFI-4 | The current network can be disconnected; saved networks can be forgotten, from the card or the opened row (D-340). |
| WIFI-5 | Wired (Ethernet) status is shown when a cable is connected. |
| WIFI-6 | Errors (no adapter, radio off, auth failure, timeout) appear inline; the panel stays responsive and never crashes. |
| WIFI-7 | An open network has an Open login page button; the panel says when a login is needed (D-341). |
| WIFI-8 | A button in the header opens Settings → Connections (D-341). |

## Display settings

The Display page of the Settings window (`DisplayPage.qml`, D-327).

| ID | Requirement |
| --- | --- |
| DISP-1 | Lists connected outputs with recognisable names ("Built-in Display", external by connector and model; no heading when only the built-in one is connected, D-327) and marks which are enabled. |
| DISP-2 | Per output: enable/disable (the switch of the only display in use is disabled, D-327), resolution and refresh rate selection, scale selection. |
| DISP-3 | Arrangement: drag the outputs on a map to where they stand; they snap to each other, without gaps or overlaps (D-329). Shown with two or more outputs in use. Mirror mode per output. |
| DISP-4 | Brightness slider for outputs that support brightness control (the internal panel); hidden for others. |
| DISP-5 | Changes apply immediately and are saved — they persist across reboots (D-43). A newly seen output gets the default rule (external right of laptop, D-03) until the user changes it. |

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
| BT-2 | Shows connected devices as cards (battery, disconnect, forget) and lists the other paired devices; click connects, the opened row can forget; a failed connection shows an error (D-340). |
| BT-3 | Scan mode, on while the panel opens, discovers new devices; discovered devices can be paired; pairing feedback and errors are shown. |
| BT-4 | No adapter or adapter off: shows the state/error inline and never crashes. |
| BT-5 | A button in the header opens Settings → Connections (D-341). |

## Connections settings

The Connections page of the Settings window (`ConnectionsPage.qml`, D-341), for what the two panels have no room for.

| ID | Requirement |
| --- | --- |
| CONN-1 | Shows IP and IPv6 address, gateway, DNS servers, MAC address and link speed of each connection in use; the values can be copied. |
| CONN-2 | Lists all saved networks, also those out of range; each can connect automatically or not, get a new password and be forgotten after a confirmation. |
| CONN-3 | Per network: metered, automatic or manual IPv4 address, own DNS servers, real or random MAC address. Address, DNS and MAC address change only with Apply; when the network does not come back, the old settings are restored. |
| CONN-4 | Joins a hidden network (WPA2, WPA3 or open); a failed attempt leaves nothing saved. |
| CONN-5 | Changes the Bluetooth name of the laptop and whether other devices can find it. |
| CONN-6 | Per paired device: name, automatic connection, wake-up (input devices) and forget. |
| CONN-7 | Passwords never appear in process arguments. |

## Notification daemon

| ID | Requirement |
| --- | --- |
| NOTIF-1 | The shell is the session's notification server: it implements `org.freedesktop.Notifications`; no other daemon (dunst, mako, swaync) runs. |
| NOTIF-2 | New notifications appear as popups on the active monitor, as the grouped cards of the notification list (D-313): one card per app with icon, summary, body and time, urgency shown by the icon shape and, on critical ones, the error colours (D-314). Click invokes the default action and dismisses; on a group, or when there are only action buttons, it expands the card. A single notification shows its action buttons right away (D-314). Swipe or middle-click dismisses; right-click or the chevron expands, with Close, action and copy buttons. Normal popups time out, but not under the pointer; critical ones stay until dismissed or until the notification list opens. No popups appear while the list is open. Popups never take keyboard focus. |
| NOTIF-3 | Notification list on the right of the date and time panel (BAR-15, D-311): received notifications newest first, grouped by app, with summary, body and time, and the same gestures and buttons as the popups; clear-all, which can be undone for 5 s (D-314), and a Do Not Disturb button. The history is saved and survives a shell restart (D-313). |
| NOTIF-4 | Do Not Disturb (control center and notification list): while on, no popups appear; notifications are still recorded in history (D-41); the bell shows DND state. |
| NOTIF-5 | Action buttons on popups and in the list, on the expanded card (D-313); popups with a single notification show them without expanding (D-314). |
| NOTIF-6 | While a window is fullscreen on that monitor, new notifications are not shown as popups — they are recorded in history as usual (same as DND); popups resume when fullscreen ends (D-71). |

## App launcher

| ID | Requirement |
| --- | --- |
| LAUNCH-1 | Opens as an overlay on the active monitor from the global keybind ([keybinds.md](keybinds.md)); closes on Esc, click outside, or after launching. Its look is the chosen style (LAUNCH-11, D-354). |
| LAUNCH-2 | The search field is focused on open; typing fuzzy-filters installed applications (`.desktop` entries, respecting `NoDisplay=true`); the best app is a large card with its actions; the other results are rows in sections, with icon, name with matched-letter highlighting, type or category and a verb hint on the selection (D-221, D-354). |
| LAUNCH-3 | Empty query shows all applications alphabetically, as a list (default) or a grid in the Shelf style (D-351) and as pills in Stage (D-354); search results are always a list, without a limit. Arrow keys, Page Up/Down, Home and End select (Home and End move the text cursor while there is text, unless with Ctrl), Enter launches, mouse click launches, Tab completes the first result. |
| LAUNCH-4 | Terminal applications (`Terminal=true`) start in `foot`; missing icons fall back gracefully. |
| LAUNCH-5 | Search prefixes (dots LauncherSearch, D-212, amending the v1 applications-only scope): applications plus configurable prefixes for actions (`/`), apps (`>`), clipboard history (`;`), emojis (`:`), math (`=`), shell command (`$`) and web search (`?`); default actions shown without a prefix; Settings → Services → Search controls the prefixes, web search base URL and the Levenshtein "sloppy" mode. No file search. |
| LAUNCH-6 | From the dots-hyprland `ii` launcher (D-221): Google Lens button (region selector search), rows with system/Material/text icons, clipboard image preview, link favicons, copied checkmark, verb hint and up to four per-result action buttons with tooltips (desktop entries, clipboard Copy/Delete); Shift+Delete deletes the selected clipboard entry. Its look was replaced by LAUNCH-11 (D-354). |
| LAUNCH-7 | Recent apps: above all applications, a row of the apps started last, newest first, each with icon and name (4–8, default 6; can be turned off). Counts starts from the launcher and the dock. The history can be cleared in Settings and is not recorded while both recent apps and usage ranking are off (D-351). |
| LAUNCH-8 | Open windows whose title or app name matches the search appear right below the best app, with app and workspace; choosing one switches to it (can be turned off). Running apps have a dot (D-352). |
| LAUNCH-9 | Apps started often and recently rank higher in search results (can be turned off; D-352). |
| LAUNCH-10 | App menu on right-click, the Menu key or Shift+F10: open, the app's own actions, pin to dock or unpin, remove from recent apps, hide from launcher. Hidden apps are restored in Settings > Interface > App launcher (D-353). |
| LAUNCH-11 | Two styles, chosen with live previews in Settings > Interface > App launcher. **Shelf** (default): a search bar above a panel with recent apps on Material shapes, categories and all apps. **Stage**: full screen, with the typed text as the headline, category tabs and large shapes. Both have buttons for the modes apps, windows, clipboard, emoji, math and command (D-354). Shelf's bar and panel, or all of Stage, are blurred; "Blur everything behind" also blurs the desktop around Shelf (D-355). |
| LAUNCH-12 | Categories from the desktop entries: Internet, Office, Development, Media, Graphics, Games, Education, System, Other. Empty ones are hidden, an app can be in several, and Ctrl+Tab moves between them. Searching covers all apps (D-354). |

## Dock

| ID | Requirement |
| --- | --- |
| DOCK-1 | Sits at the bottom of the primary display (D-41), auto-hides: appears when the pointer reaches the bottom edge, hides when it leaves; smooth slide animation (D-10). |
| DOCK-2 | Order: pinned apps (fixed order), then running unpinned apps; each shows its icon, a running indicator dot and a focus indicator. |
| DOCK-3 | Left click: launches (not running) or focuses/cycles the app's windows (running). Hover shows the app name. |
| DOCK-4 | Right-click menu: pin/unpin and close all windows of the app. |
| DOCK-5 | Updates live as apps start and exit; an app disappearing never crashes the dock. |
| DOCK-6 | The pinned list is fixed in config; default pins are decided when [apps.md](apps.md) is complete. |
| DOCK-7 | While a window is fullscreen on the dock's monitor, the dock stays hidden completely, even when the pointer reaches the bottom edge; it returns when fullscreen ends (D-71). |

Default pins (decided — D-146): Foot, Google Chrome, Dolphin in that order, stored in `pinnedApps` in `~/.config/quickshell-state/settings.json` (desktop entry ids without the `.desktop` suffix); pins whose app is not installed yet are skipped (D-149).

## OSD popups

| ID | Requirement |
| --- | --- |
| OSD-1 | Shown on output volume change, output mute, microphone mute and brightness changes from the hardware/media keys or the shell's brightness sliders (D-176). |
| OSD-2 | Bottom-center overlay on the active monitor in the dots-hyprland `OsdValueIndicator` style (D-175): a 180 px layer-0 pill with the name (Volume / Microphone / Brightness), value, icon box and dots progress bar; the brightness icon scales and rotates with the level; dismisses after the configurable timeout (`osdTimeout`, default 1000 ms like dots — D-205) after the last change; repeated changes update it in place. |
| OSD-3 | Appears above fullscreen apps and never takes focus. |

## Overview / task switcher

| ID | Requirement |
| --- | --- |
| OV-1 | Toggled by keybind (Super+Tab, [keybinds.md](keybinds.md)); opens an overlay on the active monitor showing all workspaces of all monitors, each with its number and monitor name (D-330), with their open windows as a grid of rounded thumbnails. |
| OV-2 | Current workspace and focused window are highlighted; clicking a window focuses it (switching workspace if needed); clicking a workspace switches to it. |
| OV-3 | Keyboard navigation (arrows/Tab, Enter to select) works; Esc or clicking outside closes. |
| OV-4 | Works with multiple monitors; closes after selecting a window or workspace. |

## Keybind cheatsheet

| ID | Requirement |
| --- | --- |
| CHEAT-1 | Overlay listing all current keybindings grouped by category (shell, windows, workspaces, media, utilities), opened by keybind (Super+/, proposed) or from the settings UI. |
| CHEAT-2 | Generated from the actual Hyprland config — no separately maintained duplicate list. |
| CHEAT-3 | Filterable by action or key; Esc closes. |

## Media controls

| ID | Requirement |
| --- | --- |
| MEDIA-1 | Shows the active MPRIS player: title, artist, album art (when available) and playback progress. |
| MEDIA-2 | Play/pause, next and previous controls; the hardware media keys (XF86AudioPlay/Pause/Next/Prev) control the same active player. |
| MEDIA-3 | Updates live on track change or player switch; with no player the bar module and the card are hidden (D-310) and the shell never crashes. |
| MEDIA-4 | Shown both as a bar module and as a card in the control center (D-35). Both show while media plays or is paused; the card's X button removes both until playback starts again from any player (D-308, D-310). |

## Clipboard history UI

| ID | Requirement |
| --- | --- |
| CLIP-1 | Clipboard history records copied text and images and presents them in a visual overlay/panel (thumbnail + text preview). |
| CLIP-2 | Opened by keybind (Super+V, proposed); selecting an entry copies it back to the clipboard; entries can be deleted individually or all cleared. |
| CLIP-3 | Typing filters the history. |
| CLIP-4 | History persists across sessions; storage backend decided in HOW (cliphist candidate — D-28). |

## Wallpaper selector and theme switcher

| ID | Requirement |
| --- | --- |
| THEME-1 | Visual wallpaper selector: thumbnail grid of available wallpapers with the current one marked; selecting one sets it as the wallpaper and persists across reboots. The wallpaper is rendered by the shell's Background layer on a bottom layer per monitor (D-201 — hyprpaper removed): cover scale, parallax (vertical / workspace / sidebar), zoom, hide while fullscreen, and a widget canvas hosting the background clock and weather widgets. |
| THEME-2 | Changing the wallpaper regenerates the wallpaper-derived palette (dark + light) and all surfaces update live (DESIGN-4). The palette generator supports the 9 Material schemes (auto + 8 named), an optional accent colour override, terminal colour roles and per-app outputs (GTK3/4, Hyprland, fuzzel, KDE, foot, kitty, Konsole, KDE colour scheme, hyprlock, wallpaper path) — D-184, D-187. |
| THEME-3 | Dark/light theme toggle (control center and keybind) switches between the generated dark and light palettes. |
| THEME-4 | Wallpaper source directory is configurable; a small curated default wallpaper set is bundled in the repo (D-39); the palette generator tool is a HOW decision. |
| THEME-5 | One shared wallpaper across monitors (per-monitor wallpapers out of scope for v1) — one Background layer per monitor renders the same configured wallpaper path (D-201). |

## OCR and translation

| ID | Requirement |
| --- | --- |
| OCR-1 | OCR: select a screen region; its text is extracted and copied to the clipboard; feedback is shown while processing and on errors. |
| OCR-2 | Translation: select a screen region; extracted text is translated to a configurable target language and shown in an overlay; the result can be copied. |
| OCR-3 | Both are available by keybind (proposed keys in [keybinds.md](keybinds.md)) and do not disturb the underlying window. |

## Screen recording

| ID | Requirement |
| --- | --- |
| REC-1 | Record a selected region or the full screen to a video file; audio capture (system sound and/or microphone) is optional per recording. |
| REC-2 | A visible recording indicator is shown while recording; stop via keybind; the file is saved with a timestamp to a configured directory and a notification reports the path. |
| REC-3 | Recorder tool is decided in HOW (wf-recorder is a candidate). |

## Shell settings UI

| ID | Requirement |
| --- | --- |
| SETTINGS-1 | Settings UI to change shell/Hyprland and desktop preferences without editing files; a standalone Quickshell `ApplicationWindow` (`settings.qml`, launched with `qs -p`, floated by default or tiled by a Hyprland window rule, D-323) in Material 3 Expressive (D-202, D-316), organised into 12 pages (Quick, General, Display, Connections, Power, Bar, Background, Lock Screen, Interface, Services, Advanced, About) with page cycling and a search (Ctrl+F) that shows the matching settings of all pages as working controls (D-188, D-316, D-327, D-336, D-341, D-342). |
| SETTINGS-2 | Covers: shell/Hyprland preferences — power page (power mode, timeouts, lid and power button, battery, charge limit — D-342, D-343), lock screen page (design with live previews, background per design, shown content, security and startup, Hyprlock backend — D-336, D-337; the picture is chosen in a thumbnail picker, D-338; on/off options are switch rows, D-339), bar position (top / bottom / left / right — D-195), bar style (rect / hug / float / islands — D-20, D-170, D-324), Compact Islands (shown with islands only, D-331), bar border for float and islands (D-325), screen round corner (No / Yes / When not fullscreen — D-195), dark/light theme, transparency/blur toggle, automatic or manual transparency amount (D-320), blur amount (D-322), blurred wallpaper or windows behind panels (D-319), Settings window mode (Tiling / Floating, D-323), wallpaper & palette (scheme, accent colour, terminal theming — D-184), fonts, notification DND behaviour, access to the keybind cheatsheet (Super+/, no Interface button — D-206), wallpaper shortcut keycaps on Choose file (D-195); **Bar page parity with dots BarConfig (D-197)** — unread count toggle, automatically hide, group style (Pills / Line-separated; hidden with islands, D-324), tray pinned-by-default and tint icons, utility-button visibility (screen snip, colour picker, mic toggle, dark/light, power-profile, record), workspace options (always show numbers, show/tint app icons, workspaces shown 1–30, Super number delay); no tooltips click-to-show option (D-333); the Bar weather toggle and the keyboard toggle are excluded (v1 scope, D-50; the Weather service and background widget are in scope — D-201); **Background page parity with dots BackgroundConfig (D-201)** — Parallax (Vertical, Depends on workspace, Depends on sidebars, Preferred wallpaper zoom %), Widget: Clock (Enable, placement strategy Draggable/Least busy/Most busy, Clock style Digital/Cookie, digital settings — Vertical, Animate time change, Show date, Use adaptive alignment, Font family/weight/size/width/roundness, cookie settings — old sine-wave implementation, Sides, Constantly rotate, Hour marks, Digits in the middle, Dial style, Hour/minute/second hand styles, Date style — and Quote) and Widget: Weather (Enable + placement only, like dots; the Weather service GPS/city/units/interval controls are on the Services page — dots ServicesConfig); Background carries only those dots sections (wallpaper choice and palette scheme stay on Quick; wallpaper folder, accent colour and palette regeneration are config-only in settings.json, like dots); cookie AI styling with Gemini is omitted (D-201, D-200); the background clock is not shown on the lock screen (D-337); the top-left logo icon is config-only (`topLeftIcon` in settings.json, D-186 — dots has no Settings UI control for `bar.topLeftIcon`, so none is shown, D-197); shell extras — General audio protection (earbang protection switch, max allowed increase, volume limit — D-196), battery low/critical/full warning thresholds, automatic suspend threshold and battery Sounds switch (D-160, D-196), interface language selector (D-196, D-200), OCR target language (config-only since D-212); **Services page parity with dots ServicesConfig (D-212)** — Networking (user agent for Weather/ImageDownloader), Resources (resources polling interval ms), Save paths (Video Recording Path — read by record.sh — and Screenshot Path), Search (Levenshtein sloppy mode, action/clipboard/emoji/math/shell-command/web-search prefixes, web search base URL) and Weather (GPS, Fahrenheit, city, interval — D-201); the AI and Music Recognition sections are skipped (no backing service — D-212), and the former default-apps picker and OCR language controls are config-only (D-212); **Advanced page parity with dots AdvancedConfig (D-213)** — Color generation section only, with Shell & utilities / Qt apps / Terminal / Force dark mode in terminal switches and Terminal Harmony / Harmonize threshold / Foreground boost spin boxes (the state-file path copy stays on Quick's NoticeBox and the rail FAB); touchpad & keyboard (tap-to-click, natural scrolling, pointer sensitivity, keyboard repeat) and accessibility (reduce motion, larger text / font scale, high contrast, larger cursor) remain persisted preferences in settings.json but are config-only — not shown in the Settings UI — matching dots-hyprland, which has no such Interface controls (D-78, D-81, D-206); dock pins are edited in the dock right-click menu and the keybind cheatsheet opens with Super+/ (no Interface buttons — D-206); date & time (timezone, NTP status, 24h/12h am/pm/AM-PM format, second precision — D-196); default apps / MIME associations (config-only in mimeapps.list since D-212); About / system information (hostname, kernel, hardware summary); General excludes Policies, Work safety and Pomodoro (D-196); controls carry dots-style interaction feedback — hover/pressed states, clipped ripples, animated radii and hover tooltips (D-193); selection chips reflect a click immediately (FileView watchers apply reloaded state through `onLoaded`, D-194). |
| SETTINGS-3 | Changes persist across restarts, reboots and Hyprland config reloads (D-306): defaults in the stowed repo config, the user's choices in `~/.config/quickshell-state/` with one owner per value and recovery from a backup ([settings.md](settings.md), D-307); system preferences are applied through their owning service (e.g. timedated, mimeapps.list) as recorded in HOW. |
| SETTINGS-4 | Changes the design system supports apply live without restarting the shell (bar position and style, screen round corner, theme, transparency, fonts, accessibility); system settings apply through their service immediately. |
| SETTINGS-5 | Reachable from the control center and a keybind; opens as a real application window, floating like dots-hyprland by default (D-202) or tiled (Interface → Settings window → Window mode, D-323), closing quits it and returns to the shell. |
| SETTINGS-6 | Interface page parity with dots InterfaceConfig (D-205), plus our App launcher group (style, layout, blur, recent apps, ranking, open windows, launch history, hidden apps — D-351…D-355): Cheat sheet (super-key symbol, Mac/fn/mouse symbols, split buttons, key and description font sizes), Dock (enable, hover to reveal, pinned on startup, tint app icons), (the lock screen options are on their own page, D-336), Notifications (default timeout, force monitor as a detected-monitor picker rather than dots' free-text field — D-207), Overlay: General (opening zoom animation, darken screen), Overlay: Crosshair (code + editor link), Overlay: Floating Image (source), Region selector (target hints windows/layers/content, Google Lens rectangular/Circle to Search, aim lines, circle stroke/padding), Sidebars (keep right sidebar loaded, translator, quick toggle style/columns, sliders enable/brightness/volume/mic, corner open), On-screen display timeout, Overview (enable, center icons, scale, rows, columns, order), Wallpaper selector (system file picker) and Fonts (main/numbers/title/monospace/Nerd icons/reading/expressive, presented as detected-font dropdowns rather than dots' free-text fields — D-208) — the dots InterfaceConfig sections except Lock screen; the former Appearance & accessibility, Touchpad & keyboard and Shell sections were removed from the tab to match dots (D-206). |

## Out of scope (v1)

Emoji picker (emoji search lives in the launcher `:` prefix — D-212), second panel family (Waffle-like skin), AI sidebar chat and the Anime sidebar tab (the Translator sidebar tab is implemented — D-205), per-app volume, night light, screen-cast UI, drag-to-reorder dock pins, file search in the launcher, per-monitor wallpapers, on-screen keyboard (skipped — D-50); the Bar weather toggle (the Weather service and background weather widget exist — D-201), video/GIF wallpapers and the cookie clock's Gemini AI styling (D-201); the overlay widgets beyond crosshair and floating image (notes, FPS limiter, recorder, resources, volume mixer — D-205).

## Acceptance

- Every bar module shows state matching its source of truth (`hyprctl`, `nmcli`, `wpctl`, `powerprofilesctl`, `/sys/class/power_supply`, `bluetoothctl`) and updates live when that state changes.
- Each menu/popup opens from its button, anchors correctly on a second monitor, and closes on Esc / click outside; only one is ever open.
- Launcher: keybind opens it focused; typing filters; Enter launches; Esc closes; `:`+query lists emojis, `;` searches cliphist, `=`/digits show the math result, `$` runs a command, `?` opens the web search, `/` lists actions and `>` filters apps (D-212).
- Wi-Fi: connect to a WPA2 network from the menu; wrong password shows an error.
- Audio: switch output to headphones and back; volume keys move the slider and show the OSD.
- Display: change scale/resolution, arrange external right, mirror and back; the arrangement persists after a reboot.
- Bluetooth: toggle adapter; pair and connect a device.
- Notifications: send with `notify-send`; popup appears; history lists it; DND suppresses popups.
- Dock: hover reveals; pinned and running apps behave as DOCK-2…DOCK-5.
- Overview: Super+Tab shows workspaces/window thumbnails; clicking focuses or switches; Esc closes.
- Cheatsheet: lists every current keybind; matches the Hyprland config.
- Media controls: play/pause/next/previous control the active player; title/art/progress update live.
- Clipboard history: copy text and an image; history shows both; selecting an entry copies it back; filter works.
- Wallpaper and theme: selecting a wallpaper regenerates the palette on all surfaces; dark/light toggle switches everywhere.
- OCR/translation: region OCR copies the text; translation overlay shows the translated result.
- Recording: region and full-screen recordings produce playable files; indicator shows; stop via keybind.
- Settings: switching bar style hug ↔ float ↔ plain ↔ islands applies live and persists after restart.
- Settings: touchpad/keyboard, date/time, default apps, About and accessibility pages reflect and change system state; accessibility toggles apply live and persist.
- Fullscreen: with a fullscreen window, that monitor's bar and dock are hidden and notification popups do not appear (the notification is in history); they return when fullscreen ends; OSD still appears over fullscreen.
