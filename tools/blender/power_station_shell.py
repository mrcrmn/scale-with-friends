"""Außenbau des Kraftwerks: Kühlturm, Turbinenhalle mit Leitstand, Reaktorgebäude, Schornstein, Rohrbrücke,
Trafos, Tor und Hof. Koordinaten: Godot, Ursprung wie PowerStation (Norden −Z, Tor bei +X). Der Kühlturm hat
seinen Ursprung in seiner Mitte und wird zweimal aufgestellt. Maße stehen auch in world/power_station_plan.gd.
"""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import power_station_parts as k
from power_station_parts import GLASS, Part, beam, collar, flat, frame, grid, pipe, railing, round_wall, steps, turned

# --- Maße ---------------------------------------------------------------------------------------------
X0, X1, Z0, Z1 = -18.0, 22.0, 20.0, 40.0      # Turbinenhalle außen
EAVES, RISE, WALL = 10.5, 3.4, 0.4
BAY = 5.0
AX0, AX1, AZ0 = -8.0, 7.0, 10.0               # Anbau mit Leitstand (oben) und Pausenecke (unten)
FLOOR2, ROOF2 = 3.6, 7.5
GATE = (27.0, 33.0, 5.2)                      # Hallentor im Ostgiebel: z von, z bis, Höhe
RC, RR, RT, RH = (-32.0, 30.0), 12.0, 0.6, 17.0   # Reaktor: Mitte, Radius, Wandstärke, Höhe bis zur Kuppel
DOME = 11.0
TOWER_H, TOWER_BASE = 42.0, 5.0
HOLE = (7.4, 12.6, 0.20, 0.46)                # Loch im Hallendach (x, x, Anteil von Süd nach Nord)
DOME_HOLE = (math.radians(262), math.radians(322), math.radians(24), math.radians(66))
SOUTH = [(b * BAY + X0 + 0.8, b * BAY + X0 + 4.2) for b in range(8)]     # Fenster der Südwand (x)
SILL, HEAD = 3.0, 9.2
NORTH = [0, 1, 5, 7]                          # Felder der Nordwand mit Fenster (6: Rohre, 2–4: Anbau)


def tower_r(y):
    return 8.2 * math.sqrt(1.0 + ((y - 31.0) / 21.1) ** 2)


def arc(z):
    s = (z - 30.0) / 10.6
    return EAVES + RISE * max(0.0, 1.0 - s * s)


def roof_fn(u, v, d):
    z = 40.6 - 21.2 * v
    return Vector((u, arc(z) + 0.12 + d, z))


def dome_fn(u, v, d):
    return Vector((RC[0] + (RR + 0.05 + d) * math.cos(v) * math.cos(u), RH + (DOME + d) * math.sin(v), RC[1] - (RR + 0.05 + d) * math.cos(v) * math.sin(u)))


def build():
    tower()
    hall()
    hall_glass()
    reactor()
    stack()
    bridge()
    yard()
    gate()
    lines()


# --- Kühlturm --------------------------------------------------------------------------------------------

def tower():
    p = Part("Tower")
    fn = lambda u, v, d: Vector(((tower_r(v) + d) * math.cos(u), v, -(tower_r(v) + d) * math.sin(u)))
    vs = [TOWER_BASE, 6.2] + steps(8.5, 33.0, 9) + [35.0, 36.4, 38.0, 39.4, 41.2, TOWER_H]
    grid(p, fn, steps(0, math.tau, 48), vs, t=0.45, inner="nk_shell", caps="vV", skins=((35.0, 36.4, "nk_red"), (38.0, 39.4, "nk_red")))
    for y, w in ((TOWER_BASE + 0.25, 0.7), (TOWER_H - 0.2, 0.55)):                     # Ringbalken unten und oben
        r = tower_r(y)
        turned(p, [(r - 0.1, y - w / 2), (r + 0.32, y - w / 2 + 0.08), (r + 0.32, y + w / 2 - 0.08), (r - 0.1, y + w / 2)], "nk_shell", seg=48)
    n = 20
    for i in range(n):
        a = math.tau * i / n
        foot = Vector((13.9 * math.cos(a), 0.0, -13.9 * math.sin(a)))
        p.box(foot + Vector((0, 0.18, 0)), (1.0, 0.5, 1.0), "nk_shell", 0.08, (0, a, 0))
        for s in (-1, 1):
            b = a + s * math.pi / n * 0.96
            p.rod(foot + Vector((0, 0.3, 0)), (12.95 * math.cos(b), TOWER_BASE + 0.1, -12.95 * math.sin(b)), 0.27, "nk_shell", 8, 0.0)
    turned(p, [(12.4, 0.03), (0.0, 0.03)], "nk_floor", seg=40)                          # Tasse, begehbar
    turned(p, [(12.9, 0.0), (12.9, 0.05), (12.4, 0.05), (12.4, 0.0)], "nk_shell", seg=40)
    turned(p, [(1.7, 0.0), (1.7, 5.6), (2.4, 6.4), (2.4, 6.9), (0.0, 6.9)], "nk_shell", seg=20)     # Verteiler in der Mitte
    for i in range(10):
        a = math.tau * (i + 0.5) / 10
        d = Vector((math.cos(a), 0, -math.sin(a)))
        p.rod(d * 2.2 + Vector((0, 6.6, 0)), d * 12.1 + Vector((0, 6.6, 0)), 0.24, "nk_pipe", 8, 0.0)
        for r in (4.2, 6.4, 8.6, 10.6):
            p.cyl(d * r + Vector((0, 6.25, 0)), 0.16, 0.3, "nk_dark", seg=6, r=0.0)
    # Wartungssteg unter der Banderole
    y = 34.2
    r = tower_r(y)
    turned(p, [(r, y - 0.16), (r + 1.1, y - 0.16), (r + 1.1, y), (r, y)], "nk_dark", seg=48)
    ring = [Vector(((r + 1.05) * math.cos(a), y, -(r + 1.05) * math.sin(a))) for a in steps(0, math.tau, 24)]
    railing(p, ring, "nk_rail", 1.1, 9.0, 0.045)
    for i in range(6):                                                                 # Warnleuchten
        a = math.tau * i / 6
        p.cyl(((tower_r(TOWER_H) + 0.1) * math.cos(a), TOWER_H + 0.3, -(tower_r(TOWER_H) + 0.1) * math.sin(a)), 0.2, 0.5, "nk_l_beacon", seg=8, r=0.04)
    p.build(40)


