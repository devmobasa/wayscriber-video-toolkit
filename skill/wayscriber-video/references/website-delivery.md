# Website delivery

Wayscriber's website loads demo videos lazily from matching basenames:

```text
media/<basename>.webm
media/<basename>.mp4
img/poster-<basename>.webp
```

The HTML trigger uses `data-video="<basename>"`. Preserve both video formats and the poster so browsers receive the intended fallback and the page does not load a large video before playback.

## Delivery checklist

1. Identify the exact website checkout and read its `AGENTS.md`.
2. Inspect its current dirty state before copying anything.
3. Confirm the destination basename and whether this replaces an existing demo.
4. Verify the rendered MP4 and WebM before copying.
5. Copy all three assets together: MP4, WebM, and WebP poster.
6. Update HTML captions, approximate-size labels, dimensions, or `data-video` only when needed.
7. Run the website's own validation and inspect the local page.
8. Commit, push, or publish only when the user explicitly authorizes each boundary.

The renderer defaults to 1920×1080. Existing website posters may be 1280×720; change `width` and `height` in `project.json` before rendering when the destination requires that exact size.

Do not copy the project directory, raw clips, `.video-work/`, verification frames, or private machine paths into the website repository.
