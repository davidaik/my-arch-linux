import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Empty state of the Wi-Fi and Bluetooth panels (D-340): turned off, no adapter
// or nothing found yet.
Rectangle {
    id: root

    property string icon: ""
    property string title: ""
    property string text: ""
    property bool busy: false

    width: parent ? parent.width : 0
    implicitHeight: content.implicitHeight
    radius: Tokens.settingsGroupRadius
    color: Theme.c.colLayer3Base

    Column {
        id: content
        width: parent.width
        topPadding: Tokens.panelEmptyPad
        bottomPadding: Tokens.panelEmptyPad
        spacing: Tokens.gapSmall

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: shape.width
            height: shape.height + Tokens.gapMedium

            MaterialShapeWrappedMaterialSymbol {
                id: shape
                opacity: root.busy ? 0 : 1
                text: root.icon
                iconSize: Tokens.panelEmptyIconSize
                padding: Tokens.gapLarge
                shape: MaterialShape.Shape.Cookie12Sided
            }
            PanelSpinner {
                visible: root.busy
                implicitSize: shape.width
            }
        }
        StyledText {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: root.title
            color: Theme.c.colOnSurface
            font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
            font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
        }
        StyledText {
            x: Tokens.panelEmptyPad
            width: parent.width - Tokens.panelEmptyPad * 2
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: root.text
            color: Theme.c.colOnSurfaceVariant
        }
    }
}
