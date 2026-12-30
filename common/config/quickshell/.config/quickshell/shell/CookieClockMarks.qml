import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Cookie clock dial marks (dots MinuteMarks, D-201): dots, full line dial,
// 3-6-9-12 hour numbers or none, per the "Dial style" pills.
Item {
    id: root

    property string style: ShellSettings.bgCookieDialNumberStyle
    property color color: Theme.c.colOnSecondaryContainer

    // 12 dots
    FadeLoader {
        anchors.fill: parent
        anchors.margins: 10
        shown: root.style === "dots"
        sourceComponent: Item {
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
                            leftMargin: 20
                        }
                        implicitWidth: 12
                        implicitHeight: 12
                        radius: implicitWidth / 2
                        color: root.color
                    }
                }
            }
        }
    }

    // 3-6-9-12 hour numbers
    FadeLoader {
        anchors.fill: parent
        shown: root.style === "numbers"
        sourceComponent: Item {
            Repeater {
                model: 4
                Item {
                    id: numberItem
                    required property int index
                    rotation: 360 / 4 * (index + 1)
                    anchors.fill: parent
                    Item {
                        implicitWidth: 80
                        implicitHeight: implicitWidth
                        anchors {
                            top: parent.top
                            horizontalCenter: parent.horizontalCenter
                            topMargin: 20
                        }
                        Text {
                            anchors.centerIn: parent
                            text: String(12 / 4 * (numberItem.index + 1))
                            rotation: -numberItem.rotation
                            color: root.color
                            renderType: Text.NativeRendering
                            textFormat: Text.PlainText
                            font {
                                family: Tokens.fontReading
                                pixelSize: Theme.fs(80)
                                weight: Font.Black
                            }
                        }
                    }
                }
            }
        }
    }

    // Full dial: 12 hour lines and 60 minute lines
    FadeLoader {
        anchors.fill: parent
        anchors.margins: 10
        shown: root.style === "full"
        sourceComponent: Item {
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
                            leftMargin: 20
                        }
                        implicitWidth: 18
                        implicitHeight: 4
                        radius: implicitWidth / 2
                        color: root.color
                    }
                }
            }
            Repeater {
                model: 60
                Item {
                    required property int index
                    anchors.fill: parent
                    rotation: 360 / 60 * index
                    Rectangle {
                        anchors {
                            left: parent.left
                            verticalCenter: parent.verticalCenter
                            leftMargin: 20
                        }
                        implicitWidth: 7
                        implicitHeight: 2
                        radius: implicitWidth / 2
                        color: root.color
                    }
                }
            }
        }
    }
}
