-- state.lua — settings saved by the shell (SETTINGS-3, DISP-5, D-306)
--
-- Loaded last, so saved settings win over the defaults in the other modules on
-- every config load: session start, `hyprctl reload` and automatic reloads.
-- The files are generated in ~/.config/quickshell-state; never edit them:
--   hyprland-settings.lua   session-apply.sh, from settings.json
--   hyprland-monitors.lua   display-apply.sh, from monitors.json
-- A missing file means nothing was saved yet: the defaults stay. The palette
-- file is loaded the same way in colors.lua.

local stateDir = os.getenv("HOME") .. "/.config/quickshell-state/"

for _, name in ipairs({ "hyprland-settings.lua", "hyprland-monitors.lua" }) do
    local chunk = loadfile(stateDir .. name)
    if chunk then
        pcall(chunk)
    end
end
