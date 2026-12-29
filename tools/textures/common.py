"""Shared helpers for the texture scripts. Everything tiles: noise is made in frequency
space and every distance is measured on a torus. Heights are in metres."""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures")


def rng(seed):
    return np.random.default_rng(seed)


def fbm(shape, seed, beta=2.0, lo=1.0, hi=1e9, stretch=(1.0, 1.0)):
    """Periodic fractal noise, roughly 0..1 around 0.5. lo/hi are cycles per tile;
    stretch > 1 makes features longer along that (y, x) axis."""
    h, w = shape
    g = rng(seed).standard_normal((h, w))
    f = np.fft.rfft2(g)
    m = max(h, w)
    fy = np.fft.fftfreq(h)[:, None] * m * stretch[0]
    fx = np.fft.rfftfreq(w)[None, :] * m * stretch[1]
    r = np.hypot(fy, fx)
    k = np.where(r > 0, 1.0 / np.maximum(r, 1e-6) ** (beta * 0.5 + 0.5), 0)
    k = k * (r >= lo) * np.exp(-((r / hi) ** 2))
    n = np.fft.irfft2(f * k, s=(h, w))
    n = n / (n.std() + 1e-12)
    return np.clip(0.5 + n * 0.18, 0, 1)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)
    if np.ndim(a) == 3 or np.ndim(b) == 3 or np.size(a) == 3:
        t = t[..., None] if t.ndim == 2 else t
    return a * (1 - t) + b * t


def rgb(*v):
    return np.array(v, dtype=np.float64) / 255.0


def solid(shape, colour):
    return np.ones(shape + (3,)) * colour


def warp(shape, seed, amount, lo=2.0, hi=60.0):
    """Pixel offsets for wobbling edges."""
    return ((fbm(shape, seed, 1.6, lo, hi) - 0.5) * amount * 5,
            (fbm(shape, seed + 1, 1.6, lo, hi) - 0.5) * amount * 5)


def cells(shape, count, seed, wob=0.0, k=2):
    """Periodic Worley: returns distances (h, w, k) in tile units and nearest ids."""
    h, w = shape
    p = rng(seed).random((count, 2))
    tree = cKDTree(p, boxsize=1.0)
    y, x = np.mgrid[0:h, 0:w]
    q = np.stack([(y + 0.5) / h, (x + 0.5) / w], -1)
    if wob > 0:
        a, b = warp(shape, seed + 7, wob)
        q = q + np.stack([a, b], -1)
    d, i = tree.query(np.mod(q, 1.0).reshape(-1, 2), k=k, workers=-1)
    return d.reshape(h, w, k), i.reshape(h, w, k)


def normal(height, metres, strength=1.0):
    """OpenGL-style normal map from a height map in metres."""
    h, w = height.shape
    px = metres / w
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * px) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * px) * strength
    n = np.stack([-dx, dy, np.ones_like(dx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def cavity(height, sigmas=(3, 12, 32), scale=140.0):
    """Cheap ambient occlusion: how far below the blurred surroundings a point sits."""
    ao = np.ones_like(height)
    for s in sigmas:
        d = gaussian_filter(height, s, mode="wrap") - height
        ao *= 1.0 / (1.0 + np.clip(d, 0, None) * scale / np.sqrt(s) * 2.0)
    return np.clip(ao, 0, 1)


IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/textures/{file}"

[params]

compress/mode={mode}
compress/high_quality=false
compress/lossy_quality=0.7
compress/normal_map={normal}
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
process/fix_alpha_border={border}
detect_3d/compress_to=0
"""


def write(name, arr, quality=90, is_normal=False, lossless=False, vram=True):
    os.makedirs(OUT, exist_ok=True)
    a = (np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)
    file = name + ".webp"
    path = os.path.join(OUT, file)
    Image.fromarray(a).save(path, quality=quality, method=4, lossless=lossless, exact=True)
    if not os.path.exists(path + ".import"):
        with open(path + ".import", "w") as f:
            f.write(IMPORT.format(
                file=file, mode=2 if vram else 0, normal=1 if is_normal else 2,
                border="true" if a.ndim == 3 and a.shape[2] == 4 else "false"))
    print("%-22s %s %d KB" % (file, a.shape, os.path.getsize(path) // 1024))


def write_set(name, albedo, height, rough, metres, mask=None, ao=None, strength=1.0):
    """albedo + normal + orm (R occlusion, G roughness, B tint mask)."""
    if ao is None:
        ao = cavity(height)
    # A real mask must stay sharp: lossy and block-compressed files smear it into squares.
    sharp = mask is not None
    if mask is None:
        mask = np.ones_like(height)
    if albedo is not None:
        write(name + "_a", albedo, 88)
    write(name + "_n", normal(height, metres, strength), 90, True)
    write(name + "_orm", np.stack([ao, rough, mask], -1), 82, lossless=sharp, vram=not sharp)


def bond(shape, across, rows, seed, joint, jitter=0.1, wob=0.0, offset=0.5):
    """Running bond. Returns distance to the brick edge (in rows), id, local u, local v.
    joint is not removed: compare the distance with it."""
    h, w = shape
    y, x = np.mgrid[0:h, 0:w].astype(np.float64)
    fy = y / h * rows
    fx = x / w * across
    if wob > 0:
        a, b = warp(shape, seed + 91, wob, 8, 220)
        fy, fx = fy + a, fx + b * across / rows
    r = np.floor(fy).astype(int)
    rr = np.mod(r, rows)
    shift = rng(seed).uniform(-jitter, jitter, rows)
    fx = fx + np.where(rr % 2 == 0, 0.0, offset) + shift[rr]
    c = np.floor(fx).astype(int)
    cc = np.mod(c, across)
    lu, lv = fx - c, fy - r
    aspect = (w / across) / (h / rows)
    du = np.minimum(lu, 1 - lu) * aspect
    dv = np.minimum(lv, 1 - lv)
    # Rounded corners.
    k = 0.18
    qx, qy = np.clip(k - du, 0, None), np.clip(k - dv, 0, None)
    d = np.where((qx > 0) & (qy > 0), k - np.hypot(qx, qy), np.minimum(du, dv))
    return d, rr * across + cc, lu, lv
