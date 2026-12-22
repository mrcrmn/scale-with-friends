"""Maße und Bausteine der WG in Nr. 42 (build_house42.py, house42_rooms.py).

Die Maße sind dieselben wie in world/house_plan.gd. Möbel entstehen aus Sicht dessen, der davorsteht:
x nach rechts, y nach oben, z zum Betrachter, y = 0 ist der Fußboden.
"""

import math
import random

import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import swf_lib as lib
import swf_house as h
import hall_kit as kit
import tech_parts as tech
from hall_kit import at, blobby, leaf, pad, soft
from tech_parts import Model, circle, rect

SOFT = 50.0
FLOOR, CEIL = 0.1, 2.6
ROOMS = {"hall": (-1.1, 1.1, -2.6, 4.8), "living": (-4.3, -1.22, -0.3, 4.8), "kitchen": (1.22, 4.3, 1.42, 4.8),
         "bath": (1.22, 4.3, -0.9, 1.3), "guest": (-4.3, -1.22, -4.8, -0.42), "kids": (1.22, 4.3, -4.8, -1.02)}
# Zimmer, Wand, von, bis (Weltkoordinate entlang der Wand), Oberkante
OPENINGS = [("hall", "front", -0.7, 0.7, 2.15), ("hall", "back", -0.55, 0.55, 2.2),
            ("hall", "left", 1.3, 3.5, 2.3), ("living", "right", 1.3, 3.5, 2.3),
            ("hall", "left", -2.45, -1.2, 2.2), ("guest", "right", -2.45, -1.2, 2.2),
            ("hall", "right", 1.75, 3.35, 2.3), ("kitchen", "left", 1.75, 3.35, 2.3),
            ("hall", "right", -2.45, -1.2, 2.2), ("kids", "left", -2.45, -1.2, 2.2),
            ("hall", "right", -0.5, 0.75, 2.2), ("bath", "left", -0.5, 0.75, 2.2)]
# Zimmer, Wand, Mitte, Unterkante, Breite, Höhe
WINDOWS = [("living", "front", -2.6, 0.95, 1.3, 1.3), ("kitchen", "front", 2.4, 0.95, 1.3, 1.3),
           ("guest", "back", -2.4, 0.95, 1.2, 1.3), ("kids", "back", 2.4, 0.95, 1.2, 1.3),
           ("guest", "left", -2.6, 0.95, 1.2, 1.3), ("living", "left", 2.6, 0.95, 1.2, 1.3)]
DOORS = {"front": (1.4, 2.05), "guest": (1.25, 2.1)}
# Betten: Mitte der Matratzenoberseite, Kopf nach -Z
BEDS = [(-3.70, 0.62, -3.70), (-1.82, 0.62, -3.70), (1.82, 0.42, -3.70), (3.69, 0.56, -3.66)]
TEXTS = {}                    # Teil -> {Name: [x, y, z, Drehung, Neigung, Breite, Höhe]}


def note(part, key, c, yaw, w, t, pitch=0.0):
    """Platz für einen Text: Mitte (Hauskoordinaten), Drehung (0 = Blick nach +Z), Breite und Höhe."""
    TEXTS.setdefault(part, {})[key] = [*c, yaw, pitch, w, t]


def boards(p, x0, x1, z0, z1, y, mats, wide=0.14, seed=1):
    """Dielen entlang x (so läuft auch die gemalte Maserung): Reihen mit versetzten Stößen, leicht
    gefaste Kanten, die Farbe wechselt je Brett."""
    rng = random.Random(seed)
    rows = max(1, round((z1 - z0) / wide))
    w = (z1 - z0) / rows
    lists = {m: [] for m in mats}
    for i in range(rows):
        a = x0
        first = rng.uniform(0.6, 1.9)
        while a < x1 - 1e-4:
            b = a + (first if a == x0 else rng.uniform(1.4, 2.4))
            if x1 - b < 0.5:
                b = x1
            lists[rng.choice(mats)].append((a, b, z0 + i * w, z0 + (i + 1) * w))
            a = b
    g, c, low = 0.0012, 0.004, 0.005
    for m, list_ in lists.items():
        bm = bmesh.new()
        for xa, xb, za, zb in list_:
            top = [bm.verts.new(v) for v in ((xa + g + c, y, za + g + c), (xa + g + c, y, zb - g - c), (xb - g - c, y, zb - g - c), (xb - g - c, y, za + g + c))]
            rim = [bm.verts.new(v) for v in ((xa + g, y - low, za + g), (xa + g, y - low, zb - g), (xb - g, y - low, zb - g), (xb - g, y - low, za + g))]
            bm.faces.new(top)
            for k in range(4):
                j = (k + 1) % 4
                bm.faces.new((rim[k], rim[j], top[j], top[k]))
        p.merge(bm, m)


