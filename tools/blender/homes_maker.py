"""Gärten im Wohngebiet, Teil 3: Bastler, Technikfans und die seltenen Besonderheiten.
Siehe build_homes_decor.py."""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from homes_parts import LEAF, LEAF_DARK, SOIL, board, curve, deck, leaf, pole, puff, ring, stone, text, wheel
from homes_play import board_rod, stroke
from swf_lib import X, Y, Z
from tech_parts import Model, circle, rect


# --- Bastler ----------------------------------------------------------------------------------

def moped():
    """Halb zerlegtes Mofa auf Holzklötzen; das Vorderrad lehnt daneben. 0,75 × 1,1 × 1,75."""
    p = Model("moped")
    rear, front = Vector((0, 0.36, 0.60)), Vector((0, 0.36, -0.56))
    wheel(p, rear, 0.265, 0.09, "steel", 10, "dark", 20, fat=0.22)
    # Rahmen: Unterzug, Tank, Schwinge, Gabel ohne Rad
    p.tube(curve([(0, 0.93, -0.36), (0, 0.72, -0.24), (0, 0.44, -0.08), (0, 0.40, 0.18), (0, 0.62, 0.42), (0, 0.72, 0.72)], 4), 0.032, "tint", seg=8)
    for s in (-1, 1):
        p.rod((s * 0.065, 0.40, 0.18), (s * 0.075, 0.36, 0.60), 0.015, "ink", seg=6, r=0.0)
        p.rod((s * 0.070, 0.68, 0.52), (s * 0.075, 0.38, 0.59), 0.020, "steel", seg=7, r=0.0)
        p.rod((s * 0.060, 0.90, -0.375), (s * 0.060, 0.40, -0.545), 0.018, "steel", seg=7, r=0.0)
        p.rod((s * 0.060, 0.55, -0.495), (s * 0.060, 0.38, -0.552), 0.025, "ink", seg=8, r=0.0)
        p.tube([(0, 0.99, -0.345), (s * 0.12, 1.03, -0.33), (s * 0.28, 1.03, -0.22)], 0.013, "steel", seg=6)
        p.rod((s * 0.22, 1.032, -0.262), (s * 0.33, 1.028, -0.185), 0.020, "ink", seg=8, r=0.004)
    p.rod((0, 0.86, -0.395), (0, 0.99, -0.345), 0.027, "tint", seg=8, r=0.0)
    for y, z in ((0.90, -0.378), (0.80, -0.412)):
        p.box((0, y, z), (0.17, 0.03, 0.05), "ink", 0.008, seg=1)
    rows = []                                                                  # Tank
    for z, w, y, h in ((-0.27, 0.030, 0.815, 0.045), (-0.22, 0.085, 0.805, 0.080), (-0.05, 0.105, 0.780, 0.090), (0.08, 0.075, 0.755, 0.065), (0.13, 0.030, 0.740, 0.030)):
        rows.append([(math.cos(a) * w, y + math.sin(a) * h, z) for a in (math.tau * k / 12 for k in range(12))])
    p.loft(rows, "tint")
    p.cyl((0, 0.885, -0.10), 0.030, 0.02, "steel", "y", seg=10, r=0.0)
    p.loft([lib.rounded([(-w, z0 + 0.0), (w, z0), (w, z0 + 0.0001), (-w, z0 + 0.0001)], 0.0) and [(x, y, z) for x, y in tech.lib.rounded([(-w, y0), (w, y0), (w * 0.8, y1), (-w * 0.8, y1)], 0.02, 2)]
            for z, w, y0, y1, z0 in ((0.15, 0.06, 0.755, 0.80, 0), (0.24, 0.10, 0.755, 0.835, 0), (0.52, 0.13, 0.755, 0.845, 0), (0.70, 0.12, 0.765, 0.87, 0), (0.75, 0.09, 0.80, 0.865, 0))], "ink")     # Sitz
    # Motor mit Kühlrippen, offen
    p.box((0, 0.37, 0.09), (0.17, 0.16, 0.24), "steel", 0.035, seg=2)
    p.cyl((0.095, 0.37, 0.12), 0.075, 0.03, "engine", "x", seg=14, r=0.006)
    for k in range(6):
        p.box((0, 0.475 + k * 0.024, 0.02 - k * 0.012), (0.14, 0.010, 0.14), "engine", 0.0)
    p.cyl((0, 0.54, -0.01), 0.045, 0.14, "steel", "y", seg=10, r=0.0)
    p.tube(curve([(0.05, 0.50, -0.09), (0.10, 0.36, -0.16), (0.12, 0.27, 0.02), (0.125, 0.29, 0.35), (0.125, 0.33, 0.50)], 3), 0.020, "home_rust", seg=7)
    p.rod((0.125, 0.325, 0.45), (0.135, 0.37, 0.82), 0.034, "home_rust", seg=9, r=0.006)
    # Schutzblech hinten, Rücklicht; der Scheinwerfer baumelt am Kabel
    fender = [(rear.y + math.sin(a) * 0.31, rear.z + math.cos(a) * 0.31) for a in (math.radians(20 + k * 22) for k in range(6))]
    for (y0, z0), (y1, z1) in zip(fender, fender[1:]):
        bm = lib.prism([(z0, y0), (z1, y1), (rear.z + (z1 - rear.z) * 0.955, rear.y + (y1 - rear.y) * 0.955), (rear.z + (z0 - rear.z) * 0.955, rear.y + (y0 - rear.y) * 0.955)], Z, Y, X, -0.06, 0.06)
        p.merge(bm, "tint")
    p.box((0, 0.545, 0.90), (0.07, 0.05, 0.035), "home_red", 0.012, seg=1)
    p.tube(curve([(0.02, 0.88, -0.40), (0.06, 0.80, -0.52), (0.09, 0.70, -0.50), (0.10, 0.64, -0.54)], 3), 0.0055, "ink", seg=4)
    with p.placed(Matrix.Translation((0.10, 0.575, -0.555)) @ Matrix.Rotation(0.9, 4, "X")) as q:
        q.turned([(-0.05, 0.0), (-0.045, 0.062), (0.0, 0.072), (0.045, 0.045), (0.065, 0.0)], "tint", (0, 0, 0), "z", 14)
        q.cyl((0, 0, -0.052), 0.058, 0.012, "white", "z", seg=14, r=0.004)
    # Holzklötze, Vorderrad, Teile auf einem Tuch
    for z in (0.02, 0.17):
        board(p, (0, 0.10, z), (0.36, 0.20, 0.11), "wood", 0.010)
    board(p, (0, 0.245, 0.095), (0.30, 0.09, 0.28), "home_timber", 0.010)
    with p.placed(Matrix.Translation((-0.40, 0.262, 0.10)) @ Matrix.Rotation(-0.24, 4, "Z") @ Matrix.Rotation(0.18, 4, "Y")) as q:
        wheel(q, (0, 0, 0), 0.265, 0.09, "steel", 10, "dark", 20, fat=0.22)
    deck(p, rect(0.46, -0.30, 0.50, 0.42), 0.0, 0.010, "home_blue", 0.05, 2)
    for x, z, r, m in ((0.34, -0.20, 0.045, "steel"), (0.48, -0.40, 0.030, "engine"), (0.60, -0.24, 0.036, "home_rust")):
        p.cyl((x, 0.022, z), r, 0.026, m, "y", seg=10, r=0.0)
    p.rod((0.36, 0.022, -0.42), (0.58, 0.022, -0.34), 0.010, "steel", seg=5, r=0.0)
    p.cyl((0.585, 0.022, -0.338), 0.020, 0.020, "steel", "y", seg=6, r=0.0)
    p.build(38)


