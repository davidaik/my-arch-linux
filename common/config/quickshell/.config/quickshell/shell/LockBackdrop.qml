import QtQuick
import QtQuick.Effects
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Background of a lock screen design (D-336): the desktop, the wallpaper, an
// image or a plain colour, with the blur, zoom and dimming set for the design.
// It also picks text colours that stay readable on the picture (`pictureText`,
// `pictureTextPlain`), because an unblurred wallpaper can be light in the dark theme
// and the other way round.
Item {
    id: root

    required property var surface
    // Shown for the "color" source, and until a picture has loaded.
    property color fillColor: Theme.c.colLayer0Base
    // Dimming. By default towards the text contrast that the picture needs.
    property color scrimColor: darkText ? Theme.lightRoles.surface : Theme.darkRoles.surface
    property real scrimOpacity: Math.max(look.dim / 100, neededScrim)

    readonly property var look: ShellSettings.lockLookFor(surface.design)
    readonly property string path: {
        switch (look.source) {
        // No screenshot exists in Settings: the wallpaper stands in for it.
        case "screenshot": return surface.preview ? ShellSettings.wallpaper : surface.screenshotPath
        case "wallpaper": return ShellSettings.wallpaper
        // The wallpaper also stands in for a picture that is missing or broken.
        case "image": return imagePath === "" || imagePath === failedPath
            ? ShellSettings.wallpaper : imagePath
        default: return ""
        }
    }
    readonly property string imagePath: look.image.replace(/^~(?=\/)/,
        String(Quickshell.env("HOME") || ""))
    property string failedPath: ""
    readonly property bool hasPicture: picture.status === Image.Ready

    // --- Readable colours on the picture ----------------------------------

    // Up to eight main colours, each for an equal part of the picture.
    readonly property var tones: hasPicture && quantizer.colors.length > 0
        ? quantizer.colors : [fillColor]
    readonly property color average: {
        var sum = [0, 0, 0]
        for (var i = 0; i < tones.length; i++) {
            sum[0] += tones[i].r
            sum[1] += tones[i].g
            sum[2] += tones[i].b
        }
        return Qt.rgba(sum[0] / tones.length, sum[1] / tones.length, sum[2] / tones.length, 1)
    }
    readonly property bool darkText: luminance(average) > 0.3
    readonly property var roles: darkText ? Theme.lightRoles : Theme.darkRoles
    readonly property color pictureText: roles.onPrimaryContainer
    readonly property color pictureTextPlain: darkText ? roles.onSurface : "#FFFFFF"
    readonly property color pictureTextError: roles.error
    // Least dimming that gives the text a contrast of 4.5:1 on the average colour
    // and 3:1 (large text) on every main colour; 7:1 and 4.5:1 with high
    // contrast. Limited, so that the picture stays visible.
    readonly property real neededScrim: {
        var limit = Theme.highContrast ? 0.8 : 0.45
        for (var a = 0; a < limit; a += 0.05) {
            if (readable(a))
                return a
        }
        return limit
    }

    function readable(alpha) {
        if (contrast(pictureText, blend(average, scrimColor, alpha)) < (Theme.highContrast ? 7 : 4.5))
            return false
        for (var i = 0; i < tones.length; i++) {
            if (contrast(pictureText, blend(tones[i], scrimColor, alpha)) < (Theme.highContrast ? 4.5 : 3))
                return false
        }
        return true
    }

    function luminance(c) {
        function linear(v) {
            return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }
    function contrast(a, b) {
        var la = luminance(a)
        var lb = luminance(b)
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
    }
    function blend(base, over, alpha) {
        return Qt.rgba(base.r + (over.r - base.r) * alpha,
            base.g + (over.g - base.g) * alpha,
            base.b + (over.b - base.b) * alpha, 1)
    }

    clip: true

    ColorQuantizer {
        id: quantizer
        source: picture.source
        depth: 3
        rescaleSize: 64
    }

    Item {
        anchors.fill: parent
        // dots Background.qml: the blurred background is also zoomed in.
        scale: root.surface.entered && root.look.blur ? ShellSettings.lockBlurExtraZoom : 1.0

        Behavior on scale {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationSlowSpatial)
                easing.type: Easing.OutCubic
            }
        }

        // Opaque, so the desktop never shows through while a picture loads.
        Rectangle {
            anchors.fill: parent
            color: root.fillColor
        }

        Image {
            id: picture
            anchors.fill: parent
            visible: !root.look.blur
            source: Tokens.fileUrl(root.path)
            sourceSize: root.surface.preview
                ? Qt.size(640, 360) : Qt.size(width, height)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            onStatusChanged: {
                if (status === Image.Error && root.look.source === "image"
                        && root.path === root.imagePath)
                    root.failedPath = root.imagePath
            }
            // The screenshot keeps its path, so a cached one would be old.
            cache: root.look.source !== "screenshot"
        }

        MultiEffect {
            anchors.fill: parent
            source: picture
            visible: root.look.blur && root.hasPicture
            blurEnabled: root.look.blur
            blur: 1.0
            blurMax: 64
            autoPaddingEnabled: false
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Tokens.withAlpha(root.scrimColor, root.scrimOpacity)
    }
}
