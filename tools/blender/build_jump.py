"""Park & Fly Open: Anzeigetafel, Leuchtpfeile, Lichtschranke, Weitenschilder, Fähnchen und Windsack → jump.glb.

    blender -b --factory-startup -P tools/blender/build_jump.py -- --preview <ordner>

Die Rampe selbst steht als „ParkFly“ in build_town.py, aufgestellt wird alles von world/fun/jump_course.gd.
Schriften schreibt das Spiel: JumpBoard und JumpMark tragen im Extra „texts“ die Plätze (id -> x, y, z,
Drehung um Y, Neigung, Breite, Höhe); die Rückseite ist dieselbe, um 180° gedreht.
"""

import importlib
import math
import os
import sys

from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from tech_parts import Model, rect

# --- Anzeigetafel: Fallblatt-Tafel wie am Flughafen, von beiden Seiten lesbar ---------------------

W, LOW, HIGH = 7.0, 3.35, 6.42        # Tafel: Breite, Unterkante, Oberkante des Felds
DEEP = 0.36
ROWS, ROW_CELL = (4.82, 4.29, 3.76), (0.325, 0.46)       # 20 Zeichen je Zeile
BIG, BIG_CELL = 5.74, (0.8, 1.14)                        # 8 Zeichen: die Weite
HEAD = 6.87                                              # Kopfleiste mit dem Namen


def cells(q, y, cell, n):
    """Eine Reihe Klappen: je Zeichen eine Kachel mit Fuge in der Mitte."""
    w, h = cell
    for k in range(n):
        x = (k - (n - 1) / 2) * w
        q.plate(rect(x, y, w - 0.035, h), "ink", 0.0, 0.022, 0.03, 2)
        q.quads([(x, y, w - 0.04, 0.012)], "sig_dark", 0.0232)


def van(q, x, y, s):
    """Der Van im Flug, als ausgesägtes Schild: Nase in Flugrichtung."""
    body = [(-1.2, 0.0), (1.12, 0.0), (1.26, 0.16), (1.24, 0.42), (0.82, 0.58), (0.5, 1.0), (0.32, 1.08), (-1.1, 1.08), (-1.24, 0.94)]
    tilt = math.radians(14)

    def at(p):
        return (x + s * (p[0] * math.cos(tilt) - p[1] * math.sin(tilt)), y + s * (p[0] * math.sin(tilt) + p[1] * math.cos(tilt)))

    q.plate([at(p) for p in body], "sig_white", -0.05, 0.05, 0.04, 3)
    glass = [(0.42, 0.56), (0.74, 0.56), (0.44, 0.94), (0.42, 0.94)]
    for z in (0.052, -0.054):
        q.plate([at(p) for p in glass], "sig_dark", z - 0.002, z + 0.004)
        q.plate([at(p) for p in rect(-0.42, 0.44, 1.3, 0.16)], "damper", z - 0.002, z + 0.004)
    for wx in (-0.72, 0.74):
        c = at((wx, -0.02))
        q.plate(tech.circle(c[0], c[1], 0.25 * s, 20), "ink", -0.075, 0.075)
        q.plate(tech.circle(c[0], c[1], 0.11 * s, 14), "sig_white", -0.082, 0.082)
    for k in range(3):                                                                   # Fahrtwind
        a, b = at((-1.5 - k * 0.12, 0.2 + k * 0.32)), at((-2.25 + k * 0.1, 0.2 + k * 0.32))
        q.rod((a[0], a[1], 0), (b[0], b[1], 0), 0.035 * s, "sig_white", 8, 0.0)


