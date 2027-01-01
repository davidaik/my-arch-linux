-- keybinds.lua — keybinds (KEYS-1…5, SESSION-7, D-37, D-42, D-44, D-51…D-53,
-- D-73, D-93, D-96, D-97, D-115, D-161, D-163)
--
-- Reference: docs/what/keybinds.md. Phase 6 adds the shell binds (launcher,
-- control center, calendar and notifications, overview, clipboard history,
-- cheatsheet) and the media keys; Phase 11 adds the session screen
-- (Ctrl+Alt+Delete — SESS-1, D-181); descriptions use the cheatsheet categories
-- ("Shell:", "Windows:", "Workspaces:", "Media:", "Utilities:") so the
-- keybind cheatsheet (Super+/) can group the live `hyprctl binds` output
-- (CHEAT-1/2). Phase 7 adds settings, wallpaper selector, theme toggle, OCR
-- and recording; Phase 9 adds Super+L (hyprlock) and the laptop lid switch
-- binds (IDLE-3/6, D-161, D-163).

local workspaces = require("modules.workspaces")

local mod        = "SUPER"
local terminal   = "foot"
-- Scripts are stored non-executable (D-13 scripting rule) — run via bash.
local screenshot = "bash $HOME/.config/hypr/scripts/screenshot.sh"
local mediaKeys  = "bash $HOME/.config/hypr/scripts/media-keys.sh"
local shell      = "qs -c shell ipc call shell"
-- Settings app (D-202): standalone Quickshell window like dots-hyprland
-- `settingsApp` — launched with `qs -p`, floated or tiled by the
-- "settings-window" rule (rules.lua, D-323).
local settingsApp = "qs -p $HOME/.config/quickshell/shell/settings.qml"

-- Shell: terminal (D-11)
hl.bind(mod .. " + Return", hl.dsp.exec_cmd(terminal), { description = "Shell: terminal" })

-- Files (Phase 12, FILES-60, D-251): files-open.sh focuses an open Files window
-- or launches the standalone qs -p instance; floated by the window rule in
-- rules.lua matching the title "Files".
local filesApp = "bash $HOME/.local/bin/files-open.sh"
hl.bind(mod .. " + E", hl.dsp.exec_cmd(filesApp),
    { description = "Shell: files" })

-- Shell: Phase 6 surfaces (LAUNCH-1, CC-1, BAR-12, OV-1, CLIP-2, CHEAT-1; D-37)
hl.bind(mod .. " + Space", hl.dsp.exec_cmd(shell .. " toggle launcher"),
    { description = "Shell: launcher" })
-- Control center: dots-hyprland sidebarRightToggle global shortcut
-- (D-204) — the right sidebar slides in with the layer's `slide right`
-- animation. `shell toggle control` remains as a shell IPC alias.
hl.bind(mod .. " + C", hl.dsp.global("quickshell:sidebarRightToggle"),
    { description = "Shell: Toggle right sidebar" })
-- Left sidebar (dots-hyprland sidebarLeftToggle, D-205): Super+A and the
-- alternate Super+B/Super+O binds open the translator sidebar.
hl.bind(mod .. " + A", hl.dsp.global("quickshell:sidebarLeftToggle"),
    { description = "Shell: Toggle left sidebar" })
hl.bind(mod .. " + B", hl.dsp.global("quickshell:sidebarLeftToggle"))
hl.bind(mod .. " + O", hl.dsp.global("quickshell:sidebarLeftToggle"))
-- Widget overlay (dots-hyprland overlayToggle, D-205): crosshair and
-- floating image widgets, Super+G like dots.
hl.bind(mod .. " + G", hl.dsp.global("quickshell:overlayToggle"),
    { description = "Shell: Toggle widget overlay" })
hl.bind(mod .. " + N", hl.dsp.exec_cmd(shell .. " toggle notifications"),
    { description = "Shell: calendar and notifications" })
hl.bind(mod .. " + Tab", hl.dsp.exec_cmd(shell .. " toggle overview"),
    { description = "Shell: overview / task switcher" })
hl.bind(mod .. " + V", hl.dsp.exec_cmd(shell .. " toggle clipboard"),
    { description = "Shell: clipboard history" })
hl.bind(mod .. " + slash", hl.dsp.exec_cmd(shell .. " toggle cheatsheet"),
    { description = "Shell: keybind cheatsheet" })

-- Session screen (SESS-1, Phase 11, D-181, D-182): Ctrl+Alt+Delete fires
-- the shell's global shortcut `quickshell:sessionToggle` (dots-hyprland
-- sessionScreen name; shell.qml GlobalShortcut), opening the full-screen
-- session screen (lock, sleep, logout, task manager, shutdown, reboot,
-- reboot to firmware; the session screen asks before destructive actions).
hl.bind("CTRL + ALT + Delete", hl.dsp.global("quickshell:sessionToggle"),
    { description = "Shell: session menu" })

