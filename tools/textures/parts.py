"""Metal, wood, cloth, glass, bark and leaves."""
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter
from common import cavity, cells, fbm, mix, rgb, rng, solid, step, write, write_set


def _rust(sh, seed):
    a, b, c = fbm(sh, seed, 1.5, 4, 200), fbm(sh, seed + 1, 0.8, 30), fbm(sh, seed + 2, 1.8, 3, 60)
    col = mix(solid(sh, rgb(112, 62, 40)), solid(sh, rgb(164, 98, 58)), step(0.3, 0.7, a))
    col = mix(col, solid(sh, rgb(72, 50, 44)), step(0.52, 0.72, c) * 0.75)
    col = col * (1 + (b - 0.5) * 0.6)[..., None]
    return col, (a - 0.5) * 0.0025 + (b - 0.5) * 0.0018


def rust_metal():
    sh = (1024, 1024)
    col, height = _rust(sh, 201)
    write_set("rust_metal", col, height, 0.86 + (fbm(sh, 204, 1, 20) - 0.5) * 0.25, 2.0)


def painted_metal():
    """White paint so the shader can tint it; B is where paint is left."""
    sh = (1024, 1024)
    rust, rh = _rust(sh, 211)
    chips = fbm(sh, 214, 1.3, 6, 220) * 0.7 + fbm(sh, 215, 1.9, 2, 30) * 0.3
    paint = step(0.265, 0.285, chips)
    run = 0.6 * step(0.5, 0.9, fbm(sh, 216, 1.3, 5, 220, (7.0, 1.0)))
    fade = fbm(sh, 217, 1.8, 2, 90)
    grit = fbm(sh, 218, 0.8, 40)
    white = 0.9 + (fade - 0.5) * 0.24 + (grit - 0.5) * 0.09 - run * 0.14
    edge = paint * (1 - step(0.285, 0.31, chips))
    white = white - edge * 0.16
    col = mix(rust, np.repeat(white[..., None], 3, 2) * np.array([1, 0.985, 0.96]), paint)
    height = mix(rh, 0.0007 + (fade - 0.5) * 0.0012, paint)
    rough = mix(0.9, 0.5 + (fade - 0.5) * 0.3 + run * 0.12, paint)
    write_set("painted_metal", col, height, rough, 2.0, mask=paint)


def wood_boards():
    """Boards run along u, 0.14 m wide."""
    n = 1024
    sh = (n, n)
    metres = 1.96
    y, _x = np.mgrid[0:n, 0:n] / n
    r = rng(221)
    f = y * 14
    b = np.floor(f).astype(int) % 14
    lv = f - np.floor(f)
    wob = (fbm(sh, 222, 1.6, 3, 40) - 0.5) * 0.35
    grain = fbm(sh, 223, 1.1, 10, 500, (1.0, 9.0))
    fine = fbm(sh, 224, 0.5, 60, 1e9, (1.0, 12.0))
    ring = 0.5 + 0.5 * np.sin((lv + wob) * (18 + r.uniform(-6, 8, 14)[b]) + r.uniform(0, 6, 14)[b])
    gap = step(0.0, 0.05, np.minimum(lv, 1 - lv))
    split = step(0.70, 0.76, grain)
    height = gap * 0.006 + (ring - 0.5) * 0.0012 + (fine - 0.5) * 0.0018 - split * 0.003
    a, c = solid(sh, rgb(142, 116, 88)), solid(sh, rgb(172, 146, 114))
    col = mix(a, c, ring * 0.6 + (grain - 0.5))
    col = mix(col, solid(sh, rgb(150, 146, 138)), r.uniform(0, 0.75, 14)[b])
    col = col * (r.uniform(0.78, 1.1, 14)[b] * (1 + (fine - 0.5) * 0.7 - split * 0.45) * (0.35 + 0.65 * gap))[..., None]
    write_set("wood_boards", col, height, 0.86 + (fine - 0.5) * 0.2, metres)


def cloth():
    sh = (1024, 1024)
    y, x = np.mgrid[0:1024, 0:1024] / 1024
    weave = 0.5 + 0.25 * (np.sin(x * 2 * np.pi * 220) + np.sin(y * 2 * np.pi * 220))
    fold = fbm(sh, 231, 2.0, 2, 30)
    stain = fbm(sh, 232, 1.8, 3, 120, (5.0, 1.0))
    v = 0.9 + (weave - 0.5) * 0.05 + (fold - 0.5) * 0.2 - step(0.5, 0.95, stain) * 0.14
    col = np.repeat(v[..., None], 3, 2) * np.array([1.0, 0.98, 0.95])
    write_set("cloth", col, (fold - 0.5) * 0.03 + weave * 0.0002, 0.9 + (stain - 0.5) * 0.1, 2.0)


def glass():
    """Dusty panes: G roughness is the dirt."""
    sh = (512, 512)
    dust = fbm(sh, 241, 2.2, 2, 90)
    run = fbm(sh, 242, 1.2, 6, 200, (8.0, 1.0))
    grime = np.clip(step(0.2, 0.95, dust) * 0.45 + step(0.4, 1.0, run) * 0.3, 0, 1)
    col = mix(solid(sh, rgb(38, 42, 46)), solid(sh, rgb(112, 106, 96)), grime * 0.55)
    write_set("glass_dark", col, (fbm(sh, 243, 2.4, 1, 10) - 0.5) * 0.02, 0.12 + grime * 0.6, 2.0,
              ao=np.ones(sh))


