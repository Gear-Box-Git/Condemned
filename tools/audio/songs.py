"""Three more race tracks and one for the menus, on the instruments built in music.py.

  orders  'Last Orders', a 160 bpm shuffle in G minor with a reed organ, for the beach and the fair
  snap    'Cold Snap', 170 bpm, half-time drums under running notes, A minor, for snow and runway
  load    'Load Bearing', 126 bpm, four to the floor, F sharp, for the dam and the car park
  vacant  'Vacant Possession', 100 bpm, menus; one file

Race tracks have the same four stems as 'Notice to Quit' and join in the same order. All of
it is written here as numbers. Patterns are one letter a step: X hard, x normal, o soft.
"""
import sys

import numpy as np

import dsp
from dsp import SR, bp, filt, hp, lp, peak, secs
from music import Track, bass_amp, crash, guitar_amp, hat, kick, mix_down, scrap, snare, string, tom, two_amps

HARD = {"X": 1.0, "x": 0.78, "o": 0.3}


class Song:
    def __init__(self, name, step, steps, bars, root):
        self.name, self.step, self.steps, self.bars, self.root = name, step, steps, bars, root
        self.shape = (step, steps, bars)
        self.n = step * steps * bars

    def track(self):
        return Track(*self.shape)

    def hz(self, semi):
        return self.root * 2 ** (semi / 12)

    def length(self, steps):
        return steps * self.step / SR


# Players


def play_drums(song, pattern, fill, crashes):
    """pattern(bar) -> {"kick": "x...", ...}; fill(bar) -> [(step, tom, gain)] or None."""
    t = song.track()
    r = dsp.rng(song.name + " drummer")
    kit = {
        "kick": ([kick()], 0.62, 0.0), "snare": ([snare(i) for i in range(4)], 0.8, 0.04),
        "hat": ([hat(i, 0.045) for i in range(4)], 0.34, 0.3), "open": ([hat(9, 0.22)], 0.34, 0.3),
        "pole": ([scrap(0)], 0.24, -0.5), "drum": ([scrap(1)], 0.24, 0.55), "girder": ([scrap(2)], 0.26, -0.2),
    }
    toms = [tom(h) for h in (165, 124, 88)]
    smash = [crash(i) for i in range(2)]
    for bar in range(song.bars):
        end = fill(bar) or []
        stop = min([s for s, _, _ in end], default=song.steps)
        for part, steps in pattern(bar).items():
            sounds, gain, pan = kit[part]
            for s, c in enumerate(steps):
                if c in HARD and s < stop:
                    t.hit(bar, s, sounds[int(r.integers(len(sounds)))], gain * HARD[c], pan, int(r.normal(0, 60)))
        for s, k, g in end:
            t.hit(bar, s, toms[k], g, (-0.4, 0.0, 0.4)[k], int(r.normal(0, 60)))
        if bar in crashes:
            t.hit(bar, 0, smash[crashes.index(bar) % 2], 0.4, 0.35 if crashes.index(bar) % 2 else -0.35)
    t.each(peak(800, 0.6, 5)).room(0.55, 0.22, "kit room", 3500)
    return np.tanh(t.x * 1.35) / 1.35


def play_bass(song, notes, growl=0.0):
    """notes: (bar, step, length, semitones, gain). `growl` mixes in two detuned saws."""
    t = song.track()
    cache = {}
    for bar, step, length, semi, gain in notes:
        if (semi, length) not in cache:
            n = secs(song.length(length) + 0.03)
            hz = song.hz(semi)
            tone = dsp.taxis(n) * hz
            saw = sum(np.sin(2 * np.pi * tone * k) / k for k in range(1, 14))
            x = 0.35 * dsp.norm(saw) + 0.35 * np.sin(2 * np.pi * tone) + 0.4 * np.sin(4 * np.pi * tone)
            if growl:
                pair = sum(np.sin(2 * np.pi * tone * k * d + k) / k for d in (0.993, 1.007) for k in range(1, 22))
                x += growl * dsp.norm(pair)
            x += (0.7 - 0.4 * min(growl, 1)) * string(hz, n / SR, "%s bass %d" % (song.name, semi), 0.55, 3.0)
            gate = np.minimum(1, np.minimum(np.arange(n) / 60, (n - np.arange(n)) / 900))
            cache[semi, length] = x * gate * (0.55 + 0.45 * dsp.decay(n, 0.7))
        t.hit(bar, step, cache[semi, length], gain)
    return bass_amp(t.x[:, 0] / np.max(np.abs(t.x)))


