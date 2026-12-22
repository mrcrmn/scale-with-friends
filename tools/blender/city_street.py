"""Straßenraum: Haltestelle, Fahrräder, Roller, Ladesäule, Ampel, Parkuhr, Verteilerkasten, Wahlplakate."""

import math

from mathutils import Matrix

import swf_lib as lib
from city_parts import FOOT, arc, bolts, circle, curve, move, plinth, rect, sheet, up, wheel, write
from swf_lib import X, Y, Z
from tech_parts import Model


# --- Haltestelle ------------------------------------------------------------------------------

def shelter():
    """Wartehäuschen, 3,9 m breit: drei gebogene Rahmen, Dach, Glas, Bank, leuchtende Werbung links."""
    p = Model("haltestelle")
    p.box((0, (0.05 - FOOT) / 2, 0.02), (3.96, 0.05 + FOOT, 1.76), "concrete", 0.03, seg=1)
    for x in (-1.80, 0.0, 1.80):
        p.tube(curve([(x, 0.02, 0.70), (x, 1.2, 0.70), (x, 2.02, 0.69), (x, 2.40, 0.42), (x, 2.53, -0.1), (x, 2.55, -0.78)], 3),
               0.042, "frame", seg=8)
        p.cyl((x, 0.065, 0.70), 0.085, 0.03, "steel", seg=12, r=0.0)
    top = [(-0.98, 2.585), (-0.55, 2.625), (-0.05, 2.61), (0.36, 2.52), (0.64, 2.36), (0.83, 2.13)]
    top = [(q[0], q[1]) for q in curve([(a, b, 0) for a, b in top], 3)]
    p.merge(lib.prism(sheet(top, 0.05), Z, Y, X, -2.02, 2.02), "tint")
    p.box((0, 2.555, -0.985), (4.06, 0.10, 0.045), "white", 0.02, seg=1)                     # Regenrinne
    p.box((0, 2.495, -0.30), (3.2, 0.035, 0.09), "light", 0.012, seg=1)                      # Lichtleiste
    # Glas hinten und rechts
    for x in (-0.90, 0.90):
        p.box((x, 1.24, 0.70), (1.68, 1.44, 0.018), "glass", 0.0)
    p.box((1.80, 1.24, 0.12), (0.018, 1.44, 1.02), "glass", 0.0)
    for y in (0.50, 1.98):
        p.box((0, y, 0.70), (3.56, 0.035, 0.035), "frame", 0.0)
        p.box((1.80, y, 0.12), (0.035, 0.035, 1.08), "frame", 0.0)
    p.rod((1.80, 0.02, -0.42), (1.80, 2.52, -0.42), 0.032, "frame", 8, 0.0)
    # Punkte auf dem Glas, damit niemand dagegenläuft
    with p.on("-z", (0, 1.62, 0.688)) as q:
        q.quads([(-1.62 + k * 0.18, 0, 0.055, 0.055) for k in range(19) if abs(k - 9) > 0], "white", 0.0)
    # Leuchtkasten links, beidseitig bedruckt
    p.box((-1.80, 1.12, 0.10), (0.17, 1.98, 1.22), "frame", 0.045)
    p.box((-1.80, 0.10, 0.10), (0.11, 0.14, 0.9), "ink", 0.0)
    for name, s in (("+x", 1), ("-x", -1)):
        with p.on(name, (-1.80 + s * 0.0855, 1.14, 0.10)) as q:
            advert(q)
    # Bank
    for k, z in enumerate((0.30, 0.43, 0.56)):
        p.box((0.28, 0.485, z), (2.15, 0.04, 0.112), "wood", 0.014, seg=1)
    for x in (-0.55, 0.28, 1.11):
        p.tube([(x, 0.05, 0.62), (x, 0.40, 0.60), (x, 0.445, 0.53), (x, 0.445, 0.26)], 0.024, "steel", seg=6)
    p.tube(arc((0.28, 0.505), 0.115, 0, 180, 6, "xy", 0.43), 0.016, "steel", seg=6)          # Armlehne in der Mitte
    # Fahrplan an der Rückwand
    p.box((-0.90, 1.38, 0.672), (0.62, 0.86, 0.04), "steel", 0.014, seg=1)
    with p.on("-z", (-0.90, 1.38, 0.651)) as q:
        q.ink(rect(0, 0, 0.56, 0.80), "white")
        q.ink(rect(0, 0.34, 0.56, 0.12), "tint", 2)
        q.quads([(-0.16 + c * 0.16, 0.10 - r * 0.052, 0.10, 0.018) for c in range(3) for r in range(8) if (c * 5 + r * 3) % 7], "ink", 0.0016)
    # Anzeige unter dem Dach
    for x in (0.55, 1.25):
        p.rod((x, 2.50, -0.62), (x, 2.38, -0.62), 0.010, "steel", 5, 0.0)
    p.box((0.90, 2.29, -0.62), (1.10, 0.21, 0.10), "ink", 0.025, seg=1)
    p.build()


