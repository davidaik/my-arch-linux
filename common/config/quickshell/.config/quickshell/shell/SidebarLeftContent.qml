import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Left sidebar body — dots-hyprland `ii` SidebarLeftContent (SETTINGS-2,
// D-205). Tabs: Translator when ShellSettings.sidebarTranslatorEnable is on
// (AI Chat and Anime are excluded — dots policies, D-200/D-205); otherwise an
// empty-state placeholder pointing at Settings → Sidebars.
Item {
    id: root

    readonly property int sidebarPadding: 10
    readonly property bool translatorEnabled: ShellSettings.sidebarTranslatorEnable
    readonly property var tabButtonList: translatorEnabled
        ? [{ "icon": "translate", "name": "Translator" }] : []
    property int currentIndex: 0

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

    ColumnLayout {
        anchors.fill: parent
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
                sourceComponent: root.translatorEnabled
                    ? translatorComponent : placeholderComponent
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
                            text: "Enable the translator in Settings → Sidebars"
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
