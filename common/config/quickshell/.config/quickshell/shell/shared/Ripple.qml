import QtQuick
import Qt5Compat.GraphicalEffects
import "Tokens.js" as Tokens

// Material 3 ripple click effect — the dots-hyprland RippleButton ripple
// (D-193). Declare it inside a button surface before its content, anchor it to
// the surface and call fire(x, y) on press / release() on release. The radial
// gradient grows from the pointer over Tokens.durationRipple and fades over
// twice that; it is clipped to the surface's corner radii with an OpacityMask
// so the ripple never spills past rounded corners.
Item {
    id: root

    property real radius: Tokens.radiusSmall
    // Per-corner overrides for segmented buttons / spin-box indicators that
    // round only their outer edges (dots SelectionGroupButton, StyledSpinBox).
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property color color: Theme.c.colLayer1Active
    property bool rippleEnabled: true
    // Dots RippleButton.rippleDuration (1200 ms grow, 2x fade) — D-193.
    property int rippleDuration: Tokens.durationRipple

    function fire(px, py) {
        if (!rippleEnabled || width <= 0 || height <= 0)
            return
        var dist = function(ox, oy) {
            return ox * ox + oy * oy
        }
        rippleAnim.rippleX = px
        rippleAnim.rippleY = py
        rippleAnim.rippleRadius = Math.sqrt(Math.max(
            dist(0, 0), dist(0, height), dist(width, 0), dist(width, height)))
        rippleFadeAnim.complete()
        rippleAnim.restart()
    }

    function release() {
        if (!rippleEnabled)
            return
        rippleFadeAnim.restart()
    }

    Rectangle {
        id: clipSurface
        anchors.fill: parent
        color: "transparent"
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: clipSurface.width
                height: clipSurface.height
                topLeftRadius: root.topLeftRadius
                topRightRadius: root.topRightRadius
                bottomLeftRadius: root.bottomLeftRadius
                bottomRightRadius: root.bottomRightRadius
            }
        }

        Rectangle {
            id: ripple
            x: rippleAnim.rippleX
            y: rippleAnim.rippleY
            width: 0
            height: 0
            opacity: 0
            visible: width > 0 && height > 0
            color: "transparent"
            transform: Translate {
                x: -ripple.width / 2
                y: -ripple.height / 2
            }

            RadialGradient {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: root.color }
                    GradientStop { position: 0.3; color: root.color }
                    GradientStop {
                        position: 0.5
                        color: Qt.rgba(root.color.r, root.color.g, root.color.b, 0)
                    }
                }
            }
        }
    }

    NumberAnimation {
        id: rippleFadeAnim
        target: ripple
        property: "opacity"
        to: 0
        duration: Theme.motion(root.rippleDuration * 2)
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: rippleAnim
        property real rippleX: 0
        property real rippleY: 0
        property real rippleRadius: 0

        PropertyAction {
            target: ripple
            property: "x"
            value: rippleAnim.rippleX
        }
        PropertyAction {
            target: ripple
            property: "y"
            value: rippleAnim.rippleY
        }
        PropertyAction {
            target: ripple
            property: "opacity"
            value: 1
        }
        NumberAnimation {
            target: ripple
            properties: "width,height"
            from: 0
            to: rippleAnim.rippleRadius * 2
            duration: Theme.motion(root.rippleDuration)
            easing.type: Easing.OutCubic
        }
    }
}
