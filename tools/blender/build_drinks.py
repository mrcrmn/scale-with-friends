"""Getränke der Bar: Bierkrug, Kaffeebecher und Wasserglas, dazu dieselben leer für den Tresen.

Ergebnis: assets/models/drinks.glb mit
    beer, coffee, water   Gegenstände, heißen wie ihre id in data/items/
    glass_dirty           ausgetrunkener Krug mit Schaumrand (Deko)
Was noch im Glas ist, zeigen die Unterteile „Fill…<n>“: n Schlucke übrig, genau eines ist sichtbar
(ItemVisual.show_fill). Die Farbe der Flüssigkeit kommt aus dem Gegenstand (Material „tint“).

    blender -b --factory-startup -P tools/blender/build_drinks.py -- --preview <ordner>
"""

import importlib
import math
import os
import sys

from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from tech_parts import Model

GAP = 0.0012                  # Luft zwischen Getränk und Glas


def handle(p, x, r, y0, y1, out, thick, mat, seg=8):
    """Henkel: weicher Bogen von der Wand (x + r) nach außen und zurück."""
    pts = []
    for k in range(13):
        a = math.pi * (k / 12 - 0.5)
        pts.append((x + r - 0.002 + out * math.cos(a) ** 0.62, (y0 + y1) / 2 + (y1 - y0) / 2 * math.sin(a), 0))
    p.tube(pts, thick, mat, seg=seg)


def band(p, x, y0, y1, r, mat, seg=24, thick=0.0012):
    """Schmaler Streifen rundherum, sitzt mit der Innenseite in der Wand."""
    p.turned([(y0, r - thick), (y0, r), (y1, r), (y1, r - thick)], mat, (x, 0, 0), "y", seg)


def fill(name, parent, x, y0, y1, r, top, dome=0.0, seg=24):
    """Ein Füllstand: Flüssigkeit von y0 bis y1; top ist das Material der Oberfläche."""
    f = Model(name, parent=parent)
    f.turned([(y0, 0.0), (y0, r - 0.002), (y0 + 0.002, r), (y1, r), (y1, 0.0)], "tint", (x, 0, 0), "y", seg)
    if dome > 0.0:                                                             # Schaumkrone, oben gewölbt
        f.turned([(y1 - 0.0002, 0.0), (y1 - 0.0002, r), (y1 + dome * 0.62, r + 0.0002), (y1 + dome * 0.9, r * 0.86), (y1 + dome, r * 0.55), (y1 + dome, 0.0)],
                 top, (x, 0, 0), "y", seg)
    else:
        f.turned([(y1 - 0.0010, 0.0), (y1 - 0.0010, r * 0.97), (y1 + 0.0005, r * 0.97), (y1 + 0.0005, 0.0)], top, (x, 0, 0), "y", seg)
    return f


def mug(p, x):
    """Bierkrug: dicker Boden, acht Facetten im unteren Teil, runder Rand."""
    r, wall = 0.0400, 0.0042
    lo, hi = -0.0750, 0.0600
    p.turned([(lo, 0.0), (lo, r - 0.004), (lo + 0.004, r), (hi - 0.0022, r - 0.0006), (hi, r - 0.0020), (hi - 0.0010, r - wall),
              (lo + 0.0125, r - wall), (lo + 0.0105, r - wall - 0.002), (lo + 0.0105, 0.0)], "hall_glass", (x, 0, 0), "y", 24)
    for k in range(8):                                                         # Rippen: brechen das Licht
        a = math.tau * (k + 0.5) / 8
        c = (x + math.cos(a) * (r + 0.0002), lo + 0.050, math.sin(a) * (r + 0.0002))
        p.box(c, (0.0052, 0.074, 0.0046), "hall_glass", 0.0020, rot=(0, -a, 0))
    p.torus((x, lo + 0.0045, 0), r - 0.0012, 0.0024, "hall_glass", "y", 24, 6)
    handle(p, x, r, lo + 0.026, hi - 0.018, 0.0300, 0.0062, "hall_glass")
    return r - wall - GAP, lo + 0.0112


