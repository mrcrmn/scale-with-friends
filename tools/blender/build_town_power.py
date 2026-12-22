"""Stromfeier: was die Stadt aufhängt und aufbaut, wenn sie an eurem Strom hängt.

Ergebnis: assets/models/town_power.glb, aufgestellt von world/town_power/. Ursprung ist die Mitte der
Standfläche (beim Hebel sein Gelenk, bei Tüchern und Wimpeln die Mitte der Stange), die Vorderseite zeigt nach -Z.
„tint“ nimmt im Spiel die Hauptfarbe der Firma an, „tint_light“ ihre Akzentfarbe.

    blender -b --factory-startup -P tools/blender/build_town_power.py [-- --preview <ordner> [--only name,name]]
"""

import importlib
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import tech_parts as tech
import city_parts as city

for module in (lib, tech, city):
    importlib.reload(module)

from city_parts import arc, curve, egg, letters, move, up
from tech_parts import Model, circle, rect

STAGE_W, STAGE_D, STAGE_H = 6.0, 3.2, 0.60
BULB_STEP = 0.42
BELLY = (0.416, 0.624, 0.6)     # Blob: Radius quer und hoch, Höhe der Mitte (actors/blob/blob_visual.gd)


def option(name):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else ""


# --- Tücher ------------------------------------------------------------------------------------

