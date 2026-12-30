#!/usr/bin/env bash
# Map select pictures. Usage: tools/make_preview.sh old_town [last_ride ...] [--pitch=42] [--fill=1.0]
set -euo pipefail
cd "$(dirname "$0")/.."
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --resolution 1280x720 \
  --fixed-fps 60 --disable-vsync tools/make_preview.tscn -- "$@" 2>&1 | grep -vE '^(Godot|Vulkan|$)' || true
godot --headless --import >/dev/null 2>&1
