import QtQuick
import Qt5Compat.GraphicalEffects
import "shared"
import "shared/Tokens.js" as Tokens

// Cookie clock quote bubble (dots CookieQuote, D-201): a secondary-container
// pill with a format_quote glyph and the configured quote text.
Item {
    id: root

    readonly property string quoteText: ShellSettings.bgClockQuoteText

    implicitWidth: quoteBox.implicitWidth
    implicitHeight: quoteBox.implicitHeight

    DropShadow {
        source: quoteBox
        anchors.fill: quoteBox
        horizontalOffset: 0
        verticalOffset: 2
        radius: 12
        samples: 25
        color: Theme.c.colShadow
        transparentBorder: true
    }

    Rectangle {
        id: quoteBox

        implicitWidth: quoteRow.implicitWidth + 16
        implicitHeight: quoteRow.implicitHeight + 8
        radius: Tokens.radiusSmall
        color: Theme.c.colSecondaryContainer

        Row {
            id: quoteRow
            anchors.centerIn: parent
            spacing: 4

            Icon {
                id: quoteIcon
                anchors.top: parent.top
                name: "format_quote"
                size: Theme.fs(Tokens.fontSizeHuge)
                color: Theme.c.colOnSecondaryContainer
            }
            Text {
                id: quoteTextLabel
                horizontalAlignment: Text.AlignLeft
                text: root.quoteText
                color: Theme.c.colOnSecondaryContainer
                renderType: Text.NativeRendering
                textFormat: Text.PlainText
                font {
                    family: Tokens.fontReading
                    pixelSize: Theme.fs(Tokens.fontSizeLarge)
                    weight: Font.Normal
                }
            }
        }
    }
}
