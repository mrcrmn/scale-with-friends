"""Der Praktikanten-Hut: Wer in der Bar verliert, trägt ihn für eine Weile (world/fun/intern_sync.gd).

Zu große Warnfarben-Kappe, vorn ein Namensschild, obendrauf ein Pappträger mit vier Bechern Kaffee für
die anderen, einer ist schon übergeschwappt. Ergebnis: assets/models/intern_hat.glb mit
    intern        Kappe mit Schirm, Stift, Zettel und Kaffeeflecken
    InternTray    Pappträger mit Bechern, Ursprung in der Mitte unten: schwankt (actors/blob/intern_hat.gd)
    InternBadge   Namensschild, +Z zeigt nach vorn aus dem Schild heraus; die Schrift setzt das Spiel darauf
Koordinaten wie in build_blob.py: Körperraum des Blobs, Scheitel bei TOP, vorn ist -z.

    blender -b --factory-startup -P tools/blender/build_intern_hat.py -- --preview <ordner>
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
from swf_lib import X, Y, Z, Part, ball, prism, rounded

# --- Körper des Blobs: Maße und Formeln wie in build_blob.py ---------------------------------

MID, HALF, RAD = 0.6, 0.624, 0.42
TOP = MID + HALF


def body_r(y):
    u = max(-1.0, min(1.0, (y - MID) / HALF))
    r = RAD * (1.0 - abs(u) ** 2.25) ** (1.0 / 2.25)
    return r * (1.0 - 0.055 * u) * (1.0 - 0.035 * math.exp(-((u - 0.06) / 0.24) ** 2))


# --- Kappe ------------------------------------------------------------------------------------

RIM, LIFT, GAP = 1.052, 0.062, 0.016
SLOPE = 0.20                  # so weit lehnt sich die steife Vorderseite zurück (Steigung)
FRONT = 0.318                 # z der Vorderseite auf Höhe FRONT_Y
FRONT_Y = 1.10


def front_z(y):
    return -(FRONT - (y - FRONT_Y) * SLOPE)


def dome(a, t, out=0.0):
    """Punkt auf der Kappe: Winkel a (x = cos, z = sin, vorn = -pi/2), t 0 am Rand bis 1 oben."""
    def at(a, t):
        s = math.sin(min(t, 1.0) * math.pi * 0.5)
        y = RIM + (TOP + LIFT - RIM) * s
        r = 0.0 if t >= 1.0 else body_r(RIM + (TOP - RIM) * min(0.9995, s)) + GAP * (1.0 - t ** 3)
        w = max(0.0, -math.sin(a)) ** 1.3 * math.sin(math.pi * min(1.0, t * 1.06)) if t < 0.94 else 0.0
        r += 0.105 * w                                     # vorn hochgezogen wie bei Truckerkappen …
        y += 0.030 * w
        p = Vector((r * math.cos(a), y, r * math.sin(a)))
        flat = front_z(p.y)                                # … und dort eben, damit das Schild anliegt
        if p.z < flat + 0.1:
            p.z = flat + 0.007 * math.log1p(math.exp((p.z - flat) / 0.007))
        return p
    p = at(a, t)
    if out == 0.0:
        return p
    e = 0.01
    n = (at(a + e, t) - at(a - e, t)).cross(at(a, min(0.93, t + e)) - at(a, t - e))
    n.normalize()
    if n.dot(p - Vector((0, 1.0, 0))) < 0:
        n = -n
    return p + n * out


def grid(rows):
    """Netz aus Reihen gleich langer Punktlisten."""
    bm = bmesh.new()
    vs = [[bm.verts.new(q) for q in row] for row in rows]
    for a, b in zip(vs, vs[1:]):
        for k in range(len(a) - 1):
            bm.faces.new((a[k], b[k], b[k + 1], a[k + 1]))
    bm.normal_update()
    return bm


def lathe_y(p, prof, mat, seg=40, xf=None):
    bm = bmesh.new()
    rings = []
    for y, r in prof:
        rings.append([bm.verts.new((0, y, 0))] if r < 1e-4 else
                     [bm.verts.new((r * math.cos(k * math.tau / seg), y, r * math.sin(k * math.tau / seg))) for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            if len(a) == 1:
                bm.faces.new((a[0], b[k], b[j]))
            elif len(b) == 1:
                bm.faces.new((a[k], b[0], a[j]))
            else:
                bm.faces.new((a[k], b[k], b[j], a[j]))
    if len(rings[0]) > 1 and len(rings[-1]) > 1:
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((rings[-1][k], rings[0][k], rings[0][j], rings[-1][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return p.merge(bm, mat, xf)


def cap():
    p = Part("intern", 0, (0, 0.4, 0))
    seg, steps = 48, 12
    bm = bmesh.new()
    rows = []
    for y, r in ((RIM + 0.03, body_r(RIM + 0.03) - 0.02), (RIM - 0.006, body_r(RIM) + GAP * 0.3), (RIM - 0.008, body_r(RIM) + GAP * 0.75)):
        rows.append([bm.verts.new((r * math.cos(k * math.tau / seg), y, r * math.sin(k * math.tau / seg))) for k in range(seg)])
    for i in range(steps):
        rows.append([bm.verts.new(dome(k * math.tau / seg, i / steps)) for k in range(seg)])
    top = bm.verts.new(dome(0.0, 1.0))
    for a, b in zip(rows, rows[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((a[k], b[k], b[j], a[j]))
    for k in range(seg):
        bm.faces.new((rows[-1][k], top, rows[-1][(k + 1) % seg]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "hat")
    # Nähte, Schweißband mit Reflexstreifen
    for k in range(6):
        a = k * math.tau / 6 + math.pi / 6 - math.pi / 2
        p.tube([dome(a, t) for t in [0.05 + 0.85 * q / 14 for q in range(15)]], 0.0036, "hat_dark", seg=4)
    band = lambda y, out: body_r(y) + GAP + out
    lathe_y(p, [(1.040, band(1.050, -0.012)), (1.046, band(1.050, 0.006)), (1.052, band(1.052, 0.009)), (1.092, band(1.092, 0.011)), (1.098, band(1.098, 0.006)), (1.098, band(1.098, -0.012))], "hat_dark", 48)
    lathe_y(p, [(1.060, band(1.060, 0.004)), (1.060, band(1.060, 0.0125)), (1.082, band(1.082, 0.0135)), (1.082, band(1.082, 0.004))], "silver", 48)
    # Schirm: breit, vorn leicht hochgebogen, damit man das Gesicht sieht
    r0 = body_r(1.055) - 0.004
    bm = bmesh.new()
    na, nt = 24, 4
    rows = []
    for i in range(na + 1):
        a = -1 + 2 * i / na
        phi = a * math.radians(66)
        reach = 0.220 * max(0.0, 1.0 - abs(a) ** 2.4) ** 0.55 + 0.004
        rows.append([bm.verts.new((r0 * math.sin(phi) * (1 + 0.12 * t * (1 - a ** 4)), 1.060 - 0.016 * a * a - 0.024 * t * (1 - 0.3 * a * a) + 0.004 * t * t, -r0 * math.cos(phi) - reach * t))
                     for t in [j / nt for j in range(nt + 1)]])
    for a, b in zip(rows, rows[1:]):
        for j in range(nt):
            bm.faces.new((a[j], b[j], b[j + 1], a[j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=bm.faces[:] + bm.edges[:] + bm.verts[:], thickness=0.017)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "hat_dark")
    # Gummischnur hält den Träger, eingehakt am Band
    for a in (0.0, math.pi):
        p.tube([dome(a, 0.10 + 0.66 * q / 10, 0.004) for q in range(11)], 0.0095, "hat_accent", seg=6)
        p.merge(ball(0.017), "ink", Matrix.Translation(dome(a, 0.09, 0.008)))
    stains(p)
    pencil(p)
    note(p)
    p.build(42)


def stains(p):
    """Übergeschwappt: eine Pfütze läuft unter dem Träger hervor und in Nasen die Kappe herunter."""
    puddle(p, -1.16, -0.18, ((-0.98, 0.055, 0.20), (-0.76, 0.070, 0.47), (-0.52, 0.050, 0.30), (-0.32, 0.045, 0.12)))
    puddle(p, 2.05, 2.75, ((2.25, 0.050, 0.16), (2.50, 0.065, 0.36)))
    p.merge(ball(0.030), "gar_coffee", Matrix.Translation((0.205, 1.041, -0.385)) @ Matrix.Diagonal((1.25, 0.22, 0.85, 1.0)))
    p.merge(ball(0.014), "gar_coffee", Matrix.Translation((0.150, 1.040, -0.420)) @ Matrix.Diagonal((1.0, 0.40, 1.0, 1.0)))


def puddle(p, a0, a1, drops):
    """Fläche auf der Kappe von Winkel a0 bis a1; drops: (Winkel, halbe Breite, Länge) der Nasen."""
    cols, n = round((a1 - a0) / 0.022), 5
    def low(a):
        edge = min((a - a0) / 0.10, (a1 - a) / 0.10, 1.0)
        t = 0.80 - 0.10 * math.sqrt(max(0.0, 1.0 - (1.0 - max(edge, 0.0)) ** 2))
        for c, w, long in drops:
            u = abs(a - c) / w
            if u < 1.0:                                        # unten rund und etwas dicker, oben Kehle
                t = min(t, 0.70 - long * (1.0 - u ** 3.2) ** 0.5)
        return t
    rows = []
    for i in range(cols + 1):
        a = a0 + (a1 - a0) * i / cols
        t0 = low(a)
        side = 0.0 if i in (0, cols) else 1.0
        rows.append([dome(a, 0.84 + (t0 - 0.84) * j / n, (0.0065 if 0 < j < n else -0.002) * side - 0.001) for j in range(n + 1)])
    bm = grid(rows)
    if sum(f.normal.dot(f.calc_center_median() - Vector((0, 1.0, 0))) for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm, "gar_coffee")


def pencil(p):
    """Bleistift hinterm nicht vorhandenen Ohr, klemmt rechts am Band."""
    r = body_r(1.098) + GAP + 0.020
    mid, d = Vector((-r, 1.108, -0.030)), Vector((0.02, -0.26, -1.0)).normalized()
    a, b = mid - d * 0.150, mid + d * 0.150
    p.rod(a, b, 0.0145, "casino_yellow", seg=6, r=0.0)
    p.rod(a - d * 0.030, a + d * 0.002, 0.0152, "silver", seg=14, r=0.002)
    p.rod(a - d * 0.060, a - d * 0.028, 0.0142, "hat_accent", seg=14, r=0.005)
    turn = Vector((0, 1, 0)).rotation_difference(d).to_matrix().to_4x4()
    lathe_y(p, [(0.0, 0.0), (0.0, 0.0144), (0.032, 0.0054), (0.032, 0.0)], "card", 12, Matrix.Translation(b) @ turn)
    lathe_y(p, [(0.031, 0.0), (0.031, 0.0057), (0.046, 0.0)], "ink", 12, Matrix.Translation(b) @ turn)


def note(p):
    """Klebezettel mit der Bestellung, hinten links."""
    mid, n = 1.02, 6
    def at(u, v, out):
        lift = 0.016 * max(0.0, -v) ** 2                      # untere Kante steht ab
        return dome(mid + u * 0.21, 0.40 + v * 0.155, out + lift)
    rows = [[at(-1 + 2 * i / n, -1 + 2 * j / n, 0.0040) for i in range(n + 1)] for j in range(n + 1)]
    bm = grid(rows)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=bm.faces[:] + bm.edges[:] + bm.verts[:], thickness=0.0022)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "note")
    for v, u0, u1 in ((0.55, -0.7, 0.45), (0.18, -0.7, 0.7), (-0.18, -0.7, 0.15), (-0.52, -0.7, 0.55)):
        p.tube([at(u0 + (u1 - u0) * k / 6, v + 0.05 * math.sin(k * 2.1), 0.0068) for k in range(7)], 0.0024, "ink", seg=5)


# --- Pappträger mit Bechern --------------------------------------------------------------------

BASE = 1.276                  # Unterseite des Trägers, sitzt knapp im Scheitel der Kappe
CUP_R, CUP_H, STEP = 0.0670, 0.166, 0.0780
CUP_SEG = 18


def cup(q, x, z, kind, lean=(0.0, 0.0), sink=0.0):
    xf = Matrix.Translation((x, BASE + 0.012 - sink, z)) @ Matrix.Rotation(lean[0], 4, "X") @ Matrix.Rotation(lean[1], 4, "Z")
    r = lambda y: CUP_R * (0.74 + 0.26 * y / CUP_H)
    body = "casino_red" if kind == "red" else "casino_paper"
    lathe_y(q, [(0.0, 0.0), (0.0, r(0) - 0.004), (0.004, r(0)), (CUP_H - 0.004, r(CUP_H - 0.004)), (CUP_H - 0.004, r(CUP_H) - 0.007), (CUP_H - 0.030, r(CUP_H - 0.03) - 0.007), (CUP_H - 0.030, 0.0)], body, CUP_SEG, xf)
    if kind != "red":
        lathe_y(q, [(0.052, r(0.052) - 0.002), (0.052, r(0.052) + 0.0035), (0.120, r(0.120) + 0.0035), (0.120, r(0.120) - 0.002)], "bar_card", CUP_SEG, xf)
        # aufgemaltes Bohnen-Zeichen statt Schrift
        for s in (-1, 1):
            a = -math.pi / 2 if z < 0 else math.pi / 2
            c = Vector(((r(0.086) + 0.0030) * math.cos(a) + s * 0.0085, 0.086, (r(0.086) + 0.0030) * math.sin(a)))
            q.merge(ball(0.0105), "gar_coffee", xf @ Matrix.Translation(c) @ Matrix.Rotation(-s * 0.25, 4, "Z") @ Matrix.Diagonal((0.62, 1.25, 0.32, 1.0)))
    if kind == "open":                                         # ohne Deckel: randvoll und übergeschwappt
        lathe_y(q, [(CUP_H - 0.012, 0.0), (CUP_H - 0.012, r(CUP_H) - 0.0065), (CUP_H - 0.008, r(CUP_H) - 0.0068), (CUP_H - 0.0045, r(CUP_H) * 0.5), (CUP_H - 0.004, 0.0)], "gar_coffee", CUP_SEG, xf)
        lathe_y(q, [(CUP_H - 0.007, r(CUP_H) - 0.0065), (CUP_H - 0.007, r(CUP_H) + 0.0022), (CUP_H - 0.001, r(CUP_H) + 0.0030), (CUP_H + 0.002, r(CUP_H) - 0.0010), (CUP_H - 0.002, r(CUP_H) - 0.0065)], body, CUP_SEG, xf)
        a = -1.0
        for turn, end in ((0.0, 0.066), (0.34, 0.112)):
            side = Vector((math.cos(a + turn), 0, math.sin(a + turn)))
            pts = [side * (r(CUP_H) - 0.010) + Vector((0, CUP_H - 0.007, 0)), side * (r(CUP_H) + 0.0005) + Vector((0, CUP_H + 0.0025, 0))]
            pts += [side * (r(y) + 0.0040) + Vector((0, y, 0)) for y in (CUP_H - 0.004, CUP_H - 0.020, (CUP_H + end) / 2, end)]
            q.tube([xf @ v for v in pts], 0.0068, "gar_coffee", seg=6)
            q.merge(ball(0.0100), "gar_coffee", xf @ Matrix.Translation(pts[-1]) @ Matrix.Diagonal((1.0, 1.35, 1.0, 1.0)))
        return
    lid = "ink" if kind != "red" else "white"
    h = CUP_H
    lathe_y(q, [(h - 0.010, r(h) - 0.004), (h - 0.010, r(h) + 0.0048), (h - 0.002, r(h) + 0.0052), (h + 0.002, r(h) + 0.0010), (h + 0.0125, r(h) - 0.0050), (h + 0.0160, r(h) - 0.0080),
                (h + 0.0160, r(h) - 0.0130), (h + 0.0105, r(h) - 0.0160), (h + 0.0105, 0.0)], lid, CUP_SEG, xf)
    if kind == "red":                                          # Limo mit Strohhalm für die Chefin
        a, b = Vector((0.010, h, 0.004)), Vector((0.022, h + 0.075, 0.012))
        q.tube([xf @ v for v in (a, b, b + Vector((0.012, 0.022, 0.004)), b + Vector((0.038, 0.030, 0.010)))], 0.0062, "casino_yellow", seg=6)
    else:
        q.box(xf @ Vector((0, h + 0.0110, -0.034 if z < 0 else 0.034)), (0.022, 0.003, 0.008), "gar_coffee", r=0.001)


def tray():
    q = Part("InternTray", 0, (0, 0.6, 0), (0, BASE, 0), parent="intern")
    w = STEP * 2 + 0.030
    square = lambda s, y0, y1, r: prism(rounded([(-s, -s), (s, -s), (s, s), (-s, s)], r, 7), X, Z, Y, y0, y1)
    # Boden und hochgezogener Rand aus Presspappe
    s = w * 0.5 + 0.022
    bm = square(s, BASE, BASE + 0.030, 0.050)
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs(e.verts[0].co.y - e.verts[1].co.y) < 1e-6], offset=0.008, segments=2, profile=0.5, affect="EDGES")
    q.merge(bm, "card")
    for x in (-1, 1):                                          # Mulden, in denen die Becher stecken
        for z in (-1, 1):
            lathe_y(q, [(0.0, CUP_R * 0.80), (0.0, CUP_R * 1.10), (0.040, CUP_R * 1.06), (0.046, CUP_R * 1.00), (0.046, CUP_R * 0.86), (0.0, CUP_R * 0.80)], "card", CUP_SEG,
                    Matrix.Translation((x * STEP, BASE + 0.012, z * STEP)))
    bm = square(0.020, BASE + 0.02, BASE + 0.085, 0.008)       # Griff in der Mitte
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs(e.verts[0].co.y - e.verts[1].co.y) < 1e-6], offset=0.005, segments=2, profile=0.5, affect="EDGES")
    q.merge(bm, "card")
    cup(q, STEP, -STEP, "open", (0.05, -0.05))
    cup(q, -STEP, -STEP, "paper", (0.0, 0.03))
    cup(q, STEP, STEP, "red", (-0.04, -0.02))
    cup(q, -STEP, STEP, "paper", (0.03, 0.07))
    q.build(42)


# --- Namensschild --------------------------------------------------------------------------------

BADGE = (0.262, 0.136)        # Breite, Höhe; dieselben Maße in actors/blob/intern_hat.gd


def badge():
    lean = math.atan(SLOPE)
    y = 1.176
    q = Part("InternBadge", 0, (0, 0.2, -0.4), (0, y, front_z(y) - 0.0060), rot=(-lean, math.pi, 0.07), parent="intern")
    w, h = BADGE[0] * 0.5, BADGE[1] * 0.5
    plate = lambda x0, y0, x1, y1, r, z0, z1: prism(rounded([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], r, 5), X, Y, Z, z0, z1)
    bm = plate(-w, -h, w, h, 0.020, -0.006, 0.006)
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6], offset=0.003, segments=2, profile=0.5, affect="EDGES")
    q.merge(bm, "hat_accent", q.xf)
    q.merge(plate(-w + 0.009, -h + 0.014, w - 0.009, h - 0.046, 0.006, 0.002, 0.0078), "white", q.xf)
    # Klammer hält es oben an der Kappe
    q.merge(plate(-0.022, h - 0.010, 0.022, h + 0.020, 0.005, -0.004, 0.0100), "steel", q.xf)
    q.merge(ball(0.0065), "ink", q.xf @ Matrix.Translation((0, h + 0.006, 0.0100)))
    q.build(35)


stage = lib.Stage("SWF_InternHat", "intern_hat.glb", "InternHat", ["Hut"])
cap()
tray()
badge()
result = stage.finish()
if "--preview" in sys.argv:
    stage.preview(sys.argv[sys.argv.index("--preview") + 1], [("v", (0.0, 0.12, -1.0), 0.0), ("l", (1.0, 0.25, -0.35), 0.0), ("r", (-1.0, 0.25, -0.2), 0.0), ("h", (0.5, 0.45, 0.8), 0.0)], (900, 800))
print("INTERN", {k: v for k, v in result.items() if k != "parts"})
