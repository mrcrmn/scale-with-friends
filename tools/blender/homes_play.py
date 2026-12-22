"""Gärten im Wohngebiet, Teil 1: Familie (Spielgeräte) und Grillfans. Siehe build_homes_decor.py."""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from homes_parts import LEAF, bloom, board, curve, deck, pole, puff, ring, sweep, text, wheel
from swf_lib import X, Y, Z
from tech_parts import Model, circle, rect


# --- Familie ----------------------------------------------------------------------------------

def trampoline():
    """Gartentrampolin mit Netz und Leiter. Ø 3,0 × 2,4 hoch."""
    p = Model("trampoline")
    top, r = 0.74, 1.36
    p.turned([(top - 0.055, 0.0), (top - 0.03, 0.7), (top - 0.004, 1.16), (top - 0.012, 1.17), (top - 0.05, 0.0)], "ink", (0, 0, 0), "y", 28)
    p.turned([(top - 0.02, 1.13), (top + 0.022, 1.15), (top + 0.032, 1.30), (top + 0.01, 1.47), (top - 0.035, 1.49), (top - 0.035, 1.40)],
             "tint", (0, 0, 0), "y", 32)
    p.torus((0, top - 0.05, 0), r, 0.03, "steel", "y", 32, 6)
    for k in range(3):                                                         # Füße: drei Bügel
        a = math.tau * (k + 0.25) / 3
        at = [Vector((math.cos(a + s) * q, y, math.sin(a + s) * q)) for s, q, y in
              ((-0.34, r, top - 0.05), (-0.34, r + 0.02, 0.09), (-0.30, r + 0.02, 0.028), (0.30, r + 0.02, 0.028), (0.34, r + 0.02, 0.09), (0.34, r, top - 0.05))]
        p.tube(at, 0.026, "steel", seg=6)
    for k in range(6):                                                         # Netzpfosten mit Schaumstoff
        a = math.tau * (k + 0.5) / 6
        c, s = math.cos(a) * 1.47, math.sin(a) * 1.47
        pole(p, (c, 0.30, s), (c, 0.86, s), 0.022, "steel", 6)
        p.rod((c, 0.84, s), (c, 2.34, s), 0.042, "tint", seg=8, r=0.0)
        puff(p, (c, 2.36, s), 0.055, "home_sun", 1, 1.0)
    p.torus((0, 2.27, 0), 1.45, 0.014, "ink", "y", 32, 4)
    for y0, y1, inner in ((top + 0.03, 2.27, 1.44),):
        p.turned([(y0, inner), (y1, inner), (y1, inner - 0.004), (y0, inner - 0.004)], "home_net", (0, 0, 0), "y", 24)
    for s in (-0.17, 0.17):                                                    # Leiter vorn
        p.tube([(s, 0.0, -1.80), (s, top - 0.10, -1.50), (s, top - 0.02, -1.44)], 0.017, "steel", seg=6)
    for k in range(3):
        y = 0.16 + k * 0.19
        board(p, (0, y, -1.80 + 0.30 * y / 0.64), (0.34, 0.022, 0.075), "home_sun")
    for s in (0, 1):                                                           # ausgezogene Schuhe
        x = 0.52 + s * 0.13
        p.box((x, 0.035, -1.72 + s * 0.05), (0.085, 0.07, 0.19), "home_red", 0.03, rot=(0, 0.25 - s * 0.6, 0), seg=1)
        p.box((x, 0.012, -1.72 + s * 0.05), (0.095, 0.024, 0.20), "white", 0.01, rot=(0, 0.25 - s * 0.6, 0), seg=1)
    p.build()


def slide():
    """Kinderrutsche. 0,75 × 1,75 × 2,7, Auslauf nach vorn."""
    p = Model("slide")
    path = curve([(0, 1.20, 0.62), (0, 1.20, 0.36), (0, 0.98, 0.08), (0, 0.55, -0.42), (0, 0.27, -0.84), (0, 0.20, -1.16), (0, 0.21, -1.32)], 3)
    trough = [(-0.27, 0.13), (-0.235, 0.145), (-0.205, 0.10), (-0.19, 0.022), (-0.15, 0.0), (0.15, 0.0), (0.19, 0.022), (0.205, 0.10), (0.235, 0.145), (0.27, 0.13),
              (0.235, 0.0), (0.17, -0.03), (-0.17, -0.03), (-0.235, 0.0)]
    sweep(p, [(v.y, v.z) for v in path], trough, "tint")
    for s in (-1, 1):
        # Leiterholm, oben zum Handlauf gebogen
        rail = curve([(s * 0.27, 0.0, 1.34), (s * 0.27, 0.62, 1.05), (s * 0.27, 1.18, 0.80), (s * 0.27, 1.66, 0.62), (s * 0.27, 1.76, 0.42), (s * 0.27, 1.62, 0.26), (s * 0.27, 1.27, 0.22)], 3)
        p.tube(rail, 0.024, "home_sun", seg=6)
        p.tube([(s * 0.27, 1.17, 0.40), (s * 0.33, 0.55, 0.22), (s * 0.36, 0.0, 0.06)], 0.022, "home_sun", seg=6)
        p.tube([(s * 0.21, 0.24, -1.00), (s * 0.24, 0.0, -1.02)], 0.020, "home_sun", seg=6)
        puff(p, (s * 0.36, 0.02, 0.06), 0.04, "ink", 1, 0.6)
        puff(p, (s * 0.27, 0.02, 1.34), 0.04, "ink", 1, 0.6)
    for k in range(5):
        y = 0.20 + k * 0.235
        z = 1.34 - 0.47 * y if y < 0.62 else 1.05 - 0.446 * (y - 0.62)
        board(p, (0, y, z), (0.56, 0.032, 0.12), "tint_light", 0.012)
    pole(p, (-0.345, 0.32, 0.145), (0.345, 0.32, 0.145), 0.016, "home_sun", 6)
    p.build()


