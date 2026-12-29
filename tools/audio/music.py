"""The track: 'Notice to Quit'. 140 bpm, 32 bars, D, four stems that stack.

Everything is written below as numbers and played by instruments made here. Notes are laid
on a circle, so tails at the end ring over into the start and every stem loops cleanly.

  drums   kit plus struck scrap, plays from the first moment
  bass    the riff
  guitar  the riff again in two distorted guitars, chords in the middle section
  high    lead, arpeggio, double-time cymbals and toms, for when the map is coming down
"""
import numpy as np
from scipy.signal import lfilter

import dsp
from dsp import SR, bp, filt, hp, lp, peak, secs

STEP = 4725  # a sixteenth at 140 bpm, exact at 44.1 kHz
BARS = 32
N = STEP * 16 * BARS
D1 = 36.7081
TARGET_FULL_MIX = -16.0

# (step, length, semitones from D). The riff pushes off the beat and leans on the flat second.
RIFF_A = [(0, 2, 0), (3, 2, 0), (6, 1, 0), (7, 2, 1), (10, 2, -2), (12, 3, 0)]
RIFF_B = [(0, 2, 0), (3, 2, 0), (6, 2, 3), (8, 3, 1), (11, 2, -2), (13, 1, -4), (14, 2, -2)]
RIFF_C = [(0, 2, 0), (3, 3, 5), (6, 2, 6), (8, 3, 5), (11, 2, 3), (13, 1, 1), (14, 2, -2)]
RIFF_D = [(0, 2, 0), (3, 2, 0), (6, 2, -4), (8, 2, -3), (10, 2, -2), (12, 1, 1), (13, 1, 3), (14, 2, 4)]
VERSE = [RIFF_A, RIFF_B, RIFF_A, RIFF_C, RIFF_A, RIFF_B, RIFF_A, RIFF_D]
LIFT = [-4, -4, -2, -2, -7, -7, -5, -5]  # B flat, C, G minor, A

# Lead for the middle section, from D5: (bar, step, length, semitones)
LEAD = [
    (16, 0, 6, 3), (16, 6, 6, 5), (16, 12, 4, 3), (17, 0, 8, 0), (17, 8, 4, -2), (17, 12, 4, 0),
    (18, 0, 6, 2), (18, 6, 6, 5), (18, 12, 4, 7), (19, 0, 11, 5), (19, 12, 4, 2),
    (20, 0, 6, 5), (20, 6, 6, 8), (20, 12, 4, 10), (21, 0, 6, 12), (21, 6, 6, 10), (21, 12, 4, 8),
    (22, 0, 11, 7), (22, 12, 4, 8), (23, 0, 8, 11), (23, 8, 7, 7),
]
# Short answers to the riff, second bar of each pair.
ANSWERS = [
    (9, [(8, 2, 12), (10, 1, 13), (11, 3, 10), (14, 2, 8)]), (11, [(4, 2, 5), (6, 2, 6), (8, 6, 7)]),
    (13, [(8, 2, 12), (10, 1, 13), (11, 5, 15)]), (15, [(0, 2, 7), (2, 2, 8), (4, 2, 10), (6, 8, 13)]),
    (25, [(8, 2, 12), (10, 1, 13), (11, 3, 10), (14, 2, 8)]), (27, [(4, 2, 17), (6, 2, 15), (8, 6, 13)]),
    (29, [(6, 2, 12), (8, 2, 13), (10, 6, 16)]), (31, [(0, 4, 12), (4, 4, 13), (8, 7, 16)]),
]


def is_lift(bar):
    return 16 <= bar < 24


def riff(bar):
    return VERSE[bar % 8]


# Drums


