"""Werkzeugkasten für die Halleneinrichtung (build_hall_decor.py): Möbel, Pflanzen und Geschirr
aus weichen Körpern. Jedes Modell entsteht aus Sicht dessen, der davorsteht: x nach rechts, y nach
oben, z zum Betrachter; model() dreht es am Ende so, dass die Vorderseite nach -Z zeigt.
"""

import math
from contextlib import contextmanager

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from tech_parts import Model, circle, rect

SOFT = 50.0                   # bis zu diesem Winkel laufen Normalen weich: 45°-Fasen wirken rund
NAMES = []                    # alle Modelle in Bau-Reihenfolge


@contextmanager
def model(name, angle=SOFT):
    p = Model(name)
    with p.placed(Matrix.Rotation(math.pi, 4, "Y")) as q:
        yield q
    p.build(angle)
    NAMES.append(name)


def at(x=0.0, y=0.0, z=0.0, yaw=0.0, pitch=0.0, roll=0.0):
    return Matrix.Translation(Vector((x, y, z))) @ lib._rot((pitch, yaw, roll))


def soft(p, c, s, mat, r=0.012, rot=(0, 0, 0)):
    """Quader mit einfacher Fase (44 Dreiecke), wirkt durch SOFT gerundet."""
    return p.box(c, s, mat, r, rot, 1)


def pad(p, c, s, mat, r=0.04, rot=(0, 0, 0)):
    """Polster: Quader mit runder Kante."""
    return p.box(c, s, mat, r, rot, 3)


def round_y(p, profile, mat, c=(0, 0, 0), seg=16):
    """Drehkörper um die Hochachse; profile: [(Höhe, Radius)]. Zwei Punkte ergeben eine offene Banderole."""
    if len(profile) == 2 and profile[0][1] > 0 and profile[1][1] > 0:
        bm = bmesh.new()
        rings = [[bm.verts.new((c[0] + r * math.sin(math.tau * i / seg), c[1] + y, c[2] + r * math.cos(math.tau * i / seg))) for i in range(seg)] for y, r in sorted(profile)]
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
        return p.merge(bm, mat)
    return p.turned(profile, mat, c, "y", seg)


