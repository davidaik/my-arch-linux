#!/usr/bin/env bash
# audio-checks.sh — Phase 2: audio diagnosis (Dell Latitude 5300, HW-DELL5300-4)
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash hardware/dell-latitude-5300/scripts/audio-checks.sh
#
# Diagnosis for HW-DELL5300-4 (D-61, kernel-default HDA + Realtek ALC3254) when
# the audio check in manual-checks.sh fails. It does the work a person would
# otherwise do by hand:
#   - sound cards, playback/capture devices and the ALC3254 codec state
#   - the simple mixer controls and their mute/volume state
#   - applies sane mixer settings (unmute Master/Speaker/Headphone, unmute the
#     capture controls, disable Auto-Mute)
#   - lists processes holding /dev/snd/* and the kernel snd/hda messages
#   - speaker tone test, with an optional mixer reset (alsactl init) and retest
#   - microphone capture with a measured signal peak (silence is a FAIL) and
#     playback
#
# Interactive: asks only to confirm what a person can hear, and to reset the
# mixer. Needs sudo (prompted once, for fuser, journalctl and alsactl). Safe to
# re-run.
#
# Output is also saved to docs/hardware/dell-latitude-5300/reports/<date>-audio-checks.txt
# in the checkout, so the run can be committed and reviewed. NO_REPORT=1 skips
# this; REPORT_DIR overrides the directory.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEVICE_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

# --- Prerequisites ----------------------------------------------------------

[[ -d /run/archiso ]] && die "running on the live Arch ISO — install first with: bash install.sh (see docs/install.md)"
[[ -f /etc/arch-release ]] ||
    die "not an installed Arch system — run this on the machine after Phase 1 (see docs/install.md)"
[[ -t 0 ]] ||
    die "audio-checks.sh is interactive — run it in a terminal (stdin is not a TTY)"

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE2_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    repo_root="$(cd "${DEVICE_DIR}/../.." && pwd)"
    report_dir="${REPORT_DIR:-${repo_root}/docs/hardware/dell-latitude-5300/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-audio-checks.txt"
        commit="$(git -C "${repo_root}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 2 — audio diagnosis (Dell Latitude 5300)\n'
            printf 'generated: %s\nscript: hardware/dell-latitude-5300/scripts/audio-checks.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
                "$(date -Iseconds)" "${commit}" "$(uname -r)" \
                "$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null || echo '?')" \
                "$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo '?')"
            PHASE2_REPORTING=1 bash "${BASH_SOURCE[0]}" "$@"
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
skip=0

section() {
    printf '\n=== %s ===\n' "$*"
}

ok() {
    printf '  [PASS] %s\n' "$*"
    pass=$((pass + 1))
}

bad() {
    printf '  [FAIL] %s\n' "$*"
    fail=$((fail + 1))
}

skipped() {
    printf '  [SKIP] %s\n' "$*"
    skip=$((skip + 1))
}

note() {
    printf '  [NOTE] %s\n' "$*"
}

ask_yn() { # $1 = question; default no; returns 0 yes, 1 no/EOF
    local ans
    while true; do
        printf '%s [y/N]: ' "$1"
        if ! read -r ans; then
            printf '\n'
            return 1
        fi
        case "${ans,,}" in
            y|yes) return 0 ;;
            n|no|"") return 1 ;;
            *) printf '  please answer y or n\n' ;;
        esac
    done
}

ask_result() { # $1 = description of what the user observed
    local ans
    while true; do
        printf '  Result for "%s" — [p]ass / [f]ail / [s]kip (default skip): ' "$1"
        if ! read -r ans; then
            printf '\n'
            skipped "$1"
            return 0
        fi
        case "${ans,,}" in
            p|pass) ok "$1"; return 0 ;;
            f|fail) bad "$1"; return 0 ;;
            s|skip|"") skipped "$1"; return 0 ;;
            *) printf '  please answer p, f or s\n' ;;
        esac
    done
}

ensure_sudo() {
    sudo -v || die "sudo is required for the audio diagnosis"
}

# --- Context helpers --------------------------------------------------------

find_alc_card() { # card number whose codec is ALC3254
    local c
    for c in /proc/asound/card*; do
        [[ -d "${c}" ]] || continue
        if grep -qs 'ALC3254' "${c}"/codec* 2>/dev/null; then
            printf '%s' "${c##*card}"
            return 0
        fi
    done
    return 1
}

