"""Kühlung: Geräte zum Kaufen, ihre Kartons und die Technik der nächsten Etappe (docs/M4.md).

Ergebnis: assets/models/cooling.glb. Zwei Gruppen:

- Gegenstände heißen wie ihre id (data/devices, data/items), haben den Ursprung in der Mitte und füllen
  ihre Maße „size“ aus. Die Vorderseite zeigt nach -Z (vom Träger weg), nur beim Reihenkühler nach +Z:
  Man schiebt ihn vor sich her in die Reihe, und dann schaut er wie die Racks in den Gang.
- „coolant_…“, „immersion_tank“, „chiller“ und „cooling_tower“ stehen mit dem Ursprung am Boden.
  Verteiler und Schläuche rechnen in den Koordinaten des Racks (build_rack.py).

Bewegliche Teile sind eigene Knoten: „Blades…“ dreht um seine z-Achse mit „spin“ rad/s, „Led…“
leuchtet nur bei Strom (world/garage_devices.gd), „TankLid“ klappt um seine x-Achse auf (positiver Winkel).

    blender -b --factory-startup -P tools/blender/build_cooling.py
"""

import importlib
import math
import os
import sys
from contextlib import contextmanager

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from swf_lib import X, Y, Z, cut, ribbon
from tech_parts import block, circle, rect, slab, soften

UP = (-math.pi / 2, 0, 0)     # Drehung, mit der die z-Achse eines Rotors nach oben zeigt


class Model(tech.Model):
    """Wie tech.Model, aber Zylinder bekommen eine einfache Fase statt einer Rundung (halb so viele Dreiecke)."""

    @contextmanager
    def placed(self, xf):
        sub = Model("tmp")
        yield sub
        self.merge(sub.bm, None, xf)

    def cyl(self, c, radius, h, mat, axis="y", r2=None, seg=20, r=0.01, rot=None):
        if r <= 0.001 or r2 is not None or rot:
            return super().cyl(c, radius, h, mat, axis, r2, seg, r, rot)
        e = min(r, h * 0.45, radius * 0.45)
        return self.turned([(-h / 2, 0.0), (-h / 2, radius - e), (e - h / 2, radius), (h / 2 - e, radius), (h / 2, radius - e), (h / 2, 0.0)],
                           mat, c, axis, seg)


# --- Bausteine ----------------------------------------------------------------------------------

# Strichschrift auf einem Raster 4 × 6: je Buchstabe Linienzüge
GLYPHS = {
    "A": ["00 04 26 44 40", "02 42"], "B": ["00 06 36 45 44 33 03", "33 42 41 30 00"], "C": ["45 36 16 05 01 10 30 41"],
    "D": ["00 06 26 44 42 20 00"], "E": ["46 06 00 40", "03 33"], "F": ["46 06 00", "03 33"],
    "G": ["45 36 16 05 01 10 30 41 43 23"], "H": ["00 06", "40 46", "03 43"], "I": ["10 30", "20 26", "16 36"],
    "K": ["00 06", "46 03 40"], "L": ["06 00 40"], "N": ["00 06 40 46"], "O": ["10 01 05 16 36 45 41 30 10"],
    "R": ["00 06 36 45 44 33 03", "23 40"], "S": ["45 36 16 05 04 13 33 42 41 30 10 01"], "T": ["06 46", "26 20"],
    "U": ["06 01 10 30 41 46"], "V": ["06 20 46"], "W": ["06 10 23 30 46"], "Y": ["06 23 46", "23 20"],
    "1": ["15 26 20", "10 30"], "2": ["05 16 36 45 44 00 40"], "8": ["13 04 05 16 36 45 44 33 13 02 01 10 30 41 42 33"],
    "9": ["41 30 10", "44 33 13 04 05 16 36 45 41"], "5": ["46 06 04 34 43 41 30 10 01"], "0": ["10 01 05 16 36 45 41 30 10"], " ": [],
}


def strokes(q, lines, w, mat="ink", layer=1):
    """Linienzüge als flacher Aufdruck der Breite w."""
    for line in lines:
        for a, b in zip(line, line[1:]):
            d = (Vector(b) - Vector(a)).normalized() * w / 2
            n = Vector((-d.y, d.x))
            a, b = Vector(a) - d, Vector(b) + d
            q.ink([tuple(a - n), tuple(b - n), tuple(b + n), tuple(a + n)], mat, layer)


def text(q, x, y, h, words, mat="ink", layer=1, bold=0.17):
    """Schriftzug, um (x, y) zentriert, Versalhöhe h."""
    unit, step = h / 6, h / 6 * 5.6
    x0 = x - (len(words) * step - unit * 1.6) / 2
    for i, ch in enumerate(words):
        lines = [[(x0 + i * step + int(p[0]) * unit, y - h / 2 + int(p[1]) * unit) for p in line.split()] for line in GLYPHS[ch]]
        strokes(q, lines, h * bold, mat, layer)


def icon_wind(q, x, y, s, mat="ink", layer=1):
    """Drei Windlinien mit eingerollten Enden."""
    for dy, x0, x1, r, turn in ((0.16, -0.42, 0.10, 0.13, 1), (0.0, -0.50, 0.26, 0.16, 1), (-0.17, -0.34, 0.06, 0.12, -1)):
        curl = [(x1 + r * math.sin(a), dy + turn * r * (1 - math.cos(a))) for a in [k * math.pi * 1.35 / 8 for k in range(9)]]
        strokes(q, [[(x + a * s, y + b * s) for a, b in [(x0, dy)] + curl]], s * 0.075, mat, layer)


def icon_paw(q, x, y, s, mat="ink", layer=1):
    """Fußabdruck des Yetis."""
    q.ink([(x + a * s, y + b * s) for a, b in ((-0.18, -0.48), (0.14, -0.5), (0.26, -0.2), (0.34, 0.14), (0.0, 0.2), (-0.34, 0.12), (-0.24, -0.2))],
          mat, layer, r=0.11 * s, seg=4)
    for a, b, r in ((-0.34, 0.27, 0.075), (-0.18, 0.36, 0.085), (0.0, 0.40, 0.090), (0.19, 0.38, 0.100), (0.39, 0.29, 0.125)):
        q.ink(circle(x + a * s, y + b * s, r * s, 10), mat, layer)


def smooth_path(pts, n):
    """Weiche Kurve (Catmull-Rom) durch die Punkte mit n + 1 Stützstellen."""
    pts = [Vector(p) for p in pts]
    ext = [pts[0] * 2 - pts[1]] + pts + [pts[-1] * 2 - pts[-2]]
    out = []
    for i in range(n + 1):
        t = i / n * (len(pts) - 1)
        k = min(int(t), len(pts) - 2)
        u = t - k
        a, b, c, d = ext[k:k + 4]
        out.append(0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u ** 3))
    return out