def trestle_bench():
    """Werktisch auf Böcken: Schraubstock, Werkzeugkiste, Lackdosen und ein halbfertiges Funkgerät. 1,7 × 0,7 × 1,3."""
    p = Model("trestle_bench")
    for k in range(4):
        board(p, (0, 0.86, -0.255 + k * 0.17), (1.70, 0.045, 0.164), "wood", 0.008)
    for s in (-1, 1):
        x = s * 0.58
        board(p, (x, 0.80, 0), (0.09, 0.075, 0.66), "home_timber", 0.008)
        for z in (-1, 1):
            for e in (-1, 1):
                board_rod(p, (x + e * 0.03, 0.78, z * 0.22), (x + e * 0.14, 0.0, z * 0.30), 0.045, 0.06, "home_timber")
        board(p, (x, 0.34, 0), (0.05, 0.06, 0.52), "home_timber", 0.006)
    # Schraubstock vorn links
    with p.placed(Matrix.Translation((0.60, 0.885, -0.20))) as q:
        q.box((0, 0.03, 0.02), (0.13, 0.06, 0.16), "home_blue", 0.015, seg=1)
        q.box((0, 0.09, 0.05), (0.15, 0.09, 0.055), "home_blue", 0.014, seg=1)
        q.box((0, 0.09, -0.075), (0.15, 0.09, 0.045), "home_blue", 0.014, seg=1)
        q.box((0, 0.115, 0.018), (0.15, 0.035, 0.012), "steel", 0.0)
        q.box((0, 0.115, -0.046), (0.15, 0.035, 0.012), "steel", 0.0)
        q.rod((0, 0.05, 0.05), (0, 0.05, -0.20), 0.014, "steel", seg=7, r=0.0)
        q.rod((-0.075, 0.075, -0.19), (0.075, 0.025, -0.19), 0.007, "steel", seg=5, r=0.0)
        q.box((0, 0.13, -0.012), (0.10, 0.17, 0.05), "wood", 0.005, seg=1)
    # Funkgerät: offene Platine mit Bauteilen und langer Antenne
    with p.placed(Matrix.Translation((0.08, 0.885, -0.02)) @ Matrix.Rotation(0.18, 4, "Y")) as q:
        q.box((0, 0.012, 0), (0.42, 0.018, 0.30), "pcb", 0.004, seg=1)
        for x, z, w, d, h, m in ((-0.10, 0.03, 0.10, 0.10, 0.03, "ink"), (0.06, 0.07, 0.07, 0.05, 0.05, "steel"), (0.13, -0.05, 0.05, 0.12, 0.035, "ink"), (-0.02, -0.09, 0.16, 0.03, 0.03, "white")):
            q.box((x, 0.021 + h / 2, z), (w, h, d), m, 0.004, seg=1)
        for k in range(4):
            q.cyl((-0.17 + k * 0.045, 0.05, 0.115), 0.015, 0.06, "home_sun" if k % 2 else "home_blue", "y", seg=8, r=0.0)
        q.box((0.02, 0.06, -0.085), (0.012, 0.012, 0.012), "led", 0.003, seg=1)
        q.rod((0.18, 0.02, 0.11), (0.23, 0.42, 0.13), 0.006, "steel", seg=5, r=0.0)
        puff(q, (0.231, 0.425, 0.131), 0.014, "home_red", 1, 1.0)
        q.tube(curve([(-0.21, 0.03, 0.0), (-0.32, 0.02, -0.08), (-0.38, 0.02, 0.06), (-0.50, 0.03, 0.05)], 3), 0.006, "home_red", seg=4)
    # Werkzeugkiste
    with p.placed(Matrix.Translation((-0.52, 0.885, 0.12)) @ Matrix.Rotation(-0.12, 4, "Y")) as q:
        q.box((0, 0.075, 0), (0.40, 0.15, 0.20), "tint", 0.018, seg=1)
        q.box((0, 0.160, 0), (0.41, 0.03, 0.21), "tint_dark", 0.012, seg=1)
        for s in (-1, 1):
            q.box((s * 0.11, 0.145, -0.106), (0.035, 0.055, 0.012), "steel", 0.004, seg=1)
        q.tube([(-0.09, 0.17, 0), (-0.085, 0.215, 0), (0.085, 0.215, 0), (0.09, 0.17, 0)], 0.011, "ink", seg=6)
    # Lackdosen, Hammer, Pinsel
    for x, z, m in ((-0.66, -0.19, "home_red"), (-0.53, -0.22, "home_sun")):
        p.cyl((x, 0.945, z), 0.055, 0.12, "steel", "y", seg=14, r=0.004)
        p.cyl((x, 0.945, z), 0.0565, 0.075, m, "y", seg=14, r=0.0)
        p.cyl((x, 1.004, z), 0.047, 0.004, m, "y", seg=14, r=0.0)
    p.rod((-0.36, 0.898, -0.24), (-0.14, 0.898, -0.18), 0.013, "home_timber", seg=6, r=0.0)
    p.box((-0.375, 0.902, -0.244), (0.035, 0.035, 0.12), "ink", 0.006, rot=(0, 0.27, 0), seg=1)
    # Unter dem Tisch: Reifen und Kiste
    p.torus((-0.12, 0.06, 0.04), 0.20, 0.06, "tire", "y", 18, 7)
    p.torus((-0.09, 0.175, 0.05), 0.20, 0.06, "tire", "y", 18, 7)
    p.build(38)


