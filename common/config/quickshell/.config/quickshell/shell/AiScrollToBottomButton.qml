import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Floating pill shown over the AI message list while it is scrolled up
// (dots-hyprland sidebarLeft/ScrollToBottomButton.qml, D-215).
Rectangle {
    id: root

    property var target: null

    readonly property bool atEnd: root.target ? root.target.atYEnd : true

    anchors {
        bottom: parent ? parent.bottom : undefined
        horizontalCenter: parent ? parent.horizontalCenter : undefined
        bottomMargin: Tokens.gapMedium
    }
    opacity: atEnd ? 0 : 1
    scale: atEnd ? 0.7 : 1
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationResize)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveStandardDecel
        }
    }

    implicitWidth: content.implicitWidth + Tokens.gapLarge
    implicitHeight: content.implicitHeight + Tokens.gapSmall + 3
    radius: Tokens.radiusVerySmall
    color: mouse.pressed
        ? Theme.c.colSecondaryActive
        : mouse.containsMouse
            ? Theme.c.colSecondaryHover
            : Theme.c.colSecondary

    Ripple {
        id: ripple
        anchors.fill: parent
        radius: root.radius
        color: Theme.c.colSecondaryActive
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: Tokens.gapTiny * 2

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "arrow_downward"
            size: Tokens.fontSizeLarger
            color: Theme.c.colOnSecondary
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Scroll to Bottom"
            color: Theme.c.colOnSecondary
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            textFormat: Text.PlainText
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: (event) => ripple.fire(event.x, event.y)
        onReleased: ripple.release()
        onCanceled: ripple.release()
        onClicked: {
            if (root.target)
                root.target.positionViewAtEnd()
        }
    }
}