def play_guitars(song, chords):
    """chords: (bar, step, length, semitones, notes above, muted, gain), an octave over the bass."""
    sides = []
    for side in "LR":
        t = song.track()
        cache = {}
        detune = 1.0 + (0.0022 if side == "L" else -0.0025)
        r = dsp.rng(song.name + " guitarist " + side)
        for bar, step, length, semi, above, muted, gain in chords:
            key = (semi, length, above, muted)
            if key not in cache:
                n = secs(song.length(length) + (0.02 if muted else 0.05))
                x = np.zeros(n)
                for k, up in enumerate(above):
                    s = string(2 * song.hz(semi + up) * detune, n / SR, "%s gtr %s %d %d" % (song.name, side, semi, up),
                               0.45 if muted else 0.8, 0.35 if muted else 5.0)
                    dsp.put(x, k * 45, s, (1.0, 0.8, 0.6, 0.45)[k])
                cache[key] = x * np.minimum(1, (n - np.arange(n)) / 700) * (dsp.decay(n, 0.3) if muted else 1)
            t.hit(bar, step, cache[key], gain, 0, int(r.normal(90, 90)))
        sides.append(guitar_amp(t.x[:, 0] / np.max(np.abs(t.x)), side))
    return two_amps(*sides, *song.shape)


def play_lead(song, notes, voice, echo_steps, wet=(0.32, 0.14)):
    """One line. notes: (bar, step, length, semitones over the bass, gain)."""
    line = np.zeros(song.n)
    for bar, step, length, semi, gain in notes:
        n = secs(song.length(length) + 0.12)
        dsp.put(line, (bar * song.steps + step) * song.step, voice(song.hz(semi), n), gain, True)
    line /= np.max(np.abs(line))
    line = dsp.oversampled(line, lambda v: np.tanh(3 * v + 0.2) - np.tanh(0.2))
    line = filt(line, hp(250, 2), peak(1500, 0.8, 4), lp(5200, 2), loop=True)
    d = echo_steps * song.step
    echo = np.roll(line, d) * wet[0] + np.roll(line, 2 * d) * wet[1]
    return np.stack([0.52 * line + 0.6 * echo, 0.52 * line + 0.48 * np.roll(echo, d)], 1)


def reeds(hz, n):
    """Reed organ: two ranks, one an octave up, with a slow shake."""
    t = dsp.taxis(n)
    p = 2 * np.pi * np.cumsum(hz * (1 + 0.004 * np.sin(2 * np.pi * 6.1 * t))) / SR
    top = max(int(9000 / hz), 2)
    x = sum((np.sin(k * p) / k ** 0.9 + 0.5 * np.sin(2.004 * k * p) / k) * (1.0 if k % 2 else 0.6) for k in range(1, min(top, 16)))
    return x * np.minimum(1, t / 0.012) * np.clip((n / SR - t) / 0.12, 0, 1)


def wire(hz, n):
    """Two saws bent up into the note."""
    t = dsp.taxis(n)
    f = hz * (1 - 0.055 * np.exp(-t / 0.022)) * (1 + 0.006 * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - 0.16) / 0.2, 0, 1))
    p = 2 * np.pi * np.cumsum(f) / SR
    x = sum((np.sin(k * p) + 0.7 * np.sin(1.004 * k * p)) / k for k in range(1, max(int(10000 / hz), 2)))
    return x * np.minimum(1, t / 0.005) * np.clip((n / SR - t) / 0.12, 0, 1) * (0.7 + 0.3 * dsp.decay(n, 0.6))