def paddling_pool():
    """Planschbecken mit Gummiente. Ø 1,9."""
    p = Model("paddling_pool")
    p.torus((0, 0.115, 0), 0.80, 0.125, "tint", "y", 28, 9)
    p.torus((0, 0.315, 0), 0.80, 0.110, "white", "y", 28, 9)
    p.turned([(0.02, 0.0), (0.02, 0.80), (0.0, 0.80), (0.0, 0.0)], "home_blue", (0, 0, 0), "y", 24)
    p.turned([(0.302, 0.0), (0.302, 0.72), (0.20, 0.74), (0.20, 0.0)], "home_water", (0, 0, 0), "y", 28)
    for k in range(5):                                                         # Punkte auf dem weißen Wulst
        a = math.tau * (k + 0.3) / 5
        o = Vector((math.cos(a), 0, math.sin(a)))
        for d, m in ((0.0, "home_red"),):
            puff(p, o * 0.875 + Vector((0, 0.355, 0)), 0.045, m, 1, 1.0)
    for r, a0 in ((0.30, 0.4), (0.44, 0.7)):                                    # Wellenringe um die Ente
        pts = [(0.18 + math.cos(a0 + k * 0.30) * r, 0.306, 0.08 + math.sin(a0 + k * 0.30) * r) for k in range(9)]
        p.tube(pts, 0.008, "white", seg=4)
    duck(p, (0.18, 0.31, 0.08), 0.6)
    # Eimer daneben
    p.turned([(0.0, 0.0), (0.0, 0.075), (0.19, 0.105), (0.20, 0.115), (0.185, 0.115), (0.18, 0.09), (0.12, 0.0)], "home_red", (1.10, 0, -0.42), "y", 14)
    p.tube([(1.0, 0.19, -0.42), (1.02, 0.27, -0.50), (1.10, 0.30, -0.53), (1.18, 0.27, -0.50), (1.20, 0.19, -0.42)], 0.007, "white", seg=4)
    p.build()


def duck(p, c, yaw, s=1.0):
    """Gummiente, schwimmt auf der Höhe c."""
    with p.placed(Matrix.Translation(Vector(c)) @ Matrix.Rotation(yaw, 4, "Y") @ Matrix.Scale(s, 4)) as q:
        q.loft([[(math.cos(a) * w, y + math.sin(a) * h, z) for a in (math.tau * k / 10 for k in range(10))] for z, w, y, h in
                ((-0.125, 0.02, 0.045, 0.02), (-0.105, 0.07, 0.045, 0.045), (-0.04, 0.095, 0.045, 0.055), (0.04, 0.09, 0.05, 0.055), (0.10, 0.055, 0.075, 0.04), (0.14, 0.012, 0.11, 0.012))], "tape")
        puff(q, (0, 0.145, -0.055), 0.068, "tape", 2, 0.95)
        q.box((0, 0.135, -0.13), (0.062, 0.022, 0.05), "blink", 0.01, seg=1)
        for e in (-1, 1):
            puff(q, (e * 0.036, 0.165, -0.107), 0.012, "ink", 1, 1.0)


