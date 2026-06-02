# Troubleshooting

Load this reference when an encode fails or produces unexpected output.

## `cwebp: command not found`

Install: `brew install webp`.

## `ffmpeg: command not found`

Install: `brew install ffmpeg`.

## `avifenc: command not found` (AVIF enabled)

Install: `brew install libavif` (provides `avifenc`), or the wrapper script falls back to `ffmpeg -c:v libaom-av1` which works but is slower.

## `Error: An input file already exists`

cwebp won't overwrite by default. The wrapper scripts always pass `-o <out>` which overwrites cleanly. If this still surfaces, the output path likely contains an unusual character — check for literal `*` or `?` in the filename.

## WebP output is larger than the PNG source

Rare but possible for small images (<100×100) or images that are already heavily compressed. Either:
- Accept it — the WebP is still a valid modern-format fallback.
- Fall back to the original by skipping the conversion.
- Try lossless: `cwebp -lossless`.

## ffmpeg: `Unknown encoder 'libvpx-vp9'`

The Homebrew ffmpeg build normally includes libvpx-vp9. If not:
```
ffmpeg -encoders 2>&1 | grep vp9
```
Reinstall with: `brew reinstall ffmpeg`.

## MP4 plays in Chrome but not Safari

Almost always `-pix_fmt yuv420p` missing. Re-encode with `-pix_fmt yuv420p` (already set in the wrapper). Other causes:
- Odd video dimensions (1919×1080) — H.264 needs even dimensions. The `-vf scale=...:-2` takes care of this automatically.
- Non-standard H.264 profile — wrapper uses default which is `High`. If Safari still chokes, try `-profile:v main -level 4.0`.

## WebM plays in Firefox but not Safari

Safari only supports VP9 WebM on macOS Big Sur / iOS 14+. Older systems: Safari falls back to the `.mp4`. Serve both via `<video>` with multiple `<source>` tags:
```html
<video autoplay muted loop playsinline poster="x-poster.webp">
  <source src="x.webm" type="video/webm">
  <source src="x.mp4"  type="video/mp4">
</video>
```

## `moov atom not found`

The MP4 wasn't written with `+faststart`. Re-encode — the wrapper sets this flag by default. Verify with:
```
ffprobe -v error -show_entries format_tags=major_brand <file>.mp4
```

## Video output has wrong aspect ratio

Check if the source has non-square pixels (DV, anamorphic). The wrapper uses `scale=...:-2` which preserves the display aspect ratio metadata. If the source uses `SAR != 1`, add `-vf scale=...,setsar=1` to force square pixels.

## Encode is extremely slow

- H.264: `-preset medium` takes ~real-time on a modern Mac. `-preset slow` is 2× slower. Drop to `-preset fast` if you don't care about 5–10% size.
- VP9: `-deadline good` is the sensible default. `-deadline best` is ~2× slower. Use `-deadline realtime` only for very quick previews.
- AVIF via ffmpeg-libaom is inherently slow (still-picture encoding). Install `avifenc` for 3–5× speedup.

## Encode fails silently / zero-byte output

Run the exact command manually with `ffmpeg -loglevel info` (wrapper uses `error`) to see the real error. Common causes:
- Write permission on output folder.
- Disk full.
- Source file corrupt — try `ffprobe <src>` to verify.

## Filename contains `:` or `/`

macOS allows `:` in filenames (displayed as `/` in Finder), but some shells and tools don't handle them well. The wrapper quotes arguments correctly with `"$1"` but be aware that your downstream tooling (Webflow Asset Manager, etc.) may reject such names.

## Alpha channel lost

- PNG → WebP: alpha preserved automatically at any quality.
- PNG → AVIF: alpha preserved.
- PNG → MP4/WebM: videos don't have alpha. If you need an alpha video for the web, export a separate alpha mask or use VP9 with `-pix_fmt yuva420p` (not covered by this plugin's defaults).

## Re-running skips everything

By design. The wrapper checks if outputs exist and exits `SKIP`. To force a re-encode, the user passes `--force` to the conversion scripts. The SKILL.md should mention this if the user wants to re-tune quality.
