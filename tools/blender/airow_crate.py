"""Lange Transportkiste für die Rack-Reihen. Aufbau und Namen wie bei airack_crate, nur als „airow_crate_…“."""

import math

from mathutils import Matrix, Vector

import swf_lib as lib
from airack_crate import FACE, LID, PLANK, WOODS, arrow, batten, board, chip, glass, planks, skeleton, team_lift, tilt_watch, umbrella
from airack_parts import Model, move, rect, rounded

ID = "airow_crate"
HX, HZ = 2.790, 0.800                                                            # halbe Außenmaße
FLOOR, WALL = 0.140, 2.780
STRAPS = (-2.500, -1.245, 1.245, 2.500)                                         # neben Tafel, Pfeilen und Aufklebern


def uprights(p, xs, h):
    for x in xs:
        batten(p, rect(x, h / 2, 0.110, h - 0.230), [(x + d, y) for y in (0.30 * h, 0.70 * h) for d in (-0.028, 0.028)])


def base():
    p = Model(ID + "_base")
    for x in (-2.710, -1.355, 0.0, 1.355, 2.710):
        p.box((x, 0.011, 0), (0.145, 0.022, 2 * HZ - 0.03), "home_timber", 0.0)
        p.box((x, 0.107, 0), (0.145, 0.022, 2 * HZ - 0.03), "timber", 0.0)
        for z in (-0.715, 0.0, 0.715):
            p.box((x, 0.059, z), (0.140, 0.076, 0.140), "timber", 0.0)
    for k in range(7):
        p.box((0, 0.129, (k - 3) * (2 * HZ - 0.02) / 7), (2 * HX - 0.01, 0.022, (2 * HZ - 0.02) / 7 - 0.007), WOODS[(k + 1) % 9], 0.004, seg=1)
    for face, z in (("+z", 0.786), ("-z", -0.786)):
        with p.on(face, (0, 0, z)) as q:
            q.label("TWO FORKLIFTS OR ONE GREG", 0.036, "ai_enamel", move(0, 0.107), 0.0, bold=0.02)
    ob = p.build()
    ob["floor"] = FLOOR


def front():
    p = Model(ID + "_front", origin=(0, FLOOR, HZ), parent=ID + "_base")
    w = 2 * HX
    with p.on("+z", (0, FLOOR, HZ - FACE)) as q:
        planks(q, w, WALL, 9)
        skeleton(q, w, WALL, (0.055, WALL - 0.055))
        uprights(q, (-1.36, 1.36), WALL)
        z = board(q, 0, 1.700, 2.360, 1.100)
        q.words("WIDE LOAD", 0.330, 0.005, "ink", move(0, 1.940, z), 0.02, res=1)
        q.words("OF THOUGHTS", 0.250, 0.005, "ai_tomato", move(0, 1.560, z), 0.02, res=1)
        q.words("THIS END IS ALSO THE FRONT", 0.092, 0.005, "ink", move(0, 1.290, z), 0.02, res=1)
        for x in (-2.050, 2.050):
            arrow(q, x, 1.420, 0.380, 0.560, "ai_tomato", PLANK - 0.001)
            q.tile(rect(x, 1.360, 0.480, 0.044), "ai_tomato", PLANK - 0.001, PLANK + 0.004, 0.0015)
        for x, icon in ((-0.460, glass), (0.0, umbrella), (0.460, chip)):
            icon(q, x, 0.700, 0.330, "ink", PLANK - 0.001)
        tilt_watch(q, 2.020, 0.720, PLANK - 0.001)
        team_lift(q, -2.020, 0.720, PLANK - 0.001)
    p.build()


def back():
    p = Model(ID + "_back", origin=(0, FLOOR, -HZ), parent=ID + "_base")
    w = 2 * HX
    with p.on("-z", (0, FLOOR, FACE - HZ)) as q:
        planks(q, w, WALL, 9, 3)
        skeleton(q, w, WALL, (0.055, WALL - 0.055))
        uprights(q, (-1.36, 1.36), WALL)
        z = board(q, 0, 1.620, 2.360, 0.900, "ai_honey")
        q.words("CONTENTS:", 0.130, 0.005, "ink", move(0, 1.930, z), 0.02, res=1)
        q.words("1x ENTIRE BUDGET", 0.215, 0.005, "ink", move(0, 1.660, z), 0.02, res=1)
        q.words("NO REFUNDS. NO REGRETS.", 0.100, 0.005, "ai_tomato", move(0, 1.380, z), 0.02, res=1)
    p.build()


def side(name, sx, shift, way):
    p = Model(ID + "_" + name, origin=(sx * HX, FLOOR, 0), parent=ID + "_base")
    w = 2 * (HZ - FACE) - 0.004
    with p.on("+x" if sx > 0 else "-x", (sx * (HX - FACE), FLOOR, 0)) as q:
        planks(q, w, WALL, 9, shift)
        skeleton(q, w, WALL, (0.055, 1.030, WALL - 0.055), ((0.110, 0.975, way),))
        for x in (-0.200, 0.200):
            arrow(q, x, 1.750, 0.300, 0.560, "ink", PLANK - 0.001)
        q.tile(rect(0, 1.690, 0.740, 0.040), "ink", PLANK - 0.001, PLANK + 0.004, 0.0015)
        q.words("9 TONS" if sx > 0 else "PUSH?", 0.170, 0.004, "ink", move(0, 1.4333, PLANK), 0.02, res=1)
        q.words("BEFORE LUNCH" if sx > 0 else "PLEASE DO NOT", 0.090, 0.004, "ink", move(0, 1.2200, PLANK), 0.02, res=1)
    p.build()


def lid():
    y = FLOOR + WALL
    p = Model(ID + "_top", origin=(0, y + LID / 2, 0), parent=ID + "_base")
    with p.on("+y", (0, y, 0)) as q:
        for k in range(6):
            q.box((0, (k - 2.5) * HZ / 3, PLANK / 2), (2 * HX + 0.008, HZ / 3 - 0.005, PLANK), WOODS[(k + 5) % 9], 0.004, seg=1)
        for x in STRAPS:
            batten(q, rect(x, 0, 0.110, 2 * HZ - 0.02), [(x + d, v) for v in (-0.70, 0.70) for d in (-0.034, 0.034)])
        q.words("STILL NOT A STAGE", 0.120, 0.004, "ink", move(0, HZ / 6, PLANK), 0.02, res=1)
    p.build()


def straps():
    p = Model(ID + "_straps", parent=ID + "_base")
    top, z = FLOOR + WALL + LID - 0.002 + 0.0045, HZ + 0.0085
    for x in STRAPS:
        half = [(0, 0.114, z - 0.040), (0, 0.114, z - 0.016), (0, 0.130, z), (0, top - 0.018, z), (0, top, z - 0.020)]
        with p.placed(Matrix.Translation((x, 0, 0))) as q:
            lib.ribbon(q, half + [(a, b, -c) for a, b, c in reversed(half)], 0.060, 0.005, "ind_orange")
            q.box((0, 1.230, z + 0.0065), (0.080, 0.160, 0.010), "steel", 0.003, seg=1)
            q.cyl((0, 1.266, z + 0.0115), 0.0080, 0.090, "ink", "x", seg=10, r=0.0)
            q.box((0, 1.183, z + 0.0125), (0.086, 0.032, 0.012), "ink", 0.0)
    p.build()


def build():
    base()
    front()
    back()
    side("left", -1, 1, 1)
    side("right", 1, 4, -1)
    lid()
    straps()
