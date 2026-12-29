"""Things coming down: charges, cracks, the groan before a fall, the fall, the landing."""
import numpy as np

import dsp
from dsp import bp, filt, hp, lp, peak, secs, shelf
from impacts import panel_ring, thud


def bricks(n, when, name, centre=620, size=0.6, loop=False):
    """Bricks and stones landing at the given times. Low ones are large and rarer."""
    r = dsp.rng(name)
    count = len(when)
    hz = np.exp(r.normal(np.log(centre), size, count)).clip(110, 5500)
    amp = r.lognormal(-1.0, 0.75, count) * (hz / centre) ** -0.45
    t60 = np.clip(38.0 / hz, 0.008, 0.16) * r.uniform(0.6, 1.5, count)
    return dsp.grains(n, when, amp, hz, t60, name, loop, 1.1)


def snap(n, name, spread, hits, low):
    """Masonry splitting: several breaks packed into a few hundredths of a second."""
    r = dsp.rng(name)
    x = np.zeros(n)
    for k in range(hits):
        m = secs(0.35)
        hz = np.exp(r.uniform(np.log(low), np.log(2400), 9))
        stone = dsp.modes(m, hz, 0.02 + 26.0 / hz * r.uniform(0.6, 1.2, 9), r.uniform(0.4, 1, 9), name + str(k))
        edge = filt(dsp.shaped_noise(m, "%s edge %d" % (name, k), -1), hp(500, 1), lp(7500, 2)) * dsp.decay(m, 0.04)
        dsp.put(x, secs(spread * (k / hits) ** 1.6), dsp.blend((1.0, stone), (1.0, edge)), r.uniform(0.5, 1.0) * 0.85 ** k)
    return x


def charge():
    """Magnet clamp on steel, ratchet, two armed beeps."""
    n = secs(1.15)
    x = np.zeros(n)
    m = secs(0.5)
    clamp = dsp.blend((1.0, thud(m, 190, 88, 0.2, "clamp")), (0.8, panel_ring(m, 410, 18, 0.28, "clamp ring")))
    dsp.put(x, 0, clamp, 1.0)
    for k in range(4):
        m = secs(0.06)
        dsp.put(x, secs(0.16 + 0.045 * k), dsp.modes(m, [1500, 2350, 3900], [0.03, 0.02, 0.01], [1, 0.7, 0.4], "pawl"), 0.22)
    for k, at in enumerate((0.45, 0.62)):
        m = secs(0.13 if k == 0 else 0.3)
        t = dsp.taxis(m)
        tone = np.tanh(2.5 * np.sin(2 * np.pi * 880 * t)) * np.minimum(1, t / 0.004) * dsp.decay(m, 0.3 + 0.4 * k)
        dsp.put(x, secs(at), filt(tone, bp(1300, 0.7)), 0.4)
    return dsp.room(x, 0.6, 0.3, "town", 2400)


def crack(i):
    """One charge has gone off inside the wall. Variant 2 is the deeper, second-stage one."""
    name = "masonry %d" % i
    r = dsp.rng(name)
    n = secs(2.8)
    x = 1.0 * dsp.norm(snap(n, name, 0.16 + 0.06 * i, 6 + 2 * i, 300 - 90 * i))
    bang = dsp.blend(
        (1.0, filt(dsp.shaped_noise(n, name + " bang", -4), lp(1400, 2), peak(420, 0.8, 6)) * dsp.decay(n, 0.4, 0.001)),
        (0.8, thud(n, 105 - 15 * i, 44, 0.75, name + " thump")))
    x += 1.1 * bang
    # A crack runs up the wall after the bang.
    at = 0.22
    while at < 0.95 + 0.2 * i:
        m = secs(0.2)
        dsp.put(x, secs(at), snap(m, "%s run %.3f" % (name, at), 0.01, 2, 420), r.uniform(0.2, 0.5) * (1.3 - at))
        at += r.exponential(0.075) + 0.02
    count = 230 + 90 * i
    when = 0.12 + r.gamma(1.7, 0.42, count)
    x += 0.38 * dsp.norm(bricks(n, when, name + " spill", 1000) * dsp.env(n, [(0, 1), (2.8, 0.3)]))
    return dsp.room(dsp.sat(x, 1.8, 0.1), 1.3, 0.35, "town", 1900, 0.04)


