#!/usr/bin/env bash
# Win rates per car over 18 line-ups that give every car the same number of starts.
# Usage: tools/car_balance.sh MAP [SEED] [MINUTES]. An even result is 0.25 for each car.
set -euo pipefail
cd "$(dirname "$0")/.."
i=${2:-0}
for cars in MPHV PBVR BHRM HVMP VRPB RMBH MVBR PRHM BMVP HPRB VBMH RHPV MRPH PMBV BPHR HBVM VHRP RVMB; do
  i=$((i + 1))
  echo "$1 $cars $i ${3:-5}"
done | xargs -P"$(nproc)" -L1 godot --headless --fixed-fps 60 tests/car_balance.tscn -- 2>/dev/null |
  python3 tools/car_tally.py
