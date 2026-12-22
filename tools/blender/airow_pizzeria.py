"""„The Full Pizzeria“: zwölf Wafer in zwei Etagen, Markise, Schornsteine und Ofenthermometer."""

import math

from mathutils import Matrix

from airack_parts import BACK, Model, circle, display, duct, guard, inset, move, rect, rotor, rounded, type_plate

ID = "airow_pizzeria"
FRONT, REAR = 0.400, -0.560
W, TOP = 5.160, 2.060
PITCH, R = 0.765, 0.300
COLS = [-2.180 + PITCH * k for k in range(6)]
DEEP = FRONT + 0.054                                                             # Ebene der Fensterrahmen, die Wafer liegen 5 cm dahinter
ROWS = (0.700, 1.440)
PANEL = 2.235                                                                    # Mitte des Bedienfelds rechts
FANS = (-1.9, -0.65, 0.65, 1.9)
DISPLAY = [PANEL, 1.480, FRONT + 0.013, 0.0, 0.0, 0.330, 0.200]
DIES = ("ai_die_a", "ai_die_b", "ai_die_c", "ai_die_d")


def pizza(p, x, y, n):
    """Ein Wafer im runden Ofenfenster: Rand aus Kruste, belegt mit bunten Chips, ein Stück fehlt nie."""
    with p.placed(move(x, y, DEEP)) as q:
        q.turned([(FRONT - DEEP - 0.002, R + 0.044), (0.020, R + 0.040), (0.030, R + 0.024), (0.026, R + 0.006), (-0.050, R + 0.002)], "ai_champagne", seg=30)
        q.hoop([[(*v, -0.050) for v in circle(0, 0, R + 0.003, 30)]], "ai_black", cap1=True)
        q.turned([(-0.050, 0.262), (-0.026, 0.262), (-0.014, 0.250), (-0.014, 0.236), (-0.030, 0.226)], "ai_crust", seg=30)
        q.hoop([[(*v, -0.030) for v in circle(0, 0, 0.228, 30)]], "ai_silicon", cap1=True)
        step = 0.0745
        turn = 0.35 * (n % 5)
        for i in range(-2, 3):
            for j in range(-2, 3):
                if abs(i) + abs(j) > 3:
                    continue
                a = math.hypot(i, j) * step
                if a > 0.185:
                    continue
                q.tile([(c * math.cos(turn) - s * math.sin(turn), c * math.sin(turn) + s * math.cos(turn)) for c, s in rect(i * step, j * step, 0.062, 0.062)],
                       DIES[(i * 3 + j * 5 + n) % 4], -0.031, -0.022, 0.0)
        for k in range(5):                                                         # Salami muss sein
            a = math.tau * k / 5 + n
            q.stud(0.130 * math.cos(a), 0.130 * math.sin(a), 0.026, "ai_tomato", -0.024, 0.010, 10)
        q.stud(0, -R - 0.0225, 0.010, "ai_black", 0.026, 0.004, 6)


def awning(p):
    """Gestreifte Markise mit Wellenkante."""
    n = 24
    step = (W + 0.04) / n
    y0, z0, y1, z1 = 2.080, FRONT + 0.010, 1.930, FRONT + 0.255
    for k in range(n):
        x = -(W + 0.04) / 2 + step * (k + 0.5)
        mat = "ai_tomato" if k % 2 == 0 else "ai_enamel"
        p.hoop([[(x - step / 2, y0 - 0.012, z0), (x + step / 2, y0 - 0.012, z0), (x + step / 2, y0 + 0.010, z0), (x - step / 2, y0 + 0.010, z0)],
                [(x - step / 2, y1 - 0.012, z1), (x + step / 2, y1 - 0.012, z1), (x + step / 2, y1 + 0.010, z1), (x - step / 2, y1 + 0.010, z1)]], mat, cap1=True)
        drop = [(x - step / 2, y1 + 0.004)] + [(x - step / 2 * math.cos(a), y1 - 0.060 - 0.045 * math.sin(a)) for a in (math.pi * i / 6 for i in range(7))] + [(x + step / 2, y1 + 0.004)]
        p.tile(drop, mat, z1 - 0.008, z1 + 0.006, 0.0)
        with p.placed(Matrix.Rotation(math.pi, 4, "Y")) as q:
            q.tile([(-a, b) for a, b in drop], mat, -z1 + 0.007, -z1 + 0.008, 0.0)
    for x in (-W / 2 + 0.05, 0.0, W / 2 - 0.05):
        p.rod((x, 1.780, FRONT), (x, y1 + 0.004, z1 - 0.030), 0.011, "ai_champagne", 8, 0.0)


