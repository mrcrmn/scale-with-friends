"""Einrichtung der WG in Nr. 42 (von build_house42.py aufgerufen).

Doris hat das Erdgeschoss möbliert vermietet: ihre Standuhr, ihr Ohrensessel und das Kinderzimmer
ihres Enkels stehen noch da, dazwischen Pizzakartons, Kabel und ein Server in der Badewanne. Die
Grundflächen gehören zu SOLIDS in world/house_plan.gd.
"""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import swf_house as h
import hall_kit as kit
import tech_parts as tech
from hall_kit import at, blobby, pad, soft
from house42_kit import (CEIL, FLOOR, SOFT, Model, bushy, circle, cover, curtain, mug, note, book_row, paw, picture, pillow, pot,
                         rect, smooth, switch_plate, trailing)

PI = math.pi
UP, DOWN = PI / 2, -PI / 2                  # Drehung: Vorderseite nach +X bzw. -X


def furnish():
    hall()
    living()
    kitchen()
    bath()
    guest()
    kids()
    lamps()


def set_down(p, x, z, yaw=0.0, y=0.0):
    """Unterbaugruppe auf den Fußboden (oder y darüber) stellen."""
    return p.placed(at(x, FLOOR + y, z, yaw))


# --- Flur --------------------------------------------------------------------------------------------

def hall():
    p = Model("Hall")
    runner(p)
    h.plate(p, tech.rect(0, 4.36, 0.86, 0.46), FLOOR, FLOOR + 0.009, "wg_card", 0.02, "xz")
    p.quads_xz([(0, 4.36 + s * 0.18, 0.74, 0.02) for s in (-1, 1)] + [(s * 0.36, 4.36, 0.02, 0.34) for s in (-1, 1)], "wg_walnut", FLOOR + 0.0096)
    # Post, die niemand aufhebt
    for x, z, a, m in ((0.24, 4.42, 0.3, "wg_paper"), (0.05, 4.31, -0.5, "wg_white"), (-0.18, 4.45, 0.9, "wg_rug_b")):
        with p.placed(at(x, FLOOR + 0.0105 + x * 0.004, z, a)) as q:
            h.plate(q, tech.rect(0, 0, 0.21, 0.13), 0.0, 0.0015, m, 0.0, "xz")
            q.quads_xz([(0.075, -0.042, 0.03, 0.022)], "wg_red", 0.0021)
    with set_down(p, 0.93, 3.99, DOWN) as q:
        shoe_bench(q)
    with p.placed(at(1.1, FLOOR, 3.99, DOWN)) as q:
        coats(q)
    with set_down(p, 0.92, 4.70) as q:
        umbrellas(q)
    with set_down(p, 1.1, 1.25, DOWN) as q:
        phone_table(q)
    with set_down(p, -1.1, -0.55, UP) as q:
        clock(q)
    with p.placed(at(1.1, 0, 1.25, DOWN)) as q:
        picture(q, 0, 1.62, 0.44, 0.54, "wg_walnut")
    note("Hall", "rules", (1.095, 1.62, 1.25), DOWN, 0.38, 0.47)
    gallery(p)
    # Schilder an Doris' und Timmys Tür
    with p.placed(at(0, 1.17, -2.617)) as q:
        q.plate(rect(0, 0, 0.54, 0.105), "wg_brass", 0.0, 0.008, 0.02)
        q.plate(rect(0, 0, 0.51, 0.082), "wg_paper", 0.0, 0.0095, 0.012)
    note("Hall", "doris", (0, 1.17, -2.6063), 0.0, 0.47, 0.066)
    with p.placed(at(1.1, 1.5, -0.85, DOWN, 0, 0.05)) as q:
        q.plate(rect(0, 0, 0.36, 0.24), "wg_card", 0.0, 0.008, 0.01)
        q.ink(rect(0.13, 0.085, 0.09, 0.025), "wg_rug_b", 14)
        q.ink([(x * 0.1 - 0.13, y * 0.1 + 0.07) for x, y in ((-0.2, -0.3), (0.2, -0.3), (0.2, 0.2), (0, 0.5), (-0.2, 0.2))], "wg_red", 14)
    note("Hall", "timmy", (1.0905, 1.485, -0.85), DOWN, 0.31, 0.13)
    # Futternapf für die Katze neben der Klappe
    p.turned([(0.0, 0.0), (0.0, 0.085), (0.045, 0.07), (0.045, 0.06), (0.012, 0.05), (0.012, 0.0)], "wg_blue", (0.86, FLOOR, -2.44), "y", 16)
    p.cyl((0.86, FLOOR + 0.03, -2.44), 0.054, 0.012, "wg_walnut", "y", seg=14, r=0.004)
    # Zettel am Lichtschalter
    with p.placed(at(0.93, 1.07, 4.8, PI, 0, -0.04)) as q:
        q.plate(rect(0, 0, 0.13, 0.11), "wg_yellow", 0.0, 0.002)
    note("Hall", "lights", (0.93, 1.07, 4.7974), PI, 0.115, 0.085)
    p.build(SOFT)


def runner(p):
    """Läufer mit Rauten und Fransen, in der Mitte abgelaufen."""
    x, z0, z1 = 0.43, -2.05, 3.35
    y = FLOOR + 0.008
    h.plate(p, [(-x, z0), (x, z0), (x, z1), (-x, z1)], FLOOR - 0.002, y, "wg_rug_a", 0.0, "xz", 0.003)
    border = [(s * (x - 0.05), (z0 + z1) / 2, 0.028, z1 - z0 - 0.07) for s in (-1, 1)] + [(0, z, 2 * x - 0.128, 0.028) for z in (z0 + 0.05, z1 - 0.05)]
    p.quads_xz(border, "wg_rug_b", y + 0.0007)
    n = 12
    with p.on("+y", (0, y, 0)) as q:
        for i in range(n):
            c = -(z0 + 0.12 + (z1 - z0 - 0.24) * (i + 0.5) / n)
            for r, m, k in ((0.20, "wg_rug_c", 1), (0.135, "wg_rug_b", 2), (0.07, "wg_rug_a", 3)):
                q.ink([(-r * 1.25, c), (0, c - r), (r * 1.25, c), (0, c + r)], m, k)
        for z, s in ((z0, 1), (z1, -1)):
            q.quads([(-x + 0.02 + (2 * x - 0.04) * i / 26, -z + s * 0.024, 0.008, 0.05) for i in range(27)], "wg_linen", -0.005)


def slipper(p, mat, sole="wg_walnut"):
    pad(p, (0, 0.012, 0), (0.105, 0.024, 0.24), sole, 0.011)
    blobby(p, (0, 0.045, 0.045), (0.112, 0.085, 0.15), mat, 0.85, 12, 6)
    p.cyl((0, 0.056, -0.03), 0.04, 0.012, "wg_linen", "y", seg=12, r=0.004)


def shoe_bench(p):
    w, d = 1.08, 0.34
    for x in (-w / 2 + 0.03, 0.0, w / 2 - 0.03):
        soft(p, (x, 0.2, 0), (0.04, 0.4, d - 0.03), "wg_pine", 0.006)
    for y in (0.06, 0.24):
        soft(p, (0, y, 0), (w - 0.05, 0.024, d - 0.05), "wg_pine", 0.005)
    soft(p, (0, 0.408, 0), (w, 0.032, d), "wg_pine", 0.008)
    pad(p, (0.12, 0.443, 0), (0.76, 0.042, d - 0.05), "wg_quilt_c", 0.018)
    for x, y, a, m in ((-0.41, 0.072, 0.1, "wg_quilt_a"), (-0.28, 0.072, -0.08, "wg_quilt_a"), (-0.13, 0.072, 0.0, "wg_quilt_d"), (0.12, 0.072, 0.1, "wg_rug_b"), (0.25, 0.072, 0.0, "wg_rug_b"),
                       (0.4, 0.252, 0.05, "wg_pink"), (0.27, 0.252, -0.12, "wg_pink"), (-0.40, 0.252, 0.0, "wg_black"), (-0.27, 0.252, 0.06, "wg_black")):
        with p.placed(at(x, y, 0.0, a)) as q:
            slipper(q, m)
    with p.placed(at(-0.22, 0.0, 0.30, 1.9)) as q:                             # einer fehlt im Regal
        slipper(q, "wg_quilt_d")


def coat(p, mat, w, l, hood=True, sleeve=0.5, trim=None):
    """Jacke am Haken; Ursprung = Aufhänger, die Wand liegt bei z = -0.09."""
    n = 18
    rings = []
    for y, rx, rz, wave in ((0.0, 0.03, 0.02, 0), (-0.035, 0.07, 0.04, 0), (-0.09, w * 0.34, 0.055, 0), (-0.17, w * 0.46, 0.068, 0.004), (-l * 0.55, w * 0.45, 0.062, 0.010), (-l, w * 0.52, 0.075, 0.018)):
        rings.append([((rx + wave * math.cos(4 * a)) * math.cos(a), y, (rz + wave * math.sin(5 * a)) * math.sin(a)) for a in (math.tau * k / n for k in range(n))])
    p.loft(rings, mat)
    for s in (-1, 1):
        kit_pts = smooth([(s * w * 0.32, -0.12, 0.0), (s * w * 0.5, -0.22, 0.01), (s * w * 0.55, -0.12 - sleeve * 0.6, 0.03), (s * w * 0.5, -0.12 - sleeve, 0.045)], 3)
        p.tube(kit_pts, 0.046, mat, 10)
    if hood:
        blobby(p, (0, -0.10, 0.055), (0.2, 0.17, 0.08), mat, 0.9, 12, 6)
    if trim:
        p.tube([(0.0, -0.17, 0.072), (0.0, -l * 0.55, 0.068), (0.0, -l + 0.01, 0.082)], 0.006, trim, 6)


def coats(p):
    y = 1.68
    soft(p, (0, y, 0.014), (1.12, 0.11, 0.028), "wg_pine", 0.008)
    for i in range(5):
        x = -0.44 + i * 0.22
        p.tube([(x, y - 0.012, 0.02), (x, y - 0.018, 0.07), (x, y + 0.012, 0.092)], 0.009, "wg_brass", 8)
        p.merge(lib.ball(0.014), "wg_brass", Matrix.Translation((x, y + 0.016, 0.093)))
    with p.placed(at(-0.44, y - 0.005, 0.105)) as q:
        coat(q, "wg_yellow", 0.36, 0.72, True, 0.5, "wg_brass")
    with p.placed(at(0.0, y - 0.005, 0.10)) as q:
        coat(q, "wg_rug_c", 0.34, 0.58, True, 0.46, "wg_paper")
    with p.placed(at(0.44, y - 0.005, 0.095)) as q:                            # Warnweste
        coat(q, "wg_orange", 0.31, 0.5, False, 0.06)
        for yy in (-0.27, -0.38):
            q.loft([[((0.147 + 0.004) * math.cos(a), yy + d, (0.066 + 0.006) * math.sin(a)) for a in (math.tau * k / 18 for k in range(18))] for d in (0.016, -0.016)], "wg_white")
    # Schal und Stoffbeutel
    for dx, l in ((-0.022, 0.55), (0.022, 0.42)):
        p.tube(smooth([(-0.22 + dx, y + 0.02, 0.075), (-0.22 + dx * 1.4, y - 0.05, 0.10), (-0.22 + dx * 1.7, y - l * 0.6, 0.085), (-0.22 + dx * 1.5, y - l, 0.09)], 4), 0.034, "wg_quilt_a", 8, 0.45)
    p.tube([(0.22 - 0.07, y - 0.36, 0.06), (0.22 - 0.02, y - 0.04, 0.085), (0.22, y - 0.01, 0.088), (0.22 + 0.02, y - 0.04, 0.085), (0.22 + 0.07, y - 0.36, 0.06)], 0.007, "wg_linen", 6)
    pad(p, (0.22, y - 0.52, 0.06), (0.27, 0.34, 0.075), "wg_linen", 0.03)
    with p.placed(at(0.22, y - 0.52, 0.0975)) as q:
        for k in (-1, 0, 1):
            q.ink(rect(0, k * 0.055, 0.13, 0.034), "wg_petrol", 1, 0.008)
            q.ink(circle(0.045, k * 0.055, 0.008, 8), "wg_paper", 2)


def umbrellas(p):
    p.turned([(0.0, 0.0), (0.0, 0.08), (0.02, 0.09), (0.5, 0.098), (0.52, 0.104), (0.52, 0.092), (0.1, 0.082), (0.1, 0.0)], "wg_petrol", (0, 0, 0), "y", 20)
    for x, z, lean, m in ((-0.03, 0.02, 0.07, "wg_red"), (0.035, -0.02, -0.09, "wg_quilt_c")):
        with p.placed(at(x, 0.1, z, 0.6, 0, lean)) as q:
            q.turned([(0.0, 0.006), (0.12, 0.012), (0.5, 0.036), (0.56, 0.02), (0.57, 0.007)], m, (0, 0, 0), "y", 8)
            q.tube(smooth([(0, 0.55, 0), (0, 0.68, 0), (0.012, 0.735, 0), (0.05, 0.75, 0), (0.075, 0.72, 0)], 4), 0.011, "wg_walnut", 8)


