#!/usr/bin/env bash
# files-thumb.sh — thumbnail generator for the Files surface (FILES-52, D-279)
#
# Usage: bash files-thumb.sh <file>
# Prints the path of the cached thumbnail (PNG/JPEG) on stdout, or starts with
# "FAIL:" when no thumbnail can be produced. The cache is keyed by path +
# mtime + size under ~/.cache/files/thumbnails/, failures are cached negatively
# (.fail marker). Images are loaded by Qt itself (the UI does not call this
# script for images); video first frames use ffmpegthumbnailer, PDF first pages
# pdftoppm and audio cover art ffmpeg's attached picture.

set -euo pipefail

[[ $# -eq 1 ]] || { echo "FAIL:usage"; exit 2; }
src="$1"
[[ -e "${src}" ]] || { echo "FAIL:missing"; exit 1; }

cache_dir="${HOME}/.cache/files/thumbnails"
mkdir -p "${cache_dir}"

key="$(printf '%s|%s|%s' "${src}" "$(stat -c '%Y:%s' -- "${src}" 2>/dev/null || echo '0:0')" | md5sum | cut -d' ' -f1)"
out="${cache_dir}/${key}.jpg"
fail_marker="${cache_dir}/${key}.fail"

if [[ -f "${out}" ]]; then
    printf '%s\n' "${out}"
    exit 0
fi
if [[ -f "${fail_marker}" ]]; then
    echo "FAIL:cached"
    exit 1
fi

lower="${src,,}"
ok=0

case "${lower}" in
    *.mp4|*.mkv|*.webm|*.mov|*.avi|*.m4v|*.flv|*.ogv|*.mpg|*.mpeg)
        if command -v ffmpegthumbnailer >/dev/null 2>&1; then
            if ffmpegthumbnailer -i "${src}" -o "${out}" -s 256 -q 6 >/dev/null 2>&1; then
                ok=1
            fi
        fi
        ;;
    *.pdf)
        if command -v pdftoppm >/dev/null 2>&1; then
            tmp_prefix="${cache_dir}/${key}.pdf"
            if pdftoppm -f 1 -l 1 -singlefile -scale-to 256 -jpeg -jpegopt quality=80 \
                "${src}" "${tmp_prefix}" >/dev/null 2>&1 && [[ -f "${tmp_prefix}.jpg" ]]; then
                mv -f "${tmp_prefix}.jpg" "${out}"
                ok=1
            fi
        fi
        ;;
    *.mp3|*.flac|*.ogg|*.opus|*.m4a|*.aac|*.wav)
        if command -v ffmpeg >/dev/null 2>&1; then
            if ffmpeg -v error -i "${src}" -an -vcodec copy "${out}" -y >/dev/null 2>&1 \
                && [[ -s "${out}" ]]; then
                ok=1
            fi
        fi
        ;;
    *)
        if command -v magick >/dev/null 2>&1; then
            if magick "${src}[0]" -thumbnail "256x256>" "${out}" >/dev/null 2>&1; then
                ok=1
            fi
        fi
        ;;
esac

if [[ "${ok}" -eq 1 && -s "${out}" ]]; then
    printf '%s\n' "${out}"
    exit 0
fi

rm -f "${out}" 2>/dev/null || true
: >"${fail_marker}" 2>/dev/null || true
echo "FAIL:unsupported"
exit 1
