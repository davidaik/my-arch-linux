import QtQuick
import "Tokens.js" as Tokens

// Shared text widget — dots-hyprland StyledText (D-219, DESIGN-2/8).
// Plain text in the design-system type scale. Strings that are only digits
// switch to the numbers family (dots defaultFont), like the reference. Text
// respects the accessibility font scale (`Theme.fs`) and theme colours; set
// `animateChange` for a short fade when the value changes.
Text {
    id: root

    property bool animateChange: false
    property real animationDistanceX: 0
    property real animationDistanceY: 6

    readonly property bool shouldUseNumberFont: /^\d+$/.test(String(text || ""))
    readonly property string defaultFont: shouldUseNumberFont
        ? Tokens.fontNumbers : Tokens.fontMain

    renderType: Text.NativeRendering
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText

    // dots StyledText: main text sets the main variable axes (wght 450,
    // wdth 100); numeric-only text uses the numbers family with the default
    // axes (font.weight overrides then take effect, e.g. battery percentage).
    font.family: defaultFont
    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
    font.hintingPreference: Font.PreferDefaultHinting
    font.variableAxes: shouldUseNumberFont
        ? ({})
        : ({ "wght": Tokens.weightBody, "wdth": 100 })

    color: Theme.c.m3onBackground
    linkColor: Theme.c.m3primary

    // dots StyledText.animateChange: a slide/fade swap. Implemented as a short
    // opacity/offset pulse when the text changes (kept simple so bindings on
    // `text` stay intact).
    SequentialAnimation {
        id: changeAnimation
        running: false
        NumberAnimation {
            target: root
            property: "opacity"
            to: 0.35
            duration: Theme.motion(Tokens.durationFastSpatial) / 2
            easing.type: Easing.InSine
        }
        NumberAnimation {
            target: root
            property: "opacity"
            to: 1
            duration: Theme.motion(Tokens.durationFastSpatial) / 2
            easing.type: Easing.OutSine
        }
    }

    onTextChanged: {
        if (animateChange)
            changeAnimation.restart()
    }
}
