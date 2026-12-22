"""Straßenmöbel, Schilder und Protestmaterial (swf_lib.py), schreibt assets/models/street.glb.

world/kit.gd lädt die Teile, StreetPlan legt fest, wo die Möbel stehen, RoadBuilder setzt die
Schilder zusammen und Neighbors die Zettel und Transparente.

- Ursprung unten in der Mitte, Vorderseite +Z (zur Straße). Schildteile: Mitte des Schilds.
- Alles liegt auf einem Material (ein Draw Call je Teil): „tint“ nimmt die Farbe der Instanz,
  feste Farben stehen als Nummer im UV (lib.PACKED, gelesen von world/instanced.gdshader).
- Schilder sind dreiteilig: Mittelstück 1 m breit (wird gestreckt) und feste Enden. So passt
  jeder Text, ohne dass sich Rundungen und Rand verziehen.

blender -b --factory-startup -P tools/blender/build_street.py [-- --preview <ordner>]
"""

import math
import os
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib  # noqa: E402

TAU = math.tau


def finish(p, at, shade=None, angle=32.0):
    """Teil bauen. Möbel mit „extra“ nehmen vorher Anbauten auf (build_variants.py: Zettel, Aufkleber, Müll)."""
    ob = p.build(angle)
    ob.location = (at[0], -at[1], 0)
    lib.shade_vertices(ob, shade)
    return ob


def turned(p, profile, mat, seg=16, c=(0, 0, 0)):
    """Drehkörper um die Hochachse: profile [(Höhe, Radius)] von unten nach oben."""
    bm = bmesh.new()
    rings = []
    for y, r in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((0, y, 0))])
        else:
            rings.append([bm.verts.new((r * math.cos(k * TAU / seg), y, r * math.sin(k * TAU / seg))) for k in range(seg)])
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


