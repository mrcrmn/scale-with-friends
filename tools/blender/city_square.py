"""Plätze: Wolkenbrunnen, Denkmal, Tauben, Bücherzelle, Litfaßsäule, Pflanzring, Fahne, Aushang, Schach, Musik."""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import swf_lib as lib
from city_parts import FOOT, arc, egg, blob_mesh, bolts, circle, curve, flatten, letters, move, plinth, rect, sheet, up, write
from swf_lib import X, Y, Z
from tech_parts import Model


# --- Brunnen ------------------------------------------------------------------------------------

BASIN = 2.45                  # Innenradius des Beckens
CLOUD = 2.75                  # Unterkante der Wolke


def fountain():
    """„The Cloud“: eine Wolke auf einer Wassersäule regnet in ihr Becken. Durchmesser 6 m."""
    p = Model("brunnen")
    up(p, [(-FOOT, 3.02), (0.10, 3.02), (0.125, 2.99), (0.125, 2.86), (0.42, 2.80), (0.455, 2.84), (0.50, 2.84), (0.525, 2.80), (0.525, 2.50),
           (0.50, BASIN), (0.10, BASIN), (0.10, 0.0)], "city_stone", seg=40)
    for k in range(20):                                                        # Fugen im Beckenrand
        a = math.tau * k / 20
        p.box((math.cos(a) * 2.66, 0.523, math.sin(a) * 2.66), (0.34, 0.008, 0.012), "city_joint", 0.0, rot=(0, -a, 0))
    up(p, [(0.10, 0.62), (0.22, 0.56), (0.26, 0.30), (0.34, 0.12), (0.40, 0.065), (2.9, 0.050), (2.9, 0.0)], "steel", seg=16)
    puffs = [(0, 0.16, 0, 0.66), (0.68, 0.04, 0.06, 0.52), (-0.70, 0.02, -0.04, 0.54), (0.30, 0.52, 0.02, 0.50), (-0.30, 0.58, -0.06, 0.46),
             (1.22, -0.10, 0.0, 0.36), (-1.26, -0.10, 0.04, 0.34), (0.24, 0.02, 0.48, 0.44), (-0.30, -0.02, 0.50, 0.40), (0.12, 0.0, -0.50, 0.46), (-0.48, 0.04, -0.42, 0.36)]
    cloud = blob_mesh([(x * 1.32, 3.18 + y * 1.32, z * 1.32, r * 1.32) for x, y, z, r in puffs], 0.15)
    p.merge(flatten(cloud, CLOUD + 0.10, 0.4), "white")
    # Münzen auf dem Grund
    for k in range(16):
        a, r = k * 2.4, 0.9 + (k * 0.37) % 1.3
        p.cyl((math.cos(a) * r, 0.107, math.sin(a) * r), 0.045, 0.012, "tape", "y", seg=10, r=0.0)
    with p.placed(move(0, 0, 0)) as q:                                         # Bronzetafel am Rand vorn
        q.box((0, 0.30, -2.845), (0.80, 0.19, 0.03), "city_bronze", 0.012, rot=(0.17, 0, 0), seg=1)
    p.build()
    w = Model("brunnen_wasser")
    up(w, [(0.385, BASIN + 0.01), (0.39, 1.7), (0.39, 1.0), (0.39, 0.0)], "glass", seg=40)
    w.build()


def paving():
    """Rundes Pflaster, 12,2 m Durchmesser, 3,5 cm über dem Rasen: Ringe in zwei Steintönen mit versetzten Fugen."""
    p = Model("pflaster")
    top = 0.035
    edge = [6.10, 5.55, 4.75, 3.95, 3.15, 0.0]
    seg = 48

    def band(r0, y0, r1, y1):
        """Ring von (r0, y0) außen nach (r1, y1) innen."""
        bm = bmesh.new()
        def at(i, r, y):
            t = math.tau * i / seg
            return bm.verts.new((math.cos(t) * r, y, math.sin(t) * r))
        for i in range(seg):
            pts = [at(i, r0, y0), at(i, r1, y1), at(i + 1, r1, y1), at(i + 1, r0, y0)] if r1 > 0 else [at(i, r0, y0), at(0, 0, y1), at(i + 1, r0, y0)]
            bm.faces.new(pts)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        return bm

    p.merge(band(edge[0], -FOOT, edge[0], top - 0.015), "city_stone")
    p.merge(band(edge[0], top - 0.015, edge[0] - 0.02, top), "city_stone")
    p.merge(band(edge[0] - 0.02, top, edge[1], top), "city_stone")
    for k in range(1, 5):
        p.merge(band(edge[k], top, edge[k + 1], top), "concrete" if k % 2 else "city_stone")
    for k, n in ((0, 48), (1, 40), (2, 32), (3, 24)):
        a, b = edge[k] - 0.03, edge[k + 1] + 0.02
        bm = bmesh.new()
        for i in range(n):
            t = math.tau * (i + 0.5 * (k % 2)) / n
            c, s = math.cos(t), math.sin(t)
            w = 0.011
            bm.faces.new([bm.verts.new(v) for v in ((c * a - s * w, top + 0.002, s * a + c * w), (c * a + s * w, top + 0.002, s * a - c * w),
                                                    (c * b + s * w, top + 0.002, s * b - c * w), (c * b - s * w, top + 0.002, s * b + c * w))])
        p.merge(bm, "city_joint")
    p.build()


# --- Denkmal ------------------------------------------------------------------------------------

