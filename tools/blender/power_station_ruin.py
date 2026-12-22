"""Verfall des Kraftwerks: Efeu, Schutt, Graffiti, der Baum im Hallendach, das Auto des Werkleiters.

RuinOut und RuinIn sind nur in der Ruine zu sehen und schrumpfen während der Bauphase weg.
"""

import math
import random

from mathutils import Matrix, Vector

import swf_lib as lib
import power_station_parts as k
import power_station_shell as s
from power_station_parts import Part, beam, circle, flat, ivy, mural, round_wall, rubble, steps, stroke, tuft

F2 = s.FLOOR2


def arc_wall(fn, r):
    """Bogenlänge statt Winkel, damit Blätter und Malerei auf runden Wänden ihre Form behalten."""
    return lambda u, v, d: fn(u / r, v, d)


def tower_wall(at, face):
    """Schale eines Kühlturms: u = Meter nach rechts von der Blickrichtung face (Winkel), v = Höhe."""
    def fn(u, v, d):
        r = s.tower_r(v)
        a = face + u / r
        return Vector((at[0] + (r + d) * math.cos(a), v, at[1] - (r + d) * math.sin(a)))
    return fn


def build():
    outside()
    paint()
    inside()


def outside():
    p = Part("RuinOut")
    rng = random.Random(11)
    south = flat((s.X0, s.Z1), (s.X1, s.Z1))
    for u, h, w in ((2.0, 9.5, 1.4), (15.2, 7.0, 1.2), (25.0, 10.2, 1.8), (38.6, 9.0, 1.4)):
        ivy(p, south, (u, 0.0), rng, h, w * 1.5, 7, 0.25, 250)
    ivy(p, flat((s.X0, s.Z0), (s.X0, s.Z1)), (17.6, 0.0), rng, 9.0, 2.0, 5, 0.23, 190)
    east = flat((s.X1, s.Z1), (s.X1, s.Z0))
    ivy(p, east, (1.2, 0.0), rng, 11.0, 2.8, 9, 0.26, 340)
    ivy(p, east, (19.0, 0.0), rng, 7.5, 1.6, 6, 0.22, 220)
    ivy(p, flat((s.AX1, s.AZ0), (s.AX0, s.AZ0)), (14.0, 0.0), rng, 7.4, 2.4, 7, 0.22, 260)
    ivy(p, flat((s.AX1, s.Z0), (s.AX1, s.AZ0)), (9.0, 0.0), rng, 7.2, 1.8, 6, 0.22, 200)
    dome = arc_wall(round_wall(s.RC, s.RR), s.RR)
    for a, h, w in ((math.radians(62), 14.5, 3.0), (math.radians(118), 9.0, 2.0), (math.radians(196), 13.0, 3.0), (math.radians(300), 15.5, 3.4)):
        ivy(p, dome, (a * s.RR, 0.0), rng, h, w * 1.3, 9, 0.32, 300)
    for at, face, h in (((-34, -26), -1.9, 13.0), ((-34, -26), 0.4, 9.0), ((0, -26), -2.4, 11.0), ((0, -26), 0.5, 15.0)):
        ivy(p, tower_wall(at, face), (0.0, s.TOWER_BASE), rng, h, 6.0, 9, 0.4, 260)
    stack = lambda u, v, d: Vector((-15.0 + (1.75 + d) * math.cos(u / 1.7), v, 5.0 - (1.75 + d) * math.sin(u / 1.7)))
    ivy(p, stack, (-1.0, 1.8), rng, 13.0, 1.4, 6, 0.2, 200)
    # Schutt: Stücke der Kuppel, eingestürzte Mauerkrone, Ziegel am Tor
    rubble(p, (-27.0, 0, 42.4), 1.7, 26, rng, size=(0.25, 0.9))
    rubble(p, (20.0, 0, 41.6), 1.5, 16, rng, "nk_brick", (0.15, 0.45))
    rubble(p, (9.6, 0, 18.4), 1.4, 14, rng)
    rubble(p, (24.0, 0, -13.0), 1.2, 9, rng)
    # Gestrüpp in den Fugen und am Rand, Birken auf dem Hof
    for _ in range(150):
        x, z = rng.uniform(-46, 43), rng.uniform(-40, 43)
        if blocked(x, z):
            continue
        tuft(p, (x, 0, z), rng, rng.uniform(0.35, 0.95), 6, "nk_leaf")
    for x, z, h in TREES:
        birch(p, Vector((x, 0, z)), h, rng)
    for x, z, r in BUSHES:
        for _ in range(3):
            k.blob(p, (x + rng.uniform(-0.6, 0.6) * r, r * 0.5, z + rng.uniform(-0.6, 0.6) * r), r * rng.uniform(0.6, 0.9), rng, rng.choice(("nk_leaf", "nk_leaf_dark")), 0.85, 2)
    wreck(p, k.place((31.0, 0, 13.4), 0.16), rng)
    # umgestürzter Lampenmast, liegengebliebene Tonnen
    p.rod((26.6, 0.12, -0.6), (20.6, 0.14, -5.0), 0.075, "nk_rust", 8, 0.0)
    for x, z, a in ((26.0, 35.0, 0.0), (26.9, 35.6, 1.2), (16.4, 11.6, 0.4)):
        p.rod((x - 0.42 * math.cos(a), 0.31, z + 0.42 * math.sin(a)), (x + 0.42 * math.cos(a), 0.31, z - 0.42 * math.sin(a)), 0.31, "nk_rust", 14, 0.03)
    p.build(40)