def board():
    p = Model("JumpBoard")
    mid, tall = (LOW + HIGH) / 2, HIGH - LOW
    for s in (-1, 1):
        x = s * 2.55
        p.box((x, 0.11, 0), (0.86, 0.3, 0.86), "concrete", 0.05)
        p.cyl((x, 3.5, 0), 0.13, 6.8, "steel", seg=14)
        p.cyl((x, 0.3, 0), 0.21, 0.1, "steel", seg=14)
        for t in (-1, 1):
            p.cyl((x + t * 0.29, 0.29, 0.29), 0.035, 0.06, "steel", seg=8)
            p.cyl((x + t * 0.29, 0.29, -0.29), 0.035, 0.06, "steel", seg=8)
        p.rod((x, 2.45, 0), (x - s * 0.85, LOW + 0.02, 0), 0.06, "steel", 10)
    p.rod((-2.55, 2.45, 0), (2.55, 2.45, 0), 0.055, "steel", 10)
    p.box((0, mid, 0), (W, tall, DEEP), "sig_dark", 0.06)
    # Rahmen in Rampengelb
    for s in (-1, 1):
        p.box((s * (W / 2 + 0.04), (LOW + 7.3) / 2, 0), (0.2, 7.3 - LOW + 0.16, DEEP + 0.16), "damper", 0.05)
    p.box((0, LOW - 0.02, 0), (W, 0.18, DEEP + 0.16), "damper", 0.05)
    p.box((0, HEAD, 0), (W, 0.88, DEEP + 0.1), "harborcoral", 0.05)
    p.box((0, 7.36, 0), (W + 0.28, 0.16, DEEP + 0.3), "damper", 0.05)
    p.box((0, HIGH + 0.0, 0), (W, 0.08, DEEP + 0.14), "damper", 0.02)
    for side in ("+z", "-z"):
        z = DEEP / 2 if side == "+z" else -DEEP / 2
        with p.on(side, (0, 0, z)) as q:
            cells(q, BIG, BIG_CELL, 8)
            for y in ROWS:
                cells(q, y, ROW_CELL, 20)
        # Strahler auf Auslegern über der Kopfleiste
        out = 1 if side == "+z" else -1
        for x in (-2.3, 0.0, 2.3):
            a, b = Vector((x, 7.42, out * 0.2)), Vector((x, 7.62, out * 0.78))
            p.rod(a, b, 0.03, "steel", 8)
            p.cyl(b + Vector((0, -0.05, 0.03 * out)), 0.13, 0.2, "ink", "y", r2=0.08, seg=14, rot=(out * -0.5, 0, 0))
            p.cyl(b + Vector((0, -0.15, -0.015 * out)), 0.105, 0.03, "light", "y", seg=14, r=0.0, rot=(out * -0.5, 0, 0))
    # Oben hebt der Van ab, von der eigenen kleinen Rampe
    p.merge(lib.prism([(-1.9, 7.42), (0.4, 7.42), (0.4, 8.02), (0.2, 8.02)], lib.X, lib.Y, lib.Z, -0.06, 0.06), "damper")
    with p.on("+z", (0, 0, 0)) as q:
        van(q, 1.35, 8.3, 0.62)
    p.rod((1.2, 7.4, 0), (1.3, 8.35, 0), 0.035, "steel", 8)
    ob = p.build(50)
    face = DEEP / 2 + 0.027
    ob["texts"] = {"head": [0, HEAD, DEEP / 2 + 0.056, 0, 0, W - 0.5, 0.62], "big": [0, BIG, face, 0, 0, BIG_CELL[0] * 8, BIG_CELL[1]],
                   "last": [0, ROWS[0], face, 0, 0, ROW_CELL[0] * 20, ROW_CELL[1]], "today": [0, ROWS[1], face, 0, 0, ROW_CELL[0] * 20, ROW_CELL[1]],
                   "record": [0, ROWS[2], face, 0, 0, ROW_CELL[0] * 20, ROW_CELL[1]]}


# --- Rampe: Pfeile und Lichtschranke --------------------------------------------------------------

def chevron(w, arm, thick):
    """Winkel, der nach -Z zeigt (Umriss in x und z)."""
    return [(0, -arm), (w, arm), (w, arm + thick), (0, thick - arm), (-w, arm + thick), (-w, arm)]


def arrow():
    """Liegt flach auf der Rampe, y = 0 ist die Fahrbahn."""
    p = Model("JumpArrow")
    p.merge(lib.prism(lib.rounded(chevron(1.42, 0.5, 0.62), 0.07, 3), lib.X, lib.Z, lib.Y, -0.03, 0.022), "sig_dark")
    p.build(50)
    p = Model("ArrowLamp", parent="JumpArrow")
    # Fünf Leuchtfelder je Seite statt einer Fläche: Das sieht nach Startbahn aus
    for s in (-1, 1):
        for k in range(4):
            a, b = 0.03 + k * 0.33, 0.03 + k * 0.33 + 0.29
            slope = 1.0 / 1.42
            poly = [(s * x, z) for x, z in ((a, -0.41 + a * slope), (b, -0.41 + b * slope), (b, -0.41 + b * slope + 0.42), (a, -0.41 + a * slope + 0.42))]
            p.merge(lib.prism(poly, lib.X, lib.Z, lib.Y, 0.015, 0.034), "damper")
    p.build(50)


def gate():
    """Pfosten der Lichtschranke am Rampenfuß, gestreift wie eine Baustelle."""
    p = Model("JumpGate")
    p.cyl((0, 0.05, 0), 0.24, 0.12, "concrete", seg=16)
    for k in range(5):
        p.cyl((0, 0.2 + k * 0.2, 0), 0.085, 0.2, "damper" if k % 2 == 0 else "ink", seg=14, r=0.004)
    p.box((0, 1.24, 0), (0.24, 0.3, 0.24), "ink", 0.04)
    p.cyl((0, 1.42, 0), 0.075, 0.06, "steel", seg=14)
    p.build(50)
    p = Model("GateLamp", parent="JumpGate")
    p.turned([(1.44, 0.0), (1.44, 0.085), (1.52, 0.09), (1.6, 0.06), (1.63, 0.0)], "light", (0, 0, 0), "y", 16)
    p.build(50)


