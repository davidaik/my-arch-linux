#!/usr/bin/env bash
# yay.sh — AUR helper bootstrap (first step on the installed system)
#
# Decisions: D-177 (yay is installed by the setup from the live AUR, not
# packaged with the repo; supersedes D-169) — installed first on the installed
# system before Phase 2 so later phases can install AUR packages, e.g.
# google-chrome in Phase 10 (D-38).
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo:
#   bash common/scripts/yay.sh   (or: bash install.sh)
#
# Installs the build toolchain from common/dependencies/yay.txt (base-devel, go,
# git), then clones the AUR yay package into a throwaway temp directory, builds
# it with makepkg and installs the resulting package with pacman -U. Nothing is
# vendored in the repo and nothing is left in the checkout. Skips the build when
# yay is already installed. Idempotent: re-running is safe. System steps use
# sudo.
#
# Output is also saved to docs/reports/<date>-yay.txt in the checkout, so the
# run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/yay.txt"
AUR_URL="https://aur.archlinux.org/yay.git"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${YAY_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-yay.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Packaging — AUR helper bootstrap (yay)\n'
            printf 'generated: %s\nscript: common/scripts/yay.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            YAY_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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
[[ -f "${DEPS}" ]] ||
    die "missing ${DEPS} — run this from a checkout of the repo"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — makepkg refuses root, system steps use sudo"
command -v pacman >/dev/null 2>&1 || die "pacman not found — not an Arch system?"
command -v makepkg >/dev/null 2>&1 || die "makepkg not found — install base-devel first"
command -v git >/dev/null 2>&1 || die "git not found — install git first"
command -v sudo >/dev/null 2>&1 || die "sudo not found — run this as the sudo user"

echo "AUR helper — yay (installed from the AUR, D-177)"
echo

# --- Build toolchain (D-177) ------------------------------------------------

packages=()
while IFS= read -r line; do
    line="${line%%#*}"
    read -r pkg _ <<<"${line}" || true
    [[ -n "${pkg}" ]] && packages+=("${pkg}")
done <"${DEPS}"

(( ${#packages[@]} > 0 )) || die "no packages listed in ${DEPS}"

echo "Installing the yay build toolchain from common/dependencies/yay.txt (${#packages[@]}):"
printf '  %s\n' "${packages[@]}"
echo

sudo pacman -Syu --needed "${packages[@]}"

# --- Build and install from the AUR (D-177) ---------------------------------

installed_version="$(pacman -Q yay 2>/dev/null | awk '{print $2}' || true)"
if [[ -n "${installed_version}" ]] && command -v yay >/dev/null 2>&1; then
    echo
    echo "yay ${installed_version} is already installed — skipping the build."
else
    echo
    if [[ -n "${installed_version}" ]]; then
        echo "yay ${installed_version} is installed but not on PATH; rebuilding from the AUR:"
    else
        echo "Cloning and building yay from the AUR in a temp directory:"
    fi

    build_dir="$(mktemp -d "${TMPDIR:-/tmp}/yay-build.XXXXXX")"
    trap 'rm -rf "${build_dir}"' EXIT

    # The AUR package (PKGBUILD + source tarball) is cloned and built in the
    # temp dir; nothing is vendored in or left behind in the checkout.
    git clone --depth 1 "${AUR_URL}" "${build_dir}/yay"
    (
        cd "${build_dir}/yay"
        makepkg --syncdeps --noconfirm --cleanbuild
    )

    pkgfile=""
    for candidate in "${build_dir}"/yay/yay-*.pkg.tar.*; do
        [[ -f "${candidate}" ]] || continue
        # skip the debug package — only the main package is installed
        [[ "${candidate}" == *-debug-* ]] && continue
        pkgfile="${candidate}"
    done
    [[ -n "${pkgfile}" ]] ||
        die "makepkg did not produce a yay package in ${build_dir}/yay"

    echo
    echo "Installing $(basename "${pkgfile}"):"
    sudo pacman -U --noconfirm --needed "${pkgfile}"
fi

# --- Result -----------------------------------------------------------------

echo
final_version="$(pacman -Q yay 2>/dev/null | awk '{print $2}' || true)"
[[ -n "${final_version}" ]] ||
    die "yay was expected after install, found 'not installed'"

command -v yay >/dev/null 2>&1 || die "yay is installed but not on PATH"
echo "yay ${final_version} installed: $(yay --version 2>/dev/null | head -1)"
echo
echo "Done — yay ${final_version} is ready for AUR packages (e.g. google-chrome in Phase 10)."
echo "Verify with: bash common/scripts/verify-yay.sh"
