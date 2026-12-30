"""Rally hatch: short and upright, square blistered arches, roof wing, spare wheel strapped to the roof."""
from car_parts import *  # noqa: F403
from car_muscle import hubs

ID = "hatch"
R, HT, FZ, RZ = 0.35, 0.80, -1.22, 1.20


def build():
    sh = Shell(
        [-1.86, -1.66, -1.22, -0.78, -0.20, 0.50, 1.20, 1.60, 1.84], bow=(0.09, 0.02), crease=0.10,
        w=[0.790, 0.835, 0.865, 0.850, 0.845, 0.850, 0.875, 0.860, 0.830],
        ye=[0.800, 0.845, 0.895, 0.930, 0.945, 0.955, 0.965, 0.965, 0.960],
        yt=[0.845, 0.895, 0.945, 0.980, 0.985, 0.985, 0.990, 0.985, 0.980],
        yc=[0.640, 0.660, 0.690, 0.690, 0.690, 0.700, 0.730, 0.730, 0.720],
        y0=[0.320, 0.280, 0.250, 0.235, 0.235, 0.235, 0.250, 0.300, 0.350],
        xb=[0.620, 0.650, 0.680, 0.700, 0.705, 0.705, 0.700, 0.690, 0.670],
        tuck=[0.045, 0.050, 0.050, 0.040, 0.035, 0.040, 0.050, 0.055, 0.045],
    )

    def press(p, z, s):
        q, x, y = np.abs(s), np.abs(p[..., 0]), p[..., 1]
        side = np.where(s < 0, -1.0, 1.0)
        # one crease along the flank, a shallow raised middle on the bonnet
        p[..., 0] -= side * 0.008 * np.exp(-(((y - 0.615) / 0.016) ** 2)) * (q > S) * np.clip((1.75 - np.abs(z)) / 0.06, 0, 1)
        k = np.clip((0.40 - x) / 0.04, 0, 1)
        k = k * k * (3 - 2 * k) * np.clip((-0.80 - z) / 0.05, 0, 1) * np.clip((z + 1.80) / 0.35, 0, 1)
        p[..., 1] += np.where(q < E, 0.020 * k, 0)
        return p

    sh.extra = press
    fa, ra = Arch(FZ, R, 0.405), Arch(RZ, R, 0.405)
    body, bonnet, boot = Part(), Part(vec(0, 0.93, -1.28)), Part(vec(0, 0.74, 1.90))
    mid = vec(0, 0.55, 0)
    body.add("paint", side_panel(sh, -1.82, -0.74, fa), side_panel(sh, -0.74, 0.46, rows=8), side_panel(sh, 0.46, 1.80, ra, rows=6, step=0.1), both=True)
    bonnet.add("paint", panel(sh, rect(-1.82, -0.84, -E, E, 16, 20), mid, depth=0.018))
    body.add("paint", patch(sh, rect(-0.84, -0.64, -E, E, 3, 16), mid), patch(sh, rect(1.60, 1.80, -E, E, 3, 16), mid))
    # Wide bolted arches: the widest thing about the car
    for a in (fa, ra):
        body.add("paint", flare(sh, a, out=0.082, width=0.105), both=True)
        body.add("steel_dark", *flare_bolts(sh, a, 8, 0.082, 0.105, 0.010), both=True)
        body.add("black", *well(sh, a, 0.50, 0.25), both=True)
        # mud flaps, in the one bright red the whole field shares
        body.add("red", rbox((0.27, 0.26, 0.012), 0.004).turn("x", 7).move(0.80, 0.27, a.z + 0.425), both=True)
        body.add("steel_dark", rbox((0.28, 0.03, 0.02), 0.004, (0.80, 0.395, a.z + 0.418)), both=True)

    # Bonnet: two ducts, catches, matt anti-glare band would hide colour so there is none
    for sg in (1, -1):
        bonnet.add("black", rbox((0.20, 0.012, 0.17), 0.004, (0.20 * sg, 0.957, -1.22)))
        for k in range(4):
            bonnet.add("paint", rbox((0.21, 0.010, 0.026), 0.004).turn("x", 32).move(0.20 * sg, 0.972 + 0.004 * k, -1.285 + k * 0.045))
        for z, s in ((-1.70, 0.33), (-0.92, 0.33)):
            for p, n in on_body(sh, [(z, s * sg)]):
                bonnet.add("chrome", bolt(p, n, 0.015))
                bonnet.add("red", rbox((0.022, 0.004, 0.10), 0.001).aim(p + n * 0.004, n))
    for i in range(7):
        body.add("black", rbox((0.11, 0.006, 0.05), 0.002, (-0.42 + i * 0.14, 1.004 - abs(i - 3) ** 2 * 0.0022, -0.755)))
    for x in (-0.10, 0.40):
        body.add("black", tube([(x, 1.00, -0.76), (x - 0.1, 1.015, -0.73), (x - 0.42, 1.03, -0.70)], 0.007, 5))

    # Nose: slim mouth between square lamps, two big covered lamps on a light bar
    cap, under, loop = end_cap(sh, -1.82, [(0.0, 0.0), (0.006, -0.016), (0.022, -0.032), (0.045, -0.040), (0.075, -0.042), (0.086, -0.036), (0.090, -0.018), (0.094, 0.08)],
                               [0.8, 0.3, 0, 0, 0.2, 1, 0.6, 0])
    body.add("paint", cap)
    body.add("black", under, end_plate(loop, -1.76, -1))
    for y in np.linspace(0.57, 0.70, 4):
        body.add("steel_dark", rbox((0.78, 0.012, 0.03), 0.003, (0, y, -1.865)))
    body.add("paint", rbox((1.30, 0.055, 0.05), 0.015, (0, 0.505, -1.862)))
    for x in np.linspace(-0.45, 0.45, 6):
        body.add("steel_dark", rbox((0.010, 0.11, 0.02), 0.003, (x, 0.425, -1.85)))
    for sg in (1, -1):
        body.add("chrome", rbox((0.235, 0.155, 0.05), 0.018, (0.535 * sg, 0.645, -1.850)))
        body.add("lamp_white", rbox((0.205, 0.125, 0.04), 0.014, (0.535 * sg, 0.645, -1.862)))
        for x in (-0.035, 0.035):
            body.add("black", rbox((0.010, 0.135, 0.004), 0.001, ((0.535 + x) * sg, 0.645, -1.884)))
        body.add("filter", rbox((0.10, 0.05, 0.03), 0.01, (0.60 * sg, 0.43, -1.835)))
        round_lamp(body, (0.215 * sg, 0.800, -2.00), 0.112, 1, False)
        for k in (45, -45):  # tape across the glass
            body.add("filter", rbox((0.20, 0.018, 0.004), 0.001).turn("z", k).move(0.215 * sg, 0.800, -2.026))
        body.add("steel_dark", tube(fillet([(0.44 * sg, 0.33, -1.72), (0.44 * sg, 0.36, -1.98), (0.40 * sg, 0.62, -1.98), (0.34 * sg, 0.70, -1.96)], 0.07, 3), 0.024, 9, e=0.35))
    body.add("steel_dark", tube(fillet([(-0.66, 0.44, -1.80), (-0.60, 0.44, -1.98), (0.60, 0.44, -1.98), (0.66, 0.44, -1.80)], 0.10, 4), 0.026, 9, e=0.35),
             tube([(-0.40, 0.675, -1.97), (0.40, 0.675, -1.97)], 0.020, 8))
    g = lambda u, v: np.stack([0.50 * u, lerp(0.44, 0.20, v), lerp(-1.95, -1.56, v**0.7)], -1)  # noqa: E731
    body.add("steel_raw", panel(g, rect(-1, 1, 0, 1, 10, 6), vec(0, 0.6, -1.5), depth=0.004, r=0.004))  # skid plate
    for x in (-0.36, -0.12, 0.12, 0.36):
        body.add("black", drum(0.028, 0.006, 12).turn("y", 90).turn("x", -32).move(x, 0.355, -1.885))

    # Tail: flat cut-off back, tall lamps, tailgate between them
    cap, under, loop = end_cap(sh, 1.80, [(0.0, 0.0), (0.006, 0.016), (0.020, 0.030), (0.045, 0.036), (0.06, 0.036)], [0.8, 0.3, 0, 0, 0.3])
    body.add("paint", cap, end_plate(loop, 1.838, 1))
    body.add("black", under)
    gate = lambda u, v: np.stack([0.475 * u, lerp(0.545, 0.925, v), 1.862 + 0.012 * np.sin(np.pi * v) - 0.018 * (np.exp(-(((v - 0.40) / 0.22) ** 6)) * np.exp(-((u / 0.42) ** 8)))], -1)  # noqa: E731
    boot.add("paint", panel(gate, rect(-1, 1, 0, 1, 20, 12), vec(0, 0.7, 0), depth=0.018))
    boot.add("white", rbox((0.34, 0.115, 0.010), 0.003, (0, 0.70, 1.866)))
    boot.add("steel_dark", *[bolt((x, 0.735, 1.871), (0, 0, 1), 0.007) for x in (-0.14, 0.14)], rbox((0.16, 0.030, 0.03), 0.008, (0, 0.875, 1.878)))
    for x in (-0.30, 0.30):
        boot.add("red", rbox((0.026, 0.10, 0.008), 0.002, (x, 0.905, 1.880)))
    for sg in (1, -1):
        body.add("black", rbox((0.195, 0.335, 0.03), 0.012, (0.615 * sg, 0.735, 1.848)))
        for y, h, m in ((0.825, 0.115, "lamp_red"), (0.70, 0.105, "lamp_red"), (0.610, 0.050, "lamp_white")):
            body.add(m, rbox((0.165, h, 0.03), 0.010, (0.615 * sg, y, 1.862)))
    x = np.linspace(-1, 1, 17)
    rb = np.stack([x * 0.83, 0 * x + 0.455, 1.925 - 0.22 * np.abs(x) ** 6], 1)
    body.add("black", sweep(rb, [(0.0, -0.065), (0.035, -0.065), (0.048, -0.045), (0.050, 0.045), (0.035, 0.065), (0.0, 0.065), (-0.01, 0)], e=[0.5, 0.8, 0.3, 0.3, 0.8, 0.5, 0]))
    body.add("exhaust", lathe([(0.055, -0.45), (0.055, 0.03), (0.062, 0.035), (0.062, -0.02)], 16, 40, 0.5).turn("y", -90).move(-0.42, 0.315, 1.96))
    body.add("black", drum(0.052, 0.01, 14).turn("y", 90).move(-0.42, 0.315, 1.93))
    body.add("red", tube(fillet([(0.42, 0.36, 1.90), (0.42, 0.33, 2.02), (0.52, 0.33, 2.02), (0.52, 0.36, 1.90)], 0.04), 0.013, 7))

    # Cabin: tall, long roof, near upright back
    cab = Cabin((0.705, 0.935, -0.66), (0.575, 1.405, -0.06), (0.570, 1.415, 1.28), (0.695, 0.965, 1.70), bow=0.10, bow_top=0.05, crown=0.045, bulge=0.018, back_bow=0.03)
    cab.build(body, 0.4, pillars=(0.065, 0.47, 0.515, 0.80))
    # Scoop on the front of the roof
    sc = lambda u, v: np.stack([0.17 * np.sin(u) / np.maximum(np.abs(np.sin(u)) ** 0.5, 0.2) * lerp(1.0, 0.86, v),  # noqa: E731
                                1.435 + 0.095 * np.maximum(np.cos(u), 0) ** 0.45 * (1 - v**3), lerp(-0.02, 0.36, v)], -1)
    arc = np.linspace(-np.pi / 2, np.pi / 2, 17)
    body.add("paint", patch(sc, rect(-np.pi / 2, np.pi / 2, 0, 1, 16, 6), vec(0, 1.38, 0.2)), tube(sc(arc, 0 * arc), 0.010, 6, e=0.8))
    lip = sc(arc, 0 * arc + 0.10)
    foot = lip * vec(1, 0, 1) + vec(0, 1.42, 0)
    m = grid(np.stack([foot, lip], 1))
    body.add("black", m if m.n[:, 2].mean() < 0 else grid(np.stack([lip, foot], 1)))
    # Wing off the back edge of the roof
    wing = lambda u, v: np.stack([u * 0.66, 1.500 + 0.055 * v + 0.018 * np.sin(np.pi * np.clip(v, 0, 1)) - 0.015 * u * u, 1.26 + 0.33 * v - 0.03 * u * u], -1)  # noqa: E731
    low = lambda u, v: wing(u, v) - vec(0, 1, 0) * (0.010 + 0.020 * np.sin(np.pi * np.clip(v, 0, 1)))[..., None]  # noqa: E731
    boot_wing = [panel(wing, rect(-1, 1, 0, 1, 20, 5), vec(0, 1.3, 1.4), depth=0.004, r=0.005), patch(low, rect(-0.99, 0.99, 0.02, 0.98, 14, 2), vec(0, 1.8, 1.4))]
    body.add("paint", *boot_wing)
    end = plate([(-0.20, -0.10), (0.15, -0.08), (0.20, 0.10), (0.16, 0.13), (-0.14, 0.06)], 0.012)
    body.add("paint", end.turn("y", -90).move(0.665, 1.505, 1.42), both=True)
    for x in (0.22, 0.46):
        leg = plate([(-0.07, -0.02), (0.10, -0.04), (0.10, 0.10), (-0.05, 0.10)], 0.010).turn("y", -90)
        body.add("steel_dark", leg.move(x, 1.425, 1.33), both=True)
    # Rack with the spare, strapped down
    for z in (0.52, 1.10):
        body.add("steel_dark", tube(fillet([(-0.56, 1.42, z), (-0.55, 1.495, z), (0.55, 1.495, z), (0.56, 1.42, z)], 0.03), 0.014, 7))
    for x in (-0.44, 0.44):
        body.add("steel_dark", tube([(x, 1.505, 0.46), (x, 1.505, 1.16)], 0.012, 6))
    spare(body, (0.0, 1.600, 0.81), 0.33, 0.20)
    for a in (35, -35):
        t = np.linspace(-1, 1, 9)
        c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
        h = np.where(np.abs(t) > 0.85, 1.50, 1.706)
        body.add("filter", tube(np.stack([t * 0.40 * c, h, 0.81 + t * 0.40 * s], 1), 0.016, 4, flat=0.4))

    # Mirrors, handles, aerial, tow strap, pull-ring
    body.add("paint", rbox((0.12, 0.10, 0.08), 0.028, (0.855, 1.035, -0.44)), both=True)
    body.add("chrome", rbox((0.10, 0.08, 0.01), 0.004, (0.855, 1.035, -0.397)), both=True)
    body.add("steel_dark", tube([(0.71, 0.97, -0.46), (0.83, 1.015, -0.44)], 0.014, 7), both=True)
    for p, n in on_body(sh, [(0.34, 0.60)]):
        body.add("black", rbox((0.022, 0.03, 0.14), 0.007, tuple(p + n * 0.010)), both=True)
    body.add("steel_dark", tube([(0.42, 1.46, 0.16), (0.44, 2.02, 0.42)], [0.005, 0.0025], 4))

    # Under the bonnet
    eng = Part()
    inline_four(eng, (0.02, 0.575, -1.30))
    eng.add("steel_dark", rbox((0.84, 0.36, 0.05), 0.01, (0, 0.56, -1.70)))
    for k in range(9):
        eng.add("engine_metal", rbox((0.74, 0.008, 0.012), 0.002, (0, 0.40 + k * 0.038, -1.67)))
    eng.add("black", rbox((0.17, 0.17, 0.24), 0.012, (-0.48, 0.70, -1.02)), rbox((0.22, 0.14, 0.24), 0.03, (0.46, 0.74, -1.05)))
    eng.add("rubber", tube(fillet([(0.46, 0.74, -1.17), (0.45, 0.72, -1.45), (0.26, 0.50, -1.56)], 0.1, 4), 0.040, 9), tube(fillet([(-0.30, 0.72, -1.68), (-0.28, 0.78, -1.55), (-0.20, 0.80, -1.36)], 0.08), 0.022, 8))
    eng.add("white", rbox((0.14, 0.14, 0.16), 0.03, (0.50, 0.73, -1.52)))
    eng.add("steel_dark", tube([(-0.54, 0.86, -1.10), (0.54, 0.86, -1.10)], 0.017, 8))
    body.add("steel_dark", rbox((1.26, 0.58, 0.03), 0.01, (0, 0.62, -0.83)), rbox((1.26, 0.03, 1.00), 0.01, (0, 0.29, -1.30)))
    for sg in (1, -1):
        body.add("steel_dark", rbox((0.03, 0.40, 0.98), 0.01, (0.585 * sg, 0.48, -1.32)))
        body.add("steel_dark", rbox((0.10, 0.10, 1.50), 0.02, (0.77 * sg, 0.225, 0.0)))
    body.add("black", rbox((1.52, 0.03, 1.70), 0.01, (0, 0.245, 0.0)), rbox((1.02, 0.03, 0.90), 0.01, (0, 0.34, 1.36)))
    body.add("steel_dark", drum(0.040, 1.3, 8).move(0, R, FZ), drum(0.045, 1.3, 8).move(0, R, RZ))

    # Inside: dash, two seats, a full cage
    body.add("black", rbox((1.32, 0.17, 0.30), 0.05, (0, 0.90, -0.48)), rbox((1.30, 0.03, 0.80), 0.01, (0, 0.62, 1.30)))
    seat(body, (0.35, 0.50, 0.36)), seat(body, (-0.35, 0.50, 0.36))
    steering(body, (-0.35, 0.90, -0.14)), driver(body, (-0.35, 0.47, 0.34), (-0.35, 0.90, -0.14))
    for z, zt in ((0.64, 0.62),):
        body.add("steel_dark", tube(fillet([(-0.62, 0.3, z), (-0.62, 0.94, z), (-0.50, 1.375, zt), (0.50, 1.375, zt), (0.62, 0.94, z), (0.62, 0.3, z)], 0.1, 4), 0.022, 8))
    body.add("steel_dark", tube([(-0.52, 1.33, 0.62), (0.60, 0.5, 0.64)], 0.018, 7), tube([(-0.50, 1.35, 0.64), (-0.56, 0.66, 1.52)], 0.018, 7), tube([(0.50, 1.35, 0.64), (0.56, 0.66, 1.52)], 0.018, 7))
    body.add("red", drum(0.07, 0.34, 12, 0.02).turn("y", 90).move(0.20, 0.72, 1.15))

    # Side armour: punched steel matting hung on straps
    sides = []
    for sg in (1, -1):
        pt = Part(vec(0.88 * sg, 0.46, 0.0))
        z = np.linspace(-0.74, 0.70, 15)
        lo, hi = np.stack([z, sh.s_at(z, 0.265)], 1), np.stack([z, sh.s_at(z, 0.585)], 1)
        ribs = lambda q, s: sh(q, s) + vec(0.010, 0, 0) * np.sin((sh(q, s)[..., 1:2] - 0.265) * 2 * np.pi / 0.107)  # noqa: E731
        pt.add("steel_raw", panel(ribs, ruled(lo, hi, 14), mid, r=0.003, gap=0.0, depth=0.004, lift=0.034, near=0.008))
        for k in range(12):
            for j in range(3):
                q = -0.665 + k * 0.115 + (0.05 if j == 1 else 0)
                for p, n in on_body(sh, [(q, sh.s_at(q, 0.318 + j * 0.107)[0])], 0.035):
                    pt.add("black", lathe([(0.029, 0.002), (0, 0.003)], 8, 20, 0.3).turn("z", 90).aim(p, n))
        for q in (-0.60, 0.0, 0.58):
            p = on_body(sh, [(q, sh.s_at(q, y)[0]) for y in (0.27, 0.45, 0.66)], 0.050)
            pt.add("steel_dark", tube([a for a, _ in p], 0.022, 4, e=0.6, flat=0.35), *[bolt(a + n * 0.006, n, 0.012) for a, n in p])
        if sg < 0:
            pt.items = [(k, m.mirror()) for k, m in pt.items]
        sides.append(pt)
    r = wheel(R, 0.27, 0.215, "road", "disc")
    return {"body": body, "bonnet": bonnet, "boot": boot, "engine": eng, "side_r": sides[0], "side_l": sides[1], **hubs(r, R, HT, FZ, RZ)}
