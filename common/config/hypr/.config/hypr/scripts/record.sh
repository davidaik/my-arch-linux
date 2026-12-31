#!/usr/bin/env bash
# record.sh — screen recording with wf-recorder (REC-1…3, Phase 7, D-133).
#
# Usage (run through bash — scripts are non-executable, D-13):
#   bash record.sh start [region|full] [no|audio]   start a recording
#   bash record.sh stop                             stop the recording
#   bash record.sh toggle [region|full] [no|audio]  stop if recording, else start
#   bash record.sh status                           print the state JSON
#
# REC-1: region (slurp selection) or full screen; `audio` adds the system
# sound track (PulseAudio/PipeWire default sink — wf-recorder --audio).
# REC-2: state is written to ~/.config/quickshell-state/recording.json so the
# shell's recording indicator (and its Stop button) follows the daemon live;
# stopping writes an MP4 with a timestamp into the configured directory
# (Settings → Services → Save paths, default ~/Videos/Recordings/ — D-212) and
# sends a notification with the path.
#
# recording.json:
#   {"recording": true, "mode": "region", "audio": false,
#    "path": "/home/u/Videos/Recordings/recording-2026-12-29-13-00-00.mp4",
#    "started": 1767013200}

set -euo pipefail

STATE_DIR="${QUICKSHELL_STATE_DIR:-$HOME/.config/quickshell-state}"
STATE_JSON="${STATE_DIR}/recording.json"
PID_FILE="${STATE_DIR}/recording.pid"
SETTINGS_JSON="${STATE_DIR}/settings.json"
# Recording directory: Settings → Services → Save paths → Video Recording Path
# (dots screenRecord.savePath, D-212); falls back to the REC-2 default when
# settings.json has no value.
OUT_DIR="${HOME}/Videos/Recordings"
if command -v jq >/dev/null 2>&1 && [[ -f "${SETTINGS_JSON}" ]]; then
    configured_dir="$(jq -r '.screenRecordSavePath // empty' "${SETTINGS_JSON}" 2>/dev/null || true)"
    if [[ -n "${configured_dir}" ]]; then
        OUT_DIR="${configured_dir}"
    fi
fi
case "${OUT_DIR}" in
    "~"*) OUT_DIR="${HOME}${OUT_DIR#\~}" ;;
esac
mkdir -p "${STATE_DIR}"

notify() {
    command -v notify-send >/dev/null 2>&1 || return 0
    notify-send -a "Screen recording" "$@" >/dev/null 2>&1 || true
}

fail() { # $1 = message: shown by the chooser (stderr) and as a notification
    printf 'record.sh: %s\n' "$1" >&2
    notify "Recording failed" "$1"
}

write_state() { # $1 = complete JSON content; written in place so the
               # shell's FileView watcher fires (ShellState recording state)
    printf '%s\n' "$1" >"${STATE_JSON}.tmp"
    cat "${STATE_JSON}.tmp" >"${STATE_JSON}"
    rm -f "${STATE_JSON}.tmp"
}

write_idle() {
    write_state '{"recording": false}'
}

is_running() {
    [[ -f "${PID_FILE}" ]] || return 1
    local pid
    pid="$(cat "${PID_FILE}" 2>/dev/null || true)"
    [[ -n "${pid}" ]] && kill -0 "${pid}" 2>/dev/null
}

state_field() { # $1 = jq path
    if command -v jq >/dev/null 2>&1 && [[ -f "${STATE_JSON}" ]]; then
        jq -r "$1 // empty" "${STATE_JSON}" 2>/dev/null || true
    fi
}

stop_recording() {
    if is_running; then
        local pid
        pid="$(cat "${PID_FILE}")"
        kill -INT "${pid}" 2>/dev/null || true
        local i
        for i in $(seq 1 60); do
            kill -0 "${pid}" 2>/dev/null || break
            sleep 0.1
        done
        if kill -0 "${pid}" 2>/dev/null; then
            kill -TERM "${pid}" 2>/dev/null || true
        fi
        local path
        path="$(state_field '.path')"
        rm -f "${PID_FILE}"
        write_idle
        if [[ -n "${path}" ]]; then
            notify "Recording saved" "${path}"
        fi
    else
        rm -f "${PID_FILE}"
        write_idle
    fi
}

