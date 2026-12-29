"""What a big piece is made of decides how it goes. Brick is in demolition.py; here are
steel, timber, concrete, rock, snow, ice and gas, each with the same five moments:

  crack_1, crack_2     a charge has gone off in it
  groan                the three seconds of warning
  fall                 on the way down, cut off by the landing
  collapse_1, _2       the landing, and a long time settling
"""
import sys

import numpy as np

import dsp
from demolition import bricks, snap
from dsp import bp, filt, hp, lp, peak, secs, shelf
from impacts import panel_ring, thud
from weapons import explosion

GROAN = 3.25
FALL = 4.4


# Building blocks


def slips(n, name, start, end, rate, swell, rough=0.09):
    """Stick-slip: a train of tiny releases, rate(u) a second, that makes things creak."""
    r = dsp.rng(name)
    x = np.zeros(n)
    at = start
    while at < end:
        u = at / end
        x[min(secs(at), n - 1)] += r.uniform(0.5, 1.2) * (0.4 + 0.8 * u)
        at += max(r.normal(1, rough), 0.2) / (rate * (0.5 + swell * np.sin(2.3 * at + rate) ** 2 + 0.5 * u))
    return x


def creak(n, name, hz, start, end, rate, ratios, q, swell=0.7, rough=0.09):
    """Slips driving a member that rings at hz times each ratio."""
    s = slips(n, name, start, end, rate, swell, rough)
    x = sum(filt(s, bp(hz * k, q)) * 0.93 ** j for j, k in enumerate(ratios))
    return x / (np.std(x) + 1e-12) * dsp.env(n, [(0, 0), (start, 0), (start + 0.2, 1), (end, 1), (end + 0.12, 0), (99, 0)])


def boom(n, name, hz, t60, top=1900, bright=0.4):
    """Weight arriving: low thump, dark body, a little edge."""
    return dsp.blend(
        (0.8, thud(n, hz, hz * 0.4, t60, name)),
        (1.0, filt(dsp.shaped_noise(n, name + " body", -4), hp(80, 1), lp(top, 2), peak(320, 0.7, 7)) * dsp.decay(n, t60 * 0.6, 0.002)),
        (bright, filt(dsp.shaped_noise(n, name + " edge", -1), hp(900, 1), lp(8000, 2)) * dsp.decay(n, 0.2, 0.001)))


def bang(n, name, hz=100):
    """The charge itself, same in every material."""
    return dsp.blend((1.0, filt(dsp.shaped_noise(n, name + " bang", -4), lp(1400, 2), peak(420, 0.8, 6)) * dsp.decay(n, 0.38, 0.001)),
                     (0.8, thud(n, hz, 44, 0.7, name + " thump")))


def noise_bed(n, name, tilt, curves, points, churn=0.3, rate=9):
    x = filt(dsp.shaped_noise(n, name, tilt), *curves)
    return x / np.std(x) * dsp.env(n, points) * (1 + churn * dsp.wander(n, name + " churn", rate))


def rush(n, name, low, high, strength=1.0):
    """Air pushed aside, climbing in pitch until the landing."""
    t = dsp.taxis(n)
    up = np.clip(t / 3.4, 0, 1) ** 1.8
    noise = dsp.shaped_noise(n, name, -3)
    x = np.zeros(n)
    for hz in np.geomspace(low, high, 7):
        band = filt(noise, bp(hz, 1.1))
        x += np.exp(-((np.log2(low) + up * np.log2(high / low) - np.log2(hz)) / 0.75) ** 2) * band / np.std(band)
    return dsp.norm(x * (0.2 + up) * (1 + 0.25 * dsp.wander(n, name + " flutter", 10))) * strength


def fall_shape(n):
    return dsp.env(n, [(0, 0), (0.05, 0.6), (3.4, 1), (4.0, 0.35), (4.4, 0)])


def groan_shape(n):
    return dsp.env(n, [(0, 0), (0.12, 0.8), (3.1, 1), (3.25, 0)])


def scatter(n, make, count, name, spread, first=0.0, fade=0.75):
    """`count` separate blows, crowded at the start, each quieter: make(k, r) gives one."""
    r = dsp.rng(name + " scatter")
    x = np.zeros(n)
    at = first
    for k in range(count):
        one = dsp.norm(make(k, r))
        dsp.put(x, secs(at), one, (1.0 if k == 0 else r.uniform(0.45, 1.0)) * fade ** (k * 0.6))
        at += spread * r.uniform(0.4, 1.6) * (1 + 0.35 * k)
    return x


def finish(x, wet=0.4, seconds=2.2, dark=1500):
    n = len(x)
    return dsp.room(x, seconds, wet, "town", dark, 0.05) * dsp.env(n, [(0, 1), (n / dsp.SR - 1.1, 1), (n / dsp.SR, 0)])


# Steel: long members that sing, bolts that shear, lattice folding


def girder(n, name, hz, t60, count=26):
    """Free bar modes: partials far apart and stretching."""
    k = np.arange(1, count + 1)
    r = dsp.rng(name)
    f = hz * ((k + 0.5) / 1.5) ** 2 * r.uniform(0.98, 1.02, count)
    f = np.concatenate([f[f < 7000], f[f < 1500] * r.uniform(1.03, 1.09)])
    return dsp.modes(n, f, t60 * (hz / f) ** 0.4 * r.uniform(0.6, 1.3, len(f)), r.uniform(0.4, 1, len(f)) / (f / hz) ** 0.25, name)


