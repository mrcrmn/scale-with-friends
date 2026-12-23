"""Zweite Runde der Schatzsuche → assets/models/lost_finds.glb.

    winde, fass, boje             Carls „Liquid Cooling“: Handwinde am Seeufer, das Fass am Seil, die Boje darüber
    vanbewuchs, paket1–4, schnur  der verlassene Lieferwagen im Wald (der Wagen selbst ist cars/postvan.glb)
    tresor                        Carls Cold Wallet in der Wiese, halb eingesunken
    stumpf, spardose              hohler Baumstumpf, aus dem es piept, und die Dose für die neue Batterie
    beeper, cold_wallet           Gegenstände, heißen wie ihre id in data/items/ (Ursprung in der Mitte)

Alles andere steht mit dem Ursprung auf dem Boden und schaut nach -Z; das Fass liegt mit der Achse auf der Höhe 0,
„vanbewuchs“ hat die Koordinaten des Postvans. Pfosten und Wurzeln reichen in die Erde, damit am Hang nichts schwebt.
Aufgestellt von world/finds/ (haul_site.gd, lost_van.gd, cold_safe.gd, beep_stump.gd).

    blender -b --factory-startup -P tools/blender/build_lost_finds.py
"""

import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import outdoor_shapes

importlib.reload(outdoor_shapes)
from outdoor_shapes import *
from mathutils import noise
from swf_lib import cut
from tech_parts import block, soften, to_object

TAU = math.tau


# --- Kleinkram ----------------------------------------------------------------------------------

def leaf(p, at, size, yaw, mat, tilt=0.0, seed=0):
    """Einzelnes Blatt, leicht gewölbt; liegt auf at."""
    n = 4
    rows = []
    for i in range(n + 1):
        t = i / n
        half = size * 0.32 * math.sin(math.pi * min(t * 0.92 + 0.06, 1.0)) + 0.002
        rows.append([(s * half, 0.10 * size * math.sin(math.pi * t) - abs(s) * 0.05 * size, size * (t - 0.5)) for s in (-1, 0, 1)])
    with p.placed(move(at, yaw=yaw, pitch=tilt, roll=0.12 * math.sin(seed * 2.1))) as q:
        sheet(q, rows, 0.004, mat)


def fern(p, at, reach, n, seed, mats=("land_leaf", "land_leaf_dark")):
    """Farn: Wedel im Kreis, jeder steigt auf und hängt außen über, der Rand ist gezackt."""
    rng = random.Random(seed)
    for k in range(n):
        a = TAU * k / n + rng.uniform(-0.25, 0.25)
        r = reach * rng.uniform(0.78, 1.08)
        up = r * rng.uniform(0.50, 0.72)
        rows = []
        m = 9
        for i in range(m):
            t = i / (m - 1)
            half = r * 0.15 * (math.sin(math.pi * min(t * 0.85 + 0.12, 1.0)) ** 0.8) * (1.0 if i % 2 else 0.55) + 0.003
            y = up * math.sin(math.pi * (0.06 + 0.70 * t)) - 0.05 * r * t
            rows.append([(s * half, y - abs(s) * half * 0.35, -r * t) for s in (-1, 0, 1)])
        with p.placed(move(at, yaw=a)) as q:
            sheet(q, rows, 0.006, mats[k % len(mats)])


def tuft(p, at, h, n, seed, mats=("od_moss", "land_leaf")):
    """Grasbüschel aus gebogenen Halmen."""
    rng = random.Random(seed)
    for k in range(n):
        a = rng.uniform(0, TAU)
        k_h = h * rng.uniform(0.6, 1.1)
        out = k_h * rng.uniform(0.18, 0.5)
        r = rng.uniform(0.0, h * 0.18)
        x, z = at[0] + math.cos(a) * r, at[2] + math.sin(a) * r
        pts = [(x, at[1] - 0.02, z), (x + math.cos(a) * out * 0.3, at[1] + k_h * 0.6, z + math.sin(a) * out * 0.3),
               (x + math.cos(a) * out, at[1] + k_h, z + math.sin(a) * out)]
        limb(p, pts, [(0.011, 0.004), (0.009, 0.004), (0.002, 0.002)], mats[k % len(mats)], 5, 2, cap=0)


def mushroom(p, at, h, r, lean=0.0, cap="od_red", dots=True, seed=0):
    rng = random.Random(seed)
    x, y, z = at
    top = (x + lean * h, y + h, z)
    limb(p, [(x, y - 0.03, z), (x + lean * h * 0.4, y + h * 0.5, z), top], [r * 0.36, r * 0.26, r * 0.28], "od_bone", 9, 2, cap=0)
    with p.placed(move(top, roll=-lean * 0.8)) as q:
        lathe_y(q, [(-0.10 * r, 0.0), (-0.16 * r, r * 0.80), (0.02 * r, r), (0.34 * r, r * 0.88), (0.62 * r, r * 0.52), (0.72 * r, 0.0)], cap, (0, 0, 0), 14)
        if dots:
            for k in range(6):
                a = k * 1.05 + rng.uniform(-0.2, 0.2)
                d = r * (0.42 if k % 2 else 0.72)
                hgt = r * (0.62 if k % 2 else 0.42)
                egg(q, (math.cos(a) * d, hgt, math.sin(a) * d), (r * 0.13, r * 0.07, r * 0.13), "od_bone", 7, 4)


def moss(p, at, size, seed, mat="od_moss"):
    """Moospolster: flache runde Kissen dicht nebeneinander."""
    rng = random.Random(seed)
    for k in range(7):
        a, d = rng.uniform(0, TAU), rng.uniform(0, 0.72)
        r = rng.uniform(0.28, 0.52)
        stone(p, (at[0] + math.cos(a) * d * size[0], at[1], at[2] + math.sin(a) * d * size[2]), (size[0] * r, size[1] * rng.uniform(0.7, 1.1), size[2] * r),
              mat if k % 3 else "land_moss", seed * 10 + k, 2, 0.12)


def paper(p, at, w, h, lift, seed, pin="gas_red"):
    """Zettel mit Pinnnadel, unten aufgebogen; zeigt nach -Z (wie in build_finds.py)."""
    rng = random.Random(seed)
    rows = []
    for t in (0, 0.2, 0.4, 0.6, 0.78, 0.9, 1.0):
        c = max(0.0, (t - 0.78) / 0.22) ** 2
        rows.append([(at[0] + (u - 0.5) * w * -1 + 0.005 * math.sin(t * 5), at[1] + h * (0.5 - t),
                      at[2] - lift * 0.35 * c - (0.022 * c if u == 1 else 0.0) + rng.uniform(-0.0006, 0.0006)) for u in (0, 0.33, 0.67, 1)])
    sheet(p, rows, 0.0022, "casino_paper")
    if pin:
        egg(p, (at[0], at[1] + h * 0.44, at[2] - 0.006), (0.012, 0.012, 0.009), pin, 8, 5)


# --- Liquid Cooling: Winde, Fass, Boje ------------------------------------------------------------

DRUM = (0.0, 0.62, 0.0)


