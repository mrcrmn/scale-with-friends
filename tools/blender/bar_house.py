"""Gebäude der Bar „The Stand-up“ (build_bar.py): eine alte Werkstatt aus grün gestrichenen Brettern,
daneben der Anbau aus Blech und Restholz, den man für den Billardtisch gebraucht hat.

Ursprung am Boden in der Mitte der Vorderkante, Straße bei -Z. Wer hereinkommt, hat links +X.
Modelle: Shell (Holz, Putz, Ziegel: behalten im Spiel ihre Struktur), Outside (alles Kleine draußen,
wird zusammengefasst), Glass, Glow (leuchtende Öffnungen für die Ferne), Bulbs (Lichterkette).

Shell, Outside und Inside tragen im Extra „texts“ die Plätze der Schriften: id -> x, y, z, Drehung um Y,
Neigung, Breite, Höhe. Die Texte selbst stehen in world/bar.gd.
"""

import math

import bmesh
from mathutils import Matrix, Vector

import swf_house as h
import swf_lib as lib
import tech_parts as tech
from casino_house import TEXTS, along, ball, note, spin_y, words
from swf_lib import X, Y, Z
from tech_parts import Model, rect

HALF, DEPTH, WALL = 7.0, 11.0, 0.2                                            # außen; muss zu world/bar.gd passen
IN_X, IN_Z0, IN_Z1 = HALF - WALL, WALL, DEPTH - WALL
CEIL, FLOOR = 3.2, 0.02
SPLIT = -2.4                                                                   # rechts davon (−X) steht der Anbau
MID = (SPLIT + HALF) / 2                                                       # First des Haupthauses
DOOR = (1.3, 3.2, 2.5)                                                         # x0, x1, Höhe
WINDOWS = ((-1.9, 0.1, 1.0, 2.45), (4.4, 6.4, 1.0, 2.45))                      # Haupthaus vorn: x0, x1, y0, y1
WING_WINDOW = (-6.2, -3.3, 1.15, 2.35)
SIDE_WINDOW = (5.3, 6.5, 1.35, 2.35)                                           # Seite +X: z0, z1, y0, y1
EAVE, RIDGE = 3.55, 6.55                                                       # Wandhöhe an der Traufe, First
WING_LOW, WING_HIGH = 3.36, 4.75                                               # Pultdach des Anbaus
OVER = 0.55                                                                    # Dachüberstand vorn und hinten
DECK = 2.4                                                                     # Tiefe der Holzterrasse
PITCH = 0.2                                                                    # Breite der Bretter


def house():
    shell()
    outside()
    glass()
    bulbs()


# --- Bretterwände ---------------------------------------------------------------------------------

def boards(p, x0, x1, y0, y1, holes, mat, z=0.0, pitch=PITCH, deep=0.010, top=None):
    """Senkrechte Bretter mit Fugen als Wand nach +z, Öffnungen (x0, x1, y0, y1) ausgespart.
    top: Dachlinie als [(x, y), …], darüber wird abgeschnitten."""
    xs = sorted({x0, x1, *[min(max(v, x0), x1) for k in holes for v in k[:2]]})
    bm_all = Model("tmp")
    for a, b in zip(xs, xs[1:]):
        if b - a < 0.01:
            continue
        mid = (a + b) / 2
        gaps = sorted((k[2], k[3]) for k in holes if k[0] < mid < k[1])
        low = y0
        spans = []
        for g0, g1 in gaps:
            if g0 > low + 0.01 and low < y1:
                spans.append((low, min(g0, y1)))
            low = max(low, g1)
        if low < y1 - 0.01:
            spans.append((low, y1))
        for lo, hi in spans:
            h.sheet(bm_all, h.groove_line(a, b, pitch, z, deep, 0.010), lo, hi, mat, "y", (0, 0, 1))
    if top:
        for (xa, ya), (xb, yb) in zip(top, top[1:]):
            d = Vector((xb - xa, yb - ya, 0)).normalized()
            n = Vector((-d.y, d.x, 0))
            if n.y < 0:
                n = -n
            clip(bm_all.bm, Vector((xa, ya, 0)), n)
    return p.merge(bm_all.bm, None)


def clip(bm, at, normal):
    """Alles auf der Seite der Normalen abschneiden."""
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=normal, clear_outer=True)


GABLE = [(SPLIT, EAVE), (MID, RIDGE), (HALF, EAVE)]


