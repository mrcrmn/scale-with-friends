"""Geschichten am Weg (build_country_decor.py): Friedhof der Start-ups, Krypto-Schuppen, abgestürzte
Drohne, Funkmast mit Beobachterposten, Gründerbus, Roboter-Teststrecke, Kabelgraben, First Commit."""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from country_shapes import (BLACK, DARK, GALV, GALV_DARK, LEAF, LEAF_DARK, LOG, MOSS, PLANK, RUBBER, RUST, SOIL, STONE, STONE_DARK, WHITE,
                            at, berm, boards, corrugated, curve, deck, egg, lattice, leaf, limb, model, patches, plank, pole, puff, rock, text, tuft, wheel)
from homes_parts import bloom


# --- Friedhof der gescheiterten Start-ups; Inschriften schreibt das Spiel ----------------------

def bed(p, w, l, seed, flowers=0, mat="land_red"):
    """Grabbeet vor dem Stein: Umrandung, Erde, auf Wunsch Blumen."""
    rng = random.Random(seed)
    z = -0.18 - l / 2
    for s in (-1, 1):
        p.box((s * w / 2, 0.05, z), (0.07, 0.16, l), STONE_DARK, 0.014)
    p.box((0, 0.05, z - l / 2), (w + 0.07, 0.16, 0.07), STONE_DARK, 0.014)
    egg(p, (0, 0.02, z), (w / 2 - 0.02, 0.13, l / 2 - 0.02), SOIL, 12, 6)
    for k in range(flowers):
        x, q = rng.uniform(-0.6, 0.6) * w / 2, z + rng.uniform(-0.7, 0.7) * l / 2
        h = rng.uniform(0.24, 0.34)
        pole(p, (x, 0.08, q), (x + 0.02, h, q), 0.007, LEAF_DARK, 4)
        bloom(p, (x + 0.02, h, q), 0.065, mat, "land_yellow", 5, (0.2, 1, -0.5))
        leaf(p, (x, 0.10, q), (x + rng.uniform(-0.12, 0.12), 0.18, q + 0.06), 0.05, LEAF, 0.3)


def grave_round():
    """Klassischer runder Stein, Schriftfläche 0,58 × 0,5 m um 0,72 m Höhe."""
    p = model("grave_round")
    top = [(0.36 * math.cos(math.pi * k / 12), 0.80 + 0.30 * math.sin(math.pi * k / 12)) for k in range(13)]
    p.plate([(-0.36, 0.0), (0.36, 0.0)] + top, STONE, -0.09, 0.09, 0.0)
    rim = [(0.31 * math.cos(math.pi * k / 12), 0.79 + 0.255 * math.sin(math.pi * k / 12)) for k in range(13)]
    with p.on("-z", (0, 0, -0.09)) as q:
        q.plate([(-0.31, 0.34), (0.31, 0.34)] + rim, "land_white", 0.0, 0.008)
    p.box((0, 0.10, 0), (0.92, 0.22, 0.30), STONE_DARK, 0.03)
    puff(p, (0.30, 1.02, 0.02), 0.075, MOSS, 1, 0.5)
    puff(p, (-0.38, 0.20, -0.10), 0.07, MOSS, 1, 0.5)
    bed(p, 0.84, 1.35, 3, 6, "land_red")
    p.build(40)


def grave_app():
    """Grabstein als App-Symbol mit Zähler „0“; Schriftfläche 0,62 × 0,5 m um 0,62 m Höhe."""
    p = model("grave_app")
    p.plate(tech.rect(0, 0.64, 0.86, 0.86), "tint", -0.10, 0.10, 0.21, 6)
    with p.on("-z", (0, 0.64, -0.10)) as q:
        q.plate(tech.rect(0, 0, 0.74, 0.74), WHITE, 0.0, 0.008, 0.16, 6)
        q.cyl((0.36, 0.36, 0.02), 0.135, 0.06, "land_red", "z", seg=20, r=0.015)
        text(q, "0", 0.19, WHITE, 1, 0.03, (0.36, 0.365), 0.0506)
    p.box((0, 0.10, 0), (1.02, 0.22, 0.34), STONE_DARK, 0.03)
    bed(p, 0.92, 1.30, 7, 0)
    tuft(p, (0.18, 0.08, -0.72), 0.24, 7, LEAF, 5)
    tuft(p, (-0.22, 0.08, -1.05), 0.20, 6, LEAF_DARK, 6)
    p.build(40)


def grave_laptop():
    """Aufgeklappter Laptop aus Stein, der Bildschirm trägt die Inschrift (0,80 × 0,48 m, Mitte 0,72 m)."""
    p = model("grave_laptop")
    p.box((0, 0.09, 0), (1.20, 0.20, 0.30), STONE_DARK, 0.03)
    with p.placed(at((0, 0.22, 0.02), 0, 11)) as q:
        q.plate(tech.rect(0, 0.38, 1.06, 0.76), "land_slate", -0.05, 0.05, 0.05, 4)
        with q.on("-z", (0, 0.40, -0.05)) as f:
            f.plate(tech.rect(0, 0, 0.94, 0.62), "land_screen", 0.0, 0.006, 0.02)
    p.box((0, 0.15, -0.46), (1.06, 0.10, 0.76), "land_slate", 0.03)
    keys = [(-0.43 + i * 0.0785 + 0.012 * r, 0.15 - r * 0.082, 0.062, 0.062) for r in range(4) for i in range(11 if r else 12)]
    with p.on("+y", (0, 0.2008, -0.52)) as q:
        q.quads([(-x, -y, w, h) for x, y, w, h in keys], STONE, 0.0)
        q.quads([(0, 0.235, 0.34, 0.16)], STONE, 0.0)
    tuft(p, (0.58, 0.02, -0.55), 0.26, 7, LEAF, 8)
    tuft(p, (-0.62, 0.02, -0.10), 0.22, 6, LEAF_DARK, 9)
    puff(p, (-0.42, 0.21, -0.72), 0.08, MOSS, 1, 0.4)
    p.build(40)


def grave_obelisk():
    """Das Einhorn unter den Gräbern: Obelisk mit abgebrochener Spitze, Schriftfläche 0,42 m breit um 0,95 m."""
    p = model("grave_obelisk")
    p.box((0, 0.13, 0), (1.05, 0.28, 1.05), STONE_DARK, 0.035)
    p.box((0, 0.36, 0), (0.78, 0.20, 0.78), STONE, 0.03)

    def ring(h, y):
        return [Vector((-h, y, -h)), Vector((h, y, -h)), Vector((h, y, h)), Vector((-h, y, h))]
    p.loft([ring(0.285, 0.45), ring(0.215, 1.92)], STONE)
    p.loft([ring(0.215, 1.92), [Vector((-0.20, 2.02, -0.20)), Vector((0.20, 2.10, -0.20)), Vector((0.20, 1.98, 0.20)), Vector((-0.20, 1.95, 0.20))]], STONE)
    with p.placed(at((0.98, 0.17, -0.44), 34, 0, 84)) as q:                      # die Spitze liegt daneben
        q.loft([ring(0.20, 0.0), ring(0.17, 0.22), ring(0.012, 0.42)], STONE)
    with p.placed(at((0, 1.62, -0.232), 0, 2.7)) as q:                           # Bewertung zu Lebzeiten
        q.cyl((0, 0, 0), 0.135, 0.03, "land_yellow", "z", seg=20, r=0.008)
        with q.on("-z", (0, 0, -0.0155)) as f:
            text(f, "1B", 0.15, WHITE, 1, 0.03)
    puff(p, (-0.40, 0.29, 0.36), 0.10, MOSS, 1, 0.4)
    tuft(p, (-0.56, 0.0, -0.50), 0.26, 8, LEAF, 2)
    p.build(35)