def winch():
    """Handwinde aus Balken am Ufer: Trommel mit Seil, Sperrrad, Schild darüber. „Kurbel“ dreht sich um x."""
    p = Model("winde")
    for s in (-1, 1):
        plank(p, (s * 0.30, 0.34, 0.0), (0.095, 1.75, 0.115), "od_plank", 5 + s, rot=(0, 0, s * 0.02))
        p.rod((s * 0.30, 0.60, 0.02), (s * 0.34, -0.10, 0.62), 0.036, "land_plank", 8, 0.008)                 # Strebe zum Wasser
        p.box((s * 0.30, DRUM[1], -0.060), (0.13, 0.15, 0.014), "ind_rust", 0.006, seg=1)
        for dy in (-0.05, 0.05):
            p.cyl((s * 0.30, DRUM[1] + dy, -0.070), 0.011, 0.012, "steel", "z", seg=8, r=0.003)
    plank(p, (0, 0.10, 0.0), (0.66, 0.090, 0.075), "land_plank", 9)
    # Achse, Trommel, Seil in Lagen
    p.cyl((0.02, DRUM[1], 0), 0.021, 0.80, "ind_zinc", "x", seg=12, r=0.004)
    p.cyl((0, DRUM[1], 0), 0.060, 0.46, "land_plank", "x", seg=14, r=0.006)
    for s in (-1, 1):
        p.cyl((s * 0.225, DRUM[1], 0), 0.135, 0.026, "ind_red", "x", seg=22, r=0.006)
    for k in range(9):
        p.torus((-0.172 + k * 0.043, DRUM[1], 0), 0.079 + 0.004 * (k % 2), 0.023, "ind_rope", "x", 18, 6)
    # Sperrrad mit Klinke
    with p.placed(move((-0.262, DRUM[1], 0), yaw=math.pi / 2)) as q:
        teeth = []
        for k in range(24):
            r = 0.088 if k % 2 else 0.068
            teeth.append((math.cos(k * TAU / 24) * r, math.sin(k * TAU / 24) * r))
        q.plate(teeth, "ind_rust", -0.008, 0.008)
    p.box((-0.262, DRUM[1] + 0.105, -0.03), (0.018, 0.024, 0.090), "ind_zinc", 0.005, rot=(0.35, 0, 0), seg=1)
    # Schild aus zwei Brettern, obenauf ein Schwimmer
    plank(p, (0, 1.115, -0.070), (0.92, 0.165, 0.028), "cream", 21, rot=(0, 0, 0.025))
    plank(p, (0.01, 0.945, -0.072), (0.86, 0.145, 0.028), "cream", 22, rot=(0, 0, -0.018))
    for x, y in ((-0.435, 1.105), (0.435, 1.128), (-0.398, 0.952), (0.418, 0.938)):
        p.cyl((x, y, -0.088), 0.010, 0.012, "ind_rust", "z", seg=8, r=0.003)
    egg(p, (-0.30, 1.262, 0.0), (0.056, 0.050, 0.056), "od_red", 12, 7)
    egg(p, (0.30, 1.255, 0.0), (0.060, 0.030, 0.060), "od_bone", 10, 6)
    # Algen und Steine am Fuß
    tuft(p, (-0.30, 0.0, -0.13), 0.24, 8, 3)
    tuft(p, (0.36, 0.0, 0.10), 0.20, 7, 4)
    for k, (x, z, r) in enumerate(((-0.42, 0.06, 0.09), (0.20, -0.14, 0.065), (0.44, -0.06, 0.075), (-0.18, 0.16, 0.055))):
        stone(p, (x, r * 0.25, z), (r, r * 0.7, r * 0.9), "land_stone" if k % 2 else "home_stone", k + 3, 2)
    ob = p.build()
    ob["texts"] = {"head": [0.0, 1.117, -0.0860, 0.80, 0.115, 0.025], "line": [0.01, 0.945, -0.0880, 0.74, 0.080, -0.018]}
    ob["rope"] = [0.0, DRUM[1] - 0.075, 0.06]
    c = Model("Kurbel", origin=(0.44, DRUM[1], 0), parent="winde")
    c.cyl((0.425, DRUM[1], 0), 0.034, 0.045, "ind_red", "x", seg=14, r=0.008)
    c.box((0.440, DRUM[1] - 0.095, 0), (0.022, 0.235, 0.036), "ind_zinc", 0.008, seg=2)
    c.cyl((0.505, DRUM[1] - 0.195, 0), 0.0235, 0.130, "wood", "x", seg=12, r=0.009)
    c.cyl((0.575, DRUM[1] - 0.195, 0), 0.017, 0.014, "ind_zinc", "x", seg=10, r=0.004)
    c.build()


BARREL = (0.36, 0.62)         # Radius, halbe Länge


