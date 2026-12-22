"""Landwirtschaft (build_country_decor.py): Tiere, Weide, Windpumpe, Silo, Gewächshaus, Hofladen, Reben."""

import math
import random

from mathutils import Matrix, Vector

import tech_parts as tech
from country_shapes import (BLACK, DARK, GALV, GALV_DARK, LEAF, LEAF_DARK, LOG, PLANK, RUST, SOIL, STONE, WHITE, at, bale, block_bale,
                            boards, corrugated, curve, deck, egg, hedge, lattice, leaf, limb, model, patches, plank, pole, puff, text, wheel)


# --- Tiere: Rumpf, Kopf, Bein und Schwanz einzeln, Ursprung jeweils im Gelenk ------------------

def cow():
    """Rumpf; Ursprung am Boden unter der Mitte. Flecken in der Farbe der Kuh (tint)."""
    p = model("cow")
    limb(p, [(0, 1.02, 0.74), (0, 0.95, 0.30), (0, 0.96, -0.26), (0, 1.03, -0.66)], [(0.27, 0.31), (0.37, 0.40), (0.36, 0.39), (0.24, 0.30)], WHITE, 16, 4)
    patches(p, [((0.30, 1.14, 0.34), (0.32, 0.34, 0.30)), ((-0.34, 1.0, -0.12), (0.26, 0.30, 0.34)), ((-0.16, 1.32, 0.66), (0.26, 0.26, 0.20)),
                ((0.26, 1.22, -0.48), (0.24, 0.24, 0.19))], "tint")
    egg(p, (0, 0.62, 0.40), (0.17, 0.12, 0.19), "land_pink", 10, 6)
    for x, z in ((-0.07, 0.34), (0.07, 0.34), (-0.07, 0.47), (0.07, 0.47)):
        p.cyl((x, 0.50, z), 0.02, 0.08, "land_pink", "y", seg=6, r=0.0)
    for s in (-1, 1):                                                          # Hüfte und Schulter
        egg(p, (s * 0.20, 0.90, 0.60), (0.15, 0.27, 0.19), WHITE, 10, 6)
        egg(p, (s * 0.19, 0.88, -0.52), (0.13, 0.25, 0.17), WHITE, 10, 6)
    p.build(60)


def cow_leg():
    """Ein Bein, Ursprung in der Hüfte (0,78 m über dem Boden)."""
    p = model("cow_leg")
    limb(p, [(0, 0.02, 0), (0, -0.30, 0.015), (0, -0.44, -0.005), (0, -0.66, 0.01)], [0.115, 0.078, 0.07, 0.058], WHITE, 9, 2)
    p.cyl((0, -0.725, -0.008), 0.082, 0.11, BLACK, "y", r2=0.066, seg=10, r=0.012)
    p.build(60)


def cow_head():
    """Hals und Kopf mit Halsband und Funkmodul; Ursprung am Halsansatz, Blick nach -Z."""
    p = model("cow_head")
    limb(p, [(0, -0.04, 0.12), (0, 0.06, -0.14), (0, 0.17, -0.38)], [(0.19, 0.25), (0.15, 0.20), (0.125, 0.15)], WHITE, 12, 3)
    limb(p, [(0, 0.25, -0.36), (0, 0.20, -0.54), (0, 0.09, -0.76)], [(0.165, 0.15), (0.145, 0.145), (0.105, 0.10)], WHITE, 12, 3)
    patches(p, [((0.13, 0.30, -0.44), (0.15, 0.17, 0.17))], "tint")
    egg(p, (0, 0.055, -0.82), (0.135, 0.10, 0.10), "land_pink", 12, 7)
    for s in (-1, 1):
        egg(p, (s * 0.058, 0.085, -0.905), (0.02, 0.017, 0.012), "land_face", 6, 4)
        egg(p, (s * 0.145, 0.265, -0.52), (0.026, 0.036, 0.034), BLACK, 8, 6)
        egg(p, (s * 0.165, 0.278, -0.535), (0.009, 0.011, 0.010), WHITE, 5, 4)
        egg(p, (s * 0.235, 0.275, -0.36), (0.115, 0.045, 0.062), "tint", 10, 5, (0.25, s * 0.25, s * -0.25))
        p.tube(curve([(s * 0.085, 0.36, -0.36), (s * 0.16, 0.42, -0.37), (s * 0.175, 0.50, -0.40)], 3), 0.026, "land_horn", seg=7)
    puff(p, (0, 0.38, -0.40), 0.075, WHITE, 2, 0.8, 0.12, 3)
    ring = [(0.182 * math.cos(math.tau * k / 18), 0.025 + 0.236 * math.sin(math.tau * k / 18), -0.06 - 0.10 * math.sin(math.tau * k / 18)) for k in range(19)]
    p.tube(ring, 0.024, "land_red", seg=6)                                     # Halsband mit Funkmodul: Die Kuh ist online
    p.box((0, -0.245, 0.04), (0.13, 0.11, 0.08), "land_yellow", 0.018)
    p.cyl((0.03, -0.235, -0.004), 0.014, 0.012, "land_led", "z", seg=8, r=0.0)
    p.build(60)


def cow_tail():
    p = model("cow_tail")
    limb(p, [(0, 0, -0.03), (0, -0.10, 0.07), (0, -0.38, 0.09), (0, -0.58, 0.08)], [0.030, 0.024, 0.018, 0.016], WHITE, 7, 2)
    egg(p, (0, -0.66, 0.08), (0.042, 0.10, 0.042), "tint", 8, 6)
    p.build(60)


def sheep():
    p = model("sheep")
    puff(p, (0, 0.66, 0.02), 0.40, "land_wool", 3, 0.92, 0.10, 5)
    puff(p, (0, 0.68, 0.30), 0.31, "land_wool", 3, 0.95, 0.11, 9)
    puff(p, (0, 0.70, -0.26), 0.31, "land_wool", 3, 0.98, 0.11, 12)
    puff(p, (0, 0.72, 0.60), 0.085, "land_wool", 2, 0.9, 0.12, 2)
    egg(p, (0.345, 0.76, 0.06), (0.07, 0.10, 0.12), "tint", 10, 6)            # Farbmarke der Herde
    p.build(70)