def grave_open():
    """Frisch ausgehoben: Loch, Erdhaufen, Spaten und ein Stein, auf dem noch nichts steht."""
    p = model("grave_open")
    p.plate([(-0.38, 0.0), (0.38, 0.0), (0.38, 0.86), (0.28, 0.98), (-0.28, 0.98), (-0.38, 0.86)], STONE, -0.08, 0.08, 0.05, 3)
    p.box((0, 0.08, 0), (0.92, 0.18, 0.28), STONE_DARK, 0.03)
    deck(p, [(-0.44, -1.75), (0.44, -1.75), (0.44, -0.22), (-0.44, -0.22)], -0.05, 0.035, BLACK, 0.08)
    for a, b, r in (((-0.50, 0.02, -0.25), (-0.52, 0.02, -1.75), 0.10), ((0.50, 0.02, -0.25), (0.50, 0.02, -1.80), 0.09), ((-0.45, 0.02, -1.82), (0.45, 0.02, -1.84), 0.10)):
        limb(p, [a, (Vector(a) + Vector(b)) * 0.5 + Vector((0.02, 0.01, 0)), b], [(r, r * 0.8), (r * 1.3, r), (r, r * 0.7)], SOIL, 8, 3)
    rock(p, (1.06, 0.10, -1.0), (0.50, 0.42, 0.72), SOIL, 4, 2, 0.18)
    for k, (x, z) in enumerate(((0.62, -0.42), (1.45, -0.45), (1.50, -1.55), (0.72, -1.72))):
        rock(p, (x, 0.03, z), (0.09, 0.08, 0.10), SOIL, k + 7, 1, 0.2)
    spade(p, (1.02, 0.30, -0.95), 12, 9)
    p.build(40)


def spade(p, c, yaw=0.0, lean=0.0):
    """Spaten, steckt mit dem Blatt in c."""
    with p.placed(at(c, yaw, lean)) as q:
        q.plate([(-0.105, 0.30), (0.105, 0.30), (0.10, 0.04), (0.0, -0.06), (-0.10, 0.04)], GALV, -0.006, 0.006, 0.02, 2)
        pole(q, (0, 0.26, 0), (0, 1.05, 0), 0.018, LOG, 8)
        q.box((0, 1.08, 0), (0.14, 0.035, 0.035), LOG, 0.012)


def grave_light():
    """Grablicht in rotem Glas."""
    p = model("grave_light")
    p.cyl((0, 0.075, 0), 0.052, 0.15, "land_beacon", "y", r2=0.060, seg=12, r=0.008)
    p.cyl((0, 0.165, 0), 0.064, 0.035, "land_yellow", "y", r2=0.045, seg=12, r=0.008)
    p.build(40)


def cemetery_arch():
    """Schmiedeeiserner Bogen mit Schriftzug, Durchgang 1,7 m."""
    p = model("cemetery_arch")
    for s in (-1, 1):
        p.box((s * 1.12, 0.86, 0), (0.34, 1.86, 0.34), STONE, 0.03)
        p.box((s * 1.12, 1.83, 0), (0.44, 0.10, 0.44), STONE_DARK, 0.025)
        egg(p, (s * 1.12, 2.01, 0), (0.15, 0.15, 0.15), STONE_DARK, 14, 8)
        puff(p, (s * 1.12 + 0.14, 0.55, -0.16), 0.13, LEAF_DARK, 2, 1.4, 0.2, 4 + s)
        puff(p, (s * 1.12 + 0.05, 0.24, -0.18), 0.16, LEAF, 2, 1.1, 0.2, 7 + s)
    for r, t in ((0.0, 0.028), (0.44, 0.024)):
        p.tube([(-math.cos(math.pi * k / 18) * (1.02 + r * 0.1), 1.86 + (0.46 + r) * math.sin(math.pi * k / 18), 0) for k in range(19)], t, BLACK, seg=6)
    for k in range(1, 18):
        a = math.pi * k / 18
        if 4 < k < 14:
            continue
        pole(p, (-math.cos(a) * 1.02, 1.86 + 0.46 * math.sin(a), 0), (-math.cos(a) * 1.064, 1.86 + 0.90 * math.sin(a), 0), 0.010, BLACK, 5)
    for z, turn in ((-0.012, 0.0), (0.012, math.pi)):
        with p.placed(Matrix.Translation((0, 0, z)) @ Matrix.Rotation(turn + math.pi, 4, "Y")) as q:
            word = "EXIT STRATEGY"
            for i, ch in enumerate(word):                                      # Buchstaben folgen dem Bogen
                a = (i - (len(word) - 1) / 2) * 0.118
                if ch != " ":
                    with q.placed(Matrix.Translation((math.sin(a) * 1.02, 1.86 + 0.66 * math.cos(a) + 0.02, 0)) @ Matrix.Rotation(-a * 0.72, 4, "Z")) as f:
                        text(f, ch, 0.235, "land_yellow", 1, 0.03)
    for s in (-1, 1):                                                          # Torflügel, offen
        with p.placed(at((s * 0.93, 0, 0.02), s * 74 + (180 if s < 0 else 0))) as q:
            for y in (0.20, 1.10):
                q.box((-0.42, y, 0), (0.84, 0.045, 0.03), BLACK, 0.006, seg=1)
            for k in range(7):
                x = -0.03 - k * 0.13
                pole(q, (x, 0.12, 0), (x, 1.22 + 0.10 * math.sin(math.pi * k / 6), 0), 0.013, BLACK, 5)
    p.build(40)


def cemetery_fence():
    """2 m niedriger Eisenzaun entlang x, mit Lanzenspitzen; Pfosten am linken Ende."""
    p = model("cemetery_fence")
    p.box((-1.0, 0.42, 0), (0.09, 0.98, 0.09), BLACK, 0.012)
    egg(p, (-1.0, 0.95, 0), (0.06, 0.07, 0.06), BLACK, 8, 6)
    for y in (0.20, 0.70):
        p.box((0, y, 0), (2.0, 0.035, 0.025), BLACK, 0.0)
    for k in range(12):
        x = -0.83 + k * 0.152
        p.box((x, 0.44, 0), (0.022, 0.80, 0.022), BLACK, 0.0)
        p.cyl((x, 0.89, 0), 0.026, 0.12, BLACK, "y", r2=0.002, seg=4, r=0.0)
    p.build(40)


# --- Krypto-Mine -------------------------------------------------------------------------------

FAN_X, FAN_Y = (-1.22, -0.60, 0.02), (0.70, 1.32)


