"""Grafikkarten neben der Verdia T40 (build_items.py) samt Kartons.

Ergebnis: assets/models/gpus.glb. Jedes Modell heißt wie die id seines Gegenstands (data/hardware/gpu_*.tres,
data/items/karton_gpu_*.tres) und bleibt in dessen Maß „size“. Lage wie bei der T40: Schauseite nach +Y,
Slotblech bei -X, Goldkontakte bei +Z. Keine Karte ist größer als die T40 (0,27 × 0,04 × 0,12), so passt jede
in die Plätze der Server.

Hier stehen die Gaming-Karten: Lüfter, Plastikhauben, Leuchtstreifen, kantiger Gamer-Panzer, nackte
Schürferkarte, halbhoher Sparfuchs und drei Lüfter im Kleeblatt. Karten für das Rechenzentrum baut
gpu_enterprise.py: geschlossenes Metall ohne Lüfter. Gemeinsame Teile: gpu_parts.py.

    blender -b --factory-startup -P tools/blender/build_gpus.py
"""

import importlib
import math
import os
import sys

from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import tech_parts as tech
import gpu_parts
import gpu_enterprise

for module in (lib, tech, gpu_parts, gpu_enterprise):
    importlib.reload(module)

from gpu_parts import Carton, board, bracket, fingers, fins, plug_socket, underside
from swf_lib import X, Y, Z, cut
from tech_parts import Model, circle, rect, slab, soften


def impeller(q, r, hub, n, mat, hub_mat, z0, depth, sweep=0.55, chord=0.62, skip=()):
    """Lüfterrad mit angestellten Schaufeln: Querschnitte von der Nabe zur Spitze. skip: fehlende Schaufeln."""
    for i in range(n):
        if i in skip:
            continue
        rings = []
        for k in range(3):
            f = k / 2
            rad = hub * 0.92 + (r - hub * 0.92) * f
            mid = math.tau * i / n + sweep * f
            half = math.tau / n * chord * 0.5 * (1.0 - 0.18 * f)
            lift = depth * (0.5 - 0.14 * f)
            ring = []
            for da, dz in ((-half, -lift), (half, lift - 0.0012), (half, lift), (-half, -lift + 0.0012)):
                a = mid + da
                ring.append((rad * math.cos(a), rad * math.sin(a), z0 + depth * 0.5 + dz))
            rings.append(ring)
        q.loft(rings, mat)
    q.cyl((0, 0, z0 + depth * 0.5 + 0.0006), hub, depth + 0.0012, hub_mat, "z", seg=16, r=0.0012)


def shroud(poly, mat, y0, y1, r, holes=(), bevel=0.0016, seg=4, segments=2, wall="ink"):
    """Haube aus einem Umriss von oben (x, z) mit runden Lüfterschächten (x, z, Radius)."""
    ob = slab(poly, mat, X, Z, Y, y0, y1, r, seg)
    for x, z, rad in holes:
        cut(ob, lib.to_object(Model("tmp").cyl((x, (y0 + y1) / 2, z), rad, (y1 - y0) + 0.02, wall, "y", seg=32, r=0.0).bm, None),
            "DIFFERENCE")
    soften(ob, bevel, segments)
    return ob


def turned_z(poly, cz):
    """Umriss (x, z) an der Längsachse z = cz spiegeln."""
    return [(x, 2 * cz - z) for x, z in reversed(poly)]


def turned_x(poly, cx):
    return [(2 * cx - x, z) for x, z in reversed(poly)]


def bolt_shape(x, y, s, wide=1.0):
    """Blitz, s hoch."""
    pts = [(0.16, 0.5), (-0.30, -0.08), (-0.04, -0.08), (-0.16, -0.5), (0.30, 0.10), (0.05, 0.10)]
    return [(x + a * s * wide, y + b * s) for a, b in pts]


def leaf_shape(x, y, s, turn=0.0, n=7):
    """Spitzes Blatt, s lang, Spitze in Richtung turn."""
    top = [(-0.5 + k / n, 0.26 * math.sin(math.pi * (k / n) ** 0.8)) for k in range(n)]
    pts = top + [(0.5, 0.0)] + [(a, -b) for a, b in reversed(top[1:])]
    c, w = math.cos(turn), math.sin(turn)
    return [(x + s * (a * c - b * w), y + s * (a * w + b * c)) for a, b in pts]


# --- Karten --------------------------------------------------------------------------------------

