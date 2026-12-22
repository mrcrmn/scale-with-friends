"""Wald und Wiese: Zeltlager, Hochsitz, Bienenstöcke, Picknick, Heu, Vogelscheuche, Wegweiser, Pilze, Wild, Rackhenge."""

from outdoor_shapes import *
from swf_lib import cut
from tech_parts import block, slab, soften


# --- Zeltlager --------------------------------------------------------------------------------

def tent():
    """Firstzelt, 2,3 × 2,7 m, Eingang vorn offen, Schlafsack drin."""
    p = Model("tent")
    w, h, back, front = 1.12, 1.52, 1.35, -1.30
    zs = [front - 0.10, -0.75, -0.10, 0.60, back]
    top = [h + 0.03, h - 0.055, h - 0.085, h - 0.055, h]

    def side(s, z, y, off=0.0):
        """Vom First zum Boden, leicht nach innen gespannt."""
        out = []
        for k in range(6):
            t = k / 5
            x = w * t - 0.10 * math.sin(math.pi * t)
            out.append((s * (x + off), y * (1 - t) - 0.02 * t, z))
        return out

    for s in (-1, 1):
        rows = [side(s, z, y) for z, y in zip(zs, top)]
        sheet(p, rows, 0.024, "tint")
    wall = [[(x * (1 - t) * w * 0.985, t * (h - 0.03) + 0.005, back - 0.012) for x in (-1, -0.5, 0, 0.5, 1)] for t in (0, 0.33, 0.66, 0.98)]
    sheet(p, wall, 0.018, "white")
    for s in (-1, 1):                                                          # Eingang: Bahnen aufgeschlagen
        flap = [[(s * (w * (1 - t) * 0.97), t * h * 0.96, front + 0.01 - 0.0 * t), (s * (w * (1 - t) * 0.80 + 0.03), t * h * 0.96, front - 0.24 * (1 - t) - 0.02),
                 (s * (w * (1 - t) * 0.93 + 0.12), t * h * 0.96, front - 0.40 * (1 - t) - 0.02)] for t in (0.0, 0.3, 0.6, 0.95)]
        sheet(p, flap, 0.018, "white")
    p.box((0, 0.012, 0.02), (2.06, 0.05, 2.56), "ink", 0.01, seg=1)
    p.rod((0, 0.0, front - 0.05), (0, h + 0.10, front - 0.05), 0.022, "wood", 8, 0.0)
    p.box((0, h * 0.5, back - 0.05), (0.045, h, 0.045), "wood", 0.0)
    limb(p, [(0.42, 0.13, -0.70), (0.42, 0.15, 0.20), (0.42, 0.13, 1.02)], [(0.30, 0.10), (0.32, 0.13), (0.24, 0.09)], "blink", 12, 3)
    p.box((0.42, 0.17, 0.98), (0.44, 0.14, 0.28), "white", 0.055)
    for x, z in ((-1.55, -1.15), (1.55, -1.15), (-1.55, 1.15), (1.55, 1.15)):   # Abspannleinen
        s = 1 if x > 0 else -1
        p.rod((s * 0.56, 0.72, z * 0.86), (x, 0.02, z * 1.10), 0.008, "od_bone", 4, 0.0)
        p.rod((x + s * 0.03, 0.09, z * 1.10), (x - s * 0.04, -0.12, z * 1.10), 0.016, "steel", 6, 0.0)
    for z in (front - 1.05, back + 0.95):
        p.rod((0, h + 0.02, front - 0.05 if z < 0 else back - 0.02), (0, 0.02, z), 0.008, "od_bone", 4, 0.0)
        p.rod((0, 0.09, z), (0, -0.12, z), 0.016, "steel", 6, 0.0)
    p.build()


def tent_dome():
    """Kuppelzelt mit gekreuztem Gestänge, Eingang halb aufgerollt."""
    p = Model("tent_dome")
    a, h, b = 1.25, 1.32, 1.15

    def skin(az, el, out=0.0):
        d = Vector((math.cos(az) * math.cos(el), 0, math.sin(az) * math.cos(el)))
        lift = math.sin(el) ** 0.92 if el > 0 else 0.0
        q = Vector((d.x * a, lift * h, d.z * b))
        n = Vector((d.x / a, math.sin(el) / h, d.z / b)).normalized()
        return q + n * out

    seg, lev = 24, 7
    rows = [[skin(k * math.tau / seg, (math.pi / 2) * j / lev) for k in range(seg)] for j in range(lev)]
    bm = bmesh.new()
    vs = [[bm.verts.new(q) for q in r] for r in rows]
    tip = bm.verts.new((0, h, 0))
    tint, white = lib.MATS.index("tint"), lib.MATS.index("white")
    for j in range(lev - 1):
        for k in range(seg):
            f = bm.faces.new((vs[j][k], vs[j][(k + 1) % seg], vs[j + 1][(k + 1) % seg], vs[j + 1][k]))
            f.material_index = white if j >= 4 else tint
    for k in range(seg):
        bm.faces.new((vs[-1][k], vs[-1][(k + 1) % seg], tip)).material_index = white
    bm.faces.new(vs[0]).material_index = tint
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm)
    for t in (math.pi / 4, 3 * math.pi / 4):                                   # Gestänge
        arc = [skin(t, math.pi / 2 * k / 7, 0.018) for k in range(8)] + [skin(t + math.pi, math.pi / 2 * k / 7, 0.018) for k in range(6, -1, -1)]
        p.tube(arc, 0.020, "ink", 6)
    # Eingang: dunkle Öffnung, Saum, aufgerollte Tür
    door = []
    for k in range(15):
        u = math.pi * k / 14
        door.append((-math.pi / 2 + 0.44 * math.cos(u), 0.05 + 0.80 * math.sin(u) ** 0.8))
    bm = bmesh.new()
    levels = [[bm.verts.new(skin(-math.pi / 2 + (x + math.pi / 2) * t, 0.05 + (y - 0.05) * t, 0.012)) for x, y in door] for t in (1.0, 0.75, 0.5, 0.25)]
    for one, two in zip(levels, levels[1:]):
        for k in range(len(door) - 1):
            bm.faces.new((one[k], one[k + 1], two[k + 1], two[k]))
    bm.faces.new(levels[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.z for f in bm.faces) > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm, "ink")
    p.tube([skin(x, y, 0.016) for x, y in door], 0.020, "white", 6)
    limb(p, [skin(-math.pi / 2 - 0.34, 0.80, 0.05), skin(-math.pi / 2, 0.93, 0.07), skin(-math.pi / 2 + 0.34, 0.80, 0.05)], [0.040, 0.055, 0.040], "tint", 8, 3)
    p.box((0, 0.012, -b - 0.30), (0.86, 0.04, 0.50), "ink", 0.012, seg=1)      # Matte mit Schuhen
    for s in (-1, 1):
        limb(p, [(s * 0.10 + 0.12, 0.075, -b - 0.22), (s * 0.10 + 0.12, 0.070, -b - 0.42)], [(0.050, 0.055), (0.048, 0.040)], "od_red", 8, 1)
    p.build()


