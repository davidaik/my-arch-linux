#!/usr/bin/env bash
# screenshot.sh — Phase 4 screenshot helper (SESSION-7, D-42, D-51…D-53, D-97)
#
# Usage: bash screenshot.sh region|full|window
#
# Captures with grim (region uses slurp; window uses the active window geometry
# from hyprctl), saves the PNG directly to ~/Pictures/Screenshots/ without an
# automatic annotation step (D-52; satty stays available for optional manual
# annotation), copies the PNG to the clipboard with wl-copy (D-42) and sends a
# notification with the saved path (D-53; the notification daemon arrives with
# the shell in Phase 6, so a failed notify-send is ignored).
#
# Stored non-executable and run via bash (D-13). The last line printed on stdout
# is the saved file path.

set -euo pipefail

mode="${1:-region}"
case "${mode}" in
    region|full|window) ;;
    *)
        printf 'usage: bash %s region|full|window\n' "${BASH_SOURCE[0]}" >&2
        exit 2
        ;;
esac

pictures="${XDG_PICTURES_DIR:-${HOME}/Pictures}"
dir="${pictures}/Screenshots"
mkdir -p "${dir}"
file="${dir}/$(date +%Y-%m-%d_%H-%M-%S)_${mode}.png"

case "${mode}" in
    region)
        # slurp exits non-zero when the selection is cancelled (Esc) — do nothing.
        geometry="$(slurp)" || exit 0
        [[ -n "${geometry}" ]] || exit 0
        grim -g "${geometry}" "${file}"
        ;;
    full)
        grim "${file}"
        ;;
    window)
        geometry="$(hyprctl -j activewindow 2>/dev/null | jq -r '
            if (.address // "0x0") == "0x0" or (.at == null) or (.size == null)
            then empty
            else "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"
            end' 2>/dev/null || true)"
        if [[ -z "${geometry}" ]]; then
            printf 'screenshot.sh: no active window\n' >&2
            exit 1
        fi
        grim -g "${geometry}" "${file}"
        ;;
esac

wl-copy --type image/png < "${file}"
notify-send "Screenshot saved" "${file} — copied to clipboard" 2>/dev/null || true
printf '%s\n' "${file}"
