"""Pfannkuchenturm „Full Stack“ am Mesa Diner: Podest mit Teller, Kranmast, Greifer, Lagen, Tafel → stack.glb.

    blender -b --factory-startup -P tools/blender/build_stack.py -- --preview <ordner>

Aufgestellt wird alles von world/stack/stack_place.gd. Koordinaten des Platzes: Mitte des Tellers bei
(0, PLATE, 0), davor (+Z) stehen die Spieler, dahinter der Mast. Die Lagen heißen wie ihre id in
data/stack/*.tres, Ursprung unten in der Mitte; Radius und Höhe stehen dort (test_stack_place.gd vergleicht).
Schriften schreibt das Spiel an die Plätze im Extra „texts“ (id -> x, y, z, Drehung um Y, Neigung, Breite, Höhe).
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

dice = random.Random(8)
PLATE = 0.92                 # Oberseite des Tellers
FLOOR = 0.12                 # Podest
MAST_Z = -1.35
MAST = 8.1                   # Höhe des Masts
ROPE = 1.5                   # vom Drehpunkt bis zur Unterseite des Greifers


def tilt(at, yaw=0.0, pitch=0.0, roll=0.0):
    return Matrix.Translation(Vector(at)) @ Matrix.Rotation(yaw, 4, "Y") @ Matrix.Rotation(pitch, 4, "X") @ Matrix.Rotation(roll, 4, "Z")


def blob(p, profile, mat, seg=36, wobble=0.0, waves=5, phase=0.0, c=(0, 0, 0)):
    """Liegender Drehkörper mit leicht unrundem Rand; profile: [(Höhe, Radius)] von unten nach oben."""
    rings = []
    for y, r in profile:
        ring = []
        for k in range(seg):
            a = math.tau * k / seg
            f = 1.0 + wobble * (math.sin(a * waves + phase) + 0.6 * math.sin(a * (waves + 3) + phase * 2.1)) / 1.6
            ring.append((c[0] + r * f * math.cos(a), c[1] + y, c[2] - r * f * math.sin(a)))
        rings.append(ring)
    p.loft(rings, mat)


# --- Lagen ----------------------------------------------------------------------------------------------

def pancake(p, r, h, side, top, rim, phase=0.0):
    """Pfannkuchen: heller Rand, goldbraune Oberseite mit dunklerem Ring und Bläschen."""
    e = max(r / 0.42, 1.0)                                   # Abstand der Schichten wächst mit, sonst flimmern sie
    blob(p, [(0.0, r * 0.86), (h * 0.10, r * 0.95), (h * 0.36, r * 0.985), (h * 0.62, r * 0.985), (h * 0.88, r * 0.95), (h - 0.0056 * e, r * 0.87)], side, wobble=0.012, phase=phase)
    blob(p, [(h * 0.90, r * 0.925), (h - 0.0032 * e, r * 0.88), (h - 0.0018 * e, r * 0.80)], rim, wobble=0.014, phase=phase)
    blob(p, [(h - 0.0010 * e, r * 0.83), (h * 1.0, r * 0.79)], top, wobble=0.020, waves=4, phase=phase + 0.7)
    for k in range(7):
        a, d = dice.uniform(0, math.tau), dice.uniform(0.15, 0.68) * r
        p.cyl((d * math.cos(a), h * 1.0 + 0.0012, d * math.sin(a)), dice.uniform(0.008, 0.020), 0.0025, rim, seg=10, r=0.0)


def layers():
    p = Model("pancake_front")
    pancake(p, 0.42, 0.075, "od_straw", "shop_bun", "home_fur")
    # Gesicht aus Sirup: Sieht fertig aus
    for s in (-1, 1):
        p.cyl((s * 0.12, 0.0765, 0.09), 0.030, 0.004, "shop_choco", seg=14, r=0.0)
    p.tube([(-0.13, 0.077, 0.20), (-0.07, 0.077, 0.255), (0.0, 0.077, 0.272), (0.07, 0.077, 0.255), (0.13, 0.077, 0.20)], 0.011, "shop_choco", 8, 0.35)
    p.build(40)
    p = Model("pancake_back")
    pancake(p, 0.42, 0.095, "home_fur", "gar_ginger_dark", "gar_walnut", 1.6)
    for k in range(5):                                       # Heidelbeeren stecken im Rand
        a = 0.5 + k * 1.21
        p.turned([(-0.022, 0.0), (-0.016, 0.017), (0.0, 0.023), (0.016, 0.017), (0.022, 0.0)], "gar_navy", (0.405 * math.cos(a), 0.05, 0.405 * math.sin(a)), "y", 10)
    p.build(40)
    p = Model("waffle")
    r, h = 0.41, 0.10
    blob(p, [(0.0, r * 0.93), (h * 0.12, r * 0.98), (h * 0.5, r), (h * 0.70, r * 0.98)], "shop_bun", wobble=0.0)
    for k in range(-3, 4):
        x = k * 0.108
        half = math.sqrt(max(0.0, (r * 0.965) ** 2 - x * x))
        p.box((x, h * 0.84, 0), (0.030, h * 0.32, half * 2), "gar_ginger", 0.006, seg=1)
        p.box((0, h * 0.835, x), (half * 2, h * 0.31, 0.030), "gar_ginger", 0.006, seg=1)
    p.turned([(h * 0.60, r * 0.995), (h * 0.95, r * 0.985), (h * 0.995, r * 0.95), (h * 0.95, r * 0.90), (h * 0.60, r * 0.90)], "gar_ginger", (0, 0, 0), "y", 36)
    for a, b in ((0, 1), (1, -2), (-2, 0), (-1, -1), (1, 1)):  # Sirup steht in einzelnen Fächern
        p.box((a * 0.108 + 0.054, h * 0.735, b * 0.108 + 0.054), (0.074, 0.012, 0.074), "gpu_brass", 0.004, seg=1)
    p.build(40)
    p = Model("butter")
    r, h = 0.30, 0.085
    p.box((0, h * 0.54, 0), (0.44, h * 0.92, 0.38), "shop_yellow", 0.022, seg=3)
    blob(p, [(0.0, r * 1.02), (h * 0.10, r * 1.0), (h * 0.22, r * 0.86)], "shop_yellow", wobble=0.05, waves=6)
    for k in range(4):
        p.box((-0.15 + k * 0.10, h * 1.0, 0), (0.008, 0.004, 0.33), "gar_mustard", 0.0, seg=1)
    p.build(40)
    p = Model("burnt")
    r, h = 0.37, 0.07
    pancake(p, r, h, "hall_soil", "ink", "gar_coffee", 2.4)
    for a, l in ((0.3, 0.26), (1.9, 0.20), (3.4, 0.24), (5.0, 0.18)):   # glühende Risse
        pts = [(0.05 * math.cos(a), h + 0.002, 0.05 * math.sin(a)), (l * 0.6 * math.cos(a + 0.25), h + 0.002, l * 0.6 * math.sin(a + 0.25)), (l * math.cos(a - 0.05), h + 0.001, l * math.sin(a - 0.05))]
        p.tube(pts, 0.0065, "ind_orange", 6, 0.4)
    p.build(40)
    p = Model("donut")
    r, h = 0.44, 0.12
    mid, wide, high = r - 0.135, 0.135, h * 0.5              # Teigring mit ovalem Querschnitt

    def oval(grow, lo, hi, n):
        out = []
        for k in range(n + 1):
            a = lo + (hi - lo) * k / n
            out.append((h * 0.5 + (high + grow) * math.sin(a), mid + (wide + grow) * math.cos(a)))
        return out
    p.turned(oval(-0.004, -math.pi * 0.5, math.pi * 1.5, 22), "shop_bun", (0, 0, 0), "y", 40)
    p.turned(oval(0.001, -0.12, math.pi + 0.12, 14), "shop_pink", (0, 0, 0), "y", 40)
    for k in range(9):                                       # Glasur läuft über den Rand
        a = math.tau * k / 9 + dice.uniform(-0.12, 0.12)
        p.turned([(-0.036, 0.0), (-0.030, 0.014), (-0.008, 0.021), (0.02, 0.018), (0.034, 0.0)], "shop_pink", ((r - 0.017) * math.cos(a), h * 0.45, (r - 0.017) * math.sin(a)), "y", 8)
    for k in range(34):
        a, off = dice.uniform(0, math.tau), dice.uniform(-0.085, 0.085)
        d = mid + off
        y = h * 0.5 + (high + 0.001) * math.sqrt(1.0 - (off / wide) ** 2) + 0.002
        p.box((d * math.cos(a), y, d * math.sin(a)), (0.030, 0.009, 0.010), dice.choice(("sig_white", "shop_teal", "shop_yellow", "shop_blue")), 0.003, rot=(0, dice.uniform(0, 3), 0), seg=1)
    p.build(40)
    p = Model("syrup")
    r, h = 0.43, 0.05
    blob(p, [(0.0, r * 0.86), (h * 0.35, r * 0.95), (h * 0.75, r * 0.95), (h * 0.96, r * 0.84), (h, r * 0.55)], "gar_ginger_dark", wobble=0.045, waves=6)
    for k in range(10):                                      # Tropfen hängen über den Rand
        a = math.tau * k / 10 + dice.uniform(-0.15, 0.15)
        l = dice.uniform(0.06, 0.17)
        c, s = r * 0.965 * math.cos(a), r * 0.965 * math.sin(a)
        p.tube([(c * 0.93, h * 0.7, s * 0.93), (c * 1.0, h * 0.42, s * 1.0), (c * 1.015, -l * 0.5, s * 1.015), (c * 1.01, -l, s * 1.01)], 0.019, "gar_ginger_dark", 8)
        p.turned([(-0.026, 0.0), (-0.016, 0.022), (0.004, 0.025), (0.03, 0.012), (0.04, 0.0)], "gar_ginger_dark", (c * 1.01, -l, s * 1.01), "y", 10)
    p.cyl((0.08, h + 0.001, 0.05), 0.11, 0.003, "gpu_brass", seg=20, r=0.0)
    p.build(40)
    p = Model("bun")
    r, h = 0.46, 0.13
    blob(p, [(0.0, r * 0.90), (h * 0.14, r * 0.97), (h * 0.42, r), (h * 0.72, r * 0.965), (h * 0.93, r * 0.86), (h, r * 0.72)], "gar_ginger", wobble=0.0)
    p.turned([(h * 0.02, r * 0.93), (h * 0.10, r * 0.975), (h * 0.20, r * 0.99), (h * 0.20, r * 0.90), (h * 0.02, r * 0.85)], "seat", (0, 0, 0), "y", 36)
    for k in range(44):
        a, d = dice.uniform(0, math.tau), math.sqrt(dice.uniform(0.0, 0.92)) * r * 0.86
        y = h * (1.0 if d < r * 0.72 else 1.0 - 0.07 * (d - r * 0.72) / (r * 0.14))
        p.box((d * math.cos(a), y + 0.002, d * math.sin(a)), (0.022, 0.009, 0.012), "sig_cream", 0.004, rot=(0, dice.uniform(0, 3), 0), seg=1)
    p.build(40)
    p = Model("sprinkles")
    r, h = 0.42, 0.08
    pancake(p, r, h * 0.86, "od_straw", "shop_bun", "home_fur", 3.3)
    blob(p, [(h * 0.80, r * 0.93), (h * 0.92, r * 0.92), (h, r * 0.80)], "gpu_neon_cyan", wobble=0.05, waves=7)
    for k in range(6):
        a = math.tau * k / 6 + 0.4
        c, s = r * 0.965 * math.cos(a), r * 0.965 * math.sin(a)
        p.tube([(c * 0.93, h * 0.84, s * 0.93), (c * 1.01, h * 0.62, s * 1.01), (c * 1.02, h * 0.14, s * 1.02)], 0.017, "gpu_neon_cyan", 8)
    for k in range(40):
        a, d = dice.uniform(0, math.tau), math.sqrt(dice.uniform(0.02, 0.62)) * r
        p.box((d * math.cos(a), h + 0.002, d * math.sin(a)), (0.032, 0.009, 0.010), dice.choice(("gpu_neon_pink", "sig_white", "shop_yellow")), 0.003, rot=(0, dice.uniform(0, 3), 0), seg=1)
    # Vier Zacken: das Zeichen, das heute auf allem klebt
    star = []
    for k in range(8):
        a, d = math.tau * k / 8, 0.12 if k % 2 == 0 else 0.036
        star.append((d * math.cos(a), d * math.sin(a)))
    p.merge(lib.prism(star, lib.X, lib.Z, lib.Y, h - 0.002, h + 0.012), "sig_white")
    p.build(40)
    p = Model("lettuce")
    r, h, seg = 0.45, 0.035, 60
    rings = []
    for y, d in ((0.004, 0.25), (0.002, 0.70), (0.010, 1.0), (0.020, 1.0), (0.022, 0.70), (0.020, 0.25)):
        ring = []
        for k in range(seg):
            a = math.tau * k / seg
            wave = math.sin(a * 11) * 0.014 * max(0.0, d - 0.6) / 0.4
            f = 1.0 + 0.045 * math.sin(a * 7 + 1.0) * (d > 0.9)
            ring.append((r * d * f * 0.96 * math.cos(a), y + wave, -r * d * f * 0.96 * math.sin(a)))
        rings.append(ring)
    p.loft(rings, "home_salad")
    for k in range(6):
        a = math.tau * k / 6 + 0.2
        p.tube([(0.05 * math.cos(a), 0.022, 0.05 * math.sin(a)), (0.22 * math.cos(a + 0.1), 0.023, 0.22 * math.sin(a + 0.1)), (0.36 * math.cos(a), 0.024, 0.36 * math.sin(a))], 0.006, "home_leaf", 6, 0.5)
    p.build(40)


# --- Podest und Mast ------------------------------------------------------------------------------------

def podium():
    """Runde Bühne mit Schachbrett aus dem Diner, in der Mitte die Säule mit dem Teller."""
    p = Model("Podium")
    p.cyl((0, FLOOR / 2 - 0.15, 0.1), 2.55, FLOOR + 0.28, "sig_white", seg=56, r=0.02)
    p.torus((0, FLOOR - 0.045, 0.1), 2.55, 0.030, "chrome", "y", 56, 8)
    p.torus((0, FLOOR - 0.135, 0.1), 2.55, 0.022, "shop_red", "y", 56, 8)
    step = 0.36
    n = 7
    for i in range(-n, n + 1):
        for j in range(-n, n + 1):
            x, z = i * step, j * step
            if math.hypot(x, z) + step * 0.71 > 2.47:
                continue
            p.box((x, FLOOR, z + 0.1), (step - 0.008, 0.014, step - 0.008), "sig_black" if (i + j) % 2 else "sig_white", 0.0, seg=1)
    # Säule wie ein Barhocker, darauf der Drehteller
    p.turned([(0.0, 0.0), (0.0, 0.52), (0.035, 0.52), (0.075, 0.30), (0.16, 0.15), (0.52, 0.12), (0.60, 0.17), (0.66, 0.34), (0.69, 0.345), (0.69, 0.0)], "chrome", (0, FLOOR + 0.005, 0), "y", 40)
    for k in range(3):
        p.torus((0, FLOOR + 0.24 + k * 0.09, 0), 0.138, 0.016, "shop_red", "y", 28, 8)
    # Kabel vom Pult
    p.tube([(0.35, FLOOR + 0.012, 0.35), (0.7, FLOOR + 0.012, 0.75), (0.95, FLOOR + 0.012, 0.95), (1.32, FLOOR + 0.012, 1.02)], 0.018, "ink", 8)
    p.build(40)
    q = Model("Plate", parent="Podium", origin=(0, PLATE, 0))
    with q.placed(tilt((0, PLATE, 0))) as c:
        c.turned([(-0.105, 0.0), (-0.105, 0.20), (-0.085, 0.30), (-0.040, 0.50), (0.004, 0.64), (0.014, 0.645), (0.006, 0.60), (-0.012, 0.50), (0.0, 0.485), (0.0, 0.0)], "sig_white", (0, 0, 0), "y", 48)
        c.torus((0, -0.012, 0), 0.575, 0.012, "shop_teal", "y", 48, 6)
        c.torus((0, -0.0010, 0), 0.30, 0.003, "shop_teal", "y", 40, 6)
    q.build(40)


def mast():
    """Gittermast mit Messlatte; an der Spitze steckt ein Riesenpfannkuchen auf der Gabel."""
    p = Model("Mast")
    z = MAST_Z
    p.box((0, FLOOR + 0.05, z), (1.05, 0.12, 0.62), "sig_dark", 0.025, seg=1)
    for s in (-1, 1):
        for t in (-1, 1):
            p.cyl((s * 0.44, FLOOR + 0.125, z + t * 0.23), 0.026, 0.03, "steel", seg=6, r=0.0)
    for s in (-1, 1):
        p.box((s * 0.19, MAST / 2 + FLOOR / 2, z), (0.075, MAST - FLOOR, 0.075), "shop_red", 0.012, seg=1)
        p.box((s * 0.19, MAST / 2 + FLOOR / 2, z + 0.052), (0.030, MAST - FLOOR - 0.1, 0.030), "chrome", 0.004, seg=1)
        p.rod((s * 0.40, FLOOR + 0.1, z), (s * 0.20, 1.25, z), 0.026, "shop_red", 8)
    k = 0
    y = 0.42
    while y < MAST - 0.35:
        s = 1 if k % 2 == 0 else -1
        p.rod((-s * 0.17, y, z), (s * 0.17, y + 0.42, z), 0.017, "shop_red", 6, 0.0)
        p.rod((-0.17, y + 0.42, z), (0.17, y + 0.42, z), 0.014, "shop_red", 6, 0.0)
        y += 0.42
        k += 1
    # Messlatte neben dem Mast: jede 10 cm ein Strich, abwechselnd gefärbt je halbem Meter
    x = 0.50
    p.box((x, PLATE + 2.1, z), (0.30, 4.4, 0.035), "sig_white", 0.01, seg=1)
    for j in range(5):
        p.box((x - 0.21, PLATE + 0.10 + j * 1.0, z), (0.34, 0.04, 0.045), "shop_red", 0.006, seg=1)
    for j in range(43):
        long = j % 5 == 0
        p.box((x - 0.15 + (0.075 if long else 0.04), PLATE + j * 0.1, z + 0.0185), (0.15 if long else 0.08, 0.018 if long else 0.011, 0.004), "sig_red" if long else "ink", 0.0, seg=1)
    # Gabel an der Spitze
    p.box((0, MAST + 0.02, z), (0.52, 0.07, 0.14), "chrome", 0.02, seg=1)
    p.rod((0, MAST, z), (0, MAST + 0.62, z), 0.045, "chrome", 12)
    p.turned([(0.0, 0.0), (0.0, 0.05), (0.10, 0.13), (0.20, 0.14), (0.20, 0.0)], "chrome", (0, MAST + 0.55, z), "y", 18)
    for j in range(4):
        fx = -0.105 + j * 0.07
        p.rod((fx, MAST + 0.72, z), (fx, MAST + 1.62, z), 0.017, "chrome", 8)
        p.turned([(0.0, 0.0), (0.0, 0.017), (0.07, 0.0)], "chrome", (fx, MAST + 1.62, z), "y", 8)
    ob = p.build(40)
    marks = (("mvp", 0.4), ("seed", 0.8), ("series_a", 1.3), ("series_b", 1.9), ("unicorn", 2.5), ("ipo", 3.1))
    ob["texts"] = {k: [x + 0.055, PLATE + h + 0.055, z + 0.0205, 0, 0, 0.17, 0.062] for k, h in marks}
    ob["marks"] = {k: h for k, h in marks}
    # Der Pfannkuchen dreht sich um die Gabel
    q = Model("Crown", parent="Mast", origin=(0, MAST + 1.05, z))
    with q.placed(tilt((0, MAST + 0.89, z), 0, 0.18, 0.08)) as c:
        for k, (r, h, side, top, rim) in enumerate(((0.92, 0.17, "home_fur", "gar_ginger_dark", "gar_walnut"), (0.86, 0.16, "od_straw", "shop_bun", "home_fur"))):
            with c.placed(tilt((0.03 * k, k * 0.165, 0.0))) as d:
                pancake(d, r, h, side, top, rim, k * 1.3)
        c.box((0.24, 0.38, 0.12), (0.30, 0.11, 0.27), "shop_yellow", 0.03, rot=(0, 0.4, 0), seg=2)
        for k in range(8):
            a = math.tau * k / 8 + 0.2
            l = dice.uniform(0.10, 0.24)
            cx, sz = 0.87 * math.cos(a) + 0.03, 0.87 * math.sin(a)
            c.tube([(cx * 0.86, 0.325, sz * 0.86), (cx * 0.99, 0.29, sz * 0.99), (cx * 1.02, 0.22 - l * 0.4, sz * 1.02), (cx * 1.02, 0.22 - l, sz * 1.02)], 0.038, "gar_ginger_dark", 8)
    q.build(40)


def crane():
    """Schlitten am Mast mit Ausleger. Ursprung: Drehpunkt des Greifers in Tellermitte."""
    p = Model("Crane")
    z = MAST_Z
    p.box((0, 0.02, z), (0.58, 0.40, 0.17), "shop_yellow", 0.03, seg=1)
    for s in (-1, 1):
        for t in (-1, 1):
            p.cyl((s * 0.19, 0.02 + t * 0.14, z + 0.105), 0.040, 0.05, "ink", "z", seg=14, r=0.008)
    for k in range(4):                                       # Warnstreifen
        p.box((-0.21 + k * 0.14, -0.155, z + 0.088), (0.07, 0.06, 0.006), "sig_black", 0.0, rot=(0, 0, 0.5), seg=1)
    p.box((0, 0.10, z * 0.5 + 0.05), (0.13, 0.10, -z + 0.25), "shop_red", 0.02, seg=1)
    p.rod((0, 0.40, z + 0.02), (0, 0.15, 0.02), 0.014, "chrome", 8)
    p.rod((0, 0.20, z), (0, 0.42, z + 0.0), 0.030, "chrome", 10)
    p.box((0, 0.04, 0), (0.17, 0.13, 0.17), "sig_dark", 0.025, seg=1)
    p.torus((0, -0.03, 0), 0.050, 0.014, "chrome", "x", 18, 8)
    # Motor mit Lüftungsschlitzen
    p.cyl((0.0, 0.10, z - 0.19), 0.12, 0.24, "sig_box", "z", seg=20, r=0.02)
    for k in range(4):
        p.torus((0, 0.10, z - 0.12 - k * 0.045), 0.121, 0.006, "sig_dark", "z", 20, 6)
    ob = p.build(40)
    ob["texts"] = {"name": [0.066, 0.10, z * 0.5 + 0.05, math.pi / 2, 0, 1.2, 0.075], "name_b": [-0.066, 0.10, z * 0.5 + 0.05, -math.pi / 2, 0, 1.2, 0.075]}
    # Greifer: Seil, darunter Pfannenwender als Zangen. Ursprung am Drehpunkt, unten bei -ROPE.
    q = Model("Claw", parent="Crane", origin=(0, 0, 0))
    q.cyl((0, -(ROPE - 0.30) / 2 - 0.03, 0), 0.011, ROPE - 0.34, "ink", seg=8, r=0.0)
    q.turned([(0.0, 0.0), (0.0, 0.05), (0.05, 0.10), (0.13, 0.11), (0.17, 0.045), (0.20, 0.0)], "shop_yellow", (0, -ROPE + 0.16, 0), "y", 20)
    q.build(40)
    for k in range(3):
        a = math.tau * k / 3 + math.pi / 2
        c, s = math.cos(a), math.sin(a)
        f = Model("Finger%d" % k, parent="Claw", origin=(0.09 * c, -ROPE + 0.21, 0.09 * s))
        f.tube([(0.09 * c, -ROPE + 0.21, 0.09 * s), (0.30 * c, -ROPE + 0.20, 0.30 * s), (0.49 * c, -ROPE + 0.09, 0.49 * s), (0.495 * c, -ROPE - 0.05, 0.495 * s)], 0.016, "chrome", 8)
        with f.placed(Matrix.Translation(Vector((0.47 * c, -ROPE - 0.065, 0.47 * s))) @ Matrix.Rotation(-a, 4, "Y")) as g:
            g.box((-0.03, 0, 0), (0.17, 0.012, 0.15), "chrome", 0.005, seg=1)
            for j in (-1, 0, 1):
                g.box((-0.03, 0.0, j * 0.04), (0.11, 0.016, 0.012), "sig_dark", 0.0, seg=1)
        ob = f.build(40)
        ob["way"] = [c, 0.0, s]


def console():
    """Pult mit dem großen Hebel, hier macht man mit. Ursprung am Boden (Podest), Vorderseite +Z."""
    p = Model("Console")
    p.box((0, 0.40, 0), (0.62, 0.80, 0.42), "shop_teal", 0.05)
    p.box((0, 0.05, 0), (0.66, 0.08, 0.46), "chrome", 0.015, seg=1)
    with p.placed(tilt((0, 0.86, 0), 0, 0.42)) as q:
        q.box((0, 0, 0), (0.68, 0.07, 0.50), "chrome", 0.02, seg=1)
        q.box((0, 0.038, 0), (0.60, 0.012, 0.42), "sig_cream", 0.006, seg=1)
        for k, mat in enumerate(("sig_red", "sig_yellow", "sig_green")):
            q.cyl((-0.22 + k * 0.085, 0.055, 0.13), 0.024, 0.03, mat, seg=14, r=0.006)
        q.cyl((-0.19, 0.048, -0.05), 0.075, 0.012, "sig_white", seg=24, r=0.004)
        q.box((-0.175, 0.056, -0.075), (0.012, 0.006, 0.065), "sig_red", 0.0, rot=(0, -0.5, 0), seg=1)
        q.box((0.15, 0.048, 0.0), (0.05, 0.016, 0.30), "ink", 0.006, seg=1)
    for s in (-1, 1):
        p.rod((s * 0.29, 0.14, 0.215), (s * 0.29, 0.70, 0.215), 0.010, "chrome", 8)
    p.box((0, 0.47, 0.214), (0.46, 0.30, 0.012), "sig_white", 0.01, seg=1)
    # Klingel
    p.turned([(0.0, 0.0), (0.0, 0.055), (0.012, 0.055), (0.03, 0.045), (0.048, 0.02), (0.052, 0.0)], "hall_gold", (-0.02, 0.945, -0.13), "y", 18)
    ob = p.build(40)
    ob["texts"] = {"label": [0, 0.54, 0.2215, 0, 0, 0.42, 0.075], "sub": [0, 0.41, 0.2215, 0, 0, 0.42, 0.10]}
    q = Model("Lever", parent="Console", origin=(0.15, 0.88, 0.0))
    q.rod((0.15, 0.87, 0.0), (0.15, 1.17, -0.10), 0.016, "chrome", 10)
    q.turned([(-0.055, 0.0), (-0.04, 0.036), (0.0, 0.05), (0.04, 0.036), (0.055, 0.0)], "sig_red", (0.15, 1.19, -0.107), "y", 18)
    q.build(40)


def stool():
    p = Model("Stool")
    p.turned([(0.0, 0.0), (0.0, 0.21), (0.02, 0.21), (0.045, 0.06), (0.09, 0.034), (0.50, 0.034), (0.53, 0.12), (0.545, 0.0)], "chrome", (0, 0, 0), "y", 24)
    p.torus((0, 0.20, 0), 0.15, 0.011, "chrome", "y", 24, 6)
    for k in range(3):
        a = math.tau * k / 3
        p.rod((0.03 * math.cos(a), 0.20, 0.03 * math.sin(a)), (0.15 * math.cos(a), 0.20, 0.15 * math.sin(a)), 0.008, "chrome", 6, 0.0)
    p.turned([(0.0, 0.0), (0.0, 0.19), (0.02, 0.205), (0.07, 0.205), (0.10, 0.17), (0.105, 0.0)], "shop_red", (0, 0.535, 0), "y", 28)
    p.torus((0, 0.572, 0), 0.206, 0.010, "chrome", "y", 28, 6)
    p.cyl((0, 0.642, 0), 0.018, 0.006, "chrome", seg=12, r=0.0)
    p.build(40)


# --- Drumherum ------------------------------------------------------------------------------------------

def board():
    """Rekordtafel wie eine Speisekarte. Ursprung am Boden, Vorderseite +Z."""
    p = Model("Board")
    for s in (-1, 1):
        p.rod((s * 0.98, -0.3, 0), (s * 0.98, 2.62, 0), 0.036, "chrome", 12)
        p.turned([(0.0, 0.0), (0.0, 0.05), (0.05, 0.058), (0.10, 0.03), (0.11, 0.0)], "shop_red", (s * 0.98, 2.60, 0), "y", 14)
    p.box((0, 1.60, 0), (1.92, 1.72, 0.07), "shop_board", 0.03, seg=1)
    p.box((0, 1.60, -0.008), (2.04, 1.84, 0.06), "chrome", 0.05, seg=2)
    p.box((0, 2.24, 0.036), (1.80, 0.34, 0.012), "shop_red", 0.02, seg=1)
    for k in range(5):
        p.box((0, 1.88 - k * 0.20, 0.0355), (1.74, 0.006, 0.004), "sig_grey", 0.0, seg=1)
    # Leuchtband oben: Halbrund mit Birnen
    arc = [(0.72 * math.cos(math.pi * k / 16), 0.34 * math.sin(math.pi * k / 16)) for k in range(17)]
    p.merge(lib.prism(arc, lib.X, lib.Y, lib.Z, -0.02, 0.035, origin=(0, 2.50, 0)), "shop_teal")
    # Kreide und Schwamm auf der Leiste
    p.box((0, 0.72, 0.07), (1.5, 0.025, 0.10), "chrome", 0.006, seg=1)
    for k, mat in enumerate(("sig_white", "shop_pink", "shop_yellow")):
        p.rod((-0.5 + k * 0.10, 0.742, 0.07), (-0.43 + k * 0.10, 0.742, 0.08), 0.008, mat, 8)
    p.box((0.42, 0.76, 0.07), (0.14, 0.05, 0.07), "shop_yellow", 0.015, seg=1)
    # Schildchen darunter: Tage ohne Einsturz
    p.box((0, 0.50, 0.0), (1.30, 0.30, 0.03), "sig_yellow", 0.02, seg=1)
    p.box((0, 0.50, -0.004), (1.38, 0.38, 0.026), "sig_black", 0.02, seg=1)
    p.box((0.47, 0.50, 0.0175), (0.26, 0.22, 0.008), "sig_white", 0.008, seg=1)
    ob = p.build(40)
    texts = {"head": [0, 2.24, 0.0435, 0, 0, 1.66, 0.19], "top": [0, 2.63, 0.0365, 0, 0, 0.86, 0.15],
             "days": [-0.17, 0.50, 0.0165, 0, 0, 0.92, 0.12], "count": [0.47, 0.50, 0.0225, 0, 0, 0.22, 0.18]}
    for k in range(6):
        texts["row%d" % k] = [0, 1.96 - k * 0.20, 0.0365, 0, 0, 1.70, 0.125]
    ob["texts"] = texts
    q = Model("BoardBulbs", parent="Board")
    for k in range(9):
        a = math.pi * k / 8
        q.turned([(-0.026, 0.0), (-0.018, 0.022), (0.0, 0.028), (0.018, 0.022), (0.026, 0.0)], "shop_bulb", (0.70 * math.cos(a), 2.50 + 0.33 * math.sin(a), 0.045), "z", 10)
    q.build(40)


def griddle():
    """Fahrbare Grillplatte mit Teigschüssel. Ursprung am Boden, Vorderseite +Z."""
    p = Model("Griddle")
    p.box((0, 0.52, 0), (1.30, 0.50, 0.62), "chrome", 0.03)
    p.box((0, 0.52, 0.312), (1.16, 0.36, 0.012), "shop_red", 0.02, seg=1)
    p.box((0, 0.80, 0), (1.36, 0.06, 0.68), "sig_dark", 0.015, seg=1)
    for k in range(3):
        p.cyl((-0.40 + k * 0.22, 0.52, 0.330), 0.036, 0.04, "sig_dark", "z", seg=16, r=0.006)
        p.box((-0.40 + k * 0.22, 0.538, 0.352), (0.010, 0.030, 0.006), "sig_white", 0.0, seg=1)
    for s in (-1, 1):
        for t in (-1, 1):
            p.rod((s * 0.56, 0.12, t * 0.24), (s * 0.56, 0.30, t * 0.24), 0.022, "chrome", 8)
            p.cyl((s * 0.56, 0.065, t * 0.24), 0.065, 0.045, "ink", "x", seg=16, r=0.012)
    p.box((0, 0.93, -0.31), (1.34, 0.22, 0.03), "chrome", 0.01, seg=1)
    # Pfannkuchen auf der Platte, einer ist hin
    for x, z, r, mat in ((-0.42, 0.06, 0.135, "od_straw"), (-0.10, -0.08, 0.125, "shop_bun"), (0.16, 0.12, 0.12, "hall_soil")):
        blob(p, [(0.0, r * 0.95), (0.012, r), (0.020, r * 0.92)], mat, 24, 0.03, 5, x, (x, 0.832, z))
    # Schüssel mit Teig und Kelle
    p.turned([(0.0, 0.0), (0.0, 0.07), (0.03, 0.12), (0.12, 0.155), (0.125, 0.145), (0.10, 0.135), (0.10, 0.0)], "shop_blue", (0.46, 0.832, -0.02), "y", 24)
    p.cyl((0.46, 0.934, -0.02), 0.134, 0.008, "seat", seg=24, r=0.0)
    p.rod((0.50, 0.94, 0.0), (0.66, 1.17, 0.10), 0.011, "chrome", 8)
    # Tropfnase aus Teig am Gehäuse
    for x, l in ((0.36, 0.16), (0.42, 0.24), (0.50, 0.12)):
        p.tube([(x, 0.838, 0.30), (x, 0.80, 0.345), (x, 0.76 - l * 0.4, 0.346), (x, 0.76 - l, 0.336)], 0.014, "seat", 8)
    # Dunstrohr mit Hut
    p.rod((0.56, 0.95, -0.31), (0.56, 1.72, -0.31), 0.045, "chrome", 12)
    p.turned([(0.0, 0.0), (0.0, 0.11), (0.06, 0.02), (0.07, 0.0)], "sig_dark", (0.56, 1.76, -0.31), "y", 16)
    p.build(40)


def syrup_tank():
    """Übergroße Sirupflasche mit Zapfhahn. Ursprung am Boden, Etikett nach +Z."""
    p = Model("SyrupTank")
    p.turned([(0.0, 0.0), (0.0, 0.40), (0.05, 0.43), (0.90, 0.43), (1.12, 0.34), (1.26, 0.16), (1.40, 0.13), (1.40, 0.0)], "gar_ginger_dark", (0, 0.02, 0), "y", 32)
    p.turned([(0.0, 0.0), (0.0, 0.165), (0.03, 0.175), (0.18, 0.165), (0.21, 0.08), (0.25, 0.05), (0.25, 0.0)], "shop_red", (0, 1.41, 0), "y", 24)
    p.torus((0.30, 1.16, 0), 0.13, 0.034, "gar_ginger_dark", "z", 22, 10)
    p.turned([(0.24, 0.436), (0.24, 0.444), (0.80, 0.444), (0.80, 0.436)], "sig_cream", (0, 0.02, 0), "y", 32)
    for y in (0.262, 0.818):
        p.torus((0, y, 0), 0.444, 0.013, "shop_red", "y", 32, 6)
    # Lache mit Tropfspur
    blob(p, [(0.0, 0.30), (0.012, 0.29), (0.014, 0.20)], "gar_ginger_dark", 28, 0.10, 5, 0.4, (0.36, 0.0, 0.34))
    for a, l in ((0.9, 0.34), (1.15, 0.5), (0.2, 0.22)):
        c, s = 0.445 * math.cos(a), 0.445 * math.sin(a)
        p.tube([(c * 0.86, 1.10, s * 0.86), (c * 0.99, 0.95, s * 0.99), (c * 1.01, 0.95 - l, s * 1.01)], 0.020, "gpu_brass", 8)
    ob = p.build(40)
    ob["texts"] = {"label": [0, 0.64, 0.452, 0, 0, 0.60, 0.15], "sub": [0, 0.45, 0.452, 0, 0, 0.56, 0.10]}


def sacks():
    """Mehlsäcke auf einer Palette. Ursprung am Boden."""
    p = Model("Sacks")
    for k in range(5):
        p.box((-0.44 + k * 0.22, 0.125, 0), (0.16, 0.025, 0.86), "land_plank", 0.004, seg=1)
    for z in (-0.36, 0, 0.36):
        p.box((0, 0.06, z), (1.06, 0.10, 0.10), "land_plank_dark", 0.006, seg=1)
    for x, y, z, a in ((-0.24, 0.14, 0.0, 0.05), (0.27, 0.14, 0.03, -0.09), (0.02, 0.36, 0.0, 0.18)):
        with p.placed(tilt((x, y, z), a)) as q:
            q.box((0, 0.115, 0), (0.47, 0.23, 0.70), "sig_cream", 0.085, seg=3)
            q.box((0, 0.115, 0.36), (0.40, 0.10, 0.05), "sig_cream", 0.012, seg=1)
            q.box((0, 0.232, 0), (0.30, 0.006, 0.34), "shop_blue", 0.002, seg=1)
            q.box((0, 0.2345, 0), (0.26, 0.006, 0.30), "sig_white", 0.002, seg=1)
    blob(p, [(0.0, 0.26), (0.03, 0.18), (0.055, 0.05)], "sig_white", 24, 0.12, 5, 1.0, (0.66, 0.0, 0.34))
    p.build(40)


def crumbs():
    """Reste vom letzten Einsturz: Krümel und ein halber Pfannkuchen am Boden."""
    p = Model("Crumbs")
    for k in range(16):
        a, d = dice.uniform(0, math.tau), dice.uniform(0.05, 0.62)
        p.box((d * math.cos(a), 0.012, d * math.sin(a)), (dice.uniform(0.02, 0.07), 0.024, dice.uniform(0.02, 0.06)), dice.choice(("shop_bun", "home_fur", "od_straw")), 0.008, rot=(0, dice.uniform(0, 3), 0), seg=1)
    half = [(0.24 * math.cos(math.pi * k / 14), 0.24 * math.sin(math.pi * k / 14)) for k in range(15)]
    p.merge(lib.prism(half, lib.X, lib.Z, lib.Y, 0.0, 0.045, origin=(-0.12, 0, -0.05)), "od_straw")
    inner = [(0.205 * math.cos(math.pi * k / 14), 0.02 + 0.185 * math.sin(math.pi * k / 14)) for k in range(15)]
    p.merge(lib.prism(inner, lib.X, lib.Z, lib.Y, 0.045, 0.050, origin=(-0.12, 0, -0.05)), "shop_bun")
    p.build(40)


def poles():
    """Mast für die Lichterkette mit Wimpeln. Ursprung am Boden."""
    p = Model("Pole")
    p.cyl((0, 0.10, 0), 0.20, 0.24, "sig_white", seg=24, r=0.03)
    p.rod((0, 0.1, 0), (0, 3.55, 0), 0.034, "chrome", 12)
    p.turned([(0.0, 0.0), (0.0, 0.055), (0.05, 0.065), (0.10, 0.045), (0.12, 0.0)], "shop_teal", (0, 3.53, 0), "y", 14)
    p.torus((0, 3.42, 0.045), 0.030, 0.008, "steel", "x", 12, 6)
    for k in range(6):
        p.cyl((0, 0.55 + k * 0.5, 0), 0.0365, 0.25, "shop_red", seg=12, r=0.0)
    p.build(40)


stage = lib.Stage("SWF_Stack", "stack.glb", "Stack")
layers()
podium()
mast()
crane()
console()
stool()
board()
griddle()
syrup_tank()
sacks()
crumbs()
poles()
tech.shelve(0.8)
result = stage.finish()
print("STACK", {k: v for k, v in result.items() if k != "parts"})
if "--preview" in sys.argv:
    folder = sys.argv[sys.argv.index("--preview") + 1]
    lib.tint_material()
    lib.closeups(stage, folder, {k: [k] for k in ("pancake_front", "pancake_back", "waffle", "butter", "burnt", "donut", "syrup", "bun", "sprinkles", "lettuce")}, (0.3, 0.75, 1.0))
    lib.closeups(stage, folder, {"podest": ["Podium", "Plate"], "greifer": ["Crane", "Claw", "Finger0", "Finger1", "Finger2"], "pult": ["Console", "Lever"], "hocker": ["Stool"],
                                 "grill": ["Griddle"], "sirup": ["SyrupTank"], "saecke": ["Sacks"], "kruemel": ["Crumbs"], "kettenmast": ["Pole"]}, (0.5, 0.4, 1.0))
    lib.closeups(stage, folder, {"mast": ["Mast", "Crown"], "rekord": ["Board", "BoardBulbs"]}, (0.35, 0.15, 1.0))
