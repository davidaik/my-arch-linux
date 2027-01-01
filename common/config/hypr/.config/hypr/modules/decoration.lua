-- decoration.lua — Hyprland decoration tokens (SESSION-2, DESIGN-2/6/7/10)
--
-- Mirrors the Hyprland mapping in docs/what/design-system.md (D-17…D-25, D-47).
-- Border colours live in colors.lua (palette-dependent, D-36). Changing a token
-- in the design system updates this file in the same commit (DESIGN-2 rule 3).

hl.config({
    general = {
        layout         = "dwindle",
        gaps_in        = 4,
        gaps_out       = 5,
        gaps_workspaces = 50,
        border_size    = 1,

        -- dots-hyprland hyprland/general.lua: dragging the border/gap between
        -- two tiled windows resizes the tiling split without a modifier (D-240);
        -- window/monitor snapping while moving or resizing.
        resize_on_border = true,
        snap = {
            enabled      = true,
            window_gap   = 4,
            monitor_gap  = 5,
            respect_gaps = true,
        },
    },

    decoration = {
        rounding       = 18,
        rounding_power = 2.5,

        active_opacity     = 1.0,
        inactive_opacity   = 1.0,
        fullscreen_opacity = 1.0,

        dim_inactive = true,
        dim_strength = 0.05,
        dim_special  = 0.2,

        blur = {
            enabled              = true,
            -- Default; Settings > Quick > Behind panels overrides it (D-319)
            xray                 = true,
            -- Blur follows the surface opacity. With the default (true) a
            -- closing layer fades faster than the blur behind it, and xray
            -- shows that as a cutout through the windows to the wallpaper
            -- (D-318).
            ignore_opacity       = false,
            -- Default; Settings > Quick > Blur amount overrides it (D-322)
            size                 = 10,
            passes               = 3,
            brightness           = 1,
            noise                = 0.05,
            contrast             = 0.89,
            vibrancy             = 0.5,
            vibrancy_darkness    = 0.5,
            popups               = false,
            popups_ignorealpha   = 0.6,
            input_methods        = true,
            -- Design-system mapping calls this ignorealpha; the Hyprland 0.57
            -- option name is input_methods_ignorealpha (D-95).
            input_methods_ignorealpha = 0.8,
        },

        shadow = {
            enabled      = true,
            range        = 20,
            offset       = { 0, 2 },
            render_power = 4,
            color        = "rgba(00000020)",
        },
    },

    animations = {
        enabled = true,
    },
})
