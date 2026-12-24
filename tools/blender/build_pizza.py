"""Pizza-Lieferung der Trattoria RackLord („Slice as a Service“).

Ergebnis: assets/models/pizza.glb mit
    pizza          Karton, heißt wie seine id in data/items/; Ursprung in der Mitte, vorn ist −Z
    pizza_topper   Leuchtschild fürs Vandach, Ursprung unten in der Mitte
    pizza_glow     dessen leuchtende Scheiben (eigenes Material, nachts heller)
    pizza_desk     Aufsteller mit Klingel für die Theke, Ursprung unten in der Mitte, Schrift zeigt nach +Z
    pizza_pass     Ausgabetisch mit Wärmelampe und Zettelleiste, Ursprung am Boden in der Mitte, vorn ist +Z
    pizza_lamp     deren leuchtende Birne (eigenes Teil, damit sie ausgehen kann)

Schriften schreibt das Spiel (world/gigs/pizza_stack.gd, pizza_sign.gd, pizza_counter.gd).

    blender -b --factory-startup -P tools/blender/build_pizza.py -- --preview <ordner>
"""

import importlib
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import bmesh
import tech_parts as tech

importlib.reload(tech)
from tech_parts import Model, circle, rect

W = 0.44                      # Kantenlänge des Deckels
H = 0.07                      # Höhe des Kartons
TOP = H / 2


