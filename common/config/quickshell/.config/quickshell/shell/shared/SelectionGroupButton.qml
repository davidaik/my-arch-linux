import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// Segmented selection chip — dots-hyprland SelectionGroupButton (D-219).
// GroupButton with secondary-container colours and pill ends on toggled or
// outermost chips.
GroupButton {
    id: root

    horizontalPadding: Tokens.settingsChoicePadH
    verticalPadding: Tokens.settingsChoicePadV
    bounce: false
    property string buttonIcon: ""
    property bool leftmost: false
    property bool rightmost: false
    // D-211: only symbol-only labels (⌘ / Nerd Font icons) have a fallback
    // line box taller than regular text and need ink centring; word labels
    // keep dots' line-box centring so descenders (Expressive, Fidelity,
    // Tonal Spot) do not lift the baseline above the chip centre.
    readonly property bool symbolOnlyLabel: root.buttonText.length > 0
        && !/[A-Za-z0-9]/.test(root.buttonText)

    leftRadius: (toggled || leftmost) ? height / 2 : Tokens.radiusUnsharpenMore
    rightRadius: (toggled || rightmost) ? height / 2 : Tokens.radiusUnsharpenMore
    colBackground: Theme.c.colSecondaryContainer
    colBackgroundHover: Theme.c.colSecondaryContainerHover
    colBackgroundActive: Theme.c.colSecondaryContainerActive
    colBackgroundToggled: Theme.c.colPrimary
    colBackgroundToggledHover: Theme.c.colPrimaryHover
    colBackgroundToggledActive: Theme.c.colPrimaryActive

    contentItem: RowLayout {
        // dots SelectionGroupButton: `4 * (buttonText?.length > 0)` — a
        // boolean, so the gap is 4 px whenever there is a label (not 4 px per
        // character, which made long labels much too wide).
        spacing: 4 * (root.buttonText && root.buttonText.length > 0 ? 1 : 0)

        Loader {
            Layout.alignment: Qt.AlignVCenter
            active: root.buttonIcon && root.buttonIcon.length > 0
            visible: active
            sourceComponent: Item {
                // dots SelectionGroupButton: width only, no implicit height
                // (the label's TextMetrics height sets the chip height).
                implicitWidth: symbol.implicitWidth
                MaterialSymbol {
                    id: symbol
                    anchors.centerIn: parent
                    text: root.buttonIcon
                    iconSize: Tokens.fontSizeLarger
                    color: root.toggled ? Theme.c.colOnPrimary
                        : Theme.c.colOnSecondaryContainer
                }
            }
        }

        Item {
            implicitWidth: root.buttonText && root.buttonText.length > 0
                ? textItem.implicitWidth : 0
            implicitHeight: labelMetrics.height

            // D-211: keep regular text height; dots SelectionGroupButton
            // centres the text line box. Symbol-only labels still centre the
            // glyph ink instead so fallback symbols (⌘) sit correctly.
            TextMetrics {
                id: labelMetrics
                font: textItem.font
                text: "Abc"
            }
            TextMetrics {
                id: glyphMetrics
                font: textItem.font
                text: textItem.text
            }
            StyledText {
                id: textItem
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.symbolOnlyLabel
                    ? parent.height / 2
                        - (-glyphMetrics.boundingRect.y
                            + glyphMetrics.tightBoundingRect.y
                            + glyphMetrics.tightBoundingRect.height / 2)
                    : (parent.height - height) / 2
                text: root.buttonText
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
                color: root.toggled ? Theme.c.colOnPrimary
                    : Theme.c.colOnSecondaryContainer
            }
        }
    }
}