def phone_table(p):
    """Halbrunder Tisch mit Wählscheibentelefon, Schlüsselschale und Notizblock."""
    half = [(0.35 * math.cos(math.pi * k / 16), 0.275 * math.sin(math.pi * k / 16)) for k in range(17)]
    h.plate(p, [(x, z) for x, z in half], 0.792, 0.82, "wg_walnut", 0.0, "xz", 0.006)
    h.plate(p, [(x * 0.9, z * 0.88) for x, z in half], 0.70, 0.792, "wg_walnut", 0.0, "xz")
    for x, z in ((-0.28, 0.025), (0.28, 0.025), (0.0, 0.2)):
        p.turned([(0.0, 0.012), (0.03, 0.016), (0.62, 0.021), (0.71, 0.024)], "wg_walnut", (x, 0, z), "y", 10)
    p.merge(lib.ball(0.013), "wg_brass", Matrix.Translation((0, 0.745, 0.246)))
    with p.placed(at(-0.12, 0.82, 0.12, 0.15)) as q:
        q.loft([[(sx * x, y, sz * z) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for y, x, z in ((0, 0.09, 0.09), (0.02, 0.088, 0.088), (0.075, 0.055, 0.045))], "wg_red")
        with q.placed(at(0, 0.047, 0.064, 0, -0.66)) as r:
            r.cyl((0, 0, 0.006), 0.045, 0.012, "wg_paper", "z", seg=20, r=0.003)
            r.plate(circle(0, 0, 0.04, 20), "wg_red", 0.011, 0.0145)
            for k in range(10):
                a = 0.5 + k * 0.52
                r.ink(circle(0.028 * math.cos(a), 0.028 * math.sin(a), 0.0052, 8), "wg_paper", 26)
            r.ink(circle(0, 0, 0.012, 12), "wg_paper", 26)
        q.tube(smooth([(-0.10, 0.082, 0.0), (-0.085, 0.103, 0.0), (0.0, 0.112, 0.0), (0.085, 0.103, 0.0), (0.10, 0.082, 0.0)], 4), 0.015, "wg_red", 10)
        for s in (-1, 1):
            q.cyl((s * 0.098, 0.082, 0), 0.027, 0.028, "wg_red", "y", seg=14, r=0.006)
        q.tube(smooth([(-0.09, 0.02, -0.02), (-0.15, 0.006, 0.03), (-0.12, 0.006, 0.10), (-0.05, 0.006, 0.12)], 4), 0.005, "wg_red", 6)
    p.turned([(0.0, 0.0), (0.0, 0.03), (0.035, 0.07), (0.035, 0.063), (0.01, 0.03), (0.01, 0.0)], "wg_petrol", (0.17, 0.82, 0.11), "y", 16)
    p.torus((0.165, 0.845, 0.115), 0.02, 0.0025, "wg_brass", "y", 14, 6)
    soft(p, (0.05, 0.826, 0.2), (0.085, 0.012, 0.055), "wg_paper", 0.002, (0, 0.3, 0))
    p.rod((0.0, 0.838, 0.205), (0.1, 0.838, 0.19), 0.004, "wg_blue", 6, 0.0)


def clock(p):
    """Doris' Standuhr: Sockel, Kasten mit Pendel, Haube; geht vor."""
    w = "wg_walnut"
    soft(p, (0, 0.16, 0.15), (0.46, 0.32, 0.3), w, 0.012)
    soft(p, (0, 0.335, 0.15), (0.42, 0.03, 0.28), w, 0.01)
    for x in (-0.155, 0.155):
        soft(p, (x, 0.88, 0.135), (0.05, 1.08, 0.23), w, 0.008)
    h.quad(p, -0.14, 0.14, 0.35, 1.42, 0.04, "wg_gap")
    soft(p, (0, 0.38, 0.22), (0.27, 0.07, 0.05), w, 0.006)
    soft(p, (0, 1.38, 0.22), (0.27, 0.09, 0.05), w, 0.006)
    p.rod((0.02, 1.34, 0.13), (-0.03, 0.62, 0.13), 0.005, "wg_brass", 6, 0.0)
    p.cyl((-0.034, 0.59, 0.13), 0.062, 0.016, "wg_brass", "z", seg=22, r=0.006)
    for x, y in ((-0.07, 0.95), (0.075, 0.78)):
        p.cyl((x, y, 0.11), 0.02, 0.16, "wg_brass", "y", seg=12, r=0.004)
        p.rod((x, y + 0.08, 0.11), (x, 1.36, 0.11), 0.002, "wg_brass", 5, 0.0)
    soft(p, (0, 1.70, 0.15), (0.43, 0.52, 0.29), w, 0.014)
    h.plate(p, [(-0.24, 1.955), (0.24, 1.955), (0.235, 1.985), (0.1, 2.03), (0.0, 2.095), (-0.1, 2.03), (-0.235, 1.985)], 0.0, 0.31, w, bevel=0.008)
    with p.placed(at(0, 1.70, 0.296)) as q:
        q.torus((0, 0, 0), 0.168, 0.011, "wg_brass", "z", 30, 8)
        q.cyl((0, 0, -0.002), 0.165, 0.008, "wg_paper", "z", seg=30, r=0.0)
        for k in range(12):
            a = math.tau * k / 12
            with q.placed(Matrix.Translation((0, 0, 0.0022)) @ Matrix.Rotation(a, 4, "Z")) as r:
                r.ink(rect(0, 0.135, 0.012 if k % 3 == 0 else 0.006, 0.036), "wg_black", 1)
        for a, l, t in ((-1.9, 0.085, 0.013), (-0.55, 0.125, 0.009)):
            with q.placed(Matrix.Translation((0, 0, 0.004)) @ Matrix.Rotation(a, 4, "Z")) as r:
                r.plate([(-t / 2, -0.02), (t / 2, -0.02), (t * 0.3, l), (-t * 0.3, l)], "wg_black", 0.0, 0.002)
        q.cyl((0, 0, 0.006), 0.01, 0.008, "wg_brass", "z", seg=10, r=0.0)


def gallery(p):
    """Familienfotos an der Flurwand: Doris mit Fernglas, der Enkel, die Katze, das Tal."""
    def portrait(skin, dress, hair, extra=None):
        def draw(q):
            q.ink(circle(0, -0.105, 0.075, 16), dress, 2)
            q.ink(circle(0, 0.02, 0.052, 18), skin, 3)
            q.ink([(0.058 * math.cos(a), 0.03 + 0.048 * math.sin(a)) for a in (math.pi * k / 10 for k in range(11))], hair, 4)
            for s in (-1, 1):
                q.ink(circle(s * 0.019, 0.012, 0.006, 8), "wg_black", 5)
            if extra:
                extra(q)
        return draw

    def glasses(q):
        for s in (-1, 1):
            q.ink(circle(s * 0.024, 0.008, 0.023, 14), "wg_black", 6)
            q.ink(circle(s * 0.024, 0.008, 0.016, 12), "wg_petrol2", 7)

    def cat(q):
        q.ink(circle(0, -0.06, 0.06, 16), "wg_orange", 2)
        q.ink(circle(0, 0.02, 0.045, 16), "wg_orange", 3)
        for s in (-1, 1):
            q.ink([(s * 0.012, 0.055), (s * 0.044, 0.04), (s * 0.04, 0.09)], "wg_orange", 4)
            q.ink(circle(s * 0.017, 0.025, 0.006, 8), "wg_black", 5)

    def rocket(q):
        q.ink([(-0.09, -0.12), (0.12, -0.12), (0.12, -0.08), (-0.09, -0.09)], "wg_green", 2)
        q.ink([(-0.03, -0.08), (0.03, -0.08), (0.035, 0.02), (0.0, 0.09), (-0.035, 0.02)], "wg_red", 3)
        q.ink(circle(0, 0.01, 0.014, 10), "wg_sky", 4)

    def valley(q):
        q.ink(rect(0, 0.04, 0.42, 0.17), "wg_sky", 2)
        q.ink([(-0.21, -0.02), (-0.09, 0.075), (0.0, 0.0), (0.09, 0.055), (0.21, -0.02)], "wg_petrol", 3)
        q.ink(rect(0, -0.07, 0.42, 0.115), "wg_quilt_d", 4)
        q.ink([(-0.02, -0.128), (0.05, -0.128), (0.012, -0.04), (0.0, -0.0126), (-0.004, -0.04)], "wg_rug_b", 5)
        q.ink(circle(0.13, 0.085, 0.017, 12), "wg_yellow", 4)
    with p.placed(at(-1.1, 0, 0.47, UP)) as q:                                 # local x = -z
        picture(q, 0.0, 1.86, 0.42, 0.26, "wg_brass", valley)
        picture(q, -0.44, 1.70, 0.24, 0.32, "wg_walnut", portrait("wg_skin", "wg_quilt_c", "wg_linen", glasses), "wg_quilt_d", 0.02)
        picture(q, 0.40, 1.72, 0.22, 0.28, "wg_walnut", portrait("wg_skin", "wg_red", "wg_walnut"), "wg_sky")
        picture(q, -0.13, 1.45, 0.2, 0.24, "wg_brass", cat, "wg_petrol")
        picture(q, 0.17, 1.44, 0.22, 0.26, "wg_pine", rocket, "wg_paper", -0.04)


# --- Wohnzimmer ----------------------------------------------------------------------------------------

def living():
    p = Model("Living")
    carpet(p, -2.72, 2.72, 2.5, 2.15)
    with set_down(p, -2.70, 4.33, PI) as q:
        sofa(q)
    with set_down(p, -4.02, 4.45) as q:
        p_lamp(q)
    with set_down(p, -1.42, 4.59, PI) as q:
        record_crate(q)
    with set_down(p, -2.725, 2.80, 0.04) as q:
        coffee_table(q)
    with set_down(p, -1.72, -0.02) as q:
        stove(q)
    with set_down(p, -2.23, -0.09) as q:
        log_basket(q)
    with set_down(p, -3.225, -0.09) as q:
        television(q)
    with set_down(p, -3.80, 0.92, 1.3) as q:
        wingback(q)
    with set_down(p, -4.3, 2.6, UP) as q:
        low_shelf(q)
    with set_down(p, -1.22, 0.75, DOWN) as q:
        bookcase(q)
    with p.placed(at(-2.6, 0, 4.8, PI)) as q:
        curtain(q, -0.65, 0.65, 2.42, 1.62, 0.085, "wg_quilt_d", 0.30, "wg_brass", 6)
    with p.placed(at(-4.3, 0, 2.6, UP)) as q:
        curtain(q, -0.6, 0.6, 2.42, 1.62, 0.085, "wg_quilt_d", 0.28, "wg_brass", 6)
    with p.placed(at(-3.28, 0, -0.3)) as q:
        picture(q, 0, 1.78, 0.96, 0.54, "wg_brass", moonshot, "wg_sky", 0.0, 0.03, 0.045)
    with p.placed(at(-1.22, 0, 4.26, DOWN)) as q:                              # Plakat, mit Klebeband
        q.plate(rect(0, 1.62, 0.46, 0.62), "wg_rug_c", 0.0, 0.002)
        q.ink(circle(0.0, 1.76, 0.115, 22), "wg_yellow", 5)
        q.ink(circle(0.045, 1.79, 0.1, 22), "wg_rug_c", 6)
        for x, y in ((-0.22, 1.92), (0.22, 1.92), (-0.22, 1.32), (0.22, 1.32)):
            q.ink(rect(x, y, 0.07, 0.03), "wg_rug_b", 7)
    note("Living", "poster", (-1.2235, 1.47, 4.26), DOWN, 0.4, 0.24)
    # kleine Bilder über dem Ohrensessel
    with p.placed(at(-4.3, 0, 0.9, UP)) as q:
        picture(q, 0.16, 1.72, 0.2, 0.26, "wg_brass", lambda r: r.ink(circle(0, 0.01, 0.06, 18), "wg_rose", 2), "wg_paper")
        picture(q, -0.18, 1.80, 0.26, 0.2, "wg_walnut", lambda r: r.ink([(-0.1, -0.05), (0.0, 0.05), (0.1, -0.05)], "wg_petrol", 2), "wg_rug_b", 0.03)
    # Netzwerkkabel quer durch den Raum, zum Router im Bücherregal
    p.tube(smooth([(-1.50, FLOOR + 0.006, 0.44), (-1.72, FLOOR + 0.006, 0.62), (-2.15, FLOOR + 0.006, 1.0), (-2.4, FLOOR + 0.006, 1.5), (-2.62, FLOOR + 0.017, 1.9), (-2.7, FLOOR + 0.018, 2.35), (-2.66, FLOOR + 0.018, 2.62)], 5), 0.005, "wg_blue", 6)
    p.build(SOFT)


def carpet(p, x, z, w, d):
    """Orientteppich: Rand in drei Farben, Medaillon, Eckmuster, Fransen."""
    y = FLOOR + 0.010
    h.plate(p, tech.rect(x, z, w, d), FLOOR - 0.002, y, "wg_rug_c", 0.0, "xz", 0.004)
    with p.on("+y", (x, y, z)) as q:
        for i, (inset, m) in enumerate(((0.07, "wg_rug_b"), (0.10, "wg_rug_a"), (0.26, "wg_rug_b"), (0.28, "wg_rug_c"))):
            q.ink(rect(0, 0, w - inset * 2, d - inset * 2), m, i + 1)
        for r, m, k in ((0.56, "wg_rug_b", 5), (0.52, "wg_rug_a", 6), (0.34, "wg_rug_c", 7), (0.31, "wg_rug_b", 8), (0.17, "wg_rug_a", 9)):
            q.ink([(r * (1.0 + 0.13 * math.cos(8 * a)) * math.cos(a), r * 0.82 * (1.0 + 0.13 * math.cos(8 * a)) * math.sin(a)) for a in (math.tau * k2 / 48 for k2 in range(48))], m, k)
        for i in range(13):                                                    # Rautenband im Rand
            for s in (-1, 1):
                cx = -w / 2 + 0.22 + (w - 0.44) * i / 12
                q.ink([(cx - 0.05, s * (d / 2 - 0.18)), (cx, s * (d / 2 - 0.18) - 0.035), (cx + 0.05, s * (d / 2 - 0.18)), (cx, s * (d / 2 - 0.18) + 0.035)], "wg_rug_c", 5)
        for i in range(1, 10):
            for s in (-1, 1):
                cy = -d / 2 + 0.18 + (d - 0.36) * i / 10
                q.ink([(s * (w / 2 - 0.18) - 0.035, cy), (s * (w / 2 - 0.18), cy - 0.05), (s * (w / 2 - 0.18) + 0.035, cy), (s * (w / 2 - 0.18), cy + 0.05)], "wg_rug_c", 5)
        for s in (-1, 1):
            q.quads([(s * (w / 2 + 0.026), -d / 2 + 0.02 + (d - 0.04) * i / 48, 0.055, 0.009) for i in range(49)], "wg_linen", -0.006)


def sofa(p):
    """Altes Cordsofa, durchgesessen; Vorderseite +z, 2,1 × 0,86 m."""
    m, d = "wg_sofa", "wg_sofa_dark"
    soft(p, (0, 0.19, -0.02), (2.0, 0.2, 0.76), d, 0.03)
    for x in (-0.9, 0.9):
        for z in (-0.32, 0.3):
            p.cyl((x, 0.045, z), 0.022, 0.09, "wg_walnut", "y", 0.028, 10, 0.0)
    pad(p, (0, 0.52, -0.335), (1.9, 0.6, 0.17), d, 0.07)
    for s in (-1, 1):
        pad(p, (s * 0.945, 0.36, 0.0), (0.2, 0.46, 0.84), d, 0.08)
        blobby(p, (s * 0.945, 0.585, 0.0), (0.23, 0.15, 0.86), m, 0.55, 14, 8)

        def dent(v, s=s):
            return Vector((v.x, v.y - 0.030 * math.exp(-((v.x) ** 2 * 7 + (v.z - 0.02) ** 2 * 9)) * (1 if v.y > 0 else 0), v.z))
        blobby(p, (s * 0.425, 0.375, 0.095), (0.84, 0.20, 0.68), m, 0.42, 20, 10, dent)
        blobby(p, (s * 0.425, 0.635, -0.185), (0.82, 0.42, 0.2), m, 0.5, 20, 10, None, (-0.16, 0, 0.012 * s))
    pillow(p, (-0.66, 0.60, -0.02), (0.40, 0.14, 0.40), "wg_quilt_b", (1.15, 0.35, 0.0))
    pillow(p, (0.62, 0.59, -0.03), (0.38, 0.13, 0.38), "wg_rug_c", (1.2, -0.3, 0.1))
    # Häkeldecke über der Lehne
    stripes = ["wg_quilt_a", "wg_linen", "wg_quilt_b", "wg_quilt_d", "wg_linen", "wg_quilt_c"]
    for i in range(6):
        x = 0.1 + i * 0.1
        p.tube(smooth([(x, 0.42, -0.432), (x, 0.7, -0.436), (x, 0.832, -0.40), (x, 0.865, -0.335), (x, 0.85, -0.25), (x, 0.72, -0.075 - 0.006 * (i % 2)), (x + 0.004, 0.57, -0.028)], 4), 0.05, stripes[i], 8, 0.22)


def p_lamp(p):
    """Stehlampe: Fuß und Stange (den Schirm bringt LampLiving)."""
    p.turned([(0.0, 0.0), (0.0, 0.15), (0.02, 0.15), (0.035, 0.05), (0.05, 0.018)], "wg_brass", (0, 0, 0), "y", 24)
    p.rod((0, 0.04, 0), (0, 1.42, 0), 0.012, "wg_brass", 10, 0.0)
    p.tube([(0.03, 1.36, 0.0), (0.05, 1.34, 0.02), (0.05, 1.2, 0.02)], 0.002, "wg_brass", 5)
    p.merge(lib.ball(0.008), "wg_brass", Matrix.Translation((0.05, 1.195, 0.02)))


def record_crate(p):
    slats = "wg_pine"
    for s in (-1, 1):
        for y in (0.07, 0.19, 0.31):
            soft(p, (0, y, s * 0.18), (0.36, 0.09, 0.014), slats, 0.003)
            soft(p, (s * 0.172, y, 0), (0.014, 0.09, 0.346), slats, 0.003)
        for t in (-1, 1):
            soft(p, (s * 0.155, 0.185, t * 0.163), (0.02, 0.36, 0.02), slats, 0.003)
    soft(p, (0, 0.02, 0), (0.33, 0.014, 0.34), slats, 0.002)
    rng = random.Random(8)
    mats = ["wg_red", "wg_petrol", "wg_yellow", "wg_black", "wg_paper", "wg_pink", "wg_blue", "wg_orange"]
    z = -0.15
    while z < 0.14:
        with p.placed(at(rng.uniform(-0.006, 0.006), 0.19 + rng.uniform(-0.004, 0.012), z, 0, 0.09)) as q:
            m = rng.choice(mats)
            q.box((0, 0, 0), (0.30, 0.30, 0.007), m, 0.001, (0, 0, 0), 1)
            if z > 0.115:
                q.ink(circle(0, 0, 0.09, 20), "wg_paper" if m != "wg_paper" else "wg_red", 7)
        z += rng.uniform(0.012, 0.022)


def coffee_table(p):
    top = lib.rounded(rect(0, 0, 0.95, 0.6), 0.12, 5)
    h.plate(p, top, 0.405, 0.44, "wg_oak", 0.0, "xz", 0.008)
    h.plate(p, lib.rounded(rect(0, 0, 0.72, 0.38), 0.1, 4), 0.16, 0.18, "wg_oak", 0.0, "xz", 0.004)
    for x in (-0.36, 0.36):
        for z in (-0.19, 0.19):
            p.rod((x, 0.41, z), (x * 1.14, 0.0, z * 1.2), 0.019, "wg_walnut", 10, 0.004)
    # Laptop, Ramen, Becher, Controller, Wasserringe
    with p.placed(at(-0.06, 0.44, 0.02, 0.35)) as q:
        soft(q, (0, 0.009, 0), (0.32, 0.016, 0.22), "wg_steel", 0.005)
        q.quads_xz([(-0.12 + 0.03 * i, -0.055 + 0.028 * j, 0.024, 0.022) for i in range(9) for j in range(4)], "wg_black", 0.0176)
        q.quads_xz([(0, 0.075, 0.09, 0.05)], "wg_iron", 0.0176)
        with q.placed(at(0, 0.017, -0.108, 0, -0.32)) as r:
            soft(r, (0, 0.105, -0.004), (0.32, 0.21, 0.008), "wg_steel", 0.003)
            r.ink(rect(0, 0.107, 0.30, 0.185), "wg_screen", 2)
            for i, (w, m) in enumerate(((0.12, "wg_led"), (0.19, "wg_sky"), (0.08, "wg_star"), (0.15, "wg_sky"), (0.05, "wg_led"))):
                r.ink(rect(-0.13 + w / 2, 0.175 - i * 0.026, w, 0.009), m, 3)
    mug(p, (0.30, 0.44, 0.12), "wg_petrol", 0.8)
    mug(p, (-0.36, 0.44, -0.14), "wg_yellow", 2.6)
    for x, z in ((0.29, -0.15), (0.2, -0.2)):                                  # Nudelbecher
        p.turned([(0.0, 0.0), (0.0, 0.034), (0.095, 0.048), (0.095, 0.044), (0.07, 0.04)], "wg_paper", (x, 0.44, z), "y", 16)
        kit.round_y(p, [(0.03, 0.0385), (0.066, 0.0438)], "wg_red", (x, 0.44, z), 16)
        p.cyl((x, 0.44 + 0.07, z), 0.038, 0.01, "wg_rug_b", "y", seg=12, r=0.0)
    for dx in (-0.006, 0.01):
        p.rod((0.29 + dx, 0.51, -0.15), (0.34 + dx, 0.62, -0.11), 0.003, "wg_pine", 6, 0.0)
    with p.placed(at(-0.27, 0.455, 0.15, -0.6)) as q:
        blobby(q, (0, 0.006, 0), (0.12, 0.035, 0.07), "wg_iron", 0.7, 14, 6)
        for s in (-1, 1):
            blobby(q, (s * 0.055, 0.0, 0.03), (0.045, 0.034, 0.085), "wg_iron", 0.9, 10, 6)
            q.cyl((s * 0.03, 0.028, 0.012), 0.011, 0.014, "wg_black", "y", seg=10, r=0.003)


def stove(p):
    """Gusseiserner Ofen mit Rohr durch die Decke; glüht auch im Sommer."""
    m = "wg_iron"
    h.plate(p, tech.rect(0, 0.10, 0.80, 0.78), -0.001, 0.007, "wg_grout", 0.0, "xz")
    p.quads_xz([(-0.3 + 0.2 * i, -0.18 + 0.19 * j, 0.19, 0.18) for i in range(4) for j in range(4)], "wg_quilt_c", 0.008)
    soft(p, (0, 0.50, -0.02), (0.50, 0.58, 0.42), m, 0.03)
    soft(p, (0, 0.80, -0.02), (0.56, 0.035, 0.48), m, 0.012)
    soft(p, (0, 0.20, -0.01), (0.54, 0.035, 0.46), m, 0.012)
    for x in (-0.21, 0.21):
        for z in (-0.18, 0.16):
            p.tube([(x, 0.2, z), (x * 1.12, 0.12, z * 1.12), (x * 1.06, 0.0, z * 1.1)], 0.02, m, 8)
    with p.placed(at(0, 0.52, 0.19)) as q:
        h.frame(q, -0.15, 0.15, -0.15, 0.13, [(0.0, 0.0), (0.0, 0.016), (0.035, 0.016), (0.045, 0.0)], m)
        h.quad(q, -0.15, 0.15, -0.15, 0.13, 0.002, "wg_ember")
        for x in (-0.075, 0.0, 0.075):
            soft(q, (x, -0.01, 0.009), (0.012, 0.28, 0.01), m, 0.002)
        q.tube([(0.19, 0.03, 0.012), (0.19, 0.03, 0.045), (0.19, -0.05, 0.045)], 0.007, "wg_brass", 6)
    for r, y in ((0.062, 0.815), (0.085, 0.83)):
        p.cyl((0, y, -0.06), r, 0.03, m, "y", seg=18, r=0.004)
    p.cyl((0, (0.82 + CEIL - FLOOR) / 2, -0.06), 0.058, CEIL - FLOOR - 0.80, m, "y", seg=18, r=0.0)
    p.cyl((0, 1.55, -0.06), 0.065, 0.04, m, "y", seg=18, r=0.005)
    p.cyl((0, CEIL - FLOOR - 0.012, -0.06), 0.11, 0.022, "wg_brass", "y", seg=22, r=0.006)
    # Teekessel obendrauf
    with p.placed(at(0.13, 0.818, 0.08, 0.5)) as q:
        q.turned([(0.0, 0.0), (0.0, 0.07), (0.03, 0.085), (0.085, 0.06), (0.1, 0.03), (0.105, 0.0)], "wg_quilt_b", (0, 0, 0), "y", 18)
        q.merge(lib.ball(0.012), "wg_black", Matrix.Translation((0, 0.115, 0)))
        q.tube([(0.07, 0.04, 0), (0.11, 0.06, 0), (0.125, 0.095, 0)], 0.011, "wg_quilt_b", 8)
        q.tube(smooth([(-0.055, 0.075, 0), (-0.05, 0.15, 0), (0.0, 0.17, 0), (0.05, 0.15, 0), (0.055, 0.075, 0)], 4), 0.006, "wg_black", 6)


def log_basket(p):
    p.turned([(0.0, 0.0), (0.0, 0.135), (0.1, 0.155), (0.25, 0.165), (0.26, 0.172), (0.265, 0.155), (0.1, 0.14), (0.05, 0.0)], "wg_card", (0, 0, 0), "y", 20)
    for k, y in enumerate((0.05, 0.11, 0.17, 0.23)):
        p.torus((0, y, 0), 0.146 + 0.006 * k, 0.008, "wg_oak", "y", 20, 6)
    for x, z, a, r, t in ((-0.06, 0.02, 0.12, 0.05, 0.37), (0.06, -0.04, -0.1, 0.045, 0.34), (0.03, 0.07, 0.05, 0.042, 0.31), (-0.03, -0.08, -0.06, 0.04, 0.39)):
        with p.placed(at(x, 0.05, z, 0, a, -a)) as q:
            q.cyl((0, t / 2, 0), r, t, "wg_walnut", "y", seg=10, r=0.0)
            q.cyl((0, t + 0.001, 0), r * 0.86, 0.004, "wg_pine", "y", seg=10, r=0.0)


def television(p):
    """Röhrenfernseher auf Doris' Aussteuertruhe, Konsole davor."""
    w = 1.45
    soft(p, (0, 0.20, 0), (w, 0.36, 0.40), "wg_oak", 0.015)
    soft(p, (0, 0.395, 0), (w + 0.01, 0.035, 0.42), "wg_oak", 0.01)
    for x in (-0.48, 0.0, 0.48):
        with p.placed(at(x, 0.20, 0.2)) as q:
            h.frame(q, -0.19, 0.19, -0.12, 0.12, [(0.0, 0.0), (0.0, 0.008), (0.018, 0.008), (0.024, 0.0)], "wg_walnut")
    for x in (-0.24, 0.24):
        soft(p, (x, 0.32, 0.203), (0.05, 0.07, 0.012), "wg_brass", 0.004)
    with p.placed(at(-0.10, 0.4125, -0.015, -0.06)) as q:
        soft(q, (0, 0.27, -0.02), (0.72, 0.52, 0.30), "wg_walnut", 0.03)
        soft(q, (0, 0.27, -0.03), (0.60, 0.42, 0.34), "wg_iron", 0.05)
        soft(q, (-0.06, 0.27, 0.135), (0.55, 0.45, 0.02), "wg_black", 0.02)
        glass = [((x + 0.0) * 0.24 * (1 - 0.06 * y * y), y * 0.185 * (1 - 0.06 * x * x)) for x, y in [(-1, -1), (-0.5, -1.06), (0, -1.08), (0.5, -1.06), (1, -1), (1.05, -0.5), (1.07, 0), (1.05, 0.5), (1, 1), (0.5, 1.06), (0, 1.08), (-0.5, 1.06), (-1, 1), (-1.05, 0.5), (-1.07, 0), (-1.05, -0.5)]]
        q.plate([(x - 0.06, y + 0.27) for x, y in glass], "wg_screen", 0.14, 0.152)
        with q.placed(at(-0.06, 0.27, 0.152)) as r:                            # Kurve nach rechts oben, dann runter
            line = [(-0.19, -0.10), (-0.11, -0.04), (-0.05, -0.06), (0.04, 0.09), (0.09, 0.06), (0.12, -0.11)]
            for a, b in zip(line, line[1:]):
                d = Vector((b[0] - a[0], b[1] - a[1])).normalized() * 0.004
                r.ink([(a[0] + d.y, a[1] - d.x), (b[0] + d.y, b[1] - d.x), (b[0] - d.y, b[1] + d.x), (a[0] - d.y, a[1] + d.x)], "wg_led" if b[1] > a[1] else "wg_ember", 1)
        for i, y in enumerate((0.42, 0.34)):
            q.cyl((0.285, y, 0.145), 0.026, 0.03, "wg_brass", "z", seg=14, r=0.004)
        q.quads([(0.285, 0.12 + 0.02 * i, 0.08, 0.008) for i in range(7)], "wg_black", 0.1312)
        for s in (-1, 1):
            q.rod((0.02 * s, 0.53, -0.05), (0.02 * s + 0.2 * s, 0.86, -0.09), 0.003, "wg_steel", 6, 0.0)
            q.merge(lib.ball(0.007), "wg_steel", Matrix.Translation((0.22 * s, 0.86, -0.09)))
        blobby(q, (0, 0.535, -0.05), (0.09, 0.05, 0.07), "wg_black", 0.8, 12, 6)
    with p.placed(at(0.50, 0.4125, 0.03, 0.12)) as q:                          # Konsole mit Kabeln
        soft(q, (0, 0.03, 0), (0.24, 0.055, 0.17), "wg_steel", 0.008)
        q.quads([(-0.05, 0.03, 0.09, 0.02), (0.06, 0.03, 0.03, 0.02)], "wg_black", 0.0856)
        q.quads([(0.095, 0.03, 0.008, 0.008)], "wg_ember", 0.0858)
    p.tube(smooth([(0.44, 0.44, 0.115), (0.42, 0.425, 0.20), (0.40, 0.2, 0.235), (0.44, 0.012, 0.34), (0.3, 0.008, 0.55), (0.1, 0.008, 0.62)], 5), 0.004, "wg_black", 6)
    with p.placed(at(0.06, 0.012, 0.64, 0.4)) as q:
        blobby(q, (0, 0.012, 0), (0.12, 0.035, 0.07), "wg_red", 0.7, 12, 6)
        for s in (-1, 1):
            blobby(q, (s * 0.055, 0.008, 0.03), (0.045, 0.034, 0.085), "wg_red", 0.9, 10, 6)


def wingback(p):
    """Doris' Ohrensessel mit Spitzendeckchen; hier sitzt nur sie. Oder die Katze."""
    m = "wg_chair"
    for x in (-0.28, 0.28):
        p.turned([(0.0, 0.014), (0.04, 0.026), (0.13, 0.02)], "wg_walnut", (x, 0, 0.27), "y", 10)
        p.rod((x, 0.14, -0.26), (x, 0.0, -0.31), 0.018, "wg_walnut", 8, 0.0)
    pad(p, (0, 0.21, 0.0), (0.68, 0.16, 0.64), m, 0.05)
    blobby(p, (0, 0.36, 0.05), (0.52, 0.18, 0.58), m, 0.45, 18, 8)
    pad(p, (0, 0.67, -0.27), (0.60, 0.84, 0.15), m, 0.07, (-0.09, 0, 0))
    blobby(p, (0, 0.72, -0.19), (0.48, 0.58, 0.12), m, 0.55, 16, 8, None, (-0.09, 0, 0))
    for s in (-1, 1):
        pad(p, (s * 0.30, 0.40, 0.02), (0.13, 0.30, 0.60), m, 0.055)
        blobby(p, (s * 0.31, 0.56, 0.03), (0.16, 0.12, 0.62), m, 0.7, 14, 8)
        blobby(p, (s * 0.31, 0.86, -0.17), (0.10, 0.42, 0.28), m, 0.65, 12, 8, None, (-0.06, s * 0.2, 0))
    # Häkeldeckchen: Kreis aus Bögen über der Lehne und auf einer Armlehne
    with p.placed(at(0, 0.97, -0.150, 0, -0.12)) as q:
        q.plate([(0.15 * (1.0 + 0.07 * math.cos(12 * a)) * math.cos(a), 0.11 * (1.0 + 0.07 * math.cos(12 * a)) * math.sin(a)) for a in (math.tau * k / 48 for k in range(48))], "wg_linen", 0.0, 0.006)
        q.plate(circle(0, 0, 0.05, 20), "wg_paper", 0.004, 0.0075)


def low_shelf(p):
    """Lange Bank unter dem Fenster: Bücher und Spiele unten, Plattenspieler und Pflanzen oben."""
    w, d, t = 1.7, 0.34, 0.52
    m = "wg_oak"
    soft(p, (0, t - 0.015, d / 2), (w, 0.03, d), m, 0.006)
    soft(p, (0, 0.05, d / 2), (w - 0.02, 0.025, d - 0.02), m, 0.004)
    for x in (-w / 2 + 0.015, -0.28, 0.28, w / 2 - 0.015):
        soft(p, (x, t / 2 - 0.01, d / 2), (0.024, t - 0.03, d - 0.02), m, 0.004)
    h.quad(p, -w / 2 + 0.02, w / 2 - 0.02, 0.06, t - 0.03, 0.012, "wg_walnut")
    book_row(p, -0.82, -0.32, 0.063, d - 0.04, 21, (0.24, 0.36), 0.24)
    book_row(p, 0.31, 0.62, 0.063, d - 0.04, 22, (0.2, 0.33), 0.22)
    for i, (s, c) in enumerate((((0.36, 0.07, 0.24), "wg_red"), ((0.33, 0.055, 0.23), "wg_petrol"), ((0.37, 0.06, 0.25), "wg_yellow"), ((0.28, 0.05, 0.2), "wg_blue"))):
        y = 0.0625 + sum((0.07, 0.055, 0.06, 0.05)[:i])                       # Brettspiele
        soft(p, (0.01 * (i % 2), y + s[1] / 2, d / 2 + 0.03), (s[0], s[1] - 0.002, s[2]), c, 0.003, (0, 0.05 * (i - 1.5), 0))
        p.quads([(0.01 * (i % 2) - 0.03, y + s[1] / 2, s[0] * 0.5, s[1] * 0.4)], "wg_paper", d / 2 + 0.03 + s[2] / 2 + 0.014)
    # Plattenspieler
    with p.placed(at(0.42, t, d / 2 + 0.005)) as q:
        soft(q, (0, 0.045, 0), (0.42, 0.075, 0.30), "wg_walnut", 0.008)
        for x in (-0.18, 0.18):
            for z in (-0.12, 0.12):
                q.cyl((x, 0.005, z), 0.014, 0.012, "wg_black", "y", seg=8, r=0.0)
        q.cyl((-0.05, 0.088, 0), 0.128, 0.012, "wg_black", "y", seg=30, r=0.002)
        q.cyl((-0.05, 0.0948, 0), 0.042, 0.002, "wg_red", "y", seg=18, r=0.0)
        q.cyl((-0.05, 0.098, 0), 0.004, 0.01, "wg_steel", "y", seg=6, r=0.0)
        q.cyl((0.15, 0.092, -0.09), 0.02, 0.022, "wg_steel", "y", seg=12, r=0.002)
        q.rod((0.15, 0.108, -0.10), (0.055, 0.103, 0.055), 0.004, "wg_steel", 6, 0.0)
    pot(p, (-0.62, t, d / 2 + 0.005), 0.10, 0.17, "wg_terra")
    bushy(p, (-0.62, t + 0.15, d / 2 + 0.02), 11, 0.21, 0.09, ["wg_leaf", "wg_leaf", "wg_leaf2"], 3, (0.9, 1.45), (0.5, 1.3))
    pot(p, (-0.30, t, d / 2 + 0.03), 0.065, 0.11, "wg_petrol")
    for k in range(9):                                                         # Sukkulente
        a = k * 2.4
        kit.leaf(p, (-0.30 + 0.01 * math.sin(a), t + 0.10, d / 2 + 0.03 + 0.01 * math.cos(a)), a, 1.25 - k * 0.09, 0.09, 0.035, 0.15, "wg_leaf2", 3)
    trailing(p, (-0.33, t + 0.10, d - 0.03), 0.42, 9, ["wg_leaf", "wg_leaf2"], 5)
    p.turned([(0.0, 0.0), (0.0, 0.03), (0.02, 0.032), (0.05, 0.012), (0.09, 0.014), (0.13, 0.045), (0.17, 0.05), (0.17, 0.045), (0.1, 0.02), (0.1, 0.0)], "wg_brass", (0.03, t, d / 2), "y", 16)   # Pokal
    soft(p, (0.03, t + 0.004, d / 2), (0.08, 0.02, 0.08), "wg_black", 0.003)


def bookcase(p):
    w, d, t = 0.78, 0.30, 1.85
    m = "wg_walnut"
    for x in (-w / 2 + 0.014, w / 2 - 0.014):
        soft(p, (x, t / 2, d / 2), (0.028, t, d), m, 0.005)
    h.quad(p, -w / 2 + 0.02, w / 2 - 0.02, 0.05, t - 0.02, 0.012, "wg_oak")
    ys = [0.07, 0.42, 0.76, 1.10, 1.44, t - 0.015]
    for y in ys:
        soft(p, (0, y, d / 2 + 0.004), (w - 0.05, 0.026, d - 0.016), m, 0.004)
    soft(p, (0, 0.03, d / 2 - 0.01), (w - 0.05, 0.06, d - 0.04), m, 0.004)
    z = d - 0.035
    book_row(p, -0.35, 0.34, ys[0] + 0.013, z, 31, (0.22, 0.31), 0.2)
    book_row(p, -0.35, 0.05, ys[1] + 0.013, z, 32, (0.2, 0.29), 0.18)
    book_row(p, -0.08, 0.35, ys[2] + 0.013, z, 33, (0.18, 0.27), 0.17)
    book_row(p, -0.35, -0.02, ys[4] + 0.013, z, 34, (0.2, 0.28), 0.18)
    # Router mit Kabelsalat auf Doris' Atlas
    with p.placed(at(0.21, ys[1] + 0.013, d / 2 + 0.03, -0.1)) as q:
        soft(q, (0, 0.02, 0), (0.22, 0.036, 0.17), "wg_cabinet", 0.004)
        soft(q, (0, 0.056, 0), (0.18, 0.032, 0.12), "wg_white", 0.008)
        q.quads([(-0.06 + 0.02 * i, 0.056, 0.008, 0.008) for i in range(5)], "wg_led", 0.0606)
        for x in (-0.075, 0.075):
            q.rod((x, 0.07, -0.05), (x * 1.3, 0.21, -0.06), 0.006, "wg_white", 8, 0.002)
    pot(p, (-0.22, ys[2] + 0.013, d / 2 + 0.02), 0.06, 0.10, "wg_white")
    trailing(p, (-0.22, ys[2] + 0.12, d - 0.05), 0.62, 13, ["wg_leaf2", "wg_leaf"], 2, (0, 0, 1), 0.075)
    bushy(p, (-0.22, ys[2] + 0.10, d / 2 + 0.02), 7, 0.13, 0.07, ["wg_leaf2", "wg_leaf"], 6)
    # Porzellankatze, Uhr, Dose
    blobby(p, (-0.24, ys[3] + 0.075, d / 2 + 0.03), (0.09, 0.125, 0.08), "wg_enamel", 0.95, 12, 8)
    blobby(p, (-0.24, ys[3] + 0.155, d / 2 + 0.045), (0.075, 0.065, 0.065), "wg_enamel", 0.95, 12, 8)
    for s in (-1, 1):
        p.cyl((-0.24 + s * 0.022, ys[3] + 0.19, d / 2 + 0.042), 0.014, 0.03, "wg_enamel", "y", 0.001, 6, 0.0)
        p.merge(lib.ball(0.005), "wg_black", Matrix.Translation((-0.24 + s * 0.014, ys[3] + 0.16, d / 2 + 0.077)))
    soft(p, (0.02, ys[3] + 0.09, d / 2 + 0.03), (0.17, 0.15, 0.10), "wg_oak", 0.02)
    p.cyl((0.02, ys[3] + 0.095, d / 2 + 0.082), 0.055, 0.008, "wg_paper", "z", seg=20, r=0.002)
    p.quads([(0.02, ys[3] + 0.112, 0.006, 0.036), (0.034, ys[3] + 0.096, 0.03, 0.005)], "wg_black", d / 2 + 0.0868)
    for i, m2 in enumerate(("wg_red", "wg_blue")):
        p.cyl((0.20 + 0.09 * i, ys[3] + 0.063 + 0.01 * i, d / 2 + 0.03), 0.038, 0.10 + 0.02 * i, m2, "y", seg=16, r=0.004)
    with p.placed(at(0.17, ys[4] + 0.013, d / 2 + 0.03, 0.2)) as q:            # Fotowürfel aus Platinen
        soft(q, (0, 0.07, 0), (0.15, 0.13, 0.03), "wg_green", 0.004)
        q.quads([(-0.03, 0.075, 0.05, 0.05), (0.04, 0.10, 0.03, 0.02), (0.04, 0.055, 0.03, 0.04)], "wg_black", 0.0156)
        q.quads([(-0.06 + 0.012 * i, 0.018, 0.006, 0.02) for i in range(9)], "wg_brass", 0.0157)
    soft(p, (0.02, t + 0.055, d / 2), (0.44, 0.11, 0.24), "wg_card", 0.004, (0, 0.06, 0))


def moonshot(q):
    """Ölbild: das Tal, davor ein sehr optimistischer Rechenzentrumsturm."""
    q.ink([(-0.48, -0.06), (-0.33, 0.08), (-0.2, 0.0), (-0.05, 0.14), (0.12, 0.0), (0.27, 0.10), (0.48, -0.04), (0.48, -0.14), (-0.48, -0.14)], "wg_petrol", 2)
    q.ink([(-0.48, -0.09), (-0.1, -0.03), (0.2, -0.08), (0.48, -0.03), (0.48, -0.27), (-0.48, -0.27)], "wg_quilt_d", 3)
    q.ink([(-0.06, -0.27), (0.12, -0.27), (0.03, -0.14), (0.0, -0.06), (-0.02, -0.06), (-0.01, -0.14)], "wg_rug_b", 4)
    q.ink(circle(-0.3, 0.17, 0.05, 20), "wg_yellow", 2)
    q.ink([(0.24, -0.11), (0.34, -0.11), (0.33, 0.2), (0.25, 0.2)], "wg_paper", 5)
    for i in range(6):
        q.ink(rect(0.29, -0.07 + i * 0.045, 0.06, 0.02), "wg_rug_a", 6)
    q.ink([(0.23, 0.2), (0.35, 0.2), (0.29, 0.255)], "wg_red", 6)


# --- Küche --------------------------------------------------------------------------------------------

def cabinet(p, x0, x1, y0, y1, z, mat="wg_cabinet", drawer=False, knob_right=True):
    """Front mit Rahmen und Knopf, steht z vor dem Korpus."""
    w, t = x1 - x0 - 0.006, y1 - y0 - 0.006
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    soft(p, (cx, cy, z + 0.009), (w, t, 0.018), mat, 0.004)
    b = 0.055 if not drawer else 0.035
    if t > b * 2.6:
        with p.placed(at(cx, cy, z + 0.018)) as q:
            h.frame(q, -w / 2 + b, w / 2 - b, -t / 2 + b, t / 2 - b, [(0.0, 0.0), (0.0, 0.009), (b - 0.006, 0.009), (b - 0.002, 0.0)], mat)
    k = (cx, cy) if drawer else (x1 - 0.036 if knob_right else x0 + 0.036, y1 - 0.09)
    p.turned([(0.0, 0.007), (0.012, 0.006), (0.018, 0.014), (0.026, 0.013), (0.03, 0.0)], "wg_brass", (k[0], k[1], z + 0.026), "z", 12)


def basin(p, x0, x1, z0, z1, y, deep, mat):
    """Becken von innen: vier Wände und Boden."""
    c = 0.03
    top = lib.rounded([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], 0.05, 3)
    low = lib.rounded(lib.inset([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], c), 0.05, 3)
    bm = bmesh.new()
    a = [bm.verts.new((u, y, v)) for u, v in top]
    b = [bm.verts.new((u, y - deep, v)) for u, v in low]
    n = len(a)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))
    f = bm.faces.new(b)
    f.normal_update()
    if f.normal.y < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    p.merge(bm, mat)


