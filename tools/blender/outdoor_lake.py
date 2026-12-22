"""See, Fluss und Küste: Steg, Boote, Badeinsel, Angelplatz, Enten, Strandkorb, Sandburg, Drachen.

Schwimmendes hat den Ursprung auf der Wasserlinie, der Steg auf Höhe der Bretter.
"""

from outdoor_shapes import *
from swf_lib import cut
from tech_parts import block, slab, soften


# --- Steg -------------------------------------------------------------------------------------

DECK = 0.0                     # Oberkante der Bretter = Ursprung


def pile(p, x, z, top=0.42, foot=-3.2, r=0.095):
    lathe_y(p, [(foot, 0.0), (foot, r), (top - 0.05, r * 0.96), (top, r * 0.72), (top + 0.004, 0.0)], "od_plank", (x, 0, z), 10)
    lathe_y(p, [(top - 0.16, r * 1.0), (top - 0.155, r * 1.13), (top - 0.10, r * 1.13), (top - 0.095, r * 0.97)], "od_bone", (x, 0, z), 10)


def dock():
    """Stegstück, 2,5 m nach vorn (-Z), 1,8 m breit. Pfähle stehen am vorderen Ende."""
    p = Model("dock")
    for x in (-0.66, 0.66):
        p.box((x, -0.145, -1.25), (0.11, 0.17, 2.50), "bark", 0.0)
    for k in range(9):
        z = -0.139 - k * 0.2778
        plank(p, (0.012 * math.sin(k * 2.7), -0.031, z), (1.80 + 0.05 * math.sin(k * 1.9), 0.062, 0.262), "od_plank" if k % 4 != 1 else "wood", k)
    p.box((0, -0.26, -2.22), (1.76, 0.13, 0.12), "bark", 0.02, seg=1)
    for s in (-1, 1):
        pile(p, s * 0.80, -2.33)
    p.rod((-0.80, -0.45, -2.33), (0.80, -1.35, -2.33), 0.035, "bark", 6, 0.0)
    p.rod((0.80, -0.45, -2.36), (-0.80, -1.35, -2.36), 0.035, "bark", 6, 0.0)
    p.build()


def dock_end():
    """Kopf des Stegs: 3,8 × 2,4 m, Badeleiter vorn, Klampen mit Tau."""
    p = Model("dock_end")
    for x in (-1.72, -0.60, 0.60, 1.72):
        p.box((x, -0.145, -1.20), (0.11, 0.17, 2.40), "bark", 0.0)
    for k in range(8):
        z = -0.150 - k * 0.300
        plank(p, (0.014 * math.sin(k * 3.1), -0.031, z), (3.80 + 0.06 * math.sin(k * 2.3), 0.062, 0.284), "od_plank" if k % 3 != 2 else "wood", 40 + k)
    for z in (-0.25, -2.15):
        p.box((0, -0.26, z), (3.72, 0.13, 0.12), "bark", 0.02, seg=1)
        for x in (-1.80, 1.80):
            pile(p, x, z, 0.62 if z < -1 else 0.42)
    for s in (-1, 1):                                                          # Badeleiter
        x = 0.55 + s * 0.24
        p.tube(spline([(x, -1.25, -2.50), (x, 0.55, -2.50), (x, 0.78, -2.42), (x, 0.78, -2.22), (x, 0.50, -2.14), (x, 0.0, -2.14)], 3), 0.026, "steel", 8)
    for k in range(4):
        p.box((0.55, -0.22 - k * 0.28, -2.50), (0.46, 0.035, 0.09), "steel", 0.012, seg=1)
    for x in (-1.45, 1.45):                                                    # Klampen
        p.box((x, 0.020, -1.95), (0.07, 0.04, 0.12), "ink", 0.012, seg=1)
        limb(p, [(x, 0.050, -2.10), (x, 0.066, -1.95), (x, 0.050, -1.80)], [0.018, 0.024, 0.018], "ink", 6, 2)
    coil = [(-1.12 + (0.05 + 0.017 * k / 6) * math.cos(k * math.tau / 10) * 2.0, 0.022 + (0.028 if k > 26 else 0.0), -1.72 + (0.05 + 0.017 * k / 6) * math.sin(k * math.tau / 10) * 2.0)
            for k in range(44)]
    p.tube([(-1.45, 0.058, -1.95), (-1.36, 0.03, -1.90)] + coil[::-1], 0.021, "tape", 5)
    p.build()


