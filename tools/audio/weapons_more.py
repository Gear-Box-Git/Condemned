"""Ball and chain, magnet, wet cement, breaker, and what stray shots do to the scenery."""
import numpy as np

import dsp
from dsp import bp, filt, hp, lp, peak, secs, shelf
from impacts import crumple, panel_ring, thud


def links(n, times, name, base=1500, gain=1.0):
    """Chain links knocking together."""
    r = dsp.rng(name)
    count = len(times)
    return gain * dsp.grains(n, times, r.lognormal(-0.6, 0.5, count), np.exp(r.normal(np.log(base), 0.35, count)),
                             r.uniform(0.02, 0.07, count), name, noise=0.8)


def ball(n, name, hz=96, t60=0.9):
    """A quarter tonne of cast iron. Solid, so the partials are few, wide apart and dull."""
    return dsp.modes(n, hz * np.array([1, 2.9, 5.3, 8.6, 12.4, 17.0]), t60 * np.array([1, 0.6, 0.42, 0.3, 0.2, 0.12]),
                     [1, 0.8, 0.7, 0.5, 0.35, 0.2], name)


def chain_drop():
    n = secs(1.3)
    x = np.zeros(n)
    dsp.put(x, 0, dsp.norm(links(secs(0.5), np.sort(dsp.rng("pay out").uniform(0, 0.42, 26)), "pay out")), 0.7)
    m = n - secs(0.34)
    dsp.put(x, secs(0.34), dsp.blend((1.0, thud(m, 130, 52, 0.4, "drop")), (0.6, ball(m, "drop ball")),
                                     (0.5, crumple(m, 0.12, 200, 300, 2500, "drop road"))), 1.0)
    dsp.put(x, secs(0.5), dsp.norm(links(secs(0.6), np.cumsum(dsp.rng("settle").exponential(0.035, 12)), "settle")), 0.4)
    return dsp.room(dsp.sat(x, 1.4, 0.1), 0.6, 0.3, "street", 2600)


def chain_hit(i):
    """The ball meets a car: bodywork folding round something that does not."""
    name = "ball hit %d" % i
    n = secs(1.8)
    r = dsp.rng(name)
    x = dsp.blend((1.0, thud(n, 145, 42, 0.6, name)), (0.8, crumple(n, 0.36, 340, 210, 4600, name + " fold")),
                  (0.6, ball(n, name + " ball", r.uniform(88, 104))), (0.5, panel_ring(n, r.uniform(130, 180), 28, 0.6, name)),
                  (0.3, links(n, np.sort(0.06 + r.exponential(0.22, 24)).clip(0, 1.6), name + " links")))
    return dsp.room(filt(dsp.sat(x, 2.6, 0.1), shelf(5000, -4)), 0.9, 0.3, "street", 2400)


def chain_clang(i):
    """Ball on masonry or a lamp post."""
    name = "ball clang %d" % i
    r = dsp.rng(name)
    n = secs(1.7)
    x = dsp.blend((1.0, ball(n, name, r.uniform(150, 185), 1.1)), (0.8, thud(n, 170, 60, 0.35, name)),
                  (0.6, crumple(n, 0.25, 260, 350, 3800, name + " chips")),
                  (0.35, links(n, np.sort(0.05 + r.exponential(0.25, 20)).clip(0, 1.5), name + " links")))
    return dsp.room(dsp.sat(x, 1.9, 0.1), 0.9, 0.35, "town", 2400)


def chain_release():
    n = secs(0.8)
    x = np.zeros(n)
    dsp.put(x, 0, dsp.blend((1.0, dsp.modes(secs(0.3), [980, 1730, 2900, 4100], [0.12, 0.09, 0.06, 0.04], [1, 0.8, 0.5, 0.3], "shackle")),
                            (0.7, thud(secs(0.3), 240, 110, 0.1, "shackle"))), 1.0)
    r = dsp.rng("let go")
    dsp.put(x, secs(0.05), dsp.norm(links(secs(0.65), np.sort(0.5 * r.random(28) ** 1.4), "let go")), 0.6)
    return dsp.room(x, 0.4, 0.25, "street", 3000)


