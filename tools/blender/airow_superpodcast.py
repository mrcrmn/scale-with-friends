"""„Verdia SuperPodcast“: acht Schränke reden gleichzeitig. Wellenform über die ganze Front, Mikrofon, Kopfhörer, ON AIR."""

import math

from mathutils import Matrix, Vector

from airack_parts import BACK, Model, circle, display, duct, guard, inset, move, rect, rotor, rounded, smooth_path, type_plate

ID = "airow_superpodcast"
UNIT, COUNT = 0.645, 8
FRONT, REAR, TOP = 0.500, -0.540, 2.090
XS = [(k - (COUNT - 1) / 2) * UNIT for k in range(COUNT)]
FANS = (-1.935, -0.645, 0.645, 1.935)
DISPLAY = [XS[7], 1.870, FRONT + 0.013, 0.0, 0.0, 0.400, 0.170]
BARS = 5                                                                         # Balken je Schrank


def wave(k):
    """Höhe des k-ten Balkens der Wellenform: zwei Leute reden, einer lacht."""
    t = k / (BARS * COUNT - 1)
    v = abs(math.sin(t * 19.0) * 0.55 + math.sin(t * 47.0 + 1.3) * 0.35 + math.sin(t * 7.0 + 0.4) * 0.35)
    return 0.07 + 0.74 * min(1.0, v) * (0.35 + 0.65 * math.sin(math.pi * min(1.0, t * 1.04)) ** 0.6)


def cabinet(p, x, n):
    w = UNIT - 0.012
    p.case([(q[0] + x, q[1]) for q in rounded([(-w / 2, 0.10), (w / 2, 0.10), (w / 2, TOP), (-w / 2, TOP)], 0.030, 3)], "ai_black", REAR, FRONT, 0.02, 0.022, steps=2)
    p.frame([(q[0] + x, q[1]) for q in rounded(rect(0, 1.095, w - 0.040, 1.930), 0.024, 3)], [(q[0] + x, q[1]) for q in rounded(rect(0, 1.095, w - 0.070, 1.900), 0.014, 3)],
            "ai_gold", FRONT - 0.001, FRONT + 0.010, 0.003, 1)
    # Schaumstoff wie im Studio: Pyramiden oben und unten, dazwischen läuft die Welle
    for y0, rows in ((0.200, 3), (1.660 if n != 7 else 9.0, 3)):
        for j in range(rows if y0 < 5 else 0):
            for i in range(4):
                cx, cy = x + (i - 1.5) * 0.132, y0 + 0.066 + j * 0.132
                a = rect(cx, cy, 0.126, 0.126)
                p.hoop([[(*q, FRONT - 0.001) for q in a], [(cx + (q[0] - cx) * 0.18, cy + (q[1] - cy) * 0.18, FRONT + 0.034) for q in a]], "ai_silicon" if (i + j) % 2 else "ai_stone_dark", cap1=True)
    p.tile([(q[0] + x, q[1]) for q in rounded(rect(0, 1.120, 0.560, 0.960), 0.020, 2)], "ai_screen", FRONT - 0.001, FRONT + 0.004, 0.0)


def headphones(p, x):
    """Kopfhörer: sitzt auf dem zweiten Schrank, weil der am meisten redet."""
    with p.placed(Matrix.Translation((x, TOP, -0.02))) as q:
        arc = [(0.255 * math.cos(a), 0.235 + 0.255 * math.sin(a), 0.0) for a in (math.pi * k / 14 for k in range(15))]
        q.tube(arc, 0.030, "ai_black", seg=8)
        q.tube([(v[0] * 0.90, 0.235 + (v[1] - 0.235) * 0.90, 0.0) for v in arc[2:-2]], 0.024, "ai_tomato", seg=8)
        for s in (-1, 1):
            q.cyl((s * 0.255, 0.175, 0), 0.150, 0.075, "ai_gold", "x", seg=20, r=0.016)
            q.cyl((s * 0.198, 0.175, 0), 0.135, 0.060, "ai_tomato", "x", seg=18, r=0.022)


def microphone(p, x):
    """Studiomikrofon in der Spinne."""
    with p.placed(Matrix.Translation((x, TOP, -0.02))) as q:
        q.turned([(-0.004, 0.170), (0.020, 0.168), (0.036, 0.150), (0.044, 0.030), (0.110, 0.022)], "ai_black", axis="y", seg=20)
        q.turned([(0.110, 0.0), (0.110, 0.070), (0.125, 0.084), (0.300, 0.088), (0.312, 0.092), (0.330, 0.092), (0.338, 0.086)], "ai_champagne", axis="y", seg=20)
        q.turned([(0.336, 0.086), (0.440, 0.092), (0.510, 0.076), (0.545, 0.044), (0.555, 0.0)], "ai_silicon", axis="y", seg=20)
        for y in (0.375, 0.425, 0.475):
            q.turned([(y - 0.006, 0.094 if y < 0.45 else 0.088), (y, 0.098 if y < 0.45 else 0.092), (y + 0.006, 0.094 if y < 0.45 else 0.086)], "ai_gold", axis="y", seg=20)
        for y in (0.165, 0.270):
            q.torus((0, y, 0), 0.150, 0.010, "ai_black", "y", seg=20, sides=6)
        for k in range(4):
            a = math.tau * k / 4 + 0.4
            q.tube([(0.150 * math.cos(a), 0.165, 0.150 * math.sin(a)), (0.090 * math.cos(a + 0.5), 0.218, 0.090 * math.sin(a + 0.5)), (0.150 * math.cos(a), 0.270, 0.150 * math.sin(a))], 0.005, "ai_tomato", seg=4)


