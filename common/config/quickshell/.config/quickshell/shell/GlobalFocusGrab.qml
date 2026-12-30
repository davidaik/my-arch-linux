pragma Singleton
pragma ComponentBehavior: Bound

// GlobalFocusGrab — shared HyprlandFocusGrab for shell surfaces that close on
// a click outside (dots-hyprland services/GlobalFocusGrab.qml, D-204).
//
// "Persistent" windows stay in the grab but are not closed on dismiss;
// "dismissable" windows (the control-center right sidebar) close when the grab
// is cleared. A dismissable window that has keyboard focus active keeps the
// grab alive.
import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    signal dismissed()

    property list<var> persistent: []
    property list<var> dismissable: []

    function dismiss() {
        root.dismissable = []
        root.dismissed()
    }

    function addPersistent(window) {
        if (root.persistent.indexOf(window) === -1) {
            root.persistent.push(window)
        }
    }

    function removePersistent(window) {
        var index = root.persistent.indexOf(window)
        if (index !== -1) {
            root.persistent.splice(index, 1)
        }
    }

    function addDismissable(window) {
        if (root.dismissable.indexOf(window) === -1) {
            root.dismissable.push(window)
        }
    }

    function removeDismissable(window) {
        var index = root.dismissable.indexOf(window)
        if (index !== -1) {
            root.dismissable.splice(index, 1)
        }
    }

    function hasActive(element) {
        return element?.activeFocus || Array.from(
            element?.children
        ).some(
            (child) => hasActive(child)
        )
    }

    HyprlandFocusGrab {
        id: grab
        windows: root.dismissable.every(w => !w?.focusable) || root.dismissable.some(w => hasActive(w?.contentItem)) ? [...root.dismissable, ...root.persistent] : [...root.dismissable]
        active: root.dismissable.length > 0
        onCleared: () => {
            root.dismiss()
        }
    }
}
