import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Material 3 Expressive dropdown (D-208, D-316, D-345): a rounded 48 px field
// showing the current value; clicking opens a menu under it, in the look of
// the Files context menu, with a filter box and a scrollable list of options.
// Set `filterable` to false for a short list: no filter box. Options are plain
// strings (or {label, value} objects); controlled via `value` +
// selected(value). Up, Down and Enter pick an option, Esc closes.
Item {
    id: root

    property var options: []
    property var value: ""
    property string placeholder: ""
    property int maxPopupHeight: 360
    property bool filterable: true
    property string filterText: ""

    readonly property bool hovered: fieldMouse.containsMouse || popup.opened
    readonly property var normalizedOptions: {
        var out = []
        var src = root.options || []
        for (var i = 0; i < src.length; i++) {
            var o = src[i]
            if (o && typeof o === "object")
                out.push({ label: String(o.label !== undefined ? o.label : o.value),
                    value: String(o.value !== undefined ? o.value : o.label) })
            else
                out.push({ label: String(o), value: String(o) })
        }
        return out
    }
    readonly property var filteredOptions: {
        var q = String(root.filterText || "").trim().toLowerCase()
        var src = root.normalizedOptions
        if (q === "")
            return src
        var out = []
        for (var i = 0; i < src.length; i++) {
            if (src[i].label.toLowerCase().indexOf(q) >= 0)
                out.push(src[i])
        }
        return out
    }
    readonly property string displayText: {
        for (var i = 0; i < normalizedOptions.length; i++) {
            if (normalizedOptions[i].value === String(root.value))
                return normalizedOptions[i].label
        }
        return String(root.value || "")
    }
    readonly property int rowHeight: Tokens.touchTarget
    readonly property int filterHeight: filterable
        ? Tokens.touchTarget + Tokens.gapSmall : 0
    readonly property int listHeight: Math.max(rowHeight,
        Math.min(maxPopupHeight - filterHeight - popup.padding * 2,
            filteredOptions.length * (rowHeight + Tokens.gapTiny) - Tokens.gapTiny))

    signal selected(var value)

    implicitWidth: 240
    implicitHeight: Tokens.settingsActionHeight

    function openPopup() {
        root.filterText = ""
        filterInput.text = ""
        popup.open()
        listView.currentIndex = root.filteredOptions.findIndex(
            option => option.value === String(root.value))
        if (listView.currentIndex >= 0)
            listView.positionViewAtIndex(listView.currentIndex, ListView.Center)
        Qt.callLater(() => (root.filterable ? filterInput : listView).forceActiveFocus())
    }

    // Deferred: saving can rebuild the options, which would destroy the
    // clicked row inside its own release handler.
    function choose(value) {
        popup.close()
        Qt.callLater(() => root.selected(value))
    }

    function handleKey(event) {
        if (event.key === Qt.Key_Down) {
            listView.incrementCurrentIndex()
        } else if (event.key === Qt.Key_Up) {
            listView.decrementCurrentIndex()
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            var option = root.filteredOptions[listView.currentIndex]
            if (option)
                root.choose(option.value)
        } else {
            return
        }
        event.accepted = true
    }

    Rectangle {
        anchors.fill: parent
        radius: Tokens.settingsFieldRadius
        color: Theme.c.colSettingsField
        border.width: popup.opened ? 2 : 0
        border.color: Theme.c.colPrimary

        // Hover tint and ripple like the buttons: the field is clicked, not
        // typed in, so it has no hover outline (D-345).
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Theme.c.colOnSurface
            opacity: fieldMouse.containsMouse ? Tokens.stateHoverOpacity : 0

            Behavior on opacity {
                NumberAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }
        }

        Ripple {
            id: fieldRipple
            anchors.fill: parent
            radius: parent.radius
            color: Tokens.withAlpha(Theme.c.colOnSurface, Tokens.statePressOpacity)
        }

        Text {
            anchors.left: parent.left
            anchors.leftMargin: Tokens.gapLarge
            anchors.right: chevron.left
            anchors.rightMargin: Tokens.gapSmall
            anchors.verticalCenter: parent.verticalCenter
            text: root.displayText !== "" ? root.displayText : root.placeholder
            elide: Text.ElideRight
            color: root.displayText !== "" ? Theme.c.colOnSurface : Theme.c.colSubtext
            font.family: Tokens.fontMain
            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            font.weight: Tokens.weightBody
            textFormat: Text.PlainText
        }

        Icon {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: Tokens.gapMedium
            anchors.verticalCenter: parent.verticalCenter
            name: "expand_more"
            size: Tokens.iconSize
            color: Theme.c.colSubtext
            rotation: popup.opened ? 180 : 0

            Behavior on rotation {
                NumberAnimation {
                    duration: Theme.motion(Tokens.durationEffects)
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Tokens.curveExpressiveEffects
                }
            }
        }

        MouseArea {
            id: fieldMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: root.enabled
            cursorShape: Qt.PointingHandCursor
            onPressed: (mouse) => fieldRipple.fire(mouse.x, mouse.y)
            onReleased: fieldRipple.release()
            onCanceled: fieldRipple.release()
            onClicked: {
                if (popup.opened)
                    popup.close()
                else
                    root.openPopup()
            }
        }
    }

    Popup {
        id: popup
        x: 0
        y: root.height + Tokens.gapTiny * 2
        width: root.width
        height: root.filterHeight + root.listHeight + padding * 2
        padding: Tokens.gapSmall
        // Keeps the list inside the window near the bottom.
        margins: Tokens.gapSmall
        modal: false
        focus: true
        transformOrigin: Popup.Top
        // A press on the field itself is left to the field, which closes it.
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

        enter: Transition {
            NumberAnimation {
                property: "scale"
                from: 0.9
                to: 1
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: Theme.motion(Tokens.durationEffects)
            }
        }
        exit: Transition {
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: Theme.motion(Tokens.durationEffects)
            }
        }

        background: Item {
            StyledRectangularShadow { target: menuSurface }
            Rectangle {
                id: menuSurface
                anchors.fill: parent
                radius: Tokens.radiusNormal
                color: Theme.c.colSurfaceContainerHighest
            }
        }

        contentItem: ColumnLayout {
            id: popupColumn
            spacing: Tokens.gapSmall

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Tokens.touchTarget
                visible: root.filterable
                radius: Tokens.radiusSmall
                color: Theme.c.colSurfaceContainer
                border.width: filterInput.activeFocus ? 2 : 0
                border.color: Theme.c.colPrimary

                Icon {
                    id: filterIcon
                    anchors.left: parent.left
                    anchors.leftMargin: Tokens.gapMedium
                    anchors.verticalCenter: parent.verticalCenter
                    name: "search"
                    size: Tokens.iconSize
                    color: Theme.c.colSubtext
                }

                TextInput {
                    id: filterInput
                    anchors.left: filterIcon.right
                    anchors.leftMargin: Tokens.gapSmall
                    anchors.right: parent.right
                    anchors.rightMargin: Tokens.gapSmall
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.c.colOnSurface
                    selectionColor: Theme.c.colSecondaryContainer
                    selectedTextColor: Theme.c.colOnSecondaryContainer
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightBody
                    selectByMouse: true
                    clip: true
                    onTextChanged: {
                        root.filterText = text
                        listView.currentIndex = text === "" ? -1 : 0
                    }
                    Keys.onEscapePressed: popup.close()
                    Keys.onPressed: (event) => root.handleKey(event)
                }

                Text {
                    visible: filterInput.text.length === 0
                    anchors.left: filterIcon.right
                    anchors.leftMargin: Tokens.gapSmall
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Filter…"
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }

            ListView {
                id: listView
                Layout.fillWidth: true
                Layout.preferredHeight: root.listHeight
                clip: true
                spacing: Tokens.gapTiny
                model: root.filteredOptions
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: StyledScrollBar {}

                Keys.onPressed: (event) => root.handleKey(event)

                delegate: RippleButton {
                    id: optionRow
                    required property var modelData
                    required property int index
                    readonly property color ink: toggled
                        ? Theme.c.colOnSecondaryContainer : Theme.c.colOnSurface

                    width: ListView.view.width
                    padding: 0
                    implicitHeight: root.rowHeight
                    buttonRadius: Tokens.radiusSmall
                    toggled: modelData.value === String(root.value)
                    // The row reached with the arrow keys looks hovered.
                    colBackground: ListView.isCurrentItem ? Theme.c.colLayer4Hover
                        : Tokens.withAlpha(Theme.c.colLayer4Hover, 0)
                    colBackgroundHover: Theme.c.colLayer4Hover
                    colRipple: Theme.c.colLayer4Active
                    colBackgroundToggled: Theme.c.colSecondaryContainer
                    colBackgroundToggledHover: Theme.c.colSecondaryContainerHover
                    colRippleToggled: Theme.c.colSecondaryContainerActive
                    onClicked: root.choose(modelData.value)

                    contentItem: Item {
                        StyledText {
                            anchors.left: parent.left
                            anchors.leftMargin: Tokens.gapMedium
                            anchors.right: check.visible ? check.left : parent.right
                            anchors.rightMargin: check.visible
                                ? Tokens.gapSmall : Tokens.gapMedium
                            anchors.verticalCenter: parent.verticalCenter
                            text: optionRow.modelData.label
                            elide: Text.ElideRight
                            color: optionRow.ink
                        }
                        MaterialSymbol {
                            id: check
                            visible: optionRow.toggled
                            anchors.right: parent.right
                            anchors.rightMargin: Tokens.gapMedium
                            anchors.verticalCenter: parent.verticalCenter
                            text: "check"
                            iconSize: Tokens.iconSize
                            color: optionRow.ink
                        }
                    }
                }

                Text {
                    visible: root.filteredOptions.length === 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: Tokens.gapLarge
                    text: "No matches"
                    color: Theme.c.colSubtext
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightBody
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
