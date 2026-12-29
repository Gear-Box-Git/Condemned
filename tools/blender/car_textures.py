"""Small tileable maps for the car shaders, all from filtered noise."""
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter


def noise(n, power, seed, lo=1, hi=1e9, stretch=(1, 1)):
    """Tileable noise whose strength falls with frequency, spread evenly over 0..1."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((n, n)))
    y, x = np.meshgrid(np.fft.fftfreq(n) * n * stretch[0], np.fft.fftfreq(n) * n * stretch[1], indexing="ij")
    k = np.hypot(x, y)
    k[0, 0] = 1e9
    f *= k**-power * (k >= lo) * (k <= hi)
    return even(np.fft.ifft2(f).real)


def even(a):
    out = np.empty(a.size)
    out[np.argsort(a, axis=None)] = np.linspace(0, 1, a.size)
    return out.reshape(a.shape)


def scratches(n, count, seed):
    """Fine lines that wrap round the edges."""
    rng = np.random.default_rng(seed)
    im = Image.new("L", (n * 2, n * 2))
    d = ImageDraw.Draw(im)
    for _ in range(count):
        x, y, a = rng.uniform(0, n * 2), rng.uniform(0, n * 2), rng.normal(0, 0.5) + (rng.random() < 0.25) * 1.5
        k, v = rng.exponential(n * 0.12), int(rng.uniform(60, 255))
        bend = rng.normal(0, 0.08)
        pts = [(x + np.cos(a + bend * t) * k * t, y + np.sin(a + bend * t) * k * t) for t in np.linspace(0, 1, 5)]
        d.line(pts, fill=v, width=int(rng.random() < 0.12) * 2 + 2)
    a = np.asarray(im, float)
    a = np.maximum.reduce([a[:n, :n], a[n:, :n], a[:n, n:], a[n:, n:]])
    return gaussian_filter(a, 0.8, mode="wrap") / 255


def normal_map(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    v = np.stack([-dx, dy, np.ones_like(h)], 2)
    return v / np.linalg.norm(v, axis=2, keepdims=True) * 0.5 + 0.5


def save(a, path):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path, quality=92, method=6)
    print(os.path.basename(path), os.path.getsize(path) // 1024, "kB")


def build(out):
    n = 1024
    # red: flake shapes, rough-edged patches with specks round them. green: scratches. blue: soft grime
    flakes = even(noise(n, 1.35, 1, 3) + 0.55 * noise(n, 0.7, 2, 24) + 0.35 * np.abs(noise(n, 1.0, 3, 10) - 0.5))
    grime = even(noise(n, 1.6, 4, 2) + 0.35 * noise(n, 0.9, 5, 20))
    save(np.stack([flakes, scratches(n, 900, 6), grime], 2), os.path.join(out, "grunge.webp"))
    # beaten, pitted sheet
    m = 512
    h = noise(m, 1.8, 7, 3) * 1.0 + 0.10 * noise(m, 0.8, 8, 30)
    pits = np.clip(noise(m, 1.0, 9, 16) - 0.93, 0, 1) / 0.07
    save(normal_map(gaussian_filter(h, 0.7, mode="wrap") - 0.10 * gaussian_filter(pits, 0.8, mode="wrap"), 7.0), os.path.join(out, "sheet_normal.webp"))
    # weathered timber: grain runs along v
    g = noise(m, 1.1, 10, 2, stretch=(9, 1))
    fine = noise(m, 0.5, 11, 20, stretch=(26, 1))
    x = np.linspace(0, 1, m, endpoint=False)[None]
    y = np.linspace(0, 1, m, endpoint=False)[:, None]
    rings = 0.5 + 0.5 * np.sin(2 * np.pi * (x * 7 + 0.6 * np.sin(2 * np.pi * y) * 0.4 + g * 1.6))
    v = 0.45 * g + 0.25 * fine + 0.3 * rings
    crack = np.clip(noise(m, 0.9, 12, 6, stretch=(22, 1)) - 0.95, 0, 1) / 0.05
    v = np.clip(v * 0.8 + 0.15 - crack * 0.6, 0, 1)
    c = np.array([0.20, 0.13, 0.08]) + v[..., None] * (np.array([0.62, 0.47, 0.32]) - np.array([0.20, 0.13, 0.08]))
    save(c, os.path.join(out, "timber.webp"))