def plate(p, poly, z0, z1, mat, r=0.0, seg=3, bevel=0.0):
    """Flaches Schild: Umriss in der x-y-Ebene mit gerundeten Ecken, Dicke von z0 bis z1."""
    bm = lib.prism(lib.rounded(poly, r, seg) if r > 0 else poly, lib.X, lib.Y, lib.Z, z0, z1)
    if bevel > 0:
        rim = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
        bmesh.ops.bevel(bm, geom=rim, offset=bevel, segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
    p.merge(bm, mat)


def rect(w, h, cx=0.0, cy=0.0):
    return [(cx - w / 2, cy - h / 2), (cx + w / 2, cy - h / 2), (cx + w / 2, cy + h / 2), (cx - w / 2, cy + h / 2)]


# --- Straßenmöbel -------------------------------------------------------------------------

def lamp(at, name="lamp", extra=None):
    """Laterne: Sockel, schlanker Mast, Schwanenhals zur Straße, Glocke mit leuchtendem Glas."""
    p = lib.Part(name)
    turned(p, [(0.0, 0.17), (0.05, 0.17), (0.09, 0.14), (0.55, 0.105), (0.6, 0.115), (0.65, 0.105), (0.68, 0.075)], "pole", 14)
    p.box((0, 0.36, 0.115), (0.09, 0.2, 0.03), "dark", r=0.01, seg=1)
    turned(p, [(0.66, 0.068), (3.72, 0.047)], "pole", 12)
    hook = [Vector((0, 3.7, 0))] + [Vector((0, 3.95 + 0.52 * math.sin(a), 0.52 - 0.52 * math.cos(a))) for a in
                                    (0.0, 0.45, 0.9, 1.35, 1.8, 2.25, 2.7)]
    p.tube(hook, 0.042, "pole", seg=8)
    turned(p, [(3.66, 0.06), (3.7, 0.075), (3.75, 0.075), (3.79, 0.06)], "dark", 12)
    end = hook[-1]
    head = (0, end.y, end.z + 0.02)
    turned(p, [(-0.2, 0.0), (-0.19, 0.15), (-0.12, 0.215)], "light", 16, head)
    turned(p, [(-0.12, 0.2), (-0.15, 0.27), (-0.12, 0.285), (-0.03, 0.2), (0.05, 0.1), (0.1, 0.065), (0.15, 0.05), (0.16, 0.0)], "white", 16, head)
    if extra:
        extra(p)
    return finish(p, at)


def mailbox(at, name="mailbox", extra=None):
    """Briefkasten auf Pfosten: Tonnendach, Klappe mit Griff, rote Fahne."""
    p = lib.Part(name)
    p.box((0, 0.4, 0), (0.1, 0.92, 0.1), "wood", r=0.018, seg=1)
    p.box((0, 0.84, 0), (0.12, 0.05, 0.42), "wood", r=0.012, seg=1)
    r = 0.14
    arch = [(-r, 0.0), (r, 0.0)] + [(r * math.cos(a), 0.15 + r * math.sin(a)) for a in [k * math.pi / 8 for k in range(9)]]
    bm = lib.prism([(x, y + 0.865) for x, y in arch], lib.X, lib.Y, lib.Z, -0.25, 0.235)
    p.merge(bm, "tint")
    door = [(x * 1.08, (y - 0.14) * 1.06 + 0.14 + 0.865) for x, y in arch]
    bm = lib.prism(door, lib.X, lib.Y, lib.Z, 0.235, 0.265)
    p.merge(bm, "tint")
    p.box((0, 1.08, 0.28), (0.07, 0.03, 0.035), "white", r=0.01, seg=1)
    p.box((0.155, 1.05, 0.02), (0.02, 0.05, 0.05), "dark", r=0.006, seg=1)
    p.box((0.158, 1.15, 0.02), (0.014, 0.2, 0.025), "red", r=0.004, seg=1)
    p.box((0.158, 1.215, -0.04), (0.014, 0.075, 0.12), "red", r=0.004, seg=1)
    if extra:
        extra(p)
    return finish(p, at, lambda v: 0.86 + 0.14 * lib.smooth((v.y - 0.85) / 0.3))


def bin_wheelie(at, name="bin", extra=None):
    """Mülltonne: nach unten schmaler, Deckel mit Griffleiste, zwei Räder hinten."""
    p = lib.Part(name)
    bm = bmesh.new()
    rings = []
    for y, w, d, z in ((0.1, 0.42, 0.44, 0.02), (0.9, 0.55, 0.62, 0.0), (0.9, 0.6, 0.68, 0.0), (0.97, 0.6, 0.68, 0.0)):
        rings.append([bm.verts.new((x, y, q + z)) for x, q in lib.rounded(rect(w, d), 0.07, 2)])
    for a, b in zip(rings, rings[1:]):
        for k in range(len(a)):
            j = (k + 1) % len(a)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(rings[0])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "tint")
    # Deckel: gewölbt, vorn überstehend
    lid = [(-0.37, 0.965), (0.4, 0.965), (0.4, 1.0), (0.32, 1.035), (0.0, 1.07), (-0.3, 1.06), (-0.37, 1.02)]
    bm = lib.prism(lid, lib.Z, lib.Y, lib.X, -0.315, 0.315)
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.calc_length() < 0.5], offset=0.012, segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
    p.merge(bm, "tint")
    p.rod((-0.24, 1.0, -0.4), (0.24, 1.0, -0.4), 0.02, "dark", seg=8, r=0)
    for s in (-1, 1):
        p.box((s * 0.2, 0.99, -0.37), (0.035, 0.05, 0.09), "dark", r=0, seg=1)
        p.cyl((s * 0.29, 0.13, -0.22), 0.13, 0.07, "tire", axis="x", seg=14, r=0.015)
        p.cyl((s * 0.327, 0.13, -0.22), 0.06, 0.012, "steel", axis="x", seg=10, r=0)
        p.box((s * 0.13, 0.52, 0.262), (0.035, 0.5, 0.02), "tint", r=0, rot=(0.112, 0, 0), seg=1)
    p.box((0, 0.68, 0.3), (0.16, 0.12, 0.012), "white", r=0.004, rot=(0.112, 0, 0), seg=1)
    if extra:
        extra(p)
    return finish(p, at, lambda v: 0.78 if 0.955 < v.y and v.y < 0.972 else (0.84 + 0.16 * lib.smooth(v.y / 0.8) if v.y < 0.95 else 0.92))


