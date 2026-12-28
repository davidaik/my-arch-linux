-- keybinds.lua — keybind skeleton (KEYS-1…5, SESSION-7, D-42, D-44, D-51…D-53,
-- D-73, D-93, D-96, D-97)
--
-- Reference: docs/what/keybinds.md. Only actions that exist in Phase 4 are
-- bound here; binds for shell features (launcher, control center, notification
-- history, overview, clipboard history, cheatsheet, settings, wallpaper, theme
-- toggle, OCR, screen recording) are added in Phases 6–9, and the lock bind
-- (Super+L) in Phase 9. The hardware media keys that drive MPRIS players are
-- added with the shell's media controls (Phase 6).

local mod        = "SUPER"
local terminal   = "foot"
-- Screenshot helper is stored non-executable (D-13 scripting rule) — run via bash.
local screenshot = "bash $HOME/.config/hypr/scripts/screenshot.sh"

-- Terminal (D-11)
hl.bind(mod .. " + Return", hl.dsp.exec_cmd(terminal), { description = "Terminal" })

-- Windows
hl.bind(mod .. " + Q", hl.dsp.window.close(), { description = "Window: close" })
hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }),
    { description = "Window: fullscreen" })
-- Toggle floating: Super+Alt+Space — Super+V is clipboard history (D-37, D-93).
hl.bind(mod .. " + ALT + Space", hl.dsp.window.float({ action = "toggle" }),
    { description = "Window: float/tile" })

-- Move focus and move windows with Super + arrow keys
local arrows = { { "Left", "l" }, { "Right", "r" }, { "Up", "u" }, { "Down", "d" } }
for _, a in ipairs(arrows) do
    hl.bind(mod .. " + " .. a[1], hl.dsp.focus({ direction = a[2] }),
        { description = "Window: focus " .. a[2] })
    hl.bind(mod .. " + SHIFT + " .. a[1], hl.dsp.window.move({ direction = a[2] }),
        { description = "Window: move " .. a[2] })
end

-- Workspaces 1…10 on Super + 1…9, 0; move window with Super + Shift + key
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mod .. " + " .. key, hl.dsp.focus({ workspace = i }),
        { description = "Workspace: switch " .. i })
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }),
        { description = "Workspace: move window to " .. i })
end

-- Mouse: Super + left-drag moves, Super + right-drag resizes
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Window: move (drag)" })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Window: resize (drag)" })

-- Window switcher: Alt+Tab cycles windows directly, Shift+Alt+Tab reverses (D-73, D-96)
hl.bind("ALT + Tab", hl.dsp.window.cycle_next(), { description = "Window: next" })
hl.bind("ALT + SHIFT + Tab", hl.dsp.window.cycle_next({ next = false }), { description = "Window: previous" })

-- Hardware keys (KEYS-3). OSD feedback is added with the shell in Phase 6.
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"),
    { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
    { locked = true, repeating = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -q set 5%+"),
    { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -q set 5%-"),
    { locked = true, repeating = true })

-- Screenshots (SESSION-7, D-42, D-51, D-52, D-53, D-97)
hl.bind("Print", hl.dsp.exec_cmd(screenshot .. " region"),
    { description = "Screenshot: region" })
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd(screenshot .. " region"),
    { description = "Screenshot: region (alternate)" })
hl.bind(mod .. " + Print", hl.dsp.exec_cmd(screenshot .. " full"),
    { description = "Screenshot: full screen" })
hl.bind(mod .. " + SHIFT + Print", hl.dsp.exec_cmd(screenshot .. " window"),
    { description = "Screenshot: active window" })

-- Added with later components (docs/what/keybinds.md):
--   Phase 6: Super+Space launcher, Super+C control center, Super+N notification
--            history, Super+Tab overview, Super+V clipboard history (D-37),
--            Super+/ cheatsheet, Super+Comma settings, Super+Shift+W wallpaper
--            selector, Ctrl+Super+Shift+D theme toggle, Super+Shift+X OCR,
--            Super+Shift+R recording, media keys (playerctl)
--   Phase 9: Super+L lock screen (hyprlock)
