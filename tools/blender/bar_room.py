"""Einrichtung der Bar „The Stand-up“ (build_bar.py). Früher saß hier ein Startup, danach übernahm der
Barkeeper Schulden und Möbel: Die Flaschen stehen in den alten Racks, der Tresen ist mit Laptopdeckeln
verkleidet, an der Wand hängen die Hausausweise derer, die es nicht geschafft haben.

Modelle: Room (Dielen, Wände, Balken, Holz: behält im Spiel seine Struktur), Inside (alles Kleine),
Lamps (Leuchten, werfen keinen Schatten), Apron und Cap (der Barkeeper, Körperraum des Blobs).
Maße und Plätze müssen zu world/bar.gd passen.
"""

import math

import bmesh
from mathutils import Matrix, Vector

import swf_house as h
import swf_lib as lib
import tech_parts as tech
from bar_house import (CEIL, CHIMNEY, DEPTH, DOOR, FLOOR, HALF, IN_X, IN_Z0, IN_Z1, SIDE_WINDOW, SPLIT, WALL, WINDOWS, WING_WINDOW,
                       barrel, boards, crate, glass_of, keg, lantern, low_stool)
from casino_house import TEXTS, ball, bottle_round, bottle_square, bottle_tall, globe, note, spin_y, words
from swf_lib import X, Y, Z, cut
from tech_parts import Model, circle, rect, slab, soften

RAIL = 0.98                                                                    # Höhe der Holzverkleidung
BAR_Z0, BAR_Z1, BAR_X0 = 8.20, 8.85, 0.40                                      # Tresen: Kundenkante, Rückkante, Ende am Durchgang
BAR_H = 1.04
STAGE = (1.10, 6.76, 8.90, 10.18, 0.34)                                        # Podest des Barkeepers
STOOLS = (1.35, 2.35, 3.35, 4.35, 5.35)
STOOL_Z = 7.74
DART = (-IN_X, 1.46, 3.20)                                                     # Wandpunkt hinter der Mitte der Scheibe
OCHE = -4.19
SLATE = (4.68, 1.62, 1.12, 1.30)                                               # Tafel: z, y, Breite, Höhe
STOVE = (6.15, 6.60)
CHAIR = (5.72, 5.30)
TABLE = (-0.80, 3.10)
POST = (SPLIT, 5.55)
LAMPS = ((1.9, 8.45), (3.5, 8.45), (5.1, 8.45))                                # Pendel über dem Tresen
SHADES = ((-0.80, 3.10), (-4.10, 5.45), (4.90, 3.30))                          # Emailleschirme im Raum


def room():
    floor_and_walls()
    inside()
    lamps()
    apron()
    cap()


# --- Raum -----------------------------------------------------------------------------------------

def floor_and_walls():
    p = Model("Room")
    planks(p)
    walls(p)
    ceiling(p)
    counter_wood(p)
    furniture(p)
    p.build(40)


def planks(p):
    """Dielen in drei Tönen, verschieden lang; einzelne sind durch andere ersetzt."""
    w = 0.212
    n = round(IN_X * 2 / w)
    w = IN_X * 2 / n
    cells = {"bar_oak": [], "bar_oak_b": [], "bar_oak_c": [], "bar_plank": []}
    for i in range(n):
        x = -IN_X + w * (i + 0.5)
        cuts = [IN_Z0, IN_Z0 + 1.6 + 2.3 * ((i * 7) % 11) / 11, IN_Z0 + 5.4 + 2.0 * ((i * 5) % 9) / 9, IN_Z0 + 8.4 + 1.2 * ((i * 3) % 7) / 7, IN_Z1]
        for k, (a, b) in enumerate(zip(cuts, cuts[1:])):
            roll = (i * 13 + k * 29) % 23
            mat = "bar_plank" if roll == 4 else ("bar_oak_c" if roll in (1, 9, 15) else ("bar_oak_b" if roll % 2 else "bar_oak"))
            cells[mat].append((x, (a + b) / 2, w - 0.007, b - a - 0.007))
    p.box((0, FLOOR - 0.024, (IN_Z0 + IN_Z1) / 2), (IN_X * 2, 0.04, IN_Z1 - IN_Z0), "bar_walnut", 0.0)
    for mat, rects in cells.items():
        p.quads_xz(rects, mat, FLOOR)


def walls(p):
    door = (DOOR[0], DOOR[1], 0.0, DOOR[2])
    side = SIDE_WINDOW
    runs = (("+z", (0, 0, IN_Z0), -IN_X, IN_X, [door, *WINDOWS, WING_WINDOW]),
            ("-z", (0, 0, IN_Z1), -IN_X, IN_X, []),
            ("-x", (IN_X, 0, 0), IN_Z0, IN_Z1, [side]),
            ("+x", (-IN_X, 0, 0), -IN_Z1, -IN_Z0, []))
    for name, at, a, b, holes in runs:
        with p.on(name, at) as q:
            boards(q, a, b, 0.0, RAIL, holes, "bar_wains", 0.022, 0.17, 0.010)
            h.facade(q, a, b, RAIL, CEIL, holes, "bar_plaster", depth=0.0)
            for x0, x1 in gaps(a, b, [k for k in holes if k[2] < RAIL]):
                q.box(((x0 + x1) / 2, RAIL + 0.01, 0.040), (x1 - x0, 0.055, 0.080), "bar_walnut", 0.012, seg=1)
                q.box(((x0 + x1) / 2, 0.06, 0.034), (x1 - x0, 0.12, 0.028), "bar_walnut", 0.006, seg=1)
            for k in holes:
                w, high = k[1] - k[0], k[3] - k[2]
                with q.placed(Matrix.Translation(((k[0] + k[1]) / 2, k[2], 0))) as f:
                    h.frame(f, -w / 2, w / 2, 0.0, high, h.casing(0.10, 0.045, 0.014), "bar_walnut", bottom=k[2] > 0)
                    if k[2] > 0:
                        f.box((0, -0.03, 0.05), (w + 0.30, 0.055, 0.22), "bar_walnut", 0.014, seg=1)


def gaps(a, b, holes):
    out, low = [], a
    for k in sorted(holes):
        out.append((low, k[0] - 0.10))
        low = k[1] + 0.10
    return [*out, (low, b)]