def barrel():
    """Unterwasser-Rechenzentrum der Marke Eigenbau: emailliertes Fass mit Bullauge, Muscheln und Tang. Liegt mit
    der Achse entlang z; der Deckel ist vorn (-Z) und dreht um seine linke Kante."""
    r, h = BARREL
    p = Model("fass")
    # Rumpf: hinten gewölbt, vorn offen, innen hohl
    p.turned([(h + 0.10, 0.0), (h + 0.085, r * 0.45), (h + 0.02, r * 0.85), (h - 0.05, r), (-h + 0.02, r), (-h, r - 0.02), (-h, r - 0.055)],
             "wg_enamel", axis="z", seg=36)
    p.turned([(-h, r - 0.055), (-h + 0.42, r - 0.055), (-h + 0.42, 0.0)], "rack_dark", axis="z", seg=30)
    for z in (-0.52, -0.18, 0.18, 0.52):                                       # Spannringe
        p.torus((0, 0, z), r + 0.004, 0.019, "ind_orange" if abs(z) > 0.3 else "ind_rust", "z", 36, 6)
    for k in range(14):
        a = k * TAU / 14
        egg(p, (math.cos(a) * (r - 0.022), math.sin(a) * (r - 0.022), -h - 0.002), (0.013, 0.013, 0.010), "ind_rust", 8, 5)
    # Schriftplatte oben, Bullauge rechts oben (zeigt zum Spieler)
    p.box((0, r + 0.013, 0.36), (0.42, 0.018, 0.150), "gas_yellow", 0.006, rot=(0, 0, 0), seg=1)
    p.box((0, r + 0.004, 0.36), (0.30, 0.016, 0.120), "ind_rust", 0.004, seg=1)
    with p.placed(Matrix.Rotation(-0.62, 4, "Z") @ move((0, r - 0.005, -0.12))) as q:
        lathe_y(q, [(-0.02, 0.150), (0.030, 0.150), (0.044, 0.136), (0.044, 0.108), (0.020, 0.100), (-0.02, 0.100)], "wg_brass", (0, 0, 0), 26)
        lathe_y(q, [(0.008, 0.0), (0.008, 0.104), (-0.012, 0.104), (-0.012, 0.0)], "ai_black", (0, 0, 0), 22)
        for k in range(8):
            a = k * TAU / 8
            egg(q, (math.cos(a) * 0.126, 0.046, math.sin(a) * 0.126), (0.011, 0.008, 0.011), "gar_gold", 7, 4)
        limb(q, [(-0.045, 0.014, 0.02), (0.0, 0.016, 0.03), (0.035, 0.014, 0.02)], [(0.012, 0.004), (0.020, 0.005), (0.010, 0.004)], "ind_orange", 8, 2)   # ein Goldfisch schaut heraus
        sheet(q, [[(0.036, 0.016, 0.020), (0.036, 0.016, 0.020)], [(0.066, 0.016, 0.002), (0.066, 0.016, 0.040)]], 0.004, "ind_orange")
        egg(q, (-0.036, 0.019, 0.012), (0.005, 0.003, 0.005), "ink", 6, 4)
    # Öse fürs Seil, Schleifkufen
    p.torus((0, r * 0.98, -0.50), 0.052, 0.014, "ind_zinc", "x", 18, 6)
    for s in (-1, 1):
        limb(p, [(s * 0.20, -r * 0.90, -h - 0.10), (s * 0.20, -r * 1.02, -h + 0.05), (s * 0.20, -r * 1.02, h - 0.05)], [0.022, 0.026, 0.024], "land_plank", 8, 2)
    # Rost, Muscheln, Tang
    rng = random.Random(12)
    for k in range(26):
        a, z = rng.uniform(0.2, math.pi - 0.2) if k % 3 else rng.uniform(math.pi, TAU), rng.uniform(-0.45, 0.52)
        s = rng.uniform(0.016, 0.034)
        d = Vector((math.cos(a), math.sin(a), 0))
        c = d * (r - 0.004) + Vector((0, 0, z))
        with p.placed(Matrix.Translation(c) @ Vector((0, 1, 0)).rotation_difference(d).to_matrix().to_4x4()) as q:
            lathe_y(q, [(-0.01, s), (s * 0.55, s * 0.68), (s * 0.95, s * 0.36), (s * 0.80, s * 0.18), (s * 0.80, 0.0)], "od_bone" if k % 4 else "home_stone", (0, 0, 0), 8)
    for k, (a, z, s) in enumerate(((2.35, 0.16, 0.085), (0.45, 0.42, 0.070), (2.9, -0.35, 0.065), (0.15, -0.38, 0.055))):    # Rostflecken
        for i in range(5):
            b = a + rng.uniform(-0.16, 0.16)
            egg(p, (math.cos(b) * (r - 0.001), math.sin(b) * (r - 0.001), z + rng.uniform(-s, s)), (s * rng.uniform(0.3, 0.6), 0.005, s * rng.uniform(0.4, 0.8)), "od_rust", 8, 4,
                rot=(0, 0, b - math.pi / 2))
    for k in range(9):                                                         # Tang hängt über den Rücken
        z = -0.44 + 0.115 * k + rng.uniform(-0.03, 0.03)
        a0 = rng.uniform(1.0, 2.0)
        side = 1 if k % 2 else -1
        rows = []
        m = 8
        long = rng.uniform(0.9, 1.7)
        for i in range(m):
            t = i / (m - 1)
            a = a0 - side * long * t
            rr = r + 0.012 + 0.010 * math.sin(t * 9 + k)
            w = 0.034 * (1 - 0.7 * t * t) * (1.0 if i % 2 else 0.75)
            zz = z + 0.05 * math.sin(t * 4 + k)
            rows.append([(math.cos(a) * rr, math.sin(a) * rr, zz - w), (math.cos(a) * (rr + 0.006), math.sin(a) * (rr + 0.006), zz), (math.cos(a) * rr, math.sin(a) * rr, zz + w)])
        sheet(p, rows, 0.005, "home_leaf_dark" if k % 3 else "od_moss")
    with p.placed(Matrix.Rotation(0.75, 4, "Z") @ move((0, r + 0.004, 0.10), yaw=0.4)) as q:                       # Seestern
        for k in range(5):
            a = k * TAU / 5
            limb(q, [(0, 0.008, 0), (math.cos(a) * 0.045, 0.008, math.sin(a) * 0.045), (math.cos(a) * 0.082, 0.004, math.sin(a) * 0.082)], [(0.024, 0.012), (0.018, 0.010), (0.007, 0.006)], "home_pink", 7, 2)
    # Innen: Steckleiste, Kabel, eine Pfütze
    q0 = -h + 0.26
    p.box((0, -0.115, q0), (0.40, 0.030, 0.30), "frame", 0.008, seg=1)
    p.box((0, -0.090, q0), (0.30, 0.030, 0.055), "ink", 0.006, seg=1)
    for k in range(12):
        p.box((-0.120 + k * 0.022, -0.0735, q0), (0.010, 0.004, 0.030), "gar_gold", 0.0)
    for x, m in ((-0.22, "od_blue"), (0.23, "ind_orange")):
        p.tube(spline([(x, 0.16, q0 + 0.10), (x * 0.9, 0.02, q0 + 0.05), (x * 0.8, -0.07, q0 + 0.09)], 5), 0.011, m, 6)
    ob = p.build(40)
    ob["texts"] = {"plate": [0.0, r + 0.0225, 0.36, 0.37, 0.080]}
    ob["slot"] = [0.0, 0.0, q0]
    ob["ring"] = [0.0, r * 1.13, -0.50]
    e = Model("FassLed", parent="fass")                                        # leuchtet hinter dem Bullauge
    with e.placed(Matrix.Rotation(-0.62, 4, "Z") @ move((0, r - 0.005, -0.12))) as q:
        for k in range(9):
            q.box((-0.062 + 0.026 * (k % 3) * 1.4, 0.0105, -0.068 + 0.022 * (k // 3)), (0.020, 0.004, 0.009), "ai_led" if k != 4 else "ind_lamp", 0.0)
    e.build()
    d = Model("FassDeckel", origin=(-r + 0.03, 0, -h - 0.03), parent="fass")
    d.turned([(-h - 0.050, 0.0), (-h - 0.046, 0.18), (-h - 0.032, r - 0.03), (-h - 0.006, r - 0.012), (-h - 0.003, 0.0)], "ind_orange", axis="z", seg=36)
    d.torus((0, 0, -h - 0.105), 0.150, 0.018, "wg_brass", "z", 28, 8)          # Handrad
    for k in range(3):
        a = k * math.pi / 3
        d.rod((math.cos(a) * 0.148, math.sin(a) * 0.148, -h - 0.105), (-math.cos(a) * 0.148, -math.sin(a) * 0.148, -h - 0.105), 0.012, "wg_brass", 8, 0.0)
    d.cyl((0, 0, -h - 0.085), 0.030, 0.090, "wg_brass", "z", seg=14, r=0.006)
    for k in range(10):
        a = k * TAU / 10 + 0.3
        d.cyl((math.cos(a) * (r - 0.055), math.sin(a) * (r - 0.055), -h - 0.036), 0.014, 0.014, "ind_rust", "z", seg=6, r=0.003)
    d.box((-r + 0.03, 0, -h - 0.030), (0.045, 0.16, 0.040), "ind_zinc", 0.010, seg=1)
    d.build(40)


def buoy():
    """Boje in Orange mit weißem Band und Henkel; schwimmt mit dem Ursprung auf der Wasserlinie."""
    p = Model("boje")
    lathe_y(p, [(-0.22, 0.0), (-0.20, 0.075), (-0.10, 0.185), (-0.015, 0.215)], "od_red", (0, 0, 0), 24)
    lathe_y(p, [(-0.015, 0.215), (0.0, 0.219), (0.075, 0.212), (0.090, 0.206)], "white", (0, 0, 0), 24)
    lathe_y(p, [(0.090, 0.206), (0.16, 0.165), (0.215, 0.085), (0.225, 0.050), (0.265, 0.045), (0.270, 0.0)], "ind_orange", (0, 0, 0), 24)
    p.torus((0, 0.295, 0), 0.040, 0.012, "ind_zinc", "z", 16, 6)
    p.rod((0.0, 0.25, 0.0), (0.0, 0.70, 0.0), 0.009, "ind_zinc", 7, 0.0)
    rows = [[(0.010 + 0.24 * t, 0.70 - v * 0.15 * (1 - 0.85 * t) - 0.02 * t, 0.022 * math.sin(t * 5)) for v in (0, 0.5, 1)] for t in (0, 0.2, 0.4, 0.6, 0.8, 1.0)]
    sheet(p, rows, 0.005, "gas_yellow")
    tuft(p, (0.05, -0.20, 0.03), -0.16, 5, 6, ("home_leaf_dark", "od_moss"))
    p.build()


# --- Der verlassene Lieferwagen ---------------------------------------------------------------------

def overgrowth():
    """Was seit 2019 auf dem Postvan wächst, in seinen Koordinaten (Bug nach -Z, Dach auf 2,42 m)."""
    p = Model("vanbewuchs")
    rng = random.Random(19)
    for k, (x, z, sx, sz) in enumerate(((-0.55, 0.30, 0.42, 0.60), (0.35, 1.55, 0.55, 0.42), (0.62, -0.55, 0.30, 0.45), (-0.25, -0.95, 0.40, 0.25), (-0.70, 1.75, 0.26, 0.34))):
        y = 2.445 - 0.055 * (abs(x) / 0.95) ** 3
        moss(p, (x, y, z), (sx, 0.055, sz), 30 + k)
    tuft(p, (-0.50, 2.47, 0.35), 0.26, 12, 41)
    tuft(p, (0.42, 2.47, 1.50), 0.30, 14, 42)
    tuft(p, (0.66, 2.46, -0.45), 0.20, 8, 43)
    for k, (x, z, h, r) in enumerate(((-0.30, 0.62, 0.13, 0.080), (-0.16, 0.50, 0.09, 0.055), (0.20, 1.76, 0.11, 0.065))):
        mushroom(p, (x, 2.47, z), h, r, 0.15 * (-1) ** k, seed=k)
    # Bäumchen, das aus dem Dachlüfter wächst
    limb(p, [(0.05, 2.44, 0.95), (0.02, 2.75, 0.93), (0.08, 3.05, 0.97), (0.05, 3.34, 0.94)], [0.030, 0.024, 0.018, 0.010], "birch", 9, 3)
    for k in range(5):
        egg(p, (0.045, 2.60 + 0.14 * k, 0.94), (0.026 - 0.003 * k, 0.010, 0.026 - 0.003 * k), "bark", 8, 4)
    for k, (dx, y, dz, r) in enumerate(((-0.20, 3.02, 0.10, 0.17), (0.25, 3.10, -0.06, 0.19), (0.02, 3.42, 0.0, 0.22), (-0.10, 3.24, -0.18, 0.16), (0.14, 3.26, 0.18, 0.15))):
        p.rod((0.05, y - 0.15, 0.95), (0.05 + dx * 0.8, y, 0.95 + dz * 0.8), 0.010, "birch", 6, 0.0)
        stone(p, (0.05 + dx, y + 0.04, 0.95 + dz), (r, r * 0.82, r), "land_leaf" if k % 2 else "home_leaf", 60 + k, 2, 0.20)
    # Vogelnest zwischen den Panda-Ohren
    for k in range(26):
        a = rng.uniform(0, TAU)
        c = Vector((math.cos(a) * 0.15, 2.475 + 0.0029 * k, -1.38 + math.sin(a) * 0.13))
        t = Vector((-math.sin(a), rng.uniform(-0.25, 0.25), math.cos(a))) * 0.085
        p.tube([c - t, c + Vector((0, 0.012, 0)), c + t], 0.0075, "od_straw" if k % 3 else "bark", 5)
    egg(p, (0, 2.465, -1.38), (0.13, 0.035, 0.11), "land_straw_dark", 12, 5)
    for x, z in ((-0.045, -1.36), (0.040, -1.41), (0.030, -1.33)):
        egg(p, (x, 2.525, z), (0.030, 0.038, 0.030), "home_sky", 10, 6)
    # Ranken an beiden Flanken
    for k, (s, z0, z1, y1) in enumerate(((-1, 1.95, 0.55, 2.10), (-1, 0.95, 1.60, 1.55), (1, 2.05, 1.30, 1.95), (1, -0.95, -0.30, 1.30))):
        pts = []
        m = 9
        for i in range(m):
            t = i / (m - 1)
            y = -0.05 + (y1 + 0.05) * t
            x = s * (1.035 - 0.075 * max(y - 1.2, 0.0) + (0.10 if y < 0.55 else 0.0) * (1 - t))
            pts.append((x, y, z0 + (z1 - z0) * t + 0.10 * math.sin(t * 8 + k)))
        limb(p, pts, [0.018 - 0.0014 * i for i in range(m)], "bark", 6, 3, cap=1)
        path = spline(pts, 4)
        for i in range(3, len(path), 2):
            q = path[i]
            for d in (-1, 1):
                size = rng.uniform(0.11, 0.17)
                with p.placed(Matrix.Translation(q + Vector((s * 0.026, rng.uniform(-0.02, 0.02), d * 0.055))) @ lib._rot((rng.uniform(-0.6, 0.6), 0, -s * (math.pi / 2 - rng.uniform(0.15, 0.55))))) as l:
                    leaf(l, (0, 0, 0), size, d * 1.2 + rng.uniform(-0.4, 0.4), "land_leaf" if (i + d) % 3 else "land_leaf_dark", 0.0, i)
    # Räder stecken in Erde, darum Farn und Gras
    for k, (x, z) in enumerate(((-0.86, -1.42), (0.86, -1.42), (-0.86, 1.56), (0.86, 1.56))):
        s = 1 if x > 0 else -1
        for i, (dx, dz, r) in enumerate(((0.10, -0.34, 0.20), (0.12, 0.33, 0.18), (0.20, 0.02, 0.17), (0.02, -0.48, 0.13))):
            stone(p, (x + s * dx, 0.02, z + dz), (r, r * 0.55, r * 1.05), "home_soil" if i % 2 else "land_soil", 80 + k * 4 + i, 2, 0.18)
        fern(p, (x + s * 0.42, 0.0, z + (0.30 if k % 2 else -0.26)), 0.52 + 0.06 * (k % 2), 8, 90 + k)
        tuft(p, (x + s * 0.30, 0.0, z - 0.42), 0.34, 10, 100 + k)
    fern(p, (0.35, 0.0, -2.72), 0.60, 9, 120)
    fern(p, (-0.62, 0.0, -2.62), 0.46, 8, 121)
    # Ein Ast liegt quer über Haube und Scheibe
    limb(p, [(-1.35, 1.45, -2.30), (-0.55, 1.62, -2.42), (0.25, 1.52, -2.47), (1.05, 1.24, -2.58), (1.55, 0.95, -2.66)], [0.045, 0.052, 0.046, 0.034, 0.018], "bark", 9, 3)
    limb(p, [(0.25, 1.52, -2.47), (0.50, 1.86, -2.40), (0.62, 2.10, -2.42)], [0.026, 0.018, 0.009], "bark", 7, 3)
    limb(p, [(-0.55, 1.62, -2.42), (-0.70, 1.95, -2.52), (-0.98, 2.15, -2.60)], [0.026, 0.017, 0.009], "bark", 7, 3)
    for k, (x, y, z) in enumerate(((0.62, 2.12, -2.42), (0.52, 1.92, -2.44), (-0.98, 2.16, -2.60), (-0.78, 2.02, -2.55), (1.55, 0.98, -2.66), (1.30, 1.12, -2.64), (1.02, 1.30, -2.60))):
        leaf(p, (x, y, z), 0.15, k * 1.3, "gar_leaf_dry" if k % 2 else "od_straw", 0.4 * (-1) ** k, k)
    # Laub auf Dach und Stoßstangen
    for k in range(26):
        x, z = rng.uniform(-0.85, 0.85), rng.uniform(-1.3, 2.25)
        leaf(p, (x, 2.475 - 0.06 * (abs(x) / 0.95) ** 3, z), rng.uniform(0.08, 0.13), rng.uniform(0, TAU), rng.choice(("gar_leaf_dry", "od_straw", "home_rust", "land_orange")), rng.uniform(-0.12, 0.12), k)
    p.build(50)


PARCELS = ((0.44, 0.30, 0.34), (0.36, 0.22, 0.30), (0.30, 0.34, 0.28), (0.50, 0.24, 0.36))


def parcels():
    """Vier Päckchen, durchweicht und verbeult. „Paket<n>Band“ ist das Klebeband, die Klappen „Paket<n>L“ und
    „Paket<n>R“ drehen um ihre Außenkante (z-Achse)."""
    for n, (w, h, d) in enumerate(PARCELS, 1):
        name = "paket%d" % n
        t = 0.012
        p = Model(name)
        mats = ("card", "wg_card")
        p.box((0, t / 2, 0), (w, t, d), mats[n % 2], 0.003, seg=1)
        for s in (-1, 1):
            p.box((s * (w - t) / 2, h / 2, 0), (t, h, d), mats[n % 2], 0.004, seg=1)
            p.box((0, h / 2, s * (d - t) / 2), (w - 2 * t, h - 0.001, t), mats[n % 2], 0.004, seg=1)
        # dunkler Wasserrand unten, Adresszettel, Pfeile
        for s in (-1, 1):
            p.box((s * w / 2, h * 0.11, 0), (0.0030, h * 0.20, d * 0.985), "land_plank", 0.0)
            p.box((0, h * 0.11, s * d / 2), (w * 0.985, h * 0.20, 0.0030), "land_plank", 0.0)
        with p.on("-z", (0.0, h * 0.60, -d / 2)) as q:
            q.plate(rect(0, 0, w * 0.66, h * 0.50), "casino_paper", 0.0, 0.002, 0.006)
        # Holzwolle innen
        rng = random.Random(300 + n)
        p.box((0, h * 0.30, 0), (w - 2 * t - 0.002, h * 0.50, d - 2 * t - 0.002), "land_straw_dark", 0.015, seg=2)
        for k in range(22):
            x, z, a = rng.uniform(-0.36, 0.36) * w, rng.uniform(-0.34, 0.34) * d, rng.uniform(0, TAU)
            p.tube([(x + math.cos(a) * u * 0.05, h * 0.57 + 0.014 * math.cos(u * 2.2 + k), z + math.sin(a) * u * 0.05) for u in (-1, -0.3, 0.4, 1)], 0.005, "od_straw" if k % 3 else "land_straw", 4)
        moss(p, (-w * 0.46, 0.02, d * 0.30), (0.09, 0.035, 0.09), 310 + n)
        ob = p.build()
        ob["texts"] = {"label": [0.0, h * 0.60, -d / 2 - 0.0035, w * 0.58, h * 0.40]}
        ob["slot"] = [0.0, h * 0.62, 0.0]
        for s, tag in ((-1, "L"), (1, "R")):
            f = Model("Paket%d%s" % (n, tag), origin=(s * w / 2, h, 0), parent=name)
            f.box((s * w / 4, h + t / 2, 0), (w / 2 - 0.0015, t, d), mats[n % 2], 0.003, seg=1)
            if n == 2 and s > 0:                                               # auf diesem hat eine Tasse gestanden
                f.torus((0.09, h + t + 0.0004, 0.05), 0.038, 0.0035, "gar_coffee", "y", 20, 4)
            f.build()
        b = Model("Paket%dBand" % n, parent=name)
        b.box((0, h + t + 0.0012, 0), (0.055, 0.0024, d + 0.006), "tape" if n % 2 else "od_blue", 0.0)
        for s in (-1, 1):
            b.box((0, h + t - 0.045, s * (d / 2 + 0.0022)), (0.055, 0.092, 0.0024), "tape" if n % 2 else "od_blue", 0.0)
        b.build()


# Ungeöffnete Ladung in Fahrzeugkoordinaten: Mitte der Unterseite, Maße (Breite, Höhe, Tiefe), Drehung, Klebeband
CARGO = (
    ((0.60, 0.565, 2.21), (0.52, 0.25, 0.36), 0.03, "tape"),                    # rechts, darauf steht Brendas Paket
    ((0.62, 0.565, 1.78), (0.46, 0.30, 0.36), -0.05, "od_blue"), ((0.60, 0.867, 1.78), (0.40, 0.24, 0.32), 0.10, "tape"),
    ((-0.17, 0.565, 2.21), (0.38, 0.17, 0.30), 0.06, "od_blue"),                 # im Gang, darauf die Retoure
    ((-0.63, 0.640, 1.93), (0.31, 0.30, 0.42), 0.0, "tape"), ((-0.62, 0.640, 1.53), (0.28, 0.22, 0.30), 0.08, "tape"),
    ((-0.62, 0.640, 0.98), (0.31, 0.36, 0.46), 0.0, "od_blue"), ((-0.63, 0.640, 0.10), (0.30, 0.26, 0.40), 0.05, "tape"),
    ((-0.62, 1.120, 1.52), (0.30, 0.26, 0.30), -0.10, "tape"), ((-0.62, 1.120, 0.80), (0.31, 0.24, 0.44), 0.0, "tape"),
    ((-0.63, 1.600, 1.92), (0.28, 0.20, 0.34), 0.07, "od_blue"), ((-0.62, 1.600, 1.00), (0.31, 0.30, 0.42), 0.0, "tape"),
    ((0.22, 0.565, 1.12), (0.44, 0.28, 0.34), 0.7, "tape"), ((0.66, 0.565, 1.10), (0.34, 0.40, 0.34), 0.12, "tape"),
)


def cargo():
    """Der Rest der Ladung als ein Netz: durchweichte Kartons im Regal und am Boden, nur zum Ansehen."""
    p = Model("fracht")
    rng = random.Random(77)
    for k, ((x, y, z), (w, h, d), a, band) in enumerate(CARGO):
        ca, sa = math.cos(a), math.sin(a)

        def put(dx, dy, dz, size, mat, r):
            p.box((x + dx * ca + dz * sa, y + dy, z - dx * sa + dz * ca), size, mat, r, rot=(0, a, 0), seg=1)
        put(0, h / 2, 0, (w, h, d), ("card", "wg_card")[k % 2], 0.010)
        put(0, h * 0.11, 0, (w + 0.004, h * 0.16, d + 0.004), "land_plank", 0.0)     # Wasserrand
        put(0, h - 0.040, 0, (0.050, 0.086, d + 0.006), band, 0.0)
        put(rng.choice((-1, 1)) * (0.035 + w * 0.17), h * 0.55, d / 2 + 0.002, (w * 0.34, h * 0.34, 0.004), "casino_paper", 0.0)
        put(w / 2 + 0.002, h * 0.55, rng.uniform(-0.05, 0.05), (0.004, h * 0.34, d * 0.42), "casino_paper", 0.0)
    p.build()


def twine():
    """Paketschnur mit Schleife und Anhänger um den großen Karton (0,42 × 0,95 × 0,42 m, Ursprung am Boden)."""
    p = Model("schnur")
    w, h, r = 0.42, 0.95, 0.009
    e = w / 2 + 0.006
    top = h + 0.006
    for a, b in (((-e, 0.0, 0), (-e, top, 0)), ((e, 0.0, 0), (e, top, 0)), ((-e, top, 0), (e, top, 0)), ((0, 0.0, -e), (0, top, -e)), ((0, 0.0, e), (0, top, e)), ((0, top, -e), (0, top, e)),
                 ((-e, h * 0.52, -e), (e, h * 0.52, -e)), ((-e, h * 0.52, e), (e, h * 0.52, e)), ((-e, h * 0.52, -e), (-e, h * 0.52, e)), ((e, h * 0.52, -e), (e, h * 0.52, e))):
        p.rod(a, b, r, "od_red", 7, 0.0)
    for s in (-1, 1):                                                          # Schleife
        p.tube(spline([(0, top + 0.01, 0), (s * 0.07, top + 0.065, 0.015), (s * 0.13, top + 0.050, 0.0), (s * 0.10, top + 0.012, -0.012), (0, top + 0.01, 0)], 5), 0.0085, "od_red", 7)
        limb(p, [(0, top + 0.01, 0), (s * 0.05, top + 0.012, -0.07), (s * 0.09, top + 0.004, -0.13)], [0.008, 0.008, 0.007], "od_red", 7, 3)
    egg(p, (0, top + 0.014, 0), (0.020, 0.016, 0.020), "od_red", 9, 6)
    with p.on("-z", (0.0, h * 0.70, -e - 0.010)) as q:                          # Anhänger
        q.plate([(-0.150, 0.075), (0.120, 0.075), (0.155, 0.045), (0.155, -0.045), (0.120, -0.075), (-0.150, -0.075)], "casino_paper", 0.0, 0.003, 0.008)
        q.plate(circle(0.128, 0.0, 0.012, 12), "od_red", 0.003, 0.0045)
    ob = p.build()
    ob["texts"] = {"tag": [0.015, h * 0.70, -e - 0.0145, 0.235, 0.115]}


# --- Cold Wallet ----------------------------------------------------------------------------------

SAFE = (0.78, 0.96, 0.66)     # Breite, Höhe, Tiefe


def safe():
    """Alter Panzerschrank, der vom Laster fiel: Tür mit Zahlenrad, Griff und drei Lampen; innen vereist.
    Bewegliche Teile: TresorTuer (Gelenk links), daran TresorRad, TresorGriff und TresorLampe1–3."""
    w, h, d = SAFE
    p = Model("tresor")
    case = block((w, h, d), "wg_petrol", (0, h / 2, 0), 0.045, 3)
    cut(case, block((w - 0.17, h - 0.17, d - 0.10), "wg_iron", (0, h / 2, -0.065), 0.02), "DIFFERENCE")
    soften(case, 0.010, 2)
    p.skin([case])
    for s in (-1, 1):                                                          # Seiten: Zierleisten, Nieten, Rost
        for y in (0.12, h - 0.12):
            p.box((s * (w / 2 + 0.002), y, 0), (0.010, 0.030, d - 0.10), "wg_brass", 0.004, seg=1)
        for z in (-0.24, 0.0, 0.24):
            for y in (0.12, h - 0.12):
                egg(p, (s * (w / 2 + 0.008), y, z), (0.008, 0.012, 0.012), "gar_gold", 8, 5)
    p.box((0, h + 0.001, 0.02), (w - 0.18, 0.010, d - 0.20), "wg_petrol2", 0.004, seg=1)
    rng = random.Random(55)
    for k in range(9):
        r = rng.uniform(0.02, 0.05)
        egg(p, (rng.uniform(0.18, 0.34), h + 0.006, rng.uniform(-0.05, 0.22)), (r, 0.005, r * rng.uniform(0.7, 1.3)), "od_rust", 9, 4)
    # Delle: Beim Sturz verlor eine Ecke den Lack
    stone(p, (w / 2 - 0.03, h - 0.02, d / 2 - 0.05), (0.075, 0.055, 0.080), "od_rust", 5, 2, 0.14)
    # Zurrgurt vom Laster hängt noch halb darüber
    pts = [(-0.10, h + 0.012, 0.36), (-0.10, h + 0.016, 0.30), (-0.095, h + 0.016, -0.05), (-0.09, h + 0.016, -0.20)]
    sheet(p, [[(x - 0.028, y, z), (x, y + 0.001, z), (x + 0.028, y, z)] for x, y, z in spline(pts, 3)], 0.005, "ind_orange")
    sheet(p, [[(x - 0.028, y, z), (x + 0.028, y, z)] for x, y, z in spline([(-0.10, h + 0.010, 0.345), (-0.11, h - 0.10, 0.352), (-0.13, 0.30, 0.356), (-0.20, 0.02, 0.44), (-0.34, 0.015, 0.62)], 5)], 0.005, "ind_orange")
    # Fach: Eis an der Decke, ein Einlegeboden, Geldbündel
    y0 = 0.085
    p.box((0, 0.46, -0.02), (w - 0.172, 0.018, d - 0.22), "wg_steel", 0.004, seg=1)
    for k in range(11):                                                       # Eiszapfen
        x = -0.27 + 0.054 * k + rng.uniform(-0.012, 0.012)
        z = -0.27 + rng.uniform(0.0, 0.10)
        ln = rng.uniform(0.06, 0.17)
        limb(p, [(x, h - 0.080, z), (x, h - 0.085 - ln * 0.5, z), (x + 0.004, h - 0.085 - ln, z)], [0.020, 0.012, 0.003], "wg_frost", 7, 2, cap=0)
    for k in range(9):
        r = rng.uniform(0.04, 0.09)
        egg(p, (rng.uniform(-0.25, 0.25), h - 0.086, rng.uniform(-0.24, 0.10)), (r, 0.012, r), "wg_frost", 10, 5)
    # Aufgeworfene Erde, wo er aufschlug
    for k in range(17):
        a = k * TAU / 17 + rng.uniform(-0.12, 0.12)
        r = rng.uniform(0.07, 0.15)
        # vorn bleibt Platz für die Tür
        if -2.35 < math.atan2(math.sin(a), math.cos(a)) < -0.75:
            r *= 0.55
        stone(p, (math.cos(a) * 0.56, 0.02, math.sin(a) * 0.50), (r * 1.2, r * 0.62, r), "home_soil" if k % 3 else "land_soil", 400 + k, 2, 0.2)
    tuft(p, (-0.52, 0.02, 0.30), 0.30, 10, 71)
    tuft(p, (0.55, 0.02, 0.12), 0.26, 9, 72)
    tuft(p, (0.20, 0.02, 0.50), 0.32, 10, 73)
    ob = p.build(40)
    ob["slot"] = [0.0, 0.52, -0.10]
    g = Model("TresorGeld", parent="tresor")                                   # eigenes Teil: Es geht mit
    for k, (x, z) in enumerate(((-0.20, -0.10), (-0.08, -0.12), (0.05, -0.09), (0.17, -0.12), (-0.14, 0.05), (0.10, 0.05))):
        for i in range(2 + k % 2):
            a = rng.uniform(-0.15, 0.15)
            g.box((x, y0 + 0.022 + 0.040 * i, z), (0.105, 0.036, 0.170), "casino_green", 0.006, rot=(0, a, 0), seg=1)
            g.box((x, y0 + 0.022 + 0.040 * i, z), (0.1095, 0.0402, 0.034), "od_bone", 0.003, rot=(0, a, 0), seg=1)
    g.build(40)
    # Tür
    dw, dh = w - 0.10, h - 0.10
    f = -d / 2                                                                 # Vorderkante des Gehäuses
    t = Model("TresorTuer", origin=(-dw / 2, h / 2, f - 0.012), parent="tresor")
    t.box((0, h / 2, f - 0.028), (dw, dh, 0.052), "wg_petrol2", 0.018, seg=3)
    t.box((0, h / 2, f + 0.022), (dw - 0.12, dh - 0.12, 0.046), "wg_steel", 0.010, seg=1)
    z = f - 0.0545
    for x in (-1, 1):
        t.box((x * (dw / 2 - 0.045), h / 2, z - 0.001), (0.012, dh - 0.09, 0.006), "wg_brass", 0.002, seg=1)
    for y in (-1, 1):
        t.box((0, h / 2 + y * (dh / 2 - 0.045), z - 0.001), (dw - 0.102, 0.012, 0.006), "wg_brass", 0.002, seg=1)
    for y in (0.24, h - 0.24):                                                 # Scharniere
        t.cyl((-dw / 2 - 0.012, y, f - 0.022), 0.026, 0.130, "wg_brass", "y", seg=14, r=0.006)
    paper(t, (0.045, 0.655, z - 0.004), 0.430, 0.250, 0.05, 31)
    t.box((0.055, 0.470, z - 0.004), (0.250, 0.052, 0.010), "wg_iron", 0.010, seg=2)    # Fassung der Lampen
    for k in range(7):                                                         # Reif kriecht aus der Fuge
        r = rng.uniform(0.02, 0.045)
        egg(t, (rng.uniform(-0.30, 0.30), 0.063 + rng.uniform(0, 0.015), z + 0.002), (r * 1.4, r * 0.7, 0.007), "wg_frost", 9, 5)
        egg(t, (dw / 2 - 0.012, 0.12 + 0.115 * k, z + 0.004), (0.020, r * 1.2, 0.007), "wg_frost", 8, 5)
    tb = t.build(40)
    tb["texts"] = {"note": [0.045 + dw / 2, 0.655 - h / 2, -0.0560, 0.390, 0.200]}
    dial = (0.115, 0.285, z - 0.012)
    c = Model("TresorRad", origin=dial, parent="TresorTuer")
    c.turned([(dial[2] + 0.014, 0.0), (dial[2] + 0.014, 0.108), (dial[2] + 0.002, 0.108), (dial[2] - 0.006, 0.098), (dial[2] - 0.008, 0.062), (dial[2] - 0.034, 0.052), (dial[2] - 0.038, 0.044), (dial[2] - 0.038, 0.0)],
             "wg_enamel", (dial[0], dial[1], 0), "z", 36)
    c.torus((dial[0], dial[1], dial[2] - 0.001), 0.106, 0.008, "wg_brass", "z", 36, 6)
    for k in range(36):
        a = k * TAU / 36
        r0, r1 = (0.071, 0.095) if k % 4 == 0 else (0.081, 0.095)
        m = (r0 + r1) / 2
        c.box((dial[0] + math.cos(a) * m, dial[1] + math.sin(a) * m, dial[2] - 0.0085), (r1 - r0, 0.005 if k % 4 == 0 else 0.0028, 0.003), "ink", 0.0, rot=(0, 0, a))
    for k in range(14):                                                        # geriffelter Knopf
        a = k * TAU / 14
        c.box((dial[0] + math.cos(a) * 0.049, dial[1] + math.sin(a) * 0.049, dial[2] - 0.022), (0.008, 0.007, 0.022), "wg_brass", 0.002, rot=(0, 0, a), seg=1)
    c.box((dial[0], dial[1] + 0.028, dial[2] - 0.0395), (0.008, 0.026, 0.004), "od_red", 0.0)
    c.build(40)
    at = (-0.165, 0.285, z - 0.010)
    g = Model("TresorGriff", origin=at, parent="TresorTuer")
    g.cyl(at, 0.046, 0.026, "wg_brass", "z", seg=20, r=0.006)
    for k in range(3):
        a = math.pi / 2 + k * TAU / 3
        tip = (at[0] + math.cos(a) * 0.112, at[1] + math.sin(a) * 0.112, at[2] - 0.034)
        g.rod((at[0], at[1], at[2] - 0.016), tip, 0.012, "wg_brass", 9, 0.0)
        egg(g, tip, (0.022, 0.022, 0.022), "wg_black", 10, 7)
    egg(g, (at[0], at[1], at[2] - 0.016), (0.028, 0.028, 0.018), "gar_gold", 12, 6)
    g.build(40)
    for k in range(3):
        m = Model("TresorLampe%d" % (k + 1), parent="TresorTuer")
        egg(m, (-0.020 + 0.075 * k, 0.470, z - 0.011), (0.017, 0.017, 0.012), "ai_led", 12, 7)
        m.build()


# --- Baumstumpf ------------------------------------------------------------------------------------

def stump():
    """Hohler Stumpf mit Astloch, darin eine Nische. Die Äste davor sind eigene Teile Ast1–4."""
    n = 40

    def ring(r, y, amp, flare):
        out = []
        for k in range(n):
            a = k * TAU / n
            root = max(0.0, math.sin(a * 3 + 0.6)) ** 2 * flare
            w = 1.0 + amp * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, y * 1.2))) + 0.022 * math.sin(k * 2.7) + root
            out.append((math.cos(a) * r * w, y + (0.05 * math.sin(a * 2 + 1.0) + 0.03 * math.sin(a * 5) if y > 0.7 else 0.0), math.sin(a) * r * w))
        return out
    body = Model("tmp").loft([ring(0.74, -0.25, 0.16, 0.45), ring(0.68, 0.0, 0.16, 0.40), ring(0.60, 0.14, 0.15, 0.24), ring(0.545, 0.36, 0.14, 0.10), ring(0.52, 0.62, 0.13, 0.05), ring(0.505, 0.84, 0.13, 0.03)], "bark")
    ob = to_object(body.bm, None)
    hollow = Model("tmp")
    egg(hollow, (0.02, 0.42, -0.44), (0.225, 0.270, 0.360), "hall_soil", 24, 16)
    cut(ob, to_object(hollow.bm, None), "DIFFERENCE")
    p = Model("stumpf")
    p.skin([ob])
    # Schnittfläche mit Jahresringen
    for k, r in enumerate((0.470, 0.385, 0.295, 0.205, 0.110)):
        rows = [[(math.cos(a) * r * (1 + 0.05 * math.sin(a * 3)), 0.862 + 0.004 * k + 0.05 * math.sin(a * 2 + 1.0) * r / 0.52, math.sin(a) * r * (1 + 0.05 * math.sin(a * 3)))
                 for a in (i * TAU / 32 for i in range(32))]]
        bm = bmesh.new()
        c = bm.verts.new((0, 0.862 + 0.004 * k, 0))
        vs = [bm.verts.new(q) for q in rows[0]]
        for i in range(32):
            bm.faces.new((c, vs[(i + 1) % 32], vs[i]))
        p.merge(bm, "land_log" if k % 2 == 0 else "land_plank")
    # Wulst um das Astloch
    pts = []
    for k in range(25):
        a = k * TAU / 24
        x, y = 0.02 + math.cos(a) * 0.235, 0.42 + math.sin(a) * 0.280
        zz = -math.sqrt(max(0.545 ** 2 - x * x, 0.05)) - 0.02 - (0.05 if y < 0.25 else 0.0)
        pts.append((x, y, zz))
    p.tube(pts, 0.042, "land_plank_dark", 8)
    # Moos, Pilze, Farn, Wurzelsteine
    for k, (x, y, zz, sx, sz) in enumerate(((-0.30, 0.86, 0.10, 0.20, 0.24), (0.30, 0.87, 0.22, 0.15, 0.14), (-0.55, 0.16, -0.30, 0.16, 0.18), (0.62, 0.10, 0.10, 0.18, 0.2), (0.10, 0.08, 0.68, 0.24, 0.14))):
        moss(p, (x, y, zz), (sx, 0.05, sz), 500 + k)
    for k, (x, y, zz, hh, r) in enumerate(((0.36, 0.86, -0.16, 0.12, 0.075), (0.27, 0.86, -0.25, 0.08, 0.050), (-0.62, 0.05, -0.38, 0.15, 0.085), (-0.74, 0.03, -0.24, 0.10, 0.060))):
        mushroom(p, (x, y, zz), hh, r, 0.2 * (-1) ** k, seed=k + 7)
    for k, y in enumerate((0.34, 0.46, 0.57)):                                 # Baumpilze an der Seite
        a = 2.95 + 0.22 * k
        egg(p, (math.cos(a) * 0.56, y, math.sin(a) * 0.56), (0.105 - 0.015 * k, 0.026, 0.100 - 0.012 * k), "od_straw" if k % 2 else "land_orange", 12, 5)
    fern(p, (0.78, 0.0, -0.22), 0.50, 9, 510)
    fern(p, (-0.62, 0.0, 0.52), 0.56, 9, 511)
    tuft(p, (0.50, 0.0, -0.62), 0.26, 9, 512)
    # Laubbett in der Nische
    rng = random.Random(8)
    for k in range(20):
        leaf(p, (rng.uniform(-0.13, 0.17), 0.232 + rng.uniform(0, 0.02), rng.uniform(-0.52, -0.25)), rng.uniform(0.07, 0.11), rng.uniform(0, TAU), rng.choice(("gar_leaf_dry", "home_rust", "od_straw")), rng.uniform(-0.2, 0.2), k)
    egg(p, (0.02, 0.200, -0.42), (0.17, 0.040, 0.20), "land_soil", 12, 5)
    ob = p.build(45)
    ob["slot"] = [-0.03, 0.300, -0.42]
    ob["jar"] = [0.30, 0.0, -0.86]
    # Äste, von unten nach oben davorgelegt
    for k, (y, tilt, yaw, ln) in enumerate(((0.20, 0.10, 0.10, 1.05), (0.36, -0.28, -0.14, 0.98), (0.52, 0.22, 0.16, 1.10), (0.66, -0.12, -0.06, 0.92)), 1):
        c = (0.02, y, -0.655 - 0.045 * k)
        q = Model("Ast%d" % k, origin=c, parent="stumpf")
        rng = random.Random(530 + k)
        with q.placed(move(c, yaw=yaw, roll=tilt)) as a:
            limb(a, [(-ln / 2, 0.01, 0.02), (-ln * 0.2, 0.025, 0.0), (ln * 0.15, 0.0, -0.015), (ln / 2, 0.03, 0.01)], [0.030, 0.026, 0.022, 0.010], "bark", 8, 3)
            for i in range(11):                                                # Zweige mit Nadeln
                t = -0.42 + 0.088 * i
                s = 1 if i % 2 else -1
                size = 0.23 * (1.0 - 0.45 * max(t, 0.0) * 2) * rng.uniform(0.85, 1.15)
                rows = []
                for j in range(6):
                    u = j / 5
                    half = 0.052 * math.sin(math.pi * min(u * 0.9 + 0.1, 1.0)) * (1.0 if j % 2 else 0.62) + 0.003
                    x, yy = ln * t + size * u * 0.72, s * size * u * 0.75
                    rows.append([(x - s * half * 0.7, yy + half * 0.7, -0.02 - 0.05 * math.sin(u * 3)), (x, yy, -0.035 - 0.05 * math.sin(u * 3)), (x + s * half * 0.7, yy - half * 0.7, -0.02 - 0.05 * math.sin(u * 3))])
                sheet(a, rows, 0.006, "land_leaf_dark" if i % 3 else "home_leaf_dark")
        q.build(45)


