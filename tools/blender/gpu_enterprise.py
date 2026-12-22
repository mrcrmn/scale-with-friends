"""Grafikkarten für das Rechenzentrum samt Kartons, gebaut über build_gpus.py.

Woran man sie erkennt: geschlossenes Metallgehäuse ohne Lüfter, an der freien Stirnseite ein offener
Luftkanal mit Lamellen, Brückenstecker auf der Oberkante, Typenschild mit Strichcode, hinten das Verbot
„not for gaming“ und höchstens eine kleine Leuchte. Jede hat ihren eigenen Griff am freien Ende.

- Obelisk B14: ausgemustert, graugrün, mit Aufklebern aus dem Vorleben
- Intern N12: flache Aluplatte mit Namensschild und Griffmulde
- Monolith M24: Champagner, schwarzer Block, Zugbügel
- Ziggurat Z36: Modul auf Trägerkarte, Kühlkörper als Stufenturm
- Leviathan L48: Petrol, verschraubte Kühlplatte, zwei Kupplungen für Wasser
- Golden Calf G96: Goldbarren mit Seidenschlaufe
"""

import math

from mathutils import Matrix

import swf_lib as lib
import tech_parts as tech
from gpu_parts import Carton, board, bracket, fingers, plug_socket, words
from swf_lib import X, Y, Z, cut, ribbon
from tech_parts import PRINT, Model, block, circle, rect, slab, soften

CZ = -0.0040                  # Mitte des Gehäuses quer zur Karte
BACK, RIM = -0.0570, 0.0490  # Oberkante (Brückenstecker) und Platinenkante (Kontakte)


# --- Gemeinsame Teile ----------------------------------------------------------------------------

def duct(body, x, z0, z1, y0, y1, deep=0.034):
    """Luftkanal in die freie Stirnseite des Gehäuses schneiden."""
    return cut(body, block((deep * 2, y1 - y0, z1 - z0), "ink", (x, (y0 + y1) / 2, (z0 + z1) / 2), 0.0030, 2), "DIFFERENCE")


def grille(p, x, z0, z1, y0, y1, n, mat="tint_dark", deep=0.026):
    """Lamellen im Luftkanal, leicht zurückgesetzt."""
    for k in range(n):
        z = z0 + (z1 - z0) * (k + 0.5) / n
        p.box((x - 0.0030 - deep / 2, (y0 + y1) / 2, z), (deep, y1 - y0, 0.0018), mat, 0.0)


def case(p, prof, x0, x1, mat="tint", bevel=0.0014, air=None, lamellae=11, fin="tint_dark"):
    """Gehäuse aus einem Querschnitt [(z, y, Radius)], ausgezogen längs der Karte; air: Kanal (z0, z1, y0, y1)."""
    body = slab([(z, y) for z, y, _r in prof], mat, Z, Y, X, x0, x1, [r for _z, _y, r in prof], 4)
    if air:
        duct(body, x1, *air)
    soften(body, bevel)
    p.skin([body])
    if air:
        grille(p, x1, *air, lamellae, fin)


def bridge(p, x, cap=None, y=0.0020, z=BACK):
    """Brückenstecker auf der Oberkante: Goldkontakte, auf Wunsch unter einer Gummikappe."""
    if cap:
        p.box((x, y, z - 0.0010), (0.0360, 0.0110, 0.0034), cap, 0.0012, seg=1)
        return
    p.box((x, y, z - 0.0002), (0.0360, 0.0096, 0.0022), "ink", 0.0006, seg=1)
    with p.on("-z", (x, y, z - 0.0014)) as q:
        q.quads([((k - 4) * 0.0036, 0.0, 0.0022, 0.0062) for k in range(9)], "tape", 0.0)


def barcode(q, x, y, w, h, z, bars=(1, 2, 1, 3, 1, 1, 2, 1, 2, 1, 1, 3)):
    unit = w / (sum(bars) + len(bars) - 1)
    at, code = x - w / 2, []
    for n in bars:
        code.append((at + n * unit / 2, y, n * unit, h))
        at += (n + 1) * unit
    q.quads(code, "ink", z)


def type_label(q, x, y, w, h, title, mat="white", layer=0.4):
    """Typenschild: Name, zwei Zeilen Kleingedrucktes, Strichcode mit Seriennummer."""
    q.ink(rect(x, y, w, h), mat, layer, h * 0.07)
    words(q, title, x - w * 0.24, y + h * 0.24, min(h * 0.24, w * 0.47 / len(title)), "ink", layer + 0.4)
    z = PRINT * (layer + 0.4)
    q.quads([(x - w * 0.24, y - h * 0.10, w * 0.40, h * 0.07), (x - w * 0.29, y - h * 0.27, w * 0.30, h * 0.07)], "ink", z)
    barcode(q, x + w * 0.25, y + h * 0.10, w * 0.38, h * 0.46, z)
    q.quads([(x + w * 0.25 + (k - 3) * w * 0.050, y - h * 0.30, w * 0.032, h * 0.10) for k in range(7)], "ink", z)


