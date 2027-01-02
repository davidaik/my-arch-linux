import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Search field of both launcher styles, with every key of the launcher
// (LAUNCH-3, LAUNCH-10, LAUNCH-12).
TextInput {
    id: input

    required property var model
    property string placeholder: ""
    property color placeholderColor: Theme.c.colOnSurfaceVariant

    clip: true
    focus: true
    selectByMouse: true
    readOnly: !model.active
    verticalAlignment: TextInput.AlignVCenter
    renderType: Text.NativeRendering
    color: Theme.c.colOnSurface
    selectionColor: Theme.c.colPrimary
    selectedTextColor: Theme.c.colOnPrimary
    font.family: Tokens.fontMain
    Accessible.name: "Search apps"

    // Buttons and keys change the query too.
    text: model.query
    onTextEdited: model.query = text
    Connections {
        target: input.model
        function onQueryChanged() {
            if (input.text !== input.model.query)
                input.text = input.model.query
        }
        function onActiveChanged() {
            if (input.model.active)
                input.forceActiveFocus()
        }
    }
    Component.onCompleted: if (model.active) forceActiveFocus()

    StyledText {
        anchors.fill: parent
        visible: input.text === ""
        text: input.placeholder
        color: input.placeholderColor
        elide: Text.ElideRight
        font: input.font
    }

    onAccepted: {
        if (model.menuEntry)
            model.runMenuRow(model.menuIndex)
        else
            model.activate(model.selectedEntry)
    }

    Keys.onDownPressed: model.moveSelection(1)
    Keys.onUpPressed: model.moveSelection(-1)
    Keys.onLeftPressed: (event) => event.accepted = model.moveSideways(-1)
    Keys.onRightPressed: (event) => event.accepted = model.moveSideways(1)
    Keys.onEscapePressed: model.dismiss()
    Keys.onMenuPressed: model.openSelectedMenu()
    Keys.onPressed: (event) => {
        event.accepted = true
        var control = event.modifiers & Qt.ControlModifier
        // Home and End stay with the text while there is any.
        var ends = model.browsing || control
        switch (event.key) {
        case Qt.Key_PageDown:
            model.movePage(1)
            return
        case Qt.Key_PageUp:
            model.movePage(-1)
            return
        case Qt.Key_Home:
            if (!ends)
                break
            if (!model.menuEntry)
                model.select(model.showRecent, 0)
            return
        case Qt.Key_End:
            if (!ends)
                break
            if (!model.menuEntry && model.results.length > 0)
                model.select(false, model.results.length - 1)
            return
        case Qt.Key_F10:
            if (!(event.modifiers & Qt.ShiftModifier))
                break
            model.openSelectedMenu()
            return
        case Qt.Key_Tab:
        case Qt.Key_Backtab:
            // Ctrl+Tab goes through the categories; Tab completes the first
            // result, or the selected app while there is no text (dots SearchBar).
            if (control) {
                if (model.browsing)
                    model.moveCategory(event.key === Qt.Key_Tab ? 1 : -1)
            } else if (event.key === Qt.Key_Tab) {
                var first = model.browsing ? model.selectedEntry : model.results[0]
                if (first)
                    model.query = String(first.name || "")
            }
            return
        case Qt.Key_Backspace:
            // Leaves the list of open windows, which has no prefix to delete.
            if (!model.windowMode || input.text !== "")
                break
            model.windowMode = false
            return
        case Qt.Key_Delete:
            // dots SearchItem: Shift+Delete deletes a clipboard entry.
            var action = (model.selectedEntry?.actions || []).find(item => item.name === "Delete")
            if (event.modifiers !== Qt.ShiftModifier || !action)
                break
            action.execute()
            return
        }
        event.accepted = false
    }
}
