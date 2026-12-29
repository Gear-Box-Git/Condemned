"""Where we are and what we drive on: one stereo background for each map, a loop for each
kind of road, and long noises that belong to an object (fire, water, a rolling wheel)."""
import sys

import numpy as np

import dsp
from dsp import SR, bp, filt, hp, lp, peak, secs, shelf
from materials import ice_ping, plank, rebar

SECONDS = 24.0
N = secs(SECONDS)


# Backgrounds. Two channels on a circle; far things are dull and wet.


class Scene:
    def __init__(self, name):
        self.name = name
        self.x = np.zeros((N, 2))

    def bed(self, tilt, curves, gain, sway=0.3, rate=0.4):
        """A wide wash: different noise left and right, moving together."""
        move = 1 + sway * dsp.wander(N, self.name + " sway %.2f" % gain, rate)
        for c in range(2):
            y = filt(dsp.shaped_noise(N, "%s bed %d %.2f %.1f" % (self.name, c, gain, tilt), tilt), *curves, loop=True)
            self.x[:, c] += gain * y / np.std(y) * move
        return self

    def add(self, at, sound, gain, pan=0.0):
        a = (pan + 1) * np.pi / 4
        dsp.put(self.x[:, 0], secs(at), sound, gain * np.cos(a) * 1.414, True)
        dsp.put(self.x[:, 1], secs(at), sound, gain * np.sin(a) * 1.414, True)
        return self

    def far(self, seconds, wet, dark):
        self.x = np.stack([dsp.room(c, seconds, wet, self.name + s, dark, loop=True) for c, s in zip(self.x.T, "LR")], 1)
        return self


def bird(name, low, high, notes, r):
    """Whistled notes, each its own small glide."""
    x = np.zeros(secs(0.22 * notes + 0.3))
    at = 0.0
    for _ in range(notes):
        m = secs(r.uniform(0.05, 0.14))
        a, b = r.uniform(low, high, 2)
        tone = dsp.sweep(m, [(0, a), (m / SR, b)]) * np.hanning(m)
        dsp.put(x, secs(at), tone, r.uniform(0.5, 1))
        at += m / SR + r.uniform(0.03, 0.09)
    return x


def gull(r):
    """Falling cries, rough at the top."""
    x = np.zeros(secs(2.4))
    at = 0.0
    hz = r.uniform(1100, 1500)
    for k in range(int(r.integers(2, 5))):
        m = secs(r.uniform(0.22, 0.4))
        t = np.linspace(0, 1, m)
        f = hz * (0.8 + 0.5 * np.sin(np.pi * t ** 0.6)) * (1 - 0.12 * t)
        p = 2 * np.pi * np.cumsum(f) / SR
        tone = np.sin(p) + 0.6 * np.sin(2 * p) + 0.35 * np.sin(3 * p + 0.4 * np.sin(p * 0.07))
        dsp.put(x, secs(at), tone * np.sin(np.pi * t) ** 0.7, 0.9 ** k)
        at += m / SR + r.uniform(0.05, 0.12)
    return x


def flap(r):
    """A pigeon leaves a ledge."""
    x = np.zeros(secs(1.4))
    at = 0.0
    for k in range(int(r.integers(7, 13))):
        m = secs(0.05)
        dsp.put(x, secs(at), filt(r.standard_normal(m), bp(1100, 0.8)) * np.hanning(m), 0.9 ** k)
        at += 0.075 + 0.004 * k
    return x


def clink(name, hz, t60):
    n = secs(t60 * 1.5)
    return dsp.modes(n, hz * np.array([1, 2.1, 3.6, 5.3]), t60 * np.array([1, 0.6, 0.4, 0.2]), [1, 0.6, 0.4, 0.2], name)


def horn_far(r):
    n = secs(r.uniform(0.3, 0.8))
    t = dsp.taxis(n)
    hz = r.uniform(300, 420)
    x = np.tanh(2 * (np.sin(2 * np.pi * hz * t) + np.sin(2 * np.pi * hz * 1.26 * t)))
    return filt(x * dsp.env(n, [(0, 0), (0.03, 1), (n / SR - 0.06, 1), (n / SR, 0)]), lp(1100, 2))


def old_town():
    r = dsp.rng("old town")
    s = Scene("old town").bed(-5, [hp(60, 1), lp(420, 1)], 1.0)
    for k in range(5):
        s.add(r.uniform(0, 24), bird("sparrow", 3300, 5200, int(r.integers(3, 7)), r), 0.35, r.uniform(-0.8, 0.8))
    for k in range(3):
        s.add(r.uniform(0, 24), flap(r), 1.6, r.uniform(-0.9, 0.9))
    for k in range(4):
        s.add(r.uniform(0, 24), clink("loose sheet %d" % k, r.uniform(210, 340), 0.5), 0.5, r.uniform(-0.8, 0.8))
    return s.add(9.0, horn_far(r), 0.35, -0.5).far(1.6, 0.5, 2600).x


