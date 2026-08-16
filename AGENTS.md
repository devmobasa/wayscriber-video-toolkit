# AGENTS.md

## Scope

- This repository owns the Wayscriber video-production workflow and its installable Codex skill.
- It is independent from the Wayscriber application and website repositories.
- Do not copy product source, private recordings, machine configuration, or generated media into this repository.

## Structure

- `skill/wayscriber-video/SKILL.md` is the agent workflow entrypoint.
- `skill/wayscriber-video/scripts/` contains the executable capture and render pipeline.
- `skill/wayscriber-video/references/` contains platform, storyboard, delivery, and troubleshooting guidance.
- `tests/test.sh` is the end-to-end synthetic media test.

## Safety

- Keep capture silent unless the user explicitly requests audio.
- Never start a live desktop recording from an automated test.
- Refuse to overwrite raw clips and existing projects.
- Limit `--force` replacement to known generated deliverables.
- Do not publish, upload, or copy media to another repository without explicit authorization.

## Validation

- Run `bash -n` over all shell scripts.
- Run `./tests/test.sh` after script or render changes.
- Run the Codex skill creator's `quick_validate.py` against `skill/wayscriber-video` after skill metadata changes.
- For capture changes, run a short timed recording only with explicit permission and verify it with `ffprobe`.
