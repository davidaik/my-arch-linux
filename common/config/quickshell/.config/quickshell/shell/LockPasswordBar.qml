import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Password field and unlock button of the Horizon and Cookie window lock screens
// (D-336). Everything follows from `barHeight`. The unlock button is round and
// gets squarer once there is something to submit, like the toggles of the
// control center (D-308), and shows the loading shape while PAM checks.
Item {
    id: root

    required property var surface
    property real barHeight: 88
    property real barRadius: height / 2
    property real dotSize: barHeight * 0.38
    property real buttonWidth: barHeight
    readonly property real pad: Math.round(barHeight * 0.125)
    readonly property bool busy: surface.context.unlockInProgress
    readonly property bool armed: surface.context.currentText.length > 0

    implicitHeight: barHeight
    transform: Translate { x: root.surface.shakeX }

    StyledRectangularShadow { target: pill }

    Rectangle {
        id: pill
        anchors.fill: parent
        radius: root.barRadius
        color: Theme.c.colSurfaceContainer
        border.width: root.surface.context.showFailure ? 3 : 0
        border.color: Theme.c.colError
    }

    LockPasswordField {
        anchors {
            left: parent.left
            right: unlockButton.left
            top: parent.top
            bottom: parent.bottom
            leftMargin: root.pad + root.barHeight * 0.2
            rightMargin: root.pad
        }
        surface: root.surface
        fontSize: Theme.fs(Math.max(Tokens.fontSizeNormal, Math.min(26, root.barHeight * 0.25)))
        dotSize: root.dotSize
        dotSpacing: root.dotSize * 0.2
        dotColors: [Theme.c.colPrimary, Theme.c.colTertiary, Theme.c.colOnPrimaryContainer]
    }

    MorphButton {
        id: unlockButton
        anchors {
            right: parent.right
            rightMargin: root.pad
            verticalCenter: parent.verticalCenter
        }
        width: root.buttonWidth
        height: root.barHeight - 2 * root.pad
        leftRadius: root.armed ? height * 0.32 : height / 2
        pressedRadius: height * 0.2
        color: Theme.c.colPrimary
        contentColor: Theme.c.colOnPrimary
        interactive: !root.busy
        Accessible.role: Accessible.Button
        Accessible.name: "Unlock"
        onClicked: root.surface.context.tryUnlock()

        Icon {
            anchors.centerIn: parent
            visible: !root.busy
            name: root.surface.confirmIcon()
            size: Math.round(unlockButton.height * 0.5)
            color: Theme.c.colOnPrimary
        }
        Loader {
            anchors.centerIn: parent
            active: root.busy
            sourceComponent: MaterialLoadingIndicator {
                implicitSize: unlockButton.height * 0.8
            }
        }
    }
}
