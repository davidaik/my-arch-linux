import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Material 3 Expressive dialog button (D-335; was the dots DialogButton of
// D-182). `variant`: "text", "tonal" (Cancel of a confirm dialog) or "filled"
// (the action); `danger` gives the filled button the error colours, only for
// actions that lose data. Round at rest, 10 px corners while pressed, and a
// ring while it has the keyboard focus. Enter and Space activate it.
RippleButton {
    id: root

    property string variant: "text"
    property bool danger: false
    readonly property bool filled: variant === "filled"
    readonly property bool tonal: variant === "tonal"
    // In the button row of a confirm dialog.
    readonly property bool stretch: parent !== null && parent.stretchButtons === true

    readonly property color colFill: danger ? Theme.c.colError : Theme.c.colPrimary
    readonly property color colLabel: filled
        ? (danger ? Theme.c.colOnError : Theme.c.colOnPrimary)
        : tonal ? Theme.c.colOnSecondaryContainer
        : danger ? Theme.c.colError : Theme.c.colPrimary

    implicitHeight: stretch ? Tokens.dialogConfirmButtonHeight : Tokens.dialogButtonHeight
    implicitWidth: buttonTextWidget.implicitWidth + Tokens.dialogButtonPad * 2
    Layout.fillWidth: stretch
    Layout.preferredWidth: stretch ? 1 : -1
    buttonRadius: height / 2
    buttonRadiusPressed: Tokens.controlRadiusPressed

    colBackground: filled ? colFill
        : tonal ? Theme.c.colSecondaryContainer
        : Tokens.withAlpha(Theme.c.colLayer3, 0)
    colBackgroundHover: filled ? Tokens.mix(colFill, colLabel, 0.90)
        : tonal ? Theme.c.colSecondaryContainerHover : Theme.c.colLayer3Hover
    colRipple: filled ? Tokens.mix(colFill, colLabel, 0.80)
        : tonal ? Theme.c.colSecondaryContainerActive : Theme.c.colLayer3Active

    Behavior on buttonEffectiveRadius {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationFastSpatial)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveFastSpatial
        }
    }

    Keys.onReturnPressed: root.click()
    Keys.onEnterPressed: root.click()

    Rectangle {
        visible: root.activeFocus
        anchors.fill: parent
        anchors.margins: -(Tokens.dialogFocusGap + Tokens.dialogFocusRing)
        radius: root.buttonEffectiveRadius + Tokens.dialogFocusGap + Tokens.dialogFocusRing
        color: "transparent"
        border.width: Tokens.dialogFocusRing
        border.color: Theme.c.colOnSurface
    }

    contentItem: StyledText {
        id: buttonTextWidget
        anchors.fill: parent
        anchors.leftMargin: Tokens.dialogButtonPad
        anchors.rightMargin: Tokens.dialogButtonPad
        text: root.buttonText
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
        font.variableAxes: ({ "wght": Tokens.weightEmphasized, "wdth": 100 })
        color: root.colLabel

        Behavior on color {
            ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }
    }
}
