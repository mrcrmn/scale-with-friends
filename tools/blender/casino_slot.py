"""Spielautomat für das Casino (build_casino.py): Gehäuse, Walzen, Hebel, Knopf, Lampen, Anzeige.

Ursprung am Boden in der Mitte, Vorderseite nach -Z. Wer davorsteht, hat links +X und rechts -X.
Die beweglichen Teile hängen am Modell „SlotMachine“ und drehen sich um ihren eigenen Ursprung:

- Reel0 bis Reel2 (links nach rechts): zehnseitige Trommeln, je Fach eine Fläche mit einem Bild aus
  REEL. Fach 0 zeigt ohne Drehung nach vorn, die weiteren folgen nach oben. Bei einer Drehung um
  -fach * 36° um X liegt „fach“ also auf der Gewinnlinie (casino/slot_machine_visual.gd).
- Lever dreht um X (negativ: zum Spieler), Button drückt sich entlang seiner Y-Achse ein,
  Lamp dreht um Y, Bulbs leuchten über einen Shader, Screen trägt im Spiel den Text.
"""

import math

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from swf_lib import X, Y, Z, cut
from tech_parts import Model, block, circle, rect, slab, soften

NAME = "SlotMachine"
FRONT = -0.17                 # Vorderseite des Oberteils (z)
LINE_Y = 1.21                 # Höhe der Gewinnlinie
SLOTS = 10
APOTHEM = 0.195               # Achse bis Mitte einer Fläche
FACET = 2 * APOTHEM * math.tan(math.pi / SLOTS)
REEL_W, REEL_PITCH = 0.170, 0.179
AXIS_Z = FRONT + 0.022 + APOTHEM
WINDOW = (0.542, 0.250)
REEL = ["unicorn", "fan", "gpu", "coffee", "fan", "server", "gpu", "fan", "coffee", "server"]


def machine():
    p = Model(NAME)
    cabinet(p)
    face(p)
    desk(p)
    belly(p)
    header(p)
    p.build()["labels"] = [SIGN[0], SIGN[1], SIGN[2] + 0.009, math.pi, 0.545]      # Name: x, y, z, Drehung, Breite
    line()
    for i in range(3):
        reel(i)
    lever()
    button()
    lamp()
    bulbs()
    screen()


# --- Gehäuse --------------------------------------------------------------------------------------

SIDE = [(0.335, 0.055), (0.335, 1.46), (FRONT, 1.46), (FRONT, 0.915), (-0.335, 0.800), (-0.335, 0.715), (-0.255, 0.635), (-0.255, 0.055)]


def cabinet(p):
    body = slab(SIDE, "tint", Z, Y, X, -0.33, 0.33, [0.06, 0.03, 0.03, 0.022, 0.030, 0.030, 0.03, 0.02], 4)
    soften(body, 0.014, 2)                                                     # vor den Ausschnitten: die sind flacher als die Rundung
    # Schwarzes Frontfeld, dahinter der Schacht für die Walzen
    cut(body, slab(rect(0, 1.176, 0.596, 0.462), "ink", X, Y, Z, FRONT - 0.05, FRONT + 0.004, 0.030, 4), "DIFFERENCE")
    cut(body, slab(rect(0, LINE_Y, *WINDOW), "ink", X, Y, Z, FRONT - 0.05, FRONT + 0.05, 0.022, 3), "DIFFERENCE")
    cut(body, block((0.556, 0.430, 0.440), "ink", (0, LINE_Y, FRONT + 0.018 + 0.220), 0.0), "DIFFERENCE")
    p.skin([body])
    p.box((0, 0.030, 0.045), (0.610, 0.060, 0.560), "ink", 0.012, seg=1)       # Sockel
    # Chromleisten an beiden Vorderkanten, vom Boden bis unter das Kopfschild
    path = [(-0.262, 0.070), (-0.262, 0.600), (-0.268, 0.632), (-0.338, 0.703), (-0.345, 0.728), (-0.345, 0.790),
            (-0.333, 0.814), (-0.196, 0.910), (-0.180, 0.934), (-0.180, 1.430)]
    for s in (-1, 1):
        p.tube([(s * 0.318, y, z) for z, y in path], 0.0115, "casino_chrome", seg=6)
    for y in (0.42, 0.50, 0.58):                                               # Lüftungsschlitze links
        p.box((0.3305, y, 0.12), (0.004, 0.014, 0.26), "ink", 0.0)