def paw(s):
    """Pfotenabdruck: Ballen und vier Zehen."""
    out = [[(s * 0.55 * math.cos(t) * (1.0 + 0.12 * math.cos(3 * t)), -s * 0.35 + s * 0.42 * math.sin(t)) for t in (math.tau * k / 14 for k in range(14))]]
    return out + [circle(s * x, s * y, s * 0.2, 8) for x, y in ((-0.6, 0.2), (-0.22, 0.52), (0.22, 0.52), (0.6, 0.2))]


def smooth(pts, steps=5):
    """Catmull-Rom-Kurve durch die Punkte."""
    v = [Vector(q) for q in pts]
    out = []
    for i in range(len(v) - 1):
        a = v[i - 1] if i > 0 else v[0] * 2 - v[1]
        b, c = v[i], v[i + 1]
        d = v[i + 2] if i + 2 < len(v) else c * 2 - b
        for k in range(steps):
            t = k / steps
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [v[-1]]


def pillow(p, c, s, mat, rot=(0, 0, 0), sag=0.35):
    """Kissen mit spitzen Ecken, liegt flach (y ist die Dicke)."""
    n = 8
    for side in (1, -1):
        bm = bmesh.new()
        grid = []
        for i in range(n + 1):
            row = []
            for j in range(n + 1):
                u, v = 2.0 * i / n - 1.0, 2.0 * j / n - 1.0
                fat = (max(0.0, 1 - u * u) * max(0.0, 1 - v * v)) ** 0.4
                dent = 1.0 - sag * math.exp(-(u * u + v * v) * 3.0) if side > 0 else 0.7
                row.append(bm.verts.new((u * s[0] * 0.5 * (1 - 0.08 * (1 - v * v)), side * s[1] * 0.5 * fat * dent, v * s[2] * 0.5 * (1 - 0.08 * (1 - u * u)))))
            grid.append(row)
        for i in range(n):
            for j in range(n):
                f = (grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j])
                bm.faces.new(f if side > 0 else f[::-1])
        p.merge(bm, mat, at(*c) @ lib._rot(rot))
    return p


def cover(p, x0, x1, z0, z1, y, drop, pick, nx=8, nz=10, seed=1, sides=(True, True, True), wave=0.012, out=(1.0, 1.0)):
    """Decke auf einem Bett: Flicken nx × nz, hängt links, rechts und am Fußende (z1) über.
    pick(i, j) -> Material je Feld; Falten laufen als weiche Welle durch den Überhang.
    out: wie weit der Stoff links und rechts absteht (klein an der Wand)."""
    rng = random.Random(seed)
    ph = [rng.uniform(0, 6.3) for _ in range(6)]
    sub = 2

    def spot(u, v):
        """u, v in Metern auf dem flachen Stoff, 0 = Mitte links/rechts, z0 = oberes Ende."""
        half = (x1 - x0) / 2
        cx = (x0 + x1) / 2
        x, y0, z = u, 0.0, v
        r = 0.05
        if abs(u) > half - r and sides[0 if u < 0 else 1]:
            s = 1 if u > 0 else -1
            over = abs(u) - (half - r)
            turn = min(over / r, math.pi / 2)
            down = max(0.0, over - r * math.pi / 2)
            x = s * (half - r + r * math.sin(turn))
            y0 = -(r - r * math.cos(turn)) - down
            # Falten nur nach außen, sonst sticht die Matratze durch
            x += s * down * out[0 if s < 0 else 1] * (0.17 + 0.09 * math.sin(v * 9.0 + ph[0]) + 0.05 * math.sin(v * 21.0 + ph[1]))
        length = z1 - z0
        if v > length - r and sides[2]:
            over = v - (length - r)
            turn = min(over / r, math.pi / 2)
            down = max(0.0, over - r * math.pi / 2)
            z = length - r + r * math.sin(turn)
            y0 = min(y0, 0.0) - (r - r * math.cos(turn)) - down if y0 > -0.02 else y0 - 0.15 * down
            z += down * (0.08 + 0.05 * math.sin(u * 11.0 + ph[2]))
        top = wave * (math.sin(u * 7.0 + ph[3] + v * 2.0) + math.sin(v * 6.0 + ph[4] + u * 3.0)) * 0.5
        return Vector((cx + x, y + y0 + (top + wave) * max(0.0, 1.0 + y0 / 0.05), z0 + z))
    wide = (x1 - x0) + sum(drop if s else 0.0 for s in sides[:2])
    long_ = (z1 - z0) + (drop if sides[2] else 0.0)
    left = -(x1 - x0) / 2 - (drop if sides[0] else 0.0)
    cells = {}
    for i in range(nx):
        for j in range(nz):
            cells.setdefault(pick(i, j), []).append((i, j))
    for m, list_ in cells.items():
        for flip in (False, True):
            bm = bmesh.new()
            seen = {}

            def vert(a, b):
                key = (a, b)
                if key not in seen:
                    q = spot(left + wide * a / (nx * sub), long_ * b / (nz * sub))
                    seen[key] = bm.verts.new(q if not flip else q)
                return seen[key]
            for i, j in list_:
                for a in range(i * sub, (i + 1) * sub):
                    for b in range(j * sub, (j + 1) * sub):
                        f = (vert(a, b), vert(a, b + 1), vert(a + 1, b + 1), vert(a + 1, b))
                        bm.faces.new(f if not flip else f[::-1])
            p.merge(bm, m)


