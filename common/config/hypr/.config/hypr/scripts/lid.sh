#!/usr/bin/env bash
# lid.sh — laptop lid rule (IDLE-6, D-41, Phase 9, D-163).
#
# Usage (run through bash — scripts are non-executable, D-13):
#   bash lid.sh closed
#   bash lid.sh opened
#
# Called from ~/.config/hypr/modules/keybinds.lua switch binds
# (`switch:on:Lid Switch` / `switch:off:Lid Switch`). systemd-logind's
# HandleLidSwitch is disabled in /etc/systemd/logind.conf.d/90-my-arch-linux.conf
# so Hyprland owns the rule:
#   closed — an external display is connected: stay awake and turn the internal
#            panel off with per-monitor DPMS; otherwise lock + suspend
#            (loginctl lock-session; the suspend also locks before sleeping
#            through hypridle — IDLE-5). Settings → Power can replace this
#            with lock, screen off or nothing (lidCloseAction, IDLE-14, D-342).
#   opened — turn the internal panel back on if the closed rule turned it off
#            (marker file ~/.config/quickshell-state/lid-internal-off).

set -euo pipefail

action="${1:-}"
state_dir="${QUICKSHELL_STATE_DIR:-$HOME/.config/quickshell-state}"
marker="${state_dir}/lid-internal-off"
internal="${LID_INTERNAL_MONITOR:-eDP-1}"

have_hypr() {
    command -v hyprctl >/dev/null 2>&1 && hyprctl version >/dev/null 2>&1
}
have_hypr || exit 0
command -v jq >/dev/null 2>&1 || {
    printf 'lid: jq is missing — install it (part of hyprland.txt)\n' >&2
    exit 1
}

lock_and_suspend() {
    loginctl lock-session 2>/dev/null || true
    systemctl suspend
}

internal_off() {
    hyprctl dispatch "hl.dsp.dpms({ monitor = \"${internal}\", action = \"disable\" })" \
        >/dev/null 2>&1 || true
    mkdir -p "${state_dir}"
    : >"${marker}"
}

# Lid closed with no external display.
lid_action() {
    case "$(jq -r '.lidCloseAction // "suspend"' "${state_dir}/settings.json" 2>/dev/null || true)" in
        lock)
            loginctl lock-session 2>/dev/null || true
            internal_off
            ;;
        screenOff) internal_off ;;
        nothing) ;;
        *) lock_and_suspend ;;
    esac
}

case "${action}" in
    closed)
        monitors="$(hyprctl monitors -j 2>/dev/null || true)"
        if [[ -n "${monitors}" ]] &&
            ! jq -e --arg m "${internal}" 'any(.[]; .name == $m)' <<<"${monitors}" >/dev/null 2>&1; then
            # Per-monitor DPMS needs a real monitor name: an unknown name
            # falls back to ALL monitors (probed in Phase 9). Without the
            # internal panel there is nothing to decide — lock and suspend.
            lock_and_suspend
            exit 0
        fi
        external="$(jq -r --arg m "${internal}" \
            '[.[] | select(.name != $m and (.disabled // false) == false) | .name] | first // empty' \
            <<<"${monitors}" 2>/dev/null || true)"
        if [[ -n "${external}" ]]; then
            # External display: stay awake on the external output, internal
            # panel off (IDLE-6). Make sure the external output is lit.
            hyprctl dispatch "hl.dsp.dpms({ monitor = \"${external}\", action = \"enable\" })" \
                >/dev/null 2>&1 || true
            internal_off
        else
            lid_action
        fi
        ;;
    opened)
        if [[ -f "${marker}" ]]; then
            hyprctl dispatch "hl.dsp.dpms({ monitor = \"${internal}\", action = \"enable\" })" \
                >/dev/null 2>&1 || true
            rm -f "${marker}"
        fi
        ;;
    *)
        printf 'usage: bash %s closed|opened\n' "${BASH_SOURCE[0]}" >&2
        exit 2
        ;;
esac
