"""Spielplatz (Schaukel, Rutsche, Wippe, Federtier, Sandkasten) und die ewige Glasfaser-Baustelle."""

import math

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
from city_parts import FOOT, arc, blob_mesh, bolts, circle, curve, flatten, move, rect, sheet, up
from swf_lib import X, Y, Z
from tech_parts import Model


# --- Spielplatz -----------------------------------------------------------------------------------

SWING_TOP = 2.22


def swing():
    """Doppelschaukel, 3,5 m breit. Der Sitz „schaukel_sitz“ hängt mit seinem Ursprung am Balken."""
    p = Model("schaukel")
    p.rod((-1.74, SWING_TOP, 0), (1.74, SWING_TOP, 0), 0.062, "tint", 14, 0.02)
    for s in (-1, 1):
        for t in (-1, 1):
            p.rod((s * 1.52, SWING_TOP - 0.02, 0), (s * 1.70, -FOOT, t * 0.92), 0.050, "wood", 10, 0.0)
        p.rod((s * 1.60, 1.12, -0.43), (s * 1.60, 1.12, 0.43), 0.030, "wood", 8, 0.0)
        up(p, [(SWING_TOP - 0.14, 0.0), (SWING_TOP - 0.14, 0.095), (SWING_TOP + 0.07, 0.095), (SWING_TOP + 0.10, 0.06), (SWING_TOP + 0.10, 0.0)], "ink", (s * 1.52, 0, 0), 12)
    for x in (-0.95, -0.49, 0.49, 0.95):
        p.torus((x, SWING_TOP, 0), 0.070, 0.016, "steel", "x", 14, 6)
    p.build()
    q = Model("schaukel_sitz")
    for s in (-1, 1):                                                          # Seile mit Kauschen
        q.rod((s * 0.23, -0.10, 0), (s * 0.23, -1.70, 0), 0.0125, "tape", 6, 0.0)
        q.rod((s * 0.23, -0.055, 0), (s * 0.23, -0.17, 0), 0.020, "steel", 7, 0.004)
        q.cyl((s * 0.23, -1.695, 0), 0.028, 0.05, "steel", "y", seg=9, r=0.006)
    q.box((0, -1.725, 0), (0.52, 0.045, 0.20), "ink", 0.020)
    q.build()