def frame(q, w, h, r, thick, mat, seg=6, z=0.0, corner=3):
    """Rundes Profil um ein gerundetes Rechteck."""
    pts = tech.rounded(rect(0, 0, w, h), r, corner)
    top = [i for i, (x, y) in enumerate(pts) if abs(y - h / 2) < 1e-5]
    left = min(top, key=lambda i: pts[i][0])
    pts = pts[left:] + pts[:left]                                              # links oben beginnen, gegen den Uhrzeigersinn
    q.tube([(0, h / 2, z)] + [(x, y, z) for x, y in pts] + [(0, h / 2, z)], thick, mat, seg)


def face(p):
    """Rahmen, Stege und Gewinnlinie vor den Walzen, Rahmen der Anzeige."""
    with p.on("-z", (0, LINE_Y, FRONT)) as q:
        frame(q, WINDOW[0] + 0.012, WINDOW[1] + 0.012, 0.026, 0.0100, "casino_chrome", 6, 0.001)
        for s in (-1, 1):
            q.box((s * REEL_PITCH / 2, 0, -0.004), (0.0075, WINDOW[1], 0.012), "casino_chrome", 0.003, seg=1)
    with p.on("-z", (0, 1.004, FRONT + 0.004)) as q:
        frame(q, 0.476, 0.094, 0.018, 0.0060, "casino_chrome", 5, 0.0)


def line():
    """Gewinnlinie mit Pfeilen, eigenes Teil: blinkt bei Gewinn."""
    at = (0, LINE_Y, FRONT)
    p = Model("Line", origin=at, parent=NAME)
    with p.on("-z", at) as q:
        for s in (-1, 1):
            x = s * (WINDOW[0] / 2 + 0.004)
            q.plate([(x + s * 0.020, 0.019), (x - s * 0.016, 0.0), (x + s * 0.020, -0.019)], "rear", 0.006, 0.0145)
        q.box((0, 0, 0.0035), (WINDOW[0], 0.0036, 0.0020), "rear", 0.0)
    p.build()


def desk_plane():
    """Ebene des Bedienpults: x nach rechts, y vom Spieler weg, z aus dem Pult heraus."""
    a, b = Vector((0, 0.814, -0.333)), Vector((0, 0.910, -0.196))
    up = (b - a).normalized()
    right = Vector((-1, 0, 0))
    m = Matrix((right, up, right.cross(up))).transposed().to_4x4()
    m.translation = (a + b) * 0.5
    return m


BUTTON_AT = (0.205, 0.0)


def desk(p):
    with p.placed(desk_plane()) as q:
        q.plate(rect(0, 0, 0.586, 0.142), "ink", -0.006, 0.0045, r=0.022, seg=3)
        q.turned([(0.0, 0.050), (0.0, 0.066), (0.010, 0.064), (0.014, 0.058), (0.014, 0.050)], "casino_chrome", (*BUTTON_AT, 0.003), "z", 24)
        for k, mat in enumerate(("casino_yellow", "casino_blue", "casino_paper")):   # Einsatzknöpfe mit 1, 2, 3 Punkten
            x = -0.045 - (2 - k) * 0.088
            q.box((x, 0, 0.009), (0.076, 0.066, 0.012), "casino_chrome", 0.004, seg=1)
            q.box((x, 0, 0.017), (0.062, 0.052, 0.012), mat, 0.005, seg=1)
            for i in range(k + 1):
                q.quads([(x + (i - k / 2) * 0.016, 0, 0.0090, 0.0090)], "ink", 0.0236)
        q.box((0.092, 0, 0.0062), (0.042, 0.088, 0.006), "casino_chrome", 0.0025, seg=1)      # Geldscheinschlitz
        q.box((0.092, 0, 0.0092), (0.010, 0.066, 0.002), "ink", 0.0)


