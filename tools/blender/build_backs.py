"""Rückseiten von Halle, Händler und Casino. Ergebnis: assets/models/backs.glb.

Wandstücke haben ihren Rücken bei z = 0, Standstücke ihre Mitte im Ursprung; vorn ist im Spiel -Z. Plätze und
Texte stehen in world/decor/backs_plan.gd. Bausteine und Koordinaten: backs_parts.py.

    blender -b --factory-startup -P tools/blender/build_backs.py -- --preview <ordner>
"""

import importlib
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import yard_parts as yard

importlib.reload(yard)
import swf_house as h

importlib.reload(h)
import backs_parts as bp

importlib.reload(bp)
from backs_parts import LIFT, arrow, at, carton, flat, loop, panel, plain, rail, seen, soft
from tech_parts import circle, rect


# --- Tafeln ---------------------------------------------------------------------------------------

def boards():
    """Leere Tafeln in drei Größen, Mitte im Ursprung; „tint“ ist die Farbe der Fläche."""
    for name, w, hh in (("board_long", 1.70, 0.40), ("board", 0.95, 0.52), ("board_small", 0.56, 0.34)):
        with seen(name) as q:
            panel(q, 0, 0, w, hh, "tint")
    with seen("pivot_board") as q:                                             # Zähler mit Klapptafel
        panel(q, 0, 0, 1.15, 0.86, "od_green")
        soft(q, (0, -0.14, 0.045), (0.46, 0.42, 0.05), "ink", 0.02)
        for s in (-1, 1):
            soft(q, (0, -0.14 + s * 0.092, 0.073), (0.36, 0.172, 0.02), "cream", 0.012)
            q.rod((s * 0.19, -0.14, 0.078), (s * 0.23, -0.14, 0.078), 0.018, "steel", 8, 0.0)


# --- Halle: Kühlung -----------------------------------------------------------------------------------

def ac_twin():
    """Außengerät mit zwei Ventilatoren auf Konsolen; y = 0 ist die Oberkante der Konsolen."""
    w, z0, z1 = 1.95, 0.20, 0.68
    with seen("ac_twin") as q:
        q.box((0, 0.51, (z0 + z1) * 0.5), (w, 0.92, z1 - z0), "enclosure", 0.045, seg=2)
        flat(q, rect(0, 0.145, w - 0.12, 0.075), z1 + LIFT, "ind_orange")
        for x in (-0.66, 0.66):
            soft(q, (x, -0.22, 0.02), (0.08, 0.62, 0.04), "dark", 0.008)
            soft(q, (x, -0.005, 0.355), (0.065, 0.055, 0.63), "dark", 0.008)
            q.rod((x, -0.44, 0.03), (x, -0.02, 0.55), 0.02, "dark", 6, 0.0)
            for z in (0.29, 0.59):
                plain(q, (x, 0.036, z), (0.11, 0.032, 0.08), "land_rubber", "xXzZ")
        for x in (-0.475, 0.475):
            y = 0.56
            q.turned([(-0.01, 0.392), (0.048, 0.386), (0.056, 0.366), (0.045, 0.350), (-0.01, 0.350)], "dark", (x, y, z1), "z", 22)
            flat(q, circle(x, y, 0.352, 22), z1 + LIFT, "ink")
            with q.placed(at(x, y, z1 + 0.014, 0, 0, 0.4 if x > 0 else 0.0)) as s:
                s.rotor(0.325, 0.085, 5, "ind_zinc", "ind_orange", 0.0, 0.007)
            for r in (0.13, 0.245):
                loop(q, [(x + r * math.cos(math.tau * k / 16), y + r * math.sin(math.tau * k / 16), z1 + 0.05) for k in range(16)], 0.007, "dark")
            yard.wires(q, [((x + 0.05 * math.cos(a), y + 0.05 * math.sin(a), z1 + 0.05), (x + 0.36 * math.cos(a), y + 0.36 * math.sin(a), z1 + 0.05))
                           for a in [math.tau * k / 6 + 0.3 for k in range(6)]], 0.007, "dark")
        soft(q, (w * 0.5 + 0.012, 0.36, 0.42), (0.05, 0.34, 0.26), "dark", 0.012)       # Anschlüsse an der Seite
        rail(q, [(w * 0.5, 0.42, 0.40), (w * 0.5 + 0.10, 0.42, 0.40), (w * 0.5 + 0.15, 0.33, 0.37), (w * 0.5 + 0.15, -0.10, 0.20), (w * 0.5 + 0.15, -0.40, 0.17)],
             0.036, "land_rubber", 8, 3)
        rail(q, [(w * 0.5, 0.28, 0.46), (w * 0.5 + 0.07, 0.28, 0.46), (w * 0.5 + 0.10, 0.20, 0.42), (w * 0.5 + 0.07, -0.12, 0.13), (w * 0.5 + 0.07, -0.40, 0.09)],
             0.02, "ind_orange", 6, 3)


def cool_tray():
    """Rohrwanne unter den Außengeräten: zwei gedämmte Leitungen, zwei Kabel, rechts der Wandkasten."""
    a, b = -2.35, 2.05
    with seen("cool_tray") as q:
        c, w = (a + b) * 0.5, b - a
        plain(q, (c, 0.0, 0.14), (w, 0.014, 0.24), "ind_zinc")
        for z in (0.026, 0.254):
            plain(q, (c, 0.035, z), (w, 0.084, 0.012), "ind_zinc")
        for x in (-2.0, -0.6, 0.8, 1.8):
            soft(q, (x, -0.035, 0.13), (0.05, 0.05, 0.26), "dark", 0.006)
            soft(q, (x, -0.10, 0.02), (0.07, 0.20, 0.04), "dark", 0.006)
        for z, r, mat in ((0.17, 0.040, "land_rubber"), (0.09, 0.034, "land_rubber")):
            q.rod((a + 0.05, 0.007 + r, z), (b + 0.05, 0.007 + r, z), r, mat, 8, 0.0)
            for k in range(5):
                q.cyl((a + 0.35 + k * 0.95 + z, 0.007 + r, z), r + 0.005, 0.07, "ind_zinc", "x", seg=8, r=0.0)
        rail(q, [(a + 0.10, 0.03, 0.225), (-1.2, 0.05, 0.228), (0.2, 0.03, 0.222), (b, 0.06, 0.225)], 0.014, "ind_orange", 5, 3)
        soft(q, (b + 0.27, 0.09, 0.14), (0.50, 0.62, 0.28), "enclosure", 0.03)
        soft(q, (b + 0.27, 0.09, 0.285), (0.42, 0.54, 0.02), "seat", 0.012)
        q.cyl((b + 0.43, 0.09, 0.30), 0.022, 0.02, "dark", "z", seg=8, r=0.0)
        flat(q, [(b + 0.17, 0.10), (b + 0.35, 0.10), (b + 0.26, 0.26)], 0.295 + LIFT, "ind_yellow")
        flat(q, [(b + 0.245, 0.185), (b + 0.285, 0.215), (b + 0.268, 0.172), (b + 0.283, 0.172), (b + 0.245, 0.120), (b + 0.256, 0.160), (b + 0.236, 0.160)],
             0.295 + LIFT * 2, "ink")


def exhaust_shaft():
    """Abluftschacht: aus der Wand, vor der Attika hinauf, Regenhaube. Fußpunkt der Wand im Ursprung."""
    z0, z1, w = 0.30, 0.80, 0.72
    with seen("exhaust_shaft") as q:
        h.plate(q, [(0.0, 0.78), (0.58, 0.78), (z1, 1.00), (z1, 1.52), (z0, 1.52), (z0, 1.36), (0.0, 1.36)], -w * 0.5, w * 0.5, "ind_zinc", plane="zy", bevel=0.012)
        soft(q, (0, 1.07, 0.025), (w + 0.12, 0.70, 0.05), "steel", 0.012)
        top = 6.02
        plain(q, (0, (1.50 + top) * 0.5, 0.55), (w - 0.012, top - 1.50, 0.488), "ind_zinc", "xXzZ")
        for y in (1.52, 2.64, 3.76, 4.88, 6.00):
            soft(q, (0, y, 0.55), (w + 0.07, 0.05, 0.57), "steel", 0.008)
        yard.wires(q, [((s * 0.33, y + 0.06, z1 - 0.006), (-s * 0.33, y + 1.06, z1 - 0.006)) for y in (2.64, 3.76, 4.88) for s in (-1, 1)], 0.010, "ind_zinc")
        for y in (2.1, 3.3, 4.5):
            for x in (-0.30, 0.30):
                plain(q, (x, y, 0.16), (0.05, 0.05, 0.32), "dark", "xXyY")
            plain(q, (0, y, 0.012), (0.74, 0.09, 0.024), "dark")
        plain(q, (0, 6.12, 0.55), (0.60, 0.26, 0.40), "ink", "xXzZ")
        for x in (-0.33, 0.33):
            for z in (0.33, 0.77):
                plain(q, (x, 6.14, z), (0.04, 0.26, 0.04), "steel", "xXzZ")
        lo = [(-0.50, 0.12), (0.50, 0.12), (0.50, 0.98), (-0.50, 0.98)]
        hi = [(-0.16, 0.43), (0.16, 0.43), (0.16, 0.67), (-0.16, 0.67)]
        q.loft([[(x, 6.25, z) for x, z in lo], [(x, 6.29, z) for x, z in lo], [(x, 6.47, z) for x, z in hi]], "ind_zinc")
        rail(q, [(0.30, 6.27, 0.92), (0.33, 6.52, 0.97), (0.27, 6.60, 0.97)], 0.008, "ind_red", 4, 2)   # ein Drachenschwanz hat sich verfangen


