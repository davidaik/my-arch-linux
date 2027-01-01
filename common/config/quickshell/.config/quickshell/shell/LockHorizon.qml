import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Horizon lock screen design (D-336): a clock almost as wide as the screen over
// the sharp wallpaper, with the date at the bottom left and the password and
// power buttons at the bottom right. In a narrow screen the two stack.
Item {
    id: root

    required property var surface
    // Sizes are for 1920 × 1080 and follow the screen; buttons stay touchable.
    readonly property real unit: Math.min(width / 1920, height / 1080)
    readonly property real controlUnit: Math.max(0.7, unit)
    readonly property real margin: 72 * Math.min(unit, width / 1920)
    readonly property bool narrow: width < 1560 * controlUnit
    readonly property bool entered: surface.entered

    LockBackdrop {
        id: backdrop
        anchors.fill: parent
        surface: root.surface
    }

    // Ground under the date, for pictures that are uneven at the bottom.
    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: parent.height * 0.4
        gradient: Gradient {
            GradientStop { position: 0; color: Tokens.withAlpha(backdrop.scrimColor, 0) }
            GradientStop { position: 1; color: Tokens.withAlpha(backdrop.scrimColor, 0.55) }
        }
    }

    // --- Clock ----------------------------------------------------------------

    // Measured with zeros at 100 px, so the size does not change every minute.
    TextMetrics {
        id: digitMetrics
        text: root.surface.timeDigits.replace(/\d/g, "0")
        font: digits.metricsFont
    }
    TextMetrics {
        id: periodMetrics
        text: root.surface.timePeriod
        font: digits.metricsFont
    }

    Item {
        id: clock
        readonly property real periodScale: 0.24
        readonly property real unitWidth: digitMetrics.advanceWidth
            + (periodMetrics.text === "" ? 0 : periodMetrics.advanceWidth * periodScale + 6)
        readonly property real size: Math.min((root.width - 2 * root.margin) / unitWidth * 100,
            root.height * 0.58)
        // Height of the digits without the empty space of the font.
        readonly property real digitHeight: -digitMetrics.tightBoundingRect.y * size / 100

        x: (root.width - width) / 2
        y: root.height * 0.1
        width: unitWidth * size / 100
        height: digitHeight
        opacity: root.entered ? 1 : 0
        scale: root.entered ? 1 : 0.92

        Behavior on opacity {
            NumberAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
        Behavior on scale { Spring { duration: Theme.motion(Tokens.durationSlowSpatial) } }

        Text {
            id: digits
            readonly property var axes: ({ "wght": 640, "wdth": 112, "ROND": 100 })
            readonly property font metricsFont: Qt.font({
                family: Tokens.fontNumbers, pixelSize: 100, variableAxes: axes,
                features: { "tnum": 1 }, letterSpacing: -4
            })
            y: clock.digitHeight - baselineOffset
            text: root.surface.timeDigits
            color: backdrop.pictureText
            renderType: Text.QtRendering
            renderTypeQuality: Text.VeryHighRenderTypeQuality
            textFormat: Text.PlainText
            font.family: Tokens.fontNumbers
            font.pixelSize: clock.size
            font.variableAxes: axes
            font.features: ({ "tnum": 1 })
            font.letterSpacing: -0.04 * clock.size
        }
        Text {
            anchors.right: parent.right
            y: clock.digitHeight - baselineOffset
            text: root.surface.timePeriod
            color: backdrop.pictureText
            renderType: Text.QtRendering
            renderTypeQuality: Text.VeryHighRenderTypeQuality
            textFormat: Text.PlainText
            font.family: Tokens.fontNumbers
            font.pixelSize: clock.size * clock.periodScale
            font.variableAxes: digits.axes
        }
    }

    // --- Date and status --------------------------------------------------------

    Column {
        id: dateColumn
        x: root.margin
        y: root.narrow ? controls.y - height - 32 * root.controlUnit
            : root.height - height - 64 * root.unit
        spacing: 14 * root.unit
        opacity: root.entered ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.motion(Tokens.durationSlowSpatial) }
        }

        StyledText {
            visible: ShellSettings.lockShowDate
            width: root.width - 2 * root.margin
            text: root.surface.dateText
            color: backdrop.pictureTextPlain
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Tokens.fontSizeHuge
            font.family: Tokens.fontTitle
            font.pixelSize: Theme.fs(60 * root.controlUnit)
            font.variableAxes: Tokens.roundedAxes(Tokens.weightTitle)
        }
        LockStatus {
            surface: root.surface
            color: backdrop.pictureTextPlain
            errorColor: backdrop.pictureTextError
            fontSize: Theme.fs(22 * root.controlUnit)
        }
    }

    // --- Password and power -------------------------------------------------

    Column {
        id: controls
        anchors {
            right: parent.right
            rightMargin: root.margin
            bottom: parent.bottom
            bottomMargin: 64 * root.unit + (root.entered ? 0 : -40 * root.unit)
        }
        spacing: 14 * root.controlUnit
        opacity: root.entered ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
        Behavior on anchors.bottomMargin {
            Spring { duration: Theme.motion(Tokens.durationDefaultSpatial) }
        }

        LockCapsHint {
            surface: root.surface
            anchors.right: parent.right
            fontSize: Theme.fs(18 * root.controlUnit)
        }
        Row {
            spacing: 12 * root.controlUnit

            LockPasswordBar {
                surface: root.surface
                barHeight: 88 * root.controlUnit
                width: Math.min(500 * root.controlUnit, root.width - 2 * root.margin
                    - (power.visible ? power.width + parent.spacing : 0))
            }
            LockPowerButtons {
                id: power
                visible: ShellSettings.lockShowPower
                surface: root.surface
                buttonWidth: 76 * root.controlUnit
                buttonHeight: 88 * root.controlUnit
            }
        }
    }

    component Spring: NumberAnimation {
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
    }
}
