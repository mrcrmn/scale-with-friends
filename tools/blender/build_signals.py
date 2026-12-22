"""Ampeln, Verkehrszeichen und Kreisverkehr (swf_lib.py), schreibt assets/models/signals.glb.

world/signals.gd stellt die Ampeln auf (Plan: world/terrain/signal_plan.gd), world/road_signs.gd die
Schilder (Plan: world/terrain/sign_plan.gd).

- Vorderseite +Z zeigt zum Fahrer. Masten: Ursprung unten am Boden. Schilder, Signalgeber und
  Leuchten: Ursprung in der Mitte, Rückseite bei z = 0.
- „post“ ist genau 1 m hoch und wird gestreckt. Der Ausleger zeigt nach -X, über die Fahrbahn.
- „lens_*“ sind die leuchtenden Flächen; ihre Farbe kommt je Instanz (world/signal_lamp.gdshader).
- Alles, was sich im Spiel ändert (Prozent, Ortsnamen, Ziele), schreibt Label3D auf leere Tafeln.

blender -b --factory-startup -P tools/blender/build_signals.py [-- --preview <ordner>]
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib  # noqa: E402

TAU = math.tau
stage = lib.Stage("SWF_Signals", "signals.glb", "Signals")
STEP = 0.004          # so weit liegen aufgeklebte Flächen übereinander
_at = [0.0, 0.0]


def part(name):
    return lib.Part(name)


def done(p, angle=32.0):
    """Teil fertig, sein Ursprung bleibt auch der im Spiel."""
    return p.build(angle)


def flat(p, poly, z0, z1, mat, r=0.0, seg=7, at=(0, 0)):
    """Fläche in der x-y-Ebene von z0 bis z1 (ohne Fase, für Zeichen auf Schildern)."""
    if r > 0:
        poly = lib.rounded(poly, r, seg)
    p.merge(lib.prism(poly, lib.X, lib.Y, lib.Z, z0, z1, (at[0], at[1], 0)), mat)


def slab(p, poly, z0, z1, mat, r=0.0, bevel=0.004, seg=8, back="sig_zinc"):
    """Blech mit gerundeten Ecken und weicher Kante, hinten blank."""
    bm = lib.prism(lib.rounded(poly, r, seg) if r > 0 else poly, lib.X, lib.Y, lib.Z, z0, z1)
    rim = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
    bmesh.ops.bevel(bm, geom=rim, offset=bevel, segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
    bm.normal_update()
    for face in bm.faces:
        face.material_index = lib.MATS.index(back if face.normal.z < -0.3 else mat)
    p.merge(bm)


def circle(r, n=44, at=(0, 0), a0=0.0, a1=TAU):
    full = abs(a1 - a0 - TAU) < 1e-6
    return [(at[0] + r * math.cos(a0 + (a1 - a0) * k / (n if full else n - 1)),
             at[1] + r * math.sin(a0 + (a1 - a0) * k / (n if full else n - 1))) for k in range(n)]


def ring(p, r0, r1, z0, z1, mat, n=36, at=(0, 0)):
    bm = bmesh.new()
    v = [[bm.verts.new((at[0] + r * math.cos(k * TAU / n), at[1] + r * math.sin(k * TAU / n), z)) for k in range(n)]
         for r, z in ((r0, z0), (r0, z1), (r1, z1), (r1, z0))]
    for i in range(4):
        for k in range(n):
            j = (k + 1) % n
            bm.faces.new((v[i][k], v[i][j], v[(i + 1) % 4][j], v[(i + 1) % 4][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)


def stroke(p, pts, width, z0, z1, mat, cap=True):
    """Breite Linie mit runden Enden und Ecken (Pfeile, Kurven, Kreuze)."""
    pts = [Vector(q) for q in pts]
    h = width * 0.5
    left, right = [], []
    for i, q in enumerate(pts):
        a = (q - pts[i - 1]).normalized() if i > 0 else (pts[1] - q).normalized()
        b = (pts[i + 1] - q).normalized() if i < len(pts) - 1 else a
        t = (a + b).normalized()
        n = Vector((-t.y, t.x))
        k = h / max(0.4, n.dot(Vector((-a.y, a.x))))
        left.append(q + n * k)
        right.append(q - n * k)
    poly = [tuple(q) for q in right]
    if cap:
        d = (pts[-1] - pts[-2]).normalized()
        w = math.atan2(d.y, d.x)
        poly += [tuple(pts[-1] + Vector((math.cos(w - math.pi / 2 + math.pi * k / 6), math.sin(w - math.pi / 2 + math.pi * k / 6))) * h) for k in range(1, 6)]
    poly += [tuple(q) for q in reversed(left)]
    if cap:
        d = (pts[0] - pts[1]).normalized()
        w = math.atan2(d.y, d.x)
        poly += [tuple(pts[0] + Vector((math.cos(w - math.pi / 2 + math.pi * k / 6), math.sin(w - math.pi / 2 + math.pi * k / 6))) * h) for k in range(1, 6)]
    flat(p, poly, z0, z1, mat)


def head(p, tip, angle, size, z0, z1, mat):
    """Pfeilspitze; angle: Richtung (0 = rechts, 90° = oben)."""
    c, s = math.cos(angle), math.sin(angle)
    pts = [(0.0, 0.0), (-size, size * 0.72), (-size, -size * 0.72)]
    flat(p, [(tip[0] + x * c - y * s, tip[1] + x * s + y * c) for x, y in pts], z0, z1, mat, size * 0.06, 2)


def text(p, s, size, z0, z1, mat, at=(0, 0), bold=0.012, wide=1.0):
    """Schrift als Netz (eingebaute Schrift von Blender)."""
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body = s
    cu.size = size
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    cu.offset = bold
    cu.resolution_u = 5 if size > 0.1 else 2
    cu.extrude = (z1 - z0) * 0.5
    ob = bpy.data.objects.new("txt", cu)
    stage.scene.collection.objects.link(ob)
    bpy.context.view_layer.update()
    me = ob.to_mesh()
    bm = bmesh.new()
    bm.from_mesh(me)
    ob.to_mesh_clear()
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    mid = Vector(((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, 0))
    bmesh.ops.transform(bm, matrix=Matrix.Translation((at[0], at[1], (z0 + z1) / 2)) @ Matrix.Diagonal((wide, 1, 1, 1)) @ Matrix.Translation(-mid), verts=bm.verts)
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.curves.remove(cu)
    p.merge(bm, mat)


def bracket(p, half=0.2):
    """Haltebänder auf der Rückseite, passen um den 6-cm-Pfosten."""
    for y in (-half, half):
        p.box((0, y, -0.012), (0.2, 0.035, 0.024), "sig_zinc", 0.004, seg=1)
        p.box((0, y, -0.045), (0.085, 0.035, 0.075), "sig_zinc", 0.012, seg=2)


# --- Masten -----------------------------------------------------------------------------------------

def turned(p, profile, mat, seg=16, c=(0, 0, 0)):
    """Drehkörper um die Hochachse: profile [(Höhe, Radius)]."""
    bm = bmesh.new()
    rings = []
    for y, r in profile:
        rings.append([bm.verts.new((0, y, 0))] if r < 1e-5 else
                     [bm.verts.new((r * math.cos(k * TAU / seg), y, r * math.sin(k * TAU / seg))) for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            if len(a) == 1:
                bm.faces.new((a[0], b[j], b[k]))
            elif len(b) == 1:
                bm.faces.new((a[k], a[j], b[0]))
            else:
                bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat, Matrix.Translation(Vector(c)))


def foot(p, r, bolts=4):
    p.box((0, 0.012, 0), (r * 4.2, 0.03, r * 4.2), "sig_zinc", 0.01, seg=2)
    for k in range(bolts):
        w = TAU * (k + 0.5) / bolts
        p.cyl((math.cos(w) * r * 2.35, 0.04, math.sin(w) * r * 2.35), 0.018, 0.035, "sig_dark", seg=6, r=0.004)


p = part("post")
p.cyl((0, 0.5, 0), 0.03, 1.0, "sig_zinc", seg=12, r=0.0)
done(p)

p = part("post_cap")
turned(p, [(-0.004, 0.034), (0.016, 0.034), (0.03, 0.022), (0.034, 0.0)], "sig_dark", 12)
done(p)

ARM_Y = 6.0
p = part("mast")
turned(p, [(0.0, 0.13), (0.42, 0.128), (0.5, 0.098), (ARM_Y + 0.12, 0.07), (ARM_Y + 0.16, 0.05), (ARM_Y + 0.17, 0.0)], "sig_pole", 18)
foot(p, 0.13)
p.box((0, 0.95, 0.092), (0.11, 0.3, 0.03), "sig_zinc", 0.008)                    # Klappe
p.cyl((0.03, 0.95, 0.11), 0.01, 0.012, "sig_dark", "z", seg=8, r=0.002)
for y in (1.6, 1.72):
    turned(p, [(y - 0.02, 0.0965), (y, 0.099), (y + 0.02, 0.0965)], "sig_yellow", 18)
done(p)


def arm(name, length, heads):
    q = part(name)
    pts = []
    for k in range(13):
        u = k / 12
        pts.append((-length * u, ARM_Y - 0.55 + 0.62 * math.sin(min(1.0, u * 1.35) * math.pi / 2), 0))
    q.tube(pts, 0.055, "sig_pole", 12)
    q.cyl((pts[0][0], pts[0][1], 0), 0.1, 0.2, "sig_pole", seg=16, r=0.02)          # Schelle am Mast
    q.rod((0.0, ARM_Y + 0.08, 0), (-length * 0.42, ARM_Y + 0.05, 0), 0.016, "sig_zinc", 8)
    q.cyl((-length - 0.01, ARM_Y + 0.07, 0), 0.06, 0.05, "sig_dark", "x", seg=12, r=0.012)
    for x in heads:
        q.box((x, ARM_Y - 0.02, 0.02), (0.07, 0.34, 0.06), "sig_zinc", 0.012)
        q.box((x, ARM_Y + 0.06, 0), (0.12, 0.15, 0.14), "sig_dark", 0.02)
    done(q)


# Köpfe hängen über den Spuren: am langen Ausleger zwei, am kurzen einer
arm("arm_long", 5.9, (-2.35, -5.5))
arm("arm_short", 2.75, (-2.35,))

p = part("pole")                                                                   # niedriger Mast am Rand
turned(p, [(0.0, 0.075), (0.24, 0.074), (0.29, 0.055), (3.42, 0.05), (3.45, 0.034), (3.455, 0.0)], "sig_pole", 14)
foot(p, 0.075)
turned(p, [(1.38, 0.0535), (1.4, 0.056), (1.42, 0.0535)], "sig_yellow", 14)
done(p)


# --- Signalgeber -----------------------------------------------------------------------------------

def visor(p, y, r, depth, mat="sig_dark"):
    """Schute über der Leuchte: oben lang, unten offen."""
    bm = bmesh.new()
    n = 15
    rows = []
    for k in range(n):
        w = math.radians(-28) + math.radians(236) * k / (n - 1)
        long = depth * (0.45 + 0.55 * max(0.0, math.sin(w)) ** 0.6)
        c, s = math.cos(w), math.sin(w)
        rows.append([bm.verts.new((c * r, y + s * r, 0.0)), bm.verts.new((c * r, y + s * r, long)),
                     bm.verts.new((c * (r - 0.012), y + s * (r - 0.012), long)), bm.verts.new((c * (r - 0.012), y + s * (r - 0.012), 0.0))])
    for a, b in zip(rows, rows[1:]):
        for i in range(4):
            bm.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    bm.faces.new(rows[0])
    bm.faces.new(list(reversed(rows[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat, Matrix.Translation((0, 0, 0.115)))


PITCH = 0.37


def signal(name, board=True):
    q = part(name)
    if board:
        slab(q, [(-0.33, -0.7), (0.33, -0.7), (0.33, 0.7), (-0.33, 0.7)], -0.02, 0.0, "sig_white", 0.13, 0.005, back="sig_dark")
        flat(q, [(-0.295, -0.665), (0.295, -0.665), (0.295, 0.665), (-0.295, 0.665)], 0.0, STEP, "sig_black", 0.105, 5)
    for k in (-1, 0, 1):
        y = k * PITCH
        q.box((0, y, 0.05), (0.38, PITCH - 0.012, 0.15), "sig_dark", 0.045, seg=3)
        q.cyl((0, y, 0.122), 0.158, 0.024, "sig_black", "z", seg=28, r=0.006)
        visor(q, y, 0.168, 0.2)
        q.box((0.196, y - 0.08, 0.05), (0.018, 0.05, 0.05), "sig_black", 0.004, seg=1)   # Scharnier
    done(q)


signal("head")

p = part("head_low")                                                               # Wiederholer auf Augenhöhe
for k in (-1, 0, 1):
    y = k * 0.25
    p.box((0, y, 0.05), (0.26, 0.24, 0.13), "sig_dark", 0.035, seg=3)
    p.cyl((0, y, 0.113), 0.104, 0.02, "sig_black", "z", seg=22, r=0.005)
for k in (-1, 0, 1):
    bmv = part("tmp%d" % k)
    visor(bmv, k * 0.25, 0.112, 0.13)
    p.merge(bmv.bm, "sig_dark", Matrix.Translation((0, 0, -0.008)))
    lib.PARTS.pop("tmp%d" % k, None)
for y in (-0.3, 0.3):
    p.box((0, y, -0.03), (0.06, 0.04, 0.08), "sig_zinc", 0.008)
done(p)

p = part("walk_head")                                                              # Fußgängerampel
for k in (-0.5, 0.5):
    y = k * 0.31
    p.box((0, y, 0.05), (0.31, 0.3, 0.14), "sig_dark", 0.035, seg=3)
    flat(p, [(-0.125, y - 0.12), (0.125, y - 0.12), (0.125, y + 0.12), (-0.125, y + 0.12)], 0.12, 0.12 + STEP, "sig_black", 0.035)
    p.box((0, y + 0.142, 0.16), (0.3, 0.014, 0.1), "sig_dark", 0.005, seg=1)
    for s in (-1, 1):
        p.box((s * 0.148, y + 0.07, 0.145), (0.012, 0.15, 0.07), "sig_dark", 0.004, seg=1)
for y in (-0.2, 0.2):
    p.box((0, y, -0.03), (0.06, 0.04, 0.08), "sig_zinc", 0.008)
done(p)

p = part("button")                                                                 # Drücker: groß, gelb, freundlich
p.box((0, 0, 0.055), (0.15, 0.26, 0.09), "sig_yellow", 0.03, seg=3)
p.box((0, 0, 0.0), (0.12, 0.2, 0.05), "sig_dark", 0.015)
p.cyl((0, -0.045, 0.108), 0.042, 0.03, "sig_dark", "z", seg=20, r=0.01)
p.cyl((0, -0.045, 0.122), 0.03, 0.022, "sig_white", "z", seg=20, r=0.008)
flat(p, [(-0.045, 0.035), (0.045, 0.035), (0.045, 0.1), (-0.045, 0.1)], 0.1, 0.1 + STEP, "sig_black", 0.012)
stroke(p, [(-0.024, 0.067), (0.012, 0.067)], 0.012, 0.104, 0.108, "sig_white")
head(p, (0.032, 0.067), 0.0, 0.026, 0.104, 0.108, "sig_white")
done(p)

p = part("cabinet")                                                                # Schaltkasten
p.box((0, 0.09, 0), (1.02, 0.18, 0.5), "concrete", 0.02)
p.box((0, 0.79, 0), (0.94, 1.24, 0.42), "sig_box", 0.035, seg=3)
p.box((0, 1.44, 0.0), (1.02, 0.07, 0.5), "sig_box", 0.03, seg=3)
for s in (-1, 1):
    slab(p, [(s * 0.235 - 0.22, 0.24), (s * 0.235 + 0.22, 0.24), (s * 0.235 + 0.22, 1.34), (s * 0.235 - 0.22, 1.34)], 0.205, 0.222, "sig_box", 0.03, 0.006)
    for k in range(5):
        p.box((s * 0.235, 0.36 + k * 0.045, 0.226), (0.28, 0.018, 0.016), "sig_dark", 0.005, rot=(0.44, 0, 0), seg=1)
    for y in (0.42, 1.16):
        p.cyl((s * 0.462, y, 0.215), 0.013, 0.09, "sig_zinc", seg=8, r=0.004)
p.box((0.06, 0.82, 0.24), (0.03, 0.15, 0.035), "sig_dark", 0.01)
flat(p, [(-0.32, 1.02), (-0.14, 1.02), (-0.23, 1.18)], 0.222, 0.222 + STEP, "sig_yellow", 0.02)
stroke(p, [(-0.222, 1.135), (-0.245, 1.09), (-0.217, 1.09), (-0.237, 1.05)], 0.013, 0.226, 0.23, "sig_black", False)
slab(p, [(0.1, 0.98), (0.36, 0.98), (0.36, 1.13), (0.1, 1.13)], 0.222, 0.228, "sig_white", 0.02, 0.002)
text(p, "HAVE YOU TRIED", 0.03, 0.228, 0.231, "sig_black", (0.23, 1.085), 0.001)
text(p, "OFF AND ON?", 0.03, 0.228, 0.231, "sig_black", (0.23, 1.035), 0.001)
done(p)

# --- Leuchtflächen (Farbe je Instanz) ------------------------------------------------------------------


def dome(name, r, h=0.02):
    q = part(name)
    bm = bmesh.new()
    n = 24
    rows = [[bm.verts.new((rr * math.cos(k * TAU / n), rr * math.sin(k * TAU / n), z)) for k in range(n)]
            for rr, z in ((r, 0.0), (r * 0.8, h * 0.6), (r * 0.45, h * 0.92))]
    top = bm.verts.new((0, 0, h))
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    for k in range(n):
        bm.faces.new((rows[-1][k], rows[-1][(k + 1) % n], top))
    q.merge(bm, "sig_lens")
    done(q, 80.0)


dome("lens_round", 0.142)
dome("lens_small", 0.092, 0.014)

p = part("lens_left")                                                              # Pfeil nach links
stroke(p, [(0.09, 0.0), (-0.04, 0.0)], 0.05, 0.0, 0.01, "sig_lens", False)
flat(p, [(-0.118, 0.0), (-0.02, 0.1), (0.018, 0.066), (-0.05, 0.0), (0.018, -0.066), (-0.02, -0.1)], 0.0, 0.01, "sig_lens", 0.012, 3)
done(p)


def blob_figure(q, y0, k, walking, z0, z1, mat):
    """Der Blob als Zeichen: runder Körper, zwei Beine, zwei Arme."""
    body = [(0.0 + 0.36 * math.cos(w) * (1.0 - 0.12 * math.sin(w)), 0.62 + 0.4 * math.sin(w)) for w in [TAU * i / 28 for i in range(28)]]
    tr = lambda pts: [(x * k, y0 + y * k) for x, y in pts]  # noqa: E731
    flat(q, tr(body), z0, z1, mat)
    if walking:
        legs = [[(-0.1, 0.3), (-0.26, 0.12), (-0.4, 0.1)], [(0.1, 0.3), (0.24, 0.14), (0.3, 0.0), (0.42, 0.02)]]
        arms = [[(-0.3, 0.7), (-0.47, 0.56), (-0.5, 0.42)], [(0.3, 0.72), (0.5, 0.74), (0.6, 0.86)]]
    else:
        legs = [[(-0.14, 0.3), (-0.14, 0.02)], [(0.14, 0.3), (0.14, 0.02)]]
        arms = [[(-0.32, 0.66), (-0.45, 0.5), (-0.42, 0.34)], [(0.32, 0.66), (0.45, 0.5), (0.42, 0.34)]]
    for li in legs:
        stroke(q, tr(li), 0.15 * k, z0, z1, mat)
    for li in arms:
        stroke(q, tr(li), 0.11 * k, z0, z1, mat)


for name, walking in (("lens_walk", True), ("lens_stop", False)):
    p = part(name)
    blob_figure(p, -0.108, 0.205, walking, 0.0, 0.008, "sig_lens")
    done(p)


# --- Schilder: Grundformen ------------------------------------------------------------------------------

T = 0.018             # Blechdicke
F0, F1, F2, F3 = T, T + STEP, T + 2 * STEP, T + 3 * STEP


def tri(r, up=True):
    s = 1 if up else -1
    return [(r * math.cos(math.radians(a)), s * r * math.sin(math.radians(a))) for a in ((210, 330, 90) if up else (150, 270, 30)[::1])] if up else \
        [(-r * math.cos(math.radians(30)), r * 0.5), (r * math.cos(math.radians(30)), r * 0.5), (0.0, -r)]


def warning(name):
    """Gefahrzeichen: rotes Dreieck, weiße Fläche; Mitte liegt etwas über dem Schwerpunkt."""
    q = part(name)
    slab(q, tri(0.56), 0, T, "sig_red", 0.075)
    flat(q, tri(0.415), F0, F1, "sig_white", 0.04)
    bracket(q, 0.14)
    return q


def disc(name, face="sig_white", rim="sig_red", r=0.4, inner=0.31):
    q = part(name)
    slab(q, circle(r), 0, T, rim, 0, 0.004)
    flat(q, circle(inner), F0, F1, face)
    bracket(q, 0.2)
    return q


def square(name, face="sig_blue", h=0.38, w=None):
    w = w or h
    q = part(name)
    slab(q, [(-w, -h), (w, -h), (w, h), (-w, h)], 0, T, "sig_white", 0.07)
    flat(q, [(-w + 0.022, -h + 0.022), (w - 0.022, -h + 0.022), (w - 0.022, h - 0.022), (-w + 0.022, h - 0.022)], F0, F1, face, 0.052)
    bracket(q, 0.2)
    return q


# --- Vorfahrt --------------------------------------------------------------------------------------------

p = part("sign_priority")
D = 0.47
slab(p, [(0, -D), (D, 0), (0, D), (-D, 0)], 0, T, "sig_white", 0.09)
flat(p, [(0, -D + 0.02), (D - 0.02, 0), (0, D - 0.02), (-D + 0.02, 0)], F0, F1, "sig_black", 0.085)
flat(p, [(0, -D + 0.035), (D - 0.035, 0), (0, D - 0.035), (-D + 0.035, 0)], F1, F2, "sig_white", 0.08)
flat(p, [(0, -D + 0.14), (D - 0.14, 0), (0, D - 0.14), (-D + 0.14, 0)], F2, F3, "sig_yellow", 0.045)
bracket(p)
done(p)

p = part("sign_yield")
slab(p, tri(0.58, False), 0, T, "sig_red", 0.08)
flat(p, tri(0.42, False), F0, F1, "sig_white", 0.045)
bracket(p, 0.16)
done(p)

p = part("sign_stop")
OCT = [(math.cos(math.radians(22.5 + 45 * k)), math.sin(math.radians(22.5 + 45 * k))) for k in range(8)]
slab(p, [(x * 0.47, y * 0.47) for x, y in OCT], 0, T, "sig_white", 0.02)
flat(p, [(x * 0.44, y * 0.44) for x, y in OCT], F0, F1, "sig_red", 0.018)
text(p, "STOP", 0.32, F1, F2, "sig_white", (0, 0), 0.012, 0.98)
bracket(p)
done(p)

p = warning("sign_right_first")
for s in (-1, 1):
    stroke(p, [(-0.13 * s, -0.17), (0.13 * s, 0.09)], 0.075, F1, F2 if s > 0 else F2 + 0.001, "sig_black", False)
done(p)

p = warning("sign_signal_ahead")
for y, mat in ((0.1, "sig_red"), (-0.035, "sig_yellow"), (-0.17, "sig_green")):
    flat(p, circle(0.058, 20, (0, y)), F1, F2, mat)
done(p)

p = disc("sign_roundabout", "sig_blue", "sig_white", 0.4, 0.375)
for k in range(3):
    a0 = math.radians(90 + 120 * k)
    pts = [(0.2 * math.cos(a0 + math.radians(80) * i / 8), 0.2 * math.sin(a0 + math.radians(80) * i / 8)) for i in range(9)]
    stroke(p, pts, 0.07, F1, F2, "sig_white", False)
    w = a0 + math.radians(80)
    head(p, (0.2 * math.cos(w) - 0.115 * math.sin(w), 0.2 * math.sin(w) + 0.115 * math.cos(w)), w + math.radians(98), 0.125, F1, F2, "sig_white")
done(p)

p = disc("sign_keep_right", "sig_blue", "sig_white", 0.33, 0.31)
stroke(p, [(-0.13, 0.13), (0.07, -0.07)], 0.075, F1, F2, "sig_white", False)
head(p, (0.16, -0.16), math.radians(-45), 0.15, F1, F2, "sig_white")
done(p)

p = square("sign_crosswalk")
flat(p, tri(0.36), F1, F2, "sig_white", 0.03, at=(0, -0.05))
for x in (-0.19, -0.065, 0.06, 0.185):
    flat(p, [(x - 0.035, -0.2), (x + 0.035, -0.2), (x + 0.028, -0.155), (x - 0.028, -0.155)], F2, F3, "sig_black")
blob_figure(p, -0.15, 0.3, True, F2, F3, "sig_black")
done(p)

# --- Tempo -----------------------------------------------------------------------------------------------

for v in (30, 40, 50, 70):
    p = disc("sign_limit_%d" % v)
    text(p, str(v), 0.4, F1, F2, "sig_black", (0, 0), 0.012, 0.92)
    done(p)

p = square("sign_zone_30", "sig_white", 0.5, 0.4)
flat(p, circle(0.31, 44, (0, 0.13)), F1, F2, "sig_red")
flat(p, circle(0.235, 44, (0, 0.13)), F2, F3, "sig_white")
text(p, "30", 0.3, F3, F3 + STEP, "sig_black", (0, 0.13), 0.01, 0.92)
text(p, "ZONE", 0.2, F1, F2, "sig_black", (0, -0.33), 0.008)
done(p)

p = square("sign_zone_30_end", "sig_white", 0.5, 0.4)
flat(p, circle(0.31, 44, (0, 0.13)), F1, F2, "sig_grey")
flat(p, circle(0.235, 44, (0, 0.13)), F2, F3, "sig_white")
text(p, "30", 0.3, F3, F3 + STEP, "sig_grey", (0, 0.13), 0.01, 0.92)
text(p, "ZONE", 0.2, F1, F2, "sig_grey", (0, -0.33), 0.008)
for o in (-0.07, 0.0, 0.07):
    stroke(p, [(-0.3 + o, -0.36), (0.3 + o, 0.38)], 0.028, F3 + STEP, F3 + 2 * STEP, "sig_black", False)
done(p)

# --- Gefahr -------------------------------------------------------------------------------------------------

for s, side in ((-1, "left"), (1, "right")):
    p = warning("sign_curve_" + side)
    stroke(p, [(-0.07 * s, -0.18), (-0.07 * s, -0.08), (-0.055 * s, -0.02), (-0.01 * s, 0.03), (0.045 * s, 0.045)], 0.062, F1, F2, "sig_black", False)
    head(p, (0.135 * s, 0.052), math.radians(6) if s > 0 else math.radians(174), 0.11, F1, F2, "sig_black")
    done(p)
    p = warning("sign_curves_" + side)
    stroke(p, [(-0.03 * s, -0.19), (-0.03 * s, -0.13), (0.02 * s, -0.08), (0.055 * s, -0.04), (0.055 * s, 0.0), (0.02 * s, 0.045), (-0.012 * s, 0.075)], 0.056, F1, F2, "sig_black", False)
    head(p, (-0.055 * s, 0.155), math.radians(112) if s > 0 else math.radians(68), 0.105, F1, F2, "sig_black")
    done(p)

for up in (True, False):
    p = warning("sign_grade_" + ("up" if up else "down"))
    s = 1 if up else -1
    flat(p, [(-0.2, -0.185), (0.2, -0.185), (0.2, 0.0)] if up else [(-0.2, -0.185), (0.2, -0.185), (-0.2, 0.0)], F1, F2, "sig_black", 0.01, 2)
    # kleiner Van auf der Schräge
    w = math.atan2(0.185, 0.4) * s
    c, sn = math.cos(w), math.sin(w)
    van = [(-0.085, 0.03), (0.095, 0.03), (0.095, 0.07), (0.06, 0.082), (0.035, 0.125), (-0.085, 0.125)]
    base = (0.0, -0.088)
    flat(p, [(base[0] + x * c - y * sn, base[1] + x * sn + y * c) for x, y in van], F1, F2, "sig_black", 0.012, 3)
    for x in (-0.045, 0.055):
        flat(p, circle(0.02, 12, (base[0] + x * c - 0.022 * sn, base[1] + x * sn + 0.022 * c)), F1, F2 + 0.001, "sig_black")
    done(p)

p = warning("sign_gravel")
stroke(p, [(-0.2, -0.17), (0.2, -0.17)], 0.028, F1, F2, "sig_black", False)
flat(p, circle(0.075, 24, (-0.075, -0.075)), F1, F2, "sig_black")
flat(p, circle(0.032, 16, (-0.075, -0.075)), F2, F3, "sig_white")
for x, y, r in ((0.03, -0.125, 0.017), (0.065, -0.09, 0.02), (0.1, -0.04, 0.018), (0.12, -0.12, 0.022), (0.06, -0.01, 0.015), (0.155, -0.085, 0.015)):
    flat(p, circle(r, 7, (x, y), 0.3, TAU + 0.3), F1, F2, "sig_black")
done(p)

p = warning("sign_deer")                                                             # Hirsch mit Antennen statt Geweih
flat(p, [(-0.17, -0.02), (-0.11, 0.025), (0.03, 0.02), (0.075, 0.075), (0.125, 0.09), (0.165, 0.07), (0.16, 0.05), (0.115, 0.045),
         (0.095, -0.02), (0.06, -0.07), (-0.08, -0.075), (-0.14, -0.06)], F1, F2, "sig_black", 0.012, 2)
for li in ([(0.055, -0.06), (0.11, -0.105), (0.17, -0.1)], [(0.035, -0.06), (0.07, -0.13), (0.125, -0.16)],
           [(-0.105, -0.06), (-0.15, -0.115), (-0.14, -0.175)], [(-0.12, -0.05), (-0.185, -0.09), (-0.205, -0.15)]):
    stroke(p, li, 0.026, F1, F2, "sig_black", False)
stroke(p, [(-0.165, -0.015), (-0.2, 0.02)], 0.02, F1, F2, "sig_black")
for li in ([(0.09, 0.085), (0.06, 0.15)], [(0.105, 0.09), (0.11, 0.155)]):
    stroke(p, li, 0.014, F1, F2, "sig_black")
for c in ((0.06, 0.155), (0.11, 0.16)):
    flat(p, circle(0.014, 10, c), F2, F3, "sig_red")
done(p)

p = warning("sign_bridge")
stroke(p, [(-0.2, -0.02), (0.2, -0.02)], 0.034, F1, F2, "sig_black", False)
arc = [(0.16 * math.cos(math.pi * k / 12), -0.17 + 0.115 * math.sin(math.pi * k / 12)) for k in range(13)]
stroke(p, arc, 0.03, F1, F2, "sig_black", False)
for x in (-0.09, 0.0, 0.09):
    stroke(p, [(x, -0.03), (x, -0.17 + 0.115 * math.sqrt(1 - (x / 0.16) ** 2))], 0.02, F1, F2, "sig_black", False)
for x in (-0.17, -0.085, 0.0, 0.085, 0.17):
    stroke(p, [(x, -0.01), (x, 0.03)], 0.014, F1, F2, "sig_black", False)
stroke(p, [(-0.18, 0.034), (0.18, 0.034)], 0.014, F1, F2 + 0.001, "sig_black", False)
done(p)

p = square("sign_tunnel")
flat(p, [(-0.24, -0.26), (0.24, -0.26)] + circle(0.24, 14, (0, -0.01), 0, math.pi), F1, F2, "sig_white")
flat(p, [(-0.165, -0.26), (0.165, -0.26)] + circle(0.165, 14, (0, -0.01), 0, math.pi), F2, F3, "sig_black")
flat(p, [(-0.1, -0.26), (0.1, -0.26), (0.025, -0.04), (-0.025, -0.04)], F3, F3 + STEP, "sig_white")
for y0, y1, w in ((-0.24, -0.19, 0.012), (-0.16, -0.12, 0.009), (-0.09, -0.065, 0.006)):
    flat(p, [(-w, y0), (w, y0), (w, y1), (-w, y1)], F3 + STEP, F3 + 2 * STEP, "sig_black")
done(p)

p = square("sign_dead_end")
flat(p, [(-0.055, -0.26), (0.055, -0.26), (0.055, 0.1), (-0.055, 0.1)], F1, F2, "sig_white")
flat(p, [(-0.2, 0.1), (0.2, 0.1), (0.2, 0.22), (-0.2, 0.22)], F1, F2, "sig_red", 0.015)
done(p)

p = part("sign_sub")                                                                  # Zusatzschild für „9 %“
slab(p, [(-0.3, -0.13), (0.3, -0.13), (0.3, 0.13), (-0.3, 0.13)], 0, T, "sig_black", 0.045)
flat(p, [(-0.28, -0.11), (0.28, -0.11), (0.28, 0.11), (-0.28, 0.11)], F0, F1, "sig_white", 0.03)
bracket(p, 0.04)
done(p)


# --- Tafeln -----------------------------------------------------------------------------------------------------

def board(name, w, h, face, rim, extra=None):
    q = part(name)
    slab(q, [(-w, -h), (w, -h), (w, h), (-w, h)], 0, 0.03, rim, 0.09, 0.006)
    flat(q, [(-w + 0.035, -h + 0.035), (w - 0.035, -h + 0.035), (w - 0.035, h - 0.035), (-w + 0.035, h - 0.035)], 0.03, 0.03 + STEP, face, 0.06)
    for y in (-h * 0.55, h * 0.55):
        q.box((0, y, -0.02), (w * 1.7, 0.05, 0.04), "sig_zinc", 0.008, seg=1)
        for s in (-1, 1):
            q.box((s * w * 0.62, y, -0.055), (0.1, 0.05, 0.08), "sig_zinc", 0.012)
    if extra:
        extra(q, 0.03 + STEP)
    done(q)


def crossed(q, z):
    stroke(q, [(-0.98, -0.36), (0.98, 0.36)], 0.075, z + STEP * 2, z + STEP * 3, "sig_red", False)


board("board_town", 1.08, 0.46, "sig_yellow", "sig_black")
board("board_town_end", 1.08, 0.46, "sig_yellow", "sig_black", crossed)
board("board_directions", 1.55, 0.92, "sig_blue", "sig_white")
board("board_joke", 1.05, 0.5, "sig_brown", "sig_cream")

p = part("arrow")                                                                      # Pfeil nach oben, wird gedreht
stroke(p, [(0, -0.16), (0, 0.06)], 0.062, 0, STEP, "sig_white", False)
head(p, (0, 0.18), math.radians(90), 0.17, 0, STEP, "sig_white")
done(p)

p = part("board_line")
flat(p, [(-0.5, -0.007), (0.5, -0.007), (0.5, 0.007), (-0.5, 0.007)], 0, STEP * 0.5, "sig_white")
done(p)

# --- Kreisverkehr --------------------------------------------------------------------------------------------------

R = 6.6
p = part("ring_island")
turned(p, [(-0.25, R), (0.1, R), (0.135, R - 0.02), (0.15, R - 0.06), (0.15, R - 0.24), (0.13, R - 0.26)], "concrete", 72)
turned(p, [(0.125, R - 0.25), (0.14, R - 1.0), (0.145, R - 1.35)], "sig_paving", 60)
prof = [(0.145, R - 1.35), (0.24, R - 1.45), (0.5, R - 2.4), (0.72, R - 3.6), (0.84, R - 4.8), (0.9, 0.9), (0.9, 0.0)]
turned(p, prof, "grass", 48)
for k in range(24):
    # Kopfsteine als Absatz zwischen Pflaster und Wiese
    w = TAU * k / 24
    p.box((math.cos(w) * (R - 1.38), 0.17, math.sin(w) * (R - 1.38)), (0.3, 0.17, 1.3), "sig_stone", 0.05, rot=(0, -w, 0), seg=2)
done(p, 40.0)


def puff(q, c, r, mat, squash=0.86):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r)
    q.merge(bm, mat, Matrix.Translation(Vector(c)) @ Matrix.Diagonal((1.0, squash, 1.0, 1.0)))


# „The Cloud“: eine Wolke auf Stelzen, an der ein Netzwerkkabel hängt
p = part("ring_cloud")
turned(p, [(0.75, 1.25), (1.02, 1.22), (1.08, 1.16), (1.08, 0.0)], "sig_stone", 32)
for k in range(3):
    w = TAU * k / 3 + 0.4
    p.tube([(math.cos(w) * 0.75, 1.05, math.sin(w) * 0.75), (math.cos(w) * 0.42, 2.3, math.sin(w) * 0.42), (math.cos(w) * 0.5, 3.9, math.sin(w) * 0.5)], 0.055, "sig_zinc", 10)
for c, r in (((0, 4.35, 0), 1.0), ((0.95, 4.2, 0.1), 0.78), ((-0.98, 4.22, -0.05), 0.82), ((0.4, 4.85, -0.12), 0.8), ((-0.45, 4.75, 0.2), 0.72),
             ((1.55, 4.02, -0.05), 0.5), ((-1.6, 4.02, 0.12), 0.52), ((0.25, 4.15, 0.6), 0.66), ((-0.35, 4.1, -0.62), 0.68)):
    puff(p, c, r, "sig_white")
cable = [(0.6, 3.7, 0.55)]
for k in range(1, 25):
    u = k / 24
    cable.append((0.6 + 0.35 * u + 0.16 * math.sin(u * 9), 3.7 - 2.25 * u, 0.55 + 0.45 * u + 0.12 * math.cos(u * 8)))
p.tube(cable, 0.035, "sig_blue", 8)
end = cable[-1]
p.box((end[0], end[1] - 0.12, end[2]), (0.17, 0.26, 0.13), "sig_yellow", 0.025, rot=(0, 0.44, 0.14))
for i in range(5):
    p.box((end[0] - 0.055 + i * 0.027, end[1] - 0.255, end[2]), (0.012, 0.03, 0.09), "gpu_gold", 0.002, seg=1)
slab(p, [(-0.42, 0.8), (0.42, 0.8), (0.42, 1.01), (-0.42, 1.01)], 1.225, 1.26, "sig_yellow", 0.03, 0.006)
text(p, "THE CLOUD", 0.12, 1.26, 1.264, "sig_black", (0, 0.905), 0.003)
done(p, 50.0)


def splitter_half(d):
    """Wie RoadMarks.splitter_half, abzüglich des Rands bis zur Linie."""
    u = max(0.0, min(1.0, (d - 13.5) / 9.5))
    return 1.3 * (1.0 - u * u * (3 - 2 * u)) - 0.3


# Verkehrsinsel einer Zufahrt: Ursprung in der Mitte des Kreisverkehrs, der Arm zeigt nach +Z
p = part("ring_splitter")
rim = []
steps = 14
d0, d1 = 14.7, 20.0
for k in range(steps + 1):
    d = d0 + (d1 - d0) * k / steps
    rim.append((max(0.05, splitter_half(d)), d))
poly = [(x, d) for x, d in rim] + [(-x, d) for x, d in reversed(rim)]
poly = lib.rounded(poly, [0.35 if i in (0, len(poly) - 1) else 0.0 for i in range(len(poly))], 5)
clean = []
for q in poly:
    if not clean or (Vector(q) - Vector(clean[-1])).length > 0.02:
        clean.append(q)
bm = lib.prism(clean, lib.X, lib.Z, lib.Y, -0.2, 0.14)
edge = [e for e in bm.edges if all(abs(v.co.y - 0.14) < 1e-5 for v in e.verts)]
bmesh.ops.bevel(bm, geom=edge, offset=0.035, segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
p.merge(bm, "concrete")
inner = lib.inset(clean, 0.16) if hasattr(lib, "inset") else clean
p.merge(lib.prism([(x * 0.78, 17.2 + (d - 17.2) * 0.93) for x, d in clean], lib.X, lib.Z, lib.Y, 0.1, 0.146), "sig_paving")
done(p)

p = part("bollard")                                                                    # leuchtend gelb, trägt „rechts vorbei“
turned(p, [(0.0, 0.13), (0.05, 0.13), (0.08, 0.1), (0.62, 0.095), (0.68, 0.07), (0.69, 0.0)], "sig_yellow", 18)
turned(p, [(0.3, 0.1), (0.31, 0.104), (0.42, 0.103), (0.43, 0.099)], "sig_white", 18)
done(p)

info = stage.finish()
print({k: v for k, v in info["tris"].items()})
print(info["total"], info["size"])

if "--preview" in sys.argv:
    folder = sys.argv[sys.argv.index("--preview") + 1]
    lib.tint_material()
    # Für die Bilder nebeneinander rücken
    groups = {
        "vorfahrt": ["sign_priority", "sign_yield", "sign_stop", "sign_right_first", "sign_signal_ahead", "sign_roundabout", "sign_keep_right", "sign_crosswalk"],
        "tempo": ["sign_limit_30", "sign_limit_40", "sign_limit_50", "sign_limit_70", "sign_zone_30", "sign_zone_30_end", "sign_dead_end", "sign_tunnel"],
        "gefahr": ["sign_curve_left", "sign_curves_right", "sign_grade_up", "sign_grade_down", "sign_gravel", "sign_deer", "sign_bridge", "sign_sub"],
        "ampel": ["head", "head_low", "walk_head", "button", "lens_round", "lens_left", "lens_walk", "lens_stop"],
        "tafeln": ["board_town", "board_town_end", "board_directions", "board_joke"],
    }
    for g, list_ in groups.items():
        for i, n in enumerate(list_):
            wide = 2.4 if g == "tafeln" else 1.05
            cols = 2 if g == "tafeln" else 4
            lib.PARTS[n].object.location = (i % cols * wide, 0, -(i // cols) * wide * (0.62 if g == "tafeln" else 1.1))
    lib.closeups(stage, folder, groups, (-0.25, 0.1, 1.0))
    lib.closeups(stage, folder, {"mast": ["mast", "arm_long"], "kasten": ["cabinet"], "kreisel": ["ring_island", "ring_cloud", "ring_splitter"]}, (-0.5, 0.25, 0.8))
