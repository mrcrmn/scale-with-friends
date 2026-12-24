"""Die drei fahrbaren Boote: Schlauchboot „Bubble“, Arbeitsboot „Load Balancer“, Tretboot „Pre-Revenue“.

Jedes Boot ist eine eigene .glb in assets/models/boats/ mit einzelnen Bauteilen und Gelenken: Motor kippt und
schwenkt, Schrauben, Ruder, Steuerrad, Hebel, Zeiger, Radar, Pedale. „Lid“ ist der unsichtbare Deckel, der das
Wasser aus dem Boot hält, „Far“ die einfache Fassung für die Ferne. Maße passen zu data/boats/*.tres.

    blender -b --factory-startup -P tools/blender/build_boats.py -- --preview <ordner> [--only dinghy]
"""

import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from boat_parts import *  # noqa: E402,F403
from boat_parts import Model, bow, circle, lib, limb, move, rect, spline, tech  # noqa: E402

FOLDER = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
ONLY = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None


# --- Schlauchboot ---------------------------------------------------------------------------------

def dinghy():
    stage = lib.Stage("SWF_Dinghy", "boats/dinghy.glb", "Dinghy")
    TUBE = 0.205
    #        z     Deck  Kimm   Kiel   Kimm-y  Oberkante
    v = [(1.60, 0.56, 0.54, -0.17, -0.05, 0.10), (0.6, 0.57, 0.55, -0.18, -0.05, 0.10), (-0.4, 0.55, 0.50, -0.17, -0.02, 0.12),
         (-1.1, 0.42, 0.34, -0.10, 0.05, 0.18), (-1.55, 0.22, 0.15, 0.02, 0.14, 0.25), (-1.80, 0.05, 0.03, 0.17, 0.22, 0.31)]
    p = Model("Hull")
    hull(p, v, "boat_liner", "boat_liner", "boat_liner", 0.03, 0.0, None, cap=None, deck="boat_grip", n=20)
    for sx in (-0.30, 0.30):                                                   # Längsstufen im Boden
        p.tube([(sx, -0.118, 1.58), (sx, -0.122, 0.5), (sx * 0.96, -0.108, -0.4), (sx * 0.7, -0.03, -1.05)], 0.014, "boat_liner", 6)
    # Schlauch: hinten Kegel, vorn zum Bug hochgezogen
    side = [(0.70, 0.215, 1.98), (0.70, 0.215, 1.78), (0.70, 0.215, 1.45), (0.70, 0.215, 0.4), (0.69, 0.225, -0.5), (0.60, 0.27, -1.10), (0.38, 0.335, -1.60), (0.0, 0.385, -1.84)]
    radii = [0.03, 0.15, TUBE, TUBE, TUBE, TUBE * 0.985, TUBE * 0.95, TUBE * 0.93]
    path = side + [(-x, y, z) for x, y, z in side[-2::-1]]
    limb(p, path, radii + radii[-2::-1], "boat_hull", 18, 4, cap=1)

    def along(t):
        """Punkt auf der Schlauchmitte, t von 0 (Heck steuerbord) über 0,5 (Bug) bis 1."""
        pts = spline([Vector(q) for q in path], 6)
        return pts[min(int(t * (len(pts) - 1)), len(pts) - 1)]

    mid = spline([Vector(q) for q in path], 6)
    out = []
    for i, q in enumerate(mid):                                                # Scheuerleiste außen
        if 6 <= i <= len(mid) - 7:
            d = (mid[min(i + 1, len(mid) - 1)] - mid[i - 1]).normalized()
            n = d.cross(Vector((0, 1, 0))).normalized()
            if n.dot(Vector((q.x, 0, q.z + 0.2))) < 0:
                n = -n
            out.append(q + n * (TUBE * 0.985) - Vector((0, 0.03, 0)))
    p.tube(out, 0.030, "boat_rubber", 8, 1.0)
    p.tube([q + Vector((0, 0.048, 0)) for q in out], 0.011, "boat_stripe", 6)
    for t in (0.13, 0.24, 0.355, 0.645, 0.76, 0.87):                           # Nähte und Ventile
        i = int(t * (len(mid) - 1))
        d = (mid[i + 1] - mid[i - 1]).normalized()
        q = Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
        with p.placed(Matrix.Translation(mid[i]) @ q) as r:
            r.turned([(-0.030, TUBE * 1.0), (-0.030, TUBE * 1.012), (0.030, TUBE * 1.012), (0.030, TUBE * 1.0)], "boat_rubber", (0, 0, 0), "z", 22)
    # Griffleine in Bögen, an Ösen
    for sx in (-1, 1):
        eyes = [Vector((sx * 0.80, 0.40, z)) for z in (1.35, 0.85, 0.35, -0.15, -0.62)] + [Vector((sx * 0.70, 0.45, -1.05))]
        for a, b in zip(eyes, eyes[1:]):
            m = a.lerp(b, 0.5) + Vector((sx * 0.105, -0.085, 0))
            p.tube(spline([a, a.lerp(m, 0.6), m, m.lerp(b, 0.4), b], 2), 0.009, "ind_rope", 6)
        for e in eyes:
            p.box(e, (0.035, 0.014, 0.055), "boat_rubber", 0.005, rot=(0, 0, -sx * 0.55), seg=1)
        p.cyl((sx * 0.60, 0.392, 1.05), 0.028, 0.016, "boat_stripe", seg=12, r=0.004)    # Ventil
        p.cyl((sx * 0.60, 0.402, 1.05), 0.014, 0.012, "ink", seg=10, r=0.0)
        for z in (0.12, -0.75):                                                # Tragegriffe
            p.tube(spline([(sx * 0.585, 0.375, z + 0.10), (sx * 0.56, 0.43, z + 0.05), (sx * 0.56, 0.43, z - 0.05), (sx * 0.585, 0.375, z - 0.10)], 3), 0.013, "boat_rubber", 7)
    # Flicken: einer als Pflaster, einer mit Herz
    with p.placed(Matrix.Translation(Vector((0.70, 0.215, 0.62))) @ Matrix.Rotation(0.9, 4, "Z")) as q:
        for k in range(5):
            a = -0.24 + 0.12 * k
            q.box((math.cos(a) * TUBE * 1.004, math.sin(a) * TUBE * 1.004, 0), (0.005, 0.030, 0.07), "home_skin", 0.0, rot=(0, 0, a), seg=1)
        for z in (-0.017, 0.017):
            q.box((TUBE * 1.018, 0, z), (0.002, 0.012, 0.006), "home_fur", 0.0, seg=1)
    # Spiegel aus Holz, Knie, Bank, Boden
    p.box((0, 0.17, 1.60), (1.02, 0.46, 0.05), "boat_teak", 0.012)
    p.box((0, 0.36, 1.585), (0.36, 0.16, 0.085), "boat_teak_dark", 0.012)
    for sx in (-1, 1):
        p.loft([[(sx * 0.40, 0.09, 1.575), (sx * 0.44, 0.09, 1.575), (sx * 0.44, 0.30, 1.575), (sx * 0.40, 0.30, 1.575)],
                [(sx * 0.40, 0.09, 1.30), (sx * 0.44, 0.09, 1.30), (sx * 0.44, 0.11, 1.30), (sx * 0.40, 0.11, 1.30)]], "boat_alu")
        p.cyl((sx * 0.28, 0.14, 1.632), 0.022, 0.02, "boat_brass", "z", seg=10, r=0.0)   # Lenzstopfen
    p.box((0, 0.335, 0.30), (1.06, 0.035, 0.24), "boat_teak", 0.010)
    p.box((0, 0.357, 0.30), (0.66, 0.030, 0.21), "boat_vinyl_b", 0.014)
    for sx in (-1, 1):
        p.box((sx * 0.50, 0.29, 0.30), (0.03, 0.10, 0.20), "boat_rubber", 0.006, seg=1)
    for k in range(-3, 4):                                                     # Rutschmatte
        p.box((k * 0.135, 0.098 + 0.012, 0.45), (0.10, 0.008, 1.75), "boat_deck", 0.003, seg=1)
    # Bugschürze, Ankerleine, Tank, Schöpfeimer, Paddel
    strip(p, [[(-0.44, 0.435, -1.02), (-0.2, 0.47, -1.02), (0.2, 0.47, -1.02), (0.44, 0.435, -1.02)], [(-0.36, 0.50, -1.35), (-0.15, 0.535, -1.35), (0.15, 0.535, -1.35), (0.36, 0.50, -1.35)],
              [(-0.17, 0.545, -1.62), (-0.08, 0.56, -1.66), (0.08, 0.56, -1.66), (0.17, 0.545, -1.62)]], "boat_rubber")
    p.torus((0, 0.415, -2.035), 0.030, 0.008, "boat_alu", "x", 12, 6)
    coil(p, (0.02, 0.10, -0.95), 0.12, 4)
    p.box((-0.25, 0.225, 1.22), (0.34, 0.22, 0.26), "sig_red", 0.045)          # Tank mit Deckel, Schlauch, Pumpball
    p.cyl((-0.16, 0.345, 1.22), 0.035, 0.03, "ink", seg=12)
    p.tube(spline([(-0.34, 0.34, 1.22), (-0.36, 0.40, 1.34), (-0.20, 0.42, 1.48), (-0.05, 0.50, 1.62)], 3), 0.010, "boat_rubber", 6)
    p.turned([(-0.05, 0.0), (-0.04, 0.012), (0.0, 0.024), (0.04, 0.012), (0.05, 0.0)], "boat_rubber", (-0.28, 0.405, 1.41), "x", 10)
    p.turned([(0.0, 0.0), (0.0, 0.065), (0.13, 0.085), (0.13, 0.078), (0.01, 0.058), (0.01, 0.0)], "gas_yellow", (0.28, 0.112, 0.72), "y", 14)
    p.tube(spline([(0.20, 0.235, 0.72), (0.21, 0.30, 0.70), (0.28, 0.33, 0.69), (0.35, 0.30, 0.70), (0.36, 0.235, 0.72)], 2), 0.005, "steel", 5)
    for sx, tilt in ((-1, 0.0), (1, 0.03)):                                    # Paddel an den Schläuchen
        a, b = Vector((sx * 0.47, 0.20, 0.92)), Vector((sx * 0.45, 0.22 + tilt, -0.52))
        p.rod(a, b, 0.016, "boat_alu", 8, 0.0)
        p.box(b + Vector((0, 0, -0.18)), (0.030, 0.15, 0.36), "boat_buoy", 0.012, seg=1)
        p.cyl(a, 0.022, 0.05, "ink", "z", seg=8)
    # Halter für Echolot an der Bank
    p.rod((0.0, 0.35, 0.40), (0.0, 0.46, 0.43), 0.012, "ink", 8, 0.0)
    p.box((0.0, 0.525, 0.45), (0.19, 0.135, 0.04), "ink", 0.014, rot=(-0.35, 0, 0))
    p.build(38)
    s = Model("Screen", origin=(0.0, 0.529, 0.4715), rot=(-0.35, 0, 0))
    s.box((0.0, 0.529, 0.4715), (0.160, 0.098, 0.003), "boat_screen", 0.0, rot=(-0.35, 0, 0), seg=1)
    s.build()
    outboard("", (0, 0.45, 1.66), 1.0, "boat_cowl", "boat_stripe", 0.78, True, 0.115)
    lamp = Model("Mast")                                                       # Rundumlicht auf dünnem Stab
    lamp.rod((-0.46, 0.38, 1.58), (-0.46, 1.02, 1.62), 0.010, "boat_alu", 8, 0.0)
    lamp_foot(lamp, (-0.46, 1.03, 1.62), 0.026)
    lamp_foot(lamp, (0.075, 0.600, -1.66), 0.022)
    lamp_foot(lamp, (-0.075, 0.600, -1.66), 0.022)
    lamp.build()
    nav_light("LampWhite", (-0.46, 1.03, 1.62), "boat_lamp", r=0.026)
    nav_light("LampStarboard", (0.075, 0.600, -1.66), "boat_starboard", r=0.022)
    nav_light("LampPort", (-0.075, 0.600, -1.66), "boat_port", r=0.022)
    rows = [(1.58, 0.52, 0, 0, 0, 0.30), (0.4, 0.53, 0, 0, 0, 0.30), (-0.5, 0.52, 0, 0, 0, 0.31), (-1.1, 0.42, 0, 0, 0, 0.35), (-1.5, 0.22, 0, 0, 0, 0.40), (-1.66, 0.02, 0, 0, 0, 0.42)]
    lid("Lid", rows, None, 0.0)
    f = Model("Far")
    limb(f, path, radii + radii[-2::-1], "boat_hull", 8, 1, cap=0)
    f.box((0, 0.06, 0.1), (1.1, 0.08, 3.0), "boat_grip", 0.0, seg=1)
    f.box((0, 0.335, 0.30), (1.06, 0.06, 0.24), "boat_teak", 0.0, seg=1)
    f.box((0, 0.17, 1.60), (1.02, 0.46, 0.05), "boat_teak", 0.0, seg=1)
    f.box((0, 0.72, 1.80), (0.27, 0.36, 0.38), "boat_cowl", 0.04, seg=1)
    f.box((0, 0.10, 1.82), (0.07, 0.95, 0.14), "boat_cowl", 0.0, seg=1)
    f.build(50)
    return stage


