# web-assets

Claude Code plugin that converts images and videos into web-ready assets via `cwebp` and `ffmpeg`.

## What it does

Point it at a file or folder. It produces a `web/` subfolder containing:

- **Images** (PNG/JPG) → `.webp` (quality 90), optional `.avif`, optional responsive widths
- **Videos** (MOV/MP4/AVI/MKV) → H.264 `.mp4` + VP9 `.webm` + extracted `.webp` poster
- Originals untouched. Re-runs skip existing outputs.

Triggered by `/web-assets <path>` or phrases like "convert these to webp", "make these web-ready", "optimize these for web".

## Prerequisites

```bash
brew install webp ffmpeg
# Optional, for better AVIF encoding:
brew install libavif
```

The plugin does a preflight check and will tell you if anything is missing.

## Installation

```bash
claude plugin marketplace add MathiasThorningBang/web-assets
claude plugin install web-assets@web-assets
```

Verify:

```bash
claude plugin list    # web-assets@web-assets should be enabled
```

Run `/reload-plugins` inside Claude Code if the plugin isn't picked up immediately.

### Updating later

```bash
claude plugin marketplace update web-assets
claude plugin update web-assets@web-assets
```

## Defaults

| Asset | Default | Override |
|---|---|---|
| Image quality (WebP + responsive) | 90 | Asked at run |
| AVIF output | Off | Asked at run |
| Responsive widths | Off (when on: 640, 1280, 1920) | Asked at run |
| MP4 encoding | H.264 CRF 23, preset medium, +faststart, yuv420p | Edit `scripts/convert-video.sh` |
| WebM encoding | VP9 CRF 32, -b:v 0, deadline good | Edit `scripts/convert-video.sh` |
| Video width cap | 1920px | Asked at run |
| Audio | Strip if filename matches `loop/bg/hero/background/card`, else keep | Asked at run |
| Output folder | `<source>/web/` | — |

See `skills/web-assets/references/encoding-defaults.md` for the full rationale.

## Files

```
.claude-plugin/plugin.json                       # manifest
skills/web-assets/
  SKILL.md                                       # orchestration + triggers
  scripts/check-deps.sh                          # preflight
  scripts/scan-path.sh                           # classify inputs
  scripts/convert-image.sh                       # png/jpg → webp (+avif, +widths)
  scripts/convert-video.sh                       # mov/mp4 → mp4 + webm + poster
  scripts/extract-poster.sh                      # standalone first-frame extractor
  references/encoding-defaults.md                # why each flag
  references/troubleshooting.md                  # common failures
```

## Scripts are callable standalone

Every script runs from the command line without Claude:

```bash
scripts/convert-image.sh input.png /path/to/web/ 90 1 "640,1280,1920"
scripts/convert-video.sh hero.mov /path/to/web/ 1 1
scripts/extract-poster.sh hero.mov poster.webp 90
```

Useful for scripting or CI pipelines.