def litter(at, name="litter", extra=None):
    """Papierkorb an der Bank: runder Korb mit Lamellen, offener Ring als Haube."""
    p = lib.Part(name)
    turned(p, [(0.0, 0.16), (0.05, 0.18), (0.08, 0.18), (0.1, 0.15)], "dark", 12)
    turned(p, [(0.1, 0.19), (0.72, 0.215), (0.74, 0.0)], "dark", 12)
    for k in range(12):
        a = k * TAU / 12
        c = Vector((math.cos(a), 0, math.sin(a)))
        p.box(c * 0.215 + Vector((0, 0.42, 0)), (0.02, 0.58, 0.07), "wood", r=0, rot=(0, -a, 0), seg=1)
    turned(p, [(0.71, 0.205), (0.71, 0.24), (0.77, 0.24), (0.78, 0.205), (0.74, 0.17)], "steel", 14)
    if extra:
        extra(p)
    return finish(p, at)


def hydrant(at):
    """Hydrant: Fuß mit Flansch, Tonnenkörper, zwei seitliche Abgänge, Haube mit Mutter."""
    p = lib.Part("hydrant")
    turned(p, [(0.0, 0.19), (0.05, 0.19), (0.06, 0.13), (0.1, 0.12), (0.46, 0.125), (0.48, 0.165), (0.53, 0.165), (0.55, 0.135),
               (0.62, 0.125), (0.69, 0.085), (0.72, 0.045), (0.72, 0.04), (0.78, 0.04), (0.785, 0.0)], "red", 16)
    for k in range(6):
        a = (k + 0.5) * TAU / 6
        p.cyl((math.cos(a) * 0.158, 0.065, math.sin(a) * 0.158), 0.018, 0.03, "steel", seg=6, r=0)
    for s in (-1, 1):
        p.cyl((s * 0.145, 0.37, 0), 0.06, 0.09, "red", axis="x", seg=12, r=0)
        p.cyl((s * 0.2, 0.37, 0), 0.075, 0.045, "white", axis="x", seg=12, r=0.01)
        p.cyl((s * 0.232, 0.37, 0), 0.025, 0.03, "white", axis="x", seg=6, r=0)
    p.cyl((0, 0.33, 0.14), 0.075, 0.08, "red", axis="z", seg=12, r=0)
    p.cyl((0, 0.33, 0.19), 0.092, 0.045, "white", axis="z", seg=12, r=0.01)
    p.cyl((0, 0.33, 0.222), 0.028, 0.03, "white", axis="z", seg=6, r=0)
    return finish(p, at)


def bench(at, name="bench", extra=None):
    """Parkbank: zwei gegossene Wangen, drei Sitz- und zwei Lehnenlatten."""
    p = lib.Part(name)
    side = [Vector(q) for q in ((0, 0.62, 0.2), (0, 0.635, -0.05), (0, 0.62, -0.17))]
    for s in (-1, 1):
        x = s * 0.68
        off = Vector((x, 0, 0))
        p.tube([off + Vector(q) for q in ((0, 0.02, 0.27), (0, 0.22, 0.215), (0, 0.42, 0.22), (0, 0.6, 0.23))], 0.026, "dark", seg=6)
        p.tube([off + Vector(q) for q in ((0, 0.02, -0.27), (0, 0.2, -0.2), (0, 0.42, -0.19), (0, 0.62, -0.235), (0, 0.88, -0.32))], 0.026, "dark", seg=6)
        p.tube([off + Vector(q) for q in ((0, 0.4, 0.22), (0, 0.385, 0.0), (0, 0.4, -0.19))], 0.022, "dark", seg=6)
        p.tube([off + q for q in side], 0.03, "wood", seg=6)
        for z in (0.27, -0.27):
            p.box((x, 0.012, z), (0.07, 0.024, 0.09), "dark", r=0, seg=1)
    for z in (0.17, 0.02, -0.13):
        p.box((0, 0.435, z), (1.56, 0.035, 0.125), "wood", r=0.012, seg=1)
    for y, z in ((0.62, -0.215), (0.79, -0.265)):
        p.box((0, y, z), (1.56, 0.13, 0.035), "wood", r=0.012, rot=(-0.3, 0, 0), seg=1)
    if extra:
        extra(p)
    return finish(p, at)


def fence(at):
    """Lattenzaun, 2 m: Pfosten links, zwei Querriegel, acht Latten mit runder Spitze."""
    p = lib.Part("fence")
    post(p, -1.0)
    for y in (0.24, 0.62):
        p.box((0.0, y, -0.03), (2.0, 0.075, 0.03), "tint", r=0, seg=1)
    for k in range(8):
        x = -1.0 + (k + 0.75) * 0.235
        w = 0.055
        slat = [(x - w, 0.07), (x + w, 0.07), (x + w, 0.75), (x + w * 0.55, 0.82), (x - w * 0.55, 0.82), (x - w, 0.75)]
        plate(p, slat, -0.012, 0.018, "tint")
    return finish(p, at, lambda v: 0.84 + 0.16 * lib.smooth(v.y / 0.5))


