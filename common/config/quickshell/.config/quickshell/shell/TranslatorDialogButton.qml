import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// dots-hyprland DialogButton (D-214): 36 px tall M3 text button, full radius,
// transparent layer-3 background with hover/active states, 14 px side padding
// and 15 px primary label.
Rectangle {
    id: dialogButton

    property string buttonText: ""
    signal clicked()

    implicitHeight: 36
    implicitWidth: dialogButtonText.implicitWidth + 28
    radius: Tokens.radiusFull
    color: dialogMouse.pressed ? Theme.c.colLayer3Active
        : dialogMouse.containsMouse ? Theme.c.colLayer3Hover
        : "transparent"

    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    Ripple {
        id: dialogRipple
        anchors.fill: parent
        radius: dialogButton.radius
        color: Theme.c.colLayer3Active
        rippleEnabled: dialogButton.enabled
    }

    Text {
        id: dialogButtonText
        anchors.centerIn: parent
        text: dialogButton.buttonText
        color: Theme.c.colPrimary
        font.family: Tokens.fontMain
        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        font.weight: Tokens.weightBody
        textFormat: Text.PlainText
    }

    MouseArea {
        id: dialogMouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: dialogButton.enabled
        cursorShape: Qt.PointingHandCursor
        onPressed: (mouse) => dialogRipple.fire(mouse.x, mouse.y)
        onReleased: dialogRipple.release()
        onCanceled: dialogRipple.release()
        onClicked: dialogButton.clicked()
    }
}