def ceiling(p):
    cz = (IN_Z0 + IN_Z1) / 2
    p.quads_xz([(0, cz, IN_X * 2, IN_Z1 - IN_Z0)], "bar_ceiling", CEIL, -1)
    for x in (-5.4, -3.9, -0.7, 1.0, 2.7, 4.4, 6.1):                           # Deckenbalken
        p.box((x, CEIL - 0.07, cz), (0.15, 0.16, IN_Z1 - IN_Z0), "bar_walnut", 0.016, seg=1)
    # Hier stand die Außenwand, bis der Billardtisch kam: Unterzug mit drei Pfosten und Kopfbändern
    p.box((SPLIT, CEIL - 0.15, cz), (0.24, 0.30, IN_Z1 - IN_Z0), "bar_oak_c", 0.022, seg=1)
    x, z = POST
    p.box((x, CEIL / 2 - 0.05, z), (0.19, CEIL - 0.10, 0.19), "bar_oak_c", 0.022, seg=1)
    for s in (-1, 1):
        a, b = Vector((x, 2.42, z + s * 0.06)), Vector((x, 2.96, z + s * 0.58))
        p.rod(a, b, 0.055, "bar_oak_c", seg=6, r=0.0)
    for zz in (IN_Z0 + 0.08, IN_Z1 - 0.08):
        p.box((x, CEIL / 2 - 0.05, zz), (0.20, CEIL - 0.10, 0.16), "bar_oak_c", 0.02, seg=1)


def counter_top():
    top = [(BAR_X0, BAR_Z0), (IN_X, BAR_Z0), (IN_X, BAR_Z1), (BAR_X0 + 0.62, BAR_Z1), (BAR_X0 + 0.62, IN_Z1), (BAR_X0, IN_Z1)]
    return top if lib.area(top) > 0 else top[::-1]


def counter_wood(p):
    top = counter_top()
    rounds = [0.28 if v == (BAR_X0, BAR_Z0) else 0.02 for v in top]
    plate = slab(tech.rounded(top, rounds, 6), "bar_walnut", X, Z, Y, FLOOR + BAR_H - 0.07, FLOOR + BAR_H)
    soften(plate, 0.018, 2)
    p.skin([plate])
    core = tech.rounded(lib.inset(top, 0.13), [max(0.0, r - 0.12) for r in rounds], 5)
    p.merge(lib.prism(core, X, Z, Y, FLOOR, FLOOR + BAR_H - 0.06), "bar_wains")
    x0, x1, z0, z1, high = STAGE
    p.box(((x0 + x1) / 2, FLOOR + high / 2, (z0 + z1) / 2), (x1 - x0, high, z1 - z0), "bar_oak_b", 0.02, seg=1)
    # Unterschrank der Rückwand
    p.box((3.93, FLOOR + 0.46, 10.50), (5.68, 0.92, 0.58), "bar_wains", 0.02, seg=1)
    p.box((3.93, FLOOR + 0.945, 10.49), (5.74, 0.055, 0.64), "bar_walnut", 0.014, seg=1)


def furniture(p):
    pew(p, (-4.75, FLOOR, 0.56), 3.10)
    # Fensterbank des Publikums gegenüber vom Whiteboard
    with p.placed(Matrix.Translation((5.40, FLOOR, 0.52))) as q:
        q.box((0, 0.43, 0), (2.40, 0.06, 0.50), "bar_walnut", 0.014, seg=1)
        for x in (-1.0, 0.0, 1.0):
            q.box((x, 0.21, 0), (0.07, 0.40, 0.42), "bar_walnut", 0.012, seg=1)
    # Wandbord für die Gläser der Zuschauer
    p.box((-IN_X + 0.17, FLOOR + 1.06, 5.88), (0.34, 0.05, 1.10), "bar_walnut", 0.014, seg=1)
    for z in (5.45, 6.31):
        p.rod((-IN_X + 0.02, FLOOR + 0.76, z), (-IN_X + 0.26, FLOOR + 1.03, z), 0.022, "bar_walnut", seg=6, r=0.0)
    # Tür nach hinten
    with p.on("-z", (-0.6, 0, IN_Z1)) as q:
        h.frame(q, -0.48, 0.48, 0.0, 2.12, h.casing(0.11, 0.05, 0.014), "bar_walnut", bottom=False)
        q.box((0, 1.06, 0.004), (0.96, 2.12, 0.05), "bar_red_dark", 0.01, seg=1)
        for y, high in ((0.52, 0.76), (1.52, 0.90)):
            q.box((0, y, 0.030), (0.66, high, 0.014), "bar_red", 0.008, seg=1)
    # Bretterwand hinter der Dartscheibe: Jeder Fehlwurf hat hier sein Loch hinterlassen
    with p.on("+x", (-IN_X + 0.022, 0, -DART[2] * 0)) as q:
        boards(q, -DART[2] - 0.82, -DART[2] + 0.82, RAIL + 0.04, 2.52, [], "bar_plank_b", 0.026, 0.205, 0.012)
        for s in (-1, 1):
            q.box((-DART[2] + s * 0.85, (RAIL + 2.56) / 2, 0.018), (0.07, 2.56 - RAIL, 0.050), "bar_walnut", 0.010, seg=1)
        q.box((-DART[2], 2.56, 0.018), (1.78, 0.08, 0.055), "bar_walnut", 0.010, seg=1)


def pew(p, at, w):
    """Kirchenbank aus der abgerissenen Kapelle, Lehne an der Wand."""
    with p.placed(Matrix.Translation(Vector(at))) as q:
        q.box((0, 0.44, 0.02), (w, 0.05, 0.46), "bar_oak_b", 0.014, seg=1)
        q.box((0, 0.76, -0.23), (w, 0.46, 0.045), "bar_oak_b", 0.012, rot=(-0.10, 0, 0), seg=1)
        for x in (-w / 2, 0.0, w / 2):
            side = [(0.26, 0.0), (0.26, 0.40), (0.20, 0.50), (-0.12, 0.54), (-0.20, 1.02), (-0.28, 1.02), (-0.28, 0.0)]
            q.skin([softened(slab(side, "bar_walnut", Z, Y, X, x - 0.032, x + 0.032, 0.04, 3))])


def softened(ob, r=0.010):
    soften(ob, r, 1)
    return ob


# --- Einrichtung ----------------------------------------------------------------------------------

def inside():
    p = Model("Inside")
    counter(p)
    back_bar(p)
    for x in STOOLS:
        office_stool(p, (x, FLOOR, STOOL_Z), 0.4 * x)
    dart_corner(p)
    stove(p)
    armchair(p)
    tables(p)
    badges(p)
    signs(p)
    clutter(p)
    p.build(45)["texts"] = TEXTS.get("Inside", {})


LIDS = ("bar_steel", "ink", "bar_steel", "bar_lid", "bar_steel", "frame", "bar_steel", "bar_gold_lid")


