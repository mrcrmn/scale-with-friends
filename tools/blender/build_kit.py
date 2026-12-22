"""Gebäude-Bausatz für Valley County (Blender 4.2+/5.x, über das Blender-MCP oder blender -b -P).

Baut in einer eigenen Szene „SWF_Kit“ alle Bauteile und exportiert sie nach
assets/models/kit.glb. Die Szene des Nutzers bleibt unberührt.

Konventionen (in Godot-Koordinaten, Y oben, Vorderseite +Z):
- Rastermaß 3 m. Wandteile reichen von x -1.5 bis 1.5, y 0 bis 3, Außenfläche bei z = 0.
  Hallenwände sind 6 m hoch. Wände sind nur von außen da (betreten kann man die Kulisse nicht)
  und seitlich offen, damit zwischen zwei Modulen keine Fuge zu sehen ist.
- Ursprung jedes Teils unten in der Mitte seiner Außenfläche (Dächer: Mitte der Traufhöhe).
- Materialnamen bestimmen in Godot die Farbe: kit_tint (Farbe je Gebäude), kit_trim, kit_glass,
  kit_door, kit_metal, kit_base, kit_accent, kit_fence, kit_wood. Kit.gd ordnet sie der Palette zu.
  Eigene Shader (world/life/) haben kit_wall (Putz in der Farbe des Gebäudes), kit_room (Scheibe mit
  Zimmer dahinter), kit_lamp (Lampenglas, brennt nach der Uhr) und kit_door (Farbe je Haus).
- Die Teile werden per MultiMesh hundertfach gezeichnet: Dreiecke sparen (tests/unit/test_buildings.gd).
"""

import importlib
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import swf_house as h

importlib.reload(lib)
importlib.reload(h)
from swf_house import SOFT, at, facade, frame, plain, plate, poly, put, quad, rect, sheet, soft, turned

TINT, TRIM, GLASS, DOOR, METAL, BASE, ACCENT, FENCE, WOOD = (
    "kit_tint", "kit_trim", "kit_glass", "kit_door", "kit_metal", "kit_base", "kit_accent", "kit_fence", "kit_wood")
WALL, ROOM, LAMP = "kit_wall", "kit_room", "kit_lamp"

M = 3.0             # Rastermaß
HALF = M * 0.5
# Durchlaufende Flächen reichen 1,5 mm über das Raster: Nachbarn überlappen deckungsgleich, so blitzt
# an keinem Stoß etwas durch (Rundungsfehler der Lage, T-Stöße zwischen Wand- und Fensterteil).
LAP = 0.0015
EDGE = HALF + LAP
FLOOR = 3.0
HALL_H = 6.0


# --- Wohnhäuser, Läden, Büros ----------------------------------------------------------------

def band(p, y=FLOOR):
    """Gesims oben an jedem Geschoss."""
    sheet(p, [(0.0, y), (0.05, y - 0.05), (0.055, y - 0.065), (0.055, y - 0.155), (0.0, y - 0.2)], -EDGE, EDGE, TRIM)


def wall(p):
    facade(p, -EDGE, EDGE, 0.0, FLOOR + LAP, [], WALL)
    band(p)


def plinth(p):
    """Sockel im Erdgeschoss, vor jedem Wandteil außer der Tür."""
    sheet(p, [(0.0, 0.36), (0.04, 0.33), (0.055, 0.30), (0.055, 0.0)], -EDGE, EDGE, BASE)


def window_wall(p, x0, x1, y0, y1, **style):
    facade(p, -EDGE, EDGE, 0.0, FLOOR + LAP, [(x0, x1, y0, y1)], WALL, 0.11)
    put(p, at((x0 + x1) * 0.5, y0), h.window, x1 - x0, y1 - y0, ROOM, TRIM, **style)
    band(p)


def wall_window(p):
    window_wall(p, -0.65, 0.65, 0.95, 2.35)


def wall_double(p):
    """Breites Wohnzimmerfenster mit Sturz."""
    window_wall(p, -0.95, 0.95, 0.8, 2.3, cols=3, rows=2)
    soft(p, (0.0, 2.45, 0.05), (2.2, 0.09, 0.14), TRIM, 0.02)


def wall_small(p):
    """Kleines Bad- oder Flurfenster."""
    window_wall(p, -0.36, 0.36, 1.35, 2.2, cols=1, rows=1)


def wall_tall(p):
    """Balkontür mit Glas bis fast zum Boden."""
    x, y1 = 0.62, 2.32
    facade(p, -EDGE, EDGE, 0.0, FLOOR + LAP, [(-x, x, 0.04, y1)], WALL, 0.11)
    put(p, at(0.0, 0.04), h.window, x * 2.0, y1 - 0.04, ROOM, TRIM, cols=2, rows=1, sill=False)
    plain(p, (0.0, 0.32, -0.09), (x * 2.0 - 0.1, 0.5, 0.05), TRIM, "YZ")
    band(p)


def wall_shutter(p):
    """Wohnhausfenster mit Klappläden."""
    window_wall(p, -0.55, 0.55, 0.95, 2.35)
    put(p, at(0.0, 0.95), h.shutters, 1.1, 1.4, DOOR, 0.1, 0.46)


def wall_office(p):
    """Bürofenster: breites Band mit drei Feldern und Brüstungsblech."""
    window_wall(p, -1.2, 1.2, 0.9, 2.45, cols=3, rows=1, sill=False, t=0.07)
    sheet(p, [(0.0, 0.8), (0.03, 0.77), (0.03, 0.5), (0.0, 0.47)], -1.27, 1.27, TRIM)


def wall_door(p, canopy=True):
    facade(p, -EDGE, EDGE, 0.0, FLOOR + LAP, [(-0.55, 0.55, 0.0, 2.2)], WALL, 0.09)
    h.panel_door(p, 1.1, 2.2, DOOR, TRIM, ROOM, TRIM)
    band(p)
    line = [(0.0, 0.36), (0.04, 0.33), (0.055, 0.30), (0.055, 0.0)]
    for m in (-1, 1):
        sheet(p, line, min(m * 0.66, m * EDGE), max(m * 0.66, m * EDGE), BASE)
    # Vordach auf zwei Streben, Stufe, Leuchte; unter einer Veranda entfallen Dach und Stufe
    if canopy:
        plate(p, [(0.0, 2.62), (0.85, 2.46), (0.85, 2.38), (0.0, 2.5)], -0.85, 0.85, TRIM, plane="zy", bevel=0.015)
        for m in (-1, 1):
            p.rod((m * 0.7, 2.42, 0.62), (m * 0.7, 1.98, 0.02), 0.025, TRIM, seg=6, r=0.0)
        soft(p, (0.0, 0.07, 0.4), (1.5, 0.14, 0.8), BASE, 0.03)
    soft(p, (0.95, 1.95, 0.07), (0.12, 0.2, 0.12), LAMP, 0.03)
    soft(p, (0.95, 2.07, 0.07), (0.16, 0.04, 0.15), METAL, 0.01)


def wall_door_porch(p):
    wall_door(p, False)


