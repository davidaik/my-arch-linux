import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Read-only value on the About page (D-316).
SettingsRow {
    id: root

    property string value: ""

    keywords: value

    StyledText {
        Layout.maximumWidth: root.width * 0.55
        text: root.value !== "" ? root.value : "—"
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignRight
        color: Theme.c.colOnSurfaceVariant
    }
}
