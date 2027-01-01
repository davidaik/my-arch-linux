import QtQuick
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Read-only value with a copy button (D-341); hidden without a value.
SettingsInfoRow {
    id: root

    property bool copied: false

    relevant: value !== ""

    MorphButton {
        implicitWidth: Tokens.settingsControlHeight
        implicitHeight: Tokens.settingsControlHeight
        color: Theme.c.colSecondaryContainer
        contentColor: Theme.c.colOnSecondaryContainer
        onClicked: {
            Quickshell.clipboardText = root.value
            root.copied = true
            copiedTimer.restart()
        }

        Icon {
            anchors.centerIn: parent
            name: root.copied ? "check" : "content_copy"
            color: Theme.c.colOnSecondaryContainer
        }
    }
    Timer {
        id: copiedTimer
        interval: 1500
        onTriggered: root.copied = false
    }
}
