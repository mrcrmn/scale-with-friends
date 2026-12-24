"""Baumarkt „DIY Bliss“: Werkzeug und Racks. Haus und Verkaufsraum → store_bliss.glb

    blender -b --factory-startup -P tools/blender/store_bliss.py [-- --preview <ordner> [bild …]]

Raumsystem wie store_blitzbyte.py: Ursprung am Boden in der Mitte der Fassade, innen −Z, Straße +Z.
Links die Werkzeugwand, hinten Rack-Bausätze, Säge und Holz, in der Mitte Farben, rechts Kasse und Imbiss.
"""

import importlib
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import swf_house as h

if __name__ == "__main__":
    importlib.reload(lib)
    importlib.reload(h)
import store_parts as s
import store_house as house
import store_crew as crew

if __name__ == "__main__":
    importlib.reload(s)
    importlib.reload(house)
    importlib.reload(crew)
import store_preview
from mathutils import Matrix
from store_parts import FLOOR, note
from swf_house import SOFT, at, disc, frame, plain, plate, poly, put, quad, rect, sheet, soft, turned

OUT, DEEP, HIGH = 18.0, 18.0, 6.8
HX, Z0, Z1, CEIL = 9.8, -0.22, -13.4, 5.4
WINDOWS = [(-9.2, -1.8, 0.5, 2.9), (1.8, 9.2, 0.5, 2.9)]
BAY = 1.32
BAYS = [-2.25 - BAY * i for i in range(8)]     # z je Feld der Werkzeugwand (links)
KIT = (-5.75, 3.0)                             # x, Breite des Regals mit den Rack-Bausätzen (hinten)
TILL = (5.3, -3.6)
SHOW = (-3.1, -3.7)
PAINT = (0.9, -7.6, 4.4, 1.1, 1.62)            # x, z, Länge, Tiefe, Höhe
TUB = (-4.6, -7.7)
GATES = (0.98, -1.55)
PANELS = [(x, z) for z in (-2.6, -6.6, -10.8) for x in (-6.4, 0.0, 6.4)]
ORANGE = "ind_orange"


def build():
    s.start()
    places()
    decals()
    house.part("Room", room)
    p = lib.Part("Inside")
    inside(p)
    s.finish(p)
    house.part("Lamps", lamps)
    house.part("Hat", crew.hard_hat)
    house.part("Apron", crew.builder)


def places():
    s.hull(HX, Z0, Z1, CEIL, OUT, DEEP, HIGH)
    for z in BAYS:
        s.bay(-HX, z, math.pi * 0.5, BAY - 0.14, 0.891, 0.40, 0.10, 0.50, 2.2, (1.452, 0.20))
    s.bay(KIT[0], Z1, 0.0, KIT[1] - 0.12, 0.366, 0.95, 0.14, 0.88, 1.9)
    s.solid(-HX + 0.27, 0.0, (BAYS[0] + BAYS[-1]) * 0.5, 0.54, 0.89, BAY * 8 + 0.1)
    s.solid(-HX + 0.18, 1.35, (BAYS[0] + BAYS[-1]) * 0.5, 0.36, 1.1, BAY * 8 + 0.1)
    s.solid(KIT[0], 0.0, Z1 + 0.49, KIT[1] + 0.1, 2.7, 0.98)
    x, z = TILL
    s.spot("till", x, 0.0, z, -math.pi * 0.5, 2.5, 0.80)
    s.spot("clerk", x + 1.05, 0.0, z, -math.pi * 0.5, 0.75)
    s.spot("gate_0", -GATES[0], 0.0, GATES[1], math.pi * 0.5)
    s.spot("gate_1", GATES[0], 0.0, GATES[1], math.pi * 0.5)
    s.spot("show", SHOW[0], 0.80, SHOW[1])
    for i, (lx, lz, power) in enumerate(((-6.0, -3.6, 1.5), (4.8, -3.4, 1.5), (-5.6, -9.8, 1.5), (4.4, -9.8, 1.5))):
        s.spot("lamp_%d" % i, lx, 4.0, lz, 0.0, power, 7.5)
    for i, lx in enumerate((-13.6, -10.6, 10.8, 14.6)):
        s.spot("porch_%d" % i, lx, 4.12, 0.36)
    s.solid(x, 0.0, z, 0.76, 0.99, 2.5)
    s.round_solid(x + 1.05, 0.0, z, 0.50, 1.7)
    s.round_solid(SHOW[0], 0.0, SHOW[1], 0.56, 0.80)
    px, pz, length, deep, high = PAINT
    s.solid(px, 0.0, pz, length + 0.1, high, deep)
    s.solid(TUB[0], 0.0, TUB[1], 1.95, 0.72, 0.95, 0.25)
    for m in (-1, 1):
        s.solid(m * 5.55, 0.0, -0.80, 7.2, 0.46, 1.0)
        s.solid(m * GATES[0], 0.0, GATES[1], 0.10, 1.50, 0.50)
    s.solid(3.05, 0.0, -2.35, 1.9, 1.0, 0.62)                                # Einkaufswagen
    s.solid(8.75, 0.0, -7.2, 1.7, 1.15, 2.6)                                # Imbiss
    s.round_solid(6.75, 0.0, -7.9, 0.36, 1.1)
    s.solid(HX - 0.45, 0.0, -11.2, 0.9, 2.4, 4.0)                           # Holzregal
    s.solid(3.0, 0.0, -12.45, 2.5, 1.0, 1.35)                               # Säge
    s.solid(6.45, 0.0, -11.4, 1.25, 1.1, 2.3, 0.35)                         # Gabelstapler
    s.solid(5.85, 0.0, -9.75, 1.25, 0.95, 1.05, 0.35)                       # Zementpalette davor
    s.solid(-2.55, 0.0, -12.75, 0.95, 2.1, 1.0)                             # fertiges Rack
    s.solid(0.15, 0.0, -12.95, 1.1, 1.35, 0.80)                             # Farbmischer


def decals():
    left, right, back, front = math.pi * 0.5, -math.pi * 0.5, 0.0, math.pi
    s.on_floor("shop_tools", 0.0, -3.0, 1.5, 1.5, 0.0)
    for i, z in enumerate((-4.6, -6.0, -9.8, -11.2)):
        s.on_floor("shop_arrow", -7.6, z, 0.60, 0.60, 0.0, 0.85)
    for i, z in enumerate((-3.2, -4.1)):
        s.on_floor("shop_wait", 4.40, z, 0.54, 0.54, right + 0.05 * i)
    s.on_floor("shop_sawdust", 3.0, -11.2, 2.6, 1.9, 0.2)
    s.on_floor("shop_sawdust", 1.75, -12.1, 1.5, 1.5, 1.4, 0.9)
    s.on_floor("shop_sawdust", 8.2, -9.0, 1.2, 1.0, 2.2, 0.7)
    for k in range(4):                                                      # Gefahrenzone um die Säge
        s.on_floor("shop_hazard", 2.05 + k * 0.72, -11.05 + 0.42, 0.72, 0.14)
    s.on_floor("shop_paint_blue", -1.35, -6.35, 1.3, 1.3, 0.4)
    s.on_floor("shop_paint_yellow", 2.55, -8.75, 1.1, 1.1, 1.9)
    s.on_floor("shop_paint_yellow", 0.25, -11.95, 0.8, 0.8, 0.7)
    s.on_floor("shop_steps_paint", -0.55, -5.05, 0.90, 1.8, 0.5)
    s.on_floor("shop_steps_paint", 0.35, -4.10, 0.90, 1.8, 0.8, 0.5)
    s.on_floor("splat", -4.15, -6.55, 0.9, 0.8, 0.3, 0.5)
    s.on_floor("shop_wet_floor", -3.45, -6.35, 0.55, 0.55, 0.25)
    s.on_floor("tyre", 4.95, -8.15, 0.7, 2.0, 0.35, 0.7)
    s.on_floor("tyre", 5.75, -7.85, 0.7, 2.0, 0.35, 0.7)
    s.on_floor("oil", 6.85, -9.95, 0.8, 0.7, 0.9, 0.8)
    s.on_floor("shop_sale_floor", -3.1, -5.15, 0.85, 0.85, -0.15)
    s.on_floor("shop_tape_x", -6.55, -7.6, 0.50, 0.50, 0.2)
    s.on_floor("shop_duct", -2.45, -11.6, 1.7, 0.14, 0.4)
    s.on_floor("shop_sauce", 7.35, -6.25, 0.35, 0.35, 0.7)
    s.on_floor("shop_gum", 2.15, -4.25, 0.40, 0.40, 1.2)
    s.on_floor("chips", 7.45, -8.35, 0.7, 0.7, 0.4, 0.8)
    s.on_floor("shop_tape_corner", -4.15, -12.15, 0.45, 0.45, 0.0)
    s.on_floor("shop_tape_corner", -7.35, -12.15, 0.45, 0.45, math.pi * 0.5)
    for x, z, w, t in ((0.2, -1.3, 1.7, 0.2), (-7.9, -3.2, 2.0, 0.4), (-7.9, -8.6, 2.1, 1.5), (-1.7, -9.6, 2.2, 0.9), (2.4, -5.2, 2.0, 2.0), (3.9, -10.0, 2.1, 1.1), (-5.6, -11.6, 2.0, 0.1), (4.0, -3.7, 1.7, 1.5)):
        s.on_floor("scuff", x, z, w, w * 0.8, t, 0.65)
    # Theke, Regale, Wände
    x, z = TILL
    s.on_wall("sticker_bolt", x - 0.325, 0.34, z + 0.98, right, 0.13, 0.13, -0.3)
    s.on_wall("shop_qr", x - 0.325, 0.62, z + 0.86, right, 0.22, 0.22, 0.05)
    s.on_wall("shop_paint_blue", x - 0.325, 0.55, z - 0.85, right, 0.42, 0.42, 0.8, 0.9)
    s.on_floor("shop_coffee", x - 0.08, z - 1.02, 0.18, 0.18, 0.5, 0.9, 0.992)
    for i, (bz, key, w, t) in enumerate(((BAYS[0], "sticker_rocket", 0.13, 0.2), (BAYS[2], "shop_fragile", 0.15, -0.1), (BAYS[4], "shop_smile", 0.13, 0.3), (BAYS[6], "shop_barcode", 0.22, 0.0), (BAYS[7], "shop_hands", 0.24, 0.4))):
        s.on_wall(key, -HX + 0.522, 0.30 + 0.12 * (i % 2), bz - 0.30, left, w, w * (0.5 if key == "shop_barcode" else 1.0), t)
    s.on_wall("shop_hands", 1.55, 1.35, Z1, back, 0.46, 0.46, 0.3, 0.85)
    s.on_wall("shop_paint_yellow", -0.95, 1.65, Z1, back, 0.95, 0.95, 1.0, 0.95)
    s.on_wall("shop_paint_blue", 0.95, 2.05, Z1, back, 0.75, 0.75, 2.2, 0.95)
    s.on_wall("shop_sawdust", 4.45, 0.75, Z1, back, 1.3, 1.0, 0.0, 0.6)
    s.on_wall("tally", 4.85, 1.85, Z1, back, 0.60, 0.42, 0.04, 0.85)
    s.on_wall("crack", -8.7, 3.55, Z1, back, 1.5, 1.2, 0.3, 0.55)
    s.on_wall("crack", HX, 3.4, -5.0, right, 1.4, 1.1, 1.7, 0.5)
    s.on_wall("web", -HX, 5.0, -13.05, left, 0.7, 0.7, 0.0, 0.7)
    s.on_wall("web", HX, 5.0, -0.62, right, 0.7, 0.7, 0.0, 0.7)
    s.on_wall("drips", HX, 3.0, -3.0, right, 0.8, 1.0, 0.0, 0.4)
    s.on_wall("scuff", HX, 0.55, -4.6, right, 1.6, 0.8, 0.2, 0.7)
    s.on_wall("scuff", 7.6, 0.60, Z1, back, 1.6, 0.8, 0.1, 0.7)
    s.on_wall("shop_no_lick", -1.32, 1.42, Z0, front, 0.26, 0.26)
    s.on_wall("shop_sale", 1.34, 1.70, Z0, front, 0.44, 0.44, 0.12)


