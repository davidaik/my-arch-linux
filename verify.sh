#!/usr/bin/env bash
# verify.sh — check a machine built from this repo against the roadmap requirements.
#
# On the installed Arch system, from a checkout of the repo:
#   bash verify.sh
#
# Non-destructive. Phase 1: BASE acceptance checks (common/scripts/verify-base.sh).
# Phase 2: device overlay checks (hardware/<device>/scripts/verify-hardware.sh).
# Phase 3: system services checks (common/scripts/verify-system-services.sh).
# Phase 4: Hyprland session checks (common/scripts/verify-hyprland.sh).
# Phase 5: greeter and login checks (common/scripts/verify-greeter.sh).
# Phase 6: Quickshell shell core checks (common/scripts/verify-shell.sh).
# Phase 7: control center and menus checks (common/scripts/verify-control-center.sh).
# Phase 8: dock checks (common/scripts/verify-dock.sh).
# Phase 9: power checks (common/scripts/verify-power.sh) and idle/lock/lid checks
# (common/scripts/verify-idle.sh).
# QML lint: common/scripts/qml-lint.sh (qmllint + built-in checks, D-141).
# AUR helper — yay bootstrap checks (common/scripts/verify-yay.sh, D-177).
# Default applications checks (common/scripts/verify-apps.sh, D-299).
# Later phases add their checks here as they land.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERIFY_BASE="${REPO_ROOT}/common/scripts/verify-base.sh"
VERIFY_YAY="${REPO_ROOT}/common/scripts/verify-yay.sh"
VERIFY_APPS="${REPO_ROOT}/common/scripts/verify-apps.sh"
VERIFY_SERVICES="${REPO_ROOT}/common/scripts/verify-system-services.sh"
VERIFY_HYPRLAND="${REPO_ROOT}/common/scripts/verify-hyprland.sh"
VERIFY_GREETER="${REPO_ROOT}/common/scripts/verify-greeter.sh"
VERIFY_SHELL="${REPO_ROOT}/common/scripts/verify-shell.sh"
VERIFY_CONTROL_CENTER="${REPO_ROOT}/common/scripts/verify-control-center.sh"
VERIFY_DOCK="${REPO_ROOT}/common/scripts/verify-dock.sh"
VERIFY_POWER="${REPO_ROOT}/common/scripts/verify-power.sh"
VERIFY_IDLE="${REPO_ROOT}/common/scripts/verify-idle.sh"
VERIFY_FILES="${REPO_ROOT}/common/scripts/verify-files.sh"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

if [[ -d /run/archiso ]]; then
    die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
fi
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run verify.sh on the installed machine (see docs/install.md)"
[[ -f "${VERIFY_BASE}" ]] ||
    die "missing ${VERIFY_BASE} — run this from a checkout of the repo"

status=0

# Phase 1 — Arch base install (BASE acceptance)
bash "${VERIFY_BASE}" || status=$?

# AUR helper — yay bootstrap (D-177). Runs first on the installed system in
# install.sh, so it is checked before Phase 2.
if [[ -f "${VERIFY_YAY}" ]]; then
    echo
    bash "${VERIFY_YAY}" || status=$?
fi

# Phase 2 — device overlay checks (hardware/<device>/scripts/verify-hardware.sh).
# A device overlay is applied on top of the common base (D-02, D-15); the device
# is matched by DMI.
vendor="$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || true)"
product="$(cat /sys/class/dmi/id/product_name 2>/dev/null || true)"
device=""
case "${vendor}:${product}" in
    "Dell Inc.:Latitude 5300"*) device="dell-latitude-5300" ;;
esac

if [[ -n "${device}" ]]; then
    VERIFY_HW="${REPO_ROOT}/hardware/${device}/scripts/verify-hardware.sh"
    if [[ -f "${VERIFY_HW}" ]]; then
        echo
        bash "${VERIFY_HW}" || status=$?
    fi
fi
# Phase 3 — common system services checks (common/scripts/verify-system-services.sh).
if [[ -f "${VERIFY_SERVICES}" ]]; then
    echo
    bash "${VERIFY_SERVICES}" || status=$?
fi

# Phase 4 — Hyprland session checks (common/scripts/verify-hyprland.sh).
# Run inside the Hyprland session for the live SESSION checks; outside it the
# script checks the static setup and reports the live checks as not run.
if [[ -f "${VERIFY_HYPRLAND}" ]]; then
    echo
    bash "${VERIFY_HYPRLAND}" || status=$?
fi

# Phase 5 — greeter and login checks (common/scripts/verify-greeter.sh).
# Run inside the Hyprland session started through the greeter for the live
# LOGIN checks; outside the session the static checks run and the live checks
# are reported as not run.
if [[ -f "${VERIFY_GREETER}" ]]; then
    echo
    bash "${VERIFY_GREETER}" || status=$?
fi

# Phase 6 — Quickshell shell core checks (common/scripts/verify-shell.sh).
# Run inside the Hyprland session for the live shell checks; outside it the
# static checks run and the live checks are reported as not run.
if [[ -f "${VERIFY_SHELL}" ]]; then
    echo
    bash "${VERIFY_SHELL}" || status=$?
fi

# Phase 7 — control center and menus checks (common/scripts/verify-control-center.sh).
# Run inside the Hyprland session for the live checks; outside it the static
# checks run and the live checks are reported as not run.
if [[ -f "${VERIFY_CONTROL_CENTER}" ]]; then
    echo
    bash "${VERIFY_CONTROL_CENTER}" || status=$?
fi

# Phase 8 — dock checks (common/scripts/verify-dock.sh).
# Run inside the Hyprland session for the live checks; outside the static
# checks run and the live checks are reported as not run.
if [[ -f "${VERIFY_DOCK}" ]]; then
    echo
    bash "${VERIFY_DOCK}" || status=$?
fi

# Phase 9 — power checks (common/scripts/verify-power.sh).
if [[ -f "${VERIFY_POWER}" ]]; then
    echo
    bash "${VERIFY_POWER}" || status=$?
fi

# Phase 9 — idle, lock and lid checks (common/scripts/verify-idle.sh).
if [[ -f "${VERIFY_IDLE}" ]]; then
    echo
    bash "${VERIFY_IDLE}" || status=$?
fi

  # Phase 10 — default applications checks (common/scripts/verify-apps.sh).
  if [[ -f "${VERIFY_APPS}" ]]; then
      echo
      bash "${VERIFY_APPS}" || status=$?
  fi

# Phase 12 — Files checks (common/scripts/verify-files.sh).
# Run inside the Hyprland session for the live checks; outside it the static
# checks run and the live checks are reported as not run.
if [[ -f "${VERIFY_FILES}" ]]; then
    echo
    bash "${VERIFY_FILES}" || status=$?
fi

# QML lint — Quickshell shell and greeter (common/scripts/qml-lint.sh, D-141).
# Built-in checks everywhere; qmllint when qt6-declarative is installed
# (--require-qt makes a missing qmllint a failure on the installed system).
# Syntax/type errors fail, warnings are reported (run with --strict once the
# warning baseline is clean).
if [[ -f "${REPO_ROOT}/common/scripts/qml-lint.sh" ]]; then
    echo
    NO_REPORT=1 bash "${REPO_ROOT}/common/scripts/qml-lint.sh" --require-qt || status=$?
fi

exit "${status}"
