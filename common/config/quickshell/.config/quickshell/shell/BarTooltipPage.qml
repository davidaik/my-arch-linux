import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// Content of a bar tooltip (BarTooltip, D-344, D-348, D-358): a header card with
// the rows of the caller below it. A tooltip with several pages shows one of
// them; the others wait beside it, on the side given by `side`.
ColumnLayout {
    id: page

    property string icon: ""
    property string title: ""
    property string subtitle: ""
    // Primary colour for the header badge.
    property bool highlighted: false

    // -1 left of the shown page, 0 shown, 1 right of it.
    property int side: 0
    // False while the tooltip is closed: the page then changes at once.
    property bool animated: false

    width: parent ? parent.width : implicitWidth
    height: implicitHeight
    spacing: Tokens.controlPanelGap
    x: side * Tokens.barTooltipPageShift
    // Crossfade: the new page fades in on top while the old one is still there.
    // The factor makes the two overlap enough that the rows behind the text
    // never become see-through on the way, so there is no blank moment.
    property real presence: side === 0 ? 1 : 0
    opacity: Math.min(1, presence * 1.5)
    z: side === 0 ? 1 : 0

    Behavior on x {
        enabled: page.animated
        NumberAnimation {
            duration: Theme.motion(Tokens.durationMenu)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveEmphasizedDecel
        }
    }
    Behavior on presence {
        enabled: page.animated
        NumberAnimation {
            duration: Theme.motion(Tokens.durationEffects)
        }
    }

    // Text never sits on layer 0 itself (see PanelBody).
    Rectangle {
        Layout.fillWidth: true
        implicitWidth: header.implicitWidth + Tokens.panelRowPadX * 2
        implicitHeight: header.implicitHeight + Tokens.panelRowPadY * 2
        radius: Tokens.settingsGroupRadius
        color: Theme.c.colLayer3Base

        RowLayout {
            id: header
            anchors.fill: parent
            anchors.leftMargin: Tokens.panelRowPadX
            anchors.rightMargin: Tokens.panelRowPadX
            spacing: Tokens.panelRowGap

            MaterialShape {
                implicitSize: Tokens.barTooltipBadgeSize
                shape: MaterialShape.Shape.Cookie9Sided
                color: page.highlighted
                    ? Theme.c.colPrimary : Theme.c.colSecondaryContainer

                Icon {
                    anchors.centerIn: parent
                    name: page.icon
                    size: Tokens.controlSystemIconSize
                    fill: 1
                    color: page.highlighted ? Theme.c.colOnPrimary
                        : Theme.c.colOnSecondaryContainer
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    Layout.fillWidth: true
                    text: page.title
                    color: Theme.c.colOnSurface
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarge)
                    font.variableAxes: Tokens.roundedAxes(Tokens.weightEmphasized)
                }
                StyledText {
                    Layout.fillWidth: true
                    text: page.subtitle
                    color: Theme.c.colOnSurfaceVariant
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmallie)
                }
            }
        }
    }
}
