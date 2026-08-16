# Storyboards

## Contents

- Project structure
- `project.json` schema
- Scene authoring
- Editorial recipes
- Caption and pacing guidance

## Project structure

Create a project with `scripts/new-video.sh <slug>`. The canonical edit is `project.json`; raw footage lives in `clips/`, and generated files live in `deliverables/`, `checks/`, and `.video-work/`.

## `project.json` schema

```json
{
  "slug": "sticky-notes",
  "title": "Sticky notes in Wayscriber",
  "subtitle": "Capture an idea without leaving the canvas",
  "outro": "Draw attention to what matters",
  "url": "wayscriber.com",
  "monitor": "DP-1",
  "width": 1920,
  "height": 1080,
  "fps": 60,
  "title_duration": 2.4,
  "outro_duration": 2.0,
  "poster_time": null,
  "scenes": [
    {
      "name": "create-note",
      "file": "clips/create-note.mkv",
      "in": 0.8,
      "out": 8.2,
      "caption": "Press N, click, and type"
    }
  ]
}
```

`file` must be relative to the project and cannot escape it. `in` and `out` are seconds in the raw clip. Set `caption` to an empty string for no caption. A `null` `poster_time` selects an early frame after the title card.

`record.sh` appends a scene automatically. Use `scene.sh` to adjust it:

```bash
scripts/scene.sh <project-dir> create-note \
  --in 0.8 --out 8.2 --caption "Press N, click, and type"
```

Use `scene.sh --file clips/imported.mkv` to add footage copied into the project.

## Scene authoring

- Record one meaningful action per clip.
- Leave about one second of stillness before and after the action.
- Reset state before each take; do not depend on an earlier failed take.
- Capture pointer motion deliberately. Avoid circles, jitter, and unnecessary travel.
- Use the Input HUD for shortcuts instead of repeating every key in a caption.
- Keep raw captures silent unless narration is explicitly part of the project.

## Editorial recipes

### Single feature

Use a 2-second title card, one to three scenes, and a 2-second outro. Aim for 10–30 seconds total.

### Release roundup

Distill the release into four to six user-visible capabilities. Confirm the shortlist before filming. Group related actions into scenes and aim for 45–75 seconds.

### Website micro-demo

Skip broad context and show the interaction immediately. Prefer 8–20 seconds, a 16:9 frame, no audio, and a poster taken from the clearest product state.

## Captions and pacing

- Describe the benefit or action, not what the viewer can already see.
- Keep captions under roughly 60 characters where possible.
- Hold important end states for 2–4 seconds.
- Cut startup delay, mouse positioning, mistakes, and long pauses.
- Do not label old features as new.
- Verify install commands, shortcuts, feature gates, and release claims against the intended build.
