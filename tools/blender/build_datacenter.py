"""Rechenzentrum neben dem Umspannwerk (Blender 4.2+/5.x, blender -b --factory-startup -P …).

Exportiert nach assets/models/datacenter.glb, Ursprung = Mitte des Gebäudebodens, Tor nach +Z. Jedes Teil
gehört zu einer Baustufe aus world/datacenter_plan.gd (STAGES); world/datacenter.gd blendet sie ein:
- slab:  Slab
- steel: Steel0…3 (je zwei Rahmen, von hinten nach vorn, am letzten hängen die Pfetten)
- walls: Wall0…3 (umlaufende Lagen Kassetten, von unten nach oben; gedithert, vorn ein Pixel-Blob)
- roof:  Openings (Tor, Portal, Fenster, Türen), Roof, RoofKit
- yard:  Yard (Hof, Ringfahrt, Plätze für Turbinen-Anhänger), Trafo, Chillers, Pipes; Fan je Lüfter einzeln
- done:  Room, Mains (Rohre, Stromschienen, Kabel), Control (Leitstand), Fittings, Lamps, Screen, Fence, Extras;
         Tap (Anschluss über einem belegten Platz) und Pole (Mast der Leitung zum Umspannwerk) einzeln
- nur während der Bauzeit: Site… (Bauzaun, Bauschild, Container, Kran, Bagger, Gerüst, Material)
Maße wie in world/datacenter_plan.gd; Kollisionen, Lichter und übersetzbare Texte baut das Spiel.
Vorschaubilder: -- --bilder <ordner> [Namen aus VIEWS]
"""

import importlib
import math
import os
import random
import sys

import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import swf_house as h

importlib.reload(lib)
importlib.reload(h)
from swf_house import SOFT, at, disc, facade, frame, plain, plate, poly, puff, put, quad, rect, rib_line, sheet, soft, turned

HX, HZ, H = 18.0, 14.0, 7.0
W = 0.3
OX, OZ = HX + W, HZ + W
DW, DH = 2.5, 4.0
FACE = 0.05                        # so weit stehen die Kassetten vor der Wand
COURSES = 4
CH = H / COURSES                   # Höhe einer Lage (zwei Reihen Kassetten)
NF, NS = 30, 24                    # Kassetten nebeneinander: vorn und an den Seiten
CW = OX * 2 / NF

# Reihen der Racks (DatacenterPlan)
COLS = (-11.55, -5.8, 5.8, 11.55)
LINES = [-12.4 + 3.9 * i for i in range(6)]

TRAFO = (-41.0, -24.0, -9.0, 7.0)
TANKS = (-5.0, 2.6)                # z der beiden Transformatoren
TANK_X = -35.6
CHILLERS = ((-39.0, 15.5), (-32.5, 15.5))
PADS = (24.0, 28.6, 33.2, 37.8)    # x der Anhängerplätze, Mitte bei z = 0
EDGE = (-44.0, 44.0, -24.0, 33.4)  # Grundstückszaun: x von/bis, z hinten/vorn
GATE = 6.5
STELE = (9.5, 33.4)

WINDOW = (-OX + CW * 2, -OX + CW * 8, CH * 0.5, CH * 1.5)
SIDE_DOOR = (CW * 3, CW * 4, 0.0, 2.3)

FRONT = at(0, 0, OZ)
BACK = at(0, 0, -OZ, math.pi)
RIGHT = at(OX, 0, 0, math.pi * 0.5)
LEFT = at(-OX, 0, 0, -math.pi * 0.5)

dice = random.Random(24)


# --- Fassade -------------------------------------------------------------------------------------

BLOB = ("..#####..",
        ".#######.",
        "##o###o##",
        "#########",
        "#########",
        ".##...##.")
BLOB_AT = (20, 6)                  # linke Spalte, oberste Reihe


def subtract(r, q):
    """Rechteck r ohne q, als bis zu vier Rechtecke."""
    x0, x1, y0, y1 = r
    a0, a1, b0, b1 = q
    if a0 >= x1 or a1 <= x0 or b0 >= y1 or b1 <= y0:
        return [r]
    m0, m1 = max(x0, a0), min(x1, a1)
    out = [(x0, a0, y0, y1), (a1, x1, y0, y1), (m0, m1, y0, b0), (m0, m1, b1, y1)]
    return [o for o in out if o[1] - o[0] > 0.07 and o[3] - o[2] > 0.07]


def cassettes(p, cells, z=0.0, deep=FACE):
    """Gefaste Blechkassetten, je Farbe ein Netz. cells: [((x0, x1, y0, y1), Material)]"""
    by = {}
    for r, mat in cells:
        if mat not in by:
            by[mat] = bmesh.new()
        bm = by[mat]
        g, c = 0.012, 0.03
        x0, x1, y0, y1 = r[0] + g, r[1] - g, r[2] + g, r[3] - g
        a = [bm.verts.new((x, y, z)) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))]
        b = [bm.verts.new((x, y, z + deep)) for x, y in ((x0 + c, y0 + c), (x1 - c, y0 + c), (x1 - c, y1 - c), (x0 + c, y1 - c))]
        bm.faces.new(b)
        for k in range(4):
            j = (k + 1) % 4
            bm.faces.new((a[k], a[j], b[j], b[k]))
    for mat, bm in by.items():
        p.merge(bm, mat)


def tone(row, accents=True):
    """Verlauf aus drei Tönen, unten dunkel, oben hell; dazwischen gewürfelt wie ein Pixelbild."""
    v = dice.random()
    if accents and v < 0.022:
        return "hall_ochre"
    if accents and v < 0.05:
        return "hall_teal"
    t = row / 7.0 * 2.3 - 0.2 + (dice.random() - 0.5) * 1.1
    return ("land_slate", "land_galv_dark", "land_galv")[max(0, min(2, round(t)))]


def skin_of(side, col, row):
    if side == "front":
        i, j = col - BLOB_AT[0], BLOB_AT[1] - row
        if 0 <= j < len(BLOB) and 0 <= i < len(BLOB[0]) and BLOB[j][i] != ".":
            return "white" if BLOB[j][i] == "o" else "dc_brand"
        return tone(row, i < -1)
    return tone(row)


# Name, Lage außen und innen, halbe Breite, Kassetten, Öffnungen (von außen gesehen)
SIDES = (("front", FRONT, at(0, 0, HZ, math.pi), OX, NF, [(-DW, DW, 0.0, DH), WINDOW, SIDE_DOOR]),
         ("back", BACK, at(0, 0, -HZ), OX, NF, [SIDE_DOOR]),
         ("right", RIGHT, at(HX, 0, 0, -math.pi * 0.5), OZ, NS, []),
         ("left", LEFT, at(-HX, 0, 0, math.pi * 0.5), OZ, NS, []))


def clipped(holes, y0, y1, m=1.0):
    """Öffnungen auf den Streifen y0…y1 beschnitten; m = -1 spiegelt sie für die Innenseite."""
    out = []
    for a, b, c, d in holes:
        if d > y0 + 1e-4 and c < y1 - 1e-4:
            x = sorted((a * m, b * m))
            out.append((x[0], x[1], max(c, y0), min(d, y1)))
    return out


def spans(a, b, holes):
    """Die Strecke a…b ohne die Breite der Öffnungen."""
    out = [(a, b)]
    for q in holes:
        out = [s for u, v in out for s in ((u, min(v, q[0])), (max(u, q[1]), v)) if s[1] - s[0] > 0.05]
    return out


def course(k):
    """Eine umlaufende Lage: außen Kassetten auf dunklem Grund, innen glatte Paneele, oben die Schnittkante."""
    p = lib.Part("Wall%d" % k)
    y0, y1 = CH * k, CH * (k + 1)
    for name, xf, wall, half, n, holes in SIDES:
        put(p, xf, facade, -half, half, y0, y1, clipped(holes, y0, y1), "ink", 0.0)
        w = half * 2 / n
        cells = []
        for col in range(n):
            for sub in range(2):
                parts = [(-half + w * col, -half + w * (col + 1), y0 + CH * 0.5 * sub, y0 + CH * 0.5 * (sub + 1))]
                for q in holes:
                    parts = [r for part in parts for r in subtract(part, q)]
                mat = skin_of(name, col, k * 2 + sub)
                cells += [(r, mat) for r in parts]
        put(p, xf, cassettes, cells)
        if k == 0:
            doors = [(q[0] - 0.02, q[1] + 0.02) for q in holes if q[2] <= 0.0]
            for a, b in spans(-half - 0.12, half + 0.12, doors):
                put(p, xf, sheet, [(0.05, 0.34), (0.1, 0.3), (0.12, 0.26), (0.12, 0.0)], a, b, "concrete")
        # Innenseite: unten dunkel, oben hell, dazwischen ein Streifen
        inner = half - W
        cut = clipped(holes, y0, y1, -1.0)
        put(p, wall, facade, -inner, inner, y0, y1, cut, "hall_navy" if k == 0 else "land_white", 0.0)
        m = round(inner * 2 / 3.0)
        for i in range(1, m):
            x = -inner + inner * 2 * i / m
            if not any(a - 0.05 < x < b + 0.05 for a, b, _, _ in cut):
                put(p, wall, quad, x - 0.012, x + 0.012, y0, y1, 0.003, "ink" if k == 0 else "land_galv_dark")
        for a, b in spans(-inner, inner, cut):
            if k == 0:
                put(p, wall, sheet, [(0.0, 0.2), (0.03, 0.18), (0.03, 0.0)], a, b, "ink")
            elif k == 1:
                put(p, wall, sheet, [(0.0, y0 + 0.1), (0.03, y0 + 0.08), (0.03, y0 - 0.06), (0.0, y0 - 0.08)], a, b, "hall_ochre")
        # Schnittkante mit der Dämmung, nur im Rohbau zu sehen
        for a, b in spans(-half, half, clipped(holes, y1 - 0.01, y1)):
            put(p, xf, sheet, [(0.0, y1 - 0.002), (-W, y1 - 0.002)], a, b, "land_yellow", "x", (0, 1, 0))
        for q in clipped(holes, y0, y1):
            put(p, xf, h.jamb, [(q[0], q[2]), (q[0], q[3]), (q[1], q[3]), (q[1], q[2])], -W, 0.0, "land_galv_dark")
    for x in (-OX, OX):
        for z in (-OZ, OZ):
            soft(p, (x, (y0 + y1) * 0.5, z), (0.22, CH + 0.002, 0.22), "land_slate", 0.03)
    p.build(SOFT)


def openings():
    """Tor mit Portal und Schildtafel, Fensterband des Leitstands, Nebentüren."""
    p = lib.Part("Openings")
    put(p, FRONT, frame, -DW, DW, 0.0, DH, [(0.0, -W), (0.0, 0.08), (0.02, 0.1), (0.22, 0.1), (0.24, 0.08), (0.24, 0.0)], "land_slate", bottom=False)
    for m in (-1, 1):
        x = m * (DW + 0.13)
        soft(p, (x, 0.62, OZ + 0.08), (0.26, 1.24, 0.13), "ind_yellow", 0.03)
        for i in range(4):
            y = 0.1 + i * 0.29
            put(p, at(0, 0, OZ + 0.147), poly, [(x - 0.11, y), (x + 0.11, y + 0.12), (x + 0.11, y + 0.25), (x - 0.11, y + 0.13)], 0.0, "ink")
        # Wangen des Portals mit Leuchtband und Laterne
        soft(p, (m * 3.5, 2.75, OZ + 0.5), (0.5, 5.5, 1.0), "dc_brand2", 0.09, seg=2)
        soft(p, (m * 3.5, 0.16, OZ + 0.5), (0.62, 0.32, 1.12), "concrete", 0.04)
        soft(p, (m * 3.235, 2.1, OZ + 0.9), (0.05, 3.5, 0.08), "dc_glow", 0.02)
        put(p, at(m * 4.35, 2.9, OZ + FACE), h.wall_lamp, "ink", "light", 1.7)
    soft(p, (0, 5.06, OZ + 0.5), (7.5, 1.36, 1.0), "dc_brand2", 0.09, seg=2)
    soft(p, (0, 5.06, OZ + 1.0), (6.9, 0.98, 0.08), "land_black", 0.03)
    soft(p, (0, 4.36, OZ + 0.86), (6.4, 0.06, 0.1), "dc_glow", 0.02)
    # Fensterband
    a, b, y0, y1 = WINDOW
    mid, w = (a + b) * 0.5, b - a
    put(p, at(mid, y0, OZ + FACE), h.window, w, y1 - y0, "window", "land_slate", 6, 1)
    put(p, at(mid, y0, OZ + FACE), h.jamb, [(-w * 0.5, 0.0), (-w * 0.5, y1 - y0), (w * 0.5, y1 - y0), (w * 0.5, 0.0)], -0.2, 0.0, "land_slate")
    plate(p, [(OZ + 0.04, y1 + 0.34), (OZ + 0.95, y1 + 0.16), (OZ + 0.95, y1 + 0.1), (OZ + 0.04, y1 + 0.22)], a - 0.3, b + 0.3, "hall_ochre", plane="zy", bevel=0.012)
    blinds(p, a, b, y0, y1)
    # Nebentür rechts neben dem Tor und Notausgang hinten
    cx = (SIDE_DOOR[0] + SIDE_DOOR[1]) * 0.5
    dw, dh = SIDE_DOOR[1] - SIDE_DOOR[0] - 0.02, SIDE_DOOR[3]
    for xf, light in ((FRONT, True), (BACK, False)):
        put(p, xf @ at(cx, 0, FACE), h.panel_door, dw, dh, "hall_teal", "land_slate", "window", "steel", 1, light)
        put(p, xf @ at(cx, 0, FACE), h.jamb, [(-dw * 0.5, 0.0), (-dw * 0.5, dh), (dw * 0.5, dh), (dw * 0.5, 0.0)], -0.2, 0.0, "land_slate")
        put(p, xf, plate, [(0.0, 2.86), (0.85, 2.68), (0.85, 2.62), (0.0, 2.74)], cx - 0.85, cx + 0.85, "land_slate", 0.0, "zy", 0.012)
        put(p, xf @ at(cx, 0, -W, math.pi), inside_door, dw, dh)
    p.build(SOFT)


def inside_door(p, w, t):
    quad(p, -w * 0.5, w * 0.5, 0.0, t, -0.02, "hall_teal")
    frame(p, -w * 0.5, w * 0.5, 0.0, t, h.casing(0.09, 0.04, 0.012, -0.04), "land_slate", bottom=False)
    soft(p, (0, 1.02, 0.05), (w - 0.2, 0.06, 0.05), "hall_red", 0.015)
    for m in (-1, 1):
        soft(p, (m * (w * 0.5 - 0.14), 1.02, 0.02), (0.06, 0.12, 0.08), "ink", 0.012)


def blinds(p, a, b, y0, y1):
    """Innenseite des Fensterbands: Zarge und halb gekippte Jalousie."""
    xf = at(0, 0, HZ, math.pi)
    put(p, xf, frame, -b, -a, y0, y1, h.casing(0.1, 0.05, 0.015, -0.12), "hall_oak")
    n = 14
    line = []
    for i in range(n):
        y = y0 + (y1 - y0) * i / n
        line += [(-0.1, y), (-0.045, y + (y1 - y0) / n * 0.86)]
    put(p, xf, sheet, line, -b, -a, "land_white")
    for i in range(1, 3):
        x = -b + (b - a) * i / 3
        put(p, xf, plain, (x, (y0 + y1) * 0.5, -0.03), (0.07, y1 - y0, 0.06), "hall_oak", "xXZ")


# --- Rohbau --------------------------------------------------------------------------------------

