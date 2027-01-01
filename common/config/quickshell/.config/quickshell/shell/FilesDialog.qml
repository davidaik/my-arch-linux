import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Modal dialog frame of the Files window (D-300): scrim, a centred
// surfaceContainerHigh card with a shape badge, title, content column and a
// right-aligned text-button row (the D-182 dialog metrics). `dialogHeight` > 0
// fixes the height for dialogs holding a list.
Rectangle {
    id: root

    property bool shown: false
    property string icon: ""
    property string title: ""
    property real dialogWidth: 440
    property real dialogHeight: 0
    default property alias content: contentColumn.data
    property alias actions: actionRow.data

    signal dismissed()

    anchors.fill: parent
    z: 2600
    color: Theme.c.colScrim50
    opacity: shown ? 1 : 0
    visible: opacity > 0
    enabled: shown

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationExit)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onClicked: root.dismissed()
        onWheel: (wheel) => { wheel.accepted = true }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(root.dialogWidth, parent.width - Tokens.gapHuge * 2)
        height: root.dialogHeight > 0
            ? Math.min(root.dialogHeight, parent.height - Tokens.gapHuge * 2)
            : column.implicitHeight + Tokens.radiusLarge * 2
        radius: Tokens.radiusLarge
        color: Theme.c.colSurfaceContainerHigh
        scale: root.shown ? 1 : 0.92

        Behavior on scale {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: column
            anchors.fill: parent
            anchors.margins: Tokens.radiusLarge
            spacing: Tokens.gapLarge

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.filesCardPadding

                MaterialShapeWrappedMaterialSymbol {
                    visible: root.icon !== ""
                    shape: MaterialShape.Shape.Cookie9Sided
                    text: root.icon
                    iconSize: Tokens.iconSizeLarge
                    padding: Tokens.gapMedium
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.title
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    color: Theme.c.colOnSurface
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
                    font.variableAxes: ({ "wght": Tokens.weightTitle })
                }
            }

            ColumnLayout {
                id: contentColumn
                Layout.fillWidth: true
                Layout.fillHeight: root.dialogHeight > 0
                spacing: Tokens.gapMedium
            }

            RowLayout {
                id: actionRow
                Layout.fillWidth: false
                Layout.alignment: Qt.AlignRight
                spacing: Tokens.gapSmall
            }
        }
    }
}
