"""Varianten für Industrie, Hafen und Gärten: dieselben Dinge in anderem Zustand oder anderer Ausführung.

Ergebnis: assets/models/variants_props.glb (Materialien swf_… wie industry_decor.glb und homes_decor.glb, „tint“
nimmt die Farbe des Stücks). Vorn ist -Z, Ursprung auf dem Boden. Eine Variante bleibt in der Grundfläche ihres
Vorbilds (IndustryPlan.SIZES, GardenPlan.SIZE), denn Platz und Kollision gehören dem Vorbild. Welche Variante wo
steht, regeln die Einträge in data/variants/.

    blender -b --factory-startup -P tools/blender/build_variants_props.py [-- --preview <ordner> [--only <name,name>]]
"""

import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import tech_parts as tech
import yard_parts as yard
import build_industry_decor as yardware
import homes_garden as garden
from build_industry_decor import at
from homes_parts import LEAF, LEAF_DARK, SOIL, bloom, board, curve, deck, leaf, pole, puff, rosette, stone
from tech_parts import Model, circle, rect


def dent(p, c, radius, push):
    """Beule: Ecken im Umkreis verschieben, in der Mitte am weitesten."""
    c, push = Vector(c), Vector(push)
    for v in p.bm.verts:
        d = (v.co - c).length / radius
        if d < 1.0:
            v.co += push * (1.0 - d * d)


def tip(p, xf):
    """Alles bisher Gebaute kippen oder versetzen."""
    for v in p.bm.verts:
        v.co = xf @ v.co


# --- Fässer, Paletten, Trommeln -------------------------------------------------------------------

def drum_dent():
    """Verbeult und rostig, der Aufkleber hängt noch."""
    p = Model("drum_dent")
    yardware.drum_shape(p)
    dent(p, (0.27, 0.62, -0.12), 0.34, (-0.10, 0.0, 0.05))
    dent(p, (-0.24, 0.28, -0.18), 0.26, (0.06, 0.0, 0.05))
    rnd = random.Random(2)
    for a, y, w, h in ((0.9, 0.76, 0.06, 0.07), (1.35, 0.72, 0.035, 0.11), (3.6, 0.10, 0.075, 0.055), (4.3, 0.76, 0.05, 0.08), (5.4, 0.12, 0.09, 0.07)):   # Rostflecken
        with p.placed(at(math.cos(a) * 0.2875, y, math.sin(a) * 0.2875, -a - math.pi / 2)) as q:
            blot = [(math.cos(t) * w * rnd.uniform(0.7, 1.1), math.sin(t) * h * rnd.uniform(0.7, 1.1)) for t in (math.tau * k / 9 for k in range(9))]
            q.plate(blot, "ind_rust", -0.004, 0.003)
    p.build()


def drum_open():
    """Ohne Deckel: Regenwasser, zwei Blätter und ein ertrunkener Lüfter."""
    p = Model("drum_open")
    r = 0.285
    prof = [(0.0, 0.0), (0.0, r + 0.008), (0.022, r + 0.008), (0.028, r)]
    for y in (0.29, 0.58):
        prof += [(y - 0.022, r), (y, r + 0.012), (y + 0.022, r)]
    prof += [(0.848, r), (0.854, r + 0.008), (0.876, r + 0.008), (0.876, r - 0.012), (0.74, r - 0.014)]
    p.turned(prof, "tint", axis="y", seg=20)
    p.cyl((0, 0.735, 0), r - 0.013, 0.02, "home_water", seg=20, r=0.0)
    for x, z, a in ((0.1, 0.12, 0.4), (-0.13, 0.06, 2.0)):
        leaf(p, (x, 0.748, z), (x + math.cos(a) * 0.09, 0.75, z + math.sin(a) * 0.09), 0.05, "ind_rope", 0.05)
    with p.placed(at(-0.02, 0.76, -0.1, 0.4, 0.35, 0.2)) as q:
        q.box((0, 0, 0), (0.16, 0.03, 0.16), "ink", 0.0)
        q.cyl((0, 0.017, 0), 0.066, 0.006, "steel", seg=12, r=0.0)
        q.cyl((0, 0.021, 0), 0.026, 0.008, "ink", seg=8, r=0.0)
    p.turned([(0.40, r + 0.001), (0.40, r + 0.004), (0.52, r + 0.004), (0.52, r + 0.001)], "white", axis="y", seg=20)
    p.build()


def drum_tap():
    """Mit Handpumpe, Ölspur und Lappen."""
    p = Model("drum_tap")
    yardware.drum_shape(p)
    p.rod((0.12, 0.86, 0.02), (0.12, 1.04, 0.02), 0.022, "steel", seg=8, r=0.0)
    p.tube([(0.12, 1.02, 0.02), (0.12, 1.07, -0.04), (0.10, 1.05, -0.16), (0.09, 0.96, -0.20)], 0.015, "steel", seg=6)
    p.tube([(0.12, 1.04, 0.02), (0.06, 1.10, 0.10), (-0.04, 1.10, 0.16)], 0.010, "ind_red", seg=5)
    with p.placed(at(-0.16, 0.885, 0.06, 0.5)) as q:                            # Lappen über der Kante
        q.box((0, 0, 0), (0.16, 0.010, 0.20), "home_sky", 0.0)
        q.box((-0.078, -0.07, 0.0), (0.010, 0.14, 0.18), "home_sky", 0.0, rot=(0, 0, 0.12))
    for a, w, h in ((-1.75, 0.03, 0.34), (-1.62, 0.02, 0.22), (-1.9, 0.02, 0.18)):
        with p.placed(at(math.cos(a) * 0.288, 0.86 - h / 2, math.sin(a) * 0.288, -a - math.pi / 2)) as q:
            q.box((0, 0, 0), (w, h, 0.006), "ink", 0.0)
    p.build()


def pallet_low():
    """Nur drei Paletten, die obere mit Loch; daneben gelehnte Bretter."""
    rng = random.Random(5)
    p = Model("pallet_low")
    for k in range(3):
        yard.pallet(p, k * 0.146, 0.0, rng.uniform(-0.05, 0.05), (rng.uniform(-0.03, 0.03), rng.uniform(-0.025, 0.025)))
    for k, (x, a, m) in enumerate(((-0.30, 0.08, "wood"), (-0.12, -0.05, "bark"), (0.22, 0.12, "wood"))):
        with p.placed(at(x, 0.448 + 0.012 * k, 0.02 * k, a + 1.2 * (k == 2))) as q:
            q.box((0, 0, 0), (0.10, 0.022, 0.78), m, 0.0)
    p.box((0.42, 0.50, -0.10), (0.24, 0.10, 0.18), "home_timber", 0.0, rot=(0, 0.3, 0))
    p.cyl((0.42, 0.59, -0.10), 0.036, 0.085, "white", seg=10, r=0.0)
    p.build()


