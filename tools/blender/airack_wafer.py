"""„Cerebrum Big Pizza“: ein einziger Wafer, groß wie eine Familienpizza, hinter einem Bullauge. Dicke Rohre, Steinofen-Form."""

import math
import random

from mathutils import Matrix, Vector

from airack_parts import (BACK, Model, circle, clip, coupling, display, duct, flange, guard, inset, move, pipe, rect, rotor, rounded, type_plate)

ID = "airack_wafer"
HALF, SPRING, FRONT = 0.430, 1.500, 0.460                                        # Tonne: halbe Breite, Ansatz des Bogens, Vorderseite
EYE = (0.0, 1.420)                                                               # Mitte des Bullauges
R = 0.292                                                                        # Wafer
PULLED = 7                                                                       # dieses Stück ist halb herausgezogen
DISPLAY = [0.0, 0.878, 0.488, 0.0, 0.0, 0.230, 0.110]
PLATE = [0.0, 0.215, FRONT + 0.005, 0.0, 0.0, 0.200, 0.092]
DIES = ("ai_die_a", "ai_die_b", "ai_die_c", "ai_die_d")
FAN = (0.0, 0.520)
REAR_FANS = (1.395, 0.985)


def vault(half, foot, seg=24):
    return [(half - 0.036, foot), (half - 0.010, foot + 0.010), (half, foot + 0.036)] + [(half * math.cos(math.pi * k / seg), SPRING + half * math.sin(math.pi * k / seg)) for k in range(seg + 1)] + [(-half, foot + 0.036), (0.010 - half, foot + 0.010), (0.036 - half, foot)]


def body(p):
    p.shell(0.800, 0.900, 0.020, 0.110, 0.050, "ink", 0.0, 0.0)
    for x in (-0.31, 0.31):
        for z in (-0.38, 0.36):
            p.cyl((x, 0.014, z), 0.045, 0.028, "ink", seg=14, r=0.006)
    p.case(vault(HALF, 0.090), "ai_tomato", -0.500, FRONT, 0.030, 0.030, circle(*EYE, 0.350, 40), 0.300, "ai_black")
    for z0, z1 in ((-0.330, -0.270), (0.190, 0.250)):                              # Spannbänder um die Tonne
        band = lambda t, z: [(x, y, z) for x, y in inset(vault(HALF, 0.110), -t)]
        p.hoop([band(-0.002, z0), band(0.007, z0), band(0.010, z0 + 0.004), band(0.010, z1 - 0.004), band(0.007, z1), band(-0.002, z1)], "steel")


def slices():
    """Zuschnitte der acht Stücke, gegen den Uhrzeiger: [(Mittelwinkel, Fenster)]."""
    out = []
    for k in range(8):
        a0, a1 = math.radians(22.5 + 45 * k), math.radians(67.5 + 45 * k)
        far = [(0.6 * math.cos(a0 + (a1 - a0) * i / 2), 0.6 * math.sin(a0 + (a1 - a0) * i / 2)) for i in range(3)]
        out.append(((a0 + a1) / 2, inset([(0.0, 0.0)] + far, 0.0055)))
    return out


