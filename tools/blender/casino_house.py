"""Gebäude des Casinos „The Lucky Token“ (build_casino.py): Hülle mit Fassade, Vordach und Dachmünze,
dazu die ganze Einrichtung außer den Automaten.

Ursprung am Boden in der Mitte der Vorderkante, Straße bei -Z. Wer hereinkommt, hat links +X.
Belegt x ±5.9 und z -1.5 (Kante Vorplatz) bis 8.5. Modelle:

- Shell      Mauern, Fassade, Vordach, Vorplatz (immer sichtbar)
- Glass      Scheiben, Glow  leuchtende Öffnungen für die Ferne, BulbsOut  Lampenketten außen, Coin  Münze auf dem Dach (dreht um Y)
- Inside     Einrichtung (nur aus der Nähe sichtbar), Lamps  Leuchter, BulbsIn  Lampenketten innen
- Visor, BowTie  Schirm und Fliege des Barkeepers (Körperraum des Blobs)

Shell und Inside tragen im Extra „texts“ die Plätze der Schriften: id -> x, y, z, Drehung um Y,
Neigung, Breite, Höhe. Die Texte selbst stehen in world/casino.gd.
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from casino_slot import clover, frame, number, token
from swf_lib import X, Y, Z, cut
from tech_parts import Model, block, circle, rect, slab, soften

HALF, DEPTH = 5.8, 8.4        # halbe Breite und Tiefe außen
WALL = 0.2
IN_X, IN_Z0, IN_Z1 = HALF - WALL, WALL, DEPTH - WALL
CEIL = 3.5
FLOOR = 0.02
DOOR_W, DOOR_H = 2.4, 2.62
WIN = (1.95, 5.05, 1.12, 2.78)                                                # Fenster: x innen, x außen, unten, oben
LOT = -1.5                                                                     # Vorderkante des Vorplatzes
MACHINE_X, MACHINE_Z = (1.9, 0.0, -1.9), 7.76
FONT = os.path.join(lib.ROOT, "assets", "fonts", "Fredoka.ttf")

TEXTS = {}                    # Modell -> {id: [x, y, z, Drehung, Neigung, Breite, Höhe]}


def house():
    shell()
    glass()
    outer_bulbs()
    coin()
    inside()
    lamps()
    inner_bulbs()
    visor()
    bow_tie()


def note(model, key, at, normal, w, h, pitch=0.0):
    """Platz für einen Text: Mitte, Blickrichtung der Fläche (x, z), Breite und Höhe."""
    TEXTS.setdefault(model, {})[key] = [*at, math.atan2(normal[0], normal[1]), pitch, w, h]


def spin_y(at, yaw):
    return Matrix.Translation(Vector(at)) @ Matrix.Rotation(yaw, 4, "Y")


def words(q, body, size, depth, mat, side, bold=0.0, res=2, spacing=1.0, melt=6.0):
    """Schriftzug als Körper in der x-y-Ebene, mittig auf der Grundlinie; Vorderseite mat, Flanken side."""
    cu = bpy.data.curves.new("Schrift", "FONT")
    cu.body, cu.size, cu.extrude, cu.offset = body, size, depth / 2, bold
    cu.font = bpy.data.fonts.load(FONT, check_existing=True)
    cu.resolution_u, cu.align_x, cu.space_character = res, "CENTER", spacing
    ob = bpy.data.objects.new("Schrift", cu)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob, do_unlink=True)
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(melt), verts=bm.verts, edges=bm.edges)
    bm.normal_update()
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.z < -0.9], context="FACES")
    for f in bm.faces:
        f.material_index = lib.MATS.index(mat if f.normal.z > 0.9 else side)
    xs = [v.co.x for v in bm.verts]
    q.merge(bm, None, Matrix.Translation((0, 0, depth / 2)))
    return max(xs) - min(xs)


def bulb(q, x, y, r=0.034):
    q.turned([(0.0, r), (r * 0.55, r * 0.84), (r, 0.0)], "casino_bulb", (x, y, 0), "z", 6)


def along(pts, step, closed=False):
    """Punkte im gleichen Abstand entlang eines Linienzugs."""
    pts = [Vector(p) for p in pts]
    if closed:
        pts.append(pts[0])
    total = sum((b - a).length for a, b in zip(pts, pts[1:]))
    n = max(1, round(total / step))
    out = []
    for i in range(n if closed else n + 1):
        left = min(total * i / n, total - 1e-6)
        for a, b in zip(pts, pts[1:]):
            d = (b - a).length
            if left <= d:
                out.append(a + (b - a) * (left / d))
                break
            left -= d
    return out


# --- Hülle und Fassade ----------------------------------------------------------------------------

STEPS = [(5.8, 4.25), (4.35, 4.25), (4.35, 4.78), (3.0, 4.78), (3.0, 5.62)]    # Treppengiebel, rechte Hälfte


def gable(t=0.0, r=0.14):
    """Umriss des Giebels ab y = 3 (x, y), um t nach innen versetzt."""
    half = [(5.8, 3.0)] + STEPS
    poly = half + [(-x, y) for x, y in reversed(half)]
    return tech.rounded(lib.inset(poly, t), [0.0] + [r] * 10 + [0.0], 4)


def shell():
    p = Model("Shell")
    body = block((HALF * 2, 4.6, DEPTH), "casino_wine", (0, 1.8, DEPTH / 2), 0.0)                 # Fundament reicht 0,5 m tief
    cut(body, to_front(gable(), "casino_wine", 0.0, 0.42), "UNION")
    cut(body, block((HALF * 2 - 0.5, 1.4, DEPTH - 0.42 - 0.25), "concrete", (0, 3.82 + 0.7, 0.42 + (DEPTH - 0.67) / 2), 0.0), "DIFFERENCE")
    tidy(body)
    soften(body, 0.035, 2)
    cut(body, block((IN_X * 2, CEIL, IN_Z1 - IN_Z0), "casino_wall", (0, CEIL / 2, (IN_Z0 + IN_Z1) / 2), 0.0), "DIFFERENCE")
    cut(body, block((DOOR_W, DOOR_H, 1.0), "casino_panel", (0, DOOR_H / 2, 0), 0.0), "DIFFERENCE")
    for s in (-1, 1):
        x0, x1, y0, y1 = WIN
        cut(body, to_front(tech.rounded(rect(s * (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0), 0.16, 4), "cream", -0.3, 0.5), "DIFFERENCE")
    for f in body.data.polygons:                                               # Decke in eigener Farbe
        if f.normal.y < -0.9 and abs(f.center.y - CEIL) < 0.01:
            f.material_index = lib.MATS.index("casino_ceiling")
    p.skin([body])
    facade(p)
    canopy(p)
    sign(p)
    forecourt(p)
    outer_walls(p)
    p.build()["texts"] = TEXTS["Shell"]


def to_front(poly, mat, z0, z1):
    """Umriss der Vorderansicht (x, y) als Objekt."""
    return slab(poly, mat, X, Y, Z, z0, z1)


def tidy(ob):
    """Koplanare Schnittkanten auflösen: eine Wand bleibt eine Fläche."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.5), verts=bm.verts, edges=bm.edges, delimit={"MATERIAL"})
    bm.to_mesh(ob.data)
    bm.free()


def facade(p):
    with p.on("-z", (0, 0, 0)) as q:                                           # x zeigt jetzt nach rechts (Godot -X)
        edge = gable(0.0)
        q.tube([(x, y, 0.0) for x, y in edge if y > 4.0], 0.062, "casino_gold", seg=6)            # Goldkante auf dem Giebel
        q.tube([(x, y, 0.045) for x, y in gable(0.24, 0.10) if y > 3.5], 0.024, "casino_neon", seg=6)
        for s in (-1, 1):
            for k in range(3):                                                 # Rippen links und rechts vom Schriftzug
                h = 1.72 - k * 0.26
                q.box((s * (2.62 - k * 0.15), 3.46 + h / 2, 0.02), (0.085, h, 0.09), "cream", 0.03, seg=1)
            x0, x1, y0, y1 = WIN
            cx, w, h = s * (x0 + x1) / 2, x1 - x0, y1 - y0
            with q.placed(Matrix.Translation((cx, (y0 + y1) / 2, 0))) as f:
                frame(f, w + 0.02, h + 0.02, 0.17, 0.050, "casino_gold", 6, 0.0, 4)
                f.box((0, 0, -0.10), (0.055, h, 0.055), "casino_gold", 0.012, seg=1)
                f.box((0, -h / 2 - 0.075, 0.08), (w + 0.26, 0.09, 0.22), "cream", 0.03, seg=1)    # Sims
            q.box((s * 4.22, 3.42, 0.025), (2.76, 0.36, 0.05), "casino_paper", 0.02, seg=1)       # Schriftband
        # Portal
        h = DOOR_H + 0.09
        for s in (-1, 1):
            q.box((s * (DOOR_W / 2 + 0.071), h / 2, 0.0), (0.158, h, 0.14), "casino_gold", 0.035, seg=2)   # steht vor der Laibung, sonst flimmert sie
            q.box((s * (DOOR_W / 2 - 0.016), DOOR_H / 2, -0.10), (0.032, DOOR_H, 0.045), "casino_chrome", 0.008, seg=1)   # Kante der eingeschobenen Glastür
            q.box((s * (DOOR_W / 2 - 0.036), 1.15, -0.10), (0.022, 0.46, 0.030), "casino_gold", 0.008, seg=1)
        q.box((0, DOOR_H + 0.071, 0.0), (DOOR_W + 0.30, 0.158, 0.14), "casino_gold", 0.035, seg=2)
        for s in (-1, 1):                                                      # Eckpfeiler
            q.box((s * 5.62, 2.0, 0.020), (0.26, 4.0, 0.08), "cream", 0.03, seg=1)
    for s, key in ((1, "mural_left"), (-1, "mural_right")):                    # gemalte Werbung auf den Seitenwänden
        note("Shell", key, (s * (HALF + 0.004), 2.25, 4.2), (s, 0), 2.35, 1.7)
    note("Shell", "band_left", (4.22, 3.42, -0.056), (0, -1), 2.5, 0.24)
    note("Shell", "band_right", (-4.22, 3.42, -0.056), (0, -1), 2.5, 0.24)


