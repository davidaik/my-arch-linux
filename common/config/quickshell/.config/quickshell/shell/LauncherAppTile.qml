import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// App icon with its name below, for the recent apps and the grid of the
// launcher (LAUNCH-3, LAUNCH-7, D-351).
RippleButton {
    id: tile

    property var entry: null
    property bool selected: false
    property bool running: false

    signal menuRequested(real x, real y)

    implicitHeight: content.implicitHeight + Tokens.launcherTilePad * 2
    padding: 0
    focusPolicy: Qt.NoFocus
    buttonRadius: Tokens.radiusNormal
    colBackground: selected ? Theme.c.colPrimaryContainer
        : Tokens.withAlpha(Theme.c.colPrimaryContainer, 0)
    colBackgroundHover: Theme.c.colPrimaryContainer
    colRipple: Theme.c.colPrimaryContainerActive
    altAction: (event) => menuRequested(event.x, event.y)

    contentItem: Item {
        Column {
            id: content
            y: Tokens.launcherTilePad
            width: parent.width
            spacing: Tokens.launcherTileGap

            LauncherAppIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                size: Tokens.launcherTileIconSize
                icon: String(tile.entry?.iconName || "")
                running: tile.running
                color: label.color
            }
            // Always two lines tall, so the tiles of a row line up.
            StyledText {
                id: label
                width: parent.width - 2 * Tokens.gapTiny
                height: Math.ceil(metrics.height * 2)
                anchors.horizontalCenter: parent.horizontalCenter
                text: String(tile.entry?.name || "")
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignTop
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                color: tile.selected || tile.hovered
                    ? Theme.c.colOnPrimaryContainer : Theme.c.m3onSurface

                FontMetrics {
                    id: metrics
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                }
            }
        }
    }
}
