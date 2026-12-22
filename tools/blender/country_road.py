"""Landstraße (build_country_decor.py): Kilometerstein, Notrufsäule, Rastplatz, Wolkenwarte, Blitzer und
die beschreibbaren Bretter, die sich alle Szenen teilen. Verkehrszeichen stehen hier nicht."""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import tech_parts as tech
from country_shapes import (BLACK, DARK, GALV, GALV_DARK, LEAF, LEAF_DARK, LOG, MOSS, PLANK, STONE, STONE_DARK, WHITE, at, curve, deck, egg,
                            limb, model, plank, pole, puff, rock, text, tuft)


def km_stone():
    """Alter Kilometerstein mit dunkler Kappe; die Zahl schreibt das Spiel auf die Vorderseite."""
    p = model("km_stone")
    w, d = 0.36, 0.24
    arch = [(-w / 2, -0.12), (w / 2, -0.12), (w / 2, 0.54)] + [(w / 2 * math.cos(a), 0.54 + 0.18 * math.sin(a)) for a in [math.pi * k / 10 for k in range(1, 10)]] + [(-w / 2, 0.54)]
    bm = bmesh.new()
    lo = [bm.verts.new((x, y, -d / 2)) for x, y in arch]
    hi = [bm.verts.new((x, y, d / 2)) for x, y in arch]
    bm.faces.new(lo)
    bm.faces.new(list(reversed(hi)))
    for i in range(len(arch)):
        j = (i + 1) % len(arch)
        bm.faces.new((lo[i], hi[i], hi[j], lo[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    rim = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
    bmesh.ops.bevel(bm, geom=rim, offset=0.022, segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
    p.merge(bm, WHITE)
    for f in p.bm.faces:                                                       # Kappe in Rot
        if f.calc_center_median().y > 0.545:
            f.material_index = tech.lib.MATS.index("land_red")
    p.box((0, 0.0, 0), (w + 0.10, 0.10, d + 0.10), STONE, 0.025)
    puff(p, (-0.17, 0.05, -0.12), 0.055, MOSS, 1, 0.6)
    tuft(p, (0.20, 0.0, 0.05), 0.16, 5, LEAF, 3)
    p.build(40)


def emergency_phone():
    """Notrufsäule mit Solarplatte, Hörernische und sehr langer Leitung."""
    p = model("emergency_phone")
    p.cyl((0, 0.03, 0), 0.30, 0.12, STONE, "y", seg=18, r=0.02)
    body = [(-0.19, 0.08), (0.19, 0.08), (0.19, 1.52), (0.12, 1.62), (-0.12, 1.62), (-0.19, 1.52)]
    p.plate(body, "land_orange", -0.13, 0.13, 0.04, 3)
    p.box((0, 0.20, 0), (0.41, 0.10, 0.29), "land_slate", 0.02)
    with p.on("-z", (0, 0, -0.131)) as q:
        q.plate(tech.rect(0, 1.36, 0.31, 0.20), WHITE, 0.0, 0.006, 0.02)
        text(q, "SOS", 0.135, "land_red", 1, 0.03, (0, 1.36), 0.0066)
        q.plate(tech.rect(0, 0.98, 0.27, 0.42), "land_slate", 0.0, 0.010, 0.03)
        q.box((-0.055, 0.99, 0.030), (0.062, 0.30, 0.045), BLACK, 0.018)      # Hörer
        for y in (0.86, 1.12):
            q.box((-0.055, y, 0.045), (0.075, 0.075, 0.055), BLACK, 0.02)
        for i in range(3):
            for k in range(4):
                q.box((0.030 + i * 0.034, 1.06 - k * 0.038, 0.014), (0.024, 0.026, 0.012), WHITE, 0.0)
        q.cyl((0.064, 1.135, 0.013), 0.012, 0.010, "land_led", "z", seg=8, r=0.0)
        q.plate(tech.rect(0, 0.56, 0.31, 0.20), WHITE, 0.0, 0.005, 0.015)
    p.tube(curve([(0.055, 0.86, -0.17), (0.09, 0.70, -0.22), (0.02, 0.62, -0.24), (-0.05, 0.72, -0.20), (-0.07, 0.80, -0.15)], 4), 0.010, BLACK, seg=5)
    pole(p, (0, 1.60, 0), (0, 1.90, 0), 0.026, GALV_DARK, 8)
    with p.placed(at((0, 1.93, 0), 0, -32)) as q:
        q.box((0, 0, 0), (0.56, 0.035, 0.40), GALV, 0.008)
        q.quads_xz([(-0.20 + i * 0.133, -0.12 + k * 0.12, 0.123, 0.110) for i in range(4) for k in range(3)], "home_panel", 0.0182)
    p.build(40)


def rest_table():
    """Rastplatztisch aus halben Stämmen, darauf Landkarte, Thermoskanne und Becher."""
    p = model("rest_table")
    for z, y, h in ((-0.23, 0.72, 0.09), (0.0, 0.725, 0.09), (0.23, 0.72, 0.09)):
        plank(p, (0, y, z), (2.30, h, 0.215), LOG, int(z * 50) + 4, tilt=0.004, r=0.025)
    for s in (-1, 1):
        plank(p, (0, 0.42, s * 0.72), (2.20, 0.09, 0.32), PLANK, s + 9, tilt=0.004, r=0.03)
        for x in (-0.72, 0.72):
            p.cyl((x, 0.19, s * 0.72), 0.125, 0.40, DARK, "y", seg=12, r=0.016)
        p.cyl((s * 0.70, 0.33, 0), 0.19, 0.70, DARK, "y", seg=14, r=0.02)
    with p.placed(at((-0.35, 0.773, -0.02), 12)) as q:                          # Landkarte, halb gefaltet
        for k in range(4):
            q.box((-0.24 + k * 0.16, 0.010, 0), (0.163, 0.004, 0.40), WHITE, 0.0, rot=(0, 0, 0.10 * (1 if k % 2 else -1)))
        q.box((-0.12, 0.020, 0.06), (0.20, 0.003, 0.14), LEAF, 0.0)
        q.box((0.10, 0.020, -0.06), (0.16, 0.003, 0.12), "home_water", 0.0)
        q.box((0.0, 0.0215, 0.02), (0.44, 0.003, 0.012), "land_red", 0.0, rot=(0, 0.35, 0))
    p.cyl((0.42, 0.90, 0.10), 0.052, 0.26, "land_green", "y", seg=12, r=0.012)
    p.cyl((0.42, 1.06, 0.10), 0.044, 0.07, GALV, "y", seg=12, r=0.01)
    p.cyl((0.60, 0.81, -0.06), 0.042, 0.085, "land_red", "y", seg=12, r=0.008)
    p.torus((0.645, 0.81, -0.06), 0.024, 0.007, "land_red", "z", 10, 5)
    p.build(40)


def info_board():
    """Überdachte Wandertafel mit gemalter Karte des Tals."""
    p = model("info_board")
    for s in (-1, 1):
        p.box((s * 0.98, 1.10, 0), (0.15, 2.40, 0.15), LOG, 0.018)
        for t in (-1, 1):
            p.box((s * 0.82, 2.02, 0), (0.42, 0.07, 0.07), LOG, 0.01, rot=(0, 0, -s * 0.8))
    p.box((0, 1.30, 0), (1.84, 1.16, 0.06), DARK, 0.012)
    p.box((0, 0.68, -0.02), (1.96, 0.09, 0.12), LOG, 0.014)
    p.box((0, 1.92, -0.02), (1.96, 0.09, 0.12), LOG, 0.014)
    with p.on("-z", (0, 1.24, -0.032)) as q:
        q.plate(tech.rect(0, 0, 1.70, 0.94), WHITE, 0.0, 0.006, 0.02)
        z = 0.0066
        q.ink([(-0.80, -0.42), (0.80, -0.42), (0.80, 0.42), (-0.80, 0.42)], LEAF, z / tech.PRINT)
        q.ink([(0.18, 0.42), (0.80, 0.42), (0.80, -0.02), (0.60, 0.06), (0.42, 0.02), (0.24, 0.18)], "home_sand", 12)
        lake = [(-0.55 + 0.20 * math.cos(a) * (1 + 0.16 * math.sin(3 * a)), -0.16 + 0.15 * math.sin(a) * (1 + 0.14 * math.cos(2 * a))) for a in [math.tau * k / 20 for k in range(20)]]
        q.ink(lake, "home_water", 12)
        for x, y, r in ((-0.30, 0.26, 0.07), (-0.20, 0.30, 0.055), (-0.42, 0.31, 0.05), (0.34, -0.28, 0.06), (0.46, -0.25, 0.05)):
            q.ink(tech.circle(x, y, r, 9), LEAF_DARK, 13)
        way = [(-0.80, 0.10), (-0.36, 0.05), (-0.10, 0.12), (0.12, -0.05), (0.36, -0.08), (0.80, -0.20)]
        spur = [(-0.10, 0.12), (0.02, 0.28), (0.24, 0.42)]
        for line in (way, spur):
            for a, b in zip(line, line[1:]):
                d = Vector((b[0] - a[0], b[1] - a[1]))
                n = Vector((-d.y, d.x)).normalized() * 0.014
                e = d.normalized() * 0.010
                q.ink([(a[0] - e.x + n.x, a[1] - e.y + n.y), (a[0] - e.x - n.x, a[1] - e.y - n.y), (b[0] + e.x - n.x, b[1] + e.y - n.y), (b[0] + e.x + n.x, b[1] + e.y + n.y)], WHITE, 14)
        q.cyl((0.12, -0.05, 0.012), 0.030, 0.012, "land_red", "z", seg=12, r=0.004)
        q.torus((0.12, -0.05, 0.010), 0.052, 0.006, "land_red", "z", 16, 4)
    for s in (-1, 1):                                                          # Satteldach aus Schindeln
        for k in range(3):
            for i in range(9):
                x = -1.16 + i * 0.29
                with p.placed(at((x, 2.50 - k * 0.115, s * (0.075 + k * 0.165)), 0, s * 34)) as q:
                    q.box((0, 0.004 * (i % 2), 0), (0.275, 0.028, 0.23), (PLANK, PLANK, PLANK, DARK)[(i * i * 3 + k * 5 + s + i) % 4], 0.0)
    p.box((0, 2.57, 0), (2.68, 0.05, 0.13), DARK, 0.012)
    p.build(40)


def vending():
    """Einsamer Automat am Rastplatz: leuchtet die ganze Nacht."""
    p = model("vending")
    p.box((0, 0.98, 0.02), (1.04, 1.84, 0.74), "land_blue", 0.045, seg=3)
    for x in (-0.42, 0.42):
        p.box((x, 0.04, 0.0), (0.10, 0.10, 0.60), GALV_DARK, 0.01)
    with p.on("-z", (0, 0, -0.351)) as q:
        q.plate(tech.rect(-0.13, 1.14, 0.70, 1.22), BLACK, 0.0, 0.012, 0.03)
        q.plate(tech.rect(-0.13, 1.14, 0.64, 1.16), "land_lamp", 0.0, 0.014, 0.02)
        rng = random.Random(2)
        mats = ("land_red", "land_green", "land_yellow", "land_blue", "land_orange", WHITE, "land_grape")
        for r in range(5):
            y = 0.64 + r * 0.225
            q.box((-0.13, y, 0.030), (0.62, 0.014, 0.035), GALV, 0.0)
            for i in range(5):
                m = mats[(r * 3 + i * 2 + (r > 2)) % 7]
                if (r, i) in ((1, 3), (3, 0)):
                    continue
                h = 0.13 if r < 2 else 0.115
                if r < 2:
                    q.cyl((-0.38 + i * 0.125, y + 0.007 + h / 2, 0.034), 0.037, h, m, "y", seg=8, r=0.0)
                else:
                    q.box((-0.38 + i * 0.125, y + 0.007 + h / 2, 0.032), (0.088, h, 0.026), m, 0.008, rot=(0, 0, rng.uniform(-0.06, 0.06)), seg=1)
        q.box((-0.13, 0.36, 0.004), (0.60, 0.17, 0.02), BLACK, 0.012)
        q.box((-0.13, 0.36, 0.018), (0.54, 0.13, 0.012), "land_slate", 0.010)
        q.plate(tech.rect(0.375, 1.33, 0.19, 0.30), "land_slate", 0.0, 0.010, 0.02)
        q.ink(tech.rect(0.375, 1.42, 0.14, 0.065), "land_led", 18)
        q.quads([(0.327 + i * 0.048, 1.345 - k * 0.042, 0.036, 0.030) for i in range(3) for k in range(4)], WHITE, 0.0108)
        q.box((0.375, 1.06, 0.010), (0.075, 0.11, 0.02), GALV, 0.008)
        q.box((0.375, 1.06, 0.021), (0.010, 0.07, 0.004), BLACK, 0.0)
        q.plate(tech.rect(0.375, 0.72, 0.17, 0.24), WHITE, 0.0, 0.003, 0.008)  # Zettel
    p.box((0, 1.90, -0.33), (0.98, 0.14, 0.06), "land_red", 0.02)
    p.build(40)


def cloud_station():
    """Wolkenwarte: Wetterhütte mit Lamellen, Mast, Regenmesser und Kasten; oben drehen sich Schalen."""
    p = model("cloud_station")
    for x in (-0.36, 0.36):
        for z in (-0.32, 0.32):
            p.box((x, 0.55, z), (0.07, 1.20, 0.07), WHITE, 0.010)
    for z in (-0.32, 0.32):
        pole(p, (-0.36, 0.25, z), (0.36, 1.0, z), 0.016, WHITE, 5)
    p.box((0, 1.13, 0), (0.92, 0.07, 0.84), WHITE, 0.014)
    p.box((0, 1.52, 0), (0.72, 0.72, 0.64), "land_slate", 0.0)
    for k in range(8):                                                         # Lamellen rundum
        y = 1.21 + k * 0.088
        for s in (-1, 1):
            p.box((0, y, s * 0.355), (0.78, 0.012, 0.095), WHITE, 0.0, rot=(-s * 0.62, 0, 0))
            p.box((s * 0.395, y, 0), (0.095, 0.012, 0.70), WHITE, 0.0, rot=(0, 0, s * 0.62))
    for x in (-0.42, 0.42):
        for z in (-0.38, 0.38):
            p.box((x, 1.52, z), (0.055, 0.76, 0.055), WHITE, 0.008)
    p.box((0, 1.93, 0), (1.04, 0.05, 0.96), WHITE, 0.012, rot=(0.05, 0, 0))
    p.box((0, 2.00, 0), (0.90, 0.045, 0.82), WHITE, 0.012, rot=(0.05, 0, 0))
    pole(p, (0.92, -0.1, 0.1), (0.92, 4.0, 0.1), 0.034, GALV, 10)              # Mast
    p.cyl((0.92, 0.04, 0.1), 0.17, 0.14, STONE, "y", seg=14, r=0.02)
    p.box((0.92, 3.62, 0.1), (0.72, 0.035, 0.035), GALV, 0.008)
    p.cyl((0.59, 3.72, 0.1), 0.032, 0.20, WHITE, "y", seg=10, r=0.01)
    p.cyl((1.25, 3.76, 0.1), 0.055, 0.22, WHITE, "y", seg=12, r=0.02)          # Kamera nach oben: Wolken zählen
    egg(p, (1.25, 3.88, 0.1), (0.05, 0.04, 0.05), "land_lens", 10, 6)
    p.box((0.92, 1.42, -0.02), (0.30, 0.42, 0.16), "land_slate", 0.02)
    p.cyl((0.84, 1.54, -0.105), 0.013, 0.012, "land_led", "z", seg=8, r=0.0)
    p.box((0.95, 1.36, -0.104), (0.16, 0.12, 0.006), GALV, 0.0)
    with p.placed(at((0.92, 2.42, -0.08), 0, -36)) as q:
        q.box((0, 0, 0), (0.62, 0.03, 0.42), GALV, 0.008)
        q.quads_xz([(-0.225 + i * 0.15, -0.125 + k * 0.125, 0.138, 0.114) for i in range(4) for k in range(3)], "home_panel", 0.0156)
    p.cyl((-0.86, 0.42, -0.08), 0.030, 0.90, GALV_DARK, "y", seg=8, r=0.0)     # Regenmesser
    p.turned([(0.84, 0.0), (0.84, 0.085), (1.12, 0.085), (1.16, 0.105), (1.22, 0.11), (1.13, 0.05), (1.13, 0.0)], "land_yellow", (-0.86, 0, -0.08), "y", 16)
    p.build(38)


def cloud_cups():
    """Schalenkreuz, Ursprung in der Achse; darunter der feste Zapfen."""
    p = model("cloud_cups")
    p.cyl((0, 0.05, 0), 0.030, 0.10, BLACK, "y", seg=10, r=0.008)
    for k in range(3):
        a = math.tau * k / 3
        c, s = math.cos(a), math.sin(a)
        pole(p, (0, 0.08, 0), (c * 0.24, 0.08, s * 0.24), 0.009, BLACK, 5)
        with p.placed(Matrix.Translation((c * 0.27, 0.08, s * 0.27)) @ Matrix.Rotation(-a, 4, "Y")) as q:
            q.turned([(0.05, 0.062), (0.02, 0.060), (-0.03, 0.040), (-0.045, 0.004), (-0.036, 0.004), (-0.022, 0.032), (0.02, 0.050), (0.05, 0.053)], "land_red", axis="z", seg=12)
    p.build(40)


def speed_camera():
    """Blitzersäule; jemand hat ihr Wackelaugen und einen Schnurrbart aufgeklebt."""
    p = model("speed_camera")
    p.cyl((0, 0.03, 0), 0.34, 0.12, STONE, "y", seg=20, r=0.02)
    p.cyl((0, 0.80, 0), 0.215, 1.50, "land_slate", "y", seg=24, r=0.02)
    for y0, y1 in ((0.98, 1.18), (1.30, 1.50)):                                # Optik und Blitz hinter dunklem Glas
        p.cyl((0, (y0 + y1) / 2, 0), 0.219, y1 - y0, "land_lens", "y", seg=24, r=0.0)
    p.cyl((0, 1.585, 0), 0.235, 0.08, GALV, "y", seg=24, r=0.025)
    p.cyl((0, 0.13, 0), 0.232, 0.09, GALV, "y", seg=24, r=0.02)
    for k in range(3):
        p.cyl((0, 0.36 + k * 0.17, 0), 0.2165, 0.075, "land_yellow", "y", seg=24, r=0.0)
    for s in (-1, 1):
        with p.placed(at((0, 1.40, 0), -s * 21) @ Matrix.Translation((0, 0, -0.222))) as q:
            q.cyl((0, 0, -0.004), 0.062, 0.022, WHITE, "z", seg=18, r=0.006)
            q.cyl((-s * 0.006, -0.018 if s < 0 else 0.014, -0.017), 0.032, 0.010, BLACK, "z", seg=14, r=0.0)
    limb(p, [(0.0, 1.245, -0.225), (0.055, 1.262, -0.222), (0.105, 1.235, -0.200), (0.14, 1.262, -0.180)], [0.021, 0.027, 0.018, 0.007], BLACK, 7, 3)
    limb(p, [(0.0, 1.245, -0.225), (-0.055, 1.262, -0.222), (-0.105, 1.235, -0.200), (-0.14, 1.262, -0.180)], [0.021, 0.027, 0.018, 0.007], BLACK, 7, 3)
    p.build(40)


# --- Bretter zum Beschriften: Text schreibt das Spiel (CountryPlan.texts) ----------------------

def sign_board():
    """Handgezimmertes Schild am Pflock, Tafel 0,95 × 0,52 m, Mitte auf 1,08 m."""
    p = model("sign_board")
    p.box((0.02, 0.58, 0.02), (0.075, 1.36, 0.06), DARK, 0.010, rot=(0, 0, 0.03))
    for k, mat in enumerate((LOG, PLANK)):                                     # zwei Bretter, je eine Zeile Schrift
        plank(p, (0.012 * (k - 0.5), 0.95 + k * 0.262, -0.025), (0.95 - 0.03 * k, 0.256, 0.030), mat, k + 3, tilt=0.010)
    for y in (0.94, 1.22):
        for x in (-0.02, 0.04):
            p.cyl((x, y, -0.043), 0.008, 0.008, GALV_DARK, "z", seg=6, r=0.0)
    p.build(40)


def sign_wide():
    """Breites Holzschild auf zwei Pfosten, Tafel 1,9 × 0,86 m, Mitte auf 1,42 m, mit kleinem Dach."""
    p = model("sign_wide")
    for s in (-1, 1):
        p.box((s * 0.84, 0.94, 0.03), (0.11, 2.04, 0.11), DARK, 0.014)
    rows = ((1.10, 0.216, PLANK), (1.426, 0.424, LOG), (1.748, 0.208, PLANK))    # Zeile, Überschrift (breites Brett), oben frei
    for k, (y, h, mat) in enumerate(rows):
        plank(p, (0, y, -0.045), (1.90 - 0.02 * (k % 2), h, 0.035), mat, k + 13, tilt=0.004)
    for s in (-1, 1):
        for y in (1.10, 1.30, 1.55, 1.748):
            p.cyl((s * 0.84, y, -0.066), 0.011, 0.010, GALV_DARK, "z", seg=6, r=0.0)
    for s in (-1, 1):
        p.box((0, 2.00, 0.0 + s * 0.11), (2.12, 0.030, 0.27), "land_barn", 0.008, rot=(s * 0.55, 0, 0))
    p.build(40)


def sign_tin():
    """Blechtafel am Rohr, 0,62 × 0,44 m, Mitte auf 1,20 m; leicht verbeult und rostig an den Schrauben."""
    p = model("sign_tin")
    pole(p, (0, -0.1, 0.03), (0, 1.46, 0.03), 0.026, GALV_DARK, 8)
    p.box((0, 1.20, -0.005), (0.62, 0.44, 0.016), WHITE, 0.030, rot=(0, 0, -0.035))
    for y in (1.06, 1.34):
        p.cyl((0, y, -0.016), 0.022, 0.006, "land_rust", "z", seg=8, r=0.0)
        p.cyl((0, y, -0.020), 0.012, 0.010, GALV_DARK, "z", seg=6, r=0.0)
    p.build(40)


ROAD = [km_stone, emergency_phone, rest_table, info_board, vending, cloud_station, cloud_cups, speed_camera, sign_board, sign_wide, sign_tin]
