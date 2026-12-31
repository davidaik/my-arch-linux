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
    readonly property string currentTabKey: root.tabButtonList.length === 0 ? ""
        : root.tabButtonList[Math.min(root.currentIndex,
            root.tabButtonList.length - 1)].key

    onTabButtonListChanged: {
        if (root.currentIndex >= root.tabButtonList.length)
            root.currentIndex = Math.max(0, root.tabButtonList.length - 1)
    }

    onCurrentIndexChanged: Qt.callLater(root.focusActiveItem)

    function switchTab(delta) {
        if (root.tabButtonList.length === 0)
            return
        root.currentIndex = (root.currentIndex + delta
            + root.tabButtonList.length) % root.tabButtonList.length
    }

    function focusActiveItem() {
        var item = null
        if (root.currentTabKey === "aiChat" && aiChatLoader.item)
            item = aiChatLoader.item
        else if (root.currentTabKey === "translator" && translatorLoader.item)
            item = translatorLoader.item
        if (item && item.focusActiveItem)
            item.focusActiveItem()
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape) {
            ShellState.closeSidebarLeft()
            event.accepted = true
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_PageDown) {
            root.switchTab(1)
            event.accepted = true
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_PageUp) {
            root.switchTab(-1)
            event.accepted = true
        }
    }

    // Dots SidebarLeftContent surface + StyledRectangularShadow (D-205,
    // D-214): the sidebarLeftBackground rectangle the host window draws in
    // dots (layer 0, 19 px radius, 1 px layer-0 border, elevation shadow).
    // The layer window itself is transparent, so without this the panel shows
    // the desktop through it.
    StyledRectangularShadow {
        target: sidebarBackground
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

        // Dots shared Toolbar + ToolbarTabBar/ToolbarTabButton (D-205, D-219):
        // 56 px surfaceContainer pill, 8 px padding, 40 px transparent tabs
        // and the sliding secondaryContainer active indicator.
        Toolbar {
            visible: root.tabButtonList.length > 0
            Layout.alignment: Qt.AlignHCenter

            ToolbarTabBar {
                id: sidebarTabBar
                tabButtonList: root.tabButtonList
                currentIndex: root.currentIndex
                onCurrentIndexChanged: {
                    if (root.currentIndex !== sidebarTabBar.currentIndex)
                        root.currentIndex = sidebarTabBar.currentIndex
                }
            }
        }

        // Keep the shared tab bar in sync when the keyboard changes the index
        // (root.onCurrentIndexChanged is also used for tab focus handling).
        Connections {
            target: root
            function onCurrentIndexChanged() {
                if (sidebarTabBar.currentIndex !== root.currentIndex)
                    sidebarTabBar.setCurrentIndex(root.currentIndex)
            }
        }

        // Content card (dots colLayer1 rounded surface).
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Tokens.radiusNormal
            color: Theme.c.colLayer1
            clip: true

            // Pages stay loaded so each tab keeps its input/scroll state
            // (dots SwipeView contentChildren); only the active one is shown.
            Item {
                anchors.fill: parent

                Loader {
                    id: aiChatLoader
                    anchors.fill: parent
                    active: root.aiChatEnabled
                    visible: root.currentTabKey === "aiChat"
                    sourceComponent: aiChatComponent
                }

                Loader {
                    id: translatorLoader
                    anchors.fill: parent
                    active: root.translatorEnabled
                    visible: root.currentTabKey === "translator"
                    sourceComponent: translatorComponent
                }

                Loader {
                    id: placeholderLoader
                    anchors.fill: parent
                    active: root.tabButtonList.length === 0
                    sourceComponent: placeholderComponent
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
                    Text {
                        anchors.centerIn: parent
                        text: "Enjoy your empty sidebar..."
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