def bellows(p, pts, r0, r1, mat, ribs=16, seg=14):
    """Faltenschlauch: Rohr mit abwechselndem Radius."""
    path = smooth_path(pts, ribs * 2)
    bm = bmesh.new()
    rings, up = [], Vector(X)
    for i, c in enumerate(path):
        d = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        side = d.cross(up).normalized()
        up = side.cross(d).normalized()
        r = r1 if i % 2 else r0
        rings.append([bm.verts.new(c + (up * math.cos(k * math.tau / seg) + side * math.sin(k * math.tau / seg)) * r) for k in range(seg)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, mat)


def ring(p, c, r0, r1, depth, mat, axis="z", seg=32):
    """Rohrstück mit Wandstärke: innen r0, außen r1."""
    h = depth / 2
    p.turned([(-h, r0), (-h, r1), (h, r1), (h, r0)], mat, c, axis, seg)


def rotor(name, parent, at, r, hub, mats=("tint_light", "ink"), n=5, spin=14.0, rot=(0, 0, 0), thick=0.0022, depth=1.0, small=False):
    """Lüfterrad als eigener Knoten: gedrehte Schaufeln mit Profil um eine Nabe mit Kappe; small: mit weniger Stützstellen."""
    stations = ((0.0, -0.05, 0.030, 0.75), (0.32, 0.0, 0.056, 0.62), (0.64, 0.10, 0.076, 0.48), (0.90, 0.24, 0.072, 0.38), (1.0, 0.36, 0.040, 0.34))
    b = Model(name, origin=at, rot=rot, parent=parent)
    k = r / 0.143
    with b.placed(b.xf) as q:
        for i in range(n):
            rings = []
            for f, sweep, chord, pitch in stations[::2] if small else stations:
                a, dist, chord = math.tau * i / n + sweep, hub * 0.85 + (r - hub * 0.85) * f, chord * k * 5 / n
                out = Vector((math.cos(a), math.sin(a), 0))
                side = Vector((-math.sin(a), math.cos(a), 0)) * math.cos(pitch) + Vector((0, 0, 1)) * math.sin(pitch) * depth
                face = out.cross(side)
                rings.append([out * dist + side * (u * chord) + face * (v * thick * k + 0.10 * chord * (1 - 4 * u * u))
                              for u, v in ((-0.5, 0.0), (0.0, 1.0), (0.5, 0.0), (0.0, -1.0))])
            q.loft(rings, mats[0])
        h = hub * 0.62
        q.turned([(-h * 1.15, 0.0), (-h * 1.1, hub * 0.55), (-h * 0.8, hub * 0.9), (-h * 0.3, hub), (h, hub), (h, 0.0)], mats[1], seg=12 if small else 18)
    ob = b.build()
    ob["spin"] = spin
    return ob


def guard(p, c, r, mat="white", rings=3, spokes=12, dome=0.02, wire=0.0028, axis="z", sign=-1, seg=30):
    """Schutzgitter: gewölbte Ringe und Speichen vor einem Lüfter; sign: Seite auf der Achse."""
    turn = {"z": Matrix.Identity(4), "y": Matrix.Rotation(-math.pi / 2, 4, "X"), "x": Matrix.Rotation(math.pi / 2, 4, "Y")}[axis]
    bulge = lambda q: sign * dome * (1 - (q / r) ** 2)
    with p.placed(Matrix.Translation(Vector(c)) @ turn) as g:
        for k in range(rings):
            q = r * (k + 1) / (rings + 0.6)
            g.torus((0, 0, bulge(q)), q, wire, mat, seg=max(12, round(seg * (0.35 + 0.65 * q / r))), sides=3)
        inner = r / (rings + 0.6)
        for i in range(spokes):
            a = math.tau * (i + 0.5) / spokes
            at = lambda q: (q * math.cos(a), q * math.sin(a), bulge(q))
            g.tube([at(inner), at((inner + r) / 2), at(r * 1.01)], wire, mat, seg=3)


def caster(p, x, y, z, r, mat="ink", fork="steel", w=None):
    """Lenkrolle: y ist die Unterkante der Platte, das Rad berührt den Boden bei y - 2,5 r."""
    w, big = w or r * 0.7, r > 0.04
    p.cyl((x, y - 1.5 * r, z), r, w, mat, "x", seg=14 if big else 12, r=r * 0.18 if big else 0.0)
    if big:
        p.cyl((x, y - 1.5 * r, z), r * 0.45, w + 0.006, fork, "x", seg=8, r=0.0)
    for s in (-1, 1):
        p.box((x + s * (w / 2 + 0.005), y - 0.85 * r, z), (0.005, 1.7 * r, r * 0.8), fork, 0.0)
    p.box((x, y - 0.12 * r, z), (w + 0.016, 0.24 * r, r * 1.5), fork, 0.0)


def digits(q, x, y, h, words, mat="light", layer=3):
    text(q, x, y, h, words, mat, layer, 0.13)


def louvers(p, c, size, n, mat, axis="z", tilt=0.55, thick=0.006):
    """Angestellte Lamellen; size: (Breite, Höhe, Tiefe), quer zur Achse axis."""
    turn = Matrix.Identity(4) if axis == "z" else Matrix.Rotation(math.pi / 2, 4, "Y")
    w, h, d = size
    with p.placed(Matrix.Translation(Vector(c)) @ turn) as q:
        for k in range(n):
            q.box((0, -h / 2 + (k + 0.5) * h / n, 0), (w, thick, d), mat, thick * 0.3, rot=(tilt, 0, 0), seg=1)


def flange(p, c, r, axis, mat="steel", bolts=6, t=0.012):
    """Rohrflansch mit Schraubenköpfen auf beiden Seiten."""
    p.cyl(c, r, t, mat, axis, seg=20, r=0.0)
    turn = {"z": Matrix.Identity(4), "y": Matrix.Rotation(-math.pi / 2, 4, "X"), "x": Matrix.Rotation(math.pi / 2, 4, "Y")}[axis]
    with p.placed(Matrix.Translation(Vector(c)) @ turn) as q:
        for i in range(bolts):
            a = math.tau * i / bolts
            q.cyl((r * 0.80 * math.cos(a), r * 0.80 * math.sin(a), 0), r * 0.09, t + 0.012, "ink", "z", seg=6, r=0.0)


def pipe(p, pts, r, mat, bend=0.08, seg=12):
    """Rohr mit gerundeten Ecken durch die Punkte pts."""
    pts = [Vector(v) for v in pts]
    path = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        d = min(bend, (a - b).length * 0.49, (c - b).length * 0.49)
        t0, t1 = b + (a - b).normalized() * d, b + (c - b).normalized() * d
        path += [t0 * (1 - u) ** 2 + b * (2 * u * (1 - u)) + t1 * u ** 2 for u in (0.0, 0.25, 0.5, 0.75, 1.0)]
    p.tube(path + [pts[-1]], r, mat, seg=seg)


def gauge(q, x, y, r, angle=0.6):
    """Manometer auf einer Fläche."""
    q.cyl((x, y, 0.010), r, 0.020, "steel", "z", seg=16, r=0.003)
    with q.placed(Matrix.Translation((x, y, 0.0204))) as g:
        g.ink(circle(0, 0, r * 0.84, 18), "white")
        g.ink([(math.cos(a) * r * k, math.sin(a) * r * k) for k, a in [(0.76, -0.7), (0.76, -0.2), (0.76, 0.3), (0.56, 0.3), (0.56, -0.2), (0.56, -0.7)]], "warm", 2)
        strokes(g, [[(0, 0), (math.cos(angle) * r * 0.62, math.sin(angle) * r * 0.62)]], r * 0.10, "ink", 3)
        g.ink(circle(0, 0, r * 0.12, 8), "ink", 4)


def valve(p, c, r, axis="y", mat="warm"):
    """Handrad auf einer Spindel in Richtung axis."""
    d = Vector({"x": X, "y": Y, "z": Z}[axis])
    c = Vector(c)
    p.rod(c, c + d * r * 1.5, r * 0.14, "steel", seg=8, r=0.0)
    p.torus(c + d * r * 1.5, r * 0.88, r * 0.12, mat, axis, seg=18, sides=6)
    u = Vector(X) if axis != "x" else Vector(Y)
    for k in range(2):
        v = u if k == 0 else d.cross(u)
        p.rod(c + d * r * 1.5 - v * r * 0.85, c + d * r * 1.5 + v * r * 0.85, r * 0.09, mat, seg=6, r=0.0)


# --- Geräte -------------------------------------------------------------------------------------

def fan_gale():
    """Windmaschine: Trommel in einem Rohrgestell mit zwei Rädern. 0,86 × 0,90 × 0,46."""
    name = "fan_gale"
    p = Model(name)
    c = Vector((0, 0.065, 0))
    ring(p, c, 0.368, 0.377, 0.300, "tint", seg=32)
    for z in (-0.150, 0.150):                                                  # Bördel an beiden Rändern
        p.torus(c + Vector((0, 0, z)), 0.3755, 0.0095, "tint", seg=32, sides=4)
    for z in (-0.055, 0.055):
        p.torus(c + Vector((0, 0, z)), 0.3765, 0.0055, "tint_dark", seg=32, sides=3)
    guard(p, c + Vector((0, 0, -0.150)), 0.372, "steel", 4, 14, 0.030, 0.0034, seg=32)
    guard(p, c + Vector((0, 0, 0.150)), 0.372, "steel", 2, 8, 0.018, 0.0034, sign=1, seg=28)
    with p.on("-z", c + Vector((0, 0, -0.1790))) as q:                         # Nabenschild
        q.turned([(-0.006, 0.0), (-0.006, 0.070), (0.002, 0.070), (0.006, 0.064), (0.006, 0.0)], "ink", seg=24)
        with q.placed(Matrix.Translation((0, 0, 0.006))) as f:
            icon_wind(f, 0.004, 0.0, 0.088, "tape")
    # Motor auf zwei Traversen, mit Kühlrippen
    for y in (-0.052, 0.052):
        half = math.sqrt(0.368 ** 2 - y ** 2)
        p.box(c + Vector((0, y, 0.105)), (half * 2, 0.026, 0.014), "ink", 0.003, seg=1)
    p.turned([(-0.010, 0.0), (-0.010, 0.060), (0.000, 0.070), (0.108, 0.070), (0.122, 0.056), (0.122, 0.0)], "frame", c, seg=20)
    for i in range(10):
        a = math.tau * i / 10
        p.box(c + Vector((0.072 * math.cos(a), 0.072 * math.sin(a), 0.044)), (0.014, 0.0045, 0.074), "frame", 0.0, rot=(0, 0, a))
    # Gestell: je Seite ein Bügel vom Kufenfuß über das Lager zur Achse
    for s in (-1, 1):
        x = s * 0.4025
        pipe(p, [(x, -0.424, -0.205), (x, -0.424, -0.150), (x, 0.120, -0.018), (x, 0.120, 0.018), (x, -0.380, 0.168)], 0.0135, "ink", 0.050, 6)
        p.cyl((x, -0.424, -0.196), 0.0230, 0.048, "tire", "z", seg=12, r=0.0)   # Gummifuß
        p.cyl((s * 0.364, -0.380, 0.158), 0.0700, 0.036, "tire", "x", seg=18, r=0.010)
        p.cyl((s * 0.364, -0.380, 0.158), 0.0380, 0.040, "tint", "x", seg=12, r=0.0)
        p.cyl((s * 0.364, -0.380, 0.158), 0.0120, 0.044, "steel", "x", seg=8, r=0.0)
        p.cyl((s * 0.392, 0.065, 0), 0.034, 0.022, "steel", "x", seg=12, r=0.0)  # Lager und Sterngriff
        p.cyl((s * 0.4215, 0.065, 0), 0.017, 0.015, "steel", "x", seg=10, r=0.0)
        for i in range(5):
            a = math.tau * i / 5
            p.cyl((s * 0.4225, 0.065 + 0.020 * math.cos(a), 0.020 * math.sin(a)), 0.0125, 0.0140, "ink", "x", seg=8, r=0.0)
    p.rod((-0.395, -0.380, 0.158), (0.395, -0.380, 0.158), 0.0100, "steel", seg=10, r=0.0)
    p.rod((-0.402, -0.424, -0.150), (0.402, -0.424, -0.150), 0.0120, "ink", seg=10, r=0.0)
    # Schiebebügel hinten mit Griffschaum
    pipe(p, [(-0.4025, 0.020, 0.040), (-0.4025, 0.215, 0.212), (0.4025, 0.215, 0.212), (0.4025, 0.020, 0.040)], 0.0125, "ink", 0.060, 8)
    p.cyl((0, 0.215, 0.212), 0.0175, 0.300, "tire", "x", seg=14, r=0.005)
    # Schaltkasten am hinteren Rand mit Stufenschalter
    p.box((0, -0.248, 0.178), (0.190, 0.125, 0.052), "frame", 0.010, seg=2)
    p.box((0, -0.290, 0.152), (0.060, 0.050, 0.030), "ink", 0.0)
    with p.on("+z", (0, -0.248, 0.204)) as q:
        q.plate(rect(0, 0, 0.170, 0.105), "white", -0.002, 0.0012, r=0.010)
        with q.placed(Matrix.Translation((0, 0, 0.0014))) as f:
            f.ink(circle(-0.030, -0.006, 0.034, 20), "tape")
            for i, words in enumerate(("0", "1", "2")):
                a = 2.5 - i * 0.94
                text(f, -0.030 + 0.045 * math.cos(a), -0.006 + 0.043 * math.sin(a), 0.012, words)
            icon_wind(f, 0.050, 0.0, 0.050)
        q.cyl((-0.030, -0.006, 0.010), 0.0240, 0.018, "ink", "z", seg=16, r=0.003)
        q.box((-0.030, -0.006, 0.0195), (0.0070, 0.040, 0.0050), "white", 0.001, rot=(0, 0, 0.4), seg=1)
    p.rod((0.070, -0.315, 0.180), (0.070, -0.334, 0.180), 0.0110, "ink", seg=10, r=0.003)
    p.build()["cord"] = [0.070, -0.334, 0.180]
    rotor("BladesGale", name, tuple(c + Vector((0, 0, -0.050))), 0.350, 0.060, ("steel", "ink"), 4, 21.0, depth=1.3)


def ac_portable():
    """Mobiles Klimagerät mit Abluftschlauch wie ein Rüssel. 0,42 × 0,80 × 0,62."""
    name = "ac_portable"
    p = Model(name)
    zc, front = -0.118, -0.304
    body = block((0.392, 0.600, 0.372), "tint", (0, -0.036, zc), 0.055, 4)
    cut(body, slab([(front - 0.05, 0.196), (front + 0.052, 0.168), (front + 0.085, 0.075), (front - 0.05, 0.075)], "ink", Z, Y, X, -0.150, 0.150, 0.010, 3), "DIFFERENCE")
    cut(body, slab(rect(0, -0.185, 0.290, 0.215), "ink", X, Y, Z, front - 0.05, front + 0.020, 0.030, 4), "DIFFERENCE")
    for s in (-1, 1):                                                          # Griffmulden
        x0, x1 = sorted((s * 0.176, s * 0.25))
        cut(body, slab(rect(zc, 0.165, 0.120, 0.034), "tint_dark", Z, Y, X, x0, x1, 0.0165, 4), "DIFFERENCE")
    soften(body, 0.004)
    p.skin([body])
    groove = block((0.3945, 0.007, 0.3745), "tint_dark", (0, 0.036, zc), 0.0034, 1)
    p.skin([groove])
    # Ausblas mit offener Klappe und drei Leitblechen
    for x in (-0.075, 0.0, 0.075):
        p.box((x, 0.124, front + 0.040), (0.0045, 0.088, 0.046), "tint_dark", 0.0, rot=(0, 0.35, 0))
    p.box((0, 0.082, front + 0.018), (0.292, 0.0075, 0.050), "white", 0.0034, rot=(0.28, 0, 0))
    # Ansauggitter mit Lamellen
    louvers(p, (0, -0.185, front + 0.012), (0.286, 0.205, 0.017), 9, "tint_light", tilt=-0.5, thick=0.0050)
    p.box((0, -0.185, front + 0.008), (0.010, 0.205, 0.012), "tint", 0.0)
    with p.on("-z", (0, 0, front)) as q:                                       # Schneeflocke mit Schal
        tech.icon_snow(q, 0.118, -0.036, 0.052)
        text(q, -0.030, -0.036, 0.024, "CHILLY", bold=0.16)
    # Bedienfeld oben
    with p.on("+y", (0, 0.2640, zc)) as q:
        q.plate(rect(0, 0.050, 0.236, 0.110), "ink", -0.004, 0.0030, r=0.024, seg=4)
        with q.placed(Matrix.Translation((0, 0.050, 0.0030))) as f:
            digits(f, -0.056, 0.012, 0.042, "19", layer=1)
            for k, mat in enumerate(("paint", "tint", "tint")):
                f.cyl((0.016 + k * 0.034, 0.016, 0.0018), 0.0115, 0.0050, mat, "z", seg=14, r=0.0015)
            f.quads([(0.050, -0.026, 0.090, 0.006)], "engine", 0.0007)
            f.quads([(0.028, -0.026, 0.046, 0.006)], "cold", 0.0014)
    # Wassertank unten seitlich mit Füllstand
    with p.on("-x", (-0.1960, -0.215, zc)) as q:
        q.plate(rect(0, 0, 0.066, 0.150), "white", -0.002, 0.0022, r=0.016)
        q.ink(rect(0, 0, 0.044, 0.128), "ink", 5, r=0.010)
        q.ink(rect(0, -0.026, 0.036, 0.068), "cold", 6, r=0.008)
        q.quads([(0.030, 0.040 - k * 0.022, 0.008, 0.003) for k in range(4)], "ink", 0.0026)
    for sx in (-1, 1):
        for sz in (-1, 1):
            caster(p, sx * 0.140, -0.330, zc + sz * 0.125, 0.028)
    # Rückseite: Filterrahmen, Kabelhaken, Schlauchanschluss
    back = zc + 0.186
    with p.on("+z", (0, 0, back)) as q:
        q.plate(rect(0, -0.185, 0.270, 0.200), "tint_dark", -0.004, 0.0040, r=0.018)
        q.quads([(-0.110 + i * 0.0220, -0.255 + j * 0.0200, 0.0130, 0.0110) for i in range(11) for j in range(8)], "ink", 0.0046)
    ring(p, (0, 0.085, back + 0.006), 0.055, 0.086, 0.026, "white", seg=26)
    bellows(p, [(0, 0.085, back), (0, 0.094, back + 0.070), (0, 0.140, back + 0.148), (0, 0.220, back + 0.166), (0, 0.300, back + 0.140)], 0.0590, 0.0690, "enclosure", 15, 16)
    # Flachdüse am Ende des Schlauchs
    end = Vector((0, 0.300, back + 0.140))
    tip = Matrix.Translation(end) @ Matrix.Rotation(math.radians(-74), 4, "X")
    rings = []
    for z, a, b in ((-0.006, 0.0715, 0.0715), (0.020, 0.0730, 0.0680), (0.052, 0.098, 0.046), (0.088, 0.106, 0.038)):
        rings.append([tip @ Vector((a * math.copysign(abs(math.cos(t)) ** 0.8, math.cos(t)), b * math.copysign(abs(math.sin(t)) ** 0.8, math.sin(t)), z))
                      for t in [math.tau * k / 24 for k in range(24)]])
    p.loft(rings, "white")
    with p.placed(tip @ Matrix.Translation((0, 0, 0.0884))) as q:
        q.ink(rect(0, 0, 0.176, 0.050), "ink", 1, r=0.022, seg=4)
        q.quads([(-0.066 + k * 0.022, 0, 0.0050, 0.046) for k in range(7)], "white", 0.0014)
    p.rod((0.130, -0.290, back - 0.004), (0.130, -0.290, back + 0.018), 0.0105, "ink", seg=10, r=0.003)
    p.build()["cord"] = [0.130, -0.290, back + 0.018]
    led = Model("LedPortable", origin=(0.090, 0.266, zc - 0.024), parent=name)
    led.cyl((0.090, 0.2675, zc - 0.024), 0.0065, 0.0050, "led", "y", seg=12, r=0.0015)
    led.build()


def ac_inverter():
    """Leise Säule mit Holzlamellen am Sockel und Leuchtring. 0,42 × 1,46 × 0,42."""
    name = "ac_inverter"
    p = Model(name)
    h = 0.730
    foot = slab(rect(0, 0, 0.420, 0.420), "ink", X, Z, Y, -h, -h + 0.022, 0.130, 7)
    soften(foot, 0.005)
    p.skin([foot])
    core = slab(rect(0, 0, 0.318, 0.318), "dark", X, Z, Y, -h + 0.018, -0.360, 0.080, 6)
    p.skin([core])
    outline = lib.rounded(rect(0, 0, 0.334, 0.334), 0.088, 6)                   # senkrechte Holzlamellen rundum
    total = sum((Vector(b) - Vector(a)).length for a, b in zip(outline, outline[1:] + outline[:1]))
    count, walk, at = 38, 0.0, 0
    for a, b in zip(outline, outline[1:] + outline[:1]):
        a, b = Vector(a), Vector(b)
        while at < count and at * total / count <= walk + (b - a).length:
            c = a + (b - a).normalized() * (at * total / count - walk)
            p.box((c.x, -0.536, c.y), (0.0165, 0.318, 0.012), "wood", 0.0, rot=(0, -math.atan2((b - a).y, (b - a).x), 0), seg=1)
            at += 1
        walk += (b - a).length
    lip = slab(rect(0, 0, 0.352, 0.352), "copper", X, Z, Y, -0.372, -0.358, 0.092, 7)
    p.skin([lip])
    # Korpus mit hohem Ausblas
    body = slab(rect(0, 0, 0.368, 0.368), "tint", X, Z, Y, -0.350, 0.690, 0.096, 7)
    soften(body, 0.0075)
    slot = rect(0, 0.115, 0.168, 0.740)
    cut(body, slab(slot, "ink", X, Y, Z, -0.30, -0.128, 0.083, 7), "DIFFERENCE")
    p.skin([body])
    trim = slab(lib.inset(slot, -0.007), "copper", X, Y, Z, -0.1865, -0.176, 0.090, 7)
    cut(trim, slab(slot, "copper", X, Y, Z, -0.30, -0.10, 0.083, 7), "DIFFERENCE")
    p.skin([trim])
    for k in range(21):                                                        # Lamellen in einer sanften Welle
        y = -0.215 + k * 0.0330
        half = 0.0815 if 1 < k < 19 else (0.074 if k in (1, 19) else 0.054)
        p.box((0, y, -0.158 + 0.007 * math.sin(k * 0.52)), (half * 2, 0.0065, 0.036), "tint_light", 0.0, rot=(0.50 * math.sin(k * 0.30 - 0.2), 0, 0))
    # Kopf: Schattenfuge, Deckel mit Glasplatte
    p.skin([slab(rect(0, 0, 0.346, 0.346), "ink", X, Z, Y, 0.684, 0.706, 0.088, 6)])
    lid = slab(rect(0, 0, 0.368, 0.368), "tint", X, Z, Y, 0.703, h, 0.096, 7)
    soften(lid, 0.008)
    p.skin([lid])
    with p.on("+y", (0, h, 0)) as q:
        q.ink(rect(0, 0, 0.250, 0.250), "ink", -1, r=0.062, seg=5)
    with p.on("-z", (0, 0.587, -0.184)) as q:                                  # Anzeige im Korpus
        q.plate(circle(0, 0, 0.046, 28), "ink", -0.004, 0.0022)
        with q.placed(Matrix.Translation((0, 0, 0.0022))) as f:
            digits(f, 0, 0.004, 0.030, "21", layer=1)
            f.quads([(0, -0.024, 0.030, 0.0030)], "cold", 0.0008)
    with p.on("-z", (0, -0.306, -0.184)) as q:
        text(q, 0, 0, 0.017, "HUSHWIND", "engine", bold=0.13)
    # Rückseite: feines Ansauggitter und Anschlusskasten
    with p.on("+z", (0, 0.160, 0.184)) as q:
        q.plate(rect(0, 0, 0.176, 0.720), "tint_dark", -0.004, 0.0022, r=0.030)
        q.quads([(-0.066 + i * 0.0220, -0.330 + j * 0.0300, 0.0130, 0.0210) for i in range(7) for j in range(23)], "ink", 0.0028)
    p.box((0.0, -0.655, 0.176), (0.090, 0.080, 0.036), "ink", 0.008)
    p.build()["cord"] = [0.0, -0.670, 0.194]
    led = Model("LedInverter", origin=(0, 0.695, 0), parent=name)               # Leuchtring in der Fuge
    led.skin([slab(rect(0, 0, 0.350, 0.350), "led", X, Z, Y, 0.692, 0.698, 0.089, 7)])
    led.build()


def ac_industrial():
    """Rollbares Industriegerät mit zwei großen Gebläsen. 1,15 × 1,50 × 0,76."""
    name = "ac_industrial"
    p = Model(name)
    h, front, back = 0.750, -0.330, 0.330
    # Fahrgestell mit Staplertaschen und Warnstreifen
    chassis = block((1.130, 0.105, 0.700), "ink", (0, -0.555, 0), 0.012, 2)
    for x in (-0.250, 0.250):
        cut(chassis, slab(rect(x, -0.560, 0.180, 0.056), "tire", X, Y, Z, -0.5, 0.5, 0.008, 2), "DIFFERENCE")
    p.skin([chassis])
    with p.on("-z", (0, -0.555, -0.350)) as q:
        for x0, x1 in ((-0.545, -0.350), (-0.150, 0.150), (0.350, 0.545)):
            for k in range(int((x1 - x0) / 0.050)):
                a = x0 + k * 0.050
                q.ink([(a, -0.036), (a + 0.024, -0.036), (a + 0.048, 0.036), (a + 0.024, 0.036)], "tape")
    for sx in (-1, 1):
        for sz in (-1, 1):
            caster(p, sx * 0.460, -0.600, sz * 0.270, 0.060, w=0.046)
    # Gehäuse: Platten zwischen Eckprofilen
    y0, y1 = -0.505, 0.630
    mid, tall = (y0 + y1) / 2, y1 - y0
    shell = block((1.070, tall, 0.640), "tint", (0, mid, 0), 0.014, 2)
    cut(shell, slab(rect(-0.155, -0.290, 0.690, 0.330), "ink", X, Y, Z, front - 0.1, front + 0.075, 0.016, 3), "DIFFERENCE")
    for x in (-0.262, 0.262):
        cut(shell, slab(circle(x, 0.262, 0.226, 28), "ink", X, Y, Z, front - 0.1, front + 0.200, 0.0), "DIFFERENCE")
    soften(shell, 0.003)
    p.skin([shell])
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * 0.532, mid, sz * 0.318), (0.044, tall + 0.010, 0.044), "frame", 0.010, seg=1)
    p.box((0, y1 + 0.006, 0), (1.110, 0.026, 0.690), "frame", 0.010, seg=2)
    p.box((0, -0.062, front + 0.008), (1.030, 0.020, 0.022), "tint_dark", 0.006, seg=1)
    for x in (-0.262, 0.262):                                                  # Gebläse: Einlaufring, Gitter
        c = (x, 0.262, front + 0.010)
        p.turned([(-0.052, 0.226), (-0.058, 0.234), (-0.052, 0.243), (-0.014, 0.254), (0.004, 0.254), (0.004, 0.224)], "white", c, seg=28)
        guard(p, (x, 0.262, front - 0.036), 0.231, "ink", 3, 10, 0.012, 0.0038, seg=26)
        for a in (0.785, 2.356, 3.927, 5.498):
            p.box((x + 0.12 * math.cos(a), 0.262 + 0.12 * math.sin(a), front + 0.120), (0.230, 0.018, 0.014), "frame", 0.0, rot=(0, 0, a))
        p.cyl((x, 0.262, front + 0.130), 0.056, 0.090, "frame", "z", seg=16, r=0.006)
    louvers(p, (-0.155, -0.290, front + 0.020), (0.684, 0.322, 0.030), 8, "tint_light", tilt=-0.55, thick=0.0070)
    for x in (-0.385, -0.155, 0.075):
        p.box((x, -0.290, front + 0.040), (0.010, 0.324, 0.036), "frame", 0.0)
    # Schaltschrank rechts unten (von vorn links im Bild): Anzeige, Drehschalter, Not-Halt
    with p.on("-z", (0.372, -0.290, front)) as q:
        q.plate(rect(0, 0, 0.250, 0.330), "white", -0.004, 0.0100, r=0.016)
        with q.placed(Matrix.Translation((0, 0, 0.0100))) as f:
            f.plate(rect(0, 0.092, 0.200, 0.096), "ink", 0.0, 0.0040, r=0.012)
            with f.placed(Matrix.Translation((0, 0, 0.0040))) as s:
                digits(s, -0.040, 0.092, 0.054, "22", "light", 1)
                tech.icon_snow(s, 0.052, 0.092, 0.050)
                s.ink(rect(0.052, 0.092, 0.064, 0.064), "cold", 0.5, r=0.010)
            f.cyl((-0.058, -0.012, 0.010), 0.026, 0.020, "ink", "z", seg=18, r=0.003)
            f.box((-0.058, -0.012, 0.0215), (0.007, 0.042, 0.006), "white", 0.001, rot=(0, 0, -0.5), seg=1)
            f.ink(circle(0.046, -0.012, 0.036, 22), "tape")
            f.cyl((0.046, -0.012, 0.010), 0.014, 0.020, "steel", "z", seg=12, r=0.0)
            f.turned([(0.018, 0.0), (0.018, 0.025), (0.026, 0.027), (0.034, 0.020), (0.036, 0.0)], "warm", (0.046, -0.012, 0), seg=18)
            gauge(f, -0.058, -0.104, 0.030, 0.9)
            gauge(f, 0.040, -0.104, 0.030, 2.2)
            for sx in (-1, 1):
                for sy in (-1, 1):
                    f.cyl((sx * 0.112, sy * 0.152, 0.001), 0.0050, 0.0030, "steel", "z", seg=6, r=0.0)
    # Dach: Kranösen, Warnleuchte, Schriftzug vorn zwischen Gebläse und Dachkante
    for sx in (-1, 1):
        p.box((sx * 0.430, 0.653, 0), (0.070, 0.010, 0.050), "steel", 0.003, seg=1)
        p.torus((sx * 0.430, 0.695, 0), 0.034, 0.0105, "steel", seg=16, sides=5)
    p.turned([(0.644, 0.0), (0.644, 0.040), (0.662, 0.040), (0.668, 0.034), (0.668, 0.0)], "ink", (0.0, 0, 0.200), "y", 20)
    p.box((0, 0.652, 0.0), (0.520, 0.010, 0.210), "ink", 0.003, seg=1)
    for k in range(9):
        p.box((-0.224 + k * 0.056, 0.659, 0.0), (0.030, 0.010, 0.200), "frame", 0.0, rot=(0, 0, 0.3))
    with p.on("-z", (0, 0.555, front)) as q:
        text(q, -0.010, 0.012, 0.056, "BIG YETI", "white")
        icon_paw(q, -0.300, 0.010, 0.096, "white")
        icon_paw(q, 0.285, 0.006, 0.096, "white")
    # Seiten: Lüftungsschlitze, Pfote, Griffe
    for s, side in ((-1, "-x"), (1, "+x")):
        with p.on(side, (s * 0.535, 0, 0)) as q:
            q.plate(rect(0, 0.280, 0.470, 0.480), "tint_dark", -0.002, 0.0060, r=0.018)
            with q.placed(Matrix.Translation((0, 0, 0.0060))) as f:
                icon_paw(f, 0, 0.300, 0.300, "tint_light")
                f.quads([(-0.176 + k * 0.044, 0.092, 0.020, 0.060) for k in range(9)], "ink", 0.0006)
            q.plate(rect(0, -0.240, 0.470, 0.400), "tint_dark", -0.002, 0.0060, r=0.018)
            q.quads([(0, -0.380 + k * 0.040, 0.380, 0.016) for k in range(8)], "ink", 0.0066)
    # Rückseite: Schiebebügel, Rohranschlüsse, Klappe, Typenschild
    pipe(p, [(-0.420, 0.330, back - 0.015), (-0.420, 0.330, back + 0.030), (0.420, 0.330, back + 0.030), (0.420, 0.330, back - 0.015)], 0.0150, "ink", 0.030, 10)
    p.cyl((0, 0.330, back + 0.030), 0.0190, 0.400, "tire", "x", seg=14, r=0.004)
    with p.on("+z", (0, 0, back - 0.010)) as q:
        q.plate(rect(-0.220, -0.150, 0.480, 0.560), "tint_dark", -0.004, 0.0060, r=0.016)
        q.quads([(-0.220, -0.380 + k * 0.040, 0.400, 0.018) for k in range(12)], "ink", 0.0066)
        q.ink(rect(0.250, 0.050, 0.200, 0.130), "ink", r=0.008)
        q.ink(rect(0.250, 0.050, 0.193, 0.123), "white", 2, r=0.006)
        q.quads([(0.215, 0.088, 0.100, 0.014), (0.206, 0.066, 0.082, 0.006)], "ink", 0.0020)
        for k, mat in enumerate(("led", "tape", "blink", "rear")):
            q.quads([(0.168 + (0.050 + k * 0.026) / 2, 0.040 - k * 0.0150, 0.050 + k * 0.026, 0.0105)], mat, 0.0020)
    for x, mat in ((0.170, "cold"), (0.330, "warm")):
        p.cyl((x, -0.200, back + 0.012), 0.042, 0.050, mat, "z", seg=18, r=0.004)
        p.cyl((x, -0.200, back + 0.028), 0.032, 0.040, "steel", "z", seg=6, r=0.002)
    p.box((0.250, -0.410, back + 0.004), (0.150, 0.090, 0.050), "ink", 0.008)
    p.build()["cord"] = [0.250, -0.420, back + 0.028]
    for x, tail in ((-0.262, "A"), (0.262, "B")):
        rotor("BladesYeti" + tail, name, (x, 0.262, front + 0.055), 0.212, 0.050, ("steel", "ink"), 5, 17.0)
    led = Model("LedYeti", origin=(0, 0.690, 0.200), parent=name)               # Rundumleuchte
    led.turned([(0.668, 0.0), (0.668, 0.031), (0.710, 0.030), (0.730, 0.020), (0.737, 0.0)], "led", (0, 0, 0.200), "y", 20)
    led.build()


