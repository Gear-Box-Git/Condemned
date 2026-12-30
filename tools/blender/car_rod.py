"""Hot rod: chopped cab on a narrow body, engine and compressor in the open, bobbed guards over four big wheels."""
from car_parts import *  # noqa: F403
from car_muscle import hubs

ID = "rod"
R, HT, FZ, RZ = 0.43, 0.86, -1.5, 1.3


def build():
    sh = Shell(
        [-1.66, -1.40, -0.90, -0.46, 0.00, 0.60, 1.10, 1.55, 1.88], bow=(0.05, 0.07), crease=0.12,
        w=[0.330, 0.355, 0.420, 0.520, 0.610, 0.660, 0.650, 0.590, 0.490],
        ye=[0.960, 0.975, 0.995, 1.005, 1.010, 1.010, 0.995, 0.945, 0.850],
        yt=[1.030, 1.045, 1.060, 1.065, 1.060, 1.055, 1.045, 1.005, 0.920],
        yc=[0.760, 0.770, 0.785, 0.790, 0.790, 0.790, 0.785, 0.760, 0.710],
        y0=[0.480, 0.460, 0.430, 0.410, 0.400, 0.400, 0.430, 0.500, 0.580],
        xb=[0.215, 0.245, 0.320, 0.425, 0.510, 0.550, 0.535, 0.470, 0.370],
        tuck=[0.030, 0.035, 0.040, 0.050, 0.060, 0.060, 0.060, 0.060, 0.050],
    )
    body, bonnet, boot = Part(), Part(vec(0, 1.03, -1.0)), Part(vec(0, 1.0, 1.50))
    mid = vec(0, 0.72, 0)
    body.add("paint", side_panel(sh, -0.50, 0.52, rows=9, step=0.085), side_panel(sh, 0.52, 1.84, rows=9, step=0.085), both=True)
    body.add("paint", patch(sh, rect(-0.50, -0.30, -E, E, 3, 12), mid))
    # Bonnet: one narrow lid with its sides cut away, a hole's rim where the compressor comes through
    bonnet.add("paint", panel(sh, rect(-1.58, -0.52, -E, E, 14, 14), mid, depth=0.035))
    rim = np.array(edge_walk([(-0.165, 0, -1.22), (0.165, 0, -1.22), (0.165, 0, -0.72), (-0.165, 0, -0.72)], 0.08))
    rim[:, 1] = sh(rim[:, 2], rim[:, 0] / 0.32 * E)[:, 1] + 0.004
    bonnet.add("steel_dark", tube(rim, 0.012, 6, closed=True, e=0.4))
    bonnet.add("black", rbox((0.33, 0.006, 0.50), 0.002, (0, 1.066, -0.97)))
    for sg in (1, -1):  # leather straps, as nothing else holds it down
        s = np.linspace(0.0, E, 6) * sg
        for z in (-1.44, -0.60):
            bonnet.add("filter", tube(sh(0 * s + z, s) + vec(0, 0.006, 0), 0.020, 4, flat=0.3))

    # Grille shell: a tall painted hoop round upright bars
    ring = end_ring(sh, -1.62, 17, 3)
    hoop = np.concatenate([shrink(ring, 0.012, 0)])
    hoop = np.concatenate([hoop, np.linspace(hoop[-1], hoop[0], 6)[1:-1]])
    body.add("paint", tube(hoop, 0.046, 10, e=0.25, closed=True))
    body.add("chrome", tube(hoop * vec(0.90, 1, 1) + vec(0, 0, -0.030), 0.014, 7, e=0.5, closed=True))
    lo, hi = hoop[:, 1].min(), hoop[:, 1].max()
    for x in np.linspace(-0.24, 0.24, 11):
        body.add("chrome", rbox((0.012, hi - lo - 0.03 - 0.6 * x * x, 0.030), 0.004, (x, (hi + lo) / 2 - 0.3 * x * x, -1.655)))
    body.add("black", rbox((0.54, 0.46, 0.05), 0.02, (0, 0.735, -1.60)))
    body.add("red", drum(0.034, 0.05, 12, 0.012).turn("z", 90).move(0, hi + 0.055, -1.62))
    for sg in (1, -1):
        round_lamp(body, (0.475 * sg, 0.875, -1.60), 0.105, 1, True, "chrome")
        body.add("steel_dark", tube(fillet([(0.27 * sg, 0.62, -1.56), (0.42 * sg, 0.64, -1.55), (0.475 * sg, 0.78, -1.55)], 0.06, 3), 0.018, 7))

    # Frame, beam axle, radius rods, crossed springs
    for sg in (1, -1):
        rail = fillet([(0.25 * sg, 0.46, -1.86), (0.27 * sg, 0.46, -1.2), (0.40 * sg, 0.40, -0.40), (0.46 * sg, 0.38, 0.8), (0.34 * sg, 0.52, 1.3), (0.32 * sg, 0.52, 1.95)], 0.2, 4)
        body.add("steel_dark", tube(rail, 0.045, 8, e=0.3))
        body.add("chrome", tube([(0.62 * sg, 0.42, -1.47), (0.46 * sg, 0.43, -0.45)], 0.016, 7), tube([(0.62 * sg, 0.34, -1.47), (0.47 * sg, 0.40, -0.45)], 0.016, 7))
        body.add("steel_dark", tube([(0.62 * sg, 0.42, 1.26), (0.46 * sg, 0.44, 0.35)], 0.020, 7))
        body.add("steel_dark", drum(0.10, 0.05, 14, 0.015).move(0.67 * sg, R, FZ), drum(0.12, 0.06, 14, 0.015).move(0.66 * sg, R, RZ))
        body.add("steel_dark", rbox((0.05, 0.16, 0.06), 0.012, (0.30 * sg, 0.54, FZ)))
        for z, y, x in ((FZ + 0.10, 0.84, 0.36), (RZ - 0.12, 0.86, 0.44)):
            body.add("red", tube([(0.58 * sg, 0.46, z), (x * sg, y, z)], 0.028, 8), )
    x = np.linspace(-1, 1, 11)
    body.add("chrome", tube(np.stack([x * 0.68, 0.36 + 0.09 * np.abs(x) ** 2, 0 * x + FZ], 1), 0.036, 9, e=0.4))
    for k in range(4):
        w = 0.56 - 0.10 * k
        body.add("steel_dark", tube(np.stack([x * w, 0.50 + 0.018 * k - 0.07 * (x * w / 0.56) ** 2, 0 * x + FZ + 0.09], 1), 0.013, 4, flat=1.8))
    body.add("steel_dark", drum(0.055, 1.3, 10).move(0, R, RZ), drum(0.15, 0.24, 16, 0.06).move(0, R, RZ), tube([(0, 0.44, -0.4), (0, 0.44, 1.2)], 0.035, 8))
    # Nudge bar in front of the grille, plain pipe
    body.add("steel_raw", tube(fillet([(-0.25, 0.46, -1.80), (-0.52, 0.50, -1.97), (0.52, 0.50, -1.97), (0.25, 0.46, -1.80)], 0.12, 4), 0.030, 9, e=0.5),
             tube(fillet([(-0.24, 0.50, -1.97), (-0.24, 0.72, -1.95), (0.24, 0.72, -1.95), (0.24, 0.50, -1.97)], 0.07, 4), 0.022, 8, e=0.5))

    # Bobbed guards: the colour that shows from above, so all four corners read
    for z, a0, a1, r in ((FZ, 38, 158, R + 0.150), (RZ, 8, 152, R + 0.135)):
        guard = lambda u, v, z=z, a0=a0, a1=a1, r=r: np.stack([  # noqa: E731
            HT + 0.185 * u, R + np.sin(np.radians(lerp(a0, a1, v))) * (r - 0.030 * np.abs(u) ** 3), z - np.cos(np.radians(lerp(a0, a1, v))) * (r - 0.030 * np.abs(u) ** 3)], -1)
        g = rect(-1, 1, 0, 1, 8, 16)
        body.add("paint", panel(guard, g, vec(HT, R, z), depth=0.012, r=0.005), patch(lambda u, v: guard(u, v) + (vec(HT, R, z) - guard(u, v)) * 0.024, rect(-0.98, 0.98, 0.01, 0.99, 6, 12), vec(HT, 3.0, z)), both=True)  # noqa: B023
        t = np.linspace(0, 1, 13)
        body.add("steel_dark", tube(guard(0 * t + 1, t), 0.010, 5, e=0.5), both=True)
        for v in (0.28, 0.72):  # stays
            q = guard(np.array(-0.7), np.array(v)) - vec(0, 0.015, 0)
            foot = vec(0.36 if z < 0 else 0.50, 0.60 if z < 0 else 0.72, q[2] * 0.6 + z * 0.4)
            body.add("steel_dark", tube([q, lerp(q, foot, 0.5) + vec(0, 0.03, 0), foot], 0.014, 6), both=True)
            for u in (-0.55, 0.55):
                p = guard(np.array(u), np.array(v))
                body.add("steel_dark", bolt(p, p - vec(HT, R, z), 0.013).mirror(), bolt(p, p - vec(p[0], R, z), 0.013))
    

    # Chopped cab: a low roof and slot windows
    cab = Cabin((0.505, 1.000, -0.34), (0.425, 1.330, -0.06), (0.430, 1.345, 0.70), (0.530, 1.000, 1.00), bow=0.06, bow_top=0.04, crown=0.050, bulge=0.016, back_bow=0.05, arch=0.012)
    cab.build(body, 0.3, pillars=(0.09, 0.62, 0.62, 0.62), marks=(0.16, 0.86))
    body.add("steel_raw", rbox((0.26, 0.010, 0.26), 0.003, (0, 1.402, 0.34)))
    body.add("steel_dark", lathe([(0.09, 0), (0.09, 0.03), (0.04, 0.04), (0.04, 0.09), (0, 0.095)], 14, 40, 0.3).turn("z", 90).move(0, 1.406, 0.34),
             *[bolt((x, 1.407, 0.34 + z), (0, 1, 0), 0.011) for x in (-0.105, 0.105) for z in (-0.105, 0.105)])
    for p, n in on_body(sh, [(0.34, 0.58)]):
        body.add("chrome", rbox((0.022, 0.022, 0.13), 0.008, tuple(p + n * 0.014)), both=True)
    body.add("chrome", drum(0.062, 0.02, 14, 0.006).turn("y", 90).move(0.70, 1.10, -0.20), tube([(0.52, 1.02, -0.22), (0.70, 1.10, -0.21)], 0.010, 6), both=True)

    # Rear deck and tail
    boot.add("paint", panel(sh, rect(1.10, 1.82, -E, E, 10, 14), mid, depth=0.018))
    body.add("paint", patch(sh, rect(0.92, 1.10, -E, E, 3, 12), mid))
    for k in range(6):
        for sg in (1, -1):
            boot.add("paint", rbox((0.17, 0.014, 0.030), 0.006).turn("x", 24).move(0.12 * sg, 1.052 - 0.008 * k, 1.20 + 0.052 * k))
    cap, under, loop = end_cap(sh, 1.84, [(0.0, 0.0), (0.008, 0.022), (0.030, 0.045), (0.07, 0.058), (0.10, 0.060)], [0.6, 0.2, 0, 0, 0.2])
    body.add("paint", cap, end_plate(loop, 1.900, 1))
    body.add("black", under)
    body.add("white", rbox((0.30, 0.11, 0.010), 0.003, (0, 0.70, 1.915)))
    for sg in (1, -1):
        body.add("chrome", lathe([(0.062, -0.03), (0.074, 0.02), (0.066, 0.034), (0.056, 0.022)], 16, 60, 0.5).turn("y", -90).move(0.30 * sg, 0.725, 1.895))
        body.add("lamp_red", lathe([(0.060, 0.020), (0.044, 0.036), (0, 0.044)], 16, 60, 0).turn("y", -90).move(0.30 * sg, 0.725, 1.895))
        body.add("lamp_red", rbox((0.10, 0.05, 0.04), 0.012, (HT * sg, 0.76, RZ + 0.560)))
    # Fuel drum across the tail
    can = [(0, -0.36), (0.135, -0.36), (0.150, -0.345), (0.150, -0.13), (0.158, -0.12), (0.150, -0.11), (0.150, 0.11), (0.158, 0.12), (0.150, 0.13), (0.150, 0.345), (0.135, 0.36), (0, 0.36)]
    boot.add("steel_raw", lathe(can, 20, 45, 0.3).move(0, 1.105, 1.66))
    boot.add("red", drum(0.030, 0.05, 10).turn("z", 90).move(0.20, 1.262, 1.66))
    for x in (-0.22, 0.22):
        a = np.linspace(-0.6, np.pi + 0.6, 13)
        boot.add("steel_dark", tube(np.stack([0 * a + x, 1.105 + np.sin(a) * 0.160, 1.66 + np.cos(a) * 0.160], 1), 0.020, 4, flat=0.35), rbox((0.05, 0.10, 0.26), 0.008, (x, 0.985, 1.66)))
    body.add("steel_raw", tube(fillet([(-0.32, 0.52, 1.92), (-0.46, 0.55, 2.03), (0.46, 0.55, 2.03), (0.32, 0.52, 1.92)], 0.10, 4), 0.028, 9, e=0.5))
    body.add("steel_dark", rbox((0.80, 0.02, 0.76), 0.004, (0, 0.56, 1.44)), rbox((0.98, 0.52, 0.02), 0.004, (0, 0.74, 1.06)))
    body.add("red", rbox((0.50, 0.26, 0.36), 0.03, (0, 0.72, 1.40)))
    body.add("steel_dark", rbox((0.52, 0.03, 0.05), 0.005, (0, 0.855, 1.30)), rbox((0.52, 0.03, 0.05), 0.005, (0, 0.855, 1.50)))

    # Engine in the open, compressor through the lid, long side pipes
    eng = Part()
    v8(eng, (0, 0.72, -0.98), 0.92)
    blower(eng, (0, 1.02, -0.96))
    for k in range(12):
        eng.add("engine_metal", rbox((0.46, 0.008, 0.012), 0.002, (0, 0.54 + k * 0.032, -1.545)))
    body.add("steel_dark", rbox((0.88, 0.50, 0.02), 0.006, (0, 0.74, -0.47)))
    for sg in (1, -1):
        for k in range(4):
            z = -1.17 + k * 0.125
            body.add("chrome", tube(fillet([(0.23 * sg, 0.80, z), (0.46 * sg, 0.80, z + 0.02), (0.60 * sg, 0.52, z + 0.22), (0.66 * sg, 0.36, -0.36 + 0.02 * k)], 0.12, 4), 0.026, 9, e=0.2))
        pipe = [(0.050, 0), (0.062, 0.10), (0.062, 0.95), (0.052, 1.02), (0.052, 1.10), (0.044, 1.10)]
        body.add("exhaust", lathe(pipe, 14, 45, 0.3).turn("y", -90).move(0.665 * sg, 0.335, -0.42))
        body.add("steel_dark", *[lathe([(0.064, -0.012), (0.067, 0), (0.064, 0.012)], 14).turn("y", -90).move(0.665 * sg, 0.335, z) for z in (-0.20, 0.40)])
    body.add("black", rbox((0.96, 0.02, 1.50), 0.005, (0, 0.41, 0.28)))

    # Inside
    body.add("black", rbox((0.92, 0.14, 0.20), 0.04, (0, 0.93, -0.30)))
    seat(body, (0, 0.52, 0.42), 0.62)
    steering(body, (0, 0.92, -0.04), 30), driver(body, (0, 0.44, 0.40), (0, 0.92, -0.04), "red")

    # Side armour: one long plate with rods welded along it
    sides = []
    for sg in (1, -1):
        pt = Part(vec(0.68 * sg, 0.70, 0.18))
        z = np.linspace(-0.40, 0.76, 13)
        lo, hi = np.stack([z, sh.s_at(z, 0.50)], 1), np.stack([z, sh.s_at(z, np.interp(z, [-0.4, 0.76], [0.80, 0.90]))], 1)
        pt.add("steel_raw", panel(sh, ruled(lo, hi, 7), mid, r=0.003, gap=0.0, depth=0.004, lift=0.034, near=0.01))
        for y in (0.58, 0.68, 0.78):
            q = np.linspace(-0.36, 0.72, 9)
            pt.add("steel_dark", tube([p for p, _ in on_body(sh, [(a, sh.s_at(a, y)[0]) for a in q], 0.046)], 0.013, 6, e=0.5))
        row = [(q, sh.s_at(q, y)[0]) for q in np.linspace(-0.37, 0.73, 6) for y in (0.525, 0.825 if q > 0 else 0.785)]
        pt.add("steel_dark", *[bolt(p, n, 0.013) for p, n in on_body(sh, row, 0.036)])
        if sg < 0:
            pt.items = [(k, m.mirror()) for k, m in pt.items]
        sides.append(pt)
    r = wheel(R, 0.32, 0.225, "road", "spoke")
    return {"body": body, "bonnet": bonnet, "boot": boot, "engine": eng, "side_r": sides[0], "side_l": sides[1], **hubs(r, R, HT, FZ, RZ)}
