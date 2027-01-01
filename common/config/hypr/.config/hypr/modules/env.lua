-- env.lua — session environment (SESSION-1, SESSION-5/6, D-75, D-84, D-98,
-- D-187)

-- Desktop identity for xdg-desktop-portal selection (D-84)
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")

-- Qt apps: Wayland with X11 fallback (Phase 12, D-248/FILES-64: the KDE
-- platform theme, XDG_MENU_PREFIX=plasma- and the generated kdeglobals were
-- removed with Dolphin/Konsole; no Qt apps remain in the default set).
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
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