def ac_row():
    """Reihenkühler, schmal wie ein halbes Rack, Front nach +Z. 0,30 × 1,54 × 1,00."""
    name = "ac_row"
    p = Model(name)
    h, hx, front = 0.770, 0.150, 0.478
    base = block((0.296, 0.060, 0.960), "tint", (0, -0.682, 0), 0.012, 2)
    p.skin([base])
    for sx in (-1, 1):
        for sz in (-1, 1):
            caster(p, sx * 0.095, -0.708, sz * 0.380, 0.0248)
    body = block((0.292, 1.340, 0.944), "tint", (0, 0.010, 0), 0.016, 3)
    cut(body, slab(rect(0, -0.086, 0.236, 1.040), "ink", X, Y, Z, front - 0.120, front + 0.1, 0.030, 4), "DIFFERENCE")
    soften(body, 0.003)
    p.skin([body])
    # Vier Lüfter übereinander in einer gemeinsamen Blende
    door = slab(rect(0, -0.086, 0.242, 1.046), "tint_dark", X, Y, Z, front - 0.014, front + 0.006, 0.030, 4)
    spots = [-0.476 + k * 0.260 for k in range(4)]
    soften(door, 0.003)
    for y in spots:
        cut(door, slab(circle(0, y, 0.104, 20), "tint_dark", X, Y, Z, 0.3, 0.6), "DIFFERENCE")
    p.skin([door])
    for y in spots:
        p.torus((0, y, front + 0.006), 0.1075, 0.0055, "steel", seg=20, sides=3)
        guard(p, (0, y, front + 0.006), 0.106, "steel", 2, 6, 0.008, 0.0024, sign=1, seg=18)
        p.box((0, y, front - 0.075), (0.222, 0.014, 0.010), "frame", 0.0)
        p.cyl((0, y, front - 0.070), 0.030, 0.036, "frame", "z", seg=12, r=0.0)
    # Bedienfeld mit Temperaturkurve, darüber die Leuchtleiste
    with p.on("+z", (0, 0.556, 0.472)) as q:
        q.plate(rect(0, 0, 0.226, 0.176), "ink", -0.004, 0.0060, r=0.016)
        with q.placed(Matrix.Translation((0, 0, 0.0060))) as f:
            digits(f, -0.052, 0.040, 0.052, "18", "light", 1)
            tech.icon_snow(f, 0.052, 0.040, 0.058)
            f.ink(rect(0.052, 0.040, 0.070, 0.070), "cold", 0.5, r=0.012)
            curve = [(-0.090, -0.028), (-0.064, -0.020), (-0.038, -0.034), (-0.010, -0.050), (0.018, -0.058), (0.050, -0.060), (0.090, -0.060)]
            strokes(f, [curve], 0.0050, "coolant", 1)
            f.quads([(0, -0.074, 0.190, 0.0016), (-0.095, -0.046, 0.0016, 0.056)], "engine", 0.0007)
    p.box((0.128, -0.086, front + 0.014), (0.012, 0.260, 0.012), "steel", 0.005, seg=2)     # Türgriff
    for y in (-0.196, 0.024):
        p.box((0.128, y, front + 0.004), (0.010, 0.014, 0.016), "steel", 0.0)
    # Seitenwände: eingelassenes Feld, Drehriegel, Schriftzug von unten nach oben
    for s, side in ((-1, "-x"), (1, "+x")):
        with p.on(side, (s * 0.146, 0, 0)) as q:
            q.plate(rect(0, 0.020, 0.780, 1.200), "tint_dark", -0.002, 0.0030, r=0.020)
            for x in (-0.350, 0.350):
                for y in (-0.520, 0.560):
                    q.cyl((x, y, 0.0030), 0.013, 0.0016, "engine", "z", seg=10, r=0.0)
                    q.quads([(x, y, 0.017, 0.0036)], "ink", 0.0042)
            with q.placed(Matrix.Translation((0, 0, 0.0030))) as f:
                text(f, 0, 0.300, 0.070, "THIRD", "tint_light")
                text(f, 0, 0.200, 0.070, "WHEEL", "tint_light")
                tech_wheels(f, 0, -0.020, 0.150)
                f.quads([(-0.300 + k * 0.040, -0.420, 0.016, 0.150) for k in range(16)], "ink", 0.0006)
    # Rückseite: Lochblech
    with p.on("-z", (0, -0.020, -0.472)) as q:
        q.plate(rect(0, 0, 0.246, 1.180), "tint_dark", -0.002, 0.0040, r=0.018)
        q.quads([((i - 2.5) * 0.036, (j - 14.5) * 0.038, 0.024, 0.024) for i in range(6) for j in range(30)], "ink", 0.0046)
        q.box((0.108, 0, 0.010), (0.016, 0.120, 0.012), "steel", 0.004, seg=1)
    # Dach: Vor- und Rücklauf mit Absperrhähnen, Kabeldurchlass
    for z, mat in ((-0.300, "cold"), (-0.180, "warm")):
        p.cyl((0, 0.690, z), 0.048, 0.022, "ink", "y", seg=16, r=0.004)
        p.cyl((0, 0.722, z), 0.030, 0.072, "ink", "y", seg=16, r=0.0)
        p.cyl((0, 0.728, z), 0.0325, 0.020, mat, "y", seg=16, r=0.002)
        p.cyl((0, 0.7610, z), 0.0370, 0.0180, "steel", "y", seg=6, r=0.002)
        p.box((0.052, 0.742, z), (0.062, 0.012, 0.016), mat, 0.004, seg=1)
    with p.on("+y", (0, 0.680, 0)) as q:
        q.ink(rect(0, -0.160, 0.180, 0.260), "ink", r=0.020)
        q.quads([(0, -0.270 + k * 0.032, 0.150, 0.012) for k in range(8)], "tint_dark", 0.0012)
    p.box((-0.100, -0.640, front - 0.006), (0.044, 0.044, 0.030), "ink", 0.006)
    p.build()["cord"] = [-0.100, -0.640, front + 0.008]
    for i, y in enumerate(spots):
        rotor("BladesRow%d" % (i + 1), name, (0, y, front - 0.032), 0.097, 0.028, ("engine", "ink"), 5, 24.0 + i, rot=(0, math.pi, 0), small=True)
    led = Model("LedRow", origin=(0, 0.660, 0.474), parent=name)
    led.box((0, 0.6595, 0.4735), (0.200, 0.010, 0.010), "led", 0.004, seg=2)
    led.build()


