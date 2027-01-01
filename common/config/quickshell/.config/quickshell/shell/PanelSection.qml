import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Labelled group of joined PanelRow items (D-340). `trailing` holds a control
// at the end of the label.
Column {
    id: root

    property string title: ""
    property alias trailing: trailingSlot.data
    default property alias rows: rowsColumn.data

    width: parent ? parent.width : 0
    spacing: Tokens.settingsGroupGap

    // The label is the top of the group, not text on layer 0 (see PanelBody).
    Rectangle {
        width: parent.width
        height: Math.max(Tokens.panelSectionLabelHeight, trailingSlot.height)
        topLeftRadius: Tokens.settingsGroupRadius
        topRightRadius: Tokens.settingsGroupRadius
        bottomLeftRadius: Tokens.settingsGroupInnerRadius
        bottomRightRadius: Tokens.settingsGroupInnerRadius
        color: Theme.c.colLayer3Base

        StyledText {
            anchors.left: parent.left
            anchors.leftMargin: Tokens.gapLarge
            anchors.right: trailingSlot.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.title
            elide: Text.ElideRight
            color: Theme.c.colPrimary
            font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
        }
        Row {
            id: trailingSlot
            anchors.right: parent.right
            anchors.rightMargin: Tokens.panelRowPadX
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    Column {
        id: rowsColumn
        width: parent.width
        spacing: Tokens.settingsGroupGap
    }
}