def vent_grille():
    """Lüftungsgitter mit schrägen Lamellen, Unterkante bei y = 0."""
    with seen("vent_grille") as q:
        w, hh = 1.25, 0.72
        flat(q, rect(0, hh * 0.5, w - 0.1, hh - 0.1), 0.012, "ink")
        h.frame(q, -w * 0.5 + 0.07, w * 0.5 - 0.07, 0.07, hh - 0.07, [(0.0, 0.0), (0.0, 0.065), (0.012, 0.077), (0.058, 0.077), (0.07, 0.065), (0.07, 0.0)], "steel")
        for k in range(7):
            q.box((0, 0.115 + k * 0.081, 0.040), (w - 0.135, 0.088, 0.010), "ind_zinc", 0.0, (-0.75, 0, 0), 1)
        for x in (-0.2, 0.2):
            plain(q, (x, hh * 0.5, 0.072), (0.025, hh - 0.13, 0.008), "steel", "xXZ")


def roof_ladder():
    """Steigleiter mit Rückenkorb über die Attika; unten sperrt eine Klappe den Aufstieg."""
    z = 0.36
    with seen("roof_ladder") as q:
        for x in (-0.24, 0.24):
            q.tube([(x, 0.34, z), (x, 6.10, z), (x, 6.28, z - 0.04), (x, 6.36, z - 0.16), (x, 6.36, -0.30), (x, 6.28, -0.44), (x, 6.10, -0.48), (x, 5.22, -0.48)],
                   0.024, "ind_yellow", seg=6)
            yard.wires(q, [((x, y, 0.0), (x, y, z)) for y in (0.75, 2.2, 3.6, 4.7)], 0.018, "steel", 5)
            for y in (0.75, 2.2, 3.6, 4.7):
                plain(q, (x, y, 0.008), (0.10, 0.10, 0.016), "steel", "xXyYZ")
        yard.wires(q, [((-0.24, 0.50 + k * 0.29, z), (0.24, 0.50 + k * 0.29, z)) for k in range(20)], 0.016, "steel", 5)
        arc = [(0.38 * math.sin(a), z + 0.34 + 0.34 * -math.cos(a)) for a in [math.pi * (-0.80 + 1.60 * k / 10) for k in range(11)]]
        arc = [(-0.24, z)] + arc + [(0.24, z)]
        for y in (2.55, 3.30, 4.05, 4.80, 5.55, 6.10):
            q.tube([(x, y, zz) for x, zz in arc], 0.013, "ind_yellow", seg=4)
        yard.wires(q, [((arc[k][0], 2.55, arc[k][1]), (arc[k][0], 6.10, arc[k][1])) for k in (3, 5, 6, 7, 9)], 0.010, "ind_yellow", 4)
        soft(q, (0, 1.38, z + 0.035), (0.60, 1.72, 0.03), "ind_yellow", 0.012)            # Sperrklappe
        yard.stripes(q, 0, 0.62, 0.56, 0.14, 5, "ink", z + 0.05 + LIFT)
        flat(q, rect(0, 1.60, 0.50, 1.16), z + 0.05 + LIFT, "white")
        flat(q, arrow(0, 1.86, 0.46), z + 0.05 + LIFT * 2, "ind_blue")
        soft(q, (0.31, 1.28, z + 0.05), (0.09, 0.09, 0.05), "gar_gold", 0.014)            # Vorhängeschloss
        q.tube([(0.285, 1.31, z + 0.05), (0.285, 1.375, z + 0.05), (0.31, 1.395, z + 0.05), (0.335, 1.375, z + 0.05), (0.335, 1.31, z + 0.05)], 0.009, "steel", seg=4)


def drip_bucket():
    """Kondensat tropft aus dem Schlauch in den Eimer; Schlauch von y = 2,5 abwärts."""
    with seen("drip_bucket") as q:
        rail(q, [(0.10, 2.53, 0.40), (0.10, 2.20, 0.40), (0.05, 1.80, 0.34), (0.05, 1.10, 0.10), (0.03, 0.72, 0.09), (0.0, 0.58, 0.20), (0.0, 0.46, 0.29)], 0.014, "gas_hose", 5, 3)
        for y in (1.30, 0.86):
            plain(q, (0.045, y, 0.05), (0.07, 0.03, 0.10), "dark", "xXyYZ")
        h.turned(q, [(0.0, 0.004), (0.125, 0.004), (0.165, 0.30), (0.178, 0.305), (0.178, 0.325), (0.158, 0.325), (0.152, 0.262)], "ind_blue", (0, 0, 0.32), 18)
        with q.on("+y", (0, 0.262, 0.32)) as s:
            flat(s, circle(0, 0, 0.154, 18), 0.0, "water")
        q.tube([(0.17 * math.cos(a), 0.30 - 0.15 * math.sin(a), 0.32 + 0.185 + 0.02 * math.sin(a)) for a in [math.pi * k / 8 for k in range(9)]], 0.006, "steel", seg=4)
        with q.on("+y", (0.10, 0, 0.36)) as s:                                            # Pfütze
            flat(s, [(0.34 * math.cos(math.tau * k / 14) * (1.0 + 0.16 * math.sin(k * 2.3)), 0.22 * math.sin(math.tau * k / 14) * (1.0 + 0.2 * math.cos(k * 1.7))) for k in range(14)], 0.008, "stain")


# --- Halle: Stehung ----------------------------------------------------------------------------------------

def meet_canopy():
    """Vordach 2,9 × 1,3 m auf zwei Pfosten."""
    with seen("meet_canopy") as q:
        bp.lean_to(q, -1.44, 1.44, 2.62, 0.25, 1.30, "ind_yellow", "cream")
        soft(q, (0, 2.545, 0.03), (2.86, 0.09, 0.06), "dark", 0.008)
        soft(q, (0, 2.340, 1.13), (2.86, 0.08, 0.07), "dark", 0.010)
        for x in (-1.34, 1.34):
            soft(q, (x, 1.16, 1.13), (0.07, 2.30, 0.07), "dark", 0.010)
            soft(q, (x, 0.015, 1.13), (0.19, 0.03, 0.19), "dark", 0.008)
            q.rod((x, 2.42, 0.05), (x, 2.33, 1.10), 0.022, "dark", 6, 0.0)
            q.rod((x - math.copysign(0.03, x), 1.90, 1.13), (x - math.copysign(0.42, x), 2.31, 1.13), 0.018, "dark", 6, 0.0)


def bulkhead():
    with seen("bulkhead") as q:
        with q.placed(Matrix.Diagonal((1.35, 0.85, 1.0, 1.0))) as s:
            bp.bulkhead(s, 1.1)


def ash_stand():
    """Standascher: Im Sand stecken durchgebrannte Speicherriegel, einer raucht noch."""
    with seen("ash_stand") as q:
        h.turned(q, [(0.17, 0.0), (0.17, 0.025), (0.15, 0.035), (0.045, 0.045), (0.045, 0.62), (0.14, 0.72), (0.19, 0.80), (0.195, 0.86), (0.175, 0.86), (0.170, 0.82)], "ind_red", seg=16)
        with q.on("+y", (0, 0.822, 0)) as s:
            flat(s, circle(0, 0, 0.172, 16), 0.0, "home_sand")
        for x, z, turn, lean, roll in ((-0.07, 0.03, 0.4, 0.3, 0.2), (0.06, 0.05, -0.7, 0.2, -0.35), (0.01, -0.08, 1.4, -0.2, 0.3), (0.10, -0.05, 2.3, 0.3, 0.1)):
            with q.placed(at(x, 0.815, z, turn, lean, roll)) as s:
                plain(s, (0, 0.05, 0), (0.15, 0.10, 0.008), "od_green", "xXYzZ")
                for k in (-1, 0, 1):
                    plain(s, (k * 0.045, 0.055, 0.0), (0.032, 0.05, 0.020), "ink", "xXyYzZ")
                plain(s, (0.055, 0.092, 0), (0.05, 0.03, 0.013), "od_scorch", "xXYzZ")


