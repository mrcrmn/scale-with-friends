"""Verkaufsraum von „Blitzbyte“: Grafikkarten. Ein Teil je Zweck: Room (Hülle), Inside (Einrichtung), Lamps.

Raumsystem: Ursprung am Boden in der Mitte der Fassade, innen ist −Z, die Straße liegt bei +Z.
Texte, Regalfächer, Kasse und Kollision reisen als Extras mit (store_parts.finish); world/stores/store_plan.gd
liest sie, im Spiel steht also kein Maß doppelt.
"""

import math

from mathutils import Matrix, Vector

import swf_house as h
import swf_lib as lib
import store_parts as s
from store_parts import FLOOR, note
from swf_house import SOFT, at, disc, frame, plain, plate, poly, put, quad, rect, sheet, soft, turned

HX, Z0, Z1, CEIL = 5.78, -0.22, -7.70, 3.36
WINDOWS = [(-5.35, -1.45, 0.5, 2.35), (1.45, 5.35, 0.5, 2.35)]
BAY = 1.5
BAYS = [-4.9, -3.4, -1.9, -0.4, 1.1]          # Mitte je Feld der Kartenwand
TILL = (3.95, -3.6)
SHOW = (1.35, -5.35)                           # Drehteller mit der Karte des Monats
GONDOLA = (-2.6, -4.6, 2.8, 0.95, 1.36)       # x, z, Länge, Tiefe, Höhe
BIN = (-3.1, -2.25)
GATES = (0.98, -1.55)


def bolt(p, t, depth, mat):
    """Blitz der Marke, Höhe t, Mitte im Ursprung."""
    pts = [(0.1, 0.5), (-0.24, -0.06), (-0.03, -0.06), (-0.12, -0.5), (0.25, 0.1), (0.03, 0.1), (0.2, 0.5)]
    plate(p, [(x * t, y * t) for x, y in pts], 0.0, depth, mat, bevel=min(0.015, depth * 0.3))


def build():
    s.start()
    places()
    p = lib.Part("Room")
    room(p)
    p.build(SOFT)
    p = lib.Part("Inside")
    inside(p)
    s.finish(p)
    p = lib.Part("Lamps")
    lamps(p)
    p.build(SOFT)


def places():
    """Was das Spiel wissen muss: Fächer, Kasse, Licht und alles, woran man sich stößt."""
    s.hull(HX, Z0, Z1, CEIL, 6.0, 9.0, 4.6)
    for x in BAYS:
        s.bay(x, Z1, 0.0, BAY - 0.08, 0.796, 0.70, 0.10, 0.50, 2.3, (1.62, 0.20))
    x, z = TILL
    s.spot("till", x, 0.0, z, -math.pi * 0.5, 2.5, 0.80)
    s.spot("clerk", 4.98, 0.0, z, -math.pi * 0.5, 0.75)
    s.spot("gate_0", -GATES[0], 0.0, GATES[1], math.pi * 0.5)
    s.spot("gate_1", GATES[0], 0.0, GATES[1], math.pi * 0.5)
    s.spot("show", SHOW[0], 0.935, SHOW[1])
    for i, (lx, lz) in enumerate(((-3.2, -2.3), (3.2, -2.3), (-2.9, -6.1), (3.0, -5.6))):
        s.spot("lamp_%d" % i, lx, 2.85, lz, 0.0, 1.15, 5.0)
    s.solid(-1.88, 0.0, Z1 + 0.25, 7.62, 0.78, 0.50)                       # Kartenwand: Schränke und Aufsatz
    s.solid(-1.88, 1.50, Z1 + 0.18, 7.62, 0.95, 0.36)
    s.round_solid(SHOW[0], 0.0, SHOW[1], 0.60, 0.95)
    s.round_solid(SHOW[0], 0.95, SHOW[1], 0.44, 0.62)
    gx, gz, length, deep, high = GONDOLA
    s.solid(gx, 0.0, gz, length, high, deep * 0.9)
    s.solid(gx + length * 0.5 + 0.12, 0.0, gz, 0.26, high + 0.14, deep)
    s.solid(x, 0.0, z, 0.76, 0.99, 2.5)
    s.solid(HX - 0.15, 1.10, z, 0.30, 1.35, 2.7)
    s.round_solid(4.98, 0.0, z, 0.50, 1.7)
    s.solid(-HX + 0.22, 0.0, -3.75, 0.44, 0.58, 3.36)
    s.solid(-HX + 0.03, 1.2, -3.75, 0.07, 1.3, 3.2)
    for m in (-1, 1):
        s.solid(m * 3.80, 0.0, -0.72, 3.66, 0.44, 0.88)
        s.solid(m * GATES[0], 0.0, GATES[1], 0.10, 1.50, 0.50)
    s.solid(BIN[0], 0.0, BIN[1], 1.22, 0.84, 0.82)
    s.solid(1.85, 0.0, -1.75, 0.44, 0.52, 0.34, 0.2)
    s.round_solid(-5.30, 0.0, -1.62, 0.22, 0.9)
    s.solid(-4.35, 0.0, -1.99, 0.80, 1.3, 0.16, 0.35)
    s.solid(4.80, 0.0, -7.18, 1.24, 0.95, 0.84, 0.06)
    s.solid(3.98, 0.0, -7.44, 0.50, 1.2, 0.34, 0.35)
    s.solid(5.52, 0.0, -5.75, 0.36, 1.40, 0.36)
    for pz in (-2.55, -4.15):
        s.round_solid(2.55, 0.0, pz, 0.06, 0.97)
    decals()


