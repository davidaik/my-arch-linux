-- autostart.lua — session services started with Hyprland (SESSION-5, D-83,
-- D-84, D-86, D-88, D-99, D-114, D-116, D-161)

local shellStart = "bash $HOME/.config/hypr/scripts/shell-start.sh"

hl.on("hyprland.start", function()
    -- Polkit agent (D-83). Arch package path — /usr/lib/hyprpolkitagent/hyprpolkitagent.
    hl.exec_cmd("/usr/lib/hyprpolkitagent/hyprpolkitagent")

    -- Secrets service (D-74, D-88). PAM unlock is configured with greetd in Phase 5.
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")

    -- Clipboard history recording (CLIP-1, CLIP-4, SESSION-8, D-28, D-116):
    -- cliphist stores text and image clipboard changes in its persistent
    -- database (~/.cache/cliphist/db); the shell's clipboard overlay (Super+V)
    -- browses it.
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- XDG portals (D-84) are D-Bus activated; portal preference file:
    --   ~/.config/xdg-desktop-portal/portals.conf
    -- and XDG_CURRENT_DESKTOP=Hyprland is set in modules/env.lua.
    -- Removable media (D-86): udiskie runs from the enabled systemd user unit
    --   udiskie.service (enabled by common/scripts/hyprland.sh).
    -- Shell (SHELL-1, SHELL-3, D-114): the Quickshell shell starts with the
    -- session as one `quickshell -c shell` process; shell-start.sh restarts it
    -- about once a second while Hyprland is running and exits with the session.
    hl.exec_cmd(shellStart)

    -- Phase 7 (THEME-1/5, DISP-5, SETTINGS-3, D-130/D-131/D-134): the
    -- wallpaper is rendered by the Quickshell Background layer (D-201 — the
    -- old wallpaper daemon was removed), and session-apply.sh re-applies the
    -- persisted monitor layout, Hyprland input/animation/blur settings and the
    -- GTK/Qt appearance.
    hl.exec_cmd("bash $HOME/.config/hypr/scripts/session-apply.sh")

    -- Phase 9 (IDLE-1…12, D-06, D-41, D-161): hypridle owns the idle timeline
    -- (DPMS → lock → lock+suspend), lock-before-sleep and idle-inhibitor
    -- handling. hyprlock is started on demand through logind's Lock signal
    -- (lock_cmd in ~/.config/hypr/hypridle.conf). idle-apply.sh starts it with
    -- the timeouts from Settings → Power (IDLE-13, D-342).
    hl.exec_cmd("bash $HOME/.config/hypr/scripts/idle-apply.sh")
end)