def tricycle():
    """Dreirad. 0,5 × 0,65 × 0,8, Lenker vorn."""
    p = Model("tricycle")
    wheel(p, (0, 0.17, -0.27), 0.17, 0.05, "home_sun", hub="white", seg=18)
    for s in (-1, 1):
        wheel(p, (s * 0.20, 0.11, 0.25), 0.11, 0.045, "home_sun", hub="white", seg=14)
        pole(p, (s * 0.035, 0.17, -0.27), (s * 0.035, 0.38, -0.21), 0.013, "tint", 6)
        p.tube([(0, 0.55, -0.165), (s * 0.10, 0.575, -0.15), (s * 0.20, 0.555, -0.10)], 0.012, "steel", seg=6)
        p.rod((s * 0.155, 0.565, -0.125), (s * 0.235, 0.548, -0.08), 0.019, "ink", seg=8, r=0.004)
        for k in range(3):                                                     # Bänder am Lenker
            p.tube([(s * 0.235, 0.548, -0.08), (s * (0.262 + k * 0.012), 0.505 - k * 0.01, -0.07 + k * 0.02), (s * (0.258 + k * 0.016), 0.44 + k * 0.02, -0.06 + k * 0.035)],
                   0.0045, ("home_red", "white", "home_blue")[k], seg=3)
        side = -0.05 * s
        pole(p, (s * 0.03, 0.17, -0.27), (s * 0.085, 0.17 + side, -0.27), 0.008, "steel", 5)
        board(p, (s * 0.115, 0.17 + side, -0.27), (0.065, 0.02, 0.05), "ink", 0.005)
    p.rod((0, 0.37, -0.215), (0, 0.565, -0.16), 0.017, "tint", seg=8, r=0.0)
    p.tube(curve([(0, 0.42, -0.20), (0, 0.33, -0.03), (0, 0.20, 0.12), (0, 0.13, 0.25)], 3), 0.021, "tint", seg=7)
    pole(p, (-0.19, 0.11, 0.25), (0.19, 0.11, 0.25), 0.013, "steel", 6)
    board(p, (0, 0.142, 0.30), (0.25, 0.02, 0.13), "tint_light", 0.008)           # Trittbrett
    pole(p, (0, 0.24, 0.09), (0, 0.325, 0.10), 0.014, "steel", 6)
    p.box((0, 0.345, 0.115), (0.165, 0.05, 0.20), "ink", 0.022, seg=2)
    p.box((0, 0.425, 0.205), (0.15, 0.15, 0.03), "ink", 0.014, rot=(0.18, 0, 0), seg=1)
    p.build()


def hoop():
    """Basketballkorb auf fahrbarem Fuß. 1,1 × 3,05 × 1,3; Korb nach vorn."""
    p = Model("hoop")
    p.box((0, 0.10, 0.36), (0.78, 0.20, 0.50), "ink", 0.06, seg=2)
    p.box((0, 0.21, 0.36), (0.42, 0.05, 0.28), "dark", 0.02, seg=1)
    for s in (-1, 1):
        p.cyl((s * 0.36, 0.05, 0.10), 0.05, 0.04, "tire", "x", seg=10, r=0.0)
        pole(p, (s * 0.28, 0.18, 0.52), (0, 0.95, 0.30), 0.016, "steel", 6)
    p.rod((0, 0.18, 0.28), (0, 2.45, 0.28), 0.045, "ink", seg=10, r=0.0)
    p.torus((0, 1.35, 0.28), 0.047, 0.014, "steel", "y", 10, 4)
    for y in (2.35, 2.75):                                                     # Ausleger
        for s in (-1, 1):
            pole(p, (s * 0.05, y - 0.12, 0.28), (s * 0.14, y, -0.10), 0.014, "steel", 5)
    p.box((0, 2.66, -0.115), (1.08, 0.74, 0.035), "white", 0.014, seg=1)
    with p.on("-z", (0, 2.66, -0.1330)) as q:
        for x, y, w, h, t, m in ((0, 0, 1.04, 0.70, 0.030, "home_red"), (0, -0.075, 0.46, 0.34, 0.032, "home_red")):
            q.quads([(x, y + h / 2 - t / 2, w, t), (x, y - h / 2 + t / 2, w, t), (x - w / 2 + t / 2, y, t, h - 2 * t), (x + w / 2 - t / 2, y, t, h - 2 * t)], m, 0.0015)
    c = Vector((0, 2.42, -0.40))
    p.torus(c, 0.225, 0.013, "blink", "y", 20, 6)
    p.box((0, 2.415, -0.155), (0.13, 0.07, 0.07), "blink", 0.008, seg=1)
    n = 10                                                                     # Netz als Zickzack aus Schnüren
    for row in range(3):
        r0, r1 = 0.215 - row * 0.030, 0.185 - row * 0.022
        for k in range(n):
            for d in (-0.5, 0.5):
                a, b = math.tau * (k + row * 0.5) / n, math.tau * (k + row * 0.5 + d) / n
                pole(p, c + Vector((math.cos(a) * r0, -row * 0.125, math.sin(a) * r0)), c + Vector((math.cos(b) * r1, -(row + 1) * 0.125, math.sin(b) * r1)), 0.0055, "white", 3)
    p.build()


