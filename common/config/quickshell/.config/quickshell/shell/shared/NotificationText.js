.pragma library

// Text helpers of the notification cards (NOTIF-3, D-313).

var keptTags = { b: "b", strong: "b", i: "i", em: "i", u: "u" }
var droppedTags = ["p", "div", "span", "font", "html", "body", "small", "big",
    "ul", "ol", "li", "h1", "h2", "h3", "h4", "h5", "h6", "pre", "code", "s",
    "style", "table", "tr", "td", "hr", "blockquote"]
var browsers = /brave|chrom|vivaldi|opera|microsoft edge/i

function escapeChar(c) {
    return c === "<" ? "&lt;" : c === ">" ? "&gt;" : c === "&" ? "&amp;" : c
}

// Chromium browsers put the site link on a line of its own above the text.
function withoutSiteLink(body, appName) {
    return browsers.test(appName || "")
        ? body.replace(/^<a [^>]*>[^<]*<\/a>\n\n/, "") : body
}

// Body as Text.StyledText: bold, italic, underline and web links are kept,
// images are replaced by their alt text (never fetched), and anything that is
// not markup is shown literally.
function styledBody(text, appName) {
    var body = withoutSiteLink(String(text || ""), appName)
    return body.replace(
        /<(\/?)([a-zA-Z][a-zA-Z0-9]*)((?:\s[^<>]*)?)\/?>|&(?:#(\d{1,7})|#x([0-9a-fA-F]{1,6})|(amp|lt|gt|quot|apos|nbsp));|[<>&]|\r?\n/g,
        function(match, close, tag, attributes, dec, hex, named) {
            if (tag) {
                var name = tag.toLowerCase()
                if (keptTags[name])
                    return "<" + close + keptTags[name] + ">"
                if (name === "br")
                    return "<br/>"
                if (name === "a") {
                    if (close)
                        return "</a>"
                    var href = /href\s*=\s*["']?((?:https?:\/\/|mailto:)[^"'\s>]+)/i.exec(attributes)
                    return href ? "<a href=\"" + href[1] + "\">" : "<a>"
                }
                if (name === "img") {
                    var alt = /alt\s*=\s*(?:"([^"]*)"|'([^']*)')/i.exec(attributes)
                    return alt ? (alt[1] || alt[2] || "") : ""
                }
                if (droppedTags.indexOf(name) !== -1)
                    return ""
                return match.replace(/[<>&]/g, escapeChar)
            }
            if (dec || hex) {
                var code = parseInt(dec || hex, dec ? 10 : 16)
                return code > 0 && code <= 0x10ffff
                    ? escapeChar(String.fromCodePoint(code)) : ""
            }
            if (named)
                return named === "apos" ? "'" : match
            return match.length === 1 && match !== "\n" ? escapeChar(match) : "<br/>"
        })
}

// Body without markup, for the clipboard.
function plainBody(text, appName) {
    return styledBody(text, appName)
        .replace(/<br\/>/g, "\n").replace(/<[^>]*>/g, "")
        .replace(/&nbsp;/g, " ").replace(/&quot;/g, "\"")
        .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&")
}

// "Now", "5m", "3h", "Yesterday", then the date.
function friendlyTime(time, now) {
    if (!time)
        return ""
    var then = new Date(time)
    var current = new Date(now)
    var minutes = Math.floor((now - time) / 60000)
    if (minutes < 1)
        return "Now"
    if (then.toDateString() === current.toDateString())
        return minutes < 60 ? minutes + "m" : Math.floor(minutes / 60) + "h"
    current.setDate(current.getDate() - 1)
    if (then.toDateString() === current.toDateString())
        return "Yesterday"
    return Qt.formatDate(then, "d MMM")
}

// Symbol for a notification without an icon, guessed from its summary.
var symbols = [
    [/batter|charg|power/i, "battery_android_full"],
    [/screenshot/i, "screenshot_monitor"],
    [/record/i, "screen_record"],
    [/reboot|restart/i, "restart_alt"],
    [/update|upgrade/i, "update"],
    [/download|install/i, "download"],
    [/fail|error|unable|could ?n.t/i, "error"],
    [/timer|pomodoro|focus|break/i, "timer"],
    [/music|playing/i, "queue_music"],
    [/usb|drive|volume|mounted/i, "hard_drive"]
]

function symbolFor(summary, urgent) {
    for (var i = 0; i < symbols.length; i++) {
        if (symbols[i][0].test(summary || ""))
            return symbols[i][1]
    }
    return urgent ? "priority_high" : "notifications"
}
