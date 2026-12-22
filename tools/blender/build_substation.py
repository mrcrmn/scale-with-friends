"""Umspannwerk: Sicherheitszaun mit Tor, Warntafel, Leitungen und die Pausenecke des Wartungstrupps.
Ergebnis: assets/models/substation.glb.

Ursprung auf dem Boden, außen ist -Z. SubstationDecor (world/decor/substation_decor.gd) stellt auf.

    blender -b --factory-startup -P tools/blender/build_substation.py -- --preview <ordner>
"""

import importlib
import math
import os
import random
import sys

from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import yard_parts as yard

importlib.reload(yard)
from tech_parts import Model

W = 3.0                          # Zaunfeld = Raster der Kulisse
H = 2.1
ARM = (0.30, 0.30)               # Ausleger: nach außen und nach oben
# Maße der Kulisse (world/scenery.gd, _substation) von der Mitte einer Spalte aus: Portal hinten, zwei Transformatoren
PORTAL = -14.5
ROWS = (-4.0, 8.0)
GANTRY = 2.0


def at(x, y, z, turn=0.0, lean=0.0, roll=0.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Y") @ Matrix.Rotation(lean, 4, "X") @ Matrix.Rotation(roll, 4, "Z")


def post(p, x):
    p.box((x, 0.06, 0), (0.30, 0.12, 0.30), "concrete", 0.02, seg=1)
    p.box((x, H / 2 + 0.05, 0), (0.075, H + 0.10, 0.075), "ind_zinc", 0.008, seg=1)
    p.rod((x, H + 0.08, 0), (x, H + 0.08 + ARM[1], -ARM[0]), 0.024, "ind_zinc", seg=6, r=0.0)


def mesh(p, x0, x1, y0, y1):
    """Doppelstabmatte: senkrechte Stäbe, dazu waagerechte Paare."""
    n = round((x1 - x0) / 0.12)
    up = [((x0 + (x1 - x0) * k / n, y0, 0), (x0 + (x1 - x0) * k / n, y1, 0)) for k in range(n + 1)]
    yard.wires(p, up, 0.0075, "ind_zinc", 4)
    rows = 6
    flat = []
    for j in range(rows + 1):
        y = y0 + 0.06 + (y1 - y0 - 0.12) * j / rows
        flat += [((x0, y, s * 0.014), (x1, y, s * 0.014)) for s in (-1, 1)]
    yard.wires(p, flat, 0.008, "ind_zinc", 4)


def barbs(p, x0, x1):
    lines = []
    for t in (0.35, 0.68, 1.0):
        y, z = H + 0.08 + ARM[1] * t, -ARM[0] * t
        lines.append(((x0, y, z), (x1, y, z)))
        n = int((x1 - x0) / 0.30)
        for k in range(n):
            x = x0 + 0.15 + k * 0.30
            lines += [((x - 0.022, y - 0.028, z), (x + 0.022, y + 0.028, z)), ((x, y - 0.024, z - 0.026), (x, y + 0.024, z + 0.026))]
    yard.wires(p, lines, 0.0055, "steel", 3)


def fence():
    p = Model("sub_fence")                                                     # Feld mit Pfosten links
    post(p, -W / 2)
    mesh(p, -W / 2 + 0.04, W / 2 - 0.04, 0.10, H)
    barbs(p, -W / 2, W / 2)
    p.build()
    p = Model("sub_post")                                                      # Abschluss am Tor
    post(p, 0)
    p.build()


def gate():
    """Torflügel 2,85 m, Ursprung an der Angel, der Flügel läuft nach +X."""
    p = Model("sub_gate")
    x0, x1, y0, y1 = 0.10, 2.88, 0.16, 2.05
    for a, b in (((x0, y0), (x1, y0)), ((x0, y1), (x1, y1)), ((x0, y0), (x0, y1)), ((x1, y0), (x1, y1)), ((x0, y0), (x1, y1))):
        p.rod((*a, 0), (*b, 0), 0.030, "ind_zinc", seg=8, r=0.0)
    n = 23
    yard.wires(p, [((x0 + (x1 - x0) * k / n, y0, 0), (x0 + (x1 - x0) * k / n, y1, 0)) for k in range(1, n)], 0.0075, "ind_zinc", 4)
    for y in (0.45, 1.75):
        p.cyl((0.05, y, 0), 0.040, 0.12, "steel", seg=10, r=0.0)
        p.box((0.05, y, 0), (0.12, 0.05, 0.05), "steel", 0.0)
    p.rod((x1 - 0.12, 0.02, 0.05), (x1 - 0.12, 0.80, 0.05), 0.014, "steel", seg=6, r=0.0)       # Bodenriegel
    p.box((x1 - 0.12, 0.45, 0.03), (0.08, 0.05, 0.06), "steel", 0.0)
    p.box((x1 - 0.02, 1.08, 0), (0.10, 0.16, 0.09), "ink", 0.01, seg=1)
    p.build()


def signs():
    p = Model("sub_warning")                                                   # Tafel 0,70 × 0,95 am Zaun, Ursprung in der Mitte
    with p.on("-z", (0, 0, -0.020)) as q:
        q.plate([(-0.35, -0.475), (0.35, -0.475), (0.35, 0.475), (-0.35, 0.475)], "ind_yellow", -0.010, 0.0, 0.05)
        q.ink([(-0.29, -0.02), (0.29, -0.02), (0.0, 0.42)], "ink", 1, 0.03)
        q.ink([(-0.235, 0.012), (0.235, 0.012), (0.0, 0.365)], "ind_yellow", 2, 0.02)
        tech.bolt(q, 0.0, 0.135, 0.22, "ink", 3)
        q.ink([(-0.31, -0.435), (0.31, -0.435), (0.31, -0.06), (-0.31, -0.06)], "white", 1, 0.03)
    for y in (0.40, -0.40):
        p.box((0, y, -0.004), (0.50, 0.035, 0.016), "steel", 0.0)
    ob = p.build()
    ob["text"] = [0.0, -0.2475, -0.0225]

    p = Model("sub_board")                                                     # Tafel des Netzbetreibers 1,9 × 0,95 auf zwei Pfosten
    for s in (-1, 1):
        p.rod((s * 0.72, 0.0, 0.05), (s * 0.72, 1.95, 0.05), 0.030, "ind_zinc", seg=8, r=0.0)
    p.box((0, 1.45, 0), (1.90, 0.95, 0.035), "ind_zinc", 0.012, seg=1)
    with p.on("-z", (0, 1.45, -0.0178)) as q:
        q.ink([(-0.91, -0.435), (0.91, -0.435), (0.91, 0.435), (-0.91, 0.435)], "white", 1, 0.04)
        q.ink([(-0.91, 0.10), (0.91, 0.10), (0.91, 0.435), (-0.91, 0.435)], "ind_blue", 2, 0.04)
    ob = p.build()
    ob["text"] = [0.0, 1.45, -0.0215]


def insulators(p, top, bottom, x, z, r=0.10, n=5):
    prof = []
    step = (top - bottom) / n
    for k in range(n):
        y = bottom + k * step
        prof += [(y, 0.035), (y + step * 0.25, r), (y + step * 0.50, r * 0.92), (y + step * 0.70, 0.035)]
    prof = [(bottom - 0.03, 0.0), (bottom - 0.03, 0.035)] + prof + [(top, 0.035), (top, 0.0)]
    p.turned(prof, "white", (x, 0, z), "y", 12)


def sag(a, b, drop, n=9):
    out = []
    for k in range(n + 1):
        t = k / n
        out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - drop * 4 * t * (1 - t), a[2] + (b[2] - a[2]) * t))
    return out