def advert(q):
    """Werbung für eine Grafikkarte, die es nicht gibt (Beschriftung setzt world/decor/city_decor.gd)."""
    q.ink(rect(0, 0, 1.06, 1.78), "light", r=0.03)
    for k in range(10):                                                        # Strahlenkranz
        a0, a1 = math.tau * k / 10, math.tau * (k + 0.5) / 10
        q.ink([(0, -0.02), (0.44 * math.cos(a0), -0.02 + 0.44 * math.sin(a0)), (0.44 * math.cos(a1), -0.02 + 0.44 * math.sin(a1))], "damper", 2)
    with q.placed(Matrix.Translation((0, 0.0, 0.004)) @ Matrix.Rotation(0.18, 4, "Z")) as g:
        g.ink(rect(0, 0, 0.78, 0.34), "ink", 3, r=0.05)
        g.ink(rect(0.03, -0.195, 0.44, 0.05), "tape", 3)
        g.ink(rect(-0.42, -0.02, 0.04, 0.46), "steel", 3)
        for d in (-0.19, 0.19):
            g.ink(circle(d, 0, 0.135, 18), "pcb", 4)
            for a in range(6):
                t = math.tau * a / 6
                g.ink([(d + 0.03 * math.cos(t), 0.03 * math.sin(t)), (d + 0.12 * math.cos(t - 0.3), 0.12 * math.sin(t - 0.3)),
                       (d + 0.12 * math.cos(t + 0.35), 0.12 * math.sin(t + 0.35))], "ink", 5)


def bus_sign():
    """Haltestellenschild: Fahne quer zur Straße, darunter Linie und Fahrplan."""
    p = Model("haltestellenschild")
    up(p, [(-FOOT, 0.0), (-FOOT, 0.17), (0.03, 0.17), (0.05, 0.14), (0.06, 0.0)], "concrete", seg=16)
    up(p, [(0.0, 0.032), (2.78, 0.032), (2.80, 0.024), (2.81, 0.0)], "steel", seg=10)
    with p.placed(move(0, 2.46, -0.29)) as d:                                  # Scheibe, von links und rechts zu lesen
        d.cyl((0, 0, 0), 0.27, 0.030, "pcb", "x", seg=28, r=0.008)
        for name, s in (("+x", 1), ("-x", -1)):
            with d.on(name, (s * 0.0152, 0, 0)) as q:
                q.ink(circle(0, 0, 0.218, 26), "damper")
                q.ink([(-0.135, -0.085), (0.135, -0.085), (0.135, 0.095), (-0.135, 0.095)], "pcb", 2, r=0.035)   # Bus von vorn
                q.ink(rect(0, 0.032, 0.21, 0.072), "damper", 3, r=0.015)
                q.quads([(-0.085, -0.045, 0.045, 0.028), (0.085, -0.045, 0.045, 0.028)], "damper", 0.0018)
                q.quads([(-0.085, -0.10, 0.050, 0.035), (0.085, -0.10, 0.050, 0.035)], "pcb", 0.0012)
    p.box((0, 2.10, -0.29), (0.026, 0.19, 0.60), "white", 0.010, seg=1)
    p.box((0, 1.90, -0.19), (0.026, 0.15, 0.40), "tint", 0.010, seg=1)
    for y in (2.10, 2.46):
        p.cyl((0, y, 0), 0.040, 0.05, "frame", "y", seg=10, r=0.0)
    p.box((0, 1.38, -0.045), (0.36, 0.52, 0.045), "frame", 0.014, seg=1)
    with p.on("-z", (0, 1.38, -0.0682)) as q:
        q.ink(rect(0, 0, 0.31, 0.47), "white")
        q.ink(rect(0, 0.19, 0.31, 0.09), "pcb", 2)
        q.quads([(-0.07 + c * 0.14, 0.09 - r * 0.042, 0.09, 0.014) for c in range(2) for r in range(7) if (c + r * 2) % 5], "ink", 0.0016)
    p.build()


# --- Zwei Räder ---------------------------------------------------------------------------------

def bike_rack():
    """Fahrradständer: fünf Bügel auf zwei Bodenschienen, 3,2 m lang, Räder stehen quer dazu."""
    p = Model("radbuegel")
    for z in (-0.28, 0.28):
        p.box((0, 0.018, z), (3.30, 0.036, 0.07), "frame", 0.010, seg=1)
    for k in range(5):
        x = -1.40 + k * 0.70
        p.tube([(x, 0.0, -0.28), (x, 0.62, -0.28)] + arc((0.62, 0.0), 0.28, 15, 165, 7, x=x) + [(x, 0.62, 0.28), (x, 0.0, 0.28)],
               0.026, "steel", seg=8)
        bolts(p, [(x + s * 0.06, 0.034, z) for s in (-1, 1) for z in (-0.28, 0.28)], 0.013, 0.010, "engine")
    p.build()


def bike_rear(p, rear=0.52, r=0.34, saddle=0.90):
    """Hinterbau mit Sattel, Kurbel und Schutzblech; Tretlager bei z = 0,06."""
    wheel(p, rear, r)
    bb = (0, 0.28, 0.06)
    p.rod(bb, (0, saddle - 0.07, 0.21), 0.019, "tint", 8, 0.0)
    p.rod((0, saddle - 0.14, 0.196), (0, saddle - 0.03, 0.216), 0.014, "steel", 6, 0.0)
    for s in (-1, 1):
        p.rod((s * 0.030, 0.28, 0.08), (s * 0.052, r, rear), 0.011, "tint", 6, 0.0)
        p.rod((s * 0.018, 0.66, 0.165), (s * 0.052, r, rear), 0.010, "tint", 6, 0.0)
    p.box((0, saddle, 0.27), (0.18, 0.055, 0.15), "ink", 0.026)
    p.box((0, saddle + 0.004, 0.16), (0.07, 0.046, 0.19), "ink", 0.022)
    p.tube(arc((r, rear), r + 0.028, 8, 172, 9), 0.026, "tint", seg=6, flat=0.45)            # Schutzblech
    p.cyl((0.055, 0.28, 0.06), 0.088, 0.012, "steel", "x", seg=16, r=0.0)
    p.merge(lib.prism(lib.rounded([(-0.05, 0.22), (rear + 0.06, r - 0.05), (rear + 0.06, r + 0.05), (-0.05, 0.36)], 0.04, 3), Z, Y, X, 0.066, 0.078), "ink")
    for s, dy in ((1, 1), (-1, -1)):                                           # Kurbeln und Pedale
        a = (s * 0.085, 0.28 + dy * 0.11, 0.06 - dy * 0.115)
        p.rod((s * 0.075, 0.28, 0.06), a, 0.010, "steel", 5, 0.0)
        p.box((s * 0.125, a[1], a[2]), (0.085, 0.022, 0.075), "ink", 0.007, seg=1)
    p.box((0, saddle - 0.21, 0.225), (0.04, 0.05, 0.022), "rear", 0.007, seg=1)
    return bb