# --- Turbinenhalle ---------------------------------------------------------------------------------------

def hall():
    p = Part("Hall")
    inner, band = "nk_wall", ((0.0, 1.5, "nk_wainscot"),)
    low = ((0.0, 2.6, "nk_brick"),)
    # Südwand
    south = flat((X0, Z1), (X1, Z1))
    holes = [(a - X0, b - X0, SILL, HEAD) for a, b in SOUTH]
    grid(p, south, [0, 40], [0, EAVES], holes, WALL, "nk_shell", inner, bands=band, skins=low)
    for a, b in SOUTH:
        frame(p, south, a - X0, b - X0, SILL, HEAD, 3, 5)
        p.box(((a + b) / 2, SILL - 0.08, Z1 + 0.1), (b - a + 0.3, 0.16, 0.34), "nk_shell", 0.03)
    # Nordwand: Öffnungen zum Anbau, Seitentür, Rohrdurchführungen
    north = flat((X1, Z0), (X0, Z0))
    u = lambda x: X1 - x
    holes = [(u(b * BAY + X0 + 4.2), u(b * BAY + X0 + 0.8), SILL if b else 3.3, HEAD) for b in NORTH]
    holes += [(u(6.4), u(-7.4), 0.0, 3.05), (u(4.4), u(-7.0), 4.2, 6.9), (u(6.5), u(5.1), FLOOR2, 5.95), (u(-14.8), u(-16.2), 0.0, 2.45)]
    grid(p, north, [0, 40], [0, EAVES], holes, WALL, "nk_shell", inner, bands=band, skins=low)
    for b in NORTH:
        frame(p, north, u(b * BAY + X0 + 4.2), u(b * BAY + X0 + 0.8), SILL if b else 3.3, HEAD, 3, 5)
    frame(p, north, u(4.4), u(-7.0), 4.2, 6.9, 5, 1, "nk_dark", 0.09, 0.16, -0.2, 0.12)
    # Giebel: Ost mit Tor und großem Fenster, West mit Durchgang zum Reaktor
    east, west = flat((X1, Z1), (X1, Z0)), flat((X0, Z0), (X0, Z1))
    grid(p, east, [0, 20], [0, EAVES], [(Z1 - GATE[1], Z1 - GATE[0], 0.0, GATE[2]), (4.0, 16.0, 7.0, 9.9)], WALL, "nk_shell", inner, bands=band, skins=low)
    frame(p, east, 4.0, 16.0, 7.0, 9.9, 8, 2)
    grid(p, west, [0, 20], [0, EAVES], [(8.8, 11.2, 0.0, 2.9)], WALL, "nk_shell", inner, bands=band)
    for fn, z in ((east, lambda a: Z1 - a), (west, lambda a: Z0 + a)):
        top = lambda a, v, d, fn=fn, z=z: fn(a, EAVES + v * (arc(z(a)) - EAVES + 0.02), d)
        grid(p, top, steps(0, 20, 16), [0, 1], (), WALL, "nk_shell", inner)
    # Tonnendach mit Loch für die Ruine, Rippen außen, Lichtband auf dem First
    grid(p, roof_fn, steps(X0 - 0.5, X1 + 0.5, 8), steps(0, 1, 18), [HOLE], 0.22, "nk_roof", "nk_wall", caps="uUvV")
    for i in range(9):
        x = X0 + i * BAY
        for a, b in zip(steps(0, 1, 18), steps(0, 1, 18)[1:]):                            # Bogenbinder innen
            q0, q1 = roof_fn(x, a, -0.42), roof_fn(x, b, -0.42)
            if 20.35 < q0.z < 39.75 or 20.35 < q1.z < 39.75:
                q0.z, q1.z = min(max(q0.z, 20.35), 39.65), min(max(q1.z, 20.35), 39.65)
                beam(p, q0, q1, "nk_steel", 0.24, 0.36)
        if 0 < i < 8:
            beam(p, (x, EAVES - 0.1, 20.4), (x, EAVES - 0.1, 39.6), "nk_steel", 0.1, 0.12)                  # Zugband
            for z in (25.0, 30.0, 35.0):
                beam(p, (x, EAVES - 0.1, z), (x, arc(z) - 0.4, z), "nk_steel", 0.08, 0.08)
        for z, s in ((Z1, 1), (Z0, -1)):                                                    # Pfeiler außen und innen
            if s < 0 and AX0 - 0.1 < x < AX1 + 0.1:
                continue
            p.box((x, EAVES / 2, z + s * 0.2), (0.9, EAVES + 0.3, 0.5), "nk_shell", 0.08)
            p.box((x, EAVES + 0.02, z + s * 0.25), (1.15, 0.5, 0.75), "nk_shell", 0.08)
        for z in (Z1 - 0.62, Z0 + 0.62):
            if z < 30 and AX0 - 0.1 < x < AX1 + 0.1:
                p.box((x, 9.4, z), (0.4, 2.2, 0.44), "nk_steel", 0.04)
            else:
                p.box((min(max(x, X0 + 0.6), X1 - 0.6), 5.2, z), (0.4, 10.4, 0.44), "nk_steel", 0.04)
    for z in (21.35, 38.65):                                                               # Kranbahn
        beam(p, (X0 + 0.4, 8.7, z), (X1 - 0.4, 8.7, z), "nk_steel", 0.34, 0.5)
        beam(p, (X0 + 0.4, 8.99, z), (X1 - 0.4, 8.99, z), "nk_dark", 0.1, 0.08)
    for s in (0, 1):                                                                        # Traufe mit Rinne und Fallrohren
        z = 40.75 if s == 0 else 19.25
        p.rod((X0 - 0.6, EAVES + 0.06, z), (X1 + 0.6, EAVES + 0.06, z), 0.17, "nk_zinc", 8, 0.0)
        for x in (X0 + 0.7, X0 + 20.6, X1 - 0.75):
            if s == 1 and AX0 < x < AX1:
                continue
            p.rod((x, 0.1, z - (0.5 if s == 0 else -0.5)), (x, EAVES, z - (0.5 if s == 0 else -0.5)), 0.08, "nk_zinc", 8, 0.0)
    ridge(p)
    # Tor: Führung, Kasten, Rampe, Leuchten, Vordach
    for z in (GATE[0] - 0.22, GATE[1] + 0.22):
        p.box((X1 + 0.12, GATE[2] / 2, z), (0.5, GATE[2] + 0.2, 0.44), "nk_rail", 0.05)
        p.box((X1 + 0.75, 0.5, z), (0.35, 1.0, 0.35), "nk_rail", 0.08)
    p.box((X1 + 0.2, GATE[2] + 0.42, 30.0), (0.75, 0.8, 7.0), "nk_steel", 0.1)
    p.box((X1 + 0.9, GATE[2] + 0.95, 30.0), (2.0, 0.16, 8.4), "nk_roof", 0.05)
    for z in (26.2, 33.8):
        beam(p, (X1 + 0.1, GATE[2] + 0.2, z), (X1 + 1.8, GATE[2] + 0.88, z), "nk_steel", 0.1, 0.1)
    for z in (23.4, 36.6):
        wall_lamp(p, (X1 + 0.02, 3.6, z), (1, 0, 0))
    for x in (-15.5, -5.5, 4.5, 14.5):
        wall_lamp(p, (x - 2.5 + 0.0, 10.0, Z1 + 0.45), (0, 0, 1))
    for z0 in (22.2, 35.6):                                                                 # Lüftungsgitter
        louver(p, (X1 + 0.03, 1.5, z0 + 0.6), (1, 0, 0), 1.6, 1.2)
    p.box((-15.5, 2.62, Z0 - 0.45), (2.0, 0.12, 0.95), "nk_roof", 0.03)                    # Vordach der Seitentür
    p.box((-15.5, 2.52, Z0 - 0.02), (1.7, 0.14, 0.12), "nk_dark", 0.0)
    for x in (13.2, 15.0):                                                                  # Kragen der Rohrdurchführungen
        collar(p, (x, 5.2, Z0 - 0.08), (0, 0, 1), 1.0, "nk_dark", 0.3, 18)
    south_side(p)
    annex(p)
    p.build(38)
    q = Part("HallPatch")                                                                   # verschließt das Loch im Dach
    grid(q, roof_fn, [HOLE[0], (HOLE[0] + HOLE[1]) / 2, HOLE[1]], steps(HOLE[2], HOLE[3], 5), (), 0.22, "nk_roof", "nk_wall")
    q.build(38)


