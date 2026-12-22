"""Straßenmöbel und Einfassungen in weiteren Ausführungen und Zuständen (für build_variants.py).

Vorderseite +Z zur Straße, Ursprung unten in der Mitte, Grundfläche nie größer als beim Grundmodell in
build_street.py: Die Kollision rechnet StreetPlan aus der Familie, nicht aus der Variante. Zaun- und Heckenstücke
sind genauso lang wie das Grundmodell (2 m und 1,3 m), sonst passen Reihen nicht.
"""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import build_nature as nature
import build_street as base
import swf_lib as lib
from build_nature import Puff, blade, limb
from build_street import finish, plate, plate_flat, rect, turned
from variants_nature import disc, flat

TAU = math.tau
Y = Vector((0, 1, 0))


def lean(ob, x, z, turn=0.0):
    """Fertiges Teil um seinen Fuß kippen (Grad zur Seite und nach vorn)."""
    m = Matrix.Rotation(math.radians(z), 4, "X") @ Matrix.Rotation(math.radians(x), 4, "Y") @ Matrix.Rotation(math.radians(turn), 4, "Z")
    ob.data.transform(m)
    return ob


def note(p, c, w, h, yaw=0.0, roll=0.0, mat="white"):
    """Zettel oder Aufkleber mit angedeutetem Bild und zwei Zeilen."""
    m = Matrix.Translation(Vector(c)) @ Matrix.Rotation(yaw, 4, "Y") @ Matrix.Rotation(roll, 4, "Z")

    def sheet(x, y, a, b, z, name):
        bm = bmesh.new()
        bm.faces.new([bm.verts.new((x + i * a / 2, y + j * b / 2, z)) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        p.merge(bm, name, m)

    sheet(0, 0, w, h, 0.0, mat)
    sheet(0, h * 0.14, w * 0.62, h * 0.4, 0.003, "ink" if mat != "ink" else "pollen")
    for k in (0.24, 0.36):
        sheet(0, -h * k, w * 0.7, h * 0.055, 0.003, "dark")


def lump(p, c, size, mat, seed, freq=2, lobes=4):
    """Müllsack, Erde, Moos: weicher Klumpen."""
    return Puff(c, size, lobes, seed, flat=0.3).add(p, freq, mat)


def cup(p, c, rot, mat="white"):
    p.cyl(c, 0.035, 0.1, mat, r2=0.045, seg=7, r=0, rot=rot)


def can(p, c, mat="red", rot=(0, 0, 0)):
    p.cyl(c, 0.033, 0.11, mat, seg=7, r=0, rot=rot)


# --- Laternen -------------------------------------------------------------------------------

def lamp_old(at):
    """Altstadt: gusseiserner Mast mit Querstange und sechseckigem Glashaus."""
    p = lib.Part("lamp_old")
    turned(p, [(0.0, 0.19), (0.06, 0.19), (0.1, 0.15), (0.3, 0.14), (0.36, 0.1), (0.42, 0.12), (0.48, 0.075), (1.1, 0.062), (1.14, 0.085), (1.18, 0.062),
               (2.95, 0.045), (3.0, 0.075), (3.05, 0.05), (3.2, 0.05)], "ink", 12)
    p.rod((-0.3, 2.86, 0), (0.3, 2.86, 0), 0.02, "ink", seg=6, r=0)
    for s in (-1, 1):
        turned(p, [(2.82, 0.0), (2.835, 0.035), (2.885, 0.035), (2.9, 0.0)], "ink", 6, (s * 0.31, 0, 0))
        p.tube([(s * 0.05, 3.0, 0), (s * 0.15, 3.03, 0), (s * 0.2, 3.13, 0), (s * 0.17, 3.2, 0)], 0.014, "ink", seg=4)
    turned(p, [(3.2, 0.11), (3.23, 0.13), (3.25, 0.12)], "ink", 6)
    turned(p, [(3.25, 0.115), (3.62, 0.195)], "light", 6)
    for k in range(6):
        d = flat(k * TAU / 6)
        p.rod(d * 0.125 + Y * 3.24, d * 0.205 + Y * 3.63, 0.013, "ink", seg=4, r=0)
    turned(p, [(3.6, 0.2), (3.62, 0.235), (3.66, 0.235), (3.78, 0.12), (3.86, 0.1), (3.89, 0.045), (3.95, 0.05), (4.0, 0.0)], "ink", 6)
    return finish(p, at)


def lamp_modern(at):
    """Gewerbegebiet: kantiger Mast mit flachem LED-Ausleger."""
    p = lib.Part("lamp_modern")
    p.box((0, 0.06, 0), (0.3, 0.12, 0.3), "concrete", r=0.02, seg=1)
    p.box((0, 2.2, 0), (0.1, 4.3, 0.12), "dark", r=0.012, seg=1)
    p.box((0, 0.75, 0.064), (0.07, 0.3, 0.012), "steel", r=0, seg=1)
    p.box((0, 4.32, 0.5), (0.13, 0.07, 1.1), "dark", r=0.015, rot=(-0.05, 0, 0), seg=1)
    p.box((0, 4.31, 0.78), (0.24, 0.045, 0.62), "dark", r=0.015, rot=(-0.05, 0, 0), seg=1)
    p.box((0, 4.285, 0.78), (0.18, 0.02, 0.52), "light", r=0, rot=(-0.05, 0, 0), seg=1)
    return finish(p, at)


def lamp_work(at):
    """Industrie und Hafen: Betonmast mit Schaltkasten, Warnbinde und gekipptem Fluter."""
    p = lib.Part("lamp_work")
    turned(p, [(0.0, 0.17), (0.04, 0.17), (0.05, 0.13), (4.4, 0.075), (4.42, 0.0)], "concrete", 8)
    for y, r, m in ((0.85, 0.128, "pollen"), (0.98, 0.127, "ink"), (1.11, 0.126, "pollen")):
        turned(p, [(y, r), (y + 0.13, r - 0.001)], m, 8)
    p.box((0, 1.55, 0.13), (0.2, 0.3, 0.1), "steel", r=0.012, seg=1)
    p.box((0.05, 1.55, 0.183), (0.03, 0.06, 0.01), "ink", r=0, seg=1)
    p.tube([(0.06, 1.7, 0.12), (0.085, 2.4, 0.06), (0.07, 4.1, 0.03), (0.05, 4.25, 0.2)], 0.014, "ink", seg=4)
    p.rod((0, 4.2, 0), (0, 4.36, 0.62), 0.032, "steel", seg=6, r=0)
    p.box((0, 4.3, 0.74), (0.5, 0.16, 0.34), "dark", r=0.025, rot=(0.32, 0, 0), seg=1)
    p.box((0, 4.222, 0.765), (0.42, 0.02, 0.26), "light", r=0, rot=(0.32, 0, 0), seg=1)
    for k in (-0.15, 0.0, 0.15):
        p.box((k, 4.395, 0.71), (0.025, 0.06, 0.26), "dark", r=0, rot=(0.32, 0, 0), seg=1)
    return finish(p, at)


def lamp_note(at):
    """Laterne mit Suchzettel, halb abgerissenen Aufklebern und angelehntem Pfandglas."""
    def extra(p):
        turned(p, [(1.28, 0.068), (1.31, 0.068)], "pollen", 10)
        note(p, (0, 1.5, 0.075), 0.24, 0.34, 0.0, 0.06)
        note(p, (-0.066, 1.95, 0.02), 0.09, 0.09, -1.2, 0.3, "pollen")
        note(p, (0.066, 1.12, 0.03), 0.1, 0.07, 1.1, -0.2, "red")
        can(p, (0.17, 0.055, 0.13), "leaf")
    return base.lamp(at, "lamp_note", extra)


def lamp_basket(at):
    """Laterne mit Blumenampel."""
    def extra(p):
        p.tube([(0, 2.75, 0), (0.18, 2.95, 0), (0.4, 2.92, 0), (0.44, 2.8, 0)], 0.016, "dark", seg=5)
        for s in (-1, 1):
            p.rod((0.44, 2.8, 0), (0.44 + s * 0.13, 2.5, 0), 0.006, "dark", seg=3, r=0)
        turned(p, [(2.3, 0.0), (2.32, 0.1), (2.48, 0.17), (2.5, 0.0)], "bark", 10, (0.44, 0, 0))
        green = Puff((0.44, 2.5, 0), (0.25, 0.17, 0.25), 6, 311, flat=0.0).add(p, 2, "leaf")
        for i in range(8):
            d = flat(i * 2.39996) + Y * (0.6 - 0.16 * i)
            nature.petals(p, green.surface(d.normalized()), 0.055, "blossom" if i % 3 else "white")
    return base.lamp(at, "lamp_basket", extra)


# --- Bänke ----------------------------------------------------------------------------------

def bench_stone(at):
    """Sitzblock ohne Lehne: zwei Betonklötze, Holzauflage, etwas Moos am Fuß."""
    p = lib.Part("bench_stone")
    for s in (-1, 1):
        p.box((s * 0.52, 0.19, 0), (0.3, 0.4, 0.46), "concrete", r=0.03, seg=2)
    for z in (-0.17, 0.0, 0.17):
        p.box((0, 0.425, z), (1.56, 0.06, 0.15), "wood", r=0.014, seg=1)
    lump(p, (-0.62, 0.03, 0.2), (0.16, 0.07, 0.1), "leaf", 5)
    return finish(p, at)


def bench_modern(at):
    """Geschwungene Lattenbank auf Stahlbügeln."""
    p = lib.Part("bench_modern")
    prof = [(0.27, 0.4), (0.2, 0.44), (0.08, 0.425), (-0.05, 0.41), (-0.16, 0.45), (-0.22, 0.56), (-0.26, 0.69), (-0.31, 0.82)]
    for a, b in zip(prof, prof[1:]):
        c = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        ang = math.atan2(b[1] - a[1], -(b[0] - a[0]))
        p.box((0, c[1], c[0]), (1.56, 0.03, math.dist(a, b) * 0.84), "wood", r=0.008, rot=(ang, 0, 0), seg=1)
    for s in (-1, 1):
        x = s * 0.6
        p.tube([Vector((x, y - 0.03, z)) for z, y in prof], 0.018, "steel", seg=5)
        p.tube([(x, 0.4, 0.2), (x, 0.03, 0.24), (x, 0.015, 0.0), (x, 0.03, -0.26), (x, 0.42, -0.17)], 0.022, "steel", seg=5)
    return finish(p, at)


def bench_log(at):
    """Halbierter Baumstamm auf zwei Klötzen, für Land und Ufer."""
    p = lib.Part("bench_log")
    n = 7
    prof = [(0.25 * math.cos(math.pi + k * math.pi / n), 0.44 + 0.22 * math.sin(math.pi + k * math.pi / n)) for k in range(n + 1)]
    p.merge(lib.prism(prof, lib.Z, lib.Y, lib.X, -0.78, 0.78), "bark")
    plate_flat(p, lib.rounded(rect(1.56, 0.5), 0.02, 1), 0.43, 0.452, 0.008, "wood")
    for s in (-1, 1):
        n2 = Vector((s, 0, 0))
        bm = lib.prism([(x * 0.93, (y - 0.44) * 0.93 + 0.44) for x, y in prof], lib.Z, lib.Y, lib.X, s * 0.781 - 0.002, s * 0.781 + 0.002)
        p.merge(bm, "wood")
        limb(p, [(s * 0.48, -0.06, 0), (s * 0.48, 0.1, 0), (s * 0.48, 0.27, 0)], [0.19, 0.17, 0.165], "bark", 8, cap=False)
    lump(p, (0.62, 0.02, 0.12), (0.14, 0.06, 0.12), "leaf", 9)
    return finish(p, at, None, 40.0)


def bench_worn(at):
    """In die Jahre gekommen: eine Latte fehlt, eine hängt, Herz eingeritzt, Becher vergessen."""
    p = lib.Part("bench_worn")
    for s in (-1, 1):
        x = s * 0.68
        off = Vector((x, 0, 0))
        for pts in (((0, 0.02, 0.27), (0, 0.22, 0.215), (0, 0.42, 0.22), (0, 0.6, 0.23)),
                    ((0, 0.02, -0.27), (0, 0.2, -0.2), (0, 0.42, -0.19), (0, 0.62, -0.235), (0, 0.88, -0.32)), ((0, 0.4, 0.22), (0, 0.385, 0.0), (0, 0.4, -0.19))):
            p.tube([off + Vector(q) for q in pts], 0.026, "dark", seg=6)
        p.tube([off + Vector(q) for q in ((0, 0.62, 0.2), (0, 0.635, -0.05), (0, 0.62, -0.17))], 0.03, "wood", seg=6)
    p.box((0, 0.435, 0.17), (1.56, 0.035, 0.125), "wood", r=0.012, seg=1)
    p.box((0, 0.435, -0.13), (1.56, 0.035, 0.125), "wood", r=0.012, seg=1)
    p.box((0, 0.79, -0.265), (1.56, 0.13, 0.035), "wood", r=0.012, rot=(-0.3, 0, 0), seg=1)
    p.box((0.05, 0.52, -0.2), (1.5, 0.13, 0.035), "bark", r=0.012, rot=(-0.3, 0, 0.13), seg=1)
    for s in (-1, 1):                                                          # Herz
        p.box((0.3 + s * 0.018, 0.8, -0.246), (0.05, 0.022, 0.004), "ink", r=0, rot=(-0.3, 0, s * 0.8), seg=1)
    note(p, (-0.35, 0.795, -0.246), 0.12, 0.08, 0.0, 0.2, "pollen")
    cup(p, (0.45, 0.5, 0.16), (0, 0, 0))
    can(p, (-0.3, 0.035, 0.12), "red", (0, 0, math.pi / 2))
    return finish(p, at)


# --- Papierkörbe und Tonnen -----------------------------------------------------------------

def litter_full(at):
    """Überquellend: Säcke, Becher und Pizzakarton, einiges liegt daneben."""
    def extra(p):
        lump(p, (0.02, 0.82, 0.0), (0.2, 0.16, 0.19), "white", 21)
        p.box((-0.05, 0.93, 0.05), (0.3, 0.035, 0.3), "wood", r=0, rot=(0.3, 0.5, 0.25), seg=1)
        cup(p, (0.13, 0.92, 0.08), (0.5, 0, -0.5))
        can(p, (-0.12, 0.88, 0.13), "leaf", (0.6, 0, 0.5))
        can(p, (0.27, 0.035, 0.2), "red", (0, 0.6, math.pi / 2))
        cup(p, (-0.22, 0.04, 0.22), (math.pi / 2, 0.8, 0))
    return base.litter(at, "litter_full", extra)


def litter_post(at):
    """Kleiner Eimer am Pfahl mit Regendach."""
    p = lib.Part("litter_post")
    p.cyl((0, 0.55, -0.12), 0.04, 1.16, "pole", seg=8, r=0)
    turned(p, [(0.42, 0.0), (0.42, 0.13), (0.45, 0.145), (0.85, 0.175), (0.86, 0.185), (0.89, 0.185), (0.89, 0.155), (0.82, 0.15), (0.82, 0.0)], "tint", 12, (0, 0, 0.09))
    turned(p, [(0.6, 0.162), (0.66, 0.166)], "white", 12, (0, 0, 0.09))
    p.box((0, 1.1, 0.06), (0.44, 0.025, 0.42), "tint", r=0.01, rot=(0.14, 0, 0), seg=1)
    for y in (0.5, 0.8):
        p.box((0, y, -0.075), (0.12, 0.04, 0.06), "dark", r=0, seg=1)
    return finish(p, at)


def litter_square(at):
    """Kantiger Behälter mit Einwurf und Aschenbecher, fürs Gewerbegebiet."""
    p = lib.Part("litter_square")
    p.box((0, 0.03, 0), (0.36, 0.06, 0.36), "dark", r=0, seg=1)
    p.box((0, 0.42, 0), (0.42, 0.72, 0.42), "tint", r=0.03, seg=2)
    p.box((0, 0.62, 0.208), (0.28, 0.13, 0.012), "ink", r=0, seg=1)
    p.box((0, 0.8, 0), (0.46, 0.05, 0.46), "steel", r=0.012, seg=1)
    p.cyl((0.09, 0.83, 0), 0.075, 0.012, "ink", seg=10, r=0)
    note(p, (0, 0.38, 0.212), 0.16, 0.16)
    return finish(p, at, lambda v: 0.86 + 0.14 * lib.smooth(v.y / 0.7))


def bin_body(p):
    """Tonne ohne Deckel (wie build_street.bin_wheelie)."""
    bm = bmesh.new()
    rings = []
    for y, w, d, z in ((0.1, 0.42, 0.44, 0.02), (0.9, 0.55, 0.62, 0.0), (0.9, 0.6, 0.68, 0.0), (0.97, 0.6, 0.68, 0.0), (0.97, 0.53, 0.61, 0.0), (0.8, 0.5, 0.58, 0.0)):
        rings.append([bm.verts.new((x, y, q + z)) for x, q in lib.rounded(rect(w, d), 0.07, 2)])
    for a, b in zip(rings, rings[1:]):
        for k in range(len(a)):
            j = (k + 1) % len(a)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "tint")
    p.rod((-0.24, 1.0, -0.4), (0.24, 1.0, -0.4), 0.02, "dark", seg=8, r=0)
    for s in (-1, 1):
        p.box((s * 0.2, 0.99, -0.37), (0.035, 0.05, 0.09), "dark", r=0, seg=1)
        p.cyl((s * 0.29, 0.13, -0.22), 0.13, 0.07, "tire", axis="x", seg=14, r=0.015)
        p.cyl((s * 0.327, 0.13, -0.22), 0.06, 0.012, "steel", axis="x", seg=10, r=0)
        p.box((s * 0.13, 0.52, 0.262), (0.035, 0.5, 0.02), "tint", r=0, rot=(0.112, 0, 0), seg=1)


def bin_full(at):
    """Zu voll: Der Deckel steht offen, Säcke quellen heraus."""
    p = lib.Part("bin_full")
    bin_body(p)
    lump(p, (-0.1, 1.02, 0.08), (0.24, 0.26, 0.25), "white", 31, 3, 5)
    lump(p, (0.14, 1.0, -0.06), (0.22, 0.22, 0.24), "ink", 33, 3, 5)
    p.box((0.05, 1.12, 0.2), (0.26, 0.2, 0.05), "wood", r=0, rot=(0.5, 0.2, 0.2), seg=1)
    lid = [(-0.37, 0.965), (0.4, 0.965), (0.4, 1.0), (0.32, 1.035), (0.0, 1.07), (-0.3, 1.06), (-0.37, 1.02)]
    bm = lib.prism(lid, lib.Z, lib.Y, lib.X, -0.315, 0.315)
    p.merge(bm, "tint", Matrix.Translation((0, 1.0, -0.36)) @ Matrix.Rotation(-1.05, 4, "X") @ Matrix.Translation((0, -1.0, 0.36)))
    return finish(p, at, lambda v: 0.84 + 0.16 * lib.smooth(v.y / 0.8))


def bin_sticker(at):
    """Mit Hausnummer und Aufklebern, ein Stein beschwert den Deckel."""
    def extra(p):
        for x, w, h, y, z in ((-0.09, 0.03, 0.16, 0.68, 0.305), (0.02, 0.09, 0.03, 0.745, 0.312), (0.02, 0.09, 0.03, 0.68, 0.305), (0.02, 0.09, 0.03, 0.615, 0.298), (0.05, 0.03, 0.07, 0.71, 0.309), (0.0, 0.03, 0.07, 0.65, 0.302)):
            p.box((x, y, z + 0.002), (w, h, 0.012), "ink", r=0, rot=(0.112, 0, 0), seg=1)
        note(p, (-0.1, 0.36, 0.272), 0.15, 0.12, 0.0, -0.2, "pollen")
        note(p, (0.12, 0.44, 0.283), 0.12, 0.12, 0.0, 0.15, "red")
        nature.boulder(p, (0.05, 1.12, 0.05), (0.12, 0.08, 0.1), 7, 0.015)
    return base.bin_wheelie(at, "bin_sticker", extra)


def bin_round(at):
    """Alte Blechtonne mit Rillen, Henkeln und schiefem Deckel."""
    p = lib.Part("bin_round")
    prof = [(0.0, 0.0), (0.0, 0.235), (0.03, 0.245)]
    for k in range(4):
        y = 0.18 + k * 0.16
        prof += [(y - 0.02, 0.25 + 0.008 * k), (y, 0.265 + 0.008 * k), (y + 0.02, 0.25 + 0.008 * k)]
    prof += [(0.8, 0.285), (0.815, 0.3), (0.83, 0.285), (0.8, 0.27)]
    turned(p, prof, "tint", 16)
    for s in (-1, 1):
        p.tube([(s * 0.28, 0.6, -0.08), (s * 0.34, 0.63, -0.06), (s * 0.34, 0.63, 0.06), (s * 0.28, 0.6, 0.08)], 0.013, "dark", seg=5)
    lid = lib.Part("tmp_lid")
    turned(lid, [(0.0, 0.31), (0.03, 0.315), (0.05, 0.3), (0.12, 0.12), (0.13, 0.0)], "tint", 16)
    lid.tube([(-0.07, 0.12, 0), (-0.05, 0.18, 0), (0.05, 0.18, 0), (0.07, 0.12, 0)], 0.013, "dark", seg=5)
    bmesh.ops.transform(lid.bm, matrix=Matrix.Translation((0.03, 0.835, 0.01)) @ Matrix.Rotation(0.12, 4, "Z") @ Matrix.Rotation(0.06, 4, "X"), verts=lid.bm.verts)
    p.merge(lid.bm)
    return finish(p, at, lambda v: 0.8 + 0.2 * lib.smooth(v.y / 0.6))


# --- Briefkästen ----------------------------------------------------------------------------

def mailbox_house(at):
    """Selbst gebaut: kleines Holzhaus mit Dach, Schlitz und Vogel obendrauf."""
    p = lib.Part("mailbox_house")
    p.box((0, 0.4, 0), (0.09, 0.92, 0.09), "wood", r=0.012, seg=1)
    house = [(-0.13, 0.84), (0.13, 0.84), (0.13, 1.08), (0.0, 1.2), (-0.13, 1.08)]
    p.merge(lib.prism(house, lib.X, lib.Y, lib.Z, -0.2, 0.19), "tint")
    for s in (-1, 1):
        p.box((s * 0.087, 1.155, 0.0), (0.24, 0.025, 0.5), "bark", r=0, rot=(0, 0, -s * 0.745), seg=1)
    p.box((0, 1.02, 0.193), (0.16, 0.022, 0.01), "ink", r=0, seg=1)
    p.box((0, 0.93, 0.193), (0.1, 0.1, 0.012), "white", r=0, seg=1)
    p.box((0, 0.93, 0.2), (0.025, 0.06, 0.008), "ink", r=0, seg=1)
    Puff((0.0, 1.27, -0.08), (0.05, 0.05, 0.07), 3, 3).add(p, 1, "red")
    Puff((0.0, 1.325, -0.03), (0.034, 0.034, 0.036), 3, 4).add(p, 1, "red")
    limb(p, [(0, 1.32, 0.0), (0, 1.318, 0.035)], [0.012, 0.0], "pollen", 4, cap=False)
    return finish(p, at)


def mailbox_brick(at):
    """Gemauerter Pfeiler mit Metallklappe und Abdeckplatte."""
    p = lib.Part("mailbox_brick")
    for k in range(6):
        w = 0.3 if k % 2 else 0.292
        p.box((0, 0.075 + k * 0.17, 0), (w, 0.155, 0.36 if k % 2 else 0.352), "tint", r=0.012, seg=1)
    p.box((0, 0.5, 0), (0.27, 1.02, 0.33), "concrete", r=0, seg=1)
    p.box((0, 1.05, 0), (0.36, 0.05, 0.42), "concrete", r=0.014, seg=1)
    p.box((0, 0.8, 0.186), (0.2, 0.2, 0.02), "steel", r=0.008, seg=1)
    p.box((0, 0.84, 0.198), (0.14, 0.02, 0.008), "ink", r=0, seg=1)
    p.box((0, 0.74, 0.2), (0.05, 0.02, 0.02), "dark", r=0, seg=1)
    # Jede Ziegelreihe hat ihren eigenen Ton
    return finish(p, at, lambda v: (0.84, 1.0, 0.92, 0.8, 0.97, 0.88)[max(0, min(5, int(v.y / 0.17)))])


def mailbox_tower(at):
    """Ausgemusterter PC-Tower als Briefkasten: Post kommt ins Laufwerk, das Licht blinkt noch."""
    p = lib.Part("mailbox_tower")
    p.box((0, 0.34, 0), (0.09, 0.8, 0.09), "wood", r=0.012, seg=1)
    p.box((0, 0.73, 0), (0.24, 0.04, 0.42), "wood", r=0.008, seg=1)
    p.box((0, 0.98, -0.01), (0.2, 0.46, 0.44), "tint", r=0.012, seg=1)
    p.box((0, 0.98, 0.215), (0.19, 0.45, 0.02), "white", r=0.006, seg=1)
    for y in (1.14, 1.075):
        p.box((0, y, 0.227), (0.15, 0.045, 0.008), "dark", r=0, seg=1)
    p.box((0.01, 1.14, 0.262), (0.12, 0.008, 0.08), "white", r=0, rot=(0.15, 0, 0.05), seg=1)
    p.cyl((0.055, 0.98, 0.228), 0.016, 0.01, "steel", axis="z", seg=8, r=0)
    p.box((-0.055, 0.98, 0.228), (0.02, 0.01, 0.008), "light", r=0, seg=1)
    for k in range(4):
        p.box((0, 0.84 + k * 0.024, 0.228), (0.13, 0.009, 0.006), "dark", r=0, seg=1)
    p.box((0.106, 1.12, -0.05), (0.012, 0.18, 0.022), "red", r=0, seg=1)
    p.box((0.106, 1.18, -0.1), (0.012, 0.07, 0.11), "red", r=0, seg=1)
    return finish(p, at, lambda v: 0.86 + 0.14 * lib.smooth((v.y - 0.7) / 0.4))


def mailbox_dented(at):
    """Dem Rückwärtsgang im Weg gestanden: schief, Klappe offen, Post quillt heraus."""
    p = lib.Part("mailbox_dented")
    p.box((0, 0.4, 0), (0.1, 0.92, 0.1), "wood", r=0.018, seg=1)
    p.box((0, 0.84, 0), (0.12, 0.05, 0.42), "wood", r=0.012, seg=1)
    r = 0.14
    arch = [(-r, 0.0), (r, 0.0)] + [(r * math.cos(a), 0.15 + r * math.sin(a)) for a in [k * math.pi / 8 for k in range(9)]]
    bm = lib.prism([(x, y + 0.865) for x, y in arch], lib.X, lib.Y, lib.Z, -0.25, 0.235)
    p.merge(bm, "tint")
    door = [(x * 1.08, (y - 0.14) * 1.06 + 0.14) for x, y in arch]
    p.merge(lib.prism(door, lib.X, lib.Y, lib.Z, 0.0, 0.03), "tint", Matrix.Translation((0, 0.87, 0.24)) @ Matrix.Rotation(1.75, 4, "X"))
    p.merge(lib.prism([(x * 0.9, y * 0.92 + 0.875) for x, y in arch], lib.X, lib.Y, lib.Z, 0.232, 0.238), "ink")
    for x, y, a, m in ((-0.04, 0.92, 0.1, "white"), (0.05, 0.95, -0.2, "pollen"), (0.0, 0.99, 0.25, "white")):
        p.box((x, y, 0.27), (0.14, 0.012, 0.16), m, r=0, rot=(0.1, a, a * 0.4), seg=1)
    p.box((0.158, 1.0, 0.0), (0.014, 0.025, 0.2), "red", r=0.004, seg=1)
    ob = finish(p, at, lambda v: 0.86 + 0.14 * lib.smooth((v.y - 0.85) / 0.3))
    for v in ob.data.vertices:                                                # Beule oben rechts (Blender: z oben)
        d = (v.co - Vector((0.13, 0.05, 1.12))).length
        if v.co.x > 0.05 and d < 0.24:
            v.co.x -= 0.06 * (1 - d / 0.24)
    return lean(ob, -7, 4, 6)


# --- Zäune (2 m) ----------------------------------------------------------------------------

def fence_shade(v):
    return 0.82 + 0.18 * lib.smooth(v.y / 0.5)


def slats(p, skip=(), slipped=()):
    """Riegel und Latten eines Stücks (wie build_street.fence); skip fehlt, slipped hängt schräg."""
    base.post(p, -1.0)
    for y in (0.24, 0.62):
        p.box((0.0, y, -0.03), (2.0, 0.075, 0.03), "tint", r=0, seg=1)
    w = 0.055
    for k in range(8):
        if k in skip:
            continue
        bm = lib.prism([(-w, 0.07), (w, 0.07), (w, 0.75), (w * 0.55, 0.82), (-w * 0.55, 0.82), (-w, 0.75)], lib.X, lib.Y, lib.Z, -0.012, 0.018)
        off = k in slipped
        p.merge(bm, "tint", Matrix.Translation((-1.0 + (k + 0.75) * 0.235, -0.05 * off, 0)) @ Matrix.Rotation(-0.2 * off, 4, "Z"))


def fence_gap(at):
    """Lattenzaun mit fehlender und verrutschter Latte."""
    p = lib.Part("fence_gap")
    slats(p, (5,), (4,))
    blade(p, (0.42, -0.02, 0.06), (0.5, 0.4, 0.1), 0.03, "leaf")
    blade(p, (0.36, -0.02, 0.05), (0.28, 0.3, 0.1), 0.03, "leaf")
    return finish(p, at, fence_shade)


def fence_ivy(at):
    """Lattenzaun, an dem etwas hochwächst."""
    p = lib.Part("fence_ivy")
    slats(p)
    for i, (x, y, s) in enumerate(((-0.35, 0.2, 0.2), (-0.15, 0.48, 0.17), (0.08, 0.7, 0.16), (0.02, 0.22, 0.15))):
        Puff((x, y, 0.03), (s * 1.2, s, 0.1), 5, 400 + i, flat=0.0).add(p, 2, "leaf")
    for x, y in ((-0.3, 0.32), (-0.08, 0.56), (0.12, 0.8)):
        nature.petals(p, Vector((x, y, 0.13)), 0.05)
    return finish(p, at, fence_shade)


def board_post(p, x):
    p.box((x, 0.45, -0.03), (0.09, 0.96, 0.09), "tint", r=0, seg=1)


def fence_board(at, name="fence_board", loose=False):
    """Bretterzaun: vier breite Bretter quer."""
    p = lib.Part(name)
    board_post(p, -1.0)
    board_post(p, 0.0)
    for k in range(4):
        y = 0.16 + k * 0.215
        if loose and k == 2:
            p.box((-0.02, y - 0.05, 0.022), (1.98, 0.17, 0.025), "tint", r=0, rot=(0, 0, 0.045), seg=1)
            continue
        if loose and k == 1:
            p.box((-0.48, y, 0.02), (0.96, 0.18, 0.025), "tint", r=0, seg=1)
            p.box((0.5, y, 0.02), (1.0, 0.18, 0.025), "wood", r=0, seg=1)
            continue
        p.box((0, y, 0.02), (2.0, 0.18, 0.025), "tint", r=0, seg=1)
    return finish(p, at, fence_shade)


def fence_board_b(at):
    """Bretterzaun, geflickt: ein frisches Brett, eins hängt."""
    return fence_board(at, "fence_board_b", True)


def fence_board_post(at):
    p = lib.Part("fence_board_post")
    board_post(p, 0.0)
    return finish(p, at, fence_shade)


def rail_post(p, x):
    p.cyl((x, 0.4, 0), 0.06, 1.0, "tint", seg=7, r=0.02)


def fence_rail(at, name="fence_rail", broken=False):
    """Koppelzaun aus Rundholz: Pfosten und zwei Stangen."""
    p = lib.Part(name)
    rail_post(p, -1.0)
    p.rod((-1.0, 0.36, 0.05), (1.0, 0.33, 0.05), 0.042, "tint", seg=6, r=0)
    if broken:
        p.rod((-1.0, 0.72, 0.05), (0.1, 0.7, 0.05), 0.042, "tint", seg=6, r=0)
        p.rod((0.16, 0.05, 0.12), (1.0, 0.69, 0.05), 0.042, "tint", seg=6, r=0)
        disc(p, (0.1, 0.7, 0.05), (1, 0, 0), 0.041, "wood", 6, 0.002)
        lump(p, (-0.96, 0.02, 0.06), (0.14, 0.1, 0.12), "leaf", 41)
    else:
        p.rod((-1.0, 0.7, 0.05), (1.0, 0.73, 0.05), 0.042, "tint", seg=6, r=0)
    return finish(p, at, fence_shade, 50.0)


def fence_rail_b(at):
    return fence_rail(at, "fence_rail_b", True)


def fence_rail_post(at):
    p = lib.Part("fence_rail_post")
    rail_post(p, 0.0)
    return finish(p, at, fence_shade, 50.0)


def fence_wire(at, name="fence_wire", grown=False):
    """Drahtzaun: Pfosten, Spanndrähte und weite Rauten."""
    p = lib.Part(name)
    p.cyl((-1.0, 0.44, 0), 0.032, 1.0, "tint", seg=7, r=0)
    for y in (0.08, 0.47, 0.86):
        p.rod((-1.0, y, 0.0), (1.0, y, 0.0), 0.009, "steel", seg=3, r=0)
    n = 10
    for k in range(-4, n):                                                    # Rauten, an den Enden beschnitten
        for s in (1, -1):
            a, b = Vector((-1.0 + k * 0.2, 0.08)), Vector((-1.0 + k * 0.2 + 0.78, 0.86))
            u0, u1 = max(0.0, (-1.0 - a.x) / (b.x - a.x)), min(1.0, (1.0 - a.x) / (b.x - a.x))
            if u1 - u0 < 0.02:
                continue
            q, r = a.lerp(b, u0), a.lerp(b, u1)
            if s < 0:
                q.x, r.x = -q.x, -r.x
            p.rod((q.x, q.y, 0.004 * s), (r.x, r.y, 0.004 * s), 0.006, "steel", seg=3, r=0)
    if grown:
        for i, (x, y, sx, sy) in enumerate(((-0.4, 0.22, 0.34, 0.26), (0.1, 0.42, 0.3, 0.34), (0.5, 0.16, 0.26, 0.2))):
            Puff((x, y, 0), (sx, sy, 0.12), 6, 420 + i, flat=0.0).add(p, 2, "leaf")
    return finish(p, at, None, 50.0)


def fence_wire_b(at):
    """Drahtzaun, halb zugewachsen."""
    return fence_wire(at, "fence_wire_b", True)


def fence_wire_post(at):
    p = lib.Part("fence_wire_post")
    p.cyl((0, 0.44, 0), 0.032, 1.0, "tint", seg=7, r=0)
    return finish(p, at)


# --- Hecken (1,3 m) -------------------------------------------------------------------------

def hedge_tube(p, height, depth, wave, square, seed, ends=True):
    """Heckenstück als Superellipse mit eigenem Buckelmuster (wie build_street.hedge)."""
    rnd = random.Random(seed)
    ph = [rnd.uniform(0, TAU) for _ in range(3)]
    bm = bmesh.new()
    n, rings = 14, []
    for x, k in ((-0.8, 0.0), (-0.76, 0.66), (-0.62, 0.93), (-0.36, 1.0), (-0.12, 0.96), (0.12, 0.97), (0.36, 1.02), (0.62, 0.95), (0.76, 0.66), (0.8, 0.0)):
        if k == 0.0:
            rings.append([bm.verts.new((x, height * 0.5, 0))])
            continue
        ring = []
        for j in range(n):
            a = j * TAU / n
            c, s = math.cos(a), math.sin(a)
            q = (abs(c) ** square + abs(s) ** square) ** (-1 / square)
            b = 1.0 + wave * (math.sin(x * 8.0 + a * 3.0 + ph[0]) * 0.55 + math.cos(x * 5.0 - a * 4.0 + ph[1]) * 0.45)
            ring.append(bm.verts.new((x, max(-0.05, height * 0.5 + height * 0.6 * q * s * (0.55 + 0.45 * k) * b), depth * q * c * (0.45 + 0.55 * k) * b)))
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


def hedge_shade(v):
    return 0.7 + 0.3 * lib.smooth(v.y / 0.85)


def hedge_b(at):
    """Dieselbe Hecke, andere Buckel."""
    p = lib.Part("hedge_b")
    hedge_tube(p, 0.86, 0.44, 0.12, 2.8, 5)
    return finish(p, at, hedge_shade, 180.0)


def hedge_bloom(at):
    """Mit Blüten."""
    p = lib.Part("hedge_bloom")
    hedge_tube(p, 0.84, 0.43, 0.1, 2.8, 8)
    for i, (x, y, z) in enumerate(((-0.45, 0.82, 0.24), (-0.1, 0.62, 0.42), (0.2, 0.9, 0.05), (0.5, 0.7, 0.36), (-0.3, 0.72, -0.38), (0.28, 0.66, -0.42), (0.02, 0.92, -0.18), (0.42, 0.45, 0.43))):
        nature.petals(p, Vector((x, y, z)), 0.075, "white" if i % 3 == 0 else "blossom")
    return finish(p, at, hedge_shade, 180.0)


def hedge_thin(at):
    """Lücke: unten kahl, man sieht die Zweige."""
    p = lib.Part("hedge_thin")
    for x, z in ((-0.5, 0.05), (-0.12, -0.08), (0.2, 0.1), (0.52, -0.04)):
        limb(p, [(x, -0.05, z), (x + 0.06, 0.3, z * 0.5), (x - 0.04, 0.62, 0)], [0.035, 0.028, 0.02], "bark", 4, cap=False)
    for i, (x, y, s) in enumerate(((-0.42, 0.64, 0.36), (0.12, 0.56, 0.3), (0.5, 0.68, 0.32))):
        Puff((x, y, 0.0), (s, s * 0.72, 0.32), 6, 430 + i, flat=0.1).add(p, 2)
    return finish(p, at, hedge_shade, 180.0)


def hedge_cut(at, name="hedge_cut", ball=False):
    """Akkurat geschnitten: gerade Flanken, flache Krone."""
    p = lib.Part(name)
    prof = [(-0.3, -0.05), (0.3, -0.05), (0.33, 0.3), (0.32, 0.78), (0.26, 0.86), (-0.26, 0.86), (-0.32, 0.78), (-0.33, 0.3)]
    bm = lib.prism(prof, lib.Z, lib.Y, lib.X, -0.665, 0.665)
    p.merge(bm, "tint")
    if ball:                                                                  # Formschnitt: eine Kugel obendrauf
        Puff((0, 1.0, 0), (0.26, 0.27, 0.26), 8, 441, bump=0.4, flat=0.0).add(p, 3)
    return finish(p, at, hedge_shade, 40.0)


def hedge_cut_b(at):
    return hedge_cut(at, "hedge_cut_b", True)


# --- Hydranten, Kübel, Platten, Deckel --------------------------------------------------------

def hydrant_low(at):
    """Gedrungene Bauart mit breiter Haube."""
    p = lib.Part("hydrant_low")
    turned(p, [(0.0, 0.2), (0.05, 0.2), (0.06, 0.15), (0.38, 0.15), (0.4, 0.19), (0.45, 0.19), (0.52, 0.15), (0.58, 0.05), (0.64, 0.045), (0.645, 0.0)], "tint", 16)
    for k in range(8):
        d = flat((k + 0.5) * TAU / 8, 0.172)
        p.cyl((d.x, 0.06, d.z), 0.014, 0.025, "steel", seg=5, r=0)
    for s in (-1, 1):
        p.cyl((s * 0.17, 0.27, 0.04), 0.07, 0.08, "white", axis="x", seg=12, r=0.01)
    p.cyl((0, 0.26, 0.17), 0.085, 0.07, "white", axis="z", seg=12, r=0.01)
    p.cyl((0, 0.26, 0.21), 0.026, 0.03, "steel", axis="z", seg=6, r=0)
    p.tube([(-0.19, 0.2, 0.04), (-0.17, 0.12, 0.12), (-0.05, 0.12, 0.19), (0.02, 0.2, 0.2)], 0.008, "steel", seg=4)
    return finish(p, at)


def hydrant_face(at):
    """Von den Kindern der Straße angemalt: sieht aus wie ein Blob."""
    p = lib.Part("hydrant_face")
    turned(p, [(0.0, 0.19), (0.05, 0.19), (0.06, 0.14), (0.44, 0.145), (0.46, 0.17), (0.51, 0.17), (0.62, 0.13), (0.7, 0.05), (0.76, 0.04), (0.77, 0.0)], "tint", 16)
    for s in (-1, 1):
        p.cyl((s * 0.155, 0.34, 0), 0.06, 0.09, "tint", axis="x", seg=10, r=0)
        p.cyl((s * 0.21, 0.34, 0), 0.07, 0.04, "white", axis="x", seg=10, r=0.01)
        disc(p, (s * 0.06, 0.37, 0.133), (s * 0.42, 0, 1), 0.04, "white", 10, 0.006)
        disc(p, (s * 0.056, 0.365, 0.135), (s * 0.4, 0, 1), 0.02, "ink", 8, 0.01)
    for k in range(4):
        a = -0.45 + k * 0.3
        p.box((math.sin(a) * 0.148, 0.27 + 0.018 * abs(k - 1.5), math.cos(a) * 0.148), (0.046, 0.014, 0.008), "ink", r=0, rot=(0, a, 0.2 * (k - 1.5)), seg=1)
    return finish(p, at)


def soil(p, y, r, seg=12):
    disc(p, (0, y, 0), Y, r, "bark", seg)


def planter_round(at):
    """Runder Terrakottakübel mit überhängenden Blüten."""
    p = lib.Part("planter_round")
    turned(p, [(0.0, 0.29), (0.02, 0.31), (0.4, 0.42), (0.41, 0.46), (0.5, 0.47), (0.5, 0.41), (0.44, 0.4)], "blossom", 18)
    soil(p, 0.45, 0.405)
    green = Puff((0, 0.56, 0), (0.44, 0.26, 0.44), 8, 451, flat=0.2).add(p, 3, "leaf")
    for i in range(12):
        d = flat(i * 2.39996) + Y * (0.95 - 0.08 * i)
        nature.petals(p, green.surface(d.normalized()), 0.075, "tint" if i % 4 else "white")
    return finish(p, at, None, 45.0)


def planter_wood(at):
    """Holzkasten mit Ziergräsern."""
    p = lib.Part("planter_wood")
    for s in (-1, 1):
        for k in range(3):
            p.box((s * 0.4, 0.11 + k * 0.165, 0), (0.05, 0.15, 0.84), "wood", r=0.008, seg=1)
            p.box((0, 0.11 + k * 0.165, s * 0.4), (0.75, 0.15, 0.05), "wood", r=0.008, seg=1)
        for t in (-1, 1):
            p.box((s * 0.42, 0.28, t * 0.42), (0.08, 0.56, 0.08), "bark", r=0, seg=1)
    p.box((0, 0.24, 0), (0.76, 0.46, 0.76), "bark", r=0, seg=1)
    rnd = random.Random(9)
    for i in range(20):
        d = flat(i * 2.39996)
        r = 0.05 + 0.014 * i
        blade(p, d * r + Y * 0.44, d * (r + rnd.uniform(0.12, 0.3)) + Y * rnd.uniform(0.85, 1.25), 0.034, "leaf", bend=0.4)
    for a in (0.4, 2.5, 4.6):
        top = flat(a, 0.3) + Y * 1.2
        limb(p, [flat(a, 0.12) + Y * 0.44, top], [0.012, 0.009], "leaf", 3, cap=False)
        limb(p, [top - Y * 0.12, top, top + Y * 0.12], [0.015, 0.05, 0.0], "tint", 5, cap=False)
    return finish(p, at, None, 45.0)


def planter_dry(at):
    """Vergessen worden: vertrocknetes Gestrüpp, Kippen und ein Becher."""
    p = lib.Part("planter_dry")
    bm = bmesh.new()
    rings = [[bm.verts.new((x, y, z)) for x, z in lib.rounded(rect(w, w), r, 2)]
             for y, w, r in ((0.0, 0.8, 0.08), (0.04, 0.86, 0.09), (0.5, 0.98, 0.1), (0.53, 0.94, 0.09), (0.53, 0.82, 0.07), (0.44, 0.8, 0.07))]
    for a, b in zip(rings, rings[1:]):
        for k in range(len(a)):
            j = (k + 1) % len(a)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "concrete")
    soil(p, 0.46, 0.46, 8)
    rnd = random.Random(4)
    for i in range(7):
        d = flat(i * 2.39996)
        mid = d * 0.12 + Y * 0.72
        limb(p, [d * 0.05 + Y * 0.44, mid, d * rnd.uniform(0.22, 0.36) + Y * rnd.uniform(0.85, 1.05)], [0.02, 0.014, 0.004], "bark", 4, cap=False)
        limb(p, [mid, mid + flat(i * 2.39996 + 0.9, 0.16) + Y * 0.1], [0.012, 0.003], "bark", 3, cap=False)
    cup(p, (0.24, 0.51, 0.2), (0.3, 0, 0.5))
    can(p, (-0.24, 0.49, 0.22), "tint", (math.pi / 2, 0.6, 0))
    note(p, (0.0, 0.28, 0.452), 0.2, 0.16, 0.0, 0.1, "pollen")
    return finish(p, at, None, 45.0)


