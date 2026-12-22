"""„Beehive Colony“: acht Bienenkörbe und eine Königin, eine ganze Reihe für das Rechenzentrum."""

import math

from mathutils import Matrix, Vector

from airack_parts import BACK, LIFT, Model, circle, display, duct, guard, hexagon, inset, move, rect, rotor, rounded, smooth_path, type_plate

ID = "airow_colony"
POD, QUEEN = 0.535, 0.860                                                        # Breiten
FRONT, REAR = 0.480, -0.540
TOP = 2.020
PODS = [s * (QUEEN / 2 + 0.012 + POD * (k + 0.5)) for s in (-1, 1) for k in range(4)]
CELL = 0.140                                                                     # Abstand der Waben
FANS = (-2.05, -0.98, 0.98, 2.05)
DISPLAY = [0.0, 0.805, FRONT + 0.029, 0.0, 0.0, 0.460, 0.210]


def sort_of(n, k):
    """Was in Wabe k von Korb n steckt: 0 = Einschub, 1 = leuchtet, sonst Honig. Verstreut, nicht gestreift."""
    h = (n * 73 + k * 179 + (k * k) * 31 + n * k * 17) % 101
    return 0 if h < 17 else 1 if h < 36 else 2


def comb(x):
    """[(x, y, Nummer)] der Waben eines Korbs."""
    r = CELL / math.sqrt(3)
    out = []
    for row in range(11):
        n = 3 if row % 2 == 0 else 2
        out += [(x + (k - (n - 1) / 2) * CELL, 0.56 + row * 1.5 * r, row * 3 + k) for k in range(n)]
    return out


def pod(p, x, n):
    p.case([(q[0] + x, q[1]) for q in rounded([(-POD / 2 + 0.008, 0.10), (POD / 2 - 0.008, 0.10), (POD / 2 - 0.008, TOP), (-POD / 2 + 0.008, TOP)], (0.03, 0.03, 0.17, 0.17), 5)],
           "ai_enamel", REAR, FRONT, 0.03, 0.045,
           [(q[0] + x, q[1]) for q in rounded(rect(0, 1.165, 0.440, 1.400), 0.060, 3)], FRONT - 0.075, "ai_drip", steps=3)
    p.hoop([[(q[0] + x, q[1], FRONT - 0.0745) for q in rounded(rect(0, 1.165, 0.442, 1.402), 0.060, 3)]], "ai_drip", cap1=True)
    r = CELL / math.sqrt(3)
    for cx, cy, k in comb(x):
        hexa = inset(hexagon(cx, cy, r), 0.0055)
        if sort_of(n, k) == 0:
            p.tile(hexa, "ai_black", FRONT - 0.076, FRONT - 0.050, 0.006)          # leere Wabe: Einschub mit Griff
            p.box((cx, cy, FRONT - 0.044), (0.060, 0.012, 0.012), "ai_gold", 0.0)
        elif sort_of(n, k) == 2:                                                  # die übrigen leuchten (glow)
            p.lens(hexa, "ai_honey", FRONT - 0.076, FRONT - 0.034, 0.72, 2)
    # Honig läuft über die Stirn
    p.tile(rounded(rect(x, TOP - 0.082, POD - 0.050, 0.120), 0.055, 3), "ai_drip", FRONT - 0.012, FRONT + 0.016, 0.012, 2)
    for k, (dx, w, h) in enumerate(((-0.155, 0.080, 0.13), (-0.035, 0.100, 0.21), (0.110, 0.074, 0.10))):
        dx, h = (dx if n % 2 else -dx), h * (1.0 if (n + k) % 3 else 0.62)
        p.tile(rounded(rect(x + dx, TOP - 0.10 - h / 2, w, h + 0.02), w * 0.49, 4), "ai_drip", FRONT - 0.010, FRONT + 0.0165, 0.012, 2)
    p.tile(rounded(rect(x, 0.255, 0.300, 0.110), 0.030, 2), "ai_black", FRONT - 0.001, FRONT + 0.008, 0.003)   # Flugloch mit Lüftungsschlitzen
    for k in range(3):
        p.tile(rect(x, 0.225 + 0.030 * k, 0.240, 0.010), "ai_gold", FRONT + 0.008, FRONT + 0.012, 0.0)