def sheep_leg():
    p = model("sheep_leg")
    limb(p, [(0, 0.04, 0), (0, -0.30, 0)], [0.055, 0.038], "land_face", 7, 1)
    p.cyl((0, -0.355, -0.004), 0.05, 0.07, BLACK, "y", r2=0.042, seg=8, r=0.008)
    p.build(60)


def sheep_head():
    p = model("sheep_head")
    limb(p, [(0, 0.0, 0.10), (0, 0.10, -0.08), (0, 0.13, -0.16)], [0.13, 0.105, 0.09], "land_wool", 9, 2)
    limb(p, [(0, 0.17, -0.12), (0, 0.13, -0.24), (0, 0.05, -0.38)], [(0.098, 0.105), (0.088, 0.09), (0.06, 0.055)], "land_face", 10, 3)
    puff(p, (0, 0.265, -0.12), 0.115, "land_wool", 2, 0.8, 0.12, 8)
    for s in (-1, 1):
        egg(p, (s * 0.145, 0.175, -0.11), (0.08, 0.026, 0.042), "land_face", 8, 5, (0.0, s * 0.3, s * -0.45))
        egg(p, (s * 0.078, 0.165, -0.235), (0.017, 0.024, 0.022), WHITE, 7, 5)
        egg(p, (s * 0.088, 0.163, -0.245), (0.010, 0.015, 0.014), BLACK, 6, 4)
    p.build(60)


# --- Weide -------------------------------------------------------------------------------------

def fence_rail():
    """3 m Koppelzaun aus Halbrundhölzern, Pfosten am linken Ende (x = -1,5)."""
    p = model("fence_rail")
    p.cyl((-1.5, 0.52, 0), 0.075, 1.24, PLANK, "y", r2=0.066, seg=9, r=0.018)
    p.cyl((0.0, 0.48, 0), 0.058, 1.14, PLANK, "y", r2=0.052, seg=8, r=0.014)
    for y, tilt, mat in ((0.90, 0.010, LOG), (0.50, -0.012, LOG)):
        p.cyl((0, y, -0.085), 0.048, 3.06, mat, "x", seg=8, r=0.012, rot=(0, 0, tilt))
        for x in (-1.42, 0.0):
            p.cyl((x, y, -0.135), 0.013, 0.012, GALV_DARK, "z", seg=6, r=0.0)
    p.build(45)


def fence_end():
    p = model("fence_end")
    p.cyl((0, 0.55, 0), 0.085, 1.30, PLANK, "y", r2=0.076, seg=10, r=0.02)
    p.build(45)


def gate():
    """Weidetor, 3 m, verzinktes Rohr mit Emaille-Schild; Pfosten außen."""
    p = model("gate")
    for s in (-1, 1):
        p.box((s * 1.5, 0.66, 0), (0.18, 1.56, 0.18), PLANK, 0.02)
        p.box((s * 1.5, 1.46, 0), (0.22, 0.05, 0.22), DARK, 0.018)
    frame = [(-1.33, 0.22, 0), (-1.33, 1.16, 0), (1.33, 1.16, 0), (1.33, 0.22, 0)]
    for a, b in zip(frame, frame[1:] + frame[:1]):
        pole(p, a, b, 0.026, GALV, 8)
    for q in frame:
        p.cyl(q, 0.032, 0.05, GALV, "y", seg=8, r=0.01)
    for y in (0.42, 0.64, 0.88):
        pole(p, (-1.33, y, 0), (1.33, y, 0), 0.018, GALV, 6)
    pole(p, (-1.31, 0.24, 0.01), (1.31, 1.14, 0.01), 0.018, GALV, 6)
    for y in (0.34, 1.04):
        p.box((-1.40, y, 0), (0.16, 0.05, 0.05), GALV_DARK, 0.01)
    p.tube(curve([(1.33, 0.86, -0.02), (1.42, 0.78, -0.10), (1.50, 0.86, -0.10)], 4), 0.012, GALV_DARK, seg=5)
    p.box((0, 0.80, -0.035), (0.92, 0.44, 0.02), WHITE, 0.03)
    p.build(45)


def tub_trough():
    """Viehtränke aus einer alten Badewanne auf Pfannenfüßen, mit Wasserhahn und Quietscheente."""
    p = model("tub_trough")

    def oval(w, l, y, n=22):
        def bend(v):
            return math.copysign(abs(v) ** 0.8, v)
        return [Vector((w * bend(math.cos(math.tau * k / n)), y, l * bend(math.sin(math.tau * k / n)))) for k in range(n)]
    p.loft([oval(0.20, 0.52, 0.16), oval(0.28, 0.66, 0.21), oval(0.34, 0.76, 0.40), oval(0.365, 0.81, 0.60), oval(0.41, 0.86, 0.625),
            oval(0.405, 0.855, 0.655), oval(0.35, 0.79, 0.65), oval(0.34, 0.775, 0.55)], WHITE)
    p.loft([oval(0.33, 0.765, 0.552), oval(0.32, 0.755, 0.562)], "home_water")
    for sx in (-1, 1):
        for z in (-0.46, 0.46):
            limb(p, [(sx * 0.20, 0.24, z), (sx * 0.28, 0.12, z * 1.04), (sx * 0.30, 0.03, z * 1.08)], [0.045, 0.032, 0.045], RUST, 7, 2)
    pole(p, (0, 0, 0.98), (0, 0.92, 0.98), 0.030, GALV_DARK, 8)
    p.tube(curve([(0, 0.90, 0.98), (0, 0.98, 0.90), (0, 0.95, 0.72), (0, 0.80, 0.70)], 4), 0.028, GALV_DARK, seg=8)
    p.torus((0, 1.02, 0.94), 0.055, 0.012, "land_red", "y", 12, 5)
    pole(p, (0, 0.94, 0.94), (0, 1.03, 0.94), 0.012, GALV_DARK, 6)
    egg(p, (0.10, 0.575, -0.32), (0.055, 0.045, 0.07), "land_yellow", 10, 7)
    egg(p, (0.10, 0.632, -0.36), (0.034, 0.034, 0.034), "land_yellow", 8, 6)
    egg(p, (0.10, 0.628, -0.40), (0.016, 0.008, 0.016), "land_orange", 6, 4)
    p.build(50)