def ridge(p):
    """Laterne auf dem First: Lichtband mit eigenem Dach, nachts die Leuchtlinie der Halle."""
    a, b = X0 + 3.0, X1 - 3.0
    p.box(((a + b) / 2, 14.0, 30.0), (b - a, 0.5, 3.4), "nk_steel", 0.05)
    p.box(((a + b) / 2, 14.6, 30.0), (b - a - 0.3, 0.9, 2.9), "nk_l_window", 0.0)
    for i in range(15):
        x = a + 0.15 + (b - a - 0.3) * i / 14
        for z in (28.5, 31.5):
            p.box((x, 14.6, z), (0.14, 0.95, 0.14), "nk_steel", 0.0)
    bm = lib.prism([(27.9, 15.0), (32.1, 15.0), (31.7, 15.35), (30.0, 15.75), (28.3, 15.35)], (0, 0, 1), (0, 1, 0), (1, 0, 0), a - 0.3, b + 0.3)
    p.merge(bm, "nk_roof")
    for x in (-10.0, -2.0, 6.0, 14.0):                                                      # Dachlüfter
        turned(p, [(0.55, 15.5), (0.55, 16.2), (0.85, 16.3), (0.85, 16.75), (0.3, 17.05), (0.0, 17.05)], "nk_zinc", (x, 0, 30.0), 14)


def wall_lamp(p, at, n):
    at, n = Vector(at), Vector(n)
    s = Vector((n.z, 0, -n.x))
    p.rod(at, at + n * 0.5 + Vector((0, 0.12, 0)), 0.04, "nk_dark", 6, 0.0)
    p.box(at + n * 0.55, (abs(s.x) * 0.5 + abs(n.x) * 0.4, 0.14, abs(s.z) * 0.5 + abs(n.z) * 0.4), "nk_dark", 0.04)
    p.box(at + n * 0.55 - Vector((0, 0.09, 0)), (abs(s.x) * 0.4 + abs(n.x) * 0.3, 0.06, abs(s.z) * 0.4 + abs(n.z) * 0.3), "nk_l_lamp", 0.0)


def louver(p, at, n, w, h):
    at, n = Vector(at), Vector(n)
    s = Vector((n.z, 0, -n.x))
    p.box(at, (abs(s.x) * w + abs(n.x) * 0.12, h, abs(s.z) * w + abs(n.z) * 0.12), "nk_dark", 0.02)
    for i in range(6):
        p.box(at + n * 0.08 + Vector((0, -h / 2 + (i + 0.5) * h / 6, 0)), (abs(s.x) * (w - 0.12) + abs(n.x) * 0.1, 0.05, abs(s.z) * (w - 0.12) + abs(n.z) * 0.1), "nk_zinc", 0.0)