def gauge():
    """Pegellatte: Ursprung = heutiger Wasserspiegel, Teilung alle 10 cm."""
    p = Model("gauge")
    p.box((0, -0.45, 0.045), (0.075, 2.90, 0.075), "bark", 0.012, seg=1)
    p.box((0, -0.35, 0), (0.26, 2.50, 0.034), "white", 0.012, seg=1)
    with p.on("-z", (0, 0, -0.0175)) as q:
        marks, reds = [], []
        for k in range(24):
            y = -1.50 + k * 0.10
            wide = 0.17 if k % 5 == 0 else 0.10
            (reds if k % 10 == 5 else marks).append((-0.125 + wide / 2 + 0.005, y, wide, 0.048))
        q.quads(marks, "ink", 0.0010)
        q.quads(reds, "od_red", 0.0010)
        q.quads([(0.075, 0.0, 0.10, 0.012)], "od_blue", 0.0012)                # heutiger Stand
        q.ink([(0.125, -0.045), (0.125, 0.045), (0.050, 0.0)], "od_blue", 2)
    p.box((0, 0.955, 0.012), (0.36, 0.055, 0.12), "od_red", 0.018, seg=1)
    p.build()


# --- Boote ------------------------------------------------------------------------------------

def rowboat():
    """Ruderboot, 3,2 m, Bug nach vorn. Ursprung auf der Wasserlinie; der Boden liegt so hoch,
    dass die Wellen (bis 12 cm) innen nie zu sehen sind."""
    p = Model("rowboat")
    #        z     halbe Breite, Kiel, Bordwand
    up, deck = 0.14, 0.10
    ribs = [(1.52, 0.46, -0.10, 0.36), (1.05, 0.58, -0.15, 0.32), (0.45, 0.655, -0.17, 0.295), (-0.15, 0.645, -0.17, 0.30),
            (-0.70, 0.545, -0.155, 0.335), (-1.15, 0.36, -0.09, 0.395), (-1.45, 0.17, 0.02, 0.455), (-1.62, 0.030, 0.20, 0.505)]
    floor = []                                                                 # Boden bis in die Bordwand
    for z, b, k, g in ribs[:-1]:
        s = ((deck - k) / (g + up - k)) ** (1 / 2.1)
        x = b * (1.0 - (1.0 - s) ** 1.9) - 0.018
        floor.append([(-x, deck - 0.03, z), (x, deck - 0.03, z), (x, deck, z), (-x, deck, z)])
    p.loft(floor, "wood")
    ribs = [(z, b, k, g + up) for z, b, k, g in ribs]
    ribs = [tuple(v) + (w,) for v, w in zip([Vector(r[:3]) for r in ribs], [r[3] for r in ribs])]

    def section(z, b, k, g, n=11):
        out = []
        for i in range(n):
            t = -1.0 + 2.0 * i / (n - 1)
            s = abs(t)
            x = b * (1.0 - (1.0 - s) ** 1.9)
            out.append((math.copysign(x, t), k + (g - k) * s ** 2.1, z))
        return out

    rows = [section(*r) for r in ribs]
    shell(p, rows, 0.035, "tint", "wood", "wood")
    stern = rows[0]
    p.loft([[Vector(q) + Vector((0, 0, d)) for q in stern] for d in (-0.030, 0.018)], "wood")
    for s in (0, -1):                                                          # Scheuerleiste
        line = [Vector(r[s]) + Vector((0, 0.004, 0)) for r in rows]
        p.tube(spline([line[0] + Vector((0, 0, 0.02))] + line[1:], 2), 0.034, "white", 7)
    limb(p, [(0, 0.21, -1.60), (0, 0.42 + up, -1.665), (0, 0.565 + up, -1.68)], [0.034, 0.038, 0.030], "wood", 7, 2)
    for z, w, y in ((1.12, 0.98, 0.165), (0.20, 1.10, 0.150), (-0.72, 0.90, 0.175)):   # Ruderbänke
        p.box((0, y + up, z), (w, 0.040, 0.24), "wood", 0.012, seg=1)
    for k in range(-2, 3):                                                     # Bodenbretter
        p.box((k * 0.150, deck + 0.004, 0.15), (0.13, 0.018, 1.90), "bark", 0.004, seg=1)
    for s in (-1, 1):                                                          # Riemen quer über den Bänken
        a, b = Vector((s * 0.10, 0.215 + up, 1.32)), Vector((s * 0.20, 0.232 + up, -0.60))
        p.rod(a, b, 0.021, "wood", 7, 0.0)
        d = (b - a).normalized()
        with p.placed(Matrix.Translation(b + d * 0.17) @ Vector((0, 0, -1)).rotation_difference(d).to_matrix().to_4x4()) as q:
            q.box((0, 0, 0), (0.135, 0.022, 0.42), "white", 0.010, seg=1)
            q.box((0, 0, -0.17), (0.139, 0.026, 0.07), "tint", 0.010, seg=1)
        p.box((s * 0.635, 0.325 + up, 0.10), (0.035, 0.07, 0.10), "steel", 0.010, seg=1)
    p.torus((0, 0.52 + up, -1.72), 0.032, 0.008, "steel", "x", 10, 5)
    p.build()


