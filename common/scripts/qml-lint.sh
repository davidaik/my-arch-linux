#!/usr/bin/env bash
# qml-lint.sh — static QML lint for the Quickshell shell and greeter (D-141)
#
# Decisions: D-121 (imports stay inside the config root), D-140 (QML syntax
# errors blackhole the whole shell — caught here instead of at runtime), D-141
# (this linter, qmllint settings, pre-commit hook, verify.sh wiring).
#
# Run from anywhere in the repo (works on any host, not only Arch):
#   bash common/scripts/qml-lint.sh             # whole Quickshell config
#   bash common/scripts/qml-lint.sh --strict    # warnings fail too
#   bash common/scripts/qml-lint.sh --no-qt     # built-in checks only
#   bash common/scripts/qml-lint.sh --require-qt  # missing qmllint is a failure
#   bash common/scripts/qml-lint.sh --staged    # exit 0 early when no QML staged
#
# Two layers:
#  1. Built-in checks that need only bash/grep:
#       - balanced braces in every QML file
#       - no stray suffix glued to a call token (`Theme.fs(...)r`, D-140)
#       - every `Tokens.<name>` used in QML exists in shared/Tokens.js
#  2. Qt's own `qmllint` (qt6-declarative), when it is installed, over a
#     staging copy of the Quickshell config that mirrors the deployment: the
#     greeter's `import "shared/Tokens.js"` resolves because greeter.sh copies
#     shell/shared into the greeter config root, so the lint does the same in a
#     temp directory. `.config/quickshell/.qmllint.ini` sets the severity of
#     each warning category. Syntax/type errors always fail; warnings fail
#     only with --strict.
#
# Output is also saved to docs/reports/<date>-qml-lint.txt when run from a
# checkout, so a run can be committed and reviewed. NO_REPORT=1 skips this;
# REPORT_DIR overrides the directory. The pre-commit hook sets NO_REPORT=1.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMON_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
REPO_ROOT="$(cd "${COMMON_DIR}/.." && pwd)"
QS_ROOT="${COMMON_DIR}/config/quickshell/.config/quickshell"
SHELL_DIR="${QS_ROOT}/shell"
SHARED_DIR="${SHELL_DIR}/shared"
GREETER_DIR="${QS_ROOT}/greeter"
LINT_INI="${QS_ROOT}/.qmllint.ini"
TOKENS_JS="${SHARED_DIR}/Tokens.js"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Report capture ---------------------------------------------------------

if [[ -z "${QML_LINT_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    report_dir="${REPORT_DIR:-${REPO_ROOT}/docs/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-qml-lint.txt"
        commit="$(git -C "${REPO_ROOT}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'QML lint — Quickshell shell and greeter\n'
            printf 'generated: %s\nscript: common/scripts/qml-lint.sh\ncheckout commit: %s\nkernel: %s\nhost: %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" "$(uname -n)"
            QML_LINT_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
        } 2>&1 | tee "${report_file}"
        status=${PIPESTATUS[0]}
        set -e
        printf '\nReport saved: %s\n' "${report_file}"
        exit "${status}"
    fi
fi

# --- Arguments and prerequisites --------------------------------------------

strict=0
require_qt=0
no_qt=0
staged_only=0

usage() {
    cat <<'EOF'
Usage: bash common/scripts/qml-lint.sh [options]

  --strict       warnings fail too (default: only errors fail)
  --require-qt   a missing qmllint is a failure (verify.sh on the installed system)
  --no-qt        built-in checks only
  --staged       exit 0 early when no QML under common/config/quickshell is staged
  -h, --help     this text

Environment: QMLLINT=<path to qmllint>, NO_REPORT=1, REPORT_DIR=<dir>
EOF
}

for arg in "$@"; do
    case "${arg}" in
        --strict) strict=1 ;;
        --require-qt) require_qt=1 ;;
        --no-qt) no_qt=1 ;;
        --staged) staged_only=1 ;;
        -h|--help) usage; exit 0 ;;
        *) die "unknown argument: ${arg} (try --help)" ;;
    esac
done

[[ -d "${SHELL_DIR}" ]] || die "missing ${SHELL_DIR} — run this from a checkout of the repo"
[[ -d "${GREETER_DIR}" ]] || die "missing ${GREETER_DIR} — run this from a checkout of the repo"
[[ -f "${TOKENS_JS}" ]] || die "missing ${TOKENS_JS} — run this from a checkout of the repo"

if (( staged_only == 1 )); then
    if ! git -C "${REPO_ROOT}" diff --cached --name-only --diff-filter=ACMR \
        -- common/config/quickshell 2>/dev/null | grep -q '\.qml$'; then
        echo "qml-lint: no staged QML under common/config/quickshell — nothing to lint."
        exit 0
    fi
fi

