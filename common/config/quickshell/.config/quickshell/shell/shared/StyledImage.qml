import QtQuick
import "Tokens.js" as Tokens

// Shared image — dots-hyprland StyledImage (D-219). Asynchronous load,
// fade-in on ready, and a fallback source list when decoding fails.
Image {
    id: root

    property list<string> fallbacks: []
    property int currentFallbackIndex: 0

    asynchronous: true
    retainWhileLoading: true
    visible: opacity > 0
    opacity: status === Image.Ready ? 1 : 0
    fillMode: Image.PreserveAspectFit

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEnter)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveEmphasizedDecel
        }
    }

    onStatusChanged: {
        if (status === Image.Error && currentFallbackIndex < fallbacks.length) {
            source = fallbacks[currentFallbackIndex]
            currentFallbackIndex += 1
        }
    }
}