# --- Arbeitsboot ----------------------------------------------------------------------------------

def workboat():
    stage = lib.Stage("SWF_Workboat", "boats/workboat.glb", "Workboat")
    FLOOR = 0.30
    st = [(3.42, 1.16, 1.08, -0.30, -0.12, 0.78), (2.2, 1.22, 1.13, -0.42, -0.12, 0.78), (0.8, 1.25, 1.14, -0.44, -0.10, 0.80), (-0.6, 1.24, 1.08, -0.42, -0.04, 0.88),
          (-1.8, 1.10, 0.84, -0.32, 0.08, 1.02), (-2.8, 0.74, 0.46, -0.10, 0.30, 1.20), (-3.45, 0.32, 0.16, 0.28, 0.58, 1.33), (-3.72, 0.06, 0.03, 0.62, 0.86, 1.39)]
    p = Model("Hull")
    rows = hull(p, st, "boat_hull", "boat_stripe", "boat_anti", 0.13, 0.05, FLOOR, 0.07, "boat_liner", "boat_deck", "boat_rubber", 0.052, -1.55, 34)
    # Kielflosse, Hacke unter der Schraube, Schürze am Heck
    p.loft([[(-0.03, -0.30, 3.0), (0.03, -0.30, 3.0), (0.03, -0.62, 3.0), (-0.03, -0.62, 3.0)], [(-0.03, -0.34, 1.6), (0.03, -0.34, 1.6), (0.03, -0.60, 1.6), (-0.03, -0.60, 1.6)],
            [(-0.02, -0.36, -0.6), (0.02, -0.36, -0.6), (0.02, -0.46, -0.6), (-0.02, -0.46, -0.6)]], "boat_anti")
    p.box((0, -0.80, 3.02), (0.07, 0.05, 0.86), "boat_anti", 0.012, seg=1)
    p.box((0, -0.62, 2.62), (0.085, 0.36, 0.05), "boat_anti", 0.012, seg=1)
    p.rod((0, -0.44, 2.0), (0, -0.50, 2.66), 0.042, "steel", 10, 0.0)
    # Zweite Scheuerleiste, Gummi am Bug, Reifen
    for sx in (-1, 1):
        p.tube([(sx * (side_x(r, r[5] - 0.30) + 0.012), r[5] - 0.30, r[0]) for r in rows if r[0] > -3.2], 0.034, "boat_rubber", 7)
        for z in (2.45, 1.25, 0.05):
            r = min(rows, key=lambda q: abs(q[0] - z))
            tyre(p, (sx * (r[1] + 0.02), 0.44, z), 0.0 if sx > 0 else math.pi)
    limb(p, [(0, 1.42, -3.60), (0, 1.36, -3.80), (0, 1.02, -3.80), (0, 0.72, -3.70)], [0.10, 0.115, 0.10, 0.07], "boat_rubber", 10, 3)
    for k in range(3):
        p.torus((0, 1.28 - 0.13 * k, -3.79 + 0.015 * k), 0.112, 0.012, "ink", "y", 14, 5)
    # Vordeck: Luke, Ankerrolle, Poller, Klampen, Rippen im Belag
    p.box((0, 1.155, -2.25), (0.56, 0.05, 0.56), "boat_alu", 0.014)
    p.box((0, 1.185, -2.25), (0.46, 0.02, 0.46), "boat_glass", 0.006, seg=1)
    p.box((0, 1.19, -2.02), (0.10, 0.025, 0.03), "ink", 0.005, seg=1)
    p.box((0, 1.36, -3.42), (0.12, 0.05, 0.42), "boat_alu", 0.010, seg=1)
    p.cyl((0, 1.40, -3.62), 0.035, 0.10, "ink", "x", seg=12)
    anchor(p, (0, 1.42, -3.36), 0.85, 0.0, -0.12)
    p.cyl((0, 1.28, -2.90), 0.055, 0.22, "boat_alu", seg=14)                   # Bugpoller
    p.rod((-0.13, 1.345, -2.90), (0.13, 1.345, -2.90), 0.024, "boat_alu", 10, 0.004)
    coil(p, (0.30, 1.17, -2.80), 0.13, 4)
    for sx in (-1, 1):
        cleat(p, (sx * 1.14, 0.835, 2.95), 0.0, 1.5)
        cleat(p, (sx * 0.86, 1.10, -2.35), sx * 0.25, 1.5)
    # Ladefläche: Rippen, Zurrschienen, Speigatten, Kistenrahmen
    for k in range(9):
        p.box((0, FLOOR + 0.007, 0.98 + 0.27 * k), (1.90, 0.014, 0.10), "boat_grip", 0.004, seg=1)
    for sx in (-1, 1):
        p.box((sx * 1.06, FLOOR + 0.10, 2.05), (0.025, 0.05, 2.30), "steel", 0.006, seg=1)
        for k in range(6):
            p.torus((sx * 1.045, FLOOR + 0.10, 1.05 + 0.40 * k), 0.026, 0.006, "ink", "x", 10, 5)
        for z in (3.36, ):
            p.box((sx * 0.75, FLOOR + 0.05, z - 0.012), (0.20, 0.07, 0.02), "ink", 0.01, seg=1)
    # Sitzkisten für Mitfahrer hinter dem Steuerstand, innen an der Bordwand
    for sx in (-1, 1):
        p.box((sx * 0.93, FLOOR + 0.17, 0.38), (0.42, 0.34, 0.72), "boat_alu", 0.02)
        p.box((sx * 0.93, FLOOR + 0.365, 0.38), (0.44, 0.06, 0.74), "boat_vinyl_b", 0.022)
        p.box((sx * 0.717, FLOOR + 0.22, 0.38), (0.012, 0.03, 0.14), "ink", 0.004, seg=1)
        for z in (0.12, 0.64):
            p.box((sx * 0.718, FLOOR + 0.10, z), (0.010, 0.05, 0.05), "boat_brass", 0.004, seg=1)
    # Motorkasten hinter den Fahrersitzen, Auspuff
    p.box((0, FLOOR + 0.20, 0.30), (0.86, 0.40, 0.62), "boat_alu", 0.03)
    for k in range(5):
        p.box((-0.24 + 0.12 * k, FLOOR + 0.405, 0.42), (0.07, 0.012, 0.24), "ink", 0.004, seg=1)
    p.box((0, FLOOR + 0.408, 0.10), (0.26, 0.015, 0.10), "ind_yellow", 0.004, seg=1)
    p.cyl((0.72, 0.36, 3.45), 0.055, 0.14, "steel", "z", seg=14)
    p.cyl((0.72, 0.36, 3.52), 0.043, 0.01, "ink", "z", seg=14, r=0.0)
    # Schleppbock am Heck, Badeleiter, Rettungsring
    for sx in (-1, 1):
        p.rod((sx * 0.42, FLOOR, 3.05), (sx * 0.42, 1.02, 3.05), 0.032, "ind_yellow", 10, 0.0)
    p.rod((-0.56, 1.02, 3.05), (0.56, 1.02, 3.05), 0.036, "ind_yellow", 10, 0.006)
    p.cyl((0, 1.02, 3.05), 0.052, 0.10, "steel", "x", seg=14)
    for sx in (-0.98, -0.72):
        p.tube(spline([(sx, 0.80, 3.30), (sx, 0.86, 3.48), (sx, 0.70, 3.54), (sx, 0.10, 3.52), (sx, -0.25, 3.50)], 3), 0.017, "boat_alu", 8)
    for k in range(4):
        p.box((-0.85, 0.52 - 0.25 * k, 3.525), (0.27, 0.025, 0.07), "boat_alu", 0.006, seg=1)
    p.build(38)
    # Steuerstand mit Dach
    c = Model("Console")
    prof = [(-0.55, FLOOR), (-0.55, 1.18), (-0.62, 1.40), (-0.95, 1.52), (-1.38, 1.36), (-1.50, 1.05), (-1.50, FLOOR)]
    with c.placed(Matrix.Translation(Vector((-0.92, 0, 0))) @ Matrix.Rotation(math.pi / 2, 4, "Y") @ Matrix.Rotation(0, 4, "X")) as q:
        pass
    c.loft([[(x, y, z) for z, y in prof] for x in (-0.90, 0.90)], "boat_stripe")
    c.box((0, 1.03, -1.505), (1.66, 0.12, 0.02), "boat_hull", 0.006, seg=1)
    c.box((0, 1.525, -0.90), (1.84, 0.03, 0.50), "boat_teak", 0.012, rot=(-0.09, 0, 0))
    c.box((-0.47, 0.72, -0.545), (0.62, 0.70, 0.02), "boat_alu", 0.008, seg=1)    # Tür zur Vorpiek
    c.box((-0.23, 0.74, -0.53), (0.04, 0.12, 0.03), "ink", 0.008, seg=1)
    for k in range(3):
        c.box((-0.47, 0.50 + 0.05 * k, -0.532), (0.34, 0.018, 0.01), "ink", 0.003, seg=1)
    c.box((0.45, 1.29, -0.585), (0.84, 0.235, 0.022), "ink", 0.008, rot=(-0.30, 0, 0), seg=1)  # Instrumententafel
    for x, r in ((0.17, 0.075), (0.345, 0.075), (0.72, 0.048), (0.72, 0.048)):
        pass
    for x, y, r, n in ((0.155, 1.305, 0.072, 9), (0.320, 1.305, 0.072, 9), (0.775, 1.340, 0.042, 5), (0.775, 1.245, 0.042, 5)):
        dial(c, (x, y, -0.568 - (y - 1.29) * 0.31), r, ticks=n, tilt=0.30, red=2 if r > 0.05 else 1)
    for k in range(4):                                                         # Schalter mit Lämpchen
        c.box((0.60 + 0.055 * k, 1.205, -0.543), (0.028, 0.036, 0.018), "boat_needle" if k == 3 else "steel", 0.005, rot=(-0.30, 0, 0), seg=1)
    # Kompass auf dem Pult
    c.cyl((0.42, 1.565, -0.80), 0.075, 0.05, "ink", seg=18)
    # Scheibe mit Rahmen, Wischer
    glass = [(-0.86, 1.52, -1.02), (0.86, 1.52, -1.02), (0.80, 2.10, -0.80), (-0.80, 2.10, -0.80)]
    c.tube([glass[k % 4] for k in range(5)], 0.022, "boat_alu", 8)
    c.rod((0, 1.52, -1.02), (0, 2.10, -0.80), 0.018, "boat_alu", 8, 0.0)
    for sx in (-1, 1):
        c.tube([(sx * 0.86, 1.52, -1.02), (sx * 0.90, 1.50, -0.62), (sx * 0.84, 1.88, -0.60), (sx * 0.80, 2.10, -0.80)], 0.018, "boat_alu", 8)
        c.rod((sx * 0.92, FLOOR, 0.02), (sx * 0.86, 2.36, 0.10), 0.026, "boat_alu", 10, 0.0)   # Dachstützen
        c.rod((sx * 0.86, 1.60, -0.95), (sx * 0.84, 2.36, -0.98), 0.026, "boat_alu", 10, 0.0)
        c.rod((sx * 0.92, 0.95, 0.045), (sx * 0.92, 1.24, -0.58), 0.018, "boat_alu", 8, 0.0)
    c.rod((-0.42, 1.55, -0.985), (-0.20, 1.95, -0.835), 0.008, "ink", 6, 0.0)
    # Fahrer- und Beifahrersitz auf Säulen
    for sx in (-1, 1):
        x = 0.42 * sx
        c.cyl((x, 0.62, -0.28), 0.045, 0.62, "steel", seg=14)
        c.cyl((x, FLOOR + 0.02, -0.28), 0.12, 0.035, "steel", seg=18)
        c.box((x, 0.895, -0.27), (0.50, 0.10, 0.46), "boat_vinyl", 0.04)
        c.box((x, 1.13, -0.035), (0.48, 0.40, 0.09), "boat_vinyl", 0.04, rot=(-0.14, 0, 0))
        c.box((x, 0.905, -0.27), (0.505, 0.022, 0.465), "boat_vinyl_b", 0.008, seg=1)
        c.box((x, 1.13, 0.008), (0.30, 0.10, 0.02), "boat_vinyl_b", 0.008, rot=(-0.14, 0, 0), seg=1)
    # Dach: Platte mit Rand, Solarzellen, Mast mit Horn
    c.box((0, 2.42, -0.46), (2.02, 0.075, 1.72), "boat_stripe", 0.034)
    c.box((0, 2.375, -0.46), (1.90, 0.03, 1.60), "boat_liner", 0.010, seg=1)
    c.box((0, 2.418, -1.318), (1.60, 0.05, 0.02), "boat_hull", 0.006, seg=1)
    c.box((-0.42, 2.468, -0.30), (0.80, 0.022, 1.10), "solar", 0.008, seg=1)
    for k in range(4):
        c.box((-0.42, 2.4805, -0.30 - 0.44 + 0.293 * k), (0.78, 0.002, 0.010), "steel", 0.0, seg=1)
    c.box((-0.42, 2.4805, -0.30), (0.010, 0.0024, 1.06), "steel", 0.0, seg=1)
    c.cyl((0.62, 2.62, 0.05), 0.032, 0.36, "boat_alu", seg=12)
    c.turned([(-0.10, 0.0), (-0.165, 0.045), (-0.17, 0.055), (-0.15, 0.040), (-0.02, 0.018), (0.06, 0.018), (0.07, 0.0)], "boat_brass", (0.15, 2.52, -1.10), "z", 14)   # Horn
    c.turned([(-0.08, 0.0), (-0.125, 0.036), (-0.13, 0.045), (-0.11, 0.032), (-0.02, 0.015), (0.06, 0.015), (0.07, 0.0)], "boat_brass", (0.27, 2.51, -1.08), "z", 14)
    c.rod((-0.85, 2.46, 0.28), (-1.05, 3.55, 0.36), 0.007, "ink", 6, 0.0)        # Antennen
    c.rod((-0.72, 2.46, 0.30), (-0.72, 3.0, 0.32), 0.010, "boat_stripe", 6, 0.0)
    lifebuoy(c, (0.98, 1.92, 0.095), "x", 0.27)
    # Kaffeebecher im Halter, Funkgerät unterm Dach
    c.cyl((-0.70, 1.60, -0.72), 0.042, 0.10, "boat_needle", seg=14)
    c.cyl((-0.70, 1.652, -0.72), 0.034, 0.004, "gar_coffee", seg=12, r=0.0)
    ring_arc(c, (-0.745, 1.60, -0.72), 0.028, 0.008, "boat_needle", 1.2, 5.1, "z", 6, 6)
    c.box((0.42, 2.30, -0.78), (0.26, 0.08, 0.18), "ink", 0.014, seg=1)
    c.box((0.42, 2.30, -0.688), (0.12, 0.034, 0.006), "ind_lcd", 0.002, seg=1)
    c.tube(bow((0.52, 2.27, -0.70), (0.66, 2.05, -0.72), 0.12, 8), 0.007, "ink", 5)
    c.box((0.66, 2.03, -0.72), (0.05, 0.085, 0.035), "ink", 0.012, seg=1)
    lamp_foot(c, (0.62, 2.81, 0.05), 0.034)
    for sx in (-1, 1):
        c.box((sx * 1.00, 2.405, -1.02), (0.05, 0.10, 0.16), "ink", 0.012, seg=1)
    c.build(38)
    g = Model("Glass")
    with g.placed(Matrix.Identity(4)) as q:
        for a, b in ((-0.84, -0.02), (0.02, 0.84)):
            face(q, [(a, 1.53, -1.018), (b, 1.53, -1.018), (b * 0.945, 2.09, -0.804), (a * 0.945, 2.09, -0.804)], "boat_glass", (0, 0.3, 1))
        for sx in (-1, 1):
            face(q, [(sx * 0.862, 1.53, -1.0), (sx * 0.895, 1.515, -0.63), (sx * 0.842, 1.87, -0.61), (sx * 0.803, 2.07, -0.80)], "boat_glass", (-sx, 0, 0))
    g.build()
    m = Model("Screen", origin=(0.545, 1.298, -0.5595), rot=(-0.30, 0, 0))
    m.box((0.545, 1.298, -0.5595), (0.235, 0.155, 0.004), "boat_screen", 0.0, rot=(-0.30, 0, 0), seg=1)
    m.build()
    needle("NeedleRpm", (0.155, 1.305, -0.5725), 0.072, 0.30)
    needle("NeedleSpeed", (0.320, 1.305, -0.5725), 0.072, 0.30)
    needle("NeedleFuel", (0.775, 1.340, -0.5835), 0.042, 0.30)
    needle("NeedleRudder", (0.775, 1.245, -0.554), 0.042, 0.30)
    ball = Model("Compass", origin=(0.42, 1.60, -0.80))
    ball.turned([(-0.012, 0.0), (-0.012, 0.062), (0.0, 0.066), (0.022, 0.056), (0.045, 0.030), (0.052, 0.0)], "boat_dial", (0.42, 1.60, -0.80), "y", 18)
    for k in range(8):
        a = math.tau * k / 8
        ball.box((0.42 + math.sin(a) * 0.063, 1.606, -0.80 - math.cos(a) * 0.063), (0.008, 0.012, 0.006), "boat_needle" if k == 0 else "ink", 0.0, rot=(0, -a, 0), seg=1)
    ball.build(40)
    # Steuerrad: Achse zeigt zum Fahrer (+z), leicht nach oben
    at = (0.42, 1.20, -0.455)
    w = Model("Wheel", origin=at, rot=(-0.42, 0, 0))
    with w.placed(Matrix.Translation(Vector(at)) @ Matrix.Rotation(-0.42, 4, "X")) as q:
        q.torus((0, 0, 0), 0.175, 0.016, "boat_teak", "z", 28, 8)
        for k in range(3):
            a = math.tau * k / 3 + math.pi / 2
            q.rod((0, 0, 0), (math.cos(a) * 0.17, math.sin(a) * 0.17, 0), 0.011, "steel", 8, 0.0)
        q.cyl((0, 0, 0.004), 0.040, 0.03, "ink", "z", seg=16)
        q.cyl((0, 0, 0.022), 0.026, 0.006, "boat_hull", "z", seg=14, r=0.0)
        q.cyl((0.118, 0.118, 0.034), 0.019, 0.05, "boat_teak_dark", "z", seg=10)       # Kurbelknauf
    w.build(40)
    col = Model("Column")
    col.rod((0.42, 1.235, -0.60), at, 0.024, "ink", 10, 0.0)
    col.box((0.865, 1.27, -0.60), (0.055, 0.10, 0.12), "ink", 0.014, seg=1)
    col.build()
    at = (0.865, 1.31, -0.60)
    h = Model("Lever", origin=at)
    h.rod(at, (0.865, 1.46, -0.60), 0.010, "steel", 8, 0.0)
    h.turned([(-0.03, 0.0), (-0.025, 0.020), (0.0, 0.028), (0.025, 0.020), (0.03, 0.0)], "boat_needle", (0.865, 1.475, -0.60), "x", 12)
    h.build(40)
    at = (0.62, 2.86 + 0.09, 0.05)
    c2 = Model("RadarFoot")
    c2.cyl((0.30, 2.50, 0.10), 0.07, 0.10, "boat_stripe", seg=16)
    c2.build()
    r = Model("Radar", origin=(0.30, 2.57, 0.10))
    r.box((0.30, 2.60, 0.10), (0.62, 0.085, 0.10), "boat_stripe", 0.030)
    r.box((0.30, 2.60, 0.048), (0.44, 0.03, 0.006), "boat_hull", 0.0, seg=1)
    r.build()
    s = Model("Searchlight", origin=(0.0, 2.52, -1.18))
    s.box((0, 2.485, -1.18), (0.05, 0.06, 0.05), "ink", 0.010, seg=1)
    s.turned([(-0.075, 0.0), (-0.07, 0.066), (0.03, 0.058), (0.07, 0.025), (0.075, 0.0)], "boat_stripe", (0, 2.565, -1.18), "z", 16)
    s.build(40)
    b = Model("SearchBulb")
    b.cyl((0, 2.565, -1.2575), 0.056, 0.006, "boat_lamp", "z", seg=16, r=0.0)
    b.build()
    nav_light("LampWhite", (0.62, 2.81, 0.05), "boat_lamp", r=0.034)
    nav_light("LampStarboard", (1.03, 2.375, -1.03), "boat_starboard", r=0.026)
    nav_light("LampPort", (-1.03, 2.375, -1.03), "boat_port", r=0.026)
    propeller("Prop", 0.235, 4, "boat_brass", origin=(0, -0.50, 2.80))
    at = (0, -0.30, 3.12)
    k = Model("Rudder", origin=at)
    k.rod((0, -0.20, 3.12), (0, -0.78, 3.12), 0.026, "steel", 10, 0.0)
    k.loft([[(-0.018, y, 3.05), (0.018, y, 3.05), (0.022, y, 3.14), (0.004, y, 3.40), (-0.004, y, 3.40), (-0.022, y, 3.14)] for y in (-0.26, -0.75)], "boat_anti")
    k.build(40)
    lid("Lid", rows, None, 0.06, 3.36, -1.55)
    f = Model("Far")
    far = curve(st, 9)
    hull(f, st, "boat_hull", "boat_stripe", "boat_anti", 0.13, 0.05, FLOOR, 0.07, "boat_liner", "boat_deck", None, 0.05, -1.55, 9)
    f.loft([[(x, y, z) for z, y in prof] for x in (-0.90, 0.90)], "boat_stripe")
    f.box((0, 2.42, -0.46), (2.02, 0.08, 1.72), "boat_stripe", 0.0, seg=1)
    f.box((0, FLOOR + 0.20, 0.30), (0.86, 0.40, 0.62), "boat_alu", 0.0, seg=1)
    for sx in (-1, 1):
        f.box((sx * 0.89, 1.4, 0.05), (0.05, 2.0, 0.05), "boat_alu", 0.0, seg=1)
        f.box((sx * 0.85, 2.0, -0.95), (0.05, 0.8, 0.05), "boat_alu", 0.0, seg=1)
        f.box((sx * 0.42, 1.0, -0.15), (0.48, 0.5, 0.3), "boat_vinyl", 0.0, seg=1)
    f.box((0, 1.02, 3.05), (1.12, 0.07, 0.07), "ind_yellow", 0.0, seg=1)
    f.box((0.30, 2.60, 0.10), (0.62, 0.09, 0.10), "boat_stripe", 0.0, seg=1)
    f.build(45)
    return stage


