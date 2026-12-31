import QtQuick
import QtQuick.Layouts
import "shared/OskLayouts.js" as Layouts

// On-screen keyboard layout rows — dots-hyprland `OskContent` (D-227).
// The layout is picked from ShellSettings.oskLayout and falls back to the
// layout module's default when unknown (dots falls back the same way).
Item {
    id: root

    readonly property var layouts: Layouts.byName
    readonly property string activeLayoutName: layouts.hasOwnProperty(
        ShellSettings.oskLayout) ? ShellSettings.oskLayout : Layouts.defaultLayout
    readonly property var currentLayout: layouts[activeLayoutName]

    implicitWidth: keyRows.implicitWidth
    implicitHeight: keyRows.implicitHeight

    ColumnLayout {
        id: keyRows
        anchors.fill: parent
        spacing: 5

        Repeater {
            model: root.currentLayout.keys

            delegate: RowLayout {
                id: keyRow
                required property var modelData
                spacing: 5

                Repeater {
                    model: keyRow.modelData
                    delegate: OskKey {
                        required property var modelData
                        keyData: modelData
                    }
                }
            }
        }
    }
}