def log_pile():
    """Holzstapel mit Wellblechdach, davor Hackklotz mit Axt. 1,7 × 1,3 × 1,25."""
    p = Model("log_pile")
    rnd = random.Random(8)
    for s in (-1, 1):
        for z in (0.08, 0.50):
            board_rod(p, (s * 0.80, 0, z), (s * 0.80, 1.05 if z > 0.3 else 1.18, z), 0.06, 0.06, "home_timber")
        board(p, (0, 0.05, 0.29 + s * 0.18), (1.56, 0.06, 0.06), "home_timber", 0.0)
    r = 0.105
    row, y = 0, 0.08 + r
    while y < 0.95:
        n = 7 if row % 2 == 0 else 6
        for k in range(n):
            q = r * rnd.uniform(0.88, 1.0)
            x = (k - (n - 1) / 2) * r * 2.04
            z0 = 0.02 + rnd.uniform(-0.03, 0.03)
            p.cyl((x, y - (r - q) * 0.5, 0.29 + z0), q, 0.52, "home_timber", "z", seg=9, r=0.0)
            p.cyl((x, y - (r - q) * 0.5, 0.29 + z0), q * 0.84, 0.526, "home_sand", "z", seg=9, r=0.0)
        y += r * 1.76
        row += 1
    # Wellblech, nach hinten geneigt
    n = 18
    rings = []
    for z, h in ((-0.10, 1.245), (0.68, 1.045)):
        top = [(-0.93 + 1.86 * k / n, h + (0.016 if k % 2 else -0.016), z) for k in range(n + 1)]
        rings.append(top + [(x, yy - 0.012, zz) for x, yy, zz in reversed(top)])
    p.loft(rings, "home_rust")
    # Hackklotz mit Axt und Scheiten
    with p.placed(Matrix.Translation((0.32, 0, -0.52))) as q:
        q.turned([(0.0, 0.0), (0.0, 0.205), (0.05, 0.185), (0.36, 0.180), (0.36, 0.0)], "home_timber", (0, 0, 0), "y", 12)
        q.cyl((0, 0.361, 0), 0.158, 0.006, "home_sand", "y", seg=12, r=0.0)
        with q.placed(Matrix.Translation((0.03, 0.365, 0.0)) @ Matrix.Rotation(-0.75, 4, "Z")) as a:
            a.rod((-0.02, 0.055, 0), (0.50, 0.090, 0), 0.015, "home_red", seg=7, r=0.0)
            a.plate([(-0.055, -0.045), (0.050, -0.045), (0.030, 0.045), (0.026, 0.105), (-0.026, 0.105), (-0.030, 0.045)], "steel", -0.014, 0.014, 0.005, 1)
    for x, z, a in ((-0.26, -0.40, 0.4), (-0.06, -0.60, 1.2), (-0.40, -0.62, 2.3)):
        with p.placed(Matrix.Translation((x, 0.0, z)) @ Matrix.Rotation(a, 4, "Y")) as q:
            q.plate([(-0.085, 0.0), (0.085, 0.0), (0.0, 0.115)], "wood", -0.17, 0.17, 0.012, 1)
    p.build(38)


def rocket():
    """Selbstgebaute Rakete „TO THE CLOUD“ auf einer Palette, mit Zündkasten. 1,6 × 3,05 × 1,4."""
    p = Model("rocket")
    for k in range(5):
        board(p, (0, 0.13, -0.40 + k * 0.20), (1.0, 0.03, 0.155), "wood", 0.006)
    for x in (-0.42, 0.0, 0.42):
        board(p, (x, 0.058, 0), (0.09, 0.115, 0.94), "home_timber", 0.006)
    c = Vector((0, 0.145, 0))
    # Startschiene
    board_rod(p, (0.0, 0.14, 0.33), (0.0, 2.55, 0.33), 0.06, 0.06, "home_red")
    for s in (-1, 1):
        board_rod(p, (0.0, 1.05, 0.34), (s * 0.40, 0.14, 0.42), 0.04, 0.04, "home_red")
    for y in (0.85, 1.75):
        p.box((0, y, 0.27), (0.05, 0.05, 0.12), "steel", 0.008, seg=1)
    # Rumpf aus Rohrstücken mit Schellen, Düse, Nase
    p.turned([(0.10, 0.0), (0.10, 0.150), (0.22, 0.105), (0.30, 0.085), (0.30, 0.0)], "dark", c, "y", 18)
    p.turned([(0.27, 0.0), (0.27, 0.185), (0.33, 0.215), (1.95, 0.215), (2.02, 0.200), (2.02, 0.0)], "white", c, "y", 22)
    for y in (0.52, 1.10, 1.82):
        p.torus(c + Vector((0, y, 0)), 0.216, 0.012, "steel", "y", 22, 5)
    p.torus(c + Vector((0, 1.20, 0)), 0.2145, 0.006, "tint", "y", 22, 4)
    p.turned([(1.99, 0.0), (1.99, 0.205), (2.01, 0.218), (2.10, 0.212), (2.30, 0.170), (2.50, 0.105), (2.64, 0.045), (2.68, 0.022), (2.68, 0.0)], "tint", c, "y", 22)
    p.rod(c + Vector((0, 2.66, 0)), c + Vector((0, 2.86, 0)), 0.009, "steel", seg=5, r=0.0)
    puff(p, c + Vector((0, 2.88, 0)), 0.024, "home_red", 2, 1.0)
    for k in range(4):                                                         # Leitwerk
        with p.placed(Matrix.Translation(c) @ Matrix.Rotation(math.pi / 4 + k * math.pi / 2, 4, "Y")) as q:
            q.plate([(0.20, 0.36), (0.42, 0.10), (0.47, 0.12), (0.47, 0.40), (0.36, 0.62), (0.20, 0.84)], "tint", -0.013, 0.013, 0.03, 2)
    # Bullauge, darin ein Zwerg auf dem Weg nach oben
    with p.on("-z", c + Vector((0, 1.47, -0.205))) as q:
        q.torus((0, 0, 0.008), 0.105, 0.020, "steel", "z", 20, 6)
        q.cyl((0, 0, 0.006), 0.092, 0.012, "home_night", "z", seg=18, r=0.0)
        puff(q, (0, -0.030, 0.012), 0.050, "home_skin", 2, 0.9)
        q.turned([(0.0, 0.0), (0.0, 0.050), (0.072, 0.010), (0.075, 0.0)], "home_red", (0, 0.004, 0.014), "y", 10)
        puff(q, (0, -0.032, 0.064), 0.012, "home_skin", 1, 1.0)
        for s in (-1, 1):
            puff(q, (s * 0.020, -0.018, 0.056), 0.006, "ink", 1, 1.0)
        for k in range(6):
            a = math.tau * k / 6
            q.cyl((math.cos(a) * 0.105, math.sin(a) * 0.105, 0.026), 0.008, 0.008, "ink", "z", seg=6, r=0.0)
    # Schrift senkrecht auf dem Rumpf: gewölbt aufgelegt
    label = Model("tmp")
    text(label, "CLOUD", 0.205, "ink", 1, 0.02, (0, 0), 0.0)
    step = math.tau / 22                                                       # Schrift liegt Fläche für Fläche auf dem Rumpf
    for k in range(-3, 4):
        cut_y = (k + 0.5) * step * 0.2165
        bmesh.ops.bisect_plane(label.bm, geom=[*label.bm.verts, *label.bm.edges, *label.bm.faces], plane_co=(0, cut_y, 0), plane_no=(0, 1, 0), dist=1e-6)
    for v in label.bm.verts:
        x, y = v.co.x, v.co.y
        a = y / 0.2165                                                         # quer zur Schrift um den Rumpf
        mid = (math.floor(a / step - 0.5) + 1.0) * step
        r = 0.215 * math.cos(step / 2) / math.cos(a - mid) + 0.002
        v.co = c + Vector((math.sin(a) * r, 0.80 + x * 0.88, -math.cos(a) * r))
    bmesh.ops.recalc_face_normals(label.bm, faces=label.bm.faces)
    for f in label.bm.faces:
        f.normal_update()
        out = f.calc_center_median() - c
        if f.normal.dot(Vector((out.x, 0, out.z))) < 0:
            f.normal_flip()
    p.merge(label.bm)
    # Zündkasten mit Kabel, Feuerlöscher (man weiß ja nie)
    p.box((-0.66, 0.13, -0.42), (0.24, 0.26, 0.20), "home_red", 0.018, seg=1)
    p.rod((-0.66, 0.24, -0.42), (-0.66, 0.42, -0.42), 0.014, "steel", seg=6, r=0.0)
    p.rod((-0.78, 0.425, -0.42), (-0.54, 0.425, -0.42), 0.018, "home_timber", seg=8, r=0.005)
    with p.on("-z", (-0.66, 0.13, -0.5205)) as q:
        q.ink([(0, 0.075), (0.075, -0.055), (-0.075, -0.055)], "home_sun", 1)
        q.quads([(0, 0.010, 0.014, 0.055), (0, -0.035, 0.014, 0.014)], "ink", 0.0014)
    p.tube(curve([(-0.55, 0.05, -0.40), (-0.42, 0.012, -0.62), (-0.10, 0.012, -0.66), (0.08, 0.012, -0.52), (0.04, 0.16, -0.30), (0.02, 0.30, -0.12)], 4), 0.009, "ink", seg=5)
    p.turned([(0.0, 0.0), (0.0, 0.062), (0.02, 0.068), (0.32, 0.068), (0.385, 0.035), (0.40, 0.024), (0.40, 0.0)], "home_red", (0.66, 0, -0.30), "y", 14)
    p.box((0.66, 0.42, -0.31), (0.035, 0.04, 0.09), "ink", 0.008, seg=1)
    p.tube(curve([(0.66, 0.41, -0.35), (0.72, 0.38, -0.40), (0.735, 0.24, -0.385), (0.73, 0.16, -0.375)], 3), 0.010, "ink", seg=5)
    p.torus((0.66, 0.20, -0.30), 0.0685, 0.004, "white", "y", 14, 4)
    p.build(38)