def quad_up(p, x0, x1, z0, z1, y, mat):
    sheet(p, [(z0, y), (z1, y)], x0, x1, mat, "x", (0, 1, 0))


def slab():
    p = lib.Part("Slab")
    quad_up(p, -OX, OX, -OZ, OZ, 0.004, "stain")
    for i in range(1, 6):
        x = -OX + OX * 2 * i / 6
        quad_up(p, x - 0.02, x + 0.02, -OZ, OZ, 0.007, "concrete")
    for z0, z1 in ((-OZ - 0.7, -OZ), (OZ, OZ + 0.7)):
        quad_up(p, -OX - 0.7, OX + 0.7, z0, z1, 0.02, "concrete")
    for m in (-1, 1):
        quad_up(p, *sorted((m * OX, m * (OX + 0.7))), -OZ, OZ, 0.02, "concrete")
    p.build(SOFT)


FRAMES = [-13.75, -9.2, -4.6, 0.0, 4.6, 9.2, 13.75]


def column(p, m):
    x = m * (HX - 0.17)
    for dz in (-0.14, 0.14):
        plain(p, (x, 3.2, dz), (0.3, 6.4, 0.035), "land_rust", "xXzZ")
    plain(p, (x, 3.2, 0), (0.05, 6.4, 0.26), "land_rust", "xX")
    soft(p, (x, 0.03, 0), (0.46, 0.05, 0.46), "land_slate", 0.01)
    plate(p, [(m * (HX - 0.3), 5.3), (m * (HX - 0.3), 6.05), (m * (HX - 1.2), 6.05)], -0.03, 0.03, "land_rust")


def truss(p):
    y0, y1 = 6.08, 6.86
    for y in (y0, y1):
        soft(p, (0, y, 0), (HX * 2 - 0.05, 0.12, 0.2), "land_rust", 0.02)
    n = 14
    for i in range(n):
        x0 = -HX + 0.3 + (HX * 2 - 0.6) * i / n
        x1 = -HX + 0.3 + (HX * 2 - 0.6) * (i + 1) / n
        a, b = ((x0, y0, 0), (x1, y1, 0)) if i % 2 == 0 else ((x0, y1, 0), (x1, y0, 0))
        p.rod(a, b, 0.05, "land_rust", seg=6, r=0.0)


def steel():
    for i, zs in enumerate((FRAMES[0:2], FRAMES[2:4], FRAMES[4:6], FRAMES[6:])):
        p = lib.Part("Steel%d" % i)
        for z in zs:
            for m in (-1, 1):
                put(p, at(0, 0, z), column, m)
            put(p, at(0, 0, z), truss)
        if i == 3:
            for k in range(9):
                plain(p, (-16.0 + k * 4.0, 6.95, 0), (0.1, 0.07, HZ * 2 - 0.1), "land_rust", "xXy")
            for m in (-1, 1):
                x = m * (HX - 0.1)
                for a, b in ((FRAMES[0], FRAMES[1]), (FRAMES[5], FRAMES[6])):
                    p.rod((x, 0.4, a), (x, 6.0, b), 0.022, "land_slate", seg=5, r=0.0)
                    p.rod((x, 6.0, a), (x, 0.4, b), 0.022, "land_slate", seg=5, r=0.0)
        p.build(SOFT)


def roof():
    p = lib.Part("Roof")
    x, z = OX + 0.28, OZ + 0.28
    y0, y1 = H - 0.05, H + 0.62
    ring = [(0.0, y0), (0.0, y1 - 0.04), (-0.04, y1), (-0.34, y1), (-0.34, H + 0.24)]
    for yaw, half, d in ((0.0, x, z), (math.pi, x, z), (math.pi * 0.5, z, x), (-math.pi * 0.5, z, x)):
        turn = at(0, 0, 0, yaw)
        put(p, turn, sheet, [(d + u, y) for u, y in ring], -half, half, "land_slate", "x", (0, 1, 1))
        put(p, turn, sheet, [(d - 0.36, y0), (d, y0)], -half, half, "land_slate", "x", (0, -1, 0))
        put(p, turn, sheet, [(d, y0 + 0.21), (d + 0.045, y0 + 0.17), (d + 0.045, y0 + 0.1), (d, y0 + 0.06)], -half, half, "dc_glow", "x", (0, 0, 1))
    quad_up(p, -x, x, -z, z, H + 0.26, "land_galv_dark")
    for i in range(11):
        plain(p, (-16.5 + i * 3.3, H + 0.275, 0), (0.06, 0.03, z * 2 - 0.7), "land_slate", "xXY")
    sheet(p, [(u, H - 0.01 - y) for u, y in rib_line(-HZ, HZ, 0.8, 0.05)], -HX, HX, "land_slate", "x", (0, -1, 0))
    p.build(SOFT)


def roof_kit():
    """Dachaufbauten: Lichtkuppeln, Abluft, Lüftungsgerät und der Feierabendplatz der Nachtschicht."""
    p = lib.Part("RoofKit")
    y = H + 0.26
    for cx in (-12.0, -4.0, 4.0, 12.0):
        soft(p, (cx, y + 0.12, 4.6), (2.4, 0.28, 1.5), "land_galv", 0.04)
        soft(p, (cx, y + 0.36, 4.6), (2.1, 0.3, 1.2), "window", 0.13, seg=2)
    for cx in (-14.0, -9.0, -4.0, 1.0):
        turned(p, [(0.42, y), (0.42, y + 0.5), (0.62, y + 0.54), (0.6, y + 0.9), (0.34, y + 1.08), (0.0, y + 1.12)], "land_galv", (cx, 0, -8.0), 18)
    soft(p, (9.6, y + 0.65, -8.0), (4.6, 1.3, 2.6), "land_galv_dark", 0.08, seg=2)
    for k in range(6):
        soft(p, (7.75 + k * 0.74, y + 0.68, -6.68), (0.56, 0.86, 0.06), "ink", 0.02)
    p.tube(rounded_path([(11.7, y + 0.6, -8.0), (14.0, y + 0.6, -8.0), (14.0, y - 0.1, -8.0)], 0.5), 0.3, "land_galv", seg=12)
    # Liegestuhl, Sonnenschirm, Kühlbox
    put(p, at(14.6, y, 9.6, 0.5), deck_chair)
    p.rod((13.4, y, 9.2), (13.4, y + 2.6, 9.2), 0.03, "land_white", seg=6, r=0.0)
    for k in range(8):
        a0, a1 = k * math.tau / 8, (k + 1) * math.tau / 8
        for up in (1, -1):
            bm = bmesh.new()
            f = bm.faces.new([bm.verts.new((13.4, y + 2.62 + 0.01 * up, 9.2))] + [bm.verts.new((13.4 + 1.35 * math.cos(a), y + 2.12 + 0.01 * up, 9.2 + 1.35 * math.sin(a))) for a in (a0, a1)])
            f.normal_update()
            if f.normal.y * up < 0.0:
                f.normal_flip()
            p.merge(bm, "land_red" if k % 2 else "land_white")
    soft(p, (15.7, y + 0.2, 9.0), (0.55, 0.4, 0.36), "land_blue", 0.04, seg=2)
    soft(p, (15.7, y + 0.43, 9.0), (0.58, 0.08, 0.39), "white", 0.03)
    p.build(SOFT)


def deck_chair(p):
    for m in (-1, 1):
        p.rod((m * 0.3, 0.0, 0.45), (m * 0.3, 0.95, -0.42), 0.022, "hall_oak", seg=6, r=0.0)
        p.rod((m * 0.3, 0.0, -0.4), (m * 0.3, 0.48, 0.5), 0.022, "hall_oak", seg=6, r=0.0)
    line = [(0.5, 0.48), (0.3, 0.3), (0.0, 0.26), (-0.25, 0.55), (-0.42, 0.95)]
    sheet(p, line, -0.28, 0.28, "land_orange", "x", (0, 1, 0.4))
    sheet(p, [(z, y - 0.012) for z, y in line], -0.28, 0.28, "land_orange", "x", (0, -1, -0.4))


# --- Hof -------------------------------------------------------------------------------------------

def slabs(p, x0, x1, z0, z1, nx, nz, mat="concrete", y=0.03, g=0.025):
    """Betonplatten mit Fugen."""
    quad_up(p, x0, x1, z0, z1, y - 0.012, "city_joint")
    for i in range(nx):
        for j in range(nz):
            a, b = x0 + (x1 - x0) * i / nx, x0 + (x1 - x0) * (i + 1) / nx
            c, d = z0 + (z1 - z0) * j / nz, z0 + (z1 - z0) * (j + 1) / nz
            plate(p, rect(a + g, b - g, c + g, d - g), y - 0.03, y, mat, plane="xz", bevel=0.012)


def flat(p, pts, y, mat):
    """Fläche am Boden aus Punkten (x, z)."""
    put(p, at(0, y, 0, 0, -math.pi * 0.5), poly, [(x, -z) for x, z in pts], 0.0, mat)


def yard():
    p = lib.Part("Yard")
    x0, x1, z0, z1 = EDGE
    # Vorhof aus Betonplatten, Ringfahrt ums Haus aus dunklem Asphalt
    slabs(p, -24.0, x1 - 0.4, OZ + 0.75, z1 + 2.0, 14, 4)
    for a, b, c, d in ((OX + 0.7, x1 - 0.4, z0 + 0.5, OZ + 0.75), (-23.8, OX + 0.7, z0 + 0.5, -OZ - 0.7), (-23.8, -OX - 0.7, -OZ - 0.7, OZ + 0.75)):
        quad_up(p, a, b, c, d, 0.018, "land_stone_dark")
    # Durchgezogene Linien und Pfeile der Ringfahrt
    for i in range(9):
        z = 13.0 - i * 3.6
        quad_up(p, 20.55, 20.67, z - 2.0, z, 0.022, "land_yellow")
    for x, z, yaw in ((-21.2, 8.0, math.pi), (-21.2, -7.0, math.pi), (4.0, -19.0, math.pi * 0.5), (-12.0, -19.0, math.pi * 0.5)):
        put(p, at(x, 0.022, z, yaw), flat, [(-0.14, 1.0), (0.14, 1.0), (0.14, -0.1), (0.5, -0.1), (0.0, -1.0), (-0.5, -0.1), (-0.14, -0.1)], 0.0, "land_white")
    # Vier Plätze für Turbinen-Anhänger: Betonstreifen, gelber Rahmen, Erdungsbolzen
    for x in PADS:
        for m in (-1, 1):
            quad_up(p, x + m * 0.95 - 0.36, x + m * 0.95 + 0.36, -3.9, 3.9, 0.024, "concrete")
            quad_up(p, *sorted((x + m * 1.72, x + m * 1.84)), -3.9, 3.9, 0.024, "hall_ochre")
            for z in (-3.9, 3.78):
                quad_up(p, *sorted((x + m * 1.25, x + m * 1.84)), z, z + 0.12, 0.024, "hall_ochre")
        turned(p, [(0.16, 0.0), (0.16, 0.03), (0.0, 0.035)], "land_galv", (x, 0.015, -2.6), 14)
    # Anschlusskasten an der Ostwand mit vier Steckern, darüber die Tafel (Text setzt das Spiel)
    soft(p, (OX + 0.3, 1.15, 0.0), (0.6, 2.3, 1.8), "hall_teal", 0.05, seg=2)
    soft(p, (OX + 0.36, 2.36, 0.0), (0.84, 0.1, 2.04), "land_slate", 0.03)
    for k in range(4):
        z = -0.6 + k * 0.4
        turned(p, [(0.13, 0.0), (0.13, 0.06), (0.09, 0.07), (0.09, 0.02), (0.0, 0.02)], ("ind_red", "ind_yellow", "ind_blue", "ind_red")[k], (OX + 0.6, 1.1, z), 14, "x")
        turned(p, [(0.03, 0.0), (0.026, 0.02), (0.0, 0.026)], "ai_glow_wafer", (OX + 0.6, 1.42, z), 8, "x")
    put(p, at(OX + 0.61, 1.86, 0.0, math.pi * 0.5), warning)
    put(p, at(OX + 0.06, 3.35, 0.0, math.pi * 0.5), plate, rect(-2.2, 2.2, -0.55, 0.55), 0.0, 0.05, "hall_ochre", 0.08, bevel=0.012)
    # Fahrspur vom Tor, Parkplätze, Abstellfläche für Pakete
    for m in (-1, 1):
        for k in range(6):
            quad_up(p, m * 2.7 - 0.07, m * 2.7 + 0.07, 16.2 + k * 3.0, 17.7 + k * 3.0, 0.034, "white")
    for i in range(6):
        quad_up(p, 28.0 + i * 2.8 - 0.06, 28.0 + i * 2.8 + 0.06, 27.2, 32.6, 0.034, "white")
    for a, b, c, d in ((4.0, 7.2, 15.1, 15.2), (4.0, 7.2, 17.9, 18.0), (4.0, 4.1, 15.2, 17.9), (7.1, 7.2, 15.2, 17.9)):
        quad_up(p, a, b, c, d, 0.034, "hall_ochre")
    # Fußspuren im einst frischen Beton: ein Blob, und die Katze ist hinterher
    for i in range(7):
        x, z = -8.0 + i * 0.62, 20.4 + 0.35 * math.sin(i * 0.7) + (0.16 if i % 2 else -0.16)
        put(p, at(x, 0.0335, z, -0.35 * math.cos(i * 0.7)), flat, [(0.16 * u, 0.1 * v) for u, v in disc(12, 1.0)], 0.0, "city_joint")
    for i in range(12):
        flat(p, disc(8, 0.05, -7.6 + i * 0.36, 21.6 - i * 0.07 + (0.07 if i % 2 else -0.07)), 0.0335, "city_joint")
    p.build(SOFT)


def bar_fence(p, a, b, height=2.2, mat="land_slate", step=0.22):
    """Stabgitterzaun von a nach b (x, z), Felder zu rund drei Metern."""
    a, b = Vector(a), Vector(b)
    d = b - a
    n = max(1, round(d.length / 3.0))
    length = d.length

    def draw(q):
        for i in range(n + 1):
            soft(q, (length * i / n, height * 0.5 + 0.03, 0), (0.08, height + 0.1, 0.08), mat, 0.015)
        for y in (0.18, height * 0.52, height - 0.12):
            plain(q, (length * 0.5, y, 0), (length, 0.04, 0.03), mat, "yYzZ")
        k = round(length / step)
        for i in range(k):
            plain(q, (length * (i + 0.5) / k, height * 0.5 + 0.02, 0), (0.022, height - 0.12, 0.01), mat, "zZ")
    put(p, at(a.x, 0, a.y, math.atan2(-d.y, d.x)), draw)


def warning(p):
    """Gelbes Warnschild mit Blitz, Blick nach +z, Mitte = Ursprung."""
    plate(p, rect(-0.24, 0.24, -0.3, 0.3), 0.0, 0.02, "ind_yellow", 0.03)
    plate(p, [(-0.19, -0.04), (0.19, -0.04), (0.0, 0.26)], 0.02, 0.026, "ink", 0.02)
    poly(p, [(-0.03, 0.02), (0.035, 0.085), (0.0, 0.09), (0.03, 0.18), (-0.04, 0.1), (-0.003, 0.092)], 0.028, "ind_yellow")
    for i in range(2):
        quad(p, -0.17, 0.17 - i * 0.08, -0.14 - i * 0.08, -0.1 - i * 0.08, 0.0215, "ink")