def post(p, x):
    p.box((x, 0.43, -0.02), (0.095, 0.9, 0.095), "tint", r=0, seg=1)
    p.box((x, 0.9, -0.02), (0.13, 0.04, 0.13), "tint", r=0.012, seg=1)
    turned(p, [(0.915, 0.05), (0.95, 0.045), (0.975, 0.0)], "tint", 8, (x, 0, -0.02))


def fence_post(at):
    p = lib.Part("fence_post")
    post(p, 0.0)
    return finish(p, at, lambda v: 0.84 + 0.16 * lib.smooth(v.y / 0.5))


def hedge(at):
    """Heckenstück, 1.3 m: weiches Kissen mit Buckeln; aneinandergereiht eine Hecke."""
    p = lib.Part("hedge")
    bm = bmesh.new()
    n, rings = 14, []
    for x, k in ((-0.8, 0.0), (-0.76, 0.66), (-0.62, 0.93), (-0.36, 1.0), (-0.12, 0.95), (0.12, 0.96), (0.36, 1.03), (0.62, 0.95), (0.76, 0.66), (0.8, 0.0)):
        if k == 0.0:
            rings.append([bm.verts.new((x, 0.42, 0))])
            continue
        ring = []
        for j in range(n):
            a = j * TAU / n
            c, s = math.cos(a), math.sin(a)
            q = (abs(c) ** 3.0 + abs(s) ** 3.0) ** (-1 / 3.0)      # Superellipse: fast ein Kasten, aber rund
            b = 1.0 + 0.055 * math.sin(x * 9.0 + a * 3.0) + 0.045 * math.cos(x * 6.0 - a * 4.0 + 1.0)
            ring.append(bm.verts.new((x, max(-0.05, 0.42 + 0.5 * q * s * (0.55 + 0.45 * k) * b), 0.43 * q * c * (0.45 + 0.55 * k) * b)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for j in range(n):
            i = (j + 1) % n
            if len(a) == 1:
                bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1:
                bm.faces.new((a[j], a[i], b[0]))
            else:
                bm.faces.new((a[j], a[i], b[i], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "tint")
    return finish(p, at, lambda v: 0.7 + 0.3 * lib.smooth(v.y / 0.85), 180.0)


def path_slab(at):
    p = lib.Part("path_slab")
    plate_flat(p, lib.rounded(rect(1.2, 0.8), 0.09, 2), 0.0, 0.032, 0.012, "concrete")
    return finish(p, at)


def plate_flat(p, poly, y0, y1, bevel, mat):
    bm = bmesh.new()
    low = [bm.verts.new((x, y0, z)) for x, z in poly]
    mid = [bm.verts.new((x, y1 - bevel, z)) for x, z in poly]
    top = [bm.verts.new((x, y1, z)) for x, z in lib.inset(poly, bevel)]
    for a, b in ((low, mid), (mid, top)):
        for k in range(len(a)):
            j = (k + 1) % len(a)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(top)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)


def manhole(at):
    """Schachtdeckel: flacher Ring mit Waffelmuster, ragt 1 cm aus der Fahrbahn."""
    p = lib.Part("manhole")
    turned(p, [(0.0, 0.4), (0.01, 0.39), (0.01, 0.335)], "dark", 20)
    turned(p, [(0.006, 0.335), (0.006, 0.0)], "steel", 20)
    for k in range(-2, 3):
        half = math.sqrt(0.3 ** 2 - (k * 0.115) ** 2)
        p.box((k * 0.115, 0.007, 0), (0.035, 0.01, half * 2), "dark", r=0, seg=1)
    return finish(p, at)


def planter(at):
    """Pflanzkübel fürs Gewerbegebiet: Beton mit Holzleiste, darin ein Busch und Blüten."""
    p = lib.Part("planter")
    bm = bmesh.new()
    rings = [[bm.verts.new((x, y, z)) for x, z in lib.rounded(rect(w, w), r, 2)]
             for y, w, r in ((0.0, 0.8, 0.08), (0.04, 0.86, 0.09), (0.5, 0.98, 0.1), (0.53, 0.94, 0.09), (0.53, 0.82, 0.07), (0.46, 0.8, 0.07))]
    for a, b in zip(rings, rings[1:]):
        for k in range(len(a)):
            j = (k + 1) % len(a)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "concrete")
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    for v in bm.verts:
        d = v.co.normalized()
        bump = 1.0 + 0.1 * math.sin(d.x * 5 + 1) * math.cos(d.z * 6) + 0.06 * math.sin(d.y * 7 + d.x * 4)
        v.co = Vector((d.x * 0.46 * bump, 0.6 + d.y * 0.36 * bump, d.z * 0.46 * bump))
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y < 0.44], context="VERTS")
    p.merge(bm, "leaf")
    for k in range(9):
        a = k * 2.39996
        y = 0.72 + 0.026 * k
        r = 0.43 * math.sqrt(max(0.05, 1.0 - ((y - 0.6) / 0.38) ** 2))
        c = Vector((math.cos(a) * r, y, math.sin(a) * r))
        q = lib.ball(0.055)
        p.merge(q, "tint", Matrix.Translation(c))
    return finish(p, at, None, 60.0)


