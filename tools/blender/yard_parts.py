"""Bausteine für Werkzeug, Logistik und Industrie (build_tools.py, build_logistics.py, build_industry_decor.py).

Ergänzt tech_parts um dünne Drähte und Gitter (acht Dreiecke je Stab), Siebensegment-Ziffern,
Schraffuren und Paletten. Koordinaten wie überall: Y oben, -Z vorne, Meter.
"""

import math

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
from swf_lib import X, Y, Z
from tech_parts import rect

SEGMENTS = {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc", "7": "abc",
            "8": "abcdefg", "9": "abcdfg", "-": "g", " ": "", "V": "fedcb", "E": "afged", "r": "eg", "A": "abcefg", "o": "gedc"}


def wires(p, pairs, r, mat, sides=4, caps=False):
    """Viele dünne Stäbe [(a, b), …] in einem Netz, ohne Deckel."""
    bm = bmesh.new()
    for a, b in pairs:
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        up = Vector(X) if abs(d.x) < 0.9 else Vector(Y)
        side = d.cross(up).normalized()
        up = side.cross(d)
        rings = []
        for at in (a, b):
            rings.append([bm.verts.new(at + (up * math.cos((k + 0.5) * math.tau / sides) + side * math.sin((k + 0.5) * math.tau / sides)) * r)
                          for k in range(sides)])
        for k in range(sides):
            bm.faces.new((rings[0][k], rings[0][(k + 1) % sides], rings[1][(k + 1) % sides], rings[1][k]))
        if caps:
            bm.faces.new(list(reversed(rings[0])))
            bm.faces.new(rings[1])
    _outward(bm)
    return p.merge(bm, mat)


def _outward(bm):
    """Normalen offener Stäbe nach außen drehen (recalc_face_normals rät bei offenen Netzen)."""
    seen = set()
    for f in bm.faces:
        if f in seen:
            continue
        island, stack = [], [f]
        seen.add(f)
        while stack:
            g = stack.pop()
            island.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in seen:
                        seen.add(h)
                        stack.append(h)
        c = sum((v.co for g in island for v in g.verts), Vector()) / sum(len(g.verts) for g in island)
        flip = [g for g in island if g.normal.dot(g.calc_center_median() - c) < 0]
        if flip:
            bmesh.ops.reverse_faces(bm, faces=flip)
    bm.normal_update()


def grid(p, at, u, v, w, h, nu, nv, r, mat):
    """Gitter in der Ebene u/v um at: nu Stäbe entlang v, nv Stäbe entlang u (Ränder zählen mit)."""
    o, u, v = Vector(at), Vector(u), Vector(v)
    pairs = []
    for i in range(nu):
        x = w * (i / (nu - 1) - 0.5)
        pairs.append((o + u * x - v * h * 0.5, o + u * x + v * h * 0.5))
    for j in range(nv):
        y = h * (j / (nv - 1) - 0.5)
        pairs.append((o + v * y - u * w * 0.5, o + v * y + u * w * 0.5))
    return wires(p, pairs, r, mat)


def digits(q, text, x, y, h, mat, z, gap=0.32):
    """Siebensegment-Anzeige, x = linker Rand, y = Mitte; ein Punkt im Text setzt einen Dezimalpunkt."""
    w, t = h * 0.52, h * 0.13
    out = []
    for ch in text:
        if ch == ".":
            out.append((x - w * gap * 0.5, y - h * 0.5 + t * 0.5, t, t))
            continue
        for s in SEGMENTS[ch]:
            cx = x + w * 0.5
            out.append({"a": (cx, y + h * 0.5 - t * 0.5, w - t, t), "g": (cx, y, w - t, t), "d": (cx, y - h * 0.5 + t * 0.5, w - t, t),
                        "b": (x + w - t * 0.5, y + h * 0.25, t, h * 0.42), "c": (x + w - t * 0.5, y - h * 0.25, t, h * 0.42),
                        "f": (x + t * 0.5, y + h * 0.25, t, h * 0.42), "e": (x + t * 0.5, y - h * 0.25, t, h * 0.42)}[s])
        x += w * (1.0 + gap)
    q.quads(out, mat, z)
    return x