def belly(p):
    """Leuchtfeld mit Glücksmünze, darunter die Münzschale."""
    with p.on("-z", (0, 0.452, -0.255)) as q:
        q.plate(rect(0, 0, 0.520, 0.258), "casino_chrome", -0.004, 0.0060, r=0.030, seg=3)
        q.plate(rect(0, 0, 0.496, 0.234), "casino_sign", 0.0, 0.0085, r=0.022, seg=3)
        with q.placed(Matrix.Translation((0, 0, 0.0085))) as c:
            token(c, 0.098, 0.010, seg=20)
            for s in (-1, 1):                                                  # Strahlen
                for k in range(3):
                    a = math.radians(-24 + k * 24)
                    r0, r1 = 0.118, 0.205 if k == 1 else 0.190
                    u, v = Vector((s * math.cos(a), math.sin(a))), Vector((-math.sin(a), s * math.cos(a)))
                    c.ink([tuple(u * r0 + v * 0.007), tuple(u * r1 + v * 0.016), tuple(u * r1 - v * 0.016), tuple(u * r0 - v * 0.007)][::s], "casino_paper", 1)
    # Münzschale: Wanne mit dicker Lippe
    tray = slab([(-0.250, 0.262), (-0.250, 0.140), (-0.312, 0.140), (-0.345, 0.176), (-0.345, 0.246), (-0.322, 0.246)][::-1],
                "casino_chrome", Z, Y, X, -0.225, 0.225, [0.0, 0.010, 0.012, 0.03, 0.024, 0.0], 3)
    cut(tray, slab([(-0.240, 0.320), (-0.240, 0.172), (-0.306, 0.172), (-0.324, 0.192), (-0.324, 0.320)], "ink", Z, Y, X, -0.207, 0.207, 0.008, 2), "DIFFERENCE")
    soften(tray, 0.005, 1)
    p.skin([tray])
    with p.on("-z", (0, 0.300, -0.2545)) as q:                                 # Auswurf
        q.plate(rect(0, 0, 0.150, 0.038), "casino_chrome", -0.004, 0.010, r=0.014, seg=3)
        q.plate(rect(0, -0.001, 0.126, 0.020), "ink", 0.0, 0.0106, r=0.009, seg=2)
    for x, z, a in ((-0.12, -0.272, 0.5), (-0.075, -0.290, 1.3), (0.10, -0.280, 2.2)):   # ein paar vergessene Münzen
        p.cyl((x, 0.178, z), 0.0175, 0.006, "casino_gold", "y", seg=9, r=0.0, rot=(0.14, a, 0.1))


def token(q, r, h, seg=28, mat="casino_gold", leaf="casino_green", both=False):
    """Glücksmünze: Rand mit Kerben wie ein Jeton, innen ein Kleeblatt, dessen Stiel als Leiterbahn endet."""
    q.turned([(0.0, 0.0), (0.0, r), (h * 0.75, r), (h, r * 0.96), (h, r * 0.80), (h * 0.7, r * 0.77), (h * 0.7, 0.0)], mat, (0, 0, 0), "z", seg)
    clover(q, r * 0.68, h * 0.7, leaf)


def clover(q, s, z, mat):
    """Vierblättriges Kleeblatt, Radius s, flach auf der Höhe z."""
    heart = [(0.0, 0.06), (0.30, 0.36), (0.44, 0.62), (0.40, 0.84), (0.22, 0.94), (0.0, 0.80), (-0.22, 0.94), (-0.40, 0.84), (-0.44, 0.62), (-0.30, 0.36)]
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        q.plate([(s * (x * math.cos(a) - y * math.sin(a)), s * (x * math.sin(a) + y * math.cos(a))) for x, y in heart], mat, z - 0.001, z + s * 0.045)
    q.plate([(-0.035 * s, -0.10 * s), (0.035 * s, -0.10 * s), (0.035 * s, -0.86 * s), (0.20 * s, -1.02 * s), (0.15 * s, -1.08 * s), (-0.035 * s, -0.90 * s)][::-1],
            mat, z - 0.001, z + s * 0.030)


# --- Kopfschild -----------------------------------------------------------------------------------

SIGN = (0.0, 1.538, -0.262)
SIGN_SIZE = (0.700, 0.222)


def header(p):
    w, h = SIGN_SIZE
    body = block((w + 0.02, h + 0.02, 0.370), "tint_dark", (0, SIGN[1], SIGN[2] + 0.185), 0.055, 3)
    cut(body, slab(rect(0, SIGN[1], w - 0.110, h - 0.100), "casino_sign", X, Y, Z, SIGN[2] - 0.02, SIGN[2] + 0.012, 0.030, 4), "DIFFERENCE")
    soften(body, 0.004, 1)
    p.skin([body])
    with p.on("-z", SIGN) as q:
        frame(q, w - 0.104, h - 0.094, 0.033, 0.0055, "casino_gold", 5, 0.0)
    p.cyl((0, SIGN[1] + h / 2 + 0.015, -0.080), 0.066, 0.018, "casino_chrome", "y", seg=16, r=0.004)


