"""Bausteine für die Stadt-Deko (build_city_decor.py und die Module city_*.py).

Ergänzt tech_parts um Dinge, die draußen oft vorkommen: Räder, Blech aus Linienzügen, Buchstaben als
Form, weiche Wolken und Büsche. Koordinaten wie überall: Y oben, -Z vorne, Meter, Ursprung am Boden.
"""

import math

import bmesh
import bpy
from mathutils import Matrix, Vector

import swf_lib as lib
from swf_lib import X, Y, Z
from tech_parts import Model, circle, rect

FOOT = 0.24                   # so tief reichen Fundamente in den Boden (leichte Schräge bleibt verdeckt)


def up(p, profile, mat, c=(0, 0, 0), seg=20):
    """Drehkörper um die senkrechte Achse; profile: [(Höhe, Radius)]."""
    return p.turned(profile, mat, c, "y", seg)


def move(x=0.0, y=0.0, z=0.0, ry=0.0, rx=0.0, rz=0.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(rz, 4, "Z")


def arc(c, r, a0, a1, n, plane="yz", x=0.0):
    """Punkte auf einem Bogen; Winkel in Grad, 0 = nach vorn (-Z) bzw. rechts (+X), 90 = oben."""
    out = []
    for k in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * k / n)
        if plane == "yz":
            out.append((x, c[0] + math.sin(a) * r, c[1] - math.cos(a) * r))
        else:
            out.append((c[0] + math.cos(a) * r, c[1] + math.sin(a) * r, x))
    return out


def sheet(line, t):
    """Umriss eines Blechs der Dicke t unter einem offenen Linienzug [(u, v)]."""
    low = []
    for i, p in enumerate(line):
        a, b = Vector(line[max(i - 1, 0)]), Vector(line[min(i + 1, len(line) - 1)])
        d = (b - a).normalized()
        n = Vector((d.y, -d.x))
        if n.y > 0:
            n = -n
        low.append(tuple(Vector(p) + n * t))
    return list(line) + low[::-1]


def curve(pts, n=4):
    """Weicher Linienzug durch die Punkte (Catmull-Rom), n Schritte je Abschnitt."""
    ps = [Vector(p) for p in pts]
    ps = [ps[0] * 2 - ps[1]] + ps + [ps[-1] * 2 - ps[-2]]
    out = []
    for i in range(1, len(ps) - 2):
        a, b, c, d = ps[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(0.5 * ((b * 2) + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3))
    return [tuple(v) for v in out + [ps[-2]]]


def letters(text, size, bold=0.012, res=1):
    """Text als flache Form in der x-y-Ebene, um den Ursprung zentriert, Vorderseite nach +Z."""
    cu = bpy.data.curves.new("text", "FONT")
    cu.body, cu.size, cu.offset, cu.resolution_u = text, size, bold * size, res
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    cu.space_line = 0.86
    cu.fill_mode = "FRONT"
    ob = bpy.data.objects.new("text", cu)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.curves.remove(cu)
    bpy.data.meshes.remove(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=size * 0.004)
    bm.normal_update()
    if bm.faces and sum(f.normal.z for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return bm


def write(p, text, size, mat, xf, bold=0.012, res=1):
    return p.merge(letters(text, size, bold, res), mat, xf)


def blob_mesh(balls, res=0.1, thick=0.6):
    """Weich verschmolzene Kugeln [(x, y, z, r)] als eine Haut: Wolken und Büsche ohne Kanten."""
    mb = bpy.data.metaballs.new("ball")
    mb.resolution = mb.render_resolution = res
    mb.threshold = thick
    for x, y, z, r in balls:
        e = mb.elements.new()
        e.co, e.radius = (x, y, z), r * 1.35
    ob = bpy.data.objects.new("ball", mb)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.metaballs.remove(mb)
    bpy.data.meshes.remove(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def egg(p, mat, at, size, rx=0.0, sub=2):
    """Ellipsoid; size: halbe Achsen, rx: Neigung um die Querachse."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    return p.merge(bm, mat, Matrix.Translation(at) @ Matrix.Rotation(rx, 4, "X") @ Matrix.Diagonal((*size, 1)))


def flatten(bm, y, soft=0.35):
    """Unterseite unter der Höhe y flach drücken (Wolkenboden, Busch auf Erde)."""
    for v in bm.verts:
        if v.co.y < y:
            v.co.y = y + (v.co.y - y) * soft * 0.3
    return bm


def wheel(p, z, r, x=0.0, tire=0.022, spokes=9, seg=22, rim="steel"):
    """Fahrradrad quer zur x-Achse, Mitte auf Radhöhe."""
    p.torus((x, r, z), r - tire, tire, "tire", "x", seg, 6)
    p.torus((x, r, z), r - tire * 2.3, 0.011, rim, "x", seg, 4)
    p.cyl((x, r, z), 0.026, 0.085, "steel", "x", seg=8, r=0.0)
    for k in range(spokes):
        a = math.tau * k / spokes
        q = a + 0.5
        side = 0.03 if k % 2 else -0.03
        p.rod((x + side, r + math.sin(q) * 0.024, z + math.cos(q) * 0.024),
              (x, r + math.sin(a) * (r - tire * 2.2), z + math.cos(a) * (r - tire * 2.2)), 0.0032, "steel", 3, 0.0)


def bolts(p, places, r=0.012, h=0.008, mat="steel"):
    for x, y, z in places:
        p.cyl((x, y + h / 2, z), r, h, mat, "y", seg=6, r=0.0)


def plinth(p, w, d, top=0.05, mat="concrete", r=0.03):
    """Fundamentplatte: reicht FOOT tief in den Boden."""
    return p.box((0, (top - FOOT) / 2, 0), (w, top + FOOT, d), mat, r, seg=1)