def pallet_mixed():
    """Tauschpaletten: blaue und rote dazwischen, wilder gestapelt."""
    rng = random.Random(9)
    p = Model("pallet_mixed")
    for k in range(6):
        mats = {1: ("ind_blue", "ind_blue"), 4: ("ind_red", "ind_red")}.get(k, ("wood", "bark"))
        yard.pallet(p, k * 0.146, 0.0, rng.uniform(-0.09, 0.09), (rng.uniform(-0.04, 0.04), rng.uniform(-0.03, 0.03)), mats=mats)
    p.build()


def pallet_wrapped():
    """Vier Paletten mit einer Lage Kartons, von Folie gehalten."""
    rng = random.Random(12)
    p = Model("pallet_wrapped")
    for k in range(2):
        yard.pallet(p, k * 0.146, 0.0, rng.uniform(-0.03, 0.03), (0, 0))
    for i in range(3):
        for j in range(2):
            h = 0.30 + 0.06 * ((i + j) % 2)
            x, z = -0.38 + i * 0.38, -0.19 + j * 0.38
            p.box((x, 0.30 + h / 2, z), (0.36, h, 0.36), "ind_rope" if (i + 2 * j) % 3 else "home_timber", 0.0, rot=(0, rng.uniform(-0.04, 0.04), 0))
            p.box((x, 0.301 + h, z), (0.06, 0.004, 0.36), "tape", 0.0)
    p.box((0.05, 0.80, 0.0), (0.42, 0.24, 0.30), "tint", 0.0, rot=(0, 0.25, 0))
    for s in (-1, 1):
        p.box((0, 0.42, s * 0.385), (1.16, 0.10, 0.006), "ind_film", 0.0)
        p.box((s * 0.578, 0.42, 0), (0.006, 0.10, 0.77), "ind_film", 0.0)
    p.build()


def drum_flanges(p):
    r = 0.65
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.36, s * 0.42))
        p.turned([(x0, 0.0), (x0, r - 0.006), (x0 + 0.006, r), (x1 - 0.006, r), (x1, r - 0.006), (x1, 0.0)], "wood", (0, r, 0), "x", 22)
        with p.on("+x" if s > 0 else "-x", (s * 0.4205, r, 0)) as q:
            for k in range(-3, 4):
                y = k * 0.165 + 0.02
                q.quads([(0, y, (math.sqrt(max(r * r - y * y, 0)) - 0.03) * 2, 0.012)], "bark", 0.0006)
            q.cyl((0, 0, 0.006), 0.115, 0.016, "steel", "z", seg=12, r=0.0)
            for k in range(5):
                t = math.tau * k / 5 + 0.3
                q.cyl((math.cos(t) * 0.30, math.sin(t) * 0.30, 0.006), 0.026, 0.018, "steel", "z", seg=6, r=0.0)


def cable_drum_empty():
    """Abgewickelt: blanker Holzkern, ein Rest Kabel baumelt."""
    p = Model("cable_drum_empty")
    drum_flanges(p)
    p.turned([(-0.362, 0.0), (-0.362, 0.26), (0.362, 0.26), (0.362, 0.0)], "bark", (0, 0.65, 0), "x", 14)
    for k in range(7):
        a = math.tau * k / 7
        with p.placed(at(0, 0.65 + math.sin(a) * 0.262, math.cos(a) * 0.262, 0, -a)) as q:
            q.box((0, 0, 0), (0.70, 0.17, 0.016), "wood", 0.0)
    p.tube(curve([(0.10, 0.93, 0.0), (0.12, 0.90, -0.20), (0.05, 0.70, -0.32), (0.08, 0.40, -0.30), (0.14, 0.05, -0.46), (0.02, 0.036, -0.58)], 3), 0.030, "tint", seg=7)
    p.tube([(0.02, 0.036, -0.575), (0.015, 0.037, -0.63)], 0.012, "ind_orange", seg=5)
    p.build()


def cable_drum_half():
    """Halb voll, mit Warnband umwickelt und beschriftet."""
    p = Model("cable_drum_half")
    drum_flanges(p)
    wind = [(-0.362, 0.0)]
    for k in range(9):
        x, w = -0.36 + 0.72 * k / 9, 0.72 / 9
        wind += [(x + 0.002, 0.36), (x + w * 0.28, 0.39), (x + w * 0.72, 0.39)]
    p.turned(wind + [(0.360, 0.36), (0.362, 0.0)], "tint", (0, 0.65, 0), "x", 16)
    p.turned([(-0.05, 0.394), (-0.05, 0.402), (0.05, 0.402), (0.05, 0.394)], "ind_yellow", (0, 0.65, 0), "x", 16)
    for k in range(3):                                                         # Latten halten das Kabel fest
        a = 0.5 + k * math.tau / 3
        with p.placed(at(0, 0.65 + math.sin(a) * 0.62, math.cos(a) * 0.62, 0, -a)) as q:
            q.box((0, 0, 0), (0.86, 0.12, 0.022), "wood", 0.0)
    p.build()


# --- Kisten, Boxen, Reifen ------------------------------------------------------------------------

def crate_shell(p, w=1.20, h=0.80, d=0.90, board_mat="wood", missing=()):
    for x in (-0.45, 0.0, 0.45):
        p.box((x, 0.045, 0), (0.10, 0.09, d), "bark", 0.0)
    y0 = 0.09
    for k in range(4):
        y = y0 + h * (k + 0.5) / 4
        for s in (-1, 1):
            if (k, s) not in missing:
                p.box((0, y, s * (d / 2 - 0.015)), (w - 0.02, h / 4 - 0.014, 0.024), board_mat, 0.0)
            p.box((s * (w / 2 - 0.015), y, 0), (0.024, h / 4 - 0.014, d - 0.02), board_mat, 0.0)
    for s in (-1, 1):
        for x in (-w / 2 + 0.06, w / 2 - 0.06):
            p.box((x, y0 + h / 2, s * (d / 2 + 0.012)), (0.10, h, 0.026), "wood", 0.0)


