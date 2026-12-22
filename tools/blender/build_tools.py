"""Bessere Werkzeuge und Handgeräte: Profi- und Industrie-Stufen, Messgerät, Spanngurt, Löscher, Trommel, Paletten.

Ergebnis: assets/models/tools.glb. Wie in build_items.py heißt jedes Modell wie die id des Gegenstands,
Ursprung ist die Mitte seines Maßes „size“, die Vorderseite zeigt nach -Z. Die Stufen erkennt man an der
Machart: Baumarkt = rundes Plastik, Profi = Metallgetriebe und Gummi, Industrie = Panzerung, Anzeige, Zusatzgriff.

    blender -b --factory-startup -P tools/blender/build_tools.py
"""

import importlib
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import yard_parts as yard

importlib.reload(yard)
from swf_lib import X, Y, Z, cut, ribbon
from tech_parts import Model, block, circle, rect, slab, soften


# --- Akkuschrauber ------------------------------------------------------------------------------

GRIP = [(0, 0.030, 0.026), (0, 0.005, 0.0295), (0, -0.030, 0.037), (0, -0.066, 0.046)]   # wie beim Baumarkt-Modell


def ring_of(p, n, r, y, z, size, mat, start=0.0):
    """Klötzchen im Kreis um die Bohrachse, z. B. Rändel und Rasten."""
    for k in range(n):
        t = start + math.tau * k / n
        p.box((math.cos(t) * r, y + math.sin(t) * r, z), size, mat, 0.0, rot=(0, 0, t))


def drill_pro():
    """Profi: kurzer bürstenloser Schrauber mit Stahlgetriebe und Gummischutz. 0,084 × 0,23 × 0,21."""
    p = Model("akkuschrauber_profi")
    y = 0.074
    p.turned([(-0.024, 0.0), (-0.024, 0.0335), (-0.020, 0.0360), (0.030, 0.0368), (0.052, 0.0360), (0.052, 0.0)], "tint", (0, y, 0), seg=20)
    # Gummi: Rammschutz hinten und ein Ring um die Mitte
    p.turned([(0.0500, 0.0), (0.0500, 0.0375), (0.0525, 0.0392), (0.0700, 0.0388), (0.0850, 0.0330), (0.0900, 0.0240), (0.0900, 0.0)],
             "ink", (0, y, 0), seg=20)
    p.turned([(-0.0215, 0.0340), (-0.0205, 0.0385), (-0.0085, 0.0385), (-0.0065, 0.0355)], "ink", (0, y, 0), seg=20)
    ring_of(p, 9, 0.0385, y, 0.0610, (0.0030, 0.0120, 0.0120), "tint", math.pi / 2)
    for a in range(10):                                                        # Lüftung hinten, dahinter leuchtet Kupfer
        t = math.tau * a / 10
        p.box((math.cos(t) * 0.0165, y + math.sin(t) * 0.0165, 0.0898), (0.0100, 0.0034, 0.0016), "spring", 0.0, rot=(0, 0, t))
    p.cyl((0, y, 0.0905), 0.0085, 0.0030, "tint", "z", seg=16, r=0.0008)
    # Getriebe aus Stahl mit vier Schrauben, Drehmomentring, Schnellspannfutter
    p.turned([(-0.0530, 0.0), (-0.0530, 0.0270), (-0.0500, 0.0295), (-0.0260, 0.0340), (-0.0230, 0.0340), (-0.0230, 0.0)], "steel", (0, y, 0), seg=20)
    for k in range(4):
        t = math.tau * (k + 0.5) / 4
        p.rod((math.cos(t) * 0.0305, y + math.sin(t) * 0.0305, -0.0270), (math.cos(t) * 0.0290, y + math.sin(t) * 0.0290, -0.0525), 0.0046, "steel", seg=8, r=0.0)
        p.cyl((math.cos(t) * 0.0290, y + math.sin(t) * 0.0290, -0.0530), 0.0028, 0.0020, "ink", "z", seg=6, r=0.0)
    p.turned([(-0.0525, 0.0), (-0.0525, 0.0262), (-0.0550, 0.0272), (-0.0655, 0.0266), (-0.0680, 0.0248), (-0.0680, 0.0)], "ink", (0, y, 0), seg=20)
    ring_of(p, 10, 0.0268, y, -0.0600, (0.0016, 0.0026, 0.0085), "tape", 0.1)
    p.turned([(-0.0675, 0.0), (-0.0675, 0.0205), (-0.0700, 0.0222), (-0.0850, 0.0215), (-0.0950, 0.0130), (-0.0965, 0.0100), (-0.0965, 0.0)],
             "engine", (0, y, 0), seg=20)
    ring_of(p, 10, 0.0218, y, -0.0775, (0.0022, 0.0040, 0.0125), "ink")
    p.rod((0, y, -0.0940), (0, y, -0.1050), 0.0052, "steel", seg=6, r=0.0012)

    neck = slab([(-0.021, 0.060), (0.060, 0.060), (0.054, 0.012), (0.000, 0.012)], "tint", Z, Y, X, -0.0215, 0.0215, 0.012, 3)
    soften(neck, 0.005, 1)
    p.skin([neck])
    p.box((0, 0.0400, -0.0205), (0.0200, 0.0080, 0.0060), "light", 0.0025, seg=1)       # Arbeitslicht
    p.tube(GRIP, 0.0238, "ink", seg=14, flat=0.78)
    for s in (-1, 1):                                                          # Griffschalen in Gerätefarbe
        p.tube([(s * 0.0085, a - 0.004, b + 0.002) for _x, a, b in GRIP], 0.0165, "tint", seg=10, flat=0.72)
    for k in range(5):
        t = 0.010 - k * 0.0145
        p.box((0, t, 0.0530 - (t - 0.008) * 0.215), (0.0200, 0.0050, 0.0050), "dark", 0.0, rot=(-0.22, 0, 0))
    p.box((0, 0.0130, 0.0010), (0.0160, 0.0360, 0.0180), "tape", 0.006, rot=(-0.12, 0, 0))    # Abzug
    p.box((0, 0.0340, 0.0170), (0.0500, 0.0080, 0.0130), "steel", 0.003, seg=1)
    # Fuß, großer Akku mit Rasten, Ladeanzeige vorn und hinten, Gürtelclip
    p.box((0, -0.0640, 0.0440), (0.0700, 0.0150, 0.0960), "tint", 0.0065)
    p.box((0, -0.0885, 0.0430), (0.0800, 0.0400, 0.1080), "ink", 0.0110)
    p.box((0, -0.0885, 0.0430), (0.0816, 0.0100, 0.0900), "tint", 0.0040, seg=1)
    p.box((0, -0.1080, 0.0430), (0.0680, 0.0070, 0.0920), "dark", 0.0025, seg=1)
    for name, z in (("-z", -0.0112), ("+z", 0.0972)):
        with p.on(name, (0, -0.0890, z)) as q:
            q.plate(rect(0, 0, 0.0480, 0.0150), "dark", -0.0010, 0.0010, r=0.005)
            for k in range(4):
                q.box((-0.0165 + k * 0.0110, 0, 0.0012), (0.0070, 0.0070, 0.0012), "led", 0.0)
    # Der Clip hängt am Akku: Neben dem Griff wäre er dem Handballen im Weg
    p.box((0.0385, -0.0585, 0.0600), (0.0100, 0.0024, 0.0130), "steel", 0.0010, seg=1)
    p.box((0.0424, -0.0790, 0.0600), (0.0022, 0.0420, 0.0130), "steel", 0.0010, seg=1)
    p.build()