def crypto_shed():
    """Schiefer Schuppen, der ganz sicher keine Mine ist: Lüfterwand, fünf Schlösser, armdickes Kabel."""
    p = model("crypto_shed")
    w, d = 3.6, 2.5
    front = -d / 2
    mats = (PLANK, DARK, PLANK, LOG)
    p.box((0, 0.06, 0), (w, 0.16, d), DARK, 0.02)
    p.box((0, 1.10, 0.04), (w - 0.24, 1.96, d - 0.26), BLACK, 0.0)             # dunkler Kern hinter den Fugen
    boards(p, -w / 2, -1.60, 0.12, 2.16, front, mats, 1, 0.2, r=0.0)
    boards(p, 0.40, w / 2, 0.12, lambda x: 2.16 + 0.02 * x, front, mats, 3, 0.2, r=0.0)
    boards(p, -1.60, 0.40, 1.66, 2.16, front, mats, 5, 0.2, r=0.0)
    boards(p, -1.60, 0.40, 0.12, 0.36, front, mats, 6, 0.2, r=0.0)
    for s in (-1, 1):
        with p.placed(at((s * w / 2, 0, 0), 90)) as q:
            boards(q, -d / 2, d / 2, 0.12, lambda x: 2.16 + 0.40 * (0.5 - x / d), 0, mats, 20 + s, 0.21, r=0.0)
    boards(p, -w / 2, w / 2, 0.12, 2.55, d / 2, mats, 9, 0.21, r=0.0)
    for x in (-w / 2, w / 2):
        for z, h in ((front, 2.24), (d / 2, 2.62)):
            p.box((x, h / 2, z), (0.13, h, 0.13), DARK, 0.014, rot=(0, 0, 0.012))
    # Lüfterwand: Rahmen mit Gitter; die Flügel kommen aus crypto_fan
    for x in FAN_X:
        for y in FAN_Y:
            with p.on("-z", (x, y, front - 0.03)) as q:
                q.box((0, 0, 0), (0.60, 0.60, 0.05), GALV_DARK, 0.02, seg=1)
                q.ink(tech.circle(0, 0, 0.255, 24), BLACK, 45)
                q.torus((0, 0, 0.03), 0.262, 0.018, GALV, "z", 16, 3)
                q.torus((0, 0, 0.085), 0.17, 0.007, GALV, "z", 12, 3)
                for k in range(4):
                    a = math.pi * k / 4 + 0.2
                    pole(q, (-math.cos(a) * 0.262, -math.sin(a) * 0.262, 0.085), (math.cos(a) * 0.262, math.sin(a) * 0.262, 0.085), 0.007, GALV, 3)
    # Tür mit Schlössern, grünes Licht am Spalt
    with p.on("-z", (0.98, 0, front - 0.02)) as q:
        q.box((0, 1.02, 0.02), (0.84, 1.78, 0.04), DARK, 0.012, seg=1)
        boards(q, -0.40, 0.40, 0.16, 1.88, 0.045, (PLANK, PLANK, LOG), 12, 0.16, 0.02, 0.003, 0.0)
        for y in (0.42, 1.62):
            q.box((0, y, 0.062), (0.80, 0.11, 0.022), DARK, 0.008, seg=1)
        q.box((0, 1.02, 0.062), (0.11, 1.30, 0.020), DARK, 0.008, rot=(0, 0, -0.52), seg=1)
        q.box((0, 0.135, 0.044), (0.78, 0.022, 0.012), "land_led", 0.0)
        q.box((-0.412, 1.02, 0.044), (0.012, 1.70, 0.012), "land_led", 0.0)
        for k in range(5):
            y = 0.62 + k * 0.215
            q.box((0.36, y + 0.055, 0.072), (0.17, 0.034, 0.02), GALV, 0.006, seg=1)
            q.box((0.36, y - 0.018, 0.090), (0.080, 0.072, 0.030), ("land_yellow", GALV, "land_red", "land_yellow", "land_blue")[k], 0.012, seg=1)
            q.tube([(0.36 + 0.026 * math.cos(a), y + 0.016 + 0.040 * math.sin(a), 0.090) for a in [math.pi * i / 6 for i in range(7)]], 0.007, GALV, seg=5)
    # Dach, Abluft, Schüssel, Kabelbündel zum Mast
    corrugated(p, (0, 2.45, -0.02), w + 0.44, d + 0.56, GALV, 16, 0.020, (-0.152, 0, 0))
    corrugated(p, (0.74, 2.475, 0.10), 1.05, d + 0.40, RUST, 5, 0.020, (-0.152, 0, 0))
    p.cyl((-1.05, 2.72, 0.55), 0.17, 0.62, GALV, "y", seg=16, r=0.01)
    p.cyl((-1.05, 3.08, 0.55), 0.27, 0.10, GALV_DARK, "y", r2=0.05, seg=16, r=0.01)
    limb(p, [(1.80, 1.75, 0.35), (2.06, 1.68, 0.35), (2.14, 1.10, 0.38), (2.10, 0.10, 0.42)], [0.13, 0.135, 0.13, 0.13], GALV, 12, 5)
    p.box((1.82, 1.75, 0.35), (0.08, 0.42, 0.42), GALV_DARK, 0.02)
    pole(p, (1.55, 2.5, 0.9), (1.55, 3.0, 0.9), 0.022, GALV_DARK, 7)
    with p.placed(at((1.55, 3.02, 0.84), 24, 34)) as q:
        q.turned([(0.0, 0.0), (-0.03, 0.12), (-0.09, 0.26), (-0.10, 0.27), (-0.075, 0.26), (-0.015, 0.12), (0.012, 0.0)], WHITE, axis="z", seg=20)
        pole(q, (0, 0, 0), (0, 0.0, -0.27), 0.010, GALV_DARK, 5)
        q.cyl((0, 0, -0.28), 0.03, 0.05, BLACK, "z", seg=8, r=0.006)
    pole(p, (-2.55, -0.2, 0.75), (-2.62, 4.35, 0.78), 0.085, DARK, 10)        # Strommast, großzügig angezapft
    p.box((-2.60, 4.02, 0.77), (1.10, 0.09, 0.09), DARK, 0.012)
    for x in (-3.02, -2.60, -2.18):
        p.cyl((x, 4.13, 0.77), 0.040, 0.13, WHITE, "y", seg=10, r=0.012)
    for k, (dx, mat) in enumerate(((0.0, BLACK), (0.05, "land_orange"), (-0.05, BLACK), (0.09, "land_blue"))):
        p.tube(curve([(-2.18 - 0.4 * (k % 3), 4.16, 0.77), (-2.0 + dx, 3.1 - k * 0.1, 0.72), (-1.86 + dx, 2.35, 0.55 + dx), (-1.88, 1.70 - 0.06 * k, 0.30 + dx)], 4), 0.028, mat, seg=5)
    p.box((-1.86, 1.42, 0.30), (0.12, 0.62, 0.48), GALV, 0.02)                 # Zähler, dreht sich schwindlig
    with p.on("-x", (-1.922, 1.48, 0.30)) as q:
        q.cyl((0, 0, 0), 0.15, 0.05, BLACK, "z", seg=18, r=0.01)
        q.cyl((0, 0, 0.028), 0.125, 0.012, WHITE, "z", seg=18, r=0.0)
        q.box((0, 0.02, 0.038), (0.16, 0.036, 0.008), BLACK, 0.0)
        q.box((0.02, -0.04, 0.038), (0.10, 0.012, 0.006), "land_red", 0.0)
    for k, (x, z) in enumerate(((2.0, -0.9), (-1.95, -0.95), (0.35, -1.42))):
        tuft(p, (x, 0, z), 0.34, 8, (LEAF, LEAF_DARK)[k % 2], k + 3)
    p.box((1.55, 0.18, -1.62), (0.52, 0.34, 0.40), "card", 0.012, rot=(0, 0.3, 0))
    p.box((1.36, 0.50, -1.60), (0.42, 0.28, 0.34), "card", 0.012, rot=(0, -0.2, 0))
    p.build(38)


def crypto_fan():
    """Flügel der Lüfterwand, Ursprung in der Nabe, Achse Z."""
    p = model("crypto_fan")
    p.rotor(0.245, 0.055, 7, GALV, "land_red", -0.012, 0.010, 0.55)
    p.build(40)


# --- Drohne im Baum ----------------------------------------------------------------------------

def drone_crashed():
    """Lieferdrohne, kopflastig, mit Paket am Gurt; ein Arm ist geknickt. Ursprung in der Mitte."""
    p = model("drone_crashed")
    p.box((0, 0, 0), (0.50, 0.20, 0.72), WHITE, 0.07, seg=3)
    p.box((0, 0.085, 0.04), (0.34, 0.10, 0.44), "land_orange", 0.04)
    p.box((0, 0.0, -0.355), (0.26, 0.10, 0.04), "land_lens", 0.02)
    p.cyl((0, -0.06, -0.33), 0.05, 0.08, "land_lens", "z", seg=12, r=0.01)
    p.cyl((0, 0.145, 0.20), 0.020, 0.02, "land_beacon", "y", seg=10, r=0.004)
    for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        tip = Vector((sx * 0.74, 0.05, sz * 0.72))
        if (sx, sz) == (-1, -1):
            limb(p, [(sx * 0.2, 0.02, sz * 0.25), (sx * 0.48, 0.03, sz * 0.48), (sx * 0.62, -0.24, sz * 0.60)], [0.035, 0.034, 0.030], BLACK, 8, 2)
            tip = Vector((sx * 0.62, -0.28, sz * 0.60))
        else:
            pole(p, (sx * 0.2, 0.02, sz * 0.25), tip, 0.030, BLACK, 8)
        p.cyl(tip + Vector((0, 0.03, 0)), 0.062, 0.12, GALV_DARK, "y", seg=12, r=0.012)
        if (sx, sz) in ((1, -1), (1, 1)):
            for k in range(2):
                a = 0.6 + math.pi * k + sz
                length = 0.34 if (k, sz) != (0, -1) else 0.15                     # ein Blatt ist abgebrochen
                p.box(tip + Vector((math.cos(a) * length / 2, 0.105, math.sin(a) * length / 2)), (length, 0.010, 0.050), BLACK, 0.0, rot=(0.15, -a, 0))
    for s in (-1, 1):
        p.tube(curve([(s * 0.16, -0.08, -0.26), (s * 0.24, -0.26, -0.28), (s * 0.24, -0.26, 0.28), (s * 0.16, -0.08, 0.26)], 4), 0.014, BLACK, seg=6)
    p.tube([(0.02, -0.08, 0), (0.05, -0.62, 0.03)], 0.012, "land_yellow", seg=5)
    with p.placed(at((0.06, -0.86, 0.03), 24, 6, 5)) as q:                       # Paket
        q.box((0, 0, 0), (0.46, 0.34, 0.38), "card", 0.014)
        q.box((0, 0, 0), (0.07, 0.346, 0.386), "tape", 0.0)
        q.box((0, 0, 0), (0.468, 0.346, 0.06), "land_yellow", 0.0)
        with q.on("-z", (0, 0, -0.194)) as f:
            tech.icon_this_way_up(f, -0.13, 0.05, 0.10)
    p.build(40)


