"""Modelle für den Minijob „Human in the Loop“ (Robotaxis, die auf einen Menschen warten).

Ergebnis: assets/models/taxi.glb mit
    traffic_cone   Pylon, heißt wie seine id in data/items/; Ursprung in der Mitte, vorn ist −Z
    cone_hat       derselbe als Hut (data/hats/pylon.tres), im Körperraum des Blobs wie in build_intern_hat.py
    taxi_tablet    Tablet am Scherenarm, das ein Robotaxi fürs CAPTCHA ausklappt; Ursprung an der Tür, vorn ist +Z
Die Schrift auf dem Tablet setzt das Spiel (world/gigs/taxi_stage.gd).

    blender -b --factory-startup -P tools/blender/build_taxi.py -- --preview <ordner>
"""

import importlib
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import bmesh
import tech_parts as tech

importlib.reload(tech)
from mathutils import Matrix, Vector
from tech_parts import Model, circle, rect

H = 0.60                      # Höhe des Pylons
SIDE = 0.36                   # Kantenlänge des Gummifußes
FOOT = 0.042
WALL = [(FOOT, 0.134), (H - 0.012, 0.030)]          # Mantel: (Höhe, Radius)


def radius(y):
    (y0, r0), (y1, r1) = WALL
    return r0 + (r1 - r0) * (y - y0) / (y1 - y0)


def on_cone(a, y, out=0.0):
    """Punkt auf dem Mantel: Winkel a (0 = vorn, −Z), Höhe y."""
    r = radius(y) + out
    return Vector((r * math.sin(a), y, -r * math.cos(a)))


def patch(p, a, y, shape, mat, layer, n=6):
    """Gewölbter Aufkleber: shape(u, v) mit u, v in −1…1 gibt (Breite, Höhe) in Metern um (a, y)."""
    bm = bmesh.new()
    rows = []
    for j in range(n + 1):
        row = []
        for i in range(n + 1):
            dx, dy = shape(-1 + 2 * i / n, -1 + 2 * j / n)
            row.append(bm.verts.new(on_cone(a + dx / radius(y + dy), y + dy, tech.PRINT * layer + 0.0006)))
        rows.append(row)
    for lo, hi in zip(rows, rows[1:]):
        for i in range(n):
            bm.faces.new((lo[i], lo[i + 1], hi[i + 1], hi[i]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00005)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.00005)
    bm.normal_update()
    if sum(f.normal.dot(Vector((math.sin(a), 0, -math.cos(a)))) for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm, mat)


def disc(r, sx=1.0, sy=1.0, x=0.0, y=0.0):
    """Quadrat auf Kreis abgebildet"""
    return lambda u, v: (x + r * sx * u * math.sqrt(1 - v * v / 2), y + r * sy * v * math.sqrt(1 - u * u / 2))


def block(w, h, x=0.0, y=0.0, turn=0.0):
    c, s = math.cos(turn), math.sin(turn)
    return lambda u, v: (x + (u * w * c - v * h * s) / 2, y + (u * w * s + v * h * c) / 2)


def curve(p, a, y, pts, w, mat, layer):
    """Filzstift-Strich auf dem Mantel"""
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        d = math.hypot(x1 - x0, y1 - y0)
        patch(p, a, y, block(d + w * 0.7, w, (x0 + x1) / 2, (y0 + y1) / 2, math.atan2(y1 - y0, x1 - x0)), mat, layer, 1)


def foot(p):
    """Gummifuß: quadratisch, mit Noppen, Griffmulden und einem Reifenabdruck"""
    p.box((0, 0.008 + (FOOT - 0.008) / 2, 0), (SIDE, FOOT - 0.008, SIDE), "wg_iron", 0.012, seg=3)
    for x in (-1, 1):
        for z in (-1, 1):
            p.box((x * 0.135, 0.006, z * 0.135), (0.070, 0.012, 0.070), "wg_iron", 0.004, seg=1)
    with p.on("+y", (0, FOOT, 0)) as q:
        for m in (-1, 1):                                                       # Tragemulden
            q.ink(rect(m * 0.158, 0.0, 0.014, 0.090), "ink", 1, r=0.006, seg=3)
        for k in range(7):                                                      # hier ist jemand drübergefahren
            t = -0.150 + k * 0.026
            for m in (-1, 1):
                x, y = 0.128 + m * 0.013, t - 0.02
                q.ink([(x - 0.010, y - 0.004), (x + 0.010, y + m * 0.007), (x + 0.010, y + m * 0.007 + 0.009), (x - 0.010, y + 0.005)], "dark", 1)
    with p.on("-z", (0, 0.026, -SIDE / 2)) as q:                                # Inventarnummer
        tech.sticker(q, -0.085, 0.0, 0.080, 0.022)
        tech.arrow_up(q, 0.110, 0.0, 0.020)
    p.cyl((-0.120, FOOT + 0.002, 0.140), 0.011, 0.008, "wg_pink", "y", seg=10, r=0.003)     # Kaugummi