def shell():
    p = Model("Shell")
    door = (DOOR[0], DOOR[1], 0.0, DOOR[2])
    # Vorderseite: x läuft in der Zeichnung nach rechts, das ist −X im Haus
    flip = lambda k: (-k[1], -k[0], k[2], k[3])
    roof_line = [(-HALF, EAVE), (-MID, RIDGE), (-SPLIT, EAVE)]
    with p.on("-z", (0, 0, 0)) as q:
        boards(q, -HALF, -SPLIT, 0.30, RIDGE, [flip(k) for k in (door, *WINDOWS)], "bar_green", top=roof_line)
        boards(q, -SPLIT, HALF, 0.30, WING_HIGH, [flip(WING_WINDOW)], "bar_plank", pitch=0.26, top=[(-SPLIT, WING_HIGH), (HALF, WING_LOW)])
        for k in (door, *WINDOWS, WING_WINDOW):                                # Laibungen
            a = flip(k)
            loop = [(a[0], a[2]), (a[0], a[3]), (a[1], a[3]), (a[1], a[2])]
            h.jamb(q, loop if k is door else loop + [loop[0]], -WALL - 0.01, 0.0, "bar_cream")
    with p.on("+z", (0, 0, DEPTH)) as q:                                       # Rückseite
        boards(q, SPLIT, HALF, 0.30, RIDGE, [], "bar_green", top=GABLE)
        boards(q, -HALF, SPLIT, 0.30, WING_HIGH, [], "bar_plank", pitch=0.26, top=[(-HALF, WING_LOW), (SPLIT, WING_HIGH)])
    with p.on("+x", (HALF, 0, 0)) as q:                                        # links: x der Zeichnung = −z
        a = SIDE_WINDOW
        k = (-a[1], -a[0], a[2], a[3])
        boards(q, -DEPTH, 0.0, 0.30, EAVE, [k], "bar_green")
        h.jamb(q, [(k[0], k[2]), (k[0], k[3]), (k[1], k[3]), (k[1], k[2]), (k[0], k[2])], -WALL - 0.01, 0.0, "bar_cream")
    with p.on("-x", (-HALF, 0, 0)) as q:                                       # Außenwand des Anbaus: Wellblech
        h.sheet(q, h.rib_line(0.0, DEPTH, 0.26, 0.030), 0.30, WING_LOW, "bar_tin", "y", (0, 0, 1))
    with p.on("-x", (SPLIT, 0, 0)) as q:                                       # Wand des Haupthauses über dem Anbau
        boards(q, 0.0, DEPTH, WING_HIGH - 0.3, EAVE + 0.02, [], "bar_green")
    plinth(p)
    roofs(p)
    chimney(p)
    deck(p)
    trims(p)
    p.build(40)


def plinth(p):
    """Bruchsteinsockel rundum; unter der Tür unterbrochen."""
    x1, z1 = HALF + 0.05, DEPTH + 0.05
    for a, b in ((-x1, DOOR[0] - 0.10), (DOOR[1] + 0.10, x1)):
        p.box(((a + b) / 2, -0.06, 0.02), (b - a, 0.80, 0.16), "bar_stone", 0.03, seg=1)
    p.box((0, -0.06, DEPTH - 0.02), (x1 * 2, 0.80, 0.16), "bar_stone", 0.03, seg=1)
    for s in (-1, 1):
        p.box((s * (HALF - 0.02), -0.06, DEPTH / 2), (0.16, 0.80, DEPTH + 0.10), "bar_stone", 0.03, seg=1)


def sag(z, amount):
    """Der First hängt in der Mitte durch."""
    t = (z - DEPTH / 2) / (DEPTH / 2 + OVER)
    return -amount * max(0.0, 1.0 - t * t)


def roofs(p):
    a, b = -OVER, DEPTH + OVER
    n = 8
    main = Model("tmp")
    rise = (RIDGE - EAVE) / (HALF - MID)
    for k in range(n):
        z0, z1 = a + (b - a) * k / n, a + (b - a) * (k + 1) / n
        for s in (-1, 1):
            eave = (MID + s * (HALF - MID + 0.42), EAVE - 0.42 * rise)
            h.tiled_slope(main, eave, (MID, RIDGE), z0, z1, 13, "bar_roof", "bar_plank", "z", 0.13, 0.040)
    for v in main.bm.verts:
        w = 1.0 - min(1.0, abs(v.co.x - MID) / (HALF - MID))
        v.co.y += sag(v.co.z, 0.17) * w
    p.merge(main.bm, None)
    ridge = [(MID, RIDGE + 0.135 + sag(z, 0.17), z) for z in (a + (b - a) * k / 12 for k in range(13))]
    p.tube(ridge, 0.095, "bar_roof", seg=10, flat=0.8)
    # Pultdach des Anbaus: Wellblech, vorn und hinten nur wenig Überstand
    line = []
    m = 26
    rib = h.rib_line(-0.30, DEPTH + 0.30, 0.24, 0.034)
    lo, hi = Vector((-HALF - 0.34, WING_LOW - 0.34 * (WING_HIGH - WING_LOW) / (SPLIT + HALF))), Vector((SPLIT, WING_HIGH))
    d = (hi - lo).normalized()
    up = Vector((-d.y, d.x))
    for side, lift, out in (("top", 0.07, 1), ("low", 0.035, -1)):
        bm = bmesh.new()
        rows = [[bm.verts.new((*(q + up * (lift + r)), z)) for z, r in rib] for q in (lo, hi)]
        faces = [bm.faces.new((rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i])) for i in range(len(rib) - 1)]
        bm.normal_update()
        if faces[0].normal.y * out < 0:
            bmesh.ops.reverse_faces(bm, faces=faces)
        p.merge(bm, "bar_tin")
    for z in (0.0, DEPTH):                                                     # Ortbretter des Anbaus
        s = -1 if z == 0.0 else 1
        c = (lo + hi) / 2 + up * 0.02
        p.box((c.x, c.y, z + s * 0.22), ((hi - lo).length, 0.16, 0.035), "bar_cream", 0.008, rot=(0, 0, math.atan2(d.y, d.x)), seg=1)
    # Windbretter am Giebel
    for z in (a, b):
        s = -1 if z < 0 else 1
        for side in (-1, 1):
            e = Vector((MID + side * (HALF - MID + 0.42), EAVE - 0.42 * rise))
            r = Vector((MID, RIDGE))
            c = (e + r) / 2 + Vector((0, 0.03))
            w = (r - e)
            p.box((c.x, c.y, z + s * 0.012), (w.length + 0.06, 0.22, 0.045), "bar_cream", 0.010, rot=(0, 0, math.atan2(w.y, w.x)), seg=1)