def line(p, pts, r=0.022, mat="ink"):
    yard.wires(p, list(zip(pts, pts[1:])), r, mat, 5)


def lines():
    """Leitungen einer Spalte: vom Portal zum Gerüst zwischen den Transformatoren und auf deren Durchführungen."""
    p = Model("sub_lines")
    beam = 7.0
    for s in (-1, 1):                                                          # Gerüst: zwei Böcke und ein Träger
        for t in (-1, 1):
            p.rod((s * 2.7, 0.0, GANTRY + t * 0.85), (s * 2.7, beam, GANTRY + t * 0.10), 0.070, "ind_zinc", seg=6, r=0.0)
            p.box((s * 2.7, 0.10, GANTRY + t * 0.85), (0.50, 0.20, 0.50), "concrete", 0.03, seg=1)
        for y, w in ((1.8, 0.66), (4.0, 0.42)):
            p.rod((s * 2.7, y, GANTRY - w), (s * 2.7, y, GANTRY + w), 0.035, "ind_zinc", seg=5, r=0.0)
    for y in (beam, beam + 0.42):
        p.rod((-2.95, y, GANTRY), (2.95, y, GANTRY), 0.055, "ind_zinc", seg=6, r=0.0)
    zig = [(-2.7 + 5.4 * k / 10, beam + (0.42 if k % 2 else 0.0), GANTRY) for k in range(11)]
    line(p, zig, 0.028, "ind_zinc")
    phases = (-1.6, 0.0, 1.6)
    far = ((-2.52, 8.42), (1.62, 10.42), (2.52, 8.42))                         # Enden der Isolatoren am Portal
    for x, f in zip(phases, far):
        insulators(p, beam - 0.05, beam - 1.15, x, GANTRY)
        end = (x, beam - 1.20, GANTRY)
        p.cyl(end, 0.055, 0.10, "steel", seg=8, r=0.0)
        line(p, sag((f[0], f[1], PORTAL), end, 0.55, 14))
        for row in ROWS:
            line(p, sag(end, (x / 1.6 * 0.9, 4.20, row + 0.40), 0.05 if row > GANTRY else 0.22))
    p.build()

    p = Model("sub_nest")                                                      # Storchennest auf dem Träger, eine Platine ist eingeflochten
    rng = random.Random(4)
    sticks = []
    for k in range(46):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.30, 0.42)
        d = a + math.pi / 2 + rng.uniform(-0.5, 0.5)
        y = rng.uniform(0.02, 0.22)
        c = (math.cos(a) * r, y, math.sin(a) * r)
        sticks.append(((c[0] - math.cos(d) * 0.22, y - 0.03, c[2] - math.sin(d) * 0.22), (c[0] + math.cos(d) * 0.22, y + 0.03, c[2] + math.sin(d) * 0.22)))
    yard.wires(p, sticks, 0.014, "wood", 4)
    p.cyl((0, 0.07, 0), 0.36, 0.10, "wood", seg=12, r2=0.40, r=0.0)
    for x, z in ((0.08, 0.05), (-0.10, 0.08), (0.0, -0.11)):
        p.turned([(0.0, 0.0), (0.03, 0.05), (0.08, 0.068), (0.13, 0.045), (0.155, 0.0)], "white", (x, 0.12, z), "y", 10)
    with p.placed(at(0.34, 0.16, -0.16, 0.5, 0.0, 1.1)) as q:
        q.box((0, 0, 0), (0.34, 0.010, 0.12), "pcb", 0.0)
        q.box((0.04, 0.012, 0), (0.07, 0.016, 0.07), "ink", 0.0)
    p.build()