def bolt(m, name, r):
    return dsp.blend((1.0, dsp.modes(m, r.uniform(900, 1700) * np.array([1, 1.62, 2.7, 4.1]), [0.16, 0.1, 0.07, 0.04], [1, 0.7, 0.5, 0.3], name)),
                     (0.8, filt(r.standard_normal(m), hp(1500, 1), lp(8500, 2)) * dsp.decay(m, 0.02)),
                     (0.6, thud(m, 260, 120, 0.06, name)))


def steel_crack(i):
    name = "steel crack %d" % i
    r = dsp.rng(name)
    n = secs(2.8)
    x = 1.1 * bang(n, name, 105 - 10 * i) + 1.0 * dsp.norm(girder(n, name, 62 - 12 * (i - 1), 1.7))
    for k in range(3 + 3 * i):
        dsp.put(x, secs(0.15 + r.gamma(1.6, 0.28)), dsp.norm(bolt(secs(0.35), name + str(k), r)), r.uniform(0.2, 0.55))
    x += 0.5 * dsp.norm(creak(n, name + " after", 160 - 30 * i, 0.4, 1.9, 30, (1, 2.76, 5.4, 8.9), 22))
    return finish(dsp.sat(x, 1.7, 0.1), 0.35, 1.4, 2200)


def steel_groan():
    n = secs(GROAN)
    r = dsp.rng("steel groan")
    ratios = (1, 1.58, 2.76, 4.1, 5.4, 8.93)
    x = (creak(n, "sg a", 88, 0.0, 3.1, 24, ratios, 26) + 0.9 * creak(n, "sg b", 131, 0.5, 3.1, 37, ratios, 24)
         + 0.8 * creak(n, "sg c", 207, 1.3, 3.1, 55, ratios, 20) + 0.8 * creak(n, "sg d", 61, 1.9, 3.1, 19, ratios, 26))
    x = dsp.norm(dsp.sat(x / 5, 1.5, 0.1))
    at = 0.4
    while at < 3.0:
        dsp.put(x, secs(at), dsp.norm(bolt(secs(0.35), "sg %.3f" % at, r)), r.uniform(0.25, 0.5) * (0.5 + 0.2 * at))
        at += 0.06 + r.exponential(0.5 - 0.13 * at)
    return dsp.room(x * groan_shape(n), 1.1, 0.35, "town", 2000, 0.04)


def steel_fall():
    n = secs(FALL)
    r = dsp.rng("steel fall")
    x = 0.55 * rush(n, "steel air", 150, 1500) + 0.7 * dsp.norm(creak(n, "sf", 74, 0.05, 3.6, 34, (1, 1.58, 2.76, 5.4, 8.9), 18, 0.9, 0.15))
    for k in range(16):
        dsp.put(x, secs(0.02 + 3.2 * r.random() ** 0.8), dsp.norm(bolt(secs(0.35), "sf %d" % k, r)), r.uniform(0.2, 0.5))
    return dsp.room(x * fall_shape(n), 1.0, 0.3, "town", 2200, 0.04)


def steel_collapse(i):
    name = "steel collapse %d" % i
    n = secs(6.5)

    def blow(k, r):
        m = secs(2.6)
        return dsp.blend((1.0, boom(m, "%s %d" % (name, k), r.uniform(75, 105), 1.1 if k == 0 else 0.5, 2200, 0.5)),
                         (0.75, girder(m, "%s g%d" % (name, k), r.uniform(38, 95), r.uniform(1.0, 2.0))),
                         (0.5, panel_ring(m, r.uniform(120, 320), 30, 0.7, "%s p%d" % (name, k))))
    hit = dsp.norm(dsp.sat(dsp.norm(scatter(n, blow, 9, name, 0.13)), 3.0, 0.12))
    r = dsp.rng(name)
    folds = dsp.grains(n, 2.2 * r.random(700) ** 2, r.lognormal(-0.8, 0.7, 700), np.exp(r.uniform(np.log(260), np.log(4200), 700)),
                       r.uniform(0.02, 0.09, 700), name + " folds")
    late = np.zeros(n)
    for k in range(12):
        m = secs(1.4)
        dsp.put(late, secs(1.0 + 4.0 * r.random() ** 1.5), dsp.norm(girder(m, name + " late %d" % k, r.uniform(140, 420), 0.7)), r.uniform(0.3, 1) * 0.92 ** k)
    sway = creak(n, name + " sway", 92, 1.6, 4.8, 15, (1, 1.58, 2.76, 5.4), 26) * dsp.env(n, [(0, 1), (2, 1), (5, 0.1), (9, 0)])
    x = hit + 0.55 * dsp.norm(folds) + 0.4 * dsp.norm(late) + 0.16 * dsp.norm(sway)
    x += 0.4 * dsp.norm(noise_bed(n, name + " roar", -5, [hp(40, 2), lp(700, 1)], [(0, 0), (0.06, 1), (1.2, 0.5), (3.5, 0)]))
    return finish(x, 0.4, 2.2, 1900)


# Timber: fibres tearing, planks clattering


