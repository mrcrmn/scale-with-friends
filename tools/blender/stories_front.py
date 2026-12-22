"""Fassadenteile für bewohnte Häuser, Teil 1: Veranda, Balkon, Efeu, Gerüst und alles auf dem Dach.
Siehe build_stories.py. Vorderseite +Z, die Hauswand liegt bei z = 0."""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from homes_parts import LEAF, LEAF_DARK, board, curve, leaf, pole, puff, ring
from swf_lib import X, Y, Z
from tech_parts import Model, circle, rect

# Satteldach des Bausatzes (build_kit.py): Haustiefe, Firsthöhe
SPAN, RISE = 9.0, 2.6
PITCH = math.atan2(RISE, SPAN * 0.5)


def on_roof(p, up, x=0.0, lift=0.2):
    """Auf die vordere Dachfläche zeichnen: x entlang der Traufe, y zum First, z vom Dach weg.
    up: Abstand von der Wandflucht die Schräge hinauf. Ursprung des Modells = Traufhöhe, Hausmitte."""
    along = Vector((0.0, math.sin(PITCH), -math.cos(PITCH)))
    out = Vector((0.0, math.cos(PITCH), math.sin(PITCH)))
    m = Matrix((Vector(X), along, out)).transposed().to_4x4()
    m.translation = Vector((x, 0.0, SPAN * 0.5)) + along * up + out * lift
    return p.placed(m)


def porch():
    """Veranda vor der Haustür: Dielen, Pfosten, Geländer, Schleppdach. 5,4 × 2,3 m."""
    p = Model("porch")
    for k in range(9):
        board(p, (0, 0.055, 0.14 + k * 0.245), (5.4, 0.07, 0.235), "home_timber", 0.01)
    board(p, (0, 0.02, 1.1), (5.3, 0.04, 2.15), "home_stone_dark", 0.0)
    xs = (-2.6, -0.95, 0.95, 2.6)
    for x in xs:
        p.box((x, 1.2, 2.1), (0.13, 2.24, 0.13), "trim", 0.018, seg=1)
        p.box((x, 0.16, 2.1), (0.19, 0.16, 0.19), "trim", 0.018, seg=1)
        p.box((x, 2.22, 2.1), (0.19, 0.1, 0.19), "trim", 0.018, seg=1)
        for s in (-1, 1):
            if abs(x + s * 0.4) < 2.7:
                p.rod((x + s * 0.05, 1.98, 2.1), (x + s * 0.32, 2.27, 2.1), 0.025, "trim", seg=6, r=0.0)
    runs = [((-2.6, 2.1), (-0.95, 2.1)), ((0.95, 2.1), (2.6, 2.1)), ((-2.6, 0.06), (-2.6, 2.1)), ((2.6, 0.06), (2.6, 2.1))]
    for a, b in runs:
        a, b = Vector((a[0], 0, a[1])), Vector((b[0], 0, b[1]))
        d = b - a
        size = (d.length, 0.05, 0.075) if abs(d.x) > 0.5 else (0.075, 0.05, d.length)
        for y in (0.24, 0.9):
            p.box((a + b) * 0.5 + Vector((0, y, 0)), size, "trim", 0.012, seg=1)
        n = round(d.length / 0.19)
        for k in range(1, n):
            c = a.lerp(b, k / n)
            p.box((c.x, 0.57, c.z), (0.035, 0.64, 0.035), "trim", 0.0)
    # Dach: Sparren, Blechbahnen in Dachfarbe, Traufbrett
    for x in (-2.6, -1.3, 0.0, 1.3, 2.6):
        p.rod((x, 2.55, 0.0), (x, 2.31, 2.2), 0.045, "home_timber", seg=4, r=0.0)
    slope = math.atan2(0.26, 2.32)
    for k in range(9):
        p.box((-2.48 + k * 0.62, 2.50, 1.16), (0.615, 0.045, 2.36), "tint", 0.0, rot=(slope, 0, 0))
        if k:
            p.box((-2.79 + k * 0.62, 2.53, 1.16), (0.035, 0.05, 2.36), "tint", 0.008, rot=(slope, 0, 0), seg=1)
    p.box((0, 2.35, 2.33), (5.6, 0.14, 0.035), "trim", 0.01, seg=1)
    p.box((0, 2.62, 0.03), (5.6, 0.1, 0.06), "trim", 0.01, seg=1)
    p.build(36)


