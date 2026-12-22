"""Innenräume des Kraftwerks: Turbinenhalle mit Ventilen und Pausenecke, Leitstand, Reaktorhalle mit Becken.

Eigene Teile für alles, was sich bewegt: Rotor (dreht um x), Wheel (Handrad, Achse z), Needle und ValveNeedle
(Zeiger, 0 = nach oben), Rods (Steuerstäbe, fahren hoch), Duck, Button. Die Plätze der Instrumente stehen als
Extra „dials“ und „gauges“ am Teil Control bzw. HallIn: [x, y, z, Drehung um y, Neigung].
"""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import power_station_parts as k
import power_station_shell as s
from power_station_parts import Part, beam, collar, pipe, place, railing, steps, turned

VALVES = [(-12.0, "nk_hot"), (-4.0, "nk_cold"), (4.0, "nk_white"), (12.0, "nk_cold")]
VALVE_Y, VALVE_Z = 1.25, 28.0
AXIS = Vector((0.0, 2.6, 32.0))              # Welle der Turbine
PLINTH = (-13.0, 15.0, 28.9, 35.1, 0.9)
F2 = s.FLOOR2
DESK_X, STAND_Z = -1.3, 18.6            # das Pult; der Spieler steht 15 cm weiter weg (PowerStation.DESK)
POOL_R, RIM_R, RIM_H = 5.6, 6.1, 0.95
BRIDGE_YAW = math.radians(42)


def build():
    hall()
    rotor()
    control()
    reactor()
    small()


def lathe(p, prof, name, x=0.0, seg=28):
    p.lathe([(x + a, r) for a, r in prof], name, (0, AXIS.y, AXIS.z), seg)


# --- Turbinenhalle ---------------------------------------------------------------------------------------

def hall():
    p = Part("HallIn")
    p.box((2.0, -0.03, 30.0), (39.4, 0.1, 19.4), "nk_floor", 0.0)
    for z in (22.2, 27.0, 36.0):
        for x0, x1 in ((-17.0, 21.4),):
            p.box(((x0 + x1) / 2, 0.022, z), (x1 - x0, 0.012, 0.12), "nk_line", 0.0)
    for i in range(12):                                                                   # Schraffur vor dem Tor
        p.box((20.6, 0.022, 27.3 + i * 0.5), (1.4, 0.012, 0.16), "nk_line", 0.0, (0, 0.6, 0))
    x0, x1, z0, z1, h = PLINTH
    p.box(((x0 + x1) / 2, h / 2, (z0 + z1) / 2), (x1 - x0, h, z1 - z0), "nk_shell", 0.05)
    p.box(((x0 + x1) / 2, h - 0.08, (z0 + z1) / 2), (x1 - x0 + 0.03, 0.12, z1 - z0 + 0.03), "nk_rail", 0.0)
    for i in range(4):
        p.box((16.0 + 0.0 - i * 0.32 + 0.0, 0.11 + i * 0.2, 32.0), (0.34 + i * 0.0, 0.22 + 0.0, 1.6), "nk_zinc", 0.0) if i else None
    turbine(p)
    steam(p)
    for i, (x, m) in enumerate(VALVES):
        valve(p, x, m)
    stairs(p)
    alcove(p)
    south_aisle(p)
    crane(p)
    for x in (-13.0, -3.0, 7.0, 17.0):
        for z in (25.4, 35.2):
            p.rod((x, 8.6, z), (x, 11.8, z), 0.025, "nk_ink", 5, 0.0)
            turned(p, [(0.62, 8.05), (0.5, 8.2), (0.2, 8.5), (0.12, 8.75), (0.0, 8.75)], "nk_steel", (x, 0, z), 16)
            p.cyl((x, 8.09, z), 0.54, 0.05, "nk_l_lamp", seg=16, r=0.0)
    for x, z, n in ((-17.45, 24.2, 1), (-17.45, 36.0, 1), (21.45, 25.2, -1), (21.45, 34.8, -1)):
        p.box((x, 4.1, z), (0.14, 0.4, 0.4), "nk_dark", 0.03)
        p.cyl((x + n * 0.2, 4.1, z), 0.15, 0.3, "nk_l_red", "x", seg=12, r=0.05)
    cabinets(p)
    ob = p.build(38)
    ob["gauges"] = [[x, 2.02, VALVE_Z + 0.22, math.pi, 0.0] for x, _m in VALVES]


def turbine(p):
    y, z = AXIS.y, AXIS.z
    # Hochdruckteil: gedrungen, kräftig verschraubt
    lathe(p, [(-12.2, 0.0), (-12.2, 0.7), (-11.9, 0.95), (-11.4, 1.3), (-9.2, 1.45), (-8.7, 1.0), (-8.5, 0.7), (-8.5, 0.0)], "nk_red")
    for a in (-11.4, -10.3, -9.2):
        lathe(p, [(a - 0.09, 1.2), (a - 0.09, 1.58), (a + 0.09, 1.58), (a + 0.09, 1.2)], "nk_dark")
    # zwei Niederdruckteile: breite Gehäuse mit Flanschring in der Teilfuge
    for a in (-7.4, -0.4):
        lathe(p, [(a, 0.0), (a, 0.8), (a + 0.4, 1.15), (a + 1.5, 1.85), (a + 2.95, 2.1), (a + 4.4, 1.85), (a + 5.5, 1.15), (a + 5.9, 0.8), (a + 5.9, 0.0)], "nk_case", seg=32)
        for b, r in ((1.2, 1.78), (2.95, 2.18), (4.7, 1.78)):
            lathe(p, [(a + b - 0.1, r - 0.3), (a + b - 0.1, r + 0.02), (a + b + 0.1, r + 0.02), (a + b + 0.1, r - 0.3)], "nk_steel", seg=32)
        for side in (-1, 1):
            p.box((a + 2.95, y - 0.02, z + side * 2.0), (5.0, 0.22, 0.5), "nk_steel", 0.04)
            for i in range(10):
                p.cyl((a + 0.75 + i * 0.49, y + 0.13, z + side * 2.05), 0.07, 0.12, "nk_dark", seg=6, r=0.0)
        p.box((a + 2.95, 1.2, z), (4.6, 0.9, 4.4), "nk_steel", 0.1)
    # Generator mit Kühlrippen, Erreger
    lathe(p, [(6.7, 0.0), (6.7, 0.8), (6.95, 1.4), (7.3, 1.6), (12.0, 1.6), (12.3, 1.3), (12.5, 0.8), (12.5, 0.0)], "nk_blue", seg=28)
    for i in range(9):
        lathe(p, [(7.65 + i * 0.5, 1.5), (7.65 + i * 0.5, 1.72), (7.75 + i * 0.5, 1.72), (7.75 + i * 0.5, 1.5)], "nk_zinc", seg=28)
    p.box((9.6, 1.25, z), (5.4, 0.8, 3.0), "nk_blue", 0.1)
    p.box((9.6, 4.42, z), (2.4, 0.7, 1.3), "nk_blue", 0.12)
    p.box((9.6, 4.8, z), (2.0, 0.12, 1.0), "nk_dark", 0.03)
    lathe(p, [(13.2, 0.0), (13.2, 0.6), (13.4, 0.8), (14.4, 0.8), (14.6, 0.55), (14.6, 0.0)], "nk_rail", seg=20)
    p.box((13.9, 1.4, z), (1.3, 1.2, 1.0), "nk_dark", 0.06)
    p.box((-10.4, 1.2, z), (3.0, 0.8, 1.8), "nk_dark", 0.06)
    # Überströmbögen: die großen Rohre, an denen man eine Turbine erkennt
    pipe(p, [(-10.4, 3.9, z), (-10.4, 5.7, z), (-4.45, 5.7, z), (-4.45, 4.6, z)], 0.46, "nk_pipe", 0.9, 16)
    pipe(p, [(-4.45, 5.7, z), (2.55, 5.7, z), (2.55, 4.6, z)], 0.46, "nk_pipe", 0.9, 16)
    for x in (-8.0, -1.0):
        collar(p, (x, 5.7, z), (1, 0, 0), 0.6, "nk_dark", 0.16, 16)
    for x in (-10.4, -4.45, 2.55):
        collar(p, (x, 4.66, z), (0, 1, 0), 0.62, "nk_dark", 0.14, 16)
    # Geländer auf dem Sockel, mit Lücke an der Treppe im Süden
    x0, x1, z0, z1, h = PLINTH
    railing(p, [(x0 + 0.1, h, z0 + 0.12), (x1 - 0.1, h, z0 + 0.12)], "nk_rail", 0.95, 2.0, 0.03)
    railing(p, [(x1 - 0.1, h, z1 - 0.12), (6.6, h, z1 - 0.12)], "nk_rail", 0.95, 2.0, 0.03)
    railing(p, [(5.2, h, z1 - 0.12), (x0 + 0.1, h, z1 - 0.12), (x0 + 0.1, h, z0 + 0.12)], "nk_rail", 0.95, 2.0, 0.03)
    for i in range(3):
        p.box((5.9, 0.15 + i * 0.3, z1 + 0.95 - i * 0.32), (1.4, 0.3, 0.34), "nk_zinc", 0.0)