def swan_boat():
    """Tretboot als Schwan: breiter Rumpf, zwei Sitze, hoher Hals. Schaut nach vorn (-Z)."""
    p = Model("swan_boat")
    tub = Model("tmp")
    limb(tub, [(0, 0.12, 1.02), (0, 0.17, 0.62), (0, 0.17, 0.0), (0, 0.18, -0.62), (0, 0.26, -1.02)],
         [(0.40, 0.24), (0.70, 0.36), (0.80, 0.42), (0.66, 0.40), (0.34, 0.30)], "white", 20, 3, cap=3)
    ob = lib.to_object(tub.bm, None)
    cut(ob, block((1.02, 0.80, 1.18), "tint", (0, 0.62, 0.12), 0.16, 3), "DIFFERENCE")
    soften(ob, 0.022, 2)
    p.skin([ob])
    # Band an der Wasserlinie, etwas weiter als der Rumpf
    line = [(0.0, 1.27), (0.46, 1.10), (0.735, 0.62), (0.815, 0.0), (0.695, -0.62), (0.40, -1.02), (0.0, -1.27)]
    path = [Vector((x, 0.045, z)) for x, z in line] + [Vector((-x, 0.045, z)) for x, z in line[-2::-1]]
    p.tube(spline(path, 3), 0.055, "tint", 7)
    # Hals und Kopf
    neck = [(0, 0.40, -0.78), (0, 0.82, -1.08), (0, 1.22, -1.10), (0, 1.55, -0.96), (0, 1.84, -0.98), (0, 1.97, -1.14)]
    limb(p, neck, [(0.27, 0.27), (0.185, 0.19), (0.140, 0.145), (0.125, 0.13), (0.130, 0.135), (0.145, 0.14)], "white", 14, 3)
    egg(p, (0, 1.965, -1.17), (0.155, 0.150, 0.195), "white", 14, 9)
    limb(p, [(0, 1.945, -1.31), (0, 1.905, -1.47), (0, 1.865, -1.60)], [(0.090, 0.062), (0.072, 0.042), (0.052, 0.022)], "blink", 10, 2)
    egg(p, (0, 1.985, -1.345), (0.052, 0.034, 0.050), "ink", 9, 5)              # Höcker
    for s in (-1, 1):
        egg(p, (s * 0.128, 2.005, -1.245), (0.030, 0.042, 0.042), "ink", 8, 6)
        egg(p, (s * 0.150, 2.020, -1.262), (0.010, 0.013, 0.013), "white", 6, 4)
        # Flügel: drei Federlagen, die nach hinten aufsteigen
        for k, (up, back, size) in enumerate(((0.0, 0.0, 1.0), (0.12, 0.07, 0.84), (0.23, 0.12, 0.66))):
            x = s * (0.80 + 0.045 * k)
            limb(p, [(x - s * 0.05, 0.40 + up * 0.7, -0.62 * size), (x, 0.50 + up, -0.10), (x - s * 0.02, 0.60 + up * 1.15, 0.50 * size + back),
                     (x - s * 0.10, 0.76 + up * 1.25, 0.90 * size + back)],
                 [(0.050, 0.12), (0.062, 0.215), (0.055, 0.175), (0.022, 0.05)], "white", 9, 2)
    for s, up in ((0, 0.16), (-1, 0.0), (1, 0.0)):                             # Schwanz
        limb(p, [(s * 0.10, 0.36, 0.92), (s * 0.17, 0.52 + up * 0.6, 1.16), (s * 0.15, 0.72 + up, 1.30)], [(0.16, 0.10), (0.13, 0.062), (0.035, 0.018)], "white", 8, 2)
    # Cockpit: zwei Sitze, Pedale, Lenkhebel
    for s in (-1, 1):
        p.box((s * 0.245, 0.375, 0.40), (0.43, 0.13, 0.42), "tint", 0.05)
        p.box((s * 0.245, 0.605, 0.625), (0.43, 0.46, 0.11), "tint", 0.05, rot=(0.20, 0, 0))
        p.box((s * 0.245, 0.375, -0.27), (0.19, 0.035, 0.11), "ink", 0.012, rot=(-0.5, 0, 0), seg=1)
    p.rod((0, 0.26, -0.05), (0, 0.60, 0.06), 0.020, "steel", 7, 0.0)
    egg(p, (0, 0.62, 0.066), (0.042, 0.042, 0.042), "od_red", 9, 6)
    p.build(50)


