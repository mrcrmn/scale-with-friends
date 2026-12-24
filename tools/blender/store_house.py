"""Häuser der neuen Läden: Wände, Schaufenster, Tür, Attika und Leuchtflächen im Raumsystem des Ladens
(Ursprung am Boden in der Mitte der Fassade, innen −Z, Straße +Z). Benutzt von store_racklord.py,
store_bliss.py und store_frostbyte.py; Blitzbytes Haus steht in build_shop.py.
"""

import math

import swf_house as h
import swf_lib as lib
import store_parts as s
from swf_house import at, facade, frame, plain, plate, put, quad, rect, sheet, soft, turned

WALL = 0.22


def part(name, fn, *args):
    p = lib.Part(name)
    fn(p, *args)
    p.build(h.SOFT)


def walls(p, hx, d, high, windows, mat, trim="trim", rear=None, plinth="concrete", gate=True):
    """Vier Fassaden mit Sockel und Gesims; hinten Anlieferung mit Rolltor, Nebentür und Container."""
    facade(p, -hx, hx, 0.0, high, [*windows, s.DOOR], mat, WALL, trim)
    for a, b in ((-hx, s.DOOR[0] - 0.12), (s.DOOR[1] + 0.12, hx)):
        _plinth(p, a, b, plinth)
    for m in (-1, 1):
        put(p, at(m * hx, 0, -d * 0.5, m * math.pi * 0.5), _side, d * 0.5, high, rear or mat, plinth)
    put(p, at(0, 0, -d, math.pi), _rear, hx, high, rear or mat, plinth, gate)


def _plinth(p, a, b, mat):
    sheet(p, [(0.0, 0.36), (0.05, 0.32), (0.06, 0.29), (0.06, 0.0)], a, b, mat)


def _side(p, half, high, mat, plinth):
    facade(p, -half, half, 0.0, high, [], mat, 0.0)
    _plinth(p, -half - 0.06, half + 0.06, plinth)
    x = half - 0.7
    p.tube([(x, high - 0.1, 0.1), (x, 0.2, 0.1), (x, 0.1, 0.14), (x, 0.08, 0.26)], 0.045, "steel", seg=8)
    for y in (0.7, high * 0.55, high - 0.6):
        p.cyl((x, y, 0.09), 0.058, 0.05, "steel", "y", seg=8, r=0.0)
    # Stromkasten und Lüftungsgitter
    soft(p, (-half + 1.6, 1.25, 0.09), (0.62, 0.86, 0.18), "gate", 0.02)
    plain(p, (-half + 1.6, 1.25, 0.182), (0.50, 0.012, 0.004), "engine", "Z")
    soft(p, (0.4, high * 0.62, 0.05), (1.1, 0.62, 0.10), "steel", 0.02)
    for k in range(5):
        plain(p, (0.4, high * 0.62 - 0.20 + k * 0.10, 0.103), (0.94, 0.040, 0.006), "engine", "yYZ")


def _rear(p, hx, high, mat, plinth, gate):
    holes = [(1.2, 2.2, 0.0, 2.1)] + ([(-3.6, -0.8, 0.0, 2.8)] if gate else [])
    facade(p, -hx, hx, 0.0, high, holes, mat, 0.12)
    if gate:
        line = []
        for i in range(14):
            y = i * 0.2
            line += [(-0.12, y), (-0.09, y + 0.03), (-0.09, y + 0.17), (-0.12, y + 0.2)]
        sheet(p, line, -3.6, -0.8, "gate")
        frame(p, -3.6, -0.8, 0.0, 2.8, h.casing(0.14, 0.05, 0.015, -0.12), "engine", bottom=False)
    put(p, at(1.7, 0), h.panel_door, 1.0, 2.1, "engine", "trim", "window", "steel", 1)
    for a, b in ((-hx - 0.06, -3.74 if gate else 1.1), (-0.66, 1.1), (2.3, hx + 0.06)):
        if b > a and (gate or a != -0.66):
            _plinth(p, a, b, plinth)
    put(p, at(-0.2, 2.3, 0.0), h.wall_lamp, "ink", "light", 1.2)
    soft(p, (4.4, 0.62, 0.6), (1.5, 0.95, 0.8), "pcb", 0.05)
    soft(p, (4.4, 1.13, 0.6), (1.58, 0.1, 0.88), "frame", 0.03)
    for x in (3.8, 5.0):
        for z in (0.3, 0.9):
            p.cyl((x, 0.08, z), 0.08, 0.05, "ink", "x", seg=10, r=0.01)