def ball():
    """Ball mit Nähten, Ø 0,24."""
    p = Model("ball")
    c = (0, 0.12, 0)
    puff(p, c, 0.12, "tint", 3, 1.0)
    for axis in ("x", "y", "z"):
        p.torus(c, 0.1185, 0.0035, "ink", axis, 24, 3)
    p.build()


def sandbox():
    """Sandkasten: Burg mit Zinnen, die verdächtig nach Serverrack aussieht. 1,7 × 1,5."""
    p = Model("sandbox")
    for s in (-1, 1):
        board(p, (0, 0.11, s * 0.72), (1.70, 0.22, 0.06), "wood", 0.012)
        board(p, (s * 0.82, 0.11, 0), (0.06, 0.22, 1.40), "wood", 0.012)
        for t in (-1, 1):
            deck(p, [(s * 0.86, t * 0.76), (s * 0.44, t * 0.76), (s * 0.86, t * 0.34)], 0.215, 0.245, "home_timber", 0.02, 2, 0.006)
    # Sand mit weichen Hügeln
    n = 8
    rows = []
    for i in range(n + 1):
        rows.append([Vector((-0.80 + 1.60 * k / n, 0.12 + 0.028 * math.sin(k * 1.3 + i * 0.8) + 0.03 * math.cos(i * 1.1 - k * 0.4), -0.70 + 1.40 * i / n)) for k in range(n + 1)])
    bm = bmesh.new()
    vs = [[bm.verts.new(v) for v in row] for row in rows]
    for a, b in zip(vs, vs[1:]):
        for k in range(n):
            bm.faces.new((a[k], b[k], b[k + 1], a[k + 1]))
    p.merge(bm, "home_sand")
    # Burg: Rack mit Einschüben zwischen zwei Türmen
    p.box((-0.20, 0.33, 0.22), (0.30, 0.46, 0.22), "home_sand", 0.02, seg=1)
    for k in range(5):
        p.box((-0.20, 0.20 + k * 0.075, 0.108), (0.24, 0.045, 0.02), "home_sand", 0.008, seg=1)
        puff(p, (-0.115, 0.20 + k * 0.075, 0.096), 0.009, ("home_red", "home_blue", "home_sun")[k % 3], 1, 1.0)      # Perlen als Leuchten
    for x in (-0.46, 0.06):
        p.turned([(0.08, 0.0), (0.08, 0.13), (0.44, 0.095), (0.44, 0.0)], "home_sand", (x, 0, 0.22), "y", 12)
        for k in range(5):
            a = math.tau * k / 5
            p.box((x + math.cos(a) * 0.075, 0.46, 0.22 + math.sin(a) * 0.075), (0.045, 0.05, 0.045), "home_sand", 0.008, rot=(0, -a, 0), seg=1)
    pole(p, (0.06, 0.44, 0.22), (0.06, 0.68, 0.22), 0.006, "wood", 5)
    p.plate([(0.064, 0.68), (0.19, 0.64), (0.064, 0.60)], "home_red", 0.216, 0.224)
    # Eimer und Schaufel
    p.turned([(0.0, 0.0), (0.0, 0.065), (0.16, 0.095), (0.17, 0.105), (0.155, 0.105), (0.15, 0.08), (0.10, 0.0)], "tint", (0.46, 0.13, -0.26), "y", 14)
    p.tube([(0.37, 0.28, -0.26), (0.40, 0.37, -0.28), (0.46, 0.39, -0.29), (0.52, 0.37, -0.28), (0.55, 0.28, -0.26)], 0.006, "white", seg=4)
    pole(p, (0.18, 0.15, -0.38), (-0.06, 0.20, -0.50), 0.010, "home_red", 6)
    p.box((0.235, 0.145, -0.352), (0.13, 0.014, 0.085), "home_red", 0.006, rot=(0, 0.46, 0), seg=1)
    p.build()


