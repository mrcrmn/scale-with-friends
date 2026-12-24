"""Boote, die von selbst fahren, vor Anker liegen oder festgemacht sind: Ausflugsboot, Segelboot, Angelkahn,
Mahagoni-Flitzer, Ruderboot der Berater, Schlepper mit Schute, Stehbrett und Hausboot. Dazu Bojen.

Je Boot ein Teil mit allem Festen, bewegliche Teile daneben (Großbaum mit Segel, Riemen, Flagge) und eine einfache
Fassung „<Name>Far“ für die Ferne. Ursprung auf der Wasserlinie, Bug nach −Z. Wer an Bord sitzt, steht in
world/boats/fleet_plan.gd.

    blender -b --factory-startup -P tools/blender/build_boat_fleet.py -- --preview <ordner>
"""

import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from boat_parts import *  # noqa: E402,F403
from boat_parts import Model, bow, circle, lib, limb, move, rect, spline, tech  # noqa: E402

stage = lib.Stage("SWF_Fleet", "boats/fleet.glb", "Fleet")


def ball(p, at, r, mat, squash=(1, 1, 1)):
    p.merge(lib.ball(r), mat, Matrix.Translation(Vector(at)) @ Matrix.Diagonal(Vector((*squash, 1.0))))


def awning(p, z0, z1, w, y, n, a="boat_stripe", b="boat_hull", sag=0.05, arch=0.22, drop=0.13):
    """Sonnendach aus gestreiften Bahnen mit Volant."""
    step = (z1 - z0) / n
    for k in range(n):
        za, zb = z0 + step * k, z0 + step * (k + 1)
        mat = a if k % 2 else b
        rows = []
        for z in (za, zb):
            rows.append([(-w + 2 * w * i / 10, y + 0.003 * (k % 2) + arch * (1 - (2 * i / 10 - 1) ** 2), z) for i in range(11)])
        for up in (0, 1):
            strip(p, [[(x, yy - 0.012 * up, z) for x, yy, z in r] for r in (rows if not up else rows[::-1])], mat)
        for sx in (-1, 1):
            p.box((sx * w, y - drop * 0.5, (za + zb) / 2), (0.012, drop, step * 0.92), mat, 0.004, seg=1)
    return p


# --- Ausflugsboot „Latency Tours“ -------------------------------------------------------------------

def tour():
    st = [(5.2, 1.36, 1.24, -0.30, -0.12, 0.92), (3.2, 1.52, 1.38, -0.46, -0.12, 0.90), (0.0, 1.58, 1.40, -0.50, -0.10, 0.94), (-2.6, 1.42, 1.12, -0.42, 0.0, 1.06),
          (-4.4, 0.92, 0.58, -0.18, 0.24, 1.26), (-5.4, 0.38, 0.20, 0.24, 0.58, 1.42), (-5.8, 0.06, 0.04, 0.60, 0.86, 1.50)]
    FL = 0.42
    p = Model("Tour")
    rows = hull(p, st, "boat_hull", "boat_stripe", "boat_anti", 0.16, 0.06, FL, 0.07, "boat_liner", "boat_teak", "boat_teak_dark", 0.045, -3.4, 30)
    for sx in (-1, 1):
        p.tube([(sx * (side_x(r, 0.52) + 0.012), 0.52, r[0]) for r in rows if r[0] > -5.2], 0.030, "boat_stripe", 6)
        for z in (4.4, 3.0, -0.6, -2.1):                                      # dazwischen steht der Name
            r = min(rows, key=lambda q: abs(q[0] - z))
            fender(p, (sx * (r[1] + 0.05), r[5] - 0.02, z), 0.44, 0.085)
    for k, z in enumerate((3.2, 2.1, 1.0, -0.1)):                              # Bänke, je zwei mit Gang
        for sx in (-1, 1):
            p.box((sx * 0.86, FL + 0.40, z), (0.98, 0.06, 0.42), "boat_teak", 0.014)
            p.box((sx * 0.86, FL + 0.68, z + 0.215), (0.98, 0.30, 0.045), "boat_teak", 0.014, rot=(-0.10, 0, 0))
            p.box((sx * 0.86, FL + 0.445, z - 0.01), (0.90, 0.035, 0.36), "boat_vinyl_b", 0.014)
            for x in (0.45, 1.27):
                p.box((sx * x, FL + 0.19, z), (0.05, 0.38, 0.34), "boat_stripe", 0.010, seg=1)
    # Steuerstand vorn mit Rad, Pult des Reiseleiters mit Mikrofon und Serverrack als Deko
    p.box((0.62, FL + 0.50, -1.92), (0.94, 1.00, 0.42), "boat_stripe", 0.03)
    p.box((0.62, FL + 1.02, -1.92), (1.00, 0.04, 0.50), "boat_teak", 0.012)
    p.torus((0.62, FL + 0.90, -1.64), 0.20, 0.016, "boat_teak_dark", "z", 24, 7)
    for k in range(4):
        a = math.pi / 4 + math.pi / 2 * k
        p.rod((0.62, FL + 0.90, -1.64), (0.62 + math.cos(a) * 0.24, FL + 0.90 + math.sin(a) * 0.24, -1.64), 0.010, "boat_brass", 6, 0.0)
    p.cyl((0.62, FL + 0.90, -1.70), 0.02, 0.12, "steel", "z", seg=8)
    p.box((0.62, FL + 0.38, -1.62), (0.5, 0.05, 0.02), "boat_brass", 0.004, seg=1)
    p.rod((-0.55, FL, -1.62), (-0.55, FL + 1.12, -1.62), 0.014, "ink", 8, 0.0)
    p.rod((-0.55, FL + 1.12, -1.62), (-0.55, FL + 1.18, -1.50), 0.010, "ink", 8, 0.0)
    ball(p, (-0.55, FL + 1.195, -1.47), 0.036, "ink")
    p.box((-0.95, FL + 0.48, -2.02), (0.52, 0.96, 0.50), "frame", 0.02)          # „Relic of the on-prem era“
    for k in range(6):
        p.box((-0.95, FL + 0.16 + 0.135 * k, -1.765), (0.44, 0.105, 0.015), "enclosure" if k % 2 else "bezel", 0.006, seg=1)
        p.box((-0.80, FL + 0.16 + 0.135 * k, -1.756), (0.018, 0.018, 0.008), "led" if k != 3 else "rear", 0.0, seg=1)
    # Dachgestell, Dach, Lautsprecher, Lichterkette
    top = FL + 2.12
    for sx in (-1, 1):
        for z in (4.6, 2.6, 0.6, -1.4, -2.9):
            r = min(rows, key=lambda q: abs(q[0] - z))
            p.rod((sx * (r[1] - 0.10), r[5] - 0.05, z), (sx * 1.38, top, z), 0.022, "boat_stripe", 8, 0.0)
        p.tube([(sx * 1.38, top, 4.7), (sx * 1.38, top, -3.0)], 0.020, "boat_stripe", 8)
        p.turned([(-0.12, 0.09), (-0.10, 0.07), (0.0, 0.03), (0.05, 0.03), (0.055, 0.0)], "boat_stripe", (sx * 1.12, top - 0.08, -2.7), "z", 12)
    awning(p, -3.05, 4.75, 1.44, top + 0.01, 12)
    for k in range(13):
        t = k / 12.0
        for sx in (-1, 1):
            z = -2.9 + 7.5 * t
            y = top - 0.17 - 0.07 * abs(math.sin(t * math.pi * 6))
            ball(p, (sx * 1.40, y, z), 0.030, "boat_lamp", (1, 1.2, 1))
    # Bugspriet mit Ankerlicht, Poller, Flaggstock hinten, Radkasten-Schild
    p.cyl((0, 1.36, -4.2), 0.05, 0.22, "boat_brass", seg=12)
    coil(p, (0.35, 1.27, -4.0), 0.15, 4)
    p.torus((0, 1.52, -5.80), 0.05, 0.012, "boat_brass", "x", 14, 6)
    p.rod((0, 0.90, 5.10), (0, 2.05, 5.42), 0.018, "boat_teak", 8, 0.0)
    ball(p, (0, 2.07, 5.425), 0.030, "boat_brass")
    lifebuoy(p, (-1.30, 1.55, 2.05), "x", 0.27)
    lifebuoy(p, (1.30, 1.55, 2.05), "x", 0.27)
    cleat(p, (1.26, 0.97, 4.8), 0, 1.6)
    cleat(p, (-1.26, 0.97, 4.8), 0, 1.6)
    p.build(38)
    lid("TourLid", rows, None, 0.06, 5.14, -3.4)
    f = Model("TourFar")
    hull(f, st, "boat_hull", "boat_stripe", "boat_anti", 0.16, 0.06, FL, 0.07, "boat_liner", "boat_teak", None, 0.045, -3.4, 8)
    for k, z in enumerate((3.2, 2.1, 1.0, -0.1)):
        f.box((0, FL + 0.45, z), (2.6, 0.5, 0.4), "boat_teak", 0.0, seg=1)
    f.box((0.62, FL + 0.50, -1.92), (0.94, 1.00, 0.42), "boat_stripe", 0.0, seg=1)
    awning(f, -3.05, 4.75, 1.44, top + 0.01, 6)
    for sx in (-1, 1):
        for z in (4.6, 0.6, -2.9):
            f.box((sx * 1.38, FL + 1.3, z), (0.05, 1.7, 0.05), "boat_stripe", 0.0, seg=1)
    f.build(45)


