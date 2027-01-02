import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// App in the lists of the launcher (LAUNCH-3, D-354): a joined row in Shelf, a
// pill as wide as its name in Stage.
MorphButton {
    id: row

    property var entry: null
    property bool selected: false
    property bool running: false
    property real iconSize: 32
    property real fontSize: Tokens.fontSizeNormal
    property var corners: [height / 2, height / 2, height / 2, height / 2]
    readonly property real naturalWidth: 14 + iconSize + 12 + label.implicitWidth
        + (running ? 16 : 0) + 20

    signal menuRequested(real x, real y)

    implicitHeight: 54
    topLeftRadius: corner(0)
    topRightRadius: corner(1)
    bottomRightRadius: corner(2)
    bottomLeftRadius: corner(3)
    color: selected ? Theme.c.colPrimary : Theme.c.colSettingsRow
    contentColor: selected ? Theme.c.colOnPrimary : Theme.c.colOnSurface
    onAltClicked: menuRequested(width / 2, height / 2)
    Accessible.role: Accessible.Button
    Accessible.name: label.text

    function corner(i) {
        return selected || pressed ? Math.min(height / 2, Tokens.radiusLarge + 4) : corners[i]
    }

    LauncherAppIcon {
        id: icon
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        size: row.iconSize
        icon: String(row.entry?.iconName || "")
        symbol: String(row.entry?.symbol || "apps")
        color: row.contentColor
    }
    StyledText {
        id: label
        anchors {
            left: icon.right
            leftMargin: 12
            right: parent.right
            rightMargin: row.running ? 34 : 18
            verticalCenter: parent.verticalCenter
        }
        text: String(row.entry?.name || "")
        elide: Text.ElideRight
        color: row.contentColor
        font.pixelSize: Theme.fs(row.fontSize)
        font.variableAxes: ({ "wght": Tokens.weightMedium, "wdth": 100 })
    }
    Rectangle {
        visible: row.running
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.verticalCenter: parent.verticalCenter
        width: 6
        height: 6
        radius: 3
        color: row.selected ? row.contentColor : Theme.c.colPrimary
    }
}
