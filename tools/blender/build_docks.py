"""Stege und Marina: Schwimmpontons, Fingerstege, Gangway, Dalben, Holzsteg, Hafenbüro, Zapfsäule, Stromsäule,
Lampen, Leiter, Rettungsring, Schilder, Fundkiste und Kleinkram. Ergebnis: assets/models/boats/docks.glb.

Ursprung der Stegteile ist die Oberkante des Belags (0,46 m über dem Wasser), Ponton und Finger laufen entlang z.
Was wo steht, sagt world/boats/harbor_plan.gd.

    blender -b --factory-startup -P tools/blender/build_docks.py -- --preview <ordner>
"""

import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from boat_parts import *  # noqa: E402,F403
from boat_parts import Model, bow, circle, lib, limb, move, rect, spline, tech  # noqa: E402

stage = lib.Stage("SWF_Docks", "boats/docks.glb", "Docks")
rng = random.Random(11)
DECK = 0.46                      # Belag über dem Wasser


def planks(p, w, z0, z1, y=0.0, step=0.205, mats=("boat_teak", "boat_teak_dark"), thick=0.045, over=0.0):
    """Quer liegende Bohlen mit Fugen, jede ein wenig anders."""
    n = round((z1 - z0) / step)
    s = (z1 - z0) / n
    for k in range(n):
        j = rng.uniform(-0.012, 0.012)
        mat = mats[1] if rng.random() < 0.16 else mats[0]
        p.box((j, y - thick * 0.5 + rng.uniform(-0.003, 0.003), z0 + s * (k + 0.5)), (w + over + rng.uniform(-0.02, 0.02), thick, s - 0.016), mat, 0.006, seg=1)


def ponton(name, w, length):
    p = Model(name)
    planks(p, w, -length / 2, length / 2)
    n = max(1, round(length / 2.0))
    for k in range(n):                                                         # Schwimmkörper
        z = -length / 2 + length * (k + 0.5) / n
        p.box((0, -0.46, z), (w - 0.16, 0.62, length / n - 0.18), "boat_float", 0.06, seg=1)
        for sx in (-1, 1):
            p.box((sx * (w / 2 - 0.075), -0.46, z), (0.016, 0.10, length / n - 0.5), "boat_rubber", 0.004, seg=1)
    for sx in (-1, 1):
        p.box((sx * (w / 2 - 0.03), -0.105, 0), (0.07, 0.12, length - 0.02), "boat_alu", 0.010, seg=1)
        p.box((sx * (w / 2 + 0.022), -0.09, 0), (0.05, 0.075, length - 0.10), "boat_rubber", 0.018, seg=1)
        for z in (-length / 2 + 0.7, length / 2 - 0.7):
            cleat(p, (sx * (w / 2 - 0.13), 0.004, z), 0.0, 1.35)
    p.build(38)


ponton("Ponton", 2.4, 6.0)
ponton("Finger", 1.0, 7.0)


def gangway():
    """Brücke vom Kai: Ursprung oben am Kai, läuft nach −z, waagerecht gebaut (das Spiel kippt sie)."""
    p = Model("Gangway")
    L = 9.6
    p.box((0, -0.035, -L / 2), (1.36, 0.05, L), "boat_grip", 0.006, seg=1)
    for k in range(24):
        p.box((0, -0.006, -0.25 - 0.395 * k), (1.20, 0.016, 0.045), "boat_alu", 0.004, seg=1)
    for sx in (-1, 1):
        x = sx * 0.70
        p.box((x, -0.07, -L / 2), (0.06, 0.16, L), "boat_alu", 0.012, seg=1)
        p.rod((x, 0.98, -0.05), (x, 0.98, -L + 0.05), 0.026, "boat_alu", 10, 0.006)
        p.rod((x, 0.52, -0.05), (x, 0.52, -L + 0.05), 0.014, "boat_alu", 8, 0.0)
        for k in range(9):
            z = -0.05 - (L - 0.1) * k / 8
            p.rod((x, -0.02, z), (x, 0.98, z), 0.019, "boat_alu", 8, 0.0)
            if k < 8:
                p.rod((x, 0.03, z), (x, 0.50, z - (L - 0.1) / 8), 0.010, "boat_alu", 6, 0.0)
    for sx in (-1, 1):
        p.cyl((sx * 0.55, -0.09, -L + 0.10), 0.075, 0.10, "boat_rubber", "x", seg=14)
    p.box((0, 0.0, 0.18), (1.40, 0.02, 0.55), "steel", 0.004, rot=(0.03, 0, 0), seg=1)
    p.build(38)


