"""Gärten im Wohngebiet, Teil 2: Gartenfreunde, Ruhesuchende und was an jedem Haus steht.
Siehe build_homes_decor.py."""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from homes_parts import LEAF, LEAF_DARK, SOIL, bloom, board, curve, deck, leaf, pole, puff, ring, rosette, stone, text, wheel
from homes_play import board_rod, stroke
from swf_lib import X, Y, Z
from tech_parts import Model, circle, rect


# --- Gartenfreunde ----------------------------------------------------------------------------

def veg_bed():
    """Hochbeet mit Salat, Möhren und Rotkohl. 2,0 × 0,95 × 0,65."""
    p = Model("veg_bed")
    for y in (0.085, 0.245):
        for s in (-1, 1):
            board(p, (0, y, s * 0.445), (1.98, 0.152, 0.045), "home_timber", 0.010)
            board(p, (s * 0.965, y, 0), (0.045, 0.152, 0.85), "home_timber", 0.010)
    for sx in (-1, 1):
        for sz in (-1, 1):
            board(p, (sx * 0.925, 0.175, sz * 0.405), (0.07, 0.35, 0.07), "wood", 0.010)
    deck(p, rect(0, 0, 1.90, 0.85), 0.0, 0.265, SOIL)
    for k in range(3):                                                         # Dämme
        p.tube([(-0.93, 0.262, -0.27 + k * 0.27), (0.93, 0.262, -0.27 + k * 0.27)], 0.07, SOIL, seg=6, flat=0.5)
    for k in range(6):                                                         # Salat
        c = (-0.78 + k * 0.31, 0.29, -0.27)
        rosette(p, c, 0.135, 7, "home_salad", 0.55, 0.75, k * 0.7)
        rosette(p, c, 0.085, 5, "home_salad", 1.0, 0.8, k)
    for k in range(9):                                                         # Möhren: die Rübe schaut heraus
        x = -0.82 + k * 0.205
        p.turned([(0.0, 0.0), (0.0, 0.026), (0.035, 0.030), (0.045, 0.0)], "home_orange", (x, 0.275, 0.0), "y", 8)
        for j in range(5):
            a = j * 2.4 + k
            leaf(p, (x, 0.315, 0.0), (x + math.cos(a) * 0.075, 0.47 + 0.04 * (j % 3), math.sin(a) * 0.075), 0.05, LEAF, 0.05)
    for k in range(5):                                                         # Rotkohl
        x = -0.72 + k * 0.36
        puff(p, (x, 0.35, 0.27), 0.085, "home_beet", 2, 0.95)
        rosette(p, (x, 0.29, 0.27), 0.16, 6, LEAF_DARK, 0.45, 0.8, k * 0.5)
    # Schildchen
    board(p, (0.86, 0.36, -0.33), (0.025, 0.24, 0.012), "wood", 0.0)
    board(p, (0.86, 0.47, -0.338), (0.17, 0.11, 0.014), "white", 0.006)
    with p.on("-z", (0.86, 0.468, -0.3455)) as q:
        q.ink([(-0.010, 0.028), (0.034, 0.012), (-0.045, -0.034)], "home_orange", 1)
        for a in (0.9, 1.5, 2.1):
            q.ink([(0.012, 0.020), (0.012 + math.cos(a - 0.2) * 0.03, 0.020 + math.sin(a - 0.2) * 0.03), (0.012 + math.cos(a + 0.2) * 0.03, 0.020 + math.sin(a + 0.2) * 0.03)], LEAF_DARK, 1)
    p.build(42)


def tomatoes():
    """Tomaten an Spiralstäben im Beet. 1,7 × 0,5 × 1,55."""
    p = Model("tomatoes")
    deck(p, rect(0, 0, 1.70, 0.46), 0.0, 0.07, SOIL, 0.12, 4, 0.03)
    for i, x in enumerate((-0.56, 0.0, 0.56)):
        p.tube([(x + math.cos(k * 0.9) * 0.022, 0.05 + k * 0.068, math.sin(k * 0.9) * 0.022) for k in range(23)], 0.009, "steel", seg=4)
        p.tube(curve([(x, 0.05, 0.03), (x + 0.03, 0.5, 0.0), (x - 0.02, 0.95, 0.02), (x + 0.01, 1.40, 0.0)], 3), 0.014, LEAF_DARK, seg=5)
        for k in range(13):
            a, y = k * 2.3 + i, 0.26 + k * 0.092
            r = 0.21 * (1.0 - 0.45 * k / 13)
            tip = Vector((x + math.cos(a) * r, y + 0.03, math.sin(a) * r))
            leaf(p, (x, y, 0), tip, 0.13, LEAF if k % 2 else LEAF_DARK, 0.25)
            leaf(p, Vector((x, y, 0)).lerp(tip, 0.55), tip + Vector((math.cos(a + 1.1) * 0.08, -0.03, math.sin(a + 1.1) * 0.08)), 0.08, LEAF, 0.2)
        for k in range(7):
            a, y = k * 2.3 + i + 1.1, 0.34 + k * 0.125
            puff(p, (x + math.cos(a) * 0.115, y, math.sin(a) * 0.115), 0.042 + 0.008 * ((k + i) % 3), "home_red" if (k + i) % 4 else "home_orange", 2, 0.9)
    p.build(42)


def sunflowers():
    """Drei Sonnenblumen, die größte 2,1 hoch."""
    p = Model("sunflowers")
    deck(p, ring(0, 0, 0.42, 12, 0.2, 0.26), 0.0, 0.06, SOIL, bevel=0.03)
    for i, (x, z, h, tilt) in enumerate(((-0.24, 0.02, 1.62, -0.10), (0.05, 0.06, 2.02, 0.04), (0.27, -0.04, 1.30, 0.16))):
        top = Vector((x + tilt, h, z - 0.10))
        p.tube(curve([(x, 0.02, z), (x - tilt * 0.3, h * 0.5, z), (x + tilt * 0.6, h * 0.92, z + 0.01), top], 3), 0.019, LEAF_DARK, seg=6)
        for k in range(5):
            a, y = k * 2.5 + i, h * (0.22 + 0.13 * k)
            leaf(p, (x - tilt * 0.2, y, z), (x + math.cos(a) * 0.24, y + 0.05, z + math.sin(a) * 0.24), 0.17, LEAF, 0.3)
        face = Vector((tilt * 1.5, 0.28, -1.0)).normalized()
        q = Vector(Z).rotation_difference(face).to_matrix().to_4x4()
        r = 0.17 + 0.03 * (h > 1.9)
        with p.placed(Matrix.Translation(top) @ q) as f:
            for lay, n, l in ((0, 11, 1.0), (1, 11, 0.86)):
                for k in range(n):
                    a = math.tau * (k + lay * 0.5) / n
                    d, e = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
                    bm = bmesh.new()
                    pts = [d * r * 0.4, d * r * 0.8 * l + e * r * 0.17, d * r * 1.12 * l, d * r * 0.8 * l - e * r * 0.17]
                    for flip in (False, True):
                        vs = [bm.verts.new(v + Vector((0, 0, 0.012 * lay))) for v in pts]
                        bm.faces.new(list(reversed(vs)) if flip else vs)
                    f.merge(bm, "home_sun")
            f.turned([(-0.03, 0.0), (-0.02, r * 0.45), (0.02, r * 0.54), (0.045, r * 0.42), (0.05, 0.0)], "home_timber", (0, 0, 0), "z", 14)
    p.build(42)


