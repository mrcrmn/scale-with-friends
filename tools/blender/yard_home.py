"""Modelle für den Hof der Garage und den Garten hinter Nr. 42. Siehe build_yard.py."""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
from homes_garden import cloth, pegs, pot, sock
from homes_parts import LEAF, LEAF_DARK, SOIL, bloom, board, curve, deck, leaf, pole, puff, ring, rosette, stone
from homes_play import board_rod
from swf_house import wall_lamp
from swf_lib import X, Y, Z
from tech_parts import Model, circle, rect
from yard_parts import grid, helix, wires


def at(x=0.0, y=0.0, z=0.0, yaw=0.0, pitch=0.0, roll=0.0):
    """Lage einer Unterbaugruppe: erst kippen, dann drehen, dann verschieben (Grad)."""
    return (Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(yaw), 4, "Y")
            @ Matrix.Rotation(math.radians(pitch), 4, "X") @ Matrix.Rotation(math.radians(roll), 4, "Z"))


def pane(p, quads, mat="home_glass"):
    """Scheiben, von beiden Seiten sichtbar."""
    bm = bmesh.new()
    for q in quads:
        bm.faces.new([bm.verts.new(v) for v in q])
        bm.faces.new([bm.verts.new(v) for v in reversed(q)])
    return p.merge(bm, mat)