CANOPY = [(-2.45, 0.03), (2.45, 0.03), (2.05, -1.42), (-2.05, -1.42)]          # Draufsicht (x, z)
CANOPY_Y = (2.86, 3.30)


def canopy(p):
    y0, y1 = CANOPY_Y
    core = tech.rounded(CANOPY, [0, 0, 0.22, 0.22], 4)
    p.merge(lib.prism(lib.inset(core, 0.045), X, Z, Y, y0 + 0.05, y1 - 0.05), "casino_marquee")    # Leuchtkasten
    for a, b in ((y0, y0 + 0.085), (y1 - 0.085, y1)):
        rim = slab(core, "casino_gold", X, Z, Y, a, b)
        soften(rim, 0.018, 1)
        p.skin([rim])
    p.merge(lib.prism(lib.inset(core, 0.10), X, Z, Y, y0 - 0.006, y0 + 0.02), "casino_velvet")     # Untersicht
    note("Shell", "canopy", (0, (y0 + y1) / 2, -1.42 + 0.045 - 0.008), (0, -1), 3.5, 0.21)
    for s in (-1, 1):                                                          # Zugstangen zur Fassade
        p.rod((s * 1.75, y1 - 0.02, -1.15), (s * 2.05, y1 + 0.80, 0.02), 0.020, "casino_gold", seg=8, r=0.0)
        p.cyl((s * 2.05, y1 + 0.80, 0.0), 0.06, 0.05, "casino_gold", "z", seg=12, r=0.01)


SIGN = (0.0, 4.475)
SIGN_SIZE = (4.05, 1.78)


def sign(p):
    """Leuchtschrift auf dunkler Tafel über dem Vordach."""
    w, h = SIGN_SIZE
    with p.on("-z", (SIGN[0], SIGN[1], 0.0)) as q:
        q.plate(rect(0, 0, w, h), "ink", -0.02, 0.05, r=0.22, seg=5)
        frame(q, w - 0.01, h - 0.01, 0.215, 0.040, "casino_gold", 6, 0.05, 5)
        with q.placed(Matrix.Translation((0, 0.33, 0.05))) as t:
            words(t, "THE LUCKY", 0.50, 0.07, "casino_letters", "casino_red", 0.010, spacing=1.12)
        with q.placed(Matrix.Translation((0, -0.62, 0.05))) as t:
            words(t, "TOKEN", 1.12, 0.10, "casino_letters", "casino_red", 0.022, spacing=1.06)
        for s in (-1, 1):                                                      # Sterne neben „THE LUCKY“
            star = [((0.13 if k % 2 == 0 else 0.055) * math.sin(math.pi * k / 5), (0.13 if k % 2 == 0 else 0.055) * math.cos(math.pi * k / 5)) for k in range(10)]
            q.plate([(s * 1.58 + x, 0.49 + y) for x, y in star][::-1], "casino_neon", 0.04, 0.09)
    # Sockel der Münze auf dem Giebel
    p.box((0, 5.66, 0.21), (1.30, 0.14, 0.40), "casino_gold", 0.04)
    p.cyl((0, 5.80, 0.21), 0.10, 0.26, "casino_chrome", "y", seg=16, r=0.0)
    p.cyl((0, 5.76, 0.21), 0.20, 0.08, "casino_gold", "y", seg=20, r=0.02)


COIN_AT, COIN_R = (0, 6.80, 0.21), 0.92


def coin():
    p = Model("Coin", origin=COIN_AT)
    for yaw in (0, math.pi):
        with p.placed(spin_y(COIN_AT, yaw)) as q:
            r, h = COIN_R, 0.115
            q.turned([(0.0, r), (h * 0.7, r), (h, r * 0.965), (h, r * 0.80), (h * 0.62, r * 0.775), (h * 0.62, 0.0)], "casino_token", (0, 0, 0), "z", 36)
            clover(q, r * 0.66, h * 0.62, "casino_green")
            for k in range(8):                                                 # helle Kerben im Rand wie bei einem Jeton
                a0, a1 = (math.tau * (k + d) / 8 for d in (-0.16, 0.16))
                arc = [(r * f * math.cos(a), r * f * math.sin(a)) for f, seq in ((0.985, (a0, (a0 + a1) / 2, a1)), (0.815, (a1, (a0 + a1) / 2, a0))) for a in seq]
                q.plate(arc, "casino_paper", h - 0.004, h + 0.012)
    p.build()


def forecourt(p):
    """Vorplatz mit rotem Teppich, Absperrung, Pflanzkästen und Klappschild."""
    p.box((0, FLOOR - 0.25, LOT / 2 + 0.01), (11.8, 0.5, -LOT + 0.02), "concrete", 0.012, seg=1)
    p.box((0, FLOOR + 0.004, LOT / 2 + 0.02), (2.06, 0.016, -LOT - 0.04), "casino_velvet", 0.004, seg=1)
    for s in (-1, 1):
        p.box((s * 0.955, FLOOR + 0.0125, LOT / 2 + 0.02), (0.045, 0.004, -LOT - 0.06), "casino_carpet_a", 0.0)
        rope(p, [(s * 1.42, -0.28), (s * 1.42, -1.33)])
        planter(p, s * 3.5)
    # Klappschild
    with p.placed(spin_y((-2.55, FLOOR, -1.12), -0.34)) as q:
        lean = 0.16
        for d in (-1, 1):
            with q.placed(Matrix.Translation((0, 0.86, 0)) @ Matrix.Rotation(-d * lean, 4, "X")) as b:
                b.box((0, -0.43, 0), (0.60, 0.86, 0.030), "casino_panel", 0.012, seg=1)
                b.box((0, -0.41, d * 0.013), (0.52, 0.72, 0.012), "ink", 0.006, seg=1)
    m = spin_y((-2.55, FLOOR, -1.12), -0.34) @ Matrix.Translation((0, 0.86, 0)) @ Matrix.Rotation(0.16, 4, "X")
    at, n = m @ Vector((0, -0.41, -0.021)), m.to_3x3() @ Vector((0, 0, -1))
    note("Shell", "board", at, (n.x, n.z), 0.46, 0.60, -0.16)


def rope(p, posts):
    """Absperrpfosten mit Samtseil dazwischen; posts: [(x, z)]."""
    top = 0.90
    for x, z in posts:
        p.turned([(0.0, 0.150), (0.020, 0.150), (0.036, 0.120), (0.052, 0.024), (top - 0.04, 0.022), (top - 0.03, 0.040),
                  (top + 0.01, 0.040), (top + 0.02, 0.026), (top + 0.050, 0.042), (top + 0.085, 0.030), (top + 0.098, 0.0)], "casino_gold", (x, FLOOR, z), "y", 12)
    for (x0, z0), (x1, z1) in zip(posts, posts[1:]):
        n = 10
        pts = [(x0 + (x1 - x0) * k / n, FLOOR + top - 0.01 - 0.24 * (1 - (2 * k / n - 1) ** 2), z0 + (z1 - z0) * k / n) for k in range(n + 1)]
        p.tube(pts, 0.026, "casino_velvet", seg=6)