def kitchen():
    p = Model("Kitchen")
    y = 0.84
    # Arbeitsplatte in Stücken um die Spüle (x 2,08–2,72) und den Herd (z 2,95–3,55) herum
    for x0, x1, z0, z1 in ((1.73, 2.08, 4.18, 4.8), (2.08, 2.72, 4.18, 4.27), (2.08, 2.72, 4.68, 4.8), (2.72, 4.3, 4.18, 4.8), (3.68, 4.3, 3.55, 4.18), (3.68, 4.3, 2.18, 2.95)):
        with p.placed(at(0, FLOOR, 0)) as q:
            h.plate(q, [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], y - 0.038, y, "wg_oak", 0.0, "xz")
    # Zeile vorn
    h.plain(p, ((1.75 + 4.3) / 2, FLOOR + 0.44, 4.52), (2.55, 0.72, 0.52), "wg_walnut", "xz")
    h.plain(p, (2.9, FLOOR + 0.04, 4.56), (2.3, 0.08, 0.48), "wg_black", "xz")
    with p.placed(at(0, FLOOR, 4.262, PI)) as q:
        for i, (x0, x1) in enumerate(((1.75, 2.08), (2.08, 2.40), (2.40, 2.72), (2.72, 3.20), (3.20, 3.68))):
            if i in (0, 3):
                for k in range(3):
                    cabinet(q, -x1, -x0, 0.085 + k * 0.236, 0.085 + (k + 1) * 0.236, 0.0, drawer=True)
            else:
                cabinet(q, -x1, -x0, 0.085, 0.795, 0.0, knob_right=i % 2 == 1)
    # Zeile rechts mit Herd
    for z0, z1 in ((2.2, 2.95), (3.55, 4.26)):
        h.plain(p, (4.0, FLOOR + 0.44, (z0 + z1) / 2), (0.52, 0.72, z1 - z0), "wg_walnut", "xzZ")
        h.plain(p, (4.04, FLOOR + 0.04, (z0 + z1) / 2), (0.48, 0.08, z1 - z0), "wg_black", "xzZ")
    with p.placed(at(3.762, FLOOR, 0, DOWN)) as q:                             # local x = z
        cabinet(q, 2.2, 2.575, 0.085, 0.795, 0.0, knob_right=True)
        cabinet(q, 2.575, 2.95, 0.085, 0.795, 0.0, knob_right=False)
        cabinet(q, 3.55, 4.18, 0.085, 0.60, 0.0, knob_right=False)
        cabinet(q, 3.55, 4.18, 0.60, 0.795, 0.0, drawer=True)
    with set_down(p, 4.0, 3.25, DOWN) as q:
        cooker(q)
    sink(p, y)
    with set_down(p, 3.97, 1.79, DOWN) as q:
        fridge(q)
    note("Kitchen", "milk", (3.6245, 1.60, 1.94), DOWN, 0.15, 0.12)
    note("Kitchen", "chores", (3.6245, 1.28, 1.72), DOWN, 0.21, 0.27)
    note("Kitchen", "rent", (3.6245, 1.68, 1.64), DOWN, 0.13, 0.11)
    with p.placed(at(4.3, FLOOR, 0, DOWN)) as q:
        wall_units(q)
    with set_down(p, 2.675, 1.42) as q:
        breakfast(q)
    note("Kitchen", "cereal", (2.985, 1.075, 1.6915), 0.18, 0.12, 0.075)
    for x, a in ((2.35, 0.2), (3.0, 0.7)):
        with set_down(p, x, 2.17, a) as q:
            stool(q)
    with set_down(p, 1.46, 4.56, 0.08) as q:
        paper_box(q)
    # Kalender und Küchenuhr über dem Frühstückstisch
    with p.placed(at(1.72, 1.62, 1.42)) as q:
        q.plate(rect(0, 0, 0.3, 0.42), "wg_paper", 0.0, 0.006)
        q.ink(rect(0, 0.12, 0.27, 0.15), "wg_petrol", 11)
        q.ink([(-0.135, 0.05), (-0.05, 0.13), (0.02, 0.07), (0.08, 0.11), (0.135, 0.05)], "wg_quilt_d", 12)
        q.quads([(-0.117 + 0.039 * i, -0.06 - 0.032 * j, 0.03, 0.024) for i in range(7) for j in range(4) if i + j * 7 < 26], "wg_linen", 0.0068)
        q.ink(circle(-0.117 + 0.039 * 2, -0.06, 0.02, 14), "wg_red", 12)
    note("Kitchen", "calendar", (1.72, 1.638, 1.4274), 0.0, 0.26, 0.05)
    with p.placed(at(2.68, 1.98, 1.42)) as q:
        q.cyl((0, 0, 0.018), 0.15, 0.036, "wg_red", "z", seg=28, r=0.012)
        q.cyl((0, 0, 0.034), 0.125, 0.006, "wg_paper", "z", seg=28, r=0.0)
        for k in range(12):
            with q.placed(Matrix.Translation((0, 0, 0.0372)) @ Matrix.Rotation(math.tau * k / 12, 4, "Z")) as r:
                r.ink(rect(0, 0.106, 0.009, 0.022), "wg_black", 1)
        for a, l in ((-2.3, 0.06), (-0.9, 0.09)):
            with q.placed(Matrix.Translation((0, 0, 0.038)) @ Matrix.Rotation(a, 4, "Z")) as r:
                r.plate(rect(0, l / 2 - 0.01, 0.009, l + 0.02), "wg_black", 0.0, 0.002)
    with p.placed(at(2.4, 0, 4.8, PI)) as q:                                   # kurze Scheibengardine
        curtain(q, -0.65, 0.65, 2.40, 0.42, 0.07, "wg_quilt_a", 0.70, "wg_brass", 9, False, 0.018)
    p.build(SOFT)