def gankmaster():
    """Gebrauchte Gaming-Karte: gezackter Panzer, Blitz in der Mitte, Leuchtstreifen überall. 0,27 × 0,04 × 0,12."""
    p = Model("gpu_blitzbyte")
    cz, fans = -0.0040, (-0.0660, 0.0660)
    board(p, -0.1328, 0.123, -0.050, 0.0490, "rack_dark")
    fingers(p, 0.010, 0.0490, 14, "rack_dark")
    p.box((0.0, -0.0100, cz), (0.234, 0.0050, 0.086), "ink", 0.0)
    fins(p, -0.112, 0.112, 21, -0.0065, 0.0105, cz, 0.094)
    # Schwarze Haube mit Zacken: vier Spitzen, eingezogene Taille
    quarter = [(0.0, -0.0430), (0.0160, -0.0430), (0.0300, -0.0550), (0.0980, -0.0550), (0.1210, -0.0385), (0.1330, -0.0420), (0.1190, -0.0120)]
    front = turned_x(quarter[1:], 0.0) + quarter
    outline = front + turned_z(front, cz)
    p.skin([shroud(outline, "ink", -0.0010, 0.0125, 0.0015, [(x, cz, 0.0440) for x in fans], 0.0014, 1, 1)])
    # Rote Panzerplatten: je Lüfter vier Klauen
    claw = [(0.0230, -0.0415), (0.0325, -0.0525), (0.0970, -0.0525), (0.1185, -0.0365), (0.1290, -0.0385), (0.1160, -0.0140),
            (0.1090, -0.0250), (0.0945, -0.0430), (0.0760, -0.0490), (0.0560, -0.0490), (0.0390, -0.0420), (0.0290, -0.0330)]
    for poly in (claw, turned_x(claw, 0.0)):
        for plate in (poly, turned_z(poly, cz)):
            ob = slab(plate, "tint", X, Z, Y, 0.0118, 0.0182, 0.0006, 1)
            soften(ob, 0.0013, 1)
            p.skin([ob])
    for x, glow in zip(fans, ("gpu_neon_cyan", "gpu_neon_pink")):
        with p.on("+y", (x, 0.0, cz)) as q:
            impeller(q, 0.0415, 0.0120, 9, "dark", "ink", 0.0010, 0.0090, 0.7)
            q.torus((0, 0, 0.0128), 0.0432, 0.0017, glow, seg=30, sides=5)
            q.ink(bolt_shape(0, 0, 0.0170), "tint", 19)
    # Blitz: das Zeichen von Blitzbyte, leuchtet
    with p.on("+y", (0.0, 0.0125, cz)) as q:
        q.plate(bolt_shape(0, 0, 0.0720, 0.72), "light", -0.0005, 0.0030)
    # Leuchtstreifen an den Längsseiten, Schrauben, Stromanschluss
    rainbow = ("gpu_neon_pink", "gpu_neon_red", "blink", "light", "led", "gpu_neon_cyan")
    for name, z in (("-z", -0.0550), ("+z", 0.0470)):
        with p.on(name, (0, 0.0058, z)) as q:
            for s in (-1, 1):
                for k in range(6):
                    q.quads([(s * (0.0365 + k * 0.0110), 0.0, 0.0098, 0.0046)], rainbow[k if s > 0 else 5 - k], 0.0002)
    with p.on("+y", (0, 0.0182, cz)) as q:
        for s in (-1, 1):
            for t in (-1, 1):
                q.screw(s * 0.1080, t * 0.0400, 0.0036, "steel", z=-0.0006, h=0.0012)
    bracket(p, -0.1335, 0.0385, -0.0590, 0.0550, "engine")
    plug_socket(p, 0.1330, 0.0020, 0.0160, 0.0290)
    underside(p, -0.0166)
    return p.build()