def crate_open():
    """Aufgebrochen: Holzwolle, eine Grafikkarte und der Deckel lehnt daran."""
    p = Model("crate_open")
    crate_shell(p)
    p.box((0, 0.45, 0), (1.14, 0.66, 0.84), "bark", 0.0)
    rng = random.Random(4)
    for k in range(9):
        puff(p, (-0.38 + (k % 3) * 0.38 + rng.uniform(-0.03, 0.03), 0.77 + rng.uniform(0, 0.04), -0.24 + (k // 3) * 0.24), 0.175, "ind_rope" if k % 2 else "home_sand", 1, 0.42, 0.2, k)
    with p.placed(at(0.18, 0.93, -0.05, 0.5, -0.35, 0.15)) as q:
        q.box((0, 0, 0), (0.46, 0.07, 0.19), "ink", 0.0)
        for s in (-1, 1):
            q.cyl((s * 0.11, 0.037, 0), 0.075, 0.008, "steel", seg=12, r=0.0)
            q.cyl((s * 0.11, 0.042, 0), 0.026, 0.008, "led", seg=8, r=0.0)
    with p.placed(at(0, 0.44, -0.515, 0, 0.12)) as q:                            # Deckel
        for k in range(5):
            q.box((-0.46 + k * 0.23, 0, 0), (0.215, 0.86, 0.022), "wood", 0.0)
        for y in (-0.3, 0.3):
            q.box((0, y, -0.02), (1.1, 0.09, 0.022), "bark", 0.0)
    p.build()


def crate_painted():
    """Olivgrün oder rot gestrichen, Kufen und Stahlecken, FRAGILE steht drauf."""
    p = Model("crate_painted")
    crate_shell(p, board_mat="tint")
    p.box((0, 0.49, 0), (1.15, 0.78, 0.85), "bark", 0.0)
    for k in range(5):
        p.box((0, 0.888, -0.45 + 0.18 * (k + 0.5)), (1.2, 0.026, 0.166), "tint", 0.0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for y in (0.14, 0.84):
                p.box((sx * 0.565, y, sz * 0.470), (0.13, 0.13, 0.016), "ind_zinc", 0.0)
    with p.on("-z", (-0.12, 0.52, -0.4605)) as q:
        tech.icon_fragile(q, -0.12, 0, 0.26)
        tech.icon_keep_dry(q, 0.20, 0, 0.26)
    p.build()


def mesh_box_parcels():
    """Gitterbox mit Retouren."""
    yardware.mesh_box("mesh_box_parcels", False, fill_parcels)


def fill_parcels(p):
    rng = random.Random(6)
    for k in range(11):
        layer = k // 4
        x, z = -0.40 + (k % 4) * 0.27 + rng.uniform(-0.03, 0.03), rng.uniform(-0.2, 0.2)
        with p.placed(at(x, 0.30 + layer * 0.24, z, rng.uniform(-0.6, 0.6), rng.uniform(-0.12, 0.12), rng.uniform(-0.15, 0.15))) as q:
            s = (rng.uniform(0.22, 0.30), rng.uniform(0.16, 0.24), rng.uniform(0.24, 0.36))
            q.box((0, 0, 0), s, ("ind_rope", "home_timber", "home_sand", "tint")[k % 4], 0.0)
            q.box((0, s[1] / 2 + 0.001, 0), (0.045, 0.003, s[2]), "tape", 0.0)


def tires_mixed():
    """Zwei liegen, einer lehnt."""
    p = Model("tires_mixed")
    prof = [(0.03, 0.185), (0.0, 0.215), (0.0, 0.300), (0.040, 0.332), (0.165, 0.332), (0.205, 0.300), (0.205, 0.215), (0.175, 0.185)]
    for k, m in enumerate((at(0.01, 0.0, 0.04), at(-0.03, 0.205, 0.02, 0.6), at(0.02, 0.66, -0.17, 0.2, 1.22))):
        with p.placed(m) as q:
            q.turned(prof, "ink", axis="y", seg=18)
            q.torus((0, 0.205, 0), 0.262, 0.006, "dark", axis="y", seg=18, sides=3)
    for a in (0.3, 2.0, 3.7, 5.2):                                              # Gras wächst aus der Mitte
        leaf(p, (0, 0.2, 0), (math.cos(a) * 0.14, 0.52, math.sin(a) * 0.14), 0.05, LEAF, 0.1)
    p.build()


# --- Baustelle --------------------------------------------------------------------------------------

def cone_bent():
    """Überfahren und wieder aufgestellt."""
    p = Model("cone_bent")
    yardware.cone_shape(p)
    for v in p.bm.verts:
        k = max(0.0, (v.co.y - 0.16) / 0.34)
        v.co.x += 0.13 * k * k + 0.02 * k
        v.co.y -= 0.12 * k * k
    p.build()


def cone_fallen():
    """Liegt auf der Seite."""
    p = Model("cone_fallen")
    yardware.cone_shape(p)
    tip(p, at(0.0, 0.145, -0.243, 0.0, math.pi / 2 - 0.10))
    p.build()


def cone_tall():
    """Hoher Leitzylinder mit drei Streifen."""
    p = Model("cone_tall")
    p.turned([(0.0, 0.0), (0.0, 0.15), (0.035, 0.145), (0.055, 0.06)], "ink", axis="y", seg=14)
    for y0, y1, mat in ((0.055, 0.24, "ind_orange"), (0.24, 0.31, "white"), (0.31, 0.40, "ind_orange"), (0.40, 0.47, "white"), (0.47, 0.60, "ind_orange")):
        p.turned([(y0, 0.0), (y0, 0.052), (y1, 0.050), (y1, 0.0)], mat, axis="y", seg=14)
    p.torus((0, 0.625, 0), 0.03, 0.011, "ind_orange", "z", 10, 5)
    p.build()


def barrier_block():
    """Wassergefüllte Kunststoffschranke in Rot und Weiß."""
    p = Model("barrier_block")
    poly = [(-0.24, 0.0), (0.24, 0.0), (0.24, 0.16), (0.10, 0.36), (0.075, 0.80), (-0.075, 0.80), (-0.10, 0.36), (-0.24, 0.16)]
    for s, mat in ((-1, "ind_red"), (1, "white")):
        ob = tech.slab(poly, mat, lib.Z, lib.Y, lib.X, s * 0.5 - 0.485, s * 0.5 + 0.485)
        tech.soften(ob, 0.02, 1)
        p.skin([ob])
        for x in (-0.22, 0.22):
            p.box((s * 0.5 + x, 0.10, 0), (0.18, 0.09, 0.485), "ink", 0.0)
        p.cyl((s * 0.5, 0.81, 0), 0.05, 0.03, "ink", seg=10, r=0.0)
    p.cyl((0, 0.45, 0), 0.03, 0.75, "ind_zinc", seg=8, r=0.0)
    p.box((-0.45, 0.60, -0.095), (0.30, 0.16, 0.006), "white", 0.0, rot=(-0.05, 0, 0.06))
    p.box((-0.45, 0.60, -0.099), (0.24, 0.03, 0.006), "ink", 0.0, rot=(-0.05, 0, 0.06))
    p.build()


def barrier_tape():
    """Zwei Pfosten mit durchhängendem Flatterband, dazwischen eine Palette als Platzhalter."""
    p = Model("barrier_tape")
    for s in (-1, 1):
        p.turned([(0.0, 0.0), (0.0, 0.20), (0.05, 0.19), (0.07, 0.05)], "concrete", (s * 0.85, 0, 0), "y", 12)
        p.rod((s * 0.85, 0.05, 0), (s * 0.85, 0.98, 0), 0.024, "ind_red", seg=8, r=0.0)
        p.cyl((s * 0.85, 0.80, 0), 0.026, 0.10, "white", seg=8, r=0.0)
    for y, sag, n in ((0.90, 0.16, 12), (0.52, 0.10, 12)):
        for k in range(n):
            u0, u1 = k / n, (k + 1) / n
            a = Vector((-0.85 + 1.7 * u0, y - sag * 4 * u0 * (1 - u0), 0))
            b = Vector((-0.85 + 1.7 * u1, y - sag * 4 * u1 * (1 - u1), 0))
            c, d = (a + b) / 2, b - a
            p.box(c, (d.length, 0.07, 0.006), "ind_red" if k % 2 else "white", 0.0, rot=(0.12 * math.sin(k), 0, math.atan2(d.y, d.x)))
    p.build()


# --- Kai --------------------------------------------------------------------------------------------

def bollard_rust():
    """Alter Poller: Rost am Fuß, oben zeugt etwas von Möwen."""
    p = Model("bollard_rust")
    yardware.bollard_shape(p)
    p.turned([(0.031, 0.302), (0.031, 0.306), (0.08, 0.276), (0.125, 0.268), (0.125, 0.262)], "ind_rust", axis="y", seg=20)
    for a, w, h in ((0.6, 0.10, 0.16), (2.4, 0.07, 0.24), (4.4, 0.12, 0.12)):
        with p.placed(at(math.cos(a) * 0.262, 0.36, math.sin(a) * 0.262, -a - math.pi / 2)) as q:
            q.box((0, -h / 2 + 0.03, 0), (w, h, 0.012), "ind_rust", 0.0)
    for x, z, r in ((0.10, -0.06, 0.055), (-0.08, 0.09, 0.04), (0.02, 0.15, 0.03)):
        p.cyl((x, 0.582, z), r, 0.008, "white", seg=9, r=0.0)
    with p.placed(at(0.0, 0.50, -0.348, 0, 0.0)) as q:
        q.box((0.05, 0, 0), (0.035, 0.12, 0.008), "white", 0.0)
    p.build()


def gull_fries():
    """Hat endlich eine Pommes."""
    p = Model("gull_fries")
    yardware.gull_shape(p)
    p.box((0.012, 0.288, -0.250), (0.115, 0.013, 0.013), "ind_yellow", 0.0, rot=(0, 0.15, 0.12))
    p.box((-0.10, 0.007, -0.16), (0.075, 0.012, 0.012), "ind_yellow", 0.0, rot=(0, 0.7, 0))
    p.build()


def gull_sit():
    """Sitzt aufgeplustert."""
    p = Model("gull_sit")
    yardware.gull_shape(p, False)
    for v in p.bm.verts:
        v.co.y -= 0.105
        if v.co.y < 0.16:
            v.co.x *= 1.16
            v.co.y = max(v.co.y, 0.004)
        else:
            v.co.y -= 0.05 * min(1.0, (v.co.y - 0.16) / 0.06)
    p.build()


def gull_peck():
    """Pickt am Boden: Körper nach vorn gekippt."""
    p = Model("gull_peck")
    yardware.gull_shape(p, False)
    tip(p, Matrix.Translation((0, 0.17, 0)) @ Matrix.Rotation(-0.80, 4, "X") @ Matrix.Translation((0, -0.18, 0)))
    for s in (-1, 1):
        p.rod((s * 0.030, 0.0, -0.010), (s * 0.030, 0.140, 0.0), 0.0065, "ind_orange", seg=5, r=0.0)
        p.box((s * 0.030, 0.005, -0.030), (0.040, 0.010, 0.055), "ind_orange", 0.0)
    p.build()


# --- Gärten -----------------------------------------------------------------------------------------

def gnome_arm(p, s, elbow, hand):
    p.tube([(s * 0.085, 0.215, 0.0), elbow, hand], 0.028, "home_blue", seg=8)
    puff(p, hand, 0.027, "home_skin", 2, 1.0)


def gnome_fish():
    """Angelt: Rute, Schnur und ein Stiefel als Beute."""
    p = Model("gnome_fish")
    garden.gnome_body(p)
    gnome_arm(p, -1, (-0.135, 0.18, -0.03), (-0.075, 0.175, -0.115))
    gnome_arm(p, 1, (0.135, 0.18, -0.03), (0.055, 0.195, -0.125))
    p.tube([(0.10, 0.13, -0.08), (-0.02, 0.21, -0.125), (-0.12, 0.40, -0.13), (-0.155, 0.50, -0.13)], 0.007, "wood", seg=5)
    p.rod((-0.155, 0.50, -0.13), (-0.155, 0.13, -0.13), 0.0022, "white", seg=3, r=0.0)
    p.box((-0.155, 0.095, -0.13), (0.030, 0.07, 0.034), "home_timber", 0.008, seg=1)
    p.box((-0.155, 0.068, -0.112), (0.030, 0.024, 0.054), "home_timber", 0.008, seg=1)
    p.build(40)


def gnome_shades():
    """Mit Sonnenbrille und verschränkten Armen: der Türsteher."""
    p = Model("gnome_shades")
    garden.gnome_body(p)
    for s in (-1, 1):
        p.tube([(s * 0.085, 0.215, 0.0), (s * 0.140, 0.165, -0.05), (-s * 0.055, 0.170 + 0.012 * s, -0.135 - 0.012 * s)], 0.028, "home_blue", seg=8)
        puff(p, (-s * 0.075, 0.172 + 0.012 * s, -0.128 - 0.012 * s), 0.025, "home_skin", 2, 0.9)
        p.box((s * 0.033, 0.318, -0.079), (0.050, 0.030, 0.012), "ink", 0.006, seg=1)
        p.box((s * 0.068, 0.322, -0.040), (0.008, 0.010, 0.075), "ink", 0.0)
    p.box((0, 0.325, -0.080), (0.03, 0.008, 0.008), "ink", 0.0)
    p.build(40)


def gnome_nap():
    """Schläft im Sitzen, die Mütze im Gesicht, neben sich ein Krug."""
    p = Model("gnome_nap")
    garden.gnome_body(p, True)
    for s in (-1, 1):
        p.tube([(s * 0.085, 0.155, 0.0), (s * 0.120, 0.105, -0.04), (s * 0.035, 0.092, -0.100)], 0.027, "home_blue", seg=8)
        puff(p, (s * 0.030, 0.092, -0.105), 0.025, "home_skin", 2, 0.9)
        puff(p, (s * 0.031, 0.258, -0.0700), 0.0165, "home_skin", 2, 1.0)                 # Lid zu
        p.box((s * 0.031, 0.253, -0.0865), (0.022, 0.004, 0.004), "ink", 0.0, rot=(0, 0, s * 0.15))
    for v in p.bm.verts:                                                        # Kopf sinkt nach vorn
        k = max(0.0, (v.co.y - 0.19) / 0.28)
        v.co.z -= 0.10 * k * k
        v.co.y -= 0.045 * k * k
    p.turned([(0.0, 0.0), (0.0, 0.030), (0.065, 0.032), (0.065, 0.026), (0.05, 0.0)], "home_sun", (0.135, 0, -0.07), "y", 10)
    p.turned([(0.052, 0.0), (0.066, 0.030), (0.082, 0.024), (0.088, 0.0)], "white", (0.135, 0, -0.07), "y", 10)
    p.torus((0.135, 0.034, -0.107), 0.016, 0.005, "home_sun", "x", 8, 4)
    p.build(40)


def flamingo_body(p, neck, head, beak, eye):
    for s in (-1, 1):
        pole(p, (s * 0.025, 0.0, 0.05), (s * 0.03, 0.50, 0.02), 0.0075, "ink", 5)
    p.loft([[(math.cos(a) * w, y + math.sin(a) * h, z) for a in (math.tau * k / 10 for k in range(10))] for z, w, y, h in
            ((-0.17, 0.018, 0.60, 0.020), (-0.13, 0.065, 0.585, 0.065), (-0.03, 0.098, 0.565, 0.095), (0.08, 0.085, 0.575, 0.075), (0.18, 0.045, 0.61, 0.038), (0.25, 0.010, 0.645, 0.010))], "home_pink")
    for s in (-1, 1):
        p.loft([[(s * (0.078 + 0.030 * math.sin(math.pi * t) + math.cos(a) * 0.022 * w), 0.60 - 0.02 * t + math.sin(a) * 0.062 * w - 0.03 * math.sin(math.pi * t), -0.09 + 0.33 * t) for a in (math.tau * k / 8 for k in range(8))]
                for t, w in ((0.0, 0.25), (0.15, 0.85), (0.4, 1.0), (0.7, 0.72), (1.0, 0.12))], "home_rose")
    p.tube(curve(neck, 3), 0.027, "home_pink", seg=8)
    puff(p, head, 0.040, "home_pink", 2, 0.95)
    p.tube(beak[:3], 0.021, "white", seg=6)
    p.tube(beak[2:], 0.016, "ink", seg=6)
    for s in (-1, 1):
        puff(p, (s * eye[0], eye[1], eye[2]), 0.008, "ink", 1, 1.0)


def flamingo_peck():
    """Kopf unten im Rasen."""
    p = Model("flamingo_peck")
    flamingo_body(p, [(0, 0.61, -0.12), (0, 0.66, -0.18), (0, 0.58, -0.235), (0, 0.40, -0.215), (0, 0.24, -0.175), (0, 0.16, -0.19)], (0, 0.145, -0.195),
                  [(0, 0.135, -0.205), (0, 0.095, -0.222), (0, 0.055, -0.212), (0, 0.035, -0.200)], (0.034, 0.150, -0.215))
    p.build(40)


def flamingo_tie():
    """Für besondere Anlässe: Fliege und Zylinder."""
    p = Model("flamingo_tie")
    flamingo_body(p, [(0, 0.61, -0.13), (0, 0.70, -0.21), (0, 0.80, -0.17), (0, 0.87, -0.09), (0, 0.93, -0.11), (0, 0.925, -0.18)], (0, 0.918, -0.185),
                  [(0, 0.912, -0.205), (0, 0.900, -0.250), (0, 0.870, -0.268), (0, 0.852, -0.266)], (0.034, 0.930, -0.200))
    for s in (-1, 1):
        p.loft([[(s * x, 0.755 + y, -0.222 + z) for y, z in ((-h, -0.012), (h, -0.012), (h, 0.012), (-h, 0.012))] for x, h in ((0.008, 0.012), (0.055, 0.034))], "ink")
    p.box((0, 0.755, -0.224), (0.022, 0.026, 0.030), "home_red", 0.0)
    with p.placed(at(0.012, 0.950, -0.165, 0, 0.12, -0.2)) as q:
        q.turned([(0.0, 0.0), (0.0, 0.060), (0.008, 0.060), (0.008, 0.036), (0.075, 0.040), (0.078, 0.0)], "ink", axis="y", seg=14)
        q.turned([(0.010, 0.0365), (0.010, 0.0385), (0.024, 0.0390), (0.024, 0.0370)], "home_red", axis="y", seg=14)
    p.build(40)


def box_trough(p, mat="home_timber", rim="wood"):
    p.box((0, -0.10, -0.125), (1.20, 0.19, 0.21), mat, 0.018, seg=1)
    p.box((0, -0.018, -0.125), (1.24, 0.035, 0.24), rim, 0.008, seg=1)


def flower_box_hang():
    """Hängegeranien: Die Blüten fallen über die Kante."""
    p = Model("flower_box_hang")
    box_trough(p, "home_terra", "home_terra")
    for k in range(7):
        x = -0.50 + k * 0.167
        puff(p, (x, 0.04, -0.13), 0.10, LEAF_DARK if k % 2 else LEAF, 2, 0.75, 0.12, k)
        drop = 0.16 + 0.11 * ((k * 3) % 4) / 3
        puff(p, (x + 0.02, -drop * 0.55, -0.235), 0.075, LEAF if k % 2 else LEAF_DARK, 1, 1.3, 0.1, k + 9)
        for j in range(4):
            t = j / 3
            bloom(p, (x + 0.05 * math.sin(j * 2.2 + k), 0.09 - t * (drop + 0.08), -0.20 - 0.11 * min(1.0, t * 1.6)), 0.046, "tint" if (j + k) % 4 else "tint_light", "home_sun", 5, (0.2 * math.sin(j + k), 0.7 - t * 0.6, -1), False)
    p.build(42)


def flower_box_herbs():
    """Kräuter mit Schildchen; die Petersilie hat gewonnen."""
    p = Model("flower_box_herbs")
    box_trough(p, "ind_zinc", "ind_zinc")
    p.box((0, -0.005, -0.125), (1.12, 0.03, 0.16), SOIL, 0.0)
    for k, x in enumerate((-0.44, -0.15, 0.14, 0.43)):
        if k == 0:                                                             # Schnittlauch
            for j in range(9):
                a = j * 2.4
                pole(p, (x + math.cos(a) * 0.03, 0.0, -0.125 + math.sin(a) * 0.03), (x + math.cos(a) * 0.08, 0.20 + 0.02 * (j % 3), -0.125 + math.sin(a) * 0.07), 0.006, LEAF, 3)
                if j % 3 == 0:
                    puff(p, (x + math.cos(a) * 0.08, 0.215 + 0.02 * (j % 3), -0.125 + math.sin(a) * 0.07), 0.022, "tint", 1, 1.0)
        elif k == 1:
            puff(p, (x, 0.08, -0.125), 0.135, "home_salad", 2, 0.95, 0.2, 5)
            puff(p, (x + 0.1, 0.02, -0.17), 0.075, "home_salad", 1, 0.95, 0.2, 6)
        elif k == 2:                                                           # Basilikum
            for j in range(3):
                rosette(p, (x + 0.03 * (j - 1), 0.02 + j * 0.045, -0.125), 0.10 - j * 0.02, 6, LEAF, 0.35, 0.8, j)
        else:                                                                  # Lavendel
            for j in range(8):
                a = j * 2.4
                e = Vector((x + math.cos(a) * 0.09, 0.20 + 0.03 * (j % 3), -0.125 + math.sin(a) * 0.07))
                pole(p, (x, 0.0, -0.125), e, 0.005, LEAF_DARK, 3)
                p.turned([(-0.03, 0.0), (-0.02, 0.014), (0.03, 0.010), (0.05, 0.0)], "tint_dark", e, "y", 5)
        p.box((x + 0.10, 0.045, -0.205), (0.05, 0.07, 0.006), "white", 0.0, rot=(0.1, 0, 0.08 * (k - 1.5)))
    p.build(42)


def flower_box_tulips():
    """Tulpen in Reih und Glied, eine tanzt aus der Reihe."""
    p = Model("flower_box_tulips")
    box_trough(p, "white", "wood")
    p.box((0, -0.005, -0.125), (1.12, 0.03, 0.16), SOIL, 0.0)
    for k in range(9):
        x = -0.50 + k * 0.125
        h = 0.20 + 0.025 * (k % 2)
        push = 0.09 if k == 6 else 0.008 * math.sin(k * 2.0)
        top = Vector((x + push, h - (0.03 if k == 6 else 0.0), -0.125 - 0.02 * (k % 2)))
        pole(p, (x, 0.0, -0.125), top, 0.007, LEAF, 4)
        leaf(p, (x, 0.0, -0.13), (x - 0.05, 0.15, -0.16), 0.035, LEAF, 0.1)
        leaf(p, (x, 0.0, -0.12), (x + 0.05, 0.13, -0.09), 0.035, LEAF_DARK, 0.1)
        p.turned([(0.0, 0.0), (0.012, 0.028), (0.045, 0.036), (0.082, 0.024), (0.070, 0.0)], "tint" if k % 3 else "tint_light", top, "y", 6)
    p.build(42)


def flower_bed_tall():
    """Lavendel und Sonnenhut in einer Einfassung aus Klinkern."""
    p = Model("flower_bed_tall")
    deck(p, rect(0, 0, 2.10, 0.55), 0.0, 0.10, SOIL, 0.06, 2, 0.03)
    for k in range(12):
        p.box((-0.99 + k * 0.18, 0.06, -0.285), (0.165, 0.12, 0.085), "home_terra" if k % 3 else "home_rust", 0.01, rot=(0.0, 0.03 * math.sin(k * 3), 0), seg=1)
    for s in (-1, 1):
        for k in range(3):
            p.box((s * 1.07, 0.06, -0.19 + k * 0.18), (0.085, 0.12, 0.165), "home_terra", 0.01, seg=1)
    rnd = random.Random(3)
    for k in range(7):                                                         # Lavendelbüsche vorn
        x = -0.90 + k * 0.30
        puff(p, (x, 0.13, -0.10), 0.12, LEAF_DARK, 1, 0.8, 0.1, k)
        for j in range(6):
            a = j * 2.4 + k
            e = Vector((x + math.cos(a) * 0.12, 0.32 + rnd.uniform(-0.03, 0.05), -0.10 + math.sin(a) * 0.09))
            pole(p, (x, 0.12, -0.10), e, 0.005, LEAF, 3)
            p.turned([(-0.03, 0.0), (-0.015, 0.018), (0.04, 0.012), (0.06, 0.0)], "tint", e, "y", 5)
    for k in range(6):                                                         # Sonnenhut hinten
        x, h = -0.82 + k * 0.33, 0.55 + 0.10 * ((k * 2) % 3) / 2
        pole(p, (x, 0.08, 0.12), (x, h, 0.11), 0.009, LEAF, 4)
        rosette(p, (x, 0.12, 0.12), 0.16, 5, LEAF, 0.7, 0.4, k)
        bloom(p, (x, h, 0.10), 0.095, "tint_light" if k % 2 else "home_sun", "home_timber", 8, (0.1, 0.8, -0.8))
    p.build(42)


def flower_bed_wild():
    """Wildblumen ohne Plan, Feldsteine und ein Insektenhotel."""
    p = Model("flower_bed_wild")
    deck(p, rect(0, 0, 2.10, 0.55), 0.0, 0.09, SOIL, 0.18, 3, 0.04)
    for i, (x, z, w) in enumerate(((-0.95, -0.22, 0.30), (-0.55, -0.28, 0.20), (-0.1, -0.29, 0.34), (0.42, -0.27, 0.22), (0.86, -0.24, 0.32), (1.05, 0.08, 0.2), (-1.06, 0.08, 0.2))):
        stone(p, (x, 0.05, z), (w, 0.16, 0.18), ("home_stone", "home_stone_dark", "concrete")[i % 3], i + 60)
    rnd = random.Random(8)
    for k in range(20):
        x, z = -0.92 + 1.84 * ((k * 0.618) % 1.0), rnd.uniform(-0.12, 0.2)
        if abs(x - 0.55) < 0.16:
            continue
        h = rnd.uniform(0.22, 0.52)
        e = Vector((x + rnd.uniform(-0.05, 0.05), h, z + rnd.uniform(-0.04, 0.04)))
        pole(p, (x, 0.06, z), e, 0.006, LEAF if k % 2 else LEAF_DARK, 3)
        rosette(p, (x, 0.08, z), 0.12, 4, LEAF if k % 2 else "home_salad", 0.9, 0.35, k)
        bloom(p, e, rnd.uniform(0.045, 0.07), ("tint", "white", "home_sun", "tint_light")[k % 4], "home_timber" if k % 3 == 0 else "home_sun", 6, (rnd.uniform(-0.4, 0.4), 1, -0.5))
    p.box((0.55, 0.22, 0.05), (0.035, 0.40, 0.035), "home_timber", 0.0)
    p.box((0.55, 0.47, 0.05), (0.24, 0.24, 0.12), "wood", 0.006, seg=1)
    for s in (-1, 1):
        p.box((0.55 + s * 0.075, 0.625, 0.05), (0.19, 0.02, 0.17), "home_terra", 0.0, rot=(0, 0, -s * 0.5))
    for k in range(9):
        p.cyl((0.55 - 0.07 + (k % 3) * 0.07, 0.41 + (k // 3) * 0.062, -0.012), 0.022, 0.012, "ink" if k % 2 else "bark", "z", seg=7, r=0.0)
    p.build(42)


def lantern_moss():
    """Alte Steinlaterne: bemoost, das Dach verrutscht."""
    p = Model("lantern_moss")
    s = "home_stone"
    p.turned([(0.0, 0.0), (0.0, 0.21), (0.06, 0.20), (0.10, 0.12), (0.38, 0.085), (0.43, 0.10), (0.47, 0.19), (0.53, 0.20), (0.54, 0.0)], s, (0, 0, 0), "y", 12)
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        board(p, (math.cos(a) * 0.145, 0.62, math.sin(a) * 0.145), (0.05, 0.18, 0.05), s, 0.008, rot=(0, -a, 0))
    p.cyl((0, 0.61, 0), 0.055, 0.12, "home_bulb", "y", seg=10, r=0.01)
    with p.placed(at(0.02, 0.0, 0.01, 0.3, 0.05, 0.06)) as q:
        q.turned([(0.70, 0.0), (0.70, 0.265), (0.725, 0.27), (0.755, 0.235), (0.83, 0.12), (0.86, 0.06), (0.88, 0.07), (0.92, 0.055), (0.96, 0.0)], s, (0, 0, 0), "y", 12)
        puff(q, (-0.12, 0.775, -0.05), 0.12, LEAF_DARK, 2, 0.4, 0.2, 2)
        puff(q, (0.10, 0.80, 0.06), 0.08, "home_cactus", 1, 0.45, 0.2, 3)
    puff(p, (0.12, 0.06, -0.13), 0.10, LEAF_DARK, 2, 0.5, 0.2, 5)
    puff(p, (-0.13, 0.49, -0.1), 0.06, "home_cactus", 1, 0.6, 0.2, 6)
    p.build(40)


def lantern_low():
    """Niedrige Laterne auf drei Füßen, breites Dach."""
    p = Model("lantern_low")
    s = "home_stone_dark"
    for k in range(3):
        a = math.tau * k / 3 + 0.5
        p.tube([(math.cos(a) * 0.20, 0.0, math.sin(a) * 0.20), (math.cos(a) * 0.19, 0.16, math.sin(a) * 0.19), (math.cos(a) * 0.09, 0.27, math.sin(a) * 0.09)], 0.042, s, seg=7)
    p.turned([(0.24, 0.0), (0.25, 0.15), (0.29, 0.16), (0.30, 0.13), (0.31, 0.0)], s, (0, 0, 0), "y", 6)
    for k in range(6):
        a = math.tau * k / 6
        board(p, (math.cos(a) * 0.115, 0.38, math.sin(a) * 0.115), (0.032, 0.16, 0.032), s, 0.0, rot=(0, -a, 0))
    p.cyl((0, 0.37, 0), 0.07, 0.13, "home_bulb", "y", seg=10, r=0.01)
    p.turned([(0.45, 0.0), (0.45, 0.275), (0.475, 0.285), (0.51, 0.22), (0.58, 0.09), (0.60, 0.05), (0.625, 0.06), (0.66, 0.045), (0.69, 0.0)], s, (0, 0, 0), "y", 6)
    p.build(40)


def bed_frame(p, mat="home_timber", posts="wood"):
    for y in (0.085, 0.245):
        for s in (-1, 1):
            board(p, (0, y, s * 0.445), (1.98, 0.152, 0.045), mat, 0.010)
            board(p, (s * 0.965, y, 0), (0.045, 0.152, 0.85), mat, 0.010)
    for sx in (-1, 1):
        for sz in (-1, 1):
            board(p, (sx * 0.925, 0.175, sz * 0.405), (0.07, 0.35, 0.07), posts, 0.010)
    deck(p, rect(0, 0, 1.90, 0.85), 0.0, 0.265, SOIL)


def veg_bed_beans():
    """Stangenbohnen am Zelt aus Bambus, davor Radieschen."""
    p = Model("veg_bed_beans")
    bed_frame(p)
    for k in range(5):
        x = -0.76 + k * 0.38
        for s in (-1, 1):
            pole(p, (x, 0.24, 0.10 + s * 0.20), (x, 1.42, 0.10 - s * 0.03), 0.013, "ind_rope", 5)
        for j in range(6):
            a = j * 2.1 + k
            y = 0.40 + j * 0.17
            c = Vector((x, y, 0.10 + (0.17 - 0.14 * (y - 0.24)) * (1 if j % 2 else -1)))
            leaf(p, c, c + Vector((math.cos(a) * 0.15, 0.02, math.sin(a) * 0.11)), 0.13, LEAF if j % 2 else LEAF_DARK, 0.2)
            leaf(p, c, c + Vector((math.cos(a + 2.5) * 0.14, 0.03, math.sin(a + 2.5) * 0.11)), 0.12, LEAF, 0.2)
            if j % 2:
                p.tube([c, c + Vector((0.02, -0.07, -0.03)), c + Vector((0.01, -0.15, -0.03))], 0.008, "home_salad", seg=4)
    pole(p, (-0.84, 1.36, 0.10), (0.84, 1.36, 0.10), 0.012, "ind_rope", 5)
    for k in range(8):
        x = -0.80 + k * 0.23
        puff(p, (x, 0.272, -0.28), 0.032, "home_rose", 1, 0.9)
        rosette(p, (x, 0.29, -0.28), 0.10, 4, "home_salad", 0.8, 0.5, k)
    p.build(42)


def veg_bed_new():
    """Frisch gesät: Setzlinge in Reihen, Saattütchen, eine Vogelscheuche aus zwei CDs."""
    p = Model("veg_bed_new")
    bed_frame(p, "wood", "home_timber")
    for k in range(3):
        z = -0.27 + k * 0.27
        p.tube([(-0.93, 0.262, z), (0.93, 0.262, z)], 0.07, SOIL, seg=6, flat=0.5)
        for j in range(8 - k):
            rosette(p, (-0.80 + j * 0.23, 0.29, z), 0.055 + 0.01 * ((j + k) % 3), 4, "home_salad" if k % 2 else LEAF, 0.8, 0.6, j)
        board(p, (0.86, 0.36, z), (0.012, 0.20, 0.012), "wood", 0.0)
        board(p, (0.86, 0.45, z - 0.01), (0.10, 0.12, 0.008), ("home_orange", "home_sun", "home_rose")[k], 0.0)
    pole(p, (-0.2, 0.2, 0.14), (-0.2, 1.05, 0.14), 0.014, "home_timber", 6)
    pole(p, (-0.55, 0.92, 0.14), (0.15, 0.92, 0.14), 0.011, "home_timber", 6)
    for x, a, h in ((-0.48, 0.5, 0.18), (0.08, -0.6, 0.24)):
        p.rod((x, 0.92, 0.14), (x, 0.92 - h, 0.14), 0.002, "white", seg=3, r=0.0)
        with p.placed(at(x, 0.92 - h - 0.07, 0.14, a)) as q:
            q.cyl((0, 0, 0), 0.075, 0.006, "steel", "z", seg=16, r=0.0)
            q.cyl((0, 0, 0), 0.028, 0.008, "tint_light", "z", seg=10, r=0.0)
    p.build(42)


BUILDERS = [drum_dent, drum_open, drum_tap, pallet_low, pallet_mixed, pallet_wrapped, cable_drum_empty, cable_drum_half,
            crate_open, crate_painted, mesh_box_parcels, tires_mixed, cone_bent, cone_fallen, cone_tall, barrier_block, barrier_tape,
            bollard_rust, gull_fries, gull_sit, gull_peck, gnome_fish, gnome_shades, gnome_nap, flamingo_peck, flamingo_tie,
            flower_box_hang, flower_box_herbs, flower_box_tulips, flower_bed_tall, flower_bed_wild, lantern_moss, lantern_low,
            veg_bed_beans, veg_bed_new]


def option(name):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else ""


def portraits(stage, folder):
    """Ein Bild je Modell, schräg von vorn."""
    scene = stage.scene
    cam = bpy.data.objects.new("Vorschau", bpy.data.cameras.new("Vorschau"))
    sun = bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", "SUN"))
    sun.data.energy, sun.data.angle = 3.0, 0.1
    sun.rotation_euler = (math.radians(48), 0, math.radians(-35))
    world = bpy.data.worlds.new("Vorschau")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.42, 0.50, 0.42, 1), 0.9
    for ob in (cam, sun):
        scene.collection.objects.link(ob)
    scene.world, scene.camera = world, cam
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 480, 400
    scene.view_settings.view_transform = "Standard"
    cam.data.lens = 60
    os.makedirs(folder, exist_ok=True)
    obs = {name: part.object for name, part in lib.PARTS.items()}
    for name, ob in obs.items():
        for other in obs.values():
            other.hide_render = other is not ob
        scene.view_layers[0].update()
        pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        lo, hi = Vector(map(min, zip(*pts))), Vector(map(max, zip(*pts)))
        center, radius = (lo + hi) * 0.5, (hi - lo).length * 0.5
        to = (lib.G2B @ Vector((-0.55, 0.42, -0.85, 1.0))).to_3d().normalized()
        cam.location = center + to * radius * 3.8
        cam.rotation_euler = (-to).to_track_quat("-Z", "Y").to_euler()
        cam.data.clip_start, cam.data.clip_end = radius * 0.02, radius * 20.0
        scene.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True, scene=scene.name)


def main():
    stage = lib.Stage("SWF_VariantsProps", "variants_props.glb", "VariantsProps")
    only = [n for n in option("--only").split(",") if n]
    for build in BUILDERS:
        if not only or build.__name__ in only:
            build()
    tech.shelve()
    folder = option("--preview")
    if folder:
        sys.argv.remove("--preview")
    if not only:                                                               # mit --only nur ansehen
        print(stage.finish())
    if folder:
        portraits(stage, folder)


if __name__ == "__main__":
    main()