def campfire():
    """Feuerstelle: Steinkreis, Scheite, Dreibein mit Kessel. Glut und Flamme sind eigene Modelle."""
    p = Model("campfire")
    n = 11
    for k in range(n):
        a = k * math.tau / n + 0.1 * math.sin(k * 5.0)
        s = 0.135 + 0.028 * math.sin(k * 2.9)
        stone(p, (math.cos(a) * 0.60, 0.055, math.sin(a) * 0.60), (s, s * 0.80, s * 0.95), "concrete" if k % 3 else "od_plank", k, 1, 0.14)
    lathe_y(p, [(-0.05, 0.0), (-0.05, 0.56), (0.035, 0.52), (0.055, 0.30), (0.06, 0.0)], "od_scorch", (0, 0, 0), 14)
    for k in range(5):
        a = k * math.tau / 5 + 0.3
        limb(p, [(math.cos(a) * 0.42, 0.075, math.sin(a) * 0.42), (math.cos(a + 0.35) * 0.06, 0.32, math.sin(a + 0.35) * 0.06)], [0.055, 0.045], "bark", 7, 1, cap=1)
        limb(p, [(math.cos(a + 0.35) * 0.075, 0.305, math.sin(a + 0.35) * 0.075), (math.cos(a + 0.35) * 0.035, 0.345, math.sin(a + 0.35) * 0.035)], [0.049, 0.047], "ink", 7, 1, cap=1)
    apex = Vector((0, 1.42, 0))
    for k in range(3):
        a = k * math.tau / 3 + 0.55
        foot = Vector((math.cos(a) * 0.82, -0.08, math.sin(a) * 0.82))
        p.rod(foot, apex + (apex - foot) * 0.10, 0.021, "wood", 7, 0.0)
    p.torus((0, 1.42, 0), 0.045, 0.016, "tape", "y", 10, 5)
    p.rod((0, 1.42, 0), (0, 0.93, 0), 0.008, "ink", 5, 0.0)
    lathe_y(p, [(0.62, 0.0), (0.62, 0.11), (0.66, 0.150), (0.74, 0.160), (0.81, 0.125), (0.835, 0.130), (0.845, 0.10), (0.875, 0.035), (0.905, 0.028), (0.91, 0.0)], "od_blue", (0, 0, 0), 16)
    limb(p, [(0.14, 0.70, 0), (0.21, 0.755, 0), (0.235, 0.80, 0)], [0.028, 0.020, 0.017], "od_blue", 7, 2, ref=Z)
    p.tube(spline([(-0.12, 0.80, 0), (-0.13, 0.92, 0), (0, 0.98, 0), (0.13, 0.92, 0), (0.12, 0.80, 0)], 3), 0.010, "ink", 5)
    p.build()

    q = Model("embers")                                                        # Glut: leuchtet am Abend
    rng = random.Random(4)
    for k in range(12):
        a, r = rng.uniform(0, math.tau), rng.uniform(0.04, 0.33)
        stone(q, (math.cos(a) * r, 0.075, math.sin(a) * r), (0.055, 0.038, 0.050), "od_ember", k + 30, 1, 0.2)
    q.build()

    q = Model("flame")                                                         # Flamme: flackert über die Höhe
    for k in range(8):
        inner = k % 2 == 1
        a, r, s = k * math.tau / 8, 0.115 if inner else 0.07, (0.95, 0.42, 0.62, 0.36, 0.80, 0.45, 0.55, 0.38)[k]
        x, z = math.cos(a) * r, math.sin(a) * r
        limb(q, [(x, 0.09, z), (x * 1.25, 0.09 + 0.17 * s, z * 1.25), (x * 0.9, 0.09 + 0.40 * s, z * 0.9), (x * 1.1, 0.09 + 0.64 * s, z * 1.1)],
             [0.07 * s, 0.115 * s, 0.065 * s, 0.010 * s], "od_flame" if inner else "od_ember", 7, 2, cap=1)
    q.build()


def log_bench():
    """Halber Stamm auf zwei Klötzen."""
    p = Model("log_bench")
    prof = [(math.cos(math.pi + math.pi * k / 8) * 0.20, 0.415 + math.sin(math.pi + math.pi * k / 8) * 0.17) for k in range(9)]
    p.merge(lib.prism(prof, Z, Y, X, -0.88, 0.88), "bark")
    p.box((0, 0.418, 0), (1.765, 0.020, 0.385), "wood", 0.006, seg=1)
    for s in (-1, 1):
        p.cyl((s * 0.885, 0.352, 0), 0.105, 0.006, "wood", "x", seg=12, r=0.0)
        p.cyl((s * 0.56, 0.10, 0), 0.155, 0.40, "bark", "y", seg=11, r=0.02)
    p.build()


