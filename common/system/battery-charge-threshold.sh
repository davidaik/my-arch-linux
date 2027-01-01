#!/usr/bin/env bash
# battery-charge-threshold.sh — battery charge limit (POWER-3/5, POWER-10, D-41,
# D-159, D-343). Installed by common/scripts/power.sh as
# /usr/local/lib/my-arch-linux/battery-charge-threshold.sh.
#
#   battery-charge-threshold.sh apply           apply the saved limit
#   battery-charge-threshold.sh set <55-95|off> save a limit and apply it
#
# `apply` runs at boot and after every resume (battery-charge-threshold.service).
# `set` is run as root by Settings → Power through pkexec and the polkit action
# org.my-arch-linux.charge-limit, without a password: accept nothing but a
# number in range or "off", and read nothing from the environment.
#
# Batteries without charge_control_end_threshold are skipped (no-op).
set -euo pipefail

CONFIG=/etc/my-arch-linux/charge-limit
SUPPLIES=/sys/class/power_supply
DEFAULT_LIMIT=80

die() {
    printf 'battery-charge-threshold: %s\n' "$*" >&2
    exit 1
}

valid() {
    [[ "$1" == "off" ]] || { [[ "$1" =~ ^[0-9]{2}$ ]] && (( 10#$1 >= 55 && 10#$1 <= 95 )); }
}

write_if_changed() { # $1 = file, $2 = value
    [[ "$(cat "$1")" == "$2" ]] || printf '%s\n' "$2" >"$1"
}

# Dell firmware follows the thresholds in the Custom charging mode only. This is
# the "Primary Battery Charge Configuration" of the BIOS, where Normal is
# called Standard here (D-343).
apply_limit() { # $1 = limit or "off"
    local limit="$1" bat types
    for bat in "${SUPPLIES}"/BAT*; do
        [[ -f "${bat}/charge_control_end_threshold" ]] || continue
        types=""
        [[ -f "${bat}/charge_types" ]] && types="$(cat "${bat}/charge_types")"
        if [[ "${limit}" == "off" ]]; then
            if [[ "${types}" == *"[Custom]"* ]]; then
                printf 'Standard\n' >"${bat}/charge_types"
            elif [[ "${types}" != *Custom* ]]; then
                write_if_changed "${bat}/charge_control_end_threshold" 100
            fi
            continue
        fi
        write_if_changed "${bat}/charge_control_end_threshold" "${limit}"
        if [[ "${types}" == *Custom* && "${types}" != *"[Custom]"* ]]; then
            printf 'Custom\n' >"${bat}/charge_types"
        fi
    done
}

case "${1:-}" in
    apply)
        limit="${DEFAULT_LIMIT}"
        [[ -f "${CONFIG}" ]] && limit="$(cat "${CONFIG}")"
        valid "${limit}" || die "invalid limit in ${CONFIG}: ${limit}"
        apply_limit "${limit}"
        ;;
    set)
        [[ $# -eq 2 ]] && valid "$2" || die "the limit must be 55 to 95, or off"
        # Applied first, so a limit the firmware refuses is not saved.
        apply_limit "$2"
        install -d -m 0755 "${CONFIG%/*}"
        printf '%s\n' "$2" >"${CONFIG}.tmp"
        chmod 0644 "${CONFIG}.tmp"
        mv "${CONFIG}.tmp" "${CONFIG}"
        ;;
    *)
        die "usage: apply | set <55-95|off>"
        ;;
esac
