//@ pragma ShellId shell
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000
//
// Quickshell shell — Phase 6 shell core, Phase 7 control center and Phase 8
// dock (SHELL-1…5, BAR, LAUNCH, NOTIF, OSD, OV, CHEAT, MEDIA, CLIP; CC, WIFI,
// DISP, AUDIO, BT, THEME, OCR, REC, SETTINGS; DOCK; SESS-1 session screen;
// D-07, D-09, D-20, D-26, D-71, D-112…D-134, D-146…D-151, D-181).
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

    // Restore night light, dimming and Bluetooth (D-307)
    Component.onCompleted: {
        DeviceState.start()
        // Follow playback for the media card (D-308)
        MediaSession.start()
    }

    // --- Notification daemon (NOTIF-1…6) ------------------------------------
    // The shell is the session's org.freedesktop.Notifications server; no
    // other daemon runs. Every notification is tracked so it stays in history
    // (NOTIF-3) even when DND or a fullscreen window suppresses its popup
    // (NOTIF-4, NOTIF-6, D-71).
    NotificationServer {
        id: notificationServer
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        actionIconsSupported: false
        imageSupported: true
        persistenceSupported: true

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
            case "wallpaper":
            case "translation":
            case "session":
                ShellState.toggleOverlay(name)
                break
            case "record":
                ShellState.toggleRecording()
                break
            case "notifications":
            case "control":
            case "wifi":
            case "bluetooth":
            case "audio":
                ShellState.togglePanel(name, ShellState.activeScreen, -1)
                break
            case "display":
                ShellState.openSettings("display")
                break
            default:
                console.log("shell ipc toggle: unknown surface '" + name + "'")
            }
        }

        // Open an overlay without toggling it closed (ocr.sh shows the
        // translation result — OCR-2, D-132)
        function open(name: string): void {
            ShellState.openOverlay(name)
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
            ShellState.toggleTheme()
        }

        // Lock screen (IDLE-3, D-180): the hypridle lock_cmd runs
        // `qs -c shell ipc call shell lock` (hypr/scripts/lock.sh).
        function lock(): void {
            ShellState.requestLock()
        }

        // Hard reload the shell QML (used by the Fonts settings so Tokens.js
        // re-reads the font families — D-205).
        function reload(): void {
            Quickshell.reload(true)
        }

        function state(): string {
            return "overlay=" + ShellState.overlay + " panel=" + ShellState.panel
                + " unread=" + ShellState.unread + " dnd=" + (ShellState.dnd ? "on" : "off")
                + " recording=" + (ShellState.recording ? "on" : "off")
                + " locked=" + (ShellState.screenLocked ? "on" : "off")
                + " focus=" + (ShellState.panelKeyboardFocus ? "on" : "off")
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

    // --- Session screen global shortcuts (SESS-1, D-182) -------------------
    // Dots-hyprland sessionScreen names: Ctrl+Alt+Delete binds
    // `quickshell:sessionToggle` in keybinds.lua; sessionOpen / sessionClose
    // are unbound hooks for user overrides (same as dots).
    GlobalShortcut {
        appid: "quickshell"
        name: "sessionToggle"
        description: "Toggle the session screen"
        onPressed: ShellState.toggleOverlay("session")
    }
    GlobalShortcut {
        appid: "quickshell"
        name: "sessionOpen"
        description: "Open the session screen"
        onPressed: ShellState.openOverlay("session")
    }
    GlobalShortcut {
        appid: "quickshell"
        name: "sessionClose"
        description: "Close the session screen"
        onPressed: {
            if (ShellState.overlay === "session")
                ShellState.closeOverlay()
        }
    }
    // Hold Super to show workspace numbers (SETTINGS-2, D-197 — dots
    // GlobalStates.superDown / workspaceNumber).
    GlobalShortcut {
        appid: "quickshell"
        name: "workspaceNumber"
        description: "Hold to show workspace numbers, release to show icons"
        onPressed: ShellState.superDown = true
        onReleased: ShellState.superDown = false
    }

    // --- Per-monitor bars (SHELL-3, BAR-1, BAR-14) --------------------------
    Variants {
        model: Quickshell.screens
        BarWindow {}
    }

    // Wallpaper, parallax and background widgets (THEME-1/5, SETTINGS-2,
    // D-201): the shell renders the wallpaper on a bottom layer per monitor
    // instead of hyprpaper (one shared wallpaper, THEME-5).
    Background {}

    // Full-screen fake screen rounding (SETTINGS-2, D-195): four overlay
    // corners per monitor, visibility follows ShellSettings.fakeScreenRounding.
    ScreenCorners {}

    // Dots-hyprland widget overlay (SETTINGS-2, D-205): Super+G or the
    // `overlay` IPC toggles the taskbar/canvas hosting the crosshair and
    // floating-image widgets; pinned widgets stay visible while closed.
    Overlay {}
    // Dots-hyprland region selector (SETTINGS-2, D-205): Quickshell
    // full-screen selector for screen snip, Google Lens, OCR and recording
    // (`region` IPC + quickshell:region* global shortcuts).
    RegionSelector {}

    // --- Overlays on the active monitor -------------------------------------
    Launcher {}
    Overview {}
    Cheatsheet {}
    Clipboard {}
    Osd {}
    NotificationPopups {}
    // Calendar + notifications, opened from the bar clock (D-311)
    DateTimePanel {}
    // Battery tooltip on the bar indicator (BAR-11, POWER-4, D-178)
    BatteryTooltip {}

    // Network, CPU and memory tooltip on the bar's resource group (BAR-6, D-348,
    // D-358)
    ResourceTooltip {}
    // Phase 7 (D-126…D-134): anchored panel host (Wi-Fi, Bluetooth, audio,
    // display), wallpaper selector, translation result, recording chooser and
    // recording indicator. The settings UI is a standalone application window
    // (`settings.qml`, D-202) started with `qs -p`, not a shell surface.
    PanelHost {}
    // Dots-hyprland `ii` right-sidebar control center (CC-1, D-172, D-204):
    // its own 460 px right-edge layer window (`quickshell:sidebarRight`) with
    // Hyprland's `slide right` animation, shadow and click-outside focus grab.
    SidebarRight {}
    // Dots-hyprland left sidebar (SETTINGS-2, D-205): Super+A / left screen
    // corners open the translator sidebar (`quickshell:sidebarLeft`).
    SidebarLeft {}
    WallpaperSelector {}
    TranslationOverlay {}
    RecordingChooser {}
    RecordingIndicator {}
    // Phase 11 (SESS-1, D-181): dots-hyprland session screen (Ctrl+Alt+Delete)
    // — full-screen action grid with package-manager/download warnings.
    SessionMenu {}
    // Phase 8 (D-146…D-151): bottom auto-hiding dock on the primary display.
    Dock {}
    // Phase 9 (POWER-6, D-80, D-160): low-battery warning at the configured
    // low and critical thresholds.
    BatteryAlert {}
    // Power mode, idle timeouts and power button from Settings → Power (D-342)
    PowerPolicy {}
    // Audio earbang protection (SETTINGS-2, D-196): abrupt volume changes and
    // levels above the configured cap are rejected.
    AudioProtection {}
    // Keep-awake idle inhibitor (dots Idle service, D-227): held while the
    // control center's Keep awake toggle is on.
    IdleInhibit {}
    // On-screen keyboard (dots OnScreenKeyboard, D-227): bottom overlay layer
    // driven by the Virtual Keyboard quick toggle, the `osk` IPC and the
    // oskToggle/oskOpen/oskClose global shortcuts.
    OnScreenKeyboard {}
    // Phase 11 (IDLE-3/4/10, D-180): the in-shell lock screen — WlSessionLock
    // with a LockSurface per monitor and PAM authentication (hyprlock stays as
    // the fallback when the shell is not running).
    Lock {}
}