def steam(p):
    pipe(p, [(-17.6, 6.6, 26.0), (-10.9, 6.6, 26.0), (-10.9, 6.6, 31.3), (-10.9, 3.9, 31.3)], 0.42, "nk_hot", 0.9, 16)
    pipe(p, [(-17.6, 6.6, 34.0), (-9.9, 6.6, 34.0), (-9.9, 6.6, 32.7), (-9.9, 3.9, 32.7)], 0.42, "nk_hot", 0.6, 16)
    for z in (26.0, 34.0):
        collar(p, (-17.45, 6.6, z), (1, 0, 0), 0.75, "nk_dark", 0.2, 16)
        collar(p, (-14.5, 6.6, z), (1, 0, 0), 0.56, "nk_dark", 0.16, 16)
        beam(p, (-13.0, 7.0, z), (-13.0, 12.0 if z < 30 else 12.2, z), "nk_steel", 0.06, 0.06)
    # Kondensator und Leitungen zur Rohrbrücke (heiß hinaus, kalt herein)
    pipe(p, [(13.2, 5.2, 20.2), (13.2, 5.2, 26.2), (5.0, 5.2, 26.2), (5.0, 5.2, 30.4), (5.0, 3.0, 30.4)], 0.5, "nk_hot", 0.9, 16)
    pipe(p, [(15.0, 5.2, 20.2), (15.0, 5.2, 27.4), (-2.4, 5.2, 27.4), (-2.4, 5.2, 30.4), (-2.4, 3.2, 30.4)], 0.42, "nk_cold", 0.9, 16)
    for x in (13.2, 15.0):
        collar(p, (x, 5.2, 20.45), (0, 0, 1), 0.8, "nk_dark", 0.16, 16)


def valve(p, x, m):
    """Ventil vor dem Sockel: Steigrohr, Gehäuse mit Spindel nach Norden, Manometer, Schildplatte."""
    z = VALVE_Z + 0.55
    pipe(p, [(x, 0.0, z), (x, 3.0, z), (x, 3.0, 30.6)], 0.2, m, 0.4, 14)
    for y in (0.12, 0.62, 1.9):
        collar(p, (x, y, z), (0, 1, 0), 0.31, "nk_dark", 0.1, 14)
    p.cyl((x, VALVE_Y, z), 0.36, 0.84, m, seg=18, r=0.12)
    p.cyl((x, VALVE_Y, z - 0.3), 0.22, 0.3, "nk_dark", "z", seg=14, r=0.03)
    p.rod((x, VALVE_Y, z - 0.6), (x, VALVE_Y, z - 0.3), 0.05, "nk_zinc", 10, 0.0)
    for a in (-1, 1):
        p.rod((x + a * 0.16, VALVE_Y, z - 0.46), (x + a * 0.16, VALVE_Y, z - 0.2), 0.03, "nk_zinc", 6, 0.0)
    p.box((x, VALVE_Y, z - 0.46), (0.46, 0.12, 0.06), "nk_dark", 0.02)
    p.rod((x, 2.02, z - 0.1), (x, 2.02, z - 0.26), 0.05, "nk_zinc", 8, 0.0)
    dial(p, place((x, 2.02, VALVE_Z + 0.24), math.pi), 0.19)
    p.box((x, 2.5, z - 0.24), (1.15, 0.42, 0.05), "nk_cream", 0.03)
    p.box((x, 2.5, z - 0.22), (1.23, 0.5, 0.04), "nk_dark", 0.03)
    p.box((x, 0.025, 27.2), (1.5, 0.014, 1.1), "nk_line", 0.0)
    p.box((x, 0.03, 27.2), (1.3, 0.014, 0.9), "nk_floor", 0.0)


def dial(p, xf, r):
    """Zeigerinstrument in der x-y-Ebene, Blick nach +z: Skala von −120° bis +120°, 0 oben."""
    def ring(a0, a1, r0, r1, z, name, n=8):
        pts = [(math.sin(a) * r1, math.cos(a) * r1) for a in steps(a0, a1, n)] + [(math.sin(a) * r0, math.cos(a) * r0) for a in steps(a1, a0, n)]
        bm = bmesh.new()
        vs = [bm.verts.new((q[0], q[1], z)) for q in pts]
        for i in range(n):
            f = bm.faces.new((vs[i], vs[i + 1], vs[2 * n - i], vs[2 * n + 1 - i]))
            f.normal_update()
            if f.normal.z < 0:
                f.normal_flip()
        p.merge(bm, name, xf)
    q = lib.Part("tmp")
    q.cyl((0, 0, -0.03), r * 1.14, 0.09, "nk_dark", "z", seg=24, r=0.02)
    q.cyl((0, 0, 0.018), r, 0.02, "nk_paper", "z", seg=24, r=0.0)
    p.merge(q.bm, None, xf)
    lim = math.radians(120)
    ring(-lim, -lim * 0.4, r * 0.76, r * 0.9, 0.03, "nk_steel")
    ring(-lim * 0.4, lim * 0.4, r * 0.76, r * 0.9, 0.03, "nk_leaf")
    ring(lim * 0.4, lim * 0.72, r * 0.76, r * 0.9, 0.03, "nk_rail")
    ring(lim * 0.72, lim, r * 0.76, r * 0.9, 0.03, "nk_red")
    for i in range(9):
        a = -lim + 2 * lim * i / 8
        ring(a - 0.03, a + 0.03, r * 0.6, r * 0.74, 0.031, "nk_ink", 1)