def queen(p):
    w = QUEEN
    p.case(rounded([(-w / 2, 0.10), (w / 2, 0.10), (w / 2, 2.360), (-w / 2, 2.360)], (0.04, 0.04, 0.26, 0.26), 7), "ai_honey", REAR - 0.02, FRONT + 0.03, 0.035, 0.055, steps=4)
    face = FRONT + 0.030
    big = hexagon(0, 1.560, 0.360)
    p.frame(rounded(big, 0.030, 3), rounded(hexagon(0, 1.560, 0.300), 0.024, 3), "ai_gold", face - 0.004, face + 0.030, 0.010, 2)
    p.hoop([[(*q, face + 0.004) for q in rounded(hexagon(0, 1.560, 0.301), 0.024, 3)]], "ai_black", cap1=True)
    # Die Königin: Biene aus drei Tropfen mit Flügeln aus Silizium
    with p.placed(move(0, 1.530, face + 0.006)) as q:
        for s in (-1, 1):
            q.tile([(s * 0.03 + s * 0.085 + 0.115 * math.cos(a) * math.cos(s * 0.5) - 0.055 * math.sin(a) * math.sin(s * 0.5),
                     0.065 + 0.115 * math.cos(a) * math.sin(s * 0.5) * s * s + 0.055 * math.sin(a) * math.cos(s * 0.5)) for a in (math.tau * k / 14 for k in range(14))],
                   "ai_silicon", 0.0, 0.010, 0.003)
        q.lens([(0.070 * math.cos(a), -0.035 + 0.125 * math.sin(a)) for a in (math.tau * k / 18 for k in range(18))], "ai_honey", 0.004, 0.050, 0.5, 3)
        for y, bw in ((-0.095, 0.092), (-0.045, 0.126), (0.005, 0.122)):
            q.tile(rounded(rect(0, y, bw, 0.022), 0.010, 2), "ai_black", 0.030, 0.052, 0.004)
        q.lens(circle(0, 0.120, 0.052, 16), "ai_black", 0.004, 0.048, 0.4, 3)
        for s in (-1, 1):
            q.stud(s * 0.020, 0.128, 0.010, "ai_enamel", 0.044, 0.008, 8)
            q.tube([(s * 0.018, 0.160, 0.020), (s * 0.035, 0.205, 0.028), (s * 0.060, 0.218, 0.028)], 0.004, "ai_black", seg=5)
    display(p, DISPLAY[0], DISPLAY[1], DISPLAY[5], DISPLAY[6], face)
    p.words("HER MAJESTY", 0.072, 0.008, "ai_black", move(0, 1.075, face), 0.02, res=1)
    # Krone
    with p.placed(Matrix.Translation((0, 2.352, -0.03))) as q:
        q.turned([(0.0, 0.205), (0.0, 0.232), (0.050, 0.238), (0.060, 0.228), (0.060, 0.200), (0.010, 0.196)], "ai_gold", axis="y", seg=28)
        for k in range(7):
            a = math.tau * k / 7 + math.pi / 2
            with q.placed(Matrix.Rotation(-a + math.pi / 2, 4, "Y") @ Matrix.Translation((0, 0.055, 0.212))) as t:
                t.tile([(-0.076, 0.0), (0.076, 0.0), (0.0, 0.165)], "ai_gold", 0.0, 0.014, 0.004)
                t.tile([(0.076, 0.0), (-0.076, 0.0), (0.0, 0.165)], "ai_gold", 0.0, 0.001, 0.0)
                t.orb((0, 0.172, 0.006), 0.022, "ai_tomato" if k % 2 else "ai_honey", 8, 4)


