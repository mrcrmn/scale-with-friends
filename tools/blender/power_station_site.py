"""Baustelle und Zaun. Scaffold (ein Gerüstfeld), FencePanel und FencePost stellt das Spiel vielfach auf.

Scaffold: 2,5 × 2,0 × 0,9 m, Ursprung unten in der Mitte auf der Wandseite, +Z zeigt von der Wand weg.
CraneJib dreht um y (Ursprung am Drehkranz), CraneHook fährt am Ausleger (Ursprung oben am Seil).
"""

import math
import random

from mathutils import Vector

import swf_lib as lib
import power_station_parts as k
from power_station_parts import Part, beam, lattice, place, railing, steps, turned

CRANE = (20.5, 4.0)
CRANE_H, JIB, TAIL = 36.0, 27.0, 9.0


def build():
    scaffold()
    crane()
    outside()
    inside()
    fence()


def scaffold():
    p = Part("Scaffold")
    w, h, d = 2.5, 2.0, 0.9
    for z in (0.08, d):
        beam(p, (-w / 2, 0, z), (-w / 2, h, z), "nk_zinc", 0.055, 0.055)
        beam(p, (-w / 2, h - 0.06, z), (w / 2, h - 0.06, z), "nk_zinc", 0.045, 0.045)
    beam(p, (-w / 2, h - 0.06, 0.08), (-w / 2, h - 0.06, d), "nk_zinc", 0.045, 0.045)
    for y in (0.5, 1.0):
        beam(p, (-w / 2, y, d), (w / 2, y, d), "nk_crane", 0.04, 0.04)
    beam(p, (-w / 2, 0.05, d + 0.03), (w / 2, h - 0.05, d + 0.03), "nk_zinc", 0.035, 0.035)
    p.box((0, h - 0.01, 0.49), (w, 0.05, 0.78), "nk_plank", 0.0)
    p.build()
    q = Part("ScaffoldNet")
    q.box((0, 1.0, d + 0.09), (w, h, 0.012), "nk_net", 0.0)
    q.build()


def crane():
    x, z = CRANE
    m = Part("CraneMast")
    for a in (-1.35, 1.35):
        m.box((x, 0.3, z + a), (4.0, 0.6, 0.7), "nk_shell", 0.06)
        m.box((x + a, 0.75, z), (0.9, 0.5, 3.4), "nk_shell", 0.06)
    lattice(m, (x, 0.6, z), (x, CRANE_H - 0.8, z), 1.5, "nk_crane", 1.6, 0.075)
    turned(m, [(1.1, -1.0), (1.35, -0.7), (1.35, -0.2), (1.0, 0.0), (0.0, 0.0)], "nk_dark", (x, CRANE_H, z), 18)
    m.build(38)
    j = Part("CraneJib", (x, CRANE_H, z))
    j.box((x, CRANE_H + 0.35, z), (1.9, 0.6, 1.9), "nk_crane", 0.08)
    lattice(j, (x, CRANE_H + 0.6, z), (x, CRANE_H + 6.6, z), 1.1, "nk_crane", 1.5, 0.06)
    lattice(j, (x + 0.6, CRANE_H + 1.3, z), (x + JIB, CRANE_H + 1.3, z), 1.05, "nk_crane", 1.7, 0.05)
    lattice(j, (x - 0.6, CRANE_H + 1.3, z), (x - TAIL, CRANE_H + 1.3, z), 1.05, "nk_crane", 1.7, 0.05)
    for e in (JIB * 0.42, JIB * 0.86, -TAIL * 0.92):
        j.rod((x, CRANE_H + 6.6, z), (x + e, CRANE_H + 1.8, z), 0.035, "nk_dark", 5, 0.0)
    for i in range(3):
        j.box((x - TAIL + 0.7 + i * 0.75, CRANE_H + 0.3, z), (0.68, 2.0, 1.3), "nk_shell", 0.04)
    j.box((x + 0.9, CRANE_H - 0.55, z + 1.15), (1.5, 1.7, 1.1), "nk_white", 0.08)               # Kabine
    j.box((x + 1.62, CRANE_H - 0.4, z + 1.15), (0.1, 1.0, 0.9), "nk_ink", 0.02)
    j.box((x + 0.9, CRANE_H - 0.35, z + 1.7), (1.2, 0.8, 0.04), "nk_ink", 0.02)
    for q in ((JIB, 1.95), (0.0, 6.9), (-TAIL, 1.95)):
        j.cyl((x + q[0], CRANE_H + q[1], z), 0.16, 0.36, "nk_l_beacon", seg=8, r=0.04)
    j.build(38)
    h = Part("CraneHook")
    h.box((0, 0, 0), (1.2, 0.24, 1.2), "nk_dark", 0.04)
    for a in (-0.12, 0.12):
        h.rod((a, -17.0, 0), (a, 0, 0), 0.022, "nk_ink", 5, 0.0)
    h.box((0, -17.2, 0), (0.5, 0.6, 0.3), "nk_crane", 0.06)
    for sx in (-1, 1):
        h.rod((0, -17.5, 0), (sx * 1.1, -19.2, 0), 0.018, "nk_ink", 5, 0.0)
    for i in range(3):                                                                    # neue Dachplatten am Haken
        h.box((0, -19.3 - i * 0.12, 0), (2.8, 0.09, 1.3), "nk_roof", 0.0)
    h.build(38)