def reel_table():
    """Umgekippte Kabeltrommel als Tisch, darauf Pizza und zwei Becher."""
    with seen("reel_table") as q:
        for y in (0.03, 0.62):
            q.cyl((0, y, 0), 0.47, 0.06, "wood", "y", seg=20, r=0.010)
        q.cyl((0, 0.325, 0), 0.23, 0.55, "timber", "y", seg=14, r=0.0)
        for z in (-0.22, -0.075, 0.075, 0.22):                                            # Fugen der Bretter
            r = math.sqrt(0.46 ** 2 - z * z) - 0.02
            bp.flat_top(q, 0, z, r * 2, 0.012, 0.65 + LIFT, "bark")
        with q.placed(at(-0.10, 0.66, 0.04, 0.35)) as s:
            soft(s, (0, 0.012, 0), (0.42, 0.024, 0.42), "card", 0.006)
            with s.placed(at(0, 0.02, -0.21, 0, -0.35)) as t:
                soft(t, (0, 0.21, 0), (0.42, 0.42, 0.014), "card", 0.005)
                flat(t, circle(0, 0.21, 0.13, 12), 0.007 + LIFT, "ind_red")
            with s.on("+y", (0, 0.024, 0)) as t:
                for a0, a1 in ((0.2, 0.95), (1.05, 1.80), (3.3, 4.05)):
                    t.plate([(0, 0)] + [(0.18 * math.cos(a0 + (a1 - a0) * k / 4), 0.18 * math.sin(a0 + (a1 - a0) * k / 4)) for k in range(5)], "home_sun", 0.0, 0.016)
                    m = (a0 + a1) * 0.5
                    for r, d in ((0.12, 0.16), (0.09, -0.12)):
                        flat(t, circle(r * math.cos(m + d), r * math.sin(m + d), 0.022, 7), 0.016 + LIFT, "ind_red")
        for x, z, mat in ((0.27, 0.13, "ind_blue"), (0.18, -0.26, "white")):
            h.turned(q, [(0.0, 0.0), (0.042, 0.0), (0.045, 0.01), (0.045, 0.105), (0.036, 0.105), (0.036, 0.085), (0.0, 0.085)], mat, (x, 0.65, z), 12)
            q.tube([(x + 0.042, 0.735, z), (x + 0.075, 0.73, z), (x + 0.078, 0.69, z), (x + 0.044, 0.672, z)], 0.008, mat, seg=5)


# --- Halle: Rampe, altes Schild, Kartons -----------------------------------------------------------------------

def dock():
    """Blinde Laderampe: Tor in 1,1 m Höhe, Torabdichtung, Puffer, Ampel, Radführungen. Fußpunkt der Wand im Ursprung."""
    y0, y1, hw = 1.08, 2.86, 1.20
    with seen("dock") as q:
        for k in range(4):                                                               # Sektionaltor
            y = y0 + (y1 - y0) * (k + 0.5) / 4
            soft(q, (0, y, 0.045), (hw * 2, (y1 - y0) / 4 - 0.012, 0.05), "cream", 0.012)
            if k != 2:
                flat(q, rect(0, y, hw * 2 - 0.30, 0.05), 0.070 + LIFT, "seat")
        for x in (-0.55, 0.0, 0.55):
            soft(q, (x, y0 + (y1 - y0) * 0.625, 0.072), (0.36, 0.20, 0.016), "ink", 0.006)
        plain(q, (0, (y0 + y1) * 0.5, 0.012), (hw * 2 + 0.1, y1 - y0 + 0.06, 0.022), "ink")
        for s in (-1, 1):                                                                # Polster der Torabdichtung
            q.plate([(s * hw * 0.93, y0 - 0.04), (s * (hw + 0.27), y0 - 0.04), (s * (hw + 0.27), y1 + 0.29), (s * hw, y1 + 0.02)][::s], "land_rubber", 0.0, 0.34, 0.03, 2)
            flat(q, rect(s * (hw + 0.15), (y0 + y1) * 0.5 + 0.02, 0.09, 1.62), 0.34 + LIFT, "ind_yellow")
        q.plate([(-hw - 0.26, y1 + 0.30), (-hw + 0.02, y1 + 0.03), (hw - 0.02, y1 + 0.03), (hw + 0.26, y1 + 0.30)], "land_rubber", 0.0, 0.37, 0.03, 2)
        soft(q, (0, 0.80, 0.105), (3.0, 0.52, 0.13), "steel", 0.014)                      # Rampenkante, Ladeklappe, Puffer
        with q.placed(at(0, 1.06, 0.165, 0, math.radians(-7))) as s:
            soft(s, (0, -0.17, 0.02), (1.50, 0.36, 0.03), "ind_zinc", 0.008)
            yard.stripes(s, 0, -0.29, 1.46, 0.09, 9, "ind_yellow", 0.035 + LIFT)
        soft(q, (0, 1.058, 0.15), (2.20, 0.03, 0.22), "ind_zinc", 0.008)
        for s in (-1, 1):
            for k in range(3):
                soft(q, (s * 1.12, 0.66 + k * 0.145, 0.25), (0.36, 0.135, 0.17), "land_rubber", 0.022)
            for u in (-1, 1):
                q.cyl((s * 1.12 + u * 0.11, 0.805, 0.338), 0.022, 0.014, "steel", "z", seg=6, r=0.0)
            q.tube([(s * 1.42, -0.03, 0.34), (s * 1.42, 0.13, 0.36), (s * 1.42, 0.17, 0.42), (s * 1.42, 0.17, 1.10), (s * 1.44, 0.13, 1.17), (s * 1.47, -0.03, 1.20)],
                   0.052, "ind_yellow", seg=8)
        soft(q, (-1.80, 1.86, 0.075), (0.23, 0.52, 0.15), "ink", 0.03)                    # Ampel, zeigt für immer Rot
        for y, mat in ((1.98, "rear"), (1.74, "hall_leaf")):
            q.cyl((-1.80, y, 0.155), 0.074, 0.03, mat, "z", seg=12, r=0.006)
            q.tube([(-1.80 + 0.088 * math.cos(a), y + 0.088 * math.sin(a), 0.19) for a in [math.pi * k / 6 for k in range(7)]], 0.014, "ink", seg=4)
        rail(q, [(-1.80, 1.60, 0.05), (-1.80, 1.20, 0.045), (-1.72, 0.96, 0.05), (-1.46, 0.90, 0.06)], 0.013, "ink", 5, 3)


def ghost_sign():
    """Schild des Vormieters: verblichen, ein Buchstabe hängt nur noch an einer Schraube."""
    w, hh, size, text = 3.5, 1.02, 0.60, "NFT VAULT"
    with seen("ghost_sign") as q:
        q.plate(rect(0, hh * 0.5, w, hh), "land_galv", 0.0, 0.03, 0.04, 2)
        q.plate(rect(0, hh * 0.5, w - 0.09, hh - 0.09), "ceiling", 0.02, 0.045, 0.03, 2)
        for x, l, wd in ((-1.52, 0.62, 0.05), (-0.62, 0.34, 0.035), (0.14, 0.50, 0.045), (0.98, 0.40, 0.03), (1.47, 0.70, 0.06)):   # Rostfahnen
            flat(q, [(x - wd * 0.5, hh - 0.055), (x + wd * 0.5, hh - 0.055), (x + wd * 0.12, hh - 0.055 - l), (x - wd * 0.12, hh - 0.055 - l)], 0.045 + LIFT, "stain")
        y = 0.60
        for i, (ch, x) in enumerate(bp.spell(text, size)):
            loose = i == 2
            h.letters(q, ch, size, 0.004, "stain" if loose else "silver", at(x + (0 if loose else 0.018), y - (0 if loose else 0.018), 0.045 + LIFT), 0.010, 0.0, res=1)
            if loose:                                                                    # das T baumelt
                h.letters(q, ch, size, 0.05, "lilacroof", at(x + 0.084, y - 0.055, 0.130, 0.0, 0.05, math.radians(24)), 0.012, 0.008, res=1)
                q.cyl((x + 0.17, y + 0.19, 0.11), 0.018, 0.13, "steel", "z", seg=6, r=0.0)
            else:
                h.letters(q, ch, size, 0.05, "lilacroof", at(x, y, 0.045 + 0.055), 0.012, 0.008, res=1)
        for x in (-w * 0.5 + 0.09, w * 0.5 - 0.09):
            for yy in (0.10, hh - 0.10):
                q.cyl((x, yy, 0.05), 0.018, 0.016, "steel", "z", seg=6, r=0.0)


