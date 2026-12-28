#!/usr/bin/env bash
# manual-checks.sh — Phase 2: interactive manual hardware checks (Dell Latitude 5300)
#
# Run on the installed Arch system as your normal user, from a checkout of the repo:
#   bash hardware/dell-latitude-5300/scripts/manual-checks.sh
#
# Walks through the checks that cannot be fully automated by verify-hardware.sh:
# optional GPU runtime check (vainfo/vulkaninfo), audio (speakers, headphones,
# microphone), suspend/resume on s2idle, Fn volume/mic-mute/brightness keys,
# brightness control, external monitor hotplug, touchscreen/touchpad input and
# the battery replacement re-check (D-64).
#
# Interactive: it runs the commands, asks for what only a person can observe,
# and offers to skip any check. Needs sudo (prompted once, for suspend,
# brightness, input capture and journal reading). Safe to re-run.
#
# Output is also saved to docs/hardware/dell-latitude-5300/reports/<date>-manual-checks.txt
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
    die "manual-checks.sh is interactive — run it in a terminal (stdin is not a TTY)"

# --- Report capture ---------------------------------------------------------

if [[ -z "${PHASE2_REPORTING:-}" && -z "${NO_REPORT:-}" ]]; then
    repo_root="$(cd "${DEVICE_DIR}/../.." && pwd)"
    report_dir="${REPORT_DIR:-${repo_root}/docs/hardware/dell-latitude-5300/reports}"
    if mkdir -p "${report_dir}" 2>/dev/null; then
        report_file="${report_dir}/$(date +%F)-manual-checks.txt"
        commit="$(git -C "${repo_root}" rev-parse --short HEAD 2>/dev/null || echo unknown)"
        set +e
        {
            printf 'Phase 2 — manual checks (Dell Latitude 5300)\n'
            printf 'generated: %s\nscript: hardware/dell-latitude-5300/scripts/manual-checks.sh\ncheckout commit: %s\nkernel: %s\nmachine: %s %s\n\n' \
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

ask_note() { # $1 = prompt; prints only the answer (prompt goes to stderr)
    local ans
    printf '  %s: ' "$1" >&2
    if ! read -r ans; then
        printf '\n' >&2
        return 0
    fi
    printf '%s' "${ans}"
}

ensure_sudo() {
    sudo -v || die "sudo is required for the manual checks"
}

press_enter() {
    printf '  %s\n' "$1"
    printf '  Press Enter to continue... '
    read -r _ || true
    printf '\n'
}

list_connected_outputs() {
    local status name
    for status in /sys/class/drm/card*-*/status; do
        [[ -f "${status}" ]] || continue
        if [[ "$(cat "${status}" 2>/dev/null || true)" == "connected" ]]; then
            name="$(basename "$(dirname "${status}")")"
            printf '%s\n' "${name#card*-}"
        fi
    done | sort -u
}

list_outputs() {
    local status
    for status in /sys/class/drm/card*-*/status; do
        [[ -f "${status}" ]] || continue
        printf '    %-14s %s\n' "$(basename "$(dirname "${status}")")" "$(cat "${status}" 2>/dev/null || true)"
    done
}

pcm_addr() {
    local line card dev
    line="$(aplay -l 2>/dev/null | sed -n 's/^card \([0-9][0-9]*\).*device \([0-9][0-9]*\).*/\1 \2/p' | head -n 1 || true)"
    if [[ -n "${line}" ]]; then
        read -r card dev <<<"${line}"
        printf 'plughw:%s,%s\n' "${card}" "${dev}"
    else
        printf 'default\n'
    fi
}

battery_line() {
    local p full design health
    for p in /sys/class/power_supply/BAT*; do
        [[ -d "${p}" ]] || continue
        full="$(cat "${p}/charge_full" 2>/dev/null || true)"
        design="$(cat "${p}/charge_full_design" 2>/dev/null || true)"
        if [[ -n "${full}" && -n "${design}" && "${design}" -gt 0 ]]; then
            health="$(awk -v f="${full}" -v d="${design}" 'BEGIN { printf "%.0f%%", (f / d) * 100 }')"
            printf '%s health %s (%s / %s), end threshold %s' \
                "$(basename "${p}")" "${health}" "${full}" "${design}" \
                "$(cat "${p}/charge_control_end_threshold" 2>/dev/null || echo 'n/a')"
            return 0
        fi
    done
    printf 'no battery found'
}

echo "Phase 2 — interactive manual checks (Dell Latitude 5300)"
echo
echo "This script runs the checks that verify-hardware.sh cannot automate."
echo "You can skip any step (answer n to a question, or s at a result prompt)."
echo

# --- Sudo and optional verification tools -----------------------------------

echo "Some checks need root (suspend, brightness, input capture, journal)."
echo "Enter your password once when prompted:"
ensure_sudo
echo

tools=(libva-utils vulkan-tools alsa-utils evtest libinput-tools)
missing_tools=()
if command -v pacman >/dev/null 2>&1; then
    for t in "${tools[@]}"; do
        pacman -T "${t}" >/dev/null 2>&1 || missing_tools+=("${t}")
    done
    if (( ${#missing_tools[@]} > 0 )); then
        echo "Optional verification tools missing: ${missing_tools[*]}"
        if ask_yn "Install them now (one-off checks, not runtime dependencies)?"; then
            sudo pacman -S --needed "${missing_tools[@]}" || note "tool install failed — some checks will be skipped"
        else
            note "tools not installed — some checks will be skipped"
        fi
    fi
else
    note "pacman not found — optional checks may be limited"
fi

# --- GPU runtime check (HW-DELL5300-1; D-60) --------------------------------

section "GPU runtime check (VA-API / Vulkan)"

if command -v vainfo >/dev/null 2>&1; then
    vainfo_out="$(vainfo 2>&1 || true)"
    printf '%s\n' "${vainfo_out}" | grep -iE 'driver version|Driver version|iHD|i965|va_open' | sed 's/^/    /' || true
    if grep -qi 'iHD' <<<"${vainfo_out}"; then
        ok "VA-API iHD driver present (vainfo)"
    else
        bad "VA-API iHD driver present (vainfo)"
    fi
else
    skipped "VA-API check (vainfo not installed — libva-utils)"
fi

if command -v vulkaninfo >/dev/null 2>&1; then
    vulkan_out="$(vulkaninfo --summary 2>&1 || true)"
    printf '%s\n' "${vulkan_out}" | grep -iE 'deviceName|driverName|apiVersion' | head -n 8 | sed 's/^/    /' || true
    if grep -qi 'Intel' <<<"${vulkan_out}"; then
        ok "Vulkan Intel device present (vulkaninfo)"
    else
        bad "Vulkan Intel device present (vulkaninfo)"
    fi
else
    skipped "Vulkan check (vulkaninfo not installed — vulkan-tools)"
fi

# --- Audio (HW-DELL5300-4; D-61) --------------------------------------------

audio_fail_before=${fail}

section "Audio — speakers, headphones, microphone"

if command -v aplay >/dev/null 2>&1; then
    echo "Cards:"
    cat /proc/asound/cards 2>/dev/null | sed 's/^/    /' || true
    echo "Playback devices:"
    aplay -l 2>/dev/null | sed 's/^/    /' || true
    pcm="$(pcm_addr)"
    echo "  Using PCM device: ${pcm}"

    if ask_yn "Run the speaker test (short sine tone)?"; then
        echo "  Playing a 1-second tone..."
        timeout 8s speaker-test -D "${pcm}" -c 2 -t sine -f 440 -l 1 >/dev/null 2>&1 || true
        ask_result "Speaker tone audible from the laptop speakers"
    else
        skipped "Speaker playback"
    fi

    if ask_yn "Plug in headphones and run the tone on the headphone jack?"; then
        press_enter "Plug in the headphones, then press Enter to play the tone..."
        timeout 8s speaker-test -D "${pcm}" -c 2 -t sine -f 440 -l 1 >/dev/null 2>&1 || true
        ask_result "Speaker tone moved to the headphones (speakers muted)"
        press_enter "Unplug the headphones and press Enter..."
    else
        skipped "Headphone jack playback"
    fi

    if ask_yn "Record 5 seconds from the microphone and play it back?"; then
        mic_file="$(mktemp --suffix=.wav)"
        echo "  Recording 5 seconds — speak into the microphone..."
        if timeout 10s arecord -D "${pcm}" -f cd -d 5 "${mic_file}" >/dev/null 2>&1; then
            echo "  Playing the recording back..."
            timeout 10s aplay -D "${pcm}" "${mic_file}" >/dev/null 2>&1 || true
            ask_result "Microphone recording played back clearly"
        else
            bad "Microphone capture (arecord failed — check alsamixer capture controls)"
        fi
        rm -f "${mic_file}"
    else
        skipped "Microphone recording"
    fi
else
    skipped "Audio checks (alsa-utils not installed)"
fi

if [[ "${fail}" -gt "${audio_fail_before}" ]]; then
    note "audio failed — run the audio diagnosis: bash hardware/dell-latitude-5300/scripts/audio-checks.sh"
fi

# --- Suspend / resume (HW-DELL5300-5; D-63) ---------------------------------

section "Suspend / resume (s2idle)"

mem_sleep="$(cat /sys/power/mem_sleep 2>/dev/null || true)"
echo "  /sys/power/mem_sleep: ${mem_sleep}"
if grep -q 's2idle' <<<"${mem_sleep}"; then
    ok "s2idle suspend mode available"
else
    bad "s2idle suspend mode available"
fi

if ask_yn "Run a suspend/resume test now? (the machine will suspend)"; then
    before="$(cat /sys/power/suspend_stats/success 2>/dev/null || echo 0)"
    press_enter "Ready to suspend — make sure you can wake it (lid, keyboard or power button)..."
    ensure_sudo
    echo "  Suspending now..."
    sudo systemctl suspend || true
    echo "  Resumed. Waiting for you to confirm..."
    press_enter "Wake the machine if it is still asleep, then press Enter here"
    after="$(cat /sys/power/suspend_stats/success 2>/dev/null || echo 0)"
    echo "  Suspend successes: before=${before} after=${after}"
    if [[ "${after}" -gt "${before}" ]]; then
        ok "system resumed from s2idle (suspend_stats incremented)"
    else
        note "suspend_stats did not increment (may be unavailable on this kernel)"
    fi
    echo "  Recent suspend/resume kernel messages:"
    ensure_sudo
    sudo journalctl -b -k --no-pager 2>/dev/null | grep -iE 'PM: suspend|PM: resume' | tail -n 8 | sed 's/^/    /' || true
    wake_source="$(ask_note "Which wake source worked (lid / keyboard / power button)")"
    ask_result "Suspend/resume works (wake source: ${wake_source:-not recorded})"
else
    skipped "Suspend/resume test"
fi

if ! grep -qw deep <<<"${mem_sleep}"; then
    skipped "deep (S3) fallback test (deep not listed in /sys/power/mem_sleep)"
elif ask_yn "Test the deep (S3) fallback? (writes /sys/power/mem_sleep temporarily)"; then
    ensure_sudo
    echo deep | sudo tee /sys/power/mem_sleep >/dev/null
    echo "  /sys/power/mem_sleep now: $(cat /sys/power/mem_sleep)"
    press_enter "Ready to suspend with deep — press Enter to suspend..."
    sudo systemctl suspend || true
    press_enter "Wake the machine if still asleep, then press Enter here"
    ask_result "Resume works from deep (S3)"
    echo s2idle | sudo tee /sys/power/mem_sleep >/dev/null
    note "restored mem_sleep to s2idle"
else
    skipped "deep (S3) fallback test"
fi

# --- Fn keys and brightness (HW-DELL5300-6) ---------------------------------

section "Fn keys — volume, microphone mute, brightness"

if command -v libinput >/dev/null 2>&1; then
    if ask_yn "Capture Fn key events for 25 seconds? (press the six keys)"; then
        keylog="$(mktemp)"
        ensure_sudo
        echo "  Press volume down/up/mute, mic mute, brightness down/up now."
        echo "  Recording for 25 seconds — wait for it to finish..."
        set +e
        timeout 25s sudo libinput debug-events --show-keycodes >"${keylog}" 2>&1
        set -e
        grep -iE 'KEY_(VOLUMEDOWN|VOLUMEUP|MUTE|MICMUTE|BRIGHTNESSDOWN|BRIGHTNESSUP)' "${keylog}" | sed 's/^/    /' || true
        missing_keys=()
        for key in KEY_VOLUMEDOWN KEY_VOLUMEUP KEY_MUTE KEY_MICMUTE KEY_BRIGHTNESSDOWN KEY_BRIGHTNESSUP; do
            if ! grep -qi "${key}" "${keylog}"; then
                missing_keys+=("${key}")
            fi
        done
        rm -f "${keylog}"
        if (( ${#missing_keys[@]} == 0 )); then
            ok "Fn keys captured: volume down/up/mute, mic mute, brightness down/up"
        else
            bad "Fn keys captured (missing: ${missing_keys[*]}; fallback: sudo evtest on Dell WMI hotkeys / Intel HID events / Video Bus)"
        fi
    else
        skipped "Fn key capture"
    fi
else
    skipped "Fn key capture (libinput CLI missing — pacman -S libinput-tools)"
fi

if [[ -d /sys/class/backlight/intel_backlight ]]; then
    cur="$(cat /sys/class/backlight/intel_backlight/brightness 2>/dev/null || echo 0)"
    max="$(cat /sys/class/backlight/intel_backlight/max_brightness 2>/dev/null || echo 0)"
    echo "  intel_backlight: brightness=${cur}, max=${max}"
    if ask_yn "Run a brightness control test (dim, then restore)?"; then
        ensure_sudo
        dim=$((max / 4))
        echo "${dim}" | sudo tee /sys/class/backlight/intel_backlight/brightness >/dev/null
        sleep 1
        echo "${cur}" | sudo tee /sys/class/backlight/intel_backlight/brightness >/dev/null
        sleep 1
        ask_result "Screen visibly dimmed then returned to ${cur}"
    else
        skipped "Brightness control test"
    fi
else
    bad "backlight device intel_backlight present"
fi

# --- External monitor (HW-DELL5300-7; D-67) ---------------------------------

section "External monitor hotplug"

echo "  Current outputs:"
list_outputs
if ! ask_yn "Is an external monitor available to test? (HDMI or USB-C DP)"; then
    skipped "External monitor hotplug"
else
    before_outputs="$(list_connected_outputs)"
    press_enter "Plug in the external monitor, then press Enter..."
    sleep 2
    echo "  Outputs after plugging in:"
    list_outputs
    after_outputs="$(list_connected_outputs)"
    new_output="$(comm -13 <(printf '%s\n' "${before_outputs}") <(printf '%s\n' "${after_outputs}") | head -n 1 || true)"
    if [[ -n "${new_output}" ]]; then
        ok "external monitor detected on ${new_output} after hotplug"
    else
        bad "external monitor detected after hotplug (no new connected output)"
    fi
    press_enter "Unplug the external monitor, then press Enter..."
    sleep 2
    final_outputs="$(list_connected_outputs)"
    if [[ "${final_outputs}" == "${before_outputs}" ]]; then
        ok "outputs returned to the pre-plug state after unplug"
    else
        bad "outputs returned to the pre-plug state after unplug (now: $(tr '\n' ' ' <<<"${final_outputs}"))"
    fi
    connector_note="$(ask_note "Connector name recorded (HDMI-A-1 / DP-1 / other)")"
    [[ -n "${connector_note}" ]] && note "connector: ${connector_note}"
fi

# --- Touchscreen and touchpad (HW-DELL5300-3; Phase 4) ----------------------

section "Touchscreen and touchpad input capture"

if command -v libinput >/dev/null 2>&1; then
    if ask_yn "Capture touch input for 15 seconds? (touch the screen, swipe the touchpad)"; then
        evlog="$(mktemp)"
        ensure_sudo
        echo "  Touch the screen and move a finger on the touchpad now."
        echo "  Recording for 15 seconds — wait for it to finish..."
        set +e
        timeout 15s sudo libinput debug-events >"${evlog}" 2>&1
        set -e
        touch_seen="$(grep -ciE 'TOUCH_(DOWN|MOTION|UP)' "${evlog}" || true)"
        pad_seen="$(grep -ciE 'POINTER_MOTION|POINTER_BUTTON|POINTER_AXIS' "${evlog}" || true)"
        echo "  touchscreen events: ${touch_seen}, touchpad events: ${pad_seen}"
        rm -f "${evlog}"
        if [[ "${touch_seen}" -gt 0 ]]; then
            ok "touchscreen generated input events"
        else
            bad "touchscreen generated input events"
        fi
        if [[ "${pad_seen}" -gt 0 ]]; then
            ok "touchpad generated input events"
        else
            bad "touchpad generated input events"
        fi
        note "full touch interaction is verified in Hyprland in Phase 4"
    else
        skipped "Touchscreen/touchpad input capture"
    fi
else
    skipped "Touchscreen/touchpad input capture (libinput CLI missing — pacman -S libinput-tools)"
fi

# --- Battery replacement re-check (HW-DELL5300-5; D-64) ---------------------

section "Battery health and charge threshold"

echo "  Now: $(battery_line)"
if ask_yn "Has the replacement battery been fitted?"; then
    echo "  After replacement: $(battery_line)"
    supplies="$(ls /sys/class/power_supply/ 2>/dev/null | tr '\n' ' ' || true)"
    echo "  Power supplies: ${supplies}"
    bat=""
    for candidate in /sys/class/power_supply/BAT*; do
        [[ -f "${candidate}/charge_control_end_threshold" ]] && bat="${candidate}" && break
    done
    if [[ -n "${bat}" ]]; then
        end_now="$(cat "${bat}/charge_control_end_threshold" 2>/dev/null || true)"
        if [[ "${end_now}" != "80" ]]; then
            ensure_sudo
            echo "  Re-applying charge threshold end = 80 (D-64)..."
            echo 80 | sudo tee "${bat}/charge_control_end_threshold" >/dev/null
            end_now="$(cat "${bat}/charge_control_end_threshold" 2>/dev/null || true)"
        fi
        if [[ "${end_now}" == "80" ]]; then
            ok "charge threshold end = 80 on $(basename "${bat}") after replacement"
        else
            bad "charge threshold end = 80 after replacement (is '${end_now}')"
        fi
    else
        bad "a battery with charge_control_end_threshold present after replacement"
    fi
    ask_result "battery health re-checked after replacement ($(battery_line))"
else
    skipped "battery replacement re-check (still pending — $(battery_line))"
fi

# --- Summary ----------------------------------------------------------------

echo
echo "=== Summary ==="
echo "  passed: ${pass}, failed: ${fail}, skipped: ${skip}"
echo
echo "Remember to update docs/hardware/dell-latitude-5300/inventory.md with any new"
echo "facts (Fn key codes, connector name, battery health) before closing Phase 2."
echo

if [[ "${fail}" -eq 0 ]]; then
    echo "Manual checks: no failures reported."
    if [[ "${skip}" -gt 0 ]]; then
        echo "  ${skip} check(s) were skipped — complete them before closing Phase 2."
    fi
    exit 0
fi
echo "Manual checks: ${fail} failure(s) — Phase 2 is not complete yet."
exit 1
