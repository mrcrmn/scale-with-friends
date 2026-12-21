"""Gewerbehalle „Unit 7“ (Blender 4.2+/5.x, über das Blender-MCP oder blender -b -P).

Exportiert nach assets/models/hall.glb, Ursprung = Mitte des Hallenbodens, Tor nach +Z:
- Shell: Trapezblech, Sockel, Fensterbänder, Nebeneingang, Schildtafel; Roof: Attika, Dach, Lüfter
- Panes: Scheiben der Fensterbänder; Room: Boden, Wände, Decke; Steel: Stahlbinder; Lamps: Hallenstrahler
- Fittings: Kabeltrasse, Paletten, Feuerlöscher und Wandkram; Yard: Hof; ToLet: Schild am Hof
Maße wie in world/hall.gd (INNER, WALL, DOOR_*); Kollisionen und Texte baut das Spiel.
"""

import importlib
import math
import os
import sys

from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import swf_house as h

importlib.reload(lib)
importlib.reload(h)
from swf_house import SOFT, at, frame, plain, plate, poly, put, quad, rect, rib_line, sheet, soft, turned

HX, HZ, H = 8.0, 6.0, 5.0
W = 0.25
OX, OZ = HX + W, HZ + W
DW, DH = 2.5, 4.0                  # halbe Torbreite, Torhöhe
BAND = (3.35, 4.35)                # Fensterbänder in den Seitenwänden
FACE = OZ + 0.05                   # Vorderkante der Blechrippen: Zargen sitzen darauf
BANDS = [(-4.9, -1.9), (-1.3, 1.7), (2.3, 5.3)]    # von vorn nach hinten entlang der Wand
RACK_X = (-3.6, -1.2, 1.2, 3.6)
YARD = 8.75                        # Tiefe des Hofs bis zur Straße

FRONT = at(0, 0, OZ)
BACK = at(0, 0, -OZ, math.pi)
RIGHT = at(OX, 0, 0, math.pi * 0.5)
LEFT = at(-OX, 0, 0, -math.pi * 0.5)


def cladding(p, half, holes=()):
    """Trapezblechwand; Öffnungen (x0, x1, y0, y1) teilen das Blech in Felder."""
    xs = sorted({-half, half, *[v for q in holes for v in q[:2]]})
    for a, b in zip(xs, xs[1:]):
        y = 0.4
        for q in sorted((q for q in holes if q[0] < (a + b) * 0.5 < q[1]), key=lambda q: q[2]):
            if q[2] > y:
                sheet(p, rib_line(a, b, 0.42, 0.05), y, q[2], "sheet", "y")
            y = q[3]
        sheet(p, rib_line(a, b, 0.42, 0.05), y, H, "sheet", "y")


def base(p, a, b):
    sheet(p, [(0.0, 0.48), (0.07, 0.455), (0.09, 0.42), (0.09, 0.0)], a, b, "concrete")