# --- Wald -------------------------------------------------------------------------------------

def lookout():
    """Hochsitz: Kanzel auf vier schrägen Stangen, Leiter vorn, Pultdach."""
    p = Model("lookout")
    y0 = 2.75
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rod((sx * 0.98, -0.35, sz * 0.95), (sx * 0.60, y0 + 1.72 - 0.10 * sz, sz * 0.58), 0.062, "bark", 9, 0.01)
    for sx in (-1, 1):                                                         # Kreuzstreben
        p.rod((sx * 0.94, 0.25, -0.90), (sx * 0.71, 1.95, 0.70), 0.040, "bark", 7, 0.0)
        p.rod((sx * 0.90, 0.25, 0.90), (sx * 0.75, 1.95, -0.70), 0.040, "bark", 7, 0.0)
    p.rod((-0.94, 0.30, 0.92), (0.72, 1.95, 0.72), 0.040, "bark", 7, 0.0)
    p.rod((0.94, 0.30, 0.96), (-0.72, 1.95, 0.76), 0.040, "bark", 7, 0.0)
    for z in (-0.70, 0.70):
        p.rod((-0.86, y0 - 0.10, z), (0.86, y0 - 0.10, z), 0.055, "bark", 8, 0.01)
    for k in range(6):
        plank(p, (0, y0 - 0.02, -0.70 + k * 0.28), (1.62, 0.06, 0.262), "od_plank", k)
    for side, yaw in (((0, 0.74), 0.0), ((-0.75, 0.0), math.pi / 2), ((0.75, 0.0), math.pi / 2)):       # Brüstung
        for k in range(3):
            plank(p, (side[0], y0 + 0.17 + k * 0.265, side[1]), (1.54, 0.245, 0.045), "wood" if k % 2 else "od_plank", 9 + k, rot=(0, yaw, 0))
    for k in range(3):
        plank(p, (0.36, y0 + 0.17 + k * 0.265, -0.74), (0.80, 0.245, 0.045), "wood" if k % 2 else "od_plank", 19 + k)
    p.box((0.10, y0 + 0.42, 0.42), (1.30, 0.05, 0.32), "wood", 0.012, seg=1)
    roof = [(-1.02, y0 + 1.90), (1.02, y0 + 1.62), (1.02, y0 + 1.555), (-1.02, y0 + 1.835)]
    p.merge(lib.prism(roof, Z, Y, X, -0.98, 0.98), "od_moss")
    for k in range(5):
        p.box((-0.80 + k * 0.40, y0 + 1.79, 0), (0.05, 0.045, 2.06), "bark", 0.012, rot=(0.137, 0, 0), seg=1)
    for s in (-1, 1):                                                          # Leiter
        p.rod((-0.36 + s * 0.23, -0.20, -1.75), (-0.36 + s * 0.23, y0 + 0.75, -0.76), 0.034, "wood", 7, 0.0)
    for k in range(9):
        t = (k + 0.8) / 9.6
        p.rod((-0.60, -0.20 + t * (y0 + 0.20), -1.75 + t * 0.73), (-0.12, -0.20 + t * (y0 + 0.20), -1.75 + t * 0.73), 0.025, "wood", 6, 0.0)
    p.build()


def beehive():
    """Bienenstock aus Zargen mit Flugloch und Blechdeckel, vorn das Anflugbrett."""
    p = Model("beehive")
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * 0.20, 0.10, sz * 0.18), (0.07, 0.46, 0.07), "bark", 0.012, seg=1)
    p.box((0, 0.345, -0.05), (0.56, 0.05, 0.62), "bark", 0.014, seg=1)
    y = 0.37
    for k, h in enumerate((0.26, 0.26, 0.18)):
        p.box((0, y + h / 2, 0), (0.52, h - 0.010, 0.46), "tint" if k != 1 else "white", 0.022)
        for s in (-1, 1):
            p.box((s * 0.2615, y + h * 0.62, 0), (0.010, 0.030, 0.13), "ink", 0.0)
        y += h
    p.box((0, 0.405, -0.232), (0.28, 0.030, 0.010), "ink", 0.0)
    p.box((0, y + 0.030, 0), (0.59, 0.075, 0.53), "steel", 0.022)
    stone(p, (0.05, y + 0.105, 0.03), (0.115, 0.060, 0.090), "concrete", 5, 2, 0.12)
    p.build()


