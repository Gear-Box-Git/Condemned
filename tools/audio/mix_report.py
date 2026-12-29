"""Loudness of each bus over time, from record.gd: python3 mix_report.py DIR [LOG]

LOG is the text record.gd printed; its events are shown beside the numbers.
"""
import re
import sys

import numpy as np

import dsp


def main():
    folder = sys.argv[1]
    names = ["Master", "Music", "Effects", "Engines"]
    tapes = {n: dsp.read("%s/%s.wav" % (folder, n)) for n in names}
    events = {}
    if len(sys.argv) > 2:
        with open(sys.argv[2]) as f:
            for when, what in re.findall(r"EVENT ([\d.]+) (\w+)", f.read()):
                row = events.setdefault(int(float(when)), {})
                row[what] = row.get(what, 0) + 1
    length = min(len(x) for x in tapes.values())
    print("  s  " + " ".join("%8s" % n for n in names) + "   LUFS, loudest 0.4 s in each second")
    for s in range(length // dsp.SR):
        part = [dsp.loudness(tapes[n][s * dsp.SR:(s + 1) * dsp.SR])[1] for n in names]
        note = " ".join(k + ("x%d" % v if v > 1 else "") for k, v in events.get(s, {}).items())
        print("%3d  %s   %s" % (s, " ".join("%8.1f" % max(v, -70) for v in part), note))
    for n in names:
        x = tapes[n]
        print("%-8s whole take %6.1f LUFS, peak %5.1f dB" % (n, dsp.loudness(x)[0], 20 * np.log10(np.max(np.abs(x)) + 1e-9)))


if __name__ == "__main__":
    main()
