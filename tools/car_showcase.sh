#!/usr/bin/env bash
# Pictures of the cars, no GPU needed. Usage: tools/car_showcase.sh DIR muscle:red:rear buggy:yellow:game:hurt
# Views and states are listed in car_showcase.gd.
set -euo pipefail
cd "$(dirname "$0")/.."
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --resolution "${SIZE:-960x540}" \
  --fixed-fps 24 --disable-vsync tools/car_showcase.tscn -- "$@" 2>&1 | grep -vE '^(Godot|Vulkan|$)' || true