def shell():
    p = lib.Part("Shell")
    door = (-DW, DW, 0.0, DH)
    side = (4.95, 6.05, 0.0, 2.2)
    office = (-6.9, -4.6, 1.05, 2.25)
    put(p, FRONT, cladding, OX, [door, side, office])
    put(p, BACK, cladding, OX)
    for xf, m in ((RIGHT, 1), (LEFT, -1)):
        put(p, xf, cladding, OZ, [(*sorted((m * a, m * b)), *BAND) for a, b in BANDS])
        for a, b in BANDS:
            put(p, xf, frame, *sorted((m * a, m * b)), *BAND, h.casing(0.1, 0.075, 0.02, -W), "trim")
        put(p, xf, base, -OZ - 0.09, OZ + 0.09)
    put(p, BACK, base, -OX - 0.09, OX + 0.09)
    for a, b in ((-OX - 0.09, -DW - 0.24), (DW + 0.24, 4.95 - 0.1), (6.05 + 0.1, OX + 0.09)):
        put(p, FRONT, base, a, b)
    # Eckprofile
    for x in (-OX, OX):
        for z in (-OZ, OZ):
            soft(p, (x, H * 0.5 + 0.2, z), (0.2, H - 0.4, 0.2), "engine", 0.02)
    # Tor: Stahlzarge mit Laibung, Warnstreifen als Rammschutz, Leuchten
    put(p, FRONT, frame, -DW, DW, 0.0, DH, [(0.0, -W), (0.0, 0.08), (0.02, 0.1), (0.2, 0.1), (0.22, 0.08), (0.22, 0.0)], "engine", bottom=False)
    for m in (-1, 1):
        x = m * (DW + 0.13)
        soft(p, (x, 0.62, OZ + 0.07), (0.24, 1.24, 0.12), "yellow", 0.02)
        for i in range(4):
            y = 0.1 + i * 0.29
            put(p, at(0, 0, OZ + 0.1315), poly, [(x - 0.1, y), (x + 0.1, y + 0.12), (x + 0.1, y + 0.25), (x - 0.1, y + 0.13)], 0.0, "ink")
        put(p, at(m * (DW + 0.75), 3.2, OZ + 0.05), h.wall_lamp, "ink", "light", 1.6)
    # Nebeneingang rechts, Bürofenster links
    put(p, at(5.5, 0, FACE), h.panel_door, 1.1, 2.2, "engine", "trim", "window", "steel", 1)
    put(p, at(5.5, 0, FACE), reveal, 1.1, 2.2)
    put(p, at(5.5, 0, OZ), porch)
    put(p, at(6.45, 1.95, OZ + 0.05), h.wall_lamp, "ink", "light", 1.0)
    put(p, at(-5.75, office[2], FACE), office_window, office[1] - office[0], office[3] - office[2])
    put(p, at(-5.75, office[2], FACE), reveal, office[1] - office[0], office[3] - office[2])
    # Schildtafel über dem Tor mit drei Schwanenhals-Strahlern
    soft(p, (0, DH + 0.5, OZ + 0.075), (5.8, 0.74, 0.09), "engine", 0.03)
    soft(p, (0, DH + 0.5, OZ + 0.1), (5.6, 0.58, 0.07), "seat", 0.025)
    for x in (-1.8, 0.0, 1.8):
        p.tube([(x, DH + 0.84, OZ + 0.1), (x, DH + 1.02, OZ + 0.16), (x, DH + 1.06, OZ + 0.36), (x, DH + 0.98, OZ + 0.5)], 0.016, "ink", seg=6)
        turn = at(x, DH + 0.95, OZ + 0.52, 0, 0.5)
        put(p, turn, turned, [(0.09, -0.07), (0.05, 0.01), (0.0, 0.03)], "ink", (0, 0, 0), 12)
        put(p, turn, turned, [(0.0, -0.08), (0.05, -0.066), (0.085, -0.068)], "light", (0, 0, 0), 10)
    # Fallrohre hinten, Zählerkasten und Klimagerät an der rechten Seite
    for x in (-OX + 0.45, OX - 0.45):
        put(p, at(x, 0, -OZ, math.pi), wall_pipe)
    put(p, RIGHT, meter_box)
    p.build(SOFT)


def reveal(p, w, t):
    """Laibung hinter der Zarge, damit neben Türblatt und Fensterflügel nichts offen steht."""
    h.jamb(p, [(-w * 0.5, 0.0), (-w * 0.5, t), (w * 0.5, t), (w * 0.5, 0.0)], -0.14, -0.02, "trim")


def porch(p):
    """Vordach und Stufe am Nebeneingang."""
    plate(p, [(0.0, 2.62), (0.75, 2.46), (0.75, 2.4), (0.0, 2.5)], -0.75, 0.75, "roof", plane="zy", bevel=0.012)
    soft(p, (0, 0.04, 0.45), (1.6, 0.08, 0.9), "concrete", 0.02)


def wall_pipe(p):
    p.tube([(0, H - 0.1, 0.12), (0, 0.2, 0.12), (0, 0.1, 0.16), (0, 0.08, 0.3)], 0.05, "steel", seg=8)
    for y in (0.7, 2.4, 4.1):
        p.cyl((0, y, 0.115), 0.064, 0.05, "steel", "y", seg=8, r=0.0)
    soft(p, (0, H - 0.12, 0.14), (0.26, 0.24, 0.22), "steel", 0.02)


def office_window(p, w, t):
    h.window(p, w, t, "window", "trim", cols=3, rows=1)
    # Jalousie, halb heruntergelassen
    for i in range(6):
        plain(p, (0, t - 0.09 - i * 0.075, -0.075), (w - 0.14, 0.045, 0.012), "trim", "yYZ")


