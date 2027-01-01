.pragma library

// Name and icon of a BluetoothDevice, for the panel and Settings (D-341).

function name(device) {
    return String(device.name || device.deviceName || device.address || "")
}

// BlueZ uses the address with dashes as the name of an unnamed device.
function hasName(device) {
    const label = String(device.name || device.deviceName || "")
    return label !== "" && label.replace(/-/g, ":") !== String(device.address || "")
}

// BlueZ reports the kind of device as a freedesktop icon name.
function icon(device) {
    const kind = String(device.icon || "")
    const icons = {
        "audio-headset": "headset_mic",
        "audio-headphones": "headphones",
        "audio-card": "speaker",
        "input-mouse": "mouse",
        "input-keyboard": "keyboard",
        "input-gaming": "sports_esports",
        "input-tablet": "stylus",
        "phone": "smartphone",
        "computer": "computer",
        "printer": "print",
        "video-display": "tv",
        "multimedia-player": "music_note"
    }
    return icons[kind] || (kind.indexOf("camera") === 0 ? "photo_camera" : "bluetooth")
}
