import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Collapsible reasoning block (<think>…</think>), collapsed by default
// (dots-hyprland aiChat/MessageThinkBlock.qml, D-215).
ColumnLayout {
    id: root

    property string segmentContent: ""
    property var messageData: {}
    property bool completed: false
    property bool collapsed: true
    property bool renderMarkdown: true
    property bool enableMouseSelection: false
    property bool editing: false

    readonly property bool largeBlock: root.segmentContent.length > 120

    Layout.fillWidth: true
    spacing: Tokens.gapTiny

    Rectangle { // Header
        Layout.fillWidth: true
        radius: Tokens.radiusSmall
        color: Theme.c.colSurfaceContainerHighest
        implicitHeight: headerRow.implicitHeight + Tokens.gapSmall * 2

        MouseArea {
            anchors.fill: parent
            enabled: root.completed
            cursorShape: root.completed
                ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.collapsed = !root.collapsed
        }

        RowLayout {
            id: headerRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Tokens.gapMedium
            anchors.rightMargin: Tokens.gapMedium
            spacing: Tokens.gapMedium

            Icon {
                name: "linked_services"
                size: Tokens.fontSizeNormal
                color: Theme.c.colOnLayer1
            }
            Text {
                Layout.fillWidth: true
                text: root.completed ? "Thought" : "Thinking..."
                color: Theme.c.colOnLayer1
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                textFormat: Text.PlainText
            }
            Rectangle { // Expand button (dots RippleButton)
                visible: root.completed
                implicitWidth: 22
                implicitHeight: 22
                radius: Tokens.radiusFull
                color: expandMouse.pressed
                    ? Theme.c.colLayer2Active
                    : expandMouse.containsMouse
                        ? Theme.c.colLayer2Hover : "transparent"
                Behavior on color {
                    ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                }

                Icon {
                    anchors.centerIn: parent
                    name: "keyboard_arrow_down"
                    size: Tokens.fontSizeNormal
                    color: Theme.c.colOnLayer2
                    rotation: root.collapsed ? 0 : 180
                    Behavior on rotation {
                        NumberAnimation {
                            duration: Theme.motion(Tokens.durationEffects)
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                MouseArea {
                    id: expandMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.collapsed = !root.collapsed
                }
            }
        }
    }

    Item { // Collapsible content with height/opacity animation
        Layout.fillWidth: true
        clip: true
        visible: implicitHeight > 0
        implicitHeight: root.collapsed
            ? 0 : contentBackground.implicitHeight + Tokens.gapTiny

        Behavior on implicitHeight {
            NumberAnimation {
                duration: Theme.motion(root.largeBlock
                    ? Tokens.durationEnter : Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.largeBlock
                    ? Tokens.curveEmphasizedDecel : Tokens.curveExpressiveEffects
            }
        }

        Rectangle {
            id: contentBackground
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            opacity: root.collapsed ? 0 : 1
            implicitHeight: textBlock.implicitHeight + Tokens.gapSmall * 2
            radius: Tokens.radiusSmall
            color: Theme.c.colLayer2

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.motion(root.largeBlock
                        ? Tokens.durationEnter : Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: root.largeBlock
                        ? Tokens.curveEmphasizedDecel : Tokens.curveExpressiveEffects
                }
            }

            AiMessageTextBlock {
                id: textBlock
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: Tokens.gapSmall
                }
                segmentContent: root.segmentContent
                renderMarkdown: root.renderMarkdown
                enableMouseSelection: root.enableMouseSelection
                messageData: root.messageData
                editing: root.editing
            }
        }
    }
}
