pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Stage: full screen, with the typed text as the headline, category tabs and
// large shapes (LAUNCH-11, D-354).
Item {
    id: root

    required property var launcher
    readonly property real side: Math.max(Tokens.gapHuge, Math.round(width * 0.07))
    readonly property bool inCategory: launcher.browsing && launcher.category !== ""

    function itemAt(recent, index) {
        if (recent)
            return recentTiles.itemAt(index)
        return launcher.browsing ? apps.itemAt(index)?.item || null : results.rowAt(index)
    }
    function reveal(recent, index) {
        if (!launcher.browsing)
            results.reveal(index)
        else if (!recent)
            launcher.revealIn(browser, apps.itemAt(index))
        else
            browser.contentY = 0
    }

    // The tint that rows stand out from, as transparent as other surfaces without
    // blur (D-320): like the other full-screen overlays it has no blur rule.
    Rectangle {
        readonly property color plain: Theme.c.colLayer0NoBlur
        anchors.fill: parent
        color: Tokens.withAlpha(Theme.c.colSettingsCard, plain.a)
    }

    RowLayout {
        id: header
        x: root.side
        y: Math.round(root.height * 0.08)
        width: root.width - 2 * root.side
        spacing: Tokens.gapHuge

        LauncherInput {
            Layout.fillWidth: true
            model: root.launcher
            placeholder: root.inCategory ? root.launcher.categoryLabel
                : root.launcher.mode === "windows" ? "Open windows" : "Type to search"
            placeholderColor: Theme.c.colPrimary
            font.pixelSize: Theme.fs(Math.round(Math.min(104, root.width * 0.055)))
            font.letterSpacing: -1.5
            font.variableAxes: ({ "wght": 750, "wdth": 100, "ROND": 100 })
        }
        Row {
            spacing: 4

            Repeater {
                id: modeRepeater
                model: root.launcher.modes

                LauncherChip {
                    required property var modelData
                    required property int index

                    implicitHeight: 52
                    icon: modelData.icon
                    iconSize: 22
                    selected: root.launcher.mode === modelData.key
                    outerLeft: index === 0 ? height / 2 : Tokens.radiusVerySmall
                    outerRight: index === modeRepeater.count - 1
                        ? height / 2 : Tokens.radiusVerySmall
                    Accessible.name: modelData.label
                    onClicked: root.launcher.setMode(modelData)

                    StyledToolTip {
                        text: parent.modelData.label
                        extraVisibleCondition: true
                    }
                }
            }
        }
        LauncherChip {
            implicitHeight: 52
            icon: "image_search"
            iconSize: 22
            outerLeft: 26
            outerRight: 26
            Accessible.name: "Google Lens"
            onClicked: root.launcher.openLens()

            StyledToolTip {
                text: "Google Lens"
                extraVisibleCondition: true
            }
        }
    }

    // --- Categories (LAUNCH-12) ----------------------------------------------
    Flow {
        id: tabs
        visible: root.launcher.browsing && root.launcher.categories.length > 2
        x: root.side
        anchors.top: header.bottom
        anchors.topMargin: 14
        width: root.width - 2 * root.side
        spacing: 4

        Repeater {
            model: root.launcher.categories

            LauncherChip {
                required property var modelData

                implicitHeight: 56
                icon: modelData.icon
                label: modelData.label
                iconSize: 24
                fontSize: 19
                padding: 22
                restColor: Tokens.withAlpha(Theme.c.colTertiary, 0)
                restContentColor: Theme.c.colOnSurface
                selectedColor: Theme.c.colTertiary
                selectedContentColor: Theme.c.colOnTertiary
                selected: root.launcher.category === modelData.key
                onClicked: root.launcher.category = modelData.key
            }
        }
    }

    // --- Apps ------------------------------------------------------------------
    Flickable {
        id: browser
        visible: root.launcher.browsing
        x: root.side
        anchors.top: tabs.visible ? tabs.bottom : header.bottom
        anchors.topMargin: 26
        anchors.bottom: parent.bottom
        width: root.width - 2 * root.side
        contentHeight: content.implicitHeight + Tokens.gapHuge * 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: StyledScrollBar {}

        readonly property int columns: Math.max(4, Math.min(8, Math.floor(width / 210)))

        // Clicks beside the apps close the launcher.
        MouseArea {
            width: browser.width
            height: Math.max(browser.height, browser.contentHeight)
            onClicked: root.launcher.dismiss()
        }

        Column {
            id: content
            width: parent.width
            spacing: 30

            Row {
                id: recentRow
                visible: root.launcher.showRecent
                width: parent.width
                readonly property real cell: width
                    / Math.max(6, ShellSettings.launcherRecentCount)

                Repeater {
                    id: recentTiles
                    model: root.launcher.recentEntries

                    LauncherAppTile {
                        required property var modelData
                        required property int index

                        width: recentRow.cell
                        filled: false
                        shapeSize: Math.min(210, width - 12)
                        fontSize: Tokens.fontSizeLarge
                        position: index
                        entry: modelData
                        running: root.launcher.runningIds[modelData.id] === true
                        selected: root.launcher.inRecent && root.launcher.selectedIndex === index
                        onClicked: root.launcher.activate(modelData)
                        onMenuRequested: (x, y) => root.launcher.openMenu(modelData, this, x, y)
                    }
                }
            }

            Flow {
                width: parent.width
                spacing: root.inCategory ? 0 : 8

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

                        sourceComponent: root.inCategory ? tileComponent : pillComponent

                        Component {
                            id: tileComponent
                            LauncherAppTile {
                                implicitWidth: Math.floor(browser.width / browser.columns)
                                filled: false
                                shapeSize: Math.min(190, implicitWidth - 12)
                                fontSize: Tokens.fontSizeLarge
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
                            id: pillComponent
                            LauncherAppRow {
                                implicitWidth: naturalWidth
                                implicitHeight: 62
                                fontSize: Tokens.fontSizeLarge
                                entry: cell.modelData
                                running: cell.running
                                selected: cell.selected
                                onClicked: root.launcher.activate(cell.modelData)
                                onMenuRequested: (x, y) =>
                                    root.launcher.openMenu(cell.modelData, this, x, y)
                            }
                        }
                    }
                }
            }
        }
    }

    // --- Results ---------------------------------------------------------------
    LauncherResults {
        id: results
        launcher: root.launcher
        visible: !root.launcher.browsing
        x: root.side
        anchors.top: header.bottom
        anchors.topMargin: 22
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Tokens.gapHuge
        width: root.width - 2 * root.side
        fontSize: Tokens.fontSizeHuge
        hero: Component {
            Rectangle {
                id: hero

                property var entry: null
                property bool selected: false
                readonly property color contentColor: selected
                    ? Theme.c.colOnPrimaryContainer : Theme.c.colOnSurface

                implicitHeight: 236
                radius: 60
                color: selected ? Theme.c.colPrimaryContainer : Theme.c.colSettingsRow

                Behavior on color {
                    ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: (mouse) => {
                        if (mouse.button === Qt.RightButton)
                            root.launcher.openMenu(hero.entry, hero, mouse.x, mouse.y)
                        else
                            root.launcher.activate(hero.entry)
                    }
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 24
                    anchors.rightMargin: 40
                    spacing: 32

                    LauncherShape {
                        size: 188
                        shape: "clover"
                        active: !hero.selected
                        color: Theme.isDark ? Theme.c.colSecondaryContainer
                            : Theme.c.colSurfaceContainerLowest

                        LauncherAppIcon {
                            anchors.centerIn: parent
                            size: 92
                            icon: String(hero.entry?.iconName || "")
                            symbol: String(hero.entry?.symbol || "apps")
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        StyledText {
                            Layout.fillWidth: true
                            text: String(hero.entry?.name || "")
                            elide: Text.ElideRight
                            color: hero.contentColor
                            font.pixelSize: Theme.fs(54)
                            font.variableAxes: ({ "wght": 750, "wdth": 100, "ROND": 100 })
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: [hero.entry?.category || "", hero.entry?.comment || ""]
                                .filter(part => part !== "").join(" · ")
                            elide: Text.ElideRight
                            color: hero.contentColor
                            font.pixelSize: Theme.fs(18)
                        }
                    }
                    LauncherChip {
                        implicitHeight: 112
                        icon: "arrow_forward"
                        iconSize: 44
                        outerLeft: 36
                        outerRight: 36
                        restColor: Theme.c.colPrimary
                        restContentColor: Theme.c.colOnPrimary
                        Accessible.name: "Open"
                        onClicked: root.launcher.activate(hero.entry)
                    }
                }
            }
        }
    }
}