def meter_box(p):
    """Hausanschluss und Außengerät, x läuft an der rechten Wand nach hinten."""
    soft(p, (-4.4, 1.35, 0.17), (0.9, 1.2, 0.3), "engine", 0.03)
    for x in (-4.62, -4.18):
        soft(p, (x, 1.35, 0.325), (0.4, 1.08, 0.02), "steel", 0.008)
    put(p, at(-4.4, 1.62, 0.337), poly, [(-0.1, -0.08), (0.1, -0.08), (0.0, 0.1)], 0.0, "yellow")
    for x in (-4.6, -4.2):
        p.rod((x, 0.0, 0.17), (x, 0.8, 0.17), 0.045, "steel", seg=8, r=0.0)
    p.rod((-4.4, 1.9, 0.14), (-4.4, 3.2, 0.14), 0.035, "steel", seg=8, r=0.0)
    soft(p, (0.2, 0.62, 0.45), (1.2, 0.9, 0.5), "gate", 0.04)
    turned(p, [(0.36, 0.0), (0.36, 0.02), (0.33, 0.025), (0.32, 0.004), (0.0, 0.004)], "engine", (0.0, 0.62, 0.7), 20, "z")
    for k in range(3):
        soft(p, (0.0, 0.62, 0.712), (0.62, 0.05, 0.012), "ink", 0.0, (0, 0, k * math.pi / 3))
    for x in (-0.25, 0.65):
        soft(p, (x, 0.09, 0.45), (0.1, 0.18, 0.5), "concrete", 0.01)
    p.tube([(0.7, 0.9, 0.25), (0.75, 1.1, 0.2), (0.75, 2.4, 0.14)], 0.03, "ink", seg=6)


def roof():
    p = lib.Part("Roof")
    x, z = HX + 0.5, HZ + 0.5
    y0, y1 = H - 0.12, H + 0.36
    # Attika: außen Blechkante, innen Aufkantung; Deck innerhalb
    ring = [(0.0, y0), (0.0, y1 - 0.02), (-0.02, y1), (-0.2, y1), (-0.2, H + 0.24)]
    for yaw, half, d in ((0.0, x, z), (math.pi, x, z), (math.pi * 0.5, z, x), (-math.pi * 0.5, z, x)):
        put(p, at(0, 0, 0, yaw), sheet, [(d + u, y) for u, y in ring], -half, half, "roof", "x", (0, 1, 1))
        put(p, at(0, 0, 0, yaw), sheet, [(d + 0.018, y0 + 0.12), (d + 0.018, y0 - 0.02), (d - 0.02, y0 - 0.02)], -half - 0.018, half + 0.018, "trim", "x", (0, 0, 1))
        put(p, at(0, 0, 0, yaw), sheet, [(d - 0.4, y0), (d, y0)], -half, half, "trim", "x", (0, -1, 0))
    sheet(p, [(-z, H + 0.26), (z, H + 0.26)], -x, x, "engine", "x", (0, 1, 0))
    for i in range(7):
        plain(p, (-6.9 + i * 2.3, H + 0.27, 0), (0.05, 0.03, z * 2 - 0.4), "engine", "xXY")
    # Lichtkuppeln und Lüfter
    for cx in (-4.5, 0.0, 4.5):
        soft(p, (cx, H + 0.36, 1.6), (1.7, 0.24, 1.3), "trim", 0.03)
        soft(p, (cx, H + 0.56, 1.6), (1.5, 0.24, 1.1), "window", 0.1, seg=2)
    for cx in (-6.4, 6.4):
        turned(p, [(0.3, H + 0.2), (0.3, H + 0.62), (0.42, H + 0.64), (0.4, H + 0.86), (0.22, H + 0.98), (0.0, H + 1.0)], "steel", (cx, 0, -3.6), 18)
    p.build(SOFT)


def panes():
    p = lib.Part("Panes")
    for m, xf in ((1, RIGHT), (-1, LEFT)):
        for a, b in BANDS:
            x0, x1 = sorted((m * a, m * b))
            put(p, xf, plain, ((x0 + x1) * 0.5, sum(BAND) * 0.5, -0.12), (x1 - x0, BAND[1] - BAND[0], 0.01), "glass", "zZ")
    p.build(SOFT)


# --- Innenraum --------------------------------------------------------------------------------------

def quad_up(p, x0, x1, z0, z1, y, mat):
    sheet(p, [(z0, y), (z1, y)], x0, x1, mat, "x", (0, 1, 0))


