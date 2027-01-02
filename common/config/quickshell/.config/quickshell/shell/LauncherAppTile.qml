import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// App icon on a Material shape with its name below (LAUNCH-3, LAUNCH-7, D-354).
// The shape becomes a cookie while the app is selected. `filled` tiles (Shelf)
// also get a surface then; the others (Stage) grow.
RippleButton {
    id: tile

    property var entry: null
    property int position: 0
    property bool selected: false
    property bool running: false
    property bool filled: true
    property real shapeSize: 92
    property real fontSize: Tokens.fontSizeSmallie
    readonly property bool lit: selected || hovered
    readonly property color contentColor: filled && selected
        ? Theme.c.colOnPrimary : Theme.c.colOnSurface

    signal menuRequested(real x, real y)

    implicitHeight: content.implicitHeight + Tokens.launcherTilePad * 2
    padding: 0
    focusPolicy: Qt.NoFocus
    buttonRadius: Tokens.radiusLarge
    colBackground: filled && selected ? Theme.c.colPrimary
        : Tokens.withAlpha(Theme.c.colPrimary, 0)
    colBackgroundHover: !filled ? Tokens.withAlpha(Theme.c.colPrimary, 0)
        : selected ? Theme.c.colPrimaryHover : Tokens.withAlpha(Theme.c.colPrimary, 0.08)
    colRipple: Tokens.withAlpha(Theme.c.colPrimaryContainer, 0.5)
    altAction: (event) => menuRequested(event.x, event.y)

    contentItem: Item {
        Column {
            id: content
            y: Tokens.launcherTilePad
            width: parent.width
            spacing: Tokens.launcherTileGap

            LauncherShape {
                id: shape
                anchors.horizontalCenter: parent.horizontalCenter
                size: tile.shapeSize
                shape: shapes[tile.position % shapes.length]
                active: tile.lit
                scale: tile.filled || tile.selected ? 1 : 0.84
                // App icons disappear on a strong colour, so a selected app in
                // the light theme gets a white shape.
                color: tile.selected
                    ? (Theme.isDark ? Theme.c.colPrimaryContainer : Theme.c.colSurfaceContainerLowest)
                    : tile.position % 2 ? Theme.c.colTertiaryContainer : Theme.c.colSecondaryContainer

                Behavior on scale {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationDefaultSpatial)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.curveExpressiveDefaultSpatial
                    }
                }

                LauncherAppIcon {
                    anchors.centerIn: parent
                    size: Math.round(tile.shapeSize * 0.46)
                    icon: String(tile.entry?.iconName || "")
                    symbol: String(tile.entry?.symbol || "apps")
                    color: Theme.c.colOnSurface
                }
            }
            // Always two lines tall, so the tiles of a row line up.
            Item {
                width: parent.width
                height: Math.ceil(metrics.lineSpacing * 2) + 4

                Rectangle {
                    id: dot
                    visible: tile.running
                    x: (parent.width - label.contentWidth) / 2 - width - 5
                    y: (metrics.height - height) / 2
                    width: 6
                    height: 6
                    radius: 3
                    color: tile.filled && tile.selected ? Theme.c.colOnPrimary : Theme.c.colPrimary
                }
                StyledText {
                    id: label
                    anchors.fill: parent
                    anchors.leftMargin: tile.running ? 13 : 4
                    anchors.rightMargin: tile.running ? 13 : 4
                    text: String(tile.entry?.name || "")
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignTop
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fs(tile.fontSize)
                    font.variableAxes: ({
                        "wght": tile.selected ? Tokens.weightStrong : Tokens.weightMedium,
                        "wdth": 100
                    })
                    color: tile.contentColor
                }
                FontMetrics {
                    id: metrics
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(tile.fontSize)
                }
            }
        }
    }
}
