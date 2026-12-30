#!/usr/bin/env bash
# Pictures of the weapons, no GPU needed. Usage: tools/weapon_showcase.sh DIR [held held2 front front2 pickups road action action2]
set -euo pipefail
cd "$(dirname "$0")/.."
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --resolution "${SIZE:-1280x720}" \
  --fixed-fps 60 --disable-vsync tools/weapon_showcase.tscn -- "$@" 2>&1 | grep -vE '^(Godot|Vulkan|$)' || true
