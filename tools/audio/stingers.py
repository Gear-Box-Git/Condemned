"""Match signals and menus. Tones are struck steel, horns and sirens: found on a
demolition site, and in the key of the music (D)."""
import numpy as np

import dsp
from dsp import bp, filt, hp, lp, peak, secs, shelf
from impacts import metal, panel_ring, thud

D4 = 293.665


def note(semitones):
    return D4 * 2 ** (semitones / 12)


def horn(n, hz, name, bite=1.0):
    """Air horn: a reed that overshoots, through a flare. Two slightly unlike reeds."""
    t = dsp.taxis(n)
    x = np.zeros(n)
    for k, off in enumerate((0.996, 1.0, 1.005)):
        f = hz * off * (1 - 0.05 * np.exp(-t / 0.03)) * (1 + 0.002 * dsp.wander(n, name + str(k), 6))
        phase = np.cumsum(f) / dsp.SR + k * 0.31
        x += np.tanh(3.0 * (np.sin(2 * np.pi * phase) + 0.45 * bite * np.sin(4 * np.pi * phase + 0.6)) + 0.4)
    breath = filt(dsp.shaped_noise(n, name + " breath", -2), bp(1600, 0.8)) * 0.25
    x = filt(x + breath, hp(150, 1), peak(900, 0.9, 6), peak(2100, 1.3, 4), lp(4200, 2))
    return x / np.max(np.abs(x))


def bell(n, hz, name, t60=0.8):
    """A struck length of rail."""
    ratios = np.array([1, 2.01, 2.76, 4.07, 5.4, 6.9])
    return dsp.modes(n, hz * ratios, t60 / ratios ** 0.7, [1, 0.55, 0.5, 0.3, 0.25, 0.12], name)


def shape(n, hold, release):
    return dsp.env(n, [(0, 0), (0.008, 1), (hold, 0.85), (hold + release, 0), (99, 0)])


def beep():
    n = secs(0.5)
    x = dsp.blend((1.0, horn(n, note(0), "beep") * shape(n, 0.13, 0.08)), (0.7, bell(n, note(0), "beep bell", 0.45)),
                  (0.4, thud(n, 170, 80, 0.15, "beep")))
    return dsp.room(x, 0.7, 0.25, "town", 2200)


def go():
    n = secs(1.5)
    chord = sum(horn(n, note(s), "go %d" % s) for s in (0, 7, 12, 16)) / 4
    x = dsp.blend((1.0, chord * shape(n, 0.55, 0.45)), (0.5, bell(n, note(12), "go bell", 1.0)),
                  (0.5, thud(n, 150, 50, 0.4, "go")))
    return dsp.room(x, 1.2, 0.3, "town", 2400)


def alarm():
    """The red line is close. Low two-tone klaxon, one second round, made to sit under engines."""
    n = secs(1.0)
    x = np.zeros(n)
    for at, hz in ((0.0, 440.0), (0.25, 349.23)):
        m = secs(0.21)
        t = dsp.taxis(m)
        tone = np.tanh(2.2 * np.sin(2 * np.pi * hz * t) + 0.7 * np.sin(2 * np.pi * hz * 1.5 * t))
        dsp.put(x, secs(at), tone * np.minimum(1, t / 0.006) * np.minimum(1, (m / dsp.SR - t) / 0.02), 1.0, True)
    x = filt(x, peak(800, 1.0, 6), peak(1700, 1.2, 4), lp(3300, 2), hp(200, 1), loop=True)
    return dsp.room(x, 0.7, 0.35, "yard alarm", 2200, loop=True)


def siren():
    """Hand-cranked siren: a chopper disc winding up and running down."""
    n = secs(4.6)
    f = np.exp(np.interp(dsp.taxis(n), [0, 1.1, 1.9, 2.5, 3.2, 4.6], np.log([130, 560, 610, 470, 600, 230])))
    f = filt(f - f[0], lp(3, 2)) + f[0]
    phase = np.cumsum(f) / dsp.SR
    x = np.zeros(n)
    for ports, g in ((1.0, 1.0), (1.25, 0.75)):
        p = 2 * np.pi * phase * ports
        x += g * np.tanh(2.0 * np.sin(p) + 0.5 * np.sin(2 * p + 0.5))
    breath = filt(dsp.shaped_noise(n, "siren air", -2), bp(1400, 0.7))
    x += 0.3 * breath / np.std(breath) * (0.5 + 0.5 * np.sin(2 * np.pi * phase))
    x = filt(x, peak(1000, 0.8, 6), lp(3600, 2), hp(140, 1)) * dsp.env(n, [(0, 0), (0.5, 0.7), (1.2, 1), (3.3, 0.9), (4.6, 0)])
    return dsp.room(x, 2.0, 0.45, "town", 1800, 0.06)