first_card() {
    local c
    for c in /proc/asound/card*; do
        [[ -d "${c}" ]] || continue
        printf '%s' "${c##*card}"
        return 0
    done
    return 1
}

# --- Prerequisites: tools and card ------------------------------------------

echo "Phase 2 — audio diagnosis (Dell Latitude 5300)"
echo

if ! command -v amixer >/dev/null 2>&1 || ! command -v aplay >/dev/null 2>&1 ||
    ! command -v arecord >/dev/null 2>&1 || ! command -v speaker-test >/dev/null 2>&1; then
    echo "alsa-utils (aplay, amixer, arecord, speaker-test) is missing."
    if ask_yn "Install alsa-utils now?"; then
        sudo pacman -S --needed alsa-utils || die "could not install alsa-utils"
    else
        die "alsa-utils is required for the audio diagnosis"
    fi
fi

echo "Some checks need root (fuser, journalctl, alsactl). Enter your password once:"
ensure_sudo
echo

card="$(find_alc_card || first_card || true)"
[[ -n "${card}" ]] || die "no sound card found under /proc/asound"
pcm="plughw:${card},0"

# --- Cards, devices and codec -----------------------------------------------

section "Sound cards, devices and codec"

if grep -qs 'ALC3254' /proc/asound/card"${card}"/codec* 2>/dev/null; then
    ok "audio codec Realtek ALC3254 on card ${card} (D-61)"
else
    bad "audio codec Realtek ALC3254 on card ${card} (D-61)"
fi

echo "  Cards:"
cat /proc/asound/cards 2>/dev/null | sed 's/^/    /' || true
echo "  Playback devices:"
aplay -l 2>/dev/null | sed 's/^/    /' || true
echo "  Capture devices:"
arecord -l 2>/dev/null | sed 's/^/    /' || true
echo "  Using card ${card}, PCM ${pcm}"

codec_file=""
for f in /proc/asound/card"${card}"/codec*; do
    [[ -f "${f}" ]] || continue
    if grep -qs 'ALC3254' "${f}"; then
        codec_file="${f}"
        break
    fi
done
if [[ -n "${codec_file}" ]]; then
    echo "  Codec pins/jacks (${codec_file}):"
    grep -E '^Codec:|Speaker|Pin-ctls|Jack' "${codec_file}" 2>/dev/null | head -n 40 | sed 's/^/    /' || true
else
    note "could not read the ALC3254 codec file under /proc/asound/card${card}/"
fi

# --- Mixer state ------------------------------------------------------------

section "Mixer controls — current state"

controls="$(amixer -c "${card}" scontrols 2>/dev/null |
    sed -n "s/.*Simple mixer control '\([^']*\)'.*/\1/p" || true)"

show_control() { # name
    local name="$1"
    if amixer -c "${card}" sget "${name}" >/dev/null 2>&1; then
        echo "  -- ${name}"
        amixer -c "${card}" sget "${name}" 2>/dev/null | sed 's/^/     /'
    fi
}

if [[ -n "${controls}" ]]; then
    echo "  Simple mixer controls:"
    printf '%s\n' "${controls}" | sed 's/^/    /'
else
    note "no simple mixer controls reported by amixer"
fi

for c in Master Speaker Headphone "Auto-Mute Mode" Capture "Internal Mic" "Internal Mic Boost" Mic "Mic Boost"; do
    show_control "${c}"
done

# --- Apply sane mixer settings ----------------------------------------------

section "Apply sane mixer settings"

set_mixer() { # name args...
    local name="$1"
    shift
    if amixer -c "${card}" sget "${name}" >/dev/null 2>&1; then
        if amixer -c "${card}" sset "${name}" "$@" >/dev/null 2>&1; then
            printf '  [SET] %s → %s\n' "${name}" "$*"
        else
            printf '  [SKIP] %s has no control for "%s"\n' "${name}" "$*"
        fi
    fi
}

apply_sane_mixer() {
    set_mixer Master 100% unmute
    set_mixer Speaker 100% unmute
    set_mixer Headphone 100% unmute
    set_mixer "Auto-Mute Mode" Disabled
    set_mixer Capture cap 100%
    set_mixer "Internal Mic" cap 100%
    set_mixer "Internal Mic Boost" 30%
    set_mixer Mic cap 100%
    set_mixer "Mic Boost" 30%
}

apply_sane_mixer

muted_controls=""
while IFS= read -r c; do
    [[ -n "${c}" ]] || continue
    if amixer -c "${card}" sget "${c}" 2>/dev/null | grep -q '\[off\]'; then
        muted_controls+="${c}; "
    fi
