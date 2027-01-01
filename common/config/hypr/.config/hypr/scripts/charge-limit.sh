#!/usr/bin/env bash
# charge-limit.sh — battery charge limit for Settings → Power (POWER-10, D-343).
#
# Usage (run through bash — scripts are non-executable, D-13):
#   bash charge-limit.sh status
#   bash charge-limit.sh set <55-95|off>
#
# `status` prints JSON read from the battery itself, so it also shows a limit
# the firmware ignores: a Dell battery follows it in the Custom mode only.
# `set` runs the root helper installed by common/scripts/power.sh.

set -euo pipefail

helper=/usr/local/lib/my-arch-linux/battery-charge-threshold.sh
policy=/usr/share/polkit-1/actions/org.my-arch-linux.charge-limit.policy
supplies="${POWER_SUPPLY_DIR:-/sys/class/power_supply}"

case "${1:-}" in
    status)
        installed=false
        [[ -f "${helper}" && -f "${policy}" ]] && installed=true
        for bat in "${supplies}"/BAT*; do
            [[ -f "${bat}/charge_control_end_threshold" ]] || continue
            end="$(cat "${bat}/charge_control_end_threshold")"
            start="$(cat "${bat}/charge_control_start_threshold" 2>/dev/null || echo 0)"
            types="$(cat "${bat}/charge_types" 2>/dev/null || true)"
            enabled=false
            if [[ "${types}" == *Custom* ]]; then
                [[ "${types}" == *"[Custom]"* ]] && enabled=true
            elif (( end < 100 )); then
                enabled=true
            fi
            printf '{"supported":true,"installed":%s,"enabled":%s,"limit":%d,"start":%d}\n' \
                "${installed}" "${enabled}" "${end}" "${start}"
            exit 0
        done
        printf '{"supported":false}\n'
        ;;
    set)
        exec pkexec "${helper}" set "${2:-}"
        ;;
    *)
        printf 'usage: bash %s status|set <55-95|off>\n' "${BASH_SOURCE[0]}" >&2
        exit 2
        ;;
esac