def magnet_hum():
    """A lifting magnet takes the load: mains hum, its overtones, and loose steel starting to chatter."""
    n = secs(1.7)
    t = dsp.taxis(n)
    swell = dsp.env(n, [(0, 0), (0.06, 0.6), (1.3, 1), (1.42, 0.5), (1.7, 0)])
    f = np.interp(t, [0, 0.25, 1.4, 1.7], [82, 100, 104, 70])
    p = 2 * np.pi * np.cumsum(f) / dsp.SR
    hum = sum(np.sin(k * p + 0.4 * k) * g for k, g in ((1, 1.0), (2, 0.9), (3, 0.6), (4, 0.7), (6, 0.5), (8, 0.35), (11, 0.22)))
    buzz = np.tanh(4 * np.sin(p) * np.sin(2 * p)) * 0.4
    x = dsp.sat(filt(hum + buzz, peak(620, 1.0, 6), lp(3200, 2)) * swell, 0.7)
    r = dsp.rng("chatter")
    when = np.sort(1.45 * r.random(70) ** 0.55)
    x = dsp.norm(x) + 0.3 * dsp.norm(links(n, when, "chatter", 1900))
    m = secs(0.2)
    dsp.put(x, 0, dsp.norm(dsp.blend((1.0, thud(m, 190, 90, 0.1, "relay")), (0.5, dsp.modes(m, [1300, 2200], [0.05, 0.03], [1, 0.6], "relay")))), 0.7)
    return dsp.room(x, 0.4, 0.2, "street", 2600)


def magnet_grab(i):
    """Sheet steel slams flat against the pole face and stops dead."""
    name = "grab %d" % i
    r = dsp.rng(name)
    n = secs(0.75)
    x = dsp.blend((1.0, panel_ring(n, r.uniform(260, 360), 26, 0.22, name)), (0.9, thud(n, 210, 85, 0.2, name)),
                  (0.6, crumple(n, 0.07, 320, 600, 5000, name)), (0.3, links(n, np.sort(0.04 + r.exponential(0.06, 9)), name + " after", 2100)))
    return dsp.room(dsp.sat(x, 1.6, 0.1), 0.35, 0.25, "street", 2800)


def magnet_throw():
    n = secs(0.9)
    t = dsp.taxis(n)
    f = 100 + 900 * np.exp(-t / 0.07)
    kick = np.sin(2 * np.pi * np.cumsum(f) / dsp.SR) * dsp.decay(n, 0.35, 0.001)
    air = np.zeros(n)
    noise = dsp.shaped_noise(n, "thrown", -2)
    for k, hz in enumerate((2200, 1200, 640)):
        air += dsp.norm(filt(noise, bp(hz, 1.4))) * np.exp(-((t - 0.09 - 0.11 * k) / 0.09) ** 2)
    wobble = dsp.norm(panel_ring(n, 170, 18, 0.7, "thrown")) * (0.5 + 0.5 * np.sin(2 * np.pi * (9 * t + 5 * t * t)))
    return dsp.room(dsp.sat(dsp.blend((1.0, kick), (0.9, air), (0.6, wobble)), 1.4), 0.5, 0.25, "street", 2800)


def slop(n, times, name, low=260, high=900):
    """Wet lumps: each a bubble whose pitch rises as it closes, in a smear of noise."""
    r = dsp.rng(name)
    x = np.zeros(n)
    for at in times:
        m = secs(r.uniform(0.05, 0.16))
        t = dsp.taxis(m)
        hz = np.exp(r.uniform(np.log(low), np.log(high)))
        up = hz * (1 + r.uniform(0.3, 1.2) * t / t[-1])
        glug = np.sin(2 * np.pi * np.cumsum(up) / dsp.SR) * np.abs(np.sin(np.pi * t / t[-1])) ** 1.5
        smear = filt(r.standard_normal(m), bp(hz * 3.2, 0.9), lp(4500, 2)) * dsp.decay(m, 0.09, 0.004)
        dsp.put(x, secs(at), dsp.norm(glug) + 0.8 * dsp.norm(smear), r.lognormal(-0.7, 0.5))
    return x