# --- Technikfans ------------------------------------------------------------------------------

def sat_dish():
    """Satellitenschüssel auf Mast. 1,15 × 2,0 × 0,9; schaut schräg nach oben und vorn."""
    p = Model("sat_dish")
    p.box((0, 0.04, 0.10), (0.42, 0.08, 0.42), "concrete", 0.015, seg=1)
    p.rod((0, 0.06, 0.10), (0, 1.30, 0.10), 0.035, "steel", seg=10, r=0.0)
    p.box((0, 1.34, 0.07), (0.09, 0.16, 0.12), "dark", 0.012, seg=1)
    with p.placed(Matrix.Translation((0, 1.42, 0.0)) @ Matrix.Rotation(math.radians(32), 4, "X")) as q:
        prof = [(0.07 - 0.21 * (r / 0.56) ** 2, r) for r in (0.0, 0.14, 0.28, 0.42, 0.56)]
        back = [(z + 0.014, r * 1.004) for z, r in reversed(prof)]
        q.turned([prof[0], *prof[1:], (prof[-1][0] - 0.006, 0.572), (prof[-1][0] + 0.012, 0.574), *back[:-1], (0.086, 0.0)], "tint_light", (0, 0, 0), "z", 26)
        q.tube([(0, -0.50, -0.09), (0, -0.44, -0.34), (0, -0.16, -0.52)], 0.014, "steel", seg=6)
        for s in (-1, 1):
            pole(q, (s * 0.46, -0.12, -0.075), (0, -0.12, -0.52), 0.007, "steel", 4)
        q.rod((0, -0.17, -0.55), (0, -0.09, -0.46), 0.036, "tint", seg=10, r=0.008)
        q.turned([(prof[3][0] - 0.004, 0.425), (prof[4][0] - 0.004, 0.545), (prof[4][0] + 0.004, 0.545), (prof[3][0] + 0.004, 0.425)], "tint", (0, 0, 0), "z", 26)       # farbiger Rand
        q.box((0, 0, 0.10), (0.12, 0.16, 0.06), "dark", 0.012, seg=1)
    p.tube(curve([(0.0, 1.05, 0.14), (0.05, 0.70, 0.15), (0.03, 0.30, 0.15), (0.10, 0.02, 0.22), (0.35, 0.012, 0.40)], 3), 0.008, "ink", seg=5)
    p.build(38)