# --- Segelboot ---------------------------------------------------------------------------------------

def sail():
    st = [(3.05, 0.72, 0.52, 0.02, 0.10, 0.62), (2.0, 0.98, 0.80, -0.16, 0.02, 0.60), (0.4, 1.10, 0.86, -0.28, -0.02, 0.60), (-1.2, 0.92, 0.62, -0.24, 0.02, 0.66),
          (-2.4, 0.50, 0.26, -0.06, 0.18, 0.76), (-3.05, 0.16, 0.08, 0.20, 0.42, 0.84), (-3.35, 0.02, 0.015, 0.50, 0.62, 0.88)]
    FL = 0.16
    p = Model("Sail")
    rows = hull(p, st, "boat_hull", "boat_stripe", "boat_anti", 0.09, 0.05, FL, 0.055, "boat_liner", "boat_teak", "boat_teak", 0.030, -0.35, 26)
    # Kein Kiel: Das Wasser hielte ihn für seichten Grund und malte ihm einen hellen Rand
    # Kajüte
    cab = [(-0.30, 0.66, 0.58), (-0.36, 0.60, 0.98), (-1.55, 0.44, 0.96), (-2.05, 0.24, 0.74)]
    p.loft([[(-w, 0.60, z), (-w * 0.92, y, z), (0, y + 0.06, z), (w * 0.92, y, z), (w, 0.60, z)] for z, w, y in cab], "boat_stripe")
    for sx in (-1, 1):
        for z in (-0.72, -1.22):
            w = 0.545 if z > -1 else 0.475
            p.cyl((sx * (w + 0.028), 0.80, z), 0.075, 0.03, "boat_brass", "x", seg=16)
            p.cyl((sx * (w + 0.042), 0.80, z), 0.056, 0.012, "boat_glass", "x", seg=16, r=0.0)
        p.box((sx * 0.72, FL + 0.27, 1.15), (0.34, 0.05, 2.5), "boat_teak", 0.012)   # Sitzbänke
        cleat(p, (sx * 0.80, 0.63, 2.55), 0, 1.0)
        cleat(p, (sx * 0.42, 0.79, -2.35), sx * 0.3, 1.0)
    p.box((0, 0.81, -0.325), (0.44, 0.38, 0.03), "boat_teak_dark", 0.01, seg=1)
    p.box((0, 1.035, -0.62), (0.50, 0.03, 0.60), "boat_teak", 0.008, seg=1)
    # Mast mit Salingen und Wanten, Pinne, Ruder
    p.rod((0, 0.63, -0.95), (0, 7.4, -0.95), 0.042, "boat_alu", 12, 0.0)
    p.rod((-0.5, 4.4, -0.93), (0.5, 4.4, -0.93), 0.014, "boat_alu", 8, 0.0)
    for sx in (-1, 1):
        p.rod((sx * 0.98, 0.64, -0.85), (sx * 0.5, 4.4, -0.93), 0.006, "steel", 5, 0.0)
        p.rod((sx * 0.5, 4.4, -0.93), (0, 7.2, -0.95), 0.006, "steel", 5, 0.0)
    p.rod((0, 0.88, -3.25), (0, 7.1, -0.97), 0.006, "steel", 5, 0.0)
    p.rod((0, 0.66, 3.02), (0, 7.3, -0.93), 0.006, "steel", 5, 0.0)
    p.rod((0, 0.64, 3.05), (0, 0.72, 1.95), 0.020, "boat_teak", 8, 0.0)
    p.loft([[(-0.02, y, 3.02), (0.02, y, 3.02), (0.012, y, 3.38), (-0.012, y, 3.38)] for y in (0.62, -0.12)], "boat_teak")
    lifebuoy(p, (0, 0.92, 3.10), "z", 0.21)
    for sx in (-1, 1):                                                         # Heckkorb
        p.tube(spline([(sx * 0.62, 0.62, 2.7), (sx * 0.62, 1.02, 2.75), (sx * 0.45, 1.05, 3.08), (sx * 0.24, 1.05, 3.16)], 3), 0.013, "boat_alu", 7)
    p.tube([(-0.24, 1.05, 3.16), (0.24, 1.05, 3.16)], 0.013, "boat_alu", 7)
    p.build(38)
    lid("SailLid", rows, None, 0.05, 3.0, -0.35)
    # Fock: fester Bauch, wechselt im Spiel die Seite (Spiegelung an x)
    j = Model("Jib", origin=(0, 0.95, -3.10))
    jib = []
    for r in range(9):
        t = r / 8.0
        luff = Vector((0, 1.02, -3.18)).lerp(Vector((0, 6.5, -1.20)), t)
        leech = Vector((0, 1.10, -0.75)).lerp(Vector((0, 6.5, -1.16)), t)
        row = []
        for c in range(7):
            u = c / 6.0
            q = luff.lerp(leech, u)
            q.x += 0.62 * math.sin(math.pi * min(u * 0.9 + 0.08, 1.0)) * (1 - t) ** 0.7 * (0.35 + 0.65 * u)
            row.append(q)
        jib.append(row)
    cloth(j, jib, ["boat_sail"] * 8)
    j.build(80)
    # Großsegel mit Baum: dreht um den Mast
    b = Model("Boom", origin=(0, 1.40, -0.95))
    b.rod((0, 1.40, -0.92), (0, 1.36, 2.35), 0.030, "boat_alu", 10, 0.0)
    main = []
    for r in range(13):
        t = r / 12.0
        luff = Vector((0, 1.50 + 5.65 * t, -0.90))
        width = 3.12 * (1 - t) ** 0.86 + 0.10
        row = []
        for c in range(8):
            u = c / 7.0
            q = luff + Vector((0, 0.10 * u * (1 - t), width * u))
            q.x += 0.46 * math.sin(math.pi * u ** 0.8) * (0.25 + 0.75 * math.sin(math.pi * (0.12 + 0.8 * t)))
            row.append(q)
        main.append(row)
    cloth(b, main, ["boat_sail", "boat_sail", "boat_sail_b", "boat_sail_b", "boat_sail_b", "boat_sail", "boat_sail", "boat_sail", "boat_sail", "boat_sail", "boat_sail_b", "boat_sail_b"])
    b.build(80)
    pen = Model("Pennant", origin=(0, 7.42, -0.95))
    pen.loft([[(0.003, 7.40, -0.93), (0.003, 7.58, -0.93), (-0.003, 7.58, -0.93), (-0.003, 7.40, -0.93)], [(0.05, 7.44, -0.62), (0.05, 7.55, -0.62), (0.044, 7.55, -0.62), (0.044, 7.44, -0.62)], [(0.0, 7.49, -0.34), (0.0, 7.50, -0.34), (-0.004, 7.50, -0.34), (-0.004, 7.49, -0.34)]], "boat_needle")
    pen.build(60)
    f = Model("SailFar")
    hull(f, st, "boat_hull", "boat_stripe", "boat_anti", 0.09, 0.05, None, 0.05, cap=None, n=7, deck="boat_teak")
    f.loft([[(-w, 0.60, z), (-w * 0.92, y, z), (w * 0.92, y, z), (w, 0.60, z)] for z, w, y in cab], "boat_stripe")
    f.box((0, 4.02, -0.95), (0.08, 6.76, 0.08), "boat_alu", 0.0, seg=1)
    f.build(50)


