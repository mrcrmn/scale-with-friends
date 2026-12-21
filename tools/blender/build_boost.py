"""Lachgas von „GiggleGas“: Gasflasche, Atemmaske und Versandkarton.

Ergebnis: assets/models/boost.glb mit
    lachgas             Gegenstand: Flasche mit eingerolltem Schlauch und Maske am Haken
    lachgas_flasche     dieselbe Flasche ohne Schlauch und Maske (Moment der Benutzung)
    lachgas_maske       Maske mit Gummiband für den Blob, Ursprung = BlobModel.pivot
    lachgas_maske_hand  Maske ohne Band für die Ich-Ansicht, Ursprung am Schlauchanschluss
    karton_lachgas      Versandkarton
Der Manometerzeiger ist ein eigenes Unterteil („Needle“ am Gegenstand, „Needle2“ an der Flasche,
Knotennamen sind je Datei eindeutig): Drehung um die lokale z-Achse, 0 = voll, EMPTY = leer.
Wo der Schlauch ansetzt, steht als „hose“ im Modell, seine Richtung dort als „hose_dir“.

    blender -b --factory-startup -P tools/blender/build_boost.py -- --preview <ordner>
"""

import importlib
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from swf_lib import X, Y, Z, ribbon
from tech_parts import PRINT, Model, block, rect, slab, soften

EMPTY = math.radians(240)     # Zeigerausschlag von voll nach leer


# --- Körper des Blobs: Maße und Formeln wie in build_blob.py ---------------------------------

MID, HALF, RAD = 0.6, 0.624, 0.42
EYE, EYE_R, EYE_OUT = (0.128, 0.835), 0.100, 0.045
EYE_TALL = 1.14               # BlobModel.EYE_SCALE.y


def body_r(y):
    u = max(-1.0, min(1.0, (y - MID) / HALF))
    r = RAD * (1.0 - abs(u) ** 2.25) ** (1.0 / 2.25)
    return r * (1.0 - 0.055 * u) * (1.0 - 0.035 * math.exp(-((u - 0.06) / 0.24) ** 2))


def skin_at(angle, y):
    """Punkt auf der Haut; angle 0 = vorn, positiv zur rechten Seite (+x)."""
    r = body_r(y)
    c = math.cos(angle)
    belly = 0.022 * math.exp(-((y - 0.38) / 0.2) ** 2) * max(c, 0.0)
    return Vector((r * math.sin(angle), y, -r * c - belly))


def blob(angle, y, out=0.0):
    """Punkt über der Haut, um out entlang der Normalen abgehoben."""
    e = 0.004
    n = (skin_at(angle, y + e) - skin_at(angle, y - e)).cross(skin_at(angle + e, y) - skin_at(angle - e, y)).normalized()
    p = skin_at(angle, y)
    return p + (n if n.dot(Vector((p.x, 0, p.z))) > 0 else -n) * out


def blob_front(x, y, out=0.0):
    return blob(math.asin(max(-1.0, min(1.0, x / body_r(y)))), y, out)


def eye_gap(p):
    """Luft zum Auge samt Lidern (negativ = stößt hinein), grob in Metern."""
    c = blob_front(EYE[0], EYE[1])
    d = Vector((abs(p.x) - c.x * 0.97, (p.y - c.y) / EYE_TALL, p.z - (c.z + EYE_R - EYE_OUT)))
    return d.length - (EYE_R + 0.0140)


# --- Flächige Formen: aus Spalten, damit sie sich um die Flasche legen ------------------------

def strip(p, at, cols, mat, layer=1):
    """Fläche aus Spalten (x, unten, oben); at(x, y, h) setzt den Punkt auf den Untergrund."""
    bm = bmesh.new()
    vs = [(bm.verts.new(at(x, lo, PRINT * layer)), bm.verts.new(at(x, hi, PRINT * layer))) for x, lo, hi in cols]
    for a, b in zip(vs, vs[1:]):
        bm.faces.new((a[0], b[0], b[1], a[1]))
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6)
    p.merge(bm, mat)


def disc(p, at, x, y, r, mat, layer=1, n=16, tall=1.0):
    cols = []
    for k in range(n + 1):
        a = math.pi * k / n
        h = max(r * tall * math.sin(a), 1e-7)
        cols.append((x - r * math.cos(a), y - h, y + h))
    strip(p, at, cols, mat, layer)


def arch(p, at, x, y, w, h, thick, mat="ink", layer=1, n=8):
    """Bogen (lachendes Auge): w halbe Breite, h Höhe, an den Enden rund zulaufend."""
    cols = []
    for k in range(n + 1):
        t = -math.cos(math.pi * k / n)
        mid = y + h * (1.0 - t * t)
        half = thick * 0.5 * (0.35 + 0.65 * math.sqrt(max(0.0, 1.0 - t * t))) * math.sqrt(1.0 + (2 * h * t / w) ** 2 * 0.6)
        cols.append((x + w * t, mid - half, mid + half))
    strip(p, at, cols, mat, layer)