def stripes(q, x, y, w, h, n, mat, z, lean=0.6):
    """Schräge Warnstreifen in einem Rechteck (x-y-Ebene), an den Rändern sauber abgeschnitten."""
    step = w / n
    skew = h * lean
    x0, x1 = x - w * 0.5, x + w * 0.5
    bm = bmesh.new()
    i = -int(skew / step) - 1
    while i <= n:
        a = x0 + i * step
        poly = [(a, y - h * 0.5), (a + step * 0.5, y - h * 0.5), (a + step * 0.5 + skew, y + h * 0.5), (a + skew, y + h * 0.5)]
        poly = _clip(_clip(poly, x0, 1), x1, -1)
        if len(poly) >= 3 and abs(lib.area(poly)) > 1e-7:
            bm.faces.new([bm.verts.new((*pt, z)) for pt in poly])
        i += 1
    return q.merge(bm, mat)


def _clip(poly, x, side):
    """Vieleck an der Senkrechten x abschneiden; side 1 behält rechts, -1 links."""
    out = []
    for i, a in enumerate(poly):
        b = poly[(i + 1) % len(poly)]
        ina, inb = (a[0] - x) * side >= -1e-9, (b[0] - x) * side >= -1e-9
        if ina:
            out.append(a)
        if ina != inb:
            t = (x - a[0]) / (b[0] - a[0])
            out.append((x, a[1] + (b[1] - a[1]) * t))
    clean = []
    for pt in out:
        if not clean or (abs(pt[0] - clean[-1][0]) + abs(pt[1] - clean[-1][1])) > 1e-7:
            clean.append(pt)
    if len(clean) > 1 and (abs(clean[0][0] - clean[-1][0]) + abs(clean[0][1] - clean[-1][1])) < 1e-7:
        clean.pop()
    return clean


def pallet(p, y=0.0, r=0.006, turn=0.0, at=(0, 0), under=True, mats=("wood", "bark")):
    """Vierwege-Palette 1,2 × 0,8 × 0,144 mit der Unterkante auf y. r = 0: einfache Kanten für Stapel."""
    deck, block = mats
    with p.placed(Matrix.Translation((at[0], y, at[1])) @ Matrix.Rotation(turn, 4, "Y")) as q:
        for z, w in ((-0.3275, 0.145), (-0.178, 0.100), (0.0, 0.145), (0.178, 0.100), (0.3275, 0.145)):
            q.box((0, 0.133, z), (1.2, 0.022, w), deck, r, seg=1)
        for x in (-0.5275, 0.0, 0.5275):
            q.box((x, 0.111, 0), (0.145, 0.022, 0.8), deck, 0.0)
            for z in (-0.35, 0.0, 0.35):
                q.box((x, 0.061, z), (0.145, 0.078, 0.1 if z else 0.145), block, r, seg=1)
        if under:
            for z in (-0.35, 0.0, 0.35):
                q.box((0, 0.011, z), (1.2, 0.022, 0.1 if z else 0.145), deck, r, seg=1)
    return p


def helix(c, r, pitch, turns, steps=10, axis="z", start=0.0, grow=0.0):
    """Punkte einer Schraubenlinie um die Achse durch c."""
    out = []
    n = int(turns * steps)
    for i in range(n + 1):
        t = i / steps
        a = start + math.tau * t
        rr = r + grow * t
        u, v, w = rr * math.cos(a), rr * math.sin(a), pitch * t
        out.append({"z": (c[0] + u, c[1] + v, c[2] + w), "x": (c[0] + w, c[1] + u, c[2] + v), "y": (c[0] + u, c[1] + w, c[2] + v)}[axis])
    return out


def curve(pts, sub=4):
    """Weicher Weg durch die Punkte (Catmull-Rom)."""
    pts = [Vector(q) for q in pts]
    out = []
    for i in range(len(pts) - 1):
        a, b, c, d = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(sub):
            t = k / sub
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - 3 * c + d - a) * t ** 3))
    out.append(pts[-1])
    return out
