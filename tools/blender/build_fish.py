"""Fische aus dem Tal: fünfzehn Fänge vom Cache Cod bis zum Unicorn.

Ergebnis: assets/models/fish.glb. Jedes Modell heißt wie die id in data/fish/ und füllt genau das Maß dort
(fit() passt es ein); Ursprung in der Mitte, das Maul zeigt nach −Z, der Rücken nach oben. Die Schwanzflosse ist
ein eigenes Unterteil „Tail_…“ mit dem Ursprung am Gelenk, damit der Fisch zappeln kann (FishWiggle).
Beim Wal und beim Einhorn schlägt sie auf und ab, das steht als „tail_axis“ im Modell.

    blender -b --factory-startup -P tools/blender/build_fish.py -- --preview <ordner>
"""

import importlib
import math
import os
import re
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import bmesh
import tech_parts as tech

importlib.reload(tech)
from swf_lib import MATS, X, Y, Z, ball, prism, rounded


DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "fish")


def size_of(name):
    """Maß aus der .tres: dort steht es nur einmal."""
    text = open(os.path.join(DATA, name + ".tres")).read()
    return [float(v) for v in re.search(r"^size = Vector3\(([^)]*)\)", text, re.M).group(1).split(",")]


def spline(rows, steps):
    """Weiche Zwischenwerte zwischen den Stützstellen (Catmull-Rom je Spalte)."""
    out = []
    n = len(rows)
    for i in range(n - 1):
        a, b, c, d = rows[max(i - 1, 0)], rows[i], rows[i + 1], rows[min(i + 2, n - 1)]
        for k in range(steps):
            t = k / steps
            out.append([0.5 * ((2 * q) + (r - p) * t + (2 * p - 5 * q + 4 * r - s) * t * t + (3 * q - p - 3 * r + s) * t ** 3)
                        for p, q, r, s in zip(a, b, c, d)])
    out.append(list(rows[-1]))
    return out


class Model(tech.Model):
    """Model, dessen Rohre weich durch ihre Punkte laufen (Barteln, Lippen, Mähne)."""

    def tube(self, pts, radius, mat, seg=8, flat=1.0):
        pts = [tuple(p) for p in pts]
        return super().tube(spline(pts, 4) if len(pts) < 10 else pts, radius, mat, seg, flat)


class Fish:
    """Ein Fisch im Bau: Rumpf und Schwanz in denselben Koordinaten, am Ende ins Maß gebracht."""

    def __init__(self, name, tail_at=None):
        self.name = name
        self.body = Model(name)
        self.tail = Model("Tail_" + name, origin=tail_at, parent=name) if tail_at else None

    def hull(self, rows, paint, seg=18, steps=4, power=1.0, part=None):
        """Rumpf aus Querschnitten [(z, y Mitte, hoch, tief, halbe Breite)]; paint(t, Höhe −1…1, z, Seite) -> Material."""
        p = part or self.body
        rings = spline(rows, steps)
        bm = bmesh.new()
        vs = []
        for z, y, up, down, w in rings:
            up, down, w = max(up, 0.0004), max(down, 0.0004), max(w, 0.0004)
            ring = []
            for k in range(seg):
                a = math.tau * (k + 0.5) / seg
                c, s = math.cos(a), math.sin(a)
                sx = math.copysign(abs(c) ** power, c)
                ring.append(bm.verts.new((sx * w, y + s * (up if s > 0 else down), z)))
            vs.append(ring)
        last = len(vs) - 1
        for i, (a, b) in enumerate(zip(vs, vs[1:])):
            for k in range(seg):
                ang = math.tau * (k + 1.0) / seg
                f = bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
                f.material_index = MATS.index(paint((i + 0.5) / last, math.sin(ang), (rings[i][0] + rings[i + 1][0]) / 2, math.cos(ang)))
        for ring, t in ((vs[0], 0.0), (vs[-1], 1.0)):
            f = bm.faces.new(ring)
            f.material_index = MATS.index(paint(t, 0.0, rings[0 if t == 0 else -1][0], 0.0))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        p.merge(bm)
        return self

    def fin(self, poly, mat, thick=0.006, x=0.0, r=0.006, part=None, rays=None, ray_mat=None):
        """Senkrechte Flosse aus (z, y); rays: Strahlen [(z0, y0, z1, y1)] als feine Rippen."""
        p = part or self.body
        p.merge(prism(rounded(poly, r, 3), Z, Y, X, x - thick / 2, x + thick / 2), mat)
        for a, b, c, d in rays or []:
            p.rod((x, b, a), (x, d, c), thick * 0.78, ray_mat or mat, seg=6, r=0.0)
        return self

    def side_fin(self, at, poly, mat, thick=0.005, spread=0.6, sweep=0.0, r=0.005, both=True):
        """Brustflosse an beiden Seiten: poly in (nach außen, nach hinten), spread kippt sie nach unten."""
        for s in ((-1, 1) if both else (1,)):
            q = Model("tmp")
            q.merge(prism(rounded([(a, b) for a, b in poly], r, 3), X, Z, Y, -thick / 2, thick / 2), mat)
            m = Matrix.Translation(Vector((at[0], at[1], at[2]))) @ Matrix.Rotation(-spread, 4, "Z") @ Matrix.Rotation(sweep, 4, "Y")
            if s < 0:
                m = Matrix.Diagonal(Vector((-1, 1, 1, 1))) @ m
            bmesh.ops.transform(q.bm, matrix=m, verts=q.bm.verts)
            if s < 0:
                bmesh.ops.reverse_faces(q.bm, faces=q.bm.faces)
            self.body.merge(q.bm)
        return self

    def eyes(self, x, y, z, r, white="fi_eye", pupil="fi_pupil", bulge=0.55, look=(0.0, 0.0), lid=None, both=True):
        """Glubschaugen: weiße Kugel, Pupille, Glanzpunkt und auf Wunsch ein müdes Lid."""
        for s in ((-1, 1) if both else (1,)):
            c = Vector((s * (x - r * (1.0 - bulge)), y, z))
            out = Vector((s, look[1], look[0])).normalized()
            self.body.merge(ball(r), white, Matrix.Translation(c))
            self.body.merge(ball(r * 0.60), pupil, Matrix.Translation(c + out * r * 0.50))
            self.body.merge(ball(r * 0.17), "shine", Matrix.Translation(c + out * r * 1.02 + Vector((0, r * 0.26, -r * 0.20))))
            if lid:
                q = ball(r * 1.09)
                bmesh.ops.bisect_plane(q, geom=q.verts[:] + q.edges[:] + q.faces[:], plane_co=(0, r * 0.30, 0), plane_no=(0, 1, 0.12), clear_inner=True)
                self.body.merge(q, lid, Matrix.Translation(c))
        return self

    def mouth(self, pts, mat="fi_pupil", r=0.0022):
        self.body.tube(pts, r, mat, seg=6)
        return self

    def gill(self, x, y, z, h, mat, bow=0.012, r=0.0022):
        """Kiemenbogen auf beiden Seiten."""
        for s in (-1, 1):
            pts = [(s * x * math.cos(a * 0.55), y + h * math.sin(a) * 0.5, z + bow * math.cos(a)) for a in [math.pi * (k / 8 - 0.5) for k in range(9)]]
            self.body.tube(pts, r, mat, seg=5)
        return self

    def spots(self, places, x, mat, r=0.006):
        """Flache Tupfen auf den Flanken: [(z, y, x, Größe)]"""
        for z, y, w, k in places:
            for s in (-1, 1):
                q = ball(r * k)
                self.body.merge(q, mat, Matrix.Translation(Vector((s * w, y, z))) @ Matrix.Diagonal(Vector((0.30, 1.0, 1.15, 1.0))))
        return self

    def build(self, extras=None, angle=42.0):
        """Ins Maß der .tres bringen und als Objekte in die Szene stellen."""
        parts = [p for p in (self.body, self.tail) if p]
        pts = [v.co for p in parts for v in p.bm.verts]
        lo = Vector(map(min, zip(*pts)))
        hi = Vector(map(max, zip(*pts)))
        want = Vector(size_of(self.name))
        k = Vector([want[i] / (hi[i] - lo[i]) for i in range(3)])
        print("FIT %-20s %s" % (self.name, " ".join("%.2f" % v for v in k)))
        m = Matrix.Diagonal(Vector((*k, 1.0))) @ Matrix.Translation(-(lo + hi) / 2)
        for p in parts:
            bmesh.ops.transform(p.bm, matrix=m, verts=p.bm.verts)
        if self.tail:
            self.tail.xf = Matrix.Translation(m @ self.tail.xf.translation)
        ob = self.body.build(angle)
        for key, v in (extras or {}).items():
            ob[key] = v
        if self.tail:
            self.tail.build(angle)


