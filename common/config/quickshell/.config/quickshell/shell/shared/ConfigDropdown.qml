import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Dots-hyprland Material 3 filled dropdown (D-208): a 56 px surface field
// showing the current value with an expand_more chevron; clicking opens a
// popup anchored under the field with a filter box and a scrollable list of
// options. Options are plain strings (or {label, value} objects); controlled
// via `value` + selected(value). Used for the Fonts family fields so the
// family is picked from the installed fonts instead of typed.
Item {
    id: root

    property var options: []
    property var value: ""
    property string placeholder: ""
    property int maxPopupHeight: 360
    property string filterText: ""

    readonly property bool hovered: fieldMouse.containsMouse || popup.visible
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
    readonly property string displayText: String(root.value || "")
    readonly property int rowHeight: Math.max(Tokens.touchTarget,
        Tokens.fontSizeSmall * 2 + Tokens.gapSmall * 3)
    readonly property int listHeight: Math.max(Tokens.touchTarget,
        Math.min(maxPopupHeight - 64, filteredOptions.length * (rowHeight + Tokens.gapTiny)))

    signal selected(var value)

    implicitWidth: 240
    implicitHeight: Tokens.settingsTextFieldHeight

    function openPopup() {
        root.filterText = ""
        filterInput.text = ""
        popup.open()
        var idx = -1
        for (var i = 0; i < root.filteredOptions.length; i++) {
            if (root.filteredOptions[i].value === root.value) {
                idx = i
                break
            }
        }
        if (idx >= 0)
            listView.positionViewAtIndex(idx, ListView.Center)
        Qt.callLater(() => filterInput.forceActiveFocus())
    }

    // Filled field (dots MaterialTextArea geometry: 56 px, 4 px top corners,
    // underline turns primary on focus / outline on hover).
    Rectangle {
        anchors.fill: parent
        topLeftRadius: Tokens.settingsTextFieldRadius
        topRightRadius: Tokens.settingsTextFieldRadius
        bottomLeftRadius: 0
        bottomRightRadius: 0
        color: Theme.c.colSurface
        opacity: root.enabled ? 1 : 0.4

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
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Tokens.borderWidth
            color: popup.visible ? Theme.c.colPrimary
                : (fieldMouse.containsMouse ? Theme.c.colOutline : Theme.c.colOutlineVariant)
            Behavior on color {
                ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
            }
        }

        MouseArea {
            id: fieldMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: root.enabled
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (popup.visible)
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
        height: 36 + Tokens.gapSmall + root.listHeight + Tokens.gapMedium * 2
        padding: Tokens.gapMedium
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        clip: true

        background: Rectangle {
            radius: Tokens.radiusSmall
            color: Theme.c.colSurfaceContainer
            border.width: Tokens.borderWidth
            border.color: Theme.c.colOutlineVariant
        }

        contentItem: ColumnLayout {
            id: popupColumn
            spacing: Tokens.gapSmall

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: Tokens.radiusVerySmall
                color: Theme.c.colLayer1
                border.width: Tokens.borderWidth
                border.color: filterInput.activeFocus ? Theme.c.colPrimary
                    : Theme.c.colLayer1Border

                Icon {
                    id: filterIcon
                    anchors.left: parent.left
                    anchors.leftMargin: Tokens.gapSmall
                    anchors.verticalCenter: parent.verticalCenter
                    name: "search"
                    size: Tokens.fontSizeSmallie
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
                    color: Theme.c.colOnLayer1
                    selectionColor: Theme.c.colSecondaryContainer
                    selectedTextColor: Theme.c.colOnSecondaryContainer
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightBody
                    selectByMouse: true
                    clip: true
                    onTextChanged: root.filterText = text
                    Keys.onEscapePressed: popup.close()
                    Keys.onDownPressed: listView.incrementCurrentIndex()
                    Keys.onUpPressed: listView.decrementCurrentIndex()
                    Keys.onReturnPressed: {
                        if (listView.currentItem && listView.currentItem.modelData)
                            root.selected(listView.currentItem.modelData.value)
                        popup.close()
                    }
                    Keys.onEnterPressed: {
                        if (listView.currentItem && listView.currentItem.modelData)
                            root.selected(listView.currentItem.modelData.value)
                        popup.close()
                    }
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
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                delegate: Rectangle {
                    id: optionRow
                    required property var modelData
                    required property int index
                    readonly property bool current: optionRow.modelData.value === root.value
                    readonly property bool hovered: optionMouse.containsMouse

                    width: listView.width
                    height: root.rowHeight
                    radius: Tokens.radiusVerySmall
                    color: current
                        ? (hovered ? Theme.c.colPrimaryHover : Theme.c.colPrimary)
                        : (hovered ? Theme.c.colLayer1Hover : "transparent")
                    Behavior on color {
                        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: Tokens.gapMedium
                        anchors.rightMargin: Tokens.gapMedium
                        anchors.verticalCenter: parent.verticalCenter
                        text: optionRow.modelData.label
                        elide: Text.ElideRight
                        color: optionRow.current ? Theme.c.colOnPrimary : Theme.c.colOnSurface
                        font.family: Tokens.fontMain
                        font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                        font.weight: Tokens.weightBody
                        textFormat: Text.PlainText
                    }

                    MouseArea {
                        id: optionMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selected(optionRow.modelData.value)
                            popup.close()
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