AIM = {"ArmL": (-0.72, 0.72, -0.42), "ArmR": (0.62, -0.22, -0.72)}


def blob_statue(p, mat, xf):
    """Die Figur aus blob.glb in Bronze: linker Arm zeigt nach vorn oben, rechter hält den Laptop."""
    before = set(bpy.data.objects)
    skin = None
    bpy.ops.import_scene.gltf(filepath=os.path.join(lib.ROOT, "assets", "models", "blob.glb"))
    new = [o for o in bpy.data.objects if o not in before]
    keep = {"Body", "ArmL", "ArmR", "EyeL", "EyeR", "FootL", "FootR", "BrowL", "BrowR", "MouthSmile", "PupilL", "PupilR"}
    bpy.context.view_layer.update()
    for o in new:
        name = o.name.split(".")[0]
        if o.type != "MESH" or name not in keep:
            continue
        bm = bmesh.new()
        bm.from_mesh(o.data)
        m = lib.B2G @ o.matrix_world
        if name in AIM:                                                        # Arm aus der Ruhelage nach unten in die Richtung drehen
            at = m.translation.copy()
            turn = Vector((0, -1, 0)).rotation_difference(Vector(AIM[name]).normalized()).to_matrix().to_4x4()
            m = Matrix.Translation(at) @ turn @ Matrix.Scale(1.22, 4) @ Matrix.Translation(-at) @ m
        elif name == "FootL":
            m = Matrix.Translation((0, 0.20, -0.14)) @ m                       # Fuß auf dem Server
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        verts = len(bm.verts)
        if verts > 400:                                                        # Bronze braucht weniger Punkte
            me = bpy.data.meshes.new("tmp")
            bm.to_mesh(me)
            bm.free()
            ob = bpy.data.objects.new("tmp", me)
            lib.STAGE.link(ob)
            mod = ob.modifiers.new("weniger", "DECIMATE")
            mod.ratio = 0.42 if name == "Body" else 0.3
            bpy.context.view_layer.update()
            out = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
            bm = bmesh.new()
            bm.from_mesh(out)
            lib.drop(ob)
            bpy.data.meshes.remove(out)
        if name == "Body":
            shape = bm.copy()
            bmesh.ops.transform(shape, matrix=xf, verts=shape.verts)
            skin = BVHTree.FromBMesh(shape)
            shape.free()
        p.merge(bm, "ink" if name.startswith("Pupil") else mat, xf)
    for o in new:
        bpy.data.objects.remove(o, do_unlink=True)
    return skin


def monument():
    """Gründer in Bronze auf dem Sockel, 3,6 m hoch: ein Fuß auf dem ersten Server, Blick in die Zukunft."""
    p = Model("denkmal")
    p.box((0, (0.16 - FOOT) / 2, 0), (2.50, 0.16 + FOOT, 2.50), "city_stone", 0.035, seg=1)
    p.box((0, 0.24, 0), (1.98, 0.17, 1.98), "city_stone", 0.03, seg=1)
    p.box((0, 0.88, 0), (1.42, 1.16, 1.42), "city_stone", 0.03, seg=1)
    p.box((0, 0.375, 0), (1.62, 0.11, 1.62), "city_stone", 0.05)
    p.box((0, 1.49, 0), (1.66, 0.13, 1.66), "city_stone", 0.045)
    p.box((0, 1.59, 0), (1.40, 0.09, 1.40), "city_stone", 0.03, seg=1)
    p.box((0, 0.90, -0.712), (1.02, 0.66, 0.035), "city_bronze", 0.012, seg=1)                # Tafel
    bolts(p, [], 0.01)
    with p.on("-z", (0, 0.90, -0.7295)) as q:
        for s in (-1, 1):
            for t in (-1, 1):
                q.cyl((s * 0.46, t * 0.28, 0.004), 0.016, 0.012, "city_bronze", "z", seg=8, r=0.004)
    base = 1.635
    p.box((0, base + 0.02, 0), (1.10, 0.07, 1.02), "city_bronze", 0.025, seg=1)
    top = base + 0.055
    with p.placed(move(-0.24, top + 0.10, -0.30, 0.10)) as q:                   # der erste Server
        q.box((0, 0, 0), (0.52, 0.20, 0.44), "city_bronze", 0.020, seg=1)
        for k in range(4):
            q.box((-0.16 + k * 0.105, 0, -0.221), (0.080, 0.13, 0.012), "city_bronze", 0.006, seg=1)
        for s in (-1, 1):
            q.box((s * 0.275, 0, -0.205), (0.040, 0.18, 0.02), "city_bronze", 0.006, seg=1)
    skin = blob_statue(p, "city_bronze", Matrix.Translation((0, top, 0.02)) @ Matrix.Scale(1.18, 4))
    # Laptop unter dem Arm
    with p.placed(move(0.76, top + 0.665, -0.46, -0.30, 0.10)) as q:
        q.box((0, 0, 0), (0.40, 0.022, 0.28), "city_bronze", 0.008, seg=1)
        q.box((0, 0.120, -0.172), (0.40, 0.26, 0.018), "city_bronze", 0.008, rot=(-0.28, 0, 0), seg=1)
    # Spuren der Tauben
    for x, z, r, drop in ((0.16, -0.20, 0.075, 0.0), (0.20, -0.30, 0.040, 0.06), (-0.20, 0.10, 0.060, 0.0), (-0.12, -0.27, 0.045, 0.05), (0.30, 0.12, 0.065, 0.03)):
        hit, normal, _i, _d = skin.ray_cast(Vector((x, top + 3.0, z)), Vector((0, -1, 0)))
        if hit:                                                                # liegt an der Rundung an und läuft etwas herunter
            turn = Vector((0, 1, 0)).rotation_difference(normal).to_matrix().to_4x4()
            down = (Vector((0, -1, 0)) - normal * normal.dot(Vector((0, -1, 0)))).normalized()
            p.merge(lib.ball(1.0), "white", Matrix.Translation(hit) @ turn @ Matrix.Diagonal((r, 0.012, r, 1)))
            if drop:
                p.merge(lib.ball(1.0), "white", Matrix.Translation(hit + down * drop) @ turn @ Matrix.Diagonal((r * 0.4, 0.010, drop + r * 0.6, 1)))
    for x, z in ((0.62, 0.35), (-0.55, 0.55), (0.45, -0.62)):
        p.cyl((x, 1.637, z), 0.050, 0.006, "white", "y", seg=8, r=0.0)
    p.build()


