pragma Singleton

// To-do list state — dots-hyprland `Todo` service (D-227, CC-2 bottom widget).
// Each item is { content, done }. Persisted as JSON in
// ~/.config/quickshell-state/todo.json.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var list: []
    property bool loaded: false
    readonly property string filePath: ShellState.stateDir + "/todo.json"

    function save() {
        todoFile.setText(JSON.stringify(root.list))
    }

    function addTask(desc) {
        const text = String(desc || "")
        if (text === "")
            return
        const next = (root.list || []).slice()
        next.push({ "content": text, "done": false })
        root.list = next
        save()
    }

    function markDone(index) {
        if (index < 0 || index >= root.list.length)
            return
        const next = root.list.slice()
        next[index] = { "content": next[index].content, "done": true }
        root.list = next
        save()
    }

    function markUnfinished(index) {
        if (index < 0 || index >= root.list.length)
            return
        const next = root.list.slice()
        next[index] = { "content": next[index].content, "done": false }
        root.list = next
        save()
    }

    function deleteItem(index) {
        if (index < 0 || index >= root.list.length)
            return
        const next = root.list.slice()
        next.splice(index, 1)
        root.list = next
        save()
    }

    function loadText(text) {
        try {
            const parsed = JSON.parse(String(text || "[]"))
            root.list = Array.isArray(parsed) ? parsed : []
        } catch (e) {
            root.list = []
        }
        root.loaded = true
    }

    FileView {
        id: todoFile
        path: root.filePath
        preload: true
        printErrors: false
        onLoaded: root.loadText(todoFile.text())
        onLoadFailed: {
            root.list = []
            root.loaded = true
            todoFile.setText(JSON.stringify(root.list))
        }
        onFileChanged: reload()
        watchChanges: true
    }
}
