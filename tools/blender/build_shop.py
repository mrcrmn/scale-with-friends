"""Laden „Blitzbyte“ für Grafikkarten (Blender 4.2+/5.x, über das Blender-MCP oder blender -b -P).

    blender -b --factory-startup -P tools/blender/build_shop.py [-- --preview <ordner> [bild …]]

Exportiert das Haus nach assets/models/shop.glb und den Verkaufsraum (store_blitzbyte.py) nach
assets/models/store_blitzbyte.glb. Ursprung des Hauses wie world/shop.gd: Straßenkante des Vorplatzes,
der Laden steht dahinter (Front bei z = 4) und schaut nach -Z. Gebaut wird mit der Front nach +Z
(z = 0 ist die Fassade) und beim Einsetzen gedreht.
- Shell: Fassaden, Sockel, Schaufensterrahmen, Türzarge, Vordach; Roof: Attika, Dach, Lüftung
- Sign: Tafel, Schriftzug und Blitz; Panes: Scheiben
- Glow: leuchtende Öffnungen, wenn der Raum aus der Ferne ausgeblendet ist
Kollision, Untertitel, Abholfläche und Licht baut das Spiel, die Schiebetür kommt aus store_kit.glb.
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
import store_parts

importlib.reload(store_parts)
import store_blitzbyte as room
import store_preview

importlib.reload(room)
importlib.reload(store_preview)
from store_blitzbyte import bolt
from swf_house import SOFT, at, facade, frame, plain, plate, put, quad, rect, sheet, soft, turned

HX, D, H = 6.0, 9.0, 4.6
SHOP = at(0, 0, 4.0, math.pi)      # Fassade zur Straße
WINDOWS = room.WINDOWS
DOOR = store_parts.DOOR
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
    door_frame(p)
    canopy(p)
    # Leuchtkasten-Leiste unter dem Schriftzug, trägt den Untertitel
    soft(p, (0, 3.25, 0.012), (5.2, 0.42, 0.04), "seat", 0.015)
    for x in (-4.3, 4.3):
        put(p, at(x, 3.15, 0.0), h.wall_lamp, "ink", "light", 1.5)
    for m in (-1, 1):
        put(p, at(m * 5.62, 0, 0.42), planter)


def door_frame(p):
    """Zarge der Schiebetür mit Sensor und Schwelle; die Flügel laufen innen."""
    x0, x1, y0, y1 = DOOR
    frame(p, x0, x1, y0, y1, h.casing(0.1, 0.07, 0.02, -0.1), "frame", bottom=False)
    soft(p, (0, y1 + 0.16, 0.06), (0.34, 0.11, 0.10), "ink", 0.025)
    turned(p, [(0.032, 0.0), (0.032, 0.010), (0.022, 0.016), (0.0, 0.016)], "gpu_neon_red", (0.08, y1 + 0.16, 0.109), 12, "z")
    soft(p, (0, 0.025, 0.20), (2.1, 0.05, 0.84), "concrete", 0.010)
    soft(p, (0, 0.055, 0.32), (1.5, 0.014, 0.50), "ink", 0.004)
    # Ladenschild am Pfeiler, den Text setzt das Spiel
    plate(p, rect(1.02, 1.30, 1.28, 1.66), 0.088, 0.098, "ink", 0.015)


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
    sheet(p, [(0.0, 2.2), (0.026, 2.18), (0.026, 1.92), (0.0, 1.9)], -half, half, "spring")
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


def glow():
    """Warme Flächen in den Öffnungen; das Spiel zeigt sie nur, wenn der Raum dahinter ausgeblendet ist."""
    p = lib.Part("Glow")
    put(p, SHOP, glow_faces)
    p.build(SOFT)


def glow_faces(p):
    for x0, x1, y0, y1 in WINDOWS:
        quad(p, x0, x1, y0, y1, -0.16, "window")
        for i in range(4):                                                 # Umrisse der Auslage
            x = x0 + 0.55 + i * 0.93
            quad(p, x - 0.26, x + 0.26, y0, y0 + (0.62, 0.85, 0.50, 0.74)[i], -0.150, "frame")
    quad(p, DOOR[0], DOOR[1], 0.05, DOOR[3], -0.21, "window")
    quad(p, -0.03, 0.03, 0.05, DOOR[3], -0.200, "engine")


stage = lib.Stage("SWF_Shop", "shop.glb", "Shop")
shell()
roof()
sign()
panes()
glow()
result = stage.finish()
print("SHOP", result["total"], result["tris"])
inner = lib.Stage("SWF_StoreBlitzbyte", "store_blitzbyte.glb", "StoreBlitzbyte")
room.build()
result = inner.finish()
print("BLITZBYTE", result["total"], result["tris"])
store_preview.run(inner, room, "blitzbyte")
