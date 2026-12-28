#!/usr/bin/env bash
# media-keys.sh — hardware/media key helper (KEYS-3, OSD-1…3, MEDIA-2; Phase 6,
# D-115).
#
# Usage: bash media-keys.sh <action>
#   volume-up | volume-down | mute | mic-mute | brightness-up | brightness-down
#   play-pause | pause | next | previous
#
# Volume/mic/brightness change the system value with wpctl / brightnessctl and
# then tell the Quickshell shell to show its OSD
# (qs -c shell ipc call shell osd <kind>, OSD-1). Media keys control the active
# MPRIS player through playerctl (MEDIA-2). Stored non-executable and run via
# bash (D-13). OSD/IPC failures are ignored so the key always changes the value.

set -euo pipefail

show_osd() {
    local kind="$1"
    if command -v qs >/dev/null 2>&1; then
        qs -c shell ipc call shell osd "${kind}" >/dev/null 2>&1 || true
    fi
}

action="${1:-}"
case "${action}" in
    volume-up)
        wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+
        show_osd volume
        ;;
    volume-down)
        wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
        show_osd volume
        ;;
    mute)
        wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
        show_osd volume
        ;;
    mic-mute)
        wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
        show_osd mic
        ;;
    brightness-up)
        brightnessctl -q set 5%+
        show_osd brightness
        ;;
    brightness-down)
        brightnessctl -q set 5%-
        show_osd brightness
        ;;
    play-pause)
        playerctl play-pause
        ;;
    pause)
        playerctl pause
        ;;
    next)
        playerctl next
        ;;
    previous)
        playerctl previous
        ;;
    *)
        printf 'usage: bash %s volume-up|volume-down|mute|mic-mute|brightness-up|brightness-down|play-pause|pause|next|previous\n' \
            "${BASH_SOURCE[0]}" >&2
        exit 2
        ;;
esac