def balcony():
    """Balkon vor einem hohen Fenster; Ursprung = Fußboden des Geschosses. 2,6 × 1,15 m."""
    p = Model("balcony")
    p.box((0, -0.06, 0.58), (2.6, 0.14, 1.16), "concrete", 0.02, seg=1)
    for m in (-1, 1):
        p.rod((m * 1.05, -0.62, 0.03), (m * 1.05, -0.12, 0.85), 0.05, "home_timber", seg=6, r=0.0)
    corners = [(-1.24, 0.04), (-1.24, 1.1), (1.24, 1.1), (1.24, 0.04)]
    for a, b in zip(corners, corners[1:]):
        a, b = Vector((a[0], 0, a[1])), Vector((b[0], 0, b[1]))
        for y, r in ((0.95, 0.03), (0.1, 0.018)):
            p.rod(a + Vector((0, y, 0)), b + Vector((0, y, 0)), r, "ink", seg=6, r=0.0)
        n = round((b - a).length / 0.13)
        for k in range(n + 1):
            c = a.lerp(b, k / n)
            p.box((c.x, 0.52, c.z), (0.018, 0.86, 0.018), "ink", 0.0)
    p.build(36)


def _ivy(name, seed, window, tint=LEAF):
    p = Model(name)
    rnd = random.Random(seed)
    def free(x, y, pad=0.0):
        return not (window and abs(x) < 0.7 - pad and 0.86 + pad < y < 2.42 - pad)
    # Ranken: vom Boden nach oben, mit Verzweigungen
    tips = []
    for k in range(6):
        x = -1.25 + k * 0.5 + rnd.uniform(-0.1, 0.1)
        y, pts = 0.0, []
        while y < 2.95:
            if not free(x, y, -0.05):
                x += (0.12 if x > 0 else -0.12)
            pts.append((x, y, 0.03))
            tips.append((x, y))
            y += 0.24
            x = max(-1.42, min(1.42, x + rnd.uniform(-0.16, 0.16)))
        p.tube(pts, 0.014, "bark", seg=4)
    spots = []
    for x, y in tips:
        for _ in range(10 if window else 13):
            q = (max(-1.5, min(1.5, x + rnd.gauss(0, 0.17))), max(0.05, min(2.98, y + rnd.gauss(0, 0.15))))
            if free(*q, 0.06):
                spots.append(q)
    bms = {LEAF: bmesh.new(), LEAF_DARK: bmesh.new(), "home_salad": bmesh.new()}
    for x, y in spots:
        s = rnd.uniform(0.085, 0.15)
        turn = rnd.uniform(-0.7, 0.7)
        z = 0.05 + rnd.uniform(0.0, 0.11)
        bm = bms[rnd.choices(list(bms), (5, 4, 1.4))[0]]
        # Herzförmiges Blatt, Spitze nach unten, leicht von der Wand abgespreizt
        xf = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(rnd.uniform(-0.75, -0.15), 4, "X") @ Matrix.Rotation(rnd.uniform(-0.4, 0.4), 4, "Y")
        ring_ = [(0, 0.35, 0.0), (0.5, 0.55, -0.05), (0.62, 0.0, -0.08), (0.0, -0.95, 0.0), (-0.62, 0.0, -0.08), (-0.5, 0.55, -0.05)]
        vs = [bm.verts.new(xf @ Vector((a * s, b * s, c * s))) for a, b, c in ring_]
        mid = bm.verts.new(xf @ Vector((0, 0, 0.18 * s)))
        for i in range(6):
            bm.faces.new((mid, vs[(i + 1) % 6], vs[i]))
    for mat, bm in bms.items():
        p.merge(bm, mat)
    p.build(180)


def ivy():
    """Efeu über ein ganzes Wandfeld (3 × 3 m)."""
    _ivy("ivy", 3, False)


def ivy_window():
    """Efeu rund um ein Fenster: Nur die Scheibe bleibt frei."""
    _ivy("ivy_window", 8, True)


