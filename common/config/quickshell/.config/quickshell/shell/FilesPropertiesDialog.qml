import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "shared"
import "shared/Tokens.js" as Tokens

// Files Properties dialog (FILES-40, D-272). Shows name, path, type, recursive
// size, file/folder count, dates, owner, group and permissions from
// files-props.py; multi-selection shows totals. Permissions can be changed
// through the octal mode field (chmod via files-ops.py).
WindowDialog {
    id: root

    property var propsData: ({})

    signal chmodRequested(string path, string mode)

    readonly property var items: (propsData && propsData.items) ? propsData.items : []
    readonly property var single: items.length === 1 ? items[0] : null

    function fmtTime(epoch) {
        if (!epoch)
            return "-"
        return new Date(epoch * 1000).toLocaleString(Qt.locale(), Locale.ShortFormat)
    }
    function fmtSize(bytes) {
        var n = Number(bytes || 0)
        var units = ["B", "KiB", "MiB", "GiB", "TiB"]
        var i = 0
        while (n >= 1024 && i < units.length - 1) {
            n /= 1024
            i++
        }
        return (i === 0 ? String(n) : n.toFixed(1)) + " " + units[i]
    }

    anchors.fill: parent
    icon: single && single.kind !== "dir" ? "draft" : "folder"
    title: single ? String(single.name || "")
        : items.length + " " + Translation.tr("items selected")
    dialogWidth: 520
    dialogHeight: 620

    // Joined cards like the settings rows (D-316).
    component InfoCard: Rectangle {
        default property alias content: cardColumn.data
        property bool topInner: false
        property bool bottomInner: false

        Layout.fillWidth: true
        implicitHeight: cardColumn.implicitHeight + Tokens.gapLarge * 2
        topLeftRadius: topInner ? Tokens.settingsGroupInnerRadius : Tokens.settingsGroupRadius
        topRightRadius: topLeftRadius
        bottomLeftRadius: bottomInner ? Tokens.settingsGroupInnerRadius : Tokens.settingsGroupRadius
        bottomRightRadius: bottomLeftRadius
        color: Theme.c.colSurfaceContainerHighest

        ColumnLayout {
            id: cardColumn
            anchors {
                left: parent.left
                right: parent.right
                margins: Tokens.gapLarge
                verticalCenter: parent.verticalCenter
            }
        }
    }

    ScrollView {
        id: scroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: availableWidth

        ColumnLayout {
            width: scroll.availableWidth
            spacing: Tokens.settingsGroupGap

            // Path + type
            StyledText {
                Layout.fillWidth: true
                visible: !!root.single
                text: String(root.single ? (root.single.path || "") : "")
                color: Theme.c.colSubtext
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                wrapMode: Text.WrapAnywhere
                Layout.bottomMargin: Tokens.gapMedium
            }

            InfoCard {
                bottomInner: !!root.single
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: Tokens.gapMedium
                    rowSpacing: Tokens.gapMedium

                    StyledText { text: Translation.tr("Type"); color: Theme.c.colSubtext; font.pixelSize: Theme.fs(Tokens.fontSizeSmall) }
                    StyledText {
                        Layout.fillWidth: true
                        text: root.single
                            ? (root.single.kind === "dir" ? Translation.tr("Folder") : Translation.tr("File"))
                              + (root.single.mime ? " · " + root.single.mime : "")
                            : root.propsData.totalDirs + " " + Translation.tr("folders")
                              + ", " + root.propsData.totalFiles + " " + Translation.tr("files")
                        color: Theme.c.colOnSurface
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        elide: Text.ElideRight
                    }

                    StyledText { text: Translation.tr("Size"); color: Theme.c.colSubtext; font.pixelSize: Theme.fs(Tokens.fontSizeSmall) }
                    StyledText {
                        Layout.fillWidth: true
                        text: root.fmtSize(root.propsData.totalSize || 0)
                        color: Theme.c.colOnSurface
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    }

                    StyledText { visible: !!root.single && root.single.kind === "dir"; text: Translation.tr("Contents"); color: Theme.c.colSubtext; font.pixelSize: Theme.fs(Tokens.fontSizeSmall) }
                    StyledText {
                        visible: !!root.single && root.single.kind === "dir"
                        Layout.fillWidth: true
                        text: root.single
                            ? root.single.fileCount + " " + Translation.tr("files") + ", "
                              + root.single.dirCount + " " + Translation.tr("folders")
                            : ""
                        color: Theme.c.colOnSurface
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    }

                    StyledText { text: Translation.tr("Modified"); color: Theme.c.colSubtext; font.pixelSize: Theme.fs(Tokens.fontSizeSmall) }
                    StyledText {
                        Layout.fillWidth: true
                        text: root.single ? root.fmtTime(root.single.modified) : "-"
                        color: Theme.c.colOnSurface
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    }

                    StyledText { visible: !!root.single; text: Translation.tr("Accessed"); color: Theme.c.colSubtext; font.pixelSize: Theme.fs(Tokens.fontSizeSmall) }
                    StyledText {
                        visible: !!root.single
                        Layout.fillWidth: true
                        text: root.single ? root.fmtTime(root.single.accessed) : "-"
                        color: Theme.c.colOnSurface
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    }

                    StyledText { visible: !!root.single; text: Translation.tr("Created"); color: Theme.c.colSubtext; font.pixelSize: Theme.fs(Tokens.fontSizeSmall) }
                    StyledText {
                        visible: !!root.single
                        Layout.fillWidth: true
                        text: root.single ? root.fmtTime(root.single.created) : "-"
                        color: Theme.c.colOnSurface
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    }

                    StyledText { visible: !!root.single; text: Translation.tr("Owner"); color: Theme.c.colSubtext; font.pixelSize: Theme.fs(Tokens.fontSizeSmall) }
                    StyledText {
                        visible: !!root.single
                        Layout.fillWidth: true
                        text: root.single ? (root.single.owner + " : " + root.single.group) : ""
                        color: Theme.c.colOnSurface
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    }

                    StyledText { visible: !!root.single; text: Translation.tr("Permissions"); color: Theme.c.colSubtext; font.pixelSize: Theme.fs(Tokens.fontSizeSmall) }
                    StyledText {
                        visible: !!root.single
                        Layout.fillWidth: true
                        text: root.single ? String(root.single.permissions || "") : ""
                        color: Theme.c.colOnSurface
                        font.family: Tokens.fontMono
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    }
                }
            }

            InfoCard {
                visible: !!root.single
                topInner: true
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.gapMedium
                    StyledText {
                        text: Translation.tr("Mode (octal)")
                        color: Theme.c.colSubtext
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    }
                    ToolbarTextField {
                        id: modeField
                        Layout.preferredWidth: 120
                        Layout.fillHeight: false
                        Layout.preferredHeight: Tokens.touchTarget
                        leftPadding: Tokens.gapLarge
                        colBackground: Theme.c.colSurfaceContainerHigh
                        text: root.single
                            ? Number(root.single.mode || 0).toString(8).padStart(3, "0")
                            : "644"
                    }
                    Item { Layout.fillWidth: true }
                    DialogButton {
                        buttonText: Translation.tr("Apply")
                        onClicked: {
                            if (root.single)
                                root.chmodRequested(String(root.single.path || ""), String(modeField.text || ""))
                        }
                    }
                }
            }
        }
    }

    actions: [
        DialogButton {
            variant: "filled"
            buttonText: Translation.tr("Done")
            onClicked: root.dismiss()
        }
    ]
}
