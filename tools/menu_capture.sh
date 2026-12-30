#!/usr/bin/env bash
# Pictures of the menus, no GPU needed. Usage: tools/menu_capture.sh DIR [title modes players ...]
# The match pages play a race first, which software Vulkan is too slow for: run them with GL=1.
set -euo pipefail
cd "$(dirname "$0")/.."
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy ${GL:+--rendering-method gl_compatibility} --resolution "${SIZE:-1280x720}" \
  --fixed-fps 60 --disable-vsync tools/menu_capture.tscn -- "$@" 2>&1 | grep -vE '^(Godot|Vulkan|$)' || true
