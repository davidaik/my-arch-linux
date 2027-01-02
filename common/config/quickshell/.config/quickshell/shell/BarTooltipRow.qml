import QtQuick
import QtQuick.Layouts
import "shared"
import "shared/Tokens.js" as Tokens

// One icon + label + value row of a bar tooltip (BarTooltip, D-344, D-348, D-358).
// `first` and `last` round the outer corners of a group of joined rows.
Rectangle {
    id: row

    property string rowIcon: ""
    // App icon from the icon theme, shown instead of rowIcon.
    property string rowImage: ""
    property string rowLabel: ""
    property string rowValue: ""
    property bool first: false
    property bool last: false

    Layout.fillWidth: true
    implicitWidth: rowContent.implicitWidth + Tokens.panelRowPadX * 2
    implicitHeight: Math.max(Tokens.barTooltipRowHeight,
        rowContent.implicitHeight + Tokens.gapSmall * 2)
    topLeftRadius: first ? Tokens.settingsGroupRadius : Tokens.settingsGroupInnerRadius
    topRightRadius: topLeftRadius
    bottomLeftRadius: last ? Tokens.settingsGroupRadius : Tokens.settingsGroupInnerRadius
    bottomRightRadius: bottomLeftRadius
    color: Theme.c.colLayer3Base

    RowLayout {
        id: rowContent
        anchors.fill: parent
        anchors.leftMargin: Tokens.panelRowPadX
        anchors.rightMargin: Tokens.panelRowPadX
        spacing: Tokens.controlPanelGap

        AppIcon {
            visible: row.rowImage !== ""
            icon: row.rowImage
            implicitSize: Tokens.fontSizeLarger
        }
        Icon {
            visible: row.rowImage === ""
            name: row.rowIcon
            size: Tokens.fontSizeLarger
            color: Theme.c.colOnSurfaceVariant
        }
        StyledText {
            Layout.maximumWidth: Theme.fs(Tokens.barTooltipLabelWidth)
            elide: Text.ElideRight
            text: row.rowLabel
            color: Theme.c.colOnSurfaceVariant
        }
        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: Tokens.gapLarge
            horizontalAlignment: Text.AlignRight
            text: row.rowValue
            color: Theme.c.colOnSurface
            font.variableAxes: ({ "wght": Tokens.weightMedium, "wdth": 100 })
        }
    }
}
