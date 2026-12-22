"""Belebte Mauern: was an den Stützmauern der Altstadt und an der Staumauer hängt, wächst und gemalt ist.

Ergebnis: assets/models/walls.glb, verteilt von world/decor/walls_plan.gd und gezeichnet von
world/decor/walls_decor.gd. Alle Stücke hängen an der Ebene z = 0 und ragen nach -Z. Ursprung ist je
nach Stück der Mauerfuß (y = 0 am Boden), die Oberkante der Abdeckung (Hängendes, Kästen) oder die
Mitte des Stücks (Lampe, Rohr). „tint“ nimmt im Spiel die Farbe aus dem Plan an.

    blender -b --factory-startup -P tools/blender/build_walls.py [-- --preview <ordner> [--only name,name]]
"""

import importlib
import math
import os
import random
import sys
from contextlib import contextmanager

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import tech_parts as tech
import homes_parts

for module in (lib, tech, homes_parts):
    importlib.reload(module)

from homes_parts import LEAF, LEAF_DARK, SOIL, bloom, board, leaf, pole, puff, ring, stone, text  # noqa: E402
from tech_parts import circle, rect                                            # noqa: E402

PANEL, JOINT = 0.003, 0.006    # Putzfelder und Fugen: Abstand zur Mauer
COAT, LAYER = 0.011, 0.005    # Farbe auf der Mauer: Abstand der ersten Lage und jeder weiteren
LIP, LIP_LOW = 0.18, -0.30    # Abdeckung der Mauer: so weit steht sie vor, so weit reicht sie herunter
FOOT = -0.65                  # so tief stehen Bodenstücke im Gelände, das vor der Mauer abfällt


@contextmanager
def front(name):
    """Modell von vorn bauen: x rechts, y oben, z von der Mauer zum Betrachter."""
    p = tech.Model(name)
    with p.on("-z", (0, 0, 0)) as q:
        yield q
    p.build()


def coat(q, poly, mat, layer=0, r=0.0, seg=3):
    """Aufgemalte Fläche."""
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((*p, COAT + LAYER * layer)) for p in lib.rounded(poly, r, seg)])
    bm.normal_update()
    if bm.faces[:][0].normal.z < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return q.merge(bm, mat)


def stroke(q, pts, w, mat, layer=0, taper=1.0):
    """Pinsel- oder Kreidestrich entlang einer Linie; taper: Breite am Ende."""
    z = COAT + LAYER * layer
    v = [Vector((*a, z)) for a in pts]
    closed = (v[0] - v[-1]).length < 1e-4
    bm = bmesh.new()
    rows = []
    for i, c in enumerate(v):
        a = v[i - 1] if i else (v[-2] if closed else v[0])
        b = v[i + 1] if i + 1 < len(v) else (v[1] if closed else v[-1])
        d = (b - a).normalized()
        k = w * 0.5 * (1.0 + (taper - 1.0) * i / (len(v) - 1))
        n = Vector((-d.y, d.x, 0)) * k
        rows.append((bm.verts.new(c + n), bm.verts.new(c - n)))
    for (a, b), (c, d) in zip(rows, rows[1:]):
        bm.faces.new((a, b, d, c))
    bm.normal_update()
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    return q.merge(bm, mat)


def arc(x, y, r, a0, a1, n=8, ry=None):
    ry = r if ry is None else ry
    return [(x + r * math.cos(a0 + (a1 - a0) * k / n), y + ry * math.sin(a0 + (a1 - a0) * k / n)) for k in range(n + 1)]


def splash(x, y, rx, ry, waves, depth, n=48, turn=0.0):
    """Farbklecks mit welligem Rand."""
    return [(x + rx * (1.0 + depth * math.sin(waves * a + turn)) * math.cos(a), y + ry * (1.0 + depth * math.sin(waves * a + turn)) * math.sin(a))
            for a in (math.tau * k / n for k in range(n))]


# --- Laub ---------------------------------------------------------------------------------------

def sprinkle(q, spots, mat, fold=0.22):
    """Viele Blätter an der Mauer: (x, y, z, Größe, Drehung), Spitze nach unten, je zwei Dreiecke."""
    bm = bmesh.new()
    for x, y, z, s, a in spots:
        d, side = Vector((math.sin(a), -math.cos(a), 0)), Vector((math.cos(a), math.sin(a), 0))
        c = Vector((x, y, z))
        stem = bm.verts.new(c - d * s * 0.46)
        tip = bm.verts.new(c + d * s * 0.54 + Vector((0, 0, s * 0.10)))
        left = bm.verts.new(c - d * s * 0.10 - side * s * 0.45 - Vector((0, 0, s * fold)))
        right = bm.verts.new(c - d * s * 0.10 + side * s * 0.45 - Vector((0, 0, s * fold)))
        bm.faces.new((stem, left, tip))
        bm.faces.new((stem, tip, right))
    bm.normal_update()
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    return q.merge(bm, mat)


def drape(q, half, reach, seed, mats, hang=True, size=0.21, gap=(0.17, 0.15), cols=14, thick=0.10, back="land_leaf_dark"):
    """Teppich aus Laub: dunkle, bucklige Unterlage und Blätter darüber. reach(x) = Länge an der Stelle x.
    hang: hängt über die Abdeckung herunter; sonst klettert er vom Boden hinauf."""
    rnd = random.Random(seed)
    bumps = [(rnd.uniform(2, 5), rnd.uniform(2, 5), rnd.uniform(0, 6.28)) for _ in range(3)]

    def lift(x, y):
        return sum(math.sin(x * a + y * b + f) for a, b, f in bumps) * 0.018

    def depth(x, y):
        """Abstand der Unterlage von der Mauer auf der Höhe y."""
        n = reach(x)
        edge = min(1.0, max(0.0, (half - abs(x)) / 0.35))
        if hang:
            t = min(1.0, max(0.0, -y / max(n, 0.01)))
            d = thick * (1.0 - t) ** 0.6 + lift(x, y)
            over = 1.0 if y > LIP_LOW - 0.02 else max(0.0, 1.0 - (LIP_LOW - 0.02 - y) / 0.35)
            return max(0.012, d * edge + (LIP + 0.012) * over)
        t = min(1.0, max(0.0, y / max(n, 0.01)))
        return max(0.012, (thick * (1.0 - t) ** 0.5 + lift(x, y)) * edge)

    bm = bmesh.new()
    rows = []
    for i in range(cols + 1):
        x = -half + 2 * half * i / cols
        n = reach(x)
        if hang:
            ys = [0.0, LIP_LOW - 0.02]
            ys += [LIP_LOW - 0.02 - (n + LIP_LOW) * k / 4 for k in range(1, 5)] if n > -LIP_LOW + 0.1 else [LIP_LOW - 0.02 - 0.01 * k for k in range(1, 5)]
            if i in (0, cols):                                                 # am Rand nur ein Blattsaum auf der Kante
                ys = [-0.02 * k for k in range(6)]
            line = [(x, 0.012, -0.10), (x, 0.05 + abs(lift(x, 0)), 0.04), (x, 0.045, LIP + 0.01)]
            line += [(x, y, depth(x, y)) for y in ys]
            line[-1] = (x, line[-1][1], 0.004)
        else:
            line = [(x, max(n, 0.02) - (max(n, 0.02) - FOOT) * k / 6, 0.0) for k in range(7)]
            line = [(a, b, 0.004 if k == 0 else depth(a, b)) for k, (a, b, _) in enumerate(line)]
        if i in (0, cols) and not hang:
            line = [(a, b, 0.004) for a, b, _ in line]
        rows.append([bm.verts.new(v) for v in line])
    for a, b in zip(rows, rows[1:]):
        for k in range(len(a) - 1):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    q.merge(bm, back)

    spots = {m: [] for m, _ in mats}
    names, weights = [m for m, _ in mats], [w for _, w in mats]
    y0, y1 = (-max(reach(-half + 2 * half * k / 40) for k in range(41)), 0.06) if hang else (0.0, max(reach(-half + 2 * half * k / 40) for k in range(41)))
    rows_n, cols_n = max(1, round((y1 - y0) / gap[1])), max(1, round(2 * half / gap[0]))
    for i in range(rows_n):
        for k in range(cols_n):
            x = -half + (k + (0.5 if i % 2 else 0.0) + rnd.uniform(-0.1, 0.6)) * 2 * half / cols_n
            y = y0 + (i + rnd.uniform(0.0, 1.0)) * (y1 - y0) / rows_n
            if abs(x) > half + 0.05:
                continue
            n = reach(max(-half, min(half, x)))
            far = -y / max(n, 0.01) if hang else y / max(n, 0.01)
            if far > 1.02 + rnd.uniform(0.0, 0.05) or (not hang and n < 0.1):
                continue
            s = size * rnd.uniform(0.8, 1.15) * (1.0 - 0.35 * max(0.0, min(1.0, far)) ** 2)
            spots[rnd.choices(names, weights)[0]].append((x, y, depth(x, min(y, 0.0) if hang else y) + s * 0.24 + rnd.uniform(0.0, 0.03), s, rnd.uniform(-0.75, 0.75)))
    for m in names:
        if spots[m]:
            sprinkle(q, spots[m], m)
    if hang:                                                                   # von der Terrasse aus sieht man die Oberseite
        for _ in range(round(half * 6)):
            x, z, a = rnd.uniform(-half, half) * 0.95, rnd.uniform(-0.02, 0.18), rnd.uniform(0, 6.28)
            leaf(q, (x, 0.05, z), (x + math.cos(a) * 0.17, 0.10, max(-0.08, z + math.sin(a) * 0.12)), 0.13, rnd.choice((LEAF, "home_salad")), 0.2)
    return q