def crown(p):
    """Schild und Schornsteine auf dem Dach."""
    p.case(rounded(rect(-0.35, 2.300, 2.700, 0.400), 0.120, 5), "ai_tomato", 0.02, 0.14, 0.02, 0.02, steps=3)
    p.frame(rounded(rect(-0.35, 2.300, 2.620, 0.320), 0.090, 5), rounded(rect(-0.35, 2.300, 2.580, 0.280), 0.075, 5), "ai_gold", 0.139, 0.148, 0.003, 1)
    p.words("THE FULL PIZZERIA", 0.225, 0.022, "ai_enamel", move(-0.35, 2.300, 0.140), 0.022, 0.004, 2)
    for x in (-1.45, 0.75):
        p.box((x, 2.105, 0.08), (0.08, 0.10, 0.08), "ai_black", 0.0)
    for x, h in ((1.45, 2.600), (2.00, 2.480)):
        p.cyl((x, (TOP + h) / 2, -0.18), 0.105, h - TOP, "ai_copper", seg=18, r=0.0)
        p.turned([(TOP - 0.004, 0.150), (TOP + 0.040, 0.150), (TOP + 0.055, 0.112)], "ai_champagne", (x, 0, -0.18), "y", 18)
        p.turned([(h - 0.02, 0.105), (h + 0.010, 0.165), (h + 0.045, 0.160), (h + 0.100, 0.060), (h + 0.110, 0.0)], "ai_copper", (x, 0, -0.18), "y", 18)
        p.turned([(h - 0.10, 0.107), (h - 0.10, 0.116), (h - 0.06, 0.116), (h - 0.06, 0.107)], "ai_champagne", (x, 0, -0.18), "y", 18)


def panel(p):
    """Rechts: Bildschirm, Ofenthermometer und die Bestellklingel."""
    p.tile(rounded(rect(PANEL, 1.060, 0.500, 1.420), 0.050, 4), "ai_black", FRONT - 0.001, FRONT + 0.014, 0.006, 2)
    display(p, DISPLAY[0], DISPLAY[1], DISPLAY[5], DISPLAY[6], FRONT + 0.0005)
    with p.placed(move(PANEL, 1.080, FRONT + 0.014)) as q:
        q.turned([(0.0, 0.158), (0.020, 0.154), (0.026, 0.140), (0.014, 0.134)], "ai_champagne", seg=24)
        q.hoop([[(*v, 0.014) for v in circle(0, 0, 0.136, 24)]], "ai_enamel", cap1=True)
        for k in range(9):
            a = math.radians(210 - 30 * k)
            mat = "ai_tomato" if k > 5 else "ai_black"
            q.tile([(0.118 * math.cos(a) + d * math.sin(a) + e * math.cos(a), 0.118 * math.sin(a) - d * math.cos(a) + e * math.sin(a)) for d, e in ((-0.005, -0.014), (0.005, -0.014), (0.005, 0.010), (-0.005, 0.010))],
                   mat, 0.014, 0.018, 0.0)
        a = math.radians(38)
        q.tile([(0.008 * math.sin(a), -0.008 * math.cos(a)), (0.098 * math.cos(a), 0.098 * math.sin(a)), (-0.008 * math.sin(a), 0.008 * math.cos(a))], "ai_tomato", 0.014, 0.024, 0.0)
        q.stud(0, 0, 0.016, "ai_black", 0.014, 0.014, 10)
        q.label("AL DENTE", 0.026, "ai_black", move(0, -0.060), 0.014)
    for k, (word, mat) in enumerate((("THIN", "ai_hose_cold"), ("DEEP", "ai_honey"), ("PARTY", "ai_tomato"))):
        y = 0.800 - 0.125 * k
        with p.placed(move(PANEL - 0.140, y, FRONT + 0.014)) as q:
            q.turned([(0.0, 0.040), (0.012, 0.040), (0.018, 0.034), (0.030, 0.030), (0.034, 0.0)], mat, seg=14)
        p.words(word, 0.062, 0.003, "ai_enamel", move(PANEL + 0.060, y, FRONT + 0.014), 0.015, res=1)