def cooker(p):
    """Gasherd, 0,6 m breit; Vorderseite +z bei 0,31."""
    m = "wg_enamel"
    soft(p, (0, 0.42, -0.005), (0.592, 0.84, 0.57), m, 0.012)
    soft(p, (0, 0.848, 0.0), (0.598, 0.02, 0.60), "wg_iron", 0.006)
    with p.placed(at(0, 0.36, 0.28)) as q:
        soft(q, (0, 0, 0.012), (0.53, 0.46, 0.03), m, 0.01)
        q.plate(rect(0, 0.02, 0.38, 0.24), "wg_screen", 0.0, 0.0285, 0.02)
        q.rod((-0.22, 0.195, 0.055), (0.22, 0.195, 0.055), 0.01, "wg_steel", 8, 0.002)
        for x in (-0.2, 0.2):
            q.rod((x, 0.195, 0.02), (x, 0.195, 0.055), 0.008, "wg_steel", 8, 0.0)
        pad(q, (-0.05, 0.08, 0.062), (0.19, 0.26, 0.018), "wg_quilt_a", 0.008)     # Geschirrtuch
        for y in (0.02, 0.06, 0.1):
            q.quads([(-0.05, y - 0.02, 0.186, 0.012)], "wg_linen", 0.0716)
    for i in range(5):
        p.cyl((-0.22 + 0.11 * i, 0.735, 0.292), 0.02, 0.03, "wg_iron", "z", seg=12, r=0.004)
        p.quads([(-0.22 + 0.11 * i, 0.745, 0.004, 0.014)], "wg_white", 0.3076)
    for x in (-0.14, 0.14):
        for z in (-0.14, 0.13):
            p.cyl((x, 0.862, z), 0.045, 0.014, "wg_black", "y", seg=16, r=0.003)
            for a in (0.0, PI / 2):
                soft(p, (x, 0.878, z), (0.2, 0.012, 0.012), "wg_iron", 0.003, (0, a, 0))
    with p.placed(at(-0.14, 0.884, 0.13, 0.4)) as q:                           # Topf mit Nudeln
        q.turned([(0.0, 0.0), (0.0, 0.1), (0.13, 0.105), (0.135, 0.112), (0.135, 0.1), (0.1, 0.096)], "wg_red", (0, 0, 0), "y", 22)
        q.cyl((0, 0.105, 0), 0.096, 0.01, "wg_rug_b", "y", seg=16, r=0.0)
        for s in (-1, 1):
            q.tube([(s * 0.1, 0.1, -0.035), (s * 0.14, 0.105, -0.03), (s * 0.14, 0.105, 0.03), (s * 0.1, 0.1, 0.035)], 0.008, "wg_red", 6)
        q.rod((0.02, 0.09, 0.0), (0.13, 0.26, -0.06), 0.008, "wg_pine", 8, 0.003)
    with p.placed(at(0.14, 0.884, -0.13, -0.5)) as q:                          # Espressokanne
        q.turned([(0.0, 0.0), (0.0, 0.05), (0.07, 0.042), (0.08, 0.045), (0.09, 0.04), (0.16, 0.052), (0.175, 0.03), (0.18, 0.0)], "wg_steel", (0, 0, 0), "y", 8)
        q.tube([(0.045, 0.15, 0), (0.09, 0.145, 0), (0.085, 0.08, 0)], 0.009, "wg_black", 6)
        q.merge(lib.ball(0.011), "wg_black", Matrix.Translation((0, 0.188, 0)))


def sink(p, y):
    """Spülstein unter dem Fenster; das Geschirr von gestern (und vorgestern)."""
    x0, x1, z0, z1 = 2.08, 2.72, 4.27, 4.68
    with p.placed(at(0, FLOOR, 0)) as q:
        for c, s in ((((x0 + x1) / 2, y + 0.002, z0 + 0.016), (x1 - x0, 0.026, 0.036)), (((x0 + x1) / 2, y + 0.002, z1 - 0.016), (x1 - x0, 0.026, 0.036)),
                     ((x0 + 0.016, y + 0.002, (z0 + z1) / 2), (0.036, 0.026, z1 - z0)), ((x1 - 0.016, y + 0.002, (z0 + z1) / 2), (0.036, 0.026, z1 - z0))):
            soft(q, c, s, "wg_enamel", 0.01)
        basin(q, x0 + 0.03, x1 - 0.03, z0 + 0.03, z1 - 0.03, y + 0.005, 0.17, "wg_enamel")
        for i in range(6):                                                     # Tellerstapel, schief
            q.turned([(0.0, 0.0), (0.0, 0.05), (0.014, 0.098), (0.018, 0.1), (0.014, 0.092), (0.006, 0.05), (0.006, 0.0)], ("wg_white", "wg_white", "wg_quilt_b", "wg_white", "wg_petrol2", "wg_white")[i],
                     (2.27 + 0.006 * math.sin(i * 2.0), y - 0.165 + i * 0.027, 4.47 + 0.007 * math.cos(i * 1.7)), "y", 20)
        mug(q, (2.27, y - 0.001, 4.47), "wg_red", 1.0)
        for x, z, m in ((2.46, 4.42, "wg_yellow"), (2.58, 4.52, "wg_blue")):
            with q.placed(at(x, y - 0.12, z, 0.5, 0.9)) as r:
                mug(r, (0, 0, 0), m)
        q.rod((2.40, y - 0.12, 4.55), (2.62, y + 0.10, 4.40), 0.006, "wg_steel", 6, 0.0)
        # Armatur aus Messing, Spülmittel, Topfkratzer
        zf = 4.735
        q.cyl((2.4, y + 0.01, zf), 0.024, 0.02, "wg_brass", "y", seg=14, r=0.003)
        q.tube(smooth([(2.4, y, zf), (2.4, y + 0.2, zf), (2.4, y + 0.28, zf - 0.05), (2.4, y + 0.27, zf - 0.14), (2.4, y + 0.21, zf - 0.165)], 5), 0.011, "wg_brass", 8)
        for s in (-1, 1):
            q.cyl((2.4 + s * 0.09, y + 0.02, zf), 0.016, 0.04, "wg_brass", "y", seg=12, r=0.003)
            soft(q, (2.4 + s * 0.09, y + 0.048, zf), (0.06, 0.012, 0.016), "wg_brass", 0.004, (0, s * 0.4, 0))
        q.turned([(0.0, 0.0), (0.0, 0.03), (0.1, 0.032), (0.125, 0.012), (0.15, 0.012), (0.155, 0.0)], "wg_green", (2.64, y, 4.735), "y", 14)
        soft(q, (1.90, y + 0.015, 4.36), (0.1, 0.03, 0.065), "wg_yellow", 0.006, (0, 0.3, 0))
        # Abtropfbrett, Toaster, Kräutertopf, Kaffeemaschine
        with q.placed(at(3.05, y, 4.50, 0.12)) as r:
            soft(r, (0, 0.10, 0), (0.27, 0.17, 0.17), "wg_steel", 0.035)
            for z in (-0.035, 0.035):
                soft(r, (0, 0.185, z), (0.19, 0.004, 0.022), "wg_black", 0.001)
            soft(r, (0.03, 0.20, -0.035), (0.11, 0.08, 0.014), "wg_quilt_b", 0.006)
            soft(r, (0.14, 0.12, 0), (0.014, 0.02, 0.05), "wg_black", 0.004)
        pot(q, (1.86, y, 4.68), 0.055, 0.09, "wg_terra")
        bushy(q, (1.86, y + 0.08, 4.68), 14, 0.13, 0.05, ["wg_green", "wg_leaf2"], 14, (0.8, 1.5), (0.4, 1.1))
        with q.placed(at(4.02, y, 4.46, -2.35)) as r:                          # Kaffeemaschine in der Ecke
            soft(r, (0, 0.015, 0.02), (0.2, 0.03, 0.26), "wg_iron", 0.008)
            soft(r, (0, 0.16, -0.07), (0.2, 0.30, 0.09), "wg_iron", 0.012)
            soft(r, (0, 0.29, 0.02), (0.2, 0.07, 0.24), "wg_iron", 0.014)
            r.turned([(0.0, 0.0), (0.0, 0.06), (0.05, 0.075), (0.12, 0.055), (0.13, 0.06), (0.13, 0.054), (0.1, 0.0)], "wg_walnut", (0, 0.031, 0.05), "y", 18)
            r.tube([(0.06, 0.14, 0.09), (0.09, 0.13, 0.13), (0.075, 0.06, 0.12)], 0.008, "wg_black", 6)
            r.quads([(0.06, 0.29, 0.012, 0.012)], "wg_ember", 0.1412)