def solar_rack():
    """Zwei Solarpaneele auf einem Gestell. 2,2 × 1,5 × 1,45, nach vorn geneigt."""
    p = Model("solar_rack")
    tilt = math.radians(38)
    lift = Matrix.Translation((0, 0.86, 0.0)) @ Matrix.Rotation(-(math.pi / 2 - tilt), 4, "X")
    with p.placed(lift @ tech.face("-z", (0, 0, 0))) as q:
        for s in (-1, 1):
            x = s * 0.545
            q.box((x, 0, -0.018), (1.06, 1.62, 0.036), "steel", 0.006, seg=1)
            q.quads([(x, 0, 1.00, 1.56)], "white", 0.0006)
            cells = [(x - 0.5 + 1.0 * (i + 0.5) / 4, -0.78 + 1.56 * (j + 0.5) / 6, 1.0 / 4 - 0.014, 1.56 / 6 - 0.014) for i in range(4) for j in range(6)]
            q.quads(cells, "home_panel", 0.0014)
            q.quads([(cx, cy, 0.004, ch) for cx, cy, _w, ch in cells], "steel", 0.0020)
        for y in (-0.45, 0.45):
            q.box((0, y, -0.055), (2.14, 0.045, 0.04), "steel", 0.004, seg=1)
    for s in (-1, 1):
        x = s * 0.78
        lo = lift @ tech.face("-z", (0, 0, 0)) @ Vector((x, -0.45, -0.075))
        hi = lift @ tech.face("-z", (0, 0, 0)) @ Vector((x, 0.45, -0.075))
        board_rod(p, lo, (lo.x, 0.05, lo.z), 0.045, 0.045, "steel")
        board_rod(p, hi, (hi.x, 0.05, hi.z), 0.045, 0.045, "steel")
        board_rod(p, (lo.x, 0.10, lo.z), (hi.x, 0.10, hi.z), 0.035, 0.035, "steel")
        board_rod(p, (lo.x, 0.12, lo.z), hi - Vector((0, 0.10, 0)), 0.025, 0.025, "steel")
        for z in (lo.z, hi.z):
            p.box((x, 0.035, z), (0.24, 0.07, 0.24), "concrete", 0.012, seg=1)
    # Wechselrichter am hinteren Fuß
    zb = max(lo.z, hi.z)
    p.box((0.40, 0.42, zb - 0.02), (0.34, 0.42, 0.14), "enclosure", 0.03, seg=1)
    board(p, (0, 0.42, zb + 0.02), (1.56, 0.04, 0.03), "steel", 0.0)
    with p.on("-z", (0.40, 0.46, zb - 0.0905)) as q:
        q.plate(rect(0, 0.05, 0.18, 0.09), "ink", 0.0, 0.003, 0.012, 2)
        tech.bolt(q, 0, -0.085, 0.11, "home_sun", 1)
        q.box((0.05, 0.05, 0.004), (0.014, 0.014, 0.004), "led", 0.0)
    p.build(38)


def weather_station():
    """Wetterstation: Lamellenhütte, Fahne, Regenmesser. Den Windmesser (weather_cups) setzt das Spiel auf die Spitze (0,34 | 2,45). 2,45 hoch."""
    p = Model("weather_station")
    p.rod((0, 0, 0), (0, 2.42, 0), 0.028, "white", seg=10, r=0.0)
    p.box((0, 0.03, 0), (0.30, 0.06, 0.30), "concrete", 0.012, seg=1)
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        pole(p, (0, 0.95, 0), (math.cos(a) * 0.52, 0.0, math.sin(a) * 0.52), 0.012, "white", 6)
    p.rod((-0.36, 2.25, 0), (0.36, 2.25, 0), 0.016, "white", seg=7, r=0.0)
    p.rod((0.34, 2.24, 0), (0.34, 2.45, 0), 0.012, "steel", seg=7, r=0.0)
    # Lamellenhütte
    for k in range(6):
        p.turned([(0.0, 0.0), (0.0, 0.125), (0.012, 0.128), (0.030, 0.075), (0.030, 0.0)], "white", (0, 1.48 + k * 0.040, -0.13), "y", 14)
    p.turned([(0.0, 0.0), (0.0, 0.135), (0.02, 0.13), (0.05, 0.05), (0.055, 0.0)], "tint", (0, 1.72, -0.13), "y", 14)
    p.box((0, 1.60, -0.02), (0.05, 0.05, 0.12), "steel", 0.006, seg=1)
    # Windfahne
    p.rod((-0.34, 2.24, 0), (-0.34, 2.42, 0), 0.010, "steel", seg=6, r=0.0)
    with p.placed(Matrix.Translation((-0.34, 2.44, 0)) @ Matrix.Rotation(0.6, 4, "Y")) as q:
        pole(q, (0, 0, -0.24), (0, 0, 0.18), 0.009, "ink", 5)
        q.merge(lib.prism([(0.10, -0.075), (0.27, -0.10), (0.27, 0.10), (0.10, 0.075), (0.06, 0.0)], Z, Y, X, -0.005, 0.005), "tint")
        q.turned([(-0.32, 0.0), (-0.23, 0.032), (-0.22, 0.0)], "tint", (0, 0, 0), "z", 8)
        puff(q, (0, 0, 0), 0.022, "ink", 1, 1.0)
    # Regenmesser und kleines Solarmodul, Anzeige am Mast
    p.turned([(0.0, 0.0), (0.0, 0.060), (0.20, 0.060), (0.23, 0.075), (0.225, 0.066), (0.14, 0.0)], "ink", (0.17, 1.20, 0), "y", 12)
    p.box((0.075, 1.24, 0), (0.13, 0.03, 0.03), "steel", 0.0)
    with p.placed(Matrix.Translation((0, 1.98, -0.09)) @ Matrix.Rotation(-0.8, 4, "X")) as q:
        q.box((0, 0, 0), (0.26, 0.20, 0.018), "home_panel", 0.005, seg=1)
        q.box((0, 0, -0.0095), (0.004, 0.19, 0.001), "steel", 0.0)
        q.box((0, 0, -0.0095), (0.25, 0.004, 0.001), "steel", 0.0)
    p.box((0, 1.12, -0.05), (0.20, 0.26, 0.07), "enclosure", 0.018, seg=1)
    with p.on("-z", (0, 1.15, -0.0855)) as q:
        q.plate(rect(0, 0, 0.14, 0.10), "ink", 0.0, 0.003, 0.010, 2)
        q.quads([(-0.045 + k * 0.022, -0.030 + h / 2, 0.012, h) for k, h in enumerate((0.02, 0.035, 0.028, 0.050, 0.060))], "led", 0.004)
    p.build(38)


def weather_cups():
    """Schalenkreuz des Windmessers, dreht sich um y. Ø 0,42."""
    p = Model("weather_cups")
    p.cyl((0, 0.01, 0), 0.022, 0.05, "ink", "y", seg=10, r=0.004)
    for k in range(3):
        with p.placed(Matrix.Rotation(math.tau * k / 3, 4, "Y")) as q:
            pole(q, (0, 0.015, 0), (0.17, 0.015, 0), 0.006, "ink", 5)
            q.turned([(-0.040, 0.0), (-0.034, 0.024), (-0.012, 0.042), (0.004, 0.044), (-0.008, 0.036), (-0.028, 0.0)], "home_red", (0.185, 0.015, 0), "z", 12)
    p.build(40)


