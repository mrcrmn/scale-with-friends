"""Einrichtung und Krimskrams der Garage: Sofaecke, Küche auf dem Kühlschrank, Katze, Andenken.

Ergebnis: assets/models/garage_decor.glb, je Modell ein Objekt mit Ursprung auf dem Boden (Mitte der
Grundfläche) oder an der Wand (Wandschmuck: z = 0 ist die Wand). Vorne ist +Z. Wo was steht und ab
welchem Meilenstein es dazukommt, legt world/decor/garage_plan.gd fest; Texte setzt das Spiel.

Eigene Knoten haben nur Teile, die sich bewegen oder leuchten: „Shade“ (Lampe), „Hour“ und „Minute“
(Wanduhr), „Ear“ (Katze). Flächen mit „tint“ färbt der Plan ein.

    blender -b --factory-startup -P tools/blender/build_garage_decor.py -- --preview <ordner>
"""

import importlib
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from swf_lib import B2G, G2B, X, Y, Z, prism, rounded
from tech_parts import PRINT, Model, circle, rect

SOFT = 50.0                   # bis zu diesem Winkel laufen die Normalen weich über einfache Fasen
TAU = math.tau


# --- Helfer -------------------------------------------------------------------------------------

def at(x=0.0, y=0.0, z=0.0, yaw=0.0, pitch=0.0, roll=0.0):
    return Matrix.Translation(Vector((x, y, z))) @ lib._rot((pitch, yaw, roll))


def soft(p, c, s, mat, r=0.012, rot=(0, 0, 0)):
    """Quader mit einfacher Fase; durch build(SOFT) wirkt sie rund."""
    return p.box(c, s, mat, r, rot, 1)


def plate(p, outline, w0, w1, mat, r=0.0, plane="xy", bevel=0.0, seg=3):
    """Flacher Körper aus einem Umriss: „xy“ ausgezogen entlang z, „xz“ entlang y, „zy“ entlang x."""
    u, v, w = {"xy": (X, Y, Z), "xz": (X, Z, Y), "zy": (Z, Y, X)}[plane]
    bm = prism(rounded(outline, r, seg) if r else outline, u, v, w, w0, w1)
    if bevel > 0.0:
        axis = Vector(w)
        rim = [e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co).normalized().dot(axis)) < 0.01]
        bmesh.ops.bevel(bm, geom=rim, offset=bevel, segments=1, profile=0.5, affect="EDGES", clamp_overlap=False)
    return p.merge(bm, mat)


