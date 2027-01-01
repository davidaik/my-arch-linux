import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Lock screen design picker (D-336): one card per design with a live preview.
// The selected card gets squarer and takes the primary colour (D-316).
SettingsRow {
    id: root

    property var options: []
    property string currentValue: ""

    signal selected(string value)

    keywords: options.map(option => option.label).join(" ")

    below: RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Repeater {
            model: root.options

            MorphButton {
                id: card

                required property var modelData
                readonly property bool current: root.currentValue === modelData.value

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 8 + preview.height + 44
                leftRadius: current ? Tokens.radiusNormal : Tokens.settingsHeroRadius
                color: current ? Theme.c.colPrimary : Theme.c.colSettingsField
                contentColor: current ? Theme.c.colOnPrimary : Theme.c.colOnSurface
                onClicked: root.selected(modelData.value)

                SettingsLockPreview {
                    id: preview
                    x: 8
                    y: 8
                    width: card.width - 16
                    height: implicitHeight
                    radius: card.topLeftRadius - 8
                    design: card.modelData.value
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: preview.y + preview.height + (44 - height) / 2
                    spacing: 6

                    Icon {
                        visible: card.current
                        anchors.verticalCenter: parent.verticalCenter
                        name: "check"
                        color: card.contentColor
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: card.modelData.label
                        color: card.contentColor
                        font.variableAxes: ({ "wght": Tokens.weightEmphasized, "wdth": 100 })
                    }
                }
            }
        }
    }
}