def grin(p, at, x, y, r, layer=1, n=20, rim=True):
    """Das Markengesicht: zugekniffene Augen, breites Lachen mit Zähnen und Zunge."""
    if rim:
        disc(p, at, x, y, r, "ink", layer, n)
        disc(p, at, x, y, r * 0.92, "gas_yellow", layer + 1, n)
    for s in (-1, 1):
        arch(p, at, x + s * r * 0.36, y + r * 0.24, r * 0.21, r * 0.22, r * 0.135, "ink", layer + 2, 6)
    w = r * 0.66
    top = lambda t: y - r * 0.06 + r * 0.10 * t * t
    low = lambda t: top(t) - r * 0.60 * (1.0 - t * t) ** 0.62
    ts = [-math.cos(math.pi * k / 12) for k in range(13)]
    strip(p, at, [(x + w * t, low(t), top(t) + 1e-6) for t in ts], "mouth", layer + 2)
    k = 0.90
    strip(p, at, [(x + w * k * t, max(top(t) - r * 0.17, low(t) + r * 0.04), top(t) - r * 0.035) for t in ts[1:-1]], "white", layer + 3)
    tong = [t for t in ts if abs(t) < 0.62]
    strip(p, at, [(x + w * t, low(t) + r * 0.045, max(low(t) + r * 0.05, y - r * (0.44 + 0.30 * (t / 0.62) ** 2))) for t in tong], "tongue", layer + 3)


def giggle_sign(p, at, x, y, s, layer=1):
    """Warnschild „Achtung, kichert“: gelbes Dreieck mit lachendem Gesicht und Lachtränen."""
    def tri(k, dy=0.0):
        # Dreieck mit runden Ecken als Spalten
        pts = lib.rounded([(-0.56 * k, -0.46 * k + dy), (0.56 * k, -0.46 * k + dy), (0.0, 0.52 * k + dy)], 0.13 * k, 3)
        xs = sorted({round(q[0], 5) for q in pts})
        out = []
        for u in xs:
            ys = []
            for a, b in zip(pts, pts[1:] + pts[:1]):
                if min(a[0], b[0]) - 1e-5 <= u <= max(a[0], b[0]) + 1e-5:
                    ys += [a[1], b[1]] if abs(a[0] - b[0]) < 2e-5 else [a[1] + (b[1] - a[1]) * (u - a[0]) / (b[0] - a[0])]
            out.append((x + u * s, y + min(ys) * s, y + max(ys) * s + 1e-7))
        return out
    strip(p, at, tri(1.0), "ink", layer)
    strip(p, at, tri(0.84, -0.012), "gas_yellow", layer + 1)
    for d in (-1, 1):
        arch(p, at, x + d * s * 0.115, y - s * 0.075, s * 0.068, s * 0.062, s * 0.046, "ink", layer + 2, 6)
        disc(p, at, x + d * s * 0.235, y - s * 0.165, s * 0.034, "gas_teal", layer + 2, 6, 1.35)
    ts = [-math.cos(math.pi * k / 8) for k in range(9)]
    strip(p, at, [(x + s * 0.165 * t, y - s * (0.165 + 0.185 * (1 - t * t) ** 0.6), y - s * 0.165 + 1e-7) for t in ts], "mouth", layer + 2)
    strip(p, at, [(x + s * 0.140 * t, y - s * 0.215, y - s * 0.180) for t in ts[1:-1]], "white", layer + 3)


def balloon(p, at, x, y, s, mat="gas_red", layer=1):
    """Ballon mit Glanzpunkt und Schnur."""
    strip(p, at, [(x + s * v, y - s * 0.36, y - s * (0.30 - abs(v) * 0.2)) for v in (-0.055, 0.0, 0.055)], "ink", layer)
    disc(p, at, x, y + s * 0.12, s * 0.345, "ink", layer, 14, 1.2)
    disc(p, at, x, y + s * 0.12, s * 0.300, mat, layer + 1, 14, 1.23)
    disc(p, at, x - s * 0.12, y + s * 0.27, s * 0.055, "white", layer + 2, 6, 1.4)
    pts = [(x + s * 0.045 * math.sin(k / 8 * math.tau), y - s * (0.34 + 0.32 * k / 8)) for k in range(9)]
    bm = bmesh.new()
    w = s * 0.018
    vs = [(bm.verts.new(at(a - w, b, PRINT * layer)), bm.verts.new(at(a + w, b, PRINT * layer))) for a, b in pts]
    for a, b in zip(vs, vs[1:]):
        bm.faces.new((b[0], b[1], a[1], a[0]))
    p.merge(bm, "ink")