def slide():
    """Rutschturm: Die Seitenwände sind Server-Fronten, die Rutsche geht nach vorn (-Z). 1,3 × 3,1 × 4,3 m."""
    p = Model("rutsche")
    deck, z0, z1, a = 1.32, 0.10, 1.16, 0.53
    for sx in (-1, 1):
        for z in (z0, z1):
            p.box((sx * a, 1.13 - FOOT / 2, z), (0.10, 2.26 + FOOT, 0.10), "wood", 0.018, seg=1)
    for k in range(5):
        p.box((0, deck - 0.02, z0 + 0.11 + k * 0.21), (1.12, 0.04, 0.195), "wood", 0.010, seg=1)
    p.box((0, deck - 0.075, z0), (1.02, 0.08, 0.05), "wood", 0.0)
    p.box((0, deck - 0.075, z1), (1.02, 0.08, 0.05), "wood", 0.0)
    # Walmdach
    ridge = [(-0.16, 3.02), (0.16, 3.02)]
    zc = (z0 + z1) / 2
    for s in (-1, 1):
        roof = sheet([(-0.76, 0.0), (0.76, 0.0)], 0.045)
        p.merge(lib.prism([(u, v) for u, v in roof], Z, Y, X, 0.0, 0.92), "tint",
                Matrix.Translation((0, 2.88, zc)) @ Matrix.Rotation(0 if s > 0 else math.pi, 4, "Y") @ Matrix.Rotation(-0.62, 4, "Z"))
    p.rod((0, 2.875, zc - 0.78), (0, 2.875, zc + 0.78), 0.042, "tint", 10, 0.01)
    for z in (z0, z1):                                                         # Giebel
        p.merge(lib.prism([(-0.56, 2.24), (0.56, 2.24), (0.56, 2.44), (0.0, 2.83), (-0.56, 2.44)], X, Y, Z, z - 0.02, z + 0.02), "wood")
    # Seitenwände als Rack
    for s in (-1, 1):
        name = "+x" if s > 0 else "-x"
        p.box((s * a, deck + 0.40, zc), (0.05, 0.76, 0.97), "rack_dark", 0.010, seg=1)
        for k in range(4):
            y = deck + 0.125 + k * 0.183
            p.box((s * (a + 0.028), y, zc), (0.040, 0.165, 0.90), "engine" if k % 2 else "bezel", 0.012, seg=1)
            with p.on(name, (s * (a + 0.0485), y, zc)) as q:
                q.quads([(-0.30 + j * 0.045, 0, 0.022, 0.095) for j in range(9)], "ink", 0.0006)
                q.quads([(0.30 + j * 0.045, 0.03, 0.024, 0.024) for j in range(2)], "led", 0.0008)
                q.quads([(0.25, -0.035, 0.09, 0.018), (0.36, -0.035, 0.05, 0.018)], "white", 0.0008)
    # Rutsche: breite Wanne mit hohen Rändern
    path = curve([(0, deck + 0.02, z0 + 0.05), (0, deck - 0.03, z0 - 0.18), (0, 0.98, -0.62), (0, 0.56, -1.30), (0, 0.33, -1.85), (0, 0.27, -2.30), (0, 0.27, -2.58)], 4)
    prof = [(-0.36, 0.20), (-0.33, 0.235), (-0.30, 0.20), (-0.27, 0.05), (-0.20, 0.0), (0.20, 0.0), (0.27, 0.05), (0.30, 0.20), (0.33, 0.235), (0.36, 0.20),
            (0.31, 0.01), (0.22, -0.045), (-0.22, -0.045), (-0.31, 0.01)]
    rings = []
    for i, c in enumerate(path):
        d = (Vector(path[min(i + 1, len(path) - 1)]) - Vector(path[max(i - 1, 0)])).normalized()
        n = Vector(X).cross(d).normalized()
        if n.y < 0:
            n = -n
        rings.append([tuple(Vector(c) + Vector(X) * u + n * v) for u, v in prof])
    p.loft(rings, "tint")
    for z, y in ((-1.35, 0.50), (-2.30, 0.24)):                                # Stützen
        for s in (-1, 1):
            p.rod((s * 0.24, y, z), (s * 0.30, -FOOT, z), 0.028, "steel", 8, 0.0)
    p.tube([(-0.48, deck + 0.02, z0), (-0.48, deck + 0.70, z0), (-0.40, deck + 0.78, z0), (0.40, deck + 0.78, z0), (0.48, deck + 0.70, z0), (0.48, deck + 0.02, z0)], 0.024, "steel", seg=7)
    # Leiter hinten
    for s in (-1, 1):
        p.tube(curve([(s * 0.27, -FOOT, z1 + 0.62), (s * 0.27, 0.9, z1 + 0.22), (s * 0.27, deck, z1 + 0.06), (s * 0.27, deck + 0.52, z1 + 0.02), (s * 0.27, deck + 0.60, z1 - 0.05)], 3), 0.024, "steel", seg=7)
    for k in range(4):
        t = 0.20 + k * 0.27
        p.box((0, t, z1 + 0.555 - (t + 0.05) * 0.375), (0.56, 0.030, 0.10), "wood", 0.010, seg=1)
    p.build()


def seesaw():
    """Wippe, 3 m lang (Balken entlang X); „wippe_balken“ dreht sich um seinen Ursprung."""
    p = Model("wippe")
    for z in (-0.17, 0.17):
        p.merge(lib.prism(lib.rounded([(-0.30, -FOOT), (0.30, -FOOT), (0.10, 0.58), (-0.10, 0.58)], [0, 0, 0.08, 0.08], 4), X, Y, Z, z - 0.03, z + 0.03), "ink")
    p.rod((0, 0.50, -0.24), (0, 0.50, 0.24), 0.040, "steel", 12, 0.008)
    for s in (-1, 1):                                                          # halb eingegrabene Reifen
        p.torus((s * 1.42, 0.0, 0), 0.17, 0.065, "tire", "z", 20, 8)
    p.build()
    q = Model("wippe_balken")
    q.box((0, 0.045, 0), (3.10, 0.085, 0.17), "tint", 0.020)
    for s in (-1, 1):
        q.box((s * 1.38, 0.115, 0), (0.40, 0.055, 0.27), "ink", 0.024)
        q.tube([(s * 0.99, 0.07, 0), (s * 0.99, 0.32, 0)], 0.020, "steel", seg=7)
        q.rod((s * 0.99, 0.32, -0.17), (s * 0.99, 0.32, 0.17), 0.020, "steel", 8, 0.004)
        for t in (-1, 1):
            q.rod((s * 0.99, 0.32, t * 0.10), (s * 0.99, 0.32, t * 0.19), 0.026, "damper", 8, 0.006)
    q.build()


