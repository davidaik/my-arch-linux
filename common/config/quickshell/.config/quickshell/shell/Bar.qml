import QtQuick
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Bar content (BAR-1…14, SHELL-3, D-20, D-35, D-170, D-195 — dots-hyprland bar).
//
// Order (D-309): left = 29.5 px logo button (opens the launcher),
// workspaces group, two-line active window; centre = clock group; right = tray,
// media + resource rings group (360 px), status group (util buttons, the
// indicators, battery rightmost), which opens the control center. The clock
// opens the calendar and notifications panel (D-311), and so does the
// notification group that appears right of it (D-312).
// On the left/right edges (SETTINGS-2, D-195) the vertical layout stacks the
// logo, vertical workspace strip, clock, util buttons, indicators, tray and
// battery in a 40 px column.
// Background per style: hug (default) = 40 px surface with 23 px rounded inner
// corners, float = inset 5 px radius 18 border 1, plain = square, islands = no
// surface, every group is its own pill at the float inset (D-324), 32 px
// thick when compact (D-331). Side clicks operate the launcher/control center
// and the wheel changes brightness/volume;
// hover shows the scroll hint (not with islands, it has no surface to sit on).
Item {
    id: bar

    property var screen
    property var monitor
    property var barWindow

    readonly property string style: ShellState.barStyle
    readonly property bool floatStyle: Tokens.barIsFloat(style)
    readonly property bool islands: Tokens.barIsIslands(style)
    readonly property bool hugStyle: style === Tokens.barStyleHug
    readonly property string position: ShellState.barPosition
    readonly property bool vertical: Tokens.barIsVertical(position)
    readonly property bool barBottom: Tokens.barIsBottom(position)
    readonly property bool barRight: Tokens.barIsRight(position)
    // Space between groups and from the first and last group to the edge.
    readonly property real groupGap: islands ? Tokens.barIslandGap : Tokens.barSideGap
    readonly property real edgeMargin: islands ? Tokens.barOuterGap : Tokens.barEdgeMargin
    readonly property real contentHeight: Tokens.barContentHeight(
        style, ShellState.barCompact)
    readonly property string home: String(Quickshell.env("HOME") || "")

    // Hug decorator caps on the inner edge, per bar position (D-170, D-174,
    // D-195): top = below the surface (TopLeft/TopRight), bottom = above
    // (BottomLeft/BottomRight), left = right of the surface (TopLeft/
    // BottomLeft), right = left of the surface (TopRight/BottomRight).
    readonly property var hugCornerStart: bar.vertical
        ? (bar.barRight ? RoundCorner.Corner.TopRight : RoundCorner.Corner.TopLeft)
        : (bar.barBottom ? RoundCorner.Corner.BottomLeft : RoundCorner.Corner.TopLeft)
    readonly property var hugCornerEnd: bar.vertical
        ? (bar.barRight ? RoundCorner.Corner.BottomRight : RoundCorner.Corner.BottomLeft)
        : (bar.barBottom ? RoundCorner.Corner.BottomRight : RoundCorner.Corner.TopRight)

    function openPanel(name, item) {
        if (!item)
            return
        var p = item.mapToItem(barContent, 0, 0)
        ShellState.togglePanel(name, screen, p.x + item.width / 2)
    }

    function openControlCenter(item) {
        openPanel("control", item || statusGroup)
    }

    function runMediaKey(action) {
        Quickshell.execDetached(["bash", home + "/.config/hypr/scripts/media-keys.sh", action])
    }

    Item {
        id: barContent
        // Horizontal: full width, contentHeight tall, on the top or bottom
        // edge. Vertical: contentHeight wide, full height, on the left/right
        // edge (SETTINGS-2, D-195). Positioned with x/y/size rather than
        // anchors: a bool anchor binding is rejected by Qt 6.12's
        // QQuickAnchorLine API.
        width: bar.vertical ? bar.contentHeight : parent.width
        height: bar.vertical ? parent.height : bar.contentHeight
        x: bar.vertical ? (bar.barRight ? parent.width - width : 0) : 0
        y: bar.vertical ? 0 : (bar.barBottom ? parent.height - height : 0)

        // Surface: 40 px thick; float style insets it by the outer gap.
        Rectangle {
            id: barSurface
            visible: !bar.islands
            anchors {
                fill: parent
                topMargin: bar.floatStyle ? Tokens.barOuterGap : 0
                bottomMargin: bar.floatStyle ? Tokens.barOuterGap : 0
                leftMargin: bar.floatStyle ? Tokens.barOuterGap : 0
                rightMargin: bar.floatStyle ? Tokens.barOuterGap : 0
            }
            radius: bar.floatStyle ? Tokens.barFloatRadius : 0
            color: Theme.c.colLayer0
            border.width: bar.floatStyle && ShellSettings.barBorder
                ? Tokens.borderWidth : 0
            border.color: Theme.c.colLayer0Border
        }

        // Hug corners: two 23 px surface-coloured decorators on the inner edge
        // (dots-hyprland Bar.qml RoundDecorators, D-170, D-174, D-195).
        Loader {
            id: hugCorners
            x: bar.vertical
                ? (bar.barRight ? -Tokens.barScreenRounding : barContent.width)
                : 0
            y: bar.vertical
                ? 0
                : (bar.barBottom ? -Tokens.barScreenRounding : barContent.height)
            width: bar.vertical ? Tokens.barScreenRounding : barContent.width
            height: bar.vertical ? barContent.height : Tokens.barScreenRounding
            active: bar.hugStyle
            sourceComponent: Item {
                RoundCorner {
                    x: 0
                    y: 0
                    implicitSize: Tokens.barScreenRounding
                    color: Theme.c.colLayer0
                    corner: bar.hugCornerStart
                }
                RoundCorner {
                    x: bar.vertical ? 0 : parent.width - implicitSize
                    y: bar.vertical ? parent.height - implicitSize : 0
                    implicitSize: Tokens.barScreenRounding
                    color: Theme.c.colLayer0
                    corner: bar.hugCornerEnd
                }
            }
        }

        Item {
            id: contentLayer
            anchors.fill: parent
            visible: !bar.vertical

            // --- Left side: launcher button, workspaces, active window ----
            MouseArea {
                id: leftSideMouseArea
                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    left: parent.left
                    right: clockGroup.left
                }
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                onClicked: ShellState.toggleOverlay("launcher")
                onWheel: (wheel) => bar.runMediaKey(wheel.angleDelta.y > 0
                    ? "brightness-up" : "brightness-down")

                ScrollHint {
                    reveal: leftSideMouseArea.containsMouse && !bar.islands
                    icon: "light_mode"
                    side: "left"
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                    }
                }

                RowLayout {
                    id: leftRow
                    anchors.fill: parent
                    spacing: 0

                    BarGroup {
                        islandOnly: true
                        islandPadding: Tokens.barIslandLogoPadding
                        compactPadding: Tokens.barCompactLogoPadding
                        Layout.alignment: Qt.AlignVCenter
                        Layout.leftMargin: bar.edgeMargin

                        BarLogoButton {
                            Layout.alignment: Qt.AlignVCenter
                            showHover: leftSideMouseArea.containsMouse
                            onClicked: ShellState.toggleOverlay("launcher")
                        }
                    }

                    BarGroup {
                        id: workspacesGroup
                        islandPadding: Tokens.barIslandWorkspacePadding
                        Layout.alignment: Qt.AlignVCenter
                        Layout.leftMargin: bar.islands
                            ? bar.groupGap : Tokens.barActiveWindowIndent

                        WorkspaceStrip {
                            monitor: bar.monitor
                            screen: bar.screen
                        }
                    }

                    // Line-separated group style (SETTINGS-2, D-197).
                    Rectangle {
                        visible: ShellSettings.barBorderless && !bar.islands
                        implicitWidth: Tokens.barBorderlessSeparatorWidth
                        implicitHeight: Tokens.barHeight - Tokens.barBorderlessSeparatorInset * 2
                        color: Theme.c.colOutlineVariant
                        Layout.alignment: Qt.AlignVCenter
                        Layout.leftMargin: Tokens.barSideGap
                    }

                    // Last on the left side, so the title length moves nothing
                    // and leaves no gap beside the workspaces. Up to 400 px
                    // wide, less when the side is too narrow (D-309). As an
                    // island it is as wide as its text (D-324).
                    BarGroup {
                        id: activeWindowGroup
                        property real islandWidth: Math.min(
                            Tokens.barActiveWindowMaxWidth, Math.ceil(implicitWidth))

                        islandOnly: true
                        islandPadding: Tokens.barIslandTextPadding
                        compactPadding: Tokens.barClockGroupPadding
                        Layout.alignment: Qt.AlignVCenter
                        Layout.leftMargin: bar.islands
                            ? bar.groupGap : Tokens.barActiveWindowIndent
                        Layout.rightMargin: bar.islands
                            ? bar.groupGap : Tokens.barEdgeMargin
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: bar.islands
                            ? islandWidth : Tokens.barActiveWindowMaxWidth
                        Layout.maximumWidth: Layout.preferredWidth

                        Behavior on islandWidth {
                            NumberAnimation {
                                duration: Theme.motion(Tokens.barIslandResizeDuration)
                                easing.type: Easing.OutCubic
                            }
                        }

                        ActiveWindow {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            monitor: bar.monitor
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }
                }
            }

            // --- Centre: clock group --------------------------------------
            MouseArea {
                id: clockGroup
                anchors.centerIn: parent
                implicitWidth: clockContent.implicitWidth
                implicitHeight: clockContent.implicitHeight
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: bar.openPanel("notifications", clockGroup)

                BarGroup {
                    id: clockContent
                    anchors.fill: parent
                    padding: Tokens.barClockGroupPadding
                    islandPadding: Tokens.barIslandTextPadding
                    hovered: clockGroup.containsMouse

                    Clock {
                        Layout.alignment: Qt.AlignVCenter
                    }
                }
            }

            // Notifications: own group right of the clock, which stays centred
            // (D-312).
            MouseArea {
                id: notificationGroup
                anchors {
                    left: clockGroup.right
                    leftMargin: bar.groupGap
                    verticalCenter: parent.verticalCenter
                }
                visible: notificationIndicator.shown
                implicitWidth: notificationContent.implicitWidth
                implicitHeight: notificationContent.implicitHeight
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: bar.openPanel("notifications", clockGroup)

                BarGroup {
                    id: notificationContent
                    anchors.fill: parent
                    padding: Tokens.barClockGroupPadding
                    islandPadding: Tokens.barIslandIconPadding
                    hovered: notificationGroup.containsMouse

                    NotificationIndicator {
                        id: notificationIndicator
                        Layout.alignment: Qt.AlignVCenter
                    }
                }
            }

            // --- Right side: tray, media + resources, status group --------
            MouseArea {
                id: rightSideMouseArea
                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    left: notificationGroup.visible
                        ? notificationGroup.right : clockGroup.right
                    right: parent.right
                }
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                onClicked: bar.openControlCenter(statusGroup)
                onWheel: (wheel) => bar.runMediaKey(wheel.angleDelta.y > 0
                    ? "volume-up" : "volume-down")

                ScrollHint {
                    reveal: rightSideMouseArea.containsMouse && !bar.islands
                    icon: "volume_up"
                    side: "right"
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                    }
                }

                RowLayout {
                    id: rightSectionRowLayout
                    anchors.fill: parent
                    spacing: bar.groupGap

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }

                    BarGroup {
                        islandOnly: true
                        islandPadding: Tokens.barIslandTrayPadding
                        compactPadding: Tokens.barCompactTrayPadding
                        visible: tray.shown
                        Layout.alignment: Qt.AlignVCenter

                        Tray {
                            id: tray
                            barWindow: bar.barWindow
                            screen: bar.screen
                            invertSide: bar.barBottom
                            showSeparator: !bar.islands
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }

                    // The media text gives up space first on narrow displays.
                    // Without media the group shrinks to the rings (D-310).
                    BarGroup {
                        id: resourcesGroup
                        Layout.alignment: Qt.AlignVCenter
                        Layout.fillWidth: MediaSession.shown
                        Layout.minimumWidth: MediaSession.shown
                            ? Tokens.barGroupSideMinWidth : implicitWidth
                        Layout.preferredWidth: MediaSession.shown
                            ? Tokens.barGroupSideWidth : implicitWidth
                        Layout.maximumWidth: Tokens.barGroupSideWidth

                        MediaBar {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                        }
                        Stats {
                            screen: bar.screen
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }

                    // Line-separated group style (SETTINGS-2, D-197).
                    Rectangle {
                        visible: ShellSettings.barBorderless && !bar.islands
                        implicitWidth: Tokens.barBorderlessSeparatorWidth
                        implicitHeight: Tokens.barHeight - Tokens.barBorderlessSeparatorInset * 2
                        color: Theme.c.colOutlineVariant
                        Layout.alignment: Qt.AlignVCenter
                    }

                    // The whole group opens the control center; buttons with
                    // their own action handle their clicks first (D-309).
                    MouseArea {
                        id: statusGroup
                        Layout.alignment: Qt.AlignVCenter
                        Layout.rightMargin: bar.edgeMargin
                        implicitWidth: statusContent.implicitWidth
                        implicitHeight: statusContent.implicitHeight
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bar.openControlCenter(statusGroup)

                        BarGroup {
                            id: statusContent
                            anchors.fill: parent
                            islandStartPadding: utilButtons.anyVisible
                                ? Tokens.barIslandUtilPadding
                                : Tokens.barIslandPadding
                            hovered: statusGroup.containsMouse

                            UtilButtons {
                                id: utilButtons
                                Layout.alignment: Qt.AlignVCenter
                            }
                            IndicatorsButton {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.leftMargin: Tokens.barGroupGap
                                Layout.rightMargin: Tokens.barIndicatorGap
                                    - Tokens.barGroupGap
                            }
                            BatteryProfile {
                                screen: bar.screen
                                Layout.alignment: Qt.AlignVCenter
                            }
                        }
                    }
                }
            }
        }

        // --- Vertical layout (left/right bar, SETTINGS-2, D-195) -----------
        Item {
            id: verticalContent
            anchors.fill: parent
            visible: bar.vertical

            // Background click/wheel: top half opens the launcher and adjusts
            // brightness, bottom half opens the control center and volume
            // (same split as the horizontal bar).
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                hoverEnabled: true
                onClicked: (mouse) => {
                    if (mouse.y < height / 2)
                        ShellState.toggleOverlay("launcher")
                    else
                        bar.openControlCenter(verticalIndicatorsButton)
                }
                onWheel: (wheel) => bar.runMediaKey(wheel.angleDelta.y > 0
                    ? (wheel.y < height / 2 ? "brightness-up" : "volume-up")
                    : (wheel.y < height / 2 ? "brightness-down" : "volume-down"))
            }

            ColumnLayout {
                anchors {
                    fill: parent
                    topMargin: bar.edgeMargin
                    bottomMargin: bar.edgeMargin
                }
                spacing: bar.islands ? bar.groupGap : Tokens.barSectionGap

                BarGroup {
                    vertical: true
                    islandOnly: true
                    islandPadding: Tokens.barIslandLogoPadding
                    compactPadding: Tokens.barCompactLogoPadding
                    Layout.alignment: Qt.AlignHCenter

                    BarLogoButton {
                        Layout.alignment: Qt.AlignHCenter
                        showHover: false
                        onClicked: ShellState.toggleOverlay("launcher")
                    }
                }

                BarGroup {
                    vertical: true
                    islandPadding: Tokens.barIslandWorkspacePadding
                    Layout.alignment: Qt.AlignHCenter

                    WorkspaceStrip {
                        vertical: true
                        monitor: bar.monitor
                        screen: bar.screen
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                }

                MouseArea {
                    id: verticalClock
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: verticalClockContent.implicitWidth
                    implicitHeight: verticalClockContent.implicitHeight
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.openPanel("notifications", verticalClock)

                    BarGroup {
                        id: verticalClockContent
                        anchors.fill: parent
                        vertical: true
                        islandOnly: true
                        hovered: verticalClock.containsMouse

                        Clock {
                            vertical: true
                        }
                    }
                }

                MouseArea {
                    id: verticalNotifications
                    visible: verticalNotificationIndicator.shown
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: verticalNotificationContent.implicitWidth
                    implicitHeight: verticalNotificationContent.implicitHeight
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.openPanel("notifications", verticalClock)

                    BarGroup {
                        id: verticalNotificationContent
                        anchors.fill: parent
                        vertical: true
                        islandPadding: Tokens.barIslandIconPadding
                        islandOnly: true
                        hovered: verticalNotifications.containsMouse

                        NotificationIndicator {
                            id: verticalNotificationIndicator
                            Layout.alignment: Qt.AlignHCenter
                            Layout.topMargin: bar.islands ? 0 : Tokens.barIndicatorPadY
                            Layout.bottomMargin: bar.islands ? 0 : Tokens.barIndicatorPadY
                        }
                    }
                }

                // One island for the status items (D-324).
                BarGroup {
                    vertical: true
                    islandOnly: true
                    islandStartPadding: verticalUtilButtons.anyVisible
                        ? Tokens.barIslandUtilPadding : Tokens.barIslandPadding
                    // The battery item is 40 px tall, which is space enough.
                    islandPadding: verticalBattery.hasBattery
                        ? 0 : Tokens.barIslandPadding
                    compactPadding: verticalBattery.hasBattery ? 0 : padding
                    compactStartPadding: padding
                    Layout.alignment: Qt.AlignHCenter

                    UtilButtons {
                        id: verticalUtilButtons
                        vertical: true
                        Layout.alignment: Qt.AlignHCenter
                    }

                    IndicatorsButton {
                        id: verticalIndicatorsButton
                        vertical: true
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Tray {
                        vertical: true
                        barWindow: bar.barWindow
                        invertSide: bar.barBottom
                        screen: bar.screen
                        Layout.alignment: Qt.AlignHCenter
                    }

                    BatteryProfile {
                        id: verticalBattery
                        screen: bar.screen
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }
        }
    }
}