def manhole_grid(at):
    """Gully: rechteckiger Rost."""
    p = lib.Part("manhole_grid")
    p.box((0, 0.004, 0), (0.62, 0.012, 0.44), "dark", r=0, seg=1)
    p.box((0, 0.006, 0), (0.54, 0.012, 0.36), "ink", r=0, seg=1)
    for k in range(7):
        p.box((-0.228 + k * 0.076, 0.009, 0), (0.032, 0.012, 0.36), "steel", r=0, seg=1)
    return finish(p, at)


def manhole_ring(at):
    """Runder Deckel mit Ringen und Griffloch."""
    p = lib.Part("manhole_ring")
    turned(p, [(0.0, 0.38), (0.012, 0.37), (0.012, 0.31), (0.006, 0.31), (0.006, 0.24), (0.012, 0.24), (0.012, 0.16), (0.006, 0.16), (0.006, 0.0)], "dark", 18)
    disc(p, (0, 0.007, 0), Y, 0.1, "steel", 10)
    disc(p, (0.2, 0.0125, 0), Y, 0.028, "ink", 6, 0.001)
    return finish(p, at)


def path_round(at):
    """Trittsteine: ein großer, ein kleiner, unregelmäßig rund."""
    p = lib.Part("path_round")
    for x, z, r, seed in ((-0.2, 0.05, 0.38, 3), (0.34, -0.14, 0.24, 5)):
        rnd = random.Random(seed)
        poly = [(x + math.cos(k * TAU / 9) * r * rnd.uniform(0.86, 1.08), z + math.sin(k * TAU / 9) * r * rnd.uniform(0.82, 1.02)) for k in range(9)]
        plate_flat(p, lib.rounded(poly[::1], 0.05, 2), 0.0, 0.034, 0.012, "concrete")
    return finish(p, at)