def glass_pluck(hz, n):
    p = 2 * np.pi * hz * dsp.taxis(n)
    x = np.sin(p + 2.6 * dsp.decay(n, 0.12) * np.sin(2.01 * p) + 0.8 * dsp.decay(n, 0.05) * np.sin(5.3 * p))
    return x * dsp.decay(n, 0.26, 0.001)


def play_high(song, lead, running, pace, crashes, rises):
    """Lead, running plucks (bar -> semitones for each step), double-time cymbals and toms, rising air."""
    t = song.track()
    t.x += lead
    plucks = {}
    for bar in range(song.bars):
        for s, semi in enumerate(running(bar)):
            if semi is None:
                continue
            if semi not in plucks:
                plucks[semi] = glass_pluck(song.hz(semi), secs(0.28))
            t.hit(bar, s, plucks[semi], 0.25 if s % pace == 0 else 0.17, -0.6 if s % 2 else 0.6)
    r = dsp.rng(song.name + " second drummer")
    tight = [hat(i, 0.035) for i in range(4)]
    smash = [crash(i + 5) for i in range(2)]
    toms = [tom(h) for h in (180, 135, 98)]
    for bar in range(song.bars):
        for s in range(song.steps):
            t.hit(bar, s, tight[int(r.integers(4))], 0.24 if s % pace == 0 else (0.1, 0.17)[s % 2], -0.3, int(r.normal(0, 60)))
        if bar in crashes:
            t.hit(bar, 0, smash[bar % 2], 0.34, 0.45)
        for k, s in enumerate(range(0, song.steps, pace)):
            t.hit(bar, s, toms[2 - (k + bar) % 3], 0.3, (0.5, 0.1, -0.4)[2 - (k + bar) % 3], int(r.normal(0, 60)))
    for bar in rises:
        n = 2 * song.steps * song.step
        u = np.arange(n) / n
        air = dsp.shaped_noise(n, "%s riser %d" % (song.name, bar), 0)
        x = sum(filt(air, bp(hz, 1.5)) * np.exp(-((u * 6 - k) / 1.1) ** 2) for k, hz in enumerate(np.geomspace(400, 7000, 7)))
        t.hit(bar, 0, dsp.norm(x) * u ** 2 * np.minimum(1, (1 - u) * 60), 0.3)
    return t.room(0.9, 0.2, "high hall", 4000).x


LEVELS = {"drums": -20.0, "bass": -21.5, "guitar": -21.5, "high": -21.0}
FIVE = (0, 7, 12)


# Last Orders: G minor shuffle. Twelve steps a bar, four beats of three; the middle one rests.


