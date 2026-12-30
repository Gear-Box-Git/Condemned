"""Engine loops. Every combustion is placed one by one and sent down an exhaust.

A cylinder opens its valve: a sharp blowdown pulse, then a slow push of the piston. Each
cylinder has its own strength, header length and small cycle-to-cycle changes, so nothing
repeats exactly. Pulses of one bank share a pipe that rings, then a muffler. On top come
exhaust hiss, intake honk through the airbox, valve gear, and whine where it belongs.
"""
import sys

import numpy as np

import dsp
from dsp import SR, bp, filt, hp, lp, peak, pipe, shelf

TARGET = -20.0
SECONDS = 3.2

CARS = {
    # Cross-plane V8: even firing overall, uneven on each bank. That is the burble.
    "muscle": {
        "fire": [(0, 0), (90, 1), (180, 1), (270, 0), (360, 1), (450, 0), (540, 0), (630, 1)],
        "rpm": {"idle": 720, "low": 1500, "mid": 2800, "high": 4700},
        "spread": 0.16, "wobble": 0.085, "timing": 2.6,
        "pipes": [0.0143, 0.0158], "reflect": 0.5, "damp": 1500, "header": (0.0022, 0.0009),
        "blow": (13, 46), "push": 0.42,
        "muffler": [lp(4200, 1), peak(92, 1.1, 2), peak(235, 1.2, -3), peak(620, 1.3, 7), peak(1350, 1.5, 7), peak(2600, 1.8, 4)],
        "hiss": 0.24, "intake": (0.5, [bp(235, 2.0), bp(520, 2.2)]), "valves": (0.10, 3300),
        "drive": 2.4, "bias": 0.35, "whine": None, "radiate": 130,
    },
    # Five-cylinder diesel: low, hard-edged knock at every combustion, whistling turbo.
    "pickup": {
        "fire": [(0, 0), (144, 0), (288, 0), (432, 0), (576, 0)],
        "rpm": {"idle": 640, "low": 1200, "mid": 2050, "high": 3150},
        "spread": 0.13, "wobble": 0.07, "timing": 1.6,
        "pipes": [0.0196], "reflect": 0.5, "damp": 900, "header": (0.003, 0.0014),
        "blow": (16, 60), "push": 0.6,
        "muffler": [lp(1500, 1), peak(68, 1.2, 6), peak(165, 1.5, 2), peak(390, 1.7, 5), peak(820, 2.0, 3)],
        "hiss": 0.2, "intake": (0.35, [bp(180, 1.8), bp(400, 2.5)]), "valves": (0.10, 2500),
        "drive": 1.9, "bias": 0.35, "whine": (6100, 0.035), "radiate": 95,
        "knock": 0.5,
    },
    # Small four on short open pipes, revving twice as high. All rasp.
    "buggy": {
        "fire": [(0, 0), (180, 1), (360, 1), (540, 0)],
        "rpm": {"idle": 1250, "low": 3300, "mid": 6000, "high": 9400},
        "spread": 0.2, "wobble": 0.09, "timing": 3.5,
        "pipes": [0.0049, 0.0056], "reflect": 0.68, "damp": 4200, "header": (0.0011, 0.0006),
        "blow": (15, 40), "push": 0.2,
        "muffler": [hp(260, 2), peak(400, 1.2, -4), peak(980, 1.3, 8), peak(2100, 1.5, 9), peak(3600, 2.0, 5), lp(7000, 2)],
        "hiss": 0.4, "intake": (0.85, [bp(480, 1.6), bp(1150, 2.0)]), "valves": (0.07, 5200),
        "drive": 2.8, "bias": 0.45, "whine": None, "radiate": 260,
    },
    # Turbocharged four through one straight pipe: a tight, hollow bark that crackles off the gas.
    "hatch": {
        "fire": [(0, 0), (180, 0), (360, 0), (540, 0)],
        "rpm": {"idle": 980, "low": 2300, "mid": 4200, "high": 6700},
        "spread": 0.22, "wobble": 0.10, "timing": 3.0,
        "pipes": [0.0105], "reflect": 0.6, "damp": 2400, "header": (0.0019, 0.0011),
        "blow": (14, 44), "push": 0.3,
        "muffler": [hp(95, 1), peak(210, 1.2, 4), peak(560, 1.4, 7), peak(1500, 1.6, 6), peak(2900, 2.0, 5), lp(6000, 1)],
        "hiss": 0.34, "intake": (0.6, [bp(330, 1.8), bp(760, 2.2)]), "valves": (0.08, 4300),
        "drive": 2.6, "bias": 0.4, "whine": (8600, 0.045), "radiate": 180,
    },
    # Two-stroke six out of an old bus: a charge every sixty degrees, so it drones and howls.
    "van": {
        "fire": [(60 * k, k % 2) for k in range(12)],
        "rpm": {"idle": 620, "low": 1050, "mid": 1650, "high": 2300},
        "spread": 0.3, "wobble": 0.09, "timing": 2.2,
        "pipes": [0.0172, 0.0181], "reflect": 0.45, "damp": 1100, "header": (0.0032, 0.0019),
        "blow": (9, 30), "push": 0.35,
        "muffler": [lp(2300, 1), peak(80, 1.2, 4), peak(260, 1.3, 4), peak(520, 1.6, 6), peak(1150, 1.8, 5)],
        "hiss": 0.3, "intake": (0.45, [bp(210, 1.8), bp(470, 2.2)]), "valves": (0.12, 2100),
        "drive": 2.0, "bias": 0.35, "whine": (2700, 0.05), "radiate": 105,
        "knock": 0.22,
    },
    # Cross-plane V8 again, but bigger lungs and hardly any pipe: lumpy at rest, a compressor singing over it.
    "rod": {
        "fire": [(0, 0), (90, 1), (180, 0), (270, 1), (360, 1), (450, 0), (540, 0), (630, 1)],
        "rpm": {"idle": 840, "low": 1800, "mid": 3300, "high": 5600},
        "spread": 0.24, "wobble": 0.13, "timing": 4.0,
        "pipes": [0.0062, 0.0071], "reflect": 0.62, "damp": 3000, "header": (0.0016, 0.0009),
        "blow": (15, 50), "push": 0.35,
        "muffler": [hp(60, 1), peak(125, 1.1, 5), peak(430, 1.3, 5), peak(980, 1.4, 8), peak(2300, 1.7, 6), lp(6500, 1)],
        "hiss": 0.36, "intake": (0.7, [bp(280, 1.7), bp(640, 2.0)]), "valves": (0.08, 3600),
        "drive": 3.0, "bias": 0.45, "whine": (5200, 0.06), "radiate": 120,
    },
}


