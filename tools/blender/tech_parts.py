"""Bausteine für Technik und Gegenstände (build_items.py, build_rack.py, build_power.py).

Ergänzt swf_lib um das, was nur kleine Geräte brauchen: gedrehte Unterbaugruppen, Drehkörper
um beliebige Achsen, Aufdrucke (Icons, Aufkleber) und Lüfter. Koordinaten wie überall: Y oben,
Meter. Aufdrucke liegen in einer Fläche mit x nach rechts, y nach oben, z zum Betrachter.
"""

import math
from contextlib import contextmanager

import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import swf_lib as lib
from swf_lib import X, Y, Z, prism, rounded, to_object

PRINT = 0.0006                # Abstand je Lage von Aufdrucken und Aufklebern (flache Formen ohne Rand)

# Fläche -> (rechts, oben) für jemanden, der davorsteht; die Normale ist rechts × oben
FACES = {"+x": ((0, 0, -1), Y), "-x": (Z, Y), "+z": (X, Y), "-z": ((-1, 0, 0), Y),
         "+y": (X, (0, 0, -1)), "-y": (X, Z)}
TURN = {"x": Matrix.Identity(4), "y": Matrix.Rotation(math.pi / 2, 4, "Z"), "z": Matrix.Rotation(-math.pi / 2, 4, "Y")}


def face(name, at):
    u, v = (Vector(a) for a in FACES[name])
    m = Matrix((u, v, u.cross(v))).transposed().to_4x4()
    m.translation = Vector(at)
    return m


def circle(x, y, r, n=18, start=0.0):
    return [(x + r * math.cos(start + math.tau * k / n), y + r * math.sin(start + math.tau * k / n)) for k in range(n)]


def rect(x, y, w, h):
    return [(x - w / 2, y - h / 2), (x + w / 2, y - h / 2), (x + w / 2, y + h / 2), (x - w / 2, y + h / 2)]


def block(size, mat, c=(0, 0, 0), r=0.01, seg=2):
    """Gerundeter Quader als Objekt, z. B. für Boolesche Schnitte; danach mit Model.skin übernehmen."""
    return to_object(Model("tmp").box(c, size, mat, r, seg=seg).bm, None)


def slab(poly, mat, u, v, w, w0, w1, r=0.0, seg=5):
    """Ausgezogener Umriss als Objekt (Schnittkörper oder Blech)."""
    return to_object(prism(rounded(poly, r, seg), u, v, w, w0, w1), mat)