def lunch():
    """Pausenecke: Klapptisch mit Toaster und Wasserkocher, das orange Kabel führt zum Transformator (nach -X)."""
    p = Model("sub_lunch")
    p.box((0, 0.72, 0), (1.20, 0.035, 0.62), "white", 0.012, seg=1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rod((sx * 0.52, 0.0, sz * 0.25), (sx * 0.40, 0.71, sz * 0.25), 0.014, "steel", seg=6, r=0.0)
        p.rod((sx * 0.50, 0.12, -0.25), (sx * 0.50, 0.12, 0.25), 0.010, "steel", seg=5, r=0.0)
    p.box((-0.32, 0.835, 0.02), (0.28, 0.18, 0.17), "ind_red", 0.045)                      # Toaster
    for z in (-0.028, 0.055):
        p.box((-0.32, 0.927, z), (0.20, 0.006, 0.026), "ink", 0.0)
        p.box((-0.32, 0.945, z), (0.13, 0.090, 0.018), "ind_rope", 0.010, seg=1)
    p.box((-0.165, 0.86, 0.02), (0.020, 0.020, 0.045), "ink", 0.0)
    p.turned([(0.0, 0.0), (0.0, 0.085), (0.02, 0.088), (0.17, 0.066), (0.19, 0.045), (0.20, 0.0)], "steel", (0.10, 0.7375, 0.06), "y", 16)
    p.cyl((0.10, 0.945, 0.06), 0.014, 0.025, "ink", seg=8, r=0.0)
    p.tube([(0.165, 0.90, 0.06), (0.235, 0.895, 0.06), (0.235, 0.79, 0.06), (0.18, 0.775, 0.06)], 0.010, "ink", seg=6)
    for x, z, m in ((0.36, -0.10, "ind_yellow"), (0.46, 0.12, "ind_blue")):               # Becher
        p.turned([(0.0, 0.0), (0.0, 0.036), (0.095, 0.042), (0.095, 0.036), (0.075, 0.034), (0.075, 0.0)], m, (x, 0.7375, z), "y", 12)
        p.torus((x + 0.052, 0.785, z), 0.024, 0.006, m, "z", 12, 5)
    for x, turn in ((-0.28, 0.25), (0.42, -0.35)):                                        # Klappstühle vor dem Tisch
        with p.placed(at(x, 0, -0.82, turn)) as q:
            q.box((0, 0.44, 0), (0.42, 0.025, 0.40), "ind_blue", 0.010, seg=1)
            q.box((0, 0.76, -0.215), (0.42, 0.26, 0.020), "ind_blue", 0.010, seg=1)
            for s in (-1, 1):
                q.rod((s * 0.20, 0.0, 0.22), (s * 0.20, 0.90, -0.23), 0.012, "steel", seg=6, r=0.0)
                q.rod((s * 0.18, 0.0, -0.24), (s * 0.18, 0.44, 0.16), 0.012, "steel", seg=6, r=0.0)
    # Steckdosenleiste unter dem Tisch und das Kabel zum Schaltkasten des Transformators
    p.box((-0.32, 0.022, 0.05), (0.34, 0.040, 0.065), "white", 0.010, seg=1)
    for k in range(4):
        p.cyl((-0.44 + k * 0.08, 0.0425, 0.05), 0.022, 0.003, "ink", seg=10, r=0.0)
    p.tube(yard.curve([(-0.32, 0.78, 0.11), (-0.34, 0.70, 0.35), (-0.40, 0.30, 0.34), (-0.36, 0.07, 0.10)], 4), 0.007, "ink", seg=5)
    p.tube(yard.curve([(0.06, 0.755, 0.14), (0.04, 0.70, 0.36), (-0.10, 0.25, 0.32), (-0.24, 0.07, 0.08)], 4), 0.007, "ink", seg=5)
    cord = [(-0.49, 0.022, 0.05), (-0.75, 0.014, 0.02), (-1.02, 0.014, 0.34), (-0.86, 0.014, 0.60), (-1.12, 0.014, 0.66), (-1.50, 0.014, 0.28), (-1.86, 0.02, 0.14),
            (-2.02, 0.34, 0.10), (-2.05, 1.05, 0.10)]
    p.tube(yard.curve(cord, 5), 0.012, "ind_orange", seg=6)
    p.box((-2.05, 1.10, 0.10), (0.05, 0.10, 0.05), "ind_orange", 0.010, seg=1)
    p.box((-2.068, 1.36, 0.36), (0.006, 0.20, 0.30), "ind_yellow", 0.0)                         # Zettel über dem Stecker
    ob = p.build()
    ob["text"] = [-2.064, 1.36, 0.36]


if __name__ == "__main__":
    stage = lib.Stage("SWF_Substation", "substation.glb", "Substation")
    fence()
    gate()
    signs()
    lines()
    lunch()
    tech.shelve()
    folder = None
    if "--preview" in sys.argv:                                                # Nahaufnahmen statt einer Übersicht
        k = sys.argv.index("--preview")
        folder = sys.argv[k + 1]
        del sys.argv[k:k + 2]
    result = stage.finish()
    if folder:
        lib.tint_material()                                                    # closeups färbt es ein, hier trägt es kein Teil
        lib.closeups(stage, folder, {"zaun": ["sub_fence", "sub_post", "sub_gate"], "tafeln": ["sub_warning", "sub_board"], "leitung": ["sub_lines"],
                                     "nest": ["sub_nest"], "pause": ["sub_lunch"]}, (-0.45, 0.45, -0.8))
    print("SUBSTATION", {k: v for k, v in result.items() if k != "parts"})
