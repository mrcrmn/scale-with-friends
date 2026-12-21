"""Garage und Wohnhaus Nr. 42 (Blender 4.2+/5.x, über das Blender-MCP oder blender -b -P).

Baut in einer eigenen Szene „SWF_Garage“ und exportiert nach assets/models/garage.glb:
- Outside: Außenwände, Sockel, Torzarge, Leuchten; GarageRoof: Dach mit Stehfalzen, Rinne, Fallrohr
- Room: Boden, Innenwände mit Täfelung, Balkendecke, Fenster; Lamps: Deckenleuchten und Lichterkette
- Pane: Fensterscheibe (durchsichtig); Yard: Einfahrt und Weg zur Haustür
- House, HouseRoof: Wohnhaus links daneben
Dazu assets/models/roof_sign.glb: Gestell und Tafel des Firmenschilds (world/brand_sign.gd).

Ursprung = Mitte des Garagenbodens, Tor nach +Z. Die Maße gehören zu world/garage.gd (INNER,
WALL, DOOR_WIDTH); Kollisionen baut das Spiel selbst.
"""

import importlib
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import swf_house as h

importlib.reload(lib)
importlib.reload(h)
from swf_house import SOFT, at, facade, frame, plain, plate, poly, put, quad, rect, sheet, soft, turned

HX, HZ, H = 3.5, 4.0, 2.8          # halbe lichte Maße und Höhe
W = 0.2                            # Wandstärke
OX, OZ = HX + W, HZ + W
DOOR = 1.7                         # halbe Torbreite
DOOR_H = 2.3
WIN = (0.0, 1.25, 1.18, 2.12)      # Fenster in der Rückwand (x0, x1, y0, y1)
RAIL = 0.98                        # Oberkante der Täfelung

PLINTH = [(0.0, 0.3), (0.03, 0.27), (0.045, 0.24), (0.045, 0.0)]


# --- Garage außen ---------------------------------------------------------------------------

def outside():
    p = lib.Part("Outside")
    facade(p, -OX, OX, 0.0, H + 0.1, [(-DOOR, DOOR, 0.0, DOOR_H)], "wall", W, "trim", OZ)
    put(p, at(OX, 0, 0, math.pi * 0.5), facade, -OZ, OZ, 0.0, H + 0.1, [], "wall")
    back = (-WIN[1], -WIN[0], WIN[2], WIN[3])
    put(p, at(0, 0, -OZ, math.pi), facade, -OX, OX, 0.0, H + 0.1, [back], "wall", W, "trim")
    # Sockel ringsum
    for m in (-1, 1):
        a, b = sorted((m * (DOOR + 0.16), m * OX))
        put(p, at(0, 0, OZ), sheet, PLINTH, a, b + (0.045 if m > 0 else 0.0), "concrete")
    put(p, at(OX, 0, 0, math.pi * 0.5), sheet, PLINTH, -OZ - 0.045, OZ + 0.045, "concrete")
    put(p, at(0, 0, -OZ, math.pi), sheet, PLINTH, -OX - 0.045, OX, "concrete")
    # Eckbretter an den freien Ecken
    for z in (-OZ, OZ):
        soft(p, (OX - 0.07, H * 0.5 + 0.12, z - math.copysign(0.07, z)), (0.18, H - 0.25, 0.18), "trim", 0.012)
    # Torzarge und Fensterzarge
    put(p, at(0, 0, OZ), frame, -DOOR, DOOR, 0.0, DOOR_H, h.casing(0.15, 0.05, 0.018, -0.02), "trim", bottom=False)
    put(p, at(-(back[0] + back[1]) * 0.5, WIN[2], -OZ, math.pi), window_trim, WIN[1] - WIN[0], WIN[3] - WIN[2])
    # Leuchten rechts und links vom Tor
    for m in (-1, 1):
        put(p, at(m * (DOOR + 0.42), 2.02, OZ), h.wall_lamp, "ink", "light", 1.15)
    p.build(SOFT)


def window_trim(p, w, t):
    frame(p, -w * 0.5, w * 0.5, 0.0, t, h.casing(0.09), "trim")
    soft(p, (0, -0.045, 0.05), (w + 0.28, 0.07, 0.16), "trim", 0.02)