def south_side(p):
    """Südseite: Kabeltrasse, Schaltkästen, Rohrschlange, Notausgang (zu)."""
    p.box((-5.5, 1.2, Z1 + 0.06), (1.2, 2.35, 0.14), "nk_steel", 0.03)
    p.box((-5.5, 2.75, Z1 + 0.3), (1.9, 0.14, 0.7), "nk_roof", 0.03)
    p.box((-5.05, 1.15, Z1 + 0.17), (0.08, 0.3, 0.1), "nk_rail", 0.02)
    for x, w, h, m in ((8.4, 1.1, 1.9, "nk_steel"), (9.7, 1.1, 1.9, "nk_steel"), (11.0, 0.9, 1.3, "nk_zinc")):
        p.box((x, 0.15 + h / 2, Z1 + 0.42), (w, h, 0.6), m, 0.05)
        p.box((x, 0.15 + h * 0.75, Z1 + 0.74), (w * 0.5, 0.2, 0.03), "nk_dark", 0.0)
        p.box((x - w * 0.32, 0.15 + h * 0.5, Z1 + 0.74), (0.05, 0.22, 0.05), "nk_dark", 0.0)
    pipe(p, [(-17.2, 0.6, Z1 + 0.75), (-8.0, 0.6, Z1 + 0.75), (-8.0, 2.2, Z1 + 0.75), (3.0, 2.2, Z1 + 0.75), (3.0, 0.0, Z1 + 0.75)], 0.16, "nk_cold", seg=10)
    pipe(p, [(-17.2, 1.1, Z1 + 0.6), (-8.6, 1.1, Z1 + 0.6), (-8.6, 2.65, Z1 + 0.6), (4.0, 2.65, Z1 + 0.6), (4.0, 0.0, Z1 + 0.6)], 0.11, "nk_hot", seg=10)


def annex(p):
    """Leitstand auf Stützen: unten Pausenecke, offen zur Halle, oben das Fenster in die Halle und nach Norden."""
    t = 0.3
    n = flat((AX1, AZ0), (AX0, AZ0))
    grid(p, n, [0, 15], [0, ROOF2], [(1.0, 14.0, 4.7, 6.7)], t, "nk_shell", "nk_wall", bands=((0.0, 1.4, "nk_wainscot"), (FLOOR2, 4.7, "nk_wainscot")), skins=((0.0, 3.0, "nk_brick"),))
    frame(p, n, 1.0, 14.0, 4.7, 6.7, 7, 1, "nk_steel", 0.1, 0.16, -0.14, 0.12)
    for a, b in (((AX0, AZ0), (AX0, Z0)), ((AX1, Z0), (AX1, AZ0))):
        grid(p, flat(a, b), [0, 10], [0, ROOF2], [(3.5, 6.5, 4.9, 6.7)], t, "nk_shell", "nk_wall", bands=((0.0, 1.4, "nk_wainscot"), (FLOOR2, 4.7, "nk_wainscot")), skins=((0.0, 3.0, "nk_brick"),))
        frame(p, flat(a, b), 3.5, 6.5, 4.9, 6.7, 2, 1, "nk_steel", 0.1, 0.16, -0.14, 0.12)
    p.box((-0.5, FLOOR2 - 0.16, 15.15), (14.6, 0.3, 9.9), "nk_shell", 0.0)
    p.box((-0.5, FLOOR2 - 0.005, 15.15), (14.5, 0.02, 9.9), "nk_lino", 0.0)
    p.box((-0.5, ROOF2 - 0.12, 15.0), (15.0, 0.24, 10.0), "nk_shell", 0.0)
    p.box((-0.5, ROOF2 + 0.12, 14.7), (16.2, 0.3, 10.9), "nk_roof", 0.08)
    p.box((-0.5, FLOOR2 - 0.2, AZ0 - 0.12), (15.4, 0.4, 0.3), "nk_red", 0.05)                       # Band wie an den Türmen
    for x in (-5.5, 1.5):
        p.box((x, ROOF2 + 0.75, 15.0), (1.8, 1.0, 1.4), "nk_zinc", 0.08)
        p.cyl((x, ROOF2 + 1.32, 15.0), 0.5, 0.16, "nk_dark", seg=16)
    p.rod((4.8, ROOF2, 12.0), (4.8, ROOF2 + 5.0, 12.0), 0.05, "nk_zinc", 6, 0.0)
    for i, w in enumerate((1.6, 1.2, 0.8)):
        p.rod((4.8 - w / 2, ROOF2 + 3.2 + i * 0.7, 12.0), (4.8 + w / 2, ROOF2 + 3.2 + i * 0.7, 12.0), 0.025, "nk_zinc", 5, 0.0)
    p.cyl((4.8, ROOF2 + 5.05, 12.0), 0.09, 0.2, "nk_l_beacon", seg=8)


