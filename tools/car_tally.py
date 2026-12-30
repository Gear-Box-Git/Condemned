"""Sum up the round lines of tests/car_balance.gd: wins per start for each car and grid place."""
import re
import sys
from collections import Counter

starts, wins, places = Counter(), Counter(), Counter()
for line in sys.stdin:
    m = re.match(r"R \S+ win=([A-Z])(\d) outs=(\S*)", line)
    if not m:
        continue
    wins[m[1]] += 1
    places[m[2]] += 1
    starts[m[1]] += 1
    outs = [x for x in m[3].split(",") if x]
    if len(outs) <= 3:
        starts.update(x[0] for x in outs)
print("rounds", sum(wins.values()))
for car, name in zip("MPBHVR", ("muscle", "pickup", "buggy", "hatch", "van", "rod")):
    print(f"{name:7} {wins[car]:3} of {starts[car]:3} starts = {wins[car] / max(1, starts[car]):.2f}")
print("wins by place on the grid, front first:", [places[str(i)] for i in range(4)])