def garage_roof():
    p = lib.Part("GarageRoof")
    x0, x1, z0, z1 = -OX - 0.02, OX + 0.2, -OZ - 0.17, OZ + 0.24

    def top(z):
        return 3.04 - 0.06 * (z - z0) / (z1 - z0)

    plate(p, [(z0, H - 0.005), (z1, H - 0.005), (z1, top(z1)), (z0, top(z0))], x0, x1, "roof", plane="zy")
    # Heller Dachüberstand von unten
    sheet(p, [(z0, H - 0.008), (z1, H - 0.008)], x0, x1, "trim", "x", (0, -1, 0))
    # Stehfalze quer zur Traufe
    n = 13
    for i in range(1, n):
        x = x0 + (x1 - x0) * i / n
        plate(p, [(z0 + 0.06, top(z0) - 0.01), (z1 - 0.06, top(z1) - 0.01), (z1 - 0.06, top(z1) + 0.028), (z0 + 0.06, top(z0) + 0.028)],
              x - 0.012, x + 0.012, "roof", plane="zy")
    # Blende ringsum
    soft(p, ((x0 + x1) * 0.5, 2.895, z1 + 0.005), (x1 - x0 + 0.06, 0.27, 0.06), "trim", 0.018)
    soft(p, ((x0 + x1) * 0.5, 2.92, z0 - 0.005), (x1 - x0 + 0.06, 0.3, 0.06), "trim", 0.018)
    soft(p, (x1 + 0.005, 2.915, (z0 + z1) * 0.5), (0.06, 0.29, z1 - z0 + 0.02), "trim", 0.018)
    h.gutter(p, x0 + 0.1, x1 + 0.06, z1 + 0.035, 2.97, "steel", "x", 1.0, 0.07)
    # Fallrohr links am Haus: rechts läge sein Streifschatten quer über der ganzen Wand
    x = -OX + 0.2
    h.downpipe(p, (x, 2.92, z1 + 0.105), (x, 2.55, OZ + 0.075), 0.0, "steel", 0.038)
    p.build(SOFT)


# --- Garage innen -----------------------------------------------------------------------------

def lining(p, x0, x1, holes, spans):
    """Innenwand mit Täfelung; spans: Abschnitte, in denen unten Bretter und Leisten laufen."""
    facade(p, x0, x1, 0.0, H, holes, "wall", 0.0)
    for a, b in spans:
        sheet(p, h.groove_line(a, b), 0.05, RAIL - 0.03, "wainscot", "y")
        sheet(p, [(0.0, 0.14), (0.02, 0.135), (0.032, 0.115), (0.032, 0.0)], a, b, "trim")
        sheet(p, [(0.0, RAIL), (0.045, RAIL - 0.004), (0.05, RAIL - 0.02), (0.045, RAIL - 0.036), (0.028, RAIL - 0.05), (0.012, RAIL - 0.055)],
              a, b, "trim", "x", (0, 1, 1))


def room():
    p = lib.Part("Room")
    floor(p)
    put(p, at(0, 0, -HZ), lining, -HX, HX, [WIN], [(-HX, HX)])
    put(p, at(-HX, 0, 0, math.pi * 0.5), lining, -HZ, HZ, [], [(-HZ, HZ)])
    put(p, at(HX, 0, 0, -math.pi * 0.5), lining, -HZ, HZ, [], [(-HZ, HZ)])
    put(p, at(0, 0, HZ, math.pi), lining, -HX, HX, [(-DOOR, DOOR, 0.0, DOOR_H)], [(-HX, -DOOR - 0.13), (DOOR + 0.13, HX)])
    # Zarge des Tors innen
    put(p, at(0, 0, HZ, math.pi), frame, -DOOR, DOOR, 0.0, DOOR_H, h.casing(0.13, 0.03, 0.01, -0.01), "trim", bottom=False)
    # Decke mit Balken
    y = H - 0.015
    sheet(p, [(-HZ - 0.05, y), (HZ + 0.05, y)], -HX - 0.05, HX + 0.05, "ceiling", "x", (0, -1, 0))
    for z in (-3.2, -1.6, 0.0, 1.6, 3.2):
        plate(p, [(z - 0.055, y), (z - 0.055, y - 0.095), (z - 0.04, y - 0.11), (z + 0.04, y - 0.11), (z + 0.055, y - 0.095), (z + 0.055, y)],
              -HX, HX, "wood", plane="zy")
    # Fenster: Flügelrahmen, Sprossen, Fensterbank innen
    x0, x1, y0, y1 = WIN
    put(p, at(0, 0, -HZ), frame, x0, x1, y0, y1, h.casing(0.085, 0.03, 0.01, -0.02), "trim")
    s = 0.05
    for z, m in ((-HZ - 0.08, 1), (-HZ - 0.13, -1)):
        put(p, at((x0 + x1) * 0.5, 0, z, 0.0 if m > 0 else math.pi), frame, -(x1 - x0) * 0.5, (x1 - x0) * 0.5, y0, y1,
            [(0.0, 0.0), (-s, 0.0), (-s - 0.006, -0.025)], "trim")
    plain(p, ((x0 + x1) * 0.5, (y0 + y1) * 0.5, -HZ - 0.105), (0.04, y1 - y0 - s * 2, 0.045), "trim", "xXzZ")
    plain(p, ((x0 + x1) * 0.5, y0 + (y1 - y0) * 0.62, -HZ - 0.105), (x1 - x0 - s * 2, 0.034, 0.04), "trim", "yYzZ")
    soft(p, ((x0 + x1) * 0.5, y0 - 0.02, -HZ + 0.01), (x1 - x0 + 0.24, 0.045, 0.26), "wood", 0.016)
    curtains(p, x0, x1, y1)
    p.build(SOFT)


