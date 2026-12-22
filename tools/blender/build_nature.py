"""Natur von Valley County: Bäume, Büsche, Steine, Kakteen und Kleines am Boden (swf_lib.py).

Schreibt assets/models/nature.glb. world/kit.gd lädt sie nach kit.glb, gleichnamige Teile
ersetzen also die alten. Jede Art hat mehrere Formen („tree_round“, „tree_round_b“ …), damit
der Wald nicht geklont aussieht; welche Form wo steht, entscheidet NaturePlan.

- Ursprung unten in der Mitte (Geländehöhe), Maße wie die alten Teile (Kollision in nature.gd).
- Jedes Teil hat nur das Material „kit_tint“ (ein Draw Call). Laub, Stein und Halme nehmen die
  Farbe der Instanz, Stamm und Blüten eine feste Farbe aus lib.PACKED (Nummer im UV, gelesen
  von world/instanced.gdshader). Dazu kommt eine weiche Schattierung als Eckenfarbe:
  oben hell, unten und in den Falten dunkler. So wirken die Kronen rund, ganz ohne Textur.
- Kronen sind eine einzige Hülle aus verschmolzenen Kugeln: keine verdeckten Flächen im Innern.

blender -b --factory-startup -P tools/blender/build_nature.py [-- --preview <ordner>]
"""

import math
import os
import random
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib  # noqa: E402

TAU = math.tau


# --- Bausteine ----------------------------------------------------------------------------

