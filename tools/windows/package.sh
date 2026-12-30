#!/usr/bin/env bash
# Exports the game and packs a zip to hand to a player. Usage: tools/windows/package.sh NAME
# Needs godot 4.7.2 with its export templates. Makes build/NAME.zip with one folder inside.
set -euo pipefail
cd "$(dirname "$0")/../.."
name=$1
out=build/$name
if [ -e "$out" ] || [ -e "$out.zip" ]; then
  echo "$out or its zip exists already" >&2
  exit 1
fi
exe=$(sed -n 's/^export_path=".*\/\(.*\)"/\1/p' export_presets.cfg)
mkdir -p "$out/licences"
godot --headless --import >/dev/null 2>&1
godot --headless --export-release Windows "$out/$exe" >"build/$name.log" 2>&1
if grep -q ERROR "build/$name.log"; then
  grep ERROR "build/$name.log" >&2
  exit 1
fi
sed 's/$/\r/' tools/windows/how_to_play.txt >"$out/How to play.txt"
cp LICENSE "$out/licences/game.txt"
cp assets/fonts/OFL.txt "$out/licences/font.txt"
godot --headless --script tools/windows/licences.gd -- "$PWD/$out/licences/engine.txt" >/dev/null
test -s "$out/licences/engine.txt"
(cd build && zip -q -r "$name.zip" "$name")
ls -l "$out.zip"