def piles():
    p = Model("PileSteel")                                                      # Dalben, an dem die Pontons gleiten
    p.cyl((0, -1.6, 0), 0.15, 6.6, "steel", seg=16)
    p.cyl((0, -DECK + 0.10, 0), 0.153, 0.34, "boat_algae", seg=16, r=0.0)
    p.turned([(1.70, 0.0), (1.70, 0.165), (1.76, 0.165), (1.98, 0.015), (1.985, 0.0)], "boat_stripe", (0, 0, 0), "y", 16)
    p.cyl((0, 1.35, 0), 0.156, 0.10, "boat_hull", seg=16, r=0.0)
    p.torus((0, 0.02, 0), 0.20, 0.028, "boat_rubber", "y", 18, 7)
    p.box((0.22, 0.02, 0), (0.12, 0.06, 0.24), "boat_alu", 0.01, seg=1)
    p.build(40)
    p = Model("PileWood")
    p.cyl((0, -1.6, 0), 0.13, 5.0, "boat_teak_dark", seg=12, r2=0.115)
    p.cyl((0, -DECK + 0.08, 0), 0.139, 0.40, "boat_algae", seg=12, r=0.0)
    p.turned([(0.88, 0.0), (0.88, 0.135), (0.93, 0.13), (1.02, 0.0)], "boat_stripe", (0, 0, 0), "y", 12)
    for k in range(4):
        p.torus((0, 0.42 + 0.028 * k, 0), 0.130, 0.014, "ind_rope", "y", 16, 6)
    p.build(40)


def wood_pier():
    p = Model("Pier")                                                           # Holzsteg auf Pfählen, 3 m je Stück
    planks(p, 2.2, -1.5, 1.5, 0.0, 0.19, over=0.10)
    for sx in (-0.85, 0.0, 0.85):
        p.box((sx, -0.13, 0), (0.12, 0.17, 3.0), "boat_teak_dark", 0.010, seg=1)
    p.box((0, -0.28, 0), (2.3, 0.15, 0.16), "boat_teak_dark", 0.012, seg=1)
    for sx in (-1, 1):
        p.cyl((sx * 1.0, -2.2, 0), 0.105, 4.1, "boat_teak_dark", seg=10)
        p.cyl((sx * 1.0, -DECK + 0.06, 0), 0.112, 0.34, "boat_algae", seg=10, r=0.0)
        p.rod((sx * 1.0, -0.30, 0), (-sx * 0.95, -1.5, 0.02 * sx), 0.045, "boat_teak_dark", 7, 0.0)
    p.build(38)
    p = Model("Ramp")                                                           # Rampe vom Ufer: Ursprung oben, läuft nach −z
    planks(p, 1.7, -8.4, 0.0, 0.0, 0.21, over=0.06)
    for sx in (-1, 1):
        p.box((sx * 0.72, -0.14, -4.2), (0.12, 0.18, 8.4), "boat_teak_dark", 0.010, seg=1)
        for k in range(5):
            z = -0.15 - 8.1 * k / 4
            p.box((sx * 0.88, 0.42, z), (0.09, 1.10, 0.09), "boat_teak_dark", 0.012, seg=1)
        p.tube(spline([(sx * 0.88, 0.90, -0.15 - 8.1 * k / 8 + 0.0) if k % 2 == 0 else (sx * 0.88, 0.80, -0.15 - 8.1 * k / 8) for k in range(9)], 4), 0.020, "ind_rope", 7)
    p.build(38)


