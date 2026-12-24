"""Curlingbahn „Rolling Release“: Bahn mit Ringen, Unterstand, Bürostühle samt Ladung, Besen, Tafel → curling.glb.

    blender -b --factory-startup -P tools/blender/build_curling.py -- --preview <ordner>

Aufgestellt wird alles von world/curling/curling_place.gd. Koordinaten der Bahn: Der Stuhl wird bei (0, 0)
losgelassen und rollt nach -Z, rechts ist +X; der Belag liegt auf y = TOP. Maße der Bahn stehen auch in
minigames/curling/chair_sheet.gd (test_curling_place.gd vergleicht sie). Schriften schreibt das Spiel an
die Plätze im Extra „texts“ (id -> x, y, z, Drehung um Y, Neigung, Breite, Höhe).
"""

import importlib
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from tech_parts import Model, circle, rect

dice = random.Random(21)
TOP = 0.10                                     # Belag über dem Boden
HALF, END, HOG, HOUSE = 1.5, 15.3, 6.4, 13.0   # wie ChairSheet
RINGS = ((1.32, "home_blue"), (0.84, "sig_white"), (0.38, "sig_red"))
BACK = 1.9                                     # so weit reicht die Bahn hinter die Abwurflinie
WALL = 15.95                                   # Rückwand mit der Klappe
DECK = 3.55                                    # halbe Breite der Plattform


def tilt(at, yaw=0.0, pitch=0.0, roll=0.0):
    return Matrix.Translation(Vector(at)) @ Matrix.Rotation(yaw, 4, "Y") @ Matrix.Rotation(pitch, 4, "X") @ Matrix.Rotation(roll, 4, "Z")


def disc(p, x, z, r, y0, y1, mat, seg=48):
    p.cyl((x, (y0 + y1) / 2, z), r, y1 - y0, mat, "y", seg=seg, r=0.0)


# --- Bahn -----------------------------------------------------------------------------------------------

def sheet():
    p = Model("Sheet")
    mid = (BACK - WALL) / 2
    long = BACK + WALL
    # Betonplatte mit abgeschrägter Kante, darauf links und rechts Laufstege aus Teppichfliesen
    p.box((0, TOP / 2 - 0.20, mid + 0.25), (DECK * 2 + 0.3, TOP + 0.36, long + 1.3), "sig_stone", 0.03, seg=1)
    for s in (-1, 1):
        n = 18
        for k in range(n):
            for c in range(2):
                z = BACK + 0.55 - (k + 0.5) * (long + 0.7) / n
                x = s * (HALF + 0.30 + 0.44 + c * 0.88)
                mat = dice.choice(("hall_felt", "hall_felt", "hall_navy", "sig_dark"))
                p.box((x, TOP - 0.012, z), (0.868, 0.05, (long + 0.7) / n - 0.012), mat, 0.008, seg=1)
    # Rollbahn: polierter Büroboden, Mittelstreifen nur angedeutet
    p.box((0, TOP - 0.025, mid), (HALF * 2, 0.05, long), "sig_cream", 0.0, seg=1)
    for k in range(8):
        z = BACK - (k + 1) * long / 9
        p.box((0, TOP + 0.0004, z), (HALF * 2 - 0.02, 0.0024, 0.008), "sig_paving", 0.0, seg=1)
    # Ringe, jeder einen Hauch höher: kein Flimmern
    for k, (r, mat) in enumerate(RINGS):
        disc(p, 0, -HOUSE, r + 0.012, TOP - 0.01, TOP + 0.0030 + k * 0.0030, "ink", 64)
        disc(p, 0, -HOUSE, r, TOP - 0.01, TOP + 0.0045 + k * 0.0030, mat, 64)
    disc(p, 0, -HOUSE, 0.045, TOP, TOP + 0.0122, "sig_white", 24)
    # Linien: Abwurf (rot), Review-Linie (gelb-schwarz), Ende (rot)
    p.box((0, TOP + 0.0015, 0.32), (HALF * 2 - 0.04, 0.003, 0.05), "sig_red", 0.0, seg=1)
    for k in range(20):
        p.box((-HALF + 0.075 + k * 0.15, TOP + 0.0015, -HOG), (0.148, 0.003, 0.11), "sig_yellow" if k % 2 else "sig_black", 0.0, seg=1)
    for s in (-1, 1):
        p.box((s * 0.75, TOP + 0.0012, -(HOG + 11.4) / 2), (0.022, 0.0040, 11.4 - HOG - 0.4), "home_sky", 0.0, seg=1)
    # Pfeile auf den ersten Metern
    for z in (-1.7, -2.5, -3.3):
        with p.on("+y", (0, TOP + 0.0002, z)) as q:
            q.plate([(-0.20, -0.12), (0.0, 0.08), (0.20, -0.12), (0.20, -0.02), (0.0, 0.18), (-0.20, -0.02)], "home_sky", 0.0, 0.002)
    # Banden: Trennwände aus dem Großraumbüro mit Metallkante, unten eine Fußleiste
    n = 12
    for s in (-1, 1):
        for k in range(n):
            a = BACK - 0.35 - k * (long - 0.5) / n
            w = (long - 0.5) / n
            x = s * (HALF + 0.075)
            p.box((x, TOP + 0.15, a - w / 2), (0.10, 0.30, w - 0.018), "city_teal" if (k + (s > 0)) % 3 else "city_coral", 0.02)
            p.box((x, TOP + 0.315, a - w / 2), (0.125, 0.045, w - 0.012), "sig_zinc", 0.012, seg=1)
            p.box((x - s * 0.054, TOP + 0.03, a - w / 2), (0.014, 0.06, w - 0.02), "sig_dark", 0.004, seg=1)
            p.box((x, TOP + 0.17, a), (0.13, 0.36, 0.03), "sig_zinc", 0.008, seg=1)
    # Startplatz: Fußstütze, von der man sich abstößt
    p.box((0, TOP + 0.05, 1.62), (0.9, 0.10, 0.22), "sig_dark", 0.02, rot=(0.35, 0, 0), seg=1)
    for k in range(5):
        p.box((-0.32 + k * 0.16, TOP + 0.109, 1.60), (0.10, 0.012, 0.18), "ink", 0.003, rot=(0.35, 0, 0), seg=1)
    ob = p.build(40)
    ob["texts"] = {"review": [0, TOP + 0.0045, -HOG + 0.32, 0, -math.pi / 2, 2.4, 0.26],
                   "start": [0, TOP + 0.0045, 0.62, 0, -math.pi / 2, 1.9, 0.20],
                   "ring3": [0, TOP + 0.0066, -HOUSE + 1.08, 0, -math.pi / 2, 0.8, 0.17],
                   "ring2": [0, TOP + 0.0096, -HOUSE + 0.62, 0, -math.pi / 2, 0.85, 0.16],
                   "ring1": [0, TOP + 0.0128, -HOUSE + 0.20, 0, -math.pi / 2, 0.62, 0.13]}
    ob["lane"] = {"top": TOP, "half": HALF, "end": END, "hog": HOG, "house": HOUSE, "rings": [r for r, _ in RINGS]}