# --- Hülle ----------------------------------------------------------------------------------------

def room(p):
    s.room_shell(p, HX, Z0, Z1, CEIL, [*WINDOWS, s.DOOR], wall="gate", band=ORANGE, band_y=1.15, floor="floor", cover=None, rail="hall_navy", foot="wg_iron")
    # Trapezblech-Decke
    line = [(x, CEIL - z * 0.9) for x, z in h.rib_line(-HX, HX, 0.7, 0.09)]
    sheet(p, line, Z1, Z0, "sheet", "z", (0, -1, 0))
    for k in range(4):                                                      # Fachwerkträger
        z = -1.7 - k * 3.4
        for y in (CEIL - 0.16, CEIL - 0.68):
            plain(p, (0, y, z), (HX * 2, 0.09, 0.09), ORANGE)
        n = 20
        for i in range(n):
            x = -HX + (i + 0.5) * HX * 2 / n
            up = i % 2 == 0
            p.rod((x - HX / n, CEIL - (0.64 if up else 0.20), z), (x + HX / n, CEIL - (0.20 if up else 0.64), z), 0.022, ORANGE, seg=5, r=0.0)
    for x in (-3.3, 3.3):                                                   # Lüftungsrohr mit Auslässen
        p.cyl((x, CEIL - 1.02, (Z0 + Z1) * 0.5), 0.24, Z0 - Z1 - 0.02, "steel", "z", seg=14, r=0.0)
        for k in range(6):
            z = -1.6 - k * 2.2
            turned(p, [(0.250, -0.03), (0.262, -0.02), (0.262, 0.02), (0.250, 0.03)], "sheet", (x, CEIL - 1.02, z), 14, "z")
            if z - 1.0 > Z1:
                plain(p, (x, CEIL - 1.262, z - 0.9), (0.30, 0.02, 0.20), "ink", "xXyzZ")
    soft(p, (0, FLOOR + 0.010, -1.05), (2.0, 0.020, 1.05), "wg_iron", 0.005)
    for k in range(10):
        plain(p, (0, FLOOR + 0.0215, -0.60 - k * 0.10), (1.86, 0.003, 0.035), "frame", "Yz")
    for a, b, y0, _y1 in WINDOWS:
        soft(p, ((a + b) * 0.5, y0 - 0.012, Z0 - 0.02), (b - a + 0.10, 0.04, 0.10), "white", 0.01)
    # Gemalte Gänge auf dem Estrich
    for x0, x1, z0, z1 in ((-8.75, -8.67, -12.0, -1.7), (-6.4, -6.32, -12.0, -1.7), (-6.32, 4.2, -9.72, -9.64)):
        sheet(p, [(z0, FLOOR + 0.003), (z1, FLOOR + 0.003)], x0, x1, "sig_yellow", "x", (0, 1, 0))


# --- Einrichtung ----------------------------------------------------------------------------------

TIERS = ((ORANGE, "HOBBY"), ("hall_blue", "PRO"), ("hall_red", "INDUSTRIAL"))


def tier(i):
    return 0 if i < 3 else 1 if i < 6 else 2


def inside(p):
    for i, z in enumerate(BAYS):
        put(p, at(-HX, FLOOR, z, math.pi * 0.5), tool_bay, BAY, i)
        note("bay_%d" % i, -HX + 0.402, FLOOR + 2.40, z, math.pi * 0.5, BAY - 0.20, 0.12)
        s.price_card(p, "tag_%d" % i, -HX, z, math.pi * 0.5, 0.765, 0.565, 0.56, 0.17)
    for i, z in ((0, BAYS[1]), (1, BAYS[4]), (2, (BAYS[6] + BAYS[7]) * 0.5)):          # Fahnen über den drei Klassen
        put(p, at(-HX + 0.62, 3.25, z, math.pi * 0.5), plate, rect(-1.2, 1.2, -0.26, 0.26), -0.02, 0.02, TIERS[i][0], 0.05, bevel=0.006)
        for m in (-1, 1):
            p.rod((-HX + 0.62, 3.50, z + m * 0.95), (-HX + 0.62, CEIL - 0.68, z + m * 0.95), 0.008, "steel", seg=5, r=0.0)
        note("hang_tier_%s" % "abc"[i], -HX + 0.6415, 3.25, z, math.pi * 0.5, 2.1, 0.36)
    put(p, at(KIT[0], FLOOR, Z1), s.heavy_rack, KIT[1], 1)
    s.price_card(p, "tag_8", KIT[0], Z1, 0.0, 0.215, 0.955, 0.72, 0.20)
    plate(p, rect(KIT[0] - 1.30, KIT[0] + 1.30, FLOOR + 1.36, FLOOR + 1.56), Z1 + 0.950, Z1 + 0.966, "hall_navy", 0.02)
    note("bay_8", KIT[0], FLOOR + 1.46, Z1 + 0.9675, 0.0, 2.4, 0.14)
    put(p, at(KIT[0], FLOOR + 1.465, Z1 + 0.5), upper_stock)
    put(p, at(-2.55, FLOOR, -12.75), finished_rack)
    note("finished", -2.55, FLOOR + 2.20, -12.235, 0.0, 0.84, 0.17)
    stump(p)
    put(p, at(PAINT[0], FLOOR, PAINT[1]), paint_shelf, PAINT[2], PAINT[3], PAINT[4])
    for k, yaw in ((0, 0.0), (1, math.pi)):
        note("paint_%d" % k, PAINT[0], FLOOR + PAINT[4] + 0.16, PAINT[1] + (0.0135 if k == 0 else -0.0135), yaw, 1.9, 0.19)
    put(p, at(TUB[0], FLOOR, TUB[1], 0.25), bathtub)
    note("tub", TUB[0] + 0.482 * math.sin(0.25), FLOOR + 0.30, TUB[1] + 0.482 * math.cos(0.25), 0.25, 0.84, 0.22)
    till(p)
    put(p, at(8.75, FLOOR, -7.2, -math.pi * 0.5), wurst_stand)
    note("wurst", 8.75 - 0.862, FLOOR + 2.33, -7.2, -math.pi * 0.5, 2.3, 0.24)
    note("wurst_menu", 8.75 - 0.866, FLOOR + 0.58, -7.2, -math.pi * 0.5, 1.10, 0.42)
    put(p, at(HX, FLOOR, -11.2, -math.pi * 0.5), lumber, 4.0)
    note("lumber", HX - 0.935, FLOOR + 2.58, -11.2, -math.pi * 0.5, 2.5, 0.22)
    put(p, at(3.0, FLOOR, -12.45), saw)
    note("saw", 3.0, FLOOR + 2.15, Z1 + 0.0105, 0.0, 1.9, 0.44)
    plate(p, rect(1.95, 4.05, FLOOR + 1.90, FLOOR + 2.40), Z1, Z1 + 0.009, "sig_yellow", 0.03)
    put(p, at(6.45, FLOOR, -11.4, 0.35), forklift)
    put(p, at(5.85, FLOOR, -9.75, 0.35), cement)
    note("cement", 5.85 + 0.455 * math.sin(0.35), FLOOR + 0.80, -9.75 + 0.455 * math.cos(0.35), 0.35, 0.52, 0.18)
    put(p, at(0.15, FLOOR, -12.95), paint_mixer)
    note("mixer", 0.15, FLOOR + 1.17, -12.95 + 0.332, 0.0, 0.80, 0.18)
    front_windows(p)
    put(p, at(3.05, FLOOR, -2.35, math.pi * 0.5), carts, 5)
    signs(p)


