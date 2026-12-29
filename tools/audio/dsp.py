"""Shared building blocks: noise, filters, grains, loudness, saving.

Filters are analogue curves applied through an FFT. With loop=True the signal is treated
as a circle, so a filtered loop has no seam at all. One-shots are padded instead.
"""
import fcntl
import json
import os
import subprocess
import zlib

import numpy as np
from scipy.signal import sosfilt

SR = 44100
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "audio")


def rng(name):
    """A generator seeded from a name, so every run makes the same files."""
    return np.random.default_rng(zlib.crc32(str(name).encode()))


def secs(s):
    return int(round(s * SR))


def taxis(n):
    return np.arange(n) / SR


# Filters: each returns a function of frequency giving a complex gain.


def lp(fc, order=2):
    def h(f):
        out = np.ones(len(f), complex)
        s = 1j * f / fc
        for k in range(order // 2):
            q = 2 * np.sin(np.pi * (2 * k + 1) / (2 * order))
            out /= s * s + q * s + 1
        return out / (s + 1) if order % 2 else out
    return h


def hp(fc, order=2):
    def h(f):
        s = fc / (1j * np.maximum(f, 1e-6))
        out = np.ones(len(f), complex)
        for k in range(order // 2):
            q = 2 * np.sin(np.pi * (2 * k + 1) / (2 * order))
            out /= s * s + q * s + 1
        out = out / (s + 1) if order % 2 else out
        out[f <= 0] = 0
        return out
    return h


def bp(fc, q=1.0):
    def h(f):
        s = 1j * f / fc
        return (s / q) / (s * s + s / q + 1)
    return h


def peak(fc, q, db):
    a = 10 ** (db / 40)

    def h(f):
        s = 1j * f / fc
        return (s * s + s * a / q + 1) / (s * s + s / (a * q) + 1)
    return h


def shelf(fc, db):
    """High shelf: 0 dB below fc, `db` above."""
    g = 10 ** (db / 20)

    def h(f):
        s = 1j * f / fc
        return (1 + g * s) / (1 + s)
    return h


def pipe(seconds, reflect, damp):
    """Open-ended pipe: the wave returns upside down and duller after `seconds`."""
    low = lp(damp, 1)

    def h(f):
        return 1 / (1 + reflect * low(f) * np.exp(-2j * np.pi * f * seconds))
    return h


def filt(x, *curves, loop=False, pad=0.6):
    n = len(x)
    m = n if loop else n + secs(pad)
    size = m if loop else int(2 ** np.ceil(np.log2(m)))
    f = np.fft.rfftfreq(size, 1 / SR)
    spec = np.fft.rfft(x, size)
    for c in curves:
        spec *= c(f)
    return np.fft.irfft(spec, size)[:n]


def shaped_noise(n, name, tilt=0.0, low=20.0):
    """Noise with `tilt` dB per octave. The FFT makes it periodic, so it loops."""
    f = np.fft.rfftfreq(n, 1 / SR)
    r = rng(name)
    mag = np.where(f < low, 0, (np.maximum(f, low) / 1000.0) ** (tilt / 6.02))
    x = np.fft.irfft(mag * np.exp(2j * np.pi * r.random(len(f))), n)
    return x / np.std(x)


def wander(n, name, rate=3.0):
    """Slow periodic random curve, about -1 to 1."""
    f = np.fft.rfftfreq(n, 1 / SR)
    r = rng(name)
    x = np.fft.irfft(np.exp(-(f / rate) ** 2) * (f > 0) * np.exp(2j * np.pi * r.random(len(f))), n)
    return x / (np.max(np.abs(x)) + 1e-12)


def env(n, points, curve=1.0):
    """Straight lines between (second, level) points, raised to `curve`."""
    p = np.array(points, float)
    return np.interp(taxis(n), p[:, 0], p[:, 1]) ** curve


def decay(n, t60, attack=0.0):
    t = taxis(n)
    e = 10 ** (-3 * t / t60)
    if attack > 0:
        e *= np.minimum(t / attack, 1.0)
    return e


def sat(x, drive=1.0, bias=0.0):
    """Soft clip, unity for small signals at drive 1. `bias` adds even harmonics."""
    return (np.tanh(x * drive + bias) - np.tanh(bias)) / max(drive ** 0.5, 1e-6)


def norm(x, level=1.0):
    return x * (level / (np.max(np.abs(x)) + 1e-12))


def blend(*parts):
    """Mix (gain, sound) pairs by energy, so a short crack and a long thud weigh the same."""
    return norm(sum(g * x / np.sqrt(np.sum(x ** 2) + 1e-12) for g, x in parts))


def put(into, at, x, gain=1.0, loop=False):
    """Mix x into a longer buffer at sample `at`."""
    if loop:
        idx = (at + np.arange(len(x))) % len(into)
        np.add.at(into, idx, x * gain)
        return
    a = max(at, 0)
    b = min(at + len(x), len(into))
    if b > a:
        into[a:b] += x[a - at:b - at] * gain


def sweep(n, freqs, name=None):
    """Sine following (second, hertz) points."""
    p = np.array(freqs, float)
    f = np.exp(np.interp(taxis(n), p[:, 0], np.log(p[:, 1])))
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def modes(n, freqs, t60s, gains, name):
    """Struck object: a sum of decaying partials with random phase."""
    r = rng(name)
    t = taxis(n)
    x = np.zeros(n)
    for f, d, g in zip(freqs, t60s, gains):
        m = min(n, secs(d * 1.3) + 1)
        x[:m] += g * np.sin(2 * np.pi * f * t[:m] + r.random() * 6.283) * 10 ** (-3 * t[:m] / d)
    return x


def grains(n, times, amps, freqs, t60s, name, loop=False, noise=0.6):
    """Many tiny knocks: stones, bricks, shards. Each has two partials and a noisy edge."""
    r = rng(name)
    out = np.zeros(n)
    for when, a, f, d in zip(times, amps, freqs, t60s):
        m = max(secs(d), 24)
        t = taxis(m)
        e = 10 ** (-3 * t / d)
        x = np.sin(2 * np.pi * f * t + r.random() * 6.283) * e
        x += 0.6 * np.sin(2 * np.pi * f * r.uniform(1.5, 2.6) * t) * e * e
        k = min(m, 220)
        x[:k] += noise * r.standard_normal(k) * np.linspace(1, 0, k) ** 2
        x[:12] *= np.linspace(0, 1, 12)
        put(out, secs(when), x, a, loop)
    return out


def room(x, seconds, wet, name, dark=2500.0, pre=0.02, loop=False):
    """Outdoor space: a few slaps off walls, then a dark diffuse tail."""
    r = rng(name)
    n = secs(seconds)
    ir = r.standard_normal(n) * decay(n, seconds)
    ir = filt(ir, lp(dark, 2), hp(120, 1))
    ir = np.concatenate([np.zeros(secs(pre)), ir])
    ir *= 0.35 / np.sqrt(np.sum(ir ** 2))
    for k in range(5):
        at = secs(pre + r.uniform(0.0, 0.11))
        ir[at] += r.uniform(-1, 1) * 0.35 / (1 + k)
    size = len(x) if loop else int(2 ** np.ceil(np.log2(len(x) + len(ir))))
    if loop and len(ir) > size:
        ir = ir[:size]
    y = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:len(x)]
    return x + wet * y


def fade(x, start=0.001, end=0.02):
    a, b = secs(start), secs(end)
    x = x.copy()
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return x


def oversampled(x, shape, factor=4):
    """Run a distortion at a higher rate, on a circle, so it does not alias."""
    n = len(x)
    up = np.fft.irfft(np.fft.rfft(x), n * factor) * factor
    return np.fft.irfft(np.fft.rfft(shape(up))[: n // 2 + 1], n) / factor


# Loudness, ITU-R BS.1770


def _k_weight(x):
    # Same two filters as the standard, at 44.1 kHz.
    def high_shelf():
        f0, g, q = 1681.9744509555319, 3.99984385397, 0.7071752369554193
        k = np.tan(np.pi * f0 / SR)
        vh, vb = 10 ** (g / 20), (10 ** (g / 20)) ** 0.499666774155
        a0 = 1 + k / q + k * k
        return [(vh + vb * k / q + k * k) / a0, 2 * (k * k - vh) / a0, (vh - vb * k / q + k * k) / a0,
                1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]

    def high_pass():
        f0, q = 38.13547087613982, 0.5003270373253953
        k = np.tan(np.pi * f0 / SR)
        a0 = 1 + k / q + k * k
        return [1, -2, 1, 1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
    return sosfilt(np.array([high_shelf(), high_pass()]), x, axis=0)


def loudness(x, window=0.4):
    """(integrated, loudest 0.4 s) in LUFS."""
    x = np.atleast_2d(x.T).T
    pad = secs(window)
    y = _k_weight(np.concatenate([np.zeros((pad, x.shape[1])), x, np.zeros((pad, x.shape[1]))]))
    c = np.cumsum(np.sum(y ** 2, axis=1))
    hop = secs(window / 4)
    e = (c[pad::hop] - c[:-pad:hop]) / pad
    lu = -0.691 + 10 * np.log10(e + 1e-12)
    gate = e[lu > -70]
    if len(gate) == 0:
        return -99.0, -99.0
    rel = -0.691 + 10 * np.log10(np.mean(gate)) - 10
    integrated = -0.691 + 10 * np.log10(np.mean(e[lu > max(rel, -70)]))
    return integrated, float(np.max(lu))


def true_peak(x):
    n = len(x)
    size = int(2 ** np.ceil(np.log2(n + 512)))
    return float(np.max(np.abs(np.fft.irfft(np.fft.rfft(x, size, axis=0), size * 4, axis=0)))) * 4


def soft_limit(x, ceiling):
    """Look-ahead gain dip where peaks pass the ceiling; circular, so loops stay loops."""
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    mag = np.abs(x) if x.ndim == 1 else np.max(np.abs(x), axis=1)
    gain = np.minimum(1.0, ceiling / np.maximum(mag, 1e-9))
    w = secs(0.003)
    gain = uniform_filter1d(minimum_filter1d(gain, w, mode="wrap"), w, mode="wrap")
    return x * (gain if x.ndim == 1 else gain[:, None])


def note_level(name, lufs, loop):
    """Remember what each file was meant to be, for check.py."""
    path = os.path.join(os.path.dirname(__file__), "levels.json")
    # Makers run side by side, so one at a time here.
    with open(path, "a+") as f:
        fcntl.flock(f, fcntl.LOCK_EX)
        f.seek(0)
        table = json.loads(f.read() or "{}")
        table[name] = {"loop": loop, "lufs": round(float(lufs), 1)}
        f.truncate(0)
        json.dump(table, f, indent=1, sort_keys=True)
        f.write("\n")


def save(name, x, lufs, loop=False, quality=5, ceiling=-1.5, calm_for=900):
    """Level to `lufs` (whole file for loops, loudest 0.4 s for one-shots) and encode."""
    x = np.asarray(x, float)
    assert np.all(np.isfinite(x)), name
    x = x - np.mean(x, axis=0)
    if not loop:
        x = filt(x, hp(22, 2)) if x.ndim == 1 else np.stack([filt(c, hp(22, 2)) for c in x.T], 1)
        tail = min(0.05, len(x) / SR * 0.2)
        x = fade(x, 0.0005, tail) if x.ndim == 1 else np.stack([fade(c, 0.0005, tail) for c in x.T], 1)
    top = 10 ** (ceiling / 20)
    inner = top
    for _ in range(6):
        got = loudness(np.tile(x, 2) if loop and x.ndim == 1 else x)[0 if loop else 1]
        x = soft_limit(x * 10 ** ((lufs - got) / 20), inner)
        # Peaks between samples count too: aim lower until they fit.
        inner *= min(1.0, top / true_peak(x))
    peak_now = true_peak(x)
    if peak_now > top:
        x *= top / peak_now
    if loop:
        # Put the seam at the quietest moment, so no knock or tone starts right on it.
        power = x ** 2 if x.ndim == 1 else np.sum(x ** 2, axis=1)
        calm = np.convolve(np.concatenate([power, power[:calm_for]]), np.ones(calm_for), "valid")[: len(x)]
        x = np.roll(x, -int(np.argmin(calm)) - calm_for // 2, axis=0)
    write(name, x, loop, quality)
    note_level(name, lufs, loop)
    return x


def write(name, x, loop, quality=5):
    path = os.path.join(OUT, name + ".ogg")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    channels = 1 if x.ndim == 1 else x.shape[1]
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(channels), "-i", "-",
         "-c:a", "libvorbis", "-q:a", str(quality), "-map_metadata", "-1",
         "-fflags", "+bitexact", "-flags:a", "+bitexact", path],
        input=x.astype("<f4").tobytes(), check=True)
    _mark_import(path, loop)
    print("%-32s %6.2f s %6.1f KB" % (name, len(x) / SR, os.path.getsize(path) / 1024), flush=True)


def _mark_import(path, loop):
    """Godot keeps the loop flag in the .import file; set it without touching the rest."""
    note = path + ".import"
    flag = "loop=%s" % ("true" if loop else "false")
    if os.path.exists(note):
        with open(note) as f:
            text = f.read()
        text = text.replace("loop=true\n", flag + "\n").replace("loop=false\n", flag + "\n")
    else:
        text = '[remap]\n\nimporter="oggvorbisstr"\ntype="AudioStreamOggVorbis"\n\n[params]\n\n%s\n' % flag
    with open(note, "w") as f:
        f.write(text)


def read(path):
    """Decode any file with ffmpeg to floats, shape (n, channels)."""
    info = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "stream=channels", "-of", "csv=p=0", path],
        capture_output=True, text=True, check=True)
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").reshape(-1, int(info.stdout.strip()))