def plank(m, name, r, hz=None):
    f = (hz or np.exp(r.uniform(np.log(170), np.log(620)))) * np.array([1, 2.6, 4.9, 7.6])
    return dsp.blend((1.0, dsp.modes(m, f, [0.12, 0.07, 0.04, 0.025], [1, 0.7, 0.5, 0.3], name)),
                     (0.6, filt(r.standard_normal(m), lp(3200, 2), hp(200, 1)) * dsp.decay(m, 0.03)))


def splinter(m, name, r):
    """A beam parting: a crackle that runs away with itself, then the break."""
    x = np.zeros(m)
    end = r.uniform(0.1, 0.3)
    at = 0.0
    while at < end:
        k = secs(0.03)
        dsp.put(x, secs(at), filt(r.standard_normal(k), bp(r.uniform(700, 2800), 1.6)) * dsp.decay(k, 0.012), r.uniform(0.3, 1.0))
        at += r.exponential(0.028) * (1.3 - at / end)
    tail = m - secs(end)
    dsp.put(x, secs(end), dsp.norm(plank(tail, name, r, r.uniform(150, 300))), 1.6)
    dsp.put(x, secs(end), filt(r.standard_normal(tail), hp(600, 1), lp(7000, 2)) * dsp.decay(tail, 0.05), 0.6)
    return x


def timber_crack(i):
    name = "timber crack %d" % i
    r = dsp.rng(name)
    n = secs(2.4)
    x = 0.9 * bang(n, name, 115)
    for k in range(3 + 2 * i):
        dsp.put(x, secs(0.05 + 0.24 * k * r.uniform(0.6, 1.2)), dsp.norm(splinter(secs(0.6), name + str(k), r)), 0.95 * 0.85 ** k)
    for k in range(6 + 4 * i):
        dsp.put(x, secs(0.35 + r.gamma(1.8, 0.28)), dsp.norm(plank(secs(0.3), name + " p%d" % k, r)), r.uniform(0.15, 0.45))
    return finish(dsp.sat(x, 1.6, 0.1), 0.3, 1.2, 2200)


def timber_groan():
    n = secs(GROAN)
    r = dsp.rng("timber groan")
    ratios = (1, 1.9, 2.7, 3.9, 5.6)
    x = sum(g * creak(n, "tg %d" % k, hz, at, 3.1, rate, ratios, 9, 1.1, 0.16)
            for k, (hz, at, rate, g) in enumerate([(168, 0, 30, 1), (242, 0.45, 46, 0.9), (331, 1.2, 64, 0.8), (118, 1.8, 22, 1)]))
    x = dsp.norm(dsp.sat(x / 4, 1.3, 0.1))
    at = 0.5
    while at < 2.95:
        dsp.put(x, secs(at), dsp.norm(splinter(secs(0.5), "tg %.3f" % at, r)), r.uniform(0.3, 0.6) * (0.4 + 0.25 * at))
        at += 0.08 + r.exponential(0.5 - 0.13 * at)
    return dsp.room(x * groan_shape(n), 0.8, 0.3, "town", 2200, 0.04)


def timber_fall():
    n = secs(FALL)
    r = dsp.rng("timber fall")
    x = 0.45 * rush(n, "timber air", 180, 1500)
    for k in range(15):
        dsp.put(x, secs(3.3 * r.random() ** 0.85), dsp.norm(splinter(secs(0.6), "tf %d" % k, r)), r.uniform(0.3, 0.8))
    for k in range(40):
        dsp.put(x, secs(0.2 + 3.4 * r.random()), dsp.norm(plank(secs(0.3), "tfp %d" % k, r)), r.uniform(0.1, 0.4))
    return dsp.room(x * fall_shape(n), 0.8, 0.3, "town", 2200, 0.04)


def timber_collapse(i):
    name = "timber collapse %d" % i
    n = secs(5.5)

    def blow(k, r):
        m = secs(1.6)
        x = 1.0 * boom(m, "%s %d" % (name, k), r.uniform(95, 130), 0.7 if k == 0 else 0.4, 2400, 0.4)
        x += 0.8 * dsp.norm(splinter(m, "%s s%d" % (name, k), r))
        return x
    x = dsp.norm(dsp.sat(dsp.norm(scatter(n, blow, 8, name, 0.12)), 2.6, 0.12))
    r = dsp.rng(name)
    clatter = np.zeros(n)
    for k in range(210):
        dsp.put(clatter, secs(min(r.gamma(1.4, 0.8), 5.0)), dsp.norm(plank(secs(0.35), name + " c%d" % k, r)), r.lognormal(-1.0, 0.6))
    x += 0.75 * dsp.norm(clatter * dsp.env(n, [(0, 1), (1.5, 0.8), (5.5, 0.15)]))
    x += 0.35 * dsp.norm(noise_bed(n, name + " roar", -5, [hp(50, 2), lp(900, 1)], [(0, 0), (0.05, 1), (0.9, 0.6), (2.6, 0)]))
    return finish(x, 0.35, 1.6, 1900)


# Concrete: a duller, heavier break, with bars that ping as they let go


def rebar(m, name, r):
    hz = r.uniform(700, 1500)
    glide = dsp.sweep(m, [(0, hz * 1.25), (0.05, hz), (1, hz * 0.98)]) * dsp.decay(m, 0.35, 0.001)
    return glide + 0.6 * dsp.sweep(m, [(0, hz * 3.3), (0.05, hz * 2.76), (1, hz * 2.7)]) * dsp.decay(m, 0.2, 0.001)


