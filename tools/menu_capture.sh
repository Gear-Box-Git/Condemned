#!/usr/bin/env bash
# Pictures of the menus, no GPU needed. Usage: tools/menu_capture.sh DIR [title modes players ...]
set -euo pipefail
cd "$(dirname "$0")/.."
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --resolution "${SIZE:-1280x720}" \
  --fixed-fps 60 --disable-vsync tools/menu_capture.tscn -- "$@" 2>&1 | grep -vE '^(Godot|Vulkan|$)' || true
