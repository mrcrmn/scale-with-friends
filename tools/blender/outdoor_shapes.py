"""Formen für Freizeit und Natur (build_outdoor_decor.py): weiche Glieder und Körper für Tiere,
Steine, Latten, Stoffbahnen und Schrift als Netz. Ergänzt tech_parts; Koordinaten wie überall:
Y oben, -Z vorn, Meter.
"""

import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

import swf_lib as lib
import tech_parts as tech
from swf_lib import X, Y, Z
from tech_parts import Model


def move(at, yaw=0.0, pitch=0.0, roll=0.0):
    """Lage einer Unterbaugruppe: verschoben und gedreht (yaw um Y, dann pitch um X, roll um Z)."""
    return Matrix.Translation(Vector(at)) @ lib._rot((pitch, yaw, roll))


def spline(pts, sub=4):
    """Weiche Kurve durch alle Punkte (Catmull-Rom); Punkte dürfen auch Radien tragen."""
    pts = [Vector(p) for p in pts]
    if sub < 2 or len(pts) < 3:
        return pts
    out = []
    for i in range(len(pts) - 1):
        a, b, c, d = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(sub):
            t = k / sub
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [pts[-1]]


DETAIL = [1.0]


def lean(k, make, *args):
    """Ein Modell mit gröberen Rundungen bauen: k < 1 spart Ringe und Kanten bei limb und egg."""
    DETAIL[0] = k
    make(*args)
    DETAIL[0] = 1.0


