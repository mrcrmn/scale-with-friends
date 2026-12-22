"""Alles zum Schlafen in der Garage: Feldbett, zusammengeklappte Feldbetten, Decke, Schlafmütze, Wecker.

Ergebnis: assets/models/sleep.glb, je Modell ein Objekt:
- feldbett: steht auf dem Boden, Kopfende bei -Z, Tuch auf Höhe COT_Y; „tint“ färbt das Tuch
- feldbett_zu: Bündel mit gerollter Decke, steht aufrecht, Trageseite +Z
- decke, schlafmuetze: im Körpermaß des Blobs (Bauchmitte bei y = 0,6, vorn ist -Z), hängen an BlobModel.pivot
- wecker: steht auf dem Boden, vorn ist +Z; Knoten „Stunde“, „Minute“ und „Klöppel“
- zett: ein Z zum Aufsteigen
- pappschild: hängt an der Wand, vorn ist +Z; die Schrift kommt im Spiel dazu

Wie ein Blob liegt (LIE, FLAT, WIDE, SINK, TILT), steht genauso in actors/blob/blob_sleep.gd.

    blender -b --factory-startup -P tools/blender/build_sleep.py -- --preview <ordner>
"""

import importlib
import math
import os
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from swf_lib import X, Y, Z, prism, rounded
from tech_parts import Model, circle, rect

SOFT = 50.0
TAU = math.tau

# Körper des Blobs wie in build_blob.py
MID, HALF, RAD = 0.6, 0.624, 0.42
TOP = MID + HALF
# Lage im Bett wie in blob_sleep.gd
LIE, FLAT, WIDE, SINK, TILT = 1.02, 0.72, 1.04, 0.05, 0.10
COT_Y = 0.42


def body_r(y):
    u = max(-1.0, min(1.0, (y - MID) / HALF))
    r = RAD * (1.0 - abs(u) ** 2.25) ** (1.0 / 2.25)
    return r * (1.0 - 0.055 * u) * (1.0 - 0.035 * math.exp(-((u - 0.06) / 0.24) ** 2))


def lying():
    """Körpermaß -> Bett (Ursprung Mitte der Matratze, -Z zum Kopfkissen, +Y nach oben)."""
    s, c = math.sin(TILT), math.cos(TILT)
    m = Matrix(((-LIE * WIDE, 0, 0, 0), (0, LIE * s, -LIE * FLAT * c, 0), (0, -LIE * c, -LIE * FLAT * s, 0), (0, 0, 0, 1)))
    m.translation = Vector((0, RAD * LIE * FLAT - SINK, 0)) - (m @ Vector((0, MID, 0)))
    return m


def at(x=0.0, y=0.0, z=0.0, yaw=0.0, pitch=0.0, roll=0.0):
    return Matrix.Translation(Vector((x, y, z))) @ lib._rot((pitch, yaw, roll))


def soft(p, c, s, mat, r=0.012, rot=(0, 0, 0)):
    return p.box(c, s, mat, r, rot, 1)


def cloth(p, grid, mat, thick=0.012, xf=None):
    """Stoff aus einem Punktgitter (Zeilen): Ober- und Unterseite, Saum rundum; mat(Spalte, Zeile) -> Name.
    Die Oberseite zeigt nach du × dv."""
    nz, nx = len(grid) - 1, len(grid[0]) - 1
    up = [[None] * (nx + 1) for _ in range(nz + 1)]
    for j in range(nz + 1):
        for i in range(nx + 1):
            du = grid[j][min(i + 1, nx)] - grid[j][max(i - 1, 0)]
            dv = grid[min(j + 1, nz)][i] - grid[max(j - 1, 0)][i]
            up[j][i] = grid[j][i] + du.cross(dv).normalized() * thick
    cells = {}
    for j in range(nz):
        for i in range(nx):
            cells.setdefault(mat(i, j), []).append((i, j))
    loop = [(i, 0) for i in range(nx)] + [(nx, j) for j in range(nz)] + [(i, nz) for i in range(nx, 0, -1)] + [(0, j) for j in range(nz, 0, -1)]
    for name, list_ in cells.items():
        bm = bmesh.new()
        for i, j in list_:
            c = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
            bm.faces.new([bm.verts.new(up[b][a]) for a, b in c])
            bm.faces.new([bm.verts.new(grid[b][a]) for a, b in reversed(c)])
        for (a, b), (c, d) in zip(loop, loop[1:] + loop[:1]):
            if mat(min(a, c, nx - 1), min(b, d, nz - 1)) == name:
                bm.faces.new([bm.verts.new(v) for v in (up[b][a], grid[b][a], grid[d][c], up[d][c])])
        p.merge(bm, name, xf)
    bmesh.ops.remove_doubles(p.bm, verts=p.bm.verts, dist=2e-4)
    return p