def concrete_crack(i):
    name = "concrete crack %d" % i
    r = dsp.rng(name)
    n = secs(2.9)
    x = 1.2 * bang(n, name, 88 - 8 * i) + 0.9 * dsp.norm(snap(n, name, 0.1 + 0.05 * i, 4 + 2 * i, 140))
    for k in range(1 + 2 * i):
        dsp.put(x, secs(0.25 + r.exponential(0.3)), dsp.norm(rebar(secs(0.6), name + str(k), r)), r.uniform(0.12, 0.28))
    x += 0.35 * dsp.norm(bricks(n, (0.1 + r.gamma(1.6, 0.4, 150 + 80 * i)).clip(0, 2.7), name + " spill", 480, 0.7))
    return finish(dsp.sat(x, 1.9, 0.1), 0.4, 1.6, 1600)


def concrete_groan():
    n = secs(GROAN)
    r = dsp.rng("concrete groan")
    x = dsp.norm(creak(n, "cg a", 46, 0, 3.1, 17, (1, 2.1, 3.4, 5.2), 9) + 0.8 * creak(n, "cg b", 71, 0.8, 3.1, 28, (1, 2.1, 3.4, 5.2, 8), 9)
                 + 0.35 * creak(n, "cg c", 410, 1.4, 3.1, 60, (1, 2.76, 5.4), 30))
    grind = noise_bed(n, "cg grind", -3, [bp(240, 0.7)], [(0, 0), (0.4, 0.4), (3.1, 1), (3.25, 0)], 0.6, 13)
    x = x + 0.5 * dsp.norm(grind)
    at = 0.3
    while at < 3.0:
        m = secs(0.35)
        dsp.put(x, secs(at), dsp.norm(snap(m, "cg %.3f" % at, 0.02, 3, 150)), r.uniform(0.3, 0.7) * (0.4 + 0.25 * at))
        if r.random() < 0.35:
            dsp.put(x, secs(at), dsp.norm(rebar(secs(0.5), "cgr %.3f" % at, r)), 0.2)
        at += 0.05 + r.exponential(0.45 - 0.125 * at)
    x += 0.25 * dsp.norm(bricks(n, 3.1 * r.random(300) ** 0.6, "cg grit", 1200))
    return dsp.room(x * groan_shape(n), 1.1, 0.35, "town", 1600, 0.04)


def concrete_fall():
    n = secs(FALL)
    r = dsp.rng("concrete fall")
    x = 0.6 * rush(n, "concrete air", 110, 1000) + 0.8 * dsp.norm(snap(n, "concrete break", 0.35, 9, 110))
    x += 0.6 * dsp.norm(noise_bed(n, "concrete low", -6, [lp(85, 2)], [(0, 0.3), (3.4, 1), (4.4, 0)], 0.5, 8))
    x += 0.3 * dsp.norm(bricks(n, 0.1 + 3.4 * r.random(420) ** 0.65, "concrete bits", 520, 0.7))
    for k in range(7):
        dsp.put(x, secs(3.0 * r.random()), dsp.norm(rebar(secs(0.6), "cf %d" % k, r)), r.uniform(0.08, 0.2))
    return dsp.room(x * fall_shape(n), 1.1, 0.35, "town", 1700, 0.04)


def concrete_collapse(i):
    name = "concrete collapse %d" % i
    n = secs(7.0)

    def blow(k, r):
        m = secs(2.4)
        return dsp.blend((1.0, boom(m, "%s %d" % (name, k), r.uniform(62, 80), 1.7 if k == 0 else 0.8, 1500, 0.35)),
                         (0.5, snap(m, "%s s%d" % (name, k), 0.08, 6, 120)))
    x = dsp.norm(dsp.sat(dsp.norm(scatter(n, blow, 7, name, 0.2)), 3.0, 0.12))
    r = dsp.rng(name)
    when = r.gamma(1.4, 0.85, 1500)
    x += 0.55 * dsp.norm(bricks(n, when[when < 6.7], name + " pour", 340, 0.8) * dsp.env(n, [(0, 1), (3, 0.5), (7, 0.15)]))
    bars = np.zeros(n)
    for k in range(14):
        dsp.put(bars, secs(0.2 + 4.2 * r.random() ** 1.5), dsp.norm(rebar(secs(0.7), name + " bar%d" % k, r)), r.uniform(0.3, 1))
    x += 0.13 * dsp.norm(bars)
    x += 0.5 * dsp.norm(noise_bed(n, name + " roar", -5, [hp(35, 2), lp(600, 1)], [(0, 0), (0.08, 1), (1.4, 0.7), (4, 0.1), (7, 0)], 0.45, 7))
    return finish(x, 0.45, 2.4, 1300)


# Rock: boulders on a slope


def rock(m, name, r, hz=None):
    f = (hz or np.exp(r.uniform(np.log(75), np.log(260)))) * np.array([1, 1.7, 2.4, 3.9, 6.1])
    return dsp.blend((1.0, dsp.modes(m, f, 14 / f + 0.03, [1, 0.8, 0.7, 0.5, 0.4], name)),
                     (0.7, filt(r.standard_normal(m), lp(2200, 2), hp(90, 1)) * dsp.decay(m, 0.07, 0.001)))