# --- Unterstand -----------------------------------------------------------------------------------------

POSTS = (2.35, -2.2, -6.75, -11.3, -15.85)
EAVE, RIDGE = 3.05, 4.05


def corrugated(p, x0, x1, y0, y1, z0, z1, mats):
    """Dachhälfte aus Wellplatten zwischen Traufe (x0, y0) und First (x1, y1)."""
    width = math.hypot(x1 - x0, y1 - y0)
    n = max(1, round((z0 - z1) / 1.02))
    step = (z0 - z1) / n
    along = Vector((x1 - x0, y1 - y0, 0)).normalized()
    up = Vector((-along.y, along.x, 0))
    if up.y < 0:
        up = -up
    for k in range(n):
        za = z0 - k * step
        wave = [(za + 0.02 - (step + 0.04) * j / 16, 0.020 * math.cos(math.tau * j / 4) + (0.012 if k % 2 else 0.0)) for j in range(17)]
        poly = wave + [(a, b - 0.011) for a, b in reversed(wave)]
        bm = lib.prism(poly, lib.Z, up, along, -0.12, width + 0.04, origin=(x0, y0, 0))
        p.merge(bm, mats[k % len(mats)])


def shelter():
    """Dach auf fünf Rahmen, Rückwand mit Klappe, Giebel vorn mit Schild. Offen an den Seiten."""
    p = Model("Shelter")
    for z in POSTS:
        for s in (-1, 1):
            x = s * (DECK - 0.10)
            p.box((x, EAVE / 2, z), (0.14, EAVE, 0.14), "ind_orange", 0.02, seg=1)
            p.box((x, 0.18, z), (0.24, 0.36, 0.24), "sig_stone", 0.03, seg=1)
            for t in (-1, 1):
                p.cyl((x + t * 0.085, 0.37, z), 0.016, 0.02, "steel", seg=6, r=0.0)
            # Kopfband
            p.rod((x, EAVE - 0.75, z), (x - s * 0.72, EAVE + 0.10, z), 0.032, "ind_orange", 8)
        # Binder: Untergurt, Hängesäule, Streben
        p.box((0, EAVE + 0.03, z), (DECK * 2, 0.10, 0.10), "ind_orange", 0.012, seg=1)
        p.box((0, (EAVE + RIDGE) / 2 - 0.02, z), (0.08, RIDGE - EAVE - 0.05, 0.08), "ind_orange", 0.01, seg=1)
        for s in (-1, 1):
            p.rod((0, RIDGE - 0.08, z), (s * (DECK + 0.05), EAVE + 0.03, z), 0.045, "ind_orange", 8)
            p.rod((s * 0.08, EAVE + 0.08, z), (s * DECK * 0.5, (EAVE + RIDGE) / 2 - 0.02, z), 0.028, "ind_orange", 8)
    front, back = POSTS[0] + 0.75, POSTS[-1] - 0.45
    for s in (-1, 1):
        for t in (0.12, 0.5, 0.88):
            x, y = s * DECK * (1 - t), EAVE + (RIDGE - EAVE) * t + 0.055
            p.box((x, y, (front + back) / 2), (0.06, 0.08, front - back - 0.05), "sig_zinc", 0.008, rot=(0, 0, 0), seg=1)
        corrugated(p, s * (DECK + 0.32), 0.0, EAVE + 0.03, RIDGE + 0.10, front, back, ("sig_zinc", "sig_zinc", "land_galv_dark", "home_glass", "sig_zinc", "land_galv_dark"))
    p.rod((0, RIDGE + 0.13, front + 0.04), (0, RIDGE + 0.13, back - 0.04), 0.075, "land_galv_dark", 10)
    # Regenrinne mit Fallrohr und Eimer
    for s in (-1, 1):
        p.rod((s * (DECK + 0.45), EAVE - 0.06, front), (s * (DECK + 0.45), EAVE - 0.10, back), 0.06, "land_galv", 10)
    p.tube([(DECK + 0.45, EAVE - 0.1, back + 0.2), (DECK + 0.30, EAVE - 0.4, back + 0.2), (DECK + 0.12, EAVE - 0.7, back + 0.2), (DECK + 0.12, 0.62, back + 0.2)], 0.045, "land_galv", 10)
    # Rückwand: Platten, in der Mitte die Klappe mit Streifenvorhang
    for s in (-1, 1):
        for k in range(4):
            x = s * (HALF + 0.12 + (k + 0.5) * 0.49)
            p.box((x, 1.55, -WALL), (0.475, 2.98, 0.07), dice.choice(("home_sky", "sig_white", "sig_white")), 0.012, seg=1)
    p.box((0, 2.42, -WALL), (HALF * 2 + 0.2, 1.24, 0.08), "sig_dark", 0.02, seg=1)
    for s in (-1, 1):
        p.box((s * (HALF + 0.06), 0.95, -WALL + 0.02), (0.12, 1.75, 0.16), "sig_yellow", 0.015, seg=1)
        for k in range(6):
            p.box((s * (HALF + 0.06), 0.30 + k * 0.29, -WALL + 0.02), (0.124, 0.12, 0.164), "sig_black", 0.015, seg=1)
    p.box((0, 1.80, -WALL + 0.03), (HALF * 2 + 0.24, 0.12, 0.20), "sig_yellow", 0.015, seg=1)
    for k in range(11):
        p.box((-HALF + 0.14 + k * 0.272, 1.80, -WALL + 0.03), (0.13, 0.124, 0.204), "sig_black", 0.015, seg=1)
    # Schild vorn im Giebel: Leiste mit Namen
    p.box((0, EAVE + 0.42, front + 0.02), (5.2, 0.78, 0.09), "city_coral", 0.04)
    p.box((0, EAVE + 0.42, front + 0.0), (5.36, 0.94, 0.07), "sig_white", 0.04)
    for s in (-1, 1):
        p.rod((s * 1.9, EAVE + 0.85, front + 0.02), (s * 1.9, EAVE + 1.08, front + 0.36), 0.018, "steel", 8)
        p.cyl((s * 1.9, EAVE + 1.04, front + 0.40), 0.10, 0.13, "sig_dark", r2=0.055, seg=14, rot=(-0.6, 0, 0))
    # Kabelkanal für die Röhren
    p.box((0, EAVE + 0.15, (front + back) / 2), (0.10, 0.05, front - back - 0.6), "sig_white", 0.01, seg=1)
    # Schilder an den Pfosten
    for k, (s, z) in enumerate(((-1, -2.2), (1, -6.75), (-1, -11.3))):
        x = s * (DECK - 0.10)
        p.box((x - s * 0.085, 1.72, z), (0.02, 0.44, 0.62), "sig_white", 0.02, seg=1)
        p.box((x - s * 0.080, 1.72, z), (0.02, 0.48, 0.66), "sig_blue" if k != 1 else "sig_red", 0.02, seg=1)
    ob = p.build(40)
    y = EAVE + 0.42
    ob["texts"] = {"name": [0, y + 0.10, front + 0.069, 0, 0, 4.7, 0.42], "sub": [0, y - 0.24, front + 0.069, 0, 0, 4.6, 0.16],
                   "exit": [0, 1.96, -WALL + 0.045, 0, 0, 2.6, 0.13],
                   "rule0": [-(DECK - 0.10) + 0.0965, 1.72, -2.2, math.pi / 2, 0, 0.56, 0.38],
                   "rule1": [(DECK - 0.10) - 0.0965, 1.72, -6.75, -math.pi / 2, 0, 0.56, 0.38],
                   "rule2": [-(DECK - 0.10) + 0.0965, 1.72, -11.3, math.pi / 2, 0, 0.56, 0.38]}
    ob["roof"] = {"eave": EAVE, "ridge": RIDGE, "front": front, "back": back, "half": DECK}
    # Leuchtröhren aus dem alten Büro, je zwei an Ketten; eine hängt schief
    q = Model("Tubes", parent="Shelter")
    g = Model("Fittings", parent="Shelter")
    lamps = []
    for k, z in enumerate((0.2, -3.6, -7.6, -11.0, -13.4)):
        sag = 0.16 if k == 2 else 0.0
        with g.placed(tilt((0, EAVE - 0.22, z), 0, 0, sag)) as h:
            h.box((0, 0, 0), (1.5, 0.05, 0.22), "sig_white", 0.012, seg=1)
            for s in (-1, 1):
                h.box((s * 0.73, -0.03, 0), (0.05, 0.07, 0.2), "sig_grey", 0.01, seg=1)
        for s in (-1, 1):
            g.rod((s * 0.62, EAVE - 0.20 + s * 0.62 * math.sin(sag), z), (s * 0.62, EAVE + 0.1, z), 0.006, "steel", 6, 0.0)
        with q.placed(tilt((0, EAVE - 0.22, z), 0, 0, sag)) as h:
            for t in (-1, 1):
                h.rod((-0.70, -0.045, t * 0.055), (0.70, -0.045, t * 0.055), 0.019, "home_bulb", 10, 0.0)
        lamps.append([0, EAVE - 0.35, z])
    g.build(40)
    q.build(40)
    ob["lamps"] = {"l%d" % k: v for k, v in enumerate(lamps)}
    # Lichterkette unter den Traufen
    bulbs = Model("Bulbs", parent="Shelter")
    wire = Model("Wire", parent="Shelter")
    for s in (-1, 1):
        pts = []
        for a, b in zip(POSTS, POSTS[1:]):
            for j in range(9):
                t = j / 9
                at = (s * (DECK + 0.02), EAVE - 0.16 - 0.26 * math.sin(math.pi * t), a + (b - a) * t)
                pts.append(at)
                if j % 2 == 1:
                    bulbs.turned([(-0.10, 0.0), (-0.08, 0.030), (-0.045, 0.038), (0.0, 0.016), (0.005, 0.0)], "home_bulb", (at[0], at[1] - 0.012, at[2]), "y", 10)
        pts.append((s * (DECK + 0.02), EAVE - 0.16, POSTS[-1]))
        wire.tube(pts, 0.007, "ink", 6)
    wire.build(40)
    bulbs.build(40)