CHIMNEY = (6.2, 6.6)


def chimney(p):
    x, z = CHIMNEY
    p.box((x, 5.15, z), (0.62, 2.7, 0.62), "bar_brick", 0.02, seg=1)
    p.box((x, 6.42, z), (0.74, 0.14, 0.74), "bar_brick", 0.02, seg=1)
    p.box((x, 6.53, z), (0.66, 0.10, 0.66), "bar_stone", 0.02, seg=1)
    p.cyl((x, 6.70, z), 0.13, 0.30, "bar_rust", "y", seg=12, r=0.01)


def deck(p):
    """Holzterrasse vor dem Haupthaus, bündig mit dem Fußboden; davor zwei Bohlen als Kante."""
    x0, x1 = SPLIT - 0.2, HALF
    n = 17
    w = DECK / n
    mats = ("bar_plank", "bar_plank", "bar_oak_c", "bar_plank", "bar_plank_b")
    for k in range(n):
        z = -DECK + w * (k + 0.5)
        cuts = [x0, x0 + 2.2 + 1.9 * ((k * 5) % 7) / 7, x0 + 6.1 + 1.6 * ((k * 3) % 5) / 5, x1]
        for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
            p.box(((a + b) / 2, FLOOR - 0.03 - 0.003 * ((k * 7 + i * 3) % 3), z), (b - a - 0.012, 0.06, w - 0.016), mats[(k * 2 + i * 3) % 5], 0.006, seg=1)
    p.box(((x0 + x1) / 2, FLOOR - 0.17, -DECK / 2 + 0.03), (x1 - x0 - 0.06, 0.20, DECK - 0.08), "bar_stone", 0.0)
    # Schwelle: verbindet Terrasse und Dielen
    p.box(((DOOR[0] + DOOR[1]) / 2, FLOOR - 0.02, 0.09), (DOOR[1] - DOOR[0], 0.05, 0.24), "bar_oak_c", 0.008, seg=1)


def trims(p):
    """Eckbretter, Zargen und Fenster von außen."""
    for x in (SPLIT, HALF):
        p.box((x - math.copysign(0.05, x - MID), (0.3 + EAVE) / 2, 0.0), (0.16, EAVE - 0.3, 0.07), "bar_cream", 0.012, seg=1)
    p.box((HALF, (0.3 + EAVE) / 2, 0.06), (0.07, EAVE - 0.3, 0.16), "bar_cream", 0.012, seg=1)
    p.box((HALF, (0.3 + EAVE) / 2, DEPTH - 0.06), (0.07, EAVE - 0.3, 0.16), "bar_cream", 0.012, seg=1)
    p.box((HALF - 0.05, (0.3 + EAVE) / 2, DEPTH), (0.16, EAVE - 0.3, 0.07), "bar_cream", 0.012, seg=1)
    with p.on("-z", (0, 0, 0)) as q:
        for k, cols in ((WINDOWS[0], 3), (WINDOWS[1], 3), (WING_WINDOW, 4)):
            with q.placed(Matrix.Translation((-(k[0] + k[1]) / 2, k[2], 0))) as w:
                pub_window(w, k[1] - k[0], k[3] - k[2], cols)
        x = -(DOOR[0] + DOOR[1]) / 2
        w = DOOR[1] - DOOR[0]
        with q.placed(Matrix.Translation((x, 0, 0))) as d:                     # Portal
            h.frame(d, -w / 2, w / 2, 0.0, DOOR[2], h.casing(0.15, 0.07, 0.02), "bar_cream", bottom=False)
            d.box((0, DOOR[2] + 0.22, 0.05), (w + 0.42, 0.10, 0.20), "bar_cream", 0.02, seg=1)
    with p.on("+x", (HALF, 0, 0)) as q:
        a = SIDE_WINDOW
        with q.placed(Matrix.Translation((-(a[0] + a[1]) / 2, a[2], 0))) as w:
            pub_window(w, a[1] - a[0], a[3] - a[2], 2)
    with p.on("+z", (-0.6, 0, DEPTH)) as q:                                    # Hintertür
        h.frame(q, -0.5, 0.5, 0.0, 2.1, h.casing(0.10, 0.05, 0.014), "bar_cream", bottom=False)
        q.box((0, 1.05, 0.0), (1.0, 2.10, 0.06), "bar_wains", 0.01, seg=1)
        q.cyl((0.38, 1.0, 0.05), 0.03, 0.05, "bar_brass", "z", seg=10, r=0.006)


