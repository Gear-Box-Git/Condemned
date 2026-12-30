#!/usr/bin/env bash
# Finds hitches in a race where everything goes off. Usage: tools/stutter.sh [--map=ID] [--over=MS]
# Times script and physics with no picture. DRAW=1 draws through software Vulkan with an empty
# shader cache instead: then ignore the times and read the pipelines built late.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -n "${DRAW:-}" ]; then
  home=$(mktemp -d)
  trap 'rm -rf "$home"' EXIT
  XDG_DATA_HOME=$home timeout 600 xvfb-run -a godot --audio-driver Dummy --resolution 160x90 \
    --fixed-fps 10 --disable-vsync tools/stutter.tscn -- "$@" 2>&1
else
  timeout 300 godot --headless --fixed-fps 60 tools/stutter.tscn -- "$@" 2>&1
fi
