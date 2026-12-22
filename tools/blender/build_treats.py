"""Kuchen aus dem Café „Bean There“.

Ergebnis: assets/models/treats.glb mit
    cake   ganzer Kirschkuchen auf einem Holzbrett; das Brett steht über, dort fasst man ihn an
           (heißt wie seine id in data/items/, Griff in data/grips/cake.tres)

    blender -b --factory-startup -P tools/blender/build_treats.py -- --preview <ordner>
"""

import importlib
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from tech_parts import Model

LO = -0.0750                  # Unterkante des Bretts
BOARD = 0.0130                # Dicke des Bretts
R = 0.1020                    # Kuchen
TOP = LO + BOARD + 0.0960     # Oberkante des obersten Bodens


def ball(p, at, r, mat, seg=14, squash=1.0):
    ring = [(-math.cos(math.pi * k / 8) * r * squash, max(math.sin(math.pi * k / 8) * r, 0.0)) for k in range(9)]
    p.turned(ring, mat, at, "y", seg)


def board(p):
    """Rundes Brett mit weicher Kante und einer Rille."""
    r, y0, y1 = 0.1300, LO, LO + BOARD
    p.turned([(y0, 0.0), (y0, r - 0.007), (y0 + 0.0025, r - 0.0015), (y0 + 0.0065, r), (y1 - 0.0025, r - 0.0015), (y1, r - 0.006),
              (y1, r - 0.0120), (y1 - 0.0014, r - 0.0132), (y1 - 0.0014, r - 0.0150), (y1, r - 0.0162), (y1, 0.0)], "home_timber", (0, 0, 0), "y", 48)


def layers(p):
    """Drei Böden, dazwischen quillt die Creme ein wenig heraus."""
    y = LO + BOARD - 0.0005
    for k in range(3):
        h = 0.0255
        r = R - 0.0006 * k
        p.turned([(y, 0.0), (y, r - 0.0030), (y + 0.0030, r), (y + h - 0.0030, r), (y + h, r - 0.0030), (y + h, 0.0)], "shop_bun", (0, 0, 0), "y", 48)
        y += h
        if k < 2:
            p.torus((0, y + 0.0040, 0), r - 0.0032, 0.0062, "casino_paper", "y", 48, 8)
            y += 0.0080
    return y


def glaze(p, y):
    """Schokoguss: gewölbte Decke, die in ungleichen Nasen über den Rand läuft."""
    p.turned([(y - 0.0040, R - 0.0100), (y - 0.0060, R + 0.0004), (y - 0.0020, R + 0.0034), (y + 0.0040, R + 0.0022), (y + 0.0072, R - 0.0040),
              (y + 0.0080, R - 0.0140), (y + 0.0072, 0.0)], "shop_choco", (0, 0, 0), "y", 48)
    drops = [0.020, 0.034, 0.014, 0.042, 0.024, 0.016, 0.038, 0.019, 0.030, 0.013, 0.045, 0.022, 0.034, 0.017, 0.028, 0.040, 0.015, 0.026]
    for k, long in enumerate(drops):
        a = math.tau * (k + 0.28 * math.sin(k * 2.3)) / len(drops)
        x, z = math.cos(a), math.sin(a)
        r = R - 0.0014
        thick = 0.0058 + 0.0009 * math.sin(k * 1.7)
        p.rod((x * (r - 0.004), y + 0.0005, z * (r - 0.004)), (x * r, y - long, z * r), thick, "shop_choco", 10, 0.0055)


def swirl(p, x, z, y, turn):
    """Sahnetupfer: ein Wulst, der sich nach oben zusammendreht."""
    pts, n = [], 26
    for k in range(n):
        t = k / (n - 1)
        r = 0.0108 * (1.0 - t) ** 0.8
        a = turn + t * math.tau * 2.4
        pts.append((x + math.cos(a) * r, y + 0.0042 + 0.0150 * t, z + math.sin(a) * r))
    p.tube(pts, 0.0066, "casino_paper", seg=8)
    p.turned([(y, 0.0), (y, 0.0118), (y + 0.0090, 0.0090), (y + 0.0150, 0.0)], "casino_paper", (x, 0, z), "y", 14)


def cherry(p, x, z, y, lean):
    ball(p, (x, y + 0.0095, z), 0.0112, "home_red", 16, 0.94)
    c, s = math.cos(lean), math.sin(lean)
    p.tube([(x, y + 0.0185, z), (x + c * 0.0020, y + 0.0260, z + s * 0.0020), (x + c * 0.0075, y + 0.0340, z + s * 0.0075)], 0.0011, "home_leaf_dark", seg=6)


def bean(p, x, z, y, turn):
    """Kaffeebohne: das Haus kann nicht anders."""
    with p.placed(tech.Matrix.Translation((x, y, z)) @ tech.Matrix.Rotation(turn, 4, "Y")) as q:
        q.box((0, 0.0032, 0), (0.0150, 0.0074, 0.0100), "gar_coffee", 0.0036, seg=3)
        q.box((0, 0.0064, 0), (0.0104, 0.0012, 0.0013), "shop_bun", 0.0004)


def cake():
    p = Model("cake")
    board(p)
    y = layers(p)
    glaze(p, y)
    top = y + 0.0076
    for k in range(8):
        a = math.tau * k / 8 + 0.2
        x, z = math.cos(a) * 0.0760, math.sin(a) * 0.0760
        swirl(p, x, z, top - 0.0008, a * 3.0)
        if k % 2 == 0:
            cherry(p, x, z, top + 0.0150, a + 1.0)
        b = a + math.tau / 16
        bean(p, math.cos(b) * 0.0800, math.sin(b) * 0.0800, top - 0.0004, b * 2.0 + k)
    swirl(p, 0, 0, top - 0.0008, 0.0)
    cherry(p, 0, 0, top + 0.0150, 2.4)
    p.build(50)


stage = lib.Stage("SWF_Treats", "treats.glb", "Treats")
cake()
tech.shelve()
result = stage.finish()
print("TREATS", {k: v for k, v in result.items() if k != "parts"})