def jar():
    """Einmachglas für die neue Batterie: halb voll mit Münzen und ein paar Scheinen, Schlitz im Deckel."""
    p = Model("spardose")
    rng = random.Random(3)
    for k in range(34):
        a, r = rng.uniform(0, TAU), math.sqrt(rng.uniform(0, 1)) * 0.058
        p.cyl((math.cos(a) * r, 0.016 + 0.0026 * k, math.sin(a) * r), 0.0165, 0.005, "gar_gold" if k % 4 else "gpu_copper", "y", seg=12, r=0.0,
              rot=(rng.uniform(-0.35, 0.35), 0, rng.uniform(-0.35, 0.35)))
    for k in range(3):
        a = k * 2.1
        limb(p, [(math.cos(a) * 0.02, 0.09, math.sin(a) * 0.02), (math.cos(a) * 0.035, 0.14, math.sin(a) * 0.035), (math.cos(a) * 0.045, 0.178, math.sin(a) * 0.045)], [(0.024, 0.006), (0.026, 0.005), (0.022, 0.005)], "casino_green", 8, 2)
    lathe_y(p, [(0.0, 0.0), (0.0, 0.074), (0.012, 0.082), (0.165, 0.082), (0.190, 0.066), (0.205, 0.066), (0.205, 0.062), (0.188, 0.062), (0.163, 0.077), (0.014, 0.077), (0.008, 0.0)], "wg_glass", (0, 0, 0), 24)
    lathe_y(p, [(0.200, 0.0), (0.200, 0.071), (0.222, 0.071), (0.226, 0.066), (0.226, 0.0)], "od_red", (0, 0, 0), 24)
    p.box((0, 0.2265, 0), (0.046, 0.003, 0.010), "ink", 0.0)
    with p.on("-z", (0, 0.105, -0.0835)) as q:
        q.plate(rect(0, 0, 0.128, 0.078), "casino_paper", 0.0, 0.002, 0.006)
    ob = p.build(40)
    ob["texts"] = {"label": [0.0, 0.105, -0.0865, 0.114, 0.062]}


