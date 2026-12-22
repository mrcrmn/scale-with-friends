"""Gasturbinen auf Anhängern samt Zubehör: Anhänger, Rad, Lüfter, Klappe, Trommel, Stützrad, Keile, Kugelkopf
am Van, Drehstromstecker, Tankanlage mit Zapfpistole, Anschlusskasten und der Hof von „Megawatt Mike“.
Ergebnis: assets/models/turbines.glb.

Anhänger: Ursprung am Boden zwischen den Achsen, -Z ist vorn (Deichsel). Die Maße stehen auch in
vehicles/trailer/trailer.gd (Haken, Räder, Umriss) und trailer_model.gd (bewegliche Teile).

    blender -b --factory-startup -P tools/blender/build_turbines.py -- --preview <ordner>
"""

import importlib
import math
import os
import random
import sys

from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import yard_parts as yard

importlib.reload(yard)
from tech_parts import Model, circle, rect

SHELL = "ind_orange"             # Haube des Aggregats
SKIRT = "cream"                  # Streifen und Kasten unten
W = 0.93                         # halbe Breite der Haube
Y0, Y1 = 0.80, 2.02              # Unter- und Oberkante
Z0, Z1 = -1.46, 1.98             # Bug und Heck


def at(x, y, z, turn=0.0, lean=0.0, roll=0.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Y") @ Matrix.Rotation(lean, 4, "X") @ Matrix.Rotation(roll, 4, "Z")


def screws(q, pts, r=0.012, mat="steel"):
    for x, y in pts:
        q.cyl((x, y, 0.004), r, 0.010, mat, "z", seg=8, r=0.0)


def louvres(q, x, y, w, h, n, mat="frame", back="ink"):
    """Lamellen: dunkler Schacht mit schrägen Blechen davor."""
    q.plate(rect(x, y, w, h), back, -0.004, 0.002, 0.02)
    for k in range(n):
        yy = y - h / 2 + h * (k + 0.5) / n
        q.box((x, yy, 0.012), (w - 0.03, h / n * 0.62, 0.012), mat, 0.004, rot=(-0.55, 0, 0), seg=1)
    for a, b, c, d in ((x, y + h / 2, w + 0.04, 0.035), (x, y - h / 2, w + 0.04, 0.035), (x - w / 2, y, 0.035, h), (x + w / 2, y, 0.035, h)):
        q.box((a, b, 0.010), (c, d, 0.030), mat, 0.008, seg=1)


def chassis(p):
    for s in (-1, 1):
        p.box((s * 0.56, 0.60, 0.16), (0.10, 0.13, 3.62), "frame", 0.015, seg=1)
        p.rod((s * 0.56, 0.58, -1.55), (s * 0.05, 0.48, -2.62), 0.052, "frame", seg=8, r=0.0)
        # Kotflügel über beiden Rädern
        arc = [(0.80 * math.cos(a) * 1.02, 0.36 + 0.42 * math.sin(a)) for a in [math.pi * k / 14 for k in range(15)]]
        shell = arc + [(z * 0.93, 0.36 + (y - 0.36) * 0.90) for z, y in reversed(arc)]
        p.merge(lib.prism(shell, lib.Z, lib.Y, lib.X, s * 0.70 if s > 0 else -0.965, 0.965 if s > 0 else -0.70), "dark")
        for z in (-0.39, 0.39):                                                          # Schwingarme
            p.rod((s * 0.60, 0.55, z - 0.30 * (1 if z > 0 else -1)), (s * 0.66, 0.34, z), 0.035, "steel", seg=8, r=0.0)
    for z in (-1.50, -0.75, 0.0, 0.75, 1.90):
        p.box((0, 0.60, z), (1.16, 0.09, 0.09), "frame", 0.01, seg=1)
    p.box((0, 0.735, 0.26), (1.84, 0.13, 3.50), SKIRT, 0.03)                             # Pritsche
    for k in range(12):                                                                  # Warnstreifen vorn und hinten
        x = -0.84 + k * 0.153
        for z, face in ((-1.492, "-z"), (2.012, "+z")):
            with p.on(face, (0, 0.735, z)) as q:
                q.ink([(x, -0.05), (x + 0.07, -0.05), (x + 0.11, 0.05), (x + 0.04, 0.05)], "ink", 2)
    # Zugmaul mit Griff, Handbremse und Kabel zum Van
    p.box((0, 0.47, -2.66), (0.13, 0.12, 0.26), "steel", 0.03)
    p.turned([(-0.075, 0.0), (-0.075, 0.075), (0.01, 0.082), (0.045, 0.05), (0.05, 0.0)], "steel", (0, 0.475, -2.85), "y", 16)
    p.box((0, 0.55, -2.70), (0.05, 0.05, 0.24), "ind_red", 0.018, rot=(0.35, 0, 0))
    p.rod((0.09, 0.50, -2.42), (0.09, 0.80, -2.24), 0.016, "steel", seg=8, r=0.0)
    p.cyl((0.09, 0.80, -2.24), 0.024, 0.12, "ink", "y", seg=10, r=0.01)
    p.tube(yard.curve([(-0.10, 0.56, -2.30), (-0.16, 0.44, -2.55), (-0.13, 0.42, -2.78), (-0.09, 0.50, -2.92)], 5), 0.011, "ink", seg=6)
    p.cyl((-0.09, 0.50, -2.92), 0.024, 0.06, "ink", "z", seg=10, r=0.006)
    # Bühne auf der Deichsel, darauf die Kabeltrommel im Bügel
    p.box((0, 0.63, -1.90), (0.92, 0.03, 0.70), "steel", 0.006, seg=1)
    for s in (-1, 1):
        p.box((s * 0.33, 0.80, -1.92), (0.035, 0.36, 0.12), "ind_yellow", 0.012, seg=1)
        p.box((s * 0.33, 0.66, -1.92), (0.05, 0.05, 0.42), "ind_yellow", 0.012, seg=1)
    p.box((0.52, 0.66, -1.92), (0.035, 0.06, 0.70), "ind_yellow", 0.012, seg=1)
    # Werkzeugkiste auf der anderen Seite der Bühne
    p.box((-0.52, 0.76, -1.78), (0.24, 0.22, 0.40), "ind_red", 0.02)
    p.box((-0.52, 0.875, -1.78), (0.25, 0.03, 0.41), "ind_red", 0.012, seg=1)
    p.box((-0.52, 0.80, -1.988), (0.08, 0.05, 0.015), "steel", 0.004, seg=1)


def hood(p):
    """Haube: weicher Kasten mit abgeschrägtem Bug, heller Streifen, Lamellen, Klappen."""
    side = [(Z0, Y0), (Z1, Y0), (Z1, Y1 - 0.10), (Z1 - 0.10, Y1), (Z0 + 0.42, Y1), (Z0, Y1 - 0.24)]
    ob = tech.slab(side, SHELL, lib.Z, lib.Y, lib.X, -W, W, [0.05, 0.05, 0.10, 0.10, 0.14, 0.14], 5)
    tech.soften(ob, 0.045, 3)
    p.skin([ob])
    for s in (-1, 1):
        name = "+x" if s > 0 else "-x"
        with p.on(name, (s * W, 0, 0)) as q:
            m = -s                                                                       # +x schaut nach -z
            q.plate([(m * (Z0 + 0.06), 0.98), (m * (Z1 - 0.06), 0.98), (m * (Z1 - 0.06), 1.10), (m * (Z0 + 0.06), 1.10)], SKIRT, 0.0, 0.004)
            for z in (-0.52, 0.62):                                                      # Fugen der Blechfelder
                q.plate(rect(m * z, 1.42, 0.012, 1.10), "frame", 0.0, 0.003)
            screws(q, [(m * z + e, y) for z in (-0.52, 0.62) for e in (-0.05, 0.05) for y in (0.90, 1.22, 1.92)])
    with p.on("+x", (W, 0, 0)) as q:                                                      # rechts: große Lamellen, Klappe
        louvres(q, -0.05, 1.52, 0.92, 0.62, 8)
        q.plate(rect(-1.30, 1.50, 0.98, 0.70), "ind_yellow", 0.0, 0.010, 0.05)            # Tafel des Verleihers
        q.plate(rect(-1.30, 1.50, 0.92, 0.64), "white", 0.010, 0.014, 0.04)
        screws(q, [(-1.30 + a * 0.45, 1.50 + b * 0.31) for a in (-1, 1) for b in (-1, 1)])
        for y in (1.28, 1.72):
            q.box((1.36, y, 0.012), (0.06, 0.10, 0.03), "steel", 0.006, seg=1)
        q.plate(rect(1.00, 1.50, 0.66, 0.66), SHELL, 0.0, 0.012, 0.06)
        q.box((0.74, 1.50, 0.03), (0.04, 0.16, 0.03), "ink", 0.012, seg=1)
        q.plate(rect(0.55, 0.88, 0.22, 0.09), "tape", 0.004, 0.007)                       # Klebeband hält das Blech
        q.plate([(0.42, 0.84), (0.62, 0.95), (0.60, 0.99), (0.40, 0.88)], "tape", 0.007, 0.010)
    with p.on("-x", (-W, 0, 0)) as q:                                                     # links: Schaltkasten, Tank, Lamellen
        q.plate(rect(-1.00, 1.48, 0.80, 0.78), "frame", 0.0, 0.012, 0.05)
        q.plate(rect(-1.00, 1.48, 0.72, 0.70), "dark", 0.012, 0.018, 0.04)
        for k, m in enumerate(("ind_blue", "ind_yellow", "ind_lcd")):                     # Zeigerinstrumente
            q.cyl((-1.22 + k * 0.22, 1.66, 0.028), 0.092, 0.030, "steel", "z", seg=20, r=0.006)
            q.cyl((-1.22 + k * 0.22, 1.66, 0.040), 0.078, 0.012, "white" if k != 1 else "white", "z", seg=20, r=0.0)
            for t in range(7):
                a = math.radians(215 - t * 41.6)
                q.box((-1.22 + k * 0.22 + 0.062 * math.cos(a), 1.66 + 0.062 * math.sin(a), 0.0465), (0.016, 0.005, 0.001), "ink" if t < 5 else "ind_red", 0.0, rot=(0, 0, a))
        q.cyl((-1.16, 1.30, 0.030), 0.062, 0.030, "ind_yellow", "z", seg=20, r=0.008)     # Startknopf
        q.cyl((-0.98, 1.30, 0.024), 0.030, 0.020, "steel", "z", seg=14, r=0.004)          # Schlüsselschalter
        q.box((-0.98, 1.30, 0.045), (0.010, 0.042, 0.030), "chrome", 0.003, seg=1)
        q.rod((-0.98, 1.285, 0.055), (-0.965, 1.20, 0.050), 0.004, "ind_rope", seg=5, r=0.0)
        q.box((-0.955, 1.17, 0.045), (0.07, 0.05, 0.012), "ind_red", 0.006, seg=1)
        q.plate(rect(-0.80, 1.28, 0.17, 0.12), "white", 0.018, 0.020)                     # Zettel
        q.plate([(-0.90, 1.335), (-0.78, 1.36), (-0.782, 1.335), (-0.898, 1.31)], "tape", 0.020, 0.022)
        louvres(q, 0.05, 1.52, 0.92, 0.62, 8)
        q.plate(circle(1.30, 1.42, 0.17), "frame", 0.0, 0.010)                            # Tankstutzen
        q.cyl((1.30, 1.42, 0.030), 0.090, 0.050, "steel", "z", seg=20, r=0.008)
        q.cyl((1.30, 1.42, 0.054), 0.050, 0.006, "ink", "z", seg=16, r=0.0)
        q.box((1.30, 1.56, 0.055), (0.17, 0.05, 0.05), "ind_red", 0.018)                  # aufgeklappter Deckel
        q.plate([(1.22, 1.20), (1.33, 1.26), (1.30, 1.00), (1.26, 0.86), (1.24, 1.00)], "ind_rust", 0.0045, 0.006, 0.02)   # Dieselfahne
        q.plate(rect(1.62, 1.46, 0.22, 0.34), "ind_yellow", 0.0, 0.006, 0.03)
        for k in range(3):
            q.ink([(1.56 + k * 0.045, 1.34), (1.58 + k * 0.045, 1.34), (1.60 + k * 0.045, 1.44), (1.57 + k * 0.045, 1.50), (1.585 + k * 0.045, 1.40)], "ink", 11)
    # Einlass vorn: dicker Ring, dahinter dreht sich der Lüfter (eigenes Teil), Gitter davor
    c = (0, 1.40, Z0)
    p.cyl((0, 1.40, Z0 + 0.03), 0.40, 0.10, "ink", "z", seg=28, r=0.0)
    p.torus((0, 1.40, Z0 - 0.03), 0.425, 0.065, "chrome", "z", 32, 10)
    for k in range(4):
        a = math.pi * k / 4 + math.pi / 8
        p.rod((0.42 * math.cos(a), 1.40 + 0.42 * math.sin(a), Z0 - 0.115), (-0.42 * math.cos(a), 1.40 - 0.42 * math.sin(a), Z0 - 0.115), 0.009, "steel", seg=6, r=0.0)
    for r in (0.15, 0.29):
        p.torus((0, 1.40, Z0 - 0.115), r, 0.008, "steel", "z", 28, 5)
    with p.on("-z", (0, 0, Z0)) as q:
        for s in (-1, 1):
            q.box((s * 0.70, 1.62, 0.01), (0.22, 0.13, 0.05), "frame", 0.03)
            q.box((s * 0.70, 1.62, 0.036), (0.17, 0.085, 0.02), "white", 0.02)
            q.cyl((s * 0.72, 1.00, 0.012), 0.045, 0.02, "ind_red", "z", seg=14, r=0.004)  # Rückstrahler


def roof(p):
    """Auspuff mit Hitzefarben, Hebeösen, Rundumleuchte, Reservekanister."""
    x, z = 0.0, 1.30
    p.cyl((x, Y1 + 0.02, z), 0.34, 0.06, "frame", "y", seg=24, r=0.015)
    p.turned([(0.0, 0.0), (0.0, 0.30), (0.10, 0.27), (0.16, 0.225), (0.30, 0.22), (0.30, 0.0)], "steel", (x, Y1 + 0.04, z), "y", 24)
    for y0, y1, m in ((0.30, 0.44, "ind_rust"), (0.44, 0.56, "copper"), (0.56, 0.72, "steel")):
        p.turned([(y0, 0.0), (y0, 0.212), (y1, 0.212), (y1, 0.0)], m, (x, Y1 + 0.04, z), "y", 24)
    p.torus((x, Y1 + 0.76, z), 0.205, 0.026, "dark", "y", 24, 8)
    p.cyl((x, Y1 + 0.763, z), 0.190, 0.01, "ink", "y", seg=20, r=0.0)
    for y in (0.36, 0.60):
        p.torus((x, Y1 + 0.04 + y, z), 0.218, 0.010, "dark", "y", 24, 6)
    for s in (-1, 1):                                                                    # Streben und Hebeösen
        p.rod((s * 0.62, Y1, z - 0.36), (s * 0.18, Y1 + 0.50, z - 0.06), 0.014, "steel", seg=6, r=0.0)
        for zz in (-0.86, 0.70):
            p.torus((s * 0.74, Y1 + 0.045, zz), 0.050, 0.014, "ind_yellow", "x", 16, 6)
    p.box((0.0, Y1 + 0.012, -0.10), (1.20, 0.030, 1.10), "frame", 0.012, seg=1)           # Wartungsluke
    for k in range(6):
        p.box((0.0, Y1 + 0.032, -0.50 + k * 0.16), (1.06, 0.014, 0.07), "dark", 0.004, seg=1)
    for s, m in ((-1, "ind_red"), (0, "hall_teal")):                                       # Kanister, mit Gurt verzurrt
        with p.placed(at(0.58 + s * 0.20, Y1 + 0.18, 0.98 - 0.02 * s, 0.06 * s)) as q:
            q.box((0, 0, 0), (0.15, 0.32, 0.27), m, 0.035)
            q.box((0, 0.175, 0.01), (0.035, 0.05, 0.16), m, 0.015)
            q.cyl((0, 0.18, -0.10), 0.026, 0.05, "ink", "y", seg=10, r=0.005)
            for d in (-1, 1):
                q.box((d * 0.077, 0, 0), (0.006, 0.030, 0.30), m, 0.0, rot=(d * 0.85, 0, 0))
    p.tube(yard.curve([(0.24, Y1, 1.02), (0.27, Y1 + 0.33, 1.00), (0.48, Y1 + 0.365, 0.98), (0.70, Y1 + 0.33, 0.98), (0.76, Y1, 0.98)], 4), 0.012, "ind_yellow", seg=5, flat=2.0)
    p.cyl((-0.70, Y1 + 0.03, 1.72), 0.070, 0.05, "ink", "y", seg=16, r=0.01)               # Sockel der Rundumleuchte


def rear(p):
    with p.on("+z", (0, 0, Z1)) as q:
        louvres(q, 0.28, 1.50, 0.80, 0.50, 6)
        q.plate(rect(-0.48, 1.50, 0.56, 0.66), "od_plank", 0.0, 0.022, 0.02)               # Brett „nur vorübergehend“
        for k in range(1, 4):
            q.plate(rect(-0.48, 1.17 + k * 0.165, 0.55, 0.008), "wood", 0.022, 0.023)
        screws(q, [(-0.48 + a * 0.24, 1.50 + b * 0.28) for a in (-1, 1) for b in (-1, 1)], 0.014)
        for s in (-1, 1):
            q.box((s * 0.74, 0.90, 0.020), (0.26, 0.12, 0.04), "dark", 0.02)
            q.box((s * 0.80, 0.90, 0.040), (0.12, 0.085, 0.02), "rear", 0.015)
            q.box((s * 0.675, 0.90, 0.040), (0.08, 0.085, 0.02), "ind_yellow", 0.015)
        q.box((0.0, 0.90, 0.012), (0.50, 0.13, 0.02), "frame", 0.01, seg=1)
        q.plate(rect(0.0, 0.90, 0.46, 0.10), "plate", 0.022, 0.026, 0.01)
    p.box((0, 0.56, 2.02), (1.70, 0.09, 0.10), "ind_red", 0.02)                           # Unterfahrschutz
    for k in range(5):
        p.box((-0.68 + k * 0.34, 0.56, 2.071), (0.16, 0.088, 0.004), "white", 0.0)


def trailer():
    p = Model("trailer")
    chassis(p)
    hood(p)
    roof(p)
    rear(p)
    p.build()

    p = Model("trailer_wheel")                                                             # Ursprung in der Nabe, Achse X, außen +X
    p.turned([(-0.09, 0.20), (-0.10, 0.27), (-0.075, 0.312), (0.0, 0.32), (0.075, 0.312), (0.10, 0.27), (0.09, 0.20)], "tire", (0, 0, 0), "x", 28)
    p.turned([(-0.085, 0.0), (-0.085, 0.205), (0.075, 0.205), (0.060, 0.17), (0.030, 0.15), (0.030, 0.0)], "rim", (0, 0, 0), "x", 24)
    p.turned([(0.02, 0.0), (0.02, 0.060), (0.080, 0.052), (0.095, 0.0)], "ind_orange", (0, 0, 0), "x", 14)
    for k in range(5):
        a = math.tau * k / 5
        p.cyl((0.036, 0.10 * math.cos(a), 0.10 * math.sin(a)), 0.012, 0.016, "steel", "x", seg=6, r=0.0)
    for k in range(22):                                                                    # Profilrillen
        a = math.tau * k / 22
        p.box((0, 0.318 * math.cos(a), 0.318 * math.sin(a)), (0.13, 0.010, 0.014), "ink", 0.0, rot=(-a + math.pi / 2 * 0, 0, 0))
    p.build()

    p = Model("trailer_fan")                                                               # Ursprung in der Mitte, Achse Z, sichtbar von -Z
    with p.placed(Matrix.Rotation(math.pi, 4, "Y")) as q:
        q.rotor(0.385, 0.10, 11, "steel", "dark", 0.0, 0.010, 0.55)
        q.turned([(0.0, 0.0), (0.0, 0.115), (0.05, 0.105), (0.11, 0.070), (0.145, 0.0)], "ind_orange", (0, 0, 0), "z", 20)
        for k in range(9):                                                                 # Spirale auf der Nase wie am Triebwerk
            a, r = k * 0.62, 0.100 - k * 0.0105
            q.cyl((r * math.cos(a), r * math.sin(a), 0.055 + k * 0.0095), 0.018, 0.012, "white", "z", seg=8, r=0.0)
    p.build()

    p = Model("trailer_flap")                                                              # Klappe auf dem Auspuff, Ursprung am Scharnier, liegt nach -Z
    p.cyl((0, 0.012, -0.20), 0.225, 0.018, "dark", "y", seg=24, r=0.004)
    p.cyl((0, 0.012, 0.0), 0.022, 0.12, "steel", "x", seg=8, r=0.0)
    p.box((0, 0.03, -0.12), (0.05, 0.02, 0.22), "steel", 0.006, seg=1)
    p.build()

    p = Model("trailer_drum")                                                              # Kabeltrommel, Achse X
    p.turned([(-0.27, 0.0), (-0.27, 0.27), (-0.25, 0.28), (-0.23, 0.27), (-0.23, 0.11), (0.23, 0.11), (0.23, 0.27), (0.25, 0.28), (0.27, 0.27), (0.27, 0.0)], "ind_yellow", (0, 0, 0), "x", 24)
    for s in (-1, 1):
        for k in range(5):
            a = math.tau * k / 5
            p.cyl((s * 0.272, 0.18 * math.cos(a), 0.18 * math.sin(a)), 0.045, 0.006, "ink", "x", seg=14, r=0.0)
        p.cyl((s * 0.29, 0, 0), 0.040, 0.06, "steel", "x", seg=12, r=0.006)
    p.build()

    p = Model("trailer_coil")                                                              # aufgewickeltes Kabel darauf, wird mit dem Abrollen dünner
    for k in range(10):
        p.torus((-0.205 + k * 0.0455, 0, 0), 0.225, 0.024, "ind_red", "x", 22, 6)
    p.build()

    p = Model("trailer_jockey")                                                            # Stützrad, Ursprung am Boden unter der Klemme
    p.cyl((0, 0.42, 0), 0.030, 0.62, "ind_zinc", "y", seg=12, r=0.004)
    p.cyl((0, 0.10, 0.03), 0.095, 0.06, "tire", "x", seg=18, r=0.015)
    p.cyl((0, 0.10, 0.03), 0.050, 0.066, "ind_zinc", "x", seg=12, r=0.004)
    for s in (-1, 1):
        p.box((s * 0.045, 0.14, 0.015), (0.010, 0.14, 0.05), "ind_zinc", 0.003, seg=1)
    p.rod((0, 0.74, 0), (0.10, 0.76, 0), 0.011, "steel", seg=6, r=0.0)
    p.cyl((0.11, 0.79, 0), 0.016, 0.08, "ink", "y", seg=10, r=0.005)
    p.build()

    p = Model("trailer_chock")                                                             # Keil, Ursprung am Boden, die Schräge zeigt nach +Z
    p.merge(lib.prism(lib.rounded([(-0.16, 0.0), (0.12, 0.0), (0.10, 0.05), (-0.10, 0.17), (-0.16, 0.16)], 0.012), lib.Z, lib.Y, lib.X, -0.09, 0.09), "ind_yellow")
    p.box((0, 0.10, -0.17), (0.05, 0.05, 0.02), "ink", 0.006, seg=1)
    p.build()

    p = Model("trailer_needle")                                                            # Zeiger der Instrumente, Ursprung im Drehpunkt, zeigt nach +X
    p.box((0.024, 0, 0), (0.062, 0.008, 0.004), "ind_red", 0.0)
    p.cyl((0, 0, 0.002), 0.012, 0.008, "ink", "z", seg=10, r=0.0)
    p.build()

    p = Model("trailer_beacon")                                                            # Rundumleuchte, Ursprung unten
    p.turned([(0.0, 0.0), (0.0, 0.058), (0.10, 0.052), (0.125, 0.030), (0.13, 0.0)], "ind_lamp", (0, 0, 0), "y", 18)
    p.build()

    p = Model("van_ball")                                                                  # Kupplung am Van, Ursprung am Boden unter der Kugel
    p.turned([(0.40, 0.0), (0.40, 0.020), (0.425, 0.020), (0.44, 0.038), (0.462, 0.045), (0.485, 0.036), (0.498, 0.0)], "chrome", (0, 0, 0), "y", 16)
    p.tube([(0, 0.41, 0), (0, 0.355, -0.03), (0, 0.33, -0.12), (0, 0.33, -0.42)], 0.024, "steel", seg=10)
    p.box((0, 0.34, -0.42), (1.10, 0.09, 0.09), "frame", 0.015, seg=1)
    p.box((0.17, 0.36, -0.33), (0.09, 0.09, 0.05), "ink", 0.012)
    p.build()


def plugs():
    p = Model("mega_plug")                                                                 # Kontakte nach -Z, Kabel nach +Z, Ursprung in der Griffmitte unten wie PlugItem
    p.turned([(-0.155, 0.0), (-0.155, 0.040), (-0.150, 0.046), (-0.06, 0.046), (-0.055, 0.058), (-0.035, 0.058), (-0.03, 0.042), (0.055, 0.036), (0.085, 0.022), (0.10, 0.018), (0.10, 0.0)], "ind_red", (0, 0.036, 0), "z", 20)
    for k in range(5):
        a = math.tau * k / 5 + math.pi / 2
        p.cyl((0.024 * math.cos(a), 0.036 + 0.024 * math.sin(a), -0.165), 0.006, 0.03, "copper", "z", seg=8, r=0.0)
    p.turned([(-0.045, 0.0585), (-0.045, 0.062), (-0.040, 0.062), (-0.040, 0.0585)], "ink", (0, 0.036, 0), "z", 20)
    for k in range(3):
        p.torus((0, 0.036, 0.012 + k * 0.016), 0.0395, 0.004, "ink", "z", 18, 5)
    p.build()

    p = Model("fuel_nozzle")                                                               # Zapfpistole: Auslauf nach -Z, Schlauch nach +Z
    p.box((0, 0.036, 0.015), (0.040, 0.050, 0.150), "ind_orange", 0.016)
    p.rod((0, 0.044, -0.05), (0, 0.040, -0.115), 0.020, "steel", seg=12, r=0.004)
    p.tube([(0, 0.040, -0.110), (0, 0.036, -0.155), (0, 0.014, -0.205), (0, -0.010, -0.235)], 0.0135, "chrome", seg=10)
    p.tube([(0, 0.014, 0.075), (0, -0.030, 0.055), (0, -0.034, -0.01), (0, 0.012, -0.055)], 0.007, "steel", seg=6)      # Bügel
    p.box((0, -0.006, 0.008), (0.012, 0.010, 0.075), "ink", 0.004, rot=(0.12, 0, 0), seg=1)
    p.cyl((0, 0.036, 0.100), 0.021, 0.035, "steel", "z", seg=12, r=0.004)
    p.build()


def tank():
    """Tankanlage auf Kufen: liegender Tank im Rahmen, Zapfsäule mit Zählwerk, Schlauchtrommel. Vorn ist +Z."""
    p = Model("fuel_tank")
    for s in (-1, 1):
        p.box((0, 0.07, s * 0.42), (2.50, 0.14, 0.12), "frame", 0.02, seg=1)
        p.box((s * 0.72, 0.24, 0), (0.10, 0.24, 0.98), "frame", 0.015, seg=1)
    p.turned([(-1.12, 0.0), (-1.10, 0.34), (-1.02, 0.50), (-0.92, 0.54), (0.86, 0.54), (0.96, 0.50), (1.04, 0.34), (1.06, 0.0)], "cream", (0, 0.86, 0), "x", 28)
    for x in (-0.72, 0.0, 0.66):
        p.torus((x, 0.86, 0), 0.535, 0.022, "ind_red", "x", 28, 6)
    p.turned([(1.40, 0.0), (1.40, 0.16), (1.47, 0.16), (1.49, 0.12), (1.49, 0.0)], "steel", (-0.36, 0, 0), "y", 18)
    p.torus((-0.36, 1.53, 0), 0.10, 0.012, "ind_red", "y", 18, 6)
    p.tube([(0.36, 1.38, 0), (0.36, 1.75, 0), (0.36, 1.86, 0.05), (0.36, 1.84, 0.13)], 0.022, "steel", seg=8)
    with p.on("+z", (0, 0.86, 0.545)) as q:                                                # Tafel „Diesel“
        q.box((-0.30, 0.06, 0.0), (0.86, 0.34, 0.02), "white", 0.01, seg=1)
        q.plate([(-0.70, -0.09), (-0.56, -0.09), (-0.63, 0.04)], "ind_red", 0.010, 0.013, 0.01)
    p.tube(yard.curve([(-0.95, 1.18, 0.33), (-0.98, 0.70, 0.52), (-0.94, 0.40, 0.44)], 4), 0.016, "steel", seg=6)
    # Zapfsäule rechts neben dem Tank
    p.box((1.42, 0.10, 0.10), (0.66, 0.20, 0.66), "concrete", 0.03)
    p.box((1.42, 0.86, 0.10), (0.52, 1.34, 0.44), "ind_red", 0.06)
    p.box((1.42, 1.60, 0.10), (0.60, 0.16, 0.50), "cream", 0.05)
    with p.on("+z", (1.42, 0, 0.32)) as q:
        q.plate(rect(0, 1.24, 0.42, 0.32), "ink", 0.0, 0.010, 0.03)
        q.plate(rect(0, 0.72, 0.42, 0.50), "cream", 0.0, 0.006, 0.03)
        q.plate([(-0.06, 0.62), (0.06, 0.62), (0.075, 0.72), (0.0, 0.88), (-0.075, 0.72)], "ind_orange", 0.006, 0.009, 0.03)
    p.box((1.735, 1.02, 0.12), (0.10, 0.24, 0.12), "ink", 0.03)                             # Halter der Pistole
    p.rod((1.12, 0.36, 0.0), (0.90, 0.42, 0.0), 0.030, "steel", seg=8, r=0.0)
    # Bock der Schlauchtrommel, Eimer mit Sand, Lappen
    for s in (-1, 1):
        p.box((1.42 + s * 0.20, 1.86, 0.10), (0.03, 0.40, 0.10), "frame", 0.008, seg=1)
    p.turned([(0.0, 0.0), (0.0, 0.12), (0.26, 0.155), (0.26, 0.140), (0.05, 0.11), (0.05, 0.0)], "ind_red", (-1.42, 0.0, 0.42), "y", 18)
    p.cyl((-1.42, 0.20, 0.42), 0.135, 0.03, "city_sand", "y", seg=16, r=0.0)
    p.box((-0.10, 1.41, 0.12), (0.30, 0.02, 0.22), "hall_blue", 0.008, rot=(0.25, 0.4, 0), seg=1)
    p.build()

    p = Model("fuel_drum")                                                                 # Schlauchtrommel, Achse X
    p.turned([(-0.17, 0.0), (-0.17, 0.19), (-0.155, 0.20), (-0.145, 0.19), (-0.145, 0.07), (0.145, 0.07), (0.145, 0.19), (0.155, 0.20), (0.17, 0.19), (0.17, 0.0)], "ind_yellow", (0, 0, 0), "x", 22)
    p.build()
    p = Model("fuel_coil")
    for k in range(7):
        p.torus((-0.120 + k * 0.040, 0, 0), 0.155, 0.021, "ink", "x", 20, 6)
    p.build()


def feed():
    """Anschlusskasten für vier Stecker, solange das Rechenzentrum keinen eigenen hat. Vorderseite nach +X bei x = 0."""
    p = Model("feed_box")
    p.box((-0.27, 1.15, 0), (0.52, 2.10, 1.80), "hall_teal", 0.05)
    p.box((-0.24, 2.26, 0), (0.70, 0.08, 1.98), "frame", 0.02, seg=1)
    p.box((-0.27, 0.05, 0), (0.72, 0.10, 2.0), "concrete", 0.02, seg=1)
    with p.on("+x", (-0.01, 0, 0)) as q:
        for k in range(4):
            x = 0.6 - k * 0.4
            q.turned([(0.0, 0.0), (0.0, 0.13), (0.05, 0.12), (0.05, 0.085), (0.015, 0.08), (0.015, 0.0)], "ind_red", (x, 1.10, 0), "z", 20)
            for j in range(5):
                a = math.tau * j / 5 + math.pi / 2
                q.cyl((x + 0.036 * math.cos(a), 1.10 + 0.036 * math.sin(a), 0.017), 0.009, 0.004, "ink", "z", seg=8, r=0.0)
        q.plate(rect(0, 1.78, 0.60, 0.42), "ind_yellow", 0.0, 0.010, 0.04)
        tech.bolt(q, 0.0, 1.78, 0.30, "ink", 18)
    p.build()

    p = Model("feed_lamp")                                                                 # Lampe über einer Dose, Ursprung hinten, nach +X
    p.turned([(0.0, 0.0), (0.0, 0.042), (0.012, 0.042), (0.016, 0.034), (0.034, 0.026), (0.040, 0.0)], "led", (0, 0, 0), "x", 14)
    p.build()


def mike():
    """Verleih „Megawatt Mike“: Bauwagen als Büro, Schild am Mast, Zaunfeld und Kleinkram."""
    p = Model("mike_wagon")                                                                # 5,2 × 2,3 m, Tür nach +Z
    p.box((0, 1.62, 0), (5.2, 2.20, 2.30), "hall_teal", 0.06)
    p.box((0, 0.98, 0), (5.24, 0.44, 2.34), "cream", 0.03, seg=1)
    roof = [(-1.32, 0.0), (1.32, 0.0), (1.24, 0.14), (0.62, 0.36), (0.0, 0.42), (-0.62, 0.36), (-1.24, 0.14)]
    p.merge(lib.prism(lib.rounded(roof, 0.05), lib.Z, lib.Y, lib.X, -2.72, 2.72), "ind_zinc")
    p.bm.verts.ensure_lookup_table()
    top = [v for v in p.bm.verts if False]
    for v in list(p.bm.verts)[-2 * len(lib.rounded(roof, 0.05)):]:
        v.co.y += 2.70
    for s in (-1, 1):
        for z in (-0.86, 0.86):
            with p.placed(at(s * 1.75, 0.42, z, 0.0)) as q:
                q.turned([(-0.09, 0.0), (-0.09, 0.30), (-0.07, 0.40), (0.07, 0.40), (0.09, 0.30), (0.09, 0.0)], "tire", (0, 0, 0), "z", 22)
                q.cyl((0, 0, 0.09 if z > 0 else -0.09), 0.22, 0.03, "ind_red", "z", seg=18, r=0.008)
        p.box((s * 1.75, 0.46, 0), (0.12, 0.12, 1.7), "frame", 0.02, seg=1)
    with p.on("+z", (0, 0, 1.15)) as q:
        q.plate(rect(1.45, 1.64, 0.96, 2.02), "cream", 0.0, 0.030, 0.03)                    # Tür mit Bullauge
        q.plate(rect(1.45, 1.64, 0.84, 1.90), "ind_red", 0.030, 0.045, 0.03)
        q.cyl((1.45, 2.10, 0.05), 0.20, 0.03, "chrome", "z", seg=22, r=0.008)
        q.cyl((1.45, 2.10, 0.062), 0.16, 0.012, "window", "z", seg=20, r=0.0)
        q.cyl((1.13, 1.55, 0.075), 0.030, 0.06, "chrome", "z", seg=12, r=0.01)
        q.plate(rect(-0.75, 1.95, 2.10, 0.94), "cream", 0.0, 0.030, 0.03)                   # Verkaufsfenster
        q.plate(rect(-0.75, 1.95, 1.94, 0.78), "window", 0.030, 0.034)
        for x in (-1.40, -0.75, -0.10):
            q.plate(rect(x, 1.95, 0.05, 0.78), "cream", 0.034, 0.050)
        q.box((-0.75, 1.44, 0.16), (2.20, 0.05, 0.34), "wood", 0.015, seg=1)
        q.box((-1.45, 1.56, 0.16), (0.16, 0.20, 0.12), "ind_yellow", 0.03)                  # Klingel, Becher, Papierstapel
        q.turned([(1.465, 0.0), (1.465, 0.045), (1.57, 0.050), (1.57, 0.0)], "white", (-0.45, 0, 0.18), "y", 14)
        q.box((-0.05, 1.49, 0.15), (0.24, 0.05, 0.18), "white", 0.006, rot=(0, 0.2, 0), seg=1)
    awn = [(1.15, 2.52), (2.05, 2.22), (2.05, 2.19), (1.15, 2.49)]                         # Markise
    for k in range(7):
        x = -1.85 + k * 0.315
        p.merge(lib.prism(awn, lib.Z, lib.Y, lib.X, x, x + 0.315), "ind_orange" if k % 2 == 0 else "white")
    for x in (-1.80, 0.30):
        p.rod((x, 1.75, 1.15), (x, 2.22, 2.00), 0.016, "steel", seg=6, r=0.0)
    for k in range(3):                                                                     # Stufen
        p.box((1.45, 0.14 + k * 0.19, 1.78 - k * 0.24), (1.0, 0.06, 0.28), "od_plank", 0.012, seg=1)
    for s in (-1, 1):
        p.rod((1.45 + s * 0.46, 0.02, 1.92), (1.45 + s * 0.46, 0.56, 1.20), 0.035, "frame", seg=6, r=0.0)
        p.rod((1.45 + s * 0.50, 0.50, 1.24), (1.45 + s * 0.50, 1.45, 1.24), 0.018, "steel", seg=6, r=0.0)
        p.rod((1.45 + s * 0.50, 1.45, 1.24), (1.45 + s * 0.50, 0.95, 1.92), 0.018, "steel", seg=6, r=0.0)
        p.rod((1.45 + s * 0.50, 0.02, 1.92), (1.45 + s * 0.50, 0.95, 1.92), 0.018, "steel", seg=6, r=0.0)
    p.cyl((-2.0, 3.30, -0.5), 0.09, 0.62, "dark", "y", seg=12, r=0.01)                      # Ofenrohr
    p.cyl((-2.0, 3.66, -0.5), 0.15, 0.05, "dark", "y", seg=12, r2=0.03, r=0.0)
    p.box((2.30, 3.16, 0.3), (0.05, 0.62, 0.05), "steel", 0.0)                              # Funkmast mit Ente
    p.build(40.0)

    p = Model("mike_sign")                                                                 # Mast mit Tafel 3,0 × 1,3 m, Vorderseite +Z, Mitte y = 4,55
    for s in (-1, 1):
        p.rod((s * 0.95, 0.0, 0), (s * 0.95, 5.1, 0), 0.075, "ind_zinc", seg=12, r=0.0)
        p.box((s * 0.95, 0.12, 0), (0.44, 0.24, 0.44), "concrete", 0.04)
    p.box((0, 4.55, 0), (3.00, 1.30, 0.22), "ind_orange", 0.09)
    for s in (1, -1):
        with p.on("+z" if s > 0 else "-z", (0, 4.55, s * 0.11)) as q:
            q.plate(rect(0, 0, 2.76, 1.08), "ink", 0.0, 0.010, 0.10)
    zag = [(-0.10, 1.30), (0.42, 1.30), (0.16, 0.62), (0.52, 0.62), (-0.26, -0.40), (0.0, 0.34), (-0.36, 0.34)]
    p.merge(lib.prism([(x * 0.9, y * 0.9 + 5.30) for x, y in zag], lib.X, lib.Y, lib.Z, -0.09, 0.09), "ind_yellow")    # Blitz obenauf
    p.build(40.0)

    p = Model("mike_scrap")                                                                # Altes Triebwerk auf Böcken, davor ein Reifenstapel
    p.turned([(-0.95, 0.0), (-0.95, 0.30), (-0.80, 0.42), (-0.10, 0.46), (0.45, 0.36), (0.90, 0.22), (0.92, 0.0)], "ind_zinc", (0, 0.92, 0), "x", 24)
    p.turned([(-1.00, 0.30), (-0.96, 0.44), (-0.80, 0.46), (-0.84, 0.34)], "chrome", (0, 0.92, 0), "x", 24)
    p.cyl((-0.93, 0.92, 0), 0.31, 0.02, "ink", "x", seg=22, r=0.0)
    for k in range(10):
        a = math.tau * k / 10
        p.box((-0.945, 0.92 + 0.18 * math.cos(a), 0.18 * math.sin(a)), (0.012, 0.24, 0.055), "steel", 0.0, rot=(-a, 0, 0))
    p.torus((-0.05, 0.92, 0), 0.455, 0.028, "ind_rust", "x", 24, 6)
    for x in (-0.55, 0.40):
        for s in (-1, 1):
            p.rod((x - 0.10, 0.0, s * 0.42), (x, 0.56, s * 0.22), 0.040, "od_plank", seg=6, r=0.0)
        p.box((x, 0.55, 0), (0.10, 0.10, 0.70), "od_plank", 0.012, seg=1)
    for k in range(3):
        with p.placed(at(1.55 + 0.05 * (k % 2), 0.11 + k * 0.21, 0.15 - 0.04 * k)) as q:
            q.turned([(-0.10, 0.17), (-0.10, 0.28), (-0.07, 0.33), (0.07, 0.33), (0.10, 0.28), (0.10, 0.17)], "tire", (0, 0, 0), "y", 22)
    p.build()

    p = Model("mike_fence")                                                                # Zaunfeld 2,5 m aus Baustahlmatte, Pfosten links, mittig
    p.rod((-1.25, 0.0, 0), (-1.25, 1.55, 0), 0.035, "ind_rust", seg=8, r=0.0)
    yard.grid(p, (0, 0.80, 0), (1, 0, 0), (0, 1, 0), 2.46, 1.30, 13, 8, 0.008, "ind_rust")
    p.build()

    p = Model("mike_post")
    p.rod((0, 0.0, 0), (0, 1.55, 0), 0.035, "ind_rust", seg=8, r=0.0)
    p.build()

    p = Model("mike_chair")                                                                # Campingstuhl mit Zeitung und Thermoskanne: Mike ist nur kurz weg
    for s in (-1, 1):
        p.rod((s * 0.27, 0.0, 0.24), (s * 0.27, 0.62, -0.20), 0.013, "steel", seg=6, r=0.0)
        p.rod((s * 0.27, 0.0, -0.22), (s * 0.27, 0.60, 0.20), 0.013, "steel", seg=6, r=0.0)
        p.rod((s * 0.27, 0.62, -0.20), (s * 0.27, 0.98, -0.34), 0.013, "steel", seg=6, r=0.0)
        p.box((s * 0.27, 0.62, 0.0), (0.05, 0.025, 0.42), "wood", 0.010, seg=1)
    p.box((0, 0.42, 0.02), (0.50, 0.02, 0.42), "ind_blue", 0.008, rot=(0.10, 0, 0), seg=1)
    p.box((0, 0.76, -0.27), (0.50, 0.44, 0.02), "ind_blue", 0.008, rot=(-0.36, 0, 0), seg=1)
    p.box((0.02, 0.445, 0.05), (0.30, 0.012, 0.22), "white", 0.003, rot=(0.10, 0.25, 0), seg=1)
    p.cyl((0.46, 0.15, 0.10), 0.055, 0.30, "ind_red", "y", seg=14, r=0.012)
    p.cyl((0.46, 0.33, 0.10), 0.045, 0.06, "steel", "y", seg=14, r=0.010)
    p.build()


if __name__ == "__main__":
    stage = lib.Stage("SWF_Turbines", "turbines.glb", "Turbines")
    trailer()
    plugs()
    tank()
    feed()
    mike()
    tech.shelve()
    folder = None
    if "--preview" in sys.argv:                                                            # Nahaufnahmen statt einer Übersicht
        k = sys.argv.index("--preview")
        folder = sys.argv[k + 1]
        del sys.argv[k:k + 2]
    result = stage.finish()
    if folder:
        lib.tint_material()
        lib.closeups(stage, folder, {"links": ["trailer"], "teile": ["trailer_wheel", "trailer_fan", "trailer_flap", "trailer_drum", "trailer_coil", "trailer_jockey", "trailer_chock", "trailer_beacon", "van_ball"],
                                     "stecker": ["mega_plug", "fuel_nozzle"], "tank": ["fuel_tank", "fuel_drum", "fuel_coil"]}, (-0.8, 0.35, -0.6))
        lib.closeups(stage, folder, {"rechts": ["trailer"], "kasten": ["feed_box", "feed_lamp"], "mike": ["mike_wagon", "mike_chair"], "schild": ["mike_sign"], "schrott": ["mike_scrap", "mike_fence"], "tankvorn": ["fuel_tank"]},
                     (0.75, 0.35, 0.8))
    print("TURBINES", {k: v for k, v in result.items() if k != "parts"})