def counter(p):
    """Laptopdeckel als Verkleidung, Fußstange aus Kupferrohr, Zapfanlage, Kasse, Trinkgeld."""
    w, high = 0.505, 0.345
    x0, x1 = BAR_X0 + 0.34, IN_X - 0.05
    cols = 12
    step = (x1 - x0) / cols
    with p.on("-z", (0, FLOOR, BAR_Z0 + 0.13)) as q:                           # x der Zeichnung = −x
        for r in range(2):
            for c in range(cols):
                i = r * cols + c
                x, y = -(x0 + step * (c + 0.5)), 0.33 + r * (high + 0.035)
                tilt = 0.012 * math.sin(i * 2.3)
                with q.placed(Matrix.Translation((x, y, 0.0)) @ Matrix.Rotation(tilt, 4, "Z")) as f:
                    f.plate(rect(0, 0, w - 0.01, high), LIDS[(i * 5 + r) % 8], 0.0, 0.016, r=0.025, seg=2)
                    logo(f, i, 0.0165)
                    if i % 3 != 1:
                        sticker(f, i, 0.0165)
    with p.on("-x", (BAR_X0 + 0.13, FLOOR, 0)) as q:                           # Stirnseite am Durchgang
        for r in range(2):
            for c in range(4):
                i = 40 + r * 4 + c
                q.plate([(BAR_Z0 + 0.42 + c * 0.54 + a, 0.33 + r * (high + 0.035) + b) for a, b in rect(0, 0, w, high)], LIDS[(i * 3) % 8], 0.0, 0.016, r=0.025, seg=2)
                with q.placed(Matrix.Translation((BAR_Z0 + 0.42 + c * 0.54, 0.33 + r * (high + 0.035), 0))) as f:
                    logo(f, i, 0.0165)
    r = [(IN_X - 0.02, BAR_Z0 - 0.05), (BAR_X0 + 0.30, BAR_Z0 - 0.05), (BAR_X0 + 0.05, BAR_Z0 + 0.04), (BAR_X0 - 0.05, BAR_Z0 + 0.30), (BAR_X0 - 0.05, IN_Z1 - 0.02)]
    p.tube([(a, FLOOR + 0.20, b) for a, b in r], 0.024, "bar_copper", seg=8)
    for x in (1.0, 2.9, 4.8, 6.6):
        p.rod((x, FLOOR + 0.20, BAR_Z0 - 0.05), (x, FLOOR + 0.20, BAR_Z0 + 0.14), 0.014, "bar_copper", seg=6, r=0.0)
    y = FLOOR + BAR_H
    taps(p, (3.0, y, BAR_Z0 + 0.34))
    till(p, (5.95, y, BAR_Z0 + 0.36))
    jar(p, (4.30, y, BAR_Z0 + 0.20))
    bell(p, (1.62, y + 0.0, BAR_Z0 + 0.42))
    for x, z, f in ((1.18, 0.17, 0.75), (2.38, 0.15, 0.30), (4.72, 0.18, 0.0), (5.30, 0.16, 0.9)):
        coaster(p, (x, y, BAR_Z0 + z))
        glass_of(p, (x, y + 0.006, BAR_Z0 + z), f)
    for k in range(6):
        p.cyl((3.55 + 0.004 * math.sin(k * 2), y + 0.004 + k * 0.007, BAR_Z0 + 0.17), 0.052, 0.006, ("bar_card", "bar_red", "bar_card")[k % 3], "y", seg=14, r=0.0)
    # Lappen über der Kante, Schale mit Erdnüssen
    p.turned([(0.0, 0.0), (0.0, 0.055), (0.045, 0.085), (0.045, 0.078), (0.012, 0.050), (0.012, 0.0)], "bar_glaze", (2.02, y, BAR_Z0 + 0.19), "y", 16)
    p.cyl((2.02, y + 0.026, BAR_Z0 + 0.19), 0.066, 0.026, "bar_card", "y", seg=12, r=0.008)
    p.box((0.72, y + 0.006, 9.55), (0.34, 0.012, 0.42), "bar_red", 0.005, rot=(0, 0.15, 0), seg=1)
    crate(p, (0.70, y, 10.42), 0.05, "bar_yellow")


