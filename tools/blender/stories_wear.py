"""Frisuren, Hüte, Brillen und Bärte der Bewohner. Spieler tragen Antenne oder einen Hut aus dem
Kleiderschrank; die Nachbarn erkennt man daran, dass sie Haare haben. Siehe build_stories.py.

Maße im Körperraum der Blobs wie in build_blob.py: Boden y = 0, Scheitel y = 1,224, vorn ist -z.
„tint“ ist die Haarfarbe."""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
from homes_parts import puff
from tech_parts import Model

MID, HALF, RAD, TOP = 0.6, 0.624, 0.42, 1.224
EYES = (0.128, 0.835)


def body_r(y):
    """Radius des Körpers auf Höhe y (wie build_blob.py)."""
    u = max(-1.0, min(1.0, (y - MID) / HALF))
    r = RAD * (1.0 - abs(u) ** 2.25) ** (1.0 / 2.25)
    return r * (1.0 - 0.055 * u) * (1.0 - 0.035 * math.exp(-((u - 0.06) / 0.24) ** 2))


def skull(a, y, out=0.0):
    """Punkt auf dem Kopf: Winkel a (0 = vorn, positiv nach rechts), Höhe y."""
    r = body_r(y) + out
    return Vector((math.sin(a) * r, y, -math.cos(a) * r))


def height_of(r):
    """Höhe auf der oberen Kopfhälfte, in der der Körper den Radius r hat."""
    lo, hi = 0.75, TOP
    for _ in range(30):
        mid = (lo + hi) * 0.5
        lo, hi = (mid, hi) if body_r(mid) > r else (lo, mid)
    return lo


