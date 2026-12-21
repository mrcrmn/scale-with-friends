"""Elektronikhändler „Blitzbyte“ (Blender 4.2+/5.x, über das Blender-MCP oder blender -b -P).

Exportiert nach assets/models/shop.glb. Ursprung wie world/shop.gd: Straßenkante des Vorplatzes,
der Laden steht dahinter (Front bei z = 4) und schaut nach -Z. Gebaut wird mit der Front nach +Z
(z = 0 ist die Fassade) und beim Einsetzen gedreht.
- Shell: Fassaden, Sockel, Schaufensterrahmen, Tür, Vordach; Roof: Attika, Dach, Lüftung
- Sign: Tafel, Schriftzug und Blitz; Panes: Scheiben
- Display: Verkaufsraum und Auslage hinter den Scheiben; Yard: Vorplatz mit Rand der Abholzone
Kollision, Untertitel, Abholfläche und Licht baut das Spiel.
"""

import importlib
import math
import os
import sys

from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import swf_house as h

importlib.reload(lib)
importlib.reload(h)
from swf_house import SOFT, at, disc, facade, frame, plain, plate, poly, put, quad, rect, sheet, soft, turned

HX, D, H = 6.0, 9.0, 4.6
SHOP = at(0, 0, 4.0, math.pi)      # Fassade zur Straße
WINDOWS = [(-5.35, -1.45, 0.5, 2.35), (1.45, 5.35, 0.5, 2.35)]
DOOR = (-0.85, 0.85, 0.0, 2.35)
WALL = 0.22


def shell():
    p = lib.Part("Shell")
    put(p, SHOP, front)
    put(p, SHOP @ at(HX, 0, -D * 0.5, math.pi * 0.5), side, D * 0.5, 1)
    put(p, SHOP @ at(-HX, 0, -D * 0.5, -math.pi * 0.5), side, D * 0.5, -1)
    put(p, SHOP @ at(0, 0, -D, math.pi), rear)
    p.build(SOFT)


def plinth(p, a, b):
    sheet(p, [(0.0, 0.36), (0.05, 0.32), (0.06, 0.29), (0.06, 0.0)], a, b, "concrete")


def cornice(p, a, b):
    sheet(p, [(0.0, H - 0.02), (0.08, H - 0.02), (0.08, H - 0.16), (0.0, H - 0.24)], a, b, "trim")


def front(p):
    facade(p, -HX, HX, 0.0, H, [*WINDOWS, DOOR], "shop", WALL, "trim")
    for a, b in ((-HX, DOOR[0] - 0.12), (DOOR[1] + 0.12, HX)):
        plinth(p, a, b)
    cornice(p, -HX - 0.08, HX + 0.08)
    # Pfeiler an den Ecken und neben der Tür
    for x, w in ((-5.8, 0.44), (5.8, 0.44), (-1.16, 0.26), (1.16, 0.26)):
        soft(p, (x, 1.5, 0.02), (w, 3.0, 0.14), "trim", 0.03)
        soft(p, (x, 0.2, 0.03), (w + 0.05, 0.4, 0.17), "engine", 0.02)
    for q in WINDOWS:
        frame(p, *q, h.casing(0.09, 0.08, 0.02, -0.08), "frame")
        for i in (1, 2):
            x = q[0] + (q[1] - q[0]) * i / 3
            plain(p, (x, (q[2] + q[3]) * 0.5, -0.05), (0.05, q[3] - q[2], 0.07), "frame", "xXzZ")
        plain(p, ((q[0] + q[1]) * 0.5, q[3] - 0.38, -0.05), (q[1] - q[0], 0.04, 0.06), "frame", "yYzZ")
        soft(p, ((q[0] + q[1]) * 0.5, q[2] - 0.05, 0.08), (q[1] - q[0] + 0.3, 0.08, 0.24), "trim", 0.02)
    glass_door(p)
    canopy(p)
    # Leuchtkasten-Leiste unter dem Schriftzug, trägt den Untertitel
    soft(p, (0, 3.25, 0.012), (5.2, 0.42, 0.04), "seat", 0.015)
    for x in (-4.3, 4.3):
        put(p, at(x, 3.15, 0.0), h.wall_lamp, "ink", "light", 1.5)
    for m in (-1, 1):
        put(p, at(m * 5.62, 0, 0.42), planter)


