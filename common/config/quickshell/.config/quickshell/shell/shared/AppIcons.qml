pragma Singleton

// AppIcons — resolve a Hyprland window class / app id to an icon-theme name
// (BAR-3, D-179; port of dots-hyprland AppSearch.guessIcon).
//
// Hyprland reports a window's app id or WM class, which rarely equals an icon
// theme name: org.telegram.desktop, Code, footclient, steam_app_743090,
// google-chrome… guessIcon() resolves it in layers, most specific first:
//   1. installed desktop entry by id (with or without .desktop),
//   2. literal substitutions + regex substitutions (Code → visual-studio-code,
//      steam_app_N → steam_icon_N, Minecraft*, polkit*, gcr.prompter),
//   3. icon-theme name variants: raw, lowercase, reverse-domain tail,
//      spaces → dashes, underscores → dashes,
//   4. best matching desktop entry by id / name / icon / StartupWMClass,
//   5. DesktopEntries.heuristicLookup(),
//   6. application-x-executable.
// iconExists() asks the icon theme (Quickshell.iconPath with check) so a
// guessed name is never rendered as a missing icon.

import QtQuick
import Quickshell

Singleton {
    id: root

    readonly property var substitutions: ({
        "code-url-handler": "visual-studio-code",
        "Code": "visual-studio-code",
        "gnome-tweaks": "org.gnome.tweaks",
        "pavucontrol-qt": "pavucontrol",
        "wps": "wps-office2019-kprometheus",
        "wpsoffice": "wps-office2019-kprometheus",
        "footclient": "foot"
    })

    readonly property var regexSubstitutions: [
        {
            regex: /^steam_app_(\d+)$/,
            replace: "steam_icon_$1"
        },
        {
            regex: /Minecraft.*/,
            replace: "minecraft"
        },
        {
            regex: /.*polkit.*/,
            replace: "system-lock-screen"
        },
        {
            regex: /gcr.prompter/,
            replace: "system-lock-screen"
        }
    ]

    function iconExists(iconName) {
        if (!iconName || String(iconName).length === 0)
            return false
        var name = String(iconName)
        return Quickshell.iconPath(name, true).length > 0
            && name.indexOf("image-missing") < 0
    }

    // DesktopEntries.byId accepts the bare id; try both forms so an app id
    // given with a .desktop suffix also resolves.
    function entryById(str) {
        var id = String(str || "").replace(/\.desktop$/i, "")
        if (id === "")
            return null
        var entry = DesktopEntries.byId(id)
        if (entry)
            return entry
        return DesktopEntries.byId(id + ".desktop")
    }

    function normalized(str) {
        return String(str || "").toLowerCase().replace(/[^a-z0-9]+/g, " ").trim()
    }

    // Replaces dots-hyprland's fuzzysort pass: pick the desktop entry whose id,
    // name, icon or StartupWMClass is the closest normalized match.
    function entryByFuzzy(str) {
        var query = root.normalized(str)
        if (query === "")
            return null
        var list = DesktopEntries.applications.values
        var best = null
        var bestScore = 0
        for (var i = 0; i < list.length; i++) {
            var entry = list[i]
            if (!entry)
                continue
            var fields = [entry.id, entry.name, entry.icon, entry.startupClass]
            for (var f = 0; f < fields.length; f++) {
                var value = root.normalized(fields[f])
                if (value === "")
                    continue
                var score = 0
                if (value === query)
                    score = 100
                else if (value.indexOf(query) >= 0)
                    score = 50 - (value.length - query.length)
                else if (query.indexOf(value) >= 0)
                    score = 40 - (query.length - value.length)
                if (score > bestScore) {
                    bestScore = score
                    best = entry
                }
            }
        }
        return best
    }

    function guessIcon(str) {
        if (!str || String(str).length === 0)
            return "image-missing"
        str = String(str)

        // 1. Desktop entry by id
        var entry = root.entryById(str)
        if (entry && entry.icon)
            return String(entry.icon)

        // 2. Literal and regex substitutions
        if (root.substitutions[str])
            return root.substitutions[str]
        if (root.substitutions[str.toLowerCase()])
            return root.substitutions[str.toLowerCase()]
        for (var i = 0; i < root.regexSubstitutions.length; i++) {
            var substitution = root.regexSubstitutions[i]
            var replaced = str.replace(substitution.regex, substitution.replace)
            if (replaced !== str)
                return replaced
        }

        // 3. Icon-theme name variants
        if (root.iconExists(str))
            return str
        var lower = str.toLowerCase()
        if (root.iconExists(lower))
            return lower
        var tail = str.split(".").slice(-1)[0]
        if (root.iconExists(tail))
            return tail
        var tailLower = tail.toLowerCase()
        if (root.iconExists(tailLower))
            return tailLower
        var kebabSpaces = str.toLowerCase().replace(/\s+/g, "-")
        if (root.iconExists(kebabSpaces))
            return kebabSpaces
        var kebabUnderscore = str.toLowerCase().replace(/_/g, "-")
        if (root.iconExists(kebabUnderscore))
            return kebabUnderscore

        // 4. Closest installed desktop entry
        var fuzzy = root.entryByFuzzy(str)
        if (fuzzy && fuzzy.icon && root.iconExists(fuzzy.icon))
            return String(fuzzy.icon)

        // 5. Quickshell's heuristic lookup (id, StartupWMClass, executable)
        var heuristic = DesktopEntries.heuristicLookup(str)
        if (heuristic && heuristic.icon)
            return String(heuristic.icon)

        // 6. Give up
        return "application-x-executable"
    }
}