def cloth(p, w, h, mat, fold=0.03, waves=2.5, tail=0.0, y=0.0, z=0.0, cols=16, rows=8, thick=0.012, x=0.0, seed=1, taper=0.0):
    """Hängendes Tuch von y abwärts, oben glatt, nach unten in Falten; tail: Schwalbenschwanz."""
    rnd = random.Random(seed)
    phase = rnd.uniform(0, 6)

    def at(i, k, side):
        u, v = i / cols, k / rows
        px = x + (u - 0.5) * w * (1.0 - taper * v)
        cut = tail * (1.0 - abs(u * 2 - 1.0))
        py = y - v * (h - cut)
        pz = z + math.sin(u * waves * math.tau + phase) * fold * (0.25 + 0.75 * v) + math.sin(v * 3.0 + phase) * fold * 0.4
        return Vector((px, py, pz + side * thick * 0.5))

    import bmesh
    bm = bmesh.new()
    grids = [[[bm.verts.new(at(i, k, s)) for k in range(rows + 1)] for i in range(cols + 1)] for s in (-1, 1)]
    for s, g in enumerate(grids):
        for i in range(cols):
            for k in range(rows):
                q = (g[i][k], g[i + 1][k], g[i + 1][k + 1], g[i][k + 1])
                bm.faces.new(q if s else tuple(reversed(q)))
    a, b = grids
    ring = [(i, 0) for i in range(cols)] + [(cols, k) for k in range(rows)] + [(i, rows) for i in range(cols, 0, -1)] + [(0, k) for k in range(rows, 0, -1)]
    for n, (i, k) in enumerate(ring):
        j, m = ring[(n + 1) % len(ring)]
        bm.faces.new((a[i][k], a[j][m], b[j][m], b[i][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)
    return at


def hem(p, at, cols, rows, mat, r=0.014, low=True, sides=True):
    """Goldkante am Rand eines Tuchs."""
    if sides:
        for i in (0, cols):
            p.tube([at(i, k, 0) for k in range(rows + 1)], r, mat, seg=5)
    if low:
        p.tube([at(i, rows, 0) for i in range(cols + 1)], r, mat, seg=5)


def tassel(p, c, s=1.0, mat="od_gold"):
    x, y, z = c
    p.rod((x, y, z), (x, y - 0.07 * s, z), 0.006 * s, mat, 5, 0.0)
    egg(p, mat, (x, y - 0.08 * s, z), (0.026 * s, 0.026 * s, 0.026 * s), sub=1)
    up(p, [(y - 0.21 * s, 0.0), (y - 0.21 * s, 0.036 * s), (y - 0.10 * s, 0.018 * s), (y - 0.09 * s, 0.0)], mat, (x, 0, z), 8)


def knob(p, c, r=0.045, mat="od_gold"):
    egg(p, mat, c, (r, r, r), sub=2)


# --- Modelle -----------------------------------------------------------------------------------

def tp_stage():
    """Bühne aus Bohlen mit Faltenrock, Treppe vorn und einem Bogen aus Glühlampen dahinter."""
    p = Model("tp_stage")
    w, d, h = STAGE_W, STAGE_D, STAGE_H
    p.box((0, h * 0.5 - 0.06, 0), (w - 0.16, h - 0.10, d - 0.16), "city_joint", 0.02)
    n = 11
    rnd = random.Random(4)
    for k in range(n):                                                         # Bohlen quer, mit Schraubenköpfen
        z = -d / 2 + d * (k + 0.5) / n
        p.box((0, h - 0.03, z), (w, 0.06, d / n - 0.006), "land_plank" if rnd.random() > 0.3 else "od_plank", 0.012)
        for x in (-w / 2 + 0.16, 0.0, w / 2 - 0.16):
            p.cyl((x, h + 0.001, z), 0.016, 0.006, "steel", seg=8, r=0.0)
    # Rock ringsum: vorn in der Firmenfarbe, mit goldener Borte oben
    for side, (length, turn, off) in enumerate(((w, 0.0, d / 2), (d, math.pi / 2, w / 2), (d, -math.pi / 2, w / 2))):
        with p.placed(Matrix.Rotation(turn, 4, "Y") @ Matrix.Translation((0, 0, -off))) as q:
            pleats = int(length * 3)
            at = cloth(q, length, h - 0.09, "tint", 0.026, pleats, y=h - 0.055, z=-0.02, cols=pleats * 6, rows=2, thick=0.01, seed=side)
            q.tube([at(i, 0, 0) + Vector((0, -0.01, -0.03)) for i in (0, pleats * 6)], 0.022, "od_gold", seg=6)
            swags = int(length / 1.0)                                          # Girlande in der Akzentfarbe
            for s in range(swags):
                a = -length / 2 + length * s / swags
                pts = [(a + length / swags * t / 8, h - 0.09 - math.sin(math.pi * t / 8) * 0.17, -0.075) for t in range(9)]
                q.tube(pts, 0.034, "tint_light", seg=6, flat=1.5)
                knob(q, (a, h - 0.09, -0.085), 0.035)
            knob(q, (length / 2, h - 0.09, -0.085), 0.035)
    for k in range(2):                                                         # Treppe mitten vorn
        top = h * (2 - k) / 3
        z = -d / 2 - 0.16 - 0.30 * k
        p.box((0, top * 0.5, z), (1.5, top, 0.34), "od_plank", 0.015)
        p.box((0, top + 0.004, z), (0.9, 0.012, 0.345), "home_red", 0.004)       # roter Läufer
    p.box((0, h + 0.006, 0.0), (0.9, 0.012, d - 0.1), "home_red", 0.004)
    # Bogen: zwei Rohre mit Glühlampen
    x0, top = w / 2 - 0.16, 3.35
    z = d / 2 - 0.16
    way = [(-x0, h, z), (-x0, top - 0.7, z)] + [(math.cos(a) * -x0, top - 0.7 + math.sin(a) * 1.1, z) for a in (math.pi * t / 14 for t in range(1, 14))] + [(x0, top - 0.7, z), (x0, h, z)]
    p.tube(way, 0.055, "ink", seg=8)
    length, last = 0.0, None
    for a, b in zip(way, way[1:]):
        a, b = Vector(a), Vector(b)
        steps = max(1, int((b - a).length / 0.05))
        for t in range(steps):
            q = a.lerp(b, t / steps)
            if last is not None:
                length += (q - last).length
            last = q
            if length > BULB_STEP:
                length = 0.0
                p.cyl(q + Vector((0, 0, -0.065)), 0.026, 0.05, "city_bronze", "z", seg=8, r=0.0)
                egg(p, "casino_bulb", q + Vector((0, 0, -0.125)), (0.05, 0.05, 0.055), sub=1)
    for s in (-1, 1):
        p.cyl((s * x0, h + 0.03, z), 0.16, 0.06, "ink", seg=14, r=0.01)
        p.box((s * x0, h + 0.13, z + 0.02), (0.34, 0.16, 0.24), "land_cloth", 0.05)                  # Sandsäcke halten den Bogen
    # Namenstafel im Bogen: Schrift kommt im Spiel dazu
    p.box((0, 2.98, z - 0.02), (3.7, 0.62, 0.07), "tint", 0.03)
    p.box((0, 2.98, z - 0.045), (3.5, 0.44, 0.05), "land_white", 0.02)
    for s in (-1, 1):
        for q in (-1, 1):
            p.cyl((s * 1.68, 2.98 + q * 0.2, z - 0.075), 0.022, 0.02, "od_gold", "z", seg=8, r=0.003)
        p.rod((s * 1.2, 3.26, z), (s * 1.2, 3.72, z), 0.014, "ink", 6, 0.0)
    p.build()


def tp_switch():
    """Der große Schalter: Schiefertafel auf Marmorsockel, Messerkontakte, Kabel und eine Steckdosenleiste."""
    p = Model("tp_switch")
    for y, w, d in ((0.05, 1.10, 0.86), (0.13, 0.98, 0.74)):
        p.box((0, y, 0), (w, 0.10, d), "city_stone", 0.02)
    p.box((0, 0.46, 0.02), (0.80, 0.60, 0.54), "city_stone", 0.03)
    p.box((0, 0.78, 0.02), (0.92, 0.07, 0.66), "city_stone", 0.02)
    p.box((0, 0.46, -0.255), (0.56, 0.36, 0.02), "od_gold", 0.008)               # Messingplakette, Text im Spiel
    for x in (-0.25, 0.25):
        for y in (0.31, 0.61):
            p.cyl((x, y, -0.268), 0.014, 0.01, "city_bronze", "z", seg=8, r=0.0)
    # Tafel hinten schräg gegen die Sicht
    p.box((0, 1.40, 0.20), (0.96, 1.20, 0.09), "wood", 0.025)
    p.box((0, 1.40, 0.165), (0.82, 1.06, 0.05), "land_slate", 0.015)
    for x in (-0.17, 0.17):
        for y in (1.72, 1.02):                                                   # Messerkontakte oben, Gelenke unten
            p.box((x, y, 0.13), (0.13, 0.13, 0.04), "od_gold", 0.01)
            for s in (-1, 1):
                p.box((x + s * 0.03, y, 0.075), (0.018, 0.10, 0.12), "gpu_brass", 0.005)
        p.cyl((x, 1.02, 0.06), 0.022, 0.12, "steel", "x", seg=10, r=0.004)
        up(p, [(1.79, 0.0), (1.79, 0.03), (1.86, 0.03), (1.88, 0.05), (1.92, 0.05), (1.94, 0.0)], "ai_enamel", (x, 0, 0.13), 12)
    # Lampen: rot AUS, grün AN (leuchten im Spiel über das Material)
    for x, mat in ((-0.34, "car_beacon"), (0.34, "car_beacon")):
        p.torus((x, 1.40, 0.135), 0.05, 0.014, "od_gold", "z", 16, 6)
    # dickes Kabel hinten hinaus in eine ganz gewöhnliche Steckdosenleiste
    p.tube(curve([(0.30, 0.95, 0.27), (0.40, 0.9, 0.42), (0.52, 0.35, 0.50), (0.72, 0.06, 0.46), (0.98, 0.05, 0.30)], 6), 0.045, "ink", seg=10)
    with p.placed(move(1.42, 0.0, 0.18, ry=0.14)) as q:
        q.box((0, 0.045, 0), (0.92, 0.075, 0.15), "home_red", 0.025)
        q.box((0, 0.085, 0), (0.86, 0.012, 0.11), "land_white", 0.004)
        for k in range(5):
            x = -0.33 + 0.165 * k
            q.cyl((x, 0.094, 0), 0.05, 0.012, "land_cloth", seg=14, r=0.002)
            q.box((x, 0.135, 0), (0.05, 0.09, 0.05), ("ink", "land_white", "home_orange", "ink", "home_blue")[k], 0.012)
            q.tube(curve([(x, 0.17, 0), (x + 0.02, 0.25, 0.06), (x + 0.05 * (k - 2), 0.10, 0.28), (x + 0.08 * (k - 2), 0.012, 0.52)], 5), 0.011,
                   ("ink", "land_white", "home_orange", "ink", "home_blue")[k], seg=6)
        egg(q, "led", (0.43, 0.095, 0), (0.014, 0.010, 0.014), sub=1)
    p.build()


def tp_lamp():
    """Kuppel einer Signallampe neben dem Hebel (Farbe im Spiel)."""
    p = Model("tp_lamp")
    egg(p, "tint", (0, 0, 0), (0.044, 0.044, 0.03), sub=2)
    p.build()


def tp_lever():
    """Hebel mit zwei Messern und rotem Griff; Ursprung am Gelenk, zeigt nach oben (eingeschaltet)."""
    p = Model("tp_lever")
    for x in (-0.17, 0.17):
        p.box((x, 0.36, 0), (0.024, 0.78, 0.075), "gpu_brass", 0.008)
        p.cyl((x, 0, 0), 0.05, 0.034, "od_gold", "x", seg=14, r=0.005)
    p.box((0, 0.66, 0), (0.40, 0.085, 0.06), "wood", 0.02)
    p.rod((0, 0.66, 0), (0, 0.80, -0.10), 0.026, "steel", 10)
    p.rod((0, 0.80, -0.10), (0, 1.12, -0.10), 0.030, "steel", 10)
    up(p, [(0.90, 0.0), (0.90, 0.044), (0.95, 0.056), (1.12, 0.050), (1.17, 0.062), (1.23, 0.044), (1.25, 0.0)], "home_red", (0, 0, -0.10), 16)
    p.build()


def tp_lectern():
    """Rednerpult mit Stadtsiegel, Mikrofon und viel zu vielen Redekarten."""
    p = Model("tp_lectern")
    p.box((0, 0.04, 0), (0.70, 0.08, 0.52), "land_plank_dark", 0.02)
    p.box((0, 0.44, 0.02), (0.54, 0.76, 0.36), "wood", 0.03)
    p.box((0, 0.44, -0.165), (0.42, 0.60, 0.02), "land_plank_dark", 0.01)
    p.cyl((0, 0.48, -0.182), 0.155, 0.02, "od_gold", "z", seg=28, r=0.006)
    p.cyl((0, 0.48, -0.193), 0.125, 0.012, "city_teal", "z", seg=28, r=0.003)
    with p.on("-z", (0, 0.48, -0.2)) as q:                                       # Siegel: Berg mit Blitz
        q.ink([(-0.10, -0.05), (-0.03, 0.05), (0.0, 0.01), (0.04, 0.07), (0.10, -0.05)], "city_stone", 1)
        q.ink([(0.015, 0.085), (-0.03, 0.005), (0.0, 0.005), (-0.015, -0.07), (0.035, 0.02), (0.005, 0.02)], "home_sun", 2)
    with p.placed(move(0, 0.86, 0.0, rx=0.32)) as q:
        q.box((0, 0, 0), (0.66, 0.045, 0.46), "wood", 0.018)
        q.box((0, 0.035, 0.21), (0.60, 0.03, 0.025), "od_gold", 0.006)
        rnd = random.Random(8)
        for k in range(9):                                                       # Redekarten
            q.box((-0.10 + rnd.uniform(-0.02, 0.02), 0.028 + k * 0.006, 0.04), (0.20, 0.005, 0.14), "land_white" if k % 3 else "land_cloth", 0.0, rot=(rnd.uniform(-0.2, 0.2), 0, 0))
    p.tube(curve([(0.18, 0.88, -0.08), (0.17, 1.06, -0.05), (0.12, 1.16, 0.06), (0.07, 1.19, 0.12)], 5), 0.009, "ink", seg=6)
    with p.placed(move(0.05, 1.20, 0.15, ry=-0.4)) as q:
        q.cyl((0, 0, 0), 0.026, 0.08, "ink", "z", seg=12, r=0.006)
        egg(q, "steel", (0, 0, 0.055), (0.034, 0.034, 0.038), sub=2)
    p.build()


def tp_banner():
    """Banner an einer Laterne: Mast bei x = 0, Tuch rechts davon, von beiden Seiten gleich."""
    p = Model("tp_banner")
    for y in (0.0, -1.42):
        p.cyl((0, y, 0), 0.085, 0.05, "ink", seg=12, r=0.006)
        p.rod((0, y, 0), (0.78, y, 0), 0.016, "od_gold", 8)
        knob(p, (0.80, y, 0), 0.032)
    p.tube(curve([(0.02, -0.36, 0), (0.10, -0.20, 0), (0.30, -0.03, 0)], 5), 0.010, "ink", seg=6)
    at = cloth(p, 0.60, 1.40, "tint", 0.012, 1.0, y=-0.01, x=0.44, cols=10, rows=8, thick=0.014, seed=3)
    for y0, y1 in ((-0.012, -0.12), (-1.29, -1.40)):                             # Streifen in der Akzentfarbe
        for z in (-0.020, 0.020):
            p.box((0.44, (y0 + y1) / 2, z), (0.604, abs(y1 - y0), 0.010), "tint_light", 0.0)
    hem(p, at, 10, 8, "od_gold", 0.009, low=False)
    p.build()


def tp_drape():
    """Langes Tuch an der Fassade des Rathauses, Stange oben, Schwalbenschwanz unten; hängt vor z = 0."""
    p = Model("tp_drape")
    p.rod((-0.88, 0, -0.14), (0.88, 0, -0.14), 0.035, "od_gold", 10)
    for s in (-1, 1):
        knob(p, (s * 0.92, 0, -0.14), 0.07)
        p.rod((s * 0.6, 0, -0.14), (s * 0.6, 0.0, 0.24), 0.025, "city_bronze", 8)
        p.tube(curve([(s * 0.86, -0.03, -0.14), (s * 0.90, -0.22, -0.16), (s * 0.86, -0.42, -0.14)], 5), 0.012, "od_gold", seg=6)
        tassel(p, (s * 0.86, -0.42, -0.14), 1.8)
    cols, rows = 26, 16
    at = cloth(p, 1.44, 4.6, "tint", 0.05, 3.0, 0.5, y=-0.02, z=-0.14, cols=cols, rows=rows, thick=0.02, seed=5)
    hem(p, at, cols, rows, "od_gold", 0.020)
    for i in range(cols):                                                       # breiter Streifen in der Akzentfarbe
        for k in (12, 13):
            q = [at(i, k, 0), at(i + 1, k, 0), at(i + 1, k + 1, 0), at(i, k + 1, 0)]
            import bmesh
            bm = bmesh.new()
            bm.faces.new([bm.verts.new(v + Vector((0, 0, -0.016))) for v in reversed(q)])
            bm.normal_update()
            if bm.faces[:][0].normal.z > 0:
                bmesh.ops.reverse_faces(bm, faces=bm.faces)
            p.merge(bm, "tint_light")
    p.build()


def tp_rope():
    """Leine von (-0,5, 0) nach (0,5, 0), hängt in der Mitte 1 m durch; das Spiel streckt sie auf Länge und Durchhang."""
    p = Model("tp_rope")
    p.tube([(x / 24, -(1.0 - (x / 12) ** 2), 0) for x in range(-12, 13)], 0.012, "land_cloth", seg=5)
    p.build()


def tp_pennant():
    """Ein Wimpel an der Leine, Ursprung oben in der Mitte."""
    p = Model("tp_pennant")
    p.plate([(-0.15, 0.0), (0.15, 0.0), (0.0, -0.32)], "tint", -0.006, 0.006, 0.012)
    p.box((0, 0.0, 0), (0.31, 0.03, 0.02), "land_cloth", 0.004)
    p.build()


def tp_tophat():
    """Zylinder für den Bürgermeister; Ursprung am Scheitel des Blobs."""
    p = Model("tp_tophat")
    with p.placed(move(0.0, -0.05, 0.0, rx=0.06, rz=0.07)) as q:
        up(q, [(-0.015, 0.0), (-0.02, 0.30), (0.0, 0.33), (0.022, 0.32), (0.025, 0.215), (0.20, 0.200), (0.40, 0.225), (0.43, 0.215), (0.44, 0.0)], "land_black", seg=28)
        up(q, [(0.028, 0.20), (0.028, 0.219), (0.115, 0.212), (0.115, 0.19)], "home_red", seg=28)
        q.box((0.0, 0.07, -0.222), (0.085, 0.065, 0.02), "od_gold", 0.006)
        q.plate([(0.012, 0.0), (-0.024, -0.004), (-0.002, -0.004), (-0.012, -0.04), (0.024, 0.006), (0.002, 0.006)], "land_black", -0.234, -0.231)
    p.build()


def tp_chain():
    """Amtskette: Glieder rund um den Bauch, vorn die Medaille mit einem Stecker darauf; Ursprung an den Füßen."""
    p = Model("tp_chain")
    n = 30
    round_at = lambda y: BELLY[0] * math.sqrt(max(0.0, 1.0 - ((y - BELLY[2]) / BELLY[1]) ** 2))
    for k in range(n):
        a = math.tau * k / n
        y = 0.52 - 0.17 * max(0.0, -math.cos(a)) ** 1.5                         # hängt vorn (-Z) tiefer
        r = round_at(y) + 0.012
        egg(p, "od_gold", (math.sin(a) * r, y, math.cos(a) * r), (0.036, 0.026, 0.036), sub=1)
    with p.placed(move(0.0, 0.29, -round_at(0.29) - 0.012, rx=-0.42)) as q:     # liegt am Bauch an
        q.cyl((0, 0, 0), 0.082, 0.03, "od_gold", "z", seg=22, r=0.008)
        q.cyl((0, 0, -0.014), 0.064, 0.012, "city_teal", "z", seg=22, r=0.002)
        q.box((0, -0.012, -0.024), (0.050, 0.042, 0.014), "land_white", 0.006)
        for s in (-1, 1):
            q.box((s * 0.013, 0.020, -0.024), (0.010, 0.030, 0.010), "od_gold", 0.0)
    p.build()


def tp_board():
    """Tafel vor dem Umspannwerk: zwei Stahlpfosten, zwei Schwanenhalslampen und ein Blumenkasten."""
    p = Model("tp_board")
    for s in (-1, 1):
        p.box((s * 1.45, 0.10, 0), (0.42, 0.32, 0.42), "concrete", 0.03)
        p.box((s * 1.45, 1.55, 0.02), (0.13, 2.9, 0.13), "ink", 0.015)
        p.rod((s * 1.45, 0.3, 0.05), (s * 1.45, 1.5, 0.75), 0.03, "ink", 8)
        p.box((s * 1.45, 0.06, 0.78), (0.30, 0.22, 0.30), "concrete", 0.03)
        p.tube(curve([(s * 0.95, 2.98, 0.0), (s * 0.95, 3.30, -0.10), (s * 0.95, 3.34, -0.45), (s * 0.95, 3.18, -0.58)], 6), 0.022, "ink", seg=8)
        with p.placed(move(s * 0.95, 3.16, -0.60, rx=0.55)) as q:
            up(q, [(-0.09, 0.0), (-0.09, 0.17), (-0.06, 0.17), (0.06, 0.05), (0.10, 0.045), (0.10, 0.0)], "city_teal", seg=18)
            q.cyl((0, -0.085, 0), 0.13, 0.03, "light", seg=16, r=0.008)
    p.box((0, 2.10, -0.02), (3.60, 1.72, 0.10), "ink", 0.03)
    p.box((0, 2.10, -0.06), (3.46, 1.58, 0.06), "tint", 0.02)
    p.box((0, 2.10, -0.085), (3.28, 1.40, 0.03), "land_white", 0.012)
    for x in (-1.62, 1.62):
        for y in (1.45, 2.75):
            p.cyl((x, y, -0.105), 0.024, 0.02, "steel", "z", seg=8, r=0.003)
    p.box((0, 0.22, -0.18), (2.2, 0.36, 0.42), "home_timber", 0.02)                # Blumenkasten
    p.box((0, 0.40, -0.18), (2.08, 0.04, 0.32), "home_soil", 0.01)
    rnd = random.Random(12)
    for k in range(15):
        x, z = -0.95 + 1.9 * k / 14, -0.18 + rnd.uniform(-0.09, 0.09)
        h = rnd.uniform(0.14, 0.26)
        egg(p, "home_leaf" if k % 2 else "home_leaf_dark", (x, 0.44, z), (0.10, 0.09, 0.09), sub=1)
        p.rod((x, 0.42, z), (x + 0.01, 0.42 + h, z), 0.007, "home_leaf_dark", 5, 0.0)
        egg(p, ("home_sun", "home_pink", "home_red")[k % 3], (x + 0.01, 0.43 + h, z), (0.055, 0.04, 0.055), sub=1)
    p.build()


def tp_speaker():
    """Beschallung vom Vereinsheim: Box auf Stativ, mit Klebeband repariert."""
    p = Model("tp_speaker")
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        p.rod((0, 0.62, 0), (math.sin(a) * 0.46, 0.02, math.cos(a) * 0.46), 0.016, "ink", 8)
        egg(p, "tire", (math.sin(a) * 0.46, 0.02, math.cos(a) * 0.46), (0.03, 0.02, 0.03), sub=1)
    p.rod((0, 0.3, 0), (0, 1.45, 0), 0.022, "steel", 10)
    p.cyl((0, 0.64, 0), 0.04, 0.08, "ink", seg=10)
    p.box((0, 1.82, 0), (0.46, 0.78, 0.40), "land_black", 0.03)
    p.box((0, 1.82, -0.195), (0.40, 0.72, 0.02), "ink", 0.015)
    for y, r in ((1.66, 0.155), (2.04, 0.075)):
        p.torus((0, y, -0.21), r, 0.016, "steel", "z", 24, 6)
        p.turned([(-0.205, 0.0), (-0.175, r * 0.3), (-0.205, r)], "rack_dark", (0, y, 0), "z", 24)
        egg(p, "steel", (0, y, -0.19), (r * 0.32, r * 0.32, 0.02), sub=1)
    p.box((0.16, 1.50, -0.20), (0.16, 0.05, 0.012), "land_cloth", 0.002, rot=(0, 0, 0.5))          # Klebeband
    p.build()


def tp_cake():
    """Tisch mit Torte in Form eines Transformators, Tellern und einem Krug Limonade."""
    p = Model("tp_cake")
    p.box((0, 0.72, 0), (1.9, 0.05, 0.86), "wood", 0.012)
    for x in (-0.82, 0.82):
        for z in (-0.32, 0.32):
            p.box((x, 0.36, z), (0.06, 0.72, 0.06), "wood", 0.01)
    with p.placed(Matrix.Translation((0, 0, -0.44))) as q:
        cloth(q, 1.92, 0.44, "land_white", 0.02, 9, y=0.75, z=0.0, cols=54, rows=3, thick=0.012, seed=9)
    p.box((0, 0.752, 0), (1.94, 0.014, 0.90), "land_white", 0.004)
    # Torte: Kessel mit Kühlrippen aus Biskuit, drei Sahnetürmchen als Isolatoren
    p.box((-0.25, 0.775, -0.02), (0.86, 0.024, 0.58), "silver", 0.01)
    p.box((-0.25, 0.90, -0.02), (0.60, 0.24, 0.36), "ai_enamel", 0.04)
    for k in range(7):
        x = -0.25 - 0.24 + 0.08 * k
        for z in (-0.215, 0.175):
            p.box((x, 0.885, z), (0.034, 0.18, 0.05), "land_pink", 0.012)
    for k in range(3):
        x = -0.41 + 0.16 * k
        up(p, [(1.01, 0.0), (1.01, 0.05), (1.045, 0.034), (1.06, 0.042), (1.09, 0.026), (1.105, 0.032), (1.14, 0.0)], "land_white", (x, 0, -0.02), 12)
        egg(p, "home_red", (x, 1.145, -0.02), (0.022, 0.022, 0.022), sub=1)
    with p.on("-z", (-0.25, 0.90, -0.2425)) as q:
        q.plate([(0.03, 0.10), (-0.06, -0.01), (-0.005, -0.01), (-0.03, -0.10), (0.06, 0.015), (0.005, 0.015)], "home_sun", 0.0, 0.012)
    for k in range(5):                                                         # Tellerstapel
        up(p, [(0.0, 0.0), (0.0, 0.07), (0.014, 0.12), (0.018, 0.12), (0.006, 0.0)], "ai_enamel", (0.42, 0.76 + k * 0.011, 0.14), 20)
    up(p, [(0.0, 0.0), (0.0, 0.075), (0.17, 0.088), (0.24, 0.062), (0.26, 0.07), (0.26, 0.0)], "home_glass", (0.60, 0.76, -0.16), 18)
    up(p, [(0.006, 0.0), (0.006, 0.066), (0.15, 0.078), (0.15, 0.0)], "home_sun", (0.60, 0.76, -0.16), 18)
    for x, z in ((0.32, -0.22), (0.42, -0.10), (0.78, 0.10)):
        up(p, [(0.0, 0.0), (0.0, 0.028), (0.09, 0.036), (0.09, 0.0)], "home_red", (x, 0.76, z), 12)
    p.build()


def tp_flag():
    """Fähnchen zum Winken; Ursprung am unteren Ende des Stocks."""
    p = Model("tp_flag")
    p.rod((0, 0, 0), (0, 0.62, 0), 0.012, "od_plank", 6)
    knob(p, (0, 0.63, 0), 0.02)
    cloth(p, 0.36, 0.24, "tint", 0.02, 1.0, y=0.60, x=0.19, cols=8, rows=3, thick=0.010, seed=2)
    p.build()


BUILDERS = [tp_stage, tp_switch, tp_lever, tp_lamp, tp_lectern, tp_banner, tp_drape, tp_rope, tp_pennant, tp_tophat, tp_chain, tp_board, tp_speaker, tp_cake, tp_flag]


def portraits(folder, size=(620, 480)):
    """Ein Bild je Modell, schräg von vorn."""
    scene = lib.STAGE.scene
    cam = bpy.data.objects.new("Vorschau", bpy.data.cameras.new("Vorschau"))
    sun = bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", "SUN"))
    sun.data.energy, sun.data.angle = 3.0, 0.1
    sun.rotation_euler = (math.radians(48), 0, math.radians(-35))
    world = bpy.data.worlds.new("Vorschau")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.42, 0.50, 0.42, 1), 0.9
    for ob in (cam, sun):
        scene.collection.objects.link(ob)
    scene.world, scene.camera = world, cam
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.view_settings.view_transform = "Standard"
    cam.data.lens = 60
    os.makedirs(folder, exist_ok=True)
    obs = {name: part.object for name, part in lib.PARTS.items()}
    for name, ob in obs.items():
        for other in obs.values():
            other.hide_render = other is not ob
        scene.view_layers[0].update()
        pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        lo, hi = Vector(map(min, zip(*pts))), Vector(map(max, zip(*pts)))
        center, radius = (lo + hi) * 0.5, (hi - lo).length * 0.5
        to = (lib.G2B @ Vector((-0.55, 0.42, -0.85, 1))).to_3d().normalized()
        cam.location = center + to * radius * 3.8
        cam.rotation_euler = (-to).to_track_quat("-Z", "Y").to_euler()
        cam.data.clip_start, cam.data.clip_end = radius * 0.02, radius * 20.0
        scene.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True, scene=scene.name)


stage = lib.Stage("SWF_TownPower", "town_power.glb", "TownPower")
only = [n for n in option("--only").split(",") if n]
for build in BUILDERS:
    if not only or build.__name__ in only:
        build()
tech.shelve()
if only:                                                                       # Probe: nur ansehen, nichts exportieren
    portraits(option("--preview"))
else:
    folder = option("--preview")
    if folder:
        sys.argv.remove("--preview")
    result = stage.finish()
    for name, count in result["tris"].items():
        print("TRIS %5d %s" % (count, name))
    print("TOWN_POWER", {k: v for k, v in result.items() if k not in ("parts", "tris")}, len(result["tris"]))
    if folder:
        portraits(folder)