def picnic():
    """Picknickdecke: Karos, Korb, Laptop, Thermoskanne, Brot. Auch in der Pause wird deployt."""
    p = Model("picnic")
    nx, nz = 10, 8
    grid = []
    for i in range(nz + 1):
        row = []
        for j in range(nx + 1):
            x, z = -1.10 + j * 0.22, -0.88 + i * 0.22
            lift = max(0.0, 2.2 - (nx - j) - i) / 2.2                             # eine Ecke hebt sich
            row.append((x - 0.09 * lift, 0.045 + 0.010 * math.sin(i * 1.3 + j * 0.9) + 0.13 * lift ** 1.5, z + 0.09 * lift))
        grid.append(row)
    sheet(p, grid, 0.030, "tint", edge="white", mats=lambda i, j: "tint" if (i + j) % 2 else "white")
    # Korb
    with p.placed(move((-0.62, 0.06, 0.38), yaw=0.35)) as q:
        q.loft([[(math.copysign(1, math.cos(a)) * abs(math.cos(a)) ** 0.5 * 0.29 * s, y, math.copysign(1, math.sin(a)) * abs(math.sin(a)) ** 0.5 * 0.19 * s)
                 for a in [k * math.tau / 20 for k in range(20)]] for y, s in ((0.0, 0.86), (0.05, 0.92), (0.24, 1.0), (0.27, 1.04), (0.29, 1.0))], "wood")
        for k in range(3):
            q.tube([(math.copysign(1, math.cos(a)) * abs(math.cos(a)) ** 0.5 * 0.29 * s, y, math.copysign(1, math.sin(a)) * abs(math.sin(a)) ** 0.5 * 0.19 * s)
                    for y, s in ((0.06 + k * 0.075, 0.955 + k * 0.026),) for a in [m * math.tau / 20 for m in range(21)]], 0.014, "bark", 5)
        q.box((0.0, 0.305, 0.0), (0.54, 0.030, 0.35), "od_bone", 0.012, seg=1)
        q.tube(spline([(0, 0.24, -0.20), (0, 0.46, -0.16), (0, 0.54, 0), (0, 0.46, 0.16), (0, 0.24, 0.20)], 4), 0.020, "bark", 7)
        limb(q, [(0.20, 0.28, 0.06), (0.36, 0.40, 0.10), (0.46, 0.49, 0.12)], [0.045, 0.050, 0.032], "od_straw", 9, 2, ref=Z)          # Baguette
    # Laptop
    with p.placed(move((0.42, 0.062, -0.12), yaw=-0.5)) as q:
        q.box((0, 0.012, 0), (0.38, 0.022, 0.26), "steel", 0.008, seg=1)
        q.box((0, 0.024, 0.015), (0.32, 0.004, 0.13), "ink", 0.0)
        with q.placed(move((0, 0.024, 0.128), pitch=0.30)) as s:
            s.box((0, 0.125, 0), (0.38, 0.25, 0.016), "steel", 0.007, seg=1)
            s.box((0, 0.125, -0.0088), (0.345, 0.215, 0.003), "od_solar", 0.0)
            for k, w in enumerate((0.20, 0.14, 0.22, 0.10)):
                s.box((-0.15 + w / 2, 0.195 - k * 0.040, -0.0108), (w, 0.012, 0.002), "led" if k == 2 else "white", 0.0)
    lathe_y(p, [(0.0, 0.0), (0.0, 0.050), (0.23, 0.050), (0.245, 0.040), (0.25, 0.043), (0.31, 0.043), (0.315, 0.0)], "od_green", (0.88, 0.055, 0.45), 14)
    for x, z in ((0.02, 0.38), (0.10, -0.55)):                                 # Teller mit Broten
        lathe_y(p, [(0.0, 0.0), (0.0, 0.075), (0.016, 0.125), (0.020, 0.125), (0.010, 0.070), (0.010, 0.0)], "white", (x, 0.060, z), 16)
        with p.placed(move((x, 0.080, z), yaw=x * 5)) as q:
            for k, (mat, h) in enumerate((("od_straw", 0.022), ("od_red", 0.010), ("od_moss", 0.010), ("od_straw", 0.022))):
                q.merge(lib.prism([(-0.075, -0.05), (0.075, -0.05), (0.0, 0.075)], X, Z, Y, sum((0.022, 0.010, 0.010, 0.022)[:k]), sum((0.022, 0.010, 0.010, 0.022)[:k + 1])), mat)
    egg(p, (0.36, 0.100, 0.46), (0.045, 0.043, 0.045), "od_red", 10, 7)
    egg(p, (0.45, 0.100, 0.40), (0.045, 0.043, 0.045), "od_moss", 10, 7)
    p.build()


# --- Wiese ------------------------------------------------------------------------------------

def hay_round():
    """Rundballen, liegt auf der Seite: gepresste Lagen, Netz, Spirale an den Stirnseiten."""
    p = Model("hay_round")
    r, w = 0.68, 1.22
    prof = [(-w / 2, 0.0), (-w / 2, r * 0.90), (-w / 2 + 0.05, r * 0.985)]
    for x in (-0.36, 0.0, 0.36):                                               # Schnüre drücken Rillen
        prof += [(x - 0.10, r), (x - 0.016, r * 0.975), (x + 0.016, r * 0.975), (x + 0.10, r)]
    prof += [(w / 2 - 0.05, r * 0.985), (w / 2, r * 0.90), (w / 2, 0.0)]
    p.turned(prof, "od_straw", (0, r - 0.05, 0), "x", 22)
    for s in (-1, 1):
        pts = []
        for k in range(37):
            a, q = k * math.tau / 11, r * (0.08 + 0.78 * k / 36)
            pts.append((s * (w / 2 + 0.002), r - 0.05 + math.sin(a) * q, math.cos(a) * q))
        p.tube(pts, 0.014, "od_plank", 3)
    for x in (-0.36, 0.0, 0.36):
        p.turned([(x - 0.013, r * 0.97), (x + 0.013, r * 0.97), (x, r * 0.996)], "od_bone", (0, r - 0.05, 0), "x", 22)
    rng = random.Random(3)
    for k in range(9):                                                         # abstehende Halme am Boden
        a = rng.uniform(-0.8, 0.8)
        z = rng.choice((-1, 1)) * rng.uniform(0.35, 0.60)
        p.rod((a, 0.01, z), (a + rng.uniform(-0.2, 0.2), rng.uniform(0.02, 0.09), z + rng.uniform(-0.15, 0.15)), 0.010, "od_straw", 4, 0.0)
    p.build()


