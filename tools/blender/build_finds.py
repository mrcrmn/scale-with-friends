"""Schatzsuche im Tal: Schaufel, Schaufelständer, Kreuz und Schild an der Grabstelle, Loch, Erdhaufen,
vergrabene Kiste und das alte Rack in der Wüste → assets/models/finds.glb.

Der Gegenstand „schaufel“ hat seinen Ursprung in der Mitte seines Maßes, alles andere steht mit dem
Ursprung auf dem Boden und schaut nach -Z. Pfosten reichen in die Erde, damit am Hang nichts schwebt.
„tint“ nimmt die Farbe des Bodens an. Aufgestellt von world/finds/find_site.gd.

    blender -b --factory-startup -P tools/blender/build_finds.py
"""

import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import outdoor_shapes

importlib.reload(outdoor_shapes)
from outdoor_shapes import *
from mathutils import noise
from swf_lib import cut
from tech_parts import block, soften

TAU = math.tau


# --- Schaufel ---------------------------------------------------------------------------------

LONG = 1.06                   # Gesamtlänge; data/tools/schaufel.tres nennt dasselbe Maß


def shovel():
    """Alter Spaten mit D-Griff: Eschenstiel, rot lackierter Griff, geflicktes Blatt. Spitze unten."""
    p = Model("schaufel")
    top, low = LONG / 2, -LONG / 2
    # Blatt: vorn hohl, unten spitz zulaufend, oben mit Trittkante
    rows = []
    n = 9
    for i in range(n):
        t = i / (n - 1)
        y = low + 0.315 * (1 - t)
        half = 0.105 * (0.93 + 0.07 * math.sin(math.pi * min(t * 1.4, 1.0)))
        if t > 0.55:
            half *= math.sqrt(max(1.0 - ((t - 0.55) / 0.45) ** 2.2, 0.0)) * 0.995 + 0.005
        rows.append([(x * half, y, 0.030 * (x * x) * -1 + 0.012 - 0.030 * math.sin(math.pi * t) * 0.5) for x in (-1, -0.72, -0.36, 0, 0.36, 0.72, 1)])
    sheet(p, rows, 0.007, "ind_zinc", "steel", mats=lambda i, j: "od_rust" if (i, j) in ((6, 1), (7, 2), (7, 3), (5, 5)) else "ind_zinc")
    for s in (-1, 1):                                                          # Trittkante
        p.box((s * 0.062, low + 0.318, -0.010), (0.078, 0.012, 0.034), "steel", 0.005, seg=1)
    # Tülle: läuft aus dem Blatt in den Stiel
    limb(p, [(0, low + 0.10, 0.012), (0, low + 0.22, 0.016), (0, low + 0.34, 0.010), (0, low + 0.47, 0.002)],
         [(0.010, 0.006), (0.020, 0.015), (0.0235, 0.0225), (0.0215, 0.0215)], "steel", 12, 3, cap=1)
    for y in (0.375, 0.43):
        p.cyl((0, low + y, -0.019), 0.0065, 0.010, "ind_rust", "z", seg=8, r=0.002)
    # Stiel mit Klebeband-Flicken
    limb(p, [(0, low + 0.44, 0.002), (0, -0.02, 0.0), (0, 0.22, 0.0), (0, top - 0.115, 0.0)], [0.0170, 0.0175, 0.0165, 0.0170], "wood", 12, 2, cap=0)
    for y, h, m in ((0.035, 0.050, "gas_yellow"), (0.090, 0.018, "gas_yellow")):
        p.cyl((0, y, 0), 0.0192, h, m, "y", seg=14, r=0.002)
    # D-Griff
    y = top - 0.115
    p.cyl((0, y - 0.004, 0), 0.0220, 0.050, "ind_red", "y", seg=14, r=0.006)
    for s in (-1, 1):
        limb(p, [(s * 0.004, y + 0.006, 0), (s * 0.034, y + 0.034, 0), (s * 0.054, y + 0.066, 0), (s * 0.056, y + 0.100, 0)],
             [(0.012, 0.012), (0.011, 0.0115), (0.0105, 0.011), (0.011, 0.012)], "ind_red", 9, 3, cap=1)
    p.cyl((0, top - 0.0165, 0), 0.0150, 0.112, "wood", "x", seg=14, r=0.004)
    p.build()


