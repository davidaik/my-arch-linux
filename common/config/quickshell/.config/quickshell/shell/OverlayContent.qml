pragma ComponentBehavior: Bound

import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Overlay canvas (dots OverlayContent): scrim, opening zoom animation, Esc /
// canvas click to close, top-center taskbar and the open widgets.
Item {
    id: root

    property var controller: null

    readonly property bool overlayOpen: root.controller
        ? root.controller.overlayOpen === true : false

    focus: true

    // Opening zoom animation (dots Config.options.overlay.openingZoomAnimation)
    scale: 1
    transformOrigin: Item.Center

    function runZoom() {
        if (!ShellSettings.overlayOpeningZoomAnimation) {
            root.scale = 1
            return
        }
        zoomBehavior.enabled = false
        root.scale = 1.08
        zoomBehavior.enabled = true
        Qt.callLater(function() {
            root.scale = 1
        })
    }

    function closeOverlay() {
        if (root.controller)
            root.controller.overlayOpen = false
    }

    Component.onCompleted: {
        if (root.overlayOpen) {
            root.runZoom()
            Qt.callLater(function() {
                if (root.overlayOpen)
                    root.forceActiveFocus()
            })
        }
    }

    Connections {
        target: root.controller
        function onOverlayOpenChanged() {
            if (root.overlayOpen) {
                root.runZoom()
                Qt.callLater(function() {
                    if (root.overlayOpen)
                        root.forceActiveFocus()
                })
            } else {
                root.scale = 1
            }
        }
    }

    Behavior on scale {
        id: zoomBehavior
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEnter)
            easing.type: Easing.OutCubic
        }
    }

    Keys.onPressed: (event) => {
        if (event.key === Qt.Key_Escape && root.overlayOpen) {
            root.closeOverlay()
            event.accepted = true
        }
    }

    // Scrim (dots Config.options.overlay.darkenScreen)
    Rectangle {
        anchors.fill: parent
        color: Theme.c.colScrim
        visible: ShellSettings.overlayDarkenScreen && opacity > 0
        opacity: root.overlayOpen ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationExit)
                easing.type: Easing.OutCubic
            }
        }
    }

    // Clicking the empty canvas closes the overlay.
    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (root.overlayOpen)
                root.closeOverlay()
        }
    }

    OverlayTaskbar {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: Tokens.gapHuge * 2 + Tokens.gapTiny
        controller: root.controller
        z: 50
    }

    Repeater {
        model: root.controller ? root.controller.openWidgets : []

        delegate: Loader {
            id: widgetLoader
            required property string modelData

            anchors.fill: parent

            sourceComponent: {
                if (widgetLoader.modelData === "crosshair")
                    return crosshairComponent
                if (widgetLoader.modelData === "floatingImage")
                    return floatingImageComponent
                return null
            }

            onLoaded: {
                item.controller = root.controller
                item.identifier = widgetLoader.modelData
            }
        }
    }

    Component {
        id: crosshairComponent
        Crosshair {}
    }

    Component {
        id: floatingImageComponent
        FloatingImage {}
    }
}