def handlebar(p, y, z, width=0.29):
    p.tube(curve([(-width, y, z + 0.17), (-width * 0.86, y + 0.025, z + 0.05), (-width * 0.4, y + 0.01, z), (0, y - 0.005, z),
                  (width * 0.4, y + 0.01, z), (width * 0.86, y + 0.025, z + 0.05), (width, y, z + 0.17)], 2), 0.012, "steel", seg=6)
    for s in (-1, 1):
        p.rod((s * width * 0.955, y + 0.010, z + 0.10), (s * width * 1.005, y - 0.005, z + 0.20), 0.018, "ink", 7, 0.004)
    up(p, [(y + 0.012, 0.0), (y + 0.012, 0.024), (y + 0.030, 0.022), (y + 0.038, 0.0)], "steel", (width * 0.45, 0, z + 0.002), 10)


def bike():
    """Stadtrad mit tiefem Einstieg und Korb, 1,75 m lang, Rahmenfarbe über tint."""
    p = Model("rad")
    front = -0.53
    bike_rear(p)
    wheel(p, front, 0.34)
    p.rod((0, 0.90, -0.355), (0, 0.63, -0.425), 0.022, "tint", 8, 0.0)         # Steuerrohr
    p.rod((0, 1.00, -0.33), (0, 0.88, -0.36), 0.013, "steel", 6, 0.0)
    for s in (-1, 1):
        p.tube([(s * 0.020, 0.655, -0.420), (s * 0.050, 0.62, -0.435), (s * 0.052, 0.46, -0.49), (s * 0.050, 0.34, front)], 0.012, "tint", seg=6)
    p.tube(curve([(0, 0.80, -0.385), (0, 0.60, -0.26), (0, 0.42, -0.08), (0, 0.42, 0.10)], 3), 0.020, "tint", seg=7)
    p.tube(curve([(0, 0.68, -0.415), (0, 0.46, -0.27), (0, 0.30, -0.07), (0, 0.28, 0.06)], 3), 0.021, "tint", seg=7)
    p.tube(arc((0.34, front), 0.368, 48, 186, 8), 0.026, "tint", seg=6, flat=0.45)
    handlebar(p, 1.00, -0.335)
    p.cyl((0, 0.735, -0.455), 0.036, 0.05, "steel", "z", seg=12, r=0.006)
    p.cyl((0, 0.735, -0.483), 0.029, 0.008, "light", "z", seg=12, r=0.0)
    # Korb mit Baguette
    x0, z0, y0 = 0.155, -0.535, 0.80
    for a, b in (((0, y0, z0), (0.29, 0.012, 0.23)), ((0, y0 + 0.10, z0 - 0.122), (0.32, 0.19, 0.012)), ((0, y0 + 0.10, z0 + 0.122), (0.32, 0.19, 0.012)),
                 ((x0, y0 + 0.10, z0), (0.012, 0.19, 0.25)), ((-x0, y0 + 0.10, z0), (0.012, 0.19, 0.25))):
        p.box(a, b, "card", 0.0)
    p.tube([(-0.165, y0 + 0.2, z0 - 0.13), (0.165, y0 + 0.2, z0 - 0.13), (0.165, y0 + 0.2, z0 + 0.13), (-0.165, y0 + 0.2, z0 + 0.13), (-0.165, y0 + 0.2, z0 - 0.13)],
           0.012, "wood", seg=5)
    p.rod((0, y0 + 0.07, z0 + 0.12), (0, 0.86, -0.36), 0.014, "steel", 6, 0.0)
    p.rod((-0.05, y0 + 0.03, z0 + 0.04), (0.09, y0 + 0.40, z0 - 0.05), 0.034, "tape", 8, 0.014)
    p.rod((0.075, y0 + 0.02, z0), (-0.09, y0 + 0.33, z0 + 0.05), 0.030, "tape", 8, 0.012)
    p.rod((-0.07, 0.29, 0.12), (-0.16, 0.0, 0.17), 0.011, "steel", 5, 0.0)      # Ständer
    p.build()