def glass_door(p):
    """Doppelflügelige Glastür mit Bügelgriffen."""
    x0, x1, y0, y1 = DOOR
    frame(p, x0, x1, y0, y1, h.casing(0.1, 0.07, 0.02, -0.1), "frame", bottom=False)
    for m in (-1, 1):
        a, b = sorted((m * 0.015, m * 0.83))
        frame(p, a, b, 0.02, y1 - 0.02, [(-0.08, -0.1), (-0.08, -0.055), (-0.07, -0.045), (-0.01, -0.045), (0.0, -0.055), (0.0, -0.1)], "engine")
        plain(p, ((a + b) * 0.5, 0.14, -0.07), (b - a - 0.1, 0.16, 0.05), "engine", "YzZ")
        p.rod((m * 0.13, 0.85, 0.0), (m * 0.13, 1.45, 0.0), 0.016, "steel", seg=8, r=0.004)
        for y in (0.92, 1.38):
            p.rod((m * 0.13, y, -0.06), (m * 0.13, y, 0.0), 0.011, "steel", seg=6, r=0.0)
    soft(p, (0, 0.02, 0.3), (2.1, 0.04, 0.6), "concrete", 0.012)
    soft(p, (0, 0.045, 0.3), (1.5, 0.016, 0.44), "ink", 0.005)
    # „Offen“-Schild: leuchtender Blitz
    put(p, at(-0.44, 1.72, -0.055), bolt, 0.3, 0.012, "tape")


def canopy(p):
    """Vordach mit abgerundeter Kante, Spots und Zugstangen."""
    plate(p, rect(-3.0, 3.0, 0.0, 1.2), 2.47, 2.63, "spring", 0.12, "xz", 0.025, 4)
    plain(p, (0, 2.468, 0.58), (5.7, 0.006, 1.0), "trim", "y")
    for i in range(5):
        turned(p, [(0.0, 2.445), (0.075, 2.447), (0.085, 2.466)], "light", (-2.3 + i * 1.15, 0, 0.62), 14)
    for m in (-1, 1):
        p.rod((m * 2.55, 2.62, 1.0), (m * 2.55, 3.55, 0.03), 0.016, "steel", seg=8, r=0.0)
        turned(p, [(0.06, 0.0), (0.06, 0.02), (0.0, 0.03)], "steel", (m * 2.55, 3.56, 0.0), 12, "z")


def planter(p):
    """Pflanzkübel mit Buchs; Mitte 42 cm vor der Wand."""
    plate(p, rect(-0.24, 0.24, -0.2, 0.2), 0.0, 0.46, "engine", 0.05, "xz", 0.015)
    plate(p, rect(-0.2, 0.2, -0.16, 0.16), 0.44, 0.465, "bark", 0.04, "xz")
    h.puff(p, (0.0, 0.72, 0.0), 0.29, "grass", 2, 1.0)


def side(p, half, m):
    """Seitenwand mit zwei Oberlichtern; m = 1 rechts, -1 links (x läuft gespiegelt)."""
    holes = [(m * x - 0.8, m * x + 0.8, 2.5, 3.3) for x in (-2.2, 1.4)]
    facade(p, -half, half, 0.0, H, holes, "shop", 0.12)
    for q in holes:
        put(p, at((q[0] + q[1]) * 0.5, q[2]), h.window, q[1] - q[0], q[3] - q[2], "window", "trim", cols=2, rows=1)
    plinth(p, -half - 0.06, half + 0.06)
    cornice(p, -half - 0.08, half + 0.08)
    # Farbband auf Höhe des Vordachs
    sheet(p, [(0.0, 2.2), (0.02, 2.18), (0.02, 1.92), (0.0, 1.9)], -half, half, "spring")
    x = m * 3.6
    p.tube([(x, H - 0.1, 0.1), (x, 0.2, 0.1), (x, 0.1, 0.14), (x, 0.08, 0.26)], 0.045, "steel", seg=8)
    for y in (0.7, 2.6, 4.0):
        p.cyl((x, y, 0.09), 0.058, 0.05, "steel", "y", seg=8, r=0.0)