def decals():
    """Bodenaufkleber, Spuren der Kundschaft und alles, was jemand irgendwo hingeklebt hat."""
    left, right, back, front = math.pi * 0.5, -math.pi * 0.5, 0.0, math.pi
    s.on_floor("shop_bolt_floor", 0.0, -2.75, 1.45, 1.45)
    for i, z in enumerate((-2.95, -3.80, -4.65)):
        s.on_floor("shop_wait_blue" if i else "shop_wait", 3.08, z, 0.52, 0.52, right + 0.06 * i)
    s.on_floor("shop_arrow", -0.95, -6.45, 0.55, 0.55, 0.0, 0.9)
    s.on_floor("shop_sale_floor", -3.1, -3.35, 0.80, 0.80, 0.25)
    s.on_floor("shop_tape_x", -2.42, -3.28, 0.46, 0.46, 0.1)                # hier tropft es aus der offenen Decke
    s.on_floor("splat", -1.95, -3.12, 0.40, 0.36, 0.4, 0.35)
    s.on_floor("shop_duct", 2.35, -6.32, 1.50, 0.13, 0.95)                  # Kabel vom Drehteller zur Wand
    s.on_floor("shop_hazard", 2.90, -7.28, 1.10, 0.14)
    for x, z, w, t in ((0.25, -1.25, 1.5, 0.2), (-3.2, -6.55, 1.9, 0.1), (-1.1, -6.70, 1.7, 1.3), (1.0, -6.75, 1.3, 2.0), (3.1, -3.7, 1.5, 1.6), (-4.6, -3.6, 1.6, 1.4), (4.3, -6.3, 1.6, 0.5)):
        s.on_floor("scuff", x, z, w, w * 0.8, t, 0.6)
    s.on_floor("tyre", 3.55, -6.35, 0.55, 1.6, 0.35, 0.45)                   # Sackkarre
    s.on_floor("shop_coffee", 5.15, -4.75, 0.34, 0.34, 0.5, 0.8)
    s.on_floor("shop_gum", -4.85, -2.75, 0.42, 0.42, 0.9)
    s.on_floor("shop_gum", 1.95, -2.35, 0.36, 0.36, 2.6)
    s.on_floor("shop_paws", -0.55, -5.05, 0.75, 0.75, -0.7, 0.8)             # die Ladenkatze heißt Kilowatt
    s.on_floor("shop_tape_corner", 4.02, -6.52, 0.42, 0.42, 0.06)
    s.on_floor("chips", -5.05, -6.9, 0.6, 0.6, 0.4, 0.6)
    # Theke
    s.on_floor("shop_coffee", 3.86, -4.62, 0.20, 0.20, 1.1, 0.9, 0.99)
    s.on_floor("sticker_rocket", 4.22, -2.95, 0.10, 0.10, 0.5, 1.0, 0.99)
    x, z = TILL
    s.on_wall("shop_qr", x - 0.325, 0.66, z + 0.86, right, 0.22, 0.22, 0.06)
    s.on_wall("sticker_bolt", x - 0.325, 0.36, z + 1.02, right, 0.12, 0.12, -0.3)
    s.on_wall("shop_smile", x - 0.325, 0.33, z + 0.62, right, 0.13, 0.13, 0.2)
    s.on_wall("tally", HX, 1.05 + 0.02, -5.25, right, 0.46, 0.32, 0.04, 0.85)      # Tage ohne Lieferung
    # Kartenwand
    s.on_wall("shop_no_lick", -5.65 - 0.045, 1.42, Z1 + 0.24, right, 0.30, 0.30)
    s.on_wall("shop_no_lick", 1.90, 1.42, Z1 + 0.24, left, 0.30, 0.30)
    for x, y, key, w, t in ((-4.55, 0.58, "sticker_chip", 0.13, 0.2), (-2.25, 0.26, "shop_fragile", 0.15, -0.12), (-0.05, 0.60, "sticker_rocket", 0.12, -0.3), (0.78, 0.30, "shop_barcode", 0.20, 0.05)):
        s.on_wall(key, x, y, Z1 + 0.466, back, w, w * (0.5 if key == "shop_barcode" else 1.0), t)
    # Wände: Abrieb, Risse, Zettel, Spinnweben
    s.on_wall("crack", 5.15, 2.75, Z1, back, 1.0, 0.8, 0.3, 0.55)
    s.on_wall("crack", -HX, 2.62, -7.1, left, 0.8, 0.7, 1.8, 0.45)
    s.on_wall("web", -HX, 3.05, -7.42, left, 0.56, 0.56, 0.0, 0.7)
    s.on_wall("web", HX, 3.05, -0.52, right, 0.52, 0.52, 0.0, 0.7)
    s.on_wall("drips", -HX, 2.12, -1.55, left, 0.55, 0.65, 0.0, 0.35)
    s.on_wall("scuff", HX, 0.55, -6.45, right, 1.1, 0.6, 0.2, 0.7)
    s.on_wall("scuff", 4.75, 0.62, Z1, back, 1.3, 0.7, 0.0, 0.7)
    s.on_wall("shop_hands", 3.42, 1.30, Z1, back, 0.42, 0.42, 0.2, 0.8)
    s.on_wall("shop_smile", 2.66, 1.92 - 0.02, Z1 + 0.03, back, 0.12, 0.12, -0.2)
    s.on_wall("shop_wet_floor", -1.30, 1.36 - 0.05, Z0, front, 0.24, 0.24, 0.05)
    s.on_wall("shop_sale", 1.17, 1.72, Z0, front, 0.42, 0.42, -0.12)
    s.on_wall("shop_fragile", 5.52 - 0.166, 0.82 - 0.62, -5.80, right, 0.13, 0.13, 0.1)


