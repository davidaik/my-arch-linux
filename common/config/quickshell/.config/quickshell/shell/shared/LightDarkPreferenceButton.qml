import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Light/dark preview tile — dots-hyprland LightDarkPreferenceButton (D-219).
// A RippleButton showing a skeleton app preview in the theme's colours and a
// Dark/Light label; toggled when the active theme matches `dark`.
RippleButton {
    id: root

    required property bool dark
    property var clickAction

    readonly property color previewBg: dark
        ? Tokens.mix("#3f3838", Theme.c.m3primary, 0.12)
        : Tokens.mix("#F7F9FF", Theme.c.m3primary, 0.08)
    readonly property color previewFg: dark
        ? Qt.lighter(previewBg, 2.2)
        : Tokens.mix(previewBg, "#292929", 0.85)

    padding: 5
    Layout.fillWidth: true
    colBackground: Theme.c.colLayer2
    colBackgroundHover: Theme.c.colLayer2Hover
    colRipple: Theme.c.colLayer2Active
    toggled: Theme.isDark === dark

    onClicked: {
        if (root.clickAction) {
            root.clickAction()
            return
        }
        root.activated()
        Theme.setDark(root.dark)
    }
    signal activated()

    contentItem: Item {
        anchors.centerIn: parent
        implicitWidth: buttonContentLayout.implicitWidth
        implicitHeight: buttonContentLayout.implicitHeight

        ColumnLayout {
            id: buttonContentLayout
            anchors.centerIn: parent
            spacing: Tokens.gapSmall

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 250
                implicitHeight: skeletonColumnLayout.implicitHeight + 20
                radius: root.buttonRadius - root.padding
                color: root.previewBg
                border.width: 1
                border.color: Theme.c.m3outlineVariant

                ColumnLayout {
                    id: skeletonColumnLayout
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10

                    RowLayout {
                        Rectangle {
                            radius: Tokens.radiusFull
                            color: root.previewFg
                            implicitWidth: 50
                            implicitHeight: 50
                        }
                        ColumnLayout {
                            spacing: 4
                            Rectangle {
                                radius: Tokens.radiusUnsharpenMore
                                color: root.previewFg
                                Layout.fillWidth: true
                                implicitHeight: 22
                            }
                            Rectangle {
                                radius: Tokens.radiusUnsharpenMore
                                color: root.previewFg
                                Layout.fillWidth: true
                                Layout.rightMargin: 45
                                implicitHeight: 18
                            }
                        }
                    }

                    StyledProgressBar {
                        Layout.topMargin: 5
                        Layout.bottomMargin: 5
                        Layout.fillWidth: true
                        value: 0.7
                        wavy: true
                        animateWave: root.toggled
                        highlightColor: root.toggled ? Theme.c.m3primary
                            : root.previewFg
                        trackColor: Tokens.mix(root.previewBg, root.previewFg, 0.5)
                    }

                    RowLayout {
                        spacing: 2
                        Rectangle {
                            radius: Tokens.radiusFull
                            color: root.toggled ? Theme.c.m3primary
                                : root.previewFg
                            Layout.fillWidth: true
                            implicitHeight: 30
                            MaterialSymbol {
                                visible: root.toggled
                                anchors.centerIn: parent
                                text: "check"
                                iconSize: Tokens.iconSize
                                color: root.toggled ? Theme.c.m3onPrimary
                                    : root.previewBg
                            }
                        }
                        Rectangle {
                            radius: Tokens.radiusUnsharpenMore
                            color: root.toggled
                                ? Theme.c.m3secondaryContainer : root.previewFg
                            Layout.fillWidth: true
                            implicitHeight: 30
                        }
                        Rectangle {
                            topLeftRadius: Tokens.radiusUnsharpenMore
                            bottomLeftRadius: Tokens.radiusUnsharpenMore
                            topRightRadius: Tokens.radiusFull
                            bottomRightRadius: Tokens.radiusFull
                            color: root.toggled
                                ? Theme.c.m3secondaryContainer : root.previewFg
                            Layout.fillWidth: true
                            implicitHeight: 30
                        }
                    }
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: root.dark ? "Dark" : "Light"
                color: root.toggled ? Theme.c.m3onPrimary
                    : Theme.c.colOnLayer2
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