# --- Tauben --------------------------------------------------------------------------------------

def pigeon():
    """Taube, 0,34 m lang, etwas zu rund. „taube“ steht mit angelegten Flügeln, „taube_flug“ fliegt."""
    def body(p, flying):
        egg(p, "tint", (0, 0.158, 0.010), (0.082, 0.078, 0.142), 0.28, 3)
        egg(p, "city_teal", (0, 0.226, -0.098), (0.052, 0.082, 0.058), -0.35)
        egg(p, "tint", (0, 0.300, -0.128), (0.050, 0.049, 0.054))
        p.merge(lib.prism([(-0.014, 0.0), (0.014, 0.0), (0.0, 0.045)], X, Z, Y, -0.008, 0.010, (0, 0, 0)), "ink",
                Matrix.Translation((0, 0.292, -0.172)) @ Matrix.Rotation(math.pi, 4, "Y") @ Matrix.Rotation(0.25, 4, "X"))
        p.box((0, 0.308, -0.176), (0.022, 0.012, 0.014), "white", 0.004, seg=1)
        for s in (-1, 1):
            p.cyl((s * 0.043, 0.308, -0.146), 0.0145, 0.010, "blink", "x", seg=10, r=0.0)
            p.cyl((s * 0.0475, 0.308, -0.147), 0.0075, 0.006, "ink", "x", seg=8, r=0.0)
        fan = [(-0.030, 0.12), (0.030, 0.12), (0.055 if flying else 0.040, 0.265), (-0.055 if flying else -0.040, 0.265)]
        p.merge(lib.prism(fan, X, Z, Y, 0.150, 0.164), "dark")
        if flying:
            for s in (-1, 1):
                p.rod((s * 0.022, 0.095, 0.02), (s * 0.024, 0.100, 0.10), 0.008, "city_coral", 5, 0.0)
        else:
            for s in (-1, 1):
                p.rod((s * 0.030, 0.0, -0.012), (s * 0.028, 0.095, 0.004), 0.008, "city_coral", 5, 0.0)
                p.box((s * 0.031, 0.005, -0.030), (0.034, 0.008, 0.055), "city_coral", 0.0)
                wing = [(-0.075, 0.185), (-0.045, 0.215), (0.06, 0.195), (0.175, 0.150), (0.150, 0.138), (0.05, 0.120), (-0.045, 0.130)]
                a, b = sorted((s * 0.066, s * 0.083))
                p.merge(lib.prism(lib.rounded(wing, 0.02, 2), Z, Y, X, a, b), "tint")
                for z in (0.045, 0.085):
                    p.box((s * 0.0835, 0.158 - z * 0.12, z), (0.004, 0.052, 0.017), "dark", 0.0, rot=(0.35, 0, 0))
    p = Model("taube")
    body(p, False)
    p.build()
    p = Model("taube_flug")
    body(p, True)
    p.build()
    w = Model("taube_fluegel")                                                 # rechter Flügel, Gelenk im Ursprung, zeigt nach +X
    plan = [(0.0, -0.055), (0.12, -0.075), (0.25, -0.045), (0.34, 0.035), (0.24, 0.050), (0.12, 0.075), (0.0, 0.085)]
    w.merge(lib.prism(lib.rounded(plan, 0.015, 2), X, Z, Y, -0.006, 0.006), "tint")
    w.box((0.13, 0.0072, 0.045), (0.20, 0.003, 0.018), "dark", 0.0, rot=(0, 0.10, 0))
    w.merge(lib.prism([(0.25, -0.030), (0.345, 0.036), (0.245, 0.046)], X, Z, Y, -0.0075, 0.0075), "dark")
    w.build()


# --- Bücher und Plakate ---------------------------------------------------------------------------