def pumpkins():
    """Drei Kürbisse mit Ranken und Blättern. Ø 1,3."""
    p = Model("pumpkins")
    for x, z, r, h, turn in ((0.05, 0.05, 0.27, 0.40, 0.0), (-0.38, -0.12, 0.17, 0.25, 0.5), (0.36, -0.22, 0.20, 0.24, 0.9)):
        pumpkin(p, (x, 0, z), r, h, turn, "home_orange")
    p.tube(curve([(0.05, 0.42, 0.05), (0.18, 0.40, 0.24), (0.42, 0.10, 0.32), (0.55, 0.03, 0.10), (0.50, 0.03, -0.12)], 3), 0.012, LEAF_DARK, seg=5)
    p.tube(curve([(0.05, 0.42, 0.05), (-0.14, 0.36, 0.26), (-0.36, 0.05, 0.28), (-0.56, 0.03, 0.06)], 3), 0.012, LEAF_DARK, seg=5)
    for x, z, a, s in ((0.44, 0.30, 0.7, 0.22), (0.60, 0.05, -0.3, 0.19), (-0.42, 0.27, 2.2, 0.23), (-0.62, 0.02, 3.4, 0.19), (0.12, 0.34, 1.6, 0.20)):
        for d in (-0.55, 0.0, 0.55):
            leaf(p, (x, 0.05, z), (x + math.cos(a + d) * s, 0.10, z + math.sin(a + d) * s), s * 0.62, LEAF, 0.35)
    p.build(42)


def pumpkin(p, c, r, h, turn, mat, seg=24):
    """Gerippter Kürbis mit Stiel."""
    c = Vector(c)
    rows = []
    for t in (0.04, 0.16, 0.36, 0.58, 0.78, 0.92, 0.97):
        a = math.pi * t
        q = math.sin(a) ** 0.72
        row = []
        for k in range(seg):
            b = turn + math.tau * k / seg
            rib = 1.0 - (0.16 if k % 3 == 0 else 0.0) * q
            row.append(c + Vector((math.cos(b) * r * q * rib, h * (0.5 - 0.5 * math.cos(a)), math.sin(b) * r * q * rib)))
        rows.append(row)
    p.loft(rows, mat)
    p.tube([c + Vector((0, h * 0.95, 0)), c + Vector((0.01, h + 0.05, 0.01)), c + Vector((0.04, h + 0.09, 0.02))], 0.022, LEAF_DARK, seg=6)


def greenhouse():
    """Kleines Gewächshaus mit offener Tür und Pflanztischen. 2,0 × 2,75 × 2,3; Tür vorn."""
    p = Model("greenhouse")
    w, d, eave, top = 0.98, 1.34, 1.56, 2.20
    fr = "white"
    for s in (-1, 1):                                                          # Sockel
        board(p, (s * (w - 0.04), 0.09, 0), (0.12, 0.18, 2 * d + 0.04), "concrete", 0.015)
        board(p, (s * 0.69, 0.09, -d + 0.04), (0.50, 0.18, 0.12), "concrete", 0.015)
    board(p, (0, 0.09, d - 0.04), (2 * w - 0.1, 0.18, 0.12), "concrete", 0.015)

    def bar(a, b, t=0.04):
        board_rod(p, a, b, t, t, fr)
    for z in (-d, -d / 3, d / 3, d):
        for s in (-1, 1):
            bar((s * w, 0.16, z), (s * w, eave, z))
            bar((s * w, eave, z), (0, top, z))
    for s in (-1, 1):
        for y in (0.20, 0.92, eave):
            bar((s * w, y, -d), (s * w, y, d), 0.035 if y != eave else 0.05)
        bar((s * w * 0.5, (eave + top) / 2, -d), (s * w * 0.5, (eave + top) / 2, d), 0.03)
        bar((s * 0.42, 0.0, -d), (s * 0.42, 1.93, -d))
        bar((s * 0.36, 0.18, d), (s * 0.36, 1.96, d), 0.03)
    bar((0, top + 0.01, -d - 0.02), (0, top + 0.01, d + 0.02), 0.055)
    for z in (-d, d):
        bar((-w, eave, z), (w, eave, z))
    bar((-w, 0.92, d), (w, 0.92, d), 0.03)
    # Scheiben: eine Fläche je Seite, von beiden Seiten sichtbar
    panes = [[(s * w, 0.18, -d), (s * w, 0.18, d), (s * w, eave, d), (s * w, eave, -d)] for s in (-1, 1)]
    panes += [[(s * w, eave, -d), (s * w, eave, d), (0, top, d), (0, top, -d)] for s in (-1, 1)]
    panes += [[(-w, 0.18, d), (w, 0.18, d), (w, eave, d), (0, top, d), (-w, eave, d)],
              [(-w, 0.18, -d), (-0.42, 0.18, -d), (-0.42, eave, -d), (-w, eave, -d)], [(0.42, 0.18, -d), (w, 0.18, -d), (w, eave, -d), (0.42, eave, -d)],
              [(-w, eave, -d), (w, eave, -d), (0, top, -d)]]
    bm = bmesh.new()
    for pane in panes:
        bm.faces.new([bm.verts.new(v) for v in pane])
        bm.faces.new([bm.verts.new(v) for v in reversed(pane)])
    p.merge(bm, "home_glass")
    # Offene Tür
    with p.placed(Matrix.Translation((0.42, 0.0, -d - 0.02)) @ Matrix.Rotation(math.radians(-62), 4, "Y")) as q:
        for a, b in (((0, 0.05, 0), (0, 1.90, 0)), ((0.80, 0.05, 0), (0.80, 1.90, 0)), ((0, 0.05, 0), (0.80, 0.05, 0)), ((0, 1.90, 0), (0.80, 1.90, 0)), ((0, 0.95, 0), (0.80, 0.95, 0))):
            board_rod(q, a, b, 0.04, 0.035, fr)
        bm = bmesh.new()
        pane = [(0, 0.05, 0), (0.80, 0.05, 0), (0.80, 1.90, 0), (0, 1.90, 0)]
        bm.faces.new([bm.verts.new(v) for v in pane])
        bm.faces.new([bm.verts.new(v) for v in reversed(pane)])
        q.merge(bm, "home_glass")
        q.cyl((0.74, 0.98, -0.035), 0.022, 0.03, "steel", "z", seg=8, r=0.0)
    # Pflanztische links und rechts, dazwischen der Weg
    deck(p, rect(0, 0, 0.72, 2 * d - 0.2), 0.0, 0.02, "home_stone")
    rnd = random.Random(7)
    for s in (-1, 1):
        x = s * 0.68
        board(p, (x, 0.70, 0.02), (0.48, 0.035, 2.36), "wood", 0.008)
        for z in (-1.05, 0.0, 1.09):
            for e in (-0.18, 0.18):
                board(p, (x + e, 0.34, z), (0.045, 0.68, 0.045), "wood", 0.0)
        for k in range(5):
            z = -0.95 + k * 0.48
            pot(p, (x, 0.718, z), 0.10, 0.16)
            kind = (k + (s > 0)) % 3
            top_y = 0.718 + 0.15
            if kind == 0:
                rosette(p, (x, top_y, z), 0.20, 8, LEAF, 1.0, 0.45, rnd.random())
                bloom(p, (x, top_y + 0.24, z), 0.075, "home_pink", petals=5)
            elif kind == 1:
                for j in range(4):
                    puff(p, (x + rnd.uniform(-0.06, 0.06), top_y + 0.05 + j * 0.095, z + rnd.uniform(-0.06, 0.06)), 0.115 - j * 0.018, LEAF_DARK, 2, 0.85)
                for j in range(4):
                    a = j * 1.7
                    puff(p, (x + math.cos(a) * 0.105, top_y + 0.10 + j * 0.06, z + math.sin(a) * 0.105), 0.032, "home_red", 1, 1.0)
            else:
                puff(p, (x, top_y + 0.11, z), 0.085, "home_cactus", 2, 1.7)
                bloom(p, (x, top_y + 0.25, z), 0.05, "home_red", petals=6)
    p.build(42)


