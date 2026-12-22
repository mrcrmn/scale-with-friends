"""Bausteine fürs Kraftwerk (build_power_station.py), aufbauend auf swf_lib.py (Godot-Koordinaten).

Farben: Jede Fläche trägt nur eine Nummer (UV.x = (Nummer + 0,5) / 64). Welche Farbe dazu gehört, neu und
verfallen, steht in world/power_station_look.gd in derselben Reihenfolge wie MATS hier. So ist jedes Bauteil
ein einziger Zeichenaufruf und altert im Spiel über einen Regler. pack() stellt vor dem Export darauf um.

grid() ist das wichtigste Werkzeug: Wand, Zylinder, Kuppel oder Tonnendach als Raster mit ausgesparten Feldern.
"""

import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

import swf_lib as lib

# Name -> Vorschaufarbe in Blender. Die Reihenfolge ist die Nummer im UV (test_power_station.gd prüft sie).
COLORS = [
    ("nk_shell", (0.86, 0.82, 0.74)), ("nk_wall", (0.88, 0.85, 0.76)), ("nk_wainscot", (0.36, 0.60, 0.57)), ("nk_brick", (0.70, 0.40, 0.30)),
    ("nk_steel", (0.24, 0.48, 0.48)), ("nk_rail", (0.94, 0.70, 0.18)), ("nk_hot", (0.88, 0.43, 0.23)), ("nk_cold", (0.29, 0.56, 0.72)),
    ("nk_pipe", (0.80, 0.82, 0.83)), ("nk_case", (0.93, 0.89, 0.80)), ("nk_blue", (0.20, 0.36, 0.52)), ("nk_dark", (0.22, 0.24, 0.29)),
    ("nk_floor", (0.66, 0.66, 0.62)), ("nk_line", (0.95, 0.75, 0.20)), ("nk_lino", (0.74, 0.62, 0.44)), ("nk_wood", (0.62, 0.45, 0.30)),
    ("nk_roof", (0.40, 0.47, 0.50)), ("nk_red", (0.84, 0.31, 0.24)), ("nk_white", (0.95, 0.93, 0.88)), ("nk_tile", (0.80, 0.89, 0.87)),
    ("nk_ink", (0.15, 0.15, 0.19)), ("nk_zinc", (0.66, 0.69, 0.72)), ("nk_copper", (0.76, 0.46, 0.30)), ("nk_cream", (0.93, 0.87, 0.74)),
    ("nk_brand_a", (0.30, 0.62, 0.90)), ("nk_brand_b", (1.00, 0.80, 0.30)),
    ("nk_leaf", (0.36, 0.55, 0.24)), ("nk_leaf_dark", (0.24, 0.42, 0.20)), ("nk_moss", (0.42, 0.50, 0.24)), ("nk_bark", (0.45, 0.34, 0.25)),
    ("nk_rust", (0.58, 0.33, 0.21)), ("nk_rubble", (0.60, 0.57, 0.52)), ("nk_plank", (0.72, 0.55, 0.36)), ("nk_tarp", (0.20, 0.42, 0.70)),
    ("nk_crane", (0.96, 0.67, 0.12)), ("nk_orange", (0.95, 0.42, 0.13)), ("nk_net", (0.27, 0.52, 0.36)), ("nk_paper", (0.93, 0.90, 0.80)),
    # Leuchten: aus, bis world/power_station_look.gd sie einschaltet
    ("nk_l_lamp", (1.00, 0.95, 0.80)), ("nk_l_red", (1.00, 0.20, 0.14)), ("nk_l_green", (0.30, 0.95, 0.50)), ("nk_l_amber", (1.00, 0.62, 0.15)),
    ("nk_l_blue", (0.25, 0.65, 1.00)), ("nk_l_screen", (0.45, 0.85, 0.75)), ("nk_l_window", (1.00, 0.82, 0.50)), ("nk_l_beacon", (1.00, 0.16, 0.12)),
    ("nk_duck", (1.00, 0.80, 0.10)), ("nk_cloth", (0.72, 0.30, 0.26)), ("nk_mud", (0.42, 0.34, 0.26)),
]
CODES = 64
GLASS = "nk_glass"            # einziges durchsichtiges Material, bleibt ein eigenes Teil

lib.PREVIEW.update(dict(COLORS))
lib.PREVIEW[GLASS] = (0.70, 0.86, 0.88)
lib.MATS[:] = list(lib.PREVIEW)
NAMES = [n for n, _c in COLORS]


