#!/usr/bin/env bash
# Kills the game at random moments while it saves, then checks that the last save it
# finished is still there. Usage: tests/crash_saves.sh [rounds]
set -euo pipefail
cd "$(dirname "$0")/.."
log=$(mktemp)
last=0
for round in $(seq "${1:-12}"); do
  stdbuf -oL godot --headless -s tests/crash_saves.gd -- write > "$log" 2>&1 &
  pid=$!
  until grep -q '^n=' "$log"; do sleep 0.05; done
  sleep "0.$((RANDOM % 40 + 10))"
  kill -9 $pid
  wait $pid 2>/dev/null || true
  # The very last line may be cut off by the kill.
  last=$(grep -E '^n=[0-9]+$' "$log" | tail -n 2 | head -n 1 | cut -d= -f2)
  got=$(godot --headless -s tests/crash_saves.gd -- read 2>&1 | grep '^n=' | cut -d= -f2)
  echo "round $round: finished at least $last, loaded $got"
  if [ -z "$got" ] || [ "$got" -lt "$last" ]; then echo "a finished save was lost"; exit 1; fi
done