def gpu_pallets():
    """Palette mit leeren Grafikkarten-Kartons, einmal offen und einmal unter einer Plane."""
    rng = random.Random(11)
    for name, layers in (("gpu_pallet", 5), ("gpu_pallet_tarp", 6)):
        with seen(name) as q:
            yard.pallet(q, 0.0, 0.0, 0.0)
            for k in range(layers):
                for x in (-0.3, 0.3):
                    for z in (-0.2, 0.2):
                        covered = name == "gpu_pallet_tarp" and k > 2
                        if covered or (name == "gpu_pallet" and k == layers - 1 and (x > 0 or z < 0)):
                            continue
                        with q.placed(at(x + rng.uniform(-0.012, 0.012), 0.144 + k * 0.215, z + rng.uniform(-0.01, 0.01), rng.uniform(-0.035, 0.035))) as s:
                            carton(s, 0.57, 0.213, 0.375, "card", "tape", "ink" if z > 0 else None, "od_green" if (k + (x > 0)) % 2 else "ind_orange")
            if name == "gpu_pallet":                                                     # oben ein aufgeklappter, gähnend leer
                with q.placed(at(0.30, 0.144 + 4 * 0.215, 0.12, -0.25)) as s:
                    open_carton(s, 0.57, 0.213, 0.375)
            else:
                bp.drape(q, 1.22, 0.82, 0.144 + 6 * 0.215 + 0.01, 0.50, "gar_tarp", seed=0.7)
                for x in (-0.33, 0.33):
                    bp.strap(q, 1.22, 0.82, 0.144 + 6 * 0.215 + 0.01, 0.13, x, "ind_orange", 0.075)


def open_carton(q, w, hh, d, inside="timber"):
    """Leerer Karton mit vier hochstehenden Klappen."""
    t = 0.012
    plain(q, (0, 0.010, 0), (w - 2 * t, 0.016, d - 2 * t), inside)
    for s in (-1, 1):
        plain(q, (0, hh * 0.5, s * (d * 0.5 - t * 0.5)), (w, hh, t), "card")
        plain(q, (s * (w * 0.5 - t * 0.5), hh * 0.5, 0), (t, hh, d - 2 * t), "card")
        with q.placed(at(0, hh, s * (d * 0.5 - t * 0.5), 0, s * 0.75)) as f:
            plain(f, (0, d * 0.24, 0), (w - 0.01, d * 0.48, 0.008), "card")
        with q.placed(at(s * (w * 0.5 - t * 0.5), hh, 0, 0, 0, -s * 1.05)) as f:
            plain(f, (0, d * 0.24, 0), (0.008, d * 0.48, d - 0.01), "card")


# --- Händler ------------------------------------------------------------------------------------------------------

def baler():
    """Kartonpresse 1,7 × 2,9 × 0,95 m; in der Klappe steckt mehr Karton, als hineinpasst."""
    zf = 0.93
    with seen("baler") as q:
        rng = random.Random(4)
        soft(q, (0, 0.17, 0.48), (1.70, 0.26, 0.90), "dark", 0.02)
        for x in (-0.72, 0.72):
            plain(q, (x, 0.02, 0.48), (0.18, 0.04, 0.80), "land_rubber", "xXzZ")
            q.box((x, 1.26, 0.48), (0.26, 1.94, 0.90), "od_green", 0.03, seg=2)
        plain(q, (0, 1.26, 0.06), (1.20, 1.94, 0.05), "ink", "Z")
        q.box((0, 2.31, 0.48), (1.72, 0.30, 0.94), "od_green", 0.035, seg=2)
        soft(q, (0, 0.74, zf - 0.06), (1.20, 0.86, 0.10), "od_green", 0.018)              # Kammertür mit Rippen und Rad
        for y in (0.44, 0.66, 0.88, 1.10):
            soft(q, (0, y, zf + 0.012), (1.12, 0.055, 0.05), "hall_leaf", 0.010)
        for y in (0.46, 1.06):
            q.cyl((-0.60, y, zf + 0.02), 0.035, 0.15, "steel", "y", seg=8, r=0.0)
        q.torus((0.47, 0.77, zf + 0.11), 0.115, 0.014, "ind_red", "z", 14, 5)
        q.rod((0.47, 0.77, zf - 0.02), (0.47, 0.77, zf + 0.12), 0.022, "steel", 8, 0.0)
        yard.wires(q, [((0.47 - 0.11 * math.cos(a), 0.77 - 0.11 * math.sin(a), zf + 0.11), (0.47 + 0.11 * math.cos(a), 0.77 + 0.11 * math.sin(a), zf + 0.11)) for a in (0.4, 1.97)], 0.010, "ind_red")
        soft(q, (0, 1.20, zf - 0.03), (1.20, 0.06, 0.16), "dark", 0.010)
        yard.stripes(q, 0, 1.20, 1.16, 0.048, 9, "ind_yellow", zf + 0.05 + LIFT)
        for k in range(9):                                                               # Kartons quellen heraus
            w, d = rng.uniform(0.34, 0.62), rng.uniform(0.30, 0.5)
            with q.placed(at(rng.uniform(-0.30, 0.30), 1.30 + k * 0.052, zf - 0.16 + rng.uniform(-0.05, 0.12), rng.uniform(-0.6, 0.6), rng.uniform(0.0, 0.38), rng.uniform(-0.22, 0.22))) as s:
                soft(s, (0, 0, 0), (w, 0.026, d), ("card", "timber", "home_rope")[k % 3], 0.006)
        soft(q, (0, 1.42, 0.42), (1.18, 0.40, 0.62), "timber", 0.03)
        loop(q, [(-0.56, 1.86, zf - 0.02), (0.56, 1.86, zf - 0.02), (0.56, 2.13, zf - 0.02), (-0.56, 2.13, zf - 0.02)], 0.016, "ind_yellow", 5)
        yard.grid(q, (0, 1.995, zf - 0.02), (1, 0, 0), (0, 1, 0), 1.12, 0.27, 12, 4, 0.005, "ind_yellow")
        q.cyl((0, 2.48, 0.48), 0.17, 0.06, "dark", "y", seg=14, r=0.008)                  # Zylinder, Schläuche, Pumpe
        q.cyl((0, 2.70, 0.48), 0.115, 0.42, "ind_zinc", "y", seg=14, r=0.015)
        q.cyl((0, 2.92, 0.48), 0.135, 0.05, "dark", "y", seg=14, r=0.010)
        q.box((0.52, 2.59, 0.45), (0.42, 0.27, 0.46), "ind_orange", 0.03, seg=1)
        rail(q, [(0.32, 2.62, 0.55), (0.22, 2.70, 0.62), (0.14, 2.86, 0.60), (0.09, 2.86, 0.52)], 0.020, "land_rubber", 6, 3)
        rail(q, [(0.32, 2.53, 0.62), (0.20, 2.52, 0.66), (0.10, 2.56, 0.60)], 0.020, "land_rubber", 6, 3)
        soft(q, (0.72, 1.55, zf + 0.04), (0.20, 0.42, 0.10), "seat", 0.018)               # Bedienkasten
        q.cyl((0.72, 1.66, zf + 0.105), 0.046, 0.05, "ind_red", "z", seg=10, r=0.010)
        q.cyl((0.72, 1.54, zf + 0.095), 0.026, 0.03, "od_green", "z", seg=8, r=0.0)
        q.cyl((0.72, 1.45, zf + 0.095), 0.026, 0.03, "ink", "z", seg=8, r=0.0)


def bale():
    """Gepresster Ballen: Lagen aus Karton, drei Drähte."""
    rng = random.Random(9)
    w, hh, d, n = 1.12, 0.74, 0.76, 8
    with seen("bale") as q:
        for k in range(n):
            t = hh / n
            q.box((rng.uniform(-0.012, 0.012), t * (k + 0.5), rng.uniform(-0.012, 0.012)), (w - rng.uniform(0.0, 0.05), t * 1.03, d - rng.uniform(0.0, 0.05)),
                  ("card", "timber", "card", "home_rope")[k % 4], 0.014, (0, rng.uniform(-0.02, 0.02), 0), 1)
        for k in range(7):                                                               # einzelne Ecken stehen heraus
            s = rng.choice((-1, 1))
            with q.placed(at(rng.uniform(-0.42, 0.42), rng.uniform(0.12, 0.62), s * (d * 0.5 - 0.02), rng.uniform(-0.4, 0.4), s * rng.uniform(-0.25, 0.25))) as f:
                plain(f, (0, 0, s * 0.03), (rng.uniform(0.12, 0.26), 0.012, 0.11), ("card", "white", "timber", "ind_orange")[k % 4])
        for x in (-0.34, 0.0, 0.34):
            loop(q, [(x, 0.012, d * 0.5 + 0.012), (x, hh + 0.012, d * 0.5 + 0.010), (x, hh + 0.012, -d * 0.5 - 0.010), (x, 0.012, -d * 0.5 - 0.012)], 0.010, "ink")


