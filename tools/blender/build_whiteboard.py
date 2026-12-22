"""Whiteboard zum Malen: Wandboard, rollbares Board, vier Stifte und der Schwamm.

Ergebnis: assets/models/whiteboard.glb mit
    BoardWall     Wandboard mit Rahmen, Klemmen und Ablage; Ursprung = Mitte der Malfläche
    BoardRoll     dasselbe Board auf einem Rollgestell; der Boden liegt bei y = -ROLL_Y
    stift_schwarz, stift_blau, stift_rot, stift_gruen    Stift, Spitze zeigt nach −z
    schwamm       Schwamm, die Filzseite zeigt nach −y
Die Malfläche selbst (1,6 × 1,0 m, Ebene z = 0, Blick aus +z) baut das Spiel: world/board/whiteboard.gd.
Die Kappe eines Stifts ist ein eigenes Unterteil („Cap…“, Ursprung an ihrer Öffnung): zum Malen
steckt das Spiel sie hinten auf. Wo Stifte und Schwamm auf der Ablage liegen, steht als „tray“
im Modell (je Platz x, y, z).

    blender -b --factory-startup -P tools/blender/build_whiteboard.py -- --preview <ordner>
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

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from swf_lib import X, Y, Z
from tech_parts import PRINT, Model, circle, rect

W, H = 1.6, 1.0               # Malfläche
RAIL = 0.026                  # Breite des Rahmens
BACK = -0.024                 # Rückseite (Wand)
LIP = 0.011                   # so weit steht der Rahmen vor der Malfläche
ROLL_Y = 1.32                 # Höhe der Mitte beim rollbaren Board
TRAY_W = 1.12
TRAY_Y = -H / 2 - RAIL - 0.030      # Boden der Ablage (Oberseite)
TRAY_Z0, TRAY_Z1 = -0.004, 0.096
PEN_R = 0.0118                # halbe Dicke der Kappe
PENS = [("stift_schwarz", "board_black"), ("stift_blau", "board_blue"), ("stift_rot", "board_red"), ("stift_gruen", "board_green")]


# --- Board -------------------------------------------------------------------------------------

def rail(p, a, b, inner, mat="board_alu"):
    """Rahmenleiste von a nach b (Punkte auf der Kante der Malfläche); inner zeigt zur Fläche."""
    a, b, n = Vector(a), Vector(b), Vector(inner)
    d = (b - a).normalized()
    # Querschnitt als (weg von der Fläche, z): Lippe über der Fläche, weich gerundet, mit Schattennut
    prof = [(-0.0015, 0.0), (-0.0015, LIP * 0.55), (0.0025, LIP), (0.0085, LIP), (0.0095, LIP - 0.0018), (0.0125, LIP - 0.0018),
            (0.0135, LIP), (RAIL - 0.007, LIP), (RAIL, LIP * 0.35), (RAIL, BACK), (0.0, BACK)]
    bm = bmesh.new()
    rings = [[bm.verts.new(q - n * u + Vector((0, 0, z))) for u, z in prof] for q in (a - d * 0.012, b + d * 0.012)]
    m = len(prof)
    for k in range(m):
        bm.faces.new((rings[0][k], rings[0][(k + 1) % m], rings[1][(k + 1) % m], rings[1][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)


def corner(p, sx, sy):
    """Eckkappe aus Kunststoff mit Schraube; greift über beide Leisten."""
    x, y = sx * W / 2, sy * H / 2
    o = RAIL + 0.004
    leg, r = 0.044, 0.016
    pts = [(-0.004, -leg), (-0.004, -0.010), (-0.010, -0.004), (-leg, -0.004), (-leg, o), (o, o), (o, -leg)]
    pts = [(x + sx * u, y + sy * v) for u, v in pts]
    if sx * sy < 0:
        pts.reverse()
    radii = [0.004, 0.004, 0.004, 0.004, 0.006, r, 0.006]
    if sx * sy < 0:
        radii.reverse()
    ob = lib.to_object(lib.prism(lib.rounded(pts, radii, 3), X, Y, Z, BACK - 0.001, LIP + 0.0045), "dark")
    tech.soften(ob, 0.0028, 2)
    p.skin([ob])
    with p.placed(Matrix.Translation((x + sx * o * 0.42, y + sy * o * 0.42, LIP + 0.0045))) as q:
        q.turned([(-0.0005, 0.0062), (0.0002, 0.0058), (0.0002, 0.0)], "ink", seg=14)
        q.screw(0, 0, 0.0046, "steel", h=0.0012)


def frame(p):
    p.box((0, 0, BACK * 0.5 - 0.004), (W + 0.02, H + 0.02, abs(BACK) - 0.010), "board_back", 0.0)
    hx, hy = W / 2, H / 2
    rail(p, (-hx, hy, 0), (hx, hy, 0), (0, -1, 0))
    rail(p, (-hx, -hy, 0), (hx, -hy, 0), (0, 1, 0))
    rail(p, (-hx, -hy, 0), (-hx, hy, 0), (1, 0, 0))
    rail(p, (hx, -hy, 0), (hx, hy, 0), (-1, 0, 0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            corner(p, sx, sy)


def tray(p):
    """Ablage: gekantetes Blech mit Vorderkante, Endkappen, Mulden für die Stifte und zwei Klemmen am Rahmen."""
    y = TRAY_Y
    prof = [(TRAY_Z0, y + 0.034), (TRAY_Z0, y), (TRAY_Z1 - 0.006, y), (TRAY_Z1, y + 0.005), (TRAY_Z1, y + 0.014), (TRAY_Z1 + 0.0024, y + 0.0155),
            (TRAY_Z1 + 0.005, y + 0.013), (TRAY_Z1 + 0.005, y - 0.001), (TRAY_Z1 - 0.004, y - 0.0045), (TRAY_Z0 - 0.0035, y - 0.0045), (TRAY_Z0 - 0.0035, y + 0.034)]
    bm = bmesh.new()
    rings = [[bm.verts.new((x, v, u)) for u, v in prof] for x in (-TRAY_W / 2, TRAY_W / 2)]
    m = len(prof)
    for k in range(m):
        bm.faces.new((rings[0][k], rings[0][(k + 1) % m], rings[1][(k + 1) % m], rings[1][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "board_alu")
    for s in (-1, 1):
        cap = lib.rounded([(TRAY_Z0 - 0.0045, y - 0.0065), (TRAY_Z1 + 0.0065, y - 0.0065), (TRAY_Z1 + 0.0065, y + 0.0175), (TRAY_Z0 + 0.012, y + 0.036), (TRAY_Z0 - 0.0045, y + 0.036)],
                          [0.002, 0.007, 0.007, 0.006, 0.002], 3)
        x0, x1 = sorted((s * (TRAY_W / 2 - 0.001), s * (TRAY_W / 2 + 0.008)))
        ob = lib.to_object(lib.prism(cap, Z, Y, X, x0, x1), "dark")
        tech.soften(ob, 0.0015, 2)
        p.skin([ob])
        # Klemme: Winkel unter der Ablage, Flügelschraube von unten an der Rahmenleiste
        x = s * (TRAY_W / 2 - 0.11)
        p.box((x, y + 0.020, TRAY_Z0 + 0.0035), (0.046, 0.052, 0.005), "steel", 0.0016, seg=1)
        p.box((x, y - 0.0075, 0.030), (0.034, 0.004, 0.062), "steel", 0.0014, seg=1)
        for d in (-0.012, 0.012):
            with p.placed(Matrix.Translation((x + d, y + 0.036, TRAY_Z0 + 0.006))) as q:
                q.screw(0, 0, 0.0040, "steel", h=0.0012)
        p.cyl((x, y - 0.014, 0.040), 0.0042, 0.014, "steel", "y", seg=10, r=0.0006)
        p.box((x, y - 0.0245, 0.040), (0.026, 0.011, 0.0044), "dark", 0.002, seg=1)
    # Mulden: schmale Gummileisten, zwischen denen die Stifte nicht rollen
    for i in range(4):
        x, _y, z = slot(i)
        for d in (-0.046, 0.046):
            bar = lib.rounded([(-0.021, 0.0), (0.021, 0.0), (0.021, 0.0052), (0.0085, 0.0052), (0.0, 0.0012), (-0.0085, 0.0052), (-0.021, 0.0052)], [0, 0, 0.002, 0.002, 0.004, 0.002, 0.002], 2)
            p.merge(lib.prism([(z + u, y + v) for u, v in bar], Z, Y, X, x + d - 0.004, x + d + 0.004), "dark")
    # Tintenstaub, der sich in der Ablage sammelt: dort, wo der Schwamm liegt, und in der Rille
    rng = random.Random(11)
    x, _y, z = slot(4)
    for k in range(30):
        near = k < 20
        cx = x + rng.uniform(-0.105, 0.105) if near else rng.uniform(-0.50, 0.50)
        cz = rng.uniform(0.014, 0.084) if near else rng.choice((0.010, 0.086)) + rng.uniform(-0.003, 0.003)
        long = rng.uniform(0.006, 0.026 if near else 0.034)
        thin = rng.uniform(0.0012, 0.0050 if near else 0.0022)
        with p.on("+y", (0, y, 0)) as q:
            q.ink(blot(rng, cx, -cz, long, thin, rng.gauss(0.0, 0.25)), "board_smear" if k % 7 == 3 else "board_stain", 1 + (k % 3) * 0.5)


def blot(rng, x, y, long, thin, turn, n=12):
    """Länglicher Fleck mit weichem, unregelmäßigem Umriss."""
    a0, a1 = rng.uniform(0, math.tau), rng.uniform(0, math.tau)
    out = []
    for i in range(n):
        a = math.tau * i / n
        k = 1.0 + 0.16 * math.sin(2 * a + a0) + 0.10 * math.sin(3 * a + a1)
        u, v = long * 0.5 * math.cos(a) * k, thin * 0.5 * math.sin(a) * k
        out.append((x + u * math.cos(turn) - v * math.sin(turn), y + u * math.sin(turn) + v * math.cos(turn)))
    return out


def slot(i):
    """Platz auf der Ablage: vier Stifte links, rechts der Schwamm. Mitte des Gegenstands."""
    if i < 4:
        return (-0.445 + 0.195 * i, TRAY_Y + 0.0012 + PEN_R + 0.0012, 0.047)
    return (0.405, TRAY_Y + 0.0275, 0.045)


def magnets(p):
    """Magnete auf der Rahmenleiste: drei runde und ein kleiner Blob, der zusieht."""
    y = H / 2 + RAIL * 0.52
    for x, mat in ((0.44, "board_red"), (0.485, "gas_yellow"), (0.53, "board_blue")):
        p.turned([(LIP - 0.001, 0.0118), (LIP + 0.0050, 0.0122), (LIP + 0.0075, 0.0106), (LIP + 0.0080, 0.0060), (LIP + 0.0072, 0.0)], mat, (x, y, 0), "z", 16)
    x = 0.64
    body = [(x + 0.0185 * math.cos(math.tau * k / 18) * (1.0 - 0.10 * math.sin(math.tau * k / 18)), y + 0.006 + 0.0235 * math.sin(math.tau * k / 18)) for k in range(18)]
    ob = lib.to_object(lib.prism(body, X, Y, Z, LIP - 0.001, LIP + 0.0085), "spring")
    tech.soften(ob, 0.0030, 2)
    p.skin([ob])
    with p.placed(Matrix.Translation((x, y + 0.011, LIP + 0.0085))) as q:
        for s in (-1, 1):
            q.ink(circle(s * 0.0062, 0, 0.0046, 14), "white")
            q.ink(circle(s * 0.0062 - 0.0012, -0.0012, 0.0026, 10), "ink", 2)      # schaut nach unten auf die Fläche
        arc = [(0.0050 * math.cos(a), -0.0085 - 0.0036 * math.sin(a)) for a in [math.pi * k / 8 for k in range(9)]]
        q.ink(arc, "ink", 1)


def wall_board():
    p = Model("BoardWall")
    frame(p)
    tray(p)
    magnets(p)
    # Wandklemmen: greifen oben und unten über den Rahmen
    for x in (-0.55, 0.12):
        clamp(p, x, 1)
    for x in (-0.68, 0.68):
        clamp(p, x, -1)
    p.build(34)
    places(p)
    return p


def clamp(p, x, s):
    y = s * (H / 2 + RAIL)
    p.box((x, y + s * 0.013, BACK + 0.0025), (0.036, 0.030, 0.005), "steel", 0.0016, seg=1)
    p.box((x, y + s * 0.0022, (BACK + LIP) / 2 + 0.001), (0.030, 0.004, LIP - BACK + 0.004), "steel", 0.0012, seg=1)
    p.box((x, y - s * 0.0045, LIP + 0.0022), (0.030, 0.015, 0.0036), "steel", 0.0012, seg=1)
    with p.placed(Matrix.Translation((x, y + s * 0.0185, BACK + 0.005))) as q:
        q.screw(0, 0, 0.0052, "steel", h=0.0016)


def places(p):
    at = []
    for i in range(5):
        at += [round(v, 5) for v in slot(i)]
    p.object["tray"] = at


def roll_board():
    p = Model("BoardRoll")
    frame(p)
    tray(p)
    magnets(p)
    floor = -ROLL_Y
    px = W / 2 + RAIL + 0.034
    zc = BACK * 0.5
    for s in (-1, 1):
        # Holm, Fußausleger und Rollen mit Bremshebel
        p.box((s * px, (floor + 0.10 + 0.36) / 2, zc), (0.034, 0.36 - floor - 0.10, 0.034), "board_alu", 0.007, seg=3)
        p.cyl((s * px, 0.363, zc), 0.0150, 0.012, "dark", "y", seg=16, r=0.004)
        foot = lib.rounded([(-0.31, 0.066), (-0.31, 0.088), (-0.05, 0.128), (0.05, 0.128), (0.31, 0.088), (0.31, 0.066), (0.05, 0.080), (-0.05, 0.080)],
                           [0.010, 0.010, 0.03, 0.03, 0.010, 0.010, 0.02, 0.02], 2)
        ob = lib.to_object(lib.prism([(zc + u, floor + v) for u, v in foot], Z, Y, X, s * px - 0.021, s * px + 0.021), "board_alu")
        tech.soften(ob, 0.004, 1)
        p.skin([ob])
        for d in (-1, 1):
            castor(p, s * px, floor, zc + d * 0.272, d)
        # Drehgelenk mit Rändelknopf: das Board hängt daran zwischen den Holmen
        p.rod((s * (W / 2 + RAIL - 0.004), 0, zc), (s * (px + 0.020), 0, zc), 0.0095, "steel", seg=14, r=0.001)
        knob = [(0.017, 0.0), (0.017, 0.012), (0.020, 0.0225), (0.034, 0.0225), (0.038, 0.0190), (0.038, 0.0)]
        p.turned([(s * u, r) for u, r in knob], "dark", (s * px, 0, zc), "x", 12)
        p.box((s * (W / 2 + RAIL + 0.002), 0, zc), (0.006, 0.090, 0.030), "steel", 0.002, seg=1)
        p.box((s * px, 0, zc), (0.044, 0.070, 0.044), "dark", 0.008)
    # Querstrebe mit Muffen
    y = floor + 0.235
    p.rod((-px, y, zc), (px, y, zc), 0.0135, "board_alu", seg=12, r=0.0)
    for s in (-1, 1):
        p.rod((s * (px - 0.055), y, zc), (s * (px - 0.012), y, zc), 0.0190, "dark", seg=12, r=0.003)
    # Rückseite: Versteifungen und ein vergessener Zettel
    for x in (-0.42, 0.42):
        p.box((x, 0, BACK - 0.004), (0.060, H - 0.03, 0.010), "board_alu", 0.003)
    with p.on("-z", (0, 0.12, BACK - 0.0005)) as q:
        for x, yy, mat, turn in ((-0.10, 0.06, "note", 0.10), (0.05, 0.02, "blush", -0.07), (0.13, 0.17, "note", 0.03)):
            with q.placed(Matrix.Translation((x, yy, 0)) @ Matrix.Rotation(turn, 4, "Z")) as n:
                n.ink(rect(0, 0, 0.076, 0.076), mat)
                for k in range(3):
                    n.ink(rect(-0.004 - 0.006 * (k == 2), 0.018 - 0.016 * k, 0.052 - 0.012 * (k == 2), 0.0036), "board_blue", 2, r=0.0015)
    p.build(34)
    places(p)
    return p


def castor(p, x, floor, z, d):
    r = 0.030
    p.cyl((x, floor + 0.064, z), 0.0085, 0.016, "steel", "y", seg=8, r=0.0)
    p.box((x, floor + 0.056, z - d * 0.006), (0.030, 0.010, 0.040), "dark", 0.004, seg=1)
    for s in (-1, 1):
        p.box((x + s * 0.0145, floor + 0.040, z - d * 0.004), (0.0035, 0.034, 0.022), "dark", 0.0014, seg=1)
    p.turned([(-0.0105, 0.012), (-0.0100, r - 0.0015), (0.0, r), (0.0100, r - 0.0015), (0.0105, 0.012)], "ink", (x, floor + r, z), "x", 14)
    p.turned([(-0.0112, 0.0), (-0.0112, 0.0135), (0.0112, 0.0135), (0.0112, 0.0)], "board_alu", (x, floor + r, z), "x", 8)
    p.box((x, floor + 0.050, z + d * 0.030), (0.024, 0.006, 0.026), "board_red", 0.0024, seg=1, rot=(d * 0.35, 0, 0))


# --- Stifte ------------------------------------------------------------------------------------

MOUTH = -0.0265               # Öffnung der Kappe
NIB = -0.0735                 # Spitze des Filzes
END = 0.0800


def pen(name, ink):
    """Filzstift: weißer Schaft mit Farbring, gummierte Griffzone, Kegel, Filz und Kappe."""
    p = Model(name)
    r = 0.0098
    p.turned([(END - 0.0010, 0.0), (END, 0.0050), (END - 0.0016, 0.0072), (END - 0.0060, 0.0080), (END - 0.0120, 0.0082)], ink, seg=18)
    p.turned([(END - 0.0125, 0.0081), (END - 0.0125, r - 0.0004), (END - 0.0137, r), (MOUTH + 0.0290, r), (MOUTH + 0.0282, r - 0.0005), (MOUTH + 0.0282, 0.004)], "white", seg=18)
    # Griffzone: Gummi mit Rillen, zur Spitze hin leicht tailliert
    ribs = [(MOUTH + 0.0284, 0.004)]
    n = 5
    for k in range(n):
        z = MOUTH + 0.0282 - 0.0056 * k
        base = r + 0.0004 - 0.0006 * math.sin(math.pi * k / (n - 1))
        ribs += [(z, base - 0.0006), (z - 0.0010, base), (z - 0.0044, base), (z - 0.0054, base - 0.0006)][0 if k == 0 else 1:]
    ribs.append((ribs[-1][0], 0.004))
    p.turned(ribs, "dark", seg=16)
    p.turned([(MOUTH + 0.0006, 0.004), (MOUTH + 0.0004, 0.0088), (MOUTH - 0.0060, 0.0086), (MOUTH - 0.0072, 0.0074), (MOUTH - 0.0220, 0.0062), (MOUTH - 0.0330, 0.0047), (MOUTH - 0.0342, 0.0040),
              (MOUTH - 0.0342, 0.0)], "white", seg=14)
    # Filz: rund zulaufend, etwas schief geschrieben; Tinte am Kragen
    p.turned([(MOUTH - 0.0325, 0.0049), (MOUTH - 0.0340, 0.0047), (MOUTH - 0.0346, 0.0036)], ink, seg=14)
    with p.placed(Matrix.Translation((0.0002, -0.0002, 0)) @ Matrix.Rotation(0.02, 4, "X")) as q:
        q.turned([(MOUTH - 0.0330, 0.0034), (NIB + 0.0075, 0.0034), (NIB + 0.0040, 0.0030), (NIB + 0.0012, 0.0019), (NIB, 0.0)], ink, seg=12)
    # Aufdruck auf dem Schaft: Farbband und ein kleiner Blob, der grinst
    wrap(p, r, 0.0300, 0.0360, ink)
    wrap(p, r, 0.0372, 0.0384, ink)
    print_on(p, r, 0.0175, ink)
    # Kappe
    c = Model("Cap_" + name.split("_")[1], origin=(0, 0, MOUTH), parent=name)
    R = PEN_R
    tip = -0.0800
    c.turned([(MOUTH, R - 0.0021), (MOUTH + 0.0002, R - 0.0004), (MOUTH - 0.0012, R + 0.0002), (MOUTH - 0.0046, R + 0.0002), (MOUTH - 0.0054, R - 0.0004), (tip + 0.0100, R - 0.0012),
              (tip + 0.0030, R - 0.0021), (tip + 0.0006, R - 0.0042), (tip, R - 0.0066), (tip, 0.0)], ink, seg=18)
    c.turned([(MOUTH - 0.0005, R - 0.0020), (MOUTH - 0.0300, R - 0.0032), (MOUTH - 0.0300, 0.0)], "ink", seg=12)      # innen dunkel
    clip = lib.rounded([(tip + 0.0050, R - 0.0032), (tip + 0.0050, R + 0.0034), (tip + 0.0085, R + 0.0046), (MOUTH + 0.0060, R + 0.0030), (MOUTH + 0.0105, R + 0.0046), (MOUTH + 0.0110, R + 0.0034),
                        (MOUTH + 0.0050, R + 0.0012), (tip + 0.0130, R + 0.0022), (tip + 0.0130, R - 0.0032)], [0, 0.002, 0.002, 0.004, 0.0008, 0.0006, 0.003, 0.001, 0], 3)
    ob = lib.to_object(lib.prism(clip, Z, Y, X, -0.0029, 0.0029), ink)
    tech.soften(ob, 0.0009, 2)
    c.skin([ob])
    p.build(38)
    c.build(38)


def wrap(p, r, z0, z1, mat, seg=18):
    """Farbring um den Schaft."""
    p.turned([(z0, r - 0.0004), (z0, r + PRINT * 0.4), (z1, r + PRINT * 0.4), (z1, r - 0.0004)], mat, seg=seg)


def print_on(p, r, zc, ink):
    """Kleines Gesicht um den Schaft gelegt (oben, von rechts lesbar)."""
    def at(u, v, h):                                                           # u entlang des Schafts, v darum
        a = v / r
        return Vector((math.sin(a) * (r + h), math.cos(a) * (r + h), zc - u))

    def patch(cx, cy, rx, ry, mat, layer, n=12, squash=None):
        bm = bmesh.new()
        ring = []
        for k in range(n):
            t = math.tau * k / n
            y = math.sin(t)
            if squash and y > 0:
                y *= squash
            ring.append(bm.verts.new(at(cx + rx * math.cos(t), cy + ry * y, PRINT * (0.8 + 0.5 * layer))))
        mid = bm.verts.new(at(cx, cy, PRINT * (0.85 + 0.5 * layer)))
        for k in range(n):
            f = bm.faces.new((mid, ring[k], ring[(k + 1) % n]))
            f.normal_update()
            if f.normal.dot(Vector((f.calc_center_median().x, f.calc_center_median().y, 0))) < 0:
                f.normal_flip()
        p.merge(bm, mat)
    patch(0, 0, 0.0082, 0.0072, ink, 0, 18)
    for s in (-1, 1):
        patch(s * 0.0031, 0.0022, 0.0014, 0.0020, "white", 1, 8)
    patch(0, -0.0014, 0.0038, 0.0034, "white", 1, 12, 0.02)


# --- Schwamm -----------------------------------------------------------------------------------

def sponge():
    """Schwamm: griffige Schale, darunter Schaum und eine Filzsohle, die schon einiges gewischt hat."""
    p = Model("schwamm")
    L, D = 0.150, 0.080
    y0 = -0.0275
    felt = lib.rounded(rect(0, 0, L, D), 0.010, 5)
    # Filzsohle: zwei Lagen, an einer Ecke umgeknickt
    bm = lib.prism(felt, X, Z, Y, y0, y0 + 0.0085)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 0.03], cuts=5, use_grid_fill=True)
    for v in bm.verts:
        d = max(0.0, (v.co.x - 0.044) / 0.031) * max(0.0, (v.co.z - 0.012) / 0.028)
        v.co.y += 0.0052 * d * d if v.co.y < y0 + 0.004 else 0.0
    ob = lib.to_object(bm, "board_felt")
    tech.soften(ob, 0.0016, 2)
    p.skin([ob])
    foam = lib.to_object(lib.prism(lib.rounded(rect(0, 0, L - 0.003, D - 0.003), 0.010, 5), X, Z, Y, y0 + 0.0080, y0 + 0.0250), "board_foam")
    tech.soften(foam, 0.0024, 2)
    p.skin([foam])
    # Schale mit Griffmulden an den Längsseiten
    rings = []
    for y, grow in ((0.0235, 0.0), (0.0260, 0.0022), (0.0330, 0.0020), (0.0400, -0.0035), (0.0500, -0.0058), (0.0540, -0.0095), (0.0550, -0.0150)):
        ring = []
        n = 44
        for k in range(n):
            a = math.tau * k / n
            c, s = math.cos(a), math.sin(a)
            e = 0.32
            x = (L / 2 + grow) * math.copysign(abs(c) ** e, c)
            z = (D / 2 + grow) * math.copysign(abs(s) ** e, s)
            pinch = math.exp(-(x / 0.034) ** 2) * (1.0 if 0.036 < y < 0.0505 else 0.35 if y >= 0.0505 else 0.0)
            z -= math.copysign(0.0075, z) * pinch
            ring.append((x, y0 + y, z))
        rings.append(ring)
    p.loft(rings, "board_shell")
    # Rippen in den Mulden, damit die Finger halten
    for s in (-1, 1):
        for k in range(5):
            x = -0.018 + 0.009 * k
            z = s * (D / 2 - 0.0050 - 0.0070 * math.exp(-(x / 0.034) ** 2))
            p.rod((x, y0 + 0.0380, z + s * 0.0010), (x, y0 + 0.0480, z), 0.0016, "dark", seg=6, r=0.0)
    # Oberseite: Etikett mit Blob, Kratzer
    with p.on("+y", (0, y0 + 0.0550, 0)) as q:
        q.ink(rect(0, 0, 0.088, 0.036), "white", 1, r=0.007, seg=4)
        q.ink(circle(-0.026, 0, 0.0125, 20), "board_blue", 2)
        for s in (-1, 1):
            q.ink(circle(-0.026 + s * 0.0044, 0.0026, 0.0030, 10), "white", 3)
        q.ink([(-0.026 + 0.0060 * math.cos(math.pi * k / 8), -0.0034 - 0.0048 * math.sin(math.pi * k / 8)) for k in range(9)], "white", 3)
        for k, w in enumerate((0.040, 0.034, 0.022)):
            q.ink(rect(-0.006 + w / 2, 0.0085 - 0.0085 * k, w, 0.0040), "ink" if k == 0 else "board_dust", 2, r=0.0018)
    # Gebrauchsspuren: Tinte in allen Farben auf dem Filz, dazu verfärbte Kanten
    rng = random.Random(4)
    with p.on("-y", (0, y0, 0)) as q:
        for k in range(12):                                                    # Grauschleier
            q.ink(blot(rng, rng.uniform(-0.046, 0.030), rng.uniform(-0.020, 0.020), rng.uniform(0.030, 0.070), rng.uniform(0.012, 0.024), rng.gauss(0.0, 0.12), 14),
                  "board_dust", 0.3 + 0.05 * k)
        for k in range(22):                                                    # Farbreste längs der Wischrichtung
            mat = ("board_smear", "board_wine", "board_moss", "board_smear", "board_black")[k % 5]
            q.ink(blot(rng, rng.uniform(-0.050, 0.034), rng.uniform(-0.030, 0.030), rng.uniform(0.014, 0.046), rng.uniform(0.0014, 0.0048), rng.gauss(0.0, 0.10), 12),
                  mat, 1.0 + 0.05 * k)
    # Der Schaum hat an den Seiten Farbe aufgesogen
    for k in range(14):
        s = 1 if k % 3 else -1
        with p.on("+z" if s > 0 else "-z", (0, 0, s * ((D - 0.003) / 2))) as q:
            q.ink(blot(rng, rng.uniform(-0.052, 0.052), y0 + rng.uniform(0.0125, 0.0165), rng.uniform(0.008, 0.026), rng.uniform(0.0020, 0.0055), rng.gauss(0.0, 0.05), 10),
                  ("board_smear", "board_stain", "board_wine")[k % 3], 0.3 + 0.04 * k)
    p.build(40)


def main():
    stage = lib.Stage("SWF_Whiteboard", "whiteboard.glb", "Whiteboard")
    wall_board()
    roll_board()
    for name, ink in PENS:
        pen(name, ink)
    sponge()
    tech.shelve(0.3)
    info = stage.finish()
    print("WHITEBOARD", info)
    if "--preview" in sys.argv:
        folder = sys.argv[sys.argv.index("--preview") + 1]
        close(stage, folder, "wandboard", ["BoardWall"], (-0.35, 0.18, 0.9))
        close(stage, folder, "ablage", ["BoardWall"], (-0.3, 0.7, 0.75), (0.28, -0.58, 0.05), 0.20)
        close(stage, folder, "ecke", ["BoardWall"], (0.3, 0.35, 0.9), (0.66, 0.5, 0), 0.16)
        close(stage, folder, "rollboard", ["BoardRoll"], (-0.45, 0.15, 0.85))
        close(stage, folder, "rueckseite", ["BoardRoll"], (0.5, 0.25, -0.8))
        close(stage, folder, "stift", ["stift_blau", "Cap_blau"], (-0.8, 0.7, -0.35))
        close(stage, folder, "spitze", ["stift_blau"], (-0.8, 0.7, -0.35))
        close(stage, folder, "schwamm", ["schwamm"], (-0.6, 0.7, 0.7))
        close(stage, folder, "filz", ["schwamm"], (-0.4, -0.8, 0.5))
    return info


def close(stage, folder, name, parts, direction, at=None, radius=0.0):
    """Vorschaubild nur mit diesen Teilen; at und radius zeigen auf eine Stelle des ersten Teils."""
    everything = dict(lib.PARTS)
    for ob in [o for o in stage.scene.collection.objects if o.type in ("LIGHT", "CAMERA")]:
        bpy.data.objects.remove(ob, do_unlink=True)
    for key, part in everything.items():
        part.object.hide_render = key not in parts
    lib.PARTS.clear()
    lib.PARTS.update({key: everything[key] for key in parts})
    bounds = stage._bounds
    if at:
        c = lib.PARTS[parts[0]].object.matrix_world @ (lib.G2B @ Vector(at).to_4d()).to_3d()
        stage._bounds = lambda _amount: (c - Vector((1, 1, 1)) * radius, c + Vector((1, 1, 1)) * radius)
    stage.preview(folder, [(name, direction, 0.0)])
    stage._bounds = bounds
    lib.PARTS.clear()
    lib.PARTS.update(everything)
    for part in everything.values():
        part.object.hide_render = False


main()
