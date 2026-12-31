import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Material 3 expressive toolbar — dots-hyprland Toolbar (D-219).
// 56 px surface-container pill with 8 px padding, 4 px spacing and an optional
// elevation shadow; children go into the inner RowLayout.
Item {
    id: root

    property bool enableShadow: true
    property real padding: Tokens.gapSmall + 3
    property alias colBackground: background.color
    property alias spacing: toolbarLayout.spacing
    default property alias toolbarData: toolbarLayout.data
    implicitWidth: background.implicitWidth
    implicitHeight: background.implicitHeight
    property alias radius: background.radius

    Loader {
        active: root.enableShadow
        anchors.fill: background
        sourceComponent: StyledRectangularShadow {
            target: background
            anchors.fill: undefined
        }
    }

    Rectangle {
        id: background
        anchors.fill: parent
        color: Theme.c.m3surfaceContainer
        implicitHeight: 56
        implicitWidth: toolbarLayout.implicitWidth + root.padding * 2
        radius: height / 2

        RowLayout {
            id: toolbarLayout
            spacing: 4
            anchors {
                fill: parent
                margins: root.padding
            }
        }
    }
}
