import QtQuick
import QtQuick.Layouts
import "Tokens.js" as Tokens

// The modal dialog of the shell (D-335, see "Dialogs" in design-system.md):
// half-transparent scrim and a centred Material 3 Expressive card with icon
// badge, title, supporting text, content and action buttons. Three types:
//   confirm  `centered: true`: icon above a centred title, equal-width buttons,
//            keyboard focus starts on the first button (Cancel)
//   form     icon beside the title, buttons at the right, `initialFocus` field
//   panel    like form, with grouped content and one Done button
// Controlled: bind `show`. Esc and a click outside emit dismiss(). Tab stays
// inside, and the keyboard focus returns to where it was on close. Content that
// does not fit scrolls. `radius` is that of the surface the scrim covers.
Rectangle {
    id: root

    property bool show: false
    property string icon: ""
    property string title: ""
    property string text: ""
    property bool centered: false
    // Data can be lost: the badge takes the error colours. Set `danger` on the
    // button that does it as well.
    property bool danger: false
    property real dialogWidth: Tokens.dialogWidth
    // > 0 fixes the height, for dialogs that hold a list.
    property real dialogHeight: 0
    property real dialogMargin: Tokens.dialogMargin
    property Item initialFocus: null
    property Item returnFocus: null
    default property alias content: contentColumn.data
    property alias actions: actionRow.data
    // Height the card wants, without the limit of the surface.
    readonly property real backgroundHeight: dialogHeight > 0 ? dialogHeight
        : frame.implicitHeight + Tokens.dialogPadding * 2

    signal dismiss()

    function takeFocus() {
        if (!root.show)
            return
        var target = root.initialFocus
        if (!target && root.centered && actionRow.children.length > 0)
            target = actionRow.children[0]
        ;(target || card).forceActiveFocus()
    }

    color: Theme.c.colScrim50
    opacity: show ? 1 : 0
    visible: show || opacity > 0
    enabled: show
    z: 2600

    onShowChanged: {
        if (show) {
            returnFocus = root.Window.activeFocusItem
            Qt.callLater(root.takeFocus)
        } else if (returnFocus) {
            returnFocus.forceActiveFocus()
            returnFocus = null
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.motion(Tokens.durationExit)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Tokens.curveExpressiveEffects
        }
    }

    Keys.onEscapePressed: root.dismiss()

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onClicked: root.dismiss()
        onWheel: (wheel) => { wheel.accepted = true }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(root.dialogWidth, parent.width - root.dialogMargin * 2)
        height: Math.min(root.backgroundHeight, parent.height - root.dialogMargin * 2)
        radius: Tokens.dialogRadius
        color: Theme.c.colSurfaceContainerHigh
        scale: root.show ? 1 : Tokens.dialogClosedScale

        Keys.onTabPressed: startGuard.nextItemInFocusChain(true).forceActiveFocus()
        Keys.onBacktabPressed: endGuard.nextItemInFocusChain(false).forceActiveFocus()

        Behavior on scale {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationFastSpatial)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Tokens.curveExpressiveFastSpatial
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
        }

        // Tab past either end continues at the other end of the dialog.
        Item {
            id: startGuard
            activeFocusOnTab: true
            onActiveFocusChanged: if (activeFocus)
                endGuard.nextItemInFocusChain(false).forceActiveFocus()
        }

        ColumnLayout {
            id: frame
            anchors.fill: parent
            anchors.margins: Tokens.dialogPadding
            // Sections set their own gap, so an empty one takes no space.
            spacing: 0

            GridLayout {
                Layout.fillWidth: true
                columns: root.centered ? 1 : 2
                columnSpacing: Tokens.dialogGap
                rowSpacing: Tokens.dialogGap

                MaterialShapeWrappedMaterialSymbol {
                    visible: root.icon !== ""
                    Layout.alignment: root.centered ? Qt.AlignHCenter : Qt.AlignVCenter
                    shape: MaterialShape.Shape.Cookie9Sided
                    text: root.icon
                    iconSize: root.centered ? Tokens.dialogIconSize : Tokens.iconSizeLarge
                    padding: root.centered ? Tokens.dialogIconPad : Tokens.gapMedium
                    color: root.danger ? Theme.c.colErrorContainer : Theme.c.colSecondaryContainer
                    colSymbol: root.danger ? Theme.c.colOnErrorContainer
                        : Theme.c.colOnSecondaryContainer
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.title
                    horizontalAlignment: root.centered ? Text.AlignHCenter : Text.AlignLeft
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    color: Theme.c.colOnSurface
                    font.family: Tokens.fontTitle
                    font.pixelSize: Theme.fs(Tokens.fontSizeHuge)
                    font.variableAxes: Tokens.roundedAxes(Tokens.weightTitle)
                }
            }

            StyledText {
                visible: root.text !== ""
                Layout.topMargin: Tokens.dialogGap
                Layout.fillWidth: true
                text: root.text
                horizontalAlignment: root.centered ? Text.AlignHCenter : Text.AlignLeft
                wrapMode: Text.Wrap
                color: Theme.c.colOnSurfaceVariant
                font.pixelSize: Theme.fs(Tokens.fontSizeSmall)
            }

            StyledFlickable {
                id: flick
                Layout.fillWidth: true
                Layout.topMargin: root.dialogHeight > 0 || implicitHeight > 0
                    ? Tokens.dialogGap : 0
                Layout.fillHeight: true
                implicitHeight: contentColumn.implicitHeight
                contentWidth: width
                // A fixed-height dialog gives its list the remaining space.
                contentHeight: root.dialogHeight > 0 ? height
                    : Math.max(height, contentColumn.implicitHeight)
                interactive: contentHeight > height
                fasterTouchpadScroll: interactive
                clip: interactive

                ColumnLayout {
                    id: contentColumn
                    width: flick.width
                    height: flick.contentHeight
                    spacing: Tokens.gapMedium
                }
            }

            RowLayout {
                id: actionRow
                // Read by DialogButton: equal widths in a confirm dialog.
                readonly property bool stretchButtons: root.centered

                function step(from, forward) {
                    var n = children.length
                    for (var i = 1; i < n; i++) {
                        var item = children[(from + (forward ? i : n - i)) % n]
                        if (item.visible && item.enabled) {
                            item.forceActiveFocus()
                            return
                        }
                    }
                }

                visible: children.length > 0
                Layout.fillWidth: root.centered
                Layout.alignment: Qt.AlignRight
                Layout.topMargin: Tokens.dialogPadding
                spacing: Tokens.dialogButtonGap

                Keys.onPressed: (event) => {
                    if (event.key !== Qt.Key_Left && event.key !== Qt.Key_Right)
                        return
                    for (var i = 0; i < children.length; i++) {
                        if (children[i].activeFocus) {
                            step(i, event.key === Qt.Key_Right)
                            event.accepted = true
                            return
                        }
                    }
                }
            }
        }

        Item {
            id: endGuard
            activeFocusOnTab: true
            onActiveFocusChanged: if (activeFocus)
                startGuard.nextItemInFocusChain(true).forceActiveFocus()
        }
    }
}