def pillow(p, xf, w, h, t, mat, n=8):
    """Kissen, flach in der x-y-Ebene, mit spitzen Ecken; mat(Spalte, Zeile) -> Name."""
    def spot(i, j, side):
        u, v = 2.0 * i / n - 1.0, 2.0 * j / n - 1.0
        fat = (max(0.0, 1 - u * u) * max(0.0, 1 - v * v)) ** 0.42
        return Vector((u * w * 0.5 * (1 - 0.09 * (1 - v * v)), v * h * 0.5 * (1 - 0.09 * (1 - u * u)), side * t * 0.5 * fat))
    for side in (1, -1):
        cells = {}
        for i in range(n):
            for j in range(n):
                cells.setdefault(mat(i, j), []).append((i, j))
        for name, list_ in cells.items():
            bm = bmesh.new()
            for i, j in list_:
                q = [bm.verts.new(spot(a, b, side)) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
                bm.faces.new(q if side > 0 else q[::-1])
            p.merge(bm, name, xf)
    bmesh.ops.remove_doubles(p.bm, verts=p.bm.verts, dist=1e-5)
    return p


# --- Feldbett -------------------------------------------------------------------------------------

LENGTH, WIDTH = 1.86, 0.86


def cot():
    """Altes Armee-Feldbett: Holzholme in einem Tuch, drei gekreuzte Beinpaare, Kopfkissen."""
    p = Model("feldbett")
    hx, hz = WIDTH / 2, LENGTH / 2
    for sx in (-1, 1):
        p.rod((sx * hx, COT_Y, -hz), (sx * hx, COT_Y, hz), 0.021, "wood", 12, 0.006)
        for z in (-hz, 0.0, hz):                                               # Beschläge
            p.rod((sx * hx, COT_Y, z - 0.022), (sx * hx, COT_Y, z + 0.022), 0.0265, "steel", 12, 0.003)
    for sz in (-1, 1):                                                         # Spannlatten an den Enden
        soft(p, (0, COT_Y + 0.004, sz * (hz - 0.012)), (WIDTH - 0.03, 0.034, 0.022), "wood", 0.007)
    for z in (-0.70, 0.0, 0.70):
        reach = math.hypot(2 * hx - 0.10, COT_Y)
        lean = math.atan2(COT_Y, 2 * hx - 0.10)
        for s in (-1, 1):
            soft(p, (s * 0.02, COT_Y * 0.5 - 0.004, z + s * 0.014), (reach, 0.044, 0.022), "wood", 0.007, (0, 0, s * lean))
            soft(p, (s * -(hx - 0.045), 0.012, z + s * 0.014), (0.062, 0.024, 0.034), "ink", 0.006)
        p.turned([(-0.031, 0.0), (-0.031, 0.013), (-0.026, 0.016), (0.026, 0.016), (0.031, 0.013), (0.031, 0.0)], "steel", (0, COT_Y * 0.5 - 0.004, z), "z", 10)

    # Tuch: um die Holme genäht, hängt in der Mitte durch, wo der Schläfer liegt am tiefsten
    nx, nz = 14, 22

    def sheet(i, j):
        u, v = 2 * i / nx - 1, 2 * j / nz - 1
        z = v * (hz - 0.045)
        sag = 0.045 * (1 - u ** 2) * (1 - 0.55 * abs(v) ** 3) + 0.018 * (1 - u ** 2) * math.exp(-((z + 0.08) / 0.35) ** 2)
        wrinkle = 0.004 * math.sin(j * 1.9 + u * 3.0) * u ** 2
        return Vector((u * hx, COT_Y + 0.020 - sag + wrinkle, z))
    grid = [[sheet(i, j) for i in range(nx, -1, -1)] for j in range(nz + 1)]
    cloth(p, grid, lambda _i, j: "cream" if j in (1, nz - 2) else "tint", 0.006)
    for sx in (-1, 1):                                                         # Saumrohr um den Holm
        for a, b in ((-hz + 0.045, -0.06), (0.06, hz - 0.045)):
            p.rod((sx * hx, COT_Y, a), (sx * hx, COT_Y, b), 0.0285, "tint", 12, 0.004)
    # Aufgenähter Flicken und Kopfkissen, etwas schief
    with p.placed(at(0.27, COT_Y + 0.0045, 0.55, 0.35, 0, 0.10) @ Matrix.Rotation(-math.pi / 2, 4, "X")) as q:
        q.plate(rect(0, 0, 0.13, 0.12), "gar_mustard", -0.004, 0.0075, 0.014)
    pillow(p, at(0.02, COT_Y + 0.030, -0.66, 0.06) @ Matrix.Rotation(-math.pi / 2, 4, "X"), 0.60, 0.40, 0.15,
           lambda i, _j: "gar_navy" if i in (1, 6) else "white")
    p.build(SOFT)


def folded():
    """Dasselbe Bett zusammengeklappt: Latten im Tuch, zwei Gurte, die Decke obendrauf gerollt. 1 m hoch."""
    p = Model("feldbett_zu")
    w, d, y0, y1 = 0.235, 0.150, 0.085, 0.90
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * (w / 2 - 0.045), sz * (d / 2 - 0.040)
            top = 0.985 - 0.02 * (sx + sz)
            p.rod((x, 0.0, z), (x * 0.96, top, z), 0.021, "wood", 12, 0.006)
            p.rod((x, 0.0, z), (x, 0.028, z), 0.0255, "ink", 12, 0.004)
            p.rod((x * 0.96, top - 0.045, z), (x * 0.96, top - 0.005, z), 0.0255, "steel", 12, 0.003)
    # Tuchwickel mit Falten: Umriss atmet leicht über die Höhe, an den Gurten eingeschnürt
    rings = []
    straps = (0.27, 0.70)
    base = rounded(rect(0, 0, w, d), 0.05, 5)
    for k in range(25):
        y = y0 + (y1 - y0) * k / 24
        tight = 1 - 0.09 * sum(math.exp(-((y - s) / 0.035) ** 2) for s in straps)
        ring = []
        for i, (x, z) in enumerate(base):
            f = tight * (1 + 0.022 * math.sin(i * 1.7 + y * 6.0))
            ring.append((x * f, y + 0.006 * math.sin(i * 0.9), z * f))
        rings.append(ring)
    p.loft(rings, "tint")
    # Offene Tuchkante, die sich um die Ecke legt
    soft(p, (0.045, (y0 + y1) / 2, d / 2 + 0.001), (0.012, y1 - y0 - 0.05, 0.010), "cream", 0.004, (0, 0, 0.02))
    for y in straps:
        path = rounded(rect(0, 0, w * 0.93 + 0.008, d * 0.93 + 0.008), 0.05, 5)
        bm = prism(path, X, Z, Y, y - 0.017, y + 0.017)
        p.merge(bm, "gar_walnut")
        with p.placed(at(-0.03, y, d * 0.465 + 0.006)) as q:                   # Schnalle
            for bx, by, bw, bh in ((0, 0.020, 0.052, 0.007), (0, -0.020, 0.052, 0.007), (-0.0225, 0, 0.007, 0.047), (0.0225, 0, 0.007, 0.047), (0.004, 0, 0.044, 0.005)):
                soft(q, (bx, by, 0.004), (bw, bh, 0.007), "steel", 0.002)
    # Tragegriff
    p.tube([(0.0, 0.60, d / 2 - 0.004), (0.0, 0.575, d / 2 + 0.028), (0.0, 0.485, d / 2 + 0.034), (0.0, 0.395, d / 2 + 0.028), (0.0, 0.37, d / 2 - 0.004)], 0.011, "gar_walnut", seg=8)
    # Gerollte Decke, oben quer aufgeschnallt: Rolle mit Schnecke an den Enden
    ry, rz, r = 0.80, d / 2 + 0.062, 0.070
    for k, (a, b, mat) in enumerate(((-0.165, -0.110, "gar_mustard"), (-0.110, -0.085, "cream"), (-0.085, 0.085, "gar_mustard"), (0.085, 0.110, "cream"), (0.110, 0.165, "gar_mustard"))):
        cap = 0.012
        prof = [(a, 0.0), (a, r), (b, r), (b, 0.0)]
        if k == 0:
            prof = [(a - cap, 0.0), (a - cap, r - cap), (a, r), (b, r), (b, 0.0)]
        elif k == 4:
            prof = [(a, 0.0), (a, r), (b, r), (b + cap, r - cap), (b + cap, 0.0)]
        p.turned(prof, mat, (0, ry, rz), "x", 22)
    for sx in (-1, 1):
        spiral = [(sx * 0.1785, ry + math.sin(t * 0.55) * (0.008 + 0.0034 * t), rz + math.cos(t * 0.55) * (0.008 + 0.0034 * t)) for t in range(16)]
        p.tube(spiral, 0.0032, "gar_red", seg=5)
    for x in (-0.055, 0.055):
        p.turned([(-0.011, r - 0.004), (-0.011, r + 0.004), (0.011, r + 0.004), (0.011, r - 0.004)], "gar_walnut", (x, ry, rz), "x", 22)
    p.build(SOFT)


# --- Was der Schläfer trägt ---------------------------------------------------------------------------

def blanket():
    """Decke von der Brust bis zu den Schienbeinen (sie ist zu kurz): liegt auf dem Bauch, fällt an den
    Seiten über die Kante und schlägt Falten. Gebaut im Bett, abgelegt im Körpermaß."""
    p = Model("decke")
    lie = lying()
    nx, nz = 34, 20
    y0, y1 = 0.625, 0.105                                                      # von der Brust zu den Füßen
    # Maschenreihen dichter an den Kanten, damit der Umschlag rund wird
    side = 0.40                                                                # Stoff, der seitlich herunterhängt (m)

    def spot(i, j):
        v = j / nz
        y = y0 + (y1 - y0) * v
        r = body_r(y) * LIE
        a, b = r * WIDE + 0.022, r * FLAT + 0.020
        s = (2 * i / nx - 1)
        sgn = -1 if s < 0 else 1
        s = abs(s)
        c = lie @ Vector((0, y, 0))
        over = 0.70                                                            # bis hier liegt sie auf, danach hängt sie
        slack = 0.012 * math.sin(v * 9.0 + s * 5.0) * s + 0.006 * math.sin(v * 21.0 + sgn * 1.3) * s
        if s <= over:
            t = s / over * math.pi * 0.5
            x, h = a * math.sin(t), b * math.cos(t)
            x, h = x + slack * 0.4, h + slack * 0.6
        else:
            d = (s - over) / (1 - over)
            wave = math.sin(v * 17.0 + sgn * 0.8) + 0.5 * math.sin(v * 31.0 + sgn)
            x = a + 0.030 * d + 0.020 * d * wave + slack * 0.4
            h = -side * d - 0.012 * d * wave
        # Vorn liegt der Rand etwas auf, an den Füßen auch
        flare = 0.012 * math.exp(-(v / 0.06) ** 2) + 0.018 * math.exp(-((1 - v) / 0.08) ** 2)
        zz = c.z + 0.012 * math.sin(s * 8.0 + sgn) * (0.4 + v)
        return Vector((sgn * (x + flare * min(1.0, s * 1.4)), c.y + h + flare * max(0.0, 1 - s), zz))
    grid = [[spot(i, j) for i in range(nx + 1)] for j in range(nz + 1)]
    grid.reverse()

    def plaid(i, j):
        j = nz - 1 - j
        if j < 2:
            return "cream"                                                     # umgeschlagener Rand
        if j in (6, 14) or i in (5, 14, 19, 28):
            return "gar_red" if j not in (6, 14) or i not in (5, 14, 19, 28) else "gar_navy"
        return "tint"
    cloth(p, grid, plaid, 0.013, lie.inverted())
    p.build(60)


def off_head(v, gap=0.014):
    """Punkt vom Scheitel aus nach außen schieben, bis er über der Haut liegt (Innenseite der Falte)."""
    c = Vector((0, 0.95, 0))
    while c.y < v.y < MID + HALF + gap and math.hypot(v.x, v.z) < body_r(v.y) + gap and (v - c).length < 0.6:
        v = c + (v - c) * 1.01
    return v


def nightcap():
    """Zipfelmütze: sitzt auf dem Scheitel, der Zipfel fällt zur Seite aufs Kissen."""
    p = Model("schlafmuetze")
    ring = []
    y0, seg = 1.030, 32
    # Mütze folgt dem Kopf und läuft in den Zipfel aus
    line = [Vector((0, y0, 0)), Vector((0, 1.10, 0)), Vector((0.004, 1.17, 0.002)), Vector((0.020, 1.235, 0.010)), Vector((0.058, 1.310, 0.028)),
            Vector((0.130, 1.362, 0.060)), Vector((0.214, 1.362, 0.095)), Vector((0.292, 1.312, 0.130)), Vector((0.345, 1.232, 0.160))]
    radii = [body_r(y0) + 0.016, body_r(1.10) + 0.020, body_r(1.17) + 0.028, 0.176, 0.128, 0.092, 0.066, 0.045, 0.026]
    path, rr = [], []
    for k in range(len(line) - 1):                                             # weich nachziehen
        a, b = line[max(k - 1, 0)], line[k]
        c, d = line[k + 1], line[min(k + 2, len(line) - 1)]
        for q in range(4):
            t = q / 4
            path.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
            rr.append(radii[k] + (radii[k + 1] - radii[k]) * t)
    path.append(line[-1])
    rr.append(radii[-1])
    for k, q in enumerate(path):
        d = (path[min(k + 1, len(path) - 1)] - path[max(k - 1, 0)]).normalized()
        u = d.cross(Vector(Z)).normalized()
        w = u.cross(d).normalized()
        pleat = 1 + 0.03 * math.sin(k * 1.3) * min(1.0, k / 12)
        ring.append([off_head(q + (u * math.cos(TAU * i / seg) + w * math.sin(TAU * i / seg)) * rr[k] * pleat) for i in range(seg)])
    for k in range(len(ring) - 1):
        bm = bmesh.new()
        a, b = ([bm.verts.new(v) for v in r] for r in (ring[k], ring[k + 1]))
        for i in range(seg):
            bm.faces.new((a[i], a[(i + 1) % seg], b[(i + 1) % seg], b[i]))
        p.merge(bm, "gar_navy" if (k // 3) % 2 else "tint")
    bmesh.ops.remove_doubles(p.bm, verts=p.bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces)
    # Umgeschlagener Rand
    R = body_r(y0)
    p.turned([(y0 - 0.030, R - 0.012), (y0 - 0.034, R + 0.014), (y0 - 0.022, R + 0.030), (y0 + 0.012, R + 0.034), (y0 + 0.034, R + 0.026), (y0 + 0.040, R + 0.004)], "white", (0, 0, 0), "y", 32)
    bm = bmesh.new()                                                           # Bommel
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=0.058)
    for v in bm.verts:
        v.co *= 1 + 0.07 * math.sin(v.co.x * 160) * math.sin(v.co.y * 150) * math.sin(v.co.z * 170 + 1)
    p.merge(bm, "white", Matrix.Translation(line[-1] + Vector((0.022, -0.045, 0.012))))
    p.build(60)


# --- Wecker und Z ----------------------------------------------------------------------------------------

def clock():
    """Wecker mit zwei Glocken, steht auf der Fensterbank. 0,19 m hoch."""
    p = Model("wecker")
    cy, r = 0.088, 0.066
    p.turned([(-0.030, 0.0), (-0.030, r - 0.012), (-0.022, r - 0.002), (0.018, r - 0.002), (0.024, r + 0.004), (0.030, r + 0.002), (0.030, r - 0.008), (0.024, r - 0.010)], "gar_red", (0, cy, 0), "z", 32)
    p.turned([(0.0238, r - 0.009), (0.0238, 0.0)], "white", (0, cy, 0), "z", 32)
    with p.placed(Matrix.Translation((0, cy, 0.0242))) as q:
        for k in range(12):
            a = TAU * k / 12
            big = k % 3 == 0
            w, h = (0.0055, 0.013) if big else (0.003, 0.007)
            c, s = math.cos(a), math.sin(a)
            q.ink([(c * x - s * y, s * x + c * y) for x, y in ((-w / 2, 0.050 - h), (w / 2, 0.050 - h), (w / 2, 0.050), (-w / 2, 0.050))])
    for sx in (-1, 1):
        with p.placed(at(sx * 0.047, cy + 0.066, 0, 0, 0, -sx * 0.62)) as q:
            q.turned([(-0.006, 0.0), (-0.006, 0.026), (-0.001, 0.030), (0.010, 0.026), (0.019, 0.015), (0.023, 0.0)], "gar_gold", (0, 0, 0), "y", 20)
            q.turned([(0.021, 0.0), (0.021, 0.006), (0.028, 0.006), (0.031, 0.0)], "steel", (0, 0, 0), "y", 10)
        p.rod((sx * 0.034, cy - 0.052, 0.004), (sx * 0.056, 0.004, 0.010), 0.0062, "steel", 10, 0.002)
        p.merge(lib.ball(0.0092), "gar_gold", Matrix.Translation((sx * 0.056, 0.009, 0.010)))
    p.rod((0, 0.02, -0.024), (0, 0.004, -0.036), 0.005, "steel", 8, 0.0)
    p.tube([(-0.020, cy + 0.085, 0.0), (-0.020, cy + 0.108, 0.0), (-0.010, cy + 0.120, 0.0), (0.010, cy + 0.120, 0.0), (0.020, cy + 0.108, 0.0), (0.020, cy + 0.085, 0.0)], 0.0042, "steel", seg=8)
    p.build(SOFT)
    for name, length, width, z in (("Stunde", 0.028, 0.0062, 0.0262), ("Minute", 0.044, 0.0042, 0.0282)):
        h = Model(name, origin=(0, cy, z), parent="wecker")
        with h.placed(Matrix.Translation((0, cy, z))) as q:
            q.plate(rect(0, length / 2 - 0.005, width, length + 0.010), "ink", 0.0, 0.0012, width * 0.45, 2)
            q.plate(circle(0, 0, 0.0052, 12), "ink", 0.0, 0.0018)
        h.build(SOFT)
    h = Model("Klöppel", origin=(0, cy + 0.060, 0), parent="wecker")
    h.rod((0, cy + 0.060, 0), (0, cy + 0.088, 0), 0.0030, "steel", 8, 0.0)
    h.turned([(-0.010, 0.0), (-0.010, 0.0075), (0.010, 0.0075), (0.010, 0.0)], "steel", (0, cy + 0.091, 0), "x", 12)
    h.build(SOFT)


def zed():
    """Pummeliges Z, 0,2 m hoch, Mitte im Ursprung."""
    p = Model("zett")
    w, h, t = 0.085, 0.10, 0.034
    outline = [(-w, h), (w, h), (w, h - t), (-w + 0.058, -h + t), (w, -h + t), (w, -h), (-w, -h), (-w, -h + t), (w - 0.058, h - t), (-w, h - t)]
    bm = prism(rounded(outline, 0.010, 3), X, Y, Z, -0.022, 0.022)
    rim = [e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co).normalized().z) < 0.01]
    bmesh.ops.bevel(bm, geom=rim, offset=0.008, segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
    p.merge(bm, "white")
    p.build(SOFT)


def sign():
    """Abgerissenes Stück Karton mit zwei Klebestreifen, 0,34 × 0,24 m."""
    p = Model("pappschild")
    ragged = [(-0.170, 0.110), (-0.02, 0.118), (0.165, 0.112), (0.172, 0.01), (0.166, -0.100), (0.10, -0.112), (0.055, -0.101), (0.0, -0.117), (-0.07, -0.106), (-0.12, -0.119), (-0.168, -0.108), (-0.174, 0.0)]
    p.plate(ragged, "card", 0.0, 0.006, 0.004)
    for x, turn in ((-0.135, 0.65), (0.140, -0.55)):
        with p.placed(at(x, 0.108, 0.0, 0, 0, turn)) as q:
            q.plate(rect(0, 0, 0.085, 0.030), "tape", 0.004, 0.0078, 0.002)
    p.build(SOFT)


stage = lib.Stage("SWF_Sleep", "sleep.glb", "Sleep")
ALL = [cot, folded, blanket, nightcap, clock, zed, sign]
for build in ALL:
    build()


def sheets(folder):
    """Vorschau: jedes Modell einzeln von schräg vorn oben."""
    import bpy
    views = {"decke": (0.5, 0.35, -1.0), "schlafmuetze": (0.4, 0.2, -1.0), "wecker": (0.35, 0.25, 1.0)}
    keep = dict(lib.PARTS)
    for q in keep.values():
        q.object.hide_render = True
    for m in [q for q in keep.values() if not q.parent]:
        group = [m] + [q for q in keep.values() if q.parent == m.name]
        for q in group:
            q.object.hide_render = False
        lib.PARTS.clear()
        lib.PARTS.update({q.name: q for q in group})
        stage.root.name = m.name
        stage.preview(folder, [("v", views.get(m.name, (0.75, 0.6, 1.0)), 0.0)], (640, 520))
        for ob in [o for o in stage.scene.collection.objects if o.type in ("LIGHT", "CAMERA")]:
            bpy.data.objects.remove(ob, do_unlink=True)
        for q in group:
            q.object.hide_render = True
    stage.root.name = "Sleep"
    lib.PARTS.clear()
    lib.PARTS.update(keep)
    for q in keep.values():
        q.object.hide_render = False


if "--preview" in sys.argv:
    sheets(sys.argv[sys.argv.index("--preview") + 1])
    sys.argv.remove("--preview")
tech.shelve()
result = stage.finish()
print("SLEEP", result["total"], result["tris"])