def cap(p, mat, front=1.09, back=0.80, out=0.03, seg=36, rows=7, wave=0.0, peak=0.0):
    """Haube, die vorn höher ansetzt als hinten: Haaransatz, Kopftuch, Mütze. Folgt der Kopfform."""
    bm = bmesh.new()
    grid = []
    for k in range(seg):
        a = math.tau * k / seg
        low = back + (front - back) * (0.5 + 0.5 * math.cos(a)) ** 0.8 + wave * math.sin(a * 9.0) - peak * math.exp(-(math.sin(a * 0.5) / 0.16) ** 2)
        column = [skull(a, low, 0.004), skull(a, low + 0.012, out * 0.8)]
        edge = body_r(low + 0.03)
        for i in range(rows):
            t = i / rows
            r = edge * math.cos(t * math.pi * 0.5)
            y = max(height_of(r), low + 0.03)
            slope = (body_r(min(y + 0.004, TOP)) - body_r(y - 0.004)) / 0.008 if y < TOP - 0.004 else -30.0
            n = Vector((1.0, -slope, 0.0)).normalized()
            column.append(Vector((math.sin(a) * (r + n.x * out), y + n.y * out, -math.cos(a) * (r + n.x * out))))
        grid.append([bm.verts.new(v) for v in column])
    tip = bm.verts.new((0, TOP + out, 0))
    for k in range(seg):
        a, b = grid[k], grid[(k + 1) % seg]
        for i in range(len(a) - 1):
            bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
        bm.faces.new((a[-1], b[-1], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)


def lathe(p, prof, mat, seg=28, xf=None):
    p_xf = xf or Matrix()
    with p.placed(p_xf) as q:
        q.turned(prof, mat, (0, 0, 0), "y", seg)


def wear_bun():
    p = Model("wear_bun")
    cap(p, "tint", 1.08, 0.72, 0.028, peak=-0.02)
    puff(p, (0, 1.32, 0.06), 0.125, "tint", 3, 0.9)
    p.torus((0, 1.245, 0.045), 0.075, 0.018, "home_red", "y", 16, 6)
    p.build(60)


def wear_curls():
    p = Model("wear_curls")
    rnd = random.Random(3)
    cap(p, "tint", 1.09, 0.84, 0.03, seg=24, rows=5)
    for y, n, size in ((1.02, 9, 0.085), (1.13, 9, 0.092), (1.215, 5, 0.088)):
        for k in range(n):
            a = math.tau * (k + 0.5 * (n % 2)) / n
            if y < 1.1 and abs(math.sin(a * 0.5)) < 0.5:
                continue
            v = skull(a, min(y, 1.205), 0.012)
            puff(p, v, size * rnd.uniform(0.9, 1.1), "tint", 1, 0.95)
    p.build(60)


def wear_curlers():
    """Lockenwickler: Der Besuch kommt immer zu früh."""
    p = Model("wear_curlers")
    cap(p, "tint", 1.08, 0.78, 0.03)
    for y, turns in ((1.10, (0.0, 0.95, -0.95, 2.0, -2.0, math.pi)), (1.20, (0.0, 1.6, -1.6, math.pi))):
        for a in turns:
            r = body_r(y) + 0.03
            c = (math.sin(a) * r, y + 0.025, -math.cos(a) * r)
            with p.placed(Matrix.Translation(c) @ Matrix.Rotation(-a, 4, "Y")) as q:
                q.cyl((0, 0, 0), 0.05, 0.19, "home_pink" if y < 1.15 else "home_sky", "x", seg=10, r=0.008)
                for m in (-1, 1):
                    q.cyl((m * 0.096, 0, 0), 0.03, 0.006, "home_rose", "x", seg=8, r=0.0)
    p.build(60)


def wear_ponytail():
    p = Model("wear_ponytail")
    cap(p, "tint", 1.05, 0.74, 0.028, peak=0.03)
    p.torus((0, 1.12, 0.34), 0.05, 0.02, "home_sun", "z", 12, 6)
    for k, r in enumerate((0.075, 0.09, 0.085, 0.065, 0.04)):
        puff(p, (0, 1.12 - 0.075 * k * k * 0.32, 0.40 + 0.062 * k), r, "tint", 2, 1.0)
    p.build(60)


def wear_pigtails():
    p = Model("wear_pigtails")
    cap(p, "tint", 1.07, 0.76, 0.028)
    for m in (-1, 1):
        p.torus((m * 0.36, 1.09, 0.03), 0.045, 0.02, "home_red", "x", 12, 6)
        for k, r in enumerate((0.075, 0.085, 0.06)):
            puff(p, (m * (0.43 + 0.055 * k), 1.09 - 0.07 * k * k * 0.6, 0.04), r, "tint", 2, 1.0)
    p.build(60)


def wear_tufts():
    """Oben licht, an den Seiten reicht es noch."""
    p = Model("wear_tufts")
    for m in (-1, 1):
        for a, y, r in ((1.35, 0.99, 0.075), (1.75, 0.96, 0.085), (2.2, 0.94, 0.085), (2.7, 0.93, 0.08)):
            puff(p, skull(m * a, y, 0.0), r, "tint", 2, 1.0)
    for k in range(3):
        a = (k - 1) * 0.5
        p.tube([(a * 0.03, 1.215, 0.0), (a * 0.10, 1.29, -0.02), (a * 0.22, 1.33, -0.07)], 0.009, "tint", seg=5)
    p.build(60)


def wear_mohawk():
    p = Model("wear_mohawk")
    for k in range(8):
        t = k / 7
        a = -0.95 + 2.3 * t
        y, z = math.cos(a), math.sin(a)
        c = Vector((0, 0.80 + 0.43 * y, 0.40 * z))
        tall = 0.21 * math.sin(math.pi * (0.18 + 0.72 * t))
        out = Vector((0, y, z))
        p.merge(cone(c - out * 0.03, c + out * tall, 0.062), "home_neon_pink" if k % 2 else "home_rose")
    p.build(60)


def cone(a, b, r):
    bm = bmesh.new()
    d = b - a
    bmesh.ops.create_cone(bm, cap_ends=True, segments=9, radius1=r, radius2=0.008, depth=d.length)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) * 0.5) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4(), verts=bm.verts)
    return bm


