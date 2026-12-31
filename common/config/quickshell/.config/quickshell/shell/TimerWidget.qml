import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "shared"
import "shared/Tokens.js" as Tokens

// Timer bottom widget — dots-hyprland `PomodoroWidget` (D-227, CC-2):
// Pomodoro and Stopwatch tabs. Space/S pauses or resumes, R resets,
// L records a stopwatch lap, PageUp/PageDown switch tabs.
Item {
    id: root

    Keys.onPressed: (event) => {
        if ((event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp)
            && event.modifiers === Qt.NoModifier) {
            if (event.key === Qt.Key_PageDown)
                tabBar.incrementCurrentIndex()
            else
                tabBar.decrementCurrentIndex()
            event.accepted = true
        } else if (event.key === Qt.Key_Space || event.key === Qt.Key_S) {
            if (tabBar.currentIndex === 0)
                TimerService.togglePomodoro()
            else
                TimerService.toggleStopwatch()
            event.accepted = true
        } else if (event.key === Qt.Key_R) {
            if (tabBar.currentIndex === 0)
                TimerService.resetPomodoro()
            else
                TimerService.stopwatchReset()
            event.accepted = true
        } else if (event.key === Qt.Key_L) {
            TimerService.stopwatchRecordLap()
            event.accepted = true
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        SecondaryTabBar {
            id: tabBar
            currentIndex: swipeView.currentIndex

            SecondaryTabButton {
                buttonText: "Pomodoro"
                buttonIcon: "search_activity"
                onClicked: swipeView.currentIndex = 0
            }
            SecondaryTabButton {
                buttonText: "Stopwatch"
                buttonIcon: "timer"
                onClicked: swipeView.currentIndex = 1
            }
        }

        SwipeView {
            id: swipeView
            Layout.topMargin: Tokens.gapMedium
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Tokens.gapMedium
            clip: true
            currentIndex: tabBar.currentIndex

            // --- Pomodoro ----------------------------------------------------
            Item {
                id: pomodoroTab

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Tokens.gapLarge

                    CircularProgress {
                        Layout.alignment: Qt.AlignHCenter
                        lineWidth: 8
                        value: TimerService.pomodoroLapDuration > 0
                            ? TimerService.pomodoroSecondsLeft
                                / TimerService.pomodoroLapDuration : 0
                        implicitSize: 180
                        enableAnimation: true

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 0

                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: {
                                    const minutes = Math.floor(
                                        TimerService.pomodoroSecondsLeft / 60)
                                        .toString().padStart(2, "0")
                                    const seconds = Math.floor(
                                        TimerService.pomodoroSecondsLeft % 60)
                                        .toString().padStart(2, "0")
                                    return minutes + ":" + seconds
                                }
                                font.pixelSize: Theme.fs(Tokens.controlBottomGroupTimerDigitsSize)
                                color: Theme.c.m3onSurface
                            }
                            StyledText {
                                Layout.alignment: Qt.AlignHCenter
                                text: TimerService.pomodoroLongBreak ? "Long break"
                                    : TimerService.pomodoroBreak ? "Break" : "Focus"
                                font.pixelSize: Theme.fs(Tokens.fontSizeNormal)
                                color: Theme.c.colSubtext
                            }
                        }

                        Rectangle {
                            radius: Tokens.radiusFull
                            color: Theme.c.colLayer2
                            anchors {
                                right: parent.right
                                bottom: parent.bottom
                            }
                            implicitWidth: 36
                            implicitHeight: implicitWidth

                            StyledText {
                                anchors.centerIn: parent
                                color: Theme.c.colOnLayer2
                                text: String(TimerService.pomodoroCycle + 1)
                            }
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: Tokens.gapMedium

                        RippleButton {
                            implicitHeight: 35
                            implicitWidth: 90
                            buttonRadius: Tokens.radiusFull
                            colBackground: TimerService.pomodoroRunning
                                ? Theme.c.colSecondaryContainer : Theme.c.colPrimary
                            colBackgroundHover: TimerService.pomodoroRunning
                                ? Theme.c.colSecondaryContainerHover : Theme.c.colPrimaryHover
                            colRipple: TimerService.pomodoroRunning
                                ? Theme.c.colSecondaryContainerActive : Theme.c.colPrimaryActive
                            onClicked: TimerService.togglePomodoro()
                            contentItem: StyledText {
                                anchors.centerIn: parent
                                horizontalAlignment: Text.AlignHCenter
                                text: TimerService.pomodoroRunning ? "Pause"
                                    : (TimerService.pomodoroSecondsLeft
                                        === TimerService.focusTime) ? "Start" : "Resume"
                                color: TimerService.pomodoroRunning
                                    ? Theme.c.colOnSecondaryContainer : Theme.c.colOnPrimary
                                font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                            }
                        }

                        RippleButton {
                            implicitHeight: 35
                            implicitWidth: 90
                            buttonRadius: Tokens.radiusFull
                            enabled: (TimerService.pomodoroSecondsLeft
                                < TimerService.pomodoroLapDuration)
                                || TimerService.pomodoroCycle > 0
                                || TimerService.pomodoroBreak
                            colBackground: Theme.c.colErrorContainer
                            colBackgroundHover: Theme.c.colErrorContainerHover
                            colRipple: Theme.c.colErrorContainerActive
                            onClicked: TimerService.resetPomodoro()
                            contentItem: StyledText {
                                anchors.centerIn: parent
                                horizontalAlignment: Text.AlignHCenter
                                text: "Reset"
                                color: Theme.c.colOnErrorContainer
                                font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                            }
                        }
                    }
                }
            }

            // --- Stopwatch ---------------------------------------------------
            Item {
                id: stopwatchTab

                Item {
                    anchors.fill: parent
                    anchors.topMargin: Tokens.gapSmall
                    anchors.leftMargin: Tokens.gapLarge
                    anchors.rightMargin: Tokens.gapLarge

                    Column {
                        id: elapsedIndicator
                        x: controlButtons.x + Tokens.gapSmall
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 0

                        Row {
                            spacing: 0
                            StyledText {
                                font.pixelSize: Theme.fs(Tokens.controlBottomGroupTimerDigitsSize)
                                color: Theme.c.m3onSurface
                                text: {
                                    const totalSeconds = Math.floor(
                                        TimerService.stopwatchTime) / 100
                                    const minutes = Math.floor(totalSeconds / 60)
                                        .toString().padStart(2, "0")
                                    const seconds = Math.floor(totalSeconds % 60)
                                        .toString().padStart(2, "0")
                                    return minutes + ":" + seconds
                                }
                            }
                            StyledText {
                                font.pixelSize: Theme.fs(Tokens.controlBottomGroupTimerDigitsSize)
                                color: Theme.c.colSubtext
                                text: ":"
                                    + (Math.floor(TimerService.stopwatchTime) % 100)
                                        .toString().padStart(2, "0")
                            }
                        }
                    }

                    StyledListView {
                        id: lapsList
                        anchors {
                            top: parent.top
                            bottom: controlButtons.top
                            left: parent.left
                            right: parent.right
                            topMargin: TimerService.stopwatchLaps.length > 0
                                ? Tokens.gapLarge * 2 : 0
                            bottomMargin: Tokens.gapLarge
                        }
                        spacing: Tokens.gapSmall
                        clip: true
                        popin: true
                        model: ScriptModel {
                            values: TimerService.stopwatchLaps.map(
                                function(v, i, arr) {
                                    return arr[arr.length - 1 - i]
                                })
                        }
                        delegate: Rectangle {
                            id: lapItem
                            required property int index
                            required property var modelData
                            property var horizontalPadding: Tokens.gapMedium
                            property var verticalPadding: Tokens.gapSmall
                            width: lapsList.width
                            implicitHeight: lapRow.implicitHeight
                                + verticalPadding * 2
                            color: Theme.c.colLayer2
                            radius: Tokens.radiusSmall

                            RowLayout {
                                id: lapRow
                                anchors {
                                    fill: parent
                                    leftMargin: lapItem.horizontalPadding
                                    rightMargin: lapItem.horizontalPadding
                                    topMargin: lapItem.verticalPadding
                                    bottomMargin: lapItem.verticalPadding
                                }

                                StyledText {
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                    color: Theme.c.colSubtext
                                    text: (TimerService.stopwatchLaps.length
                                        - lapItem.index) + "."
                                }
                                StyledText {
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                    text: {
                                        const lapTime = lapItem.modelData
                                        const hs = (Math.floor(lapTime) % 100)
                                            .toString().padStart(2, "0")
                                        const totalSeconds = Math.floor(lapTime) / 100
                                        const minutes = Math.floor(totalSeconds / 60)
                                            .toString().padStart(2, "0")
                                        const seconds = Math.floor(totalSeconds % 60)
                                            .toString().padStart(2, "0")
                                        return minutes + ":" + seconds + "." + hs
                                    }
                                }
                                Item {
                                    Layout.fillWidth: true
                                }
                                StyledText {
                                    font.pixelSize: Theme.fs(Tokens.fontSizeSmaller)
                                    color: Theme.c.colPrimary
                                    text: {
                                        const originalIndex = TimerService.stopwatchLaps.length
                                            - lapItem.index - 1
                                        const lastTime = originalIndex > 0
                                            ? TimerService.stopwatchLaps[originalIndex - 1] : 0
                                        const lapTime = lapItem.modelData - lastTime
                                        const hs = (Math.floor(lapTime) % 100)
                                            .toString().padStart(2, "0")
                                        const totalSeconds = Math.floor(lapTime) / 100
                                        const minutes = Math.floor(totalSeconds / 60)
                                            .toString().padStart(2, "0")
                                        const seconds = Math.floor(totalSeconds % 60)
                                            .toString().padStart(2, "0")
                                        return "+" + (minutes === "00" ? "" : minutes + ":")
                                            + seconds + "." + hs
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        id: controlButtons
                        anchors {
                            horizontalCenter: parent.horizontalCenter
                            bottom: parent.bottom
                            bottomMargin: Tokens.gapSmall
                        }
                        spacing: Tokens.gapSmall

                        RippleButton {
                            implicitHeight: 35
                            implicitWidth: 90
                            buttonRadius: Tokens.radiusFull
                            colBackground: TimerService.stopwatchRunning
                                ? Theme.c.colSecondaryContainer : Theme.c.colPrimary
                            colBackgroundHover: TimerService.stopwatchRunning
                                ? Theme.c.colSecondaryContainerHover : Theme.c.colPrimaryHover
                            colRipple: TimerService.stopwatchRunning
                                ? Theme.c.colSecondaryContainerActive : Theme.c.colPrimaryActive
                            onClicked: TimerService.toggleStopwatch()
                            contentItem: StyledText {
                                horizontalAlignment: Text.AlignHCenter
                                color: TimerService.stopwatchRunning
                                    ? Theme.c.colOnSecondaryContainer : Theme.c.colOnPrimary
                                text: TimerService.stopwatchRunning ? "Pause"
                                    : TimerService.stopwatchTime === 0 ? "Start" : "Resume"
                                font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                            }
                        }

                        RippleButton {
                            implicitHeight: 35
                            implicitWidth: 90
                            buttonRadius: Tokens.radiusFull
                            enabled: TimerService.stopwatchTime > 0
                                || TimerService.stopwatchLaps.length > 0
                            colBackground: TimerService.stopwatchRunning
                                ? Theme.c.colLayer2 : Theme.c.colErrorContainer
                            colBackgroundHover: TimerService.stopwatchRunning
                                ? Theme.c.colLayer2Hover : Theme.c.colErrorContainerHover
                            colRipple: TimerService.stopwatchRunning
                                ? Theme.c.colLayer2Active : Theme.c.colErrorContainerActive
                            onClicked: {
                                if (TimerService.stopwatchRunning)
                                    TimerService.stopwatchRecordLap()
                                else
                                    TimerService.stopwatchReset()
                            }
                            contentItem: StyledText {
                                horizontalAlignment: Text.AlignHCenter
                                text: TimerService.stopwatchRunning ? "Lap" : "Reset"
                                color: TimerService.stopwatchRunning
                                    ? Theme.c.colOnLayer2 : Theme.c.colOnErrorContainer
                                font.pixelSize: Theme.fs(Tokens.fontSizeLarger)
                            }
                        }
                    }
                }
            }
        }
    }
}
