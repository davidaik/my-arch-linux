import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland ConfigSpinBox + StyledSpinBox (D-189, D-193): icon + label row
// with a 35 px layer-2 spin box — 12 px radius, 35 px remove/add indicator
// columns with 2 px inner corners, centered editable number in the numbers
// font, 15 px text, hover / press states, clipped ripples on the indicators,
// indicator tooltips and an optional row tooltip. Controlled: bind `value`,
// react to edited(int).
RowLayout {
    id: root

    property string icon: ""
    property string text: ""
    property int value: 0
    property int from: 0
    property int to: 100
    property int stepSize: 1
    property string tooltip: ""
    // `enabled` is Item.enabled (not redeclared) — D-144.

    readonly property bool hovered: rowHover.hovered

    signal edited(int value)

    Layout.fillWidth: true
    // D-199: flush left with section headings; keep the 8 px right inset.
    Layout.rightMargin: Tokens.settingsRowPadding
    spacing: Tokens.gapMedium
    opacity: enabled ? 1 : 0.4

    HoverHandler {
        id: rowHover
    }

    Icon {
        visible: root.icon !== ""
        Layout.alignment: Qt.AlignVCenter
        name: root.icon
        size: Tokens.settingsChoiceIconSize
        color: Theme.c.colOnSecondaryContainer
    }
    Text {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        text: root.text
        elide: Text.ElideRight
        color: Theme.c.colOnSecondaryContainer
        font.family: Tokens.fontMain
        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        font.weight: Tokens.weightBody
        textFormat: Text.PlainText
    }

    Rectangle {
        id: box

        Layout.alignment: Qt.AlignVCenter
        Layout.preferredHeight: Tokens.settingsSpinBoxHeight
        // dots StyledSpinBox: two 35 px indicator columns around the editable
        // number (content width max(40, number width)), no extra padding.
        Layout.preferredWidth: Tokens.settingsSpinBoxHeight * 2
            + Math.max(Tokens.settingsSpinBoxMinWidth, numberInput.implicitWidth)
        radius: Tokens.radiusSmall
        color: Theme.c.colLayer2

        Rectangle {
            id: downButton
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Tokens.settingsSpinBoxHeight
            topLeftRadius: Tokens.radiusSmall
            bottomLeftRadius: Tokens.radiusSmall
            topRightRadius: Tokens.radiusUnsharpen
            bottomRightRadius: Tokens.radiusUnsharpen
            color: downMouse.pressed ? Theme.c.colLayer2Active
                : (downMouse.containsMouse ? Theme.c.colLayer2Hover : "transparent")
            Behavior on color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }

            Ripple {
                id: downRipple
                anchors.fill: parent
                topLeftRadius: Tokens.radiusSmall
                bottomLeftRadius: Tokens.radiusSmall
                topRightRadius: Tokens.radiusUnsharpen
                bottomRightRadius: Tokens.radiusUnsharpen
                color: Theme.c.colLayer1Active
                rippleEnabled: root.enabled
            }

            Icon {
                anchors.centerIn: parent
                name: "remove"
                size: Tokens.settingsSpinBoxIconSize
                color: Theme.c.colOnLayer2
            }
            MouseArea {
                id: downMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: (mouse) => downRipple.fire(mouse.x, mouse.y)
                onReleased: downRipple.release()
                onCanceled: downRipple.release()
                onClicked: root.step(-root.stepSize)
            }
            StyledToolTip {
                text: "Decrease"
                shown: downMouse.containsMouse && root.enabled
            }
        }

        Rectangle {
            id: upButton
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Tokens.settingsSpinBoxHeight
            topRightRadius: Tokens.radiusSmall
            bottomRightRadius: Tokens.radiusSmall
            topLeftRadius: Tokens.radiusUnsharpen
            bottomLeftRadius: Tokens.radiusUnsharpen
            color: upMouse.pressed ? Theme.c.colLayer2Active
                : (upMouse.containsMouse ? Theme.c.colLayer2Hover : "transparent")
            Behavior on color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }

            Ripple {
                id: upRipple
                anchors.fill: parent
                topRightRadius: Tokens.radiusSmall
                bottomRightRadius: Tokens.radiusSmall
                topLeftRadius: Tokens.radiusUnsharpen
                bottomLeftRadius: Tokens.radiusUnsharpen
                color: Theme.c.colLayer1Active
                rippleEnabled: root.enabled
            }

            Icon {
                anchors.centerIn: parent
                name: "add"
                size: Tokens.settingsSpinBoxIconSize
                color: Theme.c.colOnLayer2
            }
            MouseArea {
                id: upMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPressed: (mouse) => upRipple.fire(mouse.x, mouse.y)
                onReleased: upRipple.release()
                onCanceled: upRipple.release()
                onClicked: root.step(root.stepSize)
            }
            StyledToolTip {
                text: "Increase"
                shown: upMouse.containsMouse && root.enabled
            }
        }

        TextInput {
            id: numberInput
            anchors.centerIn: parent
            width: Math.max(Tokens.settingsSpinBoxMinWidth, implicitWidth)
            horizontalAlignment: TextInput.AlignHCenter
            verticalAlignment: TextInput.AlignVCenter
            text: String(root.value)
            color: Theme.c.colOnLayer2
            font.family: Tokens.fontNumbers
            font.pixelSize: Theme.fs(Tokens.settingsSpinBoxNumberSize)
            font.weight: Tokens.weightBody
            selectByMouse: true
            validator: IntValidator { bottom: root.from; top: root.to }
            onEditingFinished: commit()
            Keys.onReturnPressed: commit()
            Keys.onEnterPressed: commit()

            function commit() {
                var n = parseInt(String(text), 10)
                if (!isFinite(n)) {
                    text = String(root.value)
                    return
                }
                n = Math.max(root.from, Math.min(root.to, n))
                if (n !== root.value)
                    root.edited(n)
                text = String(root.value)
            }
        }
    }

    function step(delta) {
        var n = Math.max(root.from, Math.min(root.to, root.value + delta))
        if (n !== root.value)
            root.edited(n)
    }

    onValueChanged: numberInput.text = String(root.value)

    StyledToolTip {
        text: root.tooltip
        shown: root.hovered && root.enabled
            && !downMouse.containsMouse && !upMouse.containsMouse
    }
}
