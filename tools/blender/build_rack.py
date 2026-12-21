"""Das 42-HE-Rack und sein abgeklebter Platz auf dem Boden.

Ergebnis: assets/models/rack.glb. Maße und Höheneinheiten müssen zu building/rack/rack.gd passen
(WIDTH, DEPTH, BASE, HEIGHT, RackModel.UNIT_HEIGHT). Ursprung ist die Mitte am Boden, die Vorderseite
zeigt nach +Z. Eingebaute Server liegen mit ihrer Blende bei z = 0,46; ihre Ohren sitzen auf den
Lochschienen (RAIL_Z).

    blender -b --factory-startup -P tools/blender/build_rack.py
"""

import importlib
import math
import os
import sys

from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from swf_lib import X, Y, Z, cut
from tech_parts import Model, block, rect, slab

WIDTH, DEPTH, BASE = 0.62, 1.0, 0.09
UNITS, UNIT = 42, 0.04445
HEIGHT = BASE + UNITS * UNIT + 0.07
TOP = BASE + UNITS * UNIT     # Oberkante der obersten HE
RAIL_Z = 0.4235               # Vorderseite der Lochschienen, direkt hinter den Ohren der Server
RAIL_IN = 0.2255              # Innenkante der Lochschienen: Server passen dazwischen, ihre Ohren nicht


def frame():
    p = Model("RackFrame")
    hx, hz = WIDTH / 2, DEPTH / 2
    base(p, hx, hz)
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(p, sx, sz, hx, hz)
        rail(p, sx)
        side_panel(p, sx, hx)
    head(p, hx, hz)
    back(p, hx, hz)
    p.build()


def base(p, hx, hz):
    ob = block((WIDTH, BASE - 0.026, DEPTH), "frame", (0, (BASE + 0.026) / 2, 0), 0.014)
    for z in (hz, -hz):                                                        # Lüftungsschlitze im Sockel
        for k in range(7):
            cut(ob, slab(rect(-0.18 + k * 0.06, 0.058, 0.044, 0.014), "rack_dark", X, Y, Z, z - 0.012, z + 0.012, 0.0069, 3), "DIFFERENCE")
    p.skin([ob])
    p.box((0, BASE - 0.0005, 0.03), (0.50, 0.003, 0.80), "rack_dark", 0.0)
    for sx in (-1, 1):                                                         # Stellfüße
        for sz in (-1, 1):
            c = (sx * 0.25, 0, sz * 0.42)
            p.turned([(0.0, 0.0), (0.0, 0.034), (0.012, 0.036), (0.018, 0.030), (0.022, 0.014), (0.022, 0.0)], "ink", c, "y", 18)
            p.cyl((c[0], 0.028, c[2]), 0.020, 0.012, "steel", "y", seg=6, r=0.0)


def post(p, sx, sz, hx, hz):
    """Eckprofil mit Nut in beiden Außenflächen."""
    w, n, d = 0.050, 0.007, 0.005
    prof = [(0, 0), (w, 0), (w, w / 2 - n), (w - d, w / 2 - n), (w - d, w / 2 + n), (w, w / 2 + n), (w, w), (w / 2 + n, w), (w / 2 + n, w - d),
            (w / 2 - n, w - d), (w / 2 - n, w), (0, w)]
    radii = [0.004, 0.004, 0, 0, 0, 0, 0.013, 0, 0, 0, 0, 0.004]
    pts = [(sx * (hx - w + a), sz * (hz - w + b)) for a, b in prof]
    ob = slab(pts, "frame", X, Z, Y, BASE - 0.012, HEIGHT - 0.030, radii, 4)
    p.skin([ob])