# --- Landstraße ---------------------------------------------------------------------------

def guardrail(at, name="guardrail", extra=None):
    """Leitplanke, 4 m: gewelltes Stahlband vor zwei Pfosten, Reflektor in der Mitte."""
    p = lib.Part(name)
    prof = [(-0.02, 0.44), (0.015, 0.46), (0.055, 0.5), (0.055, 0.54), (0.01, 0.585), (0.01, 0.615), (0.055, 0.66), (0.055, 0.7), (0.015, 0.74), (-0.02, 0.76),
            (-0.04, 0.755), (-0.04, 0.445)]
    bm = lib.prism(prof, lib.Z, lib.Y, lib.X, -2.0, 2.0)
    p.merge(bm, "steel")
    for x in (-1.0, 1.0):
        p.box((x, 0.3, -0.1), (0.09, 0.9, 0.06), "pole", r=0, seg=1)
        p.box((x, 0.6, -0.055), (0.11, 0.2, 0.05), "pole", r=0, seg=1)
    p.box((0, 0.6, 0.02), (0.12, 0.05, 0.04), "red", r=0, seg=1)
    if extra:
        extra(p)
    return finish(p, at, None, 50.0)


def guardrail_tip(name, at, s):
    """Endstück der Leitplanke: nach außen gerollt und zum Boden geneigt, setzt bei x = 0 an."""
    p = lib.Part(name)
    bm = bmesh.new()
    prof = [(-0.02, 0.44), (0.055, 0.52), (0.01, 0.6), (0.055, 0.68), (-0.02, 0.76), (-0.04, 0.755), (-0.04, 0.445)]
    rings = []
    for x, dy, dz in ((0.0, 0.0, 0.0), (0.5, -0.06, -0.03), (1.0, -0.22, -0.12), (1.4, -0.44, -0.24)):
        rings.append([bm.verts.new((s * x, y + dy, z + dz)) for z, y in prof])
    for a, b in zip(rings, rings[1:]):
        for k in range(len(a)):
            j = (k + 1) % len(a)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "steel")
    p.box((s * 0.9, 0.18, -0.2), (0.09, 0.62, 0.06), "pole", r=0, seg=1)
    return finish(p, at, None, 50.0)


def guardrail_end(at):
    return guardrail_tip("guardrail_end", at, 1)


def guardrail_start(at):
    return guardrail_tip("guardrail_start", at, -1)


def delineator(at, name="delineator", extra=None):
    """Leitpfosten: weiß, oben schräg, dunkle Binde mit Reflektor."""
    p = lib.Part(name)
    foot = [(-0.06, -0.045), (0.06, -0.045), (0.045, 0.045), (-0.045, 0.045)]
    bm = lib.prism(foot, lib.X, lib.Z, lib.Y, -0.1, 0.98)
    for v in bm.verts:
        if v.co.y > 0.5 and v.co.z < 0:
            v.co.y = 1.05
    p.merge(bm, "white")
    band = [(x * 1.06, z * 1.08) for x, z in foot]
    p.merge(lib.prism(band, lib.X, lib.Z, lib.Y, 0.68, 0.86), "ink")
    p.box((0, 0.77, 0.05), (0.045, 0.11, 0.008), "pollen", r=0, seg=1)
    p.box((0, 0.77, -0.05), (0.045, 0.11, 0.008), "pollen", r=0, seg=1)
    if extra:
        extra(p)
    return finish(p, at)