def pot(p, c, r, h, mat="home_terra"):
    """Tontopf mit Erde."""
    p.turned([(0.0, 0.0), (0.0, r * 0.68), (h * 0.74, r * 0.92), (h * 0.74, r * 1.08), (h, r * 1.10), (h, r * 0.94), (h * 0.9, r * 0.92), (h * 0.9, 0.0)], mat, c, "y", 12)
    p.cyl(Vector(c) + Vector((0, h * 0.90, 0)), r * 0.9, 0.01, SOIL, "y", seg=12, r=0.0)


def gnome_body(p, sit=False):
    """Zwerg ohne Arme: Stiefel, Kittel, Bart, Nase, Mütze in „tint“."""
    y = 0.0 if not sit else -0.06
    if sit:
        for s in (-1, 1):
            p.tube([(s * 0.05, 0.075, -0.02), (s * 0.075, 0.075, -0.10), (s * 0.08, 0.055, -0.165)], 0.035, "home_timber", seg=8)
            p.box((s * 0.082, 0.055, -0.20), (0.062, 0.095, 0.05), "ink", 0.022, seg=1)
    else:
        for s in (-1, 1):
            p.box((s * 0.05, 0.03, -0.025), (0.075, 0.06, 0.125), "ink", 0.026, seg=2)
            p.cyl((s * 0.05, 0.07, 0.0), 0.034, 0.07, "ink", "y", seg=10, r=0.0)
    p.turned([(0.045, 0.0), (0.045, 0.085), (0.06, 0.112), (0.12, 0.118), (0.19, 0.098), (0.24, 0.072), (0.25, 0.0)], "home_blue", (0, y, 0), "y", 16)
    p.torus((0, 0.128 + y, 0), 0.114, 0.012, "home_timber", "y", 16, 5)
    p.box((0, 0.128 + y, -0.121), (0.045, 0.034, 0.014), "tape", 0.005, seg=1)
    puff(p, (0, 0.292 + y, 0.0), 0.078, "home_skin", 2, 0.95)
    # Bart als weiche Zunge, Schnurrbart, Nase
    p.loft([[(math.cos(a) * w, yy + y, z + math.sin(a) * t) for a in (math.tau * k / 10 for k in range(10))] for yy, w, z, t in
            ((0.292, 0.074, -0.030, 0.040), (0.258, 0.082, -0.050, 0.045), (0.215, 0.066, -0.075, 0.036), (0.168, 0.034, -0.090, 0.024), (0.138, 0.006, -0.094, 0.006))], "white")
    for s in (-1, 1):
        puff(p, (s * 0.026, 0.268 + y, -0.088), 0.024, "white", 2, 0.7)
        puff(p, (s * 0.031, 0.316 + y, -0.0675), 0.0115, "ink", 2, 1.25)
    puff(p, (0, 0.291 + y, -0.088), 0.020, "home_skin", 2, 1.0)
    # Mütze mit umgeknickter Spitze
    cap = [((0, 0.337, 0.004), 0.088), ((0, 0.352, 0.004), 0.090), ((0, 0.40, 0.008), 0.066), ((0.004, 0.455, 0.018), 0.043), ((0.018, 0.502, 0.034), 0.025), ((0.046, 0.528, 0.056), 0.013), ((0.066, 0.524, 0.070), 0.003)]
    p.loft([[(c[0] + math.cos(a) * r, c[1] + y + math.sin(a) * r * tilt, c[2] + math.sin(a) * r) for a in (math.tau * k / 12 for k in range(12))]
            for (c, r), tilt in zip(cap, (0.12, 0.12, 0.05, -0.1, -0.3, -0.5, -0.5))], "tint")


def gnome():
    """Gartenzwerg mit Schaufel. 0,55 hoch."""
    p = Model("gnome")
    gnome_body(p)
    for s, hand in ((-1, (-0.135, 0.165, -0.085)), (1, (0.125, 0.135, -0.06))):
        p.tube([(s * 0.085, 0.215, 0.0), (s * 0.140, 0.185, -0.03), hand], 0.028, "home_blue", seg=8)
        puff(p, hand, 0.027, "home_skin", 2, 1.0)
    pole(p, (-0.135, 0.02, -0.085), (-0.135, 0.36, -0.085), 0.0085, "wood", 6)
    p.box((-0.135, 0.365, -0.085), (0.055, 0.016, 0.018), "wood", 0.006, seg=1)
    with p.placed(Matrix.Translation((-0.135, 0.012, -0.0885))) as q:
        q.plate([(-0.034, 0.095), (0.034, 0.095), (0.034, 0.02), (0.0, -0.010), (-0.034, 0.02)], "steel", 0.0, 0.007, 0.008, 2)
    p.build(40)


def gnome_coder():
    """Gartenzwerg im Homeoffice: sitzt auf einem Pilz und tippt. 0,6 hoch."""
    p = Model("gnome_coder")
    p.turned([(0.0, 0.0), (0.0, 0.060), (0.06, 0.050), (0.11, 0.055), (0.11, 0.0)], "cream", (0, 0, 0.02), "y", 12)
    p.turned([(0.085, 0.0), (0.075, 0.12), (0.092, 0.160), (0.115, 0.150), (0.150, 0.095), (0.165, 0.0)], "home_red", (0, 0, 0.02), "y", 18)
    for a, q, y in ((0.4, 0.125, 0.135), (1.6, 0.13, 0.130), (2.7, 0.125, 0.135), (3.9, 0.13, 0.130), (5.3, 0.13, 0.130)):
        puff(p, (math.cos(a) * q, y, 0.02 + math.sin(a) * q), 0.020, "white", 1, 0.5)
    with p.placed(Matrix.Translation((0, 0.105, 0.0))) as g:
        gnome_body(g, True)
        for s in (-1, 1):
            hand = (s * 0.045, 0.118, -0.140)
            g.tube([(s * 0.085, 0.155, 0.0), (s * 0.135, 0.120, -0.055), hand], 0.027, "home_blue", seg=8)
            puff(g, hand, 0.025, "home_skin", 2, 0.9)
        g.box((0, 0.100, -0.145), (0.165, 0.010, 0.110), "dark", 0.004, seg=1)
        g.box((0, 0.158, -0.222), (0.165, 0.112, 0.008), "dark", 0.004, rot=(-0.30, 0, 0), seg=1)
        with g.placed(Matrix.Translation((0, 0.158, -0.2170)) @ Matrix.Rotation(-0.30, 4, "X")) as q:
            q.ink(rect(0, 0, 0.148, 0.095), "ink", 2)
            for k, (l, m) in enumerate(((0.09, "led"), (0.06, "led"), (0.10, "light"), (0.045, "led"))):
                q.quads([(-0.062 + l / 2, 0.030 - k * 0.020, l, 0.008)], m, 0.0024)
    p.build(40)


