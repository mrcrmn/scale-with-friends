"""Transportkiste auf Palette für alle KI-Racks. Boden, vier Wände, Deckel und Gurte sind eigene Knoten:
Die Wände klappen um ihre Unterkante nach außen, der Deckel dreht um seine Mitte."""

import math

from mathutils import Matrix, Vector

import swf_lib as lib
from airack_parts import LIFT, Model, ccw, circle, clip, move, rect, rounded

ID = "airack_crate"
HX, HZ = 0.786, 0.722                                                            # halbe Außenmaße
FLOOR, WALL, LID = 0.140, 2.580, 0.052                                           # Standfläche, Wandhöhe, Deckeldicke
PLANK, BATTEN = 0.022, 0.028
FACE = PLANK + BATTEN
STRAP = 0.600
WOODS = ("wood", "wood", "timber", "wood", "timber", "wood", "wood", "timber", "wood")


# --- Zeichen: x-y-Ebene, erhaben ab z --------------------------------------------------------------

def arrow(p, x, y, w, h, mat, z, t=0.005):
    p.tile([(x - w * 0.21, y), (x + w * 0.21, y), (x + w * 0.21, y + h * 0.52), (x + w * 0.5, y + h * 0.52), (x, y + h), (x - w * 0.5, y + h * 0.52), (x - w * 0.21, y + h * 0.52)],
           mat, z, z + t, 0.0015)


def glass(p, x, y, s, mat, z, t=0.005):
    """Weinglas mit Sprung: Vorsicht, zerbrechlich."""
    p.tile([(x - 0.30 * s, y + 0.50 * s), (x - 0.27 * s, y + 0.12 * s), (x - 0.15 * s, y - 0.06 * s), (x + 0.15 * s, y - 0.06 * s), (x + 0.27 * s, y + 0.12 * s), (x + 0.30 * s, y + 0.50 * s),
            (x + 0.13 * s, y + 0.50 * s), (x + 0.02 * s, y + 0.34 * s), (x + 0.12 * s, y + 0.26 * s), (x - 0.03 * s, y + 0.10 * s), (x - 0.10 * s, y + 0.30 * s), (x - 0.02 * s, y + 0.38 * s), (x - 0.05 * s, y + 0.50 * s)],
           mat, z, z + t, 0.0)
    p.tile(rect(x, y - 0.23 * s, 0.09 * s, 0.34 * s), mat, z, z + t, 0.0)
    p.tile(rounded(rect(x, y - 0.44 * s, 0.50 * s, 0.10 * s), 0.03 * s, 2), mat, z, z + t, 0.0)


def umbrella(p, x, y, s, mat, z, t=0.005):
    top = [(x + 0.48 * s * math.cos(math.pi * k / 12), y + 0.02 * s + 0.44 * s * math.sin(math.pi * k / 12)) for k in range(13)]
    low = [(x - 0.32 * s, y + 0.10 * s), (x - 0.16 * s, y + 0.02 * s), (x, y + 0.10 * s), (x + 0.16 * s, y + 0.02 * s), (x + 0.32 * s, y + 0.10 * s)]
    p.tile(top + low, mat, z, z + t, 0.0)
    p.tile(rect(x, y - 0.16 * s, 0.07 * s, 0.46 * s), mat, z, z + t, 0.0)
    p.tile([(x - 0.035 * s, y - 0.39 * s), (x - 0.035 * s, y - 0.44 * s), (x + 0.03 * s, y - 0.50 * s), (x + 0.14 * s, y - 0.50 * s), (x + 0.21 * s, y - 0.44 * s), (x + 0.21 * s, y - 0.36 * s),
            (x + 0.14 * s, y - 0.36 * s), (x + 0.14 * s, y - 0.42 * s), (x + 0.04 * s, y - 0.42 * s), (x + 0.035 * s, y - 0.39 * s)], mat, z, z + t, 0.0)