def return_shelf():
    """Schwerlastregal der Rückgaben mit Wellblechdach und Kopftafel."""
    hw, d = 1.20, 0.60
    zc = d * 0.5 + 0.02
    rng = random.Random(6)
    with seen("return_shelf") as q:
        for x in (-hw, hw):
            for z in (0.05, d - 0.01):
                soft(q, (x, 1.06, z), (0.07, 2.12, 0.06), "ind_blue", 0.008)
            yard.wires(q, [((x, 0.25 + k * 0.62, 0.05 if k % 2 else d - 0.01), (x, 0.87 + k * 0.62, d - 0.01 if k % 2 else 0.05)) for k in range(3)], 0.012, "ind_blue", 4)
        for y in (0.20, 0.86, 1.46):
            for z in (0.04, d):
                soft(q, (0, y, z), (hw * 2 - 0.05, 0.09, 0.04), "ind_orange", 0.008)
            soft(q, (0, y + 0.045, zc), (hw * 2 - 0.05, 0.026, d - 0.05), "wood", 0.006)
        with q.placed(at(0, 0, -0.01)) as s:
            bp.lean_to(s, -1.38, 1.38, 2.34, 0.17, 0.86, "ind_orange", "cream", 0.23)
        soft(q, (0, 1.985, d + 0.045), (1.80, 0.36, 0.03), "white", 0.012)                 # Kopftafel
        flat(q, rect(0, 1.985, 1.72, 0.28), d + 0.06 + LIFT, "ind_blue")

        def put(x, y, z=zc, turn=0.0):
            return q.placed(at(x, y + 0.058, z, turn))

        # unten: Server mit Pflaster, Kabelkiste, Rechner ohne Seitenwand
        with put(-0.68, 0.20, zc, 0.10) as s:
            for k in range(2):
                soft(s, (0, 0.075 + k * 0.15, 0), (0.78, 0.142, 0.46), "bezel" if k else "dark", 0.014)
                for j in range(5):
                    plain(s, (-0.29 + j * 0.105, 0.075 + k * 0.15, 0.233), (0.085, 0.085, 0.012), "ink", "xXyYZ")
                s.cyl((0.31, 0.075 + k * 0.15, 0.236), 0.014, 0.014, "ind_red" if k else "od_green", "z", seg=6, r=0.0)
            for a in (0.75, -0.75):                                                      # Heftpflaster über Kreuz
                with s.placed(at(-0.02, 0.15, 0.244 + (0.004 if a > 0 else 0.0), 0, 0, a)) as t:
                    soft(t, (0, 0, 0), (0.34, 0.085, 0.012), "home_skin", 0.005)
        with put(0.13, 0.20, zc + 0.03, -0.08) as s:
            open_carton(s, 0.46, 0.27, 0.36)
            for k, mat in enumerate(("ind_red", "ind_blue", "ind_yellow", "ink", "white")):
                a = k * 1.3
                pts = [(0.17 * math.cos(a + u) * (0.6 + 0.4 * math.sin(u * 1.7 + k)), 0.20 + 0.12 * math.sin(u * 1.3 + k * 0.9) ** 2 + 0.02 * k, 0.12 * math.sin(a + u)) for u in [j * 0.75 for j in range(9)]]
                s.tube(pts, 0.011, mat, seg=4)
        with put(0.78, 0.20, zc, 0.25) as s:
            soft(s, (0, 0.23, 0), (0.24, 0.46, 0.44), "seat", 0.018)
            plain(s, (0, 0.36, 0.222), (0.18, 0.05, 0.012), "ink")
            plain(s, (0, 0.28, 0.222), (0.18, 0.012, 0.012), "steel")
            s.cyl((0, 0.12, 0.222), 0.022, 0.014, "steel", "z", seg=8, r=0.0)
        # Mitte: Bildschirm mit traurigem Gesicht, Router mit hängender Antenne, Grafikkarte mit Feder
        with put(-0.80, 0.86, zc, 0.18) as s:
            soft(s, (0, 0.012, 0), (0.26, 0.024, 0.20), "ink", 0.008)
            plain(s, (0, 0.07, -0.02), (0.05, 0.12, 0.03), "ink", "xXzZ")
            with s.placed(at(0, 0.27, 0.02, 0, -0.08)) as t:
                soft(t, (0, 0, 0), (0.56, 0.35, 0.04), "ink", 0.014)
                flat(t, rect(0, 0.008, 0.51, 0.29), 0.02 + LIFT, "ind_blue")
                for x in (-0.09, 0.09):
                    flat(t, circle(x, 0.055, 0.020, 8), 0.02 + LIFT * 2, "white")
                yard.wires(t, [((-0.10 + 0.05 * j, -0.055 + 0.035 * math.sin(math.pi * j / 4), 0.034), (-0.10 + 0.05 * (j + 1), -0.055 + 0.035 * math.sin(math.pi * (j + 1) / 4), 0.034)) for j in range(4)], 0.008, "white")
                yard.wires(t, [((0.255, 0.12, 0.032), (0.17, 0.05, 0.032)), ((0.17, 0.05, 0.032), (0.21, -0.02, 0.032)), ((0.17, 0.05, 0.032), (0.12, 0.09, 0.032)), ((0.21, -0.02, 0.032), (0.17, -0.10, 0.032))], 0.004, "white")
        for x, turn, sag in ((-0.18, -0.15, 0), (0.20, 0.2, 1)):
            with put(x, 0.86, zc + 0.02, turn) as s:
                soft(s, (0, 0.035, 0), (0.30, 0.07, 0.20), "ink" if sag else "white", 0.014)
                for k in range(4):
                    plain(s, (-0.09 + k * 0.05, 0.035, 0.102), (0.02, 0.012, 0.010), "ind_red" if k == 3 else "od_green")
                for dx in (-0.11, 0.0, 0.11):
                    if sag and dx > 0:
                        s.tube([(dx, 0.06, -0.09), (dx + 0.02, 0.16, -0.10), (dx + 0.09, 0.20, -0.08), (dx + 0.14, 0.12, -0.05)], 0.010, "ink", seg=5)
                    else:
                        s.rod((dx, 0.05, -0.09), (dx + dx * 0.25, 0.28, -0.11), 0.010, "ink" if sag else "white", 6, 0.0)
        with put(0.78, 0.86, zc, -0.2) as s:
            with s.placed(at(0, 0.15, 0, 0, -0.35)) as t:
                soft(t, (0, 0, 0), (0.54, 0.24, 0.07), "home_beet", 0.016)
                plain(t, (-0.285, 0.0, 0.0), (0.012, 0.30, 0.09), "steel")
                flat(t, circle(-0.13, 0, 0.095, 14), 0.035 + LIFT, "ink")
                with t.placed(at(-0.13, 0, 0.045)) as f:
                    f.rotor(0.088, 0.026, 5, "white", "ink", 0.0, 0.006)
                flat(t, circle(0.13, 0, 0.095, 14), 0.035 + LIFT, "ink")
                t.tube(yard.helix((0.13, 0, 0.04), 0.03, 0.035, 5, 7), 0.006, "steel", seg=4)
                with t.placed(at(0.135, 0.01, 0.225, 0.35, -0.3)) as f:
                    f.rotor(0.088, 0.026, 5, "white", "ink", 0.0, 0.006)
        # oben: smarter Toaster, zwei Pakete, Drucker mit Papierstau
        with put(-0.85, 1.46, zc, 0.1) as s:
            soft(s, (0, 0.12, 0), (0.36, 0.20, 0.22), "gas_teal", 0.045)
            for z in (-0.04, 0.04):
                soft(s, (0, 0.222, z), (0.24, 0.02, 0.035), "ink", 0.0)
            soft(s, (0.03, 0.25, 0.04), (0.17, 0.12, 0.022), "od_scorch", 0.008)
            plain(s, (-0.06, 0.12, 0.112), (0.12, 0.08, 0.010), "ink")
            s.cyl((0.09, 0.12, 0.114), 0.022, 0.016, "steel", "z", seg=8, r=0.0)
        with put(-0.28, 1.46, zc, -0.06) as s:
            carton(s, 0.46, 0.20, 0.38, "card", "tape", None, "ind_red")
            with s.placed(at(0.03, 0.202, 0.0, 0.2)) as t:
                carton(t, 0.36, 0.15, 0.30, "timber", "tape")
        with put(0.55, 1.46, zc, -0.12) as s:
            soft(s, (0, 0.13, 0), (0.50, 0.22, 0.38), "white", 0.030)
            plain(s, (0, 0.10, 0.192), (0.36, 0.05, 0.010), "ink")
            for k in range(5):                                                           # Papierstau
                with s.placed(at(-0.02 + 0.03 * k, 0.10 + 0.014 * k, 0.24, rng.uniform(-0.3, 0.3), 0.45 + 0.1 * k)) as t:
                    plain(t, (0, 0, 0.02), (0.20, 0.004, 0.18), "white" if k % 2 else "note")
            soft(s, (0.16, 0.248, 0.10), (0.12, 0.016, 0.08), "ink", 0.0)
            s.cyl((-0.16, 0.245, 0.12), 0.018, 0.012, "ind_red", "y", seg=6, r=0.0)
        for x, y in ((-0.42, 0.50), (0.93, 0.62), (-0.55, 1.05), (0.33, 0.95), (1.02, 1.05), (-0.08, 1.68), (0.80, 1.60)):   # Rückgabezettel
            plain(q, (x, y - 0.02, d + 0.035), (0.13, 0.08, 0.004), "note")
            flat(q, rect(x, y - 0.01, 0.08, 0.012), d + 0.037 + LIFT, "ind_red")
            flat(q, rect(x, y - 0.035, 0.08, 0.010), d + 0.037 + LIFT, "ink")


# --- Casino --------------------------------------------------------------------------------------------------------