def pizza(p, glow):
    """Der Wafer: Chips im Raster, acht Stücke mit glühenden Schnittfugen, Belag aus Bauteilen."""
    rng = random.Random(8)
    with p.placed(move(*EYE)) as q, glow.placed(move(*EYE)) as g:
        q.turned([(0.300, 0.352), (0.300, 0.0)], "ink", seg=32)
        q.turned([(0.300, 0.330), (0.372, 0.330), (0.378, 0.324), (0.378, 0.0)], "ai_black", seg=40)
        g.turned([(0.386, 0.308), (0.386, 0.0)], "ai_glow_wafer", seg=24)          # Glut unter dem Wafer, sichtbar in den Fugen
        disc, chips = circle(0, 0, R, 48), circle(0, 0, R - 0.008, 48)
        cell = 0.0460
        for k, (mid, window) in enumerate(slices()):
            shift = Matrix.Translation((0.024 * math.cos(mid), 0.024 * math.sin(mid), 0.036)) if k == PULLED else Matrix.Identity(4)
            with q.placed(shift) as s:
                s.tile(clip(disc, window), "ai_silicon", 0.388, 0.402, 0.002)
                for i in range(-7, 7):
                    for j in range(-7, 7):
                        x, y = (i + 0.5) * cell, (j + 0.5) * cell
                        if math.hypot(x, y) > R + cell:
                            continue
                        die = clip(clip(rect(x, y, cell - 0.0055, cell - 0.0055), window), chips)
                        if not die or abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(die, die[1:] + die[:1]))) < 0.00035:
                            continue
                        hue = int(math.hypot(x + 0.16, y - 0.20) * 15.5 + rng.uniform(-0.28, 0.28)) % 4   # schillert in Bögen
                        s.tile(die, DIES[hue], 0.402, 0.4065, 0.0)
                # Rand: Kruste mit Blasen
                a0, a1 = mid - math.radians(20.6), mid + math.radians(20.6)
                pts = []
                for i in range(7):
                    a = a0 + (a1 - a0) * i / 6
                    pts.append(((R + 0.010) * math.cos(a), (R + 0.010) * math.sin(a), 0.402))
                s.tube(pts, 0.0165, "ai_crust", seg=8)
                for i in range(2):
                    a = a0 + (a1 - a0) * rng.uniform(0.15, 0.85)
                    s.orb(((R + 0.010) * math.cos(a), (R + 0.010) * math.sin(a), 0.412), rng.uniform(0.012, 0.016), "ai_crust", 8, 4)
                # Belag: Salami-Chips, Oliven-Spulen, Basilikum
                for i, (rad, off) in enumerate(((0.215, -0.22), (0.145, 0.20), (0.232, 0.24))):
                    a = mid + off + rng.uniform(-0.05, 0.05)
                    x, y = rad * math.cos(a), rad * math.sin(a)
                    kind = (k + i) % 3 if i else 0
                    if kind == 0:
                        s.turned([(0.4065, 0.0270), (0.4125, 0.0270), (0.4150, 0.0240), (0.4135, 0.0205), (0.4135, 0.0)], "ai_tomato", (x, y, 0), "z", 14)
                        s.tile(circle(x + 0.006, y - 0.004, 0.0052, 6), "ai_crust", 0.4135, 0.4170, 0.0)
                        s.tile(circle(x - 0.008, y + 0.006, 0.0040, 6), "ai_crust", 0.4135, 0.4170, 0.0)
                    elif kind == 1:
                        s.torus((x, y, 0.4115), 0.0125, 0.0062, "ai_black", seg=12, sides=6)
                    else:
                        with s.placed(move(x, y, 0.4065, rng.uniform(0, 6.2))) as b:
                            b.lens([(0.026, 0.0), (0.014, 0.010), (-0.002, 0.012), (-0.018, 0.006), (-0.022, 0.0), (-0.018, -0.006), (-0.002, -0.012), (0.014, -0.010)],
                                   "pcb", 0.0, 0.008, 0.3, 2)


def porthole(p, glow, leds):
    with p.placed(move(*EYE)) as q:
        q.turned([(0.380, 0.334), (0.505, 0.334), (0.518, 0.340), (0.522, 0.350), (0.522, 0.410), (0.518, 0.420), (0.505, 0.426), (0.450, 0.426)], "ai_enamel", seg=48)
        q.turned([(0.4900, 0.336), (0.5020, 0.300), (0.5130, 0.220), (0.5190, 0.110), (0.5210, 0.0)], "ai_porthole", seg=32)
        with q.placed(move(0, 0, 0.5215)) as w:
            w.arc_words("CEREBRUM", 0.076, 0.008, "ai_tomato", 0.3790, math.pi / 2, 0.16, 0.026, res=1)
            w.arc_words("BIG PIZZA", 0.076, 0.008, "ai_tomato", 0.3790, -math.pi / 2, 0.16, 0.026, res=1, inward=True)
        for a in (0, 22, -22, 158, 180, 202):
            t = math.radians(a)
            q.stud(0.380 * math.cos(t), 0.380 * math.sin(t), 0.0135, "steel", 0.522, 0.009, 6)
    with glow.placed(move(*EYE)) as g:
        g.torus((0, 0, 0.462), 0.330, 0.0065, "ai_glow_wafer", seg=40, sides=5)
    # Scharniere links, Griff rechts
    for y in (EYE[1] - 0.10, EYE[1] + 0.10):
        p.cyl((-0.4155, y, 0.492), 0.0155, 0.090, "steel", seg=12, r=0.004)
    pipe(p, [(0.408, EYE[1] - 0.105, 0.500), (0.408, EYE[1] - 0.105, 0.560), (0.408, EYE[1] + 0.105, 0.560), (0.408, EYE[1] + 0.105, 0.500)], 0.0130, "steel", 0.030, 8, 3)