def book_booth():
    """Alte Telefonzelle, heute Bücherei: 1,0 × 2,55 × 1,0 m, Lack über tint."""
    p = Model("buecherzelle")
    plinth(p, 1.10, 1.10, 0.07)
    a, h = 0.45, 2.22
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * a, 0.07 + h / 2, sz * a), (0.095, h, 0.095), "tint", 0.022, seg=2)
    p.box((0, 0.13, 0), (0.94, 0.12, 0.94), "tint", 0.012, seg=1)
    p.box((0, 2.16, 0), (1.02, 0.30, 1.02), "tint", 0.030)
    p.box((0, 2.335, 0), (1.09, 0.075, 1.09), "tint", 0.028)
    dome = []
    for k in range(5):                                                         # flache Kuppel mit vier Bögen
        t = k / 4
        s, y = 0.50 * math.cos(t * math.pi / 2 * 0.86), 2.36 + 0.17 * math.sin(t * math.pi / 2)
        dome.append([(x * s, y, z * s) for x, z in lib.rounded([(-1, -1), (1, -1), (1, 1), (-1, 1)], 0.35, 3)])
    p.loft(dome, "tint")
    for k in range(4):                                                         # Leuchtschilder rundum
        with p.placed(Matrix.Rotation(k * math.pi / 2, 4, "Y")) as q:
            with q.on("-z", (0, 2.17, -0.5105)) as f:
                f.ink(rect(0, 0, 0.80, 0.19), "white")
                f.merge(letters("LIBRARY", 0.135, 0.02), "ink", Matrix.Translation((0, 0.0, 0.0014)))
    for k in (0, 1, 3):                                                        # Fenster vorn und an den Seiten
        with p.placed(Matrix.Rotation(k * math.pi / 2, 4, "Y")) as q:
            q.box((0, 1.10, -a), (0.80, 1.80, 0.012), "glass", 0.0)
            for x in (-0.18, 0.18):
                q.box((x, 1.10, -a), (0.030, 1.80, 0.034), "tint", 0.0)
            for y in (0.54, 0.86, 1.18, 1.50, 1.82):
                q.box((0, y, -a), (0.80, 0.030, 0.034), "tint", 0.0)
    p.box((0.335, 1.10, -a - 0.045), (0.030, 0.26, 0.030), "steel", 0.010, seg=1)              # Türgriff
    p.box((0, 1.10, 0.445), (0.80, 1.82, 0.03), "wood", 0.0)
    books = ("paint", "spring", "city_leaf", "damper", "ink", "white")
    for shelf in range(5):
        y = 0.24 + shelf * 0.345
        p.box((0, y, 0.30), (0.80, 0.026, 0.27), "wood", 0.0)
        x, k = -0.37, shelf * 7
        while x < 0.34:
            w = 0.030 + 0.012 * ((k * 5) % 4)
            hh = 0.20 + 0.022 * ((k * 3) % 5)
            if (k * 7 + shelf) % 11 != 3:
                tilt = 0.16 if (k + shelf) % 9 == 4 else 0.0
                p.box((x + w / 2, y + 0.013 + hh / 2, 0.285), (w - 0.003, hh, 0.17 + 0.012 * (k % 3)), books[(k * 5 + shelf) % 6], 0.0, rot=(0, 0, tilt))
                x += 0.018 if tilt else 0.0
            x += w
            k += 1
    # Der alte Hörer hängt noch
    p.box((-0.33, 1.35, -0.02), (0.10, 0.30, 0.20), "ink", 0.02, seg=1)
    p.tube(curve([(-0.27, 1.26, -0.04), (-0.22, 0.95, -0.02), (-0.25, 0.70, -0.06), (-0.24, 0.62, -0.05)], 3), 0.008, "steel", seg=5)
    p.rod((-0.24, 0.64, -0.12), (-0.24, 0.60, 0.05), 0.022, "ink", 8, 0.008)
    p.box((0, 2.035, 0.05), (0.40, 0.02, 0.40), "light", 0.006, seg=1)
    p.build()


def wrap(bm, radius):
    """Flache Form um die senkrechte Achse biegen; Bildmitte zeigt nach -Z."""
    for v in bm.verts:
        a, r = v.co.x / radius, radius + v.co.z
        v.co = Vector((-math.sin(a) * r, v.co.y, -math.cos(a) * r))
    return bm


def sheet_grid(w, h, z, n=6):
    bm = bmesh.new()
    row = [[bm.verts.new((-w / 2 + w * k / n, y, z)) for k in range(n + 1)] for y in (-h / 2, h / 2)]
    for k in range(n):
        bm.faces.new((row[0][k], row[0][k + 1], row[1][k + 1], row[1][k]))
    return bm