def kick(hard=1.0):
    n = secs(0.42)
    body = dsp.sweep(n, [(0, 190), (0.018, 98), (0.07, 56), (0.3, 45), (1, 44)]) * dsp.decay(n, 0.42, 0.001)
    click = filt(dsp.shaped_noise(n, "kick click", 0), hp(1500, 1), lp(6500, 2)) * dsp.decay(n, 0.018)
    return dsp.norm(dsp.sat(dsp.norm(body) * 1.5 + 0.4 * dsp.norm(click), 1.8)) * hard


def snare(i):
    n = secs(0.36)
    name = "snare %d" % i
    skin = dsp.modes(n, [186, 278, 331, 475], [0.16, 0.12, 0.1, 0.07], [1, 0.7, 0.5, 0.3], "snare skin")
    wires = filt(dsp.shaped_noise(n, name, 0), hp(1100, 1), peak(3400, 0.8, 4), lp(9500, 2)) * dsp.decay(n, 0.24, 0.0005)
    crack = filt(dsp.shaped_noise(n, name + " c", 0), bp(1900, 0.8)) * dsp.decay(n, 0.05)
    x = dsp.blend((0.9, skin), (1.0, wires), (0.8, crack))
    return dsp.norm(dsp.sat(dsp.room(x, 0.35, 0.5, "drum room", 4000, 0.008), 2.2))


def hat(i, length):
    n = secs(length + 0.03)
    r = dsp.rng("hat %d" % (i % 4))
    ring = sum(np.sign(np.sin(2 * np.pi * hz * dsp.taxis(n) + r.random() * 6)) for hz in (3170, 4210, 5470, 6340, 7870, 8630))
    x = 0.5 * ring / 6 + 0.6 * r.standard_normal(n)
    return dsp.norm(filt(x, hp(6800, 4), lp(13000, 2)) * dsp.decay(n, length * 1.5, 0.0005))


def crash(i):
    n = secs(2.4)
    r = dsp.rng("crash %d" % i)
    hz = np.exp(r.uniform(np.log(420), np.log(11000), 130))
    x = dsp.modes(n, hz, 0.7 + 2200 / hz * r.uniform(0.5, 1.0, 130), r.uniform(0.3, 1, 130), "crash %d" % i)
    wash = filt(dsp.shaped_noise(n, "wash %d" % i, 0), hp(3000, 2), lp(12000, 2)) * dsp.decay(n, 1.7, 0.004)
    return dsp.blend((0.8, x), (1.0, wash))


def tom(hz):
    n = secs(0.5)
    x = dsp.sweep(n, [(0, hz * 1.6), (0.04, hz * 1.1), (0.4, hz)]) * dsp.decay(n, 0.45, 0.001)
    slap = filt(dsp.shaped_noise(n, "tom", -2), lp(3000, 2)) * dsp.decay(n, 0.05)
    return dsp.norm(dsp.sat(dsp.norm(x) + 0.35 * dsp.norm(slap), 1.5))


def scrap(i):
    """Brake drum, scaffold pole, girder."""
    n = secs(0.4)
    base = (640, 910, 395)[i]
    return dsp.blend((1.0, dsp.modes(n, base * np.array([1, 1.47, 2.09, 2.56, 3.93, 5.2]),
                                     [0.28, 0.2, 0.16, 0.12, 0.08, 0.05], [1, 0.8, 0.8, 0.6, 0.4, 0.3], "scrap %d" % i)),
                     (0.4, filt(dsp.shaped_noise(n, "strike", 0), bp(2600, 0.7)) * dsp.decay(n, 0.03)))


class Track:
    """Two channels on a circle."""

    def __init__(self, step=STEP, steps=16, bars=BARS):
        self.step, self.steps, self.n = step, steps, step * steps * bars
        self.x = np.zeros((self.n, 2))

    def hit(self, bar, step, sound, gain, pan=0.0, late=0):
        at = int((bar * self.steps + step) * self.step + late)
        idx = (at + np.arange(len(sound))) % self.n
        a = (pan + 1) * np.pi / 4
        np.add.at(self.x[:, 0], idx, sound * gain * np.cos(a) * 1.414)
        np.add.at(self.x[:, 1], idx, sound * gain * np.sin(a) * 1.414)

    def each(self, *curves):
        self.x = np.stack([filt(c, *curves, loop=True) for c in self.x.T], 1)
        return self

    def room(self, seconds, wet, name, dark):
        self.x = np.stack([dsp.room(c, seconds, wet, name + side, dark, loop=True) for c, side in zip(self.x.T, "LR")], 1)
        return self


