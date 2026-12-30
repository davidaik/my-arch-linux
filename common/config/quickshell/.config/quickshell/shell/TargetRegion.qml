import QtQuick
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Highlight box for a selectable target region (dots-hyprland
// regionSelector/TargetRegion.qml): window, layer surface or detected content
// region, in screen-local logical pixels (`clientDimensions` has the
// hyprctl-style shape { at: [x, y], size: [w, h] }). A click inside selects the
// whole target; hovering it thickens the border and fills it.
Rectangle {
    id: root

    required property var clientDimensions

    property color colBackground: Qt.alpha(Theme.c.colScrim, 0.85)
    property color colForeground: Theme.c.colInverseOnSurface
    property bool showLabel: ShellSettings.regionTargetShowLabel
    property bool showIcon: false
    property bool targeted: false
    property color borderColor: Theme.c.colSecondary
    property color fillColor: "transparent"
    property string text: ""
    property real textPadding: Tokens.gapMedium

    z: 2
    x: clientDimensions.at[0]
    y: clientDimensions.at[1]
    width: clientDimensions.size[0]
    height: clientDimensions.size[1]
    color: root.fillColor
    border.color: root.borderColor
    border.width: root.targeted ? 4 : 2
    radius: Tokens.radiusVerySmall
    visible: opacity > 0

    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }
    Behavior on opacity {
        NumberAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    Loader {
        anchors {
            top: parent.top
            left: parent.left
            topMargin: root.textPadding
            leftMargin: root.textPadding
        }
        active: root.showLabel && root.width > 0 && root.height > 0
        sourceComponent: Rectangle {
            property real verticalPadding: Tokens.gapSmall
            property real horizontalPadding: Tokens.gapMedium
            radius: Tokens.radiusSmall
            color: root.colBackground
            border.width: Tokens.borderWidth
            border.color: Theme.c.colOutlineVariant
            implicitWidth: regionInfoRow.implicitWidth + horizontalPadding * 2
            implicitHeight: regionInfoRow.implicitHeight + verticalPadding * 2

            Row {
                id: regionInfoRow
                anchors.centerIn: parent
                spacing: Tokens.gapTiny

                Loader {
                    id: regionIconLoader
                    active: root.showIcon
                    visible: active
                    anchors.verticalCenter: parent.verticalCenter
                    sourceComponent: Icon {
                        name: "window"
                        size: Tokens.iconSize
                        color: root.colForeground
                    }
                }

                Text {
                    id: regionText
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.text
                    color: root.colForeground
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
