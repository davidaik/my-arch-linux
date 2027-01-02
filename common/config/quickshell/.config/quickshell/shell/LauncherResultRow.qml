pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "shared"
import "shared/Tokens.js" as Tokens

// Search result of the launcher: an app, window, clipboard entry, emoji,
// command, ... Content and actions are an own-code port of the dots-hyprland
// SearchItem (D-221); the joined, morphing surface is ours (D-354).
Rectangle {
    id: row

    required property var model
    required property var entry
    property bool selected: false
    property bool first: true
    property bool last: true
    property real fontSize: Tokens.fontSizeNormal
    readonly property bool isSelected: selected || resultButton.hovered
    readonly property bool isCopiedClipboard: String(entry.rawValue || "") !== ""
        && String(entry.name || "") === String(Quickshell.clipboardText || "")
    readonly property string iconKind: String(entry.iconType || "none")
    readonly property string displayName: String(entry.name || "")
    readonly property var linkUrls: model.urlsIn(displayName)
    readonly property color foregroundColor: selected
        ? Theme.c.colOnPrimaryContainer : Theme.c.colOnSurface
    readonly property string visibleName: selected
        ? model.escapeHtml(displayName)
        : model.highlightContent(displayName, model.itemQuery)
    readonly property real endRadius: Math.min(height / 2, Tokens.radiusLarge)

    implicitHeight: Math.max(60, rowLayout.implicitHeight + Tokens.launcherItemPadV * 2)
    topLeftRadius: selected || first ? endRadius : Tokens.settingsGroupInnerRadius
    topRightRadius: topLeftRadius
    bottomLeftRadius: selected || last ? endRadius : Tokens.settingsGroupInnerRadius
    bottomRightRadius: bottomLeftRadius
    color: selected ? Theme.c.colPrimaryContainer
        : resultButton.hovered
            ? Qt.tint(Theme.c.colSettingsRow, Tokens.withAlpha(Theme.c.colOnSurface, 0.08))
            : Theme.c.colSettingsRow

    component Morph: NumberAnimation {
        duration: Theme.motion(Tokens.durationFastSpatial)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Tokens.curveExpressiveFastSpatial
    }
    Behavior on topLeftRadius { Morph {} }
    Behavior on bottomLeftRadius { Morph {} }
    Behavior on color {
        ColorAnimation { duration: Theme.motion(Tokens.durationEffects) }
    }

    RippleButton {
        id: resultButton
        anchors.fill: parent
        focusPolicy: Qt.NoFocus
        buttonRadius: row.endRadius
        colBackground: Tokens.withAlpha(Theme.c.colOnSurface, 0)
        colBackgroundHover: Tokens.withAlpha(Theme.c.colOnSurface, 0)
        colRipple: Tokens.withAlpha(Theme.c.colPrimary, 0.16)
        contentItem: Item {}

        onClicked: row.model.activate(row.entry)
        altAction: (event) => row.model.openMenu(row.entry, resultButton,
            event.x, event.y)

        RowLayout {
            id: rowLayout
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: iconLoader.sourceComponent === null ? 0 : 14

            // Icon: system 35 px, Material 30 px, big text
            // emoji, or none (dots SearchItem Loader).
            Loader {
                id: iconLoader
                active: true
                sourceComponent: {
                    switch (row.iconKind) {
                    case "material": return materialIconComponent
                    case "text": return bigTextComponent
                    case "system": return iconImageComponent
                    default: return null
                    }
                }
            }

            Component {
                id: iconImageComponent
                LauncherAppIcon {
                    icon: String(row.entry.iconName || "")
                    symbol: String(row.entry?.symbol || "apps")
                    running: row.entry.type === "App"
                        && row.model.runningIds[row.entry.id] === true
                    color: row.foregroundColor
                }
            }

            Component {
                id: materialIconComponent
                MaterialSymbol {
                    text: String(row.entry.iconName || "")
                    iconSize: Tokens.launcherMaterialIconSize
                    color: row.foregroundColor
                }
            }

            Component {
                id: bigTextComponent
                StyledText {
                    text: String(row.entry.iconName || "")
                    font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                    color: row.foregroundColor
                }
            }

            // Main text: type label (hidden for apps),
            // clipboard checkmark, link favicons, name
            // with match highlighting and previews.
            ColumnLayout {
                id: contentColumn
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 0

                StyledText {
                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                    color: row.selected ? Theme.c.colOnPrimaryContainer
                            : Theme.c.colOnSurfaceVariant
                        visible: text !== ""
                        text: row.entry.type === "App" ? String(row.entry.category || "")
                            : String(row.entry.type || "")
                }

                RowLayout {
                    id: nameRow
                    spacing: 0

                    // Copied clipboard entry checkmark.
                    Loader {
                        active: row.isCopiedClipboard
                        visible: active
                        sourceComponent: Rectangle {
                            implicitWidth: checkSymbol.implicitHeight
                            implicitHeight: checkSymbol.implicitHeight
                            radius: Tokens.radiusFull
                            color: Theme.c.colPrimary

                            MaterialSymbol {
                                id: checkSymbol
                                anchors.centerIn: parent
                                text: "check"
                                iconSize: Tokens.fontSizeNormal
                                color: Theme.c.m3onPrimary
                            }
                        }
                    }

                    // Favicons for links in the name.
                    Repeater {
                        model: row.model.itemQuery === row.displayName
                            ? [] : row.linkUrls
                        Favicon {
                            required property var modelData
                            size: nameText.implicitHeight
                            url: modelData
                        }
                    }

                    StyledText {
                        id: nameText
                        Layout.fillWidth: true
                        textFormat: Text.StyledText
                        font.pixelSize: Theme.fs(row.fontSize)
                        font.family: row.entry.fontType === "monospace"
                            ? Tokens.fontMono : Tokens.fontMain
                        color: row.foregroundColor
                        horizontalAlignment: Text.AlignLeft
                        elide: Text.ElideRight
                        text: row.visibleName
                    }
                }

                // Clipboard image preview.
                Loader {
                    Layout.fillWidth: true
                    active: String(row.entry.rawValue || "") !== ""
                        && row.model.cliphistEntryIsImage(row.entry.rawValue)
                    visible: active
                    sourceComponent: CliphistImage {
                        entry: String(row.entry.rawValue || "")
                        maxWidth: contentColumn.width
                        maxHeight: Tokens.launcherClipboardImageMaxHeight
                        blur: !!row.entry.blurImage
                    }
                }
            }

            // Verb hint on the selected row (Open, Copy, Run,
            // Search; clipboard rows have no verb).
            StyledText {
                Layout.fillWidth: false
                visible: row.isSelected
                font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                color: row.foregroundColor
                    horizontalAlignment: Text.AlignRight
                text: String(row.entry.verb || "")
            }

            // Per-result action buttons (max 4) with
            // tooltips, e.g. app desktop actions, clipboard
            // Copy / Delete.
            RowLayout {
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: Tokens.launcherItemPadV
                Layout.bottomMargin: -Tokens.launcherItemPadV
                spacing: Tokens.launcherActionButtonGap

                Repeater {
                    model: (row.entry.actions || []).slice(0, 4)

                    delegate: RippleButton {
                        id: actionButton
                        required property var modelData
                        focusPolicy: Qt.NoFocus
                        implicitHeight: Tokens.launcherActionButtonSize
                        implicitWidth: Tokens.launcherActionButtonSize
                        colBackgroundHover: Theme.c.colSecondaryContainerHover
                        colRipple: Theme.c.colSecondaryContainerActive

                        contentItem: Item {
                            Loader {
                                anchors.centerIn: parent
                                active: String(actionButton.modelData.iconType
                                    || "material") === "material"
                                    || String(actionButton.modelData.iconName
                                        || "") === ""
                                sourceComponent: MaterialSymbol {
                                    text: String(actionButton.modelData.iconName
                                        || "") || "video_settings"
                                    iconSize: Tokens.launcherActionIconSize
                                    color: row.foregroundColor
                                }
                            }
                            Loader {
                                anchors.centerIn: parent
                                active: actionButton.modelData.iconType === "system"
                                    && String(actionButton.modelData.iconName
                                        || "") !== ""
                                sourceComponent: IconImage {
                                    source: Quickshell.iconPath(
                                        String(actionButton.modelData.iconName
                                            || ""))
                                    implicitSize: Tokens.iconSize
                                }
                            }
                        }

                        onClicked: actionButton.modelData.execute()

                        StyledToolTip {
                            text: String(actionButton.modelData.name || "")
                            extraVisibleCondition: true
                        }
                    }
                }
            }
        }
    }
}