def strips():
    """Streifenvorhang in der Klappe, jeder Streifen hängt an seiner Oberkante (y = 1.72)."""
    n = 10
    for k in range(n):
        x = -HALF + 0.15 + k * (HALF * 2 - 0.02) / n
        p = Model("Strip%d" % k, origin=(0, 0, 0))
        p.box((0, -0.80, 0), (0.312, 1.60, 0.010), "home_glass" if k % 2 else "home_sky", 0.003, seg=1)
        p.box((0, -0.015, 0), (0.30, 0.05, 0.026), "sig_zinc", 0.004, seg=1)
        ob = p.build(40)
        ob["at"] = [x, 1.72, -WALL + 0.05 + (0.016 if k % 2 else 0.0)]


# --- Stühle ---------------------------------------------------------------------------------------------

SEAT = 0.47


def castor(p, x, z, a, wobbly=False):
    c, s = math.cos(a), math.sin(a)
    mat = "sig_red" if wobbly else "ink"
    p.cyl((x, 0.075, z), 0.012, 0.05, "steel", seg=8, r=0.0)
    for t in (-1, 1):
        with p.placed(tilt((x + t * 0.017 * c, 0.032, z + t * 0.017 * s), -a, 0, 0.25 if wobbly else 0.0)) as q:
            q.cyl((0, 0, 0), 0.032, 0.020, mat, "x", seg=16, r=0.006)
    p.box((x, 0.058, z), (0.045, 0.024, 0.045), "sig_dark", 0.008, rot=(0, -a, 0), seg=1)