def mantle(p, bands=("wg_orange", "wg_white")):
    seg = 32
    p.turned([(FOOT - 0.004, 0.0), (FOOT - 0.004, 0.156), (FOOT + 0.006, 0.156), (FOOT + 0.014, 0.146), (FOOT + 0.018, radius(FOOT + 0.018))]
             + [(H - 0.012, radius(H - 0.012)), (H - 0.002, 0.030), (H, 0.026), (H - 0.002, 0.020), (H - 0.060, 0.022), (H - 0.060, 0.0)], bands[0], (0, 0, 0), "y", seg)
    for y0, y1 in ((0.190, 0.305), (0.385, 0.455)):                             # Reflexbänder mit Kante
        p.turned([(y0, radius(y0) - 0.002), (y0 + 0.0015, radius(y0) + 0.0022), (y1 - 0.0015, radius(y1) + 0.0022), (y1, radius(y1) - 0.002)], bands[1], (0, 0, 0), "y", seg)


def cone():
    p = Model("traffic_cone")
    foot(p)
    mantle(p)
    # Vorn ein Gesicht mit Filzstift: Er weiß, was er getan hat
    band = 5
    for m in (-1, 1):
        patch(p, 0.0, 0.258, disc(0.0085, 1.0, 1.25, m * 0.026), "ink", band)
        curve(p, 0.0, 0.258, [(m * 0.040, 0.021), (m * 0.016, 0.026 - 0.003 * m)], 0.0048, "ink", band)
    curve(p, 0.0, 0.258, [(-0.030, -0.024), (-0.016, -0.032), (0.002, -0.034), (0.018, -0.030), (0.030, -0.019)], 0.0052, "ink", band)
    # Hinten ein Aufkleber: Raute mit Blitz, daneben zwei Reste von alten
    patch(p, math.pi, 0.120, disc(0.040), "ink", 1)
    patch(p, math.pi, 0.120, disc(0.036), "wg_yellow", 2)
    curve(p, math.pi, 0.120, [(0.008, 0.024), (-0.009, 0.001), (0.009, -0.001), (-0.007, -0.024)], 0.0080, "ink", 3)
    patch(p, 1.95, 0.352, block(0.046, 0.030, turn=0.22), "wg_white", 1, 3)
    patch(p, 1.95, 0.352, block(0.038, 0.007, 0.0, 0.006, 0.22), "wg_blue", 2, 2)
    patch(p, 1.95, 0.352, block(0.026, 0.004, -0.003, -0.006, 0.22), "ink", 2, 2)
    # Schrammen: dunkler Gummi vom letzten Außenspiegel
    for a, y, w, turn in ((-1.30, 0.135, 0.070, 0.35), (-1.38, 0.118, 0.045, 0.30), (-1.15, 0.350, 0.050, -0.20), (2.60, 0.500, 0.030, 0.55), (0.95, 0.105, 0.052, -0.42)):
        patch(p, a, y, block(w, 0.0055, turn=turn), "wg_quilt_a", 1, 3)
    # Klebeband hielt hier einmal ein Schild
    patch(p, 0.72, 0.505, block(0.030, 0.016, turn=-0.3), "wg_linen", 1, 3)
    bmesh.ops.translate(p.bm, vec=(0, -H / 2, 0), verts=p.bm.verts)
    p.build(36)


# --- Hut: dieselben Maße des Körpers wie in build_blob.py -------------------------------------------

MID, HALF, RAD = 0.6, 0.624, 0.42


def body_r(y):
    u = max(-1.0, min(1.0, (y - MID) / HALF))
    r = RAD * (1.0 - abs(u) ** 2.25) ** (1.0 / 2.25)
    return r * (1.0 - 0.055 * u) * (1.0 - 0.035 * math.exp(-((u - 0.06) / 0.24) ** 2))