def advertising_column():
    """Litfaßsäule, 3,4 m hoch. Plakate und ihre Schrift sind gebogen und deshalb Form statt Label3D."""
    p = Model("litfass")
    r = 0.62
    up(p, [(-FOOT, 0.0), (-FOOT, 0.80), (0.10, 0.80), (0.14, 0.76), (0.18, 0.70), (0.42, 0.68), (0.46, 0.66), (0.48, r), (2.62, r), (2.62, 0.0)], "city_stone", seg=28)
    up(p, [(2.60, 0.60), (2.62, 0.70), (2.70, 0.76), (2.78, 0.76), (2.82, 0.72), (2.95, 0.70), (3.10, 0.55), (3.20, 0.34), (3.25, 0.12), (3.30, 0.06), (3.36, 0.075), (3.44, 0.05), (3.48, 0.0)],
       "city_leaf", seg=28)
    for k in range(14):                                                        # Zierkranz
        a = math.tau * k / 14
        p.box((math.cos(a) * 0.765, 2.74, math.sin(a) * 0.765), (0.03, 0.05, 0.10), "tape", 0.008, rot=(0, -a, 0), seg=1)

    def bill(angle, y, w, h, base, lines, art=None, tilt=0.0):
        """Ein Plakat: lines = [(Text, Höhe über der Mitte, Größe, Material)]."""
        turn = Matrix.Rotation(math.radians(angle), 4, "Y") @ Matrix.Translation((0, y, 0))
        lean = Matrix.Rotation(tilt, 4, "Z")
        paper = sheet_grid(w, h, 0.004)
        bmesh.ops.transform(paper, matrix=lean, verts=paper.verts)
        p.merge(wrap(paper, r), base, turn)
        for text, dy, size, mat in lines:
            bm = letters(text, size, 0.022, 2)
            bmesh.ops.transform(bm, matrix=lean @ Matrix.Translation((0, dy, 0.0075)), verts=bm.verts)
            p.merge(wrap(bm, r), mat, turn)
        for poly, mat, lift in art or []:
            bm = bmesh.new()
            bm.faces.new([bm.verts.new((x, yy, 0.0055 + lift * 0.0012)) for x, yy in poly])
            bmesh.ops.transform(bm, matrix=lean, verts=bm.verts)
            p.merge(wrap(bm, r), mat, turn)

    note = [(circle(-0.16, -0.23, 0.065, 12), "ink", 0), (rect(-0.105, -0.08, 0.020, 0.30), "ink", 1), (circle(0.10, -0.19, 0.065, 12), "ink", 0),
            (rect(0.155, -0.04, 0.020, 0.30), "ink", 1), ([(-0.115, 0.06), (0.165, 0.10), (0.165, 0.045), (-0.115, 0.005)], "ink", 2)]
    bill(0, 1.62, 0.92, 1.55, "damper", [("LIVE", 0.60, 0.19, "city_red"), ("THE\nOVERFITTERS", 0.34, 0.135, "ink"), ("one song, perfectly", -0.58, 0.070, "ink")],
         [(circle(0, -0.12, 0.33, 24), "white", -1)] + note)
    bill(98, 1.86, 0.80, 1.05, "white", [("LOST", 0.38, 0.20, "city_red"), ("GPU, 24 GB\nanswers to\n'Verdia'", -0.27, 0.098, "ink")],
         [(rect(0, 0.115, 0.44, 0.20), "ink", 0), (circle(-0.11, 0.115, 0.075, 14), "pcb", 1), (circle(0.11, 0.115, 0.075, 14), "pcb", 1), (circle(-0.11, 0.115, 0.022, 8), "ink", 2), (circle(0.11, 0.115, 0.022, 8), "ink", 2)])
    bill(92, 0.96, 0.86, 0.60, "paint", [("YOGA FOR\nROUTERS", 0.09, 0.125, "white"), ("find your inner ping", -0.21, 0.066, "ink")], tilt=0.03)
    bill(187, 1.56, 0.96, 1.40, "city_teal", [("CIRCUS", 0.50, 0.185, "white"), ("GRADIENT", 0.30, 0.135, "damper"), ("always going\ndownhill", -0.54, 0.088, "white")],
         [([(-0.34, -0.36), (0.34, -0.36), (0.30, -0.10), (0.0, 0.18), (-0.30, -0.10)], "city_red", 0), ([(-0.10, -0.36), (0.10, -0.36), (0.09, -0.10), (0.0, 0.18), (-0.09, -0.10)], "white", 1),
          ([(-0.045, -0.36), (0.045, -0.36), (0.0, -0.17)], "ink", 2)])
    bill(272, 1.90, 0.84, 0.88, "spring", [("SINGLE BLOB", 0.29, 0.115, "ink"), ("seeks stable\nconnection", 0.02, 0.105, "white"), ("no hotspots", -0.32, 0.075, "ink")], tilt=-0.035)
    bill(268, 0.92, 0.72, 0.62, "white", [("FIBER?", 0.14, 0.170, "blink"), ("we also\nwonder", -0.12, 0.100, "ink")], tilt=0.05)
    p.build()


def planter_ring():
    """Pflanzinsel mit umlaufender Holzbank, Durchmesser 3 m; Blütenfarbe über tint."""
    p = Model("pflanzring")
    up(p, [(-FOOT, 1.12), (0.52, 1.12), (0.56, 1.09), (0.56, 0.99), (0.44, 0.96), (0.44, 0.0)], "city_stone", seg=28)
    up(p, [(0.455, 0.0), (0.455, 0.97), (0.40, 0.97)][::-1], "city_soil", seg=20)
    slats, inner, outer = 32, 1.14, 1.56
    for k in range(slats):
        a, half = math.tau * k / slats, math.pi / slats * 0.86
        pts = [(inner * math.cos(a - half), inner * math.sin(a - half)), (outer * math.cos(a - half), outer * math.sin(a - half)),
               (outer * math.cos(a + half), outer * math.sin(a + half)), (inner * math.cos(a + half), inner * math.sin(a + half))]
        p.merge(lib.prism(pts, X, Z, Y, 0.425, 0.465), "wood")
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        p.box((math.cos(a) * 1.33, 0.405, math.sin(a) * 1.33), (0.44, 0.04, 0.05), "frame", 0.0, rot=(0, -a, 0))
        p.box((math.cos(a) * 1.47, 0.085, math.sin(a) * 1.47), (0.05, 0.62, 0.05), "frame", 0.0, rot=(0, -a, 0))
    p.rod((0, 0.40, 0), (0, 1.45, 0), 0.055, "wood", 9, 0.0)                   # Kugelbaum in der Mitte
    crown = blob_mesh([(0, 1.90, 0, 0.62), (0.34, 1.86, 0.20, 0.44), (-0.36, 1.92, 0.12, 0.44), (0.05, 1.88, -0.38, 0.44), (0.04, 2.24, 0.02, 0.42), (-0.04, 1.62, 0.04, 0.42)], 0.16)
    p.merge(crown, "city_leaf")
    for k in range(7):                                                         # Polster rundum
        a, r = math.tau * k / 7 + 0.2, 0.40 + 0.05 * (k % 2)
        egg(p, "city_leaf", (math.cos(a) * r, 0.50, math.sin(a) * r), (0.21, 0.17 + 0.03 * (k % 3), 0.21))
    for k in range(20):                                                        # Blumenkranz
        a = math.tau * k / 20
        r = 0.77 + 0.09 * math.cos(k * 2.6)
        x, z, y = math.cos(a) * r, math.sin(a) * r, 0.565 + 0.035 * (k % 3)
        egg(p, "city_leaf", (x, 0.462, z), (0.085, 0.070, 0.085), 0.0, 1)
        with p.placed(move(x, y, z, a, 0.25 * math.sin(k))) as q:
            up(q, [(-0.03, 0.0), (0.0, 0.050), (0.022, 0.078), (0.034, 0.066), (0.030, 0.0)], "tint", seg=8)
            q.cyl((0, 0.034, 0), 0.026, 0.018, "tape", "y", seg=7, r=0.0)
    p.build()


