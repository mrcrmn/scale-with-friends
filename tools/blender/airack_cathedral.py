"""„Verdia Cathedral 36“: gotischer Schrank. 36 Einschübe im Spitzbogenportal, Kupferschiene als Mittelpfosten, Kirchenfenster als Statuslicht."""

import math
import random

from mathutils import Matrix

import swf_lib as lib
from airack_parts import (BACK, Model, apex, arch, circle, clip, coupling, display, duct, guard, inset, move, rect, rotor, rounded, type_plate)

ID = "airack_cathedral"
HALF, FRONT = 0.330, 0.470                                                       # Gehäuse: halbe Breite, Vorderseite
EAVE, TOP = 1.930, 2.330                                                         # Traufe und First
FOOT, SPRING, C = 0.345, 1.450, 0.175                                            # Portal: Schwelle, Kämpfer, Mitte der Bögen
DEEP = 0.360                                                                     # Rückwand des Portals
ROSE = (0.0, 1.618)
DISPLAY = [0.0, 0.973, 0.452, 0.0, 0.0, 0.240, 0.115]
PLATE = [0.0, 0.272, FRONT + 0.005, 0.0, 0.0, 0.190, 0.090]
GLASS = ("ai_glow_cathedral", "ai_stain_blue", "ai_stain_rose", "ai_stain_gold")
FANS = [(-0.142, 0.630), (0.142, 0.630)]


def foil(n, x, y, d, r, seg=6, turn=math.pi / 2):
    """Drei- oder Vierpass: n Kreisbögen um die Mitte."""
    a = math.pi / n
    s = d * math.cos(a) + math.sqrt(r * r - (d * math.sin(a)) ** 2)
    end = math.atan2(s * math.sin(a), s * math.cos(a) - d)
    out = []
    for i in range(n):
        t = turn + math.tau * i / n
        for k in range(seg):
            b = -end + 2 * end * k / seg
            out.append((x + d * math.cos(t) + r * math.cos(t + b), y + d * math.sin(t) + r * math.sin(t + b)))
    return out


def body(p):
    p.shell(0.800, 1.120, 0.000, 0.140, 0.030, "ai_stone_dark", 0.006, 0.022, seg=4)
    p.shell(0.750, 1.050, 0.138, 0.200, 0.024, "ai_stone", 0.0, 0.014, seg=4)
    house = [(HALF, 0.196), (HALF, EAVE), (0, TOP), (-HALF, EAVE), (-HALF, 0.196)]
    p.case(house, "ai_stone", -FRONT, FRONT, 0.010, 0.010, arch(0.285, FOOT, SPRING, C, 10), DEEP, "ai_stone_dark", steps=2)
    p.tile(arch(0.287, FOOT - 0.002, SPRING, C, 10), "ai_black", DEEP - 0.01, DEEP, 0.0)
    # Gurtgesims rundum
    p.shell(0.700, 0.980, 1.905, 1.945, 0.012, "ai_stone_dark", 0.012, 0.010, seg=1, steps=2)
    # Strebepfeiler mit Fialen
    for sx in (-1, 1):
        for sz in (-1, 1):
            c = (sx * 0.345, sz * 0.465)                                          # innen 5 mm hinter dem Portalrahmen (x = 0,286)
            p.shell(0.108, 0.118, 0.196, 0.900, 0.008, "ai_stone", 0.0, 0.0, c, 1)
            p.shell(0.108, 0.118, 0.898, 0.950, 0.008, "ai_copper", 0.0, 0.0, c, 1, top=(0.096, 0.096))
            p.shell(0.092, 0.092, 0.946, 1.900, 0.008, "ai_stone", 0.0, 0.0, c, 1)
            p.shell(0.120, 0.120, 1.888, 1.960, 0.008, "ai_stone_dark", 0.010, 0.010, c, 1, 2)
            p.shell(0.080, 0.080, 1.956, 2.060, 0.006, "ai_stone", 0.0, 0.0, c, 1)
            p.shell(0.100, 0.100, 2.056, 2.084, 0.006, "ai_copper", 0.008, 0.008, c, 1, 1)
            p.shell(0.084, 0.084, 2.082, 2.250, 0.006, "ai_verdigris", 0.0, 0.0, c, 1, top=(0.010, 0.010))
            p.turned([(2.232, 0.004), (2.240, 0.014), (2.254, 0.018), (2.268, 0.014), (2.278, 0.006), (2.300, 0.0)], "ai_gold", (c[0], 0, c[1]), "y", 10)