def spring_rider():
    """Federtier in Form einer Grafikkarte mit freundlichem Gesicht, 0,95 m lang, Blick nach -Z."""
    p = Model("federtier")
    up(p, [(-FOOT, 0.0), (-FOOT, 0.24), (0.02, 0.24), (0.04, 0.20), (0.045, 0.0)], "concrete", seg=16)
    coil = [(0.095 * math.cos(math.tau * k / 9), 0.045 + 0.33 * k / 45, 0.095 * math.sin(math.tau * k / 9)) for k in range(46)]
    p.tube(coil, 0.017, "ink", seg=5)
    p.cyl((0, 0.385, 0), 0.115, 0.03, "steel", "y", seg=14, r=0.006)
    body = lib.rounded([(-0.47, 0.40), (0.42, 0.40), (0.42, 0.68), (0.18, 0.69), (-0.10, 0.70), (-0.47, 0.80)], [0.07, 0.06, 0.06, 0.05, 0.10, 0.10], 5)
    p.merge(lib.prism(body, Z, Y, X, -0.115, 0.115), "tint")
    p.box((0, 0.545, 0.435), (0.27, 0.34, 0.02), "steel", 0.008, seg=1)        # Slotblech als Schwanz
    p.box((0, 0.395, 0.05), (0.08, 0.045, 0.46), "tape", 0.006, seg=1)         # Kontaktleiste
    for s in (-1, 1):
        with p.on("+x" if s > 0 else "-x", (s * 0.1155, 0.55, 0)) as q:
            for d in (-0.17, 0.17):
                at = d + (0.03 if s < 0 else -0.03)
                q.plate(circle(at, 0, 0.128, 22), "ink", -0.002, 0.004)
                with q.placed(Matrix.Translation((at, 0, 0.004))) as f:
                    f.rotor(0.112, 0.034, 7, "bezel", "white", 0.0, 0.010, 0.6)
                q.torus((at, 0, 0.006), 0.128, 0.010, "engine", seg=22, sides=5)
    p.box((0, 0.735, 0.12), (0.25, 0.055, 0.36), "ink", 0.026)                 # Sattel
    p.box((0, 0.795, 0.29), (0.24, 0.11, 0.045), "ink", 0.020, seg=1)
    p.rod((-0.24, 0.80, -0.20), (0.24, 0.80, -0.20), 0.018, "steel", 8, 0.004)
    p.rod((-0.23, 0.45, -0.04), (0.23, 0.45, -0.04), 0.018, "steel", 8, 0.004)
    for s in (-1, 1):
        p.rod((s * 0.14, 0.80, -0.20), (s * 0.25, 0.80, -0.20), 0.024, "damper", 8, 0.006)
        p.box((s * 0.195, 0.462, -0.04), (0.10, 0.018, 0.09), "ink", 0.006, seg=1)
    with p.on("-z", (0, 0.62, -0.472)) as q:                                   # Gesicht
        for s in (-1, 1):
            q.merge(lib.ball(0.046), "white", Matrix.Translation((s * 0.055, 0.050, 0.0)) @ Matrix.Diagonal((1, 1.15, 0.55, 1)))
            q.cyl((s * 0.050, 0.047, 0.024), 0.022, 0.008, "ink", "z", seg=10, r=0.0)
        q.ink([(0.052 * math.cos(math.radians(a)), -0.055 + 0.034 * math.sin(math.radians(a))) for a in range(180, 361, 20)], "ink", 3)
    p.build()