def scaffold():
    """Gerüstfeld, 3 m breit und 2 m hoch, oben mit Belag. Lässt sich stapeln."""
    p = Model("scaffold")
    for x in (-1.45, 1.45):
        for z in (0.28, 1.12):
            p.cyl((x, 1.0, z), 0.026, 2.0, "steel", "y", seg=8, r=0.0)
            p.box((x, 0.015, z), (0.16, 0.03, 0.16), "home_rust", 0.0)
        for y in (0.35, 1.95):
            p.rod((x, y, 0.28), (x, y, 1.12), 0.022, "steel", seg=6, r=0.0)
    p.rod((-1.45, 0.12, 1.14), (1.45, 1.92, 1.14), 0.02, "steel", seg=6, r=0.0)
    for z in (0.28, 1.12):
        p.rod((-1.5, 1.93, z), (1.5, 1.93, z), 0.022, "steel", seg=6, r=0.0)
    for k in range(3):
        board(p, (0.03 * (k - 1), 1.99, 0.42 + k * 0.28), (3.0, 0.045, 0.265), "wood" if k != 1 else "home_timber", 0.006)
    p.build(36)


def scaffold_top():
    """Geländer auf dem obersten Belag, mit Farbeimern, Leiter und vergessener Brotdose."""
    p = Model("scaffold_top")
    for x in (-1.45, 1.45):
        p.cyl((x, 0.5, 1.12), 0.024, 1.0, "steel", "y", seg=8, r=0.0)
    for y in (0.5, 0.98):
        p.rod((-1.5, y, 1.12), (1.5, y, 1.12), 0.02, "steel", seg=6, r=0.0)
    board(p, (0, 0.11, 1.12), (2.95, 0.18, 0.025), "home_sun", 0.0)
    for x, z, mat in ((-0.95, 0.6, "home_blue"), (-0.62, 0.82, "white"), (0.8, 0.55, "home_orange")):
        p.cyl((x, 0.16, z), 0.13, 0.28, "white", "y", r2=0.145, seg=12, r=0.0)
        p.cyl((x, 0.29, z), 0.125, 0.025, mat, "y", seg=12, r=0.0)
        p.tube([(x - 0.14, 0.28, z), (x - 0.1, 0.42, z), (x + 0.1, 0.42, z), (x + 0.14, 0.28, z)], 0.008, "steel", seg=4)
    p.rod((0.42, 0.05, 0.75), (0.62, 0.05, 0.5), 0.016, "home_timber", seg=6, r=0.0)
    p.box((0.38, 0.06, 0.8), (0.24, 0.07, 0.07), "home_blue", 0.025, rot=(0, 0.9, 0), seg=1)
    p.box((1.15, 0.09, 0.8), (0.26, 0.12, 0.17), "home_red", 0.03, rot=(0, 0.3, 0), seg=1)
    p.build(36)


def roof_tarp():
    """Blaue Plane über einer undichten Stelle, mit Latten, Reifen und Seilen beschwert."""
    p = Model("roof_tarp")
    rnd = random.Random(4)
    with on_roof(p, 1.2, 0.0, 0.215) as q:
        nx, ny = 12, 9
        bm = bmesh.new()
        grid = [[bm.verts.new((-1.75 + 3.5 * i / nx + rnd.uniform(-0.03, 0.03), 2.9 * j / ny + (0.05 * math.sin(i * 1.7) if j in (0, ny) else 0.0),
                 0.03 + 0.035 * math.sin(i * 1.3 + j * 0.8) + rnd.uniform(0, 0.025) - (0.05 if i in (0, nx) or j in (0, ny) else 0.0)))
                 for j in range(ny + 1)] for i in range(nx + 1)]
        for i in range(nx):
            for j in range(ny):
                bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
        q.merge(bm, "home_blue")
        for y, a in ((0.5, 0.03), (1.5, -0.05), (2.45, 0.02)):
            q.box((0.0, y, 0.09), (3.3, 0.09, 0.04), "home_timber", 0.006, rot=(0, 0, a), seg=1)
        q.torus((0.75, 1.0, 0.12), 0.2, 0.075, "tire", "z", 16, 6)
        q.torus((-0.85, 2.0, 0.12), 0.2, 0.075, "tire", "z", 16, 6)
    p.build(60)


def roof_patch():
    """Geflickte Stelle: ein paar Ziegel in den falschen Farben, dazu Dachpappe."""
    p = Model("roof_patch")
    rnd = random.Random(11)
    mats = ["home_terra", "home_stone_dark", "home_rust", "home_sun", "home_blue", "home_terra"]
    with on_roof(p, 0.9, 0.0, 0.185) as q:
        for row in range(4):
            for k in range(6):
                if rnd.random() < 0.72:
                    q.box((-0.95 + k * 0.38 + 0.19 * (row % 2), 0.2 + row * 0.4, 0.028), (0.36, 0.43, 0.045), rnd.choice(mats), 0.01,
                          rot=(-0.06, 0, rnd.uniform(-0.04, 0.04)), seg=1)
        q.box((1.5, 1.0, 0.03), (0.8, 1.1, 0.03), "home_stone_dark", 0.0, rot=(0, 0, 0.07))
        for x, y in ((1.2, 0.55), (1.8, 0.6), (1.15, 1.45), (1.78, 1.5)):
            q.cyl((x, y, 0.05), 0.025, 0.015, "steel", "z", seg=6, r=0.0)
    p.build(40)