def drill_industrial():
    """Industrie: gepanzertes Gehäuse, Zusatzgriff links, Drehmoment-Anzeige zum Benutzer. 0,164 × 0,25 × 0,25."""
    p = Model("akkuschrauber_industrie")
    y = 0.078
    side = [(-0.034, y - 0.034), (-0.034, y + 0.030), (-0.022, y + 0.038), (0.058, y + 0.038), (0.082, y + 0.025), (0.082, y - 0.026),
            (0.064, y - 0.037), (-0.020, y - 0.037)]
    body = slab(side, "tint", Z, Y, X, -0.0335, 0.0335, 0.007, 2)
    soften(body, 0.009, 2)
    p.skin([body])
    # Panzerung: Kappe oben, Seitenplatten mit Schrauben und Lüftungsschlitzen, Rammecken hinten
    rail = slab([(-0.0300, y + 0.0330), (-0.0180, y + 0.0430), (0.0560, y + 0.0430), (0.0800, y + 0.0300), (0.0750, y + 0.0240), (0.0550, y + 0.0340),
                 (-0.0150, y + 0.0340)], "rack_dark", Z, Y, X, -0.0180, 0.0180, 0.003, 2)
    soften(rail, 0.0028, 1)
    p.skin([rail])
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.0300, s * 0.0375))
        plate = slab([(-0.0260, y - 0.0230), (-0.0260, y + 0.0190), (-0.0160, y + 0.0260), (0.0460, y + 0.0260), (0.0620, y + 0.0140),
                      (0.0620, y - 0.0150), (0.0500, y - 0.0260), (-0.0160, y - 0.0260)], "rack_dark", Z, Y, X, x0, x1, 0.004, 1)
        soften(plate, 0.0024, 1)
        p.skin([plate])
        with p.on("+x" if s > 0 else "-x", (s * 0.0375, y, 0.018)) as q:
            for k in range(4):                                                 # Schlitze, durch die man das Kupfer sieht
                q.quads([(0.0, -0.0120 + k * 0.0080, 0.0400, 0.0036)], "spring", 0.0004)
            for a in (-0.0350, 0.0350):
                for b in (-0.0170, 0.0170):
                    q.cyl((a, b, 0.0004), 0.0034, 0.0014, "steel", "z", seg=6, r=0.0)
        for b in (-1, 1):
            p.box((s * 0.0265, y + b * 0.0215 - 0.001, 0.0770), (0.0160, 0.0150, 0.0160), "rack_dark", 0.0045, seg=1)
    # Anzeige hinten: Drehmoment als Bogen und Zahl
    p.cyl((0, y - 0.001, 0.0835), 0.0215, 0.0060, "rack_dark", "z", seg=20, r=0.0)
    with p.on("+z", (0, y - 0.001, 0.0866)) as q:
        q.plate(circle(0, 0, 0.0182, 18), "ink", 0.0, 0.0004)
        for k in range(11):
            a = math.radians(215 - k * 25)
            mat = "led" if k < 7 else ("tape" if k < 9 else "rear")
            q.box((math.cos(a) * 0.0145, math.sin(a) * 0.0145, 0.0006), (0.0046, 0.0026, 0.0008), mat, 0.0, rot=(0, 0, a))
        yard.digits(q, "90", -0.0068, 0.0002, 0.0095, "white", 0.0010)
    # Getriebe aus Stahl mit Kühlrippen, Lichtring, schweres Futter
    p.turned([(-0.0700, 0.0), (-0.0700, 0.0285), (-0.0680, 0.0305), (-0.0340, 0.0350), (-0.0300, 0.0350), (-0.0300, 0.0)], "steel", (0, y, 0), seg=20)
    for z, r in ((-0.0400, 0.0365), (-0.0600, 0.0335)):
        p.turned([(z - 0.0030, 0.0300), (z, r), (z + 0.0030, 0.0300)], "engine", (0, y, 0), seg=20)
    p.torus((0, y, -0.0712), 0.0262, 0.0030, "light", seg=20, sides=5)
    p.turned([(-0.0690, 0.0), (-0.0690, 0.0240), (-0.0720, 0.0262), (-0.0900, 0.0255), (-0.0930, 0.0235), (-0.0930, 0.0)], "rack_dark", (0, y, 0), seg=20)
    ring_of(p, 12, 0.0258, y, -0.0810, (0.0024, 0.0046, 0.0140), "steel")
    p.turned([(-0.0925, 0.0), (-0.0925, 0.0205), (-0.1000, 0.0190), (-0.1100, 0.0120), (-0.1115, 0.0090), (-0.1115, 0.0)], "steel", (0, y, 0), seg=20)
    p.rod((0, y, -0.1090), (0, y, -0.1230), 0.0060, "engine", seg=6, r=0.0014)
    # Zusatzgriff: Schelle am Getriebe, Gummigriff nach links unten
    p.torus((0, y, -0.0500), 0.0368, 0.0052, "rack_dark", seg=20, sides=5)
    a, b = Vector((-0.0340, y - 0.0080, -0.0500)), Vector((-0.0810, y - 0.0235, -0.0500))
    d = (b - a).normalized()
    p.rod(a, a + d * 0.0120, 0.0080, "steel", seg=12, r=0.0015)
    p.rod(a + d * 0.0100, b - d * 0.0035, 0.0118, "ink", seg=12, r=0.003)
    for k in range(3):
        c = a + d * (0.0185 + k * 0.0085)
        p.rod(c - d * 0.0016, c + d * 0.0016, 0.0130, "tint", seg=12, r=0.0)
    p.rod(b - d * 0.0060, b, 0.0140, "ink", seg=12, r=0.0024)

    neck = slab([(-0.024, 0.060), (0.064, 0.060), (0.058, 0.012), (0.000, 0.012)], "tint", Z, Y, X, -0.0235, 0.0235, 0.012, 3)
    soften(neck, 0.005, 1)
    p.skin([neck])
    grip = [(0, 0.030, 0.028), (0, 0.005, 0.0315), (0, -0.030, 0.0390), (0, -0.066, 0.0480)]
    p.tube(grip, 0.0250, "ink", seg=14, flat=0.78)
    for k in range(5):
        t = 0.010 - k * 0.0145
        p.box((0, t, 0.0560 - (t - 0.008) * 0.215), (0.0210, 0.0056, 0.0054), "tint", 0.0, rot=(-0.22, 0, 0))
    p.box((0, 0.0120, 0.0010), (0.0170, 0.0380, 0.0190), "ind_red", 0.006, rot=(-0.12, 0, 0))    # Abzug
    p.box((0, 0.0340, 0.0170), (0.0540, 0.0090, 0.0140), "steel", 0.003, seg=1)
    # Bügel vor dem Griff: schützt die Finger (dahinter muss einer am Abzug Platz haben)
    p.tube([(0, 0.0420, -0.0360), (0, 0.0180, -0.0510), (0, -0.0250, -0.0510), (0, -0.0560, -0.0370), (0, -0.0730, -0.0080)], 0.0068, "rack_dark", seg=8, flat=1.5)
    # Akku: hoher Block mit Stahlkufe, Warnstreifen und Anzeige auf beiden Seiten
    p.box((0, -0.0660, 0.0460), (0.0760, 0.0150, 0.1060), "tint", 0.0065)
    p.box((0, -0.0940, 0.0460), (0.0860, 0.0470, 0.1160), "rack_dark", 0.0110)
    p.box((0, -0.1195, 0.0460), (0.0700, 0.0070, 0.1000), "steel", 0.0022, seg=1)
    for s in (-1, 1):
        with p.on("+x" if s > 0 else "-x", (s * 0.0433, -0.0950, 0.0460)) as q:
            q.quads([(0, 0, 0.0760, 0.0170)], "tint", 0.0)
            yard.stripes(q, 0, 0, 0.0760, 0.0170, 5, "ink", 0.0004, 0.8)
    for name, z in (("-z", -0.0121), ("+z", 0.1041)):
        with p.on(name, (0, -0.0940, z)) as q:
            q.plate(rect(0, 0, 0.0560, 0.0170), "ink", -0.0010, 0.0010, r=0.005)
            for k in range(5):
                q.box((-0.0200 + k * 0.0100, 0, 0.0012), (0.0068, 0.0084, 0.0012), "led", 0.0)
    p.build()


