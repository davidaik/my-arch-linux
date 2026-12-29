#!/usr/bin/env bash
# ocr.sh — screen-region OCR and translation (OCR-1…3, Phase 7, D-132).
#
# Usage (run through bash — scripts are non-executable, D-13):
#   bash ocr.sh              select a region, OCR it, copy the text to the
#                            clipboard (Super+Shift+X)
#   bash ocr.sh translate    select a region, OCR it, translate it to the
#                            configured target language and show the result in
#                            the shell's translation overlay (Super+Shift+T)
#
# Target language: ~/.config/quickshell-state/settings.json "ocrTargetLang"
# (default "en"). Feedback: notify-send replaces a "Reading text…" notice with
# the result or an inline-style error notification. The selection is done with
# slurp on a layer surface, so the underlying window is not disturbed
# (OCR-3). Translated text is written to
# ~/.config/quickshell-state/translation.json for the shell overlay.

set -euo pipefail

mode="${1:-copy}"
STATE_DIR="${QUICKSHELL_STATE_DIR:-$HOME/.config/quickshell-state}"
SETTINGS="${STATE_DIR}/settings.json"
TRANSLATION_JSON="${STATE_DIR}/translation.json"
mkdir -p "${STATE_DIR}"

notify_id=""
notify() { # $1 = summary, $2 = body, $3 = optional icon
    if ! command -v notify-send >/dev/null 2>&1; then
        return 0
    fi
    local args=(-a "OCR")
    if [[ -n "${notify_id}" ]]; then
        args+=(-r "${notify_id}")
    fi
    if [[ -n "${3:-}" ]]; then
        args+=(-i "$3")
    fi
    notify-send "${args[@]}" "$1" "$2" >/dev/null 2>&1 || true
}

fail() {
    notify "OCR failed" "$1" "dialog-error"
    exit 1
}

for tool in grim slurp tesseract; do
    command -v "${tool}" >/dev/null 2>&1 || fail "${tool} is not installed (run: bash common/scripts/control-center.sh)"
done
if [[ "${mode}" == "translate" ]]; then
    command -v trans >/dev/null 2>&1 || fail "translate-shell (trans) is not installed"
fi

# Keep the notification id so the progress notice becomes the result.
if command -v notify-send >/dev/null 2>&1; then
    notify_id="$(notify-send -a "OCR" -p "OCR" "Reading text…" 2>/dev/null || true)"
fi

geom="$(slurp 2>/dev/null || true)"
if [[ -z "${geom}" ]]; then
    # Selection cancelled — withdraw the progress notice quietly.
    notify "OCR cancelled" "No region selected" "dialog-information"
    exit 0
fi

tmp="$(mktemp --suffix=.png)"
trap 'rm -f "${tmp}"' EXIT
if ! grim -g "${geom}" "${tmp}" 2>/dev/null; then
    fail "Could not capture the selected region"
fi

if ! text="$(tesseract "${tmp}" stdout -l eng 2>/dev/null | sed -e 's/[[:space:]]*$//')"; then
    fail "tesseract could not read the image"
fi
# Trim blank lines and leading/trailing whitespace.
text="$(printf '%s\n' "${text}" | sed -e '/^$/d' -e 's/^[[:space:]]*//')"
if [[ -z "${text}" ]]; then
    notify "OCR" "No text found in the selected region" "dialog-information"
    exit 0
fi

first_line() {
    printf '%s' "$1" | head -n 1 | cut -c1-90
}

if [[ "${mode}" == "translate" ]]; then
    lang="en"
    if [[ -f "${SETTINGS}" ]] && command -v jq >/dev/null 2>&1; then
        v="$(jq -r '.ocrTargetLang // empty' "${SETTINGS}" 2>/dev/null || true)"
        [[ -n "${v}" ]] && lang="${v}"
    fi
    if ! translated="$(printf '%s' "${text}" | trans -brief -no-ansi -no-autocorrect -t "${lang}" 2>/dev/null)"; then
        fail "Translation failed — translate-shell returned an error (network?)"
    fi
    translated="$(printf '%s' "${translated}" | sed -e '/^$/d' -e 's/^[[:space:]]*//')"
    if [[ -z "${translated}" ]]; then
        fail "Translation returned no result — check the network connection"
    fi
    if command -v jq >/dev/null 2>&1; then
        # Written in place so the shell's FileView watcher fires (ShellState).
        jq -n --arg text "${translated}" --arg target "${lang}" --arg source "${text}" \
            '{text: $text, target: $target, source: $source}' \
            >"${TRANSLATION_JSON}.tmp" &&
            cat "${TRANSLATION_JSON}.tmp" >"${TRANSLATION_JSON}" &&
            rm -f "${TRANSLATION_JSON}.tmp"
    fi
    notify "Translation → ${lang}" "$(first_line "${translated}")" "dialog-information"
    if command -v qs >/dev/null 2>&1; then
        qs -c shell ipc call shell open translation >/dev/null 2>&1 || true
    fi
else
    if command -v wl-copy >/dev/null 2>&1; then
        printf '%s' "${text}" | wl-copy
        notify "OCR — copied to clipboard" "$(first_line "${text}")" "edit-copy"
    else
        fail "wl-copy is not available to copy the text"
    fi
fi