def limb(p, pts, radii, mat, seg=10, sub=3, ref=X, cap=2, wobble=0.0, seed=0):
    """Weiches Glied entlang einer Kurve mit runden Enden. radii: Zahl oder (quer, hoch) je Punkt;
    quer liegt entlang ref. cap = Ringe je Kappe (0 = stumpf)."""
    rr = [r if isinstance(r, (tuple, list)) else (r, r) for r in radii]
    seg, sub = max(5, round(seg * DETAIL[0])), max(1, round(sub * DETAIL[0]))
    path = spline(pts, sub)
    size = [tuple(v) for v in spline([Vector((a, b, 0)) for a, b in rr], sub)]
    rng = random.Random(seed)
    bm = bmesh.new()
    rings = []

    def ring(c, d, ra, rb):
        a = Vector(ref) - d * d.dot(Vector(ref))
        a.normalize()
        b = d.cross(a)
        rings.append([bm.verts.new(c + (a * math.cos(k * math.tau / seg) * ra + b * math.sin(k * math.tau / seg) * rb)
                                   * (1.0 + rng.uniform(-wobble, wobble))) for k in range(seg)])

    n = len(path)
    dirs = [(path[min(i + 1, n - 1)] - path[max(i - 1, 0)]).normalized() for i in range(n)]
    ends = []
    for i in range(n):
        ra, rb = max(size[i][0], 1e-4), max(size[i][1], 1e-4)
        push = min(ra, rb)
        if i == 0:
            ends.append(path[0] - dirs[0] * push * (1.0 if cap else 0.0))
            for k in range(cap):
                t = math.pi / 2 * (k + 1) / (cap + 1)
                ring(path[0] - dirs[0] * push * math.cos(t), dirs[0], ra * math.sin(t), rb * math.sin(t))
        ring(path[i], dirs[i], ra, rb)
        if i == n - 1:
            for k in range(cap):
                t = math.pi / 2 * (cap - k) / (cap + 1)
                ring(path[i] + dirs[i] * push * math.cos(t), dirs[i], ra * math.sin(t), rb * math.sin(t))
            ends.append(path[i] + dirs[i] * push * (1.0 if cap else 0.0))
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    for end, edge in ((ends[0], rings[0]), (ends[1], rings[-1])):
        tip = bm.verts.new(end)
        for k in range(seg):
            bm.faces.new((edge[k], edge[(k + 1) % seg], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)
    return p


def egg(p, c, size, mat, seg=14, rings=8, rot=(0, 0, 0), top=1.0):
    """Ellipsoid mit den Halbachsen size; top < 1 macht es oben spitzer."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=max(5, round(seg * DETAIL[0])), v_segments=max(4, round(rings * DETAIL[0])), radius=1.0)
    bmesh.ops.transform(bm, matrix=Matrix.Rotation(-math.pi / 2, 4, "X"), verts=bm.verts)
    for v in bm.verts:
        f = 1.0 + (top - 1.0) * max(v.co.y, 0.0)
        v.co = Vector((v.co.x * size[0] * f, v.co.y * size[1], v.co.z * size[2] * f))
    p.merge(bm, mat, Matrix.Translation(Vector(c)) @ lib._rot(rot))
    return p


def stone(p, c, size, mat, seed=0, detail=2, rough=0.16, rot=(0, 0, 0), flat=0.0):
    """Runder Stein: Kugel mit weichen Dellen. flat schneidet oben eine Standfläche an (Anteil der Höhe)."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1.0)
    off = Vector((seed * 7.3, seed * 3.1, seed * 11.7))
    for v in bm.verts:
        n = v.co.normalized()
        q = n * (1.0 + rough * noise.noise(n * 1.3 + off) * 2.0 + rough * 0.4 * noise.noise(n * 3.1 + off))
        if flat and q.y > 1.0 - flat:
            q.y = 1.0 - flat + (q.y - 1.0 + flat) * 0.12
        v.co = Vector((q.x * size[0], q.y * size[1], q.z * size[2]))
    p.merge(bm, mat, Matrix.Translation(Vector(c)) @ lib._rot(rot))
    return p


def sheet(p, grid, thick, mat, edge=None, mats=None):
    """Tuch aus einem Punktgitter (Reihen gleich langer Punktlisten), beidseitig und mit Rand.
    mats: Funktion (Reihe, Spalte) -> Material der Oberseite."""
    rows, cols = len(grid), len(grid[0])
    g = [[Vector(q) for q in r] for r in grid]
    bm = bmesh.new()
    top, low = [], []
    for i in range(rows):
        t_row, l_row = [], []
        for j in range(cols):
            du = g[min(i + 1, rows - 1)][j] - g[max(i - 1, 0)][j]
            dv = g[i][min(j + 1, cols - 1)] - g[i][max(j - 1, 0)]
            n = dv.cross(du)
            n = n.normalized() if n.length > 1e-9 else Vector(Y)
            t_row.append(bm.verts.new(g[i][j] + n * thick * 0.5))
            l_row.append(bm.verts.new(g[i][j] - n * thick * 0.5))
        top.append(t_row)
        low.append(l_row)
    base = lib.MATS.index(mat)
    rim = lib.MATS.index(edge or mat)
    for i in range(rows - 1):
        for j in range(cols - 1):
            f = bm.faces.new((top[i][j], top[i][j + 1], top[i + 1][j + 1], top[i + 1][j]))
            f.material_index = lib.MATS.index(mats(i, j)) if mats else base
            f = bm.faces.new((low[i][j], low[i + 1][j], low[i + 1][j + 1], low[i][j + 1]))
            f.material_index = lib.MATS.index(mats(i, j)) if mats else base
    border = [(i, 0) for i in range(rows)] + [(rows - 1, j) for j in range(1, cols)]
    border += [(i, cols - 1) for i in range(rows - 2, -1, -1)] + [(0, j) for j in range(cols - 2, 0, -1)]
    for (i, j), (k, m) in zip(border, border[1:] + border[:1]):
        bm.faces.new((top[i][j], top[k][m], low[k][m], low[i][j])).material_index = rim
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm)
    return p


