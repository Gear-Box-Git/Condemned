"""Hits on cars. Bodywork does not ring like a bell: it crumples, in many small steps,
over a dull thud, and loose parts rattle afterwards."""
import numpy as np

import dsp
from dsp import filt, hp, lp, peak, secs, shelf


def crumple(n, seconds, density, low, high, name):
    """A cascade of buckling folds, thick at first and thinning out."""
    r = dsp.rng(name)
    count = int(seconds * density)
    when = seconds * r.random(count) ** 2.2
    amp = r.lognormal(-0.6, 0.7, count) * (1 - when / seconds * 0.75)
    hz = np.exp(r.uniform(np.log(low), np.log(high), count))
    return dsp.grains(n, when, amp, hz, r.uniform(0.012, 0.055, count), name, noise=1.0)


def panel_ring(n, base, count, t60, name):
    """Plate modes, close and uneven, high ones dying first."""
    r = dsp.rng(name + " modes")
    k = np.arange(1, count + 1)
    hz = base * (k ** 1.18) * r.uniform(0.93, 1.07, count)
    hz = hz[hz < 9000]
    t = t60 * (base / hz) ** 0.55 * r.uniform(0.6, 1.4, len(hz))
    return dsp.modes(n, hz, t, r.uniform(0.4, 1.0, len(hz)) / np.arange(1, len(hz) + 1) ** 0.35, name)


def thud(n, start, end, t60, name):
    x = dsp.sweep(n, [(0, start), (0.06, (start + end) / 2), (0.3, end), (9, end)]) * dsp.decay(n, t60, 0.002)
    knock = filt(dsp.shaped_noise(n, name, -3), lp(start * 7, 2)) * dsp.decay(n, t60 * 0.35, 0.0005)
    return x + 0.5 * knock / (np.max(np.abs(knock)) + 1e-9)


def metal(weight, i):
    name = "metal %s %d" % (weight, i)
    r = dsp.rng(name)
    p = {
        # length, crumple seconds, density, ring base, ring, thud Hz, thud gain, rattles
        "light": (0.55, 0.09, 260, r.uniform(360, 520), 0.32, 170, 0.4, 3),
        "medium": (0.95, 0.22, 300, r.uniform(210, 300), 0.45, 115, 0.75, 8),
        "heavy": (1.9, 0.5, 330, r.uniform(120, 170), 0.7, 82, 1.0, 20),
    }[weight]
    length, crush, density, base, ring, hz, low, rattles = p
    n = secs(length)
    folds = crumple(n, crush, density, base * 1.6, 5200, name + " fold")
    ring_out = panel_ring(n, base, 34, ring, name)
    snap = filt(dsp.shaped_noise(n, name + " snap", 0), hp(900, 1), lp(8000, 2)) * dsp.decay(n, 0.05 + crush * 0.3)
    late = np.sort(r.uniform(0.08, length * 0.75, rattles))
    loose = dsp.grains(
        n, late, r.uniform(0.2, 0.8, rattles) * (1.1 - late / length),
        np.exp(r.uniform(np.log(500), np.log(2800), rattles)), r.uniform(0.03, 0.12, rattles), name + " rattle")
    x = dsp.blend(
        (1.0, folds), (0.6, ring_out), (low, thud(n, hz * 1.7, hz * 0.62, 0.16 + ring * 0.5, name + " thud")),
        (0.45, snap), (0.3, loose))
    x = dsp.sat(x, {"light": 1.2, "medium": 1.8, "heavy": 2.6}[weight], 0.1)
    x = filt(x, shelf(5000, -4), hp(45, 2))
    return dsp.room(x, 0.35 + length * 0.25, 0.3, "street", 2600)


def glass(i):
    """Safety glass: one crack, then a spill of crumbs."""
    name = "glass %d" % i
    r = dsp.rng(name)
    n = secs(1.3)
    count = 260
    when = 0.02 + r.exponential(0.17, count)
    hz = np.exp(r.normal(np.log(4300), 0.35, count)).clip(1800, 9500)
    x = dsp.grains(n, when, r.lognormal(-1.3, 0.8, count) * np.exp(-when * 1.6), hz, r.uniform(0.02, 0.14, count),
                   name + " crumbs", noise=0.35)
    crack = filt(dsp.shaped_noise(n, name + " crack", -1), hp(700, 2), peak(2400, 1.2, 6), lp(9000, 2))
    x = dsp.norm(x) + 0.9 * dsp.norm(crack * dsp.decay(n, 0.09, 0.0004))
    x += 0.35 * dsp.norm(thud(n, 320, 170, 0.1, name))
    return dsp.room(filt(x, shelf(5000, -4)), 0.4, 0.25, "street", 4500)


def rip(i):
    """A panel leaves: bolts pop, the sheet shrieks along the tear, and it flaps away."""
    name = "rip %d" % i
    r = dsp.rng(name)
    n = secs(1.5)
    tear = np.zeros(n)
    at = 0.03
    end = r.uniform(0.38, 0.5)
    while at < end:
        m = 420
        dsp.put(tear, secs(at), r.standard_normal(m) * np.exp(-np.arange(m) / 55.0), r.uniform(0.4, 1.3))
        at += r.uniform(0.003, 0.013) * (1.3 - at)
    shriek = np.zeros(n)
    for k, hz in enumerate([620, 1010, 1580, 2350, 3300]):
        glide = [(0, hz * 0.8), (end, hz * r.uniform(1.15, 1.45)), (2, hz * 1.5)]
        s = dsp.sweep(n, glide) * filt(np.abs(tear), lp(45, 1)) * r.uniform(0.5, 1)
        shriek += s
    x = dsp.norm(filt(tear, hp(300, 1), peak(1300, 0.9, 6), lp(7000, 2))) + 0.5 * dsp.norm(shriek)
    for at in [0.0, 0.05, end * 0.7, end]:
        m = secs(0.4)
        dsp.put(x, secs(at), dsp.norm(panel_ring(m, r.uniform(420, 700), 16, 0.16, name + str(at))), 0.8)
    m = n - secs(end)
    dsp.put(x, secs(end), dsp.norm(thud(m, 210, 95, 0.22, name)), 0.8)
    # The loose sheet wobbles in the air.
    flap = dsp.norm(panel_ring(m, r.uniform(150, 210), 20, 0.9, name + " flap"))
    flap *= 0.6 + 0.4 * np.sin(2 * np.pi * (7 * dsp.taxis(m) + 3 * dsp.taxis(m) ** 2))
    dsp.put(x, secs(end), flap, 0.5)
    return dsp.room(dsp.sat(x, 1.3, 0.1), 0.5, 0.3, "street", 2800)


def main():
    for i in range(1, 6):
        dsp.save("impacts/metal_light_%d" % i, metal("light", i), -21)
    for i in range(1, 6):
        dsp.save("impacts/metal_medium_%d" % i, metal("medium", i), -17)
    for i in range(1, 5):
        dsp.save("impacts/metal_heavy_%d" % i, metal("heavy", i), -15)
    for i in range(1, 4):
        dsp.save("impacts/glass_%d" % i, glass(i), -20)
        dsp.save("impacts/panel_rip_%d" % i, rip(i), -17)


if __name__ == "__main__":
    main()