def drone_rotor():
    """Letzter Rotor, der noch zuckt."""
    p = model("drone_rotor")
    p.box((0, 0, 0), (0.70, 0.010, 0.050), BLACK, 0.0, rot=(0.12, 0, 0))
    p.cyl((0, 0, 0), 0.028, 0.03, "land_orange", "y", seg=8, r=0.004)
    p.build(40)


# --- Funkmast und sein treuester Beobachter ----------------------------------------------------

def radio_mast():
    """Gittermast, 14 m, mit Sektorantennen, Richtfunk, Technikschrank und rotem Licht."""
    p = model("radio_mast")
    p.box((0, 0.02, 0), (2.5, 0.24, 2.5), STONE, 0.05)
    corner = lattice(p, 1.45, 0.46, 13.2, 11, GALV, 0.042, 0.016, 0.12)

    def back(t):
        return (corner(2, t) + corner(3, t)) * 0.5
    for s in (-1, 1):
        pole(p, back(0.01) + Vector((s * 0.17, 0, 0.05)), back(0.98) + Vector((s * 0.17, 0, 0.05)), 0.016, GALV_DARK, 5)
    for k in range(30):
        c = back(0.02 + k * 0.032) + Vector((0, 0, 0.05))
        pole(p, c - Vector((0.17, 0, 0)), c + Vector((0.17, 0, 0)), 0.011, GALV_DARK, 4)
    for ring in (12.4, 10.6):                                                  # drei Sektoren je Ebene
        p.torus((0, ring, 0), 0.60, 0.024, GALV_DARK, "y", 18, 5)
        for k in range(3):
            a = math.tau * k / 3 - math.pi / 2 + (0.5 if ring < 12 else 0.0)
            with p.placed(Matrix.Translation((math.cos(a) * 0.66, ring, math.sin(a) * 0.66)) @ Matrix.Rotation(-a - math.pi / 2, 4, "Y")) as q:
                q.box((0, 0, -0.10), (0.30, 1.45, 0.14), WHITE, 0.045)
                q.box((0, -0.58, 0.05), (0.18, 0.22, 0.12), GALV_DARK, 0.01)
                pole(q, (0, -0.8, 0.02), (0, 0.8, 0.02), 0.026, GALV_DARK, 6)
    for y, a, r in ((8.7, 200.0, 0.42), (7.3, 330.0, 0.34)):                   # Richtfunk
        with p.placed(at((0, y, 0), a) @ Matrix.Translation((0, 0, -0.62))) as q:
            q.cyl((0, 0, 0), r, 0.26, WHITE, "z", seg=20, r=0.04)
            q.cyl((0, 0, -0.14), r * 0.94, 0.03, GALV, "z", seg=20, r=0.01)
            pole(q, (0, 0, 0.1), (0, 0, 0.45), 0.05, GALV_DARK, 8)
    pole(p, (0, 13.3, 0), (0, 15.3, 0), 0.026, GALV_DARK, 6)
    p.cyl((0, 13.42, 0), 0.10, 0.10, GALV_DARK, "y", seg=12, r=0.01)
    p.cyl((0, 13.56, 0), 0.085, 0.20, "land_beacon", "y", seg=14, r=0.03)
    p.cyl((0.42, 7.9, -0.42), 0.055, 0.14, "land_beacon", "y", seg=10, r=0.02)
    with p.placed(at((1.02, 0.14, -0.62), 0)) as q:                            # Technikschrank, summt
        q.box((0, 0.74, 0), (0.98, 1.40, 0.62), GALV, 0.03)
        q.box((0, 1.47, -0.03), (1.06, 0.07, 0.74), GALV_DARK, 0.02)
        with q.on("-z", (0, 0.74, -0.311)) as f:
            for x in (-0.235, 0.235):
                f.plate(tech.rect(x, 0, 0.445, 1.28), WHITE, 0.0, 0.012, 0.015)
                for k in range(6):
                    f.box((x, 0.36 + k * 0.032, 0.014), (0.28, 0.012, 0.008), BLACK, 0.0)
            f.box((0.05, 0.0, 0.022), (0.022, 0.18, 0.025), BLACK, 0.006)
            bolt = [(-0.235 + 0.0, -0.22), (-0.10, -0.42), (-0.37, -0.42)]
            f.plate(bolt, "land_yellow", 0.012, 0.016, 0.012, 2)
            tech.bolt(f, -0.235, -0.355, 0.10, BLACK, 27.4)
    for k in range(4):
        p.tube(curve([(0.60, 0.42 + k * 0.05, -0.55), (0.42, 0.48 + k * 0.05, -0.36 + 0.03 * k), (0.32 + 0.02 * k, 1.2, 0.30), (0.10 + 0.045 * k, 4.0, 0.34), (0.06 + 0.03 * k, 12.0, 0.16)], 4), 0.020, BLACK, seg=5)
    p.build(38)


def palisade():
    """2,4 m Stabzaun entlang x, 1,9 m hoch, Pfosten am linken Ende."""
    p = model("palisade")
    p.box((-1.2, 0.92, 0.03), (0.08, 2.0, 0.08), GALV_DARK, 0.008)
    for y in (0.38, 1.52):
        p.box((0, y, 0.02), (2.4, 0.055, 0.035), GALV_DARK, 0.0)
    for k in range(13):
        x = -1.06 + k * 0.178
        p.plate([(x - 0.036, 0.10), (x + 0.036, 0.10), (x + 0.036, 1.80), (x, 1.90), (x - 0.036, 1.80)], GALV, -0.012, 0.0)
    p.build(40)