def cement_pour():
    n = secs(1.5)
    r = dsp.rng("pour")
    x = dsp.norm(slop(n, 1.15 * np.sort(r.random(48)) ** 0.9, "pour"))
    flow = filt(dsp.shaped_noise(n, "slurry", -3), hp(180, 1), peak(520, 1.0, 5), lp(2400, 2))
    flow *= dsp.env(n, [(0, 0), (0.08, 1), (0.9, 0.7), (1.4, 0)]) * (1 + 0.5 * dsp.wander(n, "slurry", 14))
    grit = dsp.grains(n, 1.2 * r.random(260), r.lognormal(-1.4, 0.6, 260), np.exp(r.normal(np.log(1900), 0.4, 260)),
                      r.uniform(0.004, 0.015, 260), "aggregate")
    x = x + 0.9 * dsp.norm(flow) + 0.2 * dsp.norm(grit)
    m = secs(0.35)
    dsp.put(x, 0, dsp.norm(thud(m, 230, 95, 0.16, "chute")), 0.8)
    return dsp.room(x, 0.35, 0.2, "street", 2400)


def cement_splash(i):
    """A wheel hits the patch and the patch holds on."""
    name = "splash %d" % i
    r = dsp.rng(name)
    n = secs(1.0)
    burst = filt(dsp.shaped_noise(n, name, -2), hp(200, 1), peak(700, 0.8, 5), lp(3800, 2)) * dsp.decay(n, 0.28, 0.004)
    x = dsp.blend((1.0, burst), (0.9, slop(n, 0.02 + 0.6 * r.random(22) ** 1.8, name)), (0.8, thud(n, 125, 62, 0.22, name)))
    return dsp.room(dsp.sat(x, 1.3), 0.3, 0.2, "street", 2400)


def cement_set():
    """It goes off: fine ticks, then one crack through the slab."""
    n = secs(1.1)
    r = dsp.rng("cure")
    count = 130
    x = dsp.norm(dsp.grains(n, 0.75 * np.sort(r.random(count)) ** 0.7, r.lognormal(-1, 0.6, count),
                            np.exp(r.normal(np.log(2300), 0.4, count)), r.uniform(0.004, 0.02, count), "cure"))
    m = secs(0.4)
    dsp.put(x, secs(0.66), dsp.blend((1.0, dsp.modes(m, [410, 733, 1190, 2040], [0.1, 0.07, 0.05, 0.03], [1, 0.8, 0.7, 0.5], "slab")),
                                     (0.6, thud(m, 180, 100, 0.12, "slab"))), 1.0)
    return dsp.room(x, 0.4, 0.25, "street", 2800)


def breaker_charge():
    """0.18 s of a hydraulic ram taking up pressure, cut off by the blow."""
    n = secs(0.24)
    t = dsp.taxis(n)
    whine = dsp.sweep(n, [(0, 240), (0.18, 1150), (1, 1200)])
    whine = np.tanh(2.5 * whine) * (0.3 + 0.7 * np.minimum(t / 0.18, 1))
    hiss = filt(dsp.shaped_noise(n, "valve", 0), bp(2600, 0.9)) * np.minimum(t / 0.18, 1) ** 1.5
    x = dsp.blend((1.0, filt(whine, peak(900, 1, 5), lp(3500, 2))), (0.7, hiss))
    return x * dsp.env(n, [(0, 0), (0.01, 1), (0.19, 1), (0.24, 0)])


def breaker_hit(i):
    """The biggest hit one car can give another."""
    name = "breaker %d" % i
    r = dsp.rng(name)
    n = secs(2.4)
    x = dsp.blend((1.2, thud(n, 160, 34, 0.9, name)), (1.0, crumple(n, 0.6, 380, 150, 5000, name + " fold")),
                  (0.7, panel_ring(n, r.uniform(95, 125), 36, 0.9, name)),
                  (0.6, filt(dsp.shaped_noise(n, name + " crack", -1), hp(500, 1), lp(8000, 2)) * dsp.decay(n, 0.14, 0.0005)),
                  (0.25, filt(dsp.shaped_noise(n, name + " vent", 0), bp(3000, 0.7)) * dsp.env(n, [(0, 0), (0.15, 0), (0.2, 1), (0.9, 0), (9, 0)])))
    return dsp.room(filt(dsp.sat(x, 3.0, 0.12), shelf(5000, -4)), 1.2, 0.35, "town", 2200)