def lobes(*items):
    """Unterkante aus Zungen: (Mitte, halbe Breite, Länge)."""
    def reach(x):
        return max([0.0] + [n * (1.0 - min(1.0, abs(x - c) / w) ** 2.2) for c, w, n in items])
    return reach


def trail(q, x, y0, y1, seed, z=0.05, mat=LEAF, size=0.15):
    """Einzelne Ranke mit Blattpaaren, die aus dem Teppich heraushängt oder hinaufklettert."""
    rnd = random.Random(seed)
    n = max(3, round(abs(y1 - y0) / 0.14))
    pts = [(x + math.sin(k * 0.8 + seed) * 0.05, y0 + (y1 - y0) * k / n, z * (1.0 - 0.6 * k / n) + 0.012) for k in range(n + 1)]
    q.tube(pts[::2] + ([pts[-1]] if n % 2 else []), 0.011, "bark", seg=3)
    sprinkle(q, [(a + (0.07 if k % 2 else -0.07), b, c + 0.05, size * (1.0 - 0.4 * k / n) * rnd.uniform(0.9, 1.1), (0.6 if k % 2 else -0.6) + rnd.uniform(-0.2, 0.2))
                 for k, (a, b, c) in enumerate(pts)], mat)


IVY = [(LEAF, 6), (LEAF_DARK, 2), ("home_salad", 2)]
DARK_IVY = [("land_leaf", 6), (LEAF_DARK, 3), (LEAF, 2)]
WINE = [("land_leaf", 5), ("home_salad", 2), ("gar_leaf_dry", 1), ("home_terra", 2)]


def ivy_a():
    """Breiter Vorhang mit drei Zungen."""
    with front("ivy_a") as q:
        drape(q, 1.75, lobes((-0.95, 0.85, 1.7), (0.15, 0.8, 2.45), (1.1, 0.75, 1.25), (0.0, 1.9, 0.75)), 3, IVY)
        trail(q, 0.25, -2.35, -2.95, 1)
        trail(q, -1.05, -1.6, -2.1, 2)


def ivy_b():
    """Kurzer, runder Schopf."""
    with front("ivy_b") as q:
        drape(q, 1.05, lobes((-0.3, 0.75, 1.35), (0.55, 0.55, 0.9), (0.0, 1.15, 0.6)), 8, IVY, cols=10)
        trail(q, -0.4, -1.25, -1.75, 4)


def ivy_c():
    """Langer Fries mit kurzen Fransen."""
    with front("ivy_c") as q:
        drape(q, 2.4, lobes((-1.8, 0.6, 1.15), (-0.8, 0.7, 0.85), (0.3, 0.75, 1.55), (1.5, 0.7, 1.0), (0.0, 2.6, 0.62)), 12, DARK_IVY, cols=20, gap=(0.18, 0.16))
        trail(q, 0.4, -1.45, -1.95, 5, mat="land_leaf")
        trail(q, -1.75, -1.05, -1.5, 6, mat="land_leaf")


def ivy_d():
    """Schmaler Strang, fast bis zum Boden."""
    with front("ivy_d") as q:
        drape(q, 0.72, lobes((0.05, 0.62, 2.7), (-0.2, 0.75, 1.4), (0.0, 0.8, 0.6)), 21, DARK_IVY, cols=8)
        trail(q, 0.1, -2.6, -3.05, 7, mat="land_leaf")


def wine():
    """Wilder Wein mit Trauben, die ersten Blätter schon herbstlich."""
    with front("wine") as q:
        drape(q, 1.5, lobes((-0.7, 0.8, 1.5), (0.65, 0.85, 1.9), (0.0, 1.6, 0.7)), 31, WINE, size=0.25, gap=(0.21, 0.17), cols=12)
        for x, y, n in ((-0.75, -1.25, 7), (0.2, -0.95, 6), (0.75, -1.5, 8), (1.15, -0.85, 6)):
            rnd = random.Random(n)
            for k in range(n):                                                 # Traube: oben breit, unten spitz
                w = 0.075 * (1.0 - k / n)
                puff(q, (x + rnd.uniform(-w, w), y - 0.055 * k * 0.8, 0.20 + rnd.uniform(-0.02, 0.03)), 0.052, "land_grape", 1, 1.0)


def climber():
    """Efeu, der vom Boden aus einem Stamm die Mauer hinaufklettert."""
    with front("climber") as q:
        drape(q, 1.35, lobes((-0.5, 0.75, 2.2), (0.45, 0.8, 1.5), (0.0, 1.45, 0.5)), 41, IVY, hang=False, cols=10)
        trail(q, -0.62, 2.05, 2.75, 3)
        trail(q, 0.75, 1.2, 1.75, 9)
        trail(q, -1.0, 1.3, 1.8, 11)


# --- Rosen, Kästen, Kräuter -----------------------------------------------------------------------

def rose_trellis():
    """Weißes Spalier mit Kletterrosen; die Blüten nehmen die Farbe aus dem Plan an."""
    with front("rose_trellis") as q:
        for x in (-0.96, -0.48, 0.0, 0.48, 0.96):
            q.box((x, 1.42, 0.075), (0.05, 2.84 + (0.18 if x == 0.0 else 0.0), 0.03), "white", 0.0)
        for k in range(6):
            q.box((0, 0.42 + k * 0.46, 0.105), (2.06, 0.05, 0.03), "white", 0.0)
        for x, y in ((-0.96, 0.6), (0.96, 0.6), (-0.96, 2.3), (0.96, 2.3)):
            q.box((x, y, 0.032), (0.05, 0.05, 0.06), "white", 0.0)
        rnd = random.Random(5)
        for x0, x1, x2, top in ((-0.35, -0.75, -0.55, 2.55), (0.0, 0.1, -0.05, 2.95), (0.3, 0.7, 0.62, 2.35)):
            q.tube(homes_parts.curve([(x0, FOOT + 0.3, 0.16), (x0 * 1.2, 0.35, 0.16), (x1, 1.2, 0.15), (x2, top, 0.15)], 3), 0.022, "bark", seg=5)
        greens = {LEAF: [], LEAF_DARK: [], "home_salad": []}
        blooms = []
        for _ in range(250):
            a, y = rnd.uniform(-1, 1), rnd.uniform(0.12, 3.05)
            wide = 0.45 + 0.7 * math.sin(min(1.0, y / 2.2) * math.pi * 0.62)
            x = a * wide * (1.0 if y < 2.4 else max(0.25, 1.0 - (y - 2.4)))
            greens[rnd.choices(list(greens), (6, 3, 2))[0]].append((x, y, 0.17 + rnd.uniform(0, 0.06), rnd.uniform(0.15, 0.21), rnd.uniform(-0.9, 0.9)))
            if all((x - u) ** 2 + (y - v) ** 2 > 0.062 for u, v in blooms) and y > 0.55 and len(blooms) < 26:
                blooms.append((x, y))
        for m, spots in greens.items():
            sprinkle(q, spots, m)
        for i, (x, y) in enumerate(blooms):
            r = 0.105 if i % 3 else 0.085
            face = Vector((rnd.uniform(-0.3, 0.3), rnd.uniform(-0.1, 0.45), 1.0))
            bloom(q, (x, y, 0.255), r, "tint", "tint", 6, face, back=False)
        for x, z in ((-0.35, 0.18), (0.05, 0.2), (0.35, 0.17)):
            puff(q, (x, -0.06, z), 0.22, SOIL, 1, 0.55)