def pulse_train(n, cycle, cycles, cyl, spec, load, r):
    """Gas flow out of one cylinder, on a circle of n samples."""
    angle = spec["fire"][cyl][0]
    rise, fall = (a / 720 * cycle for a in spec["blow"])
    rise = max(rise, 1.6)
    if load < 0.5:
        rise *= 1.7
        fall *= 1.35
    strength = 1 + spec["spread"] * r.uniform(-1, 1)
    offset = r.uniform(-1, 1) * spec["timing"]
    length = int(cycle * 0.62)
    out = np.zeros(n)
    for c in range(cycles):
        at = (c + (angle + offset + r.normal() * spec["timing"] * 0.35) / 720) * cycle
        a = strength * max(0.2, 1 + spec["wobble"] * (1.0 if load > 0.5 else 2.4) * r.normal())
        if load < 0.5 and r.random() < 0.10:
            # Overrun: unburnt fuel lights in the pipe now and then.
            a *= r.uniform(1.8, 2.6)
        k = np.arange(int(at), int(at) + length)
        u = k - at
        u = np.maximum(u, 0)
        blow = (1 - np.exp(-u / rise * 2)) * np.exp(-u / fall)
        w = 0.3 * cycle
        push = np.where(u < w, np.sin(np.pi * np.minimum(u / w, 1)) ** 2, 0)
        np.add.at(out, k % n, a * (blow + spec["push"] * (0.35 + 0.65 * load) * push))
    return out


def no_hum(x, most):
    """Real pipes spread their energy. Turn down any single partial above a `most` share."""
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    spec = np.fft.rfft(x)
    w = int(4 / f[1]) + 1
    for _ in range(40):
        power = np.abs(spec) ** 2
        near = np.convolve(power, np.ones(w), "same")
        k = int(np.argmax(near))
        share = near[k] / np.sum(power)
        if share <= most:
            break
        cut = 1 - np.sqrt(most * 0.9 * (1 - share) / (share * (1 - most * 0.9)))
        spec *= 1 - cut * np.exp(-((f - f[k]) / 4.0) ** 2)
    return np.fft.irfft(spec, n)


