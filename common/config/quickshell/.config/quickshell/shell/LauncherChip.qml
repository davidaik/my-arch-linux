import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Mode or category button of the launcher (LAUNCH-11, LAUNCH-12): fully round
// while selected. Without a label it is a round icon button.
MorphButton {
    id: chip

    property string icon: ""
    property string label: ""
    property bool selected: false
    property bool outlined: false
    property real iconSize: 20
    property real fontSize: Tokens.fontSizeSmall
    property real padding: 14
    // Extra width that a row with room to spare gives to each button.
    property real extraWidth: 0
    property real outerLeft: Tokens.radiusSmall
    property real outerRight: Tokens.radiusSmall
    property color restColor: Theme.c.colSecondaryContainer
    property color restContentColor: Theme.c.colOnSecondaryContainer
    property color selectedColor: Theme.c.colPrimary
    property color selectedContentColor: Theme.c.colOnPrimary
    readonly property real naturalWidth: label === "" ? height
        : content.implicitWidth + 2 * padding

    implicitHeight: 44
    implicitWidth: naturalWidth + extraWidth
    leftRadius: selected ? height / 2 : outerLeft
    rightRadius: selected ? height / 2 : outerRight
    color: selected ? selectedColor : restColor
    contentColor: selected ? selectedContentColor : restContentColor
    border.width: outlined && !selected ? 1 : 0
    border.color: Theme.c.colOutlineVariant
    Accessible.role: Accessible.Button
    Accessible.name: label

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 8

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: chip.icon
            size: chip.iconSize
            fill: chip.selected ? 1 : 0
            color: chip.contentColor
        }
        StyledText {
            visible: chip.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: chip.label
            color: chip.contentColor
            font.pixelSize: Theme.fs(chip.fontSize)
            font.variableAxes: ({ "wght": Tokens.weightEmphasized, "wdth": 100 })
        }
    }
}