def chalk():
    """Kreidebilder für die Einfahrt: Hüpfkästchen in Binärzählung, Sonne, Blob. 2,2 × 4,4 flach."""
    p = Model("chalk")
    LAYER = {"white": 0.0, "home_pink": 0.0016, "home_sky": 0.0032, "home_sun": 0.0048}   # gekreuzte Striche liegen nicht in einer Ebene
    with p.on("+y", (0, 0.004, 0)) as q:
        def box(x, y, w, h, m="white", t=0.035):
            q.quads([(x, y + h / 2, w + t, t), (x, y - h / 2, w + t, t), (x - w / 2, y, t, h - t), (x + w / 2, y, t, h - t)], m, LAYER[m])

        def bits(x, y, code, m, s=0.26):
            for i, ch in enumerate(code):
                cx = x + (i - (len(code) - 1) / 2) * s * 0.72
                if ch == "1":
                    q.quads([(cx, y, 0.04, s)], m, LAYER[m] + 0.0008)
                else:
                    q.quads([(cx, y + s / 2, s * 0.5, 0.036), (cx, y - s / 2, s * 0.5, 0.036), (cx - s * 0.25, y, 0.036, s), (cx + s * 0.25, y, 0.036, s)], m, LAYER[m] + 0.0008)

        cells = [(0, -1.75, 1, "1"), (0, -1.15, 1, "10"), (-0.31, -0.55, 1, "11"), (0.31, -0.55, 1, "100"), (0, 0.05, 1, "101"), (-0.31, 0.65, 1, "110"), (0.31, 0.65, 1, "111")]
        for i, (x, y, _, code) in enumerate(cells):
            box(x, y, 0.60, 0.58, ("white", "home_pink", "home_sky")[i % 3])
            bits(x, y, code, ("home_sun", "white", "white")[i % 3], 0.22)
        arc = [(math.cos(math.pi * k / 12) * 0.62, 0.96 + math.sin(math.pi * k / 12) * 0.62) for k in range(13)]
        stroke(q, arc, 0.036, "white")
        stroke(q, [(-0.62, 0.96), (0.62, 0.96)], 0.036, "white")
        text(q, "AGI", 0.34, "home_sun", 0, 0.03, (0, 1.20), 0.0)
        # Sonne und Blob am Rand
        stroke(q, ring(-0.86, 1.72, 0.20, 14) + [(-0.66, 1.72)], 0.035, "home_sun")
        for k in range(8):
            a = math.tau * k / 8
            stroke(q, [(-0.86 + math.cos(a) * 0.27, 1.72 + math.sin(a) * 0.27), (-0.86 + math.cos(a) * 0.38, 1.72 + math.sin(a) * 0.38)], 0.03, "home_sun")
        stroke(q, ring(0.86, -1.55, 0.24, 14, ry=0.29) + [(1.10, -1.55)], 0.035, "home_pink")
        for s in (-1, 1):
            q.ink(circle(0.86 + s * 0.08, -1.50, 0.03, 8), "white", 0)
        stroke(q, [(0.77, -1.64), (0.82, -1.68), (0.90, -1.68), (0.95, -1.64)], 0.026, "white")
    p.build()


def stroke(q, pts, w, mat):
    """Kreidestrich entlang einer Linie."""
    bm = bmesh.new()
    v = [Vector((*a, 0.0)) for a in pts]
    closed = (v[0] - v[-1]).length < 1e-4
    rows = []
    for i, c in enumerate(v):
        a = v[i - 1] if i else (v[-2] if closed else v[0])
        b = v[i + 1] if i + 1 < len(v) else (v[1] if closed else v[-1])
        d = (b - a).normalized()
        n = Vector((-d.y, d.x, 0)) * w / 2
        rows.append((bm.verts.new(c + n), bm.verts.new(c - n)))
    for (a, b), (c, d) in zip(rows, rows[1:]):
        f = bm.faces.new((a, b, d, c))
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
    q.merge(bm, mat)


# --- Grillfans --------------------------------------------------------------------------------

