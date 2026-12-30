-- rules.lua — Hyprland layer rules for the Quickshell surfaces (DESIGN-6,
-- D-172 — dots-hyprland `hl.layer_rule` over `quickshell:.*`).
--
-- The shell surfaces use the layered translucent palette (colLayer0 /
-- colLayer1); blur behind the layer windows gives the dots frosted-glass
-- treatment. The control center sidebar lives in the `quickshell-panel`
-- namespace (PanelHost), so this rule also blurs behind the right sidebar.

hl.layer_rule({ match = { namespace = "quickshell-bar" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell-panel" }, blur = true,
    blur_popups = true })
hl.layer_rule({ match = { namespace = "quickshell-notification-history" },
    blur = true })
hl.layer_rule({ match = { namespace = "quickshell-notifications" },
    blur = true, blur_popups = true })
hl.layer_rule({ match = { namespace = "quickshell-launcher" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell-overview" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell-dock" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell-settings" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell-wallpaper" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell-cheatsheet" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell-clipboard" }, blur = true })