def rear(p):
    """Rückseite: Anlieferung mit Rolltor, Nebentür, Müllcontainer."""
    facade(p, -HX, HX, 0.0, H, [(-3.4, -0.8, 0.0, 2.8), (1.2, 2.2, 0.0, 2.1)], "shop", 0.12)
    line = []
    for i in range(14):
        y = i * 0.2
        line += [(-0.12, y), (-0.09, y + 0.03), (-0.09, y + 0.17), (-0.12, y + 0.2)]
    sheet(p, line, -3.4, -0.8, "gate")
    frame(p, -3.4, -0.8, 0.0, 2.8, h.casing(0.14, 0.05, 0.015, -0.12), "engine", bottom=False)
    put(p, at(1.7, 0), h.panel_door, 1.0, 2.1, "engine", "trim", "window", "steel", 1)
    for a, b in ((-HX - 0.06, -3.54), (-0.66, 1.1), (2.3, HX + 0.06)):
        plinth(p, a, b)
    cornice(p, -HX - 0.08, HX + 0.08)
    put(p, at(-0.3, 2.3, 0.0), h.wall_lamp, "ink", "light", 1.2)
    # Müllcontainer
    soft(p, (4.2, 0.62, 0.6), (1.5, 0.95, 0.8), "pcb", 0.05)
    soft(p, (4.2, 1.13, 0.6), (1.58, 0.1, 0.88), "frame", 0.03)
    for x in (3.6, 4.8):
        for z in (0.3, 0.9):
            p.cyl((x, 0.08, z), 0.08, 0.05, "ink", "x", seg=10, r=0.01)


def roof():
    p = lib.Part("Roof")
    x, z0, z1 = HX + 0.3, 4.0 - 0.3, 4.0 + D + 0.3
    zc, hz = (z0 + z1) * 0.5, (z1 - z0) * 0.5
    ring = [(-0.32, H - 0.03), (0.0, H - 0.03), (0.0, H + 0.3), (-0.03, H + 0.33), (-0.22, H + 0.33), (-0.22, H + 0.2)]
    for yaw, half, d in ((0.0, x, hz), (math.pi, x, hz), (math.pi * 0.5, hz, x), (-math.pi * 0.5, hz, x)):
        put(p, at(0, 0, zc, yaw), sheet, [(d + u, y) for u, y in ring[:2]], -half, half, "trim", "x", (0, -1, 0))
        put(p, at(0, 0, zc, yaw), sheet, [(d + u, y) for u, y in ring[1:]], -half, half, "trim", "x", (0, 1, 1))
    sheet(p, [(z0, H + 0.22), (z1, H + 0.22)], -x, x, "engine", "x", (0, 1, 0))
    for cx, cz in ((-2.8, 9.4), (2.6, 10.2)):
        put(p, at(cx, H + 0.22, cz), air_unit)
    soft(p, (0.0, H + 0.36, 7.2), (2.2, 0.28, 1.4), "gate", 0.03)
    soft(p, (0.0, H + 0.55, 7.2), (2.0, 0.22, 1.2), "window", 0.1, seg=2)
    # Satellitenschüssel an der Ecke
    p.rod((4.9, H + 0.2, 5.0), (4.9, H + 1.1, 5.0), 0.03, "steel", seg=8, r=0.0)
    dish = at(4.9, H + 1.1, 4.95, math.pi + 0.5, -0.5)
    put(p, dish, turned, [(0.0, 0.0), (0.2, 0.03), (0.4, 0.13), (0.42, 0.13), (0.41, 0.11), (0.2, 0.01), (0.0, -0.02)][::-1], "gate", (0, 0, 0), 20, "z")
    put(p, dish, p_feed)
    p.build(SOFT)


def p_feed(p):
    p.rod((0, -0.3, 0.1), (0, 0.0, 0.42), 0.01, "steel", seg=6, r=0.0)
    p.cyl((0, 0.0, 0.42), 0.035, 0.09, "ink", "z", seg=10, r=0.008)


def air_unit(p):
    soft(p, (0, 0.5, 0), (1.7, 0.8, 1.1), "steel", 0.05)
    for x in (-0.6, 0.6):
        plain(p, (x, 0.06, 0), (0.14, 0.12, 1.1), "concrete", "xXzZ")
    turned(p, [(0.42, 0.89), (0.44, 0.97), (0.4, 0.98), (0.37, 0.92), (0.0, 0.92)], "trim", (0, 0, 0), 18)
    for k in range(3):
        soft(p, (0, 0.95, 0), (0.74, 0.02, 0.07), "ink", 0.0, (0, k * math.pi / 3, 0))
    line = []
    for i in range(5):
        line += [(0.57, 0.24 + i * 0.11), (0.553, 0.35 + i * 0.11)]
    for yaw in (0.0, math.pi):
        put(p, at(0, 0, 0, yaw), sheet, line, -0.65, 0.65, "ink")