def hodler():
    """Ausgemusterte Schürferkarte: keine Haube, vergilbte Platine, zwei Lüfter, die nie zusammengehörten. 0,27 × 0,04 × 0,12."""
    p = Model("gpu_hodler")
    board(p, -0.1328, 0.128, -0.0540, 0.0490, "gpu_board_old")
    fingers(p, 0.012, 0.0490, 14, "gpu_board_old")
    p.box((0.0, -0.0105, -0.003), (0.236, 0.0050, 0.088), "ink", 0.0)
    for k in range(24):                                                        # Kühlrippen, ein paar davon verbogen
        bent = {5: 0.20, 6: 0.13, 17: -0.22}.get(k, 0.0)
        p.box((-0.115 + k * 0.0100, -0.0028, -0.003), (0.0020, 0.0140, 0.096), "gpu_rust" if k in (6, 17, 18) else "steel", 0.0, rot=(0, bent, 0))
    for z in (-0.034, 0.028):
        p.tube([(-0.122, -0.0050, z), (0.108, -0.0050, z), (0.122, -0.0050, z * 0.80), (0.127, -0.0050, z * 0.45), (0.127, -0.0050, 0.0)],
               0.0030, "gpu_copper", seg=6)
    # Kondensatoren und Spulen, die sonst eine Haube versteckt
    for k in range(5):
        p.cyl((-0.100 + k * 0.0130, -0.0085, -0.0515 + 0.0006 * (k % 2)), 0.0030, 0.0080, "engine", "y", seg=8, r=0.0)
    # Lüfter 1: das Original, eine Schaufel fehlt
    frame = shroud(rect(-0.0660, -0.0030, 0.0940, 0.0940), "tint_dark", 0.0045, 0.0180, 0.0130, [(-0.0660, -0.0030, 0.0425)], 0.0014, 4, 1, "tint_dark")
    p.skin([frame])
    with p.on("+y", (-0.0660, 0.0, -0.0030)) as q:
        impeller(q, 0.0405, 0.0165, 8, "engine", "ink", 0.0060, 0.0100, 0.45, skip=(5,))
    # Lüfter 2: vom Flohmarkt, schief aufgesetzt, vergilbt
    twist = 0.11
    with p.placed(Matrix.Translation((0.0580, 0.0, -0.0030)) @ Matrix.Rotation(twist, 4, "Y")) as f:
        f.skin([shroud(rect(0, 0, 0.0900, 0.0900), "tint_light", 0.0050, 0.0170, 0.0060, [(0, 0, 0.0400)], 0.0014, 3, 1, "tint_light")])
        with f.on("+y", (0, 0, 0)) as q:
            impeller(q, 0.0380, 0.0125, 5, "cream", "gpu_rust", 0.0060, 0.0090, 0.8, 0.70)
            for s in (-1, 1):
                for t in (-1, 1):
                    q.cyl((s * 0.0375, t * 0.0375, 0.0168), 0.0036, 0.0014, "ink", "z", seg=8, r=0.0)
    hub_sticker(p)
    # Kabelbinder um Rahmen und Platine, Gewebeband über der Lücke, Kabel quer über alles
    for x, z in ((0.0930, -0.0480), (0.0270, 0.0440), (0.0900, 0.0440)):
        s = 1 if z > 0 else -1
        p.tube([(x, 0.0178, z - s * 0.008), (x, 0.0178, z - s * 0.001), (x, 0.0140, z + s * 0.0045), (x, -0.0120, z + s * 0.0060),
                (x, -0.0178, z + s * 0.0010), (x, -0.0178, z - s * 0.008)], 0.0013, "white", seg=4)
        p.box((x, 0.0168, z + s * 0.0040), (0.0050, 0.0044, 0.0044), "white", 0.0008, seg=1)
    for z, turn, w in ((0.0330, 0.10, 0.0660), (0.0290, -0.42, 0.0560), (-0.0400, -0.06, 0.0640)):   # Gewebeband hält beide Rahmen
        with p.placed(Matrix.Translation((-0.0050, 0.0174 + 0.0006 * (turn < -0.1), z)) @ Matrix.Rotation(turn, 4, "Y") @ tech.face("+y", (0, 0, 0))) as q:
            q.plate(torn(w, 0.0170, 5), "engine" if turn > 0 else "steel", 0.0004, 0.0012)
    for d, mat in ((-0.0016, "gpu_neon_red"), (0.0016, "ink")):
        p.tube([(0.0620 + d, 0.0125, -0.0440), (0.0660 + d, 0.0110, -0.0530), (0.0800, 0.0085 + d, -0.0555), (0.1080, 0.0040 + d, -0.0530),
                (0.1220, 0.0010 + d, -0.0420)], 0.0014, mat, seg=5)
    p.box((0.1240, -0.0010, -0.0370), (0.0110, 0.0090, 0.0140), "white", 0.0012, seg=1)
    # Blankes, rostiges Slotblech ohne Anschlüsse; eine Schraube fehlt
    p.box((-0.1325, 0.0, -0.002), (0.0024, 0.0385, 0.1120), "steel", 0.0008, seg=1)
    with p.on("-x", (-0.1337, 0, -0.002)) as q:
        q.quads([((k - 7) * 0.0068, 0.0030, 0.0034, 0.0200) for k in range(15)], "ink", 0.0001)
        q.ink([(-0.055, -0.0185), (-0.030, -0.0185), (-0.036, -0.0135), (-0.044, -0.0145), (-0.048, -0.0100), (-0.055, -0.0110)], "gpu_rust", 0.2)
        q.ink([(0.055, 0.0185), (0.036, 0.0185), (0.040, 0.0150), (0.049, 0.0145), (0.055, 0.0105)], "gpu_rust", 0.2)
    plug_socket(p, 0.1325, 0.0000, 0.0250, 0.0280)
    underside(p, -0.0166)
    return p.build()