def cargo_bike():
    """Lastenrad mit Holzkiste vorn: Umzug des Start-ups, 2,45 m lang."""
    p = Model("lastenrad")
    bike_rear(p, 0.62, 0.33)
    front, r = -1.52, 0.235
    wheel(p, front, r, spokes=7, seg=18)
    p.tube(curve([(0, 0.66, 0.16), (0, 0.50, -0.05), (0, 0.30, -0.22), (0, 0.235, -0.45), (0, 0.235, -1.05), (0, 0.33, -1.25), (0, 0.56, -1.34)], 3), 0.024, "tint", seg=7)
    p.rod((0, 0.28, 0.06), (0, 0.26, -0.32), 0.020, "tint", 7, 0.0)
    p.rod((0, 0.98, -0.32), (0, 0.30, -0.17), 0.018, "tint", 7, 0.0)
    p.rod((0, 0.60, -1.33), (0, 0.48, -1.375), 0.022, "tint", 8, 0.0)
    for s in (-1, 1):
        p.tube([(s * 0.018, 0.49, -1.372), (s * 0.045, 0.45, -1.39), (s * 0.045, r, front)], 0.012, "tint", seg=6)
    p.tube(arc((r, front), r + 0.026, 48, 178, 7), 0.026, "tint", seg=6, flat=0.45)
    handlebar(p, 1.00, -0.33, 0.27)
    # Kiste aus Latten, oben etwas weiter
    y0, h, a, b = 0.27, 0.40, (0.26, 0.36), (0.30, 0.42)
    zc = -0.77
    p.box((0, y0 + 0.012, zc), (a[0] * 2, 0.024, a[1] * 2), "wood", 0.0)
    for row in range(3):
        t = (row + 0.5) / 3
        w, d, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, y0 + h * t
        for s in (-1, 1):
            p.box((s * w, y, zc), (0.018, h / 3 - 0.010, d * 2 + 0.018), "wood", 0.006, rot=(0, 0, -s * 0.10), seg=1)
            p.box((0, y, zc + s * d), (w * 2, h / 3 - 0.010, 0.018), "wood", 0.006, rot=(s * 0.15, 0, 0), seg=1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rod((sx * a[0] * 1.02, y0, zc + sz * a[1] * 1.02), (sx * b[0] * 1.02, y0 + h + 0.015, zc + sz * b[1] * 1.02), 0.016, "frame", 5, 0.0)
    # Fracht: Karton, Server hochkant, Zimmerpflanze
    p.box((-0.10, 0.50, zc + 0.14), (0.30, 0.40, 0.34), "card", 0.012, seg=1)
    p.box((-0.10, 0.702, zc + 0.14), (0.05, 0.004, 0.34), "tape", 0.0)
    with p.placed(move(0.13, 0.55, zc + 0.10, rx=0.12)) as q:
        q.box((0, 0, 0), (0.09, 0.62, 0.42), "frame", 0.010, seg=1)
        for k in range(5):
            q.box((0, 0.316, -0.15 + k * 0.075), (0.062, 0.006, 0.05), "steel", 0.0)
        q.box((0.0, 0.318, 0.185), (0.02, 0.008, 0.02), "led", 0.0)
    up(p, [(0.42, 0.0), (0.42, 0.075), (0.56, 0.095), (0.575, 0.095), (0.575, 0.0)], "spring", (-0.02, 0, zc - 0.24), 12)
    for k in range(7):                                                         # Blätter
        t = math.tau * k / 7
        tip = (-0.02 + math.cos(t) * 0.16, 0.80 + 0.05 * (k % 3), zc - 0.24 + math.sin(t) * 0.16)
        mid = (-0.02 + math.cos(t) * 0.08, 0.76, zc - 0.24 + math.sin(t) * 0.08)
        p.tube([(-0.02, 0.57, zc - 0.24), mid, tip], 0.030, "city_leaf", seg=5, flat=0.4)
    p.build()


def lonely_wheel():
    """Alles, was von einem Rad übrig blieb: das Vorderrad, sauber angeschlossen."""
    p = Model("rad_rest")
    wheel(p, 0.0, 0.34)
    p.tube(arc((0.46, 0.0), 0.12, 0, 360, 14, x=0.03), 0.017, "blink", seg=6)
    p.box((0.03, 0.33, 0.0), (0.05, 0.09, 0.07), "ink", 0.012, seg=1)
    p.build()


def scooter():
    """E-Scooter, 1,1 m hoch, Leihfarbe über tint."""
    p = Model("scooter")
    for z in (-0.43, 0.40):
        p.torus((0, 0.105, z), 0.080, 0.026, "tire", "x", 18, 6)
        p.cyl((0, 0.105, z), 0.056, 0.036, "steel", "x", seg=14, r=0.006)
    deck = [(-0.30, 0.105), (0.30, 0.105), (0.33, 0.165), (-0.27, 0.165), (-0.34, 0.23), (-0.36, 0.20)]
    p.merge(lib.prism(lib.rounded(deck, 0.02, 2), Z, Y, X, -0.080, 0.080), "tint")
    p.box((0, 0.168, 0.02), (0.128, 0.010, 0.50), "ink", 0.004, seg=1)
    p.tube(arc((0.105, 0.40), 0.128, 20, 150, 5), 0.044, "ink", seg=6, flat=0.35)
    p.box((0, 0.165, 0.505), (0.05, 0.03, 0.012), "rear", 0.004, seg=1)
    p.rod((0, 0.17, -0.375), (0, 0.34, -0.340), 0.036, "tint", 10, 0.008)
    p.rod((0, 0.30, -0.348), (0, 1.04, -0.205), 0.024, "tint", 10, 0.0)
    for s in (-1, 1):
        p.rod((s * 0.036, 0.20, -0.375), (s * 0.036, 0.105, -0.43), 0.012, "ink", 6, 0.0)
    p.box((0, 0.155, -0.43), (0.075, 0.012, 0.22), "ink", 0.005, seg=1)
    p.rod((-0.23, 1.045, -0.195), (0.23, 1.045, -0.195), 0.014, "ink", 8, 0.0)
    for s in (-1, 1):
        p.rod((s * 0.12, 1.045, -0.195), (s * 0.245, 1.045, -0.195), 0.020, "ink", 8, 0.005)
        p.rod((s * 0.10, 1.030, -0.225), (s * 0.20, 1.020, -0.250), 0.007, "steel", 5, 0.0)
    p.box((0, 1.065, -0.200), (0.075, 0.030, 0.060), "ink", 0.010, seg=1)
    p.box((0, 1.081, -0.200), (0.045, 0.002, 0.034), "led", 0.0)
    p.cyl((0, 0.93, -0.255), 0.026, 0.030, "light", "z", seg=12, r=0.004)
    with p.placed(Matrix.Translation((0, 0.66, -0.2785)) @ Matrix.Rotation(-0.192, 4, "X")) as q:                   # QR-Code
        with q.on("-z", (0, 0, -0.026)) as f:
            f.ink(rect(0, 0, 0.040, 0.050), "white")
            f.quads([(-0.012, 0.014, 0.010, 0.010), (0.012, 0.014, 0.010, 0.010), (-0.012, -0.010, 0.010, 0.010), (0.004, -0.002, 0.008, 0.006), (0.012, -0.014, 0.008, 0.008)], "ink", 0.0014)
    p.rod((-0.05, 0.12, 0.02), (-0.13, 0.0, 0.06), 0.010, "steel", 5, 0.0)
    p.build()


# --- Strom, Netz, Verkehr -----------------------------------------------------------------------

def charger():
    """Ladesäule für alles, was rollt: runder Kopf, Bildschirm, zwei Kabel."""
    p = Model("ladesaeule")
    plinth(p, 0.78, 0.60, 0.07)
    body = [(-0.24, 0.07), (0.24, 0.07), (0.24, 1.62), (-0.24, 1.62)]
    p.merge(lib.prism(lib.rounded(body, [0.03, 0.03, 0.235, 0.235], 7), X, Y, Z, -0.14, 0.14), "white")
    inner = [(-0.195, 0.115), (0.195, 0.115), (0.195, 1.575), (-0.195, 1.575)]
    for z0, z1 in ((-0.158, -0.13), (0.13, 0.158)):
        p.merge(lib.prism(lib.rounded(inner, [0.02, 0.02, 0.19, 0.19], 7), X, Y, Z, z0, z1), "tint")
    with p.on("-z", (0, 0, -0.158)) as q:
        q.plate(rect(0, 1.22, 0.29, 0.21), "ink", -0.004, 0.008, r=0.02)
        q.ink(circle(0, 1.44, 0.062, 18), "white", 1)
        q.ink([(0.018, 1.485), (-0.034, 1.432), (-0.006, 1.432), (-0.018, 1.395), (0.034, 1.448), (0.006, 1.448)], "tint", 2)
        for s in (-1, 1):
            q.cyl((s * 0.095, 0.88, 0.012), 0.058, 0.036, "ink", "z", seg=16, r=0.006)
            q.cyl((s * 0.095, 0.88, 0.055), 0.036, 0.070, "engine", "z", seg=12, r=0.006)
        q.quads([(0, 1.055, 0.24, 0.014)], "led", 0.003)
    for s in (-1, 1):                                                          # Kabel in Schlaufen
        x = s * 0.095
        p.tube(curve([(x, 0.875, -0.245), (x + s * 0.02, 0.66, -0.31), (x + s * 0.12, 0.36, -0.28), (x + s * 0.17, 0.20, -0.20),
                      (s * 0.235, 0.36, -0.10), (s * 0.245, 0.55, -0.02)], 4), 0.016, "ink", seg=6)
        p.cyl((s * 0.243, 0.56, -0.02), 0.028, 0.03, "steel", "x", seg=10, r=0.0)
    p.build()


def cable_chain():
    """Mehrfachstecker an Mehrfachstecker an Kabeltrommel: So lädt das halbe Viertel mit. Liegt längs X, 3,4 m."""
    p = Model("kabelkette")
    y = 0.022
    strips = [(-1.05, -0.05, 0.25), (0.12, 0.12, -0.35), (1.18, -0.10, 0.15)]
    for x, z, a in strips:
        with p.placed(move(x, 0, z, a)) as q:
            q.box((0, 0.030, 0), (0.44, 0.046, 0.075), "white", 0.012, seg=1)
            for k in range(5):
                q.cyl((-0.16 + k * 0.075, 0.0535, 0), 0.026, 0.004, "ink", "y", seg=10, r=0.0)
            q.box((0.185, 0.054, 0), (0.026, 0.010, 0.036), "rear", 0.003, seg=1)
    def end(i, s):
        x, z, a = strips[i]
        return (x + math.cos(a) * 0.22 * s, y, z - math.sin(a) * 0.22 * s)
    p.tube(curve([(-1.95, 0.02, 0.02), (-1.70, y, -0.16), (-1.50, y, 0.06), end(0, -1)], 5), 0.011, "blink", seg=5)
    p.tube(curve([end(0, 1), (-0.62, y, 0.18), (-0.42, y, -0.14), (-0.28, y, 0.16), end(1, -1)], 5), 0.011, "ink", seg=5)
    p.tube(curve([end(1, 1), (0.50, y, 0.38), (0.72, y, 0.10), (0.86, y, -0.18), end(2, -1)], 5), 0.011, "white", seg=5)
    # Netzteile und Telefone, die mitladen
    for x, z, a, mat in ((-1.02, -0.36, 0.3, "ink"), (-0.86, 0.30, -0.4, "paint"), (0.30, 0.46, 0.8, "ink"), (0.18, -0.24, 0.1, "spring"), (1.36, 0.26, 0.5, "ink"), (1.28, -0.42, -0.2, "pcb")):
        with p.placed(move(x, 0, z, a)) as q:
            q.box((0, 0.010, 0), (0.078, 0.014, 0.155), mat, 0.005, seg=1)
            q.box((0, 0.0178, 0), (0.064, 0.0012, 0.130), "led", 0.0)
    for a, b in (((-1.10, 0.05, -0.04), (-1.02, 0.02, -0.28)), ((-0.98, 0.05, -0.09), (-0.88, 0.02, 0.23)), ((0.18, 0.05, 0.14), (0.28, 0.02, 0.39)),
                 ((0.06, 0.05, 0.10), (0.17, 0.02, -0.16)), ((1.20, 0.05, -0.10), (1.33, 0.02, 0.19)), ((1.13, 0.05, -0.09), (1.26, 0.02, -0.34))):
        mid = tuple((u + v) / 2 + (0.03 if i == 1 else 0.02) for i, (u, v) in enumerate(zip(a, b)))
        p.tube([a, mid, b], 0.006, "white", seg=4)
    # Wasserkocher am Ende der Kette
    up(p, [(0.0, 0.0), (0.0, 0.085), (0.03, 0.090), (0.10, 0.088), (0.21, 0.066), (0.225, 0.045), (0.235, 0.0)], "steel", (1.72, 0, 0.16), 16)
    up(p, [(0.235, 0.0), (0.235, 0.020), (0.258, 0.014), (0.262, 0.0)], "ink", (1.72, 0, 0.16), 10)
    p.tube(arc((1.80, 0.125), 0.075, -80, 80, 6, "xy", 0.16), 0.013, "ink", seg=6)
    p.tube([(1.38, y, -0.08), (1.52, y, 0.10), (1.64, 0.02, 0.15)], 0.008, "ink", seg=5)
    p.build()


def cabinet(name, open_):
    """Glasfaser-Verteilerkasten, 1,25 m breit; offen quillt die Faser heraus."""
    p = Model(name)
    w, h, d = 1.25, 1.22, 0.42
    p.box((0, (0.12 - FOOT) / 2, 0), (w + 0.05, 0.12 + FOOT, d + 0.05), "concrete", 0.02, seg=1)
    if not open_:
        p.box((0, 0.12 + h / 2, 0), (w, h, d), "tint", 0.018, seg=2)
    else:
        t = 0.03
        for s in (-1, 1):
            p.box((s * (w - t) / 2, 0.12 + h / 2, 0), (t, h, d), "tint", 0.008, seg=1)
        p.box((0, 0.12 + h / 2, (d - t) / 2), (w - 0.02, h, t), "tint", 0.008, seg=1)
        for y in (0.12 + t / 2, 0.12 + h - t / 2):
            p.box((0, y, 0), (w - 0.02, t, d - 0.01), "tint", 0.008, seg=1)
    lid = [(-d / 2 - 0.045, 0.0), (d / 2 + 0.035, 0.0), (d / 2 + 0.035, 0.075), (-d / 2 - 0.045, 0.035)]
    p.merge(lib.prism(lib.rounded(lid, 0.012, 2), Z, Y, X, -w / 2 - 0.035, w / 2 + 0.035, (0, 0.12 + h, 0)), "tint")
    with p.on("-z", (0, 0.12 + h / 2, -d / 2)) as q:
        if not open_:
            q.quads([(0, 0, 0.012, h - 0.08)], "ink", 0.0008)
            for s in (-1, 1):
                q.quads([(s * 0.31, 0.47 - k * 0.030, 0.36, 0.012) for k in range(4)] + [(s * 0.31, -0.44 - k * 0.030, 0.36, 0.012) for k in range(3)], "ink", 0.0008)
                for y in (-0.42, 0.42):
                    q.box((s * (w / 2 - 0.02), y, 0.006), (0.026, 0.09, 0.016), "steel", 0.0)
            q.box((0.075, 0.02, 0.012), (0.045, 0.16, 0.024), "steel", 0.008, seg=1)
            q.box((0.075, 0.05, 0.030), (0.022, 0.10, 0.016), "ink", 0.005, seg=1)
            # Aufkleber: durchgestrichenes WLAN
            q.ink(circle(-0.33, 0.12, 0.105, 20), "white")
            for k, r in enumerate((0.070, 0.047, 0.024)):
                q.ink([(-0.33 + (r + e) * math.cos(math.radians(45 + 90 * j / 5)), 0.075 + (r + e) * math.sin(math.radians(45 + 90 * j / 5)))
                       for e, js in ((0.006, range(6)), (-0.006, range(5, -1, -1))) for j in js], "ink", 2)
            q.ink([(-0.405, 0.055), (-0.392, 0.042), (-0.255, 0.185), (-0.268, 0.198)], "city_red", 3)
    if open_:
        for s, a in ((-1, 2.05), (1, 1.75)):                                   # Türen
            with p.placed(Matrix.Translation((s * w / 2, 0.12 + h / 2, -d / 2)) @ Matrix.Rotation(s * a, 4, "Y")) as q:
                q.box((-s * w / 4, 0, -0.012), (w / 2 - 0.01, h - 0.02, 0.026), "tint", 0.008, seg=1)
                q.box((-s * w / 4, 0.12, 0.004), (0.36, 0.26, 0.004), "white", 0.0)            # Schaltplan
                q.box((-s * w / 4, 0.12, 0.0065), (0.27, 0.012, 0.002), "ink", 0.0)
        for row in range(5):                                                   # Patchfelder
            y = 1.16 - row * 0.165
            p.box((0, y, -0.02), (w - 0.10, 0.095, 0.10), "frame", 0.008, seg=1)
            with p.on("-z", (0, y, -0.0705)) as q:
                q.quads([(-0.50 + k * 0.0455, 0, 0.026, 0.034) for k in range(23)], "steel" if row % 2 else "led", 0.0006)
        seedy = [(-0.42, 1.14, 0.20), (-0.26, 0.98, -0.34), (-0.10, 1.12, 0.02), (0.05, 0.83, 0.28), (0.20, 1.14, -0.24), (0.34, 0.98, 0.16),
                 (0.44, 0.82, -0.05), (-0.35, 0.66, 0.30), (0.12, 0.66, -0.30), (0.30, 0.50, 0.05)]
        for k, (x, y, dx) in enumerate(seedy):                                 # Faser-Spaghetti
            mat = ("damper", "blink", "paint", "spring")[k % 4]
            low = 0.16 + 0.05 * (k % 3)
            p.tube(curve([(x, y, -0.07), (x + dx * 0.2, y - 0.04, -0.19), (x + dx * 0.7, (y + low) / 2 + 0.05, -0.25 - 0.02 * (k % 4)), (x + dx, low, -0.30),
                          (x + dx * 1.3, 0.012, -0.42 - 0.03 * (k % 3)), (x + dx * 0.8, 0.012, -0.58 - 0.02 * (k % 5))], 3), 0.0085, mat, seg=4)
    p.build()


def parking_meter():
    """Parkuhr mit rundem Kopf: nimmt nur Rechenzeit."""
    p = Model("parkuhr")
    up(p, [(-FOOT, 0.0), (-FOOT, 0.10), (0.025, 0.10), (0.04, 0.075), (0.045, 0.036), (1.02, 0.036), (1.04, 0.055), (1.08, 0.060), (1.09, 0.0)], "frame", seg=14)
    head = [(-0.125, 0.0), (0.125, 0.0), (0.135, 0.20), (0.135, 0.33), (-0.135, 0.33), (-0.135, 0.20)]
    p.merge(lib.prism(lib.rounded(head, [0.04, 0.04, 0.04, 0.13, 0.13, 0.04], 6), X, Y, Z, -0.075, 0.075, (0, 1.08, 0)), "tint")
    p.box((0, 1.10, 0), (0.29, 0.030, 0.17), "tint", 0.012, seg=1)
    with p.on("-z", (0, 1.30, -0.075)) as q:
        q.plate(circle(0, 0.0, 0.092, 24), "steel", -0.002, 0.012)
        q.ink(circle(0, 0.0, 0.078, 22), "white", 21)
        q.quads([(0.062 * math.cos(math.radians(20 + 20 * k)), 0.062 * math.sin(math.radians(20 + 20 * k)) - 0.012, 0.007, 0.007) for k in range(8)], "ink", 0.0145)
        q.ink([(-0.005, -0.02), (0.005, -0.02), (-0.046, 0.030)], "city_red", 24)
        q.box((0, -0.145, 0.006), (0.12, 0.050, 0.014), "steel", 0.006, seg=1)
        q.quads([(0.030, -0.145, 0.006, 0.032), (-0.028, -0.145, 0.034, 0.006)], "ink", 0.0138)
    with p.on("+z", (0, 1.27, 0.075)) as q:
        q.plate(rect(0, 0, 0.15, 0.19), "steel", -0.002, 0.008, r=0.02)
        q.cyl((0, 0, 0.010), 0.014, 0.010, "ink", "z", seg=10, r=0.0)
    p.build()


def lens(p, y, mat, z=-0.30):
    p.cyl((0, y, z), 0.105, 0.018, mat, "z", seg=20, r=0.008)


def visor(p, y, z=-0.30):
    """Schute über einer Leuchte."""
    ring = [(0.128 * math.cos(math.radians(a)), 0.128 * math.sin(math.radians(a))) for a in range(-15, 196, 21)]
    ring += [(0.114 * math.cos(math.radians(a)), 0.114 * math.sin(math.radians(a))) for a in range(195, -16, -21)]
    p.merge(lib.prism(ring, X, Y, Z, z - 0.13, z + 0.01, (0, y, 0)), "ink")


def traffic_light():
    """Ampel, Leuchten nach -Z. Das gelbe Licht ist ein eigenes Modell und blinkt (CityDecor)."""
    p = Model("ampel")
    up(p, [(-FOOT, 0.0), (-FOOT, 0.16), (0.035, 0.16), (0.06, 0.12), (0.10, 0.072), (3.22, 0.060), (3.26, 0.040), (3.27, 0.0)], "frame", seg=14)
    p.box((0, 2.78, -0.17), (0.34, 1.02, 0.24), "ink", 0.055)
    p.merge(lib.prism(lib.rounded(rect(0, 2.78, 0.52, 1.20), 0.09, 5), X, Y, Z, -0.075, -0.050), "ink")
    p.merge(lib.prism(lib.rounded(rect(0, 2.78, 0.545, 1.225), 0.10, 5), X, Y, Z, -0.052, -0.035), "white")
    for y in (2.42, 3.12):
        p.box((0, y, -0.03), (0.09, 0.05, 0.12), "frame", 0.0)
    for y, mat in ((3.10, "city_red"), (2.46, "pcb")):
        lens(p, y, mat)
        visor(p, y)
    visor(p, 2.78)
    # Fußgängersignal zur Seite, darunter der Taster
    with p.placed(move(0, 2.20, 0, -math.pi / 2)) as q:
        q.box((0, 0, -0.145), (0.24, 0.50, 0.16), "ink", 0.035, seg=1)
        for s, mat in ((1, "city_red"), (-1, "pcb")):
            with q.on("-z", (0, s * 0.115, -0.2256)) as f:
                f.ink(circle(0, 0, 0.088, 18), "rack_dark")
                blob_figure(f, mat, s < 0)
    p.box((0, 1.10, -0.085), (0.13, 0.20, 0.07), "damper", 0.022, seg=1)
    with p.on("-z", (0, 1.10, -0.1205)) as q:
        q.ink(circle(0, 0.040, 0.030, 14), "ink")
        q.cyl((0, -0.040, 0.004), 0.026, 0.012, "steel", "z", seg=14, r=0.003)
    p.box((0, 1.62, -0.070), (0.46, 0.30, 0.014), "white", 0.006, seg=1)       # Hinweistafel
    p.box((0, 1.62, -0.0775), (0.43, 0.27, 0.002), "damper", 0.0)
    for y in (1.52, 1.72):
        p.cyl((0, y, 0), 0.075, 0.025, "steel", "y", seg=12, r=0.0)
    p.build()
    lamp = Model("ampel_licht")
    lens(lamp, 2.78, "city_amber")
    lamp.build()


def blob_figure(q, mat, walking):
    """Ampelblob: stehend oder gehend."""
    q.ink([(0.034 * math.cos(a), 0.008 + 0.050 * math.sin(a)) for a in [math.tau * k / 14 for k in range(14)]], mat, 2)
    if walking:
        q.ink([(-0.030, -0.030), (-0.008, -0.036), (-0.030, -0.070), (-0.050, -0.070)], mat, 2)
        q.ink([(0.008, -0.036), (0.030, -0.030), (0.054, -0.062), (0.030, -0.070)], mat, 2)
    else:
        for s in (-1, 1):
            q.ink(rect(s * 0.017, -0.052, 0.018, 0.036), mat, 2)


# --- Wahlkampf ------------------------------------------------------------------------------------

def poster(name, portrait):
    """Wahlplakat an zwei Latten, 0,95 × 1,25 m; Hintergrund über tint, Text setzt das Spiel."""
    p = Model(name)
    for s in (-1, 1):
        p.box((s * 0.36, 0.86 - FOOT / 2, 0.035), (0.045, 1.72 + FOOT, 0.032), "wood", 0.006, seg=1)
    p.box((0, 1.10, 0), (0.95, 1.25, 0.022), "white", 0.006, seg=1)
    for name_, z in (("-z", -0.0112), ("+z", 0.0112)):
        with p.on(name_, (0, 1.10, z)) as q:
            if name_ == "+z":
                q.ink(rect(0, 0, 0.91, 1.21), "card")
                continue
            q.ink(rect(0, 0.13, 0.91, 0.95), "tint")
            q.ink(rect(0, -0.475, 0.91, 0.26), "ink", 2)
            portrait(q)
    p.build()


def bust(q, skin):
    """Schultern und Kopf eines Blobs mit freundlichem Blick."""
    outline = [(-0.30, -0.345), (0.30, -0.345), (0.275, 0.02), (0.20, 0.27), (0.0, 0.37), (-0.20, 0.27), (-0.275, 0.02)]
    q.ink(outline, skin, 2, r=0.16, seg=6)
    for s in (-1, 1):
        q.ink([(s * 0.095 + 0.062 * math.cos(math.tau * k / 16), 0.10 + 0.075 * math.sin(math.tau * k / 16)) for k in range(16)], "white", 3)
        q.ink(circle(s * 0.085, 0.10, 0.034, 12), "ink", 4)
        q.ink(circle(s * 0.085 + 0.012, 0.115, 0.010, 8), "white", 5)


def smile(q, y, w, mat="ink"):
    top = [(w * math.cos(math.radians(a)), y + w * 0.62 * math.sin(math.radians(a))) for a in range(180, 361, 20)]
    q.ink(top, mat, 4)


def portrait_a(q):
    """Kandidat mit Krawatte und Haartolle."""
    bust(q, "spring")
    smile(q, -0.02, 0.085)
    q.ink([(-0.035, -0.20), (0.035, -0.20), (0.055, -0.345), (-0.055, -0.345)], "city_red", 4)
    q.ink([(-0.045, -0.16), (0.045, -0.16), (0.025, -0.205), (-0.025, -0.205)], "city_red", 4)
    q.ink([(-0.17, 0.29), (-0.02, 0.33), (0.13, 0.30), (0.19, 0.37), (0.06, 0.45), (-0.12, 0.42)], "ink", 4, r=0.04)


def portrait_b(q):
    """Kandidatin der Wissenschaft: Brille und Fliege."""
    bust(q, "pcb")
    for s in (-1, 1):
        ring = circle(s * 0.10, 0.10, 0.098, 20)
        hole = circle(s * 0.10, 0.10, 0.080, 20)
        for k in range(20):
            j = (k + 1) % 20
            q.ink([ring[k], ring[j], hole[j], hole[k]], "ink", 6)
    q.ink(rect(0, 0.115, 0.05, 0.016), "ink", 6)
    q.ink(rect(0, -0.06, 0.12, 0.020), "ink", 4, r=0.008)
    for s in (-1, 1):
        q.ink([(0, -0.205), (s * 0.09, -0.155), (s * 0.09, -0.255)], "blink", 4)
    q.ink(circle(0, -0.205, 0.022, 10), "city_red", 5)


def portrait_c(q):
    """Der dritte Kandidat ist ein Server."""
    q.ink(rect(0, -0.02, 0.56, 0.65), "frame", 2, r=0.05)
    for y in (-0.26, -0.18, 0.24):
        q.ink(rect(0, y, 0.48, 0.055), "engine", 3, r=0.01)
        q.quads([(0.17, y, 0.05, 0.022)], "led", 0.0026)
    q.ink(rect(0, 0.03, 0.44, 0.28), "ink", 3, r=0.03)
    for s in (-1, 1):
        q.ink(rect(s * 0.09, 0.085, 0.045, 0.075), "led", 4, r=0.012)
    smile(q, 0.005, 0.085, "led")


def build():
    shelter()
    bus_sign()
    bike_rack()
    bike()
    cargo_bike()
    lonely_wheel()
    scooter()
    charger()
    cable_chain()
    cabinet("verteiler", False)
    cabinet("verteiler_offen", True)
    parking_meter()
    traffic_light()
    poster("wahlplakat_a", portrait_a)
    poster("wahlplakat_b", portrait_b)
    poster("wahlplakat_c", portrait_c)
