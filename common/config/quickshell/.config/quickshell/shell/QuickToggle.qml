import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Control-center quick toggle (CC-2, D-172, D-308): 56 px cell spanning 1…N
// columns of the grid, round when off, 16 px corners when on, 10 px while
// pressed.
//   - wide toggles that open a panel (Wi-Fi, Bluetooth, Audio, …) are split
//     buttons: the icon segment runs the main toggle, the label segment opens
//     the panel; both change colour when on
//   - other wide toggles are one button with icon, name and status; 1-column
//     toggles are icon-only
//   - edit mode (dots AndroidQuickToggleButton editModeInteraction): the
//     normal action areas are disabled and a blocking MouseArea turns the
//     cell into a layout editor — LMB adds/removes the toggle, RMB or
//     press-and-hold toggles its size (1×/2×), the wheel swaps its position
//     (CC-2, D-205 edit mode); a badge shows whether a click adds or removes
//   - tooltip (dots QuickToggleModel.tooltipText): shown only while edit mode
//     is enabled and only on unexpanded (icon-only) toggles — expanded toggles
//     already show name + status, so they are self explanatory and get no
//     tooltip (D-223)
Item {
    id: root

    property real cellWidth: 100
    property real cellSpacing: Tokens.controlToggleSpacing
    property int cellSize: 1
    property string icon: "circle"
    property string name: ""
    property string status: ""
    property bool toggled: false
    property bool available: true
    property bool hasAltAction: false
    property bool badge: false
    property string tooltipText: ""
    // Edit-mode state (dots AndroidQuickToggleButton): toggled on by the
    // control center Edit button for Android style.
    property bool editMode: false
    // Index in ShellSettings.sidebarQuickToggles (-1 for unused toggles).
    property int buttonIndex: -1
    property string toggleType: ""

    readonly property bool hovered: editModeInteraction.containsMouse
        || leading.hovered || trailing.hovered

    signal activated()
    signal altActivated()
    signal editToggleEnabled()
    signal editToggleSize()
    signal editMovePosition(int offset)

    readonly property bool expanded: cellSize > 1
    // Split button: expanded toggles with an extra action.
    readonly property bool altExpanded: expanded && hasAltAction
    readonly property real restRadius: toggled ? Tokens.controlRadiusOn
        : height / 2
    readonly property color leadingContent: toggled ? Theme.c.colOnPrimary
        : Theme.c.colOnLayer3
    readonly property color trailingContent: toggled
        ? Theme.c.colOnPrimaryContainer : Theme.c.colOnLayer2

    implicitWidth: cellWidth * cellSize + cellSpacing * (cellSize - 1)
    implicitHeight: Tokens.controlToggleHeight
    opacity: available ? 1 : 0.45

    component Label: Column {
        id: label
        property color textColor
        spacing: 0

        Text {
            width: parent.width
            visible: root.name !== ""
            text: root.name
            elide: Text.ElideRight
            color: label.textColor
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.controlToggleNameSize)
            font.variableAxes: Tokens.roundedAxes(Tokens.controlToggleNameWeight)
            textFormat: Text.PlainText
        }
        Text {
            width: parent.width
            visible: root.status !== ""
            text: root.status
            elide: Text.ElideRight
            color: label.textColor
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.controlToggleStatusSize)
            font.variableAxes: Tokens.roundedAxes(Tokens.weightBody)
            textFormat: Text.PlainText
        }
    }

    // Main button; the icon segment of a split button.
    MorphButton {
        id: leading
        width: root.altExpanded ? Tokens.controlToggleLeadingWidth : parent.width
        height: parent.height
        interactive: root.available && !root.editMode
        leftRadius: root.restRadius
        rightRadius: root.altExpanded ? Tokens.controlRadiusInner
            : root.restRadius
        morphRight: !root.altExpanded
        color: root.toggled ? Theme.c.colPrimary : Theme.c.colLayer3Base
        contentColor: root.leadingContent
        onClicked: root.activated()
        onAltClicked: {
            if (root.hasAltAction)
                root.altActivated()
        }

        Icon {
            id: toggleIcon
            x: root.expanded && !root.altExpanded ? Tokens.controlToggleWidePad
                : (parent.width - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: Tokens.controlToggleIconSize
            fill: root.toggled ? 1 : 0
            color: root.leadingContent
        }

        Label {
            visible: root.expanded && !root.altExpanded
            anchors.left: toggleIcon.right
            anchors.leftMargin: Tokens.controlToggleLabelPad
            anchors.right: parent.right
            anchors.rightMargin: Tokens.controlToggleLabelPad
            anchors.verticalCenter: parent.verticalCenter
            textColor: root.leadingContent
        }

        Rectangle {
            visible: root.badge && !root.toggled
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Tokens.controlToggleBadgeMargin
            width: Tokens.controlToggleBadgeSize
            height: width
            radius: Tokens.radiusFull
            color: Theme.c.colPrimary
        }
    }

    // Label segment of a split button: opens the panel.
    MorphButton {
        id: trailing
        visible: root.altExpanded
        anchors.left: leading.right
        anchors.leftMargin: Tokens.controlConnectedGap
        anchors.right: parent.right
        height: parent.height
        interactive: root.available && !root.editMode
        leftRadius: Tokens.controlRadiusInner
        rightRadius: root.restRadius
        morphLeft: false
        color: root.toggled ? Theme.c.colPrimaryContainer : Theme.c.colLayer2Base
        contentColor: root.trailingContent
        onClicked: root.altActivated()

        Label {
            anchors.left: parent.left
            anchors.leftMargin: Tokens.controlToggleLabelPad
            anchors.right: chevron.left
            anchors.verticalCenter: parent.verticalCenter
            textColor: root.trailingContent
        }
        Icon {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: Tokens.controlToggleBadgeMargin
            anchors.verticalCenter: parent.verticalCenter
            name: "chevron_right"
            size: Tokens.controlToggleChevronSize
            color: root.trailingContent
        }
    }

    // Edit mode: what a click does — remove a placed toggle, add an unused one.
    Rectangle {
        visible: root.editMode
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.rightMargin: -Tokens.gapTiny
        anchors.topMargin: -Tokens.gapTiny * 2
        width: Tokens.controlToggleEditBadgeSize
        height: width
        radius: width / 2
        color: Theme.c.colTertiary
        border.width: Tokens.gapTiny
        border.color: Theme.c.colLayer0Base

        Icon {
            anchors.centerIn: parent
            name: root.buttonIndex < 0 ? "add" : "remove"
            size: Tokens.fontSizeNormal
            color: Theme.c.colOnTertiary
        }
    }

    // Edit-mode interaction layer (dots AndroidQuickToggleButton
    // editModeInteraction): blocks the normal toggle actions while editing.
    MouseArea {
        id: editModeInteraction
        visible: root.editMode
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons

        onReleased: (event) => {
            if (event.button === Qt.LeftButton)
                root.editToggleEnabled()
        }
        onPressed: (event) => {
            if (event.button === Qt.RightButton)
                root.editToggleSize()
        }
        onPressAndHold: root.editToggleSize()
        onWheel: (event) => {
            if (event.angleDelta.y < 0)
                root.editMovePosition(1)
            else if (event.angleDelta.y > 0)
                root.editMovePosition(-1)
            event.accepted = true
        }
    }

    // Dots tooltipText per toggle model, gated to edit mode and unexpanded
    // (icon-only) cells so normal hovering shows no tooltip and expanded
    // toggles (which already show name + status) get none either (D-223).
    StyledToolTip {
        text: root.tooltipText
        extraVisibleCondition: root.editMode && !root.expanded
    }
}
