#!/usr/bin/env bash
# Preflight check for web-assets plugin.
# Verifies cwebp and ffmpeg are available. Exits 0 if OK, 1 if missing deps.
# Usage: check-deps.sh [--avif]
#   --avif: also verify avifenc (or ffmpeg libaom fallback)

set -euo pipefail

missing=()

command -v cwebp >/dev/null 2>&1 || missing+=("webp (cwebp)")
command -v ffmpeg >/dev/null 2>&1 || missing+=("ffmpeg")

if [[ "${1:-}" == "--avif" ]]; then
  if ! command -v avifenc >/dev/null 2>&1; then
    # Check ffmpeg libaom fallback
    if ! ffmpeg -hide_banner -encoders 2>/dev/null | grep -q libaom-av1; then
      missing+=("libavif (avifenc) or ffmpeg with libaom-av1")
    fi
  fi
fi

if (( ${#missing[@]} > 0 )); then
  echo "Missing dependency: ${missing[*]}" >&2
  echo "Install with: brew install webp ffmpeg${1:+ libavif}" >&2
  exit 1
fi

echo "OK: cwebp=$(cwebp -version 2>&1 | head -1), ffmpeg=$(ffmpeg -version 2>&1 | head -1 | awk '{print $3}')"