def tech_wheels(q, x, y, s):
    """Zeichen des Reihenkühlers: zwei große Räder und ein kleines dazwischen."""
    for dx, r in ((-0.62, 0.40), (0.62, 0.40), (0.0, 0.20)):
        yy = y - s * (0.40 - r)
        q.ink(circle(x + dx * s, yy, r * s, 18), "tint_light")
        q.ink(circle(x + dx * s, yy, r * s * 0.68, 18), "tint_dark", 2)
        q.ink(circle(x + dx * s, yy, r * s * 0.24, 8), "tint_light", 3)


# --- Kartons ------------------------------------------------------------------------------------

BAND = 0.0014                 # Dicke des Klebebands
EDGE = 0.0028                 # Luft zwischen Karton und Außenmaß für Band, Riemen und Aufdruck


class Carton(Model):
    """Karton wie in build_items.py (Deckelklappen, Klebeband, Griffmulden); foot stellt ihn auf eine Palette."""

    def __init__(self, name, size, tape=0.07, grips=(0.10, 0.034), foot=0.0, margin=0.0, flap=0.010, r=0.012):
        super().__init__(name)
        self.full, self.foot = size, foot
        self.w, self.h, self.d = size[0] - 2 * EDGE - margin * 2, size[1] - 2 * EDGE - foot, size[2] - 2 * EDGE - margin * 2
        w, h, d = self.w, self.h, self.d
        self.labels = []                                                       # je Name: x, y, z, Drehung um y, Breite
        body = block((w, h - flap, d), "tint", (0, -flap / 2, 0), r, 2)
        if grips:
            gy = h * 0.5 - max(0.035, min(0.24, h * 0.20))
            for s in (-1, 1):
                x0, x1 = sorted((s * (w / 2 - 0.018), s * w))
                cut(body, slab(rect(0, gy, *grips), "tint_dark", Z, Y, X, x0, x1, grips[1] * 0.499, 3), "DIFFERENCE")
            soften(body, 0.0025)
        self.skin([body])
        self.box((0, h / 2 - flap, 0), (w - 0.012, 0.008, d - 0.012), "tint_dark", 0.0)       # Schattenfuge unter den Klappen
        for s in (-1, 1):
            half = w / 2 - 0.0015
            lid = slab(rect(s * (half / 2 + 0.0015), 0, half, d), "tint", X, Z, Y, h / 2 - flap * 0.72, h / 2,
                       [r if (c > 0) == (s > 0) else 0.0 for c in (-1, 1, 1, -1)], 2)
            soften(lid, 0.0022, 1)
            self.skin([lid])
        self.band(tape, min(0.16, h * 0.42))

    def band(self, width, drop):
        """Klebeband längs über den Deckel und an beiden Stirnseiten herunter, Enden gezackt."""
        y, z, k = self.h / 2 + BAND / 2, self.d / 2 + BAND / 2, 0.004
        path = [(0, y - drop, -z), (0, y - k, -z), (0, y - k * 0.3, -z + k * 0.3), (0, y, -z + k)]
        path += [(0, b, -c) for _x, b, c in reversed(path)]
        ribbon(self, path, width, BAND, "tape")
        teeth = 7
        edge = [(width * (0.5 - (i + 0.5 * j) / teeth), -0.007 * j) for i in range(teeth) for j in (0, 1)] + [(-width / 2, 0)]
        for name, at in (("-z", -self.d / 2), ("+z", self.d / 2)):
            with self.on(name, (0, y - drop, at)) as q:
                q.plate(edge + [(-width / 2, 0.004), (width / 2, 0.004)], "tape", 0.0, BAND)

    def strap(self, x, width=0.026, mat="dark", bottom=None):
        """Umreifungsband an der Stelle x um Deckel, Vorder- und Rückseite; bottom: so tief reicht es."""
        t, k = EDGE - 0.0004, 0.010
        b, a, lo = self.h / 2 + t / 2, self.d / 2 + t / 2, -self.h / 2 - t / 2 if bottom is None else bottom
        loop = [(b, -a + k), (b, a - k), (b - k * 0.3, a - k * 0.3), (b - k, a), (lo + k, a), (lo + k * 0.3, a - k * 0.3), (lo, a - k),
                (lo, -a + k), (lo + k * 0.3, -a + k * 0.3), (lo + k, -a), (b - k, -a), (b - k * 0.3, -a + k * 0.3), (b, -a + k)]
        ribbon(self, [(x, y, z) for y, z in loop], width, t, mat)
        self.box((x, b, self.d * 0.22), (width * 1.25, EDGE * 0.9, 0.034), "steel", 0.0)

    def name_at(self, name, x, y, width):
        """Platz für den Namen des Gegenstands; das Spiel druckt ihn dort auf (items/item_visual.gd)."""
        at = tech.face(name, self._middle(name)) @ Vector((x, y, tech.PRINT * 2))
        n = Vector(tech.FACES[name][0]).cross(Vector(tech.FACES[name][1]))
        self.labels += [at.x, at.y + self.foot / 2, at.z, math.atan2(n.x, n.z), width]

    def lift(self):
        """Karton auf die Palette stellen; danach gelten die Koordinaten des ganzen Pakets."""
        bmesh.ops.translate(self.bm, verts=self.bm.verts, vec=(0, self.foot / 2, 0))
        return self

    def pallet(self, boards=5):
        """Holzpalette unter dem Karton."""
        w, h, d = self.full
        y, f = -h / 2, self.foot
        deck, block_h = 0.020, f - 0.040
        for k in range(boards):
            bw = w / (boards + 0.35 * (boards - 1))
            self.box((-w / 2 + bw / 2 + k * bw * 1.35, y + f - deck / 2, 0), (bw, deck, d), "wood", 0.0)
        for z in (-1, 0, 1):
            self.box((0, y + 0.010, z * (d / 2 - 0.045)), (w, 0.020, 0.090), "wood", 0.0)
            for x in (-1, 0, 1):
                self.box((x * (w / 2 - 0.055), y + 0.020 + block_h / 2, z * (d / 2 - 0.045)), (0.110, block_h, 0.090), "bark", 0.0)

    def build(self, angle=32.0):
        ob = super().build(angle)
        if self.labels:
            ob["labels"] = self.labels
        return ob

    def _middle(self, name):
        at = {"x": (self.w / 2, 0, 0), "y": (0, self.h / 2, 0), "z": (0, 0, self.d / 2)}[name[1]]
        return [v if name[0] == "+" else -v for v in at]

    def side(self, name):
        """Zeichenfläche auf einer Seite des Kartons."""
        return self.on(name, self._middle(name))


