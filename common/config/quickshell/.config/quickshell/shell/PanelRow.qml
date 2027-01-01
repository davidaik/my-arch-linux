import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Network or device row of the Wi-Fi and Bluetooth panels (D-340). A click on
// the row runs its main action; `details` is shown below the row while it is
// `expanded`, and `expandable` adds a button for it. Children go to the end of
// the row.
Rectangle {
    id: row

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool first: false
    property bool last: false
    property bool busy: false
    property bool rowEnabled: true
    property bool clickable: true
    property bool expandable: false
    property bool expanded: false
    property Component details: null
    default property alias trailing: trailingSlot.data

    signal clicked()
    signal expandRequested()

    width: parent ? parent.width : 0
    implicitHeight: head.height + detailsClip.height
    topLeftRadius: first ? Tokens.settingsGroupRadius : Tokens.settingsGroupInnerRadius
    topRightRadius: topLeftRadius
    bottomLeftRadius: last ? Tokens.settingsGroupRadius : Tokens.settingsGroupInnerRadius
    bottomRightRadius: bottomLeftRadius
    color: Theme.c.colLayer3Base

    component Spring: NumberAnimation {
        duration: Theme.motion(Tokens.durationFastSpatial)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveExpressiveFastSpatial
    }

    Item {
        id: head
        width: parent.width
        height: Math.max(Tokens.panelRowHeight,
            labels.implicitHeight + Tokens.panelRowPadY * 2)
        opacity: row.rowEnabled || row.busy ? 1 : 0.45

        Rectangle {
            anchors.fill: parent
            topLeftRadius: row.topLeftRadius
            topRightRadius: row.topRightRadius
            bottomLeftRadius: row.expanded ? 0 : row.bottomLeftRadius
            bottomRightRadius: bottomLeftRadius
            color: Theme.c.colOnSurface
            opacity: rowMouse.pressed ? Tokens.statePressOpacity
                : (rowMouse.containsMouse ? Tokens.stateHoverOpacity : 0)
        }
        MouseArea {
            id: rowMouse
            anchors.fill: parent
            enabled: row.clickable && row.rowEnabled
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.clicked()
        }

        Rectangle {
            id: iconBox
            anchors.left: parent.left
            anchors.leftMargin: Tokens.panelRowPadX
            anchors.verticalCenter: parent.verticalCenter
            width: Tokens.panelRowIconBox
            height: width
            radius: row.expanded ? Tokens.panelRowIconRadiusOpen : width / 2
            color: row.expanded ? Theme.c.colPrimary : Theme.c.colSecondaryContainer

            Behavior on radius { Spring {} }
            Behavior on color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }

            Icon {
                anchors.centerIn: parent
                visible: !row.busy
                name: row.icon
                size: Tokens.controlSystemIconSize
                fill: row.expanded ? 1 : 0
                color: row.expanded ? Theme.c.colOnPrimary
                    : Theme.c.colOnSecondaryContainer
            }
            PanelSpinner {
                anchors.centerIn: parent
                visible: row.busy
                color: "transparent"
                shapeColor: row.expanded ? Theme.c.colOnPrimary
                    : Theme.c.colOnSecondaryContainer
            }
        }
        Column {
            id: labels
            anchors.left: iconBox.right
            anchors.leftMargin: Tokens.panelRowGap
            anchors.right: trailingSlot.left
            anchors.rightMargin: Tokens.gapSmall
            anchors.verticalCenter: parent.verticalCenter

            StyledText {
                width: parent.width
                text: row.title
                elide: Text.ElideRight
                color: Theme.c.colOnSurface
                font.family: Tokens.fontMain
                font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                font.variableAxes: ({ "wght": Tokens.weightMedium, "wdth": 100 })
            }
            StyledText {
                visible: text !== ""
                width: parent.width
                text: row.subtitle
                elide: Text.ElideRight
                color: Theme.c.colOnSurfaceVariant
                font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
            }
        }
        Row {
            id: trailingSlot
            anchors.right: expandButton.visible ? expandButton.left : parent.right
            anchors.rightMargin: expandButton.visible ? 0 : Tokens.panelRowPadX
            anchors.verticalCenter: parent.verticalCenter
        }
        MorphButton {
            id: expandButton
            visible: row.expandable
            anchors.right: parent.right
            anchors.rightMargin: Tokens.gapSmall
            anchors.verticalCenter: parent.verticalCenter
            width: Tokens.touchTarget
            height: width
            interactive: row.rowEnabled
            color: "transparent"
            contentColor: Theme.c.colOnSurface
            onClicked: row.expandRequested()

            Icon {
                anchors.centerIn: parent
                name: "keyboard_arrow_down"
                size: Tokens.iconSizeLarge
                color: Theme.c.colOnSurface
                rotation: row.expanded ? 180 : 0

                Behavior on rotation { Spring {} }
            }
        }
    }

    Item {
        id: detailsClip
        anchors.top: head.bottom
        width: parent.width
        height: row.expanded && detailsLoader.item
            ? detailsLoader.item.implicitHeight + Tokens.panelRowPadX : 0
        clip: true

        Behavior on height {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationResize)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveEmphasizedDecel
            }
        }

        Loader {
            id: detailsLoader
            x: Tokens.panelRowPadX
            width: parent.width - Tokens.panelRowPadX * 2
            // Stays until the row has closed.
            active: row.expanded || detailsClip.height > 0
            sourceComponent: row.details
        }
    }
}