def hall_glass():
    """Scheiben: „GlassNew“ alle ganz; „GlassOld“ Scherben, Lücken und Bretter. Dazu Anbau und Leitstand."""
    rng = random.Random(5)
    new, old, boards = Part("GlassNew"), Part("GlassOld"), Part("Boards")
    south, north, east = flat((X0, Z1), (X1, Z1)), flat((X1, Z0), (X0, Z0)), flat((X1, Z1), (X1, Z0))
    spots = [(south, a - X0, b - X0, SILL, HEAD, 3, 5) for a, b in SOUTH]
    spots += [(north, X1 - (b * BAY + X0 + 4.2), X1 - (b * BAY + X0 + 0.8), SILL if b else 3.3, HEAD, 3, 5) for b in NORTH]
    spots += [(east, 4.0, 16.0, 7.0, 9.9, 8, 2)]
    n = flat((AX1, AZ0), (AX0, AZ0))
    spots += [(n, 1.0, 14.0, 4.7, 6.7, 7, 1)]
    for a, b in (((AX0, AZ0), (AX0, Z0)), ((AX1, Z0), (AX1, AZ0))):
        spots.append((flat(a, b), 3.5, 6.5, 4.9, 6.7, 2, 1))
    for i, (fn, u0, u1, v0, v1, nu, nv) in enumerate(spots):
        k.pane(new, fn, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
        boarded = i in (2, 9)
        for a in range(nu):
            for b in range(nv):
                q0, q1 = u0 + (u1 - u0) * a / nu, u0 + (u1 - u0) * (a + 1) / nu
                w0, w1 = v0 + (v1 - v0) * b / nv, v0 + (v1 - v0) * (b + 1) / nv
                roll = rng.random()
                if boarded or roll < 0.34:
                    continue
                if roll < 0.62:                                                     # Scherben an ein, zwei Ecken
                    c = [(q0, w0), (q1, w0), (q1, w1), (q0, w1)]
                    for m in rng.sample(range(4), rng.choice((1, 2))):
                        o, l, r = Vector(c[m]), Vector(c[m - 1]), Vector(c[(m + 1) % 4])
                        k.pane(old, fn, [tuple(o), tuple(o.lerp(r, rng.uniform(0.35, 0.8))), tuple(o.lerp((l + r) / 2, rng.uniform(0.5, 0.9))), tuple(o.lerp(l, rng.uniform(0.35, 0.8)))])
                else:
                    k.pane(old, fn, [(q0, w0), (q1, w0), (q1, w1), (q0, w1)])
        if boarded:
            for b in range(9):
                y = v0 + 0.35 + b * (v1 - v0 - 0.5) / 8.5
                tilt = rng.uniform(-0.07, 0.07)
                a, c = fn(u0 - 0.15, y - tilt * 1.5, 0.08), fn(u1 + 0.15, y + tilt * 1.5, 0.08)
                beam(boards, a, c, "nk_plank", 0.05, rng.uniform(0.38, 0.52))
    k.pane(new, north, [(X1 - 4.4, 4.2), (X1 + 7.0, 4.2), (X1 + 7.0, 6.9), (X1 - 4.4, 6.9)], at=-0.2)
    for q0, q1, s in ((-7.0, -4.72, 0), (-4.72, -2.44, 1), (0.0 - 0.16, 2.12, 0), (2.12, 4.4, 2)):      # im Leitstand fehlt eine Scheibe
        pts = [(X1 - q1, 4.2), (X1 - q0, 4.2), (X1 - q0, 6.9), (X1 - q1, 6.9)]
        if s == 1:
            pts = [(X1 - q1, 4.2), (X1 - q0, 4.2), (X1 - q0, 5.4), (X1 - q0 - 0.9, 4.8)]
        if s == 2:
            pts = [(X1 - q0, 6.9), (X1 - q1, 6.9), (X1 - q1, 5.0), (X1 - q0 - 1.2, 6.2)]
        k.pane(old, north, pts, at=-0.2)
    for q in (new, old, boards):
        q.build()


# --- Reaktorgebäude ----------------------------------------------------------------------------------------

def reactor():
    p = Part("Reactor")
    fn = round_wall(RC, RR)
    door = 1.2 / RR
    us = steps(-math.pi, math.pi, 48)
    grid(p, fn, us, [0, RH], [(-door, door, 0.0, 2.9)], RT, "nk_shell", "nk_wall", bands=((0.0, 1.6, "nk_wainscot"), (6.0, 6.5, "nk_line")), skins=((12.6, 14.2, "nk_brand_a"), (14.2, 14.5, "nk_brand_b")))
    grid(p, dome_fn, steps(0, math.tau, 48), steps(0, math.pi / 2, 12), [DOME_HOLE], RT, "nk_shell", "nk_wall")
    for i in range(8):                                                                       # Strebepfeiler
        a = math.pi / 8 + i * math.pi / 4
        d = Vector((math.cos(a), 0, -math.sin(a)))
        c = Vector((RC[0], 0, RC[1])) + d * (RR + 0.42)
        p.box(c + Vector((0, 6.1, 0)), (1.1, 12.2, 1.3), "nk_shell", 0.1, (0, a, 0))
        p.box(c + Vector((0, 12.2, 0)) - d * 0.18, (0.8, 1.2, 1.1), "nk_shell", 0.1, (0, a, 0.42))
    turned(p, [(RR - 0.1, 16.6), (RR + 0.65, 16.75), (RR + 0.65, 17.6), (RR + 0.35, 17.95), (RR - 0.3, 17.95)], "nk_shell", (RC[0], 0, RC[1]), 48)
    turned(p, [(RR + 0.02, 0.0), (RR + 0.3, 0.0), (RR + 0.3, 0.7), (RR + 0.02, 0.9)], "nk_shell", (RC[0], 0, RC[1]), 48)
    turned(p, [(1.5, 27.6), (1.5, 28.7), (1.2, 29.0), (0.0, 29.0)], "nk_steel", (RC[0], 0, RC[1]), 20)            # Kuppelauge
    p.cyl((RC[0], 29.6, RC[1]), 0.3, 1.2, "nk_l_beacon", seg=10)
    ring = [Vector((RC[0] + 2.4 * math.cos(a), 27.9, RC[1] - 2.4 * math.sin(a))) for a in steps(0, math.tau, 12)]
    railing(p, ring, "nk_rail", 1.0, 3.0, 0.045)
    for a in (math.radians(64), math.radians(200)):                                            # Leiter und Kabel über die Kuppel
        pts = [dome_fn(a, v, 0.12) for v in steps(0.08, 1.35, 9)]
        for s in (-0.25, 0.25):
            side = Vector((-math.sin(a), 0, -math.cos(a))) * s
            p.tube([q + side for q in pts], 0.035, "nk_rail", 5)
        for q0, q1 in zip(pts, pts[1:]):
            for m in range(3):
                q = q0.lerp(q1, m / 3)
                side = Vector((-math.sin(a), 0, -math.cos(a))) * 0.25
                p.rod(q - side, q + side, 0.025, "nk_rail", 5, 0.0)
    # Materialschleuse: große runde Tür nach Norden mit dem Lüfter-Zeichen
    c = Vector((RC[0], 3.4, RC[1] - RR))
    p.box((c.x, 3.2, c.z - 0.3), (7.4, 6.8, 1.9), "nk_shell", 0.25)
    p.cyl((c.x, 3.4, c.z - 1.32), 2.75, 0.3, "nk_steel", "z", seg=36, r=0.08)
    p.cyl((c.x, 3.4, c.z - 1.5), 2.45, 0.3, "nk_rail", "z", seg=36, r=0.1)
    for i in range(12):
        a = math.tau * i / 12
        p.cyl((c.x + 2.6 * math.cos(a), 3.4 + 2.6 * math.sin(a), c.z - 1.52), 0.14, 0.2, "nk_dark", "z", seg=8, r=0.02)
    k.fan_mark(p, Matrix.Translation(Vector((c.x, 3.4, c.z - 1.65))) @ Matrix.Rotation(math.pi, 4, "Y"), 1.7, "nk_ink", "nk_rail")
    # Übergang zur Halle
    for z in (28.55, 31.45):
        p.box((-19.0, 1.6, z), (3.0, 3.2, 0.3), "nk_shell", 0.0)
    p.box((-19.0, 3.05, 30.0), (3.0, 0.3, 3.2), "nk_shell", 0.0)
    p.box((-19.0, 3.3, 30.0), (2.4, 0.25, 3.7), "nk_roof", 0.05)
    # Dampfleitungen vom Reaktor durch die Hallenwand
    for z, y in ((26.0, 6.6), (34.0, 6.6)):
        a = Vector((RC[0] + math.sqrt(RR ** 2 - (z - RC[1]) ** 2) - 0.4, y, z))
        p.rod(a, (X0 + 0.5, y, z), 0.62, "nk_hot", 16, 0.0)
        collar(p, (X0 - 0.1, y, z), (1, 0, 0), 0.85, "nk_dark", 0.3, 18)
        collar(p, a + Vector((0.55, 0, 0)), (1, 0, 0), 0.85, "nk_dark", 0.4, 18)
    p.build(38)
    q = Part("DomePatch")
    grid(q, dome_fn, steps(DOME_HOLE[0], DOME_HOLE[1], 8), steps(DOME_HOLE[2], DOME_HOLE[3], 6), (), RT, "nk_shell", "nk_wall")
    q.build(38)


# --- Schornstein und Rohrbrücke -------------------------------------------------------------------------------

def stack():
    p = Part("Stack")
    c = (-15.0, 0, 5.0)
    p.box((c[0], 0.9, c[2]), (4.4, 1.8, 4.4), "nk_shell", 0.12)
    r = lambda y: 1.75 - 0.85 * (y - 1.8) / 50.2
    marks = [1.8, 30.0, 34.0, 38.0, 42.0, 46.0, 50.0, 52.0]
    for i, (a, b) in enumerate(zip(marks, marks[1:])):
        turned(p, [(r(a), a), (r((a + b) / 2), (a + b) / 2), (r(b), b)], "nk_shell" if i == 0 else ("nk_red" if i % 2 else "nk_white"), c, 24)
    turned(p, [(r(52) + 0.14, 51.4), (r(52) + 0.14, 52.1), (r(52) - 0.18, 52.1), (r(52) - 0.18, 48.0), (0, 48.0)], "nk_dark", c, 24)
    for y in (24.0, 44.0):
        turned(p, [(r(y), y - 0.12), (r(y) + 0.95, y - 0.12), (r(y) + 0.95, y), (r(y), y)], "nk_dark", c, 24)
        railing(p, [(c[0] + (r(y) + 0.9) * math.cos(a), y, c[2] - (r(y) + 0.9) * math.sin(a)) for a in steps(0, math.tau, 12)], "nk_rail", 1.0, 3.0, 0.04)
        for i in range(3):
            a = math.tau * i / 3 + 0.4
            p.cyl((c[0] + (r(y) + 0.9) * math.cos(a), y + 1.15, c[2] - (r(y) + 0.9) * math.sin(a)), 0.17, 0.36, "nk_l_beacon", seg=8, r=0.04)
    k.ladder(p, (c[0] + r(20) + 0.1, 1.8, c[2]), 42.0, math.pi / 2, cage=False)
    pipe(p, [(c[0], 3.2, c[2] + 1.4), (c[0], 3.2, 16.0), (-13.0, 3.2, 18.4), (-13.0, 3.2, 20.0)], 0.55, "nk_pipe", seg=14)            # Fuchs aus der Halle
    p.build(38)


def bridge():
    """Rohrbrücke von der Halle zu den Kühltürmen: heiß hin (orange), kalt zurück (blau)."""
    p = Part("Bridge")
    y = 5.2
    pipe(p, [(13.2, y, 20.6), (13.2, y, -7.2), (-33.8, y, -7.2), (-33.8, y, -10.2), (-33.8, 2.5, -10.2), (-33.8, 2.5, -16.0)], 0.62, "nk_hot", 1.4, 16)
    pipe(p, [(15.0, y, 20.6), (15.0, y, -8.9), (-38.2, y, -8.9), (-38.2, y, -10.8), (-38.2, 2.5, -10.8), (-38.2, 2.5, -16.0)], 0.62, "nk_cold", 1.4, 16)
    pipe(p, [(0.2, y, -7.2), (0.2, y, -10.2), (0.2, 2.5, -10.2), (0.2, 2.5, -16.0)], 0.62, "nk_hot", 1.4, 16)
    pipe(p, [(-4.2, y, -8.9), (-4.2, y, -10.8), (-4.2, 2.5, -10.8), (-4.2, 2.5, -16.0)], 0.62, "nk_cold", 1.4, 16)
    for x in (9.0, 1.9, -6.0, -13.5, -21.0, -28.5, -35.4):
        portal(p, (x, -5.9), (x, -10.2), y - 0.64)
    for z in (15.0, 7.0, -1.0):
        portal(p, (12.0, z), (16.2, z), y - 0.64)
    for x, z, m in ((13.2, 11.0, "nk_dark"), (15.0, 11.0, "nk_dark"), (13.2, 3.0, "nk_dark"), (15.0, 3.0, "nk_dark")):
        collar(p, (x, y, z), (0, 0, 1), 0.8, m, 0.24, 16)
    for x in (5.0, -10.0, -17.0, -25.0):
        collar(p, (x, y, -7.2), (1, 0, 0), 0.8, "nk_dark", 0.24, 16)
        collar(p, (x + 1.0, y, -8.9), (1, 0, 0), 0.8, "nk_dark", 0.24, 16)
    # Wartungssteg oben auf der Brücke
    p.box((-11.0, y + 0.78, -8.05), (40.0, 0.08, 0.7), "nk_zinc", 0.0)
    railing(p, [(9.0, y + 0.8, -8.4), (-31.0, y + 0.8, -8.4)], "nk_rail", 1.0, 3.3, 0.035)
    p.build(40)


def portal(p, a, b, h):
    d = Vector((b[0] - a[0], 0, b[1] - a[1])).normalized() * 0.35
    a, b = Vector((a[0], 0, a[1])), Vector((b[0], 0, b[1]))
    for q in (a, b):
        p.box(q + Vector((0, 0.2, 0)), (0.8, 0.4, 0.8), "nk_shell", 0.05)
        beam(p, q, q + Vector((0, h, 0)), "nk_steel", 0.3, 0.3)
    beam(p, a - d + Vector((0, h - 0.18, 0)), b + d + Vector((0, h - 0.18, 0)), "nk_steel", 0.3, 0.36)
    beam(p, a + Vector((0, h - 1.4, 0)), a + (b - a) * 0.3 + Vector((0, h - 0.3, 0)), "nk_steel", 0.14, 0.14)
    beam(p, b + Vector((0, h - 1.4, 0)), b + (a - b) * 0.3 + Vector((0, h - 0.3, 0)), "nk_steel", 0.14, 0.14)


# --- Hof ---------------------------------------------------------------------------------------------------------

def yard():
    p = Part("Yard")
    for x in (-38.5, -29.5):
        transformer(p, x, 8.4)
    for z in (2.6, 14.2):                                                                  # Abspannportal zum Umspannwerk
        k.lattice(p, (-46.0, 0, z), (-46.0, 9.2, z), 0.6, "nk_zinc", 0.9, 0.05)
    k.lattice(p, (-46.0, 8.6, 2.6), (-46.0, 8.6, 14.2), 0.6, "nk_zinc", 0.9, 0.05)
    for z in (4.4, 8.4, 12.4):
        insulator(p, (-46.0, 8.3, z), 0.9, -1)
    # Kugeltank
    c = Vector((31.0, 5.2, 4.0))
    turned(p, [(0.0, -3.0)] + [(3.0 * math.cos(a), 3.0 * math.sin(a)) for a in steps(-1.45, 1.45, 14)] + [(0.0, 3.0)], "nk_cream", c, 28)
    turned(p, [(3.0, -0.35), (3.1, -0.3), (3.1, 0.3), (3.0, 0.35)], "nk_brand_a", c, 28)
    for i in range(7):
        a = math.tau * i / 7
        d = Vector((math.cos(a), 0, -math.sin(a)))
        p.rod(Vector((c.x, 0, c.z)) + d * 3.0, Vector((c.x, 5.0, c.z)) + d * 2.96, 0.16, "nk_steel", 8, 0.0)
        e = Vector((math.cos(a + math.tau / 7), 0, -math.sin(a + math.tau / 7)))
        p.rod(Vector((c.x, 0.4, c.z)) + d * 3.0, Vector((c.x, 3.4, c.z)) + e * 2.98, 0.035, "nk_steel", 5, 0.0)
    k.ladder(p, (c.x + 3.05, 0, c.z), 6.2, math.pi / 2)
    pipe(p, [(c.x, 2.4, c.z), (c.x, 1.0, c.z), (c.x - 5.0, 1.0, c.z), (c.x - 5.0, 0.0, c.z)], 0.18, "nk_cold", seg=10)
    # Lagerbehälter „Spent tokens“ auf ihrer Platte
    p.box((29.0, 0.06, -12.5), (13.0, 0.16, 7.6), "nk_floor", 0.03)
    for i in range(8):
        cask(p, (24.4 + (i % 4) * 3.1, 0.14, -14.3 + (i // 4) * 3.6))
    # Fahrradständer, Poller, Lampenmasten
    for i in range(6):
        x = 27.0 + i * 0.8
        p.tube([(x, 0, 38.6), (x, 0.75, 38.6), (x, 0.85, 38.35), (x, 0.75, 38.1), (x, 0, 38.1)], 0.025, "nk_zinc", 6)
    for x, z in ((26.0, 18.5), (41.0, 9.5), (20.0, -4.0), (-8.0, -1.0), (-25.0, -2.0)):
        mast(p, x, z)
    p.build(38)


def transformer(p, x, z):
    p.box((x, 0.2, z), (7.2, 0.4, 5.6), "nk_shell", 0.06)
    p.box((x, 1.9, z), (3.8, 2.7, 2.2), "nk_blue", 0.12)
    p.box((x, 3.3, z), (4.1, 0.2, 2.5), "nk_blue", 0.06)
    for s in (-1, 1):
        for i in range(9):
            p.box((x - 1.6 + i * 0.4, 1.8, z + s * 1.55), (0.1, 2.1, 0.8), "nk_zinc", 0.0)
        for y in (0.95, 2.7):
            p.rod((x - 1.8, y, z + s * 1.4), (x + 1.8, y, z + s * 1.4), 0.08, "nk_zinc", 8, 0.0)
    p.cyl((x + 0.6, 4.15, z - 0.55), 0.42, 2.6, "nk_blue", "x", seg=16, r=0.06)
    for i in (-1, 0, 1):
        insulator(p, (x + i * 1.15, 3.4, z + 0.45), 1.3, 1)
    p.box((x + 2.15, 1.6, z), (0.5, 1.3, 0.9), "nk_zinc", 0.04)


def insulator(p, at, h, s):
    at = Vector(at)
    p.rod(at, at + Vector((0, s * h, 0)), 0.06, "nk_dark", 6, 0.0)
    for i in range(6):
        y = s * h * (i + 0.8) / 6.6
        p.cyl(at + Vector((0, y, 0)), 0.2 - 0.012 * i, 0.07, "nk_hot", seg=10, r=0.0)


def cask(p, at):
    turned(p, [(1.2, 0.0), (1.25, 0.1), (1.25, 3.5), (1.12, 3.75), (0.95, 3.8), (0.95, 3.95), (0.0, 3.95)], "nk_white", at, 20)
    for y in (0.5, 2.9):
        turned(p, [(1.26, y), (1.31, y + 0.05), (1.31, y + 0.25), (1.26, y + 0.3)], "nk_brand_b", at, 20)
    for i in range(4):
        a = math.tau * (i + 0.5) / 4
        p.box((at[0] + 0.7 * math.cos(a), at[1] + 4.02, at[2] - 0.7 * math.sin(a)), (0.16, 0.2, 0.16), "nk_dark", 0.0)


def mast(p, x, z):
    p.cyl((x, 0.2, z), 0.24, 0.4, "nk_shell", seg=10, r=0.03)
    p.rod((x, 0.2, z), (x, 7.6, z), 0.075, "nk_steel", 8, 0.0)
    for s in (-1, 1):
        p.tube([(x, 7.4, z), (x + s * 0.5, 7.75, z), (x + s * 1.1, 7.8, z)], 0.045, "nk_steel", 6)
        p.box((x + s * 1.25, 7.76, z), (0.75, 0.13, 0.34), "nk_dark", 0.03)
        p.box((x + s * 1.25, 7.68, z), (0.62, 0.05, 0.24), "nk_l_lamp", 0.0)


def gate():
    """Torbogen mit Schildträger, Pförtnerhaus und Schranke (Arm als eigenes Teil, Drehpunkt am Mast)."""
    p = Part("Gate")
    x = 44.0
    for z in (15.3, 24.7):
        p.box((x, 0.2, z), (1.7, 0.4, 1.7), "nk_shell", 0.06)
        p.box((x, 3.2, z), (1.2, 6.4, 1.2), "nk_brick", 0.05)
        for y in (1.6, 3.2, 4.8):
            p.box((x, y, z), (1.28, 0.16, 1.28), "nk_shell", 0.03)
        p.box((x, 6.5, z), (1.6, 0.35, 1.6), "nk_shell", 0.08)
        p.cyl((x, 7.05, z), 0.36, 0.7, "nk_l_lamp", seg=14, r=0.12)
        p.box((x, 7.46, z), (0.95, 0.12, 0.95), "nk_steel", 0.04)
    for y in (5.2, 6.1):
        beam(p, (x, y, 15.9), (x, y, 24.1), "nk_steel", 0.2, 0.2)
    for i in range(6):
        a = 15.9 + 8.2 * i / 6
        beam(p, (x, 5.2, a), (x, 6.1, a + 8.2 / 6), "nk_steel", 0.08, 0.08)
    # Pförtnerhaus
    c = Vector((38.6, 0, 28.0))
    fns = [flat((c.x - 2.2, c.z + 1.7), (c.x + 2.2, c.z + 1.7)), flat((c.x + 2.2, c.z + 1.7), (c.x + 2.2, c.z - 1.7)),
           flat((c.x + 2.2, c.z - 1.7), (c.x - 2.2, c.z - 1.7)), flat((c.x - 2.2, c.z - 1.7), (c.x - 2.2, c.z + 1.7))]
    for i, (fn, w) in enumerate(zip(fns, (4.4, 3.4, 4.4, 3.4))):
        hole = [(0.4, w - 0.4, 1.05, 2.4)] if i != 3 else [(1.1, 2.2, 0.0, 2.2)]
        grid(p, fn, [0, w], [0, 2.8], hole, 0.18, "nk_cream", "nk_wall", skins=((0.0, 1.0, "nk_brick"),))
        if i != 3:
            frame(p, fn, 0.4, w - 0.4, 1.05, 2.4, 3, 1, "nk_steel", 0.08, 0.1, -0.09, 0.09)
    p.box((c.x, 0.05, c.z), (4.4, 0.1, 3.4), "nk_floor", 0.0)
    p.box((c.x, 2.92, c.z), (5.6, 0.26, 4.6), "nk_red", 0.1)
    p.box((c.x, 2.78, c.z), (4.4, 0.06, 3.4), "nk_l_lamp", 0.0)
    p.box((c.x + 1.55, 0.95, c.z), (0.7, 0.08, 2.6), "nk_wood", 0.02)
    p.box((c.x + 1.6, 1.13, c.z - 0.7), (0.34, 0.28, 0.4), "nk_l_screen", 0.03)
    p.cyl((c.x + 0.3, 0.5, c.z + 0.1), 0.24, 0.1, "nk_cloth", seg=14)
    p.rod((c.x + 0.3, 0.1, c.z + 0.1), (c.x + 0.3, 0.5, c.z + 0.1), 0.05, "nk_dark", 8, 0.0)
    # Schrankenmast
    p.box((41.2, 0.55, 24.6), (0.6, 1.1, 0.6), "nk_rail", 0.06)
    p.cyl((41.2, 1.25, 24.6), 0.1, 0.3, "nk_l_amber", seg=10)
    p.box((41.2, 0.5, 16.2), (0.3, 1.0, 0.3), "nk_rail", 0.04)
    p.build(38)
    q = Part("Barrier", (41.2, 1.0, 24.3))
    for i in range(8):
        q.box((41.2, 1.0, 24.2 - i - 0.5), (0.12, 0.16, 1.0), "nk_red" if i % 2 else "nk_white", 0.0)
    q.box((41.2, 1.0, 24.8), (0.3, 0.4, 0.7), "nk_dark", 0.05)
    q.build(38)


def lines():
    """Leitungen: neu gespannt zum Umspannwerk, alt heruntergefallen."""
    new, old = Part("LinesNew"), Part("LinesOld")
    rng = random.Random(3)
    for i, z in enumerate((4.4, 8.4, 12.4)):
        a, b = Vector((-46.0, 7.35, z)), Vector((-59.6, 7.0, -3.0 + i * 3.0))
        new.tube([a.lerp(b, t) + Vector((0, -1.1 * 4 * t * (1 - t), 0)) for t in steps(0, 1, 10)], 0.035, "nk_ink", 5)
        x = (-38.5 if i < 2 else -29.5) + (i - 1) * 1.15
        new.tube([a.lerp(Vector((x, 4.8, 8.85)), t) + Vector((0, -0.6 * 4 * t * (1 - t), 0)) for t in steps(0, 1, 8)], 0.03, "nk_ink", 5)
        q = [a]
        for j in range(1, 8):
            q.append(Vector((-46.0 + rng.uniform(-0.5, 1.8) * j * 0.35, max(0.05, 7.35 - j * 1.25), z + rng.uniform(-0.3, 0.3) * j)))
        old.tube(q, 0.035, "nk_ink", 5)
    new.build()
    old.build()
