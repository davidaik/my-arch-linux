import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Left sidebar body — dots-hyprland `ii` SidebarLeftContent (SETTINGS-2,
// D-205, D-215). Tabs in dots order: Intelligence (AI Chat) when the AI policy
// is not "No" (ShellSettings.aiChatPolicy !== 0), Translator when
// ShellSettings.sidebarTranslatorEnable is on; otherwise an empty-state
// placeholder pointing at Settings → Sidebars. Anime is not implemented.
Item {
    id: root

    readonly property int sidebarPadding: 10
    readonly property bool aiChatEnabled: ShellSettings.aiChatPolicy !== 0
    readonly property bool translatorEnabled: ShellSettings.sidebarTranslatorEnable
    readonly property var tabButtonList: {
        var tabs = []
        if (root.aiChatEnabled)
            tabs.push({ "icon": "neurology", "name": "Intelligence", "key": "aiChat" })
        if (root.translatorEnabled)
            tabs.push({ "icon": "translate", "name": "Translator", "key": "translator" })
        return tabs
    }
    property int currentIndex: 0

    onTabButtonListChanged: {
        if (root.currentIndex >= root.tabButtonList.length)
            root.currentIndex = Math.max(0, root.tabButtonList.length - 1)
    }

    function focusActiveItem() {
        if (contentLoader.item && contentLoader.item.focusActiveItem) {
            contentLoader.item.focusActiveItem()
        }
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) {
            ShellState.closeSidebarLeft()
        }
    }

    // Dots SidebarLeftContent surface + StyledRectangularShadow (D-205,
    // D-214): the sidebarLeftBackground rectangle the host window draws in
    // dots (layer 0, 19 px radius, 1 px layer-0 border, elevation shadow).
    // The layer window itself is transparent, so without this the panel shows
    // the desktop through it.
    RectangularShadow {
        anchors.fill: sidebarBackground
        radius: sidebarBackground.radius
        blur: 0.9 * Tokens.elevationMargin
        offset: Qt.vector2d(0.0, 1.0)
        spread: 1
        color: Theme.c.colShadow
        cached: true
    }

    Rectangle {
        id: sidebarBackground
        anchors.fill: parent
        radius: Tokens.controlSidebarRadius
        color: Theme.c.colLayer0
        border.width: Tokens.borderWidth
        border.color: Theme.c.colLayer0Border
    }

    ColumnLayout {
        anchors.fill: sidebarBackground
        anchors.margins: root.sidebarPadding
        spacing: root.sidebarPadding

        // Toolbar tab bar (dots Toolbar / ToolbarTabBar): pill buttons, one per
        // enabled tab; hidden when there is no tab.
        Rectangle {
            visible: root.tabButtonList.length > 0
            Layout.alignment: Qt.AlignHCenter
            implicitHeight: 40
            implicitWidth: tabRow.implicitWidth + Tokens.gapSmall * 2
            radius: Tokens.radiusFull
            color: Theme.c.colLayer1

            Row {
                id: tabRow
                anchors.centerIn: parent
                spacing: Tokens.gapTiny

                Repeater {
                    model: root.tabButtonList
                    delegate: Rectangle {
                        id: tabButton
                        required property var modelData
                        required property int index
                        implicitHeight: 40
                        implicitWidth: tabContent.implicitWidth
                            + Tokens.gapLarge * 2
                        radius: Tokens.radiusFull
                        color: index === root.currentIndex
                            ? Theme.c.colPrimary : "transparent"

                        RowLayout {
                            id: tabContent
                            anchors.centerIn: parent
                            spacing: Tokens.gapSmall

                            Icon {
                                name: tabButton.modelData.icon
                                size: Tokens.iconSize
                                fill: tabButton.index === root.currentIndex
                                    ? 1 : 0
                                color: tabButton.index === root.currentIndex
                                    ? Theme.c.colOnPrimary
                                    : Theme.c.colOnLayer1
                            }
                            Text {
                                text: tabButton.modelData.name
                                color: tabButton.index === root.currentIndex
                                    ? Theme.c.colOnPrimary
                                    : Theme.c.colOnLayer1
                                font.family: Tokens.fontMain
                                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                                font.weight: Tokens.weightTitle
                                textFormat: Text.PlainText
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.currentIndex = tabButton.index
                        }
                    }
                }
            }
        }

        // Content card (dots colLayer1 rounded surface).
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Tokens.radiusNormal
            color: Theme.c.colLayer1
            clip: true

            Loader {
                id: contentLoader
                anchors.fill: parent
                sourceComponent: {
                    if (root.tabButtonList.length === 0)
                        return placeholderComponent
                    var key = root.tabButtonList[Math.min(root.currentIndex,
                        root.tabButtonList.length - 1)].key
                    if (key === "aiChat")
                        return aiChatComponent
                    if (key === "translator")
                        return translatorComponent
                    return placeholderComponent
                }
            }

            Component {
                id: aiChatComponent
                AiChat {}
            }

            Component {
                id: translatorComponent
                TranslatorSidebar {}
            }

            Component {
                id: placeholderComponent
                Item {
                    Column {
                        anchors.centerIn: parent
                        spacing: Tokens.gapSmall

                        Icon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: "translate"
                            size: 48
                            color: Theme.c.colOutlineVariant
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Enable the translator in Settings → Sidebars or set the AI policy in Settings → General"
                            color: Theme.c.colSubtext
                            font.family: Tokens.fontMain
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            font.weight: Tokens.weightBody
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
        }
    }
}