def orders():
    song = Song("orders", 5513, 12, 32, 48.9994)
    verse = [
        [(0, 2, 0), (2, 1, 0), (3, 2, 3), (5, 1, 0), (6, 2, 5), (8, 1, 6), (9, 2, 5), (11, 1, 3)],
        [(0, 2, 0), (2, 1, 0), (3, 2, 3), (5, 1, 0), (6, 2, 7), (8, 1, 6), (9, 2, 3), (11, 1, -1)],
        [(0, 2, 0), (2, 1, 0), (3, 2, 3), (5, 1, 0), (6, 2, 5), (8, 1, 6), (9, 3, 7)],
        [(0, 2, 8), (2, 1, 8), (3, 2, 7), (5, 1, 7), (6, 2, 6), (8, 1, 5), (9, 2, 3), (11, 1, -1)],
    ]
    roots = [5, 5, 0, 0, 8, 7, 0, -1]

    def middle(bar):
        return 16 <= bar < 24

    def pattern(bar):
        if middle(bar):
            return {"kick": "x.....x..x..", "snare": "......X.....", "hat": "x.xx.xx.xx.x", "girder": "...x.....x.o"}
        return {"kick": "x.x...x..o.x" if bar % 2 else "x....xx.....", "snare": "...X.o...X.o", "hat": "x.ox.ox.ox.o",
                "pole": "..x.....x...", "drum": ".....x.....x" if bar >= 8 else ""}

    def fill(bar):
        return [(6, 0, 0.6), (7, 0, 0.5), (8, 0, 0.6), (9, 1, 0.7), (10, 1, 0.6), (11, 2, 0.8)] if bar % 8 == 7 else None

    bass, chords = [], []
    for bar in range(32):
        if middle(bar):
            root = roots[bar - 16]
            for s, up in ((0, 0), (2, 0), (3, 7), (5, 7), (6, 12), (8, 12), (9, 7), (11, 0)):
                bass.append((bar, s, 1, root + up - (12 if root + up > 14 else 0), 0.9))
            third = 3 if root in (0, 5) else 4
            chords += [(bar, 0, 5, root, (0, 7, 12, 12 + third), False, 1.0), (bar, 6, 3, root, (0, 7, 12, 12 + third), False, 0.9),
                       (bar, 9, 2, root, FIVE, True, 1.0), (bar, 11, 1, root, FIVE, True, 0.8)]
        else:
            for s, length, semi in verse[bar % 4]:
                bass.append((bar, s, length, semi, 1.0 if s % 3 == 0 else 0.75))
                chords.append((bar, s, length, semi, FIVE, semi == 0, 1.0))
    # The organ's tune: held in the middle, short turns elsewhere.
    lead = [(16, 0, 5, 41), (16, 5, 1, 39), (16, 6, 6, 36), (17, 0, 3, 38), (17, 3, 3, 39), (17, 6, 6, 41), (18, 0, 5, 43), (18, 5, 1, 42),
            (18, 6, 6, 43), (19, 0, 9, 39), (19, 9, 3, 38), (20, 0, 5, 44), (20, 5, 1, 43), (20, 6, 6, 39), (21, 0, 5, 42), (21, 5, 1, 43),
            (21, 6, 6, 38), (22, 0, 3, 43), (22, 3, 3, 46), (22, 6, 6, 48), (23, 0, 6, 47), (23, 6, 5, 42)]
    turn = [(6, 2, 43), (8, 1, 42), (9, 2, 41), (11, 1, 39)]
    last = [(0, 2, 38), (2, 1, 39), (3, 2, 42), (5, 1, 43), (6, 5, 47)]
    for bar in (1, 5, 9, 13, 25, 29):
        lead += [(bar, *x) for x in turn]
    for bar in (3, 11, 27):
        lead += [(bar, *x) for x in last]
    lead = [(b, s, n, semi, 1.0) for b, s, n, semi in lead]

    def running(bar):
        root = roots[bar - 16] if middle(bar) else (8 if bar % 4 == 3 else 0)
        tones = (36, 39 if root in (0, 5) else 40, 43, 48)
        return [root + tones[k] if k is not None else None for k in (0, None, 1, 2, None, 3, 2, None, 1, 3, None, 2)]

    mix_down("orders", {
        "drums": lambda: play_drums(song, pattern, fill, [0, 8, 16, 24]),
        "bass": lambda: play_bass(song, bass),
        "guitar": lambda: play_guitars(song, chords),
        "high": lambda: play_high(song, play_lead(song, lead, reeds, 3), running, 3, range(0, 32, 4), (6, 14, 22, 30)),
    }, LEVELS)


# Cold Snap: A minor. Drums at half pace, everything else at full.


