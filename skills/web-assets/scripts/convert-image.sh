#!/usr/bin/env bash
# Convert a single image to WebP (and optionally AVIF + responsive widths).
#
# Usage: convert-image.sh <src> <web_dir> <quality> <avif:0|1> <widths_csv> [--force]
#   <src>        — absolute path to source PNG/JPG/JPEG
#   <web_dir>    — output directory (created if missing)
#   <quality>    — 1–100, used for both WebP and responsive widths
#   <avif>       — 0 or 1
#   <widths_csv> — empty string "" or comma-separated widths like "640,1280,1920"
#   --force      — re-encode even if output exists
#
# Exit codes: 0 OK, 2 bad usage, 3 SKIP (output exists), 4 encode failed.

set -euo pipefail

if [[ $# -lt 5 ]]; then
  echo "Usage: convert-image.sh <src> <web_dir> <quality> <avif:0|1> <widths_csv> [--force]" >&2
  exit 2
fi

src="$1"
web_dir="$2"
quality="$3"
avif="$4"
widths_csv="$5"
force=0
[[ "${6:-}" == "--force" ]] && force=1

if [[ ! -f "$src" ]]; then
  echo "Source not found: $src" >&2
  exit 2
fi

mkdir -p "$web_dir"

base="$(basename "$src")"
name="${base%.*}"
main_out="$web_dir/$name.webp"

size_before() { stat -f%z "$1" 2>/dev/null || stat -c%s "$1" 2>/dev/null || echo 0; }
orig_size="$(size_before "$src")"

if [[ $force -eq 0 && -f "$main_out" ]]; then
  echo "SKIP: $main_out (exists)"
else
  if ! cwebp -q "$quality" -quiet "$src" -o "$main_out"; then
    echo "FAIL: $src (cwebp)" >&2
    exit 4
  fi
  new_size="$(size_before "$main_out")"
  pct=0
  if (( orig_size > 0 )); then
    pct=$(( 100 - (new_size * 100 / orig_size) ))
  fi
  echo "OK: $main_out (${orig_size} → ${new_size}, -${pct}%)"
fi

# AVIF (optional) — requires avifenc from `brew install libavif`.
if [[ "$avif" == "1" ]]; then
  avif_out="$web_dir/$name.avif"
  if [[ $force -eq 0 && -f "$avif_out" ]]; then
    echo "SKIP: $avif_out (exists)"
  elif ! command -v avifenc >/dev/null 2>&1; then
    echo "SKIP: $avif_out (avifenc not installed — run: brew install libavif)" >&2
  else
    if ! avifenc --min 0 --max 63 -a end-usage=q -a cq-level=28 "$src" "$avif_out" >/dev/null 2>&1; then
      echo "FAIL: $avif_out (avifenc)" >&2
    else
      new_size="$(size_before "$avif_out")"
      pct=0
      (( orig_size > 0 )) && pct=$(( 100 - (new_size * 100 / orig_size) ))
      echo "OK: $avif_out (${orig_size} → ${new_size}, -${pct}%)"
    fi
  fi
fi

# Responsive widths (optional)
if [[ -n "$widths_csv" ]]; then
  IFS=',' read -ra widths <<< "$widths_csv"
  for w in "${widths[@]}"; do
    w_trimmed="$(echo "$w" | tr -d '[:space:]')"
    [[ -z "$w_trimmed" ]] && continue
    resp_out="$web_dir/${name}-${w_trimmed}w.webp"
    if [[ $force -eq 0 && -f "$resp_out" ]]; then
      echo "SKIP: $resp_out (exists)"
      continue
    fi
    if ! cwebp -q "$quality" -resize "$w_trimmed" 0 -quiet "$src" -o "$resp_out"; then
      echo "FAIL: $resp_out (cwebp resize)" >&2
      continue
    fi
    new_size="$(size_before "$resp_out")"
    echo "OK: $resp_out (${w_trimmed}w, ${new_size} bytes)"
  done
fi