def controls(p, leds):
    """Bedienleiste wie am Backofen: Garanzeige, Bildschirm, zwei Drehknöpfe."""
    p.tile(rect(0, 0.868, 0.760, 0.190), "ai_enamel", FRONT, 0.474, 0.006, 2, r=0.030, seg=4)
    display(p, *DISPLAY[:2], *DISPLAY[5:], z=0.474)
    with p.placed(move(-0.250, 0.880, 0.474)) as q:
        q.turned([(0.0, 0.066), (0.014, 0.066), (0.017, 0.062), (0.014, 0.057), (0.005, 0.057)], "steel", seg=24)
        q.tile(circle(0, 0, 0.058, 20), "ai_black", 0.0, 0.005, 0.0)
        for i, mat in enumerate(("pcb", "ai_honey", "ai_tomato")):
            a0, a1 = math.radians(210 - 80 * i - 4), math.radians(210 - 80 * (i + 1) + 4)
            arc = [a1 + (a0 - a1) * k / 5 for k in range(6)]
            q.tile([(0.050 * math.cos(a), 0.050 * math.sin(a)) for a in arc] + [(0.034 * math.cos(a), 0.034 * math.sin(a)) for a in reversed(arc)], mat, 0.005, 0.009, 0.0)
        with q.placed(move(0, 0, 0, math.radians(-38))) as n:
            n.tile([(-0.006, -0.010), (0.006, -0.010), (0.0015, 0.046), (-0.0015, 0.046)], "ai_enamel", 0.009, 0.0135, 0.0)
        q.stud(0, 0, 0.0095, "steel", 0.009, 0.008, 10)
    p.label("RARE / CRISPY / MELTDOWN", 0.0165, "ai_black", move(-0.250, 0.7945), 0.474)
    for x, turn, text in ((0.196, 0.6, "TOPPINGS"), (0.306, -0.9, "HEAT")):
        with p.placed(move(x, 0.884, 0.474)) as q:
            q.turned([(0.0, 0.043), (0.004, 0.043), (0.004, 0.0)], "ai_black", seg=20)
            q.turned([(0.004, 0.034), (0.024, 0.032), (0.029, 0.027), (0.029, 0.0)], "ai_tomato", seg=20)
            with q.placed(move(0, 0, 0, turn)) as n:
                n.box((0, 0.004, 0.032), (0.011, 0.056, 0.014), "ai_enamel", 0.004, seg=1)
        p.label(text, 0.0200, "ai_black", move(x, 0.797), 0.474)
    for k in range(6):
        leds.stud(-0.0625 + 0.025 * k, 0.7880, 0.0056, "ai_led", 0.474, 0.006, 8)