def roof(p):
    """Kupferdach mit Stehfalzen, davor und dahinter Giebelkanten mit Krabben, oben der Dachreiter."""
    run = math.hypot(HALF, TOP - EAVE)
    for s in (-1, 1):
        # örtlich: x den Hang hinauf, y senkrecht zum Hang, z entlang des Firsts
        c, n = HALF / run, (TOP - EAVE) / run
        m = Matrix(((-s * c, s * n, 0, s * HALF), (n, c, 0, EAVE), (0, 0, -s, 0), (0, 0, 0, 1)))
        with p.placed(m) as q:
            q.box((run / 2 - 0.006, 0.010, 0), (run + 0.050, 0.030, 0.800), "ai_verdigris", 0.006, seg=1)
            for k in range(9):
                q.box((run / 2 - 0.004, 0.030, -0.340 + k * 0.085), (run + 0.036, 0.016, 0.012), "ai_verdigris", 0.003, seg=1)
            for z in (-0.4425, 0.4425):
                q.box((run / 2 + 0.010, 0.016, z), (run + 0.010, 0.046, 0.075), "ai_stone_dark", 0.008, seg=2)
                for k in range(5):
                    q.orb((0.120 + k * 0.088, 0.046, z), 0.019, "ai_gold", 8, 4)
    p.box((0, TOP + 0.030, 0), (0.044, 0.040, 0.790), "ai_copper", 0.010, seg=2)
    for k in range(9):
        p.orb((0, TOP + 0.054, -0.340 + k * 0.085), 0.013, "ai_gold", 6, 4)
    for z in (-0.4425, 0.4425):                                                    # Kreuzblumen auf den Giebeln
        p.box((0, TOP + 0.045, z), (0.040, 0.060, 0.050), "ai_stone_dark", 0.008, seg=2)
        p.turned([(TOP + 0.072, 0.012), (TOP + 0.090, 0.012), (TOP + 0.100, 0.026), (TOP + 0.112, 0.026), (TOP + 0.124, 0.010), (TOP + 0.170, 0.0)],
                 "ai_gold", (0, 0, z), "y", 10)


def portal(p, glow, leds):
    """Gestaffelte Bögen, darin zwei Spalten mit je 18 Einschüben und die Kupferschiene."""
    p.frame(arch(0.318, FOOT - 0.033, SPRING, C, 10), arch(0.286, FOOT - 0.001, SPRING, C, 10), "ai_stone_dark", FRONT - 0.004, FRONT + 0.034, 0.010, 3)
    p.frame(arch(0.285, FOOT, SPRING, C, 10), arch(0.268, FOOT + 0.017, SPRING, C, 10), "ai_copper", DEEP, FRONT + 0.012, 0.006, 2)
    glow.frame(arch(0.267, FOOT + 0.018, SPRING, C, 10), arch(0.259, FOOT + 0.026, SPRING, C, 10), "ai_glow_cathedral", DEEP, 0.440, 0.003, 1)
    pitch, y, rows = 0.0468, FOOT + 0.030 + 0.0246, []
    for k in range(18):
        rows.append(y)
        y += pitch + (0.160 if k == 10 else 0.0)
    for y in rows:
        for s in (-1, 1):
            x = s * 0.141
            p.tile(rect(x, y, 0.222, 0.0425), "ai_black", DEEP, 0.404, 0.0035)
            for k in range(5):                                                     # Lüftung als Reihe kleiner Spitzbögen
                a = x + s * (0.045 - 0.0265 * k)
                p.tile([(a - 0.009, y - 0.015), (a + 0.009, y - 0.015), (a + 0.009, y - 0.001), (a, y + 0.0085), (a - 0.009, y - 0.001)], "ai_champagne", 0.404, 0.408, 0.0)
            p.box((x + s * 0.084, y, 0.411), (0.014, 0.030, 0.014), "ai_copper", 0.0)
            leds.tile(rect(x - s * 0.090, y + 0.013, 0.026, 0.0055), "ai_led", 0.404, 0.409, 0.0)
            leds.tile(rect(x + s * 0.055, y + 0.013, 0.008, 0.0055), "ai_led", 0.404, 0.409, 0.0)
    # Sammelschiene mit Schraubköpfen
    p.tile(rect(0, (FOOT + 0.028 + 1.402) / 2, 0.034, 1.402 - FOOT - 0.028), "ai_copper", DEEP, 0.424, 0.006, 2)
    for y in rows[::2]:
        p.stud(0, y, 0.0075, "ai_gold", 0.424, 0.005, 6)
    # Kartusche mit dem Bildschirm, darüber der Sturz mit dem Namen
    p.tile(rect(0, DISPLAY[1], 0.505, 0.146), "ai_stone_dark", DEEP, 0.434, 0.008, 2, r=0.012, seg=2)
    display(p, *DISPLAY[:2], *DISPLAY[5:], z=0.434, bezel="ai_copper")
    for s in (-1, 1):
        p.tile(foil(4, s * 0.196, DISPLAY[1], 0.016, 0.017, 4), "ai_gold", 0.434, 0.440, 0.002)
        leds.stud(s * 0.196, DISPLAY[1], 0.010, "ai_led", 0.440, 0.006, 8)
    p.tile(rect(0, 1.428, 0.526, 0.062), "ai_stone", DEEP, 0.452, 0.008, 2)
    p.words("VERDIA CATHEDRAL 36", 0.050, 0.008, "ai_black", move(0, 1.4285, 0.452), res=1)


