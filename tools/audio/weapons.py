"""Rivet gun, dynamite, pick-ups."""
import numpy as np

import dsp
from dsp import bp, filt, hp, lp, peak, secs, shelf
from impacts import panel_ring, thud


def rivet(i):
    """Compressed air, a steel piston and a short crack."""
    name = "rivet %d" % i
    r = dsp.rng(name)
    n = secs(0.34)
    crack = filt(dsp.shaped_noise(n, name, -1), hp(600, 2), peak(1900, 1.0, 5), lp(8000, 2)) * dsp.decay(n, 0.05, 0.0003)
    punch = thud(n, r.uniform(330, 370), 110, 0.09, name + " punch")
    piston = panel_ring(n, r.uniform(720, 860), 9, 0.07, name + " piston")
    air = filt(dsp.shaped_noise(n, name + " air", 0), bp(3800, 0.8)) * dsp.decay(n, 0.2, 0.02)
    x = dsp.blend((1.0, crack), (0.8, punch), (0.6, piston), (0.3, air))
    return dsp.room(dsp.sat(x, 1.5, 0.1), 0.3, 0.3, "street", 2600)


def fuse():
    """Two seconds. The ticks fall on the flashes of the stick's own light."""
    n = secs(2.0)
    t = dsp.taxis(n)
    left = 2.0 - t
    on = np.mod(left * (3 + (2 - left) * 4), 1.0) > 0.5
    starts = np.flatnonzero(np.diff(on.astype(int)) == 1) + 1
    hiss = filt(dsp.shaped_noise(n, "fuse", 0), hp(1800, 2), peak(4200, 1.0, 5), lp(8500, 2))
    r = dsp.rng("fuse spit")
    spit = dsp.grains(n, r.uniform(0, 2, 130), r.lognormal(-1.2, 0.8, 130), r.uniform(2000, 6000, 130),
                      r.uniform(0.004, 0.015, 130), "spit", noise=1.5)
    x = 0.12 * dsp.norm(hiss) * (0.7 + 0.3 * dsp.wander(n, "fuse sway", 9)) + 0.35 * dsp.norm(spit)
    for k, at in enumerate(starts):
        m = secs(0.12)
        tick = dsp.modes(m, [1180, 1790, 2960], [0.05, 0.035, 0.02], [1, 0.7, 0.4], "tick")
        tick += dsp.norm(thud(m, 300, 200, 0.04, "tock")) * 0.6
        dsp.put(x, int(at), dsp.norm(tick), 0.6 + 0.4 * k / len(starts))
    return dsp.room(x, 0.25, 0.2, "street", 3500)


def explosion(i):
    name = "blast %d" % i
    r = dsp.rng(name)
    n = secs(3.6)
    t = dsp.taxis(n)
    # The shock: up fast, down through zero.
    shock = np.zeros(n)
    m = secs(0.012)
    shock[:m] = 1 - 2.2 * np.linspace(0, 1, m)
    crack = filt(dsp.shaped_noise(n, name + " crack", -1), hp(400, 1), lp(9000, 2)) * dsp.decay(n, 0.16, 0.0005)
    # The fireball: noise that gets darker as it grows.
    ball = np.zeros(n)
    noise = dsp.shaped_noise(n, name + " ball", -4)
    for fc, t60 in ((4200, 0.35), (1700, 0.7), (650, 1.4), (230, 2.4)):
        ball += dsp.norm(filt(noise, lp(fc, 2)) * dsp.decay(n, t60, 0.004)) * 0.6
    ball *= 1 + 0.35 * dsp.wander(n, name + " churn", 16)
    sub = dsp.sweep(n, [(0, 92), (0.12, 58), (0.7, 33), (4, 28)]) * dsp.decay(n, 1.5, 0.004)
    boom = 1.6 * dsp.blend((0.35, shock), (0.75, crack), (1.0, filt(ball, hp(110, 1), peak(700, 0.6, 7))), (0.75, sub))
    boom = dsp.norm(dsp.sat(boom, 2.4, 0.12))
    # What went up comes down.
    count = 260
    when = 0.35 + r.gamma(2.2, 0.42, count)
    bits = dsp.grains(n, when, r.lognormal(-1.2, 0.8, count) * np.exp(-when * 0.45),
                      np.exp(r.normal(np.log(900), 0.7, count)).clip(150, 6000), r.uniform(0.015, 0.09, count),
                      name + " bits")
    dust = filt(dsp.shaped_noise(n, name + " dust", -1), hp(900, 1), lp(5000, 2)) * dsp.env(
        n, [(0, 0), (0.25, 0), (0.6, 1), (1.5, 0.4), (3.5, 0)])
    x = boom + 0.3 * dsp.norm(bits) + 0.05 * dsp.norm(dust) * (t > 0)
    return dsp.room(x, 1.8, 0.4, "town", 1600, 0.05)