def groan():
    """Three seconds of a structure losing the argument, worse and worse, then it goes."""
    n = secs(3.25)
    t = dsp.taxis(n)
    r = dsp.rng("groan")
    rise = np.clip(t / 3.0, 0, 1)
    x = np.zeros(n)
    # Stick-slip: a slow, uneven train of slips drives the long members.
    for voice, (start, hz, gain) in enumerate([(0.0, 74, 1.0), (0.55, 118, 0.9), (1.5, 163, 0.8), (2.15, 97, 1.1)]):
        slips = np.zeros(n)
        at = start
        k = 0
        while at < 3.1:
            u = at / 3.0
            slips[min(secs(at), n - 1)] += r.uniform(0.5, 1.2) * (0.45 + 0.75 * u)
            # The rate swells and sags in long strokes, like a door the size of a house.
            rate = (26 + 13 * voice) * (0.55 + 0.6 * np.sin(2.1 * at + voice * 1.7) ** 2 + 0.35 * u)
            at += r.normal(1, 0.09) / rate
            k += 1
        bend = [hz * r.uniform(0.96, 1.04) * m for m in (1, 1.93, 3.1, 4.55, 6.4, 9.1, 13.3)]
        body = sum(filt(slips, bp(f, 13 - j)) * (0.95 ** j) for j, f in enumerate(bend))
        edge = dsp.env(n, [(0, 0), (start, 0), (start + 0.25, 1), (3.0, 1), (3.12, 0.2), (3.25, 0)])
        x += gain * body / np.std(body) * edge
    x = dsp.norm(dsp.sat(x / 5, 1.6, 0.15))
    # Splitting, closer and closer together.
    at = 0.35
    pops = np.zeros(n)
    while at < 3.05:
        m = secs(0.3)
        dsp.put(pops, secs(at), snap(m, "pop %.4f" % at, 0.02, 3, 260), r.uniform(0.3, 0.8) * (0.4 + 0.25 * at))
        at += 0.05 + r.exponential(0.42 - 0.115 * at)
    grit = bricks(n, 3.15 * r.random(420) ** 0.6, "groan grit", 1500)
    low = filt(dsp.shaped_noise(n, "groan low", -5), bp(58, 0.8)) * rise ** 1.5
    x = 0.8 * x + 0.9 * dsp.norm(pops) + 0.22 * dsp.norm(grit) + 0.5 * dsp.norm(low)
    return dsp.room(x * dsp.env(n, [(0, 0), (0.12, 1), (3.1, 1), (3.25, 0)]), 0.9, 0.35, "town", 1700, 0.04)


def fall():
    """Air pushed aside by something very large, and its own weight breaking it on the way."""
    n = secs(4.4)
    t = dsp.taxis(n)
    r = dsp.rng("fall")
    up = np.clip(t / 3.4, 0, 1) ** 1.8
    tail = dsp.env(n, [(0, 0), (0.05, 0.6), (3.4, 1), (4.0, 0.35), (4.4, 0)])
    noise = dsp.shaped_noise(n, "fall air", -3)
    # The whoosh climbs in pitch: crossfade fixed bands.
    air = np.zeros(n)
    for k, hz in enumerate(np.geomspace(140, 1300, 7)):
        near = np.exp(-((np.log2(140) + up * np.log2(1300 / 140) - np.log2(hz)) / 0.75) ** 2)
        band = filt(noise, bp(hz, 1.1))
        air += near * band / np.std(band)
    air *= (0.18 + up) * (1 + 0.25 * dsp.wander(n, "fall flutter", 11))
    low = filt(dsp.shaped_noise(n, "fall low", -6), lp(95, 2)) * (0.35 + up) * (1 + 0.5 * dsp.wander(n, "fall churn", 8))
    first = snap(n, "fall break", 0.22, 9, 150)
    bits = bricks(n, 0.1 + 3.4 * r.random(520) ** 0.65, "fall bits", 800)
    x = 0.55 * dsp.norm(air) + 0.7 * dsp.norm(low) + 0.75 * dsp.norm(first) + 0.28 * dsp.norm(bits)
    return dsp.room(x * tail, 1.0, 0.3, "town", 2000, 0.04)


