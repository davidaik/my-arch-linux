import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Centred modal dialog card — dots-hyprland WindowDialog (D-182, D-219).
// Full-area scrim (colScrim) with a centred surfaceContainerHigh card (350 px
// wide, radius 23, content padding = radius, 16 px gaps). `show` animates the
// card height and vertical offset; Esc or a click outside emits dismiss().
Rectangle {
    id: root

    property bool show: false
    default property alias contentData: contentColumn.data
    readonly property real backgroundHeight: contentColumn.implicitHeight
        + dialogBackground.radius * 2
    property real backgroundWidth: 350
    property real backgroundAnimationMovementDistance: 60

    signal dismiss()

    color: root.show ? Theme.c.colScrim
        : Tokens.withAlpha(Theme.c.colScrim, 0)
    radius: Tokens.barScreenRounding - Tokens.barOuterGap + 1
    visible: root.show || dialogBackground.implicitHeight > 0

    Behavior on color {
        ColorAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) {
            root.dismiss()
            event.accepted = true
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        onPressed: root.dismiss()
    }

    Rectangle {
        id: dialogBackground
        anchors.horizontalCenter: parent.horizontalCenter
        radius: Tokens.radiusLarge
        color: Theme.c.m3surfaceContainerHigh

        readonly property real targetY: root.height / 2 - root.backgroundHeight / 2
        y: root.show ? targetY
            : (targetY - root.backgroundAnimationMovementDistance)
        implicitWidth: root.backgroundWidth
        // Collapsed to 0 while hidden so the dialog can reopen cleanly.
        implicitHeight: root.show
            ? (contentColumn.implicitHeight + dialogBackground.radius * 2) : 0

        Behavior on implicitHeight {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveEmphasizedDecel
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveEmphasizedDecel
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            hoverEnabled: true
        }

        ColumnLayout {
            id: contentColumn
            anchors {
                fill: parent
                margins: dialogBackground.radius
            }
            spacing: Tokens.sessionConfirmGap
            opacity: root.show ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveEffects
                }
            }
        }
    }
}
