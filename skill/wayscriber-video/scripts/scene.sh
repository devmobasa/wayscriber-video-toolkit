#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=common.sh
source "$script_dir/common.sh"

show_help() {
    cat <<'EOF'
Usage: scene.sh PROJECT_DIR SCENE_NAME [--file RELATIVE_PATH] [--in SEC] [--out SEC] [--caption TEXT]

Add or update a scene in project.json. The clip must stay inside the project.
EOF
}

(($# >= 2)) || { show_help >&2; exit 1; }
project_dir=$(absolute_dir "$1")
scene_name=$2
shift 2
require_project "$project_dir"
safe_slug "$scene_name" || die "scene name must contain lowercase letters, digits, and hyphens"

scene_file=""
in_point=""
out_point=""
caption=""
caption_set=false
while (($#)); do
    case "$1" in
        --file) (($# >= 2)) || die "--file requires a value"; scene_file=$2; shift 2 ;;
        --in) (($# >= 2)) || die "--in requires a value"; in_point=$2; shift 2 ;;
        --out) (($# >= 2)) || die "--out requires a value"; out_point=$2; shift 2 ;;
        --caption) (($# >= 2)) || die "--caption requires a value"; caption=$2; caption_set=true; shift 2 ;;
        -h|--help) show_help; exit 0 ;;
        *) die "unknown argument: $1" ;;
    esac
done

for value in "$in_point" "$out_point"; do
    [[ -z "$value" || "$value" =~ ^[0-9]+([.][0-9]+)?$ ]] || die "trim values must be seconds"
done

existing=$(jq -c --arg name "$scene_name" '.scenes[]? | select(.name == $name)' "$project_dir/project.json")
if [[ -z "$existing" && -z "$scene_file" ]]; then
    scene_file="clips/$scene_name.mkv"
fi
if [[ -n "$existing" && -z "$scene_file" ]]; then
    scene_file=$(jq -r '.file' <<<"$existing")
fi

[[ "$scene_file" != /* && "$scene_file" != ../* && "$scene_file" != *'/../'* ]] || die "scene file must stay inside the project"
resolved_file=$(realpath -m -- "$project_dir/$scene_file")
[[ "$resolved_file" == "$project_dir/"* ]] || die "scene file escapes the project"
[[ -f "$resolved_file" ]] || die "scene file does not exist: $resolved_file"

duration=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$resolved_file")
[[ -n "$in_point" ]] || in_point=$(jq -r '.in // 0' <<<"${existing:-{}}")
[[ -n "$out_point" ]] || out_point=$(jq -r --argjson duration "$duration" '.out // $duration' <<<"${existing:-{}}")
if ! $caption_set; then
    caption=$(jq -r '.caption // ""' <<<"${existing:-{}}")
fi

awk -v start="$in_point" -v end="$out_point" -v duration="$duration" 'BEGIN { exit !(start >= 0 && end > start && end <= duration + 0.05) }' \
    || die "invalid trim range ${in_point}-${out_point} for ${duration}s clip"

jq \
    --arg name "$scene_name" \
    --arg file "$scene_file" \
    --argjson in "$in_point" \
    --argjson out "$out_point" \
    --arg caption "$caption" \
    'if any(.scenes[]; .name == $name) then
       .scenes |= map(if .name == $name then . + {file:$file,in:$in,out:$out,caption:$caption} else . end)
     else
       .scenes += [{name:$name,file:$file,in:$in,out:$out,caption:$caption}]
     end' "$project_dir/project.json" | json_replace "$project_dir/project.json"

printf 'Scene saved: %s (%0.2f-%0.2fs)\n' "$scene_name" "$in_point" "$out_point"
