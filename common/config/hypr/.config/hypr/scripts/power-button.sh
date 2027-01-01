#!/usr/bin/env bash
# power-button.sh — the power button action from Settings → Power (IDLE-12,
# IDLE-14, D-342).
#
# Usage (run through bash — scripts are non-executable, D-13):
#   bash power-button.sh
#
# Called by the XF86PowerOff bind in modules/keybinds.lua. "suspend" is done by
# logind (HandlePowerKey=suspend), which also covers the greeter. For the other
# actions PowerPolicy.qml holds a logind inhibitor, so logind leaves the button
# to this script.

set -euo pipefail

settings="${HOME}/.config/quickshell-state/settings.json"
action="$(jq -r '.powerButtonAction // "suspend"' "${settings}" 2>/dev/null || echo suspend)"

case "${action}" in
    lock) loginctl lock-session ;;
    session) qs -c shell ipc call shell open session ;;
    poweroff) systemctl poweroff ;;
esac