def pub_window(q, w, high, cols):
    """Sprossenfenster durch die ganze Wand, von innen und außen gleich; Mitte unten = Ursprung."""
    h.frame(q, -w / 2, w / 2, 0.0, high, h.casing(0.11, 0.055, 0.016), "bar_cream")
    q.box((0, -0.06, 0.09), (w + 0.36, 0.09, 0.24), "bar_cream", 0.02, seg=1)
    t = 0.06
    z = -0.10
    for s in (-1, 1):
        q.box((s * (w / 2 - t / 2), high / 2, z), (t, high, 0.07), "bar_cream", 0.01, seg=1)
        q.box((0, high / 2 + s * (high / 2 - t / 2), z), (w - t, t, 0.07), "bar_cream", 0.01, seg=1)
    for k in range(1, cols):
        q.box((-w / 2 + w * k / cols, high / 2, z), (0.035, high - t, 0.045), "bar_cream", 0.0)
    q.box((0, high * 0.68, z), (w - t, 0.035, 0.045), "bar_cream", 0.0)


# --- Scheiben und Fernlicht -----------------------------------------------------------------------

def openings():
    """Fenster als (Fläche, Mitte, Breite, Höhe)."""
    out = [("-z", ((k[0] + k[1]) / 2, (k[2] + k[3]) / 2, 0.10), k[1] - k[0], k[3] - k[2]) for k in (*WINDOWS, WING_WINDOW)]
    a = SIDE_WINDOW
    out.append(("+x", (HALF - 0.10, (a[2] + a[3]) / 2, (a[0] + a[1]) / 2), a[1] - a[0], a[3] - a[2]))
    return out


def glass():
    p = Model("Glass")
    for name, at, w, high in openings():
        with p.on(name, at) as q:
            q.plate(rect(0, 0, w - 0.08, high - 0.08), "casino_window", -0.004, 0.004)
    p.build()
    p = Model("Glow")
    for name, at, w, high in openings():
        inner = Vector(at) + (Vector((0, 0, 0.07)) if name == "-z" else Vector((-0.07, 0, 0)))
        with p.on(name, inner) as q:
            q.ink(rect(0, 0, w + 0.1, high + 0.1), "casino_afar")
    with p.on("-z", ((DOOR[0] + DOOR[1]) / 2, DOOR[2] / 2, 0.17)) as q:
        q.ink(rect(0, 0, DOOR[1] - DOOR[0] + 0.05, DOOR[2] + 0.05), "casino_afar")
    p.build()


# --- Draußen --------------------------------------------------------------------------------------

SIGN = (MID, 3.99)                                                             # Mitte des Schriftzugs am Giebel
POLES = ((-2.45, -2.25), (2.25 + 4.6, -2.25))                                  # Masten der Lichterkette


def outside():
    p = Model("Outside")
    door_leaves(p)
    sign(p)
    hanging_sign(p)
    lanterns(p)
    beer_garden(p)
    wing_side(p)
    parking(p)
    gutters(p)
    p.build(45)["texts"] = TEXTS.get("Outside", {})


def door_leaves(p):
    """Zwei Türflügel, nach außen aufgeklappt und eingehakt: Hier ist immer offen."""
    w = (DOOR[1] - DOOR[0]) / 2
    for s, hinge in ((-1, DOOR[0]), (1, DOOR[1])):
        xf = spin_y((hinge + s * 0.10, FLOOR, -0.10), s * 0.10)
        with p.placed(xf) as q:
            c = s * w / 2
            q.box((c, DOOR[2] / 2, 0), (w - 0.02, DOOR[2] - 0.04, 0.055), "bar_red", 0.012, seg=1)
            for z in (-1, 1):
                q.box((c, 0.62, z * 0.030), (w - 0.26, 0.76, 0.012), "bar_red_dark", 0.008, seg=1)
                q.box((c, 1.76, z * 0.030), (w - 0.26, 1.06, 0.008), "casino_amber" if z < 0 else "casino_paper", 0.004, seg=1)
                for k in range(-1, 2):                                         # Rauten in der Scheibe
                    q.box((c, 1.76 + k * 0.33, z * 0.036), (w - 0.28, 0.022, 0.010), "bar_red", 0.0)
                q.box((c, 1.76, z * 0.036), (0.022, 1.06, 0.010), "bar_red", 0.0)
                q.box((c, 0.16, z * 0.032), (w - 0.10, 0.20, 0.008), "bar_brass", 0.004, seg=1)          # Trittblech
                q.rod((c + s * (w / 2 - 0.10), 0.98, z * 0.075), (c + s * (w / 2 - 0.10), 1.30, z * 0.075), 0.014, "bar_brass", seg=8)
    m = spin_y((DOOR[1] + 0.10, FLOOR, -0.10), 0.10)
    at = m @ Vector((w / 2, 1.44, 0.040))                                       # Zettel auf der Innenseite, sie zeigt jetzt nach außen


