---
name: wayscriber-video
description: Capture, edit, render, verify, and deliver polished Wayscriber feature demos and release videos from the real Wayland application. Use for Wayscriber screen recordings, launch videos, website demo clips, social media cuts, storyboards, title cards, captions, MP4/WebM encoding, posters, or Arch Linux Hyprland and Omarchy recording setup.
---

# Wayscriber video pipeline

Produce videos from the real Wayscriber UI on Wayland. Never substitute a mock UI for product footage.

## Operating boundaries

- Treat every Wayscriber checkout as independent. Read its applicable `AGENTS.md` files before inspecting or launching it.
- Resolve the actual runtime binary and service before making product claims. `wayscriber --version` does not establish binary provenance.
- Do not edit a Wayscriber app or website repository unless the user explicitly asks.
- Keep raw clips and rendered output outside product repositories by default.
- Never record audio unless the user explicitly requests it. Desktop audio can contain private material.
- Never copy, commit, publish, upload, or replace website media without explicit authorization.
- Preserve existing recordings. Rendering refuses to overwrite deliverables unless `--force` is supplied.

## Workflow

1. Read [references/arch-hyprland.md](references/arch-hyprland.md) for Arch, Hyprland, or Omarchy setup and [references/storyboard.md](references/storyboard.md) before creating a project.
2. Run `scripts/preflight.sh`. Resolve the focused monitor, recorder support, codecs, running Wayscriber service, and binary path.
3. Create a project with `scripts/new-video.sh <slug>`. Review its `project.json` and `PLAN.md` with the user when the editorial scope is not already settled.
4. Prepare a clean desktop. Close or hide notifications, secrets, chats, personal browser tabs, and unrelated windows.
5. Launch or toggle the intended real Wayscriber build. If a development binary is required, establish how it coexists with the installed daemon before starting it.
6. Record one focused action per clip with `scripts/record.sh <project-dir> <clip-name>`. Prefer several short clips over one long take.
7. Set captions and trim points with `scripts/scene.sh` or edit `project.json` directly. Keep captions concrete and short.
8. Render with `scripts/render.sh <project-dir>`. This creates a captioned H.264 MP4, VP9 WebM, WebP poster, manifest, and verification frames.
9. Inspect `checks/contact-sheet.webp` and play the complete MP4. Re-render after fixing timing, captions, cursor noise, private content, or incorrect product claims.
10. Read [references/website-delivery.md](references/website-delivery.md) before delivering website assets. Copy files only to a user-named destination.

## Commands

```bash
scripts/preflight.sh
scripts/new-video.sh sticky-notes
scripts/record.sh <project-dir> create-note
scripts/scene.sh <project-dir> create-note --in 0.8 --out 8.2 \
  --caption "Press N, click, and type"
scripts/render.sh <project-dir>
scripts/verify.sh <project-dir>
```

Use `--help` on every script for supported options. Read [references/troubleshooting.md](references/troubleshooting.md) when capture, rendering, or verification fails.

## Quality bar

- Capture the actual intended build and state its provenance in the handoff.
- Use a stable monitor, clean background, visible cursor, and Wayscriber's Input HUD when shortcuts matter.
- Use 2–4 second holds for important UI states and cut dead time aggressively.
- Keep a feature clip around 10–30 seconds and a roundup around 45–75 seconds unless the user requests otherwise.
- Verify resolution, codecs, pixel format, duration, lack of audio, poster generation, and representative frames.
- Report exact output paths, duration, dimensions, sizes, and any manual or compositor-specific validation boundary.