def roof_solar():
    """Sechs Solarmodule auf dem Dach, 3 m breit."""
    p = Model("roof_solar")
    with on_roof(p, 1.15, 0.0, 0.2) as q:
        for y in (0.45, 1.25, 2.15, 2.95):
            q.box((0, y, 0.02), (2.94, 0.04, 0.04), "steel", 0.0)
        for i in range(3):
            for j in range(2):
                x, y = -0.98 + i * 0.98, 0.85 + j * 1.7
                q.box((x, y, 0.065), (0.95, 1.64, 0.04), "steel", 0.0)
                q.box((x, y, 0.076), (0.90, 1.59, 0.03), "home_panel", 0.0)
                lines = [(x - 0.45 + 0.9 * k / 4, y, 0.008, 1.59) for k in (1, 2, 3)] + [(x, y - 0.795 + 1.59 * k / 8, 0.9, 0.008) for k in range(1, 8)]
                q.quads(lines, "home_sky", 0.0925)
    p.build(36)


def _yagi(p, c, turn, size=1.0, mat="steel"):
    with p.placed(Matrix.Translation(Vector(c)) @ Matrix.Rotation(turn, 4, "Y") @ Matrix.Scale(size, 4)) as q:
        q.rod((0, 0, -0.75), (0, 0, 0.75), 0.016, mat, seg=6, r=0.0)
        for k in range(8):
            w = 0.62 - k * 0.045
            q.rod((-w, 0, -0.7 + k * 0.2), (w, 0, -0.7 + k * 0.2), 0.010, mat, seg=5, r=0.0)
        q.box((0, 0.0, -0.28), (0.1, 0.07, 0.07), "ink", 0.01, seg=1)


def _dish(p, c, turn, r, mat="white"):
    with p.placed(Matrix.Translation(Vector(c)) @ Matrix.Rotation(turn, 4, "Y") @ Matrix.Rotation(-0.5, 4, "X")) as q:
        q.turned([(0.0, 0.0), (0.02, r * 0.4), (0.075, r * 0.72), (0.17, r), (0.185, r), (0.10, r * 0.74), (0.04, r * 0.4), (0.025, 0.0)], mat, (0, 0, 0), "z", 20)
        q.rod((0, -r * 0.8, 0.12), (0, 0, r * 0.95), 0.012, "steel", seg=5, r=0.0)
        q.cyl((0, 0.0, r * 0.97), 0.045, 0.12, "ink", "z", seg=10, r=0.01)
        q.rod((0, 0, 0.0), (0, -0.05, -0.2), 0.03, "steel", seg=6, r=0.0)


def tv_antenna():
    """Alte Fernsehantenne auf dem First. Ursprung = Firsthöhe."""
    p = Model("tv_antenna")
    p.rod((0, -0.2, 0), (0, 1.9, 0), 0.026, "steel", seg=7, r=0.0)
    _yagi(p, (0, 1.75, 0), 0.5)
    p.rod((0, 1.2, 0), (0.5, -0.05, 0.12), 0.007, "steel", seg=4, r=0.0)
    p.rod((0, 1.2, 0), (-0.5, -0.05, 0.12), 0.007, "steel", seg=4, r=0.0)
    p.build(40)


