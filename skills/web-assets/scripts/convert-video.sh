#!/usr/bin/env bash
# Convert a single video to web-ready MP4 (H.264) + WebM (VP9) + poster WebP.
#
# Usage: convert-video.sh <src> <web_dir> <strip_audio:0|1> <downscale:0|1> [--force]
#
# Outputs (into <web_dir>):
#   <name>.mp4           H.264 CRF 23, preset medium, +faststart, yuv420p
#   <name>.webm          VP9 CRF 32, -b:v 0, deadline good, yuv420p
#   <name>-poster.webp   first frame at q 90
#
# Downscale: caps width at 1920px preserving aspect via scale='min(1920,iw)':-2
# Strip audio: adds -an. Keep audio uses AAC 128k (mp4) / libopus 96k (webm).
#
# Exit codes: 0 OK, 2 bad usage, 3 all three outputs already exist, 4 partial/total failure.

set -euo pipefail

if [[ $# -lt 4 ]]; then
  echo "Usage: convert-video.sh <src> <web_dir> <strip_audio:0|1> <downscale:0|1> [--force]" >&2
  exit 2
fi

src="$1"
web_dir="$2"
strip_audio="$3"
downscale="$4"
force=0
[[ "${5:-}" == "--force" ]] && force=1

if [[ ! -f "$src" ]]; then
  echo "Source not found: $src" >&2
  exit 2
fi

mkdir -p "$web_dir"

base="$(basename "$src")"
name="${base%.*}"

mp4_out="$web_dir/$name.mp4"
webm_out="$web_dir/$name.webm"
poster_out="$web_dir/$name-poster.webp"

size_of() { stat -f%z "$1" 2>/dev/null || stat -c%s "$1" 2>/dev/null || echo 0; }
orig_size="$(size_of "$src")"

# Build shared ffmpeg filter + audio flags.
vf_args=()
if [[ "$downscale" == "1" ]]; then
  vf_args=(-vf "scale='min(1920,iw)':-2")
fi

mp4_audio=(-c:a aac -b:a 128k)
webm_audio=(-c:a libopus -b:a 96k)
if [[ "$strip_audio" == "1" ]]; then
  mp4_audio=(-an)
  webm_audio=(-an)
fi

exit_code=0
written=0
skipped=0

# --- MP4 ---
if [[ $force -eq 0 && -f "$mp4_out" ]]; then
  echo "SKIP: $mp4_out (exists)"
  skipped=$((skipped + 1))
else
  echo "Encoding MP4: $mp4_out ..."
  if ffmpeg -y -loglevel error -stats -i "$src" \
      -c:v libx264 -crf 23 -preset medium -pix_fmt yuv420p \
      -movflags +faststart \
      "${vf_args[@]}" \
      "${mp4_audio[@]}" \
      "$mp4_out"; then
    new_size="$(size_of "$mp4_out")"
    pct=0
    (( orig_size > 0 )) && pct=$(( 100 - (new_size * 100 / orig_size) ))
    echo "OK: $mp4_out (${orig_size} → ${new_size}, -${pct}%)"
    written=$((written + 1))
  else
    echo "FAIL: $mp4_out" >&2
    exit_code=4
  fi
fi

# --- WebM ---
if [[ $force -eq 0 && -f "$webm_out" ]]; then
  echo "SKIP: $webm_out (exists)"
  skipped=$((skipped + 1))
else
  echo "Encoding WebM: $webm_out ..."
  if ffmpeg -y -loglevel error -stats -i "$src" \
      -c:v libvpx-vp9 -crf 32 -b:v 0 -deadline good -pix_fmt yuv420p \
      "${vf_args[@]}" \
      "${webm_audio[@]}" \
      "$webm_out"; then
    new_size="$(size_of "$webm_out")"
    pct=0
    (( orig_size > 0 )) && pct=$(( 100 - (new_size * 100 / orig_size) ))
    echo "OK: $webm_out (${orig_size} → ${new_size}, -${pct}%)"
    written=$((written + 1))
  else
    echo "FAIL: $webm_out" >&2
    exit_code=4
  fi
fi

# --- Poster ---
if [[ $force -eq 0 && -f "$poster_out" ]]; then
  echo "SKIP: $poster_out (exists)"
  skipped=$((skipped + 1))
else
  tmp_frame="$(mktemp -t web_assets_poster).png"
  trap 'rm -f "$tmp_frame"' EXIT
  if ffmpeg -y -loglevel error -i "$src" -vframes 1 -update 1 "$tmp_frame" && \
     cwebp -q 90 -quiet "$tmp_frame" -o "$poster_out"; then
    new_size="$(size_of "$poster_out")"
    echo "OK: $poster_out (${new_size} bytes)"
    written=$((written + 1))
  else
    echo "FAIL: $poster_out" >&2
    exit_code=4
  fi
fi

# If nothing was written and nothing failed, all three outputs already existed.
if [[ $exit_code -eq 0 && $written -eq 0 && $skipped -eq 3 ]]; then
  exit 3
fi

exit $exit_code