def no_gaming(p, at, w, layer=0.4):
    """Lizenzklausel als Aufkleber auf der Rückseite; aufrecht, wenn die Karte im Server steckt."""
    h = w * 0.42
    s, cx = h * 0.86, -w * 0.31
    pad = [(-0.30, 0.26), (0.30, 0.26), (0.47, 0.10), (0.50, -0.26), (0.34, -0.32), (0.17, -0.08), (-0.17, -0.08), (-0.34, -0.32), (-0.50, -0.26), (-0.47, 0.10)]
    a, b, t = 0.46 * s, 0.40 * s, 0.045 * s
    with p.on("-y", at) as flat, flat.placed(Matrix.Rotation(math.pi, 4, "Z")) as q:
        q.ink(rect(0, 0, w, h), "white", layer, h * 0.10)
        q.ink([(cx + u * s, v * s) for u, v in pad], "ink", layer + 0.4)
        q.quads([(cx - 0.24 * s, 0.08 * s, 0.18 * s, 0.06 * s), (cx - 0.24 * s, 0.08 * s, 0.06 * s, 0.18 * s),
                 (cx + 0.20 * s, 0.13 * s, 0.07 * s, 0.07 * s), (cx + 0.31 * s, 0.04 * s, 0.07 * s, 0.07 * s)], "white", PRINT * (layer + 0.7))
        q.ink([(cx - a - t, -b + t), (cx - a + t, -b - t), (cx + a + t, b - t), (cx + a - t, b + t)], "gpu_hot", layer + 1.0)
        words(q, "NOT FOR", w * 0.19, h * 0.20, h * 0.20, "ink", layer + 0.4)
        words(q, "GAMING", w * 0.19, -h * 0.16, h * 0.25, "ink", layer + 0.4)


def back(p, x0, x1, y=-0.0178):
    """Geschlossene Rückplatte mit der Lizenzklausel."""
    p.box(((x0 + x1) / 2, y, CZ), (x1 - x0, 0.0030, 0.1020), "tint_dark", 0.0012, seg=1)
    with p.on("-y", ((x0 + x1) / 2, y - 0.0015, CZ)) as q:
        w = (x1 - x0) / 2 - 0.0070
        for a in (-1, 1):
            for b in (-1, 1):
                q.quads([(a * w, b * 0.0440, 0.0044, 0.0044)], "ink", 0.0002)
    no_gaming(p, ((x0 + x1) / 2 - 0.030, y - 0.0015, CZ), 0.082, 0.3)


def plaque(p, poly, y0, y1, mat, r=0.0, bevel=0.0010, seg=4):
    """Aufgesetzte Platte mit gebrochener Kante, Umriss (x, z)."""
    ob = slab(poly, mat, X, Z, Y, y0, y1, r, seg)
    soften(ob, bevel, 1)
    p.skin([ob])


def loop(p, x, z0, z1, y, reach, width, mat, thick=0.0018):
    """Zugschlaufe aus Gurtband am freien Ende."""
    mid, half = (z0 + z1) / 2, (z1 - z0) / 2
    path = [(0.0, z0)] + [(reach * math.sin(math.pi * k / 8) ** 0.7, mid - half * math.cos(math.pi * k / 8)) for k in range(1, 8)] + [(0.0, z1)]
    # ribbon läuft in der y-z-Ebene mit der Breite entlang x; gedreht liegt die Schlaufe flach vor der Stirnseite
    with p.placed(Matrix.Translation((x, y, 0)) @ Matrix.Rotation(math.pi / 2, 4, "Z")) as q:
        ribbon(q, [(0.0, -a, z) for a, z in path], width, thick, mat)


# --- Karten --------------------------------------------------------------------------------------