def sign(p):
    """Schriftzug am Giebel: große, einzeln gesägte Buchstaben auf einem Brett, darunter die Unterzeile."""
    with p.on("-z", (SIGN[0], SIGN[1], -0.02)) as q:
        q.box((0, 0.02, 0.03), (5.5, 0.90, 0.07), "bar_red_dark", 0.03, seg=1)
        for s in (-1, 1):
            q.box((0, 0.02 + s * 0.42, 0.055), (5.56, 0.06, 0.07), "bar_brass", 0.012, seg=1)
            q.box((s * 2.75, 0.02, 0.055), (0.06, 0.90, 0.07), "bar_brass", 0.012, seg=1)
        with q.placed(Matrix.Translation((0, -0.195, 0.065))) as t:
            words(t, "THE STAND-UP", 0.70, 0.075, "bar_letters", "bar_brass", 0.010, spacing=1.12, melt=8.0)
        for k in range(4):                                                     # Schwanenhals-Lampen über dem Schild
            x = -1.65 + 1.10 * k
            q.tube([(x, 0.52, 0.02), (x, 0.70, 0.08), (x, 0.74, 0.26), (x, 0.63, 0.38)], 0.014, "ink", seg=6)
            h.turned(q, [(0.0, 0.02), (0.03, 0.015), (0.10, -0.06), (0.105, -0.075), (0.09, -0.07), (0.0, -0.02)], "ink", (x, 0.63, 0.38), 14)
            q.cyl((x, 0.575, 0.38), 0.045, 0.03, "light", "y", seg=8, r=0.0)
    with p.on("-z", (MID, 3.30, -0.02)) as q:
        q.box((0, 0, 0.02), (3.3, 0.30, 0.05), "bar_cream", 0.02, seg=1)
    note("Outside", "tagline", (MID, 3.30, -0.068), (0, -1), 3.1, 0.21)
    # Rundes Fenster im Giebel, dahinter eine Uhr, die immer 17 Uhr zeigt
    with p.on("-z", (MID, 5.42, -0.02)) as q:
        q.cyl((0, 0, 0.02), 0.36, 0.08, "bar_cream", "z", seg=28, r=0.015)
        q.cyl((0, 0, 0.035), 0.29, 0.08, "casino_paper", "z", seg=28, r=0.0)
        for k in range(12):
            a = math.tau * k / 12
            q.box((0.235 * math.sin(a), 0.235 * math.cos(a), 0.077), (0.018, 0.045 if k % 3 == 0 else 0.026, 0.006), "ink", 0.0, rot=(0, 0, -a))
        for a, l, w in ((0.0, 0.21, 0.018), (math.tau * 5 / 12, 0.14, 0.026)):
            q.box((l / 2 * math.sin(a), l / 2 * math.cos(a), 0.081), (w, l, 0.006), "ink", 0.0, rot=(0, 0, -a))
        q.cyl((0, 0, 0.082), 0.022, 0.012, "bar_red", "z", seg=10, r=0.0)


HANG = (-2.75, 3.20)


def hanging_sign(p):
    """Ausleger zur Straße mit Bierkrug-Schild."""
    x, y = -2.25, 3.18
    p.box((x, y, -0.03), (0.10, 0.44, 0.05), "ink", 0.01, seg=1)
    p.rod((x, y + 0.16, -0.02), (x, y + 0.16, -1.25), 0.020, "ink", seg=8)
    p.tube([(x, y - 0.16, -0.03), (x, y - 0.10, -0.40), (x, y + 0.10, -0.72), (x, y + 0.15, -0.80)], 0.013, "ink", seg=6)
    for z in (-0.52, -1.10):
        p.rod((x, y + 0.15, z), (x, y - 0.02, z), 0.007, "ink", seg=5, r=0.0)
    with p.on("-x", (x, y - 0.40, -0.81)) as q:
        for s in (-1, 1):
            with q.placed(Matrix.Rotation(0 if s > 0 else math.pi, 4, "Y")) as f:
                f.cyl((0, 0, 0.012), 0.40, 0.030, "bar_red_dark", "z", seg=28, r=0.006)
                f.turned([(0.02, 0.40), (0.036, 0.40), (0.036, 0.365), (0.02, 0.365)], "bar_brass", (0, 0, 0), "z", 28)
                mug(f, 0.030)