def path_crack(at):
    """Gesprungene Platte, aus der Fuge wächst Gras."""
    p = lib.Part("path_crack")
    for poly in ([(-0.6, -0.4), (0.12, -0.4), (-0.02, -0.08), (-0.16, 0.12), (-0.08, 0.4), (-0.6, 0.4)], [(0.15, -0.4), (0.6, -0.4), (0.6, 0.4), (-0.05, 0.4), (-0.12, 0.13), (0.02, -0.07)]):
        plate_flat(p, poly, 0.0, 0.032 if poly[0][0] < 0 else 0.026, 0.01, "concrete")
    for x, z, h in ((-0.08, 0.1, 0.16), (0.02, -0.14, 0.12), (-0.07, 0.3, 0.13)):
        blade(p, (x, 0, z), (x + 0.05, h, z + 0.03), 0.018, "leaf")
        blade(p, (x, 0, z), (x - 0.05, h * 0.8, z - 0.02), 0.018, "leaf")
    return finish(p, at)


# --- Landstraße -----------------------------------------------------------------------------

def delineator_lean(at):
    """Angefahren: steht schief."""
    return lean(base.delineator(at, "delineator_lean"), 11, -6, 8)


def delineator_moss(at):
    """Bemoost, Gras am Fuß."""
    def extra(p):
        lump(p, (0.02, 0.06, 0.0), (0.12, 0.13, 0.11), "leaf", 51)
        lump(p, (-0.01, 0.98, -0.02), (0.062, 0.06, 0.05), "leaf", 52, 1)
        for a, h in ((0.5, 0.36), (2.4, 0.3), (4.2, 0.42)):
            blade(p, flat(a, 0.07) - Y * 0.03, flat(a, 0.17) + Y * h, 0.022, "leaf")
    return base.delineator(at, "delineator_moss", extra)