def geodesic(freq):
    """Kugelnetz mit gleichmäßigen Dreiecken (20 · freq²): Richtungen und Dreiecke."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
    corners = [v.co.copy() for v in bm.verts]
    tris = [[v.index for v in f.verts] for f in bm.faces]
    bm.free()
    index, dirs, faces = {}, [], []

    def point(tri, i, j):
        a, b, c = (corners[k] for k in tri)
        d = (a * (freq - i - j) + b * i + c * j).normalized()
        key = tuple(round(x, 5) for x in d)
        if key not in index:
            index[key] = len(dirs)
            dirs.append(d)
        return index[key]

    for tri in tris:
        for i in range(freq):
            for j in range(freq - i):
                faces.append((point(tri, i, j), point(tri, i + 1, j), point(tri, i, j + 1)))
                if i + j < freq - 1:
                    faces.append((point(tri, i + 1, j), point(tri, i + 1, j + 1), point(tri, i, j + 1)))
    return dirs, faces


class Puff:
    """Laubwolke: Hülle um verschmolzene Kugeln, von der Mitte aus gesehen sternförmig."""

    def __init__(self, center, size, lobes, seed, bump=0.55, reach=0.62, blend=0.07, flat=0.25):
        rnd = random.Random(seed)
        self.c, self.size, self.blend, self.flat = Vector(center), Vector(size), blend, flat
        self.lobes = [(Vector((0, 0, 0)), 0.8)]
        turn = rnd.uniform(0, TAU)
        for i in range(lobes):
            # Goldener Winkel: gleichmäßig verteilt, dann leicht verwackelt
            y = 1.0 - 1.75 * (i + 0.5) / lobes
            a = turn + i * 2.39996 + rnd.uniform(-0.25, 0.25)
            r = math.sqrt(max(0.0, 1.0 - y * y))
            self.lobes.append((Vector((math.cos(a) * r, y, math.sin(a) * r)) * reach * rnd.uniform(0.92, 1.08),
                               bump * rnd.uniform(0.86, 1.14)))

    def _exits(self, d):
        out = []
        for o, r in self.lobes:
            b = d.dot(o)
            disc = b * b - o.length_squared + r * r
            if disc > 0.0:
                out.append(b + math.sqrt(disc))
        return sorted(out, reverse=True)

    def surface(self, d):
        ts = self._exits(d)
        t = ts[0] + self.blend * math.log(sum(math.exp((x - ts[0]) / self.blend) for x in ts))
        q = d * t
        if q.y < 0.0:
            q.y *= 1.0 - self.flat      # unten flacher, wie ein Polster
        return self.c + Vector((q.x * self.size.x, q.y * self.size.y, q.z * self.size.z))

    def local(self, p):
        q = p - self.c
        q = Vector((q.x / self.size.x, q.y / self.size.y, q.z / self.size.z))
        if q.y < 0.0:
            q.y /= 1.0 - self.flat
        return q

    def shade(self, p):
        q = self.local(p)
        ts = self._exits(q.normalized())
        crease = math.exp(-(ts[0] - ts[1]) / 0.1) if len(ts) > 1 else 0.0
        return (0.74 + 0.26 * lib.smooth(q.y * 0.55 + 0.55)) * (1.0 - 0.13 * crease)

    def add(self, p, freq, mat="tint"):
        dirs, faces = geodesic(freq)
        bm = bmesh.new()
        vs = [bm.verts.new(self.surface(d)) for d in dirs]
        for f in faces:
            bm.faces.new([vs[i] for i in f])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        p.merge(bm, mat)
        return self


GROOVES = {}                  # Punkt -> Helligkeit in den Rillen (Kaktus)


def _key(v):
    return tuple(round(c, 3) for c in v)


def limb(p, pts, radii, mat, seg=7, flare=0.0, ribs=0, rib=0.0, cap=True):
    """Rohr mit wechselndem Radius: Stamm, Ast, Kaktus. flare zieht am Fuß Wurzeln heraus."""
    pts = [Vector(q) for q in pts]
    bm = bmesh.new()
    rings, up = [], None
    for i, q in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        up = Vector(lib.X) if up is None else up
        side = d.cross(up).normalized()
        up = side.cross(d).normalized()
        if radii[i] < 1e-4:
            rings.append([bm.verts.new(q)])
            continue
        ring = []
        for k in range(seg):
            a = k * TAU / seg
            r = radii[i]
            if flare and i == 0:
                r *= 1.0 + flare * (0.5 + 0.5 * math.cos(a * 3.0))
            if ribs:
                r *= 1.0 + rib * math.cos(a * ribs)
            ring.append(bm.verts.new(q + (up * math.cos(a) + side * math.sin(a)) * r))
            if ribs:
                GROOVES[_key(ring[-1].co)] = 0.86 + 0.14 * math.cos(a * ribs)
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            if len(b) == 1:
                bm.faces.new((a[k], a[j], b[0]))
            else:
                bm.faces.new((a[k], a[j], b[j], b[k]))
    if cap and len(rings[-1]) > 1:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)


def blade(p, foot, tip, width, mat="tint", bend=0.4, mid=0.6):
    """Dicker Halm: dreikantig, gebogen, oben spitz (9 Dreiecke, von allen Seiten geschlossen)."""
    foot, tip = Vector(foot), Vector(tip)
    lean = Vector((tip.x - foot.x, 0, tip.z - foot.z))
    knee = foot.lerp(tip, mid) + Vector((0, 1, 0)) * bend * lean.length - lean * 0.25 * bend
    limb(p, [foot, knee, tip], [width, width * 0.72, 0.0], mat, seg=3, cap=False)


def finish(p, shade=None, angle=180.0, at=(0, 0)):
    """Teil bauen, für die Vorschau zur Seite stellen, Schattierung als Eckenfarbe schreiben."""
    ob = p.build(angle)
    ob.location = (at[0], -at[1], 0)
    lib.shade_vertices(ob, shade)
    return ob


def nearest_puff(puffs):
    """Schattierung der Wolke, auf deren Oberfläche der Punkt liegt."""
    def f(v):
        best = min(puffs, key=lambda q: abs(q.local(v).length - (q.local(q.surface(q.local(v).normalized())).length)))
        return best.shade(v)
    return f


# --- Bäume --------------------------------------------------------------------------------

def tree_round(name="tree_round", at=(0, 0)):
    """Breiter Laubbaum: runde Krone, darunter ein kleineres Polster auf einem Ast."""
    p = lib.Part(name)
    limb(p, [(0, -0.15, 0), (0.0, 0.12, 0.0), (0.0, 0.5, 0.0), (0.05, 1.5, 0.02), (-0.03, 2.75, 0)], [0.3, 0.21, 0.17, 0.15, 0.12], "bark", 8, 0.5, cap=False)
    limb(p, [(0.03, 1.55, 0.02), (0.45, 2.05, 0.18), (0.8, 2.5, 0.3)], [0.09, 0.07, 0.05], "bark", 5, cap=False)
    limb(p, [(0.02, 1.95, 0.0), (-0.4, 2.4, -0.2), (-0.6, 2.8, -0.3)], [0.08, 0.06, 0.05], "bark", 5, cap=False)
    puffs = [Puff((-0.08, 3.72, 0), (1.42, 1.5, 1.38), 9, 3).add(p, 5),
             Puff((0.98, 2.72, 0.36), (0.66, 0.58, 0.64), 5, 8).add(p, 3)]
    return finish(p, nearest_puff(puffs), at=at)


def tree_round_b(at):
    """Hoher Laubbaum: großes Polster oben, ein zweites tiefer an der Seite."""
    p = lib.Part("tree_round_b")
    limb(p, [(0, -0.15, 0), (0.0, 0.12, 0.0), (0.0, 0.5, 0.0), (-0.08, 1.6, 0.03), (0.05, 3.0, 0)], [0.3, 0.21, 0.165, 0.145, 0.11], "bark", 7, 0.5, cap=False)
    limb(p, [(-0.06, 1.65, 0.02), (-0.5, 2.05, 0.15), (-0.8, 2.45, 0.2)], [0.085, 0.065, 0.05], "bark", 5, cap=False)
    puffs = [Puff((-0.72, 2.9, 0.22), (0.9, 0.72, 0.88), 6, 21, bump=0.6).add(p, 4),
             Puff((0.2, 3.98, -0.05), (1.26, 1.32, 1.22), 9, 17).add(p, 5)]
    return finish(p, nearest_puff(puffs), at=at)


def tree_round_c(at):
    """Birke: schlanke, eiförmige Krone auf hellem Stamm mit dunklen Kerben."""
    p = lib.Part("tree_round_c")
    trunk = [((0, -0.15, 0), 0.21), ((0.0, 0.12, 0.0), 0.155), ((0.0, 0.45, 0.0), 0.13), ((0.05, 1.5, 0.0), 0.115), ((0.0, 2.9, 0.02), 0.085)]
    limb(p, [q for q, _r in trunk], [r for _q, r in trunk], "birch", 8, 0.35, cap=False)
    limb(p, [(0.05, 1.6, 0), (0.3, 2.1, -0.12), (0.42, 2.5, -0.18)], [0.055, 0.045, 0.035], "birch", 5, cap=False)
    for y, a in ((0.62, 0.4), (1.05, 2.9), (1.38, 5.0), (1.72, 1.6), (2.05, 3.7)):
        r = 0.137 - 0.017 * y
        c = Vector((0.05 * min(1.0, y / 1.5), y, 0))
        d = Vector((math.cos(a), 0, math.sin(a)))
        p.box(c + d * (r - 0.006), (0.13, 0.05, 0.022), "ink", r=0, rot=(0, math.pi / 2 - a, 0))
    puffs = [Puff((0.0, 3.85, 0), (1.0, 1.6, 0.98), 10, 31, bump=0.5, reach=0.6).add(p, 5)]
    return finish(p, nearest_puff(puffs), at=at)


def conifer(name, at, height, tiers, spread, lobes, seed, foot=0.95):
    """Nadelbaum: Röcke übereinander, unten weit und wellig, jeder leicht verdreht. foot = Höhe des untersten."""
    rnd = random.Random(seed)
    p = lib.Part(name)
    limb(p, [(0, -0.15, 0), (0, 0.3, 0), (0, foot + 0.55, 0)], [0.28, 0.19, 0.15], "bark", 7, 0.5, cap=False)
    seg = lobes * 2
    info = []
    for t in range(tiers):
        u = t / (tiers - 1.0)
        y0 = foot + (height - foot) * 0.70 * (u ** 0.92)
        r = spread * (1.0 - 0.64 * u)
        h = (height - y0) if t == tiers - 1 else (height - foot) * 0.70 / (tiers - 1) + r * 0.52
        turn = rnd.uniform(0, TAU)
        tip = Vector((rnd.uniform(-0.05, 0.05), y0 + h, rnd.uniform(-0.05, 0.05)))
        # Profil: Unterseite, Saum, Flanke, Spitze
        prof = [(0.35, 0.16, 0.0), (0.93, -0.02, 1.0), (1.0, 0.06, 1.0), (0.66, 0.34, 0.5), (0.3, 0.7, 0.15)]
        bm = bmesh.new()
        rings = []
        for pr, py, wave in prof:
            ring = []
            for k in range(seg):
                a = turn + k * TAU / seg
                w = math.cos(k * math.pi)            # abwechselnd Zipfel und Bucht
                rr = r * pr * (1.0 + 0.085 * wave * w)
                y = y0 + h * py - 0.09 * r * wave * w
                c = tip * py
                ring.append(bm.verts.new((c.x + math.cos(a) * rr, y, c.z + math.sin(a) * rr)))
            rings.append(ring)
        top = bm.verts.new(tip)
        for a, b in zip(rings, rings[1:]):
            for k in range(seg):
                j = (k + 1) % seg
                bm.faces.new((a[k], a[j], b[j], b[k]))
        for k in range(seg):
            bm.faces.new((rings[-1][k], rings[-1][(k + 1) % seg], top))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        # Der Rock ist unten offen: Normalen nach außen (die Unterseite schaut nach unten)
        if sum(f.normal.dot(f.calc_center_median() - Vector((0, y0 + h * 0.3, 0))) for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        p.merge(bm, "tint")
        info.append((y0, h, r))

    def shade(v):
        rad = math.hypot(v.x, v.z)
        best = min(info, key=lambda i: abs(rad - i[2] * max(0.0, 1.0 - (v.y - i[0]) / i[1])) + (0 if v.y > i[0] - 0.2 else 9))
        rim = min(1.0, rad / best[2])
        return 0.68 + 0.24 * lib.smooth(rim) + 0.08 * v.y / height
    return finish(p, shade, at=at)


# --- Büsche, Steine, Kakteen ----------------------------------------------------------------

def bush(at):
    p = lib.Part("bush")
    puffs = [Puff((-0.1, 0.42, 0), (0.98, 0.66, 0.86), 9, 41, bump=0.5, blend=0.05).add(p, 4)]
    return finish(p, nearest_puff(puffs), at=at)


def bush_b(at):
    """Zwei ungleiche Polster nebeneinander."""
    p = lib.Part("bush_b")
    puffs = [Puff((-0.36, 0.46, -0.05), (0.72, 0.68, 0.72), 6, 45, blend=0.06).add(p, 3),
             Puff((0.58, 0.3, 0.2), (0.56, 0.44, 0.54), 5, 47, blend=0.06).add(p, 3)]
    return finish(p, nearest_puff(puffs), at=at)


def boulder(p, center, size, seed, soft, turn=0.0):
    """Findling: verzogener Quader mit abgeschlagenen Ecken, Kanten breit gerundet."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                k = 0.72 if y > 0 else 0.9            # oben schmaler als unten
                bm.verts.new((x * k * rnd.uniform(0.62, 1.0), y * rnd.uniform(0.6, 0.95), z * k * rnd.uniform(0.62, 1.0)))
    for d in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1), (0, 1, 0)):
        off = Vector([0.0 if c else rnd.uniform(-0.35, 0.35) for c in d])
        bm.verts.new(Vector(d) * rnd.uniform(0.95, 1.08) + off)
    hull = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=[v for v in hull["geom_interior"] if isinstance(v, bmesh.types.BMVert)], context="VERTS")
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(12), verts=bm.verts, edges=bm.edges)
    xf = Matrix.Translation(Vector(center)) @ Matrix.Rotation(turn, 4, "Y") @ Matrix.Diagonal(Vector((*size, 1.0)))
    bmesh.ops.transform(bm, matrix=xf, verts=bm.verts)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=soft, segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "tint")