def grill():
    """Kugelgrill in Betrieb: Deckel hängt seitlich, Würstchen und Steaks auf dem Rost. 0,95 × 1,0 × 0,7."""
    p = Model("grill")
    c = (0, 0.70, 0)
    p.turned([(-0.21, 0.0), (-0.205, 0.10), (-0.15, 0.22), (-0.06, 0.285), (0.02, 0.30), (0.035, 0.312), (0.05, 0.30), (0.02, 0.285), (-0.05, 0.265), (-0.10, 0.0)], "tint", c, "y", 24)
    p.turned([(-0.045, 0.0), (-0.04, 0.262), (-0.055, 0.262), (-0.06, 0.0)], "rear", c, "y", 18)                      # Glut
    p.torus((0, 0.733, 0), 0.272, 0.007, "steel", "y", 22, 4)
    for k in range(9):
        x = -0.22 + k * 0.055
        h = math.sqrt(0.27 ** 2 - x * x)
        pole(p, (x, 0.735, -h), (x, 0.735, h), 0.004, "steel", 4)
    for x, z, a in ((-0.12, -0.08, 0.2), (-0.06, -0.09, 0.1), (0.0, -0.07, 0.15)):                                    # Würstchen
        d = Vector((math.sin(a), 0, math.cos(a))) * 0.075
        m = Vector((x, 0.757, z))
        p.tube([m - d, m + Vector((0.008, 0.004, 0)), m + d], 0.018, "home_sausage", seg=7)
        for e in (-1, 1):
            puff(p, m + d * e, 0.018, "home_sausage", 1, 1.0)
    p.box((0.13, 0.755, -0.05), (0.13, 0.03, 0.10), "home_steak", 0.014, rot=(0, 0.4, 0), seg=1)
    p.box((0.05, 0.755, 0.13), (0.14, 0.03, 0.10), "home_steak", 0.014, rot=(0, -0.3, 0), seg=1)
    p.box((-0.10, 0.752, 0.13), (0.10, 0.022, 0.10), "home_sun", 0.008, rot=(0, 0.6, 0), seg=1)                        # Käse
    for k in range(3):                                                         # Beine, zwei mit Rädern
        a = math.tau * k / 3 + math.pi / 2
        foot = Vector((math.cos(a) * 0.31, 0.02, math.sin(a) * 0.31))
        p.rod((math.cos(a) * 0.17, 0.57, math.sin(a) * 0.17), foot, 0.014, "steel", seg=6, r=0.0)
        if k:
            p.cyl(foot + Vector((0.0, 0.06, 0.03)), 0.075, 0.03, "tire", "x", seg=14, r=0.006)
            p.cyl(foot + Vector((0.0, 0.06, 0.03)), 0.035, 0.036, "white", "x", seg=10, r=0.0)
    p.turned([(0.26, 0.0), (0.27, 0.15), (0.285, 0.16), (0.265, 0.17), (0.25, 0.0)], "steel", (0, 0, 0), "y", 16)        # Ascheschale
    # Deckel hängt links an der Schale
    with p.placed(Matrix.Translation((0.40, 0.62, 0.02)) @ Matrix.Rotation(math.radians(-82), 4, "Z")) as q:
        q.turned([(0.17, 0.0), (0.165, 0.09), (0.12, 0.21), (0.03, 0.29), (0.0, 0.305), (-0.012, 0.30), (0.02, 0.28), (0.10, 0.20), (0.145, 0.0)], "tint", (0, 0, 0), "y", 22)
        q.tube([(-0.07, 0.165, 0), (-0.06, 0.225, 0), (0.06, 0.225, 0), (0.07, 0.165, 0)], 0.013, "home_timber", seg=6)
        q.cyl((0.13, 0.135, 0.10), 0.03, 0.02, "steel", "y", seg=10, r=0.0)
    # Ablage rechts mit Flaschen und Zange
    board(p, (-0.46, 0.735, 0), (0.30, 0.025, 0.36), "wood", 0.01)
    for s in (-1, 1):
        pole(p, (-0.29, 0.70, s * 0.10), (-0.58, 0.72, s * 0.14), 0.009, "steel", 5)
    for x, z, m in ((-0.52, 0.10, "home_red"), (-0.43, 0.12, "home_sun")):
        p.turned([(0.0, 0.0), (0.0, 0.030), (0.10, 0.030), (0.125, 0.014), (0.155, 0.006), (0.155, 0.0)], m, (x, 0.748, z), "y", 10)
    for s in (-1, 1):
        p.tube([(-0.42, 0.757, -0.15), (-0.47 + s * 0.012, 0.757, -0.04), (-0.52 + s * 0.022, 0.757, 0.03)], 0.006, "steel", seg=4)
    p.build()


def deck_chair():
    """Liegestuhl mit gestreiftem Tuch. 0,62 × 0,9 × 1,15, Blick nach vorn."""
    p = Model("deck_chair")
    # Tuch durchhängend in Bahnen
    a, b = Vector((0, 0.30, -0.44)), Vector((0, 0.88, 0.47))
    pts = []
    for k in range(9):
        t = k / 8
        c = a.lerp(b, t)
        c += Vector((0, -0.20, 0.03)) * math.sin(math.pi * t) * (1.0 - 0.25 * t)
        pts.append(c)
    stripes = ("tint", "white", "tint", "white", "tint")
    for i, m in enumerate(stripes):
        x0 = -0.235 + i * 0.094
        sweep_strip(p, pts, x0, x0 + 0.094, 0.010, m)
    for s in (-1, 1):
        x = s * 0.275
        board_rod(p, (x, 0.02, 0.36), (x, 0.32, -0.47), 0.030, 0.042, "home_timber")             # Sitzrahmen
        board_rod(p, (x * 0.92, 0.02, -0.30), (x * 0.92, 0.92, 0.50), 0.030, 0.042, "home_timber")   # Lehne
        board_rod(p, (x * 1.04, 0.26, -0.02), (x * 1.04, 0.62, 0.52), 0.022, 0.030, "home_timber")
        p.cyl((x * 0.98, 0.205, -0.135), 0.014, 0.075, "steel", "x", seg=6, r=0.0)
    for y, z, w in ((0.305, -0.45, 0.60), (0.895, 0.48, 0.56), (0.035, 0.34, 0.60), (0.06, -0.27, 0.54)):
        p.cyl((0, y, z), 0.018, w, "home_timber", "x", seg=8, r=0.0)
    p.build()