def lining(p, half, holes=(), gap=None):
    """Innenwand: unten glatte Paneele mit Stoßleiste, oben Trapezblech; gap = Toröffnung (x0, x1)."""
    xs = sorted({-half, half, *[v for q in holes for v in q[:2]], *(gap or ())})
    for a, b in zip(xs, xs[1:]):
        mid = (a + b) * 0.5
        if gap and gap[0] < mid < gap[1]:
            quad(p, a, b, DH, H, 0.0, "sheet")
            continue
        quad(p, a, b, 0.0, 2.3, 0.0, "gate")
        y = 2.3
        for q in holes:
            if q[0] < mid < q[1]:
                sheet(p, rib_line(a, b, 0.42, 0.035), y, q[2], "sheet", "y")
                y = q[3]
        sheet(p, rib_line(a, b, 0.42, 0.035), y, H, "sheet", "y")
    for a, b in ([(-half, gap[0]), (gap[1], half)] if gap else [(-half, half)]):
        sheet(p, [(0.0, 2.36), (0.05, 2.35), (0.05, 2.25), (0.0, 2.24)], a, b, "engine")
        sheet(p, [(0.0, 1.02), (0.035, 1.0), (0.035, 0.86), (0.0, 0.84)], a, b, "yellow")
        sheet(p, [(0.0, 0.2), (0.03, 0.18), (0.03, 0.0)], a, b, "engine")
        n = max(1, round((b - a) / 2.0))
        for i in range(1, n):
            plain(p, (a + (b - a) * i / n, 1.25, 0.004), (0.02, 2.0, 0.008), "groove", "xXZ")


def truss(p):
    """Fachwerkbinder quer durch die Halle: Ober- und Untergurt, Streben, Stützen in den Wänden."""
    y0, y1 = 4.5, 4.88
    for y in (y0, y1):
        soft(p, (0, y, 0), (HX * 2, 0.07, 0.11), "steel", 0.012)
    n = 16
    for i in range(n):
        x0, x1 = -HX + 0.1 + (HX * 2 - 0.2) * i / n, -HX + 0.1 + (HX * 2 - 0.2) * (i + 1) / n
        a, b = ((x0, y0, 0), (x1, y1, 0)) if i % 2 == 0 else ((x0, y1, 0), (x1, y0, 0))
        p.rod(a, b, 0.024, "steel", seg=6, r=0.0)
    for m in (-1, 1):
        x = m * (HX - 0.05)
        for z, w in ((0.0, 0.03), (-0.09, 0.02), (0.09, 0.02)):
            plain(p, (x, 2.45, z), (0.1, 4.9, w), "steel", "xXzZ")
        soft(p, (m * (HX - 0.07), 0.02, 0), (0.14, 0.04, 0.32), "engine", 0.006)
        plate(p, [(m * HX, y0 - 0.45), (m * HX, y0), (m * (HX - 0.45), y0)], -0.012, 0.012, "steel")


def room():
    p = lib.Part("Room")
    # Betonboden mit Fugen, darauf die Markierungen
    quad_up(p, -OX, OX, -OZ, OZ, 0.002, "groove")
    nx, nz, g = 4, 3, 0.008
    for i in range(nx):
        for j in range(nz):
            x0, x1 = -OX + OX * 2 * i / nx, -OX + OX * 2 * (i + 1) / nx
            z0, z1 = -OZ + OZ * 2 * j / nz, -OZ + OZ * 2 * (j + 1) / nz
            plate(p, rect(x0 + g, x1 - g, z0 + g, z1 - g), -0.01, 0.01, "sheetfloor", plane="xz", bevel=0.003)
    for z in (-HZ + 1.6, -HZ + 2.9):
        quad_up(p, -5.0, 5.0, z - 0.05, z + 0.05, 0.0125, "yellow")
    for x in (-5.0, 5.0):
        quad_up(p, x - 0.05, x + 0.05, -HZ + 1.65, -HZ + 2.85, 0.0125, "yellow")
    # Fahrspur vom Tor und schraffierte Sperrfläche vor dem Sicherungskasten
    for m in (-1, 1):
        for k in range(5):
            quad_up(p, m * 2.2 - 0.05, m * 2.2 + 0.05, 5.4 - k * 1.55 - 0.9, 5.4 - k * 1.55, 0.0125, "white")
    for k in range(6):
        z = HZ - 2.35 + k * 0.26
        put(p, at(0, 0.0125, 0, 0, -math.pi * 0.5), poly, [(HX - 0.75, -z), (HX - 0.05, -z - 0.16), (HX - 0.05, -z - 0.05), (HX - 0.75, -z + 0.11)], 0.0, "yellow")
    # Wände
    put(p, at(0, 0, HZ, math.pi), lining, HX, (), (-DW, DW))
    put(p, at(0, 0, HZ, math.pi), frame, -DW, DW, 0.0, DH, h.casing(0.12, 0.03, 0.01, -0.01), "engine", bottom=False)
    put(p, at(0, 0, -HZ), lining, HX)
    for m, yaw in ((1, -math.pi * 0.5), (-1, math.pi * 0.5)):
        wall = at(m * HX, 0, 0, yaw)
        holes = [(*sorted((-m * a, -m * b)), *BAND) for a, b in BANDS]
        put(p, wall, lining, HZ, holes)
        for q in holes:
            put(p, wall, frame, *q, h.casing(0.08, 0.05, 0.015, -0.13), "trim")
            for i in (1, 2):
                put(p, wall, plain, (q[0] + (q[1] - q[0]) * i / 3, sum(BAND) * 0.5, -0.12), (0.05, BAND[1] - BAND[0], 0.06), "trim", "xXzZ")
    # Trapezblechdecke
    sheet(p, [(z, H - 0.03 - y) for z, y in rib_line(-HZ, HZ, 0.6, 0.045)], -HX, HX, "gate", "x", (0, -1, 0))
    p.build(SOFT)


