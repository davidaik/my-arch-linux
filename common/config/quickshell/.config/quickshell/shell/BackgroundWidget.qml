import QtQuick
import Quickshell
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Base background widget on the shell's Background layer (D-201; dots
// AbstractBackgroundWidget + AbstractWidget). Handles the placement strategy
// (free drag with saved position, leastBusy / mostBusy via the Pillow
// least-busy-region script), readable text colour from the wallpaper's
// dominant colour, and the drag/save round trip.
//
// Children position themselves inside this MouseArea; subclasses bind
// placementStrategy / widgetX / widgetY / screenW / screenH / wallpaperPath
// from ShellSettings.
MouseArea {
    id: root

    property string placementStrategy: "free"
    property real widgetX: 0
    property real widgetY: 0
    property real screenW: 0
    property real screenH: 0
    property string wallpaperPath: ""
    property bool locked: false
    property bool visibleWhenLocked: false
    property bool needsColText: false

    property color dominantColor: Theme.c.colPrimary
    readonly property bool dominantColorIsDark: dominantColor.hslLightness < 0.5
    readonly property string colText: {
        if (locked)
            return Theme.c.colOnLayer0
        return Tokens.withLightness(String(Theme.c.colPrimary),
            dominantColorIsDark ? 0.8 : 0.12)
    }

    // Result of the least-busy-region script (screen pixels, top-left).
    property real busyCenterX: -1
    property real busyCenterY: -1

    readonly property bool draggable: placementStrategy === "free" && !locked

    readonly property real targetX: {
        var raw = placementStrategy === "free"
            ? widgetX
            : (busyCenterX >= 0 ? busyCenterX - width / 2 : widgetX)
        return Math.max(0, Math.min(raw, Math.max(0, screenW - width)))
    }
    readonly property real targetY: {
        var raw = placementStrategy === "free"
            ? widgetY
            : (busyCenterY >= 0 ? busyCenterY - height / 2 : widgetY)
        return Math.max(0, Math.min(raw, Math.max(0, screenH - height)))
    }

    signal moved(real x, real y)

    width: implicitWidth
    height: implicitHeight
    visible: opacity > 0
    opacity: (locked && !visibleWhenLocked) ? 0 : 1
    acceptedButtons: draggable ? Qt.LeftButton : Qt.NoButton
    cursorShape: draggable
        ? (drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor

    drag.target: draggable ? root : undefined
    drag.minimumX: 0
    drag.minimumY: 0
    drag.maximumX: Math.max(0, screenW - width)
    drag.maximumY: Math.max(0, screenH - height)

    onReleased: {
        if (draggable)
            root.moved(root.x, root.y)
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.OutCubic
        }
    }
    Behavior on x {
        enabled: !drag.active
        NumberAnimation {
            duration: Theme.motion(Tokens.durationFastSpatial)
            easing.type: Easing.OutCubic
        }
    }
    Behavior on y {
        enabled: !drag.active
        NumberAnimation {
            duration: Theme.motion(Tokens.durationFastSpatial)
            easing.type: Easing.OutCubic
        }
    }

    // Keep x/y bound to the computed target except while dragging.
    Binding {
        target: root
        property: "x"
        value: root.targetX
        when: !root.drag.active
        restoreMode: Binding.RestoreBindingOrValue
    }
    Binding {
        target: root
        property: "y"
        value: root.targetY
        when: !root.drag.active
        restoreMode: Binding.RestoreBindingOrValue
    }

    function refreshPlacementIfNeeded() {
        if (locked || !root.visible)
            return
        if (placementStrategy === "free" && !needsColText)
            return
        if (wallpaperPath === "")
            return
        placementProc.running = false
        placementProc.running = true
    }

    onPlacementStrategyChanged: refreshPlacementIfNeeded()
    onWallpaperPathChanged: refreshPlacementIfNeeded()
    onScreenWChanged: refreshPlacementIfNeeded()
    onScreenHChanged: refreshPlacementIfNeeded()
    onNeedsColTextChanged: refreshPlacementIfNeeded()
    Component.onCompleted: refreshPlacementIfNeeded()

    Process {
        id: placementProc
        command: {
            var args = [
                "python3", Quickshell.shellPath("scripts/least-busy-region.py"),
                "--screen-width", String(Math.round(root.screenW)),
                "--screen-height", String(Math.round(root.screenH)),
                "--width", "300",
                "--height", "300",
                "--horizontal-padding", "200",
                "--vertical-padding", "200"
            ]
            if (root.placementStrategy === "mostBusy")
                args.push("--busiest")
            args.push(root.wallpaperPath)
            return args
        }
        stdout: StdioCollector {
            id: placementOutput
            onStreamFinished: {
                var text = String(placementOutput.text || "").trim()
                if (text.length === 0)
                    return
                try {
                    var parsed = JSON.parse(text)
                    if (parsed.dominant_color)
                        root.dominantColor = String(parsed.dominant_color)
                    if (root.placementStrategy !== "free"
                        && parsed.center_x !== undefined && parsed.center_y !== undefined) {
                        root.busyCenterX = Number(parsed.center_x)
                        root.busyCenterY = Number(parsed.center_y)
                    }
                } catch (e) {
                    console.warn("[BackgroundWidget] placement parse failed: " + e.message)
                }
            }
        }
    }
}