def book_row(p, x0, x1, y, z, seed, tall=(0.17, 0.25), deep=0.15, lean=True, mats=None):
    """Bücherreihe mit wechselnden Rücken; Lücken und ein schräges Buch dazwischen. z = Vorderkante."""
    mats = mats or ["wg_rug_a", "wg_blue", "wg_cabinet", "wg_yellow", "wg_paper", "wg_walnut", "wg_orange", "wg_petrol", "wg_white", "wg_pink"]
    rng = random.Random(seed)
    x = x0
    last = None
    while x < x1 - 0.02:
        w = rng.uniform(0.018, 0.045)
        if x + w > x1:
            break
        t, d = rng.uniform(*tall), deep * rng.uniform(0.82, 1.0)
        if lean and rng.random() < 0.05 and x + w + 0.07 < x1:
            x += 0.05
            p.box((x + w / 2 - 0.012, y + t / 2 - 0.002, z - d / 2), (w, t, d), rng.choice(mats), 0.003, (0, 0, 0.2), 1)
            x += w + 0.022
            last = None
            continue
        m = rng.choice([q for q in mats if q != last])
        last = m
        p.box((x + w / 2, y + t / 2, z - d / 2), (w - 0.0015, t, d), m, 0.003, (0, 0, 0), 1)
        if rng.random() < 0.6:
            p.quads([(x + w / 2, y + t * f, w - 0.006, 0.006) for f in (0.2, 0.8)], "wg_brass" if rng.random() < 0.5 else "wg_paper", z + 0.0006)
        x += w


def pot(p, c, r, t, mat="wg_terra", saucer=True):
    p.turned([(0.0, 0.0), (0.0, r * 0.68), (t * 0.8, r * 0.95), (t * 0.8, r * 1.07), (t, r * 1.1), (t, r * 0.96), (t * 0.86, r * 0.9)], mat, c, "y", 18)
    p.cyl((c[0], c[1] + t * 0.86, c[2]), r * 0.9, 0.01, "wg_soil", "y", seg=14, r=0.0)
    if saucer:
        p.turned([(-0.004, 0.0), (-0.004, r * 0.9), (0.012, r * 1.12), (0.012, r * 1.05), (0.002, r * 0.8)], mat, c, "y", 18)


def bushy(p, c, n, length, width, mats, seed, rise=(0.5, 1.4), droop=(0.7, 1.7)):
    """Büschel aus Blättern um einen Punkt."""
    rng = random.Random(seed)
    for k in range(n):
        a = math.tau * k / n * 2.4 + rng.uniform(-0.3, 0.3)
        kit.leaf(p, (c[0] + 0.012 * math.sin(a), c[1], c[2] + 0.012 * math.cos(a)), a, rng.uniform(*rise), length * rng.uniform(0.7, 1.1), width * rng.uniform(0.8, 1.1),
                 rng.uniform(*droop), rng.choice(mats))


