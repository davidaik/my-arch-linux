import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland ConfigSelectionArray / SelectionGroupButton (D-189): a
// wrapping Flow (2 px gap) of segmented Material 3 buttons on
// secondaryContainer; the selected option is primary with onPrimary content,
// line ends are fully rounded (height / 2) and inner edges 6 px. Options are
// [{ value, label, icon }] objects; controlled via `currentValue` + selected().
Flow {
    id: root

    property var options: []
    property var currentValue: null

    signal selected(var value)

    Layout.fillWidth: true
    spacing: Tokens.settingsChoiceGap

    Repeater {
        id: choiceRepeater
        model: root.options

        delegate: Rectangle {
            id: chip
            required property var modelData
            required property int index
            property bool leftmost: index === 0
            property bool rightmost: index === root.options.length - 1

            readonly property bool isSelected: root.currentValue === chip.modelData.value
            readonly property bool hasIcon: String(chip.modelData.icon || "") !== ""
            readonly property bool hasText: String(chip.modelData.label || "") !== ""

            implicitWidth: chipRow.implicitWidth + Tokens.settingsChoicePadH * 2
            implicitHeight: chipRow.implicitHeight + Tokens.settingsChoicePadV * 2
            topLeftRadius: (chip.isSelected || chip.leftmost) ? height / 2 : Tokens.radiusUnsharpenMore
            bottomLeftRadius: chip.topLeftRadius
            topRightRadius: (chip.isSelected || chip.rightmost) ? height / 2 : Tokens.radiusUnsharpenMore
            bottomRightRadius: chip.topRightRadius
            color: chip.isSelected
                ? (chipMouse.pressed ? Theme.c.colPrimaryActive
                    : chipMouse.containsMouse ? Theme.c.colPrimaryHover : Theme.c.colPrimary)
                : (chipMouse.pressed ? Theme.c.colSecondaryContainerActive
                    : chipMouse.containsMouse ? Theme.c.colSecondaryContainerHover
                        : Theme.c.colSecondaryContainer)
            Behavior on color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }

            // Track line breaks so the outer ends of every wrapped line round
            // off (dots SelectionGroupButton leftmost/rightmost).
            onYChanged: {
                var prev = choiceRepeater.itemAt(index - 1)
                var onNewLine = !prev || prev.y !== y
                leftmost = index === 0 || onNewLine
                if (prev)
                    prev.rightmost = onNewLine
                rightmost = index === root.options.length - 1
            }

            Row {
                id: chipRow
                anchors.centerIn: parent
                spacing: chip.hasIcon && chip.hasText ? Tokens.gapTiny * 2 : 0

                Icon {
                    visible: chip.hasIcon
                    anchors.verticalCenter: parent.verticalCenter
                    name: String(chip.modelData.icon || "")
                    size: Tokens.settingsChoiceIconSize
                    color: chip.isSelected ? Theme.c.colOnPrimary : Theme.c.colOnSecondaryContainer
                }
                Text {
                    visible: chip.hasText
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(chip.modelData.label || "")
                    color: chip.isSelected ? Theme.c.colOnPrimary : Theme.c.colOnSecondaryContainer
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }

            MouseArea {
                id: chipMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.selected(chip.modelData.value)
            }
        }
    }
}
