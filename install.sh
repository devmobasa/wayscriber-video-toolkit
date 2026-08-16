#!/usr/bin/env bash
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source_skill="$repo_dir/skill/wayscriber-video"
skills_dir="${CODEX_HOME:-$HOME/.codex}/skills"
target="$skills_dir/wayscriber-video"

mkdir -p -- "$skills_dir"

if [[ -L "$target" ]]; then
    current_target=$(readlink -f -- "$target")
    if [[ "$current_target" == "$source_skill" ]]; then
        printf 'Wayscriber Video skill already installed: %s\n' "$target"
        exit 0
    fi
fi

if [[ -e "$target" || -L "$target" ]]; then
    printf 'Refusing to replace existing skill path: %s\n' "$target" >&2
    printf 'Move it aside explicitly, then run this installer again.\n' >&2
    exit 1
fi

ln -s -- "$source_skill" "$target"
printf 'Installed Wayscriber Video skill: %s -> %s\n' "$target" "$source_skill"
