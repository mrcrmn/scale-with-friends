"""Bogenplatz „Moving Targets“: Unterstand, Ziele auf Beinen, Boje, Anzeigetafel, Bogen und Pfeil → archery.glb.

    blender -b --factory-startup -P tools/blender/build_archery.py -- --preview <ordner>

Aufgestellt wird alles von world/archery/archery_range.gd, Bogen und Pfeil von world/archery/bow_rig.gd. Koordinaten
des Schießstands: geschossen wird nach -Z. Schriften schreibt das Spiel an die Plätze im Extra „texts“
(id -> x, y, z, Drehung um Y, Neigung, Breite, Höhe).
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

dice = random.Random(12)
WOODS = ("land_plank", "od_plank", "land_log")
RINGS = ("sig_white", "sig_black", "sig_blue", "sig_red", "sig_yellow")     # außen nach innen, Punkte 1 bis 5


def plank(p, a, b, wide, thick, mat=None, r=0.012):
    """Brett von a nach b, liegend (Breite waagerecht) oder an der Wand (Breite senkrecht)."""
    a, b = Vector(a), Vector(b)
    mid, d = (a + b) / 2, b - a
    if abs(d.x) >= max(abs(d.y), abs(d.z)):
        size = (d.length, thick, wide)
    elif abs(d.z) >= abs(d.y):
        size = (wide, thick, d.length)
    else:
        size = (wide, d.length, thick)
    p.box(mid, size, mat or dice.choice(WOODS), r, seg=1)


def curve(pts, steps=5):
    """Weiche Kurve (Catmull-Rom) durch die Punkte: Arme und Beine ohne Knick."""
    pts = [Vector(q) for q in pts]
    ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    out = []
    for k in range(len(pts) - 1):
        a, b, c, d = ext[k:k + 4]
        for j in range(steps):
            t = j / steps
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [pts[-1]]


def noodle(p, pts, radius, mat):
    p.tube(curve(pts), radius, mat, 10)


# --- Bogen und Pfeil -------------------------------------------------------------------------------

BRACE = 0.19              # so weit hinter dem Griff liegt die Sehne in Ruhe
POCKET = 0.165            # hier beginnen die Wurfarme
TIP = Vector((0, 0.60, BRACE))


def smoothed(path, steps=4):
    """Querschnitte weich überblenden (zwei Dreierpäckchen, weil Vector drei Werte hat)."""
    a = curve([(q[0], q[1], q[2]) for q in path], steps)
    b = curve([(q[0], q[3], 0.0) for q in path], steps)
    return [(u.x, u.y, u.z, v.y) for u, v in zip(a, b)]


def limb(name, s):
    """Wurfarm als eigenes Teil mit dem Ursprung an seiner Tasche: Er biegt sich beim Spannen."""
    p = Model(name, parent="Bow", origin=(0, s * POCKET, 0.0))
    n = 9
    rings = []
    for k in range(n + 1):
        t = k / n
        y = POCKET + (TIP.y - POCKET) * t
        z = -0.012 + (BRACE + 0.012) * t ** 1.7
        w, d = 0.027 - 0.012 * t, 0.013 - 0.0055 * t
        rings.append([(x * w, s * y, z + q * d) for x, q in
                      ((1, 0.5), (0.7, 1), (-0.7, 1), (-1, 0.5), (-1, -0.5), (-0.7, -1), (0.7, -1), (1, -0.5))])
    p.loft(rings, "gas_teal")
    # gelbe Spitze mit Kerbe für die Sehne
    p.turned([(-0.03, 0.0), (-0.028, 0.019), (0.012, 0.021), (0.03, 0.013), (0.034, 0.0)], "gas_yellow",
             (0, s * (TIP.y - 0.004), BRACE - 0.004), "y", 12)
    p.build(50)


def bow():
    """Spielzeugbogen in Übergröße, Griff bei (0, 0, 0), geschossen wird nach -Z, der Pfeil liegt links an."""
    p = Model("Bow")
    # Mittelstück: geschwungen, in der Mitte die dünne Stelle für die Hand
    path = [(-0.215, 0.030, 0.022, -0.006), (-0.16, 0.030, 0.026, -0.016), (-0.105, 0.024, 0.026, -0.018), (-0.062, 0.019, 0.021, -0.004),
            (0.0, 0.0175, 0.0205, 0.0), (0.050, 0.019, 0.021, -0.004), (0.075, 0.024, 0.027, -0.016), (0.16, 0.030, 0.026, -0.018), (0.215, 0.030, 0.022, -0.006)]
    rings = []
    for y, w, d, z in smoothed(path):
        rings.append([(w * math.copysign(abs(math.cos(a)) ** 0.7, math.cos(a)), y, z + d * math.copysign(abs(math.sin(a)) ** 0.7, math.sin(a)))
                      for a in (math.tau * k / 14 for k in range(14))])
    p.loft(rings, "gas_red")
    # Griffband: vier Wülste
    for k in range(6):
        p.torus((0, -0.048 + k * 0.0185, 0.0), 0.0165, 0.0068, "ink", "y", 16, 6)
    # Pfeilauflage links und kleines Visier: Ring mit Kimme vor dem Fenster
    p.box((-0.026, 0.062, -0.012), (0.024, 0.008, 0.026), "gas_yellow", 0.003)
    p.rod((-0.018, 0.13, -0.03), (-0.05, 0.13, -0.085), 0.0045, "sig_dark", 8, 0.0)
    p.torus((-0.05, 0.13, -0.09), 0.026, 0.0042, "sig_dark", "z", 20, 6)
    # Aufkleber der Marke und zwei Schrauben je Tasche
    for s in (-1, 1):
        p.box((0, s * 0.19, -0.028), (0.036, 0.05, 0.012), "gas_yellow", 0.004)
        for t in (-1, 1):
            p.cyl((0, s * 0.19 + t * 0.013, -0.036), 0.005, 0.005, "steel", "z", seg=8, r=0.0)
    ob = p.build(45)
    ob["tip"] = [TIP.x, TIP.y, TIP.z]
    ob["pocket"] = POCKET
    limb("LimbUp", 1)
    limb("LimbDown", -1)


SHAFT = 0.70


def arrow():
    """Saugnapfpfeil: Ursprung ist die Mitte des Saugnapfs, der Schaft zeigt nach +Z."""
    p = Model("Arrow")
    p.cyl((0, 0, 0.05 + SHAFT / 2), 0.0095, SHAFT, "od_straw", "z", seg=10, r=0.002)
    # Saugnapf aus rotem Gummi, innen hohl
    p.turned([(0.0, 0.047), (0.004, 0.049), (0.012, 0.042), (0.026, 0.022), (0.036, 0.0145), (0.075, 0.0135), (0.08, 0.0),
              ], "gas_red", (0, 0, 0), "z", 20)
    p.turned([(0.001, 0.0), (0.0012, 0.046), (0.0, 0.047)], "sig_red", (0, 0, 0), "z", 20)
    for z in (0.1, 0.108, 0.6, 0.608):
        p.cyl((0, 0, z), 0.0112, 0.005, "ink", "z", seg=10, r=0.0)
    # drei dicke Federn, eine davon als Leitfeder in anderer Farbe
    end = 0.05 + SHAFT
    for k, mat in enumerate(("gas_yellow", "gas_teal", "gas_teal")):
        a = math.pi / 2 + math.tau * k / 3
        c, s = math.cos(a), math.sin(a)
        outline = [(end - 0.175, 0.008), (end - 0.135, 0.040), (end - 0.03, 0.048), (end - 0.012, 0.040), (end - 0.022, 0.008)]
        across = Vector((-s, c, 0))
        p.merge(lib.prism(lib.rounded(outline, 0.006, 2), lib.Z, (c, s, 0), across, -0.0022, 0.0022), mat)
    p.turned([(0.0, 0.0), (0.0, 0.0115), (0.012, 0.0115), (0.022, 0.0085), (0.022, 0.0)], "ink", (0, 0, end - 0.006), "z", 10)
    ob = p.build(45)
    ob["nock"] = [0, 0, end + 0.012]


# --- Ziele ------------------------------------------------------------------------------------------

def rings_on(q, r, z0=0.0):
    """Fünf Ringe, jeder ein bisschen erhaben: ohne Flimmern und mit Kante."""
    for k, mat in enumerate(RINGS):
        q.cyl((0, 0, z0 + 0.004 + k * 0.004), r * (1.0 - k / 5), 0.008 + k * 0.008, mat, "z", seg=36, r=0.002)


def shoe(p, x, y, z, mat, s=1.0):
    """Turnschuh, Spitze nach vorn (+Z), Sohle auf y."""
    sole = [(-0.085, -0.10), (0.085, -0.10), (0.095, 0.10), (0.06, 0.2), (-0.06, 0.2), (-0.095, 0.10)]
    top = [(-0.075, -0.09), (0.075, -0.09), (0.085, 0.10), (0.05, 0.185), (-0.05, 0.185), (-0.085, 0.10)]
    p.merge(lib.prism(lib.rounded([(x + a * s, z + b * s) for a, b in sole], 0.03 * s, 3), lib.X, lib.Z, lib.Y, y, y + 0.045 * s), "sig_white")
    p.merge(lib.prism(lib.rounded([(x + a * s, z + b * s) for a, b in top], 0.03 * s, 3), lib.X, lib.Z, lib.Y, y + 0.04 * s, y + 0.10 * s), mat)
    p.cyl((x, y + 0.13 * s, z - 0.035 * s), 0.068 * s, 0.12 * s, mat, seg=14, r=0.02 * s)
    for k in range(3):
        p.box((x, y + 0.106 * s + k * 0.004, z + (0.05 + k * 0.035) * s), (0.085 * s, 0.012 * s, 0.014 * s), "sig_white", 0.004, seg=1)


def target(i, r, hip, shoe_mat, sock_mat, extra):
    """Strohscheibe mit Beinen und Armen. Ursprung: Mitte der Scheibe, Vorderseite +Z; hip = Beinlänge
    ab Unterkante der Scheibe bis zum Boden."""
    name = "Target%d" % i
    p = Model(name)
    # Strohrolle: gewickelte Lagen
    for k in range(4):
        p.cyl((0, 0, -0.035 - k * 0.045), r + 0.035 - (0.012 if k % 2 else 0.0), 0.05, "od_straw" if k % 2 == 0 else "land_straw", "z", seg=36, r=0.014)
    rings_on(p, r)
    p.torus((0, 0, -0.095), r + 0.034, 0.014, "ind_rope", "z", 36, 6)
    # Rückseite: Spirale und Schulterband
    for q in (0.75, 0.5, 0.25):
        p.torus((0, 0, -0.195), r * q, 0.016, "land_straw_dark", "z", 28, 6)
    extra(p, r)
    # Schild mit der Kennzahl auf zwei Latten
    top = r + 0.30
    for s in (-1, 1):
        p.box((s * r * 0.52, r + 0.06, -0.13), (0.045, 0.46, 0.03), "land_plank", 0.006, seg=1)
    w = max(1.0, r * 1.75)
    p.box((0, top, -0.09), (w, 0.29, 0.05), "land_white", 0.02)
    p.box((0, top, -0.092), (w + 0.05, 0.34, 0.036), "land_plank_dark", 0.02)
    ob = p.build(45)
    ob["texts"] = {"kpi": [0, top, -0.0635, 0, 0, w - 0.1, 0.21]}
    ob["feet"] = r + 0.035 + hip
    ob["radius"] = r
    # Beine: Ursprung an der Hüfte
    for s, leg in ((-1, "LegL"), (1, "LegR")):
        x = s * r * 0.42
        y0 = -math.sqrt((r + 0.03) ** 2 - x * x)
        ground = -(r + 0.035 + hip)
        q = Model("%s%d" % (leg, i), parent=name, origin=(x, y0 + 0.02, -0.09))
        if i == 2:                                               # „stretch goal“ läuft auf Stelzen
            q.cyl((x, (y0 + ground) / 2 + 0.25, -0.09), 0.045, y0 - ground - 0.3, "home_skin", seg=12, r=0.01)
            peg = ground + 0.42
            q.box((x, (ground + peg + 0.5) / 2, -0.17), (0.055, peg + 0.5 - ground, 0.05), "land_log", 0.01, seg=1)
            q.box((x, peg - 0.03, -0.09), (0.13, 0.05, 0.2), "land_log", 0.012, seg=1)
            q.cyl((x, ground + 0.03, -0.17), 0.042, 0.06, "ink", seg=10, r=0.008)
            for y in (peg + 0.16, peg + 0.36):
                q.torus((x, y, -0.13), 0.062, 0.012, "od_red", "y", 14, 6)
            shoe(q, x, peg, -0.09, shoe_mat, 0.9)
        else:
            q.cyl((x, (y0 + ground) / 2 + 0.05, -0.09), 0.05, y0 - ground - 0.08, "home_skin", seg=12, r=0.01)
            q.cyl((x, ground + 0.2, -0.105), 0.058, 0.12, sock_mat, seg=14, r=0.01)
            q.cyl((x, ground + 0.235, -0.105), 0.0605, 0.022, "sig_white", seg=14, r=0.004)
            shoe(q, x, ground, -0.07, shoe_mat, 1.0)
        q.build(45)
    # Arme: Ursprung an der Schulter, hängen herab
    for s, arm in ((-1, "ArmL"), (1, "ArmR")):
        x, y = s * (r + 0.02) * 0.98, 0.1 * r
        q = Model("%s%d" % (arm, i), parent=name, origin=(x, y, -0.09))
        noodle(q, [(x, y, -0.09), (x + s * 0.06, y - 0.09, -0.085), (x + s * 0.09, y - 0.2, -0.07), (x + s * 0.085, y - 0.31, -0.04)], 0.036, "home_skin")
        q.turned([(-0.07, 0.0), (-0.055, 0.045), (0.0, 0.064), (0.05, 0.05), (0.066, 0.0)], "sig_white", (x + s * 0.085, y - 0.355, -0.035), "y", 14)
        q.turned([(-0.03, 0.0), (-0.02, 0.022), (0.02, 0.022), (0.03, 0.0)], "sig_white", (x + s * 0.03, y - 0.345, -0.005), "y", 10)
        q.torus((x + s * 0.086, y - 0.30, -0.043), 0.036, 0.012, sock_mat, "y", 14, 6)
        q.build(45)


def sweatband(p, r):
    """„Quick win“: Schweißband quer über die Strohkante."""
    n = 14
    for k in range(n):
        a = math.radians(40 + 100 * (k + 0.5) / n)
        p.box(((r + 0.045) * math.cos(a), (r + 0.045) * math.sin(a), -0.05), (0.075, 0.022, 0.085), "gas_red", 0.006, rot=(0, 0, a - math.pi / 2), seg=1)


def rucksack(p, r):
    """„Quarterly goal“ trägt sein Quartal auf dem Rücken."""
    p.box((0, -0.05, -0.30), (0.46, 0.52, 0.22), "od_blue", 0.07)
    p.box((0, -0.16, -0.42), (0.36, 0.24, 0.08), "land_blue", 0.03)
    p.box((0, 0.17, -0.31), (0.48, 0.1, 0.24), "land_blue", 0.04)
    for s in (-1, 1):
        p.box((s * 0.15, 0.05, -0.215), (0.05, 0.46, 0.03), "ink", 0.01, seg=1)
    p.turned([(-0.12, 0.0), (-0.12, 0.05), (0.08, 0.05), (0.1, 0.03), (0.14, 0.03), (0.14, 0.0)], "gas_teal", (0.27, -0.1, -0.30), "y", 12)


def propeller(p, r):
    """„Stretch goal“ will hoch hinaus: ein kleiner Propeller hinter dem Schild."""
    p.cyl((0, r + 0.52, -0.09), 0.018, 0.2, "steel", seg=8)
    p.turned([(-0.03, 0.0), (-0.02, 0.05), (0.02, 0.05), (0.05, 0.0)], "gas_red", (0, r + 0.63, -0.09), "y", 12)
    for a in range(3):
        c, s = math.cos(a * math.tau / 3), math.sin(a * math.tau / 3)
        p.box((c * 0.17, r + 0.635, -0.09 + s * 0.17), (0.3, 0.012, 0.075), "gas_yellow", 0.005, rot=(0.3, -a * math.tau / 3, 0), seg=1)


def walk(i, half):
    """Laufsteg: Oberkante y = 0, Pfähle reichen tief in den Boden. An den Enden Prellböcke."""
    p = Model("Walk%d" % i)
    wide = 0.86
    x = -half
    while x < half - 0.02:
        w = min(0.19 + dice.random() * 0.05, half - x)
        z = dice.uniform(-0.03, 0.03)
        p.box((x + w / 2, -0.025 + dice.uniform(-0.004, 0.004), z), (w - 0.014, 0.05, wide + dice.uniform(-0.05, 0.07)), dice.choice(WOODS), 0.01, seg=1)
        x += w
    for s in (-1, 1):
        p.box((0, -0.10, s * wide * 0.36), (half * 2 - 0.1, 0.1, 0.07), "land_plank_dark", 0.01, seg=1)
    n = max(2, round(half * 2 / 1.7))
    for k in range(n + 1):
        px = -half + 0.12 + (half * 2 - 0.24) * k / n
        for s in (-1, 1):
            p.cyl((px, -0.88, s * wide * 0.42), 0.055, 1.66, "land_log", seg=10, r=0.01)
    for s in (-1, 1):
        e = s * (half - 0.05)
        p.box((e, 0.28, 0), (0.1, 0.16, wide * 0.9), "sig_red", 0.02, seg=1)
        for k in range(3):
            p.box((e, 0.28, (k - 1) * 0.27), (0.104, 0.162, 0.1), "sig_white", 0.02, seg=1)
        for t in (-1, 1):
            p.box((e, 0.1, t * wide * 0.36), (0.09, 0.32, 0.09), "land_plank_dark", 0.01, seg=1)
    # Schild mit der Entfernung an der Vorderkante
    sx = -half + 0.75
    p.box((sx, -0.02, wide / 2 + 0.09), (0.78, 0.34, 0.035), "land_white", 0.02)
    p.box((sx, -0.02, wide / 2 + 0.075), (0.84, 0.40, 0.03), "land_plank_dark", 0.02)
    ob = p.build(45)
    ob["texts"] = {"distance": [sx, -0.02, wide / 2 + 0.109, 0, 0, 0.66, 0.24]}


def buoy():
    """„North Star Metric“: Ursprung ist die Mitte der Scheibe, das Wasser steht 2,95 m darunter."""
    r, low = 0.95, -2.95
    p = Model("Buoy")
    # Schwimmring in Rot und Weiß
    n = 24
    for k in range(n):
        a0, a1 = math.tau * k / n, math.tau * (k + 1) / n + 0.004
        rows = []
        for a in (a0, (a0 + a1) / 2, a1):
            rows.append([((1.02 + 0.36 * math.cos(b)) * math.cos(a), low + 0.1 + 0.36 * math.sin(b), (1.02 + 0.36 * math.cos(b)) * math.sin(a))
                         for b in (math.tau * j / 12 for j in range(12))])
        p.loft(rows, "sig_red" if (k // 3) % 2 == 0 else "sig_white")
    p.cyl((0, low + 0.2, 0), 0.86, 0.36, "sig_dark", seg=24, r=0.04)
    p.turned([(low + 0.36, 0.0), (low + 0.36, 0.62), (low + 0.6, 0.5), (low + 0.95, 0.24), (low + 1.05, 0.0)], "sig_yellow", (0, 0, 0), "y", 20)
    for a in (0.4, 0.4 + math.tau / 3, 0.4 + 2 * math.tau / 3):
        p.rod((0.55 * math.cos(a), low + 0.4, 0.55 * math.sin(a)), (0.09 * math.cos(a), low + 2.0, -0.24 + 0.09 * math.sin(a)), 0.035, "sig_zinc", 8)
    p.cyl((0, low + 2.1, -0.24), 0.06, 2.6, "sig_zinc", seg=12)
    # Stern hinter der Scheibe
    star = []
    for k in range(10):
        q = 1.62 if k % 2 == 0 else 0.86
        a = math.pi / 2 + math.pi * k / 5
        star.append((q * math.cos(a), q * math.sin(a)))
    p.plate(star, "od_gold", -0.16, -0.04, 0.12, 4)
    p.plate([(x * 1.05, y * 1.05) for x, y in star], "sig_yellow", -0.13, -0.08, 0.12, 4)
    rings_on(p, r)
    p.cyl((0, 0, -0.02), r + 0.03, 0.05, "sig_white", "z", seg=36, r=0.01)
    # Schild am Ring, Möwe obenauf
    p.box((0, low + 0.72, 0.62), (1.5, 0.3, 0.05), "sig_white", 0.02, rot=(-0.28, 0, 0))
    gull(p, (0.0, 1.62, -0.1))
    ob = p.build(45)
    ob["texts"] = {"name": [0, low + 0.728, 0.652, 0, -0.28, 1.36, 0.2]}
    ob["radius"] = r
    ob["water"] = low
    p = Model("BuoyLamp", parent="Buoy")
    p.turned([(low + 1.02, 0.0), (low + 1.02, 0.1), (low + 1.12, 0.13), (low + 1.22, 0.09), (low + 1.25, 0.0)], "sig_lens", (0, 0, 0.18), "y", 14)
    p.build(45)


def gull(p, at):
    x, y, z = at
    p.turned([(-0.17, 0.0), (-0.12, 0.045), (0.0, 0.085), (0.1, 0.07), (0.17, 0.02), (0.2, 0.0)], "sig_white", (x, y + 0.13, z), "x", 14)
    p.turned([(-0.05, 0.0), (-0.03, 0.048), (0.02, 0.055), (0.055, 0.0)], "sig_white", (x - 0.13, y + 0.24, z), "x", 12)
    p.turned([(-0.05, 0.0), (0.0, 0.016), (0.0, 0.0)], "sig_yellow", (x - 0.185, y + 0.235, z), "x", 8)
    for s in (-1, 1):
        p.box((x + 0.05, y + 0.15, z + s * 0.075), (0.25, 0.09, 0.022), "sig_grey", 0.01, rot=(0, 0, -0.15), seg=1)
        p.rod((x, y - 0.02, z + s * 0.03), (x, y + 0.07, z + s * 0.03), 0.007, "sig_yellow", 6, 0.0)
        p.cyl((x - 0.15, y + 0.255, z + s * 0.043), 0.009, 0.01, "ink", "z", seg=8, r=0.0)


# --- Unterstand ---------------------------------------------------------------------------------------

DECK = 0.06


def stand():
    """Unterstand, Ursprung auf der Mitte der Schießlinie, nach hinten offen, vorn eine Ablage."""
    p = Model("Stand")
    # Dielen quer, etwas ungleich
    z = -0.72
    while z < 4.55:
        w = 0.2 + dice.random() * 0.05
        x = -4.55
        cut = dice.uniform(-2.5, 2.5)
        for a, b in ((-4.55 + dice.uniform(-0.05, 0.05), cut), (cut, 4.55 + dice.uniform(-0.05, 0.05))):
            p.box(((a + b) / 2, DECK - 0.03, z + w / 2), (b - a - 0.012, 0.06, w - 0.012), dice.choice(WOODS), 0.008, seg=1)
        z += w
    # Schießlinie mit Abdrücken aus drei Jahren
    p.box((0, DECK + 0.002, 0), (8.6, 0.006, 0.07), "sig_white", 0.002, seg=1)
    for x in (-2.6, 0.0, 2.6):
        for s in (-1, 1):
            p.merge(lib.prism(lib.rounded([(x + s * 0.17 + a, 0.12 + b) for a, b in ((-0.06, 0.12), (0.06, 0.12), (0.075, -0.08), (0.0, -0.14), (-0.075, -0.08))], 0.03, 3),
                              lib.X, lib.Z, lib.Y, DECK - 0.01, DECK + 0.004), "gas_yellow")
    # Pfosten und Balken
    for x in (-4.35, 4.35):
        p.box((x, 1.5, -0.45), (0.15, 3.05, 0.15), "land_log", 0.02, seg=1)
        p.box((x, 1.22, 4.35), (0.15, 2.45, 0.15), "land_log", 0.02, seg=1)
        p.box((x, 1.35, 2.0), (0.13, 2.7, 0.13), "land_log", 0.02, seg=1)
        # Seitenwand bis zur Brust, oben offen
        for k in range(4):
            p.box((x, 0.24 + k * 0.215, 3.18), (0.035, 0.2, 2.3), dice.choice(WOODS), 0.008, seg=1)
    for x in (-1.55, 1.55):
        p.box((x, 1.22, 4.35), (0.13, 2.45, 0.13), "land_log", 0.02, seg=1)
    p.box((0, 2.98, -0.45), (9.3, 0.16, 0.13), "land_log", 0.02, seg=1)
    p.box((0, 2.42, 4.35), (9.3, 0.16, 0.13), "land_log", 0.02, seg=1)
    # Rückwand links und rechts vom Eingang
    for s in (-1, 1):
        for k in range(12):
            a = s * (1.62 + k * 0.2275) + (0 if s > 0 else -0.2275)
            h = 2.3 + dice.uniform(-0.02, 0.02)
            p.box((a + 0.114, DECK + h / 2, 4.37), (0.216, h, 0.03), dice.choice(WOODS), 0.008, seg=1)
    # Sparren und Wellblech, nach hinten geneigt, mit Moos an der Kante
    slope = math.atan2(3.10 - 2.52, 4.9)
    for x in (-4.2, -2.1, 0.0, 2.1, 4.2):
        p.box((x, 2.80, 1.95), (0.08, 0.13, 5.35), "land_plank_dark", 0.01, rot=(slope, 0, 0), seg=1)
    for k in range(10):
        x = -4.5 + k * 1.0
        rust = k in (2, 7)
        wave = []
        for j in range(17):
            wave.append((x - 0.03 + 1.06 * j / 16 - 0.5, 0.022 * math.cos(math.tau * j / 4)))
        outline = wave + [(a, b - 0.012) for a, b in reversed(wave)]
        bm = lib.prism(outline, lib.X, lib.Y, lib.Z, -2.85, 2.85)
        import bmesh
        bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector((0, 2.90 + (0.012 if k % 2 else 0.0), 1.95))) @ Matrix.Rotation(slope, 4, "X"), verts=bm.verts)
        p.merge(bm, "land_rust" if rust else ("land_galv" if k % 2 else "land_galv_dark"))
    for k in range(16):
        x = dice.uniform(-4.6, 4.6)
        zz = dice.uniform(3.4, 4.6)
        yy = 2.93 - (zz - 1.95) * math.tan(slope)
        p.turned([(-0.02, 0.0), (0.0, 0.16 * dice.uniform(0.7, 1.4)), (0.05, 0.08), (0.07, 0.0)], "land_moss", (x, yy, zz), "y", 9)
    # Ablage vorn, rechts bleibt der Durchgang aufs Feld frei
    p.box((-0.75, 0.80, -0.62), (7.0, 0.05, 0.3), "od_plank", 0.015, seg=1)
    p.box((-0.75, 0.52, -0.62), (7.0, 0.14, 0.035), "land_plank", 0.01, seg=1)
    p.box((-0.75, 0.30, -0.62), (7.0, 0.14, 0.035), "land_plank_dark", 0.01, seg=1)
    for x in (-4.15, -2.4, -0.7, 1.0, 2.65):
        p.box((x, 0.40, -0.62), (0.09, 0.8, 0.09), "land_log", 0.012, seg=1)
    # Schild auf der Dachkante, zum Parkplatz gedreht
    p.box((0, 3.02, 4.86), (3.0, 0.62, 0.06), "land_barn", 0.03)
    p.box((0, 3.02, 4.845), (3.12, 0.74, 0.05), "land_white", 0.03)
    # „Days since last pivot“ an der Rückwand innen
    p.box((3.0, 1.72, 4.32), (1.9, 0.92, 0.05), "land_green", 0.03)
    p.box((3.0, 1.72, 4.335), (2.02, 1.04, 0.05), "land_white", 0.03)
    p.box((3.0, 1.52, 4.285), (0.42, 0.44, 0.03), "ink", 0.02)
    p.box((3.0, 1.52, 4.268), (0.40, 0.012, 0.006), "sig_grey", 0.0, seg=1)
    # Regal mit Teilnehmerpokalen: alle gleich groß
    p.box((-3.0, 1.62, 4.22), (2.1, 0.04, 0.26), "land_plank", 0.01, seg=1)
    for s in (-1, 1):
        p.box((-3.0 + s * 0.85, 1.55, 4.26), (0.04, 0.12, 0.18), "land_plank_dark", 0.01, seg=1)
    for k in range(6):
        cup(p, (-3.82 + k * 0.328, 1.64, 4.2), 0.9)
    p.box((-3.0, 1.44, 4.32), (1.3, 0.2, 0.03), "land_white", 0.012)
    # Bank an der Rückwand
    p.box((-3.0, 0.50, 4.05), (2.3, 0.06, 0.4), "land_plank", 0.015, seg=1)
    for x in (-3.95, -2.05):
        p.box((x, 0.27, 4.05), (0.08, 0.42, 0.34), "land_plank_dark", 0.012, seg=1)
    # Schulterband: Rettungsring an der Seitenwand
    for k in range(16):
        a0, a1 = math.tau * k / 16, math.tau * (k + 1) / 16
        rows = [[(4.24 + 0.05 * math.sin(b), 1.5 + (0.27 + 0.065 * math.cos(b)) * math.cos(a), 2.0 + (0.27 + 0.065 * math.cos(b)) * math.sin(a))
                 for b in (math.tau * j / 10 for j in range(10))] for a in (a0, (a0 + a1) / 2, a1)]
        p.loft(rows, "sig_red" if (k // 2) % 2 == 0 else "sig_white")
    # Lichterkette unter der Traufe
    pts = []
    for k in range(5):
        x0 = -4.3 + k * 1.72
        for j in range(6):
            t = j / 6
            pts.append((x0 + 1.72 * t, 2.86 - 0.17 * math.sin(math.pi * t), -0.55))
    pts.append((4.3, 2.86, -0.55))
    p.tube(pts, 0.007, "ink", 6)
    ob = p.build(45)
    ob["texts"] = {"name": [0, 3.02, 4.894, 0, 0, 2.8, 0.46], "pivot": [3.0, 1.98, 4.293, math.pi, 0, 1.75, 0.2], "days": [3.0, 1.515, 4.268, math.pi, 0, 0.34, 0.36],
                   "cups": [-3.0, 1.44, 4.303, math.pi, 0, 1.2, 0.13]}
    q = Model("StandBulbs", parent="Stand")
    for k in range(5):
        for j in (1, 2, 3, 4, 5):
            t = j / 6
            x, y = -4.3 + k * 1.72 + 1.72 * t, 2.86 - 0.17 * math.sin(math.pi * t)
            q.turned([(-0.085, 0.0), (-0.07, 0.028), (-0.04, 0.036), (0.0, 0.016), (0.005, 0.0)], "home_bulb", (x, y - 0.012, -0.55), "y", 10)
    q.build(45)


def cup(p, at, s):
    x, y, z = at
    p.turned([(0.0, 0.0), (0.0, 0.055 * s), (0.02 * s, 0.055 * s), (0.03 * s, 0.018 * s), (0.08 * s, 0.014 * s), (0.10 * s, 0.05 * s), (0.17 * s, 0.07 * s),
              (0.17 * s, 0.06 * s), (0.115 * s, 0.03 * s), (0.11 * s, 0.0)], "hall_gold", (x, y, z), "y", 14)
    for t in (-1, 1):
        p.torus((x + t * 0.075 * s, y + 0.135 * s, z), 0.026 * s, 0.006 * s, "hall_gold", "z", 12, 5)


def rack():
    """Bogenständer: Bock mit vier Haken, davor ein Köcher. Hier macht man mit. Ursprung am Boden, Vorderseite +Z."""
    p = Model("BowRack")
    for s in (-1, 1):
        for t in (-1, 1):
            p.rod((s * 1.02, 0.02, t * 0.3), (s * 0.95, 1.52, 0.0), 0.034, "land_log", 10)
        p.rod((s * 1.0, 0.45, -0.21), (s * 1.0, 0.45, 0.21), 0.026, "land_log", 8)
    p.rod((-1.1, 1.52, 0), (1.1, 1.52, 0), 0.04, "land_log", 10)
    p.rod((-1.0, 0.42, 0.02), (1.0, 0.42, 0.02), 0.028, "land_log", 10)
    spots = []
    for k in range(4):
        x = -0.72 + k * 0.48
        p.rod((x, 1.50, 0.02), (x, 1.53, 0.14), 0.013, "land_rust", 8)
        p.rod((x, 1.53, 0.14), (x, 1.57, 0.16), 0.013, "land_rust", 8)
        spots.append([x, 0.965, 0.10])
    # Schild oben
    p.box((0, 1.82, 0), (1.5, 0.34, 0.045), "land_white", 0.02)
    p.box((0, 1.82, -0.012), (1.58, 0.42, 0.036), "land_plank_dark", 0.02)
    for s in (-1, 1):
        p.box((s * 0.55, 1.62, -0.015), (0.05, 0.3, 0.03), "land_plank_dark", 0.008, seg=1)
    ob = p.build(45)
    ob["bows"] = {"bow%d" % k: at for k, at in enumerate(spots)}
    ob["texts"] = {"rack": [0, 1.82, 0.0245, 0, 0, 1.36, 0.22]}


def quiver():
    """Ein Rest Abflussrohr als Köcher; die Pfeile stecken schief. Ursprung am Boden."""
    p = Model("Quiver")
    p.cyl((0, 0.27, 0), 0.135, 0.54, "sig_box", seg=20, r=0.012)
    p.cyl((0, 0.545, 0), 0.155, 0.08, "sig_box", seg=20, r=0.012)
    p.cyl((0, 0.588, 0), 0.122, 0.006, "ink", seg=20, r=0.0)
    p.box((0, 0.33, 0.131), (0.16, 0.13, 0.012), "note", 0.004, rot=(0, 0, 0.09), seg=1)
    p.build(45)


def board():
    """Anzeigetafel mit Klappen, zwischen zwei Baumstämmen. Vorderseite +Z, Ursprung am Boden."""
    p = Model("Board")
    w, low, high = 4.6, 1.02, 3.78
    for s in (-1, 1):
        x = s * (w / 2 + 0.12)
        p.turned([(-0.6, 0.0), (-0.6, 0.15), (0.05, 0.145), (2.0, 0.125), (4.2, 0.115), (4.25, 0.09), (4.25, 0.0)], "land_log", (x, 0, 0), "y", 14)
        for y, a in ((1.3, 0.7), (2.9, 3.9)):
            p.rod((x, y, 0), (x + 0.24 * math.cos(a), y + 0.13, 0.24 * math.sin(a)), 0.035, "land_log", 8)
        p.torus((x, low + 0.1, 0), 0.142, 0.018, "ind_rope", "y", 18, 6)
        p.torus((x, high - 0.1, 0), 0.132, 0.018, "ind_rope", "y", 18, 6)
    p.box((0, (low + high) / 2, 0), (w, high - low, 0.16), "sig_dark", 0.04)
    for y in (low, high):
        p.box((0, y, 0), (w + 0.1, 0.12, 0.24), "land_plank", 0.02, seg=1)
    # Kopfleiste aus einem alten Boot
    hull = [(-2.35, 3.88), (2.05, 3.88), (2.62, 4.40), (-2.5, 4.40)]
    p.merge(lib.prism(lib.rounded(hull, 0.06, 3), lib.X, lib.Y, lib.Z, -0.10, 0.10), "gas_teal")
    p.merge(lib.prism(lib.rounded([(-2.52, 4.36), (2.64, 4.36), (2.70, 4.47), (-2.55, 4.47)], 0.03, 2), lib.X, lib.Y, lib.Z, -0.13, 0.13), "land_white")
    cell = (0.222, 0.40)
    rows = [3.42, 2.93, 2.44, 1.95, 1.46]
    with p.on("+z", (0, 0, 0.08)) as q:
        for y in rows:
            for k in range(20):
                x = (k - 9.5) * cell[0]
                q.plate(rect(x, y, cell[0] - 0.024, cell[1]), "ink", 0.0, 0.014, 0.02, 2)
                q.quads([(x, y, cell[0] - 0.028, 0.009)], "sig_dark", 0.0150)
    # Rückseite: Bretter
    for k in range(9):
        p.box((-2.05 + k * 0.512, (low + high) / 2, -0.10), (0.5, high - low - 0.1, 0.03), dice.choice(WOODS), 0.008, seg=1)
    # Zwei Strahler
    for x in (-1.4, 1.4):
        p.rod((x, 4.47, 0.05), (x, 4.66, 0.52), 0.022, "steel", 8)
        p.cyl((x, 4.62, 0.55), 0.10, 0.15, "ink", "y", r2=0.06, seg=14, rot=(-0.5, 0, 0))
        p.cyl((x, 4.548, 0.585), 0.082, 0.02, "light", "y", seg=14, r=0.0, rot=(-0.5, 0, 0))
    ob = p.build(45)
    texts = {"head": [-0.05, 4.12, 0.104, 0, 0, 4.0, 0.34]}
    for k, y in enumerate(rows):
        texts["row%d" % k] = [0, y, 0.098, 0, 0, cell[0] * 20, cell[1]]
    ob["texts"] = texts


# --- Wind und Weg ----------------------------------------------------------------------------------------

FLAG_PARTS = 5


def flag():
    """Fahne an langer Stange. Das Tuch besteht aus Streifen hintereinander: Das Spiel lässt sie wehen."""
    top = 3.6
    p = Model("Flag")
    p.cyl((0, top / 2 - 0.3, 0), 0.032, top + 0.6, "sig_white", seg=12, r2=0.024)
    for k in range(5):
        p.cyl((0, 0.35 + k * 0.7, 0), 0.0345, 0.35, "sig_red", seg=12, r=0.0)
    p.turned([(0.0, 0.0), (0.0, 0.05), (0.05, 0.07), (0.1, 0.05), (0.12, 0.0)], "od_gold", (0, top, 0), "y", 14)
    p.build(45)
    long, up = 1.5, 0.62
    parent = "Flag"
    for k in range(FLAG_PARTS):
        a, b = long * k / FLAG_PARTS, long * (k + 1) / FLAG_PARTS
        x0 = 0.03 + a
        q = Model("Cloth%d" % k, parent=parent, origin=(x0, top - 0.06, 0))
        ha, hb = up * (1 - 0.35 * k / FLAG_PARTS), up * (1 - 0.35 * (k + 1) / FLAG_PARTS)
        mid = top - 0.06 - up / 2
        over = 0.012 if k < FLAG_PARTS - 1 else 0.0
        q.merge(lib.prism([(x0 - 0.004, mid - ha / 2), (x0 + b - a + over, mid - hb / 2), (x0 + b - a + over, mid + hb / 2), (x0 - 0.004, mid + ha / 2)],
                          lib.X, lib.Y, lib.Z, -0.007, 0.007), "car_orange" if k % 2 == 0 else "sig_white")
        q.build(30)
        parent = "Cloth%d" % k


def arch():
    """Tor zwischen Parkplatz und Stand: Schild zwischen zwei Stämmen, darin steckt ein Riesenpfeil. Vorderseite +Z."""
    p = Model("Arch")
    for s in (-1, 1):
        x = s * 2.3
        p.turned([(-0.6, 0.0), (-0.6, 0.17), (0.1, 0.165), (3.4, 0.13), (3.45, 0.10), (3.45, 0.0)], "land_log", (x, 0, 0), "y", 14)
        p.rod((x, 2.1, 0), (x - s * 0.62, 2.78, 0), 0.06, "land_log", 10)
        for k in range(3):
            a = dice.uniform(0, math.tau)
            p.turned([(-0.05, 0.0), (0.0, 0.16), (0.1, 0.11), (0.15, 0.0)], "land_stone", (x + 0.24 * math.cos(a + k * 2.1), 0.0, 0.24 * math.sin(a + k * 2.1)), "y", 8)
    p.rod((-2.75, 2.85, 0), (2.75, 2.85, 0), 0.085, "land_log", 12)
    p.box((0, 3.36, 0.02), (4.1, 0.78, 0.08), "land_barn", 0.03)
    p.box((0, 3.36, 0.0), (4.24, 0.92, 0.06), "land_white", 0.03)
    # Riesenpfeil durch das Schild
    with p.placed(Matrix.Translation(Vector((1.72, 3.72, 0.10))) @ Matrix.Rotation(0.5, 4, "Y") @ Matrix.Rotation(-0.42, 4, "X")) as q:
        q.turned([(0.0, 0.0), (0.0, 0.20), (0.03, 0.205), (0.07, 0.15), (0.13, 0.075), (0.18, 0.055), (0.32, 0.052), (0.34, 0.0)], "gas_red", (0, 0, 0), "z", 20)
        q.cyl((0, 0, 1.0), 0.034, 1.5, "od_straw", "z", seg=12)
        for k, mat in enumerate(("gas_yellow", "gas_teal", "gas_teal")):
            a = math.pi / 2 + math.tau * k / 3
            c, s = math.cos(a), math.sin(a)
            q.merge(lib.prism(lib.rounded([(1.25, 0.03), (1.38, 0.17), (1.68, 0.2), (1.75, 0.17), (1.71, 0.03)], 0.02, 2), lib.Z, (c, s, 0), (-s, c, 0), -0.01, 0.01), mat)
    ob = p.build(45)
    ob["texts"] = {"name": [-0.12, 3.44, 0.064, 0, 0, 3.4, 0.36], "sub": [-0.12, 3.12, 0.064, 0, 0, 3.4, 0.15]}


def fence():
    """Zwei Meter Weidezaun, Pfosten am Anfang (x = 0), Holme bis x = 2."""
    p = Model("Fence")
    p.turned([(-0.5, 0.0), (-0.5, 0.07), (0.86, 0.06), (0.9, 0.035), (0.9, 0.0)], "land_log", (0, 0, 0), "y", 10)
    p.rod((-0.02, 0.70, 0.01), (2.02, 0.67, -0.01), 0.038, "land_plank", 8)
    p.rod((-0.02, 0.36, -0.01), (2.02, 0.39, 0.01), 0.036, "land_plank_dark", 8)
    p.build(45)


def bales():
    """Drei Strohballen, einer schräg obendrauf. Ursprung am Boden."""
    p = Model("Bales")

    def bale(at, yaw):
        with p.placed(Matrix.Translation(Vector(at)) @ Matrix.Rotation(yaw, 4, "Y")) as q:
            q.box((0, 0.22, 0), (0.98, 0.44, 0.5), "land_straw", 0.05)
            for x in (-0.24, 0.24):
                q.box((x, 0.22, 0), (0.018, 0.452, 0.512), "ind_rope", 0.004, seg=1)
            for k in range(14):
                a, y = dice.uniform(-0.46, 0.46), dice.uniform(0.03, 0.42)
                z = 0.25 * dice.choice((-1, 1))
                q.rod((a, y, z), (a + dice.uniform(-0.1, 0.1), y + dice.uniform(-0.05, 0.05), z * dice.uniform(1.1, 1.3)), 0.005, "land_straw_dark", 4, 0.0)

    bale((-0.52, 0, 0.0), 0.05)
    bale((0.53, 0, 0.04), -0.08)
    bale((0.03, 0.44, 0.0), 0.35)
    p.build(45)


def retired():
    """„Page views“, im Ruhestand: Scheibe im Liegestuhl am Ufer, Sonnenbrille, Gips am Bein. Blickt nach +Z."""
    p = Model("Retired")
    # Liegestuhl
    for s in (-1, 1):
        x = s * 0.52
        p.rod((x, 0.02, 0.75), (x, 1.15, -0.72), 0.026, "land_plank", 8)
        p.rod((x, 0.02, -0.62), (x, 0.62, 0.66), 0.026, "land_plank", 8)
        p.rod((x * 1.04, 0.55, -0.35), (x * 1.04, 0.56, 0.32), 0.03, "land_plank", 8)
    p.rod((-0.56, 1.14, -0.71), (0.56, 1.14, -0.71), 0.026, "land_plank", 8)
    p.rod((-0.56, 0.58, 0.62), (0.56, 0.58, 0.62), 0.026, "land_plank", 8)
    sling = [(0, 1.12, -0.70), (0, 0.62, -0.42), (0, 0.38, -0.05), (0, 0.42, 0.35), (0, 0.57, 0.61)]
    for k in range(5):
        x = (k - 2) * 0.2
        lib.ribbon(p, [(x, y, z) for _, y, z in sling], 0.202, 0.016, "od_blue" if k % 2 == 0 else "sig_white")
    # Scheibe, zurückgelehnt
    with p.placed(Matrix.Translation(Vector((0, 0.95, -0.26))) @ Matrix.Rotation(-0.52, 4, "X")) as q:
        for k in range(3):
            q.cyl((0, 0, -0.03 - k * 0.045), 0.50 - (0.012 if k % 2 else 0), 0.05, "od_straw" if k % 2 == 0 else "land_straw", "z", seg=32, r=0.014)
        rings_on(q, 0.47)
        for s in (-1, 1):                                                # Sonnenbrille
            q.plate(lib.rounded(rect(s * 0.15, 0.13, 0.24, 0.17), 0.05, 4), "ink", 0.045, 0.066)
        q.box((0, 0.17, 0.056), (0.1, 0.03, 0.02), "ink", 0.006, seg=1)
        for a in (0.5, 2.0, 4.1):                                        # Pflaster über alten Treffern
            with q.placed(Matrix.Translation(Vector((0.33 * math.cos(a), 0.33 * math.sin(a) - 0.05, 0.036))) @ Matrix.Rotation(a, 4, "Z")) as z:
                z.box((0, 0, 0), (0.15, 0.045, 0.012), "home_skin", 0.004, seg=1)
                z.box((0, 0, 0.003), (0.045, 0.042, 0.012), "sig_white", 0.004, seg=1)
    # Beine: eins mit Gips auf der Kühlbox
    noodle(p, [(-0.2, 0.55, 0.0), (-0.21, 0.66, 0.35), (-0.22, 0.52, 0.68), (-0.22, 0.2, 0.84)], 0.05, "home_skin")
    shoe(p, -0.22, 0.02, 0.88, "gas_teal", 0.95)
    noodle(p, [(0.2, 0.55, 0.0), (0.22, 0.63, 0.4), (0.23, 0.6, 0.75)], 0.055, "home_skin")
    p.rod((0.225, 0.62, 0.55), (0.24, 0.56, 1.15), 0.095, "sig_white", 14)
    p.rod((0.24, 0.555, 1.12), (0.24, 0.68, 1.17), 0.085, "sig_white", 14)
    p.box((0.24, 0.23, 1.02), (0.46, 0.34, 0.34), "od_red", 0.04)
    p.box((0.24, 0.42, 1.02), (0.48, 0.09, 0.36), "sig_white", 0.03)
    # Arme: hinter dem Kopf und mit Limonade
    noodle(p, [(-0.48, 0.98, -0.3), (-0.72, 1.12, -0.38), (-0.62, 1.33, -0.48), (-0.42, 1.37, -0.47)], 0.036, "home_skin")
    p.turned([(-0.07, 0.0), (-0.055, 0.045), (0.0, 0.064), (0.05, 0.05), (0.066, 0.0)], "sig_white", (-0.33, 1.36, -0.45), "x", 14)
    noodle(p, [(0.48, 0.95, -0.28), (0.66, 0.74, -0.12), (0.62, 0.66, 0.16)], 0.036, "home_skin")
    p.turned([(-0.06, 0.0), (-0.05, 0.05), (0.02, 0.06), (0.06, 0.0)], "sig_white", (0.62, 0.68, 0.2), "y", 12)
    p.turned([(0.0, 0.0), (0.0, 0.034), (0.16, 0.046), (0.16, 0.038), (0.13, 0.036), (0.13, 0.0)], "gas_yellow", (0.62, 0.70, 0.22), "y", 14)
    p.rod((0.63, 0.82, 0.22), (0.66, 0.94, 0.18), 0.006, "sig_red", 6, 0.0)
    # Schild im Sand
    p.box((-0.98, 0.42, 0.55), (0.045, 0.9, 0.03), "land_plank", 0.006, rot=(0, 0, 0.06), seg=1)
    p.box((-0.97, 0.78, 0.575), (0.92, 0.34, 0.03), "land_white", 0.015, rot=(0, 0, 0.06))
    ob = p.build(45)
    ob["texts"] = {"kpi": [-0.97, 0.84, 0.594, 0, 0, 0.8, 0.13], "note": [-0.965, 0.70, 0.594, 0, 0, 0.8, 0.09]}


def spot():
    """Alter Autoscheinwerfer auf einem Holzpflock, strahlt abends auf den Laufweg. Leuchtet nach −Z, Ursprung am Boden."""
    p = Model("Spot")
    p.cyl((0, 0.10, 0), 0.045, 0.46, "land_log", seg=10, r2=0.05)
    p.box((0, 0.335, 0), (0.10, 0.02, 0.10), "steel", 0.006, seg=1)
    p.turned([(0.10, 0.0), (0.085, 0.055), (0.02, 0.105), (-0.07, 0.125), (-0.075, 0.0)], "ink", (0, 0.45, 0), "z", 18)
    p.torus((0, 0.45, -0.075), 0.120, 0.012, "steel", "z", 20, 8)
    p.cyl((0, 0.45, -0.080), 0.110, 0.012, "light", "z", seg=18, r=0.0)
    p.build(45)


stage = lib.Stage("SWF_Archery", "archery.glb", "Archery")
bow()
arrow()
target(0, 0.50, 0.40, "gas_red", "gas_red", sweatband)
target(1, 0.60, 0.52, "od_blue", "gas_yellow", rucksack)
target(2, 0.72, 1.30, "gas_teal", "od_red", propeller)
walk(0, 2.75)
walk(1, 3.85)
walk(2, 6.75)
buoy()
stand()
rack()
quiver()
board()
flag()
arch()
fence()
bales()
retired()
spot()
tech.shelve(0.8)
result = stage.finish()
print("ARCHERY", {k: v for k, v in result.items() if k != "parts"})
if "--preview" in sys.argv:
    folder = sys.argv[sys.argv.index("--preview") + 1]
    lib.tint_material()                       # erwartet closeups, hier nutzt es kein Modell
    limbs = ["LimbUp", "LimbDown"]
    kinds = ("Leg", "Arm")
    lib.closeups(stage, folder, {"bogen": ["Bow"] + limbs, "pfeil": ["Arrow"]}, (-0.8, 0.15, 0.5))
    lib.closeups(stage, folder, {"ziel%d" % i: ["Target%d" % i] + ["%s%s%d" % (k, s, i) for k in kinds for s in "LR"] for i in range(3)}, (0.35, 0.12, 1.0))
    lib.closeups(stage, folder, {"boje": ["Buoy", "BuoyLamp"], "tafel": ["Board"], "tor": ["Arch"], "ruhestand": ["Retired"]}, (0.3, 0.15, 1.0))
    lib.closeups(stage, folder, {"stand": ["Stand", "StandBulbs"], "steg": ["Walk0"], "staender": ["BowRack"]}, (0.35, 0.3, -1.0))
    lib.closeups(stage, folder, {"stand_hinten": ["Stand", "StandBulbs"], "zaun": ["Fence"], "ballen": ["Bales"], "koecher": ["Quiver"], "strahler": ["Spot"],
                                 "fahne": ["Flag"] + ["Cloth%d" % k for k in range(FLAG_PARTS)]}, (-0.5, 0.3, 0.9))