def stairs(p):
    """Treppe an der Nordwand hinauf zum Leitstand."""
    x0, x1, z0, z1 = 7.4, 15.0, 20.45, 21.9
    n = 18
    for i in range(n):
        y = F2 * (n - i - 1) / n + 0.0
        x = x0 + (x1 - x0) * (i + 0.5) / n
        if i < n - 1:
            p.box((x, y + 0.17, (z0 + z1) / 2), ((x1 - x0) / n + 0.05, 0.05, z1 - z0), "nk_zinc", 0.0)
    for z in (z0 + 0.03, z1 - 0.03):
        beam(p, (x0 - 0.1, F2 - 0.1, z), (x1, 0.05, z), "nk_steel", 0.06, 0.34)
    p.box(((4.6 + x0) / 2, F2 - 0.08, (z0 + z1) / 2), (x0 - 4.6, 0.14, z1 - z0), "nk_zinc", 0.0)
    for x in (4.7, x0 - 0.1):
        beam(p, (x, 0, z1 - 0.1), (x, F2 - 0.1, z1 - 0.1), "nk_steel", 0.14, 0.14)
    for x, y in ((11.2, 1.72),):
        beam(p, (x, 0, z1 - 0.1), (x, y, z1 - 0.1), "nk_steel", 0.12, 0.12)
    railing(p, [(4.65, F2, z0 + 0.05), (4.65, F2, z1 - 0.04), (x0, F2, z1 - 0.04), (x1, 0.0, z1 - 0.04)], "nk_rail", 1.0, 1.5, 0.03)