# --- Schriftzug ---------------------------------------------------------------------------------------

def bolt(p, t, depth, mat):
    """Blitz der Marke, Höhe t, Mitte im Ursprung."""
    pts = [(0.1, 0.5), (-0.24, -0.06), (-0.03, -0.06), (-0.12, -0.5), (0.25, 0.1), (0.03, 0.1), (0.2, 0.5)]
    plate(p, [(x * t, y * t) for x, y in pts], 0.0, depth, mat, bevel=min(0.015, depth * 0.3))


def sign():
    p = lib.Part("Sign")
    put(p, SHOP @ at(0, H - 0.45, 0.12), sign_face)
    p.build(SOFT)


def sign_face(p):
    soft(p, (0, 0, 0.0), (7.0, 1.0, 0.2), "frame", 0.05)
    plate(p, rect(-3.4, 3.4, -0.41, 0.41), 0.09, 0.115, "white", 0.1, bevel=0.01)
    for x in (-2.6, 0.0, 2.6):
        for y in (-0.3, 0.3):
            plain(p, (x, y, -0.11), (0.1, 0.1, 0.05), "steel", "xXyY")
    h.letters(p, "BLITZBYTE", 0.78, 0.08, "red", at(-0.32, -0.015, 0.15), bold=0.014, bevel=0.012)
    turned(p, [(0.36, 0.0), (0.36, 0.05), (0.34, 0.07), (0.0, 0.07)], "paint", (2.82, 0, 0.1), 28, "z")
    put(p, at(2.82, 0.0, 0.17), bolt, 0.56, 0.05, "yellow")
    # Strahler über der Tafel
    for x in (-2.4, 0.0, 2.4):
        p.tube([(x, 0.45, 0.02), (x, 0.66, 0.08), (x, 0.7, 0.3), (x, 0.62, 0.46)], 0.016, "ink", seg=6)
        turn = at(x, 0.6, 0.48, 0, 0.5)
        put(p, turn, turned, [(0.09, -0.07), (0.05, 0.01), (0.0, 0.03)], "ink", (0, 0, 0), 12)
        put(p, turn, turned, [(0.0, -0.08), (0.05, -0.066), (0.085, -0.068)], "light", (0, 0, 0), 10)


def panes():
    p = lib.Part("Panes")
    put(p, SHOP, pane_faces)
    p.build(SOFT)


def pane_faces(p):
    for x0, x1, y0, y1 in WINDOWS:
        quad(p, x0, x1, y0, y1, -0.05, "glass")
    for m in (-1, 1):
        a, b = sorted((m * 0.09, m * 0.76))
        quad(p, a, b, 0.2, 2.26, -0.07, "glass")


# --- Verkaufsraum ----------------------------------------------------------------------------------------

BACK = -2.7          # Rückwand des sichtbaren Raums


def display():
    p = lib.Part("Display")
    put(p, SHOP, showroom)
    p.build(SOFT)