def cloth(p, rows, mats):
    """Segeltuch: dünn, von beiden Seiten sichtbar, eine Farbe je Bahn."""
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        for s in (1, -1):
            d = Vector((0.004 * s, 0, 0))
            bm = bmesh.new()
            va, vb = [bm.verts.new(q + d) for q in a], [bm.verts.new(q + d) for q in b]
            for i in range(len(a) - 1):
                f = (va[i], va[i + 1], vb[i + 1], vb[i])
                bm.faces.new(f if s > 0 else f[::-1])
            bm.normal_update()
            if bm.faces[:][0].normal.x * s < 0:
                bmesh.ops.reverse_faces(bm, faces=bm.faces)
            p.merge(bm, mats[k])


# --- Angelkahn aus Alu --------------------------------------------------------------------------------

def skiff():
    st = [(2.05, 0.70, 0.62, -0.10, -0.07, 0.42), (0.8, 0.80, 0.70, -0.14, -0.10, 0.42), (-0.6, 0.78, 0.66, -0.13, -0.08, 0.45), (-1.6, 0.60, 0.46, -0.02, 0.04, 0.53), (-2.15, 0.42, 0.30, 0.16, 0.20, 0.60)]
    FL = 0.09
    p = Model("Skiff")
    rows = hull(p, st, "boat_alu", "boat_hull", "boat_alu", 0.10, 0.04, FL, 0.035, "boat_grip", "boat_deck", "boat_alu", 0.022, None, 16)
    p.box((0, 0.40, -2.12), (0.86, 0.36, 0.04), "boat_alu", 0.01, seg=1)
    for sx in (-1, 1):
        for y in (0.10, 0.22):                                                 # Sicken in der Bordwand
            p.tube([(sx * (side_x(r, y) + 0.004), y, r[0]) for r in rows if -1.7 < r[0] < 2.0], 0.012, "boat_alu", 5)
    for z, w in ((1.35, 1.38), (0.05, 1.46), (-1.25, 1.24)):
        p.box((0, 0.34, z), (w, 0.04, 0.28), "boat_teak", 0.010, seg=1)
        p.box((0, 0.21, z), (0.5, 0.24, 0.22), "boat_alu", 0.010, seg=1)
    p.box((0.36, 0.27, 0.62), (0.50, 0.34, 0.32), "boat_buoy", 0.04)            # Kühlbox
    p.box((0.36, 0.455, 0.62), (0.52, 0.05, 0.34), "boat_stripe", 0.018)
    p.box((-0.40, 0.16, 0.66), (0.34, 0.14, 0.20), "boat_vinyl_b", 0.02)        # Köderkasten
    p.tube(spline([(-0.50, 0.23, 0.66), (-0.46, 0.29, 0.66), (-0.34, 0.29, 0.66), (-0.30, 0.23, 0.66)], 2), 0.008, "ink", 5)
    p.turned([(0.0, 0.0), (0.0, 0.10), (0.20, 0.13), (0.20, 0.12), (0.02, 0.09), (0.02, 0.0)], "boat_mane_c", (-0.30, FL, -0.55), "y", 14)
    p.box((0, 0.50, 2.06), (0.30, 0.18, 0.06), "boat_teak_dark", 0.01, seg=1)
    for k, (sx, z, a) in enumerate(((1, 0.75, 0.9), (-1, -0.35, -0.75))):       # Angeln in Haltern: eine draußen, eine eingeholt
        base = Vector((sx * 0.80, 0.46, z))
        tip = base + (Vector((0.35 * sx, 1.95, 0.35)) if k else Vector((sx * 1.7, 1.15, 0.2)))
        p.cyl(base + Vector((0, -0.02, 0)), 0.022, 0.14, "ink", seg=8)
        rod = [base.lerp(tip, t) + Vector((0, -0.24 * t ** 3, 0)) for t in (0, 0.3, 0.6, 0.85, 1.0)]
        limb(p, rod, [0.014, 0.011, 0.008, 0.005, 0.003], "ink", 6, 2)
        p.cyl(base.lerp(tip, 0.12) + Vector((0, -0.05, 0)), 0.035, 0.03, "steel", "x", seg=12)
        end = rod[-1]
        drop = Vector((0.0, -0.42, 0.02)) if k else Vector((sx * 0.75, -1.34, 0))
        p.tube([end, end + drop * 0.67, end + drop * 0.98], 0.0025, "boat_stripe", 4)
        ball(p, end + drop, 0.035, "boat_needle", (1, 1.5, 1))
    p.build(38)
    outboard("Skiff", (0, 0.56, 2.10), 0.72, "boat_vinyl_b", "boat_stripe", 0.72, True, 0.11)
    lid("SkiffLid", rows, None, 0.03, 2.0, -2.1)
    f = Model("SkiffFar")
    hull(f, st, "boat_alu", "boat_hull", "boat_alu", 0.10, 0.04, FL, 0.035, "boat_grip", "boat_deck", None, 0.02, None, 5)
    f.box((0, 0.34, 0.05), (1.4, 0.06, 0.28), "boat_teak", 0.0, seg=1)
    f.box((0, 0.34, 1.35), (1.3, 0.06, 0.28), "boat_teak", 0.0, seg=1)
    f.box((0, 0.72, 2.18), (0.2, 0.28, 0.28), "boat_vinyl_b", 0.0, seg=1)
    f.build(45)