def knocked_out():
    n = secs(1.7)
    fallen = np.zeros(n)
    for k, s in enumerate((0, -1, -6)):
        m = n - secs(0.13 * k)
        hold = 0.09 if k < 2 else 0.5
        drop = horn(m, note(s - 12), "out %d" % k, 1.3) * shape(m, hold, 0.05 if k < 2 else 0.5)
        dsp.put(fallen, secs(0.13 * k), drop)
    x = dsp.blend((1.0, fallen), (0.8, metal("heavy", 2)[:n]), (0.7, thud(n, 120, 38, 0.8, "out")))
    return dsp.room(x, 1.3, 0.3, "town", 1900)


def fanfare(steps, seconds, name):
    """Horns in chords over struck rail and floor drums. steps: (beat time, hold, chord)."""
    n = secs(seconds)
    x = np.zeros(n)
    for k, (at, hold, chord) in enumerate(steps):
        m = min(n - secs(at), secs(hold + 0.9))
        brass = sum(horn(m, note(s), "%s %d %d" % (name, k, s)) for s in chord) / len(chord)
        hit = dsp.blend((1.0, brass * shape(m, hold, 0.12 if k < len(steps) - 1 else 0.8)),
                        (0.45, bell(m, note(chord[-1]), name + " bell", 0.7)), (0.6, thud(m, 140, 48, 0.35, name)))
        dsp.put(x, secs(at), hit, 0.9)
    return dsp.room(x, 1.6, 0.35, "town", 2400)


def round_win():
    return fanfare([(0.0, 0.1, (-12, 0, 7)), (0.21, 0.1, (-12, 0, 7)), (0.43, 0.7, (-2, 3, 10)),
                    (0.86, 0.7, (-12, 0, 7, 12, 16))], 2.6, "round")


def match_win():
    return fanfare([
        (0.0, 0.16, (-12, 0, 7)), (0.32, 0.08, (-12, 0, 7)), (0.43, 0.3, (-7, 5, 9)),
        (0.86, 0.3, (-4, 3, 8)), (1.29, 0.3, (-2, 5, 10)), (1.71, 0.16, (-5, 7, 11)),
        (2.0, 0.16, (-5, 7, 14)), (2.29, 1.9, (-12, 0, 7, 12, 16, 19))], 5.6, "match")


def ui(kind):
    n = secs({"move": 0.09, "accept": 0.32, "back": 0.26}[kind])
    if kind == "move":
        return dsp.blend((1.0, bell(n, 740, "ui", 0.07)), (0.6, thud(n, 330, 210, 0.04, "ui")))
    x = np.zeros(n)
    first, second = (587.3, 880.0) if kind == "accept" else (587.3, 392.0)
    for at, hz in ((0.0, first), (0.07, second)):
        m = n - secs(at)
        dsp.put(x, secs(at), dsp.blend((1.0, bell(m, hz, "ui", 0.28)), (0.6, thud(m, 260, 150, 0.06, "ui"))), 0.8)
    return filt(x, shelf(4000, -3))


def choose():
    """Your turn to drop something: two rising strikes and a held low note."""
    n = secs(0.9)
    x = np.zeros(n)
    for at, s in ((0.0, 0), (0.11, 7), (0.22, 13)):
        m = n - secs(at)
        dsp.put(x, secs(at), dsp.norm(bell(m, note(s), "choose", 0.7)), 0.7)
    x += 0.7 * dsp.norm(horn(n, note(-12), "choose low") * shape(n, 0.3, 0.4))
    return dsp.room(x, 0.7, 0.25, "town", 2400)