def watch_post():
    """Beobachterposten: Klappstuhl, Fernrohr, Aluhut, Kühlbox, Schirm mit Folie und eine Strichliste."""
    p = model("watch_post")
    with p.placed(at((0, 0, 0.10), 8)) as q:                                      # Klappstuhl
        for s in (-1, 1):
            pole(q, (s * 0.27, 0.0, -0.26), (s * 0.27, 0.52, 0.26), 0.016, GALV, 7)
            pole(q, (s * 0.27, 0.0, 0.28), (s * 0.27, 0.46, -0.24), 0.016, GALV, 7)
            pole(q, (s * 0.27, 0.44, 0.22), (s * 0.27, 1.02, 0.40), 0.016, GALV, 7)
            q.box((s * 0.29, 0.66, -0.02), (0.06, 0.03, 0.46), LOG, 0.012)
            pole(q, (s * 0.27, 0.45, -0.22), (s * 0.29, 0.65, -0.20), 0.014, GALV, 6)
        q.box((0, 0.45, 0.0), (0.54, 0.025, 0.46), "land_green", 0.010, rot=(-0.08, 0, 0))
        q.box((0, 0.80, 0.345), (0.54, 0.40, 0.025), "land_green", 0.010, rot=(0.30, 0, 0))
    with p.placed(at((-0.02, 0.50, 0.06), 20)) as q:                              # Aluhut liegt auf dem Sitz
        n = 14
        rings = [[Vector((math.cos(math.tau * k / n) * r * (1 + 0.05 * (-1) ** k), y, math.sin(math.tau * k / n) * r * (1 + 0.05 * (-1) ** k))) for k in range(n)]
                 for r, y in ((0.21, 0.0), (0.205, 0.022), (0.145, 0.03), (0.125, 0.11), (0.06, 0.21), (0.012, 0.29))]
        q.loft(rings, "chrome")
    for k in range(3):                                                         # Fernrohr auf Dreibein
        a = math.tau * k / 3 + 0.5
        pole(p, (-0.62, 1.02, -0.52), (-0.62 + math.cos(a) * 0.36, 0.0, -0.52 + math.sin(a) * 0.36), 0.015, LOG, 6)
    with p.placed(at((-0.62, 1.12, -0.52), -18, 34)) as q:
        q.cyl((0, 0, -0.10), 0.060, 0.50, BLACK, "z", seg=14, r=0.010)
        q.cyl((0, 0, -0.38), 0.075, 0.12, "land_yellow", "z", seg=14, r=0.010)
        q.cyl((0, 0, 0.20), 0.040, 0.14, GALV, "z", seg=12, r=0.008)
    p.box((0.78, 0.20, -0.10), (0.58, 0.34, 0.38), "land_blue", 0.04)            # Kühlbox, darauf Becher
    p.box((0.78, 0.41, -0.10), (0.61, 0.08, 0.41), WHITE, 0.03)
    p.cyl((0.90, 0.50, -0.12), 0.036, 0.10, "land_red", "y", r2=0.044, seg=10, r=0.006)
    pole(p, (0.46, 0.0, 0.62), (0.36, 2.10, 0.50), 0.020, LOG, 7)                 # Schirm, innen Folie
    with p.placed(at((0.355, 2.06, 0.49), 0, -5, 3)) as q:
        n = 8
        for lo, mat in ((0.0, "land_red"), (-0.018, "chrome")):
            bm = bmesh.new()
            tip = bm.verts.new((0, 0.32 + lo, 0))
            mid = [bm.verts.new((math.cos(math.tau * k / n) * 0.62, 0.20 + lo, math.sin(math.tau * k / n) * 0.62)) for k in range(n)]
            rim = [bm.verts.new((math.cos(math.tau * k / n) * 1.12, -0.06 + lo, math.sin(math.tau * k / n) * 1.12)) for k in range(n)]
            for k in range(n):
                j = (k + 1) % n
                for f in ((tip, mid[j], mid[k]), (mid[k], mid[j], rim[j], rim[k])):
                    bm.faces.new(f if lo == 0.0 else tuple(reversed(f)))
            q.merge(bm, mat)
    with p.placed(at((-0.95, 0, 0.62), 32)) as q:                               # Tafel mit Strichliste
        for s in (-1, 1):
            pole(q, (s * 0.30, 0, 0.0), (s * 0.24, 1.28, 0.16), 0.016, LOG, 6)
        pole(q, (0, 0, 0.62), (0, 1.22, 0.18), 0.016, LOG, 6)
        with q.placed(at((0, 0.86, 0.09), 0, 7)) as f:
            f.box((0, 0, 0), (0.78, 0.60, 0.025), WHITE, 0.012)
            with f.on("-z", (0, 0, -0.013)) as g:
                for r in range(2):
                    for i in range(3):
                        x, y = -0.24 + i * 0.21, 0.0 - r * 0.17
                        g.quads([(x + k * 0.026, y, 0.009, 0.10) for k in range(4)], BLACK, 0.0008)
                        g.ink([(x - 0.024, y - 0.046), (x - 0.014, y - 0.052), (x + 0.102, y + 0.046), (x + 0.092, y + 0.052)], "land_red", 2)
    p.build(40)


# --- Verlassener Gründerbus --------------------------------------------------------------------

def window(q, x, y, w, h):
    """Busfenster: dunkler Rahmen, darauf die Scheibe als flache Lage."""
    q.plate(tech.rect(x, y, w, h), GALV_DARK, 0.0, 0.014, 0.09, 3)
    q.ink(tech.rect(x, y, w - 0.08, h - 0.08), "land_screen", 25, 0.07, 3)