# --- Mahagoni-Flitzer „Burn Rate“ -------------------------------------------------------------------------

def runabout():
    st = [(2.85, 0.80, 0.78, -0.16, -0.04, 0.46), (1.6, 0.96, 0.88, -0.24, -0.06, 0.58), (0.2, 1.02, 0.88, -0.28, -0.03, 0.66), (-1.2, 0.92, 0.66, -0.22, 0.08, 0.72),
          (-2.4, 0.56, 0.32, 0.0, 0.28, 0.78), (-3.1, 0.18, 0.09, 0.30, 0.50, 0.82), (-3.35, 0.03, 0.02, 0.52, 0.66, 0.83)]
    FL = 0.12
    p = Model("Runabout")
    rows = hull(p, st, "boat_mahogany", "boat_mahogany", "boat_stripe", 0.05, 0.05, None, 0.05, cap=None, deck="boat_mahogany", n=28)
    for sx in (-1, 1):
        p.tube([(sx * (r[1] + 0.004), r[5] - 0.02, r[0]) for r in rows], 0.018, "chrome", 6)
        p.tube([(sx * (side_x(r, max(0.07, r[4] + 0.01)) + 0.004), max(0.07, r[4] + 0.01), r[0]) for r in rows if r[0] > -3.0], 0.014, "chrome", 5)
    for k in range(-3, 4):                                                     # helle Fugen im Vordeck
        x = 0.13 * k
        pts = [(x * (0.4 + 0.6 * min(1.0, r[1] / 0.9)), r[5] - 0.004 + 0.03 * min(1.0, r[1]), r[0]) for r in rows if r[0] < -0.55 and r[1] > abs(x) + 0.05]
        if len(pts) > 1:
            p.tube(pts, 0.006, "boat_vinyl", 4)
    for k in range(-4, 5):
        p.tube([(0.16 * k, 0.60, 1.55), (0.15 * k, 0.500, 2.76)], 0.006, "boat_vinyl", 4)
    # Cockpit als Mulde: dunkler Boden, zwei Bänke
    p.box((0, 0.655, 0.42), (1.62, 0.055, 1.86), "boat_vinyl", 0.03)
    p.box((0, 0.678, 0.42), (1.46, 0.025, 1.70), "boat_teak_dark", 0.01, seg=1)
    for z in (0.10, 1.02):
        p.box((0, 0.76, z), (1.40, 0.14, 0.44), "boat_needle", 0.05)
        p.box((0, 0.98, z + 0.25), (1.40, 0.40, 0.12), "boat_needle", 0.055, rot=(-0.18, 0, 0))
        for k in range(-3, 4):
            p.box((k * 0.19, 0.99, z + 0.188), (0.012, 0.30, 0.012), "boat_vinyl", 0.004, rot=(-0.18, 0, 0), seg=1)
    p.box((0, 0.76, -0.52), (1.56, 0.12, 0.10), "boat_mahogany", 0.02)
    for x in (-0.12, 0.10, 0.32):
        p.cyl((x, 0.775, -0.465), 0.042, 0.02, "chrome", "z", seg=14)
        p.cyl((x, 0.775, -0.453), 0.034, 0.006, "boat_dial", "z", seg=14, r=0.0)
    p.torus((-0.42, 0.93, -0.36), 0.17, 0.014, "boat_dial", "z", 24, 7)
    p.rod((-0.42, 0.93, -0.36), (-0.42, 0.80, -0.52), 0.014, "chrome", 8, 0.0)
    for a in (0.5, 2.64, 4.71):
        p.rod((-0.42, 0.93, -0.36), (-0.42 + math.cos(a) * 0.165, 0.93 + math.sin(a) * 0.165, -0.36), 0.008, "chrome", 6, 0.0)
    # Gebogene Scheibe
    arc = [(math.sin(a) * 0.86, 0.80, -0.62 - math.cos(a) * 0.36) for a in [-1.45 + 2.9 * k / 10 for k in range(11)]]
    up = [(x * 0.90, 1.12, z + 0.20) for x, y, z in arc]
    p.tube(arc, 0.014, "chrome", 6)
    p.tube(up, 0.012, "chrome", 6)
    for k in (0, 5, 10):
        p.rod(arc[k], up[k], 0.010, "chrome", 6, 0.0)
    strip(p, [arc, up], "boat_glass")
    strip(p, [up, arc], "boat_glass")
    p.box((0, 0.575, 2.05), (0.90, 0.10, 0.72), "boat_mahogany", 0.03)          # Motorhaube mit Hutzen
    for sx in (-1, 1):
        p.box((sx * 0.25, 0.655, 1.95), (0.16, 0.08, 0.34), "chrome", 0.03)
        p.box((sx * 0.25, 0.655, 1.772), (0.12, 0.05, 0.012), "ink", 0.004, seg=1)
        for k in range(2):
            p.cyl((sx * (0.32 + 0.13 * k), 0.06, 2.88), 0.045, 0.16, "chrome", "z", seg=12)
            p.cyl((sx * (0.32 + 0.13 * k), 0.06, 2.962), 0.034, 0.008, "ink", "z", seg=12, r=0.0)
    p.turned([(-0.16, 0.0), (-0.13, 0.03), (0.0, 0.045), (0.10, 0.03), (0.12, 0.0)], "chrome", (0, 0.88, -2.85), "z", 12)
    p.rod((0, 0.60, 2.66), (0, 1.05, 2.86), 0.012, "chrome", 8, 0.0)
    p.build(36)
    f = Model("RunaboutFar")
    hull(f, st, "boat_mahogany", "boat_mahogany", "boat_stripe", 0.05, 0.05, None, 0.05, cap=None, deck="boat_mahogany", n=7)
    for z in (0.10, 1.02):
        f.box((0, 0.88, z + 0.1), (1.40, 0.42, 0.44), "boat_needle", 0.0, seg=1)
    f.box((0, 0.96, -0.72), (1.5, 0.30, 0.03), "boat_glass", 0.0, rot=(0.5, 0, 0), seg=1)
    f.build(45)