def torn(w, h, teeth):
    """Bandstück mit gerissenen Enden."""
    right = [(w / 2 - 0.0035 * (k % 2), -h / 2 + h * k / (teeth * 2)) for k in range(teeth * 2 + 1)]
    return right + [(-x, -y) for x, y in right]


def pickaxe(q, x, y, s, mat="ink", layer=2, turn=-0.75):
    """Spitzhacke: Stiel und geschwungenes Blatt."""
    with q.placed(Matrix.Translation((x, y, 0)) @ Matrix.Rotation(turn, 4, "Z")) as t:
        t.ink(rect(0, -0.04 * s, 0.11 * s, 0.92 * s), mat, layer)
        arc = [(0.50 * math.sin(a), 0.62 * math.cos(a) - 0.22) for a in (-1.15, -0.75, -0.38, 0.0, 0.38, 0.75, 1.15)]
        low = [(0.42 * math.sin(a), 0.44 * math.cos(a) - 0.15) for a in (0.95, 0.5, 0.0, -0.5, -0.95)]
        t.ink([(a * s, b * s) for a, b in arc + low], mat, layer)


def hub_sticker(p):
    with p.on("+y", (-0.0660, 0.0172, -0.0030)) as q:
        q.ink(circle(0, 0, 0.0140, 18), "tape", 1)
        pickaxe(q, 0, 0, 0.0210, "ink", 2)