def chip(p, x, y, s, mat, z, t=0.005):
    p.frame(rounded(rect(x, y, 0.66 * s, 0.66 * s), 0.08 * s, 2), rounded(rect(x, y, 0.48 * s, 0.48 * s), 0.05 * s, 2), mat, z, z + t, 0.0015, 1)
    p.tile(rounded(rect(x, y, 0.28 * s, 0.28 * s), 0.04 * s, 2), mat, z, z + t, 0.0)
    for k in (-1, 0, 1):
        for sx, sy, w, h in ((k * 0.2, 0.42, 0.08, 0.13), (k * 0.2, -0.42, 0.08, 0.13), (0.42, k * 0.2, 0.13, 0.08), (-0.42, k * 0.2, 0.13, 0.08)):
            p.tile(rect(x + sx * s, y + sy * s, w * s, h * s), mat, z, z + t, 0.0)


def tilt_watch(p, x, y, z):
    """Kippanzeiger: Kapsel mit Kugelbahn; rot heißt, jemand hat den Karton doch gelegt."""
    p.tile(rounded(rect(x, y, 0.300, 0.250), 0.030, 3), "ai_tomato", z, z + 0.008, 0.003)
    p.tile(rounded(rect(x, y - 0.016, 0.268, 0.186), 0.018, 3), "ai_enamel", z + 0.008, z + 0.0125, 0.0)
    p.words("TILT WATCH", 0.034, 0.004, "ai_enamel", move(x, y + 0.1015, z + 0.008), res=1)
    with p.placed(move(x, y - 0.002, z + 0.0125)) as q:
        q.turned([(0.0, 0.062), (0.010, 0.062), (0.014, 0.057), (0.014, 0.048), (0.005, 0.046), (0.005, 0.0)], "ink", seg=20)
        q.stud(0, -0.024, 0.017, "signal_red", 0.005, 0.010, 10)
        for a in (-0.9, 0.9):
            q.tile([(0.036 * math.sin(a) + dx, 0.036 * math.cos(a) + dy) for dx, dy in ((-0.006, -0.006), (0.006, -0.006), (0.006, 0.006), (-0.006, 0.006))], "ai_enamel", 0.005, 0.0095, 0.0)
    p.label("RED = IT WAS GREG", 0.0225, "ink", move(x, y - 0.0895), z + 0.0125)


def team_lift(p, x, y, z):
    """Aufkleber: Zwei Blobs tragen eine Kiste."""
    p.tile(rounded(rect(x, y, 0.420, 0.280), 0.030, 3), "ai_honey", z, z + 0.006, 0.002)
    p.flat(rounded(rect(x, y, 0.396, 0.256), 0.020, 3), "ai_enamel", z + 0.006)
    z += 0.006 + LIFT
    egg = lambda cx, cy, w, h: [(cx + w * math.cos(a) * (1 - 0.16 * math.sin(a)), cy + h * math.sin(a)) for a in (math.tau * k / 18 for k in range(18))]
    for s, up in ((-1, 0.0), (1, 0.010)):
        cx = x + s * 0.135
        p.flat(egg(cx, y + 0.020 + up, 0.046, 0.064), "ink", z)
        p.flat(ccw([(cx - s * 0.030, y + 0.022 + up), (x + s * 0.050, y + 0.002), (x + s * 0.050, y - 0.012), (cx - s * 0.030, y + 0.004 + up)]), "ink", z - 0.0005)
        for f in (-1, 1):
            p.flat(egg(cx - s * 0.010 + f * 0.013, y + 0.044 + up, 0.0062, 0.0090), "ai_enamel", z + LIFT)
            p.flat(egg(cx + f * 0.018, y - 0.046 + up * 0.5, 0.017, 0.010), "ink", z)
    p.flat(rect(x, y + 0.030, 0.118, 0.090), "ai_tomato", z + LIFT)
    p.flat(rect(x, y + 0.030, 0.118, 0.010), "ai_enamel", z + 2 * LIFT)
    p.label("TEAM LIFT. BLAME SHARED.", 0.0245, "ink", move(x, y - 0.092), z)


# --- Bretter ---------------------------------------------------------------------------------------

