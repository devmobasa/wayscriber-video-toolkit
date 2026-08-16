#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=common.sh
source "$script_dir/common.sh"

show_help() {
    cat <<'EOF'
Usage: verify.sh PROJECT_DIR [--mp4-only]

Verify deliverable codecs, dimensions, duration, lack of audio, and spot frames.
EOF
}

(($# >= 1)) || { show_help >&2; exit 1; }
project_dir=$(absolute_dir "$1")
shift
require_project "$project_dir"
mp4_only=false
while (($#)); do
    case "$1" in
        --mp4-only) mp4_only=true; shift ;;
        -h|--help) show_help; exit 0 ;;
        *) die "unknown argument: $1" ;;
    esac
done

for command_name in ffmpeg ffprobe jq; do need_command "$command_name"; done
slug=$(jq -er '.slug' "$project_dir/project.json")
width=$(jq -er '.width' "$project_dir/project.json")
height=$(jq -er '.height' "$project_dir/project.json")
mp4="$project_dir/deliverables/$slug.mp4"
webm="$project_dir/deliverables/$slug.webm"
poster="$project_dir/deliverables/poster-$slug.webp"
checks="$project_dir/checks"
mkdir -p -- "$checks"

[[ -s "$mp4" ]] || die "missing MP4: $mp4"
[[ -s "$poster" ]] || die "missing poster: $poster"
if ! $mp4_only; then [[ -s "$webm" ]] || die "missing WebM: $webm"; fi

probe_video() {
    ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,pix_fmt,r_frame_rate:format=duration,size -of json "$1"
}

mp4_info=$(probe_video "$mp4")
[[ $(jq -r '.streams[0].codec_name' <<<"$mp4_info") == h264 ]] || die "MP4 is not H.264"
[[ $(jq -r '.streams[0].width' <<<"$mp4_info") == "$width" ]] || die "MP4 width mismatch"
[[ $(jq -r '.streams[0].height' <<<"$mp4_info") == "$height" ]] || die "MP4 height mismatch"
[[ $(jq -r '.streams[0].pix_fmt' <<<"$mp4_info") == yuv420p ]] || die "MP4 pixel format is not yuv420p"
audio_count=$(ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$mp4" | wc -l)
((audio_count == 0)) || die "MP4 unexpectedly contains audio"

webm_info=null
if ! $mp4_only; then
    webm_info=$(probe_video "$webm")
    [[ $(jq -r '.streams[0].codec_name' <<<"$webm_info") == vp9 ]] || die "WebM is not VP9"
    [[ $(jq -r '.streams[0].width' <<<"$webm_info") == "$width" ]] || die "WebM width mismatch"
    [[ $(jq -r '.streams[0].height' <<<"$webm_info") == "$height" ]] || die "WebM height mismatch"
    webm_audio=$(ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$webm" | wc -l)
    ((webm_audio == 0)) || die "WebM unexpectedly contains audio"
fi

duration=$(jq -r '.format.duration' <<<"$mp4_info")
for percent in 20 50 80; do
    timestamp=$(awk -v duration="$duration" -v percent="$percent" 'BEGIN { printf "%.3f", duration * percent / 100 }')
    ffmpeg -hide_banner -loglevel error -y -ss "$timestamp" -i "$mp4" -frames:v 1 "$checks/check-$percent.png"
done
ffmpeg -hide_banner -loglevel error -y \
    -i "$checks/check-20.png" -i "$checks/check-50.png" -i "$checks/check-80.png" \
    -filter_complex 'hstack=inputs=3' -frames:v 1 -c:v libwebp -quality 85 "$checks/contact-sheet.webp"

jq -n \
    --arg checked_at "$(date --iso-8601=seconds)" \
    --argjson mp4 "$mp4_info" \
    --argjson webm "$webm_info" \
    --arg poster "$poster" \
    --arg contact_sheet "$checks/contact-sheet.webp" \
    '{checked_at:$checked_at,mp4:$mp4,webm:$webm,poster:$poster,contact_sheet:$contact_sheet,audio_streams:0,status:"passed"}' \
    >"$checks/verification.json"

printf 'Verification passed: %0.2fs, %sx%s, H.264%s, silent\n' \
    "$duration" "$width" "$height" "$( $mp4_only && printf '' || printf ' + VP9' )"