def sheet(p, rows, mat, t=0.012):
    """Plane aus Punktreihen: doppelte Haut mit Dicke t entlang der Flächennormalen."""
    rows = [[Vector(v) for v in r] for r in rows]
    n, m = len(rows), len(rows[0])
    bm = bmesh.new()
    skins = []
    for side in (1, -1):
        grid_ = []
        for i in range(n):
            line = []
            for j in range(m):
                du = rows[i][min(j + 1, m - 1)] - rows[i][max(j - 1, 0)]
                dv = rows[min(i + 1, n - 1)][j] - rows[max(i - 1, 0)][j]
                line.append(bm.verts.new(rows[i][j] + dv.cross(du).normalized() * t * 0.5 * side))
            grid_.append(line)
        skins.append(grid_)
    for s, g in enumerate(skins):
        for i in range(n - 1):
            for j in range(m - 1):
                q = (g[i][j], g[i][j + 1], g[i + 1][j + 1], g[i + 1][j])
                bm.faces.new(q if s else tuple(reversed(q)))
    edge = [(0, j) for j in range(m)] + [(i, m - 1) for i in range(1, n)] + [(n - 1, j) for j in range(m - 2, -1, -1)] + [(i, 0) for i in range(n - 2, 0, -1)]
    a, b = skins
    for (i, j), (k, l) in zip(edge, edge[1:] + edge[:1]):
        bm.faces.new((a[i][j], a[k][l], b[k][l], b[i][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return p.merge(bm, mat)


def bucket(p, c, r, h, mat, fill="home_water"):
    """Eimer mit Henkel und Wasser."""
    c = Vector(c)
    p.turned([(0.0, 0.0), (0.0, r * 0.78), (h, r), (h + 0.012, r * 1.06), (h + 0.012, r * 0.94), (h * 0.72, r * 0.88), (h * 0.72, 0.0)], mat, c, "y", 18)
    p.cyl(c + Vector((0, h * 0.78, 0)), r * 0.885, 0.012, fill, "y", seg=16, r=0.0)
    p.tube(curve([c + Vector((-r * 1.02, h * 0.94, 0)), c + Vector((-r * 0.9, h * 0.72, -r * 0.8)), c + Vector((0, h * 0.60, -r * 1.12)),
                  c + Vector((r * 0.9, h * 0.72, -r * 0.8)), c + Vector((r * 1.02, h * 0.94, 0))], 3), 0.007, "steel", seg=5)


def fan_front(q, x, y, r, frame="tint_dark", blades=5):
    """Lüftergitter auf einer Fläche: Öffnung, Rad und Ringe davor."""
    q.cyl((x, y, 0.004), r, 0.008, "ink", "z", seg=22, r=0.0)
    with q.placed(Matrix.Translation((x, y, 0.010))) as f:
        f.rotor(r * 0.86, r * 0.24, blades, "tint_light", "steel", 0.0, 0.010)
    for k in (1.0, 0.68, 0.38):
        q.torus((x, y, 0.030), r * k, 0.006 if k < 1.0 else 0.012, frame, "z", 20, 5)
    wires(q, [((x - r * math.cos(a), y - r * math.sin(a), 0.030), (x + r * math.cos(a), y + r * math.sin(a), 0.030)) for a in (0.4, 1.45, 2.5)], 0.005, frame)


def tower(p, w=0.19, h=0.42, d=0.40, mat="cream", side=True):
    """Ausgeschlachteter Rechner, linke Seite offen."""
    board(p, (0, h / 2, d / 2 - 0.01), (w, h, 0.02), mat, 0.006)
    board(p, (0, h / 2, -d / 2 + 0.02), (w, h, 0.04), mat, 0.010)
    for y in (0.008, h - 0.008):
        board(p, (0, y, 0), (w, 0.016, d - 0.03), mat, 0.0)
    board(p, (w / 2 - 0.006, h / 2, 0), (0.012, h - 0.02, d - 0.03), mat, 0.0)
    if side:
        board(p, (w / 2 - 0.018, h * 0.48, 0.03), (0.010, h * 0.72, d * 0.66), "pcb", 0.0)
        board(p, (w / 2 - 0.05, h * 0.62, 0.05), (0.055, 0.07, 0.07), "steel", 0.004)
        board(p, (w / 2 - 0.07, h * 0.34, 0.05), (0.09, 0.018, 0.22), "dark", 0.004)
    with p.on("-z", (0, 0, -d / 2)) as q:
        for k in range(2):
            q.box((0, h * 0.84 - k * 0.055, 0.003), (w * 0.78, 0.040, 0.010), "trim", 0.003, seg=1)
            q.box((w * 0.26, h * 0.82 - k * 0.055, 0.009), (0.022, 0.008, 0.006), "engine", 0.0)
        q.cyl((0, h * 0.42, 0.004), 0.016, 0.012, "steel", "z", seg=10, r=0.0)
        q.box((w * 0.22, h * 0.42, 0.003), (0.012, 0.012, 0.008), "blink", 0.0)
        for k in range(4):
            q.box((0, h * 0.12 + k * 0.022, 0.002), (w * 0.6, 0.008, 0.008), "dark", 0.0)


# --- Rechte Garagenwand ------------------------------------------------------------------------

def ac_bucket():
    """Klimagerät auf Winkeln, Eimer darunter: der Schlauch endet knapp darüber. 1,0 × 0,5 × 1,95."""
    p = Model("ac_bucket")
    w, h, d, y, z = 0.92, 0.64, 0.32, 1.60, -0.27
    for s in (-1, 1):                                                          # Winkel
        x = s * 0.30
        board(p, (x, 1.14, -0.012), (0.045, 0.42, 0.024), "steel", 0.0)
        board(p, (x, 1.262, -0.235), (0.045, 0.026, 0.45), "steel", 0.0)
        pole(p, (x, 0.98, -0.02), (x, 1.25, -0.36), 0.011, "steel", 6)
        board(p, (x, 1.2775, z), (0.07, 0.006, 0.22), "ink", 0.0)
    p.box((0, y, z), (w, h, d), "tint", 0.035, seg=3)
    board(p, (0, y - h / 2 + 0.035, z), (w + 0.014, 0.05, d + 0.014), "tint_dark", 0.008)
    with p.on("-z", (0, y, z - d / 2)) as q:
        fan_front(q, 0.14, 0.02, 0.235)
        for k in range(7):
            q.box((-0.335, 0.20 - k * 0.055, 0.003), (0.13, 0.018, 0.012), "tint_dark", 0.0)
        q.box((-0.335, -0.215, 0.003), (0.13, 0.05, 0.010), "white", 0.004, seg=1)
        q.box((-0.375, -0.215, 0.009), (0.018, 0.018, 0.008), "led", 0.0)
    for k in range(6):                                                         # Lamellen an der Seite
        board(p, (w / 2 + 0.003, y + 0.17 - k * 0.055, z), (0.012, 0.018, 0.22), "tint_dark", 0.0)
    # Leitungen in die Wand, mit Klebeband umwickelt
    pts = curve([(-w / 2 + 0.02, y - 0.10, z + 0.02), (-w / 2 - 0.10, y - 0.10, z + 0.02), (-w / 2 - 0.15, y + 0.04, z + 0.10), (-w / 2 - 0.14, y + 0.16, -0.06), (-w / 2 - 0.14, y + 0.17, 0.02)], 4)
    p.tube(pts, 0.032, "white", seg=8)
    for k in (5, 8, 11):
        p.tube([pts[k].lerp(pts[k + 1], 0.0), pts[k].lerp(pts[k + 1], 0.8)], 0.036, "tape", seg=8)
    p.cyl((-w / 2 - 0.14, y + 0.17, -0.008), 0.065, 0.016, "steel", "z", seg=14, r=0.004)
    # Ablauf und Eimer
    p.tube(curve([(0.20, y - h / 2 + 0.02, z), (0.20, 1.08, z), (0.24, 0.80, z - 0.03), (0.18, 0.55, z), (0.20, 0.40, z)], 4), 0.013, "gas_hose", seg=6)
    puff(p, (0.20, 0.355, z), 0.012, "home_water", 1, 1.5)
    bucket(p, (0.20, 0.0, z - 0.01), 0.155, 0.27, "home_red")
    # Zettel am Gehäuse
    with p.placed(at(0.335, y - 0.02, z - d / 2 - 0.022, roll=4)) as q:
        board(q, (0, 0, 0), (0.24, 0.17, 0.006), "note", 0.0)
        board(q, (0, 0.082, -0.005), (0.09, 0.035, 0.006), "tape", 0.0)
    p.build(40)


def ladder_hooks():
    """Leiter quer an zwei Haken, darunter Gartenschlauch auf der Halterung mit Wasserhahn. 2,6 × 0,3 × 2,45."""
    p = Model("ladder_hooks")
    lo, hi, z = 2.06, 2.40, -0.125
    for y in (lo, hi):
        board(p, (0, y, z), (2.56, 0.062, 0.030), "chrome", 0.008)
        for s in (-1, 1):
            board(p, (s * 1.285, y, z), (0.03, 0.074, 0.040), "home_orange", 0.008)
    for k in range(9):
        x = -1.12 + k * 0.28
        pole(p, (x, lo, z), (x, hi, z), 0.015, "chrome", 8)
    for s in (-1, 1):                                                          # Haken
        x = s * 0.72
        board(p, (x, 2.19, -0.010), (0.07, 0.42, 0.020), "ink", 0.0)
        p.tube(curve([(x, 2.015, -0.01), (x, 2.010, -0.10), (x, 2.012, -0.165), (x, 2.045, -0.195), (x, 2.11, -0.20)], 3), 0.014, "ink", seg=6)
        p.cyl((x, 2.115, -0.20), 0.020, 0.03, "home_red", "y", seg=8, r=0.0)
    # Warndreieck: ein rotes Fähnchen am überstehenden Ende
    board(p, (-1.27, 1.90, z - 0.022), (0.13, 0.24, 0.006), "home_red", 0.0, (0, 0, 0.12))
    # Schlauch
    hx, hy = 0.72, 1.22
    board(p, (hx, hy + 0.05, -0.012), (0.22, 0.30, 0.024), "home_leaf_dark", 0.010)
    p.cyl((hx, hy, -0.10), 0.135, 0.18, "home_leaf_dark", "z", seg=16, r=0.0)
    p.cyl((hx, hy, -0.200), 0.175, 0.022, "home_leaf_dark", "z", seg=18, r=0.006)
    for k, (r, dz) in enumerate(((0.172, -0.100), (0.165, -0.145), (0.215, -0.075), (0.222, -0.122), (0.262, -0.098))):
        p.torus((hx, hy - 0.02 * (r > 0.2) - 0.02 * (r > 0.24), dz), r, 0.021, "home_salad", "z", 22, 6)
    p.tube(curve([(hx - 0.255, hy - 0.10, -0.10), (hx - 0.27, 0.80, -0.11), (hx - 0.20, 0.42, -0.13), (hx - 0.02, 0.33, -0.15), (hx + 0.10, 0.50, -0.15), (hx + 0.11, 0.62, -0.13)], 4), 0.021, "home_salad", seg=7)
    p.cyl((hx + 0.11, 0.655, -0.13), 0.026, 0.07, "home_sun", "y", seg=10, r=0.004)
    # Hahn
    tx = hx + 0.11
    p.cyl((tx, 0.80, -0.008), 0.045, 0.016, "chrome", "z", seg=12, r=0.0)
    p.tube([(tx, 0.80, 0.0), (tx, 0.80, -0.10), (tx, 0.785, -0.125), (tx, 0.75, -0.13), (tx, 0.69, -0.13)], 0.017, "gpu_brass", seg=8)
    p.cyl((tx, 0.845, -0.085), 0.010, 0.06, "gpu_brass", "y", seg=6, r=0.0)
    board(p, (tx, 0.880, -0.085), (0.09, 0.016, 0.024), "home_blue", 0.006)
    p.build(40)


def scrap_shelf():
    """Schwerlastregal mit ausgeschlachteten Rechnern, halb unter einer blauen Plane. 2,0 × 0,65 × 2,0."""
    p = Model("scrap_shelf")
    w, d, h, z = 1.84, 0.46, 1.78, -0.30
    for sx in (-1, 1):
        for sz in (-1, 1):
            board(p, (sx * w / 2, h / 2, z + sz * d / 2), (0.045, h, 0.045), "ind_blue", 0.006)
            board(p, (sx * w / 2, 0.008, z + sz * d / 2), (0.09, 0.016, 0.09), "steel", 0.0)
    shelves = (0.16, 0.70, 1.22, 1.75)
    for y in shelves:
        for s in (-1, 1):
            board(p, (0, y - 0.035, z + s * d / 2), (w - 0.05, 0.05, 0.030), "ind_orange", 0.005)
        board(p, (0, y, z), (w - 0.05, 0.022, d - 0.035), "wood", 0.0)
    top = [y + 0.011 for y in shelves]
    # Unten: Türme, einer offen
    for x, yaw, m, hh in ((0.70, 6, "cream", 0.42), (0.45, -4, "sig_grey", 0.38), (0.20, 14, "cream", 0.44)):
        with p.placed(at(x, top[0], z - 0.01, yaw)) as q:
            tower(q, 0.185, hh, 0.38, m)
    with p.placed(at(-0.36, top[0] + 0.095, z - 0.02, 8, 0, 90)) as q:         # liegt auf der Seite
        tower(q, 0.185, 0.44, 0.38, "lining")
    with p.placed(at(-0.31, top[0] + 0.19, z - 0.02, -6)) as q:
        board(q, (-0.17, 0.028, 0), (0.42, 0.055, 0.30), "dark", 0.008)
        with q.on("-z", (-0.17, 0.028, -0.15)) as f:
            f.quads([(-0.15 + k * 0.05, 0, 0.03, 0.03) for k in range(5)], "ink", 0.004)
    # Mitte: Röhrenmonitor, Lüfterkiste, Netzteil
    with p.placed(at(0.52, top[1], z, -10)) as q:
        q.box((0, 0.21, -0.10), (0.42, 0.36, 0.14), "cream", 0.030)
        q.loft([[(-0.18, 0.05, -0.04), (0.18, 0.05, -0.04), (0.18, 0.37, -0.04), (-0.18, 0.37, -0.04)],
                [(-0.10, 0.10, 0.19), (0.10, 0.10, 0.19), (0.10, 0.30, 0.19), (-0.10, 0.30, 0.19)]], "cream")
        q.cyl((0, 0.018, -0.03), 0.13, 0.036, "cream", "y", seg=14, r=0.006)
        with q.on("-z", (0, 0.215, -0.17)) as f:
            f.box((0, 0.01, 0.002), (0.33, 0.27, 0.012), "home_night", 0.012, seg=2)
            f.ink([(-0.13, 0.12), (-0.05, 0.12), (-0.12, 0.02)], "home_sky", 15)
            for a, b in (((-0.05, 0.02), (0.05, -0.08)), ((-0.05, -0.08), (0.05, 0.02))):   # der Bildschirm ist hin
                f.rod((*a, 0.0095), (*b, 0.0095), 0.008, "tape", seg=4, r=0.0)
    for k, (x, m) in enumerate(((0.10, "dark"), (-0.10, "steel"), (-0.30, "dark"))):
        with p.placed(at(x, top[1], z - 0.04 + 0.03 * k, 5 - k * 6)) as q:
            q.box((0, 0.07, 0), (0.15, 0.14, 0.24), m, 0.008, seg=1)
            with q.on("-z", (0, 0.07, -0.12)) as f:
                f.cyl((0, 0, 0.003), 0.055, 0.008, "ink", "z", seg=14, r=0.0)
                f.rotor(0.05, 0.016, 5, "engine", "steel", 0.008, 0.013)
    board(p, (-0.62, top[1] + 0.13, z), (0.40, 0.26, 0.32), "card", 0.006)
    board(p, (-0.62, top[1] + 0.262, z), (0.06, 0.006, 0.322), "tape", 0.0)
    # Oben: Platinen hochkant, Tastaturen, ein Kabelknäuel hängt über den Rand
    for k in range(7):
        with p.placed(at(0.76 - k * 0.055, top[2], z, 0, 0, -6 + (k * 5) % 9)) as q:
            board(q, (0, 0.14, 0), (0.010, 0.27, 0.30), "pcb" if k % 3 else "ind_blue", 0.0)
            board(q, (0.014, 0.17, 0.03), (0.022, 0.07, 0.07), "steel", 0.0)
            board(q, (0.012, 0.07, -0.05), (0.018, 0.03, 0.14), "dark", 0.0)
    for k in range(3):
        with p.placed(at(0.08, top[2] + 0.018 + k * 0.034, z + 0.01 * k, 8 - k * 9)) as q:
            board(q, (0, 0, 0), (0.44, 0.030, 0.16), ("cream", "dark", "sig_grey")[k], 0.006)
            if k == 2:
                q.quads_xz([(-0.18 + a * 0.036, -0.05 + b * 0.033, 0.028, 0.025) for a in range(11) for b in range(4)], "white", 0.0195)
    rnd = random.Random(4)
    for k in range(4):                                                         # Kabel
        x = -0.30 - k * 0.07
        p.tube(curve([(x, top[2] + 0.03, z + 0.05), (x + 0.03, top[2] + 0.07, z - 0.14), (x - 0.02, top[2] + 0.02, z - 0.262), (x + 0.01, top[2] - 0.12, z - 0.268), (x + rnd.uniform(-0.05, 0.05), top[2] - 0.22 - 0.07 * (k % 3), z - 0.262)], 3),
               0.009, ("ink", "home_sky", "home_orange", "ink")[k], seg=5)
    # Plane: liegt oben auf und hängt rechts vorn herunter (Betrachter sieht links die Rechner)
    rows = []
    path = ((0.245, 1.42), (0.262, 1.70), (0.235, 1.790), (0.0, 1.800), (-0.235, 1.795), (-0.282, 1.73), (-0.300, 1.45), (-0.305, 1.05), (-0.330, 0.62), (-0.335, 0.34))
    for i, (dz, y) in enumerate(path):
        row = []
        for j in range(17):
            t = j / 16
            x = -0.995 + 1.99 * t
            hang = max(0, i - 5)
            lift = min(1.0, max(0.0, t - 0.22) * 1.75) if hang else 0.0         # die Kante steigt zur offenen Seite
            yy = min(1.73 - 0.012 * hang, y + lift * (1.70 - y)) if hang else y
            fold = math.sin(j * 1.9 + i * 0.25) * 0.040 * min(1.0, hang * 0.4)
            row.append((x, yy + math.sin(j * 0.9) * 0.006, z + dz - abs(fold) - 0.012 * hang))
        rows.append(row)
    sheet(p, rows, "gar_tarp", 0.014)
    board(p, (0.30, 1.875, z), (0.24, 0.10, 0.20), "home_stone", 0.02)           # Stein und Rechner halten sie fest
    with p.placed(at(-0.42, 1.812, z + 0.02, 12)) as q:
        board(q, (0, 0.04, 0), (0.42, 0.08, 0.30), "sig_grey", 0.008)
        with q.on("-z", (0, 0.04, -0.15)) as f:
            f.quads([(-0.16 + k * 0.035, 0, 0.022, 0.045) for k in range(6)], "ink", 0.004)
            f.box((0.15, 0, 0.003), (0.012, 0.012, 0.008), "home_red", 0.0)
    p.build(40)


# --- Garagenrückwand -------------------------------------------------------------------------------

def rain_barrel():
    """Regentonne am eigenen Fallrohr, Pumpe und zwei Schläuche durch die Wand. 1,2 × 0,85 × 2,8."""
    p = Model("rain_barrel")
    z, r, y0, y1 = -0.44, 0.31, 0.20, 1.12
    for dx in (-0.19, 0.19):                                                   # Steine
        board(p, (dx, 0.10, z), (0.20, 0.20, 0.50), "home_stone", 0.018)
    prof = [(0.0, 0.0), (0.0, r * 0.88), (0.02, r * 0.93), (0.30, r), (0.33, r * 1.035), (0.36, r), (0.58, r), (0.61, r * 1.035), (0.64, r), (0.90, r * 0.93), (0.92, r * 0.88), (0.92, 0.0)]
    p.turned(prof, "home_blue", (0, y0, z), "y", 24)
    p.turned([(0.0, 0.0), (0.0, r * 0.95), (0.035, r * 0.95), (0.05, r * 0.86), (0.05, 0.0)], "ink", (0, y1 - 0.004, z), "y", 24)
    # Fallrohr vom Dachrand
    px = 0.0
    pts = curve([(px, 2.80, -0.115), (px, 1.75, -0.115), (px, 1.55, -0.13), (px, 1.38, -0.34), (px, 1.28, z), (px, 1.12, z)], 4)
    p.tube(pts, 0.048, "land_galv", seg=10)
    for y in (2.35, 1.80):
        p.cyl((px, y, -0.115), 0.056, 0.035, "land_galv_dark", "y", seg=12, r=0.0)
        board(p, (px, y, -0.035), (0.05, 0.03, 0.07), "land_galv_dark", 0.0)
    # Pumpe auf dem Deckel mit Ventilator und LED
    with p.placed(at(-0.165, y1 + 0.045, z - 0.03, 12)) as q:
        q.box((0, 0.055, 0), (0.15, 0.11, 0.17), "home_orange", 0.014)
        with q.on("-z", (0, 0.055, -0.085)) as f:
            f.cyl((-0.02, 0, 0.003), 0.036, 0.008, "ink", "z", seg=12, r=0.0)
            f.rotor(0.032, 0.010, 5, "white", "steel", 0.008, 0.012)
            f.box((0.052, 0.03, 0.003), (0.014, 0.014, 0.008), "led", 0.0)
    # Schläuche: kalt hin, warm zurück
    for x0, x1, y, mat in ((-0.20, -0.50, 0.86, "ai_hose_cold"), (-0.13, -0.50, 0.66, "ai_hose_warm")):
        start = (x0 - 0.03, y1 + 0.10, z + 0.05)
        p.tube(curve([start, (x0 - 0.12, y1 + 0.16, z + 0.10), (x1 + 0.05, y + 0.28, -0.20), (x1, y + 0.05, -0.12), (x1, y, -0.05), (x1, y, 0.02)], 4), 0.022, mat, seg=8)
        p.cyl((x1, y, -0.008), 0.045, 0.016, "steel", "z", seg=12, r=0.0)
        p.cyl((x1, y, -0.028), 0.030, 0.024, "chrome", "z", seg=10, r=0.0)
    # Hahn und Gießkanne wären zu viel: nur der Hahn
    p.rod((0, 0.42, z - r + 0.02), (0, 0.42, z - r - 0.07), 0.014, "gpu_brass", seg=8, r=0.0)
    p.rod((0, 0.425, z - r - 0.06), (0, 0.36, z - r - 0.06), 0.012, "gpu_brass", seg=8, r=0.0)
    board(p, (0, 0.455, z - r - 0.045), (0.06, 0.012, 0.016), "home_red", 0.0)
    # Schild, mit Draht um die Tonne gebunden
    with p.placed(at(0, 0.76, z - r - 0.030, 0, 0, -3)) as q:
        board(q, (0, 0, 0), (0.50, 0.24, 0.018), "white", 0.006)
        for s in (-1, 1):
            q.cyl((s * 0.22, 0.09, -0.012), 0.010, 0.008, "steel", "z", seg=8, r=0.0)
    p.build(40)


def heat_house():
    """Anlehngewächshaus, beheizt mit der Abluft der Garage. 1,8 × 0,75 × 2,2."""
    p = Model("heat_house")
    w, d, back, front = 0.88, 0.70, 1.36, 0.98
    for s in (-1, 1):
        board(p, (s * (w - 0.02), 0.10, -d / 2), (0.05, 0.20, d), "home_timber", 0.008)
    board(p, (0, 0.10, -d + 0.02), (2 * w + 0.01, 0.20, 0.05), "home_timber", 0.008)
    deck(p, rect(0, -d / 2 + 0.01, 2 * w - 0.09, d - 0.07), 0.0, 0.15, SOIL)

    def bar(a, b, t=0.034):
        board_rod(p, a, b, t, t, "white")
    for x in (-w, 0.0, w):
        bar((x, 0.19, -d), (x, front, -d))
        bar((x, 0.19, -0.02), (x, back, -0.02))
        bar((x, front, -d), (x, back, -0.02))
    for y, z in ((0.215, -d), (front, -d), (back, -0.02)):
        bar((-w, y, z), (w, y, z), 0.040)
    for s in (-1, 1):
        bar((s * w, 0.215, -d), (s * w, 0.215, -0.02))
    pane(p, [[(-w, 0.21, -d), (w, 0.21, -d), (w, front, -d), (-w, front, -d)], [(-w, front, -d), (w, front, -d), (w, back, -0.02), (-w, back, -0.02)]]
         + [[(s * w, 0.21, -d), (s * w, 0.21, -0.02), (s * w, back, -0.02), (s * w, front, -d)] for s in (-1, 1)])
    rnd = random.Random(3)
    for i, x in enumerate((-0.62, -0.22, 0.20, 0.62)):                         # Tomaten, prächtig dank Inferenz
        zc, tall = -0.36 + 0.04 * (i % 2), 0.98 - 0.06 * (i % 2)
        pole(p, (x, 0.12, zc), (x, tall + 0.06, zc), 0.009, "wood", 5)
        for k in range(9):
            a, y = k * 2.3 + i, 0.24 + k * (tall - 0.24) / 9
            reach = 0.19 * (1.0 - 0.4 * k / 9)
            tip = Vector((x + math.cos(a) * reach, y + 0.03, zc + math.sin(a) * reach))
            leaf(p, (x, y, zc), tip, 0.13, LEAF if k % 2 else LEAF_DARK, 0.25)
        for k in range(6):
            a, y = k * 2.3 + i + 1.1, 0.30 + k * 0.105
            puff(p, (x + math.cos(a) * 0.10, y, zc + math.sin(a) * 0.10), rnd.uniform(0.040, 0.055), "home_red" if (k + i) % 4 else "home_orange", 2, 0.9)
    # Abluftschlauch aus der Wand durch das Glas
    x, y = 0.46, 1.98
    p.box((x, y, -0.015), (0.34, 0.34, 0.030), "enclosure", 0.010, seg=1)
    pts = curve([(x, y, -0.02), (x, y, -0.16), (x - 0.03, y - 0.10, -0.33), (x - 0.06, y - 0.36, -0.42), (x - 0.06, 1.10, -0.40)], 5)
    rings = [(p0.lerp(p1, t), (p1 - p0).normalized()) for p0, p1 in zip(pts, pts[1:]) for t in (0.0, 0.5)]
    skin = []
    for k, (c, n) in enumerate(rings):
        u = Vector(X)
        v = n.cross(u).normalized()
        rr = 0.112 if k % 2 else 0.092
        skin.append([c + (u * math.cos(math.tau * j / 14) + v * math.sin(math.tau * j / 14)) * rr for j in range(14)])
    p.loft(skin, "ind_zinc")
    p.torus((x, y, -0.036), 0.115, 0.014, "tape", "z", 16, 5)
    # Schild an der Vorderkante
    with p.placed(at(-0.30, 0.36, -d - 0.030, 0, 0, 2)) as q:
        board(q, (0, 0, 0), (0.78, 0.17, 0.018), "wood", 0.006)
        for s in (-1, 1):
            q.cyl((s * 0.34, 0, -0.011), 0.010, 0.008, "steel", "z", seg=8, r=0.0)
    p.build(40)


# --- Garten ----------------------------------------------------------------------------------------

def server_shed():
    """Geräteschuppen, umgewidmet zum Serverraum: Tür steht offen, innen blinkt ein Rack. 2,3 × 1,9 × 2,5."""
    p = Model("server_shed")
    w, d, hf, hb = 1.08, 0.86, 2.36, 2.02                                      # halbe Maße, Traufen vorn und hinten
    door, dh, dx = 0.42, 1.82, 0.30                                            # halbe Türbreite, Höhe, Mitte
    for sx in (-1, 0, 1):                                                      # Lagerhölzer
        board(p, (sx * (w - 0.10), 0.04, 0), (0.12, 0.08, 2 * d), "land_plank_dark", 0.0)
    board(p, (0, 0.095, 0), (2 * w, 0.03, 2 * d), "land_plank_dark", 0.0)
    y0 = 0.11
    rnd = random.Random(8)

    def planks(a, b, height, put, holes=()):
        """Senkrechte Bretter von a bis b; put(x, y, breite, höhe, vor) setzt eins."""
        n = max(1, round((b - a) / 0.18))
        step = (b - a) / n
        for k in range(n):
            x = a + step * (k + 0.5)
            put(x, y0, step, height(x) - y0, 0.004 * rnd.random())          # stoßen an, die Fase macht die Fuge
    front = -d
    mat = "tint"

    def on_front(x, y, bw, h, out):
        board(p, (x, y + h / 2, front - out), (bw, h, 0.030), mat, 0.004)
    planks(-w, dx - door, lambda x: hf, on_front)
    planks(dx + door, w, lambda x: hf, on_front)
    board(p, (dx, (y0 + dh + hf) / 2, front), (2 * door, hf - y0 - dh, 0.030), mat, 0.004)
    planks(-w, w, lambda x: hb, lambda x, y, bw, h, out: board(p, (x, y + h / 2, d + out), (bw, h, 0.030), mat, 0.004))
    for s in (-1, 1):
        planks(-d + 0.02, d - 0.02, lambda z: hf + (hb - hf) * (z + d) / (2 * d) - 0.02,
               lambda z, y, bw, h, out, s=s: board(p, (s * (w + out), y + h / 2, z), (0.030, h, bw), mat, 0.004))
        for z, h in ((-d, hf), (d, hb)):                                       # Eckleisten
            board(p, (s * (w + 0.004), (y0 + h) / 2 + 0.004, z + (-0.004 if z < 0 else 0.004)), (0.09, h - y0 + 0.008, 0.09), "white", 0.008)
    # Innen dunkel, damit die LEDs wirken
    board(p, (0, 1.0, d - 0.024), (2 * w - 0.06, 1.80, 0.008), "ink", 0.0)
    # Dach: Wellblech mit Überstand
    slope = math.atan2(hf - hb, 2 * d)
    with p.placed(Matrix.Translation((0, (hf + hb) / 2 + 0.05, 0)) @ Matrix.Rotation(slope, 4, "X")) as q:
        board(q, (0, -0.005, 0), (2 * w + 0.22, 0.05, 2 * d + 0.30), "land_plank_dark", 0.006)
        n = 40
        half, long = w + 0.15, d + 0.20
        prof = [(-half + 2 * half * k / n, 0.045 + 0.016 * math.cos(math.pi * k)) for k in range(n + 1)]
        ringed = prof + [(x, y - 0.012) for x, y in reversed(prof)]
        q.loft([[(x, y, z) for x, y in ringed] for z in (-long, long)], "land_galv")
        board(q, (-0.35, 0.10, 0.25), (0.20, 0.10, 0.12), "home_rust", 0.012)   # Ziegel gegen den Wind
        board(q, (0.62, 0.10, -0.30), (0.20, 0.10, 0.12), "home_rust", 0.012, (0, 0.5, 0))
    # Zarge und offene Tür mit Lüfter statt Herz
    for s in (-1, 1):
        board(p, (dx + s * (door + 0.02), (y0 + dh) / 2 + y0 / 2, front - 0.024), (0.07, dh, 0.030), "white", 0.006)
    board(p, (dx, y0 + dh + 0.02, front - 0.024), (2 * door + 0.13, 0.07, 0.034), "white", 0.006)
    with p.placed(Matrix.Translation((dx + door - 0.01, y0 + 0.01, front - 0.05)) @ Matrix.Rotation(math.radians(62), 4, "Y")) as q:
        n = 5
        for k in range(n):
            board(q, ((k + 0.5) * 0.162, 0.89, 0), (0.156, 1.76, 0.026), mat, 0.004)
        for y in (0.28, 1.50):
            board(q, (0.405, y, 0.022), (0.78, 0.10, 0.022), "white", 0.005)
            board(q, (0.405, y, -0.022), (0.78, 0.10, 0.022), "white", 0.005)
        board_rod(q, (0.08, 0.32, 0.022), (0.73, 1.46, 0.022), 0.09, 0.018, "white")
        board(q, (0.74, 0.90, -0.030), (0.05, 0.16, 0.030), "ink", 0.006)
        q.cyl((0.74, 0.90, 0.030), 0.020, 0.05, "ink", "z", seg=8, r=0.0)
    # Rack innen
    with p.placed(at(dx, y0, -0.18)) as q:
        for sx in (-1, 1):
            for z in (-0.28, 0.28):
                board(q, (sx * 0.31, 0.83, z), (0.05, 1.66, 0.05), "rack_dark", 0.0)
        for y in (0.03, 1.66):
            board(q, (0, y, 0), (0.67, 0.05, 0.62), "rack_dark", 0.0)
        y = 0.10
        for k, (u, m) in enumerate(((4, "steel"), (2, "dark"), (2, "engine"), (1, "dark"), (4, "steel"), (2, "dark"), (2, "engine"), (2, "steel"), (1, "dark"), (2, "engine"))):
            h = u * 0.066
            q.box((0, y + h / 2, -0.015), (0.57, h - 0.010, 0.54), m, 0.0)
            with q.on("-z", (0, y + h / 2, -0.285)) as f:
                f.quads([(-0.10 + j * 0.040, 0, 0.026, h * 0.62) for j in range(9)], "ink", 0.004)
                for j in range(2 + k % 2):
                    f.box((-0.25 + j * 0.030, 0.0, 0.004), (0.016, 0.016, 0.010), "led" if (k + j) % 4 else "blink", 0.0)
            y += h
        rnd2 = random.Random(2)
        for k in range(5):                                                     # Kabelsalat davor
            a, b = rnd2.uniform(0.3, 1.5), rnd2.uniform(0.2, 1.3)
            q.tube(curve([(0.26, a, -0.28), (0.29 - 0.02 * k, (a + b) / 2, -0.35), (0.24, b, -0.28)], 4), 0.009, ("home_sky", "home_orange", "home_sun", "home_sky", "home_pink")[k], seg=5)
    # Fenster mit Kastenlüfter
    with p.on("-z", (-0.60, 1.24, front - 0.018)) as q:
        q.box((0, 0, 0.006), (0.62, 0.62, 0.030), "white", 0.008)
        q.box((0, 0, 0.020), (0.52, 0.52, 0.030), "tint_dark", 0.020)
        with q.placed(Matrix.Translation((0, 0, 0.036))) as f:
            fan_front(f, 0, 0, 0.225, "white", 5)
    # Schiefes Schild an einer Kette, Lampe darüber
    with p.placed(at(0.24, 2.13, front - 0.056, 0, 0, 5)) as q:
        board(q, (0, 0, 0), (1.06, 0.24, 0.026), "home_sun", 0.010)
        board(q, (0, 0, 0.004), (1.12, 0.30, 0.020), "ink", 0.010)
        q.cyl((-0.49, 0, -0.016), 0.014, 0.012, "steel", "z", seg=8, r=0.0)
        q.cyl((0.49, 0, -0.016), 0.014, 0.012, "steel", "z", seg=8, r=0.0)
    with p.on("-z", (-0.62, 1.98, front - 0.018)) as q:
        wall_lamp(q, "ink", "light", 1.15)
    # Seitlich: Abluftrohr, Rückseite: Zähler
    for s, z in ((1, 0.30),):
        p.cyl((s * (w + 0.05), 1.45, z), 0.13, 0.10, "ind_zinc", "x", seg=16, r=0.0)
        p.cyl((s * (w + 0.104), 1.45, z), 0.105, 0.010, "ink", "x", seg=14, r=0.0)
        for k in range(4):
            board(p, (s * (w + 0.112), 1.38 + k * 0.047, z), (0.014, 0.014, 0.20), "ind_zinc", 0.0)
    # Stufe und Fußmatte
    board(p, (dx, 0.05, front - 0.24), (0.86, 0.10, 0.34), "home_stone", 0.016)
    board(p, (dx, 0.106, front - 0.24), (0.60, 0.014, 0.26), "home_timber", 0.0)
    # Steckdose für das Verlängerungskabel links unten
    p.box((-0.86, 0.42, front - 0.040), (0.12, 0.14, 0.05), "sig_grey", 0.010, seg=1)
    p.cyl((-0.86, 0.40, front - 0.085), 0.026, 0.06, "home_orange", "z", seg=10, r=0.004)
    p.tube(curve([(-0.86, 0.40, front - 0.10), (-0.87, 0.37, front - 0.18), (-0.88, 0.16, front - 0.20), (-0.90, 0.014, front - 0.26), (-1.00, 0.012, front - 0.42)], 4), 0.012, "home_orange", seg=6)
    p.build(40)


def chassis_bed():
    """Hochbeete aus drei Servergehäusen: Salat, Möhren und Kräuter in den Laufwerksschächten. 2,2 × 0,8 × 0,9."""
    p = Model("chassis_bed")
    rnd = random.Random(5)
    for i, (x, yaw, mat) in enumerate(((-0.74, 3, "steel"), (0.0, -2, "dark"), (0.74, 4, "engine"))):
        with p.placed(at(x, 0.004 * (i % 2), 0.02 * (i % 2), yaw)) as q:       # die Rackohren überlappen: das mittlere liegt höher
            w, d, h = 0.66, 0.72, 0.36
            for sx in (-1, 1):
                for z in (-0.22, 0.22):
                    board(q, (sx * 0.22, 0.05, z), (0.19, 0.10, 0.10), "home_stone", 0.010)
            for s in (-1, 1):
                board(q, (s * (w / 2 - 0.012), 0.10 + h / 2, 0), (0.024, h, d), mat, 0.004)
                board(q, (0, 0.10 + h / 2, s * (d / 2 - 0.016)), (w - 0.05, h, 0.028), mat, 0.004)
            deck(q, rect(0, 0, w - 0.05, d - 0.06), 0.10, 0.10 + h - 0.05, SOIL)
            for s in (-1, 1):                                                  # Rackohren mit Griff
                board(q, (s * (w / 2 + 0.028), 0.10 + h / 2, -d / 2 + 0.014), (0.056, h, 0.012), mat, 0.0)
                q.tube([(s * (w / 2 + 0.028), 0.16, -d / 2 + 0.01), (s * (w / 2 + 0.028), 0.17, -d / 2 - 0.035), (s * (w / 2 + 0.028), 0.39, -d / 2 - 0.035), (s * (w / 2 + 0.028), 0.40, -d / 2 + 0.01)], 0.009, "chrome", seg=6)
            with q.on("-z", (0, 0.10 + h / 2, -d / 2 + 0.002)) as f:             # Laufwerksschächte
                for a in range(4):
                    for b in range(3):
                        fx, fy = -0.225 + a * 0.15, -0.115 + b * 0.115
                        open_ = (a * 5 + b * 3 + i) % 5 == 0
                        f.box((fx, fy, 0.003), (0.135, 0.100, 0.012), "ink" if open_ else "tint_dark", 0.0)
                        if open_:
                            for k in range(5):                                 # hier wächst es heraus
                                aa = k * 1.3 + a
                                leaf(f, (fx, fy, 0.006), (fx + math.cos(aa) * 0.07, fy + 0.02 + math.sin(aa) * 0.05, 0.10 + 0.02 * (k % 2)), 0.05, "home_salad" if k % 2 else LEAF, 0.1)
                        else:
                            f.box((fx - 0.048, fy, 0.010), (0.018, 0.070, 0.010), "steel", 0.0)
                            f.box((fx + 0.045, fy + 0.03, 0.009), (0.012, 0.012, 0.008), "led" if (a + b + i) % 3 else "blink", 0.0)
            top = 0.10 + h - 0.05
            if i == 0:
                for k in range(6):
                    c = (-0.19 + 0.19 * (k % 3), top + 0.02, -0.16 + 0.32 * (k // 3))
                    rosette(q, c, 0.125, 7, "home_salad", 0.55, 0.75, k * 0.7)
                    rosette(q, c, 0.075, 5, "home_salad", 1.0, 0.8, k)
            elif i == 1:
                for k in range(12):
                    cx, cz = -0.21 + 0.14 * (k % 4), -0.20 + 0.20 * (k // 4)
                    q.turned([(0.0, 0.0), (0.0, 0.026), (0.030, 0.028), (0.040, 0.0)], "home_orange", (cx, top - 0.005, cz), "y", 8)
                    for j in range(4):
                        a = j * 2.4 + k
                        leaf(q, (cx, top + 0.03, cz), (cx + math.cos(a) * 0.075, top + 0.20 + 0.04 * (j % 3), cz + math.sin(a) * 0.075), 0.05, LEAF, 0.05)
            else:
                for k in range(5):
                    cx, cz = -0.18 + 0.18 * (k % 3), -0.14 + 0.28 * (k // 3)
                    for j in range(3):
                        puff(q, (cx + rnd.uniform(-0.05, 0.05), top + 0.04 + j * 0.06, cz + rnd.uniform(-0.05, 0.05)), 0.095 - j * 0.014, (LEAF_DARK, LEAF, "home_salad")[k % 3], 2, 0.9)
                for k in range(4):
                    bloom(q, (-0.17 + 0.12 * k, top + 0.24, 0.02 + 0.08 * (k % 2)), 0.045, "home_pink", petals=5)
                    pole(q, (-0.17 + 0.12 * k, top, 0.02 + 0.08 * (k % 2)), (-0.17 + 0.12 * k, top + 0.235, 0.02 + 0.08 * (k % 2)), 0.006, LEAF_DARK, 5)
    # Schild am Stab
    pole(p, (-0.37, 0.0, -0.46), (-0.37, 0.86, -0.46), 0.016, "wood", 6)
    with p.placed(at(-0.37, 0.80, -0.485, 0, 0, -4)) as q:
        board(q, (0, 0, 0), (0.54, 0.16, 0.020), "wood", 0.008)
    p.build(40)


def data_compost():
    """Komposter, voll mit Ausdrucken, Disketten und Gemüse; Grabgabel steckt drin. 1,1 × 1,1 × 1,5."""
    p = Model("data_compost")
    s, n = 0.48, 6
    for sx in (-1, 1):
        for sz in (-1, 1):
            board(p, (sx * s, 0.46, sz * s), (0.075, 0.92, 0.075), "home_timber", 0.008)
    for k in range(n):
        y = 0.09 + k * 0.145
        for q in (-1, 1):
            if not (q == -1 and k == n - 1):
                board(p, (0, y, q * (s + 0.045)), (1.10, 0.105, 0.024), "wood" if k % 2 else "home_timber", 0.006)
            board(p, (q * (s + 0.045), y - 0.03, 0), (0.024, 0.105, 1.04), "home_timber" if k % 2 else "wood", 0.006)
    deck(p, rect(0, 0, 0.93, 0.93), 0.0, 0.62, SOIL, bevel=0.0)
    puff(p, (0.03, 0.60, 0.04), 0.42, SOIL, 3, 0.42, 0.10, 3)
    rnd = random.Random(12)
    for k in range(17):                                                        # Ausdrucke
        a, r = rnd.uniform(0, 6.28), rnd.uniform(0.08, 0.36)
        y = 0.62 + 0.17 * (1.0 - (r / 0.42) ** 2) + 0.012 + 0.0015 * k
        with p.placed(at(math.cos(a) * r, y, math.sin(a) * r, rnd.uniform(0, 360), math.degrees(math.sin(a) * r * 0.9), math.degrees(-math.cos(a) * r * 0.9))) as q:
            board(q, (0, 0, 0), (0.17, 0.006, 0.23), "white" if k % 4 else "note", 0.0)
            q.quads_xz([(-0.01 * (j % 2), -0.08 + j * 0.032, 0.12 - 0.02 * (j % 2), 0.010) for j in range(6)], "engine", 0.0072)
    for k, m in enumerate(("home_blue", "ink", "home_red", "ink")):            # Disketten
        a = 1.0 + k * 1.55
        with p.placed(at(math.cos(a) * 0.27, 0.76, math.sin(a) * 0.27, k * 50, 52 * math.sin(a), 48)) as q:
            board(q, (0, 0, 0), (0.12, 0.010, 0.12), m, 0.0)
            board(q, (0, 0.001, 0.036), (0.06, 0.014, 0.036), "chrome", 0.0)
            board(q, (0, 0.001, -0.026), (0.09, 0.014, 0.05), "white", 0.0)
    for c, m, r in (((-0.22, 0.75, -0.24), "home_red", 0.050), ((0.28, 0.73, -0.12), "home_orange", 0.045), ((0.06, 0.80, -0.22), "home_salad", 0.045)):
        puff(p, c, r, m, 2, 0.9)
    for k in range(4):                                                         # Bananenschale
        a = k * 1.57 + 0.4
        leaf(p, (-0.05, 0.86, 0.12), (-0.05 + math.cos(a) * 0.13, 0.785, 0.12 + math.sin(a) * 0.13), 0.05, "home_sun", 0.35)
    # Grabgabel
    with p.placed(at(0.24, 0.72, 0.20, 25, 14, -9)) as q:
        pole(q, (0, 0.10, 0), (0, 0.76, 0), 0.017, "wood", 8)
        q.tube([(-0.055, 0.86, 0), (-0.05, 0.80, 0), (0, 0.75, 0), (0.05, 0.80, 0), (0.055, 0.86, 0)], 0.013, "home_red", seg=6)
        q.rod((-0.062, 0.86, 0), (0.062, 0.86, 0), 0.016, "home_red", seg=8, r=0.0)
        board(q, (0, 0.10, 0), (0.19, 0.022, 0.018), "steel", 0.0)
        for k in range(4):
            pole(q, (-0.084 + k * 0.056, 0.10, 0), (-0.084 + k * 0.056, -0.14, 0), 0.007, "steel", 5)
    # Schild
    with p.placed(at(0.02, 0.60, -s - 0.075, 0, 0, -3)) as q:
        board(q, (0, 0, 0), (0.80, 0.19, 0.018), "white", 0.008)
        for e in (-1, 1):
            q.cyl((e * 0.35, 0, -0.011), 0.011, 0.008, "steel", "z", seg=8, r=0.0)
    p.build(40)


def print_logo(q, kind, y, s):
    """Aufdruck auf einem Hemd: steigender Kurs, Grafikkarte oder Rakete; 5 mm vor dem Stoff."""
    z = 0.015
    if kind == 0:                                                              # Kurs nach oben
        for k in range(4):
            q.plate(rect(-0.075 + k * 0.05, y - 0.06 + 0.018 * k, 0.032, 0.04 + 0.036 * k), "white", 0.006, z)
        q.plate([(0.03, y + 0.075), (0.105, y + 0.075), (0.105, y + 0.0), (0.082, y + 0.028), (0.0, y - 0.045), (-0.015, y - 0.03), (0.06, y + 0.048)][::-1], "home_sun", 0.006, z + 0.004)
    elif kind == 1:                                                            # Grafikkarte mit zwei Lüftern
        q.plate(rect(0, y, 0.20, 0.10), "ink", 0.006, z, 0.012)
        for e in (-0.048, 0.048):
            q.plate(circle(e, y, 0.036, 12), "white", 0.006, z + 0.004)
            q.plate(circle(e, y, 0.013, 8), "ink", 0.006, z + 0.008)
    else:                                                                      # Unendlich-Schleife
        for e in (-0.05, 0.05):
            with q.placed(Matrix.Translation((e, y, 0.010))) as f:
                f.torus((0, 0, 0), 0.042, 0.011, "white", "z", 14, 5)


def tee(p, x, y, z, mat, kind, sway, s=1.15):
    """Firmenshirt, an den Schultern geklammert, vom Wind leicht gedreht."""
    half = [(0.06, 0.0), (0.17, 0.0), (0.33, -0.12), (0.26, -0.22), (0.18, -0.16), (0.185, -0.56), (0.0, -0.57)]
    outline = [(-0.06, 0.0), (0.0, -0.05)] + half + [(-a, b) for a, b in reversed(half[1:-1])]
    with p.placed(Matrix.Translation((x, y + 0.012, z)) @ Matrix.Rotation(math.pi, 4, "Y") @ Matrix.Rotation(sway, 4, "X") @ Matrix.Scale(s, 4)) as q:
        q.plate(list(reversed(outline)), mat, -0.010, 0.010, 0.0)
        print_logo(q, kind, -0.24, s)
    pegs(p, (x - 0.12 * s, x + 0.12 * s), y, z)


def team_laundry():
    """Wäscheleine der Gründer: Firmenshirts, nichts als Firmenshirts, und ein Paar Socken. 3,9 × 0,9 × 1,95."""
    p = Model("team_laundry")
    half, top = 1.86, 1.90
    for s in (-1, 1):
        x = s * half
        board_rod(p, (x, 0, 0), (x, top, 0), 0.08, 0.08, "home_timber")
        board_rod(p, (x, top - 0.08, -0.40), (x, top - 0.08, 0.40), 0.07, 0.06, "home_timber")
        for e in (-1, 1):
            board_rod(p, (x, top - 0.36, 0), (x, top - 0.10, e * 0.24), 0.04, 0.035, "home_timber")

    def sag(x):
        return top - 0.04 - 0.11 * (1 - (x / half) ** 2)
    for z in (-0.34, 0.34):
        p.tube([(x, sag(x), z) for x in (-half, -1.1, -0.5, 0.0, 0.5, 1.1, half)], 0.006, "white", seg=4)
    for x, m, kind, sway in ((-1.32, "home_blue", 0, 0.10), (-0.46, "home_red", 1, 0.03), (0.42, "home_blue", 0, 0.12), (1.28, "home_leaf_dark", 2, 0.06)):
        tee(p, x, sag(x), -0.34, m, kind, sway)
    cloth(p, -1.45, 0.05, sag, 0.95, 0.34, "home_sky", 1.2)                     # Bettlaken
    tee(p, 0.62, sag(0.62), 0.34, "home_red", 1, 0.05)
    for x, m in ((1.12, "home_sun"), (1.32, "home_pink")):
        sock(p, x, sag(x), 0.34, m)
    p.build(45)


def fire_bowl():
    """Feuerschale aus einer Servertrommel: Stahlring auf drei Beinen mit Scheiten. Ø 0,95, 0,55 hoch."""
    p = Model("fire_bowl")
    prof = [(0.20, 0.0), (0.20, 0.16), (0.25, 0.30), (0.36, 0.42), (0.385, 0.455), (0.40, 0.45), (0.375, 0.405), (0.275, 0.28), (0.25, 0.0)]
    p.turned(prof, "od_rust", (0, 0, 0), "y", 22)
    for k in range(3):
        a = k * math.tau / 3 + 0.5
        d = Vector((math.cos(a), 0, math.sin(a)))
        board_rod(p, d * 0.36, d * 0.24 + Vector((0, 0.27, 0)), 0.045, 0.030, "ink")
        board(p, d * 0.36 + Vector((0, 0.008, 0)), (0.09, 0.016, 0.09), "ink", 0.0)
    p.turned([(0.24, 0.0), (0.26, 0.24), (0.29, 0.20), (0.31, 0.0)], "od_scorch", (0, 0, 0), "y", 14)
    for k in range(5):
        a = k * math.tau / 5 + 0.2
        d = Vector((math.cos(a), 0, math.sin(a)))
        p.rod(d * 0.24 + Vector((0, 0.32, 0)), d * -0.02 + Vector((0, 0.53, 0)), 0.038, "bark", seg=7, r=0.0)
        p.cyl(d * 0.245 + Vector((0, 0.318, 0)), 0.030, 0.006, "wood", "y", seg=7, r=0.0)
    for k in range(9):                                                         # Steinkranz
        a = k * math.tau / 9
        stone(p, (math.cos(a) * 0.62, 0.035, math.sin(a) * 0.62), (0.26, 0.17, 0.20), "home_stone" if k % 3 else "home_stone_dark", k)
    p.build(40)


def pitch_box():
    """Umzugskarton voller alter Präsentationen, zum Anzünden bereit. 0,62 × 0,5 × 0,55."""
    p = Model("pitch_box")
    w, d, h, t = 0.56, 0.42, 0.36, 0.014
    for s in (-1, 1):
        board(p, (s * w / 2, h / 2, 0), (t, h, d), "card", 0.0)
        board(p, (0, h / 2, s * (d / 2 - t / 2)), (w - t, h, t), "card", 0.0)
    board(p, (0, 0.02, 0), (w - 0.03, 0.02, d - 0.03), "card", 0.0)
    for s in (-1, 1):                                                          # Klappen
        with p.placed(Matrix.Translation((s * w / 2, h, 0)) @ Matrix.Rotation(-s * 0.65, 4, "Z")) as q:
            board(q, (s * 0.095, 0, 0), (0.19, 0.010, d), "card", 0.0)
    rnd = random.Random(9)
    for k in range(9):
        with p.placed(at(-0.215 + k * 0.053, 0.03, rnd.uniform(-0.02, 0.02), 0, rnd.uniform(-5, 5), rnd.uniform(-7, 7))) as q:
            hh = rnd.uniform(0.33, 0.44)
            board(q, (0, hh / 2, 0), (0.020, hh, 0.29), ("white", "home_sky", "white", "note", "home_pink")[k % 5], 0.0)
    with p.placed(at(-0.10, 0.012, -0.36, 24)) as q:                           # eins liegt schon daneben
        board(q, (0, 0, 0), (0.30, 0.014, 0.21), "white", 0.0)
        with q.on("+y", (0, 0.007, 0)) as f:                                   # Hockeyschläger-Kurve
            f.quads([(-0.08 + k * 0.045, -0.05 + 0.012 * k * k * 0.5, 0.028, 0.02 + 0.012 * k * k) for k in range(4)], "home_red", 0.004)
    board(p, (0, 0.19, -d / 2 - 0.004), (0.44, 0.16, 0.010), "white", 0.0)
    p.build(40)


# --- Hauswände -------------------------------------------------------------------------------------

def rose_trellis():
    """Spalier mit Kletterrose, unten ein Beet. 2,2 × 0,55 × 3,2."""
    p = Model("rose_trellis")
    w, h, z = 0.95, 3.05, -0.085
    for k in range(5):
        x = -w + k * w / 2
        board(p, (x, h / 2 + 0.03, z), (0.045, h - 0.05, 0.022), "white", 0.0)
    for k in range(8):
        board(p, (0, 0.34 + k * 0.37, z - 0.020), (2 * w + 0.12, 0.040, 0.020), "white", 0.0)
    for x in (-w, w):
        for y in (0.71, 2.93):
            board(p, (x, y, -0.036), (0.05, 0.05, 0.078), "white", 0.0)
    deck(p, rect(0, -0.24, 2.16, 0.48), 0.0, 0.07, SOIL, 0.10, 4, 0.03)
    for k in range(9):
        stone(p, (-1.02 + k * 0.255, 0.045, -0.50), (0.27, 0.17, 0.15), "home_stone" if k % 3 else "home_stone_dark", k + 20)
    rnd = random.Random(21)
    stems = [
        [(-0.16, 0.03, -0.20), (-0.30, 0.55, -0.15), (-0.62, 1.10, -0.14), (-0.70, 1.75, -0.14), (-0.45, 2.35, -0.14), (-0.55, 2.95, -0.13)],
        [(0.0, 0.03, -0.22), (0.06, 0.60, -0.15), (-0.10, 1.25, -0.14), (0.12, 1.90, -0.14), (0.02, 2.55, -0.14), (0.25, 3.10, -0.12)],
        [(0.16, 0.03, -0.20), (0.40, 0.50, -0.15), (0.72, 1.00, -0.14), (0.62, 1.60, -0.14), (0.80, 2.10, -0.14)],
        [(-0.62, 1.10, -0.14), (-0.88, 1.40, -0.14), (-0.92, 1.95, -0.14)], [(0.12, 1.90, -0.14), (0.45, 2.30, -0.14), (0.70, 2.80, -0.13)],
    ]
    for i, s in enumerate(stems):
        pts = curve(s, 4)
        p.tube(pts, 0.020 - 0.003 * i, "bark", seg=5)

        for k in range(3, len(pts)):
            for j in range(6):
                c = pts[k] + Vector((rnd.uniform(-0.19, 0.19), rnd.uniform(-0.11, 0.11), rnd.uniform(-0.05, -0.01)))
                a = rnd.uniform(0, 6.28)
                n = Vector((math.cos(a), math.sin(a), 0))
                m = Vector((-n.y, n.x, 0))
                size, out = rnd.uniform(0.13, 0.20), rnd.uniform(-0.09, -0.03)
                bm = bmesh.new()                                               # Blatt flach zur Wand, zum Betrachter gewölbt
                q = [bm.verts.new(c - n * size * 0.5), bm.verts.new(c + m * size * 0.36 + Vector((0, 0, out * 0.4))), bm.verts.new(c + n * size * 0.62 + Vector((0, 0, out))), bm.verts.new(c - m * size * 0.36 + Vector((0, 0, out * 0.4)))]
                for tri in ((q[0], q[1], q[2]), (q[0], q[2], q[3])):
                    f = bm.faces.new(tri)
                    f.normal_update()
                    if f.normal.z > 0:
                        f.normal_flip()
                p.merge(bm, (LEAF, LEAF_DARK, "home_salad")[(k + j) % 3 if j else 0])
            if k % 2 == i % 2:
                c = pts[k] + Vector((rnd.uniform(-0.12, 0.12), rnd.uniform(-0.05, 0.05), -0.085))
                r = rnd.uniform(0.062, 0.085)
                m = "home_rose" if rnd.random() < 0.65 else "home_pink"
                face = Vector((rnd.uniform(-0.3, 0.3), 0.25, -1.0))
                bloom(p, c, r, m, m, 6, face, False)
                bloom(p, c + face.normalized() * 0.014, r * 0.62, "home_pink" if m == "home_rose" else "blush", "home_sun", 5, face, False)
    for k in range(6):                                                         # Lavendel davor
        x = -0.85 + k * 0.34
        for j in range(5):
            a = j * 1.3 + k
            tip = Vector((x + math.cos(a) * 0.09, 0.34 + 0.04 * (j % 3), -0.33 + math.sin(a) * 0.07))
            pole(p, (x, 0.05, -0.33), tip, 0.006, LEAF, 4)
            pole(p, tip, tip + (tip - Vector((x, 0.05, -0.33))) * 0.32, 0.017, "home_beet", 5)
    p.build(40)


def cellar_window():
    """Kellerfenster im Sockel, dahinter brennt noch Licht: grüne LEDs. 0,95 × 0,3 × 0,42."""
    p = Model("cellar_window")
    y, w, h = 0.235, 0.78, 0.25
    with p.on("-z", (0, y, 0)) as q:
        q.box((0, 0, 0.004), (w - 0.06, h - 0.04, 0.012), "home_night", 0.0)
        for s in (-1, 1):
            q.box((s * (w / 2 - 0.02), 0, 0.016), (0.05, h, 0.044), "white", 0.008)
            q.box((0, s * (h / 2 - 0.02), 0.016), (w - 0.06, 0.05, 0.040), "white", 0.008)
        q.box((0, 0, 0.014), (0.030, h - 0.07, 0.026), "white", 0.0)
        for k in range(8):
            q.box((-0.29 + k * 0.075 + 0.03 * (k > 3), -0.045 + 0.042 * (k * 2 % 3), 0.012), (0.020, 0.014, 0.010), "led" if k % 3 else "blink", 0.0)
        wires(q, [((-w / 2 + 0.05 + k * 0.085, -h / 2 + 0.02, 0.046), (-w / 2 + 0.05 + k * 0.085, h / 2 - 0.02, 0.046)) for k in range(9)], 0.007, "ink")
    # Kies davor mit Holzkante
    deck(p, rect(0, -0.19, w + 0.12, 0.30), 0.0, 0.035, "land_gravel")
    board(p, (0, 0.035, -0.355), (w + 0.20, 0.07, 0.035), "home_timber", 0.006)
    for s in (-1, 1):
        board(p, (s * (w / 2 + 0.08), 0.035, -0.19), (0.035, 0.07, 0.30), "home_timber", 0.006)
    p.build(40)


def wok_dish():
    """Satellitenschüssel aus einem Wok, am Wandarm. Ursprung an der Wand auf Höhe des Arms. 0,75 breit."""
    p = Model("wok_dish")
    board(p, (0, 0, -0.012), (0.12, 0.26, 0.024), "steel", 0.0)
    p.tube([(0, 0, 0), (0, 0, -0.26), (0, 0.04, -0.31), (0, 0.20, -0.325)], 0.020, "steel", seg=8)
    with p.placed(at(0, 0.25, -0.43, 0, 30)) as q:                            # +pitch neigt nach oben
        prof = [(0.10, 0.0), (0.095, 0.10), (0.07, 0.21), (0.02, 0.30), (-0.03, 0.355), (-0.04, 0.35), (0.008, 0.29), (0.056, 0.20), (0.080, 0.10), (0.086, 0.0)]
        q.turned(prof, "gpu_nickel", (0, 0, 0), "z", 26)
        for s in (-1, 1):                                                      # Wokgriffe
            q.tube([(s * 0.35, -0.05, -0.03), (s * 0.41, -0.045, -0.035), (s * 0.41, 0.045, -0.035), (s * 0.35, 0.05, -0.03)], 0.012, "gpu_nickel", seg=6)
            q.tube([(s * 0.412, -0.035, -0.035), (s * 0.412, 0.035, -0.035)], 0.018, "wood", seg=6)
        for a in (0.5, 2.6, 4.7):
            pole(q, (math.cos(a) * 0.30, math.sin(a) * 0.30, 0.0), (0, 0, -0.33), 0.006, "steel", 5)
        q.cyl((0, 0, -0.34), 0.042, 0.13, "home_red", "z", seg=12, r=0.004)      # Chipsdose als Empfänger
        q.cyl((0, 0, -0.41), 0.045, 0.014, "white", "z", seg=12, r=0.0)
        q.cyl((0, 0, -0.34), 0.0435, 0.045, "home_sun", "z", seg=12, r=0.0)
    p.tube(curve([(0, 0.17, -0.34), (0.05, 0.06, -0.28), (0.05, -0.05, -0.10), (0.05, -0.20, -0.02), (0.05, -0.32, -0.012)], 4), 0.008, "ink", seg=5)
    p.cyl((0.05, -0.33, -0.008), 0.024, 0.016, "ink", "z", seg=8, r=0.0)
    p.build(40)


def yard_lamp():
    """Wandleuchte über der Bank, Ursprung an der Wand auf Höhe der Lampe."""
    p = Model("yard_lamp")
    with p.on("-z", (0, 0, 0)) as q:
        wall_lamp(q, "ink", "light", 1.35)
    p.build(40)


def outage_board():
    """Tafel für die Schuppenwand, an einer Schnur aufgehängt. Ursprung an der Wand, Mitte der Tafel. 0,86 × 0,56."""
    p = Model("outage_board")
    board(p, (0, 0, -0.022), (0.86, 0.50, 0.024), "home_red", 0.008)
    board(p, (0, 0, -0.034), (0.78, 0.42, 0.012), "white", 0.004)
    for s in (-1, 1):
        pole(p, (s * 0.34, 0.24, -0.020), (0, 0.40, -0.014), 0.006, "ink", 5)
    p.cyl((0, 0.40, -0.015), 0.016, 0.030, "steel", "z", seg=8, r=0.0)
    p.build(40)


# Verlängerungskabel von der Steckdose an der Garagenwand (Ursprung, Wandfläche) bis vor den Schuppen.
# Das Ende CORD_END muss zur Lage des Schuppens in yard_plan.gd passen; test_yard_decor.gd prüft es.
CORD_END = (1.0, -5.455)


def power_cord():
    """Oranges Verlängerungskabel quer über den Rasen."""
    p = Model("power_cord")
    p.box((0, 0.62, -0.025), (0.11, 0.13, 0.05), "sig_grey", 0.010, seg=1)
    p.box((0, 0.665, -0.058), (0.10, 0.018, 0.04), "sig_grey", 0.004, seg=1)
    p.cyl((0, 0.61, -0.075), 0.025, 0.06, "home_orange", "z", seg=10, r=0.004)
    ex, ez = CORD_END
    y = 0.012
    pts = [(0, 0.61, -0.10), (0.01, 0.55, -0.17), (0.03, 0.25, -0.16), (0.05, 0.02, -0.22), (0.10, y, -0.45), (0.05, y, -0.95), (-0.25, y, -1.35),
           (-0.30, y, -1.95), (0.02, y, -2.35), (0.10, y, -2.75), (-0.20, y, -2.95), (-0.45, y, -2.70), (-0.30, y + 0.022, -2.42), (-0.10, y + 0.004, -2.72),
           (-0.38, y, -3.35), (0.10, y, -3.85), (0.72, y, -4.35), (0.98, y, -4.95), (ex, y, ez)]
    p.tube(curve(pts, 4), 0.012, "home_orange", seg=6)
    p.build(40)


ALL = [ac_bucket, ladder_hooks, scrap_shelf, rain_barrel, heat_house, server_shed, chassis_bed, data_compost, team_laundry,
       fire_bowl, pitch_box, rose_trellis, cellar_window, wok_dish, yard_lamp, outage_board, power_cord]
