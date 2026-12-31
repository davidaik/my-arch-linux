import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Spinner shown in an AI message while the first token has not arrived
// (dots-hyprland MaterialLoadingIndicator, D-215 follow-up).
Item {
    id: root

    property bool loading: true
    property real indicatorSize: Tokens.fontSizeHuge

    implicitWidth: indicatorSize
    implicitHeight: indicatorSize

    Icon {
        id: icon
        anchors.centerIn: parent
        name: "progress_activity"
        size: root.indicatorSize
        color: Theme.c.colSubtext
    }

    NumberAnimation {
        target: icon
        property: "rotation"
        from: 0
        to: 360
        duration: 1000
        loops: Animation.Infinite
        running: root.loading && root.visible
    }
}