def planks(p, w, h, n, shift=0):
    step = h / n
    p.box((0, h / 2, PLANK / 2), (w - 0.012, h - 0.012, 0.008), "home_timber", 0.0)   # Kern: Durch die Fugen scheint kein Licht
    for k in range(n):
        p.box((0, step * (k + 0.5), PLANK / 2), (w, step - 0.005, PLANK), WOODS[(k + shift) % len(WOODS)], 0.004, seg=1)


def batten(p, poly, nails=()):
    p.tile(poly, "home_timber", PLANK - 0.002, FACE, 0.005)
    for x, y in nails:
        p.stud(x, y, 0.0085, "steel", FACE, 0.003, 6)


def skeleton(p, w, h, rails, braces=(), bw=0.110):
    """Außenrahmen aus Latten; rails: Höhen der Querlatten, braces: Felder mit Diagonale (y0, y1, Richtung)."""
    e = w / 2 - bw / 2
    for s in (-1, 1):
        batten(p, rect(s * e, h / 2, bw, h - 0.004), [(s * e + d, y) for y in (0.32 * h, 0.68 * h) for d in (-0.028, 0.028)])
    inner = w - 2 * bw - 0.006
    for y in rails:
        batten(p, rect(0, y, inner, bw), [(s * (inner / 2 - 0.035), y + d) for s in (-1, 1) for d in (-0.030, 0.030)])
    for y0, y1, way in braces:
        window = [(-inner / 2, y0 + 0.003), (inner / 2, y0 + 0.003), (inner / 2, y1 - 0.003), (-inner / 2, y1 - 0.003)]
        a, b = Vector((-inner / 2 * way, y0)), Vector((inner / 2 * way, y1))
        d = (b - a).normalized()
        n = Vector((-d.y, d.x)) * bw * 0.44
        far = d * 0.3
        batten(p, clip([tuple(v) for v in (a - far - n, b + far - n, b + far + n, a - far + n)], window))
    for sx in (-1, 1):                                                             # Eckbleche
        for y in (0.062, h - 0.062):
            p.tile(rounded(rect(sx * (w / 2 - 0.056), y, 0.096, 0.108), 0.014, 2), "steel", FACE, FACE + 0.0035, 0.0)
            for dx, dy in ((-0.028, -0.030), (0.028, 0.030)):
                p.stud(sx * (w / 2 - 0.056) + dx, y + dy, 0.0085, "ink", FACE + 0.0035, 0.003, 6)


def board(p, x, y, w, h, mat="ai_enamel"):
    p.tile(rounded(rect(x, y, w, h), 0.030, 3), mat, PLANK - 0.002, PLANK + 0.010, 0.003)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.stud(x + sx * (w / 2 - 0.030), y + sy * (h / 2 - 0.030), 0.009, "steel", PLANK + 0.010, 0.003, 6)
    return PLANK + 0.010


# --- Teile -----------------------------------------------------------------------------------------

def base():
    p = Model(ID + "_base")
    for x in (-0.710, 0.0, 0.710):
        p.box((x, 0.011, 0), (0.145, 0.022, 1.440), "home_timber", 0.004, seg=1)
        p.box((x, 0.107, 0), (0.145, 0.022, 1.440), "timber", 0.004, seg=1)
        for z in (-0.640, 0.0, 0.640):
            p.box((x, 0.059, z), (0.140, 0.076, 0.140), "timber", 0.006, seg=1)
    for k in range(7):
        p.box((0, 0.129, -0.6215 + 0.2071 * k), (1.572, 0.022, 0.199), WOODS[(k + 1) % 9], 0.004, seg=1)
    for face, z in (("+z", 0.710), ("-z", -0.710)):                                # Pfeile für die Gabelstapler
        with p.on(face, (0, 0, z)) as q:
            q.label("FORK YES", 0.030, "ai_enamel", move(0, 0.059), 0.0, bold=0.02)
    ob = p.build()
    ob["floor"] = FLOOR


