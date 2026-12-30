"""Road saw, tow hook, thumper, tipper, crash cage, girder, and the camera's rockets."""
import numpy as np

import dsp
from dsp import bp, filt, hp, lp, peak, secs, shelf
from impacts import crumple, panel_ring, thud
from weapons_more import links


def blade(n, name, hz=620, t60=0.8):
    """A tensioned steel disc: a tight cluster of high partials."""
    r = dsp.rng(name)
    ratios = np.array([1, 1.62, 2.41, 3.37, 4.6, 6.1, 7.7])
    return dsp.modes(n, hz * ratios * r.uniform(0.98, 1.02, 7), t60 * np.linspace(1, 0.3, 7), np.linspace(1, 0.35, 7), name)


def saw_launch():
    n = secs(1.1)
    t = dsp.taxis(n)
    spin = dsp.sweep(n, [(0, 180), (0.25, 760), (1.1, 540)])
    teeth = np.tanh(3 * spin) * dsp.env(n, [(0, 0), (0.05, 1), (0.5, 0.7), (1.1, 0)])
    grit = filt(dsp.shaped_noise(n, "road grit", 0), bp(3100, 1.2)) * dsp.env(n, [(0, 0), (0.22, 0), (0.28, 1), (1.05, 0)])
    x = dsp.blend((1.0, filt(teeth, peak(1400, 1, 6), lp(5200, 2))), (0.8, thud(n, 210, 80, 0.2, "let go saw")),
                  (0.7, grit * (0.7 + 0.3 * np.sin(2 * np.pi * 47 * t))))
    return dsp.room(dsp.sat(x, 1.5), 0.4, 0.2, "street", 3400)


def saw_bounce(i):
    name = "saw bounce %d" % i
    n = secs(0.9)
    x = dsp.blend((1.0, blade(n, name, dsp.rng(name).uniform(560, 700))), (0.7, crumple(n, 0.1, 200, 500, 4500, name)),
                  (0.6, thud(n, 230, 110, 0.12, name)))
    return dsp.room(x, 0.5, 0.3, "street", 3600)


def saw_bite(i):
    """The disc goes through a panel: a short scream over tearing sheet."""
    name = "saw bite %d" % i
    r = dsp.rng(name)
    n = secs(1.2)
    top = r.uniform(1250, 1500)
    scream = np.tanh(5 * dsp.sweep(n, [(0, top), (0.3, top * 0.62), (1.2, top * 0.5)])) * dsp.env(n, [(0, 0), (0.01, 1), (0.28, 0.8), (0.45, 0), (9, 0)])
    rasp = filt(dsp.shaped_noise(n, name, 0), bp(2700, 1.0)) * dsp.env(n, [(0, 0), (0.01, 1), (0.35, 0.6), (0.6, 0), (9, 0)])
    x = dsp.blend((0.8, filt(scream, lp(6000, 2))), (0.9, rasp), (0.9, crumple(n, 0.3, 320, 260, 5200, name)),
                  (0.7, thud(n, 150, 60, 0.3, name)), (0.4, blade(n, name, 640)))
    return dsp.room(filt(dsp.sat(x, 2.0, 0.1), shelf(6000, -4)), 0.6, 0.25, "street", 3000)


def hook_fire():
    """A spring let go, then cable running off a drum."""
    n = secs(1.0)
    m = secs(0.35)
    x = np.zeros(n)
    dsp.put(x, 0, dsp.blend((1.0, dsp.modes(m, [240, 505, 980, 1720], [0.2, 0.14, 0.09, 0.06], [1, 0.9, 0.6, 0.4], "spring")),
                            (0.9, thud(m, 260, 90, 0.12, "spring"))), 1.0)
    clicks = np.cumsum(np.linspace(0.011, 0.024, 44))
    dsp.put(x, secs(0.06), dsp.norm(links(n - secs(0.06), clicks, "pawl", 2600)), 0.55)
    whirr = filt(dsp.shaped_noise(n, "drum", -1), bp(900, 1.5)) * dsp.env(n, [(0, 0), (0.08, 1), (0.6, 0.5), (0.95, 0)])
    return dsp.room(x + 0.4 * dsp.norm(whirr), 0.4, 0.25, "street", 3000)


