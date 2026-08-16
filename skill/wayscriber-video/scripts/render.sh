#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=common.sh
source "$script_dir/common.sh"

show_help() {
    cat <<'EOF'
Usage: render.sh PROJECT_DIR [--force] [--mp4-only]

Render title/outro cards, trimmed captioned scenes, MP4, WebM, poster, and checks.
--force replaces only the known deliverables for this project's slug.
EOF
}

(($# >= 1)) || { show_help >&2; exit 1; }
project_dir=$(absolute_dir "$1")
shift
require_project "$project_dir"
force=false
mp4_only=false
while (($#)); do
    case "$1" in
        --force) force=true; shift ;;
        --mp4-only) mp4_only=true; shift ;;
        -h|--help) show_help; exit 0 ;;
        *) die "unknown argument: $1" ;;
    esac
done

for command_name in ffmpeg ffprobe jq realpath sha256sum; do need_command "$command_name"; done

project_json="$project_dir/project.json"
slug=$(jq -er '.slug' "$project_json")
safe_slug "$slug" || die "invalid project slug"
title=$(jq -er '.title' "$project_json")
subtitle=$(jq -er '.subtitle // ""' "$project_json")
outro=$(jq -er '.outro // ""' "$project_json")
url=$(jq -er '.url // "wayscriber.com"' "$project_json")
width=$(jq -er '.width' "$project_json")
height=$(jq -er '.height' "$project_json")
fps=$(jq -er '.fps' "$project_json")
title_duration=$(jq -er '.title_duration // 2.4' "$project_json")
outro_duration=$(jq -er '.outro_duration // 2.0' "$project_json")
scene_count=$(jq -er '.scenes | length' "$project_json")
((scene_count > 0)) || die "project has no scenes"
[[ "$width" =~ ^[0-9]+$ && "$height" =~ ^[0-9]+$ && "$fps" =~ ^[0-9]+$ ]] || die "width, height, and fps must be integers"
((width > 0 && height > 0 && fps > 0 && width % 2 == 0 && height % 2 == 0)) || die "invalid render geometry"

deliverables="$project_dir/deliverables"
checks="$project_dir/checks"
work_root="$project_dir/.video-work"
mkdir -p -- "$deliverables" "$checks" "$work_root"
mp4="$deliverables/$slug.mp4"
webm="$deliverables/$slug.webm"
poster="$deliverables/poster-$slug.webp"
manifest="$deliverables/manifest.json"

known_outputs=("$mp4" "$webm" "$poster" "$manifest")
for output in "${known_outputs[@]}"; do
    if [[ -e "$output" ]] && ! $force; then
        die "deliverable exists: $output (use --force to replace known outputs)"
    fi
done
if $force; then
    for output in "${known_outputs[@]}"; do
        [[ ! -e "$output" ]] || rm -- "$output"
    done
fi

work_dir=$(mktemp -d "$work_root/render.XXXXXX")
cleanup_work_dir() {
    rm -rf -- "$work_dir"
}
trap cleanup_work_dir EXIT

printf '%s' "$title" >"$work_dir/title.txt"
printf '%s' "$subtitle" >"$work_dir/subtitle.txt"
printf '%s' "$outro" >"$work_dir/outro.txt"
printf '%s' "$url" >"$work_dir/url.txt"

card_common="font='Sans':fontcolor=white:text_align=C:fix_bounds=true"
(
    cd -- "$work_dir"
    ffmpeg -hide_banner -loglevel error -y \
        -f lavfi -i "color=c=0x111318:s=${width}x${height}:r=${fps}:d=${title_duration}" \
        -vf "drawbox=x=0:y=0:w=24:h=ih:color=0x4ade80:t=fill,drawtext=${card_common}:textfile=title.txt:fontsize=h/13:x=(w-text_w)/2:y=h*0.40-text_h,drawtext=${card_common}:fontcolor=0xb8c0cc:textfile=subtitle.txt:fontsize=h/30:x=(w-text_w)/2:y=h*0.57" \
        -an -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -r "$fps" title.mp4
)

