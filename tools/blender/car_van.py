"""Panel van: tall slab sides, ladder and two horn speakers on the roof, plough blade in front."""
from car_parts import *  # noqa: F403
from car_muscle import hubs
from car_pickup import plank

ID = "van"
R, HT, FZ, RZ = 0.39, 0.84, -1.42, 1.38
FLOOR = 0.60


class Upper(Cabin):
    """The box above the waist, with upright ribs pressed into the blind sides."""

    def side(self, t, h):
        p = super().side(t, h)
        z = p[..., 2]
        k = np.clip((z + 0.20) / 0.05, 0, 1) * np.clip((2.02 - z) / 0.05, 0, 1) * np.clip((h - 0.10) / 0.06, 0, 1) * np.clip((0.90 - h) / 0.06, 0, 1)
        rib = np.clip(np.sin((z + 0.20) * 2 * np.pi / 0.37) * 2.2, -1, 1)
        p[..., 0] += 0.009 * rib * k
        return p


def build():
    sh = Shell(
        [-2.04, -1.88, -1.42, -1.00, -0.30, 0.50, 1.38, 1.90, 2.16], bow=(0.12, 0.0), crease=0.08,
        w=[0.855, 0.905, 0.935, 0.935, 0.935, 0.935, 0.945, 0.940, 0.925],
        ye=[0.930, 1.000, 1.090, 1.130, 1.135, 1.135, 1.135, 1.135, 1.135],
        yt=[0.980, 1.060, 1.165, 1.210, 1.190, 1.160, 1.160, 1.160, 1.160],
        yc=[0.760, 0.790, 0.820, 0.830, 0.830, 0.830, 0.840, 0.840, 0.835],
        y0=[0.420, 0.390, 0.350, 0.330, 0.330, 0.330, 0.350, 0.400, 0.440],
        xb=[0.700, 0.760, 0.825, 0.860, 0.880, 0.890, 0.900, 0.895, 0.885],
        tuck=[0.040, 0.045, 0.045, 0.040, 0.035, 0.035, 0.045, 0.045, 0.040],
    )

    def press(p, z, s):
        y, side = p[..., 1], np.where(s < 0, -1.0, 1.0)
        p[..., 0] -= side * 0.008 * np.exp(-(((y - 0.93) / 0.018) ** 2)) * (np.abs(s) > E) * np.clip((2.0 - np.abs(z)) / 0.06, 0, 1)
        return p

    sh.extra = press
    fa, ra = Arch(FZ, R + 0.005, 0.45), Arch(RZ, R + 0.005, 0.45)
    body, bonnet, boot = Part(), Part(vec(0, 1.07, -1.64)), Part(vec(0, 1.20, 2.20))
    mid = vec(0, 0.75, 0)
    body.add("paint", side_panel(sh, -2.00, -0.98, fa), side_panel(sh, -0.98, -0.18, rows=8, step=0.1), side_panel(sh, -0.18, 2.14, ra, rows=6, step=0.13), both=True)
    bonnet.add("paint", panel(sh, rect(-2.00, -1.30, -E, E, 12, 18), mid, depth=0.02))
    body.add("paint", patch(sh, rect(-1.30, -1.10, -E, E, 3, 16), mid))
    for a in (fa, ra):
        body.add("paint", flare(sh, a, out=0.045, width=0.08), both=True)
        body.add("steel_dark", *flare_bolts(sh, a, 7, 0.045, 0.08, 0.010), both=True)
        body.add("black", *well(sh, a, 0.54, 0.36), both=True)
    for i in range(8):
        body.add("black", rbox((0.12, 0.006, 0.05), 0.002, (-0.525 + i * 0.15, 1.222 - (i - 3.5) ** 2 * 0.0014, -1.245)))
    for z, s in ((-1.88, 0.33), (-1.38, 0.33)):
        for sg in (1, -1):
            for p, n in on_body(sh, [(z, s * sg)]):
                bonnet.add("steel_dark", rbox((0.05, 0.03, 0.10), 0.008).aim(p + n * 0.008, n))
    pl = panel(sh, rect(-1.80, -1.48, -0.20, 0.20, 4, 6), mid, r=0.003, gap=0, depth=0.004, lift=0.008)
    bonnet.add("steel_raw", pl, *[rivet(p, n, 0.010) for p, n in on_body(sh, [(z, s) for z in (-1.775, -1.64, -1.505) for s in (-0.18, 0.18)], 0.010)])

    # Nose: four slats, round lamps in dark plates
    cap, under, loop = end_cap(sh, -2.00, [(0.0, 0.0), (0.006, -0.016), (0.020, -0.030), (0.05, -0.036), (0.085, -0.036), (0.098, -0.028), (0.102, -0.01), (0.105, 0.08)],
                               [0.8, 0.3, 0, 0, 0.2, 1, 0.6, 0])
    body.add("paint", cap)
    body.add("black", under, end_plate(loop, -1.94, -1))
    for y in np.linspace(0.62, 0.82, 4):
        body.add("paint", rbox((0.86, 0.028, 0.03), 0.008, (0, y, -2.075)).worn(0.2))
    for sg in (1, -1):
        at = (0.585 * sg, 0.725, -2.03)
        body.add("steel_dark", rbox((0.24, 0.24, 0.05), 0.012, at))
        body.add("chrome", lathe([(0.090, -0.02), (0.106, 0.03), (0.102, 0.046), (0.088, 0.034), (0.088, 0.0)], 18, 60, 0.5).turn("y", 90).move(*at))
        body.add("lamp_white", lathe([(0.092, 0.022), (0.066, 0.040), (0, 0.050)], 16, 60, 0).turn("y", 90).move(*at))
        body.add("filter", rbox((0.10, 0.05, 0.03), 0.01, (0.66 * sg, 0.895, -2.00)))

    # Plough blade: two curved wings meeting at a prow, braced to the frame
    for sg in (1, -1):
        blade = lambda u, v: np.stack([sg * (0.02 + 0.92 * u), 0.17 + 0.42 * v,  # noqa: E731, B023
                                       -2.36 + 0.20 * u**1.3 + 0.10 * (1 - (2 * v - 1) ** 2) * 0.6 - 0.03 * v], -1)
        body.add("steel_raw", panel(blade, rect(0, 1, 0, 1, 11, 6), vec(0.4 * sg, 0.4, -1.5), depth=0.012, r=0.005))
        body.add("steel_raw", patch(lambda u, v: blade(u, v) + vec(0, 0, 0.014), rect(0.01, 0.99, 0.02, 0.98, 8, 3), vec(0.4 * sg, 0.4, -4.0)))  # noqa: B023
        t = np.linspace(0, 1, 9)
        body.add("steel_dark", tube(blade(t, 0 * t + 0.99), 0.020, 7, e=0.5), tube(blade(t, 0 * t + 0.01) - vec(0, 0, 0.006), 0.024, 6, e=0.7))
        for q in (0.22, 0.52, 0.82):
            v = np.linspace(0.04, 0.96, 6)
            body.add("steel_dark", tube(blade(0 * v + q, v) - vec(0, 0, 0.006), 0.016, 4, e=0.6, flat=0.6))
        for q in (0.36, 0.67):  # hazard bars in the driver's colour
            body.add("paint", panel(lambda u, v: blade(q + 0.075 * u + 0.05 * v, 0.14 + 0.72 * v), rect(-1, 1, 0, 1, 3, 5), vec(0.4 * sg, 0.4, -1.5), r=0.003, gap=0, depth=0.002, lift=0.004).worn(0.3))  # noqa: B023
        body.add("steel_dark", rbox((0.09, 0.12, 0.34), 0.012, (0.50 * sg, 0.44, -2.08)), tube([(0.72 * sg, 0.52, -2.17), (0.64 * sg, 0.50, -1.85)], 0.020, 7))
    body.add("steel_dark", tube([(0, 0.15, -2.375), (0, 0.38, -2.335), (0, 0.61, -2.385)], 0.028, 7, e=0.6))

    # Upper body
    cab = Upper((0.862, 1.120, -1.14), (0.760, 1.830, -0.60), (0.800, 1.880, 2.10), (0.888, 1.130, 2.15), bow=0.10, bow_top=0.06, crown=0.045, bulge=0.014, back_bow=0.0, arch=0.015)
    cab.build(body, 0.4, pillars=(0.05, 0.245, 0.275, 0.275), marks=(0.07, 0.93), rear=False, cols=22)
    # Wire guard over the windscreen
    for u in np.linspace(-0.82, 0.82, 8):
        v = np.linspace(0.04, 0.97, 4)
        body.add("steel_dark", tube(cab.front(0 * v + u, v) + vec(0, 0.02, -0.045), 0.007, 5))
    for v in (0.04, 0.35, 0.66, 0.97):
        u = np.linspace(-0.88, 0.88, 11)
        body.add("steel_dark", tube(cab.front(u, 0 * u + v) + vec(0, 0.02, -0.050), 0.013 if v in (0.04, 0.97) else 0.008, 6))
    # Seam of the sliding door and its rail
    body.add("black", rbox((0.012, 0.030, 1.10), 0.004, (0.946, 0.985, 0.98)), both=True)
    for z in (0.52,):
        y = np.linspace(1.14, 1.80, 5)
        body.add("black", tube(np.stack([[float(cab.side(np.array((z + 1.0) / 3.05), np.array((q - 1.125) / 0.74))[0]) + 0.004 for q in y], y, 0 * y + z], 1), 0.006, 4), both=True)

    # Back: frame, two doors on one panel, boards and load behind them
    cap, under, _ = end_cap(sh, 2.14, [(0.0, 0.0), (0.006, 0.012), (0.018, 0.022), (0.045, 0.026), (0.075, 0.026), (0.080, 0.0)], [0.8, 0.3, 0, 0, 0.8, 0.5])
    body.add("black", under)
    # lower corners, sill and header round the opening
    body.add("paint", rbox((1.78, 0.17, 0.07), 0.016, (0, 0.525, 2.145)), rbox((1.56, 0.075, 0.07), 0.016, (0, 1.865, 2.095)))
    for sg in (1, -1):
        post = lambda u, v: np.stack([sg * lerp(lerp(0.80, 0.725, v), lerp(0.925, 0.805, np.clip((v - 0.45) / 0.55, 0, 1) ** 1.1), u), lerp(0.47, 1.885, v), lerp(2.165, 2.125, v) + 0.012 * np.sin(np.pi * np.clip(u, 0, 1))], -1)  # noqa: E731, B023
        body.add("paint", patch(post, rect(0, 1, 0, 1, 4, 14), vec(0, 1.0, 0)))
        inner = lambda u, v: np.stack([sg * lerp(0.80, 0.725, v), lerp(0.47, 1.885, v), lerp(lerp(2.165, 2.125, v), 2.02, u)], -1)  # noqa: E731, B023
        body.add("paint", patch(inner, rect(0, 1, 0, 1, 1, 8), vec(2.0 * sg, 1.0, 2.05)))
        body.add("black", rbox((0.115, 0.30, 0.02), 0.008, (0.860 * sg, 0.79, 2.180)))
        for y, h, m in ((0.875, 0.095, "lamp_red"), (0.775, 0.085, "lamp_red"), (0.695, 0.045, "lamp_white")):
            body.add(m, rbox((0.092, h, 0.03), 0.008, (0.860 * sg, y, 2.188)))
        door = lambda u, v: np.stack([sg * lerp(0.008, lerp(0.795, 0.722, v), u), lerp(0.615, 1.825, v),  # noqa: E731, B023
                                      lerp(2.182, 2.140, v) - 0.010 * _box(u, v, 0.14, 0.86, 0.08, 0.44)], -1)
        # solid below, a window cut in the top half
        for g in (rect(0, 1, 0, 0.56, 12, 12), ):
            boot.add("paint", panel(door, g, vec(0.4 * sg, 1.2, 0), depth=0.012))
        for g in (rect(0, 0.16, 0.56, 1, 2, 5), rect(0.84, 1, 0.56, 1, 2, 5), rect(0.16, 0.84, 0.90, 1, 5, 1)):
            boot.add("paint", patch(door, g, vec(0.4 * sg, 1.2, 0), e=0.25))
        boot.add("glass", patch(door, rect(0.16, 0.84, 0.56, 0.90, 5, 3), vec(0.4 * sg, 1.2, 0), lift=-0.006))
        rim = np.array([(0.16, 0.56), (0.5, 0.56), (0.84, 0.56), (0.84, 0.90), (0.5, 0.90), (0.16, 0.90)])
        boot.add("black", tube(door(rim[:, 0], rim[:, 1]), 0.010, 5, closed=True))
        for v in (0.64, 0.73, 0.82):
            boot.add("steel_dark", tube(door(np.array([0.12, 0.88]), np.array([v, v])) + vec(0, 0, 0.012), 0.008, 5))
        for v in (0.10, 0.50, 0.94):
            boot.add("steel_dark", rbox((0.10, 0.035, 0.02), 0.005, tuple(door(np.array(0.95), np.array(v)) + vec(0, 0, 0.010))))
        boot.add("steel_dark", tube([(0.065 * sg, 0.66, 2.205), (0.060 * sg, 1.80, 2.165)], 0.011, 6), rbox((0.035, 0.13, 0.03), 0.008, (0.11 * sg, 1.10, 2.195)))
    boot.add("white", rbox((0.34, 0.12, 0.010), 0.003, (-0.38, 0.76, 2.188)))
    boot.add("steel_dark", rbox((0.62, 0.055, 0.03), 0.006, (0.0, 1.245, 2.205)))  # drop bar across both doors
    for x in (-0.24, 0.24):
        boot.add("steel_dark", rbox((0.05, 0.10, 0.05), 0.008, (x, 1.235, 2.200)))
    # Step bumper of checker plate, tow ball
    body.add("steel_raw", rbox((1.76, 0.05, 0.26), 0.010, (0, 0.425, 2.265)), rbox((1.76, 0.11, 0.03), 0.008, (0, 0.375, 2.385)))
    for x in (-0.62, 0.62):
        body.add("steel_dark", rbox((0.08, 0.10, 0.40), 0.010, (x, 0.36, 2.12)))
    for k in range(9):
        body.add("steel_raw", rbox((0.012, 0.010, 0.18), 0.003).turn("y", 40 if k % 2 else -40).move(-0.72 + k * 0.18, 0.453, 2.26))
    body.add("exhaust", lathe([(0.040, -0.6), (0.040, 0.03), (0.046, 0.035), (0.046, -0.02)], 14, 40, 0.5).turn("y", -90).move(-0.70, 0.27, 2.24))

    # Load space
    for k in range(6):
        body.add("wood", plank((0.255, 0.025, 2.0), (-0.65 + k * 0.26, FLOOR, 1.10), 40 + k))
    for sg in (1, -1):
        wall = lambda u, v: np.stack([sg * lerp(0.855, 0.745, v), lerp(FLOOR, 1.86, v), u], -1)  # noqa: E731, B023
        body.add("steel_dark", patch(wall, rect(0.12, 2.10, 0, 1, 8, 4), vec(2.0 * sg, 1.2, 1.1)))
        body.add("steel_dark", rbox((0.24, 0.24, 0.96), 0.02, (0.70 * sg, FLOOR + 0.10, RZ)))
    body.add("steel_dark", rbox((1.64, 0.60, 0.02), 0.005, (0, 0.90, 0.10)), rbox((1.42, 0.66, 0.02), 0.005, (0, 1.50, 0.10)))
    crate(body, (-0.33, FLOOR + 0.014, 1.66), (0.56, 0.40, 0.62), 5)
    crate(body, (-0.30, FLOOR + 0.415, 1.66), (0.44, 0.24, 0.40), -8, "wood")
    body.add("red", drum(0.20, 0.56, 16, 0.02).turn("z", 90).move(0.27, FLOOR + 0.295, 1.70))
    body.add("steel_dark", *[lathe([(0.204, -0.012), (0.207, 0), (0.204, 0.012)], 16).turn("z", 90).move(0.27, FLOOR + y, 1.70) for y in (0.20, 0.40)])

    # Roof: rack, ladder, pipes, two horns aimed back at whoever follows
    for z in (0.10, 0.95, 1.80):  # feet stand in the gutters
        body.add("steel_dark", tube(fillet([(-0.735, 1.875, z), (-0.735, 1.985, z), (0.735, 1.985, z), (0.735, 1.875, z)], 0.04), 0.017, 7, e=0.3))
    body.add("steel_dark", tube([(-0.74, 1.995, 0.04), (-0.74, 1.995, 1.86)], 0.014, 6), both=True)
    for x in (-0.62, -0.26):
        body.add("filter", rbox((0.030, 0.065, 2.30), 0.007, (x, 2.032, 0.92)).worn(0.3))
    for k in range(8):
        body.add("filter", drum(0.014, 0.35, 7).move(-0.44, 2.032, -0.10 + k * 0.292))
    for x, r in ((0.62, 0.036), (0.545, 0.030)):
        body.add("steel_raw", tube([(x, 2.030, 0.00), (x, 2.030, 1.60)], r, 9, e=0.4))
    for sg, x in ((1, 0.26), (-1, -0.02)):
        horn = [(0.022, -0.26), (0.030, -0.16), (0.052, -0.06), (0.095, 0.03), (0.150, 0.085), (0.158, 0.095), (0.150, 0.092), (0.085, 0.02), (0.030, -0.08), (0.0, -0.08)]
        m = lathe(horn, 18, 50, 0.3).turn("y", -90)
        body.add("olive", m.turn("y", 5 * sg).move(x + 0.04, 2.165, 1.90))
        body.add("steel_dark", drum(0.055, 0.12, 14, 0.015).turn("y", 90).move(x + 0.04, 2.165, 1.62), tube([(x + 0.04, 1.99, 1.80), (x + 0.04, 2.10, 1.80)], 0.016, 6))
        body.add("red", drum(0.026, 0.05, 10, 0.012).turn("y", 90).move(x + 0.04, 2.165, 1.84))
    body.add("rubber", tube(fillet([(0.16, 2.13, 1.60), (0.16, 2.02, 1.52), (0.16, 2.00, 0.30), (0.40, 1.90, -0.20)], 0.08), 0.007, 5))
    # Pad for whatever is bolted on
    body.add("steel_raw", rbox((0.34, 0.012, 0.34), 0.004, (0, 1.906, -0.20)))
    body.add("steel_dark", lathe([(0.10, 0), (0.10, 0.03), (0.075, 0.04), (0.04, 0.045), (0.04, 0.09), (0, 0.095)], 14, 40, 0.3).turn("z", 90).move(0, 1.910, -0.20),
             *[bolt((x, 1.912, -0.20 + z), (0, 1, 0), 0.012) for x in (-0.14, 0.14) for z in (-0.14, 0.14)])

    # Mirrors on long arms, handles, filler
    body.add("paint", rbox((0.12, 0.22, 0.07), 0.028, (1.015, 1.33, -0.92)), both=True)
    body.add("chrome", rbox((0.095, 0.195, 0.01), 0.004, (1.015, 1.33, -0.884)), both=True)
    body.add("steel_dark", tube([(0.86, 1.22, -0.90), (1.00, 1.27, -0.92)], 0.011, 6), tube([(0.82, 1.42, -0.80), (1.00, 1.39, -0.92)], 0.011, 6), both=True)
    for z in (-0.32, 0.40):
        for p, n in on_body(sh, [(z, 0.56)]):
            body.add("black", rbox((0.03, 0.026, 0.15), 0.008, tuple(p + n * 0.012)), both=True)

    # Under the bonnet
    eng = Part()
    inline_four(eng, (0, 0.74, -1.58), 1.0)
    eng.add("steel_dark", rbox((0.92, 0.42, 0.04), 0.01, (0, 0.72, -1.90)))
    eng.add("black", rbox((0.18, 0.19, 0.26), 0.012, (0.52, 0.90, -1.56)), rbox((0.20, 0.13, 0.26), 0.03, (-0.52, 0.92, -1.50)))
    eng.add("rubber", tube(fillet([(-0.50, 0.94, -1.62), (-0.42, 0.92, -1.80), (-0.16, 0.96, -1.80)], 0.08), 0.034, 8))
    body.add("steel_dark", rbox((1.50, 0.74, 0.03), 0.01, (0, 0.80, -1.20)), rbox((1.44, 0.03, 0.86), 0.01, (0, 0.42, -1.60)))
    for sg in (1, -1):
        body.add("steel_dark", rbox((0.03, 0.44, 0.76), 0.01, (0.65 * sg, 0.68, -1.58)), rbox((0.08, 0.12, 4.0), 0.015, (0.42 * sg, 0.36, 0.10)), rbox((0.12, 0.05, 1.70), 0.02, (0.89 * sg, 0.31, -0.02)))
    body.add("black", rbox((1.70, 0.03, 1.40), 0.01, (0, 0.40, -0.52)), rbox((1.60, 0.03, 2.1), 0.01, (0, 0.47, 1.10)))
    body.add("steel_dark", drum(0.05, 1.3, 10).move(0, R, RZ), drum(0.12, 0.22, 14, 0.05).move(0, R, RZ), drum(0.045, 1.3, 8).move(0, R, FZ))

    # Cab
    body.add("black", rbox((1.62, 0.20, 0.34), 0.05, (0, 1.10, -0.98)))
    seat(body, (0.40, 0.84, -0.28)), seat(body, (-0.40, 0.84, -0.28))
    steering(body, (-0.40, 1.20, -0.72), 50), driver(body, (-0.40, 0.80, -0.30), (-0.40, 1.20, -0.72), "red")

    # Side armour: planks and a cut sheet between steel straps
    sides = []
    for sg in (1, -1):
        pt = Part(vec(0.96 * sg, 0.60, 0.0))
        for k, y in enumerate((0.425, 0.585, 0.745)):
            pt.add("wood", plank((0.034, 0.148, 1.66 - 0.05 * (k % 2)), (0.958 + 0.004 * k, y, -0.02 + 0.02 * k), 60 + k + (3 if sg < 0 else 0)))
        for z in (-0.66, 0.0, 0.64):
            pt.add("steel_dark", rbox((0.012, 0.52, 0.075), 0.004, (0.988, 0.585, z)))
            for y in (0.40, 0.45, 0.56, 0.61, 0.72, 0.77):
                pt.add("steel_dark", bolt((0.994, y, z), (1, 0, 0), 0.012))
        sheet = plate([(-0.24, -0.15), (0.25, -0.17), (0.27, 0.12), (0.10, 0.17), (-0.22, 0.14)], 0.006)
        pt.add("steel_raw", sheet.turn("y", 90).move(0.992, 0.60, 0.33))
        for z, y in ((0.12, 0.47), (0.54, 0.46), (0.53, 0.73), (0.13, 0.72)):
            pt.add("steel_dark", rivet((0.995, y, z), (1, 0, 0), 0.012))
        if sg < 0:
            pt.items = [(k, m.mirror()) for k, m in pt.items]
        sides.append(pt)
    r = wheel(R, 0.27, 0.215, "road", "disc")
    return {"body": body, "bonnet": bonnet, "boot": boot, "engine": eng, "side_r": sides[0], "side_l": sides[1], **hubs(r, R, HT, FZ, RZ)}


def _box(u, v, u0, u1, v0, v1, k=0.05):
    """1 inside a rectangle, easing to 0 round its edge."""
    s = lambda x, a: np.clip((x - a) / k, 0, 1)  # noqa: E731
    return s(u, u0) * s(u1, u) * s(v, v0) * s(v1, v)
