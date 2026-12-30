import QtQuick
import "Tokens.js" as Tokens

// Shared interactive menu row (Wi-Fi, Bluetooth, audio, display and settings
// lists — Phase 7). 44 px touch height, optional leading icon, title/subtitle
// and trailing controls; the row's MouseArea sits underneath the declared
// content so trailing buttons receive their own clicks. `active` marks the
// current selection (primary colour), `selected` a highlighted result.
Rectangle {
    id: row

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false
    property bool selected: false
    property bool rowEnabled: true
    // Trailing controls (buttons, switches, chips) declared as children go to
    // the trailing row; the leading icon/text stay on the row itself.
    default property alias trailing: trail.data

    readonly property bool hovered: rowMouse.containsMouse && row.rowEnabled

    signal clicked()

    implicitHeight: Math.max(Tokens.touchTarget, textColumn.implicitHeight + Tokens.gapMedium * 2)
    implicitWidth: 260
    opacity: rowEnabled ? 1 : 0.45
    radius: Tokens.radiusSmall
    color: {
        if (selected || active)
            return rowMouse.pressed ? Theme.c.colLayer2Active : Theme.c.colLayer2
        if (rowMouse.pressed && rowEnabled)
            return Theme.c.colLayer1Active
        if (row.hovered)
            return Theme.c.colLayer1Hover
        return "transparent"
    }
    border.width: (active || selected) ? Tokens.borderWidth : 0
    border.color: Theme.c.colPrimary

    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    Ripple {
        id: ripple
        anchors.fill: parent
        radius: row.radius
        color: Theme.c.colLayer1Active
        rippleEnabled: row.rowEnabled
    }

    MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: row.rowEnabled
        cursorShape: Qt.PointingHandCursor
        onPressed: (mouse) => ripple.fire(mouse.x, mouse.y)
        onReleased: ripple.release()
        onCanceled: ripple.release()
        onClicked: row.clicked()
    }

    Icon {
        id: rowIcon
        visible: row.icon !== ""
        anchors.left: parent.left
        anchors.leftMargin: Tokens.gapMedium
        anchors.verticalCenter: parent.verticalCenter
        name: row.icon
        size: Tokens.iconSizeLarge
        color: row.active ? Theme.c.colPrimary : Theme.c.colOnLayer1
    }

    Column {
        id: textColumn
        anchors.left: rowIcon.visible ? rowIcon.right : parent.left
        anchors.leftMargin: Tokens.gapMedium
        anchors.right: trail.left
        anchors.rightMargin: Tokens.gapMedium
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.gapTiny

        Text {
            visible: row.title !== ""
            width: parent.width
            text: row.title
            elide: Text.ElideRight
            color: Theme.c.colOnLayer1
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Text {
            visible: row.subtitle !== ""
            width: parent.width
            text: row.subtitle
            elide: Text.ElideRight
            maximumLineCount: 2
            wrapMode: Text.Wrap
            color: Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }
    }

    Row {
        id: trail
        anchors.right: parent.right
        anchors.rightMargin: Tokens.gapSmall
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.gapSmall
    }
}
