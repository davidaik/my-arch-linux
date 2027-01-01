import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Hyprland
import "shared"
import "shared/Tokens.js" as Tokens

// Overview / task switcher (OV-1…4): Super+Tab toggles an overlay on the
// active monitor showing all workspaces with their open windows as a grid of
// rounded live thumbnails (ScreencopyView). The current workspace and focused
// window are highlighted; clicking a window focuses it (switching workspace if
// needed), clicking a workspace switches to it; arrows/Tab + Enter work; Esc or
// clicking outside closes; closes after selecting; works across monitors
// because it lists Hyprland's workspaces as reported live.
PanelWindow {
    id: root

    readonly property bool isOpen: ShellState.overlay === "overview"

    readonly property var cards: {
        var list = Hyprland.workspaces.values.slice()
        list = list.filter(function (w) { return w.id > 0 })
        list.sort(function (a, b) { return a.id - b.id })
        var out = []
        for (var i = 0; i < list.length; i++) {
            var ws = list[i]
            var wins = ws.toplevels ? ws.toplevels.values : []
            out.push({ ws: ws, windows: wins })
        }
        return out
    }

    property string selectedKey: ""

    function flatItems() {
        var out = []
        for (var i = 0; i < cards.length; i++) {
            var card = cards[i]
            if (card.windows.length === 0) {
                out.push({ key: "ws:" + card.ws.id, ws: card.ws, toplevel: null })
            } else {
                for (var j = 0; j < card.windows.length; j++) {
                    var t = card.windows[j]
                    out.push({ key: "win:" + t.address, ws: card.ws, toplevel: t })
                }
            }
        }
        return out
    }

    function resetSelection() {
        var items = flatItems()
        if (items.length === 0) {
            selectedKey = ""
            return
        }
        var focused = Hyprland.activeToplevel
        if (focused && focused.workspace && focused.workspace.id > 0)
            selectedKey = "win:" + focused.address
        else if (Hyprland.focusedWorkspace)
            selectedKey = "ws:" + Hyprland.focusedWorkspace.id
        // Fall back to the first item if the key is not present (e.g. a
        // workspace with windows but no focused window).
        var found = false
        for (var i = 0; i < items.length; i++) {
            if (items[i].key === selectedKey)
                found = true
        }
        if (!found)
            selectedKey = items[0].key
    }

    function moveSelection(delta) {
        var items = flatItems()
        if (items.length === 0)
            return
        var cur = 0
        for (var i = 0; i < items.length; i++) {
            if (items[i].key === selectedKey)
                cur = i
        }
        var next = ((cur + delta) % items.length + items.length) % items.length
        selectedKey = items[next].key
    }

    function activate(item) {
        if (!item)
            return
        ShellState.closeOverlay()
        if (item.toplevel) {
            var ws = item.toplevel.workspace || item.ws
            if (ws)
                ws.activate()
            if (item.ws && item.ws.monitor && item.ws.monitor.name)
                ShellState.focusMonitor(item.ws.monitor.name)
            ShellState.focusWindow(item.toplevel.address)
        } else if (item.ws) {
            if (item.ws.monitor && item.ws.monitor.name)
                ShellState.focusMonitor(item.ws.monitor.name)
            item.ws.activate()
        }
    }

    function activateSelection() {
        var items = flatItems()
        for (var i = 0; i < items.length; i++) {
            if (items[i].key === selectedKey) {
                activate(items[i])
                return
            }
        }
    }

    // Overview page settings (SETTINGS-2, D-205 — dots overview.*).
    readonly property var orderedCards: ShellSettings.overviewOrderBottomUp
        ? cards.slice().reverse() : cards
    readonly property int overviewColumns: Math.max(1, ShellSettings.overviewColumns)
    readonly property real cardWidth: Math.max(140,
        ((Math.max(320, root.width > 0 ? root.width : 1132)
            - Tokens.gapHuge * 2 - Tokens.gapLarge * (overviewColumns - 1))
            / overviewColumns) * (ShellSettings.overviewScale / 0.18))

    screen: ShellState.activeScreen
    visible: isOpen && ShellSettings.overviewEnable
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-overview"

    onIsOpenChanged: {
        if (isOpen) {
            resetSelection()
            Qt.callLater(function () {
                if (root.isOpen)
                    keyCatcher.forceActiveFocus()
            })
        }
    }

    Rectangle {
        id: keyCatcher
        anchors.fill: parent
        color: Theme.c.colScrim50
        focus: true

        Keys.onEscapePressed: ShellState.closeOverlay()
        Keys.onTabPressed: root.moveSelection(1)
        Keys.onBacktabPressed: root.moveSelection(-1)
        Keys.onRightPressed: root.moveSelection(1)
        Keys.onDownPressed: root.moveSelection(1)
        Keys.onLeftPressed: root.moveSelection(-1)
        Keys.onUpPressed: root.moveSelection(-1)
        Keys.onReturnPressed: root.activateSelection()
        Keys.onEnterPressed: root.activateSelection()

        MouseArea {
            anchors.fill: parent
            onClicked: ShellState.closeOverlay()
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - Tokens.gapHuge * 4, 1180)
            height: Math.min(parent.height - Tokens.gapHuge * 4, 680)
            radius: Tokens.radiusVeryLarge
            color: Theme.c.colLayer0NoBlur
            border.width: Tokens.borderWidth
            border.color: Theme.c.colLayer0Border

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Tokens.gapHuge
                spacing: Tokens.gapLarge

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.gapMedium

                    Icon {
                        name: "grid_view"
                        size: Tokens.iconSizeLarge
                        color: Theme.c.colOnLayer0
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Overview"
                        color: Theme.c.colOnLayer0
                        font.family: Tokens.fontTitle
                        font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                        font.weight: Tokens.weightTitle
                        textFormat: Text.PlainText
                    }

                    Text {
                        text: "Arrows / Tab · Enter to select · Esc to close"
                        color: Theme.c.colSubtext
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                        textFormat: Text.PlainText
                    }
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: width
                    contentHeight: cardsFlow.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Flow {
                        id: cardsFlow
                        width: parent.width
                        layoutDirection: ShellSettings.overviewOrderRightLeft
                            ? Qt.RightToLeft : Qt.LeftToRight
                        spacing: Tokens.gapLarge

                        Repeater {
                            model: root.orderedCards

                            delegate: Rectangle {
                                id: wsCard
                                required property var modelData
                                readonly property var ws: modelData.ws
                                readonly property var windows: modelData.windows
                                readonly property bool wsSelected: root.selectedKey === ("ws:" + ws.id)
                                readonly property int columns: windows.length > 1 ? 2 : 1

                                width: root.cardWidth
                                implicitHeight: cardColumn.implicitHeight + Tokens.gapLarge * 2
                                radius: Tokens.radiusLarge
                                color: ws.focused ? Theme.c.colLayer1 : Theme.c.colLayer1
                                border.width: ws.focused ? 2 : 1
                                border.color: ws.focused ? Theme.c.colPrimary : Theme.c.colLayer1Border

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        root.selectedKey = "ws:" + wsCard.ws.id
                                        root.activate({ key: "ws:" + wsCard.ws.id, ws: wsCard.ws, toplevel: null })
                                    }
                                }

                                ColumnLayout {
                                    id: cardColumn
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: Tokens.gapLarge
                                    spacing: Tokens.gapMedium

                                    RowLayout {
                                        Layout.fillWidth: !ShellSettings.overviewCenterIcons
                                        Layout.alignment: ShellSettings.overviewCenterIcons
                                            ? Qt.AlignHCenter : Qt.AlignLeft
                                        spacing: Tokens.gapSmall

                                        Icon {
                                            name: wsCard.ws.focused ? "radio_button_checked" : "workspace_premium"
                                            size: Tokens.iconSize
                                            color: wsCard.ws.focused ? Theme.c.colPrimary : Theme.c.colSubtext
                                        }

                                        Text {
                                            Layout.fillWidth: !ShellSettings.overviewCenterIcons
                                            text: "Workspace " + ShellState.workspaceSlot(wsCard.ws.id)
                                            color: Theme.c.colOnLayer1
                                            font.family: Tokens.fontTitle
                                            font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                                            font.weight: Tokens.weightTitle
                                            textFormat: Text.PlainText
                                        }

                                        Text {
                                            visible: wsCard.ws.monitor !== null && wsCard.ws.monitor !== undefined
                                            text: wsCard.ws.monitor ? wsCard.ws.monitor.name : ""
                                            color: Theme.c.colSubtext
                                            font.family: Tokens.fontMono
                                            font.pixelSize: Theme.fs(Tokens.fontSizeSmallest)
                                            textFormat: Text.PlainText
                                        }
                                    }

                                    // Empty workspace card
                                    Rectangle {
                                        visible: wsCard.windows.length === 0
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 96
                                        radius: Tokens.radiusSmall
                                        color: Theme.c.colLayer2
                                        border.width: wsCard.wsSelected ? 2 : 0
                                        border.color: Theme.c.colPrimary

                                        Icon {
                                            anchors.centerIn: parent
                                            name: "layers_clear"
                                            size: 28
                                            color: Theme.c.colSubtext
                                        }
                                    }

                                    // Windows grid
                                    Flow {
                                        id: windowsFlow
                                        visible: wsCard.windows.length > 0
                                        Layout.fillWidth: true
                                        spacing: Tokens.gapMedium

                                        Repeater {
                                            model: wsCard.windows

                                            delegate: Item {
                                                id: winItem
                                                required property var modelData
                                                readonly property bool selected: root.selectedKey === ("win:" + modelData.address)

                                                width: wsCard.columns === 2
                                                    ? (wsCard.width - Tokens.gapLarge * 2 - Tokens.gapMedium) / 2
                                                    : wsCard.width - Tokens.gapLarge * 2
                                                height: thumb.height + titleText.implicitHeight + Tokens.gapSmall

                                                ClippingRectangle {
                                                    id: thumb
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.top: parent.top
                                                    height: Math.round(width * 9 / 16)
                                                    radius: Tokens.radiusSmall
                                                    color: Theme.c.colLayer2
                                                    border.width: winItem.selected ? 2 : 1
                                                    border.color: winItem.selected
                                                        ? Theme.c.colPrimary
                                                        : (winItem.modelData.activated
                                                            ? Theme.c.colPrimaryContainer : Theme.c.colLayer1Border)

                                                    ScreencopyView {
                                                        anchors.fill: parent
                                                        visible: hasContent
                                                        captureSource: winItem.modelData
                                                            && winItem.modelData.wayland
                                                            ? winItem.modelData.wayland : null
                                                        live: true
                                                        paintCursor: false
                                                    }

                                                    Icon {
                                                        anchors.centerIn: parent
                                                        visible: !winItem.modelData.wayland
                                                        name: "window"
                                                        size: 32
                                                        color: Theme.c.colSubtext
                                                    }
                                                }

                                                Text {
                                                    id: titleText
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.bottom: parent.bottom
                                                    text: winItem.modelData.title || winItem.modelData.appId || "Window"
                                                    elide: Text.ElideRight
                                                    color: Theme.c.colOnLayer1
                                                    font.family: Tokens.fontMain
                                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                                    font.weight: winItem.selected ? Tokens.weightTitle : Tokens.weightBody
                                                    textFormat: Text.PlainText
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.selectedKey = "win:" + winItem.modelData.address
                                                        root.activate({
                                                            key: "win:" + winItem.modelData.address,
                                                            ws: wsCard.ws,
                                                            toplevel: winItem.modelData
                                                        })
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