def lettering(p, at, text, x, y, width, mat, layer=1, bold=0.012):
    """Schriftzug als Fläche, auf Breite width gezogen und mittig um (x, y)."""
    curve = bpy.data.curves.new("Schrift", "FONT")
    curve.body, curve.resolution_u, curve.offset = text, 2, bold
    curve.space_character = 1.04
    ob = bpy.data.objects.new("Schrift", curve)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.curves.remove(curve)
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
    lo = Vector(map(min, zip(*[v.co for v in bm.verts])))
    hi = Vector(map(max, zip(*[v.co for v in bm.verts])))
    k = width / (hi.x - lo.x)
    bm.normal_update()
    if sum(f.normal.z * f.calc_area() for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    for v in bm.verts:
        v.co = at(x + (v.co.x - (lo.x + hi.x) / 2) * k, y + (v.co.y - (lo.y + hi.y) / 2) * k, PRINT * layer)
    p.merge(bm, mat)


# --- Flasche ----------------------------------------------------------------------------------

R = 0.0720                    # Radius des Flaschenkörpers
SHOULDER_Y, TOP_Y, NECK = 0.0200, 0.0740, 0.0260
HOSE = 0.0068                 # Radius des Schlauchs
OUTLET = Vector((0.0520, 0.1020, 0.0))
GAUGE = Vector((0.0, 0.1080, 0.0490))
GAUGE_TILT = -0.42            # zum Träger hoch geneigt


def bottle_r(y):
    """Radius der Flasche: gerade Wand, darüber die runde Schulter."""
    t = max(0.0, min(1.0, (y - SHOULDER_Y) / (TOP_Y - SHOULDER_Y)))
    return NECK + (R - NECK) * math.sqrt(1.0 - t * t) ** 0.86


def front(x, y, h):
    a, q = x / R, bottle_r(y) + h
    return Vector((-q * math.sin(a), y, -q * math.cos(a)))


def back(x, y, h):
    a, q = x / R, bottle_r(y) + h
    return Vector((q * math.sin(a), y, q * math.cos(a)))


def bottle(p, needle):
    o = (0, 0, 0)
    steps = [SHOULDER_Y + (TOP_Y - SHOULDER_Y) * math.sin(math.pi / 2 * k / 6) for k in range(6)]
    p.turned([(-0.160, 0.0), (-0.1625, 0.0420), (-0.1530, 0.0660), (-0.142, R)] + [(y, bottle_r(y)) for y in steps] + [(TOP_Y, NECK), (TOP_Y, 0.0)],
             "tint", o, "y", 26)
    p.turned([(-0.180, 0.0660), (-0.180, 0.0745), (-0.1765, 0.0770), (-0.1530, 0.0770), (-0.1490, 0.0740), (-0.1500, 0.0660)],
             "ink", o, "y", 24)                                                # Standring
    # Hals und Ventil
    p.turned([(0.0690, 0.0), (0.0690, 0.0290), (0.0725, 0.0320), (0.0800, 0.0320), (0.0835, 0.0285), (0.0835, 0.0)], "steel", o, "y", 18)
    p.turned([(0.0830, 0.0200), (0.0890, 0.0172), (0.1150, 0.0172), (0.1220, 0.0140), (0.1270, 0.0092), (0.1270, 0.0)], "gas_brass", o, "y", 14)
    p.cyl((0, 0.1400, 0), 0.0078, 0.032, "steel", "y", seg=10, r=0.0)
    # Handrad: griffiger Reif mit sechs Buckeln, drei Speichen und Nabe
    ring = []
    for k in range(24):
        t = math.tau * k / 24
        q = 0.0385 + 0.0022 * math.cos(6 * t)
        ring.append([(math.cos(t) * (q + 0.0095 * math.cos(b)), 0.1625 + 0.0085 * math.sin(b), math.sin(t) * (q + 0.0095 * math.cos(b)))
                     for b in [math.tau * i / 6 for i in range(6)]])
    closed(p, ring, "gas_red")
    for k in range(3):
        t = math.tau * k / 3 + math.pi / 6
        p.box((math.cos(t) * 0.0210, 0.1620, math.sin(t) * 0.0210), (0.034, 0.0075, 0.0115), "gas_red", 0.0, rot=(0, -t, 0))
    p.turned([(0.1540, 0.0), (0.1540, 0.0135), (0.1730, 0.0135), (0.1775, 0.0105), (0.1795, 0.0)], "white", o, "y", 12)
    # Schlauchanschluss
    p.rod((0.010, OUTLET.y, 0), (0.037, OUTLET.y, 0), 0.0110, "gas_brass", seg=8, r=0.0014)
    p.rod((0.035, OUTLET.y, 0), (OUTLET.x, OUTLET.y, 0), 0.0055, "steel", seg=8, r=0.0)
    p.torus((0.0445, OUTLET.y, 0), 0.0050, 0.0022, "steel", "x", 10, 4)
    # Haken für die Maske, gegenüber
    p.tube([on_hook(q, y) for q, y in ((0.026, 0.0770), (0.044, 0.0790), (0.0600, 0.0750), (0.0730, 0.0680), (0.0810, 0.0680), (0.0855, 0.0730), (0.0860, 0.0820))],
           0.0030, "steel", seg=6)
    gauge(p, needle)
    # Etikett: Markengesicht, darunter das aufgeprägte Schriftfeld
    grin(p, front, 0.0, -0.0245, 0.0430)
    plate(p, front, 0.0, -0.0850, 0.1160, 0.0280)
    lettering(p, lambda x, y, h: front(x, y, h + 0.0026), "GiggleGas", 0.0, -0.0850, 0.0960, "ink")
    giggle_sign(p, back, 0.0200, -0.0400, 0.0780)


def plate(p, at, x, y, w, h, thick=0.0026, n=8):
    """Aufgeprägtes Feld: gerundete Platte, die sich um die Flasche legt, mit weicher Kante."""
    bm = bmesh.new()
    outline = []
    for cx, cy, a0 in ((1, 1, 0), (-1, 1, 1), (-1, -1, 2), (1, -1, 3)):
        r = h * 0.42
        for k in range(4):
            a = math.pi / 2 * (a0 + k / 3)
            outline.append((cx * (w / 2 - r) + r * math.cos(a), cy * (h / 2 - r) + r * math.sin(a)))
        if cx == cy:                                                           # lange Kanten unterteilen, sonst schneiden sie die Flasche
            outline += [(outline[-1][0] - cx * (w - 2 * r) * k / n, outline[-1][1]) for k in range(1, n)]
    rings = []
    for grow, up in ((0.0012, -0.0012), (0.0, thick * 0.55), (-0.0012, thick)):
        rings.append([bm.verts.new(at(x + q[0] * (1 + 2 * grow / w), y + q[1] * (1 + 2 * grow / h), up)) for q in outline])
    m = len(outline)
    for a, b in zip(rings, rings[1:]):
        for k in range(m):
            j = (k + 1) % m
            bm.faces.new((a[k], a[j], b[j], b[k]))
    p.merge(bm, "white")
    # Deckfläche aus Spalten zwischen oberem und unterem Rand
    top = [q for q in outline if q[1] > 0][::-1]
    cols = [(q[0] * (1 - 0.0024 / w), -q[1] * (1 - 0.0024 / h), q[1] * (1 - 0.0024 / h)) for q in top]
    strip(p, lambda u, v, hh: at(x + u, y + v, thick), cols, "white")


def gauge(p, needle):
    """Manometer zum Träger hin; der Zeiger steht in Ruhe auf „voll“."""
    turn = Matrix.Translation(GAUGE) @ Matrix.Rotation(GAUGE_TILT, 4, "X")
    p.rod((0, 0.1050, 0.010), GAUGE + Vector((0, 0, -0.004)), 0.0065, "gas_brass", seg=8, r=0.0)
    r = 0.0265
    with p.placed(turn) as q:
        q.turned([(-0.0080, 0.0), (-0.0070, r - 0.003), (0.0050, r), (0.0070, r - 0.0012), (0.0070, r - 0.0040), (0.0030, r - 0.0046), (0.0030, 0.0)],
                 "ink", seg=16)
        d = r - 0.0045
        flat = lambda x, y, h: Vector((x, y, 0.0030 + h))
        disc(q, flat, 0, 0, d, "white", 1, 16)
        a0 = math.radians(-30)
        for lo, hi, mat in ((0.0, 0.40, "gas_teal"), (0.40, 0.78, "gas_yellow"), (0.78, 1.0, "gas_red")):       # voll, halb, leer
            arc(q, flat, d * 0.70, d * 0.93, a0 + EMPTY * lo, a0 + EMPTY * hi, mat, 2, max(2, int(9 * (hi - lo) + 0.5)))
        for k in range(5):
            a = a0 + EMPTY * k / 4
            with q.placed(Matrix.Rotation(a, 4, "Z")) as t:
                strip(t, flat, [(d * 0.62, -0.0007, 0.0007), (d * 0.93, -0.0007, 0.0007)], "ink", 3)
    n = Model(needle, origin=tuple(GAUGE), rot=(GAUGE_TILT, 0, 0), parent=p.name)
    with n.placed(turn) as q:
        a = math.radians(-30)
        with q.placed(Matrix.Rotation(a, 4, "Z")) as f:
            f.plate([(-0.0060, -0.0016), (0.0040, -0.0019), (0.0170, -0.0004), (0.0170, 0.0004), (0.0040, 0.0019), (-0.0060, 0.0016)], "gas_red", 0.0052, 0.0064)
        q.turned([(0.0045, 0.0), (0.0045, 0.0034), (0.0074, 0.0030), (0.0080, 0.0)], "ink", seg=10)
    p.needle = n


def arc(p, at, r0, r1, a0, a1, mat, layer, n):
    """Kreisbogen als Streifen."""
    bm = bmesh.new()
    vs = []
    for k in range(n + 1):
        a = a0 + (a1 - a0) * k / n
        vs.append([bm.verts.new(at(r * math.cos(a), r * math.sin(a), PRINT * layer)) for r in (r0, r1)])
    for a, b in zip(vs, vs[1:]):
        bm.faces.new((a[0], a[1], b[1], b[0]))
    p.merge(bm, mat)


# --- Maske ------------------------------------------------------------------------------------

APEX = (0.0, 0.684)           # Mitte der Schale (Höhe des Mundes)
RIM_W, RIM_H = 0.0165, 0.0140 # Dichtrand: halbe Breite auf der Haut, halbe Höhe


def outline(n):
    """Umriss des Dichtrands im Körperraum: schmal zwischen den Augen, breit am Mund."""
    half = [(0.0, 0.8090), (0.0175, 0.8020), (0.0285, 0.7760), (0.0480, 0.7440), (0.0800, 0.7180), (0.1130, 0.6990),
            (0.1240, 0.6700), (0.1110, 0.6350), (0.0740, 0.6040), (0.0340, 0.5890), (0.0, 0.5865)]
    pts = half + [(-x, y) for x, y in reversed(half[1:-1])]
    fine = flow(pts, 12, True)
    m = len(fine)
    acc = [0.0]
    for i in range(m):                                                         # dichter, wo sich der Rand krümmt
        a, b, c = fine[i], fine[(i + 1) % m], fine[(i + 2) % m]
        acc.append(acc[-1] + (b - a).length + 0.050 * (b - a).angle(c - b))
    out = []
    j = 0
    for i in range(n // 2 + 1):
        want = acc[m // 2] * i / (n // 2)
        while j < m // 2 - 1 and acc[j + 1] < want:
            j += 1
        t = min(1.0, (want - acc[j]) / max(acc[j + 1] - acc[j], 1e-9))
        out.append(fine[j].lerp(fine[j + 1], t))
    out += [Vector((-q.x, q.y)) for q in reversed(out[1:-1])]
    return out


def flow(pts, steps, loop=False):
    """Weiche Kurve durch alle Punkte (Catmull-Rom)."""
    pts = [Vector(q) for q in pts]
    m = len(pts)
    get = (lambda i: pts[i % m]) if loop else (lambda i: pts[max(0, min(m - 1, i))])
    out = []
    for i in range(m if loop else m - 1):
        p0, p1, p2, p3 = (get(i + d) for d in (-1, 0, 1, 2))
        for k in range(steps):
            t = k / steps
            out.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    return out if loop else out + [pts[-1]]


def dome(s):
    """Höhe der Schale über der Haut; s = 1 am Rand, 0 in der Mitte."""
    return 0.010 + 0.074 * (1.0 - s ** 2.6) ** 0.62


def mask(p, at, n=36, sides=6, rings=(1.0, 0.95, 0.82, 0.62, 0.36), inner=False, scale=1.0, seg=22):
    """Maske auf den Untergrund at(x, y, out) setzen. Liefert Anschluss und Richtung des Schlauchs."""
    path = outline(n)
    # Dichtrand: dicker weicher Wulst, liegt auf der Haut
    rim = []
    for i, q in enumerate(path):
        d = (path[(i + 1) % n] - path[i - 1]).normalized()
        side = Vector((d.y, -d.x))
        ring = []
        for k in range(sides):
            a = math.tau * k / sides
            w = q + side * math.cos(a) * RIM_W
            ring.append(at(w.x, w.y, 0.0085 + math.sin(a) * RIM_H))
        rim.append(ring)
    closed(p, rim, "white")
    # Schale
    grid = []
    for s in rings:
        grid.append([at(APEX[0] + (q.x - APEX[0]) * s, APEX[1] + (q.y - APEX[1]) * s, dome(s)) for q in path])
    mid = at(*APEX, dome(0.0))
    shell(p, grid, mid, mid - at(*APEX, 0.0))
    if inner:                                                                  # Innenseite für die Ich-Ansicht
        less = [[at(APEX[0] + (q.x - APEX[0]) * s * 0.985, APEX[1] + (q.y - APEX[1]) * s * 0.985, dome(s) - 0.0035) for q in path] for s in rings]
        shell(p, less, at(*APEX, dome(0.0) - 0.0035), at(*APEX, 0.0) - mid)
    # Ventilscheibe: das Lachen ist der Luftschlitz
    n0 = (mid - at(*APEX, 0.0)).normalized()
    face = basis(mid, n0)
    k = scale
    with p.placed(face) as q:
        q.turned([(-0.006 * k, 0.0), (-0.006 * k, 0.0300 * k), (0.0050 * k, 0.0345 * k), (0.0095 * k, 0.0330 * k), (0.0110 * k, 0.0285 * k), (0.0110 * k, 0.0)], "gas_teal", seg=seg)
        flat = lambda x, y, h: Vector((x, y, 0.0110 * k + h))
        disc(q, flat, 0, 0, 0.0262 * k, "gas_yellow", 1, max(10, seg - 6))
        for s in (-1, 1):
            disc(q, flat, s * 0.0085 * k, 0.0070 * k, 0.0032 * k, "ink", 2, 6, 1.5)
        ts = [-math.cos(math.pi * i / 8) for i in range(9)]
        strip(q, flat, [((0.0170 * t) * k, (-0.0040 - 0.0125 * (1 - t * t) ** 0.6) * k, -0.0040 * k + 1e-7) for t in ts], "ink", 2)
    # Schlauchanschluss unten: Stutzen mit Wulst
    a = at(0.0, 0.6340, 0.054)
    down = (at(0.0, 0.5940, 0.084) - a).normalized()
    end = a + down * 0.054 * k
    p.rod(a - down * 0.010 * k, a + down * 0.034 * k, 0.0165 * k, "gas_teal", seg=max(8, seg - 8), r=0.003 if k > 0.6 else 0.0)
    p.rod(a + down * 0.030 * k, end, 0.0105 * k, "white", seg=max(8, seg - 8), r=0.002 if k > 0.6 else 0.0)
    if inner:                                                                  # Ventil und Schlauchöffnung von innen
        with p.placed(basis(mid, -n0)) as q:
            flat = lambda x, y, h: Vector((x, y, 0.0110 + h))
            q.turned([(0.0020, 0.0), (0.0020, 0.0300), (0.0110, 0.0270), (0.0110, 0.0)], "white", seg=seg)
            for r in range(5):
                with q.placed(Matrix.Rotation(math.tau * r / 5, 4, "Z")) as t:
                    disc(t, flat, 0.0, 0.0155, 0.0052, "ink", 1, 6, 1.4)
        with p.placed(basis(a - down * 0.0100, -down)) as q:
            disc(q, lambda x, y, h: Vector((x, y, h)), 0, 0, 0.0115, "ink", 1, 10)
    return end, down


def basis(at, normal):
    """Zeichenfläche an einem Punkt: z zum Betrachter, y möglichst nach oben."""
    z = normal.normalized()
    x = Vector(Y).cross(z).normalized()
    m = Matrix((x, z.cross(x), z)).transposed().to_4x4()
    m.translation = at
    return m


def thin(pts, limit=0.09):
    """Punkte weglassen, wo der Weg fast gerade ist (limit: Knick in rad)."""
    out = [pts[0]]
    bend = 0.0
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        bend += (b - a).angle(c - b)
        if bend >= limit or (b - out[-1]).length > 0.06:
            out.append(b)
            bend = 0.0
    return out + [pts[-1]]


def closed(p, rings, mat):
    """Geschlossener Schlauch über Punktringe (letzter schließt an ersten an)."""
    bm = bmesh.new()
    vs = [[bm.verts.new(q) for q in ring] for ring in rings]
    m = len(rings[0])
    for a, b in zip(vs, vs[1:] + vs[:1]):
        for k in range(m):
            bm.faces.new((a[k], a[(k + 1) % m], b[(k + 1) % m], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)


def shell(p, grid, mid, out):
    """Gewölbte Schale aus Punktringen von außen nach innen, Vorderseite in Richtung out."""
    bm = bmesh.new()
    vs = [[bm.verts.new(q) for q in ring] for ring in grid]
    m = len(grid[0])
    for a, b in zip(vs, vs[1:]):
        for k in range(m):
            bm.faces.new((a[k], a[(k + 1) % m], b[(k + 1) % m], b[k]))
    c = bm.verts.new(mid)
    for k in range(m):
        bm.faces.new((vs[-1][k], vs[-1][(k + 1) % m], c))
    bm.normal_update()
    if sum(f.normal.dot(out) * f.calc_area() for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm, "glass")


def elastic(p, a0=0.262, width=0.0200, steps=40):
    """Gummiband: unter den Augen los, seitlich über die Ärmchen, hinten rundherum."""
    bm = bmesh.new()
    prof = [(-0.5, -0.003), (-0.5, 0.0030), (-0.32, 0.0062), (0.32, 0.0062), (0.5, 0.0030), (0.5, -0.003)]
    rings = []
    for i in range(steps + 1):
        a = a0 + (math.tau - 2 * a0) * i / steps
        side = min(a, math.tau - a)
        y = 0.6900 + 0.088 * lib.smooth((side - 0.42) / 1.25) + 0.022 * lib.smooth((side - 1.5) / 1.6)
        slope = (blob(a, y + 0.01) - blob(a, y - 0.01)).normalized()
        rings.append([bm.verts.new(blob(a, y, h) + slope * w * width) for w, h in prof])
    for a, b in zip(rings, rings[1:]):
        for k in range(len(prof) - 1):
            bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
    bm.normal_update()
    if sum(f.normal.dot(Vector((f.calc_center_median().x, 0, f.calc_center_median().z))) for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm, "gas_teal")
    for s in (-1, 1):                                                          # Schnallen am Dichtrand
        spot = blob(s * 0.345, 0.6900, 0.0060)
        with p.placed(basis(spot, spot - blob(s * 0.345, 0.6900))) as q:
            q.box((0, 0, 0), (0.034, 0.030, 0.0100), "gas_yellow", 0.0040)


def clear_of_eyes(p):
    gap = min(eye_gap(v.co) for v in p.bm.verts)
    print("AUGEN", p.name, "Luft %.1f mm" % (gap * 1000))


def masks():
    p = Model("lachgas_maske")
    end, down = mask(p, blob_front)
    elastic(p)
    clear_of_eyes(p)
    ob = p.build(62)
    ob["hose"], ob["hose_dir"] = list(end), list(down)

    p = Model("lachgas_maske_hand", origin=tuple(end))
    mask(p, blob_front, 42, inner=True)
    ob = p.build(62)
    ob["hose"], ob["hose_dir"] = [0.0, 0.0, 0.0], list(down)


# --- Gegenstand und Flasche -------------------------------------------------------------------

MINI = 0.42                   # Maßstab der Maske am Haken
MINI_Y = 0.0000               # Höhe ihrer Mitte an der Flasche
SIDE = math.radians(30)       # der Haken sitzt links und etwas zum Träger hin


def on_hook(q, y):
    return Vector((-q * math.cos(SIDE), y, q * math.sin(SIDE)))


def on_side(x, y, out=0.0):
    """Untergrund für die hängende Maske: die Flaschenwand, an der Schulter etwas steiler."""
    h = MINI_Y + (y - APEX[1]) * MINI
    a = SIDE + x * MINI / R
    q = R * 0.35 + bottle_r(h) * 0.65 + 0.0012 + out * MINI * 0.80
    return Vector((-q * math.cos(a), h, q * math.sin(a)))


def flask():
    p = Model("lachgas_flasche")
    bottle(p, "Needle2")
    ob = p.build(62)
    ob["hose"], ob["hose_dir"] = list(OUTLET), [1.0, 0.0, 0.0]
    p.needle.build(62)


def item():
    p = Model("lachgas")
    bottle(p, "Needle")
    end, down = mask(p, on_side, 22, 5, (1.0, 0.90, 0.60), scale=MINI, seg=12)
    loop = on_hook(0.0770, 0.0605)                                             # Öse am Maskenrand
    with p.placed(basis(loop, on_hook(1.0, 0.0))) as q:
        q.torus((0, 0, 0), 0.0085, 0.0022, "gas_teal", "z", 10, 4)
    # Schlauch: vom Ventil an der Seite hinab bis unten, hochgewickelt, von der obersten Windung zur Maske
    r, far = R + HOSE + 0.0002, R + 3 * HOSE - 0.0010
    start, step = 0.42, 20                                                     # Beginn (rad), Punkte je Windung
    goal = math.tau + math.pi - SIDE                                           # unter der Maske geht es hoch
    turns = (goal - 0.55 - start) / math.tau
    y0, pitch = -0.1405, 2 * HOSE + 0.0008
    count = round(turns * step)
    wind = [start + math.tau * turns * i / count for i in range(count + 1)]
    coil = [Vector((r * math.cos(a), y0 + pitch * (a - start) / math.tau, r * math.sin(a))) for a in wind]
    drop = flow([OUTLET + Vector((-0.010, 0, 0)), OUTLET + Vector((0.010, -0.002, 0)), (0.0800, 0.0840, 0.0), (0.0835, 0.0400, 0.0),
                 (r + 0.001, -0.0300, 0.0), (r, -0.0800, 0.0), (far, -0.1130, 0.0), (far, -0.1300, 0.0050), coil[0], coil[1]], 3)[:-3]
    up = [Vector((r * math.cos(goal + a), coil[-1].y + y, r * math.sin(goal + a))) for a, y in ((-0.30, 0.0050), (-0.10, 0.0190))]
    rise = flow([coil[-2], coil[-1], *up, end + down * 0.026 + on_hook(-0.012, 0.0), end - down * 0.003], 3)[4:]
    p.tube(thin(drop) + coil + thin(rise, 0.12), HOSE, "gas_hose", seg=6)
    p.build(62)
    p.needle.build(62)


# --- Karton -----------------------------------------------------------------------------------

BAND = 0.0014                 # Dicke des Klebebands
EDGE = 0.0028                 # Luft zwischen Karton und Außenmaß für Band und Aufdruck


class Carton(Model):
    """Karton wie in build_items.py (Deckelklappen, Klebeband), mit kurzem Band an den Seiten."""

    def __init__(self, name, size, tape=0.05, flap=0.009, r=0.010, drop=0.034):
        super().__init__(name)
        w, h, d = (v - 2 * EDGE for v in size)
        self.w, self.h, self.d = w, h, d
        self.labels = []
        body = block((w, h - flap, d), "tint", (0, -flap / 2, 0), r, 2)
        soften(body, 0.0025)
        self.skin([body])
        self.box((0, h / 2 - flap, 0), (w - 0.012, 0.008, d - 0.012), "tint_dark", 0.0)
        for s in (-1, 1):
            half = w / 2 - 0.0015
            lid = slab(rect(s * (half / 2 + 0.0015), 0, half, d), "tint", X, Z, Y, h / 2 - flap * 0.72, h / 2,
                       [r if (c > 0) == (s > 0) else 0.0 for c in (-1, 1, 1, -1)], 2)
            soften(lid, 0.0022)
            self.skin([lid])
        y, z, k = h / 2 + BAND / 2, d / 2 + BAND / 2, 0.004
        path = [(0, y - drop, -z), (0, y - k, -z), (0, y - k * 0.3, -z + k * 0.3), (0, y, -z + k)]
        path += [(0, b, -c) for _x, b, c in reversed(path)]
        ribbon(self, path, tape, BAND, "tape")
        teeth = 7
        edge = [(tape * (0.5 - (i + 0.5 * j) / teeth), -0.006 * j) for i in range(teeth) for j in (0, 1)] + [(-tape / 2, 0)]
        for name, at in (("-z", -d / 2), ("+z", d / 2)):
            with self.on(name, (0, y - drop, at)) as q:
                q.plate(edge + [(-tape / 2, 0.004), (tape / 2, 0.004)], "tape", 0.0, BAND)

    def side(self, name):
        at = {"x": (self.w / 2, 0, 0), "y": (0, self.h / 2, 0), "z": (0, 0, self.d / 2)}[name[1]]
        self.middle = [v if name[0] == "+" else -v for v in at]
        return self.on(name, self.middle)

    def name_at(self, name, x, y, width):
        """Platz für den Namen des Gegenstands (items/item_visual.gd druckt ihn auf)."""
        n = Vector(tech.FACES[name][0]).cross(Vector(tech.FACES[name][1]))
        at = tech.face(name, self.middle) @ Vector((x, y, PRINT * 2))
        self.labels += [*at, math.atan2(n.x, n.z), width]


def carton():
    c = Carton("karton_lachgas", (0.30, 0.24, 0.30))
    flat = lambda x, y, h: Vector((x, y, h))
    for name in ("+z", "-z"):
        with c.side(name) as q:
            grin(q, flat, 0.0, -0.012, 0.074, n=18)
            tech.icon_this_way_up(q, -0.112, -0.082, 0.040)
            tech.icon_fragile(q, 0.114, -0.082, 0.042)
    for name in ("+x", "-x"):
        with c.side(name) as q:
            giggle_sign(q, flat, -0.070, 0.024, 0.116)
            balloon(q, flat, 0.070, 0.034, 0.122)
        c.name_at(name, 0, -0.076, 0.25)
    with c.side("+y") as q:
        grin(q, flat, -0.086, 0.0, 0.046, n=14)
        tech.sticker(q, 0.086, 0.0, 0.092, 0.074)
    c.build()["labels"] = c.labels


stage = lib.Stage("SWF_Boost", "boost.glb", "Boost")
item()
flask()
masks()
carton()
tech.shelve()
result = stage.finish()
print("BOOST", {k: v for k, v in result.items() if k != "parts"})