def mug(f, z):
    """Bierkrug mit Beinen: Er steht, wie der Name sagt."""
    f.plate(rect(-0.02, 0.02, 0.22, 0.26), "casino_amber", z, z + 0.018, r=0.03)
    f.plate([(0.09, 0.10), (0.17, 0.09), (0.18, -0.04), (0.09, -0.06), (0.09, -0.02), (0.14, -0.01), (0.135, 0.055), (0.09, 0.06)][::-1], "casino_amber", z, z + 0.014)
    for x, y, r in ((-0.10, 0.16, 0.05), (-0.02, 0.18, 0.06), (0.06, 0.16, 0.05)):
        f.cyl((x, y, z + 0.014), r, 0.020, "casino_paper", "z", seg=12, r=0.0)
    for s in (-1, 1):
        f.plate(rect(-0.02 + s * 0.055, -0.17, 0.030, 0.13), "casino_paper", z, z + 0.012)
        f.plate(rect(-0.02 + s * 0.075, -0.235, 0.075, 0.032), "casino_paper", z, z + 0.012, r=0.01)
        f.cyl((-0.02 + s * 0.045, 0.045, z + 0.02), 0.014, 0.008, "ink", "z", seg=8, r=0.0)
    f.tube([(-0.07, -0.01, z + 0.02), (-0.02, -0.04, z + 0.02), (0.03, -0.01, z + 0.02)], 0.006, "ink", seg=5)


LANTERNS = (0.86, 3.64)


def lanterns(p):
    for x in LANTERNS:
        with p.on("-z", (x, 2.86, 0.0)) as q:
            h.wall_lamp(q, "ink", "light", 1.25)
    with p.on("-z", (-4.75, 2.86, -0.03)) as q:
        h.wall_lamp(q, "ink", "light", 1.15)


def barrel(p, at, r=0.33, high=0.92, mat="bar_oak", lid=True):
    x, y, z = at
    p.turned([(0.0, 0.0), (0.0, r * 0.84), (high * 0.25, r * 0.97), (high * 0.5, r), (high * 0.75, r * 0.97), (high, r * 0.84), (high, r * 0.76), (high - 0.03, r * 0.75), (high - 0.03, 0.0)], mat, at, "y", 18)
    for k in (0.09, 0.30, 0.70, 0.91):
        rr = r * (0.86 + 0.15 * math.sin(math.pi * k)) + 0.006
        p.turned([(high * k - 0.024, rr - 0.03), (high * k - 0.022, rr), (high * k + 0.022, rr), (high * k + 0.024, rr - 0.03)], "bar_iron", at, "y", 18)


def keg(p, at, lying=False, yaw=0.0):
    """Bierfass aus Stahl."""
    m = spin_y(at, yaw) @ (Matrix.Translation((0, 0.17, 0)) @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Translation((0, -0.20, 0)) if lying else Matrix.Identity(4))
    with p.placed(m) as q:
        q.turned([(0.0, 0.0), (0.0, 0.150), (0.03, 0.165), (0.05, 0.150), (0.10, 0.168), (0.19, 0.170), (0.20, 0.176), (0.21, 0.170), (0.30, 0.168), (0.35, 0.150), (0.37, 0.165), (0.40, 0.150), (0.40, 0.135), (0.365, 0.130), (0.365, 0.0)], "bar_steel", (0, 0, 0), "y", 18)
        q.cyl((0, 0.375, 0), 0.032, 0.04, "bar_brass", "y", seg=10, r=0.004)


def crate(p, at, yaw, mat="bar_yellow", bottles=True):
    """Bierkasten mit Flaschenhälsen."""
    with p.placed(spin_y(at, yaw)) as q:
        w, d, hi = 0.40, 0.30, 0.26
        for s in (-1, 1):
            q.box((s * (w / 2 - 0.012), hi / 2, 0), (0.024, hi, d), mat, 0.006, seg=1)
            q.box((0, hi * 0.36, s * (d / 2 - 0.012)), (w, hi * 0.72, 0.024), mat, 0.006, seg=1)
            q.box((0, hi - 0.02, s * (d / 2 - 0.012)), (w, 0.04, 0.026), mat, 0.006, seg=1)
        q.box((0, 0.01, 0), (w, 0.02, d), mat, 0.0)
        if bottles:
            for i in range(4):
                for j in range(3):
                    if (i * 3 + j * 5) % 7 != 2:
                        q.turned([(0.02, 0.034), (0.16, 0.034), (0.20, 0.014), (0.275, 0.013), (0.285, 0.017), (0.285, 0.0)], "bar_bottle", (-0.142 + i * 0.095, 0, -0.092 + j * 0.092), "y", 7)