def steel():
    """Pfetten und Binder; eigenes Teil, weil sie im Spiel keinen Schatten werfen."""
    p = lib.Part("Steel")
    for x in (-6.4, -3.2, 0.0, 3.2, 6.4):
        plain(p, (x, 4.93, 0), (0.08, 0.05, HZ * 2), "steel", "xXy")
    for z in (-5.7, -2.2, 1.25, 4.9):
        put(p, at(0, 0, z), truss)
    p.build(SOFT)


def lamps():
    """Drei Hallenstrahler über den Lichtern aus world/hall.gd."""
    p = lib.Part("Lamps")
    for x in (-5.0, 0.0, 5.0):
        c = (x, 4.65, -0.5)
        turned(p, [(0.36, -0.13), (0.33, -0.06), (0.2, 0.06), (0.1, 0.09), (0.1, 0.17), (0.0, 0.18)], "engine", c, 24)
        turned(p, [(0.09, 0.05), (0.19, 0.04), (0.32, -0.07), (0.36, -0.13)], "trim", c, 24)
        turned(p, [(0.0, -0.1), (0.2, -0.095), (0.31, -0.075)], "lamp", c, 24)
        for m in (-1, 1):
            p.rod((x, 4.83, -0.5), (x + m * 0.12, 4.96, -0.5), 0.006, "ink", seg=5, r=0.0)
    p.build(SOFT)


# --- Einrichtung ---------------------------------------------------------------------------------------

def fittings():
    p = lib.Part("Fittings")
    cable_tray(p)
    for i in range(3):
        put(p, at(-HX + 1.2, 0.07 + i * 0.14, HZ - 2.4, i * 0.08), pallet)
    put(p, at(-HX + 1.1, 0.42, HZ - 2.4), carton)
    put(p, at(-HX, 0, -1.0, math.pi * 0.5), extinguisher)
    # Uhr, Verbandskasten und Schlauchrolle an den Seitenwänden
    put(p, at(HX, 1.9, -2.9, -math.pi * 0.5), clock)
    put(p, at(-HX, 1.45, 0.3, math.pi * 0.5), first_aid)
    put(p, at(HX, 1.42, 0.2, -math.pi * 0.5), hose_reel)
    # Leerrohre vom Sicherungskasten zur Decke
    for k in range(4):
        z = HZ - 1.72 + k * 0.08
        p.rod((HX - 0.045, 1.74, z), (HX - 0.045, 4.4, z), 0.016, "engine", seg=6, r=0.0)
    soft(p, (HX - 0.06, 4.4, HZ - 1.6), (0.1, 0.1, 0.4), "engine", 0.012)
    # Zettel des Vormieters (Text setzt das Spiel)
    put(p, at(HX, 1.68, HZ - 2.42, -math.pi * 0.5), note)
    # Bretter an der Wand und Verkehrshütchen in der Ecke neben dem Tor
    for i, (z, t) in enumerate(((4.75, 2.2), (4.93, 1.9), (5.08, 2.05))):
        put(p, at(-HX + 0.2 + i * 0.02, t * 0.5 + 0.02, z, 0, 0, 0.09), soft, (0, 0, 0), (0.035, t, 0.17), "wood", 0.008)
    for i in range(3):
        put(p, at(-HX + 0.42, 0.012 + i * 0.07, 5.5), cone)
    p.build(SOFT)


