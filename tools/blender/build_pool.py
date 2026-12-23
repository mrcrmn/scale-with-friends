"""Billardtisch für die Kneipe: Tisch, Queue, Kugeln, Lampe → pool.glb.

    blender -b --factory-startup -P tools/blender/build_pool.py -- --preview <ordner>

Ein Gebrauchter: nachgezogenes Tuch mit Flicken, ein Fuß steht auf Bierdeckeln, der Münzeinwurf ist
zugeklebt, ein Kronkorken ersetzt einen Punkt der Bande, ein Lampenschirm stammt von woanders.
Lange Seite entlang X, Ursprung am Boden in der Mitte. Die Maße der Spielfläche müssen zu
minigames/pool/pool_table.gd passen, TUCH zu PoolView.CLOTH, RINNE zu PoolView.TRAY.
Queue: Spitze im Ursprung, Griff Richtung +Z. Lampe: Ursprung an der Unterkante der Schirme.
"""

import importlib
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from swf_lib import X, Y, Z
from tech_parts import Model, block, circle, rect, slab

# --- wie in pool_table.gd
R = 0.035
HX, HZ = 1.0, 0.5
CORNER_CUT, SIDE_CUT = 0.105, 0.07
CORNER, CORNER_HOLE = (1.012, 0.512), 0.07
SIDE, SIDE_HOLE = (0.0, 0.535), 0.06

TUCH = 0.78                           # Höhe des Tuchs
TOP = TUCH + 0.054                    # Oberkante der Bande
OUT = (1.19, 0.69)                    # halbe Außenmaße
BACK = 0.052                          # so tief ist das Gummi der Bande
RINNE = (-0.4, 0.665, 0.545, 0.612)   # Kugelrinne: x von, x bis, Boden, Mitte in z; Platz für 15 Kugeln

POCKETS = [(sx * CORNER[0], sz * CORNER[1], CORNER_HOLE) for sx in (-1, 1) for sz in (-1, 1)] + [(0.0, sz * SIDE[1], SIDE_HOLE) for sz in (-1, 1)]


def holes(ob, grow, low=TUCH - 0.4):
    for x, z, r in POCKETS:
        ob = lib.cut(ob, slab(circle(x, z, r + grow, 32), "pool_leather", X, Z, Y, low, TUCH + 0.3), "DIFFERENCE")
    return ob


def bed(p):
    p.skin([holes(slab(rect(0, 0, 2 * HX + 0.12, 2 * HZ + 0.12), "pool_cloth", X, Z, Y, TUCH - 0.05, TUCH), 0.005)])
    # Abgespielt: Hier liegt immer die Weiße, dort schlägt immer der Aufbau ein. Dazu ein Flicken
    with p.on("+y", (0, TUCH, 0)) as q:
        q.ink([(-0.5 + 0.05 * math.cos(a), 0.034 * math.sin(a)) for a in (math.tau * k / 36 for k in range(36))], "pool_worn", 1)
        for x, y, turn, far, wide in ((-0.44, 0.004, 0.02, 0.34, 0.0045), (-0.45, -0.012, -0.05, 0.22, 0.0035), (-0.46, 0.014, 0.09, 0.17, 0.003),
                                      (0.31, 0.05, 0.5, 0.12, 0.003), (0.62, -0.09, -0.8, 0.1, 0.003), (-0.72, 0.21, 0.3, 0.13, 0.003)):
            streak = [(far * t, wide * math.sin(math.pi * t) ** 0.6 * s) for s, ts in ((-1, range(0, 11)), (1, range(9, 0, -1))) for t in (k / 10 for k in ts)]
            q.ink([(x + a * math.cos(turn) - b * math.sin(turn), y + a * math.sin(turn) + b * math.cos(turn)) for a, b in streak], "pool_worn", 1)
        q.ink(circle(-0.5, 0.0, 0.011, 14), "pool_ivory", 2)
        q.ink(circle(0.5, 0.0, 0.011, 14), "pool_ivory", 2)
        patch = [(0.60, -0.36), (0.73, -0.345), (0.715, -0.235), (0.585, -0.255)]
        q.ink(patch, "pool_patch", 1, 0.012, 3)
        for k in range(4):                                                              # grob genähte Naht
            a, b = Vector(patch[k]), Vector(patch[(k + 1) % 4])
            n = 6
            for i in range(n):
                c = a + (b - a) * ((i + 0.5) / n)
                d = (b - a).normalized()
                m = Vector((-d.y, d.x))
                q.ink([tuple(c + d * s * 0.0022 + m * t * 0.0085) for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))], "pool_ivory", 2)