def showroom(p):
    w, t = 5.75, 2.9
    z0 = -WALL
    sheet(p, [(z0, 0.03), (BACK, 0.03)], -w, w, "seat", "x", (0, 1, 0))
    sheet(p, [(z0, t), (BACK, t)], -w, w, "trim", "x", (0, -1, 0))
    quad(p, -w, w, 0.0, t, BACK, "peg")
    for m in (-1, 1):
        put(p, at(m * w, 0, (z0 + BACK) * 0.5, -m * math.pi * 0.5), quad, -(z0 - BACK) * 0.5, (z0 - BACK) * 0.5, 0.0, t, 0.0, "peg")
    # Rückseite der Fassade (Brüstung) und Lichtbänder an der Decke
    for q in WINDOWS:
        put(p, at(0, 0, z0, math.pi), quad, -q[1], -q[0], 0.0, q[2], 0.0, "trim")
        soft(p, ((q[0] + q[1]) * 0.5, t - 0.03, -1.3), (3.2, 0.05, 0.16), "lamp", 0.015)
        soft(p, ((q[0] + q[1]) * 0.5, q[2] - 0.02, -0.52), (q[1] - q[0], 0.05, 0.6), "wood", 0.015)
        plain(p, ((q[0] + q[1]) * 0.5, (q[2] - 0.04) * 0.5, -0.8), (q[1] - q[0], q[2] - 0.04, 0.03), "wood", "z")
    # Regale an der Rückwand
    for x in (-3.4, 3.4):
        put(p, at(x, 0.03, BACK), wall_shelf, 3.9, 1 if x > 0 else 0)
    put(p, at(0.0, 0.03, BACK + 0.75), counter)
    put(p, at(0.0, 2.35, BACK + 0.02), bolt, 0.7, 0.04, "yellow")
    # Auslage links: Rechenzentrum, rechts: alles fürs Büro
    y = 0.505
    put(p, at(-4.75, y, -0.55, 0.12), gpu_stand)
    put(p, at(-3.45, y, -0.58, -0.06), server_stack)
    put(p, at(-2.1, y, -0.55, -0.15), monitor)
    put(p, at(2.05, y, -0.55, 0.1), monitor)
    put(p, at(3.2, y, -0.52, -0.2), toy_robot)
    put(p, at(4.05, y, -0.6, 0.1), boxes)
    put(p, at(4.95, y, -0.52, -0.12), gpu_stand)
    for x in (-4.75, -3.45, -2.1, 2.05, 3.2, 4.95):
        put(p, at(x + 0.02, y, -0.27, 0, -0.25), price_tag)
    # Prozentzeichen als Aktionsschild auf der Scheibe
    turned(p, [(0.3, 0.0), (0.3, 0.006), (0.0, 0.006)], "red", (4.86, 1.62, -0.1), 28, "z")
    h.letters(p, "%", 0.42, 0.02, "white", at(4.86, 1.61, -0.085), bold=0.008, bevel=0.003)


def wall_shelf(p, w, shift):
    """Wandregal mit drei Böden voller Kartons und Geräte."""
    mats = ["spring", "paint", "pcb", "damper", "shop", "cream", "blink", "gate"]
    d = 0.42
    for m in (-1, 1):
        soft(p, (m * w * 0.5, 1.12, d * 0.5), (0.05, 2.24, d), "timber", 0.01)
    soft(p, (0, 1.12, d * 0.5), (0.05, 2.24, d - 0.02), "timber", 0.01)
    for r in range(4):
        y = 0.1 + r * 0.55
        soft(p, (0, y, d * 0.5), (w, 0.04, d), "wood", 0.008)
        plain(p, (0, y - 0.012, d + 0.004), (w - 0.1, 0.05, 0.01), "white", "yYZ")
    for r in range(4):
        y = 0.12 + r * 0.55
        x = -w * 0.5 + 0.1
        i = r * 3 + shift
        while x < w * 0.5 - 0.3:
            bw = (0.3, 0.24, 0.36, 0.2)[(i * 7 + r) % 4]
            bt = (0.34, 0.26, 0.4, 0.3)[(i * 5 + r) % 4]
            if x < 0.0 < x + bw + 0.05:
                x = 0.06
            mat = mats[(i * 3 + r) % len(mats)]
            plain(p, (x + bw * 0.5, y + bt * 0.5, 0.21), (bw, bt, 0.3), mat, "xXYZ")
            if i % 3 == 0:
                quad(p, x + bw * 0.2, x + bw * 0.8, y + bt * 0.35, y + bt * 0.75, 0.362, "white")
            else:
                poly(p, disc(10, bw * 0.26, x + bw * 0.5, y + bt * 0.55), 0.362, "ink" if i % 3 == 1 else "white")
            x += bw + 0.05
            i += 1


def counter(p):
    """Verkaufstheke mit Kasse."""
    soft(p, (0, 0.5, 0), (1.7, 1.0, 0.55), "spring", 0.04)
    soft(p, (0, 1.02, 0.02), (1.85, 0.06, 0.68), "wood", 0.02)
    sheet(p, [(0.278, 0.72), (0.29, 0.7), (0.29, 0.5), (0.278, 0.48)], -0.82, 0.82, "white")
    soft(p, (0.45, 1.13, 0.0), (0.36, 0.14, 0.3), "ink", 0.02)
    soft(p, (0.45, 1.32, -0.02), (0.34, 0.24, 0.03), "ink", 0.01, (-0.2, 0, 0))
    turned(p, [(0.0, 1.05), (0.06, 1.05), (0.07, 1.16), (0.0, 1.16)], "paint", (-0.55, 0, 0.05), 14)
    h.puff(p, (-0.55, 1.24, 0.05), 0.11, "grass", 1)