def tool_bay(p, w, i):
    hw = w * 0.5
    mat = TIERS[tier(i)][0]
    plain(p, (0, 0.05, 0.22), (w, 0.10, 0.42), "wg_iron", "xXZ")
    soft(p, (0, 0.47, 0.25), (w - 0.006, 0.74, 0.50), mat, 0.012)
    for r in range(3):                                                      # Schubladen
        y = 0.215 + r * 0.205
        plate(p, rect(-hw + 0.035, hw - 0.035, y - 0.088, y + 0.088), 0.498, 0.512, "wg_iron", 0.010, bevel=0.005)
        p.rod((-0.20, y + 0.045, 0.528), (0.20, y + 0.045, 0.528), 0.010, "steel", seg=6, r=0.0)
    soft(p, (0, 0.865, 0.28), (w, 0.05, 0.56), "wood", 0.010)
    for x in (-hw + 0.03, hw - 0.03):                                       # Rand des Fachs
        plain(p, (x, 0.915, 0.29), (0.02, 0.05, 0.52), "steel", "xXYZ")
    plain(p, (0, 0.905, 0.545), (w - 0.06, 0.032, 0.014), "steel", "YzZ")
    quad(p, -hw, hw, 0.89, 2.30, 0.014, "peg")
    for a in range(8):
        for b in range(8):
            plain(p, (-hw + 0.11 + a * (w - 0.22) / 7, 1.02 + b * 0.165, 0.0155), (0.014, 0.014, 0.002), "engine", "Z")
    soft(p, (0, 1.430, 0.20), (w - 0.24, 0.032, 0.32), "white", 0.006)
    plain(p, (0, 1.409, 0.335), (w - 0.34, 0.010, 0.022), "lamp", "xXyzZ")
    # Werkzeug mit aufgemalten Schatten; eins fehlt immer
    for k in range(5):
        x = -hw + 0.17 + k * (w - 0.34) / 4
        put(p, at(x, 1.99, 0.018), hung_tool, (k + i * 2) % 6, (k + i) % 5 != 2)
    for m in (-1, 1):
        soft(p, (m * (hw - 0.012), 1.62, 0.17), (0.022, 1.46, 0.32), "wg_iron", 0.004)
    soft(p, (0, 2.40, 0.20), (w, 0.19, 0.40), mat, 0.012)
    plain(p, (0, 2.302, 0.33), (w - 0.12, 0.010, 0.03), "lamp", "xXyzZ")


def hung_tool(p, kind, there):
    """Werkzeug an der Lochwand; die Silhouette bleibt, auch wenn es fehlt."""
    shapes = {
        0: [([(-0.018, -0.17), (0.018, -0.17), (0.014, 0.09), (-0.014, 0.09)], "wg_pine"), ([(-0.075, 0.09), (0.060, 0.085), (0.060, 0.14), (-0.040, 0.145), (-0.085, 0.115)], "steel")],
        1: [([(-0.022, -0.17), (0.022, -0.17), (0.022, -0.04), (-0.022, -0.04)], "wg_red"), ([(-0.007, -0.04), (0.007, -0.04), (0.007, 0.13), (-0.007, 0.13)], "steel")],
        2: [([(-0.05, -0.17), (-0.025, -0.17), (0.0, 0.02), (-0.018, 0.03)], "wg_blue"), ([(0.025, -0.17), (0.05, -0.17), (0.018, 0.03), (0.002, 0.02)], "wg_blue"), ([(-0.028, 0.032), (0.028, 0.032), (0.010, 0.13), (-0.010, 0.13)], "steel")],
        3: [([(-0.06, 0.06), (0.06, 0.06), (0.05, 0.14), (-0.05, 0.14)], "wg_pine"), ([(-0.055, 0.055), (0.055, 0.055), (0.012, -0.18), (-0.010, -0.18)], "wg_steel")],
        4: [([(-0.03, -0.18), (0.03, -0.18), (0.03, 0.14), (-0.03, 0.14)], "wg_yellow"), ],
        5: [([(-0.012, -0.10), (0.012, -0.10), (0.012, 0.08), (-0.012, 0.08)], "steel"), ([(-0.040, 0.09), (-0.012, 0.075), (0.012, 0.075), (0.040, 0.09), (0.030, 0.14), (0.012, 0.115), (-0.012, 0.115), (-0.030, 0.14)], "steel"),
            ([(-0.030, -0.17), (0.030, -0.17), (0.034, -0.12), (0.012, -0.095), (-0.012, -0.095), (-0.034, -0.12)], "steel")],
    }[kind]
    for pts, _m in shapes:
        cx, cy = sum(q[0] for q in pts) / len(pts), sum(q[1] for q in pts) / len(pts)
        poly(p, [(cx + (x - cx) * 1.0 + math.copysign(0.010, x - cx), cy + (y - cy) + math.copysign(0.010, y - cy)) for x, y in pts], 0.0, "hall_navy")
    if there:
        for k, (pts, m) in enumerate(shapes):
            plate(p, pts, 0.006 + 0.003 * k, 0.026 + 0.004 * k, m, bevel=0.004)
        if kind == 4:                                                       # Wasserwaage
            for y in (-0.11, 0.0, 0.09):
                plain(p, (0, y, 0.0275), (0.034, 0.020, 0.003), "home_neon_green", "Z")


def upper_stock(p):
    """Kartons mit Rack-Bausätzen auf den oberen Böden, eingeschweißt."""
    for y, n in ((0.0, 3), (0.86, 2)):
        for k in range(n):
            for m in (-1, 1):
                xf = at(m * 0.70, y + k * 0.215, 0.0, 0.03 * math.sin(k * 2.3 + m))
                put(p, xf, soft, (0, 0.10, 0), (1.28, 0.20, 0.60), "card", 0.006)
                put(p, xf, plain, (0.35, 0.10, 0), (0.06, 0.204, 0.604), "tape", "YzZ")
                put(p, xf, quad, -0.50, -0.05, 0.05, 0.15, 0.3015, "white")
                put(p, xf, quad, -0.47, -0.18, 0.09, 0.12, 0.3025, "ink")


def finished_rack(p):
    """Fertig aufgebautes Rack als Muster, hier und da fehlt eine Schraube; oben ein Schild."""
    for x in (-0.36, 0.36):
        for z in (-0.40, 0.40):
            soft(p, (x, 1.0, z), (0.07, 2.0, 0.07), "rack_dark", 0.008)
            for k in range(14):
                plain(p, (x, 0.16 + k * 0.13, z + 0.0355 * (1 if z > 0 else -1)), (0.020, 0.030, 0.002), "engine", "Z" if z > 0 else "z")
    for y in (0.05, 1.96):
        soft(p, (0, y, 0), (0.80, 0.08, 0.88), "rack_dark", 0.012)
    for y, m in ((0.45, "wood"), (0.95, "steel"), (1.45, "wood")):
        soft(p, (0, y, 0), (0.68, 0.030, 0.78), m, 0.005)
    put(p, at(0.05, 0.965, 0.05, 0.3), gnome, 0.62)
    put(p, at(-0.10, 1.465, 0.10, 0.0), h.puff, (0, 0.12, 0), 0.13, "home_leaf", 2, 0.9)
    turned(p, [(0.0, 0.0), (0.07, 0.0), (0.10, 0.10), (0.0, 0.10)], "wg_terra", (-0.10, 1.465, 0.10), 12)
    for k in range(3):
        s.with_ring(p, (0.10 - 0.02 * k, 0.485 + 0.03 * k, 0.05), (0.1 * k, 0, 0.12), 0.16, 0.014, ("wg_blue", ORANGE, "wg_yellow")[k])
    plate(p, rect(-0.47, 0.47, 2.08, 2.32), 0.500, 0.514, "sig_yellow", 0.02)
    for m in (-1, 1):
        p.rod((m * 0.36, 1.98, 0.40), (m * 0.36, 2.10, 0.505), 0.010, "steel", seg=5, r=0.0)