def wall_shop(p):
    """Schaufenster mit Oberlicht, Brüstung und Auslage."""
    x0, x1, y0, y1 = -1.25, 1.25, 0.5, 2.6
    facade(p, -EDGE, EDGE, 0.0, FLOOR + LAP, [(x0, x1, y0, y1)], WALL, 0.14)
    frame(p, x0, x1, y0, y1, h.casing(0.08, 0.05), TRIM)
    quad(p, x0, x1, y0, y1, -0.14, ROOM)
    for m in (-1, 1):
        plain(p, (m * 0.42, 1.55, -0.11), (0.045, 2.1, 0.06), TRIM, "xXZ")
    plain(p, (0.0, 2.12, -0.108), (2.5, 0.045, 0.065), TRIM, "yYZ")
    soft(p, (0.0, 0.47, 0.06), (2.76, 0.08, 0.2), TRIM, 0.02)
    # Auslage hinter der Scheibe: ein paar Silhouetten
    for x, w, t, mat in ((-0.85, 0.42, 0.34, DOOR), (-0.1, 0.5, 0.22, ACCENT), (0.8, 0.36, 0.5, TRIM)):
        soft(p, (x, y0 + t * 0.5, -0.125), (w, t, 0.05), mat, 0.02)
    band(p)


def corner(p):
    """Eckpfeiler; wird für Hallen in der Höhe gestreckt."""
    plate(p, rect(-0.17, 0.17, -0.17, 0.17), 0.0, FLOOR, TRIM, r=0.05, plane="xz", seg=2)


SPAN = 9.0          # Haustiefe unter dem Satteldach
RISE = 2.6
EAVE = 0.5
PITCH = math.atan2(RISE, SPAN * 0.5)
EAVE_Z = SPAN * 0.5 + EAVE
EAVE_Y = -EAVE * math.tan(PITCH)


def roof_gable(p):
    """3 m langes Stück Satteldach über 9 m Tiefe, First entlang X, Ursprung = Traufhöhe Mitte."""
    for m in (-1, 1):
        h.tiled_slope(p, (m * EAVE_Z, EAVE_Y), (0.0, RISE), -EDGE, EDGE, 11, TINT, TRIM)
        # Traufbrett und Regenrinne
        sheet(p, [(m * EAVE_Z, EAVE_Y + 0.17), (m * (EAVE_Z + 0.03), EAVE_Y + 0.17), (m * (EAVE_Z + 0.03), EAVE_Y - 0.05),
                  (m * (EAVE_Z - 0.06), EAVE_Y - 0.05)], -EDGE, EDGE, TRIM, "x", (0, 0, m))
        h.gutter(p, -EDGE, EDGE, m * (EAVE_Z + 0.03), EAVE_Y + 0.1, METAL, "x", m, caps=False)
    top = RISE + 0.16 / math.cos(PITCH)
    sheet(p, [(-0.24, top - 0.09), (-0.2, top + 0.02), (-0.08, top + 0.1), (0.08, top + 0.1), (0.2, top + 0.02), (0.24, top - 0.09)],
          -EDGE, EDGE, TINT, "x", (0, 1, 0))


def roof_verge(p):
    """Dachüberstand am Giebel mit Ortgangbrett; Farbe = Dach. Vorderseite +Z, x quer übers Haus."""
    out = 0.32
    for m in (-1, 1):
        line = h.tiled_slope(p, (m * EAVE_Z, EAVE_Y), (0.0, RISE), -LAP, out, 11, TINT, TRIM, "z")
        d = (Vector((0.0, RISE)) - Vector((m * EAVE_Z, EAVE_Y))).normalized()
        up = Vector((-d.y, d.x)) if d.x > 0 else Vector((d.y, -d.x))
        a, b = Vector(line[0]), Vector((0.0, RISE))
        cap = b + Vector((0.0, 0.215 / math.cos(PITCH)))
        board = [tuple(a - up * 0.06), tuple(a + up * 0.215), tuple(cap), tuple(b - Vector((0.0, 0.06 / math.cos(PITCH))))]
        plate(p, board, out - 0.01, out + 0.045, TRIM)
        # Letztes Stück Rinne mit Endkappe
        h.gutter(p, -LAP, out + 0.03, m * (EAVE_Z + 0.03), EAVE_Y + 0.1, METAL, "z", m)
    top = RISE + 0.16 / math.cos(PITCH)
    plate(p, [(-0.24, top - 0.12), (-0.2, top + 0.02), (-0.08, top + 0.1), (0.08, top + 0.1), (0.2, top + 0.02), (0.24, top - 0.12)],
          -LAP, out + 0.07, TINT)


def round_window(p, r=0.34):
    turned(p, [(r + 0.09, -0.01), (r + 0.09, 0.05), (r + 0.075, 0.065), (r + 0.015, 0.065), (r, 0.05), (r, 0.012)], TRIM, seg=20, axis="z")
    poly(p, h.disc(20, r), 0.012, ROOM)
    plain(p, (0, 0, 0.025), (0.04, r * 2, 0.03), TRIM, "xXZ")
    plain(p, (0, 0, 0.024), (r * 2, 0.04, 0.03), TRIM, "yYZ")


def gable_end(p):
    """Dreieckige Giebelwand über einer 9 m tiefen Seite (Außenfläche z = 0)."""
    half = SPAN * 0.5
    poly(p, [(-half, -LAP), (half, -LAP), (half, 0.0), (0.0, RISE + 0.02), (-half, 0.0)], 0.0, WALL)
    put(p, at(0.0, 1.05), round_window)


def gable_square(p):
    """Giebelwand mit eckigem Dachbodenfenster und Zierbalken."""
    half = SPAN * 0.5
    poly(p, [(-half, -LAP), (half, -LAP), (half, 0.0), (0.0, RISE + 0.02), (-half, 0.0)], 0.0, WALL)
    x, y0, y1 = 0.42, 0.5, 1.4
    frame(p, -x, x, y0, y1, [(0.0, 0.012), (0.0, 0.05), (0.014, 0.065), (0.085, 0.065), (0.1, 0.05), (0.1, -0.01)], TRIM)
    quad(p, -x, x, y0, y1, 0.012, ROOM)
    plain(p, (0, (y0 + y1) * 0.5, 0.025), (0.04, y1 - y0, 0.03), TRIM, "xXZ")
    plain(p, (0, (y0 + y1) * 0.5, 0.024), (x * 2, 0.04, 0.03), TRIM, "yYZ")
    for m in (-1, 1):
        p.rod((m * 1.5, 1.68, 0.03), (0.0, 2.52, 0.03), 0.045, TRIM, seg=6, r=0.0)
    plain(p, (0, 1.68, 0.03), (3.1, 0.09, 0.07), TRIM, "yYZ")


DORMER_Z = 3.2


def dormer(p):
    """Dachgaube auf der vorderen Dachfläche, Ursprung wie roof_gable. Farbe = Wand."""
    x, y0, y1, top = 0.82, 0.86, 1.98, 2.5
    w0, w1, a, b = -0.46, 0.46, 1.02, 1.86
    put(p, at(0, 0, DORMER_Z), facade, -x, x, y0, y1, [(w0, w1, a, b)], WALL, 0.08)
    put(p, at(0, a, DORMER_Z), h.window, w1 - w0, b - a, ROOM, TRIM, cols=2, rows=1, deep=0.08, t=0.07)
    put(p, at(0, 0, DORMER_Z), poly, [(-x, y1), (x, y1), (0.0, top)], 0.0, WALL)
    for m in (-1, 1):
        cheek = [(DORMER_Z, y0), (DORMER_Z, y1 + 0.02), (1.3, y1 + 0.02)]
        bm = bmesh.new()
        f = bm.faces.new([bm.verts.new((m * x, y, z)) for z, y in cheek])
        f.normal_update()
        if f.normal.x * m < 0.0:
            f.normal_flip()
        p.merge(bm, WALL)


