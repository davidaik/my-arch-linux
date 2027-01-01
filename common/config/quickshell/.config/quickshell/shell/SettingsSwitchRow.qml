import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// On/off setting (D-316); the whole row toggles. Controlled: bind `checked`.
SettingsRow {
    id: root

    property bool checked: false

    signal toggled(bool value)

    clickable: true
    onClicked: toggled(!checked)

    Rectangle {
        implicitWidth: Tokens.settingsSwitchWidth
        implicitHeight: Tokens.settingsSwitchHeight
        radius: height / 2
        color: root.checked ? Theme.c.colPrimary : Theme.c.colSettingsField
        border.width: 2
        border.color: root.checked ? Theme.c.colPrimary : Theme.c.colOutline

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
    }

    component Spring: NumberAnimation {
        duration: Theme.motion(Tokens.durationFastSpatial)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveExpressiveFastSpatial
    }
}
