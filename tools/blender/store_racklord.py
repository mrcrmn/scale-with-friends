"""„Trattoria RackLord“: Server, frisch aus dem Ofen. Haus und Gastraum → store_racklord.glb

    blender -b --factory-startup -P tools/blender/store_racklord.py [-- --preview <ordner> [bild …]]

Raumsystem wie store_blitzbyte.py: Ursprung am Boden in der Mitte der Fassade, innen −Z, Straße +Z.
Links die Teigregale mit den Servern, hinten die Theke mit Holzofen, rechts die Tische.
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

OUT, DEEP, HIGH = 7.5, 12.0, 4.7
HX, Z0, Z1, CEIL = 7.2, -0.22, -9.0, 3.4
WINDOWS = [(-6.6, -1.7, 0.55, 2.35), (1.7, 6.6, 0.55, 2.35)]
BAY = 1.62
BAYS = [-2.75, -4.45, -6.15]                    # z je Teigregal an der linken Wand
TILL = (3.35, -5.7)
SHOW = (-1.95, -3.35)
OVEN = (0.35, -7.95)
TABLES = [(3.55, -2.55, 0.0), (5.95, -3.55, 0.7)]
GATES = (0.98, -1.55)
PANELS = [(-4.4, -2.2), (0.0, -2.2), (4.4, -2.2), (-4.4, -4.6), (0.0, -4.4), (4.4, -4.4), (-3.6, -7.2), (3.6, -7.4)]
FLAG = ("od_green", "wg_white", "wg_red")


def build():
    s.start()
    places()
    decals()
    house.part("Room", room)
    p = lib.Part("Inside")
    inside(p)
    s.finish(p)
    house.part("Lamps", lamps)
    house.part("Hat", crew.chef_hat)
    house.part("Apron", crew.chef)


def places():
    s.hull(HX, Z0, Z1, CEIL, OUT, DEEP, HIGH)
    for z in BAYS:
        s.bay(-HX, z, math.pi * 0.5, BAY - 0.16, 0.521, 0.86, 0.10, 1.00, 2.1, (1.505, 0.27))
        s.solid(-HX + 0.52, 0.0, z, 1.04, 0.52, BAY)
        s.solid(-HX + 0.28, 1.40, z, 0.56, 1.1, BAY)
    x, z = TILL
    s.spot("till", x, 0.0, z, 0.0, 2.4, 0.80)
    s.spot("clerk", x - 0.2, 0.0, z - 1.12, 0.0, 0.75)
    s.spot("gate_0", -GATES[0], 0.0, GATES[1], math.pi * 0.5)
    s.spot("gate_1", GATES[0], 0.0, GATES[1], math.pi * 0.5)
    s.spot("show", SHOW[0], 0.985, SHOW[1])
    for i, (lx, lz, power) in enumerate(((-4.2, -3.0, 1.1), (3.8, -2.8, 1.1), (-3.6, -6.6, 1.0), (1.4, -6.4, 1.2))):
        s.spot("lamp_%d" % i, lx, 2.75, lz, 0.0, power, 5.2)
    for i, m in enumerate((-1, 1)):
        s.spot("porch_%d" % i, m * 1.28, 2.56, 0.30)
    s.solid(x, 0.0, z, 2.5, 0.99, 0.76)
    s.solid(0.45, 0.0, z, 3.3, 1.26, 0.76)                                  # Belagtheke mit Glas
    s.solid(5.9, 0.0, z, 2.6, 1.02, 0.60)                                   # Klapptür und Kuchenvitrine
    s.solid(OVEN[0], 0.0, OVEN[1], 2.5, 2.5, 2.1)
    s.solid(-1.35, 0.0, -7.6, 0.30, 1.1, 2.8)                               # Holzstapel neben dem Ofen
    s.round_solid(x - 0.2, 0.0, z - 1.12, 0.50, 1.7)
    s.round_solid(SHOW[0], 0.0, SHOW[1], 0.62, 0.98)
    s.round_solid(SHOW[0], 0.98, SHOW[1], 0.44, 0.62)
    for tx, tz, turn in TABLES:
        s.round_solid(tx, 0.0, tz, 0.50, 0.80)
        for m in (-1, 1):
            s.round_solid(tx + m * 0.80 * math.cos(turn), 0.0, tz - m * 0.80 * math.sin(turn), 0.24, 0.95)
    for m in (-1, 1):
        s.solid(m * 4.15, 0.0, -0.72, 5.0, 0.50, 0.88)
        s.solid(m * GATES[0], 0.0, GATES[1], 0.10, 1.50, 0.50)
    s.solid(-3.35, 0.0, -8.05, 2.0, 1.25, 0.70, 0.12)                        # Roller
    s.solid(-6.72, 0.0, -8.25, 0.86, 2.1, 0.80)                             # Getränkekühlschrank
    s.round_solid(6.62, 0.0, -1.95, 0.40, 1.0)                              # Weinfass
    s.solid(-4.95, 0.0, -8.62, 0.95, 0.9, 0.62)                             # Mehlsäcke


def decals():
    left, right, back, front = math.pi * 0.5, -math.pi * 0.5, 0.0, math.pi
    s.on_floor("shop_pizza", 0.0, -2.55, 1.35, 1.35, 0.1)
    s.on_floor("shop_chef", 1.75, -4.30, 0.85, 0.85, 0.0, 0.9)
    for i, z in enumerate((-4.72, -3.95)):
        s.on_floor("shop_wait", 3.35, z, 0.50, 0.50, 0.05 * i)
    for x, z, w, t in ((-4.95, -8.0, 1.7, 0.4), (-5.4, -7.35, 1.2, 1.9), (-5.55, -4.4, 1.3, 0.8), (-0.75, -4.85, 1.0, 2.6), (1.5, -6.55, 1.7, 0.2), (4.7, -6.6, 1.2, 2.2)):
        s.on_floor("shop_flour", x, z, w, w, t, 0.85)
    s.on_floor("shop_steps_flour", -3.9, -6.75, 0.80, 1.6, 2.1, 0.9)
    s.on_floor("shop_steps_flour", -2.9, -5.30, 0.80, 1.6, 2.4, 0.55)
    s.on_floor("shop_sauce", 4.55, -1.95, 0.55, 0.55, 0.6, 0.9)
    s.on_floor("shop_sauce", -0.35, -6.45, 0.70, 0.70, 2.0, 0.9)
    s.on_floor("shop_sauce", 5.20, -4.35, 0.32, 0.32, 1.1, 0.8)
    s.on_floor("shop_scorch", 0.35, -6.72, 1.5, 0.9, 0.0, 0.8)
    s.on_floor("shop_hazard", 0.35, -6.33, 2.0, 0.13)
    s.on_floor("tyre", -3.2, -7.15, 0.40, 1.6, 1.35, 0.55)
    s.on_floor("oil", -3.75, -7.70, 0.55, 0.50, 0.3, 0.7)
    s.on_floor("shop_wet_floor", 0.55, -3.62, 0.48, 0.48, -0.2, 0.9)
    s.on_floor("shop_gum", 2.25, -1.85, 0.34, 0.34, 1.0)
    for x, z, w, t in ((-0.1, -1.2, 1.5, 0.2), (3.2, -4.45, 1.7, 1.6), (-5.0, -2.9, 1.5, 1.2), (-4.9, -6.0, 1.5, 0.3), (5.2, -2.6, 1.3, 2.0)):
        s.on_floor("scuff", x, z, w, w * 0.8, t, 0.5)
    # Tische und Theke
    for tx, tz, turn in TABLES:
        s.on_floor("shop_coffee", tx + 0.22, tz - 0.20, 0.15, 0.15, turn, 0.8, 0.794)
    s.on_floor("shop_sauce", TABLES[0][0] - 0.20, TABLES[0][1] + 0.24, 0.17, 0.17, 0.4, 0.9, 0.794)
    s.on_floor("shop_flour", 2.55, TILL[1] + 0.2, 0.42, 0.30, 0.2, 0.9, 0.992)
    x, z = TILL
    s.on_wall("shop_qr", x + 0.86, 0.60, z + 0.325, back, 0.22, 0.22, -0.05)
    s.on_wall("sticker_chip", x - 0.92, 0.35, z + 0.325, back, 0.13, 0.13, 0.25)
    s.on_wall("shop_smile", x - 0.62, 0.68, z + 0.325, back, 0.12, 0.12, -0.2)
    s.on_wall("shop_hands", 1.35, 0.55, z + 0.312, back, 0.26, 0.26, 0.15, 0.7)
    s.on_wall("shop_flour", -0.6, 0.42, z + 0.312, back, 0.55, 0.45, 0.4, 0.7)
    # Wände: Ruß über dem Ofen, Kreidekästen, Risse, Fettflecken
    s.on_wall("shop_scorch", OVEN[0], 1.98, OVEN[1] + 1.055, back, 1.5, 0.75, 0.0, 0.85)
    s.on_wall("shop_chalk_box", 5.55, 1.62, Z1, back, 0.62, 0.62, 0.03)
    s.on_wall("tally", 6.55, 1.25, Z1, back, 0.42, 0.30, -0.05, 0.8)
    s.on_wall("shop_hands", 2.35, 1.45, Z1, back, 0.42, 0.42, -0.2, 0.75)
    s.on_wall("shop_sauce", 3.05, 1.92, Z1, back, 0.42, 0.42, 0.7, 0.9)
    s.on_wall("crack", HX, 2.75, -7.9, right, 1.0, 0.8, 0.5, 0.5)
    s.on_wall("crack", -HX, 2.95, -7.35, left, 0.9, 0.7, 1.9, 0.5)
    s.on_wall("web", -HX, 3.08, -8.72, left, 0.56, 0.56, 0.0, 0.7)
    s.on_wall("web", HX, 3.08, -0.52, right, 0.52, 0.52, 0.0, 0.7)
    s.on_wall("drips", HX, 2.30, -5.10, right, 0.5, 0.7, 0.0, 0.35)
    s.on_wall("scuff", HX, 0.52, -4.60, right, 1.2, 0.6, 0.1, 0.6)
    s.on_wall("scuff", -2.45, 0.60, Z1, back, 1.4, 0.7, 0.2, 0.6)
    s.on_wall("shop_flour", -4.9, 1.05, Z1, back, 0.95, 0.80, 0.6, 0.7)
    s.on_wall("shop_no_lick", 1.22, 1.66, Z0, front, 0.24, 0.24)
    s.on_wall("shop_smile", -1.22, 1.42, Z0, front, 0.14, 0.14, 0.2)
    s.on_wall("sticker_rocket", -6.72 + 0.10, 1.72, -7.835, back, 0.15, 0.15, 0.3)
    s.on_wall("shop_cold", -6.72 - 0.20, 0.22, -7.835, back, 0.20, 0.20, -0.1)
    for z in BAYS[1:]:
        s.on_wall("shop_fragile", -HX + 1.032, 0.30, z - 0.50, left, 0.15, 0.15, 0.08)
    # Straße
    s.on_wall("shop_sale", -1.36, 1.02, 0.0, back, 0.30, 0.30, -0.1)


# --- Hülle ----------------------------------------------------------------------------------------

def room(p):
    s.room_shell(p, HX, Z0, Z1, CEIL, [*WINDOWS, s.DOOR], wall="wg_plaster", band="od_green", band_y=1.12, floor=None, cover="wg_trim", rail="wg_oak", foot="wg_walnut")
    s.tiles(p, -HX, HX, Z1, Z0, 0.60, ("wg_tile", "city_coral"))
    for k in range(6):                                                      # Deckenbalken
        z = -0.95 - k * 1.55
        soft(p, (0, CEIL - 0.10, z), (HX * 2, 0.20, 0.17), "wg_oak", 0.02)
        for m in (-1, 1):
            soft(p, (m * (HX - 0.09), CEIL - 0.32, z), (0.18, 0.26, 0.13), "wg_walnut", 0.03)
    soft(p, (0, FLOOR + 0.008, -0.98), (1.55, 0.016, 0.86), "wg_walnut", 0.005)
    for i, m in enumerate(FLAG):
        plain(p, (-0.46 + i * 0.46, FLOOR + 0.0175, -0.98), (0.40, 0.003, 0.70), m, "Y")
    for a, b, y0, _y1 in WINDOWS:
        soft(p, ((a + b) * 0.5, y0 - 0.012, Z0 - 0.02), (b - a + 0.10, 0.04, 0.10), "wg_oak", 0.01)
    # Fliesenspiegel in der Küche
    for i in range(24):
        for k in range(3):
            x, y = -1.0 + i * 0.342, 1.32 + k * 0.17
            if abs(x - OVEN[0]) > 1.35:
                plate(p, rect(x - 0.163, x + 0.163, y - 0.078, y + 0.078), Z1, Z1 + 0.010, ("wg_white", "wg_tile", "wg_frost")[(i * 2 + k) % 3], bevel=0.004)


# --- Einrichtung ----------------------------------------------------------------------------------

def inside(p):
    for i, z in enumerate(BAYS):
        put(p, at(-HX, FLOOR, z, math.pi * 0.5), dough_rack, BAY, i)
        note("bay_%d" % i, -HX + 0.592, FLOOR + 2.205, z, math.pi * 0.5, BAY - 0.24, 0.115)
        s.price_card(p, "tag_%d" % i, -HX, z, math.pi * 0.5, 0.405, 1.045, 0.60, 0.19, "wg_paper")
    counter(p)
    oven(p)
    show_table(p)
    for i, (x, z, turn) in enumerate(TABLES):
        put(p, at(x, FLOOR, z, turn), bistro, i)
    front_windows(p)
    scooter_corner(p)
    walls(p)
    hanging(p)


def dough_rack(p, w, seed):
    """Teigregal: Bohlen auf Pfosten, unten Mehl, in der Mitte die Kartons, oben das Vorführstück, gestreifte Markise."""
    hw = w * 0.5
    for m in (-1, 1):
        soft(p, (m * (hw - 0.045), 1.22, 0.05), (0.08, 2.44, 0.08), "wg_oak", 0.012)
        soft(p, (m * (hw - 0.045), 0.27, 0.985), (0.08, 0.54, 0.08), "wg_oak", 0.012)
        soft(p, (m * (hw - 0.045), 1.80, 0.50), (0.06, 0.70, 0.06), "wg_oak", 0.010)
        p.rod((m * (hw - 0.045), 0.10, 0.08), (m * (hw - 0.045), 0.44, 0.94), 0.018, "wg_walnut", seg=6, r=0.0)
    for k in range(6):                                                      # Bohlen der Ablage
        soft(p, (0, 0.50, 0.10 + k * 0.176), (w - 0.02, 0.04, 0.168), ("wg_plank_c", "wg_oak", "wg_pine")[(k + seed) % 3], 0.008)
    for k in range(7):                                                      # Rückwand aus Brettern
        x = -hw + (k + 0.5) * w / 7
        plain(p, (x, 1.36, 0.014), (w / 7 - 0.016, 1.66, 0.020), ("wg_plank_a", "wg_plank_c", "wg_plank_b")[(k * 2 + seed) % 3], "xXYZ")
    soft(p, (0, 1.485, 0.27), (w - 0.10, 0.038, 0.50), "wg_pine", 0.008)
    plain(p, (0, 1.462, 0.47), (w - 0.20, 0.010, 0.025), "lamp", "xXyzZ")
    turned(p, [(0.0, 0.0), (0.30, 0.0), (0.33, 0.008), (0.33, 0.014), (0.0, 0.010)], "wg_steel", (0, 1.5045, 0.27), 22)      # Pizzablech
    # Namensschild und Markise
    plate(p, rect(-hw + 0.06, hw - 0.06, 2.12, 2.29), 0.565, 0.588, "wg_walnut", 0.03, bevel=0.005)
    n = 7
    for k in range(n):
        a, b, m = -hw + w * k / n, -hw + w * (k + 1) / n, FLAG[k % 3]
        sheet(p, [(0.02, 2.62), (0.66, 2.36)], a, b, m, "x", (0, 1, 0))
        pts = [(a, 2.36)] + [(a + w / n * j / 5, 2.32 - 0.05 * math.sin(math.pi * j / 5)) for j in range(6)] + [(b, 2.36)]
        poly(p, pts, 0.66, m)
        poly(p, pts, 0.655, m, True)
    sheet(p, [(0.02, 2.60), (0.655, 2.345)], -hw, hw, "wg_linen", "x", (0, -1, 0))
    # Unten: Mehlsäcke, Dosen, ein Netz Zwiebeln
    if seed != 1:
        put(p, at(-0.34, 0.0, 0.52, 0.2), flour_sack, 0.36)
        put(p, at(0.30, 0.0, 0.48, -0.3), flour_sack, 0.34)
    else:
        for k in range(7):
            can(p, -0.58 + k * 0.19, 0.0, 0.66 + 0.06 * (k % 2), k)
            can(p, -0.58 + k * 0.19, 0.0, 0.40, k + 3)
            if k < 6:
                can(p, -0.49 + k * 0.19, 0.196, 0.56, k + 1)


def can(p, x, y, z, i):
    """Konservendose „Thermal Paste“, sieht aus wie Tomatenmark."""
    turned(p, [(0.0, 0.0), (0.086, 0.0), (0.086, 0.19), (0.078, 0.194), (0.0, 0.188)], "wg_steel", (x, y, z), 12)
    turned(p, [(0.0875, 0.02), (0.0875, 0.17)], ("wg_red", "wg_yellow", "od_green")[i % 3], (x, y, z), 12)
    put(p, at(x, y + 0.095, z, 0.35 * math.sin(i * 2.0)), poly, disc(9, 0.045), 0.0895, "wg_paper")


def flour_sack(p, high=0.42):
    """Mehlsack „0x00“, oben zugebunden."""
    t = high
    turned(p, [(0.0, 0.0), (0.20, 0.0), (0.235, t * 0.18), (0.225, t * 0.62), (0.15, t * 0.88), (0.055, t * 0.97), (0.075, t * 1.10), (0.0, t * 1.06)], "wg_linen", (0, 0, 0), 14)
    turned(p, [(0.062, t * 0.94), (0.070, t * 0.97), (0.062, t * 1.0)], "wg_card", (0, 0, 0), 12)
    poly(p, disc(12, t * 0.23, 0.0, t * 0.42), 0.236, "wg_blue")
    poly(p, disc(12, t * 0.17, 0.0, t * 0.42), 0.238, "wg_paper")
    quad(p, -0.045, 0.045, t * 0.36, t * 0.40, 0.2395, "wg_blue")
    quad(p, -0.030, 0.030, t * 0.44, t * 0.48, 0.2395, "wg_blue")


def counter(p):
    x, z = TILL
    put(p, at(x, FLOOR, z), s.checkout, 2.4, "od_green", "wg_paper", "wg_oak")
    note("till", x + 0.98, FLOOR + 1.50, z - 0.1135, 0.0, 0.40, 0.19)
    put(p, at(x, FLOOR + 0.50, z + 0.324), pizza_slice, 0.50)
    put(p, at(0.45, FLOOR, z), topping_bar, 3.3)
    note("toppings", 0.45, FLOOR + 0.83, z + 0.3095, 0.0, 2.9, 0.10)
    put(p, at(5.86, FLOOR, z), dolci, 2.56)
    note("dolci", 6.05, FLOOR + 0.62, z + 0.3065, 0.0, 1.70, 0.16)
    soft(p, (x - 0.2, FLOOR + 0.008, z - 0.95), (1.9, 0.016, 0.62), "wg_iron", 0.005)
    # Arbeitstisch an der Rückwand: Teigmaschine, Bretter, Nudelholz, Dosen
    put(p, at(4.45, FLOOR, Z1), back_table, 5.3)


def pizza_slice(p, t):
    """Pizzastück mit Leiterbahnen, das Zeichen des Hauses; Mitte im Ursprung."""
    crust = [(-0.42, 0.34), (-0.36, 0.46), (0.0, 0.52), (0.36, 0.46), (0.42, 0.34), (0.0, 0.40)]
    plate(p, [(a * t, b * t) for a, b in [(-0.38, 0.36), (0.0, -0.52), (0.38, 0.36), (0.0, 0.42)]], 0.0, 0.012, "wg_yellow", bevel=0.003)
    plate(p, [(a * t, b * t) for a, b in crust], 0.0, 0.026, "shop_bun", bevel=0.006)
    for a, b, r in ((-0.14, 0.20, 0.085), (0.15, 0.16, 0.085), (0.0, -0.10, 0.075)):
        turned(p, [(r * t, 0.0), (r * t, 0.008), (0.0, 0.010)], "wg_red", (a * t, b * t, 0.012), 12, "z")
    for a, b in ((0.02, 0.27), (-0.07, 0.02)):
        plate(p, rect((a - 0.05) * t, (a + 0.05) * t, (b - 0.05) * t, (b + 0.05) * t), 0.012, 0.019, "ink")
        for k in range(3):
            for m in (-1, 1):
                plain(p, ((a + m * 0.066) * t, (b - 0.034 + k * 0.034) * t, 0.0145), (0.026 * t, 0.012 * t, 0.004), "wg_brass", "xXyYZ")


TOPS = ("wg_red", "home_salad", "ink", "wg_yellow", "wg_brass", "pcb", "wg_white", "home_sausage", "blink")


def topping_bar(p, w):
    """Belagtheke: Edelstahlwannen voller RAM, Chips, Schrauben und Basilikum hinter Glas."""
    hw = w * 0.5
    plain(p, (0, 0.05, 0), (w - 0.10, 0.10, 0.50), "ink", "xXzZ")
    soft(p, (0, 0.50, 0), (w, 0.82, 0.58), "od_green", 0.03)
    n = 8
    for i in range(n):                                                      # Rauten aus Fliesen auf der Front
        x = -hw + w * (i + 0.5) / n
        plate(p, [(x, 0.18), (x + 0.15, 0.45), (x, 0.72), (x - 0.15, 0.45)], 0.290, 0.300, "wg_paper", bevel=0.004)
        plate(p, [(x, 0.29), (x + 0.085, 0.45), (x, 0.61), (x - 0.085, 0.45)], 0.300, 0.308, "wg_red", bevel=0.003)
    soft(p, (0, 0.945, 0.02), (w + 0.04, 0.05, 0.74), "wg_oak", 0.014)
    plain(p, (0, 0.976, -0.05), (w - 0.16, 0.014, 0.40), "wg_steel", "xXYzZ")
    for i in range(9):
        x = -hw + 0.24 + i * (w - 0.48) / 8
        plain(p, (x, 0.985, -0.05), (0.29, 0.010, 0.33), "wg_iron", "xXYzZ")
        for k in range(9):                                                  # Belag: kleine Teile, wild durcheinander
            a, b = ((k * 5 + i) % 9) / 9 - 0.44, ((k * 7 + i * 2) % 9) / 9 - 0.44
            size = (0.085, 0.022, 0.030) if i % 3 == 1 else (0.050, 0.030, 0.050)
            p.box((x + a * 0.23, 1.000 + 0.008 * (k % 3), -0.05 + b * 0.26), size, TOPS[i], 0.004, rot=(0.3 * math.sin(k), k * 1.3, 0.2 * math.cos(k)), seg=1)
    # Glas mit Messingstange
    for m in (-1, 1):
        p.tube([(m * (hw - 0.05), 0.96, 0.34), (m * (hw - 0.05), 1.16, 0.30), (m * (hw - 0.05), 1.25, 0.16)], 0.014, "wg_brass", seg=6)
    sheet(p, [(0.335, 0.99), (0.30, 1.16), (0.17, 1.24)], -hw + 0.06, hw - 0.06, "glass", "x", (0, 0, 1))
    p.rod((-hw + 0.05, 1.25, 0.16), (hw - 0.05, 1.25, 0.16), 0.014, "wg_brass", seg=6, r=0.0)
    plate(p, rect(-hw + 0.14, hw - 0.14, 0.765, 0.895), 0.290, 0.308, "wg_walnut", 0.02, bevel=0.004)


def dolci(p, w):
    """Kuchenvitrine: Tiramisu, daneben die Klapptür zur Küche."""
    hw = w * 0.5
    soft(p, (0.19, 0.42, 0), (w - 0.38, 0.84, 0.56), "od_green", 0.03)
    plate(p, rect(-0.80, 1.18, 0.50, 0.76), 0.282, 0.303, "wg_walnut", 0.03, bevel=0.005)
    soft(p, (0.19, 0.865, 0.02), (w - 0.34, 0.045, 0.66), "wg_oak", 0.012)
    for k in range(4):
        put(p, at(-0.55 + k * 0.50, 0.888, 0.02), cake, k)
    soft(p, (-hw + 0.17, 0.62, 0), (0.32, 0.62, 0.05), "wg_plank_c", 0.012)      # Pendeltür
    turned(p, [(0.05, 0.0), (0.05, 0.012), (0.0, 0.014)], "wg_brass", (-hw + 0.17, 0.72, 0.025), 12, "z")


def cake(p, i):
    turned(p, [(0.0, 0.0), (0.07, 0.0), (0.03, 0.02), (0.03, 0.07), (0.19, 0.085), (0.19, 0.092), (0.0, 0.092)], "wg_frost", (0, 0, 0), 18)
    if i % 2:
        for k in range(5):                                                  # Cannoli: aufgerollte Netzkabel
            p.cyl((-0.10 + 0.05 * k, 0.125, 0.02 * (k % 2)), 0.026, 0.18, "shop_bun", "z", seg=8, r=0.004)
            p.cyl((-0.10 + 0.05 * k, 0.125, 0.02 * (k % 2)), 0.017, 0.196, "wg_white", "z", seg=8, r=0.0)
    else:                                                                   # Tiramisu mit Kondensatoren
        soft(p, (0, 0.135, 0), (0.24, 0.085, 0.17), "wg_linen", 0.008)
        plain(p, (0, 0.135, 0), (0.244, 0.022, 0.174), "shop_choco", "xXzZ")
        plain(p, (0, 0.180, 0), (0.236, 0.006, 0.166), "shop_choco", "xXYzZ")
        for k in range(3):
            p.cyl((-0.07 + k * 0.07, 0.205, 0.0), 0.016, 0.045, "wg_blue", "y", seg=8, r=0.003)


def back_table(p, w):
    """Arbeitszeile an der Rückwand der Küche."""
    hw = w * 0.5
    soft(p, (0, 0.44, 0.30), (w, 0.80, 0.56), "wg_steel", 0.015)
    soft(p, (0, 0.875, 0.32), (w + 0.02, 0.05, 0.64), "wg_enamel", 0.012)
    for i in range(6):
        x = -hw + w * (i + 0.5) / 6
        plate(p, rect(x - w / 12 + 0.02, x + w / 12 - 0.02, 0.12, 0.78), 0.578, 0.594, "gate", 0.015, bevel=0.005)
        p.rod((x - 0.12, 0.70, 0.612), (x + 0.12, 0.70, 0.612), 0.010, "steel", seg=6, r=0.0)
    # Teigmaschine mit Rührkorb
    soft(p, (-1.9, 1.02, 0.30), (0.34, 0.24, 0.46), "wg_red", 0.05, seg=2)
    soft(p, (-1.9, 1.28, 0.16), (0.22, 0.46, 0.16), "wg_red", 0.05, seg=2)
    soft(p, (-1.9, 1.52, 0.32), (0.24, 0.18, 0.50), "wg_red", 0.06, seg=2)
    turned(p, [(0.05, 0.0), (0.15, 0.04), (0.17, 0.20), (0.18, 0.205), (0.0, 0.16)], "wg_steel", (-1.9, 1.14, 0.44), 18)
    p.rod((-1.9, 1.45, 0.44), (-1.9, 1.24, 0.44), 0.02, "steel", seg=8, r=0.0)
    # Teigkugeln auf dem Blech, eine davon mit Anschlüssen
    soft(p, (-0.95, 0.912, 0.32), (0.80, 0.020, 0.46), "wg_plank_c", 0.006)
    for k in range(6):
        p.merge(lib.ball(0.075), "wg_linen", Matrix.Translation((-1.22 + (k % 3) * 0.27, 0.955, 0.21 + (k // 3) * 0.22)) @ Matrix.Diagonal((1, 0.62, 1, 1)))
    for k in range(3):
        plain(p, (-0.735 + k * 0.03, 0.955, 0.505), (0.018, 0.016, 0.006), "ink", "xXyYZ")
    p.cyl((-0.10, 0.945, 0.34), 0.034, 0.36, "wg_pine", "x", seg=10, r=0.006)
    for m in (-1, 1):
        p.cyl((-0.10 + m * 0.23, 0.945, 0.34), 0.016, 0.10, "wg_walnut", "x", seg=8, r=0.004)
    for k in range(7):
        can(p, 0.62 + (k % 4) * 0.19, 0.90 + (0.196 if k > 3 else 0.0), 0.24 + (0.0 if k < 4 else 0.02), k)
    # Pasta-Presse, die Flachbandkabel macht
    soft(p, (1.75, 1.02, 0.30), (0.30, 0.22, 0.26), "wg_brass", 0.03)
    p.rod((1.92, 1.04, 0.30), (2.02, 1.04, 0.30), 0.012, "steel", seg=6, r=0.0)
    p.rod((2.02, 1.04, 0.30), (2.02, 1.16, 0.38), 0.012, "wg_walnut", seg=6, r=0.0)
    for k in range(8):
        sheet(p, [(0.43, 0.98), (0.50, 0.95), (0.56, 0.905), (0.60, 0.902)], 1.63 + k * 0.03, 1.654 + k * 0.03, ("wg_red", "wg_yellow", "wg_blue", "wg_green")[k % 4], "x", (0, 1, 1))
    # Wandborde mit Flaschen und Töpfen
    for y in (1.95, 2.35):
        soft(p, (0.35, y, 0.15), (4.4, 0.035, 0.28), "wg_oak", 0.008)
        for m in (-1.5, 0.0, 1.5):
            plain(p, (0.35 + m, y - 0.07, 0.10), (0.03, 0.12, 0.18), "wg_iron", "xXyZ")
    for k in range(12):
        x = -1.65 + k * 0.36
        if k % 3 == 2:
            turned(p, [(0.0, 0.0), (0.11, 0.0), (0.12, 0.03), (0.12, 0.15), (0.125, 0.155), (0.0, 0.13)], "copper", (x, 1.968, 0.16), 14)
        else:
            bottle(p, x, 1.968, 0.15, ("gar_bottle", "wg_yellow", "wg_sofa")[k % 3])
        if k % 2:
            can(p, x - 0.1, 2.368, 0.15, k)
        else:
            turned(p, [(0.0, 0.0), (0.07, 0.0), (0.08, 0.06), (0.05, 0.17), (0.06, 0.20), (0.0, 0.18)], ("wg_terra", "wg_blue", "wg_white")[k % 3], (x - 0.1, 2.368, 0.15), 12)


def bottle(p, x, y, z, mat, t=0.30):
    turned(p, [(0.0, 0.0), (0.045, 0.0), (0.047, t * 0.55), (0.018, t * 0.74), (0.018, t * 0.94), (0.0, t * 0.94)], mat, (x, y, z), 10)
    turned(p, [(0.020, t * 0.90), (0.020, t), (0.0, t)], "wg_card", (x, y, z), 8)
    turned(p, [(0.0485, t * 0.16), (0.0485, t * 0.44)], "wg_paper", (x, y, z), 10)


def oven(p):
    """Holzofen: gemauerte Kuppel, im Feuer steht ein Server; Kamin durch die Decke."""
    x, z = OVEN
    put(p, at(x, FLOOR, z), oven_body)
    note("oven", x, FLOOR + 0.52, z + 1.082, 0.0, 1.30, 0.22)
    note("oven_temp", x + 0.94, FLOOR + 1.62, z + 1.082, 0.0, 0.26, 0.10)


def oven_body(p):
    soft(p, (0, 0.46, 0), (2.44, 0.92, 2.06), "wg_terra", 0.03)
    for r in range(4):                                                      # Ziegel im Sockel
        for k in range(9):
            x = -1.08 + k * 0.27 + (0.135 if r % 2 else 0.0)
            if x < 1.12 and not (abs(x) < 0.78 and r in (1, 2)):
                plate(p, rect(x - 0.122, x + 0.122, 0.07 + r * 0.21, 0.25 + r * 0.21), 1.03, 1.046, ("ind_rust", "home_terra", "wg_terra", "land_rust")[(k * 3 + r) % 4], bevel=0.005)
    plate(p, rect(-0.72, 0.72, 0.36, 0.70), 1.026, 1.078, "wg_walnut", 0.03, bevel=0.006)
    soft(p, (0, 0.955, 0.10), (2.52, 0.08, 2.24), "home_stone", 0.02)
    # Kuppel aus sieben Ziegelreihen
    prof = []
    for k in range(9):
        a = k * math.pi * 0.5 / 8
        prof.append((1.10 * math.cos(a), 1.0 + 1.28 * math.sin(a)))
    for k in range(8):
        turned(p, [prof[k], prof[k + 1]], ("wg_plaster", "wg_linen")[k % 2], (0, 0, -0.05), 26)
    # Vorbau mit Bogen
    arch = [(-0.62, 1.0), (-0.62, 1.40)] + [(0.62 * math.cos(a), 1.40 + 0.42 * math.sin(a)) for a in (math.pi - math.pi * i / 10 for i in range(1, 10))] + [(0.62, 1.40), (0.62, 1.0)]
    outer = [(-0.86, 1.0), (-0.86, 1.42)] + [(0.86 * math.cos(a), 1.42 + 0.60 * math.sin(a)) for a in (math.pi - math.pi * i / 10 for i in range(1, 10))] + [(0.86, 1.42), (0.86, 1.0)]
    for i in range(len(arch) - 1):                                          # Bogensteine
        m = ("home_terra", "ind_rust", "land_rust")[i % 3]
        plate(p, [outer[i], outer[i + 1], arch[i + 1], arch[i]], 0.52, 1.03, m, bevel=0.008)
    poly(p, arch, 0.42, "wg_black")
    plain(p, (0, 1.004, 0.72), (1.22, 0.010, 0.60), "od_scorch", "Y")
    # Glut, Scheite, Flammen
    for k in range(9):
        p.merge(lib.ball(0.055 + 0.02 * (k % 3)), ("od_ember", "wg_ember", "od_scorch")[k % 3], Matrix.Translation((-0.50 + 0.035 * k, 1.03, 0.52 + 0.05 * (k % 2))))
    for k in range(3):
        p.rod((-0.56 + 0.05 * k, 1.07 + 0.05 * k, 0.50), (-0.22 + 0.05 * k, 1.10 + 0.05 * k, 0.60), 0.045, "bark", seg=7, r=0.0)
    for k, (fx, t) in enumerate(((-0.48, 0.30), (-0.36, 0.44), (-0.24, 0.34), (-0.42, 0.20), (-0.30, 0.24))):
        pts = [(fx - 0.07, 1.10), (fx + 0.07, 1.10), (fx + 0.075, 1.10 + t * 0.35), (fx + 0.02, 1.10 + t), (fx - 0.06, 1.10 + t * 0.45)]
        poly(p, pts, 0.60 + 0.012 * k, ("od_flame", "wg_ember", "wg_star")[k % 3])
    # Server auf dem Blech, gut durch
    put(p, at(0.24, 1.012, 0.74, 0.12), hot_server)
    # Kamin, Thermometer, Schieber
    turned(p, [(0.30, 2.18), (0.24, 2.42), (0.22, CEIL - FLOOR)], "wg_iron", (0, 0, 0.35), 16)
    turned(p, [(0.27, 2.86), (0.285, 2.88), (0.285, 2.96), (0.27, 2.98)], "wg_brass", (0, 0, 0.35), 16)
    turned(p, [(0.17, 0.0), (0.17, 0.045), (0.15, 0.05), (0.0, 0.045)], "wg_brass", (0.94, 1.62, 1.02), 18, "z")
    turned(p, [(0.145, 0.0515), (0.0, 0.0525)], "wg_white", (0.94, 1.62, 1.02), 18, "z")
    for m, lean in ((-1.10, 0.10), (1.17, -0.06)):
        put(p, at(m, 0.0, 1.13, 0, -0.06, lean), peel)
    # Holzstapel
    for k in range(15):
        r, c = k // 3, k % 3
        p.cyl((-1.70, 0.09 + r * 0.17, -0.55 + c * 0.42 + (0.08 if r % 2 else 0.0)), 0.085, 0.34, "bark", "x", seg=8, r=0.0)
        poly_at = at(-1.53, 0.09 + r * 0.17, -0.55 + c * 0.42 + (0.08 if r % 2 else 0.0), math.pi * 0.5)
        put(p, poly_at, poly, disc(8, 0.070), 0.0015, "wg_pine")


def hot_server(p):
    turned(p, [(0.0, 0.0), (0.33, 0.0), (0.35, 0.012), (0.0, 0.010)], "wg_steel", (0, 0, 0), 22)
    soft(p, (0, 0.075, 0), (0.46, 0.11, 0.42), "rack_dark", 0.012)
    plain(p, (0, 0.075, 0.2115), (0.43, 0.085, 0.004), "frame", "Z")
    for k in range(6):
        plain(p, (-0.165 + k * 0.052, 0.075, 0.2145), (0.040, 0.066, 0.004), "engine", "xXyYZ")
        plain(p, (-0.165 + k * 0.052, 0.050, 0.2170), (0.010, 0.008, 0.002), "led" if k % 3 else "od_flame", "Z")
    for k in range(5):                                                      # Käse läuft über die Kante
        x = -0.18 + k * 0.09
        poly(p, [(x - 0.035, 0.134), (x + 0.035, 0.134), (x + 0.022, 0.100 - 0.012 * (k % 3)), (x - 0.014, 0.094 - 0.012 * (k % 3))][::-1], 0.2195, "wg_yellow")
    plain(p, (0, 0.1325, 0.02), (0.44, 0.006, 0.38), "wg_yellow", "xXYzZ")
    for k in range(5):
        turned(p, [(0.040, 0.0), (0.040, 0.008), (0.0, 0.010)], "wg_red", (-0.15 + 0.075 * k, 0.1355, -0.08 + 0.12 * (k % 2)), 10)
    for k in range(3):
        p.box((-0.10 + 0.10 * k, 0.146, 0.10 - 0.05 * k), (0.06, 0.004, 0.03), "home_leaf_dark", 0.0, rot=(0.2, k, 0.1))


def peel(p):
    """Pizzaschieber, angelehnt."""
    plate(p, [(-0.16, 1.42), (0.16, 1.42), (0.17, 1.70), (0.10, 1.82), (-0.10, 1.82), (-0.17, 1.70)], -0.008, 0.008, "wg_steel", 0.03)
    p.rod((0, 0.02, 0), (0, 1.46, 0), 0.016, "wg_pine", seg=8, r=0.0)


def show_table(p):
    """Runder Tisch mit Karotuch und Drehteller, den Server darauf setzt das Spiel."""
    x, z = SHOW
    cloth(p, x, z, 0.60, 0.92, True)
    turned(p, [(0.0, 0.925), (0.14, 0.925), (0.05, 0.945), (0.05, 0.965), (0.40, 0.972), (0.42, 0.982), (0.0, 0.982)], "wg_brass", (x, FLOOR, z), 26)
    turned(p, [(0.43, 0.985), (0.43, 1.42), (0.38, 1.54), (0.24, 1.60), (0.0, 1.62)], "glass", (x, FLOOR, z), 26)
    p.merge(lib.ball(0.035), "wg_brass", Matrix.Translation((x, FLOOR + 1.65, z)))
    put(p, at(x, FLOOR + 0.62, z + 0.695, 0, -0.06), plate, rect(-0.27, 0.27, -0.10, 0.10), 0.0, 0.012, "shop_board", 0.012)
    note("show", x, FLOOR + 0.6212, z + 0.7085, 0.0, 0.48, 0.16, -0.06)


def cloth(p, x, z, r, y, long=False):
    """Karierte Tischdecke auf einem runden Tisch: Felder im Kranz, abwechselnd rot und weiß, mit Falten am Rand."""
    n = 24
    rings = [0.0, r * 0.34, r * 0.67, r]
    for i in range(1, 3 + 1):
        for k in range(n):
            a, b = k * math.tau / n, (k + 1) * math.tau / n
            pts = [(x + q * math.cos(t), FLOOR + y, z + q * math.sin(t)) for q, t in ((rings[i - 1], a), (rings[i], a), (rings[i], b), (rings[i - 1], b))]
            _face(p, pts if rings[i - 1] > 0 else pts[1:], (0, 1, 0), "wg_red" if (i + k) % 2 else "wg_white")
    low = [y - 0.13, y - 0.28] + ([y - 0.50, y - 0.74] if long else [])
    tops = [y, *low]
    for i in range(len(low)):
        for k in range(n):
            a, b = k * math.tau / n, (k + 1) * math.tau / n
            def edge(j, t, q):
                wave = r + 0.012 * j + 0.018 * j * (1 if q % 2 else -0.4)
                return (x + wave * math.cos(t), FLOOR + tops[j], z + wave * math.sin(t))
            _face(p, [edge(i, a, k), edge(i, b, k + 1), edge(i + 1, b, k + 1), edge(i + 1, a, k)], (math.cos((a + b) / 2), 0, math.sin((a + b) / 2)), "wg_red" if (i + k) % 2 else "wg_white")
    turned(p, [(0.0, 0.0), (0.27, 0.0), (0.27, 0.02), (0.05, 0.05), (0.04, y - 0.03)], "wg_iron", (x, FLOOR, z), 16)


def _face(p, pts, out, mat):
    import bmesh
    from mathutils import Vector
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new(q) for q in pts])
    f.normal_update()
    if f.normal.dot(Vector(out)) < 0.0:
        f.normal_flip()
    p.merge(bm, mat)


def bistro(p, i):
    """Tisch für zwei: Decke, Kerze in der Flasche, ein Gericht des Hauses, zwei Stühle."""
    s2 = lib.Part("tmp")
    cloth(s2, 0.0, 0.0, 0.46, 0.79)
    import bmesh
    bmesh.ops.translate(s2.bm, vec=(0, -FLOOR, 0), verts=s2.bm.verts)
    h._absorb(p, s2.bm)
    for m in (-1, 1):
        put(p, at(m * 0.80, 0, 0, -m * math.pi * 0.5), chair)
    # Korbflasche mit Kerze
    turned(p, [(0.0, 0.0), (0.055, 0.0), (0.068, 0.05), (0.062, 0.10)], "wg_card", (0, 0.793, -0.20), 12)
    turned(p, [(0.060, 0.10), (0.050, 0.14), (0.018, 0.19), (0.018, 0.25), (0.0, 0.25)], "gar_bottle", (0, 0.793, -0.20), 12)
    turned(p, [(0.014, 0.25), (0.014, 0.37), (0.0, 0.37)], "wg_paper", (0, 0.793, -0.20), 8)
    turned(p, [(0.0, 0.37), (0.012, 0.39), (0.0, 0.43)], "wg_star", (0, 0.793, -0.20), 8)
    turned(p, [(0.0, 0.0), (0.17, 0.0), (0.21, 0.018), (0.20, 0.020), (0.0, 0.007)], "wg_white", (0, 0.793, 0.14), 20)
    if i == 0:                                                              # Spaghetti: Patchkabel, dazu Fleischbällchen aus Kühlkörpern
        for k in range(9):
            s.with_ring(p, (0.03 * math.sin(k * 2.0), 0.825 + 0.007 * k, 0.14 + 0.03 * math.cos(k * 1.7)), (0.3 * math.sin(k), 0, 0.3 * math.cos(k * 1.3)), 0.085 - 0.004 * k, 0.009, ("wg_yellow", "wg_yellow", "blink")[k % 3])
        for k in range(3):
            p.merge(lib.ball(0.030), "home_steak", Matrix.Translation((0.05 * math.cos(k * 2.1), 0.90, 0.14 + 0.05 * math.sin(k * 2.1))))
    else:                                                                   # Pizza mit 24 Laufwerken
        turned(p, [(0.0, 0.0), (0.165, 0.0), (0.175, 0.014), (0.160, 0.024), (0.145, 0.014), (0.0, 0.014)], "shop_bun", (0, 0.803, 0.14), 20)
        turned(p, [(0.146, 0.0155), (0.0, 0.017)], "wg_yellow", (0, 0.803, 0.14), 20)
        for k in range(7):
            p.box((0.095 * math.cos(k * 0.9), 0.825, 0.14 + 0.095 * math.sin(k * 0.9)), (0.036, 0.008, 0.026), ("ink", "pcb")[k % 2], 0.0, rot=(0, k, 0))
    for m in (-1, 1):
        plain(p, (m * 0.27, 0.796, 0.14), (0.014, 0.005, 0.17), "wg_steel", "xXYzZ")


def chair(p):
    for x in (-0.17, 0.17):
        for z in (-0.16, 0.17):
            p.rod((x, 0.0, z), (x * 0.92, 0.45, z * 0.92), 0.018, "wg_walnut", seg=6, r=0.0)
        p.tube([(x, 0.45, -0.17), (x, 0.72, -0.20), (x * 0.9, 0.92, -0.23)], 0.018, "wg_walnut", seg=6)
    turned(p, [(0.0, 0.0), (0.21, 0.0), (0.22, 0.015), (0.21, 0.032), (0.0, 0.030)], "wg_pine", (0, 0.45, 0), 16)
    for y in (0.62, 0.76, 0.89):
        soft(p, (0, y, -0.20 - (y - 0.62) * 0.10), (0.34, 0.055, 0.022), "wg_walnut", 0.006)


def front_windows(p):
    """Auslage: Turm aus Pizzakartons, Dosenpyramide, Knoblauch, ein Server auf der Etagere, Mehlsäcke."""
    for m in (-1, 1):
        a, b = sorted((m * 1.85, m * 6.55))
        soft(p, ((a + b) * 0.5, FLOOR + 0.23, -0.72), (b - a, 0.46, 0.86), "wg_plank_c", 0.014)
        soft(p, ((a + b) * 0.5, FLOOR + 0.475, -0.72), (b - a + 0.02, 0.035, 0.88), "wg_pine", 0.008)
    y = FLOOR + 0.4935
    for k in range(9):                                                      # Turm aus Pizzakartons, leicht schief: PCIe von Pisa
        xf = at(-5.75 + 0.030 * k, y + k * 0.078, -0.72, 0.05 * math.sin(k * 1.9), 0, -0.035)
        put(p, xf, soft, (0, 0.038, 0), (0.58, 0.072, 0.58), "wg_card" if k % 3 else "wg_white", 0.006)
        put(p, xf, quad, -0.10, 0.10, 0.018, 0.058, 0.2915, "wg_red" if k % 2 else "od_green")
    for r in range(4):
        for k in range(5 - r):
            can(p, -4.62 + r * 0.095 + k * 0.19, y + r * 0.196, -0.62, k + r)
    put(p, at(-3.05, y, -0.70, 0.1), etagere)
    put(p, at(-2.20, y, -0.66, 0.4), flour_sack, 0.46)
    put(p, at(2.35, y, -0.66, -0.2), flour_sack, 0.50)
    put(p, at(3.15, y, -0.66, 0.1), etagere)
    for k in range(5):
        bottle(p, 3.95 + k * 0.17, y, -0.62 - 0.12 * (k % 2), ("gar_bottle", "wg_sofa", "wg_yellow")[k % 3], 0.40)
    put(p, at(5.45, y, -0.70, 0.0), tomato_crate)
    put(p, at(6.18, y, -0.68, 0.0), herb_pot)


def etagere(p):
    """Zwei Etagen: unten Cannoli-Kabel, oben ein 1U-Server mit Basilikum."""
    turned(p, [(0.0, 0.0), (0.16, 0.0), (0.03, 0.03), (0.02, 0.12), (0.30, 0.135), (0.31, 0.145), (0.0, 0.145)], "wg_brass", (0, 0, 0), 22)
    p.rod((0, 0.14, 0), (0, 0.36, 0), 0.014, "wg_brass", seg=8, r=0.0)
    turned(p, [(0.0, 0.35), (0.30, 0.35), (0.31, 0.36), (0.0, 0.36)], "wg_brass", (0, 0, 0), 22)
    for k in range(7):
        s.with_ring(p, (0.20 * math.cos(k * 0.9), 0.165, 0.20 * math.sin(k * 0.9)), (0, 0, 0), 0.052, 0.014, ("wg_blue", "wg_yellow", "wg_red")[k % 3])
    put(p, at(0, 0.352, 0), hot_server)


def tomato_crate(p):
    for m in (-1, 1):
        for y in (0.04, 0.13):
            plain(p, (0, y, m * 0.20), (0.62, 0.07, 0.016), "wg_pine")
            plain(p, (m * 0.302, y, 0), (0.016, 0.07, 0.384), "wg_pine", "xXyY")
    plain(p, (0, 0.012, 0), (0.60, 0.012, 0.38), "wg_card", "Y")
    for k in range(15):
        c = (-0.23 + (k % 5) * 0.115, 0.15 + 0.012 * (k % 2), -0.12 + (k // 5) * 0.12)
        p.merge(lib.ball(0.058), "city_red" if k % 6 else "home_salad", Matrix.Translation(c))
        p.box((c[0], c[1] + 0.056, c[2]), (0.05, 0.006, 0.05), "home_leaf_dark", 0.0, rot=(0, k, 0))


def herb_pot(p):
    turned(p, [(0.0, 0.0), (0.10, 0.0), (0.13, 0.18), (0.145, 0.185), (0.145, 0.215), (0.12, 0.215), (0.0, 0.19)], "wg_terra", (0, 0, 0), 14)
    for k in range(12):
        a, r = k * 2.4, 0.05 + 0.10 * ((k * 5) % 7) / 7
        h.puff(p, (r * math.cos(a), 0.28 + 0.05 * (k % 4), r * math.sin(a)), 0.055, ("home_leaf", "home_leaf_dark")[k % 2], 1, 0.6)


def scooter_corner(p):
    put(p, at(-3.35, FLOOR, -8.05, 0.12), scooter)
    note("scooter", -3.35 - 0.62 * math.cos(0.12), FLOOR + 1.03, -8.05 + 0.62 * math.sin(0.12) + 0.262, 0.12, 0.44, 0.30)
    put(p, at(-6.72, FLOOR, -8.25), fridge)
    note("fridge", -6.72, FLOOR + 1.93, -7.838, 0.0, 0.68, 0.14)
    for x, z, t, a in ((-5.18, -8.66, 0.50, 0.3), (-4.72, -8.58, 0.46, -0.4), (-4.95, -8.60, 0.44, 1.2)):
        put(p, at(x, FLOOR + (0.44 if a > 1.0 else 0.0), z, a), flour_sack, t)
    # Weinfass mit Kabeltrommel darauf
    put(p, at(6.62, FLOOR, -1.95), barrel)
    note("barrel", 6.62 - 0.392, FLOOR + 0.50, -1.95, -math.pi * 0.5, 0.40, 0.24)


def barrel(p):
    turned(p, [(0.0, 0.0), (0.29, 0.0), (0.36, 0.26), (0.385, 0.46), (0.36, 0.68), (0.29, 0.92), (0.0, 0.92)], "wg_plank_c", (0, 0, 0), 20)
    for y, r in ((0.10, 0.324), (0.28, 0.366), (0.66, 0.366), (0.84, 0.316)):
        turned(p, [(r, y - 0.022), (r + 0.004, y + 0.022)], "wg_iron", (0, 0, 0), 20)
    put(p, at(-0.386, 0.50, 0, -math.pi * 0.5), plate, rect(-0.22, 0.22, -0.14, 0.14), -0.01, 0.003, "wg_walnut", 0.02)
    turned(p, [(0.0, 0.0), (0.13, 0.0), (0.13, 0.02), (0.06, 0.02), (0.06, 0.12), (0.13, 0.12), (0.13, 0.14), (0.0, 0.14)], "wg_pine", (0, 0.92, 0), 16)
    turned(p, [(0.105, 0.025), (0.11, 0.07), (0.105, 0.115)], "wg_red", (0, 0.92, 0), 16)
    bottle(p, 0.19, 0.92, 0.14, "gar_bottle", 0.34)


def fridge(p):
    """Getränkekühlschrank „Cold Boot“."""
    soft(p, (0, 1.05, 0), (0.86, 2.08, 0.80), "wg_red", 0.03, seg=2)
    plate(p, rect(-0.38, 0.38, 1.82, 2.03), 0.396, 0.410, "wg_white", 0.03)
    plain(p, (0, 0.98, 0.4015), (0.70, 1.46, 0.004), "wg_black", "Z")
    for r in range(4):
        y = 0.32 + r * 0.36
        plain(p, (0, y, 0.406), (0.68, 0.012, 0.006), "wg_steel", "yYZ")
        for k in range(7):
            x = -0.27 + k * 0.09
            m = ("wg_blue", "od_green", "wg_yellow", "wg_red")[(r + (k // 2)) % 4]
            quad(p, x - 0.030, x + 0.030, y + 0.008, y + 0.19, 0.4085, m)
            quad(p, x - 0.014, x + 0.014, y + 0.19, y + 0.24, 0.4085, "wg_steel")
            quad(p, x - 0.030, x + 0.030, y + 0.07, y + 0.12, 0.4100, "wg_white")
    frame(p, -0.35, 0.35, 0.25, 1.71, [(-0.03, 0.412), (-0.03, 0.424), (0.02, 0.424), (0.024, 0.40)], "wg_steel")
    p.rod((0.31, 0.80, 0.455), (0.31, 1.20, 0.455), 0.012, "wg_steel", seg=6, r=0.0)


def scooter(p):
    """Lieferroller in Mint, hinten die Thermobox für Server; steht mit der Nase nach links (−X)."""
    body = "gas_teal"
    for x in (-0.62, 0.60):                                                 # Räder
        turned(p, [(0.10, -0.045), (0.19, -0.045), (0.215, -0.02), (0.215, 0.02), (0.19, 0.045), (0.10, 0.045)], "wg_black", (x, 0.215, 0), 20, "z")
        turned(p, [(0.0, -0.040), (0.105, -0.036), (0.105, 0.036), (0.0, 0.040)], "wg_steel", (x, 0.215, 0), 16, "z")
    # Heck, Trittbrett, Beinschild
    p.merge(lib.ball(0.30), body, Matrix.Translation((0.52, 0.50, 0)) @ Matrix.Diagonal((1.25, 0.82, 0.62, 1)))
    soft(p, (0.02, 0.25, 0), (0.74, 0.07, 0.34), body, 0.03)
    for k in range(4):
        plain(p, (0.0, 0.2875, -0.12 + k * 0.08), (0.52, 0.006, 0.03), "wg_iron", "xXYzZ")
    put(p, at(-0.40, 0.30, 0, math.pi * 0.5, 0.20), plate, [(-0.20, 0.0), (0.20, 0.0), (0.24, 0.30), (0.16, 0.62), (-0.16, 0.62), (-0.24, 0.30)], -0.02, 0.02, body, 0.05, bevel=0.01)
    p.merge(lib.ball(0.17), body, Matrix.Translation((-0.63, 0.34, 0)) @ Matrix.Diagonal((1.3, 0.75, 0.62, 1)))      # Schutzblech
    p.rod((-0.62, 0.30, 0), (-0.47, 0.98, 0), 0.030, body, seg=8, r=0.0)
    p.tube([(-0.47, 0.98, -0.30), (-0.50, 1.02, -0.12), (-0.50, 1.02, 0.12), (-0.47, 0.98, 0.30)], 0.018, "wg_steel", seg=6)
    for m in (-1, 1):
        p.cyl((-0.465, 0.975, m * 0.32), 0.026, 0.11, "wg_black", "z", seg=8, r=0.005)
        p.rod((-0.49, 1.02, m * 0.17), (-0.46, 1.20, m * 0.23), 0.006, "wg_steel", seg=5, r=0.0)
        turned(p, [(0.0, -0.01), (0.062, -0.008), (0.062, 0.008), (0.0, 0.012)], "wg_steel", (-0.46, 1.24, m * 0.23), 14, "x")
    p.merge(lib.ball(0.105), body, Matrix.Translation((-0.52, 1.00, 0)))
    turned(p, [(0.0, -0.020), (0.070, -0.006), (0.080, 0.0)], "wg_star", (-0.612, 1.00, 0), 14, "x")
    soft(p, (0.32, 0.765, 0), (0.52, 0.09, 0.26), "wg_sofa", 0.035, seg=2)
    # Thermobox
    soft(p, (0.72, 1.00, 0), (0.50, 0.44, 0.50), "wg_red", 0.03, seg=2)
    plain(p, (0.72, 0.80, 0), (0.46, 0.05, 0.42), "wg_iron", "xXyzZ")
    plate(p, rect(0.52, 0.92, 0.88, 1.12), 0.248, 0.256, "wg_white", 0.03)
    turned(p, [(0.0, -0.012), (0.045, -0.010), (0.045, 0.012)], "rear", (0.875, 0.52, 0), 12, "x")
    p.rod((0.06, 0.24, 0.16), (0.02, 0.01, 0.26), 0.012, "wg_steel", seg=6, r=0.0)


def walls(p):
    """Bilder, Tafel mit dem Tagesmenü, Tür zum Lager, Feuerlöscher, Uhr."""
    for key, x, y, z, yaw, w, t, paper in (
            ("poster_nonna", HX, 1.95, -2.55, -math.pi * 0.5, 0.74, 0.96, "wg_paper"),
            ("poster_pisa", HX, 2.02, -3.75, -math.pi * 0.5, 0.66, 0.84, "wg_sky"),
            ("poster_uptime", HX, 1.92, -4.75, -math.pi * 0.5, 0.70, 0.92, "wg_yellow"),
            ("poster_delivery", -3.60, 2.20, Z1, 0.0, 0.92, 0.80, "wg_paper"),
            ("poster_stars", -HX, 2.05, -1.35, math.pi * 0.5, 0.62, 0.80, "wg_paper")):
        put(p, at(x, y, z, yaw), s.poster, w, t, paper, "wg_walnut")
        note(key, x + 0.0095 * math.sin(yaw), y, z + 0.0095 * math.cos(yaw), yaw, w - 0.12, t - 0.14)
    put(p, at(-1.95, FLOOR, Z1), h.panel_door, 0.92, 2.08, "wg_petrol", "wg_trim", "window", "wg_brass", 2, True, -0.034)
    put(p, at(-1.95, FLOOR + 0.98, Z1 + 0.036), plate, rect(-0.27, 0.27, -0.085, 0.085), 0.0, 0.010, "wg_paper", 0.012)
    note("cellar", -1.95, FLOOR + 0.98, Z1 + 0.0475, 0.0, 0.48, 0.13)
    put(p, at(-5.75, FLOOR, Z1), s.extinguisher)
    turned(p, [(0.24, 0.0), (0.24, 0.045), (0.205, 0.050), (0.200, 0.028), (0.0, 0.028)], "wg_walnut", (-1.95, 2.72, Z1), 26, "z")
    turned(p, [(0.200, 0.0285), (0.0, 0.0295)], "wg_paper", (-1.95, 2.72, Z1), 26, "z")
    note("clock", -1.95, 2.72, Z1 + 0.031, 0.0, 0.32, 0.12)
    # Teller an der Wand, bemalt mit Leiterbahnen
    for k in range(4):
        y, z = 2.72 + 0.14 * (k % 2), -5.75 - k * 0.52
        put(p, at(HX, y, z, -math.pi * 0.5), turned, [(0.19, 0.0), (0.21, 0.02), (0.13, 0.012), (0.0, 0.012)], ("wg_blue", "wg_red", "od_green", "wg_yellow")[k], (0, 0, 0), 20, "z")
        put(p, at(HX, y, z, -math.pi * 0.5), turned, [(0.125, 0.0135), (0.0, 0.0145)], "wg_white", (0, 0, 0), 16, "z")
        for j in range(4):
            put(p, at(HX, y, z, -math.pi * 0.5, 0, j * math.pi * 0.5), plain, (0.0, 0.07, 0.0155), (0.014, 0.08, 0.002), "wg_blue", "Z")
    for m, z in ((-HX, -7.75), (HX, -6.4)):
        yaw = math.pi * 0.5 if m < 0 else -math.pi * 0.5
        put(p, at(m, 2.2, z, yaw), sconce)
    put(p, at(-1.20, 1.70, Z0 - 0.002, math.pi), plate, rect(-0.16, 0.16, -0.12, 0.12), 0.0, 0.006, "wg_yellow", 0.012)
    note("camera", -1.20, 1.70, Z0 - 0.0095, math.pi, 0.28, 0.19)
    for x, z in ((-5.4, -1.7), (5.8, -6.8)):
        put(p, at(x, CEIL, z), s.camera_dome)


def sconce(p):
    turned(p, [(0.07, 0.0), (0.07, 0.015), (0.0, 0.02)], "wg_brass", (0, 0, 0), 14, "z")
    p.tube([(0, 0, 0.02), (0, -0.04, 0.10), (0, 0.02, 0.17), (0, 0.08, 0.17)], 0.010, "wg_brass", seg=6)
    turned(p, [(0.055, 0.08), (0.095, 0.20)], "wg_shade", (0, 0, 0.17), 14)


def hanging(p):
    """Menütafeln über der Theke, Salami und Knoblauch, Wimpelketten in den Farben des Hauses."""
    z = -6.12
    for k, x in enumerate((0.10, 2.12, 4.14)):
        plate(p, rect(x - 0.97, x + 0.97, 2.30, 3.06), z - 0.025, z, "shop_board", 0.02)
        frame(p, x - 0.95, x + 0.95, 2.32, 3.04, [(-0.02, z + 0.002), (-0.02, z + 0.018), (0.035, z + 0.018), (0.04, z - 0.03)], "wg_oak")
        for m in (-1, 1):
            p.rod((x + m * 0.75, 3.06, z - 0.01), (x + m * 0.75, CEIL, z - 0.01), 0.008, "wg_iron", seg=5, r=0.0)
        note("menu_%s" % "abc"[k], x, 2.68, z + 0.0035, 0.0, 1.78, 0.62)
    # Stange mit Würsten: Isolierschlauch, geräuchert
    p.rod((-1.35, 2.62, -5.55), (-1.35, 2.62, -8.4), 0.016, "wg_iron", seg=6, r=0.0)
    for k in range(9):
        zz = -5.75 - k * 0.30
        t = 0.34 + 0.12 * ((k * 3) % 4) / 4
        p.rod((-1.35, 2.61, zz), (-1.35, 2.50, zz), 0.004, "wg_card", seg=4, r=0.0)
        if k % 3 == 2:                                                      # Knoblauchzopf
            for j in range(6):
                p.merge(lib.ball(0.050), "wg_white", Matrix.Translation((-1.35 + 0.035 * (1 if j % 2 else -1), 2.46 - j * 0.066, zz + 0.02 * math.sin(j * 2))))
        else:
            p.cyl((-1.35, 2.50 - t * 0.5, zz), 0.042, t, ("wg_sofa", "home_sausage", "wg_iron")[k % 3], "y", seg=9, r=0.03)
            for j in range(3):
                turned(p, [(0.0435, -0.006), (0.0435, 0.006)], "wg_linen", (-1.35, 2.50 - t * (0.25 + 0.25 * j), zz), 9)
    for a, b in (((-HX, 3.0, -1.9), (HX, 3.0, -2.6)), ((HX, 3.0, -4.6), (-HX, 3.0, -5.3))):
        bunting(p, a, b, 24)


def bunting(p, a, b, n):
    from mathutils import Vector
    a, b = Vector(a), Vector(b)
    d = (b - a) / n
    yaw = -math.atan2(d.z, d.x)
    pts = []
    for i in range(n + 1):
        q = a + d * i
        q.y -= 0.34 * (1.0 - (2.0 * i / n - 1.0) ** 2)
        pts.append(q)
    p.tube([tuple(q) for q in pts], 0.004, "wg_iron", seg=4)
    for i in range(n):
        c = (pts[i] + pts[i + 1]) * 0.5
        w = d.length * 0.38
        for back in (False, True):
            put(p, at(c.x, c.y - 0.004, c.z, yaw, 0.10 * math.sin(i * 1.7)), poly, [(-w, 0.0), (w, 0.0), (0.0, -0.26)], -0.0015 if back else 0.0015, FLAG[i % 3], back)


def lamps(p):
    """Emaillelampen an langen Kabeln über Tischen und Theke, Lichterkette am Fenster."""
    for x, z in PANELS:
        p.rod((x, CEIL, z), (x, 2.84, z), 0.007, "wg_iron", seg=5, r=0.0)
        turned(p, [(0.0, 0.10), (0.05, 0.09), (0.08, 0.02), (0.26, -0.08), (0.262, -0.09), (0.0, 0.0)], "od_green", (x, 2.76, z), 22)
        p.merge(lib.ball(0.062), "lamp", Matrix.Translation((x, 2.70, z)))
    for m in (-1, 1):
        pts = [(m * (1.6 + 5.2 * i / 14), 2.62 - 0.10 * math.sin(math.pi * i / 14 * 3) ** 2, -0.34) for i in range(15)]
        p.tube(pts, 0.004, "wg_iron", seg=4)
        for x, y, z in pts:
            p.merge(lib.ball(0.026), "shop_bulb", Matrix.Translation((x, y - 0.03, z)))


# --- Haus -----------------------------------------------------------------------------------------

def shell(p):
    house.walls(p, OUT, DEEP, HIGH, WINDOWS, "wg_plaster", "wg_trim", "wg_plaster", "home_stone")
    for q in WINDOWS:
        house.shop_window(p, q, "od_green", "wg_oak", 3, 0.40)
    house.door_frame(p, "od_green", "home_stone")
    for m in (-1, 1):
        house.awning(p, m * 4.15 - 2.65, m * 4.15 + 2.65, 2.92, 1.05, 0.42, FLAG, 0.44)
    # Blumenkästen unter den Fenstern, Ziegelsäulen neben der Tür, bröckelnder Putz
    for m in (-1, 1):
        put(p, at(m * 4.15, 0.50, 0.12), h.flower_box, 4.4, "wg_oak", "home_leaf", ("wg_red", "wg_white"))
        for r in range(11):
            for k in range(2):
                x = m * (1.22 + 0.19 * k + (0.06 if r % 2 else 0.0))
                plate(p, rect(x - 0.085, x + 0.085, 0.40 + r * 0.20, 0.57 + r * 0.20), 0.0, 0.030, ("ind_rust", "home_terra", "wg_terra", "land_rust")[(r * 3 + k) % 4], bevel=0.006)
        put(p, at(m * 1.28, 2.70, 0.03), h.wall_lamp, "wg_iron", "light", 1.3)
    for x, y in ((-6.95, 2.0), (-6.72, 1.80), (-7.05, 1.62), (6.95, 1.10), (6.76, 0.92), (7.08, 3.15), (6.84, 3.35)):
        plate(p, rect(x - 0.10, x + 0.10, y - 0.07, y + 0.07), 0.0, 0.014, ("ind_rust", "home_terra", "wg_terra")[int(abs(x * 10)) % 3], bevel=0.004)
    # Aufsteller mit dem Tagesgericht
    put(p, at(2.35, 0.0, 1.25, -0.25), a_board)


def a_board(p):
    for m in (-1, 1):
        put(p, at(0, 0, m * 0.20, 0 if m > 0 else math.pi, -0.17), plate, rect(-0.30, 0.30, 0.0, 0.95), -0.012, 0.012, "wg_oak", 0.03)
        put(p, at(0, 0, m * 0.20, 0 if m > 0 else math.pi, -0.17), quad, -0.25, 0.25, 0.10, 0.88, 0.0135, "shop_board")


def roof(p):
    house.flat_roof(p, OUT, DEEP, HIGH, "wg_trim", "home_stone")
    # Ziegelkranz über der Fassade
    for k in range(46):
        x = -OUT + 0.17 + k * (OUT * 2 - 0.34) / 45
        put(p, at(x, HIGH - 0.10, 0.02, 0, 0.42), turned, [(0.172, 0.0), (0.160, 0.62)], ("wg_terra", "home_terra", "ind_rust")[k % 3], (0, 0, 0), 10, "z")
    # Kamin des Holzofens mit Haube
    x, z = OVEN[0], OVEN[1] + 0.35
    soft(p, (x, HIGH + 0.85, z), (0.86, 1.5, 0.86), "wg_terra", 0.02)
    soft(p, (x, HIGH + 1.63, z), (1.02, 0.12, 1.02), "home_stone", 0.02)
    for a, b in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        plain(p, (x + a * 0.32, HIGH + 1.82, z + b * 0.32), (0.10, 0.28, 0.10), "wg_terra", "xXzZ")
    soft(p, (x, HIGH + 2.00, z), (1.10, 0.09, 1.10), "wg_terra", 0.03)
    put(p, at(-4.4, HIGH + 0.22, -7.0), house.air_unit)


def sign(p):
    put(p, at(0, HIGH - 0.98, 0.10), sign_face)


def sign_face(p):
    soft(p, (0, 0, 0), (9.2, 0.92, 0.16), "wg_walnut", 0.04)
    plate(p, rect(-4.48, 4.48, -0.36, 0.36), 0.078, 0.098, "wg_paper", 0.08, bevel=0.008)
    h.letters(p, "TRATTORIA RACKLORD", 0.60, 0.07, "wg_red", at(-0.42, -0.012, 0.13), bold=0.010, bevel=0.010)
    put(p, at(3.92, 0.0, 0.10), pizza_slice, 0.82)
    plain(p, (-0.42, -0.325, 0.100), (7.0, 0.030, 0.006), "od_green", "xXyYZ")
    for x in (-3.4, 0.0, 3.4):
        p.tube([(x, 0.42, 0.02), (x, 0.62, 0.08), (x, 0.66, 0.30), (x, 0.58, 0.46)], 0.016, "wg_iron", seg=6)
        put(p, at(x, 0.56, 0.48, 0, 0.5), turned, [(0.09, -0.07), (0.05, 0.01), (0.0, 0.03)], "wg_iron", (0, 0, 0), 12)
        put(p, at(x, 0.56, 0.48, 0, 0.5), turned, [(0.0, -0.08), (0.05, -0.066), (0.085, -0.068)], "light", (0, 0, 0), 10)


VIEWS = {
    "tuer": ((0.0, 1.55, -0.35), (-0.6, 1.25, -8.0), 18),
    "regale": ((-2.0, 1.55, -4.6), (-7.2, 1.25, -4.4), 18),
    "theke": ((2.2, 1.6, -2.9), (2.2, 1.4, -8.0), 18),
    "ofen": ((0.4, 1.55, -4.7), (0.35, 1.3, -8.0), 24),
    "tische": ((-0.4, 1.6, -5.0), (5.8, 0.9, -2.4), 20),
    "roller": ((-1.2, 1.6, -5.0), (-4.8, 0.9, -8.8), 20),
    "vorn": ((-0.5, 1.7, -4.9), (0.4, 1.4, 0.0), 16),
    "oben": ((0.0, 11.5, 1.0), (0.0, 0.0, -4.6), 24),
    "strasse": ((3.5, 1.8, 11.0), (0.0, 2.2, 0.0), 24),
}

if __name__ == "__main__":
    stage = lib.Stage("SWF_StoreRacklord", "store_racklord.glb", "StoreRacklord")
    build()
    house.part("Shell", shell)
    house.part("Roof", roof)
    house.part("Sign", sign)
    house.part("Panes", house.panes, WINDOWS)
    house.part("Glow", house.glow, WINDOWS)
    result = stage.finish()
    print("RACKLORD", result["total"], result["tris"])
    store_preview.run(stage, sys.modules["__main__"], "racklord")
