"""Alles, was Spieler in die Hand nehmen: Werkzeug, Server, GPU, Kartons, Ventilator, Klimagerät.

Ergebnis: assets/models/items.glb. Jedes Modell heißt wie die id des Gegenstands (data/**/*.tres) und
füllt genau dessen Maße „size“ aus, ohne herauszuragen: So passen Kollision, Stapeln und Tragen.
Ursprung ist die Mitte, die Vorderseite zeigt nach -Z (vom Träger weg).

Materialien „tint“, „tint_dark“ und „tint_light“ nehmen im Spiel die Farbe des Gegenstands an
(items/item_visual.gd). Eigene Knoten haben nur Teile, die sich bewegen oder leuchten:
„Head/Blades“ am Ventilator und „Led“ am Klimagerät.

    blender -b --factory-startup -P tools/blender/build_items.py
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
from swf_lib import X, Y, Z, cut, ribbon
from tech_parts import Model, block, circle, rect, slab, soften


# --- Werkzeug ---------------------------------------------------------------------------------

def drill():
    """Akkuschrauber, Bohrfutter nach vorn. 0,08 × 0,22 × 0,20."""
    p = Model("akkuschrauber")
    y = 0.070                                                                  # Höhe der Bohrachse
    p.turned([(-0.036, 0.0), (-0.036, 0.030), (-0.032, 0.0335), (-0.018, 0.0365), (0.020, 0.0375), (0.055, 0.0365),
              (0.058, 0.035), (0.058, 0.0)], "tint", (0, y, 0), seg=24)
    p.turned([(0.0575, 0.0), (0.0575, 0.0335), (0.060, 0.0350), (0.078, 0.0345), (0.090, 0.029), (0.096, 0.019),
              (0.097, 0.0)], "ink", (0, y, 0), seg=24)                         # Motorkappe
    for a in range(8):                                                         # Lüftungsschlitze der Motorkappe
        t = math.tau * (a + 0.5) / 8
        p.box((math.cos(t) * 0.0335, y + math.sin(t) * 0.0335, 0.070), (0.004, 0.006, 0.013), "dark", 0.0, rot=(0, 0, t))
    p.cyl((0, y, 0.0970), 0.0125, 0.0040, "tint", "z", seg=18, r=0.0012)        # Kappe von hinten: das sieht man in der Hand
    for a in range(9):
        t = math.tau * a / 9
        with p.placed(Matrix.Translation((0, y, 0)) @ Matrix.Rotation(t, 4, "Z")) as q:
            q.box((0, 0.0238, 0.0928), (0.0042, 0.0095, 0.0030), "dark", 0.0, rot=(0.54, 0, 0))
    p.turned([(-0.036, 0.0), (-0.036, 0.0300), (-0.039, 0.0315), (-0.053, 0.0300), (-0.055, 0.028), (-0.055, 0.0)],
             "engine", (0, y, 0), seg=24)                                      # Drehmomentring
    for a in range(12):
        t = math.tau * a / 12
        p.box((math.cos(t) * 0.0305, y + math.sin(t) * 0.0305, -0.046), (0.003, 0.0045, 0.012), "engine", 0.0, rot=(0, 0, t))
    p.turned([(-0.055, 0.0), (-0.055, 0.0235), (-0.058, 0.0250), (-0.070, 0.0245), (-0.072, 0.0215), (-0.082, 0.0140),
              (-0.084, 0.0110), (-0.084, 0.0)], "ink", (0, y, 0), seg=20)      # Bohrfutter
    p.rod((0, y, -0.080), (0, y, -0.0985), 0.0055, "steel", seg=6, r=0.0014)   # Bit

    neck = slab([(-0.020, 0.062), (0.060, 0.062), (0.054, 0.016), (0.000, 0.016)], "tint", Z, Y, X, -0.021, 0.021, 0.012)
    soften(neck, 0.006)
    p.skin([neck])
    grip = [(0, 0.030, 0.026), (0, 0.005, 0.0295), (0, -0.030, 0.037), (0, -0.066, 0.046)]
    p.tube(grip, 0.0235, "ink", seg=14, flat=0.76)
    for k in range(4):                                                         # Griffrillen hinten
        t = 0.008 - k * 0.017
        p.box((0, t, 0.0525 - (t - 0.008) * 0.215), (0.021, 0.006, 0.005), "dark", 0.002, rot=(-0.22, 0, 0), seg=1)
    p.box((0, 0.014, 0.002), (0.016, 0.034, 0.018), "tint_dark", 0.006, rot=(-0.12, 0, 0))   # Abzug
    p.box((0, 0.034, 0.016), (0.048, 0.008, 0.013), "steel", 0.003, seg=1)     # Umschalter links/rechts
    p.box((0, -0.066, 0.046), (0.066, 0.014, 0.090), "tint", 0.006)
    p.box((0, -0.0895, 0.046), (0.076, 0.035, 0.100), "tint_dark", 0.011, seg=3)   # Akku
    p.box((0, -0.107, 0.046), (0.066, 0.006, 0.088), "ink", 0.002, seg=1)
    for s in (-1, 1):
        p.box((s * 0.0375, -0.087, 0.046), (0.004, 0.012, 0.030), "ink", 0.0015, seg=1)   # Rasten
    with p.on("-z", (0, -0.086, -0.0040)) as q:                                # Ladeanzeige
        q.plate(rect(0, 0, 0.040, 0.013), "ink", -0.001, 0.0006, r=0.004)
        for k in range(3):
            q.box((-0.011 + k * 0.011, 0, 0.0006), (0.006, 0.006, 0.0014), "led", 0.0)
    p.box((0, 0.0385, -0.021), (0.014, 0.007, 0.006), "light", 0.002, seg=1)   # Arbeitslicht
    p.build()


def cutter():
    """Cuttermesser, Klinge nach vorn. 0,04 × 0,03 × 0,16."""
    p = Model("cuttermesser")
    half = [(-0.0165, 0.076), (-0.0200, 0.046), (-0.0190, 0.020), (-0.0175, -0.010), (-0.0125, -0.034)]
    body = slab(half + [(-x, z) for x, z in reversed(half)], "tint", X, Z, Y, -0.0145, 0.0095, 0.006, 3)
    cut(body, slab(rect(0, 0.016, 0.0125, 0.092), "ink", X, Z, Y, 0.0065, 0.02, 0.005, 3), "DIFFERENCE")
    soften(body, 0.0035)
    p.skin([body])
    for s in (-1, 1):                                                          # Gummiflanken mit Rillen
        for k in range(5):
            p.box((s * 0.0185, -0.0025, 0.028 + k * 0.009), (0.003, 0.012, 0.005), "ink", 0.0013, seg=1)
    p.box((0, 0.0098, -0.004), (0.0165, 0.009, 0.026), "ink", 0.003)           # Schieber
    for k in range(3):
        p.box((0, 0.0141, -0.011 + k * 0.007), (0.013, 0.0016, 0.0028), "dark", 0.0)
    p.box((0, -0.0025, 0.0765), (0.026, 0.019, 0.007), "ink", 0.003)           # Endkappe zum Abbrechen
    y0, y1 = -0.0032, -0.0008
    p.merge(lib.prism([(-0.0085, -0.028), (0.0085, -0.028), (0.0085, -0.066), (-0.0085, -0.0795)], X, Z, Y, y0, y1), "white")
    p.merge(lib.prism([(0.0085, -0.030), (0.0060, -0.030), (0.0060, -0.0680), (0.0085, -0.0660)], X, Z, Y, y0 - 0.0003, y1 + 0.0003), "steel")
    for k in range(3):                                                         # Sollbruchstellen
        z = -0.041 - k * 0.0105
        p.box((-0.0012, y1, z), (0.0150, 0.0006, 0.0010), "steel", 0.0, rot=(0, -0.66, 0))
    p.build()


def strap():
    """Antistatik-Armband mit Druckknopf, Spiralkabel und Klemme. 0,10 × 0,03 × 0,10."""
    p = Model("antistatik_armband")
    c = (0, 0, 0.013)
    p.turned([(-0.0125, 0.0320), (0.0125, 0.0320), (0.0135, 0.0335), (0.0125, 0.0355), (-0.0125, 0.0355), (-0.0135, 0.0335)],
             "tint", c, "y", 36)
    for y in (-0.0088, 0.0088):                                                # Webkanten
        p.turned([(y - 0.0012, 0.0350), (y + 0.0012, 0.0350), (y + 0.0012, 0.0364), (y - 0.0012, 0.0364)], "tint_dark", c, "y", 36)
    p.box((0.0262, 0, 0.0372), (0.018, 0.0245, 0.0045), "tint_dark", 0.0016, rot=(0, 0.83, 0), seg=1)   # Klettlasche
    p.box((0, 0, -0.0235), (0.030, 0.024, 0.0065), "engine", 0.0028)            # Metallplatte
    p.turned([(-0.0320, 0.0), (-0.0320, 0.0055), (-0.0305, 0.0072), (-0.026, 0.0072), (-0.026, 0.0)], "tape", (0, 0, 0), seg=16)
    turns, steps = 7, 9
    coil = [(0.0, -0.001, -0.031), (0.0, -0.004, -0.038)]
    for i in range(turns * steps + 1):
        t = i / steps
        coil.append((-0.004 - 0.024 * t / turns, -0.0085 + 0.0052 * math.cos(math.tau * t), -0.0430 + 0.0052 * math.sin(math.tau * t)))
    coil += [(-0.0300, -0.0075, -0.0430), (-0.0335, -0.0085, -0.0430)]          # endet in der Klemme
    p.tube(coil, 0.0013, "ink", seg=5)
    for s in (-1, 1):                                                          # Krokodilklemme
        jaw = [(-0.031, s * 0.0008), (-0.031, s * 0.0052), (-0.0385, s * 0.0058), (-0.0495, s * 0.0022), (-0.0495, s * 0.0003), (-0.0385, s * 0.0014)]
        p.merge(lib.prism([(x, -0.0085 + y) for x, y in jaw], X, Y, Z, -0.0470, -0.0390), "tape")
    p.cyl((-0.0375, -0.0085, -0.0430), 0.0028, 0.0095, "steel", "z", seg=8, r=0.0)
    p.build()


# --- Rechner ----------------------------------------------------------------------------------

def server():
    """2-HE-Server mit vier GPU-Plätzen unter der offenen Haube. 0,48 × 0,088 × 0,70."""
    p = Model("server_racklord_2u")
    case = block((0.436, 0.086, 0.655), "tint", (0, 0, 0.0145), 0.007)
    cut(case, block((0.372, 0.10, 0.232), "frame", (0, 0.052, 0.125), 0.012), "DIFFERENCE")
    soften(case, 0.003)
    p.skin([case])

    # Blick auf die vier GPU-Plätze
    p.box((0, 0.004, 0.125), (0.366, 0.006, 0.226), "pcb", 0.0)
    for i in range(4):
        x = -0.1365 + i * 0.091
        p.box((x, 0.0115, 0.140), (0.014, 0.011, 0.170), "ink", 0.003, seg=1)
        p.box((x, 0.0172, 0.140), (0.004, 0.0012, 0.156), "tape", 0.0)
        p.box((x, 0.014, 0.047), (0.018, 0.018, 0.013), "white", 0.003, seg=1)  # Verriegelung
        p.box((x + 0.030, 0.012, 0.030), (0.022, 0.012, 0.014), "ink", 0.002, seg=1)   # Stromanschluss
        if i:
            p.box((x - 0.0455, 0.020, 0.125), (0.0035, 0.034, 0.226), "steel", 0.0)
    # Haube: Fuge, Griffmulde, Schrauben
    p.box((0, 0.0430, -0.165), (0.430, 0.0010, 0.0030), "tint_dark", 0.0)
    p.box((0, 0.0430, -0.075), (0.110, 0.0016, 0.040), "tint_dark", 0.0005, seg=1)
    with p.on("+y", (0, 0.0436, -0.075)) as q:
        q.plate([(-0.012, 0.007), (0.0, -0.008), (0.012, 0.007), (0.0, 0.001)], "white", 0.0, 0.0004)
    for x in (-0.198, 0.198):
        for z in (-0.150, 0.325):
            with p.on("+y", (x, 0.0426, z)) as q:
                q.screw(0, 0, 0.006, "engine", h=0.0009)
    for s in (-1, 1):                                                          # Gleitschienen
        p.box((s * 0.2195, 0, 0.02), (0.006, 0.024, 0.590), "steel", 0.002, seg=1)
    server_front(p)
    server_rear(p)
    p.build()


def server_front(p):
    p.box((0, 0, -0.3180), (0.432, 0.084, 0.016), "bezel", 0.006)
    for s in (-1, 1):
        p.box((s * 0.2250, 0, -0.3170), (0.030, 0.086, 0.008), "engine", 0.003, seg=1)      # Rack-Ohr
        x = s * 0.2035
        p.tube([(x, -0.026, -0.324), (x, -0.027, -0.337), (x, -0.022, -0.3438), (x, 0.022, -0.3438), (x, 0.027, -0.337), (x, 0.026, -0.324)],
               0.0060, "white", seg=8)
    with p.on("-z", (0, 0, -0.3262)) as q:                                     # x zeigt jetzt nach rechts
        for s in (-1, 1):
            for y in (-0.031, 0.031):
                q.screw(s * 0.2315, y, 0.0062, "white", z=-0.0052, h=0.0022)
        # Bedienfeld links: Taster, vier GPU-Leuchten (setzt building/rack/rack.gd), Betriebsleuchte
        q.box((-0.157, 0, 0.0005), (0.066, 0.068, 0.004), "frame", 0.0018, seg=1)
        q.cyl((-0.174, 0.013, 0.0030), 0.0115, 0.004, "white", "z", seg=18, r=0.001)
        q.torus((-0.174, 0.013, 0.0050), 0.0060, 0.0011, "led", seg=14, sides=4)
        q.box((-0.146, 0.021, 0.0028), (0.022, 0.0055, 0.0016), "led", 0.0)
        q.box((-0.146, 0.009, 0.0028), (0.022, 0.0055, 0.0016), "bezel", 0.0)
        for i in range(4):
            q.box((-0.1795 + i * 0.015, -0.017, 0.0026), (0.0115, 0.0125, 0.0014), "ink", 0.0)
        # Laufwerke
        for row in (-1, 1):
            for col in range(3):
                x, y = -0.0755 + col * 0.0835, row * 0.0185
                q.box((x, y, 0.0010), (0.0795, 0.0335, 0.0055), "tint", 0.0022, seg=1)
                q.box((x + 0.0285, y, 0.0046), (0.0140, 0.0235, 0.0040), "engine", 0.0014, seg=1)
                q.quads([(x - 0.0085, y + k * 0.0075, 0.0480, 0.0032) for k in (-1, 0, 1)], "ink", 0.0043)
                q.quads([(x - 0.0355, y - 0.0085, 0.0040, 0.0050)], "led", 0.0043)
        # Lufteinlass rechts
        for k in range(6):
            q.box((0.1455 + k * 0.0085, 0, 0.0006), (0.0045, 0.0600, 0.0016), "ink", 0.0, seg=1)


def server_rear(p):
    with p.on("+z", (0, 0, 0.3420)) as q:
        q.box((0, 0, 0.0005), (0.428, 0.080, 0.002), "tint_dark", 0.0)
        for x in (0.020, 0.090):                                               # zwei Gehäuselüfter
            q.cyl((x, 0, 0.0018), 0.0330, 0.0012, "ink", "z", seg=22, r=0.0)
            q.torus((x, 0, 0.0025), 0.0335, 0.0026, "engine", seg=22, sides=6)
            with q.placed(Matrix.Translation((x, 0, 0.0024))) as f:
                f.rotor(0.0300, 0.0085, 7, "bezel", "white", 0.0, 0.0018)
        for y in (-0.0195, 0.0195):                                            # zwei Netzteile
            q.box((0.169, y, 0.0028), (0.080, 0.0365, 0.0054), "steel", 0.0025, seg=1)
            q.box((0.1515, y, 0.0056), (0.0270, 0.0215, 0.0014), "ink", 0.0)
            q.quads([(0.1515 + d * 0.0070, y + (0.003 if d == 0 else -0.003), 0.0028, 0.0070) for d in (-1, 0, 1)], "steel", 0.0066)
            q.box((0.1860, y, 0.0062), (0.0060, 0.0270, 0.0030), "tint", 0.0012, seg=1)
            q.quads([(0.2000, y + 0.0095, 0.0050, 0.0050)], "led", 0.0060)
        for i in range(4):                                                     # Slotbleche der GPU-Plätze
            x = -0.0490 - i * 0.0320
            q.box((x, 0.0, 0.0022), (0.0260, 0.0700, 0.0040), "steel", 0.0010, seg=1)
            q.quads([(x, -0.022 + k * 0.011, 0.0160, 0.0050) for k in range(5)], "ink", 0.0044)
        for y, mat in ((0.018, "paint"), (-0.006, "ink"), (-0.026, "ink")):    # Anschlüsse
            q.box((-0.1920, y, 0.0022), (0.0230, 0.0150, 0.0036), "engine", 0.0010, seg=1)
            q.quads([(-0.1920, y, 0.0150, 0.0085)], mat, 0.0042)


def gpu():
    """Rechenkarte: Kühlkörper zwischen Platine und Haube, zwei Lüfter oben. 0,27 × 0,04 × 0,12."""
    p = Model("gpu_verdia")
    p.box((0.002, -0.0145, -0.003), (0.262, 0.0042, 0.106), "pcb", 0.0015, seg=1)
    # Kontaktleiste an der Längsseite
    p.box((0.012, -0.0145, 0.0540), (0.118, 0.0030, 0.0110), "pcb", 0.0)
    for side in (-1, 1):
        p.quads_xz([(0.012 - 0.0520 + k * 0.0080, 0.0545, 0.0052, 0.0095) for k in range(14) if k != 4], "tape", -0.0145 + side * 0.0019, side)
    # Kühlkörper: Lamellen quer zur Karte, an beiden Längsseiten zu sehen
    p.box((0.002, -0.0095, -0.004), (0.236, 0.0060, 0.088), "dark", 0.0)
    for k in range(25):
        p.box((-0.112 + k * 0.0095, -0.00375, -0.004), (0.0022, 0.0120, 0.096), "steel", 0.0)
    for z in (-0.030, 0.022):                                                  # Wärmerohre
        p.rod((-0.124, -0.0045, z), (0.128, -0.0045, z), 0.0034, "spring", seg=8, r=0.0)
    # Haube mit zwei Lüfterschächten
    cover = block((0.262, 0.0205, 0.108), "tint", (0.002, 0.0092, -0.004), 0.0065, 3)
    for x in (-0.0620, 0.0660):
        cut(cover, lib.to_object(Model("tmp").cyl((x, 0.0160, -0.004), 0.0445, 0.026, "ink", "y", seg=32, r=0.0).bm, None), "DIFFERENCE")
    soften(cover, 0.0016)
    p.skin([cover])
    for x in (-0.0620, 0.0660):
        with p.on("+y", (x, 0.0040, -0.004)) as q:
            q.rotor(0.0415, 0.0120, 7, "bezel", "engine", 0.0, 0.0070, 0.75)
            q.cyl((0, 0, 0.0083), 0.0085, 0.0020, "tape", "z", seg=14, r=0.0)
            q.torus((0, 0, 0.0145), 0.0440, 0.0016, "engine", seg=32, sides=6)
    with p.on("+y", (0.002, 0.0194, -0.004)) as q:                             # Zierfuge und Schrauben
        q.plate([(-0.0050, 0.050), (0.0050, 0.050), (0.0012, 0.0), (0.0050, -0.050), (-0.0050, -0.050), (-0.0012, 0.0)][::-1], "tape", 0.0, 0.0006)
        for x in (-0.122, 0.122):
            for y in (-0.045, 0.045):
                q.screw(x, y, 0.0034, "steel", z=-0.0004, h=0.0008)
    # Slotblech mit Anschlüssen
    p.box((-0.1335, 0.0, -0.002), (0.0024, 0.0385, 0.1140), "steel", 0.0008, seg=1)
    with p.on("-x", (-0.1347, 0, -0.002)) as q:
        q.quads([(-0.036 + k * 0.022, -0.0080, 0.0150, 0.0060) for k in range(4)], "ink", 0.0005)
        q.quads([(-0.040 + k * 0.0100, 0.0080, 0.0055, 0.0110) for k in range(9)], "ink", 0.0005)
    # Stromanschluss und Betriebsleuchte an der freien Stirnseite
    p.box((0.1240, 0.0055, 0.0300), (0.0150, 0.0130, 0.0290), "ink", 0.0020, seg=1)
    with p.on("+x", (0.1316, 0.0055, 0.0300)) as q:
        q.quads([(-0.0090 + (k % 4) * 0.0060, -0.0028 + (k // 4) * 0.0056, 0.0036, 0.0036) for k in range(8)], "tape", 0.0002)
    p.box((0.1318, 0.0085, -0.0300), (0.0030, 0.0060, 0.0300), "led", 0.0010, seg=1)
    p.build()


# --- Kartons ------------------------------------------------------------------------------------

BAND = 0.0014                 # Dicke des Klebebands
EDGE = 0.0028                 # Luft zwischen Karton und Außenmaß für Band, Riemen und Aufdruck


class Carton(Model):
    """Karton mit Deckelklappen, Klebeband und Griffmulden im Außenmaß size."""

    def __init__(self, name, size, tape=0.07, grips=(0.09, 0.03), flap=0.010, r=0.012):
        super().__init__(name)
        w, h, d = (v - 2 * EDGE for v in size)
        self.w, self.h, self.d = w, h, d
        self.labels = []                                                       # je Name: x, y, z, Drehung um y, Breite
        body = block((w, h - flap, d), "tint", (0, -flap / 2, 0), r, 2)
        if grips:
            gy = h * 0.5 - max(0.035, h * 0.20)
            for s in (-1, 1):
                x0, x1 = sorted((s * (w / 2 - 0.018), s * w))
                cut(body, slab(rect(0, gy, *grips), "tint_dark", Z, Y, X, x0, x1, grips[1] * 0.499, 3), "DIFFERENCE")
            soften(body, 0.0025)
        self.skin([body])
        self.box((0, h / 2 - flap, 0), (w - 0.012, 0.008, d - 0.012), "tint_dark", 0.0)       # Schattenfuge unter den Klappen
        for s in (-1, 1):
            half = w / 2 - 0.0015
            lid = slab(rect(s * (half / 2 + 0.0015), 0, half, d), "tint", X, Z, Y, h / 2 - flap * 0.72, h / 2,
                       [r if (c > 0) == (s > 0) else 0.0 for c in (-1, 1, 1, -1)], 2)
            soften(lid, 0.0022)
            self.skin([lid])
        self.band(tape, min(0.12, h * 0.42))

    def band(self, width, drop):
        """Klebeband längs über den Deckel und an beiden Stirnseiten herunter, Enden gezackt."""
        y, z, k = self.h / 2 + BAND / 2, self.d / 2 + BAND / 2, 0.004
        path = [(0, y - drop, -z), (0, y - k, -z), (0, y - k * 0.3, -z + k * 0.3), (0, y, -z + k)]
        path += [(0, b, -c) for _x, b, c in reversed(path)]
        ribbon(self, path, width, BAND, "tape")
        teeth = 7
        edge = [(width * (0.5 - (i + 0.5 * j) / teeth), -0.007 * j) for i in range(teeth) for j in (0, 1)] + [(-width / 2, 0)]
        for name, at in (("-z", -self.d / 2), ("+z", self.d / 2)):
            with self.on(name, (0, y - drop, at)) as q:
                q.plate(edge + [(-width / 2, 0.004), (width / 2, 0.004)], "tape", 0.0, BAND)

    def strapped(self, places, width=0.022, mat="dark"):
        """Umreifungsbänder quer um den Karton an den Stellen z."""
        a, b, k, t = self.w / 2, self.h / 2, 0.010, EDGE - 0.0008
        corner = [(k * (1 - math.sin(i * math.pi / 6)), k * (1 - math.cos(i * math.pi / 6))) for i in range(4)]
        quarter = [(a + t / 2 - p, b + t / 2 - q) for p, q in corner]
        loop = quarter + [(x, -y) for x, y in reversed(quarter)] + [(-x, -y) for x, y in quarter] + [(-x, y) for x, y in reversed(quarter)]
        loop.append(loop[0])
        for z in places:
            with self.placed(Matrix.Translation((0, 0, z)) @ Matrix.Rotation(math.pi / 2, 4, "Y")) as q:
                ribbon(q, [(0, y, x) for x, y in loop], width, t, mat)
            self.box((a * 0.62, b + EDGE * 0.5, z), (0.030, EDGE * 0.9, width * 1.25), "steel", 0.0)   # Schnalle

    def name_at(self, name, x, y, width):
        """Platz für den Namen des Gegenstands; das Spiel druckt ihn dort auf (items/item_visual.gd)."""
        at = tech.face(name, self._middle(name)) @ Vector((x, y, tech.PRINT * 2))
        n = Vector(tech.FACES[name][0]).cross(Vector(tech.FACES[name][1]))
        self.labels += [*at, math.atan2(n.x, n.z), width]

    def build(self, angle=32.0):
        ob = super().build(angle)
        if self.labels:
            ob["labels"] = self.labels
        return ob

    def _middle(self, name):
        at = {"x": (self.w / 2, 0, 0), "y": (0, self.h / 2, 0), "z": (0, 0, self.d / 2)}[name[1]]
        return [v if name[0] == "+" else -v for v in at]

    def side(self, name):
        """Zeichenfläche auf einer Seite des Kartons."""
        return self.on(name, self._middle(name))


def cartons():
    # Große Serverkiste: Riemen, Kantenschutz, Server-Symbol. Links auf den Seiten bleibt Platz für den Namen.
    c = Carton("kiste_server", (0.62, 0.30, 0.86), 0.08, (0.12, 0.036))
    c.strapped((-0.27, 0.27))
    for name in ("+x", "-x"):
        with c.side(name) as q:
            tech.icon_server(q, 0.351 if name == "+x" else -0.351, -0.040, 0.094)
        c.name_at(name, 0, -0.035, 0.42)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            tech.icon_this_way_up(q, -0.205, -0.020, 0.090)
            tech.icon_fragile(q, 0.150, -0.020, 0.090)
            tech.icon_keep_dry(q, 0.235, -0.020, 0.080)
    with c.side("+y") as q:
        tech.sticker(q, 0.175, -0.02, 0.16, 0.12)
    c.build()

    # Kleiner GPU-Karton: Produktbild groß auf dem Deckel, damit man ihn beim Tragen erkennt
    c = Carton("karton_gpu", (0.38, 0.14, 0.24), 0.045, (0.062, 0.022), 0.008, 0.009)
    with c.side("+y") as q:
        tech.icon_gpu(q, -0.100, 0.0, 0.066)
        tech.sticker(q, 0.100, 0.0, 0.092, 0.080)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            q.ink(rect(0, -0.047, 0.330, 0.010), "tape")
            tech.icon_gpu(q, -0.105, -0.004, 0.045)
            tech.icon_this_way_up(q, 0.085, -0.004, 0.046)
            tech.icon_fragile(q, 0.140, -0.004, 0.048)
    for name in ("+x", "-x"):
        c.name_at(name, 0, -0.026, 0.19)
    c.build()

    c = Carton("karton_fan", (0.42, 0.95, 0.42), 0.06, (0.10, 0.034))
    for name in ("+z", "-z"):
        with c.side(name) as q:
            tech.icon_fan(q, 0, 0.080, 0.230)
            tech.icon_this_way_up(q, -0.115, -0.340, 0.085)
            tech.icon_keep_dry(q, 0.005, -0.340, 0.080)
            tech.icon_fragile(q, 0.110, -0.340, 0.085)
    for name in ("+x", "-x"):
        with c.side(name) as q:
            tech.icon_fan(q, 0, -0.250, 0.170)
        c.name_at(name, 0, 0.080, 0.34)
    with c.side("+y") as q:
        tech.sticker(q, 0.118, -0.05, 0.13, 0.11)
    c.build()

    c = Carton("karton_ac", (0.90, 0.38, 0.34), 0.07, (0.10, 0.034))
    for name in ("+z", "-z"):
        with c.side(name) as q:
            tech.icon_snow(q, -0.300, -0.010, 0.190)
            tech.icon_this_way_up(q, 0.215, -0.085, 0.085)
            tech.icon_keep_dry(q, 0.315, -0.085, 0.080)
            tech.icon_fragile(q, 0.395, -0.085, 0.085)
        c.name_at(name, 0.240, 0.050, 0.36)
    with c.side("+y") as q:
        tech.sticker(q, 0.250, 0.0, 0.16, 0.12)
        tech.icon_snow(q, -0.250, 0.0, 0.130)
    c.build()

    # Flachkarton mit dem Rack-Bausatz: Schaumkappen an den Enden, Riemen in der Mitte
    c = Carton("rack_kit", (1.30, 0.20, 0.60), 0.08, (0.12, 0.034))
    with c.side("+y") as q:
        tech.icon_rack(q, -0.400, 0.0, 0.260)
        tech.sticker(q, 0.400, 0.0, 0.19, 0.14)
        tech.icon_this_way_up(q, 0.215, 0.0, 0.100)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            tech.icon_rack(q, -0.530, 0.0, 0.110)
            tech.icon_keep_dry(q, 0.430, 0.0, 0.075)
            tech.icon_fragile(q, 0.530, 0.0, 0.080)
        c.name_at(name, 0.245, 0.0, 0.24)
    for x in (-0.24, 0.10):
        rack_strap(c, x)
    c.build()

    # Päckchen für den Paketboten
    c = Carton("paket", (0.34, 0.22, 0.26), 0.05, None)
    with c.side("+y") as q:
        tech.sticker(q, 0.092, 0.0, 0.11, 0.085)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            tech.icon_this_way_up(q, -0.105, -0.045, 0.060)
            tech.icon_fragile(q, 0.115, -0.045, 0.062)
    c.build()


def rack_strap(c, x, width=0.030):
    """Umreifung der kurzen Seite entlang (um Deckel, Vorder- und Rückseite)."""
    t, k = EDGE - 0.0008, 0.010
    b, a = c.h / 2 + t / 2, c.d / 2 + t / 2
    loop = [(b, -a + k), (b, a - k), (b - k * 0.3, a - k * 0.3), (b - k, a), (-b + k, a), (-b + k * 0.3, a - k * 0.3), (-b, a - k),
            (-b, -a + k), (-b + k * 0.3, -a + k * 0.3), (-b + k, -a), (b - k, -a), (b - k * 0.3, -a + k * 0.3), (b, -a + k)]
    ribbon(c, [(x, y, z) for y, z in loop], width, t, "dark")
    c.box((x, c.h / 2 + EDGE * 0.5, 0.13), (width * 1.25, EDGE * 0.9, 0.034), "steel", 0.0)


# --- Geräte -------------------------------------------------------------------------------------

def fan():
    """Standventilator: Fuß, Stange, Kopf mit Schutzgitter. 0,35 × 0,90 × 0,35."""
    p = Model("fan_frostbyte")
    c = (0, 0, 0)
    p.turned([(-0.450, 0.0), (-0.450, 0.166), (-0.446, 0.171), (-0.436, 0.172), (-0.425, 0.166), (-0.412, 0.120), (-0.402, 0.060),
              (-0.390, 0.034), (-0.370, 0.027), (-0.370, 0.0)], "white", c, "y", 32)
    p.torus((0, -0.4405, 0), 0.1660, 0.0088, "tint", "y", 32, 6)
    p.cyl((0, -0.200, 0), 0.0190, 0.36, "white", "y", seg=16, r=0.0)
    p.turned([(-0.030, 0.0), (-0.030, 0.0215), (-0.026, 0.0255), (0.006, 0.0255), (0.012, 0.0210), (0.012, 0.0)], "ink", c, "y", 18)
    p.rod((0.024, -0.010, 0), (0.050, -0.010, 0), 0.0095, "tint", seg=12, r=0.003)          # Klemmschraube der Höhe
    p.tube([(0, 0.0, 0), (0, 0.120, 0.004), (0, 0.190, 0.020), (0, 0.240, 0.036)], 0.0125, "steel", seg=12)
    # Bedienteil mit drei Stufen
    p.box((0, -0.105, -0.014), (0.062, 0.115, 0.044), "white", 0.013, seg=3)
    with p.on("-z", (0, -0.105, -0.0360)) as q:
        for k, mat in enumerate(("rear", "tint_dark", "tint_dark", "tint_dark")):
            q.cyl((0, 0.036 - k * 0.0235, 0.0008), 0.0080, 0.0050, mat, "z", seg=14, r=0.0015)
    p.rod((0, -0.434, 0.150), (0, -0.434, 0.1745), 0.0110, "ink", seg=10, r=0.003)          # Knickschutz des Kabels
    p.build()["cord"] = [0.0, -0.434, 0.170]

    # Kopf: Gitter vor der Stange, Motor dahinter
    at = (0, 0.275, -0.050)
    h = Model("Head", origin=at, parent="fan_frostbyte")
    o = Vector(at)
    r = 0.166
    h.torus(o, r, 0.0088, "tint", seg=32, sides=6)
    front = [(0.030, -0.056), (0.095, -0.053), (0.140, -0.040), (0.166, -0.003)]
    rear = [(0.050, 0.046), (0.110, 0.044), (0.148, 0.032), (0.166, 0.003)]
    for prof, n in ((front, 18), (rear, 12)):
        for i in range(n):
            a = math.tau * i / n
            h.tube([o + Vector((q * math.cos(a), q * math.sin(a), z)) for q, z in prof], 0.0024, "white", seg=3)
    for q, z in ((0.062, -0.0546), (0.118, -0.0470)):
        h.torus(o + Vector((0, 0, z)), q, 0.0024, "white", seg=28, sides=3)
    h.torus(o + Vector((0, 0, 0.044)), 0.110, 0.0026, "white", seg=24, sides=3)
    h.turned([(-0.0640, 0.0), (-0.0630, 0.0270), (-0.0600, 0.0335), (-0.0540, 0.0345), (-0.0530, 0.0)], "tint", o, seg=24)
    with h.on("-z", o + Vector((0, 0, -0.0636))) as q:                          # „Gaming“-Aufkleber
        q.ink(circle(0, 0, 0.0240, 20))
        tech.bolt(q, 0, 0, 0.0360, "tape", 2)
    # Motorgehäuse mit Tragegriff und Schwenkknopf
    h.turned([(0.036, 0.0), (0.036, 0.0540), (0.042, 0.0580), (0.085, 0.0560), (0.118, 0.0440), (0.134, 0.0240), (0.137, 0.0)],
             "tint", o, seg=24)
    h.turned([(0.0735, 0.0572), (0.0785, 0.0572), (0.0785, 0.0545), (0.0735, 0.0545)], "tint_dark", o, seg=24)
    for k in range(5):
        h.box(o + Vector((0, 0.026 - k * 0.013, 0.1300 - abs(k - 2) * 0.0022)), (0.040 - abs(k - 2) * 0.007, 0.0050, 0.0070), "ink", 0.0)
    h.tube([o + Vector(v) for v in ((0, 0.052, 0.050), (0, 0.075, 0.054), (0, 0.082, 0.068), (0, 0.078, 0.092), (0, 0.046, 0.102))], 0.0075, "ink", seg=8)
    h.box(o + Vector((0, -0.052, 0.082)), (0.034, 0.030, 0.040), "ink", 0.008)               # Gelenk zur Stange
    h.build()

    b = Model("Blades", origin=at, parent="Head")
    for i in range(5):
        b_blade(b, o, math.tau * i / 5)
    b.turned([(-0.0300, 0.0), (-0.0290, 0.0130), (-0.0230, 0.0230), (-0.0120, 0.0270), (0.0160, 0.0270), (0.0160, 0.0)], "white", o, seg=22)
    b.rod(o + Vector((0, 0, 0.010)), o + Vector((0, 0, 0.040)), 0.008, "steel", seg=10, r=0.0)
    b.build()


def b_blade(b, o, a0):
    """Geschwungene, angestellte Schaufel: Querschnitte von der Nabe zur Spitze."""
    rings = []
    for q, sweep, chord, pitch in ((0.022, -0.05, 0.030, 0.75), (0.055, 0.0, 0.056, 0.62), (0.095, 0.10, 0.076, 0.48),
                                   (0.128, 0.24, 0.072, 0.38), (0.143, 0.36, 0.040, 0.34)):
        a = a0 + sweep
        out = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-math.sin(a), math.cos(a), 0)) * math.cos(pitch) + Vector((0, 0, 1)) * math.sin(pitch)
        n = out.cross(side)
        ring = []
        for u, v in ((-0.5, 0.0), (-0.25, 1.0), (0.25, 1.0), (0.5, 0.0), (0.25, -1.0), (-0.25, -1.0)):
            bend = 0.10 * chord * (1 - 4 * u * u)
            ring.append(o + out * q + side * (u * chord) + n * (v * 0.0020 + bend))
        rings.append(ring)
    b.loft(rings, "tint_light")


def ac():
    """Klimagerät mit offener Luftklappe. 0,80 × 0,30 × 0,25."""
    p = Model("ac_split")
    outline = [(0.1235, -0.142), (0.1235, 0.150), (-0.045, 0.150), (-0.112, 0.085), (-0.1215, -0.040), (-0.070, -0.142)]
    radii = [0.022, 0.022, 0.045, 0.060, 0.045, 0.030]
    body = slab(outline, "tint", Z, Y, X, -0.366, 0.366, radii, 5)
    cut(body, slab([(-0.200, -0.050), (-0.090, -0.062), (-0.050, -0.105), (-0.060, -0.200), (-0.200, -0.200)], "ink", Z, Y, X, -0.325, 0.325, 0.012, 3), "DIFFERENCE")
    cut(body, slab([(0.070, -0.118), (0.200, -0.118), (0.200, -0.010), (0.070, -0.010)], "tint_dark", Z, Y, X, 0.130, 0.335, 0.010, 3), "DIFFERENCE")
    soften(body, 0.0045)
    p.skin([body])
    for s in (-1, 1):                                                          # Seitenkappen mit Schattenfuge
        x0, x1 = sorted((s * 0.3685, s * 0.400))
        cap = slab(outline, "tint", Z, Y, X, x0, x1, radii, 5)
        soften(cap, 0.010)
        p.skin([cap])
        a, b = sorted((s * 0.360, s * 0.375))
        p.skin([slab(lib.inset(outline, 0.006), "tint_dark", Z, Y, X, a, b, radii, 3)])
        p.box((s * 0.330, -0.145, 0.030), (0.060, 0.010, 0.120), "ink", 0.004, seg=1)       # Füße
    # Ausblas: senkrechte Leitbleche und eine angestellte Klappe
    for k in range(11):
        p.box((-0.290 + k * 0.058, -0.096, -0.068), (0.0050, 0.060, 0.040), "tint_dark", 0.0, rot=(0.6, 0.35, 0))
    p.box((0, -0.1225, -0.0950), (0.636, 0.0090, 0.060), "tint", 0.0040, rot=(0.45, 0, 0))
    p.box((0, -0.0435, -0.1195), (0.700, 0.0090, 0.0070), "zone", 0.0028, seg=1)             # Zierstreifen wie bisher gelb
    # Ansauggitter oben
    p.box((0, 0.1492, 0.045), (0.640, 0.0008, 0.112), "tint_dark", 0.0)
    for k in range(6):
        p.box((0, 0.1490, -0.003 + k * 0.0192), (0.640, 0.0020, 0.0110), "tint", 0.0)
    # Anzeige rechts auf der Front (von vorn gesehen), daneben die Betriebsleuchte als eigener Knoten
    tilt = math.atan2(0.0095, 0.125)
    with p.placed(Matrix.Translation((-0.270, 0.030, -0.1165)) @ Matrix.Rotation(tilt, 4, "X") @ tech.face("-z", (0, 0, 0))) as q:
        q.plate(rect(0, 0, 0.130, 0.044), "ink", -0.004, 0.0016, r=0.018, seg=4)
        for d in (-0.034, -0.012):                                             # „18“ aus Balken
            q.quads([(d + 0.007, 0.0065, 0.0028, 0.0105), (d + 0.007, -0.0065, 0.0028, 0.0105)], "light", 0.0018)
        q.quads([(-0.012, 0.0130, 0.0110, 0.0028), (-0.012, 0.0, 0.0110, 0.0028), (-0.012, -0.0130, 0.0110, 0.0028),
                 (-0.019, 0.0065, 0.0028, 0.0105), (-0.019, -0.0065, 0.0028, 0.0105)], "light", 0.0018)
    with p.placed(Matrix.Translation((0.290, 0.030, -0.1170)) @ Matrix.Rotation(tilt, 4, "X") @ tech.face("-z", (0, 0, 0))) as q:
        tech.icon_snow(q, 0, 0, 0.075)
    # Rückseite: Montageschiene, Typenschild und Kältemittelanschlüsse in der Mulde
    p.box((0, 0.098, 0.1236), (0.560, 0.034, 0.0020), "steel", 0.0)
    for x in (-0.24, -0.08, 0.08, 0.24):
        p.box((x, 0.098, 0.1244), (0.050, 0.012, 0.0010), "ink", 0.0)
    with p.on("+z", (-0.190, -0.030, 0.1235)) as q:                            # Typenschild mit Energiebalken
        q.ink(rect(0, 0, 0.180, 0.124), "ink", r=0.008)
        q.ink(rect(0, 0, 0.174, 0.118), "white", 2, r=0.006)
        q.quads([(-0.024, 0.040, 0.100, 0.014), (-0.034, 0.020, 0.080, 0.006)], "ink", 0.0014)
        for k, mat in enumerate(("led", "tape", "blink", "rear")):
            q.quads([(-0.074 + (0.050 + k * 0.022) / 2, 0.000 - k * 0.0140, 0.050 + k * 0.022, 0.0100)], mat, 0.0014)
    for x, rad in ((0.185, 0.016), (0.245, 0.012)):
        p.cyl((x, -0.064, 0.090), rad, 0.040, "tape", "z", seg=6, r=0.0)
        p.cyl((x, -0.064, 0.1130), rad * 0.72, 0.020, "steel", "z", seg=14, r=0.002)
    p.box((0.300, -0.064, 0.085), (0.036, 0.060, 0.030), "ink", 0.004, seg=1)
    p.build()["cord"] = [0.300, -0.072, 0.098]

    led = Model("Led", origin=(-0.222, 0.030, -0.1195), parent="ac_split")
    led.box((-0.222, 0.030, -0.1195), (0.0140, 0.0140, 0.0060), "led", 0.0040)
    led.build()


stage = lib.Stage("SWF_Items", "items.glb", "Items")
drill()
cutter()
strap()
server()
gpu()
cartons()
fan()
ac()
tech.shelve()
result = stage.finish()
print("ITEMS", {k: v for k, v in result.items() if k != "parts"})