def fridge(p):
    """Runder Kühlschrank; Vorderseite +z bei 0,34."""
    m = "wg_quilt_b"
    soft(p, (0, 0.06, -0.02), (0.6, 0.12, 0.56), "wg_black", 0.01)
    p.box((0, 0.90, -0.02), (0.68, 1.66, 0.58), "wg_enamel", 0.05, (0, 0, 0), 3)
    p.box((0, 0.63, 0.285), (0.66, 1.06, 0.07), "wg_enamel", 0.03, (0, 0, 0), 3)
    p.box((0, 1.445, 0.285), (0.66, 0.53, 0.07), "wg_enamel", 0.03, (0, 0, 0), 3)
    for y, l in ((0.98, 0.26), (1.30, 0.16)):
        soft(p, (-0.27, y, 0.345), (0.026, l, 0.022), "wg_steel", 0.008)
        for s in (-1, 1):
            p.cyl((-0.27, y + s * (l / 2 - 0.03), 0.328), 0.009, 0.03, "wg_steel", "z", seg=8, r=0.0)
    soft(p, (0.2, 1.64, 0.322), (0.14, 0.03, 0.008), "wg_steel", 0.003)
    z = 0.3206

    def slip(x, y, w, t, mat, roll, pin):
        with p.placed(at(x, y, z, 0, 0, roll)) as q:
            q.plate(rect(0, 0, w, t), mat, 0.0, 0.0022)
            q.cyl((0, t / 2 - 0.018, 0.007), 0.013, 0.01, pin, "z", seg=12, r=0.003)
    slip(0.15, 1.50, 0.17, 0.15, "wg_yellow", -0.05, "wg_red")
    slip(-0.07, 1.18, 0.23, 0.31, "wg_paper", 0.02, "wg_blue")
    slip(-0.15, 1.58, 0.15, 0.13, "wg_pink", 0.04, "wg_green")
    slip(0.20, 1.12, 0.12, 0.16, "wg_sky", 0.09, "wg_yellow")                  # Kinderzeichnung: Rakete
    with p.placed(at(0.20, 1.11, z + 0.0022, 0, 0, 0.09)) as q:
        q.ink([(-0.02, -0.05), (0.02, -0.05), (0.022, 0.01), (0.0, 0.045), (-0.022, 0.01)], "wg_red", 1)
        q.ink([(-0.012, -0.05), (0.012, -0.05), (0.0, -0.075)], "wg_yellow", 1)
    for x, y, m2 in ((0.05, 0.82, "wg_red"), (0.13, 0.80, "wg_blue"), (0.0, 0.76, "wg_yellow"), (0.22, 0.85, "wg_green")):
        p.cyl((x, y, z + 0.004), 0.018, 0.01, m2, "z", seg=3 if m2 == "wg_yellow" else 14, r=0.0)
    # Müslikarton und Korb obendrauf
    p.turned([(0.0, 0.0), (0.0, 0.11), (0.1, 0.14), (0.11, 0.146), (0.11, 0.13), (0.03, 0.1), (0.03, 0.0)], "wg_card", (0.12, 1.73, 0.0), "y", 20)
    for x, zz, m2 in ((0.07, 0.03, "wg_red"), (0.16, 0.05, "wg_leaf2"), (0.13, -0.05, "wg_orange")):
        blobby(p, (x, 1.83, zz), (0.085, 0.08, 0.085), m2, 1.0, 12, 8)


