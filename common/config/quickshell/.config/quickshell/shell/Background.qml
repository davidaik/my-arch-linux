import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Background — the shell-rendered wallpaper layer (THEME-1/5, SETTINGS-2,
// D-201; dots-hyprland Background.qml). Replaces hyprpaper: one bottom-layer
// panel per monitor draws the shared wallpaper with parallax (vertical,
// workspace and sidebar parallax + zoom), hides while a window is fullscreen
// on that monitor, and hosts the background widget canvas (clock + weather).
//
// The lock screen keeps its own blurred screenshot surface (LockSurface); the
// locked clock style is rendered there with the shared ClockContent.
Variants {
    id: root

    model: Quickshell.screens

    PanelWindow {
        id: win

        property var modelData

        readonly property var monitor: win.screen
            ? Hyprland.monitorFor(win.screen) : null
        readonly property bool fullscreenOnMonitor: {
            var ws = monitor ? monitor.activeWorkspace : null
            return ws ? !!ws.hasFullscreen : false
        }
        readonly property real screenW: win.screen ? win.screen.width : win.width
        readonly property real screenH: win.screen ? win.screen.height : win.height

        readonly property string wallpaperPath: ShellSettings.wallpaper

        // --- Parallax geometry ------------------------------------------------
        readonly property int activeWsId: {
            var ws = monitor ? monitor.activeWorkspace : null
            return ws ? ShellState.workspaceSlot(ws.id) : 1
        }
        readonly property int workspaceIndex: Math.max(0, activeWsId - 1)
        readonly property int totalWorkspaces: {
            var chunk = Math.max(1, ShellSettings.workspaceShown)
            var list = Hyprland.workspaces ? Hyprland.workspaces.values : []
            var last = activeWsId
            for (var i = 0; i < list.length; i++) {
                var w = list[i]
                if (!w || !w.monitor)
                    continue
                if (monitor && Number(w.monitor.id) === Number(monitor.id))
                    last = Math.max(last, ShellState.workspaceSlot(w.id))
            }
            return Math.max(chunk, Math.ceil(last / chunk) * chunk)
        }
        readonly property real workspaceFraction: totalWorkspaces <= 1
            ? 0.5
            : Math.max(0, Math.min(1, workspaceIndex / (totalWorkspaces - 1)))

        // Wallpaper native size from the decoded image (no magick identify
        // dependency; the fallback is the screen size so the first frame
        // already fills).
        readonly property real nativeW: wallpaper.status === Image.Ready
            ? Math.max(1, wallpaper.implicitWidth) : screenW
        readonly property real nativeH: wallpaper.status === Image.Ready
            ? Math.max(1, wallpaper.implicitHeight) : screenH
        readonly property real minSuitableScale: Math.max(screenW / nativeW,
            screenH / nativeH)
        readonly property real effectiveScale: minSuitableScale
            * ShellSettings.bgParallaxWorkspaceZoom
        readonly property real scaledW: nativeW * effectiveScale
        readonly property real scaledH: nativeH * effectiveScale
        readonly property real parallaxTotalX: Math.max(0, scaledW - screenW)
        readonly property real parallaxTotalY: Math.max(0, scaledH - screenH)
        readonly property bool verticalParallax: (ShellSettings.bgParallaxAutoVertical
            && nativeH > nativeW) || ShellSettings.bgParallaxVertical

        // dots GlobalStates.sidebarLeftOpen/rightOpen: our shell has no
        // sidebars, so the closest equivalent is an open overlay or bar panel.
        readonly property bool sidebarOpen: ShellState.overlay !== ""
            || ShellState.panel !== ""
        readonly property real sidebarFraction: ShellSettings.bgParallaxWorkspaceZoom
            / Math.max(1, ShellSettings.workspaceShown) / 2

        readonly property real usedFractionX: {
            var f = 0.5
            if (ShellSettings.bgParallaxEnableWorkspace && !verticalParallax)
                f = workspaceFraction
            if (ShellSettings.bgParallaxEnableSidebar && sidebarOpen)
                f += sidebarFraction
            return Math.max(0, Math.min(1, f))
        }
        readonly property real usedFractionY: {
            var f = 0.5
            if (ShellSettings.bgParallaxEnableWorkspace && verticalParallax)
                f = workspaceFraction
            return Math.max(0, Math.min(1, f))
        }

        screen: modelData
        visible: !fullscreenOnMonitor
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "quickshell:background"
        color: "transparent"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Image {
            id: wallpaper
            x: win.screenW > win.scaledW
                ? (win.screenW - win.scaledW) / 2
                : -win.parallaxTotalX * win.usedFractionX
            y: win.screenH > win.scaledH
                ? (win.screenH - win.scaledH) / 2
                : -win.parallaxTotalY * win.usedFractionY
            width: win.scaledW
            height: win.scaledH
            source: win.wallpaperPath !== ""
                ? "file://" + encodeURI(win.wallpaperPath) : ""
            asynchronous: true
            cache: false
            smooth: true
            fillMode: Image.PreserveAspectCrop
            opacity: status === Image.Ready ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: Theme.motion(Tokens.durationEnter) }
            }
            Behavior on x {
                NumberAnimation {
                    duration: Theme.motion(600)
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on y {
                NumberAnimation {
                    duration: Theme.motion(600)
                    easing.type: Easing.OutCubic
                }
            }
        }

        Item {
            id: widgetCanvas
            width: win.screenW
            height: win.screenH

            readonly property real parallaxFactor: ShellSettings.bgParallaxWidgetsFactor
                / Math.max(0.01, ShellSettings.bgParallaxWorkspaceZoom)
            readonly property real baseOffsetX: (win.screenW - wallpaper.width) / 2
            readonly property real baseOffsetY: (win.screenH - wallpaper.height) / 2

            x: (wallpaper.x - baseOffsetX) * parallaxFactor
            y: (wallpaper.y - baseOffsetY) * parallaxFactor

            FadeLoader {
                shown: ShellSettings.bgClockEnable
                    && !ShellSettings.bgClockShowOnlyWhenLocked
                sourceComponent: BackgroundClock {
                    screenW: win.screenW
                    screenH: win.screenH
                    wallpaperPath: win.wallpaperPath
                }
            }

            FadeLoader {
                shown: ShellSettings.bgWeatherEnable
                sourceComponent: BackgroundWeather {
                    screenW: win.screenW
                    screenH: win.screenH
                    wallpaperPath: win.wallpaperPath
                }
            }
        }
    }
}