# --- Tretboot -------------------------------------------------------------------------------------

def pedalo():
    stage = lib.Stage("SWF_Pedalo", "boats/pedalo.glb", "Pedalo")
    p = Model("Hull")
    for sx in (-1, 1):                                                         # zwei Schwimmer
        limb(p, [(sx * 0.62, 0.10, 1.72), (sx * 0.62, 0.03, 1.45), (sx * 0.62, -0.01, 0.6), (sx * 0.62, -0.01, -0.6), (sx * 0.60, 0.05, -1.35), (sx * 0.54, 0.20, -1.78)],
             [(0.10, 0.10), (0.21, 0.19), (0.235, 0.215), (0.235, 0.215), (0.20, 0.20), (0.06, 0.07)], "boat_hull", 18, 3)
        p.tube(spline([(sx * 0.845, 0.06, 1.35), (sx * 0.862, 0.045, 0.5), (sx * 0.862, 0.045, -0.6), (sx * 0.80, 0.09, -1.35)], 4), 0.020, "boat_stripe", 7)
    # Deck mit Mulden
    p.box((0, 0.225, 0.10), (1.72, 0.07, 3.02), "boat_unicorn", 0.032)
    p.box((0, 0.262, 0.10), (1.60, 0.010, 2.86), "boat_mane_a", 0.004, seg=1)
    for k in range(5):
        p.box((0, 0.2685, -0.95 + 0.14 * k), (1.30, 0.006, 0.05), "boat_unicorn", 0.002, seg=1)
    # Sitze: vorn mit Lehne, hinten Bank „Investors“
    for sx in (-1, 1):
        x = sx * 0.42
        for z, h, back in ((0.02, 0.42, 0.34), (1.07, 0.46, 0.34)):
            p.box((x, 0.345, z), (0.50, 0.16, 0.42), "boat_unicorn", 0.05)
            p.box((x, h, z - 0.01), (0.50, 0.05, 0.44), "boat_vinyl" if z < 0.5 else "boat_mane_b", 0.022)
            p.box((x, h + 0.24, z + 0.245), (0.48, 0.46, 0.09), "boat_unicorn", 0.042, rot=(-0.20, 0, 0))
            p.box((x, h + 0.24, z + 0.195), (0.36, 0.30, 0.03), "boat_vinyl" if z < 0.5 else "boat_mane_b", 0.012, rot=(-0.20, 0, 0))
    # Radkasten in der Mitte mit Getränkehaltern
    limb(p, [(0, 0.30, 1.02), (0, 0.40, 0.72), (0, 0.46, 0.50), (0, 0.38, 0.22), (0, 0.28, 0.0)], [(0.13, 0.05), (0.14, 0.13), (0.14, 0.17), (0.14, 0.11), (0.12, 0.04)], "boat_unicorn", 14, 3)
    for z in (0.30, 0.70):
        p.torus((0, 0.50 if z < 0.5 else 0.545, z), 0.048, 0.012, "boat_mane_c", "y", 16, 6)
    p.cyl((0, 0.545, 0.70), 0.034, 0.13, "gas_yellow", seg=12)                  # Eistee
    p.rod((0.01, 0.60, 0.70), (0.035, 0.70, 0.69), 0.005, "sig_red", 5, 0.0)
    # Einhorn: Hals, Kopf, Ohren, Horn, Mähne, Augen, Nüstern
    limb(p, [(0, 0.20, -1.08), (0, 0.50, -1.30), (0, 0.92, -1.46), (0, 1.26, -1.50)], [(0.27, 0.22), (0.23, 0.21), (0.185, 0.18), (0.175, 0.17)], "boat_unicorn", 18, 4)
    limb(p, [(0, 1.42, -1.36), (0, 1.42, -1.52), (0, 1.33, -1.76), (0, 1.22, -1.96), (0, 1.17, -2.04)], [(0.13, 0.12), (0.185, 0.18), (0.155, 0.145), (0.125, 0.11), (0.07, 0.06)], "boat_unicorn", 18, 4)
    limb(p, [(0, 1.245, -1.90), (0, 1.20, -2.00), (0, 1.165, -2.055)], [(0.120, 0.095), (0.118, 0.098), (0.06, 0.05)], "blush", 14, 3)
    for sx in (-1, 1):
        limb(p, [(sx * 0.10, 1.54, -1.42), (sx * 0.145, 1.66, -1.41), (sx * 0.155, 1.76, -1.43)], [0.05, 0.042, 0.010], "boat_unicorn", 10, 3)
        limb(p, [(sx * 0.115, 1.57, -1.455), (sx * 0.145, 1.65, -1.445), (sx * 0.152, 1.71, -1.455)], [0.026, 0.022, 0.006], "blush", 8, 2)
        tech_ball(p, (sx * 0.150, 1.43, -1.64), 0.048, "eye", (0.55, 1, 1))
        tech_ball(p, (sx * 0.168, 1.43, -1.655), 0.032, "pupil", (0.55, 1, 1))
        tech_ball(p, (sx * 0.182, 1.447, -1.668), 0.011, "shine", (0.6, 1, 1))
        for k in range(3):                                                     # Wimpern
            p.rod((sx * 0.158, 1.475, -1.62 - 0.022 * k), (sx * 0.190, 1.512, -1.605 - 0.032 * k), 0.005, "ink", 5, 0.0)
        tech_ball(p, (sx * 0.045, 1.215, -2.058), 0.013, "mouth", (1, 1, 0.5))
        tech_ball(p, (sx * 0.150, 1.345, -1.72), 0.036, "boat_mane_a", (0.35, 0.8, 1.2))
    p.tube(spline([(-0.075, 1.125, -1.985), (-0.03, 1.105, -2.030), (0.03, 1.105, -2.030), (0.075, 1.125, -1.985)], 3), 0.006, "mouth", 5)
    horn = [(0, 1.56, -1.60), (0, 1.78, -1.69), (0, 2.00, -1.78)]
    limb(p, horn, [0.050, 0.030, 0.005], "boat_horn", 12, 4)
    pts = []
    for k in range(40):
        t = k / 39.0
        c = Vector(horn[0]).lerp(Vector(horn[2]), t)
        r = 0.050 * (1 - t) + 0.004
        a = t * math.tau * 4.5
        pts.append(c + Vector((math.cos(a) * r, math.sin(a) * r * 0.38, math.sin(a) * r * 0.92)))
    p.tube(pts, 0.0085, "boat_dial", 5)
    colors = ["boat_mane_a", "boat_mane_b", "boat_mane_c", "gas_yellow"]
    for k in range(9):                                                         # Mähne: Locken vom Schopf den Nacken hinunter
        t = k / 8.0
        base = Vector((0, 1.60 - 1.02 * t, -1.44 + 0.30 * math.sin(t * 2.0) * 0.6 + 0.02))
        s = -1 if k % 2 else 1
        limb(p, [base + Vector((s * 0.02, 0.02, 0.10)), base + Vector((s * 0.12, -0.02, 0.17)), base + Vector((s * 0.17, -0.13, 0.15)), base + Vector((s * 0.13, -0.21, 0.19))],
             [0.062, 0.070, 0.050, 0.014], colors[k % 4], 10, 3)
    limb(p, [(0.02, 1.60, -1.50), (0.07, 1.63, -1.62), (0.09, 1.55, -1.70), (0.06, 1.48, -1.735)], [0.055, 0.055, 0.040, 0.010], "boat_mane_b", 10, 3)
    for k in range(4):                                                         # Schweif
        s = (k - 1.5) * 0.09
        limb(p, [(s * 0.4, 0.40, 1.56), (s, 0.66, 1.74), (s * 1.5, 0.62, 1.96), (s * 1.9, 0.38, 2.05), (s * 1.6, 0.26, 2.12)], [0.05, 0.065, 0.06, 0.045, 0.012], colors[k], 10, 3)
    # Haltebügel vorn, Klampen, Rettungsring
    rail(p, [(-0.66, 0.25, -1.00), (-0.66, 0.60, -1.06), (-0.40, 0.66, -1.10), (0.40, 0.66, -1.10), (0.66, 0.60, -1.06), (0.66, 0.25, -1.00)], 0.017)
    for sx in (-1, 1):
        cleat(p, (sx * 0.76, 0.268, -1.22), 0.0, 1.1)
        cleat(p, (sx * 0.76, 0.268, 1.42), 0.0, 1.1)
    p.build(42)
    for i, sx in enumerate((-1, 1)):                                           # Kurbeln mit Pedalen vor den Sitzen
        at = (sx * 0.42, 0.46, -0.66)
        c = Model("Crank%d" % i, origin=at)
        c.cyl(at, 0.022, 0.34, "steel", "x", seg=10)
        for s in (-1, 1):
            c.box((at[0] + s * 0.085, at[1] + s * 0.065, at[2]), (0.018, 0.15, 0.028), "steel", 0.005, seg=1)
            c.box((at[0] + s * 0.145, at[1] + s * 0.130, at[2]), (0.10, 0.030, 0.085), "boat_mane_c", 0.010, seg=1)
        c.cyl(at, 0.075, 0.02, "boat_mane_b", "x", seg=20)
        c.build()
    stand = Model("Stands")
    for sx in (-1, 1):
        stand.rod((sx * 0.42, 0.25, -0.66), (sx * 0.42, 0.46, -0.66), 0.026, "boat_unicorn", 10, 0.0)
    stand.rod((-0.42, 0.40, -0.66), (0.42, 0.40, -0.66), 0.012, "steel", 8, 0.0)
    stand.build()
    at = (0, 0.02, 0.52)
    w = Model("Paddle", origin=at)                                             # Schaufelrad unter dem Kasten
    w.cyl(at, 0.035, 0.26, "steel", "x", seg=12)
    for k in range(8):
        a = math.tau * k / 8
        w.box((0, at[1] + math.cos(a) * 0.20, at[2] + math.sin(a) * 0.20), (0.23, 0.16, 0.016), "boat_mane_c", 0.005, rot=(a, 0, 0), seg=1)
    for sx in (-1, 1):
        w.torus((sx * 0.09, at[1], at[2]), 0.19, 0.012, "boat_unicorn", "x", 20, 6)
    w.build()
    at = (0, 0.30, -0.18)
    t = Model("Tiller", origin=at)                                             # Lenkhebel in der Mitte
    t.rod(at, (0, 0.70, -0.24), 0.016, "steel", 8, 0.0)
    tech_ball(t, (0, 0.73, -0.245), 0.044, "boat_horn", (1, 1, 1))
    t.box((0, 0.285, -0.18), (0.12, 0.03, 0.12), "ink", 0.01, seg=1)
    t.build(40)
    at = (0, 0.10, 1.62)
    r = Model("Rudder", origin=at)
    r.rod((0, 0.24, 1.62), (0, -0.28, 1.62), 0.016, "steel", 8, 0.0)
    r.loft([[(-0.012, y, 1.56), (0.012, y, 1.56), (0.012, y, 1.70), (0.003, y, 1.86), (-0.003, y, 1.86), (-0.012, y, 1.70)] for y in (-0.02, -0.30)], "boat_mane_b")
    r.build(40)
    lamp = Model("Mast")
    lamp.rod((0.72, 0.26, 1.50), (0.72, 1.05, 1.52), 0.010, "boat_alu", 8, 0.0)
    lamp_foot(lamp, (0.72, 1.06, 1.52), 0.026)
    lamp.build()
    nav_light("LampWhite", (0.72, 1.06, 1.52), "boat_lamp", r=0.026)
    f = Model("Far")
    for sx in (-1, 1):
        f.box((sx * 0.62, 0.0, -0.05), (0.46, 0.42, 3.2), "boat_hull", 0.10, seg=1)
        for z, m in ((0.05, "boat_vinyl"), (1.10, "boat_mane_b")):
            f.box((sx * 0.42, 0.40, z), (0.50, 0.14, 0.44), m, 0.0, seg=1)
            f.box((sx * 0.42, 0.66, z + 0.24), (0.48, 0.44, 0.08), "boat_unicorn", 0.0, seg=1)
    f.box((0, 0.23, 0.10), (1.72, 0.08, 3.02), "boat_unicorn", 0.0, seg=1)
    limb(f, [(0, 0.20, -1.08), (0, 0.92, -1.46), (0, 1.42, -1.50), (0, 1.22, -1.96)], [0.24, 0.185, 0.18, 0.09], "boat_unicorn", 8, 2)
    limb(f, horn, [0.05, 0.03, 0.005], "boat_horn", 5, 1)
    limb(f, [(0, 1.62, -1.40), (0.05, 1.2, -1.22), (0, 0.7, -1.02)], [0.09, 0.12, 0.06], "boat_mane_a", 6, 2)
    limb(f, [(0, 0.40, 1.56), (0, 0.66, 1.74), (0, 0.38, 2.05)], [0.06, 0.10, 0.04], "boat_mane_b", 6, 2)
    f.build(50)
    return stage