def collapse(i):
    """Several hundred tonnes of brick arriving, then a very long time settling."""
    name = "collapse %d" % i
    r = dsp.rng(name)
    n = secs(7.5)
    hit = np.zeros(n)
    # The mass lands in sections.
    starts = [0.0, 0.09, 0.2, 0.38, 0.62, 0.95, 1.4]
    for k, at in enumerate(starts):
        m = secs(2.2)
        g = 0.82 ** k * (1 if k == 0 else r.uniform(0.6, 1.0))
        thump = dsp.blend(
            (0.75, thud(m, r.uniform(70, 95), 31, 1.5 if k == 0 else 0.7, "%s %d" % (name, k))),
            (1.0, filt(dsp.shaped_noise(m, "%s body %d" % (name, k), -4), hp(90, 1), lp(1900, 2), peak(330, 0.7, 7))
             * dsp.decay(m, 0.75 if k == 0 else 0.45, 0.002)),
            (0.45, filt(dsp.shaped_noise(m, "%s top %d" % (name, k), -1), hp(900, 1), lp(8000, 2))
             * dsp.decay(m, 0.22, 0.001)))
        dsp.put(hit, secs(at + r.uniform(0, 0.03)), thump, g)
        dsp.put(hit, secs(at), snap(secs(0.6), "%s snap %d" % (name, k), 0.06, 6, 170), 0.45 * g)
    hit = dsp.norm(dsp.sat(hit, 2.8, 0.12))
    # Rubble pouring: thousands of pieces, big ones first.
    count = 2600
    when = r.gamma(1.35, 0.95, count)
    when = when[when < 7.2]
    pour = bricks(n, when, name + " pour", 520, 0.7) * dsp.env(n, [(0, 1.1), (1.2, 0.9), (3, 0.55), (7.5, 0.18)])
    late = np.concatenate([1.4 + 5.2 * r.random(46) ** 1.5, [2.2, 2.9, 3.05, 4.1]])
    lumps = bricks(n, late, name + " lumps", 230, 0.3) * dsp.env(n, [(0, 1), (7.5, 0.25)])
    steel = np.zeros(n)
    for k in range(6):
        m = secs(1.1)
        dsp.put(steel, secs(r.uniform(0.3, 3.0)), dsp.norm(panel_ring(m, r.uniform(110, 420), 22, 0.7, name + "s%d" % k)),
                r.uniform(0.4, 1))
    roar = filt(dsp.shaped_noise(n, name + " roar", -5), hp(40, 2), lp(750, 1)) * dsp.env(
        n, [(0, 0), (0.08, 1), (1.0, 0.8), (2.4, 0.3), (5, 0.07), (7.5, 0)]) * (1 + 0.45 * dsp.wander(n, name + " r", 7))
    dust = filt(dsp.shaped_noise(n, name + " dust", -1), hp(1300, 1), lp(5200, 2)) * dsp.env(
        n, [(0, 0), (0.3, 0.7), (1.0, 1), (3.0, 0.4), (7.5, 0)])
    x = hit + 0.62 * dsp.norm(pour) + 0.4 * dsp.norm(lumps) + 0.14 * dsp.norm(steel) + 0.5 * dsp.norm(roar) + 0.055 * dsp.norm(dust)
    return dsp.room(x, 2.3, 0.4, "town", 1400, 0.06) * dsp.env(n, [(0, 1), (6.4, 1), (7.5, 0)])


def rattle(i):
    """Some time later, something else lets go."""
    name = "after %d" % i
    r = dsp.rng(name)
    n = secs(3.6)
    when = []
    for _ in range(4 + i):
        at = r.uniform(0.0, 2.4)
        when += list(at + np.cumsum(r.exponential(0.035, r.integers(12, 40))))
    when = np.array([w for w in when if w < 3.4])
    x = bricks(n, when, name, 700, 0.55)
    m = secs(1.0)
    dsp.put(x, secs(r.uniform(0.3, 1.8)), dsp.norm(panel_ring(m, r.uniform(180, 330), 18, 0.6, name)), 1.0)
    x = filt(x, lp(3000, 1))
    return dsp.room(x, 1.6, 0.8, "far", 1500, 0.05)


def small_warning():
    """A sign or barrel losing its last bolt: 1.6 seconds of thin metal creak."""
    n = secs(1.7)
    r = dsp.rng("small creak")
    slips = np.zeros(n)
    at = 0.02
    while at < 1.55:
        slips[secs(at)] += r.uniform(0.5, 1.2)
        at += r.normal(1, 0.1) / (38 + 55 * np.sin(3.1 * at + 0.4) ** 2)
    body = sum(filt(slips, bp(f, 15)) for f in (330, 545, 790, 1240, 1810, 2600))
    x = dsp.norm(dsp.sat(body / np.std(body) / 4, 1.3, 0.1)) * dsp.env(n, [(0, 0), (0.1, 0.7), (1.5, 1), (1.7, 0)])
    for at in (0.5, 0.98, 1.5):
        m = min(secs(0.25), n - secs(at))
        dsp.put(x, secs(at), dsp.norm(panel_ring(m, r.uniform(600, 900), 12, 0.15, "bolt %.2f" % at)), 0.8)
    return dsp.room(x, 0.5, 0.3, "street", 2800)


def main():
    dsp.save("demolition/charge_planted", charge(), -18)
    for i in (1, 2):
        dsp.save("demolition/masonry_crack_%d" % i, crack(i), -14)
    dsp.save("demolition/groan", filt(groan(), shelf(800, -7)), -15)
    dsp.save("demolition/fall", fall(), -15)
    for i in (1, 2):
        dsp.save("demolition/collapse_%d" % i, collapse(i), -10.5)
        dsp.save("demolition/rattle_%d" % i, rattle(i), -22)
    dsp.save("demolition/small_warning", filt(small_warning(), shelf(4000, -3)), -20)


if __name__ == "__main__":
    main()
