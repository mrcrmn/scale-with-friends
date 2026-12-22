"""„The Monolith“: eine einzige schwarze Platte, ein Auge, eine Absperrkordel und ein Knochenverbot."""

import math

from mathutils import Matrix

from airack_parts import Model, circle, inset, move, rect, rounded, smooth_path, type_plate

ID = "airow_monolith"
W, TOP = 5.000, 2.560
FRONT, REAR = 0.240, -0.520
EYE = (0.0, 1.620)
DISPLAY = [0.0, 1.120, FRONT + 0.0025, 0.0, 0.0, 0.900, 0.150]
POSTS = (-2.42, -0.95, 0.95, 2.42)
ROPE_Z = 0.565


def slab(p):
    """Schwebt eine Handbreit über dem Podest; das Licht darunter gehört zum Glühen."""
    p.shell(5.180, 1.320, 0.0, 0.070, 0.030, "ai_stone", 0.0, 0.010, (0, 0.0), 3, 2)
    p.shell(4.500, 0.460, 0.070, 0.170, 0.010, "ai_black", 0.0, 0.0, (0, (FRONT + REAR) / 2), 2, 1)
    p.case(rect(0, (0.160 + TOP) / 2, W, TOP - 0.160), "ai_black", REAR, FRONT, 0.006, 0.006, steps=1)
    p.tile(rounded(rect(DISPLAY[0], DISPLAY[1], DISPLAY[5] + 0.02, DISPLAY[6] + 0.02), 0.012, 2), "ai_screen", FRONT - 0.001, FRONT + 0.002, 0.0)


def eye(p):
    with p.placed(move(*EYE, FRONT)) as q:
        q.turned([(-0.001, 0.150), (0.016, 0.146), (0.022, 0.134), (0.020, 0.122), (0.004, 0.116)], "steel", seg=32)
        q.hoop([[(*v, 0.004) for v in circle(0, 0, 0.118, 32)]], "ai_black", cap1=True)


def barrier(p):
    """Museumskordel: Bitte nicht berühren, und schon gar nicht mit Knochen."""
    for x in POSTS:
        p.turned([(0.070, 0.105), (0.082, 0.103), (0.094, 0.080), (0.100, 0.022), (0.860, 0.018), (0.866, 0.030), (0.884, 0.034), (0.900, 0.028), (0.905, 0.0)], "ai_gold", (x, 0, ROPE_Z), "y", 14)
    for a, b in zip(POSTS, POSTS[1:]):
        if a < 0 < b:                                                              # in der Mitte offen, dort steht man davor
            continue
        pts = [(a + (b - a) * t, 0.820 - 0.170 * 4 * t * (1 - t), ROPE_Z) for t in (k / 12 for k in range(13))]
        p.tube(pts, 0.018, "ai_tomato", seg=7)
    for s in (-1, 1):                                                              # von den äußeren Pfosten zur Platte
        p.tube([(s * 2.42, 0.820 - 0.06 * 4 * t * (1 - t), ROPE_Z - (ROPE_Z - FRONT) * t) for t in (k / 6 for k in range(7))], 0.018, "ai_tomato", seg=7)


def no_bones(p):
    """Tafel auf dem mittleren Podest: Knochen im Verbotskreis."""
    tilt = Matrix.Translation((1.62, 0.660, 0.400)) @ Matrix.Rotation(-0.35, 4, "X")
    p.rod((1.62, 0.066, 0.395), (1.62, 0.560, 0.395), 0.016, "ai_gold", 8, 0.0)
    with p.placed(tilt) as q:
        q.case(rounded(rect(0, 0, 0.420, 0.330), 0.030, 3), "ai_enamel", -0.012, 0.006, 0.004, 0.004, steps=1)
        with q.placed(move(0, 0.045, 0.006, 0.6)) as b:
            b.flat(rounded(rect(0, 0, 0.130, 0.024), 0.004, 1), "ai_black", -0.002)
            for s in (-1, 1):
                for t in (-1, 1):
                    b.flat(circle(s * 0.068, t * 0.0135, 0.0175, 12), "ai_black", -0.002)
        q.frame(circle(0, 0.045, 0.100, 24), circle(0, 0.045, 0.083, 24), "signal_red", 0.005, 0.011, 0.0015, 1)
        q.tile([(-0.064, 0.120), (-0.076, 0.108), (0.064, -0.030), (0.076, -0.018)][::-1], "signal_red", 0.005, 0.0105, 0.0)
        q.label("NO BONES", 0.050, "ai_black", move(0, -0.115), 0.006, 0.02)


def notes(p):
    """Haftzettel mit der Rechnung, hinten das Typenschild."""
    with p.placed(move(-1.980, 1.330, FRONT, 0.06)) as q:
        q.flat(rect(0, 0, 0.190, 0.190), "ai_honey", 0.0)
        for k, (word, size) in enumerate((("INVOICE", 0.036), ("ATTACHED.", 0.032), ("SENDER:", 0.027), ("MOON", 0.036))):
            q.label(word, size, "ai_black", move(0, 0.060 - 0.040 * k), 0.0045)
        q.tile(rect(0, 0.094, 0.070, 0.026), "ai_enamel", 0.003, 0.0065, 0.0)
    with p.on("-z", (0, 0, REAR)) as q:
        type_plate(q, 0, 0.560, 0.460, 0.220, "THE MONOLITH", "MADE BY: DO NOT ASK", 0.0, "steel")
        for x in (-1.5, 1.5):
            q.tile(rounded(rect(x, 0.560, 0.620, 0.420), 0.030, 3), "ai_silicon", 0.0, 0.010, 0.004)
            for j in range(3):
                for s in (-1, 1):
                    q.turned([(0.010, 0.048), (0.030, 0.048), (0.034, 0.030), (0.034, 0.0)], "ai_hose_cold" if s < 0 else "ai_hose_warm", (x + s * 0.150, 0.430 + 0.130 * j, 0), "z", 12)


def lights():
    g = Model(ID + "_glow", parent=ID)
    with g.placed(move(*EYE, FRONT)) as q:
        q.lens(circle(0, 0, 0.066, 24), "ai_glow_monolith", 0.004, 0.034, 0.25, 3)
        q.frame(circle(0, 0, 0.104, 28), circle(0, 0, 0.098, 28), "ai_glow_monolith", 0.004, 0.007, 0.001, 1)
    zc, d = (FRONT + REAR) / 2, 0.470
    g.shell(4.520, d, 0.100, 0.130, 0.010, "ai_glow_monolith", 0.0, 0.0, (0, zc), 2, 1)
    for x in (-W / 2 + 0.0008, W / 2 - 0.0008):                                    # haarfeine Naht an den Kanten
        g.box((x, 1.36, FRONT - 0.140), (0.004, 2.20, 0.006), "ai_glow_monolith", 0.0)
    g.build(50)
    led = Model(ID + "_leds", parent=ID)
    led.stud(2.300, 0.300, 0.012, "ai_led", FRONT - 0.001, 0.005, 10)
    led.build(50)


def build():
    p = Model(ID)
    slab(p)
    eye(p)
    barrier(p)
    no_bones(p)
    notes(p)
    p.spent("Monolith")
    ob = p.build(50)
    ob["display"] = DISPLAY
    ob["plate"] = [0.0, 0.560, REAR - 0.005, math.pi, 0.0, 0.44, 0.20]
    lights()
