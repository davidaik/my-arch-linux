import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland ConfigSelectionArray (D-189, D-193, D-219): a wrapping Flow of
// shared SelectionGroupButtons (dots GroupButton children) — secondaryContainer
// chips, primary when selected, pill ends at line boundaries, ripples and
// per-option tooltips. Options are [{ value, label, icon, tooltip }] objects;
// controlled via `currentValue` + selected(value).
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

        delegate: SelectionGroupButton {
            id: chip
            required property var modelData
            required property int index

            readonly property bool isSelected: root.currentValue === chip.modelData.value
            readonly property string tooltip: String(chip.modelData.tooltip || "")

            buttonIcon: String(chip.modelData.icon || "")
            buttonText: String(chip.modelData.label || "")
            toggled: chip.isSelected
            // D-211: keep the chip height of plain text so a symbol-only label
            // (⌘) does not make that one chip taller.
            implicitHeight: Math.max(contentItem.implicitHeight
                + verticalPadding * 2, labelMetrics.height
                + verticalPadding * 2)
            TextMetrics {
                id: labelMetrics
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                text: "Abc"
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
                if (index === 0)
                    leftmost = true
            }

            onClicked: root.selected(chip.modelData.value)

            StyledToolTip {
                text: chip.tooltip
                shown: chip.hovered && chip.tooltip !== ""
            }
        }
    }
}