def curtains(p, x0, x1, y1):
    """Vorhangstange mit zwei gerafften Schals."""
    y = y1 + 0.17
    z = -HZ + 0.1
    p.rod((x0 - 0.2, y, z), (x1 + 0.2, y, z), 0.014, "timber", seg=8, r=0.0)
    for x in (x0 - 0.21, x1 + 0.21):
        turned(p, [(0.0, -0.03), (0.026, -0.015), (0.026, 0.015), (0.0, 0.03)], "timber", (x, y, z), 10, "x")
        plain(p, (x + (0.07 if x < x0 else -0.07), y, -HZ + 0.045), (0.02, 0.03, 0.1), "timber")
    for m, x in ((1, x0 - 0.13), (-1, x1 + 0.13)):
        line = []
        n = 9
        for i in range(n):
            line.append((x + m * i * 0.035, z + (0.022 if i % 2 else -0.012)))
        sheet(p, line, y1 - 0.98, y + 0.012, "spring", "y", (0, 0, 1))
        sheet(p, line, y1 - 0.98, y + 0.012, "spring", "y", (0, 0, -1))


def floor(p):
    """Betonplatten mit Dehnfugen, Ablaufrinne vor dem Tor und ein Ölfleck."""
    quad_up(p, -OX, OX, -OZ, OZ, 0.002, "stain")
    xs = [-OX, 0.0, OX]
    zs = [-OZ, -1.35, 1.25, 3.7]
    g = 0.009
    for xa, xb in zip(xs, xs[1:]):
        for za, zb in zip(zs, zs[1:]):
            plate(p, rect(xa + g, xb - g, za + g, zb - g), -0.01, 0.01, "floor", plane="xz", bevel=0.004)
    plate(p, rect(-OX, OX, 3.7 + g, 3.73), -0.01, 0.01, "floor", plane="xz")
    plate(p, rect(-OX, OX, 3.87, OZ), -0.01, 0.01, "floor", plane="xz")
    for m in (-1, 1):
        a, b = sorted((m * DOOR, m * OX))
        plate(p, rect(a, b, 3.72, 3.88), -0.01, 0.01, "floor", plane="xz")
    quad_up(p, -DOOR, DOOR, 3.73, 3.87, 0.003, "ink")
    for z in (3.735, 3.865):
        plain(p, (0, 0.007, z), (DOOR * 2, 0.014, 0.014), "engine", "YzZ")
    n = 48
    for i in range(n + 1):
        plain(p, (-DOOR + DOOR * 2 * i / n, 0.006, 3.8), (0.026, 0.012, 0.12), "engine", "YxX")
    # Ölfleck: weicher Umriss aus zwei Schwingungen
    pts = []
    for k in range(28):
        a = k * math.tau / 28
        r = 0.46 + 0.07 * math.sin(a * 3 + 0.5) + 0.04 * math.sin(a * 5 + 2.0)
        pts.append((-0.8 + r * 1.15 * math.cos(a), 1.4 + r * math.sin(a)))
    disc_up(p, pts, 0.0125, "stain")
    disc_up(p, h.disc(12, 0.07, -0.12, 1.75), 0.0125, "stain")


