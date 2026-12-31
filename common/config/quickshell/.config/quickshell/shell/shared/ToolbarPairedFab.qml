import QtQuick
import "Tokens.js" as Tokens

// Toolbar paired FAB — dots-hyprland ToolbarPairedFab (D-219). A 48 px
// tertiary-container FAB with an elevation shadow, used as a toolbar's
// primary action.
Item {
    id: root

    signal clicked()
    property alias iconText: fabWidget.iconText
    default property alias fabData: fabWidget.data
    property bool enableShadow: true

    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    implicitWidth: fabWidget.implicitWidth
    implicitHeight: fabWidget.implicitHeight

    Loader {
        active: root.enableShadow
        anchors.fill: parent
        sourceComponent: StyledRectangularShadow {
            target: fabWidget
            radius: fabWidget.buttonRadius
        }
    }
    FloatingActionButton {
        id: fabWidget
        onClicked: root.clicked()
        baseSize: 48
        colBackground: Theme.c.colTertiaryContainer
        colBackgroundHover: Tokens.mix(Theme.c.colTertiaryContainer,
            Theme.c.colOnTertiaryContainer, 0.90)
        colRipple: Tokens.mix(Theme.c.colTertiaryContainer,
            Theme.c.colOnTertiaryContainer, 0.80)
        colOnBackground: Theme.c.colOnTertiaryContainer
    }
}