def sandbox():
    """Sandkasten 2,6 × 2,6 m mit Rechenzentrum aus Sand, Eimer und Schaufel."""
    p = Model("sandkasten")
    a = 1.24
    for s in (-1, 1):
        p.box((s * a, 0.02, 0), (0.17, 0.32 + FOOT * 0.5, 2.62), "wood", 0.030, seg=1)
        p.box((0, 0.02, s * a), (2.30, 0.32 + FOOT * 0.5, 0.17), "wood", 0.030, seg=1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.merge(lib.prism([(0, 0), (0.42, 0), (0, 0.42)], X, Z, Y, 0.235, 0.270), "tint",
                    Matrix.Translation((sx * 1.30, 0, sz * 1.30)) @ Matrix.Rotation({(-1, -1): 0, (-1, 1): 1, (1, 1): 2, (1, -1): 3}[(sx, sz)] * math.pi / 2, 4, "Y"))
    bm = bmesh.new()                                                           # Sandfläche mit Mulden
    n, half = 10, 1.17
    grid = [[bm.verts.new((-half + 2 * half * i / n, 0.115 + 0.022 * math.sin(i * 1.7) * math.cos(j * 1.3) + 0.030 * math.exp(-((i - 6.3) ** 2 + (j - 5.6) ** 2) / 5),
                           -half + 2 * half * j / n)) for i in range(n + 1)] for j in range(n + 1)]
    for j in range(n):
        for i in range(n):
            bm.faces.new((grid[j][i], grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1]))
    p.merge(bm, "city_sand")
    # Sandburg: Halle mit drei Kühltürmen und Racks davor
    c = (0.30, 0.145, 0.15)
    p.box((c[0], c[1] + 0.09, c[2] + 0.12), (0.62, 0.20, 0.30), "city_sand", 0.022, seg=1)
    for k in range(3):
        up(p, [(0, 0.0), (0, 0.088), (0.10, 0.066), (0.19, 0.060), (0.24, 0.070), (0.24, 0.045), (0.20, 0.0)], "city_sand", (c[0] - 0.20 + k * 0.20, c[1] + 0.17, c[2] + 0.13), 12)
    for k in range(4):
        p.box((c[0] - 0.24 + k * 0.16, c[1] + 0.075, c[2] - 0.17), (0.10, 0.17, 0.10), "city_sand", 0.012, seg=1)
    p.rod((c[0] + 0.24, c[1] + 0.18, c[2] + 0.22), (c[0] + 0.24, c[1] + 0.52, c[2] + 0.22), 0.006, "wood", 4, 0.0)
    p.merge(lib.prism([(0, 0), (0.15, -0.05), (0, -0.10)], X, Y, Z, -0.003, 0.003, (c[0] + 0.245, c[1] + 0.52, c[2] + 0.22)), "city_red")
    # Eimer und Schaufel
    up(p, [(0.10, 0.0), (0.10, 0.082), (0.28, 0.108), (0.29, 0.116), (0.30, 0.116), (0.30, 0.100), (0.24, 0.094), (0.22, 0.0)], "paint", (-0.55, 0, -0.38), 16)
    p.tube(arc((-0.55, 0.29), 0.112, 12, 168, 7, "xy", -0.38), 0.007, "white", seg=4)
    with p.placed(move(-0.30, 0.17, 0.62, 0.9, 0.0, 0.12)) as q:
        q.rod((-0.20, 0, 0), (0.05, 0, 0), 0.013, "city_red", 7, 0.0)
        q.box((0.13, -0.002, 0), (0.18, 0.012, 0.12), "city_red", 0.005, seg=1)
        q.box((-0.215, 0, 0), (0.03, 0.022, 0.09), "city_red", 0.008, seg=1)
    p.build()


# --- Baustelle ---------------------------------------------------------------------------------------

PIT = (2.7, 1.5)              # Öffnung der Grube (x, z); den Blick hinein zeichnet world/decor/pit.gdshader