def obelisk():
    """Ausgemusterte Vorgänger-Generation: Prägung als liegender Obelisk, Aufkleber aus dem Vorleben. 0,27 × 0,04 × 0,12."""
    p = Model("gpu_obelisk")
    x0, x1 = -0.1300, 0.1240
    board(p, -0.1328, x1 - 0.0010, -0.0510, RIM, "gpu_board_old")
    fingers(p, 0.010, RIM, 14, "gpu_board_old")
    back(p, x0, x1 - 0.0010)
    top = 0.0166
    case(p, [(BACK, -0.0120, 0.0), (RIM, -0.0120, 0.0), (RIM, top, 0.0040), (BACK, top, 0.0040)], x0, x1, air=(-0.0520, 0.0170, -0.0080, 0.0130))
    plug_socket(p, x1 + 0.0010, 0.0030, 0.0330, 0.0220, 3)
    # Prägung: der Obelisk zeigt zum freien Ende
    shaft = [(-0.1090, CZ - 0.0240), (0.0660, CZ - 0.0165), (0.0960, CZ), (0.0660, CZ + 0.0165), (-0.1090, CZ + 0.0240)]
    plaque(p, shaft, top - 0.0010, top + 0.0024, "tint_light", [0.0030, 0.0020, 0.0015, 0.0020, 0.0030], 0.0012)
    with p.on("+y", (0, top, CZ)) as q:
        for s in (-1, 1):                                                      # Luftschlitze zu beiden Seiten
            q.quads([(-0.1000 + k * 0.0145, s * 0.0385, 0.0092, 0.0150) for k in range(12)], "ink", 0.0002)
        for k, (x, y) in enumerate(((-0.1210, 0.0440), (-0.1210, -0.0440), (0.1130, 0.0440), (0.1130, -0.0440))):
            if k == 2:
                q.ink(circle(x, y, 0.0026, 10), "ink", 0.3)                    # eine Schraube ist beim Vorbesitzer geblieben
            else:
                q.screw(x, y, 0.0034, "steel", z=-0.0002, h=0.0009)
    with p.on("+y", (0, top + 0.0024, CZ)) as q:
        words(q, "B14", 0.0350, 0.0, 0.0150, "tint_dark", 0.3)
        q.ink(rect(-0.0610, 0.0, 0.0560, 0.0290), "tape", 0.4, 0.0020)         # Inventaraufkleber
        words(q, "ASSET 00417", -0.0610, 0.0085, 0.0052, "ink", 0.8)
        barcode(q, -0.0610, -0.0045, 0.0440, 0.0130, PRINT * 0.8)
    with p.on("+y", (0, top, CZ)) as q:
        with q.placed(Matrix.Translation((0.0860, -0.0330, 0)) @ Matrix.Rotation(0.16, 4, "Z")) as t:
            t.ink(rect(0, 0, 0.0460, 0.0150), "gpu_hot", 1.2, 0.0016)
            words(t, "SURPLUS", 0, 0, 0.0070, "white", 1.6)
    with p.on("-z", (0.0, 0.0030, BACK)) as q:                                 # Rest eines abgezogenen Aufklebers
        q.ink([(0.066, -0.006), (0.101, -0.007), (0.098, -0.001), (0.102, 0.004), (0.083, 0.003), (0.070, 0.006)], "white", 0.3)
    bridge(p, -0.0720)
    bridge(p, -0.0180)
    loop(p, x1 - 0.0030, -0.0420, 0.0060, -0.0098, 0.0130, 0.0140, "engine")
    bracket(p, -0.1335, 0.0385, -0.0590, 0.0550, "steel", 0.0, 0, 12)
    return p.build()


def intern():
    """Inferenzkarte: eine flache Aluplatte mit Namensschild, Kupferader und Griffmulde. 0,24 × 0,018 × 0,112."""
    p = Model("gpu_intern")
    x0, x1, z0, z1 = -0.1160, 0.1195, -0.0530, 0.0455
    cz, y = (z0 + z1) / 2, -0.0052
    def outline(t):
        notch = [(x1 - t - 0.0150 * math.cos(a), cz + 0.0200 * math.sin(a)) for a in (math.pi * (k / 8 - 0.5) for k in range(9))]
        return [(x0, z0 + t), (x1 - t, z0 + t)] + notch + [(x1 - t, z1 - t), (x0, z1 - t)]
    radii = [0.0015, 0.0070] + [0.0] * 9 + [0.0070, 0.0015]
    p.merge(lib.prism(lib.rounded(outline(0.0012), radii, 3), X, Z, Y, y - 0.0016, y + 0.0016), "rack_dark")
    fingers(p, 0.010, z1 - 0.0012, 14, "rack_dark", y)
    top = 0.0076
    body = slab(outline(0.0), "tint", X, Z, Y, y + 0.0014, top, radii, 3)
    cut(body, block((0.2100, 0.0040, 0.0052), "gpu_copper", (0.0030, top + 0.0008, 0.0330), 0.0008, 1), "DIFFERENCE")     # Nut der Kupferader
    soften(body, 0.0012)
    p.skin([body])
    p.box((0.0030, top - 0.0004, 0.0330), (0.2086, 0.0020, 0.0036), "gpu_copper", 0.0008, seg=1)
    p.box((0.0010, y - 0.0025, cz), (0.2280, 0.0022, 0.0860), "tint_dark", 0.0008, seg=1)
    no_gaming(p, (-0.0190, y - 0.0036, cz), 0.0760, 0.2)
    with p.on("+y", (0, top, cz)) as q:
        q.quads([(0.0215 + k * 0.0044, 0.0115, 0.0016, 0.0560) for k in range(14)], "tint_dark", 0.0002)                  # gefräste Rillen
        q.ink(rect(-0.0560, 0.0085, 0.0820, 0.0540), "gpu_cold", 0.4, 0.0050)  # „Hello, my name is“
        q.ink(rect(-0.0560, 0.0010, 0.0760, 0.0300), "white", 0.8, 0.0015)
        words(q, "HELLO", -0.0560, 0.0285, 0.0075, "white", 0.8)
        words(q, "my name is", -0.0560, 0.0200, 0.0040, "white", 0.8)
        words(q, "Intern", -0.0560, 0.0010, 0.0140, "ink", 1.2, 0.04)
        q.quads([(0.0960, 0.0350, 0.0050, 0.0030)], "led", 0.0003)
        for x, v in ((-0.1080, 0.0420), (-0.1080, -0.0420), (0.1090, 0.0420), (0.1090, -0.0420)):
            q.screw(x, v, 0.0028, "steel", z=-0.0003, h=0.0008)
    with p.on("-z", (0.0, 0.0018, z0)) as q:                                   # flache Brückenkontakte
        for x in (0.0720, 0.0240):
            q.box((x, 0, 0.0004), (0.0340, 0.0060, 0.0016), "ink", 0.0004, seg=1)
            q.quads([(x + (k - 4) * 0.0036, 0.0, 0.0022, 0.0040) for k in range(9)], "tape", 0.0014)
    for s in (-1, 1):                                                          # Luftspalt neben der Mulde
        with p.on("+x", (x1, 0.0022, cz + s * 0.0330)) as q:
            q.quads([((k - 3) * 0.0030, 0.0, 0.0016, 0.0056) for k in range(7)], "ink", 0.0002)
    bracket(p, -0.1185, 0.0175, -0.0550, 0.0500, "steel", 0.0, 0, 12)
    return p.build()