def front():
    p = Model(ID + "_front", origin=(0, FLOOR, HZ), parent=ID + "_base")
    w = 2 * HX
    with p.on("+z", (0, FLOOR, HZ - FACE)) as q:
        planks(q, w, WALL, 9)
        skeleton(q, w, WALL, (0.055, 1.030, WALL - 0.055))
        z = board(q, 0, 1.785, 1.080, 1.240)
        q.words("THIS SIDE UP", 0.158, 0.005, "ink", move(0, 2.275, z), 0.02, res=1)
        for x in (-0.235, 0.235):
            arrow(q, x, 1.690, 0.330, 0.470, "ai_tomato", z)
        q.tile(rect(0, 1.632, 0.860, 0.040), "ai_tomato", z, z + 0.005, 0.0015)
        for x, icon in ((-0.330, glass), (0.0, umbrella), (0.330, chip)):
            q.frame(rounded(rect(x, 1.390, 0.270, 0.290), 0.030, 3), rounded(rect(x, 1.390, 0.248, 0.268), 0.020, 3), "ink", z, z + 0.005, 0.0015, 1)
            icon(q, x, 1.390, 0.215, "ink", z)
        q.words("HANDLE", 0.170, 0.004, "ink", move(-0.215, 0.7167, PLANK), 0.02, res=1)
        q.words("WITH HYPE", 0.142, 0.004, "ink", move(-0.215, 0.4300, PLANK), 0.02, res=1)
        tilt_watch(q, 0.385, 0.560, PLANK - 0.001)
    p.build()


def back():
    p = Model(ID + "_back", origin=(0, FLOOR, -HZ), parent=ID + "_base")
    w = 2 * HX
    with p.on("-z", (0, FLOOR, FACE - HZ)) as q:
        planks(q, w, WALL, 9, 3)
        skeleton(q, w, WALL, (0.055, 1.030, WALL - 0.055), ((0.110, 0.975, 1),))
        z = board(q, 0, 1.800, 1.080, 0.760, "ai_honey")
        q.words("CONTENTS:", 0.092, 0.005, "ink", move(0.150, 2.060, z), 0.02, res=1)
        q.words("1x BUBBLE", 0.120, 0.005, "ink", move(0.150, 1.890, z), 0.02, res=1)
        q.words("DO NOT POP", 0.092, 0.005, "ai_tomato", move(0.150, 1.720, z), 0.02, res=1)
        q.label("(ALSO: SOME COMPUTERS)", 0.046, "ink", move(0.150, 1.570), z)
        q.frame(circle(-0.340, 1.830, 0.125, 24), circle(-0.340, 1.830, 0.108, 24), "ink", z, z + 0.005, 0.0015, 1)
        q.tile([(-0.340 + r * math.cos(a), 1.830 + r * math.sin(a)) for r, a in ((0.088, 1.75), (0.088, 2.15), (0.088, 2.55), (0.064, 2.45), (0.066, 2.10), (0.064, 1.85))], "ink", z, z + 0.005, 0.0)
    p.build()


def side(name, sx, shift, way):
    p = Model(ID + "_" + name, origin=(sx * HX, FLOOR, 0), parent=ID + "_base")
    w = 2 * (HZ - FACE) - 0.004
    with p.on("+x" if sx > 0 else "-x", (sx * (HX - FACE), FLOOR, 0)) as q:
        planks(q, w, WALL, 9, shift)
        skeleton(q, w, WALL, (0.055, 1.030, WALL - 0.055), ((0.110, 0.975, way),))
        team_lift(q, -way * 0.300, 0.745, PLANK - 0.001)
        for x in (-0.180, 0.180):
            arrow(q, x, 1.750, 0.270, 0.520, "ink", PLANK - 0.001)
        q.tile(rect(0, 1.690, 0.680, 0.036), "ink", PLANK - 0.001, PLANK + 0.004, 0.0015)
        q.words(*(("1.4 TONS", 0.150) if sx > 0 else ("TURNKEY", 0.160)), 0.004, "ink", move(0, 1.4333, PLANK), 0.02, res=1)
        q.words("KEY NOT INCLUDED" if sx < 0 else "OF PURE HOPE", 0.074 if sx < 0 else 0.098, 0.004, "ink", move(0, 1.2300, PLANK), 0.02, res=1)
    p.build()


