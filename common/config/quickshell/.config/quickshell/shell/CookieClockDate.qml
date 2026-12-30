import QtQuick
import "shared"
import "shared/Tokens.js" as Tokens

// Cookie clock date indicator (dots DateIndicator, D-201): bubble (day +
// month bubbles), border (rotating date text) or rect (day number box).
Item {
    id: root

    property string style: ShellSettings.bgCookieDateStyle
    property color color: Theme.c.colOnSecondaryContainer
    property real dateSquareSize: 64
    property string dayText: ""
    property string monthText: ""
    property string rotatingText: ""
    property int clockSecond: 0

    // Rotating date (dateStyle "border")
    FadeLoader {
        anchors.fill: parent
        shown: root.style === "border"
        sourceComponent: CookieClockRotatingDate {
            dateText: root.rotatingText
            style: "border"
            color: root.color
            clockSecond: root.clockSecond
        }
    }

    // Rectangle date (only today's number) on the right side of the clock
    FadeLoader {
        id: rectLoader
        shown: root.style === "rect"
        anchors {
            verticalCenter: parent.verticalCenter
            right: parent.right
            rightMargin: 40 - rectLoader.opacity * 30
        }
        sourceComponent: CookieClockRectangleDate {
            dayText: root.dayText
        }
    }

    // Bubble style: day of month
    FadeLoader {
        id: dayBubbleLoader
        shown: root.style === "bubble"
        property real targetSize: root.dateSquareSize * opacity
        anchors {
            left: parent.left
            top: parent.top
        }
        sourceComponent: CookieClockBubbleDate {
            implicitWidth: dayBubbleLoader.targetSize
            implicitHeight: dayBubbleLoader.targetSize
            isMonth: false
            targetSize: dayBubbleLoader.targetSize
            label: root.dayText
        }
    }

    // Bubble style: month
    FadeLoader {
        id: monthBubbleLoader
        shown: root.style === "bubble"
        property real targetSize: root.dateSquareSize * opacity
        anchors {
            right: parent.right
            bottom: parent.bottom
        }
        sourceComponent: CookieClockBubbleDate {
            implicitWidth: monthBubbleLoader.targetSize
            implicitHeight: monthBubbleLoader.targetSize
            isMonth: true
            targetSize: monthBubbleLoader.targetSize
            label: root.monthText
        }
    }
}
