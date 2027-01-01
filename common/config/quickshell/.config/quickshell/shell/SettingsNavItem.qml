import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Page button of the Settings navigation (D-316): a pill with the icon on a
// Material shape when selected, or icon above label when the rail is collapsed.
MorphButton {
    id: item

    property string icon: ""
    property real iconRotation: 0
    property string text: ""
    property bool selected: false
    property bool expanded: true
    // Number of search matches on the page; -1 when not searching.
    property int matches: -1

    implicitHeight: expanded ? Tokens.settingsNavItemHeight : Tokens.settingsNavCompactItemHeight
    leftRadius: expanded ? height / 2 : Tokens.settingsGroupRadius
    color: selected && expanded ? Theme.c.colSecondaryContainer : "transparent"
    contentColor: selected ? Theme.c.colOnSecondaryContainer : Theme.c.colOnSurfaceVariant

    Item {
        id: iconBox
        width: Tokens.settingsNavShapeSize
        height: width
        x: item.expanded ? 6 : (item.width - width) / 2
        y: item.expanded ? (item.height - height) / 2 : 2

        MaterialShape {
            anchors.fill: parent
            shape: MaterialShape.Shape.Cookie9Sided
            color: Theme.c.colPrimary
            scale: item.selected ? 1 : 0.5
            opacity: item.selected ? 1 : 0

            Behavior on scale {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationFastSpatial)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                }
            }
            Behavior on opacity {
                NumberAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }
        }
        Icon {
            anchors.centerIn: parent
            name: item.icon
            rotation: item.iconRotation
            size: 22
            fill: item.selected ? 1 : 0
            color: item.selected ? Theme.c.colOnPrimary : item.contentColor
            opacity: label.opacity
        }
    }

    Text {
        id: label
        x: item.expanded ? iconBox.x + iconBox.width + 12 : (item.width - width) / 2
        y: item.expanded ? (item.height - height) / 2 : iconBox.y + iconBox.height
        text: item.text
        color: item.selected && !item.expanded ? Theme.c.colOnSurface : item.contentColor
        opacity: item.matches === 0 ? 0.6 : 1
        font.family: Tokens.fontMain
        font.pixelSize: Theme.fs(item.expanded ? Tokens.fontSizeNormal : Tokens.fontSizeSmallie)
        font.weight: item.selected ? Tokens.weightEmphasized : Tokens.weightMedium
        textFormat: Text.PlainText
    }

    Rectangle {
        visible: item.expanded && item.matches > 0
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(height, countText.implicitWidth + 16)
        height: 28
        radius: 14
        color: Theme.c.colPrimary

        Text {
            id: countText
            anchors.centerIn: parent
            text: item.matches
            color: Theme.c.colOnPrimary
            font.family: Tokens.fontNumbers
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            font.weight: Tokens.weightStrong
            textFormat: Text.PlainText
        }
    }
}