_box = lib.Part.__dict__.get("fine_box") or lib.Part.box
lib.Part.fine_box = _box


def _plain_box(self, c, size, name, r=0.02, rot=(0, 0, 0), seg=1, warped=False, cuts=0):
    """Fasen mit einer statt zwei Stufen: Bei so vielen Kästen halbiert das die Dreiecke des Kraftwerks."""
    return _box(self, c, size, name, r, rot, seg, warped, cuts)


lib.Part.box = _plain_box


def Part(name, origin=(0, 0, 0)):
    return lib.Part(name, origin=origin)


def mat(bm, name):
    i = lib.MATS.index(name)
    for f in bm.faces:
        f.material_index = i


def pack():
    """Alle Teile auf ein Material mit Farbnummer im UV umstellen (Glas ausgenommen)."""
    lib.PREVIEW["nk_all"] = (0.8, 0.8, 0.8)
    if "nk_all" not in lib.MATS:
        lib.MATS.append("nk_all")
    one = lib.material("nk_all")
    for part in lib.PARTS.values():
        me = part.object.data
        names = [m.name.removeprefix("swf_") for m in me.materials]
        if names == [GLASS]:
            continue
        uv = me.uv_layers.new(name="Farbe")
        for f in me.polygons:
            code = NAMES.index(names[f.material_index])
            for loop in f.loop_indices:
                uv.data[loop].uv = ((code + 0.5) / CODES, 0.5)
            f.material_index = 0
        me.materials.clear()
        me.materials.append(one)


# --- Raster -----------------------------------------------------------------------------------------

def grid(p, fn, us, vs, holes=(), t=0.3, out="nk_shell", inner="nk_wall", reveal=None, caps="", bands=(), skins=()):
    """Schale aus Rasterfeldern. fn(u, v, d) -> Punkt, d = 0 außen, −t innen. holes: (u0, u1, v0, v1); Ränder
    der Aussparungen kommen von selbst ins Raster. bands: (v0, v1, innen) andere Farbe innen in dieser Höhe.
    skins: (v0, v1, Farbe) ebenso außen. caps: Ränder schließen, „u“ links, „U“ rechts, „v“ unten, „V“ oben."""
    eps = 1e-5
    us = sorted({round(u, 5) for u in list(us) + [h for x in holes for h in x[:2]] if us[0] - eps <= u <= us[-1] + eps})
    vs = sorted({round(v, 5) for v in list(vs) + [h for x in holes for h in x[2:4]] + [b for x in tuple(bands) + tuple(skins) for b in x[:2]] if vs[0] - eps <= v <= vs[-1] + eps})
    us = [u for i, u in enumerate(us) if i == 0 or u - us[i - 1] > 1e-4]
    vs = [v for i, v in enumerate(vs) if i == 0 or v - vs[i - 1] > 1e-4]
    reveal = reveal or out
    bm = bmesh.new()
    memo = {}

    def vert(i, j, side):
        key = (i, j, side)
        if key not in memo:
            memo[key] = bm.verts.new(fn(us[i], vs[j], -t * side))
        return memo[key]

    def solid(i, j):
        if not (0 <= i < len(us) - 1 and 0 <= j < len(vs) - 1):
            return False
        u, v = (us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2
        return not any(h[0] < u < h[1] and h[2] < v < h[3] for h in holes)

    def face(quad, name):
        if len({v.co.to_tuple(4) for v in quad}) < 3:
            return
        seen = []
        for v in quad:
            if v not in seen:
                seen.append(v)
        try:
            bm.faces.new(seen).material_index = lib.MATS.index(name)
        except ValueError:
            pass

    for i in range(len(us) - 1):
        for j in range(len(vs) - 1):
            if not solid(i, j):
                continue
            v = (vs[j] + vs[j + 1]) / 2
            face([vert(i, j, 0), vert(i + 1, j, 0), vert(i + 1, j + 1, 0), vert(i, j + 1, 0)], next((b[2] for b in skins if b[0] < v < b[1]), out))
            name = next((b[2] for b in bands if b[0] < v < b[1]), inner)
            face([vert(i + 1, j, 1), vert(i, j, 1), vert(i, j + 1, 1), vert(i + 1, j + 1, 1)], name)
            for a, b, near, edge in ((i, j, (i - 1, j), "u"), (i + 1, j, (i + 1, j), "U")):
                if not solid(*near):
                    border = near[0] < 0 or near[0] >= len(us) - 1
                    if not border or edge in caps:
                        q = [vert(a, j, 0), vert(a, j + 1, 0), vert(a, j + 1, 1), vert(a, j, 1)]
                        face(q if edge == "u" else q[::-1], reveal)
            for b, near, edge in ((j, (i, j - 1), "v"), (j + 1, (i, j + 1), "V")):
                if not solid(*near):
                    border = near[1] < 0 or near[1] >= len(vs) - 1
                    if not border or edge in caps:
                        q = [vert(i, b, 0), vert(i, b, 1), vert(i + 1, b, 1), vert(i + 1, b, 0)]
                        face(q if edge == "v" else q[::-1], reveal)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    p.merge(bm)
    return p


def flat(a, b):
    """fn für grid(): gerade Wand, außen gesehen von a (links) nach b (rechts), Punkte als (x, z)."""
    d = Vector((b[0] - a[0], b[1] - a[1])).normalized()
    n = Vector((-d.y, d.x))
    return lambda u, v, k: Vector((a[0] + d.x * u + n.x * k, v, a[1] + d.y * u + n.y * k))


def round_wall(c, r):
    """fn für grid(): Zylinder um c (x, z); u = Winkel, 0 = +X, steigend nach −Z (von außen nach rechts)."""
    return lambda u, v, k: Vector((c[0] + (r + k) * math.cos(u), v, c[1] - (r + k) * math.sin(u)))


def steps(a, b, n):
    return [a + (b - a) * i / n for i in range(n + 1)]


def turned(p, profile, name, c=(0, 0, 0), seg=32, closed=False):
    """Drehkörper um die Hochachse; profile: [(Radius, Höhe)] von unten außen nach oben."""
    bm = bmesh.new()
    rings = []
    for r, y in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((c[0], c[1] + y, c[2]))])
        else:
            rings.append([bm.verts.new((c[0] + r * math.cos(k * math.tau / seg), c[1] + y, c[2] - r * math.sin(k * math.tau / seg))) for k in range(seg)])
    pairs = list(zip(rings, rings[1:]))
    if closed:
        pairs.append((rings[-1], rings[0]))
    for a, b in pairs:
        for k in range(seg):
            j = (k + 1) % seg
            quad = [a[k % len(a)], a[j % len(a)], b[j % len(b)], b[k % len(b)]]
            seen = []
            for v in quad:
                if v not in seen:
                    seen.append(v)
            if len(seen) > 2:
                bm.faces.new(seen)
    return p.merge(bm, name)