# --- Cuttermesser -------------------------------------------------------------------------------

def blade(p, y, z0, z1, w, notch=True):
    """Trapezklinge, Schneide unten rechts abgeschrägt."""
    t = 0.0012
    p.merge(lib.prism([(-w, z0), (w, z0), (w, z1 + 0.012), (-w, z1)], X, Z, Y, y - t, y + t), "white")
    p.merge(lib.prism([(w, z0), (w - 0.0030, z0), (w - 0.0030, z1 + 0.0100), (w, z1 + 0.0120)], X, Z, Y, y - t - 0.0002, y + t + 0.0002), "steel")
    if notch:
        p.box((0, y + t, z0 - 0.0050), (0.0050, 0.0004, 0.0050), "steel", 0.0)


def cutter_pro():
    """Profi: Trapezklinge in einem Gehäuse aus Metall, Gummieinlagen, Schnellwechsel-Knopf. 0,042 × 0,036 × 0,17."""
    p = Model("cuttermesser_profi")
    half = [(-0.0130, 0.0790), (-0.0180, 0.0560), (-0.0175, 0.0280), (-0.0160, 0.0000), (-0.0165, -0.0260), (-0.0120, -0.0460)]
    body = slab(half + [(-x, z) for x, z in reversed(half)], "tint", X, Z, Y, -0.0130, 0.0090, 0.007, 3)
    cut(body, slab(rect(0, 0.0070, 0.0135, 0.0700), "ink", X, Z, Y, 0.0050, 0.0200, 0.0060, 3), "DIFFERENCE")
    soften(body, 0.0036)
    p.skin([body])
    # Gummi an den Flanken und am Bauch
    for s in (-1, 1):
        for k in range(6):
            z = 0.0060 + k * 0.0085
            p.box((s * (0.0168 + 0.0008 * min(k, 3)), -0.0020, z), (0.0050, 0.0130, 0.0056), "ink", 0.0018, seg=1)
    p.box((0, -0.0135, 0.0250), (0.0240, 0.0060, 0.0720), "ink", 0.0026, seg=1)
    # Stahlnase mit zwei Schrauben, daraus schaut die Klinge
    nose = [(-0.0142, -0.0350), (-0.0110, -0.0560), (0.0110, -0.0560), (0.0142, -0.0350)]
    tip = slab(nose, "steel", X, Z, Y, -0.0100, 0.0078, 0.0040, 2)
    soften(tip, 0.0022)
    p.skin([tip])
    with p.on("+y", (0, 0.0078, -0.0440)) as q:
        for s in (-1, 1):
            q.screw(s * 0.0072, 0, 0.0024, "engine", z=-0.0002, h=0.0008)
    blade(p, -0.0010, -0.0500, -0.0835, 0.0085)
    # Schieber mit Rasten, gelber Knopf für den Klingenwechsel
    p.box((0, 0.0100, -0.0080), (0.0185, 0.0100, 0.0260), "ink", 0.0036)
    for k in range(3):
        p.box((0, 0.0152, -0.0150 + k * 0.0070), (0.0140, 0.0018, 0.0032), "tape", 0.0006, seg=1)
    p.cyl((0, 0.0090, 0.0500), 0.0064, 0.0060, "tape", "y", seg=16, r=0.0014)
    ribbon(p, [(0, 0.0085, 0.0740), (0, 0.0150, 0.0720), (0, 0.0165, 0.0620), (0, 0.0140, 0.0300), (0, 0.0160, 0.0250)], 0.0090, 0.0016, "steel")
    p.torus((0, -0.0010, 0.0800), 0.0052, 0.0016, "steel", axis="y", seg=14, sides=5)       # Öse
    p.build()


