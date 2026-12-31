import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Dots-hyprland Android-style quick toggle (CC-2, D-172 — dots
// AndroidQuickToggleButton): 56 px cell spanning 1…N columns of the grid.
//   - off: layer-2 pill (radius height/2); on: primary rounded rectangle
//     (radius 23), filled onPrimary icon and text
//   - spanning toggles show a 44 px icon box (layer 3 off, primary on) and a
//     name + status text column; 1-column toggles are icon-only
//   - when the toggle has an extra action (dots: open the Wi-Fi / Bluetooth /
//     Audio dialog), clicking the icon runs the main toggle and clicking the
//     text area runs the extra action (our D-170 panel entries)
//   - edit mode (dots AndroidQuickToggleButton editModeInteraction): the
//     normal action areas are disabled and a blocking MouseArea turns the
//     cell into a layout editor — LMB adds/removes the toggle, RMB or
//     press-and-hold toggles its size (1×/2×), the wheel swaps its position
//     (CC-2, D-205 edit mode)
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
        || bodyMouse.containsMouse || iconMouse.containsMouse

    signal activated()
    signal altActivated()
    signal editToggleEnabled()
    signal editToggleSize()
    signal editMovePosition(int offset)

    readonly property bool expanded: cellSize > 1
    // dots AndroidQuickToggleButton: expanded toggles that open a dialog
    // (alt action) keep the layer-2 background when toggled and show the
    // primary icon box; other toggles fill with primary when on.
    readonly property bool altExpanded: expanded && hasAltAction

    implicitWidth: cellWidth * cellSize + cellSpacing * (cellSize - 1)
    implicitHeight: Tokens.controlToggleHeight
    opacity: available ? 1 : 0.45

    MouseArea {
        id: bodyMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: root.available && !root.editMode
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.expanded && root.hasAltAction)
                root.altActivated()
            else
                root.activated()
        }
    }

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: bodyMouse.pressed ? Tokens.controlToggleRadiusPressed
            : (root.toggled ? Tokens.controlToggleRadius : height / 2)
        color: {
            if (root.toggled && !root.altExpanded) {
                if (bodyMouse.pressed || iconMouse.pressed)
                    return Theme.c.colPrimaryActive
                if (bodyMouse.containsMouse || iconMouse.containsMouse)
                    return Theme.c.colPrimaryHover
                return Theme.c.colPrimary
            }
            if (bodyMouse.pressed || iconMouse.pressed)
                return Theme.c.colLayer2Active
            if (bodyMouse.containsMouse || iconMouse.containsMouse)
                return Theme.c.colLayer2Hover
            return Theme.c.colLayer2
        }

        Behavior on radius {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.OutCubic
            }
        }
        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }

        RowLayout {
            visible: root.expanded
            anchors.fill: parent
            anchors.leftMargin: Tokens.controlTogglePadding
            anchors.rightMargin: Tokens.controlTogglePadding
            spacing: Tokens.controlToggleContentGap

            Rectangle {
                Layout.preferredWidth: Tokens.controlToggleHeight
                    - Tokens.controlTogglePadding * 2
                Layout.preferredHeight: Tokens.controlToggleHeight
                    - Tokens.controlTogglePadding * 2
                Layout.alignment: Qt.AlignVCenter
                radius: Math.max(Tokens.radiusSmall,
                    bg.radius - Tokens.controlTogglePadding)
                // dots: only expanded toggles with an extra action draw the
                // icon box; others show the icon directly on the button fill.
                color: root.altExpanded
                    ? (root.toggled ? Theme.c.colPrimary : Theme.c.colLayer3)
                    : "transparent"

                Behavior on radius {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationEffects)
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on color {
                    ColorAnimation {
                        duration: Theme.motion(Tokens.durationEffects)
                    }
                }

                Icon {
                    anchors.centerIn: parent
                    name: root.icon
                    size: Tokens.controlToggleExpandedIconSize
                    fill: root.toggled ? 1 : 0
                    color: root.toggled ? Theme.c.colOnPrimary
                        : Theme.c.colOnLayer3
                }
            }

            Column {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: -Tokens.gapTiny

                Text {
                    width: parent.width
                    visible: root.name !== ""
                    text: root.name
                    elide: Text.ElideRight
                    color: (root.toggled && !root.altExpanded)
                        ? Theme.c.colOnPrimary : Theme.c.colOnLayer2
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.controlToggleNameSize)
                    font.weight: Tokens.controlToggleNameWeight
                    textFormat: Text.PlainText
                }

                Text {
                    width: parent.width
                    visible: root.status !== ""
                    text: root.status
                    elide: Text.ElideRight
                    color: (root.toggled && !root.altExpanded)
                        ? Theme.c.colOnPrimary : Theme.c.colOnLayer2
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.controlToggleStatusSize)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }
        }

        Icon {
            visible: !root.expanded
            anchors.centerIn: parent
            name: root.icon
            size: Tokens.controlToggleIconSize
            fill: root.toggled ? 1 : 0
            color: root.toggled ? Theme.c.colOnPrimary : Theme.c.colOnLayer2
        }

        Rectangle {
            visible: root.badge && !root.toggled
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: Tokens.controlToggleBadgeMargin
            anchors.rightMargin: Tokens.controlToggleBadgeMargin
            width: Tokens.controlToggleBadgeSize
            height: width
            radius: Tokens.radiusFull
            color: Theme.c.colPrimary
        }

        // Main-action hit area over the icon box of expanded toggles with an
        // extra action (dots behaviour: icon toggles, the rest opens the panel).
        MouseArea {
            id: iconMouse
            visible: root.expanded && root.hasAltAction
            enabled: root.available && !root.editMode
            x: Tokens.controlTogglePadding
            y: Tokens.controlTogglePadding
            width: Tokens.controlToggleHeight - Tokens.controlTogglePadding * 2
            height: width
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.activated()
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
