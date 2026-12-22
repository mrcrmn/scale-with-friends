"""Wahrzeichen und Ausstattung von Valley County → assets/models/town.glb

Jedes Modell steht mit seinem Fuß auf y = 0, die Vorderseite zeigt nach +Z (wie yaw 0 im TownPlan).
Im Spiel stellt world/landmarks.gd sie auf; Drehteile (Rotor, Leuchtfeuer) sind eigene Teile.

    blender -b --factory-startup -P tools/blender/build_town.py
"""

import math
import os
import random
import sys

import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

stage = lib.Stage("SWF_Town", "town.glb", "Town")


def turned(p, profile, mat, c=(0, 0, 0), seg=24):
    """Drehkörper um die Hochachse; profile: [(y, Radius)] von unten nach oben."""
    bm = bmesh.new()
    rings = []
    for y, r in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((0, y, 0))])
        else:
            rings.append([bm.verts.new((r * math.cos(k * math.tau / seg), y, r * math.sin(k * math.tau / seg))) for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            if len(a) == 1:
                bm.faces.new((a[0], b[k], b[j]))
            elif len(b) == 1:
                bm.faces.new((a[k], b[0], a[j]))
            else:
                bm.faces.new((a[k], b[k], b[j], a[j]))
    if len(rings[0]) > 1:
        bm.faces.new(rings[0])
    if len(rings[-1]) > 1:
        bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return p.merge(bm, mat, lib.Matrix.Translation(Vector(c)))


def gable(p, c, size, rise, mat, over=0.5):
    """Satteldach, First entlang x; c = Mitte der Traufe."""
    w, d = size[0] * 0.5 + over, size[1] * 0.5 + over
    bm = lib.prism([(-d, -0.12), (d, -0.12), (d, 0.12), (0, rise), (-d, 0.12)], lib.Z, lib.Y, lib.X, -w, w, c)
    return p.merge(bm, mat)


def windows(p, xs, y, z, size, face=1, axis="z", lit=()):
    """Fensterreihe: Rahmen, Scheibe, Sprossen, Bank. face = Richtung nach außen.

    lit nennt die Fenster (Nummer in der Reihe), hinter denen abends noch jemand sitzt: Ihre Scheibe
    trägt „window“, world/landmarks.gd lässt sie nur im Dunkeln leuchten. Jedes dritte hat Vorhänge."""
    for i, x in enumerate(xs):
        def at(depth, dy=0.0, dx=0.0):
            return (x + dx, y + dy, z + face * depth) if axis == "z" else (z + face * depth, y + dy, x + dx)

        def dim(w, h, d):
            return (w, h, d) if axis == "z" else (d, h, w)
        w, h = size
        p.box(at(0.03), dim(w + 0.3, h + 0.3, 0.14), "trim", 0.03, seg=1)
        p.box(at(0.09), dim(w, h, 0.08), "window" if i in lit else "townglass", 0.0)
        p.box(at(0.14), dim(0.08, h, 0.05), "trim", 0.0)
        p.box(at(0.137, h * 0.2), dim(w, 0.08, 0.05), "trim", 0.0)
        p.box(at(0.16, -h * 0.5 - 0.18), dim(w + 0.5, 0.14, 0.3), "concrete", 0.03, seg=1)
        if i % 3 == 1:                                                         # Vorhänge, zur Seite gerafft
            for s in (-1, 1):
                p.box(at(0.133, h * 0.06, s * (w * 0.5 - 0.13)), dim(0.22, h * 0.86, 0.03), "harborcoral", 0.0)


def townhall():
    p = lib.Part("TownHall")
    p.box((0, 0.4, 0), (27, 0.8, 17), "concrete", 0.08)
    for k in range(4):                                                         # Freitreppe
        p.box((0, 0.108 + k * 0.2, 9.8 - k * 0.42), (11.4 - k * 0.3, 0.2, 2.4), "trim", 0.03, seg=1)   # oberste Stufe knapp über dem Sockel, nicht bündig
    p.box((0, 5.3, 0), (24, 9.2, 13.6), "townstone", 0.12)
    p.box((0, 5.2, 0), (24.4, 0.36, 14.0), "trim", 0.06)
    p.box((0, 9.9, 0), (25.0, 0.6, 14.6), "trim", 0.1)
    for sx in (-1, 1):
        for sz in (-1, 1):                                                     # Eckquader
            for k in range(7):
                p.box((sx * 11.75, 1.35 + k * 1.2, sz * 6.55), (0.9 if k % 2 else 0.7, 0.9, 0.7 if k % 2 else 0.9), "trim", 0.05, seg=1)
    xs = [-10.2, -7.8, 7.8, 10.2]
    for z, face in ((6.8, 1), (-6.8, -1)):
        windows(p, xs + ([-3.2, 0, 3.2] if face < 0 else []), 3.0, z, (1.3, 2.3), face, lit=(1, 2) if face > 0 else (5,))
        windows(p, xs + ([-3.2, 0, 3.2] if face < 0 else []), 7.5, z, (1.3, 2.3), face, lit=(3,) if face > 0 else (0, 4))
    windows(p, [-3.9, 3.9], 3.0, 6.8, (1.3, 2.3), lit=(0, 1))                   # hinter den Säulen
    windows(p, [-3.9, 0, 3.9], 6.75, 6.8, (1.3, 1.5), lit=(1,))
    for x, face in ((12, 1), (-12, -1)):
        windows(p, [-4.2, -1.4, 1.4, 4.2], 3.0, x, (1.3, 2.3), face, "x", lit=(2,) if face > 0 else (0, 1))
        windows(p, [-4.2, -1.4, 1.4, 4.2], 7.5, x, (1.3, 2.3), face, "x", lit=(0, 3) if face > 0 else (2,))
    gable(p, (0, 10.2, 0), (24.6, 14.2), 4.4, "lilacroof", 0.7)
    # Portikus mit sechs Säulen und Giebel
    for x in (-4.7, -2.9, -1.2, 1.2, 2.9, 4.7):
        turned(p, [(0.8, 0.5), (1.15, 0.5), (1.2, 0.38), (4.0, 0.36), (7.6, 0.3), (7.75, 0.46), (8.0, 0.46)], "trim", (x, 0, 8.6), 14)
    p.box((0, 8.35, 8.2), (11.2, 0.8, 2.6), "trim", 0.06)
    p.merge(lib.prism([(-5.9, 0), (5.9, 0), (0, 2.3)], lib.X, lib.Y, lib.Z, 6.6, 9.6, (0, 8.75, 0)), "townstone")
    for s in (-1, 1):
        p.rod((s * 6.1, 8.7, 8.2), (0, 11.2, 8.2), 0.2, "trim", 8, 0.0)
        p.box((s * 3.0, 9.98, 8.2), (6.7, 0.28, 3.5), "lilacroof", 0.05, rot=(0, 0, -s * math.radians(21.5)))
    p.cyl((0, 9.7, 9.65), 0.62, 0.2, "damper", "z", seg=20)
    p.box((0, 3.1, 6.95), (2.6, 4.6, 0.3), "wood", 0.05)                       # Portal
    p.box((0, 3.1, 7.12), (0.1, 4.4, 0.1), "ink", 0.0)
    p.box((0, 4.72, 7.1), (2.3, 0.86, 0.06), "window", 0.0)                     # Oberlicht
    for s in (-1, 1):
        p.box((s * 0.6, 4.72, 7.14), (0.07, 0.86, 0.05), "wood", 0.0)
        p.box((s * 0.65, 3.35, 7.12), (0.86, 1.3, 0.08), "wood", 0.03, seg=1)    # Kassetten
        p.box((s * 0.65, 1.75, 7.12), (0.86, 1.2, 0.08), "wood", 0.03, seg=1)
        p.cyl((s * 0.2, 2.55, 7.18), 0.07, 0.14, "damper", "z", seg=10)
        p.box((s * 1.42, 3.1, 6.93), (0.24, 4.6, 0.36), "trim", 0.04, seg=1)     # Gewände
        p.box((s * 1.95, 3.75, 7.0), (0.12, 0.12, 0.44), "ink", 0.02, seg=1)     # Wandleuchten
        p.box((s * 1.95, 3.5, 7.16), (0.26, 0.4, 0.26), "window", 0.03, seg=1)
        p.box((s * 1.95, 3.74, 7.16), (0.34, 0.08, 0.34), "ink", 0.02, seg=1)
    p.box((0, 4.22, 7.13), (2.5, 0.12, 0.1), "wood", 0.02, seg=1)
    p.box((1.95, 2.45, 6.84), (0.7, 0.9, 0.08), "ink", 0.03, seg=1)             # Tafel mit den Sprechzeiten
    # Uhrturm
    p.box((0, 14.5, -0.5), (6.0, 9.4, 6.0), "townstone", 0.12)
    p.box((0, 12.9, -0.5), (6.5, 0.4, 6.5), "trim", 0.08)
    p.box((0, 19.3, -0.5), (6.9, 0.6, 6.9), "trim", 0.1)
    for a in range(4):                                                         # Glockenstube mit Bögen
        t = a * math.pi / 2
        c, s = math.cos(t), math.sin(t)
        p.box((2.5 * (c - s), 21.4, 2.5 * (s + c) - 0.5), (1.0, 3.8, 1.0), "townstone", 0.08)
        p.box((2.62 * c, 23.0, 2.62 * s - 0.5), (0.7 if abs(c) > 0.5 else 4.4, 0.9, 0.7 if abs(s) > 0.5 else 4.4), "trim", 0.06)
        n = (s, c)
        p.cyl((3.06 * n[0], 16.6, 3.06 * n[1] - 0.5), 2.05, 0.22, "damper", "x" if abs(n[0]) > 0.5 else "z", seg=32)
        p.cyl((3.12 * n[0], 16.6, 3.12 * n[1] - 0.5), 1.82, 0.22, "light", "x" if abs(n[0]) > 0.5 else "z", seg=32)
        for h in range(12):                                                    # Stundenstriche
            u, v = math.sin(h * math.tau / 12) * 1.55, math.cos(h * math.tau / 12) * 1.55
            pos = (3.24 * n[0] + u * abs(n[1]), 16.6 + v, 3.24 * n[1] - 0.5 + u * abs(n[0]))
            p.box(pos, (0.16, 0.16, 0.16) if h % 3 else (0.26, 0.26, 0.26), "ink", 0.0)
    turned(p, [(20.2, 0.0), (20.2, 1.05), (20.5, 0.95), (21.4, 0.62), (21.9, 0.4), (22.0, 0.0)], "damper", (0, 0, -0.5), 18)   # Glocke
    p.box((0, 23.7, -0.5), (6.9, 0.6, 6.9), "trim", 0.1)
    p.cyl((0, 26.4, -0.5), 4.6, 5.0, "lilacroof", r2=0.35, seg=4, r=0.0, rot=(0, math.radians(45), 0))
    p.rod((0, 28.6, -0.5), (0, 32.6, -0.5), 0.08, "steel", 8)
    turned(p, [(28.8, 0.0), (29.0, 0.3), (29.3, 0.3), (29.5, 0.0)], "damper", (0, 0, -0.5), 12)
    p.box((1.0, 32.0, -0.5), (1.9, 1.0, 0.06), "harborcoral", 0.02)
    p.build()


def fountain():
    p = lib.Part("Fountain")
    turned(p, [(0, 3.3), (0.55, 3.3), (0.62, 3.2), (0.62, 2.85), (0.3, 2.8), (0.3, 0.0)], "townstone", seg=28)
    p.cyl((0, 0.4, 0), 2.86, 0.08, "water", seg=28, r=0.0)
    turned(p, [(0.3, 0.5), (0.7, 0.32), (1.5, 0.26), (1.7, 1.3), (1.86, 1.4), (1.9, 1.25), (1.76, 0.3), (2.5, 0.18), (2.62, 0.62), (2.74, 0.68), (2.76, 0.1), (3.1, 0.0)], "trim", seg=20)
    p.cyl((0, 1.8, 0), 1.26, 0.06, "water", seg=20, r=0.0)
    # Ein Server als Denkmal: satirisch und von weitem erkennbar
    p.box((0, 3.6, 0), (0.9, 1.5, 0.7), "frame", 0.06)
    for k in range(4):
        p.box((0, 3.12 + k * 0.32, 0.36), (0.72, 0.22, 0.06), "engine", 0.02, seg=1)
        p.box((0.26, 3.12 + k * 0.32, 0.4), (0.08, 0.06, 0.04), "led", 0.0)
    p.build()


def pavilion():
    p = lib.Part("Pavilion")
    turned(p, [(0, 4.2), (0.3, 4.2), (0.36, 4.1), (0.36, 0.0)], "townstone", seg=8)
    for k in range(8):
        a, b = math.tau * k / 8, math.tau * (k + 1) / 8
        x, z = math.cos(a) * 3.6, math.sin(a) * 3.6
        x2, z2 = math.cos(b) * 3.6, math.sin(b) * 3.6
        p.cyl((x, 1.85, z), 0.13, 3.0, "trim", seg=10)
        p.rod((x, 3.2, z), (x2, 3.2, z2), 0.12, "trim", 8, 0.0)
        if k not in (1, 5):
            for h in (0.75, 1.2):
                p.rod((x, h, z), (x2, h, z2), 0.05, "trim", 6, 0.0)
            p.rod(((x + x2) * 0.44, 0.78, (z + z2) * 0.44), ((x * 0.8 + x2 * 0.2) * 0.88, 0.78, (z * 0.8 + z2 * 0.2) * 0.88), 0.16, "wood", 6, 0.0)
    turned(p, [(3.25, 4.5), (3.45, 4.5), (4.7, 2.0), (5.3, 0.5), (5.45, 0.0)], "harborcoral", seg=8)
    turned(p, [(5.3, 0.0), (5.4, 0.28), (5.7, 0.28), (5.95, 0.0)], "damper", seg=12)
    p.build()


def lighthouse():
    p = lib.Part("Lighthouse")
    turned(p, [(0, 4.4), (0.9, 4.2), (1.1, 3.9), (1.1, 0)], "concrete", seg=20)
    edges = [(1.1 + k * 3.2, 2.9 - k * 0.22) for k in range(6)]
    for k in range(5):
        (y0, r0), (y1, r1) = edges[k], edges[k + 1]
        turned(p, [(y0, r0), (y1, r1)], "white" if k % 2 else "harborcoral", seg=28)
    turned(p, [(17.0, 1.85), (17.3, 2.6), (17.6, 2.6), (17.6, 0)], "trim", seg=28)
    for k in range(12):
        a = math.tau * k / 12
        p.rod((math.cos(a) * 2.45, 17.6, math.sin(a) * 2.45), (math.cos(a) * 2.45, 18.6, math.sin(a) * 2.45), 0.04, "ink", 6, 0.0)
    ring = [(math.cos(math.tau * k / 24) * 2.45, 18.6, math.sin(math.tau * k / 24) * 2.45) for k in range(25)]
    p.tube(ring, 0.05, "ink", 6)
    turned(p, [(17.6, 1.35), (20.0, 1.35)], "glass", seg=12)
    turned(p, [(19.9, 1.75), (20.2, 1.75), (21.3, 0.5), (21.6, 0.3), (21.9, 0.0)], "harborcoral", seg=20)
    p.rod((0, 21.6, 0), (0, 23.2, 0), 0.05, "steel", 6, 0.0)
    p.box((0, 2.2, 2.75), (1.2, 2.2, 0.5), "wood", 0.05)
    for k, y in enumerate((6.0, 10.4, 14.6)):
        p.box((0, y, 2.62 - k * 0.32), (0.7, 1.0, 0.35), "townglass", 0.05)
    p.build()
    q = lib.Part("LighthouseLamp", origin=(0, 18.8, 0))
    q.cyl((0, 18.8, 0), 0.55, 1.5, "light", seg=14)
    q.box((0, 18.8, -0.62), (0.9, 1.3, 0.12), "steel", 0.02)
    q.build()


def turbine():
    p = lib.Part("TurbineTower")
    turned(p, [(0, 2.2), (0.7, 2.2), (0.7, 1.5), (12, 1.18), (24, 0.92), (33.4, 0.75), (33.4, 0)], "white", seg=20)
    p.box((0, 1.9, 1.38), (0.9, 1.9, 0.3), "steel", 0.05)
    p.box((0, 34.2, -0.6), (1.9, 1.9, 4.6), "white", 0.5, seg=4)
    p.box((0, 35.25, -2.2), (0.3, 0.3, 0.3), "rear", 0.05)
    p.build()
    q = lib.Part("TurbineRotor", origin=(0, 34.2, 2.2))
    q.merge(lib.ball(0.95), "white", lib.Matrix.Translation(Vector((0, 34.2, 2.2))))
    for k in range(3):
        a = math.tau * k / 3
        u = Vector((math.sin(a), math.cos(a), 0))
        s = Vector((math.cos(a), -math.sin(a), 0))
        blade = [(0.6, -0.35), (0.6, 0.35), (3.0, 0.95), (9.0, 0.6), (15.2, 0.14), (15.4, -0.12), (3.0, -0.5)]
        q.merge(lib.prism(blade, u, s, lib.Z, -0.12, 0.1, (0, 34.2, 2.2)), "white")
        q.merge(lib.prism([(13.2, -0.17), (13.2, 0.3), (14.2, 0.24), (14.2, -0.15)], u, s, lib.Z, -0.14, 0.12, (0, 34.2, 2.2)), "harborcoral")
    q.build()


def cooling_tower():
    p = lib.Part("CoolingTower")
    prof = []
    for k in range(13):
        t = k / 12
        y = 2.2 + 21.8 * t
        prof.append((y, 7.6 * math.sqrt(1 + ((t - 0.72) / 0.52) ** 2 * 0.72)))
    turned(p, prof + [(24.0, prof[-1][1] - 0.5), (21.0, 7.0), (20.9, 0)], "lining", seg=32)
    r0 = prof[0][1]
    for k in range(16):
        a, b = math.tau * k / 16, math.tau * (k + 0.5) / 16
        for s in (-1, 1):
            c = a + s * math.pi / 16
            p.rod((math.cos(a) * (r0 + 0.4), 0, math.sin(a) * (r0 + 0.4)), (math.cos(c) * (r0 - 0.1), 2.5, math.sin(c) * (r0 - 0.1)), 0.18, "concrete", 6, 0.0)
    turned(p, [(0, r0 + 0.9), (0.4, r0 + 0.9), (0.4, 0)], "concrete", seg=32)
    for t in (0.86, 0.93):
        y = 2.2 + 21.8 * t
        r = 7.6 * math.sqrt(1 + ((t - 0.72) / 0.52) ** 2 * 0.72) + 0.06
        turned(p, [(y - 0.5, r - 0.3), (y - 0.5, r), (y + 0.5, r + 0.02), (y + 0.5, r - 0.3)], "harborcoral", seg=32)
    p.build()


def gas_station():
    p = lib.Part("GasStation")
    p.box((0, 0.08, 0), (16, 0.16, 20), "concrete", 0.04)
    p.box((0, 5.0, 4.0), (13, 0.8, 9.5), "trim", 0.2)
    p.box((0, 5.0, 4.0), (13.12, 0.26, 9.62), "harborcoral", 0.08)
    for x in (-4.0, 4.0):
        p.box((x, 0.28, 4.0), (1.5, 0.26, 6.2), "trim", 0.1)
        for z in (1.6, 6.4):
            p.cyl((x, 2.6, z), 0.2, 4.6, "trim", seg=14)
        for z in (3.0, 5.0):
            p.box((x, 1.25, z), (0.8, 1.9, 0.6), "harborcoral", 0.12, seg=3)
            for s in (-1, 1):
                p.box((x + s * 0.41, 1.62, z), (0.05, 0.5, 0.42), "ink", 0.02)
                p.box((x + s * 0.42, 1.66, z), (0.05, 0.2, 0.3), "led", 0.0)
            p.tube([(x + 0.3, 1.9, z + 0.32), (x + 0.45, 1.3, z + 0.5), (x + 0.3, 0.8, z + 0.42), (x + 0.42, 1.2, z + 0.34)], 0.035, "ink", 6)
    p.box((0, 1.9, -6.6), (12, 3.5, 5.4), "cream", 0.12)                        # Kiosk
    p.box((0, 3.8, -6.6), (12.8, 0.4, 6.2), "harborcoral", 0.12)
    p.box((-1.4, 1.75, -3.86), (7.6, 2.1, 0.14), "townglass", 0.03)
    for x in (-5.2, -2.7, -0.2, 2.4):
        p.box((x, 1.75, -3.8), (0.1, 2.2, 0.16), "trim", 0.0)
    p.box((4.4, 1.5, -3.86), (1.5, 2.7, 0.16), "wood", 0.03)
    p.box((-6.8, 3.4, 8.6), (0.35, 6.8, 0.35), "steel", 0.05)                   # Preismast
    p.box((-6.8, 5.6, 8.6), (2.6, 3.0, 0.5), "trim", 0.15, seg=3)
    p.build()


def arch():
    """Felsbogen aus Sandstein: ein dicker, unregelmäßiger Bogen in waagerechten Schichten. 15 m lichte Weite."""
    p = lib.Part("RockArch")
    rnd = random.Random(12)
    bm = bmesh.new()
    seg, steps = 14, 34
    bumps = [rnd.uniform(-1, 1) for _ in range(steps * seg)]
    rings = []
    for i in range(steps + 1):
        t = i / steps
        a = math.pi * (1.0 - t)
        foot = abs(math.cos(a))                                              # 1 am Fuß, 0 im Scheitel
        path = Vector((math.cos(a) * 12.6, max(0.0, math.sin(a)) ** 0.72 * 11.6 - 2.0 * foot ** 6, 0.5 * math.sin(t * 9.0)))
        d = Vector((math.sin(a) * 12.6, math.cos(a) * 9.0 * (1 if foot < 0.97 else 6.0), 0)).normalized()
        side = Vector((-d.y, d.x, 0))
        rx = 2.3 + 2.4 * foot ** 2.2 + 0.5 * math.sin(t * 13.0)
        rz = 2.9 + 1.9 * foot ** 2.0 + 0.4 * math.sin(t * 8.0 + 1.0)
        ring = []
        for k in range(seg):
            u = math.tau * k / seg
            j = 1.0 + 0.10 * bumps[(i % steps) * seg + k]
            ring.append(bm.verts.new(path + side * math.cos(u) * rx * j + Vector((0, 0, math.sin(u) * rz * j))))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    layers = [-0.6, 1.1, 2.0, 3.8, 4.6, 6.6, 7.5, 9.6, 10.5, 12.0, 12.9]
    for y in layers:                                                         # Gesteinsschichten
        lib.slice_at(bm, lib.Y, y)
    tones = ("redrock", "sandstone", "redrock2", "sandstone")
    for f in bm.faces:
        y = f.calc_center_median().y
        f.material_index = lib.MATS.index(tones[sum(1 for q in layers if y > q) % 4])
    p.merge(bm)
    for x, z, r in ((-17.4, 4.6, 1.7), (17.8, -4.2, 1.4), (-16.6, -4.8, 1.0), (16.4, 5.4, 0.9)):
        bm = lib.ball(r)
        for v in bm.verts:
            v.co *= rnd.uniform(0.85, 1.1)
            v.co.y *= 0.75
        p.merge(bm, "redrock", lib.Matrix.Translation(Vector((x, r * 0.3, z))))
    p.build(28.0)


def park_fly():
    """Parkdeck mit Rampe: „Park & Fly“ wörtlich genommen. Auffahrt bei +Z, Absprung bei -Z."""
    p = lib.Part("ParkFly")
    ramp = [(9.0, 0.0), (9.0, 0.04), (-6.0, 2.55), (-9.0, 2.9), (-9.0, 2.45), (-6.0, 2.1), (6.4, 0.0)]
    p.merge(lib.prism(ramp, lib.Z, lib.Y, lib.X, -5.0, 5.0), "concrete")
    for s in (-1, 1):
        kerb = [(8.6, 0.0), (8.6, 0.34), (-6.0, 2.85), (-9.05, 3.2), (-9.05, 2.4), (-6.0, 2.05)]
        p.merge(lib.prism(kerb, lib.Z, lib.Y, lib.X, s * 5.0 - 0.2, s * 5.0 + 0.2), "damper")
        for z, y in ((-8.4, 2.5), (-4.6, 1.95), (-0.6, 1.3)):
            p.cyl((s * 4.4, y * 0.5 - 0.4, z), 0.28, y + 0.9, "townstone", seg=12)
        p.rod((s * 4.4, 0.1, -8.4), (s * 4.4, 1.8, -4.6), 0.1, "steel", 8, 0.0)
        p.rod((s * 4.4, 0.1, -4.6), (s * 4.4, 1.2, -0.8), 0.1, "steel", 8, 0.0)
    p.build()                                                                   # Pfeile: Leuchtpfeile aus build_jump.py


def solar():
    p = lib.Part("SolarPanel")
    for x in (-1.9, 1.9):
        p.cyl((x, 0.7, 0), 0.09, 1.8, "steel", seg=8, r=0.0)
    p.box((0, 1.6, 0), (6.0, 0.1, 3.0), "steel", 0.02, rot=(math.radians(28), 0, 0), seg=1)
    for i in range(3):
        p.box((-1.96 + i * 1.96, 1.67, 0.03), (1.84, 0.06, 2.8), "solar", 0.01, rot=(math.radians(28), 0, 0), seg=1)
    p.build()


def lantern():
    p = lib.Part("Lantern")
    turned(p, [(0, 0.2), (0.25, 0.2), (0.4, 0.09), (3.1, 0.06), (3.15, 0.16), (3.2, 0.16), (3.2, 0)], "ink", seg=8)
    turned(p, [(3.2, 0.16), (3.65, 0.24), (3.65, 0)], "light", seg=6)
    turned(p, [(3.65, 0.32), (3.72, 0.32), (3.95, 0.08), (4.05, 0.0)], "ink", seg=6)
    p.build()


def bench():
    p = lib.Part("Bench")
    for k in range(3):
        p.box((0, 0.46, -0.17 + k * 0.17), (1.8, 0.05, 0.14), "wood", 0.015, seg=1)
        p.box((0, 0.66 + k * 0.15, -0.28 - k * 0.03), (1.8, 0.12, 0.05), "wood", 0.015, seg=1)
    for s in (-1, 1):
        p.box((s * 0.72, 0.22, 0.0), (0.08, 0.44, 0.44), "ink", 0.02, seg=1)
        p.box((s * 0.72, 0.72, -0.3), (0.08, 0.6, 0.06), "ink", 0.02, seg=1)
    p.build()


def telescope():
    p = lib.Part("Telescope")
    p.cyl((0, 0.55, 0), 0.09, 1.1, "steel", seg=10)
    p.cyl((0, 0.06, 0), 0.32, 0.12, "steel", seg=14)
    p.box((0, 1.2, 0), (0.34, 0.24, 0.3), "harborcoral", 0.06)
    p.rod((0, 1.36, 0.4), (0, 1.5, -0.46), 0.13, "harborcoral", 14)
    p.rod((0, 1.48, -0.42), (0, 1.515, -0.62), 0.16, "ink", 14)
    p.build()


def billboard():
    p = lib.Part("Billboard")
    for x in (-3.0, 3.0):
        p.rod((x, -1.0, -0.2), (x, 5.6, -0.2), 0.14, "wood", 10, 0.0)
        p.rod((x, -0.6, -2.0), (x, 3.6, -0.3), 0.09, "wood", 8, 0.0)
    p.box((0, 4.0, 0), (8.4, 3.6, 0.18), "trim", 0.05)
    p.box((0, 4.0, 0.08), (8.0, 3.2, 0.08), "cream", 0.03)
    p.box((0, 2.05, 0.35), (8.0, 0.1, 0.7), "wood", 0.02, seg=1)
    for x in (-2.4, 0, 2.4):
        p.rod((x, 5.75, 0.0), (x, 6.0, 0.75), 0.03, "ink", 6, 0.0)
        p.box((x, 5.95, 0.8), (0.5, 0.12, 0.24), "ink", 0.03, seg=1)
    p.build()


townhall()
fountain()
pavilion()
lighthouse()
turbine()
cooling_tower()
gas_station()
arch()
park_fly()
solar()
lantern()
bench()
telescope()
billboard()
result = stage.finish()
print("TOWN", result["total"], result["tris"])