def patch(p):
    """Glasfaser von Schrank zu Schrank über das Dach."""
    mats = ("ai_fiber_c", "ai_fiber_d", "ai_fiber_a", "ai_fiber_e")
    for k in range(COUNT - 1):
        for j in range(3):
            a, b, z = XS[k] + 0.18, XS[k + 1] - 0.18, -0.30 - 0.055 * j
            p.tube(smooth_path([(a, TOP - 0.02, z), (a + 0.02, TOP + 0.07 + 0.02 * j, z), ((a + b) / 2, TOP + 0.13 + 0.03 * j, z), (b - 0.02, TOP + 0.07 + 0.02 * j, z), (b, TOP - 0.02, z)], 9), 0.010, mats[(k + j) % 4], seg=5)
    for x in XS:
        for s in (-0.18, 0.18):
            p.box((x + s, TOP + 0.008, -0.355), (0.050, 0.024, 0.200), "ai_gold", 0.0)


def back(p):
    with p.on("-z", (0, 0, REAR)) as q:
        for x in FANS:
            with q.placed(move(x, 1.500)) as d:
                duct(d, 0.215, "ai_gold", depth=0.055, seg=24)
                guard(d, 0.215, "steel", 2, 8, 0.026, 0.004, 20)
        for x in XS:
            q.tile(rounded(rect(x, 0.700, 0.500, 0.900), 0.020, 2), "ai_silicon", 0.0, 0.010, 0.004)
            for j in range(6):
                q.tile(rect(x, 0.340 + 0.144 * j, 0.420, 0.050), "ai_black", 0.010, 0.013, 0.0)
        type_plate(q, 0, 1.900, 0.500, 0.200, "SUPERPODCAST", "LIKE. SUBSCRIBE. COOL.", 0.0)
    for y, mat in ((1.150 + 0.72, "ai_hose_cold"),):
        for s in (-1, 1):
            p.rod((s * 0.60, y, REAR - 0.055), (s * 2.45, y, REAR - 0.055), 0.032, mat, 12, 0.006)
            for x in (0.75, 2.30):
                p.box((s * x, y, REAR - 0.028), (0.05, 0.09, 0.08), "steel", 0.0)


def lights():
    g = Model(ID + "_glow", parent=ID)
    for n, x in enumerate(XS):
        for i in range(BARS):
            h = wave(n * BARS + i)
            g.tile(rounded(rect(x + (i - (BARS - 1) / 2) * 0.106, 1.120, 0.058, h), 0.026, 2), "ai_glow_cathedral", FRONT + 0.003, FRONT + 0.012, 0.0)
    g.tile(rect(0, 0.094, 5.02, 0.016), "ai_glow_cathedral", FRONT - 0.055, FRONT - 0.016, 0.0)
    g.words("ON AIR", 0.230, 0.012, "ai_glow_cathedral", move(0, TOP + 0.260, 0.118), 0.03, 0.0, 2)
    g.build(50)
    led = Model(ID + "_leds", parent=ID)
    for x in XS:
        for k in range(4):
            led.stud(x - 0.09 + 0.06 * k, 0.166, 0.010, "ai_led", FRONT - 0.001, 0.010, 8)
    led.build(50)


def build():
    p = Model(ID)
    p.shell(5.06, 0.92, 0.0, 0.085, 0.05, "ai_black", 0.0, 0.0, (0, -0.02), 4)
    p.shell(5.18, 1.05, 0.085, 0.11, 0.04, "ai_gold", 0.006, 0.006, (0, -0.02), 3, 1)
    for n, x in enumerate(XS):
        cabinet(p, x, n)
    display(p, DISPLAY[0], DISPLAY[1], DISPLAY[5], DISPLAY[6], FRONT + 0.0005, "ai_gold")
    p.spent("Schränke")
    # Leuchtkasten ON AIR
    p.case(rounded(rect(0, TOP + 0.260, 1.180, 0.360), 0.080, 4), "ai_black", -0.060, 0.110, 0.02, 0.02, steps=3)
    p.frame(rounded(rect(0, TOP + 0.260, 1.110, 0.290), 0.055, 4), rounded(rect(0, TOP + 0.260, 1.080, 0.260), 0.045, 4), "ai_gold", 0.109, 0.118, 0.003, 1)
    for x in (-0.40, 0.40):
        p.cyl((x, TOP + 0.045, 0.02), 0.028, 0.100, "ai_gold", seg=10, r=0.0)
    headphones(p, XS[1])
    microphone(p, XS[6])
    p.spent("Dach")
    patch(p)
    back(p)
    p.spent("Rückseite")
    ob = p.build(50)
    ob["display"] = DISPLAY
    ob["plate"] = [0.0, 1.900, REAR - 0.005, math.pi, 0.0, 0.48, 0.18]
    for i, x in enumerate(FANS):
        rotor("%s_fan_%d" % (ID, i + 1), ID, (-x, 1.500, REAR + 0.026), 0.195, 0.055, ("ai_silicon", "ai_gold"), 6, 14.0, BACK, small=True)
    lights()
