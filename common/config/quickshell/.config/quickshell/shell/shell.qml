//@ pragma ShellId shell
//
// Quickshell shell — Phase 6 shell core (SHELL-1…5, BAR, LAUNCH, NOTIF, OSD,
// OV, CHEAT, MEDIA, CLIP; D-07, D-09, D-20, D-26, D-71, D-112…D-115).
//
// Started with the session by ~/.config/hypr/scripts/shell-start.sh from
// modules/autostart.lua (it restarts `quickshell -c shell` while Hyprland runs
// — SHELL-1, D-114). One process owns every surface: the per-monitor
// bar, notification daemon + popups + history, launcher, OSD, overview,
// cheatsheet, clipboard history, media controls and the Phase 7 panel hooks.
//
// Keybinds in ~/.config/hypr/modules/keybinds.lua call
//   qs -c shell ipc call shell toggle <launcher|overview|cheatsheet|clipboard|notifications|control|...>
// This IpcHandler is the single entry point for shell actions.

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import "shared"
import "shared/Tokens.js" as Tokens

ShellRoot {
    id: root

    // --- Notification daemon (NOTIF-1…6) ------------------------------------
    // The shell is the session's org.freedesktop.Notifications server; no
    // other daemon runs. Every notification is tracked so it stays in history
    // (NOTIF-3) even when DND or a fullscreen window suppresses its popup
    // (NOTIF-4, NOTIF-6, D-71).
    NotificationServer {
        id: notificationServer
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        actionIconsSupported: false
        imageSupported: true
        persistenceSupported: false

        onNotification: (notification) => {
            ShellState.addNotification(notification)
        }
    }

    // --- IPC entry point for Hyprland keybinds / scripts --------------------
    IpcHandler {
        target: "shell"

        function toggle(name: string): void {
            switch (name) {
            case "launcher":
            case "overview":
            case "cheatsheet":
            case "clipboard":
                ShellState.toggleOverlay(name)
                break
            case "notifications":
            case "control":
            case "wifi":
            case "bluetooth":
            case "audio":
            case "display":
                ShellState.togglePanel(name, ShellState.activeScreen, -1)
                break
            default:
                console.log("shell ipc toggle: unknown surface '" + name + "'")
            }
        }

        function close(): void {
            ShellState.closeAll()
        }

        function osd(kind: string): void {
            ShellState.showOsd(kind)
        }

        function dnd(on: bool): void {
            ShellState.setDnd(on)
        }

        function toggleDnd(): void {
            ShellState.toggleDnd()
        }

        function toggleTheme(): void {
            Theme.toggleDark()
        }

        function state(): string {
            return "overlay=" + ShellState.overlay + " panel=" + ShellState.panel
                + " unread=" + ShellState.unread + " dnd=" + (ShellState.dnd ? "on" : "off")
        }
    }

    // --- Esc closes any open surface without stealing keyboard focus --------
    // Hyprland binds Escape non_consumingly (keybinds.lua) to the global
    // shortcut `quickshell:shell-close`; the key still reaches the focused app
    // while the shell closes its panel/overlay (SHELL-2, D-123).
    GlobalShortcut {
        appid: "quickshell"
        name: "shell-close"
        description: "Close the open shell panel or overlay"
        onPressed: ShellState.closeAll()
    }

    // --- Per-monitor bars (SHELL-3, BAR-1, BAR-14) --------------------------
    Variants {
        model: Quickshell.screens
        BarWindow {}
    }

    // --- Overlays on the active monitor -------------------------------------
    Launcher {}
    Overview {}
    Cheatsheet {}
    Clipboard {}
    Osd {}
    NotificationPopups {}
    NotificationHistory {}
    PanelPlaceholder {}
}