def planter(p, x):
    p.box((x, FLOOR + 0.21, -0.36), (2.70, 0.42, 0.46), "dark", 0.035)
    p.box((x, FLOOR + 0.41, -0.36), (2.76, 0.05, 0.52), "casino_gold", 0.018, seg=1)
    for k in range(6):
        ball(p, (x - 1.10 + k * 0.44, FLOOR + 0.57 + (k % 2) * 0.05, -0.36), 0.25 + (k % 3) * 0.02, "casino_leaf", (1.05, 0.95, 0.86))
    for k in range(9):                                                         # Blüten
        a = k * 2.4
        p.cyl((x - 1.16 + k * 0.29, FLOOR + 0.78 + 0.035 * math.sin(a * 1.7), -0.47 - 0.05 * math.cos(a)), 0.045, 0.03, "casino_pink" if k % 3 else "casino_yellow", "y", seg=6, r=0.0, rot=(-0.6, 0, 0))


def ball(p, at, r, mat, scale=(1, 1, 1)):
    p.merge(lib.ball(r), mat, Matrix.Translation(Vector(at)) @ Matrix.Diagonal(Vector((*scale, 1.0))))


def outer_walls(p):
    """Sockel, Lisenen und Gesims rundum, Hintertür und Klimagerät auf dem Dach."""
    x1, z1 = HALF + 0.035, DEPTH + 0.035
    base = slab([(-x1, -0.035), (x1, -0.035), (x1, z1), (-x1, z1)], "dark", X, Z, Y, -0.45, 0.34)
    cut(base, block((HALF * 2 - 0.1, 2.0, DEPTH - 0.1), "dark", (0, 0, DEPTH / 2), 0.0), "DIFFERENCE")
    cut(base, block((DOOR_W + 0.02, 2.0, 1.0), "dark", (0, 0, 0), 0.0), "DIFFERENCE")
    soften(base, 0.014, 1)
    p.skin([base])
    for s in (-1, 1):
        for z in (0.16, 2.8, 5.6, DEPTH - 0.16):
            p.box((s * (HALF + 0.015), 2.0, z), (0.07, 4.0, 0.26), "cream", 0.03, seg=1)
        p.box((s * HALF, 4.10, DEPTH / 2 + 0.2), (0.16, 0.12, DEPTH - 0.34), "cream", 0.03, seg=1)
        p.box((s * 5.62, 2.0, DEPTH + 0.015), (0.26, 4.0, 0.07), "cream", 0.03, seg=1)
    p.box((0, 4.10, DEPTH), (HALF * 2 + 0.16, 0.12, 0.16), "cream", 0.03, seg=1)
    with p.on("+z", (-4.6, 0, DEPTH)) as q:                                    # Personaleingang
        q.box((0, 1.10, 0.0), (1.10, 2.20, 0.08), "steel", 0.02, seg=1)
        q.box((0, 1.08, 0.02), (0.96, 2.08, 0.08), "frame", 0.02, seg=1)
        q.box((0.36, 1.05, 0.07), (0.05, 0.18, 0.04), "casino_chrome", 0.015, seg=1)
        q.box((0, 2.27, 0.03), (1.26, 0.09, 0.12), "steel", 0.02, seg=1)
    p.box((2.4, 4.10, 5.4), (1.7, 0.72, 1.2), "steel", 0.05)
    p.cyl((2.4, 4.48, 5.4), 0.46, 0.05, "ink", "y", seg=24, r=0.0)
    with p.placed(Matrix.Translation((2.4, 4.505, 5.4)) @ Matrix.Rotation(-math.pi / 2, 4, "X")) as q:
        q.rotor(0.42, 0.10, 6, "engine", "dark", 0.0, 0.02)