# --- Gegenstände --------------------------------------------------------------------------------------

def beeper():
    """Rauchmelder, 0,15 m groß, 5,6 cm hoch: vergilbtes Gehäuse, Lüftungsschlitze, Prüfknopf. „Led“ blinkt."""
    p = Model("beeper")
    y0 = -0.028
    lathe_y(p, [(y0, 0.0), (y0, 0.066), (y0 + 0.008, 0.0715), (y0 + 0.010, 0.075), (y0 + 0.024, 0.075), (y0 + 0.030, 0.071)], "tint", (0, 0, 0), 36)
    lathe_y(p, [(y0 + 0.030, 0.071), (y0 + 0.031, 0.064), (y0 + 0.038, 0.064)], "ink", (0, 0, 0), 36)
    lathe_y(p, [(y0 + 0.037, 0.0), (y0 + 0.037, 0.0685), (y0 + 0.042, 0.0685), (y0 + 0.050, 0.055), (y0 + 0.053, 0.036), (y0 + 0.053, 0.0)], "tint_light", (0, 0, 0), 36)
    for k in range(18):
        a = k * TAU / 18
        p.box((math.cos(a) * 0.066, y0 + 0.034, math.sin(a) * 0.066), (0.008, 0.009, 0.005), "tint_dark", 0.0, rot=(0, -a, 0))
    lathe_y(p, [(y0 + 0.050, 0.0), (y0 + 0.050, 0.017), (y0 + 0.0545, 0.0165), (y0 + 0.0555, 0.013), (y0 + 0.0555, 0.0)], "tint_dark", (0.012, 0, 0.008), 20)
    leaf(p, (-0.040, y0 + 0.052, 0.022), 0.045, 0.7, "gar_leaf_dry", 0.28, 2)
    for k in range(3):                                                         # Kratzer eines Tiers, das auch genervt war
        p.box((0.045, y0 + 0.0480, -0.012 - 0.008 * k), (0.030, 0.0016, 0.0022), "land_plank_dark", 0.0, rot=(0, 0.2, -0.42))
    p.build(40)
    q = Model("Led", parent="beeper")
    egg(q, (-0.020, y0 + 0.0525, -0.030), (0.0050, 0.0032, 0.0050), "land_beacon", 10, 6)
    q.build()


