import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Card of an active connection (D-340): shaped badge, name and state, with
// connected Disconnect and Forget buttons. Children go below the buttons.
Rectangle {
    id: root

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool busy: false
    property bool canForget: true
    property var badgeShape: MaterialShape.Shape.Cookie9Sided

    default property alias extra: content.data

    signal disconnectRequested()
    signal forgetRequested()

    width: parent ? parent.width : 0
    implicitHeight: content.implicitHeight + Tokens.panelCardPad * 2
    radius: Tokens.settingsGroupRadius
    color: Theme.c.colSecondaryContainer

    ColumnLayout {
        id: content
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Tokens.panelCardPad
        }
        spacing: Tokens.panelRowGap

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.panelRowGap

            MaterialShape {
                implicitSize: Tokens.panelBadgeSize
                shape: root.badgeShape
                color: Theme.c.colOnSecondaryContainer

                Icon {
                    anchors.centerIn: parent
                    name: root.icon
                    size: Tokens.iconSizeLarge
                    fill: 1
                    color: Theme.c.colSecondaryContainer
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: root.title
                    elide: Text.ElideRight
                    color: Theme.c.colOnSecondaryContainer
                    font.family: Tokens.fontMain
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                    font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.subtitle
                    elide: Text.ElideRight
                    color: Theme.c.colOnSecondaryContainer
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.controlConnectedGap

            CardButton {
                last: !root.canForget
                busy: root.busy
                icon: "link_off"
                text: root.busy ? "Disconnecting…" : "Disconnect"
                onClicked: root.disconnectRequested()
            }
            CardButton {
                visible: root.canForget
                first: false
                icon: "delete"
                text: "Forget"
                onClicked: root.forgetRequested()
            }
        }
    }

    component CardButton: PanelButton {
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        interactive: !root.busy
        color: Theme.c.colSecondaryContainerActive
    }
}
