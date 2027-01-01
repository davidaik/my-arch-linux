import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// One choice out of a few, as connected buttons (D-316). Options are
// [{ value, label, icon }]; controlled via `currentValue` + selected(value).
// `wide` puts the buttons below the label, which also happens in a narrow
// window.
SettingsRow {
    id: root

    property var options: []
    property var currentValue: null
    property bool wide: false

    signal selected(var value)

    // Nerd-font symbols (private-use characters) and ⌘, for the Super key.
    function isGlyph(label) {
        var code = label === "" ? 0 : label.codePointAt(0)
        return (code >= 0xE000 && code <= 0xF8FF) || code >= 0xF0000 || code === 0x2318
    }

    keywords: options.map(option => option.label).join(" ")
    stacked: wide || (width > 0 && width < Tokens.settingsInlineMinWidth)

    below: Loader {
        active: root.stacked
        visible: active
        Layout.fillWidth: true
        sourceComponent: Choices { fill: true }
    }

    Loader {
        active: !root.stacked
        visible: active
        // Keeps the buttons on one line next to a long description; the text
        // wraps instead. Many buttons may still wrap.
        Layout.preferredWidth: item ? Math.ceil(item.naturalWidth) : 0
        Layout.minimumWidth: Math.min(Layout.preferredWidth, root.width * 0.6)
        sourceComponent: Choices {}
    }

    component Choices: Flow {
        id: choices

        property bool fill: false
        readonly property real naturalWidth: {
            var total = Math.max(0, repeater.count - 1) * spacing
            for (var i = 0; i < repeater.count; i++) {
                var chip = repeater.itemAt(i)
                total += chip ? chip.naturalWidth : 0
            }
            return total
        }
        // Buttons share a full line, or keep their size when they need several.
        readonly property bool oneLine: naturalWidth <= width
        readonly property real extraWidth: fill && oneLine && repeater.count > 0
            ? Math.floor((width - naturalWidth) / repeater.count) : 0

        spacing: Tokens.controlConnectedGap

        Repeater {
            id: repeater
            model: root.options

            delegate: MorphButton {
                id: chip

                required property var modelData
                required property int index
                readonly property bool selected: root.currentValue === modelData.value
                readonly property string label: String(modelData.label || "")
                readonly property string symbol: selected && label !== "" && !glyph
                    ? "check" : String(modelData.icon || "")
                readonly property bool glyph: root.isGlyph(label)
                readonly property real naturalWidth: chipRow.implicitWidth + 28

                width: naturalWidth + choices.extraWidth
                height: Tokens.settingsControlHeight
                leftRadius: selected || index === 0
                    ? height / 2 : Tokens.settingsControlInnerRadius
                rightRadius: selected || index === repeater.count - 1
                    ? height / 2 : Tokens.settingsControlInnerRadius
                color: selected ? Theme.c.colPrimary : Theme.c.colSecondaryContainer
                contentColor: selected ? Theme.c.colOnPrimary : Theme.c.colOnSecondaryContainer
                onClicked: root.selected(modelData.value)

                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 6

                    Icon {
                        visible: chip.symbol !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        name: chip.symbol
                        color: chip.contentColor
                    }
                    Text {
                        visible: chip.label !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        height: chip.glyph ? Tokens.iconSize : implicitHeight
                        verticalAlignment: Text.AlignVCenter
                        text: chip.label
                        color: chip.contentColor
                        font.family: chip.glyph ? Tokens.fontNerd : Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        font.weight: Tokens.weightEmphasized
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }
}
