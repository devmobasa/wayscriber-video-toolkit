#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=common.sh
source "$script_dir/common.sh"

show_help() {
    cat <<'EOF'
Usage: new-video.sh SLUG [--root DIR] [--monitor NAME] [--width PX] [--height PX] [--fps N]

Create a new out-of-repository video project and print its absolute path.
EOF
}

(($# >= 1)) || { show_help >&2; exit 1; }
slug=$1
shift
safe_slug "$slug" || die "slug must contain lowercase letters, digits, and hyphens"

data_root="${XDG_DATA_HOME:-$HOME/.local/share}/wayscriber-video/runs"
monitor=""
width=1920
height=1080
fps=60

while (($#)); do
    case "$1" in
        --root) (($# >= 2)) || die "--root requires a value"; data_root=$2; shift 2 ;;
        --monitor) (($# >= 2)) || die "--monitor requires a value"; monitor=$2; shift 2 ;;
        --width) (($# >= 2)) || die "--width requires a value"; width=$2; shift 2 ;;
        --height) (($# >= 2)) || die "--height requires a value"; height=$2; shift 2 ;;
        --fps) (($# >= 2)) || die "--fps requires a value"; fps=$2; shift 2 ;;
        -h|--help) show_help; exit 0 ;;
        *) die "unknown argument: $1" ;;
    esac
done

[[ "$width" =~ ^[0-9]+$ && "$height" =~ ^[0-9]+$ && "$fps" =~ ^[0-9]+$ ]] || die "width, height, and fps must be integers"
((width > 0 && height > 0 && fps > 0)) || die "width, height, and fps must be positive"
((width % 2 == 0 && height % 2 == 0)) || die "width and height must be even"

need_command jq
need_command hyprctl
need_command gpu-screen-recorder
if [[ -z "$monitor" ]]; then
    monitor=$(focused_monitor) || die "could not resolve focused monitor; pass --monitor"
fi
monitor_exists "$monitor" || die "unknown recorder monitor: $monitor"

mkdir -p -- "$data_root"
data_root=$(realpath -- "$data_root")
project_dir="$data_root/$slug"
repository_root=$(realpath -- "$script_dir/../../..")
if [[ -f "$repository_root/AGENTS.md" && -f "$repository_root/install.sh" && "$project_dir" == "$repository_root/"* ]]; then
    die "project directory must be outside the wayscriber-video repository: $project_dir"
fi
[[ ! -e "$project_dir" ]] || die "project already exists: $project_dir"
mkdir -p -- "$project_dir/clips" "$project_dir/deliverables" "$project_dir/checks" "$project_dir/.video-work"

jq -n \
    --arg slug "$slug" \
    --arg title "Wayscriber — ${slug//-/ }" \
    --arg monitor "$monitor" \
    --argjson width "$width" \
    --argjson height "$height" \
    --argjson fps "$fps" \
    '{version:1,slug:$slug,title:$title,subtitle:"",outro:"Draw attention to what matters",url:"wayscriber.com",monitor:$monitor,width:$width,height:$height,fps:$fps,title_duration:2.4,outro_duration:2.0,poster_time:null,scenes:[]}' \
    >"$project_dir/project.json"

cat >"$project_dir/PLAN.md" <<EOF
# $slug

## Scope

- Audience:
- One-sentence promise:
- Target duration:
- Intended destination:

## Product provenance

- Checkout or installed package:
- Commit/package version:
- Binary path:
- Dirty state:

## Scenes

1. Opening product state
2. One focused action
3. Clear result

## Recording checklist

- [ ] Private windows and notifications removed
- [ ] Correct monitor selected: $monitor
- [ ] Wayscriber build provenance recorded
- [ ] Board/session reset
- [ ] Input HUD decision made
- [ ] Website/release claims verified
EOF

printf '%s\n' "$project_dir"