def mower():
    """Mähroboter „Mowbius“ mit liegender Acht auf der Haube. 0,46 × 0,27 × 0,62, fährt nach vorn."""
    p = Model("mower")
    def plan(w, z0, z1, r):
        return lib.rounded([(-w, z1), (w, z1), (w * 0.88, z0), (-w * 0.88, z0)], [r * 0.7, r * 0.7, r, r], 4)
    rows = [(0.055, 0.195, -0.275, 0.265, 0.09), (0.075, 0.215, -0.295, 0.285, 0.10), (0.125, 0.220, -0.300, 0.290, 0.11)]
    p.loft([[(x, y, z) for x, z in plan(w, z0, z1, r)] for y, w, z0, z1, r in rows], "ink")
    rows = [(0.118, 0.212, -0.290, 0.282, 0.11), (0.165, 0.198, -0.262, 0.262, 0.11), (0.205, 0.160, -0.195, 0.215, 0.10), (0.225, 0.105, -0.110, 0.150, 0.07), (0.228, 0.03, -0.03, 0.05, 0.02)]
    p.loft([[(x, y, z) for x, z in plan(w, z0, z1, r)] for y, w, z0, z1, r in rows], "tint")
    for s in (-1, 1):
        p.cyl((s * 0.205, 0.105, 0.150), 0.105, 0.055, "tire", "x", seg=18, r=0.010)
        p.cyl((s * 0.218, 0.105, 0.150), 0.060, 0.045, "home_sun", "x", seg=12, r=0.006)
        for k in range(9):
            a = math.tau * k / 9
            p.box((s * 0.205, 0.105 + math.cos(a) * 0.104, 0.150 + math.sin(a) * 0.104), (0.056, 0.012, 0.020), "tire", 0.0, rot=(math.atan2(math.sin(a), math.cos(a)), 0, 0))
        p.cyl((s * 0.10, 0.038, -0.215), 0.038, 0.03, "tire", "x", seg=10, r=0.0)
        # Augen: zwei Sensoren mit Lid, wirkt konzentriert
        with p.placed(Matrix.Translation((s * 0.075, 0.165, -0.262)) @ Matrix.Rotation(math.radians(-24), 4, "X") @ tech.face("-z", (0, 0, 0))) as q:
            q.cyl((0, 0, 0.0), 0.040, 0.022, "white", "z", seg=16, r=0.004)
            q.cyl((-s * 0.006, -0.003, 0.010), 0.021, 0.008, "ink", "z", seg=12, r=0.0)
            q.box((0, 0.028, 0.008), (0.085, 0.026, 0.016), "tint_dark", 0.005, rot=(0, 0, s * 0.18), seg=1)
    with p.on("+y", (0, 0.2285, 0.02)) as q:
        pts = [(math.sin(math.tau * k / 28) * 0.082, math.sin(2 * math.tau * k / 28) * 0.036) for k in range(28)]
        stroke(q, pts + [pts[0]], 0.016, "white")
    p.box((0, 0.232, 0.150), (0.05, 0.022, 0.05), "home_red", 0.008, seg=1)       # Stoppknopf
    p.box((0, 0.150, 0.275), (0.10, 0.018, 0.02), "led", 0.005, rot=(0.4, 0, 0), seg=1)
    p.build(38)


def mower_dock():
    """Ladestation mit kleinem Dach für den Mähroboter; Einfahrt vorn. 0,75 × 0,55 × 0,95."""
    p = Model("mower_dock")
    deck(p, rect(0, 0, 0.66, 0.92), 0.0, 0.022, "ink", 0.05, 2, 0.008)
    for s in (-1, 1):
        p.tube([(s * 0.33, 0.0, -0.18), (s * 0.33, 0.40, -0.10), (s * 0.33, 0.44, 0.10), (s * 0.33, 0.40, 0.36), (s * 0.33, 0.0, 0.42)], 0.016, "white", seg=6)
    top = curve([(0, 0.40, -0.34), (0, 0.47, -0.10), (0, 0.49, 0.10), (0, 0.44, 0.34), (0, 0.38, 0.46)], 2)
    p.loft([[(x, v.y + d, v.z) for x, d in ((-0.37, -0.03), (-0.34, 0.0), (0.34, 0.0), (0.37, -0.03), (0.37, -0.045), (0.34, -0.016), (-0.34, -0.016), (-0.37, -0.045))] for v in top], "tint")
    p.box((0, 0.16, 0.38), (0.26, 0.30, 0.10), "enclosure", 0.025, seg=1)
    p.box((0, 0.25, 0.327), (0.03, 0.03, 0.008), "led", 0.003, seg=1)
    for s in (-1, 1):
        p.box((s * 0.05, 0.12, 0.318), (0.022, 0.05, 0.03), "tape", 0.004, seg=1)
    with p.on("+y", (0, 0.0228, -0.12)) as q:
        for k in range(3):
            stroke(q, [(-0.10, -0.12 + k * 0.10), (0, -0.05 + k * 0.10), (0.10, -0.12 + k * 0.10)], 0.026, "home_sun")
    p.build(38)


def localhost_hut():
    """Gartenhütte als Heimserver: Rack hinter offener Klappe, Schild „LOCALHOST“. 1,0 × 1,45 × 0,85."""
    p = Model("localhost_hut")
    w, z0, z1, y0 = 0.42, -0.34, 0.34, 0.16
    for sx in (-1, 1):
        for sz in (-1, 1):
            board(p, (sx * 0.36, 0.08, sz * 0.28), (0.09, 0.16, 0.09), "concrete", 0.008)
    for k in range(6):                                                         # Seiten und Rückwand aus Brettern
        y = y0 + 0.075 + k * 0.155
        for s in (-1, 1):
            board(p, (s * w, y, 0), (0.028, 0.149, z1 - z0), "home_timber" if k % 2 else "bark", 0.006)
        board(p, (0, y, z1), (2 * w - 0.02, 0.149, 0.028), "home_timber" if k % 2 else "bark", 0.006)
    for s in (-1, 1):
        for z in (z0, z1):
            board(p, (s * w, y0 + 0.47, z), (0.06, 0.96, 0.06), "white", 0.008)
    p.box((0, y0 + 0.02, 0), (2 * w, 0.04, z1 - z0), "wood", 0.0)
    p.box((0, y0 + 0.48, 0.06), (0.74, 0.90, 0.50), "rack_dark", 0.012, seg=1)
    for k in range(6):                                                         # Einschübe
        y = y0 + 0.12 + k * 0.145
        p.box((0, y, -0.205), (0.64, 0.118, 0.05), "bezel" if k % 3 else "tint", 0.008, seg=1)
        with p.on("-z", (0, y, -0.2306)) as q:
            q.quads([(-0.05 + j * 0.036, 0.0, 0.020, 0.070) for j in range(9)], "ink", 0.0006)
            for j, m in enumerate(("led", "led", "blink") if k % 2 else ("led", "blink", "led")):
                q.box((-0.27 + j * 0.045, 0.0, 0.002), (0.020, 0.020, 0.004), m, 0.0)
    # Dach mit Dachpappe, davor das Schild
    for s in (-1, 1):
        with p.placed(Matrix.Translation((0, 1.385, 0)) @ Matrix.Rotation(-s * 0.52, 4, "Z")) as q:
            q.box((s * 0.28, 0, 0), (0.58, 0.035, 0.94), "tint", 0.010, seg=1)
    p.plate([(-w, 1.10), (w, 1.10), (0, 1.365)], "wood", z0 - 0.005, z0 + 0.02)
    p.plate([(-w, 1.10), (w, 1.10), (0, 1.365)], "wood", z1 - 0.02, z1)
    p.box((0, 1.135, z0 - 0.025), (0.66, 0.125, 0.025), "white", 0.010, seg=1)
    with p.on("-z", (0, 1.135, z0 - 0.0378)) as q:
        text(q, "LOCALHOST", 0.098, "ink", 1, 0.016)
    # Klappe steht offen, Kabel ins Haus, Lüfter an der Seite
    with p.placed(Matrix.Translation((-w - 0.01, y0 + 0.04, z0 - 0.02)) @ Matrix.Rotation(math.radians(148), 4, "Y")) as q:
        q.box((0.40, 0.43, 0), (0.78, 0.86, 0.025), "home_timber", 0.008, seg=1)
        for y in (0.12, 0.74):
            q.box((0.40, y, 0.020), (0.72, 0.07, 0.018), "white", 0.005, seg=1)
        q.plate([(0.05, 0.16), (0.13, 0.16), (0.75, 0.70), (0.67, 0.70)], "white", 0.011, 0.029)
    with p.on("+x", (w + 0.014, y0 + 0.62, 0.05)) as q:
        q.torus((0, 0, 0.01), 0.115, 0.014, "ink", "z", 18, 5)
        q.cyl((0, 0, 0.004), 0.108, 0.006, "ink", "z", seg=18, r=0.0)
        q.rotor(0.095, 0.026, 5, "steel", "steel", 0.010, 0.015)
    p.tube(curve([(0.30, 0.30, 0.36), (0.36, 0.06, 0.44), (0.50, 0.012, 0.56), (0.60, 0.012, 0.80)], 4), 0.016, "ink", seg=6)
    p.build(38)


