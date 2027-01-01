import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Material ripple button — dots-hyprland RippleButton (D-193, D-219).
// Button surface with layer hover/active colours, toggled primary colours, a
// radial ripple clipped to the corner radius, and right/middle click actions.
Button {
    id: root

    property bool toggled: false
    property string buttonText: ""
    property bool pointingHandCursor: true
    property real buttonRadius: Tokens.radiusSmall
    property real buttonRadiusPressed: buttonRadius
    property real buttonEffectiveRadius: root.down ? root.buttonRadiusPressed
        : root.buttonRadius
    property int rippleDuration: Tokens.durationRipple
    property bool rippleEnabled: true
    property var downAction
    property var releaseAction
    property var altAction
    property var middleClickAction

    property color colBackground: "transparent"
    property color colBackgroundHover: Theme.c.colLayer1Hover
    property color colBackgroundToggled: Theme.c.colPrimary
    property color colBackgroundToggledHover: Theme.c.colPrimaryHover
    property color colRipple: Theme.c.colLayer1Active
    property color colRippleToggled: Theme.c.colPrimaryActive

    hoverEnabled: true
    // Inherit the Qt Quick Controls Basic style padding (6 px, horizontal 8 px)
    // like dots-hyprland RippleButton (D-219).
    opacity: enabled ? 1 : 0.4

    readonly property color buttonColor: root.toggled
        ? (root.hovered ? colBackgroundToggledHover : colBackgroundToggled)
        : (root.hovered ? colBackgroundHover : colBackground)
    readonly property color rippleColor: root.toggled ? colRippleToggled : colRipple

    background: Rectangle {
        id: buttonBackground

        radius: root.buttonEffectiveRadius
        implicitHeight: 30
        color: root.buttonColor

        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }

        Ripple {
            id: buttonRipple
            anchors.fill: parent
            radius: root.buttonEffectiveRadius
            topLeftRadius: root.buttonEffectiveRadius
            topRightRadius: root.buttonEffectiveRadius
            bottomLeftRadius: root.buttonEffectiveRadius
            bottomRightRadius: root.buttonEffectiveRadius
            color: root.rippleColor
            rippleEnabled: root.rippleEnabled && root.enabled
            rippleDuration: root.rippleDuration
        }
    }

    MouseArea {
        id: buttonMouseArea
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: root.pointingHandCursor ? Qt.PointingHandCursor
            : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onPressed: (event) => {
            if (event.button === Qt.RightButton) {
                if (root.altAction)
                    root.altAction(event)
                return
            }
            if (event.button === Qt.MiddleButton) {
                if (root.middleClickAction)
                    root.middleClickAction()
                return
            }
            root.down = true
            if (root.downAction)
                root.downAction()
            if (root.rippleEnabled)
                buttonRipple.fire(event.x, event.y)
        }

        onReleased: (event) => {
            root.down = false
            if (event.button !== Qt.LeftButton)
                return
            // Before the click: that may remove the button.
            if (root.rippleEnabled)
                buttonRipple.release()
            if (root.releaseAction)
                root.releaseAction()
            root.click()
        }

        onCanceled: {
            root.down = false
            if (root.rippleEnabled)
                buttonRipple.release()
        }
    }

    // Expose the ripple instance used by the MouseArea above.
    property alias rippleItem: buttonRipple

    contentItem: StyledText {
        text: root.buttonText
    }
}
