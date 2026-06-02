# Encoding defaults — rationale

Load this reference when the user asks *why* a setting was chosen, or wants to tune a default.

## Image: WebP

```
cwebp -q 90 -quiet <src> -o <out>.webp
```

- **`-q 90`** — visually lossless for most UI/photography. Drops size 60–90% vs PNG, 40–70% vs JPEG. Below q 75 compression artifacts become visible on gradients and text.
- **Alpha** — preserved automatically. No `-lossless` flag needed; WebP uses lossy + lossless-alpha hybrid when alpha is present.
- **`-quiet`** — suppress per-file stats; the wrapper script prints its own summary.

When to override: hero images that must be pixel-perfect → `-q 95` or `-lossless`. Long-scroll imagery / thumbnails → `-q 80` is fine.

## Image: AVIF

Preferred encoder: `avifenc` (from `brew install libavif`).

```
avifenc --min 0 --max 63 -a end-usage=q -a cq-level=28 <src> <out>.avif
```

- **`cq-level=28`** — constant-quality on AV1. Roughly matches WebP q 90 in perceptual quality, often 20–30% smaller.
- **`--min/--max`** — full quantizer range; the encoder picks per-block.
- Fallback (no avifenc): `ffmpeg -c:v libaom-av1 -still-picture 1 -crf 30 -b:v 0`. Works but noticeably slower.

Browser support: Safari 16.4+, all other modern browsers. Serve via `<picture>` with AVIF first, WebP second, original last.

## Responsive widths

```
cwebp -q <q> -resize <w> 0 <src> -o <name>-<w>w.webp
```

- `-resize <w> 0` — resize to width `<w>`, height auto-derived to preserve aspect.
- Default widths when enabled: `640, 1280, 1920`. Matches common `<img srcset>` breakpoints for mobile / tablet / desktop-HiDPI.
- Source must be at least as wide as the largest responsive width; cwebp otherwise silently upscales.

## Video: MP4 (H.264)

```
ffmpeg -i <src> \
  -c:v libx264 -crf 23 -preset medium -pix_fmt yuv420p \
  -movflags +faststart \
  [-vf scale='min(1920,iw)':-2] \
  [-an | -c:a aac -b:a 128k] \
  <out>.mp4
```

- **`libx264 -crf 23`** — constant rate factor. 23 is the ffmpeg default; 18–23 is visually transparent for most content. Lower CRF = bigger file.
- **`-preset medium`** — balance of encode time vs compression. `slower` gains ~5% size, doubles encode time. `fast` loses ~5%, halves it.
- **`-pix_fmt yuv420p`** — mandatory for web + Safari. Other pixel formats (yuv444p, rgb) will not play in Safari.
- **`-movflags +faststart`** — moves the `moov` atom to the start of the file so the video starts playing before full download. Essential for web.
- **`scale='min(1920,iw)':-2`** — cap width at 1920px. `-2` on height means "auto, round to even number" (H.264 requires even dimensions).
- **Audio**: AAC 128k stereo is the standard; `-an` strips audio entirely (for hero/background loops).

## Video: WebM (VP9)

```
ffmpeg -i <src> \
  -c:v libvpx-vp9 -crf 32 -b:v 0 -deadline good -pix_fmt yuv420p \
  [...] <out>.webm
```

- **`libvpx-vp9 -crf 32 -b:v 0`** — constant-quality mode (must set `-b:v 0`). CRF 32 for VP9 ≈ CRF 23 for H.264 in perceptual quality.
- **`-deadline good`** — one of `best` | `good` | `realtime`. `good` is the recommended default for two-pass-equivalent quality at reasonable speed. `best` is ~2× slower for ~5% better compression.
- **Audio**: `libopus -b:a 96k`. Opus at 96k matches AAC 128k perceptually.

## Poster frame

```
ffmpeg -i <src> -vframes 1 -update 1 /tmp/frame.png
cwebp -q 90 /tmp/frame.png -o <out>-poster.webp
```

- **`-vframes 1 -update 1`** — extract exactly one frame and don't treat the output as a sequence.
- PNG intermediate preserves full fidelity before cwebp quantizes — safer than `-c:v libwebp` direct path for still extraction.

## Tuning cheat sheet

| Need | Change |
|---|---|
| Smaller files at minor quality cost | WebP `-q 80`, H.264 `-crf 26`, VP9 `-crf 36` |
| Pixel-perfect images | WebP `-q 95` or `-lossless`, AVIF `cq-level=20` |
| Faster video encodes | H.264 `-preset fast`, VP9 `-deadline realtime` |
| Better video compression | H.264 `-preset slow`, VP9 `-deadline best`, run two-pass |
| Remove metadata | add `-map_metadata -1` to ffmpeg |