def antenna_farm():
    """Antennenwald: jemand hört mit. 4 m breit auf dem First."""
    p = Model("antenna_farm")
    for x, h in ((-1.6, 2.4), (-0.6, 3.6), (0.5, 2.1), (1.6, 2.9)):
        p.rod((x, -0.25, 0), (x, h, 0), 0.03, "steel", seg=7, r=0.0)
    p.rod((-1.6, 1.0, 0), (1.6, 1.0, 0), 0.018, "steel", seg=6, r=0.0)
    p.rod((-0.6, 0.5, 0), (1.6, 1.9, 0), 0.012, "steel", seg=5, r=0.0)
    _yagi(p, (-1.6, 2.2, 0), 0.9, 1.05)
    _yagi(p, (-0.6, 3.3, 0), -0.5, 1.25)
    _yagi(p, (-0.6, 2.5, 0), 1.7, 0.9, "home_rust")
    _dish(p, (0.5, 2.0, 0.18), 0.35, 0.62)
    _dish(p, (1.6, 1.55, 0.18), -0.7, 0.42, "home_stone")
    for k in range(4):                                                          # Rundstrahler
        a = math.tau * k / 4 + 0.4
        p.rod((1.6, 2.75, 0), (1.6 + math.cos(a) * 0.5, 2.35, math.sin(a) * 0.5), 0.010, "steel", seg=5, r=0.0)
    p.rod((1.6, 2.9, 0), (1.6, 3.7, 0), 0.012, "steel", seg=5, r=0.0)
    puff(p, (1.6, 3.72, 0), 0.05, "home_neon_pink", 1, 1.0)
    puff(p, (-0.6, 3.66, 0), 0.05, "home_neon_pink", 1, 1.0)
    p.tube(curve([(0.5, 1.6, 0.03), (0.2, 0.9, 0.2), (-0.4, 0.7, 0.05), (-0.6, 0.2, 0.2), (-0.3, -0.3, 0.55)], 4), 0.012, "ink", seg=4)
    p.build(40)


def tesla():
    """Selbst gebaute Teslaspule auf dem Dach, mit Blitzen (nur für Fachpersonal, also niemanden)."""
    p = Model("tesla")
    board(p, (0, 0.12, 0), (1.5, 0.08, 1.1), "home_timber", 0.01)
    for x in (-0.6, 0.6):
        for z in (-0.42, 0.42):
            p.rod((x, 0.12, z), (x * 1.05, -0.55, z * 1.5), 0.035, "home_timber", seg=5, r=0.0)
    p.cyl((0, 0.3, 0), 0.42, 0.3, "ink", "y", seg=20, r=0.02)
    for k in range(5):
        p.torus((0, 0.22 + k * 0.055, 0), 0.47, 0.022, "gpu_copper", "y", 24, 5)
    p.cyl((0, 1.05, 0), 0.15, 1.3, "home_rust", "y", seg=16, r=0.0)
    for k in range(12):
        p.torus((0, 0.52 + k * 0.095, 0), 0.158, 0.018, "gpu_copper", "y", 16, 4)
    p.torus((0, 1.85, 0), 0.42, 0.16, "steel", "y", 24, 10)
    p.cyl((0, 1.85, 0), 0.32, 0.05, "steel", "y", seg=16, r=0.0)
    rnd = random.Random(9)
    for k in range(5):
        a = math.tau * k / 5 + 0.3
        pts, r, y = [], 0.56, 1.9
        for i in range(6):
            pts.append((math.cos(a) * r, y, math.sin(a) * r))
            r += 0.13
            y += rnd.uniform(-0.12, 0.2)
            a += rnd.uniform(-0.22, 0.22)
        p.tube(pts, 0.014, "home_neon_blue", seg=4)
    p.build(40)


def weather_vane():
    """Wetterfahne: ein Hahn, der einen Laptop trägt. Ursprung = First."""
    p = Model("weather_vane")
    p.rod((0, -0.2, 0), (0, 1.12, 0), 0.02, "ink", seg=6, r=0.0)
    for d in ((1, 0), (0, 1)):
        p.rod((-0.28 * d[0], 0.55, -0.28 * d[1]), (0.28 * d[0], 0.55, 0.28 * d[1]), 0.011, "ink", seg=5, r=0.0)
    p.rod((-0.5, 0.95, 0), (0.5, 0.95, 0), 0.014, "ink", seg=5, r=0.0)
    p.plate([(0.5, 0.88), (0.68, 0.95), (0.5, 1.02)], "ink", -0.01, 0.01)
    rooster = [(-0.42, 1.45), (-0.36, 1.20), (-0.2, 1.06), (0.1, 1.04), (0.24, 1.18), (0.28, 1.36), (0.37, 1.38), (0.29, 1.45), (0.27, 1.53),
               (0.23, 1.58), (0.18, 1.53), (0.13, 1.57), (0.11, 1.45), (0.02, 1.28), (-0.14, 1.27), (-0.22, 1.42), (-0.34, 1.55)]
    p.plate(rooster, "home_terra", -0.018, 0.018)
    p.build(40)


FRONT = [porch, balcony, ivy, ivy_window, scaffold, scaffold_top, roof_tarp, roof_patch, roof_solar, tv_antenna, antenna_farm, tesla, weather_vane]
