import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// One full-screen frozen selection surface per monitor (dots-hyprland
// regionSelector/RegionSelection.qml adapted to my-arch).
//
// Opening freezes the screen (ScreencopyView + grim -o <monitor> to
// /tmp/quickshell/media/screenshot/image-<monitor>) and reads the monitor's
// targets: Hyprland windows (`hyprctl -j clients`), layer surfaces
// (`hyprctl -j layers`, top level, bar/dock/shell surfaces excluded) and
// detected content regions (shell/scripts/find-regions-venv.sh, optional).
// The pointer selects a rectangle or freehand circle; clicking a target selects
// it (padded by ShellSettings.regionSelectionPadding). On release the region is
// cropped by ScreenshotAction for the requested action (Copy/Edit/Search/OCR/
// Record). Right-click on Copy annotates instead. Esc or the close button
// dismisses. While recording, the surface keeps a breathing border around the
// recorded region until the record shortcut is pressed again (which stops
// wf-recorder through record.sh stop).
PanelWindow {
    id: root

    visible: false
    color: "transparent"
    WlrLayershell.namespace: "quickshell:regionSelector"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    // Modes
    enum SnipAction { Copy, Edit, Search, CharRecognition, Record, RecordWithSound }
    enum SelectionMode { RectCorners, Circle }
    enum Phase { Select, Post }

    property var action: RegionSelection.SnipAction.Copy
    property var selectionMode: RegionSelection.SelectionMode.RectCorners
    property var phase: RegionSelection.Phase.Select
    signal dismiss()

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string screenshotDir: "/tmp/quickshell/media/screenshot"
    readonly property string recordScriptPath: root.home + "/.config/hypr/scripts/record.sh"
    readonly property string screenshotPath:
        `${root.screenshotDir}/image-${root.screen ? String(root.screen.name) : "screen"}`

    // Styles (design tokens only)
    readonly property color overlayColor: Qt.alpha(Theme.c.colScrim, 0.4)
    readonly property color selectionBorderColor: Theme.c.colPrimary
    readonly property color selectionFillColor: Qt.alpha(Theme.c.colPrimary, 0.2)
    readonly property color windowBorderColor: Theme.c.colSecondary
    readonly property color windowFillColor: Qt.alpha(Theme.c.colSecondary, 0.15)
    readonly property color imageBorderColor: Theme.c.colTertiary
    readonly property color imageFillColor: Qt.alpha(Theme.c.colTertiary, 0.15)
    readonly property color onBorderColor: Theme.c.colOnPrimary
    readonly property real targetRegionOpacity: ShellSettings.regionTargetOpacity
    readonly property real contentRegionOpacity: ShellSettings.regionContentRegionOpacity

    RegionFunctions { id: regionFunctions }
    ScreenshotAction { id: screenshotActionHelper }

    // Hyprland monitor geometry (logical layout coordinates)
    readonly property var hyprlandMonitor: root.screen ? Hyprland.monitorFor(root.screen) : null
    readonly property real monitorScale:
        root.hyprlandMonitor && root.hyprlandMonitor.scale > 0
            ? Number(root.hyprlandMonitor.scale) : 1
    readonly property real monitorOffsetX:
        root.hyprlandMonitor && root.hyprlandMonitor.x !== undefined
            ? Number(root.hyprlandMonitor.x) : 0
    readonly property real monitorOffsetY:
        root.hyprlandMonitor && root.hyprlandMonitor.y !== undefined
            ? Number(root.hyprlandMonitor.y) : 0
    readonly property string monitorName:
        root.hyprlandMonitor && root.hyprlandMonitor.name
            ? String(root.hyprlandMonitor.name)
            : (root.screen ? String(root.screen.name) : "")
    readonly property int activeWorkspaceId:
        root.hyprlandMonitor && root.hyprlandMonitor.activeWorkspace
            ? Number(root.hyprlandMonitor.activeWorkspace.id) : 0

    // Raw Hyprland state (filled by hyprctl below)
    property var rawWindows: []
    property var rawLayers: ({})
    property var imageRegions: []
    readonly property real falsePositivePreventionRatio: 0.5

    // Target regions in screen-local logical pixels
    readonly property var layerRegions: {
        if (!root.rawLayers || !root.monitorName)
            return []
        const monitorLayers = root.rawLayers[root.monitorName]
        const levels = monitorLayers ? monitorLayers.levels : null
        const topLayers = levels ? levels["2"] : null
        if (!topLayers || !topLayers.length)
            return []
        const screenW = root.screen ? root.screen.width : 0
        const screenH = root.screen ? root.screen.height : 0
        const out = []
        for (let i = 0; i < topLayers.length; i++) {
            const layer = topLayers[i]
            if (!layer)
                continue
            const ns = String(layer.namespace || "")
            if (ns === "")
                continue
            // Ignore bar/dock/sidebar surfaces and the selector itself.
            if (ns.indexOf(":bar") >= 0 || ns.indexOf(":verticalBar") >= 0
                || ns.indexOf(":dock") >= 0 || ns.indexOf("-bar") >= 0
                || ns.indexOf("quickshell:regionSelector") >= 0
                || ns.indexOf("quickshell:sidebarRight") >= 0)
                continue
            let lx = Number(layer.x !== undefined ? layer.x : (layer.at ? layer.at[0] : 0))
            let ly = Number(layer.y !== undefined ? layer.y : (layer.at ? layer.at[1] : 0))
            const lw = Number(layer.w !== undefined ? layer.w : (layer.size ? layer.size[0] : 0))
            const lh = Number(layer.h !== undefined ? layer.h : (layer.size ? layer.size[1] : 0))
            if (lw <= 0 || lh <= 0)
                continue
            // Hyprland reports layer x/y either in global layout space or in
            // monitor-local space depending on the version; convert to local.
            if ((root.monitorOffsetX !== 0 || root.monitorOffsetY !== 0)
                && lx >= root.monitorOffsetX && ly >= root.monitorOffsetY
                && lx + lw <= root.monitorOffsetX + screenW + 1
                && ly + lh <= root.monitorOffsetY + screenH + 1) {
                lx -= root.monitorOffsetX
                ly -= root.monitorOffsetY
            }
            out.push({
                at: [lx, ly],
                size: [lw, lh],
                namespace: ns
            })
        }
        return out
    }

    readonly property var windowRegions: {
        const screenW = root.screen ? root.screen.width : 0
        const screenH = root.screen ? root.screen.height : 0
        let wins = []
        for (let i = 0; i < root.rawWindows.length; i++) {
            const w = root.rawWindows[i]
            if (!w || !w.workspace || Number(w.workspace.id) !== root.activeWorkspaceId)
                continue
            if (w.hidden === true || w.mapped === false)
                continue
            if (!w.at || !w.size)
                continue
            const lx = Number(w.at[0]) - root.monitorOffsetX
            const ly = Number(w.at[1]) - root.monitorOffsetY
            const lw = Number(w.size[0])
            const lh = Number(w.size[1])
            if (lw <= 0 || lh <= 0)
                continue
            if (lx + lw <= 0 || ly + lh <= 0 || lx >= screenW || ly >= screenH)
                continue
            wins.push({
                at: [lx, ly],
                size: [lw, lh],
                class: String(w.class || ""),
                title: String(w.title || ""),
                floating: !!w.floating
            })
        }
        // Floating windows first (on top of tiled ones).
        wins.sort(function (a, b) {
            if (a.floating === b.floating)
                return 0
            return a.floating ? -1 : 1
        })
        const filtered = regionFunctions.filterWindowRegionsByLayers(wins, root.layerRegions)
        return filtered.map(w => ({
            at: w.at,
            size: w.size,
            class: w.class,
            title: w.title
        }))
    }

    // Config
    readonly property bool isCircleSelection:
        root.selectionMode === RegionSelection.SelectionMode.Circle
    readonly property bool enableWindowRegions:
        ShellSettings.regionTargetWindows && !root.isCircleSelection
    readonly property bool enableLayerRegions:
        ShellSettings.regionTargetLayers && !root.isCircleSelection
    readonly property bool enableContentRegions: ShellSettings.regionTargetContent

    // Targeted region (click-to-select)
    property real targetedRegionX: -1
    property real targetedRegionY: -1
    property real targetedRegionWidth: 0
    property real targetedRegionHeight: 0

    function targetedRegionValid() {
        return root.targetedRegionX >= 0 && root.targetedRegionY >= 0
    }

    function setRegionToTargeted() {
        // Padding so borders are not cut off (dots selectionPadding).
        const padding = ShellSettings.regionSelectionPadding
        root.regionX = root.targetedRegionX - padding
        root.regionY = root.targetedRegionY - padding
        root.regionWidth = root.targetedRegionWidth + padding * 2
        root.regionHeight = root.targetedRegionHeight + padding * 2
    }

    function regionContains(region, x, y) {
        return region && region.at && region.size
            && region.at[0] <= x && x <= region.at[0] + region.size[0]
            && region.at[1] <= y && y <= region.at[1] + region.size[1]
    }

    function setTargeted(region) {
        root.targetedRegionX = region.at[0]
        root.targetedRegionY = region.at[1]
        root.targetedRegionWidth = region.size[0]
        root.targetedRegionHeight = region.size[1]
    }

    function clearTargeted() {
        root.targetedRegionX = -1
        root.targetedRegionY = -1
        root.targetedRegionWidth = 0
        root.targetedRegionHeight = 0
    }

    function updateTargetedRegion(x, y) {
        // Image (content) regions first, then layers, then windows.
        const imageRegion = root.imageRegions.find(r => root.regionContains(r, x, y))
        if (imageRegion) {
            root.setTargeted(imageRegion)
            return
        }
        const layerRegion = root.layerRegions.find(r => root.regionContains(r, x, y))
        if (layerRegion) {
            root.setTargeted(layerRegion)
            return
        }
        const windowRegion = root.windowRegions.find(r => root.regionContains(r, x, y))
        if (windowRegion) {
            root.setTargeted(windowRegion)
            return
        }
        root.clearTargeted()
    }

    // Selection geometry
    property real dragStartX: 0
    property real dragStartY: 0
    property real draggingX: 0
    property real draggingY: 0
    property real dragDiffX: 0
    property real dragDiffY: 0
    property bool draggedAway: (root.dragDiffX !== 0 || root.dragDiffY !== 0)
    property bool dragging: false
    property list<point> points: []
    property var mouseButton: null

    property real regionWidth: Math.abs(root.draggingX - root.dragStartX)
    property real regionHeight: Math.abs(root.draggingY - root.dragStartY)
    property real regionX: Math.min(root.dragStartX, root.draggingX)
    property real regionY: Math.min(root.dragStartY, root.draggingY)

    // --- Frozen screenshot and target detection -----------------------------
    property bool screenshotDone: false

    TempScreenshotProcess {
        id: screenshotProc
        running: true
        screen: root.screen
        screenshotDir: root.screenshotDir
        onExited: function (exitCode, exitStatus) {
            root.screenshotDone = true
            if (root.enableContentRegions && exitCode === 0)
                imageDetectionProcess.running = true
        }
    }

    Process {
        id: imageDetectionProcess
        command: ["bash", Quickshell.shellPath("scripts/find-regions-venv.sh"),
            "--hyprctl",
            "--image", root.screenshotPath,
            "--max-width", String(Math.round((root.screen ? root.screen.width : 0)
                * root.falsePositivePreventionRatio)),
            "--max-height", String(Math.round((root.screen ? root.screen.height : 0)
                * root.falsePositivePreventionRatio))]
        stdout: StdioCollector {
            id: imageDimensionCollector
            waitForEnd: true
            onStreamFinished: {
                const text = String(imageDimensionCollector.text || "").trim()
                if (text === "")
                    return
                try {
                    const parsed = JSON.parse(text)
                    if (Array.isArray(parsed))
                        root.imageRegions = regionFunctions.filterImageRegions(
                            parsed, root.windowRegions)
                } catch (e) {
                    console.warn("[Region Selector] find-regions parse failed: "
                        + e.message)
                }
            }
        }
    }

    Process {
        id: clientsProc
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector {
            id: clientsCollector
            waitForEnd: true
            onStreamFinished: {
                const text = String(clientsCollector.text || "").trim()
                if (text === "")
                    return
                try {
                    const parsed = JSON.parse(text)
                    if (Array.isArray(parsed))
                        root.rawWindows = parsed
                } catch (e) {
                    console.warn("[Region Selector] clients parse failed: "
                        + e.message)
                }
            }
        }
    }

    Process {
        id: layersProc
        command: ["hyprctl", "-j", "layers"]
        stdout: StdioCollector {
            id: layersCollector
            waitForEnd: true
            onStreamFinished: {
                const text = String(layersCollector.text || "").trim()
                if (text === "")
                    return
                try {
                    const parsed = JSON.parse(text)
                    if (parsed && typeof parsed === "object"
                        && !Array.isArray(parsed))
                        root.rawLayers = parsed
                } catch (e) {
                    console.warn("[Region Selector] layers parse failed: "
                        + e.message)
                }
            }
        }
    }

    // --- Recording state check ----------------------------------------------
    readonly property bool isRecording:
        root.action === RegionSelection.SnipAction.Record
        || root.action === RegionSelection.SnipAction.RecordWithSound
    property bool recordingShouldStop: false
    property bool checkDone: true

    Process {
        id: checkRecordingProc
        command: ["pidof", "wf-recorder"]
        onExited: function (exitCode, exitStatus) {
            root.recordingShouldStop = (exitCode === 0)
            root.checkDone = true
        }
    }

    onIsRecordingChanged: {
        if (root.isRecording && !checkRecordingProc.running) {
            root.checkDone = false
            root.recordingShouldStop = false
            checkRecordingProc.running = true
        } else if (!root.isRecording) {
            root.checkDone = true
        }
    }

    readonly property bool preparationDone: root.screenshotDone && root.checkDone
    onPreparationDoneChanged: {
        if (!root.preparationDone)
            return
        if (root.isRecording && root.recordingShouldStop) {
            // Already recording: the record shortcut stops it.
            Quickshell.execDetached(["bash", root.recordScriptPath, "stop"])
            root.dismiss()
            return
        }
        root.visible = true
    }

    Component.onCompleted: {
        clientsProc.running = true
        layersProc.running = true
        if (root.isRecording && !checkRecordingProc.running) {
            root.checkDone = false
            root.recordingShouldStop = false
            checkRecordingProc.running = true
        }
    }

    // --- Post-selection action ----------------------------------------------
    function getScreenshotAction() {
        switch (root.action) {
        case RegionSelection.SnipAction.Copy:
            return ScreenshotAction.Action.Copy
        case RegionSelection.SnipAction.Edit:
            return ScreenshotAction.Action.Edit
        case RegionSelection.SnipAction.Search:
            return ScreenshotAction.Action.Search
        case RegionSelection.SnipAction.CharRecognition:
            return ScreenshotAction.Action.CharRecognition
        case RegionSelection.SnipAction.Record:
            return ScreenshotAction.Action.Record
        case RegionSelection.SnipAction.RecordWithSound:
            return ScreenshotAction.Action.RecordWithSound
        default:
            console.warn("[Region Selector] Unknown snip action, skipping snip.")
            root.dismiss()
            return null
        }
    }

    function snip() {
        const screenW = root.screen ? root.screen.width : root.width
        const screenH = root.screen ? root.screen.height : root.height

        // Clamp region to screen bounds
        root.regionX = Math.max(0, Math.min(root.regionX, screenW - root.regionWidth))
        root.regionY = Math.max(0, Math.min(root.regionY, screenH - root.regionHeight))
        root.regionWidth = Math.max(0, Math.min(root.regionWidth, screenW - root.regionX))
        root.regionHeight = Math.max(0, Math.min(root.regionHeight, screenH - root.regionY))

        if (root.regionWidth <= 0 || root.regionHeight <= 0) {
            console.warn("[Region Selector] Invalid region size, skipping snip.")
            root.dismiss()
            return
        }

        // Left button copies, right button annotates.
        if (root.action === RegionSelection.SnipAction.Copy
            || root.action === RegionSelection.SnipAction.Edit) {
            root.action = root.mouseButton === Qt.RightButton
                ? RegionSelection.SnipAction.Edit
                : RegionSelection.SnipAction.Copy
        }

        const screenshotAction = root.getScreenshotAction()
        if (screenshotAction === null)
            return

        const saveDir = ShellSettings.screenSnipSavePath !== ""
            ? String(ShellSettings.screenSnipSavePath) : ""
        const command = screenshotActionHelper.getCommand(
            root.regionX * root.monitorScale,
            root.regionY * root.monitorScale,
            root.regionWidth * root.monitorScale,
            root.regionHeight * root.monitorScale,
            root.screenshotPath,
            screenshotAction,
            saveDir
        )
        if (command && command.length > 0)
            Quickshell.execDetached(command)

        if (root.isRecording) {
            root.phase = RegionSelection.Phase.Post
            root.selectionMode = RegionSelection.SelectionMode.RectCorners
        } else {
            root.dismiss()
        }
    }

    // Only clickable in the selection phase.
    mask: Region {
        item: root.phase === RegionSelection.Phase.Select ? mouseArea : null
    }

    ScreencopyView { // Frozen screen preview
        anchors.fill: parent
        live: false
        captureSource: root.screen
        visible: root.phase === RegionSelection.Phase.Select
        focus: root.visible
        Keys.onPressed: function (event) {
            if (event.key === Qt.Key_Escape) {
                root.dismiss()
                event.accepted = true
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        cursorShape: Qt.CrossCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true

        onPressed: function (mouse) {
            root.dragStartX = mouse.x
            root.dragStartY = mouse.y
            root.draggingX = mouse.x
            root.draggingY = mouse.y
            root.dragDiffX = 0
            root.dragDiffY = 0
            root.dragging = true
            root.mouseButton = mouse.button
            root.points = []
        }

        onReleased: function (mouse) {
            // A click without dragging selects the targeted region.
            if (root.draggingX === root.dragStartX && root.draggingY === root.dragStartY) {
                if (root.targetedRegionValid())
                    root.setRegionToTargeted()
            } else if (root.selectionMode === RegionSelection.SelectionMode.Circle) {
                const padding = ShellSettings.regionCirclePadding
                    + ShellSettings.regionCircleStrokeWidth / 2
                const dragPoints = (root.points.length > 0)
                    ? root.points : [{ x: mouse.x, y: mouse.y }]
                const maxX = Math.max(...dragPoints.map(p => p.x))
                const minX = Math.min(...dragPoints.map(p => p.x))
                const maxY = Math.max(...dragPoints.map(p => p.y))
                const minY = Math.min(...dragPoints.map(p => p.y))
                root.regionX = minX - padding
                root.regionY = minY - padding
                root.regionWidth = maxX - minX + padding * 2
                root.regionHeight = maxY - minY + padding * 2
            }
            root.dragging = false
            root.snip()
        }

        onPositionChanged: function (mouse) {
            root.updateTargetedRegion(mouse.x, mouse.y)
            if (!root.dragging)
                return
            root.draggingX = mouse.x
            root.draggingY = mouse.y
            root.dragDiffX = mouse.x - root.dragStartX
            root.dragDiffY = mouse.y - root.dragStartY
            root.points.push({ x: mouse.x, y: mouse.y })
        }

        Loader {
            z: 2
            anchors.fill: parent
            active: root.selectionMode === RegionSelection.SelectionMode.RectCorners
            sourceComponent: RectCornersSelectionDetails {
                regionX: root.regionX
                regionY: root.regionY
                regionWidth: root.regionWidth
                regionHeight: root.regionHeight
                mouseX: mouseArea.mouseX
                mouseY: mouseArea.mouseY
                color: root.selectionBorderColor
                overlayColor: root.overlayColor
                breathingBorderOnly: root.phase === RegionSelection.Phase.Post
            }
        }

        Loader {
            z: 2
            anchors.fill: parent
            active: root.selectionMode === RegionSelection.SelectionMode.Circle
            sourceComponent: CircleSelectionDetails {
                color: root.selectionBorderColor
                overlayColor: root.overlayColor
                points: root.points
            }
        }

        // Action/description badge beside the pointer.
        CursorGuide {
            z: 9999
            visible: root.phase === RegionSelection.Phase.Select
            x: root.dragging ? root.regionX + root.regionWidth : mouseArea.mouseX
            y: root.dragging ? root.regionY + root.regionHeight : mouseArea.mouseY
            action: root.action
            selectionMode: root.selectionMode
        }

        // Window target regions
        Repeater {
            model: (root.phase === RegionSelection.Phase.Select
                && root.enableWindowRegions) ? root.windowRegions : []
            delegate: TargetRegion {
                z: 2
                required property var modelData
                clientDimensions: modelData
                showIcon: true
                targeted: !root.draggedAway
                    && root.targetedRegionX === modelData.at[0]
                    && root.targetedRegionY === modelData.at[1]
                    && root.targetedRegionWidth === modelData.size[0]
                    && root.targetedRegionHeight === modelData.size[1]
                opacity: root.draggedAway ? 0 : root.targetRegionOpacity
                borderColor: root.windowBorderColor
                fillColor: targeted ? root.windowFillColor : "transparent"
                text: `${modelData.class}`
                radius: Tokens.radiusWindow
            }
        }

        // Layer target regions
        Repeater {
            model: (root.phase === RegionSelection.Phase.Select
                && root.enableLayerRegions) ? root.layerRegions : []
            delegate: TargetRegion {
                z: 3
                required property var modelData
                clientDimensions: modelData
                targeted: !root.draggedAway
                    && root.targetedRegionX === modelData.at[0]
                    && root.targetedRegionY === modelData.at[1]
                    && root.targetedRegionWidth === modelData.size[0]
                    && root.targetedRegionHeight === modelData.size[1]
                opacity: root.draggedAway ? 0 : root.targetRegionOpacity
                borderColor: root.windowBorderColor
                fillColor: targeted ? root.windowFillColor : "transparent"
                text: `${modelData.namespace}`
                radius: Tokens.radiusWindow
            }
        }

        // Content (detected image) target regions
        Repeater {
            model: (root.phase === RegionSelection.Phase.Select
                && root.enableContentRegions) ? root.imageRegions : []
            delegate: TargetRegion {
                z: 4
                required property var modelData
                clientDimensions: modelData
                targeted: !root.draggedAway
                    && root.targetedRegionX === modelData.at[0]
                    && root.targetedRegionY === modelData.at[1]
                    && root.targetedRegionWidth === modelData.size[0]
                    && root.targetedRegionHeight === modelData.size[1]
                opacity: root.draggedAway ? 0 : root.contentRegionOpacity
                borderColor: root.imageBorderColor
                fillColor: targeted ? root.imageFillColor : "transparent"
                text: "Content region"
            }
        }

        // Controls (selection-mode tabs + close button)
        Row {
            id: regionSelectionControls
            z: 10
            visible: root.phase === RegionSelection.Phase.Select
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: Tokens.gapMedium
            }
            spacing: Tokens.gapSmall

            OptionsToolbar {
                anchors.verticalCenter: parent.verticalCenter
                selectionMode: root.selectionMode
                onSelectionModeRequested: function (mode) {
                    root.selectionMode = mode
                }
            }

            ShellButton {
                anchors.verticalCenter: parent.verticalCenter
                compact: true
                icon: "close"
                onClicked: root.dismiss()
                StyledToolTip {
                    text: "Close"
                }
            }
        }
    }
}