def snap():
    song = Song("snap", 3900, 16, 40, 55.0)
    riff = [
        [(0, 3, 0), (3, 1, 0), (4, 2, 0), (6, 3, 3), (9, 1, 0), (10, 2, 2), (12, 4, 0)],
        [(0, 3, 0), (3, 1, 0), (4, 2, 0), (6, 3, 5), (9, 1, 3), (10, 2, 2), (12, 2, 3), (14, 2, -2)],
        [(0, 3, -4), (3, 1, -4), (4, 2, -4), (6, 3, 0), (9, 1, -4), (10, 2, 3), (12, 4, 2)],
        [(0, 3, -2), (3, 1, -2), (4, 2, -2), (6, 3, 2), (9, 1, -2), (10, 2, 5), (12, 2, 3), (14, 2, 2)],
    ]
    roots = [-4, -4, 3, 3, -2, -2, 0, -1]

    def open_(bar):
        return 16 <= bar < 24

    def pattern(bar):
        if open_(bar):
            return {"kick": "x.........x.....", "snare": "........X.......", "hat": "x...x...x...x...", "open": "..x...x...x...x.", "girder": "......o.......x."}
        fast = bar >= 32
        return {"kick": "x..x......x..x.." if bar % 2 else "x.....x...x.....", "snare": "....X.o..o..X..o" if fast else "o......oX..o...o",
                "hat": "x.x.x.x.x.x.x.x.", "pole": "...x......x....." if bar % 2 else ".....x.......x..", "drum": "..........x....." if bar % 4 == 3 else ""}

    def fill(bar):
        return [(8, 0, 0.55), (10, 0, 0.6), (11, 1, 0.6), (12, 1, 0.65), (13, 2, 0.65), (14, 2, 0.7), (15, 2, 0.75)] if bar % 8 == 7 else None

    bass, chords = [], []
    for bar in range(40):
        if open_(bar):
            root = roots[bar - 16]
            bass += [(bar, 0, 10, root, 1.0), (bar, 10, 2, root, 0.8), (bar, 12, 4, root + 7, 0.85)]
            chords += [(bar, 0, 8, root, FIVE, False, 1.0), (bar, 8, 8, root, (0, 7, 14), False, 0.85)]
        else:
            line = riff[bar % 4]
            for s, length, semi in line:
                bass.append((bar, s, length, semi, 1.0 if s in (0, 6, 12) else 0.8))
            taken = {s for s, _, _ in line if s in (0, 6, 12)}
            root = line[0][2]
            for s, length, semi in line:
                if s in taken:
                    chords.append((bar, s, 2, semi, FIVE, False, 1.0))
            for s in range(16):
                if not any(a <= s < a + 2 for a in taken):
                    chords.append((bar, s, 1, root, FIVE, True, 0.8 if s % 2 == 0 else 0.6))
    lead = [(16, 0, 12, 40), (16, 12, 4, 43), (17, 0, 16, 39), (18, 0, 12, 43), (18, 12, 4, 46), (19, 0, 10, 48), (19, 10, 6, 46),
            (20, 0, 12, 45), (20, 12, 4, 41), (21, 0, 16, 38), (22, 0, 8, 40), (22, 8, 8, 43), (23, 0, 16, 44)]
    call = [(0, 6, 48), (6, 6, 51), (12, 4, 50)], [(0, 6, 47), (6, 10, 43)]
    for bar in (4, 12, 28, 32, 36):
        lead += [(bar, *x) for x in call[0]] + [(bar + 1, *x) for x in call[1]]
    lead = [(b, s, n, semi, 1.0) for b, s, n, semi in lead]

    def running(bar):
        root = roots[bar - 16] if open_(bar) else riff[bar % 4][0][2]
        third = 3 if root == 0 else 4
        tones = (36, 43, 48, 48 + third, 43, 48, 36 + third, 43)
        return [root + tones[(s * 3) % 8] for s in range(16)]

    mix_down("snap", {
        "drums": lambda: play_drums(song, pattern, fill, [0, 8, 16, 24, 32]),
        "bass": lambda: play_bass(song, bass, 0.9),
        "guitar": lambda: play_guitars(song, chords),
        "high": lambda: play_high(song, play_lead(song, lead, wire, 6), running, 4, range(0, 40, 4), (6, 14, 22, 30, 38)),
    }, LEVELS)