def breaker_miss():
    """Full stroke into thin air: a clack at the stop and spent pressure."""
    n = secs(0.8)
    x = np.zeros(n)
    m = secs(0.4)
    dsp.put(x, 0, dsp.blend((1.0, dsp.modes(m, [310, 690, 1240, 2300], [0.16, 0.1, 0.07, 0.04], [1, 0.8, 0.6, 0.4], "stop")),
                            (0.8, thud(m, 190, 80, 0.15, "stop"))), 1.0)
    vent = filt(dsp.shaped_noise(n, "spent", 0), bp(2400, 0.8)) * dsp.env(n, [(0, 0), (0.05, 1), (0.2, 0.5), (0.75, 0)], 1.5)
    return dsp.room(x + 0.45 * dsp.norm(vent), 0.4, 0.2, "street", 3000)


def dynamite_land():
    n = secs(0.5)
    x = np.zeros(n)
    for k, (at, g) in enumerate(((0.0, 1.0), (0.13, 0.55), (0.22, 0.3))):
        m = n - secs(at)
        dsp.put(x, secs(at), dsp.blend((1.0, dsp.modes(m, [205, 430, 860, 1500], [0.09, 0.06, 0.04, 0.02], [1, 0.8, 0.5, 0.3], "tube")),
                                       (0.5, thud(m, 260, 140, 0.06, "tube %d" % k))), g)
    return dsp.room(x, 0.3, 0.2, "street", 2800)


def chip(i):
    """A rivet takes a corner off a wall and goes singing away."""
    name = "chip %d" % i
    r = dsp.rng(name)
    n = secs(0.6)
    crack = filt(dsp.shaped_noise(n, name, 0), hp(1200, 1), lp(8500, 2)) * dsp.decay(n, 0.035)
    bits = dsp.grains(n, 0.02 + r.exponential(0.09, 26), r.lognormal(-1, 0.6, 26), np.exp(r.normal(np.log(2100), 0.45, 26)),
                      r.uniform(0.008, 0.03, 26), name)
    x = dsp.blend((1.0, crack), (0.7, bits), (0.5, thud(n, 380, 220, 0.05, name)))
    if i != 2:
        top = r.uniform(2300, 3300)
        x += 0.3 * dsp.sweep(n, [(0, top), (0.4, top * 0.55), (1, top * 0.5)]) * dsp.decay(n, 0.4, 0.004)
    return dsp.room(x, 0.35, 0.3, "street", 3200)


def main():
    dsp.save("weapons/chain_drop", chain_drop(), -19)
    dsp.save("weapons/chain_release", chain_release(), -21)
    for i in (1, 2, 3):
        dsp.save("weapons/chain_hit_%d" % i, chain_hit(i), -14)
        dsp.save("weapons/chip_%d" % i, chip(i), -24)
    for i in (1, 2):
        dsp.save("weapons/chain_clang_%d" % i, chain_clang(i), -17)
        dsp.save("weapons/magnet_grab_%d" % i, magnet_grab(i), -18)
        dsp.save("weapons/cement_splash_%d" % i, cement_splash(i), -19)
        dsp.save("weapons/breaker_hit_%d" % i, breaker_hit(i), -12.5)
    dsp.save("weapons/magnet_hum", magnet_hum(), -20)
    dsp.save("weapons/magnet_throw", magnet_throw(), -18)
    dsp.save("weapons/cement_pour", cement_pour(), -20)
    dsp.save("weapons/cement_set", cement_set(), -23)
    dsp.save("weapons/breaker_charge", breaker_charge(), -21)
    dsp.save("weapons/breaker_miss", breaker_miss(), -20)
    dsp.save("weapons/dynamite_land", dynamite_land(), -24)


if __name__ == "__main__":
    main()