def number(ob, centers):
    """Nummer der nächsten Birne nach UV.x schreiben, damit der Shader sie einzeln schalten kann."""
    uv = ob.data.uv_layers.new(name="UVMap")
    spots = [lib.G2B.to_3x3() @ Vector(c) for c in centers]
    for i, loop in enumerate(ob.data.loops):
        co = ob.data.vertices[loop.vertex_index].co
        uv.data[i].uv = (min(range(len(spots)), key=lambda k: (spots[k] - co).length_squared), 0.0)


def bulbs():
    """Lampenkranz um das Kopfschild; die Laufrichtung macht der Shader aus dem Winkel um die Mitte."""
    p = Model("Bulbs", origin=SIGN, parent=NAME)
    w, h = SIGN_SIZE[0] - 0.050, SIGN_SIZE[1] - 0.042
    loop = tech.rounded(rect(0, 0, w, h), 0.05, 8)
    pts = [Vector(v) for v in loop + loop[:1]]
    total = sum((b - a).length for a, b in zip(pts, pts[1:]))
    n = 24
    centers = []
    with p.on("-z", SIGN) as q:
        for i in range(n):
            left = total * i / n
            for a, b in zip(pts, pts[1:]):
                d = (b - a).length
                if left <= d:
                    at = a + (b - a) * (left / d)
                    break
                left -= d
            centers.append((-at.x, at.y, 0.0))
            q.turned([(0.0, 0.0108), (0.006, 0.0090), (0.0110, 0.0)], "casino_bulb", (at.x, at.y, 0), "z", 7)
    number(p.build(60), centers)


def lamp():
    """Rundumleuchte: Kuppel mit einem Spiegel, der beim Drehen einmal je Umlauf aufblitzt."""
    at = (0, 1.671, -0.080)
    p = Model("Lamp", origin=at, parent=NAME)
    p.turned([(0.0, 0.0), (0.0, 0.052), (0.044, 0.050), (0.070, 0.036), (0.082, 0.014), (0.083, 0.0)], "casino_beacon", at, "y", 16)
    with p.on("-z", at) as q:
        q.plate([(-0.030, 0.008), (0.030, 0.008), (0.026, 0.050), (0.012, 0.064), (-0.012, 0.064), (-0.026, 0.050)], "casino_flash", 0.0375, 0.0520)
    p.build(40)


def screen():
    at = (0, 1.004, FRONT + 0.001)
    p = Model("Screen", origin=at, parent=NAME)
    with p.on("-z", at) as q:
        q.plate(rect(0, 0, 0.470, 0.088), "casino_screen", -0.004, 0.0, r=0.015, seg=2)
    p.build()


def button():
    m = desk_plane()
    at = m @ Vector((*BUTTON_AT, 0.004))
    slope = math.atan2(0.096, 0.137)                                          # Neigung des Pults
    p = Model("Button", origin=at, rot=(-slope, 0, 0), parent=NAME)
    with p.placed(m @ Matrix.Translation((*BUTTON_AT, 0.004))) as q:
        q.turned([(0.0, 0.0), (0.0, 0.0485), (0.020, 0.0480), (0.026, 0.044), (0.030, 0.034), (0.031, 0.0)], "casino_button", (0, 0, 0), "z", 24)
        with q.placed(Matrix.Translation((0, 0, 0.0312))) as i:                # Pfeil im Kreis: noch einmal drehen
            arc = [math.radians(60 + 270 * k / 12) for k in range(13)]
            i.ink([(0.026 * math.cos(a), 0.026 * math.sin(a)) for a in arc] + [(0.0185 * math.cos(a), 0.0185 * math.sin(a)) for a in reversed(arc)], "white")
            a = math.radians(330)
            i.ink([(0.0095 * math.cos(a) + dx, 0.0095 * math.sin(a) + dy) for dx, dy in ((0.004, 0.012), (0.023, 0.010), (0.013, -0.003 + 0.030))], "white")
    p.build()


LEVER_AT = (-0.334, 0.985, 0.0)


def lever():
    x, y, z = LEVER_AT
    p = Model("Lever", origin=LEVER_AT, parent=NAME)
    p.turned([(0.0, 0.0), (0.0, 0.058), (-0.020, 0.056), (-0.030, 0.046), (-0.032, 0.0)], "casino_chrome", LEVER_AT, "x", 16)
    p.turned([(-0.030, 0.0), (-0.030, 0.026), (-0.052, 0.024), (-0.055, 0.018), (-0.055, 0.0)], "casino_gold", LEVER_AT, "x", 12)
    top = (x - 0.042, y + 0.375, z - 0.030)
    p.rod((x - 0.042, y, z), top, 0.0125, "casino_chrome", seg=10, r=0.0)
    p.turned([(-0.040, 0.0), (-0.038, 0.014), (-0.028, 0.030), (-0.010, 0.039), (0.010, 0.039), (0.028, 0.030), (0.038, 0.014), (0.040, 0.0)],
             "casino_red", top, "y", 14)
    p.build(50)