def shell(p, rows, thick, mat, inner=None, rim=None):
    """Offene Schale (Boot, Schirm): rows sind Querschnitte von Rand zu Rand; innen eigenes Material."""
    n = len(rows[0])
    g = [[Vector(q) for q in r] for r in rows]
    center = sum((q for r in g for q in r), Vector()) / (len(g) * n)
    bm = bmesh.new()
    out, inn = [], []
    for i, r in enumerate(g):
        o_row, i_row = [], []
        for j, q in enumerate(r):
            du = g[min(i + 1, len(g) - 1)][j] - g[max(i - 1, 0)][j]
            dv = r[min(j + 1, n - 1)] - r[max(j - 1, 0)]
            m = du.cross(dv)
            m = m.normalized() if m.length > 1e-9 else (q - center).normalized()
            if m.dot(q - center) < 0:
                m = -m
            o_row.append(bm.verts.new(q))
            i_row.append(bm.verts.new(q - m * thick))
        out.append(o_row)
        inn.append(i_row)
    a, b, c = lib.MATS.index(mat), lib.MATS.index(inner or mat), lib.MATS.index(rim or mat)
    for i in range(len(g) - 1):
        for j in range(n - 1):
            bm.faces.new((out[i][j], out[i][j + 1], out[i + 1][j + 1], out[i + 1][j])).material_index = a
            bm.faces.new((inn[i][j], inn[i + 1][j], inn[i + 1][j + 1], inn[i][j + 1])).material_index = b
        for j in (0, n - 1):
            bm.faces.new((out[i][j], out[i + 1][j], inn[i + 1][j], inn[i][j])).material_index = c
    for i in (0, len(g) - 1):
        for j in range(n - 1):
            bm.faces.new((out[i][j], out[i][j + 1], inn[i][j + 1], inn[i][j])).material_index = c
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm)
    return p


def ring_arc(p, c, ring, tube, mat, a0, a1, axis="z", steps=6, seg=8, flat=1.0):
    """Stück eines Rings (Rettungsring, Reifen), um axis durch c."""
    pts = []
    for k in range(steps + 1):
        a = a0 + (a1 - a0) * k / steps
        u, v = math.cos(a) * ring, math.sin(a) * ring
        pts.append(Vector(c) + Vector({"z": (u, v, 0), "y": (u, 0, v), "x": (0, u, v)}[axis]))
    return p.tube(pts, tube, mat, seg=seg, flat=flat)


def bow(a, b, sag, n=6):
    """Durchhängende Schnur von a nach b."""
    a, b = Vector(a), Vector(b)
    return [a.lerp(b, k / n) - Vector((0, sag * 4 * (k / n) * (1 - k / n), 0)) for k in range(n + 1)]


def plank(p, c, size, mat, seed, rot=(0, 0, 0), tilt=0.012):
    """Latte mit leicht schiefer Lage, damit eine Reihe Bretter nicht wie gedruckt aussieht."""
    rng = random.Random(seed)
    turn = tuple(r + rng.uniform(-tilt, tilt) for r in rot)
    return p.box(c, size, mat, min(size) * 0.22, rot=turn, seg=1)


def text_mesh(body, height, detail=1):
    """Schrift als flaches Netz in der x-y-Ebene, Mitte auf (0, 0), Großbuchstaben etwa height hoch."""
    cu = bpy.data.curves.new("tmp", "FONT")
    cu.body = body
    cu.size = height * 1.45
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.resolution_u = detail
    ob = bpy.data.objects.new("tmp", cu)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob)
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.curves.remove(cu)
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.normal_update()
    if bm.faces and sum(f.normal.z for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return bm


def bend(bm, fn, cuts=0):
    """Netz verbiegen (fn: Vector -> Vector); cuts teilt vorher lange Dreiecke."""
    for _ in range(cuts):
        long = [e for e in bm.edges if e.calc_length() > 0.5]
        if not long:
            break
        bmesh.ops.subdivide_edges(bm, edges=long, cuts=1)
        bmesh.ops.triangulate(bm, faces=bm.faces)
    for v in bm.verts:
        v.co = fn(v.co)
    return bm


def lathe_y(p, profile, mat, c=(0, 0, 0), seg=16):
    """Drehkörper um die Hochachse; profile: [(Höhe, Radius)]."""
    return p.turned(profile, mat, c, "y", seg)


def eyes(p, c, spread, r, mat="ink", look=(0, 0, -1)):
    """Zwei Knopfaugen."""
    for s in (-1, 1):
        egg(p, (c[0] + s * spread, c[1], c[2]), (r, r, r * 0.7), mat, seg=8, rings=5)
    return p


def rect(x, y, w, h):
    return tech.rect(x, y, w, h)


def circle(x, y, r, n=16):
    return tech.circle(x, y, r, n)


__all__ = ["Model", "X", "Y", "Z", "move", "spline", "lean", "limb", "egg", "stone", "sheet", "shell", "ring_arc", "bow", "plank",
           "text_mesh", "bend", "lathe_y", "eyes", "rect", "circle", "tech", "lib", "math", "random", "Matrix", "Vector", "bmesh"]
