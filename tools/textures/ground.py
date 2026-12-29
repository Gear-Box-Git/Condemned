"""Asphalt, the long road wear mask, dirt, roof felt and the shared grime noise."""
import numpy as np
from scipy.ndimage import gaussian_filter
from common import cavity, cells, fbm, mix, rgb, rng, solid, step, write, write_set


def asphalt():
    n = 2048
    sh = (n, n)
    metres = 4.0
    d, i = cells(sh, 26000, 101, 0.0006)
    size = rng(102).uniform(0.4, 1.0, 26000)[i[..., 0]]
    gap = d[..., 1] - d[..., 0]
    stone = step(0.0004, 0.0022, gap) * size
    grit = fbm(sh, 103, 0.6, 60)
    lump = fbm(sh, 104, 1.7, 3, 80)
    pit = step(0.62, 0.8, fbm(sh, 105, 1.0, 40, 220))
    height = stone * 0.0022 + (grit - 0.5) * 0.0014 + (lump - 0.5) * 0.004 - pit * 0.0025
    ao = cavity(height, (2, 6), 170)
    tone = rng(106).random(26000)[i[..., 0]]
    col = mix(solid(sh, rgb(92, 91, 90)), solid(sh, rgb(124, 121, 116)), tone * stone)
    col = mix(col, solid(sh, rgb(158, 150, 138)), (tone > 0.94) * stone * 0.6)
    col = mix(col, solid(sh, rgb(70, 69, 70)), pit * 0.5)
    col = col * (1 + (grit - 0.5) * 0.3 + (lump - 0.5) * 0.32)[..., None] * (0.62 + 0.38 * ao)[..., None]
    write_set("asphalt", col, height, 0.9 - stone * 0.12 + (grit - 0.5) * 0.1, metres, ao=ao)