def pit():
    """Rand der Baugrube: aufgebrochene Kante aus Schollen, Leiter und Pumpenschlauch. Das Loch selbst ist ein Shader."""
    p = Model("baugrube")
    w, d = PIT
    n = 26
    peri = 2 * (w + d)
    for k in range(n):
        t = (k + 0.35 * math.sin(k * 5.1)) / n * peri
        if t < w:
            x, z, a = -w / 2 + t, -d / 2, 0.0
        elif t < w + d:
            x, z, a = w / 2, -d / 2 + t - w, math.pi / 2
        elif t < 2 * w + d:
            x, z, a = w / 2 - (t - w - d), d / 2, 0.0
        else:
            x, z, a = -w / 2, d / 2 - (t - 2 * w - d), math.pi / 2
        s = 0.34 + 0.12 * math.sin(k * 3.7)
        out = 0.07 + 0.03 * math.sin(k * 2.3)
        ox, oz = (0, math.copysign(out, z)) if a == 0.0 else (math.copysign(out, x), 0)
        p.box((x + ox, 0.035 + 0.02 * math.sin(k * 7.3), z + oz), (s, 0.10, 0.24 + 0.05 * math.cos(k * 1.9)), "city_soil" if k % 3 else "dark", 0.030,
              rot=(0.10 * math.sin(k * 4.1), a + 0.22 * math.sin(k * 2.9), 0.09 * math.cos(k * 3.3)), seg=1)
    for s in (-1, 1):                                                          # Leiter schaut heraus
        p.rod((0.78 + s * 0.19, -0.05, -0.50), (0.78 + s * 0.19, 1.02, -0.86), 0.020, "steel", 7, 0.004)
    for k in range(4):
        t = 0.12 + k * 0.25
        p.rod((0.59, -0.05 + 1.07 * t, -0.50 - 0.36 * t), (0.97, -0.05 + 1.07 * t, -0.50 - 0.36 * t), 0.014, "steel", 6, 0.0)
    for k, mat in enumerate(("blink", "pcb", "paint")):                        # Leerrohre ragen aus der Wand
        z = 0.12 + k * 0.16
        p.tube(curve([(-1.30, 0.02, z), (-1.44, 0.20, z), (-1.62, 0.26 + 0.05 * k, z + 0.03), (-1.86, 0.10, z + 0.08), (-1.98 - 0.08 * k, 0.03, z + 0.18)], 3), 0.030, mat, seg=7)
    p.build()


def soil_heap():
    """Aushub mit Schaufel, 1,9 m breit."""
    p = Model("erdhaufen")
    heap = blob_mesh([(0, 0.0, 0, 0.72), (0.48, -0.02, 0.10, 0.52), (-0.50, -0.02, -0.08, 0.50), (0.10, 0.30, 0.02, 0.44), (-0.12, -0.05, 0.42, 0.46), (0.22, -0.05, -0.40, 0.46)], 0.15)
    for v in heap.verts:
        v.co.y = max(v.co.y, -0.10)
        v.co += Vector((math.sin(v.co.y * 23 + v.co.z * 9), math.sin(v.co.x * 17), math.cos(v.co.x * 11 + v.co.y * 19))) * 0.014
    p.merge(heap, "city_soil")
    for k in range(11):
        a, r = k * 2.39996, 0.72 + 0.10 * (k % 3)
        s = 0.07 + 0.035 * (k % 3)
        p.box((math.cos(a) * r, 0.03, math.sin(a) * r * 0.86), (s * 1.3, s, s), "city_soil" if k % 3 else "city_stone", 0.02, rot=(a, a * 2, 0.3), seg=1)
    with p.placed(move(0.16, 0.42, -0.06, 0.6, 0.30)) as q:                     # Schaufel
        q.rod((0, 0.10, 0), (0, 1.02, 0), 0.018, "wood", 8, 0.0)
        q.rod((-0.075, 1.03, 0), (0.075, 1.03, 0), 0.020, "wood", 8, 0.006)
        q.merge(lib.prism(lib.rounded([(-0.13, 0.12), (0.13, 0.12), (0.12, -0.10), (0.0, -0.20), (-0.12, -0.10)], 0.03, 3), X, Y, Z, -0.008, 0.008), "steel")
    p.build()


def barrier():
    """Absperrschranke, 2 m breit, rot-weiß mit zwei gelben Warnleuchten."""
    p = Model("absperrung")
    for s in (-1, 1):
        x = s * 0.74
        p.box((x, 0.045, 0), (0.24, 0.09, 0.62), "ink", 0.030, seg=1)
        p.rod((x, 0.05, 0), (x, 1.06, 0), 0.024, "white", 8, 0.0)
        p.cyl((x, 1.09, 0), 0.052, 0.055, "ink", "y", seg=12, r=0.008)
        with p.placed(move(x, 1.195, 0)) as q:
            q.cyl((0, 0, 0), 0.082, 0.060, "city_amber", "z", seg=16, r=0.018)
            q.box((0, -0.075, 0), (0.10, 0.035, 0.075), "ink", 0.010, seg=1)
    for y in (0.88, 0.40):
        p.box((0, y, -0.035), (2.0, 0.22, 0.028), "white", 0.008, seg=1)
        for name, z in (("-z", -0.0492), ("+z", -0.0208)):
            with p.on(name, (0, y, z)) as q:
                for k in range(5):
                    x = -0.86 + k * 0.40
                    q.ink([(x - 0.10, -0.109), (x + 0.10, -0.109), (x + 0.20, 0.109), (x, 0.109)] if k < 4 else [(x - 0.10, -0.109), (x + 0.10, -0.109), (x + 0.13, -0.043), (x + 0.13, 0.109), (x, 0.109)], "city_red")
    p.build()