def planter():
    """Blumenkasten auf der Abdeckung, vor dem Geländer; ein Teil der Blumen hängt über die Kante."""
    with front("planter") as q:
        q.box((0, 0.125, 0.03), (1.3, 0.21, 0.22), "home_terra", 0.014, seg=1)
        q.box((0, 0.232, 0.03), (1.36, 0.045, 0.26), "home_terra", 0.01, seg=1)
        for x in (-0.5, 0.5):
            q.box((x, 0.01, 0.03), (0.12, 0.03, 0.2), "home_stone_dark", 0.0)
        q.quads_xz([(0, 0.03, 1.26, 0.18)], SOIL, 0.2595)
        rnd = random.Random(17)
        for k in range(11):
            x = -0.56 + 0.112 * k
            top = (x + rnd.uniform(-0.05, 0.05), 0.42 + rnd.uniform(0.0, 0.14), 0.04 + rnd.uniform(-0.04, 0.06))
            leaf(q, (x, 0.24, 0.03), (x + rnd.uniform(-0.16, 0.16), 0.40, 0.12), 0.09, LEAF, 0.2)
            leaf(q, (x, 0.24, 0.03), (x + rnd.uniform(-0.16, 0.16), 0.42, -0.05), 0.09, LEAF_DARK, 0.2)
            if k % 2 == 0:
                q.tube([(x, 0.22, 0.03), (top[0], top[1] - 0.01, top[2] - 0.01)], 0.009, LEAF_DARK, seg=3)
                bloom(q, top, 0.085, "tint", "tape", 6, (rnd.uniform(-0.3, 0.3), 0.7, 0.8))
        spots = []
        for x, n in ((-0.52, 4), (-0.3, 6), (0.02, 3), (0.24, 5), (0.5, 7)):
            for k in range(n):
                spots.append((x + (0.05 if k % 2 else -0.05), 0.23 - 0.095 * k, 0.25 - 0.004 * k, 0.14, rnd.uniform(-0.6, 0.6)))
            bloom(q, (x + 0.03, 0.2 - 0.05 * n, 0.27), 0.06, "tint", "tape", 5, (0, 0.2, 1), back=False)
        sprinkle(q, spots, "home_salad")


def tuft():
    """Kräuter, die in der Fuge am Mauerfuß wachsen."""
    with front("tuft") as q:
        rnd = random.Random(2)
        for k in range(7):
            a = math.pi * (k + 0.5) / 7
            top = (math.cos(a) * 0.3, rnd.uniform(0.22, 0.42), 0.08 + math.sin(a) * 0.14)
            leaf(q, (math.cos(a) * 0.06, -0.12, 0.06), top, 0.11, (LEAF, "home_salad", LEAF_DARK)[k % 3], 0.25)
        for x, y in ((-0.12, 0.42), (0.14, 0.36)):
            pole(q, (x * 0.4, -0.05, 0.08), (x, y, 0.13), 0.008, LEAF_DARK, 3)
            bloom(q, (x, y, 0.135), 0.06, "tint", "tape", 5, (0, 0.6, 1))


# --- Mauerwerk ------------------------------------------------------------------------------------

def joint():
    """Fuge, 1 m lang; der Plan streckt sie auf Länge."""
    with front("joint") as q:
        q.quads([(0, 0, 1.0, 1.0)], "tint", JOINT)


def panel():
    """Putzfeld in etwas anderem Ton, 1 x 1 m."""
    with front("panel") as q:
        q.quads([(0, 0, 1.0, 1.0)], "tint", PANEL)


def _stones(name, rows, seed):
    """Fleck, an dem der Putz ab ist: Natursteine im Verband stehen vor."""
    with front(name) as q:
        rnd = random.Random(seed)
        y = 0.0
        tones = ("home_stone", "land_stone", "townstone", "sandstone", "city_stone")
        edge_l, edge_r = [], []
        for left, widths, h in rows:
            x = left
            for w in widths:
                deep = rnd.uniform(0.05, 0.10)
                q.box((x + w / 2, y + h / 2, deep / 2 - 0.02), (w - 0.035, h - 0.035, deep + 0.04), tones[rnd.randrange(len(tones))], 0.03, seg=1)
                x += w
            edge_l += [(left - 0.07, y - 0.02), (left - 0.05, y + h - 0.02)]
            edge_r += [(x + 0.06, y - 0.02), (x + 0.07, y + h - 0.02)]
            y += h
        coat(q, edge_r + list(reversed(edge_l)), "home_stone_dark", 0, 0.05, 2)


def stones_a():
    _stones("stones_a", [(-0.45, (0.5, 0.42), 0.26), (-0.75, (0.45, 0.62, 0.4), 0.30), (-0.55, (0.38, 0.5, 0.52), 0.25), (-0.2, (0.55, 0.34), 0.28)], 4)


def stones_b():
    _stones("stones_b", [(-0.9, (0.55, 0.4, 0.6, 0.36), 0.28), (-0.65, (0.42, 0.58, 0.44), 0.26), (-0.3, (0.6,), 0.24)], 9)


def stones_c():
    _stones("stones_c", [(-0.3, (0.58,), 0.24), (-0.5, (0.4, 0.6), 0.3), (-0.4, (0.52, 0.36), 0.26), (-0.55, (0.36, 0.44, 0.3), 0.24), (-0.2, (0.5,), 0.26)], 14)


def drain():
    """Entwässerungsrohr mit Manschette; darunter hat das Wasser eine Moosspur gezogen."""
    with front("drain") as q:
        q.cyl((0, 0, 0.02), 0.17, 0.04, "land_galv_dark", "z", seg=14, r=0.0)
        q.turned([(0.02, 0.115), (0.24, 0.115), (0.24, 0.088), (0.10, 0.088)], "land_galv", seg=14)
        q.cyl((0, 0, 0.105), 0.09, 0.01, "ink", "z", seg=14, r=0.0)
        wet = [(-0.10, -0.06), (-0.17, -0.5), (-0.24, -1.0), (-0.20, -1.35), (-0.12, -1.2), (-0.06, -1.62), (0.03, -1.4), (0.10, -1.75), (0.16, -1.15), (0.22, -0.9), (0.15, -0.45), (0.10, -0.06)]
        coat(q, wet, "land_stone", 0, 0.05, 2)
        moss = [(-0.05, -0.12), (-0.10, -0.55), (-0.15, -0.95), (-0.08, -1.12), (-0.02, -0.95), (0.05, -1.3), (0.11, -0.95), (0.08, -0.5), (0.05, -0.12)]
        coat(q, moss, "od_moss", 1, 0.04, 2)
        rnd = random.Random(6)
        sprinkle(q, [(rnd.uniform(-0.12, 0.12), -0.2 - 0.12 * k, 0.05, 0.10, rnd.uniform(-0.8, 0.8)) for k in range(9)], "home_salad")


def arch(w, h, n=12, x=0.0, y=0.0):
    """Umriss mit Rundbogen: Breite, Scheitelhöhe; Ursprung unten in der Mitte."""
    r = w / 2
    return [(x - r, y), *[(x - r * math.cos(math.pi * k / n), y + h - r + r * math.sin(math.pi * k / n)) for k in range(n + 1)], (x + r, y)]


def voussoirs(q, w, h, wide, z1, mats, n=11):
    """Bogen aus einzelnen Steinen, Seiten als Quader."""
    r = w / 2
    for k in range(n):
        a0, a1 = math.pi * (k + 0.05) / n, math.pi * (k + 0.95) / n
        key = k == n // 2
        r1 = r + wide * (1.25 if key else 1.0)
        poly = [(r * math.cos(a0), r * math.sin(a0)), (r1 * math.cos(a0), r1 * math.sin(a0)), (r1 * math.cos(a1), r1 * math.sin(a1)), (r * math.cos(a1), r * math.sin(a1))]
        q.plate([(x, h - r + y) for x, y in poly], mats[k % len(mats)], -0.02, z1 + (0.04 if key else 0.0))
    rows = max(2, round((h - r) / 0.34))
    step = (h - r) / rows
    for side in (-1, 1):
        for k in range(rows):
            q.box((side * (r + wide / 2), (k + 0.5) * step, z1 / 2 - 0.01), (wide * (1.0 if k % 2 else 1.12), step - 0.02, z1 + 0.02), mats[(k + 1) % len(mats)], 0.012, seg=1)