def _walk(mask, r, y, x, a, steps, px, turn, split):
    """One wandering crack; draws its width in pixels."""
    h, w = mask.shape
    width = px
    for k in range(steps):
        a += r.normal(0, turn)
        y += np.sin(a) * 1.5
        x += np.cos(a) * 1.5
        wd = max(width * (1 - k / steps) * r.uniform(0.6, 1.3), 0.55)
        q = int(np.ceil(wd)) + 1
        yy, xx = np.mgrid[int(y) - q:int(y) + q + 1, int(x) - q:int(x) + q + 1]
        hit = np.clip(wd - np.hypot(yy - y, xx - x) + 0.5, 0, 1)
        ok = (xx >= 0) & (xx < w)
        yy, xx, hit = yy[ok] % h, xx[ok], hit[ok]
        mask[yy, xx] = np.maximum(mask[yy, xx], hit)
        if split > 0 and r.random() < split and steps - k > 30:
            _walk(mask, r, y, x, a + r.choice([-1, 1]) * r.uniform(0.5, 1.3), (steps - k) // 2, width * 0.7, turn, split * 0.4)


def road_detail():
    """11.2 m wide by 44.8 m long. R cracks, G tar and patches, B oil and tyre marks,
    A paint left on the lines."""
    h, w = 4096, 1024
    sh = (h, w)
    m = w / 11.2
    r = rng(111)
    crack = np.zeros(sh)
    for _ in range(9):  # across the road
        _walk(crack, r, r.uniform(0, h), r.choice([0, w - 1]), r.choice([0, np.pi]) + r.normal(0, 0.2),
              r.integers(260, 680), r.uniform(1.2, 2.4), 0.16, 0.007)
    for _ in range(10):  # along it, mostly beside the wheel tracks
        _walk(crack, r, r.uniform(0, h), w / 2 + r.choice([-3.9, -1.0, 0.1, 1.2, 4.1]) * m + r.normal(0, 12),
              r.choice([-1, 1]) * np.pi / 2, r.integers(300, 1100), r.uniform(1.0, 2.0), 0.07, 0.004)
    # Alligator patches.
    d, _ = cells((h, w), 5200, 112, 0.004)
    # cells() works in tile units, so squash by the aspect for round cells
    alli = 1 - step(0.0, 0.0011, d[..., 1] - d[..., 0])
    where = step(0.66, 0.74, fbm(sh, 113, 2.2, 3, 60))
    crack = np.maximum(crack, alli * where * 0.85)

    yy, xx = np.mgrid[0:h, 0:w]
    u = (xx + 0.5) / w * 11.2 - 5.6
    v = (yy + 0.5) / h * 44.8
    rag = (fbm(sh, 114, 1.4, 20, 500) - 0.5) * 0.35
    patch = np.zeros(sh)
    for cu, cv, su, sv in [(-3.1, 5.0, 1.5, 1.1), (2.6, 13.5, 1.2, 2.6), (-1.6, 21.0, 0.9, 0.8),
                           (3.9, 27.5, 1.0, 1.6), (-3.7, 33.0, 1.3, 2.3), (0.9, 39.0, 1.7, 0.9)]:
        dv = np.abs(np.mod(v - cv + 22.4, 44.8) - 22.4)
        e = np.minimum(su - np.abs(u - cu), sv - dv) + rag * 0.22
        patch = np.maximum(patch, step(-0.01, 0.02, e) * (0.62 - 0.0 * e))
        patch = np.maximum(patch, step(0.0, 0.03, e) * (1 - step(0.05, 0.1, e)))  # sealed edge
    # A trench right across, and sealed cracks.
    dv = np.abs(np.mod(v - 17.4 + 22.4, 44.8) - 22.4) + rag * 0.12
    patch = np.maximum(patch, (1 - step(0.32, 0.35, dv)) * 0.55)
    patch = np.maximum(patch, step(0.3, 0.34, dv) * (1 - step(0.38, 0.42, dv)))
    seal = np.zeros(sh)
    for _ in range(7):
        _walk(seal, r, r.uniform(0, h), r.uniform(0.1, 0.9) * w, r.uniform(0, 7), r.integers(150, 420),
              r.uniform(3.0, 5.0), 0.12, 0.004)
    patch = np.maximum(patch, step(0.3, 0.7, gaussian_filter(seal, 1.0)))

    oil = np.zeros(sh)
    for _ in range(26):
        cu, cv, s = r.uniform(-4.6, 4.6), r.uniform(0, 44.8), r.uniform(0.15, 0.75)
        dv = np.mod(v - cv + 22.4, 44.8) - 22.4
        q = np.hypot((u - cu) * r.uniform(0.8, 1.4), dv * r.uniform(0.6, 1.0)) / s + rag * 1.6
        oil = np.maximum(oil, (1 - step(0.35, 1.0, q)) * r.uniform(0.35, 0.9))
    skid = np.zeros(sh)
    for _ in range(9):
        cu, cv, ln = r.uniform(-3.8, 2.4), r.uniform(0, 44.8), r.uniform(4, 11)
        bend = r.normal(0, 0.012)
        dv = np.mod(v - cv, 44.8)
        fade = step(0, 0.15, dv / ln) * (1 - step(0.7, 1.0, dv / ln)) * (dv < ln)
        for off in (0.0, 1.45):
            cen = cu + off + bend * dv * dv * 0.35
            skid = np.maximum(skid, (1 - step(0.07, 0.13, np.abs(u - cen) + rag * 0.06)) * fade * r.uniform(0.35, 0.75))
    oil = np.maximum(oil, skid * (0.7 + 0.6 * (fbm(sh, 115, 0.8, 100) - 0.5)))

    worn = fbm(sh, 116, 1.5, 8, 700) * 0.62 + fbm(sh, 117, 0.6, 200) * 0.38
    paint = step(0.39, 0.55, worn) * (1 - 0.9 * np.clip(crack, 0, 1))
    write("road_detail", np.stack([np.clip(crack, 0, 1), patch, np.clip(oil, 0, 1), paint], -1), 85)


def dirt():
    n = 2048
    sh = (n, n)
    metres = 5.0
    grit = fbm(sh, 121, 0.6, 50)
    lump = fbm(sh, 122, 1.9, 2, 90)
    clod = fbm(sh, 123, 1.1, 14, 200)
    d, i = cells(sh, 5200, 124, 0.002)
    big = rng(125).random(5200)[i[..., 0]]
    rad = 0.0007 + 0.0042 * np.clip((big - 0.55) / 0.45, 0, 1) ** 2.4
    peb = np.sqrt(np.clip(1 - (d[..., 0] / rad) ** 2, 0, 1)) * (big > 0.55)
    height = peb * rad * metres * 0.75 + (grit - 0.5) * 0.006 + (lump - 0.5) * 0.05 + (clod - 0.5) * 0.02
    ao = cavity(height, (3, 9, 30), 60)
    tone = rng(126).random(5200)[i[..., 0]]
    col = mix(solid(sh, rgb(150, 130, 104)), solid(sh, rgb(182, 162, 132)), clod)
    col = mix(col, solid(sh, rgb(126, 108, 88)), step(0.5, 0.75, lump) * 0.5)
    stone = mix(solid(sh, rgb(140, 134, 126)), solid(sh, rgb(192, 182, 166)), tone)
    stone = mix(stone, solid(sh, rgb(160, 96, 76)), (tone > 0.86) * 0.8)
    col = mix(col, stone, step(0.0, 0.35, peb))
    col = col * (1 + (grit - 0.5) * 0.5)[..., None] * (0.6 + 0.4 * ao)[..., None]
    write_set("dirt", col, height, 0.95 + (grit - 0.5) * 0.1 - peb * 0.12, metres, ao=ao)


def roof_felt():
    n = 1024
    sh = (n, n)
    metres = 4.0
    y, x = np.mgrid[0:n, 0:n] / n
    grit = fbm(sh, 131, 0.4, 60)
    lump = fbm(sh, 132, 1.8, 2, 60)
    wob = (fbm(sh, 133, 1.6, 3, 60) - 0.5) * 0.02
    f = np.mod((x + wob) * 4, 1)  # 1 m strips with a lapped, tarred seam
    lap = step(0.0, 0.03, f) * (1 - step(0.09, 0.12, f))
    strip = np.floor(np.mod((x + wob) * 4, 4)).astype(int)
    height = lap * 0.006 + (grit - 0.5) * 0.002 + (lump - 0.5) * 0.02
    col = mix(solid(sh, rgb(84, 81, 80)), solid(sh, rgb(108, 104, 100)), lump)
    col = col * (np.array([0.95, 1.05, 1.0, 0.9])[strip] * (1 + (grit - 0.5) * 0.5))[..., None]
    col = mix(col, solid(sh, rgb(52, 50, 51)), lap * 0.6)
    pond = step(0.58, 0.66, lump) * (1 - step(0.68, 0.74, lump))
    col = mix(col, solid(sh, rgb(148, 140, 126)), pond * 0.35)
    write_set("roof_felt", col, height, 0.9 - lap * 0.15 + (grit - 0.5) * 0.1, metres)


def grime():
    """R broad blotches, G vertical runs, B fine break-up, A mid-size clouds."""
    sh = (1024, 1024)
    a = fbm(sh, 141, 2.4, 1, 24)
    b = fbm(sh, 142, 1.3, 5, 300, (14.0, 1.0))
    c = fbm(sh, 143, 1.0, 16)
    d = fbm(sh, 144, 1.9, 3, 200)
    write("grime", np.stack([a, b, c, d], -1), lossless=True)


def chimney_cracks():
    """Wraps once round and once up the shaft. R: how early a crack opens (1 = first)."""
    h, w = 2048, 1024
    r = rng(151)
    early, late = np.zeros((h, w)), np.zeros((h, w))
    for y, x in [(1700, 260), (1500, 620), (1050, 420)]:
        for up in (-1, 1):
            _walk(early, r, y, x, up * np.pi / 2, 330, 3.2, 0.2, 0.012)
    for _ in range(12):
        _walk(late, r, r.uniform(500, 1950), r.uniform(80, 940), r.uniform(0, 7), 380, 3.6, 0.2, 0.014)
    # Snap to courses: brickwork cracks in steps.
    early = gaussian_filter(early, 0.6)
    late = gaussian_filter(late, 0.6)
    halo = np.clip(gaussian_filter(np.maximum(early, late), 7) * 3, 0, 1)
    write("chimney_cracks", np.stack([np.clip(early, 0, 1), np.clip(late, 0, 1), halo], -1), 88)


def road_burst():
    """Decal, 11 m square: cracks running out of a burst main. A is where it shows."""
    n = 1024
    r = rng(161)
    crack = np.zeros((n, n))
    pad = np.zeros((n, n))
    for k in range(17):
        a = k / 17 * 2 * np.pi + r.normal(0, 0.12)
        _walk(pad, r, n / 2 + np.sin(a) * 20, n / 2 + np.cos(a) * 20, a, r.integers(150, 290), r.uniform(2.6, 5.0), 0.13, 0.012)
    for rad in (95, 175, 250):  # broken rings
        a = r.uniform(0, 6)
        for _ in range(4):
            _walk(pad, r, n / 2 + np.sin(a) * rad, n / 2 + np.cos(a) * rad, a + np.pi / 2, int(rad * 0.75), 2.6, 0.05, 0.01)
            a += r.uniform(1.2, 1.9)
    crack = gaussian_filter(pad, 0.7)
    y, x = np.mgrid[0:n, 0:n] - n / 2
    d = np.hypot(x, y) / (n / 2)
    soot = np.clip(gaussian_filter(crack, 10) * 1.5, 0, 0.5) * step(1.0, 0.5, d)
    a = np.clip(np.maximum(crack * 1.2, soot), 0, 1) * step(1.0, 0.85, d)
    col = mix(solid((n, n), rgb(62, 56, 50)), solid((n, n), rgb(12, 10, 9)), np.clip(crack * 1.4, 0, 1))
    write("road_burst", np.concatenate([col, a[..., None]], -1), 90)


if __name__ == "__main__":
    asphalt(); road_detail(); dirt(); roof_felt(); grime(); chimney_cracks(); road_burst()