def stand():
    """Ständer für vier Schaufeln: zwei Pfosten, Querholz mit Kerben, Brett mit Platz für Schrift und Zettel."""
    p = Model("schaufelstand")
    for s in (-1, 1):
        plank(p, (s * 0.72, 0.62, 0.0), (0.085, 1.95, 0.085), "od_plank", 3 + s, rot=(0, 0, s * 0.012))
        egg(p, (s * 0.725, 1.60, 0.0), (0.050, 0.028, 0.050), "ind_red", 10, 6)
        plank(p, (s * 0.72, 0.10, -0.17), (0.07, 0.075, 0.52), "wood", 7 + s, rot=(0.02, 0, 0))
    # Querholz mit vier Kerben: zwei Leisten, dazwischen Zapfen
    plank(p, (0, 0.72, 0.045), (1.44, 0.085, 0.045), "wood", 11)
    for k in range(5):
        x = -0.60 + 0.30 * k
        p.rod((x, 0.735, 0.05), (x, 0.755, -0.085), 0.017, "od_plank", 8, 0.004)
        egg(p, (x, 0.756, -0.092), (0.023, 0.023, 0.016), "ind_red", 8, 5)
    plank(p, (0, 0.055, -0.30), (1.52, 0.06, 0.05), "wood", 13)                # Anschlag für die Blätter
    plank(p, (0, 0.028, -0.17), (1.46, 0.028, 0.24), "od_plank", 14)
    # Schild
    plank(p, (0, 1.375, -0.058), (1.36, 0.175, 0.030), "cream", 15, tilt=0.008)
    plank(p, (0, 1.190, -0.060), (1.30, 0.175, 0.030), "cream", 16, tilt=0.010)
    for x, y in ((-0.60, 1.37), (0.60, 1.38), (-0.59, 1.19), (0.59, 1.19)):
        p.cyl((x, y, -0.076), 0.011, 0.012, "ind_rust", "z", seg=8, r=0.003)
    paper(p, (0.450, 1.235, -0.084), 0.330, 0.400, 0.07, 5)
    # Eimer mit Handschuhen und Erdklumpen
    lathe_y(p, [(0.0, 0.0), (0.0, 0.085), (0.02, 0.092), (0.225, 0.118), (0.235, 0.126), (0.245, 0.118), (0.20, 0.108), (0.20, 0.0)], "ind_zinc", (0.98, 0.0, -0.10), 18)
    for k, (x, z, a) in enumerate(((0.95, -0.12, 0.5), (1.01, -0.06, -0.35))):
        limb(p, [(x, 0.19, z), (x + 0.01, 0.27, z), (x + 0.03 * a, 0.335, z - 0.02)], [(0.034, 0.024), (0.040, 0.022), (0.030, 0.014)], "gar_mustard" if k else "od_blue", 8, 3)
    for k, (x, z, r) in enumerate(((-0.42, -0.36, 0.05), (-0.30, -0.41, 0.032), (0.38, -0.38, 0.042), (0.86, -0.36, 0.03))):
        stone(p, (x, r * 0.35, z), (r, r * 0.62, r * 0.9), "home_soil", k + 3, 1)
    ob = p.build()
    ob["texts"] = {"head": [-0.180, 1.375, -0.0815, 0.86, 0.110], "line": [-0.180, 1.190, -0.0835, 0.84, 0.095], "note": [0.450, 1.240, -0.0900, 0.285, 0.285]}
    ob["shovels"] = [[-0.45, 0.574, 0.0], [-0.15, 0.574, 0.0], [0.15, 0.574, 0.0], [0.45, 0.574, 0.0]]


def paper(p, at, w, h, lift, seed):
    """Zettel mit Pinnnadel, unten vom Wind aufgebogen; zeigt nach -Z."""
    rng = random.Random(seed)
    rows = []
    for t in (0, 0.2, 0.4, 0.6, 0.78, 0.9, 1.0):                              # flach bis unter die Schrift, dann aufgebogen
        c = max(0.0, (t - 0.78) / 0.22) ** 2
        rows.append([(at[0] + (u - 0.5) * w * -1 + 0.006 * math.sin(t * 5), at[1] + h * (0.5 - t),
                      at[2] - lift * 0.35 * c - (0.022 * c if u == 1 else 0.0) + rng.uniform(-0.0006, 0.0006)) for u in (0, 0.33, 0.67, 1)])
    sheet(p, rows, 0.0022, "casino_paper")
    egg(p, (at[0], at[1] + h * 0.44, at[2] - 0.006), (0.012, 0.012, 0.009), "gas_red", 8, 5)