def scarecrow():
    """Vogelscheuche mit VR-Brille und Namensschild. Auf dem Arm sitzt eine unbeeindruckte Krähe."""
    p = Model("scarecrow")
    p.box((0, 0.75, 0.05), (0.09, 2.10, 0.09), "bark", 0.015, seg=1)
    p.box((0, 1.42, 0.05), (2.02, 0.075, 0.075), "bark", 0.015, rot=(0, 0, 0.035), seg=1)
    # Kapuzenpulli
    limb(p, [(0, 0.80, 0), (0, 1.02, 0), (0, 1.32, 0.01), (0, 1.50, 0.02)], [(0.30, 0.215), (0.285, 0.205), (0.275, 0.18), (0.15, 0.12)], "tint", 14, 3, cap=1)
    for s in (-1, 1):
        dy = s * 0.035
        limb(p, [(s * 0.18, 1.41 + dy * 0.2, 0.02), (s * 0.50, 1.38 + dy * 0.5, 0.03), (s * 0.80, 1.36 + dy * 0.8, 0.04)], [(0.125, 0.105), (0.115, 0.10), (0.135, 0.12)], "tint", 10, 2, ref=Y, cap=1)
        for k in range(8):                                                     # Stroh aus den Ärmeln
            a = k * math.tau / 8
            p.rod((s * 0.82, 1.365 + dy + math.cos(a) * 0.05, 0.045 + math.sin(a) * 0.05), (s * (1.02 + 0.03 * math.sin(k * 3)), 1.34 + dy + math.cos(a) * 0.13, 0.045 + math.sin(a) * 0.12), 0.013, "od_straw", 4, 0.0)
    for k in range(13):
        a = k * math.tau / 13
        p.rod((math.cos(a) * 0.23, 0.76, math.sin(a) * 0.16), (math.cos(a) * 0.31, 0.50 + 0.05 * math.sin(k * 2.2), math.sin(a) * 0.23), 0.014, "od_straw", 4, 0.0)
    p.box((0.05, 1.00, -0.205), (0.28, 0.15, 0.030), "tint", 0.014, rot=(0.06, 0, 0), seg=1)     # Bauchtasche
    p.box((-0.12, 1.15, -0.205), (0.11, 0.10, 0.014), "od_red", 0.004, rot=(0.08, 0, 0.15), seg=1)   # Flicken
    p.tube(spline([(-0.12, 1.50, -0.09), (-0.05, 1.33, -0.195), (0.06, 1.20, -0.215)], 3), 0.010, "od_blue", 5)
    p.tube(spline([(0.13, 1.50, -0.09), (0.11, 1.33, -0.19), (0.07, 1.20, -0.215)], 3), 0.010, "od_blue", 5)
    p.box((0.065, 1.13, -0.222), (0.115, 0.15, 0.012), "white", 0.005, rot=(0.08, 0, -0.08), seg=1)   # Ausweis
    p.box((0.055, 1.15, -0.2305), (0.045, 0.050, 0.003), "blink", 0.0, rot=(0.08, 0, -0.08))
    # Sackkopf mit Naht-Lächeln
    egg(p, (0, 1.74, 0.0), (0.205, 0.235, 0.20), "card", 14, 9, top=0.9)
    p.tube([(math.cos(a) * 0.115, 1.505, math.sin(a) * 0.115 + 0.01) for a in [k * math.tau / 12 for k in range(13)]], 0.022, "tape", 5)
    smile = [(math.sin(t) * 0.12, 1.655 - math.cos(t) * 0.045 + 0.02, -0.180 + 0.045 * abs(t) ** 2) for t in [-1.1 + 0.22 * k for k in range(11)]]
    p.tube(smile, 0.008, "ink", 4)
    for k in range(1, 10, 2):
        x, y, z = smile[k]
        p.box((x, y, z - 0.002), (0.008, 0.040, 0.012), "ink", 0.0)
    # VR-Brille
    p.box((0, 1.795, -0.185), (0.34, 0.155, 0.13), "white", 0.045, seg=3)
    p.box((0, 1.795, -0.246), (0.27, 0.095, 0.022), "ink", 0.010, seg=1)
    p.box((0.095, 1.820, -0.2575), (0.045, 0.014, 0.002), "led", 0.0)
    p.tube([(math.cos(a) * 0.212, 1.80, math.sin(a) * 0.205) for a in [-0.25 + k * (math.pi + 0.5) / 10 for k in range(11)]], 0.024, "ink", 6)
    # Strohhut
    with p.placed(move((0, 1.90, 0.02), pitch=0.10, roll=0.08)) as q:
        lathe_y(q, [(0.03, 0.0), (0.0, 0.36), (0.018, 0.375), (0.045, 0.20), (0.16, 0.165), (0.205, 0.12), (0.215, 0.0)], "od_straw", (0, 0, 0), 20)
        lathe_y(q, [(0.045, 0.200), (0.045, 0.206), (0.10, 0.190), (0.10, 0.180)], "od_red", (0, 0, 0), 20)
    # Krähe
    with p.placed(move((-0.80, 1.50, 0.05), yaw=0.55)) as q:
        limb(q, [(0, 0.09, 0.12), (0, 0.11, 0.0), (0, 0.18, -0.09)], [(0.052, 0.045), (0.078, 0.075), (0.055, 0.055)], "ink", 10, 3)
        egg(q, (0, 0.245, -0.115), (0.058, 0.055, 0.062), "ink", 10, 7)
        limb(q, [(0, 0.240, -0.165), (0, 0.225, -0.235)], [(0.022, 0.020), (0.007, 0.007)], "steel", 6, 1)
        limb(q, [(0, 0.09, 0.14), (0, 0.045, 0.27)], [(0.045, 0.018), (0.040, 0.010)], "ink", 7, 1)
        for s in (-1, 1):
            egg(q, (s * 0.046, 0.260, -0.140), (0.012, 0.015, 0.012), "white", 6, 4)
            q.rod((s * 0.025, 0.05, 0.0), (s * 0.025, -0.05, 0.0), 0.007, "blink", 4, 0.0)
    p.build()