def hat():
    """Pylon als Hut: Fuß als Krempe, leicht schief, mit Kinnband-Rest und Aufkleber."""
    p = Model("cone_hat")
    rim, top = 1.075, 1.800
    inner = body_r(rim) + 0.004
    tilt = Matrix.Translation((0, rim, 0)) @ Matrix.Rotation(-0.075, 4, "Z") @ Matrix.Rotation(0.05, 4, "X") @ Matrix.Translation((0, -rim, 0))
    with p.placed(tilt) as q:
        # Quadratische Krempe mit rundem Loch
        n, s = 48, 0.375
        def square(a, half, r=0.07):
            c, d = math.cos(a), math.sin(a)
            k = (abs(c) ** 7 + abs(d) ** 7) ** (-1 / 7)
            return Vector((c * k * half, 0, d * k * half))
        rings = []
        for half, y in ((None, rim - 0.022), (s - 0.012, rim - 0.022), (s, rim - 0.012), (s, rim + 0.012), (s - 0.012, rim + 0.022), (None, rim + 0.022)):
            ring = []
            for k in range(n):
                a = math.tau * k / n
                v = Vector((math.cos(a) * inner, 0, math.sin(a) * inner)) if half is None else square(a, half)
                ring.append(Vector((v.x, y, v.z)))
            rings.append(ring)
        bm = bmesh.new()
        vs = [[bm.verts.new(v) for v in ring] for ring in rings]
        for a, b in zip(vs, vs[1:] + vs[:1]):
            for k in range(n):
                bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        q.merge(bm, "wg_iron")
        r0, r1 = inner + 0.010, 0.062
        at = lambda y: r0 + (r1 - r0) * (y - rim) / (top - rim)
        q.turned([(rim + 0.018, inner), (rim + 0.018, r0 + 0.020), (rim + 0.034, r0 + 0.014), (rim + 0.040, at(rim + 0.040)), (top - 0.016, at(top - 0.016)), (top - 0.004, r1 - 0.004), (top, r1 - 0.012), (top - 0.004, r1 - 0.024),
                  (top - 0.060, r1 - 0.022), (top - 0.060, 0.0)], "hat", (0, 0, 0), "y", 40)
        for y0, y1 in ((1.235, 1.385), (1.500, 1.590)):
            q.turned([(y0, at(y0) - 0.004), (y0 + 0.002, at(y0) + 0.0035), (y1 - 0.002, at(y1) + 0.0035), (y1, at(y1) - 0.004)], "hat_accent", (0, 0, 0), "y", 40)
        for x in (-1, 1):                                                       # Griffmulden
            q.box((x * (s - 0.030), rim + 0.0225, 0), (0.016, 0.003, 0.12), "ink", 0.001, seg=1)
        with q.on("+y", (0, rim + 0.022, 0)) as f:                              # Reifenabdruck auf der Krempe
            for k in range(3):
                f.ink(rect(0.300, -0.330 + k * 0.026, 0.050, 0.011), "dark", 1)
        # Aufkleber vorn: der Dank der Taxis
        lean = math.atan((r0 - r1) / (top - rim))
        y = 1.445
        with q.placed(Matrix.Translation((0, y, -at(y) - 0.004)) @ Matrix.Rotation(math.pi, 4, "Y") @ Matrix.Rotation(-lean, 4, "X")) as f:
            f.cyl((0, 0, 0.000), 0.056, 0.010, "ink", "z", seg=28, r=0.003)
            f.cyl((0, 0, 0.003), 0.049, 0.010, "led", "z", seg=28, r=0.003)
            heart = [(0.0, -0.030), (0.030, 0.002), (0.029, 0.018), (0.016, 0.026), (0.004, 0.020), (0.0, 0.013), (-0.004, 0.020), (-0.016, 0.026), (-0.029, 0.018), (-0.030, 0.002)]
            f.plate(heart, "wg_white", 0.0075, 0.0110, r=0.003, seg=2)
    p.build(40)


# --- Tablet am Scherenarm ----------------------------------------------------------------------------