shopt -s nullglob
qml_files=("${SHELL_DIR}"/*.qml "${SHARED_DIR}"/*.qml "${GREETER_DIR}"/*.qml)
shopt -u nullglob
(( ${#qml_files[@]} > 0 )) || die "no QML files found under ${QS_ROOT}"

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

echo "QML lint — Quickshell shell and greeter (${#qml_files[@]} files)"
echo

# --- Built-in checks (no Qt needed) -----------------------------------------

echo "Built-in checks:"

brace_bad=0
for qml in "${qml_files[@]}"; do
    opens="$(tr -cd '{' <"${qml}" | wc -c)"
    closes="$(tr -cd '}' <"${qml}" | wc -c)"
    if [[ "${opens}" != "${closes}" ]]; then
        bad "balanced braces in $(basename "${qml}") ({=${opens} }=${closes})"
        brace_bad=1
    fi
done
if (( brace_bad == 0 )); then
    ok "braces balanced in every QML file"
fi

# D-140: a stray suffix glued after a call (e.g. `Theme.fs(...)r`) is a QML
# syntax error that blackholes the whole shell (Failed to load configuration).
if grep -rnE '\)[a-z]{1,4}([[:space:]]*[];},]|[[:space:]]*$)' \
    "${qml_files[@]}" 2>/dev/null |
    grep -vE '^[^:]+:[0-9]+:[[:space:]]*(//|\*)' >/dev/null; then
    bad "no stray suffix glued to a token (D-140)"
else
    ok "no stray suffix glued to a token (D-140)"
fi

# Every Tokens.<name> used in QML must exist in shared/Tokens.js. Catches
# typo'd token names (Theme.fs(Tokens.fontSizeLargee)) that parse but break
# at runtime with a TypeError.
tokens_defined="$(sed -nE 's/^[[:space:]]*(var|let|const|function)[[:space:]]+([A-Za-z_][A-Za-z0-9_]*).*/\2/p' \
    "${TOKENS_JS}" | sort -u)"
tokens_missing=""
while IFS= read -r ref; do
    [[ -n "${ref}" ]] || continue
    if [[ "${ref}" == "js" ]]; then
        continue
    fi
    if ! grep -qx "${ref}" <<<"${tokens_defined}"; then
        tokens_missing+="Tokens.${ref}"$'\n'
    fi
done < <(grep -rhE 'Tokens\.[A-Za-z_]' "${qml_files[@]}" 2>/dev/null |
    grep -vE '^[[:space:]]*(//|import )' |
    grep -oE 'Tokens\.[A-Za-z_][A-Za-z0-9_]*' |
    sed 's/^Tokens\.//' | sort -u)
if [[ -n "${tokens_missing}" ]]; then
    missing_list="$(printf '%s' "${tokens_missing}" | sed '/^$/d' | paste -sd ' ' -)"
    bad "Tokens.* references exist in shared/Tokens.js (missing: ${missing_list})"
else
    ok "every Tokens.* reference exists in shared/Tokens.js"
fi

# shared/qmldir (D-144): every component under `import "shared"` must be listed,
# otherwise qmllint/qmlls do not see it (Theme is a `pragma Singleton`; without
# the qmldir qmllint reported every Theme.* member as missing).
shared_qml=("${SHARED_DIR}"/*.qml)
if [[ -f "${SHARED_DIR}/qmldir" ]]; then
    qmldir_missing=""
    for qml in "${shared_qml[@]}"; do
        base="$(basename "${qml}")"
        if ! grep -qE "[[:space:]]${base}([[:space:]]|$)" "${SHARED_DIR}/qmldir"; then
            qmldir_missing+="${base} "
        fi
    done
    if [[ -n "${qmldir_missing}" ]]; then
        bad "shared/qmldir lists every shared component (missing: ${qmldir_missing% })"
    else
        ok "shared/qmldir lists every shared component (${#shared_qml[@]} files)"
    fi
else
    bad "shared/qmldir present (D-144)"
fi

# --- qmllint ----------------------------------------------------------------

echo
echo "qmllint:"

find_qmllint() {
    local c resolved ver
    # Qt 6 only (D-144): on Arch, qt5-declarative also installs /usr/bin/qmllint
    # (reports "qmllint 1.0") and it cannot parse the Qt 6 QML used here — the
    # first Dell run picked that binary and failed on `function f(): void`.
    # Explicit QMLLINT= is trusted; every other candidate must report 6.x.
    for c in "${QMLLINT:-}" \
        qmllint6 \
        /usr/lib/qt6/bin/qmllint \
        /usr/lib/x86_64-linux-gnu/qt6/bin/qmllint \
        /usr/lib/aarch64-linux-gnu/qt6/bin/qmllint \
        /opt/homebrew/opt/qt/bin/qmllint \
        qmllint; do
        [[ -n "${c}" ]] || continue
        if command -v "${c}" >/dev/null 2>&1; then
            resolved="$(command -v "${c}")"
        elif [[ -x "${c}" ]]; then
            resolved="${c}"
        else
            continue
        fi
        if [[ -n "${QMLLINT:-}" && "${c}" == "${QMLLINT}" ]]; then
            printf '%s\n' "${resolved}"
            return 0
        fi
        ver="$("${resolved}" --version 2>/dev/null | head -1 || true)"
        if [[ "${ver}" == "qmllint 6."* ]]; then
            printf '%s\n' "${resolved}"
            return 0
        fi
        echo "  skipped ${resolved} (${ver:-version unknown}) — Qt 6 qmllint required" >&2
    done
    return 1
}

qmllint_bin=""
if (( no_qt == 0 )); then
    qmllint_bin="$(find_qmllint || true)"
fi

if (( no_qt == 1 )); then
    note "qmllint skipped (--no-qt)"
elif [[ -z "${qmllint_bin}" ]]; then
    if (( require_qt == 1 )); then
        bad "qmllint found (install qt6-declarative; QMLLINT=<path> overrides)"
    else
        note "qmllint not found (install qt6-declarative; QMLLINT=<path> overrides) — Qt checks skipped"
    fi
else
    echo "  using: ${qmllint_bin} ($("${qmllint_bin}" --version 2>/dev/null | head -1 || echo 'version unknown'))"

    # The Arch quickshell package (0.3.2-1) ships an empty
    # quickshell-hyprland.qmltypes (no `name:` entries), so qmllint cannot
    # resolve `import Quickshell.Hyprland`: every file importing it gets an
    # ImportFailure plus cascading MissingProperty warnings for singletons
    # defined in those files (ShellState.*). Note it instead of hiding it —
    # a fixed package makes the note disappear (D-144).
    hypr_qmltypes="/usr/lib/qt6/qml/Quickshell/Hyprland/quickshell-hyprland.qmltypes"
    if [[ -f "${hypr_qmltypes}" ]] && ! grep -q 'name:' "${hypr_qmltypes}"; then
        note "Quickshell.Hyprland qmltypes are empty in this quickshell package (${hypr_qmltypes}) — ImportFailure/MissingProperty warnings for it are expected"
    fi

    # Stage a copy that mirrors the deployment: the greeter's
    # `import "shared/Tokens.js"` needs shared/ inside the greeter config root
    # (greeter.sh copies shell/shared there at deploy time, D-121).
    stage="$(mktemp -d)"
    trap 'rm -rf "${stage}"' EXIT
    mkdir -p "${stage}/greeter"
    cp -R "${SHELL_DIR}" "${stage}/shell"
    cp -R "${GREETER_DIR}/." "${stage}/greeter/"
    cp -R "${SHARED_DIR}/." "${stage}/greeter/shared/"
    if [[ -f "${LINT_INI}" ]]; then
        cp "${LINT_INI}" "${stage}/.qmllint.ini"
    fi

    shopt -s nullglob
    staged_qml=("${stage}"/shell/*.qml "${stage}"/shell/shared/*.qml "${stage}"/greeter/*.qml)
    shopt -u nullglob

    qt_rc=0
    qt_raw="$("${qmllint_bin}" "${staged_qml[@]}" 2>&1)" || qt_rc=$?
    # Report repo-relative paths instead of the temp staging directory.
    # sed, because bash substitution takes over a minute on output this large.
    qt_out="$(sed "s|${stage}/|common/config/quickshell/.config/quickshell/|g" <<<"${qt_raw}")"

    err_count=0
    warn_count=0
    if [[ -n "${qt_out}" ]]; then
        err_count="$(grep -cE '^(Error|Fatal)[[:space:]]*:' <<<"${qt_out}" || true)"
        warn_count="$(grep -cE '^Warning[[:space:]]*:' <<<"${qt_out}" || true)"
        printf '%s\n' "${qt_out}" | sed 's/^/      /'
    fi

    if grep -qE 'Failed to import Quickshell\. Are|Quickshell.*(not found|could not be found)' \
        <<<"${qt_out}"; then
        note "Quickshell QML types not found (install the quickshell package; expected /usr/lib/qt6/qml/Quickshell) — type checks limited to syntax"
    fi

    if (( err_count > 0 )); then
        bad "qmllint: ${err_count} error(s), ${warn_count} warning(s) in ${#staged_qml[@]} files"
    elif (( qt_rc != 0 && warn_count == 0 )); then
        bad "qmllint exited ${qt_rc} with no parsed diagnostic — see the output above"
    elif (( warn_count > 0 )); then
        if (( strict == 1 )); then
            bad "qmllint: ${warn_count} warning(s) (--strict), 0 errors in ${#staged_qml[@]} files"
        else
            ok "qmllint: no errors in ${#staged_qml[@]} files"
            note "qmllint: ${warn_count} warning(s) — reported above; --strict fails on them, .qmllint.ini tunes categories"
        fi
    else
        ok "qmllint: clean in ${#staged_qml[@]} files"
    fi
fi

# --- Summary ----------------------------------------------------------------

echo
if (( fail == 0 )); then
    echo "Done: ${pass} checks passed, 0 failed."
    exit 0
fi
echo "Done: ${pass} checks passed, ${fail} failed."
exit 1
