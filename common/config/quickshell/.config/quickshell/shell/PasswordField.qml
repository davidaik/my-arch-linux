import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Password input with a show/hide button (WIFI-3, D-341).
TextField {
    id: root

    property bool revealed: false

    placeholder: Translation.tr("Password")
    echoMode: revealed ? TextInput.Normal : TextInput.Password

    MorphButton {
        width: Tokens.touchTarget
        height: width
        color: "transparent"
        contentColor: Theme.c.colOnSurfaceVariant
        onClicked: root.revealed = !root.revealed

        Icon {
            anchors.centerIn: parent
            name: root.revealed ? "visibility_off" : "visibility"
            size: Tokens.controlSystemIconSize
            color: Theme.c.colOnSurfaceVariant
        }
    }
}