def flagpole():
    """Fahnenmast, 7 m, mit Seil und Klampe. Das Tuch „fahne“ weht im Shader."""
    p = Model("fahnenmast")
    up(p, [(-FOOT, 0.0), (-FOOT, 0.30), (0.06, 0.30), (0.09, 0.26), (0.10, 0.10), (0.22, 0.085), (0.24, 0.056), (6.90, 0.036), (6.92, 0.060), (6.96, 0.060), (6.98, 0.0)], "white", seg=14)
    up(p, [(6.96, 0.0), (6.99, 0.062), (7.05, 0.085), (7.11, 0.062), (7.14, 0.0)], "tape", seg=14)
    p.tube([(0.062, 1.05, 0.0), (0.075, 3.0, 0.0), (0.066, 6.86, 0.0)], 0.006, "ink", seg=4)
    p.box((0.075, 1.05, 0), (0.03, 0.16, 0.03), "steel", 0.008, seg=1)
    p.build()
    f = Model("fahne")                                                         # Tuch in der x-y-Ebene, Mast bei x = 0
    bm = bmesh.new()
    nx, ny, w, h = 14, 5, 2.1, 1.3
    grid = [[bm.verts.new((w * i / nx, -h * j / ny, 0)) for i in range(nx + 1)] for j in range(ny + 1)]
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1]))
    f.merge(bm, "tint")
    f.build()


def notice_board():
    """Aushangkasten der Stadt: Dach, Glas, Korkwand voller Zettel. 1,9 m breit."""
    p = Model("aushang")
    for s in (-1, 1):
        p.box((s * 0.92, 1.06 - FOOT / 2, 0), (0.095, 2.12 + FOOT, 0.095), "city_leaf", 0.016, seg=1)
    p.box((0, 1.42, 0.0), (1.76, 1.16, 0.10), "city_leaf", 0.018, seg=1)
    p.box((0, 1.42, -0.040), (1.64, 1.04, 0.030), "card", 0.0)
    for s in (-1, 1):                                                          # Rahmen vor der Korkwand
        p.box((s * 0.85, 1.42, -0.068), (0.065, 1.16, 0.045), "city_leaf", 0.010, seg=1)
        p.box((0, 1.42 + s * 0.548, -0.068), (1.70, 0.065, 0.045), "city_leaf", 0.010, seg=1)
    p.box((0, 1.42, -0.068), (0.035, 1.06, 0.040), "city_leaf", 0.0)
    for s in (-1, 1):                                                          # Satteldach
        p.box((0, 2.185, s * 0.125), (2.16, 0.035, 0.30), "city_red", 0.010, rot=(s * 0.42, 0, 0), seg=1)
    p.box((0, 2.250, 0), (2.18, 0.045, 0.06), "city_red", 0.015, seg=1)
    with p.on("-z", (0, 1.42, -0.0552)) as q:
        notes = [(-0.60, 0.24, 0.36, 0.46, "white", 0.02), (-0.20, 0.27, 0.30, 0.38, "tape", -0.05), (-0.58, -0.28, 0.42, 0.34, "spring", -0.03),
                 (-0.18, -0.20, 0.26, 0.36, "white", 0.06), (0.24, 0.18, 0.34, 0.50, "white", -0.02), (0.62, 0.27, 0.32, 0.40, "paint", 0.04),
                 (0.24, -0.33, 0.34, 0.26, "tape", 0.05), (0.62, -0.20, 0.34, 0.44, "white", -0.04)]
        for k, (x, y, w, h, mat, a) in enumerate(notes):
            with q.placed(Matrix.Translation((x, y, 0.0006 * (k % 3))) @ Matrix.Rotation(a, 4, "Z")) as f:
                f.ink(rect(0, 0, w, h), mat, 1)
                f.cyl((0, h * 0.5 - 0.025, 0.007), 0.011, 0.012, "city_red" if k % 2 else "ink", "z", seg=7, r=0.0)
        q.box((0.06, -0.05, 0.034), (0.024, 0.10, 0.018), "steel", 0.006, seg=1)
    p.build()


# --- Schach und Musik --------------------------------------------------------------------------------