def rail(p, sx):
    """19-Zoll-Lochschiene vorn: drei Löcher je HE, dazu eine Skala, jede fünfte HE länger."""
    mid, h = (BASE + TOP) / 2, TOP - BASE
    outer = 0.2625
    p.box((sx * (RAIL_IN + outer) / 2, mid, RAIL_Z - 0.004), (outer - RAIL_IN, h, 0.008), "engine", 0.0025, seg=1)
    p.box((sx * (outer - 0.004), mid, RAIL_Z - 0.030), (0.008, h, 0.060), "engine", 0.0)
    holes, marks = [], []
    for u in range(UNITS):
        y = BASE + u * UNIT
        holes += [(sx * 0.2325, y + f * UNIT, 0.0074, 0.0074) for f in (0.17, 0.5, 0.83)]
        big = u % 5 == 0
        w = 0.0150 if big else 0.0080
        marks.append((sx * (0.2590 - w / 2), y + 0.0012, w, 0.0034 if big else 0.0018))
    with p.on("+z", (0, 0, RAIL_Z)) as q:
        q.quads(holes, "ink", 0.0004)
        q.quads(marks, "white", 0.0004)
    # hintere Schiene und Tiefenstreben
    p.box((sx * 0.2440, mid, -0.330), (0.036, h, 0.008), "engine", 0.0)
    p.box((sx * 0.2580, mid, -0.316), (0.008, h, 0.036), "engine", 0.0)
    for y in (BASE + 0.10, mid, TOP - 0.10):
        p.box((sx * 0.2690, y, 0.045), (0.012, 0.045, 0.760), "steel", 0.003, seg=1)
        p.box((sx * 0.2660, y, RAIL_Z - 0.030), (0.010, 0.040, 0.050), "frame", 0.0)


def side_panel(p, sx, hx):
    y0, y1 = BASE - 0.008, TOP + 0.012                                         # greift in Sockel und Kopf: kein Lichtspalt
    mid, h = (y0 + y1) / 2, y1 - y0
    p.box((sx * (hx - 0.0150), mid, 0), (0.0120, h, DEPTH - 0.094), "frame", 0.005, seg=1)
    # aufgesetztes Feld mit Schlitzen und Drehriegeln
    ob = block((0.0080, h - 0.10, DEPTH - 0.20), "frame", (sx * (hx - 0.0090), mid, 0), 0.0035)
    p.skin([ob])
    with p.on("+x" if sx > 0 else "-x", (sx * (hx - 0.0050), 0, 0)) as q:
        for y in (HEIGHT - 0.22, BASE + 0.14):
            q.quads([(-0.24 + k * 0.04, y, 0.014, 0.090) for k in range(13)], "rack_dark", 0.0004)
        for x in (-0.345, 0.345):
            for y in (HEIGHT - 0.22, mid, BASE + 0.14):
                q.cyl((x, y, 0.0014), 0.014, 0.0030, "engine", "z", seg=14, r=0.0)
                q.quads([(x, y, 0.018, 0.0040)], "ink", 0.0032)


def head(p, hx, hz):
    h = HEIGHT - TOP - 0.003
    p.box((0, HEIGHT - h / 2, 0), (WIDTH, h, DEPTH - 0.006), "frame", 0.018, seg=3)
    with p.on("+z", (0, HEIGHT - 0.0345, hz - 0.003)) as q:                     # Typenschild, daneben die Statusleuchte
        q.plate(rect(0, 0, 0.250, 0.046), "white", -0.002, 0.0030, r=0.010)
        q.screw(-0.112, 0, 0.0045, "engine", 0.0030, 0.0008)
        q.screw(0.112, 0, 0.0045, "engine", 0.0030, 0.0008)
        q.torus((hx - 0.060, 0, 0.0010), 0.0150, 0.0030, "engine", seg=18, sides=6)
        q.cyl((hx - 0.060, 0, 0.0005), 0.0140, 0.0010, "ink", "z", seg=18, r=0.0)
        for k in range(3):
            q.quads([(-hx + 0.050 + k * 0.016, 0, 0.0070, 0.030)], "rack_dark", 0.0004)
    with p.on("+y", (0, HEIGHT, 0)) as q:                                      # Dachlüfter und Kabeldurchlass
        for x in (-0.13, 0.13):
            q.cyl((x, -0.10, 0.0004), 0.095, 0.0010, "ink", "z", seg=24, r=0.0)
            for r in (0.095, 0.050):
                q.torus((x, -0.10, 0.0010), r, 0.0035, "engine", seg=24, sides=4)
            for outline in tech.blades(0.088, 0.022, 5, 0.6, x, -0.10, 3):
                q.ink(outline, "rack_dark", 3)
        q.ink(rect(0, 0.33, 0.30, 0.070), "ink", r=0.030)