def tablet():
    p = Model("taxi_tablet")
    p.box((0, 0, 0.012), (0.170, 0.170, 0.024), "wg_iron", 0.010, seg=3)
    for x in (-0.062, 0.062):
        for y in (-0.062, 0.062):
            p.cyl((x, y, 0.026), 0.009, 0.006, "wg_steel", "z", seg=10, r=0.001)
    # Schere: drei Kreuze, die sich weit herausgestreckt haben
    n, reach, tall = 3, 0.105, 0.050
    for k in range(n):
        z0, z1 = 0.024 + k * reach, 0.024 + (k + 1) * reach
        for m, x in ((1, -0.012), (-1, 0.012)):
            p.rod((x, -m * tall, z0), (x, m * tall, z1), 0.0085, "wg_white", seg=8, r=0.002)
        for y in (-tall, tall):
            p.rod((-0.024, y, z1), (0.024, y, z1), 0.0095, "wg_iron", seg=10, r=0.002)
        p.rod((-0.022, 0, (z0 + z1) / 2), (0.022, 0, (z0 + z1) / 2), 0.0095, "led", seg=10, r=0.002)
    end = 0.024 + n * reach
    p.tube([(0.030, -0.050, 0.02), (0.045, -0.095, 0.10), (0.040, -0.085, 0.20), (0.030, -0.110, end - 0.03), (0.020, -0.050, end)], 0.0055, "ink", seg=6)
    lean = Matrix.Translation((0, 0.020, end + 0.020)) @ Matrix.Rotation(-0.30, 4, "X")
    with p.placed(lean) as q:
        q.box((0, 0, -0.004), (0.10, 0.10, 0.030), "wg_iron", 0.008, seg=2)
        q.box((0, 0, 0.022), (0.470, 0.290, 0.028), "wg_black", 0.024, seg=4)
        q.box((0, 0, 0.0350), (0.430, 0.250, 0.0060), "taxi_screen", 0.0025, seg=1)
        q.cyl((0, 0.135, 0.0364), 0.0040, 0.002, "wg_blue", "z", seg=10, r=0.0)
        for m in (-1, 1):                                                       # Gummiecken, falls es wieder jemand fallen lässt
            for v in (-1, 1):
                q.box((m * 0.216, v * 0.126, 0.022), (0.050, 0.050, 0.036), "led", 0.016, seg=3)
        with q.placed(Matrix.Translation((0, 0, 0.0386))) as f:
            # Kästchen, das jeder kennt, der Haken fehlt noch
            f.ink(rect(-0.150, 0.0, 0.062, 0.062), "ink", 1, r=0.010, seg=3)
            f.ink(rect(-0.150, 0.0, 0.050, 0.050), "wg_white", 2, r=0.006, seg=3)
            # Zeichen: zwei Pfeile im Kreis um ein Auge
            cx, cy, r = 0.158, 0.012, 0.028
            for t in (0.25, 0.25 + math.pi):
                arc = [(cx + (r + d) * math.cos(t + 2.35 * k / 9), cy + (r + d) * math.sin(t + 2.35 * k / 9)) for d, ks in ((0.0045, range(10)), (-0.0045, range(9, -1, -1))) for k in ks]
                f.ink(arc, "wg_blue", 1)
                e = t + 2.35
                tip = [(cx + (r + 0.013) * math.cos(e), cy + (r + 0.013) * math.sin(e)), (cx + r * math.cos(e + 0.50), cy + r * math.sin(e + 0.50)), (cx + (r - 0.013) * math.cos(e), cy + (r - 0.013) * math.sin(e))]
                f.ink(tip, "wg_blue", 1)
            f.ink(circle(cx, cy, 0.010, 14), "ink", 1)
            for k, w in enumerate((0.060, 0.042)):                              # Kleingedrucktes
                f.quads([(cx, -0.046 - k * 0.011, w, 0.0042)], "wg_linen", 0.0006)
            f.ink([(-0.085 + 0.012 * k, 0.108 - 0.0 * k) for k in range(2)] + [(-0.066, 0.100), (-0.098, 0.100)], "wg_linen", 1)
        # Fingertapser und ein Sprung in der Ecke
        with q.placed(Matrix.Translation((0, 0, 0.0386))) as f:
            for a, b in (((0.214, -0.124), (0.176, -0.096)), ((0.176, -0.096), (0.150, -0.103)), ((0.176, -0.096), (0.170, -0.070)), ((0.196, -0.111), (0.203, -0.082))):
                d = Vector((b[0] - a[0], b[1] - a[1]))
                nrm = Vector((-d.y, d.x)).normalized() * 0.0011
                f.ink([(a[0] - nrm.x, a[1] - nrm.y), (b[0] - nrm.x, b[1] - nrm.y), (b[0] + nrm.x, b[1] + nrm.y), (a[0] + nrm.x, a[1] + nrm.y)], "wg_linen", 1)
    p.build(36)


preview = sys.argv.index("--preview") if "--preview" in sys.argv else -1
folder = sys.argv[preview + 1] if preview >= 0 else ""
stage = lib.Stage("SWF_Taxi", "taxi.glb", "Taxi")
cone()
hat()
tablet()
tech.shelve(0.3)
result = stage.finish()
if folder:
    stage.preview(folder, [("front", (-0.45, 0.35, -1.0), 0.0), ("back", (0.45, 0.35, 1.0), 0.0)], (1500, 900))
print("TAXI", {k: v for k, v in result.items() if k != "parts"})