def cone():
    """Leitkegel, 0,6 m hoch."""
    p = Model("kegel")
    p.box((0, 0.020, 0), (0.38, 0.040, 0.38), "ink", 0.014, seg=1)
    up(p, [(0.03, 0.0), (0.03, 0.150), (0.20, 0.116), (0.20, 0.0)], "city_red", seg=16)
    up(p, [(0.20, 0.0), (0.20, 0.117), (0.34, 0.089), (0.34, 0.0)], "white", seg=16)
    up(p, [(0.34, 0.0), (0.34, 0.088), (0.58, 0.040), (0.60, 0.030), (0.60, 0.0)], "city_red", seg=16)
    p.build()


def excavator():
    """Minibagger, steht seit Jahren: Fahrwerk, Schild, Kabine mit Dach, Ausleger. 1,5 × 2,4 × 3,4 m, Front nach -Z."""
    p = Model("minibagger")
    for s in (-1, 1):                                                          # Raupen
        x = s * 0.56
        belt = lib.rounded([(-0.92, 0.0), (0.92, 0.0), (0.92, 0.46), (-0.92, 0.46)], 0.22, 6)
        a, b = x - 0.15, x + 0.15
        p.merge(lib.prism(belt, Z, Y, X, a, b), "tire")
        for k in range(15):                                                    # Stollen oben und unten
            z = -0.72 + k * 0.103
            p.box((x, 0.462, z), (0.30, 0.022, 0.045), "ink", 0.0)
        side = x + s * 0.151
        p.merge(lib.prism(lib.rounded([(-0.72, 0.10), (0.72, 0.10), (0.72, 0.36), (-0.72, 0.36)], 0.12, 5), Z, Y, X, *sorted((side - s * 0.02, side + s * 0.012))), "frame")
        for z, r in ((-0.66, 0.165), (0.66, 0.165), (-0.24, 0.085), (0.0, 0.085), (0.24, 0.085)):
            p.cyl((side + s * 0.010, 0.23 if r > 0.1 else 0.14, z), r, 0.050, "engine", "x", seg=16, r=0.010)
            p.cyl((side + s * 0.030, 0.23 if r > 0.1 else 0.14, z), r * 0.35, 0.040, "steel", "x", seg=8, r=0.0)
    p.box((0, 0.36, 0), (0.86, 0.20, 0.90), "frame", 0.03, seg=1)
    blade = [(-1.16, 0.05), (-1.22, 0.24), (-1.18, 0.46), (-1.12, 0.46), (-1.15, 0.24), (-1.08, 0.05)]             # Planierschild
    p.merge(lib.prism(blade, Z, Y, X, -0.74, 0.74), "tint")
    for s in (-1, 1):
        p.rod((s * 0.30, 0.30, -0.40), (s * 0.30, 0.24, -1.14), 0.045, "frame", 8, 0.0)
    p.cyl((0, 0.53, 0.05), 0.40, 0.14, "ink", "y", seg=24, r=0.0)              # Drehkranz
    # Oberwagen
    deck = lib.rounded([(-0.62, -0.58), (0.62, -0.58), (0.66, 0.55), (0.40, 0.98), (-0.40, 0.98), (-0.66, 0.55)], 0.14, 4)
    p.merge(lib.prism(deck, X, Z, Y, 0.60, 0.76), "tint")
    rear = lib.rounded([(-0.64, 0.42), (0.64, 0.42), (0.64, 0.60), (0.38, 0.97), (-0.38, 0.97), (-0.64, 0.60)], 0.10, 4)
    p.merge(lib.prism(rear, X, Z, Y, 0.75, 1.24), "tint")
    p.box((0, 1.255, 0.67), (0.90, 0.035, 0.40), "ink", 0.012, seg=1)
    with p.on("+z", (0, 1.02, 0.972)) as q:
        q.quads([(0, -0.08 + k * 0.045, 0.52, 0.020) for k in range(5)], "ink", 0.0006)
    # Kabine
    for sx, z, lean in ((-1, -0.42, 0.10), (1, -0.42, 0.10), (-1, 0.44, 0.0), (1, 0.44, 0.0)):
        p.rod((sx * 0.55, 0.74, z), (sx * 0.52, 2.18, z + lean), 0.030, "ink", 8, 0.0)
    p.box((0, 2.215, 0.06), (1.22, 0.075, 1.16), "tint", 0.034)
    p.box((0, 1.48, -0.375), (1.02, 1.36, 0.010), "glass", 0.0, rot=(0.07, 0, 0))
    p.box((0, 0.98, 0.20), (0.46, 0.12, 0.44), "ink", 0.040)
    p.box((0, 1.26, 0.40), (0.44, 0.50, 0.11), "ink", 0.045, rot=(0.14, 0, 0))
    p.box((0, 0.84, 0.22), (0.34, 0.18, 0.34), "frame", 0.0)
    for s in (-1, 1):
        p.rod((s * 0.30, 0.76, -0.06), (s * 0.28, 1.14, -0.12), 0.013, "steel", 6, 0.0)
        p.merge(lib.ball(0.030), "ink", Matrix.Translation((s * 0.28, 1.15, -0.12)))
    for s in (-1, 1):
        p.cyl((s * 0.42, 2.20, -0.535), 0.052, 0.05, "light", "z", seg=12, r=0.008)
    up(p, [(2.25, 0.0), (2.25, 0.070), (2.28, 0.070), (2.36, 0.058), (2.385, 0.030), (2.39, 0.0)], "city_amber", (-0.36, 0, 0.40), 14)
    # Ausleger, Stiel, Löffel
    def beam(line, w):
        p.merge(lib.prism(lib.rounded(line, 0.05, 3), Z, Y, X, -w / 2, w / 2), "tint")
    p.box((0, 0.74, -0.66), (0.30, 0.34, 0.24), "frame", 0.03, seg=1)
    beam([(-0.62, 0.66), (-0.62, 0.90), (-1.02, 1.80), (-1.42, 2.02), (-2.02, 1.86), (-2.02, 1.70), (-1.46, 1.80), (-1.18, 1.64), (-0.82, 0.66)], 0.17)
    beam([(-1.82, 1.98), (-1.96, 2.06), (-2.12, 1.94), (-2.24, 0.86), (-2.10, 0.84), (-1.92, 1.60)], 0.13)
    for a, b, r in (((0, 0.80, -0.80), (0, 1.36, -1.10), 0.045), ((0, 1.98, -1.22), (0, 2.10, -1.70), 0.040)):
        m = tuple(u + (v - u) * 0.55 for u, v in zip(a, b))
        p.rod(a, m, r, "frame", 10, 0.0)
        p.rod(m, b, r * 0.55, "steel", 8, 0.0)
    p.rod((0, 2.10, -1.70), (0, 1.98, -1.90), 0.030, "frame", 8, 0.0)
    for at in ((0, 0.78, -0.72), (0, 1.80, -1.98), (0, 0.88, -2.17)):
        p.cyl(at, 0.050, 0.23, "steel", "x", seg=12, r=0.006)
    scoop = [(-2.06, 0.92), (-2.26, 0.94), (-2.46, 0.78), (-2.50, 0.54), (-2.34, 0.34), (-2.08, 0.32), (-2.02, 0.42), (-2.10, 0.50), (-2.28, 0.50), (-2.34, 0.60), (-2.30, 0.74), (-2.10, 0.80)]
    p.merge(lib.prism(scoop, Z, Y, X, -0.24, 0.24), "frame")
    for s in (-1, 1):
        cheek = [(-2.08, 0.90), (-2.26, 0.92), (-2.44, 0.78), (-2.48, 0.55), (-2.33, 0.36), (-2.08, 0.34)]
        p.merge(lib.prism(cheek, Z, Y, X, *sorted((s * 0.24, s * 0.262))), "frame")
    for k in range(4):
        p.box((-0.18 + k * 0.12, 0.365, -2.00), (0.050, 0.034, 0.13), "steel", 0.008, seg=1)
    # Ein Vogelnest auf dem Dach: So lange steht er schon
    p.torus((0.30, 2.285, 0.30), 0.115, 0.038, "city_soil", "y", 12, 6)
    for k in range(3):
        p.merge(lib.ball(0.034), "white", Matrix.Translation((0.30 + 0.045 * math.cos(k * 2.1), 2.285, 0.30 + 0.045 * math.sin(k * 2.1))) @ Matrix.Diagonal((1, 1.2, 1, 1)))
    p.build()


