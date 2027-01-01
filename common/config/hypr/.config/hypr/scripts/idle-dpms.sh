#!/usr/bin/env bash
# idle-dpms.sh — turn displays off/on for the idle timeline and wake
# (IDLE-1/7, Phase 9, D-161).
#
# Usage (run through bash — scripts are non-executable, D-13):
#   bash idle-dpms.sh off
#   bash idle-dpms.sh on
#   bash idle-dpms.sh wake   # only displays that are off; not behind a closed lid
#
# Called by ~/.config/hypr/hypridle.conf (2-minute DPMS listener and
# after_sleep_cmd). Uses the Hyprland Lua dispatcher through hyprctl; exits 0
# when no Hyprland session is reachable so a stale call never fails.

set -euo pipefail

command -v hyprctl >/dev/null 2>&1 || exit 0
hyprctl version >/dev/null 2>&1 || exit 0

case "${1:-}" in
    off)
        hyprctl dispatch 'hl.dsp.dpms({ action = "disable" })' >/dev/null 2>&1 || true
        ;;
    on)
        hyprctl dispatch 'hl.dsp.dpms({ action = "enable" })' >/dev/null 2>&1 || true
        ;;
    wake)
        # lid.sh leaves this file while it keeps the internal panel off.
        skip=""
        [[ -f "${QUICKSHELL_STATE_DIR:-$HOME/.config/quickshell-state}/lid-internal-off" ]] &&
            skip="${LID_INTERNAL_MONITOR:-eDP-1}"
        hyprctl monitors -j 2>/dev/null |
            jq -r --arg skip "${skip}" '.[] | select(.dpmsStatus == false and .name != $skip) | .name' |
            while IFS= read -r name; do
                hyprctl dispatch "hl.dsp.dpms({ monitor = \"${name}\", action = \"enable\" })" \
                    >/dev/null 2>&1 || true
            done || true
        ;;
    *)
        printf 'usage: bash %s off|on|wake\n' "${BASH_SOURCE[0]}" >&2
        exit 2
        ;;
esac