def price_tag(p):
    plate(p, rect(-0.09, 0.09, 0.0, 0.12), 0.0, 0.008, "yellow", 0.012)
    quad(p, -0.06, 0.03, 0.06, 0.085, 0.0095, "ink")
    quad(p, -0.06, 0.06, 0.03, 0.045, 0.0095, "ink")


def gpu_stand(p):
    """Grafikkarte auf Sockel, die drei Lüfter zum Betrachter."""
    soft(p, (0, 0.13, 0), (0.62, 0.26, 0.36), "white", 0.02)
    put(p, at(0, 0.28, 0.0, 0, -0.18), gpu)


def gpu(p):
    plate(p, rect(-0.34, 0.34, 0.0, 0.27), -0.05, 0.05, "frame", 0.035, bevel=0.012)
    plate(p, rect(-0.35, 0.33, -0.02, 0.02), -0.052, 0.045, "pcb", 0.0)
    plain(p, (-0.352, 0.12, 0.0), (0.012, 0.32, 0.12), "steel")
    for x in (-0.215, 0.0, 0.215):
        turned(p, [(0.1, 0.0), (0.1, 0.012), (0.092, 0.014), (0.088, 0.0)], "engine", (x, 0.135, 0.05), 20, "z")
        poly(p, disc(20, 0.09, x, 0.135), 0.0505, "ink")
        for k in range(7):
            put(p, at(x, 0.135, 0.052, 0, 0, k * math.tau / 7), poly, [(0.0, 0.02), (0.02, 0.02), (0.045, 0.082), (0.012, 0.086)], 0.0, "steel")
        turned(p, [(0.026, 0.0), (0.026, 0.012), (0.0, 0.014)], "spring", (x, 0.135, 0.05), 12, "z")