def wallet():
    """Gefrorene Brieftasche, 13 × 10 cm: Leder mit Naht, Reif, Eiskanten, ein Schein klemmt heraus."""
    p = Model("cold_wallet")
    for s, m in ((-1, "tint_dark"), (1, "tint")):
        p.box((0, s * 0.0078 - 0.0035, 0), (0.122, 0.0135, 0.090), m, 0.006, seg=3)
    p.cyl((0, -0.0035, 0.0405), 0.0142, 0.120, "tint_dark", "x", seg=14, r=0.004)      # Rücken
    p.box((0.006, -0.0035, -0.0415), (0.098, 0.0040, 0.012), "casino_green", 0.0012, rot=(0, 0.05, 0), seg=1)
    y = 0.0118
    for k in range(14):                                                        # Naht
        p.box((-0.052 + 0.008 * k, y, -0.038), (0.0050, 0.0016, 0.0016), "od_bone", 0.0)
    for s in (-1, 1):
        for k in range(8):
            p.box((s * 0.0545, y, -0.030 + 0.008 * k), (0.0016, 0.0016, 0.0050), "od_bone", 0.0)
    for k in range(3):                                                         # Schneeflocke geprägt
        a = k * math.pi / 3
        p.box((-0.012, y, 0.004), (0.040, 0.0018, 0.0036), "wg_frost", 0.0006, rot=(0, a, 0), seg=1)
    rng = random.Random(21)
    for k in range(13):
        a = rng.uniform(0, TAU)
        x, z = math.cos(a) * 0.052, math.sin(a) * 0.036
        r = rng.uniform(0.007, 0.014)
        egg(p, (x, y - 0.0005, z), (r, 0.0030, r * 0.8), "wg_frost", 9, 5)
    for k in range(7):                                                         # Eiszapfen an der Vorderkante
        x = -0.046 + 0.015 * k
        limb(p, [(x, 0.006, -0.0440), (x, -0.004, -0.0462), (x, -0.0165, -0.0466)], [0.0050, 0.0036, 0.0010], "wg_frost", 6, 2, cap=0)
    p.build(40)


stage = lib.Stage("SWF_LostFinds", "lost_finds.glb", "LostFinds")
for make in (winch, barrel, buoy, overgrowth, parcels, cargo, twine, safe, stump, jar, beeper, wallet):
    make()
tech.shelve(0.5)
result = stage.finish()
print("LOST_FINDS", {k: v for k, v in result.items() if k != "parts"})
if "--closeups" in sys.argv:
    def family(name):
        return [k for k, v in lib.PARTS.items() if k == name or v.parent and (v.parent == name or lib.PARTS[v.parent].parent == name)]
    groups = {name: family(name) for name in [k for k, v in lib.PARTS.items() if not v.parent]}
    lib._preview_tint = lambda *_a: None                                       # hier färbt kein Bausatz-Material
    lib.closeups(stage, sys.argv[sys.argv.index("--closeups") + 1], groups, (-0.45, 0.42, -0.9))
