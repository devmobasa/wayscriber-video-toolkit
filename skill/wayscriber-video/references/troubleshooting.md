# Troubleshooting

## Recorder cannot see a monitor

Compare:

```bash
gpu-screen-recorder --list-monitors
hyprctl monitors -j | jq -r '.[].name'
```

Run the command from the active Hyprland session. Do not guess `WAYLAND_DISPLAY` or `HYPRLAND_INSTANCE_SIGNATURE` from another login session.

## Black or stale capture

- Confirm GPU Screen Recorder is current and can encode with `gpu-screen-recorder --list-capture-options`.
- Record a named monitor rather than an X11-only window target.
- Avoid experimental Vulkan codecs for the baseline pipeline.
- Reproduce with a two-second timed capture before changing Wayscriber.
- Check GPU/driver logs if the compositor itself is unstable.

## Wrong monitor

`new-video.sh` stores the focused monitor at project creation. Override it in `project.json` or pass `--monitor` to `record.sh`.

## Overlay is missing

- Confirm which Wayscriber service and binary are running.
- Check whether the overlay is hidden and use the configured daemon toggle once.
- Inspect live Hyprland binds if a key appears to toggle twice.
- Do not start a second daemon on top of the system service.

## First input is lost or sent elsewhere

Focus the intended surface manually and test one harmless key before scripting with `wtype`. Avoid automation for pointer-heavy scenes; manual input is safer and more legible.

## FFmpeg render fails on captions

Keep project paths free of newlines and control characters. Captions are passed through text files, so normal punctuation is supported. Confirm the `drawtext` filter is installed:

```bash
ffmpeg -hide_banner -filters | rg drawtext
```

## MP4 or WebM is too large

- Reduce `width`, `height`, or `fps` in `project.json`.
- Cut dead time before lowering quality.
- For MP4, increase the CRF in `render.sh` only after visual review.
- For WebM, increase VP9 CRF in `render.sh` only after visual review.

## Render refuses to overwrite

Deliverables are protected by default. Move the approved old render elsewhere or run:

```bash
scripts/render.sh <project-dir> --force
```

`--force` replaces only the known deliverables for that project's slug.
