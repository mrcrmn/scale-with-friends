"""Kleinteile für Gewerbe, Industrie, Baustelle und Kai. Ergebnis: assets/models/industry_decor.glb.

Ursprung auf dem Boden (Bojen: Wasserlinie), vorne ist -Z. Jedes Modell steht oft in der Welt und wird als
MultiMesh gezeichnet: höchstens fünf Materialien, „tint“ nimmt die Farbe der Instanz.

    blender -b --factory-startup -P tools/blender/build_industry_decor.py
"""

import importlib
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import yard_parts as yard

importlib.reload(yard)
from swf_lib import X, Y, Z, cut, ribbon
from tech_parts import Model, circle, rect, slab, soften


def at(x, y, z, turn=0.0, lean=0.0, roll=0.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Y") @ Matrix.Rotation(lean, 4, "X") @ Matrix.Rotation(roll, 4, "Z")


# --- Paletten und Fässer --------------------------------------------------------------------------

def pallet_stacks():
    rng = random.Random(3)
    p = Model("pallet_stack")                                                  # sieben Paletten, nicht ganz bündig
    for k in range(7):
        yard.pallet(p, k * 0.146, 0.0, rng.uniform(-0.035, 0.035), (rng.uniform(-0.03, 0.03), rng.uniform(-0.025, 0.025)))
    p.build()
    p = Model("pallet_lean")                                                   # drei liegen, eine lehnt daran
    for k in range(3):
        yard.pallet(p, k * 0.146, 0.0, rng.uniform(-0.05, 0.05), (rng.uniform(-0.03, 0.03), 0.10))
    with p.placed(at(0.08, 0.0, -0.66, 0.05, math.radians(66))) as q:
        yard.pallet(q, -0.144, 0.0, 0.0, (0, -0.40))
    p.build()


def drum_shape(p):
    """200-Liter-Fass 0,59 × 0,88."""
    r = 0.285
    prof = [(0.0, 0.0), (0.0, r + 0.008), (0.022, r + 0.008), (0.028, r)]
    for y in (0.29, 0.58):
        prof += [(y - 0.022, r), (y, r + 0.012), (y + 0.022, r)]
    prof += [(0.848, r), (0.854, r + 0.008), (0.876, r + 0.008), (0.876, r - 0.008), (0.858, r - 0.014), (0.858, 0.0)]
    p.turned(prof, "tint", axis="y", seg=20)
    p.cyl((0.17, 0.866, 0.05), 0.036, 0.020, "steel", seg=10, r=0.0)
    p.cyl((-0.17, 0.864, -0.05), 0.020, 0.016, "steel", seg=8, r=0.0)
    n = 8                                                                      # Etikett: Warnraute mit Blitz
    for mat, w, y0, y1, lift in (("white", 0.62, 0.335, 0.535, 0.003), ("ind_red", 0.62, 0.500, 0.535, 0.005)):
        import bmesh
        bm = bmesh.new()
        cols = [[bm.verts.new((-(r + lift) * math.sin(a), y, -(r + lift) * math.cos(a))) for y in (y0, y1)] for a in [(-0.5 + k / n) * w for k in range(n + 1)]]
        for a, b in zip(cols, cols[1:]):
            bm.faces.new((a[0], a[1], b[1], b[0]))
        bm.normal_update()
        if bm.faces[:][n // 2].normal.z > 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        p.merge(bm, mat)
    with p.on("-z", (0, 0.412, -(r + 0.006))) as q:
        tech.bolt(q, 0, 0, 0.110, "ink", 1)


def drums():
    p = Model("drum")
    drum_shape(p)
    p.build()


# --- Gitterboxen ------------------------------------------------------------------------------------

def mesh_box(name, scrap, fill=None):
    """Gitterbox 1,24 × 0,97 × 0,83; scrap: voll mit altem Rechnerkram, fill: Funktion für anderen Inhalt."""
    p = Model(name)
    w, d, y0, y1 = 1.24, 0.83, 0.17, 0.97
    for x in (-w / 2 + 0.025, w / 2 - 0.025):
        for z in (-d / 2 + 0.025, d / 2 - 0.025):
            p.box((x, 0.485, z), (0.050, 0.97, 0.050), "ind_zinc", 0.0)
            p.box((x, 0.020, z), (0.110, 0.040, 0.110), "ind_zinc", 0.0)
    for y in (y0, y1 - 0.02):
        for z in (-d / 2 + 0.02, d / 2 - 0.02):
            p.box((0, y, z), (w - 0.06, 0.040, 0.030), "ind_zinc", 0.0)
        for x in (-w / 2 + 0.02, w / 2 - 0.02):
            p.box((x, y, 0), (0.030, 0.040, d - 0.06), "ind_zinc", 0.0)
    h, mid = y1 - y0 - 0.04, (y0 + y1) / 2
    for z in (-d / 2 + 0.018, d / 2 - 0.018):
        yard.grid(p, (0, mid, z), X, Y, w - 0.09, h, 13, 7, 0.0045, "steel")
    for x in (-w / 2 + 0.018, w / 2 - 0.018):
        yard.grid(p, (x, mid, 0), Z, Y, d - 0.09, h, 9, 7, 0.0045, "steel")
    p.box((0, y0 + 0.015, 0), (w - 0.08, 0.020, d - 0.08), "wood", 0.0)        # Holzboden
    p.box((0, 0.575, -d / 2 + 0.008), (w - 0.10, 0.030, 0.022), "ind_zinc", 0.0)       # Klappe vorn
    with p.on("-z", (0.36, 0.72, -d / 2 + 0.004)) as q:                        # Lagerschild
        q.box((0, 0, 0), (0.26, 0.15, 0.008), "white", 0.0)
        yard.digits(q, "404", -0.075, 0.0, 0.085, "ind_red", 0.0050)
    if scrap:
        rng = random.Random(11)
        for k in range(16):                                                    # Gehäuse, Platinen und Lüfter wild durcheinander
            layer = k // 6
            x, z = -0.40 + (k % 3) * 0.38 + rng.uniform(-0.05, 0.05), (-0.18 if (k // 3) % 2 else 0.18) + rng.uniform(-0.04, 0.04)
            y = y0 + 0.13 + layer * 0.24 + rng.uniform(-0.02, 0.04)
            with p.placed(at(x, y, z, rng.uniform(-0.7, 0.7), rng.uniform(-0.35, 0.35), rng.uniform(-0.3, 0.3))) as q:
                if k % 4 == 0:                                                 # alter Rechner
                    q.box((0, 0, 0), (0.34, 0.20, 0.30), "tint", 0.0)
                    q.quads([(0.0, 0.03, 0.24, 0.05), (0.09, -0.05, 0.05, 0.05)], "ink", -0.151)
                    q.box((0, 0.0, -0.151), (0.26, 0.03, 0.006), "ink", 0.0)
                elif k % 4 == 1:                                               # Grafikkarte
                    q.box((0, 0, 0), (0.36, 0.055, 0.15), "ink", 0.0)
                    for s in (-1, 1):
                        q.cyl((s * 0.09, 0.030, 0), 0.058, 0.008, "steel", seg=10, r=0.0)
                    q.box((0, -0.035, 0), (0.34, 0.010, 0.16), "ind_rust", 0.0)
                elif k % 4 == 2:                                               # Bildschirm
                    q.box((0, 0, 0), (0.40, 0.045, 0.26), "ink", 0.0)
                    q.box((0, 0.024, 0), (0.35, 0.006, 0.21), "steel", 0.0)
                else:
                    q.box((0, 0, 0), (0.24, 0.12, 0.20), "tint", 0.0)
    if fill:
        fill(p)
    p.build()


# --- Rohre, Kabeltrommel ----------------------------------------------------------------------------

def pipes():
    """Rohrbündel 3,0 lang auf Kanthölzern, von Bändern gehalten."""
    p = Model("pipe_bundle")
    r, ln = 0.125, 3.0
    rows = [(4, 0.0), (3, 0.5), (2, 1.0)]
    spots = []
    for k, (n, off) in enumerate(rows):
        for i in range(n):
            spots.append(((i - (n - 1) / 2) * r * 2.03, 0.10 + r + k * r * 1.76))
    for i, (z, y) in enumerate(spots):
        push = [0.0, 0.05, -0.04, 0.02, -0.02, 0.06, 0.0, 0.03, -0.05][i]
        a, b = push - ln / 2, push + ln / 2
        p.turned([(a, r - 0.018), (a, r), (b - 0.16, r), (b - 0.14, r + 0.012), (b, r + 0.012), (b, r - 0.010), (b - 0.14, r - 0.018)], "tint", (0, y, z), "x", 12)
    for x in (-1.0, 1.0):
        p.box((x, 0.05, 0), (0.10, 0.10, 1.20), "wood", 0.0)
        for s in (-1, 1):                                                      # Keile
            p.box((x, 0.145, s * 0.545), (0.10, 0.10, 0.06), "wood", 0.0, rot=(s * 0.35, 0, 0))
        top = 0.10 + r + 2 * r * 1.76 + r
        ribbon(p, [(x, 0.10, -0.50), (x, 0.16, -r * 4.10), (x, 0.10 + r * 1.3, -r * 4.10), (x, top - r * 0.35, -r * 1.95), (x, top + 0.004, -r * 1.05), (x, top + 0.004, r * 1.05),
                   (x, top - r * 0.35, r * 1.95), (x, 0.10 + r * 1.3, r * 4.10), (x, 0.16, r * 4.10), (x, 0.10, 0.50)], 0.034, 0.004, "ink")
    p.build()


def cable_drum():
    """Kabeltrommel aus Holz, Ø 1,3 × 0,84, steht auf den Flanschen (Achse x)."""
    p = Model("cable_drum")
    r = 0.65
    c = (0, r, 0)
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.36, s * 0.42))
        p.turned([(x0, 0.0), (x0, r - 0.006), (x0 + 0.006, r), (x1 - 0.006, r), (x1, r - 0.006), (x1, 0.0)], "wood", c, "x", 24)
        with p.on("+x" if s > 0 else "-x", (s * 0.4205, r, 0)) as q:           # Brettfugen, Nabe, Bolzen
            for k in range(-3, 4):
                y = k * 0.165 + 0.02
                half = math.sqrt(max(r * r - y * y, 0)) - 0.03
                q.quads([(0, y, half * 2, 0.012)], "bark", 0.0006)
            q.cyl((0, 0, 0.006), 0.115, 0.016, "steel", "z", seg=14, r=0.0)
            q.plate(circle(0, 0, 0.055, 12), "ink", 0.0, 0.0150)
            for k in range(5):
                t = math.tau * k / 5 + 0.3
                q.cyl((math.cos(t) * 0.30, math.sin(t) * 0.30, 0.006), 0.026, 0.018, "steel", "z", seg=6, r=0.0)
            q.quads([(0, 0.40, 0.34, 0.12)], "white", 0.0016)
            q.quads([(-0.06, 0.42, 0.18, 0.030), (-0.03, 0.375, 0.24, 0.016)], "ink", 0.0024)
            tech.bolt(q, 0.115, 0.40, 0.085, "ink", 8)
    wind = [(-0.362, 0.0)]
    n = 9
    for k in range(n):
        x, w = -0.36 + 0.72 * k / n, 0.72 / n
        wind += [(x + 0.002, 0.475), (x + w * 0.28, 0.508), (x + w * 0.72, 0.508)]
    wind += [(0.360, 0.475), (0.362, 0.0)]
    p.turned(wind, "tint", c, "x", 20)
    end = [(0.10, r + 0.10, -0.505), (0.10, r - 0.20, -0.500), (0.11, 0.16, -0.60), (0.16, 0.050, -0.76), (0.30, 0.036, -0.90), (0.42, 0.036, -0.86)]
    p.tube(yard.curve(end, 3), 0.036, "tint", seg=8)
    p.build()


# --- Baustelle --------------------------------------------------------------------------------------

def barrier():
    """Absperrschranke 2,0 × 1,05 mit rot-weißem Brett und Tastleiste; die Leuchte ist ein eigenes Modell."""
    p = Model("barrier")
    for y, h, n in ((0.86, 0.25, 6), (0.32, 0.12, 12)):
        p.box((0, y, 0), (2.0, h, 0.045), "white", 0.0)
        for name, z in (("-z", -0.0228), ("+z", 0.0228)):
            with p.on(name, (0, y, z)) as q:
                yard.stripes(q, 0, 0, 2.0, h, n, "ind_red", 0.0006, 0.75)
    for s in (-1, 1):
        p.box((s * 0.80, 0.55, 0.036), (0.050, 0.98, 0.028), "ind_zinc", 0.0)
        foot = slab([(-0.40, 0.0), (0.40, 0.0), (0.36, 0.105), (0.13, 0.125), (-0.13, 0.125), (-0.36, 0.105)], "ink", Z, Y, X, s * 0.80 - 0.13, s * 0.80 + 0.13, 0.02, 2)
        soften(foot, 0.012, 1)
        p.skin([foot])
    p.build()
    p = Model("warn_lamp")                                                     # Bakenleuchte 0,18 × 0,30
    p.box((0, 0.065, 0), (0.17, 0.13, 0.085), "ind_yellow", 0.016, seg=1)
    p.box((0, 0.012, 0), (0.05, 0.05, 0.05), "ink", 0.0)
    for s in (-1, 1):
        p.turned([(0.0, 0.0), (0.0, 0.092), (s * 0.018, 0.092), (s * 0.030, 0.070), (s * 0.036, 0.0)], "ind_lamp", (0, 0.205, s * 0.012), "z", 16)
    p.torus((0, 0.205, 0), 0.090, 0.012, "ind_yellow", seg=16, sides=4)
    p.build()


def cone_shape(p):
    """Leitkegel 0,50 hoch."""
    p.box((0, 0.018, 0), (0.29, 0.036, 0.29), "ink", 0.010, seg=1)
    prof = [(0.036, 0.0), (0.036, 0.120), (0.050, 0.112), (0.170, 0.084)]
    p.turned(prof, "ind_orange", axis="y", seg=16)
    p.turned([(0.170, 0.0), (0.170, 0.084), (0.270, 0.0615), (0.270, 0.0)], "white", axis="y", seg=16)
    p.turned([(0.270, 0.0), (0.270, 0.0615), (0.350, 0.0435), (0.350, 0.0)], "ind_orange", axis="y", seg=16)
    p.turned([(0.350, 0.0), (0.350, 0.0435), (0.415, 0.0290), (0.415, 0.0)], "white", axis="y", seg=16)
    p.turned([(0.415, 0.0), (0.415, 0.0290), (0.490, 0.0150), (0.500, 0.0100), (0.500, 0.0)], "ind_orange", axis="y", seg=16)


def cone():
    p = Model("cone")
    cone_shape(p)
    p.build()


def fence(name, tarp):
    """Bauzaunfeld 3,5 × 2,0 mit Betonfüßen an den Enden; tarp: bedruckte Plane (tint)."""
    p = Model(name)
    w, y0, y1 = 3.42, 0.14, 2.0
    frame = [((-w / 2, 0.06, 0), (-w / 2, y1, 0)), ((w / 2, 0.06, 0), (w / 2, y1, 0)), ((-w / 2, y1, 0), (w / 2, y1, 0)), ((-w / 2, y0, 0), (w / 2, y0, 0))]
    yard.wires(p, frame, 0.021, "ind_zinc", 6)
    if tarp:
        import bmesh
        bm = bmesh.new()                                                       # Plane mit leichten Falten, beidseitig sichtbar
        cols = []
        for k in range(15):
            x = -w / 2 + 0.05 + (w - 0.10) * k / 14
            cols.append([bm.verts.new((x, y, -0.030 + 0.012 * math.sin(k * 1.9 + j))) for j, y in enumerate((0.24, 0.90, 1.92))])
        for a, b in zip(cols, cols[1:]):
            for j in range(2):
                bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
        bm.normal_update()
        ret = bmesh.ops.duplicate(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:])
        back = [g for g in ret["geom"] if isinstance(g, bmesh.types.BMFace)]
        for v in [g for g in ret["geom"] if isinstance(g, bmesh.types.BMVert)]:
            v.co.z += 0.006
        bm.normal_update()
        front = [f for f in bm.faces if f not in set(back)]
        for faces, sign in ((front, -1), (back, 1)):
            flip = [f for f in faces if f.normal.z * sign < 0]
            if flip:
                bmesh.ops.reverse_faces(bm, faces=flip)
        p.merge(bm, "tint")
        for x in [-w / 2 + 0.03 + (w - 0.06) * k / 6 for k in range(7)]:       # Kabelbinder
            p.box((x, 1.94, -0.012), (0.014, 0.14, 0.050), "ink", 0.0)
    else:
        yard.grid(p, (0, (y0 + y1) / 2, 0), X, Y, w - 0.10, y1 - y0 - 0.08, 22, 7, 0.0042, "steel")
    for s in (-1, 1):
        foot = slab([(-0.36, 0.0), (0.36, 0.0), (0.32, 0.13), (-0.32, 0.13)], "concrete", Z, Y, X, s * w / 2 - 0.11, s * w / 2 + 0.11)
        soften(foot, 0.018, 1)
        p.skin([foot])
        p.box((s * (w / 2 - 0.01), 1.55, 0), (0.09, 0.050, 0.075), "ind_zinc", 0.0)
    p.build()


def skip():
    """Absetzmulde 3,3 × 1,45 × 1,75 voll Bauschutt (und Hardware, die das nicht verdient hat)."""
    p = Model("skip")
    side = [(-1.65, 1.40), (-1.65, 1.16), (-0.98, 0.06), (0.98, 0.06), (1.65, 1.16), (1.65, 1.40)]
    hull = slab(side, "tint", X, Y, Z, -0.84, 0.84)
    inner = slab([(-1.60, 1.60), (-1.59, 1.17), (-0.95, 0.11), (0.95, 0.11), (1.59, 1.17), (1.60, 1.60)], "tint", X, Y, Z, -0.79, 0.79)
    cut(hull, inner, "DIFFERENCE")
    p.skin([hull])
    for s in (-1, 1):
        p.box((0, 1.40, s * 0.845), (3.36, 0.085, 0.085), "tint", 0.012, seg=1)
        p.box((s * 1.655, 1.40, 0), (0.085, 0.085, 1.62), "tint", 0.012, seg=1)
        for x in (-0.62, 0.0, 0.62):                                           # Rippen
            p.box((x, 0.71, s * 0.862), (0.090, 1.30, 0.060), "tint", 0.0)
        for x in (-1.02, 1.02):                                                # Tragzapfen
            p.cyl((x, 1.05, s * 0.90), 0.055, 0.12, "steel", "z", seg=12, r=0.0)
            p.cyl((x, 1.05, s * 0.955), 0.080, 0.020, "steel", "z", seg=12, r=0.0)
        with p.on("+z" if s > 0 else "-z", (0, 0.30, s * 0.8405)) as q:        # Warnschraffur an den Ecken
            for t in (-1, 1):
                q.quads([(t * 1.30, 0.93, 0.34, 0.13)], "white", 0.0010)
                yard.stripes(q, t * 1.30, 0.93, 0.34, 0.13, 3, "ind_red", 0.0020, 0.9)
        p.box((s * 0.80, 0.030, 0), (0.12, 0.06, 1.55), "tint", 0.0)
    # Schutt: unregelmäßiger Haufen aus Brocken, Brettern und einem Bildschirm
    rng = random.Random(5)
    import bmesh
    bm = bmesh.new()
    nx, nz = 9, 5
    grid = [[bm.verts.new((-1.56 + 3.12 * i / nx, 1.14 + (0.0 if i in (0, nx) or j in (0, nz) else rng.uniform(0.05, 0.34)), -0.785 + 1.57 * j / nz)) for j in range(nz + 1)]
            for i in range(nx + 1)]
    for i in range(nx):
        for j in range(nz):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    bm.normal_update()
    bmesh.ops.triangulate(bm, faces=bm.faces)
    if sum(f.normal.y for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm, "concrete")
    for k in range(12):
        s = rng.uniform(0.14, 0.32)
        p.box((rng.uniform(-1.3, 1.3), 1.32 + rng.uniform(0, 0.10), rng.uniform(-0.58, 0.58)), (s, s * 0.7, s * 0.85), "concrete" if k % 3 else "ind_rust", 0.02,
              rot=(rng.uniform(-0.6, 0.6), rng.uniform(0, 3), rng.uniform(-0.6, 0.6)), seg=1)
    for x, z, t, l, roll in ((-0.70, 0.10, 0.5, 1.7, 0.42), (0.35, -0.25, -0.7, 1.5, -0.35), (0.10, 0.35, 0.15, 1.9, 0.25)):
        with p.placed(at(x, 1.48, z, t, 0, roll)) as q:
            q.box((0, 0, 0), (l, 0.035, 0.16), "wood", 0.0)
    p.build()


def toilet():
    """Baustellen-Toilette 1,1 × 2,3 × 1,1 (tint) mit weißem Dach und Besetzt-Anzeige."""
    p = Model("site_toilet")
    p.box((0, 0.07, 0), (1.12, 0.14, 1.14), "ink", 0.0)
    body = slab(rect(0, 0, 1.06, 1.06), "tint", X, Z, Y, 0.14, 2.06, 0.06, 2)
    p.skin([body])
    for s in (-1, 1):                                                          # senkrechte Sicken
        for k in range(4):
            p.box((s * 0.532, 1.05, -0.33 + k * 0.22), (0.022, 1.55, 0.090), "tint", 0.0)
            p.box((s * (0.11 + (k % 2) * 0.22), 1.05, 0.532), (0.090, 1.55, 0.022), "tint", 0.0) if k < 2 else None
        for k in range(4):                                                     # Lüftung unterm Dach
            p.box((s * 0.531, 1.95, -0.30 + k * 0.20), (0.012, 0.070, 0.130), "ink", 0.0)
    roof = slab([(-0.60, 2.05), (0.60, 2.05), (0.56, 2.16), (0.30, 2.29), (-0.30, 2.29), (-0.56, 2.16)], "white", X, Y, Z, -0.60, 0.60)
    soften(roof, 0.030, 1)
    p.skin([roof])
    p.cyl((0.36, 2.30, 0.36), 0.050, 0.26, "ink", seg=10, r=0.0)
    with p.on("-z", (0, 0, -0.531)) as q:
        q.box((0, 1.08, 0.008), (0.80, 1.76, 0.030), "tint", 0.012, seg=1)
        q.box((0, 1.08, -0.004), (0.86, 1.82, 0.010), "ink", 0.0)
        q.box((0.32, 1.05, 0.030), (0.060, 0.15, 0.030), "ink", 0.0)
        q.quads([(0.32, 1.16, 0.055, 0.030)], "ind_red", 0.0245)
        q.quads([(0, 1.60, 0.30, 0.30)], "white", 0.0245)                      # Schild: Einhorn war zu teuer, also ein Strichmännchen
        q.plate(circle(0, 1.690, 0.034, 12), "ink", 0.0240, 0.0256)
        q.quads([(0, 1.595, 0.070, 0.105), (-0.022, 1.505, 0.022, 0.090), (0.022, 1.505, 0.022, 0.090)], "ink", 0.0256)
    p.build()


# --- Werkstatt ---------------------------------------------------------------------------------------

def trolley():
    """Werkstattwagen 0,72 × 1,0 × 0,46 mit sechs Schubladen; oben liegt noch Werkzeug."""
    p = Model("tool_trolley")
    p.box((0, 0.505, 0), (0.64, 0.74, 0.42), "ind_red", 0.020, seg=1)
    top = slab(rect(0, 0, 0.70, 0.46), "ink", X, Z, Y, 0.875, 0.925, 0.03, 3)
    cut(top, slab(rect(0, 0, 0.64, 0.40), "ink", X, Z, Y, 0.900, 1.0, 0.02, 3), "DIFFERENCE")
    p.skin([top])
    y = 0.845
    for h in (0.075, 0.075, 0.075, 0.110, 0.140, 0.190):                       # Schubladen mit Griffleiste
        y -= h
        out = 0.10 if h == 0.110 else 0.0                                      # eine steht offen, wie immer
        p.box((0, y + h / 2, -0.216 - out), (0.590, h - 0.012, 0.014), "ind_red", 0.0)
        p.box((0, y + h - 0.018, -0.228 - out), (0.560, 0.014, 0.016), "steel", 0.0)
        if out:
            p.box((0, y + h / 2 - 0.01, -0.262), (0.560, h - 0.035, 0.100), "ink", 0.0)
            p.rod((-0.20, y + h - 0.024, -0.275), (0.06, y + h - 0.024, -0.255), 0.010, "steel", seg=6, r=0.0)
            p.box((0.16, y + h - 0.026, -0.265), (0.12, 0.018, 0.034), "ind_yellow", 0.0)
    for x in (-0.27, 0.27):
        for z in (-0.16, 0.16):
            p.cyl((x, 0.055, z), 0.055, 0.036, "ink", "x", seg=14, r=0.0)
            p.box((x, 0.110, z), (0.060, 0.050, 0.050), "steel", 0.0)
    p.tube([(0.335, 0.80, -0.16), (0.400, 0.82, -0.16), (0.400, 0.82, 0.16), (0.335, 0.80, 0.16)], 0.013, "steel", seg=6)
    p.box((-0.14, 0.922, 0.04), (0.24, 0.030, 0.10), "ind_yellow", 0.008, rot=(0, 0.35, 0), seg=1)    # Wasserwaage
    p.rod((0.06, 0.912, -0.10), (0.25, 0.912, 0.02), 0.009, "steel", seg=6, r=0.0)
    p.cyl((0.16, 0.955, 0.11), 0.040, 0.095, "white", seg=12, r=0.0)           # Kaffeebecher
    p.torus((0.205, 0.955, 0.11), 0.024, 0.006, "white", seg=8, sides=4)
    p.build()


def gas_rack():
    """Flaschengestell 1,3 × 1,75 × 0,55 mit fünf Gasflaschen."""
    p = Model("gas_rack")
    p.box((0, 0.045, 0), (1.36, 0.05, 0.50), "rack_dark", 0.0)
    for x in (-0.62, 0.62):
        p.box((x, 0.012, 0), (0.08, 0.024, 0.50), "rack_dark", 0.0)
        p.tube([(x * 1.06, 0.06, 0.22), (x * 1.06, 1.34, 0.22)], 0.022, "rack_dark", seg=6)
        p.tube([(x * 1.06, 0.06, -0.20), (x * 1.06, 0.66, -0.20), (x * 1.06, 0.72, -0.14), (x * 1.06, 0.72, 0.22)], 0.018, "rack_dark", seg=6)
    for y in (0.62, 1.30):
        p.box((0, y, 0.215), (1.34, 0.06, 0.025), "rack_dark", 0.0)
    r = 0.112
    for k, (mat, h) in enumerate((("ind_red", 1.42), ("ind_blue", 1.42), ("ind_zinc", 1.30), ("ind_blue", 1.42), ("ind_red", 1.16))):
        x = -0.50 + k * 0.25
        p.turned([(0.07, 0.0), (0.07, r), (h - 0.17, r)], "ind_zinc" if mat != "ind_red" else "ind_red", (x, 0, 0.05), "y", 14)
        p.turned([(h - 0.17, r), (h - 0.08, r * 0.78), (h - 0.02, r * 0.36), (h, r * 0.34)], mat, (x, 0, 0.05), "y", 14)
        p.turned([(h - 0.01, 0.0), (h - 0.01, 0.046), (h + 0.12, 0.042), (h + 0.14, 0.028), (h + 0.14, 0.0)], "ind_zinc" if k != 1 else "rack_dark", (x, 0, 0.05), "y", 10)
    links = []                                                                 # Sicherungskette
    pts = []
    for k in range(6):
        pts += [(-0.655 + k * 0.262, 0.98, 0.0 if k in (0, 5) else -0.070)]
    p.tube(yard.curve(pts, 2), 0.009, "steel", seg=5)
    with p.on("-z", (0, 0.62, -0.075)) as q:                                   # Schild: Rauchen kostet Runway
        q.box((0, 0, 0), (0.30, 0.22, 0.008), "ind_yellow", 0.0)
        q.box((0, 0, -0.002), (0.32, 0.24, 0.008), "ink", 0.0)
        flame = [(0.0, -0.034), (0.016, -0.030), (0.024, -0.014), (0.020, 0.002), (0.012, 0.014), (0.010, 0.002), (0.002, 0.012), (0.002, 0.036), (-0.010, 0.018), (-0.020, 0.000), (-0.024, -0.016), (-0.015, -0.030)]
        q.plate([(x * 2.4, y * 2.4) for x, y in flame], "ink", 0.0040, 0.0052)
    p.build()


def crate():
    """Maschinenkiste 1,2 × 0,95 × 0,9 aus Brettern mit Eckleisten."""
    p = Model("wood_crate")
    w, h, d = 1.20, 0.80, 0.90
    for x in (-0.45, 0.0, 0.45):
        p.box((x, 0.045, 0), (0.10, 0.09, d), "bark", 0.0)
    y0 = 0.09
    p.box((0, y0 + h / 2, 0), (w - 0.05, h - 0.02, d - 0.05), "bark", 0.0)
    for k in range(4):
        y = y0 + h * (k + 0.5) / 4
        for s in (-1, 1):
            p.box((0, y, s * (d / 2 - 0.015)), (w - 0.02, h / 4 - 0.014, 0.024), "wood", 0.0)
            p.box((s * (w / 2 - 0.015), y, 0), (0.024, h / 4 - 0.014, d - 0.02), "wood", 0.0)
    for k in range(5):
        p.box((0, y0 + h - 0.002, -d / 2 + d * (k + 0.5) / 5), (w, 0.026, d / 5 - 0.014), "wood", 0.0)
    for s in (-1, 1):
        for x in (-w / 2 + 0.06, w / 2 - 0.06):
            p.box((x, y0 + h / 2, s * (d / 2 + 0.012)), (0.10, h, 0.026), "wood", 0.0)
        p.box((0, y0 + h / 2, s * (d / 2 + 0.010)), (0.09, math.hypot(w - 0.24, h) * 0.98, 0.022), "wood", 0.0, rot=(0, 0, math.atan2(w - 0.24, h)))
    with p.on("-z", (0.30, 0.66, -d / 2 - 0.0035)) as q:
        tech.icon_this_way_up(q, 0, 0, 0.17)
    p.build()


def tires():
    p = Model("tire_stack")                                                    # vier alte Reifen, der oberste schief
    rng = random.Random(8)
    for k in range(4):
        c = (rng.uniform(-0.04, 0.04), 0.0, rng.uniform(-0.04, 0.04))
        with p.placed(at(c[0], k * 0.205 + (0.06 if k == 3 else 0.0), c[2], 0, 0.20 if k == 3 else 0.0)) as q:
            q.turned([(0.03, 0.185), (0.0, 0.215), (0.0, 0.300), (0.040, 0.332), (0.165, 0.332), (0.205, 0.300), (0.205, 0.215), (0.175, 0.185)], "ink", axis="y", seg=20)
            q.torus((0, 0.205, 0), 0.262, 0.006, "dark", axis="y", seg=20, sides=3)
    p.build()


# --- Kai ----------------------------------------------------------------------------------------------

def bollard_shape(p):
    p.box((0, 0.018, 0), (0.70, 0.036, 0.70), "rack_dark", 0.012, seg=1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.cyl((sx * 0.275, 0.046, sz * 0.275), 0.028, 0.030, "steel", seg=6, r=0.0)
    p.turned([(0.030, 0.0), (0.030, 0.300), (0.075, 0.268), (0.300, 0.248), (0.375, 0.262), (0.410, 0.330), (0.450, 0.352), (0.510, 0.345), (0.555, 0.290), (0.575, 0.180), (0.580, 0.0)],
             "ind_yellow", axis="y", seg=20)
    p.turned([(0.150, 0.2635), (0.150, 0.2675), (0.255, 0.2560), (0.255, 0.2520)], "ink", axis="y", seg=20)


def quay():
    """Poller mit und ohne Festmacher, aufgeschossenes Tau, Fender."""
    p = Model("bollard")
    bollard_shape(p)
    p.build()
    p = Model("bollard_rope")
    bollard_shape(p)
    turns = [(0.298 * math.cos(a), 0.300 + 0.052 * k / 14, 0.298 * math.sin(a)) for k in range(0, 34) for a in [math.tau * k / 14]]
    # Das freie Ende hängt über die Kaikante (0,6 m neben der Pollermitte, Richtung +Z) ins Wasser
    turns += [(0.36, 0.40, 0.36), (0.42, 0.24, 0.52), (0.45, 0.075, 0.62), (0.46, 0.00, 0.685), (0.47, -0.14, 0.715), (0.50, -1.00, 0.80), (0.56, -2.00, 0.98), (0.62, -2.95, 1.25)]
    p.tube(turns, 0.034, "ind_rope", seg=6)
    p.build()

    p = Model("rope_coil")
    pts = []
    for k in range(6 * 14):
        a = math.tau * k / 14
        layer = k // 42
        r = (0.40 - 0.062 * (k % 42) / 14) if layer == 0 else (0.23 + 0.062 * (k % 42) / 14)
        pts.append((r * math.cos(a), 0.034 + layer * 0.058, r * math.sin(a)))
    pts += [(0.50, 0.060, 0.12), (0.62, 0.036, 0.30), (0.60, 0.034, 0.55)]
    p.tube(pts, 0.032, "ind_rope", seg=6)
    p.build()


def buoys():
    """Fahrwassertonne (tint) und Ankerball; Ursprung ist die Wasserlinie."""
    p = Model("buoy")
    p.turned([(-0.34, 0.0), (-0.34, 0.42), (-0.24, 0.62), (0.10, 0.66), (0.22, 0.60), (0.28, 0.46), (0.28, 0.0)], "tint", axis="y", seg=20)
    p.turned([(0.02, 0.655), (0.02, 0.672), (0.09, 0.676), (0.09, 0.655)], "ink", axis="y", seg=20)
    legs = []
    for k in range(4):
        t = math.tau * (k + 0.5) / 4
        legs.append(((0.40 * math.cos(t), 0.26, 0.40 * math.sin(t)), (0.13 * math.cos(t), 1.52, 0.13 * math.sin(t))))
    yard.wires(p, legs, 0.026, "tint", 6)
    ring = [tuple(0.29 * f for f in (math.cos(math.tau * (k + 0.5) / 4), 0, math.sin(math.tau * (k + 0.5) / 4))) for k in range(4)]
    yard.wires(p, [((a[0], 0.78, a[2]), (b[0], 0.78, b[2])) for a, b in zip(ring, ring[1:] + ring[:1])], 0.018, "tint", 4)
    p.cyl((0, 1.53, 0), 0.165, 0.035, "ink", seg=14, r=0.0)
    p.turned([(1.545, 0.0), (1.545, 0.075), (1.680, 0.072), (1.720, 0.040), (1.725, 0.0)], "ind_lamp", axis="y", seg=12)
    p.box((0, 1.12, -0.225), (0.30, 0.30, 0.016), "white", 0.0, rot=(-0.215, 0, 0))
    with p.placed(at(0, 1.12, -0.2355, math.pi, 0.215)) as q:
        yard.digits(q, "42", -0.088, 0.0, 0.150, "ink", 0.0)
    p.build()
    p = Model("buoy_ball")
    prof = [(0.27 * -math.cos(math.pi * k / 10) + 0.06, 0.27 * math.sin(math.pi * k / 10)) for k in range(11)]
    p.turned(prof, "tint", axis="y", seg=18)
    p.turned([(0.035, 0.268), (0.035, 0.282), (0.095, 0.282), (0.095, 0.268)], "white", axis="y", seg=18)
    p.torus((0, 0.375, 0), 0.050, 0.013, "steel", seg=12, sides=5)
    p.build()


def gull_shape(p, legs=True):
    """Möwe im Stand, 0,34 hoch, schaut nach -Z und denkt an Pommes."""
    rings = []
    n = 12
    shape = [(-0.215, 0.185, 0.010, 0.008), (-0.150, 0.190, 0.050, 0.030), (-0.05, 0.185, 0.072, 0.062), (0.05, 0.182, 0.076, 0.072), (0.11, 0.196, 0.062, 0.066),
             (0.140, 0.235, 0.042, 0.048), (0.150, 0.275, 0.040, 0.042), (0.160, 0.310, 0.036, 0.034), (0.165, 0.338, 0.014, 0.012)]
    for t, y, rx, ry in shape:
        flat = 0.0 if y < 0.20 else min((y - 0.196) / 0.06, 1.0)              # der Hals dreht die Querschnitte nach oben
        ring = []
        for k in range(n):
            a = math.tau * k / n
            up = Vector((0, 1 - flat, 0)) + Vector((0, 0, flat))
            ring.append(Vector((0, y, -t)) + Vector((1, 0, 0)) * (rx * math.cos(a)) + up * (ry * math.sin(a)))
        rings.append(ring)
    p.loft(rings, "white")
    for s in (-1, 1):                                                          # Flügel liegen an, schwarze Spitzen
        wing = [Vector((s * 0.064, 0.215, -0.085)), Vector((s * 0.076, 0.200, -0.02)), Vector((s * 0.062, 0.210, 0.09)), Vector((s * 0.020, 0.222, 0.225))]
        for a, b, w0, w1, mat in ((wing[0], wing[1], 0.012, 0.044, "steel"), (wing[1], wing[2], 0.044, 0.034, "steel"), (wing[2], wing[3], 0.033, 0.007, "ink")):
            d = (b - a).normalized()
            up = Vector((0, 1, 0))
            out = Vector((s, 0, 0)) * 0.010
            quad = [[a + up * w0, a + out, a - up * w0, a - out], [b + up * w1, b + out, b - up * w1, b - out]]
            p.loft(quad, mat)
        p.box((s * 0.036, 0.305, -0.176), (0.010, 0.010, 0.010), "ink", 0.0)
        if legs:
            p.rod((s * 0.030, 0.0, -0.030), (s * 0.028, 0.130, -0.020), 0.0065, "ind_orange", seg=5, r=0.0)
            p.box((s * 0.030, 0.005, -0.050), (0.040, 0.010, 0.055), "ind_orange", 0.0)
    p.box((0, 0.297, -0.222), (0.020, 0.020, 0.062), "ind_orange", 0.006, rot=(-0.12, 0, 0), seg=1)


def gull():
    """Möwe, dazu ein Pfahl."""
    p = Model("gull")
    gull_shape(p)
    p.build()
    p = Model("pile")                                                          # Dalben: drei Pfähle, oben 1,2 über Wasser
    for k in range(3):
        t = math.tau * k / 3
        x, z = math.cos(t), math.sin(t)
        p.rod((x * 0.42, -2.2, z * 0.42), (x * 0.17, 1.10 + 0.06 * k, z * 0.17), 0.155, "bark", seg=10, r=0.0)
        p.cyl((x * 0.168, 1.125 + 0.06 * k, z * 0.168), 0.162, 0.05, "white", seg=10, r=0.010)
    for y in (0.62, 0.70, 0.78):
        p.torus((0, y, 0), 0.375, 0.022, "ind_rope", axis="y", seg=14, sides=5)
    p.build()


# --- Schilder ----------------------------------------------------------------------------------------

def signs():
    """Leere Tafeln; die Texte setzt das Spiel als Schrift davor (Mitte der Fläche steht als „text“ am Modell)."""
    p = Model("sign_board")                                                    # Bauschild 3,0 × 2,0 auf zwei Holzpfosten
    for x in (-1.15, 1.15):
        p.box((x, 1.42, 0.075), (0.11, 2.84, 0.09), "wood", 0.0)
        p.tube([(x, 1.35, 0.12), (x, 0.0, 0.85)], 0.040, "wood", seg=4)
        for y in (1.10, 2.45):
            p.cyl((x, y, -0.032), 0.020, 0.014, "steel", "z", seg=6, r=0.0)
    p.box((0, 1.78, 0.0), (3.00, 2.00, 0.050), "white", 0.0)
    p.box((0, 2.645, -0.012), (3.00, 0.270, 0.050), "tint", 0.0)
    p.box((0, 0.830, -0.012), (3.00, 0.100, 0.050), "tint", 0.0)
    ob = p.build()
    ob["text"] = [0.0, 1.70, -0.028]
    ob["title"] = [0.0, 2.645, -0.040]

    p = Model("placard")                                                       # Protestschild 0,75 × 0,5 auf Latte
    p.box((0, 0.62, 0.012), (0.045, 1.24, 0.024), "wood", 0.0)
    p.box((0, 1.10, -0.006), (0.78, 0.52, 0.012), "tint", 0.0)
    for y in (0.95, 1.25):
        p.cyl((0, y, -0.013), 0.010, 0.006, "steel", "z", seg=6, r=0.0)
    ob = p.build()
    ob["text"] = [0.0, 1.10, -0.0135]

    p = Model("wall_sign")                                                     # Blechschild 0,9 × 0,6 am Pfosten
    p.rod((0, 0.0, 0.030), (0, 2.05, 0.030), 0.028, "ind_zinc", seg=8, r=0.0)
    p.box((0, 1.72, -0.004), (0.92, 0.62, 0.012), "tint", 0.0)
    p.box((0, 1.72, -0.009), (0.86, 0.56, 0.012), "white", 0.0)
    for y in (1.52, 1.92):
        p.box((0, y, 0.018), (0.10, 0.035, 0.050), "ind_zinc", 0.0)
    ob = p.build()
    ob["text"] = [0.0, 1.72, -0.0165]


if __name__ == "__main__":        # build_variants_props.py nutzt nur die Bausteine
    stage = lib.Stage("SWF_IndustryDecor", "industry_decor.glb", "IndustryDecor")
    pallet_stacks()
    drums()
    mesh_box("mesh_box", False)
    mesh_box("mesh_box_scrap", True)
    pipes()
    cable_drum()
    barrier()
    cone()
    fence("site_fence", False)
    fence("site_fence_tarp", True)
    skip()
    toilet()
    trolley()
    gas_rack()
    crate()
    tires()
    quay()
    buoys()
    gull()
    signs()
    tech.shelve()
    result = stage.finish()
    print("INDUSTRY", {k: v for k, v in result.items() if k != "parts"})