def chair(name, cloth, trim, kind="task"):
    """Drehstuhl, Ursprung am Boden unter der Säule, Lehne hinten (+Z), rollt nach -Z. „Top“ dreht sich."""
    p = Model(name)
    legs = 5
    metal = "gar_gold" if kind == "boss" else ("sig_dark" if kind == "legacy" else "chrome")
    for k in range(legs):
        a = math.tau * k / legs + 0.3
        c, s = math.cos(a), math.sin(a)
        r = 0.245
        with p.placed(Matrix.Rotation(-a, 4, "Y")) as q:
            q.merge(lib.prism([(0.02, 0.115), (0.02, 0.16), (r + 0.015, 0.125), (r + 0.025, 0.095)], lib.X, lib.Y, lib.Z, -0.020, 0.020), metal)
        castor(p, r * c, r * s, a + 0.6, k == 0)
    p.cyl((0, 0.15, 0), 0.045, 0.08, metal, seg=16, r=0.01)
    p.cyl((0, 0.27, 0), 0.028, 0.22, "sig_dark", seg=14, r=0.0)
    p.cyl((0, 0.36, 0), 0.018, 0.14, "chrome", seg=12, r=0.0)
    p.build(40)
    t = Model(name + "Top", parent=name, origin=(0, 0, 0))
    t.box((0, SEAT - 0.065, 0), (0.20, 0.035, 0.22), "sig_dark", 0.01, seg=1)
    t.rod((0.06, SEAT - 0.07, 0.02), (0.27, SEAT - 0.075, 0.03), 0.008, "steel", 8)
    t.box((0.285, SEAT - 0.075, 0.03), (0.05, 0.016, 0.03), "ink", 0.006, seg=1)
    if kind == "task":
        t.box((0, SEAT, 0), (0.45, 0.085, 0.44), cloth, 0.038, seg=3)
        t.box((0, SEAT - 0.04, 0), (0.42, 0.03, 0.41), "sig_dark", 0.014, seg=1)
        t.box((0, SEAT + 0.36, 0.235), (0.41, 0.42, 0.07), cloth, 0.034, rot=(0.12, 0, 0), seg=3)
        t.box((0, SEAT + 0.36, 0.272), (0.36, 0.36, 0.03), "sig_dark", 0.014, rot=(0.12, 0, 0), seg=1)
        t.box((0, SEAT + 0.24, 0.208), (0.33, 0.028, 0.03), trim, 0.012, rot=(0.12, 0, 0), seg=1)
        t.tube([(0, SEAT - 0.06, 0.08), (0, SEAT - 0.05, 0.25), (0, SEAT + 0.05, 0.285), (0, SEAT + 0.30, 0.275)], 0.018, "sig_dark", 8)
        for s in (-1, 1):
            t.tube([(s * 0.17, SEAT - 0.05, 0.02), (s * 0.275, SEAT - 0.03, 0.03), (s * 0.285, SEAT + 0.10, 0.04), (s * 0.285, SEAT + 0.185, 0.05)], 0.014, "sig_dark", 8)
            t.box((s * 0.285, SEAT + 0.20, 0.01), (0.062, 0.030, 0.25), "ink", 0.014, seg=2)
    elif kind == "boss":
        t.box((0, SEAT + 0.01, 0), (0.50, 0.12, 0.48), cloth, 0.052, seg=3)
        for k in range(4):                                   # Lehne aus dicken Wülsten
            w = 0.46 - 0.02 * abs(k - 1.5)
            t.box((0, SEAT + 0.17 + k * 0.145, 0.225 + k * 0.022), (w, 0.155, 0.115), cloth, 0.055, rot=(0.14, 0, 0), seg=3)
        t.box((0, SEAT + 0.785, 0.325), (0.34, 0.15, 0.11), trim, 0.05, rot=(0.14, 0, 0), seg=3)
        for x in (-0.12, 0.0, 0.12):
            for k in range(4):
                t.cyl((x, SEAT + 0.17 + k * 0.145, 0.165 + k * 0.021), 0.011, 0.012, "gar_gold", "z", seg=10, r=0.003)
        t.box((0, SEAT + 0.42, 0.315), (0.40, 0.62, 0.03), "gar_walnut", 0.014, rot=(0.14, 0, 0), seg=1)
        for s in (-1, 1):
            t.tube([(s * 0.18, SEAT - 0.05, 0.04), (s * 0.30, SEAT - 0.03, 0.05), (s * 0.31, SEAT + 0.12, 0.06), (s * 0.31, SEAT + 0.20, 0.06)], 0.020, "gar_gold", 10)
            t.box((s * 0.31, SEAT + 0.225, 0.02), (0.085, 0.05, 0.30), cloth, 0.022, seg=2)
    else:                                                    # Altstuhl: braun, geflickt, eine Armlehne fehlt
        t.box((0, SEAT, 0), (0.46, 0.09, 0.44), cloth, 0.04, seg=3)
        t.box((0, SEAT + 0.30, 0.235), (0.40, 0.28, 0.075), cloth, 0.036, rot=(0.26, 0, 0.09), seg=3)
        t.tube([(0, SEAT - 0.06, 0.08), (0, SEAT - 0.05, 0.25), (0.01, SEAT + 0.10, 0.29), (0.02, SEAT + 0.26, 0.285)], 0.018, "land_rust", 8)
        for a, x, z in ((0.5, 0.06, -0.05), (-0.6, 0.02, 0.02)):   # Klebeband kreuzweise
            t.box((x, SEAT + 0.044 + (0.004 if a > 0 else 0.0), z), (0.30, 0.006, 0.052), "tape", 0.002, rot=(0, a, 0), seg=1)
        t.box((-0.03, SEAT + 0.31, 0.193), (0.42, 0.05, 0.02), "tape", 0.004, rot=(0.26, 0, 0.09), seg=1)
        t.turned([(-0.03, 0.0), (0.0, 0.055), (0.03, 0.04), (0.045, 0.0)], "seat", (0.17, SEAT + 0.03, -0.16), "y", 9)   # Schaumstoff quillt heraus
        s = -1
        t.tube([(s * 0.17, SEAT - 0.05, 0.02), (s * 0.275, SEAT - 0.03, 0.03), (s * 0.285, SEAT + 0.10, 0.04), (s * 0.285, SEAT + 0.185, 0.05)], 0.014, "land_rust", 8)
        t.box((s * 0.285, SEAT + 0.20, 0.01), (0.062, 0.030, 0.25), "gar_walnut", 0.012, rot=(0.12, 0, 0), seg=1)
        t.box((0.28, SEAT - 0.01, 0.03), (0.05, 0.04, 0.05), "land_rust", 0.008, seg=1)
    t.build(40)