def grate():
    """Vergitterter Kellerbogen: Dahinter laufen Server, die offiziell niemand kennt."""
    with front("grate") as q:
        w, h = 1.7, 2.05
        q.plate(arch(w + 0.04, h + 0.02), "ink", 0.0, 0.012)
        voussoirs(q, w, h, 0.24, 0.17, ("home_stone", "city_stone", "land_stone"))
        q.box((0, 0.0, 0.12), (w + 0.62, 0.14, 0.26), "home_stone", 0.02, seg=1)
        for i, x in enumerate((-0.53, 0.0, 0.53)):                             # drei Schränke im Dunkeln
            top = 1.72 if i == 1 else 1.42
            q.box((x, top / 2 + 0.05, 0.03), (0.46, top - 0.08, 0.03), "home_night", 0.0)
            rows = 8 if i == 1 else 6
            for k in range(rows):
                y = 0.24 + k * 0.195
                q.quads([(x, y, 0.38, 0.13)], "dark", 0.051)
                q.quads([(x - 0.14 + 0.055 * j, y, 0.035, 0.035) for j in range(3) if (i * 5 + k * 3 + j) % 4], "led", 0.057)
                if (i + k) % 3 == 0:
                    q.quads([(x + 0.13, y, 0.05, 0.035)], "light", 0.057)
        for k in range(6):
            x = -0.65 + 0.26 * k
            top = h - w / 2 + math.sqrt(max(0.0, (w / 2) ** 2 - x * x))
            pole(q, (x, 0.05, 0.12), (x, top + 0.02, 0.12), 0.02, "frame", 6)
        for y in (0.45, 1.15):
            q.box((0, y, 0.12), (w, 0.045, 0.024), "frame", 0.0)
        for x in (-0.95, 0.9):
            puff(q, (x, 0.02, 0.18), 0.15, "od_moss", 1, 0.6)


# --- Brunnen, Bank, Lampe, Vogelhaus ----------------------------------------------------------------

def fountain():
    """Wandbrunnen in einer gemauerten Nische: Ein Blob aus Bronze spuckt Wasser ins Becken."""
    with front("fountain") as q:
        w, h = 1.34, 2.25
        q.plate(arch(w + 0.04, h + 0.02), "home_sky", 0.0, 0.03)
        tiles = [(-0.55 + 0.22 * i, 0.72 + 0.22 * k, 0.2, 0.2) for k in range(5) for i in range(6) if (i * 7 + k * 5) % 3 and not (k == 4 and i in (0, 5))]
        q.quads(tiles, "home_blue", 0.036)
        voussoirs(q, w, h, 0.22, 0.2, ("townstone", "sandstone"))
        # Speier: runder Blob mit Antenne
        q.turned([(0.0, 0.0), (0.0, 0.30), (0.05, 0.30), (0.13, 0.24), (0.18, 0.14), (0.20, 0.0)], "city_bronze", (0, 1.42, 0.03), seg=18)
        for x in (-0.1, 0.1):
            q.cyl((x, 1.50, 0.205), 0.045, 0.02, "white", "z", seg=10, r=0.0)
            q.cyl((x, 1.495, 0.222), 0.022, 0.012, "ink", "z", seg=8, r=0.0)
        q.rod((0, 1.70, 0.08), (0, 1.86, 0.10), 0.016, "city_bronze", seg=6, r=0.0)
        puff(q, (0, 1.89, 0.10), 0.05, "gar_gold", 1, 1.0)
        q.turned([(0.0, 0.07), (0.22, 0.055), (0.22, 0.035), (0.12, 0.035)], "city_bronze", (0, 1.36, 0.16), seg=10)
        q.tube(homes_parts.curve([(0, 1.355, 0.36), (0, 1.27, 0.46), (0, 1.0, 0.54), (0, 0.5, 0.58)], 3), 0.022, "home_water", seg=6)
        # Becken: halbrund, mit Wulst
        def half(r, z0, n=14):
            return [(-r, z0), *[(-r * math.cos(math.pi * k / n), z0 + (r * 0.82) * math.sin(math.pi * k / n)) for k in range(1, n)], (r, z0)]
        def bowl(outer, inner, y0, y1, mat):
            poly = half(outer, 0.0) + list(reversed(half(inner, 0.0)))
            bm = lib.prism(poly, (1, 0, 0), (0, 0, 1), (0, 1, 0), y0, y1)
            return q.merge(bm, mat)
        bowl(0.86, 0.70, FOOT, 0.52, "townstone")
        bowl(0.92, 0.67, 0.52, 0.62, "sandstone")
        bowl(0.94, 0.80, FOOT, 0.12, "home_stone")
        def lid(r, y, mat):
            bm = bmesh.new()
            bm.faces.new([bm.verts.new((x, y, z)) for x, z in half(r, 0.0)])
            bm.normal_update()
            if bm.faces[:][0].normal.y < 0:
                bmesh.ops.reverse_faces(bm, faces=bm.faces)
            q.merge(bm, mat)
        lid(0.72, 0.50, "home_water")
        with q.placed(Matrix.Translation((0, 0.507, 0.40)) @ Matrix.Rotation(-math.pi / 2, 4, "X")) as r:
            for a, b in ((0.06, 0.085), (0.13, 0.145)):
                r.merge(_ring(a, b, 16), "white")
        puff(q, (-0.38, 0.555, 0.26), 0.105, "home_sun", 2, 0.8)               # Gummiente
        puff(q, (-0.34, 0.68, 0.30), 0.07, "home_sun", 2, 1.0)
        q.box((-0.31, 0.67, 0.372), (0.05, 0.022, 0.045), "home_orange", 0.0)
        q.plate(rect(0, 2.86, 1.5, 0.27), "city_bronze", 0.0, 0.05, 0.06, 2)   # Schild über dem Bogen
        for x in (-0.68, 0.68):
            q.cyl((x, 2.86, 0.055), 0.022, 0.012, "gar_gold", "z", seg=6, r=0.0)
        for x, z, r in ((-0.88, 0.14, 0.14), (0.86, 0.2, 0.17), (0.7, 0.52, 0.12)):
            puff(q, (x, 0.0, z), r, "od_moss", 1, 0.6)


def _ring(r0, r1, n):
    bm = bmesh.new()
    a = [bm.verts.new((x, y, 0)) for x, y in circle(0, 0, r0, n)]
    b = [bm.verts.new((x, y, 0)) for x, y in circle(0, 0, r1, n)]
    for k in range(n):
        bm.faces.new((a[k], b[k], b[(k + 1) % n], a[(k + 1) % n]))
    return bm


def wall_bench():
    """Bank an der Mauer, Lehne an die Wand geschraubt, mit Kissen."""
    with front("wall_bench") as q:
        for x in (-0.72, 0.72):
            q.box((x, (0.40 + FOOT) / 2, 0.30), (0.12, 0.40 - FOOT, 0.34), "home_stone", 0.012, seg=1)
        for k in range(3):
            q.box((0, 0.43, 0.15 + 0.145 * k), (1.8, 0.055, 0.13), "home_timber", 0.012, seg=1)
        for y in (0.68, 0.86):
            q.box((0, y, 0.075), (1.8, 0.13, 0.045), "home_timber", 0.012, seg=1)
        for x in (-0.6, 0.6):
            q.box((x, 0.72, 0.03), (0.07, 0.5, 0.05), "frame", 0.0)
        q.box((-0.52, 0.50, 0.30), (0.44, 0.09, 0.36), "home_red", 0.04, seg=2)
        _cat(q, -0.52, 0.545, 0.29)
        q.box((0.62, 0.482, 0.24), (0.3, 0.045, 0.2), "home_blue", 0.012, rot=(0, 0.3, 0), seg=1)     # Buch
        q.box((0.62, 0.484, 0.243), (0.285, 0.03, 0.205), "white", 0.0, rot=(0, 0.3, 0))