def plumbing(p):
    """Dicke Rohre: vorn aus dem Sockel in die Maschine, hinten hinauf zur Hallenleitung."""
    for s, mat in ((-1, "gpu_cold"), (1, "ai_copper")):
        x = s * 0.318
        pipe(p, [(x, 0.690, 0.440), (x, 0.690, 0.558), (x, 0.205, 0.558), (x, 0.205, 0.440)], 0.044, mat, 0.090, 14, 4)
        for y in (0.690, 0.205):
            flange(p, (x, y, FRONT + 0.010), 0.072, "z", "steel", 6, 0.020, "ink", 20)
        flange(p, (x, 0.447, 0.558), 0.062, "y", "steel", 6, 0.036, "ink", 18)
        pipe(p, [(x, 0.560, -0.470), (x, 0.560, -0.572), (x, 2.340, -0.572)], 0.050, mat, 0.090, 14, 4)
        flange(p, (x, 0.560, -0.510), 0.078, "z", "steel", 6, 0.022, "ink", 20)
        flange(p, (x, 1.480, -0.572), 0.070, "y", "steel", 6, 0.036, "ink", 18)
        flange(p, (x, 2.345, -0.572), 0.074, "y", "steel", 6, 0.026, "ink", 20)
        p.cyl((x, 2.366, -0.572), 0.040, 0.018, "ink", seg=14, r=0.004)
        for y in (1.180, 1.780):                                                   # Rohrschellen
            p.box((x, y, -0.545), (0.120, 0.030, 0.100), "ink", 0.006, seg=1)
    # Handrad am Kaltwasser
    with p.placed(Matrix.Translation((-0.318, 0.560, 0.612))) as q:
        q.torus((0, 0, 0.022), 0.040, 0.0072, "ai_tomato", seg=20, sides=6)
        for i in range(3):
            a = math.tau * i / 3 + 0.4
            q.rod((0, 0, 0.022), (0.040 * math.cos(a), 0.040 * math.sin(a), 0.022), 0.0045, "ai_tomato", 5, 0.0)
        q.turned([(-0.014, 0.012), (0.026, 0.012), (0.031, 0.008), (0.031, 0.0)], "steel", seg=10)


def intake(p):
    with p.placed(move(*FAN, FRONT)) as q:
        q.tile(rounded(rect(0, 0, 0.400, 0.400), 0.060, 5), "ai_enamel", 0.0, 0.012, 0.006, 3)
        duct(q, 0.165, "ai_black", "ink", 0.014, 0.0, z=0.012, seg=32)
        with q.placed(move(0, 0, 0.036)) as g:                                     # Gitter als Pizza: acht Speichen
            guard(g, 0.172, "steel", 3, 8, 0.018, 0.0036, seg=32)


def chimney(p, glow):
    """Schornstein und Leuchtschild."""
    p.turned([(1.860, 0.135), (1.945, 0.135), (1.955, 0.122), (1.955, 0.105)], "steel", (0, 0, -0.180), "y", 24)
    p.turned([(1.900, 0.105), (2.180, 0.105), (2.186, 0.120), (2.215, 0.120), (2.221, 0.112), (2.221, 0.092), (2.150, 0.092), (2.150, 0.0)], "ai_enamel", (0, 0, -0.180), "y", 24)
    for i in range(4):
        a = math.tau * (i + 0.5) / 4
        p.rod((0.100 * math.cos(a), 2.200, -0.180 + 0.100 * math.sin(a)), (0.100 * math.cos(a), 2.300, -0.180 + 0.100 * math.sin(a)), 0.007, "steel", 6, 0.0)
    p.turned([(2.290, 0.0), (2.290, 0.150), (2.300, 0.156), (2.308, 0.150), (2.365, 0.030), (2.378, 0.0)], "ai_tomato", (0, 0, -0.180), "y", 24)
    for s in (-1, 1):
        p.rod((s * 0.200, 1.840, 0.230), (s * 0.200, 2.020, 0.230), 0.012, "steel", 8, 0.0)
    with p.placed(Matrix.Translation((0, 2.085, 0.230))) as q:
        q.tile(rounded(rect(0, 0, 0.640, 0.176), 0.050, 5), "ai_black", -0.020, 0.024, 0.010, 3)
        with q.placed(Matrix.Rotation(math.pi, 4, "Y")) as b:
            b.tile(rounded(rect(0, 0, 0.640, 0.176), 0.050, 5), "ai_black", 0.020, 0.026, 0.004)
            b.label("COLD CHIPS SOLD SEPARATELY", 0.034, "ai_enamel", None, 0.026)
    with glow.placed(Matrix.Translation((0, 2.085, 0.230))) as g:
        g.words("HOT CHIPS", 0.112, 0.012, "ai_glow_wafer", move(0, 0, 0.0235), 0.018, res=1)