def monolith():
    """Champagnerfarbener Block mit schwarzem Monolithen und Zugbügel. 0,27 × 0,04 × 0,116."""
    p = Model("gpu_monolith")
    x0, x1 = -0.1300, 0.1200
    board(p, -0.1328, x1 - 0.0010, -0.0510, RIM, "rack_dark")
    fingers(p, 0.010, RIM, 14, "rack_dark")
    back(p, x0, x1 - 0.0010)
    top = 0.0186
    case(p, [(BACK, -0.0120, 0.0), (RIM, -0.0120, 0.0), (RIM, top - 0.0080, 0.0050), (RIM - 0.0080, top, 0.0050), (BACK + 0.0080, top, 0.0050), (BACK, top - 0.0080, 0.0050)],
         x0, x1, air=(-0.0510, 0.0170, -0.0080, 0.0130))
    plug_socket(p, x1 + 0.0010, 0.0010, 0.0330, 0.0220, 3)
    with p.on("+y", (0, top, CZ)) as q:
        q.plate(rect(-0.0850, 0, 0.0280, 0.0700), "ink", -0.0005, 0.0011, 0.0010, 1)          # der Monolith
        q.quads([(-0.0850, 0.0270, 0.0050, 0.0030)], "led", 0.0013)
        for s in (-1, 1):                                                      # zwei gefräste Linien längs
            q.quads([(0.0260, s * 0.0340, 0.1640, 0.0014)], "tint_dark", 0.0002)
        words(q, "M24", -0.0130, 0.0, 0.0240, "tint_dark", 0.3)
        type_label(q, 0.0720, 0.0, 0.0620, 0.0310, "VERDIA", "silver")
        for x, y in ((-0.1200, 0.0385), (-0.1200, -0.0385), (0.1110, 0.0385), (0.1110, -0.0385)):
            q.screw(x, y, 0.0030, "gpu_brass", z=-0.0002, h=0.0008)
    bridge(p, -0.0720, "ink")
    bridge(p, -0.0180, "ink")
    p.tube([(x1 - 0.0060, 0.0040, -0.0535), (0.1270, 0.0040, -0.0535), (0.1312, 0.0040, -0.0480), (0.1312, 0.0040, 0.0140),
            (0.1270, 0.0040, 0.0195), (x1 - 0.0060, 0.0040, 0.0195)], 0.0032, "steel", seg=8)      # Zugbügel
    bracket(p, -0.1335, 0.0385, -0.0590, 0.0550, "steel", 0.0, 0, 12)
    return p.build()