def _cat(q, x, y, z):
    """Sitzende rote Katze, die auf das nächste Release wartet."""
    fur, dark = "gar_ginger", "gar_ginger_dark"
    puff(q, (x, y + 0.13, z), 0.135, fur, 2, 1.05)
    puff(q, (x, y + 0.26, z + 0.02), 0.10, fur, 2, 1.0)
    puff(q, (x, y + 0.16, z + 0.075), 0.075, "cream", 1, 1.3)
    puff(q, (x, y + 0.41, z + 0.05), 0.112, fur, 2, 0.9)
    puff(q, (x, y + 0.38, z + 0.135), 0.045, "cream", 1, 0.7)
    q.box((x, y + 0.398, z + 0.176), (0.022, 0.016, 0.014), "home_pink", 0.0)
    for s in (-1, 1):
        q.cyl((x + s * 0.045, y + 0.432, z + 0.143), 0.018, 0.02, "ink", "z", seg=8, r=0.0)
        q.turned([(0.0, 0.04), (0.09, 0.0)], dark, (x + s * 0.062, y + 0.485, z + 0.04), "y", 4)
        puff(q, (x + s * 0.06, y + 0.03, z + 0.10), 0.045, "cream", 1, 0.7)
    for k, w in ((0.20, 0.13), (0.29, 0.10)):
        q.box((x, y + k, z - 0.085 + k * 0.1), (w, 0.03, 0.04), dark, 0.0)
    q.tube(homes_parts.curve([(x + 0.08, y + 0.05, z - 0.06), (x + 0.22, y + 0.03, z + 0.0), (x + 0.24, y + 0.03, z + 0.12), (x + 0.12, y + 0.03, z + 0.17)], 3), 0.028, dark, seg=6)


def wall_lamp():
    """Lampe am Schwanenhals; „light“ glüht im Spiel nur nachts. Ursprung: Mitte der Wandplatte."""
    with front("wall_lamp") as q:
        q.box((0, 0, 0.02), (0.14, 0.26, 0.04), "home_night", 0.014, seg=1)
        q.tube(homes_parts.curve([(0, 0.02, 0.03), (0, 0.22, 0.12), (0, 0.32, 0.30), (0, 0.24, 0.46), (0, 0.13, 0.50)], 3), 0.02, "home_night", seg=6)
        q.turned([(0.13, 0.05), (0.08, 0.07), (-0.02, 0.20), (-0.05, 0.215), (-0.05, 0.195), (0.05, 0.05)], "home_night", (0, 0.02, 0.50), "y", 14)
        puff(q, (0, -0.02, 0.50), 0.085, "light", 2, 1.0)


def birdhouse():
    """Nistkasten im Gehäuse eines alten Servers."""
    with front("birdhouse") as q:
        q.box((0, 0.0, 0.05), (0.10, 0.62, 0.05), "home_timber", 0.0)
        q.box((0, 0.02, 0.21), (0.56, 0.36, 0.28), "home_night", 0.02, seg=1)
        for k, y in enumerate((-0.08, 0.12)):
            q.box((0, y, 0.352), (0.52, 0.16, 0.02), ("home_blue", "land_galv")[k], 0.0)
        q.cyl((-0.10, 0.02, 0.366), 0.07, 0.012, "ink", "z", seg=12, r=0.0)
        q.rod((-0.10, -0.09, 0.35), (-0.10, -0.09, 0.48), 0.012, "home_timber", seg=6, r=0.0)
        q.quads([(0.13 + 0.05 * k, 0.12, 0.028, 0.028) for k in range(3)], "led", 0.368)
        q.box((0, 0.23, 0.22), (0.66, 0.03, 0.40), "home_red", 0.0, rot=(0.25, 0, 0))
        puff(q, (0.14, 0.33, 0.2), 0.075, "home_sun", 1, 0.95)                  # ein Mieter
        puff(q, (0.19, 0.41, 0.24), 0.05, "home_sun", 1, 1.0)
        q.box((0.23, 0.41, 0.28), (0.03, 0.02, 0.04), "home_orange", 0.0, rot=(0, 0.7, 0))


# --- Wandbilder -------------------------------------------------------------------------------------

def heart(x, y, s):
    return [(x + s * 0.5 * (math.sin(t) ** 3), y + s * 0.5 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16)
            for t in (math.tau * k / 18 for k in range(18))]


def star(x, y, r, n=5, inner=0.45):
    return [(x + (r if k % 2 == 0 else r * inner) * math.sin(math.pi * k / n), y + (r if k % 2 == 0 else r * inner) * math.cos(math.pi * k / n)) for k in range(2 * n)]


def petal(q, x, y, a, r0, r1, w, mat, layer):
    """Blütenblatt oder Laubblatt vom Punkt (x, y) in Richtung a."""
    d, s = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
    shape = [(r0, 0.0), (r0 + (r1 - r0) * 0.3, w * 0.42), (r0 + (r1 - r0) * 0.65, w * 0.5), (r0 + (r1 - r0) * 0.92, w * 0.28), (r1, 0.0),
             (r0 + (r1 - r0) * 0.92, -w * 0.28), (r0 + (r1 - r0) * 0.65, -w * 0.5), (r0 + (r1 - r0) * 0.3, -w * 0.42)]
    coat(q, [(x + d[0] * u + s[0] * v, y + d[1] * u + s[1] * v) for u, v in shape], mat, layer)


def drips(q, spots, mat):
    """Farbe, die beim Malen verlaufen ist."""
    for x, y, n in spots:
        coat(q, [(x - 0.035, y), (x - 0.03, y - n), (x, y - n - 0.05), (x + 0.03, y - n), (x + 0.035, y)], mat, 0)


def smile(q, x, y, s, layer, eyes="ink"):
    """Freundliches Gesicht, s = Augenabstand."""
    for d in (-1, 1):
        coat(q, circle(x + d * s * 0.5, y, s * 0.20, 14), "white", layer)
        coat(q, circle(x + d * s * 0.5 + s * 0.04, y - s * 0.02, s * 0.11, 10), eyes, layer + 1)
        coat(q, circle(x + d * s * 0.86, y - s * 0.30, s * 0.13, 10), "home_pink", layer)
    stroke(q, arc(x, y - s * 0.18, s * 0.27, math.pi * 1.08, math.pi * 1.92, 8), s * 0.09, eyes, layer)


def mural_rack():
    """Wandbild: ein Serverschrank, aus dem eine Blume wächst."""
    with front("mural_rack") as q:
        coat(q, splash(0, 1.95, 1.5, 1.62, 9, 0.035), "home_sky", 0)
        drips(q, ((-0.95, 0.72, 0.25), (0.62, 0.42, 0.2), (1.1, 0.95, 0.32)), "home_sky")
        for k in range(12):                                                    # Sonnenstrahlen hinter der Blume
            a = math.tau * (k + 0.5) / 12
            stroke(q, [(0.12 + math.cos(a) * 0.72, 2.75 + math.sin(a) * 0.72), (0.12 + math.cos(a) * 0.9, 2.75 + math.sin(a) * 0.9)], 0.09, "home_sun", 1, 0.5)
        coat(q, circle(0.12, 2.75, 0.66, 28), "home_sun", 1)
        coat(q, [(-1.42, 0.62), (-1.0, 0.80), (-0.4, 0.74), (0.3, 0.86), (0.95, 0.76), (1.42, 0.62), (1.05, 0.42), (0.35, 0.33), (-0.35, 0.33), (-1.05, 0.42)], "home_salad", 1, 0.1, 3)
        stroke(q, homes_parts_curve([(-0.03, 2.058), (-0.14, 2.25), (0.02, 2.5), (0.12, 2.7)]), 0.11, LEAF_DARK, 2)
        petal(q, -0.10, 2.22, math.radians(165), 0.0, 0.52, 0.27, LEAF, 3)
        petal(q, -0.02, 2.38, math.radians(20), 0.0, 0.46, 0.24, LEAF, 3)
        for k in range(8):
            petal(q, 0.12, 2.78, math.tau * k / 8, 0.1, 0.52, 0.36, "home_pink" if k % 2 else "home_rose", 4 + k % 2)
        coat(q, circle(0.12, 2.78, 0.20, 16), "home_orange", 6)
        coat(q, circle(0.12, 2.78, 0.13, 14), "home_sun", 7)
        coat(q, rect(0, 1.22, 1.3, 1.62), "home_night", 2, 0.12, 4)
        for x in (-0.45, 0.45):
            coat(q, rect(x, 0.40, 0.2, 0.12), "home_night", 2)
        for k in range(5):
            y = 0.60 + k * 0.31
            coat(q, rect(0, y, 1.08, 0.24), "home_blue", 3, 0.05, 2)
            if k in (2, 3):
                continue
            for j in range(3):
                coat(q, circle(-0.42 + 0.13 * j, y, 0.042, 10), ("mint", "home_sun", "home_pink")[(j + k) % 3], 4)
            coat(q, rect(0.22, y, 0.5, 0.05), "home_night", 4)
        coat(q, rect(0, 1.375, 1.08, 0.55), "home_blue", 4, 0.08, 3)
        smile(q, 0, 1.44, 0.46, 5)
        coat(q, heart(-1.05, 2.3, 0.24), "home_red", 1)
        coat(q, star(1.12, 1.85, 0.14), "white", 1)
        coat(q, star(-1.12, 1.6, 0.10), "white", 1)


