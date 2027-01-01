import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Files context menu (FILES-27, FILES-28, FILES-16; D-267, D-300). A Material 3
// Expressive segmented menu: each separator-delimited group is its own
// surfaceContainerHigh block, small gaps between blocks and large radii only on
// the outer corners. Items are
// [{ id, label, icon, enabled, submenu, separator, checked, danger }]; a
// submenu replaces the list with a Back row (Templates, Scripts, Compress).
// Closes on Esc, click outside or after an action.
Item {
    id: root

    property bool shown: false
    property real anchorX: 0
    property real anchorY: 0
    property var items: []

    signal triggered(string actionId)
    signal dismissed()

    readonly property var groups: {
        var out = []
        var current = []
        var list = items || []
        for (var i = 0; i < list.length; i++) {
            if (!list[i].separator) {
                current.push(list[i])
            } else if (current.length > 0) {
                out.push(current)
                current = []
            }
        }
        if (current.length > 0)
            out.push(current)
        return out
    }
    readonly property real edge: Tokens.filesPadding

    width: Tokens.filesMenuWidth
    height: Math.min(menuColumn.implicitHeight, (parent ? parent.height : 480) - edge * 2)
    visible: shown
    z: 2000
    x: Math.max(edge, Math.min((parent ? parent.width : 0) - width - edge, anchorX))
    y: Math.max(edge, Math.min((parent ? parent.height : 0) - height - edge, anchorY))
    transformOrigin: Item.TopLeft
    focus: shown
    Keys.onEscapePressed: root.dismissed()

    onShownChanged: if (shown) popIn.restart()
    ParallelAnimation {
        id: popIn
        NumberAnimation {
            target: root
            property: "scale"
            from: 0.9
            to: 1
            duration: Theme.motion(Tokens.durationFastSpatial)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveFastSpatial
        }
        NumberAnimation {
            target: root
            property: "opacity"
            from: 0
            to: 1
            duration: Theme.motion(Tokens.durationEffects)
        }
    }

    Rectangle {
        id: shadowShape
        anchors.fill: parent
        radius: Tokens.radiusNormal
        color: Theme.c.colSurfaceContainerLow
    }
    StyledRectangularShadow { target: shadowShape; z: -1 }

    Flickable {
        anchors.fill: parent
        contentHeight: menuColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: menuColumn
            width: parent.width
            spacing: Tokens.filesMenuGroupGap

            Repeater {
                model: root.groups

                delegate: Rectangle {
                    id: group
                    required property var modelData
                    required property int index
                    readonly property real topRadius: index === 0
                        ? Tokens.radiusNormal : Tokens.radiusUnsharpenMore
                    readonly property real bottomRadius: index === root.groups.length - 1
                        ? Tokens.radiusNormal : Tokens.radiusUnsharpenMore

                    width: menuColumn.width
                    height: rows.implicitHeight + Tokens.gapSmall * 2
                    color: Theme.c.colSurfaceContainerHigh
                    topLeftRadius: topRadius
                    topRightRadius: topRadius
                    bottomLeftRadius: bottomRadius
                    bottomRightRadius: bottomRadius

                    Column {
                        id: rows
                        x: Tokens.gapSmall
                        y: Tokens.gapSmall
                        width: parent.width - Tokens.gapSmall * 2

                        Repeater {
                            model: group.modelData
                            delegate: RippleButton {
                                id: row
                                required property var modelData
                                readonly property color ink: modelData.danger ? Theme.c.colError
                                    : toggled ? Theme.c.colOnSecondaryContainer
                                    : Theme.c.colOnSurface

                                width: rows.width
                                padding: 0
                                implicitHeight: Tokens.filesMenuRowHeight
                                buttonRadius: Tokens.radiusSmall
                                enabled: modelData.enabled !== false
                                toggled: !!modelData.checked
                                colBackground: Tokens.withAlpha(Theme.c.colLayer3Hover, 0)
                                colBackgroundHover: Theme.c.colLayer3Hover
                                colRipple: Theme.c.colLayer3Active
                                colBackgroundToggled: Theme.c.colSecondaryContainer
                                colBackgroundToggledHover: Theme.c.colSecondaryContainerHover
                                colRippleToggled: Theme.c.colSecondaryContainerActive
                                // Deferred: acting rebuilds the menu, which would
                                // destroy this row inside its own release handler.
                                onClicked: {
                                    var id = String(modelData.id || "")
                                    Qt.callLater(function () { root.triggered(id) })
                                }

                                contentItem: Item {
                                    MaterialSymbol {
                                        id: symbol
                                        x: Tokens.gapMedium
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: String(row.modelData.icon || "")
                                        fill: row.toggled ? 1 : 0
                                        iconSize: Tokens.iconSize
                                        color: row.modelData.danger || row.toggled
                                            ? row.ink : Theme.c.colOnSurfaceVariant
                                    }
                                    StyledText {
                                        anchors.left: symbol.right
                                        anchors.leftMargin: Tokens.filesCardPadding
                                        anchors.right: trailing.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: String(row.modelData.label || "")
                                        elide: Text.ElideRight
                                        color: row.ink
                                    }
                                    MaterialSymbol {
                                        id: trailing
                                        anchors.right: parent.right
                                        anchors.rightMargin: Tokens.gapMedium
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: row.toggled ? "check"
                                            : String(row.modelData.submenu || "") !== ""
                                                ? "chevron_right" : ""
                                        iconSize: Tokens.iconSize
                                        color: row.toggled ? row.ink : Theme.c.colSubtext
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
