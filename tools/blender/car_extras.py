"""Zubehör und Anbauten für die Verkehrsautos: Dachlasten, Schilder, Leuchten, Fahrräder, Kleinkram.

Jeder Baustein füllt ein Bauteil, die Lage kommt vom Fahrzeug (Godot-Koordinaten, Meter).
"""

import math

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
from car_parts import CarPart, shift, stamp
from swf_lib import X, Y, Z, ball, prism, rounded


def loft(p, rings, mat, close=True):
    """Haut über eine Folge gleich langer Punktringe."""
    bm = bmesh.new()
    rows = [[bm.verts.new(Vector(q)) for q in ring] for ring in rings]
    n = len(rows[0])
    for a, b in zip(rows, rows[1:]):
        for k in range(n if close else n - 1):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    if close:
        bm.faces.new(rows[0])
        bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return p.merge(bm, mat)


def soft_prism(p, poly, u, v, w, w0, w1, mat, edge=0.03, origin=(0, 0, 0), seg=3):
    """Ausgezogener Umriss mit runden Kanten an beiden Enden."""
    bm = prism(poly, u, v, w, w0, w1, origin)
    axis = Vector(w)
    rim = [e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co).normalized().dot(axis)) < 0.5]
    bmesh.ops.bevel(bm, geom=rim, offset=edge, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
    return p.merge(bm, mat)


def panel(p, s, side, at, size, r, mat, d=0.012, sink=0.012, cuts=(8, 2)):
    """Blende mit runden Ecken, die der Außenhaut s folgt (Shell.pad rundet nur die Kanten)."""
    w, h = size
    bm = prism(rounded([(-w * 0.5, -h * 0.5), (w * 0.5, -h * 0.5), (w * 0.5, h * 0.5), (-w * 0.5, h * 0.5)], r, 5), X, Y, Z, 0.0, d + sink)
    top = [e for e in bm.edges if all(v.co.z > d + sink - 1e-5 for v in e.verts)]
    bmesh.ops.bevel(bm, geom=top, offset=min(0.006, d * 0.45), segments=1, affect="EDGES", clamp_overlap=True)
    for axis, n, full in ((X, cuts[0], w), (Y, cuts[1], h)):
        for k in range(1, n):
            lib.slice_at(bm, axis, -full * 0.5 + full * k / n)
    return s.wrap(p, bm, side, at, mat, 0.0, -sink)


# --- Leuchten und Schilder ----------------------------------------------------------------------------

def beacon(p, at, r=0.07):
    """Rundumleuchte: dunkler Fuß, orange Haube."""
    x, y, z = at
    p.cyl((x, y + 0.015, z), r * 1.12, 0.05, "ink", seg=18, r=0.012)
    p.cyl((x, y + 0.03 + r * 0.85, z), r, r * 1.7, "car_beacon", seg=18, r=r * 0.42, r2=r * 0.86)


def light_bar(p, at, w=0.9):
    """Warnbalken mit zwei Rundumleuchten."""
    x, y, z = at
    p.box((x, y + 0.03, z), (w, 0.05, 0.16), "ink", 0.018)
    for s in (-1, 1):
        p.box((x + s * w * 0.33, y + 0.115, z), (w * 0.31, 0.13, 0.15), "car_beacon", 0.045, seg=3)
        p.box((x + s * w * 0.10, y + 0.035, z), (0.03, 0.07, 0.17), "steel", 0.008, seg=1)
    p.box((x, y + 0.10, z), (w * 0.22, 0.10, 0.13), "white", 0.03)


def spots(p, xs, y, z, r=0.075, lift=0.10):
    """Zusatzscheinwerfer auf einem Rohr quer über dem Dach."""
    p.rod((xs[0] - 0.12, y, z), (xs[-1] + 0.12, y, z), 0.020, "ink", seg=10)
    for x in (xs[0] - 0.06, xs[-1] + 0.06):
        p.rod((x, y - lift, z + 0.03), (x, y, z), 0.016, "ink", seg=8, r=0.0)
    for x in xs:
        p.cyl((x, y + 0.075, z), r, 0.07, "ink", "z", seg=18, r=0.02)
        p.cyl((x, y + 0.075, z - 0.028), r * 0.82, 0.03, "light", "z", seg=18, r=0.01)


def roof_sign(p, at, w=0.44, h=0.16, mat="sign"):
    """Dachschild auf einem Magnetfuß; die Schrift setzt CarText."""
    at = Vector(at)
    p.box(at + Vector((0, 0.012, 0)), (w, 0.035, 0.17), "ink", 0.014)
    p.box(at + Vector((0, 0.025 + h * 0.5, 0)), (w * 0.91, h, 0.13), mat, 0.045, seg=3)


# --- Dachlasten ---------------------------------------------------------------------------------------

def bars(p, zs, y, x, foot=0.07, mat="dark"):
    """Querträger auf dem Dach: Rohr mit zwei Füßen je Träger."""
    for z in zs:
        p.box((0, y, z), (x * 2, 0.028, 0.055), mat, 0.012)
        for s in (-1, 1):
            p.box((s * (x - 0.05), y - foot * 0.5, z), (0.05, foot, 0.075), mat, 0.014)


def straps(p, zs, at, w, h, mat="ink"):
    """Spanngurte quer über eine Ladung (at = Mitte unten)."""
    x, y, _ = at
    for z in zs:
        p.box((x, y + h * 0.5, z), (w + 0.012, h + 0.012, 0.035), mat, 0.02, seg=1)


def roof_box(p, z0, z1, y, w=0.72, h=0.30, x=0.0, mat="ink"):
    """Dachbox: vorn flach und spitz, hinten hoch."""
    n = z1 - z0
    side = [(z0, y + 0.06), (z0 + n * 0.10, y), (z1 - 0.06, y), (z1, y + 0.08), (z1 - 0.05, y + h), (z0 + n * 0.45, y + h)]
    k = [0.05, 0.10, 0.05, 0.06, 0.10, 0.5]
    rings = []
    outline = rounded(side, k, 4)
    for t in (-1.0, -0.94, -0.80, 0.0, 0.80, 0.94, 1.0):
        # zu den Seiten hin flacher: gewölbter Deckel
        f = {1.0: 0.72, 0.94: 0.90}.get(abs(t), 1.0)
        mid = y + h * 0.36
        rings.append([(x + t * w * 0.5, mid + (py - mid) * f, z0 + n * 0.5 + (pz - z0 - n * 0.5) * (0.97 + 0.03 * f)) for pz, py in outline])
    loft(p, rings, mat)
    p.box((x, y + h * 0.40, (z0 + z1) * 0.5), (w + 0.012, 0.014, n * 0.90), "steel", 0.004, seg=1)
    for z in (z0 + n * 0.35, z0 + n * 0.75):
        p.box((x + w * 0.5, y + h * 0.36, z), (0.03, 0.05, 0.09), "chrome", 0.010)


def surfboard(p, at, n=1.9, w=0.46, mat="cream", stripe="accent", turn=0.0):
    """Surfbrett flach liegend, Spitze nach vorn; drei Finnen zeigen nach oben."""
    at = Vector(at)
    turned = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Y")
    half = []
    for i in range(15):
        t = i / 14
        half.append((w * 0.5 * math.sin(math.pi * min(1.0, t * 1.06) ** 0.72) ** 0.62 if 0 < t < 1 else 0.02, -n * 0.5 + n * t))
    half[-1] = (w * 0.20, n * 0.5)
    for scale, y0, y1, m in ((1.0, 0.0, 0.045, mat), (0.16, 0.044, 0.050, stripe)):
        rings = []
        for hx, z in half:
            rock = 0.10 * max(0.0, (-z / n - 0.18)) ** 1.6 * 4.0
            a = hx * scale
            r = min(a * 0.5, 0.02)
            rings.append([(turned @ Vector(q)) for q in ((-a, y0 + rock + 0.022, z), (-a + r, y0 + rock, z), (a - r, y0 + rock, z), (a, y0 + rock + 0.022, z),
                                                        (a - r, y1 + rock, z), (-a + r, y1 + rock, z))])
        loft(p, rings, m)
    for dx, z in ((-0.11, 0.36), (0.11, 0.36), (0.0, 0.42)):
        bm = prism([(0.0, 0.0), (0.12, 0.0), (0.13, 0.10)], Z, Y, X, -0.006, 0.006)
        p.merge(bm, stripe, turned @ shift(dx * w / 0.46, 0.045, z * n - 0.02))


def canoe(p, at, n=3.3, w=0.74, mat="accent"):
    """Kanu kieloben auf dem Dach."""
    x, y, z = at
    rings = []
    for i in range(17):
        t = -1.0 + 2.0 * i / 16
        half = w * 0.5 * max(0.02, (1.0 - abs(t) ** 2.4)) ** 0.75
        low = 0.12 * abs(t) ** 5
        top = 0.33 - 0.05 * abs(t) ** 2 - 0.12 * abs(t) ** 7
        rings.append([(x + half * math.cos(a), y + low * (1.0 - math.sin(a)) + (top - 0.02) * math.sin(a) ** 0.75, z + t * n * 0.5)
                      for a in [math.pi * k / 10 for k in range(11)]])
    loft(p, rings, mat)
    p.tube([(r[5][0], r[5][1] + 0.006, r[5][2]) for r in rings], 0.016, "wood", seg=6)
    for s in (0, 10):
        p.tube([r[s] for r in rings], 0.020, "wood", seg=6)


def mattress(p, at, w=1.15, n=1.7):
    """Matratze mit Spanngurten, vorn vom Fahrtwind hochgebogen."""
    x, y, z = at
    rings = []
    for i in range(9):
        t = i / 8
        lift = 0.16 * max(0.0, 0.35 - t) ** 1.5 * 4.0
        sag = -0.02 * math.sin(math.pi * t)
        sec = rounded([(-w * 0.5, 0.0), (w * 0.5, 0.0), (w * 0.5, 0.17), (-w * 0.5, 0.17)], 0.055, 2)
        k = 0.97 if i in (0, 8) else 1.0
        rings.append([(x + a * k, y + 0.085 + (b - 0.085) * k + lift + sag, z - n * 0.5 + n * t) for a, b in sec])
    loft(p, rings, "cream")
    for i in range(4):
        q = -w * 0.5 + w * (i + 0.5) / 4
        p.tube([(x + q, r[0][1] + 0.171, r[0][2]) for r in rings[1:-1]], 0.012, "bench", seg=6)
    for t in (0.34, 0.74):
        p.box((x, y + 0.085, z - n * 0.5 + n * t), (w + 0.02, 0.20, 0.035), "ink", 0.03, seg=1)


def suitcase(p, at, size, mat, turn=0.0):
    """Koffer mit Riemen und Griff, Griff nach hinten."""
    at = Vector(at)
    w, h, d = size
    xf = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Y")

    def build(q):
        q.box((0, h * 0.5, 0), size, mat, min(0.05, h * 0.3), seg=3)
        for s in (-1, 1):
            q.box((s * w * 0.28, h * 0.5, 0), (0.035, h + 0.012, d + 0.012), "wood", min(0.05, h * 0.3), seg=1)
        q.tube([(-0.07, h * 0.55, d * 0.5), (-0.06, h * 0.55, d * 0.5 + 0.04), (0.06, h * 0.55, d * 0.5 + 0.04), (0.07, h * 0.55, d * 0.5)], 0.011, "ink", seg=6)
    stamp(p, build, xf)


# --- Fahrrad, Anhängerkupplung, Flügel ------------------------------------------------------------------

def bicycle(p, xf, mat="accent"):
    """Fahrrad in der Ebene z/y (Vorderrad bei -z), Reifen auf y = 0."""
    def build(q):
        r = 0.31
        for z in (-0.50, 0.50):
            q.tube([(0, r + r * math.sin(a), z + r * math.cos(a)) for a in [math.tau * k / 18 for k in range(19)]], 0.020, "tire", seg=5)
            q.cyl((0, r, z), 0.035, 0.07, "steel", "x", seg=10, r=0.0)
            for k in range(3):
                a = math.pi * k / 3 + 0.3
                d = Vector((0, math.sin(a), math.cos(a))) * (r - 0.01)
                q.rod(Vector((0, r, z)) - d, Vector((0, r, z)) + d, 0.005, "steel", seg=5, r=0.0)
        head, crank, seat, back = (0, 0.80, -0.36), (0, 0.30, 0.06), (0, 0.78, 0.20), (0, r, 0.50)
        for a, b in ((head, crank), (crank, seat), (seat, (0, 0.74, -0.35)), (seat, back), (crank, back)):
            q.rod(a, b, 0.017, mat, seg=8, r=0.0)
        q.tube([(0, 0.93, -0.33), head, (0, 0.62, -0.42), (0, r, -0.50)], 0.016, mat, seg=8)
        q.tube([(-0.22, 0.97, -0.22), (-0.20, 0.96, -0.32), (0, 0.93, -0.34), (0.20, 0.96, -0.32), (0.22, 0.97, -0.22)], 0.013, "ink", seg=6)
        q.box((0, 0.87, 0.23), (0.13, 0.05, 0.24), "ink", 0.022)
        q.rod(seat, (0, 0.86, 0.22), 0.012, "steel", seg=8, r=0.0)
        q.cyl((0.02, 0.30, 0.06), 0.085, 0.012, "steel", "x", seg=16, r=0.0)
        for s in (-1, 1):
            q.box((s * 0.09, 0.30 + s * 0.15, 0.06), (0.08, 0.02, 0.05), "ink", 0.006, seg=1)
            q.rod((s * 0.035, 0.30, 0.06), (s * 0.045, 0.30 + s * 0.15, 0.06), 0.010, "steel", seg=6, r=0.0)
    stamp(p, build, xf)


def hitch(p, y, z):
    """Anhängerkupplung mit Steckdose; z = Hinterkante des Autos."""
    p.rod((0, y, z - 0.28), (0, y, z + 0.09), 0.026, "frame", seg=10)
    p.rod((0, y, z + 0.07), (0, y + 0.09, z + 0.09), 0.020, "steel", seg=10)
    p.merge(ball(0.034), "chrome", shift(0, y + 0.115, z + 0.09))
    p.box((0.13, y + 0.02, z - 0.01), (0.07, 0.07, 0.05), "ink", 0.014)


def wing(p, at, w=1.3, h=0.26):
    """Viel zu großer Heckflügel; at = Mitte der Klappe."""
    x, y, z = at
    for s in (-1, 1):
        soft_prism(p, rounded([(z - 0.10, y - 0.03), (z + 0.10, y - 0.03), (z + 0.20, y + h), (z + 0.02, y + h)], 0.02, 2), Z, Y, X, s * w * 0.30 - 0.014, s * w * 0.30 + 0.014, "ink", 0.006, seg=1)
        soft_prism(p, rounded([(z - 0.06, y + h - 0.09), (z + 0.32, y + h - 0.09), (z + 0.34, y + h + 0.10), (z + 0.02, y + h + 0.07)], 0.03, 2), Z, Y, X, s * w * 0.5 - 0.014, s * w * 0.5 + 0.014, "paint", 0.006, seg=1)
    foil = rounded([(z - 0.04, y + h), (z + 0.28, y + h + 0.055), (z + 0.29, y + h + 0.075), (z - 0.02, y + h + 0.035)], [0.012, 0.004, 0.004, 0.03], 3)
    p.merge(prism(foil, Z, Y, X, -w * 0.5, w * 0.5), "paint")


# --- Kleinkram ----------------------------------------------------------------------------------------

def cone(p, at, h=0.42):
    """Verkehrskegel mit weißem Ring."""
    x, y, z = at
    p.box((x, y + 0.018, z), (h * 0.72, 0.036, h * 0.72), "ink", 0.012)
    r = h * 0.27
    for t0, t1, mat in ((0.03, 0.42, "car_orange"), (0.42, 0.68, "white"), (0.68, 1.0, "car_orange")):
        a, b = r * (1 - 0.84 * t0), r * (1 - 0.84 * t1)
        p.cyl((x, y + h * (t0 + t1) * 0.5, z), a, h * (t1 - t0), mat, r2=b, seg=16, r=0.0)


def curtain(p, x, y0, y1, z0, z1, mat="car_cloth", waves=4, depth=0.016):
    """Vorhang längs der Seitenwand: gewelltes Tuch von y0 bis y1."""
    n = waves * 4
    line = [(x + depth * math.sin(math.tau * waves * k / n), z0 + (z1 - z0) * k / n) for k in range(n + 1)]
    poly = [(a - 0.005, b) for a, b in line] + [(a + 0.005, b) for a, b in reversed(line)]
    p.merge(prism(poly, X, Z, Y, y0, y1), mat)


def plush(p, at, k=1.0, mat="wood", turn=0.0):
    """Teddybär, sitzend, Blick nach -z."""
    def build(q):
        q.merge(ball(0.13), mat, shift(0, 0.13, 0) @ Matrix.Diagonal((1.0, 1.05, 0.85, 1.0)))
        q.merge(ball(0.115), mat, shift(0, 0.335, -0.01))
        q.merge(ball(0.05), "cream", shift(0, 0.31, -0.105) @ Matrix.Diagonal((1.0, 0.8, 0.7, 1.0)))
        q.merge(ball(0.016), "ink", shift(0, 0.325, -0.142))
        for s in (-1, 1):
            q.merge(ball(0.045), mat, shift(s * 0.085, 0.425, 0.0))
            q.merge(ball(0.015), "ink", shift(s * 0.045, 0.365, -0.108))
            q.rod((s * 0.10, 0.20, -0.02), (s * 0.20, 0.12, -0.08), 0.042, mat, seg=10, r=0.02)
            q.rod((s * 0.06, 0.05, -0.04), (s * 0.12, 0.045, -0.20), 0.048, mat, seg=10, r=0.02)
    stamp(p, build, shift(*at) @ Matrix.Rotation(turn, 4, "Y") @ Matrix.Diagonal((k, k, k, 1.0)))


def dog(p, at, mat="wood", turn=0.0):
    """Hund, sitzend, Blick nach -z; schaut gern hinten heraus."""
    def build(q):
        q.merge(ball(0.15), mat, shift(0, 0.17, 0.04) @ Matrix.Diagonal((0.9, 1.25, 0.95, 1.0)))
        q.merge(ball(0.12), mat, shift(0, 0.42, -0.05))
        q.box((0, 0.385, -0.17), (0.105, 0.085, 0.14), "cream", 0.038, seg=3)
        q.merge(ball(0.024), "ink", shift(0, 0.415, -0.24))
        q.box((0.0, 0.335, -0.20), (0.05, 0.015, 0.09), "rear", 0.006, rot=(-0.5, 0, 0))
        for s in (-1, 1):
            q.box((s * 0.115, 0.42, -0.03), (0.035, 0.16, 0.09), "ink", 0.016, rot=(0, 0, s * 0.35))
            q.merge(ball(0.017), "ink", shift(s * 0.05, 0.455, -0.152))
        q.cyl((0, 0.325, -0.015), 0.092, 0.030, "accent", seg=16, r=0.0)
    stamp(p, build, shift(*at) @ Matrix.Rotation(turn, 4, "Y"))


def potted(p, at, h=0.5, mat="grass", pot="car_cloth"):
    """Topfpflanze: Kübel, Stamm, drei Laubkugeln."""
    x, y, z = at
    p.cyl((x, y + 0.11, z), 0.12, 0.22, pot, r2=0.155, seg=18, r=0.012)
    p.cyl((x, y + 0.205, z), 0.130, 0.03, "ink", seg=18, r=0.0)
    p.rod((x, y + 0.2, z), (x, y + h * 0.75, z), 0.020, "wood", seg=8, r=0.0)
    for dx, dy, dz, r in ((0, 0.80, 0, 0.19), (0.10, 0.62, 0.06, 0.14), (-0.09, 0.60, -0.07, 0.13)):
        p.merge(ball(r * h / 0.6), mat, shift(x + dx, y + h * dy + 0.08, z + dz))


def server(p, at, h=0.95, turn=0.0):
    """Abgelegter Serverschrank, eine Leuchte blinkt noch."""
    def build(q):
        q.box((0, h * 0.5, 0), (0.56, h, 0.50), "ink", 0.02)
        n = int(h / 0.115)
        for i in range(n):
            y = 0.08 + i * (h - 0.12) / n
            q.box((0, y + 0.035, -0.252), (0.48, 0.078, 0.018), "frame" if i % 3 else "engine", 0.006, seg=1)
            for k in range(2 if i % 3 else 1):
                q.box((0.18 - k * 0.05, y + 0.035, -0.264), (0.025, 0.018, 0.008), "led" if i % 2 else "rear", 0.0)
    stamp(p, build, shift(*at) @ Matrix.Rotation(turn, 4, "Y"))


def barrow(p, at, mat="grass"):
    """Mülltonne auf zwei Rädern, Deckelgriff nach hinten (+z)."""
    x, y, z = at
    rings = []
    for t in (0.0, 0.03, 0.97, 1.0):
        k = 0.90 + 0.10 * t
        w, d = 0.52 * k, 0.56 * k
        sec = rounded([(-w * 0.5, -d * 0.5), (w * 0.5, -d * 0.5), (w * 0.5, d * 0.5), (-w * 0.5, d * 0.5)], 0.05, 3)
        rings.append([(x + a, y + 0.06 + 0.84 * t, z + b) for a, b in sec])
    loft(p, rings, mat)
    p.box((x, y + 0.935, z), (0.58, 0.06, 0.62), mat, 0.028, seg=3)
    p.rod((x - 0.20, y + 0.90, z + 0.36), (x + 0.20, y + 0.90, z + 0.36), 0.018, mat, seg=8)
    for s in (-1, 1):
        p.rod((x + s * 0.20, y + 0.88, z + 0.28), (x + s * 0.20, y + 0.90, z + 0.36), 0.015, mat, seg=8, r=0.0)
        p.cyl((x + s * 0.27, y + 0.10, z + 0.22), 0.10, 0.05, "tire", "x", seg=16, r=0.015)


def bag(p, at, r, mat="ink", squash=0.85):
    """Voller Müllsack mit verdrehtem Zipfel."""
    x, y, z = at
    p.merge(ball(r), mat, shift(x, y + r * squash, z) @ Matrix.Diagonal((1.0, squash, 0.95, 1.0)))
    p.cyl((x, y + r * squash * 1.98, z), r * 0.10, r * 0.35, mat, r2=r * 0.24, seg=10, r=0.0)