def wind_pump():
    """Turm der Windpumpe; Kopf und Rad drehen sich, siehe CountryPlan.JOINTS."""
    p = model("wind_pump")
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * 0.98, 0.04, sz * 0.98), (0.36, 0.26, 0.36), STONE, 0.04)
    corner = lattice(p, 1.96, 0.34, 6.5, 6, GALV, 0.034, 0.013, 0.1)
    deck(p, [(-0.44, -0.44), (0.44, -0.44), (0.44, 0.44), (-0.44, 0.44)], 5.66, 5.71, PLANK, 0.02)

    def front(t):
        return (corner(0, t) + corner(1, t)) * 0.5 + Vector((0, 0, -0.03))
    for k in range(17):                                                        # Leiter an der Vorderseite
        c = front(0.05 + k * 0.05)
        pole(p, c - Vector((0.16, 0, 0)), c + Vector((0.16, 0, 0)), 0.011, GALV_DARK, 5)
    for s in (-1, 1):
        pole(p, front(0.03) + Vector((s * 0.16, 0, 0)), front(0.87) + Vector((s * 0.16, 0, 0)), 0.014, GALV_DARK, 6)
    pole(p, (0, 0.2, 0), (0, 6.6, 0), 0.028, GALV_DARK, 8)                    # Gestänge zum Brunnen
    p.cyl((0, 0.20, 0), 0.36, 0.44, STONE, "y", seg=16, r=0.04)
    p.cyl((0, 0.47, 0), 0.10, 0.18, "land_green", "y", seg=12, r=0.02)
    p.tube(curve([(0.08, 0.50, 0), (0.45, 0.52, 0), (0.98, 0.46, 0.06), (1.16, 0.30, 0.10)], 4), 0.036, "land_green", seg=8)
    p.cyl((0, 6.62, 0), 0.10, 0.12, GALV_DARK, "y", seg=12, r=0.02)
    p.build(45)


def wind_pump_head():
    """Getriebe und Windfahne, dreht sich auf dem Turm (Ursprung in der Turmachse)."""
    p = model("wind_pump_head")
    p.box((0, 0.10, 0.02), (0.22, 0.24, 0.46), "land_green", 0.05)
    p.cyl((0, 0.10, -0.26), 0.07, 0.14, GALV_DARK, "z", seg=12, r=0.01)
    pole(p, (0, 0.14, 0.2), (0, 0.20, 1.42), 0.022, GALV_DARK, 6)
    pole(p, (0, 0.02, 0.2), (0, 0.06, 1.42), 0.016, GALV_DARK, 6)
    with p.placed(Matrix.Rotation(math.pi / 2, 4, "Y")) as q:                  # Fahne in der y-z-Ebene
        q.plate([(-0.95, -0.12), (-1.95, -0.40), (-2.06, 0.13), (-1.95, 0.66), (-0.95, 0.38)], "land_red", -0.012, 0.012, 0.06, 3)
        for turn, x in ((0.0, -1.5), (math.pi, 1.5)):
            with q.placed(Matrix.Rotation(turn, 4, "Y") @ Matrix.Translation((x, 0.13, 0.013))) as f:
                text(f, "AIRFLOW", 0.21, WHITE, 1, 0.02)
    p.build(45)


def wind_pump_rotor():
    """Windrad mit 18 Blättern; Ursprung in der Nabe, Achse Z."""
    p = model("wind_pump_rotor")
    p.cyl((0, 0, -0.02), 0.11, 0.16, "land_red", "z", seg=14, r=0.03)
    n = 18
    for k in range(n):
        with p.placed(Matrix.Rotation(math.tau * k / n, 4, "Z")) as q:
            blade = [Vector((-0.05, 0.46, 0.05)), Vector((0.05, 0.46, -0.05)), Vector((0.135, 1.22, -0.075)), Vector((-0.135, 1.22, 0.075))]
            lift = Vector((0.006, 0, 0.008))
            q.loft([[v + lift for v in blade], [v - lift for v in blade]], GALV if k % 6 else WHITE)
    for k in range(6):
        a = math.tau * (k + 0.5) / 6
        pole(p, (0, 0, -0.02), (math.cos(a) * 1.10, math.sin(a) * 1.10, 0.03), 0.014, GALV_DARK, 5)
    p.torus((0, 0, 0.03), 0.62, 0.014, GALV_DARK, "z", 26, 5)
    p.torus((0, 0, 0.05), 1.10, 0.014, GALV_DARK, "z", 32, 5)
    p.build(40)


# --- Hof ---------------------------------------------------------------------------------------

def silo():
    """Futtersilo auf vier Beinen mit Trichter, Leiter und Schild."""
    p = model("silo")
    r = 1.22
    prof = [(1.02, 0.0), (1.02, 0.17), (2.05, r)]
    y = 2.05
    while y < 5.0:
        prof += [(y + 0.10, r + 0.018), (y + 0.20, r)]
        y += 0.2
    prof += [(5.10, r + 0.05), (5.16, r + 0.05), (5.62, 0.52), (5.68, 0.30), (5.68, 0.0)]
    p.turned(prof, GALV, axis="y", seg=28)
    for h in (2.05, 3.55, 5.12):
        p.torus((0, h, 0), r + 0.012, 0.028, GALV_DARK, "y", 28, 6)
    p.cyl((0, 5.76, 0), 0.34, 0.14, "land_red", "y", seg=16, r=0.04)
    p.cyl((0, 0.90, 0), 0.17, 0.30, GALV_DARK, "y", seg=14, r=0.02)
    p.box((0.22, 0.86, 0), (0.26, 0.05, 0.22), "land_red", 0.012)
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        c, s = math.cos(a), math.sin(a)
        with p.placed(Matrix.Rotation(-a, 4, "Y")) as q:
            q.box((r + 0.02, 1.70, 0), (0.09, 3.36, 0.14), GALV_DARK, 0.012)
            q.box((r + 0.02, 0.03, 0), (0.34, 0.10, 0.34), STONE, 0.02)
        a2 = a + math.tau / 4
        for u, v in ((0.25, 1.75), (1.75, 0.25)):
            pole(p, (c * r, u, s * r), (math.cos(a2) * r, v, math.sin(a2) * r), 0.020, GALV_DARK, 5)
    for s in (-1, 1):                                                          # Leiter mit Rückenschutz
        pole(p, (r + 0.17, 0.25, s * 0.19), (r + 0.17, 5.75, s * 0.19), 0.020, GALV_DARK, 6)
        p.tube(curve([(r + 0.17, 5.75, s * 0.19), (r + 0.05, 5.92, s * 0.19), (r - 0.25, 5.85, s * 0.19), (r - 0.30, 5.55, s * 0.19)], 3), 0.020, GALV_DARK, seg=6)
    for k in range(19):
        pole(p, (r + 0.17, 0.4 + k * 0.28, -0.19), (r + 0.17, 0.4 + k * 0.28, 0.19), 0.013, GALV_DARK, 5)
    for h in (2.6, 3.4, 4.2, 5.0):
        p.tube([(r + 0.17 + 0.32 * math.sin(math.pi * k / 8), h, -0.27 * math.cos(math.pi * k / 8)) for k in range(9)], 0.014, "land_yellow", seg=5)
    p.box((0, 3.72, -r - 0.075), (1.56, 0.86, 0.05), WHITE, 0.03)
    for x in (-0.5, 0.5):
        p.box((x, 3.72, -r + 0.06), (0.06, 0.60, 0.26), GALV_DARK, 0.01)
    p.build(40)


