-- env.lua — session environment (SESSION-1, SESSION-5/6, D-75, D-84, D-98,
-- D-187)

-- Desktop identity for xdg-desktop-portal selection (D-84)
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")

-- Qt apps: Wayland with X11 fallback, theme through qt6ct (reads the
-- generated ~/.config/qt6ct/qt6ct.conf + MaterialYou colour scheme — D-75,
-- D-98, D-131, D-237). qt6ct keeps the Qt theme free of the KDE Plasma stack
-- that plasma-integration pulled in.
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")

-- Toolkits on Wayland
hl.env("GDK_BACKEND", "wayland,x11,*")
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

-- Cursor theme and size (DESIGN-16, D-75)
hl.env("XCURSOR_THEME", "Adwaita")
hl.env("XCURSOR_SIZE", "24")

-- ydotool socket: do NOT pin the ydotool socket env var here (D-228, D-229).
-- ydotoold ignores it and listens on $XDG_RUNTIME_DIR/.ydotool_socket; the
-- client defaults to the same path, so pinning /tmp/.ydotool_socket would
-- make the client and the daemon disagree.
