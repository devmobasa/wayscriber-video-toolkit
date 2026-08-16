# Arch Linux, Hyprland, and Omarchy

## Contents

- Dependencies
- Live-session preflight
- Monitor selection
- Wayscriber provenance
- Recording preparation
- Optional region capture and scripted input
- Omarchy boundaries

## Dependencies

Install the recording and post-production tools:

```bash
sudo pacman -S --needed gpu-screen-recorder ffmpeg jq grim slurp wtype
```

Run `scripts/preflight.sh` after installation. It verifies executable availability, a live Wayland/Hyprland session, monitor discovery, the focused monitor, FFmpeg codecs, and the active Wayscriber service.

GPU Screen Recorder records a named monitor directly on Wayland and uses GPU encoding. The pipeline captures H.264 into Matroska, then uses FFmpeg to normalize the footage. It deliberately omits `-a`, so raw clips contain no audio.

## Live-session preflight

Run capture scripts from a terminal inside the active graphical session. The important variables are `WAYLAND_DISPLAY`, `HYPRLAND_INSTANCE_SIGNATURE`, and `XDG_RUNTIME_DIR`. Do not export guessed values when a terminal is already attached to the correct session.

Useful read-only checks:

```bash
hyprctl version
hyprctl monitors -j | jq
hyprctl activeworkspace -j | jq
hyprctl configerrors
gpu-screen-recorder --list-monitors
gpu-screen-recorder --version
```

`hyprctl` talks synchronously to the running compositor. Query once during preflight instead of polling it during recording.

## Monitor selection

`new-video.sh` stores the currently focused monitor in `project.json`. Override it when needed:

```bash
scripts/new-video.sh sticky-notes --monitor DP-1
scripts/record.sh <project-dir> take-1 --monitor DP-1
```

Monitor names differ by machine. Always obtain them from `gpu-screen-recorder --list-monitors` or `hyprctl monitors -j`.

Fractional compositor scale does not change the recorder's physical capture resolution. The renderer normalizes that capture to the storyboard resolution.

## Wayscriber provenance

On an installed system, inspect both the service unit and process:

```bash
systemctl --user cat wayscriber.service
systemctl --user show wayscriber.service \
  -p ActiveState -p SubState -p MainPID -p ExecStart -p FragmentPath
command -v wayscriber
readlink -f "$(command -v wayscriber)"
```

Do not infer provenance from `wayscriber --version`; separate checkouts can have the same version. If filming an unreleased development build, record its checkout, commit SHA, binary path, and dirty state in `PLAN.md`.

Wayscriber normally runs in daemon mode. Use its configured compositor binding or `wayscriber --daemon-toggle` to show and hide the overlay. Do not start a second daemon over the installed one. If a development daemon must replace the installed service, make that an explicit manual setup step and restore the service afterward.

## Recording preparation

Before each take:

1. Close password managers, chats, terminals with secrets, private browser tabs, and unrelated applications on the recorded output.
2. Disable or quiet notifications. Omarchy notifications are part of the compositor surface and will be recorded.
3. Pick a simple background with sufficient contrast.
4. Reset the Wayscriber board/session to a known state.
5. Enable the Input HUD when keyboard or pointer actions need explanation.
6. Start the recorder, pause briefly, perform one scene, pause again, and press `Ctrl+C`.

The pauses create safe trim handles. Keep raw clips even after rendering until the result is approved.

## Optional region capture and scripted input

Select a physical region interactively:

```bash
geometry=$(slurp)
scripts/record.sh <project-dir> region-take --region "$geometry"
```

`wtype` can send keyboard input to the focused Wayland surface, but it does not provide complete pointer automation. Use it only after manually proving that focus and Wayscriber keyboard handling are correct:

```bash
wtype -k n
wtype "A short sticky note"
```

Do not run scripted input while another application or sensitive field might own focus.

## Omarchy boundaries

Omarchy Quattro uses user-owned Hyprland configuration under `~/.config/hypr/` and shell configuration under `~/.config/omarchy/`. The video pipeline does not edit either location.

Inspect the effective Omarchy runtime when diagnosing a command:

```bash
command -v omarchy
systemctl --user show-environment | rg '^OMARCHY_PATH='
omarchy version
```

Use `hyprctl configerrors` to confirm compositor configuration health. Do not refresh, restart, or edit the Omarchy shell merely to record a video. Never restart the shell while the session is locked.