def bird_house():
    """Vogelhaus auf einem Pfosten, obendrauf ein Vogel. 2,1 hoch."""
    p = Model("bird_house")
    board_rod(p, (0, 0, 0), (0, 1.45, 0), 0.07, 0.07, "home_timber")
    for s in (-1, 1):
        board_rod(p, (s * 0.02, 1.24, 0), (s * 0.15, 1.44, 0), 0.035, 0.035, "home_timber")
    board(p, (0, 1.455, -0.02), (0.40, 0.025, 0.36), "wood", 0.006)
    w, z = 0.135, 0.13
    lib_house = [(-w, 1.468), (w, 1.468), (w, 1.70), (0, 1.84), (-w, 1.70)]
    p.plate(lib_house, "cream", -z, z)
    for s in (-1, 1):
        with p.placed(Matrix.Translation((0, 1.862, 0)) @ Matrix.Rotation(s * -0.804, 4, "Z")) as q:
            q.box((s * 0.115, -0.004, 0), (0.25, 0.022, 0.36), "tint", 0.006, seg=1)
    with p.on("-z", (0, 1.665, -z)) as q:
        q.cyl((0, 0, 0.004), 0.050, 0.012, "wood", "z", seg=16, r=0.0)
        q.cyl((0, 0, 0.008), 0.036, 0.010, "ink", "z", seg=14, r=0.0)
    pole(p, (0, 1.575, -z), (0, 1.575, -z - 0.085), 0.008, "home_timber", 6)
    bird(p, (0.02, 1.885, -0.05), 0.5, "home_red")
    p.build(40)


def bird(p, c, yaw, mat):
    """Rundlicher Vogel, Füße bei c."""
    with p.placed(Matrix.Translation(Vector(c)) @ Matrix.Rotation(yaw, 4, "Y")) as q:
        q.loft([[(math.cos(a) * r, y + math.sin(a) * r, z) for a in (math.tau * k / 9 for k in range(9))] for z, y, r in
                ((-0.062, 0.070, 0.010), (-0.048, 0.072, 0.034), (-0.010, 0.056, 0.047), (0.035, 0.050, 0.032), (0.085, 0.062, 0.010))], mat)
        puff(q, (0, 0.042, -0.018), 0.040, "white", 2, 0.9)
        q.turned([(-0.024, 0.0), (0.0, 0.010)], "blink", (0, 0.070, -0.058), "z", 6)
        q.loft([[(x, 0.060 + 0.004 * k, 0.07 + z) for x, z in ((-0.016, 0.0), (0.016, 0.0), (0.020, 0.07), (-0.020, 0.07))] for k in range(2)], "ink")
        for s in (-1, 1):
            puff(q, (s * 0.027, 0.082, -0.042), 0.0065, "ink", 1, 1.0)


def wheelbarrow():
    """Schubkarre voller Erde mit Blumen und Schaufel. 0,65 × 0,85 × 1,45, Rad vorn."""
    p = Model("wheelbarrow")
    wheel(p, (0, 0.19, -0.60), 0.19, 0.08, "home_sun", hub="steel", seg=18)
    # Wanne: Ringe von unten nach oben, vorn schräger als hinten
    def tub(y, w, z0, z1):
        return [(x, y, z) for x, z in lib.rounded([(-w, z1), (w, z1), (w * 0.82, z0), (-w * 0.82, z0)], 0.07, 3)]
    outer = [tub(0.30, 0.17, -0.22, 0.20), tub(0.33, 0.20, -0.27, 0.23), tub(0.58, 0.31, -0.52, 0.36), tub(0.60, 0.325, -0.54, 0.375), tub(0.60, 0.295, -0.505, 0.345), tub(0.50, 0.26, -0.43, 0.31)]
    p.loft(outer, "tint")
    p.loft([tub(0.49, 0.255, -0.42, 0.305), tub(0.56, 0.262, -0.44, 0.31), tub(0.63, 0.17, -0.30, 0.22), tub(0.665, 0.05, -0.12, 0.10)], SOIL)
    for s in (-1, 1):
        p.tube(curve([(s * 0.055, 0.19, -0.60), (s * 0.13, 0.27, -0.30), (s * 0.22, 0.32, 0.20), (s * 0.27, 0.50, 0.62), (s * 0.275, 0.53, 0.78)], 3), 0.017, "steel", seg=6)
        p.rod((s * 0.272, 0.52, 0.70), (s * 0.277, 0.54, 0.84), 0.024, "ink", seg=8, r=0.004)
        p.tube([(s * 0.21, 0.31, 0.14), (s * 0.235, 0.03, 0.27), (s * 0.235, 0.018, 0.33), (s * 0.22, 0.34, 0.32)], 0.013, "steel", seg=6)
    rnd = random.Random(3)
    for k, (x, z) in enumerate(((-0.12, 0.10), (0.06, 0.18), (0.13, -0.02), (-0.07, -0.20), (0.05, -0.32), (-0.15, -0.05))):
        y = 0.60
        rosette(p, (x, y, z), 0.10, 5, LEAF, 0.9, 0.5, k)
        pole(p, (x, y, z), (x, y + 0.17, z), 0.006, LEAF_DARK, 4)
        bloom(p, (x, y + 0.17, z), 0.062, ("home_pink", "white", "home_red", "home_sun")[k % 4], "home_sun" if k % 4 != 3 else "home_timber", 6, (rnd.uniform(-0.3, 0.3), 1, -0.5))
    with p.placed(Matrix.Translation((0.17, 0.60, 0.20)) @ Matrix.Rotation(0.42, 4, "X") @ Matrix.Rotation(-0.22, 4, "Z")) as q:
        pole(q, (0, -0.06, 0), (0, 0.55, 0), 0.012, "wood", 6)
        q.box((0, 0.57, 0), (0.10, 0.026, 0.028), "home_red", 0.010, seg=1)
    p.build(42)


def watering_can():
    """Gießkanne mit Brause. 0,24 × 0,42 × 0,62, Tülle nach vorn."""
    p = Model("watering_can")
    p.turned([(0.0, 0.0), (0.0, 0.112), (0.012, 0.120), (0.20, 0.108), (0.26, 0.085), (0.27, 0.090), (0.275, 0.082), (0.262, 0.074), (0.24, 0.0)], "tint", (0, 0, 0.05), "y", 18)
    for y in (0.045, 0.165):
        p.torus((0, y, 0.05), 0.117 if y < 0.1 else 0.111, 0.005, "tint_dark", "y", 18, 4)
    p.tube([(0, 0.06, -0.05), (0, 0.14, -0.16), (0, 0.27, -0.27), (0, 0.33, -0.315)], 0.021, "tint", seg=8)
    pole(p, (0, 0.21, -0.055), (0, 0.255, -0.255), 0.007, "tint_dark", 5)
    with p.placed(Matrix.Translation((0, 0.335, -0.32)) @ Matrix.Rotation(math.radians(-40), 4, "X")) as q:
        q.turned([(0.0, 0.0), (0.0, 0.020), (-0.045, 0.052), (-0.055, 0.052), (-0.060, 0.0)], "tint_dark", (0, 0, 0), "z", 14)
    p.tube(curve([(0, 0.265, -0.02), (0, 0.385, 0.02), (0, 0.395, 0.13), (0, 0.30, 0.235), (0, 0.16, 0.225), (0, 0.10, 0.165)], 3), 0.013, "tint_dark", seg=6)
    p.build()