def cutter_industrial():
    """Industrie: Akku-Rollmesser mit Zahnscheibe und Schutzhaube. 0,066 × 0,10 × 0,23. „Blade“ dreht um x."""
    p = Model("cuttermesser_industrie")
    # Griff: runde Tonne, hinten der Akku, vorn das Getriebe
    p.turned([(-0.0300, 0.0), (-0.0300, 0.0215), (-0.0240, 0.0240), (0.0000, 0.0235), (0.0300, 0.0215), (0.0560, 0.0225), (0.0620, 0.0225), (0.0620, 0.0)],
             "tint", (0, 0.006, 0), seg=22)
    for k in range(3):
        z = 0.0040 + k * 0.0165
        p.turned([(z - 0.0055, 0.0205), (z - 0.0035, 0.0246), (z + 0.0035, 0.0246), (z + 0.0055, 0.0205)], "ink", (0, 0.006, 0), seg=20)
    p.turned([(0.0610, 0.0), (0.0610, 0.0240), (0.0640, 0.0255), (0.0980, 0.0250), (0.1050, 0.0215), (0.1070, 0.0160), (0.1070, 0.0)],
             "rack_dark", (0, 0.006, 0), seg=22)
    with p.on("+z", (0, 0.006, 0.1070)) as q:                                  # Ladeanzeige: sieht man in der Hand
        for k in range(8):
            a = math.tau * k / 8 + math.pi / 2
            q.box((math.cos(a) * 0.0110, math.sin(a) * 0.0110, 0.0003), (0.0050, 0.0040, 0.0010), "led" if k < 6 else "dark", 0.0, rot=(0, 0, a))
        tech.bolt(q, 0, 0, 0.0115, "tape", 1)
    p.box((0, 0.0300, 0.0170), (0.0150, 0.0080, 0.0300), "ink", 0.0034)        # Schalter
    p.box((0, 0.0342, 0.0120), (0.0110, 0.0040, 0.0120), "ind_red", 0.0018, seg=1)
    # Kopf aus Stahl, rechts neben der Scheibe
    head = slab([(-0.0980, -0.0260), (-0.1000, 0.0020), (-0.0800, 0.0230), (-0.0400, 0.0290), (-0.0260, 0.0260), (-0.0260, -0.0140), (-0.0500, -0.0260)],
                "steel", Z, Y, X, -0.0010, 0.0200, 0.008, 3)
    soften(head, 0.0036)
    p.skin([head])
    p.cyl((0.0200, -0.0060, -0.0700), 0.0130, 0.0070, "rack_dark", "x", seg=18, r=0.0016)
    p.cyl((0.0240, -0.0060, -0.0700), 0.0070, 0.0030, "tape", "x", seg=6, r=0.0006)
    with p.on("+x", (0.0200, 0.0100, -0.0480)) as q:
        q.screw(0, 0, 0.0032, "engine", h=0.0010)
        q.screw(-0.0060, -0.0260, 0.0032, "engine", h=0.0010)
    # Schutzhaube über der Scheibe
    c, outer, inner = (-0.0060, -0.0700), 0.0420, 0.0360
    a0, a1 = math.radians(-12), math.radians(196)                              # Winkel in der z-y-Ebene
    arc = [(a0 + (a1 - a0) * k / 16) for k in range(17)]
    hood = [(c[1] + outer * math.cos(t), c[0] + outer * math.sin(t)) for t in arc] + [(c[1] + inner * math.cos(t), c[0] + inner * math.sin(t)) for t in reversed(arc)]
    rim = slab(hood, "tint", Z, Y, X, -0.0165, 0.0010, 0.0)
    soften(rim, 0.0014, 1)
    p.skin([rim])
    disc = [(c[1] + (outer - 0.001) * math.cos(t), c[0] + (outer - 0.001) * math.sin(t)) for t in arc]
    p.skin([slab(disc, "tint", Z, Y, X, -0.0010, 0.0010, 0.0)])
    # Gleitschuh vorn unten führt die Scheibe unter das Klebeband
    p.box((-0.0040, -0.0460, -0.0800), (0.0300, 0.0036, 0.0520), "steel", 0.0014, seg=1)
    p.box((0.0080, -0.0360, -0.0900), (0.0060, 0.0220, 0.0100), "steel", 0.0016, seg=1)
    p.box((-0.0040, -0.0440, -0.1075), (0.0220, 0.0030, 0.0070), "steel", 0.0010, rot=(0.5, 0, 0), seg=1)
    p.build()

    d = Model("Blade", origin=(-0.0085, -0.0060, -0.0700), parent="cuttermesser_industrie")
    teeth = 18
    outline = []
    for k in range(teeth):
        a = math.tau * k / teeth
        outline.append((-0.0700 + 0.0345 * math.cos(a), -0.0060 + 0.0345 * math.sin(a)))
        outline.append((-0.0700 + 0.0305 * math.cos(a + 0.16), -0.0060 + 0.0305 * math.sin(a + 0.16)))
    d.merge(lib.prism(outline, Z, Y, X, -0.0098, -0.0072), "white")
    d.cyl((-0.0102, -0.0060, -0.0700), 0.0200, 0.0010, "engine", "x", seg=20, r=0.0)
    d.cyl((-0.0112, -0.0060, -0.0700), 0.0080, 0.0030, "tape", "x", seg=6, r=0.0006)
    d.build()


# --- Antistatik ---------------------------------------------------------------------------------

def strap_pro():
    """Profi: breites Armband mit Dauerüberwachung (Anzeige, Leuchte) und Goldkontakten. 0,12 × 0,042 × 0,13."""
    p = Model("antistatik_profi")
    c = (0, 0, 0.004)
    p.turned([(-0.0165, 0.0350), (0.0165, 0.0350), (0.0180, 0.0370), (0.0165, 0.0400), (-0.0165, 0.0400), (-0.0180, 0.0370)], "tint", c, "y", 36)
    p.turned([(-0.0150, 0.0335), (0.0150, 0.0335), (0.0150, 0.0356), (-0.0150, 0.0356)], "ink", c, "y", 36)      # Futter
    for y in (-0.0110, 0.0110):                                                # leitfähige Goldfäden
        p.turned([(y - 0.0016, 0.0390), (y + 0.0016, 0.0390), (y + 0.0016, 0.0408), (y - 0.0016, 0.0408)], "tape", c, "y", 36)
    for s in (-1, 1):                                                          # Schließe an der Seite
        p.box((s * 0.0405, 0, 0.0040), (0.0060, 0.0300, 0.0170), "steel", 0.0022, seg=1)
        p.box((s * 0.0440, 0, 0.0040), (0.0040, 0.0140, 0.0080), "ink", 0.0016, seg=1)
    # Überwachung zum Träger hin: Anzeige „0 V“ und grüner Balken
    p.box((0, 0.0010, 0.0490), (0.0500, 0.0360, 0.0160), "rack_dark", 0.0060, seg=3)
    p.box((0, 0.0010, 0.0425), (0.0560, 0.0300, 0.0120), "tint", 0.0050)
    with p.on("+z", (0, 0.0010, 0.0571)) as q:
        q.plate(rect(0, 0.0010, 0.0420, 0.0270), "ink", -0.0010, 0.0006, r=0.0035)
        x = yard.digits(q, "0", -0.0130, 0.0040, 0.0140, "led", 0.0009)
        yard.digits(q, "V", x + 0.0040, 0.0040, 0.0140, "led", 0.0009)
        for k in range(5):
            q.quads([(-0.0140 + k * 0.0070, -0.0085, 0.0052, 0.0034)], "led" if k < 4 else "dark", 0.0009)
    p.box((0.0215, 0.0185, 0.0500), (0.0060, 0.0050, 0.0080), "ind_red", 0.0018, seg=1)       # Taster
    # Druckknopf, Spiralkabel und vergoldeter Erdungsstecker nach vorn
    p.box((0, 0, -0.0375), (0.0320, 0.0280, 0.0070), "engine", 0.0028)
    p.turned([(-0.0460, 0.0), (-0.0460, 0.0062), (-0.0445, 0.0080), (-0.0390, 0.0080), (-0.0390, 0.0)], "tape", (0, 0, 0), seg=16)
    coil = [(0.0, -0.0010, -0.0450), (0.0, -0.0050, -0.0530)]
    coil += yard.helix((-0.0040, -0.0095, -0.0560), 0.0058, -0.0044, 6.5, 9, "x", math.pi / 2)
    end = Vector(coil[-1])
    coil.append((end.x - 0.0050, -0.0090, -0.0560))
    p.tube(coil, 0.0016, "ink", seg=5)
    x = end.x - 0.0040
    p.rod((x, -0.0090, -0.0560), (x - 0.0130, -0.0090, -0.0560), 0.0052, "ink", seg=12, r=0.0014)
    p.rod((x - 0.0120, -0.0090, -0.0560), (x - 0.0230, -0.0090, -0.0560), 0.0030, "tape", seg=10, r=0.0010)
    p.build()


