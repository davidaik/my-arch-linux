#!/usr/bin/env bash
# files-open.sh — single entry point for the Files surface (FILES-7, FILES-61,
# FILES-62; D-249, D-251, D-252, D-284).
#
#   bash ~/.local/bin/files-open.sh [path]
#
# If a Hyprland client titled "Files" exists it is focused (and, when a path is
# given, the open window navigates there through ~/.cache/files/open-request);
# otherwise a standalone Quickshell process is launched with
# `qs -p ~/.config/quickshell/shell/files.qml`, passing the start path through
# FILES_OPEN_PATH. Nothing runs while the window is closed (closing the window
# quits the process). Before launching, the Hyprland rule "files-window" is set
# to float or tile the window (filesWindowMode in settings.json, D-303).

set -euo pipefail

HOME_DIR="${HOME}"
FILES_QML="${HOME_DIR}/.config/quickshell/shell/files.qml"
REQUEST_DIR="${HOME_DIR}/.cache/files"
REQUEST_FILE="${REQUEST_DIR}/open-request"
STATE_DIR="${HOME_DIR}/.config/quickshell-state"

target=""
if [[ $# -gt 0 && -n "${1:-}" ]]; then
    target="$1"
    case "${target}" in
        file://*)
            target="${target#file://}"
            # Percent-decode the URI path without requiring python.
            target="$(printf '%b' "${target//%/\\x}")"
            ;;
    esac
    # Expand ~ and resolve relative paths.
    if [[ "${target}" == "~" || "${target}" == "~/"* ]]; then
        target="${HOME_DIR}${target:1}"
    fi
    if [[ -d "${target}" ]]; then
        target="$(cd "${target}" && pwd)"
    fi
fi

window_address() {
    command -v hyprctl >/dev/null 2>&1 || return 0
    command -v jq >/dev/null 2>&1 || return 0
    hyprctl clients -j 2>/dev/null |
        jq -r '.[] | select(.title == "Files" or .class == "Files") | .address' 2>/dev/null |
        head -n 1
}

focus_existing() {
    local addr="$1"
    command -v hyprctl >/dev/null 2>&1 || return 0
    if [[ -n "${addr}" ]]; then
        hyprctl dispatch focuswindow "address:${addr}" >/dev/null 2>&1 || true
    else
        hyprctl dispatch focuswindow "title:^(Files)$" >/dev/null 2>&1 || true
    fi
}

addr="$(window_address || true)"
if [[ -n "${addr}" ]]; then
    if [[ -n "${target}" ]]; then
        mkdir -p "${REQUEST_DIR}"
        printf '%s\n' "${target}" >"${REQUEST_FILE}"
    fi
    focus_existing "${addr}"
    exit 0
fi

mkdir -p "${STATE_DIR}" "${REQUEST_DIR}"
rm -f "${REQUEST_FILE}" 2>/dev/null || true

if [[ -n "${target}" ]]; then
    export FILES_OPEN_PATH="${target}"
else
    unset FILES_OPEN_PATH || true
fi

# Quickshell does not read the GTK icon theme, so pass it on for the "System
# icons" setting (D-301). A theme change applies the next time Files opens.
if [[ -z "${QS_ICON_THEME:-}" ]] && command -v gsettings >/dev/null 2>&1; then
    icon_theme="$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null | tr -d "'" || true)"
    if [[ -n "${icon_theme}" ]]; then
        export QS_ICON_THEME="${icon_theme}"
    fi
fi

# Window mode (D-303): re-evaluating the named rule from rules.lua replaces it,
# so the window maps directly in the chosen mode.
if command -v hyprctl >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    float=true
    mode="$(jq -r '.filesWindowMode // "floating"' "${STATE_DIR}/settings.json" 2>/dev/null || true)"
    if [[ "${mode}" == "tiling" ]]; then
        float=false
    fi
    hyprctl eval "hl.window_rule({ name = \"files-window\", match = { title = \"^(Files)\$\" }, float = ${float} })" \
        >/dev/null 2>&1 || true
fi

exec qs -p "${FILES_QML}"
