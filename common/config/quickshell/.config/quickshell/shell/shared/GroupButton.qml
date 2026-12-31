import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Expressive grouped button — dots-hyprland GroupButton (D-219). Sits in a
// ButtonGroup / VerticalButtonGroup; bounces in width when pressed and uses
// primary colours when `toggled`.
Button {
    id: root

    property bool toggled: false
    property string buttonText: ""
    property real buttonRadius: Tokens.radiusSmall
    property real buttonRadiusPressed: Tokens.radiusSmall
    property var downAction
    property var releaseAction
    property var altAction
    property var middleClickAction
    property bool bounce: true
    property real baseWidth: contentItem.implicitWidth + horizontalPadding * 2
    property real baseHeight: contentItem.implicitHeight + verticalPadding * 2
    property bool enableImplicitWidthAnimation: true
    property bool enableImplicitHeightAnimation: true
    property real clickedWidth: baseWidth + (isAtSide ? 10 : 20)
    property real clickedHeight: baseHeight
    property var parentGroup: root.parent
    property int indexInParent: parentGroup && parentGroup.children
        ? parentGroup.children.indexOf(root) : -1
    property int clickIndex: parentGroup && parentGroup.clickIndex !== undefined
        ? parentGroup.clickIndex : -1
    property bool isAtSide: indexInParent === 0
        || indexInParent === (parentGroup && parentGroup.childrenCount !== undefined
            ? parentGroup.childrenCount - 1 : -1)

    Layout.fillWidth: clickIndex - 1 <= indexInParent
        && indexInParent <= clickIndex + 1
    Layout.fillHeight: clickIndex - 1 <= indexInParent
        && indexInParent <= clickIndex + 1
    implicitWidth: (root.down && bounce) ? clickedWidth : baseWidth
    implicitHeight: (root.down && bounce) ? clickedHeight : baseHeight

    property color colBackground: "transparent"
    property color colBackgroundHover: Theme.c.colLayer1Hover
    property color colBackgroundActive: Theme.c.colLayer1Active
    property color colBackgroundToggled: Theme.c.colPrimary
    property color colBackgroundToggledHover: Theme.c.colPrimaryHover
    property color colBackgroundToggledActive: Theme.c.colPrimaryActive

    property real radius: root.down ? root.buttonRadiusPressed : root.buttonRadius
    property real leftRadius: root.down ? root.buttonRadiusPressed : root.buttonRadius
    property real rightRadius: root.down ? root.buttonRadiusPressed : root.buttonRadius
    readonly property color color: root.enabled
        ? (root.toggled
            ? (root.down ? colBackgroundToggledActive
                : root.hovered ? colBackgroundToggledHover : colBackgroundToggled)
            : (root.down ? colBackgroundActive
                : root.hovered ? colBackgroundHover : colBackground))
        : colBackground

    hoverEnabled: true
    // Inherit the Basic style Button padding (6 px, horizontal 8 px) like
    // dots-hyprland GroupButton (D-219).

    onDownChanged: {
        if (root.down && root.parent && root.parent.clickIndex !== undefined
            && root.parent.children)
            root.parent.clickIndex = root.parent.children.indexOf(root)
    }

    Behavior on implicitWidth {
        enabled: root.enableImplicitWidthAnimation
        NumberAnimation {
            duration: Theme.motion(Tokens.durationClickBounce)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
        }
    }
    Behavior on implicitHeight {
        enabled: root.enableImplicitHeightAnimation
        NumberAnimation {
            duration: Theme.motion(Tokens.durationClickBounce)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
        }
    }
    Behavior on leftRadius {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }
    Behavior on rightRadius {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }

    property alias mouseArea: buttonMouseArea
    MouseArea {
        id: buttonMouseArea
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onPressed: (event) => {
            if (event.button === Qt.RightButton) {
                if (root.altAction)
                    root.altAction()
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
        }
        onReleased: (event) => {
            root.down = false
            if (event.button !== Qt.LeftButton)
                return
            if (root.releaseAction)
                root.releaseAction()
        }
        onClicked: (event) => {
            if (event.button !== Qt.LeftButton)
                return
            root.click()
        }
        onCanceled: {
            root.down = false
        }
        onPressAndHold: {
            if (root.altAction)
                root.altAction()
            root.down = false
        }
    }

    readonly property bool tabbedTo: root.focus
        && (root.focusReason === Qt.TabFocusReason
            || root.focusReason === Qt.BacktabFocusReason)

    background: Rectangle {
        id: buttonBackground

        topLeftRadius: root.leftRadius
        topRightRadius: root.rightRadius
        bottomLeftRadius: root.leftRadius
        bottomRightRadius: root.rightRadius
        implicitHeight: 50
        color: root.color
        border.width: root.tabbedTo ? 2 : 0
        border.color: Theme.c.colSecondary

        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
    }

    contentItem: StyledText {
        text: root.buttonText
    }
}