def sweep_strip(p, pts, x0, x1, t, mat):
    rings = []
    for i, c in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = Vector(X).cross(d).normalized() * t / 2
        rings.append([Vector((x0, *(c + n).yz)), Vector((x1, *(c + n).yz)), Vector((x1, *(c - n).yz)), Vector((x0, *(c - n).yz))])
    p.loft(rings, mat)


def board_rod(p, a, b, w, h, mat):
    """Vierkantholz von a nach b."""
    a, b = Vector(a), Vector(b)
    d = (b - a)
    q = Vector(Z).rotation_difference(d).to_matrix().to_4x4()
    bm = lib.prism(rect(0, 0, w, h), X, Y, Z, -d.length / 2, d.length / 2)
    return p.merge(bm, mat, Matrix.Translation((a + b) / 2) @ q)


def pavilion():
    """Faltpavillon mit Volant. 3,0 × 3,0 × 2,75."""
    p = Model("pavilion")
    w, eave, top = 1.48, 2.08, 2.74
    for sx in (-1, 1):
        for sz in (-1, 1):
            pole(p, (sx * (w - 0.05), 0.0, sz * (w - 0.05)), (sx * (w - 0.05), eave, sz * (w - 0.05)), 0.028, "steel", 6)
            board(p, (sx * (w - 0.05), 0.012, sz * (w - 0.05)), (0.16, 0.024, 0.16), "dark", 0.006)
    # Dach: vier Bahnen, zur Spitze leicht geschwungen; innen dieselbe Fläche etwas tiefer
    steps = [(0.0, eave), (0.35, eave + 0.17), (0.7, eave + 0.38), (0.94, top - 0.06), (1.0, top)]
    n = 6
    for k in range(4):
        turn = Matrix.Rotation(k * math.pi / 2, 4, "Y")
        for under in (False, True):
            bm = bmesh.new()
            rows = []
            for t, y in steps:
                h = w * (1.0 - t)
                sag = 0.05 * math.sin(math.pi * t)
                rows.append([bm.verts.new(turn @ Vector((-h + 2 * h * i / n, y - sag * (1 - (2 * i / n - 1) ** 2) - (0.018 if under else 0.0), -h))) if h > 1e-6 else None for i in range(n + 1)])
            tip = bm.verts.new(turn @ Vector((0, top - (0.018 if under else 0.0), 0)))
            for a, b in zip(rows[:-2], rows[1:-1]):
                for i in range(n):
                    f = (a[i], b[i], b[i + 1], a[i + 1])
                    bm.faces.new(f if under else tuple(reversed(f)))
            last = rows[-2]
            for i in range(n):
                f = (last[i], tip, last[i + 1])
                bm.faces.new(f if under else tuple(reversed(f)))
            p.merge(bm, "tint" if k % 2 == 0 else "white")
        # Volant mit Bögen
        with p.placed(turn) as q:
            hem = [(-w, eave + 0.005), (w, eave + 0.005)]
            arcs = 8
            for i in range(arcs, 0, -1):
                xb, xa = -w + 2 * w * i / arcs, -w + 2 * w * (i - 1) / arcs
                for j in range(4):
                    t = j / 4
                    hem.append((xb + (xa - xb) * t, eave - 0.15 - 0.07 * math.sin(math.pi * t)))
            hem.append((-w, eave - 0.15))
            q.plate(hem, "white" if k % 2 == 0 else "tint", -w - 0.006, -w + 0.006)
    puff(p, (0, top + 0.03, 0), 0.05, "steel", 1, 1.0)
    p.build()


def picnic_table():
    """Biergarnitur mit Bechern und Schüssel. 1,8 × 0,78 × 1,6."""
    p = Model("picnic_table")
    p.box((0, 0.745, 0), (1.80, 0.035, 0.55), "wood", 0.012, seg=1)
    for s in (-1, 1):
        p.box((0, 0.44, s * 0.62), (1.80, 0.035, 0.26), "wood", 0.012, seg=1)
        for z, h, w in ((0, 0.73, 0.42), (s * 0.62, 0.425, 0.18)):
            if z == 0 and s < 0:
                continue
            for e in (-1, 1):
                x = e * 0.68
                p.tube([(x, 0.0, z - w / 2), (x, h - 0.06, z - w / 2), (x, h, z), (x, h - 0.06, z + w / 2), (x, 0.0, z + w / 2)], 0.013, "ink", seg=5)
                pole(p, (x, h * 0.45, z - w / 2), (x, h * 0.45, z + w / 2), 0.010, "ink", 5)
                pole(p, (x, h * 0.45, z), (x - e * 0.30, h - 0.01, z), 0.010, "ink", 5)
    for x, z, m in ((-0.62, -0.14, "tint"), (-0.30, 0.13, "home_red"), (0.36, -0.12, "tint"), (0.70, 0.12, "home_sun")):
        p.turned([(0.0, 0.0), (0.0, 0.030), (0.105, 0.040), (0.108, 0.036), (0.085, 0.034), (0.085, 0.0)], m, (x, 0.763, z), "y", 12)
    p.turned([(0.0, 0.0), (0.0, 0.07), (0.05, 0.15), (0.085, 0.165), (0.085, 0.152), (0.055, 0.135), (0.05, 0.0)], "white", (0.02, 0.763, 0.0), "y", 18)
    for k in range(7):                                                         # Salat
        a = k * 2.4
        puff(p, (0.02 + math.cos(a) * 0.07 * (k > 0), 0.835, math.sin(a) * 0.07 * (k > 0)), 0.045, LEAF if k % 3 else "home_red", 1, 0.8)
    p.build()