def two_tone(back, belly, edge=-0.25, lips=None, stripe=None, band=(0.0, 0.0)):
    """Rücken und Bauch, dazu auf Wunsch ein Streifen auf der Flanke und Lippen."""
    def paint(t, h, z, side):
        if lips and t < 0.035:
            return lips
        if stripe and band[0] < h < band[1] and t > 0.18:
            return stripe
        return back if h > edge else belly
    return paint


def fan(z, y, length, high, low, notch=0.35, n=5):
    """Schwanzflosse mit Kerbe und die Strahlen dazu."""
    poly = [(z, y + 0.012), (z + length * 0.55, y + high * 0.72), (z + length, y + high), (z + length * (1 - notch), y),
            (z + length, y - low), (z + length * 0.55, y - low * 0.72), (z, y - 0.012)]
    rays = []
    for k in range(n):
        t = k / (n - 1) * 2 - 1
        end = high if t > 0 else low
        reach = 1 - notch * (1 - abs(t)) - 0.10
        rays.append((z + 0.01, y + t * 0.007, z + length * reach, y + t * end * 0.86))
    return poly, rays


# --- Common -------------------------------------------------------------------------------------

def cache_cod():
    f = Fish("cache_cod", (0, 0.0, 0.135))
    f.hull([(-0.200, -0.012, 0.010, 0.012, 0.010), (-0.180, -0.008, 0.034, 0.030, 0.026), (-0.130, 0.0, 0.056, 0.050, 0.040), (-0.060, 0.004, 0.064, 0.062, 0.046),
            (0.030, 0.002, 0.052, 0.046, 0.036), (0.100, 0.0, 0.028, 0.026, 0.020), (0.145, 0.0, 0.017, 0.016, 0.010)], two_tone("fi_cod", "fi_cod_belly", -0.32, "fi_cod_dark"))
    for z0, z1, h in ((-0.095, -0.030, 0.050), (-0.018, 0.045, 0.036), (0.058, 0.108, 0.026)):                              # drei Rückenflossen, wie es sich gehört
        y = 0.050 - max(z0, 0) * 0.32
        f.fin([(z0, y), (z0 + 0.012, y + h * 0.95), (z0 + 0.026, y + h), (z1, y - 0.004)], "fi_cod_dark", rays=[(z0 + 0.012 + k * 0.012, y, z0 + 0.018 + k * 0.013, y + h * (0.86 - k * 0.2)) for k in range(3)])
    f.fin([(0.010, -0.044), (0.026, -0.076), (0.070, -0.030)], "fi_cod_dark")
    f.side_fin((0.036, -0.020, -0.075), [(0, -0.012), (0.046, 0.006), (0.050, 0.030), (0.0, 0.018)], "fi_cod_dark", spread=0.75, sweep=-0.5)
    poly, rays = fan(0.138, 0.0, 0.068, 0.052, 0.052, 0.22)
    f.fin(poly, "fi_cod_dark", part=f.tail, rays=rays)
    f.eyes(0.034, 0.022, -0.146, 0.0145, lid="fi_cod")
    f.gill(0.0445, 0.0, -0.098, 0.066, "fi_cod_dark")
    f.mouth([(-0.017, -0.022, -0.178), (-0.009, -0.021, -0.194), (0.0, -0.020, -0.200), (0.009, -0.021, -0.194), (0.017, -0.022, -0.178)])
    f.body.tube([(0, -0.032, -0.176), (0.001, -0.050, -0.182), (0.003, -0.064, -0.176)], 0.0026, "fi_cod_belly", seg=6)     # Bartfaden
    f.spots([(-0.05, 0.036, 0.040, 1.0), (-0.015, 0.024, 0.041, 0.8), (0.02, 0.034, 0.030, 0.9), (0.05, 0.018, 0.031, 0.7), (-0.028, 0.050, 0.030, 0.6), (0.085, 0.012, 0.024, 0.7)], 0.04, "fi_cod_dark")
    f.build()


def carp_diem():
    f = Fish("carp_diem", (0, 0.0, 0.15))
    f.hull([(-0.215, -0.016, 0.012, 0.012, 0.014), (-0.195, -0.010, 0.036, 0.030, 0.032), (-0.135, 0.004, 0.074, 0.060, 0.056), (-0.040, 0.008, 0.096, 0.080, 0.064),
            (0.060, 0.004, 0.066, 0.060, 0.044), (0.125, 0.0, 0.034, 0.032, 0.022), (0.160, 0.0, 0.024, 0.022, 0.013)], two_tone("fi_carp", "fi_carp_belly", -0.45, "fi_carp_dark"), seg=20)
    for row in range(5):                                                                                                       # Schuppen in Reihen
        for k in range(8 - abs(row - 2)):
            z = -0.090 + 0.026 * k + 0.013 * (row % 2)
            y = -0.036 + 0.026 * row
            t = (z + 0.04) / 0.19
            w = 0.0635 * math.sqrt(max(1 - (y / (0.098 * (1 - max(t, 0) * 0.62))) ** 2, 0.0)) * (1 - max(t, 0) ** 1.35 * 0.62)
            if w < 0.018:
                continue
            for s in (-1, 1):
                f.body.merge(ball(0.0135), "fi_carp_dark" if (k + row) % 5 == 0 else "fi_carp_scale", Matrix.Translation(Vector((s * (w - 0.0015), y, z))) @ Matrix.Diagonal(Vector((0.28, 0.95, 1.0, 1.0))))
    f.fin([(-0.075, 0.090), (-0.050, 0.138), (0.0, 0.128), (0.090, 0.088), (0.092, 0.044), (0.0, 0.070)], "fi_carp_fin", rays=[(-0.055 + k * 0.026, 0.08 - k * 0.006, -0.042 + k * 0.028, 0.128 - k * 0.009) for k in range(5)])
    f.fin([(0.050, -0.050), (0.068, -0.090), (0.105, -0.034)], "fi_carp_fin")
    f.side_fin((0.048, -0.036, -0.090), [(0, -0.014), (0.056, 0.004), (0.060, 0.034), (0.0, 0.020)], "fi_carp_fin", spread=0.8, sweep=-0.45)
    poly, rays = fan(0.152, 0.0, 0.080, 0.072, 0.072, 0.42)
    f.fin(poly, "fi_carp_fin", part=f.tail, rays=rays)
    f.eyes(0.048, 0.022, -0.158, 0.0150)
    f.gill(0.0585, 0.0, -0.106, 0.088, "fi_carp_dark")
    f.body.torus((0, -0.018, -0.214), 0.0125, 0.0050, "fi_carp_belly", "z", 16, 8)                                            # rundes Karpfenmaul
    f.body.cyl((0, -0.018, -0.215), 0.0095, 0.004, "fi_pupil", "z", seg=14, r=0.0)
    for s in (-1, 1):
        f.body.tube([(s * 0.014, -0.030, -0.206), (s * 0.026, -0.046, -0.212), (s * 0.030, -0.060, -0.204)], 0.0026, "fi_carp_dark", seg=6)
    f.build()