def soften(ob, width=0.004, segments=2):
    """Wie lib.soften, aber die neuen Flächen erben das Material ihrer Nachbarn (statt „paint“)."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    before = BVHTree.FromBMesh(bm)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0003)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0003)
    edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(55)]
    bmesh.ops.bevel(bm, geom=edges, offset=width, segments=segments, profile=0.5, affect="EDGES", clamp_overlap=False, material=-1)
    for v in bm.verts:                                                         # überschießende Ecken zurücksetzen
        near, _n, _i, dist = before.find_nearest(v.co)
        if near is not None and dist > width * 1.2:
            v.co = near
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0001)
    bm.to_mesh(ob.data)
    bm.free()


class Model(lib.Part):
    """Part mit Unterbaugruppen und Aufdrucken."""

    @contextmanager
    def placed(self, xf):
        """Unterbaugruppe in eigenen Koordinaten bauen und danach an ihren Platz setzen."""
        sub = Model("tmp")
        yield sub
        self.merge(sub.bm, None, xf)

    def on(self, name, at):
        """Auf eine Fläche zeichnen: x rechts, y oben, z zum Betrachter."""
        return self.placed(face(name, at))

    def turned(self, profile, mat, c=(0, 0, 0), axis="z", seg=24):
        """Drehkörper um die Achse durch c; profile: [(Weg auf der Achse, Radius)]."""
        with self.placed(Matrix.Translation(Vector(c)) @ TURN[axis]) as q:
            q.lathe(profile, mat, seg=seg)
        return self

    def torus(self, c, ring, tube, mat, axis="z", seg=28, sides=8, start=0.0):
        prof = [(tube * math.sin(start + math.tau * k / sides), ring + tube * math.cos(start + math.tau * k / sides)) for k in range(sides)]
        return self.turned(prof, mat, c, axis, seg)

    def ink(self, poly, mat="ink", layer=1, r=0.0, seg=2):
        """Aufdruck: flache Form ohne Rand; höhere Lagen liegen über den niedrigeren."""
        bm = bmesh.new()
        bm.faces.new([bm.verts.new((*p, PRINT * layer)) for p in rounded(poly, r, seg)])
        bm.normal_update()
        if bm.faces[:][0].normal.z < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        return self.merge(bm, mat)

    def plate(self, poly, mat, z0=0.0, z1=0.002, r=0.0, seg=3):
        """Flache Form in der x-y-Ebene, von z0 bis z1 dick."""
        return self.merge(prism(rounded(poly, r, seg), X, Y, Z, z0, z1), mat)

    def loft(self, rings, mat):
        """Haut über gleich lange Punktringe, an beiden Enden geschlossen."""
        bm = bmesh.new()
        vs = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
        n = len(rings[0])
        for a, b in zip(vs, vs[1:]):
            for k in range(n):
                bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
        bm.faces.new(list(reversed(vs[0])))
        bm.faces.new(vs[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.merge(bm, mat)

    def quads(self, rects, mat, z):
        """Viele kleine Rechtecke (x, y, Breite, Höhe) flach auf der Ebene z, je zwei Dreiecke."""
        bm = bmesh.new()
        for x, y, w, h in rects:
            bm.faces.new([bm.verts.new((*p, z)) for p in rect(x, y, w, h)])
        return self.merge(bm, mat)

    def quads_xz(self, rects, mat, y, up=1):
        """Wie quads, aber liegend auf der Höhe y; up: 1 von oben, -1 von unten sichtbar."""
        with self.on("+y" if up > 0 else "-y", (0, y, 0)) as q:
            q.quads([(x, -up * z, w, d) for x, z, w, d in rects], mat, 0.0)
        return self

    # --- Details -----------------------------------------------------------------------------

    def screw(self, x, y, r=0.005, mat="steel", z=0.0, h=0.002):
        """Schraubenkopf mit Schlitz."""
        self.cyl((x, y, z + h / 2), r, h, mat, "z", seg=10, r=0.0)
        self.box((x, y, z + h), (r * 1.3, r * 0.34, 0.0006), "ink", 0.0, rot=(0, 0, 0.6))
        return self

    def rotor(self, r, hub, n, mat, hub_mat, z0=0.0, z1=0.004, sweep=0.5):
        """Lüfterrad aus geschwungenen Schaufeln in der x-y-Ebene."""
        for outline in blades(r, hub, n, sweep):
            self.plate(outline, mat, z0, z1)
        self.cyl((0, 0, (z0 + z1) / 2 + 0.0008), hub * 1.12, z1 - z0 + 0.0016, hub_mat, "z", seg=14, r=0.0012)
        return self


def blades(r, hub, n, sweep=0.5, x=0.0, y=0.0, steps=4):
    """Umrisse der Schaufeln eines Lüfterrads um (x, y)."""
    out = []
    width = math.tau / n * 0.62
    for i in range(n):
        a0 = math.tau * i / n
        lead = [(hub + (r - hub) * k / steps, a0 + sweep * k / steps) for k in range(steps + 1)]
        trail = [(q, a + width * (1.0 - 0.25 * k / steps)) for k, (q, a) in enumerate(lead)]
        out.append([(x + q * math.cos(a), y + q * math.sin(a)) for q, a in lead + list(reversed(trail))])
    return out


# --- Aufdrucke ---------------------------------------------------------------------------------

def arrow_up(q, x, y, s):
    """Pfeil nach oben, s hoch."""
    q.ink([(x - s * 0.13, y - s * 0.5), (x + s * 0.13, y - s * 0.5), (x + s * 0.13, y + 0.02 * s), (x + s * 0.36, y + 0.02 * s),
           (x, y + s * 0.5), (x - s * 0.36, y + 0.02 * s), (x - s * 0.13, y + 0.02 * s)])


def icon_this_way_up(q, x, y, s):
    for d in (-0.4, 0.4):
        arrow_up(q, x + d * s, y + 0.06 * s, s * 0.88)
    q.ink(rect(x, y - s * 0.47, s * 1.45, s * 0.09))


def icon_fragile(q, x, y, s):
    """Weinglas."""
    bowl = [(-0.27, 0.5), (-0.24, 0.12), (-0.13, -0.04), (-0.05, -0.08), (-0.05, -0.38), (-0.22, -0.42), (-0.22, -0.5),
            (0.22, -0.5), (0.22, -0.42), (0.05, -0.38), (0.05, -0.08), (0.13, -0.04), (0.24, 0.12), (0.27, 0.5)]
    q.ink([(x + a * s, y + b * s) for a, b in bowl])


def icon_keep_dry(q, x, y, s):
    """Regenschirm."""
    dome = [(0.5 * math.cos(math.pi * k / 10), 0.02 + 0.44 * math.sin(math.pi * k / 10)) for k in range(11)]
    hem = [(-0.33, 0.1), (-0.17, 0.02), (0.0, 0.1), (0.17, 0.02), (0.33, 0.1)]
    q.ink([(x + a * s, y + b * s) for a, b in dome + hem])
    q.ink(rect(x, y - s * 0.16, s * 0.07, s * 0.54))
    q.ink(rect(x + s * 0.08, y - s * 0.43, s * 0.23, s * 0.07))


def icon_server(q, x, y, s):
    for d in (-0.32, 0.0, 0.32):
        q.ink(rect(x, y + d * s, s * 1.3, s * 0.26), r=s * 0.06)
        for k in range(3):
            q.ink(rect(x - s * 0.48 + k * s * 0.24, y + d * s, s * 0.17, s * 0.09), "tint", 2)
        q.ink(circle(x + s * 0.48, y + d * s, s * 0.05, 8), "tint", 2)


def icon_gpu(q, x, y, s):
    q.ink(rect(x, y, s * 1.7, s * 0.8), r=s * 0.1)
    q.ink(rect(x - s * 0.93, y - s * 0.06, s * 0.08, s * 1.06))
    q.ink(rect(x + s * 0.1, y - s * 0.46, s * 0.9, s * 0.13))
    for d in (-0.4, 0.4):
        q.ink(circle(x + d * s, y, s * 0.30, 16), "tint", 2)
        for outline in blades(s * 0.26, s * 0.07, 5, 0.5, x + d * s, y, 2):
            q.ink(outline, layer=3)
        q.ink(circle(x + d * s, y, s * 0.08, 8), layer=4)


def icon_fan(q, x, y, s):
    q.ink(circle(x, y, s * 0.50, 24))
    q.ink(circle(x, y, s * 0.44, 24), "tint", 2)
    for outline in blades(s * 0.39, s * 0.08, 3, 0.7, x, y, 3):
        q.ink(outline, layer=3)
    q.ink(circle(x, y, s * 0.10, 10), layer=4)


def icon_snow(q, x, y, s):
    for i in range(6):
        with q.placed(Matrix.Translation((x, y, 0)) @ Matrix.Rotation(i * math.pi / 3, 4, "Z")) as f:
            f.ink(rect(0, s * 0.25, s * 0.07, s * 0.5))
            for d in (-1, 1):
                f.ink([(0, s * 0.24), (d * s * 0.15, s * 0.38), (d * s * 0.11, s * 0.43), (0, s * 0.33)])


def icon_rack(q, x, y, s):
    q.ink(rect(x, y, s * 0.66, s * 1.1), r=s * 0.06)
    for k in range(6):
        q.ink(rect(x, y + s * (0.40 - 0.16 * k), s * 0.48, s * 0.10), "tint", 2)


def sticker(q, x, y, w, h, bars=9):
    """Versandaufkleber mit Adresszeilen und Strichcode."""
    q.ink(rect(x, y, w * 1.03, h * 1.04), "lining", r=min(w, h) * 0.06)
    q.ink(rect(x, y, w, h), "white", 2, r=min(w, h) * 0.06)
    q.quads([(x - w * 0.16, y + h * 0.33, w * 0.5, h * 0.11), (x - w * 0.21, y + h * 0.16, w * 0.4, h * 0.05),
             (x - w * 0.14, y + h * 0.06, w * 0.54, h * 0.05)], "ink", PRINT * 3)
    widths = [1, 2, 1, 1, 3, 1, 2, 1, 2, 1, 1, 3, 1, 2, 1][:bars]
    unit = w * 0.8 / (sum(widths) + len(widths))
    at = x - w * 0.4
    code = []
    for n in widths:
        code.append((at + n * unit / 2, y - h * 0.26, n * unit, h * 0.3))
        at += (n + 1) * unit
    q.quads(code, "ink", PRINT * 3)


def bolt(q, x, y, s, mat="ink", layer=1):
    """Blitz."""
    pts = [(0.12, 0.5), (-0.26, -0.06), (-0.03, -0.06), (-0.12, -0.5), (0.26, 0.1), (0.03, 0.1)]
    q.ink([(x + a * s, y + b * s) for a, b in pts], mat, layer)


def shelve(gap=0.15):
    """Fertige Modelle in Blender nebeneinander stellen; das Spiel setzt sie einzeln auf ihren Ursprung."""
    at = 0.0
    for part in lib.PARTS.values():
        if part.parent:
            continue
        box = [Vector(c) for c in part.object.bound_box]
        lo, hi = min(v.x for v in box), max(v.x for v in box)
        part.object.location.x += at - lo
        at += hi - lo + gap