def cargo():
    """Was die Stühle tragen; Ursprung auf der Sitzfläche."""
    p = Model("Cargo0")                                      # Umzugskarton mit Topfpflanze und Lampe
    p.box((0, 0.12, -0.02), (0.34, 0.24, 0.30), "card", 0.008, seg=1)
    p.box((0, 0.235, -0.02), (0.31, 0.02, 0.27), "ink", 0.004, seg=1)
    for s in (-1, 1):
        p.box((s * 0.20, 0.225, -0.02), (0.10, 0.008, 0.29), "card", 0.002, rot=(0, 0, s * -0.7), seg=1)
    p.box((0, 0.13, -0.172), (0.22, 0.05, 0.004), "sig_white", 0.0, seg=1)
    p.cyl((-0.07, 0.274, -0.04), 0.045, 0.09, "home_terra", r2=0.055, seg=14, r=0.006)
    for k in range(7):
        a = k * 0.9
        with p.placed(tilt((-0.07, 0.30, -0.04), a, 0.5 + 0.12 * (k % 3))) as q:
            q.merge(lib.prism([(-0.012, 0.0), (0.012, 0.0), (0.030, 0.09), (0.0, 0.19), (-0.030, 0.09)], lib.X, lib.Y, lib.Z, -0.002, 0.002), "home_leaf" if k % 2 else "home_leaf_dark")
    p.box((0.09, 0.27, -0.06), (0.02, 0.18, 0.13), "gar_navy", 0.004, rot=(0, 0.2, 0.1), seg=1)
    p.box((0.065, 0.26, 0.03), (0.02, 0.16, 0.12), "home_red", 0.004, rot=(0, -0.1, -0.05), seg=1)
    ob = p.build(40)
    ob["texts"] = {"box": [0, 0.13, -0.1755, math.pi, 0, 0.21, 0.045]}
    p = Model("Cargo1")                                      # Röhrenmonitor mit Zettel
    p.box((0, 0.17, -0.05), (0.36, 0.30, 0.10), "sig_cream", 0.03)
    p.box((0, 0.165, 0.06), (0.28, 0.24, 0.20), "sig_cream", 0.05)
    p.box((0, 0.18, -0.098), (0.29, 0.22, 0.012), "gar_screen", 0.02)
    p.box((0, 0.012, -0.02), (0.22, 0.024, 0.20), "sig_paving", 0.01, seg=1)
    p.box((0.11, 0.045, -0.103), (0.03, 0.014, 0.008), "sig_green", 0.003, seg=1)
    p.box((-0.09, 0.27, -0.107), (0.075, 0.075, 0.003), "note", 0.0, rot=(0, 0, 0.12), seg=1)
    ob = p.build(40)
    ob["texts"] = {"screen": [0, 0.185, -0.1055, math.pi, 0, 0.25, 0.16]}
    p = Model("Cargo2")                                      # Turm aus Pizzakartons
    for k in range(5):
        p.box((dice.uniform(-0.012, 0.012), 0.022 + k * 0.043, dice.uniform(-0.012, 0.012) - 0.01), (0.33, 0.038, 0.33), "card" if k % 2 else "sig_white", 0.004,
              rot=(0, dice.uniform(-0.16, 0.16), 0), seg=1)
    p.turned([(0.0, 0.0), (0.0, 0.04), (0.10, 0.046), (0.10, 0.0)], "sig_red", (0.05, 0.215, 0.02), "y", 14)
    p.rod((0.055, 0.30, 0.02), (0.08, 0.40, 0.00), 0.005, "sig_white", 6, 0.0)
    p.build(40)
    p = Model("Cargo3")                                      # Pokal „Mitarbeiter des Monats“ mit Schleife
    p.box((0, 0.03, 0), (0.17, 0.06, 0.17), "gar_walnut", 0.01, seg=1)
    p.turned([(0.06, 0.0), (0.06, 0.055), (0.09, 0.020), (0.15, 0.018), (0.19, 0.07), (0.29, 0.10), (0.33, 0.105), (0.33, 0.092), (0.21, 0.05), (0.20, 0.0)], "hall_gold", (0, 0, 0), "y", 20)
    for s in (-1, 1):
        p.torus((s * 0.105, 0.255, 0), 0.040, 0.009, "hall_gold", "z", 16, 6)
    p.box((0, 0.032, -0.087), (0.13, 0.034, 0.004), "sig_white", 0.0, seg=1)
    ob = p.build(40)
    ob["texts"] = {"plate": [0, 0.032, -0.0905, math.pi, 0, 0.125, 0.03]}
    p = Model("Cargo4")                                      # Riesige Quietscheente
    p.turned([(-0.17, 0.0), (-0.15, 0.09), (-0.05, 0.155), (0.06, 0.15), (0.13, 0.09), (0.19, 0.03), (0.20, 0.0)], "sig_yellow", (0, 0.12, 0.0), "z", 20)
    p.turned([(0.108 * math.sin(math.pi * (k / 10 - 0.5)), 0.108 * math.cos(math.pi * (k / 10 - 0.5))) for k in range(11)], "sig_yellow", (0, 0.31, -0.08), "y", 20)
    p.box((0, 0.29, -0.20), (0.085, 0.03, 0.08), "ind_orange", 0.014, seg=2)
    for s in (-1, 1):
        p.cyl((s * 0.052, 0.335, -0.163), 0.013, 0.012, "ink", "z", seg=10, r=0.003)
        p.box((s * 0.145, 0.15, 0.03), (0.03, 0.11, 0.17), "sig_yellow", 0.014, rot=(0.3, 0, 0), seg=2)
    p.build(40)
    p = Model("Cargo5")                                      # Aktenordner und Bürolampe
    for k, mat in enumerate(("home_blue", "sig_dark", "home_red", "sig_green", "home_blue")):
        p.box((-0.135 + k * 0.062, 0.155, 0.03), (0.055, 0.31, 0.27), mat, 0.006, rot=(0, 0, -0.10 if k == 4 else 0.0), seg=1)
        p.box((-0.135 + k * 0.062, 0.20, -0.1075), (0.040, 0.10, 0.004), "sig_white", 0.0, seg=1)
        p.torus((-0.135 + k * 0.062, 0.075, -0.108), 0.013, 0.003, "chrome", "z", 12, 5)
    p.build(40)


def broom():
    """Besen zum Wischen: Ursprung mitten am Griff, Borsten bei y = -1.0, breit entlang X."""
    p = Model("Broom")
    p.cyl((0, -0.18, 0), 0.0155, 1.52, "gar_mustard", seg=12, r=0.004)
    p.cyl((0, 0.56, 0), 0.0185, 0.12, "sig_red", seg=12, r=0.006)
    p.cyl((0, -0.92, 0), 0.026, 0.09, "sig_dark", seg=12, r=0.006)
    p.box((0, -0.985, 0), (0.42, 0.05, 0.085), "city_coral", 0.016, seg=2)
    for k in range(20):
        for t in range(3):
            x, z = -0.195 + k * 0.0205, -0.026 + t * 0.026
            p.box((x, -1.045, z), (0.014, 0.075, 0.016), "sig_cream" if (k + t) % 2 else "od_straw", 0.0, rot=(dice.uniform(-0.1, 0.1), 0, dice.uniform(-0.12, 0.12)), seg=1)
    p.build(40)