# --- Landebahn ------------------------------------------------------------------------------------

def mark():
    """Weitenschild, von beiden Seiten lesbar."""
    p = Model("JumpMark")
    p.cyl((0, 0.46, 0), 0.04, 1.04, "steel", seg=10)          # endet hinter dem Schildrahmen, nicht in der Fläche
    p.box((0, 1.25, 0), (0.98, 0.56, 0.06), "damper", 0.03)
    for z in (-0.031, 0.031):
        p.box((0, 1.25, z), (0.88, 0.46, 0.012), "sig_white", 0.004, seg=1)
    ob = p.build(50)
    ob["texts"] = {"meters": [0, 1.25, 0.0385, 0, 0, 0.78, 0.36]}


def flag():
    """Rekordfähnchen: steckt neben der Bahn, wo der beste Sprung aufgekommen ist."""
    p = Model("JumpFlag")
    p.cyl((0, 1.1, 0), 0.028, 2.3, "sig_white", seg=10)
    p.turned([(2.25, 0.0), (2.26, 0.05), (2.31, 0.065), (2.36, 0.05), (2.38, 0.0)], "sign", (0, 0, 0), "y", 14)
    p.build(50)
    p = Model("FlagCloth", parent="JumpFlag")
    n = 9
    for k in range(n):                                                                   # Wimpel in Wellen
        a, b = k / n, (k + 1) / n
        def z(t):
            return 0.09 * math.sin(t * 5.2) * t ** 0.5
        def h(t):
            return 0.36 * (1.0 - t) + 0.015
        poly = [(0.03 + a * 1.05, z(a) - 0.008), (0.03 + b * 1.05, z(b) - 0.008), (0.03 + b * 1.05, z(b) + 0.008), (0.03 + a * 1.05, z(a) + 0.008)]
        bm = lib.prism(poly, lib.X, lib.Z, lib.Y, 1.82 - h(a), 1.82 + h(a))
        for v in bm.verts:
            t = (v.co.x - 0.03) / 1.05
            v.co.y = 1.82 + (h(t) if v.co.y > 1.82 else -h(t))
        p.merge(bm, "harborcoral")
    p.build(60)


def sock():
    """Windsack mit fünf Ringen; „SockCloth“ dreht das Spiel in den Wind."""
    p = Model("JumpSock")
    p.box((0, 0.06, 0), (0.6, 0.2, 0.6), "concrete", 0.04)
    p.cyl((0, 2.3, 0), 0.06, 4.6, "sig_white", seg=12, r2=0.045)
    p.cyl((0, 4.62, 0), 0.075, 0.06, "steel", seg=12)
    p.build(50)
    p = Model("SockCloth", parent="JumpSock", origin=(0, 4.4, 0))
    p.torus((0.1, 4.4, 0), 0.27, 0.018, "steel", "x", 20, 6)
    p.rod((0.0, 4.4, 0), (0.1, 4.66, 0), 0.014, "steel", 6, 0.0)
    p.rod((0.0, 4.4, 0), (0.1, 4.14, 0), 0.014, "steel", 6, 0.0)
    for k in range(5):
        a, b = k / 5, (k + 1) / 5
        ra, rb = 0.27 - 0.12 * a, 0.27 - 0.12 * b
        ya, yb = 4.4 - 0.34 * a * a, 4.4 - 0.34 * b * b
        rings = []
        for t, r in ((0.0, ra), (1.0, rb), (1.0, rb - 0.012), (0.0, ra - 0.012)):
            x, y = 0.1 + (a + (b - a) * t) * 1.7, ya + (yb - ya) * t
            rings.append([(x, y + r * math.cos(q * math.tau / 18), r * math.sin(q * math.tau / 18)) for q in range(18)])
        p.loft(rings + [rings[0]], "car_orange" if k % 2 == 0 else "sig_white")
    p.build(60)


stage = lib.Stage("SWF_Jump", "jump.glb", "Jump")
board()
arrow()
gate()
mark()
flag()
sock()
tech.shelve(0.6)
result = stage.finish()
print("JUMP", {k: v for k, v in result.items() if k != "parts"})
if "--preview" in sys.argv:
    folder = sys.argv[sys.argv.index("--preview") + 1]
    lib.tint_material()                       # erwartet closeups, hier nutzt es kein Modell
    lib.closeups(stage, folder, {"tafel": ["JumpBoard"]}, (0.25, 0.05, 1.0))
    lib.closeups(stage, folder, {"pfeil": ["JumpArrow", "ArrowLamp"]}, (0.0, 0.9, 0.6))
    lib.closeups(stage, folder, {"schranke": ["JumpGate", "GateLamp"], "schild": ["JumpMark"], "fahne": ["JumpFlag", "FlagCloth"],
                                 "windsack": ["JumpSock", "SockCloth"]}, (-0.4, 0.25, 0.9))