# --- Schilder -----------------------------------------------------------------------------

def sign_post(at):
    """Schildermast, 2.3 m, mit Sockel; oben sitzt der Halter für die Straßenschilder."""
    p = lib.Part("sign_post")
    turned(p, [(-0.1, 0.13), (0.04, 0.13), (0.07, 0.1), (0.075, 0.056), (2.28, 0.056), (2.3, 0.045), (2.3, 0.0)], "pole", 12)
    turned(p, [(2.24, 0.075), (2.3, 0.075), (2.32, 0.06), (2.32, 0.0)], "dark", 12)
    return finish(p, at)


def sign_joint(at):
    """Kreuzhalter zwischen zwei Straßenschildern übereinander."""
    p = lib.Part("sign_joint")
    p.box((0, 0, 0), (0.09, 0.045, 0.09), "dark", r=0.01, seg=1)
    return finish(p, at)


def sign_clamp(at):
    """Schelle am Mast mit Ausleger nach +X für einen Wegweiser."""
    p = lib.Part("sign_clamp")
    turned(p, [(-0.1, 0.05), (-0.1, 0.074), (0.1, 0.074), (0.1, 0.05)], "dark", 12)
    p.box((0.085, 0, 0), (0.07, 0.16, 0.075), "dark", r=0, seg=1)
    return finish(p, at)


H, T = 0.15, 0.022             # halbe Höhe und halbe Dicke der Straßenschilder
HF = 0.17                      # halbe Höhe der Wegweiser


def frame_strip(p, x0, x1, h, t, mat):
    """Umlaufender Rand oben und unten, steht leicht vor (vorn und hinten)."""
    for s in (-1, 1):
        plate(p, rect(x1 - x0, 0.022, (x0 + x1) / 2, s * (h - 0.028)), -t - 0.004, t + 0.004, mat)


def blade_mid(at):
    p = lib.Part("blade_mid")
    p.box((0, 0, 0), (1.0, H * 2, T * 2), "tint", r=0, seg=1)
    frame_strip(p, -0.5, 0.5, H, T, "white")
    return finish(p, at)


def blade_end(at):
    """Rechtes Ende (+X) eines Straßenschilds, setzt bei x = 0 an; links um 180° gedreht."""
    p = lib.Part("blade_end")
    outline = [(0, -H), (0.1, -H), (0.1, H), (0, H)]
    plate(p, lib.rounded(outline, [0, 0.085, 0.085, 0], 4), -T, T, "tint")
    ring(p, outline, [0, 0.085, 0.085, 0], 0.017, 0.022, T + 0.004, "white")
    return finish(p, at)


