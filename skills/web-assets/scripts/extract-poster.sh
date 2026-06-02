#!/usr/bin/env bash
# Extract the first frame of a video as a WebP poster.
#
# Usage: extract-poster.sh <src> <out_webp> [quality]
#   quality defaults to 90.
#
# Exit codes: 0 OK, 2 bad usage, 4 encode failed.

set -euo pipefail

if [[ $# -lt 2 ]]; then
  echo "Usage: extract-poster.sh <src> <out_webp> [quality]" >&2
  exit 2
fi

src="$1"
out="$2"
quality="${3:-90}"

if [[ ! -f "$src" ]]; then
  echo "Source not found: $src" >&2
  exit 2
fi

mkdir -p "$(dirname "$out")"

tmp_frame="$(mktemp -t web_assets_poster).png"
trap 'rm -f "$tmp_frame"' EXIT

if ! ffmpeg -y -loglevel error -i "$src" -vframes 1 -update 1 "$tmp_frame"; then
  echo "FAIL: ffmpeg could not extract first frame from $src" >&2
  exit 4
fi

if ! cwebp -q "$quality" -quiet "$tmp_frame" -o "$out"; then
  echo "FAIL: cwebp could not write $out" >&2
  exit 4
fi

size="$(stat -f%z "$out" 2>/dev/null || stat -c%s "$out" 2>/dev/null || echo 0)"
echo "OK: $out (${size} bytes, q=${quality})"