def founder_bus():
    """Kurzer Bus, längs zur Straße (Front nach -X): platte Reifen, Rost, Bretter vor den Fenstern, auf dem
    Dach der Hausrat einer Firma. Lack ist tint."""
    p = model("founder_bus")
    hz = 1.04
    side = lib.rounded([(-3.02, 0.46), (3.04, 0.46), (3.06, 2.46), (-2.78, 2.46), (-3.06, 1.36)], [0.20, 0.20, 0.34, 0.42, 0.30], 4)
    body = tech.slab(side, "tint", (1, 0, 0), (0, 1, 0), (0, 0, 1), -hz, hz)
    tech.soften(body, 0.08, 3)
    axles = (-1.95, 1.85)
    for x in axles:
        q = model("tmp")
        q.cyl((x, 0.40, 0), 0.53, 3.0, BLACK, "z", seg=22, r=0.0)
        lib.cut(body, lib.to_object(q.bm, None), "DIFFERENCE")
    bm = bmesh.new()
    bm.from_mesh(body.data)
    lib.drop(body)
    for y in (1.30, 1.36):
        lib.slice_at(bm, (0, 1, 0), y)
    idx = lib.MATS.index
    for f in bm.faces:                                                         # Zweifarbig mit Zierstreifen
        y = f.calc_center_median().y
        if f.material_index != idx(BLACK):
            f.material_index = idx(WHITE) if y > 1.36 else idx("land_yellow") if y > 1.30 else idx("tint")
    p.merge(bm, None)
    patches(p, [((-0.55, 0.52, -hz), (0.42, 0.22, 0.12)), ((2.72, 0.70, -hz), (0.30, 0.34, 0.12)), ((0.75, 0.50, -hz), (0.20, 0.12, 0.12)),
                ((-2.60, 0.62, -hz), (0.24, 0.20, 0.12)), ((1.7, 2.46, -0.3), (0.62, 0.10, 0.40)), ((0.9, 0.55, hz), (0.6, 0.25, 0.12)), ((3.05, 0.8, 0.4), (0.12, 0.4, 0.35))], RUST, 0.004)
    p.box((0, 0.50, 0), (5.6, 0.20, 1.5), BLACK, 0.02)
    for x in axles:
        for s in (-1, 1):
            with p.placed(Matrix.Translation((x, 0.33, s * 0.86)) @ Matrix.Rotation(math.pi / 2 * s, 4, "Y")) as q:
                wheel(q, (0, 0, 0), 0.42, 0.24, RUST, 1, 0.24, 14, 0)
    # Fenster zur Straße: Glas, Bretter, Vorhang; x läuft nach -X (Fahrtrichtung rechts im Bild)
    with p.on("-z", (0, 0, -hz)) as q:
        for k, x in enumerate((-2.38, -1.52, -0.66, 0.20)):
            window(q, x, 1.86, 0.76, 0.66)
            if k == 1:
                plank(q, (x, 1.98, 0.030), (0.92, 0.17, 0.025), PLANK, 3, tilt=0.09)
                plank(q, (x, 1.72, 0.034), (0.88, 0.16, 0.025), LOG, 6, tilt=0.09)
            elif k == 3:
                q.plate([(x - 0.33, 1.58), (x - 0.05, 1.58), (x - 0.14, 1.86), (x - 0.04, 2.14), (x - 0.33, 2.14)], "land_grape", 0.016, 0.020)
                q.plate([(x + 0.33, 1.58), (x + 0.10, 1.58), (x + 0.15, 1.86), (x + 0.06, 2.14), (x + 0.33, 2.14)], "land_grape", 0.016, 0.020)
            else:
                q.ink([(x - 0.20, 1.62), (x - 0.10, 1.62), (x + 0.16, 2.10), (x + 0.06, 2.10)], "land_cloth", 28)
        # Einstieg vorn, Falttür steht offen
        q.plate(tech.rect(1.02, 1.36, 0.74, 1.62), BLACK, 0.0, 0.008, 0.06, 3)
        window(q, 2.42, 1.90, 0.62, 0.60)
        with q.placed(Matrix.Translation((1.40, 0, 0.0)) @ Matrix.Rotation(-1.25, 4, "Y")) as f:
            f.box((0.18, 1.36, 0.0), (0.35, 1.58, 0.035), "tint", 0.015, seg=1)
            f.box((0.18, 1.70, 0.0), (0.25, 0.66, 0.040), "land_screen", 0.015, seg=1)
        q.box((1.02, 0.50, 0.12), (0.70, 0.05, 0.26), GALV_DARK, 0.01)
        text(q, "DISRUPT OR BUST", 0.33, WHITE, 1, 0.018, (-1.12, 1.03), 0.0045)
        for x in (-2.86, 2.80):
            q.box((x, 1.12, 0.012), (0.12, 0.07, 0.02), "land_orange", 0.008, seg=1)
        q.box((1.62, 2.12, 0.20), (0.05, 0.05, 0.40), BLACK, 0.01, seg=1)
        q.box((1.62, 1.96, 0.36), (0.07, 0.34, 0.20), BLACK, 0.03)
    with p.on("+z", (0, 0, hz)) as q:
        for x in (-2.35, -1.45, -0.55, 0.35, 1.25, 2.15):
            window(q, x, 1.86, 0.76, 0.66)
    # Front: geteilte Scheibe, ein Scheinwerfer fehlt, Stoßstange hängt
    lean = math.atan2(0.28, 1.10)
    with p.placed(Matrix.Translation((-2.955, 1.80, 0)) @ Matrix.Rotation(-lean, 4, "Z") @ tech.face("-x", (0, 0, 0))) as q:
        for s in (-1, 1):
            q.plate(tech.rect(s * 0.44, 0.03, 0.82, 0.74), GALV_DARK, 0.0, 0.018, 0.11, 4)
            q.plate(tech.rect(s * 0.44, 0.03, 0.74, 0.66), "land_screen", 0.0, 0.022, 0.09, 4)
        q.ink([(0.20, -0.10), (0.36, 0.06), (0.30, 0.22), (0.40, 0.05), (0.62, 0.12), (0.41, 0.02), (0.50, -0.20), (0.36, 0.01)], WHITE, 38)
    with p.placed(tech.face("-x", (-3.03, 0.94, 0))) as q:
        for s in (-1, 1):
            q.cyl((s * 0.72, 0, 0.0), 0.165, 0.06, GALV, "z", seg=18, r=0.015)
            q.cyl((s * 0.72, 0, 0.022), 0.130, 0.05, WHITE if s > 0 else BLACK, "z", seg=18, r=0.012)
        q.box((0, 0.0, 0.0), (0.86, 0.26, 0.05), BLACK, 0.03)
        for k in range(4):
            q.box((0, -0.085 + k * 0.057, 0.026), (0.80, 0.022, 0.02), GALV, 0.0)
        q.box((0.02, -0.40, 0.07), (2.05, 0.15, 0.09), GALV, 0.03, rot=(0, 0, 0.055))
    with p.placed(tech.face("+x", (3.05, 0, 0))) as q:
        q.plate(tech.rect(0, 1.86, 1.10, 0.62), "land_screen", 0.0, 0.014, 0.10, 4)
        for s in (-1, 1):
            q.box((s * 0.82, 0.98, 0.0), (0.13, 0.26, 0.04), "land_red", 0.02)
        q.box((0, 0.50, 0.05), (2.0, 0.15, 0.09), GALV, 0.03)
    # Dachgepäck: Reling, Koffer, alter Server, Zimmerpflanze, Satellitenschüssel
    for s in (-1, 1):
        pole(p, (-1.6, 2.64, s * 0.78), (2.6, 2.64, s * 0.78), 0.022, GALV_DARK, 6)
        for x in (-1.6, -0.2, 1.2, 2.6):
            pole(p, (x, 2.42, s * 0.78), (x, 2.64, s * 0.78), 0.018, GALV_DARK, 5)
    p.box((-0.95, 2.66, 0.05), (0.92, 0.34, 0.62), "land_barn", 0.05, rot=(0, 0.14, 0))
    p.box((-0.95, 2.66, 0.05), (0.10, 0.36, 0.64), LOG, 0.01, rot=(0, 0.14, 0))
    p.box((-0.90, 2.95, 0.02), (0.72, 0.24, 0.50), "land_cloth", 0.04, rot=(0, -0.20, 0))
    p.box((0.32, 2.68, -0.05), (0.86, 0.38, 0.66), BLACK, 0.02, rot=(0, 0.06, 0))
    with p.placed(at((0.32, 2.68, -0.05), 3.4) @ tech.face("-z", (0, 0, -0.332))) as q:
        for k in range(3):
            q.box((0, -0.11 + k * 0.11, 0), (0.78, 0.085, 0.012), GALV_DARK, 0.006)
            q.quads([(-0.30 + i * 0.05, -0.11 + k * 0.11, 0.03, 0.045) for i in range(7)], BLACK, 0.0066)
    p.cyl((1.35, 2.64, 0.15), 0.18, 0.32, "home_terra", "y", r2=0.23, seg=14, r=0.02)
    for k in range(9):
        a = math.tau * k / 9
        leaf(p, (1.35, 2.78, 0.15), (1.35 + math.cos(a) * 0.52, 3.02 + 0.22 * (k % 3), 0.15 + math.sin(a) * 0.52), 0.20, (LEAF, LEAF_DARK)[k % 2], 0.22)
    p.box((2.20, 2.60, -0.12), (0.52, 0.24, 0.46), "card", 0.012, rot=(0, -0.25, 0))
    rng = random.Random(6)                                                     # Natur holt sich den Bus
    for k, (x, z, r) in enumerate(((-2.7, -1.25, 0.42), (-1.35, -1.20, 0.34), (0.35, -1.18, 0.40), (1.25, -1.30, 0.30), (2.5, -1.28, 0.46), (3.3, -0.5, 0.40), (-3.35, 0.6, 0.38), (2.2, 1.3, 0.44), (-0.5, 1.28, 0.42))):
        tuft(p, (x, 0, z), r, 9, (LEAF, LEAF_DARK)[k % 2], k + 11)
    for k in range(9):
        t = k / 8
        leaf(p, (2.86 - 0.10 * math.sin(k), 0.45 + 1.75 * t, -hz - 0.012), (2.86 + rng.uniform(-0.28, 0.20), 0.62 + 1.75 * t, -hz - 0.05), 0.20, (LEAF, LEAF_DARK)[k % 2], 0.1)
    p.build(38)


def pitch_board():
    """Whiteboard mit Hockeyschläger-Kurve, vom Regen verwaschen."""
    p = model("pitch_board")
    for s in (-1, 1):
        pole(p, (s * 0.66, 0.0, -0.10), (s * 0.60, 1.86, 0.16), 0.022, GALV, 7)
        pole(p, (s * 0.60, 1.60, 0.12), (s * 0.66, 0.0, 0.62), 0.018, GALV, 6)
    with p.placed(at((0, 1.20, 0.065), 0, 8)) as q:
        q.box((0, 0, 0), (1.56, 1.02, 0.04), GALV, 0.014)
        q.box((0, 0, -0.012), (1.46, 0.92, 0.03), WHITE, 0.006)
        q.box((0.1, -0.53, -0.05), (0.62, 0.025, 0.08), GALV, 0.008)
        for k, m in enumerate(("land_red", "land_blue", BLACK)):
            q.cyl((-0.05 + k * 0.13, -0.505, -0.05), 0.011, 0.11, m, "x", seg=7, r=0.0)
        with q.on("-z", (0, 0, -0.0275)) as f:
            f.quads([(-0.10, -0.32, 1.0, 0.014), (-0.60, -0.01, 0.014, 0.62)], BLACK, 0.0006)
            line = [(-0.56, -0.24), (-0.30, -0.25), (-0.12, -0.22), (0.02, -0.12), (0.12, 0.08), (0.20, 0.30)]
            for a, b in zip(line, line[1:]):
                d = Vector((b[0] - a[0], b[1] - a[1]))
                n = Vector((-d.y, d.x)).normalized() * 0.013
                f.ink([(a[0] + n.x, a[1] + n.y), (a[0] - n.x, a[1] - n.y), (b[0] - n.x, b[1] - n.y), (b[0] + n.x, b[1] + n.y)], "land_red", 2)
            f.ink([(0.13, 0.27), (0.26, 0.25), (0.23, 0.38)], "land_red", 2)
            f.quads([(0.52, -0.05 - k * 0.09, 0.24 - 0.05 * (k % 2), 0.020) for k in range(3)], "land_blue", 0.0012)
    tuft(p, (-0.62, 0, 0.0), 0.26, 7, LEAF, 4)
    p.build(40)


