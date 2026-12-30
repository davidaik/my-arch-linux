import QtQuick
import "Tokens.js" as Tokens

// Shared list row (menus, notification history, clipboard, launcher results):
// small radius, layer 1 surfaces with hover/active states, 44 px minimum
// height, optional icon, title/subtitle and trailing content.
Rectangle {
    id: row

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool selected: false
    property bool showDivider: false
    // Optional trailing content: `trailing: [ Item { ... } ]` (not the default
    // property, so the row's own children stay on the row)
    property alias trailing: trail.data

    readonly property bool hovered: rowMouse.containsMouse

    signal clicked()
    signal secondaryClicked()

    implicitHeight: Math.max(Tokens.touchTarget, textColumn.implicitHeight + Tokens.gapMedium * 2)
    implicitWidth: 260
    radius: Tokens.radiusSmall
    color: selected
        ? (rowMouse.pressed ? Theme.c.colLayer2Active : Theme.c.colLayer2)
        : (rowMouse.pressed ? Theme.c.colLayer1Active
            : (row.hovered ? Theme.c.colLayer1Hover : "transparent"))
    border.width: selected ? 1 : 0
    border.color: Theme.c.colPrimary

    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    Ripple {
        id: ripple
        anchors.fill: parent
        radius: row.radius
        color: Theme.c.colLayer1Active
    }

    Icon {
        id: rowIcon
        visible: row.icon !== ""
        anchors.left: parent.left
        anchors.leftMargin: Tokens.gapMedium
        anchors.verticalCenter: parent.verticalCenter
        name: row.icon
        size: Tokens.iconSizeLarge
        color: Theme.c.colOnLayer1
    }

    Column {
        id: textColumn
        anchors.left: rowIcon.visible ? rowIcon.right : parent.left
        anchors.leftMargin: rowIcon.visible ? Tokens.gapMedium : Tokens.gapMedium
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
        anchors.rightMargin: Tokens.gapMedium
        anchors.verticalCenter: parent.verticalCenter
        spacing: Tokens.gapSmall
    }

    Rectangle {
        visible: row.showDivider
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Tokens.gapMedium
        anchors.rightMargin: Tokens.gapMedium
        height: 1
        color: Theme.c.colOutlineVariant
    }

    MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onPressed: (mouse) => ripple.fire(mouse.x, mouse.y)
        onReleased: ripple.release()
        onCanceled: ripple.release()
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton)
                row.secondaryClicked()
            else
                row.clicked()
        }
    }
}
