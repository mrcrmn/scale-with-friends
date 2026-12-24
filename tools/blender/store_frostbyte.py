"""Kühlhaus „Frostbyte“: Ventilatoren und Klimageräte. Haus und Verkaufsraum → store_frostbyte.glb

    blender -b --factory-startup -P tools/blender/store_frostbyte.py [-- --preview <ordner> [bild …]]

Raumsystem wie store_blitzbyte.py: Ursprung am Boden in der Mitte der Fassade, innen −Z, Straße +Z.
Links die Geräte auf Eispodesten, in der Mitte Kühltruhen, hinten rechts die Kasse im Iglu.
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
from swf_house import at, disc, frame, plain, plate, poly, put, quad, rect, sheet, soft, turned

OUT, DEEP, HIGH = 12.0, 18.0, 6.0
HX, Z0, Z1, CEIL = 7.4, -0.22, -10.8, 4.0
WINDOWS = [(-6.8, -1.8, 0.5, 2.6), (1.8, 6.8, 0.5, 2.6)]
BAY = 2.02
BAYS = [-2.98, -5.04, -7.10, -9.16]                   # z je Eispodest an der linken Wand
TILL = (3.6, -7.1)
IGLOO = (3.6, -8.6, 2.0)                       # x, z, Radius
SHOW = (-2.75, -3.15)
CHEST = (-2.75, -6.45, 3.1, 1.0)               # Kühltruhen: x, z, Länge entlang z, Breite
QUEUE = [(1.35, -6.85, 0.3), (0.95, -6.05, 0.1), (1.05, -5.25, -0.2), (0.55, -4.55, 0.5)]
GATES = (0.98, -1.55)
PANELS = [(x, z) for z in (-2.4, -5.4, -8.6) for x in (-4.6, 0.0, 4.6)]
SNOW = "wg_white"
ICE = "wg_frost"


def build():
    s.start()
    places()
    decals()
    house.part("Room", room)
    p = lib.Part("Inside")
    inside(p)
    s.finish(p)
    house.part("Lamps", lamps)
    house.part("Hat", crew.ushanka)
    house.part("Apron", crew.polar)


def places():
    s.hull(HX, Z0, Z1, CEIL, OUT, DEEP, HIGH)
    for z in BAYS:
        s.bay(-HX, z, math.pi * 0.5, BAY - 0.16, 0.241, 0.98, 0.10, 1.14, 2.2)
        s.solid(-HX + 0.60, 0.0, z, 1.20, 0.24, BAY)
    x, z = TILL
    s.spot("till", x, 0.0, z, 0.0, 2.4, 0.80)
    s.spot("clerk", x - 0.2, 0.0, z - 1.12, 0.0, 0.75)
    s.spot("gate_0", -GATES[0], 0.0, GATES[1], math.pi * 0.5)
    s.spot("gate_1", GATES[0], 0.0, GATES[1], math.pi * 0.5)
    s.spot("show", SHOW[0], 0.80, SHOW[1])
    for i, (lx, lz, power) in enumerate(((-4.6, -3.2, 1.2), (3.8, -3.0, 1.2), (-4.2, -7.8, 1.2), (3.0, -6.0, 1.2))):
        s.spot("lamp_%d" % i, lx, 3.1, lz, 0.0, power, 6.0)
    for i, lx in enumerate((-11.0, -8.0, 8.0, 11.0)):
        s.spot("porch_%d" % i, lx, 3.68, 0.34)
    s.solid(x, 0.0, z, 2.5, 0.99, 0.76)
    s.round_solid(x - 0.2, 0.0, z - 1.12, 0.50, 1.7)
    for m in (-1, 1):                                                       # Wangen des Iglus
        s.solid(IGLOO[0] + m * 1.78, 0.0, IGLOO[1] - 0.45, 0.50, 1.9, 2.3)
    s.round_solid(SHOW[0], 0.0, SHOW[1], 0.66, 0.80)
    cx, cz, length, wide = CHEST
    s.solid(cx, 0.0, cz, wide, 0.95, length)
    for qx, qz, _t in QUEUE:
        s.round_solid(qx, 0.0, qz, 0.21, 0.72)
    for m in (-1, 1):
        s.solid(m * 4.35, 0.0, -0.76, 5.0, 0.48, 0.92)
        s.solid(m * GATES[0], 0.0, GATES[1], 0.10, 1.50, 0.50)
    s.solid(6.62, 0.0, -2.75, 1.0, 2.3, 2.2)                                # Riesenventilator
    s.solid(6.95, 0.0, -5.05, 0.86, 2.0, 0.92)                              # Kakaoautomat
    s.round_solid(6.55, 0.0, -9.75, 0.50, 1.75)                             # Schneemann
    s.round_solid(-7.00, 0.0, -10.50, 0.34, 0.55)                           # Schneehaufen
    s.solid(-2.35, 0.0, -10.45, 1.5, 1.9, 0.60)                             # Kisten am Kühllager
    s.round_solid(4.25, 0.0, -3.35, 0.46, 1.3)                              # Eisbär-Eistonne


def decals():
    left, right, back, front = math.pi * 0.5, -math.pi * 0.5, 0.0, math.pi
    s.on_floor("shop_flake", 0.0, -3.0, 1.7, 1.7, 0.1)
    s.on_floor("shop_cold", -4.75, -4.25, 0.85, 0.85, 0.0, 0.9)
    s.on_floor("shop_penguin", 2.55, -4.75, 0.85, 0.85, 0.15, 0.9)
    for i, z in enumerate((-5.95, -5.15)):
        s.on_floor("shop_wait_blue", 3.60, z, 0.54, 0.54, 0.05 * i)
    for x, z, w, t in ((-5.75, -4.25, 1.7, 0.4), (-5.85, -6.65, 1.5, 1.7), (-3.9, -7.9, 1.3, 0.9), (3.6, -7.95, 2.1, 0.0), (5.95, -8.75, 1.7, 2.1), (-1.9, -3.7, 1.2, 0.6)):
        s.on_floor("shop_bloom", x, z, w, w, t, 0.9)
    for x, z, w, t in ((-1.75, -5.15, 1.4, 0.3), (0.55, -8.75, 1.7, 1.2), (5.45, -5.85, 1.2, 2.4), (-4.55, -9.35, 1.8, 0.8)):
        s.on_floor("shop_meltwater", x, z, w, w * 0.8, t, 0.9)
    s.on_floor("shop_steps_snow", -0.35, -1.95, 0.85, 1.7, 0.2, 0.95)
    s.on_floor("shop_steps_snow", -1.10, -4.15, 0.85, 1.7, 0.75, 0.7)
    s.on_floor("shop_steps_snow", -4.75, -8.75, 0.85, 1.7, 0.1, 0.95)
    for k, (qx, qz, t) in enumerate(((0.25, -7.55, 0.3), (0.05, -6.65, 0.1), (0.15, -5.55, -0.2))):
        s.on_floor("shop_paws", qx, qz, 0.55, 0.9, t, 0.9 - 0.15 * k)
    s.on_floor("shop_wet_floor", -1.15, -5.75, 0.50, 0.50, 0.2)
    s.on_floor("shop_hazard", 5.95, -2.75, 2.0, 0.14, math.pi * 0.5)
    s.on_floor("shop_coffee", 6.20, -5.55, 0.34, 0.34, 0.6, 0.9)
    s.on_floor("shop_coffee", 5.75, -4.75, 0.22, 0.22, 1.6, 0.8)
    s.on_floor("shop_sale_floor", -4.25, -2.25, 0.80, 0.80, 0.15)
    s.on_floor("shop_gum", 2.15, -3.35, 0.36, 0.36, 0.7)
    for x, z, w, t in ((0.3, -1.1, 1.5, 0.2), (-4.7, -6.1, 1.8, 1.5), (0.8, -3.9, 1.7, 0.7), (4.8, -4.3, 1.6, 2.0), (-0.9, -8.1, 1.8, 1.0)):
        s.on_floor("scuff", x, z, w, w * 0.8, t, 0.45)
    # Eisblumen an Wänden, Truhen und Kasse
    for x, y, z, yaw, w, t in ((-HX, 3.30, -1.55, left, 1.2, 0.2), (HX, 2.85, -4.15, right, 1.5, 0.6), (HX, 3.05, -9.85, right, 1.5, 2.0),
            (-0.35, 2.85, Z1, back, 1.8, 0.4), (-5.95, 2.95, Z1, back, 1.5, 1.4), (1.05, 0.85, Z1, back, 1.3, 2.2)):
        s.on_wall("shop_rime", x, y, z, yaw, w, w, t, 0.9)
    for x, y, z, yaw in ((-HX, CEIL - 0.80, Z1 + 0.80, left), (HX, CEIL - 0.80, Z0 - 0.80, right), (HX - 0.80, CEIL - 0.80, Z1, back)):
        s.on_wall("shop_frost", x, y, z, yaw, 1.6, 1.6, math.pi, 0.95)       # aus der Raumecke, oben rechts
    cx, cz, length, wide = CHEST
    for k in range(3):
        s.on_wall("shop_rime", cx + wide * 0.5 + 0.002, 0.42, cz - 1.05 + k * 1.05, left, 0.62, 0.62, 1.3 * k, 0.85)
        s.on_wall("shop_rime", cx - wide * 0.5 - 0.002, 0.42, cz - 1.05 + k * 1.05, right, 0.62, 0.62, 0.8 * k, 0.85)
    s.on_wall("shop_cold", cx + wide * 0.5 + 0.003, 0.44, cz + 1.32, left, 0.22, 0.22, 0.1)
    s.on_wall("shop_barcode", cx + wide * 0.5 + 0.003, 0.30, cz - 0.50, left, 0.26, 0.13)
    x, z = TILL
    s.on_wall("shop_qr", x + 0.86, 0.60, z + 0.325, back, 0.22, 0.22, -0.05)
    s.on_wall("shop_smile", x - 0.92, 0.66, z + 0.325, back, 0.13, 0.13, 0.25)
    s.on_wall("sticker_bolt", x - 0.66, 0.34, z + 0.325, back, 0.13, 0.13, -0.2)
    s.on_floor("shop_bloom", x - 0.95, z + 0.18, 0.42, 0.34, 0.7, 0.9, 0.992)
    s.on_wall("shop_no_lick", -0.62, 1.72, Z1, back, 0.42, 0.42, -0.04)
    s.on_wall("shop_hands", 0.95, 1.38, Z1, back, 0.36, 0.36, 0.3, 0.8)
    s.on_wall("tally", 1.18, 1.85, Z1, back, 0.42, 0.30, 0.05, 0.8)
    s.on_wall("drips", HX, 2.15, -7.4, right, 0.7, 1.0, 0.0, 0.5)
    s.on_wall("drips", HX, 2.15, -8.5, right, 0.6, 0.9, 0.0, 0.5)
    s.on_wall("crack", -HX, 3.25, -4.25, left, 0.9, 0.7, 0.4, 0.4)
    s.on_wall("scuff", -2.35, 0.55, Z1, back, 1.4, 0.7, 0.2, 0.5)
    s.on_wall("shop_no_lick", 1.34, 1.36, Z0, front, 0.26, 0.26, 0.06)
    s.on_wall("shop_sale", -1.34, 1.36, Z0, front, 0.40, 0.40, -0.1)
    # Außen: Reif um Tür und Ecken
    s.on_wall("shop_rime", -8.9, 1.05, 0.0, back, 1.8, 1.8, 0.5, 0.9)
    s.on_wall("shop_rime", 8.7, 1.25, 0.0, back, 1.6, 1.6, 1.9, 0.9)
    s.on_wall("shop_penguin", 11.1, 1.45, 0.0, back, 1.0, 1.0, 0.06)


# --- Kleine Bausteine -----------------------------------------------------------------------------

def icicle(p, x, y, z, t, r=0.026):
    turned(p, [(0.0, -t), (r * 0.42, -t * 0.55), (r, -0.02), (r * 0.8, 0.0)], ICE, (x, y, z), 7)


def icicles(p, x0, x1, y, z, n, t=0.30, seed=0):
    for k in range(n):
        q = (k + 0.5 + 0.28 * math.sin(k * 2.7 + seed)) / n
        icicle(p, x0 + (x1 - x0) * q, y, z, t * (0.45 + 0.55 * abs(math.sin(k * 1.9 + seed * 1.3))), 0.018 + 0.014 * abs(math.sin(k * 3.1 + seed)))


def snow(p, x0, x1, y, z, deep, thick=0.09, seed=0):
    """Schneehaube auf einer Kante: weiche Kissen in einer Reihe."""
    n = max(2, int((x1 - x0) / (deep * 0.75 + 0.10)))
    for k in range(n):
        t = (k + 0.5) / n
        q = 0.8 + 0.35 * abs(math.sin(k * 2.3 + seed))
        p.merge(lib.ball(0.5), SNOW, Matrix.Translation((x0 + (x1 - x0) * t, y, z)) @ Matrix.Diagonal(((x1 - x0) / n * 1.5, thick * 2.0 * q, deep * 1.05, 1)))


def heap(p, x, y, z, r, t, seed=0):
    for k in range(6):
        a, d = k * 2.4 + seed, r * (0.0 if k == 0 else 0.55)
        q = r * (0.85 if k == 0 else 0.50 + 0.12 * math.sin(k * 3.0 + seed))
        p.merge(lib.ball(1.0), SNOW, Matrix.Translation((x + d * math.cos(a), y, z + d * math.sin(a))) @ Matrix.Diagonal((q, t * (1.0 if k == 0 else 0.55), q, 1)))


def penguin(p, t=1.0, scarf=None, hat=None, load=None):
    """Pinguin, schaut nach +Z; 0,7 m hoch bei t = 1."""
    q = lib.Part("tmp")
    turned(q, [(0.0, 0.03), (0.15, 0.04), (0.205, 0.16), (0.195, 0.32), (0.145, 0.46), (0.130, 0.54), (0.105, 0.63), (0.055, 0.68), (0.0, 0.69)], "hall_navy", (0, 0, 0), 16)
    q.merge(lib.ball(0.155), SNOW, Matrix.Translation((0, 0.255, 0.075)) @ Matrix.Diagonal((0.98, 1.32, 0.95, 1)))
    for m in (-1, 1):
        q.merge(lib.ball(0.058), SNOW, Matrix.Translation((m * 0.045, 0.565, 0.075)) @ Matrix.Diagonal((0.9, 1.1, 0.85, 1)))
        q.merge(lib.ball(0.015), "ink", Matrix.Translation((m * 0.046, 0.585, 0.122)))
        q.merge(lib.ball(0.055), "wg_orange", Matrix.Translation((m * 0.075, 0.022, 0.075)) @ Matrix.Diagonal((0.9, 0.4, 1.5, 1)))
        put(q, at(m * 0.195, 0.40, 0.0, 0, 0, m * 0.28), soft, (0, -0.13, 0), (0.035, 0.28, 0.12), "hall_navy", 0.017)
    turned(q, [(0.030, 0.0), (0.022, 0.035), (0.0, 0.075)], "wg_orange", (0, 0.545, 0.118), 8, "z")
    if scarf:
        turned(q, [(0.128, 0.455), (0.158, 0.470), (0.158, 0.500), (0.128, 0.515)], scarf, (0, 0, 0), 16)
        q.box((0.075, 0.40, 0.165), (0.055, 0.15, 0.020), scarf, 0.006, rot=(-0.12, 0.3, 0), seg=1)
    if hat == "beanie":
        turned(q, [(0.112, 0.625), (0.118, 0.640), (0.112, 0.665), (0.085, 0.715), (0.0, 0.745)], "wg_red", (0, 0, 0), 14)
        q.merge(lib.ball(0.034), SNOW, Matrix.Translation((0, 0.755, 0)))
    elif hat == "top":
        turned(q, [(0.135, 0.660), (0.138, 0.672), (0.085, 0.674), (0.090, 0.790), (0.0, 0.792)], "ink", (0, 0, 0), 16)
        turned(q, [(0.0885, 0.678), (0.0885, 0.705)], "wg_red", (0, 0, 0), 16)
    if load == "fan":                                                       # trägt einen kleinen Ventilator
        s.with_ring(q, (0, 0.30, 0.235), (math.pi * 0.5, 0, 0), 0.095, 0.012, "wg_blue")
        for k in range(3):
            put(q, at(0, 0.30, 0.235, 0, 0, k * math.tau / 3), plate, [(-0.012, 0.0), (0.012, 0.0), (0.040, 0.075), (-0.020, 0.080)], -0.004, 0.004, "wg_steel")
        turned(q, [(0.022, -0.02), (0.022, 0.012), (0.0, 0.018)], "wg_blue", (0, 0.30, 0.235), 10, "z")
    elif load == "fish":
        q.merge(lib.ball(0.05), "wg_sky", Matrix.Translation((0, 0.525, 0.21)) @ Matrix.Diagonal((1.9, 0.8, 0.5, 1)))
        plate(q, [(0.08, 0.525), (0.135, 0.57), (0.135, 0.48)], 0.203, 0.217, "wg_sky")
    import bmesh
    bmesh.ops.scale(q.bm, vec=(t, t, t), verts=q.bm.verts)
    h._absorb(p, q.bm)


def fir(p, t=1.0):
    p.rod((0, 0, 0), (0, 0.18 * t, 0), 0.035 * t, "bark", seg=7, r=0.0)
    for k in range(4):
        r, y = (0.30 - 0.06 * k) * t, (0.12 + 0.20 * k) * t
        turned(p, [(0.0, y), (r, y), (r * 0.94, y + 0.02 * t), (r * 0.30, y + 0.27 * t), (0.0, y + 0.29 * t)], "home_leaf_dark", (0, 0, 0), 11)
        turned(p, [(r * 0.62, y + 0.165 * t), (r * 0.30, y + 0.285 * t), (0.0, y + 0.31 * t)], SNOW, (0, 0, 0), 11)


# --- Hülle ----------------------------------------------------------------------------------------

def room(p):
    s.room_shell(p, HX, Z0, Z1, CEIL, [*WINDOWS, s.DOOR], wall="white", band="home_sky", band_y=1.10, floor=None, cover="white", rail="hall_blue", foot="hall_navy")
    s.tiles(p, -HX, HX, Z1, Z0, 0.74, ("wg_white", "wg_frost"))
    for m in (-1, 1):                                                       # Fugen der Kühlhauspaneele mit Nieten
        for k in range(8):
            z = -1.35 - k * 1.25
            plain(p, (m * (HX - 0.006), 2.55, z), (0.012, 2.84, 0.045), "wg_frost", "yYx" if m > 0 else "yYX")
            for y in (1.45, 2.4, 3.4):
                turned(p, [(0.018, 0.0), (0.012, 0.008), (0.0, 0.010)], "steel", (m * (HX - 0.012), y, z), 7, "x") if m < 0 else put(p, at(HX - 0.012, y, z, -math.pi * 0.5), turned, [(0.018, 0.0), (0.012, 0.008), (0.0, 0.010)], "steel", (0, 0, 0), 7, "z")
    for k in range(4):                                                      # Vereiste Deckenträger
        z = -1.75 - k * 2.6
        soft(p, (0, CEIL - 0.11, z), (HX * 2, 0.22, 0.20), "home_sky", 0.03)
        snow(p, -HX + 0.1, HX - 0.1, CEIL - 0.225, z, 0.20, 0.035, k)
        icicles(p, -HX + 0.2, HX - 0.2, CEIL - 0.235, z, 26, 0.34, k)
    soft(p, (0, FLOOR + 0.008, -1.02), (1.7, 0.016, 0.92), "hall_navy", 0.005)
    for k in range(3):                                                      # Schneeflocke im Teppich
        put(p, at(0, FLOOR + 0.0175, -1.02, k * math.pi / 3), plain, (0, 0, 0), (0.62, 0.003, 0.05), "wg_frost", "Y")
    for a, b, y0, _y1 in WINDOWS:
        soft(p, ((a + b) * 0.5, y0 - 0.012, Z0 - 0.02), (b - a + 0.10, 0.04, 0.10), "hall_blue", 0.01)


# --- Einrichtung ----------------------------------------------------------------------------------

def inside(p):
    for i, z in enumerate(BAYS):
        put(p, at(-HX, FLOOR, z, math.pi * 0.5), ice_bay, BAY, i)
        note("bay_%d" % i, -HX + 0.502, FLOOR + 2.24, z, math.pi * 0.5, BAY - 0.50, 0.17)
        s.price_card(p, "tag_%d" % i, -HX, z, math.pi * 0.5, 0.115, 1.215, 0.62, 0.18, "wg_paper")
    iceberg(p)
    put(p, at(CHEST[0], FLOOR, CHEST[1], math.pi * 0.5), chest, CHEST[2], CHEST[3])
    note("chest_0", CHEST[0] + 0.0145, FLOOR + 1.60, CHEST[1], math.pi * 0.5, 2.0, 0.24)
    note("chest_1", CHEST[0] - 0.0145, FLOOR + 1.60, CHEST[1], -math.pi * 0.5, 2.0, 0.24)
    igloo(p)
    for i, (x, z, t) in enumerate(QUEUE):
        goal = math.atan2(TILL[0] - x, TILL[1] + 0.6 - z)
        put(p, at(x, FLOOR, z, goal + t), penguin, (1.0, 0.92, 1.05, 0.66)[i], ("wg_red", None, "wg_yellow", None)[i], (None, "top", "beanie", None)[i], ("fan", None, "fish", None)[i])
    big_fan(p)
    put(p, at(HX, FLOOR, -5.05, -math.pi * 0.5), cocoa)
    note("cocoa", HX - 0.852, FLOOR + 1.80, -5.05, -math.pi * 0.5, 0.72, 0.20)
    note("cocoa_menu", HX - 0.846, FLOOR + 1.28, -5.05 + 0.18, -math.pi * 0.5, 0.36, 0.52)
    ac_wall(p)
    put(p, at(6.55, FLOOR, -9.75, -0.7), snowman)
    heap(p, -6.98, FLOOR, -10.48, 0.46, 0.42, 1.0)
    put(p, at(-6.88, FLOOR + 0.26, -10.42, 0.4, 0.30), shovel)
    curtain(p)
    put(p, at(4.25, FLOOR, -3.35, -0.5), bear_bin)
    note("bin", 4.25 + 0.462 * math.sin(-0.5), FLOOR + 0.40, -3.35 + 0.462 * math.cos(-0.5), -0.5, 0.50, 0.24)
    front_windows(p)
    signs(p)


def ice_bay(p, w, i):
    """Podest aus Eisblöcken, dahinter eine beschlagene Rückwand, oben eine Blende mit Eiszapfen."""
    hw = w * 0.5
    n = 4
    for k in range(n):                                                      # Blöcke der Vorderkante
        x = -hw + w * (k + 0.5) / n
        soft(p, (x, 0.118, 1.11), (w / n - 0.014, 0.225, 0.17), (ICE, "cold", ICE)[(k + i) % 3], 0.022)
    soft(p, (0, 0.112, 0.54), (w - 0.02, 0.224, 1.02), "home_sky", 0.015)
    soft(p, (0, 0.226, 0.56), (w - 0.05, 0.030, 1.06), SNOW, 0.012)
    quad(p, -hw + 0.02, hw - 0.02, 0.24, 2.10, 0.016, "home_sky")
    for k in range(4):                                                      # Berge auf der Rückwand
        x, t = -hw + 0.30 + k * (w - 0.6) / 3, 0.55 + 0.30 * ((k * 2 + i) % 3) / 2
        poly(p, [(max(x - 0.42, -hw + 0.03), 0.60), (min(x + 0.42, hw - 0.03), 0.60), (x, 0.60 + t)], 0.020 + 0.003 * k, ("hall_blue", "home_blue")[k % 2])
        poly(p, [(x - 0.105, 0.60 + t * 0.75), (x - 0.04, 0.60 + t * 0.68), (x + 0.03, 0.60 + t * 0.76), (x + 0.105, 0.60 + t * 0.75), (x, 0.60 + t)], 0.0215 + 0.003 * k, SNOW)
    quad(p, -hw + 0.03, hw - 0.03, 0.24, 0.62, 0.034, SNOW)
    for k in range(9):                                                      # Schneeflocken
        turned(p, [(0.016, 0.0), (0.0, 0.004)], SNOW, (-hw + 0.18 + k * (w - 0.36) / 8, 1.45 + 0.42 * abs(math.sin(k * 2.2 + i)), 0.035), 6, "z")
    for m in (-1, 1):
        soft(p, (m * (hw - 0.03), 1.18, 0.20), (0.05, 1.90, 0.40), SNOW, 0.018)
    soft(p, (0, 2.24, 0.25), (w, 0.30, 0.48), "hall_blue", 0.03)
    plain(p, (0, 2.084, 0.36), (w - 0.16, 0.010, 0.05), "lamp", "xXyzZ")
    snow(p, -hw + 0.02, hw - 0.02, 2.39, 0.27, 0.46, 0.075, i)
    icicles(p, -hw + 0.05, hw - 0.05, 2.10, 0.465, 13, 0.24, i * 2)


def iceberg(p):
    """Drehteller auf einem Eisberg, daran lehnt ein Pinguin mit Schaufel."""
    x, z = SHOW
    for k, (r0, r1, y0, y1, m) in enumerate(((0.70, 0.64, 0.0, 0.22, "cold"), (0.62, 0.52, 0.22, 0.52, ICE), (0.52, 0.46, 0.52, 0.76, "cold"))):
        pts = 9
        turned(p, [(0.0, y0), (r0, y0), (r1, y1), (0.0, y1)], m, (x, FLOOR, z), pts)
    for k in range(7):                                                      # abstehende Schollen
        a = k * math.tau / 7 + 0.2
        put(p, at(x + 0.56 * math.cos(a), FLOOR + 0.02, z + 0.56 * math.sin(a), -a, 0, -0.25), soft, (0, 0.13, 0), (0.20, 0.26 + 0.12 * (k % 3), 0.24), (ICE, "home_sky", "cold")[k % 3], 0.02)
    turned(p, [(0.46, 0.758), (0.47, 0.775), (0.42, 0.798), (0.0, 0.7985)], SNOW, (x, FLOOR, z), 26)
    put(p, at(x, FLOOR + 0.47, z + 0.60, 0, -0.10), plate, rect(-0.30, 0.30, -0.11, 0.11), 0.0, 0.014, "hall_navy", 0.02)
    note("show", x, FLOOR + 0.4715, z + 0.6155, 0.0, 0.54, 0.18, -0.10)


def chest(p, length, wide):
    """Zwei Kühltruhen Rücken an Rücken: tiefgekühlte Server, Goldbarren und Eis am Stiel aus RAM."""
    hl, hw = length * 0.5, wide * 0.5
    plain(p, (0, 0.05, 0), (length - 0.10, 0.10, wide - 0.10), "ink", "xXzZ")
    soft(p, (0, 0.44, 0), (length, 0.70, wide), "white", 0.05, seg=2)
    for side in (-1, 1):
        plain(p, (0, 0.655, side * (hw + 0.001)), (length - 0.10, 0.10, 0.004), "hall_blue", "Z" if side > 0 else "z")
        for k in range(12):                                                 # Lüftungsschlitze
            plain(p, (-hl + 0.32 + k * 0.05, 0.20, side * (hw + 0.001)), (0.022, 0.12, 0.004), "ink", "Z" if side > 0 else "z")
    soft(p, (0, 0.80, 0), (length + 0.03, 0.07, wide + 0.03), "steel", 0.02)
    plain(p, (0, 0.8365, 0), (length - 0.12, 0.004, wide - 0.12), SNOW, "Y")
    n = 5
    for k in range(n):
        x = -hl + length * (k + 0.5) / n
        kind = (k * 2 + 1) % 5
        for side in (-1, 1):
            z = side * hw * 0.45
            if kind == 0:                                                   # Goldbarren „frozen assets“
                for q in range(5):
                    put(p, at(x - 0.16 + (q % 3) * 0.15 + (0.075 if q > 2 else 0), 0.838 + 0.055 * (q // 3), z), plate, [(-0.065, 0.0), (0.065, 0.0), (0.045, 0.05), (-0.045, 0.05)], -0.12, 0.12, "od_gold", bevel=0.006)
            elif kind == 1:                                                 # Eis am Stiel: RAM-Riegel
                for q in range(4):
                    xf = at(x - 0.19 + q * 0.125, 0.85, z, 0.12 * math.sin(q * 2.0))
                    put(p, xf, soft, (0, 0.012, 0), (0.085, 0.028, 0.22), ("home_pink", "hall_teal", "shop_choco", "wg_yellow")[(q + k) % 4], 0.012)
                    put(p, xf, plain, (0, 0.010, 0.15), (0.020, 0.008, 0.10), "wg_pine")
                    for j in range(3):
                        put(p, xf, plain, (0, 0.0285, -0.065 + j * 0.06), (0.055, 0.005, 0.036), "ink", "xXYzZ")
            elif kind == 2:                                                 # Server im Eisblock
                soft(p, (x, 0.885, z), (0.44, 0.09, 0.34), "rack_dark", 0.01)
                for q in range(4):
                    plain(p, (x - 0.15 + q * 0.1, 0.889, z + 0.172), (0.05, 0.02, 0.004), "led", "Z")
                soft(p, (x, 0.900, z), (0.52, 0.13, 0.41), "glass", 0.02)
            elif kind == 3:                                                 # Tiefkühlpizza und Erbsen
                for q in range(3):
                    soft(p, (x - 0.02, 0.85 + 0.028 * q, z), (0.34, 0.024, 0.34), ("wg_red", "wg_white", "od_green")[q], 0.004, (0, 0.2 * q, 0))
                p.merge(lib.ball(0.08), "home_salad", Matrix.Translation((x + 0.19, 0.87, z + 0.10)) @ Matrix.Diagonal((1.0, 0.6, 1.4, 1)))
            else:
                for q in range(9):                                          # Eiswürfel
                    p.box((x - 0.15 + (q % 3) * 0.15, 0.865 + 0.01 * (q % 2), z - 0.12 + (q // 3) * 0.12), (0.09, 0.075, 0.09), ("cold", ICE)[q % 2], 0.012, rot=(0.2 * math.sin(q), q * 1.1, 0.2), seg=1)
    for side in (-1, 1):                                                    # Schiebedeckel, einer steht offen
        for k in range(3):
            if side == 1 and k == 1:
                continue
            x = -hl + 0.06 + (length - 0.12) * (k + 0.5) / 3
            put(p, at(0, 0, 0), plain, (x, 0.945 + 0.008 * (k % 2), side * hw * 0.48), ((length - 0.12) / 3, 0.010, hw * 0.88), "glass", "Yy")
            p.rod((x - 0.12, 0.965, side * hw * 0.85), (x + 0.12, 0.965, side * hw * 0.85), 0.009, "hall_blue", seg=6, r=0.0)
    for x in (-hl + 0.02, hl - 0.02):
        soft(p, (x, 0.89, 0), (0.04, 0.13, wide), "steel", 0.012)
    plain(p, (0, 0.887, 0), (length - 0.08, 0.12, 0.05), "steel", "YzZ")
    plate(p, rect(-1.06, 1.06, 1.46, 1.74), -0.013, 0.013, "hall_blue", 0.04, bevel=0.005)
    for m in (-1, 1):
        p.rod((m * 0.90, 0.94, 0), (m * 0.90, 1.48, 0), 0.014, "steel", seg=6, r=0.0)
    snow(p, -1.0, 1.0, 1.745, 0.0, 0.07, 0.035, 2)
    icicles(p, -1.0, 1.0, 1.462, 0.0, 9, 0.13, 3)


def igloo(p):
    """Kasse im Iglu: Kuppel aus Schneeblöcken, vorn weit offen."""
    x, z, r = IGLOO
    rows = 8
    for k in range(rows):
        el0, el1 = k * math.pi * 0.5 / rows, (k + 1) * math.pi * 0.5 / rows
        el = (el0 + el1) * 0.5
        n = max(4, int(round(math.tau * r * math.cos(el) / 0.52)))
        for j in range(n):
            a = math.tau * (j + (0.5 if k % 2 else 0.0)) / n
            open_front = abs(math.atan2(math.sin(a), math.cos(a))) < math.radians(77 - 3 * max(0, k - 3))
            if open_front and el < math.radians(58):
                continue
            wide = math.tau * r * math.cos(el) / n
            m = Matrix.Translation((x, FLOOR, z)) @ Matrix.Rotation(a, 4, "Y") @ Matrix.Rotation(-el, 4, "X") @ Matrix.Translation((0, 0, r - 0.09))
            put(p, m, soft, (0, 0, 0), (wide - 0.030, r * (el1 - el0) - 0.030, 0.20), (SNOW, "wg_paper", ICE)[(j * 3 + k) % 3], 0.035)
            put(p, m, plain, (0, 0, 0), (wide + 0.02, r * (el1 - el0) + 0.02, 0.11), "home_sky", "xXyY")
    heap(p, x - r + 0.05, FLOOR, z + 0.75, 0.36, 0.24, 0.3)
    heap(p, x + r - 0.05, FLOOR, z + 0.75, 0.34, 0.20, 1.4)
    icicles(p, x - 0.75, x + 0.75, FLOOR + r * 0.845, z + r * 0.50, 9, 0.16, 5)
    tx, tz = TILL
    put(p, at(tx, FLOOR, tz), s.checkout, 2.4, "hall_blue", "wg_frost", "white")
    note("till", tx + 0.98, FLOOR + 1.50, tz - 0.1135, 0.0, 0.40, 0.19)
    put(p, at(tx, FLOOR + 0.50, tz + 0.324), snowflake, 0.25, "hall_blue", 0.014)
    snow(p, tx - 1.18, tx - 0.35, FLOOR + 0.985, tz - 0.22, 0.20, 0.04, 1)
    icicles(p, tx - 1.18, tx + 1.18, FLOOR + 0.94, tz + 0.372, 17, 0.14, 1)
    # Fahne auf der Kuppel und Fell am Boden für den Verkäufer
    p.rod((x, FLOOR + r - 0.05, z), (x, FLOOR + r + 0.72, z), 0.014, "steel", seg=6, r=0.0)
    for back in (False, True):
        put(p, at(x, FLOOR + r + 0.42, z), poly, [(0.0, 0.0), (0.46, 0.05), (0.40, 0.14), (0.46, 0.24), (0.0, 0.28)], -0.002 if back else 0.002, "hall_blue", back)
    soft(p, (tx - 0.2, FLOOR + 0.010, tz - 1.0), (1.5, 0.020, 0.66), "wg_linen", 0.008)


def snowflake(p, r, mat, thick=0.02):
    for k in range(6):
        for q in ([(-0.035, 0.0), (0.035, 0.0), (0.035, 0.92), (0.0, 1.0), (-0.035, 0.92)],):
            put(p, at(0, 0, 0, 0, 0, k * math.pi / 3), plate, [(a * r, b * r) for a, b in q], 0.0, thick + 0.0006 * k, mat)
        for m in (-1, 1):
            for b in (0.45, 0.70):
                t = 0.24 if b < 0.6 else 0.17
                put(p, at(0, 0, 0, 0, 0, k * math.pi / 3), plate, [(0.0, b * r), (0.0, (b + 0.07) * r), (m * t * r, (b + 0.07 + t * 0.7) * r), (m * t * r, (b + t * 0.7) * r)][::m], 0.0, thick * 0.8 + 0.0006 * k, mat)


def big_fan(p):
    """Riesenventilator „The Hurricane“ mit Käfig, bläst in den Raum."""
    put(p, at(6.62, FLOOR, -2.75, -math.pi * 0.5), fan_body)
    note("fan", 6.62 - 0.386, FLOOR + 0.16, -2.75, -math.pi * 0.5, 1.10, 0.17)


def fan_body(p):
    soft(p, (0, 0.14, 0), (1.9, 0.28, 0.76), "hall_navy", 0.04)
    for m in (-1, 1):
        p.tube([(m * 0.80, 0.26, 0), (m * 1.06, 0.75, 0), (m * 1.05, 1.24, 0)], 0.045, "hall_blue", seg=8)
    y, r = 1.24, 0.98
    for z in (-0.17, 0.0, 0.17):
        s.with_ring(p, (0, y, z), (math.pi * 0.5, 0, 0), r, 0.030, "hall_blue")
    for z in (-0.20, 0.20):
        for q in (0.28, 0.46, 0.64, 0.82):
            s.with_ring(p, (0, y, z), (math.pi * 0.5, 0, 0), q, 0.007, "steel")
        for k in range(20):
            a = math.tau * k / 20
            p.rod((0.14 * math.cos(a), y + 0.14 * math.sin(a), z * 1.08), (r * math.cos(a), y + r * math.sin(a), z * 0.86), 0.006, "steel", seg=4, r=0.0)
    for k in range(5):
        put(p, at(0, y, 0, 0, 0, k * math.tau / 5) @ Matrix.Rotation(0.38, 4, "Y"), plate, [(-0.07, 0.10), (0.07, 0.10), (0.24, 0.62), (0.16, 0.86), (-0.10, 0.84), (-0.14, 0.45)], -0.010, 0.010, ("home_sky", "wg_frost")[k % 2], 0.03, bevel=0.005)
    turned(p, [(0.0, -0.16), (0.14, -0.14), (0.15, 0.10), (0.09, 0.225), (0.0, 0.24)], "wg_yellow", (0, y, 0), 18, "z")
    # Bänder, die im Wind flattern
    for k in range(7):
        a = math.pi * (0.15 + 0.7 * k / 6)
        x0, y0 = 0.62 * math.cos(a), y + 0.62 * math.sin(a)
        p.tube([(x0, y0, 0.22), (x0 * 1.02, y0 + 0.03, 0.42), (x0 * 1.05, y0 - 0.03, 0.62), (x0 * 1.07, y0 + 0.02, 0.82)], 0.010, ("wg_red", "wg_yellow", "wg_white")[k % 3], seg=4)


def cocoa(p):
    """Kakaoautomat: das einzige Warme im Haus."""
    soft(p, (0, 1.0, 0.42), (0.90, 1.96, 0.82), "wg_red", 0.04, seg=2)
    plate(p, rect(-0.40, 0.40, 1.67, 1.93), 0.826, 0.848, "wg_paper", 0.03)
    plate(p, rect(-0.02, 0.38, 0.98, 1.58), 0.826, 0.842, "shop_board", 0.02)
    for k in range(6):                                                      # Tasten
        turned(p, [(0.030, 0.0), (0.030, 0.012), (0.0, 0.015)], ("wg_yellow", "wg_white", "hall_teal")[k % 3], (-0.30 + (k % 2) * 0.13, 1.50 - (k // 2) * 0.13, 0.830), 10, "z")
    plain(p, (-0.12, 0.72, 0.8315), (0.50, 0.36, 0.004), "ink", "Z")
    soft(p, (-0.12, 0.555, 0.86), (0.50, 0.03, 0.14), "steel", 0.006)
    turned(p, [(0.0, 0.0), (0.050, 0.0), (0.062, 0.13), (0.055, 0.13), (0.0, 0.11)], "wg_white", (-0.12, 0.57, 0.865), 12)
    turned(p, [(0.052, 0.112), (0.0, 0.118)], "shop_choco", (-0.12, 0.57, 0.865), 12)
    for k in range(3):                                                      # Dampf
        p.merge(lib.ball(0.026 - 0.005 * k), "white", Matrix.Translation((-0.12 + 0.02 * math.sin(k * 2.0), 0.74 + 0.05 * k, 0.865)))
    p.rod((-0.12, 0.86, 0.85), (-0.12, 0.78, 0.86), 0.014, "steel", seg=6, r=0.0)
    for k in range(4):                                                      # Marshmallows obenauf, Schnee trotzdem
        soft(p, (-0.28 + 0.17 * k, 2.04, 0.46 + 0.10 * (k % 2)), (0.12, 0.11, 0.12), ("home_pink", "wg_white")[k % 2], 0.035, (0.1 * k, 0.5 * k, 0), 2)
    for k in range(5):                                                      # Becherturm daneben
        turned(p, [(0.045, 0.0), (0.056, 0.12), (0.052, 0.12)], "wg_white", (0.30, 0.42 + 0.018 * k, 0.86), 10)
    soft(p, (0.30, 0.41, 0.86), (0.16, 0.02, 0.14), "steel", 0.005)


def ac_wall(p):
    """Klimageräte an der rechten Wand, jedes auf eine andere Temperatur gestellt, alle gegeneinander."""
    k = 0
    plain(p, (HX - 0.004, FLOOR + 2.385, -7.80), (0.008, 1.95, 3.70), "home_sky", "xyYzZ")
    for y in (1.62, 2.26, 2.90):
        for z in (-6.55, -7.85, -9.05):
            put(p, at(HX, FLOOR + y, z, -math.pi * 0.5), split_ac, k)
            note("ac_%d" % k, HX - 0.2435, FLOOR + y + 0.055, z - 0.31, -math.pi * 0.5, 0.22, 0.075)
            k += 1
    for z in (-7.2, -8.45):                                                 # Kabelkanäle
        plain(p, (HX - 0.03, FLOOR + 2.40, z), (0.06, 1.98, 0.08), "wg_frost", "xyYzZ")
    put(p, at(HX, FLOOR + 1.24, -7.85, -math.pi * 0.5), plate, rect(-1.35, 1.35, -0.14, 0.14), 0.002, 0.026, "hall_navy", 0.03)
    note("acs", HX - 0.0275, FLOOR + 1.24, -7.85, -math.pi * 0.5, 2.5, 0.20)


def split_ac(p, i):
    soft(p, (0, 0.0, 0.12), (0.96, 0.32, 0.235), ("white", "wg_paper", "wg_frost")[i % 3], 0.05, seg=2)
    plain(p, (0, -0.105, 0.236), (0.80, 0.055, 0.010), "ink", "Zxy")
    for k in range(3):
        put(p, at(0, -0.090 - 0.018 * k, 0.244, 0, 0.5), plain, (0, 0, 0), (0.78, 0.004, 0.030), "wg_frost")
    plate(p, rect(-0.44, -0.18, 0.005, 0.105), 0.2365, 0.2415, "ink", 0.012)
    if i % 2:
        icicles(p, -0.40, 0.40, -0.155, 0.17, 7, 0.17, i)
    if i % 3 == 0:                                                          # Bändchen im Luftstrom
        for k in range(4):
            x = -0.27 + k * 0.18
            p.tube([(x, -0.11, 0.25), (x, -0.13, 0.34), (x, -0.22, 0.42)], 0.007, ("hall_blue", "wg_red")[k % 2], seg=4)


def snowman(p):
    """Schneemann, zusammengesteckt aus Schnee und Ventilatoren."""
    for y, r in ((0.34, 0.42), (0.92, 0.31), (1.35, 0.22)):
        p.merge(lib.ball(r), SNOW, Matrix.Translation((0, y, 0)) @ Matrix.Diagonal((1, 0.94, 1, 1)))
    for y, r, z in ((0.36, 0.21, 0.405), (0.92, 0.15, 0.300)):              # Lüfter im Bauch
        s.with_ring(p, (0, y, z), (math.pi * 0.5, 0, 0), r, 0.018, "wg_iron")
        for k in range(7):
            put(p, at(0, y, z, 0, 0, k * math.tau / 7) @ Matrix.Rotation(0.35, 4, "Y"), plate, [(-0.018, 0.03), (0.018, 0.03), (0.055, r * 0.88), (-0.030, r * 0.92)], -0.004, 0.004, "wg_iron")
        turned(p, [(0.045, -0.02), (0.045, 0.012), (0.0, 0.018)], "hall_blue", (0, y, z), 12, "z")
    for m in (-1, 1):
        p.merge(lib.ball(0.026), "ink", Matrix.Translation((m * 0.075, 1.42, 0.196)))
        p.tube([(m * 0.28, 1.00, 0), (m * 0.52, 1.16, 0.05), (m * 0.66, 1.34, 0.08)], 0.018, "bark", seg=6)
        p.rod((m * 0.56, 1.20, 0.06), (m * 0.72, 1.20, 0.10), 0.011, "bark", seg=5, r=0.0)
    turned(p, [(0.030, 0.0), (0.020, 0.09), (0.0, 0.21)], "wg_orange", (0, 1.36, 0.205), 9, "z")
    for k in range(5):
        a = -0.55 + k * 0.275
        p.merge(lib.ball(0.014), "ink", Matrix.Translation((0.12 * math.sin(a), 1.285 - 0.035 * math.cos(a), 0.205)))
    turned(p, [(0.215, 1.09), (0.255, 1.12), (0.255, 1.17), (0.215, 1.20)], "wg_red", (0, 0, 0), 18)
    p.box((0.13, 0.98, 0.29), (0.09, 0.26, 0.03), "wg_red", 0.008, rot=(-0.12, 0.3, 0), seg=1)
    turned(p, [(0.0, 1.52), (0.19, 1.53), (0.19, 1.55), (0.13, 1.553), (0.145, 1.76), (0.0, 1.765)], "wg_blue", (0, 0, 0), 18)      # Eimer als Hut


def shovel(p):
    p.rod((0, 0.1, 0), (0, 1.15, 0), 0.016, "wg_pine", seg=7, r=0.0)
    p.cyl((0, 1.17, 0), 0.018, 0.16, "hall_blue", "x", seg=8, r=0.004)
    plate(p, [(-0.17, -0.26), (0.17, -0.26), (0.18, 0.12), (0.06, 0.16), (-0.06, 0.16), (-0.18, 0.12)], -0.010, 0.010, "hall_blue", 0.02)


def curtain(p):
    """Durchgang zum Kühllager mit Lamellenvorhang, daneben Kisten mit Fisch und Lüftern."""
    x = -4.55
    plain(p, (x, FLOOR + 1.12, Z1 + 0.018), (1.76, 2.24, 0.012), "hall_navy", "Z")
    frame(p, x - 0.92, x + 0.92, FLOOR, FLOOR + 2.28, [(0.0, Z1 + 0.002), (0.0, Z1 + 0.10), (-0.10, Z1 + 0.10), (-0.10, Z1 + 0.002)], "steel")
    for k in range(9):
        q = x - 0.80 + k * 0.20
        put(p, at(q, FLOOR + 2.24, Z1 + 0.060 + 0.012 * (k % 2), 0, 0.02 * math.sin(k * 1.7), 0.02 * math.sin(k * 2.3)), plain, (0, -1.10, 0), (0.215, 2.18, 0.006), "wg_frost" if k % 3 else "home_sky")
    soft(p, (x, FLOOR + 2.32, Z1 + 0.10), (2.05, 0.16, 0.18), "hall_blue", 0.02)
    snow(p, x - 0.98, x + 0.98, FLOOR + 2.40, Z1 + 0.11, 0.17, 0.05, 4)
    icicles(p, x - 0.95, x + 0.95, FLOOR + 2.25, Z1 + 0.175, 14, 0.24, 6)
    plate(p, rect(x - 0.80, x + 0.80, FLOOR + 2.52, FLOOR + 2.86), Z1, Z1 + 0.016, "sig_yellow", 0.03)
    note("cold_store", x, FLOOR + 2.69, Z1 + 0.0175, 0.0, 1.44, 0.26)
    heap(p, x - 0.7, FLOOR, Z1 + 0.45, 0.30, 0.13, 2.0)
    heap(p, x + 0.75, FLOOR, Z1 + 0.40, 0.36, 0.16, 3.0)
    for k, (cx, cy, w) in enumerate(((-2.72, 0.0, 0.66), (-2.00, 0.0, 0.62), (-2.40, 0.62, 0.66))):
        put(p, at(cx, FLOOR + cy, -10.45, 0.05 * math.sin(k * 3.0)), crate, w, k)
    note("crates", -2.40, FLOOR + 0.92, -10.45 + 0.2915, 0.014, 0.46, 0.17)
    put(p, at(-2.42, FLOOR + 1.24, -10.42, 0.35), penguin, 0.78, "hall_teal", None, None)


def crate(p, w, i):
    soft(p, (0, 0.30, 0), (w, 0.58, 0.52), "wg_plank_c", 0.012)
    for m in (-1, 1):
        for y in (0.07, 0.53):
            plain(p, (0, y, m * 0.272), (w + 0.02, 0.09, 0.022), "wg_pine")
        plain(p, (m * (w * 0.5 - 0.04), 0.30, 0.272), (0.08, 0.37, 0.020), "wg_pine", "xXZ")
    plate(p, rect(-0.25, 0.25, 0.19, 0.41), 0.262, 0.290, "wg_paper", 0.01) if i == 2 else None
    snow(p, -w * 0.45, w * 0.45, 0.595, 0.0, 0.46, 0.035, i)


def bear_bin(p):
    """Eistonne in Bärenform: Restposten im Schnee."""
    turned(p, [(0.0, 0.0), (0.40, 0.0), (0.455, 0.10), (0.455, 0.62), (0.47, 0.64), (0.44, 0.66), (0.40, 0.60), (0.0, 0.58)], SNOW, (0, 0, 0), 24)
    turned(p, [(0.458, 0.20), (0.458, 0.25)], "hall_blue", (0, 0, 0), 24)
    heap(p, 0, 0.58, 0, 0.36, 0.14, 0.7)
    p.merge(lib.ball(0.25), SNOW, Matrix.Translation((0, 0.98, -0.26)))      # Kopf schaut über den Rand
    p.merge(lib.ball(0.105), "white", Matrix.Translation((0, 0.93, -0.04)) @ Matrix.Diagonal((1.1, 0.8, 1, 1)))
    p.merge(lib.ball(0.036), "ink", Matrix.Translation((0, 0.975, 0.058)))
    for m in (-1, 1):
        p.merge(lib.ball(0.080), SNOW, Matrix.Translation((m * 0.18, 1.18, -0.28)))
        p.merge(lib.ball(0.046), "home_pink", Matrix.Translation((m * 0.18, 1.18, -0.235)))
        p.merge(lib.ball(0.022), "ink", Matrix.Translation((m * 0.085, 1.045, -0.028)))
        p.merge(lib.ball(0.095), SNOW, Matrix.Translation((m * 0.28, 0.68, 0.24)) @ Matrix.Diagonal((1, 0.7, 1.2, 1)))
    for k in range(5):                                                      # Tischlüfter im Schnee
        a = k * 1.3 + 0.4
        xf = at(0.20 * math.cos(a), 0.74, 0.02 + 0.17 * math.sin(a), k * 1.1, -0.5)
        put(p, xf, s.with_ring, (0, 0, 0), (math.pi * 0.5, 0, 0), 0.075, 0.009, ("wg_red", "hall_teal", "wg_yellow")[k % 3])
        for j in range(4):
            put(p, xf @ Matrix.Rotation(j * math.pi * 0.5, 4, "Z"), plate, [(-0.010, 0.0), (0.010, 0.0), (0.030, 0.062), (-0.014, 0.064)], -0.003, 0.003, "wg_steel")
    put(p, at(0, 0.40, 0), lambda q: plate(q, rect(-0.28, 0.28, -0.14, 0.14), 0.440, 0.4605, "wg_paper", 0.02))


def front_windows(p):
    """Auslage: links die Pinguinkolonie, rechts Schlitten mit Klimagerät und Tannen."""
    for m in (-1, 1):
        a, b = sorted((m * 1.95, m * 6.75))
        soft(p, ((a + b) * 0.5, FLOOR + 0.21, -0.76), (b - a, 0.42, 0.90), "home_sky", 0.03)
        soft(p, ((a + b) * 0.5, FLOOR + 0.435, -0.76), (b - a + 0.03, 0.06, 0.93), SNOW, 0.028, seg=2)
    y = FLOOR + 0.462
    for k, (x, z, t, sc, ha, lo, yaw) in enumerate(((-6.25, -0.80, 0.95, "wg_red", None, None, 0.2), (-5.60, -0.62, 0.70, None, "beanie", None, -0.3), (-4.95, -0.86, 1.05, None, "top", "fan", 0.1),
            (-4.25, -0.64, 0.62, None, None, None, 0.5), (-3.80, -0.80, 0.80, "wg_yellow", None, "fish", -0.2), (-2.55, -0.78, 1.0, "hall_teal", "beanie", None, 0.3))):
        put(p, at(x, y, z, yaw), penguin, t, sc, ha, lo)
    for x, t in ((-3.15, 0.85), (2.45, 1.05), (3.10, 0.72), (6.35, 1.10)):
        put(p, at(x, y, -0.90, x), fir, t)
    put(p, at(4.60, y, -0.70, -0.12), sledge)
    for k in range(6):
        heap(p, (-5.25, -3.45, -2.15, 2.85, 5.85, 3.55)[k], y - 0.01, -0.55 - 0.08 * (k % 3), 0.17, 0.10, k)


def sledge(p):
    for m in (-1, 1):
        p.tube([(-0.66, 0.04, m * 0.20), (0.55, 0.04, m * 0.20), (0.76, 0.14, m * 0.20), (0.72, 0.30, m * 0.20)], 0.018, "wg_red", seg=6)
        for x in (-0.45, 0.0, 0.42):
            p.rod((x, 0.04, m * 0.20), (x, 0.24, m * 0.18), 0.014, "wg_pine", seg=6, r=0.0)
    for k in range(5):
        soft(p, (0.0, 0.25, -0.20 + k * 0.10), (1.25, 0.022, 0.082), ("wg_pine", "wg_oak")[k % 2], 0.006)
    put(p, at(-0.05, 0.43, -0.12), split_ac, 1)
    plain(p, (0.18, 0.435, 0.0), (0.06, 0.345, 0.255), "wg_red", "xXYZz")
    s.with_ring(p, (0.12, 0.62, 0.0), (0.5, 0, 0.6), 0.055, 0.014, "wg_red")
    s.with_ring(p, (0.24, 0.62, 0.0), (0.5, 0, -0.6), 0.055, 0.014, "wg_red")


def signs(p):
    for key, x, z, yaw, w in (("hang_cold", -4.35, -2.35, 0.0, 3.0), ("hang_igloo", 3.6, -5.6, 0.0, 2.7)):
        put(p, at(x, 3.10, z, yaw), s.hanging_sign, w, 0.46, CEIL - 0.24 - 3.10 - 0.23, "hall_blue")
        snow(p, x - w * 0.47, x + w * 0.47, 3.345, z, 0.08, 0.045, int(x))
        icicles(p, x - w * 0.46, x + w * 0.46, 2.875, z, 12, 0.16, int(z))
        for k, turn in enumerate((0.0, math.pi)):
            a = yaw + turn
            note("%s_%d" % (key, k), x + 0.0235 * math.sin(a), 3.10, z + 0.0235 * math.cos(a), a, w - 0.24, 0.36)
    # Thermostat an der Rückwand, bewacht
    put(p, at(0.20, FLOOR + 1.52, Z1), thermostat)
    note("thermostat", 0.20, FLOOR + 1.56, Z1 + 0.0555, 0.0, 0.26, 0.10)
    put(p, at(0.20, FLOOR + 1.95, Z1), plate, rect(-0.62, 0.62, -0.13, 0.13), 0.0, 0.014, "wg_red", 0.03)
    note("do_not_touch", 0.20, FLOOR + 1.95, Z1 + 0.0155, 0.0, 1.10, 0.20)
    for key, x, y, z, yaw, w, t, paper in (
            ("poster_summer", -HX + 0.016, 2.05, -1.32, math.pi * 0.5, 0.72, 0.95, "wg_yellow"),
            ("poster_bear", HX - 0.016, 2.55, -5.05, -math.pi * 0.5, 0.80, 0.70, "wg_sky"),
            ("poster_quiet", -1.15, 2.72, Z1, 0.0, 0.95, 0.75, "wg_paper")):
        put(p, at(x, y, z, yaw), s.poster, w, t, paper, "hall_blue")
        note(key, x + 0.0095 * math.sin(yaw), y, z + 0.0095 * math.cos(yaw), yaw, w - 0.12, t - 0.14)
    put(p, at(-3.35, FLOOR, Z1), s.extinguisher)
    turned(p, [(0.27, 0.0), (0.27, 0.05), (0.235, 0.055), (0.230, 0.03), (0.0, 0.03)], "hall_blue", (0.95, 2.80, Z1), 26, "z")
    turned(p, [(0.230, 0.0305), (0.0, 0.0315)], "white", (0.95, 2.80, Z1), 26, "z")
    note("clock", 0.95, 2.80, Z1 + 0.033, 0.0, 0.36, 0.14)
    put(p, at(-1.32, 1.80, Z0 - 0.002, math.pi), plate, rect(-0.17, 0.17, -0.12, 0.12), 0.0, 0.006, "wg_yellow", 0.012)
    note("camera", -1.32, 1.80, Z0 - 0.0095, math.pi, 0.29, 0.19)
    for x, z in ((-6.0, -1.3), (6.2, -7.0)):
        put(p, at(x, CEIL, z), s.camera_dome)
    # Schneeflocken an Fäden
    for k, (x, z) in enumerate(((-1.6, -2.6), (1.9, -2.1), (-0.4, -5.0), (-5.2, -5.9), (5.4, -4.6), (0.6, -7.9), (-3.6, -8.9), (2.0, -4.2))):
        y = 2.95 + 0.22 * math.sin(k * 2.1)
        p.rod((x, y + 0.10, z), (x, CEIL, z), 0.003, "wg_frost", seg=4, r=0.0)
        put(p, at(x, y, z, k * 0.8), snowflake, 0.20 + 0.05 * (k % 3), (SNOW, "home_sky")[k % 2], 0.012)
        put(p, at(x, y, z, k * 0.8 + math.pi), snowflake, 0.20 + 0.05 * (k % 3), (SNOW, "home_sky")[k % 2], 0.012)


def thermostat(p):
    soft(p, (0, 0, 0.024), (0.36, 0.26, 0.046), "wg_paper", 0.012)
    plain(p, (0, 0.04, 0.0485), (0.29, 0.125, 0.004), "ink", "Z")
    turned(p, [(0.032, 0.0), (0.030, 0.016), (0.0, 0.018)], "steel", (0.10, -0.075, 0.047), 14, "z")
    for m in (-1, 1):                                                       # Käfig davor, mit Vorhängeschloss
        p.rod((m * 0.23, -0.18, 0.10), (m * 0.23, 0.18, 0.10), 0.009, "wg_iron", seg=5, r=0.0)
        for y in (-0.18, 0.18):
            p.rod((m * 0.23, y, 0.0), (m * 0.23, y, 0.10), 0.009, "wg_iron", seg=5, r=0.0)
    for y in (-0.18, 0.18):
        p.rod((-0.23, y, 0.10), (0.23, y, 0.10), 0.009, "wg_iron", seg=5, r=0.0)
    soft(p, (0.23, -0.02, 0.115), (0.07, 0.08, 0.03), "wg_brass", 0.008)


def lamps(p):
    """Lange kühle Röhren in vereisten Wannen, dazu eine blaue Lichterkette am Fenster."""
    for x, z in PANELS:
        soft(p, (x, CEIL - 0.05, z), (1.50, 0.09, 0.30), "white", 0.02)
        plain(p, (x, CEIL - 0.098, z), (1.38, 0.008, 0.20), "lamp", "xXyzZ")
    for m in (-1, 1):
        pts = [(m * (1.7 + 5.2 * i / 14), 2.95 - 0.12 * math.sin(math.pi * i / 14 * 3) ** 2, -0.36) for i in range(15)]
        p.tube(pts, 0.004, "wg_iron", seg=4)
        for k, (x, y, z) in enumerate(pts):
            p.merge(lib.ball(0.028), ("cold", "shop_bulb")[k % 2], Matrix.Translation((x, y - 0.03, z)))


# --- Haus -----------------------------------------------------------------------------------------

def shell(p):
    house.walls(p, OUT, DEEP, HIGH, WINDOWS, "wg_frost", "hall_blue", "sheet")
    for q in WINDOWS:
        house.shop_window(p, q, "hall_blue", "white", 4, 0.45)
    house.door_frame(p, "hall_blue")
    # Portal aus Eisblöcken
    for m in (-1, 1):
        for r in range(7):
            soft(p, (m * 1.42, 0.24 + r * 0.42, 0.20), (0.46 + 0.03 * math.sin(r * 2.0 + m), 0.41, 0.42), ("cold", ICE, "white")[(r + (m > 0)) % 3], 0.04)
        heap(p, m * 1.72, 0.0, 0.42, 0.50, 0.30, m + 1.0)
    for k in range(7):
        soft(p, (-1.38 + k * 0.46, 3.10, 0.22), (0.45, 0.44, 0.48), (ICE, "white", "cold")[k % 3], 0.04)
    snow(p, -1.65, 1.65, 3.34, 0.24, 0.50, 0.10, 1)
    icicles(p, -1.15, 1.15, 2.89, 0.40, 13, 0.34, 2)
    for m in (-1, 1):
        a, b = sorted((m * 1.75, m * 6.85))
        house.awning(p, a, b, 3.18, 0.95, 0.42, ("hall_blue", "white"), 0.42)
    # Links ein haushohes Thermometer, rechts Eistruhe, Paletten und Tannen
    put(p, at(-9.6, 0.0, 0.0), thermometer)
    put(p, at(8.55, 0.0, 0.62), ice_box)
    for x, z, t in ((10.35, 0.70, 1.9), (11.3, 0.60, 1.4), (-11.3, 0.62, 1.8), (-8.1, 0.60, 1.3)):
        put(p, at(x, 0, z, x), fir, t)
        heap(p, x, 0.0, z, 0.42, 0.13, x)
    put(p, at(2.55, 0.0, 0.75, 0.2), penguin, 1.35, "wg_red", "top", None)
    for x in (-11.0, -8.0, 8.0, 11.0):
        put(p, at(x, 3.90, 0.0), h.wall_lamp, "wg_iron", "light", 1.6)
    snow(p, -OUT + 0.1, OUT - 0.1, 0.0, 0.10, 0.34, 0.09, 3)


def thermometer(p):
    """Riesenthermometer: minus vierzig, im Juli."""
    plate(p, rect(-0.62, 0.62, 0.55, 5.00), 0.0, 0.10, "white", 0.30, bevel=0.02)
    plate(p, rect(-0.10, 0.10, 1.30, 4.65), 0.100, 0.128, "wg_frost", 0.10)
    turned(p, [(0.36, 0.0), (0.32, 0.10), (0.18, 0.17), (0.0, 0.20)], "wg_red", (0, 1.10, 0.10), 20, "z")
    plate(p, rect(-0.055, 0.055, 1.20, 1.86), 0.128, 0.150, "wg_red", 0.03)
    for k in range(15):
        y = 1.62 + k * 0.205
        long = k % 5 == 0
        plate(p, rect(0.16, 0.42 if long else 0.30, y - 0.014, y + 0.014), 0.100, 0.112, "hall_navy")
    snow(p, -0.58, 0.58, 5.02, 0.08, 0.22, 0.09, 2)
    icicles(p, -0.50, 0.50, 0.56, 0.06, 7, 0.26, 4)


def ice_box(p):
    """Truhe „Ice“ vor der Tür, obenauf schläft ein Pinguin."""
    soft(p, (0, 0.62, 0), (1.9, 1.20, 0.80), "hall_blue", 0.04)
    for m in (-1, 1):
        plate(p, rect(m * 0.46 - 0.40, m * 0.46 + 0.40, 0.18, 1.08), 0.400, 0.424, "white", 0.03)
        p.rod((m * 0.12, 0.45, 0.450), (m * 0.12, 0.80, 0.450), 0.014, "steel", seg=6, r=0.0)
        put(p, at(m * 0.52, 0.64, 0.424), snowflake, 0.24, "hall_blue", 0.010)
    snow(p, -0.88, 0.88, 1.23, 0.0, 0.76, 0.10, 6)
    icicles(p, -0.9, 0.9, 1.18, 0.41, 13, 0.24, 7)
    xf = at(0.30, 1.42, 0.05, math.pi * 0.5) @ Matrix.Rotation(-math.pi * 0.5, 4, "X") @ Matrix.Translation((0, -0.35, 0))
    put(p, xf, penguin, 1.0, "wg_yellow", None, None)


def roof(p):
    house.flat_roof(p, OUT, DEEP, HIGH, "hall_blue", "wg_white", 0.28)
    snow(p, -OUT, OUT, HIGH + 0.30, 0.0, 0.52, 0.13, 5)
    icicles(p, -OUT + 0.1, OUT - 0.1, HIGH - 0.02, 0.10, 58, 0.55, 8)
    for x, z in ((-7.5, -6.0), (6.0, -12.0), (-2.0, -13.0)):
        put(p, at(x, HIGH + 0.20, z), house.air_unit)
    heap(p, 7.8, HIGH + 0.05, -5.0, 1.3, 0.55, 1.0)
    heap(p, -4.0, HIGH + 0.05, -9.0, 1.6, 0.50, 2.0)
    put(p, at(4.6, HIGH + 0.42, -1.2, 0.15), penguin, 1.7, None, "beanie", None)
    put(p, at(-6.4, HIGH + 0.36, -1.1, -0.2), penguin, 1.3, "wg_red", None, None)


def sign(p):
    put(p, at(0, 4.72, 0.12), sign_face)


def sign_face(p):
    soft(p, (0, 0, 0), (9.8, 1.42, 0.22), "hall_blue", 0.06)
    plate(p, rect(-4.74, 4.74, -0.60, 0.60), 0.106, 0.132, "white", 0.12, bevel=0.010)
    h.letters(p, "FROSTBYTE", 1.12, 0.12, "hall_blue", at(0.85, -0.03, 0.194), bold=0.024, bevel=0.016)
    put(p, at(-3.78, 0.0, 0.132), snowflake, 0.50, "home_sky", 0.05)
    snow(p, -4.8, 4.8, 0.73, 0.0, 0.26, 0.11, 9)
    icicles(p, -4.8, 4.8, -0.70, 0.02, 30, 0.42, 10)


VIEWS = {
    "tuer": ((0.0, 1.55, -0.35), (-0.4, 1.35, -9.0), 18),
    "podeste": ((-3.6, 1.55, -4.4), (-7.4, 1.10, -5.6), 18),
    "kasse": ((2.4, 1.6, -3.8), (3.4, 1.2, -9.0), 20),
    "truhen": ((-0.6, 1.7, -4.7), (-3.4, 0.8, -7.0), 20),
    "rechts": ((1.2, 1.6, -4.6), (7.4, 1.4, -5.0), 16),
    "lager": ((-1.4, 1.6, -8.0), (-4.6, 1.3, -10.8), 18),
    "vorn": ((-0.6, 1.7, -5.8), (-0.8, 1.2, 0.0), 16),
    "oben": ((0.0, 14.0, 1.5), (0.0, 0.0, -5.6), 24),
    "strasse": ((5.0, 1.8, 15.0), (0.0, 2.6, 0.0), 21),
}

if __name__ == "__main__":
    stage = lib.Stage("SWF_StoreFrostbyte", "store_frostbyte.glb", "StoreFrostbyte")
    build()
    house.part("Shell", shell)
    house.part("Roof", roof)
    house.part("Sign", sign)
    house.part("Panes", house.panes, WINDOWS)
    house.part("Glow", house.glow, WINDOWS)
    result = stage.finish()
    print("FROSTBYTE", result["total"], result["tris"])
    store_preview.run(stage, sys.modules["__main__"], "frostbyte")