def frame(p, w, h, t, d, mat, z=0.0, c=0.006):
    """Bilderrahmen: lichte Maße w × h, Leiste t breit und d dick, mit Gehrung."""
    prof = [(0.0, z), (0.0, z + d - c), (c, z + d), (t - c, z + d), (t, z + d - c), (t, z)]
    bm = bmesh.new()
    rings = [[bm.verts.new((sx * (w / 2 + u), sy * (h / 2 + u), q)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for u, q in prof]
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    # Außen zeigt nach vorn bzw. vom Bild weg
    bm.normal_update()
    if sum(f.normal.z * f.calc_area() for f in bm.faces) < 0.0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return p.merge(bm, mat)


def disc_ring(p, r0, r1, y, mat, seg=28, y1=None):
    """Flacher Ring mit Blick nach oben (r0 = 0: Scheibe); y1 ist die Höhe am Außenrand."""
    bm = bmesh.new()
    outer = [bm.verts.new((r1 * math.cos(k * TAU / seg), y if y1 is None else y1, r1 * math.sin(k * TAU / seg))) for k in range(seg)]
    if r0 > 0.0:
        inner = [bm.verts.new((r0 * math.cos(k * TAU / seg), y, r0 * math.sin(k * TAU / seg))) for k in range(seg)]
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((inner[k], inner[j], outer[j], outer[k]))
    else:
        bm.faces.new(outer)
    bm.normal_update()
    down = [f for f in bm.faces if f.normal.y < 0.0]
    bmesh.ops.reverse_faces(bm, faces=down)
    return p.merge(bm, mat)


def puffy(p, xf, size, r, mat, n=(3, 1, 2), seg=2, shape=None):
    """Polster: abgerundeter Quader als Gitter; shape(Vector) verformt jeden Punkt (Delle, Bauch)."""
    h = Vector(size) * 0.5
    inner = [a - r for a in h]
    axes = []
    for a in range(3):
        side = [inner[a] + r * math.tan(k / seg * math.pi / 4) for k in range(1, seg + 1)]
        mid = [-inner[a] + 2 * inner[a] * k / n[a] for k in range(n[a] + 1)]
        axes.append([-v for v in reversed(side)] + mid + side)
    bm = bmesh.new()
    for axis in range(3):
        u, w = (axis + 1) % 3, (axis + 2) % 3
        for s in (-1, 1):
            grid = []
            for a in axes[u]:
                row = []
                for b in axes[w]:
                    q = Vector((0, 0, 0))
                    q[axis], q[u], q[w] = s * h[axis], a, b
                    c = Vector(max(-inner[i], min(inner[i], q[i])) for i in range(3))
                    v = c + (q - c).normalized() * r
                    row.append(bm.verts.new(shape(v) if shape else v))
                grid.append(row)
            for i in range(len(grid) - 1):
                for j in range(len(grid[0]) - 1):
                    f = (grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1])
                    bm.faces.new(f if s > 0 else f[::-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    return p.merge(bm, mat, xf)


def pillow(p, xf, w, h, t, mat, n=7, back=None):
    """Kissen in der x-y-Ebene mit spitzen Ecken. mat: Name oder Funktion (Spalte, Zeile) -> Name (Vorderseite)."""
    def spot(i, j, side):
        u, v = 2.0 * i / n - 1.0, 2.0 * j / n - 1.0
        fat = (max(0.0, 1 - u * u) * max(0.0, 1 - v * v)) ** 0.42
        return Vector((u * w * 0.5 * (1 - 0.09 * (1 - v * v)), v * h * 0.5 * (1 - 0.09 * (1 - u * u)), side * t * 0.5 * fat))
    pick = mat if callable(mat) else (lambda _i, _j: mat)
    for side in (1, -1):
        cells = {}
        for i in range(n):
            for j in range(n):
                cells.setdefault(pick(i, j) if side > 0 else (back or pick(0, 0)), []).append((i, j))
        for name, list_ in cells.items():
            bm = bmesh.new()
            for i, j in list_:
                q = [bm.verts.new(spot(a, b, side)) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
                bm.faces.new(q if side > 0 else q[::-1])
            p.merge(bm, name, xf)
    bmesh.ops.remove_doubles(p.bm, verts=p.bm.verts, dist=1e-5)
    return p


def worm(p, pts, radii, mat, seg=12, flat=1.0, up=Y):
    """Rohr mit wechselnder Dicke, an den Enden rund; mat: Name oder Funktion (Abschnitt) -> Name."""
    pts, radii = [Vector(q) for q in pts], list(radii)
    for end in (0, -1):                                                        # runde Kappen
        q, r = pts[end], radii[end]
        d = (q - pts[1 if end == 0 else -2]).normalized()
        cap = [(q + d * r * 0.6, r * 0.8), (q + d * r * 0.92, r * 0.4)]
        if end == 0:
            pts, radii = [c[0] for c in reversed(cap)] + pts, [c[1] for c in reversed(cap)] + radii
        else:
            pts, radii = pts + [c[0] for c in cap], radii + [c[1] for c in cap]
    rings = []
    for i, q in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(Vector(up)).normalized()
        top = side.cross(d).normalized()
        rings.append([q + (top * math.cos(k * TAU / seg) * flat + side * math.sin(k * TAU / seg)) * radii[i] for k in range(seg)])
    pick = mat if callable(mat) else (lambda _i: mat)
    groups = {}
    for i in range(len(rings) - 1):
        groups.setdefault(pick(i), []).append(i)
    ends = {0: rings[0][::-1], len(rings) - 2: rings[-1]}
    for name, list_ in groups.items():
        bm = bmesh.new()
        for i in list_:
            a, b = ([bm.verts.new(v) for v in ring] for ring in (rings[i], rings[i + 1]))
            for k in range(seg):
                bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
        for i, ring in ends.items():
            if i in list_:
                bm.faces.new([bm.verts.new(v) for v in ring])
        p.merge(bm, name)
    bmesh.ops.remove_doubles(p.bm, verts=p.bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces)
    return p


def smooth_line(pts, steps=6, closed=False):
    """Catmull-Rom-Kurve durch die Punkte."""
    v = [Vector(q) for q in pts]
    n = len(v)
    out = []
    for i in range(n if closed else n - 1):
        a, b = v[(i - 1) % n] if closed or i > 0 else v[0] * 2 - v[1], v[i]
        c = v[(i + 1) % n]
        d = v[(i + 2) % n] if closed or i + 2 < n else c * 2 - b
        for k in range(steps):
            t = k / steps
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed:
        out.append(v[-1])
    return out


def leaf(p, a, b, w, mat, lift=0.25, seg=4, fold=0.25, tip=0.35):
    """Blatt von a nach b, über einen Bogen, mit Mittelfalz; von beiden Seiten sichtbar."""
    a, b = Vector(a), Vector(b)
    d = b - a
    side = d.cross(Vector(Y))
    side = side.normalized() if side.length > 1e-4 else Vector(X)
    mid, left, right = [], [], []
    for i in range(seg + 1):
        t = i / seg
        q = a + d * t + Vector((0, 1, 0)) * d.length * lift * 4 * t * (1 - t)
        wide = w * 0.5 * math.sin(math.pi * min(1.0, t / (1 - tip) * 0.5 if t < 1 - tip else 0.5 + (t - (1 - tip)) / tip * 0.5)) ** 0.8
        mid.append(q)
        left.append(q + side * wide + Vector((0, wide * fold, 0)))
        right.append(q - side * wide + Vector((0, wide * fold, 0)))
    for flip in (False, True):
        bm = bmesh.new()
        m, l, r = ([bm.verts.new(q) for q in row] for row in (mid, left, right))
        for i in range(seg):
            for f in ((m[i], m[i + 1], l[i + 1], l[i]), (m[i], r[i], r[i + 1], m[i + 1])):
                pts = []
                for v in f:
                    if not any((v.co - o.co).length < 1e-5 for o in pts):
                        pts.append(v)
                if len(pts) > 2:
                    bm.faces.new(pts[::-1] if flip else pts)
        for v in [v for v in bm.verts if not v.link_faces]:
            bm.verts.remove(v)
        p.merge(bm, mat)
    return p


def drape(start, nx, nz, solids, frames=60, pinned=(), stiff=8.0, gap=0.012):
    """Stoff fallen lassen: start(u, v) -> Anfangslage (0…1), solids: Parts als Hindernisse, dazu der
    Boden. Gibt das Gitter der Endlage als Liste von Zeilen zurück."""
    scene = lib.STAGE.scene
    me = bpy.data.meshes.new("stoff")
    verts = [G2B @ Vector((*start(i / nx, j / nz), 1.0)) for j in range(nz + 1) for i in range(nx + 1)]
    row = nx + 1
    me.from_pydata([v.to_3d() for v in verts], [], [(j * row + i, j * row + i + 1, (j + 1) * row + i + 1, (j + 1) * row + i) for j in range(nz) for i in range(nx)])
    ob = bpy.data.objects.new("stoff", me)
    scene.collection.objects.link(ob)
    group = ob.vertex_groups.new(name="fest")
    if pinned:
        group.add([j * row + i for i, j in pinned], 1.0, "REPLACE")
    mod = ob.modifiers.new("Stoff", "CLOTH")
    s, col = mod.settings, mod.collision_settings
    s.quality, s.mass, s.air_damping = 8, 0.3, 2.0
    s.tension_stiffness = s.compression_stiffness = 15.0
    s.shear_stiffness, s.bending_stiffness = 5.0, stiff
    if pinned:
        s.vertex_group_mass = "fest"
    col.collision_quality, col.distance_min, col.use_self_collision = 5, gap, False
    mod.point_cache.frame_start, mod.point_cache.frame_end = 1, frames
    floor = Model("tmp")
    floor.box((0, -0.05, 0), (6, 0.1, 6), "ink", 0.0)
    blocks = []
    for part in [*solids, floor]:
        bm = part.bm.copy()
        bmesh.ops.transform(bm, matrix=G2B, verts=bm.verts)
        m = bpy.data.meshes.new("hindernis")
        bm.to_mesh(m)
        bm.free()
        block = bpy.data.objects.new("hindernis", m)
        scene.collection.objects.link(block)
        block.modifiers.new("Stoß", "COLLISION")
        block.collision.thickness_outer, block.collision.cloth_friction, block.collision.damping = gap * 0.5, 60.0, 0.8
        blocks.append(block)
    scene.frame_start, scene.frame_end = 1, frames
    for f in range(1, frames + 1):
        scene.frame_set(f)
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    out = [(B2G @ v.co.to_4d()).to_3d() for v in ev.data.vertices]
    scene.frame_set(1)
    for o in [ob, *blocks]:
        lib.drop(o)
    return [out[j * row:(j + 1) * row] for j in range(nz + 1)]


def settle(start, nx, nz, shapes, held=(), steps=420, stiff=0.35):
    """Plane fallen lassen, ohne Blender: Punkte mit Fäden dazwischen (Verlet) auf Kapseln und runden
    Quadern. shapes: ("capsule", a, b, r) oder ("box", Mitte, Maße, r); held: Gitterpunkte (Spalte, Zeile),
    die nur nach unten dürfen. Gibt die Zeilen der Endlage zurück."""
    pos = np.array([[start(i / nx, j / nz) for i in range(nx + 1)] for j in range(nz + 1)], dtype=float)
    old = pos.copy()
    first = pos.copy()
    fixed = np.zeros(pos.shape[:2], dtype=bool)
    for i, j in held:
        fixed[j, i] = True
    links = []
    for dj, di, k in ((0, 1, 1.0), (1, 0, 1.0), (1, 1, 0.6), (1, -1, 0.6), (0, 2, stiff), (2, 0, stiff)):
        a = (slice(0, nz + 1 - dj), slice(max(0, -di), nx + 1 - max(0, di)))
        b = (slice(dj, nz + 1), slice(max(0, di), nx + 1 - max(0, -di)))
        links.append((a, b, np.linalg.norm(pos[b] - pos[a], axis=-1), k))

    def push(q):
        hit = np.zeros(q.shape[:2], dtype=bool)
        for shape in shapes:
            if shape[0] == "capsule":
                a, b, r = np.array(shape[1]), np.array(shape[2]), shape[3]
                t = np.clip(((q - a) @ (b - a)) / max(1e-9, (b - a) @ (b - a)), 0, 1)[..., None]
                d = q - (a + (b - a) * t)
                l = np.linalg.norm(d, axis=-1)
                into = l < r
                q[into] += d[into] / np.maximum(l[into], 1e-6)[:, None] * (r - l[into])[:, None]
            else:
                c, h, r = np.array(shape[1]), np.array(shape[2]) / 2 - shape[3], shape[3]
                v = q - c
                near = np.clip(v, -h, h)
                d = v - near
                l = np.linalg.norm(d, axis=-1)
                into = l < r
                deep = into & (l < 1e-6)                                       # mitten drin: nach oben heraus
                side = into & ~deep
                q[side] += d[side] / l[side][:, None] * (r - l[side])[:, None]
                q[deep, 1] = c[1] + h[1] + r
            hit |= into
        floor = q[..., 1] < 0.004
        q[floor, 1] = 0.004
        return hit | floor
    for _step in range(steps):
        speed = (pos - old) * 0.96
        old = pos.copy()
        pos = pos + speed
        pos[..., 1] -= 0.00055
        for _round in range(14):
            for a, b, rest, k in links:
                d = pos[b] - pos[a]
                l = np.linalg.norm(d, axis=-1)
                move = d * ((l - rest) / np.maximum(l, 1e-9) * 0.5 * k)[..., None] * 0.9
                if k == stiff:                                                 # Biegung: nur gegen Zusammenklappen
                    move *= (l < rest)[..., None]
                pos[a] += move
                pos[b] -= move
            pos[fixed, 0], pos[fixed, 2] = first[fixed, 0], first[fixed, 2]
            hit = push(pos)
        old[hit] = pos[hit] - (pos[hit] - old[hit]) * 0.25                     # Reibung
    return [[Vector(v) for v in row] for row in pos]


def cloth(p, grid, mat, thick=0.008, both=True, sub=1):
    """Stoffgitter als Fläche mit Saum; mat: Name oder Funktion (Spalte, Zeile) -> Name."""
    nz, nx = len(grid) - 1, len(grid[0]) - 1
    normals = []
    for j in range(nz + 1):
        line = []
        for i in range(nx + 1):
            du = grid[j][min(i + 1, nx)] - grid[j][max(i - 1, 0)]
            dv = grid[min(j + 1, nz)][i] - grid[max(j - 1, 0)][i]
            line.append(dv.cross(du).normalized())
        normals.append(line)
    if sum(n.y for line in normals for n in line) < 0:
        normals = [[-n for n in line] for line in normals]
    top = [[grid[j][i] + normals[j][i] * thick for i in range(nx + 1)] for j in range(nz + 1)]
    pick = mat if callable(mat) else (lambda _i, _j: mat)
    cells = {}
    for j in range(nz):
        for i in range(nx):
            cells.setdefault(pick(i, j), []).append((i, j))
    for name, list_ in cells.items():
        bm = bmesh.new()
        for i, j in list_:
            corners = ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))
            f = bm.faces.new([bm.verts.new(top[b][a]) for a, b in corners])
            f.normal_update()
            if f.normal.dot(normals[j][i]) < 0:
                f.normal_flip()
            if both:
                g = bm.faces.new([bm.verts.new(grid[b][a]) for a, b in corners])
                g.normal_update()
                if g.normal.dot(normals[j][i]) > 0:
                    g.normal_flip()
        p.merge(bm, name)
    # Saum rundum
    loop = [(i, 0) for i in range(nx)] + [(nx, j) for j in range(nz)] + [(i, nz) for i in range(nx, 0, -1)] + [(0, j) for j in range(nz, 0, -1)]
    mid = sum((grid[j][i] for i, j in loop), Vector()) / len(loop)
    for (a, b), (c, d) in zip(loop, loop[1:] + loop[:1]):
        bm = bmesh.new()
        f = bm.faces.new([bm.verts.new(v) for v in (top[b][a], top[d][c], grid[d][c], grid[b][a])])
        f.normal_update()
        if f.normal.dot(grid[b][a] - mid) < 0:
            f.normal_flip()
        p.merge(bm, pick(min(a, c, nx - 1), min(b, d, nz - 1)))
    bmesh.ops.remove_doubles(p.bm, verts=p.bm.verts, dist=2e-4)
    return p


# --- Sofaecke -----------------------------------------------------------------------------------

def sofa():
    """Durchgesessener Zweisitzer mit Bettzeug: hier wird auch geschlafen. 1,72 × 0,86 m."""
    p = Model("sofa")
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.turned([(0.0, 0.0), (0.0, 0.017), (0.074, 0.027), (0.08, 0.0)], "gar_walnut", (sx * 0.70, 0, sz * 0.31), "y", 10)
    p.box((0, 0.165, 0.0), (1.60, 0.18, 0.76), "gar_sofa_dark", 0.03)
    # Rückenlehne, oben etwas nach hinten geneigt
    p.box((0, 0.50, -0.29), (1.42, 0.62, 0.20), "gar_sofa", 0.08, (-0.13, 0, 0), 3)
    for sx in (-1, 1):
        p.box((sx * 0.765, 0.32, 0.0), (0.165, 0.42, 0.79), "gar_sofa", 0.035)
        p.turned([(-0.405, 0.0), (-0.405, 0.075), (-0.385, 0.096), (0.385, 0.096), (0.408, 0.08), (0.408, 0.0)], "gar_sofa", (sx * 0.775, 0.545, 0), "z", 18)
        p.turned([(0.406, 0.0), (0.406, 0.024), (0.413, 0.020), (0.415, 0.0)], "gar_walnut", (sx * 0.775, 0.545, 0), "z", 12)
    # Klebeband hält die rechte Lehne zusammen
    for z, tilt in ((0.20, 0.10), (0.26, -0.22)):
        with p.placed(at(0.775, 0.545, z, tilt)) as q:
            q.turned([(-0.024, 0.094), (-0.024, 0.0985), (0.024, 0.0985), (0.024, 0.094)], "steel", seg=18)

    def dent(v):
        if v.y > 0:
            v = v.copy()
            v.y += 0.018 * (1 - (v.x / 0.33) ** 2) * (1 - (v.z / 0.31) ** 2) - 0.055 * math.exp(-(v.x / 0.17) ** 2 - ((v.z + 0.02) / 0.17) ** 2)
        return v
    for sx in (-1, 1):
        puffy(p, at(sx * 0.342, 0.335, 0.075, 0, 0.02, sx * 0.012), (0.675, 0.185, 0.64), 0.055, "gar_sofa", (4, 1, 3), 2, dent)
        puffy(p, at(sx * 0.340, 0.615, -0.165, sx * -0.03, -0.24, sx * -0.02), (0.66, 0.42, 0.17), 0.065, "gar_sofa", (3, 2, 1), 2,
              lambda v: Vector((v.x, v.y, v.z * (1.25 - 0.45 * (v.x / 0.33) ** 2 - 0.35 * (v.y / 0.21) ** 2) if v.z > 0 else v.z)))
    solid = Model("tmp")
    solid.bm = p.bm.copy()
    # Kopfkissen lehnt an der rechten Lehne
    pillow(p, at(0.485, 0.535, 0.075) @ Matrix.Rotation(0.62, 4, "Z") @ Matrix.Rotation(-math.pi / 2, 4, "X"), 0.40, 0.52, 0.17,
           lambda i, _j: "paint" if i in (1, 5) else "white", 7, "white")
    # Pixelherz-Kissen links
    heart = ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]

    def pixel(i, j):
        r, c = 8 - j, i - 1
        return "gar_red" if 0 <= r < 6 and 0 <= c < 7 and heart[r][c] == "1" else "cream"
    pillow(p, at(-0.50, 0.605, 0.045, 0.42, -0.42), 0.38, 0.38, 0.15, pixel, 9, "cream")
    # Decke: fällt über Lehne und Sitz
    line = [(0.60, -0.435), (0.86, -0.445), (0.915, -0.39), (0.93, -0.22), (0.84, -0.02), (0.60, 0.10), (0.55, 0.40), (0.52, 0.52), (0.20, 0.54)]
    path = smooth_line([(0, y, z) for y, z in line], 8)
    lengths = [0.0]
    for a, b in zip(path, path[1:]):
        lengths.append(lengths[-1] + (b - a).length)

    def start(u, v):
        s = v * lengths[-1]
        k = next(i for i in range(1, len(lengths)) if lengths[i] >= s - 1e-6)
        q = path[k - 1].lerp(path[k], (s - lengths[k - 1]) / (lengths[k] - lengths[k - 1]))
        return (0.02 + (u - 0.5) * 0.62 - 0.10 * v, q.y + 0.012 * math.sin(u * 9.0 + v * 4.0), q.z)
    nx, nz = 11, 26
    grid = drape(start, nx, nz, [solid], 70, [(i, 0) for i in range(nx + 1)], 2.0)
    bands = ["gar_mustard", "gar_mustard", "gar_mustard", "cream", "gar_navy", "cream", "gar_mustard", "gar_mustard", "gar_mustard", "cream", "gar_red", "cream"]
    cloth(p, grid, lambda _i, j: bands[j % len(bands)], 0.011)
    p.build(SOFT)


def lamp():
    """Stehlampe vom Flohmarkt; der Schirm ist ein eigener Knoten und leuchtet abends."""
    p = Model("lamp")
    p.turned([(0.0, 0.0), (0.0, 0.135), (0.012, 0.142), (0.024, 0.13), (0.032, 0.04), (0.05, 0.016), (0.05, 0.0)], "gar_gold", axis="y", seg=22)
    p.rod((0, 0.03, 0), (0, 1.24, 0), 0.0105, "gar_gold", 10, 0.0)
    for y in (0.44, 0.86):
        p.turned([(-0.012, 0.0), (-0.012, 0.012), (0.0, 0.018), (0.012, 0.012), (0.012, 0.0)], "gar_gold", (0, y, 0), "y", 10)
    p.turned([(0.0, 0.0), (0.0, 0.022), (0.05, 0.02), (0.06, 0.0)], "ink", (0, 1.23, 0), "y", 12)
    p.rod((0.05, 1.25, 0.03), (0.055, 1.10, 0.033), 0.002, "gar_gold", 4, 0.0)
    p.turned([(-0.014, 0.0), (-0.008, 0.009), (0.004, 0.006), (0.01, 0.0)], "gar_red", (0.055, 1.095, 0.033), "y", 8)
    p.build(SOFT)
    s = Model("Shade", origin=(0, 1.34, 0), rot=(0.05, 0, 0.07), parent="lamp")
    with s.placed(at(0, 1.34, 0, 0, 0.05, 0.07)) as q:
        q.turned([(-0.115, 0.172), (-0.112, 0.176), (0.112, 0.112), (0.115, 0.108), (0.112, 0.105), (-0.112, 0.168)], "cream", axis="y", seg=26)
        for y, r in ((-0.112, 0.176), (0.112, 0.113)):
            q.torus((0, y, 0), r - 0.001, 0.0045, "gar_mustard", "y", 26, 5)
    s.build(SOFT)


def coffee_table():
    """Couchtisch aus einem alten Reifen mit Holzplatte. Ø 0,62 m, 0,34 m hoch."""
    p = Model("coffee_table")
    prof = [(-0.095, 0.185), (-0.1, 0.20), (-0.1, 0.245), (-0.088, 0.275), (-0.066, 0.29)]
    for a in (-0.03, 0.03):
        prof += [(a - 0.007, 0.294), (a - 0.005, 0.282), (a + 0.005, 0.282), (a + 0.007, 0.294)]
    prof += [(0.066, 0.29), (0.088, 0.275), (0.1, 0.245), (0.1, 0.20), (0.095, 0.185)]
    p.turned(prof, "tire", (0, 0.1, 0), "y", 30)
    for k in range(30):                                                        # Profilblöcke an der Schulter
        a = (k + 0.5) * TAU / 30
        with p.placed(at(0, 0, 0, a)) as q:
            for y in (0.026, 0.174):
                q.box((0, y, 0.283), (0.034, 0.026, 0.014), "tire", 0.0, (0.45 if y > 0.1 else -0.45, 0, 0))
    p.torus((0, 0.199, 0), 0.222, 0.004, "steel", "y", 30, 4)
    for k in range(3):
        a = k * TAU / 3 + 0.4
        p.turned([(0.17, 0.0), (0.17, 0.02), (0.31, 0.02), (0.31, 0.0)], "gar_walnut", (0.2 * math.cos(a), 0, 0.2 * math.sin(a)), "y", 10)
    plate(p, circle(0, 0, 0.315, 36), 0.306, 0.34, "wood", 0.0, "xz", 0.008)
    for x in (-0.158, -0.052, 0.052, 0.158):
        d = math.sqrt(0.305 ** 2 - x * x) * 2
        p.quads_xz([(x, 0, 0.004, d)], "gar_walnut", 0.3405)
    p.torus((0, 0.323, 0), 0.3155, 0.0045, "gar_walnut", "y", 36, 5)
    # Kaffeerand: Wer braucht schon Untersetzer
    disc_ring(p, 0.031, 0.036, 0.3409, "gar_walnut", 20)
    p.build(SOFT)


def controller():
    """Funk-Gamepad; liegt flach, Oberseite nach oben."""
    p = Model("controller")
    puffy(p, at(0, 0.020, -0.006), (0.150, 0.030, 0.064), 0.014, "tint", (2, 1, 1))
    for sx in (-1, 1):
        worm(p, [(sx * 0.052, 0.020, 0.004), (sx * 0.064, 0.019, 0.030), (sx * 0.072, 0.016, 0.052)], [0.0155, 0.0165, 0.0135], "tint", 10)
    for x, z in ((-0.024, 0.010), (0.024, 0.010)):
        p.turned([(0.033, 0.0), (0.033, 0.006), (0.042, 0.006), (0.045, 0.011), (0.048, 0.009), (0.048, 0.0)], "ink", (x, 0, z), "y", 10)
    for s in ((0.026, 0.008), (0.008, 0.026)):
        p.box((-0.052, 0.036, -0.008), (s[0], 0.006, s[1]), "ink", 0.0)
    for k, mat in enumerate(("gar_red", "damper", "pcb", "paint")):
        a = k * TAU / 4
        p.turned([(0.034, 0.0), (0.034, 0.0055), (0.039, 0.0048), (0.039, 0.0)], mat, (0.052 + 0.012 * math.cos(a), 0, -0.008 + 0.012 * math.sin(a)), "y", 8)
    for sx in (-1, 1):
        p.box((sx * 0.052, 0.024, -0.036), (0.034, 0.012, 0.012), "ink", 0.004, seg=1)
    p.build(SOFT)


CAN = [(0.004, 0.0195), (0.0, 0.0215), (0.004, 0.0238)]


def can_body(q, print_on=True):
    q.turned([(0.004, 0.0), *CAN, (0.011, 0.0262), (0.011, 0.0)], "steel", axis="y", seg=14)
    q.turned([(0.0105, 0.0), (0.0105, 0.0262), (0.112, 0.0262), (0.122, 0.0222), (0.122, 0.0)], "tint", axis="y", seg=14)
    q.turned([(0.1215, 0.0), (0.1215, 0.0222), (0.126, 0.0228), (0.128, 0.0215), (0.1245, 0.0195), (0.1245, 0.0)], "steel", axis="y", seg=14)
    for yaw in (0.0, math.pi) if print_on else ():
        with q.placed(at(0, 0, 0, yaw) @ Matrix.Translation((0, 0.062, 0.0266))) as f:
            tech.bolt(f, 0, 0, 0.062, "gar_mustard")


def cans():
    """Energydrink „Blitzbyte“: volle und zerdrückte Dose."""
    p = Model("can")
    can_body(p)
    p.box((0.004, 0.1262, 0), (0.017, 0.0016, 0.010), "steel", 0.0)
    p.build(SOFT)
    p = Model("can_crushed")
    with p.placed(at(0, 0.0245, 0.05, 0, -math.pi / 2)) as q:
        can_body(q, False)
        bmesh.ops.subdivide_edges(q.bm, edges=[e for e in q.bm.edges if (e.verts[0].co - e.verts[1].co).length > 0.08], cuts=4)
        for v in q.bm.verts:
            t = max(0.0, min(1.0, v.co.y / 0.126))
            pinch = math.sin(t * math.pi)
            v.co = Vector((v.co.x * (1 + 0.16 * pinch * math.sin(t * 15)) + 0.006 * pinch, 0.016 + v.co.y * 0.66, v.co.z * (1 - 0.34 * pinch * abs(math.cos(t * 9)))))
    p.build(SOFT)


def beanbag():
    """Sitzsack für den ersten Mitarbeiter, mit Sitzkuhle. Ø 0,74 m."""
    p = Model("beanbag")
    bm = bmesh.new()
    seg, rows = 30, 14
    rings = []
    for j in range(rows + 1):
        t = math.pi * j / rows
        ring = []
        for k in range(seg if 0 < j < rows else 1):
            a = k * TAU / seg
            q = Vector((math.sin(t) * math.sin(a), -math.cos(t), math.sin(t) * math.cos(a)))
            up = max(0.0, q.y)
            fat = 0.39 * (1.0 - 0.34 * up ** 1.5)                              # unten satt, oben schmal
            y = 0.20 + q.y * (0.20 if q.y < 0 else 0.30)
            back = 0.5 - 0.5 * q.z                                             # Lehne: hinten hoch und nach hinten geneigt
            y += 0.30 * up ** 1.3 * back ** 1.5
            v = Vector((q.x * fat, y, q.z * fat - 0.10 * up * back))
            dip = math.exp(-(v.x / 0.20) ** 2 - ((v.z - 0.10) / 0.17) ** 2) * up
            v.y -= 0.20 * dip
            crease = 1.0 - 0.10 * (abs(math.cos(a * 3)) ** 5) * math.sin(t) ** 0.7   # Nähte ziehen den Stoff ein
            v.x, v.z = v.x * crease, v.z * crease
            v.y = max(0.0 if v.y < 0.045 else v.y, 0.0)
            ring.append(bm.verts.new(v))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            f = (a[0], b[j], b[k]) if len(a) == 1 else (a[k], a[j], b[0]) if len(b) == 1 else (a[k], a[j], b[j], b[k])
            bm.faces.new(f)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "tint")
    top = max((v.co for v in p.bm.verts), key=lambda v: v.y).copy()             # Trageschlaufe am Zipfel
    p.tube(smooth_line([(-0.045, top.y - 0.022, top.z), (-0.036, top.y + 0.022, top.z - 0.012), (0.036, top.y + 0.022, top.z - 0.012), (0.045, top.y - 0.022, top.z)], 3), 0.011, "ink", 6, 0.4)
    p.build(75.0)


