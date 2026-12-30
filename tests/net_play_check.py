"""Compares what the copies in tests/net_play.sh saw. usage: net_play_check.py DIR"""

import json
import pathlib
import sys

# Things break in the same order everywhere, but a tick or two apart.
TICKS_APART = 6
SAME = ["cars", "result", "charges", "mask", "scores", "rounds", "kinds"]

folder = pathlib.Path(sys.argv[1])
wrong = []
seen = {}
for log in sorted(folder.glob("*.log")):
    text = log.read_text(errors="replace")
    for line in text.splitlines():
        # A busy port is no fault: the host takes the next one.
        if ("ERROR" in line or line.startswith("FAIL")) and "ENet host" not in line:
            wrong.append(f"{log.stem}: {line}")
    told = log.with_suffix(".json")
    if told.exists():
        seen[log.stem] = json.loads(told.read_text())
    else:
        wrong.append(f"{log.stem}: did not get to the end. Its last words:")
        wrong.extend("    " + line for line in text.splitlines()[-5:])

host = seen.get("host", {})
for name, told in seen.items():
    if "picked" in told and "cars" in host:
        seat, car = told["picked"]
        if host["cars"][seat] != f"{car} true":
            wrong.append(f"{name}: picked {car}, the match has {host['cars'][seat]}")
for name, guest in seen.items():
    if name == "host" or "result" not in host or "result" not in guest:
        continue
    for key in SAME:
        if guest.get(key) != host.get(key):
            wrong.append(f"{name}: {key} is {guest.get(key)}, the host has {host.get(key)}")
    for ours, theirs in zip(guest["downs"], host["downs"]):
        if ours[0] != theirs[0] or abs(ours[1] - theirs[1]) > TICKS_APART:
            wrong.append(f"{name}: piece {ours}, the host has {theirs}")
    middle, most, worst, snaps, count = guest["error"]
    print(f"{name}: off by {middle:.2f} m, 95% under {most:.2f} m, worst {worst:.2f} m, {snaps} snaps")
print(f"{folder.name}: {'FAIL' if wrong else 'pass'}  {host.get('cars', '')} {host.get('kinds', '')}")
print("\n".join(wrong))
sys.exit(1 if wrong else 0)