# Load Bearing: F sharp. A press that will not stop.


def load():
    song = Song("load", 5250, 16, 24, 46.2493)
    riff = [
        [(0, 1, 0), (2, 1, 0), (3, 1, 0), (5, 1, 0), (6, 2, 3), (8, 1, 0), (10, 1, 0), (11, 1, 0), (13, 1, 1), (14, 2, 3)],
        [(0, 1, 0), (2, 1, 0), (3, 1, 0), (5, 1, 0), (6, 2, 3), (8, 1, 0), (10, 1, 0), (11, 1, 5), (12, 2, 6), (14, 2, 5)],
    ]
    roots = [-4, -4, -4, -4, -2, -2, 1, 1]

    def lift(bar):
        return 8 <= bar < 16

    def pattern(bar):
        out = {"kick": "X...X...X...X.o." if bar % 2 else "X...X...X...X...", "snare": "....X.......X...", "open": "..x...x...x...x.", "hat": "x..ox..ox..ox..o",
               "girder": "x..x..x...x..x..", "pole": "......x.......x." if bar % 4 > 1 else ""}
        if lift(bar):
            out |= {"girder": "x.......x.......", "drum": "...x..x....x..x."}
        return out

    def fill(bar):
        return [(12, 0, 0.7), (13, 1, 0.65), (14, 1, 0.7), (15, 2, 0.8)] if bar % 4 == 3 else None

    bass, chords = [], []
    for bar in range(24):
        if lift(bar):
            root = roots[bar - 8]
            bass += [(bar, s, 1, root + (12 if s % 4 == 2 else 0), 1.0 if s % 4 == 2 else 0.75) for s in range(16) if s % 4]
            chords += [(bar, 0, 6, root, FIVE, False, 1.0), (bar, 6, 6, root, FIVE, False, 0.9), (bar, 12, 4, root + (2 if bar % 2 else 0), FIVE, False, 0.95)]
        else:
            for s, length, semi in riff[bar % 2]:
                bass.append((bar, s, length, semi, 1.0))
                chords.append((bar, s, length, semi, FIVE, length == 1, 1.0))
            if bar >= 16:
                chords += [(bar, s, 1, 12, (0, 7), True, 0.6) for s in (1, 4, 9)]
    lead = [(8, 0, 6, 44), (8, 6, 6, 47), (8, 12, 4, 48), (9, 0, 12, 44), (10, 0, 6, 44), (10, 6, 6, 47), (10, 12, 4, 51), (11, 0, 14, 48),
            (12, 0, 6, 46), (12, 6, 6, 50), (12, 12, 4, 51), (13, 0, 12, 53), (14, 0, 6, 53), (14, 6, 6, 51), (14, 12, 4, 49), (15, 0, 15, 49)]
    alarm = [(0, 3, 48), (3, 3, 49), (6, 2, 48), (8, 3, 48), (11, 3, 49), (14, 2, 51)]
    for bar in (3, 7, 17, 19, 21, 23):
        lead += [(bar, *x) for x in alarm]
    lead = [(b, s, n, semi, 1.0) for b, s, n, semi in lead]

    def running(bar):
        root = roots[bar - 8] if lift(bar) else 0
        tones = (48, None, 36, 43, None, 48, 43, None) if not lift(bar) else (36, 43, 48, 43, 52, 48, 43, 48)
        return [None if tones[s % 8] is None else root + tones[s % 8] + (1 if not lift(bar) and s == 13 else 0) for s in range(16)]

    mix_down("load", {
        "drums": lambda: play_drums(song, pattern, fill, [0, 8, 16]),
        "bass": lambda: play_bass(song, bass, 0.5),
        "guitar": lambda: play_guitars(song, chords),
        "high": lambda: play_high(song, play_lead(song, lead, wire, 3), running, 4, range(0, 24, 4), (6, 14, 22)),
    }, LEVELS)