-- Shell / utilities: Phase 7 (D-37, THEME-1/3, OCR-1/2, REC-1/2, SETTINGS-5).
-- Settings UI, wallpaper selector, dark/light toggle, OCR, translation and
-- screen recording. `toggle record` opens the recording chooser or stops an
-- active recording; `open translation` shows the translation overlay.
hl.bind(mod .. " + comma", hl.dsp.exec_cmd(settingsApp),
    { description = "Shell: settings" })
hl.bind(mod .. " + SHIFT + W", hl.dsp.exec_cmd(shell .. " toggle wallpaper"),
    { description = "Shell: wallpaper selector" })
hl.bind("CTRL + " .. mod .. " + SHIFT + D", hl.dsp.exec_cmd(shell .. " toggleTheme"),
    { description = "Shell: toggle dark/light theme" })
local ocr = "bash $HOME/.config/hypr/scripts/ocr.sh"
local region = "qs -c shell ipc call region"
-- Region selector actions (D-205): OCR, Google Lens and recording go through
-- the Quickshell selector, with the existing scripts as fallback when the
-- shell is not running.
hl.bind(mod .. " + SHIFT + X", hl.dsp.exec_cmd(
        region .. " ocr 2>/dev/null || " .. ocr),
    { description = "Utilities: OCR region to clipboard" })
hl.bind(mod .. " + SHIFT + A", hl.dsp.exec_cmd(
        region .. " search 2>/dev/null || bash $HOME/.config/quickshell/shell/scripts/lens-search.sh \"$(grim -g \"$(slurp)\" -)\""),
    { description = "Utilities: Google Lens region search" })
hl.bind(mod .. " + SHIFT + T", hl.dsp.exec_cmd(ocr .. " translate"),
    { description = "Utilities: translate screen region" })
hl.bind(mod .. " + SHIFT + R", hl.dsp.exec_cmd(
        region .. " record 2>/dev/null || bash $HOME/.config/hypr/scripts/record.sh toggle region no"),
    { locked = true, description = "Utilities: region recording (no sound)" })
hl.bind(mod .. " + ALT + R", hl.dsp.exec_cmd(
        region .. " recordWithSound 2>/dev/null || bash $HOME/.config/hypr/scripts/record.sh toggle region audio"),
    { locked = true, description = "Utilities: region recording (with sound)" })

-- Esc closes an open shell panel or overlay (SHELL-2, D-123). Hyprland handles
-- the key without consuming it (non_consuming), so the focused app still gets
-- Esc and menus never steal keyboard focus; the shell listens for the global
-- shortcut `quickshell:shell-close` (shell.qml GlobalShortcut).
hl.bind("Escape", hl.dsp.global("quickshell:shell-close"),
    { non_consuming = true, description = "Shell: close panel or overlay (Esc)" })

-- Hold Super to show workspace numbers on the bar indicator (SETTINGS-2,
-- D-197 — dots GlobalStates.superDown / quickshell:workspaceNumber).
hl.bind("SUPER_L", hl.dsp.global("quickshell:workspaceNumber"),
    { ignore_mods = true, transparent = true })
hl.bind("SUPER_R", hl.dsp.global("quickshell:workspaceNumber"),
    { ignore_mods = true, transparent = true })
hl.bind("SUPER_L", hl.dsp.global("quickshell:workspaceNumber"),
    { ignore_mods = true, transparent = true, release = true })
hl.bind("SUPER_R", hl.dsp.global("quickshell:workspaceNumber"),
    { ignore_mods = true, transparent = true, release = true })

-- Lock screen (IDLE-3, Phase 9, D-161; in-shell lock D-180): loginctl
-- lock-session emits logind's Lock signal; hypridle (autostart) runs its
-- lock_cmd (scripts/lock.sh → qs -c shell ipc call shell lock, with hyprlock as
-- the fallback when the shell is not running). The session screen Lock tile
-- and before-sleep use the same path, so every lock shows the same lock screen.
hl.bind(mod .. " + L", hl.dsp.exec_cmd("loginctl lock-session"),
    { description = "Shell: lock screen" })

-- Laptop lid switch (IDLE-6, D-41, Phase 9, D-163). logind's HandleLidSwitch is
-- disabled in /etc/systemd/logind.conf.d/90-my-arch-linux.conf; lid.sh decides:
-- external display connected -> stay awake on the external output with the
-- internal panel off; otherwise lock + suspend.
local lid = "bash $HOME/.config/hypr/scripts/lid.sh"
hl.bind("switch:on:Lid Switch", hl.dsp.exec_cmd(lid .. " closed"),
    { locked = true, description = "Power: lid closed" })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd(lid .. " opened"),
    { locked = true, description = "Power: lid opened" })

