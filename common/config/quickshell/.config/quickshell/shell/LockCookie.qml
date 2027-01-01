import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Cookie window lock screen design (D-336): the wallpaper shows only through a
// large Material cookie that holds the clock; the rest is a plain surface, so the
// text beside it never lies on a picture. The cookie turns by one lobe every
// minute. On an upright screen the controls are below it.
Rectangle {
    id: root

    required property var surface
    readonly property bool upright: width < height
    readonly property real unit: upright ? Math.min(width / 1080, height / 1920)
        : Math.min(width / 1920, height / 1080)
    readonly property real controlUnit: Math.max(0.7, unit)
    readonly property bool entered: surface.entered
    readonly property int lobes: 12
    readonly property real gap: 96 * unit

    // Opaque on purpose: nothing of the locked desktop may show through.
    color: Theme.c.colLayer0Base

    // --- Cookie -----------------------------------------------------------------

    Item {
        id: cookie
        width: Math.round(960 * root.unit)
        height: width
        x: root.upright ? (root.width - width) / 2 : 72 * root.unit
        y: root.upright ? root.gap : (root.height - height) / 2
        scale: root.entered ? 1 : 0.8
        opacity: root.entered ? 1 : 0

        Behavior on scale {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationSlowSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveSlowSpatial
            }
        }
        Behavior on opacity {
            NumberAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }

        LockBackdrop {
            id: backdrop
            anchors.fill: parent
            visible: false
            layer.enabled: true
            surface: root.surface
            fillColor: Theme.c.colPrimaryContainer
        }
        Item {
            id: cookieMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            layer.smooth: true

            SineCookie {
                id: shape
                property int turn: 0

                anchors.centerIn: parent
                implicitSize: cookie.width
                amplitude: cookie.width / 44
                sides: root.lobes
                color: "white"
                rotation: turn * 360 / root.lobes + (root.entered ? 0 : -60)

                Behavior on rotation {
                    NumberAnimation {
                        duration: Theme.motion(2 * Tokens.durationSlowSpatial)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.curveExpressiveSlowSpatial
                    }
                }
                Connections {
                    target: root.surface
                    function onMinutesChanged() { shape.turn++ }
                }
            }
        }
        MaskMultiEffect {
            anchors.fill: parent
            source: backdrop
            maskSource: cookieMask
        }

        Column {
            id: clock
            readonly property real size: cookie.width * 0.415
            // Height of the digits without the empty space of the font.
            readonly property real digitHeight: -metrics.tightBoundingRect.y * size / 100

            anchors.centerIn: parent
            spacing: size * 0.1

            Digits {
                text: root.surface.hours
                color: backdrop.pictureText
            }
            Digits {
                text: root.surface.minutes
                color: backdrop.pictureTextPlain
            }
        }
        StyledText {
            visible: text !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: clock.y + clock.height + cookie.width * 0.02
            text: root.surface.timePeriod
            color: backdrop.pictureTextPlain
            font.family: Tokens.fontNumbers
            font.pixelSize: cookie.width * 0.06
            font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
        }
        TextMetrics {
            id: metrics
            text: "0"
            font: Qt.font({ family: Tokens.fontNumbers, pixelSize: 100,
                variableAxes: clockAxes.value })
        }
        QtObject {
            id: clockAxes
            readonly property var value: ({ "wght": 720, "wdth": 118, "ROND": 100 })
        }
    }

    component Digits: Item {
        id: digits
        property alias text: label.text
        property alias color: label.color

        anchors.horizontalCenter: parent.horizontalCenter
        width: label.implicitWidth
        height: clock.digitHeight

        Text {
            id: label
            y: digits.height - baselineOffset
            renderType: Text.QtRendering
            renderTypeQuality: Text.VeryHighRenderTypeQuality
            textFormat: Text.PlainText
            font.family: Tokens.fontNumbers
            font.pixelSize: clock.size
            font.variableAxes: clockAxes.value
            font.features: ({ "tnum": 1 })
            font.letterSpacing: -0.02 * clock.size
        }
    }

    // --- Date, password and power -----------------------------------------------

    Item {
        id: panel
        x: root.upright ? root.gap : cookie.x + cookie.width + root.gap
        y: root.upright ? cookie.y + cookie.height + root.gap : root.gap
        width: root.width - x - root.gap
        height: root.height - y - root.gap
        opacity: root.entered ? 1 : 0
        transform: Translate {
            x: root.entered ? 0 : 60 * root.unit

            Behavior on x {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationDefaultSpatial)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
                }
            }
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }

        LockStatus {
            anchors.right: parent.right
            surface: root.surface
            withUser: false
            fontSize: Theme.fs(22 * root.controlUnit)
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            spacing: 40 * root.unit

            Column {
                width: parent.width
                spacing: 10 * root.unit

                StyledText {
                    visible: ShellSettings.lockShowDate
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: root.surface.dateText
                    color: Theme.c.colOnLayer0
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(64 * root.controlUnit)
                    font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                }
                StyledText {
                    visible: root.surface.showUser
                    width: parent.width
                    elide: Text.ElideRight
                    text: "Locked by " + root.surface.context.username
                    color: Theme.c.colOnSurfaceVariant
                    font.pixelSize: Theme.fs(26 * root.controlUnit)
                }
            }
            LockPasswordBar {
                width: parent.width
                surface: root.surface
                barHeight: 144 * root.controlUnit
                barRadius: height / 3
                dotSize: 60 * root.controlUnit
                buttonWidth: barHeight - 2 * pad
            }
        }

        LockCapsHint {
            anchors.right: parent.right
            anchors.verticalCenter: power.verticalCenter
            surface: root.surface
            fontSize: Theme.fs(20 * root.controlUnit)
        }
        LockPowerButtons {
            id: power
            anchors.bottom: parent.bottom
            visible: ShellSettings.lockShowPower
            surface: root.surface
            buttonWidth: 112 * root.controlUnit
            buttonHeight: 76 * root.controlUnit
        }
    }
}
