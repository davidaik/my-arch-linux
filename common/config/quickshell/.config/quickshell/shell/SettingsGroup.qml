import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Titled group of joined SettingsRow items (D-316). `foldable` groups open and
// close from their header. While searching, only matching rows are shown and
// the title links to the page.
ColumnLayout {
    id: group

    property string title: ""
    property string icon: ""
    property string description: ""
    property bool foldable: false
    property bool open: false
    // Changed where the surface behind has the colour of the rows (dialogs).
    property color rowColor: Theme.c.colSettingsRow
    // An unavailable group is hidden; a search still finds its rows, disabled,
    // with the reason.
    property bool available: true
    property string unavailableText: ""
    property alias preview: previewSlot.data
    default property alias rows: rowsColumn.data

    readonly property var holder: parent
    readonly property var page: holder && holder.settingsPage ? holder.settingsPage : null
    readonly property string query: page ? page.query : ""
    readonly property bool searching: query !== ""
    readonly property bool expanded: searching || !foldable || open
    readonly property var shownRows: {
        var out = []
        for (var i = 0; i < rowsColumn.children.length; i++) {
            var row = rowsColumn.children[i]
            if (row.settingsRow === true && row.shown)
                out.push(row)
        }
        return out
    }
    readonly property int matchCount: searching ? shownRows.length : 0

    visible: searching ? matchCount > 0 : available
    Layout.fillWidth: true
    spacing: Tokens.settingsGroupGap

    StyledText {
        visible: !group.searching && !group.foldable && group.title !== ""
        Layout.leftMargin: Tokens.settingsItemPadX
        Layout.bottomMargin: 8
        text: group.title
        color: Theme.c.colPrimary
        font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
        font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
    }

    MorphButton {
        visible: group.searching
        Layout.bottomMargin: 4
        implicitHeight: Tokens.settingsControlHeight
        implicitWidth: linkRow.implicitWidth + Tokens.settingsItemPadX + 12
        color: "transparent"
        contentColor: Theme.c.colPrimary
        onClicked: group.page.openRequested(group)

        RowLayout {
            id: linkRow
            x: Tokens.settingsItemPadX
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Icon {
                name: group.page ? group.page.icon : ""
                color: Theme.c.colPrimary
            }
            StyledText {
                text: (group.page ? group.page.title : "") + " › " + group.title
                color: Theme.c.colPrimary
                font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
            }
            Icon {
                name: "arrow_forward"
                color: Theme.c.colPrimary
            }
        }
    }

    Rectangle {
        id: foldHeader
        visible: group.foldable && !group.searching
        Layout.fillWidth: true
        implicitHeight: Math.max(72, foldRow.implicitHeight + 2 * Tokens.settingsItemPadY)
        topLeftRadius: Tokens.settingsGroupRadius
        topRightRadius: Tokens.settingsGroupRadius
        bottomLeftRadius: group.open ? Tokens.settingsGroupInnerRadius : Tokens.settingsGroupRadius
        bottomRightRadius: bottomLeftRadius
        color: group.rowColor

        Behavior on bottomLeftRadius {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }

        StateLayer {
            hovered: foldMouse.containsMouse
            pressed: foldMouse.pressed
        }

        RowLayout {
            id: foldRow
            anchors {
                left: parent.left
                right: parent.right
                leftMargin: 14
                rightMargin: 20
                verticalCenter: parent.verticalCenter
            }
            spacing: Tokens.settingsItemGap

            Rectangle {
                implicitWidth: 44
                implicitHeight: 44
                radius: group.open ? 14 : 22
                color: group.open ? Theme.c.colPrimary : Theme.c.colSecondaryContainer

                Behavior on radius {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationFastSpatial)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                    }
                }
                Behavior on color {
                    ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                }

                Icon {
                    anchors.centerIn: parent
                    name: group.icon
                    size: 22
                    color: group.open ? Theme.c.colOnPrimary : Theme.c.colOnSecondaryContainer
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: group.title
                    wrapMode: Text.Wrap
                    color: Theme.c.colOnSurface
                    font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                    font.variableAxes: ({ "wght": Tokens.weightEmphasized, "wdth": 100 })
                }
                StyledText {
                    Layout.fillWidth: true
                    text: group.description
                    wrapMode: Text.Wrap
                    color: Theme.c.colOnSurfaceVariant
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall - 1)
                }
            }
            Icon {
                name: "keyboard_arrow_down"
                size: Tokens.iconSizeLarge
                color: Theme.c.colOnSurface
                rotation: group.open ? 180 : 0

                Behavior on rotation {
                    NumberAnimation {
                        duration: Theme.motion(Tokens.durationFastSpatial)
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                    }
                }
            }
        }
        MouseArea {
            id: foldMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: group.open = !group.open
        }
    }

    Item {
        id: previewSlot
        visible: !group.searching && children.length > 0
        Layout.fillWidth: true
        Layout.bottomMargin: 6
        implicitHeight: childrenRect.height
    }

    // Clips the rows while the group opens and closes.
    Item {
        id: rowsClip
        Layout.fillWidth: true
        implicitHeight: group.expanded ? rowsColumn.implicitHeight : 0
        // Not by height alone: a hidden layout does not measure its rows again.
        visible: group.expanded || implicitHeight > 0
        clip: group.foldable

        Behavior on implicitHeight {
            enabled: group.foldable && !group.searching
            NumberAnimation {
                duration: Theme.motion(Tokens.durationResize)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveEmphasizedDecel
            }
        }

        ColumnLayout {
            id: rowsColumn
            readonly property var settingsGroup: group

            width: parent.width
            spacing: Tokens.settingsGroupGap
        }
    }

    component StateLayer: Rectangle {
        property bool hovered: false
        property bool pressed: false

        anchors.fill: parent
        topLeftRadius: foldHeader.topLeftRadius
        topRightRadius: foldHeader.topRightRadius
        bottomLeftRadius: foldHeader.bottomLeftRadius
        bottomRightRadius: foldHeader.bottomRightRadius
        color: Theme.c.colOnSurface
        opacity: pressed ? Tokens.statePressOpacity : (hovered ? Tokens.stateHoverOpacity : 0)
    }
}