def spillway():
    """The dam is always there, under everything."""
    r = dsp.rng("spillway")
    s = Scene("spillway").bed(-3.5, [hp(70, 1), lp(1500, 1)], 1.0, 0.1, 0.8).bed(-1, [hp(1400, 1), lp(6000, 2)], 0.16, 0.2, 1.5)
    for k in range(6):
        s.add(r.uniform(0, 24), bird("valley bird", 2300, 3900, int(r.integers(2, 6)), r), 0.4, r.uniform(-0.8, 0.8))
    return s.far(1.8, 0.35, 2600).x


def breakers_beach():
    r = dsp.rng("beach")
    s = Scene("beach").bed(-5, [hp(60, 1), lp(500, 1)], 0.35)
    # Four waves of different size: a growl as it stands up, a wash that runs out hissing.
    for at, size in ((0.0, 1.0), (6.3, 0.75), (11.8, 1.15), (18.4, 0.85)):
        m = secs(7.5)
        for c, pan in ((0, -0.7), (1, 0.7)):
            low = filt(dsp.shaped_noise(m, "swell %.1f %d" % (at, c), -5), lp(420, 1)) * dsp.env(m, [(0, 0), (1.9, 1), (3.2, 0.35), (7.5, 0)], 1.4)
            wash = filt(dsp.shaped_noise(m, "wash %.1f %d" % (at, c), -1.5), hp(500, 1), lp(5500, 2)) * dsp.env(
                m, [(0, 0), (1.6, 0.04), (2.2, 1), (4.0, 0.4), (7.5, 0)], 1.5)
            s.add(at, low / np.std(low) + 0.45 * wash / np.std(wash), 0.7 * size, pan)
    for k in range(5):
        s.add(r.uniform(0, 24), gull(r), 0.32, r.uniform(-0.9, 0.9))
    for k in range(3):
        s.add(r.uniform(0, 24), clink("hull %d" % k, r.uniform(70, 120), 2.2), 0.7, r.uniform(-0.6, 0.6))
    return s.far(1.5, 0.35, 3000).x


def last_ride():
    """A fairground organ, still plugged in somewhere, going round a little out of tune.
    The waltz is ours: sixteen bars in G minor, 24 seconds."""
    r = dsp.rng("fair")
    s = Scene("fair").bed(-5, [hp(60, 1), lp(500, 1)], 0.5)
    beat = SECONDS / 48
    roots = [0, 0, 5, 5, 0, 0, 7, 7, 8, 8, 3, 3, 5, 7, 0, 0]
    minor = {0, 5}
    tune = [(0, 2, 12), (2, 1, 14), (3, 2, 15), (5, 1, 12), (6, 2, 17), (8, 1, 15), (9, 3, 14), (12, 1, 15), (13, 1, 14), (14, 1, 12),
            (15, 2, 19), (17, 1, 15), (18, 2, 18), (20, 1, 19), (21, 3, 14), (24, 2, 20), (26, 1, 19), (27, 2, 15), (29, 1, 12),
            (30, 2, 19), (32, 1, 17), (33, 3, 15), (36, 2, 17), (38, 1, 20), (39, 1, 18), (40, 1, 21), (41, 1, 18), (42, 6, 19)]

    def pipe_note(semi, beats, gain, breath=0.05):
        m = secs(beats * beat * 0.92)
        t = dsp.taxis(m)
        f = 196.0 * 2 ** (semi / 12) * (1 + 0.004 * np.sin(2 * np.pi * 5.3 * t) + r.uniform(-0.006, 0.006))
        p = 2 * np.pi * np.cumsum(f) / SR
        x = np.sin(p) + 0.45 * np.sin(2 * p) + 0.3 * np.sin(3 * p) + 0.16 * np.sin(4 * p) + breath * r.standard_normal(m)
        return gain * x * np.minimum(1, t / 0.02) * np.minimum(1, (m / SR - t) / 0.04)
    for bar, root in enumerate(roots):
        s.add(bar * 3 * beat, pipe_note(root - 12, 1, 0.5), 0.5, -0.3)
        for b in (1, 2):
            for up in (0, 3 if root in minor else 4, 7):
                s.add((bar * 3 + b) * beat, pipe_note(root + up, 0.5, 0.2), 0.5, -0.1)
    for at, length, semi in tune:
        s.add(at * beat, pipe_note(semi, length, 0.42), 0.5, 0.2)
    s.x = np.stack([filt(c, hp(260, 2), peak(1100, 0.9, 5), lp(1700, 2), loop=True) for c in s.x.T], 1) + 0.0
    s.bed(-5, [hp(50, 1), lp(260, 1)], 0.35)
    for k in range(5):
        s.add(r.uniform(0, 24), clink("cabin %d" % k, r.uniform(330, 520), 0.9), 0.16, r.uniform(-0.8, 0.8))
    return s.far(2.4, 0.8, 2000).x