def greenhouse():
    """Gewächshaus, 4,4 × 7 m: Tomaten, Pflanzenlicht und zur Heizung zwei offene GPU-Gestelle."""
    p = model("greenhouse")
    w, l, h, top = 4.4, 7.0, 1.75, 2.95
    hw, hl = w / 2, l / 2
    for x, z, sx, sz in ((-hw, 0, 0.16, l + 0.16), (hw, 0, 0.16, l + 0.16), (0, hl, w, 0.16), (-1.375, -hl, w - 2.75, 0.16), (1.375, -hl, w - 2.75, 0.16)):
        p.box((x, 0.12, z), (sx, 0.42, sz), STONE, 0.02)
    deck(p, [(-0.55, -hl - 0.6), (0.55, -hl - 0.6), (0.55, hl - 0.7), (-0.55, hl - 0.7)], -0.1, 0.05, "land_gravel", 0.03)
    n = 5
    for k in range(n + 1):
        z = -hl + l * k / n
        for s in (-1, 1):
            p.box((s * hw, 0.33 + (h - 0.33) / 2, z), (0.07, h - 0.33, 0.07), WHITE, 0.012, seg=1)
            pole(p, (s * hw, h, z), (0, top, z), 0.036, WHITE, 6)
        pole(p, (-hw, h, z), (hw, h, z), 0.018, WHITE, 5)
    for s in (-1, 1):
        for y in (0.36, 1.05, h):
            p.box((s * hw, y, 0), (0.055, 0.055, l), WHITE, 0.0)
        p.box((s * hw / 2, (h + top) / 2, 0), (0.05, 0.05, l), WHITE, 0.01, seg=1)
        for z in [-hl + l * (k + 0.5) / n for k in range(n)]:
            pole(p, (s * hw, h, z), (0, top, z), 0.018, WHITE, 5)
            pole(p, (s * hw, 0.36, z), (s * hw, h, z), 0.018, WHITE, 5)
    p.box((0, top + 0.01, 0), (0.12, 0.09, l + 0.12), WHITE, 0.02)
    # Glas: je eine Scheibe pro Seite, eine Dachluke steht offen
    pane = "land_glass"
    slope, length = math.atan2(top - h, hw), math.hypot(top - h, hw)
    for s in (-1, 1):
        p.box((s * (hw + 0.005), (0.34 + h) / 2, 0), (0.012, h - 0.34, l - 0.02), pane, 0.0)
        p.box((s * hw / 2, (h + top) / 2 + 0.03, 0), (length, 0.012, l), pane, 0.0, rot=(0, 0, -s * slope))
    p.box((-0.72, 2.92, 0.7), (1.24, 0.03, 1.32), pane, 0.0, rot=(0, 0, 0.12))
    for z in (0.06, 1.34):
        pole(p, (-0.10, 3.0, z), (-1.34, 2.85, z), 0.02, WHITE, 5)
    pole(p, (-1.34, 2.85, 0.06), (-1.34, 2.85, 1.34), 0.02, WHITE, 5)
    pole(p, (-1.0, 2.36, 0.7), (-1.30, 2.84, 0.7), 0.012, GALV_DARK, 5)
    for z in (-hl, hl):
        front = z < 0
        for x0, x1 in (((-hw, -0.55), (0.55, hw)) if front else ((-hw, hw),)):
            p.box(((x0 + x1) / 2, (0.34 + h) / 2, z), (x1 - x0, h - 0.34, 0.012), pane, 0.0)
        with p.placed(Matrix.Translation((0, 0, z))) as q:
            q.plate([(-hw, h), (hw, h), (0, top)], pane, -0.006, 0.006)
            for x in (-1.1, 1.1):
                pole(q, (x, 0.33, 0), (x, h + (top - h) * (1 - abs(x) / hw), 0), 0.018, WHITE, 5)
            pole(q, (0, h if front else 0.33, 0), (0, top, 0), 0.018, WHITE, 5)
    for s in (-1, 1):
        p.box((s * 0.56, 0.95, -hl), (0.07, 1.85, 0.08), WHITE, 0.012)
    p.box((0, 1.86, -hl), (1.2, 0.07, 0.08), WHITE, 0.012)
    with p.placed(Matrix.Translation((0.53, 0, -hl - 0.03)) @ Matrix.Rotation(-1.9, 4, "Y")) as q:       # offene Tür
        for x in (-1.02, -0.04):
            q.box((x, 0.94, 0), (0.06, 1.76, 0.04), "land_green", 0.01)
        for y in (0.09, 0.82, 1.79):
            q.box((-0.53, y, 0), (1.04, 0.07, 0.04), "land_green", 0.01)
        q.box((-0.53, 0.94, 0), (0.96, 1.7, 0.01), pane, 0.0)
        q.cyl((-0.96, 0.95, -0.05), 0.02, 0.10, GALV_DARK, "y", seg=8, r=0.005)
    rng = random.Random(4)
    for s in (-1, 1):                                                          # Beete, Tomaten an Stäben, Lampen darüber
        x = s * 1.42
        p.box((x, 0.20, -0.45), (1.10, 0.36, 5.6), DARK, 0.02)
        p.box((x, 0.36, -0.45), (1.00, 0.08, 5.5), SOIL, 0.03)
        for k in range(8):
            z, dx = -2.95 + k * 0.71, s * (0.16 if k % 2 else -0.16)
            tomato(p, (x + dx, 0.38, z), 1.12 + rng.uniform(-0.1, 0.08), k * 7 + (50 if s > 0 else 0))
        p.box((x, 1.90, -0.45), (0.10, 0.05, 5.4), GALV, 0.012)
        p.box((x, 1.865, -0.45), (0.06, 0.03, 5.3), "land_grow", 0.008)
        for z in (-2.6, 1.7):
            pole(p, (x, 1.92, z), (x, 2.28, z), 0.006, GALV_DARK, 4)
        with p.placed(at((s * 1.42, 0.05, 3.02), s * 20)) as q:
            gpu_heater(q)
    p.build(35)