def outside():
    p = Part("SiteOut")
    rng = random.Random(7)
    # zwei Bürocontainer übereinander mit Treppe, Klohäuschen
    for i, m in enumerate(("nk_blue", "nk_cream")):
        y = 0.2 + i * 2.65
        p.box((28.8, y + 1.25, 40.6), (6.0, 2.5, 2.4), m, 0.05)
        for x in (27.0, 30.6):
            p.box((x, y + 1.5, 39.38), (1.3, 0.9, 0.06), "nk_white", 0.01)
            p.box((x, y + 1.5, 39.35), (1.14, 0.74, 0.04), "nk_l_window", 0.0)
        p.box((28.8, y + 1.08, 39.38), (0.9, 2.05, 0.06), "nk_steel", 0.02)
        p.box((28.8, y + 2.52, 40.6), (6.1, 0.1, 2.5), "nk_dark", 0.02)
    for i in range(10):
        p.box((24.0 + i * 0.36, 0.28 + i * 0.27, 38.85), (0.36, 0.05, 0.8), "nk_zinc", 0.0)
    p.box((28.8, 2.82, 38.85), (3.0, 0.07, 0.85), "nk_zinc", 0.0)
    beam(p, (23.8, 0.1, 38.5), (27.4, 2.8, 38.5), "nk_zinc", 0.05, 0.2)
    railing(p, [(23.9, 0.2, 38.45), (27.3, 2.85, 38.45), (30.3, 2.85, 38.45), (30.3, 2.85, 39.3)], "nk_rail", 1.0, 1.6, 0.03)
    p.box((31.2, 1.15, 36.6), (1.15, 2.3, 1.15), "nk_net", 0.06)
    p.box((31.2, 2.36, 36.6), (1.25, 0.16, 1.25), "nk_white", 0.05)
    p.box((31.2, 1.05, 36.0), (0.8, 1.9, 0.04), "nk_cream", 0.02)
    # Paletten mit Steinen, Rohre, Kabeltrommeln, Sandhaufen
    for x, z, m in ((25.6, 13.0, "nk_brick"), (27.4, 13.4, "nk_brick"), (25.8, 10.6, "nk_shell"), (9.6, 15.0, "nk_brick")):
        p.box((x, 0.08, z), (1.3, 0.14, 1.1), "nk_plank", 0.0)
        for i in range(rng.choice((2, 3))):
            p.box((x + rng.uniform(-0.03, 0.03), 0.34 + i * 0.4, z), (1.16, 0.38, 0.96), m, 0.02)
    for i in range(5):
        p.rod((-13.0 + (i % 3) * 0.62 + (0.31 if i > 2 else 0), 0.3 + (0.52 if i > 2 else 0), -2.4), (-13.0 + (i % 3) * 0.62 + (0.31 if i > 2 else 0), 0.3 + (0.52 if i > 2 else 0), 1.6), 0.29, "nk_hot" if i % 2 else "nk_cold", 14, 0.0)
    for x, z in ((23.6, -4.6), (25.4, -5.4)):
        for a in (-0.42, 0.42):
            p.cyl((x, 0.75, z + a), 0.75, 0.08, "nk_plank", "z", seg=18, r=0.0)
        p.cyl((x, 0.75, z), 0.5, 0.78, "nk_ink", "z", seg=16, r=0.0)
    turned(p, [(2.0, 0.0), (1.5, 0.35), (0.7, 0.95), (0.0, 1.15)], "nk_line", (36.4, 0, 11.0), 16)
    mixer(p, (33.4, 0, 11.6))
    digger(p, place((29.0, 0, -2.6), 0.5))
    # Leitkegel an der Zufahrt, Bauzaunbanner-Träger neben dem Tor
    for x, z in ((40.0, 23.2), (36.0, 23.6), (32.0, 24.4), (28.0, 25.6), (40.0, 16.6), (36.0, 17.4), (32.0, 18.4), (28.0, 20.4)):
        cone(p, (x, 0, z))
    for z in (8.2, 13.6):
        beam(p, (42.8, 0, z), (42.8, 4.2, z), "nk_plank", 0.16, 0.16)
        beam(p, (41.6, 0, z), (42.7, 2.4, z), "nk_plank", 0.1, 0.1)
    p.box((42.9, 2.9, 10.9), (0.08, 2.5, 5.9), "nk_tarp", 0.02)
    # Bauleiter-Tisch mit Plänen
    p.box((24.6, 0.8, 24.2), (0.9, 0.06, 1.9), "nk_plank", 0.01)
    for z in (23.5, 24.9):
        for a in (-0.3, 0.3):
            beam(p, (24.6 + a, 0, z), (24.6, 0.78, z), "nk_plank", 0.05, 0.05)
    p.box((24.6, 0.84, 24.2), (0.6, 0.01, 1.0), "nk_blue", 0.0, (0, 0.1, 0))
    p.build(40)