def stack_flounder():
    f = Fish("stack_flounder", (0, 0.0, 0.135))
    # Drei Scheiben übereinander, jede etwas kleiner: ein Stapel
    for k, (s, y, m) in enumerate(((1.0, 0.0, "fi_fl_belly"), (0.94, 0.008, "fi_fl"), (0.70, 0.016, "fi_fl_light"), (0.46, 0.023, "fi_fl"))):
        pts = []
        for i in range(28):
            a = math.tau * i / 28
            r = 0.128 + 0.030 * abs(math.cos(a)) if k else 0.132 + 0.030 * abs(math.cos(a))
            pts.append((r * s * math.sin(a) * 0.86, -r * s * math.cos(a) - 0.010))
        q = Model("tmp")
        q.merge(prism(pts, X, Z, Y, 0.0, 0.0115))
        f.body.merge(q.bm, m, Matrix.Translation(Vector((0, y - 0.012, 0))))
    for i in range(26):                                                                                                        # Flossensaum mit Strahlen
        a = math.tau * (i + 0.5) / 26
        if abs(math.cos(a)) > 0.90:
            continue
        r = 0.126 + 0.030 * abs(math.cos(a))
        c = Vector((r * math.sin(a) * 0.86, -0.004, -r * math.cos(a) - 0.010))
        d = Vector((math.sin(a), 0, -math.cos(a) + 0.35)).normalized()
        f.body.rod(c, c + d * 0.030, 0.0058, "fi_fl_dark", seg=6, r=0.002)
    for x, z, y, k in ((0.045, 0.02, 0.0135, 1.3), (-0.05, 0.045, 0.0125, 1.0), (0.02, 0.075, 0.0125, 0.9), (-0.075, -0.02, 0.0060, 1.1), (0.082, -0.03, 0.0060, 0.9), (-0.02, 0.105, 0.0060, 0.9), (0.070, 0.065, 0.0060, 0.8)):
        f.body.cyl((x, y, z), 0.0085 * k, 0.0030, "fi_fl_dark", "y", seg=12, r=0.0008)
    for x, z in ((-0.022, -0.085), (0.026, -0.070)):                                                                           # beide Augen oben
        f.body.cyl((x, 0.012, z), 0.0150, 0.020, "fi_fl", "y", seg=14, r=0.004)
        f.body.merge(ball(0.0125), "fi_eye", Matrix.Translation(Vector((x, 0.023, z))))
        f.body.merge(ball(0.0078), "fi_pupil", Matrix.Translation(Vector((x * 1.02, 0.0305, z - 0.004))))
        f.body.merge(ball(0.0022), "shine", Matrix.Translation(Vector((x + 0.003, 0.0375, z - 0.006))))
    f.mouth([(-0.030, 0.004, -0.150), (-0.010, 0.006, -0.168), (0.012, 0.004, -0.160)], r=0.0030)
    q = f.tail
    q.merge(prism(rounded([(-0.016, 0.130), (-0.052, 0.200), (0.0, 0.212), (0.052, 0.200), (0.016, 0.130)], 0.008, 3), X, Z, Y, -0.004, 0.006), "fi_fl_dark")
    for k in range(5):
        q.rod((0.005 * (k - 2), 0.006, 0.140), (0.021 * (k - 2), 0.006, 0.198), 0.0032, "fi_fl", seg=6, r=0.0)
    f.build()