# --- Ruderboot der Berater: einer rudert, fünf leiten an ----------------------------------------------------

def shell_boat():
    st = [(5.6, 0.05, 0.03, 0.06, 0.09, 0.24), (4.4, 0.24, 0.17, -0.06, 0.0, 0.25), (2.0, 0.37, 0.29, -0.12, -0.03, 0.26), (-1.0, 0.38, 0.30, -0.13, -0.03, 0.26),
          (-3.8, 0.27, 0.19, -0.07, 0.0, 0.26), (-5.3, 0.09, 0.05, 0.04, 0.08, 0.27), (-5.8, 0.015, 0.01, 0.13, 0.16, 0.27)]
    p = Model("Shell")
    rows = hull(p, st, "boat_hull", "boat_stripe", "boat_hull", 0.05, 0.02, 0.05, 0.03, "boat_teak", "boat_teak", "boat_teak", 0.014, -3.6, 28)
    for k in range(6):
        z = 3.2 - 1.18 * k
        p.box((0, 0.20, z), (0.42, 0.035, 0.24), "boat_teak_dark", 0.010, seg=1)
        p.box((0, 0.13, z - 0.45), (0.30, 0.10, 0.05), "boat_stripe", 0.010, rot=(0.6, 0, 0), seg=1)
    for sx in (-1, 1):                                                         # Ausleger am Platz des Ruderers
        for z in (0.55, 1.05):
            p.rod((sx * 0.36, 0.25, z), (sx * 0.86, 0.36, 0.78), 0.012, "boat_alu", 7, 0.0)
        p.cyl((sx * 0.86, 0.38, 0.78), 0.018, 0.08, "ink", seg=8)
    ball(p, (0, 0.24, -5.82), 0.045, "boat_stripe")
    p.build(38)
    for sx, name in ((1, "OarR"), (-1, "OarL")):
        o = Model(name, origin=(sx * 0.86, 0.40, 0.78))
        o.rod((sx * 0.14, 0.52, 0.78), (sx * 2.65, 0.10, 0.78), 0.018, "boat_teak", 8, 0.0)
        o.box((sx * 2.86, 0.065, 0.78), (0.50, 0.020, 0.17), "boat_hull", 0.008, rot=(0, 0, -sx * 0.165), seg=1)
        o.rod((sx * 0.13, 0.5217, 0.78), (sx * 0.32, 0.49, 0.78), 0.022, "ink", 8, 0.0)
        o.build(40)
    lid("ShellLid", rows, None, 0.02, 5.0, -3.6)
    f = Model("ShellFar")
    hull(f, st, "boat_hull", "boat_stripe", "boat_hull", 0.05, 0.02, None, 0.03, cap=None, deck="boat_teak", n=6)
    f.build(45)


# --- Schlepper „Pull Request“ mit Schute „Batch Job“ -----------------------------------------------------------