def quad_up(p, x0, x1, z0, z1, y, mat):
    sheet(p, [(z0, y), (z1, y)], x0, x1, mat, "x", (0, 1, 0))


def disc_up(p, pts, y, mat):
    put(p, at(0, y, 0, 0.0, -math.pi * 0.5), poly, [(x, -z) for x, z in pts], 0.0, mat)


def lamps():
    """Deckenleuchten (über den Lichtern aus world/garage.gd) und eine Lichterkette an der Rückwand."""
    p = lib.Part("Lamps")
    for x, z in ((-1.2, 0.6), (1.6, -2.4)):
        y = H - 0.12
        plate(p, [(z - 0.05, y + 0.075), (z - 0.13, y - 0.02), (z - 0.122, y - 0.027), (z - 0.045, y + 0.055),
                  (z + 0.045, y + 0.055), (z + 0.122, y - 0.027), (z + 0.13, y - 0.02), (z + 0.05, y + 0.075)], x - 0.66, x + 0.66, "gate", plane="zy")
        for m in (-1, 1):
            soft(p, (x + m * 0.62, y + 0.01, z), (0.05, 0.1, 0.09), "engine", 0.012)
            soft(p, (x + m * 0.4, y + 0.09, z), (0.12, 0.03, 0.09), "engine", 0.008)
        turned(p, [(0.0, -0.59), (0.03, -0.585), (0.036, -0.57), (0.036, 0.57), (0.03, 0.585), (0.0, 0.59)], "lamp", (x, y - 0.005, z), 14, "x")
    # Lichterkette: durchhängend von Haken zu Haken
    z = -HZ + 0.035
    hooks = [-3.42, -2.05, -0.68, 0.68, 2.05, 3.42]
    for a, b in zip(hooks, hooks[1:]):
        pts = []
        for i in range(9):
            t = i / 8
            pts.append((a + (b - a) * t, 2.62 - 0.13 * 4 * t * (1 - t), z))
        p.tube(pts, 0.006, "ink", seg=4)
        for i in (1, 3, 5, 7):
            x, y, _ = pts[i]
            turned(p, [(0.0, -0.075), (0.022, -0.06), (0.026, -0.04), (0.013, -0.012), (0.0, -0.01)], "light", (x, y, z), 8)
            p.cyl((x, y - 0.006, z), 0.013, 0.024, "ink", "y", seg=6, r=0.0)
    p.build(SOFT)


def pane():
    p = lib.Part("Pane")
    x0, x1, y0, y1 = WIN
    plain(p, ((x0 + x1) * 0.5, (y0 + y1) * 0.5, -HZ - 0.105), (x1 - x0, y1 - y0, 0.008), "glass", "zZ")
    p.build(SOFT)


# --- Vorplatz -----------------------------------------------------------------------------------

def yard():
    """Einfahrt aus sechs Betonplatten und Trittsteine zur Haustür."""
    p = lib.Part("Yard")
    g = 0.02
    z0, z1 = OZ, OZ + 11.0
    n = 4
    quad_up(p, -2.3 + g, 2.3 - g, z0, z1 - g, 0.007, "stain")
    for i in range(n):
        za, zb = z0 + (z1 - z0) * i / n, z0 + (z1 - z0) * (i + 1) / n
        for xa, xb in ((-2.3, 0.0), (0.0, 2.3)):
            plate(p, rect(xa + g, xb - g, za + (g if i else 0.0), zb - g), -0.02, 0.014, "concrete", plane="xz", bevel=0.01)
    for i, (x, z) in enumerate(((-8.2, 5.5), (-7.75, 6.25), (-7.05, 6.85), (-6.2, 7.25), (-5.3, 7.5), (-4.4, 7.65), (-3.5, 7.7), (-2.75, 7.7))):
        pts = [(x + (0.36 + 0.04 * math.sin(k * 2.1 + i)) * math.cos(k * math.tau / 9 + i), z + (0.27 + 0.03 * math.cos(k * 1.7 + i)) * math.sin(k * math.tau / 9 + i))
               for k in range(9)]
        plate(p, pts, -0.02, 0.02, "concrete", plane="xz", bevel=0.012)
    p.build(SOFT)