# --- Seltene Besonderheiten -------------------------------------------------------------------

def trunk(p, pts, radii, seg=10, mat="bark"):
    """Stamm oder Ast mit abnehmender Dicke."""
    pts = [Vector(v) for v in pts]
    rings = []
    up = Vector(X)
    for i, c in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(up).normalized()
        up = side.cross(d).normalized()
        rings.append([c + (up * math.cos(k * math.tau / seg) + side * math.sin(k * math.tau / seg)) * radii[i] * (1.0 + 0.07 * math.sin(k * 2.7 + i)) for k in range(seg)])
    return p.loft(rings, mat)


def crown(p, blobs):
    for k, (x, y, z, r, m) in enumerate(blobs):
        puff(p, (x, y, z), r, m, 3, 0.82, 0.10, k + 3)


def treehouse():
    """Baumhaus mit Strickleiter und Flagge. 3,6 × 5,9 × 3,6; Leiter vorn."""
    p = Model("treehouse")
    trunk(p, [(0, -0.10, 0.10), (0.0, 0.25, 0.08), (0.03, 1.1, 0.05), (-0.02, 2.2, 0.10), (0.05, 3.3, 0.45), (0.10, 4.2, 0.70)], (0.50, 0.33, 0.27, 0.25, 0.20, 0.12), 12)
    for a in (0.6, 2.4, 4.4, 5.6):                                             # Wurzelanläufe
        trunk(p, [(math.cos(a) * 0.20, 0.34, 0.09 + math.sin(a) * 0.20), (math.cos(a) * 0.42, 0.08, 0.09 + math.sin(a) * 0.42), (math.cos(a) * 0.72, -0.05, 0.09 + math.sin(a) * 0.72)], (0.11, 0.10, 0.04), 6)
    for pts, r in (([(-0.02, 1.95, 0.10), (0.62, 2.55, 0.30), (1.25, 3.35, 0.55)], (0.15, 0.11, 0.06)), ([(0.0, 2.0, 0.1), (-0.65, 2.7, 0.45), (-1.15, 3.45, 0.75)], (0.14, 0.10, 0.06)),
                   ([(0.02, 1.75, 0.05), (0.75, 1.98, -0.05), (1.55, 2.12, -0.05)], (0.12, 0.10, 0.07))):
        trunk(p, pts, r, 8)
    # Plattform auf Balken mit Kopfbändern
    y = 2.32
    for z in (-0.72, 0.10):
        board(p, (0, y - 0.10, z), (2.05, 0.13, 0.09), "home_timber", 0.01)
    for s in (-1, 1):
        for z in (-0.72,):
            board_rod(p, (s * 0.15, 1.45, -0.12), (s * 0.80, y - 0.12, z), 0.075, 0.075, "home_timber")
    for k in range(11):
        z = -1.05 + k * 0.145
        if -0.10 < z < 0.35:                                                   # Stamm geht hindurch
            for s in (-1, 1):
                board(p, (s * 0.665, y, z), (0.77, 0.045, 0.138), "wood", 0.008)
        else:
            board(p, (0, y, z), (2.10, 0.045, 0.138), "wood", 0.008)
    # Hütte: Bretterwände mit Fenster und Tür, Dach aus zwei Platten
    x0, x1, zf, zb, wall = -0.86, 0.66, -0.52, 0.30, 1.05
    base = y + 0.022
    planks = 9
    for k in range(planks):
        x = x0 + (x1 - x0) * (k + 0.5) / planks
        wd = (x1 - x0) / planks - 0.006
        top = base + wall + 0.36 * (1 - abs((x - (x0 + x1) / 2) / ((x1 - x0) / 2)))
        m = ("wood", "home_timber", "tint_light")[(k * 2) % 3]
        if 5 <= k <= 7:                                                        # Tür
            board(p, (x, (base + 0.86 + top) / 2, zf), (wd, top - base - 0.86, 0.03), m, 0.004)
        elif 1 <= k <= 3:                                                      # Fenster
            board(p, (x, base + 0.225, zf), (wd, 0.45, 0.03), m, 0.004)
            board(p, (x, (base + 0.86 + top) / 2, zf), (wd, top - base - 0.86, 0.03), m, 0.004)
        else:
            board(p, (x, (base + top) / 2, zf), (wd, top - base, 0.03), m, 0.004)
        board(p, (x, (base + top) / 2, zb), (wd, top - base, 0.03), m, 0.004)
    for s, x in ((-1, x0), (1, x1)):
        for k in range(5):
            z = zf + (zb - zf) * (k + 0.5) / 5
            board(p, (x, base + wall / 2, z), (0.03, wall, (zb - zf) / 5 - 0.006), "home_timber" if k % 2 else "wood", 0.004)
    p.box(((x0 + x1) / 2, base + 0.5, 0.0), (x1 - x0 - 0.1, 0.98, zb - zf - 0.12), "ink", 0.0)       # innen dunkel
    xm = (x0 + x1) / 2
    for s in (-1, 1):
        with p.placed(Matrix.Translation((xm, base + wall + 0.40, (zf + zb) / 2)) @ Matrix.Rotation(-s * 0.445, 4, "Z")) as q:
            q.box((s * 0.47, 0, 0), (0.98, 0.04, 1.14), "tint", 0.010, seg=1)
    # Geländer vorn
    for x in (-1.0, 0.98):
        for z in (-1.04, 0.36):
            board(p, (x, y + 0.33, z), (0.06, 0.66, 0.06), "home_timber", 0.006)
        board(p, (x, y + 0.60, -0.34), (0.045, 0.06, 1.40), "home_timber", 0.006)
        board(p, (x, y + 0.34, -0.34), (0.035, 0.045, 1.40), "home_timber", 0.006)
    board(p, (-0.38, y + 0.60, -1.04), (1.22, 0.06, 0.045), "home_timber", 0.006)
    board(p, (-0.38, y + 0.34, -1.04), (1.22, 0.045, 0.035), "home_timber", 0.006)
    board(p, (0.24, y + 0.33, -1.04), (0.06, 0.66, 0.06), "home_timber", 0.006)
    # Schild und Flagge
    p.box((-0.38, y + 0.47, -1.085), (0.72, 0.20, 0.022), "white", 0.008, seg=1)
    with p.on("-z", (-0.38, y + 0.47, -1.0965)) as q:
        text(q, "ROOT ACCESS", 0.098, "home_red", 1, 0.014)
    pole(p, (-1.0, y + 0.6, -1.04), (-1.0, y + 1.75, -1.04), 0.014, "steel", 5)
    p.merge(lib.prism([(-1.0, y + 1.73), (-1.42, y + 1.58), (-1.0, y + 1.40)], X, Y, Z, -1.046, -1.034), "home_red")
    # Strickleiter
    for s in (-1, 1):
        p.tube([(0.60 + s * 0.17, y - 0.02, -1.10), (0.60 + s * 0.17, 1.2, -1.14), (0.60 + s * 0.175, 0.06, -1.24)], 0.011, "home_rope", seg=5)
    for k in range(7):
        t = 0.24 + k * 0.29
        p.rod((0.40, t, -1.235 + 0.055 * t), (0.80, t, -1.235 + 0.055 * t), 0.018, "wood", seg=7, r=0.0)
    # Reifen am Ast
    for s in (-1, 1):
        pole(p, (1.42 + s * 0.02, 2.08, -0.05), (1.42, 1.02, -0.05), 0.010, "home_rope", 5)
    p.torus((1.42, 0.72, -0.05), 0.235, 0.085, "tire", "x", 20, 8)
    crown(p, [(0.05, 4.55, 0.75, 1.25, LEAF), (1.30, 3.95, 0.75, 0.88, LEAF_DARK), (-1.20, 4.00, 0.85, 0.92, LEAF_DARK), (0.35, 5.15, 0.55, 0.85, LEAF), (-0.45, 4.45, 0.05, 0.72, LEAF), (0.85, 4.50, 0.05, 0.70, LEAF_DARK)])
    p.build(40)


