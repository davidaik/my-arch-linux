import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Rail expand/collapse button — dots-hyprland NavigationRailExpandButton
// (D-193, D-219). 40 px circle; rotates to point menu/menu_open and toggles
// the parent rail's `expanded` property (dots behaviour). `toggleRequested`
// is emitted as well so a caller can drive an external `railExpanded` state.
RippleButton {
    id: root

    // Reflect the parent rail's expanded state (dots binds `parent.expanded`).
    property bool expanded: parent && parent.expanded !== undefined
        ? parent.expanded : false
    // Dots toggles `parent.expanded`; keep that. Set false to let a caller
    // own the state through onToggleRequested instead.
    property bool toggleParent: true
    signal toggleRequested()

    Layout.alignment: Qt.AlignLeft
    implicitWidth: Tokens.settingsRailExpandSize
    implicitHeight: Tokens.settingsRailExpandSize
    Layout.leftMargin: 8
    buttonRadius: Tokens.radiusFull
    downAction: () => {
        if (root.toggleParent && parent && parent.expanded !== undefined)
            parent.expanded = !parent.expanded
        root.toggleRequested()
    }

    rotation: root.expanded ? 0 : -180
    Behavior on rotation {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }

    contentItem: MaterialSymbol {
        anchors.centerIn: parent
        iconSize: Tokens.settingsRailIconSize
        color: Theme.c.colOnLayer1
        text: root.expanded ? "menu_open" : "menu"
    }
}