def trailing(p, start, down, n, mats, seed, out=(0, 0, 1), reach=0.09):
    """Ranke, die über eine Kante hängt."""
    rng = random.Random(seed)
    o = Vector(out)
    side = Vector((o.z, 0, -o.x))
    pts = [Vector(start), Vector(start) + o * reach + Vector((0, 0.03, 0))]
    steps = max(3, int(down / 0.1))
    for k in range(1, steps + 1):
        pts.append(Vector(start) + o * (reach + 0.015 * math.sin(k * 1.7)) + side * 0.03 * math.sin(k * 1.1 + seed) + Vector((0, -down * k / steps, 0)))
    line = smooth(pts, 3)
    p.tube(line, 0.0035, mats[0], seg=5)
    for k in range(n):
        q = line[int((len(line) - 1) * (k + 1) / n)]
        a = (0.9 if k % 2 else -0.9) + rng.uniform(-0.3, 0.3) + math.atan2(o.x, o.z)
        kit.leaf(p, q, a, rng.uniform(-0.2, 0.5), rng.uniform(0.05, 0.08), rng.uniform(0.035, 0.05), 0.9, rng.choice(mats), 3)


def mug(p, c, mat, yaw=0.0, fill="wg_soil"):
    with p.placed(at(*c, yaw)) as q:
        q.turned([(0.0, 0.0), (0.0, 0.034), (0.008, 0.039), (0.09, 0.041), (0.09, 0.036), (0.075, 0.034)], mat, (0, 0, 0), "y", 14)
        q.cyl((0, 0.074, 0), 0.034, 0.004, fill, "y", seg=12, r=0.0)
        q.tube([(0.038, 0.072, 0), (0.063, 0.07, 0), (0.07, 0.045, 0), (0.058, 0.022, 0), (0.037, 0.02, 0)], 0.0065, mat, seg=6)


