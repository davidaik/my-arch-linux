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

        // Toolbar tab bar (dots Toolbar / ToolbarTabBar): a 56 px
        // surfaceContainer pill with 8 px padding, 40 px transparent tabs and
        // a sliding secondaryContainer active indicator; hidden with no tabs.
        Rectangle {
            id: toolbar
            visible: root.tabButtonList.length > 0
            Layout.alignment: Qt.AlignHCenter
            implicitHeight: 56
            implicitWidth: tabBarContent.implicitWidth + Tokens.gapLarge
            radius: height / 2
            color: Theme.c.colSurfaceContainer

            Item {
                id: tabBarContent
                anchors.centerIn: parent
                implicitWidth: tabRow.implicitWidth
                implicitHeight: 40

                Rectangle {
                    id: activeIndicator
                    z: 0
                    // Read tabRepeater.count so the binding re-evaluates once
                    // the Repeater delegates exist (itemAt is not reactive).
                    readonly property Item targetItem: {
                        if (!root.tabButtonList || root.tabButtonList.length === 0)
                            return null
                        if (tabRepeater.count <= root.currentIndex)
                            return null
                        return tabRepeater.itemAt(root.currentIndex)
                    }
                    x: targetItem ? targetItem.x : 0
                    y: 0
                    width: targetItem ? targetItem.width : 0
                    height: 40
                    radius: height / 2
                    color: Theme.c.colSecondaryContainer
                    Behavior on x {
                        NumberAnimation {
                            duration: Theme.motion(Tokens.durationEffects)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                        }
                    }
                    Behavior on width {
                        NumberAnimation {
                            duration: Theme.motion(Tokens.durationEffects)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                        }
                    }
                }

                Row {
                    id: tabRow
                    z: 1
                    y: 0
                    x: 0
                    height: 40
                    spacing: Tokens.gapTiny * 2

                    Repeater {
                        id: tabRepeater
                        model: root.tabButtonList
                        delegate: Item {
                            id: tabButton
                            required property var modelData
                            required property int index
                            implicitHeight: 40
                            implicitWidth: tabContent.implicitWidth + Tokens.gapMedium * 2

                            Rectangle {
                                anchors.fill: parent
                                radius: height / 2
                                color: tabMouse.containsMouse && index !== root.currentIndex
                                    ? Theme.c.colSurfaceContainerHighest : "transparent"
                                Behavior on color {
                                    ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                                }
                            }

                            RowLayout {
                                id: tabContent
                                anchors.centerIn: parent
                                spacing: 6

                                Icon {
                                    name: tabButton.modelData.icon
                                    size: Tokens.fontSizeHuge
                                    color: Theme.c.colOnSurface
                                }
                                Text {
                                    text: tabButton.modelData.name
                                    color: Theme.c.colOnSurface
                                    font.family: Tokens.fontMain
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                                    font.weight: Tokens.weightBody
                                    textFormat: Text.PlainText
                                }
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.currentIndex = tabButton.index
                            }
                        }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                z: 2
                acceptedButtons: Qt.NoButton
                onWheel: (event) => {
                    root.switchTab(event.angleDelta.y < 0 ? 1 : -1)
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