def slot_cab(q, screen):
    """Ausgeschlachteter Automat 0,74 × 1,66 × 0,64: Gehäuse ohne Tür. screen: Walzenfenster zersprungen statt leer."""
    side = [(0.0, 0.0), (0.57, 0.0), (0.57, 0.68), (0.64, 0.74), (0.64, 0.84), (0.50, 0.90), (0.43, 1.38), (0.50, 1.44), (0.50, 1.66), (0.0, 1.66)]
    for a, b in ((-0.37, -0.325), (0.325, 0.37)):
        h.plate(q, side, a, b, "home_beet", 0.035, "zy", 0.006, 2)
    plain(q, (0, 0.83, 0.02), (0.66, 1.62, 0.03), "ink", "zZ")
    for y, z0, z1, mat in ((0.02, 0.01, 0.54, "ink"), (1.645, 0.01, 0.49, "home_beet")):
        plain(q, (0, y, (z0 + z1) * 0.5), (0.66, 0.03, z1 - z0), mat)
    soft(q, (0, 0.40, 0.545), (0.65, 0.54, 0.035), "gar_gold", 0.010)
    soft(q, (0, 0.40, 0.566), (0.50, 0.40, 0.014), "home_beet", 0.006)
    h.poly(q, [(0.13 * math.cos(a) * (1.0 if k % 2 else 0.45), 0.40 + 0.13 * math.sin(a) * (1.0 if k % 2 else 0.45)) for k, a in enumerate([math.pi * 0.1 + math.tau * j / 10 for j in range(10)])],
           0.573 + LIFT, "gar_gold")
    soft(q, (0, 0.09, 0.60), (0.46, 0.09, 0.12), "steel", 0.016)                          # Münzschale
    plain(q, (0, 0.137, 0.605), (0.40, 0.006, 0.08), "ink", "Y")
    soft(q, (0, 0.775, 0.55), (0.65, 0.15, 0.17), "gar_gold", 0.014)
    for k, mat in enumerate(("home_red", "home_sun", "ink", "home_blue")):
        q.cyl((-0.21 + k * 0.14, 0.855, 0.555), 0.036, 0.03 if mat != "ink" else 0.012, mat, "y", seg=8, r=0.0)
    soft(q, (0, 1.545, 0.475), (0.65, 0.20, 0.04), "land_plank_dark", 0.010)              # Kopf, Lampen aus
    for k in range(6):
        q.cyl((-0.27 + k * 0.108, 1.622, 0.50), 0.015, 0.02, "seat", "z", seg=6, r=0.0)
    if screen:
        with q.placed(at(0, 1.14, 0.452, 0, math.radians(-8.3))) as s:
            plain(s, (0, 0, 0), (0.65, 0.46, 0.02), "ink")
            flat(s, rect(0, 0, 0.56, 0.36), 0.010 + LIFT, "home_night")
            hub = Vector((0.08, 0.03))
            for k in range(8):
                a = k * 0.83 + 0.2
                p1 = hub + Vector((math.cos(a), math.sin(a))) * (0.09 + 0.03 * (k % 3))
                p2 = p1 + Vector((math.cos(a + 0.4), math.sin(a + 0.4))) * 0.08
                p2 = Vector((max(-0.27, min(0.27, p2.x)), max(-0.17, min(0.17, p2.y))))
                yard.wires(s, [((*hub, 0.021), (*p1, 0.021)), ((*p1, 0.021), (*p2, 0.021))], 0.004, "white")
    else:
        q.cyl((-0.20, 1.13, 0.27), 0.17, 0.15, "cream", "x", seg=16, r=0.008)             # eine Walze ist noch da
        for a, mat in ((0.35, "home_red"), (-0.45, "home_sun"), (1.1, "home_blue")):
            with q.placed(Matrix.Translation((-0.20, 1.13, 0.27)) @ Matrix.Rotation(-a, 4, "X")) as s:
                plain(s, (0, 0, 0.171), (0.09, 0.09, 0.012), mat)
        q.rod((-0.32, 1.13, 0.27), (0.32, 1.13, 0.27), 0.014, "steel", 6, 0.0)
        for k, mat in enumerate(("home_red", "home_blue", "home_sun", "home_leaf", "white")):
            x = 0.02 + k * 0.065
            rail(q, [(x, 1.32 - 0.04 * (k % 2), 0.05), (x + 0.02, 1.24, 0.26), (x - 0.02 + 0.03 * k, 1.02 + 0.03 * k, 0.40), (x + 0.02 * k, 0.90, 0.54), (x + 0.03 * k - 0.03, 0.88 - 0.05 * k, 0.665), (x + 0.03 * k - 0.05, 0.66 - 0.05 * k, 0.68)],
                 0.010, mat, 4, 3)
    q.cyl((0.385, 0.98, 0.26), 0.055, 0.05, "steel", "x", seg=10, r=0.0)                  # Hebel, verbogen
    q.tube([(0.41, 0.98, 0.26), (0.46, 1.10, 0.30), (0.45, 1.25, 0.40), (0.47, 1.31, 0.52)], 0.015, "steel", seg=6)
    q.merge(lib.ball(0.045), "home_red", Matrix.Translation((0.47, 1.34, 0.54)))


def slots():
    with seen("slot_gutted") as q:                                                       # steht, die Tür lehnt daneben
        slot_cab(q, False)
        with q.placed(at(-0.72, 0.0, 0.36, 0.22, math.radians(-13), 0.0)) as s:
            soft(s, (0, 0.36, 0), (0.62, 0.72, 0.035), "gar_gold", 0.012)
            flat(s, rect(0, 0.42, 0.50, 0.46), 0.0175 + LIFT, "ink")
            for k in range(3):
                flat(s, rect(-0.16 + k * 0.16, 0.42, 0.13, 0.36), 0.0175 + LIFT * 2, "cream")
            for x, mat in ((-0.16, "home_red"), (0.0, "home_red"), (0.16, "home_leaf")):
                flat(s, circle(x, 0.42, 0.045, 10), 0.0175 + LIFT * 3, mat)
    with seen("slot_tilted") as q:                                                       # auf die Seite gefallen
        with q.placed(at(0.83, 0.375, 0.0, 0.0, 0.0, math.pi * 0.5)) as s:
            slot_cab(s, True)
        for x, z, a in ((-0.95, 0.52, 0.3), (-0.80, 0.70, 1.2), (0.30, 0.86, 2.0), (0.52, 0.80, 0.4), (-1.05, 0.30, 0.0)):   # Münzen
            q.cyl((x, 0.010, z), 0.045, 0.014, "gar_gold", "y", seg=10, r=0.0)


def luck_crate():
    """Offene Kiste mit Holzwolle: gebrauchtes Glück, geflickt."""
    w, hh, d = 1.05, 0.50, 0.66
    rng = random.Random(21)
    with seen("luck_crate") as q:
        for k in range(3):
            y = 0.045 + (k + 0.5) * hh / 3
            for s in (-1, 1):
                soft(q, (0, y, s * (d * 0.5 - 0.012)), (w, hh / 3 - 0.012, 0.024), "wood", 0.006)
                plain(q, (s * (w * 0.5 - 0.012), y, 0), (0.024, hh / 3 - 0.012, d - 0.05), "wood", "xXyY")
        for x in (-1, 1):
            for z in (-1, 1):
                plain(q, (x * (w * 0.5 - 0.055), hh * 0.5 + 0.025, z * (d * 0.5 + 0.010)), (0.075, hh + 0.05, 0.022), "timber")
        for z in (-0.2, 0.2):
            plain(q, (0, 0.02, z), (w - 0.1, 0.04, 0.09), "timber", "xXzZ")
        plain(q, (0, hh * 0.86, 0), (w - 0.05, 0.02, d - 0.05), "land_straw", "Y")
        pairs = []
        for k in range(56):                                                              # Holzwolle
            a, x, z = rng.uniform(0, math.tau), rng.uniform(-0.46, 0.46), rng.uniform(-0.27, 0.27)
            l = rng.uniform(0.07, 0.15)
            pairs.append(((x, hh * 0.86, z), (max(-0.55, min(0.55, x + l * math.cos(a))), hh * 0.86 + rng.uniform(0.03, 0.10), z + l * math.sin(a))))
        yard.wires(q, pairs, 0.007, "land_straw", 3)
        with q.placed(at(-0.30, hh + 0.12, 0.06, 0.25, -0.35)) as s:                      # Hufeisen mit Pflaster
            pts = [(0.115 * math.sin(a), -0.13 * math.cos(a) + 0.02, 0) for a in [math.pi * (-0.80 + 1.60 * k / 12) for k in range(13)]]
            s.tube(pts, 0.026, "od_rust", seg=6, flat=0.7)
            soft(s, (0.0, -0.11, 0.0), (0.075, 0.07, 0.052), "home_skin", 0.008)
        with q.placed(at(0.06, hh + 0.15, 0.0, -0.1, -0.25)) as s:                        # Kleeblatt, das vierte Blatt ist angeklebt
            for k in range(4):
                a = math.pi * 0.25 + k * math.pi * 0.5
                for e in (-0.42, 0.42):
                    s.cyl((0.085 * math.cos(a + e), 0.085 * math.sin(a + e), 0.0), 0.052, 0.022 if k else 0.034, "home_leaf" if k else "home_salad", "z", seg=10, r=0.0)
            s.cyl((0, 0, 0), 0.055, 0.012, "home_leaf_dark", "z", seg=8, r=0.0)
            s.rod((0, 0, 0), (0.05, -0.22, 0), 0.010, "home_leaf_dark", 5, 0.0)
            with s.placed(at(0.055, 0.055, 0.016, 0, 0, -0.75)) as t:
                soft(t, (0, 0, 0), (0.12, 0.035, 0.008), "white", 0.0)
        for x, z, turn, lean in ((0.32, 0.10, 0.5, 0.3), (0.42, -0.10, -0.4, -0.2)):      # Plüschwürfel
            with q.placed(at(x, hh + 0.05, z, turn, lean)) as s:
                s.box((0, 0, 0), (0.17, 0.17, 0.17), "home_pink", 0.030, seg=1)
                for a, b in ((-0.04, 0.04), (0.04, -0.04), (0, 0)):
                    flat(s, circle(a, b, 0.017, 6), 0.085 + LIFT, "white")
                with s.on("+y", (0, 0.085, 0)) as t:
                    flat(t, circle(0, 0, 0.020, 6), LIFT, "white")
        with q.placed(at(0.0, 0.0, -d * 0.5 - 0.17, 0.0, math.radians(-14))) as s:        # Deckel lehnt hinten an
            for k in range(3):
                soft(s, (0, 0.12 + k * 0.225, 0), (w, 0.215, 0.022), "wood", 0.006)
            for x in (-0.38, 0.38):
                plain(s, (x, 0.345, 0.020), (0.08, 0.62, 0.018), "timber")


