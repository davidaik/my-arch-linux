pragma Singleton

// KeyringStorage — small sensitive records in the login keyring (D-215).
//
// Ported from dots-hyprland `services/KeyringStorage.qml`: the whole record is
// stored as one JSON blob in gnome-keyring via the libsecret `secret-tool`
// helper, keyed by `application=my-arch-linux`. The AI service keeps its API
// keys under `apiKeys.<key_id>`. Unlocking is handled by PAM at login and the
// in-shell lock screen's "also unlock keyring" (`scripts/keyring-unlock.sh`).

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    signal dataChanged()

    property bool loaded: false
    property var keyringData: ({})

    readonly property string applicationId: "my-arch-linux"
    readonly property string keyringLabel: applicationId + " Safe Storage"

    function setNestedField(path, value) {
        if (!root.keyringData)
            root.keyringData = {}
        var keys = path
        var obj = root.keyringData
        var parents = [obj]
        for (var i = 0; i < keys.length - 1; ++i) {
            if (!obj[keys[i]] || typeof obj[keys[i]] !== "object")
                obj[keys[i]] = {}
            obj = obj[keys[i]]
            parents.push(obj)
        }
        obj[keys[keys.length - 1]] = value
        // Reassign parents bottom-up so QML change notifications fire.
        for (var j = keys.length - 2; j >= 0; --j) {
            var parent = parents[j]
            var key = keys[j]
            parent[key] = Object.assign({}, parent[key])
        }
        root.keyringData = Object.assign({}, root.keyringData)
        saveKeyringData()
    }

    function fetchKeyringData() {
        getData.running = true
    }

    function saveKeyringData() {
        saveData.stdinEnabled = true
        saveData.running = true
    }

    Process {
        id: saveData
        command: [
            "secret-tool", "store", "--label=" + root.keyringLabel,
            "application", root.applicationId
        ]
        onRunningChanged: {
            if (saveData.running) {
                saveData.write(JSON.stringify(root.keyringData))
                root.dataChanged()
                stdinEnabled = false
            }
        }
    }

    Process {
        id: getData
        command: ["bash", "-c",
            "secret-tool lookup application " + root.applicationId + " 2>/dev/null"]
        stdout: StdioCollector {
            id: keyringDataOutputCollector
            onStreamFinished: {
                var data = String(keyringDataOutputCollector.text || "").trim()
                if (data.length === 0 || data.charAt(0) !== String.fromCharCode(123))
                    return
                try {
                    root.keyringData = JSON.parse(data)
                } catch (e) {
                    console.error("[KeyringStorage] Failed to parse keyring data — reinitializing")
                    root.keyringData = {}
                    root.saveKeyringData()
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 && (!root.keyringData || Object.keys(root.keyringData).length === 0)) {
                root.keyringData = {}
                root.saveKeyringData()
            }
            root.loaded = true
        }
    }

    Component.onCompleted: fetchKeyringData()
}
