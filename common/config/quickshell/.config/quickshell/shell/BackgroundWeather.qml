import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Background weather widget (dots WeatherWidget, D-201): a 200 px pill in
// primaryContainer with the temperature (top right) and the condition icon
// (bottom left), placed/dragged like the clock widget.
BackgroundWidget {
    id: root

    placementStrategy: ShellSettings.bgWeatherPlacementStrategy
    widgetX: ShellSettings.bgWeatherX
    widgetY: ShellSettings.bgWeatherY
    wallpaperPath: ShellSettings.wallpaper

    implicitWidth: 200
    implicitHeight: 200

    onMoved: (nx, ny) => ShellSettings.setBgWeatherPosition(nx, ny)

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Theme.c.colPrimaryContainer

        Text {
            anchors {
                right: parent.right
                top: parent.top
                rightMargin: 16
                topMargin: 20
            }
            text: Weather.data.valid
                ? String(Weather.data.temp).substring(0, String(Weather.data.temp).length - 1)
                : "--°"
            color: Theme.c.colPrimary
            renderType: Text.NativeRendering
            textFormat: Text.PlainText
            font {
                family: Tokens.fontExpressive
                pixelSize: Theme.fs(80)
                weight: Font.Medium
            }
        }

        Icon {
            anchors {
                left: parent.left
                bottom: parent.bottom
                leftMargin: 16
                bottomMargin: 20
            }
            name: Icons.getWeatherIcon(Weather.data.wCode)
            size: Theme.fs(80)
            color: Theme.c.colOnPrimaryContainer
        }
    }
}
