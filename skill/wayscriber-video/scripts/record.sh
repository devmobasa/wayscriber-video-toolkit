#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=common.sh
source "$script_dir/common.sh"

show_help() {
    cat <<'EOF'
Usage: record.sh PROJECT_DIR CLIP_NAME [options]

Options:
  --monitor NAME       Capture a named monitor instead of project default
  --region WxH+X+Y     Capture a physical Wayland region
  --fps N              Capture frame rate (default: project fps)
  --duration SECONDS   Stop automatically after this duration
  --no-cursor          Hide the cursor

Without --duration, press Ctrl+C to finish the take.
EOF
}

(($# >= 2)) || { show_help >&2; exit 1; }
project_dir=$(absolute_dir "$1")
clip_name=$2
shift 2
require_project "$project_dir"
safe_slug "$clip_name" || die "clip name must contain lowercase letters, digits, and hyphens"

monitor=$(jq -er '.monitor' "$project_dir/project.json")
fps=$(jq -er '.fps' "$project_dir/project.json")
region=""
duration=""
cursor=yes

while (($#)); do
    case "$1" in
        --monitor) (($# >= 2)) || die "--monitor requires a value"; monitor=$2; shift 2 ;;
        --region) (($# >= 2)) || die "--region requires a value"; region=$2; shift 2 ;;
        --fps) (($# >= 2)) || die "--fps requires a value"; fps=$2; shift 2 ;;
        --duration) (($# >= 2)) || die "--duration requires a value"; duration=$2; shift 2 ;;
        --no-cursor) cursor=no; shift ;;
        -h|--help) show_help; exit 0 ;;
        *) die "unknown argument: $1" ;;
    esac
done

[[ "$fps" =~ ^[0-9]+$ ]] || die "fps must be an integer"
[[ -z "$duration" || "$duration" =~ ^[0-9]+([.][0-9]+)?$ ]] || die "duration must be seconds"
if [[ -n "$region" ]]; then
    [[ "$region" =~ ^[0-9]+x[0-9]+[+][0-9]+[+][0-9]+$ ]] || die "region must be WxH+X+Y"
fi

"$script_dir/preflight.sh" --monitor "$monitor" >/dev/null

output="$project_dir/clips/$clip_name.mkv"
[[ ! -e "$output" ]] || die "clip already exists: $output"

capture_target=$monitor
capture_args=()
if [[ -n "$region" ]]; then
    capture_target=region
    capture_args=(-region "$region")
fi

recorder=(gpu-screen-recorder -w "$capture_target" "${capture_args[@]}" -f "$fps" -k h264 -c mkv -q very_high -bm qp -tune quality -fm cfr -cr limited -cursor "$cursor" -encoder gpu -fallback-cpu-encoding yes -exclude-metadata yes -o "$output")

printf 'Recording %s at %s fps to:\n%s\n' "$capture_target" "$fps" "$output"
if [[ -z "$duration" ]]; then
    printf 'Press Ctrl+C to stop and finalize the clip.\n'
    set +e
    "${recorder[@]}"
    recorder_status=$?
    set -e
    ((recorder_status == 0 || recorder_status == 130)) || die "recorder exited with status $recorder_status; partial file preserved at $output"
else
    printf 'Timed capture: %s seconds.\n' "$duration"
    recorder+=( -write-first-frame-ts yes )
    recorder_pid=""
    stop_timed_recorder() {
        if [[ -n "$recorder_pid" ]] && kill -0 "$recorder_pid" 2>/dev/null; then
            kill -INT "$recorder_pid" 2>/dev/null || true
            wait "$recorder_pid" 2>/dev/null || true
        fi
    }
    trap stop_timed_recorder INT TERM EXIT
    set +e
    "${recorder[@]}" &
    recorder_pid=$!
    first_frame_file="${output}.ts"
    ready=false
    for ((attempt = 0; attempt < 200; attempt++)); do
        if [[ -s "$first_frame_file" ]]; then
            ready=true
            break
        fi
        if ! kill -0 "$recorder_pid" 2>/dev/null; then
            break
        fi
        sleep 0.05
    done
    if ! $ready; then
        stop_timed_recorder
        wait "$recorder_pid" 2>/dev/null || true
        recorder_status=1
    else
        sleep "$duration"
        kill -INT "$recorder_pid" 2>/dev/null || true
        wait "$recorder_pid"
        recorder_status=$?
    fi
    recorder_pid=""
    trap - INT TERM EXIT
    set -e
    [[ ! -e "$first_frame_file" ]] || rm -- "$first_frame_file"
    ((recorder_status == 0 || recorder_status == 130)) || die "recorder exited with status $recorder_status; partial file preserved at $output"
fi

[[ -s "$output" ]] || die "recorder produced no clip: $output"
clip_duration=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$output")

if jq -e --arg name "$clip_name" '.scenes[] | select(.name == $name)' "$project_dir/project.json" >/dev/null; then
    printf 'Clip finalized; scene already exists in project.json.\n'
else
    jq \
        --arg name "$clip_name" \
        --arg file "clips/$clip_name.mkv" \
        --argjson out "$clip_duration" \
        '.scenes += [{name:$name,file:$file,in:0,out:$out,caption:""}]' \
        "$project_dir/project.json" | json_replace "$project_dir/project.json"
fi

printf 'Clip finalized: %s (%0.2fs)\n' "$output" "$clip_duration"
