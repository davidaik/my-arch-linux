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
        var q = String(filterInput.text || "").trim().toLowerCase()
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

    signal selected(var value)

    implicitWidth: 240
    implicitHeight: Tokens.settingsTextFieldHeight

    function openPopup() {
        filterInput.text = ""
        popup.open()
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
        height: Math.min(340, popupColumn.implicitHeight + Tokens.gapMedium * 2)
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

                TextInput {
                    id: filterInput
                    anchors.fill: parent
                    anchors.leftMargin: Tokens.gapMedium
                    anchors.rightMargin: Tokens.gapMedium
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.c.colOnLayer1
                    selectionColor: Theme.c.colSecondaryContainer
                    selectedTextColor: Theme.c.colOnSecondaryContainer
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                    font.weight: Tokens.weightBody
                    selectByMouse: true
                    clip: true
                    Keys.onEscapePressed: popup.close()
                    Keys.onDownPressed: listView.incrementCurrentIndex()
                    Keys.onUpPressed: listView.decrementCurrentIndex()
                    Keys.onReturnPressed: {
                        if (listView.currentItem && listView.currentItem.modelData)
                            root.selected(listView.currentItem.modelData.value)
                        popup.close()
                    }
                }

                Text {
                    visible: filterInput.text.length === 0
                    anchors.left: parent.left
                    anchors.leftMargin: Tokens.gapMedium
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
                Layout.fillHeight: true
                clip: true
                spacing: Tokens.gapTiny
                model: root.filteredOptions
                boundsBehavior: Flickable.StopAtBounds
                currentIndex: {
                    var idx = -1
                    for (var i = 0; i < root.filteredOptions.length; i++) {
                        if (root.filteredOptions[i].value === root.value) {
                            idx = i
                            break
                        }
                    }
                    return idx
                }
                ScrollBar.vertical: ScrollBar { }

                delegate: Rectangle {
                    id: optionRow
                    required property var modelData
                    readonly property bool current: optionRow.modelData.value === root.value
                    readonly property bool hovered: optionMouse.containsMouse

                    width: listView.width
                    height: Math.max(Tokens.touchTarget - Tokens.gapTiny,
                        optionText.implicitHeight + Tokens.gapSmall * 2)
                    radius: Tokens.radiusVerySmall
                    color: current
                        ? (hovered ? Theme.c.colPrimaryHover : Theme.c.colPrimary)
                        : (hovered ? Theme.c.colLayer1Hover : "transparent")
                    Behavior on color {
                        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
                    }

                    Text {
                        id: optionText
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
