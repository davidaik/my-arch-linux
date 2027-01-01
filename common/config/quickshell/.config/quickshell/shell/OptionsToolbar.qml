import QtQuick
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Selection-mode toolbar (dots-hyprland regionSelector/OptionsToolbar.qml):
// a floating pill with Rect and Circle tabs. `selectionMode` mirrors the
// current mode; clicking a tab emits selectionModeRequested(index) with the
// RegionSelection.SelectionMode value.
Rectangle {
    id: root

    property int selectionMode: 0
    signal selectionModeRequested(int mode)

    radius: Tokens.radiusSmall
    color: Theme.c.colLayer0NoBlur
    border.width: Tokens.borderWidth
    border.color: Theme.c.colLayer0Border
    implicitWidth: tabRow.implicitWidth + Tokens.gapMedium * 2
    implicitHeight: tabRow.implicitHeight + Tokens.gapSmall * 2

    RowLayout {
        id: tabRow
        anchors.centerIn: parent
        spacing: Tokens.gapSmall

        Repeater {
            model: [
                { "icon": "crop_free", "label": "Rect" },
                { "icon": "gesture", "label": "Circle" }
            ]
            delegate: Rectangle {
                id: tab
                required property var modelData
                required property int index

                readonly property bool selected: root.selectionMode === index
                implicitWidth: tabContent.implicitWidth + Tokens.gapMedium * 2
                implicitHeight: Tokens.touchTarget - Tokens.gapSmall
                radius: Tokens.radiusVerySmall
                color: tab.selected
                    ? Theme.c.colPrimaryContainer
                    : (tabMouse.containsMouse ? Theme.c.colLayer1Hover : "transparent")
                border.width: tab.selected ? Tokens.borderWidth : 0
                border.color: Theme.c.colPrimary

                Behavior on color {
                    ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                }

                RowLayout {
                    id: tabContent
                    anchors.centerIn: parent
                    spacing: Tokens.gapSmall

                    Icon {
                        name: tab.modelData.icon
                        size: Tokens.iconSize
                        color: tab.selected
                            ? Theme.c.colOnPrimaryContainer : Theme.c.colOnLayer0
                    }
                    Text {
                        text: tab.modelData.label
                        color: tab.selected
                            ? Theme.c.colOnPrimaryContainer : Theme.c.colOnLayer0
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                        font.weight: Tokens.weightMedium
                        textFormat: Text.PlainText
                    }
                }

                MouseArea {
                    id: tabMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selectionModeRequested(tab.index)
                }
            }
        }
    }
}
