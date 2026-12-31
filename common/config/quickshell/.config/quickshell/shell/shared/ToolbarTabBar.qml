import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Material 3 toolbar tab bar — dots-hyprland ToolbarTabBar (D-219).
// Tabs are a Row of ToolbarTabButtons with a moving secondaryContainer pill
// indicator and wheel/click cycling, matching the reference.
Item {
    id: root

    property alias currentIndex: tabBar.currentIndex
    required property var tabButtonList

    function incrementCurrentIndex() {
        tabBar.incrementCurrentIndex()
    }
    function decrementCurrentIndex() {
        tabBar.decrementCurrentIndex()
    }
    function setCurrentIndex(index) {
        tabBar.setCurrentIndex(index)
    }

    Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
    implicitWidth: contentItem.implicitWidth
    implicitHeight: 40

    property Component delegate: ToolbarTabButton {
        required property int index
        required property var modelData
        current: index === root.currentIndex
        text: modelData.name
        materialSymbol: modelData.icon
        onClicked: root.setCurrentIndex(index)
    }

    Row {
        id: contentItem
        z: 1
        anchors.centerIn: parent
        spacing: 4

        Repeater {
            model: root.tabButtonList
            delegate: root.delegate
        }
    }

    Rectangle {
        id: activeIndicator
        z: 0
        color: Theme.c.colSecondaryContainer
        readonly property Item targetItem: contentItem.children[root.currentIndex]
        implicitWidth: targetItem ? targetItem.implicitWidth : 0
        implicitHeight: targetItem ? targetItem.implicitHeight : 0
        radius: height / 2
        x: targetItem ? targetItem.x : 0

        Behavior on x {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }
        Behavior on implicitWidth {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: 2
        acceptedButtons: Qt.NoButton
        cursorShape: Qt.PointingHandCursor
        onWheel: (event) => {
            if (event.angleDelta.y < 0)
                root.incrementCurrentIndex()
            else
                root.decrementCurrentIndex()
        }
    }

    // Logic-only TabBar supplies index wrapping/currentIndex.
    TabBar {
        id: tabBar
        z: -1
        background: null
        Repeater {
            model: root.tabButtonList.length
            delegate: TabButton { background: null }
        }
    }
}