def hook_snap():
    """A cable under load parts."""
    n = secs(1.0)
    crack = filt(dsp.shaped_noise(n, "part", 0), hp(900, 1), lp(8000, 2)) * dsp.decay(n, 0.06)
    twang = dsp.sweep(n, [(0, 520), (0.12, 210), (1, 150)]) * dsp.decay(n, 0.5, 0.001)
    whip = filt(dsp.shaped_noise(n, "whip", 0), bp(1700, 2)) * dsp.env(n, [(0, 0), (0.1, 0), (0.17, 1), (0.3, 0), (9, 0)])
    x = dsp.blend((1.0, crack), (0.9, np.tanh(2 * twang)), (0.5, whip), (0.4, links(n, np.sort(0.3 + 0.4 * dsp.rng("fall").random(12)), "fall")))
    return dsp.room(x, 0.5, 0.3, "street", 3200)


def thumper_slam(i):
    name = "thumper %d" % i
    n = secs(1.9)
    r = dsp.rng(name)
    bits = dsp.grains(n, 0.05 + r.exponential(0.25, 120).clip(0, 1.6), r.lognormal(-1.2, 0.6, 120),
                      np.exp(r.normal(np.log(1300), 0.5, 120)), r.uniform(0.008, 0.04, 120), name + " bits")
    x = dsp.blend((1.3, thud(n, 120, 30, 0.9, name)), (0.7, crumple(n, 0.2, 260, 200, 3200, name)),
                  (0.6, dsp.modes(n, [168, 391, 730, 1210], [0.3, 0.2, 0.12, 0.08], [1, 0.8, 0.5, 0.3], name)), (0.4, bits))
    return dsp.room(filt(dsp.sat(x, 2.6, 0.1), shelf(4500, -4)), 1.0, 0.35, "town", 2200)


def lump(n, name, hz=430):
    """A hollow block: dull and dry."""
    r = dsp.rng(name)
    return dsp.blend((1.0, dsp.modes(n, hz * r.uniform(0.85, 1.2) * np.array([1, 1.7, 2.9, 4.4]), [0.09, 0.06, 0.04, 0.025], [1, 0.8, 0.6, 0.3], name)),
                     (0.6, thud(n, 220, 110, 0.07, name)))


def blocks_dump():
    n = secs(1.4)
    x = np.zeros(n)
    dsp.put(x, 0, dsp.norm(panel_ring(secs(0.6), 180, 22, 0.35, "skip")), 0.45)
    r = dsp.rng("blocks")
    for k, at in enumerate(np.sort(0.08 + 0.8 * r.random(17) ** 1.2)):
        m = secs(0.3)
        dsp.put(x, secs(at), lump(m, "block %d" % k), r.uniform(0.4, 1.0))
    slide = filt(dsp.shaped_noise(n, "chute slide", -1), bp(1100, 0.8)) * dsp.env(n, [(0, 0), (0.1, 1), (0.6, 0.3), (1, 0), (9, 0)])
    return dsp.room(x + 0.4 * dsp.norm(slide), 0.4, 0.25, "street", 2800)


def block_knock(i):
    name = "knock %d" % i
    n = secs(0.6)
    x = dsp.blend((1.0, lump(n, name, 390)), (0.8, crumple(n, 0.1, 160, 400, 4000, name)), (0.6, thud(n, 150, 70, 0.14, name)))
    return dsp.room(dsp.sat(x, 1.5), 0.3, 0.2, "street", 2800)


def cage_deploy():
    """Tubes swing up and lock: three clacks over spent air."""
    n = secs(0.9)
    x = np.zeros(n)
    for k, at in enumerate((0.0, 0.11, 0.2)):
        m = secs(0.45)
        dsp.put(x, secs(at), dsp.blend((1.0, dsp.modes(m, np.array([330, 910, 1770, 2900]) * (1 + 0.07 * k), [0.22, 0.14, 0.09, 0.05], [1, 0.8, 0.5, 0.3], "lock %d" % k)),
                                       (0.6, thud(m, 210, 100, 0.09, "lock %d" % k))), 0.6 + 0.2 * k)
    air = filt(dsp.shaped_noise(n, "ram air", 0), bp(2100, 0.8)) * dsp.env(n, [(0, 0), (0.02, 1), (0.25, 0.3), (0.6, 0), (9, 0)])
    return dsp.room(x + 0.4 * dsp.norm(air), 0.4, 0.25, "street", 3200)


