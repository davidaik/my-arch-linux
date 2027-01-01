-- hyprland.lua — Hyprland session configuration (Phase 4; SESSION-2/3/4/10)
--
-- Deployed from the repo via GNU stow (stow package `hypr`, D-13). Do not edit
-- the stowed file by hand — edit common/config/hypr/.config/hypr/ and re-stow.
--
-- Hyprland 0.57 loads Lua configuration (D-95). Modules live in
-- ~/.config/hypr/modules/ and are loaded in this order: colours first (the
-- border colours other modules rely on), then environment, monitors, input,
-- decorations, rules, animations, saved shell settings (state, which overrides
-- the defaults before it), keybinds and autostart.

require("modules.colors")
require("modules.env")
require("modules.monitors")
require("modules.input")
require("modules.decoration")
require("modules.rules")
require("modules.animations")
require("modules.state")
require("modules.keybinds")
require("modules.autostart")
