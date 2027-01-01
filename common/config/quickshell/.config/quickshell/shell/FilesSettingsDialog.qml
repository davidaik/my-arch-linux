import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "shared"
import "shared/Tokens.js" as Tokens

// Files settings dialog — lives inside the Files window (FILES-56, D-282) and
// writes ShellSettings / settings.json (D-283): window mode, default view, click policy,
// sort + folders-first, hidden files, date format, sidebar sections,
// thumbnails, preview pane, confirmations, terminal command, list columns and
// grid captions.
WindowDialog {
    id: root

    signal defaultViewSelected(string view)

    anchors.fill: parent
    icon: "settings"
    title: Translation.tr("Files settings")
    dialogWidth: 620
    dialogHeight: 660

    ScrollView {
        id: scroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: availableWidth

        ColumnLayout {
            width: scroll.availableWidth
            spacing: Tokens.gapSmall

            // --- Window (D-303) -------------------------------------------
            StyledText {
                text: Translation.tr("Window mode")
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                color: Theme.c.colSubtext
            }
            ConfigSelectionArray {
                options: [
                    { value: "tiling", label: Translation.tr("Tiling"), icon: "view_quilt" },
                    { value: "floating", label: Translation.tr("Floating"), icon: "picture_in_picture" }
                ]
                currentValue: ShellSettings.filesWindowMode
                onSelected: (value) => ShellSettings.setFilesSetting("filesWindowMode", value)
            }

            // --- View -------------------------------------------------
            StyledText {
                text: Translation.tr("Default view")
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                color: Theme.c.colSubtext
            }
            ConfigSelectionArray {
                options: [
                    { value: "grid", label: Translation.tr("Grid"), icon: "grid_view" },
                    { value: "list", label: Translation.tr("List"), icon: "view_list" }
                ]
                currentValue: ShellSettings.filesDefaultView
                onSelected: (value) => {
                    ShellSettings.setFilesSetting("filesDefaultView", value)
                    // The last used view wins on the next launch, so a new
                    // default also becomes the current view (D-307).
                    root.defaultViewSelected(value)
                }
            }

            // --- Icons (D-301) --------------------------------------------
            StyledText {
                text: Translation.tr("File and folder icons")
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                color: Theme.c.colSubtext
            }
            ConfigSelectionArray {
                options: [
                    { value: "default", label: Translation.tr("Default"), icon: "interests" },
                    { value: "system", label: Translation.tr("System icons"), icon: "folder" }
                ]
                currentValue: ShellSettings.filesIconStyle
                onSelected: (value) => ShellSettings.setFilesSetting("filesIconStyle", value)
            }

            StyledText {
                text: Translation.tr("Click policy")
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                color: Theme.c.colSubtext
            }
            ConfigSelectionArray {
                options: [
                    { value: "double", label: Translation.tr("Double-click opens"), icon: "ads_click" },
                    { value: "single", label: Translation.tr("Single-click opens"), icon: "touch_app" }
                ]
                currentValue: ShellSettings.filesSingleClickOpen ? "single" : "double"
                onSelected: (value) => ShellSettings.setFilesSetting("filesSingleClickOpen", value === "single")
            }

            StyledText {
                text: Translation.tr("Sort")
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                color: Theme.c.colSubtext
            }
            ConfigSelectionArray {
                options: [
                    { value: "name", label: Translation.tr("Name"), icon: "sort_by_alpha" },
                    { value: "modified", label: Translation.tr("Modified"), icon: "schedule" },
                    { value: "size", label: Translation.tr("Size"), icon: "data_usage" },
                    { value: "type", label: Translation.tr("Type"), icon: "category" }
                ]
                currentValue: ShellSettings.filesSortKey
                onSelected: (value) => ShellSettings.setFilesSetting("filesSortKey", value)
            }
            ConfigSwitch {
                icon: "arrow_downward"
                text: Translation.tr("Reverse sort order")
                checked: ShellSettings.filesSortReverse
                onToggled: (value) => ShellSettings.setFilesSetting("filesSortReverse", value)
            }
            ConfigSwitch {
                icon: "folder"
                text: Translation.tr("Folders first")
                checked: ShellSettings.filesFoldersFirst
                onToggled: (value) => ShellSettings.setFilesSetting("filesFoldersFirst", value)
            }
            ConfigSwitch {
                icon: "visibility_off"
                text: Translation.tr("Show hidden files")
                checked: ShellSettings.filesShowHidden
                onToggled: (value) => ShellSettings.setFilesSetting("filesShowHidden", value)
            }

            StyledText {
                text: Translation.tr("Date format")
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                color: Theme.c.colSubtext
            }
            ConfigSelectionArray {
                options: [
                    { value: "iso", label: Translation.tr("ISO"), icon: "event" },
                    { value: "short", label: Translation.tr("Short"), icon: "calendar_month" },
                    { value: "relative", label: Translation.tr("Relative"), icon: "history" }
                ]
                currentValue: ShellSettings.filesDateFormat
                onSelected: (value) => ShellSettings.setFilesSetting("filesDateFormat", value)
            }

            // --- Sidebar sections (Q-07) --------------------------------
            StyledText {
                text: Translation.tr("Sidebar sections")
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                color: Theme.c.colSubtext
            }
            ConfigSwitch {
                icon: "home"
                text: Translation.tr("Home")
                checked: ShellSettings.filesSidebarHome
                onToggled: (value) => ShellSettings.setFilesSetting("filesSidebarHome", value)
            }
            ConfigSwitch {
                icon: "folder"
                text: Translation.tr("Places")
                checked: ShellSettings.filesSidebarXdg
                onToggled: (value) => ShellSettings.setFilesSetting("filesSidebarXdg", value)
            }
            ConfigSwitch {
                icon: "bookmark"
                text: Translation.tr("Bookmarks")
                checked: ShellSettings.filesSidebarBookmarks
                onToggled: (value) => ShellSettings.setFilesSetting("filesSidebarBookmarks", value)
            }
            ConfigSwitch {
                icon: "star"
                text: Translation.tr("Starred")
                checked: ShellSettings.filesSidebarStarred
                onToggled: (value) => ShellSettings.setFilesSetting("filesSidebarStarred", value)
            }
            ConfigSwitch {
                icon: "history"
                text: Translation.tr("Recent")
                checked: ShellSettings.filesSidebarRecent
                onToggled: (value) => ShellSettings.setFilesSetting("filesSidebarRecent", value)
            }
            ConfigSwitch {
                icon: "delete"
                text: Translation.tr("Trash")
                checked: ShellSettings.filesSidebarTrash
                onToggled: (value) => ShellSettings.setFilesSetting("filesSidebarTrash", value)
            }
            ConfigSwitch {
                icon: "usb"
                text: Translation.tr("Devices")
                checked: ShellSettings.filesSidebarDevices
                onToggled: (value) => ShellSettings.setFilesSetting("filesSidebarDevices", value)
            }

            // --- Previews & confirmations -------------------------------
            ConfigSwitch {
                icon: "image"
                text: Translation.tr("Thumbnails")
                checked: ShellSettings.filesThumbnails
                onToggled: (value) => ShellSettings.setFilesSetting("filesThumbnails", value)
            }
            ConfigSwitch {
                icon: "preview"
                text: Translation.tr("Preview pane")
                checked: ShellSettings.filesPreviewPane
                onToggled: (value) => ShellSettings.setFilesSetting("filesPreviewPane", value)
            }
            ConfigSwitch {
                icon: "delete_sweep"
                text: Translation.tr("Confirm move to Trash")
                checked: ShellSettings.filesConfirmTrash
                onToggled: (value) => ShellSettings.setFilesSetting("filesConfirmTrash", value)
            }
            ConfigSwitch {
                icon: "dangerous"
                text: Translation.tr("Confirm permanent delete")
                checked: ShellSettings.filesConfirmDelete
                onToggled: (value) => ShellSettings.setFilesSetting("filesConfirmDelete", value)
            }
            ConfigSwitch {
                icon: "delete_forever"
                text: Translation.tr("Confirm empty Trash")
                checked: ShellSettings.filesConfirmEmptyTrash
                onToggled: (value) => ShellSettings.setFilesSetting("filesConfirmEmptyTrash", value)
            }

            // --- Terminal -------------------------------------------------
            StyledText {
                text: Translation.tr("Terminal command")
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                color: Theme.c.colSubtext
            }
            ToolbarTextField {
                Layout.fillWidth: true
                text: ShellSettings.filesTerminalCommand
                onEditingFinished: ShellSettings.setFilesSetting("filesTerminalCommand", text)
            }

            // --- List columns (D-263) ------------------------------------
            StyledText {
                text: Translation.tr("List columns")
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                color: Theme.c.colSubtext
            }
            Flow {
                Layout.fillWidth: true
                spacing: Tokens.gapSmall
                Repeater {
                    model: [
                        { key: "size", label: Translation.tr("Size") },
                        { key: "modified", label: Translation.tr("Modified") },
                        { key: "type", label: Translation.tr("Type") },
                        { key: "owner", label: Translation.tr("Owner") },
                        { key: "group", label: Translation.tr("Group") },
                        { key: "permissions", label: Translation.tr("Permissions") },
                        { key: "mime", label: Translation.tr("MIME type") },
                        { key: "location", label: Translation.tr("Location") },
                        { key: "accessed", label: Translation.tr("Accessed") },
                        { key: "created", label: Translation.tr("Created") }
                    ]
                    delegate: SelectionGroupButton {
                        required property var modelData
                        required property int index
                        leftmost: index === 0
                        rightmost: index === 9
                        buttonText: String(modelData.label)
                        toggled: (ShellSettings.filesListColumns || []).indexOf(modelData.key) >= 0
                        onClicked: {
                            var cols = (ShellSettings.filesListColumns || []).slice()
                            var pos = cols.indexOf(modelData.key)
                            if (pos >= 0)
                                cols.splice(pos, 1)
                            else
                                cols.push(modelData.key)
                            ShellSettings.setFilesSetting("filesListColumns", cols)
                        }
                    }
                }
            }

            // --- Grid captions (D-264) -----------------------------------
            StyledText {
                text: Translation.tr("Grid captions")
                font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                color: Theme.c.colSubtext
            }
            Flow {
                Layout.fillWidth: true
                spacing: Tokens.gapSmall
                Repeater {
                    model: [
                        { key: "size", label: Translation.tr("Size") },
                        { key: "modified", label: Translation.tr("Modified") }
                    ]
                    delegate: SelectionGroupButton {
                        required property var modelData
                        required property int index
                        leftmost: index === 0
                        rightmost: index === 1
                        buttonText: String(modelData.label)
                        toggled: (ShellSettings.filesGridCaptions || []).indexOf(modelData.key) >= 0
                        onClicked: {
                            var caps = (ShellSettings.filesGridCaptions || []).slice()
                            var pos = caps.indexOf(modelData.key)
                            if (pos >= 0)
                                caps.splice(pos, 1)
                            else
                                caps.push(modelData.key)
                            ShellSettings.setFilesSetting("filesGridCaptions", caps)
                        }
                    }
                }
            }

            Item { Layout.preferredHeight: Tokens.gapMedium }
        }
    }

    actions: [
        DialogButton {
            variant: "filled"
            buttonText: Translation.tr("Done")
            onClicked: root.dismiss()
        }
    ]
}