def beer_garden(p):
    """Terrasse: Fasstische mit Hockern, Bank unter dem Fenster, Klappschild, Kübel mit Kräutern."""
    for i, (x, z) in enumerate(BARRELS):
        barrel(p, (x, FLOOR, z))
        p.turned([(0.0, 0.0), (0.0, 0.43), (0.035, 0.44), (0.05, 0.43), (0.05, 0.0)], "bar_walnut", (x, FLOOR + 0.90, z), "y", 22)
        for a in ((0.4, 2.5, 4.3) if i == 0 else (1.2, 3.6)):
            low_stool(p, (x + 0.72 * math.cos(a), FLOOR, z + 0.62 * math.sin(a)), a)
    top = FLOOR + 0.95
    glass_of(p, (BARRELS[0][0] - 0.16, top, BARRELS[0][1] + 0.10), 0.55)
    glass_of(p, (BARRELS[0][0] + 0.17, top, BARRELS[0][1] - 0.12), 0.0)
    p.turned([(0.0, 0.0), (0.0, 0.060), (0.028, 0.068), (0.028, 0.056), (0.010, 0.050), (0.010, 0.0)], "bar_glaze", (BARRELS[0][0] + 0.02, top, BARRELS[0][1] - 0.02), "y", 14)
    lantern(p, (BARRELS[1][0], top, BARRELS[1][1]))
    # Klappschild
    m = spin_y((0.35, FLOOR, -1.85), -0.30)
    lean = 0.17
    with p.placed(m) as q:
        for d in (-1, 1):
            with q.placed(Matrix.Translation((0, 0.98, 0)) @ Matrix.Rotation(-d * lean, 4, "X")) as b:
                b.box((0, -0.49, 0), (0.70, 0.98, 0.035), "bar_oak", 0.012, seg=1)
                b.box((0, -0.45, d * 0.014), (0.60, 0.80, 0.014), "bar_slate", 0.006, seg=1)
    n = m @ Matrix.Translation((0, 0.98, 0)) @ Matrix.Rotation(lean, 4, "X")
    at, d = n @ Vector((0, -0.45, -0.0235)), n.to_3x3() @ Vector((0, 0, -1))
    note("Outside", "board", at, (d.x, d.z), 0.54, 0.70, -lean)
    # Kräuterkübel aus halbierten Fässern
    for x, z, k in ((SPLIT + 0.35, -0.42, 0), (6.55, -0.42, 3)):
        p.turned([(0.0, 0.0), (0.0, 0.25), (0.20, 0.30), (0.42, 0.31), (0.42, 0.27), (0.36, 0.27), (0.36, 0.0)], "bar_oak", (x, FLOOR, z), "y", 16)
        for y in (0.08, 0.34):
            rr = 0.262 + y * 0.18 - (0.0 if y < 0.2 else 0.013)
            p.turned([(y - 0.020, rr - 0.03), (y - 0.018, rr), (y + 0.018, rr), (y + 0.020, rr - 0.03)], "bar_iron", (x, FLOOR, z), "y", 16)
        for i in range(6):
            a = i * 2.4 + k
            r = 0.13 if i else 0.0
            ball(p, (x + r * math.cos(a), FLOOR + 0.52 + 0.06 * (i % 3), z + r * math.sin(a)), 0.15 + 0.02 * (i % 2), "casino_leaf", (1.0, 1.15, 1.0))
        for i in range(5):
            a = i * 1.9 + k
            ball(p, (x + 0.17 * math.cos(a), FLOOR + 0.68 + 0.03 * (i % 2), z + 0.17 * math.sin(a)), 0.035, "bar_red" if k else "bar_yellow")
    for x, z in POLES:                                                         # Masten der Lichterkette
        p.cyl((x, FLOOR + 1.50, z), 0.045, 3.0, "bar_oak", "y", seg=10, r=0.008)
        p.cyl((x, FLOOR + 3.02, z), 0.060, 0.05, "bar_brass", "y", seg=10, r=0.008)


BARRELS = ((5.35, -1.35), (-1.05, -1.35))


def low_stool(p, at, yaw):
    x, y, z = at
    p.turned([(0.44, 0.0), (0.44, 0.17), (0.455, 0.18), (0.49, 0.18), (0.50, 0.17), (0.50, 0.0)], "bar_oak", at, "y", 16)
    for k in range(3):
        a = yaw + math.tau * k / 3
        p.rod((x + 0.10 * math.cos(a), y + 0.45, z + 0.10 * math.sin(a)), (x + 0.19 * math.cos(a), y, z + 0.19 * math.sin(a)), 0.020, "bar_walnut", seg=7, r=0.0)


def glass_of(p, at, fill, mat="casino_amber"):
    """Bierglas, fill 0..1; leer bleibt ein Rest Schaum am Rand."""
    p.turned([(0.0, 0.0), (0.0, 0.034), (0.135, 0.043), (0.135, 0.039), (0.012, 0.030), (0.012, 0.0)], "casino_window", at, "y", 12)
    if fill > 0.0:
        t = 0.11 * fill
        p.cyl((at[0], at[1] + 0.013 + t / 2, at[2]), 0.031, t, mat, "y", r2=0.031 + 0.008 * fill, seg=12, r=0.0)
        p.cyl((at[0], at[1] + 0.013 + t + 0.007, at[2]), 0.031 + 0.008 * fill, 0.014, "casino_paper", "y", seg=12, r=0.0)


def lantern(p, at):
    x, y, z = at
    p.cyl((x, y + 0.012, z), 0.075, 0.024, "bar_iron", "y", seg=12, r=0.004)
    p.cyl((x, y + 0.07, z), 0.026, 0.09, "casino_glow", "y", seg=8, r=0.0)
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        p.rod((x + 0.06 * math.cos(a), y + 0.02, z + 0.06 * math.sin(a)), (x + 0.05 * math.cos(a), y + 0.17, z + 0.05 * math.sin(a)), 0.006, "bar_iron", seg=5, r=0.0)
    p.turned([(0.0, 0.08), (0.05, 0.03), (0.06, 0.0)], "bar_iron", (x, y + 0.165, z), "y", 12)
    p.torus((x, y + 0.245, z), 0.028, 0.005, "bar_iron", "z", 12, 5)


