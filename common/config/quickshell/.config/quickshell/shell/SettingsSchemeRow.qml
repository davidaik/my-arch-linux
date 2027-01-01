import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "shared"
import "shared/Tokens.js" as Tokens

// Palette scheme picker (THEME-2, D-184, D-316): a swatch per scheme with the
// primary, secondary and tertiary colour it gives for the current wallpaper.
// theme-apply.sh --previews computes them; until then the current palette is
// shown.
SettingsRow {
    id: root

    property var previews: ({})
    readonly property string previewsPath: (Quickshell.env("XDG_CACHE_HOME")
        || Quickshell.env("HOME") + "/.cache") + "/quickshell/scheme-previews.json"
    readonly property string source: ShellSettings.wallpaper + ShellSettings.paletteAccent

    function colorsFor(key) {
        var schemes = previews.schemes || {}
        var scheme = schemes[key === "auto" ? previews.auto : key]
        return scheme ? scheme[Theme.isDark ? "dark" : "light"]
            : [Theme.c.colPrimary, Theme.c.colSecondary, Theme.c.colTertiary]
    }

    icon: "palette"
    text: Translation.tr("Color scheme")
    description: Translation.tr("How colors are picked from the wallpaper")
    keywords: ShellSettings.paletteSchemeOptions.map(option => option.label).join(" ")

    onSourceChanged: previewsTimer.restart()

    // The saved settings reach the script's file a moment after the change.
    Timer {
        id: previewsTimer
        interval: 500
        running: true
        onTriggered: previewsProc.running = true
    }

    Process {
        id: previewsProc
        command: ["bash", Quickshell.env("HOME") + "/.config/hypr/scripts/theme-apply.sh",
            "--previews"]
        onExited: previewsFile.reload()
    }

    FileView {
        id: previewsFile
        path: root.previewsPath
        printErrors: false
        onLoaded: {
            try {
                root.previews = JSON.parse(previewsFile.text()) || {}
            } catch (e) {
                root.previews = {}
            }
        }
    }

    below: GridLayout {
        Layout.fillWidth: true
        columns: root.width < Tokens.settingsInlineMinWidth ? 5 : 9
        columnSpacing: Tokens.controlConnectedGap
        rowSpacing: Tokens.controlConnectedGap
        uniformCellWidths: true

        Repeater {
            model: ShellSettings.paletteSchemeOptions

            delegate: MorphButton {
                id: scheme

                required property var modelData
                readonly property bool selected: ShellSettings.paletteScheme === modelData.key
                readonly property var swatch: root.colorsFor(modelData.key)

                Layout.fillWidth: true
                implicitHeight: 92
                leftRadius: Tokens.settingsFieldRadius
                color: selected ? Theme.c.colSecondaryContainer : "transparent"
                contentColor: selected ? Theme.c.colOnSecondaryContainer : Theme.c.colOnSurface
                onClicked: ShellSettings.setPaletteScheme(String(modelData.key))

                Column {
                    anchors.centerIn: parent
                    spacing: 8

                    Item {
                        id: swatchItem
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 48
                        height: 48

                        property real corner: scheme.selected ? 16 : 24

                        // Shows its part of one 48 px shape.
                        component SwatchPart: Item {
                            property color tint
                            height: 24
                            clip: true

                            Rectangle {
                                x: -parent.x
                                y: -parent.y
                                width: 48
                                height: 48
                                radius: swatchItem.corner
                                color: parent.tint
                            }
                        }

                        Behavior on corner {
                            NumberAnimation {
                                duration: Theme.motion(Tokens.durationFastSpatial)
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                            }
                        }

                        SwatchPart { width: 48; tint: scheme.swatch[0] }
                        SwatchPart { y: 24; width: 24; tint: scheme.swatch[1] }
                        SwatchPart { x: 24; y: 24; width: 24; tint: scheme.swatch[2] }
                        Rectangle {
                            anchors.centerIn: parent
                            visible: scheme.selected
                            width: 24
                            height: 24
                            radius: 12
                            color: Theme.c.colSurface

                            Icon {
                                anchors.centerIn: parent
                                name: "check"
                                size: 18
                                color: Theme.c.colOnSurface
                            }
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: scheme.modelData.label
                        color: scheme.contentColor
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                        font.weight: scheme.selected ? Tokens.weightStrong : Tokens.weightMedium
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }
}
