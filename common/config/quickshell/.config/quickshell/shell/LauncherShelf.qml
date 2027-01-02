pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Shelf: a search bar floating above a panel with modes, recent apps on
// Material shapes, categories and all apps (LAUNCH-11, D-354).
Item {
    id: root

    required property var launcher
    readonly property bool grid: launcher.gridMode
    readonly property int pad: 14
    // Surfaces that are blurred: Launcher.qml and the Settings preview (D-355).
    readonly property Item barSurface: bar
    readonly property Item panelSurface: panel

    function itemAt(recent, index) {
        if (recent)
            return recentTiles.itemAt(index)
        return launcher.browsing ? apps.itemAt(index)?.item || null : results.rowAt(index)
    }
    function reveal(recent, index) {
        if (!launcher.browsing)
            results.reveal(index)
        else if (!recent)
            launcher.revealIn(appArea, apps.itemAt(index))
        else
            appArea.contentY = 0
    }

    Item {
        id: widget
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.08)
        width: Math.min(Tokens.launcherShelfWidth, parent.width - 2 * Tokens.gapHuge)

        StyledRectangularShadow { target: bar }
        StyledRectangularShadow { target: panel }

        Rectangle {
            id: bar
            width: parent.width
            height: Math.max(68, input.implicitHeight + 28)
            radius: height / 2
            color: Theme.c.colLauncher

            MouseArea { anchors.fill: parent }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 14

                LauncherShape {
                    size: 48
                    shape: "cookie7"
                    active: !root.launcher.browsing
                    color: Theme.c.colPrimary
                    rotation: active ? 40 : 0

                    Behavior on rotation {
                        NumberAnimation {
                            duration: Theme.motion(Tokens.durationDefaultSpatial)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
                        }
                    }
                    Icon {
                        anchors.centerIn: parent
                        rotation: -parent.rotation
                        name: root.launcher.modeIcon
                        size: 24
                        color: Theme.c.colOnPrimary
                    }
                }
                LauncherInput {
                    id: input
                    Layout.fillWidth: true
                    model: root.launcher
                    placeholder: root.launcher.mode === "windows" ? "Search open windows"
                        : "Search apps, windows and more"
                    font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
                }
                LauncherChip {
                    implicitHeight: 48
                    icon: "image_search"
                    iconSize: 22
                    outerLeft: 24
                    outerRight: 24
                    Accessible.name: "Google Lens"
                    onClicked: root.launcher.openLens()

                    StyledToolTip {
                        text: "Google Lens"
                        extraVisibleCondition: true
                    }
                }
            }
        }

        Rectangle {
            id: panel
            y: bar.height + 8
            width: parent.width
            height: column.implicitHeight + 2 * root.pad
            radius: Tokens.radiusVeryLarge
            color: Theme.c.colLauncher
            clip: true

            Behavior on height {
                enabled: root.launcher.active
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationDefaultSpatial)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveEmphasizedDecel
                }
            }

            MouseArea { anchors.fill: parent }

            readonly property real maxHeight: root.height - widget.y - y - Tokens.gapHuge
            // Space left for the scrolling part.
            readonly property real listHeight: maxHeight - 2 * root.pad
                - (modes.visible ? modes.height + column.spacing : 0)
                - (recent.visible ? recent.height + column.spacing : 0)
                - (categories.visible ? categories.height + column.spacing : 0)

            Column {
                id: column
                x: root.pad
                y: root.pad
                width: parent.width - 2 * root.pad
                spacing: 12

                // --- Modes -------------------------------------------------
                Row {
                    id: modes
                    // Search results start with the best match instead.
                    visible: root.launcher.browsing || root.launcher.mode !== "default"
                    width: parent.width
                    spacing: 4

                    Repeater {
                        id: modeRepeater
                        model: root.launcher.modes

                        LauncherChip {
                            required property var modelData
                            required property int index

                            width: (modes.width - (modeRepeater.count - 1) * modes.spacing)
                                / modeRepeater.count
                            icon: modelData.icon
                            label: naturalLabelFits ? modelData.label : ""
                            readonly property bool naturalLabelFits: width >= Theme.fs(118)
                            Accessible.name: modelData.label
                            selected: root.launcher.mode === modelData.key
                            outerLeft: index === 0 ? height / 2 : Tokens.radiusVerySmall
                            outerRight: index === modeRepeater.count - 1
                                ? height / 2 : Tokens.radiusVerySmall
                            onClicked: root.launcher.setMode(modelData)

                            StyledToolTip {
                                text: parent.label === "" ? parent.modelData.label : ""
                                extraVisibleCondition: true
                            }
                        }
                    }
                }

                // --- Recent apps (LAUNCH-7) --------------------------------
                Column {
                    id: recent
                    visible: root.launcher.showRecent
                    width: parent.width
                    spacing: 6

                    LauncherSectionLabel { text: "Recent" }
                    Row {
                        id: recentRow
                        width: parent.width
                        spacing: 4
                        readonly property int slots: Math.max(6, ShellSettings.launcherRecentCount)
                        readonly property real tileWidth: (width - (slots - 1) * spacing) / slots

                        Repeater {
                            id: recentTiles
                            model: root.launcher.recentEntries

                            LauncherAppTile {
                                required property var modelData
                                required property int index

                                width: recentRow.tileWidth
                                shapeSize: Math.min(92, width - 12)
                                position: index
                                entry: modelData
                                running: root.launcher.runningIds[modelData.id] === true
                                selected: root.launcher.inRecent
                                    && root.launcher.selectedIndex === index
                                onClicked: root.launcher.activate(modelData)
                                onMenuRequested: (x, y) => root.launcher.openMenu(modelData, this, x, y)
                            }
                        }
                    }
                }

                // --- Categories (LAUNCH-12) --------------------------------
                Flow {
                    id: categories
                    visible: root.launcher.browsing && root.launcher.categories.length > 2
                    width: parent.width
                    spacing: 6

                    readonly property real naturalWidth: {
                        var total = (categoryRepeater.count - 1) * spacing
                        for (var i = 0; i < categoryRepeater.count; i++)
                            total += categoryRepeater.itemAt(i)?.naturalWidth || 0
                        return total
                    }

                    Repeater {
                        id: categoryRepeater
                        model: root.launcher.categories

                        LauncherChip {
                            required property var modelData

                            icon: modelData.icon
                            label: modelData.label
                            iconSize: 18
                            padding: 12
                            outlined: true
                            restColor: Tokens.withAlpha(Theme.c.colTertiary, 0)
                            restContentColor: Theme.c.colOnSurface
                            selectedColor: Theme.c.colTertiary
                            selectedContentColor: Theme.c.colOnTertiary
                            selected: root.launcher.category === modelData.key
                            extraWidth: categories.naturalWidth <= categories.width
                                ? Math.floor((categories.width - categories.naturalWidth)
                                    / categoryRepeater.count) : 0
                            onClicked: root.launcher.category = modelData.key
                        }
                    }
                }

                // --- All apps (LAUNCH-3) -----------------------------------
                Flickable {
                    id: appArea
                    visible: root.launcher.browsing
                    width: parent.width
                    height: Math.min(contentHeight, panel.listHeight)
                    contentHeight: appGrid.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: StyledScrollBar {}

                    Grid {
                        id: appGrid
                        width: parent.width
                        columns: root.grid ? Tokens.launcherGridColumns : width < 560 ? 1 : 2
                        spacing: 4

                        Repeater {
                            id: apps
                            model: root.launcher.browsing ? root.launcher.results : []

                            Loader {
                                id: cell
                                required property var modelData
                                required property int index
                                readonly property bool selected: !root.launcher.inRecent
                                    && root.launcher.selectedIndex === index
                                readonly property bool running:
                                    root.launcher.runningIds[modelData.id] === true

                                width: (appGrid.width - (appGrid.columns - 1) * appGrid.spacing)
                                    / appGrid.columns
                                sourceComponent: root.grid ? tileComponent : rowComponent

                                Component {
                                    id: tileComponent
                                    LauncherAppTile {
                                        shapeSize: 72
                                        position: cell.index
                                        entry: cell.modelData
                                        running: cell.running
                                        selected: cell.selected
                                        onClicked: root.launcher.activate(cell.modelData)
                                        onMenuRequested: (x, y) =>
                                            root.launcher.openMenu(cell.modelData, this, x, y)
                                    }
                                }
                                Component {
                                    id: rowComponent
                                    LauncherAppRow {
                                        entry: cell.modelData
                                        running: cell.running
                                        selected: cell.selected
                                        corners: root.cornersFor(cell.index, apps.count, appGrid.columns)
                                        onClicked: root.launcher.activate(cell.modelData)
                                        onMenuRequested: (x, y) =>
                                            root.launcher.openMenu(cell.modelData, this, x, y)
                                    }
                                }
                            }
                        }
                    }
                }

                // --- Results -----------------------------------------------
                LauncherResults {
                    id: results
                    launcher: root.launcher
                    visible: !root.launcher.browsing
                    width: parent.width
                    height: count === 0 ? 180
                        : Math.min(contentHeight, panel.listHeight, Tokens.launcherResultsMaxHeight)
                    hero: Component {
                        LauncherHero { launcher: root.launcher }
                    }
                }
            }
        }
    }

    // Outer corners of a group of joined rows in columns: top left, top right,
    // bottom right, bottom left.
    function cornersFor(index, count, columns) {
        var big = Tokens.radiusLarge
        var small = Tokens.settingsGroupInnerRadius
        var column = index % columns
        var lastInColumn = index + columns >= count
        return [
            index === 0 ? big : small,
            index === Math.min(columns, count) - 1 ? big : small,
            lastInColumn && (column === columns - 1 || index === count - 1) ? big : small,
            lastInColumn && column === 0 ? big : small
        ]
    }
}