def homes_parts_curve(pts, steps=4):
    return [(v.x, v.y) for v in homes_parts.curve([(*p, 0.0) for p in pts], steps)]


def _blob(q, x, y, s, mat, look, layer, wave=0):
    """Aufgemalter Blob: Eierkopf mit Bauch, Antenne, Armen und Füßen."""
    body = [(x + s * 0.5 * math.cos(a) * (1.0 - 0.13 * math.sin(a)), y + s * 0.62 + s * 0.6 * math.sin(a)) for a in (math.tau * k / 26 for k in range(26))]
    for d in (-1, 1):
        coat(q, circle(x + d * s * 0.22, y + s * 0.06, s * 0.13, 12), mat, layer)
    stroke(q, homes_parts_curve([(x, y + s * 1.221), (x + s * 0.05, y + s * 1.34), (x + s * 0.14, y + s * 1.42)]), s * 0.05, "ink", layer)
    coat(q, circle(x + s * 0.17, y + s * 1.46, s * 0.075, 12), "cream", layer + 1)
    coat(q, body, mat, layer)
    coat(q, ring(x, y + s * 0.42, s * 0.29, 18, ry=s * 0.27), "cream", layer + 1)
    smile(q, x + look * s * 0.05, y + s * 0.88, s * 0.36, layer + 2)
    if wave:
        stroke(q, homes_parts_curve([(x + wave * s * 0.42, y + s * 0.62), (x + wave * s * 0.66, y + s * 0.74), (x + wave * s * 0.74, y + s * 1.0)]), s * 0.14, mat, layer)


def mural_blobs():
    """Wandbild: drei Blobs gießen, was auf der anderen Seite der Treppe wächst."""
    with front("mural_blobs") as q:
        coat(q, splash(0.05, 1.85, 1.52, 1.45, 8, 0.04, turn=1.0), "home_sun", 0)
        drips(q, ((-0.8, 0.72, 0.22), (0.5, 0.45, 0.16), (1.05, 0.85, 0.3)), "home_sun")
        coat(q, [(-1.4, 0.66), (-0.8, 0.84), (0.0, 0.76), (0.8, 0.88), (1.42, 0.68), (0.9, 0.46), (0.2, 0.36), (-0.6, 0.42)], "home_salad", 1, 0.1, 3)
        _blob(q, 0.82, 0.70, 1.0, "home_blue", -1, 2, 1)
        _blob(q, 0.12, 0.62, 1.25, "home_orange", -1, 7)
        # Gießkanne in den Händen des mittleren Blobs
        stroke(q, homes_parts_curve([(-0.38, 1.28), (-0.62, 1.42), (-0.72, 1.66)]), 0.17, "home_orange", 10)
        coat(q, [(-1.02, 1.62), (-0.52, 1.62), (-0.55, 2.06), (-0.98, 2.06)], "home_red", 11, 0.05, 2)
        stroke(q, [(-0.96, 1.72), (-1.22, 1.98)], 0.09, "home_red", 11)
        coat(q, [(-1.33, 1.95), (-1.17, 2.11), (-1.20, 2.14), (-1.36, 1.98)], "home_red", 12)
        stroke(q, arc(-0.75, 2.06, 0.18, 0.15, math.pi - 0.15, 8), 0.05, "home_red", 11)
        for k, (x, y) in enumerate(((-1.32, 1.80), (-1.18, 1.66), (-1.36, 1.55), (-1.22, 1.38), (-1.34, 1.22))):
            coat(q, [(x, y + 0.09), (x - 0.042, y), (x - 0.03, y - 0.04), (x, y - 0.055), (x + 0.03, y - 0.04), (x + 0.042, y)], "home_blue", 1)
        _blob(q, -0.72, 0.50, 0.62, "home_rose", 1, 13)
        coat(q, heart(0.95, 2.75, 0.3), "home_red", 1)
        coat(q, star(-0.55, 2.85, 0.15), "white", 1)
        coat(q, star(0.35, 2.95, 0.10), "white", 1)


def mural_words():
    """Farbfläche für die große Schrift: Himmel über Hügeln. Links fällt die Mauer ab, dort läuft das Bild aus."""
    with front("mural_words") as q:
        sky = homes_parts_curve([(-4.1, 0.35), (-4.25, 1.05), (-3.9, 1.75), (-3.1, 2.55), (-2.0, 3.05), (-0.8, 3.38), (0.8, 3.50), (2.4, 3.42), (3.7, 3.48), (4.2, 3.1), (4.12, 2.0), (4.25, 1.0), (4.05, 0.35)], 3)
        coat(q, sky, "home_blue", 0)
        drips(q, ((-3.2, 0.4, 0.12), (1.4, 0.4, 0.1), (3.5, 0.4, 0.14)), "home_blue")
        hill = homes_parts_curve([(-4.12, 0.55), (-3.2, 0.72), (-2.0, 0.55), (-0.6, 0.66), (0.9, 0.5), (2.4, 0.72), (4.08, 0.56)], 3)
        coat(q, [(-4.1, 0.34), *hill, (4.05, 0.34)], "home_night", 1)
        for x, y, s in ((3.25, 2.95, 0.36), (-2.75, 2.35, 0.3)):               # Wolken
            for dx, dy, r in ((-0.9, 0.0, 0.62), (0.0, 0.25, 0.9), (0.95, 0.0, 0.66)):
                coat(q, circle(x + dx * s, y + dy * s, r * s, 14), "white", 1 if dx else 2)
            coat(q, rect(x, y - 0.33 * s, 1.95 * s, 0.6 * s), "white", 3, 0.25 * s, 3)
        for x, y, r in ((-3.55, 1.5, 0.11), (3.7, 1.75, 0.13), (3.35, 1.05, 0.08), (-3.2, 1.05, 0.08), (-1.6, 2.85, 0.08), (2.35, 3.15, 0.08)):
            coat(q, star(x, y, r), "home_sun", 1)


def ruler():
    """Messlatte am Pfeiler; die Fähnchen beschriftet das Spiel."""
    with front("ruler") as q:
        q.box((-0.32, 1.62, 0.02), (0.22, 3.04, 0.04), "white", 0.012, seg=1)
        q.quads([(-0.32 - (0.0 if k % 4 == 0 else 0.045), 0.22 + 0.2 * k, 0.18 if k % 4 == 0 else 0.09, 0.022) for k in range(15)], "ink", 0.046)
        for y, mat in ((1.05, "home_salad"), (2.0, "home_red"), (2.85, "home_sun")):
            q.plate([(-0.19, y), (-0.08, y + 0.15), (0.5, y + 0.15), (0.5, y - 0.15), (-0.08, y - 0.15)], mat, 0.0, 0.035)
            q.cyl((-0.1, y, 0.04), 0.018, 0.012, "ink", "z", seg=6, r=0.0)
        _blob(q, 0.17, 0.12, 0.5, "home_salad", 0, 0)


