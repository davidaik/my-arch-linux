-- autostart.lua — session services started with Hyprland (SESSION-5, D-83,
-- D-84, D-86, D-88, D-99)

hl.on("hyprland.start", function()
    -- Polkit agent (D-83). Arch package path — /usr/lib/hyprpolkitagent/hyprpolkitagent.
    hl.exec_cmd("/usr/lib/hyprpolkitagent/hyprpolkitagent")

    -- Secrets service (D-74, D-88). PAM unlock is configured with greetd in Phase 5;
    -- until then the login keyring is not unlocked by PAM.
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")

    -- XDG portals (D-84) are D-Bus activated; portal preference file:
    --   ~/.config/xdg-desktop-portal/portals.conf
    -- and XDG_CURRENT_DESKTOP=Hyprland is set in modules/env.lua.
    -- Removable media (D-86): udiskie runs from the enabled systemd user unit
    --   udiskie.service (enabled by common/scripts/hyprland.sh).
    -- Shell, hypridle and hyprlock are added in Phases 6 and 9.
end)