def chess_table():
    """Schachtisch aus Stein mit Brett und Partie, dazu zwei Hocker (Spieler sitzt bei +Z, Gegner bei -Z)."""
    p = Model("schachtisch")
    up(p, [(-FOOT, 0.0), (-FOOT, 0.34), (0.04, 0.34), (0.08, 0.28), (0.14, 0.13), (0.55, 0.11), (0.66, 0.20), (0.69, 0.30), (0.69, 0.0)], "city_stone", seg=16)
    p.box((0, 0.725, 0), (0.92, 0.075, 0.92), "city_stone", 0.025)
    c = 0.082
    p.box((0, 0.7655, 0), (c * 8 + 0.05, 0.008, c * 8 + 0.05), "ink", 0.0)
    for want, mat in ((0, "white"), (1, "wood")):
        p.quads_xz([((i - 3.5) * c, (j - 3.5) * c, c, c) for i in range(8) for j in range(8) if (i + j) % 2 == want], mat, 0.7702)
    pieces = [(0, 0, "K", "ink"), (2, 0, "R", "ink"), (5, 1, "p", "ink"), (1, 1, "p", "ink"), (3, 2, "Q", "ink"), (4, 3, "B", "ink"), (6, 1, "p", "ink"), (6, 3, "R", "ink"),
              (7, 7, "K", "white"), (6, 6, "p", "white"), (2, 5, "p", "white")]
    prof = {"p": (0.075, 0.017), "R": (0.085, 0.022), "B": (0.105, 0.018), "Q": (0.130, 0.022), "K": (0.140, 0.022)}
    for i, j, kind, mat in pieces:
        h, r = prof[kind]
        at = ((i - 3.5) * c, 0.7705, (j - 3.5) * c)
        body = [(0.0, 0.0), (0.0, 0.030), (0.012, 0.030), (0.022, 0.018), (h * 0.62, 0.012)]
        body += {"R": [(h * 0.66, 0.022), (h, 0.023), (h, 0.0)]}.get(kind, [(h * 0.68, r), (h * 0.84, r * 0.95), (h, 0.0)])
        up(p, body, mat, at, 9)
        if kind == "K":
            p.box((at[0], at[1] + h + 0.012, at[2]), (0.026, 0.008, 0.008), mat, 0.0)
            p.box((at[0], at[1] + h + 0.010, at[2]), (0.008, 0.034, 0.008), mat, 0.0)
    for k in range(5):                                                         # geschlagene Figuren am Rand
        with p.placed(move(0.405, 0.763, 0.34 - k * 0.055, 0, 0, 0)) as q:
            up(q, [(0.0, 0.0), (0.0, 0.024), (0.010, 0.024), (0.018, 0.013), (0.045, 0.010), (0.052, 0.017), (0.064, 0.016), (0.075, 0.0)], "white", seg=8)
    for z in (-0.88, 0.88):
        up(p, [(-FOOT, 0.0), (-FOOT, 0.17), (0.02, 0.17), (0.05, 0.12), (0.36, 0.13), (0.42, 0.20), (0.47, 0.21), (0.49, 0.19), (0.49, 0.0)], "city_stone", (0, 0, z), 16)
    p.build()


def chess_robot():
    """Der Gegner: ein kleiner Server mit Bildschirmgesicht und Greifarm. Steht auf dem Hocker, schaut nach -Z."""
    p = Model("schachcomputer")
    for s in (-1, 1):
        p.box((s * 0.13, 0.012, 0), (0.05, 0.024, 0.24), "ink", 0.008, seg=1)
    p.box((0, 0.21, 0), (0.36, 0.37, 0.30), "tint", 0.035)
    with p.on("-z", (0, 0.21, -0.15)) as q:
        q.plate(rect(0, 0.055, 0.28, 0.17), "ink", -0.004, 0.008, r=0.03)
        for s in (-1, 1):
            q.ink(circle(s * 0.055, 0.075, 0.022, 14), "led", 15)
        q.ink([(0.042 * math.cos(math.radians(a)), 0.028 + 0.022 * math.sin(math.radians(a))) for a in range(180, 361, 20)], "led", 15)
        q.quads([(0, -0.085 - k * 0.020, 0.24, 0.008) for k in range(4)], "ink", 0.001)
    for s in (-1, 1):
        with p.on("+x" if s > 0 else "-x", (s * 0.18, 0.21, 0)) as q:
            q.quads([(0, -0.08 + k * 0.032, 0.17, 0.012) for k in range(6)], "ink", 0.001)
    p.rod((0.09, 0.39, 0.06), (0.09, 0.55, 0.08), 0.007, "steel", 5, 0.0)       # Antenne
    p.merge(lib.ball(0.020), "rear", Matrix.Translation((0.09, 0.56, 0.081)))
    # Greifarm mit Dame
    p.cyl((-0.20, 0.28, -0.02), 0.045, 0.05, "frame", "x", seg=12, r=0.008)
    p.rod((-0.225, 0.28, -0.02), (-0.225, 0.56, -0.20), 0.020, "steel", 8, 0.004)
    p.cyl((-0.225, 0.56, -0.20), 0.034, 0.055, "frame", "x", seg=12, r=0.006)
    p.rod((-0.225, 0.56, -0.20), (-0.17, 0.50, -0.50), 0.017, "steel", 8, 0.004)
    p.cyl((-0.17, 0.47, -0.50), 0.024, 0.05, "frame", "y", seg=10, r=0.004)
    for s in (-1, 1):
        p.rod((-0.17 + s * 0.020, 0.45, -0.50), (-0.17 + s * 0.022, 0.40, -0.50), 0.006, "steel", 5, 0.0)
    up(p, [(0.30, 0.0), (0.30, 0.028), (0.312, 0.028), (0.322, 0.016), (0.385, 0.012), (0.395, 0.022), (0.42, 0.021), (0.435, 0.0)], "ink", (-0.17, 0, -0.50), 9)
    p.build()


