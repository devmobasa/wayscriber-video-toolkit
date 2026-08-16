#!/usr/bin/env bash
set -euo pipefail

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
scripts_dir="$repo_dir/skill/wayscriber-video/scripts"

for script in "$repo_dir/install.sh" "$scripts_dir"/*.sh; do
    bash -n "$script"
done

test_root=$(mktemp -d)
trap 'rm -rf -- "$test_root"' EXIT

fake_bin="$test_root/bin"
mkdir -p -- "$fake_bin"
cat >"$fake_bin/hyprctl" <<'EOF'
#!/usr/bin/env bash
case "$1" in
    activeworkspace) printf '%s\n' '{"monitor":"TEST-1"}' ;;
    monitors) printf '%s\n' '[{"name":"TEST-1","focused":true}]' ;;
    *) exit 1 ;;
esac
EOF
cat >"$fake_bin/gpu-screen-recorder" <<'EOF'
#!/usr/bin/env bash
if [[ "$1" == "--list-monitors" ]]; then printf '%s\n' 'TEST-1|320x180'; else exit 1; fi
EOF
chmod +x "$fake_bin/hyprctl" "$fake_bin/gpu-screen-recorder"

if PATH="$fake_bin:$PATH" "$scripts_dir/new-video.sh" forbidden-project --root "$repo_dir" --width 320 --height 180 --fps 5 >/dev/null 2>&1; then
    printf 'new-video.sh unexpectedly created a project inside the repository\n' >&2
    exit 1
fi
test ! -e "$repo_dir/forbidden-project"

project_dir=$(PATH="$fake_bin:$PATH" "$scripts_dir/new-video.sh" smoke-test --root "$test_root/projects" --width 320 --height 180 --fps 5)
jq '.title = "Wayscriber Video" | .subtitle = "Pipeline smoke test" | .title_duration = 0.4 | .outro_duration = 0.4' \
    "$project_dir/project.json" >"$project_dir/project.json.tmp"
mv -- "$project_dir/project.json.tmp" "$project_dir/project.json"

ffmpeg -hide_banner -loglevel error -y -f lavfi -i 'testsrc2=size=320x180:rate=5:duration=1.2' \
    -an -c:v libx264 -pix_fmt yuv420p "$project_dir/clips/action.mkv"
"$scripts_dir/scene.sh" "$project_dir" action --in 0.1 --out 1.0 --caption "Real application footage goes here"
"$scripts_dir/render.sh" "$project_dir"

test -s "$project_dir/deliverables/smoke-test.mp4"
test -s "$project_dir/deliverables/smoke-test.webm"
test -s "$project_dir/deliverables/poster-smoke-test.webp"
test -s "$project_dir/checks/contact-sheet.webp"
jq -e '.status == "passed" and .audio_streams == 0' "$project_dir/checks/verification.json" >/dev/null
test -z "$(find "$project_dir/.video-work" -mindepth 1 -print -quit)"

"$scripts_dir/render.sh" "$project_dir" --force --mp4-only >/dev/null
test -s "$project_dir/deliverables/smoke-test.mp4"
test ! -e "$project_dir/deliverables/smoke-test.webm"
jq -e '.webm == "" and .webm_sha256 == ""' "$project_dir/deliverables/manifest.json" >/dev/null

printf 'Repository smoke test passed.\n'
