import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Heading above the recent apps and the full list in the launcher (LAUNCH-7).
StyledText {
    Layout.leftMargin: Tokens.launcherItemHorizontalMargin + Tokens.launcherItemPadH
    Layout.topMargin: Tokens.launcherResultsMargin
    color: Theme.c.colSubtext
    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
}