def bark():
    sh = (512, 512)
    ridge = fbm(sh, 251, 1.1, 6, 120, (4.0, 1.0))
    fine = fbm(sh, 252, 0.7, 40)
    d, _ = cells(sh, 90, 253, 0.02)
    plate = step(0.0, 0.03, d[..., 1] - d[..., 0])
    height = (ridge - 0.5) * 0.02 + plate * 0.008 + (fine - 0.5) * 0.004
    col = mix(solid(sh, rgb(82, 68, 56)), solid(sh, rgb(138, 120, 100)), ridge * 0.7 + plate * 0.3)
    col = col * (1 + (fine - 0.5) * 0.6)[..., None] * (0.5 + 0.5 * cavity(height, (3, 10), 60))[..., None]
    write_set("bark", col, height, 0.93 + (fine - 0.5) * 0.1, 1.0)


def _leaf(draw, r, x, y, a, s, z, ident):
    """A pointed oval leaf with a bent tip, drawn as a polygon carrying an id."""
    pts = []
    for t in np.linspace(0, 1, 9):
        pts.append((t, np.sin(np.pi * t ** 0.8) * 0.27))
    for t in np.linspace(1, 0, 9):
        pts.append((t, -np.sin(np.pi * t ** 0.8) * 0.27))
    bend = r.normal(0, 0.25)
    out = []
    for t, w in pts:
        b = a + bend * t
        out.append((x + (np.cos(b) * t - np.sin(b) * w) * s, y + (np.sin(b) * t + np.cos(b) * w) * s))
    draw.polygon(out, fill=int(ident))
    return z


def foliage():
    """Four leafy sprays in a 2 x 2 atlas, alpha cut out."""
    q = 1024
    r = rng(261)
    albedo = np.zeros((q * 2, q * 2, 4))
    nrm = np.zeros((q * 2, q * 2, 3))
    rough = np.ones((q * 2, q * 2))
    for quad in range(4):
        img = Image.new("I", (q, q), 0)
        d = ImageDraw.Draw(img)
        ident = 1
        info = {}
        twigs = []
        root = np.array([q * 0.5, q * 0.97])
        for k in range(15):
            t = k / 14
            a = -np.pi / 2 + (t - 0.5) * 2.5 + r.normal(0, 0.1)
            twigs.append((root.copy(), a, q * r.uniform(0.35, 0.9) * (1 - abs(t - 0.5) * 0.4)))
        for start, a, ln in twigs:
            p = start.copy()
            for k in range(26):
                a += r.normal(0, 0.07)
                p2 = p + np.array([np.cos(a), np.sin(a)]) * ln / 26
                d.line([tuple(p), tuple(p2)], fill=1000000, width=max(2, int(7 * (1 - k / 26))))
                p = p2
                if k > 2:
                    for side in (-1, 1):
                        if r.random() < 0.86:
                            s = r.uniform(58, 100)
                            _leaf(d, r, p[0], p[1], a + side * r.uniform(0.4, 1.25), s, 0, ident)
                            info[ident] = (r.random(), r.normal(0, 0.35), r.normal(0, 0.35))
                            ident += 1
        ids = np.array(img)
        alpha = ids > 0
        # Keep a clear rim so mip levels do not bleed between the quarters.
        rim = 8
        alpha[:rim] = alpha[-rim:] = False
        alpha[:, :rim] = alpha[:, -rim:] = False
        table = np.zeros((ident + 1, 3))
        for k, v in info.items():
            table[k] = v
        leaf = np.where(ids < 1000000, ids, 0)
        tone, nx, ny = [table[leaf][..., c] for c in range(3)]
        edge = np.zeros((q, q), bool)
        edge[:, 1:] |= ids[:, 1:] != ids[:, :-1]
        edge[1:] |= ids[1:] != ids[:-1]
        inside = distance_transform_edt(~edge)
        col = mix(solid((q, q), rgb(84, 98, 48)), solid((q, q), rgb(142, 146, 76)), tone)
        col = mix(col, solid((q, q), rgb(166, 140, 74)), (tone > 0.93) * 0.8)
        col = col * (0.72 + 0.34 * np.clip(inside / 12, 0, 1))[..., None]
        col = mix(col, solid((q, q), rgb(96, 78, 58)), (ids == 1000000) * 1.0)
        # Bleed colour outward past the cut.
        idx = distance_transform_edt(~alpha, return_distances=False, return_indices=True)
        col = col[idx[0], idx[1]]
        oy, ox = (quad // 2) * q, (quad % 2) * q
        albedo[oy:oy + q, ox:ox + q, :3] = col
        albedo[oy:oy + q, ox:ox + q, 3] = alpha
        n = np.stack([nx, ny, np.ones_like(nx)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        nrm[oy:oy + q, ox:ox + q] = (n * 0.5 + 0.5)[idx[0], idx[1]]
        rough[oy:oy + q, ox:ox + q] = 0.62 + tone[idx[0], idx[1]] * 0.2
    small = [np.array(Image.fromarray((np.clip(albedo[..., c], 0, 1) * 255).astype(np.uint8)).resize((q, q), Image.BOX)) / 255.0
             for c in range(4)]
    write("foliage_a", np.stack(small, -1), 90)
    write("foliage_n", gaussian_filter(nrm, (1, 1, 0))[::2, ::2], 88, True)
    write("foliage_orm", np.stack([np.ones((q, q)), rough[::2, ::2], np.ones((q, q))], -1), 80)


if __name__ == "__main__":
    rust_metal(); painted_metal(); wood_boards(); cloth(); glass(); bark(); foliage()