# Vacant Possession: the site at night, before anyone has been hurt.


def vacant():
    song = Song("vacant", 6615, 16, 16, 36.7081)
    roots = [0, 0, -4, -4, -7, -7, -2, 1] * 2

    def whole():
        out = song.track()
        r = dsp.rng("vacant")
        poles = [scrap(i) for i in range(3)]
        tight = [hat(i, 0.05) for i in range(4)]
        low = kick()
        drum = tom(74)
        for bar in range(16):
            for s, c in enumerate("x.....x...x....." if bar % 2 else "x.........x....."):
                if c == "x":
                    out.hit(bar, s, low, 0.4 if s == 0 else 0.28)
            out.hit(bar, 8, drum, 0.4, 0.1)
            for s in range(2, 16, 4):
                out.hit(bar, s, tight[int(r.integers(4))], 0.09, 0.4, int(r.normal(0, 90)))
            for s, k in ((4, 0), (7, 1), (12, 2), (15, 1)) if bar % 2 else ((4, 0), (11, 1), (12, 2)):
                out.hit(bar, s, poles[k], 0.13, (-0.6, 0.6, -0.2)[k], int(r.normal(0, 90)))
        out.room(1.6, 0.6, "empty hall", 2400)
        # Bass, then a clean guitar picking the chord, then a few notes on top.
        deep = song.track()
        for bar, root in enumerate(roots):
            hz = song.hz(root) * (2 if root < -3 else 1)
            for s, length, gain in ((0, 6, 1.0), (6, 4, 0.7), (10, 6, 0.8)):
                n = secs(song.length(length) + 0.05)
                p = 2 * np.pi * hz * dsp.taxis(n)
                x = 0.6 * string(hz, n / SR, "deep %d" % root, 0.4, 4.0) + 0.7 * np.sin(p) + 0.35 * np.sin(2 * p)
                deep.hit(bar, s, x * np.minimum(1, (n - np.arange(n)) / 1500) * np.minimum(1, np.arange(n) / 80), gain)
        deep.each(lp(1400, 2))
        picked = song.track()
        for bar, root in enumerate(roots):
            third = 3 if root in (0, -7) else 4
            tones = (0, 7, 12, 12 + third, 19, 12 + third, 12, 7)
            for k in range(8):
                hz = 4 * song.hz(root + tones[k])
                n = secs(1.5)
                picked.hit(bar, 2 * k, string(hz, 1.5, "picked %d %d" % (root, k), 0.5, 2.6) * np.minimum(1, (n - np.arange(n)) / 4000),
                           0.6 if k % 4 == 0 else 0.42, -0.45 if k % 2 else 0.45, int(r.normal(0, 60)))
        picked.each(hp(180, 1), lp(3200, 2)).room(1.8, 0.5, "empty stair", 2600)
        air = [(4, 0, 12, 48), (4, 12, 4, 51), (5, 0, 16, 53), (6, 0, 8, 51), (6, 8, 8, 50), (7, 0, 14, 49),
               (12, 0, 12, 56), (12, 12, 4, 53), (13, 0, 16, 51), (14, 0, 8, 50), (14, 8, 8, 46), (15, 0, 14, 49)]
        top = play_lead(song, [(*x, 1.0) for x in air], reeds, 3)
        parts = ((-22.0, out.x), (-21.0, deep.x), (-22.0, picked.x), (-27.0, top))
        return sum(x * 10 ** ((want - dsp.loudness(x)[0]) / 20) for want, x in parts)

    mix_down("vacant", {"all": whole}, {"all": -20.0}, -19.0)


SONGS = {"orders": orders, "snap": snap, "load": load, "vacant": vacant}


def main():
    for make in SONGS.values():
        make()


if __name__ == "__main__":
    for one in sys.argv[1:] or SONGS:
        SONGS[one]()
