import QtQuick
import QtQuick.Effects
import Quickshell
import "Tokens.js" as Tokens

// BundledIcon — a monochrome SVG from the bundled icon set (assets/icons,
// D-186), tinted like Icon.qml's Material Symbols glyph. Decorative only —
// never takes focus or pointer events.
//
// `name` is a path relative to assets/icons without the .svg suffix
// (`fluent/settings`, `arch-symbolic`). `fallback` is used when the file is
// missing, so a bad ShellSettings.topLeftIcon still renders a logo.
Item {
    id: root

    property string name: ""
    property string fallback: ""
    property real size: Tokens.iconSize
    property color color: Theme.c.colOnLayer0

    readonly property string activeName: (failed && fallback !== "") ? fallback : name
    property bool failed: false

    implicitWidth: size
    implicitHeight: size

    function resolveSource() {
        var active = (failed && fallback !== "") ? fallback : name
        if (active === "")
            return ""
        return Qt.resolvedUrl(Quickshell.shellPath("assets/icons/" + active + ".svg"))
    }

    function refresh() {
        image.source = resolveSource()
    }

    // A missing logo falls back to `fallback` instead of rendering blank
    // (source is set imperatively to avoid a binding loop on the error path).
    onNameChanged: {
        if (failed)
            failed = false
        refresh()
    }

    // Icons.distroIcon is read from /etc/os-release after startup, so the
    // fallback can arrive a moment after a first failed load.
    onFallbackChanged: {
        if (failed)
            refresh()
    }

    Component.onCompleted: refresh()

    Image {
        id: image
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        sourceSize.width: root.size
        sourceSize.height: root.size
        onStatusChanged: {
            if (status === Image.Error && !root.failed && root.fallback !== "") {
                root.failed = true
                refresh()
            }
        }
        layer.enabled: true
        layer.effect: MultiEffect {
            // The bundled SVGs are dark (#000000/#212121 with a few coloured
            // marks); lifting brightness to 1 makes the luminance uniform so
            // colorization paints the exact requested tint (D-186).
            colorization: 1
            colorizationColor: root.color
            brightness: 1
        }
    }
}
