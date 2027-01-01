import QtQuick
import "Tokens.js" as Tokens

// Material 3 Expressive switch with a check mark (D-316), used by the Settings
// rows and the Wi-Fi and Bluetooth panels (D-340). Display only: the owner
// binds `checked` and handles the click, so a whole row can toggle it.
Rectangle {
    id: root

    property bool checked: false
    property color uncheckedColor: Theme.c.colSettingsField

    implicitWidth: Tokens.settingsSwitchWidth
    implicitHeight: Tokens.settingsSwitchHeight
    radius: height / 2
    color: checked ? Theme.c.colPrimary : uncheckedColor
    border.width: 2
    border.color: checked ? Theme.c.colPrimary : Theme.c.colOutline

    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    Rectangle {
        width: root.checked ? 24 : 16
        height: width
        radius: height / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? parent.width - width - 4 : 8
        color: root.checked ? Theme.c.colOnPrimary : Theme.c.colOutline

        Behavior on width { Spring {} }
        Behavior on x { Spring {} }

        Icon {
            anchors.centerIn: parent
            name: "check"
            size: 16
            weight: Tokens.weightStrong
            color: Theme.c.colPrimary
            opacity: root.checked ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }
        }
    }

    component Spring: NumberAnimation {
        duration: Theme.motion(Tokens.durationFastSpatial)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveExpressiveFastSpatial
    }
}
