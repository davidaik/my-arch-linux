-- input.lua — keyboard, touchpad and touchscreen (SESSION-4, D-12, D-41, D-65)
--
-- Keyboard layout us (D-12); touchpad natural scrolling (D-65) and
-- tap-to-click (D-41); touchscreen handled by Hyprland/libinput with no custom
-- gestures in v1 (SESSION-4).

hl.config({
    input = {
        kb_layout  = "us",
        kb_variant = "",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",

        repeat_rate  = 40,
        repeat_delay = 300,
        sensitivity  = 0,

        touchpad = {
            natural_scroll           = true,   -- D-65
            tap_to_click             = true,   -- D-41
            clickfinger_behavior     = false,
            disable_while_typing     = true,
            middle_button_emulation  = false,
        },

        touchdevice = {
            enabled = true,
        },
    },
})