def loser_bin():
    """Mülltonne, randvoll mit Verliererscheinen."""
    rng = random.Random(13)
    with seen("loser_bin") as q:
        lo, hi = (0.24, 0.24), (0.32, 0.34)
        ring = lambda a, b, y, c=0.05: [(sx * (a - (c if i else 0)), y, sz * (b - (0 if i else c))) for sx, sz, order in
                                        ((-1, -1, (0, 1)), (1, -1, (1, 0)), (1, 1, (0, 1)), (-1, 1, (1, 0))) for i in order]
        q.loft([ring(*lo, 0.07), ring(*hi, 0.93)], "od_green")
        q.loft([ring(hi[0] + 0.03, hi[1] + 0.03, 0.91), ring(hi[0] + 0.03, hi[1] + 0.03, 0.965)], "od_green")
        plain(q, (0, 0.967, 0), (0.62, 0.004, 0.66), "ink", "Y")
        for x in (-0.25, 0.25):
            q.cyl((x, 0.10, -0.25), 0.10, 0.06, "land_rubber", "x", seg=12, r=0.010)
        q.rod((-0.25, 0.10, -0.25), (0.25, 0.10, -0.25), 0.014, "steel", 6, 0.0)
        with q.placed(at(0, 0.965, -0.36, 0, math.radians(-12))) as s:                    # Deckel steht offen
            s.box((0, 0.36, 0), (0.70, 0.72, 0.035), "od_green", 0.014, seg=1)
            soft(s, (0, 0.70, 0.02), (0.30, 0.05, 0.06), "od_green", 0.012)
        soft(q, (0, 0.92, -0.40), (0.50, 0.05, 0.06), "od_green", 0.012)
        mats = ("white", "note", "white", "home_pink", "white", "gas_teal")
        q.merge(lib.ball(1.0), "white", Matrix.Translation((0, 0.95, 0.02)) @ Matrix.Diagonal((0.24, 0.12, 0.25, 1.0)))
        for k in range(66):                                                              # am Rand dichter, damit die Kuppe verschwindet
            a, r = k * 2.4 + rng.uniform(-0.2, 0.2), 0.31 * rng.random() ** 0.38
            y = 0.965 + 0.13 * math.sqrt(max(0.0, 1.0 - (r / 0.31) ** 2)) + rng.uniform(0.0, 0.02)
            bp.ticket(q, r * math.cos(a), y, 0.02 + r * math.sin(a), rng.uniform(0, 6), r * 1.5 * math.sin(a) + rng.uniform(-0.25, 0.25), mats[k % 6], roll=-r * 1.5 * math.cos(a))
        floor = []
        while len(floor) < 12:                                                           # Scheine am Boden, keiner auf dem anderen
            a, r = rng.uniform(-0.3, math.pi + 0.3), rng.uniform(0.42, 0.95)
            x, z = r * math.cos(a), 0.15 + r * math.sin(a) * 0.6
            if all(math.hypot(x - u, z - v) > 0.16 for u, v in floor):
                floor.append((x, z))
                bp.ticket(q, x, 0.006, z, rng.uniform(0, 6), 0.0, mats[len(floor) % 6])
        with q.placed(at(0, 0.60, 0.306, 0, math.radians(6.7))) as s:                     # Aufkleber
            s.plate(rect(0, 0, 0.42, 0.26), "white", 0.0, 0.008, 0.02, 2)


def staff_bell():
    """Klingelkasten neben dem Personaleingang."""
    with seen("staff_bell") as q:
        q.plate(rect(0, 0, 0.20, 0.32), "gar_gold", 0.0, 0.025, 0.03, 3)
        for k in range(4):
            plain(q, (0, 0.105 - k * 0.026, 0.026), (0.11, 0.010, 0.010), "ink", "yYZ")
        q.cyl((0, -0.055, 0.035), 0.052, 0.03, "dark", "z", seg=14, r=0.006)
        q.cyl((0, -0.055, 0.052), 0.036, 0.03, "home_red", "z", seg=12, r=0.010)
        rail(q, [(0.0, 0.15, 0.010), (0.0, 0.40, 0.012), (0.06, 0.55, 0.012), (0.06, 1.10, 0.012)], 0.010, "ink", 4, 2)


def gooseneck():
    with seen("gooseneck") as q:
        h.wall_lamp(q, "ink", "light", 1.9)


def neon_exit():
    """Leuchttafel mit Röhrenrand; der Pfeil zeigt in die Tonne darunter. Mitte der Tafel im Ursprung."""
    w, hh = 2.30, 0.66
    with seen("neon_exit") as q:
        for x in (-0.80, 0.80):
            soft(q, (x, 0.0, 0.03), (0.07, 0.86, 0.06), "steel", 0.008)
        q.plate(rect(0, 0, w, hh), "ink", 0.06, 0.12, 0.12, 4)
        edge = lib.rounded(rect(0, 0, w - 0.10, hh - 0.10), 0.09, 3)
        pts = [Vector((x, y, 0.15)) for x, y in edge]
        q.tube(pts[1:] + pts[:1] + [pts[1] + (pts[2] - pts[1]) * 0.01], 0.017, "casino_neon", seg=6)
        for x, y in ((-0.95, 0.28), (0.0, 0.28), (0.95, 0.28), (-0.95, -0.28), (0.0, -0.28), (0.95, -0.28)):
            q.cyl((x, y, 0.135), 0.012, 0.04, "white", "z", seg=6, r=0.0)
        # Pfeil: gebogene Röhre nach unten, die Spitze ist durchgebrannt
        x = -0.86
        q.tube(yard.curve([(x + 0.36, -0.42, 0.13), (x + 0.12, -0.46, 0.14), (x, -0.62, 0.15), (x, -0.98, 0.15)], 5), 0.017, "gar_neon_blue", seg=6)
        q.tube([(x - 0.15, -0.80, 0.15), (x, -1.01, 0.155), (x + 0.15, -0.80, 0.15)], 0.017, "gar_neon_blue", seg=6)
        for y in (-0.60, -0.92):
            plain(q, (x, y, 0.07), (0.04, 0.03, 0.13), "steel", "xXyYZ")
        q.rod((x + 0.36, -0.42, 0.13), (x + 0.36, -0.30, 0.10), 0.017, "steel", 6, 0.0)
        soft(q, (0.62, 0.50, 0.10), (0.40, 0.20, 0.18), "dark", 0.020)                    # Trafo, Kabel
        for k in range(4):
            plain(q, (0.50 + k * 0.08, 0.50, 0.193), (0.03, 0.15, 0.014), "ink", "xXyYZ")
        rail(q, [(0.44, 0.52, 0.10), (0.20, 0.56, 0.09), (-0.05, 0.44, 0.08), (-0.10, 0.30, 0.09)], 0.012, "home_red", 5, 3)
        rail(q, [(0.82, 0.50, 0.10), (1.05, 0.48, 0.07), (1.28, 0.30, 0.03), (1.30, -0.40, 0.02), (1.28, -1.20, 0.02), (1.30, -2.10, 0.02)], 0.014, "ink", 5, 4)
        soft(q, (1.30, -2.18, 0.03), (0.13, 0.18, 0.06), "seat", 0.014)
        for y in (-0.2, -1.0, -1.7):
            plain(q, (1.295, y, 0.022), (0.06, 0.022, 0.044), "steel", "xXyYZ")