def wear_wild():
    """Frisur nach dem Selbstversuch mit der Spule auf dem Dach."""
    p = Model("wear_wild")
    rnd = random.Random(8)
    cap(p, "tint", 1.10, 0.86, 0.025, seg=24, rows=5)
    for k in range(26):
        a = 0.75 + (math.tau - 1.5) * ((k * 0.618) % 1.0)
        y = 0.95 + 0.25 * ((k * 0.41) % 1.0)
        v = skull(a, y)
        out = Vector((v.x, 0.10 + (y - 0.95) * 1.6, v.z)).normalized()
        p.merge(cone(v - out * 0.02, v + out * rnd.uniform(0.13, 0.22), 0.05), "tint")
    p.build(50)


def wear_straw():
    p = Model("wear_straw")
    tilt = Matrix.Translation((0, 1.07, 0.02)) @ Matrix.Rotation(0.10, 4, "X")
    lathe(p, [(-0.03, 0.0), (-0.03, 0.30), (-0.035, 0.56), (-0.02, 0.575), (-0.005, 0.56), (0.004, 0.34), (0.05, 0.325), (0.16, 0.29), (0.215, 0.22), (0.225, 0.0)], "home_sand", 32, tilt)
    lathe(p, [(0.004, 0.0), (0.004, 0.345), (0.065, 0.333), (0.07, 0.0)], "home_red", 32, tilt)
    p.build(50)


def wear_nightcap():
    p = Model("wear_nightcap")
    lathe(p, [(1.03, 0.0), (1.03, body_r(1.03) + 0.02), (1.06, body_r(1.06) + 0.05), (1.10, body_r(1.10) + 0.035), (1.11, 0.0)], "white", 32)
    pts = [(0, 1.10, 0), (0.02, 1.24, 0.02), (0.10, 1.36, 0.06), (0.24, 1.39, 0.10), (0.36, 1.28, 0.12), (0.42, 1.13, 0.12)]
    sizes = (0.325, 0.25, 0.175, 0.12, 0.075, 0.04)
    horn(p, pts, sizes, ("home_blue", "home_sky"))
    puff(p, (0.43, 1.09, 0.12), 0.065, "white", 3, 1.0)
    p.build(60)