# --- Teststrecke für Lieferroboter -------------------------------------------------------------

def delivery_robot():
    """Sechsrädriger Lieferroboter mit Fähnchen, Front nach -Z. Farbe tint."""
    p = model("delivery_robot")
    ring = lib.rounded(tech.rect(0, 0, 0.50, 0.74), 0.14, 5)
    levels = ((0.20, 0.90), (0.25, 0.98), (0.44, 1.0), (0.50, 0.985))
    p.loft([[Vector((x * k, y, z * k)) for x, z in ring] for y, k in levels], WHITE)
    p.loft([[Vector((x * k, y, z * k)) for x, z in ring] for y, k in ((0.505, 1.02), (0.55, 1.01), (0.60, 0.92), (0.615, 0.80))], "tint")
    p.loft([[Vector((x * k, y, z * k)) for x, z in ring] for y, k in ((0.29, 1.012), (0.325, 1.013))], "tint")
    with p.on("-z", (0, 0.40, -0.37)) as q:                                     # Gesicht
        q.box((0, 0, 0), (0.32, 0.15, 0.03), BLACK, 0.03, seg=3)
        for s in (-1, 1):
            q.plate(tech.rect(s * 0.075, 0.005, 0.038, 0.066), "land_led", 0.015, 0.018, 0.018, 3)
    for s in (-1, 1):
        for z in (-0.26, 0.0, 0.26):
            p.cyl((s * 0.255, 0.115, z), 0.115, 0.085, RUBBER, "x", seg=14, r=0.022)
            p.cyl((s * 0.30, 0.115, z), 0.055, 0.012, GALV, "x", seg=10, r=0.0)
        p.box((s * 0.17, 0.20, 0), (0.06, 0.06, 0.60), GALV_DARK, 0.014)
    pole(p, (0.19, 0.60, 0.30), (0.19, 1.22, 0.33), 0.007, GALV_DARK, 5)
    p.merge(lib.prism([(0.0, 0.0), (0.0, 0.17), (0.24, 0.085)], (0, 0, 1), (0, 1, 0), (1, 0, 0), -0.004, 0.004, (0.19, 1.04, 0.33)), "land_orange")
    p.build(40)


def test_cone():
    """Leitkegel, vom Übungsbetrieb gezeichnet."""
    p = model("test_cone")
    p.box((0, 0.02, 0), (0.34, 0.04, 0.34), BLACK, 0.012, rot=(0, 0.1, 0))
    p.turned([(0.03, 0.0), (0.03, 0.135), (0.20, 0.098)], "land_orange", axis="y", seg=16)
    p.turned([(0.20, 0.0), (0.20, 0.098), (0.32, 0.072), (0.32, 0.0)], WHITE, axis="y", seg=16)
    p.turned([(0.32, 0.072), (0.50, 0.032), (0.51, 0.0)], "land_orange", axis="y", seg=16)
    p.build(40)


def test_ramp():
    """Rampe mit Bordsteinkante: der Endgegner jedes Lieferroboters."""
    p = model("test_ramp")
    p.merge(lib.prism([(-0.95, 0.0), (0.40, 0.0), (0.40, 0.26), (0.0, 0.26)], (0, 0, 1), (0, 1, 0), (1, 0, 0), -0.62, 0.62), STONE)
    p.box((0, 0.13, 0.42), (1.30, 0.30, 0.14), STONE_DARK, 0.02)
    with p.placed(Matrix.Translation((0, 0.128, -0.48)) @ Matrix.Rotation(-math.atan2(0.26, 0.95), 4, "X")) as q:
        for k in range(3):
            q.box((0, 0.006, -0.30 + k * 0.28), (1.10, 0.008, 0.09), "land_yellow", 0.0)
    p.build(40)


def test_desk():
    """Zuschauerbank des Testteams: Klapptisch mit Laptop, Kaffee und Funkantenne."""
    p = model("test_desk")
    p.box((0, 0.72, 0), (1.40, 0.04, 0.64), WHITE, 0.012)
    for s in (-1, 1):
        pole(p, (s * 0.60, 0.70, -0.24), (s * 0.60, 0, 0.26), 0.016, GALV_DARK, 6)
        pole(p, (s * 0.60, 0.70, 0.24), (s * 0.60, 0, -0.26), 0.016, GALV_DARK, 6)
    with p.placed(at((-0.20, 0.742, 0.02), 6)) as q:
        q.box((0, 0.010, 0.0), (0.42, 0.018, 0.29), GALV, 0.006)
        q.quads_xz([(-0.165 + i * 0.033, 0.035 - k * 0.035, 0.026, 0.027) for i in range(11) for k in range(4)], BLACK, 0.0196)
        with q.placed(at((0, 0.018, -0.145), 0, 18)) as f:
            f.box((0, 0.135, 0), (0.42, 0.27, 0.014), GALV, 0.006)
            f.box((0, 0.140, 0.0076), (0.385, 0.235, 0.002), "land_screen", 0.0)
            f.quads([(-0.10, 0.22 - k * 0.026, 0.12 - 0.03 * (k % 3), 0.009) for k in range(6)], "land_led", 0.0092)
    p.cyl((0.24, 0.80, 0.12), 0.036, 0.11, WHITE, "y", r2=0.044, seg=12, r=0.006)
    p.cyl((0.36, 0.785, 0.02), 0.036, 0.085, "land_red", "y", seg=12, r=0.006)
    p.box((0.52, 0.80, -0.10), (0.16, 0.12, 0.22), BLACK, 0.018)
    pole(p, (0.52, 0.84, -0.18), (0.55, 1.42, -0.20), 0.007, BLACK, 5)
    p.cyl((0.555, 1.44, -0.20), 0.013, 0.04, "land_red", "y", seg=7, r=0.003)
    for x in (-0.36, 0.44):                                                    # zwei leere Hocker: Mittagspause
        p.cyl((x, 0.43, 0.62), 0.165, 0.05, "land_blue" if x < 0 else "land_green", "y", seg=16, r=0.016)
        for k in range(3):
            a = math.tau * k / 3
            pole(p, (x, 0.42, 0.62), (x + math.cos(a) * 0.19, 0, 0.62 + math.sin(a) * 0.19), 0.013, GALV_DARK, 5)
    p.build(40)


# --- Kabelgraben, der zu früh aufhört ----------------------------------------------------------

def trench():
    """3 m Graben entlang x: Aushub an beiden Seiten, unten das Leerrohr."""
    p = model("trench")
    rng = random.Random(12)
    deck(p, [(-1.52, -0.42), (1.52, -0.42), (1.52, 0.42), (-1.52, 0.42)], -0.15, 0.030, BLACK)
    berm(p, [((-1.52 + 0.38 * i, 0, -0.56 - 0.05 * math.sin(math.pi * i / 4)), 0.32, 0.22) for i in range(9)], 3)
    berm(p, [((1.52 - 0.38 * i, 0, 0.62 + 0.05 * math.sin(math.pi * i / 4)), 0.42, 0.40) for i in range(9)], 4)
    p.tube([(-1.5, 0.085, -0.06), (-0.5, 0.090, 0.02), (0.5, 0.085, -0.03), (1.5, 0.085, -0.06)], 0.055, "land_orange", seg=8)
    p.tube([(-1.5, 0.070, 0.13), (-0.4, 0.070, 0.10), (0.6, 0.070, 0.14), (1.5, 0.070, 0.13)], 0.036, BLACK, seg=7)
    for k in range(9):
        s = 1 if k % 3 else -1
        rock(p, (rng.uniform(-1.4, 1.4), 0.03, s * rng.uniform(0.92, 1.12)), (0.07, 0.06, 0.08), (SOIL, STONE)[k % 4 == 0], k, 1, 0.2)
    p.build(50)