# --- Ruhesuchende -----------------------------------------------------------------------------

def pond():
    """Gartenteich mit Steinrand, Seerosen, Schilf und zwei Goldfischen. 2,9 × 2,1."""
    p = Model("pond")

    def rim(a, k=1.0):
        r = 1.0 + 0.10 * math.cos(2 * a + 0.6) + 0.07 * math.sin(3 * a)
        return Vector((math.cos(a) * 1.20 * r * k, 0, math.sin(a) * 0.80 * r * k))
    n = 28
    deck(p, [(rim(math.tau * k / n, 1.06).x, rim(math.tau * k / n, 1.06).z) for k in range(n)], 0.0, 0.035, "home_stone_dark")
    deck(p, [(rim(math.tau * k / n, 0.98).x, rim(math.tau * k / n, 0.98).z) for k in range(n)], 0.0, 0.055, "home_water")
    rnd = random.Random(12)
    for k in range(23):
        c = rim(math.tau * (k + rnd.uniform(-0.15, 0.15)) / 23, 1.04)
        s = rnd.uniform(0.27, 0.40)
        stone(p, (c.x, 0.055, c.z), (s, s * rnd.uniform(0.42, 0.62), s * 0.85), ("home_stone", "concrete", "home_stone_dark")[k % 3], k)
    for x, z, r, a in ((-0.45, -0.18, 0.20, 0.4), (-0.18, 0.20, 0.16, 2.0), (0.62, -0.22, 0.18, 3.5), (-0.72, 0.12, 0.13, 5.0)):
        pad = [(x + math.cos(a + t) * r, z + math.sin(a + t) * r) for t in (0.25 + (math.tau - 0.5) * k / 11 for k in range(12))] + [(x, z)]
        deck(p, pad, 0.055, 0.066, LEAF)
    for x, z in ((-0.42, -0.16), (0.64, -0.24)):
        bloom(p, (x, 0.075, z), 0.11, "white", "home_sun", 7)
        bloom(p, (x, 0.095, z), 0.075, "home_pink", "home_sun", 6)
    for x, z, a in ((0.18, -0.20, 0.5), (0.36, 0.18, 2.6)):                                     # Goldfische knapp unter der Oberfläche
        d, e = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
        o = Vector((x, 0.058, z))
        pts = [o + d * 0.13, o + d * 0.06 + e * 0.045, o - d * 0.06 + e * 0.025, o - d * 0.17 + e * 0.05, o - d * 0.13, o - d * 0.17 - e * 0.05, o - d * 0.06 - e * 0.025, o + d * 0.06 - e * 0.045]
        deck(p, [(v.x, v.z) for v in pts], 0.055, 0.0585, "home_orange")
        puff(p, o + d * 0.065, 0.018, "white", 1, 0.3)
    for k in range(13):                                                        # Schilf hinten rechts
        a = 0.55 + k * 0.055
        c = rim(a, 0.90 + 0.14 * (k % 3) / 2)
        h = 0.62 + 0.30 * ((k * 7) % 5) / 4
        lean = Vector((rnd.uniform(-0.09, 0.09), h, rnd.uniform(-0.06, 0.06)))
        for t in range(2):
            leaf(p, (c.x, 0.05, c.z), (c.x + rnd.uniform(-0.16, 0.16), h * rnd.uniform(0.6, 0.95), c.z + rnd.uniform(-0.12, 0.12)), 0.045, LEAF_DARK if t else LEAF, 0.03)
        if k % 3 == 0:
            pole(p, (c.x, 0.05, c.z), Vector((c.x, 0.0, c.z)) + lean, 0.007, LEAF_DARK, 4)
            p.rod(Vector((c.x, 0.0, c.z)) + lean * 0.90, Vector((c.x, 0.0, c.z)) + lean * 1.12, 0.022, "home_timber", seg=7, r=0.006)
    p.build(42)


def porch_swing():
    """Hollywoodschaukel mit gestreiftem Dach. 2,0 × 1,85 × 1,25, Blick nach vorn."""
    p = Model("porch_swing")
    for s in (-1, 1):
        x = s * 0.95
        p.tube(curve([(x, 0.02, -0.56), (x, 0.9, -0.16), (x, 1.66, 0.0), (x, 1.66, 0.04), (x, 0.9, 0.24), (x, 0.02, 0.60)], 3), 0.026, "ink", seg=6)
        pole(p, (x, 0.45, -0.37), (x, 0.45, 0.42), 0.018, "ink", 6)
        for z in (-0.20, 0.27):                                                # Ketten
            pole(p, (s * 0.90, 1.64, 0.02), (s * 0.80, 0.60 if z < 0 else 0.98, z), 0.008, "steel", 4)
        p.tube(curve([(s * 0.80, 0.44, 0.22), (s * 0.80, 0.62, 0.18), (s * 0.80, 0.66, -0.08), (s * 0.80, 0.58, -0.28), (s * 0.80, 0.42, -0.28)], 2), 0.018, "ink", seg=6)
    p.cyl((0, 1.66, 0.02), 0.024, 1.92, "ink", "x", seg=8, r=0.0)
    p.cyl((0, 0.03, 0.60), 0.020, 1.92, "ink", "x", seg=6, r=0.0)
    n = 7                                                                      # Polster in Streifen
    for k in range(n):
        x = -0.78 + 1.56 * (k + 0.5) / n
        m = "tint" if k % 2 == 0 else "white"
        p.box((x, 0.445, -0.02), (1.56 / n + 0.004, 0.10, 0.50), m, 0.028, rot=(0.08, 0, 0), seg=1)
        p.box((x, 0.755, 0.275), (1.56 / n + 0.004, 0.56, 0.09), m, 0.028, rot=(0.22, 0, 0), seg=1)
    p.cyl((0, 0.385, -0.25), 0.018, 1.62, "ink", "x", seg=6, r=0.0)
    p.cyl((0, 0.385, 0.20), 0.018, 1.62, "ink", "x", seg=6, r=0.0)
    p.box((-0.52, 0.60, 0.12), (0.36, 0.30, 0.12), "home_sun", 0.05, rot=(0.35, 0.2, 0.15), seg=2)                    # Kissen
    # Dach mit Volant
    for k in range(9):
        x0, x1 = -1.06 + 2.12 * k / 9, -1.06 + 2.12 * (k + 1) / 9
        m = "tint" if k % 2 == 0 else "white"
        prof = [(1.60, -0.62), (1.775, -0.60), (1.84, 0.0), (1.775, 0.62), (1.60, 0.64)]
        for a, b in zip(prof, prof[1:]):
            bm = bmesh.new()
            for flip, dy in ((False, 0.0), (True, -0.014)):
                vs = [bm.verts.new(v) for v in ((x0, a[0] + dy, a[1]), (x0, b[0] + dy, b[1]), (x1, b[0] + dy, b[1]), (x1, a[0] + dy, a[1]))]
                bm.faces.new(list(reversed(vs)) if flip else vs)
            p.merge(bm, m)
    p.build(40)


