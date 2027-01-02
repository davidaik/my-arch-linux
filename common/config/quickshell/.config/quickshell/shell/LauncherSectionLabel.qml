import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Heading in the launcher (LAUNCH-7, D-354).
StyledText {
    leftPadding: Tokens.launcherItemPadH
    color: Theme.c.colPrimary
    font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
    font.variableAxes: ({ "wght": Tokens.weightEmphasized, "wdth": 100 })
}