# --- Hülle ----------------------------------------------------------------------------------------

def room(p):
    s.room_shell(p, HX, Z0, Z1, CEIL, [*WINDOWS, s.DOOR])
    s.ceiling_grid(p, HX, Z0, Z1, CEIL)
    # Eine Deckenplatte fehlt seit der Eröffnung, die Kabel wissen warum
    plain(p, (-2.4, CEIL - 0.013, -3.22), (1.16, 0.003, 1.16), "ink", "y")
    for k in range(5):
        x = -2.75 + k * 0.16
        drop = 0.32 + 0.22 * ((k * 3) % 4) / 4
        p.tube([(x, CEIL - 0.01, -3.1 - 0.06 * k), (x + 0.02, CEIL - drop * 0.6, -3.15 - 0.05 * k), (x + 0.10, CEIL - drop, -3.2), (x + 0.20, CEIL - drop * 0.5, -3.3), (x + 0.22, CEIL - 0.01, -3.35)],
               0.011, ("ink", "blink", "paint", "yellow", "red")[k], seg=6)
    # Leiterbahnen im Boden führen vom Eingang zu den Karten
    y = FLOOR + 0.003
    for i, (x0, bend, x1, z1, mat) in enumerate(((-0.42, -5.72, -3.4, -6.80, "paint"), (-0.14, -5.98, -1.9, -6.80, "shop"), (0.14, -6.24, -0.4, -6.80, "paint"), (0.42, -2.55, 2.05, -3.35, "shop"))):
        side = math.copysign(0.22, x1 - x0)
        pts = [(x0, -0.35), (x0, bend + 0.22), (x0 + side, bend), (x1 - side, bend), (x1, bend - 0.22), (x1, z1)]
        trace(p, pts, 0.05, y, mat)
        turned(p, [(0.13, 0.0), (0.13, 0.004), (0.06, 0.004), (0.06, 0.0)], mat, (x1, y, z1 - 0.10), 18)
    # Matte im Eingang
    soft(p, (0, FLOOR + 0.008, -0.98), (1.55, 0.016, 0.86), "ink", 0.005)
    for k in range(9):
        plain(p, (0, FLOOR + 0.0175, -0.62 - k * 0.09), (1.42, 0.003, 0.03), "frame", "Yz")
    # Fensterbänke und Innenseite der Brüstung
    for a, b, y0, _y1 in WINDOWS:
        soft(p, ((a + b) * 0.5, y0 - 0.012, Z0 - 0.02), (b - a + 0.10, 0.04, 0.10), "white", 0.01)
    # Oberlichter in den Seitenwänden, wie außen
    for m in (-1, 1):
        for z in (-4.5 + 2.2, -4.5 - 1.4):
            with_window(p, m, z)


def trace(p, pts, w, y, mat):
    """Flaches Band entlang der Punkte (x, z), Ecken gerundet durch Scheiben."""
    for (xa, za), (xb, zb) in zip(pts, pts[1:]):
        dx, dz = xb - xa, zb - za
        n = math.hypot(dx, dz)
        if n < 1e-4:
            continue
        u, v = -dz / n * w * 0.5, dx / n * w * 0.5
        flat(p, [(xa + u, za + v), (xb + u, zb + v), (xb - u, zb - v), (xa - u, za - v)], y, mat)
    for x, z in pts[1:-1]:
        flat(p, [(x + w * 0.5 * math.cos(k * math.tau / 10), z + w * 0.5 * math.sin(k * math.tau / 10)) for k in range(10)], y + 0.0004, mat)


def flat(p, pts, y, mat):
    """Fläche am Boden, von oben zu sehen; pts als (x, z)."""
    put(p, at(0, y, 0, 0, -math.pi * 0.5), poly, [(x, -z) for x, z in pts], 0.0, mat)


def with_window(p, m, z):
    xf = at(m * HX, 2.5, z, -m * math.pi * 0.5)
    put(p, xf, quad, -0.8, 0.8, 0.0, 0.8, 0.004, "window")
    put(p, xf, frame, -0.8, 0.8, 0.0, 0.8, [(-0.02, 0.004), (-0.02, 0.03), (0.06, 0.03), (0.07, 0.0)], "trim")
    put(p, xf, plain, (0, 0.4, 0.016), (0.04, 0.8, 0.024), "trim", "xXZ")


# --- Einrichtung ----------------------------------------------------------------------------------

def inside(p):
    gpu_wall(p)
    show_table(p)
    gondola(p)
    till(p)
    tv_wall(p)
    windows(p)
    entrance(p)
    back_corner(p)
    signs(p)