def shipping_marks(q, x, y, s, gap=1.5):
    tech.icon_this_way_up(q, x - s * gap, y, s)
    tech.icon_keep_dry(q, x, y, s * 0.95)
    tech.icon_fragile(q, x + s * gap, y, s)


def cartons():
    # Windmaschine: große Windlinien, als pustete es schon aus dem Karton
    c = Carton("karton_gale", (0.90, 0.94, 0.52))
    for name in ("+z", "-z"):
        with c.side(name) as q:
            icon_wind(q, 0.010, 0.040, 0.520)
            shipping_marks(q, 0.265, -0.375, 0.080)
        c.name_at(name, -0.170, -0.375, 0.44)
    for name in ("+x", "-x"):
        with c.side(name) as q:
            tech.icon_fan(q, 0, -0.080, 0.270)
        c.name_at(name, 0, -0.340, 0.42)
    with c.side("+y") as q:
        tech.sticker(q, 0.260, 0.03, 0.17, 0.13)
    c.build()

    # Mobiles Klimagerät: Schneeflocke und ein Schlauch, der sich um die Ecke schlängelt
    c = Carton("karton_portable", (0.50, 0.86, 0.68), 0.06)
    for name in ("+x", "-x"):
        with c.side(name) as q:
            tech.icon_snow(q, 0, 0.005, 0.300)
            shipping_marks(q, 0.170, -0.350, 0.074)
        c.name_at(name, 0, -0.235, 0.56)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            q.ink(rect(0, -0.040, 0.250, 0.330), r=0.050, seg=4)
            q.ink(rect(0, 0.066, 0.180, 0.044), "tint", 2, r=0.014)
            q.quads([(0, -0.056 - k * 0.030, 0.180, 0.014) for k in range(4)], "tint", 0.0012)
            strokes(q, [[(0.120, 0.050), (0.170, 0.056), (0.196, 0.090), (0.190, 0.140)]], 0.042)
            q.quads([(-0.082, -0.220, 0.036, 0.030), (0.082, -0.220, 0.036, 0.030)], "ink", 0.0006)
        c.name_at(name, 0, -0.330, 0.42)
    with c.side("+y") as q:
        tech.sticker(q, 0.145, 0.06, 0.13, 0.11)
    c.build()

    # Leise Säule: schmal, vornehm bedruckt, mit Riemen
    c = Carton("karton_inverter", (0.62, 1.52, 0.62), 0.05, None)
    for x in (-0.200, 0.200):
        c.strap(x)
    for name in ("+x", "-x"):
        with c.side(name) as q:
            q.ink(rect(0, 0.030, 0.190, 0.640), r=0.050, seg=5)
            q.ink(rect(0, 0.090, 0.076, 0.400), "tint", 2, r=0.037, seg=5)
            q.quads([(0, -0.050 + k * 0.040, 0.066, 0.012) for k in range(8)], "ink", 0.0018)
            q.quads([(-0.080 + k * 0.020, -0.215, 0.009, 0.120) for k in range(9)], "tint", 0.0012)
            shipping_marks(q, 0, -0.640, 0.090)
        c.name_at(name, 0, -0.460, 0.50)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            tech.icon_snow(q, 0, 0.080, 0.260)
            text(q, 0, -0.300, 0.030, "HUSHWIND", bold=0.14)
            tech.icon_fragile(q, 0, -0.600, 0.110)
    with c.side("+y") as q:
        tech.sticker(q, 0.105, -0.14, 0.13, 0.11)
    c.build()

    # Industriegerät: Haube auf einer Palette, Kantenschutz aus Holz
    c = Carton("karton_industrial", (1.22, 1.58, 0.84), 0.09, None, 0.120, 0.012)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            icon_paw(q, 0, 0.150, 0.620)
            shipping_marks(q, 0.0, -0.585, 0.130, 1.6)
        c.name_at(name, 0, -0.360, 0.80)
    for name in ("+x", "-x"):
        with c.side(name) as q:
            tech.icon_snow(q, 0, 0.200, 0.340)
            text(q, 0, -0.150, 0.110, "22KW")
            tech.icon_this_way_up(q, 0, -0.560, 0.140)
    with c.side("+y") as q:
        tech.sticker(q, 0.330, 0.0, 0.24, 0.18)
    for x in (-0.420, 0.420):
        c.strap(x, 0.034, bottom=-c.h / 2 - 0.018)
    c.lift()
    c.pallet(7)
    for sx in (-1, 1):                                                         # Kantenschutz
        for sz in (-1, 1):
            c.box((sx * (c.w / 2 - 0.018), c.foot / 2, sz * (c.d / 2 + 0.005)), (0.060, c.h - 0.060, 0.010), "card", 0.0)
            c.box((sx * (c.w / 2 + 0.005), c.foot / 2, sz * (c.d / 2 - 0.020)), (0.010, c.h - 0.060, 0.060), "card", 0.0)
    c.build()

    # Reihenkühler: Lattenverschlag um den schmalen Karton
    t = 0.018
    c = Carton("karton_row", (0.60, 1.60, 1.08), 0.05, None, 0.120, t + 0.028)
    for name in ("+x", "-x"):
        with c.side(name) as q:
            text(q, 0, 0.440, 0.090, "THIRD")
            text(q, 0, 0.315, 0.090, "WHEEL")
            shipping_marks(q, 0, -0.480, 0.110, 1.6)
        c.name_at(name, 0, -0.115, 0.80)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            tech.icon_snow(q, 0, 0.330, 0.250)
            tech.icon_fragile(q, 0, -0.430, 0.150)
    c.lift()
    c.pallet(5)
    w, h, d = c.full
    y0, y1 = -h / 2 + c.foot, h / 2
    for sx in (-1, 1):
        for sz in (-1, 1):
            c.box((sx * (w / 2 - 0.022), (y0 + y1) / 2, sz * (d / 2 - 0.022)), (0.044, y1 - y0, 0.044), "bark", 0.0)
        for y in (y0 + 0.055, 0.170, y1 - 0.055):
            c.box((sx * (w / 2 - t / 2), y, 0), (t, 0.085, d - 0.092), "wood", 0.0)
    for sz in (-1, 1):
        for y in (y0 + 0.055, 0.170, y1 - 0.055):
            c.box((0, y, sz * (d / 2 - t / 2)), (w - 0.092, 0.085, t), "wood", 0.0)
    for z in (-0.360, 0.0, 0.360):
        c.box((0, y1 - t / 2, z), (w - 0.092, t, 0.085), "wood", 0.0)
    c.build()


# --- Technik der nächsten Etappe ----------------------------------------------------------------

RACK_BASE, RACK_UNIT = 0.09, 0.04445


def coupling(p, c, mat, length=0.052):
    """Schnellkupplung nach hinten (+Z)."""
    x, y, z = c
    p.cyl((x, y, z + 0.010), 0.0105, 0.020, "steel", "z", seg=10, r=0.0)
    p.cyl((x, y, z + 0.027), 0.0135, 0.018, mat, "z", seg=12, r=0.0)
    p.cyl((x, y, z + length - 0.008), 0.0095, 0.016, "steel", "z", seg=10, r=0.0)