def cable_drum():
    """Kabeltrommel mit Leerrohr, 1,5 m Durchmesser; die Achse liegt auf X."""
    p = Model("kabeltrommel")
    r = 0.75
    for s in (-1, 1):
        x = s * 0.44
        p.cyl((x, r, 0), r, 0.075, "wood", "x", seg=30, r=0.012)
        for k in range(7):                                                     # Fugen der Bretter
            z = -0.54 + k * 0.18
            h = math.sqrt(r * r - z * z) - 0.03
            p.box((x + s * 0.0378, r, z), (0.002, h * 2, 0.010), "city_soil", 0.0)
        p.cyl((x + s * 0.045, r, 0), 0.115, 0.030, "steel", "x", seg=18, r=0.006)
        p.cyl((x + s * 0.056, r, 0), 0.055, 0.020, "ink", "x", seg=14, r=0.0)
        for k in range(6):
            a = math.tau * k / 6
            p.cyl((x + s * 0.040, r + math.sin(a) * 0.30, math.cos(a) * 0.30), 0.022, 0.022, "steel", "x", seg=8, r=0.0)
    p.cyl((0, r, 0), 0.40, 0.82, "wood", "x", seg=20, r=0.0)
    turns = 9
    for k in range(turns):                                                     # oberste Lage des Leerrohrs
        p.torus((-0.355 + k * 0.0888, r, 0), 0.545 + 0.010 * (k % 2), 0.047, "blink", "x", 26, 6)
    p.tube(curve([(0.30, 0.205, 0.10), (0.32, 0.10, -0.30), (0.20, 0.047, -0.75), (-0.15, 0.047, -1.05), (-0.42, 0.047, -1.00)], 4), 0.046, "blink", seg=7)
    for s in (-1, 1):                                                          # Keil gegen Wegrollen
        p.merge(lib.prism([(0.30, 0.0), (0.62, 0.0), (0.62, 0.20)], Z, Y, X, s * 0.44 - 0.05, s * 0.44 + 0.05), "city_soil")
    p.build()


