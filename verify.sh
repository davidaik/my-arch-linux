#!/usr/bin/env bash
# verify.sh — check a machine built from this repo against the roadmap requirements.
#
# On the installed Arch system, from a checkout of the repo:
#   bash verify.sh
#
# Non-destructive. Phase 1 today: runs the BASE acceptance checks
# (common/scripts/verify-base.sh). Later phases add their checks here as they land.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERIFY_BASE="${REPO_ROOT}/common/scripts/verify-base.sh"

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

exec bash "${VERIFY_BASE}"
