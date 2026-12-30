#!/usr/bin/env bash
# yay.sh — AUR helper bootstrap (first step on the installed system)
#
# Decisions: D-169 (pinned AUR yay PKGBUILD in common/packages/yay, built and
# installed before Phase 2 so later phases can install AUR packages — e.g.
# google-chrome in Phase 10, D-38).
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo:
#   bash common/scripts/yay.sh   (or: bash install.sh)
#
# Installs the build toolchain from common/dependencies/yay.txt (base-devel, go,
# git), builds the pinned yay PKGBUILD (common/packages/yay/PKGBUILD) with
# makepkg in a throwaway temp directory and installs the resulting package with
# pacman -U. Skips the build when the pinned version is already installed.
# Idempotent: re-running is safe. System steps use sudo.
#
# Output is also saved to docs/reports/<date>-yay.txt in the checkout, so the
# run can be committed and reviewed. NO_REPORT=1 skips this; REPORT_DIR
# overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
DEPS="${COMMON_DIR}/dependencies/yay.txt"
PKG_DIR="${COMMON_DIR}/packages/yay"
PKGBUILD_FILE="${PKG_DIR}/PKGBUILD"
SRCINFO_FILE="${PKG_DIR}/.SRCINFO"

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
[[ -f "${PKGBUILD_FILE}" ]] ||
    die "missing ${PKGBUILD_FILE} — run this from a checkout of the repo"
[[ -f "${SRCINFO_FILE}" ]] ||
    die "missing ${SRCINFO_FILE} — run this from a checkout of the repo"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — makepkg refuses root, system steps use sudo"
command -v pacman >/dev/null 2>&1 || die "pacman not found — not an Arch system?"
command -v makepkg >/dev/null 2>&1 || die "makepkg not found — install base-devel first"
command -v sudo >/dev/null 2>&1 || die "sudo not found — run this as the sudo user"

# Pinned version from the repo PKGBUILD (D-169).
pkgver="$(sed -n 's/^pkgver=//p' "${PKGBUILD_FILE}" | head -1)"
pkgrel="$(sed -n 's/^pkgrel=//p' "${PKGBUILD_FILE}" | head -1)"
[[ -n "${pkgver}" && -n "${pkgrel}" ]] ||
    die "could not read pkgver/pkgrel from ${PKGBUILD_FILE}"
target_version="${pkgver}-${pkgrel}"

echo "AUR helper — yay ${target_version} (pinned in common/packages/yay)"
echo

# --- Build toolchain (D-169) ------------------------------------------------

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

# --- Build and install the pinned package (D-169) ---------------------------

installed_version="$(pacman -Q yay 2>/dev/null | awk '{print $2}' || true)"
if [[ "${installed_version}" == "${target_version}" ]]; then
    echo
    echo "yay ${target_version} is already installed — skipping the build."
else
    echo
    if [[ -n "${installed_version}" ]]; then
        echo "Installed yay is ${installed_version}; building the pinned ${target_version}:"
    else
        echo "Building the pinned yay ${target_version} in a temp directory:"
    fi

    build_dir="$(mktemp -d "${TMPDIR:-/tmp}/yay-build.XXXXXX")"
    trap 'rm -rf "${build_dir}"' EXIT

    cp "${PKGBUILD_FILE}" "${SRCINFO_FILE}" "${build_dir}/"
    # makepkg downloads the pinned source tarball, verifies the sha256sum in the
    # PKGBUILD and builds in the temp dir; nothing is left in the checkout.
    (
        cd "${build_dir}"
        makepkg --noconfirm --cleanbuild
    )

    pkgfile=""
    for candidate in "${build_dir}"/yay-"${target_version}"-*.pkg.tar.*; do
        [[ -f "${candidate}" ]] || continue
        # skip the debug package — only the main package is installed
        [[ "${candidate}" == *-debug-* ]] && continue
        pkgfile="${candidate}"
    done
    [[ -n "${pkgfile}" ]] ||
        die "makepkg did not produce yay-${target_version} in ${build_dir}"

    echo
    echo "Installing $(basename "${pkgfile}"):"
    sudo pacman -U --noconfirm --needed "${pkgfile}"
fi

# --- Result -----------------------------------------------------------------

echo
final_version="$(pacman -Q yay 2>/dev/null | awk '{print $2}' || true)"
[[ "${final_version}" == "${target_version}" ]] ||
    die "yay ${target_version} was expected after install, found '${final_version:-not installed}'"

command -v yay >/dev/null 2>&1 || die "yay is installed but not on PATH"
echo "yay ${final_version} installed: $(yay --version 2>/dev/null | head -1)"
echo
echo "Done — yay ${final_version} is ready for AUR packages (e.g. google-chrome in Phase 10)."
echo "Verify with: bash common/scripts/verify-yay.sh"