def rock_crack(i):
    name = "rock crack %d" % i
    r = dsp.rng(name)
    n = secs(3.0)
    x = 1.2 * bang(n, name, 82) + 0.8 * dsp.norm(snap(n, name, 0.2, 5 + 2 * i, 170))
    for k in range(8 + 7 * i):
        dsp.put(x, secs(0.3 + r.gamma(1.8, 0.34)), dsp.norm(rock(secs(0.4), name + str(k), r, r.uniform(150, 420))), r.uniform(0.15, 0.4))
    x += 0.35 * dsp.norm(bricks(n, (0.15 + r.gamma(1.8, 0.45, 260)).clip(0, 2.8), name + " scree", 1000, 0.6))
    return dsp.room(dsp.sat(x, 1.9, 0.1), 2.2, 0.55, "quarry", 1500, 0.12) * dsp.env(n, [(0, 1), (2.2, 1), (3, 0)])


def rock_groan():
    n = secs(GROAN)
    r = dsp.rng("rock groan")
    low = noise_bed(n, "rock low", -6, [bp(52, 0.9)], [(0, 0), (0.5, 0.35), (3.1, 1), (3.25, 0)], 0.6, 6)
    grind = creak(n, "rock grind", 95, 0.3, 3.1, 42, (1, 1.7, 2.6, 4.1, 6.3), 3.5, 0.9, 0.35)
    x = 0.8 * dsp.norm(low) + 0.6 * dsp.norm(grind)
    at = 0.25
    while at < 3.0:
        dsp.put(x, secs(at), dsp.norm(rock(secs(0.4), "rg %.3f" % at, r, r.uniform(170, 500))), r.uniform(0.2, 0.5) * (0.4 + 0.25 * at))
        at += 0.03 + r.exponential(0.3 - 0.085 * at)
    x += 0.4 * dsp.norm(bricks(n, 3.15 * r.random(800) ** 0.5, "rg scree", 1300, 0.5))
    for at in (0.9, 2.1, 2.75):
        dsp.put(x, secs(at), dsp.norm(snap(secs(0.45), "rg split %.1f" % at, 0.05, 4, 140)), 0.7)
    return dsp.room(x * groan_shape(n), 1.8, 0.45, "quarry", 1500, 0.1)


def tumble(n, name, points, count, every=0.09):
    """Boulders bounding down: each one knocks several times, sooner and softer."""
    r = dsp.rng(name)
    x = np.zeros(n)
    for k in range(count):
        at = np.interp(r.random(), [p[0] for p in points], [p[1] for p in points])
        hz = np.exp(r.uniform(np.log(80), np.log(330)))
        gap = r.uniform(0.18, 0.4)
        g = r.lognormal(-0.7, 0.5)
        for _ in range(4):
            if at > n / dsp.SR - 0.3:
                break
            dsp.put(x, secs(at), dsp.norm(rock(secs(0.4), "%s %d" % (name, k), r, hz)), g)
            at += gap
            gap *= 0.72
            g *= 0.62
    return x


def rock_fall():
    n = secs(FALL)
    r = dsp.rng("rock fall")
    x = 0.8 * dsp.norm(tumble(n, "rock fall", [(0, 0), (1, 3.6)], 60) * dsp.env(n, [(0, 0.5), (3.4, 1), (4.4, 0.4)]))
    x += 0.6 * dsp.norm(noise_bed(n, "rock rumble", -5, [hp(35, 2), lp(260, 1)], [(0, 0.2), (3.4, 1), (4.4, 0)], 0.5, 7))
    x += 0.4 * dsp.norm(bricks(n, 3.8 * r.random(900) ** 0.6, "rock fall scree", 1000, 0.6))
    return dsp.room(x * fall_shape(n), 1.8, 0.45, "quarry", 1500, 0.1)


def rock_collapse(i):
    name = "rock collapse %d" % i
    n = secs(7.0)

    def blow(k, r):
        m = secs(2.2)
        return dsp.blend((1.0, boom(m, "%s %d" % (name, k), r.uniform(58, 78), 1.4 if k == 0 else 0.7, 1300, 0.25)),
                         (0.5, rock(m, "%s r%d" % (name, k), r, r.uniform(70, 130))))
    x = dsp.norm(dsp.sat(dsp.norm(scatter(n, blow, 10, name, 0.16, 0.0, 0.8)), 2.8, 0.12))
    r = dsp.rng(name)
    x += 0.7 * dsp.norm(tumble(n, name + " t", [(0, 0), (0.6, 1.6), (1, 5.5)], 75) * dsp.env(n, [(0, 1), (2, 0.8), (7, 0.15)]))
    when = r.gamma(1.6, 1.0, 1900)
    x += 0.45 * dsp.norm(bricks(n, when[when < 6.8], name + " scree", 800, 0.7) * dsp.env(n, [(0, 1), (3, 0.6), (7, 0.15)]))
    x += 0.45 * dsp.norm(noise_bed(n, name + " roar", -5, [hp(32, 2), lp(480, 1)], [(0, 0), (0.1, 1), (2, 0.7), (4.5, 0.1), (7, 0)], 0.45, 6))
    return dsp.room(x, 2.8, 0.5, "quarry", 1200, 0.12) * dsp.env(n, [(0, 1), (5.8, 1), (7, 0)])


