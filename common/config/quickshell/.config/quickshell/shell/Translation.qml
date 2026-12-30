pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Shell interface translations (SETTINGS-2, D-196 — dots-hyprland
// Translation.qml). Translation files are flat JSON objects mapping the
// English UI string to its translated text:
//   <shell config>/translations/<locale>.json      (bundled)
//   ~/.config/quickshell-state/translations/<locale>.json (generated)
// The Language setting selects a locale or "auto" (system locale); a missing
// file falls back to the English source string unchanged.
Singleton {
    id: root

    readonly property string home: String(Quickshell.env("HOME") || "")
    readonly property string translationsDir: Quickshell.shellPath("translations")
    readonly property string generatedDir: home + "/.config/quickshell-state/translations"

    property var translations: ({})
    property var generatedTranslations: ({})
    property var availableLanguages: ["en_US"]
    property var availableGeneratedLanguages: []
    readonly property var allAvailableLanguages: {
        var seen = {}
        var out = []
        var a = availableLanguages || []
        var b = availableGeneratedLanguages || []
        for (var i = 0; i < a.length; i++) {
            if (a[i] && !seen[a[i]]) {
                seen[a[i]] = true
                out.push(String(a[i]))
            }
        }
        for (var j = 0; j < b.length; j++) {
            if (b[j] && !seen[b[j]]) {
                seen[b[j]] = true
                out.push(String(b[j]))
            }
        }
        out.sort()
        return out
    }
    readonly property string languageCode: {
        var configLang = ShellSettings.uiLanguage || "auto"
        if (configLang !== "auto")
            return configLang
        var loc = String(Qt.locale().name || "en_US").replace("-", "_")
        return loc === "" ? "en_US" : loc
    }

    function tr(text) {
        if (!text)
            return ""
        var key = String(text)
        if (translations && translations.hasOwnProperty(key))
            return String(translations[key])
        if (generatedTranslations && generatedTranslations.hasOwnProperty(key))
            return String(generatedTranslations[key])
        return key
    }

    function refresh() {
        scanBundled.running = true
        scanGenerated.running = true
        loadFile(bundledFile, translationsDir, root.languageCode)
        loadFile(generatedFile, generatedDir, root.languageCode)
    }

    function loadFile(view, dir, code) {
        view.path = ""
        view.path = dir + "/" + code + ".json"
        view.reload()
    }

    onLanguageCodeChanged: refresh()
    Component.onCompleted: refresh()

    Process {
        id: scanBundled
        command: ["sh", "-c",
            "d='" + root.translationsDir + "'; "
            + "if [ -d \"$d\" ]; then find \"$d\" -maxdepth 1 -name '*.json' -exec basename {} .json \\;; fi"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var files = String(this.text || "").trim().split("\n")
                    .map(function (f) { return f.trim() })
                    .filter(function (f) { return f !== "" })
                root.availableLanguages = files.length > 0 ? files : ["en_US"]
            }
        }
    }

    Process {
        id: scanGenerated
        command: ["sh", "-c",
            "d='" + root.generatedDir + "'; "
            + "if [ -d \"$d\" ]; then find \"$d\" -maxdepth 1 -name '*.json' -exec basename {} .json \\;; fi"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                var files = String(this.text || "").trim().split("\n")
                    .map(function (f) { return f.trim() })
                    .filter(function (f) { return f !== "" })
                root.availableGeneratedLanguages = files
            }
        }
    }

    FileView {
        id: bundledFile
        path: ""
        printErrors: false
        onLoaded: {
            try {
                root.translations = JSON.parse(String(text() || "{}")) || {}
            } catch (e) {
                root.translations = {}
            }
        }
        onLoadFailed: root.translations = {}
    }

    FileView {
        id: generatedFile
        path: ""
        printErrors: false
        onLoaded: {
            try {
                root.generatedTranslations = JSON.parse(String(text() || "{}")) || {}
            } catch (e) {
                root.generatedTranslations = {}
            }
        }
        onLoadFailed: root.generatedTranslations = {}
    }
}