def wind_chime():
    """Windspiel an einem Hirtenstab. 1,85 hoch."""
    p = Model("wind_chime")
    p.tube(curve([(0, 0.0, 0), (0, 0.9, 0), (0.0, 1.55, 0), (0.06, 1.80, 0), (0.20, 1.84, 0), (0.30, 1.72, 0), (0.27, 1.62, 0)], 4), 0.013, "ink", seg=6)
    p.tube(curve([(0.0, 1.35, 0), (-0.07, 1.42, 0), (-0.05, 1.50, 0), (0.0, 1.47, 0)], 3), 0.008, "ink", seg=5)
    c = Vector((0.275, 1.45, 0))
    p.turned([(-0.012, 0.0), (-0.012, 0.088), (0.012, 0.088), (0.014, 0.0)], "home_timber", c, "y", 14)
    for k in range(3):
        a = math.tau * k / 3
        pole(p, c + Vector((math.cos(a) * 0.07, 0.01, math.sin(a) * 0.07)), (0.272, 1.62, 0), 0.0028, "ink", 3)
    for k in range(6):
        a = math.tau * k / 6
        o = c + Vector((math.cos(a) * 0.066, 0, math.sin(a) * 0.066))
        h = 0.26 + 0.045 * k
        pole(p, o, o - Vector((0, 0.05, 0)), 0.0025, "ink", 3)
        p.cyl(o - Vector((0, 0.05 + h / 2, 0)), 0.0125, h, "steel", "y", seg=7, r=0.0)
    pole(p, c, c - Vector((0, 0.62, 0)), 0.0025, "ink", 3)
    p.cyl(c - Vector((0, 0.22, 0)), 0.034, 0.016, "home_timber", "y", seg=10, r=0.0)
    with p.placed(Matrix.Translation(c - Vector((0, 0.68, 0)))) as q:           # Windfahne als Blatt
        q.plate([(0, 0.08), (0.045, 0.01), (0, -0.09), (-0.045, 0.01)], "tint", -0.004, 0.004, 0.012, 2)
    p.build()


def no_hum_sign():
    """Schild „No humming“ mit durchgestrichener Welle. 0,8 × 1,35."""
    p = Model("no_hum_sign")
    board_rod(p, (0, 0, 0.03), (0, 1.36, 0.03), 0.07, 0.05, "home_timber")
    p.box((0, 1.00, -0.012), (0.80, 0.62, 0.035), "white", 0.012, seg=1)
    for y in (0.80, 1.21):
        p.cyl((0, y, -0.032), 0.012, 0.008, "steel", "z", seg=8, r=0.0)
    with p.on("-z", (0, 1.00, -0.0295)) as q:
        c = (0, 0.085)
        wave = []
        for k in range(25):
            t = -0.125 + 0.25 * k / 24
            wave.append((t, c[1] + math.sin(t * 50.0) * 0.045))
        band(q, wave, 0.022, "ink", 1)
        annulus(q, c, 0.150, 0.185, "home_red", 2)
        d = 0.168 * math.sqrt(0.5)
        band(q, [(-d, c[1] + d), (d, c[1] - d)], 0.034, "home_red", 3)
        text(q, "NO HUMMING", 0.105, "ink", 1, 0.016, (0, -0.195))
    p.build()


def band(q, pts, w, mat, layer):
    with q.placed(Matrix.Translation((0, 0, tech.PRINT * layer))) as f:
        stroke(f, pts, w, mat)


def annulus(q, c, r0, r1, mat, layer, n=28):
    band(q, [(c[0] + math.cos(math.tau * k / n) * (r0 + r1) / 2, c[1] + math.sin(math.tau * k / n) * (r0 + r1) / 2) for k in range(n + 1)], r1 - r0, mat, layer)


def stone_lantern():
    """Steinlaterne, brennt abends. 0,95 hoch."""
    p = Model("stone_lantern")
    s = "home_stone"
    p.turned([(0.0, 0.0), (0.0, 0.21), (0.06, 0.20), (0.10, 0.12), (0.38, 0.085), (0.43, 0.10), (0.47, 0.19), (0.53, 0.20), (0.54, 0.0)], s, (0, 0, 0), "y", 12)
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        board(p, (math.cos(a) * 0.145, 0.62, math.sin(a) * 0.145), (0.05, 0.18, 0.05), s, 0.008, rot=(0, -a, 0))
    p.cyl((0, 0.61, 0), 0.055, 0.12, "home_bulb", "y", seg=10, r=0.01)
    p.turned([(0.70, 0.0), (0.70, 0.27), (0.725, 0.285), (0.755, 0.24), (0.83, 0.12), (0.86, 0.06), (0.88, 0.07), (0.92, 0.055), (0.96, 0.0)], s, (0, 0, 0), "y", 12)
    p.build(40)


# --- An jedem Haus ----------------------------------------------------------------------------

def flower_bed():
    """Blumenrabatte mit Steineinfassung für die Hauswand. 2,2 × 0,65."""
    p = Model("flower_bed")
    deck(p, rect(0, 0, 2.10, 0.55), 0.0, 0.10, SOIL, 0.16, 3, 0.04)
    rnd = random.Random(21)
    border = [(-0.98 + 0.28 * k, -0.28) for k in range(8)] + [(1.06, -0.03), (-1.06, -0.03)]
    for i, (x, z) in enumerate(border):
        stone(p, (x, 0.045, z), (0.27, 0.14, 0.16) if abs(x) < 1.0 else (0.16, 0.14, 0.30), ("home_stone", "concrete")[i % 2], i + 40)
    for k in range(6):                                                         # hinten Stauden
        x, y = -0.85 + k * 0.34, 0.24 + 0.03 * (k % 2)
        puff(p, (x, y, 0.09), 0.185, LEAF_DARK if k % 2 else LEAF, 2, 1.0, 0.10, k)
        for a, q in ((0.4, 0.09), (2.2, 0.10), (4.0, 0.12), (5.2, 0.13)):
            a += k * 0.5
            d = Vector((math.cos(a) * q, 0, math.sin(a) * q - 0.05))
            d.y = math.sqrt(max(0.185 ** 2 - d.x ** 2 - d.z ** 2, 0.0)) + 0.004
            bloom(p, Vector((x, y, 0.09)) + d, 0.062, "tint" if (k + int(q * 100)) % 3 else "white", "home_sun", 5, d, False)
    for k in range(9):                                                         # vorn Polster
        x = -0.92 + k * 0.23
        puff(p, (x, 0.12, -0.14 + 0.02 * (k % 2)), 0.095, "home_salad" if k % 2 else LEAF, 2, 0.8, 0.1, k + 9)
        for j in range(2):
            a = j * 2.6 + k * 0.7
            puff(p, (x + math.cos(a) * 0.055, 0.19, -0.14 + math.sin(a) * 0.055), 0.021, ("tint_light", "home_sun", "white")[k % 3], 1, 0.8)
    p.build(42)