def rock_shade(v):
    return 0.76 + 0.24 * lib.smooth((v.y + 0.15) / 0.85)


def rock(at):
    p = lib.Part("rock")
    boulder(p, (-0.08, 0.28, -0.05), (1.05, 0.72, 0.86), 11, 0.1)
    boulder(p, (0.95, 0.05, 0.48), (0.42, 0.36, 0.38), 12, 0.05, 0.5)
    return finish(p, rock_shade, 50.0, at)


def rock_b(at):
    """Zwei aneinandergelehnte Brocken, der hintere höher."""
    p = lib.Part("rock_b")
    boulder(p, (-0.34, 0.36, -0.12), (0.72, 0.8, 0.74), 24, 0.09, 0.3)
    boulder(p, (0.55, 0.14, 0.16), (0.66, 0.46, 0.6), 29, 0.07, -0.4)
    return finish(p, rock_shade, 50.0, at)


def column(p, pts, r, seg):
    """Gerippte Säule mit runder Kuppe: jede zweite Ecke liegt in einer Rille."""
    pts = [Vector(q) for q in pts]
    top, d = pts[-1], (pts[-1] - pts[-2]).normalized()
    radii = [r] * len(pts)
    for h, k in ((0.45, 0.84), (0.78, 0.5), (0.95, 0.0)):
        pts.append(top + d * r * h)
        radii.append(r * k)
    limb(p, pts, radii, "tint", seg, ribs=seg // 2, rib=0.12)


def cactus(name, at, h, arms):
    GROOVES.clear()
    p = lib.Part(name)
    column(p, [(0, -0.15, 0), (0, 0.35, 0), (0, h * 0.5, 0), (0, h, 0)], 0.32, 16)
    for a, y, out, up in arms:
        d = Vector((math.cos(a), 0, math.sin(a)))
        e = Vector((0, y, 0))
        column(p, [e + d * 0.12, e + d * (out - 0.16) + Vector((0, 0.03, 0)), e + d * (out - 0.02) + Vector((0, 0.13, 0)),
                   e + d * out + Vector((0, 0.3, 0)), e + d * out + Vector((0, up, 0))], 0.185, 12)
        petals(p, e + d * out + Vector((0, up + 0.16, 0)), 0.1)
    petals(p, Vector((0, h + 0.28, 0)), 0.15)
    return finish(p, lambda v: (0.76 + 0.24 * lib.smooth(v.y / h * 1.3)) * GROOVES.get(_key(v), 1.0), at=at)


def petals(p, c, r, mat="blossom"):
    """Kleine Blüte aus fünf Zipfeln."""
    bm = bmesh.new()
    mid = bm.verts.new(c + Vector((0, r * 0.15, 0)))
    ring = [bm.verts.new(c + Vector((math.cos(k * TAU / 10), 0, math.sin(k * TAU / 10))) * r * (1.0 if k % 2 == 0 else 0.55)
                         + Vector((0, r * (0.5 if k % 2 == 0 else 0.1), 0))) for k in range(10)]
    low = bm.verts.new(c - Vector((0, r * 0.35, 0)))
    for k in range(10):
        j = (k + 1) % 10
        bm.faces.new((mid, ring[j], ring[k]))
        bm.faces.new((low, ring[k], ring[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)


# --- Kleines am Boden -----------------------------------------------------------------------

def grass_tuft(at):
    rnd = random.Random(5)
    p = lib.Part("grass_tuft")
    for i in range(6):
        a = i * TAU / 6 + rnd.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), 0, math.sin(a)))
        h = rnd.uniform(0.24, 0.4)
        blade(p, d * 0.05 - Vector((0, 0.04, 0)), d * rnd.uniform(0.14, 0.26) + Vector((0, h, 0)), 0.034)
    return finish(p, lambda v: 0.72 + 0.28 * lib.smooth(v.y / 0.3), 50.0, at)


