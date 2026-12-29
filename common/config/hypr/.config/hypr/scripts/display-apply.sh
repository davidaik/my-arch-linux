#!/usr/bin/env bash
# display-apply.sh — apply the persisted monitor layout (DISP-1…5, D-43,
# Phase 7, D-130).
#
# Reads ~/.config/quickshell-state/monitors.json (written by the shell display
# menu) and applies every saved output with a Hyprland Lua `hl.monitor({...})`
# call through `hyprctl eval` (D-95: the config is Lua, hyprctl keyword is not
# used for monitor rules). Called from session-apply.sh at session start (so
# manual display changes persist across reboots — D-43) and by the display
# menu right after a change. Run through bash (scripts are non-executable, D-13).
#
# monitors.json shape:
#   {"outputs": {"HDMI-A-1": {"enabled": true, "mode": "1920x1080@60",
#                             "position": "auto-right", "scale": 1,
#                             "mirror": ""}}}
# A missing file or an absent output means "no saved rule" — the config's
# default rules (modules/monitors.lua: internal preferred 0x0 scale 1,
# external right of the laptop, D-03/D-66/D-67) stay in effect, which is how
# a newly seen output gets its default rule (DISP-5).

set -euo pipefail

STATE_DIR="${QUICKSHELL_STATE_DIR:-$HOME/.config/quickshell-state}"
MONITORS_JSON="${STATE_DIR}/monitors.json"

[[ -f "${MONITORS_JSON}" ]] || exit 0
command -v jq >/dev/null 2>&1 || { printf 'display-apply: jq is missing\n' >&2; exit 1; }
if ! command -v hyprctl >/dev/null 2>&1 || ! hyprctl version >/dev/null 2>&1; then
    exit 0
fi

lua_escape() {
    printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'
}

status=0
# Field separator is the ASCII unit separator (0x1f), NOT a tab: `read` with a
# whitespace IFS (tab) collapses consecutive delimiters, so an empty `position`
# shifted `scale` into it and sent `hl.monitor({ ..., position = "1.25" })`
# (D-145). A non-whitespace IFS keeps empty fields in place.
FS=$'\x1f'
while IFS="${FS}" read -r name enabled mode position scale mirror; do
    [[ -n "${name}" ]] || continue
    if [[ "${enabled}" == "false" ]]; then
        code="hl.monitor({ output = \"$(lua_escape "${name}")\", disabled = true })"
    else
        fields="output = \"$(lua_escape "${name}")\""
        [[ -n "${mode}" ]] && fields="${fields}, mode = \"$(lua_escape "${mode}")\""
        [[ -n "${position}" ]] && fields="${fields}, position = \"$(lua_escape "${position}")\""
        [[ -n "${scale}" ]] && fields="${fields}, scale = ${scale}"
        [[ -n "${mirror}" ]] && fields="${fields}, mirror = \"$(lua_escape "${mirror}")\""
        code="hl.monitor({ ${fields} })"
    fi
    if out="$(hyprctl eval "${code}" 2>&1)" && [[ "${out}" == ok* ]]; then
        :
    else
        printf 'display-apply: %s failed: %s\n' "${name}" "${out:-no reply}" >&2
        status=1
    fi
done < <(jq -r --arg fs "${FS}" '
    (.outputs // {}) | to_entries[] |
    [ .key,
      (if .value.enabled == false then "false" else "true" end),
      (.value.mode // ""),
      (.value.position // ""),
      ((if .value.scale == null then "" else .value.scale end) | tostring),
      (.value.mirror // "") ] | join($fs)
' "${MONITORS_JSON}")

exit "${status}"
