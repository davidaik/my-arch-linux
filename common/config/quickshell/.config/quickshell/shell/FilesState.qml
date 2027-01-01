pragma Singleton

// FilesState — runtime state for the Files surface (FILES-11, FILES-15,
// FILES-18, FILES-19, FILES-22, FILES-57; D-258, D-259, D-262, D-265, D-283).
//
// Stored in ~/.config/quickshell-state/files-state.json (written atomically by
// FileView) and separate from the user preferences in ShellSettings /
// settings.json:
//   bookmarks   array of folder paths (Ctrl+D / sidebar context menu)
//   starred     array of starred item paths (keyed by path)
//   lastView    "grid" | "list" (the last used view is restored, D-259)
//   gridZoom    0…3 discrete icon-size step (D-265)
//   listZoom    0…3 discrete row-height step
//   sortKey / sortReverse / foldersFirst — sort overrides made in the UI
//   recentRemoved  paths hidden from the Recent view (D-257)

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string stateDir: home + "/.config/quickshell-state"
    readonly property string statePath: stateDir + "/files-state.json"

    property var bookmarks: []
    property var starred: []
    property string lastView: ""
    property int gridZoom: 1
    property int listZoom: 1
    property string sortKey: ""
    property bool sortReverse: false
    property bool foldersFirstOverride: true
    property bool hasFoldersFirstOverride: false
    property var recentRemoved: []
    property bool loading: false
    property bool loaded: false

    function load(text) {
        var p = null
        try {
            p = JSON.parse(String(text || "{}"))
        } catch (e) {
            p = null
        }
        if (!p || typeof p !== "object")
            p = {}
        loading = true
        bookmarks = Array.isArray(p.bookmarks) ? p.bookmarks.filter(function (b) {
            return typeof b === "string" && b !== ""
        }) : []
        starred = Array.isArray(p.starred) ? p.starred.filter(function (b) {
            return typeof b === "string" && b !== ""
        }) : []
        lastView = (p.lastView === "list" || p.lastView === "grid") ? p.lastView : ""
        gridZoom = Math.max(0, Math.min(3, Math.round(Number(p.gridZoom || 0) || 0)))
        listZoom = Math.max(0, Math.min(3, Math.round(Number(p.listZoom || 0) || 0)))
        sortKey = ["name", "modified", "created", "size", "type"].indexOf(String(p.sortKey || "")) >= 0
            ? String(p.sortKey) : ""
        sortReverse = !!p.sortReverse
        hasFoldersFirstOverride = typeof p.foldersFirst === "boolean"
        foldersFirstOverride = hasFoldersFirstOverride ? !!p.foldersFirst : true
        recentRemoved = Array.isArray(p.recentRemoved) ? p.recentRemoved.slice() : []
        loading = false
        loaded = true
    }

    function save() {
        if (loading || !loaded)
            return
        filesStateFile.setText(JSON.stringify({
            bookmarks: (bookmarks || []).slice(),
            starred: (starred || []).slice(),
            lastView: lastView,
            gridZoom: gridZoom,
            listZoom: listZoom,
            sortKey: sortKey,
            sortReverse: sortReverse,
            foldersFirst: foldersFirstOverride,
            recentRemoved: (recentRemoved || []).slice()
        }, null, 2) + "\n")
    }

    function addBookmark(path) {
        var p = String(path || "")
        if (p === "" || bookmarks.indexOf(p) >= 0)
            return
        bookmarks = bookmarks.concat([p])
        save()
    }

    function removeBookmark(path) {
        var p = String(path || "")
        if (bookmarks.indexOf(p) < 0)
            return
        bookmarks = bookmarks.filter(function (b) { return b !== p })
        save()
    }

    function isBookmarked(path) {
        return (bookmarks || []).indexOf(String(path || "")) >= 0
    }

    function toggleStar(path) {
        var p = String(path || "")
        if (p === "")
            return
        if (starred.indexOf(p) >= 0)
            starred = starred.filter(function (s) { return s !== p })
        else
            starred = starred.concat([p])
        save()
    }

    function isStarred(path) {
        return (starred || []).indexOf(String(path || "")) >= 0
    }

    function hideRecent(path) {
        var p = String(path || "")
        if (p === "" || recentRemoved.indexOf(p) >= 0)
            return
        recentRemoved = recentRemoved.concat([p])
        save()
    }

    function setLastView(view) {
        var v = view === "list" ? "list" : "grid"
        if (lastView === v)
            return
        lastView = v
        save()
    }

    function setZoom(view, step) {
        var s = Math.max(0, Math.min(3, Math.round(Number(step) || 0)))
        if (view === "list") {
            if (listZoom === s)
                return
            listZoom = s
        } else {
            if (gridZoom === s)
                return
            gridZoom = s
        }
        save()
    }

    function setSort(key, reverse, foldersFirst) {
        sortKey = String(key || "name")
        sortReverse = !!reverse
        if (typeof foldersFirst === "boolean") {
            foldersFirstOverride = foldersFirst
            hasFoldersFirstOverride = true
        }
        save()
    }

    FileView {
        id: filesStateFile
        path: root.statePath
        preload: true
        printErrors: false
        atomicWrites: true
        onLoaded: root.load(filesStateFile.text())
        onLoadFailed: {
            root.load("{}")
            root.save()
        }
        onFileChanged: reload()
        watchChanges: true
    }
}