def cushions(p):
    """Sechs Gummis. Die Backen folgen der Rechnung, enden hinten aber vor dem Taschenkreis, sonst blieben Splitter."""
    long = [(SIDE_CUT, HZ), (HX - CORNER_CUT, HZ), (HX - CORNER_CUT + 0.036, HZ + BACK), (SIDE_CUT + 0.001, HZ + BACK)]
    end, back = HZ - CORNER_CUT, HZ - CORNER_CUT + 0.036
    for sx in (-1, 1):
        for sz in (-1, 1):
            nose(p, [(sx * x, sz * z) for x, z in long], (0, -sz))
        nose(p, [(sx * HX, end), (sx * HX, -end), (sx * (HX + BACK), -back), (sx * (HX + BACK), back)], (-sx, 0))


def nose(p, poly, inward):
    if lib.area(poly) < 0:
        poly = list(reversed(poly))
    up = holes(slab(poly, "pool_cloth", X, Z, Y, TUCH + 0.024, TOP - 0.004, 0.006, 3), 0.004)
    tech.soften(up, 0.0045)
    under = [(x - inward[0] * 0.016, z - inward[1] * 0.016) for x, z in poly]
    low = holes(slab(under, "pool_cloth", X, Z, Y, TUCH - 0.002, TUCH + 0.03, 0.004, 2), 0.004)
    p.skin([up, low])


def rails(p):
    ring = slab(rect(0, 0, OUT[0] * 2, OUT[1] * 2), "pool_wood", X, Z, Y, TUCH - 0.075, TOP, 0.11, 8)
    ring = lib.cut(ring, slab(rect(0, 0, 2 * (HX + BACK), 2 * (HZ + BACK)), "pool_wood", X, Z, Y, 0.0, 2.0), "DIFFERENCE")
    ring = holes(ring, 0.012)
    tech.soften(ring, 0.009, 3)
    p.skin([ring])
    # Messing an den Ecken und Mitteltaschen, umgreift die Bande
    for sx in (-1, 1):
        for sz in (-1, 1):
            cap = slab(rect(0, 0, OUT[0] * 2 + 0.008, OUT[1] * 2 + 0.008), "pool_brass", X, Z, Y, TUCH - 0.035, TOP + 0.004, 0.113, 8)
            cap = lib.cut(cap, slab([(sx * 0.955, sz * 0.74), (sx * 0.955, sz * 0.575), (sx * 1.075, sz * 0.455), (sx * 1.24, sz * 0.455), (sx * 1.24, sz * 0.74)],
                                    "pool_brass", X, Z, Y, 0.0, 2.0), "INTERSECT")
            cap = holes(cap, 0.012)
            weld(cap, 0.006)
            tech.soften(cap, 0.003)
            p.skin([cap])
            for x, z in ((1.0, 0.655), (1.155, 0.5)):
                p.cyl((sx * x, TOP + 0.005, sz * z), 0.008, 0.004, "pool_dark", seg=10, r=0.001)
    for sz in (-1, 1):
        cap = slab(rect(0, sz * 0.64, 0.24, 0.115), "pool_brass", X, Z, Y, TUCH - 0.035, TOP + 0.004, 0.012, 3)
        cap = holes(cap, 0.012)
        tech.soften(cap, 0.003)
        p.skin([cap])
        for x in (-0.1, 0.1):
            p.cyl((x, TOP + 0.005, sz * 0.665), 0.008, 0.004, "pool_dark", seg=10, r=0.001)
    # Einlagen auf Viertel und Achtel der Länge; eine fehlt, dort klemmt ein Kronkorken
    spots = [(x, sz * 0.622) for sz in (-1, 1) for x in (-0.75, -0.5, -0.25, 0.25, 0.5, 0.75)] + [(sx * 1.122, z) for sx in (-1, 1) for z in (-0.25, 0.0, 0.25)]
    with p.on("+y", (0, TOP, 0)) as q:
        for x, z in spots:
            if (x, z) == (0.5, 0.622):
                continue
            q.ink([(x - 0.013, -z), (x, -z - 0.013), (x + 0.013, -z), (x, -z + 0.013)], "pool_ivory", 1)
        ring_mark(q, -0.62, -0.634, 0.031)                                              # Rand vom Bierglas
        ring_mark(q, -0.585, -0.617, 0.031)
        q.ink(lib.rounded(rect(0.885, 0.63, 0.012, 0.04), 0.005, 3), "pool_dark", 1)    # Zigarette vergessen
    teeth = [(0.0165 if k % 2 else 0.0145, math.tau * k / 42) for k in range(42)]
    p.merge(lib.prism([(0.5 + r * math.cos(a), 0.622 + r * math.sin(a)) for r, a in teeth], X, Z, Y, TOP - 0.002, TOP + 0.0045), "pool_dot")
    p.cyl((0.5, TOP + 0.0045, 0.622), 0.0125, 0.0035, "pool_dot", seg=18, r=0.0015)


