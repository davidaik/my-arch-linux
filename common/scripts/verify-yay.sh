#!/usr/bin/env bash
# verify-yay.sh — check the AUR helper bootstrap (yay)
#
# Decisions: D-177 (yay is installed by the setup from the live AUR, not
# packaged with the repo; supersedes D-169), D-38.
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo:
#   bash verify.sh                             # entry point — Phases 1–9 + yay
#   bash common/scripts/verify-yay.sh          # this script directly
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero
# if any fail. Checks the build toolchain dependency list and packages, that
# the repo does not ship a yay package, that yay.sh builds it from the AUR in a
# temp dir, that yay is installed and runs, and that install.sh / verify.sh
# wire this component in.
#
# Output is also saved to docs/reports/<date>-verify-yay.txt in the checkout, so
# the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/yay.txt"
PACKAGE_DIR="${COMMON_DIR}/packages/yay"
YAY_SH="${COMMON_DIR}/scripts/yay.sh"
INSTALL_SH="${REPO_ROOT}/install.sh"
VERIFY_SH="${REPO_ROOT}/verify.sh"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root)"
[[ -f "${YAY_SH}" ]] ||
    die "missing ${YAY_SH} — run this from a checkout of the repo"

# --- Report capture ---------------------------------------------------------

if [[ -z "${YAY_VERIFY_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-yay.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Packaging — verify AUR helper (yay)\n'
            printf 'generated: %s\nscript: common/scripts/verify-yay.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            YAY_VERIFY_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
        } 2>&1 | tee "${report_file}"
        status=${PIPESTATUS[0]}
        set -e
        printf '\nReport saved: %s\n' "${report_file}"
        printf 'Commit it and share for review.\n'
        exit "${status}"
    fi
fi

# --- Result helpers ---------------------------------------------------------

pass=0
fail=0

ok() {
    printf '  [PASS] %s\n' "$*"
    pass=$((pass + 1))
}

bad() {
    printf '  [FAIL] %s\n' "$*"
    fail=$((fail + 1))
}

note() {
    printf '  [NOTE] %s\n' "$*"
}

check() {
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        ok "${desc}"
    else
        bad "${desc}"
    fi
}

file_grep() { # $1 = description, $2 = extended regex, $3... = files/dirs
    local desc="$1" pattern="$2"
    shift 2
    if grep -REqs -- "${pattern}" "$@"; then
        ok "${desc}"
    else
        bad "${desc} (pattern '${pattern}' not found in $*)"
    fi
}

printf 'Verifying the AUR helper — yay\n'
echo

# --- No yay package in the repo, bootstrap from the AUR (D-177) -------------

echo
echo "Repo packaging (D-177):"
if [[ ! -e "${PACKAGE_DIR}" ]]; then
    ok "no yay package shipped in the repo (common/packages/yay absent)"
else
    bad "no yay package shipped in the repo (common/packages/yay present)"
fi
file_grep "yay.sh clones the AUR package" \
    'aur\.archlinux\.org/yay\.git' "${YAY_SH}"
file_grep "yay.sh builds in a temp directory" \
    'mktemp -d' "${YAY_SH}"

# --- Dependency list and toolchain ------------------------------------------

echo
echo "Dependencies and build toolchain:"
if [[ -f "${DEPS}" ]]; then
    ok "yay dependency list present (common/dependencies/yay.txt)"
else
    bad "yay dependency list present (common/dependencies/yay.txt)"
fi
for pkg in base-devel go git; do
    file_grep "yay dependency list includes ${pkg}" \
        "^${pkg}([[:space:]]|\$)" "${DEPS}"
done
if command -v pacman >/dev/null 2>&1; then
    check "yay build toolchain installed (base-devel, go, git)" \
        pacman -T base-devel go git
else
    note "pacman not available — skipped the package check"
fi

# --- Installed yay ----------------------------------------------------------

echo
echo "Installed yay:"
if command -v pacman >/dev/null 2>&1; then
    if pacman -Q yay >/dev/null 2>&1; then
        ok "yay package installed ($(pacman -Q yay | awk '{print $2}'))"
    else
        bad "yay package installed"
    fi
else
    note "pacman not available — skipped the package check"
fi
if command -v yay >/dev/null 2>&1; then
    ok "yay is on PATH"
    if yay --version >/dev/null 2>&1; then
        ok "yay --version succeeds"
        note "yay version: $(yay --version 2>/dev/null | head -1)"
    else
        bad "yay --version succeeds"
    fi
else
    bad "yay is on PATH"
fi

# --- Wiring (D-177) ---------------------------------------------------------

echo
echo "install.sh / verify.sh wiring:"
file_grep "install.sh runs yay.sh" 'common/scripts/yay\.sh' "${INSTALL_SH}"
file_grep "verify.sh runs verify-yay.sh" 'verify-yay\.sh' "${VERIFY_SH}"
yay_line="$(grep -n 'common/scripts/yay\.sh' "${INSTALL_SH}" 2>/dev/null | head -1 | cut -d: -f1 || true)"
hw_line="$(grep -n 'hardware/\${device}/scripts/hardware\.sh' "${INSTALL_SH}" 2>/dev/null | head -1 | cut -d: -f1 || true)"
if [[ -n "${yay_line}" && -n "${hw_line}" && "${yay_line}" -lt "${hw_line}" ]]; then
    ok "install.sh runs yay.sh before Phase 2 (hardware)"
else
    bad "install.sh runs yay.sh before Phase 2 (hardware) (yay line ${yay_line:-?}, hardware line ${hw_line:-?})"
fi

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} checks passed, 0 failed — the AUR helper bootstrap is complete."
    exit 0
fi
echo "Done: ${pass} checks passed, ${fail} failed — the AUR helper bootstrap is not complete yet."
exit 1