def rug_round():
    """Runder geflochtener Teppich, 1 cm hoch, ohne Kollision."""
    p = Model("rug_round")
    mats = ["gar_navy", "cream", "gar_mustard", "cream", "gar_navy", "cream", "gar_red", "cream", "gar_navy"]
    r = 0.0
    for i, mat in enumerate(mats):
        w = 0.13 if i == 0 else 0.05 if mat == "cream" else 0.105
        disc_ring(p, r, r + w, 0.021, mat, 40)
        r += w
    disc_ring(p, r, r + 0.02, 0.021, "gar_navy", 40, 0.008)
    p.build(SOFT)


# --- Fernsehen ----------------------------------------------------------------------------------

def tv():
    """Röhrenfernseher auf einer Weinkiste mit Konsole und Spielen. Das Bild setzt das Spiel davor."""
    p = Model("tv")
    # Kiste, vorn offen: 0,66 × 0,40 × 0,46
    for y, h in ((0.012, 0.024), (0.388, 0.024)):
        for k in range(3):
            soft(p, (0, y, -0.153 + k * 0.153), (0.66, h, 0.149), "wood", 0.005)
    for sx in (-1, 1):
        for k in range(3):
            soft(p, (sx * 0.319, 0.2, -0.153 + k * 0.153), (0.022, 0.352, 0.147), "wood", 0.005)
        for z in (-0.2, 0.2):
            soft(p, (sx * 0.334, 0.2, z), (0.014, 0.39, 0.04), "gar_walnut", 0.004)
    p.box((0, 0.2, -0.222), (0.62, 0.352, 0.012), "gar_walnut", 0.0)
    # Konsole mit Modul, daneben Spielehüllen
    plate(p, rect(-0.10, 0, 0.23, 0.17), 0.024, 0.082, "enclosure", 0.018, "xz", 0.007)
    soft(p, (-0.10, 0.084, -0.02), (0.13, 0.006, 0.03), "ink", 0.002)
    soft(p, (-0.10, 0.112, -0.02), (0.11, 0.06, 0.018), "gar_red", 0.004)
    p.quads([(-0.10, 0.118, 0.07, 0.03)], "white", -0.0105)
    p.box((-0.17, 0.05, 0.085), (0.03, 0.012, 0.004), "led", 0.0)
    for x in (-0.12, -0.07):
        p.cyl((x, 0.05, 0.085), 0.009, 0.006, "ink", "z", seg=10, r=0.0)
    x = 0.085
    for w, h, mat in ((0.024, 0.19, "gar_navy"), (0.022, 0.19, "pcb"), (0.024, 0.19, "gar_red"), (0.022, 0.19, "damper"), (0.024, 0.18, "ink"), (0.022, 0.19, "paint")):
        soft(p, (x, 0.024 + h / 2, -0.02), (w - 0.002, h, 0.14), mat, 0.003)
        p.quads([(x, 0.024 + h * 0.62, w * 0.5, h * 0.42)], "white", 0.0508)
        x += w
    with p.placed(at(x + 0.02, 0.112, -0.02, 0, 0, 0.20)) as q:                # eine lehnt schräg
        soft(q, (0, 0, 0), (0.021, 0.18, 0.14), "gar_mustard", 0.003)
    # Fernseher: Holzgehäuse, hinten schmaler
    y = 0.665
    for sx in (-1, 1):
        for z in (-0.12, 0.13):
            p.cyl((sx * 0.2, 0.41, z), 0.02, 0.02, "ink", "y", seg=10, r=0.003)
    rings = []
    for z, w, h, dy, r in ((-0.225, 0.26, 0.20, -0.05, 0.04), (-0.215, 0.29, 0.23, -0.05, 0.05), (-0.10, 0.44, 0.36, -0.018, 0.06), (-0.045, 0.545, 0.468, 0.0, 0.035),
                           (0.176, 0.565, 0.485, 0.0, 0.03), (0.19, 0.55, 0.47, 0.0, 0.026)):
        rings.append([(a, y + dy + b, z) for a, b in rounded(rect(0, 0, w, h), r, 4)])
    p.loft(rings, "gar_walnut")
    for k in range(5):                                                         # Lüftungsschlitze
        p.box((0, y + 0.20 - 0.003 * k, -0.085 - 0.022 * k), (0.24, 0.012, 0.007), "ink", 0.0, (-0.5, 0, 0))
    plate(p, rect(0, y, 0.515, 0.435), 0.186, 0.198, "ink", 0.026, bevel=0.004)
    # Bildröhre: weich ausgeformter Rahmen, das Glas sitzt dahinter
    with p.placed(at(-0.058, y, 0.0)) as q:
        q.plate(rect(0, 0, 0.362, 0.288), "gar_screen", 0.198, 0.1985, 0.03, 4)
        inner, outer = rounded(rect(0, 0, 0.352, 0.278), 0.035, 4), rounded(rect(0, 0, 0.388, 0.314), 0.045, 4)
        bm = bmesh.new()
        rows = [[bm.verts.new((a, b, z)) for a, b in ring] for ring, z in ((outer, 0.197), (lib.inset(outer, 0.004), 0.214), (lib.inset(inner, -0.004), 0.214), (inner, 0.199))]
        for a, b in zip(rows, rows[1:]):
            for k in range(len(a)):
                j = (k + 1) % len(a)
                bm.faces.new((a[k], a[j], b[j], b[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if sum(f.normal.z for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        q.merge(bm, "dark")
    for yy, a in ((y + 0.145, 0.6), (y + 0.062, -0.9)):
        p.turned([(0.197, 0.0), (0.197, 0.034), (0.202, 0.034), (0.204, 0.027), (0.222, 0.024), (0.225, 0.02), (0.225, 0.0)], "steel", (0.197, yy, 0), "z", 18)
        with p.placed(at(0.197, yy, 0.2255, 0, 0, a)) as q:
            q.box((0, 0.011, 0), (0.005, 0.017, 0.003), "gar_red", 0.0)
    for k in range(6):
        p.box((0.197, y - 0.04 - k * 0.02, 0.199), (0.062, 0.008, 0.005), "steel", 0.0)
    p.turned([(0.197, 0.0), (0.197, 0.007), (0.203, 0.005), (0.203, 0.0)], "led", (0.197, y - 0.178, 0), "z", 8)
    # Zimmerantenne, mit Alufolie nachgeholfen
    p.turned([(0.0, 0.0), (0.0, 0.045), (0.02, 0.035), (0.034, 0.012), (0.034, 0.0)], "ink", (-0.13, y + 0.232, 0.03), "y", 14)
    root = Vector((-0.13, y + 0.26, 0.03))
    tips = [root + Vector(d) for d in ((-0.25, 0.24, 0.0), (0.12, 0.29, 0.02))]
    for tip in tips:
        p.rod(root, tip, 0.0035, "steel", 6, 0.0)
        p.merge(lib.ball(0.009), "steel", Matrix.Translation(tip))
    foil = lib.ball(0.032)
    for i, v in enumerate(foil.verts):
        v.co *= 0.8 + 0.35 * ((i * 7919) % 13) / 13
    p.merge(foil, "lining", Matrix.Translation(root.lerp(tips[0], 0.72)))
    p.build(SOFT)


# --- Küche --------------------------------------------------------------------------------------

def fridge():
    """Runder Retro-Kühlschrank mit Gefrierfach, Magneten und Zetteln. 0,56 × 0,88 × 0,56 m."""
    p = Model("fridge")
    for sx in (-1, 1):
        for z in (-0.2, 0.19):
            p.cyl((sx * 0.22, 0.015, z), 0.022, 0.03, "ink", "y", seg=10, r=0.003)
    p.box((0, 0.455, -0.035), (0.56, 0.85, 0.48), "paint", 0.06, seg=3)
    p.box((0, 0.455, 0.20), (0.525, 0.80, 0.02), "ink", 0.008, seg=1)                  # Dichtung
    p.box((0, 0.045, 0.19), (0.46, 0.03, 0.02), "ink", 0.004, seg=1)
    front = 0.264
    for y0, y1 in ((0.075, 0.625), (0.637, 0.875)):
        p.box((0, (y0 + y1) / 2, 0.235), (0.552, y1 - y0, 0.058), "paint", 0.026, seg=3)
    for y0, y1 in ((0.44, 0.58), (0.67, 0.77)):                                        # Griffe
        pts = smooth_line([(0.205, y0, front - 0.004), (0.205, y0 + 0.008, front + 0.026), (0.205, (y0 + y1) / 2, front + 0.036),
                           (0.205, y1 - 0.008, front + 0.026), (0.205, y1, front - 0.004)], 3)
        p.tube(pts, 0.0095, "steel", 8)
        for y in (y0, y1):
            p.cyl((0.205, y, front + 0.001), 0.016, 0.006, "steel", "z", seg=12, r=0.002)
    plate(p, rect(-0.12, 0.80, 0.20, 0.036), front - 0.002, front + 0.004, "steel", 0.012)    # Typenschild
    # Zettel und Magnete; Texte setzt das Spiel
    for x, y, w, h, roll, mat, pin in ((-0.13, 0.50, 0.17, 0.14, 0.05, "damper", "gar_red"), (0.045, 0.41, 0.13, 0.17, -0.06, "white", "pcb"),
                                       (-0.145, 0.275, 0.15, 0.12, -0.03, "white", "paint")):
        with p.placed(at(x, y, front + 0.0012, 0, 0, roll)) as q:
            q.plate(rect(0, 0, w, h), mat, 0.0, 0.0012)
            q.turned([(0.001, 0.0), (0.001, 0.014), (0.009, 0.014), (0.012, 0.010), (0.012, 0.0)], pin, (0, h / 2 - 0.016, 0), "z", 12)
    # Foto vom Team (zwei Blobs), Rakete, Banane
    with p.placed(at(0.05, 0.245, front + 0.0012, 0, 0, 0.08)) as q:
        q.plate(rect(0, 0, 0.10, 0.115), "white", 0.0, 0.0012)
        with q.placed(Matrix.Translation((0, 0.008, 0.0012))) as f:
            f.ink(rect(0, 0, 0.084, 0.08), "bezel")
            for x, y, r, m in ((-0.016, -0.012, 0.026, "spring"), (0.02, -0.016, 0.022, "pcb")):
                f.ink([(x + r * math.cos(a), max(-0.04, y + r * 1.15 * math.sin(a))) for a in [k * TAU / 16 for k in range(16)]], m, 2)
                for s in (-1, 1):
                    f.ink(circle(x + s * r * 0.34, y + r * 0.3, r * 0.13, 8), "ink", 3)
        q.turned([(0.001, 0.0), (0.001, 0.012), (0.009, 0.010), (0.009, 0.0)], "gar_mustard", (0, 0.05, 0), "z", 10)
    with p.placed(at(-0.215, 0.70, front + 0.001, 0, 0, 0.5)) as q:
        q.plate([(0.035 * math.cos(a), 0.035 * math.sin(a)) for a in [math.pi * (1.1 + 0.8 * k / 8) for k in range(9)]]
                + [(0.05 * math.cos(a), 0.016 + 0.034 * math.sin(a)) for a in [math.pi * (1.85 - 0.7 * k / 6) for k in range(7)]], "damper", 0.0, 0.007)
    with p.placed(at(0.075, 0.71, front + 0.001, 0, 0, -0.5)) as q:
        q.plate([(-0.014, -0.03), (0.014, -0.03), (0.017, 0.008), (0.010, 0.030), (0.0, 0.042), (-0.010, 0.030), (-0.017, 0.008)], "white", 0.0, 0.007)
        q.plate([(-0.030, -0.036), (-0.013, -0.022), (-0.013, -0.004), (-0.028, -0.018)], "gar_red", 0.0, 0.006)
        q.plate([(0.013, -0.022), (0.030, -0.036), (0.028, -0.018), (0.013, -0.004)], "gar_red", 0.0, 0.006)
        q.plate(circle(0, 0.010, 0.007, 10), "paint", 0.007, 0.0085)
    p.build(SOFT)


def coffee_maker():
    """Filtermaschine im Dauerbetrieb. 0,22 × 0,33 × 0,26 m."""
    p = Model("coffee_maker")
    p.box((0, 0.022, 0.0), (0.21, 0.044, 0.25), "ink", 0.016)
    p.box((0, 0.17, -0.085), (0.19, 0.28, 0.08), "ink", 0.018)
    p.box((0, 0.285, 0.0), (0.21, 0.085, 0.25), "ink", 0.022)
    p.box((0, 0.334, -0.03), (0.16, 0.014, 0.12), "dark", 0.006, seg=1)
    p.turned([(0.195, 0.0), (0.195, 0.030), (0.235, 0.062), (0.248, 0.064), (0.248, 0.0)], "gar_red", (0, 0, 0.03), "y", 18)
    p.turned([(0.044, 0.0), (0.044, 0.062), (0.050, 0.062), (0.052, 0.056), (0.052, 0.0)], "steel", (0, 0, 0.03), "y", 20)
    # Kanne: unten Kaffee, darüber Glas, Griff und Deckel
    p.turned([(0.0545, 0.0), (0.0545, 0.0535), (0.075, 0.0675), (0.103, 0.0655), (0.103, 0.0)], "gar_coffee", (0, 0, 0.03), "y", 20)
    p.turned([(0.103, 0.0), (0.103, 0.0650), (0.145, 0.045), (0.16, 0.044), (0.16, 0.040), (0.145, 0.040), (0.145, 0.0)], "glass", (0, 0, 0.03), "y", 20)
    p.turned([(0.158, 0.0), (0.158, 0.047), (0.17, 0.045), (0.176, 0.02), (0.176, 0.0)], "ink", (0, 0, 0.03), "y", 18)
    p.tube(smooth_line([(0, 0.155, 0.072), (0, 0.158, 0.110), (0, 0.120, 0.122), (0, 0.082, 0.094)], 4), 0.009, "ink", 8)
    p.box((0.062, 0.024, 0.1255), (0.026, 0.016, 0.004), "rear", 0.003, seg=1)
    p.quads([(-0.045, 0.024, 0.07, 0.010)], "steel", 0.1256)
    for k in range(4):                                                         # Wasserstand
        p.quads([(0.065, 0.268 + k * 0.012, 0.018 - 0.006 * (k % 2), 0.0025)], "white", 0.1256)
    p.build(SOFT)


def mug():
    p = Model("mug")
    p.turned([(0.0, 0.0), (0.0, 0.034), (0.006, 0.039), (0.088, 0.041), (0.092, 0.038), (0.088, 0.035), (0.074, 0.034), (0.074, 0.0)], "tint", axis="y", seg=18)
    p.turned([(0.0735, 0.0), (0.0735, 0.0345), (0.0745, 0.0345), (0.0745, 0.0)], "gar_coffee", axis="y", seg=16)
    p.tube(smooth_line([(0.038, 0.074, 0), (0.063, 0.070, 0), (0.066, 0.036, 0), (0.037, 0.022, 0)], 4), 0.0065, "tint", 7)
    p.build(SOFT)


def champagne():
    """Sekt aus der Seed-Runde, dazu zwei Zahnputzbecher."""
    p = Model("champagne")
    p.turned([(0.0, 0.0), (0.0, 0.038), (0.008, 0.042), (0.15, 0.042), (0.185, 0.034), (0.225, 0.018), (0.245, 0.0145), (0.285, 0.0145), (0.285, 0.0)], "gar_bottle", axis="y", seg=18)
    p.turned([(0.222, 0.0193), (0.222, 0.0205), (0.245, 0.0163), (0.286, 0.0163), (0.292, 0.0125), (0.292, 0.0)], "gar_gold", axis="y", seg=18)
    p.turned([(0.05, 0.0), (0.05, 0.0428), (0.125, 0.0428), (0.125, 0.0)], "cream", axis="y", seg=18)
    with p.placed(at(0, 0.0875, 0.0432)) as q:
        q.ink(circle(0, 0, 0.018, 16), "gar_gold")
        q.ink([(0.013 * (1.0 if k % 2 == 0 else 0.42) * math.sin(k * math.pi / 5), 0.013 * (1.0 if k % 2 == 0 else 0.42) * math.cos(k * math.pi / 5)) for k in range(10)], "white", 2)
    for x, z, m in ((0.085, 0.03, "gar_red"), (0.125, -0.035, "paint")):
        p.turned([(0.0, 0.0), (0.0, 0.022), (0.085, 0.031), (0.088, 0.031), (0.088, 0.028), (0.03, 0.022), (0.03, 0.0)], m, (x, 0, z), "y", 14)
        p.turned([(0.062, 0.0), (0.062, 0.0262), (0.063, 0.0262), (0.063, 0.0)], "gar_gold", (x, 0, z), "y", 14)
    with p.placed(at(-0.075, 0.013, 0.04, 0.6, 0, math.pi / 2)) as q:           # Korken
        q.turned([(-0.018, 0.0), (-0.018, 0.011), (0.002, 0.010), (0.006, 0.014), (0.016, 0.014), (0.020, 0.008), (0.020, 0.0)], "card", axis="y", seg=12)
    p.build(SOFT)


def pizza_box(p, w=0.40, d=0.40, h=0.045, lid="card"):
    soft(p, (0, h / 2, 0), (w, h, d), lid, 0.005)
    for s in (1, -1):                                                          # Deckelkante
        p.box((0, h * 0.60, s * d / 2), (w - 0.012, 0.0025, 0.0016), "gar_walnut", 0.0)
        p.box((s * w / 2, h * 0.60, 0), (0.0016, 0.0025, d - 0.012), "gar_walnut", 0.0)


def pizza_print(q):
    """Aufdruck: Pizzastück im Kreis."""
    q.ink(circle(0, 0, 0.125, 28), "gar_red")
    q.ink([(-0.055, 0.055), (0.0, 0.066), (0.055, 0.055), (0.0, -0.085)], "damper", 2)
    q.ink([(-0.066, 0.052), (-0.060, 0.076), (0.0, 0.088), (0.060, 0.076), (0.066, 0.052), (0.0, 0.066)], "white", 3)
    for x, y, r in ((-0.018, 0.034, 0.013), (0.022, 0.028, 0.012), (0.002, -0.022, 0.012)):
        q.ink(circle(x, y, r, 12), "gar_red", 3)


def pizza_tower():
    """Schiefer Turm aus Trainingsnächten: acht Kartons, obendrauf das letzte Stück."""
    p = Model("pizza_tower")
    y = 0.0
    turns = (0.10, -0.16, 0.05, 0.33, -0.08, 0.20, -0.28, 0.12)
    for i, a in enumerate(turns):
        dx, dz = 0.022 * math.sin(i * 1.7), 0.018 * math.cos(i * 2.3)
        with p.placed(at(dx, y, dz, a)) as q:
            pizza_box(q, lid="cream" if i in (2, 5) else "card")
            if i == len(turns) - 1:
                with q.on("+y", (0, 0.045, 0)) as f:
                    pizza_print(f)
                with q.placed(at(0.12, 0.0462, 0.10, 0.9)) as s:               # Serviette mit Stück
                    s.box((0, 0.001, 0), (0.15, 0.002, 0.15), "white", 0.0, (0, 0.3, 0))
                    plate(s, [(-0.055, -0.06), (0.055, -0.06), (0.0, 0.085)], 0.002, 0.012, "damper", 0.0, "xz")
                    s.rod((-0.052, 0.012, -0.062), (0.052, 0.012, -0.062), 0.012, "wood", 8, 0.004)
                    for x, z in ((-0.02, -0.03), (0.022, -0.02), (0.0, 0.025)):
                        s.cyl((x, 0.0135, z), 0.012, 0.004, "gar_red", "y", seg=10, r=0.0)
        y += 0.0465
    p.build(SOFT)


# --- Umzugskartons ------------------------------------------------------------------------------

def carton_closed():
    """Zugeklebter Umzugskarton, 0,50 × 0,36 × 0,38 m; Beschriftung setzt das Spiel."""
    p = Model("carton_closed")
    soft(p, (0, 0.18, 0), (0.50, 0.36, 0.38), "card", 0.010)
    p.box((0, 0.3605, 0), (0.488, 0.0015, 0.003), "gar_walnut", 0.0)
    p.box((0, 0.361, 0), (0.502, 0.002, 0.058), "tape", 0.0)
    for s in (-1, 1):
        p.box((s * 0.2505, 0.325, 0), (0.002, 0.075, 0.058), "tape", 0.0)
        with p.on("+x" if s > 0 else "-x", (s * 0.25, 0.235, 0)) as q:
            q.ink(rounded(rect(0, 0, 0.09, 0.028), 0.0139, 4), "gar_walnut", 2)
    with p.on("+z", (0.165, 0.075, 0.19)) as q:
        tech.icon_this_way_up(q, 0, 0, 0.07)
    p.build(SOFT)


def carton_open():
    """Offener Karton: Teddy, Posterrollen und ein Lampenschirm schauen heraus."""
    p = Model("carton_open")
    w, h, d, t = 0.50, 0.33, 0.38, 0.006
    p.box((0, 0.004, 0), (w, 0.008, d), "card", 0.0)
    for s in (-1, 1):
        p.box((0, h / 2, s * (d - t) / 2), (w, h, t), "card", 0.0)
        p.box((s * (w - t) / 2, h / 2, 0), (t, h, d), "card", 0.0)
        with p.placed(at(0, h, s * (d / 2 - 0.003), 0, s * 2.05)) as q:         # Klappen hängen nach außen
            q.box((0, 0.085, 0), (w - 0.01, 0.17, t), "card", 0.0)
        with p.placed(at(s * (w / 2 - 0.003), h, 0, 0, 0, -s * 1.75)) as q:
            q.box((0, 0.085, 0), (t, 0.17, d - 0.01), "card", 0.0)
    p.box((0, 0.215, 0), (w - 0.014, 0.01, d - 0.014), "gar_navy", 0.0)         # zerknüllte Decke als Füllung
    puffy(p, at(0.03, 0.235, 0.03, 0.2, 0.05), (0.40, 0.09, 0.30), 0.04, "gar_navy", (4, 1, 3), 2,
          lambda v: Vector((v.x, v.y + 0.012 * math.sin(v.x * 31) + 0.010 * math.sin(v.z * 27 + v.x * 12), v.z)))
    # Teddy
    with p.placed(at(-0.11, 0.30, 0.055, 0.25, -0.12)) as q:
        for c, r, m in (((0, 0.0, 0), 0.075, "gar_ginger_dark"), ((0, 0.115, 0.012), 0.064, "gar_ginger_dark"), ((0, 0.100, 0.062), 0.028, "cream")):
            q.merge(_ball(r, 2), m, Matrix.Translation(c) @ Matrix.Diagonal(Vector((1.0, 0.94, 0.86, 1.0))))
        for s in (-1, 1):
            q.merge(_ball(0.025, 1), "gar_ginger_dark", Matrix.Translation((s * 0.047, 0.165, 0.0)) @ Matrix.Diagonal(Vector((1, 1, 0.6, 1))))
            q.merge(_ball(0.007, 1), "ink", Matrix.Translation((s * 0.024, 0.128, 0.062)))
            worm(q, [(s * 0.06, 0.035, 0.03), (s * 0.095, 0.0, 0.07), (s * 0.10, -0.03, 0.105)], [0.026, 0.024, 0.022], "gar_ginger_dark", 8)
        q.merge(_ball(0.009, 1), "ink", Matrix.Translation((0, 0.108, 0.089)))
    # Posterrollen, Tennisschläger
    for x, z, a, b, l, m in ((0.15, -0.09, 0.12, -0.10, 0.52, "white"), (0.195, -0.04, -0.05, -0.22, 0.44, "damper")):
        with p.placed(at(x, 0.12, z, 0, a, b)) as q:
            q.turned([(0.0, 0.0), (0.0, 0.023), (l, 0.023), (l, 0.019), (l - 0.03, 0.019), (l - 0.03, 0.0)], m, axis="y", seg=12)
            q.torus((0, l * 0.75, 0), 0.0235, 0.003, "gar_red", "y", 12, 4)
    with p.placed(at(0.035, 0.12, -0.12, 0.15, -0.10, 0.20)) as q:
        pts = [(0.085 * math.sin(a), 0.43 - 0.115 * math.cos(a), 0) for a in [k * TAU / 20 for k in range(21)]]
        q.tube(pts, 0.0075, "gar_red", 6)
        q.rod((0, 0.0, 0), (0, 0.32, 0), 0.010, "gar_walnut", 8, 0.0)
        for k in range(-3, 4):
            x = k * 0.021
            y = 0.115 * math.sqrt(max(0.0, 1 - (x / 0.085) ** 2)) * 0.97
            q.box((x, 0.43, 0), (0.0025, 2 * y, 0.0025), "white", 0.0)
            yy = k * 0.029
            x2 = 0.085 * math.sqrt(max(0.0, 1 - (yy / 0.115) ** 2)) * 0.97
            q.box((0, 0.43 + yy, 0), (2 * x2, 0.0025, 0.0025), "white", 0.0)
    p.build(SOFT)


def _ball(radius, sub=2):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=radius)
    return bm


# --- Katze --------------------------------------------------------------------------------------

def cat_box():
    """Katzenbett aus einem Serverkarton, vorn aufgeschnitten, mit Decke. 0,60 × 0,24 × 0,46 m."""
    p = Model("cat_box")
    w, h, d, t = 0.60, 0.235, 0.46, 0.008
    p.box((0, 0.005, 0), (w, 0.01, d), "card", 0.0)
    back = [(-w / 2, 0.0), (w / 2, 0.0), (w / 2, h), (-w / 2, h)]
    front = [(-w / 2, 0.0), (w / 2, 0.0), (w / 2, h), (w / 2 - 0.085, h), (w / 2 - 0.15, 0.10), (-w / 2 + 0.15, 0.10), (-w / 2 + 0.085, h), (-w / 2, h)]
    plate(p, back, -d / 2, -d / 2 + t, "card")
    plate(p, front, d / 2 - t, d / 2, "card", [0, 0, 0.006, 0.03, 0.05, 0.05, 0.03, 0.006], seg=3)
    for s in (-1, 1):
        p.box((s * (w - t) / 2, h / 2, 0), (t, h, d - 2 * t), "card", 0.0)
        with p.on("+x" if s > 0 else "-x", (s * w / 2, 0.11, 0)) as q:
            tech.icon_server(q, 0, 0, 0.10)
    with p.on("+z", (-w / 2 + 0.055, 0.075, d / 2)) as q:
        tech.icon_fragile(q, 0, 0, 0.075)
    with p.on("+z", (w / 2 - 0.055, 0.075, d / 2)) as q:
        tech.icon_this_way_up(q, 0, 0, 0.055)

    def nest(v):
        r = math.hypot(v.x / 0.27, v.z / 0.20)
        lift = 0.075 * min(1.0, r) ** 3 - 0.012
        return Vector((v.x, v.y + (lift + 0.008 * math.sin(v.x * 28 + v.z * 9)) * (1 if v.y > 0 else 0), v.z))
    puffy(p, at(0, 0.058, 0), (0.575, 0.095, 0.435), 0.045, "gar_navy", (6, 1, 5), 2, nest)
    # Napf davor: leer, wie immer
    p.build(SOFT)


def cat():
    """Rote Katze, zusammengerollt; Ursprung auf der Decke. Das Ohr ist ein eigener Knoten und zuckt."""
    p = Model("cat")

    def stripes(i):
        return "gar_ginger_dark" if 5 < i < 21 and i % 3 == 0 else "gar_ginger"
    # Rumpf: liegt als dicker Bogen um den Schwanz herum
    R = 0.098
    pts, radii = [], []
    n = 24
    for k in range(n + 1):
        t = k / n
        a = math.radians(-58 + 268 * t)
        fat = 0.050 + 0.030 * math.sin(math.pi * min(1.0, t * 1.15 + 0.05)) ** 0.8 + 0.010 * t
        pts.append((R * 1.30 * math.cos(a), fat * 0.93, -R * 0.95 * math.sin(a)))
        radii.append(fat)
    worm(p, pts, radii, stripes, 14)
    # Schwanz legt sich vorn um den Körper bis zur Nase
    tail = smooth_line([(-0.115, 0.045, 0.045), (-0.10, 0.036, 0.115), (-0.02, 0.030, 0.158), (0.07, 0.030, 0.152), (0.125, 0.034, 0.118)], 4)
    worm(p, tail, [0.030 - 0.009 * k / len(tail) for k in range(len(tail))], lambda i: "cream" if i > len(tail) - 3 else "gar_ginger_dark" if i % 5 in (0, 1) and i > 2 else "gar_ginger", 9)
    # Hinterpfote und Vorderpfoten
    worm(p, [(-0.03, 0.030, 0.085), (0.03, 0.024, 0.105)], [0.026, 0.021], "cream", 8)
    # Kopf ruht auf den Pfoten
    head = at(0.098, 0.082, 0.062, 0.62, 0.30, -0.10)
    with p.placed(head) as q:
        q.merge(_ball(0.064, 3), "gar_ginger", Matrix.Diagonal(Vector((1.10, 0.90, 0.98, 1.0))))
        q.merge(_ball(0.030, 2), "cream", Matrix.Translation((0, -0.020, 0.045)) @ Matrix.Diagonal(Vector((1.15, 0.75, 0.9, 1.0))))
        q.merge(_ball(0.0075, 1), "spring", Matrix.Translation((0, -0.006, 0.0715)) @ Matrix.Diagonal(Vector((1.2, 0.8, 0.7, 1.0))))
        for s in (-1, 1):
            # geschlossene Augen: kleine Bögen nach unten
            arc = [(s * 0.027 + 0.014 * math.cos(a), 0.010 - 0.009 * math.sin(a), 0.0) for a in [math.pi * k / 6 for k in range(7)]]
            q.tube([(x, y, 0.0635 * math.sqrt(max(0.05, 1 - (x / 0.0705) ** 2 - (y / 0.058) ** 2)) - 0.0008) for x, y, _z in arc], 0.0022, "ink", 5)
            for k in (-1, 1):
                q.rod((s * 0.026, -0.018 + 0.002 * k, 0.062), (s * 0.075, -0.016 + 0.012 * k, 0.050), 0.0008, "white", 3, 0.0)
        for x in (-0.018, 0.0, 0.018):                                         # Stirnstreifen
            q.tube([(x, 0.032, 0.0545 - abs(x) * 0.2), (x * 1.15, 0.047, 0.036 - abs(x) * 0.15), (x * 1.2, 0.0558, 0.012)], 0.0042, "gar_ginger_dark", 5)
        _ear(q, -1)
    p.build(60.0)
    e = Model("Ear", origin=tuple((head @ Vector((0.040, 0.040, 0.0)))), rot=(0.30, 0.62, -0.10), parent="cat")
    with e.placed(head) as q:
        _ear(q, 1)
    e.build(60.0)


def _ear(q, s):
    base = [(s * 0.018, 0.046, 0.020), (s * 0.062, 0.022, 0.012), (s * 0.052, 0.030, -0.022), (s * 0.022, 0.050, -0.014)]
    tip = Vector((s * 0.058, 0.092, 0.004))
    bm = bmesh.new()
    ring = [bm.verts.new(v) for v in base]
    mid = [bm.verts.new(Vector(v).lerp(tip, 0.6) + (Vector(v) - sum((Vector(b) for b in base), Vector()) / 4) * 0.12) for v in base]
    top = bm.verts.new(tip)
    for k in range(4):
        j = (k + 1) % 4
        bm.faces.new((ring[k], ring[j], mid[j], mid[k]))
        bm.faces.new((mid[k], mid[j], top))
    bm.faces.new(ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    q.merge(bm, "gar_ginger")
    a, b = Vector(base[0]), Vector(base[1])
    inner = [a.lerp(b, 0.22).lerp(tip, 0.06), a.lerp(b, 0.78).lerp(tip, 0.06), a.lerp(b, 0.5).lerp(tip, 0.80)]
    out = (b - a).cross(tip - a)
    out = (out if out.z > 0 else -out).normalized() * 0.0016
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new(v + out) for v in inner])
    f.normal_update()
    if f.normal.dot(out) < 0:
        f.normal_flip()
    q.merge(bm, "spring")


# --- Garagenkram --------------------------------------------------------------------------------

def mower():
    """Rasenmäher des Vermieters unter der Plane: Der Stoff fällt per Simulation. 0,60 × 0,95 × 1,06 m."""
    shapes = [("box", (0, 0.20, 0.12), (0.46, 0.24, 0.62), 0.06), ("box", (0, 0.42, 0.14), (0.28, 0.30, 0.28), 0.05), ("capsule", (0, 0.56, 0.14), (0, 0.60, 0.14), 0.05)]
    for sx in (-1, 1):
        shapes.append(("capsule", (sx * 0.17, 0.24, -0.16), (sx * 0.19, 0.80, -0.42), 0.055))
        shapes.append(("capsule", (sx * 0.27, 0.10, 0.32), (sx * 0.30, 0.10, 0.32), 0.11))
    shapes.append(("capsule", (-0.20, 0.82, -0.43), (0.20, 0.82, -0.43), 0.065))
    p = Model("mower")
    nx, nz = 26, 38

    def start(u, v):
        return ((u - 0.5) * 1.06, 0.91 + 0.003 * math.sin(u * 14 + v * 5), 0.70 - v * 1.66)
    bar = round((0.70 + 0.43) / 1.66 * nz)
    grid = settle(start, nx, nz, shapes, [(i, bar) for i in range(9, 18)])
    eyelet = {(1, 1), (nx - 2, 1), (1, nz - 2), (nx - 2, nz - 2)}
    cloth(p, grid, lambda i, j: "gar_gold" if (i, j) in eyelet else "gar_tarp", 0.006, True)
    # Zettel des Vermieters auf der Seite zum Raum (+x); die Lage steht auch in garage_plan.gd
    best = None
    for j in range(2, nz - 2):
        for i in range(nx // 2, nx - 3):
            n = (grid[j + 2][i] - grid[j - 2][i]).cross(grid[j][i + 2] - grid[j][i - 2]).normalized()
            n = n if n.x > 0 else -n
            miss = (grid[j][i] - Vector((0.30, 0.46, 0.02))).length + (1.0 - n.x) * 0.5
            if best is None or miss < best[0]:
                best = (miss, grid[j][i], n)
    spot, n = best[1] + best[2] * 0.016, best[2]
    yaw, pitch = math.atan2(n.x, n.z), -math.asin(n.y)
    print("MOWER_NOTE", [round(v, 3) for v in spot], round(yaw, 3), round(pitch, 3))
    with p.placed(at(*spot, yaw, pitch, 0.06)) as q:
        q.box((0, 0, 0), (0.20, 0.15, 0.004), "white", 0.0)
        q.box((0, 0.072, 0.003), (0.07, 0.026, 0.002), "tape", 0.0, (0, 0, -0.1))
    # Was unter dem Saum herausschaut: Gehäuse, Holme, vier Räder
    p.box((0, 0.17, 0.12), (0.42, 0.14, 0.58), "gar_red", 0.03, seg=1)
    for sx in (-1, 1):
        p.rod((sx * 0.165, 0.18, -0.17), (sx * 0.175, 0.77, -0.44), 0.012, "steel", 6, 0.0)
        p.turned([(-0.020, 0.04), (-0.020, 0.075), (0.020, 0.075), (0.020, 0.04)], "tire", (sx * 0.245, 0.075, -0.17), "x", 14)
        p.turned([(-0.015, 0.0), (-0.015, 0.045), (0.015, 0.045), (0.015, 0.0)], "gar_red", (sx * 0.245, 0.075, -0.17), "x", 10)
        p.turned([(-0.026, 0.05), (-0.026, 0.080), (-0.018, 0.090), (0.018, 0.090), (0.026, 0.080), (0.026, 0.05)], "tire", (sx * 0.285, 0.09, 0.32), "x", 18)
        p.turned([(-0.020, 0.0), (-0.020, 0.052), (0.020, 0.052), (0.020, 0.0)], "gar_red", (sx * 0.285, 0.09, 0.32), "x", 14)
        p.cyl((sx * 0.31, 0.09, 0.32), 0.014, 0.012, "steel", "x", seg=8, r=0.002)
    p.build(60.0)


def ceiling_sports():
    """Winterzeug unter der Decke: zwei Paar Ski, Stöcke und ein Schlitten in Gurten. Ursprung an der
    Decke, alles hängt nach unten (y < 0), Länge entlang x."""
    p = Model("ceiling_sports")
    drop = -0.30
    for x in (-0.48, 0.46):
        line = [(-0.47, 0.0), (-0.47, drop + 0.03), (-0.44, drop - 0.005), (0.44, drop - 0.005), (0.47, drop + 0.03), (0.47, 0.0)]
        p.tube([(x, y, z) for z, y in line], 0.020, "gar_navy", 6, 0.14)
        for z in (-0.47, 0.47):
            p.box((x, -0.012, z), (0.07, 0.024, 0.05), "steel", 0.006, seg=1)
            p.box((x, drop * 0.42, z), (0.05, 0.05, 0.016), "steel", 0.005, seg=1)

    def ski(z, mat, stripe, turn, x0=0.0):
        """Ski entlang x mit hochgezogener Spitze."""
        with p.placed(at(x0, drop + 0.012, z, turn)) as q:
            line = [(-0.86, 0.012), (-0.80, 0.004), (0.0, 0.010), (0.62, 0.0), (0.74, 0.014), (0.82, 0.050), (0.875, 0.100)]
            pts = smooth_line([(x, y, 0) for x, y in line], 3)
            half = []
            for v in pts:
                t = (v.x + 0.86) / 1.735
                half.append(0.036 + 0.010 * abs(2 * t - 1) ** 2 if t < 0.93 else 0.044 * math.sqrt(max(0.05, (1.0 - t) / 0.07)))
            for name, y, k in ((mat, 0.012, 1.0), (stripe if stripe != "white" else "gar_navy", 0.0, 1.0)):
                bm = bmesh.new()
                rows = [(bm.verts.new((v.x, v.y + y, -h * k)), bm.verts.new((v.x, v.y + y, h * k))) for v, h in zip(pts, half)]
                for (a, b), (c, d) in zip(rows, rows[1:]):
                    f = bm.faces.new((a, b, d, c))
                    f.normal_update()
                    if (f.normal.y > 0) != (y > 0):
                        f.normal_flip()
                q.merge(bm, name)
            for s in (-1, 1):                                                  # Kanten
                bm = bmesh.new()
                rows = [(bm.verts.new((v.x, v.y, s * h)), bm.verts.new((v.x, v.y + 0.012, s * h))) for v, h in zip(pts, half)]
                for (a, b), (c, d) in zip(rows, rows[1:]):
                    f = bm.faces.new((a, b, d, c))
                    f.normal_update()
                    if f.normal.z * s < 0:
                        f.normal_flip()
                q.merge(bm, "steel")
            q.box((0.34, 0.0175, 0), (0.30, 0.002, 0.030), stripe, 0.0)
            for x, l in ((-0.02, 0.10), (-0.24, 0.08)):                        # Bindung
                q.box((x, 0.036, 0), (l, 0.036, 0.055), "ink", 0.010, seg=1)
                q.box((x + 0.02, 0.060, 0), (l * 0.4, 0.014, 0.046), stripe, 0.004, seg=1)
    ski(-0.36, "gar_red", "damper", 0.02)
    ski(-0.255, "gar_red", "damper", -0.015, 0.05)
    ski(-0.13, "paint", "white", -0.03, -0.07)
    ski(-0.03, "paint", "white", 0.02, -0.02)
    for z, a in ((-0.31, 0.03), (-0.08, -0.05)):                               # Stöcke oben drauf
        with p.placed(at(0.02, drop + 0.075, z, a)) as q:
            q.rod((-0.66, 0, 0), (0.60, 0, 0), 0.007, "steel", 6, 0.0)
            q.rod((0.48, 0, 0), (0.62, 0, 0), 0.013, "ink", 8, 0.004)
            q.turned([(-0.59, 0.010), (-0.59, 0.042), (-0.582, 0.042), (-0.582, 0.010)], "ink", (0, 0, 0), "x", 12)
    # Schlitten: Kufen vorn hochgebogen, Latten quer
    with p.placed(at(0.0, drop + 0.012, 0.27)) as q:
        for s in (-1, 1):
            run = smooth_line([(-0.52, 0.0, s * 0.135), (0.0, 0.0, s * 0.135), (0.36, 0.004, s * 0.135), (0.52, 0.06, s * 0.13), (0.545, 0.16, s * 0.12), (0.47, 0.215, s * 0.11)], 4)
            q.tube(run, 0.012, "wood", 6)
            q.tube([(v.x, v.y - 0.011, v.z) for v in run[:15]], 0.006, "steel", 5)
            for x in (-0.36, 0.0, 0.33):
                q.rod((x, 0.005, s * 0.135), (x * 0.94, 0.15, s * 0.12), 0.0095, "wood", 6, 0.0)
            q.rod((-0.48, 0.155, s * 0.12), (0.47, 0.158, s * 0.12), 0.011, "wood", 6, 0.0)
        for k in range(4):
            q.box((-0.005, 0.176, -0.105 + 0.07 * k), (0.92, 0.012, 0.050), "wood", 0.004, seg=1)
        for x in (-0.36, 0.33):
            q.box((x * 0.94, 0.160, 0), (0.030, 0.018, 0.27), "gar_walnut", 0.004, seg=1)
        q.tube(smooth_line([(0.47, 0.215, 0.11), (0.60, 0.17, 0.06), (0.63, 0.12, 0.0), (0.60, 0.17, -0.06), (0.47, 0.215, -0.11)], 4), 0.006, "gar_red", 5)
    p.build(SOFT)


def pot(p, mat, r=0.13, h=0.22):
    p.turned([(0.0, 0.0), (0.0, r * 0.70), (0.012, r * 0.74), (h - 0.045, r * 0.94), (h - 0.044, r * 1.04), (h - 0.004, r * 1.06), (h, r * 1.03), (h, r * 0.94), (h - 0.03, r * 0.90), (h - 0.03, 0.0)],
             mat, axis="y", seg=22)
    disc_ring(p, 0.0, r * 0.905, h - 0.028, "gar_coffee", 18)
    p.turned([(0.0, 0.0), (0.0, r * 0.95), (0.018, r * 1.08), (0.022, r * 1.06), (0.008, r * 0.8), (0.008, 0.0)], mat, axis="y", seg=22)


def plant_sad():
    """Zimmerpflanze, die gerade so überlebt."""
    p = Model("plant_sad")
    pot(p, "spring")
    stem = smooth_line([(0.0, 0.19, 0.0), (0.012, 0.36, 0.012), (0.055, 0.52, 0.03), (0.13, 0.60, 0.05)], 4)
    p.tube(stem, 0.008, "bark", 6)
    p.tube(smooth_line([(0.0, 0.19, 0.01), (-0.03, 0.32, 0.03), (-0.09, 0.42, 0.05)], 4), 0.006, "bark", 5)
    for (a, b, w, m, lift) in (((0.13, 0.60, 0.05), (0.235, 0.41, 0.09), 0.075, "gar_leaf", 0.22), ((0.10, 0.575, 0.04), (0.06, 0.40, 0.16), 0.07, "gar_leaf_dry", 0.18),
                               ((0.055, 0.52, 0.03), (0.02, 0.34, -0.10), 0.065, "gar_leaf_dry", 0.2), ((-0.09, 0.42, 0.05), (-0.185, 0.27, 0.09), 0.07, "gar_leaf", 0.22),
                               ((-0.06, 0.38, 0.04), (-0.12, 0.25, -0.05), 0.055, "gar_leaf_dry", 0.2), ((0.13, 0.60, 0.05), (0.165, 0.69, 0.055), 0.042, "gar_leaf", 0.05)):
        leaf(p, a, b, w, m, lift)
    leaf(p, (0.17, 0.012, 0.12), (0.255, 0.006, 0.155), 0.06, "gar_leaf_dry", 0.03)         # zwei liegen schon unten
    leaf(p, (-0.15, 0.012, 0.16), (-0.10, 0.006, 0.235), 0.05, "gar_leaf_dry", 0.03)
    # Schild im Topf (Text setzt das Spiel) und eine Stütze aus einem Netzwerkkabel
    p.rod((-0.055, 0.17, 0.075), (-0.055, 0.30, 0.085), 0.004, "wood", 5, 0.0)
    p.box((-0.055, 0.325, 0.088), (0.13, 0.085, 0.005), "white", 0.002, (-0.08, 0, 0.05), 1)
    p.rod((0.035, 0.18, -0.012), (0.04, 0.56, -0.004), 0.0045, "wood", 5, 0.0)
    p.torus((0.036, 0.47, 0.008), 0.018, 0.003, "paint", "y", 10, 5)
    p.build(SOFT)


def plant_happy():
    """Dieselbe Pflanze, seit sich jemand kümmert."""
    p = Model("plant_happy")
    pot(p, "spring")
    n = 13
    for i in range(n):
        a = i * 2.399
        t = i / (n - 1)
        high = 0.34 + 0.44 * t
        out = 0.23 - 0.11 * t
        top = Vector((math.cos(a) * out * 0.45, 0.19 + high * 0.78, math.sin(a) * out * 0.45))
        p.tube(smooth_line([(math.cos(a) * 0.02, 0.185, math.sin(a) * 0.02), (math.cos(a) * out * 0.18, 0.19 + high * 0.45, math.sin(a) * out * 0.18), top], 2), 0.0055, "gar_leaf", 5)
        tip = top + Vector((math.cos(a) * (0.17 + 0.05 * (1 - t)), 0.02 - 0.09 * (1 - t), math.sin(a) * (0.17 + 0.05 * (1 - t))))
        leaf(p, top, tip, 0.135 - 0.03 * t, "gar_leaf" if i % 3 else "grass", 0.24, 4, 0.22)
    p.rod((-0.055, 0.17, 0.075), (-0.055, 0.30, 0.085), 0.004, "wood", 5, 0.0)
    p.box((-0.055, 0.325, 0.088), (0.13, 0.085, 0.005), "white", 0.002, (-0.08, 0, 0.05), 1)
    p.build(SOFT)


# --- An den Wänden ------------------------------------------------------------------------------

def clock():
    """Wanduhr, Ø 0,36 m. Zeiger sind eigene Knoten und zeigen die Spielzeit."""
    p = Model("clock")
    p.turned([(0.0, 0.0), (0.0, 0.170), (0.006, 0.180), (0.040, 0.180), (0.048, 0.172), (0.046, 0.160), (0.022, 0.156), (0.022, 0.0)], "gar_red", seg=36)
    p.turned([(0.0215, 0.0), (0.0215, 0.157), (0.0225, 0.157), (0.0225, 0.0)], "white", seg=36)
    with p.placed(Matrix.Translation((0, 0, 0.0225))) as q:
        # Rotes Feld von neun bis fünf Uhr nachts: Kernarbeitszeit
        a0, a1 = math.pi / 2 - TAU * 9 / 12, math.pi / 2 - TAU * 17 / 12
        arc = [a0 + (a1 - a0) * k / 24 for k in range(25)]
        bm = bmesh.new()
        rows = [(bm.verts.new((0.143 * math.cos(a), 0.143 * math.sin(a), PRINT)), bm.verts.new((0.151 * math.cos(a), 0.151 * math.sin(a), PRINT))) for a in arc]
        for (a, b), (c, d) in zip(rows, rows[1:]):
            f = bm.faces.new((a, b, d, c))
            f.normal_update()
            if f.normal.z < 0:
                f.normal_flip()
        q.merge(bm, "damper")
        for k in range(12):
            big = k % 3 == 0
            with q.placed(Matrix.Rotation(k * TAU / 12, 4, "Z")) as f:
                f.ink(rect(0, 0.126 if big else 0.131, 0.011 if big else 0.005, 0.030 if big else 0.020), "ink", 2)
    p.build(SOFT)
    for name, l, w, z in (("Hour", 0.082, 0.013, 0.027), ("Minute", 0.122, 0.009, 0.031)):
        h = Model(name, origin=(0, 0, z), parent="clock")
        h.plate([(-w / 2, -0.022), (w / 2, -0.022), (w * 0.4, l - 0.008), (0, l), (-w * 0.4, l - 0.008)], "ink", z, z + 0.003)
        h.turned([(z - 0.001, 0.0), (z - 0.001, 0.012), (z + 0.0045, 0.010), (z + 0.0045, 0.0)], "gar_red" if name == "Minute" else "ink", seg=14)
        h.build(SOFT)


def tape_strips(p, w, h, s=0.075):
    for sx in (-1, 1):
        for sy in (-1, 1):
            with p.placed(at(sx * w / 2, sy * h / 2, 0.0018, 0, 0, sx * sy * -0.75)) as q:
                q.box((0, 0, 0), (s, 0.024, 0.0012), "tape", 0.0)


def poster_cloud():
    """Reiseplakat: Die Wolke ist auch nur eine Garage. 0,42 × 0,60 m, mit Klebeband."""
    p = Model("poster_cloud")
    w, h = 0.42, 0.60
    p.box((0, 0, 0.0008), (w, h, 0.0016), "cream", 0.0)
    with p.placed(Matrix.Translation((0, 0, 0.0016))) as q:
        q.ink(rect(0, 0.055, w - 0.04, h - 0.15), "bezel")
        q.ink(circle(0.07, 0.17, 0.095, 28), "damper", 2)
        for k in range(9):                                                     # Strahlen
            a = k * TAU / 9 + 0.15
            c, s = math.cos(a), math.sin(a)
            ray = [(0.07 + 0.112 * c - 0.006 * s, 0.17 + 0.112 * s + 0.006 * c), (0.07 + 0.112 * c + 0.006 * s, 0.17 + 0.112 * s - 0.006 * c), (0.07 + 0.145 * c, 0.17 + 0.145 * s)]
            if all(abs(x) < 0.19 and -0.17 < y < 0.28 for x, y in ray):
                q.ink(ray, "damper", 2)
        for x, y, r in ((-0.09, -0.005, 0.052), (-0.03, 0.035, 0.066), (0.05, 0.022, 0.058), (0.108, -0.01, 0.042), (0.0, -0.012, 0.058)):
            q.ink(circle(x, y, r, 20), "white", 3)
        q.ink(rect(0.008, -0.035, 0.235, 0.046), "white", 3, 0.02)
        # Garage auf der Wolke: Tor halb offen, drin blinkt ein Rack
        q.ink([(-0.075, 0.0), (0.075, 0.0), (0.075, 0.085), (0.088, 0.085), (0.0, 0.135), (-0.088, 0.085), (-0.075, 0.085)], "gar_red", 4)
        q.ink(rect(0.0, 0.032, 0.105, 0.064), "ink", 5)
        q.ink(rect(0.0, 0.057, 0.105, 0.018), "cream", 6)
        for k in range(3):
            q.ink(rect(-0.012, 0.012 + 0.012 * k, 0.046, 0.007), "bezel", 6)
            q.ink(rect(0.022, 0.012 + 0.012 * k, 0.007, 0.007), "led", 6)
        hills = [(-0.19, -0.17), (0.19, -0.17), (0.19, -0.115), (0.10, -0.085), (0.0, -0.118), (-0.10, -0.075), (-0.19, -0.12)]
        q.ink(hills, "gar_leaf", 2)
    tape_strips(p, w - 0.02, h - 0.02)
    p.build(SOFT)


def frame_euro():
    """Der erste verdiente Euro, gerahmt. 0,26 × 0,30 m."""
    p = Model("frame_euro")
    p.box((0, 0, 0.005), (0.22, 0.26, 0.010), "gar_navy", 0.0)
    frame(p, 0.21, 0.25, 0.024, 0.030, "gar_gold")
    with p.placed(Matrix.Translation((0, 0.030, 0.010))) as q:
        q.turned([(0.0, 0.0), (0.0, 0.052), (0.006, 0.052), (0.008, 0.049), (0.0065, 0.036), (0.0065, 0.0)], "gar_gold", seg=30)
        q.turned([(0.006, 0.0), (0.006, 0.035), (0.0085, 0.033), (0.0085, 0.0)], "steel", seg=26)
        with q.placed(Matrix.Translation((-0.002, 0, 0.0085))) as f:           # Eurozeichen
            pts = [(0.0165 * math.cos(a), 0.0195 * math.sin(a)) for a in [math.radians(48 + 264 * k / 12) for k in range(13)]]
            back = [(0.0105 * math.cos(a), 0.0135 * math.sin(a)) for a in [math.radians(48 + 264 * k / 12) for k in range(13)]]
            for i in range(12):
                f.ink([pts[i], pts[i + 1], back[i + 1], back[i]], "ink")
            f.ink(rect(-0.008, 0.0035, 0.026, 0.004), "ink")
            f.ink(rect(-0.008, -0.0035, 0.026, 0.004), "ink")
    p.box((0, -0.086, 0.0115), (0.13, 0.044, 0.003), "gar_gold", 0.001, seg=1)
    p.build(SOFT)


def frame_news():
    """Gerahmter Zeitungsartikel über die erste Veröffentlichung. 0,46 × 0,58 m; Texte setzt das Spiel."""
    p = Model("frame_news")
    p.box((0, 0, 0.005), (0.42, 0.54, 0.010), "cream", 0.0)
    frame(p, 0.40, 0.52, 0.030, 0.032, "gar_walnut")
    p.box((0, 0, 0.0108), (0.34, 0.46, 0.0016), "white", 0.0)
    with p.placed(Matrix.Translation((0, 0, 0.0117))) as q:
        q.ink(rect(0, 0.170, 0.31, 0.0025), "ink")
        q.ink(rect(0, 0.078, 0.31, 0.0015), "ink")
        # Foto: Garage mit zwei jubelnden Blobs
        q.ink(rect(-0.055, -0.045, 0.20, 0.20), "bezel")
        q.ink(rect(-0.055, -0.118, 0.20, 0.054), "steel", 2)
        q.ink([(-0.125, -0.095), (0.015, -0.095), (0.015, 0.010), (-0.055, 0.045), (-0.125, 0.010)], "lining", 2)
        q.ink(rect(-0.055, -0.050, 0.10, 0.088), "dark", 3)
        for x, r, m in ((-0.090, 0.026, "white"), (-0.022, 0.024, "lining")):
            q.ink([(x + r * math.cos(a), -0.092 + r * 1.2 * math.sin(a)) for a in [k * TAU / 18 for k in range(18)]], m, 4)
            for s in (-1, 1):
                q.ink(circle(x + s * r * 0.34, -0.084, r * 0.13, 8), "ink", 5)
                q.ink([(x + s * r * 0.8, -0.092), (x + s * r * 1.0, -0.084), (x + s * r * 1.45, -0.052), (x + s * r * 1.2, -0.050)], m, 4)
        lines = [(0.105, 0.045 - 0.014 * k, 0.10 if k % 4 != 3 else 0.06, 0.005) for k in range(14)]
        lines += [(-0.055, -0.162 - 0.014 * k, 0.20 if k < 3 else 0.12, 0.005) for k in range(4)]
        q.quads(lines, "steel", PRINT)
    p.build(SOFT)


def polaroids():
    """Fotos vom Team an einer Schnur, 1,0 m breit; Blobs in den Spielerfarben."""
    p = Model("polaroids")
    line = [(-0.50, 0.0, 0.006), (-0.25, -0.045, 0.010), (0.0, -0.058, 0.012), (0.25, -0.045, 0.010), (0.50, 0.0, 0.006)]
    rope = smooth_line(line, 4)
    p.tube(rope, 0.0025, "cream", 4)
    for x in (-0.50, 0.50):
        p.turned([(0.0, 0.0), (0.0, 0.004), (0.010, 0.004), (0.013, 0.009), (0.013, 0.0)], "steel", (x, 0, 0), "z", 10)
    shots = ((-0.33, 0.05, ["spring"], "bezel"), (-0.11, -0.04, ["pcb", "shine_"], "damper"), (0.11, 0.03, ["gar_mustard", "spring", "pcb"], "paint"), (0.33, -0.06, ["shine_"], "gar_leaf"))
    for x, roll, blobs, sky in shots:
        y = -0.052 + 0.17 * x * x * 2
        with p.placed(at(x, y, 0.013, 0, -0.03, roll)) as q:
            q.box((0, -0.075, 0), (0.130, 0.155, 0.002), "white", 0.0)
            with q.placed(Matrix.Translation((0, -0.065, 0.001))) as f:
                f.ink(rect(0, 0, 0.106, 0.106), sky)
                n = len(blobs)
                for i, m in enumerate(blobs):
                    cx = (i - (n - 1) / 2) * 0.034
                    r = 0.032 if n == 1 else 0.024 if n == 2 else 0.019
                    col = "bezel" if m == "shine_" else m
                    col = "gar_navy" if m == "shine_" and sky == "gar_leaf" else col
                    f.ink([(cx + r * math.cos(a), max(-0.053, -0.024 + r * 1.25 * math.sin(a))) for a in [k * TAU / 18 for k in range(18)]], col, 2)
                    for s in (-1, 1):
                        f.ink(circle(cx + s * r * 0.36, -0.016, r * 0.20, 8), "white", 3)
                        f.ink(circle(cx + s * r * 0.36, -0.016, r * 0.11, 6), "ink", 4)
                    f.ink([(cx + r * 0.30 * math.cos(a), -0.027 + r * 0.24 * math.sin(a)) for a in [math.pi + math.pi * k / 6 for k in range(7)]], "ink", 3)
            q.box((0, 0.004, 0.003), (0.012, 0.034, 0.010), "wood", 0.002, seg=1)
    p.build(SOFT)


def frame_hall():
    """Foto der neuen Halle mit Schlüssel am Nagel. 0,46 × 0,34 m."""
    p = Model("frame_hall")
    p.box((0, 0, 0.005), (0.42, 0.30, 0.010), "cream", 0.0)
    frame(p, 0.40, 0.28, 0.026, 0.028, "ink")
    with p.placed(Matrix.Translation((0, 0, 0.010))) as q:
        q.ink(rect(0, 0, 0.35, 0.23), "bezel")
        q.ink(rect(0, -0.078, 0.35, 0.074), "gar_leaf", 2)
        q.ink([(-0.145, -0.075), (0.105, -0.075), (0.105, 0.035), (-0.145, 0.035)], "white", 3)
        q.ink([(-0.155, 0.035), (0.115, 0.035), (0.10, 0.060), (-0.14, 0.060)], "gar_red", 3)
        q.ink([(0.105, -0.075), (0.150, -0.050), (0.150, 0.030), (0.105, 0.035)], "lining", 3)
        q.ink([(0.115, 0.035), (0.155, 0.030), (0.145, 0.052), (0.10, 0.060)], "gar_sofa_dark", 3)
        q.ink(rect(-0.075, -0.038, 0.085, 0.074), "paint", 4)
        for k in range(4):
            q.ink(rect(-0.075, -0.062 + 0.018 * k, 0.085, 0.0025), "white", 5)
        for k in range(3):
            q.ink(rect(0.005 + 0.036 * k, 0.005, 0.024, 0.026), "damper", 4)
        q.ink([(0.03, -0.075), (0.052, -0.075), (0.052, -0.022), (0.03, -0.022)], "gar_navy", 4)
    # Schlüsselbund am Rahmen
    p.turned([(0.0, 0.0), (0.0, 0.005), (0.036, 0.005), (0.036, 0.0)], "steel", (0.165, -0.150, 0), "z", 8)
    p.torus((0.165, -0.180, 0.034), 0.026, 0.003, "steel", "z", 18, 5)
    for a, m in ((-0.25, "gar_gold"), (0.20, "steel")):
        with p.placed(at(0.165, -0.203, 0.034 + 0.004 * (a > 0), 0, 0, a)) as q:
            q.turned([(-0.002, 0.007), (-0.002, 0.016), (0.002, 0.016), (0.002, 0.007)], m, (0, -0.012, 0), seg=14)
            q.box((0, -0.052, 0), (0.009, 0.052, 0.004), m, 0.0)
            for k in range(3):
                q.box((0.007, -0.052 - 0.009 * k, 0), (0.007, 0.005, 0.004), m, 0.0)
    p.build(SOFT)


def cheque():
    """Riesenscheck der ersten Finanzierungsrunde, 1,10 × 0,50 m; Betrag und Firma setzt das Spiel."""
    p = Model("cheque")
    w, h = 1.10, 0.50
    plate(p, rect(0, 0, w, h), 0.010, 0.026, "white", 0.03, bevel=0.004)
    for x in (-0.4, 0.4):
        p.box((x, 0.10, 0.005), (0.05, 0.05, 0.012), "ink", 0.0)
    with p.placed(Matrix.Translation((0, 0, 0.026))) as q:
        q.ink(rect(0, 0.196, w - 0.05, 0.062), "pcb", 1, 0.012)
        q.ink(rect(0, -0.205, w - 0.05, 0.042), "pcb", 1, 0.012)
        q.ink(rect(-0.13, 0.035, 0.76, 0.003), "ink")
        q.ink(rect(-0.13, -0.065, 0.76, 0.003), "ink")
        q.ink(rect(0.395, 0.050, 0.27, 0.090), "ink", 1, 0.010)
        q.ink(rect(0.395, 0.050, 0.262, 0.082), "cream", 2, 0.008)
        q.ink(rect(0.36, -0.130, 0.32, 0.003), "ink")
        pts = smooth_line([(0.22, -0.112, 0), (0.25, -0.070, 0), (0.255, -0.122, 0), (0.30, -0.085, 0), (0.31, -0.118, 0), (0.36, -0.092, 0), (0.37, -0.115, 0), (0.44, -0.098, 0), (0.50, -0.075, 0)], 3)
        q.tube([(v.x, v.y, 0.001) for v in pts], 0.0032, "paint", 4)
        for k in range(16):                                                    # Zifferncode
            q.ink(rect(-0.47 + 0.026 * k + 0.02 * (k // 4), -0.205, 0.013, 0.018), "white", 2)
    p.build(SOFT)


STROKES = {
    "S": (0.62, [[(0.60, 0.80), (0.48, 0.96), (0.28, 1.0), (0.09, 0.90), (0.06, 0.70), (0.22, 0.56), (0.44, 0.46), (0.60, 0.30), (0.54, 0.09), (0.32, 0.0), (0.12, 0.04), (0.0, 0.20)]]),
    "H": (0.60, [[(0.0, 0.0), (0.0, 1.0)], [(0.60, 0.0), (0.60, 1.0)], [(0.0, 0.52), (0.60, 0.52)]]),
    "I": (0.0, [[(0.0, 0.0), (0.0, 1.0)]]),
    "P": (0.56, [[(0.0, 0.0), (0.0, 0.5), (0.0, 1.0)], [(0.0, 1.0), (0.30, 1.0), (0.50, 0.93), (0.57, 0.75), (0.50, 0.57), (0.30, 0.50), (0.0, 0.50)]]),
    "T": (0.64, [[(0.0, 1.0), (0.64, 1.0)], [(0.32, 1.0), (0.32, 0.0)]]),
}


def neon():
    """Leuchtschrift „SHIP IT“ mit Rakete, 1,50 × 0,36 m; Glasrohre auf Abstandhaltern."""
    p = Model("neon")
    size, z, r = 0.27, 0.045, 0.0095
    x = -0.74
    for ch in "SHIP IT":
        if ch == " ":
            x += 0.11
            continue
        w, strokes = STROKES[ch]
        for line in strokes:
            pts = [(x + a * size, (b - 0.5) * size, z) for a, b in line]
            if len(pts) > 3:
                pts = smooth_line(pts, 3)
            else:
                pts = [Vector(v) for v in pts]
            p.tube(pts, r, "gar_neon", 7)
            for v in (pts[0], pts[-1]):                                        # schwarze Endkappen
                p.merge(_ball(r * 1.25, 1), "ink", Matrix.Translation(v))
        for b in (0.22, 0.78):
            p.rod((x + 0.0005, (b - 0.5) * size, 0.004), (x + 0.0005, (b - 0.5) * size, z), 0.0035, "steel", 5, 0.0)
        x += w * size + 0.075
    # Rakete, die nach rechts oben abhebt
    with p.placed(at(0.60, 0.005, z, 0, 0, -0.65)) as q:
        hull = [(0.0, 0.155, 0), (0.045, 0.085, 0), (0.050, 0.0, 0), (0.036, -0.075, 0), (-0.036, -0.075, 0), (-0.050, 0.0, 0), (-0.045, 0.085, 0)]
        q.tube(smooth_line(hull, 3, True) + [Vector(hull[0])], 0.0075, "gar_neon_blue", 6)
        for s in (-1, 1):
            q.tube([(s * 0.047, -0.020, 0), (s * 0.092, -0.080, 0), (s * 0.088, -0.115, 0), (s * 0.038, -0.078, 0)], 0.0075, "gar_neon_blue", 6)
        q.torus((0, 0.045, 0), 0.020, 0.006, "gar_neon_blue", "z", 16, 6)
        for k, (a, l) in enumerate(((-0.022, 0.045), (0.0, 0.080), (0.022, 0.045))):
            q.rod((a, -0.095, 0), (a * 1.3, -0.095 - l, 0), 0.0075, "gar_neon", 6, 0.003)
    # Tragschienen und Netzteil
    for y in (-0.075, 0.075):
        p.box((-0.06, y, 0.006), (1.40, 0.016, 0.012), "ink", 0.003, seg=1)
    p.box((0.60, -0.165, 0.016), (0.11, 0.036, 0.032), "ink", 0.006, seg=1)
    p.tube(smooth_line([(0.55, -0.165, 0.016), (0.45, -0.185, 0.008), (0.30, -0.165, 0.010), (0.22, -0.10, 0.035)], 4), 0.004, "ink", 5)
    p.build(SOFT)


# --- Spielautomat -------------------------------------------------------------------------------

def arcade():
    """Spielautomat „Tensor Invaders“, 0,58 × 1,68 × 0,72 m; Bild und Leuchtschrift setzt das Spiel."""
    p = Model("arcade")
    side = [(-0.34, 0.0), (0.22, 0.0), (0.22, 0.70), (0.34, 0.80), (0.34, 0.87), (0.165, 0.945), (0.045, 1.36), (0.20, 1.44), (0.22, 1.66), (-0.20, 1.68), (-0.34, 1.60)]
    radii = [0.02, 0.02, 0.03, 0.02, 0.02, 0.03, 0.03, 0.02, 0.03, 0.05, 0.05]
    for s in (-1, 1):
        a, b = sorted((s * 0.262, s * 0.284))
        plate(p, side, a, b, "gar_navy", radii, "zy", 0.0, 3)
        a, b = sorted((s * 0.268, s * 0.279))                                  # Zierleiste auf der Kante
        plate(p, lib.inset(rounded(side, radii, 3), -0.006), a, b, "gar_mustard", 0.0, "zy")
        with p.on("+x" if s > 0 else "-x", (s * 0.284, 0.0, 0.0)) as q:        # Seitenbild: Invader über Streifen
            sg = -s
            for k, m in enumerate(("gar_red", "gar_mustard", "pcb")):
                lo, hi = 0.20 + 0.085 * k, 0.262 + 0.085 * k
                q.ink([(sg * -0.335, lo), (sg * 0.215, lo + 0.26), (sg * 0.215, hi + 0.26), (sg * -0.335, hi)], m)
            q.quads([(-0.10 * sg + 0.030 * (c - 5) * sg, 1.32 - 0.030 * r, 0.031, 0.031) for r, line in enumerate(INVADER) for c, ch in enumerate(line) if ch == "#"], "pcb", PRINT)
    # Rumpf zwischen den Seiten
    plate(p, lib.inset(side, 0.014), -0.263, 0.263, "ink", 0.0, "zy")
    # Münztür
    soft(p, (0, 0.36, 0.210), (0.30, 0.42, 0.012), "dark", 0.004)
    soft(p, (0, 0.36, 0.216), (0.26, 0.38, 0.010), "ink", 0.004)
    for x in (-0.062, 0.062):
        soft(p, (x, 0.45, 0.222), (0.075, 0.11, 0.012), "steel", 0.004)
        p.box((x, 0.465, 0.2285), (0.046, 0.046, 0.004), "rear", 0.002, seg=1)
        p.box((x, 0.418, 0.2285), (0.006, 0.026, 0.003), "ink", 0.0)
    soft(p, (0, 0.27, 0.222), (0.13, 0.06, 0.010), "steel", 0.004)
    p.box((0, 0.27, 0.2275), (0.10, 0.034, 0.004), "ink", 0.0)
    p.cyl((0.105, 0.36, 0.224), 0.010, 0.008, "steel", "z", seg=10, r=0.002)
    # Bedienpult
    a, b = Vector((0, 0.873, 0.330)), Vector((0, 0.945, 0.170))
    tilt = math.atan2(b.y - a.y, a.z - b.z)
    with p.placed(at(0, (a.y + b.y) / 2 - 0.002, (a.z + b.z) / 2 - 0.004, 0, tilt)) as q:
        q.box((0, 0.004, 0), (0.522, 0.012, 0.170), "dark", 0.004, seg=1)
        with q.on("+y", (0, 0.010, 0)) as f:
            f.ink(rect(-0.14, 0, 0.18, 0.13), "gar_navy", 1, 0.02)
            f.ink(rect(0.115, 0, 0.26, 0.13), "gar_navy", 1, 0.02)
        q.turned([(0.010, 0.0), (0.010, 0.026), (0.016, 0.022), (0.016, 0.0)], "ink", (-0.14, 0, 0.0), "y", 16)
        q.rod((-0.14, 0.012, 0.0), (-0.146, 0.074, 0.006), 0.006, "steel", 8, 0.0)
        q.merge(_ball(0.022, 2), "gar_red", Matrix.Translation((-0.147, 0.085, 0.007)))
        for k, (x, z, m) in enumerate(((0.035, 0.018, "gar_red"), (0.095, -0.006, "damper"), (0.155, -0.012, "pcb"), (0.215, 0.0, "white"))):
            q.turned([(0.010, 0.0), (0.010, 0.021), (0.014, 0.020), (0.015, 0.016), (0.015, 0.0)], "ink", (x, 0, z), "y", 14)
            q.turned([(0.014, 0.0), (0.014, 0.0145), (0.021, 0.0135), (0.023, 0.010), (0.023, 0.0)], m, (x, 0, z), "y", 14)
    # Bildschirm: Blende und dunkles Glas, dahinter malt das Spiel
    low, top = Vector((0, 0.955, 0.158)), Vector((0, 1.350, 0.044))
    lean = -math.atan2(low.z - top.z, top.y - low.y)
    with p.placed(at(0, (low.y + top.y) / 2, (low.z + top.z) / 2 + 0.004, 0, lean)) as q:
        q.plate(rect(0, 0, 0.524, 0.405), "ink", -0.012, 0.0, 0.0)
        q.plate(rect(0, 0, 0.420, 0.330), "gar_screen", 0.0, 0.0008, 0.02, 3)
        frame(q, 0.412, 0.322, 0.030, 0.012, "dark", -0.002, 0.005)
    # Leuchtkasten oben
    c0, c1 = Vector((0, 1.448, 0.207)), Vector((0, 1.650, 0.224))
    with p.placed(at(0, (c0.y + c1.y) / 2, (c0.z + c1.z) / 2 - 0.004, 0, math.atan2(c1.z - c0.z, c1.y - c0.y))) as q:
        q.box((0, 0, 0), (0.524, 0.190, 0.014), "gar_marquee", 0.003, seg=1)
        frame(q, 0.496, 0.160, 0.016, 0.014, "ink", 0.0, 0.004)
    for k in range(5):                                                         # Lautsprecherschlitze
        p.box(((k - 2) * 0.05, 1.392, 0.103), (0.030, 0.006, 0.010), "steel", 0.0, (0.48, 0, 0))
    for sx in (-1, 1):
        for z in (-0.26, 0.15):
            p.cyl((sx * 0.22, 0.006, z), 0.022, 0.014, "ink", "y", seg=10, r=0.0)
    p.build(SOFT)


INVADER = ["..#.....#..", "...#...#...", "..#######..", ".##.###.##.", "###########", "#.#######.#", "#.#.....#.#", "...##.##..."]


# --- Alles bauen --------------------------------------------------------------------------------

ALL = [rug_round, sofa, lamp, coffee_table, controller, cans, beanbag, tv, fridge, coffee_maker, mug, champagne, pizza_tower,
       carton_closed, carton_open, cat_box, cat, mower, ceiling_sports, plant_sad, plant_happy, clock, poster_cloud, frame_euro,
       frame_news, polaroids, frame_hall, cheque, neon, arcade]


def sheets(folder, only):
    """Vorschau: jedes Modell einzeln von schräg vorn (und hinten bei Möbeln)."""
    scene = lib.STAGE.scene
    views = [("v", (0.55, 0.45, 1.0))]
    if "--back" in sys.argv:
        views.append(("h", (-0.7, 0.5, -0.8)))
    models = [q for q in lib.PARTS.values() if not q.parent and (not only or q.name in only)]
    for q in lib.PARTS.values():
        q.object.hide_render = True
    for m in models:
        group = [m] + [q for q in lib.PARTS.values() if q.parent == m.name]
        for q in group:
            q.object.hide_render = False
        keep = dict(lib.PARTS)
        lib.PARTS.clear()
        lib.PARTS.update({q.name: q for q in group})
        root, lib.STAGE.root.name = lib.STAGE.root.name, m.name
        lib.STAGE.preview(folder, [(n, d, 0.0) for n, d in views], (640, 520))
        lib.STAGE.root.name = root
        for ob in [o for o in scene.collection.objects if o.type in ("LIGHT", "CAMERA")]:
            bpy.data.objects.remove(ob, do_unlink=True)
        lib.PARTS.clear()
        lib.PARTS.update(keep)
        for q in group:
            q.object.hide_render = True
    for q in lib.PARTS.values():
        q.object.hide_render = False


only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else []
stage = lib.Stage("SWF_GarageDecor", "garage_decor.glb", "GarageDecor")
for build in ALL:
    build()
folder = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else ""
if folder:
    sheets(folder, only)
    sys.argv.remove("--preview")
tech.shelve()
result = stage.finish()
print("GARAGE_DECOR", result["total"], result["tris"])
