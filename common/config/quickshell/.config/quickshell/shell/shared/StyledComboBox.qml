import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Material 3 combo box — dots-hyprland StyledComboBox (D-219).
// Secondary-container pill with an optional leading symbol and a rotating
// down chevron; the popup is a layer-1-high card of 40 px rows.
ComboBox {
    id: root

    property string buttonIcon: ""
    property real buttonRadius: height / 2
    property color colBackground: Theme.c.colSecondaryContainer
    property color colBackgroundHover: Theme.c.colSecondaryContainerHover
    property color colBackgroundActive: Theme.c.colSecondaryContainerActive

    implicitHeight: 40
    Layout.fillWidth: true

    background: Rectangle {
        radius: root.buttonRadius
        color: (root.down && !root.popup.visible)
            ? root.colBackgroundActive
            : root.hovered ? root.colBackgroundHover : root.colBackground

        Behavior on color {
            ColorAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            cursorShape: Qt.PointingHandCursor
        }
    }

    indicator: MaterialSymbol {
        x: root.width - width - 16
        y: root.height / 2 - height / 2
        text: "keyboard_arrow_down"
        iconSize: Tokens.fontSizeLarger
        color: Theme.c.colOnSecondaryContainer
        rotation: root.popup.visible ? 180 : 0

        Behavior on rotation {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationEffects)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveEffects
            }
        }
    }

    contentItem: Item {
        implicitWidth: buttonLayout.implicitWidth
        implicitHeight: buttonLayout.implicitHeight

        RowLayout {
            id: buttonLayout
            anchors.fill: parent
            spacing: 8
            anchors.leftMargin: 16
            anchors.rightMargin: 16

            Loader {
                Layout.alignment: Qt.AlignVCenter
                active: root.buttonIcon.length > 0
                    || (root.currentIndex >= 0 && typeof root.model[root.currentIndex] === "object"
                        && root.model[root.currentIndex]
                        && root.model[root.currentIndex].icon)
                visible: active
                sourceComponent: MaterialSymbol {
                    text: {
                        if (root.currentIndex >= 0
                            && typeof root.model[root.currentIndex] === "object"
                            && root.model[root.currentIndex]
                            && root.model[root.currentIndex].icon)
                            return root.model[root.currentIndex].icon
                        return root.buttonIcon
                    }
                    iconSize: Tokens.fontSizeLarger
                    color: Theme.c.colOnSecondaryContainer
                }
            }

            StyledText {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                color: Theme.c.colOnSecondaryContainer
                text: root.displayText
                elide: Text.ElideRight
            }
        }
    }

    delegate: ItemDelegate {
        id: itemDelegate
        width: ListView.view ? ListView.view.width : root.width
        implicitHeight: 40

        required property var model
        required property int index

        readonly property bool isCurrent: root.currentIndex === index
        readonly property color itemColor: {
            if (isCurrent) {
                if (down)
                    return Theme.c.colSecondaryContainerActive
                if (hovered)
                    return Theme.c.colSecondaryContainerHover
                return Theme.c.colSecondaryContainer
            }
            if (down)
                return Theme.c.colLayer3Active
            if (hovered)
                return Theme.c.colLayer3Hover
            return Tokens.withAlpha(Theme.c.colLayer3, 0)
        }
        readonly property color colText: isCurrent
            ? Theme.c.colOnSecondaryContainer : Theme.c.colOnLayer3

        background: Rectangle {
            anchors.fill: parent
            radius: Tokens.radiusSmall
            color: itemDelegate.itemColor

            Behavior on color {
                ColorAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveEffects
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                cursorShape: Qt.PointingHandCursor
            }
        }

        contentItem: RowLayout {
            spacing: 8
            anchors.leftMargin: 12
            anchors.rightMargin: 12

            Loader {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: Tokens.fontSizeLarger
                active: typeof itemDelegate.model === "object"
                    && itemDelegate.model && itemDelegate.model.icon
                    && itemDelegate.model.icon.length > 0
                visible: active
                sourceComponent: Item {
                    implicitWidth: icon.implicitWidth
                    implicitHeight: Tokens.fontSizeLarger

                    MaterialSymbol {
                        id: icon
                        anchors.centerIn: parent
                        text: itemDelegate.model && itemDelegate.model.icon
                            ? itemDelegate.model.icon : ""
                        iconSize: Tokens.fontSizeLarger
                        color: itemDelegate.colText
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                Layout.preferredHeight: Tokens.fontSizeLarger
                color: itemDelegate.colText
                text: itemDelegate.model && root.textRole
                    ? itemDelegate.model[root.textRole] : String(itemDelegate.model)
                elide: Text.ElideRight
            }
        }
    }

    popup: Popup {
        y: root.height + 4
        width: root.width
        height: Math.min(listView.contentHeight + topPadding + bottomPadding, 300)
        padding: 8

        background: Item {
            StyledRectangularShadow {
                target: popupBackground
            }

            Rectangle {
                id: popupBackground
                anchors.fill: parent
                radius: Tokens.radiusNormal
                color: Theme.c.m3surfaceContainerHigh
            }
        }

        contentItem: StyledListView {
            id: listView
            clip: true
            implicitHeight: contentHeight
            spacing: 2
            model: root.popup.visible ? root.delegateModel : null
            currentIndex: root.highlightedIndex
        }
    }
}
