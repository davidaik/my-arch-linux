#!/usr/bin/env bash
# install.sh — install a machine from this repo.
#
# On the official Arch ISO (UEFI mode, as root), from a checkout of this repo:
#   bash install.sh
#
# Runs the Phase 1 base install (common/scripts/base.sh) on the Arch ISO.
# On the installed system it first installs the AUR helper yay from the AUR
# (common/scripts/yay.sh, D-177), then runs Phase 2 (device hardware enablement
# — hardware/<device>/scripts/hardware.sh), Phase 3 (common system services —
# common/scripts/system-services.sh), Phase 4 (Hyprland session —
# common/scripts/hyprland.sh), Phase 5 (Greeter and login —
# common/scripts/greeter.sh), Phase 6 (Quickshell shell core —
# common/scripts/shell.sh), Phase 7 (control center and menus —
# common/scripts/control-center.sh), Phase 8 (dock — common/scripts/dock.sh) and
# Phase 9 (power — common/scripts/power.sh; idle, lock and lid rule —
# common/scripts/idle.sh), Phase 10 (default applications —
# common/scripts/apps.sh, D-299) and Phase 12 (Files —
# common/scripts/files.sh), and last rebuilds Quickshell if it does not match the
# installed Qt (common/scripts/rebuild-quickshell.sh, D-315); later phases will be called from here as their
# scripts land.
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
    # AUR helper bootstrap — yay is installed from the AUR first on the
    # installed system so later phases can install AUR packages (D-177).
    YAY="${REPO_ROOT}/common/scripts/yay.sh"
    [[ -f "${YAY}" ]] || die "missing ${YAY} — run this from a checkout of the repo"
    echo "Installed Arch system detected — bootstrapping the AUR helper (yay)."
    echo
    bash "${YAY}"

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
        bash "${REPO_ROOT}/hardware/${device}/scripts/hardware.sh"
    else
        echo "No Phase 2 hardware enablement script for this device (${vendor:-unknown} ${product:-unknown}) — skipping."
    fi

    # Phase 3 — common system services run on the installed system (D-15, D-91).
    SERVICES="${REPO_ROOT}/common/scripts/system-services.sh"
    [[ -f "${SERVICES}" ]] || die "missing ${SERVICES} — run this from a checkout of the repo"
    echo
    echo "Running Phase 3 (system services)."
    echo
    bash "${SERVICES}"

    # Phase 4 — Hyprland session (D-15, D-100).
    HYPRLAND="${REPO_ROOT}/common/scripts/hyprland.sh"
    [[ -f "${HYPRLAND}" ]] || die "missing ${HYPRLAND} — run this from a checkout of the repo"
    echo
    echo "Running Phase 4 (Hyprland session)."
    echo
    bash "${HYPRLAND}"

    # Phase 5 — Greeter and login (D-15, D-103).
    GREETER="${REPO_ROOT}/common/scripts/greeter.sh"
    [[ -f "${GREETER}" ]] || die "missing ${GREETER} — run this from a checkout of the repo"
    echo
    echo "Running Phase 5 (Greeter and login)."
    echo
    bash "${GREETER}"

    # Phase 6 — Quickshell shell core (D-15, D-112).
    SHELL="${REPO_ROOT}/common/scripts/shell.sh"
    [[ -f "${SHELL}" ]] || die "missing ${SHELL} — run this from a checkout of the repo"
    echo
    echo "Running Phase 6 (Quickshell shell core)."
    echo
    bash "${SHELL}"

    # Phase 7 — control center and menus (D-15, D-125).
    CONTROL_CENTER="${REPO_ROOT}/common/scripts/control-center.sh"
    if [[ -f "${CONTROL_CENTER}" ]]; then
        echo
        echo "Running Phase 7 (control center and menus)."
        echo
        bash "${CONTROL_CENTER}"
    fi

    # Phase 8 — dock (D-15, D-146).
    DOCK="${REPO_ROOT}/common/scripts/dock.sh"
    if [[ -f "${DOCK}" ]]; then
        echo
        echo "Running Phase 8 (dock)."
        echo
        bash "${DOCK}"
    fi

    # Phase 9 — power: PPD, charge threshold service, low-battery warning (D-15, D-158).
    POWER="${REPO_ROOT}/common/scripts/power.sh"
    if [[ -f "${POWER}" ]]; then
        echo
        echo "Running Phase 9 (power)."
        echo
        bash "${POWER}"
    fi

    # Phase 9 — idle, lock and lid rule (D-15, D-161).
    IDLE="${REPO_ROOT}/common/scripts/idle.sh"
    if [[ -f "${IDLE}" ]]; then
        echo
        echo "Running Phase 9 (idle & lock)."
        echo
        bash "${IDLE}"
    fi

    # Phase 10 — default applications (D-38, D-76, D-299).
    APPS="${REPO_ROOT}/common/scripts/apps.sh"
    if [[ -f "${APPS}" ]]; then
        echo
        echo "Running Phase 10 (default applications)."
        echo
        bash "${APPS}"
    fi

    # Phase 12 — Files, the Quickshell-native file manager (D-247…D-286).
    FILES="${REPO_ROOT}/common/scripts/files.sh"
    if [[ -f "${FILES}" ]]; then
        echo
        echo "Running Phase 12 (Files)."
        echo
        bash "${FILES}"
    fi

    # Last, because every phase may update Qt: rebuild Quickshell if Arch has
    # not done so for the installed Qt (D-315). Does nothing when they match.
    REBUILD_QS="${REPO_ROOT}/common/scripts/rebuild-quickshell.sh"
    [[ -f "${REBUILD_QS}" ]] || die "missing ${REBUILD_QS} — run this from a checkout of the repo"
    echo
    echo "Checking Quickshell against the installed Qt."
    echo
    bash "${REBUILD_QS}"
else
    die "unsupported environment — run this on the official Arch ISO (see docs/install.md)"
fi