# Snow: a crack far below, then a roar with nothing hard in it


def whumpf(n, name, hz=70):
    """A weak layer letting go under the whole slope."""
    return dsp.blend((1.0, thud(n, hz, 30, 0.8, name)),
                     (0.8, filt(dsp.shaped_noise(n, name + " settle", -4), hp(60, 1), lp(520, 2)) * dsp.decay(n, 0.6, 0.02)))


def crunch(n, times, name, centre=900):
    """Packed snow giving way: soft-edged, no ring."""
    r = dsp.rng(name)
    x = np.zeros(n)
    for at in times:
        m = secs(r.uniform(0.03, 0.12))
        g = filt(r.standard_normal(m), bp(np.exp(r.normal(np.log(centre), 0.4)), 0.8)) * np.hanning(m)
        dsp.put(x, secs(at), g, r.lognormal(-0.6, 0.5))
    return x


def snow_crack(i):
    name = "snow crack %d" % i
    r = dsp.rng(name)
    n = secs(3.2)
    x = 0.8 * bang(n, name, 80)
    dsp.put(x, secs(0.35), dsp.norm(whumpf(n - secs(0.35), name, 72 - 6 * i)), 1.0)
    # The fracture runs across the slope, left to right in a second.
    for k in range(5 + 3 * i):
        dsp.put(x, secs(0.45 + 0.13 * k), dsp.norm(snap(secs(0.4), name + str(k), 0.02, 2, 500)), 0.4 * 0.87 ** k)
    x += 0.4 * dsp.norm(crunch(n, (0.4 + r.gamma(2, 0.4, 130)).clip(0, 3), name + " slide"))
    return dsp.room(dsp.sat(x, 1.5, 0.05), 2.6, 0.6, "valley", 1300, 0.16) * dsp.env(n, [(0, 1), (2.3, 1), (3.2, 0)])


def snow_groan():
    n = secs(GROAN)
    r = dsp.rng("snow groan")
    x = 0.7 * dsp.norm(noise_bed(n, "snow low", -6, [bp(48, 0.9)], [(0, 0), (0.6, 0.3), (3.1, 1), (3.25, 0)], 0.6, 6))
    for at, g in ((0.1, 0.5), (1.1, 0.7), (1.9, 0.85), (2.6, 1.0)):
        dsp.put(x, secs(at), dsp.norm(whumpf(n - secs(at), "sn %.1f" % at, 78)), g)
    x += 0.5 * dsp.norm(crunch(n, 3.1 * r.random(420) ** 0.55, "snow creep", 1100))
    at = 1.0
    while at < 3.0:
        dsp.put(x, secs(at), dsp.norm(snap(secs(0.35), "sn %.3f" % at, 0.015, 2, 520)), 0.35)
        at += r.exponential(0.3) + 0.05
    return dsp.room(x * groan_shape(n), 1.8, 0.45, "valley", 1300, 0.12)


def snow_fall():
    n = secs(FALL)
    x = 1.0 * dsp.norm(noise_bed(n, "slide body", -4, [hp(45, 1), lp(700, 1)], [(0, 0.15), (3.4, 1), (4.4, 0)], 0.35, 7))
    x += 0.5 * rush(n, "slide air", 250, 2600)
    x += 0.35 * dsp.norm(crunch(n, 3.8 * dsp.rng("slide").random(700) ** 0.6, "slide lumps", 700))
    return dsp.room(x * fall_shape(n), 1.8, 0.4, "valley", 1600, 0.12)


def snow_collapse(i):
    name = "snow collapse %d" % i
    n = secs(7.0)
    r = dsp.rng(name)
    hit = scatter(n, lambda k, q: boom(secs(2.4), "%s %d" % (name, k), q.uniform(56, 74), 1.6 if k == 0 else 0.9, 900, 0.12), 8, name, 0.24, 0, 0.85)
    x = dsp.norm(dsp.sat(dsp.norm(hit), 2.2, 0.1))
    x += 0.8 * dsp.norm(noise_bed(n, name + " roar", -4, [hp(38, 2), lp(800, 1)], [(0, 0.3), (0.3, 1), (2.0, 0.75), (4.2, 0.15), (7, 0)], 0.35, 6))
    x += 0.35 * dsp.norm(noise_bed(n, name + " powder", -1, [hp(900, 1), lp(5000, 2)], [(0, 0), (0.6, 1), (2.6, 0.6), (6.8, 0)], 0.3, 4))
    x += 0.4 * dsp.norm(crunch(n, r.gamma(1.8, 0.9, 520).clip(0, 6.6), name + " lumps", 520))
    # Trees and a chalet are in the way.
    for k in range(9):
        dsp.put(x, secs(0.2 + 1.7 * r.random()), dsp.norm(splinter(secs(0.6), name + " tree%d" % k, r)), r.uniform(0.15, 0.32))
    return dsp.room(x, 3.0, 0.45, "valley", 1200, 0.16) * dsp.env(n, [(0, 1), (5.6, 1), (7, 0)])


# Ice: cracks that chirp, because high notes run ahead through the sheet