def trail_post():
    """Pfosten des Wanderwegweisers mit Dächlein und Wegmarke."""
    p = Model("trail_post")
    p.box((0, 1.02, 0), (0.13, 2.74, 0.13), "bark", 0.022, seg=1)
    for s in (-1, 1):
        p.box((s * 0.105, 2.445, 0), (0.27, 0.035, 0.34), "od_moss", 0.012, rot=(0, 0, -s * 0.62), seg=1)
    p.box((0, 0.98, -0.068), (0.10, 0.10, 0.008), "white", 0.0)
    p.box((0, 0.98, -0.0725), (0.10, 0.034, 0.006), "od_red", 0.0)
    for k, s in enumerate((0.20, 0.16, 0.12)):                                 # Steinmännchen am Fuß
        stone(p, (0.36, 0.06 + sum((0.0, 0.17, 0.29)[k:k + 1]), -0.10), (s, s * 0.52, s * 0.9), "concrete", 21 + k, 2, 0.12)
    p.build()


def trail_board():
    """Pfeilbrett, zeigt nach -Z; Vorder- und Rückseite für Text frei. Ursprung am Pfosten."""
    p = Model("trail_board")
    poly = [(0.10, -0.11), (0.10, 0.11), (-1.22, 0.11), (-1.40, 0.0), (-1.22, -0.11)]
    p.merge(lib.prism(lib.rounded(poly, 0.015, 2), Z, Y, X, 0.068, 0.105), "wood")
    p.merge(lib.prism(lib.rounded([(-1.225, 0.093), (-1.372, 0.0), (-1.225, -0.093)], 0.0), Z, Y, X, 0.066, 0.107), "tape")
    for y in (-0.055, 0.055):
        p.cyl((0.108, y, 0.0), 0.016, 0.010, "steel", "x", seg=8, r=0.0)
    p.build()


def notice():
    """Infotafel mit zwei Pfosten und Dächlein, Kopfstreifen in „tint“; Schrift kommt im Spiel dazu."""
    p = Model("notice")
    for s in (-1, 1):
        p.box((s * 0.66, 0.78, 0), (0.10, 2.16, 0.10), "bark", 0.018, seg=1)
    p.box((0, 1.28, -0.01), (1.30, 0.92, 0.05), "white", 0.014, seg=1)
    p.box((0, 1.64, -0.037), (1.26, 0.17, 0.010), "tint", 0.0)
    for s in (-1, 1):
        p.box((0, 1.945, s * 0.110), (1.66, 0.035, 0.28), "od_moss", 0.012, rot=(s * 0.55, 0, 0), seg=1)
    p.build()


def stake_sign():
    """Handgemaltes Schild am Pflock, etwas schief. Tafel 0,96 × 0,56 m in „tint“, Mitte 0,92 m hoch."""
    p = Model("stake_sign")
    p.box((0, 0.46, 0.035), (0.07, 1.62, 0.05), "wood", 0.012, seg=1)
    p.box((0, 0.92, 0), (0.96, 0.56, 0.030), "tint", 0.012, seg=1)
    p.build()


def toadstool():
    """Fliegenpilz, 0,42 m hoch."""
    p = Model("toadstool")
    lathe_y(p, [(-0.06, 0.0), (-0.06, 0.070), (0.02, 0.066), (0.10, 0.046), (0.235, 0.040), (0.30, 0.052)], "od_bone", (0, 0, 0), 9)
    lathe_y(p, [(0.205, 0.042), (0.190, 0.080), (0.230, 0.042)], "white", (0, 0, 0), 9)
    lathe_y(p, [(0.285, 0.0), (0.266, 0.160), (0.268, 0.190), (0.315, 0.180), (0.365, 0.130), (0.400, 0.065), (0.410, 0.0)], "od_red", (0, 0, 0), 14)
    for a, el, r in ((0.3, 0.55, 0.026), (1.6, 0.35, 0.020), (2.5, 0.75, 0.024), (3.7, 0.45, 0.027), (4.7, 0.80, 0.018), (5.5, 0.35, 0.022), (0, 1.5, 0.026)):
        q = Vector((math.cos(a) * math.cos(el) * 0.188, 0.268 + math.sin(el) * 0.140, math.sin(a) * math.cos(el) * 0.188))
        egg(p, q, (r, r * 0.55, r), "white", 6, 4, rot=(0, -a, el - math.pi / 2))
    p.build()


