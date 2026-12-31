import QtQuick
import "Tokens.js" as Tokens

// Dialog body paragraph — dots-hyprland WindowDialogParagraph (D-182, D-219).
StyledText {
    text: "Some body content"
    color: Theme.c.colOnSurfaceVariant
    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
    wrapMode: Text.Wrap
}
