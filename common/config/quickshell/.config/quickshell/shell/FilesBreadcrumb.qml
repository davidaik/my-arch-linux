import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Breadcrumb that doubles as the page title (FILES-3, D-300): ancestors are
// quiet text buttons, the current folder is set in the title style. $HOME is
// one "Home" segment instead of / › home › user. Long paths collapse in the
// middle. Clicking the current folder edits the location (Ctrl+L); blank space
// is left to the header drag surface behind it (D-296).
Item {
    id: root

    property string path: ""
    property string home: ""
    // Set for special views (Trash, Recent, …): a single title segment.
    property string specialTitle: ""
    property string specialIcon: ""

    signal navigateTo(string path)
    signal editRequested()

    readonly property var segments: {
        if (specialTitle !== "")
            return [{ label: specialTitle, icon: specialIcon, path: "" }]
        var out = []
        var rest = String(path || "/")
        var base = ""
        if (home !== "" && (rest === home || rest.indexOf(home + "/") === 0)) {
            out.push({ label: Translation.tr("Home"), icon: "home", path: home })
            base = home
            rest = rest.slice(home.length)
        } else {
            out.push({ label: Translation.tr("System"), icon: "hard_drive", path: "/" })
        }
        var parts = rest.split("/")
        for (var i = 0; i < parts.length; i++) {
            if (parts[i] === "")
                continue
            base += "/" + parts[i]
            out.push({ label: parts[i], icon: "", path: base })
        }
        return out
    }
    readonly property int maxSegments: Math.max(2, Math.floor(width / 130))
    readonly property var shownSegments: {
        var all = segments
        if (all.length <= maxSegments)
            return all
        var tail = all.slice(all.length - (maxSegments - 1))
        var hidden = all[all.length - maxSegments]
        return [{ label: "…", icon: "", path: hidden.path }].concat(tail)
    }

    clip: true

    Row {
        anchors.verticalCenter: parent.verticalCenter

        Repeater {
            model: root.shownSegments

            delegate: Row {
                id: segment
                required property var modelData
                required property int index
                readonly property bool current: index === root.shownSegments.length - 1

                MaterialSymbol {
                    visible: segment.index > 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: "chevron_right"
                    iconSize: Tokens.iconSize
                    color: Theme.c.colSubtext
                }

                RippleButton {
                    id: button
                    anchors.verticalCenter: parent.verticalCenter
                    padding: 0
                    implicitHeight: Tokens.touchTarget - Tokens.filesPadding
                    implicitWidth: content.implicitWidth + Tokens.filesCardPadding * 2
                    buttonRadius: height / 2
                    onClicked: {
                        if (!segment.current)
                            root.navigateTo(String(segment.modelData.path))
                        else if (root.specialTitle === "")
                            root.editRequested()
                    }

                    contentItem: Item {
                        Row {
                            id: content
                            anchors.centerIn: parent
                            spacing: Tokens.filesPadding
                            MaterialSymbol {
                                visible: String(segment.modelData.icon) !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: String(segment.modelData.icon)
                                fill: segment.current ? 1 : 0
                                iconSize: Tokens.iconSize
                                color: segment.current ? Theme.c.colPrimary
                                    : Theme.c.colOnSurfaceVariant
                            }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, segment.current
                                    ? Math.max(120, root.width * 0.5) : 140)
                                elide: Text.ElideMiddle
                                text: String(segment.modelData.label)
                                font.family: segment.current ? Tokens.fontTitle : Tokens.fontMain
                                font.pixelSize: Theme.fs(segment.current
                                    ? Tokens.fontSizeLarger : Tokens.fontSizeSmall)
                                font.variableAxes: ({
                                    "wght": segment.current ? Tokens.weightTitle : Tokens.weightBody
                                })
                                color: segment.current ? Theme.c.colOnLayer0
                                    : Theme.c.colOnSurfaceVariant
                            }
                        }
                    }

                    StyledToolTip {
                        text: segment.current
                            ? (root.specialTitle === "" ? Translation.tr("Edit location (Ctrl+L)") : "")
                            : String(segment.modelData.path)
                        shown: button.hovered
                        placement: "bottom"
                        delay: Tokens.durationDefaultSpatial
                    }
                }
            }
        }
    }
}
