"""Pickup: upright cab, lamp rack, cables to the bed, crate and red drum, plank bumpers."""
from car_parts import *  # noqa: F403
from car_muscle import hubs

ID = "pickup"
R, HT, FZ, RZ = 0.42, 0.84, -1.5, 1.42
BED = 0.70  # height of the bed floor


def plank(size, at, seed, tilt=0.0):
    """A rough board along x: slightly bowed, ends out of square."""
    rng = np.random.default_rng(seed)
    a, b, c = rng.uniform(-0.012, 0.012, 3)
    long = max(range(3), key=lambda k: size[k])
    m = rbox(size, 0.007)
    if long == 0:
        m.uv = m.uv[:, ::-1]
    m.v[:, 1] += a * np.sign(m.v[:, long]) + b
    m.v[:, 2 if long == 0 else 0] += c
    m.uv = m.uv + rng.uniform(0, 1, 2)
    return m.turn("x", tilt).move(*at)


def build():
    sh = Shell(
        [-2.16, -1.98, -1.50, -0.98, -0.40, 0.34, 1.42, 1.95, 2.24], bow=(0.09, 0.0), crease=0.10,
        w=[0.865, 0.915, 0.945, 0.935, 0.930, 0.935, 0.955, 0.945, 0.925],
        ye=[0.990, 1.030, 1.065, 1.090, 1.100, 1.105, 1.110, 1.110, 1.110],
        yt=[1.045, 1.095, 1.140, 1.170, 1.170, 1.120, 1.120, 1.120, 1.120],
        yc=[0.820, 0.840, 0.870, 0.880, 0.880, 0.890, 0.900, 0.900, 0.895],
        y0=[0.470, 0.440, 0.410, 0.390, 0.390, 0.390, 0.410, 0.470, 0.510],
        xb=[0.710, 0.740, 0.775, 0.790, 0.800, 0.835, 0.870, 0.865, 0.850],
        tuck=[0.035, 0.040, 0.045, 0.040, 0.035, 0.035, 0.040, 0.045, 0.040],
    )

    def press(p, z, s):
        q, x = np.abs(s), np.abs(p[..., 0])
        # swage line pressed along the flank, twin ridges on the bonnet
        y = p[..., 1]
        side = np.where(s < 0, -1.0, 1.0)
        groove = np.exp(-(((y - 0.74) / 0.018) ** 2)) * (q > S) * np.clip((1.95 - np.abs(z)) / 0.06, 0, 1)
        p[..., 0] -= side * 0.009 * groove
        k = np.exp(-(((x - 0.42) / 0.05) ** 4)) * np.clip((-1.02 - z) / 0.06, 0, 1) * np.clip((z + 2.12) / 0.4, 0, 1)
        p[..., 1] += np.where(q < E, 0.020 * k, 0)
        return p

    sh.extra = press
    fa, ra = Arch(FZ, R + 0.005, 0.485), Arch(RZ, R + 0.005, 0.485)
    body, bonnet, boot = Part(), Part(vec(0, 1.11, -1.56)), Part(vec(0, 0.90, 2.245))
    mid = vec(0, 0.7, 0)
    body.add("paint", side_panel(sh, -2.12, -0.96, fa), side_panel(sh, -0.96, 0.28, rows=9), side_panel(sh, 0.34, 2.22, ra), both=True)
    bonnet.add("paint", panel(sh, rect(-2.12, -1.02, -E, E, 18, 20), mid, depth=0.022))
    body.add("paint", patch(sh, rect(-1.02, -0.86, -E, E, 3, 16), mid))
    body.add("paint", flare(sh, fa, out=0.055, width=0.085), flare(sh, ra, out=0.055, width=0.085), both=True)
    body.add("steel_dark", *flare_bolts(sh, fa, 8, 0.055, 0.085, 0.011), *flare_bolts(sh, ra, 8, 0.055, 0.085, 0.011), both=True)
    for a in (fa, ra):
        body.add("black", *well(sh, a, 0.54, 0.42), both=True)
    for i in range(8):
        body.add("black", rbox((0.11, 0.006, 0.05), 0.002, (-0.49 + i * 0.14, 1.203 - (i - 3.5) ** 2 * 0.0014, -0.945)))
    for x in (-0.15, 0.40):
        body.add("black", tube([(x, 1.20, -0.93), (x - 0.08, 1.215, -0.90), (x - 0.44, 1.235, -0.865)], 0.007, 5))
    for z, s in ((-1.98, 0.33), (-1.10, 0.33)):
        for sg in (1, -1):
            for p, n in on_body(sh, [(z, s * sg)]):
                bonnet.add("steel_dark", rbox((0.05, 0.03, 0.10), 0.008).aim(p + n * 0.008, n))
    for k in range(5):  # louvres
        for sg in (1, -1):
            bonnet.add("paint", rbox((0.24, 0.018, 0.035), 0.008).turn("x", 20).move(0.20 * sg, 1.142 + k * 0.0075, -1.72 + k * 0.085))

    # Nose
    cap, under, loop = end_cap(sh, -2.12, [(0.0, 0.0), (0.006, -0.016), (0.020, -0.030), (0.05, -0.036), (0.085, -0.036), (0.098, -0.028), (0.102, -0.01), (0.105, 0.08)],
                               [0.8, 0.3, 0, 0, 0.2, 1, 0.6, 0])
    body.add("paint", cap)
    body.add("black", under, end_plate(loop, -2.06, -1))
    for y in np.linspace(0.66, 0.90, 4):
        body.add("chrome", rbox((0.92, 0.026, 0.03), 0.008, (0, y, -2.135)))
    for x in np.linspace(-0.40, 0.40, 9):
        body.add("steel_dark", rbox((0.012, 0.28, 0.02), 0.003, (x, 0.78, -2.12)))
    for sg in (1, -1):
        at = (0.615 * sg, 0.79, -2.12)
        body.add("steel_raw", rbox((0.25, 0.25, 0.03), 0.012, at))
        body.add("chrome", lathe([(0.095, -0.02), (0.112, 0.02), (0.108, 0.036), (0.094, 0.024), (0.094, 0.0)], 22, 60, 0.5).turn("y", 90).move(*at))
        body.add("lamp_white", lathe([(0.097, 0.012), (0.07, 0.030), (0, 0.040)], 20, 60, 0).turn("y", 90).move(*at))
        for k in (-0.05, 0.05):
            body.add("steel_dark", tube([(at[0] - 0.13, at[1] + k, at[2] - 0.055), (at[0] + 0.13, at[1] + k, at[2] - 0.055)], 0.007, 6))

    # Plank bumpers, strapped to steel channel
    for k, y in enumerate((0.44, 0.615)):
        body.add("wood", plank((1.86, 0.155, 0.055), (0.01 * k, y, -2.315), k))
    body.add("wood", plank((1.90, 0.155, 0.055), (0, 0.50, 2.355), 7), plank((1.82, 0.13, 0.05), (0.02, 0.655, 2.350), 8))
    for z, sg0, ys in ((-2.350, -1, (0.44, 0.615)), (2.390, 1, (0.50, 0.655))):
        c = sum(ys) / 2
        for x in (-0.62, 0.62):
            body.add("steel_dark", rbox((0.075, 0.38, 0.012), 0.003, (x, c, z)), rbox((0.07, 0.10, 0.28), 0.012, (x, c, z - sg0 * 0.20)))
            for y in ys:
                body.add("steel_dark", *[bolt((x, y + d, z + sg0 * 0.006), (0, 0, sg0), 0.013) for d in (-0.045, 0.045)])
        for x in (-0.86, 0.86):
            body.add("steel_dark", rbox((0.05, 0.36, 0.07), 0.004, (x, c, z - sg0 * 0.032)))
    for sg in (1, -1):  # tow hooks
        body.add("red", tube(fillet([(0.34 * sg, 0.40, -2.34), (0.34 * sg, 0.36, -2.43), (0.34 * sg, 0.30, -2.40), (0.34 * sg, 0.31, -2.33)], 0.04), 0.014, 7))

    # Tail: corner posts with lamps, tailgate between them
    for sg in (1, -1):
        post = lambda u, v: np.stack([sg * lerp(0.70, 0.925 - 0.03 * (1 - v) ** 2 - 0.05 * v**4, u), lerp(0.51, 1.11, v), 2.225 + 0.020 * np.sin(np.pi * np.clip(u, 0, 1)) ** 0.6], -1)  # noqa: E731
        body.add("paint", patch(post, rect(0, 1, 0, 1, 5, 8), vec(0, 0.8, 0)))
        body.add("black", rbox((0.155, 0.27, 0.02), 0.008, (0.80 * sg, 0.835, 2.245)))
        for y, m in ((0.90, "lamp_red"), (0.795, "lamp_red"), (0.728, "lamp_white")):
            body.add(m, rbox((0.13, 0.09 if m == "lamp_red" else 0.032, 0.03), 0.008, (0.80 * sg, y, 2.256)))
        for k in (-0.03, 0.03):
            body.add("steel_dark", tube([(0.715 * sg, 0.848 + k * 1.6, 2.285), (0.885 * sg, 0.848 + k * 1.6, 2.285)], 0.006, 5))
    gate = lambda u, v: np.stack([  # noqa: E731
        0.70 * u, lerp(0.55, 1.10, v), 2.250 - 0.012 * _step(np.abs(u), 0.80, 0.86) * 1.0 + 0.012 * (_step(v, 0.14, 0.20) - _step(v, 0.76, 0.82)) * (1 - _step(np.abs(u), 0.80, 0.86))], -1)
    boot.add("paint", panel(gate, rect(-1, 1, 0, 1, 24, 14), vec(0, 0.8, 0), depth=0.012))
    boot.add("paint", patch(lambda u, v: gate(u, v) - vec(0, 0, 0.045), rect(-0.98, 0.98, 0.02, 0.98, 8, 6), vec(0, 0.8, 4)), tube([(-0.69, 1.095, 2.225), (0.69, 1.095, 2.225)], 0.020, 8))
    boot.add("black", rbox((0.24, 0.05, 0.02), 0.008, (0, 1.02, 2.262)))
    boot.add("white", rbox((0.34, 0.12, 0.012), 0.004, (0.0, 0.645, 2.258)))
    for x in (-0.45, 0.45):
        boot.add("steel_dark", rbox((0.05, 0.09, 0.02), 0.004, (x, 0.555, 2.262)))
        body.add("steel_dark", tube(fillet([(1.55 * x, 1.06, 2.20), (1.50 * x, 0.92, 2.31), (1.42 * x, 1.0, 2.27)], 0.05), 0.006, 5))

    # Bed: floor boards, ribbed walls, rail caps, arches
    for k in range(9):
        body.add("wood", plank((0.150, 0.025, 1.86), (-0.632 + k * 0.158, BED, 1.29), 20 + k))
    for sg in (1, -1):
        wall = lambda u, v: np.stack([sg * (0.80 + 0.012 * np.sin(u * 60) * (v < 0.9)), lerp(BED, 1.108, v), u], -1)  # noqa: E731
        body.add("paint", patch(wall, rect(0.38, 2.20, 0, 1, 24, 2), vec(1.6 * sg, 0.9, 1.3)).worn(0.25))
        body.add("steel_dark", patch(lambda u, v: np.stack([sg * lerp(0.785, 0.885, v), 1.122 + 0.006 * np.sin(np.pi * v), u], -1), rect(0.36, 2.22, 0, 1, 12, 3), vec(0, 0, 1.3), e=0.3))
        for z in (0.55, 1.15, 1.75, 2.12):
            body.add("steel_dark", bolt((0.835 * sg, 1.127, z), (0, 1, 0), 0.012))
        th = np.linspace(0, np.pi, 11)
        hump = np.stack([np.stack([np.full(11, x * sg), np.maximum(ra.y + np.sin(th) * 0.52, BED), RZ + np.cos(th) * 0.52], 1) for x in (0.56, 0.80)], 1)
        m = grid(hump)
        body.add("paint", (m if m.n[5, 1] > 0 else grid(hump[::-1])).worn(0.3))
        cheek = np.stack([hump[:, 0], hump[:, 0] * vec(1, 0, 1) + vec(0, BED, 0)], 1)
        m = grid(cheek)
        body.add("paint", (m if m.n[5, 0] * sg < 0 else grid(cheek[::-1])).worn(0.3))
    body.add("paint", patch(lambda u, v: np.stack([u, lerp(BED, 1.11, v), 0.37 + 0.01 * np.sin(u * 50)], -1), rect(-0.80, 0.80, 0, 1, 16, 1), vec(0, 0.9, 0)).worn(0.25))
    body.add("steel_dark", rbox((1.66, 0.012, 0.05), 0.003, (0, 1.118, 0.375)))

    # Load
    crate(body, (-0.36, BED + 0.014, 1.02), (0.52, 0.36, 0.66), 8)
    crate(body, (-0.30, BED + 0.375, 1.06), (0.40, 0.17, 0.30), -6, "wood")
    at = vec(0.30, BED + 0.014, 0.98)
    prof = [(0, 0), (0.205, 0), (0.215, 0.01), (0.215, 0.03), (0.205, 0.035), (0.205, 0.19), (0.216, 0.20), (0.205, 0.21), (0.205, 0.37), (0.216, 0.38), (0.205, 0.39), (0.205, 0.555), (0.215, 0.56), (0.215, 0.585), (0.20, 0.585), (0.198, 0.565), (0, 0.565)]
    body.add("red", lathe(prof, 18, 50, 0.15).turn("z", 90).move(*at))
    body.add("steel_dark", drum(0.03, 0.02, 10).turn("z", 90).move(at[0] + 0.1, at[1] + 0.575, at[2]))
    body.add("filter", tube(edge_walk([(-0.80, 1.13, 1.30), (-0.62, 1.10, 1.28), (-0.10, 1.09, 1.12), (0.08, 1.06, 1.08), (0.10, 1.06, 1.2), (0.30, 1.05, 1.21), (0.52, 1.06, 1.12), (0.80, 1.13, 1.20)], 0.3)[:-6], 0.011, 5))
    spare(body, (0.28, BED + 0.13, 1.80), 0.36, 0.22)
    body.add("olive", rbox((0.15, 0.36, 0.30), 0.03, (-0.62, BED + 0.19, 1.98)), rbox((0.15, 0.36, 0.30), 0.03, (-0.44, BED + 0.19, 1.98)))
    for x in (-0.62, -0.44):
        body.add("steel_dark", tube(fillet([(x, BED + 0.37, 1.88), (x, BED + 0.42, 1.90), (x, BED + 0.42, 2.0), (x, BED + 0.37, 2.02)], 0.03), 0.010, 6), drum(0.025, 0.03, 8).turn("z", 90).move(x, BED + 0.38, 2.09))

    # Cab
    cab = Cabin((0.795, 1.105, -0.88), (0.655, 1.610, -0.40), (0.655, 1.615, 0.20), (0.790, 1.115, 0.30), bow=0.09, bow_top=0.05, crown=0.05, bulge=0.018, back_bow=0.015, arch=0.010)
    cab.build(body, 0.0, pillars=(0.08, 0.80, 0.80, 0.80), marks=(0.08, 0.92))
    body.add("paint", rbox((0.13, 0.17, 0.07), 0.028, (0.985, 1.21, -0.72)), both=True)
    body.add("chrome", rbox((0.105, 0.145, 0.01), 0.004, (0.985, 1.21, -0.684)), both=True)
    body.add("steel_dark", tube([(0.80, 1.13, -0.74), (0.96, 1.17, -0.72)], 0.012, 6), tube([(0.80, 1.26, -0.70), (0.96, 1.25, -0.72)], 0.010, 6), both=True)
    for p, n in on_body(sh, [(0.14, 0.60)]):
        body.add("chrome", rbox((0.03, 0.022, 0.14), 0.008, tuple(p + n * 0.014)), both=True)
    # snorkel up the right pillar
    body.add("black", tube(fillet([(0.90, 0.98, -1.12), (0.99, 1.02, -1.05), (0.93, 1.20, -0.90), (0.79, 1.66, -0.44)], 0.07, 3), 0.036, 10))
    body.add("black", lathe([(0.036, 0), (0.055, 0.02), (0.06, 0.09), (0.045, 0.12), (0, 0.125)], 14, 40, 0.3).turn("z", 90).move(0.785, 1.65, -0.43))

    # Rack behind the cab: hoop, braces, four deep lamps, cables to the bed corners
    hoop = fillet([(-0.80, 1.12, 0.46), (-0.76, 1.76, 0.44), (0.76, 1.76, 0.44), (0.80, 1.12, 0.46)], 0.12, 4)
    body.add("steel_dark", tube(hoop, 0.030, 9, e=0.35), tube([(-0.77, 1.50, 0.45), (0.77, 1.50, 0.45)], 0.022, 8))
    for sg in (1, -1):
        body.add("steel_dark", tube(fillet([(0.74 * sg, 1.72, 0.44), (0.72 * sg, 1.72, -0.10), (0.70 * sg, 1.64, -0.16)], 0.08), 0.018, 8), tube([(0.77 * sg, 1.62, 0.45), (0.83 * sg, 1.13, 1.02)], 0.022, 8),
                 rbox((0.12, 0.012, 0.14), 0.003, (0.81 * sg, 1.132, 0.46)))
        for k, (x, z) in enumerate(((0.30, 2.16), (0.52, 2.16), (0.76, 2.10))):
            body.add("steel_dark", tube([(x * sg, 1.75, 0.45), (0.835 * sg, 1.13, z - k * 0.32)], 0.0085, 5))
            body.add("steel_dark", drum(0.016, 0.07, 6).aim(lerp(vec(x * sg, 1.75, 0.45), vec(0.835 * sg, 1.13, z - k * 0.32), 0.90), (0, 1, 0)).turn("x", 0))
    for x in (-0.57, -0.19, 0.19, 0.57):
        round_lamp(body, (x, 1.895, 0.40), 0.118, 1, True)
        body.add("steel_dark", tube([(x, 1.76, 0.44), (x, 1.80, 0.42)], 0.018, 6))
    for x, z in ((-0.4, 0.44), (0.1, 0.44), (0.45, 0.44)):
        body.add("steel_dark", tube([(x, 1.5, z), (x + 0.02, 1.76, z)], 0.012, 6))

    # Under the bonnet
    eng = Part()
    v8(eng, (0, 0.76, -1.50), 0.98)
    eng.add("steel_dark", rbox((0.95, 0.46, 0.05), 0.01, (0, 0.76, -2.02)))
    for k in range(14):
        eng.add("engine_metal", rbox((0.82, 0.008, 0.012), 0.002, (0, 0.58 + k * 0.028, -1.99)))
    eng.add("rubber", tube(fillet([(0.25, 0.94, -2.0), (0.22, 0.99, -1.90), (0.05, 0.99, -1.83)], 0.08), 0.026, 8))
    eng.add("black", rbox((0.18, 0.20, 0.27), 0.012, (0.52, 0.80, -1.88)), rbox((0.20, 0.14, 0.22), 0.03, (-0.52, 0.86, -1.10)))
    eng.add("white", rbox((0.15, 0.18, 0.18), 0.03, (-0.54, 0.82, -1.88)))
    body.add("steel_dark", rbox((1.42, 0.66, 0.03), 0.01, (0, 0.82, -1.01)), rbox((1.40, 0.03, 1.16), 0.01, (0, 0.44, -1.56)))
    for sg in (1, -1):
        body.add("steel_dark", rbox((0.03, 0.40, 1.14), 0.01, (0.62 * sg, 0.64, -1.56)), rbox((0.03, 0.20, 0.35), 0.01, (0.67 * sg, 0.93, -1.92)))
        body.add("steel_dark", rbox((0.08, 0.13, 4.2), 0.015, (0.42 * sg, 0.44, 0.05)), rbox((0.10, 0.05, 1.45), 0.02, (0.90 * sg, 0.36, -0.36)))
        body.add("steel_dark", *[tube([(0.45 * sg, 0.42, z), (0.88 * sg, 0.36, z)], 0.018, 6) for z in (-0.8, 0.1)])
    for x in (-0.86, 0.86):
        body.add("black", rbox((0.10, 0.66, 0.05), 0.01, (x, 0.75, 0.32)))
    body.add("black", rbox((1.66, 0.03, 1.36), 0.01, (0, 0.42, -0.34)), rbox((1.50, 0.62, 0.03), 0.01, (0, 0.78, 0.33)))
    body.add("steel_dark", drum(0.05, 1.3, 10).move(0, R, RZ), drum(0.13, 0.22, 14, 0.05).move(0.0, R, RZ), drum(0.045, 1.3, 8).move(0, R, FZ))
    body.add("exhaust", tube(fillet([(-0.86, 0.40, 0.42), (-0.885, 0.62, 0.41), (-0.885, 1.70, 0.41), (-0.885, 1.80, 0.50)], 0.06), 0.040, 10))
    body.add("steel_raw", tube([(-0.885, 1.18, 0.41), (-0.885, 1.56, 0.41)], 0.054, 12))

    # Inside
    body.add("black", rbox((1.50, 0.20, 0.30), 0.05, (0, 1.05, -0.70)))
    body.add("cloth", rbox((1.30, 0.13, 0.46), 0.05, (0, 0.74, -0.05)), rbox((1.30, 0.56, 0.12), 0.05).turn("x", 8).move(0, 1.04, 0.19))
    steering(body, (-0.36, 1.12, -0.46), 35), driver(body, (-0.36, 0.76, 0.04), (-0.36, 1.12, -0.46), "olive")

    # Side armour: a cut road-barrier sheet and a flat plate over the door
    sides = []
    for sg in (1, -1):
        pt = Part(vec(0.97 * sg, 0.68, -0.34))
        ribs = lambda z, s: sh(z, s) + vec(0.016, 0, 0) * np.sin((sh(z, s)[..., 1:2] - 0.5) * 2 * np.pi / 0.115)  # noqa: E731
        z = np.linspace(-0.94, 0.30, 15)
        g = ruled(np.stack([z, sh.s_at(z, 0.45)], 1), np.stack([z, sh.s_at(z, 0.86)], 1), 14)
        pt.add("steel_raw", panel(ribs, g, mid, r=0.003, gap=0.0, depth=0.004, lift=0.036, near=0.008))
        z = np.linspace(-0.40, 0.16, 7)
        g = ruled(np.stack([z, sh.s_at(z, 0.62)], 1), np.stack([z, sh.s_at(z, 0.97)], 1), 5)
        pt.add("paint", panel(sh, g, mid, r=0.003, gap=0.0, depth=0.004, lift=0.060, near=0.01).worn(0.3))
        row = [(q, sh.s_at(q, y)[0]) for q in (-0.37, -0.12, 0.13) for y in (0.65, 0.94)]
        pt.add("steel_dark", *[bolt(p, n, 0.012) for p, n in on_body(sh, row, 0.060)])
        for q in (-0.90, -0.64, 0.24):
            p = on_body(sh, [(q, sh.s_at(q, y)[0]) for y in (0.42, 0.65, 0.89)], 0.058)
            pt.add("steel_dark", tube([a for a, _ in p], 0.026, 4, e=0.6, flat=0.35), *[bolt(a + n * 0.006, n, 0.013) for a, n in p[::2]])
        if sg < 0:
            pt.items = [(k, m.mirror()) for k, m in pt.items]
        sides.append(pt)
    r = wheel(R, 0.30, 0.225, "road", "spoke")
    return {"body": body, "bonnet": bonnet, "boot": boot, "engine": eng, "side_r": sides[0], "side_l": sides[1], **hubs(r, R, HT, FZ, RZ)}


def _step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