def blast_pit():
    r = dsp.rng("pit")
    s = Scene("pit").bed(-5, [hp(70, 1), lp(600, 1)], 1.0, 0.45, 0.35).bed(-1, [bp(3000, 0.6)], 0.05, 0.6, 0.6)
    # A generator over the rim.
    t = np.arange(N) / N
    hum = sum(np.sin(2 * np.pi * round(hz * SECONDS) * t) * g for hz, g in ((47, 1), (94, 0.7), (141, 0.5), (188, 0.3)))
    s.x += 0.16 * hum[:, None] * (1 + 0.2 * dsp.wander(N, "genny", 2))[:, None]
    for k in range(6):
        at = r.uniform(0, 24)
        when = np.cumsum(r.exponential(0.09, 14))
        pebbles = dsp.grains(secs(2.4), when.clip(0, 2.2), r.lognormal(-0.6, 0.5, 14), r.uniform(700, 1900, 14), r.uniform(0.01, 0.04, 14), "pebble %d" % k)
        s.add(at, pebbles, 0.8, r.uniform(-0.9, 0.9))
    return s.far(2.6, 0.6, 2200).x


def top_deck():
    r = dsp.rng("deck")
    s = Scene("deck").bed(-5, [hp(50, 1), lp(380, 1)], 1.0, 0.25, 0.3).bed(-3, [bp(900, 0.6)], 0.22, 0.4, 0.25)
    for k in range(5):
        s.add(r.uniform(0, 24), horn_far(r), r.uniform(0.2, 0.4), r.uniform(-0.9, 0.9))
    # Extractor fan on the stair tower.
    t = np.arange(N) / N
    fan = sum(np.sin(2 * np.pi * round(hz * SECONDS) * t) * g for hz, g in ((58, 1), (116, 0.6), (232, 0.25)))
    s.x += (0.16 * fan * (1 + 0.3 * np.sin(2 * np.pi * round(1.6 * SECONDS) * t)))[:, None]
    for k in range(2):
        s.add(r.uniform(0, 24), flap(r), 0.9, r.uniform(-0.9, 0.9))
    return s.far(1.8, 0.45, 1900).x


def whiteout():
    r = dsp.rng("white")
    s = Scene("white").bed(-5, [hp(90, 1), lp(700, 1)], 0.8, 0.55, 0.3)
    for k, hz in enumerate((420, 610, 880, 1240)):
        for c in range(2):
            w = filt(dsp.shaped_noise(N, "whine %d %d" % (k, c), -2), bp(hz, 18), loop=True)
            s.x[:, c] += 0.3 * w / np.std(w) * np.clip(0.25 + 0.9 * dsp.wander(N, "gust %d" % k, 0.45), 0, None) ** 1.3
    s.bed(0, [hp(3500, 1), lp(9000, 2)], 0.07, 0.7, 0.6)
    for k in range(3):
        s.add(r.uniform(0, 24), ice_ping(secs(0.7), "pond %d" % k, r), 0.35, r.uniform(-0.9, 0.9))
    for k in range(3):
        s.add(r.uniform(0, 24), clink("lift cable %d" % k, r.uniform(500, 700), 1.0), 0.18, 0.5)
    return s.far(2.4, 0.45, 2400).x


def final_call():
    r = dsp.rng("airport")
    s = Scene("airport").bed(-5, [hp(50, 1), lp(420, 1)], 1.0, 0.4, 0.3)
    # Crickets in the long grass, in two choirs.
    t = np.arange(N) / N
    for c, (hz, rate) in enumerate(((4150, 13), (4420, 15))):
        chirp = np.clip(np.sin(2 * np.pi * round(rate * SECONDS) * t), 0, 1) ** 2
        phrase = np.clip(0.4 + dsp.wander(N, "choir %d" % c, 0.7), 0, 1)
        s.x[:, c] += 0.09 * np.sin(2 * np.pi * round(hz * SECONDS) * t) * chirp * phrase
    # Halyard against a flagpole.
    at = 0.0
    while at < 23.5:
        s.add(at, clink("pole %d" % int(r.integers(3)), 610, 0.8), r.uniform(0.08, 0.22), 0.6)
        at += r.exponential(1.1) + 0.35
    # One that did get away, long ago.
    m = secs(11)
    jet = filt(dsp.shaped_noise(m, "far jet", -5), hp(70, 1), lp(480, 2)) * np.hanning(m)
    s.add(7.0, jet / np.std(jet), 0.9, -0.3)
    return s.far(2.2, 0.4, 3800).x