TREES = [(-9.0, 2.0, 7.5), (25.4, 16.6, 6.0), (28.0, 40.0, 7.0), (3.6, 1.5, 5.0), (-25.0, 14.5, 6.5), (36.0, -3.0, 7.0), (17.5, -13.0, 6.0)]
BUSHES = [(-20.6, 41.8, 1.1), (24.2, 41.4, 1.2), (30.4, 42.0, 1.2), (24.0, 18.4, 0.9), (9.4, 13.0, 1.0), (-10.0, 12.5, 1.1), (-46.0, 20.0, 1.3), (39.4, 2.0, 1.3), (14.0, -20.0, 1.6), (-19.0, -36.0, 1.5), (-46.5, 38.0, 1.4)]


def blocked(x, z):
    """Wege und Gebäude bleiben frei von Gestrüpp."""
    if s.X0 - 0.4 < x < s.X1 + 0.4 and s.Z0 - 0.4 < z < s.Z1 + 0.4 or s.AX0 - 0.3 < x < s.AX1 + 0.3 and s.AZ0 - 0.3 < z < s.Z0:
        return True
    if math.hypot(x - s.RC[0], z - s.RC[1]) < s.RR + 0.6 or z < -30 and x > 0 or x > 34 and z < -14 or x > 31.5 and z > 31.5 or x > 14 and z < -34:
        return True
    return any(math.hypot(x - a, z + 26) < 13.6 for a in (-34, 0)) or x > 22 and 19.0 < z < 32.0


def birch(p, at, h, rng, lean=0.08):
    top = at + Vector((rng.uniform(-lean, lean) * h, h, rng.uniform(-lean, lean) * h))
    mid = at.lerp(top, 0.5) + Vector((0.12, 0, -0.1)) * h * 0.2
    pts = [at, mid, top]
    p.tube([at.lerp(mid, t) for t in steps(0, 1, 3)] + [mid.lerp(top, t) for t in steps(0.33, 1, 2)], 0.05 + h * 0.013, "nk_white", 7)
    for i in range(6):
        y = 0.12 + 0.12 * i
        q = pts[0].lerp(pts[1], y * 2) if y < 0.5 else pts[1].lerp(pts[2], y * 2 - 1)
        p.box(q + Vector((0.03, 0, 0)), (0.12 + h * 0.024, 0.05, 0.1 + h * 0.024), "nk_ink", 0.0, (0, rng.random() * 3, 0.2))
    for i in range(6):
        a = rng.random() * math.tau
        r = h * rng.uniform(0.05, 0.2)
        k.blob(p, top + Vector((math.cos(a) * r, -h * 0.28 + h * 0.36 * i / 5, math.sin(a) * r)), h * rng.uniform(0.12, 0.17), rng, rng.choice(("nk_leaf", "nk_leaf", "nk_leaf_dark")), 0.9, 2)