# --- Messen, sichern, löschen (Etappen 3 und 4, noch ohne Spielfunktion) ------------------------------

def multimeter():
    """Messgerät mit Gummihülle, Drehschalter und zwei Prüfspitzen; Anzeige zum Benutzer (+Z). 0,11 × 0,20 × 0,06."""
    p = Model("multimeter")
    half = [(-0.040, 0.092), (-0.043, 0.060), (-0.036, 0.000), (-0.038, -0.090)]
    outline = half + [(-x, y) for x, y in reversed(half)]
    shell = slab(outline, "ind_yellow", X, Y, Z, -0.0170, 0.0110, 0.016, 4)
    soften(shell, 0.0055)
    p.skin([shell])
    p.skin([slab(lib.inset(outline, -0.0068), "rack_dark", X, Y, Z, 0.0060, 0.0140, 0.012, 4)])
    for y in (-0.055, -0.030, 0.045):                                          # Griffrillen der Hülle
        for s in (-1, 1):
            p.box((s * (0.0385 if y < 0.03 else 0.0425), y, -0.0040), (0.0050, 0.0120, 0.0200), "ink", 0.0018, seg=1)
    with p.on("+z", (0, 0, 0.0140)) as q:
        q.plate(rect(0, 0.0580, 0.0620, 0.0400), "ink", -0.001, 0.0012, r=0.005)
        q.plate(rect(0, 0.0580, 0.0560, 0.0340), "ind_lcd", 0.0010, 0.0016, r=0.003)
        yard.digits(q, "230.4", -0.0245, 0.0570, 0.0190, "ink", 0.0020, 0.36)
        tech.bolt(q, 0.0215, 0.0690, 0.0080, "ink", 4)
        q.plate(circle(0, -0.0050, 0.0270, 28), "ink", 0.0, 0.0010)
        for k in range(12):                                                    # Skala: Spannung gelb, Strom rot, Ohm grün
            a = math.radians(210 - k * 21.8)
            q.box((math.cos(a) * 0.0235, -0.0050 + math.sin(a) * 0.0235, 0.0012), (0.0044, 0.0018, 0.0006), "tape" if k < 5 else ("ind_red" if k < 8 else "led"), 0.0, rot=(0, 0, a))
        q.cyl((0, -0.0050, 0.0050), 0.0165, 0.0090, "dark", "z", seg=24, r=0.0020)
        q.box((-0.0040, 0.0020, 0.0100), (0.0075, 0.0260, 0.0050), "white", 0.0022, rot=(0, 0, 0.52), seg=1)
        for k, mat in enumerate(("ink", "ind_red", "ink")):                    # Buchsen
            x = -0.0220 + k * 0.0220
            q.torus((x, -0.0640, 0.0010), 0.0062, 0.0018, mat if mat != "ink" else "engine", seg=12, sides=4)
            q.plate(circle(x, -0.0640, 0.0046, 12), "ink", 0.0, 0.0008)
        for x in (-0.0200, 0.0, 0.0200):
            q.box((x, 0.0305, 0.0010), (0.0120, 0.0062, 0.0030), "engine", 0.0012, seg=1)
    # Messleitungen: aus den Buchsen im Bogen zu den Prüfspitzen an den Seiten
    for s, mat, x in ((-1, "ink", -0.0220), (1, "ind_red", 0.0)):
        p.rod((x, -0.0640, 0.0140), (x, -0.0640, 0.0220), 0.0050, mat, seg=10, r=0.001)
        p.tube(yard.curve([(x, -0.0640, 0.0200), (x, -0.0680, 0.0275), (x + s * 0.0040, -0.0790, 0.0270), (s * 0.0290, -0.0900, 0.0230), (s * 0.0420, -0.0890, 0.0140),
                       (s * 0.0475, -0.0780, 0.0060), (s * 0.0480, -0.0600, 0.0030)], 3), 0.0021, mat, seg=5)
        p.rod((s * 0.0480, -0.0640, 0.0030), (s * 0.0480, 0.0050, 0.0030), 0.0048, mat, seg=10, r=0.0016)
        p.cyl((s * 0.0480, 0.0060, 0.0030), 0.0070, 0.0030, mat, "y", seg=12, r=0.0008)
        p.rod((s * 0.0480, 0.0070, 0.0030), (s * 0.0480, 0.0320, 0.0030), 0.0016, "steel", seg=6, r=0.0006)
    p.build()