# --- Wohnhaus Nr. 42 ---------------------------------------------------------------------------

HC = -8.2                    # Mitte des Hauses (x)
HW, HD0, HD1 = 4.5, -5.6, 4.4
EAVE_Y = 5.2
TAN = math.tan(0.42)
OVER, VERGE = 0.45, 0.4
FLOOR2 = 2.85


def house_front(p):
    """Vorderseite: Putz in zwei Farben; Haustür, fünf Fenster, Rundfenster im Giebel."""
    low = [(-2.6, 0.95, 1.3, 1.3), (2.4, 0.95, 1.3, 1.3)]
    up = [(-2.6, 3.45, 1.2, 1.25), (0.0, 3.45, 1.2, 1.25), (2.4, 3.45, 1.2, 1.25)]
    wall_with(p, HW, low, up, [(-0.55, 0.55, 0.0, 2.15)])
    put(p, at(0, 0, 0), h.panel_door, 1.1, 2.15, "paint", "trim", "window", "damper")
    for x, y, w, t in low:
        put(p, at(x, y, 0.0), h.shutters, w, t, "paint", 0.1, 0.42)
        put(p, at(x, y, 0.0), h.flower_box, w)
    # Vordach mit Konsolen, Stufe, Leuchte, Briefkasten
    plate(p, [(0.0, 2.78), (1.0, 2.52), (1.02, 2.45), (0.0, 2.62)], -1.0, 1.0, "roof", plane="zy", bevel=0.012)
    soft(p, (0, 2.47, 0.98), (2.06, 0.1, 0.05), "trim", 0.015)
    for m in (-1, 1):
        plate(p, [(0.0, 2.6), (0.75, 2.46), (0.75, 2.4), (0.09, 1.95), (0.0, 1.95)], m * 0.82 - 0.035, m * 0.82 + 0.035, "trim", plane="zy", bevel=0.01)
    soft(p, (0, 0.05, 0.42), (1.7, 0.1, 0.84), "concrete", 0.03)
    put(p, at(-0.95, 1.95), h.wall_lamp, "ink", "light", 1.0)
    soft(p, (0.98, 1.25, 0.075), (0.34, 0.24, 0.13), "paint", 0.03)
    plate(p, rect(0.84, 1.12, 1.29, 1.31), 0.14, 0.148, "ink")
    # Fußmatte
    soft(p, (0, 0.108, 0.4), (0.8, 0.02, 0.46), "timber", 0.008)


def wall_with(p, half, low, up, doors=(), curtain="trim"):
    """Hauswand: zwei glatte Putzflächen, Gesims dazwischen. Fenster als (Mitte, Unterkante, Breite, Höhe)."""
    def holes(ws):
        return [(x - w * 0.5, x + w * 0.5, y, y + t) for x, y, w, t in ws]
    facade(p, -half, half, 0.0, FLOOR2, holes(low) + list(doors), "wall", 0.11)
    facade(p, -half, half, FLOOR2, EAVE_Y + 0.05, holes(up), "cream", 0.11)
    for x, y, w, t in [*low, *up]:
        put(p, at(x, y), h.window, w, t, "window", "trim", curtain=curtain)
    sheet(p, [(0.0, FLOOR2 + 0.13), (0.055, FLOOR2 + 0.075), (0.06, FLOOR2 + 0.06), (0.06, FLOOR2 - 0.03), (0.0, FLOOR2 - 0.07)],
          -half, half, "trim")
    xs = [-half, *[v for d in doors for v in (d[0] - 0.11, d[1] + 0.11)], half]
    for a, b in zip(xs[::2], xs[1::2]):
        # Sockel, an den Hausecken bis um die Ecke
        a, b = a - (0.055 if a == -half else 0.0), b + (0.055 if b == half else 0.0)
        sheet(p, [(0.0, 0.42), (0.04, 0.39), (0.055, 0.35), (0.055, 0.0)], a, b, "concrete")