def weld(ob, dist):
    """Winzige Kanten vom Schneiden schließen, sonst schießt das Runden über die Ecke."""
    bm = lib.bmesh.new()
    bm.from_mesh(ob.data)
    lib.bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=dist)
    lib.bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0005)
    bm.to_mesh(ob.data)
    bm.free()


def ring_mark(q, x, y, r, w=0.004):
    n = 26
    for k in range(n - 4):                                                              # nicht ganz geschlossen
        a, b = math.tau * k / n, math.tau * (k + 1) / n
        q.ink([(x + (r + s) * math.cos(t), y + (r + s) * math.sin(t)) for s, t in ((0, a), (w, a), (w, b), (0, b))], "pool_dark", 1)


def cups(p):
    """Lederne Fangtaschen; über dem Tuch steht der Kragen nur hinten, vorn rollen die Kugeln hinein."""
    for x, z, r in POCKETS:
        o = r + 0.012
        p.turned([(-0.15, 0.0), (-0.15, o * 0.75), (-0.12, o * 0.94), (-0.06, o), (-0.004, o), (-0.004, r + 0.003), (-0.06, r + 0.001), (-0.115, r * 0.9), (-0.13, 0.0)],
                 "pool_leather", (x, TUCH, z), "y", 28)
        collar = Model("tmp").turned([(-0.02, o), (0.046, o), (0.053, o - 0.004), (0.05, r + 0.003), (-0.02, r + 0.003)], "pool_leather", (x, TUCH, z), "y", 28)
        p.skin([lib.cut(tech.to_object(collar.bm, None), slab(rect(0, 0, 2 * HX + 0.092, 2 * HZ + 0.092), "pool_leather", X, Z, Y, 0.0, 2.0), "DIFFERENCE")])


def cabinet(p):
    p.skin([holes(block((2.08, 0.26, 1.06), "pool_side", (0, TUCH - 0.19, 0), 0.03, 3), 0.0, TUCH - 0.1405)])
    p.skin([holes(block((2.16, 0.05, 1.14), "pool_dark", (0, TUCH - 0.085, 0), 0.012), 0.011)])
    p.box((0, TUCH - 0.33, 0), (2.14, 0.06, 1.12), "pool_dark", 0.02)
    for side, w, d in (("+z", 2.0, 0.53), ("-z", 2.0, 0.53), ("+x", 0.98, 1.04), ("-x", 0.98, 1.04)):
        at = {"+z": (0, 0, d), "-z": (0, 0, -d), "+x": (d, 0, 0), "-x": (-d, 0, 0)}[side]
        with p.on(side, at) as q:
            n = 3 if w > 1.5 else 1
            for k in range(n):
                if side == "+z":
                    continue                                                            # dort sitzen Kugelrinne und Münzeinwurf
                x = (k - (n - 1) / 2) * w / n
                panel = lib.rounded(rect(x, TUCH - 0.205, w / n - 0.1, 0.15), 0.02, 4)
                q.plate(panel, "pool_dark", -0.004, 0.006)
                q.plate(lib.inset(panel, 0.014), "pool_side", 0.0, 0.01)