# --- Walzen ---------------------------------------------------------------------------------------

def reel(index):
    x = REEL_PITCH * (1 - index)
    at = (x, LINE_Y, AXIS_Z)
    p = Model("Reel%d" % index, origin=at, parent=NAME)
    r = APOTHEM / math.cos(math.pi / SLOTS)
    ring = [(r * math.cos(math.tau * (k + 0.5) / SLOTS), r * math.sin(math.tau * (k + 0.5) / SLOTS)) for k in range(SLOTS)]
    drum = slab([(-a, b) for a, b in ring], "casino_paper", Z, Y, X, -REEL_W / 2, REEL_W / 2)
    p.skin([drum])
    for v in p.bm.verts:
        v.co += Vector((x, LINE_Y, AXIS_Z))
    for f in p.bm.faces:                                                       # Stirnseiten dunkel
        if len(f.verts) == SLOTS:
            f.material_index = lib.MATS.index("dark")
    for k, name in enumerate(REEL):
        # Fach k liegt k * 36° über Fach 0; vom Fach aus gesehen bleibt „oben“ oben
        turn = Matrix.Translation(Vector(at)) @ Matrix.Rotation(math.tau * k / SLOTS, 4, "X") @ tech.face("-z", (0, 0, -APOTHEM))
        with p.placed(turn) as q:
            q.quads([(0, s * (FACET / 2 - 0.0014), REEL_W, 0.0028) for s in (-1, 1)], "dark", 0.0004)
            SYMBOLS[name](q)
    p.build()


def scaled(pts, s, dx=0.0, dy=0.0):
    return [(x * s + dx, y * s + dy) for x, y in pts]


T0, T1, T2 = 0.0024, 0.0030, 0.0036       # Höhe des Reliefs, darüber zwei Lagen Aufdruck


def relief(q, poly, mat, h, r=0.0, seg=1):
    """Erhabene Form auf der Walze: Oberseite und Rand, die unsichtbare Rückseite fehlt."""
    pts = lib.rounded(poly, r, seg)
    if lib.area(pts) < 0:
        pts.reverse()
    bm = bmesh.new()
    lo = [bm.verts.new((*p, 0.0)) for p in pts]
    hi = [bm.verts.new((*p, h)) for p in pts]
    bm.faces.new(hi)
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    q.merge(bm, mat)


def flat(q, polys, mat, z):
    """Flache Vielecke auf der Höhe z."""
    with q.placed(Matrix.Translation((0, 0, z - tech.PRINT))) as i:
        for poly in polys:
            i.ink(poly, mat)


def unicorn(q):
    s = 0.112
    mane = [(0.00, 0.40), (0.17, 0.42), (0.31, 0.31), (0.33, 0.17), (0.46, 0.07), (0.44, -0.10), (0.56, -0.22), (0.50, -0.39), (0.58, -0.50),
            (0.26, -0.50), (0.22, -0.25), (0.14, 0.0), (0.02, 0.18)]
    head = [(0.32, -0.50), (-0.10, -0.50), (-0.05, -0.20), (-0.15, -0.17), (-0.36, -0.27), (-0.50, -0.18), (-0.49, -0.02), (-0.17, 0.24), (-0.07, 0.29),
            (0.01, 0.46), (0.09, 0.26), (0.20, 0.10), (0.30, -0.18)]
    relief(q, scaled(mane, s), "casino_pink", T0 * 0.8)
    relief(q, scaled(head, s), "casino_violet", T0 * 1.4)
    relief(q, scaled([(-0.19, 0.23), (-0.06, 0.30), (-0.42, 0.62)], s), "casino_yellow", T0 * 1.2)
    top = T0 * 1.4 + 0.0006
    flat(q, [scaled(circle(-0.17, 0.05, 0.055, 8), s)], "ink", top)
    flat(q, [scaled(circle(-0.41, -0.10, 0.028, 6), s)], "ink", top)
    flat(q, [scaled(circle(-0.10, -0.08, 0.060, 8), s)], "casino_pink", top)
    flat(q, [scaled([(-0.06, 0.32), (0.09, 0.26), (0.02, 0.10), (-0.08, 0.17)], s)], "casino_pink", top)
    flat(q, [scaled([(-0.247, 0.335), (-0.135, 0.400), (-0.170, 0.430), (-0.275, 0.372)], s), scaled([(-0.310, 0.430), (-0.228, 0.480), (-0.262, 0.510), (-0.338, 0.470)], s)],
         "blink", T0 * 1.2 + 0.0006)


