#!/usr/bin/env bash
# session-apply.sh — apply persisted session state at login or after a
# settings change (SETTINGS-3, DISP-5, DESIGN-17; Phase 7, D-130/D-134).
#
# Usage (run through bash — scripts are non-executable, D-13):
#   bash session-apply.sh              monitors + Hyprland settings + appearance
#   bash session-apply.sh --display    monitors + saved wallpaper only
#   bash session-apply.sh --settings   Hyprland input/animation/blur settings
#                                      + appearance (GTK/Qt/Hyprland accent)
#
# Started from modules/autostart.lua after hyprpaper (the wallpaper itself is
# loaded by hyprpaper from the generated ~/.config/quickshell-state/hyprpaper.conf;
# this script re-applies it after the monitor layout is set). All changes go
# through `hyprctl eval` on the Lua config (D-95: hl.config / hl.monitor).
#
# settings.json keys handled here (defaults in parentheses, written by the
# shell settings UI):
#   touchpadTapToClick (true), touchpadNaturalScroll (true), sensitivity (0),
#   repeatRate (40), repeatDelay (300), reduceMotion (false), blur (true)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR="${QUICKSHELL_STATE_DIR:-$HOME/.config/quickshell-state}"
SETTINGS="${STATE_DIR}/settings.json"

have_hypr() {
    command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1
}

setting() { # $1 = key, $2 = default
    if [[ -f "${SETTINGS}" ]] && command -v jq >/dev/null 2>&1; then
        local v
        v="$(jq -r --arg k "$1" 'if has($k) then (.[$k] | tostring) else empty end' "${SETTINGS}" 2>/dev/null || true)"
        [[ -n "${v}" ]] && { printf '%s' "${v}"; return; }
    fi
    printf '%s' "$2"
}

apply_display() {
    if have_hypr; then
        bash "${SCRIPT_DIR}/display-apply.sh" || true
        bash "${SCRIPT_DIR}/theme-apply.sh" --wallpaper || true
    fi
}

apply_hypr_settings() {
    have_hypr || return 0
    [[ -f "${SETTINGS}" ]] || return 0
    local tap natural sens rr rd anim blur
    tap="$(setting touchpadTapToClick true)"
    natural="$(setting touchpadNaturalScroll true)"
    sens="$(setting sensitivity 0)"
    rr="$(setting repeatRate 40)"
    rd="$(setting repeatDelay 300)"
    if [[ "$(setting reduceMotion false)" == "true" ]]; then
        anim="false"
    else
        anim="true"
    fi
    blur="$(setting blur true)"
    hyprctl eval "hl.config({
        input = {
            repeat_rate = ${rr},
            repeat_delay = ${rd},
            sensitivity = ${sens},
            touchpad = { natural_scroll = ${natural}, tap_to_click = ${tap} }
        },
        animations = { enabled = ${anim} },
        decoration = { blur = { enabled = ${blur} } }
    })" >/dev/null 2>&1 || true
}

mode="${1:---all}"
case "${mode}" in
    --display)
        apply_display
        ;;
    --settings)
        apply_hypr_settings
        bash "${SCRIPT_DIR}/theme-apply.sh" --appearance || true
        ;;
    -h|--help)
        printf 'usage: bash session-apply.sh [--display | --settings]\n'
        ;;
    *)
        apply_display
        apply_hypr_settings
        bash "${SCRIPT_DIR}/theme-apply.sh" --appearance || true
        ;;
esac