def gnome(p, t=1.0):
    """Gartenzwerg mit Laptop; t = Größe."""
    q = lib.Part("tmp")
    turned(q, [(0.0, 0.0), (0.12, 0.0), (0.135, 0.10), (0.11, 0.24), (0.07, 0.30), (0.0, 0.31)], "wg_blue", (0, 0, 0), 14)
    turned(q, [(0.137, 0.105), (0.132, 0.135)], "wg_walnut", (0, 0, 0), 14)
    for m in (-1, 1):
        q.merge(lib.ball(0.052), "wg_iron", Matrix.Translation((m * 0.06, 0.03, 0.09)) @ Matrix.Diagonal((1, 0.7, 1.4, 1)))
        q.tube([(m * 0.105, 0.24, 0.0), (m * 0.14, 0.18, 0.06), (m * 0.07, 0.17, 0.14)], 0.028, "wg_blue", seg=7)
        q.merge(lib.ball(0.030), "home_skin", Matrix.Translation((m * 0.06, 0.17, 0.15)))
    q.merge(lib.ball(0.085), "home_skin", Matrix.Translation((0, 0.36, 0.01)))
    q.merge(lib.ball(0.022), "wg_pink", Matrix.Translation((0, 0.36, 0.098)))
    for m in (-1, 1):
        q.merge(lib.ball(0.011), "ink", Matrix.Translation((m * 0.032, 0.385, 0.082)))
    poly_beard = [(-0.075, 0.345), (0.075, 0.345), (0.055, 0.25), (0.0, 0.19), (-0.055, 0.25)]
    plate(q, poly_beard, 0.055, 0.100, "wg_white", 0.02, bevel=0.012)
    turned(q, [(0.098, 0.395), (0.095, 0.42), (0.055, 0.53), (0.012, 0.64), (0.0, 0.645)], "wg_red", (0, 0, 0), 14)
    q.box((0, 0.165, 0.175), (0.15, 0.010, 0.10), "steel", 0.003, rot=(0.15, 0, 0), seg=1)
    q.box((0, 0.215, 0.225), (0.15, 0.095, 0.008), "wg_iron", 0.003, rot=(0.35, 0, 0), seg=1)
    import bmesh
    bmesh.ops.scale(q.bm, vec=(t, t, t), verts=q.bm.verts)
    h._absorb(p, q.bm)


def stump(p):
    """Baumstumpf mit Drehteller für das Werkzeug des Monats."""
    x, z = SHOW
    prof = [(0.0, 0.0), (0.60, 0.0), (0.54, 0.10), (0.49, 0.34), (0.47, 0.72), (0.455, 0.755)]
    turned(p, prof, "bark", (x, FLOOR, z), 18)
    for k in range(5):
        r = (0.455, 0.36, 0.27, 0.18, 0.09, 0.0)
        turned(p, [(r[k], 0.755 + 0.002 * k), (r[k + 1], 0.755 + 0.002 * (k + 1))], ("wg_pine", "wg_oak")[k % 2], (x, FLOOR, z), 18)
    for k in range(5):
        a = k * math.tau / 5 + 0.3
        p.rod((x + 0.42 * math.cos(a), FLOOR + 0.16, z + 0.42 * math.sin(a)), (x + 0.78 * math.cos(a), FLOOR + 0.02, z + 0.78 * math.sin(a)), 0.075, "bark", seg=7, r=0.0)
    turned(p, [(0.38, 0.768), (0.40, 0.772), (0.40, 0.792), (0.0, 0.796)], "steel", (x, FLOOR, z), 26)
    p.rod((x + 0.30, FLOOR + 0.76, z + 0.36), (x + 0.42, FLOOR + 1.22, z + 0.42), 0.018, "wg_pine", seg=7, r=0.0)       # vergessene Axt
    put(p, at(x + 0.285, FLOOR + 0.80, z + 0.355, 0.7, 0, -0.25), plate, [(-0.11, -0.05), (0.03, -0.035), (0.03, 0.035), (-0.11, 0.06)], -0.014, 0.014, "steel", bevel=0.006)
    put(p, at(x, FLOOR + 0.46, z + 0.505, 0, -0.06), plate, rect(-0.29, 0.29, -0.10, 0.10), 0.0, 0.016, "wg_pine", 0.02)
    note("show", x, FLOOR + 0.4612, z + 0.5225, 0.0, 0.52, 0.16, -0.06)


RAINBOW = ("wg_red", ORANGE, "wg_yellow", "wg_green", "hall_teal", "hall_blue", "home_beet", "hall_pink")


def paint_can(p, x, y, z, mat, t=0.19, r=0.082):
    turned(p, [(0.0, 0.0), (r, 0.0), (r, t), (r * 0.93, t + 0.006), (0.0, t)], "wg_steel", (x, y, z), 12)
    turned(p, [(r + 0.0015, t * 0.14), (r + 0.0015, t * 0.84)], mat, (x, y, z), 12)


def paint_shelf(p, length, deep, high):
    """Farbregal, von beiden Seiten: Dosen im Regenbogen, oben Bürsten und Rollen."""
    soft(p, (0, 0.06, 0), (length, 0.12, deep), "wg_iron", 0.012)
    plain(p, (0, high * 0.5 + 0.06, 0), (length - 0.02, high - 0.12, 0.03), "peg", "xXYzZ")
    for m in (-1, 1):
        soft(p, (m * (length * 0.5 + 0.012), high * 0.5, 0), (0.03, high, deep * 0.9), ORANGE, 0.010)
        for k in range(4):                                                  # Farbstreifen an der Stirnseite
            plate(p, [(-0.40, 0.30 + k * 0.26), (0.40, 0.42 + k * 0.26), (0.40, 0.55 + k * 0.26), (-0.40, 0.43 + k * 0.26)], m * (length * 0.5 + 0.028) - 0.003, m * (length * 0.5 + 0.028) + 0.003, RAINBOW[k * 2], plane="zy")
    n = int(length / 0.215)
    for side in (-1, 1):
        for r, y in enumerate((0.125, 0.51, 0.89, 1.25)):
            d = deep * 0.5 - 0.02 - 0.05 * r
            if r:
                soft(p, (0, y - 0.014, side * (d * 0.5 + 0.01)), (length - 0.05, 0.024, d - 0.02), "white", 0.005)
                put(p, at(0, 0, 0, 0 if side > 0 else math.pi), s.price_rail, length - 0.06, y - 0.020, d)
            for k in range(n):
                x = -length * 0.5 + 0.16 + k * (length - 0.32) / (n - 1)
                mat = RAINBOW[int((k / n) * 8 + r * 0.6) % 8]
                if r == 3:
                    if k % 2 == 0:
                        p.cyl((x, y + 0.05, side * (d - 0.14)), 0.042, 0.19, "wg_linen", "z", seg=9, r=0.008)
                        p.rod((x, y + 0.05, side * (d - 0.04)), (x, y + 0.05, side * (d + 0.03)), 0.012, mat, seg=6, r=0.0)
                    else:
                        paint_can(p, x, y, side * (d - 0.12), mat, 0.12, 0.055)
                elif (k * 7 + r * 3) % 11 == 0:
                    continue                                                # Lücke: hat jemand mitgenommen
                else:
                    paint_can(p, x, y, side * (d - 0.11), mat)
                    if r < 2 and (k + r) % 2:
                        paint_can(p, x, y, side * (d - 0.30), RAINBOW[(k + 3) % 8])
                    if r == 0 and k % 3:
                        paint_can(p, x, y + 0.198, side * (d - 0.12), mat, 0.15, 0.07)
    put(p, at(0, high + 0.16, 0), plate, rect(-1.0, 1.0, -0.125, 0.125), -0.012, 0.012, "hall_navy", 0.03, bevel=0.004)
    for m in (-1, 1):
        p.rod((m * 0.8, high - 0.02, 0), (m * 0.8, high + 0.06, 0), 0.010, "steel", seg=5, r=0.0)
    paint_can(p, 1.62, high, 0.02, "wg_yellow", 0.24, 0.10)