def fan(q):
    s = 0.112
    relief(q, rect(0, 0, s, s), "casino_blue", T0, r=s * 0.17, seg=2)
    flat(q, [circle(0, 0, s * 0.43, 16)], "ink", T1)
    flat(q, [scaled(b, 1.0) for b in tech.blades(s * 0.40, s * 0.09, 5, 0.75, 0, 0, 2)], "casino_sky", T2)
    q.cyl((0, 0, T2 + 0.0008), s * 0.13, 0.0030, "white", "z", seg=10, r=0.0)
    flat(q, [rect(x * s * 0.41, y * s * 0.41, s * 0.07, s * 0.07) for x in (-1, 1) for y in (-1, 1)], "white", T1)


def gpu(q):
    w, h = 0.150, 0.080
    relief(q, rect(0.004, 0.004, w - 0.008, h), "casino_green", T0, r=0.010, seg=2)
    relief(q, rect(-w / 2 + 0.002, -0.004, 0.007, h + 0.024), "engine", T0 * 1.3)
    flat(q, [rect(0.016, -h / 2 - 0.003, 0.074, 0.013)], "casino_yellow", T0 * 0.5)
    flat(q, [rect(0.016 + (k - 2) * 0.0148, -h / 2 - 0.003, 0.0026, 0.013) for k in range(5)], "ink", T0 * 0.5 + 0.0006)
    for x in (-0.030, 0.038):
        flat(q, [circle(x, 0.004, 0.0310, 14)], "ink", T1)
        flat(q, tech.blades(0.0280, 0.007, 5, 0.6, x, 0.004, 2), "casino_paper", T2)
        flat(q, [circle(x, 0.004, 0.0085, 8)], "casino_green", T2 + 0.0006)


def coffee(q):
    s = 0.108
    relief(q, scaled([(-0.36, 0.14), (0.24, 0.14), (0.21, -0.34), (0.13, -0.44), (-0.25, -0.44), (-0.33, -0.34)][::-1], s), "casino_red", T0 * 1.3)
    handle = [math.radians(a) for a in (100, 60, 20, -20, -60, -100)]
    relief(q, scaled([(0.24 + 0.24 * math.cos(a), -0.12 + 0.22 * math.sin(a)) for a in reversed(handle)]
                   + [(0.24 + 0.13 * math.cos(a), -0.12 + 0.11 * math.sin(a)) for a in handle], s), "casino_red", T0)
    relief(q, scaled(rect(-0.05, -0.475, 0.80, 0.07), s), "bark", T0)
    top = T0 * 1.3 + 0.0006
    flat(q, [scaled(rect(-0.06, 0.10, 0.56, 0.065), s)], "bark", top)
    heart = [(0.0, -0.17), (0.13, -0.03), (0.12, 0.06), (0.05, 0.08), (0.0, 0.03), (-0.05, 0.08), (-0.12, 0.06), (-0.13, -0.03)]
    flat(q, [scaled(heart, s, -0.06 * s, -0.15 * s)], "white", top)
    for x in (-0.17, 0.05):                                                    # Dampf
        wave = [(x + 0.055 * math.sin(k * 1.6), 0.20 + 0.10 * k) for k in range(4)]
        width = [0.026, 0.042, 0.040, 0.014]
        relief(q, scaled([(a + b, y) for (a, y), b in zip(wave, width)] + [(a - b, y) for (a, y), b in reversed(list(zip(wave, width)))], s), "bark", T0 * 0.8)


def server(q):
    w = 0.132
    for k, y in enumerate((0.038, 0.0, -0.038)):
        relief(q, rect(0, y, w, 0.0335), "frame", T0, r=0.006)
        flat(q, [rect(-0.034 + i * 0.012, y, 0.0060, 0.0195) for i in range(4)], "casino_sky", T1)
        flat(q, [circle(0.028, y, 0.0066, 6)], "led", T1)
        flat(q, [circle(0.047, y, 0.0066, 6)], "casino_yellow" if k != 1 else "rear", T1)


SYMBOLS = {"unicorn": unicorn, "fan": fan, "gpu": gpu, "coffee": coffee, "server": server}