start_recording() {
    local mode="${1:-region}"
    local audio_arg="${2:-no}"
    local geom_override="${3:-}"
    if is_running; then
        return 0
    fi
    if ! command -v wf-recorder >/dev/null 2>&1; then
        fail "wf-recorder is not installed (run: bash common/scripts/control-center.sh)"
        exit 1
    fi
    mkdir -p "${OUT_DIR}"

    local audio=false
    case "${audio_arg}" in
        audio|yes|true|on|1) audio=true ;;
        *) audio=false ;;
    esac

    local -a args=()
    if [[ "${mode}" == "region" || "${mode}" == "geometry" ]]; then
        local geom=""
        if [[ "${mode}" == "geometry" ]]; then
            # Geometry supplied by the Quickshell region selector (D-205):
            # "<x>,<y> <w>x<h>" (slurp/wf-recorder format).
            geom="${geom_override}"
        else
            if ! command -v slurp >/dev/null 2>&1; then
                fail "slurp is not installed"
                exit 1
            fi
            geom="$(slurp 2>/dev/null || true)"
        fi
        if [[ -z "${geom}" ]]; then
            exit 0 # region selection cancelled
        fi
        args+=(-g "${geom}")
    elif [[ "${mode}" != "full" ]]; then
        fail "unknown mode: ${mode} (expected region, geometry or full)"
        exit 1
    fi
    if [[ "${audio}" == "true" ]]; then
        args+=(--audio)
    fi

    local ts out
    ts="$(date +%Y-%m-%d-%H-%M-%S)"
    out="${OUT_DIR}/recording-${ts}.mp4"
    args+=(-f "${out}")

    # Keep wf-recorder's own diagnostics in a log (D-143): if it exits at once
    # the reason goes to the notification, the chooser's error line and stderr.
    local log="${STATE_DIR}/wf-recorder.log"
    nohup wf-recorder "${args[@]}" >"${log}" 2>&1 &
    local pid=$!
    printf '%s\n' "${pid}" >"${PID_FILE}"

    sleep 0.4
    if ! kill -0 "${pid}" 2>/dev/null; then
        local why=""
        if [[ -s "${log}" ]]; then
            why="$(grep -m1 -iE 'error|failed|cannot|not supported|invalid|no such' "${log}" 2>/dev/null ||
                tail -n 1 "${log}" 2>/dev/null || true)"
            why="${why//$'\r'/}"
        fi
        rm -f "${PID_FILE}"
        write_idle
        fail "wf-recorder exited immediately${why:+: ${why}} (log: ${log})"
        exit 1
    fi

    local started
    started="$(date +%s)"
    if command -v jq >/dev/null 2>&1; then
        write_state "$(jq -cn --arg mode "${mode}" --argjson audio "${audio}" --arg path "${out}" --argjson started "${started}" \
            '{recording: true, mode: $mode, audio: $audio, path: $path, started: $started}')"
    else
        write_state "$(printf '{"recording": true, "mode": "%s", "audio": %s, "path": "%s", "started": %s}' \
            "${mode}" "${audio}" "${out}" "${started}")"
    fi
    local audio_note=""
    [[ "${audio}" == "true" ]] && audio_note=" + audio"
    notify "Recording started" "${mode}${audio_note} — stop with Super+Shift+R"
}

case "${1:-status}" in
    start)
        shift
        if [[ "${1:-}" == "geometry" ]]; then
            start_recording "geometry" "${3:-no}" "${2:-}"
        else
            start_recording "${1:-region}" "${2:-no}"
        fi
        ;;
    stop)
        stop_recording
        ;;
    toggle)
        shift
        if is_running; then
            stop_recording
        elif [[ "${1:-}" == "geometry" ]]; then
            start_recording "geometry" "${3:-no}" "${2:-}"
        else
            start_recording "${1:-region}" "${2:-no}"
        fi
        ;;
    status)
        if is_running && [[ -f "${STATE_JSON}" ]]; then
            cat "${STATE_JSON}"
        else
            printf '{"recording": false}\n'
        fi
        ;;
    -h|--help)
        printf 'usage: bash record.sh [start|stop|toggle|status] [region|geometry <geom>|full] [no|audio]\n'
        ;;
    *)
        fail "unknown command: ${1}"
        exit 1
        ;;
esac