def tomato(p, c, h, seed):
    rng = random.Random(seed)
    x, y, z = c
    pole(p, c, (x, y + h + 0.1, z), 0.011, LOG, 5)
    for k in range(7):
        a, t = k * 2.4 + seed, 0.16 + 0.80 * k / 7
        r = 0.30 * (1.1 - 0.5 * t)
        o = Vector((x, y + h * t, z))
        leaf(p, o, o + Vector((math.cos(a) * r, 0.05, math.sin(a) * r)), 0.17, LEAF if k % 3 else LEAF_DARK, 0.3)
        leaf(p, o, o + Vector((math.cos(a + 2.0) * r * 0.8, -0.03, math.sin(a + 2.0) * r * 0.8)), 0.15, LEAF_DARK if k % 2 else LEAF, 0.35)
    for k in range(4):
        a, t = rng.uniform(0, 6.28), 0.2 + 0.17 * k
        puff(p, (x + math.cos(a) * 0.115, y + h * t, z + math.sin(a) * 0.115), 0.045, "land_apple" if k < 3 else "land_corn", 1, 0.9)


def gpu_heater(p):
    """Offenes Gestell mit Grafikkarten, Lüfter nach vorn (-Z)."""
    for x in (-0.42, 0.42):
        for z in (-0.16, 0.16):
            p.box((x, 0.55, z), (0.045, 1.10, 0.045), LOG, 0.0)
    for y in (0.28, 0.80):
        p.box((0, y, 0), (0.90, 0.04, 0.36), LOG, 0.006, seg=1)
        for k in range(4):
            x = -0.30 + k * 0.2
            p.box((x, y + 0.16, 0), (0.10, 0.24, 0.32), BLACK, 0.0)
            with p.on("-z", (x, y + 0.16, -0.162)) as q:
                q.ink(tech.circle(0, 0.045, 0.042, 12), GALV_DARK)
                q.ink(tech.circle(0, -0.055, 0.042, 12), GALV_DARK)
                q.ink(tech.rect(0, 0.108, 0.06, 0.012), "land_led", 2)
        p.tube(curve([(-0.40, y + 0.30, 0.10), (0, y + 0.38, 0.14), (0.40, y + 0.28, 0.10)], 3), 0.014, "land_orange", seg=5)


def farm_stand():
    """Hofladen am Straßenrand: Bretterbude mit Auslage, Kreidetafel, Kasse des Vertrauens und Kamera."""
    p = model("farm_stand")
    w, d = 2.8, 1.5
    for sx in (-1, 1):
        p.box((sx * (w / 2 - 0.06), 1.12, -d / 2 + 0.06), (0.11, 2.30, 0.11), LOG, 0.012)
        p.box((sx * (w / 2 - 0.06), 1.00, d / 2 - 0.06), (0.11, 2.06, 0.11), LOG, 0.012)
        with p.placed(at((sx * (w / 2 - 0.02), 0, 0), 90)) as q:
            boards(q, -d / 2 + 0.05, d / 2 - 0.05, 0.10, lambda x: 1.98 + x * 0.12, 0, (PLANK, PLANK, DARK), 11 + sx, 0.2, r=0.0)
    boards(p, -w / 2 + 0.04, w / 2 - 0.04, 0.10, 2.02, d / 2 - 0.02, (PLANK, PLANK, LOG, DARK), 5, 0.21, r=0.0)
    p.box((0, 0.08, 0), (w, 0.10, d), DARK, 0.015)
    corrugated(p, (0, 2.24, -0.10), w + 0.5, d + 0.62, "land_barn", 14, 0.020, (0.115, 0, 0))
    for k in range(10):                                                        # gestreifter Volant
        x = -w / 2 - 0.14 + (w + 0.28) * (k + 0.5) / 10
        hang = [(x - 0.153, 0.12), (x + 0.153, 0.12), (x + 0.153, -0.10), (x + 0.10, -0.17), (x, -0.20), (x - 0.10, -0.17), (x - 0.153, -0.10)]
        with p.on("-z", (0, 2.20, -d / 2 - 0.34)) as q:
            q.plate([(-a, b) for a, b in hang], WHITE if k % 2 else "land_green", -0.006, 0.006)
    # Schräge Auslage mit vier Kisten, dahinter ein Regal
    p.box((0, 0.74, -0.10), (w - 0.2, 0.05, 0.86), LOG, 0.01, rot=(-0.26, 0, 0))
    for x in (-w / 2 + 0.2, 0, w / 2 - 0.2):
        p.box((x, 0.36, -0.42), (0.08, 0.56, 0.08), LOG, 0.01)
    goods = [("land_apple", 0.062, 0.92), ("land_corn", 0.055, 1.15), ("land_pumpkin", 0.088, 0.78), (LEAF, 0.075, 0.85)]
    for k, (mat, r, squash) in enumerate(goods):
        with p.placed(Matrix.Translation((-0.93 + k * 0.62, 0.80, -0.12)) @ Matrix.Rotation(-0.26, 4, "X")) as q:
            crate(q, 0.56, 0.17, 0.66)
            fill_crate(q, 0.56, 0.17, 0.66, mat, r, squash, k)
    p.box((0, 1.30, 0.52), (w - 0.2, 0.04, 0.30), LOG, 0.008)
    for k in range(9):                                                         # Einmachgläser und Honig
        x = -1.15 + k * 0.20
        if k in (4, 5):
            continue
        p.cyl((x, 1.40, 0.50), 0.060, 0.15, ("land_apple", "land_corn", "land_grape")[k % 3], "y", seg=10, r=0.0)
        p.cyl((x, 1.485, 0.50), 0.052, 0.03, WHITE, "y", seg=10, r=0.0)
    for k in range(3):                                                         # Eierkartons
        p.box((-0.24 - 0.02 * k, 1.355 + 0.075 * k, 0.50), (0.32, 0.07, 0.22), "land_slate" if k % 2 else STONE, 0.018, rot=(0, 0.06 * k, 0))
    # Kasse des Vertrauens auf eigenem Pfosten, die Kamera schaut trotzdem zu
    p.box((1.62, 0.52, -0.62), (0.09, 1.06, 0.09), PLANK, 0.012)
    p.box((1.62, 1.16, -0.62), (0.34, 0.26, 0.24), "land_red", 0.022)
    p.box((1.62, 1.30, -0.62), (0.38, 0.04, 0.28), DARK, 0.012)
    p.box((1.62, 1.322, -0.62), (0.13, 0.008, 0.022), BLACK, 0.0)
    p.cyl((1.62, 1.09, -0.75), 0.026, 0.04, "land_yellow", "z", seg=10, r=0.006)
    p.box((1.28, 1.92, -0.74), (0.05, 0.05, 0.16), GALV_DARK, 0.01)
    p.box((1.28, 1.90, -0.88), (0.12, 0.11, 0.22), WHITE, 0.022, rot=(-0.30, -0.35, 0))
    p.cyl((1.315, 1.865, -1.0), 0.036, 0.04, "land_lens", "z", seg=12, r=0.006, rot=(-0.30, -0.35, 0))
    p.cyl((1.26, 1.93, -0.995), 0.009, 0.02, "land_beacon", "z", seg=6, r=0.0, rot=(-0.30, -0.35, 0))
    with p.placed(at((-1.72, 0, -0.72), 14, 9)) as q:                         # Kreidetafel
        q.box((0, 0.56, 0), (0.66, 1.02, 0.035), LOG, 0.012)
        q.box((0, 0.59, -0.012), (0.56, 0.86, 0.03), "land_slate", 0.006)
        q.box((0, 0.42, 0.20), (0.50, 0.84, 0.03), LOG, 0.01, rot=(-0.42, 0, 0))
    p.build(38)