def tympanum(p, glow):
    """Bogenfeld mit der Rosette: Das Maßwerk dreht sich als Lüfterrad vor dem bunten Glas."""
    x, y = ROSE
    window = arch(0.262, 1.462, SPRING, C, 10)                                       # Rand steckt mitten im Leuchtband
    p.tile([(a, max(b, 1.460)) for a, b in window], "ai_stone_dark", DEEP, DEEP + 0.012, 0.0)
    z = DEEP + 0.012
    for i in range(16):
        a0, a1 = math.tau * (i - 0.44) / 16 + math.pi / 2, math.tau * (i + 0.44) / 16 + math.pi / 2
        seg = [(x + r * math.cos(a), y + r * math.sin(a)) for r, a in ((0.040, a0), (0.138, a0), (0.140, (a0 + a1) / 2), (0.138, a1), (0.040, a1))]
        glow.tile(seg, GLASS[(0, 1, 2, 3, 2, 1, 3, 1)[i % 8]], z, z + 0.008, 0.0)
    p.turned([(z, 0.146), (0.436, 0.146), (0.442, 0.150), (0.442, 0.156), (0.434, 0.162), (z, 0.162)], "ai_copper", (x, y, 0), "z", 32)
    glow.tile(foil(3, 0, 1.815, 0.013, 0.0145, 5), "ai_stain_gold", z, z + 0.010, 0.0)
    for s in (-1, 1):
        glow.tile(foil(3, s * 0.205, 1.500, 0.014, 0.0155, 5), "ai_stain_blue", z, z + 0.010, 0.0)


def rosette():
    b = Model(ID + "_fan_1", origin=(*ROSE, 0.418), parent=ID)
    with b.placed(b.xf) as q:
        for i in range(8):
            with q.placed(Matrix.Rotation(math.tau * i / 8, 4, "Z")) as r:
                petal = [(0.0165, 0.046), (0.0350, 0.092), (0.0310, 0.112), (0.0180, 0.130), (0.0, 0.1420)]
                petal += [(-a, b) for a, b in reversed(petal[:-1])]
                r.frame(petal, inset(petal, 0.0068), "ai_gold", -0.006, 0.006, 0.0026, 1)
        q.turned([(-0.006, 0.050), (0.004, 0.050), (0.009, 0.044), (0.009, 0.030), (0.020, 0.024), (0.024, 0.012), (0.024, 0.0)], "ai_gold", seg=16)
        q.frame(circle(0, 0, 0.1435, 32), circle(0, 0, 0.1370, 32), "ai_gold", -0.006, 0.006, 0.0025, 1)
    b.build()["spin"] = 0.7


def gable(p, glow):
    for z in (FRONT,):
        p.frame(foil(3, 0, 2.090, 0.038, 0.054, 7), foil(3, 0, 2.090, 0.038, 0.042, 7), "ai_copper", z - 0.002, z + 0.018, 0.006, 2)
        glow.lens(foil(3, 0, 2.090, 0.038, 0.0412, 7), "ai_stain_rose", z, z + 0.010, 0.55, 2)
    for s in (-1, 1):
        glow.lens(circle(s * 0.168, 1.996, 0.018, 12), "ai_stain_gold", FRONT, FRONT + 0.008, 0.5, 2)
        p.frame(circle(s * 0.168, 1.996, 0.026, 12), circle(s * 0.168, 1.996, 0.0185, 12), "ai_copper", FRONT - 0.002, FRONT + 0.012, 0.003, 1)