segments=(title.mp4)
for ((index = 0; index < scene_count; index++)); do
    scene=$(jq -c ".scenes[$index]" "$project_json")
    scene_name=$(jq -er '.name' <<<"$scene")
    scene_file=$(jq -er '.file' <<<"$scene")
    in_point=$(jq -er '.in // 0' <<<"$scene")
    out_point=$(jq -er '.out' <<<"$scene")
    caption=$(jq -er '.caption // ""' <<<"$scene")
    [[ "$scene_file" != /* && "$scene_file" != ../* && "$scene_file" != *'/../'* ]] || die "scene $scene_name escapes the project"
    source_file=$(realpath -m -- "$project_dir/$scene_file")
    [[ "$source_file" == "$project_dir/"* && -f "$source_file" ]] || die "missing scene file: $scene_file"
    awk -v start="$in_point" -v end="$out_point" 'BEGIN { exit !(start >= 0 && end > start) }' || die "invalid trim range in scene: $scene_name"

    segment=$(printf 'scene-%03d.mp4' "$index")
    caption_file=$(printf 'caption-%03d.txt' "$index")
    printf '%s' "$caption" >"$work_dir/$caption_file"
    video_filter="scale=${width}:${height}:force_original_aspect_ratio=decrease:flags=lanczos,pad=${width}:${height}:(ow-iw)/2:(oh-ih)/2:color=0x111318,fps=${fps},setsar=1,format=yuv420p"
    if [[ -n "$caption" ]]; then
        video_filter+=",drawbox=x=0:y=ih-ih/6:w=iw:h=ih/6:color=black@0.58:t=fill,drawtext=font='Sans':fontcolor=white:textfile=${caption_file}:fontsize=h/28:x=(w-text_w)/2:y=h-h/12-text_h/2:fix_bounds=true"
    fi
    (
        cd -- "$work_dir"
        ffmpeg -hide_banner -loglevel error -y -ss "$in_point" -to "$out_point" -i "$source_file" \
            -vf "$video_filter" -an -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -r "$fps" "$segment"
    )
    segments+=("$segment")
done

(
    cd -- "$work_dir"
    ffmpeg -hide_banner -loglevel error -y \
        -f lavfi -i "color=c=0x111318:s=${width}x${height}:r=${fps}:d=${outro_duration}" \
        -vf "drawbox=x=0:y=ih-24:w=iw:h=24:color=0x4ade80:t=fill,drawtext=${card_common}:textfile=outro.txt:fontsize=h/15:x=(w-text_w)/2:y=h*0.40-text_h,drawtext=${card_common}:fontcolor=0x4ade80:textfile=url.txt:fontsize=h/27:x=(w-text_w)/2:y=h*0.58" \
        -an -c:v libx264 -preset slow -crf 18 -pix_fmt yuv420p -r "$fps" outro.mp4
)
segments+=(outro.mp4)

{
    printf 'ffconcat version 1.0\n'
    for segment in "${segments[@]}"; do printf "file '%s'\n" "$segment"; done
} >"$work_dir/concat.txt"

(
    cd -- "$work_dir"
    ffmpeg -hide_banner -loglevel error -y -f concat -safe 1 -i concat.txt -c copy -an -movflags +faststart "$mp4"
)

if ! $mp4_only; then
    ffmpeg -hide_banner -loglevel error -y -i "$mp4" -an -c:v libvpx-vp9 -b:v 0 -crf 32 -deadline good -cpu-used 2 -row-mt 1 -threads "$(nproc)" "$webm"
fi

poster_time=$(jq -r '.poster_time // empty' "$project_json")
if [[ -z "$poster_time" ]]; then
    poster_time=$(awk -v title="$title_duration" 'BEGIN { printf "%.3f", title + 0.75 }')
fi
ffmpeg -hide_banner -loglevel error -y -ss "$poster_time" -i "$mp4" -frames:v 1 -c:v libwebp -quality 88 "$poster"

"$script_dir/verify.sh" "$project_dir" $( $mp4_only && printf '%s' '--mp4-only' )

mp4_info=$(ffprobe -v error -show_entries format=duration,size -of json "$mp4")
mp4_sha=$(sha256sum "$mp4" | cut -d' ' -f1)
webm_sha=""
[[ ! -f "$webm" ]] || webm_sha=$(sha256sum "$webm" | cut -d' ' -f1)
jq -n \
    --arg slug "$slug" \
    --arg mp4 "$(basename -- "$mp4")" \
    --arg webm "$( [[ -f "$webm" ]] && basename -- "$webm" || true )" \
    --arg poster "$(basename -- "$poster")" \
    --arg mp4_sha256 "$mp4_sha" \
    --arg webm_sha256 "$webm_sha" \
    --argjson media "$mp4_info" \
    '{slug:$slug,mp4:$mp4,webm:$webm,poster:$poster,mp4_sha256:$mp4_sha256,webm_sha256:$webm_sha256,media:$media}' >"$manifest"

printf 'Rendered:\n  %s\n' "$mp4"
[[ ! -f "$webm" ]] || printf '  %s\n' "$webm"
printf '  %s\n  %s\n' "$poster" "$checks/contact-sheet.webp"