def deprecated_boot():
    f = Fish("deprecated_boot")
    p = f.body
    outline = [(-0.140, 0.0), (0.105, 0.0), (0.108, 0.060), (0.092, 0.110), (0.100, 0.240), (-0.006, 0.246), (-0.012, 0.140), (-0.040, 0.100), (-0.110, 0.084), (-0.146, 0.050)]
    ob = tech.slab(outline, "fi_boot", Z, Y, X, -0.044, 0.044, 0.022, 5)
    tech.soften(ob, 0.018, 3)
    p.skin([ob])
    p.merge(prism(rounded([(-0.152, -0.022), (0.020, -0.022), (0.028, -0.014), (0.052, -0.014), (0.056, -0.026), (0.114, -0.026), (0.114, 0.004), (-0.152, 0.006)], 0.005, 2), Z, Y, X, -0.050, 0.050), "fi_boot_sole")
    for k in range(6):                                                                                                         # Profil der Sohle
        p.box((0, -0.0225, -0.130 + k * 0.026), (0.092, 0.006, 0.010), "fi_pupil", 0.001)
    p.torus((0, 0.242, 0.046), 0.046, 0.0085, "fi_boot_dark", "y", 24, 8)                                                     # Rand des Schafts
    p.cyl((0, 0.2440, 0.046), 0.040, 0.004, "fi_pupil", "y", seg=22, r=0.0)
    p.merge(prism(rounded([(-0.004, 0.100), (0.014, 0.150), (0.016, 0.246), (-0.004, 0.262), (-0.014, 0.150), (-0.036, 0.108)], 0.006, 3), Z, Y, X, -0.024, 0.024), "fi_boot_dark")
    for k in range(4):                                                                                                         # Ösen und Schnürsenkel
        y, z = 0.128 + k * 0.030, -0.010 + k * 0.004
        for s in (-1, 1):
            p.cyl((s * 0.034, y, z + 0.006), 0.0055, 0.006, "fi_boot_brass", "x", seg=10, r=0.001)
        p.rod((-0.032, y, z - 0.004), (0.032, y + (0.020 if k < 3 else 0.0), z - 0.004), 0.0030, "fi_boot_lace", seg=6, r=0.0)
    p.tube([(0.030, 0.216, -0.002), (0.046, 0.200, -0.008), (0.047, 0.160, -0.002), (0.046, 0.120, -0.008)], 0.0028, "fi_boot_lace", seg=6)
    p.box((0.0445, 0.050, -0.070), (0.004, 0.034, 0.044), "fi_boot_patch", 0.0015, rot=(0.15, 0, 0))                           # Flicken mit Nähten
    for k in range(4):
        p.box((0.0470, 0.036 + (k % 2) * 0.028, -0.082 + (k // 2) * 0.024), (0.002, 0.008, 0.0025), "fi_boot_lace", 0.0, rot=(0.15, 0, 0))
    for s, z, h in ((-1, 0.060, 0.090), (1, 0.078, 0.060), (-1, -0.020, 0.050)):                                               # Algen
        p.tube([(s * 0.040, 0.235 - 0.02 * abs(z), z), (s * 0.050, 0.200, z + 0.004), (s * 0.047, 0.200 - h * 0.6, z - 0.006), (s * 0.052, 0.200 - h, z + 0.003)], 0.0048, "boat_algae", seg=6, flat=0.5)
    p.merge(ball(0.011), "fi_eye", Matrix.Translation(Vector((-0.046, 0.030, 0.070))) @ Matrix.Diagonal(Vector((0.5, 1, 1, 1))))   # eine Seepocke, die mitfährt
    p.cyl((-0.0515, 0.030, 0.070), 0.0045, 0.003, "fi_pupil", "x", seg=10, r=0.0)
    f.build()


# --- Uncommon -----------------------------------------------------------------------------------

def long_tail_trout():
    f = Fish("long_tail_trout", (0, 0.002, 0.070))
    f.hull([(-0.270, -0.008, 0.010, 0.010, 0.009), (-0.245, -0.004, 0.028, 0.024, 0.022), (-0.190, 0.0, 0.044, 0.040, 0.034), (-0.110, 0.002, 0.048, 0.048, 0.037),
            (-0.020, 0.002, 0.036, 0.034, 0.027), (0.045, 0.002, 0.022, 0.020, 0.016), (0.080, 0.002, 0.015, 0.014, 0.009)], two_tone("fi_trout", "fi_trout_belly", -0.42, "fi_trout_dark", "fi_trout_pink", (-0.20, 0.20)))
    f.fin([(-0.125, 0.044), (-0.105, 0.080), (-0.085, 0.078), (-0.050, 0.038)], "fi_trout_dark", rays=[(-0.11 + k * 0.014, 0.044, -0.100 + k * 0.012, 0.073 - k * 0.006) for k in range(3)])
    f.fin([(0.005, 0.030), (0.014, 0.046), (0.030, 0.024)], "fi_trout_pink")                                                  # Fettflosse
    f.fin([(-0.020, -0.030), (-0.004, -0.058), (0.030, -0.020)], "fi_trout_dark")
    f.side_fin((0.027, -0.020, -0.175), [(0, -0.010), (0.038, 0.004), (0.042, 0.026), (0.0, 0.014)], "fi_trout_dark", spread=0.8, sweep=-0.5)
    q = f.tail                                                                                                                 # der lange Schwanz, um den es geht
    f.hull([(0.070, 0.002, 0.016, 0.015, 0.0105), (0.130, 0.003, 0.012, 0.011, 0.0075), (0.200, 0.006, 0.010, 0.009, 0.0055)], lambda t, h, z, s: "fi_trout_pink" if abs(h) < 0.3 else "fi_trout", seg=12, part=q)
    poly, rays = fan(0.190, 0.006, 0.095, 0.060, 0.056, 0.55, 5)
    f.fin(poly, "fi_trout_dark", part=q, rays=rays)
    f.spots([(-0.15 + 0.028 * k, 0.030 - 0.0022 * k * (k % 3), 0.0255 - 0.0014 * k, 0.62 + 0.16 * (k % 2)) for k in range(7)] + [(-0.135 + 0.03 * k, 0.038 - 0.003 * k, 0.018 - 0.001 * k, 0.5) for k in range(4)], 0, "fi_trout_dark")
    f.eyes(0.028, 0.012, -0.218, 0.0125)
    f.gill(0.0355, 0.0, -0.176, 0.052, "fi_trout_dark")
    f.mouth([(-0.015, -0.014, -0.244), (-0.007, -0.012, -0.264), (0.0, -0.011, -0.270), (0.007, -0.012, -0.264), (0.015, -0.014, -0.244)])
    f.build()


def spam_salmon():
    f = Fish("spam_salmon", (0, 0.0, 0.185))
    f.hull([(-0.272, 0.004, 0.012, 0.010, 0.010), (-0.240, 0.0, 0.034, 0.026, 0.024), (-0.180, 0.002, 0.060, 0.050, 0.044), (-0.080, 0.006, 0.076, 0.066, 0.052),
            (0.030, 0.004, 0.060, 0.054, 0.041), (0.130, 0.0, 0.030, 0.028, 0.021), (0.195, 0.0, 0.021, 0.020, 0.012)], two_tone("fi_salmon", "fi_salmon_belly", -0.36, "fi_salmon_dark"), seg=20)
    f.body.tube([(0, -0.018, -0.226), (0, -0.021, -0.256), (0, -0.014, -0.279), (0, 0.002, -0.286)], 0.0075, "fi_salmon_belly", seg=10)       # Laichhaken am Unterkiefer
    f.mouth([(-0.022, -0.012, -0.236), (-0.012, -0.008, -0.264), (0.0, -0.006, -0.276), (0.012, -0.008, -0.264), (0.022, -0.012, -0.236)], r=0.0028)
    f.fin([(-0.095, 0.072), (-0.070, 0.120), (-0.040, 0.112), (0.010, 0.056)], "fi_salmon_dark", rays=[(-0.075 + k * 0.018, 0.072, -0.064 + k * 0.018, 0.110 - k * 0.010) for k in range(4)])
    f.fin([(0.080, 0.042), (0.094, 0.062), (0.114, 0.032)], "fi_salmon_dark")
    f.fin([(0.050, -0.046), (0.070, -0.080), (0.110, -0.030)], "fi_salmon_dark")
    f.side_fin((0.040, -0.028, -0.150), [(0, -0.012), (0.050, 0.004), (0.054, 0.032), (0.0, 0.018)], "fi_salmon_dark", spread=0.8, sweep=-0.5)
    poly, rays = fan(0.188, 0.0, 0.088, 0.070, 0.070, 0.36)
    f.fin(poly, "fi_salmon_dark", part=f.tail, rays=rays)
    f.spots([(-0.10 + 0.034 * k, 0.050 - 0.004 * k, 0.036 - 0.0025 * k, 0.8) for k in range(6)], 0, "fi_salmon_dark")
    f.eyes(0.034, 0.018, -0.206, 0.0140)
    f.gill(0.0465, 0.0, -0.156, 0.072, "fi_salmon_dark")
    c = Vector((0.026, 0.074, -0.135))                                                                                          # eine ungelesene Nachricht
    f.body.merge(ball(0.021), "fi_badge", Matrix.Translation(c))
    for s in (-1, 1):
        f.body.box(c + Vector((s * 0.0198, 0.0, 0.0)), (0.0040, 0.020, 0.0050), "shine", 0.0010)
        f.body.box(c + Vector((s * 0.0198, 0.0065, -0.0035 * s)), (0.0040, 0.0050, 0.0080), "shine", 0.0010, rot=(0.7 * s, 0, 0))
    f.build()


def ping_perch():
    f = Fish("ping_perch", (0, 0.0, 0.110))
    def paint(t, h, z, s):
        if h < -0.5:
            return "fi_perch_belly"
        return "fi_perch_dark" if 0.22 < t < 0.92 and (t * 9.0) % 1.5 < 0.52 and h > -0.35 else "fi_perch"
    f.hull([(-0.165, -0.010, 0.010, 0.010, 0.010), (-0.145, -0.006, 0.032, 0.026, 0.024), (-0.095, 0.002, 0.066, 0.048, 0.040), (-0.030, 0.006, 0.074, 0.062, 0.043),
            (0.045, 0.002, 0.048, 0.044, 0.030), (0.095, 0.0, 0.026, 0.024, 0.016), (0.120, 0.0, 0.018, 0.017, 0.010)], paint, seg=20, steps=5)
    n = 7                                                                                                                       # Stachelkamm
    f.fin([(-0.080, 0.062)] + [(-0.076 + k * 0.016 + (0.008 if j else 0), 0.118 - abs(k - 2) * 0.007 - (0.016 if j else 0)) for k in range(n) for j in (0, 1)] + [(0.042, 0.040), (0.0, 0.050)], "fi_perch_fin", r=0.0015,
          rays=[(-0.074 + k * 0.016, 0.064 - k * 0.002, -0.076 + k * 0.016, 0.112 - abs(k - 2) * 0.007) for k in range(n)], ray_mat="fi_perch_dark")
    f.fin([(0.020, -0.046), (0.034, -0.080), (0.068, -0.030)], "fi_perch_fin")
    f.side_fin((0.034, -0.022, -0.070), [(0, -0.010), (0.040, 0.004), (0.044, 0.026), (0.0, 0.014)], "fi_perch_fin", spread=0.7, sweep=-0.4)
    poly, rays = fan(0.112, 0.0, 0.062, 0.052, 0.052, 0.34)
    f.fin(poly, "fi_perch_fin", part=f.tail, rays=rays)
    f.eyes(0.036, 0.020, -0.112, 0.0165)
    f.gill(0.0405, -0.002, -0.070, 0.060, "fi_perch_dark")
    f.mouth([(-0.018, -0.022, -0.144), (-0.008, -0.018, -0.162), (0.0, -0.017, -0.166), (0.008, -0.018, -0.162), (0.018, -0.022, -0.144)])
    f.body.tube([(0, 0.052, -0.110), (0, 0.092, -0.122), (0, 0.112, -0.116)], 0.0030, "fi_perch_dark", seg=6)                   # Antenne, sendet Pings
    f.body.merge(ball(0.0095), "fi_ping", Matrix.Translation(Vector((0, 0.117, -0.114))))
    f.build()


def rubber_duck():
    f = Fish("rubber_duck")
    f.hull([(-0.108, 0.012, 0.010, 0.012, 0.016), (-0.095, 0.004, 0.040, 0.040, 0.058), (-0.050, 0.0, 0.060, 0.058, 0.086), (0.010, 0.0, 0.056, 0.060, 0.092), (0.065, 0.010, 0.046, 0.050, 0.066),
            (0.098, 0.040, 0.030, 0.030, 0.032), (0.122, 0.066, 0.008, 0.012, 0.012)], lambda t, h, z, s: "fi_duck", seg=22, steps=5)
    head = Vector((0, 0.100, -0.056))
    f.body.merge(ball(0.058), "fi_duck", Matrix.Translation(head) @ Matrix.Diagonal(Vector((0.98, 0.96, 1.0, 1.0))))
    f.body.merge(ball(0.034), "fi_duck_bill", Matrix.Translation(head + Vector((0, -0.010, -0.058))) @ Matrix.Diagonal(Vector((0.95, 0.26, 0.86, 1.0))))
    f.body.merge(ball(0.030), "fi_duck_bill", Matrix.Translation(head + Vector((0, -0.021, -0.050))) @ Matrix.Diagonal(Vector((0.86, 0.26, 0.80, 1.0))))
    for s in (-1, 1):
        f.body.merge(ball(0.0125), "fi_eye", Matrix.Translation(head + Vector((s * 0.0275, 0.016, -0.0385))))
        f.body.merge(ball(0.0085), "fi_pupil", Matrix.Translation(head + Vector((s * 0.0310, 0.018, -0.0450))))
        f.body.merge(ball(0.0026), "shine", Matrix.Translation(head + Vector((s * 0.0305, 0.0225, -0.0525))))
        q = Model("tmp")                                                                                                         # Flügel
        q.merge(ball(0.050), None, Matrix.Diagonal(Vector((0.26, 0.62, 1.0, 1.0))))
        f.body.merge(q.bm, "fi_duck_wing", Matrix.Translation(Vector((s * 0.084, 0.018, 0.026))) @ Matrix.Rotation(-0.35, 4, "X"))
    f.body.tube([(0, 0.156, -0.052), (0.006, 0.170, -0.046), (0.002, 0.176, -0.034)], 0.0055, "fi_duck", seg=8)                    # Haarlocke
    f.build()


# --- Rare ---------------------------------------------------------------------------------------

def zero_day_eel():
    f = Fish("zero_day_eel", (0, 0.0, 0.20))
    p = f.body
    def sway(z):
        return 0.020 * math.sin(z * 11.0)
    rows = [(-0.400, 0.010, 0.010, 0.008, 0.012), (-0.380, 0.010, 0.026, 0.022, 0.022), (-0.330, 0.006, 0.036, 0.034, 0.030), (-0.240, 0.0, 0.034, 0.034, 0.028), (-0.10, 0.0, 0.032, 0.032, 0.026), (0.06, 0.0, 0.028, 0.028, 0.022), (0.205, 0.0, 0.020, 0.020, 0.016)]
    f.hull(rows, lambda t, h, z, s: "fi_eel_belly" if h < -0.55 else "fi_eel_glow" if 0.02 < h < 0.36 and t > 0.17 and int(t * 36.0) % 3 != 0 else "fi_eel", seg=18, steps=6)
    f.hull([(0.200, 0.0, 0.020, 0.020, 0.016), (0.300, 0.0, 0.014, 0.014, 0.010), (0.396, 0.0, 0.003, 0.003, 0.003)], lambda t, h, z, s: "fi_eel_glow" if 0.02 < h < 0.36 and int(t * 10.0) % 3 != 0 else "fi_eel", seg=18, steps=5, part=f.tail)
    f.fin([(-0.250, 0.026), (-0.210, 0.052), (0.0, 0.050), (0.200, 0.036), (0.200, 0.012), (0.0, 0.022)], "fi_eel_fin", thick=0.005)
    f.fin([(0.200, 0.036), (0.330, 0.028), (0.402, 0.000), (0.330, -0.026), (0.200, -0.034), (0.200, 0.0)], "fi_eel_fin", thick=0.005, part=f.tail)
    f.fin([(-0.060, -0.022), (0.0, -0.046), (0.200, -0.034), (0.200, -0.010)], "fi_eel_fin", thick=0.005)
    f.side_fin((0.024, -0.006, -0.290), [(0, -0.008), (0.026, 0.004), (0.028, 0.020), (0.0, 0.012)], "fi_eel_fin", spread=0.6, sweep=-0.5)
    f.eyes(0.023, 0.026, -0.368, 0.0095, "fi_eel_glow")
    f.mouth([(-0.022, 0.000, -0.356), (-0.014, 0.004, -0.388), (0.0, 0.006, -0.402), (0.014, 0.004, -0.388), (0.022, 0.000, -0.356)], r=0.0024)
    for k in range(5):                                                                                                            # Zähnchen
        a = (k - 2) * 0.42
        p.cyl((0.0145 * math.sin(a), 0.0005, -0.3885 - 0.010 * math.cos(a)), 0.0018, 0.008, "fi_eye", "y", r2=0.0002, seg=6, r=0.0, rot=(math.pi, 0, 0))
    for part in (f.body, f.tail):                                                                                                 # der ganze Kerl schlängelt sich
        for v in part.bm.verts:
            v.co.x += sway(v.co.z)
    f.tail.xf = Matrix.Translation(Vector((sway(0.20), 0, 0.20)))
    f.build()


def phishing_pike():
    f = Fish("phishing_pike", (0, 0.0, 0.300))
    f.hull([(-0.420, -0.004, 0.008, 0.008, 0.020), (-0.390, -0.002, 0.014, 0.014, 0.026), (-0.330, 0.0, 0.022, 0.024, 0.030), (-0.270, 0.004, 0.044, 0.042, 0.040), (-0.180, 0.004, 0.056, 0.054, 0.046),
            (0.0, 0.004, 0.058, 0.056, 0.047), (0.160, 0.002, 0.046, 0.044, 0.036), (0.260, 0.0, 0.026, 0.026, 0.018), (0.310, 0.0, 0.020, 0.020, 0.012)], two_tone("fi_pike", "fi_pike_belly", -0.40), seg=20)
    f.fin([(0.130, 0.044), (0.160, 0.092), (0.200, 0.088), (0.240, 0.030)], "fi_pike_fin", rays=[(0.152 + k * 0.018, 0.044 - k * 0.004, 0.166 + k * 0.014, 0.084 - k * 0.006) for k in range(4)])
    f.fin([(0.140, -0.042), (0.172, -0.088), (0.206, -0.082), (0.240, -0.028)], "fi_pike_fin", rays=[(0.160 + k * 0.018, -0.042 + k * 0.004, 0.176 + k * 0.012, -0.080 + k * 0.006) for k in range(3)])
    f.side_fin((0.036, -0.030, -0.215), [(0, -0.010), (0.044, 0.006), (0.048, 0.030), (0.0, 0.016)], "fi_pike_fin", spread=0.8, sweep=-0.5)
    f.side_fin((0.030, -0.042, 0.030), [(0, -0.010), (0.036, 0.006), (0.040, 0.026), (0.0, 0.014)], "fi_pike_fin", spread=1.0, sweep=-0.5)
    poly, rays = fan(0.302, 0.0, 0.100, 0.070, 0.070, 0.42)
    f.fin(poly, "fi_pike_fin", part=f.tail, rays=rays)
    f.spots([(-0.17 + 0.044 * k, 0.026 * (1 if k % 2 else -0.15) + 0.006, 0.0425 - 0.0008 * k * k * 0.2, 1.0 - 0.05 * k) for k in range(9)], 0, "fi_pike_spot", 0.0085)
    f.eyes(0.034, 0.030, -0.292, 0.0135, look=(-0.3, 0.1), lid="fi_pike")
    f.gill(0.0430, 0.0, -0.228, 0.074, "fi_pike_spot")
    f.mouth([(-0.030, -0.010, -0.300), (-0.030, -0.004, -0.360), (-0.021, -0.002, -0.408), (0.0, -0.001, -0.424), (0.021, -0.002, -0.408), (0.030, -0.004, -0.360), (0.030, -0.010, -0.300)], r=0.0028)
    for k in range(7):
        for s in (-1, 1):
            f.body.cyl((s * (0.0292 - 0.0008 * max(k - 3, 0) ** 1.6), -0.0095 + 0.001 * k, -0.312 - k * 0.0155), 0.0024, 0.010, "fi_eye", "y", r2=0.0003, seg=6, r=0.0, rot=(math.pi, 0, 0))
    c = Vector((0.018, -0.052, -0.392))                                                                                          # der Köder: eine Mahnung am Haken
    f.body.tube([(0.012, -0.006, -0.396), (0.016, -0.018, -0.394), c + Vector((0, 0.018, 0))], 0.0012, "silver", seg=5)
    f.body.box(c, (0.0070, 0.036, 0.052), "white", 0.0016, rot=(0.12, 0, 0))
    for s in (-1, 1):
        f.body.rod(c + Vector((s * 0.0042, 0.016, -0.024)), c + Vector((s * 0.0042, -0.002, 0.0)), 0.0011, "fi_pupil", seg=5, r=0.0)
        f.body.rod(c + Vector((s * 0.0042, 0.016, 0.022)), c + Vector((s * 0.0042, -0.002, 0.0)), 0.0011, "fi_pupil", seg=5, r=0.0)
        f.body.cyl(c + Vector((s * 0.0040, -0.003, 0.0)), 0.0045, 0.0018, "fi_badge", "x", seg=12, r=0.0)
    f.build()


def ransom_ray():
    f = Fish("ransom_ray", (0, 0.0, 0.130))
    bm = bmesh.new()                                                                                                             # Flügel: Fläche mit Wölbung, zum Rand dünn
    nu, nv = 24, 14
    top, low = {}, {}
    def edge(u):
        a = abs(u)
        front = -0.300 + 0.225 * a ** 1.5
        back = 0.150 - 0.150 * a ** 1.2 - 0.03 * math.sin(a * math.pi)
        return front, back
    for i in range(nu + 1):
        u = -1 + 2 * i / nu
        front, back = edge(u)
        for j in range(nv + 1):
            v = j / nv
            z = front + (back - front) * v
            body = math.exp(-(u / 0.30) ** 2) * math.sin(math.pi * min(v * 0.94 + 0.03, 1.0)) ** 0.7
            wing = (1 - abs(u)) ** 0.6 * math.sin(math.pi * v) ** 0.6
            lift = 0.060 * abs(u) ** 2.2
            y = 0.052 * body + 0.012 * wing + lift
            top[i, j] = bm.verts.new((u * 0.360, y + 0.0025, z))
            low[i, j] = bm.verts.new((u * 0.360, lift - 0.022 * body - 0.005 * wing - 0.0025, z))
    def face(vs, m):
        bm.faces.new(vs).material_index = MATS.index(m)
    for i in range(nu):
        for j in range(nv):
            u = abs(-1 + 2 * (i + 0.5) / nu)
            face((top[i, j], top[i, j + 1], top[i + 1, j + 1], top[i + 1, j]), "fi_ray_edge" if u > 0.86 or j == 0 else "fi_ray")
            face((low[i, j], low[i + 1, j], low[i + 1, j + 1], low[i, j + 1]), "fi_ray_belly")
    for j in range(nv):
        face((top[0, j], low[0, j], low[0, j + 1], top[0, j + 1]), "fi_ray_edge")
        face((top[nu, j], top[nu, j + 1], low[nu, j + 1], low[nu, j]), "fi_ray_edge")
    for i in range(nu):
        face((top[i, 0], top[i + 1, 0], low[i + 1, 0], low[i, 0]), "fi_ray_edge")
        face((top[i, nv], low[i, nv], low[i + 1, nv], top[i + 1, nv]), "fi_ray_edge")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    f.body.merge(bm)
    for s in (-1, 1):
        f.body.merge(ball(0.021), "fi_ray", Matrix.Translation(Vector((s * 0.052, 0.034, -0.212))))
        f.body.merge(ball(0.0150), "fi_eye", Matrix.Translation(Vector((s * 0.0575, 0.043, -0.222))))
        f.body.merge(ball(0.0090), "fi_pupil", Matrix.Translation(Vector((s * 0.0605, 0.048, -0.2310))))
        f.body.merge(ball(0.0026), "shine", Matrix.Translation(Vector((s * 0.0610, 0.0545, -0.2365))))
        f.body.tube([(s * 0.030, -0.004, -0.296), (s * 0.052, 0.002, -0.330), (s * 0.044, 0.004, -0.352)], 0.0085, "fi_ray_edge", seg=8, flat=0.6)      # Kopfflossen
        for k in range(4):                                                                                                       # Warndreiecke werden zu Tupfen
            f.body.merge(ball(0.0095 - 0.001 * k), "fi_ray_spot", Matrix.Translation(Vector((s * (0.135 + 0.040 * k), 0.0120 + 0.0085 * k ** 1.25, -0.060 + 0.022 * (k % 2)))) @ Matrix.Diagonal(Vector((1.1, 0.3, 1.0, 1.0))))
    c = Vector((0, 0.058, -0.075))                                                                                               # das Vorhängeschloss auf dem Rücken
    f.body.box(c, (0.070, 0.022, 0.056), "fi_lock", 0.008)
    f.body.tube([c + Vector((-0.021, 0.0, -0.026)), c + Vector((-0.021, 0.0, -0.050)), c + Vector((-0.013, 0.0, -0.064)), c + Vector((0.013, 0.0, -0.064)), c + Vector((0.021, 0.0, -0.050)), c + Vector((0.021, 0.0, -0.026))], 0.0060, "silver", seg=8)
    f.body.cyl(c + Vector((0, 0.0112, -0.006)), 0.0080, 0.002, "fi_pupil", "y", seg=14, r=0.0)
    f.body.box(c + Vector((0, 0.0112, 0.009)), (0.0060, 0.002, 0.020), "fi_pupil", 0.0)
    q = f.tail
    q.tube([(0, 0.004, 0.118), (0, 0.008, 0.200), (0.004, 0.014, 0.300), (0.0, 0.020, 0.400)], 0.0075, "fi_ray_edge", seg=8)
    f.hull([(0.392, 0.020, 0.0075, 0.0075, 0.0075), (0.420, 0.022, 0.013, 0.013, 0.013), (0.446, 0.022, 0.003, 0.003, 0.003)], lambda t, h, z, s: "fi_badge", seg=12, part=q)          # Stachel mit Warnlicht
    f.build()


# --- Epic ---------------------------------------------------------------------------------------

def quantum_koi():
    f = Fish("quantum_koi", (0, 0.0, 0.170))
    def paint(t, h, z, s):
        if t < 0.04:
            return "fi_koi_red"
        if abs(s) < 0.12 and h > 0 and t > 0.10:
            return "fi_koi_glow"                                                                                                 # Naht zwischen beiden Zuständen
        if s > 0:
            return "fi_koi_red" if (0.10 < t < 0.34 or 0.46 < t < 0.70 or t > 0.84) and h > -0.45 else "fi_koi"
        return "fi_koi_ink" if (0.18 < t < 0.42 or 0.56 < t < 0.80) and h > -0.45 else "fi_koi"
    f.hull([(-0.285, -0.014, 0.014, 0.014, 0.016), (-0.262, -0.010, 0.042, 0.034, 0.038), (-0.195, 0.004, 0.080, 0.064, 0.062), (-0.080, 0.008, 0.096, 0.080, 0.070),
            (0.050, 0.004, 0.070, 0.062, 0.050), (0.140, 0.0, 0.036, 0.034, 0.025), (0.182, 0.0, 0.026, 0.025, 0.015)], paint, seg=22, steps=6)
    f.fin([(-0.120, 0.094), (-0.090, 0.150), (-0.030, 0.146), (0.060, 0.104), (0.080, 0.050), (0.0, 0.080)], "fi_koi_fin", rays=[(-0.10 + k * 0.030, 0.090 - k * 0.006, -0.082 + k * 0.030, 0.142 - k * 0.008) for k in range(5)], ray_mat="fi_koi_glow")
    f.fin([(0.060, -0.054), (0.090, -0.108), (0.130, -0.036)], "fi_koi_fin")
    f.side_fin((0.054, -0.036, -0.150), [(0, -0.016), (0.062, 0.000), (0.086, 0.046), (0.040, 0.050), (0.0, 0.024)], "fi_koi_fin", spread=0.65, sweep=-0.35)
    poly, rays = fan(0.172, 0.0, 0.130, 0.098, 0.098, 0.55, 7)
    f.fin(poly, "fi_koi_fin", part=f.tail, rays=rays, ray_mat="fi_koi_glow")
    f.eyes(0.054, 0.022, -0.222, 0.0155)
    f.gill(0.0655, 0.0, -0.160, 0.092, "fi_koi_glow")
    f.body.torus((0, -0.016, -0.286), 0.0135, 0.0050, "fi_koi", "z", 16, 8)
    f.body.cyl((0, -0.016, -0.287), 0.0100, 0.004, "fi_pupil", "z", seg=14, r=0.0)
    for s in (-1, 1):
        f.body.tube([(s * 0.016, -0.030, -0.276), (s * 0.034, -0.050, -0.290), (s * 0.048, -0.066, -0.280), (s * 0.054, -0.078, -0.262)], 0.0030, "fi_koi_glow", seg=6)
    f.body.tube([(0.078 * math.cos(a), 0.006 + 0.104 * math.sin(a), -0.040 + 0.030 * math.cos(a)) for a in [math.tau * k / 40 for k in range(41)]], 0.0026, "fi_koi_glow", seg=6)      # Umlaufbahn
    for a in (0.4, 2.5, 4.6):
        f.body.merge(ball(0.0085), "fi_koi_glow", Matrix.Translation(Vector((0.078 * math.cos(a), 0.006 + 0.104 * math.sin(a), -0.040 + 0.030 * math.cos(a)))))
    f.build()


def password_swordfish():
    f = Fish("password_swordfish", (0, 0.0, 0.520))
    f.hull([(-0.300, 0.004, 0.026, 0.026, 0.026), (-0.250, 0.004, 0.060, 0.056, 0.052), (-0.150, 0.006, 0.100, 0.092, 0.080), (0.020, 0.006, 0.108, 0.104, 0.086),
            (0.240, 0.002, 0.078, 0.076, 0.060), (0.430, 0.0, 0.038, 0.038, 0.028), (0.540, 0.0, 0.022, 0.022, 0.018)], two_tone("fi_sword", "fi_sword_belly", -0.30), seg=24, steps=5)
    f.hull([(-0.790, 0.010, 0.002, 0.002, 0.004), (-0.600, 0.008, 0.008, 0.008, 0.014), (-0.400, 0.006, 0.014, 0.014, 0.024), (-0.290, 0.004, 0.028, 0.026, 0.030)], lambda t, h, z, s: "fi_blade" if t < 0.86 else "fi_sword", seg=14, steps=4)
    f.fin([(-0.150, 0.090), (-0.120, 0.240), (-0.095, 0.262), (-0.070, 0.230), (-0.020, 0.130), (0.060, 0.098)], "fi_sword_dark", thick=0.010, r=0.010, rays=[(-0.125 + k * 0.026, 0.098, -0.106 + k * 0.022, 0.236 - k * 0.036) for k in range(4)])
    f.fin([(0.330, 0.050), (0.352, 0.082), (0.384, 0.040)], "fi_sword_dark", thick=0.008)
    f.fin([(0.220, -0.066), (0.262, -0.140), (0.330, -0.052)], "fi_sword_dark", thick=0.009)
    f.side_fin((0.066, -0.052, -0.120), [(0, -0.024), (0.120, 0.030), (0.128, 0.056), (0.0, 0.036)], "fi_sword_dark", thick=0.009, spread=0.85, sweep=-0.4)
    for s in (-1, 1):                                                                                                             # Kielkanten am Schwanzstiel
        f.body.box((s * 0.028, 0.0, 0.455), (0.022, 0.008, 0.110), "fi_sword_dark", 0.003)
    poly, rays = fan(0.520, 0.0, 0.200, 0.190, 0.180, 0.72, 5)
    f.fin(poly, "fi_sword_dark", thick=0.012, r=0.010, part=f.tail)
    f.eyes(0.062, 0.028, -0.238, 0.0240, look=(-0.15, 0.0))
    f.gill(0.0790, 0.0, -0.140, 0.130, "fi_sword_dark", 0.020, 0.0036)
    f.mouth([(-0.044, -0.030, -0.262), (-0.026, -0.024, -0.300), (0.0, -0.022, -0.312), (0.026, -0.024, -0.300), (0.044, -0.030, -0.262)], r=0.0034)
    for k in range(8):                                                                                                             # ••••••••
        z = -0.060 + 0.050 * k
        w = 0.0865 if z < 0.06 else 0.0865 - (z - 0.06) * 0.145
        for s in (-1, 1):
            f.body.merge(ball(0.0135), "fi_eye", Matrix.Translation(Vector((s * w, 0.020, z))) @ Matrix.Diagonal(Vector((0.36, 1, 1, 1))))
    f.build()


# --- Legendary ----------------------------------------------------------------------------------

def flukes(f, z, y, span, length, mat):
    """Waagerechte Schwanzfluke mit Kerbe."""
    pts = [(0.018, 0.0), (span * 0.40, length * 0.40), (span, length * 0.62), (span * 0.92, length * 0.86), (span * 0.42, length * 0.92), (0.0, length * 0.72)]
    poly = [(a, z + b) for a, b in pts] + [(-a, z + b) for a, b in reversed(pts[:-1])]
    ob = lib.to_object(prism(rounded(poly, 0.012, 3), X, Z, Y, y - 0.012, y + 0.012), mat)
    tech.soften(ob, 0.007, 2)
    f.tail.skin([ob])


def the_whale():
    f = Fish("the_whale", (0, 0.010, 0.400))
    def paint(t, h, z, s):
        if h < -0.22 and t < 0.74:
            return "fi_whale_groove" if t < 0.50 and int((s + 1.0) * 5.5) % 2 == 0 and h < -0.4 else "fi_whale_belly"
        return "fi_whale"
    f.hull([(-0.560, -0.010, 0.040, 0.050, 0.070), (-0.530, -0.004, 0.110, 0.110, 0.150), (-0.420, 0.004, 0.180, 0.170, 0.212), (-0.220, 0.008, 0.206, 0.196, 0.232), (0.0, 0.006, 0.180, 0.166, 0.196),
            (0.220, 0.004, 0.106, 0.096, 0.110), (0.360, 0.008, 0.052, 0.048, 0.056), (0.420, 0.010, 0.036, 0.034, 0.040)], paint, seg=30, steps=5)
    f.mouth([(s * a, b, c) for s, a, b, c in ((-1, 0.210, -0.052, -0.400), (-1, 0.176, -0.054, -0.486), (-1, 0.110, -0.050, -0.548), (1, 0.0, -0.048, -0.572), (1, 0.110, -0.050, -0.548), (1, 0.176, -0.054, -0.486), (1, 0.210, -0.052, -0.400))], "fi_whale_dark", 0.0070)
    f.eyes(0.208, 0.020, -0.392, 0.0230, look=(-0.35, 0.0), lid="fi_whale")
    f.side_fin((0.196, -0.090, -0.270), [(0, -0.050), (0.090, -0.010), (0.150, 0.100), (0.120, 0.124), (0.0, 0.060)], "fi_whale_dark", thick=0.020, spread=0.85, sweep=-0.25, r=0.012)
    f.fin([(0.100, 0.140), (0.150, 0.196), (0.186, 0.190), (0.200, 0.110)], "fi_whale_dark", thick=0.018, r=0.010)
    f.hull([(0.392, 0.010, 0.042, 0.040, 0.046), (0.470, 0.014, 0.030, 0.028, 0.034), (0.520, 0.016, 0.018, 0.016, 0.040)], lambda t, h, z, s: "fi_whale", seg=18, steps=3, part=f.tail)
    flukes(f, 0.490, 0.016, 0.240, 0.230, "fi_whale_dark")
    f.body.torus((0, 0.212, -0.250), 0.020, 0.0080, "fi_whale_dark", "y", 18, 8)                                                   # Blasloch
    c = Vector((0, 0.196, -0.400))                                                                                                  # die Krone sitzt schief, das stört hier niemanden
    with f.body.placed(Matrix.Translation(c) @ Matrix.Rotation(-0.30, 4, "X") @ Matrix.Rotation(0.16, 4, "Z")) as q:
        q.turned([(0.0, 0.050), (0.0, 0.062), (0.016, 0.064), (0.022, 0.062), (0.022, 0.052)], "fi_gold", (0, 0, 0), "y", 28)
        for k in range(7):
            a = math.tau * k / 7
            q.cyl((0.057 * math.cos(a), 0.040, 0.057 * math.sin(a)), 0.0150, 0.044, "fi_gold", "y", r2=0.0025, seg=10, r=0.0)
            q.merge(ball(0.0075), "fi_gold", Matrix.Translation(Vector((0.058 * math.cos(a), 0.065, 0.058 * math.sin(a)))))
            q.merge(ball(0.0066), ("fi_badge", "fi_ping", "fi_koi_glow")[k % 3], Matrix.Translation(Vector((0.0635 * math.cos(a + 0.45), 0.011, 0.0635 * math.sin(a + 0.45)))))
    for k in range(6):                                                                                                              # Seepocken am Kinn
        a = -1.25 + 0.5 * k
        f.body.cyl((0.128 * math.sin(a), -0.110 + 0.016 * (k % 2), -0.470 - 0.050 * math.cos(a)), 0.0110, 0.012, "fi_whale_belly", "z", r2=0.006, seg=10, r=0.001)
    f.build({"tail_axis": "x"})


def the_unicorn():
    f = Fish("the_unicorn", (0, 0.004, 0.360))
    f.hull([(-0.330, -0.006, 0.026, 0.036, 0.044), (-0.305, -0.002, 0.088, 0.084, 0.096), (-0.230, 0.004, 0.138, 0.120, 0.138), (-0.080, 0.006, 0.150, 0.138, 0.152), (0.090, 0.004, 0.122, 0.112, 0.120),
            (0.260, 0.002, 0.066, 0.062, 0.066), (0.380, 0.004, 0.034, 0.032, 0.034)], two_tone("fi_uni", "fi_uni_belly", -0.38), seg=28, steps=5)
    f.hull([(0.350, 0.004, 0.038, 0.036, 0.040), (0.430, 0.006, 0.024, 0.022, 0.028), (0.470, 0.008, 0.014, 0.012, 0.034)], lambda t, h, z, s: "fi_uni", seg=18, steps=3, part=f.tail)
    flukes(f, 0.440, 0.008, 0.200, 0.180, "fi_uni_dark")
    a0, a1 = Vector((0, 0.044, -0.300)), Vector((0, 0.098, -0.930))                                                                # das Horn: gedreht und golden
    f.body.merge(bm_cone(a0, a1, 0.0300, 0.0030), "fi_horn")
    pts = []
    d = (a1 - a0)
    for k in range(91):
        t = k / 90
        r = 0.0300 + (0.0030 - 0.0300) * t + 0.0010
        a = t * math.tau * 7.0
        pts.append(a0 + d * t + Vector((math.cos(a) * r, math.sin(a) * r, 0)))
    f.body.tube(pts, 0.0050, "fi_gold", seg=6)
    f.body.torus(a0 + Vector((0, 0.002, -0.006)), 0.0320, 0.0075, "fi_uni_dark", "z", 20, 8)
    for k in range(11):                                                                                                             # Mähne in den Farben des Schwan-Tretboots
        z = -0.250 + 0.045 * k
        t = (z + 0.250) / 0.500
        y = 0.140 + 0.018 * math.sin(math.pi * min(t * 1.4, 1.0)) - 0.100 * max(t - 0.35, 0.0) ** 1.25 * 1.6
        s = -1 if k % 2 else 1
        f.body.tube([(0, y - 0.020, z - 0.012), (s * 0.014, y + 0.026, z), (s * 0.034, y + 0.024, z + 0.030), (s * 0.044, y - 0.004, z + 0.048)], 0.0170 - 0.0007 * k, ("boat_mane_a", "boat_mane_b", "boat_mane_c")[k % 3], seg=10, flat=0.7)
    f.side_fin((0.124, -0.066, -0.150), [(0, -0.034), (0.070, -0.006), (0.104, 0.066), (0.080, 0.084), (0.0, 0.040)], "fi_uni_dark", thick=0.016, spread=0.8, sweep=-0.25, r=0.010)
    f.eyes(0.128, 0.018, -0.236, 0.0240, look=(-0.4, 0.05))
    for s in (-1, 1):
        for k in range(3):                                                                                                          # Wimpern
            f.body.rod((s * 0.131, 0.036 + 0.002 * k, -0.252 + 0.014 * k), (s * 0.146, 0.052 + 0.003 * k, -0.262 + 0.018 * k), 0.0024, "fi_pupil", seg=5, r=0.0)
        f.body.merge(ball(0.017), "fi_badge_soft", Matrix.Translation(Vector((s * 0.121, -0.028, -0.262))) @ Matrix.Diagonal(Vector((0.45, 0.7, 1.0, 1.0))))
        star = [((0.024 if k % 2 == 0 else 0.0105) * math.cos(math.tau * k / 10 + math.pi / 2), (0.024 if k % 2 == 0 else 0.0105) * math.sin(math.tau * k / 10 + math.pi / 2)) for k in range(10)]
        x0, x1 = (0.120, 0.138) if s > 0 else (-0.138, -0.120)
        f.body.merge(prism([(0.060 + a, 0.030 + b) for a, b in star], Z, Y, X, x0, x1), "fi_gold")
    f.mouth([(-0.070, -0.050, -0.300), (-0.040, -0.048, -0.326), (0.0, -0.048, -0.336), (0.040, -0.048, -0.326), (0.070, -0.050, -0.300)], "fi_uni_dark", 0.0050)
    f.spots([(-0.02, 0.060, 0.140, 1.3), (0.02, -0.010, 0.142, 1.0), (0.14, 0.036, 0.100, 1.2), (0.20, 0.010, 0.084, 0.9), (-0.10, 0.076, 0.136, 0.9)], 0, "fi_uni_dark", 0.010)
    f.build({"tail_axis": "x"})


def bm_cone(a, b, r0, r1, seg=20):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r0, radius2=r1, depth=(b - a).length)
    q = Vector((0, 0, 1)).rotation_difference(b - a).to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) * 0.5) @ q, verts=bm.verts)
    return bm