def lid():
    y = FLOOR + WALL
    p = Model(ID + "_top", origin=(0, y + LID / 2, 0), parent=ID + "_base")
    with p.on("+y", (0, y, 0)) as q:
        for k in range(6):
            q.box((0, (k - 2.5) * HZ / 3, PLANK / 2), (2 * HX + 0.008, HZ / 3 - 0.005, PLANK), WOODS[(k + 5) % 9], 0.004, seg=1)
        for x in (-STRAP, 0.0, STRAP):
            batten(q, rect(x, 0, 0.110, 2 * HZ - 0.02), [(x + d, v) for v in (-0.660, -0.240, 0.240, 0.660) for d in (-0.034, 0.034)])
        q.words("NOT A", 0.120, 0.004, "ink", move(-0.310, HZ / 6, PLANK), 0.02, res=1)
        q.words("STAGE", 0.120, 0.004, "ink", move(-0.310, -HZ / 6, PLANK), 0.02, res=1)
        q.words("SERIES A", 0.092, 0.004, "ai_tomato", move(0.310, HZ / 6, PLANK), 0.02, res=1)
        q.words("INSIDE", 0.092, 0.004, "ai_tomato", move(0.310, -HZ / 6, PLANK), 0.02, res=1)
    p.build()


def straps():
    p = Model(ID + "_straps", parent=ID + "_base")
    top, z = FLOOR + WALL + LID - 0.002 + 0.0045, HZ + 0.0085
    for x in (-STRAP, STRAP):
        half = [(0, 0.114, z - 0.040), (0, 0.114, z - 0.016), (0, 0.118, z - 0.004), (0, 0.130, z), (0, top - 0.018, z), (0, top - 0.004, z - 0.005), (0, top, z - 0.020)]
        with p.placed(Matrix.Translation((x, 0, 0))) as q:
            lib.ribbon(q, half + [(a, b, -c) for a, b, c in reversed(half)], 0.052, 0.005, "ind_orange")
            lib.ribbon(q, [(0, 0.114, 0.040 - z), (0, 0.114, z - 0.040)], 0.052, 0.005, "ind_orange")   # unter dem Deck hindurch
            for y in (0.44, 0.52, 2.30, 2.38):                                     # Webstreifen
                q.tile(rect(0, y, 0.045, 0.012), "ink", z + 0.002, z + 0.0055, 0.0)
            # Ratsche
            q.box((0, 1.230, z + 0.0065), (0.074, 0.150, 0.010), "steel", 0.003, seg=1)
            q.cyl((0, 1.266, z + 0.0115), 0.0075, 0.084, "ink", "x", seg=10, r=0.002)
            for s in (-1, 1):
                q.box((s * 0.034, 1.236, z + 0.0100), (0.006, 0.124, 0.009), "steel", 0.0, seg=1)
            q.box((0, 1.183, z + 0.0125), (0.080, 0.030, 0.012), "ink", 0.004, seg=1)
    p.build()


def build():
    base()
    front()
    back()
    side("left", -1, 1, 1)
    side("right", 1, 4, -1)
    lid()
    straps()


SHOTS = [("seite", (3.4, 1.1, 0.6), (0.7, 0.95, 0.0), 40), ("front", (0, 1.45, 6.2), (0, 1.38, 0), 40), ("schraeg", (3.1, 2.0, 4.8), (0, 1.36, 0), 40), ("hinten", (-3.0, 2.2, -4.8), (0, 1.36, 0), 40),
         ("nah", (0.75, 1.35, 2.3), (0.15, 0.95, 0.6), 38), ("oben", (1.6, 4.4, 2.6), (0.0, 2.4, 0.0), 40), ("unten", (1.4, 0.55, 2.2), (0.45, 0.35, 0.5), 38)]
