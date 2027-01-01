import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "shared"
import "shared/Tokens.js" as Tokens

// Frame of the Wi-Fi and Bluetooth panels (D-340): a header with a shaped
// badge, title, state, a button for Settings > Connections (D-341) and the
// power switch, above content that scrolls when it
// is taller than `maxHeight` (set by PanelHost).
Item {
    id: root

    property string icon: ""
    property string title: ""
    property string status: ""
    property var badgeShape: MaterialShape.Shape.Cookie9Sided
    property bool checked: false
    property bool switchEnabled: true
    property real maxHeight: Number.POSITIVE_INFINITY
    default property alias content: column.data

    signal toggled(bool value)

    implicitHeight: header.height
        + (column.implicitHeight > 0 ? Tokens.controlPanelGap + viewport.height : 0)

    // For a new connection card or error at the top of the list.
    function scrollToTop() {
        flick.jumpTo(0)
    }

    // Scrolls `item` into view, used while a row opens.
    function reveal(item) {
        const top = item.mapToItem(column, 0, 0).y
        if (top + item.height > flick.contentY + flick.height)
            flick.jumpTo(Math.min(top, top + item.height - flick.height))
        else if (top < flick.contentY)
            flick.jumpTo(top)
    }

    // Text never sits on layer 0 itself: it is unreadable at 100% transparency.
    Rectangle {
        id: header
        width: parent.width
        height: Math.max(Tokens.panelHeaderHeight,
            headerText.implicitHeight + Tokens.panelRowPadY * 2)
        radius: Tokens.settingsGroupRadius
        color: Theme.c.colLayer3Base
    }
    RowLayout {
        anchors.fill: header
        anchors.leftMargin: Tokens.panelRowPadX
        anchors.rightMargin: Tokens.panelRowPadX
        spacing: Tokens.panelRowGap

        MaterialShape {
            implicitSize: Tokens.panelBadgeSize
            shape: root.badgeShape
            color: root.checked ? Theme.c.colPrimary : Theme.c.colSecondaryContainer

            Icon {
                anchors.centerIn: parent
                name: root.icon
                size: Tokens.iconSizeLarge
                fill: 1
                color: root.checked ? Theme.c.colOnPrimary
                    : Theme.c.colOnSecondaryContainer
            }
        }
        ColumnLayout {
            id: headerText
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                Layout.fillWidth: true
                text: root.title
                elide: Text.ElideRight
                color: Theme.c.colOnSurface
                font.family: Tokens.fontTitle
                font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
                font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
            }
            StyledText {
                Layout.fillWidth: true
                visible: text !== ""
                text: root.status
                elide: Text.ElideRight
                color: Theme.c.colOnSurfaceVariant
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            }
        }
        MorphButton {
            implicitWidth: Tokens.touchTarget
            implicitHeight: Tokens.touchTarget
            color: "transparent"
            contentColor: Theme.c.colOnSurfaceVariant
            onClicked: ShellState.openSettings("connections")

            Icon {
                anchors.centerIn: parent
                name: "settings"
                size: Tokens.controlSystemIconSize
                color: Theme.c.colOnSurfaceVariant
            }
        }
        MaterialSwitch {
            checked: root.checked
            uncheckedColor: Theme.c.colLayer1Base
            opacity: root.switchEnabled ? 1 : 0.45

            MouseArea {
                anchors.fill: parent
                anchors.margins: -(Tokens.touchTarget - parent.height) / 2
                enabled: root.switchEnabled
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggled(!root.checked)
            }
        }
    }

    // Rounds the corners of the rows cut off while scrolling.
    ClippingRectangle {
        id: viewport
        anchors {
            left: parent.left
            right: parent.right
            top: header.bottom
            topMargin: Tokens.controlPanelGap
        }
        height: Math.max(0, Math.min(column.implicitHeight,
            root.maxHeight - header.height - Tokens.controlPanelGap))
        radius: Tokens.settingsGroupRadius
        color: "transparent"

        StyledFlickable {
            id: flick
            anchors.fill: parent
            contentWidth: width
            contentHeight: column.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: column
                width: flick.width
                spacing: Tokens.controlPanelGap
            }
        }
    }
}