def blobby(p, c, s, mat, e=1.0, nu=16, nv=8, fn=None, rot=(0, 0, 0)):
    """Kissenform: Ellipsoid mit den Maßen s, e < 1 macht es kastiger. fn(v) verbiegt die Punkte."""
    def sp(v, k):
        return math.copysign(abs(v) ** k, v)
    bm = bmesh.new()
    rows = []
    for j in range(nv + 1):
        t = -math.pi / 2 + math.pi * j / nv
        if j in (0, nv):
            rows.append([(0.0, math.copysign(0.5, t), 0.0)])
            continue
        ct, st = sp(math.cos(t), e), sp(math.sin(t), e)
        rows.append([(ct * sp(math.cos(math.tau * i / nu), e) * 0.5, st * 0.5, ct * sp(math.sin(math.tau * i / nu), e) * 0.5) for i in range(nu)])
    vs = []
    for row in rows:
        out = []
        for a in row:
            v = Vector((a[0] * s[0], a[1] * s[1], a[2] * s[2]))
            out.append(bm.verts.new(fn(v) if fn else v))
        vs.append(out)
    for a, b in zip(vs, vs[1:]):
        for i in range(nu):
            k = (i + 1) % nu
            if len(a) == 1:
                bm.faces.new((a[0], b[i], b[k]))
            elif len(b) == 1:
                bm.faces.new((a[i], b[0], a[k]))
            else:
                bm.faces.new((a[i], b[i], b[k], a[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return p.merge(bm, mat, at(*c) @ lib._rot(rot))


def shell(p, fn, nu, nv, thick, mat, xf=None):
    """Dünne gewölbte Schale: fn(u, v) mit u, v in 0…1 liefert die Mittelfläche, thick die Stärke."""
    pts = [[Vector(fn(i / nu, j / nv)) for i in range(nu + 1)] for j in range(nv + 1)]
    bm = bmesh.new()
    front, back = [], []
    for j in range(nv + 1):
        fr, br = [], []
        for i in range(nu + 1):
            du = pts[j][min(i + 1, nu)] - pts[j][max(i - 1, 0)]
            dv = pts[min(j + 1, nv)][i] - pts[max(j - 1, 0)][i]
            n = du.cross(dv).normalized() * thick * 0.5
            fr.append(bm.verts.new(pts[j][i] + n))
            br.append(bm.verts.new(pts[j][i] - n))
        front.append(fr)
        back.append(br)
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((front[j][i], front[j][i + 1], front[j + 1][i + 1], front[j + 1][i]))
            bm.faces.new((back[j][i], back[j + 1][i], back[j + 1][i + 1], back[j][i + 1]))
    rim = [(j, 0) for j in range(nv, 0, -1)] + [(0, i) for i in range(nu)] + [(j, nu) for j in range(nv)] + [(nv, i) for i in range(nu, 0, -1)]
    for a, b in zip(rim, rim[1:] + rim[:1]):
        bm.faces.new((front[a[0]][a[1]], back[a[0]][a[1]], back[b[0]][b[1]], front[b[0]][b[1]]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return p.merge(bm, mat, xf)


def leaf(p, base, yaw, rise, length, width, droop, mat, steps=4, fold=0.22, tip=0.75):
    """Blatt mit Mittelrippe, von beiden Seiten sichtbar. rise: Winkel am Stiel, droop: so weit sinkt er bis zur Spitze.
    tip > 1 schiebt die breiteste Stelle zum Stiel, < 1 zur Spitze."""
    d = Vector((math.sin(yaw), 0, math.cos(yaw)))
    side = Vector((math.cos(yaw), 0, -math.sin(yaw)))
    pos = Vector(base)
    rows = []
    for k in range(steps + 1):
        t = k / steps
        a = rise - droop * t
        w = width * 0.5 * math.sin(math.pi * min(1.0, t ** tip * 0.97 + 0.03))
        up = Vector((0, 1, 0)) * math.cos(a) - d * math.sin(a)
        rows.append((pos.copy(), pos + side * w + up * w * fold * 2, pos - side * w + up * w * fold * 2))
        pos = pos + (d * math.cos(a) + Vector((0, 1, 0)) * math.sin(a)) * (length / steps)
    for turn in (1, -1):
        bm = bmesh.new()
        vs = [[bm.verts.new(q) for q in row] for row in rows]
        for a, b in zip(vs, vs[1:]):
            for m, s in ((0, 1), (2, 0)):
                f = (a[m], a[s], b[s], b[m])
                bm.faces.new(f if turn > 0 else tuple(reversed(f)))
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0002)
        p.merge(bm, mat)
    return rows


def bent(points, steps=6):
    """Glatte Kurve durch die Stützpunkte (Catmull-Rom), z. B. für Rohre und Kabel."""
    pts = [Vector(q) for q in points]
    out = []
    for i in range(len(pts) - 1):
        a, b, c, d = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(steps):
            t = k / steps
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [pts[-1]]


def bent2(points, steps=6):
    """Wie bent, für Zeichnungen in der Ebene."""
    return [(v.x, v.y) for v in bent([(x, y, 0) for x, y in points], steps)]


def quad_print(p, cx, cy, w, h, z, mat):
    return p.quads([(cx, cy, w, h)], mat, z)


# --- Geschirr und Kleinkram, den mehrere Modelle brauchen -----------------------------------------

def mug(p, c, mat, yaw=0.0, drink="bark", s=1.0):
    x, y, z = c
    round_y(p, [(0.0, 0.0), (0.0, 0.034 * s), (0.005 * s, 0.039 * s), (0.095 * s, 0.041 * s), (0.095 * s, 0.036 * s), (0.078 * s, 0.035 * s)], mat, c, 10)
    round_y(p, [(0.078 * s, 0.0351 * s), (0.0785 * s, 0.0)], drink, c, 10)
    d = Vector((math.sin(yaw), 0, math.cos(yaw)))
    pts = [Vector(c) + d * r * s + Vector((0, h * s, 0)) for r, h in ((0.036, 0.077), (0.066, 0.072), (0.064, 0.03), (0.036, 0.022))]
    p.tube(pts, 0.0065 * s, mat, seg=4)


def can(p, c, mat, band="white", s=1.0):
    round_y(p, [(0.0, 0.0), (0.0, 0.024 * s), (0.008 * s, 0.031 * s), (0.118 * s, 0.031 * s), (0.13 * s, 0.024 * s), (0.127 * s, 0.0)], mat, c, 8)
    round_y(p, [(0.045 * s, 0.0312 * s), (0.08 * s, 0.0312 * s)], band, c, 8)


def book(p, c, s, mat, yaw=0.0):
    """Liegendes Buch: Einband mit hellem Block, Rücken links."""
    with p.placed(at(*c, yaw)) as q:
        soft(q, (0.004, s[1] * 0.5, 0), (s[0] - 0.012, s[1] - 0.006, s[2] - 0.008), "white", 0.0)
        for y in (0.0015, s[1] - 0.0015):
            q.box((0, y, 0), (s[0], 0.003, s[2]), mat, 0.0)
        q.box((-s[0] * 0.5 + 0.002, s[1] * 0.5, 0), (0.004, s[1], s[2]), mat, 0.0)


def keyboard(p, c, body="ink", keys="hall_felt", yaw=0.0, colors=None):
    """Tastatur 0,42 × 0,13 m; colors: Farbe je Spaltengruppe."""
    with p.placed(at(*c, yaw, 0.04)) as q:
        soft(q, (0, 0.008, 0), (0.42, 0.016, 0.135), body, 0.005)
        cols, w = 14, 0.0282
        for r in range(4):
            for k in range(cols):
                m = colors[k * len(colors) // cols] if colors else keys
                q.quads_xz([(-0.1833 + k * w, -0.041 + r * 0.0275, w - 0.006, 0.0215)], m, 0.0186)
        q.quads_xz([(0.0, -0.041 + 3 * 0.0275, 0.15, 0.0215)], colors[0] if colors else keys, 0.0189)


def mouse(p, c, mat="ink", yaw=0.0):
    blobby(p, (c[0], c[1] + 0.012, c[2]), (0.062, 0.036, 0.105), mat, 0.85, 10, 5, rot=(0, yaw, 0))


def pot(p, mat, r=0.2, h=0.34, foot=0.72, c=(0, 0, 0), seg=20):
    """Blumentopf mit Rand und Erde. Gibt die Höhe der Erde zurück."""
    round_y(p, [(0.0, 0.0), (0.0, r * foot - 0.012), (0.012, r * foot), (h * 0.8, r * 0.94), (h * 0.8, r), (h - 0.01, r), (h, r - 0.01), (h, r - 0.025), (h - 0.045, r - 0.03)], mat, c, seg)
    round_y(p, [(h - 0.045, r - 0.0295), (h - 0.03, r * 0.5), (h - 0.03, 0.0)], "hall_soil", c, seg)
    return c[1] + h - 0.035


def dress(q, poly, mat, z, r=0.0):
    """Flache Druckform auf der Höhe z über der Fläche."""
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((*v, z)) for v in lib.rounded(poly, r, 3)])
    bm.normal_update()
    if bm.faces[:][0].normal.z < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return q.merge(bm, mat)


def stroke(q, pts, w, mat, z):
    """Gezeichnete Linie (Filzstift, Diagramm) aus geraden Stücken mit runden Ecken."""
    left, right = [], []
    vs = [Vector(v) for v in pts]
    for i, v in enumerate(vs):
        d = (vs[min(i + 1, len(vs) - 1)] - vs[max(i - 1, 0)]).normalized()
        n = Vector((-d.y, d.x)) * w * 0.5
        left.append(v + n)
        right.append(v - n)
    bm = bmesh.new()
    a = [bm.verts.new((*v, z)) for v in left]
    b = [bm.verts.new((*v, z)) for v in right]
    for i in range(len(vs) - 1):
        bm.faces.new((b[i], b[i + 1], a[i + 1], a[i]))
    return q.merge(bm, mat)


def arrow(q, a, b, w, mat, z):
    """Linie von a nach b mit Pfeilspitze."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    n = Vector((-d.y, d.x))
    neck = b - d * w * 3.2
    stroke(q, [a, neck], w, mat, z)
    dress(q, [tuple(neck + n * w * 1.9), tuple(neck - n * w * 1.9), tuple(b)], mat, z)