def tug():
    st = [(3.7, 1.15, 0.90, -0.42, -0.10, 0.86), (2.6, 1.48, 1.22, -0.66, -0.14, 0.82), (0.5, 1.60, 1.30, -0.74, -0.14, 0.88), (-1.6, 1.46, 1.06, -0.64, -0.02, 1.12),
          (-3.0, 0.94, 0.58, -0.36, 0.22, 1.40), (-3.75, 0.36, 0.20, 0.10, 0.56, 1.58), (-3.95, 0.08, 0.05, 0.50, 0.84, 1.62)]
    p = Model("Tug")
    rows = hull(p, st, "boat_hull", "boat_stripe", "boat_anti", 0.14, 0.08, 0.52, 0.07, "boat_liner", "boat_deck", "boat_rubber", 0.060, -2.3, 26)
    for sx in (-1, 1):
        for z in (3.05, 0.0, -1.3):                                          # dazwischen steht der Name
            r = min(rows, key=lambda q: abs(q[0] - z))
            tyre(p, (sx * (r[1] + 0.02), r[5] - 0.40, z), 0.0 if sx > 0 else math.pi, 0.27)
    limb(p, [(0, 1.70, -3.80), (0, 1.60, -4.10), (0, 1.15, -4.10), (0, 0.70, -3.95)], [0.16, 0.20, 0.18, 0.12], "boat_rubber", 12, 3)
    # Deckshaus, Brücke mit Fenstern rundum, Schornstein
    p.box((0, 1.12, 0.25), (1.80, 1.24, 2.7), "boat_stripe", 0.10)
    p.box((0, 1.78, 0.25), (1.96, 0.08, 2.86), "boat_hull", 0.03)
    p.loft([[(-0.72, y0, 0.62), (0.72, y0, 0.62), (w, y0, -0.94), (0.42, y0, -1.16), (-0.42, y0, -1.16), (-w, y0, -0.94)] for y0, w in ((1.80, 0.72), (2.92, 0.76))], "boat_stripe")
    p.box((0, 2.98, -0.24), (1.78, 0.09, 2.06), "boat_hull", 0.036)
    for x, z, w, yaw in ((0, -1.172, 0.72, 0), (0.587, -1.062, 0.28, -0.62), (-0.587, -1.062, 0.28, 0.62), (0.746, -0.62, 0.44, -math.pi / 2), (0.735, -0.02, 0.50, -math.pi / 2),
                         (-0.746, -0.62, 0.44, math.pi / 2), (-0.735, -0.02, 0.50, math.pi / 2)):
        p.box((x, 2.50, z), (w, 0.44, 0.03), "ink", 0.012, rot=(0, yaw, 0), seg=1)
        n = Vector((math.sin(yaw) * -1, 0, -math.cos(yaw))) if abs(yaw) < 1 else Vector((1 if x > 0 else -1, 0, 0))
        q = Vector((x, 2.50, z)) + n * 0.012
        p.box(q, (w - 0.07, 0.37, 0.016), "boat_glass", 0.006, rot=(0, yaw, 0), seg=1)
    for sx in (-1, 1):
        for z in (-0.6, 0.15, 0.9):
            p.cyl((sx * 0.905, 1.28, z), 0.13, 0.03, "boat_brass", "x", seg=18)
            p.cyl((sx * 0.922, 1.28, z), 0.10, 0.012, "boat_glass", "x", seg=18, r=0.0)
    p.cyl((0, 2.45, 1.10), 0.30, 1.30, "boat_hull", seg=22, r2=0.26, r=0.02)
    p.cyl((0, 2.72, 1.10), 0.292, 0.24, "boat_stripe", seg=22, r2=0.280, r=0.0)
    p.cyl((0, 3.11, 1.10), 0.275, 0.05, "ink", seg=22)
    p.cyl((0, 3.14, 1.10), 0.21, 0.02, "boat_rubber", seg=18, r=0.0)
    p.rod((0, 3.0, -0.10), (0, 4.10, 0.10), 0.030, "boat_stripe", 10, 0.0)
    p.rod((-0.42, 3.62, 0.02), (0.42, 3.62, 0.02), 0.016, "boat_stripe", 8, 0.0)
    ball(p, (0, 4.12, 0.10), 0.05, "boat_lamp")
    p.turned([(-0.17, 0.0), (-0.16, 0.085), (-0.10, 0.075), (0.02, 0.03), (0.08, 0.03), (0.085, 0.0)], "boat_brass", (0.42, 3.10, -0.80), "z", 14)
    lifebuoy(p, (0.92, 2.18, 0.55), "x", 0.24)
    lifebuoy(p, (-0.92, 2.18, 0.55), "x", 0.24)
    # Schleppwinde und Haken, Poller vorn
    p.cyl((0, 0.80, 2.40), 0.18, 0.62, "ind_rope", "x", seg=18)
    for sx in (-1, 1):
        p.cyl((sx * 0.33, 0.80, 2.40), 0.27, 0.05, "ind_yellow", "x", seg=20)
        p.box((sx * 0.40, 0.66, 2.40), (0.06, 0.30, 0.34), "ind_yellow", 0.02, seg=1)
        p.cyl((sx * 0.40, 1.56, -2.75), 0.065, 0.32, "ink", seg=12)
        p.cyl((sx * 0.40, 1.70, -2.75), 0.085, 0.05, "ink", seg=12)
    coil(p, (0.75, 0.53, 2.75), 0.17, 4)
    p.build(38)
    lid("TugLid", rows, None, 0.07, 3.64, -2.3)
    f = Model("TugFar")
    hull(f, st, "boat_hull", "boat_stripe", "boat_anti", 0.14, 0.08, 0.52, 0.07, "boat_liner", "boat_deck", None, 0.06, -2.3, 7)
    f.box((0, 1.12, 0.25), (1.80, 1.24, 2.7), "boat_stripe", 0.0, seg=1)
    f.box((0, 2.36, -0.24), (1.50, 1.12, 1.80), "boat_stripe", 0.0, seg=1)
    f.box((0, 2.52, -0.24), (1.54, 0.40, 1.86), "ink", 0.0, seg=1)
    f.box((0, 2.98, -0.24), (1.78, 0.09, 2.06), "boat_hull", 0.0, seg=1)
    f.cyl((0, 2.45, 1.10), 0.30, 1.30, "boat_hull", seg=10, r2=0.26, r=0.0)
    f.build(45)


def barge():
    p = Model("Barge")
    p.loft([[(-2.0, 0.72, z), (-1.92, -0.45 + d, z), (1.92, -0.45 + d, z), (2.0, 0.72, z)] for z, d in ((6.4, 0.75), (5.2, 0.0), (-5.2, 0.0), (-6.4, 0.80))], "boat_rubber")
    for sx in (-1, 1):
        p.tube([(sx * 2.01, 0.56, 6.2), (sx * 2.01, 0.56, -6.2)], 0.06, "ind_yellow", 7)
        for z in (-5.6, 5.6):
            p.cyl((sx * 1.62, 0.90, z), 0.09, 0.34, "ind_yellow", seg=12)
            p.cyl((sx * 1.62, 1.06, z), 0.13, 0.05, "ind_yellow", seg=12)
    p.box((0, 0.735, 0), (3.86, 0.05, 12.6), "ind_rust", 0.012, seg=1)
    p.box((0, 0.80, 0), (3.3, 0.08, 10.2), "boat_rubber", 0.012, seg=1)
    rng = random.Random(4)
    colors = ["boat_hull", "boat_vinyl_b", "ind_yellow", "boat_mane_b", "boat_mane_c", "boat_stripe"]
    k = 0
    for layer in range(2):                                                     # gestapelte Container, alle „running“
        for z in (-3.45, 0.0, 3.45):
            for sx in (-1, 1):
                if layer == 1 and (z, sx) in ((3.45, 1), (-3.45, -1), (3.45, -1)):
                    continue
                mat = colors[(k * 5 + 2) % 6]
                k += 1
                y = 0.86 + 0.62 + layer * 1.26
                jit = rng.uniform(-0.03, 0.03)
                p.box((sx * 0.80 + jit, y, z), (1.42, 1.20, 3.20), mat, 0.03, seg=1)
                for i in range(9):
                    p.box((sx * 0.80 + jit + sx * 0.712, y, z - 1.36 + 0.34 * i), (0.03, 1.02, 0.12), mat, 0.008, seg=1)
                for i in (-1, 1):
                    p.box((sx * 0.80 + jit + i * 0.33, y, z + 1.605), (0.58, 1.04, 0.02), mat, 0.005, seg=1)
                    p.rod((sx * 0.80 + jit + i * 0.13, y - 0.5, z + 1.625), (sx * 0.80 + jit + i * 0.13, y + 0.5, z + 1.625), 0.014, "steel", 6, 0.0)
    p.build(36)
    f = Model("BargeFar")
    f.loft([[(-2.0, 0.72, z), (-1.92, -0.45 + d, z), (1.92, -0.45 + d, z), (2.0, 0.72, z)] for z, d in ((6.4, 0.75), (5.2, 0.0), (-5.2, 0.0), (-6.4, 0.80))], "boat_rubber")
    f.box((0, 1.48, -1.72), (3.0, 1.24, 6.6), "boat_vinyl_b", 0.0, seg=1)
    f.box((0, 1.48, 3.45), (3.0, 1.24, 3.2), "ind_yellow", 0.0, seg=1)
    f.box((0.0, 2.74, 0.0), (3.0, 1.22, 3.2), "boat_hull", 0.0, seg=1)
    f.build(45)