def chalk_a():
    """Kreidezeichnung: Sonne, Haus, Familie."""
    with front("chalk_a") as q:
        w = 0.035
        stroke(q, arc(-1.15, 1.5, 0.2, 0, math.tau, 14), w, "home_sun")
        for k in range(9):
            a = math.tau * k / 9
            stroke(q, [(-1.15 + math.cos(a) * 0.28, 1.5 + math.sin(a) * 0.28), (-1.15 + math.cos(a) * 0.40, 1.5 + math.sin(a) * 0.40)], w, "home_sun")
        house = [(-0.55, 0.25), (-0.55, 0.95), (-0.1, 1.4), (0.35, 0.95), (0.35, 0.25), (-0.55, 0.25)]
        stroke(q, house, w, "white")
        stroke(q, [(-0.6, 0.93), (0.4, 0.96)], w, "white")
        stroke(q, [(-0.2, 0.26), (-0.2, 0.68), (0.02, 0.69), (0.02, 0.26)], w, "home_pink", 1)
        stroke(q, [(0.17, 1.17), (0.17, 1.42), (0.28, 1.42), (0.28, 1.06)], w, "white")
        stroke(q, [(0.22 + 0.06 * math.sin(k * 1.1), 1.5 + 0.055 * k) for k in range(8)], w, "home_sky", 1)
        for x, s, mat in ((0.75, 0.62, "home_sky"), (1.12, 0.48, "home_pink"), (1.42, 0.34, "home_sun")):
            stroke(q, arc(x, 0.28 + s * 0.5, s * 0.30, 0, math.tau, 14, s * 0.48), w, mat)
            stroke(q, arc(x, 0.28 + s * 0.62, s * 0.13, math.pi * 1.1, math.pi * 1.9, 5), w * 0.8, "white", 1)
            q.quads([(x - s * 0.1, 0.28 + s * 0.7, 0.035, 0.05), (x + s * 0.1, 0.28 + s * 0.7, 0.035, 0.05)], "white", COAT + LAYER)
            stroke(q, [(x, 0.28 + s * 0.98), (x + s * 0.08, 0.28 + s * 1.2)], w * 0.8, "white", 1)


def chalk_b():
    """Kreide: Drei gewinnt, eine Wolke mit Pfeil, eine Strichliste."""
    with front("chalk_b") as q:
        w = 0.035
        for d in (-0.13, 0.13):
            stroke(q, [(-1.0 + d, 0.35), (-1.02 + d, 1.13)], w, "white")
            stroke(q, [(-1.4, 0.74 + d), (-0.62, 0.76 + d)], w, "white")
        for x, y in ((-1.27, 1.0), (-1.0, 0.74), (-0.74, 0.49)):
            stroke(q, arc(x, y, 0.085, 0, math.tau, 10), w, "home_pink")
        for x, y in ((-1.0, 1.0), (-1.27, 0.48), (-0.74, 1.01)):
            stroke(q, [(x - 0.07, y - 0.07), (x + 0.07, y + 0.07)], w, "home_sky")
            stroke(q, [(x - 0.07, y + 0.07), (x + 0.07, y - 0.07)], w, "home_sky", 1)
        cloud = [*arc(0.0, 1.45, 0.17, math.pi * 1.35, math.pi * 0.55, 6), *arc(0.27, 1.62, 0.24, math.pi * 0.95, math.pi * 0.12, 7), *arc(0.58, 1.45, 0.17, math.pi * 0.45, -math.pi * 0.4, 6)]
        stroke(q, [*cloud, cloud[0]], w, "white")
        stroke(q, [(0.28, 0.75), (0.28, 1.22)], w, "home_sun")
        stroke(q, [(0.16, 1.08), (0.28, 1.23), (0.40, 1.08)], w, "home_sun", 1)
        stroke(q, [(0.0, 0.42), (0.0, 0.68), (0.56, 0.68), (0.56, 0.42), (0.0, 0.42)], w, "white")
        q.quads([(0.1 + 0.09 * k, 0.55, 0.05, 0.05) for k in range(3)], "home_sun", COAT)
        for g in range(2):                                                     # Strichliste
            for k in range(4):
                stroke(q, [(0.95 + g * 0.42 + k * 0.075, 0.6), (0.96 + g * 0.42 + k * 0.075, 0.88)], w * 0.8, "white")
            stroke(q, [(0.90 + g * 0.42, 0.66), (1.24 + g * 0.42, 0.83)], w * 0.8, "white", 1)
        stroke(q, homes_parts_curve([(x, y) for x, y in heart(1.2, 1.3, 0.34)] + [heart(1.2, 1.3, 0.34)[0]], 1), w, "home_pink")


# --- Staumauer (Ebene = schräge Talseite) -------------------------------------------------------------

def _streak(name, w, h, fingers, seed):
    """Wasserspur: oben schmal, unten ausgefranst, in der Mitte dunkler."""
    with front(name) as q:
        rnd = random.Random(seed)
        low = []
        for k in range(fingers):
            x = -w / 2 + w * (k + 0.5) / fingers
            n = h * rnd.uniform(0.72, 1.0)
            low += [(x - w * 0.42 / fingers, -n + 0.35), (x, -n), (x + w * 0.42 / fingers, -n + 0.35)]
            if k + 1 < fingers:
                low.append((x + w * 0.5 / fingers, -n * rnd.uniform(0.62, 0.78)))
        coat(q, [(-w * 0.28, 0.0), (-w * 0.36, -h * 0.35), *low, (w * 0.38, -h * 0.3), (w * 0.28, 0.0)], "tint", 0, 0.08, 2)
        core = [(-w * 0.10, -0.2), (-w * 0.2, -h * 0.4), (-w * 0.12, -h * 0.66), (0.0, -h * 0.55), (w * 0.12, -h * 0.72), (w * 0.17, -h * 0.35), (w * 0.08, -0.2)]
        coat(q, core, "city_joint", 1, 0.06, 2)


def streak_a():
    _streak("streak_a", 0.9, 5.2, 3, 3)


def streak_b():
    _streak("streak_b", 0.55, 3.6, 2, 5)


def streak_c():
    _streak("streak_c", 1.4, 6.6, 4, 7)


def outlet():
    """Überlauf: weites Rohr mit Kragen, Klappe und Gitter."""
    with front("outlet") as q:
        q.turned([(-0.05, 0.78), (0.10, 0.78), (0.16, 0.72), (0.16, 0.5), (-0.05, 0.5)], "land_stone", seg=22)
        q.turned([(0.0, 0.56), (0.42, 0.56), (0.42, 0.48), (0.05, 0.48)], "land_galv", seg=22)
        q.cyl((0, 0, 0.06), 0.49, 0.02, "ink", "z", seg=22, r=0.0)
        for k in range(8):
            a = math.tau * k / 8
            q.cyl((math.cos(a) * 0.66, math.sin(a) * 0.66, 0.17), 0.04, 0.05, "land_galv_dark", "z", seg=6, r=0.0)
        for x in (-0.26, 0.0, 0.26):
            n = math.sqrt(0.49 ** 2 - x * x)
            pole(q, (x, -n, 0.30), (x, n, 0.30), 0.025, "land_galv_dark", 6)
        for x, r in ((-0.16, 0.10), (0.04, 0.14), (0.2, 0.09)):
            puff(q, (x, -0.55, 0.36), r, "od_moss", 1, 0.6)


def gauge():
    """Pegellatte: 6 m, alle 10 cm ein Feld, jeder Meter mit Balken. Zahlen schreibt das Spiel."""
    with front("gauge") as q:
        q.box((0, 3.0, 0.03), (0.72, 6.1, 0.06), "white", 0.012, seg=1)
        q.quads([(-0.19 if k % 2 else -0.06, 0.1 + 0.2 * k, 0.22, 0.2) for k in range(30)], "home_red", 0.066)
        q.quads([(0.0, 1.0 * k + 0.0, 0.66, 0.04) for k in range(1, 6)], "ink", 0.071)
        for y in (0.4, 2.2, 4.0, 5.7):
            for x in (-0.4, 0.4):
                q.box((x, y, 0.02), (0.14, 0.1, 0.04), "land_galv_dark", 0.0)
        coat(q, [(-0.6, -0.9), (-0.55, 0.3), (-0.30, 0.15), (0.0, 0.42), (0.28, 0.2), (0.55, 0.35), (0.62, -0.9)], "od_moss", 0, 0.08, 2)


def dam_ladder():
    """Wartungsleiter mit Rückenschutz, Ursprung unten; oben greift sie über die Brüstung."""
    with front("dam_ladder") as q:
        h = 16.0
        for x in (-0.27, 0.27):
            q.box((x, h / 2, 0.24), (0.05, h, 0.07), "ind_yellow", 0.0)
            up, back = Vector((0, 0.922, 0.387)), Vector((0, 0.387, -0.922))
            a = Vector((x, h - 0.03, 0.24))
            q.tube([a, a + up * 1.5, a + up * 1.62 + back * 0.12, a + up * 1.62 + back * 0.75, a + up * 1.5 + back * 0.87, a + up * 0.2 + back * 0.87], 0.03, "ind_yellow", seg=5)
        for k in range(39):
            q.box((0, 0.3 + 0.4 * k, 0.24), (0.52, 0.035, 0.035), "land_galv", 0.0)
        for k in range(9):
            for x in (-0.27, 0.27):
                q.box((x, 0.8 + 1.8 * k, 0.11), (0.04, 0.06, 0.22), "land_galv_dark", 0.0)
        for k in range(10):                                                    # Bügel
            y = 2.4 + 1.45 * k
            q.tube([(0.30 * math.cos(a) * 1.15, y, 0.24 + 0.62 * math.sin(a)) for a in (math.pi * j / 6 for j in range(7))], 0.022, "ind_yellow", seg=4)
        for a in (0.28, 0.5, 0.72):
            q.box((0.345 * math.cos(math.pi * a), 2.4 + 1.45 * 4.5, 0.24 + 0.62 * math.sin(math.pi * a)), (0.04, 1.45 * 9 + 0.05, 0.02), "ind_yellow", 0.0)