# --- Fenster, Geländer, Leitern -----------------------------------------------------------------------

def frame(p, fn, u0, u1, v0, v1, nu, nv, name="nk_steel", bar=0.07, deep=0.12, at=-0.16, edge=0.14):
    """Sprossenfenster in der Wand fn: Rahmen und Sprossen als einfache Kästen."""
    def beam(ua, ub, va, vb):
        bm = bmesh.new()
        vs = [bm.verts.new(fn(u, v, k)) for k in (at + deep / 2, at - deep / 2) for u, v in ((ua, va), (ub, va), (ub, vb), (ua, vb))]
        for q in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
            bm.faces.new([vs[i] for i in q])
        p.merge(bm, name)
    beam(u0, u1, v0, v0 + edge)
    beam(u0, u1, v1 - edge, v1)
    beam(u0, u0 + edge, v0, v1)
    beam(u1 - edge, u1, v0, v1)
    for i in range(1, nu):
        u = u0 + (u1 - u0) * i / nu
        beam(u - bar / 2, u + bar / 2, v0 + edge, v1 - edge)
    for j in range(1, nv):
        v = v0 + (v1 - v0) * j / nv
        beam(u0 + edge, u1 - edge, v - bar / 2, v + bar / 2)


def pane(p, fn, pts, name=GLASS, at=-0.16, both=True):
    """Glasscherbe oder Scheibe aus Punkten (u, v)."""
    bm = bmesh.new()
    vs = [bm.verts.new(fn(u, v, at)) for u, v in pts]
    bm.faces.new(vs)
    p.merge(bm, name)