def ice_ping(m, name, r, top=5200, end=420):
    """The famous whip-like zing of a frozen lake."""
    f0 = top * r.uniform(0.7, 1.2)
    low = end * r.uniform(0.7, 1.4)
    t = dsp.taxis(m)
    f = low + (f0 - low) * np.exp(-t / r.uniform(0.014, 0.03))
    p = 2 * np.pi * np.cumsum(f) / dsp.SR
    return (np.sin(p) + 0.4 * np.sin(1.51 * p)) * dsp.decay(m, r.uniform(0.25, 0.5), 0.0005)


def shards(n, times, name, centre=2400):
    r = dsp.rng(name)
    count = len(times)
    hz = np.exp(r.normal(np.log(centre), 0.5, count)).clip(500, 8500)
    return dsp.grains(n, times, r.lognormal(-1, 0.7, count) * (hz / centre) ** -0.3, hz, np.clip(110 / hz, 0.015, 0.12), name, noise=0.4)


def ice_crack(i):
    name = "ice crack %d" % i
    r = dsp.rng(name)
    n = secs(2.8)
    x = 0.9 * bang(n, name, 95) + 0.6 * dsp.norm(snap(n, name, 0.12, 5, 420))
    for k in range(5 + 4 * i):
        dsp.put(x, secs(0.08 + r.gamma(1.5, 0.28)), dsp.norm(ice_ping(secs(0.7), name + str(k), r)), r.uniform(0.25, 0.6))
    x += 0.3 * dsp.norm(shards(n, (0.1 + r.gamma(1.6, 0.35, 170)).clip(0, 2.6), name + " shards"))
    return dsp.room(dsp.sat(x, 1.5, 0.05), 2.0, 0.5, "lake", 2600, 0.06) * dsp.env(n, [(0, 1), (2.0, 1), (2.8, 0)])


def ice_groan():
    n = secs(GROAN)
    r = dsp.rng("ice groan")
    x = dsp.norm(creak(n, "ig a", 58, 0, 3.1, 14, (1, 1.73, 2.6, 4.2), 18) + 0.7 * creak(n, "ig b", 97, 0.9, 3.1, 25, (1, 1.73, 2.6, 4.2, 7), 16))
    at = 0.2
    while at < 3.0:
        dsp.put(x, secs(at), dsp.norm(ice_ping(secs(0.7), "ig %.3f" % at, r)), r.uniform(0.25, 0.6) * (0.5 + 0.2 * at))
        if r.random() < 0.3 + 0.15 * at:
            dsp.put(x, secs(at), dsp.norm(snap(secs(0.3), "igs %.3f" % at, 0.015, 2, 480)), 0.4)
        at += 0.05 + r.exponential(0.42 - 0.115 * at)
    return dsp.room(x * groan_shape(n), 1.6, 0.5, "lake", 2600, 0.05)


def gurgle(n, name, points, low=140, high=700, count=160):
    """Water closing over things."""
    from weapons_more import slop
    r = dsp.rng(name)
    when = np.interp(r.random(count), [0, 1], [points[0][0], points[-1][0]])
    return slop(n, when, name, low, high) * dsp.env(n, points)


def ice_fall():
    n = secs(FALL)
    r = dsp.rng("ice fall")
    x = 0.5 * dsp.norm(creak(n, "if", 64, 0, 3.5, 20, (1, 1.73, 2.6, 4.2), 14))
    for k in range(34):
        dsp.put(x, secs(3.4 * r.random() ** 0.8), dsp.norm(ice_ping(secs(0.6), "if %d" % k, r)), r.uniform(0.15, 0.5))
    x += 0.4 * dsp.norm(shards(n, 3.6 * r.random(420) ** 0.7, "ice fall")) + 0.4 * dsp.norm(gurgle(n, "ice fall water", [(0.6, 0.2), (4.2, 1)]))
    return dsp.room(x * fall_shape(n), 1.5, 0.45, "lake", 2400, 0.05)


def ice_collapse(i):
    name = "ice collapse %d" % i
    n = secs(6.0)
    r = dsp.rng(name)

    def blow(k, q):
        m = secs(1.8)
        return dsp.blend((1.0, boom(m, "%s %d" % (name, k), q.uniform(70, 100), 1.0 if k == 0 else 0.5, 1800, 0.4)),
                         (0.6, snap(m, "%s s%d" % (name, k), 0.06, 5, 380)), (0.5, ice_ping(m, "%s i%d" % (name, k), q)))
    x = dsp.norm(dsp.sat(dsp.norm(scatter(n, blow, 8, name, 0.15)), 2.3, 0.1))
    x += 0.5 * dsp.norm(shards(n, r.gamma(1.4, 0.6, 900).clip(0, 5.6), name + " shards", 1900))
    splash = noise_bed(n, name + " splash", -2, [hp(250, 1), peak(800, 0.7, 4), lp(5000, 2)], [(0, 0), (0.15, 0.2), (0.35, 1), (1.2, 0.5), (3, 0.08), (6, 0)], 0.3, 10)
    x += 0.5 * dsp.norm(splash) + 0.35 * dsp.norm(gurgle(n, name + " sink", [(0.6, 1), (3, 0.7), (5.6, 0.1)]))
    return dsp.room(x, 2.0, 0.45, "lake", 2200, 0.06) * dsp.env(n, [(0, 1), (4.8, 1), (6, 0)])


# Gas: a leak that rises to a scream, then the street goes up


