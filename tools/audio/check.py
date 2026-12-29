"""Listen without ears: levels, seams, tone and pictures of every file in assets/audio.

python3 check.py [--pictures DIR]     exits 1 when something is out of bounds

Levels come from ffmpeg's ebur128: whole-file loudness for loops, loudest 0.4 s for
one-shots, against the targets that the makers wrote to levels.json.
"""
import json
import os
import re
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

import dsp


def ebur128(path, loop):
    # Short files need silence around them, loops need to go round a few times.
    chain = "adelay=500:all=1,apad=pad_dur=1," if not loop else ""
    cmd = ["ffmpeg", "-hide_banner", "-nostats"] + (["-stream_loop", "3"] if loop else [])
    cmd += ["-i", path, "-af", chain + "ebur128=peak=true:framelog=verbose", "-v", "verbose", "-f", "null", "-"]
    log = subprocess.run(cmd, capture_output=True, text=True).stderr
    momentary = [float(v) for v in re.findall(r" M:\s*(-?[\d.]+)", log)]
    integrated = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", log)[-1])
    top = float(re.findall(r"Peak:\s+(-?[\d.]+) dBFS", log)[-1])
    return (integrated if loop else max(momentary)), top


def seam(x):
    """Jump across the loop point against the file's own busiest sample steps, and the
    change of level and tone from just before to just after. Below 1 is inaudible."""
    step = np.abs(np.diff(x, axis=0))
    jump = np.max(np.abs(x[0] - x[-1])) / (np.percentile(step, 99.5) + 1e-9)
    twice = np.concatenate([x[-8192:], x[:8192]]).mean(1)
    whole = x.mean(1)

    def flux(sig):
        frames = np.lib.stride_tricks.sliding_window_view(sig, 1024)[::256] * np.hanning(1024)
        s = np.log10(np.abs(np.fft.rfft(frames)) + 1e-3)
        return np.mean(np.abs(np.diff(s, axis=0)), axis=1)
    near = flux(twice)[28:33].max()
    return jump, near / np.percentile(flux(whole[: dsp.SR * 10]), 99)


def look(job):
    """One file: its line in the table, its size and what is wrong with it."""
    name, want, pictures = job
    bad = []
    path = os.path.join(dsp.OUT, name + ".ogg")
    x = dsp.read(path)
    lufs, top = ebur128(path, want["loop"])
    mono = x.mean(1)
    power = np.abs(np.fft.rfft(mono)) ** 2
    tone = np.sum(np.fft.rfftfreq(len(mono), 1 / dsp.SR) * power) / np.sum(power)
    jump, flux = seam(x) if want["loop"] else (0, 0)
    line = "%-32s %6.2f %7.1f %6.1f %7.1f %7.0f %6.2f %6.2f" % (
        name, len(x) / dsp.SR, lufs, want["lufs"], top, tone, jump, flux)
    # Clicks shorter than the meter's window cannot reach their level under the peak ceiling.
    if abs(lufs - want["lufs"]) > 1.5:
        bad.append("%s: %.1f LUFS, wanted %.1f" % (name, lufs, want["lufs"]))
    if top > -0.3:
        bad.append("%s: peak %.1f dB" % (name, top))
    if np.max(np.abs(np.mean(x, axis=0))) > 0.002:
        bad.append("%s: DC offset %.4f" % (name, np.mean(x)))
    # The music starts on a drum hit and the alarm in a gap; that is not a seam fault.
    steady = not name.startswith(("music/", "match/"))
    if jump > 1.5 or (flux > 1.3 and steady):
        bad.append("%s: seam, jump %.2f, flux %.2f" % (name, jump, flux))
    if pictures:
        out = os.path.join(pictures, name.replace("/", "_") + ".png")
        os.makedirs(pictures, exist_ok=True)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-lavfi",
                        "aformat=channel_layouts=mono,showspectrumpic=s=480x256:legend=0:scale=log:fscale=log:drange=90,"
                        "drawtext=text='%s':fontcolor=white:fontsize=16:x=6:y=6" % name, "-frames:v", "1", out], check=False)
    return line, os.path.getsize(path), bad


def main():
    with open(os.path.join(os.path.dirname(__file__), "levels.json")) as f:
        levels = json.load(f)
    pictures = sys.argv[sys.argv.index("--pictures") + 1] if "--pictures" in sys.argv else None
    bad = []
    total = 0
    on_disk = set()
    for folder, _, files in os.walk(dsp.OUT):
        on_disk |= {os.path.relpath(os.path.join(folder, f), dsp.OUT)[:-4] for f in files if f.endswith(".ogg")}
    if on_disk != set(levels):
        bad.append("files and levels.json differ: %s" % sorted(on_disk ^ set(levels)))
    print("%-32s %6s %7s %6s %7s %7s %6s %6s" % ("file", "sec", "LUFS", "want", "peak", "tone", "jump", "flux"))
    with ProcessPoolExecutor() as pool:
        for line, size, faults in pool.map(look, [(n, levels[n], pictures) for n in sorted(on_disk & set(levels))]):
            print(line)
            total += size
            bad += faults
    print("%d files, %.2f MB" % (len(on_disk), total / 1e6))
    for line in bad:
        print("BAD", line)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
