import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Settings page container — dots-hyprland ContentPage (D-189, D-219).
// Scrollable 600 px column centred in the page, 20 px margins (top included),
// 30 px section spacing and 100 px bottom padding.
StyledFlickable {
    id: root

    property real baseWidth: Tokens.settingsPageWidth
    property bool forceWidth: false
    property real bottomContentPadding: Tokens.settingsPageBottomPadding
    // Extra slide offset at the top (settings page transition, D-189, D-219).
    property real topOffset: 0

    default property alias contentData: contentColumn.data

    clip: true
    contentHeight: contentColumn.implicitHeight + root.bottomContentPadding
    implicitWidth: contentColumn.implicitWidth

    ColumnLayout {
        id: contentColumn
        width: root.forceWidth ? root.baseWidth
            : Math.max(root.baseWidth, implicitWidth)
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: Tokens.settingsPageMargin + root.topOffset
            leftMargin: Tokens.settingsPageMargin
            rightMargin: Tokens.settingsPageMargin
        }
        spacing: Tokens.settingsPageSpacing
    }
}
