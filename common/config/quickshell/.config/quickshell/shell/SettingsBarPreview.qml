import QtQuick
import Qt5Compat.GraphicalEffects
import "shared"
import "shared/Tokens.js" as Tokens

// Small screen that shows the bar position, style, groups and screen corners
// as they are set (D-316).
Rectangle {
    id: root

    readonly property string position: ShellState.barPosition
    readonly property bool vertical: Tokens.barIsVertical(position)
    readonly property bool floating: ShellState.barStyle === Tokens.barStyleFloat
    readonly property bool hug: ShellState.barStyle === Tokens.barStyleHug
    readonly property bool autoHide: ShellSettings.barAutoHide
    readonly property int screenRadius: ShellSettings.fakeScreenRounding === 0 ? 0 : 14
    readonly property int barSize: 20
    // Space the bar takes from the wallpaper.
    readonly property int reserved: floating || autoHide ? 0 : barSize
    readonly property int barInset: floating ? 5 : 0
    readonly property int innerRadius: hug && !autoHide ? 12 : 0

    width: parent ? parent.width : 0
    height: 196
    radius: Tokens.settingsHeroRadius
    color: Theme.c.colSettingsRow

    Rectangle {
        anchors.centerIn: parent
        width: 280
        height: 168
        radius: root.screenRadius + 4
        color: Theme.c.colOutlineVariant

        Rectangle {
            id: screen
            anchors.fill: parent
            anchors.margins: 4
            radius: root.screenRadius
            color: Theme.c.colLayer0Base

            Item {
                id: wallpaper
                x: root.position === Tokens.barPositionLeft ? root.reserved : 0
                y: root.position === Tokens.barPositionTop ? root.reserved : 0
                width: parent.width - (root.vertical ? root.reserved : 0)
                height: parent.height - (root.vertical ? 0 : root.reserved)

                Image {
                    anchors.fill: parent
                    source: ShellSettings.wallpaper !== ""
                        ? encodeURI("file://" + ShellSettings.wallpaper) : ""
                    sourceSize.width: 560
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: wallpaper.width
                        height: wallpaper.height
                        topLeftRadius: root.cornerRadius(Tokens.barPositionTop, Tokens.barPositionLeft)
                        topRightRadius: root.cornerRadius(Tokens.barPositionTop, Tokens.barPositionRight)
                        bottomLeftRadius: root.cornerRadius(Tokens.barPositionBottom, Tokens.barPositionLeft)
                        bottomRightRadius: root.cornerRadius(Tokens.barPositionBottom, Tokens.barPositionRight)
                    }
                }
            }

            Rectangle {
                x: root.position === Tokens.barPositionRight
                    ? parent.width - width - root.barInset : root.barInset
                y: root.position === Tokens.barPositionBottom
                    ? parent.height - height - root.barInset : root.barInset
                width: root.vertical ? root.barSize : parent.width - 2 * root.barInset
                height: root.vertical ? parent.height - 2 * root.barInset : root.barSize
                radius: root.floating ? 9 : (root.autoHide ? 0 : root.screenRadius)
                color: Theme.c.colLayer0Base
                opacity: root.autoHide ? 0.45 : 1

                // Workspaces, clock and status.
                BarGroup {
                    place: 0
                    Mark { length: 14; color: Theme.c.colPrimary }
                    Mark { length: 5 }
                    Mark { length: 5 }
                }
                BarGroup {
                    place: 1
                    Mark { length: 22; color: Theme.c.colOnSurfaceVariant }
                }
                BarGroup {
                    place: 2
                    Mark { length: 5; color: Theme.c.colOnSurfaceVariant }
                    Mark { length: 5; color: Theme.c.colOnSurfaceVariant }
                    Mark { length: 12; color: Theme.c.colOnSurfaceVariant }
                }
            }
        }
    }

    // Corners beside the bar follow its style, the others the screen.
    function cornerRadius(vertical, horizontal) {
        var atBar = position === vertical || position === horizontal
        return atBar && reserved > 0 ? innerRadius : screenRadius
    }

    component Mark: Rectangle {
        property int length: 5
        width: root.vertical ? 5 : length
        height: root.vertical ? length : 5
        radius: 2.5
        color: Theme.c.colOutline
    }

    component BarGroup: Rectangle {
        id: barGroup
        // 0 start, 1 centre, 2 end of the bar.
        property int place: 0
        default property alias marks: marksGrid.data
        readonly property bool pill: !ShellSettings.barBorderless

        function along(size, total) {
            return place === 0 ? 8 : (place === 1 ? (total - size) / 2 : total - size - 8)
        }

        width: root.vertical ? 14 : marksGrid.width + 12
        height: root.vertical ? marksGrid.height + 12 : 14
        x: root.vertical ? (parent.width - width) / 2 : along(width, parent.width)
        y: root.vertical ? along(height, parent.height) : (parent.height - height) / 2
        radius: 7
        color: pill ? Theme.c.colSettingsField : "transparent"

        Rectangle {
            visible: !barGroup.pill && barGroup.place > 0
            width: root.vertical ? parent.width : 1
            height: root.vertical ? 1 : parent.height
            color: Theme.c.colOutlineVariant
        }
        Grid {
            id: marksGrid
            anchors.centerIn: parent
            columns: root.vertical ? 1 : 3
            spacing: 4
        }
    }
}
