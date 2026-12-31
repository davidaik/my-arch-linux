import QtQuick
import Quickshell
import Qt5Compat.GraphicalEffects
import "shared"
import "shared/Tokens.js" as Tokens

// Cookie clock (dots CookieClock, D-201): rounded cookie (or sine) shape with
// dial marks, optional centre digits, hour/minute/second hands and a date
// indicator, driven by the Settings → Background → Widget: Clock cookie
// options. AI styling with Gemini is intentionally omitted (D-201, D-200).
Item {
    id: root

    property real implicitSize: 230

    readonly property string colShadow: Theme.c.colShadow
    readonly property string colBackground: Theme.c.colPrimaryContainer
    readonly property string colOnBackground: Tokens.mix(Theme.c.colSecondary,
        Theme.c.colPrimaryContainer, 0.15)
    readonly property string colBackgroundInfo: Tokens.mix(Theme.c.colPrimary,
        Theme.c.colPrimaryContainer, 0.55)
    readonly property string colHourHand: Theme.c.colPrimary
    readonly property string colMinuteHand: Theme.c.colTertiary
    readonly property string colSecondHand: Theme.c.colPrimary

    SystemClock {
        id: clock
        precision: ShellSettings.secondPrecision
            ? SystemClock.Seconds : SystemClock.Minutes
    }

    readonly property date now: clock.date
    readonly property var clockNumbers: {
        var t = root.now
        var h = t.getHours()
        var m = t.getMinutes()
        var sec = t.getSeconds()
        var parts = []
        if (ShellSettings.timeFormat === "hh:mm") {
            parts.push((h < 10 ? "0" : "") + h)
            parts.push((m < 10 ? "0" : "") + m)
            if (ShellSettings.secondPrecision)
                parts.push((sec < 10 ? "0" : "") + sec)
        } else {
            var h12 = h % 12
            if (h12 === 0)
                h12 = 12
            parts.push(String(h12))
            parts.push((m < 10 ? "0" : "") + m)
            if (ShellSettings.secondPrecision)
                parts.push((sec < 10 ? "0" : "") + sec)
            parts.push(ShellSettings.timeFormat === "h:mm AP"
                ? (h < 12 ? "AM" : "PM") : (h < 12 ? "am" : "pm"))
        }
        return parts
    }
    readonly property int clockHour: parseInt(clockNumbers[0]) % 12
    readonly property int clockMinute: now.getMinutes()
    readonly property int clockSecond: now.getSeconds()
    readonly property string dayText: Qt.locale().toString(now, "d")
    readonly property string monthText: Qt.locale().toString(now, "MM")
    readonly property string rotatingText: Qt.locale().toString(now, "ddd dd")

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    RotationAnimation on rotation {
        running: ShellSettings.bgCookieConstantlyRotate
        duration: 30000
        easing.type: Easing.Linear
        loops: Animation.Infinite
        from: 360
        to: 0
    }

    DropShadow {
        id: shadow
        source: ShellSettings.bgCookieUseSineCookie ? sineCookieLoader : cookieLoader
        anchors.fill: source
        radius: 8
        samples: 17
        color: root.colShadow
        transparentBorder: true
    }

    Loader {
        id: sineCookieLoader
        z: 0
        visible: false // DropShadow draws it
        active: ShellSettings.bgCookieUseSineCookie
        sourceComponent: SineCookie {
            implicitSize: root.implicitSize
            sides: ShellSettings.bgCookieSides
            color: root.colBackground
            constantlyRotate: ShellSettings.bgCookieConstantlyRotate
        }
    }
    Loader {
        id: cookieLoader
        z: 0
        visible: false // DropShadow draws it
        active: !ShellSettings.bgCookieUseSineCookie
        sourceComponent: MaterialCookie {
            implicitSize: root.implicitSize
            sides: ShellSettings.bgCookieSides
            color: root.colBackground
        }
    }

    CookieClockMarks {
        anchors.fill: parent
        color: root.colOnBackground
    }

    FadeLoader {
        id: hourMarksLoader
        anchors.centerIn: parent
        shown: ShellSettings.bgCookieHourMarks
        sourceComponent: CookieClockHourMarks {
            implicitSize: 135 * (1.75 - 0.75 * hourMarksLoader.opacity)
            color: root.colOnBackground
            markColor: Tokens.mix(root.colBackgroundInfo, root.colOnBackground, 0.5)
        }
    }

    FadeLoader {
        id: timeColumnLoader
        anchors.centerIn: parent
        shown: ShellSettings.bgCookieTimeIndicators
        scale: timeColumnLoader.shown ? 1 : 1.4
        sourceComponent: CookieClockTimeColumn {
            numbers: root.clockNumbers
            hourMarksEnabled: ShellSettings.bgCookieHourMarks
            color: root.colBackgroundInfo
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.motion(Tokens.durationResize)
                easing.type: Easing.OutCubic
            }
        }
    }

    FadeLoader {
        anchors.fill: parent
        z: 1
        shown: ShellSettings.bgCookieMinuteHandStyle !== "hide"
        sourceComponent: CookieClockMinuteHand {
            clockMinute: root.clockMinute
            style: ShellSettings.bgCookieMinuteHandStyle
            color: root.colMinuteHand
        }
    }

    FadeLoader {
        anchors.fill: parent
        z: ShellSettings.bgCookieHourHandStyle === "hollow" ? 0 : 2
        shown: ShellSettings.bgCookieHourHandStyle !== "hide"
        sourceComponent: CookieClockHourHand {
            clockHour: root.clockHour
            clockMinute: root.clockMinute
            style: ShellSettings.bgCookieHourHandStyle
            color: root.colHourHand
        }
    }

    FadeLoader {
        z: ShellSettings.bgCookieSecondHandStyle === "line" ? 2 : 3
        shown: ShellSettings.secondPrecision
            && ShellSettings.bgCookieSecondHandStyle !== "hide"
        anchors.fill: parent
        sourceComponent: CookieClockSecondHand {
            clockSecond: root.clockSecond
            style: ShellSettings.bgCookieSecondHandStyle
            color: root.colSecondHand
        }
    }

    // Centre dot
    FadeLoader {
        z: 4
        anchors.centerIn: parent
        shown: ShellSettings.bgCookieMinuteHandStyle !== "bold"
        sourceComponent: Rectangle {
            color: ShellSettings.bgCookieMinuteHandStyle === "medium"
                ? root.colBackground : root.colMinuteHand
            implicitWidth: 6
            implicitHeight: implicitWidth
            radius: width / 2
        }
    }

    FadeLoader {
        anchors.fill: parent
        shown: ShellSettings.bgCookieDateStyle !== "hide"
        sourceComponent: CookieClockDate {
            style: ShellSettings.bgCookieDateStyle
            color: root.colOnBackground
            dayText: root.dayText
            monthText: root.monthText
            rotatingText: root.rotatingText
            clockSecond: root.clockSecond
        }
    }
}
