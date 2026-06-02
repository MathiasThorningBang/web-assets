---
name: web-assets
description: This skill should be used when the user wants to "convert to webp", "make web-ready", "optimize images for web", "convert video for web", "extract poster frame", or provides a local path to images or videos intended for a website (Webflow, Next.js hero, landing pages). Also triggers on "/web-assets <path>". Wraps cwebp and ffmpeg to produce WebP, AVIF, MP4 (H.264), WebM (VP9), and video poster frames. Handles single files and recursive folder walks. Checks for required tools and surfaces brew install guidance if missing.
version: 0.1.0
---

# Web Assets

Convert local images and videos into web-ready assets. This skill wraps `cwebp` and `ffmpeg` with opinionated defaults tuned for web delivery (Webflow, Next.js, static sites).

## When this skill runs

The user has a local path — a single file or a folder — containing images (PNG/JPG) or videos (MOV/MP4/AVI/MKV) that need to be encoded for the web. Outputs land in a `web/` subfolder next to the sources. **Never modify or delete originals.**

## Tools required

- `cwebp` — from Homebrew package `webp`
- `ffmpeg` — from Homebrew package `ffmpeg`
- `avifenc` — optional, from Homebrew package `libavif` (only needed if user enables AVIF; skill falls back to ffmpeg+libaom if absent)

All tools are expected at `/opt/homebrew/bin/`.

## Workflow

Execute these phases in order. Do not skip the preflight or the upfront interview.

### 1. Preflight dependency check

Run `scripts/check-deps.sh`. It verifies `cwebp` and `ffmpeg` are on PATH and exits non-zero with an error message if either is missing. On failure, tell the user:

> Missing dependency. Install with: `brew install webp ffmpeg`

Stop execution. Do not attempt partial work.

### 2. Scan the input path

Run `scripts/scan-path.sh <path>`. It walks the path (recursive for directories) and emits a tab-separated manifest on stdout:

```
<abs_path>	<kind>	<ext>	<size_bytes>
```

Where `<kind>` is one of `image`, `video`, `skip`. Report the summary to the user:

> Found N images (png/jpg), M videos (mov/mp4), P skipped.

If `N + M == 0`, stop and tell the user no eligible files were found.

### 3. Filename audio heuristic

For each video, pre-fill the audio choice: if the filename (case-insensitive, without extension) contains any of `loop`, `bg`, `hero`, `background`, or `card`, suggest **strip audio**. Otherwise suggest **keep audio**. This is a suggestion — the user confirms in the next step.

### 4. Upfront interview (one AskUserQuestion call)

Ask all settings at once. Use sensible pre-filled defaults. The four questions to present:

1. **Image quality** (if images present) — default 90. Accept 1–100.
2. **AVIF output** (if images present) — default No. `Yes` adds `.avif` beside every `.webp`.
3. **Responsive widths** (if images present) — default None. Options: `None`, `640,1280,1920`, or custom comma-separated list.
4. **Video audio + downscale** (if videos present) — combine into one question with options:
   - "Strip audio, cap width at 1920px (Recommended)" — pre-select this if heuristic suggested strip
   - "Keep audio, cap width at 1920px"
   - "Keep audio, keep original resolution"
   - "Strip audio, keep original resolution"

Skip any question whose category (images/videos) isn't present.

### 5. Plan preview

After interview, print the plan:

```
Plan:
  <folder>/web/
    N × .webp  (quality Q)
    [M × .avif]
    [P × responsive widths: 640, 1280, 1920]
    [K × .mp4 + .webm + -poster.webp  (audio: strip/keep, cap: 1920/none)]
```

Proceed without additional confirmation — the upfront interview counts as consent.

### 6. Execute

For each source folder that contains eligible files, create `<folder>/web/` if it doesn't exist. Then process each file:

**Images** — call:
```
scripts/convert-image.sh "<src>" "<web_dir>" <quality> <avif:0|1> "<widths_csv>"
```
Widths CSV is empty string `""` when responsive is disabled.

**Videos** — call:
```
scripts/convert-video.sh "<src>" "<web_dir>" <strip_audio:0|1> <downscale:0|1>
```
This script emits `<name>.mp4`, `<name>.webm`, and `<name>-poster.webp`.

**Idempotency:** Each script checks if its output exists and exits with code 3 (SKIP) if so. Pass `--force` as a 6th/5th argument to override.

**Parallelism:** Images encode fast and can be run serially. Videos are slow — for a batch of 3+ videos, offer to run them with `&` backgrounded (the user can Ctrl+C if needed). For single runs, foreground is fine.

### 7. Report

One line per processed file:
```
OK:    <out>   (orig 2.1MB → 256KB, -88%)
SKIP:  <out>   (exists — use --force to re-encode)
FAIL:  <src>   (<error>)
```

End with a summary:
```
Done. N written, M skipped, P failed. Total size: X MB → Y MB (-Z%).
```

## Reference material

Load these only when needed, not upfront:

- `references/encoding-defaults.md` — codec/quality rationale, per-flag explanation, how to override. Load when the user asks why a specific setting was chosen or wants to tune defaults.
- `references/troubleshooting.md` — common cwebp/ffmpeg errors and fixes. Load when an encode fails or produces unexpected output.

## Edge cases

- **Animated GIFs** — scan-path.sh marks them `skip`. Tell the user animated WebP conversion requires a different pipeline (not supported in v0.1).
- **Already-WebM videos** — scan classifies them as `skip` (re-encoding VP9→VP9 is wasteful).
- **Images with alpha** — cwebp preserves alpha automatically at quality 90. No special handling.
- **Very small images (<50KB)** — still encode; the user will see the size comparison and can decide.
- **Filename with spaces or special chars** — always quote script arguments. The scripts use `"$1"` style.
- **No write permission on source folder** — fail clearly with "Cannot create `web/` in <folder> (permission denied)".

## What NOT to do

- Do not overwrite originals.
- Do not delete anything.
- Do not touch files outside the user-provided path.
- Do not modify `~/.claude/settings.json` or any global config as part of a run.
- Do not re-encode WebP → WebP or MP4 → MP4 unless `--force` is set.