def legs(p):
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * 0.86, sz * 0.38
            low = 0.034 if (sx, sz) == (1, 1) else 0.018
            rings = []
            for y, s in ((TUCH - 0.33, 0.165), (0.40, 0.17), (0.36, 0.15), (0.16, 0.11), (0.12, 0.125), (0.075, 0.125), (0.05, 0.1), (low, 0.092)):
                rings.append([(x + a, y, z + b) for a, b in lib.rounded(rect(0, 0, s, s), s * 0.22, 4)])
            p.loft(rings, "pool_wood")
            p.box((x, 0.098, z), (0.134, 0.012, 0.134), "pool_brass", 0.004)
            p.cyl((x, low - 0.007, z), 0.05, 0.02, "pool_dark", seg=16, r=0.004)
    # Der vierte Fuß ist zu kurz: Bierdeckel darunter
    for k, (mat, turn) in enumerate((("card", 0.2), ("pool_tape", -0.35), ("pool_dot", 0.55), ("card", 0.05))):
        p.box((0.86 + 0.004 * k, 0.0035 + k * 0.0062, 0.38 - 0.003 * k), (0.15, 0.0058, 0.15), mat, 0.002, rot=(0, turn, 0), seg=1)


def tray(p):
    """Rinne, in der die versenkten Kugeln landen, und der stillgelegte Münzeinwurf."""
    x0, x1, floor, z = RINNE
    mid, w = (x0 + x1) / 2, x1 - x0
    p.box((mid, floor - 0.012, z - 0.012), (w + 0.05, 0.024, 0.135), "pool_dark", 0.008)
    p.box((mid, floor + 0.012, z + 0.046), (w + 0.05, 0.05, 0.018), "pool_wood", 0.007, seg=3)
    for x in (x0 - 0.016, x1 + 0.016):
        p.box((x, floor + 0.03, z - 0.012), (0.02, 0.1, 0.13), "pool_wood", 0.007, seg=3)
    p.box((mid, floor + 0.05, 0.532), (w + 0.03, 0.115, 0.008), "pool_leather", 0.002)
    with p.on("+z", (-0.72, floor + 0.04, 0.532)) as q:
        q.plate(rect(0, 0, 0.26, 0.15), "pool_brass", 0.0, 0.01, 0.014)
        for k in range(3):
            q.box((-0.07 + 0.07 * k, 0.03, 0.012), (0.036, 0.007, 0.006), "pool_black", 0.001)
        q.box((0, -0.035, 0.02), (0.17, 0.036, 0.03), "steel", 0.006)
        for turn, dx in ((0.42, 0.0), (-0.36, 0.01)):                                   # über Kreuz zugeklebt
            q.box((dx, 0.0, 0.0365 if turn > 0 else 0.0375), (0.3, 0.042, 0.0016), "pool_tape", 0.0, rot=(0, 0, turn))


def hooks(p):
    """Zwei Holzhalter hinten unter der Bande: Dort liegen die Queues, PoolView.resting()."""
    for x in (-0.42, 0.42):
        p.box((x, 0.6, -0.545), (0.05, 0.17, 0.03), "pool_dark", 0.01)
        for y in (0.535, 0.62):
            p.box((x, y - 0.012, -0.595), (0.045, 0.022, 0.095), "pool_wood", 0.008)
            p.box((x, y + 0.008, -0.638), (0.045, 0.045, 0.018), "pool_wood", 0.007)


def chalk(p):
    for x, z, turn in ((0.33, -0.632, 0.3), (-1.13, 0.12, 0.8)):
        p.box((x, TOP + 0.0135, z), (0.027, 0.027, 0.027), "pool_chalk", 0.003, rot=(0, turn, 0))
        p.cyl((x, TOP + 0.0268, z), 0.0085, 0.001, "pool_patch", seg=12, r=0.0)
    with p.on("+y", (0, TOP, 0)) as q:
        q.ink(lib.rounded([(0.35, 0.655), (0.40, 0.648), (0.42, 0.622), (0.36, 0.612)], 0.012, 3), "pool_chalk", 1)


