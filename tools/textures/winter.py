"""Snow, ice and snow-laden spruce for Whiteout."""
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter
from common import cavity, cells, fbm, mix, normal, rgb, rng, solid, step, write


def snow():
    """Wind-packed snow, 4 m. Data map: R hollows, G crumbs, B crystals that glint."""
    sh = (1024, 1024)
    soft = fbm(sh, 301, 2.2, 2, 40)
    lump = fbm(sh, 302, 1.6, 10, 90)
    fine = fbm(sh, 303, 0.9, 60)
    d, _ = cells(sh, 900, 304, 0.03)
    crumb = step(0.55, 0.75, fbm(sh, 305, 1.4, 6, 60)) * np.clip(1 - d[..., 0] / 0.013, 0, 1) ** 0.6
    height = (soft - 0.5) * 0.16 + (lump - 0.5) * 0.07 + (fine - 0.5) * 0.012 + crumb * 0.022
    glint = rng(306).random(sh)
    glint = np.clip((glint - 0.985) / 0.015, 0, 1)
    write("snow_n", normal(height, 4.0), 90, True)
    write("snow_d", np.stack([cavity(height, (3, 12, 32), 30), crumb, glint], -1), 86)


def ice():
    """Pond ice, 8 m. R white fracture veins, G frost and trapped air, B hairlines."""
    sh = (1024, 1024)
    d, _ = cells(sh, 22, 311, 0.012)
    e, _ = cells(sh, 120, 312, 0.012)
    edge, small = d[..., 1] - d[..., 0], e[..., 1] - e[..., 0]
    keep = step(0.42, 0.55, fbm(sh, 313, 1.8, 2, 14))
    halo = np.clip(1 - edge / 0.03, 0, 1) ** 2 * 0.45
    veins = np.clip(np.clip(1 - edge / 0.0035, 0, 1) + halo, 0, 1) * (0.35 + 0.65 * keep)
    hair = np.clip(1 - small / 0.0045, 0, 1) * step(0.5, 0.62, fbm(sh, 314, 1.8, 3, 20))
    frost = step(0.45, 0.85, fbm(sh, 315, 1.9, 2, 200)) * 0.8
    b, _ = cells(sh, 500, 316, 0.0)
    frost = np.clip(frost + (b[..., 0] < 0.004) * step(0.5, 0.6, fbm(sh, 317, 1.8, 3, 20)) * 0.6, 0, 1)
    write("ice_d", np.stack([veins, frost, hair], -1), 90)


def spruce():
    """Four spruce boughs in a 2 x 2 atlas seen from above, root at the bottom, snow on top."""
    q = 1024
    r = rng(321)
    out = np.zeros((q * 2, q * 2, 4))
    for quad in range(4):
        needles, tone = Image.new("L", (q, q), 0), Image.new("L", (q, q), 0)
        dn, dt = ImageDraw.Draw(needles), ImageDraw.Draw(tone)
        wood = Image.new("L", (q, q), 0)
        dw = ImageDraw.Draw(wood)
        spine = Image.new("L", (q, q), 0)
        ds = ImageDraw.Draw(spine)

        def twig(p, a, ln, size, level):
            n = max(int(ln / 11), 3)
            for k in range(n):
                t = k / n
                a2 = a + 0.10 * np.sin(k * 0.5 + p[0])
                e = p + np.array([np.cos(a2), np.sin(a2)]) * ln / n
                dw.line([tuple(p), tuple(e)], fill=255, width=max(2, int(size * (1 - t) * 0.16)))
                ds.line([tuple(p), tuple(e)], fill=255, width=max(3, int(size * (1 - 0.7 * t) * r.uniform(0.3, 0.75))))
                for side in (-1, 1):
                    for _ in range(4):
                        b = a2 + side * r.uniform(0.5, 1.05)
                        l2 = size * r.uniform(0.65, 1.0) * (1 - 0.45 * t)
                        s = p + (e - p) * r.random()
                        f = s + np.array([np.cos(b), np.sin(b)]) * l2
                        dn.line([tuple(s), tuple(f)], fill=255, width=6)
                        dt.line([tuple(s), tuple(f)], fill=int(r.uniform(60, 255)), width=6)
                if level < 1 and k > 1:
                    for side in (-1, 1):
                        if r.random() < 0.36:
                            twig(p, a2 + side * r.uniform(0.62, 0.9), ln * 0.55 * (1 - t) ** 0.75 + 50, size * 0.8, level + 1)
                p = e
        twig(np.array([q * 0.5, q * 0.985]), -np.pi / 2, q * 0.9, 50, 0)
        cut = np.array(needles) > 0
        cut |= np.array(wood) > 0
        cut[:8] = cut[-8:] = False
        cut[:, :8] = cut[:, -8:] = False
        tn = np.array(tone) / 255.0
        col = mix(solid((q, q), rgb(30, 44, 28)), solid((q, q), rgb(74, 92, 54)), tn)
        col = mix(col, solid((q, q), rgb(70, 54, 40)), (np.array(wood) > 0) * 0.8)
        # Snow lies along each twig, broken up, thickest near the middle of the bough.
        lay = gaussian_filter((np.array(spine) > 0) * 1.0, 5)
        lay = lay + (fbm((q, q), 330 + quad, 1.2, 8, 160) - 0.5) * 1.5
        white = step(0.66, 0.78, lay)
        shade = 0.86 + (fbm((q, q), 340 + quad, 1.4, 10, 120) - 0.5) * 0.3
        col = mix(col, solid((q, q), rgb(236, 241, 250)) * shade[..., None], white)
        idx = distance_transform_edt(~cut, return_distances=False, return_indices=True)
        oy, ox = (quad // 2) * q, (quad % 2) * q
        out[oy:oy + q, ox:ox + q, :3] = col[idx[0], idx[1]]
        out[oy:oy + q, ox:ox + q, 3] = cut
    small = [np.array(Image.fromarray((np.clip(out[..., c], 0, 1) * 255).astype(np.uint8)).resize((q, q), Image.BOX)) / 255.0
             for c in range(4)]
    write("spruce_a", np.stack(small, -1), 90)


if __name__ == "__main__":
    snow(); ice(); spruce()