def dormer_roof(p):
    """Dach der Gaube. Farbe = Dach."""
    for m in (-1, 1):
        h.tiled_slope(p, (m * 1.02, 1.85), (0.0, 2.5), 0.3, DORMER_Z + 0.24, 3, TINT, TRIM, "z", 0.1)
        d = Vector((-m * 1.02, 0.65)).normalized()
        n = Vector((0.65, m * 1.02)).normalized() * m
        a, b = Vector((m * 1.02, 1.85)), Vector((0.0, 2.5))
        plate(p, [tuple(a - n * 0.03), tuple(a + n * 0.14), (0.0, 2.68), (0.0, 2.46)], DORMER_Z + 0.22, DORMER_Z + 0.26, TRIM)
    plate(p, [(-0.14, 2.56), (-0.1, 2.67), (0.0, 2.72), (0.1, 2.67), (0.14, 2.56)], 0.3, DORMER_Z + 0.27, TINT)


PIPE_END = 0.35     # bis hierhin über dem Boden reicht das Fallrohr, darunter der Auslauf


def downpipe(p):
    """Fallrohr mit Schwanenhals von der Rinne zur Hauswand; Ursprung = Traufhöhe an der Wand."""
    neck = EAVE_Y - 0.45
    p.tube([(0, EAVE_Y + 0.05, EAVE + 0.105), (0, EAVE_Y - 0.08, EAVE + 0.105), (0, neck + 0.08, 0.075), (0, neck - 0.08, 0.075),
            (0, PIPE_END - FLOOR, 0.075)], 0.042, METAL, seg=8)
    for y in (neck - 0.3, PIPE_END - FLOOR + 0.25):
        p.cyl((0, y, 0.07), 0.056, 0.05, METAL, "y", seg=8, r=0.0)


def downpipe_ext(p):
    """Verlängerung des Fallrohrs um ein weiteres Geschoss."""
    p.tube([(0, PIPE_END - FLOOR, 0.075), (0, PIPE_END - FLOOR * 2.0, 0.075)], 0.042, METAL, seg=8)
    p.cyl((0, PIPE_END - FLOOR * 1.5, 0.07), 0.056, 0.05, METAL, "y", seg=8, r=0.0)


def downpipe_foot(p):
    """Auslauf des Fallrohrs über dem Boden."""
    p.tube([(0, PIPE_END + 0.02, 0.075), (0, 0.18, 0.075), (0, 0.1, 0.11), (0, 0.07, 0.26)], 0.044, METAL, seg=8)
    p.cyl((0, PIPE_END, 0.07), 0.056, 0.06, METAL, "y", seg=8, r=0.0)


def chimney(p):
    soft(p, (0, 0.9, 0), (0.66, 1.8, 0.66), BASE, 0.03)
    soft(p, (0, 0.16, 0), (0.78, 0.12, 0.78), METAL, 0.03)
    soft(p, (0, 1.86, 0), (0.84, 0.14, 0.84), TRIM, 0.03)
    for x in (-0.16, 0.16):
        turned(p, [(0.0, 1.9), (0.13, 1.9), (0.11, 2.2), (0.13, 2.24), (0.09, 2.26), (0.08, 2.12), (0.0, 2.12)], ACCENT, (x, 0, 0), 12)


def awning(p):
    """Markise über 3 m Breite, Streifen in Gebäudefarbe und Weiß, Volant mit runden Zipfeln."""
    top = [(0.02, 2.95), (0.3, 2.9), (0.8, 2.72), (1.3, 2.46), (1.34, 2.42)]
    n = 6
    w = M / n
    for i in range(n):
        x = -HALF + w * i
        mat = TINT if i % 2 == 0 else TRIM
        sheet(p, top, x, x + w, mat, "x", (0, 1, 0))
        sheet(p, [(z - 0.02, y - 0.03) for z, y in top], x, x + w, mat, "x", (0, -1, 0))
        lobe = [(x, 2.42), (x + w, 2.42), (x + w, 2.27)] + [
            (x + w * 0.5 + w * 0.5 * math.cos(a), 2.27 - 0.09 * math.sin(a)) for a in (math.pi * 0.25, math.pi * 0.5, math.pi * 0.75)] + [(x, 2.27)]
        poly(p, lobe, 1.34, mat)
        poly(p, lobe, 1.325, mat, back=True)
    for m in (-1, 1):
        p.rod((m * 1.38, 2.3, 0.02), (m * 1.38, 2.42, 1.3), 0.02, METAL, seg=6, r=0.0)
    p.rod((-HALF, 2.41, 1.32), (HALF, 2.41, 1.32), 0.022, METAL, seg=6, r=0.0)


# --- Flachdächer ------------------------------------------------------------------------------

def parapet(p):
    """Attika über der Außenwand: Blechkante mit Tropfnase, dahinter die Dachfläche. Farbe = Dach."""
    sheet(p, [(0.0, -0.04), (0.1, -0.02), (0.14, 0.02), (0.14, 0.34), (0.11, 0.38), (-0.22, 0.4), (-0.25, 0.37), (-0.25, 0.18)],
          -EDGE, EDGE, TINT, "x", (0, 0.5, 1))


def parapet_corner(p):
    """Eckstück der Attika, sitzt über dem Eckpfeiler."""
    soft(p, (0.0, 0.19, 0.0), (0.42, 0.5, 0.42), TINT, 0.04)


def roof_unit(p):
    """Lüftungsgerät auf dem Dach, 3 × 1,3 × 2 m, Ursprung unten Mitte."""
    for x in (-1.1, 1.1):
        plain(p, (x, 0.08, 0.0), (0.18, 0.16, 1.9), BASE, "xXzZ")
    soft(p, (0.0, 0.72, 0.0), (3.0, 1.12, 1.9), METAL, 0.06)
    for m in (-1, 1):
        turned(p, [(0.62, 1.27), (0.66, 1.36), (0.6, 1.38), (0.56, 1.3), (0.0, 1.3)], TRIM, (m * 0.72, 0, 0), 20)
        for k in range(3):
            soft(p, (m * 0.72, 1.33, 0.0), (1.1, 0.03, 0.09), BASE, 0.0, (0, k * math.pi / 3, 0))
        line = []
        for i in range(6):
            y = 0.32 + i * 0.13
            line += [(0.985, y), (0.955, y + 0.13)]
        sheet(p, line, m * 0.72 - 0.55, m * 0.72 + 0.55, BASE, "x", (0, 0, 1))