def railing(p, pts, name="nk_rail", h=1.05, gap=1.6, r=0.035, mid=True, foot=0.0):
    """Geländer entlang eines Linienzugs (x, y, z = Fußpunkte)."""
    pts = [Vector(q) for q in pts]
    for a, b in zip(pts, pts[1:]):
        n = max(1, round((b - a).length / gap))
        for i in range(n + 1):
            q = a.lerp(b, i / n)
            p.rod(q, q + Vector((0, h, 0)), r, name, 6, 0.0)
        for k in ((h, h * 0.52) if mid else (h,)):
            p.rod(a + Vector((0, k, 0)), b + Vector((0, k, 0)), r, name, 6, 0.0)
        if foot > 0.0:
            d = (b - a)
            m = (a + b) / 2 + Vector((0, foot / 2 + 0.02, 0))
            p.box(m, (d.length if abs(d.x) > abs(d.z) else 0.03, foot, 0.03 if abs(d.x) > abs(d.z) else d.length), name, 0.0)


def ladder(p, at, h, face=0.0, name="nk_rail", w=0.5, cage=False):
    """Steigleiter; at = Fuß an der Wand, face = Richtung (rad) aus der Wand heraus."""
    n = Vector((math.sin(face), 0, math.cos(face)))
    s = Vector((n.z, 0, -n.x))
    at = Vector(at)
    for k in (-0.5, 0.5):
        p.rod(at + n * 0.18 + s * w * k, at + n * 0.18 + s * w * k + Vector((0, h, 0)), 0.03, name, 6, 0.0)
    for i in range(int(h / 0.32)):
        y = Vector((0, 0.25 + i * 0.32, 0))
        p.rod(at + n * 0.18 - s * w / 2 + y, at + n * 0.18 + s * w / 2 + y, 0.02, name, 5, 0.0)
    if cage:
        for i in range(1, int((h - 2.0) / 1.4) + 1):
            y = 2.0 + (i - 1) * 1.4
            ring = [at + n * (0.18 + 0.36 - 0.36 * math.cos(a)) + s * 0.36 * math.sin(a) + Vector((0, y, 0)) for a in steps(0.35, math.tau - 0.35, 8)]
            p.tube(ring, 0.022, name, 5)


def pipe(p, pts, r, name, bend=None, seg=14, flange=None):
    """Rohr mit weichen Bögen entlang eines Linienzugs; flange: Farbe der Flansche an den Enden."""
    pts = [Vector(q) for q in pts]
    bend = bend or r * 2.2
    way = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        d1, d2 = (a - b), (c - b)
        k = min(bend, d1.length * 0.49, d2.length * 0.49)
        q0, q1 = b + d1.normalized() * k, b + d2.normalized() * k
        for i in range(6):
            u = i / 5
            way.append(q0 * (1 - u) ** 2 + b * (2 * u * (1 - u)) + q1 * u ** 2)
    way.append(pts[-1])
    p.tube(way, r, name, seg)
    if flange:
        for a, b in ((way[0], way[1]), (way[-1], way[-2])):
            d = (b - a).normalized()
            p.rod(a, a + d * r * 0.35, r * 1.32, flange, seg, 0.0)
    return way


def collar(p, at, axis, r, name="nk_dark", w=0.16, seg=14):
    at, axis = Vector(at), Vector(axis).normalized()
    p.rod(at - axis * w / 2, at + axis * w / 2, r, name, seg, 0.0)


def beam(p, a, b, name="nk_steel", w=0.22, h=0.32):
    """Träger mit rechteckigem Querschnitt von a nach b (h in der Senkrechten)."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    up = Vector((0, 1, 0)) if abs(d.y) < 0.95 else Vector((1, 0, 0))
    s = d.cross(up).normalized() * w / 2
    u = s.cross(d).normalized() * h / 2
    bm = bmesh.new()
    vs = [bm.verts.new(q + x) for q in (a, b) for x in (s + u, s - u, -s - u, -s + u)]
    for q in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        bm.faces.new([vs[i] for i in q])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return p.merge(bm, name)


def lattice(p, a, b, size, name, bay=None, r=0.06, seg=4):
    """Gittermast oder Ausleger mit quadratischem Querschnitt."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    up = Vector((0, 1, 0)) if abs(d.y) < 0.95 else Vector((1, 0, 0))
    s = d.cross(up).normalized() * size / 2
    u = s.cross(d).normalized() * size / 2
    corners = [s + u, s - u, -s - u, -s + u]
    n = max(1, round((b - a).length / (bay or size)))
    for c in corners:
        beam(p, a + c, b + c, name, r * 2, r * 2)
    for i in range(n):
        q0, q1 = a.lerp(b, i / n), a.lerp(b, (i + 1) / n)
        for k in range(4):
            c0, c1 = corners[k], corners[(k + 1) % 4]
            if i % 2:
                c0, c1 = c1, c0
            beam(p, q0 + c0, q1 + c1, name, r, r)
    return p


