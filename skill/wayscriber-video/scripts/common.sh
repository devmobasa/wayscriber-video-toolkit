#!/usr/bin/env bash

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

need_command() {
    command -v "$1" >/dev/null 2>&1 || die "missing required command: $1"
}

absolute_dir() {
    local path=$1
    [[ -d "$path" ]] || die "directory does not exist: $path"
    realpath -- "$path"
}

project_file() {
    local project_dir=$1
    printf '%s/project.json\n' "$project_dir"
}

require_project() {
    local project_dir=$1
    [[ -f "$project_dir/project.json" ]] || die "project.json not found in: $project_dir"
    jq -e 'type == "object" and (.slug | type == "string") and (.scenes | type == "array")' \
        "$project_dir/project.json" >/dev/null || die "invalid project.json: $project_dir/project.json"
}

focused_monitor() {
    hyprctl activeworkspace -j 2>/dev/null | jq -er '.monitor | select(length > 0)' 2>/dev/null \
        || hyprctl monitors -j 2>/dev/null | jq -er '.[] | select(.focused == true) | .name' 2>/dev/null \
        || return 1
}

monitor_exists() {
    local requested=$1
    gpu-screen-recorder --list-monitors 2>/dev/null | cut -d'|' -f1 | grep -Fx -- "$requested" >/dev/null
}

safe_slug() {
    [[ "$1" =~ ^[a-z0-9][a-z0-9-]*$ ]]
}

json_replace() {
    local target=$1
    local temp_file
    temp_file=$(mktemp "${target}.tmp.XXXXXX")
    cat >"$temp_file"
    mv -- "$temp_file" "$target"
}
