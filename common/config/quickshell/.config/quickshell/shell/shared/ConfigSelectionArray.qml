import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland ConfigSelectionArray / SelectionGroupButton (D-189, D-193): a
// wrapping Flow (2 px gap) of segmented Material 3 buttons on
// secondaryContainer; the selected option is primary with onPrimary content,
// line ends are fully rounded (height / 2) and inner edges 6 px, with
// animated radius changes (dots GroupButton), hover / pressed state colours, a
// ripple click effect clipped to the segment corners and an optional tooltip
// per option. Options are [{ value, label, icon, tooltip }] objects;
// controlled via `currentValue` + selected().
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
            readonly property bool hovered: chipMouse.containsMouse
            readonly property string tooltip: String(chip.modelData.tooltip || "")

            implicitWidth: chipRow.implicitWidth + Tokens.settingsChoicePadH * 2
            implicitHeight: chipRow.implicitHeight + Tokens.settingsChoicePadV * 2
            topLeftRadius: (chip.isSelected || chip.leftmost) ? height / 2 : Tokens.radiusUnsharpenMore
            bottomLeftRadius: chip.topLeftRadius
            topRightRadius: (chip.isSelected || chip.rightmost) ? height / 2 : Tokens.radiusUnsharpenMore
            bottomRightRadius: chip.topRightRadius
            color: chip.isSelected
                ? (chipMouse.pressed ? Theme.c.colPrimaryActive
                    : chip.hovered ? Theme.c.colPrimaryHover : Theme.c.colPrimary)
                : (chipMouse.pressed ? Theme.c.colSecondaryContainerActive
                    : chip.hovered ? Theme.c.colSecondaryContainerHover
                        : Theme.c.colSecondaryContainer)
            Behavior on color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }
            Behavior on topLeftRadius {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationFastSpatial)
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on topRightRadius {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationFastSpatial)
                    easing.type: Easing.OutCubic
                }
            }

            Ripple {
                id: chipRipple
                anchors.fill: parent
                topLeftRadius: chip.topLeftRadius
                bottomLeftRadius: chip.bottomLeftRadius
                topRightRadius: chip.topRightRadius
                bottomRightRadius: chip.bottomRightRadius
                color: chip.isSelected ? Theme.c.colPrimaryActive
                    : Theme.c.colSecondaryContainerActive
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
                // Height of regular text, not of the label's glyphs (dots
                // SelectionGroupButton): symbols like ⌘ can have taller font
                // metrics and would make that one chip a different height.
                // The label is positioned by the centre of its glyph ink
                // rather than its line box, because a fallback-font symbol
                // like ⌘ has a much taller descent and a centred line box
                // would sit visibly too high (D-211).
                Item {
                    visible: chip.hasText
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: chip.hasText ? label.implicitWidth : 0
                    implicitHeight: labelMetrics.height

                    TextMetrics {
                        id: labelMetrics
                        font: label.font
                        text: "Abc"
                    }
                    TextMetrics {
                        id: glyphMetrics
                        font: label.font
                        text: label.text
                    }
                    Text {
                        id: label
                        text: String(chip.modelData.label || "")
                        anchors.horizontalCenter: parent.horizontalCenter
                        // Baseline is at -boundingRect.y from the text top;
                        // the ink centre is the tight bounding rect's middle.
                        y: parent.height / 2
                            - (-glyphMetrics.boundingRect.y
                                + glyphMetrics.tightBoundingRect.y
                                + glyphMetrics.tightBoundingRect.height / 2)
                        color: chip.isSelected ? Theme.c.colOnPrimary : Theme.c.colOnSecondaryContainer
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }
                }
            }

            MouseArea {
                id: chipMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: (mouse) => chipRipple.fire(mouse.x, mouse.y)
                onReleased: chipRipple.release()
                onCanceled: chipRipple.release()
                onClicked: root.selected(chip.modelData.value)
            }

            StyledToolTip {
                text: chip.tooltip
                shown: chip.hovered
            }
        }
    }
}