def crate(p, w, h, d, mat=LOG):
    """Obstkiste aus Leisten, oben offen; Boden bei y = 0."""
    p.box((0, 0.012, 0), (w - 0.03, 0.02, d - 0.03), DARK, 0.0)
    for s in (-1, 1):
        for y in (h * 0.28, h * 0.78):
            p.box((0, y, s * (d / 2 - 0.008)), (w, h * 0.38, 0.016), mat, 0.0)
            p.box((s * (w / 2 - 0.008), y, 0), (0.016, h * 0.38, d - 0.03), mat, 0.0)
        for t in (-1, 1):
            p.box((s * (w / 2 - 0.03), h * 0.5, t * (d / 2 - 0.03)), (0.035, h, 0.035), PLANK, 0.0)


def fill_crate(p, w, h, d, mat, r, squash, seed):
    """Früchte in einer Lage, locker verteilt, darunter eine Füllung."""
    rng = random.Random(seed + 20)
    nx, nz = max(2, int((w - 0.06) / (r * 2.05))), max(2, int((d - 0.06) / (r * 2.05)))
    p.box((0, h * 0.45, 0), (w - 0.05, h * 0.5, d - 0.05), mat, 0.0)
    for i in range(nx):
        for k in range(nz):
            x, z = (i - (nx - 1) / 2) * r * 2.05, (k - (nz - 1) / 2) * r * 2.05
            puff(p, (x + rng.uniform(-0.1, 0.1) * r, h * 0.74 + rng.uniform(0.0, 0.7) * r, z + rng.uniform(-0.1, 0.1) * r), r, mat, 1 if r < 0.07 else 2, squash)


def fruit_crates():
    """Gestapelte Obstkisten mit Äpfeln, eine umgekippt."""
    p = model("fruit_crates")
    for c, yaw, mat in (((0, 0, 0), 4, "land_apple"), ((0.62, 0, 0.05), -7, "land_corn"), ((0.10, 0.30, 0.01), -5, "land_apple")):
        with p.placed(at(c, yaw)) as q:
            crate(q, 0.56, 0.28, 0.40)
            fill_crate(q, 0.56, 0.28, 0.40, mat, 0.06, 0.92, int(yaw) + 30)
    with p.placed(at((-0.52, 0.28, -0.12), 28, 0, 90)) as q:
        crate(q, 0.56, 0.28, 0.40)
    for x, z in ((-0.98, -0.26), (-1.12, 0.02), (-0.90, -0.46), (-1.26, -0.30)):
        puff(p, (x, 0.052, z), 0.06, "land_apple", 2, 0.92)
    p.build(45)


def pumpkins():
    p = model("pumpkins")
    for k, (x, z, r) in enumerate(((0, 0, 0.30), (0.52, 0.16, 0.22), (-0.44, 0.22, 0.24), (0.20, -0.42, 0.17), (-0.30, -0.36, 0.13))):
        n = 9 if r > 0.2 else 7
        for i in range(n):
            a = math.tau * i / n + k
            egg(p, (x + math.cos(a) * r * 0.46, r * 0.70, z + math.sin(a) * r * 0.46), (r * 0.52, r * 0.72, r * 0.52), "land_pumpkin", 7, 5)
        p.tube(curve([(x, r * 1.25, z), (x + 0.01, r * 1.55, z), (x + r * 0.22, r * 1.72, z + 0.02)], 2), r * 0.085, LEAF_DARK, seg=6)
    for a, b in (((0.1, 0.05, 0.36), (0.42, 0.10, 0.56)), ((-0.1, 0.05, 0.34), (-0.24, 0.12, 0.62)), ((0.42, 0.04, -0.28), (0.72, 0.10, -0.40))):
        leaf(p, a, b, 0.30, LEAF, 0.3)
    p.build(50)


