# WHAT — settings and saved state

**Status:** decided — D-134, D-305, D-306, D-307. How every setting is stored, applied and recovered. Requirement: SETTINGS-3 in [quickshell.md](quickshell.md).

## Rules

1. **One owner per value.** A value is saved in one place. Nothing else keeps its own copy.
2. **The repo holds defaults, the machine holds choices.** Defaults are in the stowed config; choices are in `~/.config/quickshell-state/`, outside the checkout.
3. **Generated files are disposable.** They are rebuilt from the saved values and never edited.
4. **System services keep their own settings.** The shell does not duplicate them.
5. **A choice survives** a shell restart, a Hyprland reload, a logout and a reboot, unless it is listed as temporary below.

## Where values live

| Kind | File or service | Owner |
| --- | --- | --- |
| Preferences (Settings window, Files settings, bar, dock, clock, quick toggles) | `settings.json` | `ShellSettings.qml`; `theme-apply.sh` writes `wallpaper` |
| Bar style and position | `shell.json` | `ShellState.qml` |
| Dark/light | `theme` | `Theme.qml` |
| Display layout | `monitors.json` | `DisplayPage.qml` (Settings → Display) |
| Night light, extra dimming (gamma), Bluetooth on/off | `device.json` | `DeviceState.qml` |
| Do not disturb, keep awake, sidebar tab | `dnd`, `idle.json`, `sidebar.json` | `ShellState.qml` |
| Files bookmarks, stars, zoom, last view | `files-state.json` | `FilesState.qml` |
| Media card dismissed (this login session only) | `$XDG_RUNTIME_DIR/quickshell-media-dismissed` | `MediaSession.qml` |
| To-do, timer, overlay widgets, AI chats | `todo.json`, `timer.json`, `overlay.json`, `ai/` | their own components |
| AI keys | login keyring | `KeyringStorage` |
| Volume and mute / backlight / Wi-Fi / power profile | WirePlumber / systemd-backlight / NetworkManager / power-profiles-daemon | the service |
| Battery charge limit | `/etc/my-arch-linux/charge-limit` | `battery-charge-threshold.sh` (Settings → Power, D-343) |
| Last power source, for the mode per source | `power-policy.json` | `PowerPolicy.qml` |
| Time zone, NTP / default apps | timedated / `mimeapps.list` | the service |

Generated for Hyprland and loaded on every config load: `hyprland-settings.lua`, `hyprland-monitors.lua` (`modules/state.lua`) and `hyprland-colors.lua` (`modules/colors.lua`). Generated for hypridle from the timeouts: `hypridle.conf` (`idle-apply.sh`, D-342).

**Temporary by design:** Game mode, anti-flashbang, the on-screen keyboard, notification history and the stopwatch.

## Recovery

- `settings.json` is replaced atomically and is never written before it was read.
- `settings.json.bak` holds the last settings that loaded correctly. If `settings.json` is not valid JSON at start, it is kept as `settings.json.corrupt` and the backup is restored.
- Deleting `settings.json` resets the preferences to the defaults.
- To move the settings to another machine, copy `settings.json`. `monitors.json` and `device.json` belong to one machine.

## Adding a setting

1. Add the property, its `load()` line, its `payload()` line and a setter to `ShellSettings.qml`. `verify-control-center.sh` fails if a key is saved but not loaded, or loaded but not saved.
2. If Hyprland needs it, add it to `session-apply.sh`, not to a separate `hyprctl eval`.
3. If a system service already saves it, leave it there.
