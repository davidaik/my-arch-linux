import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import QtCore
import Quickshell.Widgets
import "shared"
import "shared/Tokens.js" as Tokens

// Picture picker of the Settings window (D-338): thumbnails and folders in the
// shared dialog frame (D-335). Call choose(path, callback); the callback gets
// the chosen path and is not called on cancel. A click selects, a double click
// or Enter takes the picture; Backspace goes to the parent folder.
WindowDialog {
    id: root

    property var callback: null
    property string selectedPath: ""
    readonly property string currentPath: toPath(folderModel.folder)
    readonly property var places: [
        { label: Translation.tr("Home"), icon: "home", path: standard(StandardPaths.HomeLocation) },
        { label: Translation.tr("Pictures"), icon: "photo_library",
            path: standard(StandardPaths.PicturesLocation) },
        { label: Translation.tr("Downloads"), icon: "download",
            path: standard(StandardPaths.DownloadLocation) },
        { label: Translation.tr("Wallpapers"), icon: "wallpaper", path: ShellSettings.wallpaperDir }
    ]

    function choose(path, accept) {
        callback = accept
        openFolder(path !== "" ? path.slice(0, path.lastIndexOf("/"))
            : standard(StandardPaths.PicturesLocation))
        selectedPath = path
        show = true
    }
    function openFolder(path) {
        grid.currentIndex = -1
        selectedPath = ""
        folderModel.folder = Tokens.fileUrl(path === "" ? "/" : path)
        grid.forceActiveFocus()
    }
    function showSelected() {
        var index = folderModel.indexOf(Tokens.fileUrl(selectedPath))
        if (index < 0)
            return
        grid.currentIndex = index
        grid.positionViewAtIndex(index, GridView.Center)
    }
    function openParent() {
        if (currentPath !== "/")
            openFolder(currentPath.slice(0, currentPath.lastIndexOf("/")))
    }
    function activate(path, isFolder) {
        if (isFolder) {
            openFolder(path)
        } else {
            selectedPath = path
            accept()
        }
    }
    function accept() {
        if (selectedPath === "")
            return
        show = false
        if (callback)
            callback(selectedPath)
    }
    function standard(location) {
        return toPath(StandardPaths.writableLocation(location))
    }
    function toPath(url) {
        return decodeURIComponent(String(url).replace(/^file:\/\//, ""))
    }

    title: Translation.tr("Choose a picture")
    dialogWidth: 720
    dialogHeight: 640
    initialFocus: grid
    onDismiss: show = false

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.gapMedium

        MorphButton {
            implicitWidth: Tokens.settingsActionHeight
            implicitHeight: Tokens.settingsActionHeight
            color: Theme.c.colSecondaryContainer
            contentColor: Theme.c.colOnSecondaryContainer
            interactive: root.currentPath !== "/"
            opacity: interactive ? 1 : 0.45
            Accessible.role: Accessible.Button
            Accessible.name: Translation.tr("Parent folder")
            onClicked: root.openParent()

            Icon {
                anchors.centerIn: parent
                name: "arrow_upward"
                color: parent.contentColor
            }
        }
        StyledText {
            Layout.fillWidth: true
            text: root.currentPath.slice(root.currentPath.lastIndexOf("/") + 1) || "/"
            elide: Text.ElideMiddle
            color: Theme.c.colOnSurface
            font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
            font.variableAxes: ({ "wght": Tokens.weightMedium, "wdth": 100 })
        }
        Row {
            spacing: Tokens.controlConnectedGap

            Repeater {
                model: root.places

                MorphButton {
                    id: place
                    required property var modelData
                    required property int index
                    readonly property bool current: root.currentPath === modelData.path

                    implicitWidth: placeRow.implicitWidth + 28
                    implicitHeight: Tokens.settingsActionHeight
                    leftRadius: current || index === 0 ? height / 2 : Tokens.controlRadiusInner
                    rightRadius: current || index === root.places.length - 1
                        ? height / 2 : Tokens.controlRadiusInner
                    color: current ? Theme.c.colPrimary : Theme.c.colSecondaryContainer
                    contentColor: current ? Theme.c.colOnPrimary : Theme.c.colOnSecondaryContainer
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.label
                    onClicked: root.openFolder(modelData.path)

                    Row {
                        id: placeRow
                        anchors.centerIn: parent
                        spacing: 6

                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: place.modelData.icon
                            fill: place.current ? 1 : 0
                            color: place.contentColor
                        }
                        StyledText {
                            // Only icons when the window is narrow.
                            visible: root.width >= 760
                            anchors.verticalCenter: parent.verticalCenter
                            text: place.modelData.label
                            color: place.contentColor
                            font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                            font.variableAxes: ({ "wght": Tokens.weightMedium, "wdth": 100 })
                        }
                    }
                }
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        GridView {
            id: grid
            anchors.fill: parent
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.floor(width / Math.max(2, Math.floor(width / 200)))
            cellHeight: Math.round(cellWidth * 0.62) + Math.round(Theme.fs(Tokens.fontSizeSmall) * 1.6)
            currentIndex: -1
            activeFocusOnTab: true
            keyNavigationEnabled: true
            model: FolderListModel {
                id: folderModel
                showDirsFirst: true
                showOnlyReadable: true
                caseSensitive: false
                nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp"]
                // Start at the picture in use.
                onStatusChanged: {
                    if (status === FolderListModel.Ready && root.selectedPath !== "")
                        Qt.callLater(root.showSelected)
                }
            }

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Backspace)
                    root.openParent()
                else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && currentItem
                        && currentItem.usable)
                    root.activate(currentItem.filePath, currentItem.fileIsDir)
                else if (event.key === Qt.Key_Space && currentItem && !currentItem.fileIsDir
                        && currentItem.usable)
                    root.selectedPath = currentItem.filePath
                else
                    return
                event.accepted = true
            }

            delegate: Item {
                id: cell
                required property int index
                required property string fileName
                required property string filePath
                required property bool fileIsDir
                readonly property bool usable: fileIsDir || thumbnail.status !== Image.Error
                readonly property bool selected: !fileIsDir && filePath === root.selectedPath

                width: grid.cellWidth
                height: grid.cellHeight

                Rectangle {
                    id: frame
                    anchors {
                        fill: parent
                        margins: 4
                        bottomMargin: label.height + 6
                    }
                    radius: cell.selected ? Tokens.dialogRadius : Tokens.settingsGroupRadius
                    color: cell.selected ? Theme.c.colPrimary : Theme.c.colSurfaceContainerHighest

                    Behavior on radius {
                        NumberAnimation {
                            duration: Theme.motion(Tokens.durationFastSpatial)
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Tokens.curveExpressiveFastSpatial
                        }
                    }

                    Icon {
                        anchors.centerIn: parent
                        visible: cell.fileIsDir || thumbnail.status !== Image.Ready
                        name: cell.fileIsDir ? "folder"
                            : thumbnail.status === Image.Error ? "broken_image" : "image"
                        size: 40
                        fill: 1
                        color: cell.fileIsDir ? Theme.c.colPrimary : Theme.c.colOnSurfaceVariant
                    }
                    ClippingRectangle {
                        anchors.fill: parent
                        anchors.margins: cell.selected ? 4 : 0
                        visible: thumbnail.status === Image.Ready
                        radius: frame.radius - anchors.margins
                        color: "transparent"

                        Image {
                            id: thumbnail
                            anchors.fill: parent
                            source: cell.fileIsDir ? "" : Tokens.fileUrl(cell.filePath)
                            sourceSize: Qt.size(480, 300)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: frame.radius
                        color: Theme.c.colOnSurface
                        opacity: cellMouse.pressed ? Tokens.statePressOpacity
                            : cellMouse.containsMouse ? Tokens.stateHoverOpacity : 0
                    }
                    // Keyboard position.
                    Rectangle {
                        anchors.fill: parent
                        visible: grid.activeFocus && grid.currentIndex === cell.index && !cell.selected
                        radius: frame.radius
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.c.colPrimary
                    }
                    Rectangle {
                        visible: cell.selected
                        anchors {
                            right: parent.right
                            top: parent.top
                            margins: 10
                        }
                        width: 28
                        height: 28
                        radius: 14
                        color: Theme.c.colPrimary

                        Icon {
                            anchors.centerIn: parent
                            name: "check"
                            size: 18
                            color: Theme.c.colOnPrimary
                        }
                    }
                }
                StyledText {
                    id: label
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        margins: 8
                        bottomMargin: 2
                    }
                    text: cell.fileName
                    textFormat: Text.PlainText
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                    color: cell.selected ? Theme.c.colOnSurface : Theme.c.colOnSurfaceVariant
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmall - 1)
                }
                MouseArea {
                    id: cellMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: cell.usable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        grid.forceActiveFocus()
                        grid.currentIndex = cell.index
                        if (cell.fileIsDir)
                            root.openFolder(cell.filePath)
                        else if (cell.usable)
                            root.selectedPath = cell.filePath
                    }
                    onDoubleClicked: if (!cell.fileIsDir && cell.usable)
                        root.activate(cell.filePath, false)
                }
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            visible: folderModel.status === FolderListModel.Ready && folderModel.count === 0
            spacing: Tokens.gapMedium

            Icon {
                Layout.alignment: Qt.AlignHCenter
                name: "hide_image"
                size: 48
                color: Theme.c.colOnSurfaceVariant
            }
            StyledText {
                text: Translation.tr("No pictures in this folder")
                color: Theme.c.colOnSurfaceVariant
                font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
            }
        }
    }

    actions: [
        DialogButton {
            buttonText: Translation.tr("Cancel")
            onClicked: root.dismiss()
        },
        DialogButton {
            variant: "filled"
            buttonText: Translation.tr("Choose")
            enabled: root.selectedPath !== ""
            onClicked: root.accept()
        }
    ]
}