def milk_cans():
    """Milchbank mit drei Kannen."""
    p = model("milk_cans")
    for z in (-0.17, 0.17):
        plank(p, (0, 0.44, z), (1.60, 0.06, 0.30), PLANK, int(z * 100))
    for x in (-0.62, 0.62):
        p.box((x, 0.20, 0), (0.12, 0.44, 0.52), DARK, 0.014)
    for k, (x, z, t) in enumerate(((-0.48, 0.02, 0.0), (0.0, -0.03, 0.3), (0.46, 0.04, 0.9))):
        can(p, (x, 0.47, z), t, "land_blue" if k == 1 else GALV)
    p.build(45)


def can(p, c, turn, band):
    with p.placed(Matrix.Translation(Vector(c)) @ Matrix.Rotation(turn, 4, "Y")) as q:
        q.turned([(0.0, 0.0), (0.0, 0.155), (0.025, 0.17), (0.38, 0.17), (0.50, 0.105), (0.56, 0.10), (0.575, 0.125), (0.605, 0.125), (0.62, 0.115), (0.66, 0.05), (0.66, 0.0)],
                 GALV, axis="y", seg=16)
        q.torus((0, 0.10, 0), 0.169, 0.010, band, "y", 16, 4)
        q.torus((0, 0.34, 0), 0.169, 0.010, band, "y", 16, 4)
        for s in (-1, 1):
            q.tube(curve([(s * 0.115, 0.52, 0), (s * 0.20, 0.50, 0), (s * 0.205, 0.40, 0), (s * 0.155, 0.37, 0)], 2), 0.012, GALV_DARK, seg=5)


def farm_trailer():
    """Alter Anhänger mit Rungen; Farbe tint. Deichsel nach -Z, sie liegt auf einem Klotz."""
    p = model("farm_trailer")
    y = 0.78
    for x in (-0.60, 0.60):
        p.box((x, y - 0.11, 0.05), (0.10, 0.14, 3.5), "tint", 0.014)
    for z in (-1.35, -0.45, 0.45, 1.35):
        p.box((0, y - 0.09, z), (1.56, 0.09, 0.09), "tint", 0.012)
    for k in range(8):
        plank(p, (-0.77 + k * 0.22, y, 0.05), (0.205, 0.045, 3.56), (PLANK, LOG, PLANK, DARK)[k % 4], k, tilt=0.004)
    for s in (-1, 1):
        for h, mat in ((0.17, PLANK), (0.41, LOG)):
            plank(p, (s * 0.90, y + h, 0.05), (0.035, 0.20, 3.52), mat, int(h * 10) + s, tilt=0.004)
        for z in (-1.55, -0.5, 0.6, 1.65):
            p.box((s * 0.94, y + 0.20, z), (0.055, 0.72, 0.075), "tint", 0.010)
    for h, mat in ((0.17, LOG), (0.41, PLANK)):
        plank(p, (0, y + h, 1.82), (1.78, 0.20, 0.035), mat, int(h * 20), tilt=0.004)
    p.box((0, 0.42, 0.75), (1.44, 0.10, 0.12), GALV_DARK, 0.02)
    for z in (0.55, 0.95):
        for x in (-0.60, 0.60):
            p.box((x, 0.54, z), (0.08, 0.20, 0.05), GALV_DARK, 0.01)
    wheel(p, (-0.86, 0.41, 0.75), 0.41, 0.25, "land_yellow", -1)
    wheel(p, (0.86, 0.41, 0.75), 0.41, 0.25, "land_yellow", 1)
    for s in (-1, 1):
        pole(p, (s * 0.56, y - 0.12, -1.66), (0, 0.44, -2.95), 0.04, "tint", 8)
    p.torus((0, 0.43, -3.04), 0.075, 0.024, GALV_DARK, "y", 16, 6)
    p.box((0, 0.18, -2.80), (0.34, 0.40, 0.30), LOG, 0.03)
    for s in (-1, 1):                                                          # Rückstrahler
        p.box((s * 0.74, y - 0.11, 1.845), (0.14, 0.09, 0.02), "land_red", 0.006)
    p.build(40)


def vine_row():
    """4 m Weinreihe entlang x: Pfähle, Drähte, zwei Stöcke mit Laub und Trauben."""
    p = model("vine_row")
    rng = random.Random(3)
    pole(p, (-2.0, -0.2, 0), (-2.0, 1.72, 0), 0.042, PLANK, 7)
    pole(p, (0.0, -0.2, 0), (0.0, 1.62, 0), 0.034, PLANK, 6)
    for y in (0.72, 1.08, 1.46):
        pole(p, (-2.0, y, 0), (2.0, y, 0), 0.006, GALV_DARK, 4)
    for x in (-1.0, 1.0):
        limb(p, [(x, -0.05, 0), (x + 0.05, 0.26, 0.03), (x - 0.03, 0.50, -0.02), (x, 0.72, 0)], [0.055, 0.042, 0.040, 0.034], DARK, 6, 2)
        for s in (-1, 1):
            p.tube(curve([(x, 0.70, 0), (x + s * 0.4, 0.76, 0.02), (x + s * 0.96, 0.73, 0)], 3), 0.020, DARK, seg=5)
    for k in range(8):                                                         # Laubwand aus Buckeln, außen Blätter
        x = -1.72 + k * 0.49
        hedge(p, (x, 1.24 + rng.uniform(-0.05, 0.05), rng.uniform(-0.03, 0.03)), (0.46, 0.46 + rng.uniform(-0.04, 0.05), 0.24), (LEAF, LEAF, LEAF_DARK)[k % 3], k + 1)
    for k in range(70):
        s = -1 if k % 2 else 1
        o = Vector((rng.uniform(-2.02, 2.02), rng.uniform(0.84, 1.72), 0))
        o.z = s * (0.26 * math.sqrt(max(0.08, 1.0 - ((o.y - 1.24) / 0.52) ** 2)) - 0.01)
        d = Vector((rng.uniform(-0.10, 0.10), rng.uniform(-0.12, 0.04), s * rng.uniform(0.05, 0.10)))
        leaf(p, o, o + d, 0.18, (LEAF, "home_leaf", LEAF_DARK)[k % 3], 0.2)
    for k in range(9):
        s = -1 if k % 2 else 1
        x, y = -1.7 + k * 0.42 + rng.uniform(-0.08, 0.08), rng.uniform(0.72, 0.90)
        for dx, dy, r in ((0, 0, 0.062), (0.045, 0.025, 0.05), (-0.04, 0.03, 0.05), (0, -0.075, 0.048), (0.005, -0.135, 0.032)):
            puff(p, (x + dx, y + dy, s * 0.19), r, "land_grape", 1, 1.0)
    p.build(60)