def gpu_wall(p):
    for i, x in enumerate(BAYS):
        put(p, at(x, FLOOR, Z1), s.cabinet_bay, BAY)
        note("bay_%d" % i, x, FLOOR + 2.34, Z1 + 0.402, 0.0, BAY - 0.16, 0.12)
        s.price_card(p, "tag_%d" % i, x, Z1, 0.0, 0.665, 0.535)
    x1 = BAYS[-1] + BAY * 0.5
    soft(p, (BAYS[0] - BAY * 0.5 - 0.02, FLOOR + 1.22, Z1 + 0.24), (0.05, 2.44, 0.48), "engine", 0.01)
    soft(p, (x1 + 0.025, FLOOR + 1.22, Z1 + 0.24), (0.05, 2.44, 0.48), "engine", 0.01)
    # Leiter neben der Kartenwand, für die oberste Reihe und den Überblick
    lx, lz = 2.09, Z1 + 0.20
    top, foot = Vector((lx, FLOOR + 2.46, Z1 + 0.05)), Vector((lx, FLOOR, lz + 0.34))
    for m in (-0.165, 0.165):
        p.rod(tuple(foot + Vector((m, 0, 0))), tuple(top + Vector((m, 0, 0))), 0.018, "yellow", seg=8, r=0.0)
    for k in range(7):
        c = foot.lerp(top, 0.10 + k * 0.125)
        p.rod((lx - 0.165, c.y, c.z), (lx + 0.165, c.y, c.z), 0.013, "steel", seg=6, r=0.0)


def show_table(p):
    """Podest mit Drehteller; Karte und Teller setzt das Spiel, damit sie sich drehen."""
    x, z = SHOW
    turned(p, [(0.62, 0.0), (0.62, 0.10), (0.56, 0.13), (0.50, 0.13)], "ink", (x, FLOOR, z), 28)
    turned(p, [(0.50, 0.13), (0.46, 0.78), (0.52, 0.86), (0.54, 0.90), (0.50, 0.93), (0.0, 0.93)], "white", (x, FLOOR, z), 28)
    turned(p, [(0.547, 0.875), (0.547, 0.895)], "gpu_neon_cyan", (x, FLOOR, z), 28)
    turned(p, [(0.624, 0.03), (0.624, 0.06)], "gpu_neon_pink", (x, FLOOR, z), 28)
    # Glassturz auf Metallfuß
    turned(p, [(0.44, 0.93), (0.44, 0.96), (0.42, 0.97), (0.42, 0.93)], "steel", (x, FLOOR, z), 28)
    turned(p, [(0.43, 0.96), (0.43, 1.44), (0.40, 1.52), (0.30, 1.56), (0.0, 1.57)], "glass", (x, FLOOR, z), 28)
    # Kleine Tafel davor
    put(p, at(x, FLOOR + 0.55, z + 0.53, 0, -0.10), plate, rect(-0.22, 0.22, -0.09, 0.09), 0.0, 0.012, "ink", 0.012)
    note("show", x, FLOOR + 0.5512, z + 0.5435, 0.0, 0.40, 0.14, -0.10)


def gondola(p):
    x, z, length, deep, high = GONDOLA
    put(p, at(x, FLOOR, z), s.gondola, length, deep, high, 3)
    put(p, at(x + length * 0.5 + 0.002, FLOOR, z, math.pi * 0.5), s.hook_wall, deep, high + 0.14)
    put(p, at(x, FLOOR + high + 0.13, z), plate, rect(-0.50, 0.50, -0.10, 0.10), -0.012, 0.012, "yellow", 0.03, bevel=0.004)
    for yaw in (0.0, math.pi):
        note("aisle_%d" % (0 if yaw == 0.0 else 1), x, FLOOR + high + 0.13, z + (0.0135 if yaw == 0.0 else -0.0135), yaw, 0.92, 0.155)


def till(p):
    x, z = TILL
    put(p, at(x, FLOOR, z, -math.pi * 0.5), s.checkout, 2.4)
    # Anzeige der Kasse, zur Kundschaft (−X)
    note("till", x - 0.1165, FLOOR + 1.50, z + 0.98, -math.pi * 0.5, 0.40, 0.19)
    put(p, at(x - 0.324, FLOOR + 0.52, z, -math.pi * 0.5), bolt, 0.46, 0.016, "yellow")
    # Tafel „vier Karten je Hype“ am Tresen
    put(p, at(x - 0.33, FLOOR + 0.42, z - 0.80, -math.pi * 0.5), plate, rect(-0.27, 0.27, -0.17, 0.17), -0.004, 0.012, "ink", 0.02)
    note("limit", x - 0.3435, FLOOR + 0.42, z - 0.80, -math.pi * 0.5, 0.48, 0.28)
    # Rückwand hinter der Kasse
    xf = at(HX, FLOOR, z, -math.pi * 0.5)
    put(p, xf, back_shelf)
    for px, pz in ((2.55, -2.55), (2.55, -4.15)):
        put(p, at(px, FLOOR, pz), s.queue_post, (0.0, -1.6) if pz > -3.0 else None)
    put(p, at(2.55, FLOOR + 1.16, -4.15, -math.pi * 0.5), plate, rect(-0.17, 0.17, -0.12, 0.12), -0.007, 0.007, "white", 0.02)
    p.rod((2.55, FLOOR + 0.95, -4.15), (2.55, FLOOR + 1.06, -4.15), 0.008, "steel", seg=6, r=0.0)
    note("queue", 2.55 - 0.0085, FLOOR + 1.16, -4.15, -math.pi * 0.5, 0.31, 0.19)
    # Hocker und Gesundheitsmatte für den Verkäufer
    soft(p, (5.0, FLOOR + 0.008, z), (0.62, 0.016, 1.5), "engine", 0.005)


