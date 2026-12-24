#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
out="$PWD/build/pv"
mkdir -p "$out"
touch "$out/.gdignore"
# project.godot の window_width_override（1280×720）は --resolution より勝つので、録る間だけ override.cfg で 1920×1080 にする。
[[ -e override.cfg ]] && { echo "override.cfg already exists; remove it first" >&2; exit 1; }
# Autoload が設定を読む前に、Godot の user:// をプレイヤーの保存先から分ける。
home="$(mktemp -d)"
trap 'rm -f override.cfg; rm -rf "$home"' EXIT
export HOME="$home" XDG_DATA_HOME="$home/.local/share"
godot --headless --path . --import
rm -f "$out"/frame[0-9]*.png "$out/frame.wav" "$out/firestarting_pv.mp4"
printf '[display]\n\nwindow/size/window_width_override=1920\nwindow/size/window_height_override=1080\n' > override.cfg
godot --path . --windowed --fixed-fps 60 --disable-vsync \
    --write-movie "$out/frame.png" res://tools/pv/PvDirector.tscn
rm -f override.cfg
frames=("$out"/frame[0-9]*.png)
[[ ${#frames[@]} == 3600 ]] || { echo "Expected 3600 frames, got ${#frames[@]}" >&2; exit 1; }
ffmpeg -y -framerate 60 -pattern_type glob -i "$out/frame[0-9]*.png" -i "$out/frame.wav" \
    -c:v libx264 -crf 16 -pix_fmt yuv420p -c:a aac -movflags +faststart "$out/firestarting_pv.mp4"