def cable_tray(p):
    """Gitterbahn über den Racks mit farbigen Kabeln und je einem Bündel hinunter."""
    y, z, half = 2.45, -HZ + 0.6, 4.5
    for m in (-1, 1):
        plain(p, (0, y, z + m * 0.2), (half * 2, 0.08, 0.014), "engine")
        p.rod((-half, y + 0.05, z + m * 0.2), (half, y + 0.05, z + m * 0.2), 0.009, "engine", seg=6, r=0.0)
    n = 30
    for i in range(n + 1):
        plain(p, (-half + half * 2 * i / n, y - 0.03, z), (0.03, 0.014, 0.39), "engine", "yYxX")
    for x in (-4.4, 0.0, 4.4):
        for m in (-1, 1):
            p.rod((x, y - 0.04, z + m * 0.23), (x, H - 0.03, z + m * 0.23), 0.008, "steel", seg=6, r=0.0)
        soft(p, (x, y - 0.05, z), (0.05, 0.03, 0.52), "steel", 0.006)
    for k, mat in enumerate(("paint", "spring", "ink", "damper", "pcb")):
        pts = []
        for i in range(19):
            x = -half + 0.1 + (half * 2 - 0.2) * i / 18
            pts.append((x, y + 0.008 * math.sin(i * 1.7 + k), z - 0.13 + k * 0.062 + 0.018 * math.sin(i * 0.9 + k * 2.0)))
        p.tube(pts, 0.018, mat, seg=6)
    for x in RACK_X:
        for k, mat in enumerate(("paint", "ink", "spring")):
            dx = (k - 1) * 0.05
            p.tube([(x + dx - 0.16, y + 0.01, z + 0.02), (x + dx - 0.05, y + 0.04, z + 0.02), (x + dx, y - 0.02, z + 0.03), (x + dx, 2.0, z + 0.04)], 0.014, mat, seg=6)


def pallet(p):
    """Europalette 1,2 × 0,8 m, Mitte = Ursprung (12 cm hoch)."""
    for i in range(5):
        soft(p, (0, 0.049, -0.34 + i * 0.17), (1.2, 0.022, 0.13), "wood", 0.004)
    for x in (-0.54, 0.0, 0.54):
        soft(p, (x, 0.027, 0), (0.12, 0.02, 0.8), "timber", 0.003)
        for z in (-0.33, 0.0, 0.33):
            soft(p, (x, -0.012, z), (0.12, 0.06, 0.12), "timber", 0.006)
    for z in (-0.33, 0.0, 0.33):
        soft(p, (0, -0.05, z), (1.2, 0.02, 0.1), "wood", 0.003)


def carton(p):
    soft(p, (0, 0.25, 0), (0.6, 0.5, 0.5), "card", 0.012)
    plain(p, (0, 0.25, 0), (0.06, 0.503, 0.503), "tape", "Y")
    plain(p, (0, 0.44, 0), (0.06, 0.12, 0.504), "tape", "zZ")
    for yaw, z in ((0.0, 0.252), (math.pi * 0.5, 0.302)):
        put(p, at(0, 0, 0, yaw), quad, 0.06, 0.2, 0.08, 0.2, z, "white")
        for i in range(3):
            put(p, at(0, 0, 0, yaw), quad, 0.075, 0.18 - i * 0.02, 0.165 - i * 0.03, 0.178 - i * 0.03, z + 0.002, "ink")