# --- Stehbrett (das Meeting ist im Stehen) ------------------------------------------------------------------------

def board():
    p = Model("Board")
    line = [(1.62, 0.16), (1.35, 0.30), (0.6, 0.39), (-0.4, 0.40), (-1.1, 0.30), (-1.55, 0.12), (-1.68, 0.03)]
    out = [(x, z) for z, x in line] + [(-x, z) for z, x in line[::-1]]
    rows = []
    for y, s in ((-0.055, 0.86), (-0.03, 0.97), (0.0, 1.0), (0.03, 0.97), (0.055, 0.88)):
        rows.append([(x * s, y + 0.10 * max(0.0, (-z - 0.9) / 0.8) ** 2, z * (0.97 + 0.03 * s)) for x, z in out])
    p.loft(rows, "boat_hull")
    p.box((0, 0.058, 0.35), (0.56, 0.010, 1.5), "boat_mane_c", 0.004, seg=1)
    for k in range(4):
        p.box((0, 0.064, -0.10 + 0.30 * k), (0.50, 0.006, 0.02), "boat_stripe", 0.002, seg=1)
    p.loft([[(-0.01, -0.05, 1.30), (0.01, -0.05, 1.30), (0.01, -0.05, 1.05), (-0.01, -0.05, 1.05)], [(-0.004, -0.25, 1.42), (0.004, -0.25, 1.42), (0.004, -0.25, 1.30), (-0.004, -0.25, 1.30)]], "ink")
    p.box((0, 0.095, -0.95), (0.30, 0.10, 0.22), "boat_buoy", 0.03)            # wasserdichte Tasche: „laptop, probably“
    p.build(45)
    o = Model("BoardPaddle", origin=(0, 1.0, 0))
    o.rod((0, 1.75, 0), (0, 0.25, 0), 0.014, "boat_alu", 8, 0.0)
    o.box((0, 1.77, 0), (0.11, 0.03, 0.03), "ink", 0.01, seg=1)
    o.box((0, 0.05, 0), (0.19, 0.42, 0.02), "boat_hull", 0.008, seg=1)
    o.build(45)


# --- Hausboot „Burn Runway“ -------------------------------------------------------------------------------------

def houseboat():
    p = Model("Houseboat")
    for sx in (-1, 1):
        p.box((sx * 1.35, 0.0, 0), (0.9, 0.7, 9.0), "boat_float", 0.10)
    p.box((0, 0.42, 0), (3.9, 0.14, 9.4), "boat_teak", 0.03)
    for k in range(17):
        p.box((0, 0.495, -4.4 + 0.55 * k), (3.8, 0.012, 0.02), "boat_teak_dark", 0.0, seg=1)
    p.box((0, 1.62, 0.55), (3.1, 2.24, 5.6), "wg_sage", 0.05)
    for k in range(6):                                                         # Stülpschalung
        for sx in (-1, 1):
            p.box((sx * 1.555, 0.78 + 0.34 * k, 0.55), (0.02, 0.018, 5.5), "boat_teak_dark", 0.0, seg=1)
    p.box((0, 2.80, 0.55), (3.6, 0.12, 6.3), "boat_stripe", 0.04)
    p.box((0.0, 2.90, 1.9), (2.0, 0.10, 2.4), "solar", 0.02, rot=(0.10, 0, 0), seg=1)
    for sx in (-1, 1):
        for z in (-1.1, 0.55, 2.2):
            p.box((sx * 1.56, 1.75, z), (0.05, 0.92, 0.92), "boat_stripe", 0.016, seg=1)
            p.box((sx * 1.575, 1.75, z), (0.05, 0.78, 0.78), "window", 0.0, seg=1)
            p.box((sx * 1.605, 1.75, z), (0.012, 0.77, 0.04), "boat_stripe", 0.0, seg=1)
            p.box((sx * 1.66, 1.20, z), (0.20, 0.17, 0.86), "home_terra", 0.02, seg=1)  # Blumenkästen
            for i in range(5):
                ball(p, (sx * 1.66, 1.33 + 0.03 * (i % 2), z - 0.32 + 0.16 * i), 0.085, "home_leaf" if i % 2 else "home_rose", (1, 0.9, 1))
    p.box((0.55, 1.46, -2.27), (0.86, 1.92, 0.05), "boat_hull", 0.02, seg=1)    # Tür
    p.cyl((0.55, 1.85, -2.30), 0.17, 0.03, "boat_brass", "z", seg=20)
    p.cyl((0.55, 1.85, -2.312), 0.135, 0.02, "window", "z", seg=20, r=0.0)
    ball(p, (0.24, 1.40, -2.31), 0.035, "boat_brass")
    p.box((-0.75, 1.80, -2.27), (0.96, 0.80, 0.04), "boat_stripe", 0.014, seg=1)
    p.box((-0.75, 1.80, -2.285), (0.84, 0.68, 0.03), "window", 0.0, seg=1)
    # Vorderdeck: Liegestuhl, Grill, Lampions, Topfpflanze, Kabeltrommel als Tisch
    p.tube([(-1.45, 0.50, -3.9), (-1.45, 0.95, -4.35)], 0.02, "boat_teak", 6)
    for sx in (-1.45, -0.85):
        p.rod((sx, 0.52, -3.0), (sx, 1.18, -4.15), 0.022, "boat_teak", 7, 0.0)
        p.rod((sx, 0.52, -4.1), (sx, 0.88, -3.1), 0.022, "boat_teak", 7, 0.0)
    strip(p, [[(-1.45, 1.16, -4.12), (-0.85, 1.16, -4.12)], [(-1.45, 0.80, -3.72), (-0.85, 0.80, -3.72)], [(-1.45, 0.70, -3.42), (-0.85, 0.70, -3.42)], [(-1.45, 0.87, -3.1), (-0.85, 0.87, -3.1)]], "boat_sail_b")
    strip(p, [[(-1.45, 0.86, -3.1), (-0.85, 0.86, -3.1)], [(-1.45, 0.69, -3.42), (-0.85, 0.69, -3.42)], [(-1.45, 0.79, -3.72), (-0.85, 0.79, -3.72)], [(-1.45, 1.15, -4.12), (-0.85, 1.15, -4.12)]], "boat_sail_b")
    for y, r in ((0.52, 0.34), (0.92, 0.34)):
        p.cyl((0.30, y, -3.5), r, 0.05, "boat_teak", seg=20)
    p.cyl((0.30, 0.72, -3.5), 0.17, 0.36, "ink", seg=16)
    p.cyl((0.30, 1.01, -3.45), 0.04, 0.12, "boat_needle", seg=10)
    p.cyl((1.35, 0.68, -3.9), 0.17, 0.34, "home_terra", seg=14, r2=0.21)
    for k in range(9):
        a = k * 2.4
        limb(p, [(1.35, 0.84, -3.9), (1.35 + math.cos(a) * 0.16, 1.15 + 0.05 * (k % 3), -3.9 + math.sin(a) * 0.16), (1.35 + math.cos(a) * 0.36, 1.18 + 0.12 * (k % 3), -3.9 + math.sin(a) * 0.36)], [0.02, 0.045, 0.008], "home_leaf_dark", 6, 2)
    for sx in (-1, 1):
        p.rod((sx * 1.80, 0.48, -4.45), (sx * 1.80, 2.72, -4.45), 0.03, "boat_teak", 8, 0.0)
    line = bow((-1.80, 2.70, -4.45), (1.80, 2.70, -4.45), 0.22, 12)
    p.tube(line, 0.008, "ink", 5)
    for k in range(1, 12):
        ball(p, line[k] - Vector((0, 0.07, 0)), 0.055, ("boat_lamp", "gar_marquee")[k % 2], (1, 1.15, 1))
    rail(p, [(1.85, 0.50, -4.5), (1.85, 1.22, -4.5), (1.85, 1.22, -2.4)], 0.018, "boat_stripe", [(1.85, 1.22, -3.4, 0.5), (1.85, 1.22, -2.4, 0.5)])
    rail(p, [(-1.85, 0.50, -4.5), (-1.85, 1.22, -4.5), (-1.85, 1.22, -2.4)], 0.018, "boat_stripe", [(-1.85, 1.22, -3.4, 0.5), (-1.85, 1.22, -2.4, 0.5)])
    p.cyl((-0.9, 3.15, -1.4), 0.09, 0.75, "ink", seg=12)
    p.turned([(0.0, 0.0), (0.0, 0.17), (0.11, 0.0)], "ink", (-0.9, 3.55, -1.4), "y", 12)
    for sx in (-1, 1):
        for z in (-3.6, 0.0, 3.6):
            fender(p, (sx * 2.0, 0.46, z), 0.5, 0.10)
    p.build(38)
    f = Model("HouseboatFar")
    f.box((0, 0.2, 0), (3.9, 0.6, 9.4), "boat_teak", 0.0, seg=1)
    f.box((0, 1.62, 0.55), (3.1, 2.24, 5.6), "wg_sage", 0.0, seg=1)
    f.box((0, 1.80, 0.55), (3.14, 0.7, 4.4), "window", 0.0, seg=1)
    f.box((0, 2.80, 0.55), (3.6, 0.14, 6.3), "boat_stripe", 0.0, seg=1)
    f.build(45)