def lamps():
    p = Model("DockLamp")                                                        # kniehohe Leuchte am Stegrand
    p.cyl((0, 0.02, 0), 0.085, 0.04, "boat_alu", seg=14)
    p.cyl((0, 0.38, 0), 0.050, 0.72, "boat_stripe", seg=14)
    p.cyl((0, 0.86, 0), 0.085, 0.035, "boat_alu", seg=16, r=0.008)
    p.build(40)
    p = Model("DockGlow")
    p.cyl((0, 0.79, 0), 0.060, 0.11, "boat_lamp", seg=14)
    p.build(50)
    p = Model("Post")                                                            # Laternenmast am Kai und am Stegkopf
    p.turned([(0.0, 0.0), (0.0, 0.14), (0.05, 0.14), (0.10, 0.075), (0.5, 0.055), (3.1, 0.042), (3.1, 0.0)], "ink", (0, 0, 0), "y", 14)
    p.tube(spline([(0, 3.05, 0), (0, 3.32, -0.05), (0, 3.38, -0.28), (0, 3.28, -0.44)], 4), 0.024, "ink", 8)
    p.turned([(-0.02, 0.0), (-0.02, 0.05), (-0.08, 0.10), (-0.17, 0.20), (-0.18, 0.20), (-0.09, 0.09)], "ink", (0, 3.30, -0.44), "y", 16)
    p.build(40)
    p = Model("PostGlow")
    p.merge(lib.ball(0.085), "boat_lamp", Matrix.Translation(Vector((0, 3.135, -0.44))))
    p.build(50)


def ladder():
    p = Model("Ladder")                                                          # Badeleiter, hängt an −x über die Kante
    for sz in (-0.19, 0.19):
        p.tube(spline([(0.42, 0.02, sz), (0.40, 0.70, sz), (0.10, 0.86, sz), (-0.08, 0.60, sz), (-0.10, 0.0, sz), (-0.10, -1.45, sz)], 4), 0.021, "boat_alu", 8)
    for k in range(6):
        p.box((-0.10, -0.12 - 0.25 * k, 0), (0.07, 0.022, 0.40), "boat_alu", 0.006, seg=1)
    p.box((-0.10, -0.62, 0), (0.078, 0.10, 0.43), "boat_algae", 0.006, seg=1)
    p.build(40)


def ring_post():
    p = Model("RingPost")
    p.box((0, 0.72, 0), (0.10, 1.44, 0.10), "boat_stripe", 0.014, seg=1)
    p.box((0, 0.98, -0.065), (0.74, 0.74, 0.03), "boat_hull", 0.03, seg=1)
    lifebuoy(p, (0, 0.98, -0.125), "z", 0.31)
    p.box((0, 1.50, -0.02), (0.86, 0.20, 0.03), "boat_stripe", 0.008, seg=1)
    p.box((0, 1.64, 0), (0.92, 0.035, 0.24), "boat_hull", 0.012, rot=(0.12, 0, 0), seg=1)
    p.build(40)


def pedestal():
    p = Model("Pedestal")                                                         # Strom und Wasser
    p.box((0, 0.50, 0), (0.24, 1.00, 0.20), "boat_stripe", 0.03)
    p.box((0, 1.02, 0), (0.28, 0.06, 0.24), "boat_vinyl_b", 0.02)
    p.box((0, 0.72, -0.105), (0.18, 0.26, 0.015), "ink", 0.006, seg=1)
    for y in (0.79, 0.66):
        p.cyl((0, y, -0.118), 0.038, 0.03, "boat_vinyl_b", "z", seg=14)
        p.cyl((0, y, -0.135), 0.026, 0.006, "ink", "z", seg=12, r=0.0)
    p.box((0.065, 0.88, -0.108), (0.03, 0.018, 0.01), "led", 0.0, seg=1)
    p.cyl((0.13, 0.45, 0), 0.018, 0.10, "boat_brass", "x", seg=8)
    p.cyl((0.18, 0.42, 0), 0.016, 0.07, "boat_brass", seg=8)
    p.torus((0.16, 0.30, 0), 0.10, 0.014, "od_green", "x", 18, 6)
    p.torus((0.185, 0.29, 0), 0.095, 0.014, "od_green", "x", 18, 6)
    p.tube(spline([(0, 0.66, -0.15), (0.02, 0.50, -0.26), (0.12, 0.10, -0.30), (0.20, 0.02, -0.42), (0.55, 0.02, -0.60)], 4), 0.013, "boat_vinyl_b", 7)
    p.build(40)