SLOPE = 0.42                  # Talseite der Staumauer: so viel weicht sie je Meter Höhe zurück


def catwalk():
    """Wartungssteg, waagerecht an der Schräge; Ursprung in der Mitte an der Mauer, Höhe der Lauffläche."""
    with front("catwalk") as q:
        w, d = 5.4, 1.15
        q.box((0, -0.05, d / 2 - 0.1), (w, 0.07, d + 0.2), "land_galv", 0.0)
        q.quads_xz([(0, 0.08 + 0.13 * k, w - 0.1, 0.05) for k in range(8)], "land_galv_dark", -0.008)
        for x in (-2.2, 0.0, 2.2):                                             # Konsolen
            q.box((x, -0.16, d / 2 - 0.01), (0.1, 0.16, d - 0.02), "ind_yellow", 0.0)
            q.rod((x, -0.2, d - 0.08), (x, -0.95, 0.95 * SLOPE - 0.05), 0.045, "ind_yellow", seg=6, r=0.0)
        for x in (-2.65, -1.33, 0.0, 1.33, 2.65):
            pole(q, (x, -0.05, d - 0.05), (x, 1.05, d - 0.05), 0.028, "ind_yellow", 6)
        for y in (0.55, 1.05):
            q.box((0, y, d - 0.05), (w - 0.04, 0.05, 0.05), "ind_yellow", 0.0)
            for x in (-2.65, 2.65):
                q.box((x, y, (d - y * SLOPE) / 2 - y * SLOPE / 2), (0.05, 0.05, d + y * SLOPE - 0.1), "ind_yellow", 0.0)
        q.box((0, 0.06, d - 0.02), (w, 0.13, 0.02), "ind_yellow", 0.0)


def leak_crack():
    """Der Riss, mit viel Klebeband geflickt; Ursprung dort, wo es tropft."""
    with front("leak_crack") as q:
        line = [(-0.35, 1.9), (-0.12, 1.5), (-0.30, 1.1), (0.10, 0.7), (-0.05, 0.35), (0.06, 0.0), (0.22, -0.4)]
        stroke(q, line, 0.17, "ink", 0, 0.35)
        stroke(q, [(0.10, 0.7), (0.45, 0.95), (0.60, 1.25)], 0.09, "ink", 0, 0.3)
        stroke(q, [(-0.30, 1.1), (-0.65, 0.95), (-0.8, 0.7)], 0.09, "ink", 0, 0.3)
        for x, y, a, n in ((-0.12, 1.28, 0.62, 1.05), (-0.12, 1.28, -0.5, 1.05), (0.03, 0.52, 0.2, 0.72)):
            with q.placed(Matrix.Translation((x, y, 0.004 * (1 + abs(a) * 3) + 0.012)) @ Matrix.Rotation(a, 4, "Z")) as t:
                t.plate(rect(0, 0, n, 0.2), "tape", 0.0, 0.008)
        q.turned([(0.0, 0.10), (0.06, 0.10), (0.06, 0.05), (0.02, 0.05)], "land_galv", (0.06, 0.0, 0.0), seg=10)
        coat(q, [(-0.12, -0.05), (-0.22, -1.2), (-0.1, -2.1), (0.04, -1.8), (0.16, -2.4), (0.32, -1.2), (0.24, -0.05)], "tint", 1, 0.06, 2)


def bucket():
    """Der Eimer, auf den sich alle verlassen."""
    with front("bucket") as q:
        q.turned([(0.0, 0.0), (0.0, 0.20), (0.46, 0.28), (0.46, 0.255), (0.36, 0.235), (0.36, 0.0)], "home_blue", (0, 0, 0), "y", 18)
        q.cyl((0, 0.375, 0), 0.236, 0.01, "home_water", "y", seg=18, r=0.0)
        q.torus((0, 0.46, 0), 0.272, 0.014, "home_blue", "y", 18, 5)
        q.tube([(0.28 * math.cos(a), 0.44 + 0.05 * math.sin(a), 0.27 * math.sin(a)) for a in (math.pi * k / 8 for k in range(9))], 0.011, "land_galv", seg=5)


def dam_board():
    """Anzeigetafel für den Zähler; die Ziffer sitzt auf einer eigenen Klapptafel."""
    with front("dam_board") as q:
        q.box((0, 0, 0.09), (4.3, 1.75, 0.10), "home_night", 0.05, seg=2)
        for x in (-1.6, 1.6):
            for y in (-0.6, 0.6):
                q.box((x, y, 0.02), (0.16, 0.16, 0.08), "land_galv_dark", 0.0)
        q.box((1.42, 0, 0.155), (1.12, 1.4, 0.05), "white", 0.04, seg=2)
        q.box((1.42, 0, 0.183), (1.12, 0.02, 0.012), "land_galv", 0.0)
        for x in (1.05, 1.79):
            q.torus((x, 0.70, 0.17), 0.06, 0.014, "land_galv", "x", 10, 4)


BUILDERS = [ivy_a, ivy_b, ivy_c, ivy_d, wine, climber, rose_trellis, planter, tuft,
            joint, panel, stones_a, stones_b, stones_c, drain, grate, fountain, wall_bench, wall_lamp, birdhouse,
            mural_rack, mural_blobs, mural_words, ruler, chalk_a, chalk_b,
            streak_a, streak_b, streak_c, outlet, gauge, dam_ladder, catwalk, leak_crack, bucket, dam_board]


def option(name):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else ""


def portraits(folder, size=(560, 440)):
    """Ein Bild je Modell, schräg von vorn vor einem Stück Mauer."""
    scene = lib.STAGE.scene
    cam = bpy.data.objects.new("Vorschau", bpy.data.cameras.new("Vorschau"))
    sun = bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", "SUN"))
    sun.data.energy, sun.data.angle = 3.0, 0.1
    sun.rotation_euler = (lib.G2B @ Vector((0.45, -0.75, 0.8)).to_4d()).to_3d().to_track_quat("-Z", "Y").to_euler()
    world = bpy.data.worlds.new("Vorschau")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.62, 0.56, 0.48, 1), 0.9
    for ob in (cam, sun):
        scene.collection.objects.link(ob)
    scene.world, scene.camera = world, cam
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.view_settings.view_transform = "Standard"
    cam.data.lens = 60
    os.makedirs(folder, exist_ok=True)
    obs = {name: part.object for name, part in lib.PARTS.items()}
    for name, ob in obs.items():
        for other in obs.values():
            other.hide_render = other is not ob
        scene.view_layers[0].update()
        pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        lo, hi = Vector(map(min, zip(*pts))), Vector(map(max, zip(*pts)))
        center, radius = (lo + hi) * 0.5, (hi - lo).length * 0.5
        to = (lib.G2B @ Vector((-0.38, 0.16, -0.95)).to_4d()).to_3d().normalized()
        cam.location = center + to * radius * 3.7
        cam.rotation_euler = (-to).to_track_quat("-Z", "Y").to_euler()
        cam.data.clip_start, cam.data.clip_end = radius * 0.02, radius * 20.0
        scene.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True, scene=scene.name)


stage = lib.Stage("SWF_Walls", "walls.glb", "Walls")
only = [n for n in option("--only").split(",") if n]
for build in BUILDERS:
    if not only or build.__name__ in only:
        build()
tech.shelve()
if only:                                                                       # Probe: nur ansehen, nichts exportieren
    portraits(option("--preview"))
else:
    out = option("--preview")
    if out:
        sys.argv.remove("--preview")
    result = stage.finish()
    for name, count in result["tris"].items():
        print("TRIS %5d %s" % (count, name))
    print("WALLS", {k: v for k, v in result.items() if k not in ("parts", "tris")}, len(result["tris"]))
    if out:
        portraits(out)
