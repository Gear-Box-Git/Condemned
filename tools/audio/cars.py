"""What a car says when it is hurt or lands hard."""
import numpy as np

import dsp
from dsp import bp, filt, hp, lp, peak, secs
from impacts import panel_ring, thud


def misfire(i):
    """Unburnt fuel lights in the pipe: a flat bang with a cough behind it."""
    name = "misfire %d" % i
    r = dsp.rng(name)
    n = secs(0.5)
    x = np.zeros(n)
    at = 0.0
    for k in range(1 + i % 3):
        m = n - secs(at)
        pop = dsp.blend((1.0, thud(m, r.uniform(210, 290), 88, 0.12, name)),
                        (0.9, filt(dsp.shaped_noise(m, name + str(k), -2), hp(250, 1), peak(850, 1.0, 7), lp(4500, 2)) * dsp.decay(m, 0.09, 0.0005)))
        dsp.put(x, secs(at), pop, 0.8 ** k)
        at += r.uniform(0.06, 0.11)
    return dsp.room(dsp.sat(x, 2.0, 0.15), 0.4, 0.3, "street", 2200)


def landing(i):
    """Springs to the stops, then everything bolted on catches up."""
    name = "landing %d" % i
    r = dsp.rng(name)
    n = secs(1.0)
    x = dsp.blend((1.0, thud(n, r.uniform(115, 140), 48, 0.28, name)),
                  (0.45, panel_ring(n, r.uniform(150, 220), 24, 0.25, name)),
                  (0.4, filt(dsp.shaped_noise(n, name + " tyre", -2), bp(900, 0.8)) * dsp.decay(n, 0.09, 0.004)))
    count = 14
    x += 0.22 * dsp.norm(dsp.grains(n, 0.05 + r.exponential(0.14, count).clip(0, 0.8), r.uniform(0.3, 1, count),
                                    r.uniform(600, 2600, count), r.uniform(0.02, 0.08, count), name + " kit"))
    return dsp.room(dsp.sat(x, 1.8, 0.1), 0.4, 0.25, "street", 2400)


def main():
    for i in (1, 2, 3):
        dsp.save("cars/misfire_%d" % i, misfire(i), -19)
        dsp.save("cars/landing_%d" % i, landing(i), -18)


if __name__ == "__main__":
    main()