def drums():
    t = Track()
    r = dsp.rng("drummer")
    kicks, snares = kick(), [snare(i) for i in range(4)]
    tight = [hat(i, 0.045) for i in range(4)]
    wide = hat(9, 0.22)
    toms = [tom(h) for h in (165, 124, 88)]
    metal = [scrap(i) for i in range(3)]
    smash = [crash(i) for i in range(2)]

    def human():
        return int(r.normal(0, 70))

    for bar in range(BARS):
        last = bar % 8 == 7
        if is_lift(bar):
            beat, back = [0, 6, 10, 14], [8]
        elif bar >= 24:
            beat, back = [0, 3, 4, 7, 8, 10, 12, 15], [4, 12]
        else:
            beat, back = ([0, 3, 7, 10], [4, 12]) if bar % 2 == 0 else ([0, 3, 6, 10, 11], [4, 12])
        fill = 8 if last else 16
        for s in beat:
            if s < fill or s == 8:
                t.hit(bar, s, kicks, 0.62 if s % 4 == 0 else 0.52, 0, human() // 2)
        for s in back:
            if s < fill:
                t.hit(bar, s, snares[int(r.integers(4))], 0.8, 0.04, human())
        for s in range(0, fill, 2):
            opened = s == 14 or (is_lift(bar) and s % 8 == 4)
            t.hit(bar, s, wide if opened else tight[int(r.integers(4))], (0.36 if s % 4 == 0 else 0.24), 0.3, human())
        # Ghost strokes keep it rolling.
        for s in (7, 9, 15):
            if s < fill and not is_lift(bar) and r.random() < 0.7:
                t.hit(bar, s, snares[int(r.integers(4))], 0.12, 0.04, human())
        pattern = [(2, 0), (5, 1), (11, 0), (14, 2)] if bar % 2 == 0 else [(2, 0), (5, 1), (9, 2), (13, 1)]
        for s, k in pattern:
            if s < fill:
                t.hit(bar, s, metal[k], 0.24 if not is_lift(bar) else 0.15, (-0.5, 0.55, -0.2)[k], human())
        if last:
            steps = [(8, 0), (9, 0), (10, 1), (11, 0), (12, 1), (13, 2), (14, 2), (15, 2)]
            for s, k in steps:
                t.hit(bar, s, toms[k], 0.55 + 0.03 * (s - 8), (-0.4, 0.0, 0.4)[k], human())
                if s % 2 == 0:
                    t.hit(bar, s, snares[0], 0.3, 0.04, human())
        if bar % 8 == 0:
            t.hit(bar, 0, smash[(bar // 8) % 2], 0.4, -0.35 if bar % 16 else 0.35)
    t.each(peak(800, 0.6, 5)).room(0.55, 0.22, "kit room", 3500)
    t.x = np.tanh(t.x * 1.35) / 1.35
    return t.x


# Strings


def string(hz, seconds, name, bright, sustain):
    """Plucked string: noise going round a delay line that gets duller each trip."""
    n = secs(seconds)
    period = SR / hz
    pick = dsp.rng(name).uniform(-1, 1, int(period))
    pick = lfilter([bright], [1, bright - 1], pick - np.mean(pick))
    x = np.zeros(n)
    x[:len(pick)] = pick[:n]
    x[: len(pick)] -= np.roll(pick, int(period * 0.13))[:n]
    blend = 0.5 if sustain < 1 else 0.32
    delay = period - blend
    whole = int(delay)
    frac = delay - whole
    keep = 10 ** (-3 / (hz * sustain))
    a = np.zeros(whole + 3)
    a[0] = 1
    # Fractional delay times a two-point average.
    for k, w in ((0, 1 - frac), (1, frac)):
        a[whole + k] -= keep * w * (1 - blend)
        a[whole + k + 1] -= keep * w * blend
    return dsp.norm(lfilter([1], a, x))


def bass():
    t = Track()
    cache = {}

    def play(bar, step, length, semi, gain=1.0):
        key = (semi, length)
        if key not in cache:
            n = secs(length * STEP / SR + 0.03)
            hz = D1 * 2 ** (semi / 12) * (2 if semi < -3 else 1)
            s = string(hz, n / SR, "bass %d" % semi, 0.55, 3.0)
            tone = dsp.taxis(n) * hz
            saw = sum(np.sin(2 * np.pi * tone * k) / k for k in range(1, 14))
            x = 0.7 * s + 0.35 * dsp.norm(saw) + 0.35 * np.sin(2 * np.pi * tone) + 0.4 * np.sin(4 * np.pi * tone)
            gate = np.minimum(1, np.minimum(np.arange(n) / 60, (n - np.arange(n)) / 900))
            cache[key] = x * gate * (0.55 + 0.45 * dsp.decay(n, 0.7))
        t.hit(bar, step, cache[key], gain)

    for bar in range(BARS):
        if is_lift(bar):
            root = LIFT[bar - 16]
            for s in range(0, 16, 2):
                play(bar, s, 2, root + (12 if s in (6, 14) else 0), 0.95 if s % 4 == 0 else 0.8)
        else:
            for s, length, semi in riff(bar):
                play(bar, s, length, semi)
                if bar >= 24 and length > 1:
                    play(bar, s + length - 1, 1, semi + 12, 0.55)
    mono = t.x[:, 0] / np.max(np.abs(t.x))
    return bass_amp(mono)


def bass_amp(mono):
    # Clean lows, driven mids: weight without mud.
    low = filt(mono, lp(190, 2), loop=True)
    grit = dsp.oversampled(filt(mono, hp(120, 1), loop=True), lambda v: np.tanh(7 * v + 0.3) - np.tanh(0.3))
    grit = filt(grit, peak(850, 0.9, 5), lp(2600, 4), hp(140, 2), loop=True)
    x = low / np.std(low) + 0.75 * grit / np.std(grit)
    x = np.tanh(x * 0.55)
    return np.stack([x, x], 1)


def guitar_side(side):
    t = Track()
    cache = {}
    detune = 1.0 + (0.0022 if side == "L" else -0.0025)
    r = dsp.rng("guitarist " + side)

    def chord(bar, step, length, semi, muted, gain=1.0, third=None):
        key = (semi, length, muted, third)
        if key not in cache:
            n = secs(length * STEP / SR + (0.02 if muted else 0.05))
            x = np.zeros(n)
            notes = [0, 7, 12] + ([12 + third] if third else [])
            for k, up in enumerate(notes):
                hz = 2 * D1 * 2 ** ((semi + up) / 12) * detune
                s = string(hz, n / SR, "gtr %s %d %d" % (side, semi, up), 0.45 if muted else 0.8, 0.35 if muted else 5.0)
                dsp.put(x, k * 45, s, (1.0, 0.8, 0.6, 0.45)[k])
            gate = np.minimum(1, (n - np.arange(n)) / 700)
            cache[key] = x * gate * (dsp.decay(n, 0.3) if muted else 1)
        t.hit(bar, step, cache[key], gain, 0, int(r.normal(90, 90)))

    for bar in range(BARS):
        if is_lift(bar):
            root = LIFT[bar - 16]
            third = 3 if root in (-7,) else 4
            up = root + (12 if root < -4 else 0)
            chord(bar, 0, 6, up, False, 1.0, third)
            chord(bar, 6, 6, up, False, 0.9, third)
            chord(bar, 12, 2, up, True)
            chord(bar, 14, 2, up, True)
        else:
            taken = set()
            for s, length, semi in riff(bar):
                chord(bar, s, length, semi, semi == 0 and length < 3, 1.0)
                taken |= set(range(s, s + length))
            if bar >= 24:
                for s in range(16):
                    if s not in taken:
                        chord(bar, s, 1, 0, True, 0.7)
    return guitar_amp(t.x[:, 0] / np.max(np.abs(t.x)), side)


def guitar_amp(x, side):
    # Amplifier: tighten, clip twice, then a closed-back cabinet.
    x = filt(x, hp(130, 2), peak(750, 0.8, 5), loop=True)
    x = dsp.oversampled(x / np.std(x) * 0.2, lambda v: np.tanh(9 * v + 0.35) - np.tanh(0.35))
    x = filt(x, hp(60, 1), peak(500, 1.0, -3), loop=True)
    x = dsp.oversampled(x, lambda v: np.tanh(2.4 * v))
    return filt(x, hp(85, 2), peak(150, 0.9, 5), peak(1900 if side == "L" else 2200, 1.0, 2.5), lp(4000, 4), loop=True)


def guitar():
    a, b = guitar_side("L"), guitar_side("R")
    return two_amps(a, b)


def two_amps(a, b, *shape):
    t = Track(*shape)
    t.x = np.stack([0.95 * a + 0.12 * b, 0.12 * a + 0.95 * b], 1)
    return t.room(0.4, 0.15, "amp room", 3000).x


def high():
    t = Track()
    # Lead: two saws and a square, slightly bent into each note.
    lead = np.zeros(N)

    def sing(bar, step, length, semi, gain=1.0):
        n = secs(length * STEP / SR + 0.12)
        hz = 4 * D1 * 4 * 2 ** (semi / 12)
        tt = dsp.taxis(n)
        f = hz * (1 - 0.055 * np.exp(-tt / 0.022))
        f = f * (1 + 0.006 * np.sin(2 * np.pi * 5.6 * tt) * np.clip((tt - 0.16) / 0.2, 0, 1))
        phase = 2 * np.pi * np.cumsum(f) / SR
        top = int(11000 / hz)
        x = sum((np.sin(k * phase) + np.sin(k * phase * 0.5 * 1.003) * 0.7) / k for k in range(1, top))
        gate = np.minimum(1, tt / 0.005) * np.clip((n / SR - tt) / 0.12, 0, 1)
        dsp.put(lead, (bar * 16 + step) * STEP, x * gate * (0.7 + 0.3 * dsp.decay(n, 0.6)), gain, True)

    for bar, step, length, semi in LEAD:
        sing(bar, step, length, semi)
    for bar, notes in ANSWERS:
        for step, length, semi in notes:
            sing(bar, step, length, semi - 12 if semi > 12 else semi, 0.85)
    lead /= np.max(np.abs(lead))
    lead = dsp.oversampled(lead, lambda v: np.tanh(4 * v + 0.2) - np.tanh(0.2))
    lead = filt(lead, hp(250, 2), peak(1500, 0.8, 4), lp(5200, 2), loop=True)
    echo = np.roll(lead, 3 * STEP) * 0.32 + np.roll(lead, 6 * STEP) * 0.14
    t.x[:, 0] += 0.52 * lead + 0.6 * echo
    t.x[:, 1] += 0.52 * lead + 0.6 * np.roll(echo, 3 * STEP) * 0.8

    # Arpeggio: struck-pipe plucks running in sixteenths, side to side.
    plucks = {}
    for bar in range(BARS):
        if is_lift(bar):
            root = LIFT[bar - 16]
            tones = [0, 7, 12, 15 if root == -7 else 16]
        else:
            root = 0
            tones = [0, 7, 12, 13] if bar % 4 < 2 else [0, 6, 12, 15]
        order = [0, 2, 1, 3, 2, 0, 3, 1, 2, 3, 0, 2, 1, 3, 2, 3]
        for s in range(16):
            semi = root + tones[order[s]]
            if semi not in plucks:
                n = secs(0.24)
                hz = 8 * D1 * 2 ** (semi / 12)
                p = 2 * np.pi * hz * dsp.taxis(n)
                x = np.sin(p + 2.6 * dsp.decay(n, 0.12) * np.sin(2.01 * p) + 0.8 * dsp.decay(n, 0.05) * np.sin(5.3 * p))
                plucks[semi] = x * dsp.decay(n, 0.22, 0.001)
            t.hit(bar, s, plucks[semi], 0.26 if s % 4 == 0 else 0.17, -0.6 if s % 2 else 0.6)

    # Cymbals and toms at double pace.
    r = dsp.rng("second drummer")
    tight = [hat(i, 0.035) for i in range(4)]
    smash = [crash(i + 5) for i in range(2)]
    toms = [tom(h) for h in (180, 135, 98)]
    for bar in range(BARS):
        for s in range(16):
            t.hit(bar, s, tight[int(r.integers(4))], (0.24, 0.1, 0.17, 0.12)[s % 4], -0.3, int(r.normal(0, 60)))
        if bar % 4 == 0 or is_lift(bar) and bar % 2 == 0:
            t.hit(bar, 0, smash[bar // 4 % 2], 0.34, 0.45)
        for s, k in [(0, 2), (3, 2), (6, 1), (8, 2), (11, 1), (14, 0)]:
            t.hit(bar, s, toms[k], 0.3, (0.5, 0.1, -0.4)[k], int(r.normal(0, 60)))
    # Air building into each eight-bar turn.
    for bar in (6, 14, 22, 30):
        n = 2 * 16 * STEP
        u = np.arange(n) / n
        rise = dsp.shaped_noise(n, "riser %d" % bar, 0)
        swept = sum(filt(rise, bp(hz, 1.5)) * np.exp(-((u * 6 - k) / 1.1) ** 2) for k, hz in enumerate(np.geomspace(400, 7000, 7)))
        t.hit(bar, 0, dsp.norm(swept) * u ** 2 * np.minimum(1, (1 - u) * 60), 0.3)
    return t.room(0.9, 0.2, "high hall", 4000).x


def mix_down(track, makers, levels, full=TARGET_FULL_MIX):
    """Balance the stems against each other, then set one gain for all, so they stay as mixed."""
    stems = {}
    for name, make in makers.items():
        x = make()
        x = x - np.mean(x, axis=0)
        x = np.stack([filt(c, hp(32, 2), loop=True) for c in x.T], 1)
        x *= 10 ** ((levels[name] - dsp.loudness(x)[0]) / 20)
        stems[name] = x
    gain = 10 ** ((full - dsp.loudness(sum(stems.values()))[0]) / 20)
    top = 10 ** (-3 / 20)
    for name, x in stems.items():
        x = dsp.soft_limit(x * gain, top)
        x *= min(1.0, top / dsp.true_peak(x))
        dsp.write("music/%s_%s" % (track, name), x, True, 4)
        dsp.note_level("music/%s_%s" % (track, name), dsp.loudness(x)[0], True)
    mix = sum(stems.values()) * gain
    print("%s: full mix %.1f LUFS, true peak %.1f dB" % (track, dsp.loudness(mix)[0], 20 * np.log10(dsp.true_peak(mix))))


def main():
    mix_down("notice", {"drums": drums, "bass": bass, "guitar": guitar, "high": high},
             {"drums": -20.0, "bass": -21.5, "guitar": -21.5, "high": -21.0})


if __name__ == "__main__":
    main()