# --- Grabstelle -------------------------------------------------------------------------------

def dig_sign():
    """Schiefes Schild am Pflock mit Pfeil nach unten, Zettel darunter und Stofffetzen obendran."""
    p = Model("grabschild")
    p.box((0, 0.52, 0.036), (0.070, 1.86, 0.052), "od_plank", 0.012, rot=(0, 0, 0.03), seg=1)
    plank(p, (0, 1.115, 0.0), (0.80, 0.150, 0.026), "cream", 21, rot=(0, 0, -0.05))
    plank(p, (0.015, 0.955, -0.002), (0.76, 0.150, 0.026), "cream", 22, rot=(0, 0, -0.035))
    for x, y in ((-0.02, 1.13), (0.03, 0.945)):
        p.cyl((x, y, -0.016), 0.010, 0.012, "ind_rust", "z", seg=8, r=0.003)
    with p.on("-z", (0.285, 1.030, -0.0190)) as q:                             # Pfeil nach unten, mit dem Pinsel
        q.ink([(-0.026, 0.110), (0.030, 0.114), (0.024, -0.005), (0.076, -0.002), (0.000, -0.112), (-0.072, 0.006), (-0.022, 0.000)], "od_red", 2)
    paper(p, (-0.012, 0.655, -0.004), 0.320, 0.380, 0.08, 9)
    rows = []                                                                  # Stoffstreifen
    for i in range(7):
        t = i / 6
        rows.append([(0.03 + 0.36 * t, 1.425 - 0.10 * t * t + 0.022 * math.sin(t * 7) - v * 0.085 * (1 - 0.45 * t), 0.036 + 0.030 * math.sin(t * 6 + 1)) for v in (0, 0.5, 1)])
    sheet(p, rows, 0.006, "od_red")
    p.cyl((0.0, 1.390, 0.036), 0.047, 0.085, "od_red", "y", seg=10, r=0.012)
    for k, (x, z, r) in enumerate(((-0.10, -0.03, 0.055), (0.09, 0.10, 0.045), (0.05, -0.08, 0.036))):
        stone(p, (x, r * 0.3, z), (r, r * 0.7, r), "od_plank", k + 8, 1)
    ob = p.build()
    ob["texts"] = {"head": [-0.100, 1.118, -0.0145, 0.52, 0.118, -0.05], "line": [-0.085, 0.957, -0.0165, 0.52, 0.108, -0.035],
                   "note": [-0.012, 0.660, -0.0120, 0.275, 0.275, 0.0]}


def cross():
    """Das X: zwei verwitterte Latten über Kreuz, rot gestrichen und abgeblättert. 1,25 m."""
    p = Model("kreuz")
    for k, a in enumerate((0.74, -0.80)):
        y = 0.022 + 0.030 * k
        with p.placed(move((0, y, 0), yaw=a, roll=0.015 * (1 if k else -1))) as q:
            q.box((0, 0, 0), (1.26, 0.030, 0.125), "od_plank", 0.010, seg=1)
            # Farbe: unregelmäßige Streifen auf der Oberseite
            for x0, x1, seed in ((-0.60, -0.31, 1), (-0.27, 0.22, 2), (0.27, 0.605, 3)):
                rng = random.Random(seed + 10 * k)
                m = 7
                up = [(x0 + (x1 - x0) * i / m + rng.uniform(-0.012, 0.012), 0.052 + rng.uniform(-0.010, 0.006)) for i in range(m + 1)]
                dn = [(x0 + (x1 - x0) * i / m + rng.uniform(-0.012, 0.012), -0.052 + rng.uniform(-0.006, 0.010)) for i in range(m + 1)]
                with q.on("+y", (0, 0.0152, 0)) as t:
                    t.ink(up + dn[::-1], "od_red", 2)
    p.cyl((0, 0.074, 0), 0.014, 0.012, "ind_rust", "y", seg=8, r=0.003)
    p.build()