def shop_window(p, q, mat="frame", sill="trim", cols=3, transom=0.38):
    """Schaufenster in der Öffnung q (x0, x1, y0, y1): Rahmen, Pfosten, Bank."""
    frame(p, *q, h.casing(0.09, 0.08, 0.02, -0.08), mat)
    for i in range(1, cols):
        x = q[0] + (q[1] - q[0]) * i / cols
        plain(p, (x, (q[2] + q[3]) * 0.5, -0.05), (0.05, q[3] - q[2], 0.07), mat, "xXzZ")
    if transom:
        plain(p, ((q[0] + q[1]) * 0.5, q[3] - transom, -0.05), (q[1] - q[0], 0.04, 0.06), mat, "yYzZ")
    soft(p, ((q[0] + q[1]) * 0.5, q[2] - 0.05, 0.08), (q[1] - q[0] + 0.3, 0.08, 0.24), sill, 0.02)


def door_frame(p, mat="frame", step="concrete", mat_colour="ink"):
    """Zarge der Schiebetür mit Sensor, Schwelle und Fußmatte; die Flügel laufen innen."""
    x0, x1, y0, y1 = s.DOOR
    frame(p, x0, x1, y0, y1, h.casing(0.1, 0.07, 0.02, -0.1), mat, bottom=False)
    soft(p, (0, y1 + 0.16, 0.06), (0.34, 0.11, 0.10), "ink", 0.025)
    turned(p, [(0.032, 0.0), (0.032, 0.010), (0.022, 0.016), (0.0, 0.016)], "gpu_neon_red", (0.08, y1 + 0.16, 0.109), 12, "z")
    soft(p, (0, 0.025, 0.20), (2.1, 0.05, 0.84), step, 0.010)
    soft(p, (0, 0.055, 0.32), (1.5, 0.014, 0.50), mat_colour, 0.004)


def flat_roof(p, hx, d, high, trim="trim", deck="engine", lip=0.30):
    """Attika rundherum und die Dachfläche dahinter."""
    x, zc, hz = hx + 0.3, -d * 0.5, d * 0.5 + 0.3
    ring = [(-0.32, high - 0.03), (0.0, high - 0.03), (0.0, high + lip), (-0.03, high + lip + 0.03), (-0.22, high + lip + 0.03), (-0.22, high + 0.2)]
    for yaw, half, dist in ((0.0, x, hz), (math.pi, x, hz), (math.pi * 0.5, hz, x), (-math.pi * 0.5, hz, x)):
        put(p, at(0, 0, zc, yaw), sheet, [(dist + u, y) for u, y in ring[:2]], -half, half, trim, "x", (0, -1, 0))
        put(p, at(0, 0, zc, yaw), sheet, [(dist + u, y) for u, y in ring[1:]], -half, half, trim, "x", (0, 1, 1))
    sheet(p, [(0.3, high + 0.22), (-d - 0.3, high + 0.22)], -x, x, deck, "x", (0, 1, 0))


def air_unit(p):
    """Klimagerät auf dem Dach."""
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


def panes(p, windows):
    for x0, x1, y0, y1 in windows:
        quad(p, x0, x1, y0, y1, -0.05, "glass")


def glow(p, windows, lit="window", shapes=(0.62, 0.85, 0.50, 0.74)):
    """Leuchtende Flächen in den Öffnungen; das Spiel zeigt sie nur, wenn der Raum dahinter ausgeblendet ist."""
    for x0, x1, y0, y1 in windows:
        quad(p, x0, x1, y0, y1, -0.16, lit)
        n = max(1, round((x1 - x0) / 0.95))
        for i in range(n):
            x = x0 + (x1 - x0) * (i + 0.5) / n
            quad(p, x - 0.26, x + 0.26, y0, y0 + min(shapes[i % len(shapes)], y1 - y0 - 0.2), -0.150, "frame")
    x0, x1, _y0, y1 = s.DOOR
    quad(p, x0, x1, 0.05, y1, -0.21, lit)
    quad(p, -0.03, 0.03, 0.05, y1, -0.200, "engine")


def awning(p, x0, x1, y, out, drop, mats, step=0.42):
    """Gestreifte Markise mit Zackenkante über einem Schaufenster, Vorderkante out vor der Wand."""
    n = max(2, round((x1 - x0) / step))
    w = (x1 - x0) / n
    for i in range(n):
        a, b, m = x0 + i * w, x0 + (i + 1) * w, mats[i % len(mats)]
        sheet(p, [(0.02, y), (out, y - drop)], a, b, m, "x", (0, 1, 0))
        sheet(p, [(0.02, y - 0.02), (out - 0.004, y - drop - 0.018)], a, b, "cream", "x", (0, -1, 0))
        pts = [(a, y - drop)] + [(a + w * k / 6, y - drop - 0.10 - 0.09 * math.sin(math.pi * k / 6)) for k in range(7)] + [(b, y - drop)]
        for z, back in ((out, False), (out - 0.006, True)):
            h.poly(p, pts, z, m, back)
    for x in (x0 + 0.05, x1 - 0.05):
        p.rod((x, y - drop - 0.03, out - 0.03), (x, y - drop - 0.38, 0.02), 0.012, "steel", seg=6, r=0.0)
