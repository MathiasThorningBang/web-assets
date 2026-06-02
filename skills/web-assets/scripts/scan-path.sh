#!/usr/bin/env bash
# Scan a file or folder and emit a tab-separated manifest of eligible assets.
# Usage: scan-path.sh <path>
# Output columns: <abs_path>\t<kind>\t<ext>\t<size_bytes>
#   kind is one of: image, video, skip
# Excludes any path under a `web/` or `webp/` subfolder (already-converted output).

set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: scan-path.sh <path>" >&2
  exit 2
fi

root="$1"
if [[ ! -e "$root" ]]; then
  echo "Path does not exist: $root" >&2
  exit 2
fi

classify() {
  local ext_lower="$1"
  case "$ext_lower" in
    png|jpg|jpeg) echo "image" ;;
    mov|mp4|avi|mkv|m4v) echo "video" ;;
    webp|avif|webm|gif) echo "skip" ;;
    *) echo "skip" ;;
  esac
}

emit_one() {
  local f="$1"
  # Skip files that live inside a `web/` or `webp/` output subfolder.
  if [[ "$f" == */web/* || "$f" == */webp/* ]]; then
    return 0
  fi
  local abs
  abs="$(cd "$(dirname "$f")" && pwd)/$(basename "$f")"
  local base="${f##*/}"
  local ext_lower="${base##*.}"
  ext_lower="$(echo "$ext_lower" | tr '[:upper:]' '[:lower:]')"
  local kind
  kind="$(classify "$ext_lower")"
  local size
  size="$(stat -f%z "$f" 2>/dev/null || stat -c%s "$f" 2>/dev/null || echo 0)"
  printf '%s\t%s\t%s\t%s\n' "$abs" "$kind" "$ext_lower" "$size"
}

if [[ -f "$root" ]]; then
  emit_one "$root"
  exit 0
fi

# Directory walk — recursive, skip hidden dirs, skip web/ and webp/ output folders.
find "$root" -type f \
  ! -path '*/\.*' \
  ! -path '*/web/*' \
  ! -path '*/webp/*' \
  -print0 2>/dev/null |
while IFS= read -r -d '' f; do
  emit_one "$f"
done