def server_stack(p):
    """Drei Server übereinander auf einem Holzpodest."""
    soft(p, (0, 0.05, 0), (1.05, 0.1, 0.5), "timber", 0.012)
    for i, (t, face) in enumerate(((0.26, "ink"), (0.17, "engine"), (0.13, "ink"))):
        y = 0.1 + sum((0.26, 0.17, 0.13)[:i]) + 0.012 * i
        soft(p, (0, y + t * 0.5, 0), (0.92, t, 0.44), "steel", 0.01)
        plate(p, rect(-0.45, 0.45, y + 0.012, y + t - 0.012), 0.219, 0.232, face, 0.01)
        n = 8 if t > 0.2 else 4
        for k in range(n):
            x = -0.4 + (k % 4) * 0.13
            yy = y + (0.045 + 0.1 * (k // 4) if n == 8 else t * 0.5 - 0.035)
            plain(p, (x + 0.055, yy + 0.035, 0.236), (0.112, 0.07, 0.008), "steel" if face == "ink" else "frame", "xXyYZ")
            quad(p, x + 0.01, x + 0.022, yy + 0.05, yy + 0.06, 0.2415, "led")
        for k in range(3):
            quad(p, 0.2 + k * 0.07, 0.25 + k * 0.07, y + t * 0.3, y + t * 0.7, 0.2335, "steel" if face == "ink" else "frame")


def monitor(p):
    """Bildschirm mit steigender Kurve, Tastatur davor."""
    soft(p, (0, 0.012, -0.03), (0.34, 0.024, 0.22), "steel", 0.008)
    soft(p, (0, 0.14, -0.07), (0.07, 0.26, 0.03), "steel", 0.01)
    plate(p, rect(-0.42, 0.42, 0.18, 0.7), -0.055, -0.02, "frame", 0.02, bevel=0.006)
    quad(p, -0.395, 0.395, 0.205, 0.675, -0.0185, "ink")
    for i, t in enumerate((0.08, 0.12, 0.1, 0.19, 0.26, 0.36)):
        quad(p, -0.34 + i * 0.12, -0.26 + i * 0.12, 0.24, 0.24 + t, -0.0175, ("paint", "pcb", "spring")[i % 3])
    quad(p, -0.34, 0.34, 0.228, 0.234, -0.0175, "white")
    soft(p, (0, 0.012, 0.17), (0.5, 0.022, 0.15), "white", 0.006)
    for r in range(3):
        plain(p, (0, 0.0245, 0.125 + r * 0.044), (0.46, 0.006, 0.032), "engine", "YZz")


def toy_robot(p):
    """Spielzeugroboter, das Maskottchen im Schaufenster."""
    for m in (-1, 1):
        soft(p, (m * 0.09, 0.05, 0.02), (0.13, 0.1, 0.18), "ink", 0.025)
        soft(p, (m * 0.09, 0.14, 0), (0.07, 0.1, 0.07), "steel", 0.012)
        p.tube([(m * 0.19, 0.42, 0), (m * 0.28, 0.36, 0.02), (m * 0.28, 0.24, 0.08)], 0.028, "steel", seg=8)
        p.merge(lib.ball(0.045), "spring", Matrix.Translation((m * 0.28, 0.22, 0.09)))
    soft(p, (0, 0.33, 0), (0.36, 0.3, 0.24), "paint", 0.04, seg=2)
    plate(p, rect(-0.11, 0.11, 0.26, 0.4), 0.118, 0.128, "white", 0.02)
    for i, m in enumerate(("red", "yellow", "led")):
        p.cyl((-0.06 + i * 0.06, 0.33, 0.128), 0.018, 0.016, m, "z", seg=10, r=0.004)
    soft(p, (0, 0.6, 0), (0.3, 0.22, 0.22), "gate", 0.05, seg=2)
    for m in (-1, 1):
        turned(p, [(0.042, 0.0), (0.042, 0.02), (0.0, 0.022)], "ink", (m * 0.065, 0.62, 0.108), 14, "z")
        poly(p, disc(8, 0.012, m * 0.065 + 0.012, 0.634), 0.1305, "white")
        turned(p, [(0.03, 0.0), (0.03, 0.03), (0.0, 0.03)], "spring", (m * 0.15, 0.6, 0) if m > 0 else (-0.18, 0.6, 0), 10, "x")
    p.rod((0, 0.7, 0), (0, 0.79, 0), 0.007, "steel", seg=6, r=0.0)
    p.merge(lib.ball(0.022), "red", Matrix.Translation((0, 0.8, 0)))


def boxes(p):
    """Pyramide aus bunten Verpackungen."""
    for x, y, m in ((-0.24, 0.0, "pcb"), (0.0, 0.0, "shop"), (0.24, 0.0, "damper"), (-0.12, 0.22, "spring"), (0.12, 0.22, "paint"), (0.0, 0.44, "blink")):
        soft(p, (x, y + 0.108, 0), (0.225, 0.212, 0.2), m, 0.008)
        poly(p, disc(12, 0.06, x, y + 0.115), 0.1015, "white")
        put(p, at(x, y + 0.115, 0.102), bolt, 0.085, 0.002, "ink")


# --- Vorplatz ------------------------------------------------------------------------------------------------

def yard():
    p = lib.Part("Yard")
    x, z1 = HX + 3.0, 4.1
    g = 0.012
    sheet(p, [(-0.1, 0.006), (z1, 0.006)], -x, x, "stain", "x", (0, 1, 0))
    nx, nz = 9, 2
    for i in range(nx):
        for j in range(nz):
            x0, x1 = -x + x * 2 * i / nx, -x + x * 2 * (i + 1) / nx
            a, b = -0.1 + (z1 + 0.1) * j / nz, -0.1 + (z1 + 0.1) * (j + 1) / nz
            plate(p, rect(x0 + g, x1 - g, a + g, b - g), -0.02, 0.0155, "concrete", plane="xz", bevel=0.005)
    # Rand der Abholzone (13 × 2,8 m um z = 2,1) mit schraffierten Ecken
    zx, za, zb, y = 6.5, 0.7, 3.5, 0.0195
    for m in (-1, 1):
        sheet(p, [(za, y), (zb, y)], *sorted((m * zx, m * (zx + 0.1))), "white", "x", (0, 1, 0))
        for k in range(6):
            z = za + 0.05 + k * 0.45
            pts = [(m * (zx + 0.16), z), (m * (zx + 0.5), z + 0.17), (m * (zx + 0.5), z + 0.36), (m * (zx + 0.16), z + 0.19)]
            put(p, at(0, y, 0, 0, -math.pi * 0.5), poly, [(a, -b) for a, b in pts], 0.0, "yellow")
    for z in (za - 0.1, zb):
        sheet(p, [(z, y), (z + 0.1, y)], -zx - 0.1, zx + 0.1, "white", "x", (0, 1, 0))
    p.build(SOFT)


stage = lib.Stage("SWF_Shop", "shop.glb", "Shop")
shell()
roof()
sign()
panes()
display()
yard()
result = stage.finish()
print("SHOP", result["total"], result["tris"])