def ziggurat():
    """Beschleuniger-Modul auf Trägerkarte: Kühlkörper als Stufenturm auf Kupfer, zwei Hebel. 0,26 × 0,04 × 0,12."""
    p = Model("gpu_ziggurat")
    x0, x1 = -0.1280, 0.1290
    low = -0.0172                                                              # Platine so tief wie möglich: mehr Platz für den Turm
    board(p, x0, x1, -0.0580, RIM, "ink", low)
    fingers(p, 0.010, RIM, 14, "ink", low)
    no_gaming(p, (-0.0300, low - 0.0021, CZ), 0.0820, 0.2)
    mx = -0.0040                                                               # Mitte des Moduls
    p.box((mx, -0.0126, CZ), (0.1760, 0.0056, 0.1000), "gpu_copper", 0.0014, seg=1)
    tiers = ((0.0830, 0.0470, -0.0016), (0.0590, 0.0330, 0.0076), (0.0350, 0.0190, 0.0166))    # halbe Länge, halbe Breite, Oberkante
    foot = -0.0102
    for half, wide, high in tiers:                                             # Kern jeder Stufe: Zwischen den Lamellen scheint kein Kupfer durch
        p.box((mx, (foot + high - 0.0020) / 2, CZ), (2 * half - 0.0030, high - 0.0020 - foot, 2 * wide - 0.0030), "tint_dark", 0.0)
        foot = high - 0.0020
    n = 21
    for k in range(n):                                                         # Lamellen längs zum Luftstrom, außen niedriger
        z = -0.0470 + 0.0940 * k / (n - 1)
        steps = [t for t in tiers if abs(z) <= t[1] + 1e-6]
        right = []
        foot = -0.0102
        for half, _w, high in steps:
            right += [(half, foot), (half, high)]
            foot = high
        poly = [(mx + a, b) for a, b in right] + [(mx - a, b) for a, b in reversed(right)]
        p.merge(lib.prism(poly, X, Y, Z, CZ + z - 0.0011, CZ + z + 0.0011), "tint")
    p.box((mx, 0.0174, CZ), (0.0620, 0.0032, 0.0370), "steel", 0.0012, seg=1)  # Tempel obenauf: Deckplatte
    with p.on("+y", (mx, 0.0190, CZ)) as q:
        words(q, "Z36", 0.0, 0.0045, 0.0150, "ink", 0.3)
        words(q, "OHMWERK", 0.0, -0.0115, 0.0058, "ink", 0.3)
        q.quads([(0.0265, 0.0140, 0.0040, 0.0030)], "led", 0.0003)
    for sx in (-1, 1):
        for sz in (-1, 1):                                                     # Federschrauben an den Ecken der untersten Stufe
            p.cyl((mx + sx * 0.0745, 0.0010, CZ + sz * 0.0410), 0.0042, 0.0060, "gpu_brass", "y", seg=12, r=0.0008)
        x = mx + sx * 0.0950                                                   # Hebel: hier fasst man an
        p.tube([(mx + sx * 0.0860, -0.0100, CZ - 0.0400), (x, 0.0010, CZ - 0.0400), (x, 0.0045, CZ - 0.0340), (x, 0.0045, CZ + 0.0340),
                (x, 0.0010, CZ + 0.0400), (mx + sx * 0.0860, -0.0100, CZ + 0.0400)], 0.0030, "gpu_hot", seg=8)
    for k in range(6):                                                         # Spulen der Stromversorgung
        p.box((-0.1150, -0.0112, CZ - 0.0400 + k * 0.0150), (0.0110, 0.0080, 0.0110), "engine", 0.0014, seg=1)
    plug_socket(p, 0.1300, -0.0086, 0.0200, 0.0240, 3)
    with p.on("+y", (0.1165, low + 0.0021, -0.0280)) as q:
        type_label(q, 0.0, 0.0, 0.0220, 0.0360, "Z36")
    for x in (-0.0720, -0.0180, 0.0360):                                       # Steckverbinder zu den Nachbarn
        p.box((x, -0.0122, -0.0550), (0.0400, 0.0060, 0.0070), "tape", 0.0010, seg=1)
        p.box((x, -0.0090, -0.0550), (0.0340, 0.0010, 0.0030), "ink", 0.0)
    bracket(p, -0.1295, 0.0385, -0.0590, 0.0550, "steel", 0.0, 0, 12)
    return p.build()


FLUKE = [(0.0, -0.50), (0.09, -0.24), (0.12, 0.02), (0.30, 0.16), (0.50, 0.44), (0.26, 0.40), (0.07, 0.30), (0.0, 0.18)]


def fluke(q, x, y, s, mat, layer):
    """Schwanzflosse des Leviathans."""
    poly = [(x + a * s, y + b * s) for a, b in FLUKE] + [(x - a * s, y + b * s) for a, b in reversed(FLUKE[1:-1])]
    q.ink(poly, mat, layer)