def raft():
    """Badeinsel: Holzdeck auf vier Fässern, Leiter, Wimpel. Ursprung auf der Wasserlinie."""
    p = Model("raft")
    for s in (-1, 1):
        for z in (-0.72, 0.72):
            prof = [(-0.46, 0.0), (-0.46, 0.225), (-0.43, 0.25), (-0.16, 0.25), (-0.145, 0.262), (-0.125, 0.25), (0.125, 0.25), (0.145, 0.262), (0.16, 0.25),
                    (0.43, 0.25), (0.46, 0.225), (0.46, 0.0)]
            p.turned(prof, "od_blue", (s * 0.95, 0.06, z), "z", 16)
        p.box((s * 0.95, 0.335, 0), (0.14, 0.10, 2.50), "bark", 0.02, seg=1)
    for k in range(9):
        plank(p, (0, 0.415, -1.12 + k * 0.28), (2.70, 0.07, 0.262), "wood" if k % 3 else "od_plank", 70 + k, tilt=0.006)
    for s in (-1, 1):
        x = s * 0.24 - 0.7
        p.tube(spline([(x, -0.70, -1.36), (x, 0.85, -1.36), (x, 1.08, -1.28), (x, 1.06, -1.05), (x, 0.44, -1.00)], 3), 0.026, "steel", 7)
    for k in range(3):
        p.box((-0.7, 0.18 - k * 0.28, -1.36), (0.46, 0.035, 0.08), "steel", 0.012, seg=1)
    p.rod((1.10, 0.40, 1.02), (1.10, 2.05, 1.02), 0.026, "white", 8, 0.0)
    egg(p, (1.10, 2.07, 1.02), (0.045, 0.045, 0.045), "tape", 8, 6)
    flag = [[(1.10 - u * 0.62, 1.98 - v * 0.42 * (1.0 - u * 0.55) - 0.16 * u * 0.55, 1.02 + 0.055 * math.sin(u * 6.0)) for v in (0, 0.5, 1)] for u in [k / 6 for k in range(7)]]
    sheet(p, flag, 0.012, "od_red")
    p.build()


# --- Am Ufer ----------------------------------------------------------------------------------

def lifebuoy():
    """Rettungsring am Pfosten mit kleinem Dach."""
    p = Model("lifebuoy")
    p.box((0, 0.62, 0.045), (0.10, 1.84, 0.10), "white", 0.02, seg=1)
    p.box((0, 1.05, -0.015), (0.62, 0.66, 0.035), "white", 0.02, seg=1)
    p.box((0, 1.55, -0.02), (0.80, 0.045, 0.30), "od_red", 0.018, rot=(-0.22, 0, 0), seg=1)
    c = (0, 1.06, -0.085)
    for k in range(8):
        a = k * math.tau / 8
        ring_arc(p, c, 0.235, 0.070, "od_red" if k % 2 else "white", a - math.tau / 16, a + math.tau / 16, steps=3, seg=10)
    rope = []
    for k in range(33):
        a = k * math.tau / 32
        lift = 0.030 * abs(math.sin(2 * a))
        rope.append((math.cos(a) * (0.310 + lift), 1.06 + math.sin(a) * (0.310 + lift), -0.085))
    p.tube(rope, 0.011, "tape", 5)
    p.rod((0, 1.33, -0.03), (0, 1.33, -0.17), 0.020, "steel", 7, 0.004)
    p.build()


def camp_chair():
    """Klappstuhl aus Rohr und Stoff, Blick nach vorn."""
    p = Model("camp_chair")
    r = 0.017
    for s in (-1, 1):
        x = s * 0.30
        p.rod((x, -0.03, -0.26), (x, 0.64, 0.25), r, "ink", 6, 0.0)
        p.rod((x, -0.03, 0.27), (x, 0.66, -0.27), r, "ink", 6, 0.0)
        p.rod((x, 0.60, 0.22), (x, 0.98, 0.33), r, "ink", 6, 0.0)
        p.box((x, 0.665, -0.02), (0.075, 0.035, 0.54), "bark", 0.014, seg=1)
    p.rod((-0.30, 0.06, 0.20), (0.30, 0.06, 0.20), r, "ink", 6, 0.0)
    line = spline([(0, 0.475, -0.30), (0, 0.425, -0.16), (0, 0.375, 0.03), (0, 0.415, 0.17), (0, 0.60, 0.235), (0, 0.80, 0.285), (0, 0.985, 0.335)], 3)
    cloth = [[(x, q.y + 0.045 * (abs(x) / 0.29) ** 2 * (1.0 if q.y < 0.5 else 0.0), q.z - 0.035 * (abs(x) / 0.29) ** 2 * (1.0 if q.y > 0.5 else 0.0))
              for x in (-0.295, -0.15, 0.0, 0.15, 0.295)] for q in line]
    sheet(p, cloth, 0.016, "tint")
    p.box((0, 0.955, 0.345), (0.60, 0.075, 0.035), "white", 0.012, rot=(-0.27, 0, 0), seg=1)
    p.turned([(0.0, 0.0), (0.0, 0.038), (0.10, 0.043), (0.10, 0.036), (0.02, 0.032), (0.02, 0.0)], "od_red", (0.30, 0.675, -0.18), "y", 12)   # Becher
    p.build()


