"""Buggy: open tube frame, huge knobbly tyres, engine out at the back, twin launcher boxes."""
from car_parts import *  # noqa: F403
from car_muscle import hubs

ID = "buggy"
R, HT, FZ, RZ = 0.48, 0.95, -1.3, 1.25


def build():
    sh = Shell(
        [-1.78, -1.55, -1.20, -0.80, -0.45, 0.10, 0.62], bow=(0.10, 0.0), crease=0.05,
        w=[0.215, 0.275, 0.335, 0.400, 0.455, 0.490, 0.480],
        ye=[0.665, 0.740, 0.840, 0.920, 0.900, 0.840, 0.820],
        yt=[0.700, 0.800, 0.920, 1.010, 1.000, 0.880, 0.850],
        yc=[0.580, 0.610, 0.660, 0.690, 0.690, 0.680, 0.670],
        y0=[0.455, 0.420, 0.395, 0.380, 0.380, 0.380, 0.380],
        xb=[0.150, 0.200, 0.255, 0.310, 0.370, 0.415, 0.410],
        tuck=[0.050, 0.060, 0.070, 0.080, 0.080, 0.080, 0.080],
    )
    mid = vec(0, 0.62, -0.5)
    body, bonnet = Part(), Part(vec(0, 0.86, -1.16))
    # Tub: sides, nose cowl, open cockpit with a rolled rim
    body.add("paint", side_panel(sh, -1.74, -0.62, None, rows=7, step=0.08), side_panel(sh, -0.62, 0.60, None, rows=7, step=0.09), both=True)
    bonnet.add("paint", panel(sh, rect(-1.74, -0.62, -E, E, 18, 12), mid, depth=0.016))
    body.add("paint", patch(sh, rect(-0.62, -0.50, -E, E, 2, 12), mid))
    body.add("black", tube([*sh(np.full(9, -0.49), np.linspace(-E, E, 9)), *sh(np.linspace(-0.45, 0.56, 6), np.full(6, E)), *sh(np.linspace(0.56, -0.45, 6), np.full(6, -E))], 0.018, 7, closed=True))
    cap, under, _ = end_cap(sh, -1.74, [(0.0, 0.0), (0.012, -0.022), (0.04, -0.040), (0.075, -0.045), (0.10, -0.045)], [0.8, 0.2, 0, 0, 0])
    body.add("paint", cap, under)
    body.add("steel_raw", rbox((0.94, 0.012, 2.5), 0.003, (0, 0.375, -0.45)))  # skid plate
    # patched-on number panel and catches on the cowl
    for z, s in ((-1.60, 0.36), (-0.72, 0.36)):
        for sg in (1, -1):
            for p, n in on_body(sh, [(z, s * sg)]):
                bonnet.add("steel_dark", bolt(p, n, 0.014))
    pl = panel(sh, rect(-1.30, -0.92, -0.26, 0.26, 5, 6), mid, r=0.003, gap=0, depth=0.004, lift=0.008)
    bonnet.add("steel_raw", pl, *[rivet(p, n, 0.009) for p, n in on_body(sh, [(z, s) for z in (-1.28, -0.94) for s in (-0.23, 0, 0.23)], 0.010)])
    for x in (-0.14, 0.14):
        round_lamp(body, (x, 0.905, -1.70), 0.088, 1, True)
        body.add("steel_dark", tube([(x, 0.70, -1.62), (x, 0.84, -1.68)], 0.012, 6))
    # small screen and dash
    body.add("glass", patch(lambda u, v: np.stack([u * lerp(0.36, 0.30, v), 0.985 - 0.045 * u * u + 0.17 * v, -0.56 + 0.10 * v + 0.10 * u * u], -1), rect(-1, 1, 0, 1, 10, 3), vec(0, 1.0, 0.5)))
    body.add("black", rbox((0.74, 0.12, 0.14), 0.04, (0, 0.90, -0.42)))

    # Frame
    f, bright = [], []  # the outline of the cage is in the player's colour, so it reads from above
    T, r1, r2 = tube, 0.026, 0.020
    for sg in (1, -1):
        p = lambda x, y, z: vec(x * sg, y, z)  # noqa: E731
        bright += [
            T(fillet([p(0.50, 0.42, 0.42), p(0.52, 0.95, 0.42), p(0.44, 1.52, 0.34), p(0, 1.545, 0.34)], 0.12, 4), r1, 9, e=0.35),
            T(fillet([p(0.44, 1.52, 0.34), p(0.40, 1.50, -0.16), p(0.42, 1.02, -0.74), p(0.24, 0.80, -1.52)], 0.12, 3), r1, 9, e=0.35),
            T(fillet([p(0.16, 0.44, -1.74), p(0.47, 0.42, -0.72), p(0.54, 0.42, 0.50), p(0.34, 0.50, 1.62)], 0.12, 3), r1, 9, e=0.35),
            T([p(0.44, 1.50, 0.35), p(0.36, 0.98, 1.66)], r1, 9, e=0.35),
        ]
        f += [
            T(fillet([p(0.36, 0.98, 1.66), p(0.35, 0.72, 1.70), p(0.34, 0.50, 1.62)], 0.08), r1, 9, e=0.35),
            T([p(0.52, 0.92, 0.42), p(0.36, 0.98, 1.66)], r2, 8), T([p(0.52, 0.92, 0.42), p(0.42, 0.45, 1.20)], r2, 8),
            T([p(0.42, 1.02, -0.74), p(0.51, 0.90, 0.42)], r2, 8), T([p(0.42, 1.02, -0.74), p(0.53, 0.44, 0.0)], r2, 8),
            T([p(0.40, 1.22, 1.02), p(0.42, 0.45, 1.20)], r2, 8),
        ]
        f += [rbox((0.05, 0.05, 0.05), 0.012, tuple(p(0.44, 1.505, 0.34))), rbox((0.05, 0.05, 0.05), 0.012, tuple(p(0.42, 1.02, -0.74)))]
    f += [T([(-0.40, 1.50, -0.16), (0.40, 1.50, -0.16)], r2, 8), T([(-0.44, 1.50, 0.33), (0.40, 1.50, -0.15)], r2 * 0.8, 7),
          T([(-0.36, 0.98, 1.66), (0.36, 0.98, 1.66)], r2, 8), T([(-0.51, 0.92, 0.42), (0.51, 0.92, 0.42)], r2, 8), T([(-0.34, 0.50, 1.62), (0.34, 0.50, 1.62)], r1, 9),
          T([(-0.50, 0.55, 0.42), (0.45, 1.48, 0.35)], r2 * 0.8, 7),
          T(fillet([(-0.30, 0.52, -1.72), (-0.30, 0.56, -1.98), (0.30, 0.56, -1.98), (0.30, 0.52, -1.72)], 0.12, 4), r1, 9, e=0.35),
          T(fillet([(-0.24, 0.80, -1.60), (-0.24, 0.80, -1.94), (0.24, 0.80, -1.94), (0.24, 0.80, -1.60)], 0.10, 4), r2, 8), T([(-0.18, 0.56, -1.98), (-0.18, 0.80, -1.94)], 0.014, 6), T([(0.18, 0.56, -1.98), (0.18, 0.80, -1.94)], 0.014, 6)]
    body.add("steel_dark", *f)
    body.add("paint", *[m.worn(0.16) for m in bright])

    # Twin launcher boxes on their own cradle
    for sg in (1, -1):
        cx, y0, z0 = 0.315 * sg, 1.60, 0.30
        body.add("olive", rbox((0.47, 0.40, 1.16), 0.022, (cx, y0 + 0.20, z0)))
        for z in (-0.40, 0.0, 0.40):
            body.add("olive", rbox((0.488, 0.418, 0.045), 0.008, (cx, y0 + 0.20, z0 + z)))
        for fz in (1, -1):
            zf = z0 + fz * 0.585
            body.add("olive", *[rbox((0.49, 0.030, 0.05), 0.008, (cx, y0 + y, zf)) for y in (0.008, 0.392)], *[rbox((0.030, 0.40, 0.05), 0.008, (cx + x, y0 + 0.20, zf)) for x in (-0.23, 0.23)])
            for x in (-0.108, 0.108):
                for y in (0.108, 0.292):
                    m = lathe([(0.074, 0.0), (0.074, 0.058), (0.088, 0.058), (0.090, -0.01)], 16, 40, 0.5).turn("y", -90 * fz)
                    body.add("steel_dark", m.move(cx + x, y0 + y, zf))
                    body.add("black", drum(0.071, 0.01, 14).turn("y", 90).move(cx + x, y0 + y, zf + fz * 0.004))
        # player's stripe, so the colour shows from above
        body.add("paint", rbox((0.476, 0.406, 0.352), 0.006, (cx, y0 + 0.2, z0 + 0.20)).worn(0.12))
        for z in (-0.10, 0.74):
            body.add("steel_dark", rbox((0.06, 0.05, 0.10), 0.006, (cx, y0 - 0.02, z)))
            body.add("steel_dark", tube([(0.42 * sg, 1.51, z * 0.5 + 0.05), (cx, y0 - 0.03, z)], 0.016, 7))
    for z in (-0.10, 0.74):
        body.add("steel_dark", tube([(-0.53, 1.572, z), (0.53, 1.572, z)], 0.020, 8))
    body.add("steel_dark", tube([(0.0, 1.57, 0.76), (0.0, 1.22, 1.05), (0.0, 0.98, 1.65)], 0.018, 7), rbox((0.12, 0.10, 0.36), 0.01, (0, 1.66, 0.32)))

    # Driver
    seat(body, (0, 0.52, 0.12), 0.50)
    driver(body, (0, 0.50, 0.10), (0, 0.95, -0.24)), steering(body, (0, 0.95, -0.24), 30)
    body.add("black", rbox((0.80, 0.42, 0.02), 0.006, (0, 0.64, 0.52)))

    # Engine, fuel cell, tail guard
    eng = Part()
    flat_four(eng, (0, 0.80, 1.12))
    eng.add("steel_dark", rbox((0.30, 0.22, 0.30), 0.05, (0, 0.55, 1.18)))
    body.add("red", rbox((0.52, 0.22, 0.20), 0.03, (0, 0.62, 0.66)))
    body.add("steel_dark", drum(0.03, 0.03, 10).turn("z", 90).move(0.18, 0.74, 0.66))
    boot = Part(vec(0, 0.70, 1.72))
    tail = lambda u, v: np.stack([u * lerp(0.37, 0.41, v), lerp(0.46, 0.93, v), 1.735 - 0.10 * u**4 - 0.13 * np.clip(0.3 - v, 0, 1) ** 1.2 * 3 + 0.02 * np.sin(v * np.pi)], -1)  # noqa: E731
    boot.add("paint", panel(tail, rect(-1, 1, 0, 1, 14, 8), vec(0, 0.7, 1.0), depth=0.01))
    for sg in (1, -1):
        boot.add("black", drum(0.062, 0.03, 16).turn("y", 90).move(0.245 * sg, 0.80, 1.755))
        boot.add("lamp_red", lathe([(0.054, 0.012), (0.04, 0.026), (0, 0.032)], 16, 60, 0).turn("y", -90).move(0.245 * sg, 0.80, 1.757))
        body.add("lamp_red", rbox((0.05, 0.035, 0.03), 0.006, (0.36 * sg, 1.03, 1.69)))
        for y in (0.58, 0.88):
            boot.add("steel_dark", bolt((0.36 * sg, y, 1.70), (0, 0, 1), 0.011))
    boot.add("white", rbox((0.22, 0.09, 0.01), 0.003, (0, 0.66, 1.764)))
    for k in range(4):
        boot.add("black", rbox((0.22, 0.014, 0.012), 0.004, (0, 0.80 + k * 0.028, 1.760)))

    # Side armour bolted across the frame
    sides = []
    for sg in (1, -1):
        pt = Part(vec(0.56 * sg, 0.68, -0.05))
        out = [(-0.44, 0.44), (0.50, 0.44), (0.56, 0.60), (0.50, 0.90), (-0.10, 0.90), (-0.60, 0.80), (-0.66, 0.62)]
        c = np.mean(out, 0)
        sheet = lambda u, v: np.stack([0.565 + 0.02 * (1 - ((v - 0.67) / 0.3) ** 2) - 0.16 * np.clip(-u - 0.1, 0, 1) ** 1.6, v, u], -1)  # noqa: E731
        ring = np.array(edge_walk([(a[0], a[1]) for a in out], 0.09))
        g = ruled(np.r_[ring, ring[:1]], np.r_[ring, ring[:1]] * 0 + c, 5)
        pt.add("paint", _disc(sheet, g).worn(0.12))
        for z, y in out:
            q = lerp(vec(z, y), c, 0.10)
            pt.add("steel_dark", bolt(sheet(np.array(q[0]), np.array(q[1])) + vec(0.002, 0, 0), (1, 0.1, 0), 0.013))
        for z in (-0.35, 0.30):
            pt.add("steel_raw", rbox((0.008, 0.34, 0.06), 0.002, (float(sheet(np.array(z), np.array(0.66))[0]) + 0.006, 0.66, z)))
        if sg < 0:
            pt.items = [(k, m.mirror()) for k, m in pt.items]
        sides.append(pt)

    out = {"body": body, "bonnet": bonnet, "boot": boot, "engine": eng, "side_r": sides[0], "side_l": sides[1]}
    # Swinging arms and long coil-overs; each is its own node so it can follow its wheel
    for name, sg, z, x0, top in (("fl", -1, FZ, 0.30, vec(0.34, 0.98, FZ + 0.10)), ("fr", 1, FZ, 0.30, vec(0.34, 0.98, FZ + 0.10)),
                                 ("rl", -1, RZ, 0.38, vec(0.42, 1.26, RZ - 0.22)), ("rr", 1, RZ, 0.38, vec(0.42, 1.26, RZ - 0.22))):
        root, hub = vec(x0, 0.47, z), vec(HT, R, z)
        a = Part(root)
        for dz in (-0.22, 0.20):
            a.add("paint", tube([(x0, 0.45, z + dz), (HT - 0.20, 0.42, z + dz * 0.25)], 0.024, 8, e=0.3).worn(0.1))
            a.add("steel_dark", drum(0.032, 0.07, 10).turn("y", 90).move(x0, 0.45, z + dz))
        a.add("steel_dark", tube([(x0, 0.60, z), (HT - 0.18, 0.55, z)], 0.015, 7), rbox((0.06, 0.22, 0.10), 0.015, (HT - 0.18, 0.48, z)), drum(0.045, 0.18, 12).move(HT - 0.12, R, z), tube([(x0 - 0.05, 0.49, z), (HT - 0.18, R, z)], 0.022, 8))
        eye = root + (hub - root) * 0.7
        eye[2] = top[2]
        s = Part(top)
        d = eye - top
        ln = np.linalg.norm(d)
        s.add("chrome", tube([top, eye], 0.013, 8))
        s.add("paint", tube([top, lerp(top, eye, 0.42)], 0.036, 12, e=0.2))
        k = np.linspace(0, 1, 61)
        ax = unit(d)
        u = unit(np.cross(ax, vec(0, 0, 1)))
        w = np.cross(ax, u)
        coil = top + ax * (ln * (0.12 + 0.78 * k))[:, None] + (u * np.cos(k * 14 * np.pi)[:, None] + w * np.sin(k * 14 * np.pi)[:, None]) * 0.052
        s.add("steel_dark", tube(coil, 0.0095, 5))
        for t in (0.10, 0.92):
            s.add("steel_dark", tube([top + ax * ln * t, top + ax * (ln * t + 0.012)], 0.060, 14))
        for q in (a, s):
            if sg < 0:
                q.items = [(m, g.mirror()) for m, g in q.items]
                q.origin = q.origin * vec(-1, 1, 1)
        out["arm_" + name], out["shock_" + name] = a, s
    r = wheel(R, 0.34, 0.225, "mud", "disc")
    out.update(hubs(r, R, HT, FZ, RZ))
    return out


def _disc(surf, g):
    """A cut sheet with a rolled edge, gridded from its outline to its middle."""
    p = surf(g[..., 0], g[..., 1])
    m = grid(p, np.r_[[1.0], np.zeros(p.shape[1] - 1)][None], wrap=True)
    if m.n[:, 0].mean() < 0:
        p = p[::-1]
        m = grid(p, np.r_[[1.0], np.zeros(p.shape[1] - 1)][None], wrap=True)
    m.n[m.n[:, 0] < 0.2] = (1, 0, 0)
    rim = grid(np.stack([p[:, 0] - vec(0.008, 0, 0), p[:, 0]], 1), 1.0, wrap=True)
    return join([m, rim])
