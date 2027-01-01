#!/usr/bin/env bash
# verify-apps.sh — check the Phase 10 default applications component
#
# Decisions: D-38 (Google Chrome from the AUR), D-76 (http/https + HTML
# default associations), D-146 (dock pin), D-177 (yay bootstrap), D-299 (Phase
# 10 apps component).
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo:
#   bash verify.sh                             # entry point — all phases
#   bash common/scripts/verify-apps.sh         # this script directly
#
# Non-destructive: prints PASS/FAIL per automated criterion and exits non-zero
# if any fail. Checks the dependency list, the installed google-chrome package
# and binary/desktop entry, and that install.sh / verify.sh wire this component
# in.
#
# Output is also saved to docs/reports/<date>-verify-apps.txt in the checkout,
# so the run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS_AUR="${COMMON_DIR}/dependencies/apps-aur.txt"
APPS_SH="${COMMON_DIR}/scripts/apps.sh"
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
[[ -f "${APPS_SH}" ]] ||
    die "missing ${APPS_SH} — run this from a checkout of the repo"

# --- Report capture ---------------------------------------------------------

if [[ -z "${APPS_VERIFY_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-verify-apps.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Packaging — verify default applications\n'
            printf 'generated: %s\nscript: common/scripts/verify-apps.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            APPS_VERIFY_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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

printf 'Verifying the default applications component\n'
echo

# --- Dependency list (D-38, D-299) ------------------------------------------

echo
echo "Dependency list (D-38):"
if [[ -f "${DEPS_AUR}" ]]; then
    ok "common/dependencies/apps-aur.txt exists"
else
    bad "common/dependencies/apps-aur.txt exists"
fi
file_grep "apps-aur.txt lists google-chrome" \
    '^google-chrome([[:space:]]|$)' "${DEPS_AUR}"
file_grep "apps.sh installs apps-aur.txt with yay" \
    'yay -S --needed' "${APPS_SH}"

# --- Installed Google Chrome ------------------------------------------------

echo
echo "Installed Google Chrome:"
if command -v pacman >/dev/null 2>&1; then
    if pacman -Q google-chrome >/dev/null 2>&1; then
        ok "google-chrome package installed ($(pacman -Q google-chrome | awk '{print $2}'))"
    else
        bad "google-chrome package installed"
    fi
else
    note "pacman not available — skipped the package check"
fi
if command -v google-chrome-stable >/dev/null 2>&1 || command -v google-chrome >/dev/null 2>&1; then
    ok "google-chrome binary is on PATH"
else
    bad "google-chrome binary is on PATH"
fi
if [[ -f /usr/share/applications/google-chrome.desktop ]]; then
    ok "google-chrome.desktop entry installed (dock pin, D-146)"
else
    bad "google-chrome.desktop entry installed (dock pin, D-146)"
fi

# --- Wiring (D-299) ---------------------------------------------------------

echo
echo "install.sh / verify.sh wiring:"
file_grep "install.sh runs apps.sh" 'common/scripts/apps\.sh' "${INSTALL_SH}"
file_grep "verify.sh runs verify-apps.sh" 'verify-apps\.sh' "${VERIFY_SH}"

# --- Summary ----------------------------------------------------------------

echo
if [[ "${fail}" -eq 0 ]]; then
    echo "Done: ${pass} checks passed, 0 failed — the default applications component is complete."
    exit 0
fi
echo "Done: ${pass} checks passed, ${fail} failed — the default applications component is not complete yet."
exit 1