def table():
    p = Model("pool_tisch")
    bed(p)
    cushions(p)
    rails(p)
    cups(p)
    cabinet(p)
    legs(p)
    tray(p)
    chalk(p)
    hooks(p)
    p.build(40)


def cue():
    """Etwas dicker als echt, damit er in Blobhänden nach etwas aussieht."""
    p = Model("pool_queue")

    def cone(z0, z1, r0, r1, mat, seg=14):
        p.turned([(z0, 0.0), (z0, r0), (z1, r1), (z1, 0.0)], mat, (0, 0, 0), "z", seg)

    p.turned([(0.0, 0.0), (0.001, 0.005), (0.004, 0.0078), (0.012, 0.0085), (0.012, 0.0)], "pool_chalk", (0, 0, 0), "z", 14)
    cone(0.012, 0.036, 0.0085, 0.0088, "pool_ivory")
    cone(0.036, 0.74, 0.0088, 0.0135, "pool_maple")
    cone(0.74, 0.752, 0.0146, 0.0148, "pool_brass")
    cone(0.752, 0.764, 0.0146, 0.0148, "pool_ivory")
    cone(0.764, 0.98, 0.0142, 0.0165, "pool_dark")
    for k in range(4):                                                                  # Spitzen im Griffholz
        a = math.tau * k / 4
        tip, foot = 0.79, 0.95
        rings = []
        for z, half in ((tip, 0.02), (foot, 0.62)):
            r = 0.0142 + (0.0165 - 0.0142) * (z - 0.764) / 0.216 + 0.0004
            rings.append([(r * math.cos(a + half * s), r * math.sin(a + half * s), z) for s in (-1, 0, 1)] + [(0.004 * math.cos(a), 0.004 * math.sin(a), z)])
        p.loft(rings, "pool_maple")
    cone(0.98, 1.25, 0.0172, 0.0188, "pool_wrap")
    for z in (0.98, 1.25):
        p.torus((0, 0, z), 0.0178 if z < 1 else 0.0188, 0.0022, "pool_brass", "z", 14, 6)
    cone(1.25, 1.375, 0.0186, 0.0205, "pool_dark")
    cone(1.31, 1.34, 0.0204, 0.0208, "pool_tape")                                       # geflickt
    p.turned([(1.375, 0.0), (1.375, 0.0208), (1.392, 0.02), (1.4, 0.014), (1.4, 0.0)], "pool_leather", (0, 0, 0), "z", 14)
    p.build(40)


def ball(name, body, axis_cap=None, caps=(), stripe=None, number=None):
    """Kugel mit runden Flecken oder einem Streifen: So sieht man sie rollen. Die Zahl steht auf beiden Polen."""
    p = Model(name)
    edges = sorted({0.0, math.pi} | {c for c, _m in caps} | {math.pi - c for c, _m in caps} | ({stripe[0], math.pi - stripe[0]} if stripe else set()))
    for a, b in zip(edges, edges[1:]):
        mid = (a + b) / 2
        mat = body
        for c, m in caps:
            if mid < c or mid > math.pi - c:
                mat = m
        if stripe and stripe[0] < mid < math.pi - stripe[0]:
            mat = stripe[1]
        n = max(2, round((b - a) / 0.26))
        prof = [(R * math.cos(b + (a - b) * k / n), R * math.sin(b + (a - b) * k / n)) for k in range(n + 1)]
        bm = lib.bmesh.new()
        rings = []
        for x, r in prof:
            rings.append([bm.verts.new((x, 0, 0))] if r < 1e-5 else [bm.verts.new((x, r * math.cos(t * math.tau / 24), r * math.sin(t * math.tau / 24))) for t in range(24)])
        for lo, hi in zip(rings, rings[1:]):
            for t in range(24):
                j = (t + 1) % 24
                if len(lo) == 1:
                    bm.faces.new((lo[0], hi[t], hi[j]))
                elif len(hi) == 1:
                    bm.faces.new((lo[t], hi[0], lo[j]))
                else:
                    bm.faces.new((lo[t], hi[t], hi[j], lo[j]))
        p.merge(bm, mat)
    if axis_cap:                                                                        # Punkte rundum für die Weiße
        for d in (Y, Z, (0, -1, 0), (0, 0, -1)):
            dot(p, Vector(d), axis_cap[0], axis_cap[1])
    if number:
        for s in (-1, 1):
            digits(p, str(number), s)
    lib.bmesh.ops.remove_doubles(p.bm, verts=p.bm.verts, dist=1e-6)
    lib.bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces)
    p.build(70)