def house():
    p = lib.Part("House")
    zc, half_d = (HD0 + HD1) * 0.5, (HD1 - HD0) * 0.5
    put(p, at(HC, 0, HD1), house_front)
    put(p, at(HC, 0, HD0, math.pi), wall_with, HW, [(-2.4, 0.95, 1.2, 1.3), (2.4, 0.95, 1.2, 1.3)], [(-2.4, 3.45, 1.2, 1.25), (2.4, 3.45, 1.2, 1.25)])
    put(p, at(HC - HW, 0, zc, -math.pi * 0.5), wall_with, half_d, [(-2.6, 0.95, 1.2, 1.3), (2.6, 0.95, 1.2, 1.3)],
        [(-2.6, 3.45, 1.2, 1.25), (2.6, 3.45, 1.2, 1.25)])
    # Rechte Seite: unten steht die Garage davor
    put(p, at(HC + HW, 0, zc, math.pi * 0.5), wall_with, half_d, [], [(-2.2, 3.45, 1.2, 1.25), (2.2, 3.45, 1.2, 1.25)])
    for z, yaw in ((HD1, 0.0), (HD0, math.pi)):
        put(p, at(HC, EAVE_Y + 0.05, z, yaw), poly, [(-HW, 0.0), (HW, 0.0), (0.0, HW * TAN)], 0.0, "cream")
        put(p, at(HC, EAVE_Y + 0.85, z + math.copysign(0.02, z), yaw), round_window)
    for x in (HC - HW, HC + HW):
        for z in (HD0, HD1):
            soft(p, (x - math.copysign(0.05, x - HC), EAVE_Y * 0.5 + 0.19, z - math.copysign(0.05, z - zc)), (0.2, EAVE_Y - 0.36, 0.2), "trim", 0.03)
    # Schild für die Hausnummer (Ziffern setzt das Spiel)
    put(p, at(HC + HW - 0.5, 2.1, HD1), number_plate)
    # Büsche am Sockel
    for x, r in ((-4.1, 0.3), (-3.55, 0.38), (-1.5, 0.3), (1.3, 0.28), (3.55, 0.36), (4.05, 0.28)):
        h.puff(p, (HC + x, r * 0.7, HD1 + 0.42), r, "grass", 2)
    p.build(SOFT)


def number_plate(p):
    plate(p, rect(-0.27, 0.27, -0.19, 0.19), 0.0, 0.035, "paint", 0.06, bevel=0.01)
    plate(p, rect(-0.235, 0.235, -0.155, 0.155), 0.03, 0.042, "white", 0.045)


def round_window(p, r=0.36):
    turned(p, [(r + 0.1, -0.02), (r + 0.1, 0.05), (r + 0.085, 0.065), (r + 0.015, 0.065), (r, 0.05), (r, 0.012)], "trim", seg=24, axis="z")
    poly(p, h.disc(24, r), 0.012, "window")
    plain(p, (0, 0, 0.026), (0.04, r * 2, 0.03), "trim", "xXZ")
    plain(p, (0, 0, 0.025), (r * 2, 0.04, 0.03), "trim", "yYZ")