def beer():
    x = -0.0150
    p = Model("beer")
    r, floor = mug(p, x)
    p.build(50)
    for n, (y, foam) in enumerate(((-0.0410, 0.004), (-0.0130, 0.006), (0.0150, 0.009), (0.0420, 0.0300)), 1):
        fill("FillBeer%d" % n, "beer", x, floor, y, r, "white", foam).build(50)
    dirty = Model("glass_dirty")
    r, floor = mug(dirty, x)
    band(dirty, x, 0.020, 0.034, r + 0.0004, "white")                           # Schaumrand
    dirty.build(50)
    fill("FillDirty0", "glass_dirty", x, floor, floor + 0.0030, r, "white", 0.0025).build(50)


def coffee():
    x = -0.0110
    p = Model("coffee")
    r, lo, hi, wall = 0.0390, -0.0500, 0.0495, 0.0040
    p.turned([(lo, 0.0), (lo, r - 0.009), (lo + 0.0030, r - 0.0060), (lo + 0.0120, r - 0.0010), (lo + 0.030, r), (hi - 0.0020, r), (hi, r - 0.0020),
              (hi - 0.0012, r - wall), (lo + 0.014, r - wall), (lo + 0.0080, r - wall - 0.007), (lo + 0.0080, 0.0)], "casino_paper", (x, 0, 0), "y", 28)
    band(p, x, lo + 0.0560, lo + 0.0700, r + 0.0009, "casino_wine", 28, 0.0022)         # Streifen des Hauses
    band(p, x, lo + 0.0730, lo + 0.0755, r + 0.0009, "casino_gold", 28, 0.0022)
    handle(p, x, r, lo + 0.022, hi - 0.018, 0.0225, 0.0056, "casino_paper")
    p.build(50)
    for n, y in ((1, -0.0050), (2, 0.0360)):
        f = fill("FillCoffee%d" % n, "coffee", x, lo + 0.0150, y, r - wall - GAP, "tint", 0.0)
        f.turned([(y, 0.0245), (y + 0.0010, 0.0240), (y + 0.0010, 0.0165), (y, 0.0160)], "tint_light", (x + 0.003, 0, 0.002), "y", 20)   # Crema
        f.build(50)


def water():
    p = Model("water")
    r, lo, hi, wall = 0.0390, -0.0650, 0.0610, 0.0030
    p.turned([(lo, 0.0), (lo, r - 0.0060), (lo + 0.003, r - 0.0035), (hi - 0.0015, r), (hi, r - 0.0014), (hi - 0.0010, r - wall),
              (lo + 0.0100, r - wall - 0.0035), (lo + 0.0090, 0.0)], "hall_glass", (0, 0, 0), "y", 24)
    # Zitronenscheibe, auf den Rand gesteckt
    c = Vector((r - 0.0145, hi - 0.0070, 0.0))
    p.cyl(c, 0.0108, 0.0044, "casino_yellow", "z", seg=18, r=0.0012)
    for s in (-1, 1):
        p.cyl(c + Vector((0, 0, s * 0.0021)), 0.0088, 0.0006, "white", "z", seg=16, r=0.0)
        for k in range(6):
            a = math.tau * k / 6
            p.cyl(c + Vector((math.cos(a) * 0.0050, math.sin(a) * 0.0050, s * 0.0024)), 0.0024, 0.0006, "casino_yellow", "z", seg=6, r=0.0)
    p.build(50)
    for n, y in ((1, -0.0260), (2, 0.0060), (3, 0.0370)):
        f = fill("FillWater%d" % n, "water", 0.0, lo + 0.0102, y, r - wall - 0.0035 - GAP, "tint_light", 0.0)
        f.box((-0.010, y + 0.001, 0.008), (0.019, 0.016, 0.019), "hall_glass", 0.003, rot=(0.25, 0.5, 0.2))    # Eiswürfel
        f.box((0.011, y, -0.009), (0.017, 0.015, 0.017), "hall_glass", 0.003, rot=(-0.2, 0.2, -0.3))
        f.build(50)


stage = lib.Stage("SWF_Drinks", "drinks.glb", "Drinks")
beer()
coffee()
water()
tech.shelve()
result = stage.finish()
print("DRINKS", {k: v for k, v in result.items() if k != "parts"})