def flower(at):
    """Drei Blumen: Stiele und Blätter grün, Blütenblätter in der Farbe der Instanz."""
    p = lib.Part("flower")
    for x, z, h, r in ((0.0, 0.02, 0.36, 0.115), (0.16, -0.1, 0.27, 0.098), (-0.15, -0.09, 0.22, 0.09)):
        top = Vector((x * 1.35, h, z * 1.35))
        limb(p, [(x * 0.6, -0.04, z * 0.6), top], [0.018, 0.013], "leaf", 3, cap=False)
        bm = bmesh.new()
        n = 10
        mid = bm.verts.new(top + Vector((0, 0.012, 0)))
        ring = [bm.verts.new(top + Vector((math.cos(k * TAU / n), 0, math.sin(k * TAU / n))) * r * (1.0 if k % 2 == 0 else 0.6)
                             + Vector((0, 0.03 if k % 2 == 0 else 0.012, 0))) for k in range(n)]
        for k in range(n):
            bm.faces.new((mid, ring[(k + 1) % n], ring[k]))
        p.merge(bm, "tint")
        limb(p, [top + Vector((0, 0.008, 0)), top + Vector((0, 0.045, 0))], [r * 0.4, 0.0], "pollen", 4, cap=False)
    return finish(p, None, 50.0, at)


