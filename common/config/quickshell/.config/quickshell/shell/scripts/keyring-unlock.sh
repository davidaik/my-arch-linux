#!/usr/bin/env bash
# keyring-unlock.sh — unlock the login keyring with the password accepted by the
# in-shell lock screen (dots-hyprland scripts/keyring/unlock.sh; Lock.qml
# lock.unlockKeyring).
#
# Called by Lock.qml after a successful non-power unlock with UNLOCK_PASSWORD in
# the environment (never as an argument, so the password does not show in ps).
# Skips when the login collection is already unlocked or the password is empty.
# Never echoes the password. Stored non-executable and run via bash (D-13).

set -uo pipefail

# Skip if the login keyring is already unlocked (same check as dots
# is_unlocked.sh; a missing/unreachable secrets service counts as locked).
locked_state="$(busctl --user get-property org.freedesktop.secrets \
    /org/freedesktop/secrets/collection/login \
    org.freedesktop.Secret.Collection Locked 2>/dev/null || true)"
if [[ "${locked_state}" == "b false" ]]; then
    exit 0
fi

# Empty password (PAM may accept one): do not feed the daemon.
if [[ -z "${UNLOCK_PASSWORD:-}" ]]; then
    exit 0
fi

if ! command -v gnome-keyring-daemon >/dev/null 2>&1; then
    exit 0
fi

# Replace the running daemon and feed the login password through stdin so the
# login collection is unlocked (dots unlock.sh). The daemon prints KEY=value
# lines which are exported for this process only.
pkill -u "$(id -un)" -f 'gnome-keyring-daemon' >/dev/null 2>&1 || true
daemon_env="$(printf '%s' "${UNLOCK_PASSWORD}" \
    | gnome-keyring-daemon --daemonize --login 2>/dev/null || true)"
if [[ -n "${daemon_env}" ]]; then
    eval "$(printf '%s\n' "${daemon_env}" | sed -e '/^$/d' -e 's/^/export /')" 2>/dev/null || true
fi
unset UNLOCK_PASSWORD
exit 0