def lite():
    """Sparsame Karte: halbe Höhe, ein Slot, ein kleiner Radiallüfter, kein Stromkabel. 0,20 × 0,022 × 0,075."""
    p = Model("gpu_verdia_lite")
    y = -0.0078
    board(p, -0.0980, 0.0975, -0.0340, 0.0285, "frame", y, 0.0032)
    fingers(p, 0.0060, 0.0285, 11, "frame", y, 0.0085)
    for k in range(17):                                                        # niedriger Kühlkörper, seitlich zu sehen
        p.box((-0.0800 + k * 0.0100, -0.0045, -0.0028), (0.0040, 0.0050, 0.0560), "steel", 0.0)
    # Glatte Haube, die nach hinten ausläuft
    side = [(-0.0975, -0.0025), (-0.0975, 0.0094), (0.0450, 0.0094), (0.0960, 0.0008), (0.0960, -0.0025)]
    cover = slab(side, "white", X, Y, Z, -0.0350, 0.0290, [0.0, 0.0030, 0.0300, 0.0020, 0.0], 5)
    cut(cover, slab([(0.120, -0.0600), (0.120, -0.0230), (0.0840, -0.0360), (0.0700, -0.0600)], "white", X, Z, Y, -0.02, 0.02, 0.004, 3), "DIFFERENCE")
    cx, cz = -0.0530, -0.0030
    cut(cover, lib.to_object(Model("tmp").cyl((cx, 0.0060, cz), 0.0255, 0.0150, "ink", "y", seg=28, r=0.0).bm, None), "DIFFERENCE")
    soften(cover, 0.0016)
    p.skin([cover])
    with p.on("+y", (cx, 0.0, cz)) as q:                                       # Radiallüfter mit vielen kurzen Schaufeln
        q.cyl((0, 0, -0.0008), 0.0250, 0.0012, "ink", "z", seg=24, r=0.0)
        for k in range(18):
            a = math.tau * k / 18
            q.box((math.cos(a) * 0.0188, math.sin(a) * 0.0188, 0.0040), (0.0090, 0.0015, 0.0070), "bezel", 0.0, rot=(0, 0, a + 0.75))
        q.cyl((0, 0, 0.0042), 0.0125, 0.0084, "tint", "z", seg=20, r=0.0016)
        q.torus((0, 0, 0.0092), 0.0256, 0.0011, "tint", seg=28, sides=5)
    # Großes Blatt auf der Haube, Luftschlitze auf der Schräge, grüner Streifen an der Seite
    with p.on("+y", (0.0130, 0.0094, -0.0030)) as q:
        q.plate(leaf_shape(0, 0, 0.0520, 0.35, 8), "tint", -0.0005, 0.0009)
        with q.placed(Matrix.Rotation(0.35, 4, "Z")) as v:
            v.quads([(-0.0060, 0.0, 0.0400, 0.0014)], "white", 0.0010)
            for k in range(3):
                for s in (-1, 1):
                    with v.placed(Matrix.Translation((-0.0130 + k * 0.0100, s * 0.0030, 0)) @ Matrix.Rotation(s * 0.75, 4, "Z")) as w:
                        w.quads([(0.0010, 0.0, 0.0085 - k * 0.0012, 0.0011)], "white", 0.0010)
    slope = math.atan2(0.0086, 0.0510)
    with p.placed(Matrix.Translation((0.0720, 0.00485, -0.0010)) @ Matrix.Rotation(-slope, 4, "Z") @ tech.face("+y", (0, 0, 0))) as q:
        q.quads([(k * 0.0070, 0.0, 0.0030, 0.0340 - abs(k - 0.5) * 0.004) for k in range(-1, 3)], "ink", 0.0002)
    with p.on("-z", (-0.0250, 0.0035, -0.0350)) as q:
        q.quads([(0, 0, 0.1200, 0.0022)], "tint", 0.0002)
        q.quads([(-0.0660, 0, 0.0040, 0.0022)], "led", 0.0002)
    bracket(p, -0.0983, 0.0212, -0.0365, 0.0365, "steel", 0.0, 0, 9)
    underside(p, y - 0.0016, -0.0030, "", 0.66)
    return p.build()


def tri():
    """Drei Lüfter in einer Haube mit Kleeblatt-Umriss, Kupferrohre am Ende. 0,27 × 0,04 × 0,12."""
    p = Model("gpu_verdia_tri")
    cz, pitch, big = -0.0040, 0.0850, 0.0530
    fans = (-0.0860, -0.0010, 0.0840)
    board(p, -0.1328, 0.1240, -0.0500, 0.0490, "frame")
    fingers(p, 0.010, 0.0490, 14, "frame")
    p.box((-0.0020, -0.0183, cz), (0.2560, 0.0022, 0.0980), "steel", 0.0008, seg=1)               # Rückplatte
    p.box((-0.0020, -0.0098, cz), (0.2440, 0.0050, 0.0860), "ink", 0.0)
    fins(p, -0.1200, 0.1180, 20, -0.0055, 0.0120, cz, 0.0920)
    for z in (-0.0330, 0.0010, 0.0250):                                        # Wärmerohre treten am Ende heraus
        p.tube([(0.1050, -0.0050, z), (0.1260, -0.0050, z), (0.1306, -0.0030, z), (0.1318, 0.0010, z), (0.1306, 0.0050, z), (0.1240, 0.0070, z)],
               0.0030, "gpu_copper", seg=8)
    # Umriss: Balken plus drei Kreise
    bar, x0, x1 = 0.0400, -0.1315, 0.1290
    arc = math.asin(bar / big)
    edge = [(x0, bar)]
    for c in fans:
        edge += [(c - big * math.cos(a), big * math.sin(a)) for a in (arc + (math.pi - 2 * arc) * k / 7 for k in range(8))]
    edge.append((x1, bar))
    outline = [(x, cz - h) for x, h in edge] + [(x, cz + h) for x, h in reversed(edge)]
    n = len(edge)
    radii = [0.0060 if i in (0, n - 1, n, 2 * n - 1) else 0.0 for i in range(2 * n)]
    cover = slab(outline, "tint", X, Z, Y, 0.0005, 0.0188, radii, 3)
    soften(cover, 0.0022, 2)                                                   # vor dem Bohren: die Ringe verdecken die Schnittkanten
    for x in fans:
        cut(cover, lib.to_object(Model("tmp").cyl((x, 0.0100, cz), 0.0405, 0.040, "ink", "y", seg=30, r=0.0).bm, None), "DIFFERENCE")
    p.skin([cover])
    for i, x in enumerate(fans):
        with p.on("+y", (x, 0.0, cz)) as q:
            impeller(q, 0.0385, 0.0110, 7, "white", "tint", 0.0040, 0.0105, -0.65 if i == 1 else 0.65, 0.66)
            q.torus((0, 0, 0.0184), 0.0408, 0.0014, "steel", seg=28, sides=4)
            q.ink(circle(0, 0, 0.0056, 12), "tape", 27.5)
    # Gelbe Hörner in den Einschnürungen: drei Hörner, drei Lüfter
    for c in ((fans[0] + fans[1]) / 2, (fans[1] + fans[2]) / 2):
        for s in (-1, 1):
            with p.on("+y", (c, 0.0186, cz)) as q:
                q.plate([(-0.0110, s * 0.0385), (0.0110, s * 0.0385), (0.0030, s * 0.0215), (-0.0030, s * 0.0215)][::-s], "tape", -0.0010, 0.0006, 0.0012, 2)
    bracket(p, -0.1335, 0.0385, -0.0590, 0.0550)
    plug_socket(p, 0.1322, 0.0125, 0.0130, 0.0270)
    p.box((-0.0010, 0.0098, -0.0572), (0.0500, 0.0046, 0.0012), "led", 0.0)
    underside(p, -0.0194, cz, "ink")
    return p.build()