def table_set(p):
    """Bistrotisch mit Sonnenschirm und zwei Hockern."""
    turned(p, [(0.0, 0.0), (0.3, 0.0), (0.3, 0.03), (0.05, 0.07), (0.028, 0.12), (0.028, 2.35), (0.0, 2.36)], TRIM, seg=12)
    turned(p, [(0.0, 0.71), (0.42, 0.71), (0.45, 0.735), (0.42, 0.76), (0.0, 0.76)], TRIM, seg=20)
    n = 8
    rim, top = h.disc(n, 1.3, a0=math.pi / 8, a1=math.pi / 8 + math.tau), (0.0, 2.55, 0.0)
    for k in range(n):
        a, b = rim[k], rim[(k + 1) % n]
        mat = TINT if k % 2 == 0 else TRIM
        for flip in (False, True):
            bm = bmesh.new()
            tri = [bm.verts.new((a[0], 2.12, a[1])), bm.verts.new((b[0], 2.12, b[1])), bm.verts.new(top)]
            f = bm.faces.new(tri)
            f.normal_update()
            if (f.normal.y < 0.0) != flip:
                f.normal_flip()
            p.merge(bm, mat)
        mid = ((a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5)
        bm = bmesh.new()
        vs = [bm.verts.new(v) for v in ((a[0], 2.12, a[1]), (b[0], 2.12, b[1]), (b[0], 2.0, b[1]), (mid[0] * 1.01, 1.96, mid[1] * 1.01), (a[0], 2.0, a[1]))]
        f = bm.faces.new(vs)
        f.normal_update()
        if f.normal.dot(Vector((mid[0], 0, mid[1]))) < 0.0:
            f.normal_flip()
        p.merge(bm, mat)
    for m in (-1, 1):
        x = m * 0.78
        turned(p, [(0.0, 0.42), (0.19, 0.42), (0.21, 0.45), (0.19, 0.48), (0.0, 0.49)], ACCENT, (x, 0, 0.1), 14)
        for k in range(3):
            q = k * math.tau / 3 + 0.4
            p.rod((x + 0.1 * math.cos(q), 0.42, 0.1 + 0.1 * math.sin(q)), (x + 0.19 * math.cos(q), 0.0, 0.1 + 0.19 * math.sin(q)), 0.016, METAL, seg=6, r=0.0)


# --- Hallen und Gewerbe ------------------------------------------------------------------

def ribbed(p, x0, x1, y0, y1, mat=TINT):
    sheet(p, h.rib_line(x0, x1), y0, y1, mat, "y", (0, 0, 1))


def hall_edges(p, x0=-EDGE, x1=EDGE):
    """Sockel und Blechkante oben, durchlaufend."""
    sheet(p, [(0.0, 0.52), (0.09, 0.49), (0.11, 0.46), (0.11, 0.0)], x0, x1, BASE)
    sheet(p, [(0.0, HALL_H), (0.12, HALL_H - 0.01), (0.12, HALL_H - 0.2), (0.09, HALL_H - 0.24), (0.0, HALL_H - 0.24)], x0, x1, TRIM)


def hall_wall(p):
    ribbed(p, -EDGE, EDGE, 0.4, HALL_H - 0.1)
    hall_edges(p)


def hall_window(p):
    """Fensterband in 3,8 bis 4,9 m Höhe."""
    y0, y1, x0, x1 = 3.8, 4.9, -1.3, 1.3
    ribbed(p, -EDGE, EDGE, 0.4, y0 - 0.05)
    ribbed(p, -EDGE, EDGE, y1 + 0.05, HALL_H - 0.1)
    for m in (-1, 1):
        sheet(p, [(m * EDGE, 0.0), (m * x1, 0.0)], y0 - 0.1, y1 + 0.1, TINT, "y", (0, 0, 1))
    frame(p, x0, x1, y0, y1, h.casing(0.1, 0.085, 0.02, -0.12), TRIM)
    quad(p, x0, x1, y0, y1, -0.1, ROOM)
    for i in (-1, 1):
        plain(p, (i * 0.43, 4.35, -0.07), (0.05, 1.1, 0.06), TRIM, "xXZ")
    hall_edges(p)


def hall_door(p):
    """6 m breites Wandstück mit Sektionaltor (4,6 × 4,6 m), Rammschutz und Leuchten."""
    x1, y1 = 2.3, 4.6
    for m in (-1, 1):
        a, b = sorted((m * (M + LAP), m * (x1 + 0.2)))
        sheet(p, [(a, 0.0), (b, 0.0)], 0.0, HALL_H - 0.1, TINT, "y", (0, 0, 1))
        sheet(p, [(0.0, 0.52), (0.09, 0.49), (0.11, 0.46), (0.11, 0.0)], a, b, BASE)
        put(p, at(m * (x1 + 0.42), 0.0, 0.42), bollard, ACCENT)
        soft(p, (m * (x1 + 0.38), 3.5, 0.1), (0.16, 0.34, 0.2), LAMP, 0.03)
        soft(p, (m * (x1 + 0.38), 3.7, 0.11), (0.22, 0.06, 0.24), METAL, 0.015)
    ribbed(p, -M - LAP, M + LAP, y1 + 0.42, HALL_H - 0.1)
    # Torblatt: Sektionen mit Fuge, eine Reihe Fenster
    n = 8
    sec = y1 / n
    for i in range(n):
        y = i * sec
        sheet(p, [(-0.2, y + 0.012), (-0.165, y + 0.03), (-0.165, y + sec - 0.03), (-0.2, y + sec - 0.012), (-0.2, y + sec + 0.012)], -x1, x1, METAL)
        if i == 4:
            for k in range(4):
                put(p, at(-1.68 + k * 1.12, y + 0.14, -0.165), oval_light, 0.7, sec - 0.28)
    frame(p, -x1, x1, 0.0, y1, [(0.0, -0.2), (0.0, 0.07), (0.03, 0.1), (0.2, 0.1), (0.23, 0.07), (0.23, -0.01)], ACCENT, bottom=False)
    # Haube über dem Tor
    plate(p, [(0.0, y1 + 0.55), (0.34, y1 + 0.45), (0.36, y1 + 0.2), (0.0, y1 + 0.2)], -x1 - 0.35, x1 + 0.35, TRIM, plane="zy", bevel=0.02)
    sheet(p, [(0.0, HALL_H), (0.12, HALL_H - 0.01), (0.12, HALL_H - 0.2), (0.09, HALL_H - 0.24), (0.0, HALL_H - 0.24)], -M - LAP, M + LAP, TRIM)


def oval_light(p, w, t):
    """Kleines Fenster im Tor."""
    frame(p, -w * 0.5, w * 0.5, 0.0, t, [(0.0, 0.004), (0.0, 0.02), (0.03, 0.02), (0.04, 0.0)], TRIM)
    quad(p, -w * 0.5, w * 0.5, 0.0, t, 0.004, ROOM)


def signboard(p):
    """Ladenschild 6,4 × 1,2 m mit farbigem Rahmen und Strahlern; Ursprung = Mitte der Tafel, steht 0,45 m vor der Wand."""
    soft(p, (0, 0, 0), (6.4, 1.2, 0.16), TINT, 0.07)
    plate(p, rect(-3.08, 3.08, -0.48, 0.48), 0.06, 0.095, TRIM, 0.08, bevel=0.012)
    for x in (-2.4, 2.4):
        plain(p, (x, -0.3, -0.27), (0.12, 0.12, 0.4), METAL, "xXyY")
        plain(p, (x, -0.62, -0.4), (0.12, 0.9, 0.1), METAL)
    for x in (-2.0, 0.0, 2.0):
        p.tube([(x, 0.56, 0.0), (x, 0.82, 0.08), (x, 0.92, 0.3), (x, 0.84, 0.46)], 0.022, METAL, seg=6)
        turned(p, [(0.0, 0.02), (0.05, 0.02), (0.12, -0.1), (0.0, -0.08)][::-1], METAL, (x, 0.84, 0.48), 12)
        turned(p, [(0.0, -0.12), (0.07, -0.1), (0.07, -0.06)], LAMP, (x, 0.84, 0.48), 10)


def bollard(p, mat=METAL):
    """Poller, 1 m hoch."""
    turned(p, [(0.16, 0.0), (0.16, 0.04), (0.11, 0.07), (0.11, 0.9), (0.08, 0.98), (0.0, 1.0)], mat, seg=12)
    turned(p, [(0.114, 0.6), (0.114, 0.74)], TRIM, seg=12)


def mooring(p):
    """Festmacher-Poller am Kai, 0,65 m hoch."""
    turned(p, [(0.34, 0.0), (0.34, 0.06), (0.2, 0.12), (0.18, 0.4), (0.3, 0.52), (0.3, 0.6), (0.2, 0.66), (0.0, 0.67)], METAL, seg=14)


def container(p):
    """ISO-Container 6 × 2,6 × 2,4 m, Ursprung unten Mitte, Türen nach +X."""
    L, H, D = 6.06, 2.59, 2.44
    hl, hd = L * 0.5, D * 0.5
    # Seiten und Rückwand aus Trapezblech, zwischen Rahmenholmen
    for m in (-1, 1):
        put(p, at(0, 0, m * (hd - 0.07), 0.0 if m > 0 else math.pi), sheet, h.rib_line(-hl + 0.12, hl - 0.12, 0.36, 0.045), 0.16, H - 0.12, TINT, "y")
    put(p, at(-hl + 0.07, 0, 0, -math.pi * 0.5), sheet, h.rib_line(-hd + 0.12, hd - 0.12, 0.36, 0.045), 0.16, H - 0.12, TINT, "y")
    roof = [(x, H - 0.075 + z) for x, z in h.rib_line(-hl + 0.1, hl - 0.1, 0.74, 0.035)]
    sheet(p, roof, -hd + 0.1, hd - 0.1, TINT, "z", (0, 1, 0))
    for y, t in ((0.09, 0.16), (H - 0.07, 0.12)):
        for m in (-1, 1):
            plain(p, (0, y, m * (hd - 0.05)), (L - 0.2, t, 0.1), TINT, "yYzZ")
            plain(p, (m * (hl - 0.05), y, 0), (0.1, t, D - 0.2), TINT, "xXyY")
    for x in (-hl, hl):
        for z in (-hd, hd):
            cx, cz = x - math.copysign(0.075, x), z - math.copysign(0.075, z)
            soft(p, (cx, H * 0.5, cz), (0.13, H - 0.3, 0.13), TINT, 0.02)
            for y in (0.07, H - 0.07):
                soft(p, (cx, y, cz), (0.18, 0.15, 0.17), TRIM, 0.025)
    # Türen: zwei Flügel mit Kassetten, Verschlussstangen und Hebeln
    for m in (-1, 1):
        put(p, at(hl - 0.06, 0, -m * 0.545, math.pi * 0.5), container_leaf, H)
    put(p, at(hl - 0.075, 0, 0, math.pi * 0.5), quad, -hd + 0.1, hd - 0.1, 0.1, H - 0.1, 0.0, TINT)


def container_leaf(p, H):
    w = 0.53
    soft(p, (0, H * 0.5, 0.0), (w * 2, H - 0.34, 0.05), TINT, 0.015)
    for i in range(4):
        y = 0.32 + i * 0.52
        plain(p, (0, y + 0.2, 0.025), (w * 2 - 0.18, 0.36, 0.04), TINT, "xXyYZ")
    for x in (-0.24, 0.24):
        p.rod((x, 0.2, 0.075), (x, H - 0.2, 0.075), 0.022, TRIM, seg=6, r=0.0)
        plain(p, (x + 0.09, 1.05, 0.085), (0.24, 0.045, 0.03), TRIM)
        for y in (0.3, H - 0.3):
            plain(p, (x, y, 0.05), (0.09, 0.09, 0.08), TRIM, "xXyYZ")


def beam(p, a, b, w, mat, t=None, r=0.03):
    """Kastenträger von a nach b (Breite w quer, Höhe t)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    rot = Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
    s = lib.Part("tmp")
    soft(s, (0, 0, 0), (w, t or w, d.length), mat, r)
    bmesh.ops.transform(s.bm, matrix=Matrix.Translation((a + b) * 0.5) @ rot, verts=s.bm.verts)
    h._absorb(p, s.bm)


def crane(p):
    """Containerbrücke: Portal 16 × 12 m, Ausleger nach +Z übers Wasser."""
    W, D, H = 16.0, 12.0, 22.0
    hw, hd = W * 0.5, D * 0.5
    for x in (-hw, hw):
        for z in (-hd, hd):
            beam(p, (x, 1.3, z), (x, H, z), 0.95, TINT, r=0.12)
            # Fahrwerk: Balken mit vier Rädern auf der Schiene
            soft(p, (x, 1.1, z), (0.9, 0.55, 2.7), METAL, 0.1)
            for k in (-0.95, -0.35, 0.35, 0.95):
                p.cyl((x, 0.42, z + k), 0.38, 0.5, BASE, "x", seg=12, r=0.0)
            soft(p, (x, 0.75, z), (0.7, 0.3, 2.3), ACCENT, 0.05)
        beam(p, (x, H, -hd - 0.5), (x, H, hd + 0.5), 1.1, TINT, r=0.12)
        beam(p, (x, 8.0, -hd), (x, 8.0, hd), 0.65, TINT, r=0.08)
        beam(p, (x, 8.2, -hd), (x, H - 0.4, 0.0), 0.45, TINT, r=0.06)
        beam(p, (x, 8.2, hd), (x, H - 0.4, 0.0), 0.45, TINT, r=0.06)
    for z in (-hd, hd):
        beam(p, (-hw - 0.45, H, z), (hw + 0.45, H, z), 1.1, TINT, 1.4, 0.12)
        # Knotenbleche in den Portalecken
        for m in (-1, 1):
            plate(p, [(m * hw, H - 0.6), (m * (hw - 2.0), H - 0.6), (m * hw, H - 2.6)], z - 0.12, z + 0.12, TINT)
    # Leiter an einem Bein mit Podest auf halber Höhe
    put(p, at(hw + 0.5, 0.0, hd - 0.1, math.pi * 0.5), ladder, 1.4, 8.4, 0.56, 0.6)
    soft(p, (hw + 1.0, 8.4, hd), (1.2, 0.1, 1.6), METAL, 0.02)
    # Ausleger: zwei Obergurte und Untergurte mit Streben dazwischen
    y0, y1 = H + 1.35, H + 3.15
    za, zb = -11.0, 29.0
    for m in (-1, 1):
        x = m * (hw - 1.5)
        beam(p, (x, y0, za), (x, y0, zb), 0.5, TINT, 0.55, 0.05)
        beam(p, (x, y1, za), (x, y1, zb), 0.36, TINT, 0.36, 0.05)
        n = 11
        for i in range(n):
            z = za + (zb - za) * i / n
            z2 = za + (zb - za) * (i + 1) / n
            p.rod((x, y0, z), (x, y1, (z + z2) * 0.5), 0.12, TINT, seg=5, r=0.0)
            p.rod((x, y1, (z + z2) * 0.5), (x, y0, z2), 0.12, TINT, seg=5, r=0.0)
        # Geländer außen am Untergurt
        p.rod((x + m * 0.7, y0 + 1.1, za), (x + m * 0.7, y0 + 1.1, zb), 0.05, TRIM, seg=6, r=0.0)
        plain(p, (x + m * 0.5, y0 + 0.28, (za + zb) * 0.5), (0.7, 0.06, zb - za), METAL)
        for i in range(9):
            z = za + 0.4 + (zb - za - 0.8) * i / 8
            p.rod((x + m * 0.7, y0 + 0.28, z), (x + m * 0.7, y0 + 1.1, z), 0.04, TRIM, seg=5, r=0.0)
    for i in range(6):
        z = za + (zb - za) * i / 5
        beam(p, (-hw + 1.5, y0, z), (hw - 1.5, y0, z), 0.45, TINT, 0.45, 0.05)
    # A-Bock mit Abspannung
    apex = H + 11.0
    for m in (-1, 1):
        beam(p, (m * 4.2, y1, -6.0), (m * 1.0, apex, -3.6), 0.6, TINT, r=0.08)
        beam(p, (m * 4.2, y1, 1.0), (m * 1.0, apex, -3.6), 0.6, TINT, r=0.08)
        p.rod((m * 1.0, apex, -3.6), (m * (hw - 1.5), y1, 26.0), 0.09, METAL, seg=6, r=0.0)
        p.rod((m * 1.0, apex, -3.6), (m * (hw - 1.5), y1, 14.0), 0.09, METAL, seg=6, r=0.0)
        p.rod((m * 1.0, apex, -3.6), (m * (hw - 1.5), y1, za + 0.4), 0.09, METAL, seg=6, r=0.0)
    beam(p, (-1.4, apex, -3.6), (1.4, apex, -3.6), 0.8, TINT, r=0.1)
    p.cyl((0, apex + 0.75, -3.6), 0.22, 0.5, ACCENT, "y", seg=12, r=0.06)
    # Maschinenhaus mit Fenstern und Lüftung
    soft(p, (0, H + 4.6, -8.2), (7.6, 3.0, 4.6), TRIM, 0.18)
    soft(p, (0, H + 6.2, -8.2), (8.0, 0.25, 5.0), TINT, 0.1)
    for x in (-2.3, 0.0, 2.3):
        put(p, at(x, H + 4.1, -5.9), oval_light, 1.3, 1.0)
        put(p, at(x, H + 4.1, -10.5, math.pi), louvre, 1.4, 1.1)
    # Laufkatze mit Kanzel, Seilen und Spreader
    soft(p, (0, y0 - 0.55, 18.0), (6.4, 0.5, 3.0), METAL, 0.08)
    for m in (-1, 1):
        for k in (-1, 1):
            p.cyl((m * 3.0, y0 - 0.18, 18.0 + k * 1.1), 0.24, 0.4, BASE, "x", seg=10, r=0.0)
            p.rod((m * 1.5, y0 - 0.8, 18.0 + k * 0.8), (m * 1.5, H - 4.5, 18.0 + k * 0.8), 0.045, METAL, seg=5, r=0.0)
    put(p, at(0, H - 1.55, 21.0), cab)
    beam(p, (0, y0 - 0.6, 19.4), (0, y0 - 0.6, 21.0), 0.7, METAL, 0.4, 0.05)
    soft(p, (0, H - 4.75, 18.0), (4.4, 0.5, 1.2), ACCENT, 0.1)
    for m in (-1, 1):
        soft(p, (m * 2.7, H - 4.95, 18.0), (0.4, 0.4, 2.5), ACCENT, 0.08)
        for k in (-1, 1):
            soft(p, (m * 2.7, H - 5.25, 18.0 + k * 1.1), (0.22, 0.3, 0.22), TRIM, 0.04)


def cab(p):
    """Kranführer-Kanzel, vorn und seitlich verglast."""
    soft(p, (0, 0.15, 0), (2.2, 0.3, 2.2), TRIM, 0.06)
    soft(p, (0, 2.1, 0), (2.4, 0.25, 2.4), TINT, 0.08)
    soft(p, (0, 1.1, 0), (2.0, 1.75, 2.0), GLASS, 0.05)
    for x in (-1, 1):
        for z in (-1, 1):
            soft(p, (x * 1.0, 1.1, z * 1.0), (0.14, 1.8, 0.14), TRIM, 0.03)
    soft(p, (0, 0.62, 1.0), (2.0, 0.1, 0.1), TRIM, 0.02)


def louvre(p, w, t, mat=METAL):
    """Lüftungsgitter mit schrägen Lamellen."""
    frame(p, -w * 0.5, w * 0.5, 0.0, t, [(0.0, 0.0), (0.0, 0.04), (0.05, 0.04), (0.06, 0.0)], mat)
    line = []
    n = max(3, int(t / 0.14))
    for i in range(n):
        line += [(0.035, t * i / n), (0.004, t * (i + 1) / n)]
    sheet(p, line, -w * 0.5, w * 0.5, mat)


def ladder(p, y0, y1, w=0.5, step=0.45, mat=METAL):
    """Steigleiter, Holme bei x = ± w/2, steht 0,15 m vor der Wand."""
    for m in (-1, 1):
        p.rod((m * w * 0.5, y0, 0.15), (m * w * 0.5, y1, 0.15), 0.035, mat, seg=5, r=0.0)
    n = int((y1 - y0) / step)
    for i in range(n):
        y = y0 + step * (i + 0.5)
        plain(p, (0, y, 0.15), (w, 0.045, 0.045), mat, "yYzZ")


def insulator(p, c, y0, y1, r=0.13, n=4, mat=TRIM):
    """Keramik-Isolator mit Schirmen."""
    prof = [(0.0, y0), (r * 0.5, y0)]
    s = (y1 - y0) / n
    for i in range(n):
        y = y0 + s * i
        prof += [(r * 0.5, y + s * 0.3), (r, y + s * 0.4), (r * 0.5, y + s * 0.85)]
    prof += [(r * 0.4, y1), (0.0, y1)]
    turned(p, prof, mat, c, 10)


def transformer(p):
    soft(p, (0, 0.2, 0), (3.6, 0.4, 2.8), BASE, 0.05)
    soft(p, (0, 1.65, 0), (2.7, 2.5, 1.5), METAL, 0.1)
    soft(p, (0, 2.95, 0), (2.95, 0.14, 1.75), METAL, 0.04)
    for x in (-1.0, 1.0):
        plain(p, (x, 0.46, 0), (0.24, 0.16, 1.9), BASE, "xXzZ")
    # Kühlrippen mit Sammelrohren
    for m in (-1, 1):
        for i in range(9):
            soft(p, (-1.12 + i * 0.28, 1.6, m * 0.98), (0.07, 1.8, 0.42), METAL, 0.02)
        for y in (0.85, 2.35):
            p.rod((-1.25, y, m * 0.95), (1.25, y, m * 0.95), 0.07, METAL, seg=8, r=0.0)
    for i in range(3):
        x = -0.9 + i * 0.9
        insulator(p, (x, 0, 0.4), 3.0, 4.05, 0.2, 4)
        p.cyl((x, 4.12, 0.4), 0.05, 0.2, METAL, "y", seg=8, r=0.0)
        insulator(p, (x, 0, -0.45), 3.0, 3.55, 0.15, 3)
    # Ausdehnungsgefäß
    p.cyl((0.0, 3.75, -0.75), 0.3, 2.3, METAL, "x", seg=14, r=0.06)
    for x in (-0.8, 0.8):
        plain(p, (x, 3.25, -0.75), (0.08, 0.6, 0.2), METAL, "xXzZ")
    # Schaltkasten und Warnschild
    soft(p, (1.42, 1.5, 0.3), (0.3, 0.9, 0.6), TRIM, 0.04)
    put(p, at(-0.95, 2.05, 0.752), warning)


def warning(p):
    """Dreieckiges Warnschild mit Blitz."""
    plate(p, [(-0.24, -0.18), (0.24, -0.18), (0.0, 0.26)], 0.0, 0.025, ACCENT, 0.04)
    plate(p, [(0.03, 0.12), (-0.07, -0.03), (-0.01, -0.03), (-0.04, -0.14), (0.07, 0.02), (0.01, 0.02)], 0.024, 0.032, BASE)


def pylon(p):
    """Strommast 26 m, Leitungen quer zur Blickrichtung (entlang X)."""
    H = 26.0
    base, top = 3.2, 0.9

    def wide(y):
        return (base - (base - top) * (y / H)) * 0.5

    def strut(a, b, r=0.05):
        p.rod(a, b, r, METAL, seg=4, r=0.0)

    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rod((sx * wide(0), 0.0, sz * wide(0)), (sx * wide(H), H, sz * wide(H)), 0.13, METAL, seg=4, r=0.0)
            soft(p, (sx * wide(0), 0.2, sz * wide(0)), (0.6, 0.5, 0.6), BASE, 0.06)
    levels = [0.6, 4.6, 8.4, 11.9, 15.1, 18.0, 20.6, 23.0, 25.2]
    for k, (y, y2) in enumerate(zip(levels, levels[1:])):
        w, w2 = wide(y), wide(y2)
        for s in (-1, 1):
            strut((-w2, y2, s * w2), (w2, y2, s * w2))
            strut((s * w2, y2, -w2), (s * w2, y2, w2))
            strut((-w, y, s * w), (w2, y2, s * w2))
            strut((w, y, s * w), (-w2, y2, s * w2))
            strut((s * w, y, -w), (s * w2, y2, w2))
            strut((s * w, y, w), (s * w2, y2, -w2))
    # Traversen als flache Fachwerkarme
    for y, w in ((H - 6.0, 4.5), (H - 1.5, 3.0)):
        q = wide(y)
        for s in (-1, 1):
            tip = (s * w, y, 0.0)
            for z in (-1, 1):
                strut((s * q, y, z * q), tip, 0.07)
                strut((s * q, y + 1.0, z * q), tip, 0.06)
                strut((s * (q + (w - q) * 0.45), y, z * q * 0.55), (s * q, y + 1.0, z * q), 0.04)
            strut((s * (q + (w - q) * 0.45), y, q * 0.55), (s * (q + (w - q) * 0.45), y, -q * 0.55), 0.04)
            insulator(p, (s * (w - 0.3), 0, 0), y - 1.3, y - 0.05, 0.15, 5)
    p.rod((0, H, 0), (0, H + 0.7, 0), 0.06, METAL, seg=6, r=0.0)


def fence(p):
    """Gitterzaun: runde Pfosten mit Kappe, Holme, Stäbe vor einem zarten Gitter."""
    for x in (-HALF, HALF):
        p.cyl((x, 1.02, 0), 0.05, 2.04, METAL, seg=8, r=0.012)
    for y in (0.12, 1.02, 1.92):
        p.rod((-HALF, y, 0), (HALF, y, 0), 0.026, METAL, seg=6, r=0.0)
    for i in range(1, 12):
        plain(p, (-HALF + i * 0.25, 1.02, 0), (0.022, 1.8, 0.022), METAL, "xXzZ")
    plain(p, (0, 1.02, 0), (3.0, 1.8, 0.012), FENCE, "zZ")


def water_tower(p):
    """Wasserturm: Holzfass mit Reifen und Kegeldach auf vier verstrebten Beinen, Leiter und Umlauf."""
    for sx in (-1, 1):
        for sz in (-1, 1):
            beam(p, (sx * 2.35, 0.0, sz * 2.35), (sx * 1.9, 9.8, sz * 1.9), 0.32, METAL, r=0.05)
            soft(p, (sx * 2.35, 0.12, sz * 2.35), (0.8, 0.3, 0.8), BASE, 0.06)
    for y, w in ((3.2, 2.2), (6.6, 2.05)):
        for s in (-1, 1):
            p.rod((-w, y, s * w), (w, y, s * w), 0.08, METAL, seg=6, r=0.0)
            p.rod((s * w, y, -w), (s * w, y, w), 0.08, METAL, seg=6, r=0.0)
    for (y, w), (y2, w2) in (((0.4, 2.33), (3.2, 2.2)), ((3.2, 2.2), (6.6, 2.05)), ((6.6, 2.05), (9.7, 1.9))):
        for s in (-1, 1):
            p.rod((-w, y, s * w), (w2, y2, s * w2), 0.035, METAL, seg=5, r=0.0)
            p.rod((w, y, s * w), (-w2, y2, s * w2), 0.035, METAL, seg=5, r=0.0)
            p.rod((s * w, y, -w), (s * w2, y2, w2), 0.035, METAL, seg=5, r=0.0)
            p.rod((s * w, y, w), (s * w2, y2, -w2), 0.035, METAL, seg=5, r=0.0)
    # Umlauf mit Geländer
    turned(p, [(0.0, 9.75), (3.95, 9.75), (3.95, 9.95), (0.0, 9.95)], TRIM, seg=24)
    rail = h.disc(24, 3.85)
    for y in (10.45, 10.95):
        p.tube([(x, y, z) for x, z in rail + rail[:2]], 0.035, METAL, seg=5)
    for x, z in rail[::2]:
        p.rod((x, 9.95, z), (x, 10.95, z), 0.035, METAL, seg=5, r=0.0)
    # Fass mit Reifen, Dach mit Überstand und Kugel
    turned(p, [(0.0, 9.95), (3.05, 9.95), (3.2, 10.6), (3.22, 12.2), (3.15, 13.9), (3.1, 14.1), (0.0, 14.1)], TINT, seg=28)
    for y, r in ((10.6, 3.2), (12.1, 3.22), (13.5, 3.17)):
        turned(p, [(r, y - 0.09), (r + 0.05, y - 0.06), (r + 0.05, y + 0.06), (r, y + 0.09)], TRIM, seg=28)
    turned(p, [(0.0, 14.0), (3.45, 13.98), (3.5, 14.1), (2.0, 15.0), (0.35, 15.75), (0.0, 15.8)], TRIM, seg=28)
    p.merge(lib.ball(0.28), ACCENT, Matrix.Translation((0, 15.95, 0)))
    # Rohr in der Mitte und Leiter
    p.cyl((0, 5.0, 0), 0.3, 9.9, METAL, "y", seg=12, r=0.0)
    put(p, at(3.86, 0, 0, math.pi * 0.5), ladder, 0.3, 11.0, 0.55, 0.5)
    for y in (3.2, 6.6):
        p.rod((2.1, y, 0), (3.95, y, 0), 0.05, METAL, seg=5, r=0.0)


def smokestack(p):
    """Schlot 30 m mit Farbringen, Umlauf, Krone und Leiter."""
    def r(y):
        return 2.1 - 0.7 * (y / 30.0)
    turned(p, [(2.5, 0.0), (2.5, 1.0), (2.35, 1.25), (r(1.3), 1.3)] + [(r(y), y) for y in (10.0, 20.0, 23.3)], BASE, seg=24)
    turned(p, [(r(23.3), 23.3), (r(24.7), 24.7)], ACCENT, seg=24)
    turned(p, [(r(24.7), 24.7), (r(26.8), 26.8)], BASE, seg=24)
    turned(p, [(r(26.8), 26.8), (r(28.2), 28.2)], ACCENT, seg=24)
    turned(p, [(r(28.2), 28.2), (r(29.6), 29.6), (1.62, 29.75), (1.62, 30.2), (1.5, 30.32), (1.2, 30.3), (1.15, 29.0), (0.0, 28.9)], BASE, seg=24)
    turned(p, [(r(21.0), 20.95), (2.55, 21.0), (2.55, 21.12), (r(21.0), 21.15)], METAL, seg=24)
    rail = h.disc(16, 2.48)
    for y in (21.6, 22.1):
        p.tube([(x, y, z) for x, z in rail + rail[:2]], 0.035, METAL, seg=5)
    for x, z in rail[::2]:
        p.rod((x, 21.1, z), (x, 22.1, z), 0.035, METAL, seg=5, r=0.0)
    lean = math.atan2(0.7, 30.0)
    put(p, at(2.1, 0, 0) @ lib._rot((0, 0, lean)) @ at(0, 0, 0, math.pi * 0.5), ladder, 1.4, 29.4, 0.5, 0.6)


# --- Natur (Laub und Steine nehmen die Farbe je Instanz) ----------------------------------

class Piece:
    """Sammelt die Körper der Naturteile (in Godot-Koordinaten) zu einem Mesh."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()

    def _add(self, geom_verts, mat, xf):
        verts = [v for v in geom_verts if isinstance(v, bmesh.types.BMVert)]
        bmesh.ops.transform(self.bm, matrix=lib.G2B @ xf, verts=verts)
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = lib.MATS.index("kit_" + mat)

    def cyl(self, center, radius, height, mat="metal", seg=12, radius2=None, rot=(0, 0, 0)):
        r = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=seg, radius1=radius,
                                  radius2=radius if radius2 is None else radius2, depth=height)
        # Kegel steht in Blender entlang Z, in Godot-Koordinaten also entlang Y: zurückdrehen
        xf = Matrix.Translation(Vector(center)) @ lib._rot(rot) @ lib.G2B.inverted()
        self._add(r["verts"], mat, xf)

    def ball(self, center, radius, mat="tint", scale=(1, 1, 1), subdiv=2, jitter=0.0, seed=1):
        """Kugel (Ikosaeder), optional gestaucht und unregelmäßig (Steine, Laub)."""
        r = bmesh.ops.create_icosphere(self.bm, subdivisions=subdiv, radius=radius)
        verts = [v for v in r["verts"] if isinstance(v, bmesh.types.BMVert)]
        if jitter > 0.0:
            rnd = random.Random(seed)
            for v in verts:
                v.co *= 1.0 + rnd.uniform(-jitter, jitter)
        xf = Matrix.Translation(Vector(center)) @ Matrix.Diagonal(Vector((*scale, 1.0))) @ lib.G2B.inverted()
        self._add(verts, mat, xf)

    def build(self, bevel=0.035, at=(0, 0, 0)):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.0001)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        used = sorted({f.material_index for f in self.bm.faces})
        for f in self.bm.faces:
            f.material_index = used.index(f.material_index)
            f.smooth = True
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for i in used:
            me.materials.append(lib.material(lib.MATS[i]))
        self.object = bpy.data.objects.new(self.name, me)
        lib.STAGE.link(self.object)
        self.object.location = at
        if bevel > 0:
            mod = self.object.modifiers.new("Weich", "BEVEL")
            mod.width = bevel
            mod.segments = 2
            mod.limit_method = "ANGLE"
            mod.angle_limit = math.radians(35)
            mod.harden_normals = True
        self.layer, self.explode = 0, (0, 0, 0)
        lib.PARTS[self.name] = self


