#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=common.sh
source "$script_dir/common.sh"

show_help() {
    cat <<'EOF'
Usage: preflight.sh [--monitor NAME] [--json]

Inspect the live Wayland/Hyprland recording environment without changing it.
EOF
}

requested_monitor=""
json_output=false
while (($#)); do
    case "$1" in
        --monitor)
            (($# >= 2)) || die "--monitor requires a value"
            requested_monitor=$2
            shift 2
            ;;
        --json) json_output=true; shift ;;
        -h|--help) show_help; exit 0 ;;
        *) die "unknown argument: $1" ;;
    esac
done

for command_name in gpu-screen-recorder ffmpeg ffprobe jq hyprctl realpath; do
    need_command "$command_name"
done

[[ "${XDG_SESSION_TYPE:-}" == "wayland" ]] || die "XDG_SESSION_TYPE is not wayland"
[[ -n "${WAYLAND_DISPLAY:-}" ]] || die "WAYLAND_DISPLAY is not set"
[[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] || die "HYPRLAND_INSTANCE_SIGNATURE is not set"

if [[ -z "$requested_monitor" ]]; then
    requested_monitor=$(focused_monitor) || die "could not resolve the focused monitor"
fi
monitor_exists "$requested_monitor" || die "GPU Screen Recorder cannot see monitor: $requested_monitor"

hypr_version=$(hyprctl version | sed -n '1p')
recorder_version=$(gpu-screen-recorder --version 2>&1 | sed -n '1p')
ffmpeg_version=$(ffmpeg -version | sed -n '1p')
monitor_json=$(hyprctl monitors -j | jq -c --arg name "$requested_monitor" '.[] | select(.name == $name) | {name,width,height,refreshRate,scale,focused,x,y}')
[[ -n "$monitor_json" ]] || die "Hyprland cannot describe monitor: $requested_monitor"

encoders=$(ffmpeg -hide_banner -encoders 2>/dev/null)
for encoder in libx264 libvpx-vp9; do
    rg -q "[[:space:]]${encoder}[[:space:]]" <<<"$encoders" || die "FFmpeg encoder unavailable: $encoder"
done

wayscriber_path=$(command -v wayscriber 2>/dev/null || true)
wayscriber_real=""
[[ -n "$wayscriber_path" ]] && wayscriber_real=$(readlink -f -- "$wayscriber_path")
service_state=$(systemctl --user is-active wayscriber.service 2>/dev/null || true)
service_exec=$(systemctl --user show wayscriber.service -p ExecStart --value 2>/dev/null || true)
config_errors=$(hyprctl configerrors 2>/dev/null || true)

if $json_output; then
    jq -n \
        --arg session_type "${XDG_SESSION_TYPE:-}" \
        --arg desktop "${XDG_CURRENT_DESKTOP:-}" \
        --arg wayland_display "${WAYLAND_DISPLAY:-}" \
        --arg hyprland "$hypr_version" \
        --arg recorder "$recorder_version" \
        --arg ffmpeg "$ffmpeg_version" \
        --argjson monitor "$monitor_json" \
        --arg wayscriber "$wayscriber_real" \
        --arg service_state "$service_state" \
        --arg service_exec "$service_exec" \
        --arg config_errors "$config_errors" \
        '{session_type:$session_type,desktop:$desktop,wayland_display:$wayland_display,hyprland:$hyprland,recorder:$recorder,ffmpeg:$ffmpeg,monitor:$monitor,wayscriber_binary:$wayscriber,wayscriber_service:{state:$service_state,exec:$service_exec},hyprland_config_errors:$config_errors}'
    exit 0
fi

printf 'Session:           %s / %s (%s)\n' "${XDG_SESSION_TYPE:-}" "${XDG_CURRENT_DESKTOP:-unknown}" "${WAYLAND_DISPLAY:-unknown}"
printf 'Hyprland:          %s\n' "$hypr_version"
printf 'Recorder:          %s\n' "$recorder_version"
printf 'FFmpeg:            %s\n' "$ffmpeg_version"
printf 'Capture monitor:   %s\n' "$(jq -r '"\(.name) \(.width)x\(.height) @ \(.refreshRate)Hz scale \(.scale)"' <<<"$monitor_json")"
printf 'Wayscriber binary: %s\n' "${wayscriber_real:-not found}"
printf 'Wayscriber service:%s\n' " ${service_state:-not installed}"
[[ -n "$service_exec" ]] && printf 'Service command:    %s\n' "$service_exec"
if [[ -n "$config_errors" ]]; then
    printf 'Hyprland errors:\n%s\n' "$config_errors"
else
    printf 'Hyprland errors:   none\n'
fi
printf 'Preflight passed.\n'