done <<<"${controls}"

if [[ -z "${muted_controls}" ]]; then
    ok "no mixer control is muted"
else
    note "controls still muted: ${muted_controls}"
fi

# --- Device holders and kernel messages -------------------------------------

section "Device holders and kernel messages"

if command -v fuser >/dev/null 2>&1; then
    holders="$(sudo fuser -v /dev/snd/* 2>&1 || true)"
    if [[ -n "${holders}" ]]; then
        echo "  Processes using /dev/snd:"
        printf '%s\n' "${holders}" | sed 's/^/    /'
        note "a process holds the sound device — stop it and re-test (PipeWire appears in Phase 3)"
    else
        echo "  No process holds /dev/snd/*."
    fi
else
    note "fuser not installed (psmisc) — cannot list /dev/snd holders"
fi

echo "  Recent kernel snd/hda messages:"
sudo journalctl -b -k --no-pager 2>/dev/null | grep -iE 'snd|hda|audio' | tail -n 20 | sed 's/^/    /' || true

# --- Speaker playback -------------------------------------------------------

section "Speaker playback"

play_tone() {
    echo "  Playing a 1-second 440 Hz tone on ${pcm}..."
    timeout 8s speaker-test -D "${pcm}" -c 2 -t sine -f 440 -l 1 >/dev/null 2>&1 || true
}

if ask_yn "Run the speaker test (short sine tone)?"; then
    play_tone
    ask_result "Speaker tone audible from the laptop speakers"
    if ask_yn "Reset the mixer to card defaults (sudo alsactl init ${card}), reapply the sane settings and retest?"; then
        sudo alsactl init "${card}" >/dev/null 2>&1 || note "alsactl init failed"
        apply_sane_mixer
        play_tone
        ask_result "Speaker tone audible after mixer reset"
    fi
else
    skipped "Speaker playback"
fi

# --- Microphone capture -----------------------------------------------------

section "Microphone capture"

echo "  If capture stays silent, the microphone may be disabled in the BIOS"
echo "  (Dell BIOS → Audio/microphone setting) — check it before digging further."

if ask_yn "Record 5 seconds from the microphone and measure the signal?"; then
    mic_raw="$(mktemp)"
    echo "  Recording 5 seconds — speak into the microphone..."
    if timeout 12s arecord -D "${pcm}" -f cd -d 5 -t raw "${mic_raw}" >/dev/null 2>&1; then
        peak="$(od -An -v -td2 "${mic_raw}" 2>/dev/null |
            awk '{ for (i = 1; i <= NF; i++) { v = $i; if (v < 0) v = -v; if (v > m) m = v } } END { printf "%d", m + 0 }')"
        dbfs="$(awk -v p="${peak}" 'BEGIN { if (p <= 0) print "-inf"; else printf "%.1f", 20 * log(p / 32768) / log(10) }')"
        echo "  Captured peak: ${peak} (${dbfs} dBFS)"
        if [[ "${peak}" -ge 100 ]]; then
            ok "microphone captured a signal (peak ${peak}, ${dbfs} dBFS)"
        elif [[ "${peak}" -eq 0 ]]; then
            bad "microphone captured a signal (silence — peak 0; check the BIOS microphone setting and the Capture/Internal Mic mixer controls)"
        else
            bad "microphone captured a signal (very low — peak ${peak}, ${dbfs} dBFS)"
        fi
        echo "  Playing the recording back through ${pcm}..."
        timeout 12s aplay -D "${pcm}" -f cd -t raw "${mic_raw}" >/dev/null 2>&1 || true
        ask_result "Recorded voice clearly audible on playback (use headphones if the speakers are silent)"
    else
        bad "microphone capture (arecord failed — check the capture device and mixer)"
    fi
    rm -f "${mic_raw}"
else
    skipped "Microphone capture"
fi

# --- Summary ----------------------------------------------------------------

echo
echo "=== Summary ==="
echo "  passed: ${pass}, failed: ${fail}, skipped: ${skip}"
echo

if [[ "${fail}" -eq 0 ]]; then
    echo "Audio diagnosis: no failures reported."
    if [[ "${skip}" -gt 0 ]]; then
        echo "  ${skip} check(s) were skipped — complete them before closing Phase 2."
    fi
    exit 0
fi
echo "Audio diagnosis: ${fail} failure(s) — Phase 2 audio (HW-DELL5300-4) is not complete yet."
exit 1