def engine(name, layer, load, seconds=SECONDS):
    spec = CARS[name]
    rpm = spec["rpm"][layer]
    r = dsp.rng("%s %s %s" % (name, layer, load))
    # The same engine has the same uneven cylinders at every speed.
    cycle = 120.0 / rpm * SR
    cycles = max(int(round(seconds * SR / cycle)), 3)
    n = int(round(cycles * cycle))
    cycle = n / cycles
    speed = rpm / spec["rpm"]["high"]

    banks = [np.zeros(n) for _ in spec["pipes"]]
    flow_all = np.zeros(n)
    base, extra = spec["header"]
    own = dsp.rng(name + " headers")
    for cyl, (_, bank) in enumerate(spec["fire"]):
        flow = pulse_train(n, cycle, cycles, cyl, spec, load, r)
        header = base + extra * own.uniform(-1, 1)
        banks[bank] += filt(flow, pipe(header, 0.35, 3500), loop=True)
        flow_all += flow
    flow_all /= np.max(flow_all)

    exhaust = np.zeros(n)
    for i, flow in enumerate(banks):
        hiss = dsp.shaped_noise(n, "%s hiss %s %d" % (name, layer, i), -2)
        rough = np.maximum(flow / np.max(flow), 0) ** 1.3 * filt(hiss, hp(350, 1), loop=True)
        amount = spec["hiss"] * (0.35 + 0.65 * load) * (0.5 + 0.8 * speed)
        gas = flow / np.std(flow) + amount * rough / np.std(rough)
        # Heard from one side, so the near bank wins and the uneven beat survives.
        gas *= 1.0 if i == 0 else 0.55
        exhaust += filt(gas, pipe(spec["pipes"][i], spec["reflect"], spec["damp"]), hp(spec["radiate"], 1), loop=True)
    exhaust = filt(exhaust, *spec["muffler"], loop=True)
    exhaust /= np.std(exhaust)

    # Intake: each inlet stroke gulps through the airbox, loud only with the throttle open.
    gulp = filt(np.roll(flow_all, int(cycle * 0.47)), lp(900, 1), loop=True)
    air = dsp.shaped_noise(n, name + layer + " air", -4) * (gulp / np.max(gulp)) ** 2
    amount, tubes = spec["intake"]
    honk = sum(filt(gulp / np.std(gulp) + 0.5 * air / np.std(air), t, loop=True) for t in tubes)
    honk *= amount * (0.12 + 0.88 * load) * (0.45 + 0.75 * speed) / np.std(honk)

    # Valve gear and, on the diesel, combustion knock ringing the block.
    ticks = np.zeros(n)
    level, pitch = spec["valves"]
    for c in range(cycles):
        for angle, _ in spec["fire"]:
            for shift, g in ((130, 1.0), (395, 0.7)):
                at = int((c + (angle + shift) / 720) * cycle)
                m = 260
                ring = r.standard_normal(m) * np.exp(-np.arange(m) / 40.0)
                dsp.put(ticks, at, ring, g * r.uniform(0.5, 1.2), True)
    ticks = filt(ticks, bp(pitch, 1.6), loop=True)
    ticks *= level * (1.5 - speed) / np.std(ticks)
    if "knock" in spec:
        clack = np.zeros(n)
        for c in range(cycles):
            for angle, _ in spec["fire"]:
                m = 900
                ring = r.standard_normal(m) * np.exp(-np.arange(m) / 90.0)
                dsp.put(clack, int((c + (angle - 6) / 720) * cycle), ring, r.uniform(0.6, 1.3), True)
        clack = filt(clack, peak(900, 3, 12), peak(1650, 4, 14), peak(2700, 4, 10), hp(500, 2), lp(4200, 2), loop=True)
        ticks += clack / np.std(clack) * spec["knock"] * (0.55 + 0.45 * load) * (1.35 - 0.7 * speed)

    drive = spec["drive"] * (0.45 + 0.55 * load)
    x = (exhaust + honk) / 3.2
    x = dsp.oversampled(x, lambda v: dsp.sat(v, drive, spec["bias"]), 2)
    x = x / np.std(x) + ticks
    if spec["whine"]:
        pitch, amount = spec["whine"]
        hz = pitch * (0.45 + 0.55 * speed)
        turns = round(hz * n / SR)
        phase = 2 * np.pi * turns * np.arange(n) / n + 3.0 * dsp.wander(n, name + " turbo", 4)
        x += amount * (0.3 + 0.7 * load) * speed * 4 * np.sin(phase) * (1 + 0.3 * dsp.wander(n, name + " t2", 9))
    # Off the gas the whole thing sits further down the pipe.
    colour = [hp(38, 2)]
    if load < 0.5:
        colour += [shelf(700, -7), peak(300, 1.2, 2)]
    x = no_hum(filt(x, *colour, loop=True), 0.17 if load > 0.5 else 0.24)
    return dsp.room(x, 0.35, 0.18, name + " yard", 1800, 0.012, loop=True)


def main(names=tuple(CARS)):
    for name in names:
        for layer in ("idle", "low", "mid", "high"):
            load = 0.32 if layer == "idle" else 1.0
            dsp.save("engines/%s_%s" % (name, layer if layer == "idle" else "on_" + layer),
                     engine(name, layer, load), TARGET, True)
        for layer in ("low", "high"):
            dsp.save("engines/%s_off_%s" % (name, layer), engine(name, layer, 0.0), TARGET, True)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:] or tuple(CARS)))