def hiss(n, name, points, hz=2600):
    x = noise_bed(n, name, 0, [hp(700, 1), peak(hz, 1.2, 9), lp(9000, 2)], points, 0.25, 16)
    return x + 0.35 * noise_bed(n, name + " throat", -3, [bp(hz * 0.22, 1.2)], points, 0.5, 9)


def gas_crack(i):
    name = "gas crack %d" % i
    r = dsp.rng(name)
    n = secs(3.0)
    x = 1.1 * bang(n, name, 96) + 0.7 * dsp.norm(snap(n, name, 0.16, 5, 260)) + 0.5 * dsp.norm(girder(n, name + " pipe", 90, 0.8))
    x += (0.2 + 0.14 * i) * dsp.norm(hiss(n, name + " leak", [(0, 0), (0.15, 0), (0.3, 1), (1.8, 0.7), (3, 0)], 2300 + 500 * i))
    x += 0.3 * dsp.norm(bricks(n, (0.1 + r.gamma(1.6, 0.4, 170)).clip(0, 2.8), name + " spill", 900))
    return finish(dsp.sat(x, 1.7, 0.1), 0.35, 1.3, 2200)


def gas_groan():
    n = secs(GROAN)
    r = dsp.rng("gas groan")
    t = dsp.taxis(n)
    x = 0.6 * dsp.norm(hiss(n, "gas leak", [(0, 0), (0.3, 0.25), (2.0, 0.6), (3.1, 1), (3.25, 0)]))
    # The main itself starts to howl as the pressure climbs.
    f = np.interp(t, [0, 1.0, 3.1, 3.25], [170, 210, 520, 540]) * (1 + 0.02 * dsp.wander(n, "howl", 7))
    p = 2 * np.pi * np.cumsum(f) / dsp.SR
    howl = np.tanh(1.8 * np.sin(p) + 0.6 * np.sin(2.01 * p)) * dsp.env(n, [(0, 0), (0.8, 0.15), (3.1, 1), (3.25, 0)])
    x += 0.32 * filt(howl, lp(2600, 2)) + 0.6 * dsp.norm(noise_bed(n, "gas low", -6, [bp(55, 0.8)], [(0, 0), (3.1, 1), (3.25, 0)], 0.6, 8))
    for k in range(17):
        at = 3.0 * r.random() ** 0.6
        dsp.put(x, secs(at), dsp.norm(snap(secs(0.3), "slab %d" % k, 0.02, 2, 240)), r.uniform(0.2, 0.55))
    x += 0.3 * dsp.norm(bricks(n, 3.1 * r.random(380) ** 0.55, "gas dance", 1100))
    return dsp.room(x * groan_shape(n), 0.8, 0.3, "town", 2400, 0.04)


def gas_fall():
    """No drop to speak of: the last breath in before it lights."""
    n = secs(FALL)
    x = 0.8 * dsp.norm(hiss(n, "gas last", [(0, 0.6), (3.4, 1), (4.4, 0)], 3000)) + 0.7 * rush(n, "gas draw", 120, 900)
    return dsp.room(x * fall_shape(n), 0.9, 0.3, "town", 2000, 0.04)


def gas_collapse(i):
    name = "gas collapse %d" % i
    n = secs(7.0)
    r = dsp.rng(name)
    x = np.zeros(n)
    for k, (at, g) in enumerate(((0.0, 1.0), (0.17, 0.7), (0.42, 0.55 + 0.1 * i))):
        dsp.put(x, secs(at), dsp.norm(explosion(20 + 10 * i + k)), g)
    dsp.put(x, 0, dsp.norm(boom(secs(3), name, 74, 1.9, 1400, 0.2)), 0.9)
    x = dsp.norm(dsp.sat(dsp.norm(x), 2.4, 0.12))
    ball = noise_bed(n, name + " fire", -4, [hp(45, 1), lp(950, 1)], [(0, 0), (0.12, 1), (1.3, 0.7), (3, 0.25), (6.9, 0)], 0.5, 11)
    when = 0.6 + r.gamma(2.0, 0.75, 800)
    x += 0.6 * dsp.norm(ball) + 0.5 * dsp.norm(bricks(n, when[when < 6.7], name + " rain", 560, 0.7) * dsp.env(n, [(0, 1), (3, 0.6), (7, 0.15)]))
    x += 0.10 * dsp.norm(hiss(n, name + " burn", [(0, 0), (1, 0.4), (3, 1), (5.5, 0.8), (7, 0)], 1500))
    return finish(x, 0.4, 2.4, 1400)


KINDS = ("steel", "timber", "concrete", "rock", "snow", "ice", "gas")


def build(kind):
    g = globals()
    top = {"rock": -3, "snow": -4, "gas": -5}.get(kind, -5)
    for i in (1, 2):
        dsp.save("demolition/%s_crack_%d" % (kind, i), g[kind + "_crack"](i), -14, ceiling=-2.0)
        dsp.save("demolition/%s_collapse_%d" % (kind, i), g[kind + "_collapse"](i), -10.5)
    dsp.save("demolition/%s_groan" % kind, filt(g[kind + "_groan"](), shelf(900, top)), -15)
    dsp.save("demolition/%s_fall" % kind, g[kind + "_fall"](), -15)


def main():
    for kind in KINDS:
        build(kind)


if __name__ == "__main__":
    for one in sys.argv[1:] or KINDS:
        build(one)
