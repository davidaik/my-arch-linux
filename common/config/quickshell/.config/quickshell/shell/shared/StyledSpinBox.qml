import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Material 3 spin box — dots-hyprland StyledSpinBox (D-219).
// Editable number field on a layer-2 rounded pill with -/+ indicators in
// their own corner-rounded buttons; numeric font for the value.
SpinBox {
    id: root

    property real baseHeight: Tokens.settingsSpinBoxHeight
    property real radius: Tokens.radiusSmall
    property real innerButtonRadius: Tokens.radiusUnsharpen

    editable: true
    opacity: root.enabled ? 1 : 0.4

    background: Rectangle {
        color: Theme.c.colLayer2
        radius: root.radius
    }

    contentItem: Item {
        implicitHeight: root.baseHeight
        implicitWidth: Math.max(labelText.implicitWidth, Tokens.settingsSpinBoxMinWidth)

        StyledTextInput {
            id: labelText
            anchors.centerIn: parent
            text: String(root.value)
            color: Theme.c.colOnLayer2
            font.family: Tokens.fontNumbers
            font.pixelSize: Theme.fs(Tokens.settingsSpinBoxNumberSize)
            validator: root.validator

            onTextChanged: {
                var parsed = parseFloat(text)
                if (!isNaN(parsed))
                    root.value = parsed
            }
        }
    }

    down.indicator: Rectangle {
        anchors {
            verticalCenter: parent.verticalCenter
            left: parent.left
        }
        implicitHeight: root.baseHeight
        implicitWidth: root.baseHeight
        topLeftRadius: root.radius
        bottomLeftRadius: root.radius
        topRightRadius: root.innerButtonRadius
        bottomRightRadius: root.innerButtonRadius
        color: root.down.pressed ? Theme.c.colLayer2Active
            : root.down.hovered ? Theme.c.colLayer2Hover
            : Tokens.withAlpha(Theme.c.colLayer2, 0)

        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }

        MaterialSymbol {
            anchors.centerIn: parent
            text: "remove"
            iconSize: Tokens.settingsSpinBoxIconSize
            color: Theme.c.colOnLayer2
        }
    }

    up.indicator: Rectangle {
        anchors {
            verticalCenter: parent.verticalCenter
            right: parent.right
        }
        implicitHeight: root.baseHeight
        implicitWidth: root.baseHeight
        topRightRadius: root.radius
        bottomRightRadius: root.radius
        topLeftRadius: root.innerButtonRadius
        bottomLeftRadius: root.innerButtonRadius
        color: root.up.pressed ? Theme.c.colLayer2Active
            : root.up.hovered ? Theme.c.colLayer2Hover
            : Tokens.withAlpha(Theme.c.colLayer2, 0)

        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }

        MaterialSymbol {
            anchors.centerIn: parent
            text: "add"
            iconSize: Tokens.settingsSpinBoxIconSize
            color: Theme.c.colOnLayer2
        }
    }
}
