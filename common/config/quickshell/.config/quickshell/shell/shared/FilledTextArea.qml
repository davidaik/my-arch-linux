import QtQuick
import QtQuick.Controls
import "Tokens.js" as Tokens

// Dots-hyprland Material 3 filled text area (dots MaterialTextArea, D-201):
// surface fill with 4 px top corners and a 1 px underline that turns primary
// on focus and outline on hover; 15 px main font, 16 px side padding, and the
// dots 56 px field height (MaterialTextArea background implicitHeight 56).
TextArea {
    id: root

    property real fieldHeight: Tokens.settingsTextFieldHeight

    renderType: Text.QtRendering
    color: Theme.c.colOnSurface
    selectionColor: Theme.c.colSecondaryContainer
    selectedTextColor: Theme.c.colOnSecondaryContainer
    placeholderTextColor: Theme.c.colSubtext
    wrapMode: TextEdit.Wrap
    leftPadding: Tokens.gapLarge
    rightPadding: Tokens.gapLarge
    topPadding: Tokens.gapMedium
    bottomPadding: Tokens.gapMedium
    font.family: Tokens.fontMain
    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
    font.weight: Tokens.weightBody
    selectByMouse: true

    background: Rectangle {
        implicitHeight: root.fieldHeight
        color: Theme.c.colSurface
        topLeftRadius: Tokens.settingsTextFieldRadius
        topRightRadius: Tokens.settingsTextFieldRadius
        bottomLeftRadius: 0
        bottomRightRadius: 0
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: Tokens.borderWidth
            color: root.activeFocus ? Theme.c.colPrimary
                : (root.hovered ? Theme.c.colOutline : Theme.c.colOutlineVariant)
            Behavior on color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }
        }
    }
}
