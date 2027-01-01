#!/usr/bin/env bash
# apps.sh — Phase 10: default applications
#
# Decisions: D-38 (web browser Google Chrome), D-76 (http/https + HTML default
# associations), D-146 (dock default pin), D-177 (yay bootstrap), D-299 (Phase
# 10 apps component).
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo:
#   bash common/scripts/apps.sh   (or: bash install.sh)
#
# Installs the default-app package lists: common/dependencies/apps.txt with
# pacman and common/dependencies/apps-aur.txt (google-chrome) with yay. The
# AUR helper is bootstrapped first by common/scripts/yay.sh (run by install.sh
# before Phase 2). Idempotent: re-running is safe (--needed / pacman -Q).
#
# Output is also saved to docs/reports/<date>-apps.txt in the checkout, so the
# run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/apps.txt"
DEPS_AUR="${COMMON_DIR}/dependencies/apps-aur.txt"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${APPS_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-apps.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 10 — default applications\n'
            printf 'generated: %s\nscript: common/scripts/apps.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            APPS_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
        } 2>&1 | tee "${report_file}"
        status=${PIPESTATUS[0]}
        set -e
        printf '\nReport saved: %s\n' "${report_file}"
        printf 'Commit it and share for review.\n'
        exit "${status}"
    fi
fi

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root)"
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"
[[ -f "${DEPS_AUR}" ]] ||
    die "missing ${DEPS_AUR} — run this from a checkout of the repo"
command -v pacman >/dev/null 2>&1 || die "pacman is missing — is this Arch?"
command -v sudo >/dev/null 2>&1 || die "sudo is missing — install it first (base.sh)"

read_packages() { # $1 = dependency list file; prints package names
    local line pkg
    while IFS= read -r line; do
        line="${line%%#*}"
        read -r pkg _ <<<"${line}" || true
        [[ -n "${pkg}" ]] && printf '%s\n' "${pkg}"
    done <"$1"
}

echo "Phase 10 — default applications"
echo

# --- Repo packages (apps.txt) ------------------------------------------------

packages=()
while IFS= read -r pkg; do
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done < <(read_packages "${DEPS}")

if (( ${#packages[@]} > 0 )); then
    echo "Installing default app packages from common/dependencies/apps.txt (${#packages[@]}):"
    printf '  %s\n' "${packages[@]}"
    echo
    sudo pacman -Syu --needed "${packages[@]}"
    echo
else
    echo "Repository packages: none in common/dependencies/apps.txt (foot, starship,"
    echo "btop, nano and bash come from their own component lists; D-299)."
    echo
fi

# --- AUR packages (apps-aur.txt) ---------------------------------------------

aur_packages=()
while IFS= read -r pkg; do
    [[ -n "${pkg}" ]] && aur_packages+=("${pkg}")
done < <(read_packages "${DEPS_AUR}")

if (( ${#aur_packages[@]} > 0 )); then
    echo "Installing default app AUR packages from common/dependencies/apps-aur.txt (${#aur_packages[@]}):"
    printf '  %s\n' "${aur_packages[@]}"
    echo
    command -v yay >/dev/null 2>&1 ||
        die "yay is required for the AUR packages (${aur_packages[*]}) — run: bash common/scripts/yay.sh first"
    yay -S --needed "${aur_packages[@]}"
    echo
fi

# --- Verify -----------------------------------------------------------------

missing=0
for pkg in "${packages[@]}" "${aur_packages[@]}"; do
    if pacman -Q "${pkg}" >/dev/null 2>&1; then
        printf '  installed: %s (%s)\n' "${pkg}" "$(pacman -Q "${pkg}" | awk '{print $2}')"
    else
        printf '  MISSING:   %s\n' "${pkg}"
        missing=1
    fi
done
(( missing == 0 )) || die "some default app packages are not installed"

echo
echo "Default applications installed."
echo
echo "Google Chrome (D-38) is the decided browser for http/https URLs and HTML"
echo "files (D-76), a default dock pin (google-chrome, D-146) and follows the"
echo "dark/light theme through the stowed ~/.config/chrome-flags.conf (D-187)."
echo
echo "Next:"
echo "  bash common/scripts/verify-apps.sh       # automated checks"
echo "  bash common/scripts/dock-checks.sh dock  # Chrome pin resolves in the dock"