def flower_box():
    """Blumenkasten zum Anhängen unter ein Fenster: Rückseite (z = 0) an der Wand, Oberkante y = 0. 1,2 breit."""
    p = Model("flower_box")
    p.box((0, -0.10, -0.125), (1.20, 0.19, 0.21), "home_timber", 0.018, seg=1)
    p.box((0, -0.018, -0.125), (1.24, 0.035, 0.24), "wood", 0.008, seg=1)
    for s in (-1, 1):
        board(p, (s * 0.42, -0.15, -0.10), (0.03, 0.13, 0.20), "ink", 0.0)
    for k in range(8):
        x = -0.50 + k * 0.143
        puff(p, (x, 0.055 + 0.02 * (k % 2), -0.12), 0.092, LEAF if k % 2 else LEAF_DARK, 2, 0.95, 0.12, k)
        if k % 2:
            leaf(p, (x, 0.02, -0.21), (x + 0.03, -0.17, -0.27), 0.08, LEAF, 0.2)
        for j in range(3):
            a = j * 2.1 + k
            bloom(p, (x + math.cos(a) * 0.052, 0.135 + 0.018 * (j % 2), -0.14 + math.sin(a) * 0.05), 0.043, "tint" if (k + j) % 3 else "white", "home_sun", 5, (math.cos(a) * 0.3, 1, -0.8), False)
    p.build(42)


def doormat(name, body, size, mat, ink):
    """Fußmatte mit Aufdruck, lesbar für den, der zur Tür schaut. 0,8 × 0,48."""
    p = Model(name)
    deck(p, rect(0, 0, 0.80, 0.48), 0.0, 0.018, mat, 0.03, 2, 0.006)
    with p.placed(tech.face("+y", (0, 0.0182, 0)) @ Matrix.Rotation(math.pi, 4, "Z")) as q:
        for x, y, w, h in ((0, 0.205, 0.72, 0.012), (0, -0.205, 0.72, 0.012), (0.355, 0, 0.012, 0.41), (-0.355, 0, 0.012, 0.41)):
            q.quads([(x, y, w, h)], ink, tech.PRINT)
        text(q, body, size, ink, 1, 0.02)
    p.build()


def doormats():
    doormat("doormat_home", "127.0.0.1", 0.155, "home_timber", "ink")
    doormat("doormat_hi", "HELLO\nWORLD", 0.155, "home_red", "white")
    doormat("doormat_no", "SUDO\nKNOCK", 0.155, "dark", "home_sun")


def clothesline():
    """Wäscheleine mit Hemden, Laken und einer einsamen Socke. 3,6 × 0,95 × 1,8."""
    p = Model("clothesline")
    for s in (-1, 1):
        x = s * 1.72
        board_rod(p, (x, 0, 0), (x, 1.78, 0), 0.08, 0.08, "home_timber")
        board_rod(p, (x, 1.70, -0.45), (x, 1.70, 0.45), 0.07, 0.06, "home_timber")
        for e in (-1, 1):
            board_rod(p, (x, 1.42, 0), (x, 1.68, e * 0.26), 0.04, 0.035, "home_timber")

    def sag(x):
        return 1.74 - 0.10 * (1 - (x / 1.72) ** 2)
    for z in (-0.38, 0.0, 0.38):
        p.tube([(x, sag(x), z) for x in (-1.72, -1.0, -0.4, 0.4, 1.0, 1.72)], 0.005, "white", seg=4)
    shirt(p, -1.05, sag(-1.05), -0.38, "tint")
    shirt(p, 0.62, sag(0.62), -0.38, "home_sun", 0.8)
    cloth(p, -0.52, 0.12, lambda x: sag(x), 0.62, -0.38, "white", 0.4)
    trousers(p, 1.24, sag(1.24), -0.38, "home_blue")
    cloth(p, -1.30, 0.30, lambda x: sag(x), 0.92, 0.38, "white", 1.2)            # Laken
    cloth(p, 0.45, 1.05, lambda x: sag(x), 0.60, 0.38, "home_sky", 2.0)
    for x, m in ((-0.95, "home_red"), (-0.80, "home_red"), (0.55, "home_leaf")):  # Socken; die grüne hat keinen Partner
        sock(p, x, sag(x), 0.0, m)
    p.build(50)


def cloth(p, x0, x1, top, h, z, mat, phase, n=7, t=0.008):
    """Hängendes Tuch mit weichen Falten."""
    rings = []
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        rows = []
        for y in (0.0, 0.35, 0.7, 1.0):
            wave = math.sin(i * 1.5 + phase) * 0.028 * y + 0.03 * y
            rows.append((x, top(x) - h * y + (0.02 if y == 0.0 else 0.0), z + wave))
        rings.append([(a, b, c - t) for a, b, c in rows] + [(a, b, c + t) for a, b, c in reversed(rows)])
    p.loft(rings, mat)


def shirt(p, x, y, z, mat, s=1.0):
    """T-Shirt, an den Schultern geklammert."""
    half = [(0.06, 0.0), (0.17, 0.0), (0.33, -0.12), (0.26, -0.22), (0.18, -0.16), (0.185, -0.56), (0.0, -0.57)]
    outline = [(-0.06, 0.0), (0.0, -0.05)] + half + [(-a, b) for a, b in reversed(half[1:-1])]
    with p.placed(Matrix.Translation((x, y + 0.012, z)) @ Matrix.Rotation(0.07, 4, "X") @ Matrix.Scale(s, 4)) as q:
        q.plate(list(reversed(outline)), mat, -0.010, 0.010, 0.0)
    pegs(p, (x - 0.12 * s, x + 0.12 * s), y, z)


def trousers(p, x, y, z, mat):
    outline = [(-0.16, 0.0), (0.16, 0.0), (0.185, -0.78), (0.055, -0.78), (0.0, -0.26), (-0.055, -0.78), (-0.185, -0.78)]
    with p.placed(Matrix.Translation((x, y + 0.012, z)) @ Matrix.Rotation(0.05, 4, "X")) as q:
        q.plate(outline, mat, -0.012, 0.012, 0.02, 2)
    pegs(p, (x - 0.12, x + 0.12), y, z)


def sock(p, x, y, z, mat):
    with p.placed(Matrix.Translation((x, y + 0.01, z))) as q:
        q.plate([(-0.035, 0.0), (0.035, 0.0), (0.035, -0.14), (0.10, -0.19), (0.095, -0.235), (0.0, -0.235), (-0.035, -0.18)], mat, -0.010, 0.010, 0.015, 2)
        q.plate(rect(0, -0.02, 0.072, 0.03), "white", -0.012, 0.012)
    pegs(p, (x,), y, z)


def pegs(p, xs, y, z):
    for x in xs:
        board(p, (x, y + 0.005, z), (0.016, 0.07, 0.030), "wood", 0.0)