def fishing():
    """Angel im Halter, Eimer mit Fang und Köderkasten; die Schnur führt nach vorn ins Wasser."""
    p = Model("fishing")
    p.rod((0.62, -0.15, -0.55), (0.62, 0.50, -0.55), 0.016, "steel", 6, 0.0)
    for s in (-1, 1):
        p.rod((0.62, 0.49, -0.55), (0.62 + s * 0.055, 0.62, -0.55), 0.013, "steel", 6, 0.0)
    a, b = Vector((0.62, 0.20, 0.42)), Vector((0.62, 1.55, -2.85))
    d = (b - a).normalized()
    tip = b + Vector((0, -0.10, -0.20))
    limb(p, [a, a.lerp(b, 0.35), a.lerp(b, 0.75), b, tip], [0.022, 0.018, 0.012, 0.008, 0.006], "od_red", 6, 2, cap=1)
    p.rod(a - d * 0.02, a + d * 0.34, 0.028, "ink", 8, 0.006)
    p.cyl(a + d * 0.42 + Vector((0, -0.055, 0)), 0.045, 0.055, "steel", "x", seg=14, r=0.008)
    p.rod(a + d * 0.42 + Vector((0.03, -0.055, 0)), a + d * 0.42 + Vector((0.075, -0.10, 0.02)), 0.009, "ink", 5, 0.0)
    p.tube(bow(tip, (0.62, -0.35, -5.2), 0.05, 5), 0.005, "white", 4)
    # Eimer mit Schwanzflosse
    lathe_y(p, [(0.0, 0.0), (0.0, 0.135), (0.30, 0.175), (0.315, 0.185), (0.315, 0.165), (0.26, 0.155), (0.26, 0.0)], "od_blue", (-0.52, 0, -0.25), 18)
    p.tube(spline([(-0.70, 0.29, -0.25), (-0.72, 0.18, -0.36), (-0.52, 0.12, -0.45), (-0.33, 0.18, -0.36), (-0.345, 0.29, -0.25)], 3), 0.009, "steel", 5)
    limb(p, [(-0.52, 0.22, -0.25), (-0.50, 0.38, -0.27), (-0.47, 0.47, -0.30)], [(0.045, 0.075), (0.028, 0.045), (0.016, 0.022)], "steel", 8, 2)
    p.merge(lib.prism([(-0.02, 0.44), (0.02, 0.44), (0.125, 0.60), (0.03, 0.555), (-0.075, 0.61)], (0.94, 0, -0.34), Y, (0.34, 0, 0.94), -0.012, 0.012, (-0.47, 0, -0.30)), "steel")
    # Köderkasten
    p.box((-0.55, 0.105, 0.30), (0.40, 0.21, 0.24), "tint", 0.03)
    p.box((-0.55, 0.232, 0.30), (0.42, 0.055, 0.26), "ink", 0.022, seg=1)
    p.tube(spline([(-0.65, 0.25, 0.30), (-0.64, 0.315, 0.30), (-0.46, 0.315, 0.30), (-0.45, 0.25, 0.30)], 2), 0.012, "steel", 6)
    p.box((-0.55, 0.20, 0.168), (0.07, 0.055, 0.016), "steel", 0.006, seg=1)
    p.build()


# --- Enten ------------------------------------------------------------------------------------

def duck(name, body, head, ring):
    """Ente auf dem Wasser, 0,55 m lang, Schnabel nach vorn. Ursprung auf der Wasserlinie."""
    p = Model(name)
    limb(p, [(0, 0.070, 0.20), (0, 0.055, 0.08), (0, 0.060, -0.08), (0, 0.085, -0.17)], [(0.070, 0.055), (0.130, 0.100), (0.128, 0.105), (0.078, 0.075)], body, 12, 2)
    limb(p, [(0, 0.10, 0.21), (0, 0.155, 0.29), (0, 0.185, 0.315)], [(0.062, 0.040), (0.036, 0.020), (0.010, 0.006)], "ink" if name == "drake" else body, 8, 2)
    limb(p, [(0, 0.10, -0.155), (0, 0.20, -0.195), (0, 0.275, -0.205)], [0.066, 0.052, 0.060], head, 10, 2)
    if ring:
        p.turned([(-0.013, 0.0545), (0.013, 0.0525), (0.013, 0.061), (-0.013, 0.063)], "white", (0, 0.192, -0.192), "y", 12)
    egg(p, (0, 0.300, -0.218), (0.071, 0.068, 0.082), head, 11, 7)
    limb(p, [(0, 0.292, -0.285), (0, 0.280, -0.335), (0, 0.274, -0.372)], [(0.034, 0.026), (0.036, 0.014), (0.032, 0.009)], "blink", 8, 2)
    for s in (-1, 1):
        egg(p, (s * 0.058, 0.318, -0.258), (0.0105, 0.013, 0.013), "ink", 7, 5)
        limb(p, [(s * 0.112, 0.105, -0.095), (s * 0.140, 0.112, 0.045), (s * 0.105, 0.150, 0.205)], [(0.026, 0.050), (0.030, 0.068), (0.008, 0.012)],
             "steel" if name == "drake" else "od_plank", 8, 2)
    p.build(70)