def lashing():
    """Spanngurt: aufgerolltes Band, Ratsche mit Hebel, Spitzhaken. 0,30 × 0,12 × 0,14."""
    p = Model("spanngurt")
    # Rolle liegt rechts, Achse längs z
    c = (0.080, 0.0, 0.0)
    spiral = []
    for i in range(5 * 22 + 1):
        a = math.tau * i / 22
        r = 0.0200 + 0.0066 * i / 22
        spiral.append((0, c[1] + r * math.sin(a), c[0] + r * math.cos(a)))
    tail = [(0, -0.0555, 0.0620), (0, -0.0560, 0.0200), (0, -0.0480, -0.0200), (0, -0.0330, -0.0500)]
    with p.placed(Matrix.Rotation(-math.pi / 2, 4, "Y")) as q:                  # Band läuft in der x-y-Ebene
        ribbon(q, [(0, y, -z) for _x, y, z in spiral[: 5 * 22 - 5]], 0.0500, 0.0036, "ind_orange")
        r = 0.0200 + 0.0066 * 4.77
        a = math.tau * 4.77
        start = (0, r * math.sin(a), -(c[0] + r * math.cos(a)))
        ribbon(q, [start, (0, -0.0545, -0.0600)] + [(0, y, -z) for _x, y, z in tail[1:]], 0.0500, 0.0036, "ind_orange")
    for z in (-0.0170, 0.0170):                                                # Webstreifen auf dem äußeren Band
        with p.placed(Matrix.Rotation(-math.pi / 2, 4, "Y")) as q:
            band = [(z, y, -x) for _x, y, x in [(0, c[1] + (0.0200 + 0.0066 * i / 22 + 0.0022) * math.sin(math.tau * i / 22),
                                                 c[0] + (0.0200 + 0.0066 * i / 22 + 0.0022) * math.cos(math.tau * i / 22)) for i in range(4 * 22 - 6, 5 * 22 - 8)]]
            ribbon(q, band, 0.0040, 0.0012, "ink")
    # Ratsche: zwei Wangen, Wickelwelle, Zahnräder, Hebel
    for s in (-1, 1):
        z = s * 0.0310
        p.merge(lib.prism(lib.rounded([(-0.1050, -0.0400), (-0.0200, -0.0400), (-0.0200, -0.0180), (-0.0450, 0.0020), (-0.0800, 0.0020), (-0.1050, -0.0180)], 0.008, 3),
                          X, Y, Z, z - 0.0016, z + 0.0016), "steel")
        gear = []
        for k in range(12):
            a = math.tau * k / 12
            gear += [(-0.0620 + 0.0185 * math.cos(a), -0.0180 + 0.0185 * math.sin(a)), (-0.0620 + 0.0145 * math.cos(a + 0.12), -0.0180 + 0.0145 * math.sin(a + 0.12))]
        p.merge(lib.prism(gear, X, Y, Z, s * 0.0345 - 0.0014, s * 0.0345 + 0.0014), "ind_zinc")
        lever = [(-0.0700, -0.0260), (-0.0540, -0.0260), (-0.0440, 0.0100), (-0.0980, 0.0540), (-0.1100, 0.0460), (-0.0660, 0.0040)]
        p.merge(lib.prism(lib.rounded(lever, 0.006, 3), X, Y, Z, s * 0.0380 - 0.0016, s * 0.0380 + 0.0016), "steel")
    p.rod((-0.0620, -0.0180, -0.0430), (-0.0620, -0.0180, 0.0430), 0.0080, "engine", seg=14, r=0.0015)
    p.rod((-0.1030, 0.0490, -0.0440), (-0.1030, 0.0490, 0.0440), 0.0110, "ink", seg=14, r=0.003)
    for k in range(5):
        z = -0.0280 + k * 0.0140
        p.rod((-0.1030, 0.0490, z - 0.0018), (-0.1030, 0.0490, z + 0.0018), 0.0124, "ind_orange", seg=14, r=0.0)
    p.rod((-0.0880, -0.0300, -0.0330), (-0.0880, -0.0300, 0.0330), 0.0050, "steel", seg=10, r=0.0)
    p.box((-0.0620, -0.0180, 0.0), (0.0230, 0.0220, 0.0480), "ind_orange", 0.0080)            # Lagen auf der Welle
    # Kurzes Ende mit Doppelhaken
    p.box((-0.1050, -0.0350, 0.0), (0.0400, 0.0040, 0.0480), "ind_orange", 0.0010, seg=1)
    for s in (-1, 1):
        p.tube([(-0.1180, -0.0360, s * 0.0230), (-0.1330, -0.0370, s * 0.0170), (-0.1430, -0.0420, s * 0.0110), (-0.1450, -0.0520, s * 0.0090),
                (-0.1380, -0.0590, s * 0.0090), (-0.1280, -0.0560, s * 0.0090)], 0.0036, "ind_zinc", seg=7)
    p.rod((-0.1180, -0.0360, -0.0250), (-0.1180, -0.0360, 0.0250), 0.0036, "ind_zinc", seg=8, r=0.0)
    p.build()


def extinguisher():
    """Feuerlöscher mit Hebelarmatur, Manometer und Schlauch. 0,24 × 0,58 × 0,20."""
    p = Model("feuerloescher")
    p.turned([(-0.2880, 0.0), (-0.2880, 0.0840), (-0.2840, 0.0880), (-0.2560, 0.0880), (-0.2520, 0.0850), (-0.2520, 0.0)], "ink", axis="y", seg=28)
    p.turned([(-0.2560, 0.0), (-0.2560, 0.0800), (-0.2500, 0.0835), (0.1050, 0.0835), (0.1350, 0.0780), (0.1600, 0.0620), (0.1760, 0.0400), (0.1800, 0.0300), (0.1800, 0.0)],
             "ind_red", axis="y", seg=28)
    p.turned([(0.1760, 0.0), (0.1760, 0.0300), (0.1820, 0.0310), (0.1980, 0.0310), (0.2020, 0.0270), (0.2020, 0.0)], "ind_zinc", axis="y", seg=20)
    p.box((0, 0.2140, 0.0040), (0.0340, 0.0360, 0.0560), "ink", 0.0070)
    # Hebel: unten der feste Tragegriff, darüber der Auslöser
    for s, y0, y1, mat, z1 in ((0, 0.2220, 0.2300, "ink", 0.0960), (1, 0.2400, 0.2820, "ind_red", 0.0900)):
        outline = [(-0.0180, y0 - 0.006), (0.0100, y0 - 0.006), (z1 - 0.010, y1 - 0.007), (z1, y1 - 0.002), (z1 - 0.004, y1 + 0.006), (0.0200, y0 + 0.009), (-0.0180, y0 + 0.007)]
        lever = slab(outline, mat, Z, Y, X, -0.0120, 0.0120, 0.003, 2)
        soften(lever, 0.0028)
        p.skin([lever])
    p.torus((0.0230, 0.2380, 0.0140), 0.0130, 0.0022, "tape", axis="x", seg=16, sides=6)        # Sicherungsring
    p.rod((-0.0180, 0.2340, 0.0050), (0.0230, 0.2340, 0.0050), 0.0026, "tape", seg=8, r=0.0)
    # Manometer nach vorn
    p.cyl((0, 0.2120, -0.0290), 0.0180, 0.0140, "ind_zinc", "z", seg=22, r=0.0020)
    with p.on("-z", (0, 0.2120, -0.0361)) as q:
        q.plate(circle(0, 0, 0.0150, 20), "white", 0.0, 0.0003)
        for k in range(7):
            a = math.radians(210 - k * 40)
            q.box((math.cos(a) * 0.0115, math.sin(a) * 0.0115, 0.0005), (0.0040, 0.0036, 0.0004), "ind_red" if k in (0, 1, 6) else "grass", 0.0, rot=(0, 0, a))
        q.box((0.0010, 0.0036, 0.0009), (0.0016, 0.0120, 0.0004), "ink", 0.0, rot=(0, 0, 0.25))
    # Schlauch mit Düse, seitlich im Halter
    p.rod((0.0140, 0.2100, 0.0), (0.0330, 0.2100, 0.0), 0.0100, "ind_zinc", seg=12, r=0.0015)
    hose = [(0.0300, 0.2100, 0.0), (0.0620, 0.2060, 0.0), (0.0900, 0.1850, -0.0020), (0.1040, 0.1450, -0.0040), (0.1080, 0.0900, -0.0040), (0.1070, 0.0200, -0.0040)]
    p.tube(yard.curve(hose, 4), 0.0095, "ink", seg=10)
    p.turned([(-0.1400, 0.0), (-0.1400, 0.0150), (-0.1360, 0.0165), (-0.0200, 0.0110), (0.0240, 0.0120), (0.0300, 0.0110), (0.0300, 0.0)], "ink", (0.1070, 0, -0.0040), "y", seg=16)
    p.box((0.0920, -0.0500, -0.0040), (0.0260, 0.0200, 0.0220), "dark", 0.0050, seg=1)
    # Schild: Flamme und drei Bedienschritte
    y0, y1, r = -0.1500, 0.0850, 0.0842
    _wrap(p, "white", r, -0.95, 0.95, y0, y1)
    _wrap(p, "ind_red", r + 0.0006, -0.95, 0.95, y1 - 0.0600, y1 - 0.0560)
    flame = [(0.0, -0.034), (0.016, -0.030), (0.024, -0.014), (0.020, 0.002), (0.012, 0.012), (0.012, 0.000), (0.004, 0.012), (0.004, 0.034), (-0.010, 0.018), (-0.020, 0.000), (-0.024, -0.016), (-0.015, -0.030)]
    _decal(p, [(x, y + 0.0180 - 0.0300) for x, y in flame], "ind_red", r + 0.0010)
    _decal(p, [(x * 0.5, y * 0.5 - 0.0220) for x, y in flame], "tape", r + 0.0016)
    for k in range(3):
        _decal(p, rect(-0.0440, -0.0760 - k * 0.0240, 0.0130, 0.0130), "ink", r + 0.0010)
        _decal(p, rect(0.0140, -0.0730 - k * 0.0240, 0.0800, 0.0044), "ink", r + 0.0010)
        _decal(p, rect(0.0040, -0.0810 - k * 0.0240, 0.0600, 0.0036), "engine", r + 0.0010)
    _decal(p, rect(0, 0.0560, 0.0900, 0.0160), "ind_red", r + 0.0010)
    p.build()