def windows(p, glow):
    """Je Seite drei Lanzettfenster mit Rautenglas: unten Grün, nach oben über Blau und Rosé zu Gold."""
    rng = random.Random(36)
    shape = lambda h: arch(h, 0.440 + (0.092 - h), 1.560, 0.060, 6)
    y1 = apex(0.070, 1.560, 0.060)
    w, h = 0.0467, 0.074                                                           # halbe Rautenmaße
    for name, x in (("+x", HALF), ("-x", -HALF)):
        with p.on(name, (x, 0, 0)) as q, glow.on(name, (x, 0, 0)) as g:
            for cx in (-0.262, 0.0, 0.262):
                with q.placed(move(cx)) as f:
                    f.tile(shape(0.086), "ink", 0.0, 0.004, 0.0)
                    f.frame(shape(0.104), shape(0.078), "ai_stone_dark", -0.002, 0.030, 0.008, 2)
                    f.tile(rect(0, 0.408, 0.236, 0.030), "ai_stone_dark", -0.002, 0.042, 0.006, 2)
                    for y in (0.780, 1.170):
                        f.box((0, y, 0.013), (0.160, 0.010, 0.010), "ai_copper", 0.0)
                inner = shape(0.076)
                with g.placed(move(cx)) as f:
                    for row in range(18):
                        for col in range(-1, 3):
                            px, py = (col - 0.5 * (row % 2 == 0)) * 2 * w, 0.450 + row * h
                            if abs(px) > 0.12:
                                continue
                            pane = clip(inset([(px + w, py), (px, py + h), (px - w, py), (px, py - h)], 0.0045), inner)
                            if not pane or abs(lib.area(pane)) < 0.0002:
                                continue
                            t = (py - 0.45) / (y1 - 0.45) * 3.4 + rng.uniform(-1.05, 1.05)
                            f.tile(pane, GLASS[max(0, min(3, int(t)))], 0.004, 0.009, 0.0)
            for cx in (-0.262, 0.0, 0.262):                                        # Zuluft: Vierpässe unter den Fenstern
                q.frame(foil(4, cx, 0.302, 0.028, 0.034, 4), foil(4, cx, 0.302, 0.028, 0.025, 4), "ai_stone_dark", -0.002, 0.014, 0.004, 1)
                q.tile(foil(4, cx, 0.302, 0.028, 0.0255, 4), "ink", 0.0, 0.004, 0.0)
            for cx, y, w2 in ((-0.33, 1.800, 0.10), (-0.10, 1.840, 0.15), (0.24, 1.812, 0.12), (0.34, 0.240, 0.08), (-0.20, 0.236, 0.07)):
                q.tile(rect(cx, y, w2, 0.044), "ai_stone", 0.0, 0.008, 0.004)      # einzelne Quader treten hervor
            for cx in (-0.131, 0.131):                                             # Halbsäulen mit Leuchtern dazwischen
                q.tube([(cx, 0.200, 0.006), (cx, 1.720, 0.006)], 0.016, "ai_stone_dark", seg=8)
                q.turned([(1.700, 0.018), (1.720, 0.028), (1.745, 0.030), (1.750, 0.0)], "ai_copper", (cx, 0, 0.004), "y", 10)


def gargoyle(p, glow, s):
    """Wasserspeier: verschlafener Kobold, der aus der vorderen Ecke schaut."""
    m = Matrix.Translation((s * 0.345, 1.812, 0.508)) @ Matrix.Rotation(s * 0.45, 4, "Y") @ Matrix.Rotation(0.12, 4, "X")
    with p.placed(m) as q, glow.placed(m) as g:
        q.merge(lib.ball(0.040), "ai_stone_dark", Matrix.Translation((0, 0, 0.026)) @ Matrix.Diagonal((1.05, 0.92, 1.15, 1)))
        q.merge(lib.ball(0.022), "ai_stone_dark", Matrix.Translation((0, -0.014, 0.068)) @ Matrix.Diagonal((1.35, 0.8, 1.0, 1)))
        for e in (-1, 1):
            q.cyl((e * 0.030, 0.042, 0.018), 0.013, 0.040, "ai_stone_dark", "y", r2=0.001, seg=6, r=0.0, rot=(0, 0, -e * 0.55))
            g.orb((e * 0.017, 0.011, 0.068), 0.0078, "ai_glow_cathedral", 6, 4)


def candles(p, glow):
    """Opferkerzen auf der Stufe: je Kerze ein Gebet für 99,9 %."""
    for x, h in ((-0.250, 0.050), (-0.212, 0.074), (-0.176, 0.040), (0.178, 0.062), (0.214, 0.042), (0.250, 0.078)):
        p.cyl((x, 0.198 + h / 2, 0.497), 0.0135, h, "ai_champagne", seg=8, r=0.003)
        glow.turned([(0.200 + h, 0.0025), (0.210 + h, 0.0072), (0.220 + h, 0.0050), (0.236 + h, 0.0)], "ai_stain_gold", (x, 0, 0.497), "y", 6)