def ring(p, outline, radii, gap, width, t, mat):
    """Rand entlang eines links offenen Umrisses, mit Abstand gap zur Kante."""
    path = [q for q in lib.rounded(outline, radii, 4)]
    outer = _offset_open(path, gap)
    inner = _offset_open(path, gap + width)
    for z0, z1 in ((-t, -t + 0.01), (t - 0.01, t)):
        bm = bmesh.new()
        a = [[bm.verts.new((x, y, z)) for x, y in line] for line in (outer, inner) for z in (z0, z1)]
        for u, v in ((a[0], a[1]), (a[1], a[3]), (a[3], a[2]), (a[2], a[0])):
            for k in range(len(u) - 1):
                bm.faces.new((u[k], u[k + 1], v[k + 1], v[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        p.merge(bm, mat)


def _offset_open(path, d):
    """Offenen Linienzug nach innen versetzen (Umriss gegen den Uhrzeigersinn, Anfang und Ende bei x = 0)."""
    out = []
    for i, q in enumerate(path):
        a = Vector(path[max(i - 1, 0)])
        b = Vector(path[min(i + 1, len(path) - 1)])
        t = (b - a).normalized()
        n = Vector((-t.y, t.x))
        out.append(tuple(Vector(q) + n * d))
    return out


def finger_mid(at):
    p = lib.Part("finger_mid")
    p.box((0, 0, 0), (1.0, HF * 2, T * 2), "tint", r=0, seg=1)
    frame_strip(p, -0.5, 0.5, HF, T, "ink")
    return finish(p, at)


def finger_tip(at):
    """Pfeilspitze (+X), setzt bei x = 0 an."""
    p = lib.Part("finger_tip")
    outline = [(0, -HF), (0.05, -HF), (0.24, 0), (0.05, HF), (0, HF)]
    radii = [0, 0.03, 0.035, 0.03, 0]
    plate(p, lib.rounded(outline, radii, 4), -T, T, "tint")
    ring(p, outline, radii, 0.017, 0.022, T + 0.004, "ink")
    return finish(p, at)


def finger_tail(at):
    """Gerades Ende eines Wegweisers am Mast, zeigt nach +X (wird gedreht)."""
    p = lib.Part("finger_tail")
    outline = [(0, -HF), (0.06, -HF), (0.06, HF), (0, HF)]
    radii = [0, 0.035, 0.035, 0]
    plate(p, lib.rounded(outline, radii, 3), -T, T, "tint")
    ring(p, outline, radii, 0.017, 0.022, T + 0.004, "ink")
    return finish(p, at)


def sign_yield(at):
    """Vorfahrt gewähren: Dreieck auf der Spitze mit rotem Rand, am eigenen Mast."""
    p = lib.Part("sign_yield")
    turned(p, [(-0.1, 0.12), (0.04, 0.12), (0.07, 0.045), (2.25, 0.045), (2.27, 0.0)], "pole", 10)
    c, r = 1.92, 0.46
    tri = [(math.cos(a) * r, c + math.sin(a) * r) for a in (math.radians(210), math.radians(330), math.radians(90))]
    tri = [(x, 2 * c - y) for x, y in reversed(tri)]
    plate(p, lib.rounded(tri, 0.07, 4), 0.05, 0.075, "red")
    plate(p, lib.rounded(lib.inset(tri, 0.085), 0.03, 3), 0.07, 0.082, "white")
    plate(p, lib.rounded(tri, 0.07, 4), 0.044, 0.051, "steel")
    for y in (c - 0.12, c + 0.14):
        p.box((0, y, 0.03), (0.12, 0.04, 0.05), "dark", r=0, seg=1)
    return finish(p, at)


# --- Nachbarschaft ------------------------------------------------------------------------

def note(at):
    """Zettel mit Klebestreifen; eine Ecke löst sich."""
    p = lib.Part("note")
    bm = bmesh.new()
    nx, ny = 6, 5
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            x, y = -0.31 + 0.62 * i / nx, -0.25 + 0.5 * j / ny
            lift = 0.07 * lib.smooth((x - y * 0.9 - 0.27) / 0.28)
            row.append(bm.verts.new((x - lift * 0.25, y + lift * 0.25, 0.002 + lift)))
        grid.append(row)
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    p.merge(bm, "white")
    for x in (-0.24, 0.24):
        p.box((x, 0.24, 0.007), (0.16, 0.05, 0.006), "pollen", r=0, rot=(0, 0, x * 1.4), seg=1)
    return finish(p, at, None, 180.0)


def yard_sign(at):
    """Gartenschild: Tafel mit Holzrahmen an zwei Pflöcken, Mitte der Tafel auf 1.3 m."""
    p = lib.Part("yard_sign")
    w, h, y = 1.35, 0.78, 1.3
    for s in (-1, 1):
        plate(p, [(s * 0.46 - 0.04, -0.15), (s * 0.46 + 0.04, -0.15), (s * 0.46 + 0.04, 1.8), (s * 0.46, 1.84), (s * 0.46 - 0.04, 1.8)], -0.075, -0.03, "wood")
        plate(p, rect(0.055, h, s * (w - 0.055) / 2, y), -0.03, 0.036, "wood")
        plate(p, rect(w - 0.11, 0.055, 0, y + s * (h - 0.055) / 2), -0.03, 0.036, "wood")
        for q in (-1, 1):
            p.cyl((s * 0.46, y + q * 0.363, 0.037), 0.012, 0.008, "steel", axis="z", seg=6, r=0)
    p.box((0, y, 0), (w - 0.08, h - 0.08, 0.044), "tint", r=0, seg=1)
    return finish(p, at)


def protest_sign(at):
    """Demo-Schild am Stiel: gewölbte Pappe, vorn und hinten beschriftbar (Mitte auf 1.3 m)."""
    p = lib.Part("protest_sign")
    p.cyl((0, 0.62, 0), 0.024, 1.36, "wood", seg=8, r=0.006)
    plate(p, rect(0.78, 0.48, 0, 1.3), 0.012, 0.048, "white", r=0.05, seg=3, bevel=0.008)
    for y in (1.13, 1.47):
        p.box((0, y, 0.05), (0.14, 0.035, 0.006), "pollen", r=0, seg=1)
        p.box((0, y, -0.012), (0.14, 0.035, 0.05), "pollen", r=0, seg=1)
    return finish(p, at)


def banner(at):
    """Transparent zwischen zwei Stangen, 3.4 m breit, Stoff hängt leicht durch (Mitte auf 1.35 m)."""
    p = lib.Part("banner")
    for s in (-1, 1):
        p.cyl((s * 1.7, 0.95, 0), 0.032, 2.1, "wood", seg=8, r=0.01)
        turned(p, [(1.98, 0.02), (2.0, 0.045), (2.05, 0.05), (2.09, 0.03), (2.1, 0.0)], "wood", 8, (s * 1.7, 0, 0))
        for y in (1.02, 1.68):
            p.cyl((s * 1.7, y, 0), 0.042, 0.05, "white", seg=8, r=0)
    n = 14
    bm = bmesh.new()
    rows = []
    for z in (0.012, -0.012):
        for v in (0.0, 1.0):
            row = []
            for i in range(n + 1):
                u = i / n * 2 - 1
                sag = 0.09 * (1 - u * u)
                y = (1.0 if v == 0.0 else 1.7) - sag * (1.0 if v else 0.75) + 0.0
                row.append(bm.verts.new((u * 1.67, y, z + 0.035 * math.sin(u * 7.0) * (1 - abs(u)))))
            rows.append(row)
    for a, b in ((rows[0], rows[1]), (rows[1], rows[3]), (rows[3], rows[2]), (rows[2], rows[0])):
        for k in range(n):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "tint")
    return finish(p, at)


def thermos(at):
    p = lib.Part("thermos")
    turned(p, [(0.0, 0.07), (0.015, 0.08), (0.2, 0.08), (0.225, 0.062), (0.225, 0.066)], "tint", 14)
    turned(p, [(0.225, 0.066), (0.3, 0.06), (0.31, 0.05), (0.31, 0.0)], "steel", 14)
    turned(p, [(0.06, 0.082), (0.1, 0.082)], "white", 14)
    p.tube([(0.075, 0.19, 0), (0.125, 0.18, 0), (0.125, 0.08, 0), (0.075, 0.06, 0)], 0.011, "dark", seg=6)
    # Becher daneben
    turned(p, [(0.0, 0.0), (0.0, 0.035), (0.075, 0.045), (0.075, 0.037), (0.05, 0.034), (0.05, 0.0)], "steel", 10, (0.2, 0, 0.08))
    return finish(p, at)


# --- Bauen --------------------------------------------------------------------------------

BUILDERS = [lamp, mailbox, bin_wheelie, litter, hydrant, bench, fence, fence_post, hedge, path_slab, manhole, planter,
            guardrail, guardrail_end, guardrail_start, delineator, sign_post, sign_joint, sign_clamp, blade_mid, blade_end, finger_mid,
            finger_tip, finger_tail, sign_yield, note, yard_sign, protest_sign, banner, thermos]


def main():
    stage = lib.Stage("SWF_Street", "street.glb", "Street")
    for i, fn in enumerate(BUILDERS):
        fn(((i % 6) * 3.2, (i // 6) * 3.0))

    lib.pack_materials()
    lib.tint_material()
    result = stage.finish()
    if "--preview" in sys.argv:
        folder = sys.argv[sys.argv.index("--preview") + 1]
        lib.unpack_materials()
        lib.closeups(stage, folder, {
            "laterne": ["lamp"], "post": ["mailbox"], "tonne": ["bin"], "korb": ["litter", "hydrant"], "bank": ["bench"],
            "zaun": ["fence", "fence_post"], "hecke": ["hedge", "path_slab"], "schacht": ["manhole", "planter"],
            "planke": ["guardrail", "guardrail_end", "guardrail_start"], "pfosten": ["delineator"], "mast": ["sign_yield", "sign_post"],
            "schilder": ["blade_mid", "blade_end", "finger_mid", "finger_tip", "finger_tail", "sign_joint", "sign_clamp"],
            "zettel": ["note"], "garten": ["yard_sign"], "protest": ["protest_sign", "banner"], "kanne": ["thermos"]})
    print(result)


if __name__ == "__main__":        # build_variants.py nutzt nur die Bausteine
    main()