def digits(p, text, side):
    """Zahl auf dem Pol ±X, um die Kugel gebogen. 6 und 9 bekommen einen Strich darunter."""
    curve = bpy.data.curves.new("zahl", "FONT")
    curve.body = text
    curve.offset = 0.018                                                                # etwas fetter
    ob = bpy.data.objects.new("zahl", curve)
    bpy.context.scene.collection.objects.link(ob)
    mesh = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = lib.bmesh.new()
    bm.from_mesh(mesh)
    bpy.data.objects.remove(ob)
    bpy.data.curves.remove(curve)
    bpy.data.meshes.remove(mesh)
    if text in "69":
        x0, x1 = min(v.co.x for v in bm.verts), max(v.co.x for v in bm.verts)
        bm.faces.new([bm.verts.new(c) for c in ((x0, -0.2, 0), (x1, -0.2, 0), (x1, -0.09, 0), (x0, -0.09, 0))])
    lib.bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    lib.bmesh.ops.triangulate(bm, faces=bm.faces)
    for _k in range(3):                                                                 # kurze Kanten, damit nichts in die Kugel sinkt
        long = [e for e in bm.edges if e.calc_length() > 0.22]
        if long:
            lib.bmesh.ops.subdivide_edges(bm, edges=long, cuts=1)
            lib.bmesh.ops.triangulate(bm, faces=bm.faces)
    xs, ys = [v.co.x for v in bm.verts], [v.co.y for v in bm.verts]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    scale = min(0.62 / (max(ys) - min(ys)), 0.62 / (max(xs) - min(xs)))                 # rad, passt in den hellen Fleck
    for v in bm.verts:
        u, w = (v.co.x - cx) * scale, (v.co.y - cy) * scale
        v.co = Vector((side, w, -side * u)).normalized() * (R + 0.0003)
    p.merge(bm, "pool_black")


def dot(p, d, half, mat):
    """Fleck, der auf der Kugel liegt."""
    u = d.orthogonal().normalized()
    v = d.cross(u)
    r = R + 0.0002
    bm = lib.bmesh.new()
    mid = bm.verts.new(d * r)
    ring = [bm.verts.new((d * math.cos(half) + (u * math.cos(t * math.tau / 14) + v * math.sin(t * math.tau / 14)) * math.sin(half)) * r) for t in range(14)]
    for t in range(14):
        bm.faces.new((mid, ring[t], ring[(t + 1) % 14]))
    p.merge(bm, mat)