def broom_rack():
    """Besenständer aus einem Aktenschrank, hier macht man mit. Ursprung am Boden, Vorderseite +Z."""
    p = Model("BroomRack")
    for k in range(3):
        y = 0.22 + k * 0.36
        p.box((-0.52, y, 0), (0.46, 0.34, 0.52), "sig_box", 0.012, seg=1)
        p.box((-0.52, y, 0.262), (0.42, 0.30, 0.014), "sig_box", 0.010, seg=1)
        p.box((-0.52, y + 0.045, 0.276), (0.16, 0.022, 0.02), "chrome", 0.006, seg=1)
        p.box((-0.52, y + 0.10, 0.2705), (0.13, 0.05, 0.004), "sig_white", 0.0, seg=1)
    p.box((-0.52, 0.03, 0), (0.44, 0.06, 0.50), "sig_dark", 0.01, seg=1)
    # Pflanze ohne Hoffnung obendrauf
    p.cyl((-0.60, 1.18, 0.05), 0.07, 0.13, "sig_white", r2=0.085, seg=16, r=0.008)
    for k in range(6):
        with p.placed(tilt((-0.60, 1.22, 0.05), k * 1.1, 0.95 + 0.2 * (k % 2))) as q:
            q.merge(lib.prism([(-0.01, 0.0), (0.01, 0.0), (0.03, 0.12), (0.0, 0.26), (-0.03, 0.12)], lib.X, lib.Y, lib.Z, -0.002, 0.002), "gar_leaf_dry")
    # Halter für vier Besen
    p.box((0.42, 1.12, -0.10), (1.30, 0.10, 0.05), "gar_walnut", 0.012, seg=1)
    p.box((0.42, 0.34, -0.10), (1.30, 0.08, 0.05), "gar_walnut", 0.012, seg=1)
    for s in (-0.18, 1.02):
        p.box((s, 0.62, -0.13), (0.08, 1.24, 0.06), "gar_walnut", 0.012, seg=1)
        p.box((s, 0.03, 0.0), (0.09, 0.06, 0.55), "gar_walnut", 0.012, seg=1)
    spots = {}
    for k in range(4):
        x = -0.02 + k * 0.295
        for t in (-1, 1):
            p.rod((x + t * 0.032, 1.12, -0.08), (x + t * 0.032, 1.12, 0.03), 0.009, "chrome", 8)
        spots["b%d" % k] = [x, 1.20, -0.03]
    # Schild
    p.box((0.42, 1.56, -0.13), (1.34, 0.46, 0.035), "sig_white", 0.02)
    p.box((0.42, 1.56, -0.145), (1.42, 0.54, 0.03), "city_coral", 0.02)
    ob = p.build(40)
    ob["brooms"] = spots
    ob["texts"] = {"rack": [0.42, 1.63, -0.1115, 0, 0, 1.24, 0.17], "sub": [0.42, 1.45, -0.1115, 0, 0, 1.24, 0.10],
                   "d0": [-0.52, 0.32, 0.2730, 0, 0, 0.125, 0.045], "d1": [-0.52, 0.68, 0.2730, 0, 0, 0.125, 0.045], "d2": [-0.52, 1.04, 0.2730, 0, 0, 0.125, 0.045]}


# --- Tafel und Drumherum --------------------------------------------------------------------------------

def board():
    """Sprint-Tafel über der Klappe: ein Whiteboard mit Spalten. Ursprung Mitte, Vorderseite +Z."""
    p = Model("Board")
    w, h = 3.7, 1.02
    p.box((0, 0, 0), (w, h, 0.05), "sig_white", 0.012, seg=1)
    for s in (-1, 1):
        p.box((s * (w / 2 + 0.02), 0, 0.005), (0.06, h + 0.10, 0.075), "sig_zinc", 0.012, seg=1)
        p.box((0, s * (h / 2 + 0.02), 0.005), (w + 0.10, 0.06, 0.075), "sig_zinc", 0.012, seg=1)
    p.box((0, h / 2 - 0.115, 0.0262), (w - 0.06, 0.20, 0.003), "gar_navy", 0.0, seg=1)
    for k in range(4):                                       # schwarze Klappenzeilen, ans Whiteboard geschraubt
        p.box((0, h / 2 - 0.325 - k * 0.165, 0.0255), (w - 0.22, 0.152, 0.010), "sig_black", 0.0, seg=1)
        for s in (-1, 1):
            p.cyl((s * (w / 2 - 0.13), h / 2 - 0.325 - k * 0.165, 0.031), 0.012, 0.006, "sig_zinc", "z", seg=10, r=0.0)
    p.box((0, -h / 2 - 0.02, 0.07), (1.5, 0.02, 0.10), "sig_zinc", 0.005, seg=1)
    for k, mat in enumerate(("home_red", "home_blue", "sig_green")):
        p.rod((-0.5 + k * 0.19, -h / 2 + 0.002, 0.08), (-0.37 + k * 0.19, -h / 2 + 0.002, 0.08), 0.009, mat, 8)
    p.box((0.35, -h / 2 + 0.012, 0.08), (0.16, 0.04, 0.06), "sig_dark", 0.01, seg=1)
    ob = p.build(40)
    texts = {"head": [0, h / 2 - 0.115, 0.0305, 0, 0, w - 0.3, 0.14]}
    for k in range(4):
        texts["row%d" % k] = [0, h / 2 - 0.325 - k * 0.165, 0.0335, 0, 0, w - 0.36, 0.135]
    ob["texts"] = texts


def giant():
    """Riesenstuhl als Wahrzeichen auf dem Giebel; „GiantTop“ dreht sich im Wind. Ursprung an seinem Fuß."""
    p = Model("Giant")
    for k in range(5):
        a = math.tau * k / 5 + 0.3
        c, s = math.cos(a), math.sin(a)
        p.rod((0, 0.42, 0), (0.72 * c, 0.26, 0.72 * s), 0.055, "sig_dark", 10)
        for t in (-1, 1):
            with p.placed(tilt((0.72 * c - t * 0.045 * s, 0.11, 0.72 * s + t * 0.045 * c), -a, 0, 0)) as q:
                q.cyl((0, 0, 0), 0.11, 0.06, "ink", "z", seg=18, r=0.018)
    p.cyl((0, 0.60, 0), 0.085, 0.50, "chrome", seg=16)
    p.build(40)
    t = Model("GiantTop", parent="Giant", origin=(0, 0, 0))
    t.box((0, 1.00, 0), (1.30, 0.26, 1.26), "city_coral", 0.11, seg=3)
    t.box((0, 0.86, 0), (1.18, 0.08, 1.14), "sig_dark", 0.03, seg=1)
    t.box((0, 1.98, 0.66), (1.18, 1.18, 0.20), "city_coral", 0.09, rot=(0.12, 0, 0), seg=3)
    t.box((0, 1.98, 0.78), (1.02, 1.02, 0.06), "sig_dark", 0.03, rot=(0.12, 0, 0), seg=1)
    t.tube([(0, 0.85, 0.3), (0, 0.86, 0.74), (0, 1.12, 0.84), (0, 1.8, 0.80)], 0.055, "sig_dark", 10)
    for s in (-1, 1):
        t.tube([(s * 0.5, 0.86, 0.05), (s * 0.80, 0.92, 0.08), (s * 0.83, 1.3, 0.12), (s * 0.83, 1.52, 0.14)], 0.042, "sig_dark", 10)
        t.box((s * 0.83, 1.57, 0.03), (0.18, 0.09, 0.74), "ink", 0.04, seg=2)
    # Krone aus Büroklammern: Wer oben sitzt, ist Chef
    n = 9
    for k in range(n):
        a = math.tau * k / n
        t.tube([(0.20 * math.cos(a), 1.14, 0.20 * math.sin(a)), (0.24 * math.cos(a), 1.40, 0.24 * math.sin(a)),
                (0.22 * math.cos(a + 0.35), 1.38, 0.22 * math.sin(a + 0.35)), (0.20 * math.cos(a + 0.35), 1.14, 0.20 * math.sin(a + 0.35))], 0.016, "gar_gold", 6)
    t.torus((0, 1.16, 0), 0.20, 0.022, "gar_gold", "y", 28, 6)
    t.build(40)


