"""Bausteine für die Gärten im Wohngebiet (build_homes_decor.py): Blätter, Blüten, Bretter, Räder, Schrift.

Koordinaten wie überall: Y oben, Vorderseite nach -Z, Meter. Ursprung jedes Modells ist die Mitte
seiner Standfläche.
"""

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import tech_parts as tech
from swf_lib import X, Y, Z, prism, rounded

LEAF, LEAF_DARK, SOIL = "home_leaf", "home_leaf_dark", "home_soil"


def ring(x, y, r, n, start=0.0, ry=None):
    """Punkte auf einem Kreis oder einer Ellipse."""
    ry = r if ry is None else ry
    return [(x + r * math.cos(start + math.tau * k / n), y + ry * math.sin(start + math.tau * k / n)) for k in range(n)]


def deck(p, poly, y0, y1, mat, r=0.0, seg=3, bevel=0.0):
    """Liegende Platte aus einem Umriss (x, z), obere Kante auf Wunsch gefast."""
    bm = prism(rounded(poly, r, seg), X, Z, Y, y0, y1)
    if bevel > 0.0:
        top = [e for e in bm.edges if all(abs(v.co.y - y1) < 1e-6 for v in e.verts)]
        bmesh.ops.bevel(bm, geom=top, offset=bevel, segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
    return p.merge(bm, mat)


def board(p, c, s, mat="wood", r=0.008, rot=(0, 0, 0)):
    """Brett oder Leiste mit einfacher Fase."""
    return p.box(c, s, mat, r, rot=rot, seg=1)


def pole(p, a, b, r, mat, seg=8):
    """Stange ohne gerundete Enden (die stecken im Boden oder in einem anderen Teil)."""
    return p.rod(a, b, r, mat, seg=seg, r=0.0)


def puff(p, c, r, mat, fine=2, squash=0.85, wobble=0.0, seed=1):
    """Kugeliger Busch, Blüte oder Frucht. fine: 1 = 20, 2 = 80, 3 = 320 Dreiecke."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=fine, radius=r)
    if wobble > 0.0:
        rnd = random.Random(seed)
        waves = [(Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))) * 3.1 / r, rnd.uniform(0, 6.28)) for _ in range(4)]
        for v in bm.verts:
            v.co *= 1.0 + wobble * sum(math.sin(v.co.dot(w) + f) for w, f in waves) * 0.4
    return p.merge(bm, mat, Matrix.Translation(Vector(c)) @ Matrix.Diagonal(Vector((1.0, squash, 1.0, 1.0))))


def leaf(p, a, b, width, mat=LEAF, lift=0.25):
    """Blatt von a nach b, von beiden Seiten sichtbar; lift wölbt die Mitte nach oben."""
    a, b = Vector(a), Vector(b)
    d = b - a
    side = d.cross(Vector(Y))
    side = (side.normalized() if side.length > 1e-5 else Vector(X)) * width * 0.5
    mid = a.lerp(b, 0.45) + Vector(Y) * d.length * lift
    bm = bmesh.new()
    for flip in (False, True):
        q = [bm.verts.new(v) for v in (a, mid - side, b, mid + side)]
        for tri in ((q[0], q[1], q[3]), (q[1], q[2], q[3])):
            bm.faces.new(tuple(reversed(tri)) if flip else tri)
    return p.merge(bm, mat)


def rosette(p, c, r, n, mat=LEAF, up=0.5, width=0.55, turn=0.0):
    """Blätter im Kreis um einen Punkt, up: Anstieg zur Spitze (Anteil der Länge)."""
    c = Vector(c)
    for k in range(n):
        a = turn + math.tau * k / n
        leaf(p, c, c + Vector((math.cos(a) * r, r * up, math.sin(a) * r)), r * width, mat, 0.3)
    return p


def bloom(p, c, r, mat, heart="tape", petals=5, face=Y, back=True):
    """Blüte aus flachen Blättern um ein Herz, nach face gerichtet; back: auch von unten sichtbar."""
    c, w = Vector(c), Vector(face).normalized()
    u = w.orthogonal().normalized()
    v = w.cross(u)
    bm = bmesh.new()
    for k in range(petals):
        a, h = math.tau * k / petals, math.pi / petals * 0.92
        def at(ang, q, z):
            return bm.verts.new(c + (u * math.cos(ang) + v * math.sin(ang)) * q + w * z)
        quad = [at(a, 0.0, 0.0), at(a - h, r * 0.72, r * 0.12), at(a, r, r * 0.05), at(a + h, r * 0.72, r * 0.12)]
        bm.faces.new(quad)
        if back:
            bm.faces.new(list(reversed([bm.verts.new(q.co) for q in quad])))
    p.merge(bm, mat)
    return puff(p, c + w * r * 0.12, r * 0.33, heart, 1, 0.8)


def sweep(p, path, profile, mat):
    """Umriss (x, n) entlang eines Wegs in der y-z-Ebene ziehen; n steht senkrecht auf dem Weg."""
    pts = [Vector((0.0, y, z)) for y, z in path]
    rings = []
    for i, c in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = Vector(X).cross(d).normalized()
        n = n if n.y >= 0.0 else -n
        rings.append([c + Vector(X) * x + n * t for x, t in profile])
    return p.loft(rings, mat)


def curve(pts, steps=4):
    """Weiche Linie (Catmull-Rom) durch die Punkte."""
    q = [Vector(v) for v in pts]
    q = [q[0] * 2 - q[1], *q, q[-1] * 2 - q[-2]]
    out = []
    for i in range(1, len(q) - 2):
        for k in range(steps):
            t = k / steps
            out.append(0.5 * (2 * q[i] + (q[i + 1] - q[i - 1]) * t + (2 * q[i - 1] - 5 * q[i] + 4 * q[i + 1] - q[i + 2]) * t * t
                              + (3 * q[i] - q[i - 1] - 3 * q[i + 1] + q[i + 2]) * t ** 3))
    return [*out, q[-2]]


def wheel(p, c, r, w, rim="steel", spokes=0, hub="dark", seg=18, tire="tire", fat=0.24):
    """Rad mit Achse entlang x: runder Reifen, Felge als Scheibe oder mit Speichen."""
    t = r * fat
    p.torus(c, r - t * 0.5, t * 0.5, tire, "x", seg, 6)
    if spokes:
        p.torus(c, r - t, t * 0.16, rim, "x", seg, 4)
        for k in range(spokes):
            a = math.tau * k / spokes
            pole(p, Vector(c), Vector(c) + Vector((0, math.cos(a), math.sin(a))) * (r - t), r * 0.022, rim, 4)
    else:
        p.cyl(c, r - t * 0.8, w * 0.55, rim, "x", seg=seg, r=w * 0.1)
    return p.cyl(c, r * 0.17, w, hub, "x", seg=8, r=0.0)


def text(p, body, size, mat, layer=1, bold=0.012, at=(0.0, 0.0), z=None):
    """Schrift als flache Form in der x-y-Ebene (Betrachter bei +z), mittig um at."""
    curve_data = bpy.data.curves.new("schrift", "FONT")
    curve_data.body, curve_data.size = body, size
    curve_data.align_x, curve_data.align_y = "CENTER", "CENTER"
    curve_data.resolution_u, curve_data.offset = 3, bold * size
    curve_data.fill_mode = "FRONT"
    ob = bpy.data.objects.new("schrift", curve_data)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts, edges=bm.edges)
    for f in bm.faces:
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.curves.remove(curve_data)
    bpy.data.meshes.remove(me)
    return p.merge(bm, mat, Matrix.Translation((at[0], at[1], tech.PRINT * layer if z is None else z)))


def stone(p, c, s, mat="home_stone", seed=0):
    """Unregelmäßiger, unten flacher Stein."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.5)
    axes = [(Vector((rnd.uniform(-1, 1), rnd.uniform(-0.4, 1), rnd.uniform(-1, 1))).normalized(), rnd.uniform(0.34, 0.44)) for _ in range(5)]
    for v in bm.verts:
        for n, d in axes:                                                      # Flächen anschneiden
            over = v.co.dot(n) - d
            if over > 0.0:
                v.co -= n * over * 0.8
        v.co.y = max(v.co.y, -0.22)
    return p.merge(bm, mat, Matrix.Translation(Vector(c)) @ Matrix.Rotation(rnd.uniform(0, 6.28), 4, "Y") @ Matrix.Diagonal(Vector((*s, 1.0))))