def line(q, a, b, w, mat="ink", layer=1):
    """Gerader Strich von a nach b."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    d = math.hypot(dx, dy)
    nx, ny = -dy / d * w / 2, dx / d * w / 2
    q.ink([(a[0] - nx, a[1] - ny), (b[0] - nx, b[1] - ny), (b[0] + nx, b[1] + ny), (a[0] + nx, a[1] + ny)], mat, layer)


def ring(q, x, y, r, w, mat, inner, layer=1, n=36):
    q.ink(circle(x, y, r, n), mat, layer)
    q.ink(circle(x, y, r - w, n), inner, layer + 1)


def frame(q, s, w, r, mat, inner, layer):
    q.ink(rect(0, 0, s, s), mat, layer, r=r, seg=4)
    q.ink(rect(0, 0, s - 2 * w, s - 2 * w), inner, layer + 1, r=max(r - w, 0.002), seg=4)


def slice_print(q, t, layer):
    """Das Zeichen des Hauses, gedruckt: Pizzastück mit Leiterbahnen."""
    q.ink([(a * t, b * t) for a, b in [(-0.46, 0.38), (0.0, -0.58), (0.46, 0.38), (0.24, 0.45), (0.0, 0.475), (-0.24, 0.45)]], "ink", layer)
    q.ink([(a * t, b * t) for a, b in [(-0.38, 0.33), (0.0, -0.48), (0.38, 0.33), (0.0, 0.40)]], "wg_yellow", layer + 1)
    crust = [(-0.42, 0.36), (-0.37, 0.46), (-0.2, 0.52), (0.0, 0.54), (0.2, 0.52), (0.37, 0.46), (0.42, 0.36), (0.2, 0.405), (0.0, 0.42), (-0.2, 0.405)]
    q.ink([(a * t * 1.09, (b - 0.45) * t * 1.18 + 0.45 * t) for a, b in crust], "ink", layer + 2)
    q.ink([(a * t, b * t) for a, b in crust], "shop_bun", layer + 3)
    for a, b, r in ((-0.15, 0.19, 0.088), (0.16, 0.15, 0.088), (0.0, -0.15, 0.078)):
        q.ink(circle(a * t, b * t, r * t, 16), "wg_red", layer + 2)
        q.ink(circle((a - 0.02) * t, (b + 0.02) * t, r * t * 0.42, 10), "wg_quilt_a", layer + 3)
    for a, b, c, d in ((0.0, 0.27, 0.0, 0.10), (0.0, 0.10, 0.08, 0.03), (-0.07, 0.03, -0.07, -0.05)):
        line(q, (a * t, b * t), (c * t, d * t), 0.022 * t, "od_green", layer + 2)
    for a, b in ((0.0, 0.27), (0.08, 0.03), (-0.07, 0.03), (-0.07, -0.05)):
        q.ink(circle(a * t, b * t, 0.028 * t, 10), "od_green", layer + 3)


def trace(q, points, mat, layer, w=0.0032, pad=0.0062):
    """Leiterbahn mit Lötauge am Ende."""
    for a, b in zip(points, points[1:]):
        line(q, a, b, w, mat, layer)
    for p in points[1:-1]:
        q.ink(circle(*p, w / 2, 8), mat, layer)
    q.ink(circle(*points[-1], pad, 14), mat, layer)
    q.ink(circle(*points[-1], pad * 0.45, 10), "wg_paper", layer + 1)


def lid(p):
    y = TOP - 0.0010
    with p.on("+y", (0, y, 0)) as q:
        frame(q, 0.412, 0.0050, 0.016, "od_green", "wg_paper", 1)
        frame(q, 0.394, 0.0030, 0.012, "wg_red", "wg_paper", 3)
        # Fettfleck unter dem Druck: hier war schon einmal eine Pizza
        for x, y, r in ((0.118, -0.098, 0.030), (0.142, -0.112, 0.019), (0.097, -0.117, 0.015)):
            q.ink(circle(x, y, r, 24), "wg_linen", 5 if r > 0.02 else 4)
        ring(q, 0.0, 0.020, 0.112, 0.0045, "wg_red", "wg_white", 6, 48)
        ring(q, 0.0, 0.020, 0.102, 0.0016, "wg_red", "wg_white", 8, 48)
        slice_print(lib_shift(q, 0.0, 0.022), 0.150, 10)
        # Leiterbahnen vom Siegel zu den Ecken
        for m in (-1, 1):
            trace(q, [(m * 0.084, 0.094), (m * 0.118, 0.128), (m * 0.118, 0.158), (m * 0.146, 0.176)], "od_green", 6)
            trace(q, [(m * 0.104, 0.062), (m * 0.146, 0.104), (m * 0.146, 0.134), (m * 0.172, 0.152)], "od_green", 6)
            trace(q, [(m * 0.111, 0.032), (m * 0.156, 0.032), (m * 0.172, 0.048), (m * 0.172, 0.092)], "od_green", 6)
        # Dampflöcher
        for k in range(5):
            q.ink(circle(-0.028 + k * 0.014, 0.171, 0.0040, 12), "ink", 6)
        # Zum Ankreuzen
        for k in range(3):
            x, yy = -0.166, -0.104 - k * 0.024
            q.ink(rect(x, yy, 0.0150, 0.0150), "ink", 6, r=0.002)
            q.ink(rect(x, yy, 0.0112, 0.0112), "wg_white", 7, r=0.001)
            if k < 2:
                line(q, (x - 0.0050, yy + 0.0010), (x - 0.0010, yy - 0.0040), 0.0028, "wg_red", 8)
                line(q, (x - 0.0014, yy - 0.0040), (x + 0.0080, yy + 0.0090), 0.0028, "wg_red", 8)
    # Knick, an dem man den Deckel aufklappt
    with p.on("+z", (0, 0, W / 2)) as q:
        q.quads([(0, 0.0295, W * 0.86, 0.0012)], "wg_linen", 0.0004)


def lib_shift(q, x, y):
    """Zeichnet um (x, y) verschoben."""
    class Shift:
        def ink(self, poly, *a, **k):
            return q.ink([(u + x, v + y) for u, v in poly], *a, **k)
    return Shift()


def pizza():
    p = Model("pizza")
    # Unterteil aus Wellpappe, der Deckel greift darüber
    p.box((0, -0.0085, 0), (W - 0.014, H - 0.017, W - 0.014), "wg_card", 0.006, seg=2)
    p.box((0, 0.0135, 0), (W, 0.0410, W), "wg_paper", 0.007, seg=3)
    for name, at in (("+z", (0, 0, (W - 0.014) / 2)), ("-z", (0, 0, -(W - 0.014) / 2)), ("+x", ((W - 0.014) / 2, 0, 0)), ("-x", (-(W - 0.014) / 2, 0, 0))):
        with p.on(name, at) as q:                                             # Wellen an der Schnittkante
            q.quads([(-0.196 + k * 0.0140, -0.0205, 0.0060, 0.0130) for k in range(29)], "wg_plank_c", 0.0006)
    for name, at in (("+z", (0, 0, W / 2)), ("-z", (0, 0, -W / 2)), ("+x", (W / 2, 0, 0)), ("-x", (-W / 2, 0, 0))):
        with p.on(name, at) as q:                                             # Trikolore rundum
            q.quads([(-0.176, 0.0135, 0.050, 0.020)], "od_green", 0.0004)
            q.quads([(0.176, 0.0135, 0.050, 0.020)], "wg_red", 0.0004)
    for m in (-1, 1):
        with p.on("+x" if m > 0 else "-x", (m * W / 2, 0.0135, 0)) as q:
            tech.arrow_up(q, -0.045, 0.0, 0.022)
            tech.arrow_up(q, -0.022, 0.0, 0.022)
            tech.sticker(q, 0.055, 0.0, 0.080, 0.028)
    # Etikett mit Hausnummer: das Spiel schreibt darauf
    for name, at in (("+z", (0, 0.0135, W / 2)), ("-z", (0, 0.0135, -W / 2))):
        with p.on(name, at) as q:
            q.ink(rect(0, 0, 0.272, 0.032), "ink", 1, r=0.004)
            q.ink(rect(0, 0, 0.266, 0.027), "wg_white", 2, r=0.003)
    for m in (-1, 1):                                                         # Laschen vorn
        p.box((m * 0.150, -0.0095, -W / 2 + 0.004), (0.046, 0.018, 0.006), "wg_paper", 0.002, seg=1)
    lid(p)
    # Der Druck trägt auf dem Deckel auf: um die Hälfte tiefer, damit die Mitte in der Mitte bleibt
    bmesh.ops.translate(p.bm, vec=(0, -0.0034, 0), verts=p.bm.verts)
    p.build(40)


def topper():
    """Magnetschild fürs Dach: Leuchtkasten, darauf ein riesiges Stück Pizza."""
    p = Model("pizza_topper")
    p.box((0, 0.022, 0), (0.86, 0.030, 0.34), "wg_black", 0.012, seg=3)
    for x in (-0.36, 0.36):
        for z in (-0.12, 0.12):
            p.cyl((x, 0.006, z), 0.040, 0.012, "wg_iron", "y", seg=16, r=0.002)
    p.box((0, 0.150, 0), (0.80, 0.230, 0.20), "wg_red", 0.040, seg=4)
    for m in (-1, 1):
        p.box((m * 0.415, 0.150, 0), (0.035, 0.150, 0.130), "od_green", 0.012, seg=3)
        for k in range(3):                                                     # Kühlrippen, weil RackLord
            p.box((m * 0.436, 0.105 + k * 0.045, 0), (0.012, 0.020, 0.110), "wg_iron", 0.004, seg=1)
    with p.placed(lib_at(0, 0.415, 0)) as q:
        big_slice(q, 0.33)
    p.rod((0, 0.24, 0), (0, 0.30, 0), 0.022, "wg_iron", seg=12)
    p.tube([(0.34, 0.03, 0.12), (0.40, 0.012, 0.20), (0.41, 0.008, 0.30)], 0.007, "ink", seg=6)
    p.build(40)
    g = Model("pizza_glow", parent="pizza_topper")
    for name, z in (("+z", 0.100), ("-z", -0.100)):
        with g.on(name, (0, 0.150, z)) as q:
            q.plate(rect(0, 0, 0.700, 0.160), "shop_glow", 0.0, 0.006, r=0.030, seg=5)
    g.build(40)


def lib_at(x, y, z):
    return tech.Matrix.Translation((x, y, z))


def big_slice(p, t):
    """Plastisches Pizzastück, beidseitig belegt."""
    p.plate([(a * t, b * t) for a, b in [(-0.40, 0.34), (0.0, -0.50), (0.40, 0.34), (0.0, 0.42)]], "wg_yellow", -0.030, 0.030, r=0.012, seg=4)
    crust = [(-0.44, 0.32), (-0.40, 0.45), (-0.21, 0.52), (0.0, 0.545), (0.21, 0.52), (0.40, 0.45), (0.44, 0.32), (0.21, 0.375), (0.0, 0.39), (-0.21, 0.375)]
    p.plate([(a * t, b * t) for a, b in crust], "shop_bun", -0.046, 0.046, r=0.012, seg=3)
    for side in (1, -1):
        for a, b, r in ((-0.15, 0.19, 0.095), (0.16, 0.14, 0.095), (0.0, -0.15, 0.080)):
            p.cyl((a * t, b * t, side * 0.034), r * t, 0.012, "wg_red", "z", seg=16, r=0.003)
        for a, b in ((0.02, 0.29), (-0.06, 0.0), (0.09, -0.02)):
            p.box((a * t, b * t, side * 0.033), (0.026, 0.026, 0.010), "ink", 0.003, seg=1)
            for k in (-1, 0, 1):
                p.box((a * t, b * t + k * 0.008, side * 0.0325), (0.038, 0.003, 0.004), "wg_brass", 0.0, seg=1)


def desk():
    """Aufsteller auf der Theke: Klemmbrett auf Holzfuß, daneben die Tischklingel."""
    p = Model("pizza_desk")
    p.box((0, 0.012, 0), (0.30, 0.024, 0.120), "wg_oak", 0.007, seg=3)
    lean = tech.Matrix.Translation((0, 0.024, -0.010)) @ tech.Matrix.Rotation(-0.16, 4, "X")
    with p.placed(lean) as q:
        q.box((0, 0.105, -0.004), (0.250, 0.210, 0.010), "wg_plank_a", 0.004, seg=2)
        q.box((0, 0.100, 0.003), (0.226, 0.184, 0.0030), "wg_white", 0.001, seg=1)
        q.box((0, 0.198, 0.006), (0.090, 0.022, 0.014), "wg_steel", 0.004, seg=2)
        q.cyl((0, 0.206, 0.014), 0.007, 0.006, "wg_iron", "z", seg=12, r=0.001)
        with q.placed(tech.Matrix.Translation((0, 0.100, 0.0048))) as f:
            for k in range(4):
                f.quads([(0.030, -0.040 - 0.012 * k, 0.130 - 0.02 * k, 0.0014)], "wg_linen", 0.0002)
            slice_print(lib_shift(f, -0.080, -0.052), 0.060, 1)
    with p.placed(lib_at(0.112, 0.024, 0.030)) as q:                          # Klingel
        q.turned([(0.0, 0.0), (0.0, 0.034), (0.005, 0.034), (0.007, 0.031), (0.007, 0.0)], "wg_black", (0, 0, 0), "y", 22)
        q.turned([(0.008, 0.030), (0.016, 0.028), (0.024, 0.020), (0.029, 0.008), (0.030, 0.0)], "wg_brass", (0, 0, 0), "y", 22)
        q.cyl((0, 0.034, 0), 0.0050, 0.010, "wg_steel", "y", seg=10, r=0.001)
    p.build(40)


def pass_table():
    """Ausgabe: Schränkchen im Stil der Theke, Wärmelampe am Messingbogen, Leiste mit Bestellzetteln."""
    p = Model("pizza_pass")
    w, d, h = 0.92, 0.62, 0.97
    p.box((0, 0.05, 0), (w - 0.10, 0.10, d - 0.12), "ink", 0.004, seg=1)
    p.box((0, 0.505, 0), (w, 0.830, d - 0.04), "od_green", 0.025, seg=3)
    with p.on("+z", (0, 0.50, (d - 0.04) / 2)) as q:
        q.plate(rect(0, 0, 0.74, 0.62), "wg_paper", 0.0, 0.010, r=0.040, seg=4)
        for k in range(6):                                                    # Lüftungsschlitze: Hier wurde einmal ein Server ausgeliefert
            q.quads([(0.0, -0.250 + k * 0.022, 0.30, 0.009)], "wg_linen", 0.0110)
    with p.placed(lib_at(-0.0, 0.565, (d - 0.04) / 2 + 0.010)) as q:
        q.plate([(a * 0.40, b * 0.40) for a, b in [(-0.40, 0.34), (0.0, -0.50), (0.40, 0.34), (0.0, 0.42)]], "wg_yellow", 0.0, 0.012, r=0.010, seg=3)
        q.plate([(a * 0.40, b * 0.40) for a, b in [(-0.44, 0.32), (-0.40, 0.45), (-0.21, 0.52), (0.0, 0.545), (0.21, 0.52), (0.40, 0.45), (0.44, 0.32), (0.21, 0.375), (0.0, 0.39), (-0.21, 0.375)]], "shop_bun", 0.0, 0.024, r=0.010, seg=3)
        for a, b, r in ((-0.15, 0.19, 0.092), (0.16, 0.14, 0.092), (0.0, -0.15, 0.078)):
            q.cyl((a * 0.40, b * 0.40, 0.0140), r * 0.40, 0.010, "wg_red", "z", seg=16, r=0.002)
        for m in (-1, 1):                                                     # Räder: Das Stück fährt aus
            q.torus((m * 0.075, -0.205, 0.012), 0.030, 0.009, "ink", "z", 20, 8)
            q.cyl((m * 0.075, -0.205, 0.012), 0.010, 0.014, "wg_steel", "z", seg=10, r=0.002)
        for k in range(3):                                                    # Fahrtwind
            q.quads([(-0.255 - 0.012 * k, 0.05 - k * 0.055, 0.095 - 0.018 * k, 0.010)], "wg_red", 0.0012)
    p.box((0, h - 0.025, 0), (w + 0.04, 0.050, d), "wg_oak", 0.014, seg=3)
    p.box((-0.10, h + 0.004, 0.02), (0.56, 0.010, 0.50), "wg_steel", 0.003, seg=1)
    # Messingbogen mit Wärmelampe
    p.cyl((0.36, h + 0.010, -0.20), 0.045, 0.020, "wg_brass", "y", seg=18, r=0.004)
    p.tube([(0.36, h + 0.02, -0.20), (0.36, h + 0.72, -0.20), (0.30, h + 0.86, -0.17), (0.12, h + 0.92, -0.08), (-0.04, h + 0.89, 0.0), (-0.10, h + 0.80, 0.02)], 0.013, "wg_brass", seg=10)
    p.turned([(h + 0.60, 0.150), (h + 0.606, 0.154), (h + 0.66, 0.118), (h + 0.74, 0.052), (h + 0.80, 0.030), (h + 0.80, 0.0)], "wg_red", (-0.10, 0, 0.02), "y", 28)
    p.turned([(h + 0.612, 0.146), (h + 0.662, 0.110), (h + 0.735, 0.044), (h + 0.735, 0.0)], "wg_trim", (-0.10, 0, 0.02), "y", 28)
    # Zettelleiste an der Rückkante
    for m in (-1, 1):
        p.rod((m * 0.38 - 0.04, h, -0.27), (m * 0.38 - 0.04, h + 0.37, -0.27), 0.009, "wg_steel", seg=8)
    p.box((-0.04, h + 0.37, -0.262), (0.80, 0.030, 0.018), "wg_steel", 0.005, seg=2)
    for k in range(3):
        x = -0.31 + k * 0.235
        p.box((x, h + 0.268 - 0.004 * k, -0.2535), (0.200, 0.180, 0.0020), "wg_white", 0.0, seg=1)
        with p.on("+z", (x, h + 0.268 - 0.004 * k, -0.2525)) as q:
            q.quads([(0.0, -0.062 - 0.013 * j, 0.15 - 0.05 * j, 0.0040) for j in range(2)], "wg_linen", 0.0006)
        p.box((x, h + 0.355, -0.2500), (0.030, 0.026, 0.010), "wg_iron", 0.003, seg=1)
    # Aufkleber an der Seite, Kaugummi unter der Platte
    with p.on("-x", (-w / 2, 0.62, 0.05)) as q:
        ring(q, 0.0, 0.0, 0.060, 0.007, "wg_red", "wg_white", 1, 28)
        slice_print(lib_shift(q, 0.0, 0.002), 0.080, 3)
    p.cyl((0.30, h - 0.052, 0.24), 0.012, 0.008, "wg_pink", "y", seg=10, r=0.003)
    p.build(40)
    g = Model("pizza_lamp", parent="pizza_pass")
    ball(g, (-0.10, h + 0.655, 0.02), 0.052, "casino_glow")
    g.build(40)


def ball(p, at, r, mat, seg=18):
    p.turned([(-math.cos(math.pi * k / 8) * r, max(math.sin(math.pi * k / 8) * r, 0.0)) for k in range(9)], mat, at, "y", seg)


stage = lib.Stage("SWF_Pizza", "pizza.glb", "Pizza")
pizza()
topper()
desk()
pass_table()
tech.shelve(0.3)
result = stage.finish()
print("PIZZA", {k: v for k, v in result.items() if k != "parts"})