def alcove(p):
    """Pausenecke unter dem Leitstand. So, wie die letzte Schicht sie verlassen hat."""
    p.box((-0.5, -0.03, 15.2), (14.4, 0.11, 10.2), "nk_lino", 0.0)
    p.box((-0.5, F2 - 0.33, 15.15), (14.4, 0.04, 9.7), "nk_wall", 0.0)
    for x in (-3.0, 2.2):
        p.box((x, 1.6, 19.9), (0.42, 3.2, 0.42), "nk_steel", 0.04)
    for x in (-4.5, 3.5):
        p.box((x, 3.18, 14.8), (2.4, 0.1, 0.5), "nk_dark", 0.02)
        p.box((x, 3.11, 14.8), (2.2, 0.05, 0.34), "nk_l_lamp", 0.0)
    for i in range(6):                                                                   # Spinde, einer steht offen
        z = 11.0 + i * 0.75
        p.box((-7.3, 1.0, z), (0.7, 2.0, 0.72), "nk_steel" if i % 2 else "nk_wainscot", 0.03)
        for y in (1.55, 1.62, 1.69):
            p.box((-6.94, y, z), (0.02, 0.03, 0.4), "nk_dark", 0.0)
        p.box((-6.93, 1.0, z + 0.26), (0.03, 0.14, 0.04), "nk_zinc", 0.0)
    p.box((-6.75, 1.0, 13.62), (0.62, 1.9, 0.04), "nk_wainscot", 0.01, (0, 0.5, 0))
    p.box((-7.3, 2.14, 12.5), (0.5, 0.28, 0.7), "nk_plank", 0.02)
    # Tisch mit Kartenspiel, Bechern und Thermoskanne, vier Stühle, einer umgekippt
    c = Vector((-1.6, 0, 14.6))
    p.box(c + Vector((0, 0.74, 0)), (2.0, 0.06, 1.1), "nk_wood", 0.02)
    for sx in (-0.85, 0.85):
        for sz in (-0.42, 0.42):
            p.rod(c + Vector((sx, 0, sz)), c + Vector((sx, 0.72, sz)), 0.03, "nk_dark", 6, 0.0)
    rng = random.Random(8)
    for i in range(11):
        p.box(c + Vector((rng.uniform(-0.5, 0.55), 0.777 + i * 0.001, rng.uniform(-0.32, 0.32))), (0.09, 0.003, 0.13), "nk_white" if i % 3 else "nk_red", 0.0, (0, rng.random() * 3, 0))
    for x, z, m in ((-0.72, 0.3, "nk_red"), (0.7, -0.32, "nk_white"), (0.66, 0.34, "nk_blue"), (-0.75, -0.3, "nk_rail")):
        mug(p, c + Vector((x, 0.77, z)), m)
    p.cyl(c + Vector((0.0, 0.92, -0.38)), 0.06, 0.3, "nk_steel", seg=12, r=0.02)
    p.cyl(c + Vector((0.0, 1.1, -0.38)), 0.05, 0.07, "nk_cream", seg=12, r=0.01)
    for at, yaw in (((-2.0, 0, 13.5), 0.1), ((-1.0, 0, 13.45), -0.2), ((-2.1, 0, 15.7), 3.0)):
        chair(p, place(at, yaw))
    chair(p, Matrix.Translation(Vector((-0.4, 0.24, 16.0))) @ Matrix.Rotation(1.1, 4, "Y") @ Matrix.Rotation(-math.pi / 2, 4, "X"))
    # Küchenzeile an der Nordwand
    p.box((1.2, 0.45, 10.65), (3.6, 0.9, 0.62), "nk_cream", 0.03)
    p.box((1.2, 0.92, 10.66), (3.7, 0.06, 0.68), "nk_wood", 0.015)
    for i in range(4):
        p.box((-0.15 + i * 0.9, 0.46, 10.98), (0.8, 0.74, 0.03), "nk_wainscot", 0.01)
        p.box((0.15 + i * 0.9, 0.7, 11.0), (0.05, 0.14, 0.03), "nk_zinc", 0.0)
    p.box((0.2, 1.18, 10.62), (0.42, 0.46, 0.4), "nk_dark", 0.04)
    p.cyl((0.2, 1.07, 10.78), 0.1, 0.2, "nk_l_amber", seg=12, r=0.02)
    p.box((1.3, 1.02, 10.65), (0.5, 0.16, 0.4), "nk_zinc", 0.03)
    for i, m in enumerate(("nk_white", "nk_red", "nk_white")):
        mug(p, Vector((2.1 + i * 0.22, 0.95, 10.62 + 0.06 * (i % 2))), m)
    p.box((4.05, 0.95, 10.72), (0.8, 1.9, 0.75), "nk_white", 0.06)                        # Kühlschrank
    p.box((4.05, 1.28, 11.1), (0.78, 0.02, 0.02), "nk_dark", 0.0)
    p.box((3.75, 1.5, 11.12), (0.04, 0.3, 0.05), "nk_zinc", 0.01)
    p.box((4.2, 1.6, 11.105), (0.2, 0.26, 0.01), "nk_rail", 0.0)
    p.box((-7.25, 0.95, 16.1), (0.75, 1.9, 1.0), "nk_red", 0.05)                          # Getränkeautomat
    p.box((-6.87, 1.15, 16.0), (0.02, 1.2, 0.62), "nk_l_screen", 0.0)
    for i in range(3):
        for j in range(4):
            p.cyl((-6.85, 0.78 + i * 0.36, 15.76 + j * 0.16), 0.05, 0.18, ("nk_rail", "nk_blue", "nk_white")[(i + j) % 3], seg=8, r=0.01)
    p.box((-6.86, 0.3, 16.0), (0.03, 0.2, 0.6), "nk_ink", 0.0)
    # Sofa, Stechuhr, Garderobe mit Helmen, Pinnwand
    p.box((5.9, 0.28, 16.5), (0.9, 0.44, 2.3), "nk_cloth", 0.12, seg=3)
    p.box((6.25, 0.72, 16.5), (0.3, 0.7, 2.3), "nk_cloth", 0.12, seg=3)
    for z in (15.3, 17.7):
        p.box((5.9, 0.45, z), (0.9, 0.52, 0.26), "nk_cloth", 0.1, seg=3)
    p.box((5.85, 0.54, 16.1), (0.6, 0.12, 0.8), "nk_plank", 0.05, (0, 0.2, 0))
    p.box((6.58, 1.7, 12.9), (0.06, 1.3, 2.4), "nk_wood", 0.02)
    p.box((6.54, 1.7, 12.9), (0.04, 1.16, 2.26), "nk_plank", 0.0)
    for i in range(9):
        p.box((6.51, 1.35 + 0.35 * (i % 3), 12.05 + 0.75 * (i // 3) + 0.08 * (i % 2)), (0.01, 0.26, 0.2), ("nk_white", "nk_rail", "nk_paper")[i % 3], 0.0, (0.05 * (i - 4), 0, 0))
    p.box((-7.52, 1.55, 17.2), (0.12, 0.6, 0.45), "nk_dark", 0.03)
    p.cyl((-7.44, 1.66, 17.2), 0.15, 0.03, "nk_paper", "x", seg=16, r=0.0)
    p.box((-7.55, 1.75, 18.6), (0.06, 0.12, 1.5), "nk_wood", 0.02)
    for i, m in enumerate(("nk_rail", "nk_white", "nk_rail")):
        z = 18.1 + i * 0.5
        p.rod((-7.5, 1.72, z), (-7.36, 1.76, z), 0.015, "nk_zinc", 5, 0.0)
        turned(p, [(0.17, 0.0), (0.16, 0.06), (0.1, 0.13), (0.0, 0.15)], m, (-7.32, 1.7, z), 12)
    p.box((-7.4, 1.2, 18.6), (0.16, 0.95, 0.42), "nk_blue", 0.07)


def mug(p, at, m):
    p.cyl(at + Vector((0, 0.055, 0)), 0.045, 0.11, m, seg=12, r=0.008)
    p.cyl(at + Vector((0, 0.106, 0)), 0.036, 0.012, "nk_bark", seg=12, r=0.0)
    p.tube([at + Vector((0.04, 0.085, 0)), at + Vector((0.075, 0.075, 0)), at + Vector((0.075, 0.035, 0)), at + Vector((0.04, 0.025, 0))], 0.009, m, 5)


def chair(p, xf):
    q = lib.Part("tmp")
    q.box((0, 0.46, 0), (0.44, 0.05, 0.42), "nk_wood", 0.02)
    q.box((0, 0.85, -0.2), (0.44, 0.26, 0.04), "nk_wood", 0.02)
    for sx in (-0.19, 0.19):
        q.tube([(sx, 0, 0.19), (sx, 0.44, 0.17), (sx, 0.44, -0.18), (sx, 0.96, -0.22)], 0.016, "nk_zinc", 6)
        q.rod((sx, 0, -0.2), (sx, 0.44, -0.17), 0.016, "nk_zinc", 6, 0.0)
    p.merge(q.bm, None, xf)


def south_aisle(p):
    for x, m in ((-9.0, "nk_cold"), (-2.0, "nk_cold"), (2.9, "nk_hot")):                  # Pumpen mit Motor
        p.box((x, 0.14, 38.0), (3.6, 0.28, 1.3), "nk_shell", 0.05)
        p.cyl((x - 0.8, 0.95, 38.0), 0.5, 1.4, "nk_blue", "x", seg=18, r=0.08)
        for i in range(6):
            p.cyl((x - 1.3 + i * 0.2, 0.95, 38.0), 0.55, 0.05, "nk_blue", "x", seg=18, r=0.0)
        p.cyl((x + 0.15, 0.95, 38.0), 0.12, 0.5, "nk_zinc", "x", seg=10, r=0.0)
        p.cyl((x + 0.95, 0.95, 38.0), 0.62, 0.6, m, "x", seg=20, r=0.12)
        pipe(p, [(x + 0.95, 1.4, 38.0), (x + 0.95, 2.7, 38.0), (x + 0.95, 2.7, 34.0)], 0.2, m, 0.45, 12)
        pipe(p, [(x + 1.2, 0.95, 38.0), (x + 1.75, 0.95, 38.0), (x + 1.75, 0.0, 38.0)], 0.2, m, 0.3, 12)
        p.box((x - 0.8, 1.55, 38.0), (0.3, 0.22, 0.3), "nk_dark", 0.03)
    # Werkbank mit Schraubstock und Lochwand, Regal, Fässer
    p.box((11.6, 0.86, 39.0), (3.0, 0.1, 0.9), "nk_wood", 0.02)
    for x in (10.25, 12.95):
        p.box((x, 0.41, 39.0), (0.1, 0.82, 0.8), "nk_steel", 0.01)
    p.box((11.0, 0.55, 39.0), (0.9, 0.5, 0.75), "nk_red", 0.03)
    p.box((12.6, 1.02, 38.8), (0.24, 0.22, 0.4), "nk_steel", 0.03)
    p.box((11.6, 1.9, 39.52), (3.0, 1.3, 0.05), "nk_plank", 0.01)
    rng = random.Random(4)
    for i in range(12):
        x, y = 10.35 + (i % 6) * 0.48, 2.25 - (i // 6) * 0.6
        h = rng.uniform(0.2, 0.42)
        p.box((x, y - h / 2, 39.46), (0.05, h, 0.03), rng.choice(("nk_zinc", "nk_dark", "nk_red", "nk_rail")), 0.01)
        p.box((x, y, 39.46), (0.13, 0.07, 0.04), "nk_zinc", 0.01)
    for x in (16.0, 17.9, 19.8):
        for z in (38.6, 39.4):
            p.box((x, 1.2, z), (0.06, 2.4, 0.06), "nk_steel", 0.0)
    for y in (0.35, 1.05, 1.75, 2.35):
        p.box((17.9, y, 39.0), (3.9, 0.05, 0.86), "nk_zinc", 0.0)
        for i in range(5):
            if rng.random() < 0.75 and y < 2.0:
                h = rng.uniform(0.25, 0.5)
                p.box((16.4 + i * 0.75, y + h / 2 + 0.03, 39.0), (rng.uniform(0.4, 0.66), h, 0.6), rng.choice(("nk_plank", "nk_plank", "nk_steel", "nk_red", "nk_white")), 0.02, (0, rng.uniform(-0.15, 0.15), 0))
    for x, z, m in ((-14.6, 38.7, "nk_blue"), (-15.5, 38.8, "nk_red"), (-15.0, 38.0, "nk_blue"), (-16.4, 38.4, "nk_rail")):
        p.cyl((x, 0.45, z), 0.31, 0.88, m, seg=16, r=0.03)
        for y in (0.3, 0.62):
            p.cyl((x, y, z), 0.33, 0.04, m, seg=16, r=0.0)
    k.ladder(p, (-17.55, 0, 37.0), 8.4, math.pi / 2)


def crane(p):
    x = 17.4
    for dx in (-0.55, 0.55):
        beam(p, (x + dx, 9.5, 21.2), (x + dx, 9.5, 38.8), "nk_rail", 0.3, 0.7)
    for z in (21.35, 38.65):
        p.box((x, 9.3, z), (2.6, 0.45, 0.5), "nk_rail", 0.05)
        for dx in (-0.95, 0.95):
            p.cyl((x + dx, 9.12, z), 0.2, 0.16, "nk_dark", "z", seg=12, r=0.02)
    p.box((x, 10.05, 33.0), (1.7, 0.6, 1.5), "nk_steel", 0.06)
    p.cyl((x, 10.4, 33.0), 0.3, 1.2, "nk_dark", "x", seg=12, r=0.03)
    for dx in (-0.12, 0.12):
        p.rod((x + dx, 6.9, 33.0), (x + dx, 9.8, 33.0), 0.018, "nk_ink", 5, 0.0)
    p.box((x, 6.7, 33.0), (0.5, 0.5, 0.26), "nk_rail", 0.06)
    p.tube([(x, 6.45, 33.0), (x, 6.2, 33.0), (x + 0.2, 6.02, 33.0), (x + 0.16, 5.82, 33.0), (x - 0.08, 5.8, 33.0), (x - 0.18, 5.95, 33.0)], 0.05, "nk_dark", 8)
    p.box((x - 0.2, 8.35, 23.6), (1.3, 1.5, 1.3), "nk_rail", 0.08)                         # Führerkabine
    p.box((x - 0.2, 8.55, 23.6), (1.34, 0.8, 1.0), "nk_dark", 0.02)


def cabinets(p):
    """Schaltschränke an der Nordwand neben der Treppe und westlich des Anbaus."""
    rng = random.Random(9)
    for i in range(4):
        x = 16.6 + i * 1.05
        p.box((x, 1.1, 20.85), (1.0, 2.2, 0.8), "nk_steel", 0.03)
        p.box((x, 1.1, 21.27), (0.86, 2.0, 0.03), "nk_wainscot", 0.01)
        for j in range(4):
            p.cyl((x - 0.24 + j * 0.16, 1.85, 21.3), 0.035, 0.04, rng.choice(("nk_l_green", "nk_l_green", "nk_l_amber")), "z", seg=8, r=0.0)
        p.box((x, 1.5, 21.29), (0.4, 0.26, 0.02), "nk_paper", 0.0)
        p.box((x + 0.32, 1.0, 21.3), (0.05, 0.24, 0.05), "nk_zinc", 0.01)
    for i in range(4):
        x = -13.2 + i * 1.05
        p.box((x, 1.1, 20.85), (1.0, 2.2, 0.8), "nk_blue", 0.03)
        for j in range(7):
            p.box((x, 0.5 + j * 0.1, 21.27), (0.7, 0.04, 0.03), "nk_dark", 0.0)
        for j in range(3):
            p.cyl((x - 0.2 + j * 0.2, 1.8, 21.28), 0.04, 0.04, rng.choice(("nk_l_green", "nk_l_red", "nk_l_amber")), "z", seg=8, r=0.0)


def rotor():
    p = Part("Rotor", tuple(AXIS))
    y, z = AXIS.y, AXIS.z
    p.rod((-13.0, y, z), (15.0, y, z), 0.3, "nk_zinc", 16, 0.0)
    for x, r in ((-8.0, 0.75), (-1.05, 0.85), (6.1, 0.85), (12.85, 0.6)):
        p.cyl((x, y, z), r, 0.34, "nk_zinc", "x", seg=24, r=0.03)
        for i in range(8):
            a = math.tau * i / 8
            p.box((x, y + math.cos(a) * r * 0.99, z + math.sin(a) * r * 0.99), (0.36, 0.05, r * 0.4), "nk_rail" if i % 2 else "nk_ink", 0.0, (a, 0, 0))
            p.cyl((x + 0.2, y + math.cos(a + 0.4) * r * 0.7, z + math.sin(a + 0.4) * r * 0.7), 0.06, 0.1, "nk_dark", "x", seg=6, r=0.0)
    p.build(38)


# --- Leitstand -----------------------------------------------------------------------------------------------

def control():
    p = Part("Control")
    x, z, y = DESK_X, STAND_Z, F2
    # flaches Mittelpult: tief genug, dass man über die Kante auf die Ventile sieht
    p.box((x, y + 0.36, z + 0.86), (4.6, 0.68, 0.62), "nk_steel", 0.05)
    p.box((x, y + 0.73, z + 0.84), (4.8, 0.08, 0.86), "nk_cream", 0.03)
    rng = random.Random(12)
    for i in range(16):                                                                    # Leuchttaster
        a = x - 1.95 + (i % 8) * 0.26
        p.box((a, y + 0.78, z + 0.72 + (i // 8) * 0.24), (0.15, 0.04, 0.15), rng.choice(("nk_l_green", "nk_l_amber", "nk_l_green", "nk_white", "nk_l_red")), 0.01)
    for i in range(7):                                                                     # Kippschalter
        a = x + 0.2 + i * 0.16
        p.cyl((a, y + 0.78, z + 1.2), 0.04, 0.03, "nk_dark", seg=10, r=0.0)
        p.rod((a, y + 0.78, z + 1.2), (a, y + 0.86, z + 1.2 + (0.05 if i % 3 else -0.05)), 0.014, "nk_zinc", 6, 0.0)
    for i in range(3):                                                                     # Schieberegler
        a = x + 0.28 + i * 0.22
        p.box((a, y + 0.775, z + 0.8), (0.03, 0.01, 0.36), "nk_ink", 0.0)
        p.box((a, y + 0.80, z + 0.7 + 0.1 * i), (0.1, 0.05, 0.05), "nk_red", 0.01)
    p.box((x + 1.5, y + 0.80, z + 0.82), (0.44, 0.08, 0.44), "nk_rail", 0.02)              # Sockel des Notknopfs
    p.cyl((x + 1.5, y + 0.845, z + 0.82), 0.16, 0.03, "nk_ink", seg=20, r=0.0)
    mug(p, Vector((x - 2.2, y + 0.77, z + 1.2)), "nk_white")
    p.box((x + 2.0, y + 0.78, z + 1.05), (0.3, 0.02, 0.4), "nk_paper", 0.0, (0, 0.2, 0))
    # schräge Flügel links und rechts mit je zwei Instrumenten, zum Bedienplatz gedreht
    dials = []
    for side in (-1, 1):
        yaw = math.pi - side * 0.62
        c = Vector((x + side * 2.95, y, z + 0.45))
        xf = place(c, yaw)
        q = lib.Part("tmp")
        q.box((0, 0.4, -0.12), (1.7, 0.8, 0.6), "nk_steel", 0.05)
        q.merge(lib.prism([(0.18, 0.78), (0.18, 0.86), (-0.12, 1.62), (-0.42, 1.62), (-0.42, 0.78)], (0, 0, 1), (0, 1, 0), (1, 0, 0), -0.85, 0.85), "nk_cream")
        q.box((0, 1.66, -0.27), (1.76, 0.08, 0.36), "nk_steel", 0.03)
        q.box((0, 0.84, 0.2), (1.7, 0.1, 0.1), "nk_steel", 0.02)
        tilt = -math.atan2(0.3, 0.76)
        for d in (-0.42, 0.42):
            at = Matrix.Translation(Vector((d, 1.27, 0.035))) @ Matrix.Rotation(tilt, 4, "X")
            dial(q, at, 0.27)
            for j in range(3):
                spot = Matrix.Translation(Vector((d - 0.14 + j * 0.14, 0.915, 0.17))) @ Matrix.Rotation(tilt, 4, "X")
                b = bmesh.new()
                bmesh.ops.create_cube(b, size=1.0)
                bmesh.ops.transform(b, matrix=Matrix.Diagonal(Vector((0.09, 0.05, 0.03, 1))), verts=b.verts)
                q.merge(b, ("nk_l_green", "nk_l_amber", "nk_l_red")[j], spot)
            o = xf @ at @ Vector((0, 0, 0.036))
            dials.append([o.x, o.y, o.z, yaw, tilt])
        p.merge(q.bm, None, xf)
    office_chair(p, place((x + 1.5, y, z - 0.9), 2.4))
    office_chair(p, place((x - 2.4, y, z - 1.6), 0.8))
    mimic(p)
    server_wall(p)
    # Fensterbank im Norden mit Pflanze, Radio und Ordnern
    p.box((-0.5, y + 0.86, 10.75), (12.6, 0.07, 0.75), "nk_wood", 0.02)
    for a in (-6.4, -2.6, 1.6, 5.4):
        p.box((a, y + 0.42, 10.75), (0.08, 0.84, 0.6), "nk_steel", 0.0)
    for i in range(9):
        p.box((-5.9 + i * 0.1, y + 1.05, 10.62), (0.08, 0.32, 0.26), ("nk_red", "nk_blue", "nk_cream", "nk_steel")[i % 4], 0.01, (0, 0, 0.12 if i == 8 else 0))
    p.box((3.4, y + 1.04, 10.68), (0.62, 0.3, 0.2), "nk_wood", 0.04)
    p.cyl((3.25, y + 1.04, 10.79), 0.1, 0.02, "nk_ink", "z", seg=14, r=0.0)
    p.rod((3.65, y + 1.18, 10.68), (3.85, y + 1.75, 10.62), 0.008, "nk_zinc", 5, 0.0)
    turned(p, [(0.12, 0.0), (0.16, 0.26), (0.13, 0.26), (0.12, 0.2), (0.0, 0.2)], "nk_brick", (4.8, y + 0.9, 10.7), 14)
    k.tuft(p, (4.8, y + 1.1, 10.7), random.Random(2), 0.55, 11, "nk_leaf")
    crt(p, place((-2.9, y + 0.9, 10.75), 0.0))
    crt(p, place((-1.9, y + 0.9, 10.75), -0.25))
    p.box((-2.5, y + 0.91, 11.02), (0.6, 0.04, 0.2), "nk_cream", 0.01)
    # Planungstisch mit Bauplan, Lineal und Modell des Kühlturms (mehr Etats als Beton)
    p.box((-0.6, y + 0.84, 14.4), (2.5, 0.07, 1.3), "nk_wood", 0.02)
    for a in (-1.7, 0.5):
        p.box((a, y + 0.4, 14.4), (0.09, 0.8, 1.1), "nk_steel", 0.02)
    p.box((-0.9, y + 0.88, 14.42), (1.5, 0.008, 0.95), "nk_blue", 0.0, (0, 0.04, 0))
    for i in range(5):
        p.box((-1.4 + i * 0.25, y + 0.886, 14.3 + 0.12 * (i % 2)), (0.018, 0.004, 0.5), "nk_white", 0.0)
        p.box((-0.9, y + 0.886, 14.1 + i * 0.15), (1.1, 0.004, 0.014), "nk_white", 0.0)
    turned(p, [(0.2, 0.0), (0.13, 0.26), (0.125, 0.34), (0.14, 0.42), (0.12, 0.42), (0.0, 0.3)], "nk_white", (0.35, y + 0.875, 14.2), 18)
    mug(p, Vector((0.4, y + 0.875, 14.75)), "nk_red")
    # Decke
    p.box((-0.5, s.ROOF2 - 0.27, 15.15), (14.4, 0.06, 9.7), "nk_wall", 0.0)
    for a in (-4.6, 0.0, 4.4):
        for b in (13.0, 17.0):
            p.box((a, s.ROOF2 - 0.33, b), (2.2, 0.08, 0.62), "nk_dark", 0.02)
            p.box((a, s.ROOF2 - 0.38, b), (2.05, 0.04, 0.48), "nk_l_lamp", 0.0)
    p.cyl((4.9, s.ROOF2 - 0.45, 19.0), 0.13, 0.3, "nk_l_red", seg=12, r=0.05)
    for a in (5.05, 6.55):                                                                 # Türrahmen, Tür steht offen
        p.box((a, y + 1.18, 20.2), (0.12, 2.36, 0.5), "nk_steel", 0.02)
    p.box((5.8, y + 2.4, 20.2), (1.6, 0.12, 0.5), "nk_steel", 0.02)
    p.box((6.52, y + 1.16, 19.42), (0.06, 2.28, 1.36), "nk_wainscot", 0.02)
    p.cyl((6.46, y + 1.05, 18.86), 0.045, 0.06, "nk_zinc", "x", seg=10, r=0.01)
    p.box((4.35, y + 0.14, 11.2), (0.34, 0.28, 0.34), "nk_dark", 0.03)                     # Papierkorb
    r2 = random.Random(5)
    for i in range(9):
        k.blob(p, (4.3 + r2.uniform(-0.6, 0.5), y + 0.06 + (0.24 if i < 3 else 0), 11.3 + r2.uniform(-0.3, 0.7)), 0.07, r2, "nk_paper", 0.9, 1)
    ob = p.build(38)
    ob["dials"] = dials


def crt(p, xf):
    q = lib.Part("tmp")
    q.box((0, 0.27, -0.02), (0.52, 0.46, 0.42), "nk_cream", 0.05)
    q.box((0, 0.29, 0.2), (0.42, 0.33, 0.03), "nk_dark", 0.02)
    q.box((0, 0.29, 0.215), (0.36, 0.27, 0.02), "nk_l_screen", 0.008)
    q.box((0, 0.03, 0), (0.34, 0.06, 0.3), "nk_cream", 0.02)
    p.merge(q.bm, None, xf)


def office_chair(p, xf):
    q = lib.Part("tmp")
    for i in range(5):
        a = math.tau * i / 5
        q.rod((0, 0.1, 0), (math.cos(a) * 0.3, 0.07, math.sin(a) * 0.3), 0.025, "nk_dark", 6, 0.0)
        q.cyl((math.cos(a) * 0.3, 0.035, math.sin(a) * 0.3), 0.035, 0.05, "nk_ink", "x", seg=8, r=0.0)
    q.rod((0, 0.1, 0), (0, 0.46, 0), 0.03, "nk_zinc", 8, 0.0)
    q.box((0, 0.5, 0), (0.5, 0.1, 0.48), "nk_cloth", 0.04, seg=3)
    q.box((0, 0.86, -0.24), (0.44, 0.5, 0.09), "nk_cloth", 0.04, (0.1, 0, 0), seg=3)
    q.rod((0, 0.45, -0.2), (0, 0.75, -0.27), 0.025, "nk_dark", 6, 0.0)
    p.merge(q.bm, None, xf)


def mimic(p):
    """Schaubild an der Westwand: Becken, Turbine, Kühltürme als leuchtende Linien."""
    y = F2
    wall = -7.66
    p.box((wall + 0.06, y + 2.0, 15.4), (0.14, 2.5, 7.4), "nk_dark", 0.03)
    p.box((wall + 0.14, y + 2.0, 15.4), (0.03, 2.3, 7.2), "nk_wainscot", 0.0)
    f = wall + 0.17

    def bar(z0, y0, z1, y1, m, w=0.05):
        p.box((f, y + (y0 + y1) / 2, (z0 + z1) / 2), (0.02, abs(y1 - y0) + w, abs(z1 - z0) + w), m, 0.0)

    def disc(z, h, r, m, up=0.0):
        p.cyl((f + up, y + h, z), r, 0.02, m, "x", seg=24, r=0.0)
    disc(18.0, 1.9, 0.62, "nk_white")                                                      # Reaktor
    disc(18.0, 1.9, 0.54, "nk_dark", 0.01)
    disc(18.0, 1.75, 0.34, "nk_l_blue", 0.02)
    bar(17.4, 2.2, 16.2, 2.2, "nk_l_amber")
    bar(16.2, 2.2, 16.2, 1.9, "nk_l_amber")
    p.merge(lib.prism([(16.4, 1.55), (16.4, 2.0), (15.0, 2.35), (15.0, 1.2)], (0, 0, 1), (0, 1, 0), (1, 0, 0), 0, 0.02, (f - 0.01, y, 0)), "nk_white")
    disc(14.3, 1.78, 0.3, "nk_white")
    disc(14.3, 1.78, 0.24, "nk_l_green", 0.01)
    bar(15.0, 1.78, 14.6, 1.78, "nk_white")
    bar(14.0, 1.78, 13.4, 1.78, "nk_l_amber")
    bar(13.4, 1.78, 13.4, 2.6, "nk_l_amber")
    bar(13.4, 2.6, 12.6, 2.6, "nk_l_amber")
    for z in (12.9, 12.1):
        p.merge(lib.prism([(z - 0.32, 1.2), (z + 0.32, 1.2), (z + 0.2, 1.75), (z + 0.24, 2.1), (z - 0.24, 2.1), (z - 0.2, 1.75)], (0, 0, 1), (0, 1, 0), (1, 0, 0), 0, 0.02, (f - 0.01, y, 0)), "nk_white")
    bar(12.0, 1.1, 18.0, 1.1, "nk_l_blue")
    bar(18.0, 1.1, 18.0, 1.3, "nk_l_blue")
    rng = random.Random(6)
    for i in range(26):
        p.box((f, y + rng.choice((0.98, 2.82, 2.94)), 12.0 + i * 0.26), (0.03, 0.07, 0.09), rng.choice(("nk_l_green", "nk_l_green", "nk_l_amber", "nk_l_red", "nk_white")), 0.0)


def server_wall(p):
    """Ostwand: Rechenschränke mit Bandspulen, eine Generation vor der ersten Garage."""
    y = F2
    for i in range(4):
        z = 11.2 + i * 1.12
        p.box((6.32, y + 1.05, z), (0.72, 2.1, 1.06), "nk_cream", 0.04)
        p.box((5.95, y + 1.5, z), (0.03, 0.9, 0.9), "nk_dark", 0.01)
        if i % 2 == 0:
            for a in (-0.21, 0.21):
                p.cyl((5.92, y + 1.62, z + a), 0.19, 0.03, "nk_zinc", "x", seg=18, r=0.0)
                p.cyl((5.90, y + 1.62, z + a), 0.12, 0.03, "nk_bark", "x", seg=14, r=0.0)
            p.box((5.92, y + 1.22, z), (0.02, 0.2, 0.7), "nk_red", 0.0)
        else:
            for j in range(20):
                p.box((5.925, y + 1.2 + (j // 5) * 0.17, z - 0.32 + (j % 5) * 0.16), (0.02, 0.06, 0.07), ("nk_l_green", "nk_l_amber", "nk_l_green", "nk_l_red", "nk_white")[(j * 7 + i) % 5], 0.0)
        for j in range(5):
            p.box((5.95, y + 0.3 + j * 0.13, z), (0.02, 0.05, 0.8), "nk_steel", 0.0)


# --- Reaktorhalle ----------------------------------------------------------------------------------------------

def reactor():
    p = Part("ReactorIn")
    c = Vector((s.RC[0], 0, s.RC[1]))
    turned(p, [(11.45, 0.02), (6.0, 0.02)], "nk_floor", tuple(c), 48)
    p.box((-19.2, -0.03, 30.0), (3.6, 0.1, 2.7), "nk_floor", 0.0)
    turned(p, [(RIM_R + 0.55, 0.021), (RIM_R + 0.55, 0.035), (RIM_R + 0.4, 0.035), (RIM_R + 0.4, 0.021)], "nk_line", tuple(c), 48)
    turned(p, [(RIM_R, 0.0), (RIM_R, RIM_H - 0.12), (RIM_R + 0.06, RIM_H - 0.1), (RIM_R + 0.06, RIM_H), (POOL_R - 0.05, RIM_H), (POOL_R - 0.05, RIM_H - 0.1), (POOL_R, RIM_H - 0.12), (POOL_R, 0.0)], "nk_tile", tuple(c), 48)
    turned(p, [(RIM_R + 0.01, 0.5), (RIM_R + 0.025, 0.51), (RIM_R + 0.025, 0.66), (RIM_R + 0.01, 0.67)], "nk_brand_a", tuple(c), 48)
    for i in (0, 1):                                                                       # Beckenleiter
        z = c.z + 5.35 - 0.0
        p.tube([(c.x - 1.3 + i * 0.5, 0.3, z), (c.x - 1.3 + i * 0.5, 1.5, z + 0.05), (c.x - 1.3 + i * 0.5, 1.65, z + 0.4), (c.x - 1.3 + i * 0.5, 1.5, z + 0.75), (c.x - 1.3 + i * 0.5, 0.05, z + 0.8)], 0.03, "nk_zinc", 8)
    # Lademaschine: Brücke schräg über dem Becken, damit man vom Eingang aus das Wasser sieht
    m = lib.Part("tmp")
    for sx in (-1, 1):
        for sz in (-0.7, 0.7):
            beam(m, (sx * 7.2, 0.0, sz), (sx * 7.2, 4.4, sz * 0.7), "nk_rail", 0.24, 0.24)
        beam(m, (sx * 7.2, 0.3, -0.9), (sx * 7.2, 0.3, 0.9), "nk_dark", 0.3, 0.3)
        beam(m, (sx * 7.2, 2.3, -0.6), (sx * 7.2, 2.3, 0.6), "nk_rail", 0.14, 0.14)
    for sz in (-0.5, 0.5):
        beam(m, (-7.4, 4.6, sz), (7.4, 4.6, sz), "nk_rail", 0.26, 0.5)
        railing(m, [(-7.2, 4.85, sz * 1.24), (7.2, 4.85, sz * 1.24)], "nk_rail", 0.8, 2.4, 0.03)
    m.box((3.4, 5.05, 0), (2.2, 0.5, 1.5), "nk_steel", 0.06)
    m.rod((3.4, 1.4, 0), (3.4, 5.0, 0), 0.07, "nk_zinc", 8, 0.0)
    m.box((3.4, 1.5, 0), (0.34, 0.6, 0.34), "nk_dark", 0.05)
    p.merge(m.bm, None, Matrix.Translation(c) @ Matrix.Rotation(BRIDGE_YAW, 4, "Y"))
    # Antriebe der Steuerstäbe: hängen an vier Armen von der Wand
    turned(p, [(1.7, 8.2), (1.7, 9.6), (1.3, 9.9), (0.0, 9.9)], "nk_steel", tuple(c), 24)
    turned(p, [(0.0, 8.2), (1.7, 8.2)][::-1], "nk_dark", tuple(c), 24)
    for i in range(7):
        a = math.tau * i / 6
        q = c + (Vector((math.cos(a), 0, -math.sin(a))) * 1.05 if i < 6 else Vector((0, 0, 0)))
        p.cyl(q + Vector((0, 10.9, 0)), 0.22, 2.2, "nk_zinc", seg=12, r=0.04)
        p.cyl(q + Vector((0, 12.1, 0)), 0.1, 0.24, "nk_l_green", seg=10, r=0.02)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        d = Vector((math.cos(a), 0, -math.sin(a)))
        beam(p, c + d * 1.5 + Vector((0, 9.2, 0)), c + d * 11.3 + Vector((0, 10.6, 0)), "nk_steel", 0.26, 0.44)
        beam(p, c + d * 6.5 + Vector((0, 9.8, 0)), c + d * 11.3 + Vector((0, 7.6, 0)), "nk_steel", 0.16, 0.2)
    # Dampferzeuger im Norden und Süden
    for sz, tz in ((-1, 26.0), (1, 34.0)):
        q = Vector((c.x, 0, c.z + sz * 9.4))
        p.cyl(q + Vector((0, 0.25, 0)), 1.6, 0.5, "nk_shell", seg=24, r=0.05)
        turned(p, [(0.9, 0.5), (1.15, 1.0), (1.15, 5.2), (1.55, 6.2), (1.55, 9.0), (1.2, 9.9), (0.5, 10.4), (0.0, 10.45)], "nk_case", tuple(q), 24)
        for y in (1.4, 4.9, 6.4, 8.8):
            turned(p, [(1.2 if y < 6 else 1.6, y - 0.1), (1.32 if y < 6 else 1.72, y - 0.08), (1.32 if y < 6 else 1.72, y + 0.08), (1.2 if y < 6 else 1.6, y + 0.1)], "nk_steel", tuple(q), 24)
        pipe(p, [q + Vector((0, 10.3, 0)), q + Vector((0, 11.4, 0)), (c.x + 5.6, 11.4, c.z + sz * 7.4), (c.x + 8.6, 6.6, tz), (-19.6, 6.6, tz)], 0.45, "nk_hot", 1.0, 16)
        pipe(p, [q + Vector((-0.4, 2.35, -sz * 1.0)), Vector((c.x - 0.4, 2.35, c.z + sz * 5.1)), Vector((c.x - 0.4, 0.6, c.z + sz * 5.1))], 0.24, "nk_cold", 0.35, 12)
        pipe(p, [q + Vector((0.4, 2.75, -sz * 1.0)), Vector((c.x + 0.4, 2.75, c.z + sz * 4.8)), Vector((c.x + 0.4, 0.6, c.z + sz * 4.8))], 0.24, "nk_hot", 0.35, 12)
    # Wandleuchten, Warnleuchten
    for i in range(8):
        a = math.pi / 8 + i * math.pi / 4
        d = Vector((math.cos(a), 0, -math.sin(a)))
        at = c + d * 11.3 + Vector((0, 5.4, 0))
        p.box(at, (0.3, 0.2, 1.3), "nk_dark", 0.03, (0, a, 0))
        p.box(at - Vector((0, 0.12, 0)) - d * 0.03, (0.22, 0.06, 1.15), "nk_l_lamp", 0.0, (0, a, 0))
        if i % 2 == 0:
            p.cyl(c + d * 11.2 + Vector((0, 4.2, 0)), 0.14, 0.32, "nk_l_red", seg=12, r=0.05)
    # Messpult und Kisten am Rand, Kabelrinne
    for i, a in enumerate((math.radians(150), math.radians(168), math.radians(205))):
        d = Vector((math.cos(a), 0, -math.sin(a)))
        xf = Matrix.Translation(c + d * 10.7) @ Matrix.Rotation(a - math.pi / 2, 4, "Y")
        q = lib.Part("tmp")
        q.box((0, 0.95, 0), (1.5, 1.9, 0.8), "nk_steel" if i != 1 else "nk_cream", 0.04)
        q.box((0, 1.3, 0.41), (1.2, 0.8, 0.03), "nk_dark", 0.01)
        for j in range(8):
            q.box((-0.45 + (j % 4) * 0.3, 1.45 - (j // 4) * 0.3, 0.43), (0.16, 0.12, 0.02), ("nk_l_green", "nk_l_screen", "nk_l_amber")[(i + j) % 3], 0.0)
        p.merge(q.bm, None, xf)
    p.build(38)
    q = Part("Rods", (c.x, 8.2, c.z))
    for i in range(7):
        a = math.tau * i / 6
        o = c + (Vector((math.cos(a), 0, -math.sin(a))) * 1.05 if i < 6 else Vector((0, 0, 0)))
        q.cyl(o + Vector((0, 5.0, 0)), 0.15, 8.4, "nk_zinc", seg=12, r=0.02)
        for y in (6.0, 6.7, 7.4):
            q.cyl(o + Vector((0, y, 0)), 0.158, 0.3, "nk_orange", seg=12, r=0.0)
        q.cyl(o + Vector((0, 2.6, 0)), 0.2, 1.1, "nk_dark", seg=12, r=0.04)
    q.build(38)
    w = Part("Water", (c.x, 0.78, c.z))
    turned(w, [(POOL_R, 0.0), (0.0, 0.0)], "nk_tile", (c.x, 0.78, c.z), 48)
    w.build()


# --- Kleinteile ---------------------------------------------------------------------------------------------------

def small():
    p = Part("Wheel")
    r = 0.34
    p.tube([(math.cos(a) * r, math.sin(a) * r, 0) for a in steps(0, math.tau, 24)], 0.036, "nk_red", 8)
    for i in range(5):
        a = math.tau * i / 5
        p.rod((0, 0, 0), (math.cos(a) * r, math.sin(a) * r, 0), 0.024, "nk_red", 8, 0.0)
    p.cyl((0, 0, 0), 0.075, 0.12, "nk_dark", "z", seg=12, r=0.015)
    p.box((0, r, 0.02), (0.1, 0.1, 0.07), "nk_white", 0.02)                              # Markierung: so sieht man die Drehung
    p.build(38)
    for name, size in (("Needle", 0.27), ("ValveNeedle", 0.19)):
        q = Part(name)
        q.merge(lib.prism([(-0.05 * size / 0.27, -0.06), (0.05 * size / 0.27, -0.06), (0.012, size * 0.8), (-0.012, size * 0.8)], (1, 0, 0), (0, 1, 0), (0, 0, 1), 0.0, 0.012), "nk_red")
        q.cyl((0, 0, 0.01), 0.035, 0.03, "nk_ink", "z", seg=12, r=0.0)
        q.build(38)
    q = Part("Button")
    q.cyl((0, 0.03, 0), 0.07, 0.06, "nk_dark", seg=16, r=0.0)
    q.cyl((0, 0.075, 0), 0.13, 0.07, "nk_l_red", seg=20, r=0.03)
    q.build(38)
    d = Part("Duck")
    rng = random.Random(1)
    k.blob(d, (0, 0.1, 0.02), 0.17, rng, "nk_duck", 0.7, 2)
    k.blob(d, (0, 0.3, -0.1), 0.105, rng, "nk_duck", 1.0, 2)
    d.box((0, 0.29, -0.215), (0.09, 0.035, 0.08), "nk_orange", 0.014)
    for x in (-0.05, 0.05):
        d.cyl((x, 0.335, -0.185), 0.018, 0.02, "nk_ink", "z", seg=8, r=0.0)
    d.cyl((0, 0.395, -0.1), 0.1, 0.03, "nk_white", seg=14, r=0.0)                         # Schutzhelm
    turned(d, [(0.085, 0.4), (0.08, 0.45), (0.0, 0.49)], "nk_white", (0, 0, -0.1), 14)
    d.box((0, 0.15, 0.2), (0.07, 0.06, 0.1), "nk_duck", 0.02, (-0.5, 0, 0))
    d.build(40)
