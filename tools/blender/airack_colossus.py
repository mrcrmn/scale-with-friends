"""„Verdia Colossus 72“: Doppelschrank in Schwarz und Gold. 36 Einschübe mit je zwei Chips, Kabelkaskade in der Mitte, darüber ein Koloss."""

import math

from mathutils import Matrix, Vector

import swf_lib as lib
from airack_parts import BACK, UP, Model, display, duct, flange, guard, inset, move, pipe, rect, rotor, rounded, type_plate

ID = "airack_colossus"
TX, FRONT, DEEP = 0.410, 0.500, 0.360                                            # Mitte eines Turms, Vorderseite, Rückwand der Nische
LOW, HIGH = 0.330, 1.960                                                         # Nische unten und oben
PITCH, SWITCH = 0.0775, 0.190                                                    # Einschub, Höhe des Netzwerkblocks in der Mitte
DISPLAY = [0.0, 1.145, 0.558, 0.0, 0.0, 0.232, 0.132]
PLATE = [-TX, 0.222, FRONT + 0.005, 0.0, 0.0, 0.220, 0.100]
REAR_FANS = [(-TX, 1.640), (TX, 1.640), (-TX, 1.235), (TX, 1.235)]
TOP = 2.232


def rows():
    y = LOW + 0.0225 + PITCH / 2
    return [y + k * PITCH + (SWITCH if k > 8 else 0.0) for k in range(18)]


def towers(p):
    p.shell(1.380, 1.240, 0.000, 0.118, 0.045, "ai_black", 0.006, 0.020)
    p.shell(1.390, 1.250, 0.066, 0.080, 0.050, "ai_gold", 0.003, 0.003, steps=1)
    p.box((0, 1.075, -0.040), (0.285, 1.930, 0.840), "ink", 0.0)                   # Rückgrat zwischen den Türmen
    for s in (-1, 1):
        x = s * TX
        niche = rounded(rect(x, (LOW + HIGH) / 2, 0.450, HIGH - LOW), 0.014, 3)
        p.case(rounded(rect(x, 1.108, 0.540, 1.984), 0.022, 3), "ai_black", -FRONT, FRONT, 0.014, 0.014, niche, DEEP, "ink", steps=3)
        p.tile(inset(niche, -0.002), "ink", DEEP - 0.01, DEEP, 0.0)
        p.frame(inset(niche, -0.020), inset(niche, -0.0015), "ai_gold", FRONT - 0.004, FRONT + 0.012, 0.005, 2)


def trays(p, leds, glow):
    """36 goldene Einschübe, je zwei Chips. u zählt vom Rückgrat nach außen."""
    for s in (-1, 1):
        at = lambda u: s * (TX + u)
        for y in rows():
            p.tile(rect(at(-0.035), y, 0.340, 0.0700), "ai_gold", DEEP, 0.440, 0.005)
            p.flat(rect(at(-0.183), y, 0.026, 0.030), "ink", 0.440)
            for u in (-0.152, 0.062):
                p.tile(rect(at(u), y, 0.013, 0.050), "ai_black", 0.440, 0.462, 0.0)
            p.flat(rect(at(-0.045), y - 0.0165, 0.176, 0.021), "ink", 0.440)
            for u in (-0.090, 0.000):
                p.tile(rect(at(u), y + 0.0130, 0.074, 0.028), "ai_black", 0.440, 0.447, 0.0)
                leds.flat(rect(at(u - 0.026), y + 0.0130, 0.007, 0.014), "ai_led", 0.447)
            for v, u1, mat in ((0.015, 0.168, "ai_hose_cold"), (-0.015, 0.202, "ai_hose_warm")):
                p.tile(rect(at(0.102), y + v, 0.021, 0.021), "steel", 0.440, 0.462, 0.0)
                p.tube([(at(0.102), y + v, 0.455), (at(0.108), y + v, 0.486), (at(u1 - 0.010), y + v - 0.003, 0.486), (at(u1), y + v - 0.003, 0.448)], 0.0064, mat, seg=5)
        for u, mat in ((0.168, "ai_hose_cold"), (0.202, "ai_hose_warm")):
            p.tube([(at(u), LOW + 0.012, 0.436), (at(u), HIGH - 0.012, 0.436)], 0.0130, mat, seg=10)
            for y in (LOW + 0.018, 1.145, HIGH - 0.018):
                p.cyl((at(u), y, 0.436), 0.0162, 0.020, "ai_gold", "y", seg=10, r=0.003)
        # Netzwerkblock: vier flache Einschübe voller Buchsen
        for k in range(4):
            y = 1.145 + (k - 1.5) * 0.0455
            p.tile(rect(at(-0.035), y, 0.340, 0.0410), "ai_champagne", DEEP, 0.436, 0.004)
            p.quads([(at(-0.180 + 0.0265 * i), y, 0.019, 0.017) for i in range(9)], "ink", 0.440)
            glow.flat(rect(at(0.098), y, 0.040, 0.010), "ai_glow_colossus", 0.436)