def star(x, y, r, n=11, deep=0.66, wide=1.0):
    return [(x + (r if k % 2 == 0 else r * deep) * wide * math.cos(math.pi * k / n), y + (r if k % 2 == 0 else r * deep) * math.sin(math.pi * k / n))
            for k in range(2 * n)]


def fan_print(q, x, y, r, mat, back, layer):
    q.ink(circle(x, y, r, 16), back, layer)
    for outline in tech.blades(r * 0.88, r * 0.24, 5, 0.5, x, y, 2):
        q.ink(outline, mat, layer + 1)
    q.ink(circle(x, y, r * 0.27, 8), mat, layer + 2)


def cartons():
    # Gaming: rot-schwarze Kampfansage mit Sprechblase
    c = Carton("karton_gpu_blitzbyte", (0.38, 0.14, 0.24), 0.0)
    with c.side("+y") as q:
        for k in range(3):                                                     # schräge schwarze Streifen
            x = -0.172 + k * 0.034
            q.ink([(x - 0.010, -0.108), (x + 0.010, -0.108), (x + 0.056, 0.108), (x + 0.036, 0.108)], "ink")
        q.ink(star(0.036, 0.0, 0.090, 12, 0.72), "ink")
        q.ink(star(0.036, 0.0, 0.082, 12, 0.72), "tape", 2)
        q.ink(bolt_shape(0.036, 0.0, 0.106, 0.8), "ink", 3)
    for name, s in (("+z", 1), ("-z", -1)):                                    # Aufdruck weicht dem Klebeband aus
        with c.side(name) as q:
            for k in range(8):
                x = -0.170 + k * 0.047
                q.ink([(x - 0.008, -0.060), (x + 0.010, -0.060), (x + 0.022, -0.036), (x, -0.036)], "ink")
            q.ink(star(-0.115 * s, 0.014, 0.040, 11, 0.72, 1.15), "tape", 1)
            q.ink(bolt_shape(-0.115 * s, 0.014, 0.050, 0.8), "ink", 2)
            q.ink(rect(0.060 * s, 0.010, 0.150, 0.052), "ink", 1, 0.006)
            for d in (-0.036, 0.036):
                fan_print(q, 0.060 * s + d, 0.010, 0.022, "tint", "ink", 2)
    for name in ("+x", "-x"):
        c.name_at(name, 0, -0.030, 0.18, 0.030)
    c.band(0.032, 0.044, "tape", 0.158)
    c.build()

    # Ex-Schürfer: Bananenkiste vom Flohmarkt, dreimal zugeklebt
    c = Carton("karton_gpu_hodler", (0.38, 0.15, 0.25), 0.050, tape_mat="card")
    c.band(0.044, 0.052, "steel", 0.105)
    c.band(0.040, 0.036, "engine", -0.088)
    with c.side("+y") as q:
        with q.placed(Matrix.Rotation(-0.14, 4, "Z")) as t:
            t.ink(rect(-0.1420, 0.035, 0.050, 0.070), "white", 4, 0.003)
            pickaxe(t, -0.1420, 0.040, 0.046, "ink", 5)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            # Alter Aufdruck (Banane), durchgestrichen; daneben die Spitzhacke von Hand
            arc = [(-0.140 + 0.050 * math.sin(a), 0.030 - 0.050 * math.cos(a)) for a in (-1.2, -0.7, -0.2, 0.3, 0.8, 1.2)]
            low = [(-0.140 + 0.050 * math.sin(a), 0.050 - 0.052 * math.cos(a)) for a in (0.95, 0.5, 0.0, -0.5, -0.95)]
            q.ink(arc + low, "tape", 1)
            for s in (-1, 1):
                q.ink([(-0.176, -s * 0.026 - 0.003), (-0.176, -s * 0.026 + 0.003), (-0.106, s * 0.026 + 0.003), (-0.106, s * 0.026 - 0.003)], "gpu_neon_red", 2)
            pickaxe(q, 0.010, -0.018, 0.058, "ink", 1)
            tech.icon_fragile(q, 0.160, -0.014, 0.046)
            q.ink([(0.138, -0.040), (0.144, -0.040), (0.182, 0.014), (0.176, 0.014)], "gpu_neon_red", 2)       # nicht mehr zerbrechlich
    for name in ("+x", "-x"):
        c.name_at(name, 0, -0.034, 0.20)
    c.build()

    # Sparfuchs: flache Schachtel mit Blatt
    c = Carton("karton_gpu_lite", (0.28, 0.10, 0.17), 0.030, 0.007, 0.010, "tape")
    with c.side("+y") as q:
        q.ink(circle(-0.076, 0.0, 0.052, 24), "white")
        q.ink(leaf_shape(-0.076, 0.0, 0.082, 0.8), "tint_dark", 2)
        q.ink([(-0.107, -0.032), (-0.104, -0.034), (-0.062, 0.013), (-0.065, 0.015)], "white", 3)
        tech.sticker(q, 0.076, 0.0, 0.070, 0.060)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            q.ink(rect(0, -0.030, 0.240, 0.012), "white")
            q.ink(circle(-0.080, 0.008, 0.024, 18), "white")
            q.ink(leaf_shape(-0.080, 0.008, 0.038, 0.8), "tint_dark", 2)
            tech.icon_this_way_up(q, 0.082, 0.008, 0.032)
    for name in ("+x", "-x"):
        c.name_at(name, 0, -0.021, 0.135)
    c.build()

    # Drei Lüfter: großer blauer Karton mit Produktbild
    c = Carton("karton_gpu_tri", (0.40, 0.15, 0.25), 0.0)
    with c.side("+y") as q:
        q.ink([(-0.194, -0.030), (0.194, -0.080), (0.194, 0.030), (-0.194, 0.080)], "white")
        for x in (-0.092, 0.0, 0.092):                                          # gleiche Farbe, also gleiche Lage
            q.ink(circle(x, 0.0, 0.054, 24), "tint_dark", 2)
        q.ink(rect(0, 0, 0.230, 0.080), "tint_dark", 2, 0.006)
        for x in (-0.092, 0.0, 0.092):
            fan_print(q, x, 0.0, 0.041, "tint_dark", "white", 3)
    for name, s in (("+z", 1), ("-z", -1)):                                    # Aufdruck weicht dem Klebeband aus
        with c.side(name) as q:
            q.ink(rect(-0.075 * s, 0.006, 0.220, 0.074), "white", 1, 0.008)
            for x in (-0.145, -0.075, -0.005):
                fan_print(q, x * s, 0.006, 0.030, "white", "tint_dark", 2)
            tech.icon_this_way_up(q, 0.092 * s, 0.006, 0.054)
            q.ink(rect(0, -0.056, 0.380, 0.010), "tape")
    for name in ("+x", "-x"):
        c.name_at(name, 0, -0.028, 0.18, 0.032)
    c.band(0.040, 0.050, "tape", 0.168)
    c.build()


stage = lib.Stage("SWF_Gpus", "gpus.glb", "Gpus")
gankmaster()
hodler()
lite()
tri()
gpu_enterprise.cards()
cartons()
gpu_enterprise.cartons()
tech.shelve()
result = stage.finish()
print("GPUS", {k: v for k, v in result.items() if k != "parts"})