def mushroom(at):
    p = lib.Part("mushroom")
    for x, z, h, r, seg in ((0, 0, 0.2, 0.12, 7), (0.14, 0.07, 0.11, 0.07, 5)):
        limb(p, [(x, -0.04, z), (x, h * 0.75, z)], [r * 0.42, r * 0.3], "birch", 4, cap=False)
        limb(p, [(x, h * 0.62, z), (x, h * 0.7, z), (x, h, z), (x, h * 1.15, z)], [r * 0.3, r, r * 0.62, 0.0], "tint", seg, cap=False)
    return finish(p, None, 60.0, at)


def reed(at):
    """Schilf am Ufer: hohe Halme und drei Rohrkolben, reicht unter den Wasserspiegel."""
    rnd = random.Random(9)
    p = lib.Part("reed")
    for i in range(9):
        a = i * 2.39996
        r = 0.09 + 0.035 * i
        d = Vector((math.cos(a), 0, math.sin(a)))
        blade(p, d * r - Vector((0, 0.6, 0)), d * (r + rnd.uniform(0.1, 0.32)) + Vector((0, rnd.uniform(0.75, 1.25), 0)), 0.038, bend=0.3)
    for x, z, h in ((0.05, 0.03, 1.5), (-0.2, 0.12, 1.25), (0.16, -0.2, 1.35)):
        limb(p, [(x, -0.6, z), (x * 1.2, h, z * 1.2)], [0.018, 0.012], "tint", 3, cap=False)
        limb(p, [(x * 1.2, h - 0.3, z * 1.2), (x * 1.2, h - 0.26, z * 1.2), (x * 1.2, h - 0.06, z * 1.2), (x * 1.2, h, z * 1.2)],
             [0.012, 0.045, 0.045, 0.0], "bark", 6, cap=False)
    return finish(p, lambda v: 0.7 + 0.3 * lib.smooth(v.y / 0.9 + 0.2), 50.0, at)