def coolant_manifold():
    """Kühlmittel-Verteiler fürs Rack: Vor- und Rücklauf mit zwölf Kupplungspaaren hinter den Servern."""
    p = Model("coolant_manifold")
    z, lo, hi = -0.425, RACK_BASE + 0.030, RACK_BASE + 41 * RACK_UNIT
    for x, mat in ((-0.030, "cold"), (0.060, "warm")):
        p.box((x, (lo + hi) / 2, z), (0.046, hi - lo, 0.046), "steel", 0.010, seg=2)
        for y in (lo, hi):
            p.box((x, y, z), (0.052, 0.018, 0.052), "ink", 0.006, seg=1)
        p.box((x, (lo + hi) / 2, z + 0.0234), (0.010, hi - lo - 0.060, 0.0022), mat, 0.0008, seg=1)
        for k in range(12):                                                    # Mitte eines 2-HE-Servers auf jeder dritten HE
            y = RACK_BASE + (3 * k + 4) * RACK_UNIT
            coupling(p, (x, y, z + 0.022), mat)
        # Entlüfter oben, Zulauf mit Hahn unten
        p.cyl((x, hi + 0.022, z), 0.011, 0.030, "copper", "y", seg=10, r=0.002)
        p.cyl((x, hi + 0.044, z), 0.0145, 0.016, "ink", "y", seg=12, r=0.003)
        s = -1 if x < 0 else 1
        pipe(p, [(x, lo + 0.030, z + 0.020), (x, lo + 0.030, z + 0.075), (x, 0.040 + 0.050, z + 0.075), (x + s * 0.02, 0.095, z + 0.075)], 0.015, "ink", 0.020, 10)
        p.box((x, lo + 0.030, z + 0.100), (0.012, 0.012, 0.030), mat, 0.003, seg=1)
        p.box((x, lo + 0.052, z + 0.114), (0.014, 0.056, 0.008), mat, 0.003, seg=1)
    for y in (0.36, 1.02, 1.70):                                               # Haltebügel an der Rückwand
        p.box((0.015, y, z - 0.030), (0.170, 0.034, 0.012), "frame", 0.003, seg=1)
        for x in (-0.030, 0.060):
            p.box((x, y, z), (0.058, 0.020, 0.054), "frame", 0.004, seg=1)
    with p.on("+z", (0.015, 1.02, z + 0.004)) as q:
        q.cyl((0, 0.120, -0.002), 0.008, 0.040, "steel", "z", seg=8, r=0.0)
        gauge(q, 0, 0.120, 0.024, 0.9)
    p.build()

    # Ein Schlauchpaar für einen Server; Höhe 0 ist die Mitte seines Einschubs
    p = Model("coolant_hoses")
    for x, x1, mat, bow in ((-0.030, -0.052, "cold", -0.016), (0.060, 0.082, "warm", -0.024)):
        a, b = Vector((x, 0, -0.349)), Vector((x1, 0, -0.262))
        p.tube(smooth_path([a, a + Vector((0, 0.002, 0.018)), (a + b) / 2 + Vector((0, bow, 0.002)), b - Vector((0, -0.002, 0.018)), b], 14), 0.0085, "ink", seg=8)
        p.cyl((x, 0, -0.353), 0.0120, 0.022, mat, "z", seg=12, r=0.003)
        p.cyl((x1, 0, -0.256), 0.0120, 0.022, mat, "z", seg=12, r=0.003)
        p.cyl((x1, 0, -0.243), 0.0085, 0.012, "steel", "z", seg=10, r=0.0)
    p.build()