def dumpster():
    """Container hinter der Klappe, voll mit ausgedienten Stühlen. Ursprung am Boden, Öffnung nach +Z."""
    p = Model("Dumpster")
    body = [(-1.75, 0.18), (1.75, 0.18), (2.0, 1.25), (-2.0, 1.25)]
    p.merge(lib.prism(lib.rounded(body, 0.05, 2), lib.X, lib.Y, lib.Z, -1.55, -0.06), "home_leaf_dark")
    p.box((0, 1.262, -0.805), (3.84, 0.02, 1.36), "ink", 0.0, seg=1)
    for s in (-1, 1):
        p.box((s * 1.97, 1.27, -0.805), (0.12, 0.09, 1.60), "sig_dark", 0.02, seg=1)
        p.box((0, 1.27, -0.805 + s * 0.76), (4.04, 0.09, 0.12), "sig_dark", 0.02, seg=1)
        for k in range(5):
            p.box((-1.5 + k * 0.75, 0.72, -0.805 + s * 0.755), (0.08, 0.92, 0.05), "home_leaf_dark", 0.01, seg=1)
        for z in (-1.35, -0.26):
            p.cyl((s * 1.45, 0.10, z), 0.10, 0.09, "ink", "x", seg=16, r=0.02)
    # Stühle, wie sie gefallen sind
    for k in range(9):
        x, z = -1.55 + (k % 5) * 0.76 + dice.uniform(-0.1, 0.1), -1.1 + (k // 5) * 0.55 + dice.uniform(-0.08, 0.08)
        y = 1.30 + (0.26 if k > 4 else 0.0)
        mat = dice.choice(("city_coral", "home_blue", "gar_walnut", "hall_felt", "city_teal"))
        with p.placed(tilt((x, y, z), dice.uniform(0, 6.2), dice.uniform(-1.3, 1.3), dice.uniform(-0.9, 0.9))) as q:
            q.box((0, 0, 0), (0.44, 0.09, 0.43), mat, 0.035)
            q.box((0, 0.30, 0.22), (0.40, 0.40, 0.07), mat, 0.03, rot=(0.12, 0, 0))
            q.cyl((0, -0.17, 0), 0.022, 0.30, "chrome", seg=10, r=0.0)
            for j in range(5):
                a = math.tau * j / 5
                q.rod((0, -0.31, 0), (0.24 * math.cos(a), -0.35, 0.24 * math.sin(a)), 0.016, "sig_dark", 6, 0.0)
                q.cyl((0.24 * math.cos(a), -0.385, 0.24 * math.sin(a)), 0.030, 0.034, "ink", "x", seg=10, r=0.006)
    for x, a in ((-0.4, 0.5), (0.9, -0.7)):                  # zusammengerollte Roadmaps
        p.rod((x, 1.25, -0.4), (x + 0.35 * a, 2.0, -0.25), 0.05, "sig_white", 12)
        p.torus((x + 0.17 * a, 1.62, -0.325), 0.052, 0.008, "sig_red", "y", 14, 6)
    ob = p.build(40)
    ob["texts"] = {"name": [0, 0.74, -1.566, math.pi, 0, 2.8, 0.34], "sub": [0, 0.42, -1.566, math.pi, 0, 2.6, 0.15]}


def lounge():
    """Zuschauerplatz: Reihe aus Wartezimmerstühlen, Ursprung am Boden in der Mitte, Blick nach +Z."""
    p = Model("Lounge")
    p.box((0, 0.36, 0), (2.5, 0.06, 0.07), "sig_zinc", 0.012, seg=1)
    for s in (-1, 1):
        p.box((s * 0.95, 0.18, 0), (0.06, 0.34, 0.06), "sig_zinc", 0.01, seg=1)
        p.box((s * 0.95, 0.025, 0), (0.09, 0.05, 0.52), "sig_zinc", 0.015, seg=1)
    for k, mat in enumerate(("city_coral", "home_blue", "sig_cream", "home_blue")):
        x = -0.93 + k * 0.62
        p.box((x, 0.44, 0.02), (0.50, 0.045, 0.46), mat, 0.02)
        p.box((x, 0.72, -0.23), (0.50, 0.46, 0.045), mat, 0.02, rot=(-0.16, 0, 0))
        p.box((x, 0.465, 0.02), (0.40, 0.03, 0.36), mat, 0.012)
    # Ausdruck auf einem Platz: „reserviert“
    p.box((0.93, 0.7, -0.196), (0.22, 0.15, 0.005), "sig_white", 0.0, rot=(-0.16, 0, 0.05), seg=1)
    ob = p.build(40)
    ob["texts"] = {"seat": [0.93, 0.7, -0.1915, 0, 0.16, 0.20, 0.12]}


def cooler():
    """Wasserspender mit Becherstapel. Ursprung am Boden, Vorderseite +Z."""
    p = Model("Cooler")
    p.box((0, 0.48, 0), (0.34, 0.96, 0.34), "sig_white", 0.03)
    p.box((0, 0.70, 0.165), (0.24, 0.22, 0.03), "sig_grey", 0.012, seg=1)
    p.box((0, 0.594, 0.21), (0.22, 0.02, 0.12), "sig_dark", 0.006, seg=1)
    for s, mat in ((-1, "sig_blue"), (1, "sig_red")):
        p.box((s * 0.05, 0.76, 0.20), (0.035, 0.05, 0.05), mat, 0.008, seg=1)
    p.turned([(0.96, 0.0), (0.96, 0.05), (1.00, 0.06), (1.05, 0.135), (1.14, 0.14), (1.16, 0.132), (1.18, 0.14), (1.27, 0.14), (1.29, 0.132), (1.31, 0.14), (1.40, 0.135), (1.43, 0.10), (1.43, 0.0)],
             "home_water", (0, 0, 0), "y", 22)
    p.cyl((0.205, 0.82, 0.02), 0.035, 0.34, "sig_white", seg=14, r=0.006)
    p.cyl((0.205, 0.63, 0.02), 0.028, 0.06, "sig_cream", seg=14, r=0.0)
    p.build(40)


def cake():
    """Abschiedstisch: Kuchen mit einem fehlenden Stück, Teller, Luftschlange. Ursprung am Boden, Vorderseite +Z."""
    p = Model("Cake")
    p.box((0, 0.74, 0), (1.30, 0.04, 0.62), "sig_cream", 0.012, seg=1)
    p.box((0, 0.60, 0), (1.28, 0.26, 0.60), "home_sky", 0.02, seg=1)
    for k in range(9):
        p.box((-0.60 + k * 0.15, 0.475, 0.303), (0.10, 0.05, 0.012), "sig_white", 0.004, rot=(0, 0, 0.78), seg=1)
    for s in (-1, 1):
        for t in (-1, 1):
            p.rod((s * 0.57, 0.0, t * 0.25), (s * 0.57, 0.72, t * 0.25), 0.018, "chrome", 8)
    # Kuchen, ein Viertel ist schon weg
    for y, r, mat in ((0.80, 0.215, "sig_white"), (0.885, 0.205, "home_pink")):
        n = 21
        pts = [(0.0, 0.0)] + [(r * math.cos(math.tau * 0.25 + math.tau * 0.75 * j / n), r * math.sin(math.tau * 0.25 + math.tau * 0.75 * j / n)) for j in range(n + 1)]
        p.merge(lib.prism([(a - 0.22, b) for a, b in pts], lib.X, lib.Z, lib.Y, y - 0.04, y + 0.045), mat)
    for k in range(9):
        a = math.tau * 0.27 + math.tau * 0.70 * k / 8
        p.turned([(0.0, 0.0), (0.0, 0.022), (0.022, 0.017), (0.036, 0.0)], "sig_white", (-0.22 + 0.175 * math.cos(a), 0.930, 0.175 * math.sin(a)), "y", 8)
    for k in range(4):
        p.cyl((0.22, 0.768 + k * 0.010, 0.05), 0.095, 0.007, "sig_white", seg=20, r=0.002)
    for k in range(3):
        p.turned([(0.0, 0.0), (0.0, 0.030), (0.095, 0.038), (0.095, 0.0)], ("sig_red", "sig_blue", "sig_yellow")[k], (0.42 + 0.09 * (k % 2), 0.76, -0.12 + k * 0.12), "y", 12)
    # Banner an zwei Stangen
    for s in (-1, 1):
        p.rod((s * 0.62, 0.74, -0.27), (s * 0.62, 1.66, -0.27), 0.014, "gar_walnut", 8)
    p.box((0, 1.46, -0.27), (1.22, 0.32, 0.010), "sig_white", 0.004, seg=1)
    p.box((0, 1.46, -0.27), (1.23, 0.27, 0.014), "note", 0.004, seg=1)
    for k in range(4):                                       # Ballons
        x, y, z = -0.62 + (k % 2) * 1.24 + dice.uniform(-0.09, 0.09), 1.86 + 0.13 * (k // 2), -0.27 + dice.uniform(-0.08, 0.08)
        mat = ("city_coral", "home_blue", "sig_yellow", "home_pink")[k]
        p.turned([(-0.13, 0.0), (-0.12, 0.018), (-0.07, 0.075), (0.02, 0.105), (0.09, 0.08), (0.125, 0.0)], mat, (x, y, z), "y", 14)
        p.rod((x, y - 0.13, z), (math.copysign(0.62, x), 1.62, -0.27), 0.0025, "sig_white", 4, 0.0)
    ob = p.build(40)
    ob["texts"] = {"banner": [0, 1.50, -0.2625, 0, 0, 1.14, 0.11], "sub": [0, 1.385, -0.2625, 0, 0, 1.10, 0.06]}


def sign():
    """Aufsteller an der Zufahrt aus einer Pinnwand auf Rollen. Vorderseite +Z, Rückseite gleich."""
    p = Model("Sign")
    for s in (-1, 1):
        p.box((s * 0.78, 0.92, 0), (0.05, 1.80, 0.05), "sig_zinc", 0.01, seg=1)
        p.box((s * 0.78, 0.07, 0), (0.05, 0.05, 0.62), "sig_zinc", 0.01, seg=1)
        for t in (-1, 1):
            p.cyl((s * 0.78, 0.035, t * 0.28), 0.035, 0.03, "ink", "x", seg=14, r=0.006)
    p.box((0, 1.24, 0), (1.52, 1.10, 0.05), "city_coral", 0.02, seg=1)
    p.box((0, 1.24, 0), (1.60, 1.18, 0.035), "sig_zinc", 0.02, seg=1)
    # Pfeil unten
    for f in (-1, 1):
        with p.placed(tilt((0, 0.88, f * 0.026), 0 if f > 0 else math.pi)) as q:
            q.plate([(-0.42, -0.035), (0.24, -0.035), (0.24, -0.10), (0.44, 0.0), (0.24, 0.10), (0.24, 0.035), (-0.42, 0.035)], "sig_white", 0.0, 0.006)
    ob = p.build(40)
    ob["texts"] = {"name": [0, 1.50, 0.0285, 0, 0, 1.38, 0.26], "sub": [0, 1.18, 0.0285, 0, 0, 1.36, 0.24],
                   "name_b": [0, 1.50, -0.0285, math.pi, 0, 1.38, 0.26], "sub_b": [0, 1.18, -0.0285, math.pi, 0, 1.36, 0.24]}


stage = lib.Stage("SWF_Curling", "curling.glb", "Curling")
sheet()
shelter()
strips()
chair("Chair0", "city_coral", "sig_white")
chair("Chair1", "home_blue", "sig_white")
chair("Chair2", "gar_walnut", "tape", "legacy")
chair("Boss0", "city_coral", "gar_gold", "boss")
chair("Boss1", "home_blue", "gar_gold", "boss")
cargo()
broom()
broom_rack()
board()
giant()
dumpster()
lounge()
cooler()
cake()
sign()
tech.shelve(0.8)
result = stage.finish()
print("CURLING", {k: v for k, v in result.items() if k != "parts"})
if "--preview" in sys.argv:
    folder = sys.argv[sys.argv.index("--preview") + 1]
    lib.tint_material()
    lib.closeups(stage, folder, {"stuhl": ["Chair0", "Chair0Top"], "chef": ["Boss1", "Boss1Top"], "altstuhl": ["Chair2", "Chair2Top"]}, (0.55, 0.35, -0.9))
    lib.closeups(stage, folder, {"unterstand": ["Shelter", "Fittings", "Tubes", "Bulbs", "Wire"], "bahn": ["Sheet"], "container": ["Dumpster"]}, (0.45, 0.35, 0.9))
    lib.closeups(stage, folder, {"staender": ["BroomRack"], "besen": ["Broom"], "tafel": ["Board"], "riese": ["Giant", "GiantTop"], "sitze": ["Lounge"], "spender": ["Cooler"],
                                 "kuchen": ["Cake"], "aufsteller": ["Sign"]}, (0.4, 0.25, 1.0))
    lib.closeups(stage, folder, {"ladung%d" % k: ["Cargo%d" % k] for k in range(6)}, (0.5, 0.4, -0.9))