def tech_ball(p, at, r, mat, squash=(1, 1, 1)):
    p.merge(lib.ball(r), mat, Matrix.Translation(Vector(at)) @ Matrix.Diagonal(Vector((*squash, 1.0))))


CLOSE = {
    "dinghy": {"motor": ["Mount", "Motor", "Prop"], "innen": ["Hull", "Screen", "Mast", "Motor", "Mount"]},
    "workboat": {"stand": ["Console", "Wheel", "Screen", "NeedleRpm", "NeedleSpeed", "NeedleFuel", "NeedleRudder", "Compass", "Column", "Lever"], "antrieb": ["Prop", "Rudder"]},
    "pedalo": {"kurbel": ["Crank0", "Crank1", "Paddle", "Tiller", "Stands"]},
}
for make in (dinghy, workboat, pedalo):
    if ONLY and make.__name__ != ONLY:
        continue
    stage = make()
    result = stage.finish()
    print("BOAT", make.__name__, {k: v for k, v in result.items() if k in ("parts", "total", "size")}, {k: v for k, v in result["tris"].items() if v > 1500})
    if FOLDER:
        name = make.__name__
        lib.PARTS["Far"].object.hide_render = True
        if "Lid" in lib.PARTS:
            lib.PARTS["Lid"].object.hide_render = True
        stage.preview(FOLDER, [("vorn", (-0.75, 0.38, -0.8), 0.0), ("hinten", (0.7, 0.55, 0.9), 0.0), ("seite", (1.0, 0.05, 0.0), 0.0), ("oben", (0.02, 1.0, 0.15), 0.0)])
        lib.tint_material()
        lib.closeups(stage, FOLDER, {"fern": ["Far"]}, (-0.75, 0.38, -0.8))
        lib.closeups(stage, FOLDER, CLOSE[name], (-0.5, 0.55, 0.9))