# --- Strand -----------------------------------------------------------------------------------

def beach_chair():
    """Strandkorb: Korb mit gewölbter Haube, gestreifte Polster, ausgezogene Fußstützen."""
    p = Model("beach_chair")
    w = 1.24
    side = [(0.48, 0.0), (0.50, 0.62), (0.60, 0.80), (0.52, 1.52), (0.36, 1.66), (0.02, 1.70), (-0.24, 1.56), (-0.20, 0.98), (-0.40, 0.80), (-0.42, 0.0)]
    ob = slab(side, "wood", Z, Y, X, -w / 2, w / 2, 0.10, 4)
    # Sitzraum: von vorn offen
    cut(ob, slab([(0.30, 0.44), (0.43, 1.44), (0.20, 1.555), (-0.05, 1.56), (-0.70, 1.40), (-0.70, 0.44)], "od_plank", Z, Y, X, -w / 2 + 0.075, w / 2 - 0.075, 0.07, 4), "DIFFERENCE")
    soften(ob, 0.018, 2)
    p.skin([ob])
    for k in range(3):                                                         # Geflecht: waagerechte Ruten
        y = 0.11 + k * 0.125
        p.box((0, y, 0.035), (w + 0.018, 0.030, 0.93), "bark", 0.010, seg=1)
    n = 7                                                                      # Polster mit Streifen
    for k in range(n):
        x = (k - (n - 1) / 2) * (1.06 / n)
        mat = "tint" if k % 2 == 0 else "white"
        p.box((x, 0.505, -0.04), (1.06 / n, 0.12, 0.66), mat, 0.0)
        p.box((x, 0.985, 0.300), (1.06 / n, 0.86, 0.09), mat, 0.0, rot=(0.12, 0, 0))
    p.rod((-0.53, 0.505, -0.37), (0.53, 0.505, -0.37), 0.060, "white", 10, 0.02)
    for s in (-1, 1):
        p.box((s * 0.30, 0.17, -0.74), (0.44, 0.05, 0.62), "bark", 0.016, seg=1)       # Fußstützen
        p.box((s * 0.30, 0.245, -0.76), (0.42, 0.10, 0.52), "tint", 0.035, seg=2)
        p.cyl((s * (w / 2 + 0.004), 1.22, 0.24), 0.10, 0.020, "ink", "x", seg=18, r=0.0)   # Bullauge
        p.torus((s * (w / 2 + 0.010), 1.22, 0.24), 0.105, 0.018, "white", "x", 18, 6)
        p.rod((s * (w / 2 + 0.03), 0.66, -0.16), (s * (w / 2 + 0.03), 0.66, 0.16), 0.022, "white", 8, 0.004)
    p.build()


def parasol():
    """Sonnenschirm, schräg gestellt, mit Volant."""
    p = Model("parasol")
    tilt = 0.20
    p.rod((0, -0.25, 0), (0, 1.35, 0), 0.030, "white", 10, 0.0)
    with p.placed(move((0, 1.30, 0), roll=tilt)) as q:
        q.rod((0, 0, 0), (0, 0.98, 0), 0.025, "white", 10, 0.0)
        gores = 8
        for k in range(gores):
            a0 = k * math.tau / gores
            rows = []
            for r, y in ((0.03, 0.96), (0.40, 0.90), (0.80, 0.73), (1.12, 0.47)):
                row = []
                for m in range(5):
                    t = m / 4
                    a = a0 + t * math.tau / gores
                    dip = 1.0 - 0.055 * math.sin(math.pi * t) * (r / 1.12)       # Stoff spannt zwischen den Streben
                    row.append((math.cos(a) * r * dip, y - 0.045 * math.sin(math.pi * t) * (r / 1.12), math.sin(a) * r * dip))
                rows.append(row)
            hem = [(x * 1.004, y - 0.13 - 0.035 * math.sin(math.pi * m / 4), z * 1.004) for m, (x, y, z) in enumerate(rows[-1])]
            sheet(q, rows + [hem], 0.012, "tint" if k % 2 else "white")
            q.rod((0, 0.62, 0), (math.cos(a0) * 0.72, 0.755, math.sin(a0) * 0.72), 0.009, "steel", 4, 0.0)
        egg(q, (0, 1.00, 0), (0.035, 0.05, 0.035), "white", 8, 6)
    p.build()