def back(p):
    with p.on("-z", (0, 0, REAR)) as q:
        for x in FANS:
            with q.placed(move(x, 1.28)) as d:
                duct(d, 0.205, "ai_drip", depth=0.055, seg=24)
                guard(d, 0.205, "steel", 2, 8, 0.026, 0.004, 20)
        for x in PODS:
            q.tile(rounded(rect(x, 0.62, 0.40, 0.46), 0.03, 2), "ai_drip", 0.0, 0.010, 0.004)
            for k in range(4):
                q.tile(rect(x, 0.485 + 0.09 * k, 0.32, 0.030), "ai_black", 0.010, 0.013, 0.0)
        type_plate(q, 0, 0.62, 0.42, 0.22, "BEEHIVE COLONY", "8 PODS. 1 QUEEN. NO UNION.", 0.021)
    # Kühlkreislauf hinten, warm und kalt
    for y, mat in ((1.72, "ai_hose_warm"), (1.84, "ai_hose_cold")):
        p.rod((-2.45, y, REAR - 0.075), (2.45, y, REAR - 0.075), 0.034, mat, 12, 0.006)
        for x in (-2.35, -0.72, 0.72, 2.35):
            p.box((x, y, REAR - 0.045), (0.05, 0.10, 0.10), "steel", 0.0)


def crown_fibers(p):
    """Glasfasern von jedem Korb zur Königin."""
    mats = ("ai_fiber_a", "ai_fiber_b", "ai_fiber_c", "ai_fiber_d")
    for i, x in enumerate(PODS):
        s = 1 if x > 0 else -1
        k = i % 4
        for j in range(2):
            z = -0.10 - 0.085 * k - 0.030 * j
            p.tube(smooth_path([(x, TOP - 0.03, z), (x, TOP + 0.10, z), (x - s * 0.10 * (k + 1), TOP + 0.20 + 0.045 * k, z), (s * (QUEEN / 2 + 0.06), TOP + 0.12 + 0.03 * k, z), (s * (QUEEN / 2 - 0.05), TOP + 0.07 + 0.03 * k, z)], 14),
                   0.012, mats[(k + j) % 4], seg=6)
        p.turned([(0.0, 0.075), (0.022, 0.070), (0.028, 0.0)], "ai_black", (x, TOP - 0.004, -0.115 - 0.085 * k), "y", 12)


def lights():
    g = Model(ID + "_glow", parent=ID)
    r = CELL / math.sqrt(3)
    for n, x in enumerate(PODS):
        for cx, cy, k in comb(x):
            if sort_of(n, k) == 1:
                g.lens(inset(hexagon(cx, cy, r), 0.0055), "ai_glow_hive", FRONT - 0.076, FRONT - 0.032, 0.72, 2)
    face = FRONT + 0.030
    g.frame(rounded(hexagon(0, 1.560, 0.296), 0.024, 3), rounded(hexagon(0, 1.560, 0.262), 0.020, 3), "ai_glow_hive", face + 0.004, face + 0.012, 0.003, 1)
    g.tile(rect(0, 0.094, 5.02, 0.018), "ai_glow_hive", FRONT - 0.055, FRONT - 0.018, 0.0)
    g.build(50)
    led = Model(ID + "_leds", parent=ID)
    for x in PODS:
        for k in range(3):
            led.stud(x - 0.06 + 0.06 * k, 0.375, 0.011, "ai_led", FRONT - 0.001, 0.008, 8)
    led.build(50)


def build():
    p = Model(ID)
    p.shell(5.06, 0.90, 0.0, 0.085, 0.05, "ai_black", 0.0, 0.0, (0, -0.03), 4)
    p.shell(5.18, 1.05, 0.085, 0.13, 0.06, "ai_drip", 0.012, 0.012, (0, -0.03), 4, 2)
    for n, x in enumerate(PODS):
        pod(p, x, n)
    p.spent("Körbe")
    queen(p)
    p.spent("Königin")
    back(p)
    crown_fibers(p)
    p.spent("Rückseite")
    ob = p.build(50)
    ob["display"] = DISPLAY
    ob["plate"] = [0.0, 0.62, REAR - 0.026, math.pi, 0.0, 0.40, 0.20]
    for i, x in enumerate(FANS):
        rotor("%s_fan_%d" % (ID, i + 1), ID, (-x, 1.28, REAR + 0.026), 0.185, 0.055, ("ai_honey", "ai_black"), 6, 11.0, BACK, small=True)
    lights()