ALL = [cache_cod, carp_diem, stack_flounder, deprecated_boot, long_tail_trout, spam_salmon, ping_perch, rubber_duck, zero_day_eel, phishing_pike, ransom_ray,
       quantum_koi, password_swordfish, the_whale, the_unicorn]

stage = lib.Stage("SWF_Fish", "fish.glb", "Fish")
for make in ALL:
    make()
tech.shelve()
preview = sys.argv.index("--preview") if "--preview" in sys.argv else -1
folder = sys.argv[preview + 1] if preview >= 0 else ""
if preview >= 0:
    del sys.argv[preview:preview + 2]
result = stage.finish()
print("FISH", result["total"], {k: v for k, v in result["tris"].items() if not k.startswith("Tail")})
if folder:                                                                                     # Vorschau: je Stufe ein Bild von der Seite, untereinander
    import bpy
    groups = {"common": ALL[:4], "uncommon": ALL[4:8], "rare": ALL[8:11], "epic": ALL[11:13], "legendary": ALL[13:]}
    stage.preview(folder, [("all", (0.0, 0.3, 1.0), 0.0)], (200, 120))                         # legt Kamera und Licht an
    bpy.context.window.scene = stage.scene
    cam = stage.scene.camera
    cam.data.type = "ORTHO"
    stage.scene.render.resolution_x, stage.scene.render.resolution_y = 1280, 900
    for ob in stage.scene.collection.objects:
        if ob.type == "MESH":
            ob.animation_data_clear()
    for name, picks in groups.items():
        for part in lib.PARTS.values():
            part.object.hide_render = True
        up, wide = 0.0, 0.0
        for k, make in enumerate(picks):
            size = size_of(make.__name__)
            ob = lib.PARTS[make.__name__].object
            ob.location, ob.rotation_euler = (0.0 if len(picks) < 4 else (k % 2) * 0.72, 0, -up - size[1] / 2), (0, 0, math.radians(115))
            for n in (make.__name__, "Tail_" + make.__name__):
                if n in lib.PARTS:
                    lib.PARTS[n].object.hide_render = False
            wide = max(wide, size[2] + (0.72 if len(picks) == 4 else 0.0))
            up += (size[1] + 0.10) if len(picks) < 4 or k % 2 else 0.0
        mid = Vector((0.36 if len(picks) == 4 else 0.0, 0.0, -up / 2 + 0.03))
        cam.location = mid + Vector((0.0, -4.0, 1.2))
        cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
        cam.data.ortho_scale = max(wide * 1.12, up * 1.45)
        stage.scene.render.filepath = os.path.join(folder, "fish_%s.png" % name)
        bpy.ops.render.render(write_still=True, scene=stage.scene.name)