def house_roof():
    p = lib.Part("HouseRoof")
    z0, z1 = HD0 - VERGE, HD1 + VERGE
    ridge = EAVE_Y + HW * TAN
    ex, ey = HW + OVER, EAVE_Y - OVER * TAN
    cos = math.cos(0.42)
    for m in (-1, 1):
        h.tiled_slope(p, (HC + m * ex, ey), (HC, ridge), z0, z1, 12, "roof", "trim", "z")
        # Traufbrett, Rinne, Fallrohre vorn und hinten
        sheet(p, [(HC + m * ex, ey + 0.17), (HC + m * (ex + 0.03), ey + 0.17), (HC + m * (ex + 0.03), ey - 0.05), (HC + m * (ex - 0.06), ey - 0.05)],
              z0, z1, "trim", "z", (m, 0, 0))
        h.gutter(p, z0 - 0.02, z1 + 0.02, HC + m * (ex + 0.03), ey + 0.1, "steel", "z", m)
        # Ortgangbretter
        d = (0.0 - m * ex, ridge - ey)
        n = math.hypot(*d)
        up = (m * abs(d[1]) / n, abs(d[0]) / n)
        a = (HC + m * ex, ey)
        board = [(a[0] - up[0] * 0.07, a[1] - up[1] * 0.07), (a[0] + up[0] * 0.22, a[1] + up[1] * 0.22),
                 (HC, ridge + 0.22 / cos), (HC, ridge - 0.07 / cos)]
        for z, s in ((z1, 1), (z0, -1)):
            plate(p, board, z - 0.01 if s > 0 else z - 0.045, z + 0.045 if s > 0 else z + 0.01, "trim")
    # Fallrohr an der linken vorderen Ecke; rechts läuft es übers Garagendach ab
    x = HC - HW
    h.downpipe(p, (x - OVER - 0.1, ey + 0.05, HD1 - 0.45), (x - 0.075, ey - 0.4, HD1 - 0.45), 0.0, "steel", 0.042, 3)
    x = HC + HW
    h.downpipe(p, (x + OVER + 0.1, ey + 0.05, HD1 - 0.45), (x + 0.075, ey - 0.4, HD1 - 0.45), 3.02, "steel", 0.042, 2)
    # First mit Kappen
    top = ridge + 0.16 / cos
    plate(p, [(HC - 0.24, top - 0.1), (HC - 0.2, top + 0.02), (HC - 0.08, top + 0.1), (HC + 0.08, top + 0.1), (HC + 0.2, top + 0.02), (HC + 0.24, top - 0.1)],
          z0 - 0.06, z1 + 0.06, "roof")
    # Schornstein
    c = (HC - 1.7, 0.0, -2.2)
    y = ridge - 1.7 * TAN
    soft(p, (c[0], y + 0.75, c[2]), (0.7, 1.9, 0.7), "concrete", 0.03)
    soft(p, (c[0], y + 1.72, c[2]), (0.88, 0.14, 0.88), "trim", 0.03)
    for dx in (-0.17, 0.17):
        turned(p, [(0.13, 1.75), (0.11, 2.08), (0.13, 2.12), (0.09, 2.14), (0.08, 2.0), (0.0, 2.0)], "roof", (c[0] + dx, y, c[2]), 14)
    p.build(SOFT)


# --- Firmenschild auf dem Dach --------------------------------------------------------------------

def roof_sign():
    """Tafel 3,8 × 0,82 m auf zwei Pfosten; Ursprung am Fuß, Vorderseite +Z. Der gelbe Streifen
    bekommt im Spiel die Akzentfarbe der Firma."""
    p = lib.Part("RoofSign")
    y = 0.93
    soft(p, (0, y, -0.005), (3.8, 0.82, 0.07), "white", 0.025, seg=2)
    frame(p, -1.87, 1.87, y - 0.38, y + 0.38, [(-0.004, 0.028), (0.0, 0.044), (0.022, 0.044), (0.03, 0.036), (0.03, 0.0)], "trim")
    plate(p, rect(-1.86, 1.86, y - 0.37, y - 0.28), 0.028, 0.038, "yellow")
    for x in (-1.4, 1.4):
        soft(p, (x, 0.62, -0.085), (0.08, 1.24, 0.07), "engine", 0.014)
        soft(p, (x, 0.012, -0.12), (0.2, 0.03, 0.26), "engine", 0.008)
        p.rod((x, 0.95, -0.11), (x, 0.02, -0.72), 0.022, "engine", seg=8, r=0.0)
        soft(p, (x, 0.02, -0.72), (0.14, 0.03, 0.14), "engine", 0.008)
    for yy in (0.72, 1.16):
        soft(p, (0, yy, -0.06), (3.2, 0.05, 0.045), "engine", 0.01)
    for x in (-1.2, 0.0, 1.2):
        p.tube([(x, y + 0.38, -0.03), (x, y + 0.56, 0.02), (x, y + 0.6, 0.2), (x, y + 0.53, 0.34)], 0.013, "ink", seg=6)
        turn = at(x, y + 0.51, 0.36, 0, 0.5)
        put(p, turn, turned, [(0.075, -0.06), (0.042, 0.01), (0.0, 0.026)], "ink", (0, 0, 0), 12)
        put(p, turn, turned, [(0.0, -0.066), (0.04, -0.055), (0.07, -0.057)], "light", (0, 0, 0), 10)
    p.build(SOFT)


sign = lib.Stage("SWF_RoofSign", "roof_sign.glb", "RoofSignRoot")
roof_sign()
print("ROOFSIGN", sign.finish()["total"])

stage = lib.Stage("SWF_Garage", "garage.glb", "Garage")
outside()
garage_roof()
room()
lamps()
pane()
yard()
house()
house_roof()
result = stage.finish()
print("GARAGE", result["total"], result["tris"])
