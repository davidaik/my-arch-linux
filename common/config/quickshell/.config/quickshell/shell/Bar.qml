import QtQuick
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Bar content (BAR-1…14, SHELL-3, D-20, D-35, D-170 — dots-hyprland bar).
//
// Left side: 29.5 px logo button (opens the launcher) + two-line active window.
// Centre: three grouped panels — resources rings + media (360 px), workspaces,
// clock + util buttons + battery (360 px). Right side: circular indicator
// cluster (opens the control center), tray and a spacer.
// Background per style: hug (default) = full-width 40 px surface with 23 px
// rounded bottom corners, float = inset 5 px radius 18 border 1, plain =
// full-width square. Left/right side clicks operate the launcher/control center
// and the wheel changes brightness/volume; hover shows the scroll hint.
Item {
    id: bar

    property var screen
    property var monitor
    property var barWindow

    readonly property string style: ShellState.barStyle
    readonly property bool floatStyle: Tokens.barIsFloat(style)
    readonly property bool hugStyle: style === Tokens.barStyleHug
    readonly property real contentHeight: floatStyle
        ? Tokens.barFloatContentHeight : Tokens.barHeight
    readonly property Item maskItem: barSurface
    readonly property string home: String(Quickshell.env("HOME") || "")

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
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: bar.contentHeight

        // Surface: 40 px high; float style insets it by the outer gap.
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

        // Hug corners: two 23 px surface-coloured decorators below the surface.
        Loader {
            anchors {
                top: barSurface.bottom
                left: parent.left
                right: parent.right
            }
            height: Tokens.barScreenRounding
            active: bar.hugStyle
            sourceComponent: Item {
                implicitHeight: Tokens.barScreenRounding

                // The decorator strip sits below the bar surface, so the
                // quarter-circles complement the bar's bottom corners with
                // the strip's TopLeft / TopRight corners (dots-hyprland
                // Bar.qml RoundDecorators, D-170, D-174).
                RoundCorner {
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                        left: parent.left
                    }
                    implicitSize: Tokens.barScreenRounding
                    color: Theme.c.colLayer0
                    corner: RoundCorner.Corner.TopLeft
                }
                RoundCorner {
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                        right: parent.right
                    }
                    implicitSize: Tokens.barScreenRounding
                    color: Theme.c.colLayer0
                    corner: RoundCorner.Corner.TopRight
                }
            }
        }

        Item {
            id: contentLayer
            anchors.fill: parent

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

                BarGroup {
                    id: middleCenterGroup
                    anchors.verticalCenter: parent.verticalCenter
                    padding: Tokens.barGroupPadding

                    WorkspaceStrip {
                        monitor: bar.monitor
                        screen: bar.screen
                    }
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
                        Layout.fillHeight: true
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }
                }
            }
        }
    }
}