def rear(p):
    with p.on("-z", (0, 0, -FRONT)) as q:
        # Giebel: vergitterter Vierpass und der gute Rat
        q.frame(foil(4, 0, 2.110, 0.036, 0.046, 5), foil(4, 0, 2.110, 0.036, 0.034, 5), "ai_copper", -0.002, 0.016, 0.005, 2)
        q.tile(foil(4, 0, 2.110, 0.036, 0.0345, 5), "ink", 0.0, 0.004, 0.0)
        q.words("CONFESS YOUR BUGS", 0.040, 0.006, "ai_black", move(0, 1.985), res=1)
        # Orgelpfeifen als Wärmerohre
        q.tile(rect(0, 0.905, 0.560, 0.080), "ai_stone_dark", 0.0, 0.070, 0.010, 2, r=0.012, seg=2)
        for k in range(7):
            x, top = (k - 3) * 0.076, 1.800 - 0.105 * abs(k - 3)
            q.turned([(0.940, 0.010), (0.985, 0.029), (top, 0.029), (top, 0.022), (top - 0.03, 0.022)], "ai_copper", (x, 0, 0.034), "y", 14)
            for y in (top - 0.045, 1.110):
                q.turned([(y - 0.008, 0.028), (y - 0.006, 0.032), (y + 0.006, 0.032), (y + 0.008, 0.028)], "ai_gold", (x, 0, 0.034), "y", 14)
            q.tile([(x - 0.016, 1.030), (x + 0.016, 1.030), (x + 0.016, 1.052), (x, 1.074), (x - 0.016, 1.052)], "ink", 0.050, 0.0665, 0.002)
        for y in (1.210, 1.440):
            q.box((0, y, 0.030), (0.560 if y < 1.4 else 0.440, 0.026, 0.074), "ai_stone_dark", 0.006, seg=2)
        for x, y in FANS:
            with q.placed(move(-x, y)) as f:
                f.tile(rounded(rect(0, 0, 0.270, 0.290), 0.030, 3), "ai_stone_dark", 0.0, 0.010, 0.005, 2)
                duct(f, 0.120, "ai_copper", "ink", 0.012, 0.0, z=0.010, seg=24)
                with f.placed(move(0, 0, 0.028)) as g:
                    guard(g, 0.127, "ai_copper", 2, 8, 0.014, 0.0030, seg=24)
        q.tile(rect(0, 0.350, 0.560, 0.200), "ai_champagne", 0.0, 0.008, 0.004, 2, r=0.020)
        for x, mat, text in ((-0.205, "gpu_cold", "HOLY WATER"), (-0.090, "gpu_hot", "HELL")):
            coupling(q, x, 0.365, 0.026, mat, 0.008)
            q.label(text, 0.018, "ink", move(x, 0.297), 0.008)
        for k in range(4):
            x = 0.030 + k * 0.066
            q.tile(rect(x, 0.385, 0.050, 0.060), "ink", 0.008, 0.016, 0.003, r=0.008, seg=2)
            for dx in (-0.010, 0.010):
                q.box((x + dx, 0.385, 0.018), (0.005, 0.018, 0.005), "steel", 0.0)
            q.tile(rect(x, 0.310, 0.040, 0.028), "ink", 0.008, 0.014, 0.002)


def build():
    p = Model(ID)
    glow, leds = Model(ID + "_glow", parent=ID), Model(ID + "_leds", parent=ID)
    for step in ("body", "roof", "portal", "tympanum", "gable", "windows", "candles", "rear"):
        args = {"portal": (p, glow, leds), "tympanum": (p, glow), "gable": (p, glow), "windows": (p, glow), "candles": (p, glow)}.get(step, (p,))
        globals()[step](*args)
        p.spent(step)
    for s in (-1, 1):
        gargoyle(p, glow, s)
    p.spent("gargoyle")
    p.words("PRAY FOR UPTIME", 0.066, 0.008, "ai_champagne", move(0, 0.070, 0.560), res=1)
    type_plate(p, *PLATE[:2], *PLATE[5:], "CATHEDRAL 36", "36x HOLY GPU / 72 kW", FRONT)
    p.spent("Schrift")
    ob = p.build()
    ob["plate"], ob["display"] = PLATE, DISPLAY
    glow.build()
    leds.build()
    rosette()
    for i, (x, y) in enumerate(FANS):
        rotor("%s_fan_%d" % (ID, i + 2), ID, (x, y, -FRONT - 0.024), 0.113, 0.034, ("ai_champagne", "ink"), 7, 12.0, rot=BACK, cap="ai_copper", depth=0.45)
