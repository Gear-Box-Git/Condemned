"""Tyres, rubble, scraping metal and wind. All circular, so all seamless."""
import numpy as np

import dsp
from dsp import SR, bp, filt, hp, lp, peak, secs, shelf

TARGET = -20.0


def skid():
    """Rubber sticking and letting go: a few wandering squeals over a wide scrub."""
    n = secs(3.4)
    t = np.arange(n) / n
    out = np.zeros(n)
    for i, (hz, gain) in enumerate([(610, 0.7), (835, 1.0), (905, 0.8), (1240, 0.45)]):
        drift = 0.055 * dsp.wander(n, "squeal %d" % i, 5) + 0.018 * dsp.wander(n, "shake %d" % i, 34)
        f = hz * (1 + drift - np.mean(drift))
        phase = np.cumsum(f) / SR
        phase += t * (round(phase[-1]) - phase[-1])
        saw = sum(np.sin(2 * np.pi * phase * k + k * k) / k ** 1.3 for k in range(1, 7))
        swell = np.clip(0.42 + 0.75 * dsp.wander(n, "swell %d" % i, 4), 0.03, 1)
        out += gain * swell * saw
    rough = dsp.shaped_noise(n, "skid rough", -2)
    out *= 1 + 0.45 * filt(rough, bp(75, 0.7), loop=True) / 0.12 * 0.1
    out = dsp.sat(out, 0.9) / 0.9
    scrub = filt(dsp.shaped_noise(n, "scrub", -3), hp(420, 2), peak(1500, 0.8, 7), lp(5200, 2), loop=True)
    scrub *= 1 + 0.5 * dsp.wander(n, "scrub swell", 12)
    body = filt(dsp.shaped_noise(n, "tread", -6), bp(210, 0.8), loop=True)
    x = out / np.std(out) + 0.8 * scrub / np.std(scrub) + 0.35 * body / np.std(body)
    return dsp.room(x, 0.3, 0.25, "skid air", 3000, loop=True)


def rubble():
    """Broken brick thrown about under the tyres."""
    n = secs(4.2)
    r = dsp.rng("rubble")
    count = 1500
    x = dsp.grains(
        n, r.uniform(0, n / SR, count), r.lognormal(-1.2, 0.8, count),
        np.exp(r.normal(np.log(1150), 0.6, count)), r.uniform(0.008, 0.05, count), "rubble bits", True)
    big = 90
    x += 0.8 * dsp.grains(
        n, r.uniform(0, n / SR, big), r.lognormal(-0.2, 0.5, big), np.exp(r.normal(np.log(260), 0.4, big)),
        r.uniform(0.04, 0.12, big), "rubble lumps", True)
    grit = filt(dsp.shaped_noise(n, "grit", -1), hp(1200, 1), lp(6500, 2), loop=True)
    grit *= 1 + 0.6 * dsp.wander(n, "grit swell", 14)
    low = filt(dsp.shaped_noise(n, "roll", -6), bp(95, 0.7), loop=True)
    low *= 1 + 0.6 * dsp.wander(n, "roll swell", 9)
    return x / np.std(x) + 0.35 * grit / np.std(grit) + 0.75 * low / np.std(low)


def scrape():
    """Sheet metal dragged along a wall: grinding noise exciting a loose panel."""
    n = secs(3.1)
    r = dsp.rng("scrape")
    grind = dsp.shaped_noise(n, "grind", -1.5)
    chatter = np.zeros(n)
    at = 0.0
    while at < n / SR:
        m = 500
        dsp.put(chatter, secs(at), r.standard_normal(m) * np.exp(-np.arange(m) / 70.0), r.uniform(0.3, 1.4), True)
        at += r.uniform(0.006, 0.034)
    drive = 0.55 * grind + 1.1 * chatter / np.std(chatter)
    curves = [340, 515, 790, 1130, 1490, 2210, 2950, 4100]
    ring = sum(
        filt(drive, bp(hz * r.uniform(0.95, 1.05), 16 + 5 * k % 13), loop=True) * r.uniform(0.6, 1.2) *
        np.clip(0.6 + 0.7 * dsp.wander(n, "panel %d" % k, 6), 0.05, 2) for k, hz in enumerate(curves))
    rasp = filt(drive, hp(700, 1), lp(5500, 2), loop=True)
    low = filt(drive, bp(170, 1.2), loop=True)
    x = ring / np.std(ring) + 0.8 * rasp / np.std(rasp) + 0.6 * low / np.std(low)
    x = dsp.sat(x, 0.7)
    return dsp.room(x, 0.3, 0.2, "scrape air", 3000, loop=True)


def wind():
    """Open ground with half-empty buildings on it."""
    n = secs(9.0)
    base = dsp.shaped_noise(n, "wind", -5)
    gust = 0.75 + 0.4 * dsp.wander(n, "gust", 0.5) + 0.12 * dsp.wander(n, "flutter", 3)
    x = filt(base, hp(70, 1), lp(700, 1), loop=True) * gust
    x /= np.std(x)
    for k, hz in enumerate([290, 460, 710]):
        lean = np.clip(gust - 0.6 + 0.25 * dsp.wander(n, "gap %d" % k, 0.8), 0, None) ** 1.5
        w = filt(dsp.shaped_noise(n, "whistle %d" % k, -2), bp(hz, 14), loop=True)
        x += 0.35 * lean * w / np.std(w)
    return x


def rotor():
    """A heavy two-bladed helicopter heard from inside: slap, engine and rattling doors."""
    n = secs(2.4)
    t = dsp.taxis(n)
    beat = (t * 25 / 2.4) % 1.0
    slap = np.exp(-beat * 7) - 0.4 * np.exp(-beat * 2.5)
    low = np.sin(2 * np.pi * (170 / 2.4) * t) * slap
    air = filt(dsp.shaped_noise(n, "blades", -3), bp(210, 0.8), lp(1500, 2), loop=True)
    x = low + 0.9 * air / np.std(air) * np.clip(slap, 0, None)
    turbine = filt(dsp.shaped_noise(n, "turbine", 0), bp(1450, 9), loop=True)
    door = filt(dsp.shaped_noise(n, "door", 0), bp(620, 5), loop=True) * np.exp(-((beat + 0.7) % 1.0) * 9)
    return x + 0.16 * turbine / np.std(turbine) + 0.3 * door / np.std(door)


def main():
    dsp.save("loops/skid", skid(), TARGET, True)
    dsp.save("loops/rubble", rubble(), TARGET, True)
    dsp.save("loops/rotor", rotor(), TARGET, True)
    dsp.save("loops/scrape", scrape(), TARGET, True)
    dsp.save("loops/wind", filt(wind(), shelf(3000, -6), loop=True), -26.0, True, 4)


if __name__ == "__main__":
    main()