MAPS = (old_town, spillway, breakers_beach, last_ride, blast_pit, top_deck, whiteout, final_call)


# Roads: what the tyres say on anything but tarmac


def crackle(n, name, count, centre, spread, t60, low=200):
    r = dsp.rng(name)
    return dsp.grains(n, r.uniform(0, n / SR, count), r.lognormal(-1.1, 0.7, count),
                      np.exp(r.normal(np.log(centre), spread, count)).clip(low, 9000), r.uniform(*t60, count), name, True)


def wash(n, name, tilt, curves, churn=0.4, rate=12):
    x = filt(dsp.shaped_noise(n, name, tilt), *curves, loop=True)
    return x / np.std(x) * (1 + churn * dsp.wander(n, name + " c", rate))


def snow():
    n = secs(3.6)
    r = dsp.rng("snow road")
    x = 0.8 * wash(n, "snow", -3, [hp(180, 1), peak(620, 0.8, 5), lp(2600, 2)], 0.3)
    squeak = np.zeros(n)
    for at in np.arange(0, 3.6, 0.033):
        m = secs(0.045)
        dsp.put(squeak, secs(at + r.uniform(0, 0.02)), filt(r.standard_normal(m), bp(r.uniform(700, 1500), 2.2)) * np.hanning(m), r.lognormal(-0.5, 0.5), True)
    return x + 0.9 * squeak / np.std(squeak)


def ice():
    n = secs(3.6)
    x = 0.7 * wash(n, "ice road", -1, [hp(900, 1), peak(3100, 1.0, 5), lp(7500, 2)], 0.3) + 0.5 * wash(n, "ice low", -5, [bp(210, 1.2)])
    c = crackle(n, "ice bits", 260, 3300, 0.4, (0.006, 0.03))
    return x + 0.4 * c / np.std(c)


def sand():
    n = secs(3.4)
    return wash(n, "sand", -2, [hp(260, 1), peak(1500, 0.6, 5), lp(5200, 2)], 0.35) + 0.6 * wash(n, "sand low", -5, [bp(140, 0.8)], 0.5, 8)


def plates():
    """Steel deck: joints knocking past and the hollow underneath."""
    n = secs(3.2)
    r = dsp.rng("plates")
    hum = sum(filt(dsp.shaped_noise(n, "plate %d" % k, -2), bp(hz, 9), loop=True) for k, hz in enumerate((165, 290, 470, 730, 1120)))
    x = hum / np.std(hum) + 0.4 * wash(n, "plate rub", -2, [hp(700, 1), lp(4500, 2)])
    knocks = np.zeros(n)
    for k in range(16):
        m = secs(0.25)
        dsp.put(knocks, secs(0.2 * k + r.uniform(0, 0.03)), clink("joint", 230, 0.16)[:m], r.uniform(0.5, 1), True)
    return x + 0.8 * knocks / np.std(knocks)


def boards():
    n = secs(3.2)
    r = dsp.rng("boards")
    x = np.zeros(n)
    for k in range(58):
        dsp.put(x, secs(3.2 * k / 58 + r.uniform(0, 0.012)), dsp.norm(plank(secs(0.2), "board %d" % (k % 7), r, 190 + 23 * (k % 7))), r.uniform(0.5, 1), True)
    return x / np.std(x) + 0.5 * wash(n, "board rub", -4, [bp(330, 0.7)])


def wet():
    n = secs(3.4)
    return wash(n, "spray", -1, [hp(700, 1), peak(2800, 0.7, 4), lp(8000, 2)], 0.25, 16) + 0.7 * wash(n, "slosh", -4, [bp(330, 0.8)], 0.6, 9)


# Objects