def _wrap(p, mat, r, a0, a1, y0, y1, n=18):
    """Aufkleber auf einem Zylinder um y, Mitte vorn (-Z)."""
    import bmesh
    bm = bmesh.new()
    cols = []
    for k in range(n + 1):
        a = a0 + (a1 - a0) * k / n
        cols.append([bm.verts.new((-r * math.sin(a), y, -r * math.cos(a))) for y in (y0, y1)])
    for a, b in zip(cols, cols[1:]):
        bm.faces.new((a[0], b[0], b[1], a[1]))
    bm.normal_update()
    if bm.faces[:][n // 2].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm, mat)


def _decal(p, poly, mat, r):
    """Kleine flache Form (x nach rechts für den Betrachter von vorn), auf den Zylinder gebogen."""
    import bmesh
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x, y, 0)) for x, y in poly])
    x0, x1 = min(x for x, _y in poly), max(x for x, _y in poly)
    for k in range(1, int((x1 - x0) / 0.012) + 1):                              # in Streifen teilen, damit sich die Form biegt
        lib.slice_at(bm, X, x0 + k * 0.012)
    for v in bm.verts:
        a = v.co.x / r
        v.co.z, v.co.x = -r * math.cos(a), -r * math.sin(a)
    bm.normal_update()
    if bm.faces[:][0].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    p.merge(bm, mat)


def cable_reel():
    """Kabeltrommel im Rohrgestell, vier Dosen auf der Vorderseite (-Z). 0,36 × 0,46 × 0,30."""
    p = Model("kabeltrommel")
    c = (0, -0.0150, 0.0)
    # Trommel: zwei Scheiben, dazwischen das aufgewickelte Kabel mit sichtbaren Lagen
    for z0, z1, mat in ((-0.0900, -0.0780, "ink"), (0.0700, 0.0800, "ink")):
        p.turned([(z0, 0.0), (z0, 0.1600), (z0 + 0.002, 0.1640), (z1 - 0.002, 0.1640), (z1, 0.1600), (z1, 0.0)], mat, c, seg=32)
    wind = [(-0.0790, 0.0)]
    n = 6
    for k in range(n):
        z = -0.0780 + 0.1480 * k / n
        w = 0.1480 / n
        wind += [(z + 0.0005, 0.1260), (z + w * 0.25, 0.1330), (z + w * 0.75, 0.1330)]
    wind += [(0.0705, 0.1260), (0.0705, 0.0)]
    p.turned(wind, "ind_orange", c, seg=24)
    # Dosenfeld mit Klappdeckeln, Kontrollleuchte, Schutzschalter
    p.cyl((c[0], c[1], -0.0960), 0.1120, 0.0140, "ind_yellow", "z", seg=32, r=0.0040)
    with p.on("-z", (c[0], c[1], -0.1030)) as q:
        for k in range(4):
            a = math.tau * k / 4 + math.pi / 4
            x, y = 0.0620 * math.cos(a), 0.0620 * math.sin(a)
            q.cyl((x, y, 0.0030), 0.0290, 0.0080, "ink", "z", seg=18, r=0.0)
            if k == 1:                                                         # eine Dose steht offen
                q.plate(circle(x, y, 0.0215, 18), "dark", 0.0060, 0.0074)
                q.quads([(x - 0.0085, y, 0.0050, 0.0050), (x + 0.0085, y, 0.0050, 0.0050)], "ink", 0.0078)
                q.box((x, y + 0.0330, 0.0190), (0.0500, 0.0050, 0.0420), "ind_blue", 0.0022, rot=(0.25, 0, 0), seg=1)
            else:
                q.cyl((x, y, 0.0085), 0.0250, 0.0050, "ind_blue", "z", seg=18, r=0.0)
                q.box((x, y - 0.0230, 0.0095), (0.0160, 0.0080, 0.0040), "ind_blue", 0.0012, seg=1)
        q.cyl((0, 0, 0.0030), 0.0150, 0.0060, "ind_red", "z", seg=16, r=0.0018)
        q.box((0.0, 0.0920, 0.0020), (0.0140, 0.0080, 0.0050), "led", 0.0012, seg=1)
    # Kurbel hinten
    p.rod((c[0], c[1], 0.0780), (c[0], c[1], 0.1050), 0.0120, "steel", seg=14, r=0.002)
    p.box((c[0] + 0.0480, c[1] + 0.0280, 0.1050), (0.1300, 0.0170, 0.0070), "steel", 0.0024, rot=(0, 0, 0.52), seg=1)
    p.rod((c[0] + 0.0960, c[1] + 0.0560, 0.1050), (c[0] + 0.0960, c[1] + 0.0560, 0.1460), 0.0110, "ind_red", seg=12, r=0.003)
    # Rohrgestell: ein Bügel je Seite, unten Füße, oben der Tragegriff
    for z in (-0.1180, 0.1180):
        frame = [(-0.1650, -0.2170, z), (-0.1450, -0.2170, z), (-0.1150, -0.1700, z * 0.98), (-0.0500, 0.1500, z * 0.9), (-0.0300, 0.1900, z * 0.8), (0.0300, 0.1900, z * 0.8),
                 (0.0500, 0.1500, z * 0.9), (0.1150, -0.1700, z * 0.98), (0.1450, -0.2170, z), (0.1650, -0.2170, z)]
        p.tube(yard.curve(frame, 2), 0.0090, "ind_zinc", seg=7)
        for s in (-1, 1):
            p.rod((s * 0.1480, -0.2170, z), (s * 0.1740, -0.2170, z), 0.0125, "ink", seg=8, r=0.0)
    for s in (-1, 1):
        p.rod((s * 0.1250, -0.1880, -0.1150), (s * 0.1250, -0.1880, 0.1150), 0.0085, "ind_zinc", seg=8, r=0.0)
    p.rod((0, 0.1980, -0.0980), (0, 0.1980, 0.0980), 0.0085, "ind_zinc", seg=8, r=0.0)
    p.rod((0, 0.2000, -0.0650), (0, 0.2000, 0.0650), 0.0170, "ink", seg=14, r=0.005)
    p.rod((c[0], c[1], -0.1080), (c[0], c[1], 0.1120), 0.0085, "steel", seg=10, r=0.0)
    # Loses Kabelende mit Stecker
    p.tube(yard.curve([(0.1290, c[1] - 0.020, 0.0300), (0.1420, -0.0900, 0.0400), (0.1500, -0.1600, 0.0500), (0.1320, -0.2060, 0.0620), (0.0900, -0.2130, 0.0560)], 4), 0.0075, "ind_orange", seg=8)
    p.rod((0.0950, -0.2110, 0.0570), (0.0500, -0.2110, 0.0500), 0.0170, "ink", seg=12, r=0.004)
    p.build()