def cage_block(i):
    """Something hard meets steel tube and gets no further."""
    name = "cage %d" % i
    r = dsp.rng(name)
    n = secs(1.0)
    x = dsp.blend((1.0, dsp.modes(n, r.uniform(280, 340) * np.array([1, 2.76, 5.4, 8.9]), [0.6, 0.4, 0.25, 0.15], [1, 0.9, 0.6, 0.35], name)),
                  (0.8, thud(n, 200, 85, 0.15, name)), (0.4, links(n, np.sort(0.04 + r.exponential(0.09, 10)).clip(0, 0.9), name)))
    return dsp.room(dsp.sat(x, 1.4), 0.5, 0.3, "street", 3200)


def girder_hit(i):
    """A beam end into a door."""
    name = "girder %d" % i
    r = dsp.rng(name)
    n = secs(1.5)
    x = dsp.blend((1.0, thud(n, 150, 46, 0.45, name)), (0.8, crumple(n, 0.28, 300, 240, 4600, name)),
                  (0.8, dsp.modes(n, r.uniform(190, 225) * np.array([1, 2.1, 3.3, 5.2, 7.8]), [0.7, 0.5, 0.35, 0.2, 0.12], [1, 0.8, 0.7, 0.4, 0.3], name)),
                  (0.4, panel_ring(n, 150, 24, 0.5, name)))
    return dsp.room(filt(dsp.sat(x, 2.2, 0.1), shelf(5000, -4)), 0.8, 0.3, "street", 2600)


def rocket_ready():
    """Someone takes a seat at the launcher: a breech closing, then a relay."""
    n = secs(0.6)
    x = np.zeros(n)
    for at, hz, g in ((0.0, 210, 0.7), (0.16, 340, 1.0), (0.3, 1500, 0.4)):
        m = n - secs(at)
        dsp.put(x, secs(at), dsp.blend((1.0, dsp.modes(m, hz * np.array([1, 2.3, 3.9]), [0.12, 0.07, 0.04], [1, 0.7, 0.4], "breech %d" % hz)),
                                       (0.5, thud(m, hz, hz * 0.5, 0.05, "breech %d" % hz))), g)
    return dsp.room(x, 0.2, 0.2, "street", 3200)


def rocket_launch():
    """Leaves from beside the listener's ear and goes away down the road."""
    n = secs(1.5)
    t = dsp.taxis(n)
    roar = dsp.shaped_noise(n, "motor", -2)
    near = filt(roar, hp(120, 1), peak(500, 0.8, 4), lp(5500, 2)) * dsp.env(n, [(0, 0), (0.02, 1), (0.35, 0.45), (0.8, 0), (9, 0)])
    far = filt(roar, hp(200, 1), lp(1100, 2)) * dsp.env(n, [(0, 0), (0.2, 0.8), (0.9, 0.4), (1.45, 0)])
    crackle = 1 + 0.5 * dsp.wander(n, "crackle", 60)
    x = dsp.norm(near) * crackle + 0.6 * dsp.norm(far) + 0.6 * dsp.norm(thud(n, 170, 50, 0.3, "tube"))
    x += 0.1 * dsp.sweep(n, [(0, 1500), (1.3, 780), (1.5, 760)]) * np.clip(t / 0.4, 0, 1) * dsp.env(n, [(0, 1), (1.2, 0.8), (1.45, 0)])
    return dsp.room(dsp.sat(x, 1.6), 0.6, 0.25, "town", 2800)


def main():
    dsp.save("weapons/saw_launch", saw_launch(), -19)
    dsp.save("weapons/hook_fire", hook_fire(), -19)
    dsp.save("weapons/hook_snap", hook_snap(), -18)
    dsp.save("weapons/blocks_dump", blocks_dump(), -20)
    dsp.save("weapons/cage_deploy", cage_deploy(), -21)
    dsp.save("weapons/rocket_ready", rocket_ready(), -23)
    dsp.save("weapons/rocket_launch", rocket_launch(), -17)
    for i in (1, 2):
        dsp.save("weapons/saw_bounce_%d" % i, saw_bounce(i), -20)
        dsp.save("weapons/saw_bite_%d" % i, saw_bite(i), -15.5)
        dsp.save("weapons/thumper_slam_%d" % i, thumper_slam(i), -13.5)
        dsp.save("weapons/block_knock_%d" % i, block_knock(i), -21)
        dsp.save("weapons/cage_block_%d" % i, cage_block(i), -18)
        dsp.save("weapons/girder_hit_%d" % i, girder_hit(i), -15)


if __name__ == "__main__":
    main()