def bathtub(p):
    """Badewanne mit Löwenfüßen: Tauchkühlung für zu Hause, samt Server und Quietscheente."""
    outline = [(0.88 * math.copysign(abs(math.cos(a)) ** 0.6, math.cos(a)), 0.42 * math.copysign(abs(math.sin(a)) ** 0.6, math.sin(a))) for a in (math.tau * k / 28 for k in range(28))]
    import bmesh
    bm = bmesh.new()
    rings = []
    for scale, y in ((0.60, 0.14), (0.82, 0.18), (0.94, 0.36), (0.99, 0.60), (1.05, 0.62), (1.05, 0.655), (0.95, 0.655), (0.90, 0.52)):
        rings.append([bm.verts.new((x * scale, y, z * scale)) for x, z in outline])
    bm.faces.new(rings[0])
    for a, b in zip(rings, rings[1:]):
        for k in range(28):
            bm.faces.new((a[k], a[(k + 1) % 28], b[(k + 1) % 28], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "wg_enamel")
    put(p, at(0, 0.56, 0, 0, -math.pi * 0.5), poly, [(x * 0.915, -z * 0.915) for x, z in outline], 0.0, "coolant")
    for x in (-0.55, 0.55):
        for z in (-0.24, 0.24):
            p.merge(lib.ball(0.075), "wg_brass", Matrix.Translation((x, 0.06, z)) @ Matrix.Diagonal((1, 0.8, 1.2, 1)))
            p.rod((x, 0.08, z), (x * 0.92, 0.20, z * 0.9), 0.035, "wg_brass", seg=7, r=0.0)
    soft(p, (-0.18, 0.60, 0.0), (0.62, 0.16, 0.42), "rack_dark", 0.012, (0, 0.2, 0.10))
    for k in range(5):
        p.box((-0.36 + 0.09 * k, 0.665 + 0.009 * k, 0.205 - 0.018 * k), (0.012, 0.012, 0.006), "led", 0.0, rot=(0, 0.2, 0.1))
    # Ente
    p.merge(lib.ball(0.075), "wg_yellow", Matrix.Translation((0.52, 0.60, 0.06)) @ Matrix.Diagonal((1.25, 0.8, 1, 1)))
    p.merge(lib.ball(0.048), "wg_yellow", Matrix.Translation((0.575, 0.685, 0.06)))
    p.box((0.628, 0.68, 0.06), (0.035, 0.014, 0.036), ORANGE, 0.004, seg=1)
    for m in (-1, 1):
        p.merge(lib.ball(0.009), "ink", Matrix.Translation((0.605, 0.70, 0.06 + m * 0.026)))
    # Armatur
    p.rod((0.90, 0.0, -0.20), (0.90, 0.92, -0.20), 0.018, "wg_brass", seg=8, r=0.0)
    p.tube([(0.90, 0.92, -0.20), (0.86, 0.99, -0.18), (0.74, 0.99, -0.12), (0.68, 0.90, -0.09)], 0.018, "wg_brass", seg=8)
    for m, c in ((-1, "wg_blue"), (1, "wg_red")):
        p.cyl((0.90, 0.80, -0.20 + m * 0.07), 0.026, 0.05, c, "z", seg=10, r=0.006)
    plate(p, rect(-0.46, 0.46, 0.17, 0.43), 0.462, 0.478, "white", 0.02)
    for m in (-1, 1):
        p.rod((m * 0.34, 0.42, 0.462), (m * 0.34, 0.64, 0.43), 0.006, "steel", seg=5, r=0.0)
    for k in range(9):                                                      # Blasen
        p.merge(lib.ball(0.022 + 0.008 * (k % 3)), "white", Matrix.Translation((0.20 + 0.12 * math.sin(k * 2.1), 0.57, 0.16 * math.cos(k * 1.4))))


def till(p):
    x, z = TILL
    put(p, at(x, FLOOR, z, -math.pi * 0.5), s.checkout, 2.4, ORANGE, "hall_navy", "wood")
    note("till", x - 0.1165, FLOOR + 1.50, z + 0.98, -math.pi * 0.5, 0.40, 0.19)
    put(p, at(x - 0.324, FLOOR + 0.51, z, -math.pi * 0.5), logo, 0.50)
    soft(p, (x + 1.0, FLOOR + 0.008, z), (0.62, 0.016, 1.5), "wg_iron", 0.005)
    # Kassennummer auf einem Mast: Kasse 4 von 12, die anderen gibt es nicht
    p.rod((x, FLOOR + 0.98, z - 1.10), (x, FLOOR + 2.45, z - 1.10), 0.022, "steel", seg=8, r=0.0)
    soft(p, (x, FLOOR + 2.62, z - 1.10), (0.40, 0.40, 0.40), "sig_yellow", 0.04)
    for k, yaw in enumerate((0.0, math.pi, -math.pi * 0.5)):
        note("lane_%s" % "abc"[k], x + 0.2015 * math.sin(yaw), FLOOR + 2.62, z - 1.10 + 0.2015 * math.cos(yaw), yaw, 0.32, 0.30)


def logo(p, t):
    """Haus mit Herz, das Zeichen von DIY Bliss."""
    plate(p, [(a * t, b * t) for a, b in ((-0.36, -0.42), (0.36, -0.42), (0.36, 0.08), (0.50, 0.08), (0.0, 0.52), (-0.50, 0.08), (-0.36, 0.08))], 0.0, 0.012, "white", bevel=0.004)
    heart = []
    for k in range(24):
        a = math.tau * k / 24
        heart.append((0.0150 * 16 * math.sin(a) ** 3 * t, (0.0150 * (13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)) - 0.08) * t))
    plate(p, heart, 0.012, 0.022, "wg_red")