def leviathan():
    """Petrolfarbenes Gehäuse, verschraubte Kühlplatte aus Nickel und Kupfer, zwei verschlossene Kupplungen. 0,27 × 0,04 × 0,12."""
    p = Model("gpu_leviathan")
    x0, x1 = -0.1300, 0.1130
    board(p, -0.1328, x1 - 0.0010, -0.0510, RIM, "ink")
    fingers(p, 0.010, RIM, 14, "ink")
    back(p, x0, x1 - 0.0010)
    top = 0.0158
    case(p, [(BACK, -0.0120, 0.0), (RIM, -0.0120, 0.0), (RIM, top, 0.0130), (BACK, top, 0.0130)], x0, x1, air=(CZ - 0.0140, CZ + 0.0140, -0.0080, 0.0100), lamellae=5)
    mid, w, h = -0.0100, 0.1720, 0.0780
    plaque(p, rect(mid, CZ, w + 0.0060, h + 0.0060), top - 0.0010, top + 0.0014, "gpu_copper", 0.0070, 0.0008, 3)
    plaque(p, rect(mid, CZ, w, h), top + 0.0010, top + 0.0032, "gpu_nickel", 0.0055, 0.0010, 3)
    with p.on("+y", (mid, top + 0.0032, CZ)) as q:
        for x in (-1, 0, 1):
            for y in (-1, 1):
                q.screw(x * (w / 2 - 0.0080), y * (h / 2 - 0.0080), 0.0036, "engine", z=-0.0002, h=0.0009)
        q.ink(circle(-0.0430, 0.0, 0.0245, 26), "tint", 0.2)
        fluke(q, -0.0430, 0.0010, 0.0360, "gpu_nickel", 0.5)
        words(q, "L48", 0.0240, 0.0070, 0.0200, "tint_dark", 0.3)
        q.quads([(0.0240, -0.0130, 0.0560, 0.0014), (0.0240, -0.0180, 0.0560, 0.0014)], "tint_dark", 0.0002)
        q.quads([(0.0700, 0.0070, 0.0050, 0.0030)], "led", 0.0003)
    for z, mat in ((CZ - 0.0300, "gpu_cold"), (CZ + 0.0300, "gpu_hot")):       # Vorlauf und Rücklauf mit Schutzkappe
        p.turned([(x1 - 0.0050, 0.0), (x1 - 0.0050, 0.0098), (0.1165, 0.0098), (0.1165, 0.0076), (0.1235, 0.0076), (0.1235, 0.0)], "gpu_nickel", (0, 0.0010, z), "x", 18)
        p.torus((0.1190, 0.0010, z), 0.0078, 0.0020, mat, "x", 18, 6)
        p.turned([(0.1220, 0.0), (0.1220, 0.0090), (0.1325, 0.0090), (0.1338, 0.0078), (0.1338, 0.0)], "ink", (0, 0.0010, z), "x", 10)
    p.tube([(0.1280 + 0.0030 * math.sin(math.pi * k / 6), 0.0010 - 0.0040 * math.sin(math.pi * k / 6), CZ - 0.0230 + k * 0.0460 / 6) for k in range(7)],
           0.0018, "ink", seg=6)                                               # Halteband der Kappen, zugleich Griff
    with p.on("-z", (0.0, 0.0020, BACK)) as q:
        type_label(q, -0.0640, 0.0, 0.0560, 0.0170, "VERDIA", "silver")
    bridge(p, -0.0720, "ink")
    bridge(p, -0.0180, "ink")
    bracket(p, -0.1335, 0.0385, -0.0590, 0.0550, "engine", 0.0, 0, 12)
    return p.build()


HEAD = [(0.0, -0.50), (0.15, -0.47), (0.20, -0.30), (0.17, -0.06), (0.26, 0.10), (0.47, 0.06), (0.52, 0.16), (0.36, 0.28), (0.25, 0.27),
        (0.33, 0.38), (0.30, 0.52), (0.24, 0.42), (0.13, 0.34), (0.0, 0.36)]


def calf_head(q, x, y, s, mat, layer, face="tint_dark"):
    """Kalbskopf von vorn: Ohren, kleine Hörner, Augen und Nüstern."""
    q.ink([(x + a * s, y + b * s) for a, b in HEAD] + [(x - a * s, y + b * s) for a, b in reversed(HEAD[1:-1])], mat, layer)
    for d in (-1, 1):
        q.ink(circle(x + d * 0.105 * s, y + 0.10 * s, 0.034 * s, 8), face, layer + 0.3)
        q.ink(circle(x + d * 0.065 * s, y - 0.38 * s, 0.026 * s, 6), face, layer + 0.3)