def fire():
    n = secs(6.0)
    r = dsp.rng("fire")
    roar = wash(n, "fire roar", -5, [hp(55, 1), lp(520, 1)], 0.6, 7)
    lick = wash(n, "fire lick", -3, [bp(900, 0.6)], 0.8, 11)
    x = roar + 0.3 * lick
    snaps = np.zeros(n)
    for k in range(75):
        m = secs(0.05)
        dsp.put(snaps, secs(r.uniform(0, 6)), filt(r.standard_normal(m), bp(r.uniform(900, 4200), 1.5)) * dsp.decay(m, 0.03), r.lognormal(-0.8, 0.8), True)
    return x + 0.45 * snaps / np.std(snaps)


def gas_flame():
    n = secs(5.0)
    return (wash(n, "jet flame", -2, [hp(200, 1), peak(1300, 0.8, 6), lp(5200, 2)], 0.25, 9)
            + 0.9 * wash(n, "jet throat", -5, [bp(120, 0.9)], 0.6, 13))


def water():
    n = secs(7.0)
    c = crackle(n, "drops", 900, 1500, 0.6, (0.008, 0.04))
    return (wash(n, "torrent", -3.5, [hp(50, 1), lp(1300, 1)], 0.3, 5) + 0.35 * wash(n, "foam", -1, [hp(1200, 1), lp(6500, 2)], 0.3, 6)
            + 0.15 * c / np.std(c))


def slide():
    """Snow or rubble still coming, for a chase."""
    n = secs(7.0)
    c = crackle(n, "slide", 500, 260, 0.5, (0.04, 0.12), 90)
    return wash(n, "slide low", -5, [hp(32, 2), lp(420, 1)], 0.45, 5) + 0.3 * wash(n, "slide high", -2, [hp(600, 1), lp(3500, 2)], 0.4, 6) + 0.4 * c / np.std(c)


def steel_roll():
    """Something round, steel and several storeys tall, on the move. One turn is six seconds."""
    n = secs(6.0)
    r = dsp.rng("wheel")
    x = np.zeros(n)
    for k in range(16):
        m = secs(1.2)
        spoke = dsp.modes(m, r.uniform(55, 75) * np.array([1, 2.76, 5.4, 8.9, 13.3]), [0.9, 0.6, 0.4, 0.25, 0.15], [1, 0.9, 0.7, 0.5, 0.3], "spoke %d" % k)
        dsp.put(x, secs(6.0 * k / 16 + r.uniform(0, 0.03)), dsp.norm(spoke), r.uniform(0.5, 1), True)
        if k % 2:
            dsp.put(x, secs(6.0 * k / 16 + 0.12), dsp.norm(rebar(secs(0.5), "cabin", r)), 0.12, True)
    return x / np.std(x) + 0.9 * wash(n, "wheel ground", -5, [hp(35, 2), lp(330, 1)], 0.5, 6)


def jet():
    n = secs(5.0)
    t = np.arange(n) / n
    whine = sum(np.sin(2 * np.pi * round(hz * 5) * t + 2 * dsp.wander(n, "fan %d" % hz, 3)) * g for hz, g in ((1480, 1), (2215, 0.6), (2960, 0.4), (3340, 0.3)))
    return (wash(n, "jet", -3, [hp(60, 1), peak(300, 0.6, 4), lp(3200, 1)], 0.2, 14) + 0.22 * whine)


def car_fire():
    """An engine bay alight, close and small."""
    n = secs(4.0)
    r = dsp.rng("bay")
    x = wash(n, "bay", -4, [hp(160, 1), peak(480, 0.8, 5), lp(2200, 1)], 0.8, 12)
    s = np.zeros(n)
    for k in range(90):
        m = secs(0.04)
        dsp.put(s, secs(r.uniform(0, 4)), filt(r.standard_normal(m), bp(r.uniform(1200, 5000), 1.6)) * dsp.decay(m, 0.022), r.lognormal(-0.8, 0.7), True)
    return x + 0.6 * s / np.std(s)


ROADS = (snow, ice, sand, plates, boards, wet)
OBJECTS = (fire, gas_flame, water, slide, steel_roll, jet, car_fire)


def build(f):
    if f in MAPS:
        dsp.save("places/" + f.__name__, filt_two(f()), -30, True, 3)
    else:
        # Spiky loops need finer coding and a longer lull, or the seam can be heard.
        spiky = f in (snow, car_fire)
        dsp.save("loops/" + f.__name__, f(), -20, True, 8 if spiky else 6, calm_for=3000 if spiky else 900)


def filt_two(x):
    return np.stack([filt(c, hp(35, 2), loop=True) for c in x.T], 1)


ALL = {f.__name__: f for f in MAPS + ROADS + OBJECTS}


def main():
    for f in ALL.values():
        build(f)


if __name__ == "__main__":
    for one in sys.argv[1:] or ALL:
        build(ALL[one])