def lumps(p, spots, seed, mat="home_soil"):
    for k, (x, y, z, r) in enumerate(spots):
        rng = random.Random(seed + k)
        stone(p, (x, y, z), (r, r * rng.uniform(0.6, 0.8), r * rng.uniform(0.8, 1.05)), mat, seed + k, 1, 0.2, rot=(rng.uniform(-0.5, 0.5), rng.uniform(0, 6), 0))


def hole():
    """Loch: aufgeworfener Erdwall, innen fällt es dunkel ab. Außen 1,7 m, der Rand 0,2 m hoch."""
    p = Model("loch")
    n = 36

    def band(rows, mat, seed):
        bm = bmesh.new()
        vs = []
        for r, y in rows:
            ring = []
            for k in range(n):
                a = k * TAU / n
                w = 1.0 + 0.10 * noise.noise(Vector((math.cos(a) * 1.7, math.sin(a) * 1.7, 3.0))) * 2
                h = 1.0 + 0.55 * noise.noise(Vector((math.cos(a) * 2.6, math.sin(a) * 2.6, r * 3 + seed)))
                ring.append(bm.verts.new((math.cos(a) * r * w, y * h if y > 0.03 else y, math.sin(a) * r * w * 0.90)))
            vs.append(ring)
        for a, b in zip(vs, vs[1:]):
            for k in range(n):
                bm.faces.new((a[k], b[k], b[(k + 1) % n], a[(k + 1) % n]))
        if rows[-1][0] < 0.4:
            bm.faces.new(vs[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if sum(f.normal.y * f.calc_area() for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        p.merge(bm, mat)

    band([(0.88, -0.12), (0.80, 0.005), (0.71, 0.075), (0.62, 0.150), (0.545, 0.185), (0.49, 0.170)], "home_soil", 1)
    band([(0.49, 0.170), (0.455, 0.125), (0.430, 0.070)], "land_soil", 1)
    band([(0.430, 0.070), (0.415, 0.030), (0.39, 0.012), (0.15, 0.010)], "hall_soil", 1)
    rng = random.Random(4)
    ring = []
    for k in range(15):
        a = k * TAU / 15 + rng.uniform(-0.15, 0.15)
        r = rng.uniform(0.58, 0.84)
        ring.append((math.cos(a) * r, 0.10 * (0.90 - r) / 0.3 + 0.05, math.sin(a) * r * 0.9, rng.uniform(0.035, 0.085)))
    lumps(p, ring, 20)
    lumps(p, [(0.33, 0.03, 0.10, 0.05), (-0.30, 0.03, -0.16, 0.045), (0.05, 0.02, -0.31, 0.035)], 50, "land_soil")
    for x, y, z, r in ((0.60, 0.17, 0.28, 0.05), (-0.70, 0.09, 0.20, 0.06), (-0.2, 0.19, -0.52, 0.04)):        # Steine
        stone(p, (x, y, z), (r, r * 0.7, r * 0.85), "land_stone", int(x * 40), 1)
    p.build(60)


def heap():
    """Erdhaufen neben dem Loch, 1,1 m breit, 0,36 m hoch."""
    p = Model("erdhaufen")
    n = 20
    rows = []
    for r, y in ((1.0, -0.10), (0.92, 0.01), (0.72, 0.12), (0.50, 0.235), (0.26, 0.325), (0.07, 0.355)):
        rows.append([(math.cos(k * TAU / n) * r * 0.58 * (1 + 0.12 * math.sin(k * 0.9 + 1)), y * (1 + 0.16 * math.sin(k * 1.1)) if y > 0.02 else y,
                      math.sin(k * TAU / n) * r * 0.46 * (1 + 0.12 * math.cos(k * 1.2))) for k in range(n)])
    p.loft(rows, "home_soil")
    rng = random.Random(9)
    lumps(p, [(rng.uniform(-0.5, 0.5), 0.06 + rng.uniform(0, 0.16), rng.uniform(-0.36, 0.36), rng.uniform(0.04, 0.09)) for _ in range(12)], 70)
    lumps(p, [(0.10, 0.33, 0.02, 0.07), (-0.2, 0.24, -0.1, 0.05)], 90, "land_soil")
    p.build(60)


# --- Kiste ------------------------------------------------------------------------------------

CHEST = (0.66, 0.235, 0.42)


def chest():
    """Vergrabene Kiste: Bretter, Blechecken, Seilgriffe; der Deckel hängt an der Hinterkante (+Z)."""
    w, h, d = CHEST
    p = Model("kiste")
    t = 0.028
    for s in (-1, 1):
        for k in range(2):
            plank(p, (0, h * (0.27 + 0.48 * k), s * (d / 2 - t / 2)), (w, h * 0.47, t), "wood" if (k + s) % 2 else "od_plank", 30 + k + s, tilt=0.004)
            plank(p, (s * (w / 2 - t / 2), h * (0.27 + 0.48 * k), 0), (t, h * 0.47, d - 2 * t), "wood" if (k - s) % 2 else "od_plank", 40 + k + s, tilt=0.004)
    p.box((0, 0.018, 0), (w - 0.02, 0.030, d - 0.02), "od_plank", 0.006, seg=1)
    # Holzwolle mit Mulde für die Karte
    for k in range(34):
        rng = random.Random(100 + k)
        x, z = rng.uniform(-0.25, 0.25), rng.uniform(-0.14, 0.14)
        a = rng.uniform(0, TAU)
        pts = [(x + math.cos(a) * u * 0.07 + 0.012 * math.sin(u * 5 + k), 0.105 + rng.uniform(0, 0.022) + 0.018 * math.cos(u * 2.2) + (0.030 if abs(x) > 0.17 or abs(z) > 0.09 else 0.0),
                z + math.sin(a) * u * 0.07 + 0.012 * math.cos(u * 4 + k)) for u in (-1, -0.4, 0.3, 1)]
        p.tube(pts, 0.0055, "od_straw" if k % 3 else "land_straw", 5, flat=0.6)
    p.box((0, 0.075, 0), (w - 2 * t - 0.004, 0.075, d - 2 * t - 0.004), "land_straw_dark", 0.02, seg=2)
    for sx in (-1, 1):                                                         # Blechecken und Seilgriffe
        for sz in (-1, 1):
            for y in (0.045, h - 0.035):
                p.box((sx * (w / 2 - 0.028), y, sz * (d / 2 + 0.001)), (0.072, 0.060, 0.009), "od_rust", 0.003, seg=1)
                p.box((sx * (w / 2 + 0.001), y, sz * (d / 2 - 0.028)), (0.009, 0.060, 0.072), "od_rust", 0.003, seg=1)
        p.tube(spline([(sx * (w / 2), 0.165, -0.075), (sx * (w / 2 + 0.045), 0.125, -0.050), (sx * (w / 2 + 0.050), 0.115, 0.050), (sx * (w / 2), 0.165, 0.075)], 4), 0.013, "od_bone", 7)
        for z in (-0.075, 0.075):
            egg(p, (sx * (w / 2 + 0.006), 0.166, z), (0.017, 0.020, 0.020), "od_bone", 8, 5)
    p.box((0, h - 0.045, -d / 2 - 0.006), (0.075, 0.070, 0.012), "gar_gold", 0.005, seg=1)       # Schloss
    p.cyl((0, h - 0.048, -d / 2 - 0.013), 0.010, 0.006, "ink", "z", seg=10, r=0.0)
    # Erde, die noch dranklebt
    for k, (x, y, z, r) in enumerate(((-0.25, 0.03, -0.215, 0.040), (0.21, 0.02, -0.217, 0.05), (0.335, 0.03, 0.12, 0.045), (-0.335, 0.05, -0.05, 0.035))):
        stone(p, (x, y, z), (r, r * 0.6, 0.016 if abs(z) > 0.2 else r), "home_soil", k + 60, 1)
    ob = p.build()
    ob["texts"] = {"front": [-0.0, 0.083, -d / 2 - 0.0025, 0.46, 0.058]}
    ob["slot"] = [0.0, 0.158, 0.0]
    q = Model("KisteDeckel", origin=(0, h, d / 2), parent="kiste")
    for k in range(3):
        plank(q, (0, h + 0.016, -d / 2 + d * (k + 0.5) / 3), (w + 0.024, 0.028, d / 3 - 0.004), "wood" if k % 2 else "od_plank", 50 + k, tilt=0.004)
    for x in (-0.235, 0.235):
        q.box((x, h + 0.033, 0), (0.062, 0.010, d + 0.014), "od_rust", 0.003, seg=1)
        q.box((x, h - 0.004, 0), (0.050, 0.014, d - 0.080), "od_plank", 0.004, seg=1)
        for z in (-0.15, 0.0, 0.15):
            q.cyl((x, h + 0.040, z), 0.0085, 0.008, "steel", "y", seg=8, r=0.002)
    q.box((0, h + 0.004, -d / 2 - 0.012), (0.052, 0.062, 0.010), "gar_gold", 0.004, seg=1)
    with q.on("-y", (0, h + 0.0015, 0.0)) as f:                                # Zettel innen im Deckel
        f.plate(rect(0, 0, 0.30, 0.225), "casino_paper", 0.0, 0.0015)
        f.plate(rect(0, 0.112, 0.07, 0.024), "tape", 0.0015, 0.0025)
    # Erdkrume obenauf
    for k, (x, z, r) in enumerate(((-0.13, -0.08, 0.055), (0.10, 0.10, 0.045), (0.29, -0.10, 0.030), (-0.06, 0.13, 0.026))):
        stone(q, (x, h + 0.036, z), (r, r * 0.45, r * 0.9), "home_soil", k + 66, 1)
    q.build()["texts"] = {"note": [0.0, 0.0015 - 0.0030, -d / 2, 0.265, 0.185]}


# --- Rack in der Wüste ------------------------------------------------------------------------

def desert_rack():
    """Mining-Rack, bis zur Hüfte im Sand: ausgeblichenes Gehäuse, Solarplatte, die noch eine Leuchte speist,
    und eine verschraubte Blende. Bewegliche Teile: Blende, Schraube1–4, Led, Wimpel. Die Mitte der Blende
    liegt auf 0,98 m."""
    p = Model("wuestenrack")
    lean = move((0, -0.62, 0.0), yaw=0.0, pitch=0.16, roll=-0.07)
    w, h, d = 0.80, 2.30, 0.80
    with p.placed(lean) as q:
        case = block((w, h, d), "enclosure", (0, h / 2, 0), 0.040)
        cut(case, block((w - 0.13, 0.36, 0.52), "rack_dark", (0, 1.60, -0.16), 0.008), "DIFFERENCE")       # Fach hinter der Blende
        cut(case, block((w - 0.13, 0.47, 0.30), "ink", (0, 1.115, -0.28), 0.008), "DIFFERENCE")            # Lüfterfeld
        soften(case, 0.012, 1)
        q.skin([case])
        # Roststreifen und verblichenes Farbband
        q.box((0, 1.925, -d / 2 - 0.001), (w - 0.10, 0.150, 0.006), "od_red", 0.002, seg=1)
        rng = random.Random(77)

        def rust(x, y, z, side, size, drops):
            """Rostfleck aus flachen Tupfen, darunter eine Nase; side: Achse, auf der er liegt."""
            for i in range(drops):
                r = size * rng.uniform(0.35, 1.0)
                a, b = rng.gauss(0, size * 0.8), rng.gauss(0, size * 0.8)
                at = (x + a, y + b, z) if side == "z" else (x, y + b, z + a)
                egg(q, at, (r, r * rng.uniform(0.8, 1.5), 0.004) if side == "z" else (0.004, r * rng.uniform(0.8, 1.5), r), "od_rust", 9, 4)
            at = (x, y - size * 1.9, z) if side == "z" else (x, y - size * 1.9, z)
            egg(q, at, (size * 0.22, size * 1.7, 0.0035) if side == "z" else (0.0035, size * 1.7, size * 0.22), "od_rust", 7, 5)

        for x, y, size, n in ((-0.350, 1.88, 0.040, 6), (0.362, 1.36, 0.036, 6), (-0.362, 1.10, 0.034, 5), (0.300, 2.16, 0.046, 7), (-0.18, 2.20, 0.024, 4), (0.05, 0.83, 0.060, 8), (-0.25, 0.80, 0.045, 6)):
            rust(x, y, -d / 2, "z", size, n)
        for s in (-1, 1):                                                      # Seiten: Schlitze und Rost
            for k in range(6):
                q.box((s * (w / 2 + 0.0005), 1.30 + k * 0.085, 0.10), (0.006, 0.030, 0.36), "ink", 0.0)
            rust(s * w / 2, 2.04, -0.20, "x", 0.070, 9)
            rust(s * w / 2, 0.95, 0.12, "x", 0.085, 10)
            rust(s * w / 2, 1.95, 0.24, "x", 0.040, 5)
        # Fach: Schienen, Steckleiste mit goldenen Kontakten
        q.box((0, 1.455, -0.150), (w - 0.18, 0.030, 0.44), "frame", 0.006, seg=1)
        q.box((0, 1.480, -0.130), (0.30, 0.030, 0.050), "ink", 0.006, seg=1)
        for k in range(12):
            q.box((-0.120 + k * 0.022, 1.497, -0.130), (0.010, 0.004, 0.030), "gar_gold", 0.0)
        for x, m in ((-0.24, "od_blue"), (0.25, "ind_orange"), (0.20, "ink")):
            q.tube(spline([(x, 1.77, 0.03), (x * 0.95, 1.68, -0.03), (x * 0.80, 1.60, 0.02), (x * 0.70, 1.49, 0.03)], 5), 0.010, m, 6)
        # Lüfterfeld: zwei Lüfter, einer ohne Flügel, dazwischen ein Vogelnest
        for s in (-1, 1):
            q.torus((s * 0.165, 1.115, -0.385), 0.140, 0.014, "frame", "z", 24, 6)
            with q.placed(move((s * 0.165, 1.115, -0.365))) as f:
                f.rotor(0.128, 0.040, 7 if s < 0 else 3, "cream", "od_rust", 0.0, 0.008)
        for k in range(16):
            rng = random.Random(200 + k)
            a = rng.uniform(0, TAU)
            c = Vector((0.165 + 0.075 * math.cos(a), 0.985 + rng.uniform(-0.01, 0.035), -0.36 + 0.055 * math.sin(a)))
            t = Vector((-math.sin(a), rng.uniform(-0.3, 0.3), math.cos(a))) * 0.055
            q.tube([c - t, c + Vector((0, 0.010, 0)), c + t], 0.0045, "od_straw" if k % 2 else "bark", 4)
        for x in (0.14, 0.185):
            egg(q, (x, 1.012, -0.36), (0.018, 0.023, 0.018), "home_sky", 9, 6)
        # Dach: Solarplatte auf Winkeln, Kabel, Antenne mit Wimpel
        with q.placed(move((-0.04, h + 0.16, 0.02), pitch=-0.42, yaw=0.12)) as s:
            s.box((0, 0, 0), (0.70, 0.030, 0.50), "steel", 0.008, seg=1)
            for i in range(4):
                for j in range(3):
                    s.box((-0.255 + 0.17 * i, 0.017, -0.155 + 0.155 * j), (0.158, 0.006, 0.143), "od_solar", 0.0)
        for x in (-0.24, 0.18):
            q.rod((x, h - 0.02, -0.10), (x, h + 0.10, -0.12), 0.013, "steel", 6, 0.0)
            q.rod((x, h - 0.02, 0.18), (x, h + 0.25, 0.20), 0.013, "steel", 6, 0.0)
        q.tube(spline([(0.18, h + 0.12, 0.18), (0.30, h + 0.08, 0.22), (0.405, h - 0.12, 0.16), (0.410, 1.80, 0.02), (0.408, 1.70, -0.30)], 4), 0.011, "ink", 6)
        q.rod((0.335, h - 0.03, 0.33), (0.335, h + 1.30, 0.33), 0.011, "steel", 7, 0.0)
        egg(q, (0.335, h + 1.31, 0.33), (0.022, 0.022, 0.022), "od_red", 8, 5)
        q.box((0.225, 1.925, -d / 2 - 0.007), (0.050, 0.050, 0.016), "ink", 0.006, seg=1)                 # Fassung der Leuchte
    ob = p.build()
    ob["texts"] = {"brand": [*(lean @ Vector((-0.075, 1.925, -d / 2 - 0.0062))), 0.46, 0.095]}
    ob["lean"] = [0.16, -0.07]
    ob["slot"] = [*(lean @ Vector((0.0, 1.560, -0.130)))]

    def child(name, at, rot=(0, 0, 0)):
        o = lean @ Vector(at)
        m = Model(name, origin=o, rot=(0.16, 0.0, -0.07), parent="wuestenrack")
        m.local = lean
        return m
    # Blende: Lochblech mit Warnaufkleber; vier dicke Schrauben
    b = child("Blende", (0, 1.60, -d / 2))
    with b.placed(lean) as q:
        face = block((w - 0.055, 0.42, 0.016), "frame", (0, 1.60, -d / 2 - 0.008), 0.006, 1)
        q.skin([face])
        for i in range(9):
            for j in range(3):
                q.box((-0.235 + i * 0.0588, 1.535 + j * 0.052, -d / 2 - 0.0162), (0.036, 0.016, 0.0016), "ink", 0.0)
        q.box((0.0, 1.735, -d / 2 - 0.0165), (0.46, 0.070, 0.003), "gas_yellow", 0.001, seg=1)
    b.build()["texts"] = {"label": [0.0, 0.135, -0.0190, 0.43, 0.052]}
    for k, (sx, sy) in enumerate(((-1, 1), (1, 1), (1, -1), (-1, -1))):
        at = (sx * 0.325, 1.60 + sy * 0.170, -d / 2 - 0.016)
        s = child("Schraube%d" % (k + 1), at)
        with s.placed(lean) as q:
            q.turned([(-0.017, 0.0), (-0.017, 0.013), (-0.013, 0.019), (0.0, 0.021), (0.0, 0.0)], "steel", at, "z", 14)
            q.cyl((at[0], at[1], at[2] + 0.030), 0.008, 0.062, "ind_zinc", "z", seg=8, r=0.0)
            for a in (0.4, 0.4 + math.pi / 2):
                q.box((at[0], at[1], at[2] - 0.0168), (0.024, 0.0055, 0.003), "ink", 0.0, rot=(0, 0, a))
        s.build()
    l = child("Led", (0.225, 1.925, -d / 2 - 0.018))
    with l.placed(lean) as q:
        egg(q, (0.225, 1.925, -d / 2 - 0.018), (0.016, 0.016, 0.012), "led", 10, 6)
    l.build()
    f = child("Wimpel", (0.335, h + 1.16, 0.33))
    with f.placed(lean) as q:
        rows = []
        for i in range(8):
            t = i / 7
            rows.append([(0.335 + 0.012 + 0.50 * t, h + 1.26 - v * 0.24 * (1 - t * 0.92) - 0.05 * t, 0.33 + 0.045 * math.sin(t * 5.5)) for v in (0, 0.5, 1)])
        sheet(q, rows, 0.007, "od_red", mats=lambda i, j: "white" if i in (2, 3) else "od_red")
    f.build()


def dune():
    """Sandwehe um den Fuß des Racks, Farbe des Bodens. 2,9 × 2,6 m, vorn flacher zum Hinstellen."""
    p = Model("sandwehe")
    n = 30
    rows = []
    for r, y in ((1.0, -0.18), (0.88, -0.02), (0.70, 0.085), (0.48, 0.20), (0.30, 0.27), (0.10, 0.29)):
        ring = []
        for k in range(n):
            a = k * TAU / n
            back = 0.72 + 0.28 * math.sin(a)                                   # hinten höher als vorn
            ring.append((math.cos(a) * r * 1.45 * (1 + 0.09 * math.sin(k * 0.8 + 1)), y * back * (1 + 0.14 * math.sin(k * 0.55)) if y > 0 else y,
                         math.sin(a) * r * 1.25 * (1 + 0.10 * math.cos(k * 0.9)) + 0.22 * (1 - r)))
        rows.append(ring)
    p.loft(rows, "tint")
    p.build(80)


stage = lib.Stage("SWF_Finds", "finds.glb", "Finds")
for make in (shovel, stand, dig_sign, cross, hole, heap, chest, desert_rack, dune):
    make()
tech.shelve(0.4)
result = stage.finish()
print("FINDS", {k: v for k, v in result.items() if k != "parts"})
