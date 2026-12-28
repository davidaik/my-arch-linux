#!/usr/bin/env bash
# install.sh — install a machine from this repo.
#
# On the official Arch ISO (UEFI mode, as root), from a checkout of this repo:
#   bash install.sh
#
# Runs the Phase 1 base install (common/scripts/base.sh) on the Arch ISO.
# On the installed system it runs Phase 2 (device hardware enablement —
# hardware/<device>/scripts/hardware.sh); later phases (roadmap Phases 3–10)
# will be called from here as their scripts land.
# To check an installed machine: bash verify.sh.
# Step-by-step: docs/install.md.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BASE="${REPO_ROOT}/common/scripts/base.sh"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

if [[ -d /run/archiso ]]; then
    [[ -f "${BASE}" ]] || die "missing ${BASE} — run this from a checkout of the repo"
    echo "Live Arch ISO detected — running Phase 1 (Arch base install)."
    echo
    exec bash "${BASE}"
fi

if [[ -f /etc/arch-release ]]; then
    # Phase 2 — device overlay runs on the installed system (D-02, D-15).
    vendor="$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || true)"
    product="$(cat /sys/class/dmi/id/product_name 2>/dev/null || true)"
    device=""
    case "${vendor}:${product}" in
        "Dell Inc.:Latitude 5300"*) device="dell-latitude-5300" ;;
    esac
    if [[ -n "${device}" && -f "${REPO_ROOT}/hardware/${device}/scripts/hardware.sh" ]]; then
        echo "Installed Arch system detected — running Phase 2 (hardware enablement: ${device})."
        echo
        exec bash "${REPO_ROOT}/hardware/${device}/scripts/hardware.sh"
    fi
    echo "Running on an installed Arch system — Phase 1 (base install) runs from the Arch ISO." >&2
    echo "No Phase 2 hardware enablement script for this device (${vendor:-unknown} ${product:-unknown})." >&2
    echo "To check the installed system instead: bash verify.sh" >&2
    echo "Later phases (roadmap Phases 3–10) are not scripted yet — see docs/roadmap.md." >&2
    echo "The install guide is docs/install.md." >&2
    exit 1
fi

die "unsupported environment — run this on the official Arch ISO (see docs/install.md)"