def tree_round(at):
    """Laubbaum: Stamm und drei weiche Kronen-Kugeln, etwa 5 m hoch."""
    p = Piece("tree_round")
    p.cyl((0, 1.3, 0), 0.2, 2.6, "wood", seg=10, radius2=0.14)
    p.cyl((0.35, 2.4, 0.1), 0.08, 1.0, "wood", seg=8, rot=(0, 0, -0.7))
    p.ball((0, 3.6, 0), 1.5, scale=(1, 0.92, 1), jitter=0.05, seed=3)
    p.ball((0.75, 3.1, 0.35), 1.05, jitter=0.05, seed=4)
    p.ball((-0.6, 3.0, -0.45), 1.0, jitter=0.05, seed=5)
    p.ball((0.1, 4.6, -0.2), 0.85, jitter=0.05, seed=6)
    p.build(bevel=0.0, at=at)


def tree_pine(at):
    """Nadelbaum aus drei weichen Kegeln, etwa 7 m hoch."""
    p = Piece("tree_pine")
    p.cyl((0, 0.8, 0), 0.22, 1.6, "wood", seg=10, radius2=0.16)
    for y, r, h in ((2.4, 1.9, 2.6), (4.0, 1.45, 2.3), (5.5, 0.95, 2.0)):
        p.cyl((0, y, 0), r, h, "tint", seg=14, radius2=0.12)
    p.build(bevel=0.12, at=at)


