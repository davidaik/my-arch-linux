import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Region selector (dots-hyprland regionSelector; parity row "Region selector").
//
// Owns the open state and the requested action/selection mode, and creates one
// frozen full-screen selection surface (RegionSelection.qml) per monitor while
// open. Actions:
//   screenshot        rectangular snip -> clipboard (right-click -> annotate)
//   edit              rectangular snip -> satty/swappy
//   search            Google Lens (circle selection when
//                     ShellSettings.regionSearchUseCircleSelection is on)
//   ocr               recognize text -> clipboard
//   record            record the selected region (no audio)
//   recordWithSound   record the selected region with system audio
// Pressing record again while a recording is running stops it (the selection
// surface checks `pidof wf-recorder` before showing).
//
// IPC (run through the shell's Quickshell instance):
//   qs -c shell ipc call region screenshot
//   qs -c shell ipc call region edit
//   qs -c shell ipc call region search
//   qs -c shell ipc call region ocr
//   qs -c shell ipc call region record
//   qs -c shell ipc call region recordWithSound
//
// Global shortcuts (Hyprland `hl.dsp.global("quickshell:<name>")`):
//   regionScreenshot, regionSearch, regionOcr, regionRecord,
//   regionRecordWithSound
Scope {
    id: root

    property bool open: false
    property var action: RegionSelection.SnipAction.Copy
    property var selectionMode: RegionSelection.SelectionMode.RectCorners

    function dismiss() {
        root.open = false
    }

    function screenshot() {
        root.action = RegionSelection.SnipAction.Copy
        root.selectionMode = RegionSelection.SelectionMode.RectCorners
        root.open = true
    }

    function edit() {
        root.action = RegionSelection.SnipAction.Edit
        root.selectionMode = RegionSelection.SelectionMode.RectCorners
        root.open = true
    }

    function search() {
        root.action = RegionSelection.SnipAction.Search
        root.selectionMode = ShellSettings.regionSearchUseCircleSelection
            ? RegionSelection.SelectionMode.Circle
            : RegionSelection.SelectionMode.RectCorners
        root.open = true
    }

    function ocr() {
        root.action = RegionSelection.SnipAction.CharRecognition
        root.selectionMode = RegionSelection.SelectionMode.RectCorners
        root.open = true
    }

    function startRecording(recordAction) {
        root.action = recordAction
        root.selectionMode = RegionSelection.SelectionMode.RectCorners
        // Re-open (next event loop turn) when the selector is already open so
        // the frozen capture and the `pidof wf-recorder` check run again —
        // that check stops an active recording instead of starting a new one.
        if (root.open) {
            root.open = false
            Qt.callLater(function () { root.open = true })
        } else {
            root.open = true
        }
    }

    function record() {
        root.startRecording(RegionSelection.SnipAction.Record)
    }

    function recordWithSound() {
        root.startRecording(RegionSelection.SnipAction.RecordWithSound)
    }

    Variants {
        model: Quickshell.screens
        delegate: Loader {
            id: selectorLoader
            required property var modelData
            active: root.open
            sourceComponent: RegionSelection {
                screen: selectorLoader.modelData
                action: root.action
                selectionMode: root.selectionMode
                onDismiss: root.dismiss()
            }
        }
    }

    IpcHandler {
        target: "region"

        function screenshot(): void {
            root.screenshot()
        }

        function edit(): void {
            root.edit()
        }

        function search(): void {
            root.search()
        }

        function ocr(): void {
            root.ocr()
        }

        function record(): void {
            root.record()
        }

        function recordWithSound(): void {
            root.recordWithSound()
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "regionScreenshot"
        description: "Takes a screenshot of the selected region"
        onPressed: root.screenshot()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "regionSearch"
        description: "Searches the selected region with Google Lens"
        onPressed: root.search()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "regionOcr"
        description: "Recognizes text in the selected region"
        onPressed: root.ocr()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "regionRecord"
        description: "Records the selected region"
        onPressed: root.record()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "regionRecordWithSound"
        description: "Records the selected region with sound"
        onPressed: root.recordWithSound()
    }
}
