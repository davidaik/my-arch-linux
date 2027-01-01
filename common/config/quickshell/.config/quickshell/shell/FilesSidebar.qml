import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Files navigation (FILES-10…FILES-15, D-253…D-258, D-300): pill rows straight
// on the window background like the Settings rail — no card, no border. The
// built-in views come first without a header; Places, Bookmarks and Devices
// only show their header when they have rows. The row that best contains the
// current folder stays highlighted while browsing below it. `compact` turns
// the list into an icon rail on narrow windows. Sections hide through the
// Files settings dialog (filesSidebar* settings).
Item {
    id: root

    property string currentPath: ""
    property string specialMode: ""
    property var places: []
    property var devices: []
    property bool compact: false

    signal navigate(string path, string mode)
    signal menuRequested(string kind, string path, real x, real y)
    signal settingsRequested()

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property bool showHome: ShellSettings.filesSidebarHome
    readonly property bool showXdg: ShellSettings.filesSidebarXdg
    readonly property bool showBookmarks: ShellSettings.filesSidebarBookmarks
    readonly property bool showTrash: ShellSettings.filesSidebarTrash
    readonly property bool showDevices: ShellSettings.filesSidebarDevices
    readonly property bool showRecent: ShellSettings.filesSidebarRecent
    readonly property bool showStarred: ShellSettings.filesSidebarStarred

    readonly property var xdgPlaces: (places || []).filter(function (p) {
        return p && p.path !== root.home
    })
    readonly property var bookmarks: showBookmarks ? (FilesState.bookmarks || []) : []

    // Longest listed path that is the current folder or one of its ancestors.
    readonly property string activePath: {
        if (specialMode !== "dir")
            return ""
        var all = []
        if (showHome)
            all.push(home)
        if (showXdg)
            all = all.concat(xdgPlaces.map(function (p) { return String(p.path) }))
        all = all.concat(bookmarks)
        if (showDevices) {
            all = all.concat((devices || []).filter(function (d) { return d.mountpoint })
                .map(function (d) { return String(d.mountpoint) }))
        }
        var best = ""
        for (var i = 0; i < all.length; i++) {
            var p = all[i]
            if ((currentPath === p || p === "/" || currentPath.indexOf(p + "/") === 0)
                && p.length > best.length)
                best = p
        }
        return best
    }

    // GiB/TiB like files.qml formatSize().
    function formatGigabytes(bytes) {
        var gib = Number(bytes || 0) / 1073741824
        return gib >= 1024 ? (gib / 1024).toFixed(1) + " TiB"
            : gib >= 10 ? Math.round(gib) + " GiB" : gib.toFixed(1) + " GiB"
    }

    component SectionHeader: StyledText {
        Layout.fillWidth: true
        Layout.topMargin: Tokens.gapLarge
        Layout.bottomMargin: Tokens.gapSmall
        leftPadding: Tokens.filesNavIconInset
        color: Theme.c.colSubtext
        font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
    }

    component NavRow: RippleButton {
        id: row

        property string symbolName: ""
        property string title: ""
        property string subtitle: ""
        property string rowPath: ""
        property string rowMode: "dir"
        property string rowKind: "sidebar"
        property string matchPath: rowPath
        // Used fraction of a mounted volume, < 0 hides the bar.
        property real usage: -1
        readonly property bool tall: !root.compact && subtitle !== ""

        Layout.fillWidth: true
        padding: 0
        implicitHeight: tall ? Tokens.filesNavDeviceHeight : Tokens.filesNavRowHeight
        buttonRadius: tall ? Tokens.radiusNormal : height / 2
        toggled: rowMode === "dir" || rowMode === "device"
            ? root.activePath !== "" && root.activePath === matchPath
            : root.specialMode === rowMode
        colBackground: Tokens.withAlpha(Theme.c.colLayer1Hover, 0)
        colBackgroundToggled: Theme.c.colSecondaryContainer
        colBackgroundToggledHover: Theme.c.colSecondaryContainerHover
        colRippleToggled: Theme.c.colSecondaryContainerActive

        onClicked: {
            if (rowMode === "settings")
                root.settingsRequested()
            else
                root.navigate(rowPath, rowMode)
        }
        altAction: (event) => {
            var p = row.mapToItem(null, event.x, event.y)
            root.menuRequested(row.rowKind, row.rowPath, p.x, p.y)
        }

        contentItem: Item {
            MaterialSymbol {
                id: symbol
                x: Tokens.filesNavIconInset
                anchors.verticalCenter: parent.verticalCenter
                text: row.symbolName
                fill: row.toggled ? 1 : 0
                iconSize: Tokens.settingsRailIconSize
                color: row.toggled ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer0
            }
            Column {
                visible: !root.compact
                anchors.left: symbol.right
                anchors.leftMargin: Tokens.filesCardPadding
                anchors.right: parent.right
                anchors.rightMargin: Tokens.gapLarge
                anchors.verticalCenter: parent.verticalCenter
                spacing: Tokens.gapTiny

                StyledText {
                    width: parent.width
                    text: row.title
                    elide: Text.ElideRight
                    color: row.toggled ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer0
                }
                Rectangle {
                    visible: row.usage >= 0
                    width: parent.width
                    height: Tokens.filesUsageBarHeight
                    radius: height / 2
                    color: row.toggled ? Theme.c.colSurfaceContainerLow
                        : Theme.c.colSecondaryContainer
                    Rectangle {
                        width: Math.max(height, parent.width * Math.min(1, row.usage))
                        height: parent.height
                        radius: height / 2
                        color: row.usage > 0.9 ? Theme.c.colError : Theme.c.colPrimary
                    }
                }
                StyledText {
                    visible: row.subtitle !== ""
                    width: parent.width
                    text: row.subtitle
                    elide: Text.ElideRight
                    color: row.toggled ? Theme.c.colOnSecondaryContainer : Theme.c.colSubtext
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                }
            }
        }

        StyledToolTip {
            text: root.compact ? row.title : row.rowKind === "bookmark" ? row.rowPath : ""
            shown: row.hovered
            placement: "right"
        }
    }

    Flickable {
        id: scroll
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: settingsRow.top
        anchors.bottomMargin: Tokens.filesPadding
        contentHeight: column.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollBar.vertical: StyledScrollBar {}

        ColumnLayout {
            id: column
            width: scroll.width
            spacing: Tokens.gapTiny

            NavRow {
                visible: root.showHome
                symbolName: "home"
                title: Translation.tr("Home")
                rowPath: root.home
            }
            NavRow {
                visible: root.showRecent
                symbolName: "history"
                title: Translation.tr("Recent")
                rowPath: "recent"
                rowMode: "recent"
            }
            NavRow {
                visible: root.showStarred
                symbolName: "star"
                title: Translation.tr("Starred")
                rowPath: "starred"
                rowMode: "starred"
            }
            NavRow {
                visible: root.showTrash
                symbolName: "delete"
                title: Translation.tr("Trash")
                rowPath: "trash"
                rowMode: "trash"
                rowKind: "trash"
            }

            SectionHeader {
                visible: root.showXdg && root.xdgPlaces.length > 0
                text: root.compact ? "" : Translation.tr("Places")
            }
            Repeater {
                model: root.showXdg ? root.xdgPlaces : []
                delegate: NavRow {
                    required property var modelData
                    symbolName: String(modelData.icon || "folder")
                    title: String(modelData.name || "")
                    rowPath: String(modelData.path || "")
                }
            }

            SectionHeader {
                visible: root.bookmarks.length > 0
                text: root.compact ? "" : Translation.tr("Bookmarks")
            }
            Repeater {
                model: root.bookmarks
                delegate: NavRow {
                    required property var modelData
                    symbolName: "bookmark"
                    title: String(modelData).split("/").filter(function (p) {
                        return p !== ""
                    }).slice(-1)[0] || "/"
                    rowPath: String(modelData)
                    rowKind: "bookmark"
                }
            }

            SectionHeader {
                visible: root.showDevices && (root.devices || []).length > 0
                text: root.compact ? "" : Translation.tr("Devices")
            }
            Repeater {
                model: root.showDevices ? root.devices : []
                delegate: NavRow {
                    required property var modelData
                    readonly property double total: Number(modelData.total || 0)
                    symbolName: modelData.icon === "storage" ? "hard_drive"
                        : String(modelData.icon || "hard_drive")
                    title: String(modelData.name || modelData.path || "")
                    subtitle: modelData.kind === "mtp" ? Translation.tr("Phone")
                        : total > 0 ? root.formatGigabytes(modelData.free) + " " + Translation.tr("free")
                        : modelData.mounted ? String(modelData.mountpoint || "")
                        : Translation.tr("Not mounted")
                    usage: total > 0 ? 1 - Number(modelData.free || 0) / total : -1
                    rowPath: String(modelData.path || "")
                    matchPath: String(modelData.mountpoint || "") || rowPath
                    rowMode: "device"
                    rowKind: "device"
                }
            }
        }
    }

    NavRow {
        id: settingsRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        symbolName: "settings"
        title: Translation.tr("Settings")
        rowMode: "settings"
    }
}