def cascade(p, glow):
    """Kabelkaskade: außen liegende Bahnen biegen zuerst ab, darum kreuzt sich nichts."""
    order = sorted(rows(), reverse=True)
    for s in (-1, 1):
        for k, y in enumerate(order):
            lane = 0.0150 + 0.0112 * (8 - k // 2)
            z = 0.4560 if k % 2 == 0 else 0.4430
            a, b, c, d = (Vector(v) for v in ((lane, min(2.020, y + 0.125), z), (lane, y - 0.012, z + 0.010), (0.196, y - 0.010, 0.640), (0.2270, y, 0.444)))
            bow = [a * (1 - t) ** 3 + b * (3 * t * (1 - t) ** 2) + c * (3 * t * t * (1 - t)) + d * t ** 3 for t in (0, 0.16, 0.31, 0.44, 0.56, 0.68, 0.80, 0.91, 1)]
            pts = [Vector((lane, 2.030, z))] + bow
            p.tube([(s * v[0], v[1], v[2]) for v in pts], 0.0052, ("ai_hose_gold", "ai_hose_gold", "ai_hose_pale")[(k // 2) % 3], seg=5)
        p.tile(rect(s * 0.1285, 1.120, 0.0190, 1.600), "ai_black", 0.370, 0.470, 0.003)
        glow.tile(rect(s * 0.1285, 1.120, 0.0105, 1.570), "ai_glow_colossus", 0.470, 0.482, 0.003)
    for y in (1.870, 1.560, 0.800, 0.490):                                         # Kämme halten die Bahnen auf Abstand
        left = sum(1 for v in order[::2] if v < y - 0.03)
        w = 2 * (0.0150 + 0.0112 * max(0, left - 1) + 0.010)
        p.box((0, y, 0.448), (w, 0.020, 0.046), "ai_black", 0.005, seg=1)
        for s in (-1, 1):
            p.stud(s * 0.004, y, 0.0045, "ai_gold", 0.471, 0.003, 6)
    p.tile(rect(0, 0.262, 0.262, 0.120), "ai_black", 0.37, 0.482, 0.008, 2)
    p.label("36+36", 0.052, "ai_gold", move(0, 0.262), 0.482)


def buckle(p, leds):
    """Gürtelschnalle mit dem Bildschirm quer über dem Rückgrat."""
    cut = lambda w, h, c: [(w, -h + c), (w, h - c), (w - c, h), (c - w, h), (-w, h - c), (-w, c - h), (c - w, -h), (w - c, -h)]
    y = DISPLAY[1]
    with p.placed(move(0, y)) as q:
        q.tile(cut(0.176, 0.122, 0.040), "ai_gold", 0.500, 0.532, 0.008, 3)
        q.tile(cut(0.162, 0.108, 0.036), "ai_black", 0.532, 0.540, 0.003, 1)
    p.box((0, y, 0.450), (0.240, 0.180, 0.110), "ai_black", 0.004, seg=1)
    display(p, *DISPLAY[:2], *DISPLAY[5:], z=0.540, bezel="ai_gold")
    for k in range(6):
        leds.stud(-0.050 + 0.020 * k, y - 0.0955, 0.0050, "ai_led", 0.540, 0.006, 8)


def medallion(p, glow):
    with p.placed(move(0, 1.968)) as q:
        q.turned([(0.440, 0.092), (0.512, 0.092), (0.520, 0.086), (0.520, 0.077), (0.512, 0.074), (0.512, 0.0)], "ai_gold", seg=32)
        q.turned([(0.512, 0.056), (0.518, 0.054), (0.518, 0.0)], "ai_black", seg=24)
        q.words("72", 0.074, 0.007, "ai_gold", move(0, 0, 0.518), 0.020, res=1)
    with glow.placed(move(0, 1.968)) as g:
        g.hoop([[(r * math.cos(math.tau * k / 32), r * math.sin(math.tau * k / 32), z) for k in range(32)] for r, z in ((0.0735, 0.513), (0.0715, 0.5175), (0.0590, 0.5175), (0.0570, 0.513))],
               "ai_glow_colossus")


def crown(p, glow):
    """Gestufte Turmköpfe, dazwischen Strahlenkranz und Sockel."""
    for s in (-1, 1):
        c = (s * TX, 0)
        p.shell(0.460, 0.860, 2.094, 2.166, 0.030, "ai_black", 0.0, 0.012, c, 4, 2)
        p.shell(0.470, 0.870, 2.112, 2.124, 0.034, "ai_gold", 0.003, 0.003, c, 4, 1)
        p.shell(0.360, 0.660, 2.162, TOP, 0.030, "ai_black", 0.0, 0.012, c, 4, 2)
        p.shell(0.370, 0.670, 2.182, 2.194, 0.034, "ai_gold", 0.003, 0.003, c, 4, 1)
        with p.on("+y", (s * TX, TOP, 0)) as q:
            duct(q, 0.140, "ai_gold", "ink", 0.012, 0.0, seg=22)
            with q.placed(move(0, 0, 0.020)) as g:
                guard(g, 0.147, "ai_gold", 1, 8, 0.014, 0.0034, seg=20)
    p.shell(0.296, 0.840, 2.030, 2.190, 0.020, "ai_black", 0.0, 0.014, seg=3, steps=2)
    p.shell(0.306, 0.850, 2.150, 2.162, 0.024, "ai_gold", 0.003, 0.003, seg=3, steps=1)
    # Strahlenkranz: abwechselnd lange und kurze Strahlen, die langen mit Leuchtkern
    with p.placed(move(0, 2.118)) as q, glow.placed(move(0, 2.118)) as g:
        for k in range(13):
            a = math.radians(9 + 13.5 * k)
            far = (0.418, 0.330)[k % 2]
            with q.placed(move(0, 0, 0, a - math.pi / 2)) as r, g.placed(move(0, 0, 0, a - math.pi / 2)) as h:
                w0, w1 = 0.0095, (0.030, 0.022)[k % 2]
                ray, mat = [(-w0, 0.080), (w0, 0.080), (w1, far - 0.028), (0.0, far), (-w1, far - 0.028)], "ai_gold" if k % 2 == 0 else "ai_champagne"
                r.tile(ray, mat, 0.434 - 0.006 * (k % 2), 0.452 - 0.006 * (k % 2), 0.004, 1)
                with r.placed(Matrix.Rotation(math.pi, 4, "Y")) as back:
                    back.tile(ray, mat, -0.436, -0.428, 0.003, 1)
                if k % 2 == 0:
                    h.tile([(-0.0045, 0.190), (0.0045, 0.190), (0.0115, 0.360), (0.0, 0.374), (-0.0115, 0.360)], "ai_glow_colossus", 0.452, 0.4565, 0.0)
    # Sockel des Kolosses
    p.shell(0.250, 0.190, 2.062, 2.092, 0.020, "ai_gold", 0.006, 0.006, (0, 0.520), 3, 2)
    p.shell(0.212, 0.156, 2.090, 2.112, 0.018, "ai_black", 0.0, 0.006, (0, 0.520), 3, 2)


def colossus(p, glow):
    """Der Koloss: ein Blob mit Strahlenkrone, Fackel und Grafikkarte unter dem Arm."""
    m = Matrix.Translation((0, 2.110, 0.528)) @ Matrix.Scale(0.93, 4)
    with p.placed(m) as q, glow.placed(m) as g:
        for s in (-1, 1):
            q.merge(lib.ball(0.030), "ai_gold", Matrix.Translation((s * 0.036, 0.016, 0.040)) @ Matrix.Diagonal((1.0, 0.62, 1.35, 1)))
        q.turned([(0.012, 0.0), (0.012, 0.058), (0.030, 0.077), (0.075, 0.085), (0.120, 0.083), (0.160, 0.074), (0.190, 0.058), (0.212, 0.034), (0.220, 0.0)], "ai_gold", (0, 0, 0), "y", 20)
        with q.placed(Matrix.Translation((0, 0.090, 0)) @ Matrix.Rotation(0.62, 4, "Z") @ Matrix.Diagonal((1.10, 1, 1.0, 1))) as t:   # Toga
            t.torus((0, 0, 0), 0.081, 0.0105, "ai_champagne", "y", 20, 6)
        for s in (-1, 1):
            q.orb((s * 0.029, 0.150, 0.0685), 0.0115, "ai_black", 8, 5)
            q.rod((s * 0.018, 0.1720, 0.0700), (s * 0.041, 0.1690 + 0.004 * s, 0.0640), 0.0032, "ai_black", 5, 0.0)
        q.tube([(-0.017, 0.127, 0.0790), (0.000, 0.1225, 0.0820), (0.017, 0.1290, 0.0785)], 0.0030, "ai_black", seg=5)
        # Strahlenkrone
        q.turned([(0.190, 0.061), (0.196, 0.066), (0.206, 0.060), (0.206, 0.040)], "ai_champagne", (0, 0, 0), "y", 18)
        for k in range(7):
            a = math.radians(12 + 26 * k)
            c, n = math.cos(a), math.sin(a)
            q.rod((0.046 * c, 0.196 + 0.022 * n, 0.012), (0.092 * c, 0.200 + 0.074 * n, 0.012), 0.0062, "ai_champagne", 6, 0.0)
        # rechter Arm mit Fackel
        q.tube([(-0.066, 0.110, 0.012), (-0.098, 0.128, 0.022), (-0.116, 0.172, 0.030), (-0.118, 0.222, 0.032)], 0.0185, "ai_gold", seg=8)
        q.orb((-0.118, 0.232, 0.032), 0.0230, "ai_gold", 10, 6)
        q.turned([(0.206, 0.0), (0.206, 0.0085), (0.262, 0.0110), (0.270, 0.0230), (0.286, 0.0270), (0.286, 0.0)], "ai_black", (-0.118, 0, 0.032), "y", 12)
        g.turned([(0.284, 0.0150), (0.300, 0.0240), (0.318, 0.0190), (0.338, 0.0090), (0.360, 0.0)], "ai_glow_colossus", (-0.118, 0, 0.032), "y", 10)
        # linker Arm mit Grafikkarte
        q.tube([(0.066, 0.104, 0.012), (0.098, 0.084, 0.034), (0.092, 0.064, 0.066), (0.074, 0.060, 0.080)], 0.0180, "ai_gold", seg=8)
        with q.placed(Matrix.Translation((0.066, 0.096, 0.094)) @ Matrix.Rotation(-0.22, 4, "Z")) as c:
            c.box((0, 0, 0), (0.052, 0.104, 0.020), "ai_black", 0.005, seg=1)
            for y in (-0.024, 0.024):
                c.turned([(0.010, 0.0185), (0.0135, 0.0185), (0.0135, 0.0135)], "ai_champagne", (0, y, 0), "z", 12)
                c.stud(0, y, 0.006, "ai_champagne", 0.010, 0.0035, 8)


def fronts(p):
    p.words("VERDIA", 0.098, 0.010, "ai_gold", move(-TX, 2.031, FRONT), 0.016, res=1)
    p.words("COLOSSUS", 0.098, 0.010, "ai_gold", move(TX, 2.031, FRONT), 0.016, res=1)
    type_plate(p, *PLATE[:2], *PLATE[5:], "COLOSSUS 72", "72x VERY LARGE GPU / 132 kW", FRONT)
    p.label("TOO BIG TO COOL", 0.047, "ai_champagne", move(TX, 0.222), FRONT)
    for s in (-1, 1):                                                              # Zierlinien fassen die Sockelfelder ein
        for y in (0.146, 0.292):
            p.tile(rect(s * TX, y, 0.440, 0.006), "ai_gold", FRONT, FRONT + 0.004, 0.0)


def sides(p, glow):
    """Art-déco-Relief: gestaffelte Lisenen mit goldenen Kanten, in der Mitte ein Lichtband."""
    for name, x in (("+x", 0.680), ("-x", -0.680)):
        with p.on(name, (x, 0, 0)) as q, glow.on(name, (x, 0, 0)) as g:
            for k, (dx, top) in enumerate(((0.0, 1.960), (0.104, 1.800), (0.208, 1.640), (0.312, 1.480))):
                for s in ((-1, 1) if k else (1,)):                                 # Wolkenkratzer: Lisenen mit Spitze, golden gerahmt
                    c = s * dx
                    tip = [(c - 0.044, 0.366), (c + 0.044, 0.366), (c + 0.044, top - 0.060), (c, top), (c - 0.044, top - 0.060)]
                    q.frame(tip, inset(tip, 0.0085), "ai_gold", 0.0, 0.014, 0.003, 1)
                    q.tile(inset(tip, 0.0085), "ai_black", 0.0, 0.006, 0.0)
                    if k:
                        q.quads([(c, top - 0.115, 0.012, 0.070), (c, 0.440, 0.012, 0.070)], "ai_gold", 0.010)
            g.tile(rect(0, 1.130, 0.018, 1.440), "ai_glow_colossus", 0.006, 0.0115, 0.0)
            q.tile(rect(0, 0.335, 0.760, 0.022), "ai_gold", 0.0, 0.012, 0.003)
            for k in range(8):
                q.flat(rounded(rect(-0.301 + 0.086 * k, 0.225, 0.030, 0.130), 0.0148, 3), "ink")


def rear(p):
    with p.on("-z", (0, 0, -FRONT)) as q:
        for x, y in REAR_FANS:
            with q.placed(move(-x, y)) as f:
                f.tile(rounded(rect(0, 0, 0.392, 0.392), 0.050, 3), "ai_champagne", 0.0, 0.010, 0.005, 2)
                duct(f, 0.160, "ai_gold", "ink", 0.014, 0.0, z=0.010, seg=22)
                with f.placed(move(0, 0, 0.032)) as g:
                    guard(g, 0.168, "ai_gold", 2, 8, 0.016, 0.0036, seg=20)
        for s in (-1, 1):
            q.tile(rect(s * TX, 0.760, 0.440, 0.330), "ai_champagne", 0.0, 0.008, 0.004, 2, r=0.024)
            for k in range(6):
                x, y = s * TX - 0.130 + 0.130 * (k % 3), 0.850 - 0.110 * (k // 3)
                q.tile(rect(x, y, 0.100, 0.084), "ink", 0.008, 0.018, 0.004, r=0.014, seg=1)
                q.quads([(x + dx, y, 0.008, 0.034) for dx in (-0.022, 0.0, 0.022)], "ai_gold", 0.022)
            for k in range(5):
                q.flat(rounded(rect(s * TX, 0.250 + 0.052 * k, 0.400, 0.024), 0.0118, 3), "ink")
        q.label("POWERED BY A SMALL RIVER", 0.024, "ink", move(-TX, 0.632), 0.008)
        q.label("MORTGAGE INSIDE", 0.028, "ink", move(TX, 0.632), 0.008)
        q.label("SERIOUSLY", 0.070, "ai_gold", move(-TX, 1.965), 0.0)
        q.label("EXPENSIVE", 0.070, "ai_gold", move(TX, 1.965), 0.0)
    for x, mat in ((-0.066, "ai_hose_warm"), (0.066, "ai_hose_cold")):             # Hauptleitungen steigen in der Mitte zur Decke
        pipe(p, [(x, 0.330, -0.440), (x, 0.330, -0.546), (x, 2.360, -0.546)], 0.045, mat, 0.080, 12, 4)
        flange(p, (x, 0.330, -0.468), 0.063, "z", "ai_gold", 5, 0.020, "ink", 16)
        for y in (0.700, 1.440, 2.160):
            p.cyl((x, y, -0.546), 0.0535, 0.030, "ai_gold", "y", seg=12, r=0.004)
        flange(p, (x, 2.364, -0.546), 0.063, "y", "ai_gold", 5, 0.022, "ink", 16)
        p.cyl((x, 2.382, -0.546), 0.036, 0.018, "ink", seg=14, r=0.004)


def build():
    p = Model(ID)
    glow, leds = Model(ID + "_glow", parent=ID), Model(ID + "_leds", parent=ID)
    for step, args in (("towers", ()), ("trays", (leds, glow)), ("cascade", (glow,)), ("buckle", (leds,)), ("medallion", (glow,)), ("crown", (glow,)),
                       ("colossus", (glow,)), ("fronts", ()), ("sides", (glow,)), ("rear", ())):
        globals()[step](p, *args)
        p.spent(step)
    ob = p.build()
    ob["plate"], ob["display"] = PLATE, DISPLAY
    glow.build()
    leds.build()
    for i, (x, y) in enumerate(REAR_FANS):
        rotor("%s_fan_%d" % (ID, i + 1), ID, (x, y, -FRONT - 0.026), 0.150, 0.043, ("ai_champagne", "ink"), 7, 12.0, rot=BACK, cap="ai_gold", depth=0.42)
    for i, s in enumerate((-1, 1)):
        rotor("%s_fan_%d" % (ID, i + 5), ID, (s * TX, TOP + 0.016, 0), 0.131, 0.038, ("ai_champagne", "ink"), 7, 9.0, rot=UP, cap="ai_gold", depth=0.38, small=True)
