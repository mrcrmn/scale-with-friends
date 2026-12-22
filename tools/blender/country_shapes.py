"""Formen für Land und Landstraße (build_country_decor.py): weiche Glieder für Tiere, aufgesetzte
Flecken, Fachwerk, Strohballen, Pflanzen und Bretter mit kleinen Fehlern.

Koordinaten wie überall: Y oben, Vorderseite nach -Z, Meter. Ursprung jedes Modells ist die Mitte
seiner Standfläche; bewegliche Teile haben den Ursprung im Gelenk.
"""

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import tech_parts as tech
from swf_lib import X, Y, Z
from homes_parts import curve, deck, leaf, pole, puff, text  # noqa: F401 (auch für die Modell-Dateien)

PLANK, DARK, LOG = "land_plank", "land_plank_dark", "land_log"
GALV, GALV_DARK, RUST = "land_galv", "land_galv_dark", "land_rust"
STONE, STONE_DARK, MOSS = "land_stone", "land_stone_dark", "land_moss"
LEAF, LEAF_DARK, SOIL = "land_leaf", "land_leaf_dark", "land_soil"
STRAW, STRAW_DARK = "land_straw", "land_straw_dark"
WHITE, BLACK, RUBBER = "land_white", "land_black", "land_rubber"

model = tech.Model


def at(c, yaw=0.0, pitch=0.0, roll=0.0):
    """Lage einer Unterbaugruppe (Winkel in Grad)."""
    return Matrix.Translation(Vector(c)) @ lib._rot((math.radians(pitch), math.radians(yaw), math.radians(roll)))