def fallen_log():
    """Umgestürzter Stamm, 4,4 m: hohles Ende, Moos, Baumpilze, abgebrochene Äste."""
    p = Model("fallen_log")
    pts = [(-1.95, 0.30, 0.04), (-0.8, 0.29, -0.03), (0.6, 0.31, 0.03), (1.75, 0.335, 0.0)]
    limb(p, pts, [0.30, 0.325, 0.345, 0.385], "bark", 13, 3, ref=Y, cap=0, wobble=0.035, seed=2)
    for x, r, s in ((-1.955, 0.30, -1), (1.755, 0.385, 1)):                    # hohle Enden
        c = (x, 0.30 if s < 0 else 0.335, 0.04 if s < 0 else 0.0)
        p.turned([(-0.02, r * 0.985), (s * 0.07, r * 0.95), (s * 0.075, r * 0.74), (s * 0.004, r * 0.66)], "wood", c, "x", 13)
        p.cyl((c[0] + s * 0.004, c[1], c[2]), r * 0.70, 0.006, "od_scorch", "x", seg=13, r=0.0)
    for a, b, r in (((-0.55, 0.50, 0.06), (-0.72, 0.98, 0.22), 0.075), ((0.75, 0.42, -0.24), (0.95, 0.70, -0.72), 0.085), ((1.15, 0.55, 0.12), (1.22, 0.86, 0.26), 0.07)):
        limb(p, [a, Vector(a).lerp(Vector(b), 0.6) + Vector((0, 0.03, 0)), b], [r, r * 0.8, r * 0.62], "bark", 8, 2, cap=0)
        d = (Vector(b) - Vector(a)).normalized()
        p.rod(Vector(b) - d * 0.01, Vector(b) + d * 0.012, r * 0.55, "wood", 8, 0.0)
    for x, z, sx, sz, s in ((-0.95, 0.02, 0.52, 0.24, 1), (0.30, -0.04, 0.68, 0.27, 2), (1.35, 0.05, 0.30, 0.25, 3)):   # Moospolster
        stone(p, (x, 0.525 + 0.04 * (x + 1) / 2, z), (sx, 0.115, sz), "od_moss", s, 2, 0.14)
    for x, y, r in ((-1.30, 0.36, 0.13), (-1.14, 0.24, 0.10), (0.05, 0.40, 0.14), (0.24, 0.28, 0.11)):                 # Baumpilze vorn
        with p.placed(Matrix.Translation((x, y, -0.29))) as q:
            q.turned([(-0.020, 0.0), (-0.020, r * 0.75), (0.004, r), (0.022, r * 0.86), (0.034, 0.0)], "od_straw", (0, 0, 0), "y", 14)
    p.build()


# --- Wild -------------------------------------------------------------------------------------

def deer(name, stag):
    """Reh bzw. Hirsch, Blick nach vorn. Kopf mit Hals, Vorder- und Hinterläufe sind eigene Knoten."""
    p = Model(name)
    f = 1.12 if stag else 1.0
    limb(p, [(0, 0.80 * f, 0.44 * f), (0, 0.82 * f, 0.16 * f), (0, 0.80 * f, -0.16 * f), (0, 0.85 * f, -0.40 * f)],
         [(0.145 * f, 0.165 * f), (0.160 * f, 0.180 * f), (0.155 * f, 0.185 * f), (0.105 * f, 0.150 * f)], "od_fur", 14, 3, cap=3)
    limb(p, [(0, 0.735 * f, 0.36 * f), (0, 0.715 * f, 0.0), (0, 0.74 * f, -0.33 * f)], [(0.095 * f, 0.105 * f), (0.120 * f, 0.120 * f), (0.095 * f, 0.105 * f)], "od_bone", 12, 2)
    egg(p, (0, 0.850 * f, 0.560 * f), (0.075 * f, 0.090 * f, 0.055 * f), "white", 10, 7)
    limb(p, [(0, 0.915 * f, 0.555 * f), (0, 0.930 * f, 0.640 * f), (0, 0.865 * f, 0.690 * f)], [(0.040, 0.030), (0.036, 0.024), (0.014, 0.012)], "od_fur", 8, 2)
    for x, y, z in ((0.10, 0.955, 0.30), (-0.11, 0.945, 0.12), (0.12, 0.93, 0.02), (-0.10, 0.96, -0.12), (0.09, 0.955, -0.24), (-0.12, 0.92, 0.33)):
        egg(p, (x * f, y * f - 0.012, z * f), (0.022, 0.012, 0.026), "od_bone", 7, 4, rot=(0, 0, -x * 6))
    p.build(70)

    neck = (0, 0.93 * f, -0.42 * f)
    h = Model(name + "_head", origin=neck, parent=name)
    limb(h, [(0, 0.86 * f, -0.34 * f), (0, 1.03 * f, -0.49 * f), (0, 1.22 * f, -0.56 * f)], [(0.100 * f, 0.130 * f), (0.070 * f, 0.082 * f), (0.066 * f, 0.070 * f)], "od_fur", 12, 3)
    limb(h, [(0, 0.90 * f, -0.475 * f), (0, 1.05 * f, -0.560 * f)], [(0.058 * f, 0.022 * f), (0.044 * f, 0.022 * f)], "od_bone", 8, 1)
    limb(h, [(0, 1.290 * f, -0.545 * f), (0, 1.285 * f, -0.655 * f), (0, 1.240 * f, -0.770 * f)], [(0.102 * f, 0.100 * f), (0.086 * f, 0.082 * f), (0.047 * f, 0.043 * f)], "od_fur", 12, 3)
    limb(h, [(0, 1.222 * f, -0.700 * f), (0, 1.220 * f, -0.782 * f)], [(0.046 * f, 0.034 * f), (0.042 * f, 0.034 * f)], "od_bone", 10, 1)
    egg(h, (0, 1.258 * f, -0.812 * f), (0.027 * f, 0.021 * f, 0.018 * f), "ink", 8, 5)
    for s in (-1, 1):
        egg(h, (s * 0.084 * f, 1.315 * f, -0.640 * f), (0.018 * f, 0.033 * f, 0.031 * f), "ink", 9, 6)
        egg(h, (s * 0.0975 * f, 1.328 * f, -0.654 * f), (0.006 * f, 0.010 * f, 0.010 * f), "white", 5, 4)
        limb(h, [(s * 0.080 * f, 1.350 * f, -0.520 * f), (s * 0.180 * f, 1.430 * f, -0.490 * f), (s * 0.270 * f, 1.465 * f, -0.465 * f)],
             [(0.030 * f, 0.020 * f), (0.060 * f, 0.020 * f), (0.014 * f, 0.009 * f)], "od_fur", 8, 3, ref=Y)
        limb(h, [(s * 0.125 * f, 1.383 * f, -0.525 * f), (s * 0.190 * f, 1.435 * f, -0.510 * f)], [(0.024 * f, 0.008 * f), (0.030 * f, 0.008 * f)], "od_bone", 6, 1, ref=Y)
        if stag:
            horn = [(s * 0.045, 1.37 * f, -0.56 * f), (s * 0.13, 1.56 * f, -0.50 * f), (s * 0.27, 1.72 * f, -0.46 * f), (s * 0.30, 1.92 * f, -0.54 * f)]
            limb(h, horn, [0.026, 0.021, 0.017, 0.009], "od_bone", 7, 3)
            for a, b in ((1, (s * 0.10, 1.63 * f, -0.68 * f)), (2, (s * 0.24, 1.84 * f, -0.36 * f)), (2, (s * 0.40, 1.80 * f, -0.50 * f))):
                limb(h, [horn[a], Vector(horn[a]).lerp(Vector(b), 0.6), b], [0.018, 0.014, 0.007], "od_bone", 6, 2)
    h.build(70)

    for leg, z, knee, hoof in (("_front", -0.30, -0.33, -0.31), ("_rear", 0.38, 0.46, 0.42)):
        q = Model(name + leg, origin=(0, 0.74 * f, z * f), parent=name)
        for s in (-1, 1):
            x = s * 0.085 * f
            thigh = 0.075 if leg == "_rear" else 0.058
            limb(q, [(x, 0.76 * f, z * f), (x * 1.05, 0.42 * f, knee * f), (x * 1.05, 0.11 * f, hoof * f)], [(thigh * f * 0.8, thigh * f * 1.25), (0.032 * f, 0.036 * f), (0.023 * f, 0.024 * f)], "od_fur", 9, 3)
            limb(q, [(x * 1.05, 0.085 * f, hoof * f), (x * 1.05, 0.020 * f, (hoof - 0.02) * f)], [(0.028 * f, 0.030 * f), (0.034 * f, 0.042 * f)], "ink", 8, 1, cap=1)
        q.build(70)