def cooler():
    """Kühlbox mit offenem Deckel, Eis und Flaschen. 0,62 × 0,55 × 0,45."""
    p = Model("cooler")
    body = lib.to_object(Model("tmp").box((0, 0.18, 0), (0.60, 0.36, 0.38), "tint", 0.035).bm, None)
    lib.cut(body, tech.block((0.50, 0.30, 0.28), "white", (0, 0.28, 0), 0.02), "DIFFERENCE")
    p.skin([body])
    for z in (-0.165, 0.165):
        p.box((0, 0.355, z), (0.58, 0.022, 0.05), "white", 0.008, seg=1)
    for x in (-0.275, 0.275):
        p.box((x, 0.355, 0), (0.05, 0.022, 0.30), "white", 0.008, seg=1)
        p.tube([(x * 1.09, 0.27, -0.10), (x * 1.20, 0.255, -0.08), (x * 1.20, 0.255, 0.08), (x * 1.09, 0.27, 0.10)], 0.012, "white", seg=5)
    p.box((0, 0.51, 0.255), (0.60, 0.05, 0.36), "white", 0.018, rot=(1.95 - math.pi, 0, 0), seg=1)
    rnd = random.Random(4)
    for k in range(12):                                                        # Eiswürfel
        p.box((rnd.uniform(-0.20, 0.20), 0.285 + rnd.uniform(0, 0.02), rnd.uniform(-0.10, 0.10)), (0.055, 0.055, 0.055), "home_sky", 0.012,
              rot=(rnd.uniform(0, 3), rnd.uniform(0, 3), 0), seg=1)
    for x, z, m, t in ((-0.14, 0.02, "home_leaf_dark", 0.12), (0.0, -0.05, "home_red", -0.08), (0.13, 0.04, "home_leaf_dark", 0.2)):
        with p.placed(Matrix.Translation((x, 0.22, z)) @ Matrix.Rotation(t, 4, "Z")) as q:
            q.turned([(0.0, 0.0), (0.0, 0.032), (0.13, 0.032), (0.17, 0.014), (0.225, 0.012), (0.225, 0.0)], m, (0, 0, 0), "y", 10)
            q.cyl((0, 0.23, 0), 0.015, 0.016, "home_sun", "y", seg=8, r=0.0)
    with p.on("-z", (0, 0.17, -0.1905)) as q:                                   # Schneeflocke
        tech.icon_snow(q, 0, 0, 0.16)
    p.build()


def string_lights():
    """Lichterkette zwischen zwei Holzpfosten. 4,6 m breit, 2,45 hoch; Lampen leuchten."""
    p = Model("string_lights")
    w = 2.25
    for s in (-1, 1):
        board_rod(p, (s * w, 0.0, 0), (s * w * 1.015, 2.42, 0), 0.075, 0.075, "home_timber")
        p.turned([(0.0, 0.0), (0.0, 0.17), (0.20, 0.20), (0.23, 0.20), (0.23, 0.0)], "tint", (s * w, 0, 0), "y", 14)      # Kübel mit Beton
        p.cyl((s * w, 0.235, 0), 0.18, 0.01, "concrete", "y", seg=14, r=0.0)
        p.cyl((s * w * 1.012, 2.33, -0.045), 0.012, 0.05, "steel", "z", seg=6, r=0.0)

    def line(t):
        x = -w * 1.01 + 2.02 * w * t
        return Vector((x, 2.33 - 1.72 * t * (1 - t) * 1.0, -0.055))
    p.tube([line(k / 16) for k in range(17)], 0.007, "ink", seg=4)
    for k in range(10):
        c = line((k + 0.5) / 10)
        p.rod(c + Vector((0, 0.004, 0)), c - Vector((0, 0.055, 0)), 0.014, "ink", seg=6, r=0.0)
        puff(p, c - Vector((0, 0.088, 0)), 0.043, "home_bulb", 2, 1.12)
    p.build()


FAMILY = [trampoline, slide, paddling_pool, tricycle, hoop, ball, sandbox, chalk]
GRILL = [grill, deck_chair, pavilion, picnic_table, cooler, string_lights]