def site_sign():
    """Bauschild, 2,5 × 1,7 m, Text setzt das Spiel (CityDecor)."""
    p = Model("bauschild")
    for s in (-1, 1):
        p.box((s * 0.92, 1.20 - FOOT / 2, 0.065), (0.11, 2.40 + FOOT, 0.09), "wood", 0.014, seg=1)
        p.rod((s * 0.92, 1.35, 0.10), (s * 0.92, 0.0, 0.85), 0.032, "wood", 7, 0.0)
    p.box((0, 1.62, 0), (2.50, 1.62, 0.040), "white", 0.012, seg=1)
    with p.on("-z", (0, 1.62, -0.0204)) as q:
        q.ink(rect(0, 0, 2.42, 1.54), "paint")
        q.ink(rect(0, 0, 2.34, 1.46), "white", 2)
        q.ink(rect(0, 0.56, 2.34, 0.34), "blink", 3)
        q.ink(rect(0, -0.62, 2.34, 0.22), "ink", 3)
        # Bündel aus Fasern, die rechts auseinanderlaufen
        for k, mat in enumerate(("blink", "pcb", "paint", "city_red", "damper")):
            y = -0.24 + (k - 2) * 0.012
            pts = [(0.42, y), (0.62, y), (0.80, -0.24 + (k - 2) * 0.05), (1.00, -0.24 + (k - 2) * 0.11)]
            top = [(a, b + 0.008) for a, b in pts]
            q.ink([(a, b - 0.008) for a, b in pts] + top[::-1], mat, 4)
            q.ink(circle(1.00, -0.24 + (k - 2) * 0.11, 0.024, 10), mat, 5)
    p.build()


def build():
    swing()
    slide()
    seesaw()
    spring_rider()
    sandbox()
    pit()
    soil_heap()
    barrier()
    cone()
    excavator()
    cable_drum()
    site_sign()