def debris(i):
    """Loose bits landing, used after blasts and small drops."""
    name = "debris %d" % i
    r = dsp.rng(name)
    n = secs(2.2)
    count = 170
    when = r.gamma(1.6, 0.33, count)
    x = dsp.grains(n, when, r.lognormal(-1.0, 0.8, count) * np.exp(-when * 0.8),
                   np.exp(r.normal(np.log(800), 0.65, count)).clip(160, 5000), r.uniform(0.015, 0.09, count), name)
    for k in range(4):
        m = secs(0.5)
        dsp.put(x, secs(r.uniform(0, 1.0)), dsp.norm(panel_ring(m, r.uniform(350, 800), 14, 0.2, name + str(k))),
                r.uniform(0.5, 1.2))
    return dsp.room(x, 0.7, 0.3, "town", 2600)


def pickup():
    """A crate handed over: latch, slide, and a rising ratchet that says 'loaded'."""
    n = secs(0.62)
    x = np.zeros(n)
    for k, (at, hz) in enumerate([(0.0, 520), (0.075, 700), (0.135, 880), (0.19, 1175)]):
        m = secs(0.4 if k == 3 else 0.12)
        hit = dsp.modes(m, [hz, hz * 2.01, hz * 3.35, hz * 5.1], [0.35, 0.2, 0.1, 0.05], [1, 0.5, 0.35, 0.2], "ratchet")
        hit += 0.5 * dsp.norm(filt(dsp.shaped_noise(m, "latch %d" % k, 0), hp(1200, 1), lp(7000, 2)) * dsp.decay(m, 0.03))
        dsp.put(x, secs(at), dsp.norm(hit) * dsp.decay(m, 0.35 if k == 3 else 0.12), 0.7 + 0.1 * k)
    dsp.put(x, secs(0.19), dsp.norm(thud(secs(0.3), 240, 120, 0.15, "latch thud")), 0.7)
    return dsp.room(filt(x, shelf(4500, -4)), 0.25, 0.2, "street", 3200)


def dry():
    n = secs(0.16)
    x = np.zeros(n)
    for at, hz, g in ((0.0, 1450, 1.0), (0.035, 980, 0.7)):
        m = secs(0.1)
        dsp.put(x, secs(at), dsp.modes(m, [hz, hz * 1.7, hz * 2.9], [0.035, 0.025, 0.015], [1, 0.7, 0.5], "dry"), g)
        dsp.put(x, secs(at), dsp.norm(thud(m, 260, 180, 0.03, "dry")), 0.6 * g)
    return x


def main():
    for i in range(1, 5):
        dsp.save("weapons/rivet_shot_%d" % i, rivet(i), -20)
    dsp.save("weapons/dynamite_fuse", fuse(), -22)
    for i in range(1, 4):
        dsp.save("weapons/explosion_%d" % i, explosion(i), -12)
        dsp.save("weapons/debris_%d" % i, debris(i), -20)
    dsp.save("weapons/pickup", pickup(), -20)
    dsp.save("weapons/dry_click", dry(), -26)


if __name__ == "__main__":
    main()