# --- Bojen -------------------------------------------------------------------------------------------------------

def buoys():
    for name, mat, cone in (("BuoyRed", "boat_needle", False), ("BuoyGreen", "od_green", True)):
        p = Model(name)
        p.turned([(-0.45, 0.0), (-0.44, 0.30), (-0.10, 0.52), (0.16, 0.52), (0.26, 0.44), (0.27, 0.0)], mat, (0, 0, 0), "y", 22)
        p.torus((0, 0.12, 0), 0.525, 0.03, "boat_rubber", "y", 24, 6)
        for k in range(4):
            a = math.pi / 4 + math.pi / 2 * k
            p.rod((math.cos(a) * 0.30, 0.26, math.sin(a) * 0.30), (math.cos(a) * 0.10, 1.42, math.sin(a) * 0.10), 0.018, mat, 7, 0.0)
        for y, r in ((0.62, 0.235), (1.02, 0.165)):
            p.torus((0, y, 0), r, 0.014, mat, "y", 16, 6)
        if cone:
            p.turned([(0.0, 0.0), (0.0, 0.19), (0.34, 0.01), (0.345, 0.0)], mat, (0, 1.60, 0), "y", 16)
        else:
            p.cyl((0, 1.75, 0), 0.16, 0.30, mat, seg=16)
        p.build(40)
        lamp = Model(name + "Lamp")
        lamp.cyl((0, 1.49, 0), 0.075, 0.14, "boat_port" if not cone else "boat_starboard", seg=12)
        lamp.build()
    m = Model("Mooring")
    m.merge(lib.ball(0.38), "boat_buoy", Matrix.Translation(Vector((0, 0.10, 0))))
    m.torus((0, 0.10, 0), 0.380, 0.026, "boat_stripe", "y", 24, 6)
    m.cyl((0, 0.50, 0), 0.05, 0.10, "steel", seg=10)
    m.torus((0, 0.60, 0), 0.07, 0.016, "steel", "x", 14, 6)
    m.build(45)


for make in (tour, sail, skiff, runabout, shell_boat, tug, barge, board, houseboat, buoys):
    make()
for part in lib.PARTS.values():
    if part.name.endswith("Lid"):
        part.object.hide_render = True
result = stage.finish()
print("FLEET", result["total"], {k: v for k, v in result["tris"].items() if v > 900})
if "--preview" in sys.argv:
    folder = sys.argv[sys.argv.index("--preview") + 1]
    lib.tint_material()
    look = (-0.75, 0.42, -0.85)
    lib.closeups(stage, folder, {"tour": ["Tour"], "segel": ["Sail", "Boom", "Jib", "Pennant"], "kahn": ["Skiff", "SkiffMotor", "SkiffMount", "SkiffProp"], "flitzer": ["Runabout"],
                                 "rudern": ["Shell", "OarL", "OarR"], "schlepper": ["Tug"], "schute": ["Barge"], "brett": ["Board", "BoardPaddle"], "hausboot": ["Houseboat"],
                                 "bojen": ["BuoyRed", "BuoyRedLamp"], "bojen2": ["BuoyGreen", "BuoyGreenLamp"], "fern": ["TugFar"], "fern2": ["TourFar"], "fern3": ["SkiffFar"]}, look)
    lib.closeups(stage, folder, {"tour_h": ["Tour"], "segel_h": ["Sail"], "flitzer_h": ["Runabout"], "schlepper_h": ["Tug"]}, (0.7, 0.8, 0.9))