def cone(p, at):
    p.box((at[0], 0.025, at[2]), (0.42, 0.05, 0.42), "nk_orange", 0.0)
    turned(p, [(0.15, 0.05), (0.105, 0.28)], "nk_orange", at, 10)
    turned(p, [(0.105, 0.28), (0.072, 0.45)], "nk_white", at, 10)
    turned(p, [(0.072, 0.45), (0.03, 0.68), (0.0, 0.68)], "nk_orange", at, 10)


def mixer(p, at):
    x, _y, z = at
    for a in (-0.5, 0.5):
        beam(p, (x + a, 0, z - 0.5), (x + a * 0.7, 1.0, z), "nk_steel", 0.07, 0.07)
        beam(p, (x + a, 0, z + 0.5), (x + a * 0.7, 1.0, z), "nk_steel", 0.07, 0.07)
    bm = lib.Part("tmp")
    turned(bm, [(0.25, 0.0), (0.52, 0.3), (0.52, 0.65), (0.3, 1.05), (0.24, 1.05), (0.4, 0.6), (0.0, 0.3)], "nk_orange", (0, 0, 0), 16)
    p.merge(bm.bm, None, place((x, 0.72, z - 0.1), 0.0, 0.85))
    p.cyl((x + 0.6, 0.55, z), 0.18, 0.1, "nk_ink", "x", seg=12, r=0.02)