def bush(at):
    p = Piece("bush")
    p.ball((0, 0.45, 0), 0.8, scale=(1.1, 0.8, 1.0), jitter=0.06, seed=7)
    p.ball((0.65, 0.35, 0.2), 0.55, jitter=0.06, seed=8)
    p.ball((-0.55, 0.32, -0.25), 0.5, jitter=0.06, seed=9)
    p.build(bevel=0.0, at=at)


def rock(at):
    p = Piece("rock")
    p.ball((0, 0.35, 0), 1.0, scale=(1.25, 0.75, 1.0), subdiv=1, jitter=0.18, seed=11)
    p.ball((0.9, 0.15, 0.5), 0.45, scale=(1.1, 0.8, 1.0), subdiv=1, jitter=0.2, seed=12)
    p.build(bevel=0.08, at=at)


def cactus(at):
    """Säulenkaktus mit zwei Armen, etwa 3 m hoch."""
    p = Piece("cactus")
    p.cyl((0, 1.4, 0), 0.32, 2.8, seg=12)
    p.ball((0, 2.8, 0), 0.32, subdiv=2)
    for s, y, h in ((1, 1.2, 1.0), (-1, 1.6, 0.8)):
        p.cyl((s * 0.45, y, 0), 0.2, 0.5, seg=10, rot=(0, 0, math.pi * 0.5))
        p.cyl((s * 0.68, y + h * 0.5, 0), 0.2, h, seg=10)
        p.ball((s * 0.68, y + h, 0), 0.2, subdiv=2)
    p.build(bevel=0.0, at=at)


BUILDERS = [wall, wall_window, wall_double, wall_small, wall_tall, gable_square, dormer, dormer_roof, wall_shutter, wall_office, wall_door, wall_door_porch, wall_shop, plinth, corner,
            roof_gable, roof_verge, gable_end, downpipe, downpipe_ext, downpipe_foot, chimney, awning,
            parapet, parapet_corner, roof_unit, signboard, table_set, bollard, mooring,
            hall_wall, hall_window, hall_door, container, crane, transformer, pylon, fence, water_tower, smokestack]
NATURE = [tree_round, tree_pine, bush, rock, cactus]

stage = lib.Stage("SWF_Kit", "kit.glb", "Kit")
for i, fn in enumerate(BUILDERS):
    part = lib.Part(fn.__name__)
    fn(part)
    # Im Raster auslegen; ins Spiel gehen nur die Netze, ihr Ursprung bleibt
    part.build(SOFT).location = ((i % 8) * 24.0, (i // 8) * 50.0, 0.0)
for i, fn in enumerate(NATURE):
    fn((i * 24.0, 220.0, 0.0))
result = stage.finish()
print("KIT", result["tris"])