def glass():
    p = Model("Glass")
    x0, x1, y0, y1 = WIN
    for s in (-1, 1):
        p.merge(lib.prism(tech.rounded(rect(s * (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0), 0.16, 4), X, Y, Z, 0.095, 0.105), "casino_window")
    p.build()
    # Aus der Ferne ist die Einrichtung ausgeblendet: warmes Licht in Fenstern und Tür
    p = Model("Glow")
    with p.on("-z", (0, 0, 0.16)) as q:
        for s in (-1, 1):
            q.ink(rect(s * (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0 + 0.1, y1 - y0 + 0.1), "casino_afar")
        q.ink(rect(0, DOOR_H / 2, DOOR_W + 0.05, DOOR_H + 0.05), "casino_afar")
    p.build()


def outer_bulbs():
    p = Model("BulbsOut")
    centers = []

    def put(q, xf, x, y, r=0.034):
        bulb(q, x, y, r)
        centers.append(xf @ Vector((x, y, 0)))

    y0, y1 = CANOPY_Y
    core = [Vector((x, z)) for x, z in tech.rounded(CANOPY, [0, 0, 0.22, 0.22], 4)]
    for y in (y0 + 0.0425, y1 - 0.0425):                                       # zwei Reihen um das Vordach
        for a, b in rim_places([v for v in core if v.y < 0.02], 0.155):
            xf = Matrix.Translation((a.x, y, a.y)) @ Matrix.Rotation(b, 4, "Y")
            with p.placed(xf) as q:
                put(q, xf, 0, 0, 0.030)
    down = tech.face("-y", (0, y0 - 0.006, 0))
    with p.placed(down) as q:                                                  # Untersicht voller Birnen
        for row in range(5):
            z = -0.22 - row * 0.255
            half = 2.05 - row * 0.09
            n = 11 - row % 2
            for i in range(n):
                put(q, down, -half + 2 * half * i / (n - 1), z, 0.040)
    front = tech.face("-z", (SIGN[0], SIGN[1], -0.052))
    with p.placed(front) as q:                                                 # um die Leuchtschrift
        for at in along(tech.rounded(rect(0, 0, SIGN_SIZE[0] - 0.20, SIGN_SIZE[1] - 0.20), 0.15, 5), 0.165, True):
            put(q, front, at.x, at.y, 0.030)
    number(p.build(60), centers)


def rim_places(pts, step):
    """Plätze am Rand des Vordachs mit der Drehung nach außen: [(Punkt (x, z), Winkel)]."""
    order = sorted(range(len(pts)), key=lambda i: math.atan2(pts[i].x, -pts[i].y + 0.4))
    line = [pts[i] for i in order]
    line = [Vector((-2.44, 0.0))] + [v for v in line if v.y < -0.05] + [Vector((2.44, 0.0))]
    spots = along([(v.x, v.y) for v in line], step)[1:-1]
    out = []
    for i, a in enumerate(spots):
        b, c = spots[max(i - 1, 0)], spots[min(i + 1, len(spots) - 1)]
        d = (c - b).normalized()
        out.append((a, math.atan2(d.y, -d.x)))                                 # Normale nach außen: (d.y, -d.x) in (x, z)
    return out


# --- Einrichtung ----------------------------------------------------------------------------------

def inside():
    p = Model("Inside")
    panelling(p)
    carpet(p)
    machine_wall(p)
    stucco(p)
    bar(p)
    back_bar(p)
    for z in STOOLS:
        stool(p, (STOOL_X, FLOOR, z))
    table(p, TABLE)
    atm(p)
    wheel(p)
    lounge(p)
    pictures(p)
    curtains(p)
    plant(p, (5.05, FLOOR, 0.78), 1.0, 1)
    plant(p, (-3.05, FLOOR, 7.72), 0.86, 5)
    p.build()["texts"] = TEXTS["Inside"]


def panelling(p):
    """Holzsockel rundum mit Leiste, aus einem Stück und nur an der Tür unterbrochen."""
    ring = block((IN_X * 2, 1.0, IN_Z1 - IN_Z0), "casino_panel", (0, 0.5, (IN_Z0 + IN_Z1) / 2), 0.0)
    cut(ring, block((IN_X * 2 - 0.07, 3.0, IN_Z1 - IN_Z0 - 0.07), "casino_panel", (0, 0.5, (IN_Z0 + IN_Z1) / 2), 0.0), "DIFFERENCE")
    cut(ring, block((DOOR_W + 0.16, 3.0, 0.6), "casino_panel", (0, 0.5, IN_Z0), 0.0), "DIFFERENCE")
    p.skin([ring])
    x, z0, z1, d = IN_X - 0.03, IN_Z0 + 0.03, IN_Z1 - 0.03, DOOR_W / 2 + 0.08
    path = [(-d, z0), (-x, z0), (-x, z1), (x, z1), (x, z0), (d, z0)]
    p.tube([(a, 1.0, b) for a, b in path], 0.032, "casino_gold", seg=8)
    p.tube([(a, 0.075, b) for a, b in path], 0.034, "ink", seg=6)
    # Türlaibung innen
    for s in (-1, 1):
        p.box((s * (DOOR_W / 2 + 0.05), DOOR_H / 2 + 0.03, IN_Z0 + 0.01), (0.12, DOOR_H + 0.06, 0.07), "casino_gold", 0.02, seg=1)
    p.box((0, DOOR_H + 0.05, IN_Z0 + 0.01), (DOOR_W + 0.22, 0.12, 0.07), "casino_gold", 0.02, seg=1)


def carpet(p):
    """Teppich als Platine: Jetons in Türkis und Gold, verbunden durch Leiterbahnen."""
    cz = (IN_Z0 + IN_Z1) / 2
    p.box((0, FLOOR - 0.01, cz), (IN_X * 2, 0.02, IN_Z1 - IN_Z0), "casino_carpet", 0.0)
    p.box((0, FLOOR - 0.008, 0.1), (DOOR_W, 0.022, 0.24), "casino_gold", 0.003, seg=1)             # Schwelle
    with p.on("+y", (0, FLOOR, cz)) as q:
        lift = lambda n: Matrix.Translation((0, 0, 0.0012 * n))
        with q.placed(lift(1)) as c:
            w, h = IN_X * 2 - 0.36, IN_Z1 - IN_Z0 - 0.36                       # Bordüre
            for sx, sy, a, b in ((0, 1, w, 0.055), (0, -1, w, 0.055), (1, 0, 0.055, h), (-1, 0, 0.055, h)):
                c.quads([(sx * w / 2, sy * h / 2, a, b)], "casino_carpet_a", 0.0)
        step = 1.12
        cols, rows = 9, 7
        for i in range(cols):
            for j in range(rows):
                x = (i - (cols - 1) / 2) * step
                y = (j - (rows - 1) / 2) * step * 0.97
                even = (i + j) % 2 == 0
                with q.placed(Matrix.Translation((x, y, 0))) as c:
                    if even:
                        chip(c, 0.225, lift)
                    else:
                        with c.placed(lift(1)) as d:
                            d.ink([(0.0, 0.155), (0.155, 0.0), (0.0, -0.155), (-0.155, 0.0)], "casino_carpet_a", 0)
                        with c.placed(lift(2)) as d:
                            d.ink([(0.0, 0.085), (0.085, 0.0), (0.0, -0.085), (-0.085, 0.0)], "casino_carpet", 0)
                    with c.placed(lift(1)) as d:                               # Leiterbahnen zum Nachbarn
                        a, b = (0.27, 0.93) if even else (0.19, 0.85)
                        if i < cols - 1:
                            d.quads([((a + b) / 2, k * 0.042, b - a, 0.022) for k in (-1, 1)], "casino_carpet_b", 0.0)
                        if j < rows - 1:
                            d.quads([(k * 0.042, (a + b) / 2 - 0.017, 0.022, b - a - 0.034) for k in (-1, 1)], "casino_carpet_b", 0.0)


def chip(c, r, lift):
    with c.placed(lift(1)) as d:
        d.ink(circle(0, 0, r, 16), "casino_carpet_b", 0)
    with c.placed(lift(2)) as d:
        for k in range(6):
            a = math.tau * k / 6
            u, v = Vector((math.cos(a), math.sin(a))), Vector((-math.sin(a), math.cos(a)))
            d.ink([tuple(u * r * 0.70 - v * 0.030), tuple(u * r * 0.97 - v * 0.040), tuple(u * r * 0.97 + v * 0.040), tuple(u * r * 0.70 + v * 0.030)], "casino_carpet_a", 0)
        d.ink(circle(0, 0, r * 0.56, 12), "casino_carpet", 0)
    with c.placed(lift(3)) as d:
        for k in range(4):
            a = math.pi / 4 + k * math.pi / 2
            leaf = [(0.0, 0.01), (0.040, 0.050), (0.036, 0.092), (0.0, 0.080), (-0.036, 0.092), (-0.040, 0.050)]
            d.ink([(x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)) for x, y in leaf], "casino_carpet_a", 0)


def trace(q, pts, half, mat):
    """Leiterbahn gleicher Breite entlang eines Linienzugs."""
    pts = [Vector(p) for p in pts]
    left, right = [], []
    for i, a in enumerate(pts):
        d0 = (a - pts[i - 1]).normalized() if i else (pts[1] - a).normalized()
        d1 = (pts[i + 1] - a).normalized() if i < len(pts) - 1 else d0
        n = Vector((-d0.y, d0.x)) + Vector((-d1.y, d1.x))
        n *= half / max(0.3, n.dot(Vector((-d0.y, d0.x))))
        left.append(tuple(a + n))
        right.append(tuple(a - n))
    for i in range(len(pts) - 1):
        q.ink([left[i], right[i], right[i + 1], left[i + 1]][::-1], mat, 0)


PANEL = (6.0, 3.06)                                                            # Samtwand hinter den Automaten


def machine_wall(p):
    w, h = PANEL
    with p.on("-z", (0, FLOOR + h / 2, IN_Z1 - 0.03)) as q:
        q.plate(rect(0, 0, w, h), "casino_velvet", -0.02, 0.035, r=0.24, seg=5)
        frame(q, w, h, 0.24, 0.045, "casino_gold", 6, 0.03, 5)
        for s in (-1, 1):                                                      # Strahlen hinter der Schrift
            for k in range(5):
                a = math.radians(16 + k * 15)
                u, v = Vector((s * math.cos(a), math.sin(a))), Vector((-math.sin(a), s * math.cos(a)))
                c = Vector((0, 0.10))
                r0, r1 = 0.85, min(2.75, 1.22 / max(0.2, math.sin(a)))
                q.plate([tuple(c + u * r0 + v * 0.022), tuple(c + u * r1 + v * 0.060), tuple(c + u * r1 - v * 0.060), tuple(c + u * r0 - v * 0.022)][::s], "casino_carpet", 0.03, 0.042)
        with q.placed(Matrix.Translation((0, 0.92, 0.06))) as t:
            wide = words(t, "SPIN FOR RUNWAY", 0.44, 0.035, "casino_neon", "casino_neon", 0.004, spacing=1.05, melt=12.0)
        for s in (-1, 1):                                                      # Halter der Leuchtschrift
            q.box((s * wide * 0.36, 1.02, 0.045), (0.03, 0.03, 0.05), "ink", 0.0)
        q.plate(rect(0, 0.60, 2.9, 0.26), "ink", 0.03, 0.050, r=0.05, seg=3)   # Messingtafel mit dem Kleingedruckten
        with q.placed(Matrix.Translation((0, 0.60, 0.05))) as t:
            frame(t, 2.9, 0.26, 0.05, 0.012, "casino_gold", 5)
    note("Inside", "rtp", (0, FLOOR + h / 2 + 0.60, IN_Z1 - 0.03 - 0.052), (0, -1), 2.7, 0.17)


LAMP_AT = (0.9, 3.9)
PENDANTS = (2.55, 4.05, 5.55)


def stucco(p):
    cz, w, d = (IN_Z0 + IN_Z1) / 2, IN_X * 2 - 0.10, IN_Z1 - IN_Z0 - 0.10
    with p.on("-y", (0, CEIL - 0.05, cz)) as q:
        frame(q, w, d, 0.02, 0.055, "casino_gold", 6)


def globe(p, at, r):
    p.turned([(-r, 0.0), (-r * 0.80, r * 0.60), (-r * 0.30, r * 0.95), (r * 0.30, r * 0.95), (r * 0.80, r * 0.60), (r, 0.0)], "casino_glow", at, "y", 10)


def lamps():
    """Ringleuchter über der Raummitte und Pendelleuchten über dem Tresen; werfen keinen Schatten."""
    p = Model("Lamps")
    x, z = LAMP_AT
    p.torus((x, 2.96, z), 0.78, 0.035, "casino_gold", "y", 32, 6)
    p.torus((x, 3.10, z), 0.42, 0.024, "casino_gold", "y", 24, 5)
    p.cyl((x, CEIL - 0.03, z), 0.16, 0.06, "casino_gold", "y", seg=20, r=0.015)
    for k in range(10):
        a = math.tau * k / 10
        at = (x + 0.78 * math.cos(a), 3.055, z + 0.78 * math.sin(a))
        p.cyl((at[0], 3.005, at[2]), 0.034, 0.045, "casino_gold", "y", seg=8, r=0.0)
        globe(p, at, 0.068)
        if k % 2 == 0:
            p.rod((x + 0.05 * math.cos(a), CEIL - 0.04, z + 0.05 * math.sin(a)), (x + 0.77 * math.cos(a), 2.98, z + 0.77 * math.sin(a)), 0.009, "casino_gold", seg=5, r=0.0)
    for pz in PENDANTS:
        c = (BAR_X, 2.80, pz)
        p.rod((BAR_X, CEIL, pz), (BAR_X, 2.98, pz), 0.008, "ink", seg=5, r=0.0)
        p.turned([(0.215, 0.0), (0.215, 0.02), (0.150, 0.09), (0.045, 0.175), (0.030, 0.215), (0.0, 0.215), (0.0, 0.165), (0.135, 0.08), (0.200, 0.0)], "casino_gold", c, "y", 14)
        globe(p, (BAR_X, 2.855, pz), 0.058)
    p.build()


# Tresen: Schenkel entlang der rechten Raumseite, vorn ein kurzer Winkel zur Wand
BAR_X, BAR_Z0, BAR_Z1, BAR_H = -3.62, 1.85, 6.10, 1.02
STAGE_H = 0.34                                                                 # Podest, damit der Barkeeper über den Tresen schaut
STOOL_X, STOOLS = -2.86, (2.55, 3.50, 4.45, 5.40)
TABLE = (3.25, FLOOR, 3.45)


def bar(p):
    out, back, wall = -3.28, -3.96, -IN_X + 0.03
    top = [(out, BAR_Z1), (back, BAR_Z1), (back, BAR_Z0 + 0.66), (wall, BAR_Z0 + 0.66), (wall, BAR_Z0), (out, BAR_Z0)]
    if lib.area(top) < 0:
        top.reverse()
    rounds = [0.30 if v == (out, BAR_Z0) else (0.10 if v in ((out, BAR_Z1), (back, BAR_Z1)) else 0.02) for v in top]
    plate = slab(tech.rounded(top, rounds, 6), "casino_panel", X, Z, Y, FLOOR + BAR_H - 0.06, FLOOR + BAR_H)
    soften(plate, 0.018, 2)
    p.skin([plate])
    core = tech.rounded(lib.inset(top, 0.11), [max(0.0, r - 0.10) for r in rounds], 5)
    p.merge(lib.prism(core, X, Z, Y, FLOOR, FLOOR + BAR_H - 0.05), "casino_panel")
    p.merge(lib.prism(lib.inset(core, -0.015), X, Z, Y, FLOOR, FLOOR + 0.10), "ink")
    # Samtpolster in Röhren auf den beiden Kundenseiten
    a = out - 0.11
    r = 0.20
    bend = [(a - r + r * math.cos(t), BAR_Z0 + 0.11 + r - r * math.sin(t)) for t in (0.0, math.pi / 6, math.pi / 3, math.pi / 2)]
    for v in along([(a, BAR_Z1 - 0.14)] + bend + [(wall + 0.08, BAR_Z0 + 0.11)], 0.150):
        pipe(p, (v.x, FLOOR + 0.11, v.y), 0.078, 0.84, "casino_velvet", 8)
    rail = [(out + 0.02, FLOOR + 0.24, BAR_Z1 - 0.10), (out + 0.02, FLOOR + 0.24, BAR_Z0 + 0.22), (out - 0.05, FLOOR + 0.24, BAR_Z0 + 0.05), (out - 0.22, FLOOR + 0.24, BAR_Z0 - 0.02), (wall + 0.06, FLOOR + 0.24, BAR_Z0 - 0.02)]
    p.tube(rail, 0.022, "casino_gold", seg=8)
    edge = [(out + 0.004, FLOOR + BAR_H - 0.03, BAR_Z1 - 0.06), (out + 0.004, FLOOR + BAR_H - 0.03, BAR_Z0 + 0.30), (out - 0.09, FLOOR + BAR_H - 0.03, BAR_Z0 + 0.085), (out - 0.30, FLOOR + BAR_H - 0.03, BAR_Z0 - 0.004), (wall + 0.02, FLOOR + BAR_H - 0.03, BAR_Z0 - 0.004)]
    p.tube(edge, 0.010, "casino_gold", seg=6)
    p.box((-4.56, FLOOR + STAGE_H / 2, 4.30), (1.18, STAGE_H, 3.56), "casino_panel", 0.02, seg=1)   # Podest
    y = FLOOR + BAR_H
    # Zapfhahn für Cold Brew
    tap = (BAR_X - 0.14, y, 4.78)
    p.cyl((tap[0], y + 0.015, tap[2]), 0.085, 0.03, "casino_gold", "y", seg=18, r=0.008)
    p.cyl((tap[0], y + 0.18, tap[2]), 0.038, 0.32, "casino_gold", "y", seg=14, r=0.0)
    p.box((tap[0], y + 0.37, tap[2]), (0.09, 0.10, 0.34), "casino_gold", 0.035)
    for s in (-1, 1):
        p.rod((tap[0] - 0.04, y + 0.35, tap[2] + s * 0.11), (tap[0] - 0.11, y + 0.27, tap[2] + s * 0.11), 0.013, "casino_chrome", seg=8, r=0.0)
        p.turned([(0.0, 0.0), (0.0, 0.012), (0.02, 0.016), (0.13, 0.024), (0.15, 0.018), (0.155, 0.0)], "ink" if s < 0 else "casino_red", (tap[0], y + 0.42, tap[2] + s * 0.11), "y", 10)
    for z, full in ((2.42, 1), (3.62, 0), (5.52, 1)):
        tumbler(p, (BAR_X + 0.13, y, z), full)
    tokens(p, (BAR_X + 0.10, y, 3.38), (5, 3))
    tokens(p, (BAR_X + 0.12, y, 5.72), (2,))
    # Trinkgeldglas
    jar = (BAR_X + 0.06, y, 2.95)
    p.turned([(0.0, 0.0), (0.0, 0.070), (0.13, 0.074), (0.155, 0.060), (0.175, 0.060), (0.175, 0.052), (0.02, 0.052), (0.02, 0.0)], "casino_window", jar, "y", 16)
    for k in range(5):
        p.cyl((jar[0] + 0.022 * math.cos(k * 2.2), y + 0.014 + k * 0.009, jar[2] + 0.022 * math.sin(k * 2.2)), 0.030, 0.008, "casino_gold", "y", seg=10, r=0.0, rot=(0.2 * math.sin(k), 0, 0.2 * math.cos(k)))
    p.box((jar[0] + 0.078, y + 0.070, jar[2]), (0.004, 0.062, 0.105), "casino_paper", 0.0)
    note("Inside", "tips", (jar[0] + 0.0815, y + 0.070, jar[2]), (1, 0), 0.095, 0.052)


def pipe(p, at, r, h, mat, seg):
    """Stehende Röhre ohne Deckel (Enden sind verdeckt)."""
    bm = bmesh.new()
    low, high = ([bm.verts.new((at[0] + r * math.cos(math.tau * k / seg), at[1] + y, at[2] + r * math.sin(math.tau * k / seg))) for k in range(seg)] for y in (0.0, h))
    for k in range(seg):
        bm.faces.new((low[k], high[k], high[(k + 1) % seg], low[(k + 1) % seg]))
    p.merge(bm, mat)


def tumbler(p, at, full):
    p.turned([(0.0, 0.0), (0.0, 0.036), (0.105, 0.043), (0.105, 0.038), (0.012, 0.032), (0.012, 0.0)], "casino_window", at, "y", 12)
    if full:
        p.cyl((at[0], at[1] + 0.045, at[2]), 0.034, 0.062, "bark", "y", r2=0.037, seg=12, r=0.0)


def tokens(p, at, stacks):
    for i, n in enumerate(stacks):
        for k in range(n):
            p.cyl((at[0] + 0.004 * math.sin(k * 2.1 + i), at[1] + 0.007 + k * 0.0135, at[2] + i * 0.085 + 0.004 * math.cos(k * 1.7)), 0.036, 0.0125,
                  ("casino_red", "casino_paper", "casino_green")[(i + k // 2) % 3], "y", seg=10, r=0.0)


def back_bar(p):
    """Rückwand der Bar: Unterschrank, drei Borde mit Flaschen vor Licht, Getränkekarte."""
    x, z0, z1 = -IN_X, 2.75, 6.15
    cz, w = (z0 + z1) / 2, z1 - z0
    p.box((x + 0.20, FLOOR + 0.46, cz), (0.40, 0.92, w), "casino_panel", 0.02, seg=1)
    p.box((x + 0.215, FLOOR + 0.935, cz), (0.45, 0.05, w + 0.06), "casino_gold", 0.015, seg=1)
    for k in range(4):
        z = z0 + w * (k + 0.5) / 4
        p.box((x + 0.402, FLOOR + 0.46, z), (0.012, 0.74, w / 4 - 0.07), "casino_carpet", 0.005, seg=1)
        p.box((x + 0.415, FLOOR + 0.70, z), (0.018, 0.02, 0.16), "casino_gold", 0.006, seg=1)
    p.box((x + 0.02, 1.73, cz), (0.05, 1.52, w - 0.06), "casino_amber", 0.01, seg=1)               # Lichtwand
    for z in (z0 + 0.02, z1 - 0.02):
        p.box((x + 0.14, 1.74, z), (0.28, 1.56, 0.06), "casino_panel", 0.015, seg=1)
    p.box((x + 0.15, 2.52, cz), (0.32, 0.08, w + 0.08), "casino_panel", 0.025, seg=1)
    kinds = [bottle_tall, bottle_round, bottle_square]
    colors = ["casino_green", "casino_blue", "casino_red", "casino_violet", "casino_yellow", "casino_pink"]
    for row, y in enumerate((1.03, 1.52, 2.01)):
        if row:
            p.box((x + 0.15, y - 0.02, cz), (0.24, 0.035, w - 0.08), "casino_panel", 0.01, seg=1)
        n = 9
        for i in range(n):
            if (i * 5 + row * 3) % 7 == 3:                                     # Lücken wirken bewohnt
                continue
            z = z0 + 0.22 + (w - 0.44) * i / (n - 1) + 0.03 * math.sin(i * 2.7 + row)
            kinds[(i + row * 2) % 3](p, (x + 0.165, y, z), colors[(i * 2 + row * 3 + i // 3) % 6], 0.92 + 0.10 * math.sin(i * 1.9 + row))
    p.box((x + 0.03, 2.98, cz), (0.05, 0.74, 2.30), "casino_gold", 0.02, seg=1)                    # Karte
    p.box((x + 0.045, 2.98, cz), (0.05, 0.66, 2.22), "ink", 0.01, seg=1)
    note("Inside", "menu", (x + 0.073, 2.98, cz), (1, 0), 2.06, 0.56)


def bottle_tall(p, at, mat, s):
    p.turned([(0.0, 0.0), (0.0, 0.040 * s), (0.17 * s, 0.040 * s), (0.22 * s, 0.017 * s), (0.31 * s, 0.015 * s), (0.31 * s, 0.0)], mat, at, "y", 9)
    p.cyl((at[0], at[1] + 0.32 * s, at[2]), 0.018 * s, 0.035 * s, "casino_gold", "y", seg=8, r=0.0)
    p.box((at[0] + 0.030 * s, at[1] + 0.085 * s, at[2]), (0.022 * s, 0.07 * s, 0.050 * s), "casino_paper", 0.0)


def bottle_round(p, at, mat, s):
    p.turned([(0.0, 0.0), (0.0, 0.045 * s), (0.05 * s, 0.066 * s), (0.11 * s, 0.060 * s), (0.16 * s, 0.020 * s), (0.23 * s, 0.017 * s), (0.23 * s, 0.0)], mat, at, "y", 9)
    p.turned([(-0.026 * s, 0.0), (-0.012 * s, 0.024 * s), (0.012 * s, 0.024 * s), (0.026 * s, 0.0)], "casino_gold", (at[0], at[1] + 0.252 * s, at[2]), "y", 8)


def bottle_square(p, at, mat, s):
    p.box((at[0], at[1] + 0.095 * s, at[2]), (0.085 * s, 0.19 * s, 0.10 * s), mat, 0.016 * s, seg=1)
    p.cyl((at[0], at[1] + 0.215 * s, at[2]), 0.018 * s, 0.06 * s, mat, "y", seg=8, r=0.0)
    p.cyl((at[0], at[1] + 0.255 * s, at[2]), 0.024 * s, 0.035 * s, "ink", "y", seg=8, r=0.0)
    p.box((at[0] + 0.043 * s, at[1] + 0.09 * s, at[2]), (0.003, 0.08 * s, 0.075 * s), "casino_paper", 0.0)


def stool(p, at):
    x, y, z = at
    p.turned([(0.0, 0.0), (0.0, 0.215), (0.018, 0.215), (0.036, 0.170), (0.050, 0.040), (0.070, 0.030), (0.56, 0.030), (0.60, 0.060), (0.615, 0.0)], "casino_chrome", at, "y", 16)
    p.torus((x, y + 0.24, z), 0.150, 0.013, "casino_chrome", "y", 16, 5)
    for k in range(3):
        a = math.tau * k / 3
        p.rod((x + 0.025 * math.cos(a), y + 0.24, z + 0.025 * math.sin(a)), (x + 0.150 * math.cos(a), y + 0.24, z + 0.150 * math.sin(a)), 0.009, "casino_chrome", seg=5, r=0.0)
    p.turned([(0.600, 0.0), (0.600, 0.196), (0.625, 0.204), (0.645, 0.200)], "casino_gold", at, "y", 16)
    p.turned([(0.640, 0.196), (0.668, 0.210), (0.700, 0.196), (0.716, 0.150), (0.720, 0.0)], "casino_velvet", at, "y", 16)


def table(p, at):
    """Stehtisch mit Kaffee, Tokens und einem Pitchdeck."""
    x, y, z = at
    p.turned([(0.0, 0.0), (0.0, 0.250), (0.020, 0.250), (0.040, 0.190), (0.060, 0.045), (0.090, 0.035), (0.98, 0.035), (1.02, 0.110), (1.03, 0.0)], "casino_gold", at, "y", 18)
    p.turned([(1.020, 0.0), (1.020, 0.385), (1.030, 0.395), (1.060, 0.395), (1.070, 0.385), (1.070, 0.0)], "casino_panel", at, "y", 28)
    p.torus((x, y + 1.045, z), 0.394, 0.012, "casino_gold", "y", 28, 5)
    top = y + 1.07
    tumbler(p, (x - 0.17, top, z - 0.15), 1)
    tumbler(p, (x + 0.20, top, z + 0.12), 0)
    tokens(p, (x + 0.12, top, z - 0.20), (4, 2))
    with p.placed(spin_y((x - 0.06, top + 0.006, z + 0.12), 0.5)) as q:        # Pitchdeck, die Kurve zeigt nach oben
        q.box((0, 0, 0), (0.30, 0.010, 0.20), "casino_paper", 0.0)
        with q.on("+y", (0, 0.0052, 0)) as t:
            trace(t, [(-0.11, -0.05), (-0.04, -0.025), (0.02, -0.035), (0.10, 0.060)], 0.006, "casino_red")
            t.quads([(0, -0.072, 0.24, 0.004), (-0.125, 0, 0.004, 0.14)], "ink", 0.0006)


ATM_AT = (IN_X - 0.31, FLOOR, 1.72)


def atm(p):
    """Geldautomat-Attrappe an der linken Wand, Vorderseite zum Raum (-X)."""
    m = spin_y(ATM_AT, math.pi / 2)
    with p.placed(m) as q:
        side = [(0.26, 0.0), (0.26, 1.62), (-0.10, 1.62), (-0.10, 1.12), (-0.25, 0.98), (-0.25, 0.88), (-0.18, 0.80), (-0.18, 0.0)]
        body = slab(side, "casino_steel_blue", Z, Y, X, -0.32, 0.32, [0.02, 0.05, 0.03, 0.02, 0.03, 0.03, 0.02, 0.0], 3)
        soften(body, 0.016, 2)
        q.skin([body])
        q.box((0, 1.79, 0.05), (0.70, 0.28, 0.40), "ink", 0.045, seg=2)        # Leuchtkopf
        with q.on("-z", (0, 1.79, -0.15)) as f:
            f.plate(rect(0, 0, 0.60, 0.19), "casino_paper", -0.01, 0.008, r=0.03, seg=3)
        with q.on("-z", (0, 1.36, -0.10)) as f:
            f.plate(rect(0, 0, 0.50, 0.38), "ink", -0.01, 0.012, r=0.03, seg=3)
            f.plate(rect(0, 0, 0.43, 0.31), "casino_screen", 0.0, 0.014, r=0.015, seg=2)
        slope = Matrix.Translation((0, 1.05, -0.175)) @ Matrix.Rotation(math.atan2(0.15, 0.14) - math.pi / 2, 4, "X") @ tech.face("-z", (0, 0, 0))
        with q.placed(slope) as f:                                             # Tastenfeld
            f.box((0.10, 0, 0.004), (0.24, 0.155, 0.014), "casino_chrome", 0.005, seg=1)
            for r in range(3):
                for c in range(4):
                    f.box((0.02 + c * 0.053, 0.047 - r * 0.047, 0.013), (0.040, 0.034, 0.010), ("ink", "ink", "ink", ("casino_red", "casino_yellow", "casino_green")[r])[c], 0.0)
            f.box((-0.17, 0.02, 0.004), (0.15, 0.05, 0.016), "casino_chrome", 0.005, seg=1)
            f.box((-0.17, 0.02, 0.0125), (0.11, 0.010, 0.002), "led", 0.0)
        with q.on("-z", (0, 0.60, -0.18)) as f:                                # Geldausgabe
            f.plate(rect(0, 0, 0.44, 0.13), "casino_chrome", -0.01, 0.018, r=0.025, seg=2)
            f.plate(rect(0, 0, 0.36, 0.035), "ink", 0.0, 0.0186, r=0.012, seg=2)
            f.box((0.03, -0.045, 0.014), (0.20, 0.10, 0.004), "casino_green", 0.0, rot=(0.35, 0, 0.05))   # ein Schein klemmt
    n = (-1, 0)
    note("Inside", "atm_head", m @ Vector((0, 1.79, -0.160)), n, 0.54, 0.15)
    note("Inside", "atm_screen", m @ Vector((0, 1.36, -0.1155)), n, 0.38, 0.25)


WHEEL_AT, WHEEL_R = (IN_X - 0.02, 1.98, 4.35), 0.80


def wheel(p):
    """Glücksrad „Wheel of Pivot“ an der linken Wand; acht Felder, die Wörter druckt das Spiel."""
    r = WHEEL_R
    with p.on("-x", WHEEL_AT) as q:
        q.turned([(0.0, r + 0.09), (0.04, r + 0.09), (0.055, r + 0.07), (0.055, r), (0.030, r), (0.030, 0.0)], "casino_gold", (0, 0, 0), "z", 40)
        colors = ("casino_red", "casino_paper", "casino_blue", "casino_yellow") * 2
        for k in range(8):
            a0 = math.tau * (k - 0.5) / 8
            q.plate([(0.0, 0.0)] + [(r * 0.985 * math.sin(a0 + math.tau / 8 * i / 5), r * 0.985 * math.cos(a0 + math.tau / 8 * i / 5)) for i in range(6)], colors[k], 0.028, 0.036)
        for k in range(16):
            a = math.tau * (k + 0.5) / 16
            q.cyl(((r + 0.035) * math.sin(a), (r + 0.035) * math.cos(a), 0.065), 0.016, 0.03, "casino_paper", "z", seg=8, r=0.0)
        q.turned([(0.0, 0.0), (0.0, 0.17), (0.055, 0.16), (0.075, 0.11), (0.085, 0.0)], "casino_gold", (0, 0, 0), "z", 24)
        clover(q, 0.10, 0.082, "casino_green")
        q.plate([(0.0, r - 0.10), (0.075, r + 0.13), (-0.075, r + 0.13)], "casino_red", 0.075, 0.105)
        q.plate(rect(0, -r - 0.38, 1.30, 0.20), "ink", -0.01, 0.030, r=0.04, seg=3)          # unter der Wandleiste
        with q.placed(Matrix.Translation((0, -r - 0.38, 0.028))) as t:
            frame(t, 1.30, 0.20, 0.04, 0.010, "casino_gold", 5)
    for k in range(8):
        a = math.tau * k / 8
        note("Inside", "wheel_%d" % k, (WHEEL_AT[0] - 0.038, WHEEL_AT[1] + r * 0.66 * math.cos(a), WHEEL_AT[2] + r * 0.66 * math.sin(a)), (-1, 0), 0.36, 0.13)
    note("Inside", "wheel", (WHEEL_AT[0] - 0.032, WHEEL_AT[1] - r - 0.38, WHEEL_AT[2]), (-1, 0), 1.18, 0.14)


CHAIR_AT = (4.62, FLOOR, 7.30)


def lounge(p):
    """VIP-Ecke hinten links: Ohrensessel für Investoren hinter dem Samtseil."""
    rope(p, [(3.30, 7.95), (3.30, 6.15), (5.38, 6.15)])
    with p.placed(spin_y(CHAIR_AT, 0.55)) as q:
        q.box((0, 0.27, 0.0), (0.88, 0.26, 0.80), "casino_violet_cloth", 0.06, seg=2)
        q.box((0, 0.46, -0.05), (0.62, 0.17, 0.70), "casino_violet_cloth", 0.07, seg=3)
        q.box((0, 0.86, 0.34), (0.84, 1.02, 0.20), "casino_violet_cloth", 0.095, rot=(0.10, 0, 0), seg=3)
        for s in (-1, 1):
            q.box((s * 0.39, 0.50, -0.02), (0.18, 0.42, 0.76), "casino_violet_cloth", 0.085, seg=2)
            q.box((s * 0.40, 0.98, 0.24), (0.12, 0.62, 0.28), "casino_violet_cloth", 0.058, rot=(0.10, 0, 0), seg=2)
            for z in (-0.32, 0.32):
                q.cyl((s * 0.34, 0.07, z), 0.030, 0.14, "casino_gold", "y", r2=0.042, seg=10, r=0.0)
        for i in range(3):                                                     # Knöpfe im Rücken
            for j in range(2):
                q.cyl(((i - 1) * 0.20, 0.86 + j * 0.24, 0.243 + j * 0.024), 0.020, 0.02, "casino_gold", "z", seg=8, r=0.0)
    at = (3.86, FLOOR, 7.55)
    p.turned([(0.0, 0.0), (0.0, 0.150), (0.02, 0.150), (0.04, 0.030), (0.46, 0.025), (0.48, 0.0)], "casino_gold", at, "y", 16)
    p.turned([(0.47, 0.0), (0.47, 0.215), (0.50, 0.215), (0.50, 0.0)], "casino_panel", at, "y", 20)
    tumbler(p, (at[0] + 0.06, at[1] + 0.50, at[2] - 0.05), 1)
    tokens(p, (at[0] - 0.09, at[1] + 0.50, at[2] - 0.02), (6,))
    # Schild am mittleren Pfosten
    with p.placed(spin_y((3.30, FLOOR, 6.15), 0.62)) as q:
        q.box((0, 1.19, 0), (0.50, 0.32, 0.022), "casino_gold", 0.012, seg=1)
        q.box((0, 1.19, -0.007), (0.46, 0.28, 0.020), "ink", 0.006, seg=1)
        q.cyl((0, 1.01, 0), 0.014, 0.08, "casino_gold", "y", seg=8, r=0.0)
    m = spin_y((3.30, FLOOR, 6.15), 0.62)
    n = m.to_3x3() @ Vector((0, 0, -1))
    note("Inside", "vip", m @ Vector((0, 1.19, -0.019)), (n.x, n.z), 0.42, 0.23)


def picture(p, face, at, w, h, mat="casino_paper"):
    """Bilderrahmen; gibt die Fläche zum Bemalen zurück."""
    with p.on(face, at) as q:
        q.plate(rect(0, 0, w + 0.11, h + 0.11), "casino_gold", 0.0, 0.030, r=0.02, seg=2)
        q.plate(rect(0, 0, w + 0.025, h + 0.025), "ink", 0.0, 0.034)
        q.plate(rect(0, 0, w, h), mat, 0.0, 0.0365)
    return tech.face(face, Vector(at) + Vector(tech.FACES[face][0]).cross(Vector(tech.FACES[face][1])) * 0.0375)


def pictures(p):
    # Rückwand links: die Kurve nach oben rechts, der Rest ist abgeschnitten
    with p.placed(picture(p, "-z", (4.42, 2.10, IN_Z1), 1.30, 0.86)) as q:
        q.quads([(-0.02, -0.33, 1.10, 0.014), (-0.56, 0.0, 0.014, 0.72)], "ink", 0.0006)
        for k in range(4):
            q.quads([(-0.40 + k * 0.17, -0.32 + (0.04 + k * 0.022) / 2, 0.10, 0.04 + k * 0.022)], "casino_blue", 0.0006)
        trace(q, [(-0.50, -0.27), (-0.15, -0.20), (0.12, -0.05), (0.34, 0.24), (0.42, 0.40)], 0.018, "casino_red")
        for k in range(3):                                                     # Riss nach dem Höhepunkt
            q.ink([(0.50 + k * 0.05, 0.36 - k * 0.09), (0.55 + k * 0.05, 0.36 - k * 0.09), (0.55 + k * 0.05, 0.28 - k * 0.09)], "casino_carpet_a", 2)
    note("Inside", "chart", (4.42 + 0.10, 2.10 + 0.31, IN_Z1 - 0.040), (0, -1), 0.72, 0.10)
    # Linke Wand über der VIP-Ecke: „Our first whale“
    with p.placed(picture(p, "-x", (IN_X, 2.05, 7.10), 1.10, 0.84, "casino_sky")) as q:
        q.ink([(-0.55, -0.42), (0.55, -0.42), (0.55, -0.22), (-0.55, -0.22)], "casino_blue", 1)
        whale = [(-0.40, -0.10), (-0.36, 0.06), (-0.22, 0.15), (0.0, 0.16), (0.18, 0.08), (0.28, -0.02), (0.34, 0.08), (0.30, 0.20), (0.40, 0.16), (0.50, 0.20),
                 (0.44, 0.04), (0.38, -0.08), (0.26, -0.20), (0.0, -0.26), (-0.28, -0.24)]
        q.ink(whale[::-1], "frame", 2)
        q.ink([(-0.38, -0.13), (-0.10, -0.15), (0.12, -0.20), (0.0, -0.26), (-0.28, -0.24)], "casino_paper", 3)
        q.ink(circle(-0.24, 0.0, 0.026, 8), "casino_paper", 3)
        q.ink(circle(-0.235, -0.002, 0.014, 6), "ink", 4)
        q.ink(rect(-0.14, 0.155, 0.26, 0.030), "ink", 3)                       # Zylinder
        q.ink(rect(-0.14, 0.250, 0.17, 0.17), "ink", 3)
        q.ink(rect(-0.14, 0.195, 0.17, 0.030), "casino_red", 4)
    note("Inside", "whale", (IN_X - 0.040, 2.05 - 0.355, 7.10), (-1, 0), 0.80, 0.085)
    # Vorderwand innen, links und rechts der Tür: zwei Plakate
    for key, x, mat in (("poster_left", 1.575, "casino_yellow"), ("poster_right", -1.575, "casino_paper")):
        picture(p, "+z", (x, 1.92, IN_Z0), 0.40, 0.62, mat)
        note("Inside", key, (x, 1.92, IN_Z0 + 0.038), (0, 1), 0.36, 0.54)
    # Notausgang über der Tür
    p.box((0, 3.02, IN_Z0 + 0.05), (1.30, 0.30, 0.10), "casino_exit", 0.03, seg=1)
    note("Inside", "exit", (0, 3.02, IN_Z0 + 0.102), (0, 1), 1.18, 0.20)
    # Linke Wand über dem Geldautomaten
    picture(p, "-x", (IN_X, 2.55, 2.62), 1.05, 0.62, "ink")
    note("Inside", "fit", (IN_X - 0.038, 2.55, 2.62), (-1, 0), 0.95, 0.50)
    # Tür zum Personalraum hinter der Bar
    with p.on("-z", (-4.55, 0, IN_Z1)) as q:
        q.box((0, 1.08, 0.0), (1.02, 2.16, 0.10), "casino_gold", 0.02, seg=1)
        q.box((0, 1.05, 0.02), (0.88, 2.06, 0.10), "casino_carpet", 0.015, seg=1)
        q.cyl((0, 1.62, 0.07), 0.19, 0.03, "casino_gold", "z", seg=24, r=0.01)
        q.cyl((0, 1.62, 0.077), 0.155, 0.03, "casino_paper", "z", seg=24, r=0.0)
        q.box((0.35, 1.02, 0.085), (0.035, 0.22, 0.035), "casino_gold", 0.012, seg=1)
    note("Inside", "staff", (-4.55, 1.62, IN_Z1 - 0.094), (0, -1), 0.24, 0.16)


def curtains(p):
    """Samtvorhänge neben den Fenstern, dazu eine Schabracke mit Wellen."""
    x0, x1, _y0, y1 = WIN
    for s in (-1, 1):
        for x, w in ((x0 + 0.14, 0.40), (x1 - 0.06, 0.40)):
            n = 5
            wave = []
            for k in range(n * 4 + 1):
                wave.append((s * (x - w / 2) + s * w * k / (n * 4), 0.072 + 0.030 * math.sin(k * math.pi / 2)))
            poly = wave + [(s * (x + w / 2), 0.02), (s * (x - w / 2), 0.02)]
            if lib.area(poly) < 0:
                poly.reverse()
            p.merge(lib.prism([(a, IN_Z0 + b) for a, b in poly], X, Z, Y, 1.06, y1 + 0.20), "casino_velvet")
        p.rod((s * (x0 - 0.16), y1 + 0.22, IN_Z0 + 0.075), (s * (x1 + 0.20), y1 + 0.22, IN_Z0 + 0.075), 0.022, "casino_gold", seg=8)


def plant(p, at, s, seed):
    """Gummibaum im Messingtopf."""
    x, y, z = at
    p.turned([(0.0, 0.0), (0.0, 0.17 * s), (0.04 * s, 0.19 * s), (0.36 * s, 0.25 * s), (0.40 * s, 0.25 * s), (0.40 * s, 0.215 * s), (0.34 * s, 0.205 * s), (0.34 * s, 0.0)], "casino_gold", at, "y", 18)
    p.cyl((x, y + 0.335 * s, z), 0.205 * s, 0.02, "bark", "y", seg=14, r=0.0)
    p.tube([(x, y + 0.3 * s, z), (x + 0.02 * s, y + 0.8 * s, z - 0.02 * s), (x - 0.02 * s, y + 1.45 * s, z)], 0.022 * s, "bark", seg=6)
    n = 15
    for k in range(n):
        t = k / (n - 1)
        a = seed + k * 2.399
        h = (0.55 + 0.98 * t) * s
        tilt = 0.25 + 0.85 * t
        size = (0.40 - 0.13 * t) * s
        m = Matrix.Translation((x, y + h, z)) @ Matrix.Rotation(a, 4, "Y") @ Matrix.Rotation(tilt, 4, "Z")
        leaf(p, m, size)


def leaf(p, m, size):
    """Gefaltetes Blatt entlang +X, von beiden Seiten sichtbar."""
    rib = [(0.0, 0.0, 0.0), (0.22, 0.03, 0.0), (0.55, 0.05, 0.17), (0.80, 0.03, 0.14), (1.0, -0.03, 0.0)]
    bm = bmesh.new()
    for flip in (1, -1):
        mid = [bm.verts.new(m @ Vector((a * size, (b + flip * 0.004) * size, 0))) for a, b, _w in rib]
        for s in (-1, 1):
            rim = [bm.verts.new(m @ Vector((a * size, (b + 0.055 * (w > 0)) * size, s * w * size))) for a, b, w in rib[1:4]]
            chain = [mid[1], *rim[1:], mid[4]]
            for face in ((mid[1], mid[2], chain[1]), (mid[2], mid[3], chain[2], chain[1]), (mid[3], mid[4], chain[2])):
                bm.faces.new(face if (s > 0) == (flip > 0) else tuple(reversed(face)))
        bm.faces.new((mid[0], mid[1], bm.verts.new(m @ Vector((0.22 * size, 0.03 * size, 0.012 * size)))))
    bm.normal_update()
    p.merge(bm, "casino_leaf")


def inner_bulbs():
    p = Model("BulbsIn")
    centers = []
    w, h = PANEL
    front = tech.face("-z", (0, FLOOR + h / 2, IN_Z1 - 0.066))
    with p.placed(front) as q:
        loop = [Vector(v) for v in tech.rounded(rect(0, 0, w - 0.22, h - 0.22), 0.16, 5)]
        for at in along(loop, 0.20, True):
            if at.y > -h / 2 + 0.6:                                            # unten stehen die Automaten davor
                bulb(q, at.x, at.y, 0.030)
                centers.append(front @ Vector((at.x, at.y, 0)))
    number(p.build(60), centers)


# --- Barkeeper ------------------------------------------------------------------------------------

def visor():
    """Croupier-Schirm in Grün, sitzt im Körperraum des Blobs (Vorbild HatBuilder)."""
    p = Model("Visor")
    y, r = 1.045, 0.300
    p.turned([(-0.030, r + 0.012), (-0.030, r + 0.026), (0.030, r + 0.012), (0.030, r - 0.004)], "casino_green", (0, y, 0), "y", 28)
    n = 10
    inner = [(r * 1.04 * math.sin(a), -r * 1.04 * math.cos(a)) for a in (math.radians(-78 + 156 * k / n) for k in range(n + 1))]
    outer = [(r * 1.10 * math.sin(a), -r * 1.02 * math.cos(a) - 0.20 * math.cos(a) ** 0.6 if math.cos(a) > 0 else -r * math.cos(a)) for a in (math.radians(-78 + 156 * k / n) for k in range(n + 1))]
    bm = bmesh.new()
    rows = []
    for off in (0.010, -0.004):
        rows.append(([bm.verts.new((a, y - 0.018 + off, b)) for a, b in inner], [bm.verts.new((a, y - 0.105 + off, b)) for a, b in outer]))
    (ti, to), (bi, bo) = rows
    for k in range(n):
        bm.faces.new((ti[k], ti[k + 1], to[k + 1], to[k]))
        bm.faces.new((bi[k], bo[k], bo[k + 1], bi[k + 1]))
        bm.faces.new((to[k], to[k + 1], bo[k + 1], bo[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "casino_visor")
    p.build(50)


def bow_tie():
    p = Model("BowTie")
    with p.on("-z", (0, 0, 0)) as q:
        for s in (-1, 1):
            q.plate([(s * 0.012, 0.018), (s * 0.095, 0.052), (s * 0.108, 0.030), (s * 0.108, -0.030), (s * 0.095, -0.052), (s * 0.012, -0.018)][::-s], "casino_red", 0.0, 0.030, r=0.008, seg=2)
        q.box((0, 0, 0.018), (0.036, 0.042, 0.042), "casino_carpet", 0.010, seg=1)
    p.build()
