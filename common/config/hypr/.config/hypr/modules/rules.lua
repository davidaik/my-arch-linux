-- rules.lua — Hyprland layer rules for the Quickshell surfaces (DESIGN-6,
-- D-172, D-173).
--
-- The shell surfaces use the layered translucent palette (colLayer0 /
-- colLayer1); blur behind the layer windows gives the dots frosted-glass
-- treatment.
--
-- IMPORTANT (D-173): Hyprland blurs the whole layer window geometry, not only
-- the painted pixels. Several shell windows are full-screen transparent
-- overlays that only paint a small part of the screen:
--   - `quickshell-panel` (PanelHost): full-screen scrim, the control center
--     paints the 445 px right sidebar
--   - `quickshell-dock` (Dock, D-157): spans the screen and is masked to the
--     bottom dock strip
-- A plain `blur = true` on those namespaces blurred the ENTIRE screen. The
-- layer rule therefore sets `ignore_alpha = 0.5`: pixels with alpha below the
-- threshold (the transparent scrim / masked-out dock area) are not blurred,
-- so only the opaque dock and sidebar surfaces get the frosted background.
-- The control center sidebar is colLayer0 (alpha >= 0.78 even at maximum auto
-- background transparency), so it always passes the threshold.
--
-- Overlays that were never blurred before D-172 (launcher, overview, settings,
-- ...) are deliberately left out of this file to keep their existing look.

hl.layer_rule({ match = { namespace = "quickshell-bar" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell-panel" }, blur = true, ignore_alpha = 0.5 })
hl.layer_rule({ match = { namespace = "quickshell-dock" }, blur = true, ignore_alpha = 0.5 })
