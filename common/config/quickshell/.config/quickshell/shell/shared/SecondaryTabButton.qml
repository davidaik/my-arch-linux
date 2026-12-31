import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Material 3 secondary tab button — dots-hyprland SecondaryTabButton (D-219).
TabButton {
    id: root

    property string buttonText: ""
    property string buttonIcon: ""
    property int rippleDuration: Tokens.durationRipple

    property color colBackground: Tokens.withAlpha(Theme.c.colSurfaceContainer, 0)
    property color colBackgroundHover: Tokens.withAlpha(
        Theme.c.colOnSurface, root.checked ? 1 : 0.05)
    property color colRipple: Tokens.withAlpha(Theme.c.colOnSurface, 0.05)

    padding: 0
    hoverEnabled: true

    PointingHandInteraction {}

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton

        onPressed: (event) => {
            root.click()
            tabRipple.fire(event.x, event.y)
        }
        onReleased: tabRipple.release()
        onCanceled: tabRipple.release()
    }

    background: Rectangle {
        id: buttonBackground
        anchors {
            fill: parent
            margins: 3
        }
        radius: Tokens.radiusNormal
        implicitHeight: 42
        color: root.hovered ? root.colBackgroundHover : root.colBackground
        clip: true

        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }

        Ripple {
            id: tabRipple
            anchors.fill: parent
            radius: buttonBackground.radius
            color: root.colRipple
            rippleDuration: root.rippleDuration
        }
    }

    contentItem: Item {
        anchors.centerIn: buttonBackground
        RowLayout {
            anchors.centerIn: parent
            spacing: 0

            Loader {
                active: root.buttonIcon && root.buttonIcon.length > 0
                // dots keeps this margin unconditionally (D-219).
                Layout.rightMargin: 5
                sourceComponent: MaterialSymbol {
                    text: root.buttonIcon
                    iconSize: Tokens.fontSizeHuge
                    fill: root.checked ? 1 : 0
                    color: root.checked ? Theme.c.colPrimary
                        : Theme.c.colOnLayer1
                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.motion(Tokens.durationEffects)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.curveExpressiveEffects
                        }
                    }
                }
            }
            StyledText {
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                color: root.checked ? Theme.c.colPrimary
                    : Theme.c.colOnLayer1
                text: root.buttonText
                Behavior on color {
                    ColorAnimation {
                        duration: Theme.motion(Tokens.durationEffects)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.curveExpressiveEffects
                    }
                }
            }
        }
    }
}