def digger(p, xf):
    """Minibagger, der gerade Pause macht."""
    q = lib.Part("tmp")
    for z in (-0.75, 0.75):
        q.box((0, 0.32, z), (2.5, 0.6, 0.42), "nk_ink", 0.2, seg=3)
        for i in range(4):
            q.cyl((-0.8 + i * 0.53, 0.3, z * 1.29), 0.17, 0.05, "nk_zinc", "z", seg=10, r=0.0)
    q.cyl((0, 0.72, 0), 0.55, 0.24, "nk_dark", seg=16, r=0.0)
    q.box((-0.25, 1.15, 0), (2.0, 0.65, 1.7), "nk_crane", 0.14, seg=3)
    q.box((0.1, 2.0, -0.35), (1.15, 1.2, 0.95), "nk_crane", 0.08)
    q.box((0.12, 2.12, -0.35), (1.19, 0.75, 0.75), "nk_ink", 0.02)
    q.box((0.1, 2.12, -0.35), (0.85, 0.75, 0.99), "nk_ink", 0.02)
    beam(q, (0.7, 1.3, 0.4), (2.4, 2.9, 0.4), "nk_crane", 0.24, 0.36)
    beam(q, (2.4, 2.9, 0.4), (3.5, 1.1, 0.4), "nk_crane", 0.2, 0.3)
    q.rod((1.2, 1.3, 0.4), (2.0, 2.3, 0.4), 0.06, "nk_zinc", 8, 0.0)
    q.merge(lib.prism([(3.3, 1.15), (3.75, 1.0), (3.8, 0.45), (3.3, 0.2), (3.05, 0.35), (3.4, 0.55)], (1, 0, 0), (0, 1, 0), (0, 0, 1), 0.05, 0.75), "nk_dark")
    p.merge(q.bm, None, xf)


def inside():
    p = Part("SiteIn")
    rng = random.Random(3)
    # Abdeckplanen über Pumpen und Erreger, Bockleiter, Farbeimer, Rollgerüst vor der Nordwand, Baustrahler
    for x in (-9.0, -2.0):
        k.blob(p, (x, 0.7, 38.0), 1.1, rng, "nk_tarp", 0.8, 2)
        p.box((x, 0.03, 38.0), (3.4, 0.04, 1.7), "nk_tarp", 0.0)
    for x, z in ((-15.6, 24.4), (13.9, 23.6)):
        for a in (-0.28, 0.28):
            beam(p, (x + a, 0, z - 0.55), (x + a * 0.7, 2.3, z), "nk_plank", 0.05, 0.08)
            beam(p, (x + a, 0, z + 0.55), (x + a * 0.7, 2.3, z), "nk_plank", 0.05, 0.08)
        for i in range(6):
            p.box((x, 0.32 + i * 0.32, z - 0.48 + i * 0.08), (0.5, 0.04, 0.1), "nk_plank", 0.0)
        for i in range(3):
            q = (x + 0.75 + i * 0.4, 0.0, z + 0.3 * (i % 2))
            turned(p, [(0.14, 0.0), (0.16, 0.32), (0.13, 0.32), (0.13, 0.27), (0.0, 0.27)], "nk_zinc", q, 12)
            p.cyl((q[0], 0.275, q[2]), 0.128, 0.01, ("nk_steel", "nk_red", "nk_white")[i], seg=12, r=0.0)
    for x, z in ((-7.2, 25.0), (18.8, 34.8)):
        for a in (0.0, 2.1, 4.2):
            beam(p, (x + math.cos(a) * 0.6, 0, z + math.sin(a) * 0.6), (x, 1.5, z), "nk_dark", 0.04, 0.04)
        p.box((x, 1.9, z), (0.7, 0.4, 0.16), "nk_crane", 0.03)
        p.box((x, 1.9, z + 0.085), (0.6, 0.32, 0.02), "nk_l_lamp", 0.0)
    for x, z in ((-29.0, 38.6), (-24.6, 24.0)):
        p.box((x, 0.08, z), (1.3, 0.14, 1.1), "nk_plank", 0.0)
        for i in range(3):
            p.box((x, 0.3 + i * 0.32, z), (1.1, 0.3, 0.9), "nk_paper", 0.03, (0, rng.uniform(-0.1, 0.1), 0))
    p.build(40)


def fence():
    p = Part("FencePanel")
    p.box((0, 0.2, 0), (3.0, 0.42, 0.16), "nk_shell", 0.0)
    for y in (0.6, 2.05):
        beam(p, (-1.5, y, 0), (1.5, y, 0), "nk_steel", 0.05, 0.05)
    for i in range(12):
        x = -1.375 + i * 0.25
        beam(p, (x, 0.41, 0), (x, 2.2, 0), "nk_steel", 0.03, 0.03)
    p.build()
    q = Part("FencePost")
    q.box((0, 1.15, 0), (0.2, 2.3, 0.2), "nk_shell", 0.0)
    q.box((0, 2.34, 0), (0.28, 0.1, 0.28), "nk_shell", 0.0)
    q.build()