def logo(f, i, z):
    """Erfundene Firmenzeichen, jeder Deckel ein anderes."""
    dark = "ink" if LIDS[(i * 5 + (i // 12)) % 8] not in ("ink", "frame") else "bar_steel"
    k = i % 5
    if k == 0:
        f.plate(circle(0, 0.01, 0.032, 12), dark, z - 0.002, z + 0.001)
    elif k == 1:
        f.plate([(-0.035, -0.02), (0.035, -0.02), (0.0, 0.045)], dark, z - 0.002, z + 0.001)
    elif k == 2:
        for d in (-1, 1):
            f.plate(rect(d * 0.022, 0.01, 0.026, 0.060), dark, z - 0.002, z + 0.001, r=0.006)
    elif k == 3:
        f.plate([(0.0, 0.045), (0.038, 0.01), (0.0, -0.025), (-0.038, 0.01)][::-1], dark, z - 0.002, z + 0.001)
    else:
        f.plate(rect(0, 0.01, 0.07, 0.022), dark, z - 0.002, z + 0.001, r=0.008)


STICKERS = ("bar_red", "bar_yellow", "casino_green", "casino_blue", "casino_paper", "bar_neon_flat")


def sticker(f, i, z):
    for n in range(1 + i % 3):
        a = i * 2.4 + n * 2.2
        x, y = 0.15 * math.cos(a), 0.105 * math.sin(a)
        mat = STICKERS[(i + n * 2) % 6]
        with f.placed(Matrix.Translation((x, y, 0)) @ Matrix.Rotation(0.5 * math.sin(a * 1.7), 4, "Z")) as s:
            if (i + n) % 3 == 0:
                s.plate(circle(0, 0, 0.034, 10), mat, z - 0.001, z + 0.0015)
            elif (i + n) % 3 == 1:
                s.plate(rect(0, 0, 0.082, 0.044), mat, z - 0.001, z + 0.0015, r=0.006)
                s.plate(rect(0, 0, 0.056, 0.007), "ink", z, z + 0.002)
            else:
                star = [((0.040 if k % 2 == 0 else 0.018) * math.sin(math.pi * k / 5), (0.040 if k % 2 == 0 else 0.018) * math.cos(math.pi * k / 5)) for k in range(10)]
                s.plate(star[::-1], mat, z - 0.001, z + 0.0015)


def taps(p, at):
    """Zapfanlage aus Heizungsrohr, drei Hähne mit Griffen aus Werkzeugstielen."""
    x, y, z = at
    p.box((x, y + 0.012, z - 0.02), (0.92, 0.024, 0.34), "bar_steel", 0.008, seg=1)
    p.quads_xz([(x - 0.40 + k * 0.05, z - 0.10, 0.018, 0.12) for k in range(17)], "ink", y + 0.0248)
    for s in (-1, 1):
        p.cyl((x + s * 0.34, y + 0.21, z), 0.030, 0.40, "bar_copper", "y", seg=12, r=0.0)
        p.cyl((x + s * 0.34, y + 0.05, z), 0.046, 0.05, "bar_brass", "y", seg=12, r=0.008)
        ball(p, (x + s * 0.34, y + 0.42, z), 0.044, "bar_brass")
    p.cyl((x, y + 0.42, z), 0.030, 0.68, "bar_copper", "x", seg=12, r=0.0)
    for k, mat in enumerate(("bar_red", "bar_oak_c", "casino_green")):
        a = x + (k - 1) * 0.21
        p.cyl((a, y + 0.42, z), 0.040, 0.06, "bar_brass", "x", seg=12, r=0.006)
        p.tube([(a, y + 0.41, z - 0.03), (a, y + 0.40, z - 0.10), (a, y + 0.34, z - 0.125), (a, y + 0.29, z - 0.125)], 0.013, "bar_brass", seg=8)
        p.turned([(0.0, 0.0), (0.0, 0.013), (0.02, 0.016), (0.10, 0.024), (0.17, 0.030), (0.20, 0.022), (0.21, 0.0)], mat, (a, y + 0.455, z - 0.01), "y", 10)
    # Altes Manometer in der Mitte
    with p.on("-z", (x, y + 0.42, z - 0.028)) as q:
        q.cyl((0.105, 0.075, 0.0), 0.046, 0.03, "bar_brass", "z", seg=18, r=0.004)
        q.cyl((0.105, 0.075, 0.004), 0.038, 0.03, "casino_paper", "z", seg=18, r=0.0)
        q.box((0.113, 0.086, 0.021), (0.030, 0.005, 0.003), "bar_red", 0.0, rot=(0, 0, 0.9))


def till(p, at):
    """Kasse: ein Röhrenrechner der Vorgängerfirma. Bildschirm zum Barkeeper, hinten kleben Zettel."""
    m = spin_y(at, math.pi + 0.35)
    with p.placed(m) as q:
        q.box((0, 0.045, 0.0), (0.40, 0.09, 0.38), "bar_faded", 0.014, seg=1)
        q.box((0, 0.27, 0.05), (0.38, 0.34, 0.22), "bar_faded", 0.03, seg=2)
        q.box((0, 0.27, 0.20), (0.27, 0.25, 0.20), "bar_faded", 0.05, seg=2)
        q.box((0, 0.28, -0.062), (0.31, 0.25, 0.012), "ink", 0.02, seg=1)
        q.box((0, 0.28, -0.066), (0.27, 0.21, 0.012), "casino_screen", 0.02, seg=1)
        q.box((0, 0.028, -0.27), (0.38, 0.03, 0.14), "bar_faded", 0.008, seg=1)
        for r in range(3):
            q.quads_xz([(-0.155 + c * 0.034, -0.235 - r * 0.036, 0.027, 0.028) for c in range(10)], "casino_paper", 0.0436)
        q.box((0.07, 0.33, 0.302), (0.09, 0.09, 0.004), "note", 0.0, rot=(0, 0, 0.12))
        q.box((-0.06, 0.24, 0.302), (0.09, 0.09, 0.004), "blush", 0.0, rot=(0, 0, -0.08))
    n = m.to_3x3() @ Vector((0, 0, -1))
    note("Inside", "till", m @ Vector((0, 0.28, -0.0735)), (n.x, n.z), 0.23, 0.15)


def jar(p, at):
    x, y, z = at
    p.turned([(0.0, 0.0), (0.0, 0.075), (0.14, 0.080), (0.17, 0.062), (0.195, 0.062), (0.195, 0.054), (0.02, 0.054), (0.02, 0.0)], "casino_window", at, "y", 16)
    for k in range(9):
        p.cyl((x + 0.030 * math.cos(k * 2.2), y + 0.012 + k * 0.007, z + 0.030 * math.sin(k * 2.2)), 0.028, 0.007, "bar_brass" if k % 3 else "bar_copper", "y", seg=10, r=0.0, rot=(0.25 * math.sin(k), 0, 0.2 * math.cos(k)))
    p.box((x, y + 0.080, z - 0.083), (0.115, 0.070, 0.004), "casino_paper", 0.0)
    note("Inside", "tips", (x, y + 0.080, z - 0.0862), (0, -1), 0.105, 0.058)


def bell(p, at):
    """Release-Glocke: Wer läutet, zahlt."""
    x, y, z = at
    p.box((x, y + 0.012, z), (0.26, 0.024, 0.16), "bar_walnut", 0.008, seg=1)
    for s in (-1, 1):
        p.rod((x + s * 0.105, y + 0.02, z), (x + s * 0.105, y + 0.31, z), 0.010, "bar_brass", seg=8)
    p.rod((x - 0.12, y + 0.30, z), (x + 0.12, y + 0.30, z), 0.010, "bar_brass", seg=8)
    p.turned([(0.0, 0.085), (0.010, 0.082), (0.05, 0.062), (0.11, 0.050), (0.14, 0.032), (0.155, 0.0)], "bar_brass", (x, y + 0.125, z), "y", 20)
    p.turned([(0.004, 0.0), (0.004, 0.078)], "ink", (x, y + 0.125, z), "y", 16)
    p.rod((x, y + 0.18, z), (x, y + 0.075, z), 0.006, "bar_red", seg=6, r=0.0)
    ball(p, (x, y + 0.072, z), 0.016, "bar_red")
    p.box((x, y + 0.035, z - 0.079), (0.20, 0.040, 0.006), "bar_brass", 0.004, seg=1)


def coaster(p, at):
    p.cyl((at[0], at[1] + 0.003, at[2]), 0.055, 0.006, "bar_card", "y", seg=14, r=0.0)


def back_bar(p):
    """Drei alte 19-Zoll-Racks als Flaschenregal, dahinter warmes Licht; ein Server läuft noch."""
    z = IN_Z1
    kinds = (bottle_tall, bottle_round, bottle_square)
    colors = ("casino_green", "bar_bottle", "bar_rust", "bar_bottle", "casino_red", "casino_blue", "bar_brass")
    y0, y1 = FLOOR + 0.975, 2.66
    for r in range(3):
        cx = 2.02 + r * 1.90
        w = 1.76
        p.box((cx, (y0 + y1) / 2, z - 0.02), (w - 0.10, y1 - y0 - 0.06, 0.03), "casino_amber", 0.0)
        for s in (-1, 1):
            for dz in (0.05, 0.36):
                p.box((cx + s * (w / 2 - 0.035), (y0 + y1) / 2, z - dz), (0.07, y1 - y0, 0.045), "frame", 0.008, seg=1)
            with p.on("-z", (cx + s * (w / 2 - 0.035), y0, z - 0.3826)) as q:  # Rasterlöcher der Rackschienen
                q.quads([(0, 0.05 + k * 0.0445, 0.018, 0.018) for k in range(36)], "ink", 0.0006)
        for yy in (y0 + 0.02, y1 - 0.02):
            p.box((cx, yy, z - 0.205), (w, 0.045, 0.36), "frame", 0.008, seg=1)
        for row in range(3):
            y = y0 + 0.045 + row * 0.545
            if row:
                p.box((cx, y - 0.018, z - 0.20), (w - 0.13, 0.028, 0.31), "bar_steel", 0.006, seg=1)
            if r == 1 and row == 0:
                live_server(p, cx, y, z)
                continue
            n = 9
            for i in range(n):
                roll = (i * 5 + row * 3 + r * 4) % 11
                if roll == 3:
                    continue
                x = cx - (w - 0.32) / 2 + (w - 0.32) * i / (n - 1) + 0.02 * math.sin(i * 2.7 + row)
                with p.placed(spin_y((x, y, z - 0.20 + 0.05 * math.sin(i * 1.7 + r)), math.pi / 2)) as q:
                    kinds[(i + row * 2 + r) % 3](q, (0, 0, 0), colors[(i * 2 + row * 3 + r * 2 + i // 3) % 7], 1.06 + 0.12 * math.sin(i * 1.9 + row))
    # Speisekarte aus Schiefer
    p.box((3.92, 2.91, z - 0.03), (4.30, 0.46, 0.05), "bar_walnut", 0.014, seg=1)
    p.box((3.92, 2.91, z - 0.045), (4.18, 0.36, 0.04), "bar_slate", 0.006, seg=1)
    note("Inside", "menu", (3.92, 2.91, z - 0.068), (0, -1), 4.0, 0.27)
    # Gläser zum Trocknen auf dem Unterschrank
    for i in range(7):
        x = 1.32 + 0.105 * i
        p.turned([(0.0, 0.039), (0.0, 0.043), (0.135, 0.034), (0.135, 0.0)], "casino_window", (x, FLOOR + 0.975, z - 0.50), "y", 10)


def live_server(p, cx, y, z):
    p.box((cx, y + 0.135, z - 0.20), (1.40, 0.26, 0.30), "bezel", 0.012, seg=1)
    with p.on("-z", (cx, y + 0.135, z - 0.352)) as q:
        for r in range(2):
            for c in range(9):
                q.box((-0.56 + c * 0.108, 0.058 - r * 0.118, 0.0), (0.094, 0.100, 0.012), "rack_dark", 0.004, seg=1)
                q.box((-0.56 + c * 0.108, 0.030 - r * 0.118, 0.008), (0.056, 0.008, 0.004), "led" if (c * 3 + r) % 4 else "bar_neon", 0.0)
        q.box((0.52, 0.0, 0.004), (0.22, 0.20, 0.014), "ink", 0.006, seg=1)
        q.box((0.53, 0.02, 0.012), (0.20, 0.13, 0.004), "note", 0.0, rot=(0, 0, 0.06))
    note("Inside", "server", (cx - 0.53, y + 0.155, z - 0.3665), (0, -1), 0.18, 0.11)


def office_stool(p, at, yaw):
    """Barhocker aus Bürostühlen: Kreuz ohne Rollen, dicke Gasfeder, geflicktes Polster."""
    x, y, z = at
    for k in range(5):
        a = yaw + math.tau * k / 5
        p.rod((x, y + 0.085, z), (x + 0.24 * math.cos(a), y + 0.035, z + 0.24 * math.sin(a)), 0.022, "ink", seg=6, r=0.0)
        p.cyl((x + 0.235 * math.cos(a), y + 0.018, z + 0.235 * math.sin(a)), 0.026, 0.036, "bar_rubber", "y", seg=8, r=0.0)
    p.cyl((x, y + 0.24, z), 0.034, 0.34, "ink", "y", seg=10, r=0.0)
    p.cyl((x, y + 0.52, z), 0.020, 0.26, "bar_steel", "y", seg=10, r=0.0)
    p.torus((x, y + 0.29, z), 0.170, 0.012, "bar_steel", "y", 18, 5)
    for k in range(3):
        a = yaw + math.tau * k / 3
        p.rod((x, y + 0.29, z), (x + 0.170 * math.cos(a), y + 0.29, z + 0.170 * math.sin(a)), 0.009, "bar_steel", seg=5, r=0.0)
    p.turned([(0.640, 0.0), (0.640, 0.180), (0.665, 0.205), (0.700, 0.205), (0.728, 0.180), (0.736, 0.12), (0.730, 0.0)], "bar_leather", at, "y", 18)
    p.torus((x, y + 0.655, z), 0.196, 0.010, "bar_brass", "y", 18, 5)
    if round(x * 10) % 3 == 0:                                                 # Klebeband auf dem Riss
        p.box((x + 0.03, y + 0.737, z), (0.17, 0.004, 0.045), "bar_steel", 0.0, rot=(0, yaw, 0))
        p.box((x + 0.05, y + 0.739, z + 0.01), (0.15, 0.004, 0.045), "bar_steel", 0.0, rot=(0, yaw + 1.2, 0))


def dart_corner(p):
    """Umrandung, Gummimatte, Wurflinie, Tafel und Hausregeln. Die Scheibe selbst: bar_darts.py."""
    x, y, z = DART
    with p.on("+x", (x + 0.05, y, z)) as q:
        q.turned([(0.0, 0.425), (0.045, 0.430), (0.075, 0.415), (0.085, 0.385), (0.080, 0.352), (0.045, 0.330), (0.0, 0.330)], "bar_rubber", (0, 0, 0), "z", 36)   # Reifen als Schutzring
        for k in range(18):                                                    # Profilblöcke
            a = math.tau * k / 18
            q.box((0.425 * math.cos(a), 0.425 * math.sin(a), 0.040), (0.030, 0.052, 0.062), "bar_rubber", 0.004, rot=(0, 0, a), seg=1)
        for k in range(34):                                                    # Löcher im Holz, je weiter weg desto seltener
            a = k * 2.399
            r = 0.47 + 0.34 * ((k * 7) % 13) / 13
            px, py = r * math.cos(a), r * math.sin(a)
            if abs(px) < 0.80 and -0.40 < py < 1.0:
                q.plate(circle(px, py, 0.0055 + 0.002 * (k % 3), 6), "ink", 0.0, 0.0045)
    p.box((-IN_X + 1.32, FLOOR + 0.005, z), (2.50, 0.010, 0.92), "bar_rubber", 0.004, seg=1)
    p.box((OCHE, FLOOR + 0.007, z), (0.055, 0.014, 1.30), "bar_brass", 0.004, seg=1)
    sz, sy, sw, sh = SLATE
    with p.on("+x", (-IN_X, sy, sz)) as q:
        q.box((0, 0, 0.022), (sw + 0.12, sh + 0.12, 0.044), "bar_walnut", 0.012, seg=1)
        q.box((0, 0, 0.032), (sw, sh, 0.034), "bar_slate", 0.004, seg=1)
        q.box((0, -sh / 2 - 0.075, 0.075), (sw * 0.8, 0.022, 0.11), "bar_walnut", 0.006, seg=1)
        for k, (a, mat) in enumerate(((-0.24, "casino_paper"), (-0.10, "casino_paper"), (0.05, "bar_yellow"))):
            q.cyl((a, -sh / 2 - 0.056, 0.085 + 0.01 * (k % 2)), 0.009, 0.075 - 0.02 * k, mat, "x", seg=7, r=0.0)
        q.box((0.26, -sh / 2 - 0.044, 0.080), (0.14, 0.042, 0.055), "bar_red", 0.008, seg=1)
    with p.on("+x", (-IN_X, 1.72, 1.62)) as q:                                 # Hausregeln
        q.box((0, 0, 0.018), (0.86, 1.02, 0.036), "bar_red_dark", 0.012, seg=1)
        q.box((0, 0, 0.026), (0.78, 0.94, 0.028), "bar_card", 0.004, seg=1)
        for a in (-0.35, 0.35):
            for b in (-0.43, 0.43):
                q.cyl((a, b, 0.042), 0.010, 0.006, "bar_brass", "z", seg=8, r=0.0)
    note("Inside", "rules", (-IN_X + 0.0415, 1.72, 1.62), (1, 0), 0.70, 0.86)
    # Spot über der Scheibe
    p.tube([(x + 0.03, 2.70, z), (x + 0.30, 2.78, z), (x + 0.62, 2.72, z)], 0.014, "ink", seg=6)


def stove(p):
    """Gusseiserner Ofen mit Glut, Rohr zum Schornstein, Korb voll Holz und Platinen zum Anzünden."""
    x, z = STOVE
    p.box((x, FLOOR + 0.012, z), (1.06, 0.024, 1.10), "bar_slate", 0.008, seg=1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rod((x + sx * 0.17, FLOOR + 0.17, z + sz * 0.17), (x + sx * 0.23, FLOOR + 0.02, z + sz * 0.23), 0.022, "bar_iron", seg=7, r=0.0)
    p.turned([(0.15, 0.0), (0.15, 0.24), (0.18, 0.27), (0.24, 0.27), (0.36, 0.305), (0.52, 0.315), (0.66, 0.285), (0.74, 0.235), (0.80, 0.235), (0.83, 0.265), (0.86, 0.265), (0.88, 0.22), (0.91, 0.10), (0.91, 0.0)], "bar_iron", (x, FLOOR, z), "y", 24)
    p.cyl((x, FLOOR + 0.94, z), 0.020, 0.06, "bar_brass", "y", seg=8, r=0.0)
    p.cyl((x + 0.05, (FLOOR + 0.88 + CEIL) / 2, z), 0.075, CEIL - FLOOR - 0.88, "bar_iron", "y", seg=14, r=0.0)
    for yy in (1.35, 2.30, CEIL - 0.03):
        p.cyl((x + 0.05, yy, z), 0.088 if yy < 3 else 0.13, 0.045, "bar_iron", "y", seg=14, r=0.006)
    with p.on("-x", (x - 0.29, FLOOR + 0.47, z)) as q:                         # Ofentür mit Glut
        q.box((0, 0, 0.0), (0.34, 0.30, 0.08), "bar_iron", 0.030, seg=2)
        for k in range(4):
            q.box((-0.102 + k * 0.068, 0.0, 0.040), (0.038, 0.19, 0.010), "bar_ember", 0.0)
        q.cyl((0.150, -0.02, 0.060), 0.016, 0.05, "bar_brass", "z", seg=8, r=0.0)
    # Korb
    bx, bz = x - 0.02, z + 0.82
    p.turned([(0.0, 0.0), (0.0, 0.20), (0.30, 0.25), (0.31, 0.255), (0.31, 0.225), (0.04, 0.18), (0.04, 0.0)], "bar_card", (bx, FLOOR, bz), "y", 16)
    for k in range(6):
        a = k * 1.05
        p.cyl((bx + 0.09 * math.cos(a), FLOOR + 0.30, bz + 0.09 * math.sin(a)), 0.050, 0.44, "bar_log", "y", seg=7, r=0.0, rot=(0.14 * math.sin(a), 0, -0.14 * math.cos(a)))
        p.cyl((bx + 0.12 * math.cos(a), FLOOR + 0.522, bz + 0.12 * math.sin(a)), 0.042, 0.008, "bar_oak_c", "y", seg=7, r=0.0, rot=(0.14 * math.sin(a), 0, -0.14 * math.cos(a)))
    p.box((bx - 0.10, FLOOR + 0.42, bz - 0.13), (0.22, 0.26, 0.012), "pcb", 0.0, rot=(0.2, 0.5, 0.35))


def armchair(p):
    """Durchgesessener Ledersessel am Ofen: der alte Chefsessel, noch mit Rissen."""
    with p.placed(spin_y((CHAIR[0], FLOOR, CHAIR[1]), math.pi / 2 - 0.35)) as q:
        q.box((0, 0.24, 0.0), (0.86, 0.22, 0.80), "bar_leather", 0.06, seg=2)
        q.box((0, 0.42, -0.05), (0.58, 0.16, 0.68), "bar_leather", 0.07, rot=(0.04, 0, 0), seg=3)
        q.box((0, 0.74, 0.33), (0.80, 0.78, 0.22), "bar_leather", 0.10, rot=(0.14, 0, 0), seg=3)
        for s in (-1, 1):
            q.box((s * 0.38, 0.46, -0.02), (0.19, 0.38, 0.78), "bar_leather", 0.085, seg=3)
            for zz in (-0.31, 0.31):
                q.cyl((s * 0.33, 0.065, zz), 0.024, 0.13, "bar_walnut", "y", r2=0.036, seg=8, r=0.0)
        q.box((0.05, 0.66, 0.16), (0.40, 0.38, 0.12), "bar_yellow", 0.055, rot=(0.24, 0, 0.18), seg=3)       # Kissen
        q.box((-0.12, 0.506, -0.22), (0.16, 0.004, 0.05), "bar_steel", 0.0, rot=(0.04, 0.4, 0))              # Klebeband
    p.turned([(0.0, 0.0), (0.0, 0.16), (0.02, 0.16), (0.035, 0.03), (0.46, 0.025), (0.47, 0.22), (0.50, 0.22), (0.50, 0.0)], "bar_walnut", (CHAIR[0] + 0.62, FLOOR, CHAIR[1] + 0.42), "y", 18)
    glass_of(p, (CHAIR[0] + 0.66, FLOOR + 0.50, CHAIR[1] + 0.36), 0.0)


def tables(p):
    x, z = TABLE
    barrel(p, (x, FLOOR, z), 0.34, 0.96, "bar_oak_b")
    p.turned([(0.0, 0.0), (0.0, 0.45), (0.035, 0.46), (0.05, 0.45), (0.05, 0.0)], "bar_walnut", (x, FLOOR + 0.94, z), "y", 24)
    top = FLOOR + 0.99
    glass_of(p, (x - 0.20, top, z + 0.10), 0.85)
    glass_of(p, (x + 0.10, top, z - 0.22), 0.2)
    lantern(p, (x + 0.12, top, z + 0.14))
    with p.placed(spin_y((x - 0.12, top + 0.004, z - 0.12), 0.7)) as q:        # Businessplan auf der Serviette
        q.box((0, 0, 0), (0.19, 0.006, 0.19), "casino_paper", 0.0)
        with q.on("+y", (0, 0.0034, 0)) as t:
            t.quads([(-0.065, 0, 0.005, 0.12), (0, -0.06, 0.13, 0.005)], "ink", 0.0004)
            t.ink([(-0.06, -0.05), (-0.055, -0.056), (0.055, 0.045), (0.05, 0.052)], "bar_red", 1)
    for a in (0.7, 3.4):
        low_stool(p, (x + 0.74 * math.cos(a), FLOOR, z + 0.74 * math.sin(a)), a)
    # Wandbord: leere Gläser, Hocker davor
    glass_of(p, (-IN_X + 0.20, FLOOR + 1.086, 5.62), 0.0)
    glass_of(p, (-IN_X + 0.15, FLOOR + 1.086, 5.76), 0.0)
    glass_of(p, (-IN_X + 0.20, FLOOR + 1.086, 6.18), 0.6)
    # Kissen auf der Fensterbank
    for k, mat in enumerate(("bar_red", "bar_green", "bar_yellow")):
        p.box((4.62 + k * 0.78, FLOOR + 0.50, 0.52), (0.56, 0.09, 0.44), mat, 0.04, seg=2)


RIBBONS = ("bar_red", "casino_blue", "bar_yellow", "casino_green", "bar_neon_flat", "ink")


def badges(p):
    """Wand der Umgezogenen: Hausausweise am Band, jeder an seinem Nagel."""
    cx, w = 0.70, 0.98
    with p.on("+z", (cx, 0, IN_Z0)) as q:
        q.box((0, 2.36, 0.020), (w, 0.17, 0.040), "bar_walnut", 0.010, seg=1)
        for i in range(13):
            row, col = divmod(i, 5)
            x = -0.40 + col * 0.20 + (0.10 if row % 2 else 0.0)
            if x > 0.46:
                continue
            y = 2.22 - row * 0.40
            long = 0.20 + 0.05 * math.sin(i * 2.1)
            mat = RIBBONS[(i * 5 + row) % 6]
            sway = 0.05 * math.sin(i * 1.3)
            for s in (-1, 1):
                q.tube([(x, y, 0.022), (x + s * 0.028 + sway * 0.5, y - long * 0.55, 0.014), (x + sway, y - long, 0.012)], 0.0055, mat, seg=4, flat=0.5)
            q.cyl((x, y, 0.016), 0.008, 0.032, "bar_iron", "z", seg=6, r=0.0)
            with q.placed(Matrix.Translation((x + sway, y - long - 0.055, 0.010)) @ Matrix.Rotation(sway * 1.6, 4, "Z")) as c:
                c.box((0, 0, 0), (0.078, 0.108, 0.006), "casino_paper", 0.0)
                c.box((0, 0.040, 0.0035), (0.078, 0.024, 0.002), mat, 0.0)
                c.cyl((0, 0.004, 0.0036), 0.018, 0.002, ("bar_faded", "bar_oak_c", "bar_glaze")[i % 3], "z", seg=10, r=0.0)
                c.box((0, -0.030, 0.0036), (0.050, 0.006, 0.002), "ink", 0.0)
                c.box((0, -0.041, 0.0036), (0.034, 0.005, 0.002), "ink", 0.0)
    note("Inside", "pivots", (cx, 2.36, IN_Z0 + 0.0415), (0, 1), w - 0.12, 0.10)


def signs(p):
    # Leuchtschrift über dem Sessel: Die Halter bleiben, die Schrift ist ein Label
    with p.on("-x", (IN_X, 2.80, 5.45)) as q:
        q.box((0, 0, 0.012), (2.10, 0.46, 0.024), "ink", 0.012, seg=1)
        h.frame(q, -0.98, 0.98, -0.17, 0.17, [(0.0, 0.030), (0.012, 0.042), (0.024, 0.030)], "bar_neon")
    note("Inside", "neon_sit", (IN_X - 0.034, 2.80, 5.45), (-1, 0), 1.76, 0.25)
    with p.on("-z", (-4.20, 2.42, IN_Z1)) as q:
        q.box((0, 0, 0.012), (2.90, 0.50, 0.024), "ink", 0.012, seg=1)
    note("Inside", "neon_pool", (-4.20, 2.42, IN_Z1 - 0.034), (0, -1), 2.66, 0.30)
    with p.on("-z", (-0.6, 1.55, IN_Z1 - 0.040)) as q:                         # Schild an der Hintertür
        q.box((0, 0, 0.0), (0.56, 0.24, 0.018), "bar_brass", 0.008, seg=1)
        q.box((0.32, -0.52, 0.030), (0.030, 0.16, 0.040), "bar_brass", 0.010, seg=1)
    note("Inside", "restroom", (-0.6, 1.55, IN_Z1 - 0.0505), (0, -1), 0.50, 0.17)
    # Mitarbeiter des Monats, zwölfmal derselbe Blob
    with p.on("+z", (-2.86, 1.80, IN_Z0)) as q:
        q.box((0, 0.56, 0.012), (0.62, 0.17, 0.024), "bar_walnut", 0.008, seg=1)
        for i in range(6):
            x, y = -0.145 + 0.29 * (i % 2), 0.28 - 0.33 * (i // 2)
            with q.placed(Matrix.Translation((x, y, 0)) @ Matrix.Rotation(0.04 * math.sin(i * 2.7), 4, "Z")) as f:
                f.box((0, 0, 0.010), (0.25, 0.29, 0.020), "bar_brass" if i % 2 else "bar_walnut", 0.006, seg=1)
                f.box((0, 0, 0.014), (0.20, 0.24, 0.018), ("bar_glaze", "casino_paper", "bar_yellow")[i % 3], 0.0)
                f.plate([(0.062 * math.cos(math.tau * k / 14), -0.024 + 0.076 * math.sin(math.tau * k / 14)) for k in range(14)], "bar_keeper", 0.020, 0.0245)
                for s in (-1, 1):
                    f.cyl((s * 0.022, 0.004, 0.025), 0.011, 0.003, "casino_paper", "z", seg=8, r=0.0)
                    f.cyl((s * 0.022, 0.004, 0.0265), 0.0055, 0.003, "ink", "z", seg=6, r=0.0)
                f.box((0, 0.056, 0.026), (0.080, 0.020, 0.004), "bar_red", 0.0, rot=(0, 0, 0.12 * (i % 3 - 1)))
    note("Inside", "employee", (-2.86, 2.36, IN_Z0 + 0.0255), (0, 1), 0.56, 0.13)


def clutter(p):
    """Was sich über die Jahre ansammelt."""
    keg(p, (0.02, FLOOR, 10.52), False, 0.5)
    keg(p, (-1.32, FLOOR, 10.52), False, 1.5)
    crate(p, (-1.32, FLOOR + 0.40, 10.52), 0.2, "bar_red")
    # Schirmständer an der Tür: ein halbes Kabelrohr mit zwei Schirmen
    x, z = 3.72, 0.46
    p.turned([(0.0, 0.0), (0.0, 0.13), (0.46, 0.13), (0.46, 0.112), (0.02, 0.112), (0.02, 0.0)], "bar_rust", (x, FLOOR, z), "y", 14)
    for a, mat in ((0.5, "bar_green"), (3.1, "bar_red")):
        dx, dz = 0.05 * math.cos(a), 0.05 * math.sin(a)
        p.rod((x + dx * 0.3, FLOOR + 0.04, z + dz * 0.3), (x + dx * 1.4, FLOOR + 0.62, z + dz * 1.4), 0.030, mat, seg=8, r=0.0)
        p.tube([(x + dx * 1.4, FLOOR + 0.62, z + dz * 1.4), (x + dx * 1.7, FLOOR + 0.80, z + dz * 1.7), (x + dx * 2.1, FLOOR + 0.86, z + dz * 2.1), (x + dx * 2.6, FLOOR + 0.81, z + dz * 2.6)], 0.011, "bar_walnut", seg=6)
    # Wimpel der Hausliga am Unterzug
    for k in range(9):
        z = 1.05 + k * 0.42
        y = CEIL - 0.31 - 0.05 * math.sin(math.pi * k / 8)
        for side in (-1, 1):
            with p.on("+x" if side > 0 else "-x", (SPLIT, y, z)) as q:
                q.plate([(-0.075, 0.0), (0.0, -0.20), (0.075, 0.0)], RIBBONS[k % 5], 0.125, 0.131)


# --- Leuchten -------------------------------------------------------------------------------------

def shade(p, x, y, z, r, mat):
    """Emailleschirm, innen hell."""
    p.rod((x, CEIL, z), (x, y + r * 0.8, z), 0.007, "ink", seg=5, r=0.0)
    p.turned([(0.0, r), (0.012, r), (r * 0.42, r * 0.52), (r * 0.62, r * 0.18), (r * 0.82, r * 0.16), (r * 0.82, 0.0)], mat, (x, y, z), "y", 20)
    p.turned([(0.002, r * 0.985), (r * 0.40, r * 0.50), (r * 0.44, 0.0)], "casino_paper", (x, y, z), "y", 20)
    globe(p, (x, y + r * 0.22, z), r * 0.24)


def lamps():
    p = Model("Lamps")
    for x, z in LAMPS:
        shade(p, x, 2.34, z, 0.22, "bar_copper")
    for (x, z), mat in zip(SHADES, ("bar_green", "bar_red", "bar_green")):
        shade(p, x, 2.46, z, 0.30, mat)
    x, _y, z = DART
    with p.placed(Matrix.Translation((x + 0.66, 2.70, z)) @ Matrix.Rotation(-0.50, 4, "Z")) as q:          # Spot auf die Scheibe
        q.turned([(0.0, 0.0), (0.0, 0.045), (-0.03, 0.055), (-0.15, 0.085), (-0.15, 0.076), (-0.10, 0.0)], "ink", (0, 0, 0), "y", 14)
        q.cyl((0, -0.128, 0), 0.066, 0.012, "casino_glow", "y", seg=14, r=0.0)
    p.build()


# --- Barkeeper ------------------------------------------------------------------------------------

def apron():
    """Lederschürze vorn am Bauch (Körperraum des Blobs, Vorderseite −Z)."""
    p = Model("Apron")
    bm = bmesh.new()
    n, m = 10, 6
    rows = []
    for j in range(m + 1):
        y = 0.12 + 0.44 * j / m
        r = 0.43 * (1.0 - abs((y - 0.6) / 0.624) ** 2.25) ** (1.0 / 2.25) + 0.034         # wie body_r() und belly() in build_blob.py
        half = math.radians(62 - 14 * j / m)
        rows.append([bm.verts.new((r * math.sin(-half + 2 * half * k / n), y, -r * math.cos(-half + 2 * half * k / n))) for k in range(n + 1)])
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    bm.normal_update()
    if sum(f.normal.z for f in bm.faces) > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm, "bar_leather")
    p.box((0.0, 0.33, -0.446), (0.22, 0.12, 0.016), "bar_red_dark", 0.02, rot=(0.12, 0, 0), seg=1)
    p.build(60)


def cap():
    """Schiebermütze."""
    p = Model("Cap")
    y = 1.055
    p.turned([(0.0, 0.0), (0.0, 0.318), (0.030, 0.352), (0.085, 0.352), (0.145, 0.285), (0.180, 0.14), (0.186, 0.0)], "bar_green", (0, y, 0.0), "y", 24)
    p.cyl((0, y + 0.190, 0.0), 0.026, 0.020, "bar_red", "y", seg=10, r=0.004)
    poly = [(0.26 * math.sin(a), -0.275 - 0.150 * math.cos(a)) for a in (math.radians(-90 + 180 * k / 10) for k in range(11))]
    poly = poly + [(0.20, -0.20), (-0.20, -0.20)]
    if lib.area(poly) < 0:
        poly.reverse()
    brim = slab(poly, "bar_green", X, Z, Y, y - 0.004, y + 0.022)
    soften(brim, 0.006, 1)
    p.skin([brim])
    p.build(50)
