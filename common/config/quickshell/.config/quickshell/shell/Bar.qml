import QtQuick
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Bar content (BAR-1…14, SHELL-3, D-20, D-35, D-170, D-195 — dots-hyprland bar).
//
// Left side: 29.5 px logo button (opens the launcher) + two-line active window.
// Centre: three grouped panels — resources rings + media (360 px), workspaces,
// clock + util buttons + battery (360 px). Right side: circular indicator
// cluster (opens the control center), tray and a spacer.
// On the left/right edges (SETTINGS-2, D-195) the vertical layout stacks the
// logo, vertical workspace strip, clock, util buttons, indicators, tray and
// battery in a 40 px column.
// Background per style: hug (default) = 40 px surface with 23 px rounded inner
// corners, float = inset 5 px radius 18 border 1, plain = square. Side clicks
// operate the launcher/control center and the wheel changes brightness/volume;
// hover shows the scroll hint.
Item {
    id: bar

    property var screen
    property var monitor
    property var barWindow

    readonly property string style: ShellState.barStyle
    readonly property bool floatStyle: Tokens.barIsFloat(style)
    readonly property bool hugStyle: style === Tokens.barStyleHug
    readonly property string position: ShellState.barPosition
    readonly property bool vertical: Tokens.barIsVertical(position)
    readonly property bool barBottom: Tokens.barIsBottom(position)
    readonly property bool barRight: Tokens.barIsRight(position)
    readonly property real contentHeight: floatStyle
        ? Tokens.barFloatContentHeight : Tokens.barHeight
    readonly property Item maskItem: barSurface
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
        openPanel("control", item || indicatorsButton)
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
            anchors {
                fill: parent
                topMargin: bar.floatStyle ? Tokens.barOuterGap : 0
                bottomMargin: bar.floatStyle ? Tokens.barOuterGap : 0
                leftMargin: bar.floatStyle ? Tokens.barOuterGap : 0
                rightMargin: bar.floatStyle ? Tokens.barOuterGap : 0
            }
            radius: bar.floatStyle ? Tokens.barFloatRadius : 0
            color: Theme.c.colLayer0
            border.width: bar.floatStyle ? Tokens.borderWidth : 0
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

            // --- Left side: launcher button + active window ---------------
            MouseArea {
                id: leftSideMouseArea
                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    left: parent.left
                    right: middleSection.left
                }
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                onClicked: ShellState.toggleOverlay("launcher")
                onWheel: (wheel) => bar.runMediaKey(wheel.angleDelta.y > 0
                    ? "brightness-up" : "brightness-down")

                ScrollHint {
                    reveal: leftSideMouseArea.containsMouse
                    icon: "light_mode"
                    side: "left"
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                        leftMargin: Tokens.gapSmall
                    }
                }

                RowLayout {
                    id: leftRow
                    anchors.fill: parent
                    spacing: 0

                    BarLogoButton {
                        id: logoButton
                        Layout.alignment: Qt.AlignVCenter
                        Layout.leftMargin: Tokens.barEdgeMargin
                        showHover: leftSideMouseArea.containsMouse
                        onClicked: ShellState.toggleOverlay("launcher")
                    }

                    ActiveWindow {
                        Layout.leftMargin: Tokens.barActiveWindowIndent
                            + (logoButton.visible ? 0 : Tokens.barEdgeMargin)
                        Layout.rightMargin: Tokens.barEdgeMargin
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        monitor: bar.monitor
                    }
                }
            }

            // --- Centre: three bar groups ---------------------------------
            Row {
                id: middleSection
                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    horizontalCenter: parent.horizontalCenter
                }
                spacing: Tokens.barSectionGap

                BarGroup {
                    id: leftCenterGroup
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: Tokens.barGroupSideWidth

                    Stats {
                        Layout.alignment: Qt.AlignVCenter
                    }
                    MediaBar {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                    }
                }

                // Borderless group style (SETTINGS-2, D-197 — dots
                // BarContent VerticalBarSeparator): a 1 px outline-variant
                // line between the three groups when Pills grouping is off.
                Rectangle {
                    visible: ShellSettings.barBorderless
                    width: Tokens.barBorderlessSeparatorWidth
                    height: Tokens.barHeight - Tokens.barBorderlessSeparatorInset * 2
                    y: Tokens.barBorderlessSeparatorInset
                    color: Theme.c.colOutlineVariant
                }

                BarGroup {
                    id: middleCenterGroup
                    anchors.verticalCenter: parent.verticalCenter
                    padding: Tokens.barGroupPadding

                    WorkspaceStrip {
                        monitor: bar.monitor
                        screen: bar.screen
                    }
                }

                Rectangle {
                    visible: ShellSettings.barBorderless
                    width: Tokens.barBorderlessSeparatorWidth
                    height: Tokens.barHeight - Tokens.barBorderlessSeparatorInset * 2
                    y: Tokens.barBorderlessSeparatorInset
                    color: Theme.c.colOutlineVariant
                }

                MouseArea {
                    id: rightCenterGroup
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: Tokens.barGroupSideWidth
                    implicitHeight: rightCenterContent.implicitHeight
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.openControlCenter(rightCenterGroup)

                    BarGroup {
                        id: rightCenterContent
                        anchors.fill: parent

                        Clock {
                            Layout.alignment: Qt.AlignVCenter
                            Layout.fillWidth: true
                        }
                        UtilButtons {
                            Layout.alignment: Qt.AlignVCenter
                        }
                        BatteryProfile {
                            screen: bar.screen
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }
                }
            }

            // --- Right side: indicator cluster, tray ----------------------
            MouseArea {
                id: rightSideMouseArea
                anchors {
                    top: parent.top
                    bottom: parent.bottom
                    left: middleSection.right
                    right: parent.right
                }
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                onClicked: bar.openControlCenter(indicatorsButton)
                onWheel: (wheel) => bar.runMediaKey(wheel.angleDelta.y > 0
                    ? "volume-up" : "volume-down")

                ScrollHint {
                    reveal: rightSideMouseArea.containsMouse
                    icon: "volume_up"
                    side: "right"
                    anchors {
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        rightMargin: Tokens.gapSmall
                    }
                }

                RowLayout {
                    id: rightSectionRowLayout
                    anchors.fill: parent
                    spacing: Tokens.barSideGap
                    layoutDirection: Qt.RightToLeft

                    IndicatorsButton {
                        id: indicatorsButton
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        Layout.rightMargin: Tokens.barEdgeMargin
                        showHover: rightSideMouseArea.containsMouse
                        toggled: ShellState.panel === "control"
                        onClicked: bar.openControlCenter(indicatorsButton)
                    }

                    Tray {
                        barWindow: bar.barWindow
                        screen: bar.screen
                        Layout.fillHeight: true
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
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
                    topMargin: Tokens.barEdgeMargin
                    bottomMargin: Tokens.barEdgeMargin
                }
                spacing: Tokens.barSectionGap

                BarLogoButton {
                    id: verticalLogoButton
                    Layout.alignment: Qt.AlignHCenter
                    showHover: false
                    onClicked: ShellState.toggleOverlay("launcher")
                }

                BarGroup {
                    vertical: true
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

                Clock {
                    vertical: true
                    Layout.alignment: Qt.AlignHCenter
                }

                UtilButtons {
                    vertical: true
                    Layout.alignment: Qt.AlignHCenter
                }

                IndicatorsButton {
                    id: verticalIndicatorsButton
                    vertical: true
                    Layout.alignment: Qt.AlignHCenter
                    showHover: false
                    toggled: ShellState.panel === "control"
                    onClicked: bar.openControlCenter(verticalIndicatorsButton)
                }

                Tray {
                    vertical: true
                    barWindow: bar.barWindow
                    screen: bar.screen
                    Layout.alignment: Qt.AlignHCenter
                }

                BatteryProfile {
                    screen: bar.screen
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }
    }
}
