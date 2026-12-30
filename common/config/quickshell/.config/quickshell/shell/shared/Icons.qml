pragma Singleton

// Icons — bundled SVG icon set lookup (D-186).
//
// The shell ships the dots-hyprland icon set inside its config root
// (assets/icons, D-121): the Microsoft Fluent UI System Icons (fluent/, 232
// monochrome SVG entries) and the distro/brand logos (*-symbolic.svg). This
// singleton
// resolves a name to a file under assets/icons and reads the distribution logo
// from /etc/os-release, so surfaces can show bundled icons through
// BundledIcon.qml without an icon-theme lookup (D-186).
//
// Name forms:
//   "fluent/settings", "arch-symbolic", "spark-symbolic" → file under assets/icons
//   "distro" (ShellSettings.topLeftIcon)                 → the detected distro logo
//   "spark"  (ShellSettings.topLeftIcon)                 → spark-symbolic
//
// The distro map is dots-hyprland SystemInfo.distroIcon; the logo setting
// mirrors dots Config.options.bar.topLeftIcon (D-186).

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string assetsDir: Quickshell.shellPath("assets/icons")

    // Distribution logo, mapped from /etc/os-release ID (dots SystemInfo).
    property string distroId: "unknown"
    property string distroIcon: "linux-symbolic"

    function pathForName(name) {
        return root.assetsDir + "/" + String(name || "") + ".svg"
    }

    // topLeftIcon setting → bundled icon name: "distro" (default) uses the
    // detected distro logo, any other value is a logo base name from
    // assets/icons (`spark` → `spark-symbolic`, `arch` → `arch-symbolic`).
    function logoName(setting) {
        var s = String(setting || "").trim()
        if (s === "" || s === "distro")
            return root.distroIcon
        if (s.endsWith(".svg"))
            s = s.slice(0, -4)
        if (s.indexOf("/") >= 0 || s.endsWith("-symbolic"))
            return s
        return s + "-symbolic"
    }

    // dots waffle WIcons.fluentFromMaterial: Material Symbols glyph names that
    // differ from the Fluent icon for the same action.
    function fluentFromMaterial(glyph) {
        switch (String(glyph || "")) {
        case "calculate": return "fluent/calculator"
        case "keyboard_return": return "fluent/arrow-enter-left"
        case "open_in_new": return "fluent/open"
        case "settings_suggest": return "fluent/wand"
        case "terminal": return "fluent/app-generic"
        case "travel_explore": return "fluent/globe-search"
        case "keep": return "fluent/pin"
        case "keep_off": return "fluent/pin-off"
        default: return "fluent/apps"
        }
    }

    // dots waffle WIcons.guessIconForName: pick a Fluent icon for a free-form
    // app/menu name (used when no desktop-entry icon is available).
    function guessIconForName(name) {
        var lowerName = String(name || "").toLowerCase()
        if (lowerName.indexOf("news") >= 0)
            return "fluent/news"
        if (lowerName.indexOf("new") >= 0 || lowerName.indexOf("create") >= 0
            || lowerName.indexOf("add") >= 0)
            return "fluent/add"
        if (lowerName.indexOf("open") >= 0)
            return "fluent/open"
        if (lowerName.indexOf("friends") >= 0 || lowerName.indexOf("contact") >= 0
            || lowerName.indexOf("family") >= 0)
            return "fluent/people"
        if (lowerName.indexOf("community") >= 0)
            return "fluent/people-team"
        if (lowerName.indexOf("library") >= 0)
            return "fluent/library"
        if (lowerName.indexOf("setting") >= 0)
            return "fluent/settings"
        if (lowerName.indexOf("gallery") >= 0)
            return "fluent/image-copy"
        if (lowerName.indexOf("server") >= 0)
            return "fluent/server"
        if (lowerName.indexOf("picture") >= 0 || lowerName.indexOf("photo") >= 0
            || lowerName.indexOf("image") >= 0)
            return "fluent/image"
        if (lowerName.indexOf("store") >= 0 || lowerName.indexOf("shop") >= 0)
            return "fluent/store-microsoft"
        if (lowerName.indexOf("record") >= 0 || lowerName.indexOf("capture") >= 0)
            return "fluent/record"
        if (lowerName.indexOf("screen") >= 0 || lowerName.indexOf("display") >= 0
            || lowerName.indexOf("monitor") >= 0 || lowerName.indexOf("desktop") >= 0)
            return "fluent/desktop"
        return "fluent/apps"
    }

    // WorldWeatherOnline weather codes → Material Symbols glyph names (dots
    // Icons.getWeatherIcon, D-201). Used by the background weather widget.
    readonly property var weatherIconMap: ({
        "113": "clear_day", "116": "partly_cloudy_day",
        "119": "cloud", "122": "cloud", "143": "foggy",
        "176": "rainy", "179": "rainy", "182": "rainy", "185": "rainy",
        "200": "thunderstorm", "227": "cloudy_snowing", "230": "snowing_heavy",
        "248": "foggy", "260": "foggy", "263": "rainy", "266": "rainy",
        "281": "rainy", "284": "rainy", "293": "rainy", "296": "rainy",
        "299": "rainy", "302": "weather_hail", "305": "rainy",
        "308": "weather_hail", "311": "rainy", "314": "rainy",
        "317": "rainy", "320": "cloudy_snowing", "323": "cloudy_snowing",
        "326": "cloudy_snowing", "329": "snowing_heavy",
        "332": "snowing_heavy", "335": "snowing", "338": "snowing_heavy",
        "350": "rainy", "353": "rainy", "356": "rainy",
        "359": "weather_hail", "362": "rainy", "365": "rainy",
        "368": "cloudy_snowing", "371": "snowing", "374": "rainy",
        "377": "rainy", "386": "thunderstorm", "389": "thunderstorm",
        "392": "thunderstorm", "395": "snowing"
    })

    function getWeatherIcon(code) {
        var key = String(code)
        return weatherIconMap[key] !== undefined ? weatherIconMap[key] : "cloud"
    }

    FileView {
        id: osRelease
        path: "/etc/os-release"
        preload: true
        printErrors: false
        watchChanges: false
        onLoaded: {
            var text = String(osRelease.text() || "")
            var idMatch = text.match(/^ID=["']?(.+?)["']?$/m)
            root.distroId = idMatch ? idMatch[1].trim() : "unknown"
            var icon = "linux-symbolic"
            switch (root.distroId) {
            case "artix":
            case "arch": icon = "arch-symbolic"; break
            case "manjaro": icon = "manjaro-symbolic"; break
            case "endeavouros": icon = "endeavouros-symbolic"; break
            case "cachyos": icon = "cachyos-symbolic"; break
            case "nixos": icon = "nixos-symbolic"; break
            case "fedora": icon = "fedora-symbolic"; break
            case "linuxmint":
            case "ubuntu":
            case "zorin":
            case "popos": icon = "ubuntu-symbolic"; break
            case "debian":
            case "raspbian":
            case "kali": icon = "debian-symbolic"; break
            case "funtoo":
            case "gentoo": icon = "gentoo-symbolic"; break
            default: icon = "linux-symbolic"; break
            }
            if (text.toLowerCase().indexOf("nyarch") >= 0)
                icon = "nyarch-symbolic"
            root.distroIcon = icon
        }
    }
}