def back(p, hx, hz):
    mid, h = (BASE + TOP) / 2, TOP - BASE
    p.box((0, mid, -hz + 0.022), (WIDTH - 0.08, h + 0.020, 0.014), "frame", 0.004, seg=1)
    with p.on("-z", (0, mid, -hz + 0.015)) as q:                                # Lochblech der Rücktür
        q.quads([(x * 0.115, (k - 11.5) * 0.072, 0.088, 0.034) for k in range(24) for x in (-2, -1, 0, 1, 2)][0:120:2], "ink", 0.0004)
        q.box((0.215, 0, 0.004), (0.020, 0.140, 0.014), "steel", 0.005, seg=1)
    # Steckerleiste links (von vorn gesehen) und drei Kabel rechts, hinter den Servern sichtbar
    x, z = -0.195, -hz + 0.046
    p.box((x, mid, z), (0.050, h - 0.18, 0.036), "white", 0.009, seg=2)
    with p.on("+z", (x, mid, z + 0.018)) as q:
        for k in range(12):
            y = -0.72 + k * 0.124
            q.cyl((0, y, 0.0004), 0.0165, 0.0012, "lining", "z", seg=12, r=0.0)
            q.quads([(-0.0065, y, 0.0050, 0.0050), (0.0065, y, 0.0050, 0.0050)], "ink", 0.0014)
        q.box((0, 0.808, 0.0010), (0.022, 0.030, 0.006), "rear", 0.002, seg=1)
    for k, mat in enumerate(("paint", "spring", "damper")):
        cx = 0.170 + k * 0.026
        path = [(cx + 0.007 * math.sin(i * 0.9 + k * 2.1), BASE + (TOP - BASE) * i / 12, z + 0.004 + 0.006 * math.cos(i * 0.7 + k)) for i in range(13)]
        p.tube(path, 0.0095, mat, seg=6)
    for y in (0.42, 0.88, 1.34, 1.78):                                         # Klettbänder
        p.box((0.196, y, z + 0.004), (0.090, 0.022, 0.036), "ink", 0.009, seg=1)


def lights():
    """Leuchten als eigene Teile: Farbe und Blinken steuert building/rack/rack.gd."""
    s = Model("StatusLed")
    s.turned([(-0.002, 0.0), (-0.002, 0.0118), (0.002, 0.0112), (0.0045, 0.0078), (0.0055, 0.0)], "led", seg=16)
    s.build()
    g = Model("GpuLed")
    g.box((0, 0, 0), (0.0092, 0.0100, 0.0024), "led", 0.0010, seg=1)
    g.build()


def spot():
    """Abgeklebter Platz: vier Streifen Klebeband mit Risskanten und Kreuze für die Füße."""
    p = Model("RackSpot")
    a, b, w = (WIDTH + 0.16) / 2, (DEPTH + 0.16) / 2, 0.036
    y0 = 0.0112                                                                # knapp über dem Estrich (Oberkante 0,01)
    strips = [((0, b), 2 * a + 0.16, 0.0, 0), ((0, -b), 2 * a + 0.13, 0.012, 1), ((a, 0), 2 * b + 0.15, math.pi / 2 + 0.006, 2), ((-a, 0), 2 * b + 0.12, math.pi / 2 - 0.005, 3)]
    for sx in (-1, 1):
        for sz in (-1, 1):
            c = (sx * 0.25, sz * 0.42)
            strips += [(c, 0.11, 0.78, 4), (c, 0.11, 0.78 + math.pi / 2, 5)]
    for (x, z), length, turn, i in strips:
        half = w if i < 4 else 0.011
        tear = 0.012 if i < 4 else 0.004
        ends = [[(length / 2 + tear * (k % 2) - tear / 2, -half + 2 * half * k / 5) for k in range(6)]]
        ends.append([(-u, -v) for u, v in ends[0]])
        with p.placed(Matrix.Translation((x, y0 + i * 0.0004, z)) @ Matrix.Rotation(turn, 4, "Y") @ tech.face("+y", (0, 0, 0))) as q:
            q.plate(ends[0] + ends[1], "tape", 0.0, 0.0016)
    p.build()


stage = lib.Stage("SWF_Rack", "rack.glb", "Rack")
frame()
lights()
spot()
tech.shelve()
result = stage.finish()
print("RACK", {k: v for k, v in result.items() if k != "parts"})