def bushing(p, c, s=1.0):
    """Keramikdurchführung mit Tellern."""
    prof = [(0.09 * s, 0.0)]
    for i in range(5):
        b = 0.05 + i * 0.15
        prof += [(0.075 * s, b * s), (0.17 * s, (b + 0.03) * s), (0.075 * s, (b + 0.1) * s)]
    prof += [(0.05 * s, 0.82 * s), (0.0, 0.83 * s)]
    turned(p, prof, "land_rust", c, 12)
    turned(p, [(0.055 * s, 0.8 * s), (0.055 * s, 0.98 * s), (0.0, 0.99 * s)], "copper", c, 8)


def transformer(p):
    """Leistungstransformator, Mitte am Boden, Kühlrippen an ±z."""
    soft(p, (0, 0.18, 0), (4.4, 0.36, 3.4), "concrete", 0.04)
    for z in (-0.8, 0.8):
        soft(p, (0, 0.44, z), (3.8, 0.16, 0.22), "land_slate", 0.02)
    soft(p, (0, 1.72, 0), (3.2, 2.4, 1.7), "hall_teal", 0.12, seg=2)
    soft(p, (0, 2.96, 0), (3.36, 0.14, 1.86), "land_slate", 0.04)
    for m in (-1, 1):
        for x in (-1.0, 0.0, 1.0):
            soft(p, (x, 1.7, m * 0.88), (0.1, 2.2, 0.08), "land_slate", 0.02)
        for i in range(12):
            soft(p, (-1.3 + i * 2.6 / 11, 1.72, m * 1.26), (0.09, 1.8, 0.56), "land_galv", 0.03)
        for y in (0.92, 2.52):
            p.rod((-1.45, y, m * 1.14), (1.45, y, m * 1.14), 0.07, "land_galv", seg=8, r=0.0)
    p.cyl((0.1, 3.72, -0.55), 0.34, 2.3, "land_galv", "x", seg=18, r=0.05)
    for x in (-0.7, 0.9):
        soft(p, (x, 3.2, -0.55), (0.1, 0.5, 0.36), "land_slate", 0.02)
    turned(p, [(0.11, 0.0), (0.11, 0.05), (0.0, 0.05)], "white", (1.25, 3.72, -0.55), 14, "x")
    for x in (-1.05, 0.0, 1.05):
        bushing(p, (x, 3.02, 0.25), 1.0)
    for x in (-1.2, -0.75, -0.3, 0.15):
        bushing(p, (x, 3.02, 0.72), 0.45)
    soft(p, (1.72, 1.6, 0.1), (0.3, 1.1, 0.8), "land_galv", 0.03)
    for k in range(3):
        turned(p, [(0.08, 0.0), (0.08, 0.02), (0.0, 0.02)], "white", (1.87, 1.9 - k * 0.24, 0.1), 12, "x")
    put(p, at(1.88, 1.2, 0.1, math.pi * 0.5), quad, -0.25, 0.25, -0.04, 0.04, 0.0, "ind_red")


def gantry(p):
    """Portal, an dem die Leitung vom Umspannwerk ankommt; Seile bei y = 6,15 und x = -2,2 / 0 / 2,2."""
    for m in (-1, 1):
        for d in (-1, 1):
            p.rod((m * 3.6, 0.0, d * 0.75), (m * 3.6, 7.2, d * 0.12), 0.09, "land_galv_dark", seg=8, r=0.0)
        for y, w in ((1.8, 0.6), (3.6, 0.44), (5.4, 0.28)):
            p.rod((m * 3.6, y, -w), (m * 3.6, y, w), 0.045, "land_galv_dark", seg=6, r=0.0)
        soft(p, (m * 3.6, 0.1, 0), (0.6, 0.2, 1.9), "concrete", 0.03)
    soft(p, (0, 7.2, 0), (7.8, 0.26, 0.36), "land_galv_dark", 0.04)
    for x in (-2.2, 0.0, 2.2):
        turned(p, [(0.0, -0.95), (0.05, -0.93), (0.05, -0.82), (0.14, -0.78), (0.05, -0.68), (0.14, -0.6), (0.05, -0.5), (0.14, -0.42), (0.05, -0.32), (0.04, 0.0)], "land_rust", (x, 7.1, 0), 12)


HOUSE = (-28.0, -1.0)              # Mitte des Schalthauses


def trafo():
    p = lib.Part("Trafo")
    x0, x1, z0, z1 = TRAFO
    quad_up(p, x0, x1, z0, z1, 0.014, "land_gravel")
    for c, s in (((x0, 0.06, (z0 + z1) * 0.5), (0.2, 0.14, z1 - z0)), ((x1, 0.06, (z0 + z1) * 0.5), (0.2, 0.14, z1 - z0)),
                 (((x0 + x1) * 0.5, 0.06, z0), (x1 - x0 + 0.2, 0.14, 0.2)), (((x0 + x1) * 0.5, 0.06, z1), (x1 - x0 + 0.2, 0.14, 0.2))):
        soft(p, c, s, "concrete", 0.03)
    for z in TANKS:
        put(p, at(TANK_X, 0, z), transformer)
    put(p, at(TANK_X, 0, z0 + 0.9), gantry)
    # Seile vom Portal hinab auf die Durchführungen
    for z in TANKS:
        for k in range(3):
            a, b = Vector((TANK_X - 2.2 + k * 2.2, 6.15, z0 + 0.9)), Vector((TANK_X - 1.05 + k * 1.05, 4.0, z + 0.25))
            p.tube([a.lerp(b, i / 8) + Vector((0, -0.45 * math.sin(math.pi * i / 8), 0)) for i in range(9)], 0.022, "ink", seg=5)
    # Brandschutzwand zwischen den Transformatoren
    soft(p, (TANK_X, 1.75, -1.2), (5.2, 3.5, 0.3), "concrete", 0.04)
    soft(p, (TANK_X, 3.54, -1.2), (5.36, 0.1, 0.44), "land_slate", 0.02)
    # Schalthaus mit Türen, Lüftung und Dach
    cx, cz = HOUSE
    soft(p, (cx, 0.2, cz), (4.0, 0.4, 8.4), "concrete", 0.04)
    soft(p, (cx, 1.75, cz), (3.4, 2.7, 7.8), "land_galv_dark", 0.06, seg=2)
    soft(p, (cx, 3.2, cz), (3.9, 0.24, 8.3), "land_slate", 0.06, seg=2)
    for i in range(6):
        z = cz - 3.1 + i * 1.24
        for m in (-1, 1):
            xf = at(cx + m * 1.7, 0, z, m * math.pi * 0.5)
            put(p, xf, plate, rect(-0.56, 0.56, 0.5, 2.85), 0.0, 0.05, "hall_ochre" if i == 4 and m > 0 else "land_galv", 0.03, bevel=0.012)
            put(p, xf, louvre, 0.0, 2.3)
            put(p, xf, soft, (0.42, 1.6, 0.07), (0.05, 0.24, 0.05), "ink", 0.012)
            put(p, xf, quad, -0.12, 0.12, 1.42, 1.48, 0.052, "ind_yellow")
    put(p, at(cx, 1.95, cz + 3.92), warning)
    # Kupferschienen vom Transformator ins Schalthaus, Kabelrinne ins Gebäude
    for z in TANKS:
        to = max(cz - 3.4, min(cz + 3.2, z))
        for k in range(3):
            y = 1.2 + k * 0.16
            p.tube(rounded_path([(TANK_X + 1.85, y, z), (TANK_X + 3.4, y, z), (TANK_X + 3.4, y, to), (cx - 1.6, y, to)] if abs(z - to) > 0.6 else [(TANK_X + 1.85, y, z), (cx - 1.6, y, to)], 0.3), 0.05, "copper", seg=6)
    for i in range(6):
        soft(p, (-25.8 + i * 0.4, 0.05, -1.0), (0.38, 0.1, 1.5), "land_stone", 0.02)
    quad_up(p, -23.8, -OX - 0.5, -1.75, -0.25, 0.022, "land_galv_dark")
    soft(p, (-OX - 0.28, 1.1, -1.0), (0.5, 2.2, 1.6), "land_galv_dark", 0.05)
    # Zaun, das Tor zur Ringfahrt
    bar_fence(p, (x0, z1), (x0, z0))
    bar_fence(p, (x0, z0), (x1, z0))
    bar_fence(p, (x1, z0), (x1, 3.6))
    put(p, at(x1, 0, 5.3), lambda q: bar_fence(q, (0.0, 1.6), (0.0, -1.6), 2.05, "hall_ochre"))
    bar_fence(p, (x0, z1), (x1, z1))
    for xf in (at(-27.8, 1.35, z1 + 0.05), at(-37.8, 1.35, z1 + 0.05), at(x1 + 0.05, 1.35, -5.0, math.pi * 0.5), at(x0 - 0.05, 1.35, 1.0, -math.pi * 0.5)):
        put(p, xf, warning)
    p.build(SOFT)


def louvre(p, x, y):
    for i in range(4):
        soft(p, (x, y - i * 0.09, 0.06), (0.7, 0.05, 0.03), "land_slate", 0.01, (0.4, 0, 0))


FANS = []                          # Mitten der Lüfter, stehen als „fans“ in den Extras


def chiller(p, x, cz):
    """Freikühler: Rahmen, schräge Register, Deck mit sechs Lüftern."""
    w, d, top = 5.0, 7.6, 3.0
    soft(p, (x, 0.12, cz), (w + 0.6, 0.24, d + 0.6), "concrete", 0.04)
    for ix in (-1, 0, 1):
        for iz in (-1, 1):
            soft(p, (x + ix * (w * 0.5 - 0.1), 0.62, cz + iz * (d * 0.5 - 0.15)), (0.18, 0.8, 0.18), "land_slate", 0.02)
    soft(p, (x, 1.0, cz), (w, 0.2, d), "land_slate", 0.03)
    for m in (-1, 1):
        lo, hi = (x + m * (w * 0.5 - 0.55), 1.1), (x + m * (w * 0.5 - 0.05), 2.62)
        sheet(p, [lo, hi], cz - d * 0.5 + 0.1, cz + d * 0.5 - 0.1, "land_galv_dark", "z", (m, 0, 0))
        for i in range(24):
            t = cz - d * 0.5 + 0.22 + (d - 0.44) * i / 23
            p.rod((lo[0] + m * 0.03, lo[1], t), (hi[0] + m * 0.03, hi[1], t), 0.03, "land_galv", seg=4, r=0.0)
    for iz in (-1, 1):
        z = cz + iz * d * 0.5
        plate(p, [(x - w * 0.5 + 0.55, 1.1), (x + w * 0.5 - 0.55, 1.1), (x + w * 0.5 - 0.05, 2.62), (x - w * 0.5 + 0.05, 2.62)], z - 0.06, z + 0.06, "hall_teal", 0.05, bevel=0.015)
    soft(p, (x, top - 0.18, cz), (w + 0.1, 0.38, d + 0.1), "land_galv", 0.05, seg=2)
    for ix in (-1, 1):
        for k in range(3):
            c = (x + ix * 1.22, top, cz + (k - 1) * 2.45)
            turned(p, [(1.16, 0.0), (1.12, 0.26), (1.04, 0.28), (1.0, 0.1), (1.0, 0.02)], "land_slate", c, 28)
            turned(p, [(1.0, 0.03), (0.0, 0.03)], "ink", c, 28)
            for r in (0.36, 0.68):
                turned(p, [(r + 0.024, 0.27), (r + 0.012, 0.285), (r, 0.27)], "land_galv", c, 24)
            for q in range(4):
                a = q * math.pi * 0.25 + 0.2
                u = Vector((math.cos(a), 0, math.sin(a))) * 1.05
                e = Vector(c) + Vector((0, 0.27, 0))
                p.rod(e + u, e - u, 0.014, "land_galv", seg=4, r=0.0)
            FANS.extend([round(c[0], 3), round(c[1] + 0.13, 3), round(c[2], 3)])
    # Schaltschrank am vorderen Ende
    soft(p, (x - 1.2, 1.85, cz + d * 0.5 + 0.16), (0.9, 1.2, 0.24), "land_galv", 0.03)
    turned(p, [(0.1, 0.0), (0.1, 0.03), (0.0, 0.03)], "white", (x - 1.2, 2.1, cz + d * 0.5 + 0.28), 14, "z")


def chillers():
    p = lib.Part("Chillers")
    quad_up(p, -42.4, -28.6, 10.9, 20.1, 0.012, "land_gravel")
    for x, z in CHILLERS:
        chiller(p, x, z)
    ob = p.build(SOFT)
    ob["fans"] = [float(v) for v in FANS]
    p = lib.Part("Fan")
    turned(p, [(0.2, -0.06), (0.2, 0.06), (0.14, 0.1), (0.0, 0.11)], "land_galv", seg=14)
    for k in range(5):
        put(p, at(0, 0, 0, k * math.tau / 5), soft, (0.55, 0.0, 0.0), (0.78, 0.03, 0.34), "land_white", 0.012, (0.42, 0, 0))
    p.build(SOFT)


def rounded_path(pts, r, seg=4):
    """Ecken eines Rohrwegs ausrunden."""
    pts = [Vector(q) for q in pts]
    out = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        u, v = a - b, c - b
        s, e = b + u.normalized() * min(r, u.length * 0.49), b + v.normalized() * min(r, v.length * 0.49)
        for i in range(seg + 1):
            t = i / seg
            out.append(s.lerp(b, t).lerp(b.lerp(e, t), t))
    out.append(pts[-1])
    return out


