#!/usr/bin/env bash
# install.sh — install a machine from this repo.
#
# On the official Arch ISO (UEFI mode, as root), from a checkout of this repo:
#   bash install.sh
#
# Runs the Phase 1 base install (common/scripts/base.sh). Later phases
# (roadmap Phases 2–10) run from the installed system and will be called
# from here as their scripts land. To check an installed machine: bash verify.sh.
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
    echo "Running on an installed Arch system — nothing to install." >&2
    echo "Phase 1 (base install) runs from the Arch ISO — boot it and run: bash install.sh" >&2
    echo "To check the installed system instead: bash verify.sh" >&2
    echo "Later phases (roadmap Phases 2–10) are not scripted yet — see docs/roadmap.md." >&2
    echo "The install guide is docs/install.md." >&2
    exit 1
fi

die "unsupported environment — run this on the official Arch ISO (see docs/install.md)"