def extinguisher(p):
    """Feuerlöscher am Haken mit Schild darüber; Wand bei z = 0."""
    turned(p, [(0.0, 0.565), (0.075, 0.57), (0.088, 0.59), (0.088, 0.95), (0.075, 1.0), (0.035, 1.03), (0.03, 1.05), (0.0, 1.05)], "red", (0, 0, 0.2), 18)
    turned(p, [(0.0885, 0.7), (0.0885, 0.86)], "white", (0, 0, 0.2), 18)
    soft(p, (0, 1.065, 0.2), (0.05, 0.04, 0.05), "ink", 0.008)
    soft(p, (0.045, 1.095, 0.2), (0.15, 0.018, 0.026), "ink", 0.005, (0, 0, 0.2))
    p.tube([(-0.02, 1.07, 0.22), (-0.09, 1.05, 0.26), (-0.115, 0.92, 0.27), (-0.105, 0.72, 0.25)], 0.012, "ink", seg=6)
    soft(p, (0, 0.8, 0.06), (0.16, 0.05, 0.12), "steel", 0.008)
    plate(p, rect(-0.15, 0.15, 1.2, 1.5), 0.036, 0.046, "red", 0.02)
    # Flamme und Löscher als Zeichen
    plate(p, [(-0.09, 1.25), (-0.03, 1.25), (-0.025, 1.32), (-0.045, 1.36), (-0.04, 1.41), (-0.085, 1.35), (-0.1, 1.3)], 0.046, 0.049, "white")
    plate(p, rect(0.025, 0.085, 1.25, 1.39), 0.046, 0.049, "white", 0.015)
    plate(p, rect(0.0, 0.07, 1.4, 1.422), 0.046, 0.049, "white")


def clock(p):
    turned(p, [(0.212, 0.0), (0.212, 0.04), (0.197, 0.053), (0.182, 0.051), (0.178, 0.03)], "frame", (0, 0, 0), 28, "z")
    turned(p, [(0.18, 0.03), (0.0, 0.03)], "white", (0, 0, 0), 28, "z")
    for k in range(12):
        put(p, at(0, 0, 0.032, 0, 0, k * math.tau / 12), quad, -0.006, 0.006, 0.135 if k % 3 else 0.12, 0.16, 0.0, "ink")
    put(p, at(0, 0, 0.034, 0, 0, 0.9), quad, -0.008, 0.008, -0.02, 0.09, 0.0, "ink")
    put(p, at(0, 0, 0.036, 0, 0, -2.0), quad, -0.006, 0.006, -0.02, 0.14, 0.0, "ink")
    turned(p, [(0.012, 0.0), (0.012, 0.01), (0.0, 0.01)], "red", (0, 0, 0.032), 10, "z")


def first_aid(p):
    soft(p, (0, 0, 0.07), (0.36, 0.42, 0.14), "white", 0.03, seg=2)
    plate(p, rect(-0.03, 0.03, -0.1, 0.1), 0.139, 0.144, "pcb")
    plate(p, rect(-0.1, 0.1, -0.03, 0.03), 0.139, 0.1445, "pcb")
    soft(p, (0.15, 0, 0.145), (0.02, 0.07, 0.02), "steel", 0.005)


def hose_reel(p):
    """Schlauchtrommel mit Kupplung."""
    soft(p, (0, 0, 0.03), (0.62, 0.62, 0.06), "red", 0.03)
    for k in range(4):
        r = 0.25 - k * 0.028
        turned(p, [(r, 0.0), (r + 0.014, 0.012), (r + 0.014, 0.028), (r, 0.04), (r - 0.014, 0.028), (r - 0.014, 0.012)], "tape", (0, 0, 0.065 + 0.002 * k), 24, "z")
    turned(p, [(0.09, 0.0), (0.09, 0.05), (0.075, 0.06), (0.0, 0.06)], "red", (0, 0, 0.06), 16, "z")
    p.tube([(0.24, -0.06, 0.09), (0.27, -0.24, 0.1), (0.2, -0.38, 0.09), (0.14, -0.34, 0.09)], 0.016, "tape", seg=6)
    p.rod((0.14, -0.34, 0.09), (0.12, -0.22, 0.09), 0.014, "steel", seg=8, r=0.004)


def note(p):
    sheet(p, [(0.0, 0.1), (0.001, 0.0), (0.003, -0.06), (0.01, -0.1)], -0.16, 0.16, "note")
    turned(p, [(0.01, 0.002), (0.01, 0.01), (0.0, 0.013)], "red", (0, 0.085, 0.0), 8, "z")


def cone(p):
    soft(p, (0, 0.012, 0), (0.34, 0.025, 0.34), "ink", 0.006)
    turned(p, [(0.13, 0.02), (0.03, 0.46), (0.02, 0.47), (0.0, 0.47)], "blink", seg=16)
    turned(p, [(0.1065, 0.13), (0.0825, 0.235)], "white", seg=16)
    turned(p, [(0.0705, 0.29), (0.054, 0.36)], "white", seg=16)


