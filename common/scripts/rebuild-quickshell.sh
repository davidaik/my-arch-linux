#!/usr/bin/env bash
# rebuild-quickshell.sh — rebuild Quickshell when Qt moved on without it
#
# Decisions: D-315 (local rebuild of the official package), D-121 (the Qt
# mismatch warning). Quickshell uses private Qt interfaces, so it must be built
# against the exact Qt release that is installed. Arch does not always rebuild
# it for a Qt patch release; Quickshell then warns that crashes are likely.
#
# Run on the installed Arch system as your normal user, from a checkout of the
# repo, e.g. after a system update:
#   bash common/scripts/rebuild-quickshell.sh   (or: bash install.sh)
#
# Does nothing when the Qt versions match. Otherwise it updates the system (a
# rebuilt official package wins) and, if that did not help, builds Arch's own
# PKGBUILD for the installed version in a throwaway temp directory and installs
# the result with pacman -U. The version stays the same on purpose: pacman keeps
# the local build on "-S --needed" and replaces it with the next official
# release. Build-only dependencies are removed again. Idempotent. System steps
# use sudo.
#
# Output is also saved to docs/reports/<date>-rebuild-quickshell.txt in the
# checkout. NO_REPORT=1 skips this; REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
PKG_URL="https://gitlab.archlinux.org/archlinux/packaging/packages/quickshell.git"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${REBUILD_QS_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-rebuild-quickshell.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Packaging — Quickshell rebuild against the installed Qt\n'
            printf 'generated: %s\nscript: common/scripts/rebuild-quickshell.sh\ncheckout commit: %s\nkernel: %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)"
            REBUILD_QS_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
        } 2>&1 | tee "${report_file}"
        status=${PIPESTATUS[0]}
        set -e
        printf '\nReport saved: %s\n' "${report_file}"
        printf 'Commit it and share for review.\n'
        exit "${status}"
    fi
fi

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — run this on the installed system"
[[ -f /etc/arch-release ]] || die "not an installed Arch system"
[[ ${EUID} -ne 0 ]] ||
    die "run as your normal user (not root) — makepkg refuses root, system steps use sudo"
for tool in pacman makepkg git sudo; do
    command -v "${tool}" >/dev/null 2>&1 ||
        die "${tool} not found — run common/scripts/yay.sh first (build toolchain)"
done
pacman -Q quickshell >/dev/null 2>&1 ||
    die "quickshell is not installed — run common/scripts/shell.sh first"

# --- Qt versions ------------------------------------------------------------

# Sets qt_running and qt_built from "Qt: 6.12.1 (built against 6.12.0)".
read_qt() {
    local out
    out="$(quickshell --version --verbose 2>&1)" ||
        die "quickshell does not start: ${out}"
    [[ "${out}" =~ Qt:\ ([0-9.]+)\ \(built\ against\ ([0-9.]+)\) ]] ||
        die "no Qt versions in the output of 'quickshell --version --verbose'"
    qt_running="${BASH_REMATCH[1]}"
    qt_built="${BASH_REMATCH[2]}"
    echo "quickshell $(pacman -Q quickshell | awk '{print $2}'): built against Qt ${qt_built}, installed Qt ${qt_running}"
}

read_qt
if [[ "${qt_built}" == "${qt_running}" ]]; then
    echo "The Qt versions match — nothing to do."
    exit 0
fi

# --- Official update first --------------------------------------------------

echo
echo "Updating the system, in case Arch has a rebuilt package:"
sudo pacman -Syu --needed quickshell
echo
read_qt

# --- Local build ------------------------------------------------------------

if [[ "${qt_built}" != "${qt_running}" ]]; then
    version="$(pacman -Q quickshell | awk '{print $2}')"
    tag="${version/:/-}"
    build_dir="$(mktemp -d "${TMPDIR:-/tmp}/quickshell-build.XXXXXX")"
    trap 'rm -rf "${build_dir}"' EXIT

    echo
    echo "Building quickshell ${version} from Arch's PKGBUILD in a temp directory:"
    git -c advice.detachedHead=false clone --depth 1 --branch "${tag}" \
        "${PKG_URL}" "${build_dir}/quickshell"
    (
        cd "${build_dir}/quickshell"
        # Keep the result here even if makepkg.conf sets another place.
        PKGDEST="${build_dir}/quickshell" \
            makepkg --syncdeps --rmdeps --noconfirm --cleanbuild
    )

    pkgfile=""
    for candidate in "${build_dir}"/quickshell/quickshell-*.pkg.tar.*; do
        [[ -f "${candidate}" ]] || continue
        # skip the debug package — only the main package is installed
        [[ "${candidate}" == *-debug-* ]] && continue
        pkgfile="${candidate}"
    done
    [[ -n "${pkgfile}" ]] || die "makepkg did not produce a quickshell package"

    echo
    echo "Installing $(basename "${pkgfile}"):"
    # No --needed: the version is the same as the installed one.
    sudo pacman -U --noconfirm "${pkgfile}"
    echo
    read_qt
fi

# --- Result -----------------------------------------------------------------

[[ "${qt_built}" == "${qt_running}" ]] ||
    die "quickshell is still built against Qt ${qt_built}, but Qt ${qt_running} is installed"
echo
echo "Done — log out and back in so the shell runs the new build."