def towel():
    """Badetuch mit Streifen, eine Ecke umgeschlagen; daneben Buch und Sonnencreme."""
    p = Model("towel")
    grid = []
    for i in range(13):
        z = -0.92 + i * 1.84 / 12
        grid.append([(x, 0.030 + 0.012 * math.sin(i * 1.7 + x * 5.0) + (0.05 if i == 0 and x > 0.3 else 0.0), z + (0.10 if i == 0 and x > 0.3 else 0.0))
                     for x in (-0.44, -0.22, 0.0, 0.22, 0.44)])
    sheet(p, grid, 0.022, "tint", mats=lambda i, j: "white" if i in (1, 3, 8, 10) else "tint")
    p.box((0.10, 0.075, 0.48), (0.24, 0.035, 0.32), "od_blue", 0.008, rot=(0, 0.4, 0), seg=1)
    p.box((0.10, 0.076, 0.48), (0.225, 0.026, 0.335), "white", 0.0, rot=(0, 0.4, 0))
    lathe_y(p, [(0.0, 0.0), (0.0, 0.035), (0.13, 0.038), (0.155, 0.020), (0.16, 0.022), (0.195, 0.022), (0.195, 0.0)], "blink", (0.60, 0.0, 0.18), 12)
    p.build()


def beach_ball():
    p = Model("beach_ball")
    r, n = 0.24, 6
    for k in range(n):
        a0 = k * math.tau / n
        rows = [[(r * math.sin(t * math.pi / 10) * math.cos(a0 + m * math.tau / n / 3), r + r * math.cos(t * math.pi / 10), r * math.sin(t * math.pi / 10) * math.sin(a0 + m * math.tau / n / 3))
                 for m in range(4)] for t in range(11)]
        bm = bmesh.new()
        vs = [[bm.verts.new(q) for q in row] for row in rows]
        for i in range(10):
            for j in range(3):
                bm.faces.new((vs[i][j], vs[i][j + 1], vs[i + 1][j + 1], vs[i + 1][j]))
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if sum((f.calc_center_median() - Vector((0, r, 0))).dot(f.normal) for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        p.merge(bm, ("white", "od_red", "white", "od_blue", "white", "tape")[k])
    p.build()


def sandcastle():
    """Sandburg in Form eines Rechenzentrums: Halle, Rack-Reihen, zwei Kühltürme, Wassergraben, Fähnchen."""
    p = Model("sandcastle")
    # Sockel aus aufgeschüttetem Sand
    base = []
    for r, y in ((1.16, -0.10), (1.05, 0.015), (0.96, 0.075), (0.88, 0.095)):
        base.append([(math.cos(a * math.tau / 28) * r * (1.10 + 0.04 * math.sin(a * 1.9)), y, math.sin(a * math.tau / 28) * r * (0.86 + 0.03 * math.cos(a * 2.3))) for a in range(28)])
    p.loft(base, "tint")
    y0 = 0.09
    p.box((-0.18, y0 + 0.15, 0.22), (0.98, 0.34, 0.50), "tint", 0.035)          # Halle
    p.box((-0.18, y0 + 0.345, 0.22), (0.86, 0.09, 0.38), "tint", 0.030)
    for k in range(4):                                                         # Lüfter auf dem Dach: Abdrücke einer Dose
        p.cyl((-0.48 + k * 0.20, y0 + 0.41, 0.22), 0.070, 0.05, "tint", "y", seg=14, r=0.010)
        p.cyl((-0.48 + k * 0.20, y0 + 0.434, 0.22), 0.045, 0.006, "od_scorch", "y", seg=12, r=0.0)
    p.box((-0.18, y0 + 0.10, -0.032), (0.15, 0.20, 0.012), "od_scorch", 0.0)    # Tor
    for k in range(5):
        if k != 2:
            p.box((-0.54 + k * 0.18, y0 + 0.20, -0.032), (0.075, 0.075, 0.010), "od_scorch", 0.0)
    for k in range(5):                                                         # Racks davor, mit Muscheln als Leuchten
        x = -0.62 + k * 0.215
        p.box((x, y0 + 0.12, -0.42), (0.150, 0.27, 0.13), "tint", 0.016)
        for j in range(4):
            p.box((x, y0 + 0.045 + j * 0.055, -0.487), (0.112, 0.020, 0.006), "od_scorch", 0.0)
        egg(p, (x + 0.040, y0 + 0.232, -0.487), (0.014, 0.012, 0.010), "od_bone" if k != 3 else "od_red", 7, 5)
    for x, z, s in ((0.60, 0.26, 1.0), (0.62, -0.22, 0.86)):                    # Kühltürme
        lathe_y(p, [(0.0, 0.0), (0.0, 0.225 * s), (0.16 * s, 0.180 * s), (0.34 * s, 0.140 * s), (0.46 * s, 0.140 * s), (0.56 * s, 0.158 * s),
                    (0.56 * s, 0.122 * s), (0.48 * s, 0.110 * s), (0.48 * s, 0.0)], "tint", (x, y0 - 0.01, z), 20)
        egg(p, (x + 0.05, y0 + 0.60 * s, z), (0.085, 0.055, 0.070), "white", 9, 6)          # Dampf aus Watte
        egg(p, (x - 0.04, y0 + 0.65 * s, z + 0.02), (0.070, 0.055, 0.065), "white", 9, 6)
    p.rod((-0.18, y0 + 0.36, 0.22), (-0.18, y0 + 0.86, 0.22), 0.011, "wood", 6, 0.0)
    flag = [[(-0.18 + u * 0.27, y0 + 0.84 - v * 0.17, 0.22 + 0.018 * math.sin(u * 7)) for v in (0, 1)] for u in (0, 0.33, 0.66, 1)]
    sheet(p, flag, 0.008, "od_red")
    # Eimer und Schaufel
    with p.placed(move((-0.98, 0.10, -0.62), yaw=0.5, pitch=1.35)) as q:
        lathe_y(q, [(0.0, 0.0), (0.0, 0.080), (0.19, 0.112), (0.20, 0.120), (0.20, 0.104), (0.03, 0.072), (0.03, 0.0)], "od_blue", (0, 0, 0), 16)
    p.rod((0.62, 0.05, -0.95), (0.92, 0.22, -0.90), 0.013, "od_red", 7, 0.0)
    with p.placed(move((0.56, 0.045, -0.96), yaw=0.16, roll=0.35)) as q:
        q.box((0, 0, 0), (0.17, 0.018, 0.12), "od_red", 0.008, seg=1)
    p.build()


def kite():
    """Lenkdrachen (Raute). Ursprung am Zaum, die Schauseite zeigt nach unten vorn."""
    p = Model("kite")
    pts = {"n": Vector((0, 0.80, 0.0)), "s": Vector((0, -1.05, 0.0)), "w": Vector((-0.68, 0.18, 0.10)), "e": Vector((0.68, 0.18, 0.10)), "c": Vector((0, 0.18, -0.06))}
    for a, b, mat in (("n", "w", "tint"), ("w", "s", "white"), ("s", "e", "tint"), ("e", "n", "white")):
        p.merge(tri(pts[a], pts[b], pts["c"], 0.014), mat)
    p.rod(pts["n"], pts["s"], 0.013, "ink", 5, 0.0)
    p.tube([pts["w"], pts["c"] + Vector((0, 0, 0.01)), pts["e"]], 0.013, "ink", 5)
    tail = [Vector((0.16 * math.sin(k * 0.9), -1.05 - k * 0.23, 0.12 * math.sin(k * 0.55))) for k in range(13)]
    p.tube(spline(tail, 2), 0.010, "ink", 4)
    for k in range(2, 13, 2):
        for s in (-1, 1):
            c = tail[k]
            p.merge(tri(c, c + Vector((s * 0.15, 0.085, 0.02)), c + Vector((s * 0.15, -0.085, -0.02)), 0.010), ("od_red", "tape", "od_blue")[(k // 2) % 3])
    p.build()


def tri(a, b, c, thick):
    bm = bmesh.new()
    n = (b - a).cross(c - a).normalized() * thick * 0.5
    hi = [bm.verts.new(q + n) for q in (a, b, c)]
    lo = [bm.verts.new(q - n) for q in (a, b, c)]
    bm.faces.new(hi)
    bm.faces.new(lo[::-1])
    for k in range(3):
        m = (k + 1) % 3
        bm.faces.new((hi[k], lo[k], lo[m], hi[m]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def build():
    dock()
    dock_end()
    gauge()
    rowboat()
    swan_boat()
    raft()
    lifebuoy()
    camp_chair()
    fishing()
    lean(0.78, duck, "duck", "od_fur", "od_fur", False)
    lean(0.78, duck, "drake", "od_bone", "od_green", True)
    beach_chair()
    parasol()
    towel()
    beach_ball()
    sandcastle()
    kite()
