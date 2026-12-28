-- monitors.lua — monitor rules (SESSION-3, D-03, D-66, D-67)
--
-- Internal panel eDP-1: preferred mode (1920x1080@60 Hz), primary at 0,0,
-- scale 1 (D-66). Externals HDMI-A-1, DP-1, HDMI-A-2 (D-67): preferred mode,
-- scale 1, positioned right of the laptop (D-03). Catch-all: any other output,
-- preferred mode, automatic position, scale 1.
-- Manual display changes made in the shell display menu persist in Phase 7
-- (D-43); this file holds the Phase 4 defaults.

hl.monitor({ output = "eDP-1",    mode = "preferred", position = "0x0",        scale = 1 })
hl.monitor({ output = "HDMI-A-1", mode = "preferred", position = "auto-right", scale = 1 })
hl.monitor({ output = "DP-1",     mode = "preferred", position = "auto-right", scale = 1 })
hl.monitor({ output = "HDMI-A-2", mode = "preferred", position = "auto-right", scale = 1 })
hl.monitor({ output = "",         mode = "preferred", position = "auto",       scale = 1 })