def kitchen_vent():
    """Küchenabluft: Rohr aus der Wand bis über das Gesims, y = 0 ist die Rohrmitte an der Wand."""
    with seen("kitchen_vent") as q:
        q.plate(circle(0, 0, 0.27, 18), "steel", 0.0, 0.03)
        q.tube([(0, 0, 0.0), (0, 0, 0.14), (0, 0.03, 0.22), (0, 0.10, 0.29), (0, 0.20, 0.32), (0, 2.45, 0.32)], 0.165, "ind_zinc", seg=14)
        for y in (0.30, 1.05, 1.80, 2.40):
            q.cyl((0, y, 0.32), 0.182, 0.05, "steel", "y", seg=14, r=0.0)
        for y in (0.62, 1.32):
            plain(q, (0, y, 0.09), (0.05, 0.05, 0.18), "dark", "xXyY")
            q.cyl((0, y, 0.32), 0.176, 0.035, "dark", "y", seg=14, r=0.0)
            plain(q, (0, y, 0.010), (0.20, 0.12, 0.020), "dark")
        q.cyl((0, 2.52, 0.32), 0.11, 0.16, "ink", "y", seg=10, r=0.0)
        h.turned(q, [(0.0, 2.58), (0.27, 2.58), (0.275, 2.60), (0.0, 2.76)], "ind_zinc", (0, 0, 0.32), 14)
        for x, l in ((-0.10, 0.44), (0.02, 0.62), (0.12, 0.34)):                          # Fettnasen
            flat(q, [(x - 0.035, -0.22), (x + 0.035, -0.22), (x + 0.008, -0.22 - l), (x - 0.008, -0.22 - l)], LIFT, "home_beet")


def saint_mural():
    """Wandgemälde 2,2 × 3,2 m: Sankt Runway, Schutzheiliger der Series A. Unterkante bei y = 0."""
    rng = random.Random(2)
    with seen("saint_mural") as q:
        z = 0.0045

        def lay(pts, mat, k):
            flat(q, pts, z * k, mat)

        # Bogenfeld mit unregelmäßigem Rand, wie auf Putz gerollt
        arch = [(-1.06, 0.0), (1.06, 0.0), (1.08, 0.7), (1.05, 1.4), (1.06, 2.05)] + [(1.04 * math.cos(a), 2.10 + 1.04 * math.sin(a)) for a in [math.pi * k / 16 for k in range(1, 16)]] + [(-1.06, 2.05), (-1.04, 1.3), (-1.08, 0.6)]
        lay(arch, "gar_mustard", 1)
        lay(lib.inset(arch, 0.07), "home_night", 2)
        for k in range(16):                                                              # Strahlen
            a = math.tau * (k + 0.5) / 16
            r1 = 0.86 if k % 2 else 0.98
            c, s = math.cos(a), math.sin(a)
            n = Vector((-s, c)) * 0.052
            lay([(0.50 * c - n.x, 1.98 + 0.50 * s - n.y), (r1 * c, 1.98 + r1 * s), (0.50 * c + n.x, 1.98 + 0.50 * s + n.y)], "home_sun" if k % 2 else "gar_gold", 3)
        lay(circle(0, 1.98, 0.60, 28), "gar_gold", 4)                                     # Heiligenschein als Münze
        lay(circle(0, 1.98, 0.53, 28), "home_sun", 5)
        robe = [(-0.74, 0.42), (0.74, 0.42), (0.70, 0.80), (0.60, 1.20), (0.46, 1.52), (-0.46, 1.52), (-0.60, 1.20), (-0.70, 0.80)]
        lay(lib.rounded(robe, 0.10, 3), "home_red", 6)
        lay([(-0.22, 0.44), (0.22, 0.44), (0.16, 1.40), (-0.16, 1.40)], "cream", 7)
        body = [(0.47 * math.cos(a) * (1.0 + 0.04 * math.sin(a)), 1.84 + 0.50 * math.sin(a)) for a in [math.tau * k / 28 for k in range(28)]]
        lay(body, "blush", 8)                                                            # Kopf
        lay([(0.27 * math.cos(a), 1.66 + 0.20 * math.sin(a)) for a in [math.tau * k / 18 for k in range(18)]], "home_skin", 9)
        for s in (-1, 1):
            lay([(s * 0.17 + 0.095 * math.cos(a), 1.96 + 0.115 * math.sin(a)) for a in [math.tau * k / 14 for k in range(14)]], "white", 9)
            lay(circle(s * 0.17, 2.005, 0.052, 10), "ink", 10)                             # Blick zum Himmel
            lay(circle(s * 0.17 + 0.016, 2.028, 0.015, 6), "white", 11)
            lay(circle(s * 0.33, 1.80, 0.055, 10), "home_pink", 10)
            lay([(s * 0.10, 2.13), (s * 0.24, 2.10), (s * 0.24, 2.125), (s * 0.10, 2.16)][::s], "home_beet", 9)
        lay([(-0.08, 1.735), (-0.03, 1.712), (0.03, 1.712), (0.08, 1.735), (0.03, 1.728), (-0.03, 1.728)], "home_beet", 10)
        # Hände halten die Grafikkarte wie ein Heiligtum
        lay(rect(0, 1.08, 0.86, 0.40), "ink", 8)
        lay(rect(0, 1.08, 0.80, 0.34), "od_green", 9)
        for x in (-0.21, 0.21):
            lay(circle(x, 1.08, 0.135, 16), "ink", 10)
            for pts in tech.blades(0.118, 0.034, 5, 0.5, x, 1.08, 2):
                lay(pts, "white", 11)
        for s in (-1, 1):
            lay(circle(s * 0.43, 1.04, 0.105, 12), "blush", 11)
            lay([(s * 0.60, 1.18), (s * 0.44, 0.92), (s * 0.52, 0.80), (s * 0.70, 0.96)][::-s], "home_red", 10)
        for x, y, hh in ((-0.86, 0.46, 0.46), (0.86, 0.46, 0.34), (-0.68, 0.40, 0.24), (0.70, 0.40, 0.50)):   # Kerzen
            lay(rect(x, y + hh * 0.5, 0.085, hh), "cream", 10)
            lay([(x - 0.032, y + hh + 0.03), (x, y + hh + 0.005), (x + 0.032, y + hh + 0.03), (x, y + hh + 0.13)], "od_flame", 11)
        ribbon = [(-0.98, 0.10), (0.98, 0.10), (0.92, 0.25), (0.98, 0.42), (-0.98, 0.42), (-0.92, 0.25)]
        lay(ribbon, "cream", 11)
        for x, y, r in ((-0.88, 1.52, 0.11), (0.84, 2.62, 0.13), (0.92, 1.30, 0.08), (-0.52, 2.98, 0.09), (0.36, 0.60, 0.07)):   # Putz ist abgeplatzt
            n = 9
            lay([(x + r * rng.uniform(0.65, 1.2) * math.cos(math.tau * k / n), y + r * rng.uniform(0.6, 1.15) * math.sin(math.tau * k / n)) for k in range(n)], "home_stone", 12)
            lay([(x + r * 0.62 * rng.uniform(0.7, 1.1) * math.cos(math.tau * k / 7), y + r * 0.62 * rng.uniform(0.7, 1.1) * math.sin(math.tau * k / 7)) for k in range(7)], "od_rust", 13)


# --- Zusammenbau ------------------------------------------------------------------------------------------------------

GROUPS = {
    "kuehlung": ["ac_twin", "cool_tray", "exhaust_shaft", "vent_grille", "roof_ladder", "drip_bucket"],
    "stehung": ["meet_canopy", "bulkhead", "ash_stand", "reel_table", "pivot_board", "board", "board_long", "board_small"],
    "westwand": ["dock", "ghost_sign", "gpu_pallet", "gpu_pallet_tarp"],
    "haendler": ["baler", "bale", "return_shelf"],
    "casino": ["slot_gutted", "slot_tilted", "luck_crate", "loser_bin"],
    "casino_wand": ["staff_bell", "gooseneck", "neon_exit", "kitchen_vent", "saint_mural"],
}

stage = lib.Stage("SWF_Rueckseiten", "backs.glb", "Rueckseiten")
for make in (boards, ac_twin, cool_tray, exhaust_shaft, vent_grille, roof_ladder, drip_bucket, meet_canopy, bulkhead, ash_stand, reel_table,
             dock, ghost_sign, gpu_pallets, baler, bale, return_shelf, slots, luck_crate, loser_bin, staff_bell, gooseneck, neon_exit, kitchen_vent, saint_mural):
    make()
tech.shelve(0.4)
result = stage.finish()
print("RUECKSEITEN", result["tris"], result["total"], result["size"])
if "--preview" in sys.argv:
    lib.tint_material()
    lib.closeups(stage, sys.argv[sys.argv.index("--preview") + 1], GROUPS, (0.35, 0.18, -0.9))