def delineator_sticker(at):
    """Mit Aufkleber und angelehntem Pfandgut."""
    def extra(p):
        note(p, (0.0, 0.5, 0.049), 0.075, 0.09, 0.0, 0.15, "pollen")
        can(p, (0.13, 0.055, 0.05), "red")
    return base.delineator(at, "delineator_sticker", extra)


def guardrail_dent(at):
    """Leitplanke mit Beule und Lackspuren."""
    p = lib.Part("guardrail_dent")
    prof = [(-0.02, 0.44), (0.015, 0.46), (0.055, 0.5), (0.055, 0.54), (0.01, 0.585), (0.01, 0.615), (0.055, 0.66), (0.055, 0.7), (0.015, 0.74), (-0.02, 0.76), (-0.04, 0.755), (-0.04, 0.445)]
    bm = bmesh.new()
    rings = []
    for x in (-2.0, -0.9, -0.45, 0.0, 0.45, 0.9, 2.0):
        k = max(0.0, 1.0 - abs(x - 0.1) / 0.95) ** 1.3
        rings.append([bm.verts.new((x, y - 0.05 * k + (y - 0.6) * -0.35 * k, z - 0.17 * k)) for z, y in prof])
    for a, b in zip(rings, rings[1:]):
        for k in range(len(a)):
            j = (k + 1) % len(a)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "steel")
    for x, rot in ((-1.0, 0.0), (1.0, 0.0)):
        p.box((x, 0.3, -0.1), (0.09, 0.9, 0.06), "pole", r=0, rot=(rot, 0, 0), seg=1)
        p.box((x, 0.6, -0.055), (0.11, 0.2, 0.05), "pole", r=0, seg=1)
    for x, y, w in ((-0.32, 0.655, 0.34), (0.42, 0.52, 0.28)):
        p.box((x, y, -0.03 if x < 0 else -0.055), (w, 0.018, 0.02), "red", r=0, rot=(0, 0.33 if x < 0 else -0.4, 0.06), seg=1)
    return finish(p, at, None, 50.0)