def guitar():
    """Akustikgitarre; Körpermitte im Ursprung, Hals nach +X, Decke nach -Z."""
    p = Model("gitarre")
    side = [(0.0, 0.135), (-0.06, 0.150), (-0.15, 0.175), (-0.235, 0.155), (-0.285, 0.085), (-0.295, 0.0)]
    front = [(0.06, 0.110), (0.12, 0.125), (0.175, 0.110), (0.205, 0.060), (0.21, 0.0)]
    outline = [(x, y) for x, y in side[::-1]] + front
    outline = curve([(x, y, 0) for x, y in outline], 2)
    outline = [(v[0], v[1]) for v in outline]
    full = outline + [(x, -y) for x, y in outline[::-1][1:-1]]
    p.merge(lib.prism(full, X, Y, Z, -0.045, 0.045), "wood")
    p.merge(lib.prism(lib.inset(full, 0.012 if lib.area(full) > 0 else 0.012), X, Y, Z, -0.0485, -0.040), "tape")
    with p.on("-z", (0, 0, -0.0488)) as q:                                     # x zeigt hier nach links
        q.ink(circle(-0.035, 0, 0.056, 18), "ink")
        q.box((0.165, 0, 0.006), (0.022, 0.105, 0.012), "ink", 0.003, seg=1)
        q.quads([(-0.18, (k - 2.5) * 0.0065, 0.70, 0.0016) for k in range(6)], "white", 0.016)
    p.box((0.36, 0, -0.042), (0.42, 0.048, 0.030), "city_soil", 0.010, seg=1)
    p.box((0.32, 0, -0.0585), (0.50, 0.046, 0.006), "ink", 0.0)
    p.quads([], "ink", 0.0)
    p.box((0.62, 0, -0.036), (0.14, 0.075, 0.022), "city_soil", 0.010, seg=1, rot=(0, -0.18, 0))
    for k in range(3):
        for s in (-1, 1):
            p.cyl((0.58 + k * 0.040, s * 0.048, -0.034), 0.010, 0.024, "steel", "y", seg=6, r=0.0)
    p.build()


def busking():
    """Offener Gitarrenkoffer mit Münzen und kleiner Verstärker."""
    p = Model("koffer")
    def outline(t):
        pts = [(-0.52, 0.0), (-0.50, 0.14), (-0.40, 0.20), (-0.26, 0.18), (-0.16, 0.14), (-0.04, 0.15), (0.06, 0.11), (0.14, 0.055), (0.62, 0.050), (0.64, 0.0)]
        full = pts + [(x, -y) for x, y in pts[::-1][1:-1]]
        return lib.inset(full, t if lib.area(full) > 0 else t)
    outer, inner = outline(0.0), outline(0.016)
    p.merge(lib.prism(outer, X, Z, Y, 0.0, 0.022), "ink")
    n = len(outer)
    for k in range(n):                                                         # Wand
        j = (k + 1) % n
        quad = [outer[k], outer[j], inner[j], inner[k]]
        if abs(lib.area(quad)) > 1e-7:
            p.merge(lib.prism(quad, X, Z, Y, 0.0, 0.10), "ink")
    p.merge(lib.prism(outline(0.017), X, Z, Y, 0.022, 0.030), "city_red")
    with p.placed(Matrix.Translation((0, 0.10, 0.205)) @ Matrix.Rotation(1.95, 4, "X") @ Matrix.Translation((0, 0, -0.205))) as q:                      # Deckel steht auf
        q.merge(lib.prism(outer, X, Z, Y, 0.0, 0.055), "ink")
        q.merge(lib.prism(outline(0.02), X, Z, Y, -0.0045, 0.004), "city_red")
    for k in range(15):
        a, r = k * 2.39996, 0.030 * math.sqrt(k + 0.5)
        p.cyl((-0.30 + math.cos(a) * r * 1.5, 0.034 + 0.004 * (k % 3), math.sin(a) * r), 0.018, 0.006, "tape", "y", seg=9, r=0.0)
    p.box((-0.10, 0.034, 0.03), (0.12, 0.004, 0.06), "city_leaf", 0.0, rot=(0, 0.5, 0))
    p.build()
    p = Model("verstaerker")
    p.box((0, 0.20, 0), (0.44, 0.38, 0.24), "ink", 0.025)
    with p.on("-z", (0, 0.20, -0.121)) as q:
        q.plate(rect(0, -0.045, 0.38, 0.25), "city_soil", -0.003, 0.004, r=0.015)
        q.quads([(0, -0.045 + (k - 4) * 0.026, 0.36, 0.006) for k in range(9)], "tape", 0.0050)
        q.plate(rect(0, 0.125, 0.38, 0.055), "steel", -0.003, 0.004, r=0.01)
        for k in range(5):
            q.cyl((-0.14 + k * 0.055, 0.125, 0.010), 0.014, 0.014, "ink", "z", seg=9, r=0.0)
        q.quads([(0.155, 0.125, 0.016, 0.016)], "rear", 0.0052)
    p.tube([(-0.09, 0.385, 0), (-0.075, 0.42, 0), (0.075, 0.42, 0), (0.09, 0.385, 0)], 0.012, "ink", seg=5)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.cyl((sx * 0.18, 0.006, sz * 0.085), 0.02, 0.014, "steel", "y", seg=8, r=0.0)
    p.build()


def build():
    fountain()
    paving()
    monument()
    pigeon()
    book_booth()
    advertising_column()
    planter_ring()
    flagpole()
    notice_board()
    chess_table()
    chess_robot()
    guitar()
    busking()
