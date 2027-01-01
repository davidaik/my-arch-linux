import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// The background clock as it is set (D-316), drawn by the real clock widgets.
Rectangle {
    id: root

    readonly property string style: ShellSettings.bgClockShowOnlyWhenLocked
        ? ShellSettings.bgClockStyleLocked : ShellSettings.bgClockStyle

    width: parent ? parent.width : 0
    height: 232
    radius: Tokens.settingsHeroRadius
    color: Theme.c.colSettingsRow
    clip: true

    Loader {
        anchors.centerIn: parent
        // The preview stops with the page, so a rotating clock costs nothing
        // while another page is open.
        active: root.visible
        opacity: ShellSettings.bgClockEnable ? 1 : 0.35
        scale: item ? Math.min(1, (root.height - 28) / item.implicitHeight,
            (root.width - 48) / item.implicitWidth) : 1
        sourceComponent: root.style === "digital" ? digital : cookie
    }

    Component {
        id: cookie
        CookieClock {}
    }
    Component {
        id: digital
        ClockDigital {
            colText: Theme.c.colOnSurface
            textHorizontalAlignment: Text.AlignHCenter
        }
    }
}
