"""Muscle car: long low coupe, boot spoiler, bull bar, riveted side plates."""
from car_parts import *  # noqa: F403

ID = "muscle"
R, HT, FZ, RZ = 0.36, 0.82, -1.38, 1.38


def build():
    sh = Shell(
        [-2.10, -1.85, -1.38, -0.75, 0.0, 0.62, 1.38, 1.85, 2.14], bow=(0.10, 0.05), crease=0.16,
        w=[0.845, 0.895, 0.935, 0.915, 0.905, 0.925, 0.965, 0.935, 0.885],
        ye=[0.735, 0.785, 0.845, 0.880, 0.895, 0.905, 0.925, 0.920, 0.905],
        yt=[0.790, 0.845, 0.905, 0.955, 0.965, 0.965, 0.965, 0.955, 0.940],
        yc=[0.600, 0.625, 0.655, 0.650, 0.645, 0.670, 0.720, 0.725, 0.715],
        y0=[0.300, 0.265, 0.235, 0.215, 0.215, 0.215, 0.235, 0.300, 0.350],
        xb=[0.640, 0.670, 0.705, 0.725, 0.725, 0.725, 0.710, 0.690, 0.670],
        tuck=[0.050, 0.060, 0.055, 0.045, 0.040, 0.045, 0.055, 0.060, 0.050],
    )

    def bulge(p, z, s):
        x = np.abs(p[..., 0])
        top = np.abs(s) < E
        k = np.clip((0.30 - x) / 0.055, 0, 1)
        k = k * k * (3 - 2 * k) * np.clip((-0.72 - z) / 0.05, 0, 1) * np.clip((z + 2.05) / 0.5, 0, 1)
        fin = np.exp(-(((x - xb_at(z) + 0.05) / 0.035) ** 2)) * 0.012  # raised edge along wing tops
        p[..., 1] += np.where(top, 0.034 * k + fin * np.clip((-z - 0.6) / 0.3, 0, 1), 0)
        return p

    xb_at = lambda z: sh.c["xb"](np.clip(z, sh.z[0], sh.z[-1]))  # noqa: E731
    sh.extra = bulge
    fa, ra = Arch(FZ, R, 0.415), Arch(RZ, R, 0.425)
    body, bonnet, boot = Part(), Part(vec(0, 0.90, -1.42)), Part(vec(0, 0.96, 1.74))
    mid = vec(0, 0.5, 0)

    # Panels
    body.add("paint", side_panel(sh, -2.06, -0.74, fa), side_panel(sh, -0.74, 0.50, rows=9), side_panel(sh, 0.50, 2.10, ra), both=True)
    bonnet.add("paint", panel(sh, rect(-2.06, -0.80, -E, E, 20, 20), mid, depth=0.018))
    boot.add("paint", panel(sh, rect(1.36, 2.10, -E, E, 13, 20), mid, depth=0.018))
    body.add("paint", patch(sh, rect(-0.80, -0.60, -E, E, 3, 16), mid))
    body.add("paint", patch(sh, rect(1.12, 1.36, -E, E, 4, 16), mid))
    body.add("paint", flare(sh, fa), flare(sh, ra, out=0.05), both=True)
    body.add("steel_dark", *flare_bolts(sh, fa), *flare_bolts(sh, ra, out=0.05), both=True)
    for a in (fa, ra):
        body.add("black", *well(sh, a, 0.55, 0.24), both=True)

    # Cowl vent, wipers, bonnet catches
    for i in range(9):
        body.add("black", rbox((0.10, 0.006, 0.05), 0.002, (-0.48 + i * 0.12, 0.992 - abs(i - 4) ** 2 * 0.0014, -0.715)))
    for x in (-0.12, 0.42):
        body.add("black", tube([(x, 0.985, -0.70), (x - 0.1, 1.0, -0.67), (x - 0.46, 1.02, -0.63)], 0.007, 5))
    for z, s in ((-1.98, 0.30), (-0.88, 0.32)):
        for sg in (1, -1):
            for p, n in on_body(sh, [(z, s * sg)]):
                bonnet.add("chrome", bolt(p, n, 0.017))
                bonnet.add("black", rbox((0.03, 0.004, 0.09), 0.001).aim(p + n * 0.004, n))

    # Air scoop let into the bonnet
    sc = lambda u, v: np.stack([  # noqa: E731
        0.17 * np.sin(u) / np.maximum(np.abs(np.sin(u)) ** 0.5, 0.2) * lerp(1.0, 0.8, v),
        0.915 + v * 0.035 + 0.095 * np.maximum(np.cos(u), 0) ** 0.45 * (1 - v**3), lerp(-1.52, -0.98, v)], -1)
    g = rect(-np.pi / 2, np.pi / 2, 0, 1, 16, 7)
    bonnet.add("paint", patch(sc, g, vec(0, 0.86, -1.25), e=0.0))
    lip = sc(np.linspace(-np.pi / 2, np.pi / 2, 17), np.zeros(17))
    bonnet.add("paint", tube(lip, 0.010, 6, e=0.8))
    bonnet.add("black", patch(lambda u, v: sc(u, v * 0 + 0.12) * vec(1, 0, 1) + sc(u, v * 0 + 0.12) * vec(0, 1, 0) * v[..., None] + vec(0, 0.92, 0) * (1 - v[..., None]),
                              rect(-np.pi / 2, np.pi / 2, 0, 1, 12, 1), vec(0, 0.95, -1.0)))
    for p, n in on_body(sh, [(z, s) for z in (-1.45, -1.28, -1.11) for s in (-0.128, 0.128)]):
        bonnet.add("steel_dark", rivet(p, n, 0.008))

    # Nose: rolled edge, deep mouth, bars, lamps
    cap, under, loop = end_cap(sh, -2.06, [(0.0, 0.0), (0.006, -0.018), (0.022, -0.036), (0.045, -0.045), (0.075, -0.047), (0.088, -0.040), (0.092, -0.02), (0.096, 0.10)],
                               [0.8, 0.3, 0, 0, 0.2, 1, 0.6, 0])
    body.add("paint", cap)
    body.add("black", under, end_plate(loop, -1.99, -1))
    for y in np.linspace(0.44, 0.66, 6):
        body.add("steel_dark", rbox((1.06, 0.010, 0.03), 0.003, (0, y, -2.08)))
    for x in np.linspace(-0.3, 0.3, 4):
        body.add("steel_dark", rbox((0.012, 0.26, 0.02), 0.003, (x, 0.55, -2.065)))
    for x, r in ((0.655, 0.078), (0.485, 0.070)):
        for sg in (1, -1):
            at = (x * sg, 0.572, -2.075)
            body.add("chrome", lathe([(r, -0.03), (r * 1.13, 0.0), (r * 1.10, 0.022), (r * 0.98, 0.010), (r * 0.98, -0.01)], 22, 60, 0.5).turn("y", 90).move(*at))
            body.add("lamp_white", lathe([(r, 0.0), (r * 0.7, 0.016), (0, 0.024)], 20, 60, 0).turn("y", 90).move(*at))
            for q in (-0.5, 0.5):  # taped cross
                body.add("black", rbox((r * 1.9, 0.012, 0.004), 0.001).turn("z", 45 if q > 0 else -45).move(at[0], at[1], at[2] - 0.026))

    # Bumpers
    prof = [(0.0, -0.055), (0.035, -0.055), (0.052, -0.035), (0.056, 0.0), (0.052, 0.035), (0.035, 0.055), (0.0, 0.055), (-0.01, 0)]
    e = [0.5, 0.8, 0.3, 0, 0.3, 0.8, 0.5, 0]
    x = np.linspace(-1, 1, 19)
    fb = np.stack([x * 0.90, 0 * x + 0.385, -2.20 + 0.28 * np.abs(x) ** 5 + 0.05 * x * x], 1)
    rb = np.stack([x * 0.93, 0 * x + 0.455, 2.225 - 0.26 * np.abs(x) ** 6 - 0.035 * x * x], 1)
    body.add("chrome", sweep(fb, prof, e=e), sweep(rb, prof, e=e))
    # Bull bar: two uprights, three hoops, braces, a wire mesh
    for sg in (1, -1):
        body.add("steel_raw", plate([(-0.09, -0.12), (0.12, -0.12), (0.12, 0.30), (0.05, 0.42), (-0.01, 0.42), (-0.03, 0.1)], 0.014).turn("y", 90).move(0.40 * sg, 0.42, -2.31))
        body.add("steel_dark", tube(fillet([(0.40 * sg, 0.34, -2.36), (0.40 * sg, 0.30, -2.1), (0.42 * sg, 0.30, -1.8)], 0.08), 0.028, 8))
        body.add("steel_dark", tube([(0.62 * sg, 0.70, -2.37), (0.66 * sg, 0.60, -2.04)], 0.018, 8))
        for y in (0.36, 0.46, 0.72):
            body.add("steel_dark", bolt((0.408 * sg + 0.0, y, -2.28), (sg, 0, 0), 0.013))
    for y, wx, r in ((0.80, 0.66, 0.027), (0.63, 0.80, 0.030), (0.36, 0.78, 0.030)):
        body.add("steel_dark", tube(fillet([(-wx - 0.10, y - 0.02, -2.10), (-wx, y, -2.36), (wx, y, -2.36), (wx + 0.10, y - 0.02, -2.10)], 0.14, 4), r, 8, e=0.35))
    for x in (-0.66, -0.2, 0.0, 0.2, 0.66):
        body.add("steel_dark", tube([(x, 0.36, -2.37), (x, 0.63, -2.37)] if abs(x) > 0.5 else [(x, 0.36, -2.37), (x, 0.80, -2.37)], 0.014, 7))

    # Tail: dished panel, three-part lamps, blank plate, exhausts
    cap, under, loop = end_cap(sh, 2.10, [(0.0, 0.0), (0.006, 0.020), (0.022, 0.040), (0.05, 0.050), (0.085, 0.050), (0.10, 0.040), (0.105, 0.015)],
                               [0.8, 0.3, 0, 0, 0.3, 1, 0.5])
    body.add("paint", cap, end_plate(loop, 2.115, 1))
    body.add("black", under)
    body.add("black", rbox((1.44, 0.17, 0.02), 0.006, (0, 0.715, 2.118)))
    for sg in (1, -1):
        body.add("chrome", rbox((0.43, 0.145, 0.03), 0.01, (0.475 * sg, 0.715, 2.130)))
        for k in range(3):
            body.add("lamp_red", rbox((0.126, 0.115, 0.03), 0.008, ((0.341 + k * 0.134) * sg, 0.715, 2.142)))
        body.add("exhaust", lathe([(0.033, -0.5), (0.036, 0.05), (0.040, 0.05), (0.040, -0.02)], 12, 40, 0.5).turn("y", -90).move(0.46 * sg, 0.285, 2.16))
        body.add("black", drum(0.033, 0.01, 12).turn("y", 90).move(0.46 * sg, 0.285, 2.12))
        body.add("steel_dark", drum(0.075, 0.42, 14, 0.03).turn("y", 90).move(0.46 * sg, 0.285, 1.86))
    body.add("white", rbox((0.34, 0.12, 0.012), 0.004, (0, 0.715, 2.135)))
    body.add("steel_dark", *[bolt((x, 0.755, 2.141), (0, 0, 1), 0.007) for x in (-0.14, 0.14)])
    body.add("steel_dark", tube(fillet([(-0.05, 0.36, 2.24), (-0.05, 0.36, 2.33), (0.05, 0.36, 2.33), (0.05, 0.36, 2.24)], 0.04), 0.012, 7))

    # Spoiler on the boot
    wing = lambda u, v: np.stack([  # noqa: E731
        u * 0.93, 1.165 + 0.02 * u * u + 0.035 * v + np.sin(np.pi * np.clip(v, 0, 1)) * 0.022, 1.83 + 0.30 * v + 0.03 * (1 - u * u)], -1)
    wing2 = lambda u, v: wing(u, v) - vec(0, 1, 0) * (0.010 + 0.022 * np.sin(np.pi * np.clip(v, 0, 1)))[..., None]  # noqa: E731
    boot.add("paint", panel(wing, rect(-1, 1, 0, 1, 24, 5), vec(0, 1.0, 1.95), depth=0.004, r=0.005), patch(wing2, rect(-0.99, 0.99, 0.02, 0.98, 16, 2), vec(0, 1.3, 1.95)))
    for sg in (1, -1):
        end = plate([(-0.18, -0.055), (0.16, -0.055), (0.20, 0.06), (0.17, 0.09), (-0.12, 0.035)], 0.010)
        boot.add("paint", end.turn("y", -90).move(0.935 * sg, 1.185, 1.99))
        leg = plate([(-0.09, -0.02), (0.11, -0.02), (0.10, 0.225), (-0.01, 0.225)], 0.012).turn("y", -90)
        boot.add("steel_dark", leg.move(0.50 * sg, 0.94, 1.95), rbox((0.10, 0.008, 0.20), 0.002, (0.50 * sg, 0.957, 1.96)))
        for z in (1.89, 2.03):
            boot.add("steel_dark", bolt((0.53 * sg, 0.958, z), (0, 1, 0), 0.011), bolt((0.50 * sg, 1.205, z - 0.01), (0, 1, 0), 0.010))
    boot.add("black", tube(sh(np.full(17, 1.385), np.linspace(-0.4, 0.4, 17)) + vec(0, 0.002, 0), 0.006, 5))

    # Cabin
    cab = Cabin((0.725, 0.905, -0.60), (0.565, 1.262, 0.03), (0.555, 1.262, 0.66), (0.715, 0.93, 1.30), bow=0.13, bow_top=0.06, crown=0.052, bulge=0.018, back_bow=0.05)
    cab.build(body, 0.3, pillars=(0.075, 0.54, 0.585, 0.76))
    for i in range(5):  # slats over the rear side glass
        q = np.array([[0.59, 0.12 + i * 0.17], [0.765, 0.12 + i * 0.17]])
        body.add("steel_dark", tube(cab.side(q[:, 0], q[:, 1]) + vec(0.012, 0, 0), 0.010, 4), both=True)
    # Mirrors, handles, filler, aerial
    body.add("paint", rbox((0.12, 0.10, 0.09), 0.03, (0.885, 1.005, -0.42)), both=True)
    body.add("chrome", rbox((0.10, 0.08, 0.01), 0.004, (0.885, 1.005, -0.373)), both=True)
    body.add("steel_dark", tube([(0.74, 0.92, -0.46), (0.87, 0.985, -0.43)], 0.014, 7), both=True)
    for p, n in on_body(sh, [(0.36, 0.60)]):
        body.add("chrome", rbox((0.02, 0.02, 0.13), 0.007, tuple(p + n * 0.012)), both=True)
    for p, n in on_body(sh, [(1.02, 0.55)]):
        body.add("chrome", lathe([(0.045, 0), (0.045, 0.008), (0.03, 0.014), (0, 0.015)], 14, 40, 0.4).turn("z", 90).aim(p, n))
    body.add("steel_dark", tube([(-0.66, 0.93, 1.25), (-0.68, 1.75, 1.42)], [0.005, 0.0025], 4))
    # Turntable for whatever is bolted on
    body.add("steel_raw", rbox((0.30, 0.010, 0.30), 0.003, (0, 1.322, 0.22)))
    body.add("steel_dark", lathe([(0.10, 0), (0.10, 0.03), (0.075, 0.04), (0.04, 0.045), (0.04, 0.11), (0.03, 0.115), (0, 0.115)], 16, 40, 0.3).turn("z", 90).move(0, 1.327, 0.22),
             *[bolt((x, 1.327, 0.22 + z), (0, 1, 0), 0.012) for x in (-0.12, 0.12) for z in (-0.12, 0.12)])

    # Under the bonnet
    eng = Part()
    v8(eng, (0, 0.585, -1.36), 1.0, tall=0.0)
    eng.add("steel_dark", rbox((0.92, 0.40, 0.05), 0.01, (0, 0.55, -1.93)))
    for k in range(14):
        eng.add("engine_metal", rbox((0.80, 0.008, 0.012), 0.002, (0, 0.39 + k * 0.025, -1.90)))
    eng.add("rubber", tube(fillet([(0.25, 0.70, -1.91), (0.22, 0.76, -1.80), (0.05, 0.80, -1.72)], 0.08), 0.024, 8))
    eng.add("black", rbox((0.17, 0.18, 0.26), 0.012, (0.50, 0.62, -1.76)))
    eng.add("red", rbox((0.03, 0.02, 0.03), 0.004, (0.46, 0.72, -1.68)))
    eng.add("rubber", tube(fillet([(0.46, 0.73, -1.68), (0.46, 0.78, -1.5), (0.55, 0.74, -1.1), (0.5, 0.7, -0.86)], 0.1), 0.010, 6))
    eng.add("white", rbox((0.15, 0.16, 0.18), 0.03, (-0.52, 0.65, -0.98)))
    eng.add("steel_dark", tube([(-0.56, 0.80, -1.15), (0.56, 0.80, -1.15)], 0.016, 8))
    body.add("steel_dark", rbox((1.30, 0.56, 0.03), 0.01, (0, 0.60, -0.79)), rbox((1.36, 0.03, 1.28), 0.01, (0, 0.28, -1.42)))
    for sg in (1, -1):
        body.add("steel_dark", rbox((0.03, 0.34, 1.26), 0.01, (0.61 * sg, 0.44, -1.42)), rbox((0.03, 0.16, 0.45), 0.01, (0.64 * sg, 0.73, -1.80)))
        eng.add("steel_dark", drum(0.075, 0.10, 14, 0.02).turn("z", 90).move(0.54 * sg, 0.80, -1.38))
        # sills and floor edges
        body.add("steel_dark", rbox((0.10, 0.10, 1.66), 0.02, (0.80 * sg, 0.215, 0.0)))
        body.add("exhaust", tube(fillet([(0.62 * sg, 0.17, -0.75), (0.93 * sg, 0.165, -0.5), (0.95 * sg, 0.165, 0.55), (0.86 * sg, 0.17, 0.75)], 0.1), 0.038, 10))
    body.add("black", rbox((1.62, 0.03, 1.90), 0.01, (0, 0.235, 0.05)), rbox((1.10, 0.03, 1.05), 0.01, (0, 0.34, 1.58)))
    # boot well, seen once the lid has gone
    body.add("steel_dark", rbox((1.12, 0.02, 0.72), 0.004, (0, 0.52, 1.74)), rbox((1.12, 0.44, 0.02), 0.004, (0, 0.72, 1.37)))
    for sg in (1, -1):
        body.add("steel_dark", rbox((0.02, 0.36, 0.72), 0.004, (0.56 * sg, 0.70, 1.74)))
    body.add("red", drum(0.17, 0.62, 18, 0.03).move(0.0, 0.70, 1.62))
    body.add("steel_dark", *[lathe([(0.174, -0.015), (0.176, 0.015)], 18).move(x, 0.70, 1.62) for x in (-0.18, 0.18)])

    # Cabin inside
    body.add("black", rbox((1.36, 0.17, 0.32), 0.05, (0, 0.86, -0.42)), rbox((1.38, 0.05, 0.42), 0.02, (0, 0.88, 1.08)))
    seat(body, (0.36, 0.44, 0.34)), seat(body, (-0.36, 0.44, 0.34))
    steering(body, (-0.36, 0.82, -0.16)), driver(body, (-0.36, 0.385, 0.34), (-0.36, 0.82, -0.16))
    hoop = fillet([(-0.60, 0.3, 0.62), (-0.60, 0.90, 0.62), (-0.49, 1.235, 0.60), (0.49, 1.235, 0.60), (0.60, 0.90, 0.62), (0.60, 0.3, 0.62)], 0.1, 4)
    body.add("steel_dark", tube(hoop, 0.022, 8), tube([(-0.52, 1.18, 0.61), (0.58, 0.5, 0.62)], 0.018, 7))

    # Side armour: two overlapped plates, riveted, with strap hinges
    sides = []
    for sg in (1, -1):
        pt = Part(vec(0.95 * sg, 0.47, -0.02))
        for z0, z1, lift, yl, yh in ((-0.86, 0.02, 0.030, 0.265, 0.675), (-0.06, 0.88, 0.040, 0.245, 0.655)):
            n = 13
            z = np.linspace(z0, z1, n + 1)
            lo, hi = np.stack([z, sh.s_at(z, yl)], 1), np.stack([z, sh.s_at(z, yh)], 1)
            pt.add("steel_raw", panel(sh, ruled(lo, hi, 6), mid, r=0.003, gap=0.0, depth=0.004, lift=lift, near=0.01))
            row = [(q, s) for q in np.linspace(z0 + 0.035, z1 - 0.035, 8) for s in (sh.s_at(q, yl + 0.035)[0], sh.s_at(q, yh - 0.035)[0])]
            row += [(q, sh.s_at(q, (yl + yh) / 2)[0]) for q in (z0 + 0.035, z1 - 0.035)]
            pt.add("steel_raw", *[rivet(p, n, 0.0125) for p, n in on_body(sh, row, lift)])
        for z in (-0.62, 0.62):
            p = on_body(sh, [(z, sh.s_at(z, y)[0]) for y in (0.30, 0.46, 0.62)], 0.05)
            pt.add("steel_dark", tube([a for a, _ in p], 0.024, 4, e=0.6, flat=0.35))
        if sg < 0:
            pt.items = [(k, m.mirror()) for k, m in pt.items]
        sides.append(pt)
    r = wheel(R, 0.285, 0.215, "road", "spoke")
    return {"body": body, "bonnet": bonnet, "boot": boot, "engine": eng, "side_r": sides[0], "side_l": sides[1],
            **hubs(r, R, HT, FZ, RZ)}


def hubs(r, radius, ht, fz, rz):
    left = Part()
    left.items = [(k, m.mirror()) for k, m in r.items]
    out = {}
    for name, x, z in (("fl", -ht, fz), ("fr", ht, fz), ("rl", -ht, rz), ("rr", ht, rz)):
        src = left if x < 0 else r
        p = Part(vec(x, radius, z))
        p.items, p.share = src.items, "wheel_l" if x < 0 else "wheel_r"
        out["wheel_" + name] = p
    return out