def head_wall(p, turned=False):
    """Rundes Ende des Aushubs, x ab 0 nach +X. turned: hoher Wall vorn, für das um 180° gedrehte andere Ende."""
    deck(p, [(0, -0.42)] + [(0.62 * math.sin(a), -0.42 * math.cos(a)) for a in [math.pi * k / 8 for k in range(1, 8)]] + [(0, 0.42)], -0.15, 0.030, BLACK)
    turn = [math.pi * k / 9 for k in range(10)]
    low, high = (0.32, 0.22), (0.42, 0.40)
    a_side, b_side = ((-0.62, *high), (0.56, *low)) if turned else ((-0.56, *low), (0.62, *high))
    mid = (a_side[0] + b_side[0]) / 2

    def size(t):
        return a_side[1] + (b_side[1] - a_side[1]) * t, a_side[2] + (b_side[2] - a_side[2]) * t + 0.04 * math.sin(math.pi * t)
    berm(p, [((-0.04, 0, a_side[0]), *size(0))] + [((0.18 + 0.72 * math.sin(a), 0, mid - 0.60 * math.cos(a)), *size(k / 9)) for k, a in enumerate(turn)]
         + [((-0.04, 0, b_side[0]), *size(1))], 6)
    for k, (x, z, r) in enumerate(((1.15, 0.55, 0.16), (0.50, 0.95, 0.20), (1.30, 0.05, 0.09), (0.70, -0.95, 0.08), (0.1, 1.15, 0.12))):
        rock(p, (x, 0.05, z), (r, r * 0.8, r * 1.1), SOIL, k + 3, 1, 0.2)


def trench_start():
    """Anfang des Grabens (nach +X geschlossen): Leerrohr und Kabel kommen über den Wall aus der Trommel."""
    p = model("trench_start")
    head_wall(p, True)
    p.tube(curve([(-0.02, 0.085, 0.06), (0.35, 0.12, 0.06), (0.75, 0.42, 0.08), (1.02, 0.46, 0.10), (1.45, 0.20, 0.12), (1.75, 0.06, 0.14)], 4), 0.055, "land_orange", seg=8)
    p.tube(curve([(-0.02, 0.070, -0.13), (0.35, 0.10, -0.13), (0.75, 0.38, -0.12), (1.02, 0.42, -0.14), (1.45, 0.10, -0.20), (1.95, 0.05, -0.26)], 4), 0.036, BLACK, seg=7)
    p.build(50)


def trench_end():
    """Ende des Grabens (x ab 0 nach +X): Aushub schließt sich, das Rohr ragt ratlos in die Luft."""
    p = model("trench_end")
    head_wall(p)
    p.tube(curve([(-0.02, 0.085, -0.06), (0.30, 0.10, -0.05), (0.56, 0.32, -0.04), (0.66, 0.78, -0.04), (0.78, 1.05, -0.06)], 5), 0.055, "land_orange", seg=8)
    p.tube(curve([(-0.02, 0.070, 0.13), (0.26, 0.10, 0.13), (0.42, 0.40, 0.14), (0.38, 0.86, 0.16), (0.56, 1.02, 0.10), (0.70, 0.86, 0.02), (0.60, 0.66, 0.06)], 5), 0.036, BLACK, seg=7)
    for k, m in enumerate(("land_yellow", "land_blue", "land_green", "land_red")):  # lose Fasern
        a = k * 1.4
        p.tube(curve([(0.78, 1.05, -0.06), (0.88 + 0.05 * math.cos(a), 1.15, -0.06 + 0.05 * math.sin(a)), (0.96 + 0.13 * math.cos(a), 1.12 + 0.05 * math.sin(a * 2), -0.08 + 0.13 * math.sin(a))], 4), 0.010, m, seg=5)
    spade(p, (0.62, 0.34, 0.66), -40, -10)
    p.build(50)


def fiber_box():
    """Verteilerkasten, der auf den Graben wartet: Tür offen, innen nur ein Spinnennetz."""
    p = model("fiber_box")
    p.box((0, 0.05, 0), (1.14, 0.16, 0.54), STONE, 0.025)
    p.box((0, 0.70, 0.02), (1.02, 1.16, 0.40), GALV, 0.03)
    p.box((0, 1.32, 0.0), (1.12, 0.07, 0.52), GALV_DARK, 0.025)
    with p.on("-z", (0, 0.70, -0.181)) as q:
        q.plate(tech.rect(0.25, 0, 0.47, 1.06), BLACK, 0.0, 0.003, 0.02)
        q.plate(tech.rect(-0.25, 0, 0.47, 1.06), GALV_DARK, 0.0, 0.016, 0.02)
        q.box((-0.05, 0.0, 0.024), (0.025, 0.16, 0.02), BLACK, 0.006)
        c, web = (0.40, 0.44), 0.0040                                        # Netz in der oberen Ecke
        arms = [(0.06, 0.50), (0.14, 0.24), (0.26, 0.06), (0.44, -0.02)]
        for a in arms:
            pole(q, (*c, web), (*a, web), 0.0025, WHITE, 3)
        for t in (0.35, 0.65, 0.92):
            for a, b in zip(arms, arms[1:]):
                pole(q, (c[0] + (a[0] - c[0]) * t, c[1] + (a[1] - c[1]) * t, web), (c[0] + (b[0] - c[0]) * t, c[1] + (b[1] - c[1]) * t, web), 0.0025, WHITE, 3)
        with q.placed(Matrix.Translation((0.49, 0, 0.004)) @ Matrix.Rotation(1.15, 4, "Y")) as f:
            f.box((0.235, 0, 0.0), (0.47, 1.06, 0.022), GALV, 0.010)
            f.plate(tech.rect(0.235, 0.18, 0.34, 0.24), WHITE, -0.0125, -0.011, 0.01)
    tuft(p, (-0.62, 0, -0.18), 0.28, 8, LEAF, 3)
    tuft(p, (0.50, 0, -0.36), 0.20, 7, LEAF_DARK, 5)
    p.build(40)


# --- First Commit ------------------------------------------------------------------------------

def first_commit():
    """Findling, 2 m, mit geglätteter Schriftfläche (1,5 × 0,8 m um 0,85 m Höhe) und Kranz aus Netzwerkkabel."""
    p = model("first_commit")
    rock(p, (0, 0.55, 0), (1.42, 1.32, 0.92), STONE, 3, 3, 0.12, 0.42)
    rock(p, (-1.42, 0.12, -0.35), (0.38, 0.30, 0.34), STONE_DARK, 5, 2, 0.16)
    rock(p, (1.45, 0.08, 0.10), (0.30, 0.22, 0.30), STONE, 8, 2, 0.16)
    for k, (x, y, z, r) in enumerate(((-0.62, 1.63, 0.18, 0.34), (-0.18, 1.80, 0.20, 0.26), (0.92, 1.13, 0.30, 0.22), (-1.22, 0.60, 0.10, 0.20))):
        puff(p, (x, y, z), r, MOSS, 2, 0.36, 0.14, k)
    for k in range(3):                                                         # Kranz aus blauem Netzwerkkabel
        p.torus((0.98, 0.24, -0.72 - 0.012 * k), 0.215 - 0.035 * k, 0.024, "land_blue", "z", 22, 6)
    p.box((0.98, 0.44, -0.75), (0.14, 0.10, 0.03), "land_red", 0.012, rot=(0, 0, 0.3))
    p.box((0.93, 0.36, -0.755), (0.05, 0.18, 0.012), "land_red", 0.0, rot=(0, 0, 0.25))
    p.box((1.03, 0.36, -0.755), (0.05, 0.18, 0.012), "land_red", 0.0, rot=(0, 0, -0.25))
    for k, (x, z, r) in enumerate(((-0.95, -0.72, 0.34), (0.30, -0.92, 0.24), (1.25, -0.40, 0.36), (-1.70, 0.20, 0.32), (0.7, 0.9, 0.36))):
        tuft(p, (x, 0, z), r, 8, (LEAF, LEAF_DARK)[k % 2], k + 21)
    p.build(60)


TALES = [grave_round, grave_app, grave_laptop, grave_obelisk, grave_open, grave_light, cemetery_arch, cemetery_fence, crypto_shed, crypto_fan,
         drone_crashed, drone_rotor, radio_mast, palisade, watch_post, founder_bus, pitch_board, delivery_robot, test_cone, test_ramp, test_desk,
         trench, trench_start, trench_end, fiber_box, first_commit]
