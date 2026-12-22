"""Sonne, Wind und Batterien: Solarfeld „Sunk Cost Solar“ und Windpark „Hot Air Ridge“.

Ergebnis: assets/models/renewables.glb (Vorderseite +Z, Fuß auf y = 0) und assets/models/mop.glb (Gegenstand)
    rn_gate, rn_gate_wing, rn_chain, rn_forsale   Einfahrt: Torbogen mit Tafel, Torflügel, Kette, Verkaufsschild
    rn_fence, rn_fence_end, rn_wire_reel          Weidezaun, 4 m je Feld entlang +X
    rn_frame, rn_frame_rusty                      leeres Tischgestell zu „SolarPanel“ aus town.glb
    rn_pallet, rn_spool, rn_cone                  Baustelle
    rn_inverter                                   Wechselrichter am Kopf jeder Reihe (Unterteil „LedInv“)
    rn_container, rn_big_battery                  Batterien; die Ladeanzeige setzt BatteryGauge in die Aussparung
    rn_shed, rn_wallmop                           Unterstand mit Haken, Eimer und Wassertank; Wischer an der Wand
    rn_brake                                      Rotorbremse am Turmfuß (Unterteile „Lever“, „LedBrake“)
    rn_sign                                       Tafel an der Ridge Road (Unterteil „Pinwheel“ dreht im Wind)
    mop                                           Fensterwischer am Teleskopstiel (Unterteil „Slide“ fährt aus)
Türme, Rotoren und Paneele kommen weiter aus town.glb (build_town.py).

    blender -b --factory-startup -P tools/blender/build_renewables.py -- --preview <ordner>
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
from tech_parts import Model

TILT = math.radians(28)       # wie SolarPanel in build_town.py
rnd = random.Random(4)


# --- Einfahrt -------------------------------------------------------------------------------------

def gate():
    p = Model("rn_gate")
    for s in (-1, 1):
        p.box((s * 3.4, 0.15, 0), (0.7, 0.3, 0.7), "concrete", 0.04)
        p.box((s * 3.4, 2.6, 0), (0.2, 5.0, 0.2), "land_galv", 0.03)
        p.box((s * 3.4, 5.13, 0), (0.28, 0.06, 0.28), "land_rust", 0.02, seg=1)
        p.rod((s * 3.4, 3.35, 0), (s * 2.55, 3.72, 0), 0.05, "land_rust", 8, 0.0)       # Knagge
        p.box((s * 3.4, 1.0, 0.105), (0.16, 0.5, 0.02), "land_rust", 0.0)                 # Rostfahnen
        p.box((s * 3.4, 3.9, -0.105), (0.14, 0.7, 0.02), "land_rust", 0.0)
    p.box((0, 3.62, 0), (6.9, 0.12, 0.12), "land_galv", 0.02, seg=1)
    p.box((0, 4.98, 0), (6.9, 0.12, 0.12), "land_galv", 0.02, seg=1)
    # Tafel aus vier Brettern, keines ganz gerade
    for i, (dx, tone) in enumerate(((0.02, "land_white"), (-0.03, "sig_cream"), (0.01, "land_white"), (-0.01, "sig_cream"))):
        p.box((dx, 3.845 + i * 0.302, 0), (6.1, 0.296, 0.07), tone, 0.018, rot=(0, 0, 0.0025 * (-1) ** i), seg=1)
    for s in (-1, 1):
        p.box((s * 2.2, 4.3, -0.06), (0.12, 1.3, 0.05), "land_plank_dark", 0.01, seg=1)
        for z in (0.04, -0.04):
            for y in (3.85, 4.15, 4.45, 4.75):
                p.cyl((s * 2.9, y, z), 0.022, 0.012, "land_rust", "z", seg=8, r=0.0)
    # Sonne aus Blech über der Mitte
    p.cyl((0, 5.42, 0), 0.34, 0.05, "land_yellow", "z", seg=24, r=0.012)
    for k in range(9):
        a = math.pi * (k + 0.5) / 9
        d = Vector((math.cos(a), math.sin(a), 0))
        p.box(Vector((0, 5.42, 0)) + d * 0.52, (0.2, 0.065, 0.035), "land_orange", 0.015, rot=(0, 0, a), seg=1)
    p.build()


def gate_lamp():
    """Hoflampe am Arm, Fuß auf dem oberen Querrohr des Tors, leuchtet nach hinten unten auf die Tafel."""
    p = Model("rn_gate_lamp")
    p.box((0, 0.02, 0), (0.1, 0.04, 0.16), "land_rust", 0.01, seg=1)
    pts = [(0, 0.02, 0), (0, 0.32, 0.04), (0, 0.48, 0.17), (0, 0.56, 0.4), (0, 0.54, 0.62), (0, 0.42, 0.768)]
    for a, b in zip(pts, pts[1:]):
        p.rod(a, b, 0.022, "land_galv_dark", 8, 0.0)
        p.merge(lib.ball(0.024), "land_galv_dark", Matrix.Translation(Vector(b)))
    with p.placed(Matrix.Translation(Vector((0, 0.32, 0.7))) @ Matrix.Rotation(0.6, 4, "X")) as q:
        q.turned([(-0.035, 0.0), (-0.035, 0.14), (-0.052, 0.17), (-0.03, 0.175), (0.05, 0.075), (0.085, 0.05), (0.125, 0.045), (0.125, 0.0)], "ind_blue", (0, 0, 0), "y", 20)
        q.turned([(-0.07, 0.0), (-0.062, 0.07), (-0.042, 0.115), (-0.03, 0.125), (-0.03, 0.0)], "light", (0, 0, 0), "y", 16)
    p.build()


def gate_wing():
    """Drehpunkt am Pfosten, Flügel entlang +X."""
    p = Model("rn_gate_wing")
    w, h = 3.2, 1.65
    for y in (0.22, h):
        p.rod((0.05, y, 0), (w, y, 0), 0.035, "land_galv", 8, 0.0)
    p.rod((0.05, 0.95, 0), (w, 0.95, 0), 0.02, "land_galv", 6, 0.0)
    for x in (0.05, w):
        p.rod((x, 0.12, 0), (x, h + 0.05, 0), 0.04, "land_galv", 8, 0.0)
    for k in range(1, 12):
        p.rod((0.05 + k * (w - 0.05) / 12, 0.22, 0), (0.05 + k * (w - 0.05) / 12, h, 0), 0.011, "land_galv_dark", 5, 0.0)
    p.rod((0.1, 0.26, 0.03), (w - 0.05, h - 0.05, 0.03), 0.02, "land_rust", 6, 0.0)
    for y in (0.45, 1.4):
        p.cyl((0.0, y, 0), 0.055, 0.14, "land_rust", "y", seg=10)
    p.cyl((w - 0.12, 0.1, 0), 0.1, 0.05, "land_rubber", "z", seg=14)                       # Laufrolle
    p.build()


def chain():
    p = Model("rn_chain")
    for z in (0.075, -0.075):                                                             # zweimal um beide Rahmen
        pts = [(-0.16 + 0.32 * k / 10, 0.98 - 0.09 * math.sin(math.pi * k / 10), z) for k in range(11)]
        for a, b in zip(pts, pts[1:]):
            q = (Vector(a) + Vector(b)) * 0.5
            p.torus(q, 0.022, 0.007, "ind_zinc", "z" if pts.index(a) % 2 else "y", 10, 5)
    for x in (-0.16, 0.16):
        p.rod((x, 0.98, -0.075), (x, 0.98, 0.075), 0.014, "ind_zinc", 6, 0.0)
    p.box((0, 0.76, 0.095), (0.13, 0.12, 0.05), "gas_brass", 0.015)
    p.torus((0, 0.83, 0.095), 0.04, 0.011, "ind_zinc", "z", 14, 6)
    p.box((0, 0.75, 0.123), (0.018, 0.04, 0.004), "ink", 0.0)
    p.build()


def forsale():
    p = Model("rn_forsale")
    p.box((0, 0, 0), (1.5, 0.86, 0.035), "land_red", 0.012, rot=(0, 0, -0.05), seg=1)
    p.box((0, 0, 0.02), (1.38, 0.74, 0.012), "land_white", 0.006, rot=(0, 0, -0.05), seg=1)
    for x, y in ((-0.66, 0.36), (0.62, 0.3)):                                             # Draht
        p.rod((x, y, 0), (x * 0.95, y + 0.3, 0), 0.008, "ind_rust", 5, 0.0)
    p.build()


def fence():
    p = Model("rn_fence")
    p.box((0, 0.68, 0), (0.05, 1.5, 0.06), "land_rust", 0.01, seg=1)
    p.box((0, 1.38, 0), (0.056, 0.12, 0.066), "land_white", 0.01, seg=1)
    for i, y in enumerate((0.32, 0.62, 0.92, 1.22)):
        sag = 0.02 + 0.012 * (i % 2)
        p.tube([(4.0 * k / 6, y - sag * math.sin(math.pi * k / 6), 0.035) for k in range(7)], 0.0085, "land_galv", seg=4)
    p.build()
    e = Model("rn_fence_end")
    e.box((0, 0.72, 0), (0.11, 1.6, 0.11), "land_plank_dark", 0.02, seg=1)
    e.rod((0.05, 1.2, 0), (0.95, 0.02, 0), 0.04, "land_plank", 7, 0.0)
    e.build()
    r = Model("rn_wire_reel")
    for z in (-0.16, 0.16):
        r.cyl((0, 0.34, z), 0.34, 0.03, "land_plank", "z", seg=18, r=0.006)
    r.cyl((0, 0.34, 0), 0.23, 0.3, "land_galv", "z", seg=16, r=0.0)
    for k in range(5):
        r.torus((0, 0.34, -0.12 + k * 0.06), 0.232, 0.012, "land_galv_dark", "z", 18, 4)
    r.tube([(0.2, 0.2, 0.05), (0.5, 0.03, 0.12), (0.95, 0.02, 0.0), (1.35, 0.02, 0.22), (1.6, 0.05, 0.1)], 0.0085, "land_galv", seg=4)
    r.build()


# --- Reihen ---------------------------------------------------------------------------------------

def tilted(p, x, z, size, mat, y=1.6, r=0.01):
    """Teil auf der schrägen Ebene der Paneele; z = Weg entlang der Schräge."""
    c = Vector((x, y - math.sin(TILT) * z, math.cos(TILT) * z))
    p.box(c, size, mat, r, rot=(TILT, 0, 0), seg=1)


def frame(name, post, rail, broken=False):
    p = Model(name)
    for x in (-1.9, 1.9):
        p.cyl((x, 0.7, 0), 0.09, 1.8, post, seg=8, r=0.0)
        if not (broken and x > 0):
            tilted(p, x, 0.0, (0.09, 0.09, 2.7), rail)
    if broken:                                                                 # eine Schiene ist abgerutscht
        p.box((1.55, 0.62, 0.95), (0.09, 0.09, 2.5), rail, 0.01, rot=(TILT + 0.42, 0.5, 0), seg=1)
        tilted(p, -0.35, -1.0, (3.1, 0.07, 0.09), rail, 1.66)
        p.box((0.7, 0.09, 1.5), (3.4, 0.07, 0.09), rail, 0.01, rot=(0, 0.35, 0.02), seg=1)
    else:
        for z in (-1.05, 0.0, 1.05):
            tilted(p, 0.0, z, (5.9, 0.07, 0.09), rail, 1.66)
    p.build()


def pallet():
    p = Model("rn_pallet")
    for z in (-1.1, 0, 1.1):
        p.box((0, 0.06, z), (1.9, 0.1, 0.12), "land_plank", 0.01, seg=1)
    for x in (-0.82, -0.41, 0, 0.41, 0.82):
        p.box((x, 0.13, 0), (0.24, 0.035, 2.75), "land_plank", 0.008, seg=1)
    for k in range(9):
        p.box((0.01 * (-1) ** k, 0.185 + k * 0.062, 0.008 * (k % 3)), (1.8, 0.05, 2.7), "home_panel" if k % 2 else "ind_zinc", 0.008, seg=1)
    top = 0.185 + 9 * 0.062
    p.box((0, top - 0.02, 0), (1.84, 0.03, 2.74), "card", 0.006, seg=1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * 0.9, 0.44, sz * 1.35), (0.06, 0.6, 0.06), "card", 0.008, seg=1)
    for z in (-0.75, 0.75):
        p.box((0, 0.42, z), (1.94, top - 0.13, 0.05), "ind_yellow", 0.004, seg=1)
    p.build()
    s = Model("rn_spool")
    for x in (-0.36, 0.36):
        s.cyl((x, 0.6, 0), 0.6, 0.06, "land_plank", "x", seg=22, r=0.01)
        s.cyl((x * 1.1, 0.6, 0), 0.12, 0.05, "ind_rust", "x", seg=12, r=0.0)
    s.cyl((0, 0.6, 0), 0.4, 0.68, "land_orange", "x", seg=20, r=0.0)
    for k in range(9):
        s.torus((-0.29 + k * 0.0725, 0.6, 0), 0.4, 0.034, "land_orange", "x", 20, 6)
    s.build()
    c = Model("rn_cone")
    c.box((0, 0.025, 0), (0.42, 0.05, 0.42), "land_rubber", 0.015, seg=1)
    c.turned([(0.05, 0.0), (0.05, 0.16), (0.30, 0.095), (0.30, 0.0)], "land_orange", (0, 0, 0), "y", 16)
    c.turned([(0.30, 0.0), (0.30, 0.097), (0.44, 0.062), (0.44, 0.0)], "white", (0, 0, 0), "y", 16)
    c.turned([(0.44, 0.0), (0.44, 0.062), (0.62, 0.022), (0.63, 0.0)], "land_orange", (0, 0, 0), "y", 16)
    c.build()


def inverter():
    p = Model("rn_inverter")
    p.box((0, 0.06, 0), (1.15, 0.12, 0.75), "concrete", 0.02, seg=1)
    p.box((0, 0.82, 0), (0.92, 1.4, 0.46), "enclosure", 0.05)
    p.box((0, 1.56, 0.02), (1.02, 0.06, 0.6), "land_galv", 0.015, seg=1)
    p.box((0, 0.72, 0.235), (0.78, 0.98, 0.02), "ind_zinc", 0.01, seg=1)
    p.box((0.32, 0.72, 0.255), (0.03, 0.16, 0.03), "ink", 0.008, seg=1)
    for k in range(9):                                                         # Kühlrippen hinten
        p.box((-0.36 + k * 0.09, 0.9, -0.27), (0.022, 0.9, 0.09), "land_galv", 0.0)
    for x in (-0.2, 0.2):
        p.tube([(x, 0.14, 0.12), (x, 0.03, 0.3), (x * 1.3, 0.02, 0.62)], 0.035, "land_rubber", seg=7)
    with p.on("+z", (0, 0.52, 0.247)) as q:                                    # Warndreieck mit Blitz
        q.ink([(-0.13, -0.1), (0.13, -0.1), (0, 0.125)], "sig_black", 1, 0.02)
        q.ink([(-0.1, -0.082), (0.1, -0.082), (0, 0.09)], "sig_yellow", 2, 0.012)
        tech.bolt(q, 0, -0.03, 0.09, "sig_black", 3)
    p.build()
    led = Model("LedInv", parent="rn_inverter", origin=(0, 1.36, 0.235))
    led.box((0, 1.36, 0.24), (0.5, 0.055, 0.025), "led", 0.01, seg=1)
    led.build()


# --- Batterien ------------------------------------------------------------------------------------

LONG, HIGH, DEEP = 6.06, 2.55, 2.44
GAUGE = (4.5, 1.25)           # Aussparung der Ladeanzeige am Container, Mitte (0, 1.62); auch in BatteryGauge


def container():
    p = Model("rn_container")
    p.box((0, 0.11, 0), (LONG + 0.5, 0.22, DEEP + 0.6), "concrete", 0.03, seg=1)
    y0 = 0.32
    mid = y0 + HIGH * 0.5
    p.box((0, mid, 0), (LONG - 0.12, HIGH - 0.12, DEEP - 0.12), "land_white", 0.02, seg=1)
    for sx in (-1, 1):                                                         # Rahmen und Eckstücke
        for sz in (-1, 1):
            p.box((sx * (LONG * 0.5 - 0.07), mid, sz * (DEEP * 0.5 - 0.07)), (0.14, HIGH, 0.14), "ind_zinc", 0.02, seg=1)
            for y in (y0 + 0.06, y0 + HIGH - 0.06):
                p.box((sx * (LONG * 0.5 - 0.08), y, sz * (DEEP * 0.5 - 0.08)), (0.19, 0.13, 0.19), "land_galv_dark", 0.02, seg=1)
    for y in (y0 + 0.06, y0 + HIGH - 0.06):
        for s in (-1, 1):
            p.box((0, y, s * (DEEP * 0.5 - 0.07)), (LONG, 0.12, 0.12), "ind_zinc", 0.015, seg=1)
            p.box((s * (LONG * 0.5 - 0.07), y, 0), (0.12, 0.12, DEEP), "ind_zinc", 0.015, seg=1)
    # Sicken: hinten überall, vorn nur neben der Anzeige
    n = 21
    for k in range(n):
        x = -LONG * 0.5 + 0.28 + k * (LONG - 0.56) / (n - 1)
        p.box((x, mid, -DEEP * 0.5 + 0.045), (0.14, HIGH - 0.3, 0.07), "land_white", 0.02, seg=1)
        if abs(x) > GAUGE[0] * 0.5 + 0.2:
            p.box((x, mid, DEEP * 0.5 - 0.045), (0.14, HIGH - 0.3, 0.07), "land_white", 0.02, seg=1)
    # Aussparung mit Rahmen; die Farbe des Rahmens ist die der Firma
    z = DEEP * 0.5
    p.box((0, 1.62, z - 0.03), (GAUGE[0] + 0.3, GAUGE[1] + 0.3, 0.1), "tint", 0.05, seg=2)
    p.box((0, 1.62, z + 0.005), (GAUGE[0] + 0.06, GAUGE[1] + 0.06, 0.05), "ink", 0.03, seg=1)
    p.box((0, 0.74, z - 0.02), (4.8, 0.14, 0.06), "tint", 0.02, seg=1)
    # Rechts Lüfter, links Tür mit Riegeln
    for y in (1.02, 2.12):
        with p.on("+x", (LONG * 0.5 - 0.03, y, 0)) as q:
            for cx in (-0.55, 0.55):
                q.cyl((cx, 0, 0.03), 0.44, 0.1, "land_galv_dark", "z", seg=24, r=0.012)
                q.cyl((cx, 0, 0.082), 0.38, 0.01, "ink", "z", seg=24, r=0.0)
                for a in range(5):
                    t = math.tau * a / 5
                    q.box((cx + math.cos(t) * 0.19, math.sin(t) * 0.19, 0.09), (0.3, 0.09, 0.012), "ind_zinc", 0.0, rot=(0.3, 0, t))
                for r in (0.14, 0.26, 0.38):
                    q.torus((cx, 0, 0.115), r, 0.008, "land_galv", "z", 24, 5)
                q.cyl((cx, 0, 0.11), 0.07, 0.03, "land_galv", "z", seg=12)
    with p.on("-x", (-LONG * 0.5 + 0.03, mid, 0)) as q:
        for s in (-1, 1):
            q.box((s * 0.55, 0, 0.02), (1.02, HIGH - 0.34, 0.06), "land_white", 0.02, seg=1)
            for x in (0.24, 0.72):
                q.rod((s * x, -1.05, 0.08), (s * x, 1.05, 0.08), 0.02, "land_galv", 8, 0.0)
                q.box((s * x, -0.12, 0.1), (0.05, 0.05, 0.05), "land_galv_dark", 0.0)
            q.box((s * 0.36, -0.12, 0.115), (0.28, 0.035, 0.025), "land_galv_dark", 0.006, seg=1)
        q.ink([(0.32, 0.38), (0.78, 0.38), (0.55, 0.78)], "sig_black", 16, 0.03)
        q.ink([(0.375, 0.41), (0.725, 0.41), (0.55, 0.715)], "sig_yellow", 17, 0.02)
        tech.bolt(q, 0.55, 0.52, 0.15, "sig_black", 18)
    # Klima auf dem Dach
    top = y0 + HIGH
    for x in (-1.7, 1.5):
        p.box((x, top + 0.17, 0), (1.35, 0.34, 1.2), "ind_zinc", 0.04)
        p.cyl((x, top + 0.35, 0), 0.42, 0.04, "ink", seg=22, r=0.0)
        for r in (0.16, 0.29, 0.42):
            p.torus((x, top + 0.38, 0), r, 0.012, "land_galv", "y", 22, 5)
        for s in (-1, 1):
            p.rod((x - s * 0.42, top + 0.375, 0), (x + s * 0.42, top + 0.375, 0), 0.01, "land_galv", 5, 0.0)
    p.tube([(-1.02, top + 0.1, 0.4), (-0.6, top + 0.06, 0.5), (0.4, top + 0.06, 0.5), (0.85, top + 0.1, 0.4)], 0.04, "land_rubber", seg=7)
    p.build()


def big_battery():
    """Eine Mignonzelle, so hoch wie ein Haus."""
    p = Model("rn_big_battery")
    r = 1.05
    p.turned([(0, 0.0), (0, 1.5), (0.22, 1.5), (0.3, 1.42), (0.3, 0.0)], "concrete", (0, 0, 0), "y", 28)
    p.turned([(0.3, 0.0), (0.3, 0.92), (0.42, 0.92), (0.42, 0.0)], "ind_zinc", (0, 0, 0), "y", 28)
    p.turned([(0.42, 0.0), (0.42, r - 0.07), (0.5, r), (4.3, r), (4.3, 0.0)], "sig_dark", (0, 0, 0), "y", 36)
    p.turned([(4.3, 0.0), (4.3, r), (5.55, r), (5.66, r - 0.1), (5.66, 0.0)], "tint", (0, 0, 0), "y", 36)
    p.turned([(5.66, 0.0), (5.66, 0.78), (5.74, 0.74), (5.74, 0.0)], "ind_zinc", (0, 0, 0), "y", 28)
    p.turned([(5.74, 0.0), (5.74, 0.36), (6.02, 0.36), (6.1, 0.28), (6.1, 0.0)], "ind_zinc", (0, 0, 0), "y", 22)
    p.torus((0, 4.3, 0), r, 0.035, "white", "y", 36, 6)
    for s in (-1, 1):
        p.box((0, 2.42, s * 0.99), (1.04, 3.44, 0.18), "ink", 0.06)
        p.box((0, 4.94, s * 1.045), (0.56, 0.17, 0.06), "white", 0.03, seg=1)               # Plus
        p.box((0, 4.94, s * 1.05), (0.17, 0.56, 0.06), "white", 0.03, seg=1)
    # Leiter an der Seite, damit man an die Glühbirne kommt
    for z in (-0.2, 0.2):
        p.rod((r + 0.16, 0.3, z), (r + 0.16, 5.7, z), 0.025, "land_galv", 6, 0.0)
    for k in range(16):
        p.rod((r + 0.16, 0.6 + k * 0.33, -0.2), (r + 0.16, 0.6 + k * 0.33, 0.2), 0.016, "land_galv", 5, 0.0)
    for y in (1.2, 3.4, 5.3):
        p.rod((r - 0.03, y, 0.2), (r + 0.16, y, 0.2), 0.018, "land_galv", 5, 0.0)
    p.build()


# --- Unterstand ------------------------------------------------------------------------------------

def wiper(q, at, tilt=0.0):
    """Wischer: Kopf oben, Stiel nach unten."""
    with q.placed(Matrix.Translation(Vector(at)) @ Matrix.Rotation(tilt, 4, "Z")) as w:
        w.rod((0, -1.25, 0), (0, 0, 0), 0.014, "ind_yellow", 8, 0.0)
        w.box((0, 0.03, 0.01), (0.4, 0.05, 0.05), "ind_blue", 0.012, seg=1)
        w.box((0, 0.03, 0.05), (0.42, 0.09, 0.05), "white", 0.02, seg=2)


def shed():
    p = Model("rn_shed")
    w, d = 3.4, 2.2
    p.box((0, 0.05, 0), (w + 0.3, 0.1, d + 0.3), "concrete", 0.02, seg=1)
    for sx in (-1, 1):
        p.box((sx * w * 0.5, 1.28, d * 0.5), (0.13, 2.5, 0.13), "land_plank_dark", 0.015, seg=1)
        p.box((sx * w * 0.5, 1.1, -d * 0.5), (0.13, 2.1, 0.13), "land_plank_dark", 0.015, seg=1)
        for k in range(6):                                                    # Seitenwände aus Brettern
            p.box((sx * w * 0.5, 0.3 + k * 0.29, -0.3), (0.035, 0.27, d - 0.75), "land_plank" if (k + sx) % 3 else "od_plank", 0.006, rot=(0.004 * (-1) ** k, 0, 0), seg=1)
    for k in range(7):
        p.box((0, 0.28 + k * 0.28, -d * 0.5), (w, 0.265, 0.035), "land_plank" if k % 3 else "od_plank", 0.006, rot=(0, 0, 0.003 * (-1) ** k), seg=1)
    # Pultdach aus Wellblech, vorn höher
    slope = math.atan2(0.42, d)
    for k in range(17):
        x = -w * 0.5 - 0.25 + k * (w + 0.5) / 16
        p.rod((x, 2.62 + 0.05, d * 0.5 + 0.35), (x, 2.12 + 0.02, -d * 0.5 - 0.25), 0.07, "land_galv" if k not in (4, 5, 11) else "land_rust", 6, 0.0)
    p.box((0, 2.5, d * 0.5), (w + 0.1, 0.12, 0.09), "land_plank_dark", 0.01, seg=1)
    p.box((0, 2.08, -d * 0.5), (w + 0.1, 0.1, 0.09), "land_plank_dark", 0.01, seg=1)
    # Hakenleiste
    p.box((0.55, 1.72, -d * 0.5 + 0.05), (1.9, 0.12, 0.05), "ind_red", 0.01, seg=1)
    for x in (-0.15, 0.4, 0.95, 1.4):
        p.tube([(x, 1.72, -d * 0.5 + 0.07), (x, 1.69, -d * 0.5 + 0.15), (x, 1.74, -d * 0.5 + 0.19)], 0.012, "ind_zinc", seg=5)
    # Wassertank im Gitter
    c = Vector((-1.02, 0.1, -0.3))
    p.box(c + Vector((0, 0.09, 0)), (1.1, 0.14, 1.1), "land_plank", 0.01, seg=1)
    p.box(c + Vector((0, 0.68, 0)), (0.98, 0.98, 0.98), "hall_water", 0.1, seg=3)
    for y in (0.3, 0.62, 0.94):
        for s in (-1, 1):
            p.rod(c + Vector((-0.52, y, s * 0.52)), c + Vector((0.52, y, s * 0.52)), 0.013, "land_galv", 5, 0.0)
            p.rod(c + Vector((s * 0.52, y, -0.52)), c + Vector((s * 0.52, y, 0.52)), 0.013, "land_galv", 5, 0.0)
    for k in range(5):
        for s in (-1, 1):
            u = -0.52 + k * 0.26
            p.rod(c + Vector((u, 0.16, s * 0.52)), c + Vector((u, 1.2, s * 0.52)), 0.013, "land_galv", 5, 0.0)
            p.rod(c + Vector((s * 0.52, 0.16, u)), c + Vector((s * 0.52, 1.2, u)), 0.013, "land_galv", 5, 0.0)
    p.cyl(c + Vector((0, 1.2, 0)), 0.15, 0.07, "ind_blue", seg=16)
    p.cyl(c + Vector((0.1, 0.24, 0.55)), 0.04, 0.12, "ind_red", "z", seg=10)
    # Eimer, einer umgekippt
    for at, lie, mat in (((0.25, 0.1, 0.45), 0.0, "ind_blue"), ((1.15, 0.27, 0.55), 1.45, "land_yellow")):
        with p.placed(Matrix.Translation(Vector(at)) @ Matrix.Rotation(0.7, 4, "Y") @ Matrix.Rotation(lie, 4, "Z")) as q:
            q.turned([(0, 0.0), (0, 0.12), (0.3, 0.16), (0.31, 0.175), (0.32, 0.165), (0.3, 0.145), (0.02, 0.105), (0.02, 0.0)], mat, (0, 0, 0), "y", 18)
            if lie == 0.0:
                q.turned([(0.24, 0.0), (0.24, 0.148), (0.242, 0.0)], "hall_water", (0, 0, 0), "y", 18)
            q.tube([(-0.17, 0.3, 0), (-0.13, 0.42 if lie == 0 else 0.2, 0.06), (0, 0.47 if lie == 0 else 0.16, 0.1), (0.13, 0.42 if lie == 0 else 0.2, 0.06), (0.17, 0.3, 0)], 0.007, "ind_zinc", seg=5)
    # Klappstuhl der letzten Schicht
    for x in (0.55, 0.95):
        p.rod((x, 0.1, -0.05), (x, 0.95, -0.5), 0.016, "ind_zinc", 6, 0.0)
        p.rod((x, 0.1, -0.5), (x, 0.52, 0.0), 0.016, "ind_zinc", 6, 0.0)
    p.box((0.75, 0.5, -0.22), (0.44, 0.03, 0.4), "land_cloth", 0.01, seg=1)
    p.box((0.75, 0.82, -0.45), (0.44, 0.26, 0.03), "land_cloth", 0.01, rot=(-0.48, 0, 0), seg=1)
    p.build()
    m = Model("rn_wallmop")
    wiper(m, (0, 0, 0))
    m.build()


# --- Windpark --------------------------------------------------------------------------------------

def brake():
    p = Model("rn_brake")
    p.box((0, 0.07, 0), (1.1, 0.14, 0.9), "concrete", 0.03, seg=1)
    p.box((0, 0.72, -0.08), (0.78, 1.2, 0.5), "ind_zinc", 0.05)
    p.box((0, 1.36, -0.05), (0.9, 0.07, 0.68), "land_galv_dark", 0.02, rot=(0.12, 0, 0), seg=1)
    p.box((0, 0.72, 0.18), (0.66, 1.06, 0.03), "land_galv", 0.012, seg=1)
    # Führung des Hebels: rot unten (fest), grün oben (frei)
    p.box((0, 0.98, 0.2), (0.12, 0.34, 0.03), "ind_red", 0.01, seg=1)
    p.box((0, 0.54, 0.2), (0.12, 0.34, 0.03), "sig_green", 0.01, seg=1)
    p.cyl((0, 0.76, 0.22), 0.1, 0.09, "ink", "z", seg=18)
    with p.on("+z", (-0.2, 0.36, 0.196)) as q:
        q.ink([(-0.09, -0.07), (0.09, -0.07), (0, 0.09)], "sig_black", 1, 0.015)
        q.ink([(-0.068, -0.057), (0.068, -0.057), (0, 0.064)], "sig_yellow", 2, 0.01)
        tech.bolt(q, 0, -0.02, 0.06, "sig_black", 3)
    # Hydraulik zum Turm (der steht dahinter)
    for x in (-0.2, 0.0, 0.2):
        p.tube([(x, 0.3, -0.3), (x, 0.1, -0.55), (x * 0.8, 0.06, -0.95), (x * 0.6, 0.3, -1.35)], 0.032, "ind_red" if x == 0 else "land_rubber", seg=7)
    p.build()
    lever = Model("Lever", parent="rn_brake", origin=(0, 0.76, 0.27))
    lever.cyl((0, 0.76, 0.27), 0.055, 0.07, "ind_zinc", "z", seg=14)
    lever.box((0, 0.76, 0.52), (0.055, 0.05, 0.5), "ind_zinc", 0.015, seg=1)                # zeigt auf den Spieler
    lever.cyl((0, 0.76, 0.86), 0.034, 0.24, "ind_red", "z", seg=14, r=0.012)
    lever.merge(lib.ball(0.05), "ind_red", Matrix.Translation(Vector((0, 0.76, 0.99))))
    lever.build()
    led = Model("LedBrake", parent="rn_brake", origin=(0.22, 1.18, 0.2))
    led.cyl((0.22, 1.18, 0.21), 0.05, 0.04, "led", "z", seg=14)
    led.build()


def sign():
    p = Model("rn_sign")
    for s in (-1, 1):
        p.cyl((s * 1.7, 1.35, 0), 0.11, 2.9, "land_log", seg=10, r=0.02)
        p.cyl((s * 1.7, 0.04, 0), 0.24, 0.1, "land_stone", seg=9, r=0.03)
    for i in range(5):
        p.box((0.015 * (-1) ** i, 1.17 + i * 0.32, 0.12), (4.0, 0.31, 0.06), "land_plank" if i % 2 else "land_log", 0.014, rot=(0, 0, 0.003 * (-1) ** i), seg=1)
    for s in (-1, 1):
        for y in (1.2, 1.8, 2.42):
            p.cyl((s * 1.7, y, 0.155), 0.03, 0.015, "ind_zinc", "z", seg=8, r=0.0)
    for k in range(7):                                                         # Steine am Fuß
        a = 0.5 + k * 0.9
        p.merge(lib.ball(0.13 + 0.05 * rnd.random()), "land_stone_dark" if k % 2 else "land_stone",
                Matrix.Translation(Vector((-1.7 + 0.42 * math.cos(a), 0.04, 0.36 * math.sin(a)))) @ Matrix.Diagonal(Vector((1.2, 0.7, 1.0, 1.0))))
    p.rod((1.7, 2.75, 0), (1.7, 3.35, 0), 0.03, "land_white", 8, 0.0)
    p.build()
    wheel = Model("Pinwheel", parent="rn_sign", origin=(1.7, 3.35, 0.1))
    for k in range(3):
        a = math.tau * k / 3
        u = Vector((math.sin(a), math.cos(a), 0))
        s = Vector((math.cos(a), -math.sin(a), 0))
        wheel.merge(lib.prism([(0.04, -0.03), (0.04, 0.03), (0.2, 0.085), (0.62, 0.02), (0.62, -0.015), (0.2, -0.04)], u, s, lib.Z, -0.012, 0.012, (1.7, 3.35, 0.1)), "white")
        wheel.merge(lib.prism([(0.5, -0.026), (0.5, 0.046), (0.56, 0.037), (0.56, -0.021)], u, s, lib.Z, -0.015, 0.015, (1.7, 3.35, 0.1)), "harborcoral")
    wheel.cyl((1.7, 3.35, 0.09), 0.065, 0.1, "white", "z", seg=14)
    wheel.build()


# --- Fensterwischer für die Hand --------------------------------------------------------------------

MOP_MID = 0.18


def mop():
    """Stiel entlang +Y, Kopf oben, wischt nach −Z. „Slide“ (dünnes Rohr mit Kopf) fährt nach oben aus.
    Um MOP_MID nach unten geschoben: So liegt der Ursprung in der Mitte (Kollision; Griff siehe MopHand)."""
    down = Matrix.Translation(Vector((0, -MOP_MID, 0)))
    whole = Model("mop")
    with whole.placed(down) as p:
        handle(p)
    whole.build(50)
    inner = Model("Slide", parent="mop")
    with inner.placed(down) as p:
        slide(p)
    inner.build(50)


def handle(p):
    p.turned([(-0.34, 0.0), (-0.34, 0.013), (-0.325, 0.0175), (0.28, 0.0175), (0.28, 0.0)], "ind_yellow", (0, 0, 0), "y", 16)
    p.turned([(-0.17, 0.0), (-0.17, 0.0185), (-0.155, 0.0205), (0.055, 0.0205), (0.07, 0.0185), (0.07, 0.0)], "land_rubber", (0, 0, 0), "y", 16)
    for k in range(5):
        p.torus((0, -0.13 + k * 0.04, 0), 0.0205, 0.0022, "ink", "y", 16, 5)
    p.turned([(0.262, 0.0), (0.262, 0.0225), (0.31, 0.0225), (0.318, 0.017), (0.318, 0.0)], "ind_blue", (0, 0, 0), "y", 16)
    p.torus((0, -0.352, 0), 0.016, 0.0035, "ind_zinc", "x", 12, 5)
    p.box((0, 0.29, 0.028), (0.012, 0.012, 0.016), "ind_zinc", 0.003, seg=1)                  # Flügelschraube der Klemme
    p.box((0, 0.29, 0.038), (0.012, 0.044, 0.016), "ind_blue", 0.005)


def slide(s):
    s.turned([(-0.28, 0.0), (-0.28, 0.0125), (0.62, 0.0125), (0.62, 0.0)], "land_galv", (0, 0, 0), "y", 12)
    s.cyl((0, 0.63, 0), 0.02, 0.05, "ind_blue", seg=12, r=0.006)
    s.box((0, 0.655, -0.012), (0.06, 0.036, 0.05), "ind_blue", 0.012)
    s.box((0, 0.675, -0.03), (0.36, 0.034, 0.036), "ind_blue", 0.012)
    s.box((0, 0.675, -0.058), (0.385, 0.075, 0.036), "white", 0.017, seg=3)                   # Bezug
    for k in range(6):
        s.box((-0.155 + k * 0.062, 0.675, -0.0765), (0.036, 0.062, 0.006), "hall_water", 0.002, seg=1)
    s.box((0, 0.718, -0.052), (0.39, 0.012, 0.02), "ink", 0.003, seg=1)                       # Gummilippe


def closeups(stage, folder, groups, direction=(-0.55, 0.3, 0.8)):
    """Je Gruppe ein Vorschaubild nur mit diesen Teilen; groups: {Bildname: [Teile]}."""
    everything = dict(lib.PARTS)
    for name, parts in groups.items():
        for ob in [o for o in stage.scene.collection.objects if o.type in ("LIGHT", "CAMERA")]:
            lib.bpy.data.objects.remove(ob, do_unlink=True)
        for key, part in everything.items():
            part.object.hide_render = key not in parts
        lib.PARTS.clear()
        lib.PARTS.update({key: everything[key] for key in parts})
        stage.preview(folder, [(name, direction, 0.0)], (900, 640))
    lib.PARTS.clear()
    lib.PARTS.update(everything)


stage = lib.Stage("SWF_Renewables", "renewables.glb", "Renewables")
gate()
gate_lamp()
gate_wing()
chain()
forsale()
fence()
frame("rn_frame", "steel", "ind_zinc")
frame("rn_frame_rusty", "od_rust", "land_rust", True)
pallet()
inverter()
container()
big_battery()
shed()
brake()
sign()
result = stage.finish()
print("RENEWABLES", {k: v for k, v in result.items() if k != "parts"})
if "--preview" in sys.argv:
    folder = sys.argv[sys.argv.index("--preview") + 1]
    closeups(stage, folder, {
        "gate": ["rn_gate"], "gate_lamp": ["rn_gate_lamp"], "wing": ["rn_gate_wing"], "chain": ["rn_chain"], "fence": ["rn_fence", "rn_fence_end"], "reel": ["rn_wire_reel"],
        "frame": ["rn_frame"], "rusty": ["rn_frame_rusty"], "pallet": ["rn_pallet"], "spool": ["rn_spool"], "inverter": ["rn_inverter", "LedInv"],
        "container": ["rn_container"], "big_battery": ["rn_big_battery"], "shed": ["rn_shed"], "brake": ["rn_brake", "Lever", "LedBrake"],
        "sign": ["rn_sign", "Pinwheel"]})
    closeups(stage, folder, {"container_ends": ["rn_container"]}, (0.8, 0.35, 0.6))

stage = lib.Stage("SWF_Mop", "mop.glb", "Mop")
mop()
result = stage.finish()
print("MOP", {k: v for k, v in result.items() if k != "parts"})
if "--preview" in sys.argv:
    closeups(stage, folder, {"mop": ["mop", "Slide"]}, (-0.6, 0.3, -0.8))