def limb(p, pts, radii, mat, seg=10, sub=3, across=X):
    """Weiches Glied durch die Punkte mit runden Enden; radii je Punkt: Zahl oder (quer, hoch)."""
    path = curve(pts, sub) if len(pts) > 2 else [Vector(q) for q in pts]
    size = [Vector((*(r if isinstance(r, tuple) else (r, r)), 0.0)) for r in radii]
    size = curve(size, sub) if len(pts) > 2 else size
    n = len(path)
    rings = []
    for i, c in enumerate(path):
        d = (path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized()
        u = (Vector(across) - d * d.dot(Vector(across))).normalized()
        v = d.cross(u)
        ra, rb = max(size[i].x, 1e-3), max(size[i].y, 1e-3)
        steps = [(0.0, 1.0)]
        if i == 0:
            steps = [(-0.92, 0.38), (-0.66, 0.74), (0.0, 1.0)]
        elif i == n - 1:
            steps = [(0.0, 1.0), (0.66, 0.74), (0.92, 0.38)]
        for push, k in steps:
            o = c + d * push * min(ra, rb)
            rings.append([o + (u * math.cos(math.tau * j / seg) * ra + v * math.sin(math.tau * j / seg) * rb) * k for j in range(seg)])
    return p.loft(rings, mat)


def egg(p, c, size, mat, seg=12, rings=7, rot=(0, 0, 0), top=1.0):
    """Ellipsoid mit Halbachsen size; top < 1 macht es oben schmaler."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=1.0)
    bmesh.ops.transform(bm, matrix=Matrix.Rotation(-math.pi / 2, 4, "X"), verts=bm.verts)
    for v in bm.verts:
        k = 1.0 + (top - 1.0) * max(v.co.y, 0.0)
        v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1], v.co.z * size[2] * k))
    return p.merge(bm, mat, Matrix.Translation(Vector(c)) @ lib._rot(rot))


def patches(p, spots, mat, lift=0.006):
    """Flecken im Fell: die Haut von p, soweit sie in einem der Ellipsoide (Mitte, Halbachsen)
    liegt, noch einmal leicht nach außen versetzt. So ist der Rand rund statt gezackt."""
    for c, s in spots:
        skin = p.bm.copy()
        skin.normal_update()
        for v in skin.verts:
            v.co += v.normal * lift
        for f in skin.faces:
            f.material_index = lib.MATS.index(mat)
        body = lib.to_object(skin, None)
        q = model("tmp")
        egg(q, c, s, "land_red", 18, 10)
        lib.cut(body, lib.to_object(q.bm, None), "INTERSECT")
        bm = bmesh.new()
        bm.from_mesh(body.data)
        lib.drop(body)
        hidden = [f for f in bm.faces if f.material_index != lib.MATS.index(mat)]
        bmesh.ops.delete(bm, geom=hidden, context="FACES")
        p.merge(bm, None)
    return p


def hedge(p, c, size, mat, seed=0, rough=0.13):
    """Laubbuckel: beuliges Ellipsoid, auch frei in der Luft."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    off = Vector((seed * 5.7, seed * 2.9, seed * 8.3))
    for v in bm.verts:
        n = v.co.normalized()
        q = n * (1.0 + rough * 2.0 * noise.noise(n * 2.1 + off))
        v.co = Vector((q.x * size[0], q.y * size[1], q.z * size[2]))
    return p.merge(bm, mat, Matrix.Translation(Vector(c)))


def rock(p, c, size, mat, seed=0, fine=2, rough=0.16, flat=0.0, rot=(0, 0, 0)):
    """Findling: Kugel mit weichen Dellen; flat schneidet vorn (-Z) eine Schriftfläche an."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=fine, radius=1.0)
    off = Vector((seed * 7.3, seed * 3.1, seed * 11.7))
    for v in bm.verts:
        n = v.co.normalized()
        q = n * (1.0 + rough * 2.0 * noise.noise(n * 1.3 + off) + rough * 0.45 * noise.noise(n * 3.1 + off))
        if flat and q.z < flat - 1.0:
            q.z = flat - 1.0
        q.y = max(q.y, -0.45)
        v.co = Vector((q.x * size[0], q.y * size[1], q.z * size[2]))
    return p.merge(bm, mat, Matrix.Translation(Vector(c)) @ lib._rot(rot))


def plank(p, c, s, mat=PLANK, seed=0, rot=(0, 0, 0), tilt=0.012, r=0.008):
    """Brett, das nicht ganz gerade sitzt."""
    rng = random.Random(seed * 31 + 7)
    return p.box(c, s, mat, r, rot=tuple(a + rng.uniform(-tilt, tilt) for a in rot), seg=1)


def boards(p, x0, x1, y0, y1, z, mats, seed=0, width=0.2, thick=0.03, tilt=0.008, ragged=0.03, gap=0.006, skip=(), r=0.006):
    """Bretterwand in der x-y-Ebene aus stehenden Brettern mit ungleichen Breiten und Farben."""
    rng = random.Random(seed)
    n = max(1, round((x1 - x0) / width))
    cuts = [x0 + (x1 - x0) * (k + (rng.uniform(-0.12, 0.12) if 0 < k < n else 0.0)) / n for k in range(n + 1)]
    for k in range(n):
        if k in skip:
            continue
        top = y1(0.5 * (cuts[k] + cuts[k + 1])) if callable(y1) else y1
        top += rng.uniform(-ragged, ragged * 0.4)
        p.box(((cuts[k] + cuts[k + 1]) / 2, (y0 + top) / 2, z + rng.uniform(-0.004, 0.004)), (cuts[k + 1] - cuts[k] - gap, top - y0, thick),
              rng.choice(mats), r, rot=(0, 0, rng.uniform(-tilt, tilt)), seg=1)
    return p


def berm(p, line, seed=0, mat=SOIL):
    """Erdwall entlang line: [(Punkt, Breite, Höhe)]; außen flach, innen steil. Außen liegt links der Laufrichtung."""
    rng = random.Random(seed)
    pts = [Vector(c) for c, _w, _h in line]
    rows = []
    for i, (c, w, h) in enumerate(line):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        out = d.cross(Vector(Y))
        j = rng.uniform(0.84, 1.18) if 0 < i < len(line) - 1 else 1.0         # Enden gleich, damit Stücke aneinanderpassen
        rows.append([Vector(c) + out * -z * w + Vector(Y) * y * h * (j if y > 0 else 1.0)
                     for z, y in ((-0.80, -0.3), (-0.62, 0.30), (-0.28, 0.86), (0.10, 1.0), (0.45, 0.72), (0.85, 0.22), (1.05, -0.3))])
    return p.loft(rows, mat)


def corrugated(p, c, w, d, mat, waves=10, amp=0.022, rot=(0, 0, 0), thick=0.012):
    """Wellblech, Wellen laufen quer (x), Bleche liegen entlang z."""
    bm = bmesh.new()
    n = waves * 4
    rows = []
    for y in (thick, 0.0):
        for z in (-d / 2, d / 2):
            rows.append([bm.verts.new((-w / 2 + w * k / n, y + amp * math.sin(math.tau * k / 4.0), z)) for k in range(n + 1)])
    a, b, e, f = rows
    for k in range(n):
        bm.faces.new((a[k], b[k], b[k + 1], a[k + 1]))
        bm.faces.new((e[k], e[k + 1], f[k + 1], f[k]))
        bm.faces.new((a[k], a[k + 1], e[k + 1], e[k]))
        bm.faces.new((b[k], f[k], f[k + 1], b[k + 1]))
    bm.faces.new((a[0], e[0], f[0], b[0]))
    bm.faces.new((a[n], b[n], f[n], e[n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return p.merge(bm, mat, Matrix.Translation(Vector(c)) @ lib._rot(rot))


def lattice(p, base, top, h, steps, mat, r=0.03, brace=0.014, y0=0.0, seg=6):
    """Vierbeiniger Gittermast: Kantenlänge base unten, top oben, mit Ringen und Kreuzen."""
    def corner(k, t):
        s = base + (top - base) * t
        return Vector(((-1, 1, 1, -1)[k % 4] * s / 2, y0 + h * t, (-1, -1, 1, 1)[k % 4] * s / 2))
    for k in range(4):
        pole(p, corner(k, 0), corner(k, 1), r, mat, seg)
    # Felder werden nach oben kürzer, damit die Kreuze gleich steil bleiben
    marks = [0.0]
    for i in range(steps):
        marks.append(marks[-1] + (base + (top - base) * (i + 0.5) / steps))
    marks = [m / marks[-1] for m in marks]
    for i in range(steps):
        a, b = marks[i], marks[i + 1]
        for k in range(4):
            pole(p, corner(k, a), corner(k + 1, b), brace, mat, 4)
            pole(p, corner(k + 1, a), corner(k, b), brace, mat, 4)
            pole(p, corner(k, b), corner(k + 1, b), brace * 1.2, mat, 4)
    return corner


def bale(p, c, r, w, yaw=0.0, seed=0, seg=20, turns=3.2):
    """Rundballen, Achse waagerecht nach vorn: Stroh in Lagen, vorn und hinten eine Spirale."""
    rng = random.Random(seed)
    with p.placed(at(c, yaw)) as q:
        prof = [(-w / 2, 0.0), (-w / 2, r * 0.90), (-w * 0.44, r * 0.975)]
        for k in range(1, 5):
            z = -w * 0.44 + w * 0.88 * k / 5
            prof += [(z - 0.02, r * rng.uniform(0.985, 1.01)), (z, r * 0.972), (z + 0.02, r * rng.uniform(0.985, 1.01))]
        prof += [(w * 0.44, r * 0.975), (w / 2, r * 0.90), (w / 2, 0.0)]
        q.turned(prof, STRAW, axis="z", seg=seg)
        n = int(turns * 12)
        for s in (-1, 1):
            pts = []
            for k in range(n + 1):
                a, rr = s * math.tau * turns * k / n + 0.6, r * (0.06 + 0.80 * k / n)
                pts.append((math.cos(a) * rr, math.sin(a) * rr, s * w / 2))
            q.tube(pts, r * 0.022, STRAW_DARK, seg=4)
    return p


def block_bale(p, c, s, seed=0, yaw=0.0, roll=0.0):
    """Quaderballen mit zwei Schnüren und ein paar Halmen."""
    rng = random.Random(seed)
    with p.placed(at(c, yaw, 0.0, roll)) as q:
        q.box((0, 0, 0), s, STRAW, 0.05, seg=2)
        for x in (-0.24, 0.24):
            q.box((x * s[0], 0, 0), (0.022, s[1] + 0.012, s[2] + 0.012), STRAW_DARK, 0.004, seg=1)
        for _ in range(7):
            x, y = rng.uniform(-0.46, 0.46) * s[0], rng.uniform(-0.4, 0.4) * s[1]
            a = rng.uniform(0, 6.28)
            z = -s[2] / 2
            leaf(q, (x, y, z + 0.01), (x + math.cos(a) * 0.09, y + math.sin(a) * 0.09, z - 0.035), 0.018, STRAW_DARK, 0.1)
    return p


def tuft(p, c, r, n, mat=LEAF, seed=0, width=0.10, up=1.0):
    """Büschel langer Halme oder Blätter."""
    rng = random.Random(seed)
    c = Vector(c)
    for k in range(n):
        a = math.tau * (k + rng.uniform(-0.3, 0.3)) / n
        h = r * up * rng.uniform(0.7, 1.15)
        leaf(p, c, c + Vector((math.cos(a) * r * 0.6, h, math.sin(a) * r * 0.6)), r * width * 2.0, mat, 0.12)
    return p


def wheel(p, c, r, w, rim=GALV, side=1, flat=0.0, seg=18, nuts=5):
    """Breiter Gummireifen mit Felge, Achse entlang x; flat drückt ihn unten platt."""
    q = model("tmp")
    prof = [(-w * 0.5, r * 0.56), (-w * 0.5, r * 0.84), (-w * 0.36, r * 0.98), (w * 0.36, r * 0.98), (w * 0.5, r * 0.84), (w * 0.5, r * 0.56)]
    q.turned(prof, RUBBER, axis="x", seg=seg)
    q.turned([(-w * 0.34, 0.0), (-w * 0.34, r * 0.3), (-w * 0.42, r * 0.5), (-w * 0.42, r * 0.58), (w * 0.42, r * 0.58), (w * 0.42, r * 0.5), (w * 0.34, r * 0.3), (w * 0.34, 0.0)], rim, axis="x", seg=seg)
    q.cyl((side * w * 0.36, 0, 0), r * 0.17, w * 0.2, GALV_DARK, "x", seg=10, r=0.008)
    for k in range(nuts):
        a = math.tau * k / nuts
        q.cyl((side * w * 0.355, math.cos(a) * r * 0.24, math.sin(a) * r * 0.24), r * 0.03, w * 0.1, GALV_DARK, "x", seg=6, r=0.0)
    if flat:
        for v in q.bm.verts:
            if v.co.y < -r * (1.0 - flat):
                v.co.x *= 1.0 + (-v.co.y / r - 1.0 + flat) * 1.8
                v.co.y = -r * (1.0 - flat)
    return p.merge(q.bm, None, Matrix.Translation(Vector(c)))
