import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Raised clock text (dots ClockText / StyledText, D-201): expressive font with
// a raised shadow colour, optional vertical slide/fade on text change
// ("Animate time change" in the Background tab).
Text {
    id: root

    property bool animateChange: false
    property real animationDistanceY: 6
    property real reveal: 1

    renderType: Text.NativeRendering
    verticalAlignment: Text.AlignVCenter
    color: Theme.c.colOnLayer0
    style: Text.Raised
    styleColor: Theme.c.colShadow
    textFormat: Text.PlainText
    font {
        family: Tokens.fontExpressive
        pixelSize: Theme.fs(20)
        weight: 350
    }
    opacity: reveal
    transform: Translate {
        y: (1 - root.reveal) * root.animationDistanceY
    }

    onTextChanged: {
        if (!root.animateChange || Theme.motion(1) === 0) {
            root.reveal = 1
            return
        }
        root.reveal = 0
        revealAnim.restart()
    }

    NumberAnimation {
        id: revealAnim
        target: root
        property: "reveal"
        to: 1
        duration: Theme.motion(150)
        easing.type: Easing.OutSine
    }
}
