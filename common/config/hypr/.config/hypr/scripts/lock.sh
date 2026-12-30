#!/usr/bin/env bash
# lock.sh — lock the session with the in-shell Quickshell lock, falling back to
# hyprlock (IDLE-3, Phase 11, D-180).
#
# hypridle's lock_cmd runs this script for every lock path: Super+L and the
# control center Lock button (loginctl lock-session → logind Lock signal), the
# 5-minute idle listener and lock-before-sleep (IDLE-5/8/12). It asks the
# Quickshell shell to show its WlSessionLock lock screen through the shell IPC
# (`qs -c shell ipc call shell lock`, Lock.qml); when the shell is not running
# or its IPC is unreachable it falls back to the themed hyprlock from
# hyprlock.conf / hyprlock-colors.conf so the session always locks.
# Stored non-executable and run via bash (D-13).

set -uo pipefail

# The in-shell lock authenticates through /etc/pam.d/quickshell-lock (written
# by common/scripts/idle.sh). Without that service the lock screen could not be
# unlocked at all, so fall back to hyprlock until it exists.
if [[ -r /etc/pam.d/quickshell-lock ]] && command -v qs >/dev/null 2>&1 &&
    qs -c shell ipc call shell lock >/dev/null 2>&1; then
    exit 0
fi

# Fallback: single hyprlock instance (D-162).
if pidof hyprlock >/dev/null 2>&1; then
    exit 0
fi
exec hyprlock