def straw_blob():
    """Strohfigur: zwei Rundballen, Zylinder, Schal, Äste als Arme; das Schild beschriftet das Spiel."""
    p = model("straw_blob")
    bale(p, (0, 0.98, 0), 1.0, 1.25, 0, 1, 24)
    bale(p, (0.03, 2.52, 0), 0.68, 0.98, 0, 2, 22, 2.4)
    z = -0.49
    for s in (-1, 1):
        p.cyl((0.03 + s * 0.24, 2.66, z - 0.03), 0.145, 0.07, WHITE, "z", seg=18, r=0.02)
        p.cyl((0.06 + s * 0.23, 2.64, z - 0.07), 0.070, 0.05, BLACK, "z", seg=14, r=0.012)
        p.cyl((0.09 + s * 0.23, 2.67, z - 0.10), 0.020, 0.02, WHITE, "z", seg=8, r=0.0)
        egg(p, (0.03 + s * 0.42, 2.40, z - 0.02), (0.09, 0.055, 0.03), "land_pink", 10, 6)
    p.tube(curve([(-0.17, 2.34, z - 0.03), (0.03, 2.25, z - 0.05), (0.24, 2.35, z - 0.03)], 5), 0.030, BLACK, seg=6)
    p.torus((0.02, 1.95, 0), 0.62, 0.10, "land_red", "y", 24, 8)                # Schal
    p.box((0.40, 1.60, -0.68), (0.26, 0.66, 0.05), "land_red", 0.02, rot=(0.08, 0.1, 0.10))
    for k in range(3):
        p.box((0.40 + 0.01 * k, 1.42 + 0.16 * k, -0.705 - 0.005 * k), (0.265, 0.05, 0.05), WHITE, 0.01, rot=(0.08, 0.1, 0.10))
    with p.placed(at((0.10, 3.13, 0.02), 0, 0, -9)) as q:                       # Zylinder
        q.cyl((0, 0.03, 0), 0.56, 0.06, BLACK, "y", seg=24, r=0.02)
        q.cyl((0, 0.36, 0), 0.34, 0.62, BLACK, "y", r2=0.38, seg=22, r=0.03)
        q.cyl((0, 0.16, 0), 0.352, 0.14, "land_red", "y", r2=0.358, seg=22, r=0.01)
    for s, tip in ((-1, (-1.62, 2.30, -0.42)), (1, (1.55, 1.10, -0.66))):
        limb(p, [(s * 0.70, 1.52, -0.12), (s * 1.18, 1.62, -0.28), tip], [0.055, 0.045, 0.030], DARK, 7, 3)
        t = Vector(tip)
        for a in (-0.5, 0.1, 0.7):
            pole(p, t, t + Vector((s * 0.20 * math.cos(a), 0.20 * math.sin(a) + 0.04, -0.06)), 0.016, DARK, 5)
    for y in (1.40, 1.06, 0.72):
        p.cyl((0, y, -0.655), 0.055, 0.05, BLACK, "z", seg=12, r=0.012)
    p.build(45)


def straw_rack():
    """Hochverfügbares Strohlager: acht Quaderballen als Rack, einer ist ausgefallen."""
    p = model("straw_rack")
    s = (1.30, 0.50, 0.70)
    rng = random.Random(8)
    for i in range(2):
        for k in range(4):
            if (i, k) == (1, 3):
                continue
            c = (-0.67 + i * 1.35 + rng.uniform(-0.03, 0.03), 0.25 + k * 0.505, rng.uniform(-0.03, 0.03))
            block_bale(p, c, s, i * 4 + k, rng.uniform(-2, 2))
            server_face(p, (c[0], c[1], c[2] - s[2] / 2 - 0.03), i * 4 + k)
    block_bale(p, (1.02, 0.25, -1.25), s, 20, 24, 0)
    with p.placed(at((1.02, 0.25, -1.25), 24)) as q:
        server_face(q, (0, 0, -s[2] / 2 - 0.03), 20, True)
    p.tube(curve([(0.02, 1.80, -0.42), (0.5, 1.5, -0.62), (0.62, 0.7, -0.80), (0.50, 0.05, -0.95), (0.42, 0.10, -1.30)], 5), 0.022, "land_blue", seg=6)
    p.tube(curve([(-0.05, 1.30, -0.42), (0.04, 0.95, -0.55), (-0.04, 0.72, -0.42)], 4), 0.020, "land_orange", seg=6)
    p.build(45)


def server_face(p, c, seed, down=False):
    """Serverfront aus Abfallholz und Kronkorken."""
    with p.on("-z", c) as q:
        q.box((0, 0, 0), (1.02, 0.30, 0.03), (PLANK, DARK, PLANK)[seed % 3], 0.01, rot=(0, 0, 0.012 * ((seed % 3) - 1)), seg=1)
        for k in range(6):
            q.box((-0.36 + k * 0.105, 0, 0.018), (0.055, 0.19, 0.012), BLACK, 0.006, seg=1)
        for k in range(3):
            q.cyl((0.38, 0.09 - k * 0.09, 0.022), 0.026, 0.018, "land_red" if down else ("land_green", "land_green", "land_yellow")[(k + seed) % 3], "z", seg=10, r=0.005)


FARM = [cow, cow_leg, cow_head, cow_tail, sheep, sheep_leg, sheep_head, fence_rail, fence_end, gate, tub_trough, wind_pump, wind_pump_head,
        wind_pump_rotor, silo, greenhouse, farm_stand, fruit_crates, pumpkins, milk_cans, farm_trailer, vine_row, straw_blob, straw_rack]