def wall_units(p):
    """Hängeschrank links (z 2,2–2,9), Haube, offene Regale rechts; local x = z, Wand bei 0."""
    y0, y1, d = 1.42, 2.13, 0.33
    h.plain(p, (2.55, (y0 + y1) / 2, d / 2 - 0.01), (0.70, y1 - y0, d - 0.02), "wg_walnut", "xXyY")
    cabinet(p, 2.2, 2.55, y0, y1, d - 0.02, knob_right=True)
    cabinet(p, 2.55, 2.9, y0, y1, d - 0.02, knob_right=False)
    # Abzugshaube mit Fettfleck
    p.loft([[(3.25 + sx * w, y, dd if sz > 0 else 0.0) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for y, w, dd in ((1.46, 0.30, 0.46), (1.52, 0.30, 0.46), (1.82, 0.13, 0.24), (2.42, 0.13, 0.24))], "wg_steel")
    soft(p, (3.25, 1.468, 0.235), (0.63, 0.03, 0.49), "wg_brass", 0.006)
    # Offene Regale mit Geschirr und Gewürzen
    for y in (1.44, 1.80):
        soft(p, (4.18, y, 0.14), (1.2, 0.03, 0.27), "wg_oak", 0.006)
        for x in (3.68, 4.68):
            h.plate(p, [(0.0, y - 0.015), (0.2, y - 0.015), (0.18, y - 0.03), (0.02, y - 0.16), (0.0, y - 0.16)], x - 0.012, x + 0.012, "wg_brass", 0.0, "zy")
    x = 3.68
    mats = ["wg_red", "wg_petrol", "wg_white", "wg_yellow", "wg_blue"]
    for i in range(5):
        mug(p, (x + 0.02 + i * 0.105, 1.455, 0.15 + 0.02 * (i % 2)), mats[i], 0.6 + i * 0.7, "wg_gap")
    for i in range(7):
        p.turned([(0.0, 0.0), (0.0, 0.05), (0.012, 0.1), (0.016, 0.1), (0.008, 0.05), (0.008, 0.0)], "wg_white" if i % 3 else "wg_petrol2", (4.36, 1.455 + i * 0.013, 0.14), "y", 20)
    for i in range(3):
        p.turned([(0.0, 0.0), (0.0, 0.035), (0.05, 0.07), (0.055, 0.07), (0.05, 0.062), (0.01, 0.03), (0.01, 0.0)], ("wg_quilt_b", "wg_white", "wg_rug_a")[i], (4.60, 1.455 + i * 0.022, 0.14), "y", 18)
    for i, (r, t, m, lid) in enumerate(((0.045, 0.15, "wg_rug_b", "wg_oak"), (0.045, 0.12, "wg_rug_a", "wg_oak"), (0.04, 0.17, "wg_paper", "wg_red"), (0.05, 0.11, "wg_gap", "wg_oak"), (0.032, 0.09, "wg_green", "wg_black"), (0.032, 0.09, "wg_orange", "wg_black"), (0.032, 0.09, "wg_pink", "wg_black"))):
        cx = 3.68 + i * 0.118
        p.cyl((cx, 1.815 + t / 2, 0.14), r, t, m, "y", seg=14, r=0.006)
        p.cyl((cx, 1.815 + t + 0.01, 0.14), r * 0.92, 0.022, lid, "y", seg=14, r=0.004)
    pot(p, (4.63, 1.815, 0.15), 0.065, 0.11, "wg_quilt_c")
    trailing(p, (4.63, 1.92, 0.22), 0.50, 12, ["wg_leaf", "wg_leaf2"], 9, (0, 0, 1), 0.07)
    bushy(p, (4.63, 1.92, 0.15), 8, 0.14, 0.07, ["wg_leaf", "wg_leaf2"], 4)
    # Haken mit Kelle und Pfanne unter dem Regal
    p.rod((3.62, 1.32, 0.03), (4.1, 1.32, 0.03), 0.006, "wg_brass", 6, 0.0)
    p.rod((3.72, 1.32, 0.036), (3.72, 1.08, 0.03), 0.005, "wg_steel", 6, 0.0)
    blobby(p, (3.72, 1.06, 0.04), (0.08, 0.05, 0.06), "wg_steel", 1.0, 10, 6)
    p.rod((3.92, 1.32, 0.036), (3.92, 1.19, 0.025), 0.008, "wg_black", 8, 0.0)
    p.cyl((3.92, 1.09, 0.028), 0.10, 0.03, "wg_iron", "z", seg=20, r=0.006)


def breakfast(p):
    """Klapptisch an der Wand: Doris' Kuchen, Müsli, Tassen."""
    top = [(-0.575, 0.0), (0.575, 0.0), (0.575, 0.43), (0.50, 0.52), (-0.50, 0.52), (-0.575, 0.43)]
    h.plate(p, top, 0.73, 0.76, "wg_pine", 0.0, "xz", 0.006)
    for x in (-0.4, 0.4):
        h.plate(p, [(0.0, 0.73), (0.40, 0.73), (0.36, 0.69), (0.05, 0.34), (0.0, 0.30)], x - 0.016, x + 0.016, "wg_pine", 0.0, "zy", 0.004)
    with p.placed(at(-0.05, 0.76, 0.25)) as q:                                 # Kuchen, ein Stück fehlt
        q.turned([(0.0, 0.0), (0.0, 0.06), (0.012, 0.03), (0.06, 0.02), (0.07, 0.15), (0.078, 0.155), (0.078, 0.0)], "wg_petrol2", (0, 0, 0), "y", 24)
        n = 26
        cut = [(0.0, 0.0)] + [(0.125 * math.cos(0.9 + (math.tau - 0.75) * k / n), 0.125 * math.sin(0.9 + (math.tau - 0.75) * k / n)) for k in range(n + 1)]
        for y0, y1, m, s in ((0.078, 0.108, "wg_walnut", 1.0), (0.108, 0.120, "wg_linen", 1.01), (0.120, 0.150, "wg_walnut", 1.0), (0.150, 0.166, "wg_pink", 1.02)):
            h.plate(q, [(x * s, z * s) for x, z in cut], y0, y1, m, 0.0, "xz")
        for k in range(7):
            a = 1.1 + k * 0.78
            q.merge(lib.ball(0.013), "wg_red", Matrix.Translation((0.095 * math.cos(a), 0.174, 0.095 * math.sin(a))))
    with p.placed(at(0.31, 0.76, 0.24, 0.18)) as q:                            # Müslikarton
        soft(q, (0, 0.135, 0), (0.17, 0.27, 0.055), "wg_blue", 0.003)
        q.ink(rect(0, 0.21, 0.15, 0.085), "wg_paper", 47)
        q.ink([(0.05 * math.cos(a) * 1.3, 0.09 + 0.035 * math.sin(a)) for a in (math.tau * k / 18 for k in range(18))], "wg_white", 47)
        for x, y in ((-0.02, 0.10), (0.015, 0.085), (0.0, 0.115), (0.03, 0.105)):
            q.ink(circle(x, y, 0.010, 10), "wg_quilt_b", 48)
    mug(p, (-0.36, 0.76, 0.34), "wg_quilt_a", 0.4)
    mug(p, (0.12, 0.76, 0.42), "wg_white", 2.2)
    with p.placed(at(-0.36, 0.76, 0.15, 0.25)) as q:                           # Zeitung unter dem Schraubenzieher
        soft(q, (0, 0.006, 0), (0.26, 0.012, 0.19), "wg_paper", 0.002)
        q.quads_xz([(0, -0.065, 0.2, 0.03)] + [(-0.055 + 0.11 * i, 0.0 + 0.02 * j, 0.09, 0.008) for i in range(2) for j in range(4)], "wg_black", 0.0126)


def stool(p):
    p.cyl((0, 0.445, 0), 0.165, 0.035, "wg_pine", "y", seg=24, r=0.01)
    for k in range(3):
        a = k * math.tau / 3
        p.rod((0.10 * math.cos(a), 0.435, 0.10 * math.sin(a)), (0.15 * math.cos(a), 0.0, 0.15 * math.sin(a)), 0.016, "wg_red", 8, 0.003)
    p.torus((0, 0.17, 0), 0.128, 0.008, "wg_red", "y", 24, 6)


def paper_box(p):
    """Altpapier: Umzugskarton voller Pizzaschachteln."""
    for s in (-1, 1):
        soft(p, (s * 0.19, 0.17, 0), (0.008, 0.34, 0.386), "wg_card", 0.002)
        soft(p, (0, 0.17, s * 0.19), (0.386, 0.34, 0.008), "wg_card", 0.002)
        soft(p, (s * 0.225, 0.315, 0), (0.09, 0.006, 0.37), "wg_card", 0.002, (0, 0, -s * 0.9))
    for i, (y, a, x) in enumerate(((0.32, 0.1, 0.0), (0.365, -0.14, 0.01), (0.41, 0.05, -0.02), (0.455, 0.3, 0.0))):
        soft(p, (x, y, 0), (0.31, 0.04, 0.31), "wg_paper" if i % 2 else "wg_card", 0.004, (0.0, a, 0.03 * (i % 2)))
    with p.placed(at(0.0, 0.476, 0.0, 0.3 - PI / 2)) as q:
        with q.on("+y", (0, 0.0, 0)) as r:
            r.ink(circle(0, 0, 0.10, 22), "wg_red", 2)
            r.ink(circle(0, 0, 0.082, 22), "wg_paper", 3)
            for x, y in ((0.03, 0.02), (-0.03, 0.035), (-0.01, -0.035), (0.04, -0.03)):
                r.ink(circle(x, y, 0.016, 10), "wg_red", 4)


# --- Bad ----------------------------------------------------------------------------------------------

def bath():
    p = Model("Bath")
    with set_down(p, 3.88, 0.19) as q:
        tub(q)
    with set_down(p, 2.97, -0.90) as q:
        toilet(q)
    with p.placed(at(2.97, 1.58, -0.9)) as q:
        q.plate(rect(0, 0, 0.42, 0.2), "wg_enamel", 0.0, 0.012, 0.02)
        q.ink(rect(0, 0, 0.39, 0.17), "wg_petrol", 21, 0.012)
        q.ink(rect(0, 0, 0.375, 0.155), "wg_enamel", 22, 0.010)
    note("Bath", "meeting", (2.97, 1.58, -0.8855), 0.0, 0.34, 0.13)
    with set_down(p, 2.31, 1.3, PI) as q:
        vanity(q)
    with set_down(p, 3.09, 1.3, PI) as q:
        washer(q)
    # Vier Haken, vier Handtücher
    with p.placed(at(1.6, FLOOR, 1.3, PI)) as q:
        soft(q, (0, 1.52, 0.017), (0.62, 0.07, 0.018), "wg_oak", 0.005)
        for i, m in enumerate(("wg_quilt_a", "wg_quilt_b", "wg_quilt_c", "wg_quilt_d")):
            x = -0.225 + i * 0.15
            q.tube([(x, 1.51, 0.02), (x, 1.50, 0.055), (x, 1.525, 0.066)], 0.006, "wg_brass", 6)
            l = (0.52, 0.44, 0.56, 0.48)[i]
            rings = []
            for y, w, d in ((0.0, 0.012, 0.012), (-0.03, 0.03, 0.022), (-0.12, 0.052, 0.026), (-l, 0.062, 0.022)):
                rings.append([((w + 0.006 * math.sin(3 * a + i)) * math.cos(a), 1.515 + y, 0.058 + (d + 0.004 * math.cos(4 * a)) * math.sin(a) * (1.0 if math.sin(a) > 0 else 0.9)) for a in (math.tau * k / 12 for k in range(12))])
            q.loft(rings, m)
    # Badematte und Gummistiefel
    h.plate(p, lib.rounded(tech.rect(3.06, 0.22, 0.66, 0.46), 0.08, 4), FLOOR, FLOOR + 0.014, "wg_quilt_b", 0.0, "xz", 0.005)
    p.quads_xz([(3.06, 0.08 + 0.07 * i, 0.54, 0.022) for i in range(5)], "wg_linen", FLOOR + 0.0146)
    # Klopapier neben der Toilette
    with p.placed(at(3.34, FLOOR, -0.72)) as q:
        for i in range(3):
            q.turned([(0.0, 0.018), (0.0, 0.055), (0.095, 0.055), (0.095, 0.018)], "wg_white", (0.0, i * 0.097, 0), "y", 18)
        kit.round_y(q, [(0.0, 0.0182), (0.095, 0.0182)], "wg_card", (0.0, 0.0, 0.0), 12)
    p.build(SOFT)


def ring_xz(w, d, r, n=8):
    """Abgerundetes Rechteck in der Draufsicht, gleich viele Punkte je Ring (für loft)."""
    out = []
    for k, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for i in range(n):
            a = k * PI / 2 + PI / 2 * i / (n - 1)
            out.append((sx * (w / 2 - r) + r * math.cos(a), sz * (d / 2 - r) + r * math.sin(a)))
    return out


def tub(p):
    """Wanne auf Löwenfüßen, längs an der Wand; darin badet ein Server („water cooling v2“)."""
    def rings(spec, mat, flip=False):
        bm = bmesh.new()
        rows = [[bm.verts.new((x, y, z)) for x, z in ring_xz(w, d, r)] for y, w, d, r in spec]
        for a, b in zip(rows, rows[1:]):
            for i in range(len(a)):
                j = (i + 1) % len(a)
                bm.faces.new((a[i], b[i], b[j], a[j]))
        end = bm.faces.new(rows[-1] if flip else rows[0])
        end.normal_update()
        if (end.normal.y > 0) != flip:
            end.normal_flip()
        p.merge(bm, mat)
    outer = [(0.12, 0.44, 1.66, 0.2), (0.16, 0.56, 1.82, 0.24), (0.32, 0.68, 1.99, 0.3), (0.55, 0.76, 2.09, 0.33)]
    rings(outer, "wg_quilt_c")
    rings([(0.55, 0.76, 2.09, 0.33), (0.575, 0.80, 2.13, 0.35), (0.60, 0.795, 2.125, 0.345), (0.602, 0.74, 2.07, 0.32), (0.57, 0.70, 2.02, 0.3), (0.3, 0.60, 1.88, 0.26), (0.18, 0.46, 1.7, 0.2)], "wg_enamel", True)
    h.plate(p, ring_xz(0.645, 1.95, 0.27), 0.40, 0.44, "wg_water", 0.0, "xz")
    for x in (-0.22, 0.22):
        for z in (-0.72, 0.72):
            p.tube(smooth([(x * 0.9, 0.18, z), (x * 1.3, 0.13, z * 1.04), (x * 1.12, 0.05, z * 1.02), (x * 1.3, 0.018, z * 1.05)], 3), 0.024, "wg_brass", 8)
            blobby(p, (x * 1.32, 0.022, z * 1.055), (0.07, 0.044, 0.07), "wg_brass", 0.9, 10, 6)
    # Armatur am hinteren Ende (Wand bei z = -1,09)
    p.tube(smooth([(0.0, 0.62, -1.075), (0.0, 0.72, -1.06), (0.0, 0.74, -0.99), (0.0, 0.68, -0.96)], 4), 0.016, "wg_brass", 8)
    for s in (-1, 1):
        p.cyl((s * 0.09, 0.72, -1.06), 0.022, 0.05, "wg_brass", "z", seg=12, r=0.004)
        for a in (0.0, PI / 2):
            soft(p, (s * 0.09, 0.72, -1.028), (0.075, 0.014, 0.014), "wg_white", 0.004, (0, 0, a))
    # Der Server: 2 HE, halb unter Wasser, mit Netzkabel und guter Laune
    with p.placed(at(0.02, 0.455, 0.22, 0.16, 0.05, 0.03)) as q:
        soft(q, (0, 0, 0), (0.44, 0.10, 0.62), "wg_iron", 0.008)
        with q.placed(at(0, 0, 0.31)) as r:
            for i in range(4):
                r.plate(rect(-0.155 + 0.085 * i, 0.012, 0.075, 0.05), "wg_steel", 0.0, 0.006, 0.004)
            r.quads([(0.185, 0.02, 0.01, 0.01)], "wg_led", 0.0015)
            r.quads([(0.185, -0.01, 0.01, 0.01)], "wg_ember", 0.0015)
        q.quads_xz([(-0.14 + 0.04 * i, 0.12, 0.022, 0.2) for i in range(8)], "wg_black", 0.0506)
        with q.on("+y", (0.0, 0.051, -0.15)) as r:
            tech.sticker(r, 0.0, 0.0, 0.18, 0.12)
    p.tube(smooth([(-0.10, 0.47, -0.10), (-0.22, 0.53, -0.22), (-0.355, 0.63, -0.30), (-0.42, 0.55, -0.34), (-0.43, 0.2, -0.36), (-0.52, 0.008, -0.40), (-0.95, 0.006, -0.52), (-1.5, 0.006, -0.62), (-2.2, 0.006, -0.52)], 5), 0.006, "wg_blue", 6)
    for x, z, s, m, a in ((-0.17, 0.72, 1.0, "wg_yellow", 0.6), (0.18, 0.80, 0.7, "wg_yellow", -0.7), (-0.10, -0.5, 0.85, "wg_yellow", 2.6)):
        with p.placed(at(x, 0.445, z, a)) as q:                                # Enten
            blobby(q, (0, 0.03 * s, 0), (0.085 * s, 0.075 * s, 0.12 * s), m, 0.95, 12, 8)
            q.merge(lib.ball(0.034 * s), m, Matrix.Translation((0, 0.09 * s, 0.035 * s)))
            q.cyl((0, 0.085 * s, 0.072 * s), 0.014 * s, 0.024 * s, "wg_orange", "z", 0.006 * s, 8, 0.0)
            for e in (-1, 1):
                q.merge(lib.ball(0.005 * s), "wg_black", Matrix.Translation((e * 0.015 * s, 0.10 * s, 0.065 * s)))
    # Duschvorhang an der Stange, ganz aufgeschoben
    y = 2.0
    p.rod((-0.36, y, -1.085), (-0.36, y, 1.105), 0.012, "wg_steel", 8, 0.0)
    folds = 8
    rows = []
    for j in range(8):
        v = j / 7
        rows.append([(-0.36 + (0.028 + 0.022 * v) * math.cos(math.tau * folds * i / 32), y - 0.02 - 1.62 * v, 0.62 + (0.46 + 0.02 * v) * i / 32) for i in range(33)])
    for flip in (False, True):
        for m, pick in (("wg_linen", (0, 1, 2, 4, 5)), ("wg_petrol2", (3, 6))):
            bm = bmesh.new()
            for j in pick:
                a, b = [bm.verts.new(q) for q in rows[j]], [bm.verts.new(q) for q in rows[j + 1]]
                for i in range(32):
                    f = (a[i], b[i], b[i + 1], a[i + 1])
                    bm.faces.new(f if flip else f[::-1])
            p.merge(bm, m)


def toilet(p):
    """Steht an der Wand z = 0, Vorderseite +z, 0,68 m tief."""
    m = "wg_enamel"
    p.loft([[(x, y, z + zz) for x, z in ring_xz(w, d, min(w, d) * 0.45)] for y, w, d, zz in ((0.0, 0.24, 0.44, 0.36), (0.06, 0.22, 0.40, 0.36), (0.22, 0.24, 0.42, 0.38), (0.36, 0.36, 0.48, 0.42), (0.40, 0.375, 0.50, 0.42))], m)
    blobby(p, (0, 0.418, 0.42), (0.40, 0.045, 0.52), "wg_pine", 0.75, 20, 6)
    soft(p, (0, 0.62, 0.11), (0.42, 0.42, 0.19), m, 0.03)
    soft(p, (0, 0.843, 0.11), (0.44, 0.035, 0.21), m, 0.012)
    p.cyl((0.0, 0.868, 0.11), 0.026, 0.02, "wg_brass", "y", seg=14, r=0.004)
    for i, (m2, a) in enumerate((("wg_red", 0.1), ("wg_blue", -0.15), ("wg_yellow", 0.05), ("wg_paper", 0.3))):
        soft(p, (0.12, 0.866 + 0.008 + i * 0.013, 0.105), (0.15, 0.012, 0.17) if i < 3 else (0.14, 0.012, 0.16), m2, 0.002, (0, a, 0))


def vanity(p):
    """Waschtisch an der Wand z = 0: Kommode, Schale, Spiegel, vier Zahnbürsten."""
    w, d = 0.72, 0.42
    soft(p, (0, 0.44, d / 2 - 0.005), (w - 0.03, 0.70, d - 0.03), "wg_oak", 0.01)
    soft(p, (0, 0.805, d / 2), (w, 0.035, d), "wg_oak", 0.008)
    for x in (-0.29, 0.29):
        for z in (0.06, 0.34):
            p.cyl((x, 0.05, z), 0.018, 0.1, "wg_walnut", "y", 0.024, 10, 0.0)
    for k in range(2):
        for s in (-1, 1):
            cabinet(p, -0.33 if s < 0 else 0.0, 0.0 if s < 0 else 0.33, 0.11 + k * 0.33, 0.11 + (k + 1) * 0.33, d - 0.022, "wg_oak", True)
    p.turned([(0.0, 0.0), (0.0, 0.08), (0.02, 0.10), (0.11, 0.175), (0.12, 0.18), (0.12, 0.168), (0.045, 0.1), (0.03, 0.0)], "wg_enamel", (0.03, 0.8225, 0.23), "y", 28)
    p.cyl((0.03, 0.8225 + 0.035, 0.23), 0.014, 0.012, "wg_brass", "y", seg=10, r=0.0)
    p.tube(smooth([(0.03, 0.82, 0.035), (0.03, 1.0, 0.035), (0.03, 1.04, 0.08), (0.03, 1.0, 0.14)], 5), 0.011, "wg_brass", 8)
    soft(p, (0.085, 0.86, 0.035), (0.06, 0.012, 0.014), "wg_brass", 0.004)
    p.turned([(0.0, 0.0), (0.0, 0.032), (0.09, 0.037), (0.09, 0.032), (0.02, 0.026), (0.02, 0.0)], "wg_petrol2", (-0.26, 0.8225, 0.16), "y", 14)
    for k, m in enumerate(("wg_red", "wg_yellow", "wg_blue", "wg_green")):
        a = k * PI / 2 + 0.5
        top = (-0.26 + 0.05 * math.cos(a), 1.0, 0.16 + 0.05 * math.sin(a))
        p.rod((-0.26 - 0.015 * math.cos(a), 0.845, 0.16 - 0.015 * math.sin(a)), top, 0.004, m, 6, 0.0)
        soft(p, (top[0], top[1] + 0.008, top[2]), (0.012, 0.03, 0.014), "wg_white", 0.003)
    soft(p, (-0.24, 0.832, 0.30), (0.09, 0.02, 0.055), "wg_pink", 0.008, (0, 0.4, 0))
    with p.placed(at(0, 1.50, 0.0)) as q:                                      # Spiegelschrank mit Birnen
        soft(q, (0, 0, 0.05), (0.66, 0.60, 0.085), "wg_oak", 0.01)
        q.plate(rect(0, -0.03, 0.59, 0.47), "mirror", 0.0, 0.0945, 0.01)


def washer(p):
    """Waschmaschine; Vorderseite +z bei 0,52. Obenauf der Wäscheberg."""
    soft(p, (0, 0.42, 0.265), (0.58, 0.82, 0.50), "wg_enamel", 0.02)
    with p.placed(at(0, 0.38, 0.515)) as q:
        q.torus((0, 0, 0.004), 0.165, 0.024, "wg_steel", "z", 30, 8)
        q.cyl((0, 0, 0.004), 0.155, 0.012, "wg_screen", "z", seg=30, r=0.0)
        for x, y, r, m in ((-0.05, -0.05, 0.075, "wg_quilt_a"), (0.05, -0.06, 0.07, "wg_quilt_c"), (0.0, 0.0, 0.06, "wg_quilt_b")):
            q.ink(circle(x, y, r, 14), m, 18 + (1 if m == "wg_quilt_b" else 0) + (2 if m == "wg_quilt_c" else 0))
        soft(q, (0.18, 0.0, 0.022), (0.03, 0.09, 0.02), "wg_steel", 0.006)
        soft(q, (0, 0.355, 0.004), (0.53, 0.085, 0.012), "wg_steel", 0.004)
        q.cyl((0.17, 0.355, 0.02), 0.03, 0.03, "wg_iron", "z", seg=16, r=0.004)
        for i in range(3):
            q.cyl((-0.02 + 0.045 * i, 0.355, 0.014), 0.011, 0.012, "wg_white", "z", seg=10, r=0.002)
        q.quads([(-0.17, 0.355, 0.12, 0.04)], "wg_screen", 0.0106)
        q.quads([(-0.19, 0.355, 0.012, 0.02), (-0.165, 0.355, 0.012, 0.02), (-0.14, 0.355, 0.012, 0.02)], "wg_led", 0.0112)
    p.turned([(0.0, 0.0), (0.0, 0.16), (0.16, 0.20), (0.175, 0.205), (0.17, 0.19), (0.03, 0.15), (0.03, 0.0)], "wg_card", (-0.02, 0.832, 0.26), "y", 22)
    rng = random.Random(4)
    for i, m in enumerate(("wg_quilt_a", "wg_linen", "wg_quilt_c", "wg_sofa", "wg_quilt_b", "wg_linen", "wg_quilt_d")):
        a = i * 2.4
        r = 0.02 + 0.014 * i if i else 0.0
        blobby(p, (-0.02 + r * math.cos(a), 0.99 + 0.012 * (6 - i), 0.26 + r * math.sin(a)), (0.21, 0.13, 0.18), m, 0.85, 12, 6,
               lambda v, k=i: Vector((v.x + 0.012 * math.sin(v.z * 40 + k), v.y + 0.012 * math.sin(v.x * 38 + k), v.z)), (rng.uniform(-0.3, 0.3), a, rng.uniform(-0.3, 0.3)))
    p.tube(smooth([(0.15, 1.02, 0.30), (0.215, 1.0, 0.34), (0.24, 0.87, 0.36), (0.235, 0.80, 0.385)], 4), 0.022, "wg_white", 8, 0.6)   # Socke


# --- Gästezimmer ------------------------------------------------------------------------------------------

def guest():
    p = Model("Guest")
    with set_down(p, -3.70, -4.78) as q:
        brass_bed(q)
    with set_down(p, -1.82, -4.78) as q:
        oak_bed(q)
    with set_down(p, -2.76, -4.78) as q:
        nightstand(q)
    with set_down(p, -3.63, -0.42, PI) as q:
        wardrobe(q)
    with set_down(p, -4.06, -1.87, UP) as q:
        suitcase(q)
    braided(p, -2.62, -1.88)
    with p.placed(at(-2.4, 0, -4.8)) as q:
        curtain(q, -0.6, 0.6, 2.42, 1.42, 0.085, "wg_linen", 0.27, "wg_walnut", 6)
    with p.placed(at(-4.3, 0, -2.6, UP)) as q:
        curtain(q, -0.6, 0.6, 2.42, 1.62, 0.085, "wg_linen", 0.27, "wg_walnut", 6)

    def sampler(q):                                                            # Kreuzstich: Herzen, Haus und Rand
        for i in range(17):
            for s in (-1, 1):
                q.ink(rect(-0.2 + 0.025 * i, s * 0.155, 0.012, 0.012), "wg_quilt_a" if i % 2 else "wg_quilt_d", 2)
        for x in (-0.13, 0.13):
            q.ink([(x - 0.022, -0.095), (x, -0.125), (x + 0.022, -0.095), (x + 0.012, -0.08), (x, -0.09), (x - 0.012, -0.08)], "wg_quilt_a", 2)
        q.ink([(-0.035, -0.13), (0.035, -0.13), (0.035, -0.09), (0.0, -0.06), (-0.035, -0.09)], "wg_quilt_c", 2)
    with p.placed(at(-4.3, 0, -3.95, UP)) as q:
        picture(q, 0, 1.72, 0.46, 0.36, "wg_walnut", sampler, "wg_linen")
    note("Guest", "sampler", (-4.2945, 1.765, -3.95), UP, 0.38, 0.16)
    with p.placed(at(-3.70, 1.82, -4.8)) as q:                                 # ovales Bild über dem Messingbett
        oval = [(0.15 * math.cos(a), 0.19 * math.sin(a)) for a in (math.tau * k / 28 for k in range(28))]
        q.plate([(x * 1.16, y * 1.13) for x, y in oval], "wg_brass", 0.0, 0.016)
        q.plate(oval, "wg_quilt_c", 0.0, 0.0175)
        q.ink(circle(0, -0.10, 0.075, 16), "wg_paper", 30)
        q.ink(circle(0, 0.02, 0.055, 18), "wg_skin", 31)
        q.ink([(0.075 * math.cos(a), 0.045 + 0.05 * math.sin(a)) for a in (math.pi * k / 10 for k in range(11))], "wg_walnut", 32)
    p.build(SOFT)


def mattress(p, w, l, y0, y1, sheet_="wg_linen"):
    """Matratze mit Laken; Kopf bei z = 0."""
    p.box((0, (y0 + y1) / 2, l / 2 + 0.03), (w, y1 - y0, l), sheet_, 0.05, (0, 0, 0), 3)


def quilt(colors, seed):
    rng = random.Random(seed)
    table = {}

    def pick(i, j):
        if (i, j) not in table:
            near = [table.get((i - 1, j)), table.get((i, j - 1))]
            table[i, j] = rng.choice([c for c in colors if c not in near])
        return table[i, j]
    return pick


def brass_bed(p):
    """Messingbett: Kopf an der Wand z = 0, 1,16 × 2,12 m, Matratze oben 0,52."""
    b = "wg_brass"
    for z, top in ((0.035, 1.10), (2.085, 0.72)):
        for x in (-0.555, 0.555):
            p.rod((x, 0.0, z), (x, top, z), 0.02, b, 12, 0.0)
            p.merge(lib.ball(0.034), b, Matrix.Translation((x, top + 0.022, z)))
        arc = [(-0.555 + 1.11 * i / 12, top - 0.06 + 0.10 * math.sin(PI * i / 12), z) for i in range(13)]
        p.tube(arc, 0.014, b, 10)
        p.rod((-0.555, 0.40, z), (0.555, 0.40, z), 0.013, b, 10, 0.0)
        for i in range(1, 6):
            x = -0.555 + 1.11 * i / 6
            p.rod((x, 0.40, z), (x, top - 0.06 + 0.10 * math.sin(PI * i / 6), z), 0.008, b, 8, 0.0)
    for s in (-1, 1):
        soft(p, (s * 0.545, 0.30, 1.06), (0.03, 0.10, 2.02), "wg_iron", 0.008)
    mattress(p, 1.07, 1.98, 0.28, 0.52)
    pillow(p, (0, 0.575, 0.34), (0.78, 0.2, 0.46), "wg_linen", (0.10, 0.03, 0))
    colors = ["wg_quilt_a", "wg_quilt_b", "wg_quilt_c", "wg_quilt_d", "wg_linen"]
    cover(p, -0.535, 0.535, 0.72, 2.03, 0.522, 0.26, quilt(colors, 5), 9, 9, 2, (True, True, True))


def oak_bed(p):
    """Doris' altes Holzbett mit Schnitzerei; unter dem Fenster, deshalb niedriges Kopfteil."""
    m = "wg_walnut"
    h.plate(p, [(-0.56, 0.0), (0.56, 0.0), (0.56, 0.74), (0.40, 0.80), (0.0, 0.83), (-0.40, 0.80), (-0.56, 0.74)], 0.02, 0.06, m, bevel=0.008)
    h.plate(p, [(-0.56, 0.0), (0.56, 0.0), (0.56, 0.50), (0.40, 0.56), (0.0, 0.59), (-0.40, 0.56), (-0.56, 0.50)], 2.06, 2.10, m, bevel=0.008)
    with p.placed(at(0, 0.34, 2.10)) as q:
        h.frame(q, -0.40, 0.40, -0.14, 0.12, [(0.0, 0.0), (0.0, 0.010), (0.02, 0.010), (0.028, 0.0)], m)
        for a in range(8):                                                     # geschnitzte Blüte
            q.plate(circle(0.05 * math.cos(a * PI / 4), 0.05 * math.sin(a * PI / 4), 0.022, 10), "wg_oak", 0.0, 0.008)
        q.plate(circle(0, 0, 0.026, 14), "wg_oak", 0.0, 0.012)
    for x in (-0.55, 0.55):
        for z in (0.04, 2.08):
            soft(p, (x, 0.30, z), (0.06, 0.60, 0.06), m, 0.01)
        soft(p, (x * 0.99, 0.31, 1.06), (0.028, 0.16, 2.0), m, 0.006)
    mattress(p, 1.05, 1.98, 0.30, 0.52)
    pillow(p, (0.02, 0.575, 0.34), (0.76, 0.2, 0.45), "wg_paper", (0.10, -0.05, 0))
    # Karierte Wolldecke, zurückgeschlagen: hier ist schon einer aufgestanden
    cover(p, -0.525, 0.525, 0.86, 2.02, 0.522, 0.22, lambda i, j: "wg_rug_c" if i % 3 == 2 or j % 3 == 2 else "wg_quilt_c", 13, 13, 4, (True, True, True))
    p.tube(smooth([(-0.60, 0.42, 0.86), (-0.54, 0.555, 0.86), (-0.25, 0.575, 0.83), (0.1, 0.572, 0.88), (0.5, 0.56, 0.84), (0.60, 0.44, 0.85)], 5), 0.045, "wg_quilt_c", 10, 0.7)


def nightstand(p):
    w, d, t = 0.5, 0.42, 0.52
    soft(p, (0, 0.29, d / 2), (w - 0.03, 0.40, d - 0.03), "wg_walnut", 0.008)
    soft(p, (0, t - 0.014, d / 2), (w, 0.028, d), "wg_walnut", 0.007)
    for x in (-0.2, 0.2):
        for z in (0.05, 0.36):
            p.cyl((x, 0.05, z), 0.014, 0.1, "wg_walnut", "y", 0.02, 8, 0.0)
    cabinet(p, -0.23, 0.23, 0.30, 0.48, d - 0.015, "wg_walnut", True)
    cabinet(p, -0.23, 0.23, 0.10, 0.30, d - 0.015, "wg_walnut", True)
    h.plate(p, [(0.15 * (1 + 0.07 * math.cos(12 * a)) * math.cos(a), d / 2 + 0.15 * (1 + 0.07 * math.cos(12 * a)) * math.sin(a)) for a in (math.tau * k / 48 for k in range(48))], t, t + 0.002, "wg_linen", 0.0, "xz")
    # Fuß der Nachttischlampe (Schirm: LampGuest), Wecker, Buch, Glas mit Gebiss
    p.turned([(0.0, 0.0), (0.0, 0.06), (0.015, 0.06), (0.03, 0.02), (0.08, 0.035), (0.14, 0.045), (0.19, 0.015), (0.24, 0.01)], "wg_petrol2", (0.0, t + 0.002, 0.15), "y", 18)
    with p.placed(at(-0.16, t, 0.29, 0.3)) as q:
        q.cyl((0, 0.055, 0), 0.045, 0.045, "wg_red", "z", seg=20, r=0.008)
        q.cyl((0, 0.055, 0.0225), 0.037, 0.004, "wg_paper", "z", seg=20, r=0.0)
        q.quads([(0, 0.066, 0.004, 0.024), (0.008, 0.055, 0.02, 0.004)], "wg_black", 0.0252)
        for s in (-1, 1):
            q.merge(lib.ball(0.018), "wg_brass", Matrix.Translation((s * 0.028, 0.104, 0)) @ Matrix.Diagonal(Vector((1, 0.7, 1, 1))))
            q.rod((s * 0.022, 0.02, 0), (s * 0.034, 0.0, 0), 0.005, "wg_brass", 6, 0.0)
    soft(p, (0.15, t + 0.012, 0.29), (0.12, 0.024, 0.17), "wg_rug_a", 0.003, (0, -0.25, 0))
    p.turned([(0.0, 0.0), (0.0, 0.026), (0.08, 0.030), (0.08, 0.027), (0.05, 0.025), (0.05, 0.0)], "wg_sky", (0.17, t, 0.10), "y", 14)
    blobby(p, (0.17, t + 0.066, 0.10), (0.04, 0.022, 0.032), "wg_pink", 0.9, 10, 6)
    p.quads([(0.17 - 0.012 + 0.006 * i, t + 0.066, 0.005, 0.009) for i in range(5)], "wg_white", 0.1172)


def wardrobe(p):
    """Bauernschrank an der Wand z = 0, 1,3 × 0,58 m; bemalt, oben die Koffer."""
    w, d, t = 1.3, 0.58, 2.05
    m = "wg_cabinet"
    soft(p, (0, 0.05, d / 2), (w - 0.04, 0.10, d - 0.03), "wg_walnut", 0.006)
    soft(p, (0, t / 2 + 0.02, d / 2 - 0.01), (w - 0.04, t - 0.14, d - 0.04), m, 0.010)
    h.plate(p, [(0.0, t - 0.09), (d - 0.02, t - 0.09), (d + 0.0, t - 0.05), (d + 0.0, t), (0.0, t)], -w / 2, w / 2, "wg_walnut", 0.0, "zy", 0.006)
    for s in (-1, 1):
        with p.placed(at(s * 0.305, 1.0, d - 0.03)) as q:
            soft(q, (0, 0.02, 0.010), (0.585, 1.78, 0.02), m, 0.005)
            for y0, y1 in ((-0.80, -0.12), (0.0, 0.84)):
                h.frame(q, -0.21, 0.21, y0, y1, [(0.0, 0.0201), (0.0, 0.030), (0.014, 0.030), (0.024, 0.0201)], "wg_rug_b")
            for k, (y, r) in enumerate(((0.42, 0.062), (0.60, 0.045), (0.24, 0.045), (-0.46, 0.062))):   # Bauernmalerei
                q.ink([(r * (0.7 + 0.3 * math.cos(6 * a)) * math.cos(a), y + r * (0.7 + 0.3 * math.cos(6 * a)) * math.sin(a)) for a in (math.tau * i / 36 for i in range(36))], "wg_quilt_a" if k % 2 == 0 else "wg_linen", 35)
                q.ink(circle(0, y, r * 0.3, 12), "wg_quilt_b", 36)
                for e in (-1, 1):
                    q.ink([(e * r * 0.9, y - r * 0.7), (e * r * 1.9, y - r * 0.5), (e * r * 2.3, y + r * 0.2), (e * r * 1.5, y - r * 0.1)], "wg_quilt_d", 35)
            q.turned([(0.0, 0.008), (0.012, 0.007), (0.02, 0.016), (0.03, 0.014), (0.034, 0.0)], "wg_brass", (-s * 0.262, -0.06, 0.02), "z", 12)
    pad(p, (0.022, 0.62, d + 0.002), (0.075, 0.18, 0.02), "wg_quilt_a", 0.009, (0, 0, 0.12))    # Ärmel klemmt in der Tür
    for x, y, s, c, a in ((-0.24, 0.10, (0.62, 0.19, 0.40), "wg_terra", 0.04), (-0.20, 0.27, (0.48, 0.14, 0.34), "wg_rug_c", -0.08)):
        with p.placed(at(x, t + y - 0.004, d / 2, a)) as q:
            soft(q, (0, 0, 0), s, c, 0.02)
            for e in (-1, 1):
                soft(q, (e * s[0] * 0.32, 0, 0), (0.03, s[1] + 0.006, s[2] + 0.006), "wg_walnut", 0.004)
            q.tube([(-0.05, 0.0, s[2] / 2), (-0.045, 0.0, s[2] / 2 + 0.03), (0.045, 0.0, s[2] / 2 + 0.03), (0.05, 0.0, s[2] / 2)], 0.008, "wg_walnut", 6)
    p.cyl((0.36, t + 0.075, d / 2), 0.17, 0.15, "wg_quilt_d", "y", seg=26, r=0.008)
    p.cyl((0.36, t + 0.155, d / 2), 0.178, 0.04, "wg_linen", "y", seg=26, r=0.008)


def suitcase(p):
    """Offener Koffer auf einem Klappbock: der Gast ist nie richtig eingezogen."""
    for z in (-0.12, 0.12):
        p.rod((-0.27, 0.0, z), (0.27, 0.27, z), 0.011, "wg_oak", 8, 0.003)
        p.rod((0.27, 0.0, z * 0.85), (-0.27, 0.27, z * 0.85), 0.011, "wg_oak", 8, 0.003)
    for x in (-0.27, 0.27):
        p.rod((x, 0.27, -0.14), (x, 0.27, 0.14), 0.010, "wg_oak", 8, 0.003)
    m = "wg_petrol"
    soft(p, (0, 0.287, 0), (0.64, 0.014, 0.38), m, 0.004)
    for s in (-1, 1):
        soft(p, (s * 0.313, 0.34, 0), (0.014, 0.12, 0.38), m, 0.004)
        soft(p, (0, 0.34, s * 0.183), (0.64, 0.12, 0.014), m, 0.004)
    with p.placed(at(0, 0.395, -0.185, 0, -0.10)) as q:                        # Deckel lehnt an der Wand
        soft(q, (0, 0.18, -0.02), (0.64, 0.36, 0.014), m, 0.004)
        for s in (-1, 1):
            soft(q, (s * 0.313, 0.18, 0.02), (0.014, 0.36, 0.07), m, 0.004)
        soft(q, (0, 0.353, 0.02), (0.64, 0.014, 0.07), m, 0.004)
        q.plate(rect(0, 0.18, 0.56, 0.02), "wg_rug_b", -0.014, -0.006)
    for x, z, c, s in ((-0.17, 0.0, "wg_quilt_b", (0.24, 0.10, 0.31)), (0.08, -0.04, "wg_linen", (0.23, 0.12, 0.25)), (0.22, 0.05, "wg_quilt_a", (0.16, 0.10, 0.24)), (0.05, 0.11, "wg_quilt_c", (0.2, 0.09, 0.12))):
        pad(p, (x, 0.345, z), s, c, 0.035)
    p.tube(smooth([(-0.05, 0.40, 0.14), (-0.02, 0.42, 0.20), (0.0, 0.33, 0.215), (0.02, 0.2, 0.205)], 4), 0.024, "wg_quilt_d", 8, 0.5)


def braided(p, x, z):
    """Runder Flickenteppich, spiralig geflochten."""
    mats = ["wg_quilt_a", "wg_linen", "wg_quilt_c", "wg_rug_b", "wg_quilt_d", "wg_linen", "wg_rug_a"]
    for i in range(7):
        r = 0.62 - i * 0.088
        pts = [(x + r * 1.25 * math.cos(a), z + r * 0.86 * math.sin(a)) for a in (math.tau * k / 40 for k in range(40))]
        h.plate(p, pts, FLOOR - 0.002, FLOOR + 0.007 + i * 0.0007, mats[i], 0.0, "xz", 0.003 if i == 0 else 0.0)


# --- Kinderzimmer --------------------------------------------------------------------------------------------

def kids():
    p = Model("Kids")
    with set_down(p, 1.82, -4.78) as q:
        pallet_bed(q)
    with set_down(p, 3.69, -4.78) as q:
        car_bed(q)
    with set_down(p, 2.74, -4.78) as q:
        fruit_crate(q)
    with set_down(p, 3.5, -1.02, PI) as q:
        toy_shelf(q)
    play_mat(p, 2.62, -1.98, 1.9, 0.86)
    with p.placed(at(2.4, 0, -4.8)) as q:
        curtain(q, -0.6, 0.6, 2.42, 1.42, 0.085, "wg_quilt_b", 0.27, "wg_pine", 6)
    # Poster: Mondrakete und der Umriss einer Grafikkarte
    with p.placed(at(4.3, 1.72, -3.0, DOWN, 0, 0.02)) as q:
        q.plate(rect(0, 0, 0.52, 0.70), "wg_rug_c", 0.0, 0.002)
        q.ink(circle(0.13, 0.21, 0.085, 22), "wg_linen", 5)
        for x, y, r in ((0.10, 0.23, 0.016), (0.16, 0.19, 0.022), (0.14, 0.255, 0.012)):
            q.ink(circle(x, y, r, 12), "wg_rug_b", 6)
        with q.placed(at(-0.05, -0.05, 0.0, 0, 0, -0.35)) as r:
            r.ink([(-0.055, -0.14), (0.055, -0.14), (0.06, 0.06), (0.0, 0.19), (-0.06, 0.06)], "wg_paper", 6)
            for s in (-1, 1):
                r.ink([(s * 0.05, -0.14), (s * 0.11, -0.17), (s * 0.052, -0.02)], "wg_red", 7)
            r.ink(circle(0, 0.03, 0.028, 16), "wg_petrol2", 7)
            r.ink([(-0.04, -0.145), (0.04, -0.145), (0.0, -0.25)], "wg_orange", 6)
        for x, y in ((-0.24, 0.33), (0.24, 0.33), (-0.24, -0.33), (0.24, -0.33)):
            q.ink(rect(x, y, 0.07, 0.03), "wg_rug_b", 8)
    note("Kids", "moon", (4.2965, 1.435, -3.0), DOWN, 0.46, 0.09)
    with p.placed(at(1.22, 0, -4.05, UP)) as q:                                # Basketballkorb aus Doris' Sieb
        q.plate(rect(0, 1.78, 0.42, 0.30), "wg_paper", 0.0, 0.016, 0.02)
        q.ink(rect(0, 1.76, 0.16, 0.12), "wg_red", 28)
        q.ink(rect(0, 1.76, 0.13, 0.09), "wg_paper", 29)
        q.torus((0, 1.70, 0.12), 0.10, 0.007, "wg_orange", "y", 20, 6)
        for k in range(8):
            a = math.tau * k / 8
            q.rod((0.10 * math.cos(a), 1.70, 0.12 + 0.10 * math.sin(a)), (0.06 * math.cos(a + 0.4), 1.55, 0.12 + 0.06 * math.sin(a + 0.4)), 0.003, "wg_white", 5, 0.0)
    # Messlatte am Türrahmen: Timmy wuchs, dann zog er aus
    with p.placed(at(1.22, FLOOR, -1.08, UP)) as q:
        soft(q, (0, 0.85, 0.006), (0.07, 1.5, 0.012), "wg_pine", 0.003)
        q.quads([(0.012, 0.2 + 0.1 * i, 0.04 if i % 5 == 0 else 0.022, 0.006) for i in range(14)], "wg_black", 0.0126)
        q.quads([(-0.012, y, 0.05, 0.008) for y in (0.72, 0.84, 0.93, 1.08, 1.31)], "wg_red", 0.0128)
    note("Kids", "desk", (4.0, 1.16, -1.0225), PI, 0.17, 0.14)
    with p.placed(at(4.0, 1.16, -1.02, PI, 0, 0.05)) as q:
        q.plate(rect(0, 0, 0.19, 0.17), "wg_yellow", 0.0, 0.002)
    # Leuchtsterne an der Decke und Flugzeug an der Schnur
    rng = random.Random(77)
    with p.on("-y", (0, CEIL - 0.0008, 0)) as q:
        for _ in range(34):
            x, z, r = rng.uniform(1.4, 4.1), rng.uniform(-4.6, -1.2), rng.uniform(0.022, 0.05)
            q.ink([(x + r * (1.0 if k % 2 == 0 else 0.42) * math.cos(math.pi * k / 5), z + r * (1.0 if k % 2 == 0 else 0.42) * math.sin(math.pi * k / 5)) for k in range(10)], "wg_star", 1)
    with p.placed(at(3.70, 2.16, -2.05, 0.7, 0.12, 0.2)) as q:
        blobby(q, (0, 0, 0), (0.09, 0.09, 0.42), "wg_red", 0.9, 12, 10)
        soft(q, (0, 0.035, 0.04), (0.62, 0.012, 0.11), "wg_yellow", 0.004)
        soft(q, (0, 0.03, -0.18), (0.22, 0.01, 0.06), "wg_yellow", 0.003)
        soft(q, (0, 0.08, -0.18), (0.01, 0.10, 0.06), "wg_yellow", 0.003)
        q.cyl((0, 0, 0.215), 0.014, 0.03, "wg_black", "z", seg=10, r=0.0)
        soft(q, (0, 0, 0.225), (0.17, 0.02, 0.006), "wg_pine", 0.002, (0, 0, 0.6))
    p.rod((3.70, 2.2, -2.05), (3.70, CEIL, -2.05), 0.0015, "wg_white", 5, 0.0)
    p.build(SOFT)


def pallet_bed(p):
    """Gründerbett: Europaletten, Matratze, Schlafsack. Kopf an der Wand z = 0."""
    for k in range(2):
        y = k * 0.075
        for i in range(12):
            soft(p, (0, y + 0.062, 0.075 + i * 0.178), (1.14, 0.020, 0.13), "wg_pine", 0.003)
        for x in (-0.52, 0.0, 0.52):
            soft(p, (x, y + 0.026, 1.05), (0.09, 0.05, 2.08), "wg_pine", 0.003)
    mattress(p, 1.06, 2.0, 0.146, 0.32, "wg_paper")
    pillow(p, (-0.05, 0.375, 0.32), (0.66, 0.2, 0.42), "wg_quilt_d", (0.10, 0.12, 0))
    # Schlafsack, halb offen
    cover(p, -0.45, 0.47, 0.66, 2.00, 0.322, 0.10, lambda i, j: "wg_quilt_a" if j % 2 else "wg_sofa", 6, 10, 9, (True, True, False), 0.03)
    p.tube(smooth([(-0.50, 0.345, 0.68), (-0.2, 0.385, 0.64), (0.15, 0.40, 0.72), (0.46, 0.375, 0.62), (0.51, 0.34, 0.66)], 5), 0.04, "wg_quilt_b", 10, 0.8)
    with p.placed(at(0.30, 0.0, 2.19, 0.4)) as q:                              # Turnschuh neben dem Bett
        slipper(q, "wg_white", "wg_red")


def car_bed(p):
    """Rennwagenbett Nr. 42: Kopf an der Wand z = 0, Motorhaube am Fußende."""
    m = "wg_red"
    side = [(0.02, 0.10), (0.02, 0.62), (0.18, 0.70), (0.42, 0.66), (0.62, 0.52), (1.20, 0.48), (1.62, 0.46), (2.02, 0.38), (2.21, 0.28), (2.23, 0.14), (2.16, 0.08), (0.10, 0.08)]
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.585, s * 0.545))
        h.plate(p, side, x0, x1, m, 0.05, "zy", 0.008)
    h.plate(p, [(-0.55, 0.10), (0.55, 0.10), (0.55, 0.62), (0.42, 0.74), (-0.42, 0.74), (-0.55, 0.62)], 0.02, 0.06, m, 0.04, "xy", 0.008)
    # Haube und Stoßstange vor dem Fußende
    p.loft([[(x, y, z) for x, y in ((-0.545, 0.12), (0.545, 0.12), (0.545, yy), (0.3, yy + 0.02), (-0.3, yy + 0.02), (-0.545, yy))] for z, yy in ((2.035, 0.40), (2.12, 0.36), (2.20, 0.28), (2.225, 0.20))], m)
    pad(p, (0, 0.13, 2.215), (1.10, 0.075, 0.045), "wg_white", 0.02)
    for s in (-1, 1):
        with p.placed(at(s * 0.40, 0.285, 2.195, 0, -0.35)) as q:
            q.cyl((0, 0, 0.012), 0.062, 0.03, "wg_white", "z", seg=20, r=0.006)
            q.cyl((0, 0, 0.026), 0.048, 0.008, "wg_star", "z", seg=20, r=0.003)
    soft(p, (0, 0.215, 2.222), (0.42, 0.012, 0.012), "wg_black", 0.003)
    # Streifen auf der Haube
    with p.placed(at(0, 0.0, 0.0)) as q:
        for x in (-0.09, 0.09):
            q.loft([[(x - 0.05, yy + 0.0215, z), (x + 0.05, yy + 0.0215, z), (x + 0.05, yy + 0.010, z), (x - 0.05, yy + 0.010, z)] for z, yy in ((2.037, 0.40), (2.121, 0.3605), (2.2015, 0.2805))], "wg_white")
    for z in (0.44, 1.80):                                                     # Räder
        p.cyl((-0.60, 0.185, z), 0.18, 0.05, "wg_black", "x", seg=26, r=0.012)      # nur links, rechts steht die Wand
        p.cyl((-0.624, 0.185, z), 0.10, 0.012, "wg_white", "x", seg=22, r=0.004)
        p.cyl((-0.632, 0.185, z), 0.03, 0.012, "wg_yellow", "x", seg=14, r=0.003)
    with p.placed(at(-0.5852, 0.385, 1.10, DOWN)) as q:                        # Startnummer, Seite zum Zimmer
        q.ink(circle(0, -0.02, 0.125, 26), "wg_white", 2)
        q.ink(rect(0.55, -0.12, 0.5, 0.035), "wg_white", 2)
        q.ink(rect(-0.52, -0.12, 0.42, 0.035), "wg_white", 2)
    note("Kids", "number", (3.69 - 0.5872, FLOOR + 0.365, -4.78 + 1.10), DOWN, 0.15, 0.15)
    # Heckflügel über dem Kopfkissen
    for x in (-0.36, 0.36):
        soft(p, (x, 0.80, 0.05), (0.03, 0.20, 0.05), "wg_black", 0.006)
    h.plate(p, [(0.0, 0.89), (0.20, 0.915), (0.20, 0.935), (0.0, 0.92)], -0.56, 0.56, m, 0.0, "zy", 0.004)
    for x in (-0.57, 0.57):
        soft(p, (x, 0.905, 0.10), (0.02, 0.10, 0.22), "wg_white", 0.006)
    mattress(p, 1.07, 1.98, 0.20, 0.46)
    pillow(p, (0, 0.515, 0.36), (0.72, 0.19, 0.44), "wg_quilt_b", (0.10, -0.06, 0))
    cover(p, -0.525, 0.525, 0.72, 2.02, 0.462, 0.0, lambda i, j: "wg_quilt_c" if (i + j) % 2 else "wg_linen", 8, 10, 13, (False, False, False), 0.028)
    blobby(p, (0.33, 0.575, 0.62), (0.15, 0.17, 0.13), "wg_card", 0.95, 12, 8)      # Teddy schläft mit
    blobby(p, (0.33, 0.70, 0.635), (0.13, 0.12, 0.115), "wg_card", 0.95, 12, 8)
    for s in (-1, 1):
        p.merge(lib.ball(0.027), "wg_card", Matrix.Translation((0.33 + s * 0.05, 0.752, 0.63)))
        p.merge(lib.ball(0.007), "wg_black", Matrix.Translation((0.33 + s * 0.024, 0.715, 0.692)))
        blobby(p, (0.33 + s * 0.06, 0.53, 0.70), (0.06, 0.06, 0.11), "wg_card", 0.95, 8, 6)