def lamp():
    """Drei Emailleschirme an einer Messingstange; einer ist ersetzt."""
    p = Model("pool_lampe")
    bar = 0.33
    p.rod((-0.86, bar, 0), (0.86, bar, 0), 0.016, "pool_brass", 14)
    for s in (-1, 1):
        p.turned([(0.0, 0.0), (0.0, 0.022), (0.02, 0.026), (0.045, 0.012), (0.055, 0.0)], "pool_brass", (s * 0.86, bar, 0), "x", 14) if s > 0 else \
            p.turned([(-0.055, 0.0), (-0.045, 0.012), (-0.02, 0.026), (0.0, 0.022), (0.0, 0.0)], "pool_brass", (s * 0.86, bar, 0), "x", 14)
        p.cyl((s * 0.55, bar, 0), 0.022, 0.03, "pool_dark", "x", seg=12, r=0.004)
        p.torus((s * 0.55, bar + 0.036, 0), 0.014, 0.004, "pool_brass", "z", 14, 6)
    for x, mat in ((-0.6, "pool_shade"), (0.0, "pool_shade"), (0.6, "pool_shade_red")):
        p.cyl((x, bar - 0.05, 0), 0.014, 0.1, "pool_brass", seg=12)
        p.turned([(0.16, 0.0), (0.16, 0.052), (0.215, 0.05), (0.255, 0.034), (0.262, 0.0)], "pool_brass", (x, 0, 0), "y", 20)
        outer = [(0.0, 0.205), (0.006, 0.209), (0.012, 0.206)] + [(0.012 + 0.156 * math.sin(k / 9 * 1.35) / math.sin(1.35), 0.206 - 0.15 * (k / 9) ** 1.35) for k in range(1, 10)]
        inner = [(y - 0.006, r - 0.006) for y, r in outer[2:]]
        p.turned(outer + list(reversed(inner)) + [(0.004, 0.2)], mat, (x, 0, 0), "y", 32)
        lining = [(0.0045, 0.1985)] + [(y - 0.0075, r - 0.0075) for y, r in outer[2:]]
        p.turned(lining + [(0.158, 0.0)], "pool_inside", (x, 0, 0), "y", 32)
        p.turned([(0.045, 0.0), (0.05, 0.02), (0.07, 0.034), (0.095, 0.032), (0.125, 0.018), (0.15, 0.015), (0.15, 0.0)], "pool_bulb", (x, 0, 0), "y", 16)
    p.build(45)


def chain():
    """0,3 m Kette, oben und unten passend aneinanderzusetzen; Ursprung unten."""
    p = Model("pool_kette")
    n = 10
    for k in range(n):
        y = 0.3 * (k + 0.5) / n
        flat = k % 2 == 0
        pts = []
        for i in range(13):
            a = math.tau * i / 12
            u, v = 0.0085 * math.cos(a), 0.0195 * math.sin(a)
            pts.append((u, y + v, 0) if flat else (0, y + v, u))
        p.tube(pts, 0.0028, "pool_brass", 5)
    p.build(60)


stage = lib.Stage("SWF_Pool", "pool.glb", "Pool")
table()
cue()
ball("pool_kugel_0", "pool_ivory", (0.2, "pool_dot"), ((0.2, "pool_dot"),))
for i in (1, 2, 3):
    ball("pool_kugel_%d" % i, "pool_amber", None, ((0.46, "pool_ivory"),))
for i in (4, 5, 6):
    ball("pool_kugel_%d" % i, "pool_ivory", None, (), (0.98, "pool_blue"))
ball("pool_kugel_7", "pool_black", None, ((0.42, "pool_ivory"),))
# 8-Ball und 9-Ball: Volle 1–7, die 8, Halbe 9–15 in denselben Farben. Farben wie in PoolPanel.COLORS
BUNT = ("pool_yellow", "pool_blue", "pool_red", "pool_purple", "pool_orange", "pool_green", "pool_maroon")
for i in range(1, 16):
    if i <= 8:
        ball("pool_bunt_%d" % i, "pool_black" if i == 8 else BUNT[i - 1], None, ((0.52, "pool_ivory"),), None, i)
    else:
        ball("pool_bunt_%d" % i, "pool_ivory", None, (), (0.86, BUNT[i - 9]), i)
lamp()
chain()
tech.shelve(0.4)
result = stage.finish()
print("POOL", result)
if "--preview" in sys.argv:
    folder = sys.argv[sys.argv.index("--preview") + 1]
    lib.tint_material()
    lib.closeups(stage, folder, {"tisch": ["pool_tisch"]}, (-0.45, 0.7, 0.8))
    lib.closeups(stage, folder, {"tisch_seite": ["pool_tisch"]}, (0.25, 0.12, 1.0))
    lib.closeups(stage, folder, {"queue": ["pool_queue"], "lampe": ["pool_lampe"], "kette": ["pool_kette"], "kugeln": ["pool_kugel_%d" % i for i in (0, 1, 4, 7)]}, (-0.7, 0.1, 0.6))
    lib.closeups(stage, folder, {"bunt_%d" % i: ["pool_bunt_%d" % i] for i in (2, 6, 8, 12)}, (-1.0, 0.25, 0.5))
