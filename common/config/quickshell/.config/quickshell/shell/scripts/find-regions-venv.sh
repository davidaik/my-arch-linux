#!/usr/bin/env bash
# find-regions-venv.sh — run find_regions.py with the Python environment that
# has OpenCV (cv2 + cv2.ximgproc) and numpy (dots-hyprland find-regions-venv.sh,
# region selector content target regions).
#
# Usage (run through bash — scripts are non-executable, D-13):
#   bash find-regions-venv.sh --hyprctl --image <png> --max-width <w> --max-height <h>
#
# Python environment lookup order:
#   1. ${QUICKSHELL_VENV} if set
#   2. ~/.local/state/quickshell/.venv
#   3. system python3
# Each candidate is checked for cv2 + numpy before use; the first working one
# runs find_regions.py with the same arguments and prints its JSON on stdout.
#
# Packages required in the venv/system Python:
#   opencv-python-headless (provides cv2 and cv2.ximgproc) and numpy
#   Arch alternative: python-opencv (and python-numpy) from pacman.
#   Create the venv (idempotent):
#     python3 -m venv ~/.local/state/quickshell/.venv
#     ~/.local/state/quickshell/.venv/bin/pip install opencv-python-headless numpy

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PY_SCRIPT="${SCRIPT_DIR}/find_regions.py"
VENV="${QUICKSHELL_VENV:-${HOME}/.local/state/quickshell/.venv}"

if [[ ! -f "${PY_SCRIPT}" ]]; then
    printf 'find-regions-venv.sh: missing %s\n' "${PY_SCRIPT}" >&2
    exit 1
fi

candidates=()
[[ -x "${VENV}/bin/python" ]] && candidates+=("${VENV}/bin/python")
[[ -x "${VENV}/bin/python3" ]] && candidates+=("${VENV}/bin/python3")
if command -v python3 >/dev/null 2>&1; then
    candidates+=("$(command -v python3)")
fi

for py in "${candidates[@]}"; do
    if "${py}" -c 'import cv2, numpy' >/dev/null 2>&1; then
        exec "${py}" "${PY_SCRIPT}" "$@"
    fi
done

printf 'find-regions-venv.sh: no Python with cv2 and numpy found (checked: %s).\n' \
    "${candidates[*]:-none}" >&2
printf 'Install opencv-python-headless and numpy into %s or the system python3 (python-opencv).\n' \
    "${VENV}" >&2
exit 1