def fruit_crate(p):
    """Obstkiste als Nachttisch, mit Lavalampe (LampKids) und Ladegeräten."""
    w, d, t = 0.46, 0.42, 0.42
    for s in (-1, 1):
        for y in (0.06, 0.18, 0.30):
            soft(p, (s * (w / 2 - 0.007), y + 0.01, d / 2), (0.014, 0.10, d - 0.03), "wg_pine", 0.003)
    for y in (0.012, t - 0.012):
        soft(p, (0, y, d / 2), (w, 0.022, d), "wg_pine", 0.004)
    h.quad(p, -w / 2 + 0.01, w / 2 - 0.01, 0.02, t - 0.02, 0.016, "wg_walnut")
    book_row(p, -0.20, 0.03, 0.024, d - 0.05, 51, (0.2, 0.29), 0.2)
    pad(p, (0.12, 0.075, d / 2 + 0.05), (0.15, 0.10, 0.2), "wg_orange", 0.03)
    p.turned([(0.0, 0.0), (0.0, 0.055), (0.07, 0.03), (0.08, 0.034)], "wg_steel", (-0.10, t, 0.16), "y", 18)
    p.turned([(0.27, 0.03), (0.28, 0.034), (0.33, 0.014), (0.335, 0.0)], "wg_steel", (-0.10, t, 0.16), "y", 18)
    soft(p, (0.09, t + 0.006, 0.24), (0.08, 0.012, 0.155), "wg_black", 0.004, (0, 0.4, 0))
    p.tube(smooth([(0.06, t + 0.006, 0.31), (0.03, t + 0.005, 0.38), (0.06, t - 0.02, 0.43), (0.08, 0.2, 0.432), (0.05, 0.01, 0.45)], 5), 0.004, "wg_white", 6)
    mug(p, (0.13, t, 0.09), "wg_green", 0.4)