def back_shelf(p):
    """Regal hinter der Kasse: Reservierungen, Pokal, Modellauto, Kaktus."""
    for y in (1.18, 1.58, 1.98):
        soft(p, (0, y, 0.15), (2.7, 0.035, 0.28), "wood", 0.008)
        for m in (-1, 1):
            plain(p, (m * 1.1, y - 0.07, 0.10), (0.03, 0.12, 0.18), "steel", "xXyZ")
    s.goods(p, -1.30, -0.35, 1.198, 0.05, 0.26, 0.34, 2)
    s.goods(p, 0.30, 1.30, 1.198, 0.05, 0.26, 0.34, 7)
    s.goods(p, -1.30, 0.10, 1.598, 0.05, 0.26, 0.34, 11)
    # Pokal: „Verkäufer des Jahres“, einziger Teilnehmer
    turned(p, [(0.055, 0.0), (0.055, 0.03), (0.018, 0.045), (0.015, 0.09), (0.06, 0.12), (0.072, 0.21), (0.064, 0.21), (0.0, 0.14)], "gpu_gold", (0.42, 1.598, 0.15), 14)
    for m in (-1, 1):
        p.tube([(0.42 + m * 0.065, 1.79, 0.15), (0.42 + m * 0.105, 1.77, 0.15), (0.42 + m * 0.10, 1.73, 0.15), (0.42 + m * 0.055, 1.725, 0.15)], 0.007, "gpu_gold", seg=5)
    turned(p, [(0.05, 0.0), (0.062, 0.09), (0.05, 0.09), (0.0, 0.08)], "blink", (0.75, 1.598, 0.15), 12)
    put(p, at(0.75, 1.76, 0.15), h.puff, (0, 0, 0), 0.062, "pcb", 1, 1.4)
    for k in range(4):                                                     # Ordner
        soft(p, (0.98 + k * 0.075, 1.745, 0.15), (0.066, 0.29, 0.22), ("red", "paint", "yellow", "gate")[k], 0.006)
        plain(p, (0.98 + k * 0.075, 1.78, 0.2615), (0.044, 0.10, 0.003), "white", "Z")
    s.goods(p, -1.30, -0.10, 1.998, 0.05, 0.26, 0.38, 4)
    turned(p, [(0.0, 0.0), (0.13, 0.0), (0.13, 0.025), (0.0, 0.025)], "wood", (0.5, 1.998, 0.15), 16)
    put(p, at(0.5, 2.03, 0.15, 0.5), toy_robot_small)


def tv_wall(p):
    """Sechs Bildschirme an der linken Wand, darunter Lowboard mit Tastaturen zum Ausprobieren."""
    xf = at(-HX, FLOOR, -3.75, math.pi * 0.5)
    put(p, xf, tvs)
    for i in range(6):
        c, r = i % 3, i // 3
        z = -3.75 - (-1.08 + c * 1.08)
        note("tv_%d" % i, -HX + 0.0685, FLOOR + 2.18 - r * 0.64, z, math.pi * 0.5, 0.90, 0.48)


def tvs(p):
    soft(p, (0, 0.27, 0.21), (3.3, 0.50, 0.40), "frame", 0.016)
    soft(p, (0, 0.545, 0.215), (3.36, 0.045, 0.44), "wood", 0.012)
    for i in range(4):
        plate(p, rect(-1.60 + i * 0.81, -0.83 + i * 0.81, 0.07, 0.48), 0.408, 0.424, "engine", 0.012, bevel=0.005)
    for c in range(3):
        for r in range(2):
            x, y = -1.08 + c * 1.08, 2.18 - r * 0.64
            soft(p, (x, y, 0.035), (1.02, 0.60, 0.05), "ink", 0.014)
            quad(p, x - 0.485, x + 0.485, y - 0.275, y + 0.275, 0.0615, "shop_screen")
            plain(p, (x + 0.44, y - 0.288, 0.0615), (0.03, 0.006, 0.002), "led", "Z")
    for k, m in enumerate(("white", "ink", "shop")):                        # Tastaturen und Mäuse
        x = -1.05 + k * 1.05
        soft(p, (x, 0.582, 0.24), (0.46, 0.022, 0.16), m, 0.006)
        for r in range(4):
            plain(p, (x, 0.5955, 0.185 + r * 0.036), (0.43, 0.007, 0.026), "engine" if m != "ink" else "gpu_neon_pink", "xXYzZ")
        soft(p, (x + 0.34, 0.585, 0.25), (0.065, 0.035, 0.105), m, 0.014)
        p.tube([(x + 0.34, 0.583, 0.20), (x + 0.36, 0.572, 0.10), (x + 0.30, 0.572, 0.03)], 0.004, "ink", seg=4)


def windows(p):
    """Podeste und Auslage hinter den Schaufenstern."""
    for m in (-1, 1):
        a, b = sorted((m * 1.98, m * 5.62))
        soft(p, ((a + b) * 0.5, FLOOR + 0.205, -0.72), (b - a, 0.41, 0.86), "wood", 0.014)
        soft(p, ((a + b) * 0.5, FLOOR + 0.42, -0.72), (b - a + 0.02, 0.03, 0.88), "white", 0.008)
    y = FLOOR + 0.436
    put(p, at(-5.05, y, -0.62, 0.12), gpu_stand)
    put(p, at(-4.05, y, -0.70, -0.06), boxes)
    put(p, at(-3.15, y, -0.62, 0.0), monitor)
    put(p, at(-2.35, y, -0.62, -0.25), toy_robot)
    put(p, at(2.40, y, -0.62, 0.2), gpu_stand)
    put(p, at(3.40, y, -0.62, -0.05), monitor)
    put(p, at(4.35, y, -0.70, 0.1), boxes)
    put(p, at(5.15, y, -0.62, -0.2), gpu_stand)
    for x in (-5.05, -3.95, -2.35, 2.40, 4.35, 5.15):
        put(p, at(x + 0.02, y, -0.33, 0, -0.25), price_tag)
    # Prozentzeichen als Aktionsschild an der Scheibe
    turned(p, [(0.3, 0.0), (0.3, 0.006), (0.0, 0.006)], "red", (4.86, 1.75, -0.12), 28, "z")
    h.letters(p, "%", 0.42, 0.02, "white", at(4.86, 1.74, -0.105), bold=0.008, bevel=0.003)