# --- Paletten -------------------------------------------------------------------------------------

def pallets():
    """Palette 1,2 × 0,144 × 0,8, leer und mit sechs eingewickelten Serverkisten (1,2 × 1,1 × 0,8)."""
    p = Model("europalette")
    yard.pallet(p, -0.072)
    for x in (-0.5275, 0.5275):                                                # Nägel und Brandzeichen an den Klötzen
        for z in (-0.3275, 0.0, 0.3275):
            p.quads_xz([(x - 0.035, z, 0.012, 0.012), (x + 0.035, z, 0.012, 0.012)], "steel", 0.0723)
        for name, z in (("-z", -0.4003), ("+z", 0.4003)):
            with p.on(name, (x, -0.011, z)) as q:
                q.plate(rect(0, 0, 0.070, 0.036), "ink", -0.001, 0.0004, r=0.017)
                q.plate(rect(0, 0, 0.060, 0.026), "bark", 0.0, 0.0008, r=0.012)
                tech.bolt(q, 0, 0, 0.022, "ink", 3)
    p.build()

    p = Model("palette_server")
    y0 = -0.545
    yard.pallet(p, y0, 0.006)
    top = y0 + 0.144
    h, w, d = 0.300, 0.590, 0.780
    for layer in range(3):
        for s in (-1, 1):
            y = top + h * (layer + 0.5)
            p.box((s * w * 0.5, y, 0), (w - 0.006, h - 0.006, d), "tint", 0.010, seg=1)
            p.box((s * w * 0.5, y + h * 0.5 - 0.0025, 0), (0.070, 0.0030, d + 0.002), "tape", 0.0)
            for name, z in (("-z", -d / 2), ("+z", d / 2)):
                with p.on(name, (s * w * 0.5, y, z)) as q:
                    q.quads([(0, h * 0.5 - 0.045, 0.070, 0.090)], "tape", 0.0010)
                    tech.icon_this_way_up(q, -0.190, -0.030, 0.090)
                    tech.icon_fragile(q, 0.190, -0.030, 0.090)
            for name in ("+x", "-x"):
                if (name == "+x") == (s > 0):
                    with p.on(name, (s * (w - 0.003), y, 0)) as q:
                        tech.icon_server(q, 0.230, -0.010, 0.110)
    full = 3 * h
    mid = top + full * 0.5
    for sx in (-1, 1):                                                         # Kantenschutz aus Pappe
        for sz in (-1, 1):
            p.box((sx * (w + 0.0005), mid, sz * (d / 2 - 0.028)), (0.007, full + 0.004, 0.062), "lining", 0.0)
            p.box((sx * (w - 0.028), mid, sz * (d / 2 + 0.0035)), (0.062, full + 0.004, 0.007), "lining", 0.0)
    for x in (-0.36, 0.36):                                                    # Umreifung längs über alles
        ribbon(p, [(x, top - 0.02, -d / 2 - 0.0075), (x, top + full - 0.004, -d / 2 - 0.0075), (x, top + full + 0.0060, -d / 2 + 0.003),
                   (x, top + full + 0.0060, d / 2 - 0.003), (x, top + full - 0.004, d / 2 + 0.0075), (x, top - 0.02, d / 2 + 0.0075)], 0.020, 0.0022, "ink")
        p.box((x, mid + 0.10, -d / 2 - 0.0095), (0.034, 0.030, 0.004), "steel", 0.0)
    # Stretchfolie: durchsichtige Hülle, Lagen überlappen sich schräg, unten gerafft
    skin = 0.0118
    film = slab([(-w - skin, -d / 2 - skin), (w + skin, -d / 2 - skin), (w + skin, d / 2 + skin), (-w - skin, d / 2 + skin)], "ind_film", X, Z, Y, top - 0.050, top + full + 0.006, 0.020, 3)
    p.skin([film])
    for k in range(4):
        y = top + 0.02 + k * 0.245
        band = slab([(-w - skin - 0.0012, -d / 2 - skin - 0.0012), (w + skin + 0.0012, -d / 2 - skin - 0.0012), (w + skin + 0.0012, d / 2 + skin + 0.0012),
                     (-w - skin - 0.0012, d / 2 + skin + 0.0012)], "ind_film", X, Z, Y, y, y + 0.120, 0.020, 3)
        for v in band.data.vertices:                                           # leicht schräg gewickelt
            v.co.y += v.co.x * 0.10
            v.co.y = min(v.co.y, top + full + 0.004)
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(band.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if abs(f.normal.y) > 0.9 or len(f.verts) > 4], context="FACES")
        bm.to_mesh(band.data)
        bm.free()
        p.skin([band])
    with p.on("-z", (0.250, mid - 0.06, -d / 2 - skin - 0.0016)) as q:         # Lieferschein in der Tasche
        tech.sticker(q, 0, 0, 0.170, 0.130)
    p.build()


stage = lib.Stage("SWF_Tools", "tools.glb", "Tools")
drill_pro()
drill_industrial()
cutter_pro()
cutter_industrial()
strap_pro()
multimeter()
lashing()
extinguisher()
cable_reel()
pallets()
tech.shelve()
result = stage.finish()
print("TOOLS", {k: v for k, v in result.items() if k != "parts"})