def wing_side(p):
    """Vor dem Anbau: Fässer, Kästen, ein altes Rack als Schirmständer, Brennholz an der Seite."""
    for x, z, lie, yaw in ((-6.35, -0.42, False, 0.3), (-5.95, -0.46, False, 1.2), (-6.15, -0.85, False, 2.0), (-5.35, -0.55, True, 0.25)):
        keg(p, (x, 0.0, z), lie, yaw)
    keg(p, (-6.17, 0.40, -0.50), False, 0.8)
    crate(p, (-4.55, 0.0, -0.42), 0.06, "bar_yellow")
    crate(p, (-4.53, 0.262, -0.43), -0.05, "bar_red")
    crate(p, (-4.05, 0.0, -0.45), -0.16, "bar_red", False)
    # Restetikett: das Blechschild der ersten Firma auf dem Wellblech, halb überklebt
    with p.on("-x", (-HALF - 0.02, 1.75, 2.6)) as q:
        q.box((0, 0, 0.02), (1.9, 0.86, 0.03), "bar_faded", 0.02, seg=1)
        for s in (-1, 1):
            q.box((s * 0.86, 0.36, 0.037), (0.03, 0.03, 0.012), "bar_iron", 0.0)
    note("Outside", "old_firm", (-HALF - 0.058, 1.75, 2.6), (-1, 0), 1.7, 0.62)
    for row in range(5):                                                       # Brennholz
        for i in range(9 - row % 2):
            z = 5.2 + i * 0.23 + (row % 2) * 0.115
            p.cyl((-HALF - 0.32, 0.12 + row * 0.195, z), 0.105 + 0.012 * ((i * 5 + row) % 3), 0.46, "bar_log", "x", seg=8, r=0.0)
            p.cyl((-HALF - 0.553, 0.12 + row * 0.195, z), 0.088, 0.012, "bar_oak_c", "x", seg=8, r=0.0)
    for z in (5.0, 7.25):
        p.box((-HALF - 0.32, 0.55, z), (0.40, 1.10, 0.05), "bar_plank_b", 0.01, seg=1)


def parking(p):
    """Bahnschwellen als Bordsteine vor den Stellplätzen und das Schild dazu."""
    for x in (-5.6, -2.9, 5.2):
        p.box((x, 0.08, -DECK - 1.15), (2.0, 0.17, 0.22), "bar_log", 0.03, rot=(0, 0.03 * math.sin(x * 3), 0), seg=1)
        for s in (-1, 1):
            p.box((x + s * 0.72, 0.166, -DECK - 1.15), (0.10, 0.012, 0.12), "bar_rust", 0.0)
    x, z = 6.95, -DECK - 1.15
    p.cyl((x, 0.95, z), 0.032, 1.9, "bar_iron", "y", seg=8, r=0.0)
    p.box((x, 1.72, z - 0.045), (0.78, 0.56, 0.03), "bar_faded", 0.02, seg=1)
    note("Outside", "parking", (x, 1.72, z - 0.064), (0, -1), 0.68, 0.46)


def gutters(p):
    rise = (RIDGE - EAVE) / (HALF - MID)
    u, y = HALF + 0.42, EAVE - 0.42 * rise + 0.06
    h.gutter(p, -OVER, DEPTH + OVER, u - 0.02, y, "bar_iron", "z", 1.0, 0.075)
    h.downpipe(p, (u + 0.055, y - 0.06, 0.16), (HALF + 0.09, y - 0.62, 0.16), 0.0, "bar_iron", 0.04)


def bulbs():
    """Lichterkette zwischen Dachkante und Masten; leuchtet nur nachts (Material „light“)."""
    p = Model("Bulbs")
    a, b = POLES
    left, right = (SPLIT + 0.1, 3.05, -0.06), (HALF - 0.1, 3.05, -0.06)        # Haken an der Wand
    a, b, mid = (a[0], 3.0, a[1]), (b[0], 3.0, b[1]), (MID, 3.02, -0.10)
    runs = [(left, a, 0.12), (a, b, 0.42), (b, right, 0.12), (a, mid, 0.26), (mid, b, 0.26)]
    for p0, p1, dip in runs:
        p0, p1 = Vector(p0), Vector(p1)
        n = max(5, round((p1 - p0).length / 0.42))
        line = [p0.lerp(p1, k / n) - Vector((0, dip * 4 * (k / n) * (1 - k / n), 0)) for k in range(n + 1)]
        p.tube(line, 0.008, "ink", seg=4)
        for at in line[1:-1]:
            p.cyl(at - Vector((0, 0.028, 0)), 0.016, 0.040, "ink", "y", seg=6, r=0.0)
            p.turned([(-0.052, 0.0), (-0.040, 0.026), (-0.012, 0.032), (0.010, 0.016), (0.018, 0.0)], "light", at - Vector((0, 0.056, 0)), "y", 7)
    p.build(60)