def ui_more(kind):
    n = secs({"error": 0.34, "slider": 0.06, "pause": 0.5}[kind])
    if kind == "slider":
        return dsp.blend((1.0, bell(n, 990, "ui", 0.05)), (0.5, thud(n, 420, 280, 0.03, "ui")))
    x = np.zeros(n)
    if kind == "error":
        for at in (0.0, 0.1):
            m = secs(0.2)
            dsp.put(x, secs(at), dsp.blend((1.0, thud(m, 190, 120, 0.1, "no")), (0.6, bell(m, 233, "no", 0.12))), 0.9)
        return x
    for at, hz in ((0.0, 440.0), (0.09, 293.7)):
        m = n - secs(at)
        dsp.put(x, secs(at), dsp.blend((1.0, bell(m, hz, "pause", 0.4)), (0.7, thud(m, 200, 90, 0.12, "pause"))), 0.8)
    return x


def tick():
    """The last seconds of a job: a pawl dropping."""
    n = secs(0.16)
    return dsp.blend((1.0, bell(n, note(12), "tick", 0.08)), (0.8, thud(n, 300, 190, 0.05, "tick")))


def strikes(steps, seconds, name, ring=0.9):
    """Struck rail only, for good news too small for horns."""
    n = secs(seconds)
    x = np.zeros(n)
    for at, s in steps:
        m = n - secs(at)
        dsp.put(x, secs(at), dsp.blend((1.0, bell(m, note(s), name, ring)), (0.4, thud(m, 220, 110, 0.08, name))), 0.8)
    return dsp.room(x, 0.8, 0.25, "town", 2800)


def medal():
    return fanfare([(0.0, 0.1, (0, 7)), (0.16, 0.1, (3, 10)), (0.32, 0.1, (5, 12)), (0.5, 1.1, (0, 7, 12, 16, 19))], 2.8, "medal")


def job_failed():
    return fanfare([(0.0, 0.16, (-12, 0, 3)), (0.27, 0.16, (-14, -2, 1)), (0.54, 0.8, (-17, -5, -4))], 2.4, "failed")


def respawn():
    """Set back on the road: a short winch whirr up and a clunk."""
    n = secs(0.55)
    x = filt(dsp.sweep(n, [(0, 190), (0.3, 620), (1, 640)]) * shape(n, 0.26, 0.05), peak(900, 1, 4))
    whirr = np.sign(dsp.sweep(n, [(0, 38), (0.3, 96), (1, 99)])) * filt(dsp.shaped_noise(n, "winch", -2), bp(1500, 1))
    x = 0.4 * x + 0.6 * dsp.norm(whirr * shape(n, 0.26, 0.05))
    m = n - secs(0.29)
    dsp.put(x, secs(0.29), dsp.blend((1.0, thud(m, 200, 90, 0.16, "set")), (0.6, panel_ring(m, 380, 14, 0.12, "set"))), 1.0)
    return dsp.room(x, 0.4, 0.2, "street", 2600)


def main():
    dsp.save("match/countdown", beep(), -19)
    dsp.save("match/go", go(), -16)
    dsp.save("match/line_alarm", alarm(), -22, True)
    dsp.save("match/overtime_siren", siren(), -17)
    dsp.save("match/knocked_out", knocked_out(), -16)
    dsp.save("match/round_win", round_win(), -16)
    dsp.save("match/match_win", match_win(), -15)
    dsp.save("match/respawn", respawn(), -22)
    dsp.save("ui/move", ui("move"), -27)
    dsp.save("ui/accept", ui("accept"), -23)
    dsp.save("ui/back", ui("back"), -23)
    dsp.save("ui/choose", choose(), -20)
    for kind, lufs in (("error", -23), ("slider", -28), ("pause", -22)):
        dsp.save("ui/" + kind, ui_more(kind), lufs)
    dsp.save("match/tick", tick(), -24)
    dsp.save("match/checkpoint", strikes([(0, 0), (0.08, 7), (0.16, 12)], 1.1, "checkpoint"), -19)
    dsp.save("match/tip", strikes([(0, 7), (0.12, 12)], 0.9, "tip", 0.6), -24)
    dsp.save("match/medal", medal(), -16)
    dsp.save("match/job_failed", job_failed(), -17)


if __name__ == "__main__":
    main()