def guardrail_grown(at):
    """Leitplanke, an der Brombeeren hochwachsen."""
    def extra(p):
        for i, (x, y, sx, sy) in enumerate(((-1.35, 0.25, 0.42, 0.3), (-0.85, 0.42, 0.34, 0.34), (-0.4, 0.16, 0.3, 0.2), (1.5, 0.2, 0.34, 0.24))):
            Puff((x, y, -0.02), (sx, sy, 0.16), 6, 460 + i, flat=0.0).add(p, 2, "leaf")
    return base.guardrail(at, "guardrail_grown", extra)


GROUPS = {
    "laternen": ([lamp_old, lamp_modern, lamp_work, lamp_note, lamp_basket], 1.7),
    "baenke": ([bench_stone, bench_modern, bench_log, bench_worn], 2.0),
    "tonnen": ([litter_full, litter_post, litter_square, bin_full, bin_sticker, bin_round], 0.95),
    "post": ([mailbox_house, mailbox_brick, mailbox_tower, mailbox_dented], 0.65),
    "zaun": ([fence_gap, fence_ivy, fence_board, fence_board_b], 2.3),
    "zaun2": ([fence_rail, fence_rail_b, fence_wire, fence_wire_b, fence_board_post, fence_rail_post, fence_wire_post], 2.2),
    "hecken": ([hedge_b, hedge_bloom, hedge_thin, hedge_cut, hedge_cut_b], 1.7),
    "kuebel": ([planter_round, planter_wood, planter_dry, hydrant_low, hydrant_face], 1.3),
    "platten": ([manhole_grid, manhole_ring, path_round, path_crack], 1.4),
    "land": ([delineator_lean, delineator_moss, delineator_sticker], 0.6),
    "planken": ([guardrail_dent, guardrail_grown], 4.4),
}