def rubble(p, c, r, n, rng, name="nk_rubble", size=(0.2, 0.7), pile=0.35, steel=True):
    """Schutthaufen aus kantigen Brocken, dazu verbogener Stahl."""
    for _ in range(n):
        a, k = rng.random() * math.tau, math.sqrt(rng.random())
        s = rng.uniform(*size) * (1.15 - 0.6 * k)
        y = (1.0 - k) * r * pile
        p.box((c[0] + math.cos(a) * k * r, c[1] + y + s * 0.18, c[2] + math.sin(a) * k * r), (s * rng.uniform(0.7, 1.5), s * rng.uniform(0.35, 0.8), s * rng.uniform(0.6, 1.2)),
              rng.choice([name, name, "nk_shell", "nk_brick"]), 0.0, (rng.uniform(-0.6, 0.6), rng.random() * 6.0, rng.uniform(-0.6, 0.6)))
    if steel:
        for _ in range(max(2, n // 7)):
            a = rng.random() * math.tau
            q = Vector((c[0] + math.cos(a) * r * 0.5, c[1] + 0.1, c[2] + math.sin(a) * r * 0.5))
            tip = q + Vector((rng.uniform(-1, 1), rng.uniform(0.4, 1.1), rng.uniform(-1, 1))) * r * 0.5
            p.tube([q, q.lerp(tip, 0.5) + Vector((0.15, 0.1, -0.1)), tip], 0.03, "nk_rust", 5)


def tuft(p, c, rng, h=0.5, n=7, name="nk_leaf"):
    """Grasbüschel oder Unkraut aus gebogenen Halmen."""
    c = Vector(c)
    for _ in range(n):
        a = rng.random() * math.tau
        d = Vector((math.cos(a), 0, math.sin(a)))
        s = Vector((-d.z, 0, d.x)) * 0.035 * (0.6 + h)
        k = h * rng.uniform(0.6, 1.15)
        bm = bmesh.new()
        q = [c + d * 0.04, c + d * k * 0.28 + Vector((0, k * 0.7, 0)), c + d * k * 0.62 + Vector((0, k, 0))]
        v = [bm.verts.new(x) for x in (q[0] - s, q[0] + s, q[1] + s * 0.8, q[1] - s * 0.8, q[2])]
        for f in ((0, 1, 2, 3), (3, 2, 4), (3, 2, 1, 0), (4, 2, 3)):
            try:
                bm.faces.new([v[i] for i in f])
            except ValueError:
                b2 = [bm.verts.new(v[i].co) for i in f]
                bm.faces.new(b2)
        p.merge(bm, rng.choice([name, name, "nk_leaf_dark"]))


def blob(p, c, r, rng, name="nk_leaf", squash=0.8, sub=2):
    """Weicher Klumpen für Büsche und Baumkronen."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    k = [rng.uniform(1.5, 3.5) for _ in range(3)]
    o = rng.random() * 9.0
    for v in bm.verts:
        w = 1.0 + 0.16 * math.sin(v.co.x * k[0] + o) * math.cos(v.co.z * k[1] + o) + 0.1 * math.sin(v.co.y * k[2] * 2 + o)
        v.co = Vector((v.co.x * r * w, v.co.y * r * squash * w, v.co.z * r * w)) + Vector(c)
    return p.merge(bm, name)


def ivy(p, fn, start, rng, height, spread, n=5, leaf=0.17, thick=170):
    """Efeu an der Wand fn(u, v, d): Ranken wachsen von start (u, v) nach oben, Blätter liegen auf der Wand."""
    for s in range(n):
        u, v = start[0] + rng.uniform(-0.3, 0.3) * spread, start[1]
        lean = rng.uniform(-0.6, 0.6) * spread / max(height, 1.0)
        top = height * rng.uniform(0.45, 1.0)
        pts = []
        while v < start[1] + top:
            pts.append((u, v))
            v += 0.35
            u += lean * 0.35 + rng.uniform(-0.16, 0.16)
        if len(pts) < 2:
            continue
        p.tube([fn(a, b, 0.02) for a, b in pts], 0.025, "nk_bark", 4)
        count = int(thick / n)
        for _ in range(count):
            i = rng.randrange(len(pts))
            taper = 1.0 - 0.6 * i / len(pts)
            a, b = pts[i][0] + rng.gauss(0, 0.32) * taper, pts[i][1] + rng.uniform(-0.25, 0.25)
            size = leaf * rng.uniform(0.7, 1.3)
            turn = rng.random() * math.tau
            bm = bmesh.new()
            rim = [bm.verts.new(fn(a + math.cos(turn + q * math.tau / 5) * size, b + math.sin(turn + q * math.tau / 5) * size, 0.04 + 0.09 * (q % 2) + rng.random() * 0.04)) for q in range(5)]
            for q in range(1, 4):
                bm.faces.new((rim[0], rim[q], rim[q + 1]))
            p.merge(bm, "nk_leaf" if rng.random() < 0.65 else "nk_leaf_dark")


def fan_mark(p, xf, r, name="nk_ink", back=None, depth=0.04):
    """Das Zeichen des Werks: dreiflügelig wie ein Strahlenwarnzeichen, bei näherem Hinsehen ein Lüfter."""
    def disc(radius, z0, z1, a0=0.0, a1=math.tau, r0=0.0, n=20, twist=0.0):
        lo, hi = [], []
        for i in range(n + 1):
            a = a0 + (a1 - a0) * i / n
            lo.append((math.cos(a) * radius, math.sin(a) * radius))
        if a1 - a0 < math.tau - 0.01:
            for i in range(n + 1):
                a = a1 + twist - (a1 - a0) * i / n
                hi.append((math.cos(a) * r0, math.sin(a) * r0))
        poly = lo[:-1] if not hi else lo + hi
        return lib.prism(poly, (1, 0, 0), (0, 1, 0), (0, 0, 1), z0, z1)
    parts = []
    if back:
        parts.append((disc(r, 0.0, depth, n=32), back))
    parts.append((disc(r * 0.17, depth, depth * 2), name))
    for k in range(3):
        a = math.pi / 2 + k * math.tau / 3
        parts.append((disc(r * 0.82, depth, depth * 2, a - 0.52, a + 0.52, r * 0.26, 8, 0.22), name))
    for b, m in parts:
        p.merge(b, m, xf)


def mural(p, fn, shapes, lift=0.02, cell=0.8):
    """Wandmalerei: Vielecke (Punkte (u, v) in Metern, Farbe) in Schichten auf die Wand fn legen, auch auf runde."""
    for i, (pts, name) in enumerate(shapes):
        flat_bm = bmesh.new()
        f = flat_bm.faces.new([flat_bm.verts.new((q[0], q[1], 0.0)) for q in pts])
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
        bmesh.ops.triangulate(flat_bm, faces=flat_bm.faces)
        for _ in range(4):
            long = [e for e in flat_bm.edges if e.calc_length() > cell * 1.6]
            if not long:
                break
            bmesh.ops.subdivide_edges(flat_bm, edges=long, cuts=1, use_grid_fill=False)
            bmesh.ops.triangulate(flat_bm, faces=flat_bm.faces)
        for v in flat_bm.verts:
            v.co = fn(v.co.x, v.co.y, lift + i * 0.006)
        p.merge(flat_bm, name)


def circle(c, r, n=20, squash=1.0, a0=0.0, a1=math.tau):
    full = a1 - a0 > math.tau - 0.01
    return [(c[0] + r * math.cos(a), c[1] + r * squash * math.sin(a)) for a in (steps(a0, a1, n)[:-1] if full else steps(a0, a1, n))]


def stroke(pts, w):
    """Pinselstrich als Vielecke entlang eines Linienzugs."""
    out = []
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized() * w / 2
        s = Vector((-d.y, d.x))
        out.append([tuple(a - d + s), tuple(a - d - s), tuple(b + d - s), tuple(b + d + s)])
    return out


def place(at, yaw=0.0, pitch=0.0):
    return Matrix.Translation(Vector(at)) @ Matrix.Rotation(yaw, 4, "Y") @ Matrix.Rotation(pitch, 4, "X")