def toy_shelf(p):
    """Spielzeugregal an der Wand z = 0, 1,5 m breit; wird nicht angefasst, sagt Doris."""
    w, d, t = 1.5, 0.34, 0.85
    soft(p, (0, t - 0.014, d / 2), (w, 0.028, d), "wg_pine", 0.006)
    for y in (0.05, 0.44):
        soft(p, (0, y, d / 2), (w - 0.03, 0.024, d - 0.02), "wg_pine", 0.004)
    for x in (-w / 2 + 0.013, -0.25, 0.25, w / 2 - 0.013):
        soft(p, (x, t / 2 - 0.01, d / 2), (0.024, t - 0.03, d - 0.02), "wg_pine", 0.004)
    h.quad(p, -w / 2 + 0.02, w / 2 - 0.02, 0.06, t - 0.03, 0.012, "wg_sky")
    for i, (x, y, m) in enumerate(((-0.49, 0.064, "wg_red"), (0.0, 0.064, "wg_blue"), (0.49, 0.064, "wg_yellow"), (0.49, 0.454, "wg_green"))):
        soft(p, (x, y + 0.135, d / 2 + 0.005), (0.43, 0.27, d - 0.05), m, 0.02)
        soft(p, (x, y + 0.20, d - 0.014), (0.11, 0.035, 0.012), "wg_white", 0.010)
    for x, y, z, m in ((-0.56, 0.36, 0.17, "wg_yellow"), (-0.46, 0.355, 0.2, "wg_green"), (-0.38, 0.36, 0.15, "wg_blue"), (0.05, 0.36, 0.18, "wg_orange")):
        p.merge(lib.ball(0.055), m, Matrix.Translation((x, y, z)))
    book_row(p, -0.72, -0.44, 0.452, d - 0.04, 61, (0.2, 0.32), 0.22, True, ["wg_red", "wg_yellow", "wg_blue", "wg_green", "wg_orange", "wg_paper"])
    with p.placed(at(-0.35, 0.452, d / 2 + 0.03, 0.2)) as q:                   # Roboter
        soft(q, (0, 0.125, 0), (0.11, 0.12, 0.08), "wg_steel", 0.008)
        soft(q, (0, 0.225, 0), (0.085, 0.07, 0.07), "wg_steel", 0.008)
        for s in (-1, 1):
            soft(q, (s * 0.03, 0.035, 0), (0.035, 0.07, 0.05), "wg_iron", 0.005)
            q.rod((s * 0.06, 0.165, 0), (s * 0.085, 0.08, 0.03), 0.011, "wg_iron", 8, 0.003)
            q.cyl((s * 0.02, 0.23, 0.036), 0.012, 0.008, "wg_star", "z", seg=10, r=0.0)
        q.quads([(0, 0.13, 0.06, 0.05)], "wg_red", 0.0405)
        q.rod((0, 0.26, 0), (0, 0.30, 0), 0.003, "wg_steel", 6, 0.0)
        q.merge(lib.ball(0.009), "wg_red", Matrix.Translation((0, 0.303, 0)))
    for i, (x, y, m) in enumerate(((-0.14, 0, "wg_red"), (-0.06, 0, "wg_blue"), (0.02, 0, "wg_yellow"), (-0.10, 1, "wg_green"), (-0.02, 1, "wg_orange"), (-0.06, 2, "wg_red"))):
        soft(p, (x, 0.452 + 0.037 + y * 0.074, d / 2 + 0.03), (0.072, 0.073, 0.072), m, 0.006, (0, 0.1 * (i % 3 - 1), 0))   # Bauklötze
    # Obendrauf: die Rakete (nicht anfassen!), Globus, Dinosaurier
    with p.placed(at(-0.50, t, d / 2, 0.3)) as q:
        q.turned([(0.05, 0.0), (0.05, 0.04), (0.10, 0.06), (0.26, 0.062), (0.36, 0.045), (0.44, 0.012), (0.46, 0.0)], "wg_white", (0, 0, 0), "y", 20)
        q.turned([(0.355, 0.047), (0.36, 0.0475), (0.44, 0.0145), (0.465, 0.0)], "wg_red", (0, 0, 0), "y", 20)
        kit.round_y(q, [(0.14, 0.0632), (0.17, 0.0634)], "wg_red", (0, 0, 0), 20)
        q.cyl((0, 0.25, 0.058), 0.024, 0.014, "wg_petrol2", "z", seg=16, r=0.004)
        for k in range(3):
            with q.placed(at(0, 0, 0, k * math.tau / 3 + 0.5)) as r:
                h.plate(r, [(0.045, 0.06), (0.05, 0.17), (0.115, 0.05), (0.12, 0.0), (0.10, 0.0)], -0.006, 0.006, "wg_red", 0.0, "xy", 0.002)
    with p.placed(at(0.02, t, d / 2)) as q:
        q.turned([(0.0, 0.0), (0.0, 0.06), (0.015, 0.055), (0.03, 0.01), (0.06, 0.008)], "wg_oak", (0, 0, 0), "y", 18)
        q.torus((0, 0.17, 0), 0.118, 0.005, "wg_brass", "z", 28, 6)
        q.merge(lib.ball(0.105), "wg_blue", Matrix.Translation((0, 0.17, 0)))
        for x, y, z, s in ((0.03, 0.20, 0.075, (0.09, 0.075, 0.05)), (-0.055, 0.15, 0.065, (0.06, 0.09, 0.05)), (0.06, 0.12, 0.055, (0.05, 0.05, 0.05))):
            blobby(q, (x, y, z), s, "wg_green", 1.0, 10, 6)
    with p.placed(at(0.30, t, d / 2 + 0.01, 0.5)) as q:
        blobby(q, (0, 0.08, 0), (0.09, 0.10, 0.17), "wg_green", 0.95, 12, 8)
        q.tube(smooth([(0, 0.09, 0.05), (0, 0.15, 0.10), (0, 0.22, 0.10), (0, 0.23, 0.14)], 4), 0.022, "wg_green", 8)
        q.tube(smooth([(0, 0.08, -0.06), (0, 0.06, -0.13), (0, 0.09, -0.19)], 4), 0.016, "wg_green", 8)
        for x in (-0.028, 0.028):
            for z in (-0.045, 0.045):
                q.cyl((x, 0.025, z), 0.017, 0.05, "wg_green", "y", seg=8, r=0.003)


def play_mat(p, x, z, w, d):
    """Straßenteppich: Timmys Fassung vom Tal, mit der Garage mittendrin."""
    y = FLOOR + 0.008
    h.plate(p, lib.rounded(tech.rect(x, z, w, d), 0.05, 3), FLOOR - 0.002, y, "wg_quilt_d", 0.0, "xz", 0.003)
    with p.on("+y", (x, y, z)) as q:
        road = [(-0.80, -0.27), (-0.80, 0.27), (0.80, 0.27), (0.80, -0.27)]
        q.ink(lib.rounded(rect(0, 0, 1.66, 0.62), 0.14, 4), "wg_iron", 1)
        q.ink(lib.rounded(rect(0, 0, 1.40, 0.36), 0.08, 4), "wg_quilt_d", 2)
        q.ink(rect(-0.18, 0, 0.13, 0.40), "wg_iron", 3)
        for i in range(11):
            for s in (-1, 1):
                q.ink(rect(-0.65 + 0.13 * i, s * 0.245, 0.055, 0.012), "wg_paper", 4)
        for i in range(4):
            q.ink(rect(-0.18, -0.12 + 0.08 * i, 0.012, 0.04), "wg_paper", 4)
        for cx, cy, s, a, b in ((0.18, 0.04, 0.09, "wg_quilt_a", "wg_paper"), (-0.45, 0.03, 0.10, "wg_quilt_b", "wg_rug_a"), (0.48, -0.03, 0.085, "wg_paper", "wg_quilt_c")):
            q.ink(rect(cx, cy, s * 1.5, s), b, 4)
            q.ink([(cx - s * 0.9, cy + s * 0.5), (cx + s * 0.9, cy + s * 0.5), (cx, cy + s * 1.15)], a, 5)
            q.ink(rect(cx, cy - s * 0.22, s * 0.35, s * 0.55), a, 5)
        q.ink([(0.32 + 0.07 * math.cos(a) * (1 + 0.2 * math.sin(3 * a)), -0.10 + 0.05 * math.sin(a)) for a in (math.tau * k / 20 for k in range(20))], "wg_petrol2", 3)
    for dx, dz, a, m in ((-0.55, 0.245, 0.0, "wg_red"), (0.30, -0.25, PI, "wg_yellow"), (-0.18, 0.02, UP, "wg_blue")):
        with p.placed(at(x + dx, y + 0.002, z + dz, a)) as q:                  # Spielzeugautos (Fahrtrichtung x)
            soft(q, (0, 0.022, 0), (0.10, 0.022, 0.048), m, 0.006)
            soft(q, (-0.008, 0.042, 0), (0.052, 0.022, 0.040), m, 0.007)
            for wx in (-0.03, 0.03):
                for wz in (-0.024, 0.024):
                    q.cyl((wx, 0.012, wz), 0.012, 0.010, "wg_black", "z", seg=10, r=0.0)


# --- Lampen ------------------------------------------------------------------------------------------------

def lamps():
    """Leuchtkörper je Zimmer als eigene Teile; „wg_shade“ wird im Spiel hell oder dunkel."""
    g = "wg_shade"
    # Flur: Glaskugel an der Messingstange
    p = Model("LampHall")
    rosette(p, 0.0, 1.2)
    p.rod((0, CEIL - 0.02, 1.2), (0, 2.33, 1.2), 0.008, "wg_brass", 8, 0.0)
    p.turned([(0.0, 0.05), (0.035, 0.045), (0.05, 0.012)], "wg_brass", (0, 2.31, 1.2), "y", 18)
    p.merge(lib.ball(0.125), g, Matrix.Translation((0, 2.20, 1.2)))
    p.build(SOFT)
    # Wohnzimmer: Reispapierballon und der Schirm der Stehlampe
    p = Model("LampLiving")
    x, z = -2.76, 2.2 - 0.62
    rosette(p, x, z)
    p.rod((x, CEIL - 0.02, z), (x, 2.36, z), 0.004, "wg_black", 6, 0.0)
    prof = []
    for k in range(25):
        a = PI * k / 24
        prof.append((-0.235 * math.cos(a), max(0.03, 0.27 * math.sin(a) * (1.0 + 0.012 * (1 if k % 2 else -1)))))
    p.turned(prof, g, (x, 2.14, z), "y", 26)
    p.turned([(1.34, 0.19), (1.62, 0.115), (1.62, 0.108), (1.34, 0.182)], g, (-4.02, FLOOR, 4.45), "y", 26)
    for k in range(26):                                                        # Fransen
        a = math.tau * k / 26
        p.rod((-4.02 + 0.187 * math.cos(a), FLOOR + 1.342, 4.45 + 0.187 * math.sin(a)), (-4.02 + 0.187 * math.cos(a), FLOOR + 1.30, 4.45 + 0.187 * math.sin(a)), 0.004, "wg_rug_b", 4, 0.0)
    p.build(SOFT)
    # Küche: Emailleschirm
    p = Model("LampKitchen")
    x, z = 2.55, 2.95
    rosette(p, x, z)
    p.rod((x, CEIL - 0.02, z), (x, 2.30, z), 0.005, "wg_black", 6, 0.0)
    p.turned([(0.0, 0.20), (0.012, 0.205), (0.06, 0.15), (0.11, 0.06), (0.15, 0.035), (0.17, 0.0)], "wg_red", (x, 2.14, z), "y", 26)
    inner = Model("tmp")
    inner.turned([(0.10, 0.0), (0.096, 0.05), (0.05, 0.14), (0.001, 0.198)], g, (0, 0, 0), "y", 26)
    bmesh.ops.reverse_faces(inner.bm, faces=[f for f in inner.bm.faces if f.normal.y > 0])
    p.merge(inner.bm, None, Matrix.Translation((x, 2.14, z)))
    p.merge(lib.ball(0.05), g, Matrix.Translation((x, 2.17, z)))
    p.build(SOFT)
    # Bad: Deckenschale und Birnen am Spiegel
    p = Model("LampBath")
    p.turned([(-0.085, 0.0), (-0.075, 0.09), (-0.04, 0.15), (-0.012, 0.16)], g, (2.35, CEIL, 0.2), "y", 26)
    p.turned([(-0.016, 0.158), (-0.016, 0.175), (0.0, 0.175)], "wg_brass", (2.35, CEIL, 0.2), "y", 26)
    for i in range(4):
        p.merge(lib.ball(0.024), g, Matrix.Translation((2.31 - 0.21 + 0.14 * i, FLOOR + 1.755, 1.3 - 0.105)))
    p.build(SOFT)
    # Gästezimmer: Stoffschirm mit Fransen und Nachttischlampe
    p = Model("LampGuest")
    x, z = -2.76, -2.4
    rosette(p, x, z)
    p.rod((x, CEIL - 0.02, z), (x, 2.36, z), 0.005, "wg_brass", 6, 0.0)
    lampshade(p, (x, 2.14, z), 0.24, 0.12, 0.22, 24)
    lampshade(p, (-2.76, FLOOR + 0.70, -4.63), 0.105, 0.06, 0.13, 18)
    p.build(SOFT)
    # Kinderzimmer: Ringplanet und Lavalampe
    p = Model("LampKids")
    x, z = 2.76, -2.9
    rosette(p, x, z)
    p.rod((x, CEIL - 0.02, z), (x, 2.38, z), 0.004, "wg_white", 6, 0.0)
    p.merge(lib.ball(0.17), g, Matrix.Translation((x, 2.22, z)))
    with p.placed(at(x, 2.22, z, 0.4, 0.3, 0.2)) as q:
        q.turned([(-0.004, 0.21), (0.004, 0.21), (0.006, 0.31), (-0.006, 0.31), (-0.004, 0.21)], "wg_quilt_b", (0, 0, 0), "y", 34)
    p.turned([(0.0, 0.034), (0.08, 0.046), (0.19, 0.030)], "wg_ember", (2.64, FLOOR + 0.42 + 0.08, -4.62), "y", 16)
    p.build(SOFT)
    # Schalterplatten in allen Zimmern (Orte: SWITCHES in house_plan.gd)
    p = Model("Switches")
    for x, z, yaw in ((0.93, 4.8, PI), (-1.22, 3.72, DOWN), (1.22, 3.6, UP), (1.22, 0.98, UP), (-1.22, -2.62, DOWN), (1.22, -2.62, UP)):
        with p.placed(at(x, 1.25, z, yaw)) as q:
            switch_plate(q)
    p.build(SOFT)


def rosette(p, x, z):
    p.turned([(-0.03, 0.0), (-0.028, 0.03), (-0.012, 0.055), (0.0, 0.06)], "wg_trim", (x, CEIL, z), "y", 20)


def lampshade(p, c, r0, r1, t, seg):
    p.turned([(0.0, r0), (t, r1), (t, r1 - 0.006), (0.0, r0 - 0.006)], "wg_shade", c, "y", seg)
    p.torus((c[0], c[1], c[2]), r0, 0.006, "wg_rug_b", "y", seg, 6)
    p.torus((c[0], c[1] + t, c[2]), r1, 0.005, "wg_rug_b", "y", seg, 6)