def doghouse():
    """Hundehütte „BYTE“ mit Bewohner und Napf. 0,95 × 0,95 × 1,2."""
    p = Model("doghouse")
    w, z0, z1, eave, top = 0.40, -0.42, 0.42, 0.58, 0.88
    gable = [(-w, 0.05), (w, 0.05), (w, eave), (0, top), (-w, eave)]
    p.plate(gable, "tint_light", z1 - 0.03, z1)
    for s in (-1, 1):
        p.box((s * (w - 0.015), 0.315, 0), (0.03, 0.53, z1 - z0 - 0.04), "tint_light", 0.0)
    r = 0.20
    arch = [(-r, 0.05), (-r, 0.36)] + [(-math.cos(math.pi * k / 10) * r, 0.36 + math.sin(math.pi * k / 10) * r) for k in range(1, 10)] + [(r, 0.36), (r, 0.05)]
    front = [(-w, 0.05), (-w, eave), (0, top), (w, eave), (w, 0.05)]
    p.plate(front[:3] + [(0, 0.56)] + list(reversed(arch[:6])), "tint_light", z0, z0 + 0.03)
    p.plate([(0, top)] + front[3:] + list(reversed(arch[6:])) + [(0, 0.56)], "tint_light", z0, z0 + 0.03)
    with p.on("-z", (0, 0, z0 - 0.004)) as q:
        stroke(q, [(-x, y) for x, y in arch], 0.035, "white")
    p.box((0, 0.045, 0), (0.86, 0.05, 0.88), "home_timber", 0.01, seg=1)
    p.box((0, 0.075, 0), (0.76, 0.012, 0.80), "ink", 0.0)
    p.box((0, 0.35, 0.30), (0.70, 0.50, 0.01), "ink", 0.0)
    for s in (-1, 1):
        with p.placed(Matrix.Translation((0, top + 0.035, -0.02)) @ Matrix.Rotation(-s * math.atan2(top - eave, w), 4, "Z")) as q:
            q.box((s * 0.285, 0, 0), (0.58, 0.04, 1.04), "tint", 0.010, seg=1)
    p.cyl((0, top + 0.045, -0.02), 0.035, 1.05, "tint", "z", seg=8, r=0.0)
    p.box((0, 0.665, z0 - 0.012), (0.27, 0.105, 0.02), "home_timber", 0.008, seg=1)
    with p.on("-z", (0, 0.665, z0 - 0.0222)) as q:
        text(q, "BYTE", 0.095, "white", 1, 0.02)
    dog(p, (0, 0.08, -0.34))
    p.turned([(0.0, 0.0), (0.0, 0.12), (0.07, 0.095), (0.075, 0.085), (0.04, 0.075), (0.04, 0.0)], "home_red", (0.42, 0.0, -0.72), "y", 14)
    for k in range(5):
        puff(p, (0.42 + math.cos(k * 1.3) * 0.045, 0.055, -0.72 + math.sin(k * 1.3) * 0.045), 0.024, "home_timber", 1, 0.8)
    p.build(40)


def dog(p, c):
    """Schlafender Hund: Kopf auf den Pfoten in der Türöffnung."""
    with p.placed(Matrix.Translation(Vector(c))) as q:
        puff(q, (0, 0.125, 0.10), 0.135, "home_fur", 2, 0.85)
        q.box((0, 0.085, -0.045), (0.12, 0.095, 0.15), "cream", 0.042, seg=2)
        puff(q, (0, 0.125, -0.118), 0.025, "ink", 2, 0.75)
        for s in (-1, 1):
            q.box((s * 0.125, 0.125, 0.085), (0.045, 0.165, 0.095), "home_timber", 0.02, rot=(0, 0, s * 0.32), seg=1)
            q.box((s * 0.058, 0.156, -0.022), (0.034, 0.007, 0.010), "ink", 0.003, rot=(0, 0, s * 0.25), seg=1)
            q.box((s * 0.085, 0.025, -0.10), (0.075, 0.05, 0.17), "home_fur", 0.022, seg=1)


def flamingo():
    """Plastikflamingo. 0,95 hoch, Blick nach vorn."""
    p = Model("flamingo")
    for s in (-1, 1):
        pole(p, (s * 0.025, 0.0, 0.05), (s * 0.03, 0.50, 0.02), 0.0075, "ink", 5)
    p.loft([[(math.cos(a) * w, y + math.sin(a) * h, z) for a in (math.tau * k / 10 for k in range(10))] for z, w, y, h in
            ((-0.17, 0.018, 0.60, 0.020), (-0.13, 0.065, 0.585, 0.065), (-0.03, 0.098, 0.565, 0.095), (0.08, 0.085, 0.575, 0.075), (0.18, 0.045, 0.61, 0.038), (0.25, 0.010, 0.645, 0.010))], "home_pink")
    for s in (-1, 1):                                                          # Flügel
        p.loft([[(s * (0.078 + 0.030 * math.sin(math.pi * t) + math.cos(a) * 0.022 * w), 0.60 - 0.02 * t + math.sin(a) * 0.062 * w - 0.03 * math.sin(math.pi * t), -0.09 + 0.33 * t) for a in (math.tau * k / 8 for k in range(8))]
                for t, w in ((0.0, 0.25), (0.15, 0.85), (0.4, 1.0), (0.7, 0.72), (1.0, 0.12))], "home_rose")
    p.tube(curve([(0, 0.61, -0.13), (0, 0.70, -0.21), (0, 0.80, -0.17), (0, 0.87, -0.09), (0, 0.93, -0.11), (0, 0.925, -0.18)], 3), 0.027, "home_pink", seg=8)
    puff(p, (0, 0.918, -0.185), 0.040, "home_pink", 2, 0.95)
    p.tube([(0, 0.912, -0.205), (0, 0.900, -0.250), (0, 0.870, -0.268)], 0.021, "white", seg=6)
    p.tube([(0, 0.872, -0.267), (0, 0.852, -0.266)], 0.016, "ink", seg=6)
    for s in (-1, 1):
        puff(p, (s * 0.034, 0.930, -0.200), 0.008, "ink", 1, 1.0)
    p.build(40)


def driveway():
    """Eine Platte der Einfahrt, 2,5 breit und 1,5 lang; mehrere hintereinander ergeben den Weg."""
    p = Model("driveway")
    for s in (-1, 1):
        deck(p, rect(s * 0.625, 0, 1.235, 1.485), -0.12, 0.035, "concrete", bevel=0.010)
    p.build()


def step_stones():
    """Trittsteine im Rasen, 2,0 lang entlang z."""
    p = Model("step_stones")
    rnd = random.Random(5)
    for k, (x, z) in enumerate(((0.05, -0.75), (-0.07, -0.25), (0.06, 0.25), (-0.04, 0.75))):
        r = 0.23
        pts = [(x + math.cos(a) * r * rnd.uniform(0.86, 1.1) * 1.15, z + math.sin(a) * r * rnd.uniform(0.86, 1.05) * 0.85) for a in (math.tau * j / 9 for j in range(9))]
        deck(p, pts, -0.10, 0.030, "home_stone" if k % 2 else "concrete", 0.05, 2, 0.012)
    p.build()


GARDENER = [veg_bed, tomatoes, sunflowers, pumpkins, greenhouse, gnome, gnome_coder, bird_house, wheelbarrow, watering_can]
QUIET = [pond, porch_swing, wind_chime, no_hum_sign, stone_lantern]
COMMON = [flower_bed, flower_box, doormats, clothesline, doghouse, flamingo, driveway, step_stones]