def pipe_run(p, pts, r, mat, bands=True):
    p.tube(rounded_path(pts, r * 2.2), r, mat, seg=12)
    for a, b in zip(pts, pts[1:]) if bands else ():
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        n = int((b - a).length // 3.0)
        for i in range(n):
            c = a.lerp(b, (i + 0.5) / n)
            p.rod(c - d * 0.05, c + d * 0.05, r * 1.22, "land_galv", seg=12, r=0.0)


COLD, WARM = "ai_hose_cold", "ai_hose_warm"
PIPE_Z = (9.3, 9.92)               # Kalt und warm zwischen Trafo und Freikühlern
ENTRY_Y = 4.35


def pipes():
    """Kalt- und Warmwasser zwischen Freikühlern und Haus, über der Ringfahrt auf einer Brücke."""
    p = lib.Part("Pipes")
    for k, mat in enumerate((COLD, WARM)):
        z = PIPE_Z[k]
        pipe_run(p, [(-41.4, 0.62, z), (-25.4 + k * 0.6, 0.62, z), (-25.4 + k * 0.6, ENTRY_Y, z), (-OX + 0.05, ENTRY_Y, z)], 0.2, mat)
        for x, _ in CHILLERS:
            cx = x - 1.3 + k * 2.6
            pipe_run(p, [(cx, 0.62, z), (cx, 1.5, z), (cx, 1.5, 11.75)], 0.15, mat, False)
            turned(p, [(0.26, 0.0), (0.26, 0.05), (0.2, 0.06), (0.2, 0.0)], "ind_yellow", (cx, 1.02, z), 14)
    for x in (-40.6, -36.4, -32.0, -28.0):
        soft(p, (x, 0.2, 9.61), (0.22, 0.4, 1.3), "concrete", 0.03)
    # Stütze und Fachwerkbrücke über der Fahrt, Durchfahrtshöhe 3,9 m mit gestreiftem Balken
    for dz in (-0.75, 0.75):
        p.rod((-24.3, 0.0, 9.61 + dz), (-24.3, 4.0, 9.61 + dz), 0.07, "land_slate", seg=8, r=0.0)
        soft(p, (-21.4, 4.04, 9.61 + dz), (6.1, 0.12, 0.08), "land_slate", 0.015)
    for i in range(8):
        soft(p, (-24.3 + i * 0.83, 4.04, 9.61), (0.08, 0.08, 1.5), "land_slate", 0.01)
        soft(p, (-24.0 + i * 0.74, 3.9, 10.42), (0.37, 0.16, 0.04), "ind_yellow" if i % 2 else "ink", 0.01)
    soft(p, (-OX - 0.08, ENTRY_Y, 9.61), (0.14, 0.9, 1.5), "land_slate", 0.03)
    p.build(SOFT)


# --- Innenraum --------------------------------------------------------------------------------------

def room():
    p = lib.Part("Room")
    quad_up(p, -HX, HX, -HZ, HZ, 0.0085, "city_joint")
    nx, nz, g = 8, 6, 0.008
    for i in range(nx):
        for j in range(nz):
            x0, x1 = -HX + HX * 2 * i / nx, -HX + HX * 2 * (i + 1) / nx
            z0, z1 = -HZ + HZ * 2 * j / nz, -HZ + HZ * 2 * (j + 1) / nz
            plate(p, rect(x0 + g, x1 - g, z0 + g, z1 - g), -0.008, 0.012, "sheetfloor", plane="xz", bevel=0.003)
    quad_up(p, -DW + 0.02, DW - 0.02, HZ - 0.01, OZ + 0.02, 0.011, "sheetfloor")
    # Fahrgasse: dunkler Belag, gestreifte Ränder, Pfeile
    quad_up(p, -2.5, 2.5, -HZ + 1.65, HZ, 0.0135, "land_galv_dark")
    for m in (-1, 1):
        quad_up(p, m * 2.62 - 0.12, m * 2.62 + 0.12, -HZ + 1.65, HZ, 0.0145, "hall_ochre")
        for i in range(48):
            z = -HZ + 1.75 + i * 0.55
            flat(p, [(m * 2.62 - 0.12, z), (m * 2.62 + 0.12, z + 0.12), (m * 2.62 + 0.12, z + 0.3), (m * 2.62 - 0.12, z + 0.18)], 0.0155, "ink")
    for z in (8.0, -1.0):
        flat(p, [(-0.12, z + 0.7), (0.12, z + 0.7), (0.12, z - 0.1), (0.4, z - 0.1), (0.0, z - 0.75), (-0.4, z - 0.1), (-0.12, z - 0.1)], 0.0155, "land_white")
    # Kalt- und Warmgang vor und hinter den Reihen
    for z in LINES:
        for m in (-1, 1):
            a, b = sorted((m * 3.0, m * 14.4))
            quad_up(p, a, b, z + 0.98, z + 1.06, 0.0145, COLD)
            quad_up(p, a, b, z - 1.06, z - 0.98, 0.0145, WARM)
    p.build(SOFT)


def mains():
    """Verteilung unter der Decke: Wasser quer über jede Reihe, Stromschienen, Glasfaserbahnen über der Gasse."""
    p = lib.Part("Mains")
    by = 3.86
    for k, mat in enumerate((COLD, WARM)):
        x = -16.55 - k * 0.55
        pipe_run(p, [(-HX - 0.02, ENTRY_Y, PIPE_Z[k]), (x, ENTRY_Y, PIPE_Z[k]), (x, ENTRY_Y, LINES[0] - 0.7)], 0.2, mat)
        for line in LINES:
            bz = line - 0.62 + k * 0.34
            pipe_run(p, [(x, ENTRY_Y, bz), (x, by, bz), (14.0, by, bz)], 0.085, mat, False)
            p.rod((13.98, by, bz), (14.05, by, bz), 0.105, "land_galv", seg=10, r=0.008)
            vx = x + 0.75 + k * 0.1
            p.rod((vx, by, bz), (vx, by + 0.15, bz), 0.02, "land_galv", seg=6, r=0.0)
            turned(p, [(0.15, 0.0), (0.15, 0.04), (0.11, 0.05), (0.11, 0.0)], "ind_yellow", (vx, by + 0.13, bz), 12)
            for cx in COLS:
                px = cx - 0.5 + k * 0.34
                p.rod((px, by, bz), (px, 3.3, bz), 0.045, mat, seg=8, r=0.0)
                p.rod((px, 3.36, bz), (px, 3.26, bz), 0.07, "land_galv", seg=8, r=0.0)
    soft(p, (HX - 0.44, 3.62, (LINES[0] + LINES[-1]) * 0.5 + 0.18), (0.16, 0.24, LINES[-1] - LINES[0] + 0.3), "ind_orange", 0.02)
    for li, line in enumerate(LINES):
        # Stromschiene mit einem Abgangskasten je Platz
        z = line + 0.18
        soft(p, (1.25, 3.62, z), (32.7, 0.2, 0.13), "ind_orange", 0.02)
        for m in (-1, 1):
            for i in range(5):
                plain(p, (m * (3.4 + i * 2.8), 3.62, z), (0.07, 0.23, 0.16), "land_slate")
        for cx in COLS:
            soft(p, (cx + 0.7, 3.42, z), (0.5, 0.3, 0.3), "land_slate", 0.03)
            put(p, at(cx + 0.7, 3.42, z + 0.152), quad, -0.06, 0.06, -0.02, 0.02, 0.0, "ai_led")
        for x in (-14.6, -8.7, -2.9, 2.9, 8.7, 14.6):
            for dz in (-0.72, 0.3):
                p.rod((x, 3.7, line + dz), (x, 6.0, line + dz), 0.014, "land_galv", seg=5, r=0.0)
            soft(p, (x, 3.74, line - 0.21), (0.06, 0.05, 1.12), "land_galv", 0.01)
        # Glasfaser von der Bahn über der Gasse zu den Reihen
        for m in (-1, 1):
            mat = ("ai_fiber_a", "ai_fiber_c", "ai_fiber_d")[li % 3]
            z = line + 0.5
            p.tube(rounded_path([(m * 1.5, 5.04, z - 0.5), (m * 2.05, 5.04, z), (m * 3.4, 4.1, z), (m * 14.0, 4.1, z)], 0.3), 0.045, mat, seg=8)
            soft(p, (m * 14.1, 4.1, z), (0.34, 0.2, 0.2), "land_slate", 0.025)
    for m in (-1, 1):
        x = m * 1.5
        for e in (-0.3, 0.3):
            plain(p, (x + e, 5.02, -0.6), (0.02, 0.12, 25.6), "land_galv", "xXyY")
        for i in range(43):
            plain(p, (x, 4.97, -13.2 + i * 0.6), (0.6, 0.02, 0.05), "land_galv", "yYzZ")
        for k, mat in enumerate(("ai_fiber_a", "ai_fiber_b", "ai_fiber_d", "ai_fiber_e", "ai_fiber_a")):
            pts = [(x - 0.2 + k * 0.1 + 0.025 * math.sin(i * 1.3 + k * 2.0), 5.02 + 0.012 * math.sin(i * 0.9 + k), -13.2 + i * 1.05) for i in range(25)]
            p.tube(pts, 0.036, mat, seg=6)
        for z in (-12.0, -7.0, -2.0, 3.0, 8.0):
            for e in (-0.36, 0.36):
                p.rod((x + e, 4.95, z), (x + e, 6.0, z), 0.012, "land_galv", seg=5, r=0.0)
    p.build(SOFT)


def tap():
    """Anschluss über einem belegten Platz: Schläuche und Stecker, Ursprung = Platzmitte am Boden, oben y = 3,3."""
    p = lib.Part("Tap")
    for k, mat in enumerate((COLD, WARM)):
        x, z = -0.5 + k * 0.34, -0.62 + k * 0.34
        p.tube(rounded_path([(x, 3.3, z), (x, 2.85, z), (x + 0.1, 2.6, -0.3), (x + 0.1, 2.2, -0.3)], 0.12), 0.05, mat, seg=8)
        p.rod((x, 3.2, z), (x, 3.08, z), 0.066, "land_galv", seg=8, r=0.0)
    for k in range(3):
        p.tube(rounded_path([(0.6 + k * 0.1, 3.3, 0.18), (0.6 + k * 0.1, 2.9, 0.18), (0.5 + k * 0.1, 2.6, 0.0), (0.5 + k * 0.1, 2.2, 0.0)], 0.12), 0.03, "ink", seg=6)
    p.build(SOFT)


def lamps():
    """Lichtbänder über Gasse und Rackreihen; die Lichter setzt world/datacenter.gd."""
    p = lib.Part("Lamps")
    for x in (-8.7, 0.0, 8.7):
        for z in (-9.6, -2.6, 4.4, 11.0):
            soft(p, (x, 5.67, z), (0.34, 0.12, 4.6), "land_slate", 0.03)
            soft(p, (x, 5.585, z), (0.24, 0.07, 4.5), "lamp", 0.03)
            for dz in (-1.9, 1.9):
                p.rod((x, 5.7, z + dz), (x, 6.04, z + dz), 0.012, "ink", seg=5, r=0.0)
    p.build(SOFT)


SCREEN_Y = 2.72                     # tief genug, dass keine Stromschiene die Zahlen verdeckt


def screen():
    """Lagetafel an der Rückwand: Rahmen, Bildfläche (dc_screen), Lautsprecher; Zahlen schreibt das Spiel."""
    p = lib.Part("Screen")
    y, z = SCREEN_Y, -HZ + 0.12
    soft(p, (0, y, z), (6.6, 2.84, 0.24), "land_black", 0.07, seg=2)
    put(p, at(0, y, z + 0.122), quad, -3.1, 3.1, -1.24, 1.24, 0.0, "dc_screen")
    for m in (-1, 1):
        soft(p, (m * 3.75, y + 0.2, z + 0.05), (0.5, 1.3, 0.34), "ink", 0.05)
        for up in (-0.08, 0.47):
            turned(p, [(0.17, 0.0), (0.13, 0.03), (0.0, 0.02)], "land_galv_dark", (m * 3.75, y + up, z + 0.222), 16, "z")
    # Podest mit rotem Teppich: Hier hält der Gründer seine Reden
    soft(p, (0, 0.1, -HZ + 0.85), (6.4, 0.2, 1.5), "hall_oak", 0.03)
    quad_up(p, -0.7, 0.7, -HZ + 0.15, -HZ + 1.58, 0.202, "hall_red")
    put(p, at(1.9, 0.2, -HZ + 1.1, 0.2), lectern)
    p.build(SOFT)


def lectern(p):
    plate(p, [(-0.28, 0.0), (0.28, 0.0), (0.34, 1.0), (-0.34, 1.0)], -0.2, 0.2, "hall_oak", 0.03, bevel=0.012)
    soft(p, (0, 1.06, 0.0), (0.8, 0.05, 0.52), "hall_oak", 0.015, (-0.25, 0, 0))
    p.tube([(0.2, 1.05, -0.05), (0.22, 1.25, -0.02), (0.12, 1.4, -0.12)], 0.01, "ink", seg=6)
    turned(p, [(0.0, -0.03), (0.025, -0.02), (0.028, 0.02), (0.0, 0.035)], "ink", (0.12, 1.42, -0.12), 10)
    soft(p, (-0.18, 1.12, 0.0), (0.2, 0.012, 0.28), "white", 0.004, (-0.25, 0.1, 0))


# --- Leitstand ---------------------------------------------------------------------------------------

CTRL = (-17.95, -7.4, 10.1)        # x von, x bis, Vorderkante z


def control():
    p = lib.Part("Control")
    x0, x1, z0 = CTRL
    mid, w = (x0 + x1) * 0.5, x1 - x0
    # Holzdielen auf dem Beton, Teppich, Brüstung mit Glas zur Halle
    plate(p, rect(x0, x1, z0, HZ - 0.02), 0.0, 0.05, "hall_oak", plane="xz", bevel=0.012)
    for i in range(18):
        quad_up(p, x0, x1 - 0.05, z0 + 0.1 + i * 0.215, z0 + 0.115 + i * 0.215, 0.0515, "hall_mud")
    # Fußleiste: verdeckt den Spalt, durch den Sonne unter der Wand hereinscheint
    soft(p, (mid, 0.13, HZ - 0.045), (w, 0.2, 0.07), "hall_oak", 0.015)
    soft(p, (x0 + 0.045, 0.13, (z0 + HZ) * 0.5), (0.07, 0.2, HZ - z0), "hall_oak", 0.015)
    put(p, at(-12.6, 0.052, 12.1, 0.06), carpet)
    soft(p, (mid, 0.5, z0), (w, 0.95, 0.14), "hall_navy", 0.03)
    soft(p, (mid, 1.0, z0), (w + 0.04, 0.07, 0.24), "hall_oak", 0.02)
    for i in range(6):
        soft(p, (x0 + 0.05 + (w - 0.1) * i / 5, 1.7, z0), (0.07, 1.4, 0.07), "land_slate", 0.012)
    soft(p, (mid, 2.42, z0), (w, 0.09, 0.1), "land_slate", 0.02)
    put(p, at(mid, 1.7, z0), plain, (0, 0, 0), (w - 0.1, 1.34, 0.012), "glass", "zZ")
    # Pult mit fünf Bildschirmen, zwei Drehstühle
    desk(p, -12.6, z0 + 0.95)
    put(p, at(-14.0, 0.05, z0 + 2.15, 0.35), swivel, "hall_teal")
    put(p, at(-11.1, 0.05, z0 + 2.3, -0.7), swivel, "hall_clay")
    # Feldbett der Nachtschicht am Fenster, Kaffeestation, Pflanzen, Pinnwand
    put(p, at(-16.2, 0.05, 13.35), cot)
    put(p, at(-8.6, 0.05, 13.55, math.pi), coffee_bar)
    put(p, at(-17.35, 0.05, 11.0), monstera, 1.5)
    put(p, at(-7.85, 0.05, 10.6), monstera, 1.1)
    put(p, at(-HX, 1.75, 12.2, math.pi * 0.5), corkboard)
    p.build(SOFT)


def carpet(p):
    plate(p, rect(-2.6, 2.6, -1.1, 1.1), 0.0, 0.012, "hall_clay", 0.12, "xz")
    plate(p, rect(-2.4, 2.4, -0.92, 0.92), 0.004, 0.015, "land_straw", 0.1, "xz")
    plate(p, rect(-2.1, 2.1, -0.68, 0.68), 0.006, 0.018, "hall_teal", 0.1, "xz")
    for i in range(5):
        x = -1.6 + i * 0.8
        flat(p, [(x - 0.22, 0), (x, -0.3), (x + 0.22, 0), (x, 0.3)], 0.0195, "land_straw")


def monitor(p, w, t, kind):
    """Bildschirm, Bild nach +z; Ursprung = Fuß auf dem Tisch."""
    soft(p, (0, 0.02, 0.0), (0.3, 0.02, 0.2), "ink", 0.006)
    soft(p, (0, 0.16, -0.03), (0.05, 0.28, 0.03), "ink", 0.008)
    soft(p, (0, 0.24 + t * 0.5, 0.0), (w, t, 0.05), "ink", 0.014)
    z, y = 0.0265, 0.24
    quad(p, -w * 0.5 + 0.02, w * 0.5 - 0.02, y + 0.02, y + t - 0.02, z, "hall_screen")
    if kind == 0:
        for i in range(7):
            top = (0.25 + 0.6 * abs(math.sin(i * 1.9))) * (t - 0.1)
            x = -w * 0.4 + i * w * 0.115
            quad(p, x, x + w * 0.08, y + 0.05, y + 0.05 + top, z + 0.001, "ai_glow_wafer" if i == 4 else "ai_led")
    elif kind == 1:
        for i in range(6):
            for j in range(4):
                x, v = -w * 0.42 + i * w * 0.145, y + 0.05 + j * t * 0.22
                quad(p, x, x + w * 0.11, v, v + t * 0.15, z + 0.001, "ai_glow_colossus" if (i * 7 + j * 3) % 11 == 0 else "ai_led")
    else:
        pts = [(-w * 0.42 + w * 0.84 * i / 12, y + t * (0.3 + 0.16 * math.sin(i * 1.1) + 0.022 * i)) for i in range(13)]
        for a, b in zip(pts, pts[1:]):
            poly(p, [(a[0], a[1] - 0.008), (b[0], b[1] - 0.008), (b[0], b[1] + 0.008), (a[0], a[1] + 0.008)], z + 0.001, "ai_glow_monolith")
        quad(p, -w * 0.42, -w * 0.1, y + t * 0.78, y + t * 0.86, z + 0.001, "ai_led")


def desk(p, cx, cz):
    """Geschwungenes Pult; man sitzt auf der Fensterseite und schaut in die Halle (-z)."""
    outer = [(-3.3, 0.75), (-3.0, -0.15), (-1.4, -0.55), (1.4, -0.55), (3.0, -0.15), (3.3, 0.75),
             (2.55, 0.9), (2.3, 0.5), (1.2, 0.22), (-1.2, 0.22), (-2.3, 0.5), (-2.55, 0.9)]
    plate(p, [(cx + x, cz + z) for x, z in outer], 0.76, 0.82, "hall_oak", 0.05, "xz", 0.015)
    for x, z, yaw in ((-2.75, 0.3, 0.35), (-1.3, -0.16, 0.1), (1.3, -0.16, -0.1), (2.75, 0.3, -0.35)):
        put(p, at(cx + x, 0, cz + z, yaw), soft, (0, 0.41, 0), (0.5, 0.72, 0.5), "land_slate", 0.03)
    for x, z, yaw, w, t, k in ((-2.65, 0.02, 0.62, 0.95, 0.56, 1), (-1.55, -0.32, 0.25, 1.0, 0.58, 0), (0.0, -0.4, 0.0, 1.5, 0.66, 2),
                               (1.55, -0.32, -0.25, 1.0, 0.58, 1), (2.65, 0.02, -0.62, 0.95, 0.56, 0)):
        put(p, at(cx + x, 0.82, cz + z, yaw), monitor, w, t, k)
    for x, z in ((-1.4, 0.05), (1.4, 0.05)):
        soft(p, (cx + x, 0.832, cz + z), (0.5, 0.022, 0.17), "land_galv_dark", 0.006)
        soft(p, (cx + x + 0.4, 0.835, cz + z + 0.02), (0.07, 0.03, 0.11), "ink", 0.012)
    # Der rote Knopf, Quietscheente, Tassenturm, Pizzakartons
    soft(p, (cx + 0.55, 0.86, cz + 0.05), (0.2, 0.08, 0.2), "ind_yellow", 0.015)
    turned(p, [(0.062, 0.0), (0.06, 0.03), (0.045, 0.045), (0.0, 0.05)], "ind_red", (cx + 0.55, 0.9, cz + 0.05), 16)
    put(p, at(cx - 0.55, 0.82, cz + 0.06, 0.6), duck)
    for i, mat in enumerate(("hall_red", "land_white", "hall_teal")):
        turned(p, [(0.04, 0.0), (0.045, 0.1), (0.038, 0.1), (0.034, 0.02), (0.0, 0.02)], mat, (cx + 2.95, 0.82 + i * 0.105, cz + 0.42), 12)
    for i in range(3):
        put(p, at(cx - 2.95, 0.842 + i * 0.045, cz + 0.45, 0.3 + i * 0.17), soft, (0, 0, 0), (0.4, 0.042, 0.4), "card", 0.006)


def duck(p):
    puff(p, (0, 0.045, 0), 0.055, "ind_yellow", 2, 0.8)
    puff(p, (0, 0.1, -0.03), 0.036, "ind_yellow", 2, 1.0)
    soft(p, (0, 0.097, -0.072), (0.03, 0.012, 0.03), "land_orange", 0.004)
    for m in (-1, 1):
        puff(p, (m * 0.016, 0.112, -0.058), 0.006, "ink", 1, 1.0)


def swivel(p, mat):
    """Drehstuhl, Lehne bei +z."""
    for k in range(5):
        a = k * math.tau / 5 + 0.3
        p.rod((0, 0.1, 0), (0.3 * math.cos(a), 0.06, 0.3 * math.sin(a)), 0.022, "ink", seg=6, r=0.0)
        p.cyl((0.3 * math.cos(a), 0.035, 0.3 * math.sin(a)), 0.034, 0.04, "ink", "x", seg=10, r=0.006)
    p.rod((0, 0.08, 0), (0, 0.44, 0), 0.03, "steel", seg=8, r=0.0)
    soft(p, (0, 0.5, 0), (0.54, 0.12, 0.52), mat, 0.05, seg=2)
    soft(p, (0, 0.93, 0.27), (0.5, 0.66, 0.1), mat, 0.045, (0.12, 0, 0), seg=2)
    for m in (-1, 1):
        p.rod((m * 0.29, 0.5, 0.05), (m * 0.29, 0.7, 0.05), 0.016, "ink", seg=6, r=0.0)
        soft(p, (m * 0.29, 0.72, 0.0), (0.06, 0.035, 0.28), "ink", 0.012)


def cot(p):
    """Feldbett mit Schlafsack, davor rosa Hausschuhe."""
    for x in (-0.9, 0.9):
        for m in (-1, 1):
            p.rod((x - 0.12, 0.0, m * 0.3), (x + 0.12, 0.36, -m * 0.3), 0.018, "steel", seg=6, r=0.0)
    soft(p, (0, 0.38, 0), (2.1, 0.05, 0.74), "land_green", 0.02)
    soft(p, (0.2, 0.47, 0.0), (1.55, 0.17, 0.62), "land_orange", 0.07, seg=2)
    soft(p, (-0.32, 0.53, 0.0), (0.12, 0.1, 0.6), "land_cloth", 0.04, seg=2)
    soft(p, (-0.82, 0.47, 0.0), (0.36, 0.13, 0.5), "land_white", 0.05, (0, 0, 0.12), seg=2)
    for x in (-0.15, 0.02):
        soft(p, (x, 0.035, -0.58), (0.11, 0.07, 0.24), "hall_pink", 0.03, seg=2)


def coffee_bar(p):
    """Anrichte mit Siebträger, Bohnenglas und Tassen; Rückseite bei -z."""
    soft(p, (0, 0.45, -0.1), (1.9, 0.9, 0.56), "hall_teal", 0.03)
    soft(p, (0, 0.92, -0.08), (2.0, 0.05, 0.64), "hall_oak", 0.012)
    for x in (-0.48, 0.48):
        plate(p, rect(x - 0.43, x + 0.43, 0.08, 0.84), 0.18, 0.2, "hall_navy", 0.03, bevel=0.008)
        soft(p, (x * 0.35, 0.5, 0.215), (0.03, 0.22, 0.03), "hall_ochre", 0.008)
    soft(p, (-0.35, 1.2, -0.12), (0.66, 0.5, 0.42), "steel", 0.05, seg=2)
    soft(p, (-0.35, 0.985, 0.08), (0.6, 0.06, 0.3), "ink", 0.012)
    for x in (-0.5, -0.2):
        p.rod((x, 1.18, 0.06), (x, 1.1, 0.06), 0.04, "ink", seg=10, r=0.0)
        soft(p, (x, 1.12, 0.18), (0.035, 0.03, 0.22), "hall_oak", 0.01)
    turned(p, [(0.045, 0.0), (0.045, 0.02), (0.0, 0.02)], "white", (-0.35, 1.32, 0.092), 14, "z")
    turned(p, [(0.09, 0.0), (0.1, 0.02), (0.1, 0.24), (0.07, 0.28), (0.0, 0.28)], "land_soil", (0.3, 0.945, -0.1), 14)
    turned(p, [(0.075, 0.28), (0.075, 0.33), (0.0, 0.34)], "hall_ochre", (0.3, 0.945, -0.1), 14)
    for i in range(4):
        turned(p, [(0.036, 0.0), (0.042, 0.09), (0.035, 0.09), (0.03, 0.015), (0.0, 0.015)], ("land_white", "hall_red", "hall_ochre", "land_white")[i], (0.55 + i * 0.11, 0.945, -0.05 + 0.06 * (i % 2)), 10)


def monstera(p, s):
    turned(p, [(0.0, 0.0), (0.16 * s, 0.0), (0.2 * s, 0.3 * s), (0.17 * s, 0.3 * s), (0.16 * s, 0.26 * s), (0.0, 0.26 * s)], "hall_clay", (0, 0, 0), 16)
    turned(p, [(0.162 * s, 0.265 * s), (0.0, 0.28 * s)], "hall_soil", (0, 0, 0), 12)
    for k in range(9):
        a = k * 2.4
        r, top = (0.18 + 0.05 * (k % 3)) * s, (0.55 + 0.09 * k) * s
        tip = (r * 1.5 * math.cos(a), top, r * 1.5 * math.sin(a))
        p.tube([(0, 0.26 * s, 0), (r * 0.5 * math.cos(a), top * 0.72, r * 0.5 * math.sin(a)), tip], 0.011 * s, "hall_leaf2", seg=5)
        put(p, at(*tip, -a, 0.0, -0.45), leaf, 0.2 * s, "hall_leaf" if k % 3 else "hall_leaf2")


def leaf(p, r, mat):
    pts = [(1.25, 0.0), (0.85, 0.5), (0.3, 0.72), (-0.25, 0.6), (-0.45, 0.25), (-0.3, 0.0), (-0.45, -0.25), (-0.25, -0.6), (0.3, -0.72), (0.85, -0.5)]
    for up in (1, -1):
        bm = bmesh.new()
        mid = bm.verts.new((0.2 * r, 0.09 * r, 0))
        ring = [bm.verts.new((x * r, -0.19 * r * abs(z), z * r)) for x, z in pts]
        for a, b in zip(ring, ring[1:] + ring[:1]):
            f = bm.faces.new((mid, a, b))
            f.normal_update()
            if f.normal.y * up < 0.0:
                f.normal_flip()
        p.merge(bm, mat)


def corkboard(p):
    """Pinnwand mit Zetteln (Texte setzt das Spiel)."""
    soft(p, (0, 0, 0.02), (1.7, 1.1, 0.04), "hall_oak", 0.012)
    quad(p, -0.79, 0.79, -0.49, 0.49, 0.042, "ind_rope")
    for x, y, w, t, mat, roll in ((-0.52, 0.2, 0.36, 0.34, "note", 0.06), (-0.5, -0.24, 0.42, 0.3, "land_white", -0.04), (0.02, 0.12, 0.44, 0.5, "land_white", 0.02),
                                  (0.55, 0.22, 0.32, 0.3, "land_pink", -0.08), (0.52, -0.22, 0.4, 0.34, "land_white", 0.05)):
        put(p, at(x, y, 0.045, 0, 0, roll), quad, -w * 0.5, w * 0.5, -t * 0.5, t * 0.5, 0.0, mat)
        turned(p, [(0.018, 0.0), (0.018, 0.012), (0.0, 0.016)], "ind_red", (x, y + t * 0.42, 0.045), 8, "z")


# --- Technik an den Wänden ------------------------------------------------------------------------------

def fittings():
    p = lib.Part("Fittings")
    # Niederspannungsschränke an der Ostwand, genau hinter dem Anschlusskasten der Anhänger
    for i in range(5):
        put(p, at(HX - 0.02, 0, -2.04 + i * 1.02, -math.pi * 0.5), cabinet, i)
    # Pumpengruppe und Batterieregale an der Westwand
    put(p, at(-HX + 1.05, 0, -3.4, math.pi * 0.5), pumps)
    for i in range(3):
        put(p, at(-HX + 0.55, 0, -12.6 + i * 1.75, math.pi * 0.5), battery)
    for xf in (at(HX, 0, -13.0, -math.pi * 0.5), at(HX, 0, 8.4, -math.pi * 0.5), at(-HX, 0, 7.6, math.pi * 0.5)):
        put(p, xf, extinguisher)
    # Garderobe mit Bauhelmen neben der Nebentür, Reste vom Einzug in der Ecke
    put(p, at(7.0, 0, HZ, math.pi), helmets)
    put(p, at(12.6, 0, 12.9, 0.25), leftovers)
    p.build(SOFT)


def cabinet(p, i):
    soft(p, (0, 0.06, 0.42), (0.98, 0.12, 0.8), "ink", 0.01)
    soft(p, (0, 1.2, 0.42), (0.98, 2.16, 0.84), "land_galv", 0.03)
    plate(p, rect(-0.44, 0.44, 0.2, 2.2), 0.84, 0.865, "hall_ochre" if i == 2 else "land_galv_dark", 0.02, bevel=0.008)
    soft(p, (0.36, 1.1, 0.885), (0.035, 0.22, 0.04), "ink", 0.01)
    for m in (-1, 1):
        turned(p, [(0.1, 0.0), (0.1, 0.02), (0.085, 0.022), (0.0, 0.022)], "white", (m * 0.18, 1.86, 0.865), 16, "z")
        put(p, at(m * 0.18, 1.83, 0.889, 0, 0, 0.6 - m * 0.5 + i * 0.13), quad, -0.006, 0.006, 0.0, 0.085, 0.0, "ind_red")
    for k, mat in enumerate(("ai_led", "ai_led", "ai_glow_wafer")):
        turned(p, [(0.018, 0.0), (0.016, 0.012), (0.0, 0.016)], mat, (-0.12 + k * 0.12, 1.62, 0.865), 8, "z")
    for k in range(5):
        quad(p, -0.3, 0.3, 0.34 + k * 0.06, 0.365 + k * 0.06, 0.8665, "ink")
    p.rod((0, 2.26, 0.42), (0, 3.62, 0.42), 0.07, "ind_orange", seg=8, r=0.0)


def pumps(p):
    """Zwei Pumpen auf einem Rahmen, daneben der Druckbehälter; x läuft an der Wand entlang."""
    soft(p, (0, 0.1, 0), (5.2, 0.2, 1.7), "land_slate", 0.03)
    for m in (-1, 1):
        x = m * 1.15
        p.cyl((x, 0.72, 0.1), 0.34, 0.95, "hall_teal", "x", seg=20, r=0.06)
        for k in range(6):
            turned(p, [(0.34, -0.022), (0.38, -0.012), (0.38, 0.012), (0.34, 0.022)], "hall_teal", (x - 0.3 + k * 0.11, 0.72, 0.1), 20, "x")
        soft(p, (x, 0.3, 0.1), (0.8, 0.25, 0.5), "land_slate", 0.03)
        turned(p, [(0.0, -0.16), (0.42, -0.14), (0.44, 0.1), (0.3, 0.2), (0.0, 0.2)], "hall_ochre", (x + 0.66, 0.72, 0.1), 20, "x")
        mat = COLD if m < 0 else WARM
        pipe_run(p, [(x + 0.66, 1.05, 0.1), (x + 0.66, 2.3, 0.1), (x + 0.66, 2.3, -0.35 if m < 0 else 0.35), (x + 0.66, 4.2, 0.4 if m < 0 else -0.15)], 0.13, mat, False)
        turned(p, [(0.2, 0.0), (0.2, 0.05), (0.14, 0.06), (0.14, 0.0)], "ind_red", (x + 0.66, 1.72, 0.26), 14, "z")
        soft(p, (x - 0.1, 1.16, 0.1), (0.36, 0.2, 0.26), "land_galv", 0.025)
    turned(p, [(0.0, 0.2), (0.3, 0.24), (0.42, 0.42), (0.42, 1.65), (0.3, 1.83), (0.0, 1.88)], "ind_red", (-2.25, 0, -0.2), 20)
    turned(p, [(0.085, 0.0), (0.085, 0.03), (0.0, 0.03)], "white", (-2.25, 1.2, 0.215), 14, "z")
    # Eimer unter der Dichtung, die nur ein bisschen tropft
    turned(p, [(0.0, 0.0), (0.11, 0.0), (0.14, 0.24), (0.13, 0.24), (0.105, 0.03), (0.0, 0.03)], "land_blue", (0.55, 0.0, 1.05), 14)
    turned(p, [(0.125, 0.16), (0.0, 0.16)], "hall_water", (0.55, 0.0, 1.05), 14)


def battery(p):
    """Regal mit Batterien, x an der Wand entlang."""
    for x in (-0.78, 0.78):
        for z in (-0.32, 0.32):
            soft(p, (x, 1.0, z), (0.06, 2.0, 0.06), "land_slate", 0.01)
    for row, y in enumerate((0.22, 0.86, 1.5)):
        soft(p, (0, y, 0), (1.62, 0.05, 0.74), "land_slate", 0.01)
        for i in range(5):
            x = -0.6 + i * 0.3
            soft(p, (x, y + 0.2, 0.02), (0.25, 0.34, 0.56), "land_blue" if (i + row) % 4 else "hall_ochre", 0.025)
            for m, mat in ((-1, "ind_red"), (1, "ink")):
                turned(p, [(0.022, 0.0), (0.022, 0.04), (0.0, 0.045)], mat, (x + m * 0.06, y + 0.37, 0.12), 8)
        p.tube([(-0.6 + 0.15 * i, y + 0.42 + 0.02 * (i % 2), 0.12) for i in range(9)], 0.012, "ink", seg=5)


def extinguisher(p):
    turned(p, [(0.0, 0.565), (0.075, 0.57), (0.088, 0.59), (0.088, 0.95), (0.075, 1.0), (0.035, 1.03), (0.03, 1.05), (0.0, 1.05)], "hall_red", (0, 0, 0.2), 16)
    turned(p, [(0.0885, 0.7), (0.0885, 0.86)], "white", (0, 0, 0.2), 16)
    soft(p, (0, 1.065, 0.2), (0.05, 0.04, 0.05), "ink", 0.008)
    soft(p, (0.045, 1.095, 0.2), (0.15, 0.018, 0.026), "ink", 0.005, (0, 0, 0.2))
    p.tube([(-0.02, 1.07, 0.22), (-0.09, 1.05, 0.26), (-0.115, 0.92, 0.27), (-0.105, 0.72, 0.25)], 0.012, "ink", seg=6)
    soft(p, (0, 0.8, 0.06), (0.16, 0.05, 0.12), "steel", 0.008)
    plate(p, rect(-0.15, 0.15, 1.3, 1.6), 0.0, 0.02, "hall_red", 0.02)
    plate(p, [(-0.06, 1.36), (0.05, 1.36), (0.07, 1.43), (0.03, 1.48), (0.02, 1.55), (-0.04, 1.48), (-0.08, 1.42)], 0.02, 0.023, "white")


def helmets(p):
    """Hakenleiste mit Bauhelmen über einer Bank, darunter Stiefel. Einer fehlt immer."""
    soft(p, (0, 1.62, 0.03), (2.2, 0.16, 0.05), "hall_oak", 0.012)
    for i, mat in enumerate(("ind_yellow", "white", None, "ind_yellow", "dc_brand")):
        x = -0.88 + i * 0.44
        soft(p, (x, 1.6, 0.08), (0.03, 0.03, 0.1), "steel", 0.006)
        if mat:
            turned(p, [(0.16, 0.0), (0.155, 0.05), (0.12, 0.115), (0.06, 0.145), (0.0, 0.15)], mat, (x, 1.5, 0.17), 16)
            turned(p, [(0.15, -0.004), (0.19, 0.0), (0.19, 0.012), (0.155, 0.02)], mat, (x, 1.5, 0.17), 16)
            soft(p, (x, 1.6, 0.17), (0.035, 0.12, 0.27), mat, 0.012)
    soft(p, (0, 0.42, 0.24), (2.2, 0.06, 0.4), "hall_oak", 0.015)
    for x in (-0.95, 0.95):
        soft(p, (x, 0.2, 0.24), (0.07, 0.4, 0.34), "land_slate", 0.012)
    for x in (-0.6, -0.46, 0.3, 0.44):
        soft(p, (x, 0.13, 0.3), (0.11, 0.24, 0.13), "land_soil", 0.03)
        soft(p, (x, 0.04, 0.35), (0.115, 0.08, 0.26), "land_soil", 0.03)


def helmet():
    """Bauhelm für die Leute auf der Baustelle; Ursprung zwischen den Füßen des Blobs, Blick nach -z."""
    p = lib.Part("Helmet")
    y, r = 0.985, 0.348                                       # Rand und Kopfumfang dort
    turned(p, [(r + 0.012, 0.0), (r + 0.016, 0.06), (r - 0.03, 0.16), (r - 0.12, 0.235), (r - 0.22, 0.268), (0.0, 0.276)], "ind_yellow", (0, y, 0), 28)
    turned(p, [(r - 0.02, -0.012), (r + 0.045, -0.008), (r + 0.05, 0.006), (r + 0.012, 0.022)], "ind_yellow", (0, y, 0), 28)
    soft(p, (0, y + 0.0, -r - 0.05), (0.4, 0.022, 0.16), "ind_yellow", 0.01, seg=2)
    for x, w in ((0.0, 0.06), (-0.12, 0.035), (0.12, 0.035)):   # Rippen über den Scheitel
        for i in range(9):
            a = math.pi * (i + 0.5) / 9
            soft(p, (x, y + 0.02 + math.sin(a) * 0.248, -math.cos(a) * (r - 0.02)), (w, 0.03, 0.12), "ind_yellow", 0.01, (a - math.pi * 0.5, 0, 0))
    soft(p, (0, y + 0.1, -r + 0.005), (0.14, 0.08, 0.02), "dc_brand", 0.008, (0.2, 0, 0))
    p.build(SOFT)


def leftovers(p):
    for i in range(2):
        soft(p, (0, 0.06 + i * 0.14, 0), (1.2, 0.1, 0.8), "land_plank", 0.012)
    for x, y, z, yaw, s in ((-0.28, 0.53, 0.0, 0.05, 0.55), (0.3, 0.495, 0.05, -0.1, 0.48), (-0.2, 1.015, 0.0, 0.25, 0.42)):
        put(p, at(x, y, z, yaw), soft, (0, 0, 0), (s, s, s), "card", 0.012)
        put(p, at(x, y, z, yaw), plain, (0, 0, 0), (0.07, s + 0.004, s + 0.004), "tape", "YzZ")
    for m in (-1, 1):
        p.rod((1.5 + m * 0.24, 0.0, 0.3), (1.5 + m * 0.2, 2.7, 0.95), 0.028, "land_galv", seg=6, r=0.0)
    for k in range(8):
        t = (k + 0.7) / 8.5
        p.rod((1.28, 2.7 * t, 0.3 + 0.65 * t), (1.72, 2.7 * t, 0.3 + 0.65 * t), 0.018, "land_galv", seg=5, r=0.0)


# --- Außenanlagen -----------------------------------------------------------------------------------------

def fence():
    p = lib.Part("Fence")
    x0, x1, z0, z1 = EDGE
    for a, b in (((x0, z1), (x0, z0)), ((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x0, z1), (-GATE, z1)), ((STELE[0] + 2.3, z1), (x1, z1))):
        bar_fence(p, a, b, 1.9, "land_slate", 0.3)
    # Pfosten der Einfahrt mit Kugelleuchten; das Schiebetor steht offen hinter dem Zaun
    for m in (-1, 1):
        soft(p, (m * GATE, 1.15, z1), (0.6, 2.3, 0.6), "land_slate", 0.05, seg=2)
        soft(p, (m * GATE, 2.36, z1), (0.74, 0.14, 0.74), "hall_ochre", 0.04)
        turned(p, [(0.0, -0.18), (0.12, -0.14), (0.18, 0.0), (0.12, 0.14), (0.0, 0.18)], "light", (m * GATE, 2.6, z1), 16)
    put(p, at(-GATE - 5.8, 0.05, z1 - 0.32), lambda q: bar_fence(q, (-5.0, 0.0), (5.0, 0.0), 1.8, "hall_ochre", 0.3))
    # Stele mit dem Firmenlogo (Logo und Name setzt das Spiel)
    sx, sz = STELE
    soft(p, (sx, 0.14, sz), (4.6, 0.28, 1.3), "concrete", 0.05)
    soft(p, (sx, 1.72, sz), (4.0, 2.9, 0.5), "land_slate", 0.09, seg=2)
    soft(p, (sx - 1.9, 1.72, sz), (0.34, 3.06, 0.62), "dc_brand2", 0.06, seg=2)
    for dx in (-0.9, 0.3, 1.4):
        soft(p, (sx + dx, 0.33, sz + 0.5), (0.26, 0.1, 0.14), "ink", 0.02)
        soft(p, (sx + dx, 0.385, sz + 0.48), (0.2, 0.02, 0.09), "light", 0.006)
    p.build(SOFT)


def extras():
    """Was ein bewohntes Grundstück ausmacht: Beete, junge Bäume, Pausentisch, Fahrradständer, Dreirad des Chefs."""
    p = lib.Part("Extras")
    for x in (-15.8, -11.4):
        soft(p, (x, 0.24, 15.6), (3.6, 0.48, 0.9), "hall_oak", 0.03)
        soft(p, (x, 0.46, 15.6), (3.4, 0.06, 0.72), "hall_soil", 0.01)
        for k in range(7):
            puff(p, (x - 1.45 + k * 0.48, 0.62 + 0.06 * (k % 2), 15.6 + 0.1 * (k % 3 - 1)), 0.26, "land_leaf" if k % 3 else "land_leaf_dark", 1)
            if k % 2:
                puff(p, (x - 1.4 + k * 0.48, 0.84, 15.72), 0.07, ("land_yellow", "land_red", "land_white")[k % 3], 1)
    for x, z in ((15.2, 31.2), (20.2, 31.6), (-13.6, 31.2), (-20.0, 30.6), (-27.0, 31.4), (-34.0, 30.4), (-40.4, 31.2), (-40.0, 25.0)):
        young_tree(p, x, z)
    put(p, at(-12.8, 0.03, 18.8, 0.12), picnic)
    put(p, at(-6.6, 0.03, 16.9), bikes)
    put(p, at(29.4, 0.03, 29.6, 0.3), tricycle)
    put(p, at(29.4, 0.0, 32.9, math.pi), post_sign, 1.3, 0.7, "hall_navy")
    p.build(SOFT)


def young_tree(p, x, z):
    s = 0.85 + 0.3 * dice.random()
    p.tube([(x, 0, z), (x + 0.03, 1.0 * s, z), (x - 0.02, 1.9 * s, z + 0.02)], 0.05, "bark", seg=6)
    for k in range(5):
        a = k * 1.26 + x
        puff(p, (x + 0.34 * s * math.cos(a), (2.2 + 0.24 * (k % 3)) * s, z + 0.34 * s * math.sin(a)), 0.52 * s, "land_leaf" if k % 2 else "land_leaf_dark", 2, 0.9)
    puff(p, (x, 2.95 * s, z), 0.44 * s, "land_leaf", 2, 0.9)
    for m in (-1, 1):
        p.rod((x + m * 0.32, 0, z), (x + m * 0.32, 1.15, z), 0.03, "land_plank", seg=6, r=0.0)
    plain(p, (x, 1.02, z), (0.66, 0.07, 0.02), "ind_rope", "zZyY")


def picnic(p):
    soft(p, (0, 0.76, 0), (2.0, 0.07, 0.86), "land_plank", 0.02)
    for m in (-1, 1):
        soft(p, (0, 0.45, m * 0.78), (2.0, 0.06, 0.32), "land_plank", 0.02)
        for x in (-0.75, 0.75):
            p.rod((x, 0.0, m * 0.72), (x, 0.74, m * 0.18), 0.045, "land_plank_dark", seg=6, r=0.0)
    for x in (-0.75, 0.75):
        soft(p, (x, 0.41, 0), (0.08, 0.08, 1.8), "land_plank_dark", 0.015)
    soft(p, (0.4, 0.82, 0.1), (0.38, 0.05, 0.38), "card", 0.008, (0, 0.3, 0))
    turned(p, [(0.04, 0.0), (0.045, 0.1), (0.036, 0.1), (0.03, 0.015), (0.0, 0.015)], "hall_red", (-0.4, 0.795, -0.15), 10)


def bikes(p):
    """Fahrradständer mit einem Rad."""
    for k in range(4):
        x = -0.9 + k * 0.6
        p.tube([(x, 0.0, -0.3), (x, 0.55, -0.3), (x, 0.7, -0.15), (x, 0.7, 0.15), (x, 0.55, 0.3), (x, 0.0, 0.3)], 0.022, "land_galv", seg=6)
    x = -0.6
    for z in (-0.5, 0.52):
        turned(p, [(0.31, 0.0), (0.33, -0.018), (0.35, 0.0), (0.33, 0.018), (0.31, 0.0)], "ink", (x, 0.35, z), 24, "x")
        for k in range(4):
            a = k * math.pi / 4
            p.rod((x, 0.35 + 0.31 * math.sin(a), z + 0.31 * math.cos(a)), (x, 0.35 - 0.31 * math.sin(a), z - 0.31 * math.cos(a)), 0.005, "steel", seg=4, r=0.0)
    for a, b in (((0.35, -0.5), (0.8, -0.32)), ((0.8, -0.32), (0.4, 0.05)), ((0.4, 0.05), (0.35, 0.52)), ((0.35, 0.52), (0.78, 0.2)),
                 ((0.78, 0.2), (0.74, -0.3)), ((0.78, 0.2), (0.4, 0.05)), ((0.8, -0.32), (0.98, -0.36))):
        p.rod((x, a[0], a[1]), (x, b[0], b[1]), 0.022, "land_red", seg=6, r=0.0)
    p.rod((x - 0.24, 0.99, -0.34), (x + 0.24, 0.99, -0.34), 0.018, "ink", seg=6, r=0.0)
    soft(p, (x, 0.88, 0.24), (0.14, 0.05, 0.26), "land_soil", 0.02)
    p.rod((x, 0.78, 0.2), (x, 0.87, 0.23), 0.018, "steel", seg=6, r=0.0)


def wheel(p, c, r, w):
    turned(p, [(0.0, -w), (r * 0.85, -w), (r, 0.0), (r * 0.85, w), (0.0, w)], "ink", c, 20, "x")


def tricycle(p):
    """Dienstwagen des Chefs."""
    wheel(p, (0.0, 0.23, -0.42), 0.23, 0.032)
    for m in (-1, 1):
        wheel(p, (m * 0.28, 0.155, 0.36), 0.155, 0.032)
        turned(p, [(0.0, -0.045), (0.05, -0.04), (0.05, 0.04), (0.0, 0.045)], "ind_yellow", (m * 0.28, 0.155, 0.36), 12, "x")
    p.rod((-0.28, 0.155, 0.36), (0.28, 0.155, 0.36), 0.02, "steel", seg=6, r=0.0)
    p.tube([(0, 0.6, -0.3), (0, 0.42, -0.2), (0, 0.3, 0.05), (0, 0.17, 0.36)], 0.035, "land_red", seg=8)
    p.tube([(0, 0.23, -0.42), (0, 0.62, -0.3), (0, 0.76, -0.24)], 0.025, "land_red", seg=8)
    p.rod((-0.2, 0.76, -0.24), (0.2, 0.76, -0.24), 0.02, "land_white", seg=8, r=0.0)
    soft(p, (0, 0.4, 0.12), (0.24, 0.06, 0.26), "land_blue", 0.025, seg=2)
    turned(p, [(0.0, 0.0), (0.02, 0.0), (0.022, 0.02), (0.0, 0.03)], "hall_gold", (0.1, 0.785, -0.24), 10)


def post_sign(p, w, t, mat):
    """Schild auf zwei Pfosten, Vorderseite +z, Mitte der Tafel bei y = 1,5."""
    for m in (-1, 1):
        soft(p, (m * (w * 0.5 - 0.12), 0.75 + t * 0.25, -0.04), (0.07, 1.5 + t * 0.5, 0.06), "land_galv_dark", 0.01)
    plate(p, rect(-w * 0.5, w * 0.5, 1.5 - t * 0.5, 1.5 + t * 0.5), 0.0, 0.035, mat, 0.06, bevel=0.008)


def pole():
    """Mast der Leitung vom Umspannwerk; Seile bei (-1,5 | 8,04), (0 | 9,22), (1,5 | 8,04)."""
    p = lib.Part("Pole")
    turned(p, [(0.24, 0.0), (0.2, 4.0), (0.16, 9.0), (0.0, 9.02)], "land_plank", (0, 0, 0), 10)
    soft(p, (0, 7.7, 0), (3.8, 0.2, 0.2), "land_plank_dark", 0.03)
    for m in (-1, 1):
        p.rod((m * 1.2, 7.65, 0), (0, 6.6, 0), 0.05, "land_plank_dark", seg=6, r=0.0)
    for x in (-1.5, 0.0, 1.5):
        turned(p, [(0.05, 0.0), (0.12, 0.05), (0.05, 0.12), (0.11, 0.17), (0.04, 0.24), (0.0, 0.26)], "land_rust", (x, 7.8 if x else 8.98, 0), 12)
    put(p, at(0, 1.7, 0.2), warning)
    p.build(SOFT)


# --- Baustelle --------------------------------------------------------------------------------------------

SITE = (-43.0, 43.0, -23.5, 23.5)  # Bauzaun (DatacenterPlan.FENCE)
TARPS = ("hall_teal", "land_white", "hall_ochre")


def site_fence():
    """Mobile Bauzaunfelder auf Betonfüßen, jedes dritte mit Plane; die Torflügel stehen offen."""
    p = lib.Part("SiteFence")
    x0, x1, z0, z1 = SITE
    n = 0
    for a, b in (((x0, z1), (x0, z0)), ((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x0, z1), (-GATE, z1)), ((GATE, z1), (x1, z1))):
        a, b = Vector(a), Vector(b)
        d = b - a
        k = round(d.length / 3.5)
        for i in range(k):
            c = a.lerp(b, (i + 0.5) / k)
            put(p, at(c.x, 0, c.y, math.atan2(-d.y, d.x) + (0.03 if i % 2 else -0.03)), site_panel, d.length / k, n)
            n += 1
    for m in (-1, 1):
        put(p, at(m * (GATE - 0.1), 0, z1 - 1.75, math.pi * 0.5 + m * 0.12), site_panel, 3.5, 1)
    p.build(SOFT)


def site_panel(p, w, n):
    hw = w * 0.5 - 0.04
    p.tube([(-hw, 0.1, 0), (-hw, 1.94, 0), (-hw + 0.06, 2.0, 0), (hw - 0.06, 2.0, 0), (hw, 1.94, 0), (hw, 0.1, 0)], 0.021, "land_galv", seg=6)
    p.rod((-hw, 0.24, 0), (hw, 0.24, 0), 0.016, "land_galv", seg=5, r=0.0)
    if n % 3 == 0:
        line = [(0.012, 0.34), (0.03, 0.8), (0.025, 1.4), (0.012, 1.88)]
        sheet(p, line, -hw + 0.08, hw - 0.08, TARPS[(n // 3) % 3], "x", (0, 0, 1))
        sheet(p, [(z - 0.004, y) for z, y in line], -hw + 0.08, hw - 0.08, TARPS[(n // 3) % 3], "x", (0, 0, -1))
    else:
        k = round(hw * 2 / 0.26)
        for i in range(1, k):
            plain(p, (-hw + hw * 2 * i / k, 1.12, 0), (0.012, 1.74, 0.008), "land_galv", "zZ")
        for y in (0.7, 1.15, 1.6):
            plain(p, (0, y, 0), (hw * 2, 0.014, 0.01), "land_galv", "zZ")
    for m in (-1, 1):
        soft(p, (m * hw, 0.07, 0), (0.26, 0.14, 0.68), "land_stone_dark", 0.03)


def site_board():
    """Großes Bauschild, Vorderseite +z, Ursprung am Boden; Texte setzt das Spiel."""
    p = lib.Part("SiteBoard")
    for x in (-2.5, 0.0, 2.5):
        soft(p, (x, 2.3, -0.16), (0.18, 4.6, 0.18), "land_plank", 0.02)
        p.rod((x, 2.6, -0.2), (x, 0.0, -1.7), 0.06, "land_plank_dark", seg=6, r=0.0)
    plate(p, rect(-3.0, 3.0, 1.0, 4.7), -0.06, 0.0, "land_white", 0.06, bevel=0.012)
    plate(p, rect(-2.9, 2.9, 3.86, 4.6), 0.0, 0.02, "dc_brand", 0.04)
    # So soll es aussehen: das fertige Haus als Bild
    plate(p, rect(-2.8, -0.2, 1.75, 3.7), 0.0, 0.012, "hall_glass", 0.03)
    plate(p, rect(-2.8, -0.2, 1.75, 2.15), 0.012, 0.016, "land_leaf")
    plate(p, rect(-2.45, -0.55, 2.1, 2.95), 0.016, 0.024, "land_slate", 0.02)
    plate(p, rect(-2.5, -0.5, 2.93, 3.03), 0.02, 0.03, "ink", 0.01)
    plate(p, rect(-1.78, -1.22, 2.1, 2.62), 0.022, 0.034, "dc_brand2", 0.02)
    plate(p, rect(-1.67, -1.33, 2.1, 2.45), 0.03, 0.04, "land_white")
    for i in range(3):
        plate(p, disc(14, 0.13 + 0.03 * i, -2.3 + i * 0.75, 3.4 + 0.05 * (i % 2)), 0.012, 0.016, "white")
    p.build(SOFT)


def cabin(p, mat):
    """Bürocontainer 6 × 2,5 × 2,6 m, Tür und Fenster nach +z."""
    soft(p, (0, 1.32, 0), (6.0, 2.5, 2.44), mat, 0.05, seg=2)
    for x in (-2.95, 2.95):
        for z in (-1.18, 1.18):
            soft(p, (x, 1.3, z), (0.16, 2.6, 0.16), "land_slate", 0.02)
    for y in (0.08, 2.56):
        for z in (-1.2, 1.2):
            soft(p, (0, y, z), (5.9, 0.16, 0.12), "land_slate", 0.02)
    # Tür und Fenster sitzen vor dem Blech: ihre Flächen liegen 9 bis 11 cm hinter dem Ursprung
    put(p, at(-1.9, 0.1, 1.34), h.panel_door, 0.9, 2.05, "land_white", "land_slate", "window", "steel", 1)
    put(p, at(0.9, 1.0, 1.36), h.window, 1.8, 1.0, "window", "land_slate", 2, 1)


def site_cabins():
    p = lib.Part("SiteCabins")
    put(p, at(31.0, 0.12, 17.6), cabin, "hall_ochre")
    put(p, at(31.0, 2.78, 17.6), cabin, "hall_teal")
    # Podest und Treppe zum oberen Container
    soft(p, (28.9, 2.78, 19.5), (2.2, 0.1, 1.2), "land_galv", 0.02)
    for i in range(10):
        soft(p, (30.14 + i * 0.28, 2.56 - i * 0.26, 19.5), (0.3, 0.05, 1.0), "land_galv", 0.01)
    for m in (-1, 1):
        z = 19.5 + m * 0.55
        p.rod((30.0, 2.8, z), (32.95, 0.0, z), 0.05, "land_slate", seg=6, r=0.0)
        p.rod((30.0, 3.75, z), (32.95, 0.95, z), 0.03, "ind_yellow", seg=6, r=0.0)
        p.rod((32.95, 0.0, z), (32.95, 0.95, z), 0.03, "ind_yellow", seg=6, r=0.0)
        for x in (27.9, 29.9):
            p.rod((x, 0.0, z), (x, 3.78 if m > 0 else 2.75, z), 0.045, "land_slate", seg=6, r=0.0)
    p.rod((27.9, 3.75, 20.05), (30.0, 3.75, 20.05), 0.03, "ind_yellow", seg=6, r=0.0)
    p.rod((27.9, 3.75, 20.05), (27.9, 3.75, 18.95), 0.03, "ind_yellow", seg=6, r=0.0)
    # Toiletten
    for i, mat in enumerate(("land_blue", "land_green")):
        x = 38.0 + i * 1.5
        soft(p, (x, 1.12, 16.6), (1.15, 2.2, 1.15), mat, 0.05, seg=2)
        soft(p, (x, 2.28, 16.6), (1.22, 0.18, 1.22), "land_white", 0.06, seg=2)
        put(p, at(x, 0, 17.17), plate, rect(-0.4, 0.4, 0.15, 2.05), 0.0, 0.03, "land_white", 0.03, bevel=0.008)
        soft(p, (x + 0.28, 1.1, 17.22), (0.05, 0.16, 0.04), "ink", 0.01)
    p.build(SOFT)


CRANE = (0.0, -19.6)
MAST = 21.0


def lattice(p, a, b, w, mat, step, r=0.05):
    """Gitterträger zwischen a und b entlang y oder z, Kantenlänge w."""
    a, b = Vector(a), Vector(b)
    u = Vector((1, 0, 0))
    v = (b - a).normalized().cross(u).normalized()
    rails = [u * (sx * w * 0.5) + v * (sy * w * 0.5) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for q in rails:
        p.rod(a + q, b + q, r, mat, seg=6, r=0.0)
    n = max(1, round((b - a).length / step))
    for i in range(n):
        s, e = a.lerp(b, i / n), a.lerp(b, (i + 1) / n)
        for k in range(4):
            q0, q1 = rails[k], rails[(k + 1) % 4]
            p.rod(s + q0, s + q1, r * 0.55, mat, seg=4, r=0.0)
            if (i + k) % 2:
                q0, q1 = q1, q0
            p.rod(s + q0, e + q1, r * 0.55, mat, seg=4, r=0.0)


def site_crane():
    """Turmdrehkran hinter dem Rohbau; SiteJib dreht sich um den Mast, SiteLoad hängt daran."""
    x, z = CRANE
    p = lib.Part("SiteCrane")
    soft(p, (x, 0.25, z), (3.4, 0.5, 3.4), "concrete", 0.05)
    for dx in (-1.15, 1.15):
        for dz in (-1.15, 1.15):
            soft(p, (x + dx, 0.8, z + dz), (0.85, 0.6, 0.85), "land_stone", 0.04)
    lattice(p, (x, 0.5, z), (x, MAST, z), 1.2, "ind_yellow", 1.5, 0.07)
    soft(p, (x, MAST + 0.15, z), (1.9, 0.3, 1.9), "land_slate", 0.05)
    p.build(SOFT)
    y = MAST + 0.3
    j = lib.Part("SiteJib", origin=(x, y, z))
    turned(j, [(0.0, 0.0), (0.85, 0.0), (0.85, 0.3), (0.0, 0.34)], "land_slate", (x, y, z), 20)
    lattice(j, (x, y + 0.9, z - 9.0), (x, y + 0.9, z + 26.0), 1.0, "ind_yellow", 1.4, 0.055)
    lattice(j, (x, y + 0.3, z), (x, y + 5.2, z), 0.9, "ind_yellow", 1.3, 0.06)
    for tz in (-8.2, 12.0, 21.0):
        j.rod((x, y + 5.2, z), (x, y + 1.45, z + tz), 0.03, "land_slate", seg=5, r=0.0)
    for k in range(3):
        soft(j, (x, y, z - 6.6 - k * 0.85), (1.5, 1.9, 0.75), "concrete", 0.05)
    soft(j, (x + 1.25, y + 0.55, z + 0.9), (1.2, 1.7, 1.5), "land_white", 0.08, seg=2)
    soft(j, (x + 1.25, y + 0.75, z + 1.66), (1.0, 1.0, 0.05), "window", 0.02)
    soft(j, (x + 1.86, y + 0.75, z + 0.95), (0.05, 0.9, 1.1), "window", 0.02)
    turned(j, [(0.0, -0.16), (0.13, -0.1), (0.15, 0.05), (0.0, 0.17)], "land_beacon", (x, y + 5.45, z), 12)
    turned(j, [(0.0, -0.12), (0.1, -0.08), (0.11, 0.05), (0.0, 0.13)], "land_beacon", (x, y + 1.6, z + 25.8), 12)
    j.build(SOFT)
    oy, oz = y + 0.3, z + 15.0
    q = lib.Part("SiteLoad", origin=(x, oy, oz), parent="SiteJib")
    soft(q, (x, oy, oz), (1.1, 0.2, 0.9), "land_slate", 0.04)
    low = 11.5
    for dx in (-0.14, 0.14):
        q.rod((x + dx, oy, oz), (x + dx, low, oz), 0.02, "ink", seg=4, r=0.0)
    soft(q, (x, low, oz), (0.5, 0.6, 0.3), "ind_red", 0.06)
    for m in (-1, 1):
        q.rod((x, low - 0.25, oz), (x + m * 1.9, low - 1.65, oz), 0.016, "ink", seg=4, r=0.0)
    for dy, dz in ((0.0, -0.18), (0.0, 0.18), (0.26, 0.0)):
        beam(q, (x, low - 1.95 + dy, oz + dz), 5.2)
    q.build(SOFT)


def beam(p, c, length, along="x"):
    """Doppel-T-Träger, 23 cm hoch."""
    x, y, z = c
    for e in (-0.1, 0.1):
        plain(p, (x, y + e, z), (length, 0.03, 0.2) if along == "x" else (0.2, 0.03, length), "land_rust")
    plain(p, (x, y, z), (length, 0.2, 0.03) if along == "x" else (0.03, 0.2, length), "land_rust")


DIG = (-13.0, 18.4)


def site_digger():
    """Bagger neben seinem Haufen: Fahrwerk fest, Oberwagen dreht sich (SiteDiggerTop), Ausleger nach +x."""
    x, z = DIG
    p = lib.Part("SiteDigger")
    for m in (-1, 1):
        put(p, at(x, 0, z + m * 0.95 - 0.26), plate, [(-1.65, 0.36), (-1.3, 0.05), (1.3, 0.05), (1.65, 0.36), (1.5, 0.74), (-1.5, 0.74)], 0.0, 0.52, "land_rubber", 0.1, "xy", 0.03)
        for k in range(4):
            p.cyl((x - 1.05 + k * 0.7, 0.36, z + m * 1.22), 0.2, 0.06, "land_slate", "z", seg=14, r=0.01)
    soft(p, (x, 0.62, z), (1.5, 0.3, 1.5), "land_slate", 0.04)
    p.build(SOFT)
    t = lib.Part("SiteDiggerTop", origin=(x, 0.8, z))
    soft(t, (x - 0.35, 1.35, z), (2.6, 1.05, 2.1), "ind_yellow", 0.14, seg=2)
    soft(t, (x - 1.55, 1.3, z), (0.5, 0.95, 2.14), "land_slate", 0.12, seg=2)
    soft(t, (x + 0.35, 2.15, z + 0.55), (1.3, 1.5, 0.95), "ind_yellow", 0.1, seg=2)
    soft(t, (x + 1.0, 2.3, z + 0.55), (0.05, 0.95, 0.75), "window", 0.02)
    soft(t, (x + 0.35, 2.3, z + 1.03), (0.95, 0.9, 0.04), "window", 0.02)
    for a, b, w in (((0.85, 1.5), (2.7, 3.5), 0.36), ((2.7, 3.5), (4.3, 3.1), 0.32), ((4.15, 3.25), (4.7, 1.3), 0.26)):
        d = Vector(b) - Vector(a)
        put(t, at(x + (a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5, z - 0.35, 0, 0, math.atan2(d.y, d.x)), soft, (0, 0, 0), (d.length + 0.2, w, 0.3), "ind_yellow", 0.05)
    t.rod((x + 1.3, 1.5, z - 0.35), (x + 2.3, 2.75, z - 0.35), 0.07, "steel", seg=8, r=0.0)
    put(t, at(x + 4.7, 1.0, z - 0.35, 0, 0, 0.35), plate, [(-0.5, 0.35), (0.35, 0.35), (0.45, -0.1), (0.1, -0.42), (-0.35, -0.3), (-0.55, 0.05)], -0.45, 0.45, "land_slate", 0.06, "xy", 0.02)
    t.build(SOFT)


def site_ground():
    """Vor der Bodenplatte: Baugrube, Schalung, Bewehrung und Schnurgerüst."""
    p = lib.Part("SiteGround")
    quad_up(p, -OX - 0.6, OX + 0.6, -OZ - 0.6, OZ + 0.6, 0.012, "city_soil")
    for m in (-1, 1):
        z, x = m * (OZ + 0.35), m * (OX + 0.35)
        soft(p, (0, 0.17, z), (OX * 2 + 1.0, 0.34, 0.06), "land_plank", 0.01)
        soft(p, (x, 0.17, 0), (0.06, 0.34, OZ * 2 + 0.7), "land_plank", 0.01)
        for i in range(15):
            soft(p, (-OX + OX * 2 * i / 14, 0.2, z + m * 0.09), (0.08, 0.5, 0.08), "land_plank_dark", 0.01)
        for i in range(12):
            soft(p, (x + m * 0.09, 0.2, -OZ + OZ * 2 * i / 11), (0.08, 0.5, 0.08), "land_plank_dark", 0.01)
    # Bewehrung, vorn fehlt noch ein Stück
    for i in range(37):
        plain(p, (-OX + OX * 2 * i / 36, 0.1, -4.0), (0.035, 0.03, 20.0), "land_rust", "xXY")
    for i in range(21):
        plain(p, (0, 0.12, -13.8 + i * 1.0), (OX * 2, 0.03, 0.035), "land_rust", "zZY")
    for mx in (-1, 1):
        for mz in (-1, 1):
            x, z = mx * (OX + 1.4), mz * (OZ + 1.4)
            for dx, dz in ((0.0, 0.0), (-mx * 1.3, 0.0), (0.0, -mz * 1.3)):
                soft(p, (x + dx, 0.45, z + dz), (0.09, 1.0, 0.09), "land_plank", 0.012)
            soft(p, (x - mx * 0.65, 0.82, z), (1.5, 0.12, 0.03), "ind_red", 0.006)
            soft(p, (x, 0.82, z - mz * 0.65), (0.03, 0.12, 1.5), "land_white", 0.006)
    p.build(SOFT)


def site_pile():
    """Aushub links vorn, bleibt liegen, bis dort die Freikühler hinkommen."""
    p = lib.Part("SitePile")
    n = 20
    for cx, cz, r, t in ((-30.0, 15.5, 5.2, 2.7), (-35.6, 17.0, 3.9, 1.9), (-25.6, 18.0, 2.9, 1.3)):
        bm = bmesh.new()
        rings = []
        for k, (u, v) in enumerate(((1.0, -0.02), (0.82, 0.22), (0.6, 0.55), (0.34, 0.85), (0.12, 0.99))):
            ring = []
            for i in range(n):
                a = i * math.tau / n
                ring.append(bm.verts.new((cx + r * u * math.cos(a) * (1 + 0.09 * math.sin(a * 3 + cx) + 0.05 * math.sin(a * 7 + k)),
                                          t * v * (1 + 0.07 * math.sin(a * 5 + k * 2)),
                                          cz + r * u * 0.8 * math.sin(a) * (1 + 0.07 * math.cos(a * 4 + cz)))))
            rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                bm.faces.new((a[i], b[i], b[j], a[j]))
        bm.faces.new(list(reversed(rings[-1])))
        bm.normal_update()
        if sum(f.normal.y for f in bm.faces) < 0.0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        p.merge(bm, "city_soil")
    for i in range(14):
        a = i * 2.4
        puff(p, (-30.0 + (5.4 + 0.5 * math.sin(i)) * math.cos(a), 0.08, 15.6 + 4.6 * math.sin(a)), 0.12 + 0.07 * (i % 3), "land_stone", 1, 0.7)
    p.build(SOFT)


def site_stacks():
    """Materiallager rechts vorn: Träger, Paletten mit Kassetten, Kabeltrommel, Mischer, Schubkarre."""
    p = lib.Part("SiteStacks")
    for k in range(3):
        for i in range(4 - k):
            beam(p, (11.0 + (i + k * 0.5) * 0.42, 0.28 + k * 0.24, 19.0), 6.0, "z")
    for z in (17.0, 21.0):
        soft(p, (11.7, 0.08, z), (2.2, 0.16, 0.2), "land_plank", 0.02)
    for i, mat in enumerate(("land_galv", "land_slate", "land_galv_dark")):
        x, z = 15.2 + i * 2.1, 18.6 + 0.3 * (i % 2)
        n = 5 - i
        soft(p, (x, 0.07, z), (1.6, 0.14, 2.6), "land_plank", 0.015)
        for k in range(n):
            soft(p, (x, 0.2 + k * 0.13, z), (1.5, 0.11, 2.5), mat, 0.02)
        for dz in (-0.8, 0.8):
            plain(p, (x, 0.14 + n * 0.065, z + dz), (1.53, n * 0.13 + 0.01, 0.06), "ink", "xXY")
    for dx in (-0.4, 0.4):
        turned(p, [(0.0, -0.05), (0.8, -0.05), (0.8, 0.05), (0.0, 0.05)], "land_plank", (17.6 + dx, 0.8, 21.6), 20, "x")
    turned(p, [(0.62, -0.36), (0.62, 0.36)], "hall_teal", (17.6, 0.8, 21.6), 20, "x")
    # Betonmischer
    x, z = 21.8, 20.4
    for m in (-1, 1):
        for d in (-1, 1):
            p.rod((x + m * 0.45, 0, z + d * 0.4), (x + m * 0.3, 0.95, z), 0.04, "land_slate", seg=6, r=0.0)
    put(p, at(x, 1.0, z, 0, 0.7), turned, [(0.0, -0.45), (0.3, -0.42), (0.48, -0.1), (0.46, 0.15), (0.28, 0.5), (0.24, 0.5), (0.4, 0.1), (0.0, -0.2)], "ind_orange", (0, 0, 0), 20)
    # Schubkarre voll Sand
    x, z = 22.0, 17.8
    plate(p, [(x - 0.5, 0.75), (x + 0.55, 0.75), (x + 0.3, 0.38), (x - 0.25, 0.38)], z - 0.32, z + 0.32, "land_green", 0.05, bevel=0.012)
    puff(p, (x + 0.02, 0.74, z), 0.3, "city_sand", 1, 0.5)
    p.cyl((x + 0.72, 0.2, z), 0.2, 0.09, "ink", "z", seg=16, r=0.02)
    for m in (-1, 1):
        p.tube([(x + 0.72, 0.2, z + m * 0.08), (x + 0.2, 0.36, z + m * 0.26), (x - 1.0, 0.62, z + m * 0.3)], 0.022, "land_plank", seg=6)
        p.rod((x - 0.3, 0.4, z + m * 0.26), (x - 0.42, 0.0, z + m * 0.26), 0.02, "land_plank", seg=6, r=0.0)
    p.build(SOFT)


def site_scaffold():
    """Gerüst vor der Front und an den Seiten, drei Lagen mit einzelnen Netzen; das Tor bleibt frei."""
    p = lib.Part("SiteScaffold")
    for xf, half, skip in ((FRONT, OX, 3.4), (RIGHT, OZ, 0.0), (LEFT, OZ, 0.0)):
        put(p, xf, scaffold_run, half, skip)
    p.build(SOFT)


def scaffold_run(p, half, skip):
    n = round(half * 2 / 2.6)
    w = half * 2 / n
    z0, z1 = 0.55, 1.5
    xs = [-half + w * i for i in range(n + 1)]
    for x in xs:
        low = 4.2 if abs(x) < skip - 0.4 else 0.0       # über dem Tor beginnt es erst in der zweiten Lage
        for z in (z0, z1):
            p.rod((x, low, z), (x, 7.4, z), 0.032, "land_galv", seg=6, r=0.0)
            if low == 0.0:
                soft(p, (x, 0.03, z), (0.24, 0.05, 0.24), "land_plank", 0.01)
        for y in (2.1, 4.2, 6.3):
            if y >= low:
                p.rod((x, y, z0), (x, y, z1), 0.026, "land_galv", seg=5, r=0.0)
    for i, (a, b) in enumerate(zip(xs, xs[1:])):
        mid = (a + b) * 0.5
        for k, y in enumerate((2.1, 4.2, 6.3)):
            if abs(mid) < skip and k == 0:
                continue
            soft(p, (mid, y + 0.05, (z0 + z1) * 0.5), (w - 0.05, 0.05, z1 - z0 - 0.06), "land_plank", 0.01)
            for dy in (0.55, 1.05):
                p.rod((a, y + dy, z1), (b, y + dy, z1), 0.02, "ind_yellow", seg=5, r=0.0)
            plain(p, (mid, y + 0.16, z1), (w, 0.16, 0.02), "land_yellow", "zZY")
            if (i * 5 + k * 3) % 7 < 2:
                for s in (1, -1):
                    sheet(p, [(z1 + 0.05, y - 0.02), (z1 + 0.1, y + 0.9), (z1 + 0.05, y + 1.9)], a + 0.04, b - 0.04, "land_green", "x", (0, 0, s))
        if i % 3 == 0 and abs(mid) > skip:
            p.rod((a, 0.1, z1 + 0.03), (b, 2.1, z1 + 0.03), 0.02, "land_galv", seg=5, r=0.0)
            p.rod((b, 2.1, z1 + 0.03), (a, 4.2, z1 + 0.03), 0.02, "land_galv", seg=5, r=0.0)


# --- Vorschau: Kamera und Ziel in Godot-Koordinaten, dazu die Teile, die man sieht ------------------------

BUILT = ("Slab", "Steel", "Wall", "Openings", "Roof", "RoofKit", "Yard", "Trafo", "Chillers", "Pipes", "Fence", "Extras", "Screen", "Control", "Room", "Mains", "Fittings", "Lamps")
SHELL = ("Slab", "Steel", "Site")
VIEWS = {
    "front": (BUILT, (-26, 13, 62), (0, 3, 4), 32),
    "west": (BUILT, (-62, 17, 40), (-20, 2, 2), 32),
    "east": (BUILT, (56, 14, 44), (14, 2, 4), 32),
    "gate": (BUILT, (6, 2.0, 40), (-1.5, 3.4, 14), 26),
    "portal": (BUILT, (6.5, 1.7, 25), (-2, 3.0, 14), 26),
    "trafo": (BUILT, (-20, 3.4, 6), (-35, 2.0, -3), 26),
    "chillers": (BUILT, (-24, 5.5, 25), (-36, 1.6, 14), 26),
    "back": (BUILT, (-34, 15, -48), (0, 3, -8), 30),
    "roof": (BUILT, (20, 14, 22), (6, 7, 0), 26),
    "hall": (BUILT, (1.6, 1.7, 13.2), (-0.6, 2.4, -8), 20),
    "hall_back": (BUILT, (-1.6, 2.2, -12.5), (0.6, 2.4, 6), 20),
    "control": (BUILT, (-7.7, 2.3, 13.6), (-14.0, 0.7, 11.2), 20),
    "wall_right": (BUILT, (8.5, 2.2, 6.0), (18, 1.4, 0), 24),
    "wall_left": (BUILT, (-9.0, 2.4, 2.0), (-18, 1.6, -5.0), 24),
    "site": (SHELL, (-34, 16, 62), (0, 6, 0), 30),
    "site_east": (SHELL + ("Wall0", "Wall1"), (52, 12, 46), (8, 4, 4), 30),
    "site_gate": (SHELL, (10, 2.0, 34), (0, 4, 8), 24),
}


def pictures(folder, only=()):
    import bpy
    scene = stage.scene
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera"))
    sun = bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", "SUN"))
    sun.data.energy, sun.data.angle = 3.0, 0.05
    sun.rotation_euler = (math.radians(50), 0, math.radians(-38))
    glow = bpy.data.objects.new("Halle", bpy.data.lights.new("Halle", "AREA"))
    glow.data.energy, glow.data.size, glow.location = 2600.0, 20.0, (0, 0, 5.4)
    world = bpy.data.worlds.new("Vorschau")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.55, 0.68, 0.82, 1), 0.8
    ground = lib.Part("Boden")
    quad_up(ground, -90, 90, -90, 90, -0.01, "land_plank")
    ground.build()
    for ob in (cam, sun, glow):
        scene.collection.objects.link(ob)
    scene.world, scene.camera = world, cam
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 1280, 760
    scene.view_settings.view_transform = "Standard"
    for name, (parts, eye, aim, lens) in VIEWS.items():
        if only and name not in only:
            continue
        for key, part in lib.PARTS.items():
            part.object.hide_render = key != "Boden" and not key.startswith(tuple(parts)) or key in ("Tap", "Fan", "Pole")
            if key == "SiteBoard":
                part.object.location = (13.5, -25.5, 0)
        eye, aim = (lib.G2B @ Vector((*v, 1.0)) for v in (eye, aim))
        cam.location = eye.to_3d()
        cam.rotation_euler = (aim - eye).to_3d().to_track_quat("-Z", "Y").to_euler()
        cam.data.lens, cam.data.clip_end, cam.data.clip_start = lens, 400.0, 0.05
        glow.hide_render = not name.startswith(("hall", "control", "wall"))
        scene.render.filepath = os.path.join(folder, "dc_%s.png" % name)
        bpy.ops.render.render(write_still=True, scene=scene.name)


# -------------------------------------------------------------------------------------------------------------

stage = lib.Stage("SWF_Datacenter", "datacenter.glb", "Datacenter")
slab()
steel()
for k in range(COURSES):
    course(k)
openings()
roof()
roof_kit()
yard()
trafo()
chillers()
pipes()
room()
mains()
tap()
lamps()
screen()
control()
fittings()
fence()
extras()
pole()
helmet()
site_ground()
site_fence()
site_board()
site_cabins()
site_crane()
site_digger()
site_pile()
site_stacks()
site_scaffold()
result = stage.finish()
print("DATACENTER", result["total"], result["size"], result["tris"])
if "--bilder" in sys.argv:
    rest = sys.argv[sys.argv.index("--bilder") + 1:]
    pictures(rest[0], rest[1:])
