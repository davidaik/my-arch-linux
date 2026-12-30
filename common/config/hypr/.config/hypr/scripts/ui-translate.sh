#!/usr/bin/env bash
# ui-translate.sh — generate a Quickshell interface translation with Gemini
# (SETTINGS-2, D-196; dots-hyprland GeneralConfig "Generate translation with
# Gemini").
#
# Usage (run through bash — scripts are non-executable, D-13):
#   bash ui-translate.sh <locale>     e.g. de_DE, fr_FR, zh_CN
#
# Reads every `Translation.tr("…")` key in the stowed shell QML plus the
# bundled en_US.json, asks Gemini to translate them and writes
# ~/.config/quickshell-state/translations/<locale>.json, which the shell's
# Translation singleton picks up as the generated locale file.
#
# API key: GEMINI_API_KEY in the environment, or the single-line file
# ~/.config/quickshell-state/gemini-key (keep it chmod 600). The key never
# enters the repo or the shell config.

set -euo pipefail

locale="${1:-}"
STATE_DIR="${QUICKSHELL_STATE_DIR:-$HOME/.config/quickshell-state}"
SHELL_DIR="${QUICKSHELL_SHELL_DIR:-$HOME/.config/quickshell/shell}"
OUT_DIR="${STATE_DIR}/translations"
KEY_FILE="${STATE_DIR}/gemini-key"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

[[ -n "${locale}" ]] || die "usage: bash ui-translate.sh <locale> (e.g. de_DE)"
[[ "${locale}" =~ ^[A-Za-z]{2,3}(_[A-Za-z0-9]{2,8})?$ ]] ||
    die "invalid locale '${locale}' — use a code like de_DE or fr_FR"

for tool in jq curl; do
    command -v "${tool}" >/dev/null 2>&1 || die "${tool} is not installed"
done
[[ -d "${SHELL_DIR}" ]] || die "shell config not found at ${SHELL_DIR}"

api_key="${GEMINI_API_KEY:-}"
if [[ -z "${api_key}" && -f "${KEY_FILE}" ]]; then
    api_key="$(tr -d '[:space:]' <"${KEY_FILE}")"
fi
[[ -n "${api_key}" ]] ||
    die "no Gemini API key — set GEMINI_API_KEY or write it to ${KEY_FILE} (chmod 600)"

mkdir -p "${OUT_DIR}"

# Collect the source strings: bundled en_US.json keys plus every literal
# Translation.tr("…") key in the shell QML (quoted string escapes handled by
# jq in the object build below).
keys_file="$(mktemp)"
trap 'rm -f "${keys_file}" "${keys_file}.json" "${keys_file}.resp" "${keys_file}.out" "${keys_file}.req"' EXIT

{
    if [[ -f "${SHELL_DIR}/translations/en_US.json" ]]; then
        jq -r 'keys[]' "${SHELL_DIR}/translations/en_US.json"
    fi
    grep -rhoE 'Translation\.tr\("[^"]+"\)' "${SHELL_DIR}" --include='*.qml' 2>/dev/null |
        sed -E 's/^Translation\.tr\("(.*)"\)$/\1/' || true
} | awk '!seen[$0]++ && length($0) > 0' >"${keys_file}"

[[ -s "${keys_file}" ]] || die "no translatable strings found in ${SHELL_DIR}"

# Source object: every key maps to itself in English.
jq -Rn '[inputs] | map({(.): .}) | add // {}' <"${keys_file}" >"${keys_file}.json"

prompt="Translate the values of this JSON object from English (en_US) to the locale ${locale}. Keep every key byte-for-byte identical and return ONLY a valid JSON object with the same keys and translated string values (no markdown fences, no commentary). Preserve product names such as my-arch-linux and placeholders like %1. JSON:
$(cat "${keys_file}.json")"

jq -n --arg prompt "${prompt}" '{
    contents: [{ parts: [{ text: $prompt }] }],
    generationConfig: { temperature: 0.1, responseMimeType: "application/json" }
}' >"${keys_file}.req"

http_code="$(curl -sS --max-time 120 -o "${keys_file}.resp" -w '%{http_code}' \
    -H 'Content-Type: application/json' \
    -X POST \
    "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${api_key}" \
    --data-binary @"${keys_file}.req" || true)"

if [[ "${http_code}" != "200" ]]; then
    detail="$(jq -r '.error.message // empty' "${keys_file}.resp" 2>/dev/null || true)"
    die "Gemini request failed (HTTP ${http_code})${detail:+: ${detail}}"
fi

jq -r '.candidates[0].content.parts[0].text // empty' "${keys_file}.resp" |
    sed -E 's/^```(json)?[[:space:]]*//; s/```[[:space:]]*$//' >"${keys_file}.out"
[[ -s "${keys_file}.out" ]] || die "Gemini returned no text"
jq -e 'type == "object"' "${keys_file}.out" >/dev/null 2>&1 ||
    die "Gemini response was not a JSON object"

# Keep only known keys with string values so a bad response cannot poison the
# overlay, and write into the state directory (never into the repo checkout).
jq -n --slurpfile src "${keys_file}.json" --slurpfile gen "${keys_file}.out" '
    ($src[0]) as $s | ($gen[0]) as $g |
    reduce ($s | keys[]) as $k ({};
        if ($g[$k] | type) == "string" and ($g[$k] | length) > 0
        then .[$k] = $g[$k] else .[$k] = $s[$k] end)
' >"${OUT_DIR}/${locale}.json.tmp" && mv "${OUT_DIR}/${locale}.json.tmp" "${OUT_DIR}/${locale}.json"

count="$(jq 'length' "${OUT_DIR}/${locale}.json")"
printf 'Translation %s generated: %s (%s strings)\n' "${locale}" "${OUT_DIR}/${locale}.json" "${count}"