def tyre_swing():
    """Knorriger Baum mit Reifenschaukel. 3,4 × 4,6 × 3,0."""
    p = Model("tyre_swing")
    trunk(p, [(-0.55, -0.10, 0), (-0.55, 0.22, 0), (-0.50, 1.0, 0.03), (-0.55, 1.9, 0.0), (-0.35, 2.9, 0.05), (-0.2, 3.5, 0.1)], (0.42, 0.27, 0.215, 0.20, 0.15, 0.08), 11)
    for a in (0.3, 1.9, 3.3, 4.9):
        trunk(p, [(-0.55 + math.cos(a) * 0.16, 0.28, math.sin(a) * 0.16), (-0.55 + math.cos(a) * 0.36, 0.06, math.sin(a) * 0.36), (-0.55 + math.cos(a) * 0.58, -0.05, math.sin(a) * 0.58)], (0.09, 0.08, 0.03), 6)
    trunk(p, [(-0.54, 1.75, 0), (0.05, 2.15, -0.02), (0.75, 2.30, -0.04), (1.35, 2.42, -0.02)], (0.13, 0.115, 0.095, 0.05), 8)
    trunk(p, [(-0.52, 2.1, 0), (-1.05, 2.65, 0.1), (-1.35, 3.1, 0.12)], (0.11, 0.08, 0.05), 7)
    p.torus((0.74, 2.285, -0.04), 0.105, 0.016, "home_rope", "x", 12, 5)
    p.torus((0.70, 2.275, -0.04), 0.105, 0.016, "home_rope", "x", 12, 5)
    p.rod((0.72, 2.20, -0.04), (0.72, 0.98, -0.04), 0.016, "home_rope", seg=6, r=0.0)
    puff(p, (0.72, 1.00, -0.04), 0.040, "home_rope", 1, 1.0)
    p.torus((0.72, 0.70, -0.04), 0.255, 0.095, "tire", "z", 22, 8)
    p.torus((0.72, 0.70, -0.145), 0.225, 0.012, "white", "z", 22, 4)
    p.cyl((0.72, 0.004, -0.04), 0.42, 0.012, SOIL, "y", seg=14, r=0.004)            # abgewetztes Gras darunter
    crown(p, [(-0.30, 3.85, 0.10, 1.10, LEAF), (0.75, 3.20, 0.10, 0.78, LEAF_DARK), (-1.35, 3.35, 0.12, 0.78, LEAF_DARK), (0.15, 4.35, -0.10, 0.70, LEAF), (-0.45, 3.30, -0.65, 0.62, LEAF)])
    p.build(40)


# --- Für Nr. 42 -------------------------------------------------------------------------------

def stake_sign():
    """Kleines Schild auf einem Pflock; die Aufschrift setzt das Spiel davor (Fläche 0,72 × 0,42 bei y = 0,78)."""
    p = Model("stake_sign")
    board_rod(p, (0, -0.1, 0.02), (0.02, 1.02, 0.02), 0.055, 0.03, "home_timber")
    p.box((0, 0.78, -0.010), (0.78, 0.48, 0.030), "wood", 0.010, seg=1)
    p.box((0, 0.78, -0.027), (0.72, 0.42, 0.006), "white", 0.004, seg=1)
    p.build()


TINKER = [moped, trestle_bench, log_pile, rocket]
TECHIE = [sat_dish, solar_rack, weather_station, weather_cups, mower, mower_dock, localhost_hut]
SPECIAL = [treehouse, tyre_swing, stake_sign]