def golden_calf():
    """Goldbarren mit Kontakten: Prägung, Seriennummer, Kalbskopf, Schlaufe aus rotem Samt. 0,27 × 0,04 × 0,12."""
    p = Model("gpu_golden_calf")
    x0, x1 = -0.1300, 0.1240
    board(p, -0.1328, x1 - 0.0040, -0.0510, RIM, "gpu_velvet")
    fingers(p, 0.010, RIM, 14, "gpu_velvet")
    back(p, x0, x1 - 0.0010)
    top, lean = 0.0190, 0.0095
    bar = lib.prism(lib.rounded(rect((x0 + x1) / 2, CZ, x1 - x0, RIM - BACK), 0.0060, 3), X, Z, Y, -0.0120, top)
    for v in bar.verts:                                                        # Barren: oben schmaler als unten
        if v.co.y > 0.0:
            v.co.x -= math.copysign(lean, v.co.x) * min(1.0, abs(v.co.x) / 0.1)
            v.co.z = CZ + (v.co.z - CZ) * (1.0 - lean / 0.0530)
    body = lib.to_object(bar, "tint")
    ux, uz, mx = 0.2130, 0.0680, (x0 + x1) / 2
    cut(body, slab(rect(mx, CZ, ux, uz), "tint_light", X, Z, Y, top - 0.0018, 0.03, 0.0050, 3), "DIFFERENCE")
    duct(body, x1, -0.0400, 0.0120, -0.0085, 0.0100, 0.030)
    soften(body, 0.0016)
    p.skin([body])
    grille(p, x1 - 0.0070, -0.0400, 0.0120, -0.0085, 0.0100, 9, "tint_dark", 0.018)
    plug_socket(p, x1 + 0.0004, -0.0040, 0.0290, 0.0220, 3)
    with p.on("+y", (mx, top - 0.0018, CZ)) as q:                              # Prägung im vertieften Feld
        calf_head(q, -0.0740, 0.0, 0.0560, "tint", 0.6)
        words(q, "G96", 0.0060, 0.0100, 0.0220, "tint_dark", 0.4)
        words(q, "FINE COMPUTE 999.9", 0.0060, -0.0115, 0.0058, "tint_dark", 0.4)
        words(q, "No 0000007", 0.0060, -0.0230, 0.0050, "tint_dark", 0.4)
        type_label(q, 0.0800, 0.0, 0.0400, 0.0230, "VERDIA", "white")
        q.quads([(0.0960, 0.0250, 0.0050, 0.0030)], "led", 0.0004)
    bridge(p, -0.0720, "gpu_velvet", -0.0050)
    bridge(p, -0.0180, "gpu_velvet", -0.0050)
    loop(p, x1 - 0.0100, -0.0400, 0.0120, -0.0098, 0.0200, 0.0100, "gpu_velvet")
    bracket(p, -0.1335, 0.0385, -0.0590, 0.0550, "gpu_brass", 0.0, 0, 12)
    return p.build()


def cards():
    obelisk()
    intern()
    monolith()
    ziggurat()
    leviathan()
    golden_calf()


# --- Kartons --------------------------------------------------------------------------------------

