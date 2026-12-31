#!/usr/bin/env bash
# show-installed-ollama-models.sh — list local Ollama models as a JSON array
# for the shell's AI model picker (dots-hyprland
# scripts/ai/show-installed-ollama-models.sh, D-215).
#
# Stored non-executable and run via bash (D-13). Prints `[]` when Ollama is not
# installed or has no models, so the AI service can parse the output safely.

if ! command -v ollama >/dev/null 2>&1; then
    echo "[]"
    exit 0
fi

model_names="$(ollama list 2>/dev/null | tail -n +2 | awk '{print $1}')"

json_array="["
for name in $model_names; do
    json_array+="\"$name\","
done
json_array="${json_array%,}]"
echo "$json_array"