def sides(p):
    """Lüftungsschlitze, rechts der Pizzaroller, links der Schieber."""
    for name, x in (("+x", HALF), ("-x", -HALF)):
        with p.on(name, (x, 0, 0)) as q:
            for k in range(6):
                q.tile(rounded(rect(0, 0.270 + k * 0.050, 0.330, 0.024), 0.0118, 2), "ink", 0.0, 0.004, 0.0)
    with p.on("+x", (HALF, 1.060, -0.030)) as q:
        q.tile(circle(0, 0.250, 0.022, 10), "steel", 0.0, 0.014, 0.003)
        q.tile(rounded(rect(0, 0.170, 0.036, 0.200), 0.017, 3), "ai_black", 0.004, 0.024, 0.006, 2)
        q.tile([(-0.012, 0.075), (0.012, 0.075), (0.008, -0.060), (-0.008, -0.060)], "steel", 0.004, 0.017, 0.002)
        q.turned([(0.004, 0.086), (0.009, 0.090), (0.012, 0.086), (0.013, 0.0)], "steel", (0, -0.095, 0), "z", 28)
        q.stud(0, -0.095, 0.020, "ai_tomato", 0.013, 0.008, 12)
    with p.on("-x", (-HALF, 1.060, -0.030)) as q:
        q.tile(circle(0, 0.330, 0.018, 10), "steel", 0.0, 0.024, 0.003)
        q.tile(rounded(rect(0, 0.180, 0.034, 0.340), 0.015, 3), "ai_crust", 0.004, 0.018, 0.004, 2)
        blade = [(0.030, 0.030), (0.120, -0.020), (0.130, -0.230), (0.060, -0.300), (-0.060, -0.300), (-0.130, -0.230), (-0.120, -0.020), (-0.030, 0.030)]
        q.tile(blade, "ai_crust", 0.004, 0.016, 0.004, 2, r=0.030, seg=3)
        q.label("NOT A TOY.", 0.030, "ai_black", move(0, -0.110), 0.016)
        q.label("OK, MAYBE.", 0.030, "ai_black", move(0, -0.155), 0.016)


def rear(p):
    with p.on("-z", (0, 0, -0.500)) as q:
        for y in REAR_FANS:
            with q.placed(move(0, y)) as f:
                f.tile(rounded(rect(0, 0, 0.390, 0.390), 0.060, 4), "ai_enamel", 0.0, 0.010, 0.005, 2)
                duct(f, 0.158, "ai_black", "ink", 0.014, 0.0, z=0.010, seg=28)
                with f.placed(move(0, 0, 0.032)) as g:
                    guard(g, 0.165, "steel", 3, 8, 0.016, 0.0032, seg=28)
        q.tile(rect(0, 0.560, 0.380, 0.250), "ai_enamel", 0.0, 0.008, 0.004, 2, r=0.026)
        for k in range(4):
            x = -0.120 + k * 0.080
            q.tile(rect(x, 0.610, 0.058, 0.070), "ink", 0.008, 0.016, 0.003, r=0.008, seg=2)
            for dx in (-0.011, 0.011):
                q.box((x + dx, 0.610, 0.018), (0.005, 0.020, 0.005), "steel", 0.0)
            q.tile(rect(x, 0.535, 0.044, 0.030), "ink", 0.008, 0.014, 0.002)
        q.label("DELIVERY ENTRANCE", 0.028, "ai_black", move(0, 0.470), 0.008)


def build():
    p = Model(ID)
    glow, leds = Model(ID + "_glow", parent=ID), Model(ID + "_leds", parent=ID)
    for step, args in (("body", ()), ("pizza", (glow,)), ("porthole", (glow, leds)), ("controls", (leds,)), ("plumbing", ()), ("intake", ()),
                       ("chimney", (glow,)), ("sides", ()), ("rear", ())):
        globals()[step](p, *args)
        p.spent(step)
    type_plate(p, *PLATE[:2], *PLATE[5:], "BIG PIZZA", "1x 46,225 mm2 / 23 kW", FRONT, base="ai_enamel")
    p.spent("Schild")
    ob = p.build()
    ob["plate"], ob["display"] = PLATE, DISPLAY
    glow.build()
    leds.build()
    rotor(ID + "_fan_1", ID, (*FAN, FRONT + 0.032), 0.155, 0.044, ("ai_enamel", "ai_tomato"), 7, 11.0, cap="steel", depth=0.40)
    for i, y in enumerate(REAR_FANS):
        rotor("%s_fan_%d" % (ID, i + 2), ID, (0, y, -0.500 - 0.028), 0.148, 0.042, ("ai_enamel", "ai_tomato"), 7, 12.0, rot=BACK, cap="steel", depth=0.42)