def entrance(p):
    x, z = BIN
    put(p, at(x, FLOOR, z), s.bargain_bin, 1.2, 0.8)
    for m in (-1, 1):
        p.rod((x + m * 0.24, FLOOR + 0.82, z - 0.38), (x + m * 0.24, FLOOR + 1.20, z - 0.38), 0.008, "steel", seg=5, r=0.0)
    put(p, at(x, FLOOR + 1.20, z - 0.38), plate, rect(-0.34, 0.34, -0.11, 0.11), -0.008, 0.008, "red", 0.025)
    note("bin", x, FLOOR + 1.20, z - 0.3705, 0.0, 0.61, 0.175)
    put(p, at(1.85, FLOOR, -1.75, 0.2), s.basket_stack, 7)
    put(p, at(-5.30, FLOOR, -1.62), s.fake_plant)
    put(p, at(-4.35, FLOOR, -1.95, 0.35), cutout)


def cutout(p):
    """Pappaufsteller: Blob hält eine Grafikkarte hoch."""
    body = [(0.40 * math.cos(a) * (1.0 if math.sin(a) > 0 else 1.04), 0.72 + 0.60 * math.sin(a)) for a in (math.tau * k / 26 for k in range(26))]
    plate(p, [(x * 1.07, 0.72 + (y - 0.72) * 1.05) for x, y in body], -0.010, 0.0, "white")
    plate(p, body, 0.0, 0.004, "spring")
    poly(p, [(0.24 * math.cos(math.tau * k / 18), 0.50 + 0.27 * math.sin(math.tau * k / 18)) for k in range(18)], 0.0052, "cream")
    for m in (-1, 1):
        poly(p, disc(14, 0.062, m * 0.125, 0.96), 0.0055, "white")
        poly(p, disc(10, 0.034, m * 0.125 + 0.012, 0.955), 0.0068, "ink")
    poly(p, [(-0.11, 0.80), (-0.05, 0.755), (0.05, 0.755), (0.11, 0.80), (0.05, 0.725), (-0.05, 0.725)][::-1], 0.0058, "ink")
    for m in (-1, 1):                                                      # Arme hoch
        plate(p, [(m * 0.34, 0.80), (m * 0.44, 0.84), (m * 0.42, 1.38), (m * 0.31, 1.38)] if m < 0 else [(0.34, 0.80), (0.31, 1.38), (0.42, 1.38), (0.44, 0.84)][::-1], 0.004, 0.012, "spring", 0.02)
    plate(p, rect(-0.46, 0.46, 1.34, 1.64), 0.012, 0.020, "frame", 0.03)
    for k in range(3):
        poly(p, disc(16, 0.115, -0.29 + k * 0.29, 1.49), 0.0215, "engine")
        poly(p, disc(10, 0.036, -0.29 + k * 0.29, 1.49), 0.0228, "yellow")
    soft(p, (0, 0.02, -0.12), (0.62, 0.04, 0.36), "white", 0.008)
    plain(p, (0, 0.45, -0.10), (0.03, 0.86, 0.16), "card", "xXyYz")


def back_corner(p):
    """Rechts neben der Kartenwand: Tür zum Lager, Feuerlöscher, Palette mit Sackkarre, Wasserspender."""
    put(p, at(2.90, FLOOR, Z1), h.panel_door, 0.92, 2.08, "engine", "trim", "window", "steel", 2, True, -0.034)
    put(p, at(2.90, FLOOR + 0.98, Z1 + 0.036), plate, rect(-0.25, 0.25, -0.085, 0.085), 0.0, 0.010, "yellow", 0.012)
    note("staff", 2.90, FLOOR + 0.98, Z1 + 0.0475, 0.0, 0.44, 0.13)
    put(p, at(3.66, FLOOR, Z1), s.extinguisher)
    put(p, at(4.80, FLOOR, -7.18, 0.06), s.pallet)
    for i, (x, y, z, w, t, d, m) in enumerate(((-0.30, 0.0, 0.0, 0.55, 0.36, 0.62, "card"), (0.30, 0.0, 0.02, 0.52, 0.42, 0.60, "card"), (-0.26, 0.362, 0.0, 0.50, 0.32, 0.56, "card"), (0.28, 0.422, 0.0, 0.44, 0.26, 0.50, "cream"), (-0.22, 0.684, 0.02, 0.36, 0.22, 0.40, "card"))):
        xf = at(4.80 + x, FLOOR + 0.130 + y, -7.18 + z, 0.06 + 0.05 * math.sin(i * 2.0))
        put(p, xf, soft, (0, t * 0.5, 0), (w, t, d), m, 0.006)
        put(p, xf, plain, (0, t * 0.5, 0), (0.055, t + 0.004, d + 0.004), "tape", "YzZ")
        put(p, xf, plain, (w * 0.28, t * 0.62, d * 0.5 + 0.002), (0.13, 0.09, 0.003), "white", "Z")
    put(p, at(3.98, FLOOR, -7.42, 0.35), s.hand_truck)
    put(p, at(5.52, FLOOR, -5.75, -math.pi * 0.5), s.water_cooler)
    note("cooler", 5.52 - 0.166, FLOOR + 0.45, -5.75, -math.pi * 0.5, 0.26, 0.20)


