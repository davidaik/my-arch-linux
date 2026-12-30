#!/usr/bin/env bash
# shell-start.sh — start the Quickshell desktop shell with the Hyprland session
# and restart it cleanly if it fails (SHELL-1, Phase 6, D-114).
#
# Started from modules/autostart.lua via hl.on("hyprland.start"); it inherits
# Hyprland's environment (WAYLAND_DISPLAY, HYPRLAND_INSTANCE_SIGNATURE,
# XDG_RUNTIME_DIR) so the shell's Hyprland/PipeWire/UPower services connect.
# The loop restarts `quickshell -c shell` about once a second while Hyprland is
# still running and exits when the session ends. Stored non-executable and run
# via bash (D-13).

set -uo pipefail

if ! command -v quickshell >/dev/null 2>&1; then
    printf 'shell-start.sh: quickshell not found — run: bash common/scripts/shell.sh\n' >&2
    exit 1
fi

user_id="$(id -u)"

# Allow the shell's Tokens.js library to read the font families from
# ~/.config/quickshell-state/settings.json synchronously at startup
# (Settings UI → Interface → Fonts, D-205; Quickshell reload re-reads it).
export QML_XHR_ALLOW_FILE_READ=1

# Do not start a second copy if one is already running (idempotent autostart).
if pgrep -u "${user_id}" -f 'quickshell -c shell' >/dev/null 2>&1; then
    exit 0
fi

state_dir="${HOME}/.config/quickshell-state"
mkdir -p "${state_dir}" 2>/dev/null || true
log="${state_dir}/shell.log"

while true; do
    quickshell -c shell >"${log}" 2>&1
    status=$?

    # Leave the loop when Hyprland is gone (session ending/logout).
    if ! pgrep -u "${user_id}" -x Hyprland >/dev/null 2>&1; then
        break
    fi

    # A clean exit (status 0) still restarts while the session lives: the shell
    # should be present for the whole session. Brief pause avoids a busy loop.
    # Keep the latest quickshell output for diagnosis (verify-shell.sh and
    # shell-checks.sh show it when the shell is not running).
    printf 'shell-start.sh: quickshell exited (status %s) — last output (%s):\n' \
        "${status}" "${log}" >&2
    tail -n 20 "${log}" >&2 2>/dev/null || true
    sleep 1
done