def coolant_pump():
    """Pumpeneinheit: zwei Pumpen, Plattenwärmetauscher und Ausgleichsgefäß auf einem Rahmen. 1,30 × 1,45 × 0,72."""
    name = "coolant_pump"
    p = Model(name)
    w, d = 1.30, 0.72
    for z in (-1, 1):                                                          # Grundrahmen aus U-Profilen
        p.box((0, 0.085, z * (d / 2 - 0.030)), (w, 0.090, 0.060), "frame", 0.008, seg=1)
    for x in (-w / 2 + 0.030, 0.0, w / 2 - 0.030):
        p.box((x, 0.085, 0), (0.060, 0.080, d - 0.10), "frame", 0.006, seg=1)
    p.box((0, 0.128, 0), (w - 0.10, 0.010, d - 0.10), "steel", 0.0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.cyl((sx * (w / 2 - 0.075), 0.020, sz * (d / 2 - 0.045)), 0.034, 0.040, "tire", "y", seg=12, r=0.0)
    # Zwei Pumpen nebeneinander, Motor stehend, Spiralgehäuse unten
    for x in (-0.420, -0.110):
        p.box((x, 0.150, -0.060), (0.200, 0.036, 0.220), "ink", 0.006, seg=1)
        p.cyl((x, 0.215, -0.060), 0.105, 0.100, "cold", "y", seg=20, r=0.022)
        p.cyl((x, 0.280, -0.060), 0.060, 0.050, "steel", "y", seg=16, r=0.0)
        p.turned([(0.300, 0.0), (0.300, 0.086), (0.312, 0.092), (0.500, 0.092), (0.512, 0.086), (0.512, 0.0)], "enclosure", (x, 0, -0.060), "y", 20)
        for i in range(12):
            a = math.tau * i / 12
            p.box((x + 0.094 * math.cos(a), 0.406, -0.060 + 0.094 * math.sin(a)), (0.016, 0.170, 0.0055), "enclosure", 0.0, rot=(0, -a, 0))
        p.turned([(0.512, 0.0), (0.512, 0.090), (0.550, 0.086), (0.566, 0.060), (0.568, 0.0)], "ink", (x, 0, -0.060), "y", 20)
        p.box((x, 0.420, -0.170), (0.080, 0.070, 0.050), "ink", 0.008, seg=1)       # Klemmkasten
        flange(p, (x, 0.215, -0.180), 0.056, "z")
        p.cyl((x, 0.215, -0.205), 0.036, 0.060, "cold", "z", seg=14, r=0.0)
        pipe(p, [(x, 0.215, 0.030), (x, 0.215, 0.200), (x, 0.760, 0.200)], 0.030, "cold", 0.070, 12)
        flange(p, (x, 0.600, 0.200), 0.052, "y")
        p.cyl((x, 0.660, 0.200), 0.044, 0.070, "steel", "y", seg=12, r=0.008)       # Absperrklappe
        p.rod((x, 0.660, 0.200), (x, 0.660, 0.290), 0.009, "steel", seg=8, r=0.0)
        p.box((x, 0.690, 0.290), (0.020, 0.110, 0.014), "tape", 0.005, seg=1)
    pipe(p, [(-0.560, 0.215, -0.232), (0.160, 0.215, -0.232), (0.160, 0.420, -0.232), (0.160, 0.420, -0.050), (0.290, 0.420, -0.050)], 0.036, "cold", 0.070, 12)   # Sammler saugseitig
    pipe(p, [(-0.545, 0.780, 0.200), (0.080, 0.780, 0.200), (0.080, 1.330, 0.200), (0.080, 1.330, -0.300)], 0.036, "cold", 0.080, 14)       # Sammler druckseitig
    p.cyl((-0.545, 0.780, 0.200), 0.044, 0.030, "steel", "x", seg=16, r=0.004)
    flange(p, (0.080, 1.330, -0.300), 0.066, "z")
    p.cyl((-0.560, 0.215, -0.232), 0.044, 0.030, "steel", "x", seg=12, r=0.004)
    # Plattenwärmetauscher: Plattenpaket zwischen zwei Druckplatten mit Zugstangen
    x0 = 0.300
    for x, t, mat in ((x0, 0.030, "bezel"), (x0 + 0.265, 0.030, "bezel")):
        plate = slab(rect(0.010, 0.500, 0.300, 0.720), mat, Z, Y, X, x - t / 2, x + t / 2, 0.030, 3)
        soften(plate, 0.004)
        p.skin([plate])
    for k in range(15):
        p.box((x0 + 0.027 + k * 0.0150, 0.500, 0.010), (0.0092, 0.650, 0.250), "steel" if k % 2 else "engine", 0.0)
    for z in (-0.115, 0.135):
        for y in (0.190, 0.500, 0.810):
            p.rod((x0 - 0.045, y, z), (x0 + 0.310, y, z), 0.0085, "steel", seg=6, r=0.0)
            p.cyl((x0 + 0.290, y, z), 0.018, 0.018, "ink", "x", seg=6, r=0.0)
            p.cyl((x0 - 0.026, y, z), 0.018, 0.018, "ink", "x", seg=6, r=0.0)
    p.cyl((0.268, 0.420, -0.050), 0.050, 0.034, "steel", "x", seg=16, r=0.0)
    p.cyl((0.268, 0.740, 0.080), 0.048, 0.034, "steel", "x", seg=16, r=0.0)
    p.box((0.4330, 0.150, 0.010), (0.300, 0.040, 0.260), "ink", 0.004, seg=1)
    # Rücklauf vom Rack (warm) in den Tauscher
    pipe(p, [(0.285, 0.740, 0.080), (0.225, 0.740, 0.080), (0.225, 1.250, 0.080), (0.225, 1.250, -0.300)], 0.034, "warm", 0.070, 12)
    flange(p, (0.225, 1.250, -0.300), 0.060, "z")
    # Ausgleichsgefäß
    c = (0.520, 0, 0.205)
    p.turned([(0.900, 0.0), (0.905, 0.060), (0.930, 0.105), (0.980, 0.122), (1.300, 0.122), (1.350, 0.105), (1.375, 0.060), (1.380, 0.0)], "warm", c, "y", 20)
    p.torus((0.520, 1.140, 0.205), 0.1225, 0.0050, "white", "y", 24, 3)
    p.cyl((0.520, 1.400, 0.205), 0.018, 0.050, "steel", "y", seg=10, r=0.002)
    p.box((0.520, 0.890, 0.205), (0.160, 0.024, 0.160), "ink", 0.004, seg=1)
    for sx in (-1, 1):
        p.rod((0.520 + sx * 0.060, 0.130, 0.225), (0.520 + sx * 0.060, 0.890, 0.225), 0.014, "frame", seg=8, r=0.0)
    # Schaltschrank vorn links auf Stützen
    for x in (-0.560, -0.080):
        p.box((x, 0.560, -0.310), (0.036, 0.860, 0.036), "frame", 0.006, seg=1)
    p.box((-0.320, 1.070, -0.290), (0.580, 0.420, 0.130), "bezel", 0.018, seg=3)
    with p.on("-z", (-0.320, 1.070, -0.355)) as q:
        q.plate(rect(0, 0, 0.530, 0.370), "white", -0.002, 0.0050, r=0.014)
        with q.placed(Matrix.Translation((0, 0, 0.0050))) as f:
            f.plate(rect(-0.120, 0.050, 0.230, 0.190), "ink", 0.0, 0.0050, r=0.010)
            with f.placed(Matrix.Translation((-0.120, 0.050, 0.0050))) as s:   # Schema: Pumpe, Rack, Kreislauf
                strokes(s, [[(-0.080, -0.050), (-0.080, 0.050), (0.070, 0.050)]], 0.007, "warm")
                strokes(s, [[(-0.080, -0.050), (0.070, -0.050)]], 0.007, "cold", 2)
                s.ink(circle(-0.080, 0.0, 0.024, 16), "coolant", 3)
                s.ink(rect(0.078, 0.0, 0.040, 0.130), "engine", 3, r=0.005)
                s.quads([(0.078, -0.045 + k * 0.022, 0.028, 0.010) for k in range(5)], "ink", 0.0026)
            gauge(f, 0.065, 0.100, 0.040, 1.2)
            gauge(f, 0.175, 0.100, 0.040, 2.0)
            for k, mat in enumerate(("led", "tape", "rear")):
                f.turned([(0.0, 0.0), (0.0, 0.018), (0.006, 0.018), (0.010, 0.012), (0.011, 0.0)], mat, (0.055 + k * 0.050, 0.0, 0), seg=14)
            f.cyl((0.105, -0.095, 0.010), 0.030, 0.020, "ink", "z", seg=18, r=0.003)
            f.box((0.105, -0.095, 0.022), (0.009, 0.052, 0.006), "white", 0.001, rot=(0, 0, 0.7), seg=1)
            text(f, -0.112, -0.108, 0.030, "COLD FEET")
    p.build()


def immersion_tank():
    """Tank für Immersionskühlung mit durchsichtigem Deckel, in dem Server baden. 2,10 × 1,12 × 0,98."""
    name = "immersion_tank"
    p = Model(name)
    w, d, y0, rim = 2.00, 0.90, 0.130, 0.960
    for sx in (-1, 0, 1):                                                      # Füße
        for sz in (-1, 1):
            p.cyl((sx * 0.86, 0.035, sz * 0.36), 0.045, 0.070, "tire", "y", seg=12, r=0.0)
            p.cyl((sx * 0.86, 0.095, sz * 0.36), 0.026, 0.080, "steel", "y", seg=10, r=0.0)
    p.box((0, 0.125, 0), (w - 0.10, 0.050, d - 0.08), "ink", 0.010, seg=1)
    tub = block((w, rim - y0, d), "bezel", (0, (rim + y0) / 2, 0), 0.045, 4)
    cut(tub, slab(rect(0, 0, w - 0.130, d - 0.130), "steel", X, Z, Y, 0.230, 1.2, 0.040, 4), "DIFFERENCE")
    for x in (-0.500, 0.500):                                                  # Sichtfenster vorn
        cut(tub, slab(rect(x, 0.560, 0.700, 0.380), "ink", X, Y, Z, -0.6, -d / 2 + 0.10, 0.080, 5), "DIFFERENCE")
    soften(tub, 0.006)
    p.skin([tub])
    # Rand mit Dichtung
    frame = slab(rect(0, 0, w + 0.040, d + 0.040), "white", X, Z, Y, rim - 0.022, rim + 0.012, 0.055, 5)
    cut(frame, slab(rect(0, 0, w - 0.140, d - 0.140), "ink", X, Z, Y, 0.5, 1.5, 0.036, 4), "DIFFERENCE")
    soften(frame, 0.007)
    p.skin([frame])
    for x in (-0.500, 0.500):                                                  # Fensterrahmen mit Schrauben
        bezel = slab(rect(x, 0.560, 0.780, 0.460), "white", X, Y, Z, -d / 2 - 0.012, -d / 2 + 0.010, 0.110, 5)
        cut(bezel, slab(rect(x, 0.560, 0.690, 0.370), "white", X, Y, Z, -0.7, 0.0, 0.076, 5), "DIFFERENCE")
        soften(bezel, 0.005)
        p.skin([bezel])
        with p.on("-z", (x, 0.560, -d / 2 - 0.012)) as q:
            for a, b in ((-0.300, 0.207), (0.0, 0.207), (0.300, 0.207), (-0.300, -0.207), (0.0, -0.207), (0.300, -0.207), (-0.367, 0), (0.367, 0)):
                q.cyl((a, b, 0.0015), 0.0085, 0.0050, "steel", "z", seg=6, r=0.0)
    # Server hochkant im Bad: Gehäuse, Leisten, Leuchten, oben Griffe und Kabel
    for k in range(12):
        x = -0.836 + k * 0.152
        if k in (4, 9):                                                        # zwei Plätze sind noch frei
            continue
        p.box((x, 0.500, 0.0), (0.086, 0.500, 0.640), "engine" if k % 3 else "bezel", 0.008, seg=1)
        p.box((x, 0.752, 0.0), (0.092, 0.012, 0.660), "frame", 0.0)
        with p.on("+y", (x, 0.758, 0)) as q:
            for y in (-0.270, 0.270):
                q.tube([(-0.024, y, 0.0), (-0.024, y, 0.026), (0.024, y, 0.026), (0.024, y, 0.0)], 0.0045, "white", seg=6)
            q.quads([(-0.020, -0.200 + j * 0.026, 0.012, 0.014) for j in range(7)], "led", 0.0006)
            q.quads([(0.016, -0.110, 0.026, 0.200), (0.0, 0.110, 0.056, 0.160)], "ink", 0.0006)
        with p.on("-z", (x, 0.500, -0.320)) as q:
            q.quads([(0, 0.180 - j * 0.042, 0.058, 0.018) for j in range(8)], "ink", 0.0006)
            q.quads([(-0.022, -0.190, 0.010, 0.010), (-0.004, -0.190, 0.010, 0.010)], "led", 0.0006)
        p.tube(smooth_path([(x, 0.750, 0.230), (x, 0.850, 0.260), (x + 0.02, 0.890, 0.330), (x + 0.02, 0.800, 0.372)], 7), 0.0085, ("cold", "tape", "warm")[k % 3], seg=5)
    p.box((0, 0.800, 0.372), (w - 0.200, 0.040, 0.022), "ink", 0.004, seg=1)             # Kabelkanal
    # Rohre an der rechten Stirnseite, Ablasshahn links
    for z, mat, y in ((-0.180, "cold", 0.300), (0.180, "warm", 0.740)):
        p.cyl((w / 2 + 0.020, y, z), 0.044, 0.060, mat, "x", seg=16, r=0.0)
        flange(p, (w / 2 + 0.040, y, z), 0.062, "x", t=0.014)
    p.rod((-w / 2 + 0.010, 0.235, 0), (-w / 2 - 0.040, 0.235, 0), 0.018, "copper", seg=10, r=0.003)
    p.box((-w / 2 - 0.030, 0.265, 0), (0.012, 0.018, 0.076), "warm", 0.005, seg=1)
    # Anzeige und Schriftzug zwischen und unter den Fenstern
    with p.on("-z", (0, 0.560, -d / 2)) as q:
        q.plate(rect(0, 0.060, 0.150, 0.200), "ink", -0.004, 0.0080, r=0.020)
        with q.placed(Matrix.Translation((0, 0.060, 0.0080))) as f:
            digits(f, 0, 0.046, 0.050, "28", layer=1)
            f.quads([(0, -0.012, 0.100, 0.008), (0, -0.032, 0.100, 0.008), (0, -0.052, 0.100, 0.008)], "engine", 0.0007)
            f.quads([(-0.010, -0.012, 0.080, 0.008), (-0.024, -0.032, 0.052, 0.008), (-0.018, -0.052, 0.064, 0.008)], "coolant", 0.0014)
        text(q, 0, -0.340, 0.056, "HOT TUB", "white")
    with p.on("+x", (w / 2, 0.520, 0)) as q:
        q.plate(rect(0, 0, 0.260, 0.180), "tape", -0.002, 0.0020, r=0.014)
        with q.placed(Matrix.Translation((0, 0, 0.0020))) as f:
            text(f, 0, 0.040, 0.036, "NO")
            text(f, 0, -0.030, 0.036, "DIVING")
    for x in (-0.640, 0.640):                                                  # Scharniere hinten
        p.cyl((x, rim + 0.022, d / 2 + 0.024), 0.014, 0.160, "steel", "x", seg=12, r=0.002)
        p.box((x, rim - 0.010, d / 2 + 0.026), (0.150, 0.060, 0.012), "steel", 0.003, seg=1)
    p.build()

    bath = Model("TankLiquid", origin=(0, 0.860, 0), parent=name)              # Kühlflüssigkeit: Oberfläche und Fenster
    with bath.on("+y", (0, 0.860, 0)) as q:
        q.ink(rect(0, 0, w - 0.134, d - 0.134), "coolant", 0, r=0.038, seg=4)
    for x in (-0.500, 0.500):
        with bath.on("-z", (x, 0.560, -d / 2 + 0.030)) as q:
            q.ink(rect(0, 0, 0.704, 0.384), "coolant", 0, r=0.080, seg=6)
    bath.build()

    lid = Model("TankLid", origin=(0, rim + 0.022, d / 2 + 0.024), parent=name)
    y = rim + 0.030
    edge = slab(rect(0, 0, w + 0.020, d + 0.020), "white", X, Z, Y, y - 0.016, y + 0.016, 0.050, 5)
    cut(edge, slab(rect(0, 0, w - 0.100, d - 0.100), "white", X, Z, Y, 0.5, 1.5, 0.034, 4), "DIFFERENCE")
    soften(edge, 0.006)
    lid.skin([edge])
    lid.box((0, y, 0), (0.046, 0.026, d - 0.090), "white", 0.006, seg=1)
    for sx in (-1, 1):
        lid.box((sx * (w / 4 - 0.007), y, 0), (w / 2 - 0.070, 0.010, d - 0.090), "glass", 0.0)
        x = sx * 0.500
        lid.tube([(x - 0.090, y + 0.010, -0.418), (x - 0.090, y + 0.052, -0.424), (x + 0.090, y + 0.052, -0.424), (x + 0.090, y + 0.010, -0.418)], 0.0100, "ink", seg=8)
    lid.build()


def chiller():
    """Kaltwassersatz fürs Dach oder den Hof: V-Register unter drei Ventilatoren. 3,60 × 2,25 × 1,60."""
    name = "chiller"
    p = Model(name)
    w, d, y0, deck = 3.60, 1.50, 0.140, 2.020
    for z in (-1, 1):                                                          # Rahmen
        p.box((0, 0.200, z * (d / 2 - 0.05)), (w, 0.140, 0.100), "frame", 0.012, seg=1)
        p.box((0, deck - 0.030, z * (d / 2 - 0.03)), (w, 0.100, 0.060), "enclosure", 0.012, seg=1)
    for x in (-w / 2 + 0.05, w / 2 - 0.05):
        p.box((x, 0.200, 0), (0.100, 0.130, d - 0.10), "frame", 0.010, seg=1)
    for x in (-1.50, -0.30, 0.30, 1.50):
        for z in (-1, 1):
            p.box((x, 0.070, z * (d / 2 - 0.05)), (0.180, 0.140, 0.160), "tire", 0.012, seg=1)
    p.box((0, deck, 0), (w - 0.02, 0.060, d - 0.06), "enclosure", 0.012, seg=1)
    left = -w / 2 + 0.62                                                       # links Schaltschrank, rechts drei V-Felder
    p.box((left / 2 - w / 4, (deck + 0.27) / 2, 0), (0.600, deck - 0.27, d - 0.06), "enclosure", 0.022, seg=2)
    with p.on("-z", (-w / 2 + 0.31, 0, -(d - 0.06) / 2)) as q:
        for y, h in ((1.420, 0.920), (0.590, 0.560)):
            q.plate(rect(0, y, 0.500, h), "trim", -0.002, 0.0160, r=0.022)
            q.box((0.205, y, 0.028), (0.024, 0.150, 0.020), "ink", 0.006, seg=1)
        with q.placed(Matrix.Translation((0, 0, 0.0160))) as f:
            f.plate(rect(-0.040, 1.680, 0.260, 0.160), "ink", 0.0, 0.0080, r=0.014)
            with f.placed(Matrix.Translation((0, 0, 0.0080))) as s:
                digits(s, -0.080, 1.680, 0.090, "09", layer=1)
                tech.icon_snow(s, 0.040, 1.680, 0.070)
                s.ink(rect(0.040, 1.680, 0.084, 0.084), "cold", 0.5, r=0.014)
            for k, mat in enumerate(("led", "tape", "rear")):
                f.turned([(0.0, 0.0), (0.0, 0.024), (0.010, 0.024), (0.016, 0.014), (0.017, 0.0)], mat, (-0.130 + k * 0.080, 1.520, 0), seg=14)
            tech.bolt(f, -0.030, 1.240, 0.200, "tape")
            f.quads([(-0.020, 0.420 + k * 0.040, 0.360, 0.018) for k in range(8)], "ink", 0.0007)
    with p.on("-x", (-w / 2 + 0.010, 0, 0)) as q:
        q.plate(rect(0, 1.120, 1.240, 1.500), "bezel", -0.002, 0.0080, r=0.030)
        with q.placed(Matrix.Translation((0, 0, 0.0080))) as f:
            text(f, 0, 1.480, 0.170, "BRRR", "trim")
            tech.icon_snow(f, 0, 0.980, 0.500)
    # V-Register: schräge Lamellenpakete, dazwischen sitzen oben die Ventilatoren
    bay = (w / 2 - 0.04 - left) / 3
    for k in range(3):
        x = left + bay * (k + 0.5)
        for s in (-1, 1):
            with p.placed(Matrix.Translation((x, 1.130, s * 0.440)) @ Matrix.Rotation(s * 0.300, 4, "X")) as q:
                q.box((0, 0, 0), (bay - 0.050, 1.640, 0.080), "engine", 0.006, seg=1)
                with q.on("-z" if s < 0 else "+z", (0, 0, s * 0.040)) as f:
                    f.quads([(-bay / 2 + 0.055 + i * 0.0445, 0, 0.018, 1.560) for i in range(int((bay - 0.09) / 0.0445))], "rack_dark", 0.0008)
                    for y in (-0.500, 0.0, 0.500):
                        f.box((0, y, 0.004), (bay - 0.060, 0.026, 0.012), "steel", 0.0)
        p.box((x + bay / 2, 1.130, 0), (0.050, 1.740, d - 0.08), "enclosure", 0.010, seg=1) if k < 2 else None
        ring(p, (x, deck + 0.100, 0), 0.420, 0.445, 0.180, "trim", "y", 30)
        with p.on("+y", (x, deck + 0.031, 0)) as q:
            q.ink(circle(0, 0, 0.425, 28))
        guard(p, (x, deck + 0.186, 0), 0.430, "ink", 4, 10, 0.030, 0.0065, "y", 1, 28)
        p.cyl((x, deck + 0.070, 0), 0.080, 0.070, "frame", "y", seg=16, r=0.0)
    p.box((w / 2 - 0.030, 1.130, 0), (0.060, 1.740, d - 0.06), "enclosure", 0.012, seg=1)
    # Unterbau rechts: zwei Verdichter, Verdampferrohr, Kupferleitungen
    evap = left + 0.10
    p.cyl(((evap + w / 2 - 0.10) / 2, 0.480, 0), 0.155, w / 2 - 0.10 - evap, "ink", "x", seg=22, r=0.040)
    for z, mat in ((-0.110, "cold"), (0.110, "warm")):                          # Anschlüsse an der Stirnseite
        pipe(p, [(w / 2 - 0.300, 0.480, z), (w / 2 + 0.050, 0.480, z)], 0.055, mat, 0.02, 16)
        flange(p, (w / 2 + 0.056, 0.480, z), 0.086, "x", bolts=6, t=0.020)
    for k in range(2):
        x = left + 0.45 + k * 1.10
        for z in (-0.500,):
            p.turned([(0.270, 0.0), (0.270, 0.120), (0.290, 0.130), (0.560, 0.130), (0.620, 0.100), (0.640, 0.040), (0.640, 0.0)], "ink", (x, 0, z), "y", 20)
            pipe(p, [(x, 0.630, z), (x, 0.760, z), (x + 0.260, 0.760, z), (x + 0.260, 0.480, -0.100)], 0.018, "copper", 0.060, 8)
            pipe(p, [(x - 0.120, 0.400, z), (x - 0.260, 0.400, z), (x - 0.260, 0.480, -0.100)], 0.024, "copper", 0.060, 8)
    p.build()
    for k in range(3):
        rotor("BladesChiller%d" % (k + 1), name, (left + bay * (k + 0.5), deck + 0.130, 0), 0.400, 0.085, ("engine", "ink"), 4, 7.0 + k * 0.6, UP)


def cooling_tower():
    """Kompakter Kühlturm mit Lamellen und Ventilator auf dem Dach. 3,30 × 4,95 × 3,30 (Leiter bis 3,75 hinten)."""
    name = "cooling_tower"
    p = Model(name)
    a = 3.00
    for sx in (-1, 1):                                                         # Betonsockel und Stahlfüße
        for sz in (-1, 1):
            p.box((sx * 1.25, 0.150, sz * 1.25), (0.560, 0.300, 0.560), "concrete", 0.030, seg=1)
            p.box((sx * 1.25, 0.440, sz * 1.25), (0.180, 0.320, 0.180), "frame", 0.012, seg=1)
    for s in (-1, 1):
        p.box((s * 1.25, 0.560, 0), (0.140, 0.120, a - 0.30), "frame", 0.012, seg=1)
        p.box((0, 0.560, s * 1.25), (a - 0.30, 0.120, 0.140), "frame", 0.012, seg=1)
    # Becken
    p.box((0, 0.840, 0), (a + 0.24, 0.480, a + 0.24), "bezel", 0.050, seg=2)
    p.box((0, 1.075, 0), (a + 0.32, 0.070, a + 0.32), "enclosure", 0.024, seg=2)
    # Lufteinlass: dunkler Kern, Eckpfosten, angestellte Lamellen rundum
    y0, y1 = 1.10, 2.62
    p.box((0, (y0 + y1) / 2, 0), (a - 0.34, y1 - y0, a - 0.34), "ink", 0.0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * (a / 2 - 0.09), (y0 + y1) / 2, sz * (a / 2 - 0.09)), (0.180, y1 - y0 + 0.04, 0.180), "enclosure", 0.020, seg=1)
    for i in range(4):
        with p.placed(Matrix.Rotation(i * math.pi / 2, 4, "Y")) as q:
            for k in range(9):
                y = y0 + 0.090 + k * 0.167
                q.box((0, y, a / 2 - 0.075), (a - 0.360, 0.022, 0.150), "lining", 0.0, rot=(0.50, 0, 0))
            q.box((0, (y0 + y1) / 2, a / 2 - 0.060), (0.070, y1 - y0, 0.120), "enclosure", 0.010, seg=1)
    # Oberteil mit Sicken, Dachplatte
    p.box((0, 3.120, 0), (a + 0.060, 1.060, a + 0.060), "enclosure", 0.040, seg=2)
    for i in range(4):
        with p.placed(Matrix.Rotation(i * math.pi / 2, 4, "Y")) as q:
            for x in (-1.20, -0.80, -0.40, 0.0, 0.40, 0.80, 1.20):
                if i in (0, 2) and abs(x) < 1.0:
                    continue
                q.box((x, 3.120, a / 2 + 0.032), (0.090, 0.860, 0.036), "enclosure", 0.014, seg=1)
    p.box((0, 3.665, 0), (a + 0.260, 0.080, a + 0.260), "white", 0.026, seg=2)
    for i, words in ((0, "COOL"), (2, "COOL")):                                # Beschriftung vorn und hinten
        with p.placed(Matrix.Rotation(i * math.pi / 2, 4, "Y")) as q:
            with q.on("+z", (0, 3.120, a / 2 + 0.030)) as f:
                f.plate(rect(0, 0, 2.00, 0.760), "white", -0.004, 0.020, r=0.060)
                with f.placed(Matrix.Translation((0, 0, 0.0200)) @ Matrix.Diagonal((1, 1, 5, 1))) as t:
                    text(t, 0.250, 0.110, 0.300, words)
                    text(t, 0.250, -0.200, 0.120, "STORY")
                    tech.icon_snow(t, -0.690, 0.0, 0.480)
    # Ventilatorkamin: unten weit, Taille, oben ausgestellt, mit Rippen
    prof = [(3.700, 1.180), (3.760, 1.160), (4.050, 1.090), (4.350, 1.070), (4.760, 1.130), (4.800, 1.165), (4.830, 1.150), (4.800, 1.075), (4.350, 1.020), (4.050, 1.040), (3.700, 1.110)]
    p.turned(prof, "lining", (0, 0, 0), "y", 32)
    p.torus((0, 4.350, 0), 1.072, 0.018, "bezel", "y", 32, 4)
    p.cyl((0, 3.720, 0), 1.12, 0.030, "ink", "y", seg=32, r=0.0)
    p.cyl((0, 4.020, 0), 0.200, 0.600, "frame", "y", seg=16, r=0.0)
    for i in range(4):
        t = math.pi / 4 + i * math.pi / 2
        p.box((0.60 * math.cos(t), 4.080, 0.60 * math.sin(t)), (0.880, 0.070, 0.050), "frame", 0.0, rot=(0, -t, 0))
    guard(p, (0, 4.800, 0), 1.120, "ink", 4, 12, 0.070, 0.0130, "y", 1, 32)
    # Geländer auf dem Dach
    g = a / 2 + 0.060
    for i in range(4):
        with p.placed(Matrix.Rotation(i * math.pi / 2, 4, "Y")) as q:
            for x in (-g, -g / 3, g / 3):
                q.rod((x, 3.690, g), (x, 4.520, g), 0.020, "tape", seg=6, r=0.0)
            for y in (4.110, 4.520):
                if i == 1:                                                     # Durchgang zur Leiter
                    q.rod((-g, y, g), (-g / 3, y, g), 0.020, "tape", seg=6, r=0.0)
                    q.rod((g / 3, y, g), (g, y, g), 0.020, "tape", seg=6, r=0.0)
                else:
                    q.rod((-g, y, g), (g, y, g), 0.020, "tape", seg=6, r=0.0)
    # Leiter mit Rückenschutz an der rechten Seite (+X)
    lx = a / 2 + 0.300
    for z in (-0.230, 0.230):
        p.rod((lx, 0.300, z), (lx, 4.520, z), 0.024, "tape", seg=8, r=0.0)
        for y in (0.700, 2.700, 3.660):
            p.rod((a / 2, y, z), (lx, y, z), 0.016, "tape", seg=6, r=0.0)
    for k in range(13):
        p.rod((lx, 0.480 + k * 0.300, -0.230), (lx, 0.480 + k * 0.300, 0.230), 0.014, "steel", seg=6, r=0.0)
    hoop = [(lx + 0.62 * math.sin(t), 0.36 * -math.cos(t) * (0.64 + 0.36 * math.sin(t))) for t in [math.pi * i / 8 for i in range(9)]]
    for y in (2.300, 2.950, 3.600, 4.250):
        p.tube([(x, y, z) for x, z in hoop], 0.014, "tape", seg=5)
    for i in (2, 4, 6):
        p.rod((hoop[i][0], 2.300, hoop[i][1]), (hoop[i][0], 4.250, hoop[i][1]), 0.012, "tape", seg=5, r=0.0)
    # Rohre an der linken Seite: warmes Wasser hinauf, kaltes aus dem Becken
    pipe(p, [(-1.900, 0.0, 0.550), (-1.900, 3.150, 0.550), (-1.500, 3.150, 0.550)], 0.110, "warm", 0.220, 16)
    pipe(p, [(-1.900, 0.0, -0.350), (-1.900, 0.780, -0.350), (-1.560, 0.780, -0.350)], 0.130, "cold", 0.220, 16)
    flange(p, (-1.900, 1.350, 0.550), 0.170, "y", bolts=8, t=0.040)
    flange(p, (-1.565, 3.150, 0.550), 0.170, "x", bolts=8, t=0.040)
    flange(p, (-1.660, 0.780, -0.350), 0.190, "x", bolts=8, t=0.040)
    valve(p, (-1.840, 0.860, -0.350), 0.170, "y", "tape")
    for y in (1.900, 2.700):
        p.box((-1.700, y, 0.550), (0.420, 0.060, 0.080), "frame", 0.008, seg=1)
    for z in (0.550, -0.350):
        p.box((-1.900, 0.050, z), (0.460, 0.100, 0.460), "concrete", 0.020, seg=1)
    # Schaltkasten vorn
    p.box((0.900, 0.840, a / 2 + 0.190), (0.420, 0.420, 0.160), "enclosure", 0.024, seg=2)
    with p.on("+z", (0.900, 0.840, a / 2 + 0.270)) as q:
        with q.placed(Matrix.Diagonal((1, 1, 4, 1))) as t:
            t.ink([(-0.110, -0.090), (0.110, -0.090), (0.0, 0.100)], "tape", 1, r=0.020)
            tech.bolt(t, 0, -0.025, 0.120, "ink", 2)
    p.build()
    rotor("BladesTower", name, (0, 4.420, 0), 1.000, 0.210, ("engine", "ink"), 6, 4.2, UP, 0.0030)


stage = lib.Stage("SWF_Cooling", "cooling.glb", "Cooling")
fan_gale()
ac_portable()
ac_inverter()
ac_industrial()
ac_row()
cartons()
coolant_manifold()
coolant_pump()
immersion_tank()
chiller()
cooling_tower()
tech.shelve()
result = stage.finish()
print("COOLING", {k: v for k, v in result.items() if k != "parts"})