def stump(at):
    """Baumstumpf: Wurzelanläufe, helle Schnittfläche mit Kerbe und ein frischer Trieb."""
    p = lib.Part("stump")
    seg = 12
    bm = bmesh.new()
    rings = []
    for y, r, fl in ((-0.12, 0.42, 0.2), (0.12, 0.33, 0.12), (0.36, 0.29, 0.04), (0.42, 0.27, 0.0)):
        rings.append([bm.verts.new((math.cos(k * TAU / seg) * r * (1 + fl * math.cos(k * TAU / seg * 4)), y + 0.03 * math.cos(k * TAU / seg) * (y > 0.3),
                                    math.sin(k * TAU / seg) * r * (1 + fl * math.cos(k * TAU / seg * 4)))) for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "bark")
    # Schnittfläche: heller Rand, dunklerer Jahresring, helle Mitte
    disc = bmesh.new()
    circles = [[disc.verts.new((math.cos(k * TAU / seg) * r, 0.42 + dy + 0.03 * math.cos(k * TAU / seg) * r / 0.27, math.sin(k * TAU / seg) * r))
                for k in range(seg)] for r, dy in ((0.27, 0.0), (0.24, 0.006))]
    for k in range(seg):
        j = (k + 1) % seg
        disc.faces.new((circles[0][k], circles[0][j], circles[1][j], circles[1][k]))
    disc.faces.new(circles[1])
    bmesh.ops.recalc_face_normals(disc, faces=disc.faces)
    p.merge(disc, "wood")
    for s in (-1, 1):
        blade(p, (0.26, 0.2, 0.12), (0.4 + s * 0.05, 0.52 + s * 0.05, 0.2 + s * 0.08), 0.03)
    return finish(p, None, 45.0, at)


# --- Bauen --------------------------------------------------------------------------------

def main():
    stage = lib.Stage("SWF_Nature", "nature.glb", "Nature")
    tree_round(at=(0, 0))
    tree_round_b((4.0, 0))
    tree_round_c((7.4, 0))
    conifer("tree_pine", (11.0, 0), 6.5, 4, 1.8, 7, 2)
    conifer("tree_pine_b", (14.6, 0), 7.3, 5, 1.42, 6, 6)
    bush((-1.0, 4.5))
    bush_b((1.8, 4.5))
    rock((4.6, 4.5))
    rock_b((7.4, 4.5))
    cactus("cactus", (10.2, 4.5), 2.75, [(0.0, 1.15, 0.72, 1.05), (math.pi, 1.55, 0.68, 0.8)])
    cactus("cactus_b", (12.8, 4.5), 3.0, [(0.5, 1.75, 0.66, 0.7)])
    grass_tuft((-1.0, 6.8))
    flower((0.2, 6.8))
    mushroom((1.2, 6.8))
    reed((2.6, 6.8))
    stump((4.4, 6.8))

    lib.pack_materials()
    lib.tint_material()
    result = stage.finish()
    if "--preview" in sys.argv:
        folder = sys.argv[sys.argv.index("--preview") + 1]
        lib.unpack_materials()
        lib.closeups(stage, folder, {
            "baeume": ["tree_round", "tree_round_b", "tree_round_c"], "nadel": ["tree_pine", "tree_pine_b"],
            "busch": ["bush", "bush_b", "rock", "rock_b"], "kaktus": ["cactus", "cactus_b"],
            "klein": ["grass_tuft", "flower", "mushroom"], "ufer": ["reed", "stump"]})
    print(result)


if __name__ == "__main__":        # build_variants.py nutzt nur die Bausteine
    main()
