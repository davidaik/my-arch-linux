import QtQuick
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Cursor badge shown next to the pointer while selecting (dots-hyprland
// regionSelector/CursorGuide.qml): an icon for the active action and, for the
// first second after the action changes, a short description of what the
// selection will do.
Item {
    id: root

    property var action
    property var selectionMode
    property bool showDescription: true

    property string description: {
        switch (root.action) {
        case RegionSelection.SnipAction.Copy:
        case RegionSelection.SnipAction.Edit:
            return "Copy region (LMB) or annotate (RMB)"
        case RegionSelection.SnipAction.Search:
            return "Search with Google Lens"
        case RegionSelection.SnipAction.CharRecognition:
            return "Recognize text"
        case RegionSelection.SnipAction.Record:
        case RegionSelection.SnipAction.RecordWithSound:
            return "Record region"
        default:
            return ""
        }
    }

    property string iconName: {
        switch (root.action) {
        case RegionSelection.SnipAction.Copy:
        case RegionSelection.SnipAction.Edit:
            return "content_cut"
        case RegionSelection.SnipAction.Search:
            return "image_search"
        case RegionSelection.SnipAction.CharRecognition:
            return "document_scanner"
        case RegionSelection.SnipAction.Record:
        case RegionSelection.SnipAction.RecordWithSound:
            return "videocam"
        default:
            return ""
        }
    }

    function hideDescription() {
        root.showDescription = false
    }

    Timer {
        id: descTimeout
        interval: 1000
        running: true
        onTriggered: root.hideDescription()
    }

    onActionChanged: {
        root.showDescription = true
        descTimeout.restart()
    }

    property int margins: Tokens.gapSmall
    implicitWidth: content.implicitWidth + margins * 2
    implicitHeight: content.implicitHeight + margins * 2

    Rectangle {
        id: content
        anchors.centerIn: parent
        property real padding: Tokens.gapSmall
        implicitHeight: 38
        implicitWidth: root.showDescription
            ? contentRow.implicitWidth + padding * 2 : implicitHeight
        clip: true
        radius: Tokens.radiusSmall
        color: Theme.c.colPrimary

        Behavior on implicitWidth {
            NumberAnimation { duration: Theme.motion(Tokens.durationEffects) }
        }

        Row {
            id: contentRow
            anchors {
                verticalCenter: parent.verticalCenter
                left: parent.left
                leftMargin: content.padding
            }
            spacing: Tokens.gapMedium

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.iconName
                size: 22
                color: Theme.c.colOnPrimary
            }

            FadeLoader {
                id: descriptionLoader
                anchors.verticalCenter: parent.verticalCenter
                shown: root.showDescription
                sourceComponent: Text {
                    color: Theme.c.colOnPrimary
                    text: root.description
                    anchors.right: parent.right
                    anchors.rightMargin: Tokens.gapSmall
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightMedium
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
