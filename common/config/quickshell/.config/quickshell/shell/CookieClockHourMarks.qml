import QtQuick

// Extra inner hour marks in the middle of the cookie clock (dots HourMarks,
// D-201): a filled circle with 12 marks.
Item {
    id: root

    property real implicitSize: 135
    property real markLength: 12
    property real markWidth: 4
    property string color: Theme.c.colOnSecondaryContainer
    property string markColor: Theme.c.colSecondaryContainer
    property real padding: 8

    Rectangle {
        color: root.color
        anchors.centerIn: parent
        implicitWidth: root.implicitSize
        implicitHeight: root.implicitSize
        radius: width / 2

        Repeater {
            model: 12
            Item {
                required property int index
                anchors.fill: parent
                rotation: 360 / 12 * index

                Rectangle {
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                        leftMargin: root.padding
                    }
                    implicitWidth: root.markLength
                    implicitHeight: root.markWidth
                    radius: width / 2
                    color: root.markColor
                }
            }
        }
    }
}