# --- Rackhenge --------------------------------------------------------------------------------

def henge_rack():
    """Menhir in Form eines Serverschranks: verwitterte Einschübe, Moos, eine Leuchte glimmt noch."""
    p = Model("henge_rack")
    w, h, d = 1.16, 2.95, 0.66
    rng = random.Random(8)
    rows = []
    for y, s in ((-0.55, 1.06), (0.0, 1.05), (0.55, 1.02), (1.4, 0.995), (2.2, 0.985), (2.80, 0.955), (h, 0.88)):
        ring = []
        for x, z in ((-1, -1), (-0.5, -1.02), (0, -1.0), (0.5, -1.02), (1, -1), (1.02, 0), (1, 1), (0, 1.02), (-1, 1), (-1.02, 0)):
            j = 0.020
            c = 0.93 if abs(x) >= 1 and abs(z) >= 1 else 1.0
            ring.append((x * w / 2 * s * c + rng.uniform(-j, j), y + (rng.uniform(-0.03, 0.03) if y > 0 else 0), z * d / 2 * s * c + rng.uniform(-j, j)))
        rows.append(ring)
    p.loft(rows, "tint")
    front = -d / 2 - 0.004
    for k in range(6):                                                         # gemeißelte Einschübe
        y = 0.52 + k * 0.385
        p.box((0.0, y, front - 0.012), (0.90, 0.270, 0.075), "tint", 0.030, rot=(0.005, 0, rng.uniform(-0.012, 0.012)), seg=1)
        for i in range(4):
            p.box((-0.30 + i * 0.135, y, front - 0.050), (0.070, 0.150, 0.006), "od_scorch", 0.0)
        p.box((0.335, y + 0.045, front - 0.050), (0.055, 0.040, 0.006), "led" if k == 3 else "od_scorch", 0.0)
    for x, y, z, sx, sy, sz, s in ((-0.40, 2.86, 0.02, 0.26, 0.10, 0.27, 4), (0.46, 1.10, 0.10, 0.18, 0.30, 0.25, 5), (-0.50, 0.10, -0.10, 0.20, 0.26, 0.28, 6), (0.35, 0.02, -0.28, 0.30, 0.14, 0.16, 7)):
        stone(p, (x, y, z), (sx, sy, sz), "od_moss", s, 1, 0.16)
    p.build(40)


def henge_lintel():
    """Deckstein: ein flacher Server aus Stein, 3,2 m lang."""
    p = Model("henge_lintel")
    rng = random.Random(12)
    rows = []
    for x in (-1.60, -1.52, -0.8, 0.0, 0.8, 1.52, 1.60):
        e = 0.90 if abs(x) > 1.55 else 1.0
        rows.append([(x, 0.22 + (y * 0.22) * e + rng.uniform(-0.012, 0.012), z * 0.35 * e + rng.uniform(-0.012, 0.012))
                     for y, z in ((-1, -0.92), (0, -1), (1, -0.92), (1.02, 0), (1, 0.92), (0, 1), (-1, 0.92), (-1.0, 0))])
    p.loft(rows, "tint")
    for i in range(9):
        p.box((-1.15 + i * 0.26, 0.22, -0.352), (0.17, 0.23, 0.020), "od_scorch" if i % 4 != 3 else "tint", 0.005, seg=1)
    stone(p, (0.75, 0.435, 0.03), (0.52, 0.075, 0.28), "od_moss", 9, 1, 0.16)
    p.build(40)


def build():
    tent()
    tent_dome()
    campfire()
    log_bench()
    lookout()
    beehive()
    picnic()
    hay_round()
    lean(0.75, scarecrow)
    trail_post()
    trail_board()
    notice()
    stake_sign()
    lean(0.8, toadstool)
    fallen_log()
    lean(0.72, deer, "deer", False)
    lean(0.72, deer, "stag", True)
    henge_rack()
    henge_lintel()
