-- rules.lua — Hyprland window, workspace and layer rules (DESIGN-6, D-172,
-- D-173, D-305).
--
-- The shell surfaces use the layered translucent palette (colLayer0 /
-- colLayer1); blur behind the layer windows gives the dots frosted-glass
-- treatment.
--
-- IMPORTANT (D-173): Hyprland blurs the whole layer window geometry, not only
-- the painted pixels. Several shell windows are full-screen transparent
-- overlays that only paint a small part of the screen:
--   - `quickshell-panel` (PanelHost): full-screen scrim for the anchored
--     Wi-Fi/Bluetooth/audio/display/tray popups
--   - `quickshell-dock` (Dock, D-157): spans the screen and is masked to the
--     bottom dock strip
--   - `quickshell-bar` (BarWindow): 40 px surface + the 23 px transparent
--     corner-decorator strip below it (D-170); the strip is hidden by
--     ignore_alpha below
-- A plain `blur = true` on those namespaces blurred the ENTIRE layer window
-- (the whole screen for the dock/panel, a blurred band under the bar for the
-- bar). The layer rule therefore sets `ignore_alpha = 0.02`: pixels with alpha
-- below the threshold (the transparent scrim / masked-out dock area / corner
-- strip) are not blurred, so only the painted bar, dock and sidebar surfaces
-- get the frosted background. They are colLayer0 (alpha >= 0.03 at the
-- maximum transparency amount, D-320), so they always pass the threshold.
--
-- Overlays that were never blurred before D-172 (overview, clipboard, ...)
-- are deliberately left out of this file to keep their existing look. The
-- settings UI is not a layer surface at all since D-202 (real application
-- window, `settings.qml` — floated by the window rule below).

-- Blurred wallpaper behind panels (dots: xray on every layer). Without this rule
-- an open layer ignores decoration.blur.xray and blurs the windows behind it,
-- but its fade-out follows the option. Settings > Quick > Behind panels
-- redefines this named rule together with the option (session-apply.sh, D-319).
hl.layer_rule({ name = "behind-panels", match = { namespace = ".*" }, xray = true })
hl.layer_rule({ match = { namespace = "quickshell-bar" }, blur = true, ignore_alpha = 0.02 })
hl.layer_rule({ match = { namespace = "quickshell-panel" }, blur = true, ignore_alpha = 0.02, no_anim = true })
-- Calendar and notifications panel (DateTimePanel, D-311): full-screen scrim too
hl.layer_rule({ match = { namespace = "quickshell-datetime" }, blur = true, ignore_alpha = 0.02, no_anim = true })
-- Bar tooltips (BarTooltip, D-344, D-348, D-358): the window spans the screen edge,
-- QML sets the blurred region
hl.layer_rule({ match = { namespace = "quickshell-popup" }, blur = true, ignore_alpha = 0.02, no_anim = true })
-- App launcher (D-355): full-screen window, QML sets the blurred region
hl.layer_rule({ match = { namespace = "quickshell-launcher" }, blur = true, ignore_alpha = 0.02, no_anim = true })
hl.layer_rule({ match = { namespace = "quickshell-dock" }, blur = true, ignore_alpha = 0.02 })
-- Control center right sidebar (dots-hyprland `quickshell:sidebarRight`,
-- D-204): a dedicated 460 px layer window, blurred; it slides by
-- itself (D-357). The window
-- also carries the 5 px/10 px transparent margins and the elevation-shadow
-- pixels around the 445 px surface; without `ignore_alpha` Hyprland blurred
-- those too (a pale halo around the sidebar). Dots puts `ignore_alpha = 0.79`
-- on every `quickshell:.*` namespace; we use 0.02 like the bar/panel/dock so the
-- surface (colLayer0, alpha >= 0.03 at max transparency, D-320) always passes
-- while the transparent margins do not. The shadow is above it, so panels with
-- a shadow also set BackgroundEffect.blurRegion in their QML. The closing
-- animation ignores that region, so they animate themselves with SurfaceMotion and
-- have `no_anim` here (D-356, D-357).
hl.layer_rule({ match = { namespace = "quickshell:sidebarRight" }, blur = true, ignore_alpha = 0.02 })
hl.layer_rule({ match = { namespace = "quickshell:sidebarRight" }, no_anim = true })
-- Left sidebar (dots-hyprland `quickshell:sidebarLeft`, D-205): same frosted
-- surface treatment as the right sidebar, sliding in from the left.
hl.layer_rule({ match = { namespace = "quickshell:sidebarLeft" }, blur = true, ignore_alpha = 0.02 })
hl.layer_rule({ match = { namespace = "quickshell:sidebarLeft" }, no_anim = true })
-- Widget overlay (dots-hyprland `quickshell:overlay`, D-205): instant,
-- alpha-aware like dots.
hl.layer_rule({ match = { namespace = "quickshell:overlay" }, no_anim = true, ignore_alpha = 1 })
-- Region selector (dots-hyprland `quickshell:regionSelector`, D-205): no
-- open animation for the frozen-screen selector.
hl.layer_rule({ match = { namespace = "quickshell:regionSelector" }, no_anim = true })
-- Corner-open screen rounding layer (dots-hyprland `quickshell:screenCorners`,
-- D-205): dots popin animation.
hl.layer_rule({ match = { namespace = "quickshell:screenCorners" }, animation = "popin 120%" })

-- Window decoration rules matching dots-hyprland `hyprland/rules.lua` (D-305):
-- no blur behind application windows, shadows only on floating windows, and a
-- wider outer gap on the special workspace. The pinned-window border is
-- palette-dependent and lives in colors.lua.
hl.window_rule({ match = { class = ".*" }, no_blur = true })
hl.window_rule({ match = { float = false }, no_shadow = true })
hl.workspace_rule({ workspace = "special:special", gaps_out = 30 })

-- Settings window (D-202): a real application window (Quickshell
-- ApplicationWindow, `qs -p .../settings.qml`), floated like dots-hyprland
-- `hl.window_rule({match = {title = "^(illogical-impulse Settings)$"},
-- float = true})` by default. The Window mode setting replaces this named rule
-- from hyprland-settings.lua (session-apply.sh, D-323).
hl.window_rule({ name = "settings-window", match = { title = "^(my-arch-linux Settings)$" }, float = true })
-- Translucent like the panels, so it gets their blur: the exception to the
-- general no_blur rule above, which must come first (D-321).
hl.window_rule({ match = { title = "^(my-arch-linux Settings)$" }, no_blur = false })

-- Files window (Phase 12, FILES-1, D-249): standalone Quickshell
-- ApplicationWindow launched by files-open.sh (`qs -p .../files.qml`), floated
-- like the settings window by default. files-open.sh re-evaluates this named
-- rule before each launch to apply the Window mode setting (D-303).
hl.window_rule({ name = "files-window", match = { title = "^(Files)$" }, float = true })
-- Blurred like the settings window (D-321)
hl.window_rule({ match = { title = "^(Files)$" }, no_blur = false })