def pump():
    p = Model("Pump")
    p.box((0, 0.06, 0), (0.62, 0.12, 0.46), "ink", 0.02, seg=1)
    p.box((0, 0.76, 0), (0.54, 1.28, 0.38), "boat_hull", 0.05)
    p.box((0, 1.46, 0), (0.60, 0.16, 0.42), "boat_stripe", 0.03)
    p.box((0, 1.10, -0.195), (0.40, 0.28, 0.02), "ink", 0.01, seg=1)
    p.box((0, 1.12, -0.207), (0.34, 0.18, 0.008), "ind_lcd", 0.004, seg=1)
    p.box((0, 0.52, -0.193), (0.40, 0.50, 0.012), "boat_stripe", 0.008, seg=1)
    p.box((0.305, 0.86, 0), (0.07, 0.24, 0.12), "ink", 0.014, seg=1)
    p.box((0.345, 0.93, -0.02), (0.04, 0.05, 0.20), "sig_red", 0.012, seg=1)
    p.tube(spline([(0.34, 0.90, 0.07), (0.44, 0.60, 0.12), (0.42, 0.22, 0.10), (0.34, 0.14, 0.12), (0.28, 0.40, 0.12)], 5), 0.018, "boat_rubber", 8)
    p.build(40)


def office():
    """Hafenbüro: Bude mit Klappe, Markise und Schild auf dem Dach. Vorderseite nach −z."""
    p = Model("Office")
    W, D, H = 3.4, 2.4, 2.45
    p.box((0, 0.07, 0), (W + 0.24, 0.14, D + 0.24), "boat_teak_dark", 0.02, seg=1)
    n = 17
    for k in range(n):                                                          # senkrechte Bretter hinten und seitlich
        x = -W / 2 + W * (k + 0.5) / n
        p.box((x, 0.14 + H / 2, D / 2 - 0.03), (W / n - 0.012, H, 0.05), "boat_vinyl_b" if k % 2 else "boat_stripe", 0.006, seg=1)
    p.box((0, 0.14 + H / 2, D / 2 - 0.062), (W - 0.10, H - 0.02, 0.012), "boat_teak", 0.0, seg=1)     # Innenwand: durch die Fugen scheint nichts
    for sx in (-1, 1):
        p.box((sx * (W / 2 - 0.062), 0.14 + H / 2, 0), (0.012, H - 0.02, D - 0.13), "boat_teak", 0.0, seg=1)
    m = 12
    for sx in (-1, 1):
        for k in range(m):
            z = (D - 0.11) * ((k + 0.5) / m - 0.5)                              # endet an den Brettern der anderen Wand
            p.box((sx * (W / 2 - 0.03), 0.14 + H / 2, z), (0.05, H, (D - 0.11) / m - 0.012), "boat_vinyl_b" if k % 2 else "boat_stripe", 0.006, seg=1)
    for k in range(n):                                                          # vorn bis zur Theke, darüber Sturz
        x = -W / 2 + W * (k + 0.5) / n
        mat = "boat_vinyl_b" if k % 2 else "boat_stripe"
        p.box((x, 0.14 + 0.46, -D / 2 + 0.03), (W / n - 0.012, 0.92, 0.05), mat, 0.006, seg=1)
        p.box((x, 2.42, -D / 2 + 0.03), (W / n - 0.012, 0.34, 0.05), mat, 0.006, seg=1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * W / 2, 0.14 + H / 2, sz * D / 2), (0.12, H + 0.02, 0.12), "boat_teak", 0.016, seg=1)
    p.box((0, 1.09, -D / 2 - 0.10), (W - 0.10, 0.06, 0.50), "boat_teak", 0.014)        # Theke
    p.box((0, 0.145, 0), (W - 0.1, 0.02, D - 0.1), "boat_teak", 0.0, seg=1)
    # Innen: Regal mit Schwimmwesten, Funkgerät, Schlüsselbrett, Kalender
    p.box((0, 1.95, D / 2 - 0.20), (W - 0.3, 0.035, 0.30), "boat_teak", 0.006, seg=1)
    for k in range(6):
        x = -1.25 + 0.5 * k
        p.box((x, 2.10, D / 2 - 0.20), (0.34, 0.26, 0.20), ("boat_buoy", "gas_yellow", "boat_buoy")[k % 3], 0.05)
        p.box((x, 2.10, D / 2 - 0.305), (0.035, 0.24, 0.012), "ink", 0.003, seg=1)
    p.box((-0.95, 1.55, D / 2 - 0.065), (0.62, 0.46, 0.02), "boat_teak", 0.008, seg=1)
    for k in range(8):
        x = -1.17 + 0.145 * (k % 4)
        y = 1.68 - 0.20 * (k // 4)
        p.cyl((x, y, D / 2 - 0.085), 0.010, 0.03, "steel", "z", seg=6, r=0.0)
        if k != 5:
            p.box((x, y - 0.065, D / 2 - 0.09), (0.035, 0.07, 0.014), ("boat_needle", "gas_yellow", "boat_mane_b")[k % 3], 0.005, seg=1)
    p.box((0.95, 1.22, -0.98), (0.30, 0.17, 0.20), "ink", 0.02, seg=1)
    p.box((0.95, 1.25, -1.085), (0.16, 0.06, 0.008), "ind_lcd", 0.0, seg=1)
    p.rod((1.06, 1.30, -0.93), (1.06, 1.62, -0.93), 0.006, "ink", 5, 0.0)
    p.cyl((-1.20, 1.17, -1.25), 0.045, 0.11, "boat_hull", seg=12)
    # Dach mit Überstand, Markise über der Theke, Seil mit Wimpeln, Wetterfahne in Bootsform
    p.box((0, 2.68, 0.02), (W + 0.55, 0.10, D + 0.60), "boat_hull", 0.03)
    p.box((0, 2.745, 0.02), (W + 0.40, 0.03, D + 0.45), "boat_teak_dark", 0.01, seg=1)
    q = Matrix.Translation(Vector((0, 2.30, -D / 2 - 0.42))) @ Matrix.Rotation(-0.42, 4, "X")
    with p.placed(q) as r:
        for k in range(10):
            x = -W / 2 + W * (k + 0.5) / 10
            r.box((x, 0, 0), (W / 10, 0.020, 0.92), "boat_hull" if k % 2 else "boat_stripe", 0.004, seg=1)
            r.box((x, -0.07, -0.455), (W / 10 - 0.01, 0.13, 0.014), "boat_hull" if k % 2 else "boat_stripe", 0.005, seg=1)
    p.box((0, 3.16, -D / 2 - 0.02), (3.1, 0.62, 0.07), "boat_vinyl_b", 0.03)            # Tafel für den Namen
    p.box((0, 3.16, -D / 2 - 0.062), (2.94, 0.48, 0.02), "boat_stripe", 0.014, seg=1)
    for sx in (-1.2, 1.2):
        p.rod((sx, 2.72, -D / 2 + 0.02), (sx, 3.0, -D / 2 + 0.02), 0.03, "boat_teak_dark", 8, 0.0)
        p.rod((sx, 2.72, D / 2 - 0.5), (sx, 3.10, -D / 2 + 0.04), 0.018, "boat_teak_dark", 6, 0.0)
    lifebuoy(p, (-W / 2 - 0.06, 1.55, 0.35), "x", 0.34)
    for k in range(3):                                                           # Paddel an der Wand
        z = -0.55 + 0.17 * k
        p.rod((W / 2 + 0.05, 0.30, z), (W / 2 + 0.05, 1.75, z + 0.02), 0.017, "boat_teak", 8, 0.0)
        p.box((W / 2 + 0.05, 1.98, z + 0.02), (0.025, 0.52, 0.15), ("boat_hull", "boat_mane_c", "gas_yellow")[k], 0.012, seg=1)
    p.build(38)
    g = Model("OfficeGlow")
    for x in (-1.05, 0, 1.05):
        g.merge(lib.ball(0.055), "boat_lamp", Matrix.Translation(Vector((x, 2.47, -D / 2 - 0.12))))
    g.build(50)


def signs():
    p = Model("SignBig")                                                          # Schild auf zwei Pfosten, Fläche nach −z
    for sx in (-1, 1):
        p.box((sx * 0.98, 0.95, 0), (0.12, 1.9, 0.12), "boat_teak_dark", 0.016, seg=1)
        p.turned([(1.90, 0.0), (1.90, 0.085), (1.95, 0.075), (2.0, 0.0)], "boat_stripe", (sx * 0.98, 0, 0), "y", 10)
    p.box((0, 1.42, -0.05), (2.10, 0.86, 0.06), "boat_teak", 0.02)
    p.box((0, 1.42, -0.085), (1.98, 0.74, 0.02), "boat_stripe", 0.012, seg=1)
    for sx in (-1, 1):
        p.tube(spline([(sx * 0.98, 1.76, -0.09), (sx * 0.98 + 0.05, 1.55, -0.12), (sx * 0.98, 1.20, -0.10)], 3), 0.012, "ind_rope", 6)
    p.build(40)
    p = Model("SignSmall")
    p.box((0, 0.62, 0), (0.08, 1.24, 0.08), "boat_teak_dark", 0.012, seg=1)
    p.box((0, 1.12, -0.05), (0.74, 0.50, 0.03), "boat_stripe", 0.014, seg=1)
    p.box((0, 1.355, -0.068), (0.70, 0.03, 0.01), "boat_hull", 0.0, seg=1)
    p.build(40)


def clutter():
    p = Model("LostBox")                                                          # Fundkiste „Cloud Backup“
    p.box((0, 0.36, 0), (1.30, 0.68, 0.74), "boat_teak", 0.02)
    for k in range(4):
        p.box((0, 0.10 + 0.17 * k, -0.374), (1.26, 0.012, 0.01), "boat_teak_dark", 0.0, seg=1)
    for sx in (-1, 1):
        p.box((sx * 0.58, 0.36, 0), (0.08, 0.71, 0.78), "boat_teak_dark", 0.012, seg=1)
    p.box((0, 0.75, 0.02), (1.38, 0.07, 0.82), "boat_vinyl_b", 0.02)
    p.box((0, 0.66, -0.40), (0.14, 0.14, 0.03), "boat_brass", 0.01, seg=1)
    p.build(40)
    p = Model("Trap")                                                             # Hummerkorb, hier heißt er Honeypot
    for y, w in ((0.03, 0.36), (0.30, 0.30)):
        for sx in (-1, 1):
            p.rod((sx * w, y, -0.42), (sx * w, y, 0.42), 0.018, "boat_teak_dark", 6, 0.0)
    for k in range(4):
        z = -0.40 + 0.267 * k
        p.tube([(math.cos(a) * 0.37, max(0.03, math.sin(a) * 0.42 + 0.03), z) for a in [math.pi * i / 10 for i in range(11)]], 0.016, "boat_teak", 6)
    for k in range(9):
        a = math.pi * (k + 0.5) / 9
        p.rod((math.cos(a) * 0.36, math.sin(a) * 0.41 + 0.03, -0.41), (math.cos(a) * 0.36, math.sin(a) * 0.41 + 0.03, 0.41), 0.006, "od_green", 5, 0.0)
    p.box((0, 0.02, 0), (0.72, 0.025, 0.84), "boat_teak_dark", 0.006, seg=1)
    p.torus((0, 0.20, -0.41), 0.11, 0.012, "ind_rope", "z", 16, 6)
    p.build(40)
    p = Model("Barrel")
    p.turned([(0.0, 0.0), (0.0, 0.25), (0.04, 0.27), (0.28, 0.275), (0.30, 0.29), (0.32, 0.275), (0.58, 0.275), (0.60, 0.29), (0.62, 0.275), (0.86, 0.27), (0.90, 0.25), (0.88, 0.0)], "boat_vinyl_b", (0, 0, 0), "y", 20)
    p.cyl((0.12, 0.895, 0), 0.035, 0.03, "ink", seg=10)
    p.build(40)
    p = Model("FishBox")
    for y, mat in ((0.0, "boat_mane_c"), (0.24, "boat_stripe")):
        p.box((0, y + 0.02, 0), (0.62, 0.03, 0.42), mat, 0.006, seg=1)
        for sx in (-1, 1):
            p.box((sx * 0.30, y + 0.12, 0), (0.025, 0.20, 0.42), mat, 0.006, seg=1)
        for sz in (-1, 1):
            p.box((0, y + 0.12, sz * 0.20), (0.62, 0.20, 0.025), mat, 0.006, seg=1)
    for k in range(5):
        limb(p, [(-0.20 + 0.09 * k, 0.40, -0.14), (-0.18 + 0.09 * k, 0.43, 0.0), (-0.20 + 0.09 * k, 0.40, 0.12), (-0.20 + 0.09 * k, 0.41, 0.17)], [0.015, 0.042, 0.018, 0.035], "steel", 8, 2)
    p.build(40)
    p = Model("Net")                                                              # Netzhaufen mit Korken
    for k in range(5):
        pts = []
        for i in range(20):
            a = math.tau * i / 19 + k
            r = 0.20 + 0.10 * rng.random() + 0.04 * k
            pts.append((math.cos(a) * r, 0.05 + 0.05 * k * (0.6 + 0.4 * math.sin(a * 2 + k)), math.sin(a) * r * 0.8))
        p.tube(pts, 0.045, "od_green" if k % 2 else "boat_mane_c", 7)
    for i in range(8):
        a = i * 0.8
        p.cyl((math.cos(a) * 0.34, 0.12 + 0.02 * (i % 3), math.sin(a) * 0.28), 0.04, 0.05, "boat_buoy", ("x", "y", "z")[i % 3], seg=10)
    p.build(40)
    p = Model("Bench")
    for z in (-0.13, 0.0, 0.13):
        p.box((0, 0.45, z), (1.5, 0.04, 0.11), "boat_teak", 0.010, seg=1)
    for y in (0.66, 0.80):
        p.box((0, y, 0.215), (1.5, 0.10, 0.03), "boat_teak", 0.010, rot=(-0.12, 0, 0), seg=1)
    for sx in (-0.6, 0.6):
        p.box((sx, 0.22, 0), (0.05, 0.44, 0.34), "ink", 0.012, seg=1)
        p.rod((sx, 0.40, 0.17), (sx, 0.86, 0.235), 0.018, "ink", 7, 0.0)
    p.build(40)
    p = Model("Flag")                                                              # Fahnenmast, das Tuch ist ein eigenes Teil
    p.rod((0, 0.02, 0), (0, 5.4, 0), 0.040, "boat_stripe", 12, 0.0)
    p.cyl((0, 0.05, 0), 0.14, 0.10, "boat_teak_dark", seg=16)
    p.merge(lib.ball(0.065), "boat_brass", Matrix.Translation(Vector((0, 5.44, 0))))
    p.build(40)
    p = Model("FlagCloth")
    rows = [[(0.002, y, 0.05), (0.002, y, 0.40), (0.002, y, 0.75), (0.002, y, 1.10), (0.002, y, 1.45)] for y in (5.25, 4.93, 4.61, 4.30)]
    for k in range(3):
        for s in (1, -1):
            bm = bmesh.new()
            d = Vector((0.006 * s, 0, 0))
            a = [bm.verts.new(Vector(q) + d) for q in rows[k]]
            b = [bm.verts.new(Vector(q) + d) for q in rows[k + 1]]
            for i in range(4):
                f = (a[i], a[i + 1], b[i + 1], b[i])
                bm.faces.new(f if s < 0 else f[::-1])
            bm.normal_update()
            if bm.faces[:][0].normal.x * s < 0:
                bmesh.ops.reverse_faces(bm, faces=bm.faces)
            p.merge(bm, ("boat_vinyl_b", "boat_stripe", "boat_hull")[k])
    p.build(60)
    p = Model("Umbrella")
    p.rod((0, 0, 0), (0, 2.35, 0), 0.028, "boat_teak", 10, 0.0)
    for k in range(8):
        a, b = math.tau * k / 8, math.tau * (k + 1) / 8
        mat = "boat_hull" if k % 2 else "boat_stripe"
        for y in (0.0, -0.012):
            strip(p, [[(0, 2.42 + y, 0), (0, 2.42 + y, 0.001)], [(math.cos(a) * 0.75, 2.22 + y, math.sin(a) * 0.75), (math.cos(b) * 0.75, 2.22 + y, math.sin(b) * 0.75)],
                      [(math.cos(a) * 1.35, 1.92 + y, math.sin(a) * 1.35), (math.cos(b) * 1.35, 1.92 + y, math.sin(b) * 1.35)]][:: 1 if y == 0.0 else -1], mat)
    p.build(40)


gangway()
piles()
wood_pier()
lamps()
ladder()
ring_post()
pedestal()
pump()
office()
signs()
clutter()
result = stage.finish()
print("DOCKS", result["total"], {k: v for k, v in result["tris"].items() if v > 700})
if "--preview" in sys.argv:
    folder = sys.argv[sys.argv.index("--preview") + 1]
    lib.tint_material()
    lib.closeups(stage, folder, {"ponton": ["Ponton", "PileSteel"], "gangway": ["Gangway"], "steg": ["Pier", "PileWood"], "rampe": ["Ramp"], "buero": ["Office"], "lampen": ["DockLamp", "DockGlow"],
                                 "leiter": ["Ladder"], "ring": ["RingPost"], "strom": ["Pedestal"], "zapf": ["Pump"], "schild": ["SignBig"], "kiste": ["LostBox"], "korb": ["Trap"], "netz": ["Net"],
                                 "fisch": ["FishBox"], "schirm": ["Umbrella"]}, (-0.6, 0.45, -0.9))