def signs(p):
    # Hängeschilder: Name der Abteilung, von beiden Seiten
    for key, x, z, yaw, w, mat in (("hang_gpus", -1.9, -6.35, 0.0, 2.2, "shop"), ("hang_till", 3.25, -3.6, -math.pi * 0.5, 1.7, "spring")):
        put(p, at(x, 2.86, z, yaw), s.hanging_sign, w, 0.36, CEIL - 2.86 - 0.18, mat)
        for k, turn in enumerate((0.0, math.pi)):
            a = yaw + turn
            note("%s_%d" % (key, k), x + 0.0235 * math.sin(a), 2.86, z + 0.0235 * math.cos(a), a, w - 0.24, 0.26)
    # Plakate
    for key, x, y, z, yaw, w, t, paper in (
            ("poster_heat", -HX, 1.80, -6.35, math.pi * 0.5, 0.80, 1.08, "yellow"),
            ("poster_hype", HX, 1.80, -1.55, -math.pi * 0.5, 0.80, 1.08, "cream"),
            ("poster_ram", HX, 1.80, -6.85, -math.pi * 0.5, 0.72, 0.96, "mint"),
            ("poster_wanted", 4.70, 2.18, Z1, 0.0, 0.70, 0.92, "cream")):
        put(p, at(x, y, z, yaw), s.poster, w, t, paper)
        n = 0.0095
        note(key, x + n * math.sin(yaw), y, z + n * math.cos(yaw), yaw, w - 0.12, t - 0.16)
    # Uhr über der Lagertür, Zeiger als Text
    turned(p, [(0.24, 0.0), (0.24, 0.045), (0.205, 0.050), (0.200, 0.028), (0.0, 0.028)], "ink", (2.90, 2.72, Z1), 26, "z")
    turned(p, [(0.200, 0.0285), (0.0, 0.0295)], "white", (2.90, 2.72, Z1), 26, "z")
    note("clock", 2.90, 2.72, Z1 + 0.031, 0.0, 0.32, 0.12)
    # Kameras mit Hinweis
    for x, z in ((-4.6, -1.7), (4.4, -5.4)):
        put(p, at(x, CEIL, z), s.camera_dome)
    put(p, at(-1.18, 1.62, Z0 - 0.002, math.pi), plate, rect(-0.16, 0.16, -0.12, 0.12), 0.0, 0.006, "yellow", 0.012)
    note("camera", -1.18, 1.62, Z0 - 0.0095, math.pi, 0.28, 0.19)


# --- Leuchten -------------------------------------------------------------------------------------

PANELS = [(-3.6, -2.0), (0.0, -2.0), (3.6, -2.0), (-3.6, -4.42), (0.0, -4.42), (3.6, -4.42), (-3.6, -6.82), (0.0, -6.82), (3.6, -6.82)]


def lamps(p):
    for x, z in PANELS:
        s.light_panel(p, x, z, 1.12, 0.28, CEIL)
    # Stromschiene mit Strahlern auf die Kartenwand
    z = -6.05
    plain(p, (-1.9, CEIL - 0.05, z), (7.2, 0.035, 0.045), "ink")
    for m in (-1, 1):
        p.rod((-1.9 + m * 3.4, CEIL, z), (-1.9 + m * 3.4, CEIL - 0.04, z), 0.01, "ink", seg=6, r=0.0)
    for x in BAYS:
        p.rod((x, CEIL - 0.06, z), (x, CEIL - 0.14, z), 0.012, "ink", seg=6, r=0.0)
        xf = at(x, CEIL - 0.19, z, 0, 0.75)
        put(p, xf, turned, [(0.042, -0.10), (0.050, -0.10), (0.050, 0.07), (0.030, 0.09), (0.0, 0.09)], "ink", (0, 0, 0), 14)
        put(p, xf, turned, [(0.0, -0.096), (0.042, -0.096)], "lamp", (0, 0, 0), 14)


# --- Ausstellungsstücke ---------------------------------------------------------------------------

def price_tag(p):
    plate(p, rect(-0.09, 0.09, 0.0, 0.12), 0.0, 0.008, "yellow", 0.012)
    quad(p, -0.06, 0.03, 0.06, 0.085, 0.0095, "ink")
    quad(p, -0.06, 0.06, 0.03, 0.045, 0.0095, "ink")


def gpu_stand(p):
    """Grafikkarte auf Sockel, die drei Lüfter zum Betrachter."""
    soft(p, (0, 0.13, 0), (0.62, 0.26, 0.36), "white", 0.02)
    put(p, at(0, 0.28, 0.0, 0, -0.18), gpu)