# --- Hof und Schild --------------------------------------------------------------------------------------

def yard():
    p = lib.Part("Yard")
    x = OX + 1.5
    z0, z1 = OZ, OZ + YARD
    quad_up(p, -x, x, z0, z1, 0.014, "asphalt")
    # Bordsteine an den Seiten
    for m in (-1, 1):
        n = 6
        for i in range(n):
            a, b = z0 + (z1 - z0 - 0.6) * i / n, z0 + (z1 - z0 - 0.6) * (i + 1) / n
            soft(p, (m * (x + 0.07), 0.015, (a + b) * 0.5), (0.16, 0.07, b - a - 0.02), "concrete", 0.018)
    # Betonstreifen und Rinne vor dem Tor
    plate(p, rect(-DW - 0.5, DW + 0.5, z0, z0 + 1.1), -0.01, 0.018, "concrete", plane="xz")
    quad_up(p, -DW, DW, z0 + 0.8, z0 + 0.95, 0.0195, "ink")
    for i in range(41):
        plain(p, (-DW + DW * 2 * i / 40, 0.0215, z0 + 0.875), (0.045, 0.005, 0.15), "engine", "YxX")
    # Parkbuchten mit Querstrich, Pfeile in der Zufahrt
    for px in (-7.5, -5.0, 5.0, 7.5):
        quad_up(p, px - 0.05, px + 0.05, z0 + 0.95, z0 + 3.95, 0.0165, "white")
    for m in (-1, 1):
        quad_up(p, m * 6.25 - 1.3, m * 6.25 + 1.3, z0 + 0.95, z0 + 1.05, 0.0165, "white")
        put(p, at(m * 1.4, 0.0165, z0 + 5.6, 0.0 if m < 0 else math.pi, -math.pi * 0.5), poly,
            [(-0.08, -0.9), (0.08, -0.9), (0.08, 0.1), (0.28, 0.1), (0.0, 0.7), (-0.28, 0.1), (-0.08, 0.1)], 0.0, "white")
    # Schachtdeckel
    turned(p, [(0.36, 0.014), (0.35, 0.02), (0.3, 0.02), (0.29, 0.017), (0.0, 0.017)], "engine", (3.4, 0, z0 + 4.6), 24)
    p.build(SOFT)


def to_let():
    """Maklerschild auf zwei Pfosten, Ursprung am Boden, Vorderseite +Z; Texte setzt world/hall.gd."""
    p = lib.Part("ToLet")
    for x in (-0.55, 0.55):
        soft(p, (x, 1.16, -0.04), (0.09, 2.36, 0.07), "wood", 0.014)
        soft(p, (x, 2.36, -0.04), (0.12, 0.04, 0.1), "timber", 0.01)
        turned(p, [(0.17, 0.0), (0.13, 0.05), (0.0, 0.07)], "stain", (x, 0, -0.04), 10)
    plate(p, rect(-0.75, 0.75, 1.45, 2.36), 0.0, 0.035, "white", 0.03, bevel=0.008)
    frame(p, -0.73, 0.73, 1.47, 2.34, [(-0.03, 0.036), (-0.026, 0.046), (0.0, 0.05), (0.02, 0.046), (0.024, 0.02)], "engine")
    plate(p, rect(-0.7, 0.7, 2.13, 2.31), 0.034, 0.041, "shop")
    # Häuschen und fünf Sterne des Maklers
    plate(p, [(-0.6, 2.16), (-0.48, 2.16), (-0.48, 2.22), (-0.45, 2.22), (-0.54, 2.29), (-0.63, 2.22), (-0.6, 2.22)], 0.041, 0.045, "white")
    for i in range(5):
        poly(p, star(i * 0.14, 2.22, 0.05), 0.043, "yellow")
    p.build(SOFT)


def star(cx, cy, r):
    pts = []
    for k in range(10):
        q = r * (1.0 if k % 2 == 0 else 0.45)
        pts.append((cx + q * math.sin(-k * math.pi / 5), cy + q * math.cos(k * math.pi / 5)))
    return pts


stage = lib.Stage("SWF_Hall", "hall.glb", "Hall")
shell()
roof()
panes()
room()
steel()
lamps()
fittings()
yard()
to_let()
result = stage.finish()
print("HALL", result["total"], result["tris"])