def cartons():
    # Obelisk: Gebrauchtkarton aus der Auflösung, zweimal umreift
    c = Carton("karton_gpu_obelisk", (0.40, 0.14, 0.24), 0.050)
    for x in (-0.115, 0.135):
        c.band(0.016, 0.130, "engine", x, 0)
    with c.side("+y") as q:
        q.ink([(-0.0720, -0.0900), (-0.0420, -0.0900), (-0.0480, 0.0600), (-0.0570, 0.0820), (-0.0660, 0.0600)], "ink", 1)      # Obelisk
        with q.placed(Matrix.Translation((0.080, 0.012, 0)) @ Matrix.Rotation(0.14, 4, "Z")) as t:
            t.ink(rect(0, 0, 0.086, 0.034), "gpu_hot", 1, 0.003)
            words(t, "SURPLUS", 0, 0, 0.0135, "white", 2)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            tech.sticker(q, 0.064, -0.012, 0.070, 0.054)
            tech.icon_fragile(q, -0.072, -0.006, 0.050)
    for name in ("+x", "-x"):
        c.name_at(name, 0, -0.032, 0.19)
    c.build()

    # Intern: weiße Schachtel als Namensschild
    c = Carton("karton_gpu_intern", (0.33, 0.10, 0.20), 0.0)
    c.band(0.030, 0.034, "gpu_cold", 0.125)
    with c.side("+y") as q:
        q.ink(rect(-0.030, 0.0, 0.200, 0.140), "gpu_cold", 1, 0.012)
        q.ink(rect(-0.030, -0.018, 0.184, 0.074), "white", 2, 0.004)
        words(q, "HELLO", -0.030, 0.044, 0.0220, "white", 2)
        words(q, "Intern", -0.030, -0.018, 0.0360, "ink", 3, 0.04)
    for name, s in (("+z", 1), ("-z", -1)):
        with c.side(name) as q:
            q.ink(rect(-0.030 * s, -0.028, 0.200, 0.014), "gpu_cold", 1)
            tech.icon_this_way_up(q, -0.030 * s, 0.012, 0.030)
    for name in ("+x", "-x"):
        c.name_at(name, 0, -0.022, 0.15)
    c.build()

    # Monolith: schwarzer Karton mit goldener Bauchbinde
    c = Carton("karton_gpu_monolith", (0.40, 0.15, 0.25), 0.0)
    c.band(0.150, 0.1425, "gpu_gold", 0.0, 0)
    with c.side("+y") as q:
        q.ink(rect(0, 0, 0.056, 0.150), "ink", 4, 0.004)
        q.quads([(0.018, 0.058, 0.007, 0.007)], "led", PRINT * 5)
        q.quads([(0, -0.092, 0.056, 0.004)], "ink", PRINT * 4)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            q.ink(rect(0, 0.004, 0.036, 0.096), "ink", 4, 0.003)
            for k in range(6):                                                 # Lamellen als Muster links und rechts
                q.quads([(s * (0.100 + k * 0.016), 0.004, 0.006, 0.090) for s in (-1, 1)], "gpu_gold", PRINT)
    for name in ("+x", "-x"):
        c.name_at(name, 0, -0.030, 0.19, 0.030)
    c.build()

    # Ziggurat: Transportkiste mit Metallecken und zwei Verschlüssen
    c = Carton("karton_gpu_ziggurat", (0.40, 0.16, 0.26), 0.0)
    corners(c, "steel", 0.030)
    with c.side("+y") as q:
        for k, (w, y) in enumerate(((0.170, -0.052), (0.118, -0.018), (0.066, 0.016))):
            q.ink(rect(0, y, w, 0.030), "gpu_copper", 1)
        q.ink(rect(0, 0.043, 0.026, 0.018), "gpu_copper", 1, 0.002)
        words(q, "OHMWERK", 0, -0.088, 0.0150, "white", 1)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            for x in (-0.105, 0.105):                                          # Verschlüsse
                q.box((x, 0.036, 0.0008), (0.034, 0.040, 0.0030), "steel", 0.0012, seg=1)
                q.quads([(x, 0.036, 0.018, 0.005)], "ink", 0.0024)
            if name == "+z":
                words(q, "Z36", 0, 0.006, 0.0300, "white", 1)
            q.ink(rect(0, -0.050, 0.300, 0.006), "gpu_copper", 1)
    for name in ("+x", "-x"):
        c.name_at(name, 0, -0.034, 0.19, 0.032)
    c.build()

    # Leviathan: dunkler Koffer-Karton mit Kupferecken, Flosse und Wellen
    c = Carton("karton_gpu_leviathan", (0.42, 0.17, 0.27), 0.0)
    corners(c, "gpu_copper", 0.038)
    for x in (-0.115, 0.115):
        c.band(0.022, 0.1600, "gpu_copper", x, 0)
    with c.side("+y") as q:
        q.ink(circle(0, 0, 0.078, 28), "gpu_copper")
        q.ink(circle(0, 0, 0.072, 28), "tint_dark", 2)
        fluke(q, 0, 0.010, 0.100, "white", 3)
        wave_print(q, 0, -0.052, 0.074, 3, 2)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            wave_print(q, 0, -0.054, 0.190, 1)
            fluke(q, 0, 0.012, 0.074, "white", 1)
    for name in ("+x", "-x"):
        c.name_at(name, 0, -0.028, 0.18, 0.032)
    c.build()

    # Golden Calf: Schmuckkassette in Weinrot mit goldenem Rand und Schnalle
    c = Carton("karton_gpu_golden_calf", (0.40, 0.15, 0.25), 0.0)
    corners(c, "gpu_brass", 0.028)
    with c.side("+y") as q:
        w, h = c.w / 2 - 0.030, c.d / 2 - 0.030
        q.quads([(0, s * h, 2 * w, 0.004) for s in (-1, 1)] + [(s * w, 0, 0.004, 2 * h) for s in (-1, 1)], "gpu_brass", PRINT)
        calf_head(q, 0, 0.004, 0.130, "gpu_brass", 1, "tint_dark")
    for name in ("+z", "-z"):
        with c.side(name) as q:
            q.box((0, 0.036, 0.0008), (0.046, 0.036, 0.0032), "gpu_brass", 0.0014, seg=1)
            q.ink(circle(0, 0.034, 0.0060, 10), "ink", 4.2)
            if name == "+z":                                                   # Schrift nur vorn: spart Dreiecke
                words(q, "PRICE ON REQUEST", 0, -0.022, 0.0125, "gpu_brass", 1)
    for name in ("+x", "-x"):
        c.name_at(name, 0, -0.032, 0.19, 0.030)
    c.build()


def corners(c, mat, size):
    """Metallecken wie an einer Transportkiste."""
    w, h, d = c.w / 2, c.h / 2, c.d / 2
    t = size / 2 - 0.0025
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                c.box((sx * (w - t), sy * (h - t), sz * (d - t)), (size, size, size), mat, size * 0.22, seg=1)


def wave_print(q, x, y, w, layer, n=4, mat="white"):
    """Wellenband mit n Wellen."""
    pts = [(x - w / 2 + w * k / (n * 7), y + 0.0060 * math.sin(math.tau * k / 7)) for k in range(n * 7 + 1)]
    for a, b in zip(pts, pts[1:]):
        q.ink([(a[0], a[1] - 0.0032), (b[0] + 0.0002, b[1] - 0.0032), (b[0] + 0.0002, b[1] + 0.0032), (a[0], a[1] + 0.0032)], mat, layer)
