import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Base overlay widget frame — port of dots-hyprland StyledOverlayWidget.
// Subclasses declare their content as `contentItem` (e.g. CrosshairContent,
// the floating image surface) and set title / materialSymbol / resizable /
// fancyBorders / showCenterButton / showClickabilityButton.
//
// Owns: drag-to-move (while the overlay is open), corner resize, titlebar
// buttons (recenter, click-through toggle, pin, close), persisted geometry via
// the Overlay controller, clickable mask registration, and the click-through
// opacity (ShellSettings.overlayClickthroughOpacity) of pinned widget frames.
MouseArea {
    id: root

    // --- Controller / widget identity ---------------------------------------

    property var controller: null
    property string identifier: ""
    property string title: ""
    property string materialSymbol: "widgets"
    property Item contentItem: null

    // --- Appearance / behaviour (dots StyledOverlayWidget defaults) ---------

    property bool fancyBorders: true
    property bool showCenterButton: false
    property bool showClickabilityButton: true
    property bool resizable: true
    property real radius: Tokens.radiusWindow
    property real resizeMargin: Tokens.radiusVerySmall
    property real padding: Tokens.gapSmall
    readonly property real contentRadius: Math.max(0, root.radius - root.padding)
    readonly property real minimumWidth: root.contentItem ? root.contentItem.implicitWidth : 0
    readonly property real minimumHeight: root.contentItem ? root.contentItem.implicitHeight : 0

    // --- Widget state (owned by the Overlay controller) ---------------------

    readonly property var fallbackState: ({
        pinned: false,
        clickthrough: true,
        x: 0,
        y: 0,
        width: 0,
        height: 0
    })

    readonly property var widgetState: {
        if (!root.controller)
            return root.fallbackState
        var states = root.controller.widgetStates
        return root.controller.stateFor(root.identifier)
    }

    property bool pinned: widgetState.pinned === true
    property bool clickthrough: widgetState.clickthrough !== false

    readonly property bool overlayOpen: root.controller
        ? root.controller.overlayOpen === true : false
    readonly property bool actuallyPinned: root.pinned
    readonly property bool actuallyClickable: root.pinned && !root.clickthrough
        && root.identifier !== "" && root.controller !== null

    x: Math.round(root.widgetState.x || 0)
    y: Math.round(root.widgetState.y || 0)

    implicitWidth: contentColumn.implicitWidth + root.resizeMargin * 2
    implicitHeight: contentColumn.implicitHeight + root.resizeMargin * 2
    width: implicitWidth
    height: implicitHeight

    visible: root.overlayOpen || root.actuallyPinned
    opacity: (root.overlayOpen || !root.clickthrough || root.containsMouse)
        ? 1.0 : ShellSettings.overlayClickthroughOpacity
    z: root.pressed ? 2 : 1

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton

    // --- Dragging (only while the overlay is open) --------------------------

    property bool moved: false
    property bool resizing: false

    drag.target: (root.overlayOpen && !root.resizing) ? root : null
    drag.minimumX: 0
    drag.minimumY: 0
    drag.maximumX: root.parent ? Math.max(0, root.parent.width - root.width) : 100000
    drag.maximumY: root.parent ? Math.max(0, root.parent.height - root.height) : 100000
    cursorShape: root.overlayOpen
        ? (root.pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor

    onPressed: root.moved = false
    onPositionChanged: {
        if (root.pressed && root.overlayOpen)
            root.moved = true
    }
    onReleased: {
        if (root.overlayOpen && root.moved)
            root.savePosition()
        root.moved = false
    }

    // --- Actions ------------------------------------------------------------

    function savePosition() {
        if (!root.controller)
            return
        root.controller.setGeometry(
            root.identifier,
            Math.round(root.x),
            Math.round(root.y),
            Math.round(contentContainer.implicitWidth),
            Math.round(contentContainer.implicitHeight)
        )
    }

    function close() {
        if (root.controller)
            root.controller.closeWidget(root.identifier)
    }

    function togglePinned() {
        if (root.controller)
            root.controller.setWidgetPinned(root.identifier, !root.pinned)
    }

    function toggleClickthrough() {
        if (root.controller)
            root.controller.setWidgetClickthrough(root.identifier, !root.clickthrough)
    }

    function center() {
        if (!root.parent)
            return
        var targetX = Math.round((root.parent.width - root.width) / 2)
        var targetY = Math.round((root.parent.height - root.height) / 2)
        root.x = targetX
        root.y = targetY
        root.savePosition()
    }

    // --- Click-through mask registration ------------------------------------

    function reportClickable() {
        if (!root.controller)
            return
        root.controller.registerClickableWidget(contentContainer, root.actuallyClickable)
    }

    onActuallyClickableChanged: root.reportClickable()
    onControllerChanged: root.reportClickable()

    Component.onCompleted: root.reportClickable()
    Component.onDestruction: {
        if (root.controller)
            root.controller.registerClickableWidget(contentContainer, false)
    }

    Connections {
        target: root.controller
        function onRecenterRequested(identifier) {
            if (identifier === root.identifier)
                root.center()
        }
    }

    // --- Frame surface -------------------------------------------------------

    Rectangle {
        id: border
        anchors.fill: parent
        anchors.margins: root.resizeMargin
        radius: root.radius
        color: (root.fancyBorders && root.overlayOpen)
            ? Theme.c.colLayer1Base : "transparent"
        border.width: Tokens.borderWidth
        border.color: root.overlayOpen ? Theme.c.colOutlineVariant : "transparent"

        ColumnLayout {
            id: contentColumn
            anchors.fill: parent
            spacing: 0

            Rectangle {
                id: titleBar
                Layout.fillWidth: true
                opacity: root.overlayOpen ? 1 : 0
                enabled: root.overlayOpen
                implicitWidth: titleBarRow.implicitWidth + root.padding * 2
                implicitHeight: titleBarRow.implicitHeight + root.padding * 2
                color: "transparent"

                RowLayout {
                    id: titleBarRow
                    anchors.fill: parent
                    anchors.margins: root.padding
                    spacing: Tokens.gapTiny

                    Icon {
                        name: root.materialSymbol
                        size: Tokens.iconSize
                        color: Theme.c.colOnLayer1
                        Layout.leftMargin: Tokens.gapSmall
                        Layout.rightMargin: Tokens.gapTiny
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.title
                        elide: Text.ElideRight
                        color: Theme.c.colOnLayer1
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }

                    TitlebarButton {
                        visible: root.showCenterButton
                        iconName: "recenter"
                        tooltip: "Center"
                        onClicked: root.center()
                    }

                    TitlebarButton {
                        visible: root.pinned && root.showClickabilityButton
                        iconName: "mouse"
                        tooltip: "Clickable when pinned"
                        toggled: !root.clickthrough
                        onClicked: root.toggleClickthrough()
                    }

                    TitlebarButton {
                        iconName: "keep"
                        tooltip: "Pin"
                        toggled: root.pinned
                        onClicked: root.togglePinned()
                    }

                    TitlebarButton {
                        iconName: "close"
                        tooltip: "Close"
                        onClicked: root.close()
                    }
                }
            }

            Item {
                id: contentContainer
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: root.fancyBorders ? root.padding : 0
                Layout.topMargin: root.fancyBorders
                    ? Math.max(0, root.padding - Tokens.borderWidth) : 0
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                implicitWidth: Math.max(root.widgetState.width || 0, root.minimumWidth)
                implicitHeight: Math.max(root.widgetState.height || 0, root.minimumHeight)
                children: root.contentItem ? [root.contentItem] : []
            }
        }
    }

    // --- Corner resize handle -------------------------------------------------

    MouseArea {
        id: resizeHandle
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: root.resizeMargin * 2
        height: width
        visible: root.resizable && root.overlayOpen
        enabled: visible
        cursorShape: Qt.SizeFDiagCursor
        z: 10

        property real startWidth: 0
        property real startHeight: 0
        property real startX: 0
        property real startY: 0

        onPressed: (mouse) => {
            var p = mapToItem(root, mouse.x, mouse.y)
            startWidth = contentContainer.implicitWidth
            startHeight = contentContainer.implicitHeight
            startX = p.x
            startY = p.y
            root.resizing = true
        }
        onPositionChanged: (mouse) => {
            if (!pressed || !root.resizable)
                return
            var p = mapToItem(root, mouse.x, mouse.y)
            contentContainer.implicitWidth = Math.max(
                root.minimumWidth, startWidth + (p.x - startX))
            contentContainer.implicitHeight = Math.max(
                root.minimumHeight, startHeight + (p.y - startY))
        }
        onReleased: {
            root.resizing = false
            root.savePosition()
        }
        onCanceled: root.resizing = false
    }

    // --- Titlebar button ------------------------------------------------------

    component TitlebarButton: Item {
        id: button

        property string iconName: ""
        property string tooltip: ""
        property bool toggled: false
        signal clicked()

        readonly property bool hovered: buttonMouse.containsMouse

        implicitWidth: Tokens.iconSize + Tokens.gapSmall * 2
        implicitHeight: implicitWidth
        width: implicitWidth
        height: implicitHeight

        Rectangle {
            anchors.fill: parent
            radius: Tokens.radiusFull
            color: button.toggled
                ? Theme.c.colSecondaryContainer
                : (button.hovered ? Theme.c.colLayer1Hover : "transparent")
        }

        Icon {
            anchors.centerIn: parent
            name: button.iconName
            size: Tokens.iconSize
            fill: button.toggled ? 1 : 0
            color: button.toggled
                ? Theme.c.colOnSecondaryContainer : Theme.c.colOnSurface
        }

        MouseArea {
            id: buttonMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }

        StyledToolTip {
            text: button.tooltip
            shown: button.hovered
            placement: "bottom"
        }
    }
}
