"""Fassadenteile für bewohnte Häuser, Teil 2: Dinge, die etwas über die Bewohner verraten.
Siehe build_stories.py. Vorderseite +Z, die Hauswand liegt bei z = 0."""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from homes_parts import LEAF, LEAF_DARK, board, curve, deck, leaf, pole, puff, ring, text
from swf_lib import X, Y, Z
from tech_parts import Model, circle, rect


def at(x=0.0, y=0.0, z=0.0, ry=0.0, rx=0.0, rz=0.0, s=1.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Scale(s, 4)


# --- Am Eingang -------------------------------------------------------------------------------

def nameplate():
    """Schild mit Platz für Hausnummer und Namen, darunter Klingel und Briefkasten mit Post."""
    p = Model("nameplate")
    p.box((0, 0.42, 0.02), (0.36, 0.22, 0.035), "home_night", 0.02, seg=2)
    p.box((0, 0.22, 0.015), (0.42, 0.10, 0.025), "home_sand", 0.012, seg=1)
    p.box((0.29, 0.22, 0.02), (0.07, 0.10, 0.035), "steel", 0.012, seg=1)
    p.cyl((0.29, 0.225, 0.042), 0.02, 0.015, "home_bulb", "z", seg=10, r=0.0)
    p.box((0, -0.10, 0.075), (0.40, 0.30, 0.14), "tint", 0.03, seg=2)
    p.box((0, 0.045, 0.08), (0.43, 0.03, 0.17), "tint", 0.012, rot=(0.12, 0, 0), seg=1)
    p.box((0, 0.0, 0.148), (0.30, 0.025, 0.008), "ink", 0.0)
    for x, z, a, m in ((-0.06, 0.13, 0.12, "white"), (0.05, 0.15, -0.1, "home_sky")):
        p.box((x, 0.035, z), (0.22, 0.13, 0.008), m, 0.0, rot=(0.25, 0, a))
    p.build(36)


def door_card():
    """Kleines Schild für die Tür, an einer Schnur."""
    p = Model("door_card")
    p.box((0, 0, 0.012), (0.46, 0.26, 0.016), "tint", 0.012, seg=1)
    for m in (-1, 1):
        p.rod((m * 0.17, 0.12, 0.012), (0, 0.27, 0.008), 0.005, "ink", seg=4, r=0.0)
    p.cyl((0, 0.27, 0.01), 0.014, 0.02, "steel", "z", seg=8, r=0.0)
    p.build(36)


def directory():
    """Tafel mit den Mietern eines Bürohauses."""
    p = Model("directory")
    p.box((0, 0, 0.03), (0.92, 1.12, 0.05), "steel", 0.025, seg=2)
    p.box((0, 0, 0.056), (0.84, 1.04, 0.012), "home_night", 0.0)
    p.build(36)


def papers():
    """Wer verreist, vergisst das Abo: ein Berg Zeitungen, dazu Pakete vor der Tür."""
    p = Model("papers")
    rnd = random.Random(5)
    for k in range(17):
        x, z = rnd.gauss(0, 0.2), 0.42 + rnd.gauss(0, 0.13)
        y = 0.05 + max(0.0, 0.30 - math.hypot(x, (z - 0.42) * 1.4)) * rnd.uniform(0.6, 1.1)
        a = rnd.uniform(0, 3.14)
        d = Vector((math.cos(a), rnd.uniform(-0.12, 0.12), math.sin(a))) * 0.17
        c = Vector((x, y, z))
        p.rod(c - d, c + d, 0.045, "white" if k % 3 else "home_sand", seg=8, r=0.0)
        p.rod(c - d * 0.12, c + d * 0.12, 0.048, "home_red", seg=8, r=0.0)
    for x, y, z, s, a in ((0.62, 0.17, 0.40, (0.5, 0.34, 0.38), 0.2), (0.60, 0.45, 0.38, (0.36, 0.22, 0.3), -0.25), (0.66, 0.62, 0.40, (0.24, 0.12, 0.2), 0.5)):
        with p.placed(at(x, y, z, a)) as q:
            q.box((0, 0, 0), s, "card", 0.012, seg=1)
            q.box((0, 0, 0), (0.06, s[1] + 0.004, s[2] + 0.004), "tape", 0.0)
            q.box((s[0] * 0.27, 0.0, s[2] * 0.5 + 0.002), (0.12, 0.08, 0.003), "white", 0.0)
    p.build(36)


def cartons():
    """Umzugskartons, ein aufgerollter Teppich und die Stehlampe, die nirgends hineinpasst. 2,3 × 1 m."""
    p = Model("cartons")
    stack = [(-0.75, 0.28, 0.45, 0.62, 0.56, 0.5, 0.05), (-0.72, 0.80, 0.43, 0.54, 0.46, 0.44, -0.12), (-0.78, 1.20, 0.44, 0.42, 0.32, 0.36, 0.25),
             (-0.10, 0.24, 0.50, 0.58, 0.48, 0.5, -0.08), (-0.08, 0.66, 0.46, 0.48, 0.34, 0.4, 0.14), (0.50, 0.2, 0.42, 0.5, 0.4, 0.46, 0.18)]
    for k, (x, y, z, w, h, d, a) in enumerate(stack):
        with p.placed(at(x, y, z, a)) as q:
            q.box((0, 0, 0), (w, h, d), "card", 0.012, seg=1)
            q.box((0, 0.002, 0), (0.07, h, d + 0.006), "tape", 0.0)
            q.box((w * 0.26, h * 0.16, d * 0.5 + 0.002), (0.13, 0.09, 0.003), ("home_red", "home_blue", "home_sun")[k % 3], 0.0)
    for s in (-1, 1):                                                           # offener Karton mit Teddy
        p.box((0.50 + s * 0.30, 0.42, 0.42), (0.2, 0.012, 0.44), "card", 0.0, rot=(0, 0.18, s * 0.5))
    puff(p, (0.50, 0.46, 0.42), 0.13, "home_fur", 2, 0.95)
    puff(p, (0.50, 0.63, 0.44), 0.10, "home_fur", 2, 0.95)
    for s in (-1, 1):
        puff(p, (0.50 + s * 0.08, 0.71, 0.43), 0.036, "home_fur", 1, 1.0)
        p.cyl((0.50 + s * 0.035, 0.645, 0.535), 0.012, 0.01, "ink", "z", seg=6, r=0.0)
    p.rod((0.92, 0.1, 0.30), (1.08, 1.75, 0.12), 0.11, "home_beet", seg=12, r=0.0)
    p.torus((1.082, 1.755, 0.118), 0.06, 0.02, "home_sand", "y", 12, 4)
    p.cyl((-1.22, 0.02, 0.35), 0.15, 0.04, "ink", "y", seg=14, r=0.0)
    p.rod((-1.22, 0.02, 0.35), (-1.22, 1.45, 0.35), 0.014, "ink", seg=6, r=0.0)
    p.cyl((-1.22, 1.55, 0.35), 0.21, 0.26, "home_sun", "y", r2=0.12, seg=14, r=0.0)
    p.build(36)


def estate_sign():
    """Maklerschild am Galgen. Beschriftung kommt im Spiel dazu. Vorderseite +Z."""
    p = Model("estate_sign")
    p.box((-0.5, 0.95, 0), (0.09, 1.9, 0.09), "white", 0.012, seg=1)
    p.box((0.02, 1.72, 0), (1.16, 0.08, 0.07), "white", 0.012, seg=1)
    p.box((0.06, 1.2, 0), (0.92, 0.66, 0.035), "home_blue", 0.02, seg=1)
    for x in (-0.3, 0.42):
        p.rod((x, 1.53, 0), (x, 1.69, 0), 0.008, "steel", seg=4, r=0.0)
    p.box((0.06, 0.78, 0), (0.92, 0.16, 0.035), "home_red", 0.01, seg=1)
    for x in (-0.3, 0.42):
        p.rod((x, 0.86, 0), (x, 0.88, 0), 0.008, "steel", seg=4, r=0.0)
    p.build(36)


# --- Tiere, Spiel, Feste ------------------------------------------------------------------------

def _cat(q, mat, sit=True):
    if sit:
        q.turned([(0.0, 0.0), (0.0, 0.125), (0.06, 0.15), (0.16, 0.125), (0.25, 0.08), (0.28, 0.0)], mat, (0, 0, 0), "y", 12)
        q.rod((0.05, 0.0, 0.10), (0.04, 0.16, 0.08), 0.026, mat, seg=6, r=0.0)
        q.rod((-0.05, 0.0, 0.10), (-0.04, 0.16, 0.08), 0.026, mat, seg=6, r=0.0)
        head = Vector((0, 0.34, 0.05))
        q.tube(curve([(0.09, 0.03, -0.07), (0.20, 0.03, -0.03), (0.21, 0.04, 0.09), (0.13, 0.05, 0.14)], 3), 0.024, mat, seg=6)
    else:
        puff(q, (0, 0.085, 0), 0.15, mat, 2, 0.62)
        puff(q, (0.0, 0.08, 0.10), 0.11, mat, 2, 0.7)
        head = Vector((0, 0.15, 0.17))
        q.tube(curve([(0.10, 0.03, -0.08), (0.17, 0.03, 0.04), (0.10, 0.03, 0.17)], 3), 0.024, mat, seg=6)
    puff(q, head, 0.095, mat, 2, 0.88)
    for s in (-1, 1):
        ear = [head + Vector((s * 0.085, 0.03, 0.0)), head + Vector((s * 0.02, 0.075, 0.0)), head + Vector((s * 0.062, 0.125, -0.005)), head + Vector((s * 0.05, 0.05, 0.04))]
        bm = bmesh.new()
        v = [bm.verts.new(e) for e in ear]
        for f in ((0, 1, 2), (1, 3, 2), (3, 0, 2)):
            bm.faces.new([v[i] for i in f])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        q.merge(bm, mat)
        q.cyl(head + Vector((s * 0.037, 0.012, 0.083)), 0.016, 0.012, "home_salad", "z", seg=8, r=0.0)
        q.cyl(head + Vector((s * 0.037, 0.012, 0.087)), 0.007, 0.012, "ink", "z", seg=6, r=0.0)
    q.cyl(head + Vector((0, -0.018, 0.092)), 0.011, 0.01, "home_rose", "z", seg=6, r=0.0)


def cat_sit():
    """Sitzende Katze, Fellfarbe über tint."""
    p = Model("cat_sit")
    _cat(p, "tint")
    p.build(50)


def cat_loaf():
    """Liegende Katze in Brotform."""
    p = Model("cat_loaf")
    _cat(p, "tint", False)
    p.build(50)


def cat_ladder():
    """Katzenleiter im Zickzack bis zum Fenster im ersten Stock, mit Absätzen."""
    p = Model("cat_ladder")
    steps = [(-0.9, 0.15), (0.9, 1.0), (-0.9, 1.85), (0.9, 2.7), (-0.55, 3.55)]
    for (x0, y0), (x1, y1) in zip(steps, steps[1:]):
        a, b = Vector((x0, y0, 0.24)), Vector((x1, y1, 0.24))
        turn = math.atan2(y1 - y0, x1 - x0)
        p.box((a + b) * 0.5, ((b - a).length, 0.025, 0.2), "home_timber", 0.0, rot=(0, 0, turn))
        n = 9
        for k in range(1, n):
            p.box(a.lerp(b, k / n) + Vector((0, 0.022, 0)), (0.025, 0.02, 0.2), "wood", 0.0, rot=(0, 0, turn))
    for k, (x, y) in enumerate(steps):
        s = 1 if x > 0 else -1
        board(p, (x + s * 0.12, y + 0.005, 0.22), (0.44, 0.035, 0.36), "wood", 0.008)
        p.rod((x + s * 0.12, y - 0.24, 0.02), (x + s * 0.12, y - 0.01, 0.32), 0.016, "home_timber", seg=5, r=0.0)
    p.build(40)


def sheet_rope():
    """Zusammengeknotete Bettlaken aus dem Fenster; Ursprung = Fensterbank."""
    p = Model("sheet_rope")
    y, mats = 0.04, ("white", "home_sky", "home_rose", "home_sun")
    path = [Vector((0, 0.03, -0.05)), Vector((0, 0.05, 0.12))]
    for k in range(4):
        a = Vector((0.03 * (-1) ** k, y, 0.15))
        b = Vector((-0.04 * (-1) ** k, y - 0.62, 0.13))
        for w, off in ((0.055, 0.0), (0.04, 0.045), (0.035, -0.045)):
            p.tube(curve([a + Vector((off * 0.4, 0, 0)), a.lerp(b, 0.5) + Vector((off * 1.5, 0, 0.02)), b + Vector((off * 0.4, 0, 0))], 3), w, mats[k], seg=6, flat=0.7)
        puff(p, b, 0.085, mats[k], 2, 0.8)
        p.box(b + Vector((0.09, -0.05, 0.02)), (0.13, 0.03, 0.09), mats[(k + 1) % 4], 0.01, rot=(0, 0, -0.7), seg=1)
        y -= 0.62
    p.tube([path[0], path[1], Vector((0.03, 0.0, 0.16))], 0.055, "white", seg=6)
    p.build(60)


def kite():
    """Drachen, der sich in der Regenrinne verfangen hat."""
    p = Model("kite")
    with p.placed(at(0, 0.25, 0.15, 0.2, -0.35, 0.5)) as q:
        for poly, m in (([(0, 0.55), (-0.38, 0.12), (0, 0.12)], "home_red"), ([(0, 0.55), (0, 0.12), (0.38, 0.12)], "home_sun"),
                        ([(0, 0.12), (-0.38, 0.12), (0, -0.6)], "home_blue"), ([(0, 0.12), (0, -0.6), (0.38, 0.12)], "home_red")):
            q.plate(poly, m, 0.0, 0.012)
    pts = curve([(0.22, -0.28, 0.2), (0.35, -0.6, 0.25), (0.2, -0.95, 0.2), (0.4, -1.3, 0.22), (0.3, -1.65, 0.18)], 4)
    p.tube(pts, 0.007, "ink", seg=4)
    for k in (4, 8, 12):
        c = pts[k]
        for s in (-1, 1):
            p.plate([(c.x, c.y), (c.x + s * 0.13, c.y + 0.06), (c.x + s * 0.13, c.y - 0.06)], ("home_sun", "home_red", "home_blue")[k // 4 - 1], c.z, c.z + 0.01)
    p.build(40)


def snowman():
    """Aufblasbarer Schneemann, der seit Dezember steht (Luft: ausbaufähig). 1,9 m hoch."""
    p = Model("snowman")
    p.cyl((0, 0.03, 0), 0.5, 0.06, "home_night", "y", seg=20, r=0.02)
    p.turned([(0.04, 0.0), (0.04, 0.42), (0.2, 0.56), (0.45, 0.6), (0.72, 0.5), (0.86, 0.36), (0.9, 0.35), (1.0, 0.41), (1.15, 0.43), (1.28, 0.36), (1.34, 0.28),
              (1.38, 0.28), (1.46, 0.33), (1.6, 0.34), (1.74, 0.25), (1.8, 0.0)], "white", (0, 0, 0), "y", 20)
    p.torus((0, 1.36, 0), 0.3, 0.07, "home_red", "y", 20, 8)
    p.box((0.2, 1.14, 0.38), (0.13, 0.42, 0.06), "home_red", 0.025, rot=(-0.15, 0, 0.12), seg=1)
    with p.placed(at(0.0, 1.74, 0.0, 0, 0.1, -0.16)) as q:
        q.cyl((0, 0.0, 0), 0.33, 0.04, "ink", "y", seg=18, r=0.01)
        q.cyl((0, 0.17, 0), 0.21, 0.32, "ink", "y", seg=18, r=0.03)
        q.cyl((0, 0.06, 0), 0.216, 0.07, "home_red", "y", seg=18, r=0.0)
    p.cyl((0, 1.55, 0.44), 0.045, 0.28, "home_orange", "z", r2=0.012, seg=8, r=0.0)
    for s in (-1, 1):
        puff(p, (s * 0.12, 1.64, 0.30), 0.036, "ink", 1, 1.0)
        p.rod((s * 0.4, 1.12, 0.05), (s * 0.78, 1.3 + s * 0.1, 0.12), 0.05, "white", seg=8, r=0.02)
        puff(p, (s * 0.82, 1.32 + s * 0.1, 0.13), 0.09, "home_leaf", 1, 0.9)
        p.rod((s * 0.48, 0.5, 0.2), (s * 0.95, 0.02, 0.5), 0.006, "ink", seg=4, r=0.0)
    for y, r in ((0.5, 0.6), (0.68, 0.53), (1.08, 0.425)):
        puff(p, (0, y, r - 0.005), 0.042, "ink", 1, 1.0)
    p.build(50)


def fairy_lights():
    """Lichterkette unter der Dachrinne, 3 m; Ursprung = Traufhöhe an der Wand."""
    p = Model("fairy_lights")
    mats = ("home_neon_pink", "home_neon_gold", "home_neon_green", "home_neon_blue")
    n = 12
    pts = [Vector((-1.5 + 3.0 * k / n, -0.40 - 0.09 * abs(math.sin(math.pi * k / 4)), 0.66)) for k in range(n + 1)]
    p.tube(pts, 0.007, "ink", seg=4)
    for k in range(n):
        c = pts[k].lerp(pts[k + 1], 0.5)
        p.cyl(c + Vector((0, -0.02, 0)), 0.018, 0.04, "ink", "y", seg=6, r=0.0)
        puff(p, c + Vector((0, -0.075, 0)), 0.04, mats[k % 4], 1, 1.3)
    p.build(50)


# --- Hobbys ---------------------------------------------------------------------------------------

def boat_bow():
    """Ein fertig gebautes Boot, das nicht mehr aus dem Haus passt: Der Bug ragt durch die Wand."""
    p = Model("boat_bow")
    n = 9
    rings = []
    for k in range(7):                                                          # Rumpf, von der Wand zum Steven
        t = k / 6
        z = -0.1 + 1.85 * t
        w = 0.92 * (1.0 - t ** 1.9) + 0.02
        keel, top = 0.62 + 0.55 * t ** 2.2, 1.86 + 0.22 * t
        row = []
        for i in range(n):
            a = math.pi * i / (n - 1)
            s = math.sin(a)
            x = -math.cos(a) * w * (0.72 + 0.28 * (1 - s) ** 0.6)
            row.append((x, top - (top - keel) * s ** 0.75, z))
        rings.append(row)
    p.loft(rings, "tint")
    for m in (-1, 1):                                                           # Scheuerleiste und Wasserlinie
        idx = 0 if m < 0 else n - 1
        p.tube([Vector(r[idx]) + Vector((0, 0.02, 0)) for r in rings], 0.045, "wood", seg=6)
        line = 2 if m < 0 else n - 3
        p.tube([Vector(r[line]) + Vector((m * 0.004, 0.0, 0)) for r in rings], 0.02, "white", seg=5)
    p.tube([(0, 0.64, 0.2), (0, 0.72, 0.9), (0, 0.98, 1.45), (0, 1.6, 1.78), (0, 2.2, 1.8)], 0.05, "wood", seg=6)
    p.box((0, 1.9, 0.75), (1.35, 0.05, 1.2), "home_timber", 0.0)
    p.cyl((0, 1.98, 1.35), 0.05, 0.16, "steel", "y", seg=8, r=0.0)
    p.rod((-0.12, 2.03, 1.35), (0.12, 2.03, 1.35), 0.022, "steel", seg=6, r=0.0)
    for m in (-1, 1):                                                           # Bullauge, Anker
        p.torus((m * 0.86, 1.42, 0.45), 0.13, 0.03, "home_sun", "x", 14, 6)
        p.cyl((m * 0.85, 1.42, 0.45), 0.12, 0.02, "home_night", "x", seg=14, r=0.0)
    p.tube(curve([(0.2, 1.95, 1.3), (0.62, 1.8, 1.25), (0.70, 1.4, 1.22), (0.70, 0.95, 1.2)], 3), 0.014, "home_rope", seg=5)
    p.rod((0.70, 0.95, 1.2), (0.70, 0.55, 1.2), 0.025, "ink", seg=6, r=0.0)
    p.tube(curve([(0.50, 0.72, 1.2), (0.55, 0.58, 1.2), (0.70, 0.52, 1.2), (0.85, 0.58, 1.2), (0.90, 0.72, 1.2)], 3), 0.025, "ink", seg=6)
    rnd = random.Random(2)                                                      # ausgebrochene Ziegel am Loch und am Boden
    for k in range(26):
        a = math.tau * k / 26
        x, y = math.cos(a) * 1.12, 1.32 + math.sin(a) * 0.92
        p.box((x + rnd.uniform(-0.05, 0.05), y + rnd.uniform(-0.05, 0.05), 0.045), (0.24, 0.1, 0.13), "home_terra", 0.012,
              rot=(0, 0, a + 1.57 + rnd.uniform(-0.4, 0.4)), seg=1)
    for k in range(9):
        p.box((rnd.uniform(-0.9, 0.9), 0.05, rnd.uniform(0.2, 0.75)), (0.24, 0.1, 0.12), "home_terra", 0.012, rot=(0, rnd.uniform(0, 3), 0), seg=1)
    for s in (-1, 1):                                                           # Stützböcke
        p.rod((s * 0.55, 0.0, 1.05), (s * 0.12, 0.86, 1.0), 0.045, "home_timber", seg=5, r=0.0)
    board(p, (0, 0.34, 1.05), (0.85, 0.07, 0.07), "home_timber", 0.006)
    p.build(44)


def surfboards():
    """Drei Surfbretter an der Wand, 412 km vom nächsten Meer."""
    p = Model("surfboards")
    for x, h, lean, a, stripe in ((-0.55, 2.35, -0.05, "home_sun", "home_red"), (0.0, 2.1, 0.02, "home_water", "white"), (0.52, 1.75, 0.07, "home_pink", "home_beet")):
        with p.placed(at(x, 0.02, 0.36 if x else 0.43, 0, -0.13, lean)) as q:     # das mittlere lehnt vor den beiden anderen
            outline = []
            for k in range(24):
                t = math.tau * k / 24
                y = -math.cos(t)
                outline.append((math.sin(t) * 0.27 * (1.0 - 0.18 * y), h * 0.5 + y * h * 0.5))
            q.merge(lib.prism(outline, X, Y, Z, -0.03, 0.03), a)
            q.plate([(-0.035, 0.12), (0.035, 0.12), (0.035, h - 0.12), (-0.035, h - 0.12)], stripe, 0.03, 0.034)
            q.box((0, 0.3, -0.09), (0.02, 0.16, 0.13), "ink", 0.0)
    p.build(40)


def arrow_sign():
    """Bretterpfeil an der Wand, zeigt nach links."""
    p = Model("arrow_sign")
    p.merge(lib.prism([(-0.72, 0.0), (-0.52, 0.15), (0.62, 0.15), (0.58, 0.05), (0.66, -0.03), (0.6, -0.15), (-0.52, -0.15)], X, Y, Z, 0.01, 0.045), "tint")
    for x in (-0.45, 0.45):
        p.cyl((x, 0.0, 0.048), 0.014, 0.01, "steel", "z", seg=6, r=0.0)
    p.build(36)


def smoker():
    """Räucherofen aus einem alten Tank mit Feuerkammer und Schornstein; steht neben dem Haus. 2,1 × 0,8 m."""
    p = Model("smoker")
    p.turned([(-0.72, 0.0), (-0.72, 0.24), (-0.66, 0.33), (0.55, 0.33), (0.61, 0.24), (0.61, 0.0)], "ink", (0, 0.92, 0), "x", 18)
    p.torus((-0.4, 0.92, 0), 0.335, 0.014, "steel", "x", 18, 4)
    p.torus((0.3, 0.92, 0), 0.335, 0.014, "steel", "x", 18, 4)
    p.turned([(0.6, 0.0), (0.6, 0.26), (1.1, 0.26), (1.14, 0.2), (1.14, 0.0)], "home_rust", (0, 0.72, 0), "x", 16)
    p.box((1.145, 0.72, 0), (0.03, 0.3, 0.26), "ink", 0.01, seg=1)
    p.rod((-0.62, 1.15, 0), (-0.62, 1.95, 0), 0.075, "ink", seg=12, r=0.0)
    p.cyl((-0.62, 2.0, 0), 0.12, 0.05, "ink", "y", seg=12, r=0.0)
    p.rod((-0.3, 1.02, 0.35), (0.3, 1.02, 0.35), 0.02, "home_timber", seg=8, r=0.0)
    for x in (-0.28, 0.28):
        p.rod((x, 1.02, 0.3), (x, 1.02, 0.36), 0.012, "steel", seg=5, r=0.0)
    p.cyl((0.0, 1.12, 0.30), 0.06, 0.03, "white", "z", seg=14, r=0.005)
    p.box((0.012, 1.13, 0.318), (0.045, 0.01, 0.004), "home_red", 0.0, rot=(0, 0, 0.6))
    board(p, (-0.05, 0.62, 0.47), (1.2, 0.04, 0.26), "home_timber", 0.008)
    for x in (-0.5, 0.45):
        for z in (-0.24, 0.24):
            p.rod((x, 0.0, z * 1.25), (x, 0.7, z), 0.03, "ink", seg=6, r=0.0)
    for k in range(5):                                                          # Holz darunter
        p.rod((-0.42 + k * 0.19, 0.08 + 0.0 * k, -0.2), (-0.42 + k * 0.19, 0.08, 0.2), 0.075, "bark", seg=7, r=0.0)
    for k in range(4):
        p.rod((-0.33 + k * 0.19, 0.21, -0.2), (-0.33 + k * 0.19, 0.21, 0.2), 0.072, "bark", seg=7, r=0.0)
    for k in range(3):                                                          # Rippchen auf dem Brett
        p.box((-0.4 + k * 0.17, 0.66, 0.47), (0.12, 0.03, 0.18), "home_steak", 0.01, seg=1)
    p.build(40)


def neon_bbq():
    """Leuchtreklame „BBQ“ mit Flamme, an der Hauswand."""
    p = Model("neon_bbq")
    p.box((0, 0, 0.03), (1.75, 0.72, 0.05), "ink", 0.03, seg=1)
    with p.placed(at(-0.2, 0.0, 0.07)) as q:
        text(q, "BBQ", 0.5, "home_neon_pink", 1, 0.012)
    flame = [(0.0, 0.26), (0.07, 0.12), (0.12, 0.17), (0.17, 0.0), (0.12, -0.17), (0.0, -0.23), (-0.12, -0.17), (-0.16, -0.02), (-0.08, 0.05), (-0.06, 0.14)]
    p.tube([(0.62 + x, y, 0.08) for x, y in flame + flame[:1]], 0.018, "home_neon_gold", seg=5)
    p.tube([(0.62 + x * 0.45, y * 0.45 - 0.09, 0.08) for x, y in flame + flame[:1]], 0.013, "home_neon_pink", seg=5)
    p.build(40)


def amps():
    """Verstärkerturm, Gitarre am Ständer und ein Barhocker: Probe ist immer. 1,9 × 0,8 m."""
    p = Model("amps")
    for y, h in ((0.42, 0.78), (1.20, 0.74)):
        p.box((-0.45, y, 0.33), (0.78, h, 0.42), "ink", 0.03, seg=2)
        p.box((-0.45, y, 0.545), (0.68, h - 0.1, 0.012), "home_stone_dark", 0.0)
        for dx, dy in ((-0.17, 0.16), (0.17, 0.16), (-0.17, -0.16), (0.17, -0.16)):
            p.torus((-0.45 + dx, y + dy, 0.553), 0.125, 0.012, "ink", "z", 14, 4)
            p.cyl((-0.45 + dx, y + dy, 0.553), 0.05, 0.02, "ink", "z", seg=10, r=0.0)
    p.box((-0.45, 1.72, 0.33), (0.74, 0.26, 0.36), "tint", 0.03, seg=2)
    p.box((-0.45, 1.72, 0.512), (0.64, 0.12, 0.012), "home_sand", 0.0)
    for k in range(6):
        p.cyl((-0.70 + k * 0.1, 1.72, 0.525), 0.022, 0.025, "ink", "z", seg=8, r=0.0)
    puff(p, (-0.16, 1.79, 0.52), 0.016, "home_neon_pink", 1, 1.0)
    with p.placed(at(0.42, 0.1, 0.42, -0.15, -0.16, 0.0)) as q:                 # E-Gitarre
        body = [(0.0, 0.0), (0.17, 0.05), (0.2, 0.2), (0.13, 0.32), (0.2, 0.46), (0.17, 0.55), (0.08, 0.47), (-0.06, 0.47), (-0.16, 0.6), (-0.21, 0.5), (-0.13, 0.32), (-0.2, 0.2), (-0.17, 0.05)]
        q.merge(lib.prism(lib.rounded(body, 0.03, 2), X, Y, Z, -0.025, 0.025), "home_red")
        q.plate([(-0.1, 0.12), (0.09, 0.1), (0.1, 0.38), (-0.08, 0.4)], "white", 0.025, 0.029)
        q.box((0, 0.78, 0.035), (0.05, 0.75, 0.025), "home_timber", 0.0)
        q.box((0, 1.2, 0.03), (0.09, 0.17, 0.025), "wood", 0.01, seg=1)
        for y in (0.2, 0.32):
            q.box((0, y, 0.035), (0.09, 0.03, 0.012), "ink", 0.0)
    for s in (-1, 1):
        p.rod((0.42 + s * 0.16, 0.0, 0.5), (0.42, 0.32, 0.32), 0.014, "ink", seg=5, r=0.0)
    p.tube(curve([(0.45, 0.2, 0.47), (0.6, 0.02, 0.65), (0.2, 0.015, 0.75), (-0.1, 0.015, 0.68), (-0.15, 0.3, 0.55), (-0.2, 1.66, 0.54)], 4), 0.010, "home_orange", seg=4)
    p.build(40)


def rig_cooler():
    """Klimagerät außen an der Wand, tropft. Ursprung = Mitte der Rückseite."""
    p = Model("rig_cooler")
    p.box((0, 0, 0.24), (0.86, 0.6, 0.34), "white", 0.035, seg=2)
    p.cyl((-0.12, 0, 0.415), 0.235, 0.02, "home_stone_dark", "z", seg=20, r=0.0)
    with p.placed(at(-0.12, 0, 0.42)) as q:
        q.rotor(0.21, 0.05, 5, "ink", "steel", 0.0, 0.006)
        for r in (0.09, 0.155, 0.22):
            q.torus((0, 0, 0.02), r, 0.006, "steel", "z", 20, 4)
        for k in range(4):
            a = math.pi * k / 4
            q.rod((math.cos(a) * -0.235, math.sin(a) * -0.235, 0.02), (math.cos(a) * 0.235, math.sin(a) * 0.235, 0.02), 0.005, "steel", seg=4, r=0.0)
    for k in range(6):
        p.box((0.28, -0.16 + k * 0.065, 0.413), (0.16, 0.02, 0.012), "home_stone_dark", 0.0)
    for s in (-1, 1):
        p.box((s * 0.32, -0.32, 0.2), (0.04, 0.04, 0.4), "steel", 0.0)
        p.rod((s * 0.32, -0.56, 0.02), (s * 0.32, -0.33, 0.36), 0.016, "steel", seg=5, r=0.0)
    p.tube([(0.36, -0.2, 0.1), (0.5, -0.24, 0.08), (0.52, -0.7, 0.05), (0.52, -1.0, 0.05)], 0.022, "home_stone", seg=6)
    p.build(40)


def rig_fans():
    """Fensterlüfter-Batterie: neun Gehäuselüfter in einer Spanplatte, leuchten blau. Vor ein Fenster."""
    p = Model("rig_fans")
    p.box((0, 0, 0.03), (1.36, 1.42, 0.05), "home_sand", 0.01, seg=1)
    for i in range(3):
        for j in range(3):
            c = (-0.43 + i * 0.43, -0.44 + j * 0.44, 0.075)
            p.box(c, (0.38, 0.38, 0.05), "ink", 0.02, seg=1)
            with p.placed(at(c[0], c[1], 0.105)) as q:
                q.rotor(0.155, 0.045, 7, "home_neon_blue" if (i + j) % 2 else "steel", "ink", 0.0, 0.006)
                q.torus((0, 0, 0.0), 0.168, 0.010, "home_neon_blue", "z", 18, 4)
    p.tube(curve([(0.6, -0.7, 0.05), (0.7, -1.0, 0.08), (0.62, -1.3, 0.06), (0.75, -1.65, 0.05)], 3), 0.02, "ink", seg=5)
    p.build(40)


def inventor_rig():
    """Kessel, Rohre, Manometer und eine Kurbel, die niemand drehen soll. 2,2 m breit an der Wand."""
    p = Model("inventor_rig")
    p.turned([(0.18, 0.0), (0.18, 0.28), (0.3, 0.34), (1.5, 0.34), (1.68, 0.2), (1.7, 0.0)], "gpu_copper", (-0.62, 0, 0.42), "y", 18)
    for y in (0.42, 0.95, 1.4):
        p.torus((-0.62, y, 0.42), 0.345, 0.018, "home_rust", "y", 18, 4)
    for a in range(3):
        t = math.tau * a / 3
        p.rod((-0.62 + math.cos(t) * 0.26, 0.0, 0.42 + math.sin(t) * 0.26), (-0.62 + math.cos(t) * 0.2, 0.24, 0.42 + math.sin(t) * 0.2), 0.03, "ink", seg=6, r=0.0)
    paths = [[(-0.62, 1.66, 0.42), (-0.62, 2.05, 0.42), (-0.2, 2.05, 0.2), (0.55, 2.05, 0.12), (0.55, 2.75, 0.12)],
             [(-0.3, 1.2, 0.38), (0.1, 1.2, 0.25), (0.1, 0.6, 0.2), (0.75, 0.6, 0.2), (0.75, 0.15, 0.2), (1.05, 0.15, 0.2)],
             [(-0.35, 0.8, 0.45), (0.35, 0.85, 0.3), (0.35, 1.5, 0.15), (1.0, 1.5, 0.15), (1.0, 2.75, 0.12)]]
    for path, m, r in zip(paths, ("gpu_copper", "steel", "home_rust"), (0.06, 0.045, 0.05)):
        p.tube(path, r, m, seg=8)
        for c in path[1:-1]:
            puff(p, c, r * 1.35, m, 1, 1.0)
    for x, y, r in ((-0.62, 1.12, 0.12), (0.35, 1.18, 0.10), (0.55, 2.35, 0.09)):
        z = 0.77 if x < -0.5 else 0.23
        p.cyl((x, y, z), r, 0.05, "home_sun", "z", seg=16, r=0.0)
        p.cyl((x, y, z + 0.027), r * 0.84, 0.008, "white", "z", seg=16, r=0.0)
        p.box((x + r * 0.2, y + r * 0.25, z + 0.034), (r * 0.95, 0.012, 0.004), "home_red", 0.0, rot=(0, 0, 0.9))
    p.torus((0.78, 1.5, 0.27), 0.17, 0.022, "home_red", "z", 18, 6)
    for k in range(3):
        a = math.pi * k / 3
        p.rod((0.78 - math.cos(a) * 0.17, 1.5 - math.sin(a) * 0.17, 0.27), (0.78 + math.cos(a) * 0.17, 1.5 + math.sin(a) * 0.17, 0.27), 0.012, "home_red", seg=5, r=0.0)
    p.box((-0.62, 0.62, 0.775), (0.3, 0.22, 0.03), "ink", 0.01, seg=1)
    p.quads([(-0.62, 0.62, 0.2, 0.12)], "home_neon_gold", 0.795)
    p.build(44)


def old_sign():
    """Firmenschild eines Start-ups, das es nicht mehr gibt: hängt nur noch an einer Schraube."""
    p = Model("old_sign")
    with p.placed(at(0, 0, 0.0, 0, 0, -0.13)) as q:
        q.box((0, 0, 0.05), (2.3, 0.62, 0.06), "tint", 0.04, seg=2)
        q.box((0, 0, 0.083), (2.16, 0.48, 0.01), "white", 0.0)
        for x, y in ((-1.05, 0.22), (-1.05, -0.22), (1.05, 0.22), (1.05, -0.22)):
            q.cyl((x, y, 0.085), 0.022, 0.012, "steel", "z", seg=6, r=0.0)
        q.box((0.62, -0.06, 0.092), (0.5, 0.014, 0.004), "home_stone_dark", 0.0, rot=(0, 0, 0.5))
        q.box((0.75, 0.0, 0.092), (0.3, 0.012, 0.004), "home_stone_dark", 0.0, rot=(0, 0, -0.7))
    p.quads([(1.0, 0.36, 0.10, 0.10)], "home_stone_dark", 0.006)
    p.build(36)


def server_grave():
    """Drei ausgemusterte Server als Blumenkübel und ein Grabstein für die Produktion. 1,5 × 0,7 m."""
    p = Model("server_grave")
    p.merge(lib.prism([(-0.26, 0.0), (0.26, 0.0), (0.26, 0.5), (0.18, 0.68), (0.0, 0.74), (-0.18, 0.68), (-0.26, 0.5)], X, Y, Z, 0.02, 0.14), "home_stone")
    puff(p, (0, 0.02, 0.32), 0.34, "home_soil", 2, 0.28)
    for x, a in ((-0.52, 0.12), (0.55, -0.1)):
        with p.placed(at(x, 0.0, 0.26, a)) as q:
            q.box((0, 0.2, 0), (0.28, 0.4, 0.46), "bezel", 0.02, seg=1)
            q.box((0, 0.2, 0.232), (0.24, 0.35, 0.01), "ink", 0.0)
            for k in range(4):
                q.box((-0.02, 0.09 + k * 0.075, 0.239), (0.17, 0.05, 0.008), "steel", 0.0)
            q.box((0, 0.405, 0), (0.24, 0.02, 0.42), "home_soil", 0.0)
            for k in range(7):
                t = math.tau * k / 7
                leaf(q, (0, 0.40, 0), (math.cos(t) * 0.2, 0.68, math.sin(t) * 0.2), 0.09, LEAF if k % 2 else LEAF_DARK, 0.2)
            puff(q, (0, 0.66, 0), 0.07, "home_rose", 1, 0.8)
    p.build(40)


def topiary_swan():
    """Hecke in Form eines Schwans, mit der Nagelschere geschnitten."""
    p = Model("topiary_swan")
    p.box((0, 0.17, 0), (0.95, 0.34, 0.5), "home_terra", 0.04, seg=2)
    p.box((0, 0.345, 0), (0.85, 0.02, 0.4), "home_soil", 0.0)
    puff(p, (0.06, 0.66, 0), 0.40, LEAF, 3, 0.72, 0.03, 1)
    puff(p, (0.38, 0.80, 0), 0.20, LEAF, 2, 0.8, 0.03, 2)
    for s in (-1, 1):
        puff(p, (0.14, 0.74, s * 0.2), 0.26, LEAF_DARK, 2, 0.7, 0.03, 3)
    neck = curve([(-0.26, 0.72, 0), (-0.42, 0.95, 0), (-0.36, 1.22, 0), (-0.24, 1.42, 0), (-0.36, 1.58, 0), (-0.48, 1.53, 0)], 3)
    p.tube(neck, 0.095, LEAF, seg=8)
    puff(p, (-0.46, 1.55, 0), 0.13, LEAF, 2, 0.85)
    p.cyl((-0.63, 1.50, 0), 0.045, 0.16, "home_orange", "x", r2=0.01, seg=8, r=0.0, rot=(0, math.pi, 0))
    p.build(60)


def topiary_balls():
    """Drei perfekte Kugeln auf einem Stamm, dazu die Wasserwaage."""
    p = Model("topiary_balls")
    p.turned([(0.0, 0.0), (0.0, 0.2), (0.32, 0.26), (0.36, 0.28), (0.38, 0.26), (0.36, 0.22), (0.34, 0.0)], "home_terra", (0, 0, 0), "y", 16)
    p.cyl((0, 1.0, 0), 0.03, 1.4, "bark", "y", seg=7, r=0.0)
    for y, r in ((0.72, 0.33), (1.24, 0.25), (1.62, 0.17)):
        puff(p, (0, y, 0), r, LEAF if r > 0.2 else LEAF_DARK, 3 if r > 0.2 else 2, 1.0, 0.02, 4)
    p.box((0.0, 1.81, 0), (0.5, 0.055, 0.03), "home_sun", 0.006, seg=1)
    p.box((0.0, 1.815, 0.017), (0.1, 0.03, 0.004), "home_salad", 0.0)
    p.build(60)


def watch_camera():
    """Überwachungskamera mit Schirm und blinkendem Licht."""
    p = Model("watch_camera")
    p.cyl((0, 0, 0.02), 0.07, 0.04, "steel", "z", seg=12, r=0.0)
    p.rod((0, 0, 0.03), (0, -0.06, 0.2), 0.022, "steel", seg=6, r=0.0)
    with p.placed(at(0, -0.09, 0.3, 0.25, 0.35)) as q:
        q.box((0, 0, 0), (0.13, 0.12, 0.34), "white", 0.03, seg=2)
        q.box((0, 0.075, 0.03), (0.17, 0.015, 0.4), "white", 0.0)
        q.cyl((0, 0, 0.175), 0.045, 0.03, "ink", "z", seg=12, r=0.0)
        puff(q, (0.045, 0.04, 0.17), 0.013, "home_neon_pink", 1, 1.0)
    p.build(40)


def no_board():
    """Tafel mit allem, was hier verboten ist: Ball, Musik, Lüfter, Lächeln."""
    p = Model("no_board")
    p.box((0, 0, 0.02), (0.92, 1.02, 0.03), "white", 0.02, seg=1)
    icons = {(-0.21, 0.27): "ball", (0.21, 0.27): "note", (-0.21, -0.17): "fan", (0.21, -0.17): "smile"}
    for (x, y), what in icons.items():
        with p.placed(at(x, y, 0.036)) as q:
            if what == "ball":
                q.ink(circle(0, 0, 0.085, 14), "ink", 1)
                q.ink(circle(0.02, 0.02, 0.03, 8), "white", 2)
            elif what == "note":
                q.ink(circle(-0.035, -0.06, 0.036, 10), "ink", 1)
                q.ink(rect(-0.004, 0.02, 0.016, 0.16), "ink", 1)
                q.ink([(-0.012, 0.10), (0.07, 0.06), (0.07, 0.03), (-0.012, 0.06)], "ink", 1)
            elif what == "fan":
                for o in tech.blades(0.1, 0.03, 5, 0.6):
                    q.ink(o, "ink", 1)
            else:
                q.ink(circle(0, 0, 0.085, 16), "ink", 1)
                for s in (-1, 1):
                    q.ink(circle(s * 0.03, 0.025, 0.012, 8), "white", 2)
                q.ink([(-0.045, -0.015), (0.045, -0.015), (0.025, -0.045), (-0.025, -0.045)], "white", 2)
            q.torus((0, 0, 0.006), 0.135, 0.016, "home_red", "z", 20, 4)
            q.box((0, 0, 0.008), (0.25, 0.026, 0.008), "home_red", 0.0, rot=(0, 0, -0.785))
    p.quads([(0, -0.42, 0.7, 0.05)], "home_red", 0.036)
    p.build(36)


# --- Gegen das Brummen der Garage -----------------------------------------------------------------

def mattress():
    """Matratze vor dem Fenster, mit Klebeband. Ursprung = Mitte des Fensters."""
    p = Model("mattress")
    with p.placed(at(0, 0, 0.13, 0, 0.0, 0.05)) as q:
        q.box((0, 0, 0), (1.42, 1.62, 0.17), "white", 0.06, seg=3)
        for k in range(6):
            q.box((-0.55 + k * 0.22, 0, 0.0), (0.055, 1.5, 0.176), "home_sky", 0.0)
        for i in range(3):
            for j in range(3):
                q.cyl((-0.44 + i * 0.44, -0.5 + j * 0.5, 0.088), 0.028, 0.012, "home_blue", "z", seg=8, r=0.0)
        for s in (-1, 1):
            q.box((s * 0.62, 0.6, 0.02), (0.4, 0.09, 0.145 + 0.03), "home_stone_dark", 0.0, rot=(0, 0, -s * 0.7))
            q.box((s * 0.62, -0.6, 0.02), (0.4, 0.09, 0.145 + 0.03), "home_stone_dark", 0.0, rot=(0, 0, s * 0.7))
    p.build(40)


def protest_sheet():
    """Bettlaken mit Botschaft, hängt aus dem Fenster im ersten Stock. Ursprung = Fensterbank."""
    p = Model("protest_sheet")
    nx, ny = 14, 6
    bm = bmesh.new()
    front = [[bm.verts.new((-1.15 + 2.3 * i / nx + 0.02 * math.sin(j * 1.1), 0.04 - 1.25 * j / ny + 0.03 * math.sin(i * 0.9) * (j / ny),
              0.12 + 0.035 * math.sin(i * 1.35 + j * 0.35) * (0.3 + j / ny))) for j in range(ny + 1)] for i in range(nx + 1)]
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((front[i][j + 1], front[i + 1][j + 1], front[i + 1][j], front[i][j]))
    back = [bm.faces.new([bm.verts.new(v.co - Vector((0, 0, 0.012))) for v in reversed(f.verts)]) for f in list(bm.faces)]
    p.merge(bm, "white")
    for x in (-1.0, -0.35, 0.35, 1.0):
        p.box((x, 0.06, 0.1), (0.05, 0.12, 0.09), "home_timber", 0.006, seg=1)
    p.build(60)


def ear_muffs():
    """Riesige Ohrenschützer für den Schornstein: Das ganze Haus will Ruhe."""
    p = Model("ear_muffs")
    arc = [(math.cos(math.pi * k / 10) * 0.62, 1.55 + math.sin(math.pi * k / 10) * 0.95, 0) for k in range(11)]
    p.tube(arc, 0.055, "ink", seg=8)
    for s in (-1, 1):
        p.turned([(-0.16, 0.0), (-0.16, 0.22), (-0.10, 0.36), (0.04, 0.38), (0.13, 0.30), (0.16, 0.0)], "home_red", (s * 0.56, 1.42, 0), "x", 18)
        p.cyl((s * 0.72, 1.42, 0), 0.17, 0.05, "ink", "x", seg=16, r=0.0)
    p.build(44)


def porch_bench():
    """Bank für die Veranda, 1,3 m breit, mit Kissen. Sitzhöhe 0,42 m."""
    p = Model("porch_bench")
    for k in range(3):
        board(p, (0, 0.40, 0.18 + k * 0.15), (1.3, 0.035, 0.135), "home_timber", 0.008)
    for k in range(3):
        board(p, (0, 0.60 + k * 0.15, 0.075 - k * 0.012), (1.3, 0.12, 0.03), "home_timber", 0.008)
    for s in (-1, 1):
        board(p, (s * 0.58, 0.2, 0.45), (0.07, 0.4, 0.07), "home_timber", 0.008)
        p.rod((s * 0.58, 0.0, 0.13), (s * 0.58, 0.98, 0.03), 0.038, "home_timber", seg=5, r=0.0)
        board(p, (s * 0.58, 0.62, 0.28), (0.075, 0.035, 0.42), "home_timber", 0.008)
        board(p, (s * 0.58, 0.5, 0.46), (0.05, 0.22, 0.05), "home_timber", 0.006)
    p.box((-0.42, 0.55, 0.16), (0.32, 0.3, 0.1), "tint", 0.045, rot=(-0.2, 0, 0.1), seg=2)
    p.build(40)


# --- In den Händen der Bewohner: Ursprung im Griff, y nach oben, Betrachter bei -z ----------------

def tool_roller():
    p = Model("tool_roller")
    p.rod((0, -0.08, 0), (0, 0.12, 0), 0.022, "home_blue", seg=8, r=0.0)
    p.tube([(0, 0.12, 0), (0, 0.42, 0), (0.13, 0.46, 0), (0.13, 0.52, 0)], 0.010, "steel", seg=5)
    p.cyl((0, 0.53, 0), 0.055, 0.24, "home_water", "x", seg=12, r=0.01)
    p.build(40)


def tool_spatula():
    p = Model("tool_spatula")
    p.rod((0, -0.08, 0), (0, 0.32, 0), 0.016, "ink", seg=7, r=0.0)
    p.box((0, 0.40, 0), (0.13, 0.17, 0.012), "steel", 0.004, seg=1)
    p.box((0, 0.41, -0.03), (0.15, 0.12, 0.045), "home_steak", 0.02, seg=1)
    p.build(40)


def tool_scissors():
    """Nagelschere, für Blobs riesig."""
    p = Model("tool_scissors")
    for s in (-1, 1):
        p.torus((s * 0.045, -0.02, 0), 0.036, 0.010, "home_red", "z", 12, 5)
        p.rod((s * 0.02, 0.02, 0), (-s * 0.045, 0.30, 0), 0.011, "steel", seg=5, r=0.0)
    p.build(40)


def tool_hammer():
    p = Model("tool_hammer")
    p.rod((0, -0.08, 0), (0, 0.27, 0), 0.018, "home_timber", seg=7, r=0.0)
    p.box((0, 0.28, 0), (0.07, 0.075, 0.18), "steel", 0.012, seg=1)
    p.build(40)


def tool_phone():
    p = Model("tool_phone")
    p.box((0, 0.05, 0), (0.09, 0.17, 0.02), "ink", 0.01, seg=1)
    p.quads([(0, 0.05, 0.075, 0.145)], "home_sky", 0.0112)
    p.build(40)


def tool_mug():
    p = Model("tool_mug")
    p.turned([(-0.05, 0.0), (-0.05, 0.05), (0.06, 0.055), (0.06, 0.045), (0.03, 0.043), (0.03, 0.0)], "tint", (0, 0, 0), "y", 12)
    p.torus((0.065, 0.0, 0), 0.03, 0.009, "tint", "z", 10, 5)
    p.build(40)


def tool_dish():
    """Richtantenne aus einem Wok."""
    p = Model("tool_dish")
    p.rod((0, -0.08, 0), (0, 0.16, 0), 0.018, "ink", seg=7, r=0.0)
    p.turned([(-0.02, 0.0), (-0.02, 0.06), (-0.09, 0.2), (-0.10, 0.2), (-0.035, 0.05), (-0.035, 0.0)], "steel", (0, 0.24, 0), "z", 16)
    p.rod((0, 0.24, -0.02), (0, 0.24, -0.2), 0.008, "home_red", seg=5, r=0.0)
    puff(p, (0, 0.24, -0.2), 0.02, "home_neon_pink", 1, 1.0)
    p.build(40)


def tool_guitar():
    """E-Gitarre quer vor dem Bauch; Ursprung = Mitte des Korpus."""
    p = Model("tool_guitar")
    with p.placed(at(0.1, 0.0, 0.0, math.pi, 0, -1.25)) as q:
        body = [(0.0, -0.3), (0.17, -0.25), (0.2, -0.1), (0.13, 0.02), (0.2, 0.16), (0.17, 0.25), (0.08, 0.17), (-0.06, 0.17), (-0.16, 0.3), (-0.21, 0.2), (-0.13, 0.02), (-0.2, -0.1), (-0.17, -0.25)]
        q.merge(lib.prism(lib.rounded(body, 0.03, 2), X, Y, Z, -0.025, 0.025), "tint")
        q.plate([(-0.1, -0.18), (0.09, -0.2), (0.1, 0.08), (-0.08, 0.1)], "white", 0.025, 0.029)
        q.box((0, 0.48, 0.035), (0.05, 0.75, 0.025), "home_timber", 0.0)
        q.box((0, 0.9, 0.03), (0.09, 0.17, 0.025), "wood", 0.01, seg=1)
    p.build(40)


def tool_carton():
    p = Model("tool_carton")
    p.box((0, 0, 0), (0.52, 0.38, 0.38), "card", 0.012, seg=1)
    p.box((0, 0.002, 0), (0.07, 0.382, 0.384), "tape", 0.0)
    p.box((0.15, 0.06, -0.191), (0.13, 0.09, 0.003), "home_red", 0.0)
    p.build(40)


def surf_ride():
    """Surfbrett auf zwei Farbeimern: Trockenübung. Standhöhe 0,34 m."""
    p = Model("surf_ride")
    outline = [(math.sin(math.tau * k / 24) * 0.29, -math.cos(math.tau * k / 24) * 1.05) for k in range(24)]
    p.merge(lib.prism(outline, Z, X, Y, 0.28, 0.34), "home_orange")
    for x in (-0.55, 0.55):
        p.cyl((x, 0.14, 0), 0.15, 0.28, "white", "y", r2=0.17, seg=12, r=0.0)
    p.box((0, 0.342, 0), (1.9, 0.004, 0.05), "white", 0.0)
    p.build(40)


HANDS = [tool_roller, tool_spatula, tool_scissors, tool_hammer, tool_phone, tool_mug, tool_dish, tool_guitar, tool_carton, surf_ride]
PROPS = [nameplate, door_card, directory, papers, cartons, estate_sign, cat_sit, cat_loaf, cat_ladder, sheet_rope, kite, snowman, fairy_lights,
         boat_bow, surfboards, arrow_sign, smoker, neon_bbq, amps, rig_cooler, rig_fans, inventor_rig, old_sign, server_grave, topiary_swan,
         topiary_balls, watch_camera, no_board, mattress, protest_sheet, ear_muffs, porch_bench, *HANDS]