def back(p):
    with p.on("-z", (0, 0, REAR)) as q:
        for x in FANS:
            with q.placed(move(x, 1.420)) as d:
                duct(d, 0.215, "ai_champagne", depth=0.055, seg=24)
                guard(d, 0.215, "steel", 2, 8, 0.026, 0.004, 20)
        for k in range(6):
            q.tile(rounded(rect(-2.1 + 0.84 * k, 0.700, 0.70, 0.56), 0.04, 2), "ai_stone_dark", 0.0, 0.012, 0.005)
            for j in range(4):
                q.tile(rect(-2.1 + 0.84 * k, 0.535 + 0.11 * j, 0.56, 0.034), "ai_black", 0.012, 0.015, 0.0)
        type_plate(q, 0, 1.900, 0.50, 0.20, "THE FULL PIZZERIA", "SERVES 6400. NO ANCHOVIES.", 0.0)
    for y, mat in ((0.300, "ai_hose_cold"), (0.200, "ai_hose_warm")):
        p.rod((-2.45, y, REAR - 0.060), (2.45, y, REAR - 0.060), 0.034, mat, 12, 0.006)
        for x in (-2.3, -0.8, 0.8, 2.3):
            p.box((x, y, REAR - 0.030), (0.05, 0.09, 0.09), "steel", 0.0)


def lights():
    g = Model(ID + "_glow", parent=ID)
    for y in ROWS:
        for x in COLS:
            with g.placed(move(x, y, DEEP)) as q:
                q.turned([(-0.046, 0.298), (-0.038, 0.294), (-0.038, 0.270), (-0.046, 0.264)], "ai_glow_wafer", seg=30)
    g.tile(rect(0, 0.112, 4.96, 0.022), "ai_glow_wafer", FRONT - 0.060, FRONT - 0.012, 0.0)
    g.build(50)
    led = Model(ID + "_leds", parent=ID)
    for i, y in enumerate(ROWS):
        for x in COLS:
            for s in (-1, 1):
                led.stud(x + s * 0.250, y - 0.272, 0.012, "ai_led", FRONT - 0.001, 0.009, 8)
    led.build(50)


def build():
    p = Model(ID)
    p.shell(4.98, 0.86, 0.0, 0.105, 0.05, "ai_black", 0.0, 0.0, (0, -0.08), 4)
    p.case(rounded([(-W / 2, 0.105), (W / 2, 0.105), (W / 2, TOP), (-W / 2, TOP)], (0.03, 0.03, 0.10, 0.10), 4), "ai_stone", REAR, FRONT, 0.03, 0.03, steps=3)
    p.tile(rounded(rect(-0.267, 1.070, 4.600, 1.560), 0.060, 3), "ai_tomato", FRONT - 0.001, FRONT + 0.001, 0.0)
    # Ziegel über den Fenstern
    for k in range(17):
        for j in range(2):
            x = -2.42 + 0.302 * k + (0.151 if j else 0.0)
            if x < 2.45:
                p.tile(rect(x, 1.895 + 0.072 * j, 0.284, 0.058), ("ai_copper", "ai_crust", "ai_tomato")[(k * 2 + j) % 3], FRONT - 0.001, FRONT + 0.010, 0.003)
    p.spent("Gehäuse")
    for i, y in enumerate(ROWS):
        for k, x in enumerate(COLS):
            pizza(p, x, y, i * 6 + k)
    p.spent("Wafer")
    awning(p)
    crown(p)
    panel(p)
    p.spent("Front")
    back(p)
    p.spent("Rückseite")
    ob = p.build(50)
    ob["display"] = DISPLAY
    ob["plate"] = [0.0, 1.900, REAR - 0.005, math.pi, 0.0, 0.48, 0.18]
    for i, x in enumerate(FANS):
        rotor("%s_fan_%d" % (ID, i + 1), ID, (-x, 1.420, REAR + 0.026), 0.195, 0.055, ("ai_enamel", "ai_tomato"), 6, 12.0, BACK, small=True)
    lights()