def horn(p, pts, sizes, mats, seg=20):
    """Schlauch mit wechselnder Dicke, geringelt in zwei Farben."""
    fine, wide = [], []
    n = 12
    for k in range(n + 1):
        t = k / n * (len(pts) - 1)
        i = min(int(t), len(pts) - 2)
        f = t - i
        f = f * f * (3 - 2 * f) * 0.3 + f * 0.7
        fine.append(Vector(pts[i]).lerp(Vector(pts[i + 1]), f))
        wide.append(sizes[i] + (sizes[i + 1] - sizes[i]) * f)
    rings = []
    for k, c in enumerate(fine):
        d = (fine[min(k + 1, n)] - fine[max(k - 1, 0)]).normalized()
        side = d.cross(Vector((0, 0, 1))).normalized()
        up = side.cross(d).normalized()
        rings.append([c + (side * math.cos(math.tau * s / seg) + up * math.sin(math.tau * s / seg)) * wide[k] for s in range(seg)])
    for k in range(n):
        bm = bmesh.new()
        a, b = [bm.verts.new(v) for v in rings[k]], [bm.verts.new(v) for v in rings[k + 1]]
        for s in range(seg):
            bm.faces.new((a[s], a[(s + 1) % seg], b[(s + 1) % seg], b[s]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mid = sum((f.normal.dot(f.calc_center_median() - (fine[k] + fine[k + 1]) * 0.5) for f in bm.faces))
        if mid < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        p.merge(bm, mats[(k // 2) % len(mats)])


def wear_santa():
    """Weihnachtsmütze samt Bart, ganzjährig."""
    p = Model("wear_santa")
    lathe(p, [(1.03, 0.0), (1.03, body_r(1.03) + 0.02), (1.055, body_r(1.055) + 0.06), (1.10, body_r(1.10) + 0.055), (1.12, 0.0)], "white", 32)
    horn(p, [(0, 1.10, 0), (-0.01, 1.25, 0.02), (-0.08, 1.38, 0.05), (-0.22, 1.40, 0.08), (-0.34, 1.28, 0.10)], (0.325, 0.25, 0.165, 0.10, 0.05), ("home_red",))
    puff(p, (-0.36, 1.23, 0.10), 0.07, "white", 3, 1.0)
    beard(p, "white")
    p.build(60)


def beard(p, mat):
    for a, y, r in ((0.62, 0.70, 0.075), (0.50, 0.61, 0.085), (0.27, 0.555, 0.09), (0.0, 0.53, 0.10)):
        for m in ((-1, 1) if a else (1,)):
            v = skull(m * a, y, 0.0)
            puff(p, (v.x, v.y, v.z), r, mat, 2, 1.0)
    for m in (-1, 1):
        puff(p, skull(m * 0.13, 0.762, 0.018), 0.05, mat, 1, 0.6)


def wear_beard():
    p = Model("wear_beard")
    beard(p, "tint")
    p.build(60)


def wear_moustache():
    p = Model("wear_moustache")
    for m in (-1, 1):
        for a, y, r in ((0.07, 0.768, 0.042), (0.16, 0.760, 0.040), (0.25, 0.752, 0.030), (0.325, 0.762, 0.018)):
            puff(p, skull(m * a, y, 0.022), r, "tint", 1, 0.75)
    p.build(60)


def spectacles(p, rim, lens=None, r=0.118, thick=0.012):
    z = -(body_r(EYES[1]) + 0.082)
    for m in (-1, 1):
        c = (m * (EYES[0] + 0.004), EYES[1] + 0.004, z)
        p.torus(c, r, thick, rim, "z", 22, 6)
        if lens:
            p.cyl(c, r, 0.01, lens, "z", seg=22, r=0.0)
        p.tube([(m * (EYES[0] + r), EYES[1] + 0.02, z), (m * 0.36, EYES[1] + 0.04, z + 0.20), (m * 0.415, EYES[1] + 0.05, -0.02)], 0.010, rim, seg=6)
    p.tube([(-0.022, EYES[1] + 0.02, z), (0, EYES[1] + 0.035, z - 0.008), (0.022, EYES[1] + 0.02, z)], 0.010, rim, seg=6)


def wear_glasses():
    p = Model("wear_glasses")
    spectacles(p, "home_net")
    p.build(60)


def wear_shades():
    p = Model("wear_shades")
    spectacles(p, "ink", "home_night", 0.112, 0.014)
    p.build(60)


def wear_goggles():
    """Schweißerbrille aus Kupfer, hochgeschoben."""
    p = Model("wear_goggles")
    lathe(p, [(1.055, body_r(1.055) + 0.004), (1.055, body_r(1.055) + 0.022), (1.105, body_r(1.105) + 0.026), (1.105, body_r(1.105) + 0.006)], "home_timber", 28)
    for m in (-1, 1):
        with p.placed(Matrix.Translation((m * 0.095, 1.085, -body_r(1.085) - 0.01)) @ Matrix.Rotation(-0.35, 4, "X")) as q:
            q.cyl((0, 0, -0.02), 0.082, 0.07, "home_rust", "z", seg=18, r=0.01)
            q.cyl((0, 0, -0.057), 0.06, 0.008, "home_water", "z", seg=18, r=0.0)
    p.build(50)


def wear_bandana():
    p = Model("wear_bandana")
    cap(p, "tint", 1.05, 0.92, 0.022)
    for k in range(14):
        a = math.tau * ((k * 0.618) % 1.0)
        y = 1.10 + 0.09 * ((k * 0.37) % 1.0)
        v = skull(a, y, 0.017)
        n = Vector((v.x, 0.9 * (y - 0.95), v.z)).normalized()
        p.merge(disc(v + n * 0.006, n, 0.017), "white")
    for m in (-1, 1):
        p.merge(cone(Vector((0, 0.93, body_r(0.93) + 0.01)), Vector((m * 0.12, 0.80, body_r(0.93) + 0.10)), 0.045), "tint")
    puff(p, (0, 0.935, body_r(0.93) + 0.025), 0.045, "tint", 1, 1.0)
    p.build(50)


def disc(c, n, r):
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, cap_ends=True, segments=9, radius=r)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(c) @ n.to_track_quat("Z", "Y").to_matrix().to_4x4(), verts=bm.verts)
    return bm


def wear_hardhat():
    p = Model("wear_hardhat")
    lathe(p, [(1.05, 0.0), (1.05, body_r(1.05) + 0.045), (1.065, body_r(1.05) + 0.05), (1.10, body_r(1.05) + 0.02), (1.20, 0.27), (1.27, 0.16), (1.295, 0.0)], "home_sun", 32)
    p.merge(brim(1.052, 0.17), "home_sun")
    p.tube([(0, 1.12, -0.335), (0, 1.235, -0.24), (0, 1.302, -0.08), (0, 1.302, 0.08), (0, 1.235, 0.24), (0, 1.12, 0.335)], 0.028, "home_sun", seg=8)
    p.build(50)


def brim(y, reach):
    """Schirm vorn, eine Sichel um den Kopf."""
    bm = bmesh.new()
    n = 16
    rows = [[], [], [], []]
    for k in range(n + 1):
        a = -1.25 + 2.5 * k / n
        out = reach * math.cos(a / 1.25 * math.pi * 0.5) ** 0.7
        r = body_r(y) + 0.01
        for row, (rr, yy) in zip(rows, ((r, y + 0.012), (r + out, y - 0.02), (r + out, y - 0.035), (r, y - 0.008))):
            row.append(bm.verts.new((math.sin(a) * rr, yy, -math.cos(a) * rr)))
    for k in range(n):
        for i in range(4):
            a, b = rows[i], rows[(i + 1) % 4]
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def wear_captain():
    p = Model("wear_captain")
    lathe(p, [(1.05, 0.0), (1.05, body_r(1.05) + 0.02), (1.13, body_r(1.05) + 0.03), (1.13, 0.0)], "home_night", 32)
    lathe(p, [(1.13, 0.0), (1.13, body_r(1.05) + 0.03), (1.19, body_r(1.05) + 0.10), (1.225, body_r(1.05) + 0.09), (1.25, 0.20), (1.255, 0.0)], "white", 32, Matrix.Translation((0, 0.02, 0)) @ Matrix.Rotation(0.05, 4, "X"))
    p.merge(brim(1.055, 0.13), "ink")
    z = -(body_r(1.05) + 0.045)
    p.torus((0, 1.125, z), 0.016, 0.006, "home_sun", "z", 10, 5)
    p.rod((0, 1.11, z), (0, 1.055, z), 0.007, "home_sun", seg=5, r=0.0)
    p.tube([(-0.035, 1.082, z), (-0.02, 1.06, z), (0, 1.053, z), (0.02, 1.06, z), (0.035, 1.082, z)], 0.007, "home_sun", seg=5)
    p.build(50)


def wear_foil():
    """Aluhut, handgefaltet."""
    p = Model("wear_foil")
    rnd = random.Random(12)
    bm = bmesh.new()
    seg = 15
    rings = []
    for y, r in ((1.02, body_r(1.02) + 0.075), (1.05, body_r(1.05) + 0.03), (1.15, 0.30), (1.27, 0.20), (1.40, 0.10)):
        rings.append([bm.verts.new((math.sin(math.tau * k / seg) * (r + rnd.uniform(-0.016, 0.016)), y + rnd.uniform(-0.014, 0.014), -math.cos(math.tau * k / seg) * (r + rnd.uniform(-0.016, 0.016)))) for k in range(seg)])
    tip = bm.verts.new((0.05, 1.53, 0.02))
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            m = (k + 1) % seg
            bm.faces.new((a[k], a[m], b[m]))
            bm.faces.new((a[k], b[m], b[k]))
    for k in range(seg):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % seg], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "steel")
    p.build(8)


WEAR = [wear_bun, wear_curls, wear_curlers, wear_ponytail, wear_pigtails, wear_tufts, wear_mohawk, wear_wild, wear_straw, wear_nightcap, wear_santa,
        wear_beard, wear_moustache, wear_glasses, wear_shades, wear_goggles, wear_bandana, wear_hardhat, wear_captain, wear_foil]