-- Power button (IDLE-12/14, D-342): logind suspends unless Settings → Power
-- selects another action, which power-button.sh then runs.
hl.bind("XF86PowerOff", hl.dsp.exec_cmd("bash $HOME/.config/hypr/scripts/power-button.sh"),
    { locked = true, description = "Power: power button" })

-- Windows
hl.bind(mod .. " + Q", hl.dsp.window.close(), { description = "Windows: close" })
hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }),
    { description = "Windows: fullscreen" })
-- Toggle floating: Super+Alt+Space — Super+V is clipboard history (D-37, D-93).
hl.bind(mod .. " + ALT + Space", hl.dsp.window.float({ action = "toggle" }),
    { description = "Windows: float/tile" })

-- Move focus and move windows with Super + arrow keys
local arrows = { { "Left", "l", "left" }, { "Right", "r", "right" }, { "Up", "u", "up" }, { "Down", "d", "down" } }
for _, a in ipairs(arrows) do
    hl.bind(mod .. " + " .. a[1], hl.dsp.focus({ direction = a[2] }),
        { description = "Windows: focus " .. a[3] })
    hl.bind(mod .. " + SHIFT + " .. a[1], hl.dsp.window.move({ direction = a[2] }),
        { description = "Windows: move " .. a[3] })
end

-- Workspaces 1…10 of the focused monitor on Super + 1…9, 0; move window with
-- Super + Shift + key (D-330)
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mod .. " + " .. key, workspaces.focus(i),
        { description = "Workspaces: switch " .. i })
    hl.bind(mod .. " + SHIFT + " .. key, workspaces.moveWindow(i),
        { description = "Workspaces: move window to " .. i })
end

-- Mouse: Super + left-drag (and middle-drag) moves, Super + right-drag resizes.
-- Dragging the border/gap between tiled windows resizes without a modifier
-- (general.resize_on_border = true, D-240).
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Windows: move (drag)" })
hl.bind(mod .. " + mouse:274", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Windows: resize (drag)" })

-- Window switcher: Alt+Tab cycles windows directly, Shift+Alt+Tab reverses (D-73, D-96)
hl.bind("ALT + Tab", hl.dsp.window.cycle_next(), { description = "Windows: next" })
hl.bind("ALT + SHIFT + Tab", hl.dsp.window.cycle_next({ next = false }), { description = "Windows: previous" })

-- Media / hardware keys (KEYS-3, OSD-1…3, MEDIA-2). media-keys.sh changes the
-- value then tells the shell to show its OSD.
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(mediaKeys .. " volume-up"),
    { locked = true, repeating = true, description = "Media: volume up" })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(mediaKeys .. " volume-down"),
    { locked = true, repeating = true, description = "Media: volume down" })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd(mediaKeys .. " mute"),
    { locked = true, repeating = true, description = "Media: mute output" })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd(mediaKeys .. " mic-mute"),
    { locked = true, repeating = true, description = "Media: mute microphone" })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd(mediaKeys .. " brightness-up"),
    { locked = true, repeating = true, description = "Media: brightness up" })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(mediaKeys .. " brightness-down"),
    { locked = true, repeating = true, description = "Media: brightness down" })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd(mediaKeys .. " play-pause"),
    { description = "Media: play/pause" })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd(mediaKeys .. " pause"),
    { description = "Media: pause" })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd(mediaKeys .. " next"),
    { description = "Media: next track" })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd(mediaKeys .. " previous"),
    { description = "Media: previous track" })

-- Screenshots (SESSION-7, D-42, D-51, D-52, D-53, D-97)
hl.bind("Print", hl.dsp.exec_cmd(
        "qs -c shell ipc call region screenshot 2>/dev/null || " .. screenshot .. " region"),
    { description = "Utilities: screenshot region" })
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd(
        "qs -c shell ipc call region screenshot 2>/dev/null || " .. screenshot .. " region"),
    { description = "Utilities: screenshot region (alternate)" })
hl.bind(mod .. " + Print", hl.dsp.exec_cmd(screenshot .. " full"),
    { description = "Utilities: screenshot full screen" })
hl.bind(mod .. " + SHIFT + Print", hl.dsp.exec_cmd(screenshot .. " window"),
    { description = "Utilities: screenshot active window" })

-- Added with later components (docs/what/keybinds.md):
--   (Phase 9 added Super+L and the lid switch binds above.)