def gpu(p):
    plate(p, rect(-0.34, 0.34, 0.0, 0.27), -0.05, 0.05, "frame", 0.035, bevel=0.012)
    plate(p, rect(-0.35, 0.33, -0.02, 0.02), -0.052, 0.045, "pcb", 0.0)
    plain(p, (-0.352, 0.12, 0.0), (0.012, 0.32, 0.12), "steel")
    for x in (-0.215, 0.0, 0.215):
        turned(p, [(0.1, 0.0), (0.1, 0.012), (0.092, 0.014), (0.088, 0.0)], "engine", (x, 0.135, 0.05), 20, "z")
        poly(p, disc(20, 0.09, x, 0.135), 0.0505, "ink")
        for k in range(7):
            put(p, at(x, 0.135, 0.052, 0, 0, k * math.tau / 7), poly, [(0.0, 0.02), (0.02, 0.02), (0.045, 0.082), (0.012, 0.086)], 0.0, "steel")
        turned(p, [(0.026, 0.0), (0.026, 0.012), (0.0, 0.014)], "spring", (x, 0.135, 0.05), 12, "z")


def monitor(p):
    """Bildschirm mit steigender Kurve, Tastatur davor."""
    soft(p, (0, 0.012, -0.03), (0.34, 0.024, 0.22), "steel", 0.008)
    soft(p, (0, 0.14, -0.07), (0.07, 0.26, 0.03), "steel", 0.01)
    plate(p, rect(-0.42, 0.42, 0.18, 0.7), -0.055, -0.02, "frame", 0.02, bevel=0.006)
    quad(p, -0.395, 0.395, 0.205, 0.675, -0.0185, "ink")
    for i, t in enumerate((0.08, 0.12, 0.1, 0.19, 0.26, 0.36)):
        quad(p, -0.34 + i * 0.12, -0.26 + i * 0.12, 0.24, 0.24 + t, -0.0175, ("paint", "pcb", "spring")[i % 3])
    quad(p, -0.34, 0.34, 0.228, 0.234, -0.0175, "white")
    soft(p, (0, 0.012, 0.17), (0.5, 0.022, 0.15), "white", 0.006)
    for r in range(3):
        plain(p, (0, 0.0245, 0.125 + r * 0.044), (0.46, 0.006, 0.032), "engine", "YZz")


def toy_robot_small(p):
    put(p, Matrix.Scale(0.36, 4), toy_robot)


def toy_robot(p):
    """Spielzeugroboter, das Maskottchen im Schaufenster."""
    for m in (-1, 1):
        soft(p, (m * 0.09, 0.05, 0.02), (0.13, 0.1, 0.18), "ink", 0.025)
        soft(p, (m * 0.09, 0.14, 0), (0.07, 0.1, 0.07), "steel", 0.012)
        p.tube([(m * 0.19, 0.42, 0), (m * 0.28, 0.36, 0.02), (m * 0.28, 0.24, 0.08)], 0.028, "steel", seg=8)
        p.merge(lib.ball(0.045), "spring", Matrix.Translation((m * 0.28, 0.22, 0.09)))
    soft(p, (0, 0.33, 0), (0.36, 0.3, 0.24), "paint", 0.04, seg=2)
    plate(p, rect(-0.11, 0.11, 0.26, 0.4), 0.118, 0.128, "white", 0.02)
    for i, m in enumerate(("red", "yellow", "led")):
        p.cyl((-0.06 + i * 0.06, 0.33, 0.128), 0.018, 0.016, m, "z", seg=10, r=0.004)
    soft(p, (0, 0.6, 0), (0.3, 0.22, 0.22), "gate", 0.05, seg=2)
    for m in (-1, 1):
        turned(p, [(0.042, 0.0), (0.042, 0.02), (0.0, 0.022)], "ink", (m * 0.065, 0.62, 0.108), 14, "z")
        poly(p, disc(8, 0.012, m * 0.065 + 0.012, 0.634), 0.1305, "white")
        turned(p, [(0.03, 0.0), (0.03, 0.03), (0.0, 0.03)], "spring", (m * 0.15, 0.6, 0) if m > 0 else (-0.18, 0.6, 0), 10, "x")
    p.rod((0, 0.7, 0), (0, 0.79, 0), 0.007, "steel", seg=6, r=0.0)
    p.merge(lib.ball(0.022), "red", Matrix.Translation((0, 0.8, 0)))


def boxes(p):
    """Pyramide aus bunten Verpackungen."""
    for x, y, m in ((-0.24, 0.0, "pcb"), (0.0, 0.0, "shop"), (0.24, 0.0, "damper"), (-0.12, 0.22, "spring"), (0.12, 0.22, "paint"), (0.0, 0.44, "blink")):
        soft(p, (x, y + 0.108, 0), (0.225, 0.212, 0.2), m, 0.008)
        poly(p, disc(12, 0.06, x, y + 0.115), 0.1015, "white")
        put(p, at(x, y + 0.115, 0.102), bolt, 0.085, 0.002, "ink")


# Vorschau: Bild -> Auge, Ziel, Brennweite
VIEWS = {
    "tuer": ((0.0, 1.55, -0.35), (-0.6, 1.25, -7.0), 18),
    "karten": ((-0.6, 1.55, -4.0), (-2.2, 1.35, -7.7), 20),
    "kasse": ((0.6, 1.6, -2.6), (4.8, 1.2, -4.2), 20),
    "tv": ((0.2, 1.6, -3.0), (-5.6, 1.4, -3.6), 20),
    "vorn": ((1.6, 1.7, -7.0), (-1.4, 1.2, 0.0), 18),
    "ecke": ((0.6, 1.6, -4.4), (4.4, 1.1, -7.6), 22),
    "oben": ((0.0, 9.5, 1.5), (0.0, 0.0, -4.0), 24),
}