def wreck(p, xf, rng):
    """Dienstwagen des Werkleiters: platte Reifen, offene Haube, ein Busch als Beifahrer."""
    q = lib.Part("tmp")
    q.merge(lib.prism([(-2.1, 0.35), (2.1, 0.35), (2.15, 0.75), (1.95, 0.95), (0.95, 1.0), (0.45, 1.45), (-0.95, 1.48), (-1.45, 1.02), (-2.05, 0.98), (-2.15, 0.7)], (1, 0, 0), (0, 1, 0), (0, 0, 1), -0.82, 0.82), "nk_cream")
    for z in (-0.83, 0.83):
        q.merge(lib.prism([(0.8, 1.0), (0.4, 1.38), (-0.2, 1.4), (-0.2, 1.0)], (1, 0, 0), (0, 1, 0), (0, 0, 1), z - 0.012, z + 0.012), "nk_ink")
        q.merge(lib.prism([(-0.3, 1.0), (-0.3, 1.4), (-0.9, 1.4), (-1.3, 1.02)], (1, 0, 0), (0, 1, 0), (0, 0, 1), z - 0.012, z + 0.012), "nk_ink")
        for x in (-1.35, 1.35):
            q.cyl((x, 0.27, z), 0.33, 0.24, "nk_ink", "z", seg=14, r=0.04)
            q.cyl((x, 0.29, z * 1.12), 0.17, 0.06, "nk_rust", "z", seg=10, r=0.02)
        q.box((2.12, 0.72, z * 0.72), (0.08, 0.17, 0.3), "nk_white", 0.02)
        q.box((-2.1, 0.78, z * 0.78), (0.06, 0.14, 0.24), "nk_red", 0.02)
    q.box((2.14, 0.45, 0), (0.18, 0.16, 1.66), "nk_zinc", 0.04)
    q.box((-2.14, 0.45, 0), (0.18, 0.16, 1.66), "nk_zinc", 0.04)
    q.box((1.1, 1.42, 0), (0.05, 1.05, 1.5), "nk_rust", 0.02, (0, 0, -0.5))
    q.box((0.72, 1.22, 0), (0.62, 0.02, 1.36), "nk_ink", 0.0, (0, 0, -0.84))
    p.merge(q.bm, None, xf)
    for x, z, r in ((1.5, 0.1, 0.42), (-0.3, 0.2, 0.36), (-1.9, -0.7, 0.4)):
        k.blob(p, xf @ Vector((x, 1.05 if x < 1 else 0.98, z)), r, rng, "nk_leaf", 0.8, 2)


def paint():
    """Malerei der letzten Jahre. Die Schriftzüge dazu setzt world/power_station_signs.gd."""
    p = Part("Paint")
    # Kühlturm Ost, zum Tor hin: „Line goes up“
    t = tower_wall((0.0, -26.0), -0.72)
    axis = [(q, "nk_ink") for q in stroke([(-4.6, 14.6), (-4.6, 7.2), (4.8, 7.2)], 0.28)]
    curve = [(-4.2, 7.9), (-2.8, 8.8), (-1.9, 8.3), (-0.4, 10.6), (0.5, 9.9), (2.6, 14.0)]
    line = [(q, "nk_red") for q in stroke(curve, 0.62)] + [([(1.5, 13.7), (3.9, 13.1), (3.3, 15.6)], "nk_red")]
    drop = [(q, "nk_blue") for q in stroke([(3.4, 13.2), (3.7, 10.0), (4.4, 7.6)], 0.34)]
    mural(p, t, [([(x * 1.25, y * 1.25 + 4.6) for x, y in q], m) for q, m in axis + drop + line], 0.03, 0.9)
    # Kühlturm West, zum Hof hin: ein sehr zufriedener Blob mit Krone
    b = tower_wall((-34.0, -26.0), -1.15)
    face = [(circle((0, 11.0), 3.5, 26, 0.95), "nk_orange"), (circle((0, 10.2), 2.3, 22, 0.8), "nk_rail")]
    for x in (-1.25, 1.25):
        face += [(circle((x, 12.0), 0.74, 16), "nk_white"), (circle((x + 0.14, 11.9), 0.4, 12), "nk_ink")]
    face += [(circle((0, 10.9), 1.3, 14, 0.8, math.pi, math.tau), "nk_ink"), (circle((0, 10.35), 0.6, 10, 0.55, math.pi, math.tau), "nk_red")]
    face += [([(-2.2, 14.0), (-2.7, 16.4), (-1.2, 15.2), (0.0, 17.0), (1.2, 15.2), (2.7, 16.4), (2.2, 14.0)], "nk_brand_b")]
    mural(p, b, [([(x, y + 5.0) for x, y in q], m) for q, m in face], 0.03, 0.9)
    # Südwand der Halle: Roboter, Rakete, Herz aus Platinen
    south = flat((s.X0, s.Z1), (s.X1, s.Z1))
    u, v = 17.4, 0.0
    robot = [([(u - 0.9, 0.5), (u + 0.9, 0.5), (u + 0.9, 1.9), (u - 0.9, 1.9)], "nk_blue"), ([(u - 0.65, 0.95), (u + 0.65, 0.95), (u + 0.65, 1.65), (u - 0.65, 1.65)], "nk_ink")]
    robot += [(circle((u - 0.3, 1.36), 0.15, 10), "nk_brand_a"), (circle((u + 0.3, 1.36), 0.15, 10), "nk_brand_a"), ([(u - 0.05, 1.9), (u + 0.05, 1.9), (u + 0.05, 2.25), (u - 0.05, 2.25)], "nk_ink"), (circle((u, 2.3), 0.13, 10), "nk_red")]
    robot += [(q, "nk_white") for q in stroke([(u - 0.4, 0.78), (u + 0.4, 0.78)], 0.1)]
    mural(p, south, robot, 0.02)
    u = 37.4
    rocket = [([(u - 0.45, 0.7), (u + 0.45, 0.7), (u + 0.5, 1.5), (u + 0.25, 2.1), (u, 2.45), (u - 0.25, 2.1), (u - 0.5, 1.5)], "nk_white"), (circle((u, 1.6), 0.2, 12), "nk_brand_a"), ([(u - 0.45, 0.7), (u - 0.95, 0.5), (u - 0.48, 1.25)], "nk_red"), ([(u + 0.45, 0.7), (u + 0.48, 1.25), (u + 0.95, 0.5)], "nk_red"), ([(u - 0.35, 0.7), (u - 0.2, 0.2), (u, 0.45), (u + 0.2, 0.2), (u + 0.35, 0.7)], "nk_orange")]
    mural(p, south, rocket, 0.02)
    # Reaktorhalle: Smiley über dem Becken (innen, gegenüber dem Eingang)
    inner = lambda a, v, d: Vector((s.RC[0] - (s.RR - s.RT - d) * math.cos(a / 11.0), v, s.RC[1] - (s.RR - s.RT - d) * math.sin(a / 11.0)))
    smile = [(circle((0, 4.0), 1.9, 24), "nk_brand_b"), (circle((-0.65, 4.55), 0.28, 10, 1.5), "nk_ink"), (circle((0.65, 4.55), 0.28, 10, 1.5), "nk_ink")]
    smile += [(q, "nk_ink") for q in stroke([(1.15 * math.cos(a), 3.85 + 1.1 * math.sin(a)) for a in steps(math.radians(200), math.radians(340), 7)], 0.2)]
    mural(p, inner, smile, 0.07)
    p.build()


