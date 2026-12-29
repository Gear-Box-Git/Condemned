#!/usr/bin/env bash
# Screenshots of a bot race. Usage: tools/capture.sh DIR [--at=4,8] [--mask=1] [...]
# Works without a GPU through Mesa's software Vulkan. SIZE and FPS can be overridden.
set -euo pipefail
cd "$(dirname "$0")/.."
dir=$1
shift
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy \
  --resolution "${SIZE:-1280x720}" --fixed-fps "${FPS:-20}" --disable-vsync \
  -- --bots --shots="$dir" "$@" 2>&1 | grep -vE '^(Godot|Vulkan|$)' || true
