-- colors.lua — palette-dependent Hyprland tokens (DESIGN-2, DESIGN-4, D-36)
--
-- Static default palette until the Quickshell theme service writes the
-- wallpaper-derived Material You palette live (Phase 6, DESIGN-4; D-95).
-- Active border: palette accent (primary) at 0x55 alpha (D-36); inactive border
-- transparent. The reference's fixed teal #0DB7D4 is not adopted (D-36).

hl.config({
    general = {
        col = {
            active_border   = "rgba(8fcfd955)",
            inactive_border = "rgba(00000000)",
        },
    },
})