def drape(p, x0, x1, stripes, turn0, turn1, c, gap=0.010, steps=22):
    """Gestreifte Decke über allem, was schon in p liegt (Lehne): sucht die Oberfläche von außen, Winkel
    turn0 bis turn1 um die Achse c = (y, z); 0 = nach vorn (+z), pi/2 = nach oben."""
    tree = BVHTree.FromBMesh(p.bm)
    n = len(stripes) * 3
    grid = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        far = []
        for j in range(steps + 1):
            a = turn0 + (turn1 - turn0) * j / steps
            d = Vector((0, math.sin(a), math.cos(a)))
            hit = tree.ray_cast(Vector((x, c[0], c[1])) + d * 1.2, -d)
            far.append(1.2 - hit[3] if hit[0] is not None else 0.0)
        grid.append(far)
    # Stoff spannt über Ritzen: jede Stelle liegt mindestens so hoch wie das Mittel ihrer Nachbarn
    for _ in range(6):
        grid = [[max(grid[i][j], sum(grid[a][b] for a in (max(i - 1, 0), i, min(i + 1, n)) for b in (max(j - 1, 0), j, min(j + 1, steps))) / 9)
                 for j in range(steps + 1)] for i in range(n + 1)]

    def spot(i, j, lift):
        a = turn0 + (turn1 - turn0) * j / steps
        r = grid[i][j] + gap + lift + 0.004 * math.sin(i * 1.9 + j * 0.5)
        return (x0 + (x1 - x0) * i / n + 0.008 * math.sin(j * 0.6), c[0] + r * math.sin(a), c[1] + r * math.cos(a))
    for k, m in enumerate(stripes):
        bm = bmesh.new()
        top = [[bm.verts.new(spot(i, j, 0.010)) for j in range(steps + 1)] for i in range(k * 3, k * 3 + 4)]
        low = [[bm.verts.new(spot(i, j, 0.0)) for j in range(steps + 1)] for i in range(k * 3, k * 3 + 4)]
        for a in range(3):
            for b in range(steps):
                bm.faces.new((top[a][b], top[a + 1][b], top[a + 1][b + 1], top[a][b + 1]))
                bm.faces.new((low[a][b], low[a][b + 1], low[a + 1][b + 1], low[a + 1][b]))
            for b, flip in ((0, False), (steps, True)):
                f = (low[a][b], low[a + 1][b], top[a + 1][b], top[a][b])
                bm.faces.new(f if not flip else f[::-1])
        for a, flip in ((0, True), (3, False)):
            for b in range(steps):
                f = (low[a][b], low[a][b + 1], top[a][b + 1], top[a][b])
                bm.faces.new(f if not flip else f[::-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        p.merge(bm, m)


def curtain(p, x0, x1, y_top, length, z, mat, gather, rod="wg_brass", folds=9, tie=True, wave=0.03):
    """Vorhangstange mit zwei Schals von x0 bis x1; gather: Breite eines gerafften Schals."""
    p.rod((x0 - 0.12, y_top, z), (x1 + 0.12, y_top, z), 0.011, rod, seg=8, r=0.0)
    for s, x in ((-1, x0 - 0.12), (1, x1 + 0.12)):
        p.merge(lib.ball(0.022), rod, Matrix.Translation((x, y_top, z)))
        soft(p, (x - s * 0.05, y_top, z / 2 + 0.002), (0.018, 0.03, z), rod, 0.003)
    for s, edge in ((1, x0 - 0.09), (-1, x1 + 0.09)):
        rows = []
        n = folds * 4
        for j in range(9):
            v = j / 8
            y = y_top + 0.012 - length * v
            pull = 1.0 - (0.42 * math.exp(-((v - 0.62) * 4.2) ** 2) if tie else 0.0)
            w = gather * pull * (1.0 + 0.12 * v)
            rows.append([(edge + s * w * i / n, y, z + wave * (0.55 + 0.45 * v) * math.cos(math.tau * folds * i / n) + 0.01 * math.sin(3 * v + i)) for i in range(n + 1)])
        for flip in (False, True):
            bm = bmesh.new()
            vs = [[bm.verts.new(q) for q in row] for row in rows]
            for a, b in zip(vs, vs[1:]):
                for i in range(n):
                    f = (a[i], b[i], b[i + 1], a[i + 1])
                    bm.faces.new(f if flip == (s < 0) else f[::-1])
            p.merge(bm, mat)
        if tie:
            y = y_top + 0.012 - length * 0.62
            w = gather * 0.58
            p.tube(smooth([(edge - s * 0.02, y + 0.05, z - 0.03), (edge + s * w * 0.3, y, z + wave + 0.018), (edge + s * w, y - 0.012, z + wave + 0.012), (edge + s * (w + 0.02), y + 0.01, z - 0.025)], 4), 0.011, rod, seg=6)


def picture(p, x, y, w, t, frame_mat, draw=None, mat_="wg_paper", tilt=0.0, depth=0.018, border=0.022):
    """Gerahmtes Bild an der Wand z = 0; draw(q) zeichnet mit q.ink ab Lage 2."""
    with p.placed(at(x, y, 0.0, 0, 0, tilt)) as q:
        h.frame(q, -w / 2, w / 2, -t / 2, t / 2, [(-0.002, 0.004), (0.0, depth), (border * 0.6, depth), (border, depth * 0.6), (border, 0.0)], frame_mat)
        with q.placed(at(0, 0, 0.004)) as r:
            r.ink(rect(0, 0, w, t), mat_, 1)
            if draw:
                draw(r)


def radiator(p, w, t, n):
    """Gerippter Heizkörper auf Füßen."""
    for i in range(n):
        x = -w / 2 + w * (i + 0.5) / n
        pad(p, (x, t / 2 + 0.08, 0), (w / n - 0.008, t, 0.09), "wg_enamel", 0.02)
    for x in (-w / 2 + 0.06, w / 2 - 0.06):
        soft(p, (x, 0.05, 0), (0.03, 0.1, 0.07), "wg_enamel", 0.006)
    p.rod((w / 2, 0.14, 0), (w / 2 + 0.05, 0.14, 0), 0.012, "wg_brass", seg=8, r=0.0)
    p.rod((w / 2 + 0.05, 0.14, 0), (w / 2 + 0.05, 0.0, 0), 0.012, "wg_enamel", seg=8, r=0.0)
    p.cyl((w / 2 + 0.05, 0.17, 0), 0.02, 0.05, "wg_white", "y", seg=10, r=0.004)


def switch_plate(p):
    """Lichtschalter: Rahmen und Wippe, Mitte = Ursprung."""
    soft(p, (0, 0, 0.005), (0.085, 0.085, 0.010), "wg_enamel", 0.004)
    p.box((0, 0, 0.012), (0.045, 0.055, 0.010), "wg_white", 0.003, (0.09, 0, 0), 1)
