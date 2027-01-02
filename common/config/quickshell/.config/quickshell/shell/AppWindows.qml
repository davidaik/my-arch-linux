pragma Singleton

// AppWindows — open windows and the desktop entries they belong to, shared by
// the dock (DOCK-2, DOCK-5, D-150, D-153) and the launcher (LAUNCH-8, D-352).

import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    // Desktop entry matched exactly by id or StartupWMClass (no heuristic
    // guessing) — used for window classes and, for windows that report no app
    // id, for the window title (D-153).
    function exactEntry(text) {
        var key = String(text || "").trim().toLowerCase()
        if (key === "")
            return null
        var list = DesktopEntries.applications.values
        for (var i = 0; i < list.length; i++) {
            var e = list[i]
            var entryId = String(e.id || "").toLowerCase()
            if (entryId === key || entryId === key + ".desktop")
                return e
            if (String(e.startupClass || "").toLowerCase() === key)
                return e
        }
        return null
    }

    function entryForAppId(appId) {
        var id = String(appId || "")
        if (id === "")
            return null
        var e = exactEntry(id)
        if (e)
            return e
        return DesktopEntries.heuristicLookup(id)
    }

    // All Hyprland toplevels with their window addresses (HyprlandToplevel
    // objects from the workspaces); the app id comes from their Wayland
    // handle (`.wayland.appId`), which also works for XWayland clients whose
    // WM class is reported there (DOCK-5, D-150).
    function currentToplevels() {
        var out = []
        var wss = Hyprland.workspaces ? Hyprland.workspaces.values : []
        for (var w = 0; w < wss.length; w++) {
            var ws = wss[w]
            var list = ws && ws.toplevels ? ws.toplevels.values : []
            for (var i = 0; i < list.length; i++) {
                var t = list[i]
                if (t && out.indexOf(t) < 0)
                    out.push(t)
            }
        }
        return out
    }

    function windowAppId(win) {
        if (!win)
            return ""
        var id = win.wayland ? String(win.wayland.appId || "") : ""
        if (id === "")
            id = String(win.appId || "")
        return id
    }

    // Resolves a window to its dock key and desktop entry (DOCK-2, DOCK-5):
    // the app id first (Wayland handle, then Hyprland class, D-150); windows
    // that report no app id at all (e.g. vkcube) fall back to the window title
    // matched exactly against desktop entries, else to a per-window key so the
    // window still gets an entry instead of being dropped (D-153).
    function windowKeyEntry(win) {
        if (!win)
            return { key: "", entry: null }
        var appId = windowAppId(win)
        if (appId !== "") {
            var e0 = entryForAppId(appId)
            return { key: e0 ? String(e0.id) : appId.toLowerCase(), entry: e0 }
        }
        var title = String(win.title || "").trim()
        var e1 = exactEntry(title)
        if (e1)
            return { key: String(e1.id), entry: e1 }
        var addr = String(win.address || "")
        if (addr === "")
            return { key: "", entry: null }
        return { key: "win:" + addr, entry: null }
    }
}
