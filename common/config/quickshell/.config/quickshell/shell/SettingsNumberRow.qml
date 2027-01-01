import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Whole-number setting with − / + buttons and an editable value (D-316).
// Controlled: bind `value`, react to edited(int).
SettingsRow {
    id: root

    property int value: 0
    property int from: 0
    property int to: 100
    property int stepSize: 1
    property string unit: ""

    signal edited(int value)

    function apply(next) {
        var n = Math.max(from, Math.min(to, next))
        if (n !== value)
            edited(n)
        input.text = String(value)
    }

    onValueChanged: input.text = String(value)

    RowLayout {
        spacing: Tokens.controlConnectedGap

        StepButton {
            icon: "remove"
            leftRadius: height / 2
            rightRadius: Tokens.settingsControlInnerRadius
            onClicked: root.apply(root.value - root.stepSize)
        }
        Rectangle {
            implicitWidth: Math.max(68, numberRow.implicitWidth + 24)
            implicitHeight: Tokens.settingsControlHeight
            radius: Tokens.settingsControlInnerRadius
            color: Theme.c.colSettingsField
            border.width: input.activeFocus ? 2 : 0
            border.color: Theme.c.colPrimary

            Row {
                id: numberRow
                anchors.centerIn: parent

                TextInput {
                    id: input
                    text: String(root.value)
                    color: Theme.c.colOnSurface
                    selectionColor: Theme.c.colPrimary
                    selectedTextColor: Theme.c.colOnPrimary
                    selectByMouse: true
                    font.family: Tokens.fontNumbers
                    font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                    font.weight: Tokens.weightEmphasized
                    validator: IntValidator { bottom: root.from; top: root.to }
                    // Also covers a value outside the range, which the
                    // validator would otherwise leave in the field.
                    onActiveFocusChanged: if (!activeFocus) commit()
                    Keys.onReturnPressed: commit()
                    Keys.onEnterPressed: commit()

                    function commit() {
                        var n = parseInt(text, 10)
                        root.apply(isNaN(n) ? root.value : n)
                    }
                }
                Text {
                    text: root.unit
                    color: Theme.c.colOnSurface
                    font: input.font
                    textFormat: Text.PlainText
                }
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                cursorShape: Qt.IBeamCursor
                onPressed: (mouse) => {
                    input.forceActiveFocus()
                    input.selectAll()
                    mouse.accepted = false
                }
            }
        }
        StepButton {
            icon: "add"
            leftRadius: Tokens.settingsControlInnerRadius
            rightRadius: height / 2
            onClicked: root.apply(root.value + root.stepSize)
        }
    }

    component StepButton: MorphButton {
        id: button
        property string icon: ""

        implicitWidth: Tokens.settingsControlHeight
        implicitHeight: Tokens.settingsControlHeight
        color: Theme.c.colSecondaryContainer
        contentColor: Theme.c.colOnSecondaryContainer

        Icon {
            anchors.centerIn: parent
            name: button.icon
            color: Theme.c.colOnSecondaryContainer
        }
    }
}