def inside():
    p = Part("RuinIn")
    rng = random.Random(23)
    # der Baum, der durch das Dach gewachsen ist
    at = Vector((8.8, 0, 36.7))
    rubble(p, (at.x, 0, at.z), 1.7, 30, rng, "nk_roof", (0.2, 0.75), 0.3)
    way = [at, at + Vector((0.3, 3.0, -0.3)), at + Vector((0.1, 6.5, -1.0)), at + Vector((0.7, 10.0, -1.9)), at + Vector((1.0, 13.2, -2.3))]
    p.tube([way[0]] + [a.lerp(b, t) for a, b in zip(way, way[1:]) for t in (0.5, 1.0)], 0.24, "nk_bark", 8)
    for i, (y, a, ln) in enumerate(((5.0, 0.4, 1.9), (6.4, 2.9, 2.0), (7.6, 4.6, 1.6), (9.0, 1.6, 1.5))):
        q = way[2].lerp(way[3], (y - 6.5) / 3.5) if y > 6.5 else way[1].lerp(way[2], (y - 3.0) / 3.5)
        tip = q + Vector((math.cos(a) * ln, 0.9, math.sin(a) * ln))
        p.tube([q, q.lerp(tip, 0.5) + Vector((0, 0.15, 0)), tip], 0.08, "nk_bark", 6)
        k.blob(p, tip, 0.95, rng, "nk_leaf", 0.75, 2)
        k.blob(p, tip + Vector((0.5, 0.35, 0.2)), 0.65, rng, "nk_leaf_dark", 0.75, 2)
    top = way[-1]
    for i in range(13):
        a, r = i * 2.4, 0.55 * math.sqrt(i)
        k.blob(p, top + Vector((math.cos(a) * r * 1.25, 2.6 - 0.24 * i + rng.uniform(-0.3, 0.3) + 0.6, math.sin(a) * r * 1.25)), rng.uniform(1.1, 1.7), rng, rng.choice(("nk_leaf", "nk_leaf", "nk_leaf_dark")), 0.85, 2)
    for a in range(5):
        q = at + Vector((math.cos(a * 1.3), 0, math.sin(a * 1.3))) * 0.9
        p.tube([at + Vector((0, 0.5, 0)), at.lerp(q, 0.6) + Vector((0, 0.18, 0)), q], 0.09, "nk_bark", 6)
    # herabgestürzter Binder und Dachstücke, auch auf dem Generator
    beam(p, (12.3, 12.2, 34.6), (14.6, 0.1, 37.0), "nk_rust", 0.24, 0.36)
    beam(p, (7.5, 11.6, 32.0), (9.0, 4.95, 33.2), "nk_rust", 0.12, 0.12)
    for _ in range(9):
        p.box((rng.uniform(7.4, 12), 4.3 + rng.random() * 0.3, rng.uniform(31.2, 32.8)), (rng.uniform(0.3, 1.0), 0.14, rng.uniform(0.3, 0.8)), "nk_roof", 0.0, (rng.uniform(-0.4, 0.4), rng.random() * 3, rng.uniform(-0.3, 0.3)))
    vines(p, rng, [s.roof_fn(x, v, -0.2) for x, v in ((7.6, 0.22), (9.0, 0.45), (10.6, 0.45), (12.4, 0.3), (12.4, 0.42), (7.5, 0.4))], (2.0, 5.0))
    # Kuppel: Brocken am Becken, Ranken aus dem Loch
    c = Vector((s.RC[0], 0, s.RC[1]))
    rubble(p, (c.x + 3.0, 0, c.z + 8.2), 1.5, 22, rng, size=(0.25, 0.8))
    rubble(p, (c.x - 7.8, 0, c.z + 3.6), 1.0, 12, rng, size=(0.2, 0.5))
    vines(p, rng, [s.dome_fn(math.radians(a), math.radians(v), -0.6) for a, v in ((264, 34), (270, 26), (281, 26), (292, 26), (305, 26), (316, 28), (320, 42), (300, 64))], (3.0, 7.5))
    # Papier, Farn und Moos
    for x0, x1, z0, z1, y, n in ((-7, 6, 11, 19.6, F2 + 0.02, 34), (-16, 20, 21.5, 28.5, 0.04, 40), (-7, 6, 11, 21, 0.06, 18), (-41, -23, 23, 37, 0.05, 22)):
        for _ in range(n):
            x, z = rng.uniform(x0, x1), rng.uniform(z0, z1)
            if y < 0.055 and x < -20 and math.hypot(x - c.x, z - c.z) < 6.6:
                continue
            p.box((x, y + rng.random() * 0.015, z), (0.21, 0.004, 0.3), "nk_paper", 0.0, (rng.uniform(-0.08, 0.08), rng.random() * 3, rng.uniform(-0.08, 0.08)))
    for _ in range(46):
        a, r = rng.random() * math.tau, rng.uniform(1.2, 3.4)
        q = at + Vector((math.cos(a) * r * 1.4, 0, math.sin(a) * r * 0.8))
        if 35.3 < q.z < 39.3:
            tuft(p, q, rng, rng.uniform(0.3, 0.8), 6)
    for _ in range(40):
        a, r = math.radians(rng.uniform(240, 330)), rng.uniform(7.0, 10.8)
        tuft(p, c + Vector((math.cos(a) * r, 0, -math.sin(a) * r)), rng, rng.uniform(0.3, 0.7), 6)
    ivy(p, lambda u, v, d: Vector((u, v, s.Z1 - s.WALL - d)), (5.6, 0.0), rng, 9.0, 1.6, 5, 0.18, 150)
    ivy(p, lambda u, v, d: Vector((s.X0 + s.WALL + d, v, u)), (38.6, 0.0), rng, 7.5, 1.0, 4, 0.18, 100)
    ivy(p, lambda u, v, d: Vector((s.AX0 + 0.3 + d, v, u)), (10.9, F2), rng, 3.6, 0.8, 4, 0.13, 90)
    # Nest auf der Fensterbank
    k.turned(p, [(0.1, 0.0), (0.2, 0.05), (0.21, 0.13), (0.15, 0.13), (0.1, 0.05), (0.0, 0.04)], "nk_bark", (1.0, F2 + 0.9, 10.75), 12)
    for x, z in ((0.96, 10.72), (1.05, 10.74), (1.0, 10.81)):
        k.blob(p, (x, F2 + 0.985, z), 0.045, rng, "nk_white", 0.85, 1)
    p.build(40)


def vines(p, rng, roots, length):
    for q in roots:
        for _ in range(2):
            a = q + Vector((rng.uniform(-0.25, 0.25), 0, rng.uniform(-0.25, 0.25)))
            h = rng.uniform(*length)
            pts = [a + Vector((math.sin(t * 5 + a.x) * 0.12, -h * t, math.cos(t * 4 + a.z) * 0.12)) for t in steps(0, 1, 7)]
            p.tube(pts, 0.022, "nk_bark", 4)
            for b, e in zip(pts, pts[1:]):
                for _ in range(4):
                    m = b.lerp(e, rng.random())
                    k.tuft(p, m, rng, 0.16, 1, "nk_leaf")