def wurst_stand(p):
    """„Bratwurst as a Service“: Grillwagen mit Schirm, davor ein Stehtisch."""
    soft(p, (0, 0.55, 0), (2.5, 0.78, 1.30), "wg_red", 0.04, seg=2)
    plain(p, (0, 0.10, 0), (2.3, 0.14, 1.10), "wg_iron", "xXzZ")
    for m in (-1, 1):
        for z in (-0.68, 0.68):
            turned(p, [(0.0, -0.03), (0.20, -0.03), (0.22, 0.0), (0.20, 0.03), (0.0, 0.03)], "wg_iron", (m * 0.85, 0.22, z), 16, "z")
            turned(p, [(0.0, -0.036), (0.11, -0.034), (0.11, 0.034), (0.0, 0.036)], "steel", (m * 0.85, 0.22, z), 12, "z")
    soft(p, (0, 0.965, 0.06), (2.62, 0.05, 1.50), "wg_oak", 0.012)
    plate(p, rect(-0.62, 0.62, 0.34, 0.82), 0.648, 0.864, "shop_board", 0.03, bevel=0.006)
    # Grill mit Würsten, Glut, Zange, Senf und Ketchup
    soft(p, (-0.45, 1.06, 0.0), (1.10, 0.14, 0.62), "wg_iron", 0.02)
    plain(p, (-0.45, 1.132, 0.0), (1.00, 0.004, 0.52), "od_ember", "Y")
    for k in range(12):
        p.rod((-0.93 + k * 0.088, 1.150, -0.27), (-0.93 + k * 0.088, 1.150, 0.27), 0.006, "steel", seg=5, r=0.0)
    for k in range(7):
        x = -0.86 + k * 0.135
        p.tube([(x, 1.185, -0.15), (x + 0.012, 1.182, -0.07), (x + 0.012, 1.182, 0.07), (x, 1.185, 0.15)], 0.030, ("home_sausage", "shop_bun", "home_sausage")[k % 3], seg=8)
    for k, m in enumerate(("wg_yellow", "wg_red", "wg_white")):
        turned(p, [(0.0, 0.0), (0.045, 0.0), (0.045, 0.15), (0.022, 0.18), (0.008, 0.24), (0.0, 0.24)], m, (0.35 + k * 0.12, 0.99, 0.40), 10)
    for k in range(6):                                                      # Brötchen
        p.merge(lib.ball(0.075), "shop_bun", Matrix.Translation((0.40 + (k % 3) * 0.17, 1.04 + 0.075 * (k // 3), -0.20 + 0.10 * (k // 3))) @ Matrix.Diagonal((1.2, 0.75, 0.9, 1)))
    turned(p, [(0.0, 0.0), (0.10, 0.0), (0.11, 0.16), (0.0, 0.14)], "steel", (1.02, 0.99, 0.30), 14)
    # Dach mit Streifen
    for x in (-1.18, 1.18):
        for z in (-0.60, 0.60):
            p.rod((x, 0.98, z), (x, 2.16, z), 0.020, "steel", seg=7, r=0.0)
    house.awning(p, -1.30, 1.30, 2.62, 0.90, 0.46, ("wg_red", "white"), 0.37)
    put(p, at(0, 0, 0, math.pi), house.awning, -1.30, 1.30, 2.62, 0.90, 0.46, ("wg_red", "white"), 0.37)
    plate(p, rect(-1.24, 1.24, 2.17, 2.49), 0.835, 0.860, "wg_walnut", 0.03, bevel=0.005)
    # Riesenwurst auf dem Dach
    p.tube([(-0.60, 2.86, 0.0), (-0.30, 2.78, 0.0), (0.30, 2.78, 0.0), (0.60, 2.86, 0.0)], 0.11, "home_sausage", seg=12)
    p.tube([(-0.50, 2.70, 0.06), (0.50, 2.70, 0.06)], 0.13, "shop_bun", seg=12)
    p.tube([(-0.45 + 0.09 * k, 2.90 + 0.02 * (k % 2), 0.03 * (1 if k % 2 else -1)) for k in range(11)], 0.018, "wg_yellow", seg=6)
    # Stehtisch
    put(p, at(-0.70, 0, 2.0), stand_table)


def stand_table(p):
    turned(p, [(0.0, 0.0), (0.24, 0.0), (0.24, 0.02), (0.04, 0.05), (0.03, 1.04), (0.0, 1.04)], "steel", (0, 0, 0), 16)
    turned(p, [(0.0, 1.04), (0.34, 1.04), (0.35, 1.055), (0.34, 1.075), (0.0, 1.075)], "white", (0, 0, 0), 22)
    soft(p, (0.05, 1.082, 0.06), (0.22, 0.014, 0.13), "wg_paper", 0.004)
    p.tube([(-0.03, 1.108, 0.06), (0.05, 1.10, 0.075), (0.14, 1.108, 0.06)], 0.018, "home_sausage", seg=7)
    turned(p, [(0.0, 0.0), (0.030, 0.0), (0.036, 0.09), (0.030, 0.09), (0.0, 0.07)], "wg_red", (-0.16, 1.076, -0.06), 10)


def lumber(p, w):
    """Holzregal: unten liegend, oben stehend, dazwischen Dachlatten mit eigenem Kopf."""
    hw = w * 0.5
    for x in (-hw + 0.06, 0.0, hw - 0.06):
        plain(p, (x, 1.35, 0.10), (0.10, 2.70, 0.10), "hall_navy", "xXYzZ")
        for y in (0.35, 0.95, 1.55):
            soft(p, (x, y, 0.45), (0.08, 0.08, 0.80), "hall_navy", 0.008)
    mats = ("wg_pine", "wg_plank_c", "wood", "timber", "wg_oak")
    for r, y in enumerate((0.40, 1.00, 1.60)):
        for a in range(5):
            for b in range(4 - r):
                t = 0.045 + 0.01 * ((a + r) % 2)
                off = 0.10 * math.sin(a * 3.1 + b * 1.7 + r)
                soft(p, (off, y + t * 0.5 + b * 0.058, 0.17 + a * 0.145), (w - 0.35 + 0.1 * math.sin(a * 5.0 + r), 0.050, 0.128), mats[(a * 2 + b + r) % 5], 0.004)
    for k in range(13):                                                     # stehende Latten
        x = -hw + 0.30 + k * 0.27
        soft(p, (x, 2.02, 0.28 + 0.03 * (k % 3)), (0.075, 0.62 + 0.18 * ((k * 5) % 4) / 4, 0.045), mats[(k * 3) % 5], 0.004, (-0.06, 0, 0.05 * math.sin(k)))
    plate(p, rect(-1.35, 1.35, 2.44, 2.72), 0.905, 0.930, "wg_plank_c", 0.03, bevel=0.005)
    for m in (-1, 1):
        p.rod((m * 1.2, 2.58, 0.10), (m * 1.2, 2.58, 0.91), 0.012, "steel", seg=5, r=0.0)


def saw(p):
    """Tischkreissäge mit halb gesägtem Serverrack aus Holz, daneben ein Berg Späne."""
    soft(p, (0, 0.84, 0), (2.3, 0.06, 1.15), "steel", 0.010)
    soft(p, (0, 0.62, 0), (1.3, 0.38, 0.80), "ind_yellow", 0.03)
    for x in (-0.95, 0.95):
        for z in (-0.45, 0.45):
            soft(p, (x, 0.40, z), (0.08, 0.80, 0.08), "wg_iron", 0.008)
    teeth = []
    for k in range(36):
        a = math.tau * k / 36
        teeth.append(((0.26 if k % 2 else 0.235) * math.cos(a), (0.26 if k % 2 else 0.235) * math.sin(a)))
    put(p, at(0.10, 0.90, 0.0), plate, teeth, -0.004, 0.004, "wg_steel")
    soft(p, (0.10, 1.16, -0.02), (0.50, 0.10, 0.06), "wg_red", 0.02)
    p.tube([(0.10, 1.20, -0.02), (-0.05, 1.42, -0.20), (-0.30, 1.52, -0.45), (-0.55, 1.20, -0.52), (-0.62, 0.30, -0.50)], 0.045, "wg_iron", seg=8)
    soft(p, (0.62, 0.895, 0.02), (0.95, 0.045, 0.40), "wg_pine", 0.004)
    soft(p, (-0.62, 0.895, 0.12), (0.70, 0.045, 0.19), "wg_pine", 0.004)
    soft(p, (-0.62, 0.895, -0.11), (0.70, 0.045, 0.19), "wg_pine", 0.004)
    p.box((0.95, 0.93, 0.32), (0.18, 0.02, 0.05), "wg_yellow", 0.004, rot=(0, 0.6, 0), seg=1)
    for x, z, r, t in ((0.10, 0.30, 0.42, 0.26), (-0.45, 0.46, 0.30, 0.17), (0.62, 0.42, 0.26, 0.13)):
        turned(p, [(r, 0.0), (r * 0.72, t * 0.45), (r * 0.30, t * 0.88), (0.0, t)], "home_sand", (x, 0.0, z + 0.20), 14)
    turned(p, [(0.0, 0.0), (0.15, 0.0), (0.17, 0.36), (0.155, 0.36), (0.0, 0.30)], "wg_blue", (-1.02, 0.0, 0.72), 14)


def forklift(p):
    """Gabelstapler „Fork Bomb“, Gabeln vorn (+Z)."""
    y = "ind_yellow"
    soft(p, (0, 0.42, -0.35), (1.02, 0.46, 1.30), y, 0.06, seg=2)
    soft(p, (0, 0.66, -0.86), (1.04, 0.56, 0.42), "wg_iron", 0.09, seg=2)
    for x in (-0.46, 0.46):
        for z, r in ((0.10, 0.25), (-0.76, 0.20)):
            turned(p, [(0.0, -0.10), (r * 0.82, -0.10), (r, -0.06), (r, 0.06), (r * 0.82, 0.10), (0.0, 0.10)], "wg_iron", (x, r, z), 18, "x")
            turned(p, [(0.0, -0.106), (r * 0.50, -0.104), (r * 0.50, 0.104), (0.0, 0.106)], "wg_white", (x, r, z), 12, "x")
        for z in (0.12, -0.92):
            p.rod((x, 0.62, z), (x * 0.92, 1.98, z * 0.86), 0.028, "wg_iron", seg=7, r=0.0)
    soft(p, (0, 2.00, -0.36), (0.98, 0.05, 1.05), "wg_iron", 0.02)
    turned(p, [(0.06, 0.0), (0.06, 0.09), (0.0, 0.11)], "car_beacon", (0.30, 2.025, -0.55), 12)
    soft(p, (0, 0.74, -0.42), (0.48, 0.12, 0.44), "wg_iron", 0.04)
    soft(p, (0, 1.00, -0.62), (0.46, 0.48, 0.10), "wg_iron", 0.04, (-0.12, 0, 0))
    p.rod((0, 0.66, 0.05), (0, 0.98, -0.10), 0.020, "wg_iron", seg=7, r=0.0)
    s.with_ring(p, (0, 1.00, -0.11), (0.45, 0, 0), 0.15, 0.016, "wg_iron")
    for m in (-1, 1):                                                       # Mast und Gabeln
        soft(p, (m * 0.24, 1.05, 0.34), (0.08, 2.05, 0.09), "wg_iron", 0.010)
        soft(p, (m * 0.17, 1.18, 0.40), (0.05, 2.00, 0.05), "steel", 0.008)
        soft(p, (m * 0.24, 0.40, 0.46), (0.11, 0.62, 0.05), "steel", 0.008)
        soft(p, (m * 0.24, 0.10, 0.92), (0.11, 0.045, 0.96), "steel", 0.008)
    for q in (0.30, 0.62):
        soft(p, (0, q, 0.42), (0.92, 0.07, 0.05), "wg_iron", 0.008)
    for k in range(6):                                                      # Warnstreifen am Gewicht
        plate(p, [(-0.48 + k * 0.165, 0.48), (-0.40 + k * 0.165, 0.48), (-0.33 + k * 0.165, 0.62), (-0.41 + k * 0.165, 0.62)], -1.078, -1.072, "sig_yellow")


def cement(p):
    """Palette mit Zementsäcken und Schild."""
    put(p, at(0, 0, 0), s.pallet)
    for r in range(5):
        for k in range(2 if r < 4 else 1):
            for q in range(2 if r < 4 else 1):
                x = -0.28 + k * 0.57 + (0.28 if r == 4 else 0)
                z = -0.19 + q * 0.39 + (0.15 if r == 4 else 0)
                soft(p, (x + 0.012 * math.sin(r * 3 + k), 0.195 + r * 0.128, z), (0.54, 0.122, 0.365), ("wg_card", "wg_linen")[(r + k) % 2], 0.045, (0, 0.03 * math.sin(r * 2.0 + k), 0), 2)
                quad(p, x - 0.12, x + 0.12, 0.165 + r * 0.128, 0.225 + r * 0.128, z + 0.1875, "wg_blue") if q == 1 or r == 4 else None
    plate(p, rect(-0.30, 0.30, 0.69, 0.91), 0.435, 0.450, "sig_yellow", 0.02)
    p.rod((0.0, 0.10, 0.43), (0.0, 0.72, 0.43), 0.012, "steel", seg=5, r=0.0)


def paint_mixer(p):
    """Farbmischer: Schrank mit Klappe, Düsenkranz und einem Eimer Beige."""
    soft(p, (0, 0.50, 0), (1.05, 1.0, 0.62), "white", 0.03)
    soft(p, (0, 1.17, -0.02), (1.05, 0.34, 0.60), "hall_teal", 0.03)
    plate(p, rect(-0.44, 0.44, 1.06, 1.28), 0.300, 0.322, "white", 0.03)
    plain(p, (-0.18, 0.62, 0.3115), (0.46, 0.52, 0.004), "wg_iron", "Z")
    paint_can(p, -0.18, 0.37, 0.36, "wg_ochre", 0.22, 0.10)
    soft(p, (-0.18, 0.355, 0.37), (0.34, 0.025, 0.26), "steel", 0.006)
    turned(p, [(0.05, 0.80), (0.07, 0.83), (0.07, 0.88), (0.0, 0.88)], "steel", (-0.18, 0, 0.36), 12)
    for k in range(8):
        turned(p, [(0.032, 0.0), (0.032, 0.010), (0.0, 0.012)], RAINBOW[k], (0.20 + (k % 2) * 0.16, 0.36 + (k // 2) * 0.14, 0.310), 10, "z")


def front_windows(p):
    """Auslage: Zwerge, Schubkarre, Grill, Eimertürme, Pflanzen."""
    for m in (-1, 1):
        a, b = sorted((m * 2.0, m * 9.1))
        soft(p, ((a + b) * 0.5, FLOOR + 0.205, -0.80), (b - a, 0.41, 0.98), "wg_plank_c", 0.014)
        soft(p, ((a + b) * 0.5, FLOOR + 0.42, -0.80), (b - a + 0.02, 0.03, 1.0), "home_leaf" if m < 0 else "wood", 0.008)
    y = FLOOR + 0.436
    for k in range(6):
        put(p, at(-8.6 + k * 0.46, y, -0.62 - 0.16 * (k % 2), 0.3 * math.sin(k * 2.0)), gnome, 0.85 + 0.35 * ((k * 3) % 4) / 4)
    put(p, at(-4.75, y, -0.78, 0.35), wheelbarrow)
    for k in range(4):
        put(p, at(-3.35 + k * 0.38, y, -0.62 - 0.10 * (k % 2)), plant, k)
    for k in range(4):                                                      # Eimerturm
        for r in range(3):
            turned(p, [(0.0, 0.0), (0.12, 0.0), (0.155, 0.26), (0.165, 0.265), (0.165, 0.28), (0.0, 0.27)], RAINBOW[(k * 2 + r) % 8], (2.45 + k * 0.40, y + r * 0.10, -0.66), 14)
    put(p, at(4.75, y, -0.70, 0.2), grill)
    put(p, at(6.0, y, -0.70, -0.1), hand_mixer)
    for k in range(5):
        for r in range(5 - k):
            paint_can(p, 7.05 + k * 0.105 + r * 0.21, y + k * 0.198, -0.62, RAINBOW[(k + r) % 8])
    for k in range(3):
        put(p, at(8.55, y, -0.95, -0.5 + 0.12 * k, -0.12), s.with_ring, (0, 0.24 + 0.02 * k, 0.0), (math.pi * 0.5, 0, 0), 0.20, 0.022, ("home_leaf", "wg_yellow", "home_leaf")[k])


def plant(p, i):
    turned(p, [(0.0, 0.0), (0.10, 0.0), (0.13, 0.20), (0.14, 0.205), (0.0, 0.19)], ("wg_terra", "wg_white", "hall_teal")[i % 3], (0, 0, 0), 14)
    if i % 2:
        turned(p, [(0.075, 0.18), (0.095, 0.30), (0.085, 0.46), (0.0, 0.54)], "home_cactus", (0, 0, 0), 12)
        for k in range(8):
            a = k * 0.8
            p.box((0.09 * math.cos(a), 0.28 + 0.03 * (k % 5), 0.09 * math.sin(a)), (0.02, 0.004, 0.004), "wg_white", 0.0, rot=(0, -a, 0))
        h.puff(p, (0, 0.55, 0), 0.035, "hall_pink")
    else:
        for k in range(9):
            a = k * 2.4
            h.puff(p, (0.10 * math.cos(a), 0.30 + 0.05 * (k % 4), 0.10 * math.sin(a)), 0.085, ("home_leaf", "home_leaf_dark", "home_salad")[k % 3], 1, 0.8)


def wheelbarrow(p):
    plate(p, [(-0.42, 0.42), (-0.28, 0.16), (0.26, 0.16), (0.46, 0.44)], -0.27, 0.27, "home_leaf_dark", 0.04, bevel=0.012)
    turned(p, [(0.0, -0.035), (0.12, -0.035), (0.15, 0.0), (0.12, 0.035), (0.0, 0.035)], "wg_iron", (0.55, 0.15, 0), 16, "z")
    for m in (-1, 1):
        p.rod((0.55, 0.15, m * 0.07), (-0.78, 0.40, m * 0.25), 0.016, "steel", seg=6, r=0.0)
        p.cyl((-0.76, 0.396, m * 0.247), 0.024, 0.14, ORANGE, "x", seg=8, r=0.006)
        p.rod((-0.22, 0.20, m * 0.18), (-0.28, 0.0, m * 0.20), 0.014, "steel", seg=6, r=0.0)
    for k in range(9):
        h.puff(p, (-0.28 + 0.075 * k, 0.45 + 0.05 * math.sin(k * 1.9), 0.12 * math.sin(k * 2.3)), 0.12, ("hall_soil", "hall_mud")[k % 2], 1, 0.7)


def grill(p):
    p.merge(lib.ball(0.30), "wg_red", Matrix.Translation((0, 0.62, 0)) @ Matrix.Diagonal((1, 0.75, 1, 1)))
    turned(p, [(0.306, 0.60), (0.312, 0.62), (0.306, 0.64)], "steel", (0, 0, 0), 22)
    for k in range(3):
        a = k * math.tau / 3 + 0.5
        p.rod((0.18 * math.cos(a), 0.48, 0.18 * math.sin(a)), (0.30 * math.cos(a), 0.0, 0.30 * math.sin(a)), 0.016, "steel", seg=6, r=0.0)
    p.tube([(-0.08, 0.84, 0), (-0.06, 0.90, 0), (0.06, 0.90, 0), (0.08, 0.84, 0)], 0.014, "wg_walnut", seg=6)


def hand_mixer(p):
    """Betonmischer, frisch gestrichen."""
    turned(p, [(0.0, -0.32), (0.20, -0.30), (0.33, -0.06), (0.33, 0.08), (0.18, 0.34), (0.16, 0.34), (0.0, 0.18)], ORANGE, (0, 0.62, 0), 18)
    for m in (-1, 1):
        p.tube([(m * 0.36, 0.0, 0.22), (m * 0.36, 0.60, 0.0), (m * 0.36, 0.0, -0.22)], 0.020, "hall_navy", seg=6)
        p.rod((m * 0.32, 0.60, 0), (m * 0.40, 0.60, 0), 0.03, "steel", seg=8, r=0.0)
    turned(p, [(0.338, 0.0), (0.352, 0.012), (0.352, 0.03), (0.338, 0.04)], "wg_iron", (0, 0.60, 0), 24)


def carts(p, n):
    """Einkaufswagen, ineinandergeschoben, Griff nach −Z."""
    for k in range(n):
        z = 0.62 - k * 0.27
        for m in (-1, 1):
            p.rod((m * 0.22, 0.12, z - 0.30), (m * 0.25, 0.50, z - 0.34), 0.010, "steel", seg=5, r=0.0)
            p.rod((m * 0.18, 0.12, z + 0.26), (m * 0.21, 0.50, z + 0.30), 0.010, "steel", seg=5, r=0.0)
            for w in (-0.30, 0.26):
                turned(p, [(0.0, -0.014), (0.05, -0.014), (0.05, 0.014), (0.0, 0.014)], "wg_iron", (m * (0.22 if w < 0 else 0.18), 0.05, z + w), 10, "x")
            for y in (0.50, 0.62, 0.74, 0.86):
                p.rod((m * 0.25, y + 0.03, z - 0.36), (m * 0.21, y, z + 0.32), 0.006, "steel", seg=4, r=0.0)
        for y in (0.50, 0.86):
            p.rod((-0.21, y, z + 0.32), (0.21, y, z + 0.32), 0.008, "steel", seg=4, r=0.0)
        p.cyl((0, 0.97, z - 0.40), 0.018, 0.54, ORANGE, "x", seg=8, r=0.004)
        for m in (-1, 1):
            p.rod((m * 0.25, 0.88, z - 0.36), (m * 0.25, 0.97, z - 0.40), 0.010, "steel", seg=5, r=0.0)


def signs(p):
    # Hängeschilder über den Gängen, von beiden Seiten
    for key, x, z, yaw, w, mat in (("hang_aisle", -1.7, -4.9, 0.0, 3.0, "hall_navy"), ("hang_paint", 0.9, -9.0, 0.0, 2.6, "hall_teal"), ("hang_exit", 3.4, -4.4, -math.pi * 0.5, 2.2, ORANGE)):
        put(p, at(x, 3.55, z, yaw), s.hanging_sign, w, 0.52, CEIL - 0.70 - 3.55 - 0.26, mat)
        for k, turn in enumerate((0.0, math.pi)):
            a = yaw + turn
            note("%s_%d" % (key, k), x + 0.0235 * math.sin(a), 3.55, z + 0.0235 * math.cos(a), a, w - 0.26, 0.40)
    for key, x, y, z, yaw, w, t, paper in (
            ("poster_measure", HX, 2.15, -2.35, -math.pi * 0.5, 0.95, 1.25, "sig_yellow"),
            ("poster_pro", HX, 2.15, -3.75, -math.pi * 0.5, 0.95, 1.25, "white"),
            ("poster_workshop", 7.45, 2.35, Z1, 0.0, 1.30, 1.05, "cream")):
        put(p, at(x, y, z, yaw), s.poster, w, t, paper, "hall_navy")
        note(key, x + 0.0095 * math.sin(yaw), y, z + 0.0095 * math.cos(yaw), yaw, w - 0.14, t - 0.18)
    put(p, at(4.65, FLOOR, Z1), s.extinguisher)
    turned(p, [(0.34, 0.0), (0.34, 0.05), (0.30, 0.055), (0.295, 0.03), (0.0, 0.03)], ORANGE, (-8.55, 2.72, Z1), 28, "z")
    turned(p, [(0.295, 0.0305), (0.0, 0.0315)], "white", (-8.55, 2.72, Z1), 28, "z")
    note("clock", -8.55, 2.72, Z1 + 0.033, 0.0, 0.46, 0.17)
    for x, z in ((-7.4, -1.8), (4.8, -8.3)):
        p.rod((x, CEIL, z), (x, CEIL - 1.40, z), 0.018, "steel", seg=6, r=0.0)
        put(p, at(x, CEIL - 1.38, z), s.camera_dome)
    put(p, at(-1.32, 1.80, Z0 - 0.002, math.pi), plate, rect(-0.17, 0.17, -0.12, 0.12), 0.0, 0.006, "sig_yellow", 0.012)
    note("camera", -1.32, 1.80, Z0 - 0.0095, math.pi, 0.29, 0.19)
    # Leitern an der Rückwand
    for lx, tall in ((-8.75, 2.5), (1.35, 2.9)):
        for m in (-0.2, 0.2):
            p.rod((lx + m, FLOOR, Z1 + 0.62), (lx + m, FLOOR + tall, Z1 + 0.06), 0.020, "wg_steel", seg=7, r=0.0)
        for k in range(8):
            t = 0.08 + k * 0.115
            y, z = FLOOR + tall * t, Z1 + 0.62 - 0.56 * t
            p.rod((lx - 0.2, y, z), (lx + 0.2, y, z), 0.014, "wg_steel", seg=6, r=0.0)


def lamps(p):
    """Hallenstrahler: Glocken an Ketten, dazu Röhren über der Kasse."""
    for x, z in PANELS:
        p.rod((x, CEIL - 0.1, z), (x, 4.46, z), 0.010, "steel", seg=5, r=0.0)
        turned(p, [(0.0, 0.26), (0.10, 0.25), (0.13, 0.12), (0.34, -0.10), (0.345, -0.12), (0.0, 0.0)], "steel", (x, 4.24, z), 22)
        turned(p, [(0.0, -0.092), (0.31, -0.088)], "lamp", (x, 4.24, z), 22)
    soft(p, (TILL[0], 3.92, TILL[1]), (0.20, 0.08, 2.4), "white", 0.01)
    plain(p, (TILL[0], 3.876, TILL[1]), (0.13, 0.010, 2.3), "lamp", "xXyzZ")
    for m in (-1, 1):
        p.rod((TILL[0], 3.95, TILL[1] + m), (TILL[0], CEIL - 0.1, TILL[1] + m), 0.006, "steel", seg=5, r=0.0)


# --- Haus -----------------------------------------------------------------------------------------

def shell(p):
    house.walls(p, OUT, DEEP, HIGH, WINDOWS, "gate", "hall_navy", "sheet")
    for q in WINDOWS:
        house.shop_window(p, q, "hall_navy", "white", 5, 0.55)
    house.door_frame(p, ORANGE)
    # Portal um den Eingang
    for m in (-1, 1):
        soft(p, (m * 1.45, 1.75, 0.30), (0.34, 3.5, 0.60), ORANGE, 0.04)
    soft(p, (0, 3.62, 0.42), (3.6, 0.42, 0.96), ORANGE, 0.05)
    plain(p, (0, 3.405, 0.42), (3.2, 0.010, 0.70), "lamp", "y")
    # Oranges Band und Wellblechfelder links und rechts
    soft(p, (0, 3.98, 0.03), (OUT * 2 - 0.04, 0.16, 0.06), ORANGE, 0.012)
    for a, b in ((-17.9, -10.0), (10.0, 17.9)):
        sheet(p, [(x, 0.012 + z) for x, z in h.rib_line(a, b, 0.6, 0.05)], 0.40, 3.86, "sheet", "y", (0, 0, 1))
    # Links: Gartenmarkt mit Zaun und Pflanztischen, rechts: Wagenbox und Brennholz
    for k in range(7):
        put(p, at(-16.9 + k * 1.05, 0.0, 0.55), garden_table, k)
    put(p, at(12.4, 0.0, 0.80, math.pi * 0.5), carts, 7)
    for m in (-1, 1):
        p.tube([(12.4 - 1.5, 0.0, 0.80 + m * 0.44), (12.4 - 1.5, 1.05, 0.80 + m * 0.44), (12.4 + 1.5, 1.05, 0.80 + m * 0.44), (12.4 + 1.5, 0.0, 0.80 + m * 0.44)], 0.024, ORANGE, seg=7)
    for r in range(4):
        for k in range(11):
            p.cyl((14.95 + k * 0.23 + (0.115 if r % 2 else 0), 0.12 + r * 0.20, 0.42), 0.105, 0.55, "bark", "z", seg=8, r=0.0)
            put(p, at(14.95 + k * 0.23 + (0.115 if r % 2 else 0), 0.12 + r * 0.20, 0.697), poly, disc(8, 0.088), 0.0, "wg_pine")
    put(p, at(2.35, 0.0, 0.62, -0.2), gnome, 1.7)
    for x in (-13.6, -10.6, 10.8, 14.6):
        put(p, at(x, 4.35, 0.0), h.wall_lamp, "wg_iron", "light", 1.8)


def garden_table(p, i):
    soft(p, (0, 0.62, 0), (0.98, 0.05, 0.62), "timber", 0.01)
    for x in (-0.44, 0.44):
        for z in (-0.25, 0.25):
            plain(p, (x, 0.30, z), (0.05, 0.60, 0.05), "timber", "xXzZ")
    for k in range(4):
        x = -0.36 + k * 0.24
        turned(p, [(0.0, 0.0), (0.07, 0.0), (0.09, 0.11), (0.0, 0.11)], "wg_terra", (x, 0.645, 0.10 * (1 if k % 2 else -1)), 9)
        h.puff(p, (x, 0.82, 0.10 * (1 if k % 2 else -1)), 0.105, "home_leaf" if (k + i) % 2 else "home_salad", 1, 0.9)
        h.puff(p, (x + 0.02, 0.91, 0.10 * (1 if k % 2 else -1)), 0.045, ("wg_red", "wg_yellow", "hall_pink", "white")[(k + i) % 4])


def roof(p):
    house.flat_roof(p, OUT, DEEP, HIGH, "hall_navy", "concrete", 0.26)
    for x, z in ((-11.0, -6.0), (-4.0, -11.0), (9.5, -8.0)):
        put(p, at(x, HIGH + 0.22, z), house.air_unit)
    for k in range(4):
        soft(p, (-9.0 + k * 6.0, HIGH + 0.40, -14.2), (2.4, 0.34, 1.4), "gate", 0.03)
        soft(p, (-9.0 + k * 6.0, HIGH + 0.62, -14.2), (2.2, 0.22, 1.2), "window", 0.08, seg=2)


def sign(p):
    put(p, at(0, 5.35, 0.12), sign_face)


def sign_face(p):
    soft(p, (0, 0, 0), (12.6, 1.90, 0.24), "hall_navy", 0.05)
    plate(p, rect(-6.12, 6.12, -0.82, 0.82), 0.115, 0.145, ORANGE, 0.12, bevel=0.010)
    h.letters(p, "DIY BLISS", 1.62, 0.14, "white", at(1.10, -0.04, 0.215), bold=0.030, bevel=0.018)
    put(p, at(-4.75, -0.02, 0.145), logo, 1.45)
    for x in (-4.6, -1.5, 1.5, 4.6):
        p.tube([(x, 0.92, 0.02), (x, 1.10, 0.10), (x, 1.12, 0.46), (x, 1.02, 0.66)], 0.022, "wg_iron", seg=6)
        put(p, at(x, 1.00, 0.68, 0, 0.5), turned, [(0.12, -0.09), (0.07, 0.01), (0.0, 0.04)], "wg_iron", (0, 0, 0), 12)
        put(p, at(x, 1.00, 0.68, 0, 0.5), turned, [(0.0, -0.10), (0.07, -0.085), (0.114, -0.088)], "light", (0, 0, 0), 10)


VIEWS = {
    "tuer": ((0.0, 1.55, -0.35), (-0.8, 1.35, -12.0), 18),
    "wand": ((-5.4, 1.55, -5.6), (-9.8, 1.35, -5.0), 18),
    "farben": ((-1.6, 1.6, -4.6), (1.2, 0.9, -8.0), 20),
    "hinten": ((1.2, 1.7, -9.0), (3.4, 1.1, -13.4), 16),
    "bausatz": ((-4.6, 1.6, -9.8), (-4.8, 1.2, -13.4), 20),
    "kasse": ((2.2, 1.6, -5.0), (7.4, 1.2, -5.2), 18),
    "vorn": ((-1.6, 1.8, -6.0), (-3.0, 1.2, 0.0), 16),
    "oben": ((0.0, 17.0, 1.5), (0.0, 0.0, -6.9), 24),
    "strasse": ((6.0, 1.8, 19.0), (0.0, 2.8, 0.0), 20),
}

if __name__ == "__main__":
    stage = lib.Stage("SWF_StoreBliss", "store_bliss.glb", "StoreBliss")
    build()
    house.part("Shell", shell)
    house.part("Roof", roof)
    house.part("Sign", sign)
    house.part("Panes", house.panes, WINDOWS)
    house.part("Glow", house.glow, WINDOWS)
    result = stage.finish()
    print("BLISS", result["total"], result["tris"])
    store_preview.run(stage, sys.modules["__main__"], "bliss")
