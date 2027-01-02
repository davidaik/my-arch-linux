import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Best match in the Shelf launcher, with its actions (LAUNCH-11, D-354).
Rectangle {
    id: hero

    property var launcher
    property var entry: null
    property bool selected: false
    readonly property int windowCount: launcher.windows
        .filter(w => w.appName === entry?.name).length
    readonly property bool pinned: ShellSettings.isPinned(String(entry?.id || ""))
    readonly property var extra: (entry?.actions || []).slice(0, 2)

    implicitHeight: 160
    radius: Tokens.radiusVeryLarge - 2
    color: selected ? Theme.c.colPrimaryContainer : Theme.c.colSettingsRow

    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton)
                hero.launcher.openMenu(hero.entry, hero, mouse.x, mouse.y)
            else
                hero.launcher.activate(hero.entry)
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 20
        spacing: 22

        LauncherShape {
            size: 124
            shape: "circle"
            active: hero.selected
            color: Theme.isDark ? Theme.c.colSecondaryContainer : Theme.c.colSurfaceContainerLowest

            LauncherAppIcon {
                anchors.centerIn: parent
                size: 62
                icon: String(hero.entry?.iconName || "")
                symbol: String(hero.entry?.symbol || "apps")
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            StyledText {
                Layout.fillWidth: true
                text: String(hero.entry?.name || "")
                elide: Text.ElideRight
                color: hero.selected ? Theme.c.colOnPrimaryContainer : Theme.c.colOnSurface
                font.pixelSize: Theme.fs(32)
                font.variableAxes: ({ "wght": Tokens.weightStrong, "wdth": 100, "ROND": 100 })
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                color: hero.selected ? Theme.c.colOnPrimaryContainer : Theme.c.colOnSurfaceVariant
                text: [hero.entry?.category || "", hero.windowCount === 0 ? ""
                    : hero.windowCount === 1 ? "1 window open" : hero.windowCount + " windows open"]
                    .filter(part => part !== "").join(", ") || String(hero.entry?.comment || "")
            }
            Row {
                Layout.topMargin: 8
                spacing: 4

                LauncherChip {
                    implicitHeight: 48
                    icon: "open_in_new"
                    label: "Open"
                    padding: 18
                    outerLeft: 24
                    outerRight: Tokens.radiusSmall
                    restColor: Theme.c.colPrimary
                    restContentColor: Theme.c.colOnPrimary
                    onClicked: hero.launcher.activate(hero.entry)
                }
                Repeater {
                    model: hero.extra

                    LauncherChip {
                        required property var modelData
                        implicitHeight: 48
                        icon: "chevron_right"
                        label: String(modelData.name || "")
                        restColor: Theme.c.colSurfaceContainerLowest
                        restContentColor: Theme.c.colOnSurface
                        onClicked: hero.launcher.activate(modelData)
                    }
                }
                LauncherChip {
                    implicitHeight: 48
                    icon: hero.pinned ? "keep_off" : "push_pin"
                    outerRight: 24
                    restColor: Theme.c.colSurfaceContainerLowest
                    restContentColor: Theme.c.colOnSurface
                    Accessible.name: hero.pinned ? "Unpin from dock" : "Pin to dock"
                    onClicked: ShellSettings.togglePin(String(hero.entry.id))

                    StyledToolTip {
                        text: hero.pinned ? "Unpin from dock" : "Pin to dock"
                        extraVisibleCondition: true
                    }
                }
            }
        }
    }
}
