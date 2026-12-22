"""Bausteine für Fahrzeuge: Außenhaut mit Türen und Scheiben, Räder, Achsen, Sitze, Leuchten …

Van (build_van.py) und Verkehr (build_cars.py) setzen sich daraus zusammen. Jeder Baustein füllt
ein Bauteil (CarPart) oder legt es an; die Maße kommen vom Fahrzeug. Koordinaten wie in swf_lib:
Godot, Meter, -Z vorn, Y = 0 ist der Boden in Ruhelage.
"""

import math

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import swf_lib as lib
from swf_lib import (MATS, X, Y, Z, ball, copy, cut, drop, fill, inset, prism, ribbon, rounded, slice_at, smooth,
                     soften, to_object)

# Ebenen jedes Fahrzeugs, von innen nach außen (Explosionsansicht)
LAYERS = ["Fahrwerk", "Federung", "Räder", "Boden", "Innenraum", "Karosserie", "Anbauteile"]
CHASSIS, SUSPENSION, WHEELS, FLOOR, CABIN, BODY, PANELS = range(7)

SKIN = 0.045                  # Blechdicke
GAP = 0.011                   # Fugen zwischen Karosserie und Anbauteilen
RUBBER = 0.022                # Gummirahmen der Scheiben


class CarPart(lib.Part):
    """Bauteil eines Fahrzeugs. body: Außenhaut, deren Wölbung Körper mit warped=True folgen.
    opens: (Achse, Winkel) für Klappen und Türen, landet als Eigenschaft „open“ in der .glb."""

    def __init__(self, name, layer=0, explode=(0, 0, 0), origin=(0, 0, 0), rot=(0, 0, 0), parent=None, body=None, opens=None):
        super().__init__(name, layer, explode, origin, rot, parent)
        self.warp = body.warp if body else None
        self.opens = opens
        self.zone = 0         # Kennung im Verkehrsmodell (car_kit.py)

    def build(self, angle=32.0):
        ob = super().build(angle)
        if self.opens:
            axis, amount = self.opens
            ob["open"] = [float(v) for v in (*axis, amount)]
        return ob


def shift(x=0.0, y=0.0, z=0.0):
    return Matrix.Translation((x, y, z))


def scaled(sx, sy=None, sz=None, at=(0, 0, 0)):
    """Skalierung um einen Punkt."""
    s = Matrix.Diagonal(Vector((sx, sx if sy is None else sy, sx if sz is None else sz, 1.0)))
    return shift(*at) @ s @ shift(*(-v for v in at))


def stamp(p, build, xf=None):
    """Baustein mit fester Lage verschoben oder skaliert in ein Bauteil setzen."""
    q = lib.Part("Baustein")
    build(q)
    if xf is not None and xf.determinant() < 0.0:   # gespiegelt: Flächen wieder nach außen drehen
        bmesh.ops.reverse_faces(q.bm, faces=q.bm.faces[:])
    return p.merge(q.bm, None, xf)


def sided(p, s):
    return (p[0] * s, p[1], p[2])


# --- Außenhaut schneiden ------------------------------------------------------------------------

def window(panel, make, name, extra):
    """Scheibe mit Gummirahmen: Glas wird ein eigenes Teil, der Rahmen (extra) bleibt am Blech."""
    rubber = copy(panel, name + "Rahmen")
    cut(rubber, to_object(make(-RUBBER)), "INTERSECT")
    cut(panel, to_object(make(-RUBBER)), "DIFFERENCE")
    pane = copy(rubber, name)
    cut(pane, to_object(make(0.0)), "INTERSECT")
    cut(rubber, to_object(make(0.0)), "DIFFERENCE")
    fill(rubber, "ink")
    fill(pane, "glass")
    extra.append(rubber)
    return pane


def seal(inner, make, lap=0.034):
    """Dunkle Dichtung hinter einer Fuge: Ring aus der dünnen Innenhaut, bleibt an der Karosserie.
    lap: wie weit sie unter das Anbauteil reicht."""
    ring = copy(inner, "Dichtung")
    cut(ring, to_object(make(-0.022)), "INTERSECT")
    cut(ring, to_object(make(lap)), "DIFFERENCE")
    fill(ring, "ink")
    return ring


def take(skin, make, name):
    """Anbauteil aus der Haut lösen: Teil = Haut ∩ Volumen (um die Fuge kleiner), Rest = Haut − Volumen."""
    part = copy(skin, name)
    cut(part, to_object(make(GAP)), "INTERSECT")
    cut(skin, to_object(make(0.0)), "DIFFERENCE")
    return part


def cut_arch(skin, z, wheel_r, radius, s, x_in=0.6, x_out=1.3):
    """Radausschnitt auf einer Seite (s = -1 links, 1 rechts)."""
    arch = [(z + radius * math.cos(a), wheel_r + radius * math.sin(a)) for a in [k * math.tau / 36 for k in range(36)]]
    cut(skin, to_object(prism(arch, Z, Y, X, x_in if s > 0 else -x_out, x_out if s > 0 else -x_in), "dark"), "DIFFERENCE")


def arch_lip(p, warp, hw, z, wheel_r, radius, s, thick=0.024, mat="dark", span=154.0):
    """Kante um den Radausschnitt; folgt der Außenhaut."""
    arc = []
    for k in range(25):
        a = math.radians((180.0 - span) * 0.5) + math.radians(span) * k / 24
        y, zz = wheel_r + radius * math.sin(a), z + radius * math.cos(a)
        # Der Ausschnitt ist gerade geschnitten: nur die Breite kommt aus der Wölbung
        q = warp((hw, y, zz - warp((hw, y, zz)).z + zz))
        arc.append((s * (q.x - 0.004), y, zz))
    p.tube(arc, thick, mat, seg=8)


def arch_box(p, s, z, x_in, x_out, wheel_r, mat="lining", rad=0.47, closed=True, low=0.52):
    """Radkasten: halbrunder Tunnel über dem Rad; vorn innen offen, dort arbeitet das Federbein."""
    turns = [math.pi * k / 16 for k in range(17)]
    pts = [(z + rad * math.cos(a), max(low, wheel_r + rad * math.sin(a))) for a in turns]
    outer = [(z + (rad + 0.03) * math.cos(a), max(low, wheel_r + (rad + 0.03) * math.sin(a))) for a in turns]
    x0, x1 = sorted((s * x_in, s * x_out))
    p.merge(prism(outer + list(reversed(pts)), Z, Y, X, x0, x1), mat)
    if not closed:
        return
    x0, x1 = sorted((s * x_in, s * (x_in + 0.025)))
    p.merge(prism(outer, Z, Y, X, x0, x1), mat)


# --- Außenhaut ------------------------------------------------------------------------------------

def spread(lo, hi, step):
    """Gleichmäßige Zwischenwerte von lo bis hi (ohne Enden)."""
    n = max(1, round((hi - lo) / step))
    return [lo + (hi - lo) * k / n for k in range(1, n)]


def side_cut(poly, s, r, x_in=0.3, x_out=1.6):
    """Schnittvolumen einer Seite, Umriss als (z, y): liefert die Funktion t -> Volumen."""
    x0, x1 = (x_in, x_out) if s > 0 else (-x_out, -x_in)
    return lambda t: lib.vol_side(poly, x0, x1, r, t)


def top_cut(poly, y0, y1, r):
    """Schnittvolumen von oben, Umriss als (x, z); die Unterkante wandert mit der Fuge."""
    return lambda t: lib.vol_top(poly, y0 + t, y1, r, t)


def back_cut(poly, z0, z1, r):
    """Schnittvolumen von vorn oder hinten, Umriss als (x, y)."""
    return lambda t: lib.vol_back(poly, z0, z1, r, t)


def pane_cut(a, b, low, high, margin, r, x=0.0, depth=0.25):
    """Scheibe quer im Auto zwischen zwei Punkten (z, y) der Seitenansicht, unten halb so breit wie
    low, oben wie high; margin = Abstand (unten, oben) zu den Punkten."""
    pa, pb = Vector((0, a[1], a[0])), Vector((0, b[1], b[0]))
    up = (pb - pa).normalized()
    n = (pb - pa).length
    poly = [(x - low, margin[0]), (x + low, margin[0]), (x + high, n - margin[1]), (x - high, n - margin[1])]
    out = Vector(X).cross(up)
    return lambda t: prism(rounded(inset(poly, t), max(0.01, r - t)), X, up, out, -depth, depth, pa)


def rect(x, z0, z1):
    return [(-x, z0), (x, z0), (x, z1), (-x, z1)]


class Shell:
    """Außenhaut: Umriss in der Seitenansicht [(z, y)] (erster und letzter Punkt unten), dazu wenige
    Zahlen für die Wölbung. belt = Gürtellinie, tumble = Einzug darüber, shoulder = Absatz an der
    Gürtellinie, nose/tail = Einzug an Bug und Heck, bow = Bogen von Front und Heck in der Draufsicht,
    flare = Beule der Kotflügel an wheels [z], decks = [(z0, z1, y)] gewölbte Hauben."""

    def __init__(self, hw, profile, radii, belt, sill, tumble=0.12, shoulder=0.03, nose=0.09, tail=0.06, bow=(0.14, 0.08),
                 bow_from=(-0.6, 1.2), crown=0.035, flare=0.03, wheels=(), wheel_r=0.33, decks=(), rim=0.10, step=0.19, lines=()):
        self.hw, self.profile, self.radii = hw, profile, radii
        self.belt, self.sill = belt, sill
        self.tumble, self.shoulder, self.nose, self.tail = tumble, shoulder, nose, tail
        self.bow, self.bow_from, self.crown = bow, bow_from, crown
        self.flare, self.wheels, self.wheel_r, self.decks = flare, wheels, wheel_r, decks
        self.rim, self.step, self.lines = rim, step, lines
        zs, ys = [q[0] for q in profile], [q[1] for q in profile]
        self.z0, self.z1, self.y0, self.roof = min(zs), max(zs), min(ys), max(ys)
        self._tree = None

    def warp(self, p):
        x, y, z = p
        n = x / self.hw
        f = 1.0
        if y > self.belt:
            u = (y - self.belt) / max(0.05, self.roof - self.belt)
            f -= self.shoulder * smooth(u / 0.12) + self.tumble * u ** 1.3
        low = self.y0 + 0.20
        if y < low:
            f -= 0.04 * min((low - y) / 0.2, 1.0) ** 2
        f -= self.nose * min(max(self.z0 + 0.65 - z, 0.0) / 0.65, 1.0) ** 2
        f -= self.tail * min(max(z - self.z1 + 0.65, 0.0) / 0.65, 1.0) ** 2
        for wz in self.wheels:
            f += self.flare * math.exp(-((z - wz) / 0.42) ** 2) * math.exp(-((y - self.wheel_r - 0.18) / 0.30) ** 2)
        dz = self.bow[0] * n * n * smooth((self.bow_from[0] - z) / 0.8) - self.bow[1] * n * n * smooth((z - self.bow_from[1]) / 0.7)
        dy = -self.crown * n * n * smooth((y - self.roof + 0.22) / 0.2)
        for za, zb, top in self.decks:
            dy -= self.crown * 1.3 * n * n * smooth((z - za) / 0.25) * smooth((zb - z) / 0.25) * smooth((y - top + 0.14) / 0.1)
        return Vector((x * f, y + dy, z + dz))

    def mesh(self, t=0.0):
        """Vollkörper der Karosserie, um t nach innen versetzt."""
        poly = inset(self.profile, t)
        if t > 0.0:   # Innenkörper nach unten offen lassen
            poly[0] = (poly[0][0], self.y0 - 0.35)
            poly[-1] = (poly[-1][0], self.y0 - 0.35)
        hw = self.hw - t
        bm = prism(rounded(poly, [max(0.0, r - t) for r in self.radii], 4), Z, Y, X, -hw, hw)
        rims = [e for e in bm.edges if abs(abs(e.verts[0].co.x) - hw) < 1e-5 and abs(e.verts[0].co.x - e.verts[1].co.x) < 1e-5]
        bmesh.ops.bevel(bm, geom=rims, offset=max(0.02, self.rim - t), segments=4, profile=0.5, affect="EDGES", clamp_overlap=True)
        coarse = 1.0 if t == 0.0 else 1.9
        ys = spread(self.sill, self.belt, self.step * coarse) + spread(self.belt, self.roof - 0.03, self.step * 0.85 * coarse)
        ys += [self.belt + 0.02, self.belt + 0.05]
        if t == 0.0:
            ys += [self.sill, *self.lines]
        for y in sorted(set(ys)):
            slice_at(bm, Y, y)
        for z in spread(self.z0, self.z1, self.step * coarse):
            slice_at(bm, Z, z)
        for x in spread(-self.hw, self.hw, 0.30 * coarse):
            slice_at(bm, X, x)
        for v in bm.verts:
            v.co = self.warp(v.co)
        return bm

    def solid(self, t, mat):
        return to_object(self.mesh(t), mat, "haut")

    def tree(self):
        if self._tree is None:
            bm = self.mesh()
            self._tree = BVHTree.FromBMesh(bm)
            bm.free()
        return self._tree

    # --- Punkte auf der Haut

    def at(self, side, a, b):
        """Punkt und Richtung nach außen; a/b: front, rear (x, y), left, right (z, y), top (x, z)."""
        origin, out = {"front": ((a, b, -20), (0, 0, -1)), "rear": ((a, b, 20), (0, 0, 1)), "left": ((-20, b, a), (-1, 0, 0)),
                       "right": ((20, b, a), (1, 0, 0)), "top": ((a, 20, b), (0, 1, 0))}[side]
        out = Vector(out)
        hit = self.tree().ray_cast(Vector(origin), -out)[0]
        if hit is None:
            edge = Vector(origin)
            edge = edge - out * edge.dot(out) + out * {"front": -self.z0, "rear": self.z1, "left": self.hw, "right": self.hw, "top": self.roof}[side]
            hit = self.tree().find_nearest(edge)[0]
        return hit, out

    def side_x(self, y, z):
        """Halbe Breite der Außenhaut an dieser Stelle."""
        return self.at("right", z, y)[0].x

    def pad(self, p, side, at, size, mat, d=0.02, sink=0.012, r=0.008, cuts=(1, 1), turn=0.0, seg=2):
        """Aufgesetzte Leiste oder Fläche, die der Haut folgt. at/size in der Ebene der Seite."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        h = d + sink
        bmesh.ops.transform(bm, matrix=Matrix.Diagonal(Vector((size[0], size[1], h, 1.0))), verts=bm.verts)
        r = min(r, min(size[0], size[1], h) * 0.49)
        if r > 0.001:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=r, segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
        for axis, n in ((X, cuts[0]), (Y, cuts[1])):
            full = size[0] if axis == X else size[1]
            for k in range(1, n):
                slice_at(bm, axis, -full * 0.5 + full * k / n)
        return self.wrap(p, bm, side, at, mat, turn, h * 0.5 - sink)

    def wrap(self, p, bm, side, at, mat, turn=0.0, lift=0.0):
        """Flachen Körper (Ebene xy, Dicke z) auf die Haut legen."""
        ca, sa = math.cos(turn), math.sin(turn)
        for v in bm.verts:
            a, b, d = v.co
            hit, out = self.at(side, at[0] + a * ca - b * sa, at[1] + a * sa + b * ca)
            v.co = hit + out * (d + lift)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return p.merge(bm, mat)

    def contour(self, y, front=True, reach=0.35, n=18):
        """Weg über die Haut um Bug oder Heck in Höhe y, je Seite reach weit an der Flanke entlang."""
        sgn = -1.0 if front else 1.0
        end = self.z0 if front else self.z1
        c = Vector((0, y, end - sgn * 1.0))
        # hw + 0.1 quer: der Winkel, unter dem die Flanke reach hinter dem Ende liegt
        most = math.atan2(self.hw, 1.0 - reach)
        dense = []
        for k in range(97):
            a = -most + 2.0 * most * k / 96
            hit = self.tree().ray_cast(c, Vector((math.sin(a), 0, sgn * math.cos(a))))[0]
            if hit is not None:
                dense.append(hit)
        total = [0.0]
        for a, b in zip(dense, dense[1:]):
            total.append(total[-1] + (b - a).length)
        out = []
        for k in range(n + 1):
            want = total[-1] * k / n
            i = max(1, next((j for j, v in enumerate(total) if v >= want), len(total) - 1))
            seg = total[i] - total[i - 1]
            out.append(dense[i - 1].lerp(dense[i], (want - total[i - 1]) / seg if seg > 1e-9 else 0.0))
        return out

    def belt_strip(self, p, y, h, mat, d=0.08, sink=0.03, r=0.04, front=True, reach=0.35, n=18):
        """Stoßstange oder Leiste um Bug bzw. Heck: abgerundeter Querschnitt entlang der Haut."""
        path = self.contour(y, front, reach, n)
        sec = rounded([(-sink, -h * 0.5), (d, -h * 0.5), (d, h * 0.5), (-sink, h * 0.5)], [0.004, r, r, 0.004], 3)
        bm = bmesh.new()
        rings = []
        for i, q in enumerate(path):
            t = (path[min(i + 1, n)] - path[max(i - 1, 0)]).normalized()
            out = t.cross(Vector(Y)) if front else Vector(Y).cross(t)
            out.y = 0.0
            out.normalize()
            # Enden laufen rund zur Flanke aus
            edge = min(i, n - i) / 2.0
            k = 0.35 + 0.65 * math.sin(min(edge, 1.0) * math.pi * 0.5)
            rings.append([bm.verts.new(q + out * (o * (k if o > 0 else 1.0)) + Vector(Y) * v * (0.75 + 0.25 * k)) for o, v in sec])
        m = len(sec)
        for a, b in zip(rings, rings[1:]):
            for k in range(m):
                bm.faces.new((a[k], a[(k + 1) % m], b[(k + 1) % m], b[k]))
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return p.merge(bm, mat)

    # --- Zerlegen

    def carve(self, arches=(), panels=(), windows=(), lamps=(), arch_r=0.39, openings=()):
        """Schneidet die Haut in Bleche: arches [z], panels [(Name, make)], windows [(Name, Bauteil, make)],
        lamps [(Material, make)], openings [make] (nur Loch mit Dichtung). Liefert {Name: [Objekte]}."""
        skin = self.solid(0.0, "paint")
        cut(skin, self.solid(SKIN, "lining"), "DIFFERENCE")
        inner = self.solid(SKIN + 0.001, "ink")
        cut(inner, self.solid(SKIN + 0.014, "ink"), "DIFFERENCE")
        for z in arches:
            for s in (-1, 1):
                cut_arch(skin, z, self.wheel_r, arch_r, s, self.hw - 0.36, self.hw + 0.4)
        out, rubber = {}, {"Body": []}
        for make in openings:
            rubber["Body"].append(seal(inner, make))
            cut(skin, to_object(make(0.0)), "DIFFERENCE")
        for name, make in panels:
            rubber["Body"].append(seal(inner, make))
            out[name] = take(skin, make, name)
        for name, host, make in windows:
            out[name] = window(out.get(host, skin), make, name, rubber.setdefault(host, []))
        glow = []
        for mat, make in lamps:
            ob = take(skin, lambda t, m=make: m(t * 0.6), "Leuchte")
            fill(ob, mat)
            soften(ob, seg=1)
            glow.append(ob)
        out["Body"] = skin
        for name, ob in out.items():
            if name.startswith("Glass") or name == "Windscreen":
                continue   # Scheiben sitzen bündig im Rahmen und bleiben scharfkantig
            self._sill(ob)
            soften(ob, seg=1)
        for obs in rubber.values():
            for ob in obs:
                if ob.name.startswith("Glass") or ob.name.startswith("Wind"):
                    soften(ob, 0.005, 1)
        drop(inner)
        parts = {name: [ob] + rubber.get(name, []) for name, ob in out.items()}
        parts["Lamps"] = glow
        return parts

    def _sill(self, ob):
        """Schweller unter der Linie sill dunkel einfärben."""
        paint, dark = MATS.index("paint"), MATS.index("dark")
        for q in ob.data.polygons:
            if q.material_index == paint and max(ob.data.vertices[v].co.y for v in q.vertices) < self.sill + 0.004:
                q.material_index = dark


# --- Räder ----------------------------------------------------------------------------------------

def tire(p, c, s, r, h, seg=32):
    """Reifen mit zwei Profilrillen; r Radius, h halbe Breite."""
    side = [(-h, r - 0.135), (-h - 0.006, r - 0.09), (-h + 0.004, r - 0.035), (-h + 0.03, r - 0.008), (-0.05, r), (0.05, r),
            (h - 0.03, r - 0.008), (h - 0.004, r - 0.035), (h + 0.006, r - 0.09), (h, r - 0.135)]
    p.lathe([(x * s, q) for x, q in side], "tire", c, seg)
    for x in (-0.04, 0.04):
        p.lathe([(x - 0.008, r - 0.008), (x - 0.008, r + 0.0015), (x + 0.008, r + 0.0015), (x + 0.008, r - 0.008)], "ink", c, seg)


def steel_rim(p, c, s, h, mat="trim", hub="paint", seg=32):
    """Stahlfelge des Vans: Schüssel mit acht Löchern und Nabenkappe."""
    rim = [(-h + 0.01, 0.228), (h - 0.002, 0.236), (h + 0.004, 0.222), (h - 0.03, 0.205), (0.045, 0.19),
           (0.055, 0.12), (0.085, 0.10), (0.085, 0.0)]
    p.lathe([(x * s, r) for x, r in rim], mat, c, seg)
    p.lathe([(x * s, r) for x, r in ((0.08, 0.078), (0.108, 0.070), (0.122, 0.045), (0.126, 0.0))], hub, c, 24)
    for k in range(8):
        a = k * math.tau / 8
        p.cyl((c[0] + s * 0.052, c[1] + 0.153 * math.cos(a), c[2] + 0.153 * math.sin(a)), 0.02, 0.012, "ink", "x", seg=10, r=0.0)


def brake(p, c, s, front):
    """Bremsscheibe vorn, Trommel hinten."""
    x, y, z = c[0] - s * 0.84, c[1], c[2]
    if front:
        p.cyl((x + s * 0.755, y, z), 0.155, 0.022, "steel", "x", seg=28, r=0.005)
        p.cyl((x + s * 0.78, y, z), 0.075, 0.06, "frame", "x")
    else:
        p.cyl((x + s * 0.77, y, z), 0.145, 0.10, "frame", "x", seg=28, r=0.02)


# --- Achsen und Federung --------------------------------------------------------------------------

class Axles:
    """Gelenkpunkte der rechten Seite (links gespiegelt). Vorgaben passen zu Radlage und Radgröße."""

    def __init__(self, front_z, rear_z, wheel_x, wheel_r, top=0.58, leaf=0.0):
        self.front_z, self.rear_z, self.wheel_x, self.wheel_r = front_z, rear_z, wheel_x, wheel_r
        self.arm_in, self.arm_out = (wheel_x - 0.44, wheel_r - 0.05, front_z), (wheel_x - 0.14, wheel_r - 0.08, front_z)
        self.strut_top = (wheel_x - 0.24, wheel_r + top, front_z + 0.02)
        self.strut_low = (wheel_x - 0.205, wheel_r - 0.03, front_z)
        self.strut_seat = 0.30 * top / 0.58       # Federteller über dem unteren Lager
        self.coil = (14, 8)                       # Feinheit der Schraubenfedern: Schritte je Windung, Ecken
        self.shaft_in, self.shaft_out = (0.27, wheel_r + 0.08, front_z + 0.02), (wheel_x - 0.10, wheel_r, front_z)
        self.leaf_x = wheel_x - 0.32
        self.leaf_front = (self.leaf_x, wheel_r + 0.08 + leaf, rear_z - 0.58)
        self.leaf_rear = (self.leaf_x, wheel_r + 0.09 + leaf, rear_z + 0.60)
        self.leaf_seat = (self.leaf_x, wheel_r + 0.055, rear_z)
        self.shock_top = (self.leaf_x - 0.22, wheel_r + 0.14 + leaf, rear_z - 0.46)
        self.shock_low = (self.leaf_x - 0.16, wheel_r - 0.03, rear_z - 0.04)


def spring_points(top, bottom, radius, turns, steps=14):
    """Schraubenfeder als Weg, die Enden laufen flach aus."""
    a, b = Vector(top), Vector(bottom)
    d = (b - a).normalized()
    u = d.cross(Vector(Z)).normalized()
    v = d.cross(u)
    n = int(turns * steps)
    out = []
    for i in range(n + 1):
        t = i / n
        flat = smooth(t * turns / 0.8) if t < 0.5 else smooth((1 - t) * turns / 0.8)
        k = t if 0.1 < t < 0.9 else (0.02 + (t - 0.02) * flat if t < 0.5 else 0.98 - (0.98 - t) * flat)
        ang = t * turns * math.tau
        out.append(a + (b - a) * k + (u * math.cos(ang) + v * math.sin(ang)) * radius)
    return out


def front_axle(ax, driven=True):
    """Vorn: Dreieckslenker, Federbein (Rohr, Stange, Feder), Radträger, Antriebswelle."""
    for s, side in ((-1, "L"), (1, "R")):
        a, b = sided(ax.arm_in, s), sided(ax.arm_out, s)
        p = CarPart("Arm" + side, SUSPENSION, (s * 0.35, 0.05, 0), a)
        for z in (-0.17, 0.17):
            p.rod((a[0], a[1], a[2] + z), b, 0.022, "steel")
            p.cyl((a[0], a[1], a[2] + z), 0.035, 0.07, "ink", "z")
        p.cyl(b, 0.032, 0.05, "ink")
        p.build()

        top, low = Vector(sided(ax.strut_top, s)), Vector(sided(ax.strut_low, s))
        up = (top - low).normalized()
        p = CarPart("StrutTube" + side, SUSPENSION, (s * 0.65, 0.10, 0), low)
        p.rod(low, low + up * (ax.strut_seat + 0.06), 0.036, "damper", seg=16)
        p.rod(low + up * (ax.strut_seat - 0.015), low + up * ax.strut_seat, 0.088, "steel", seg=20)
        p.build()
        p = CarPart("StrutRod" + side, SUSPENSION, (s * 0.65, 0.95, 0), top)
        p.rod(top, low + up * 0.13, 0.014, "steel")
        p.rod(top - up * 0.03, top, 0.085, "ink", seg=20)
        p.build()
        p = CarPart("Spring" + side, SUSPENSION, (s * 0.65, 0.52, 0), top - up * 0.03)
        p.tube(spring_points(top - up * 0.035, low + up * (ax.strut_seat + 0.005), 0.064, 5.5, ax.coil[0]), 0.0125, "spring", seg=ax.coil[1])
        p.build()

        x, y, z = ax.wheel_x, ax.wheel_r, ax.front_z
        p = CarPart("Knuckle" + side, SUSPENSION, (s * 0.95, 0.0, 0), (s * x, y, z))
        p.box((s * (x - 0.155), y, z), (0.05, 0.20, 0.11), "frame", 0.02)
        p.cyl((s * (x - 0.125), y, z), 0.055, 0.05, "frame", "x")
        p.box((s * (x - 0.105), y + 0.035, z + 0.125), (0.08, 0.14, 0.07), "rear", 0.02)   # Bremssattel
        p.build()

        if not driven:
            continue
        i, o = sided(ax.shaft_in, s), sided(ax.shaft_out, s)
        p = CarPart("Shaft" + side, SUSPENSION, (s * 0.20, 0.32, 0), i)
        p.rod(i, o, 0.018, "steel")
        d = (Vector(o) - Vector(i)).normalized()
        p.rod(Vector(i), Vector(i) + d * 0.09, 0.042, "ink")
        p.rod(Vector(o) - d * 0.11, Vector(o) - d * 0.03, 0.042, "ink")
        p.build()


def shocks(ax):
    """Dämpfer hinten aus Rohr und Stange."""
    for s, side in ((-1, "L"), (1, "R")):
        top, low = Vector(sided(ax.shock_top, s)), Vector(sided(ax.shock_low, s))
        up = (top - low).normalized()
        n = (top - low).length
        p = CarPart("ShockTube" + side, SUSPENSION, (s * 0.12, -0.02, 0.45), low)
        p.rod(low, low + up * n * 0.62, 0.032, "damper", seg=16)
        p.cyl(low, 0.022, 0.07, "ink", "x")
        p.build()
        p = CarPart("ShockRod" + side, SUSPENSION, (s * 0.12, 0.28, -0.25), top)
        p.rod(top, low + up * n * 0.30, 0.013, "steel")
        p.rod(top - up * 0.13, top - up * 0.02, 0.040, "ink", seg=16)
        p.cyl(top, 0.022, 0.07, "ink", "x")
        p.build()


def rear_beam(ax, seat_x):
    """Starrachse als gebogenes Rohr mit Federtellern bei seat_x."""
    x, r, z = ax.wheel_x, ax.wheel_r, ax.rear_z
    p = CarPart("AxleRear", SUSPENSION, (0, 0.0, 0), (0, r, z))
    p.tube([(-x + 0.12, r, z), (-x + 0.24, r, z), (-x * 0.5, r - 0.05, z), (-0.2, r - 0.07, z),
            (0.2, r - 0.07, z), (x * 0.5, r - 0.05, z), (x - 0.24, r, z), (x - 0.12, r, z)], 0.036, "frame", seg=12)
    for s in (-1, 1):
        p.box((s * seat_x, r + 0.005, z), (0.09, 0.10, 0.12), "steel", 0.02)
    p.build()


def leaf_axle(ax):
    """Hinten: Starrachse an Blattfedern (je Seite zwei Hälften), dazu Dämpfer."""
    for s, side in ((-1, "L"), (1, "R")):
        seat = Vector(sided(ax.leaf_seat, s))
        for name, eye, reach in (("LeafFront", ax.leaf_front, 1), ("LeafRear", ax.leaf_rear, -1)):
            e = Vector(sided(eye, s))
            p = CarPart(name + side, SUSPENSION, (s * 0.10, 0.30, -0.35 * reach), e)
            for k, part in enumerate((1.0, 0.72, 0.45)):
                pts = []
                for q in range(9):
                    t = 1.0 - part + part * q / 8.0
                    c = e.lerp(seat, t)
                    pts.append((c.x, c.y - 0.05 * math.sin(t * math.pi * 0.5) * (1.0 - t) - 0.016 * k, c.z))
                ribbon(p, pts, 0.062, 0.013)
            p.cyl(e, 0.028, 0.075, "ink", "x")
            p.build()
    shocks(ax)
    rear_beam(ax, ax.leaf_x)


def coil_axle(ax, top):
    """Hinten: Verbundlenker an Schraubenfedern (Pkw). top: Höhe des oberen Federtellers."""
    x, r, z = ax.wheel_x - 0.30, ax.wheel_r, ax.rear_z
    for s, side in ((-1, "L"), (1, "R")):
        a, b = (s * x, r + 0.05, z - 0.46), (s * x, r - 0.02, z)
        p = CarPart("Trail" + side, SUSPENSION, (s * 0.15, 0.02, -0.40), a)
        p.box((s * x, r + 0.015, z - 0.23), (0.07, 0.07, 0.44), "frame", 0.025, rot=(-0.15, 0, 0))
        p.cyl(a, 0.045, 0.09, "ink", "x")
        p.build()
        p = CarPart("SpringRear" + side, SUSPENSION, (s * 0.12, 0.42, 0), (s * x, top, z))
        p.tube(spring_points((s * x, top, z), (b[0], r + 0.05, z), 0.058, 4.5, ax.coil[0]), 0.0125, "spring", seg=ax.coil[1])
        p.build()
    shocks(ax)
    rear_beam(ax, x)


# --- Antrieb und Rahmen ---------------------------------------------------------------------------

def engine_block(e):
    """Reihenvierzylinder mit Getriebe, Luftfilter und Batterie (Lage wie im Van)."""
    e.box((-0.10, 0.66, -1.70), (0.42, 0.36, 0.34), "engine", 0.04)
    e.box((-0.10, 0.87, -1.70), (0.38, 0.08, 0.24), "spring", 0.03)          # Ventildeckel
    for i in range(4):
        e.cyl((-0.22 + i * 0.08, 0.915, -1.70), 0.018, 0.03, "ink", r=0.004, seg=10)
    e.cyl((-0.335, 0.66, -1.70), 0.10, 0.05, "ink", "x")                     # Riemenscheiben
    e.cyl((-0.335, 0.80, -1.80), 0.05, 0.05, "steel", "x")
    e.cyl((0.20, 0.52, -1.68), 0.15, 0.24, "steel", "x", r2=0.10)            # Getriebe
    e.box((0.30, 0.86, -1.72), (0.22, 0.12, 0.24), "ink", 0.03)              # Luftfilter
    e.tube([(0.20, 0.86, -1.72), (0.12, 0.80, -1.80), (0.02, 0.76, -1.88)], 0.03, "ink")
    e.box((0.34, 0.62, -1.95), (0.16, 0.18, 0.18), "dark", 0.02)             # Batterie
    e.cyl((0.30, 0.72, -1.95), 0.012, 0.03, "rear", seg=8, r=0.0)
    e.cyl((0.38, 0.72, -1.95), 0.012, 0.03, "ink", seg=8, r=0.0)


def radiator(e):
    e.box((0, 0.68, -2.14), (0.74, 0.36, 0.05), "steel", 0.015)
    for i in range(9):
        e.box((0, 0.54 + i * 0.035, -2.168), (0.68, 0.012, 0.01), "ink", 0.0)


def ladder(f, x, y, z0, z1, rungs, h=0.10, w=0.08):
    """Leiterrahmen: zwei Längsträger und Querträger [(z, Höhe)]."""
    for s in (-1, 1):
        f.box((s * x, y, (z0 + z1) * 0.5), (w, h, z1 - z0), "frame", 0.015)
    for z, rh in rungs:
        f.box((0, y, z), (x * 2 + 0.04, rh, 0.08), "frame", 0.015)


def strut_towers(f, ax, x=None):
    """Federbeindome und Hilfsrahmen vorn."""
    tx, ty, tz = ax.strut_top
    for s in (-1, 1):
        f.box((s * (tx - 0.115), ty - 0.24, tz), (0.05, 0.46, 0.30), "frame", 0.02)
        f.box((s * (tx - 0.025), ty + 0.015, tz), (0.23, 0.05, 0.30), "frame", 0.02)
        for dz in (-0.20, 0.20):
            f.box((s * (ax.arm_in[0] + 0.02), ax.arm_in[1] + 0.07, ax.front_z + dz), (0.07, 0.12, 0.08), "steel", 0.015)
    f.box((0, ax.wheel_r, ax.front_z), (ax.arm_in[0] * 2 - 0.08, 0.07, 0.52), "frame", 0.025)
    f.box((0, ax.wheel_r + 0.05, ax.front_z + 0.36), (ax.arm_in[0] * 2 - 0.18, 0.05, 0.05), "steel", 0.02)   # Zahnstange


# --- Innenraum ------------------------------------------------------------------------------------

def dash_top(d):
    """Instrumententafel mit Radio und Handschuhfach (Lage wie im Van, Oberkante y = 1.115)."""
    d.box((0, 0.985, -1.26), (1.70, 0.24, 0.40), "dark", 0.07, seg=3)
    d.box((0, 1.095, -1.29), (1.44, 0.04, 0.28), "ink", 0.018)
    d.box((0.02, 1.02, -1.062), (0.26, 0.12, 0.02), "ink", 0.01)                # Radio
    d.box((0.02, 1.035, -1.050), (0.18, 0.035, 0.01), "led", 0.0)
    for x in (-0.07, 0.11):
        d.cyl((x, 0.985, -1.048), 0.014, 0.02, "steel", "z", seg=12, r=0.003)
    d.box((0.48, 0.98, -1.062), (0.46, 0.13, 0.02), "lining", 0.01)             # Handschuhfach
    d.box((0.48, 1.02, -1.048), (0.10, 0.018, 0.014), "steel", 0.005)
    for x in (-0.78, 0.78):
        d.cyl((x, 1.04, -1.060), 0.045, 0.014, "ink", "z", r=0.004)


SPEEDO = (-0.495, 1.215)       # Mitte des Tachos auf der Instrumententafel


def gauges(d):
    """Tachohaube mit Tacho und Tankuhr, dazu die Lenksäule."""
    d.box((-0.42, 1.19, -1.17), (0.36, 0.17, 0.20), "ink", 0.05, seg=3)         # Tachohaube, schaut über die Nabe
    for x, marks in ((SPEEDO[0], 9), (SPEEDO[0] + 0.15, 5)):                    # Tacho und Tank
        d.cyl((x, SPEEDO[1], -1.068), 0.062, 0.012, "steel", "z", r=0.003, seg=32)
        d.cyl((x, SPEEDO[1], -1.063), 0.056, 0.012, "trim", "z", r=0.002, seg=32)
        for k in range(marks):
            a = math.radians(225 - 270 * k / (marks - 1))
            d.box((x + 0.044 * math.cos(a), SPEEDO[1] + 0.044 * math.sin(a), -1.057), (0.013, 0.005, 0.003),
                  "rear" if k == marks - 1 else "ink", 0.0, rot=(0, 0, a))
    d.rod((SPEEDO[0] + 0.15, SPEEDO[1], -1.054), (SPEEDO[0] + 0.176, SPEEDO[1] + 0.026, -1.054), 0.0035, "rear", seg=8, r=0.0)
    d.rod((-0.42, 1.21, -0.955), (-0.42, 1.03, -1.14), 0.035, "ink")            # Lenksäule


def pedals(d):
    """Schalthebel und Pedale (Lage wie im Van, Boden y = 0.60)."""
    d.tube([(0.10, 0.62, -0.92), (0.12, 0.76, -0.96), (0.12, 0.86, -0.92)], 0.012, "steel")   # Schalthebel
    d.merge(ball(0.032), "ink", Matrix.Translation((0.12, 0.88, -0.915)))
    for x, y in ((-0.54, 0.70), (-0.42, 0.70), (-0.30, 0.68)):                  # Pedale
        d.box((x, y, -1.08), (0.07, 0.10, 0.02), "steel", 0.008, rot=(-0.4, 0, 0))


def speed_needle(explode, xf=None):
    """Tachonadel: Ursprung auf der Achse, zeigt in Ruhe auf 0 (links unten)."""
    at = Vector((*SPEEDO, -1.054))
    if xf is not None:
        at = xf @ at
    n = CarPart("SpeedNeedle", CABIN, explode, at)
    a = math.radians(225)
    n.rod(at, (at.x + 0.043 * math.cos(a), at.y + 0.043 * math.sin(a), at.z), 0.0035, "rear", seg=8, r=0.0)
    n.cyl((at.x, at.y, at.z + 0.002), 0.010, 0.010, "ink", "z", seg=16, r=0.002)
    n.build()


def steering_wheel(hub, explode, tilt=None, r=0.17, boss="paint"):
    """Lenkrad: Ursprung in der Nabe, lokale y-Achse = Lenksäule."""
    tilt = math.atan2(0.185, 0.18) if tilt is None else tilt
    w = CarPart("SteeringWheel", CABIN, explode, hub, (math.pi * 0.5 - tilt, 0, 0))
    ring = [(r * math.cos(a), 0, r * math.sin(a)) for a in [k * math.tau / 32 for k in range(33)]]
    xf = Matrix.Translation(Vector(hub)) @ lib._rot((math.pi * 0.5 - tilt, 0, 0))
    w.tube([xf @ Vector(q) for q in ring], 0.018, "ink", seg=10)
    for a in (0.0, math.pi, math.pi * 0.5):
        q = xf @ Vector(((r - 0.01) * math.cos(a), 0, (r - 0.01) * math.sin(a)))
        w.rod(xf @ Vector((0, -0.015, 0)), q, 0.013, "ink")
    w.rod(xf @ Vector((0, -0.05, 0)), xf @ Vector((0, 0.012, 0)), 0.05, boss, seg=20, r=0.012)
    w.build()


def seat(p, x, y, z, w=0.52, mat="seat", back=0.74, rest=True):
    """Einzelsitz mit Kopfstütze; (x, y, z) = Mitte unten auf dem Boden."""
    p.box((x, y + 0.035, z), (w - 0.18, 0.08, 0.40), "ink", 0.02)
    p.box((x, y + 0.115, z - 0.02), (w, 0.13, 0.52), mat, 0.055, seg=3)
    p.box((x, y + 0.13 + back * 0.5, z + 0.29), (w - 0.02, back, 0.14), mat, 0.06, rot=(0.14, 0, 0), seg=3)
    if not rest:
        return
    top = y + 0.13 + back
    p.box((x, top + 0.09, z + 0.36), (0.27, 0.17, 0.10), mat, 0.045, rot=(0.14, 0, 0), seg=3)
    for dx in (-0.07, 0.07):
        p.rod((x + dx, top - 0.05, z + 0.335), (x + dx, top + 0.05, z + 0.35), 0.009, "steel", seg=8, r=0.0)


# --- Anbauteile -----------------------------------------------------------------------------------

def mirror(d, s, at):
    """Außenspiegel an der Tür; at = Punkt auf der Außenhaut."""
    x, y, z = at
    d.rod((s * (x - 0.02), y - 0.02, z), (s * (x + 0.10), y + 0.02, z - 0.02), 0.014, "ink", seg=10)
    d.box((s * (x + 0.15), y + 0.08, z - 0.02), (0.17, 0.25, 0.09), "trim", 0.04, seg=3)
    d.box((s * (x + 0.15), y + 0.08, z + 0.026), (0.135, 0.205, 0.006), "steel", 0.0)


def round_light(f, x, y, z, r=0.135):
    """Runder Scheinwerfer mit Fassung, schaut nach vorn."""
    f.cyl((x, y, z), r, 0.07, "trim", "z", seg=28, r=0.02)
    f.cyl((x, y, z - 0.030), r * 0.8, 0.05, "light", "z", seg=28, r=0.02)


def wiper(p, a, b):
    p.rod(a, b, 0.009, "ink", seg=8, r=0.0)


def lens(p, at, out, r, mat, ring="trim", depth=0.05, seg=20):
    """Runde Leuchte mit Fassung auf einem Punkt der Haut, schaut nach out (Achsenrichtung)."""
    at, out = Vector(at), Vector(out)
    if ring:
        p.rod(at - out * 0.07, at + out * depth * 0.55, r, ring, seg=seg, r=0.014)
    p.rod(at - out * 0.05, at + out * depth, r * (0.80 if ring else 1.0), mat, seg=seg, r=0.014)


def wheels(c, style, pop=1.60):
    """Vier Räder mit Bremsen. c: Fahrzeugmaße (wheel_x, wheel_r, wheel_h, front_z, rear_z)."""
    for front, z in ((True, c.front_z), (False, c.rear_z)):
        for s, side in ((-1, "L"), (1, "R")):
            tag = ("F" if front else "R") + side
            at = (s * c.wheel_x, c.wheel_r, z)
            p = CarPart("Disc" + tag, WHEELS, (s * (pop - 0.45), 0, 0), at)
            brake(p, at, s, front)
            p.build()
            p = CarPart("Wheel" + tag, WHEELS, (s * pop, 0, 0), at)
            wheel(p, at, s, style, c.wheel_r, c.wheel_h)
            p.build()


def wheel(p, c, s, style, r, h):
    """Rad einer Felgenart; Bauform bei Radius 0.36 und halber Breite 0.12, dann auf r/h gebracht."""
    stamp(p, RIMS[style], shift(*c) @ Matrix.Diagonal(Vector((s * h / 0.12, r / 0.36, r / 0.36, 1.0))))


def _rim_steel(q):
    tire(q, (0, 0, 0), 1, 0.36, 0.12, 26)
    steel_rim(q, (0, 0, 0), 1, 0.12, "rim", "accent", 26)


def _barrel(q, depth=0.03):
    """Felgenbett mit Horn; der Stern liegt bei x = 0.05."""
    q.lathe([(-0.11, 0.228), (0.118, 0.236), (0.124, 0.222), (0.09, 0.208), (depth - 0.02, 0.200), (depth - 0.02, 0.06), (depth - 0.04, 0.0)], "dark", (0, 0, 0), 26)
    q.lathe([(0.10, 0.237), (0.125, 0.232), (0.126, 0.212), (0.10, 0.204)], "rim", (0, 0, 0), 26)


def _rim_spoke(q):
    """Leichtmetall mit fünf breiten Speichen."""
    tire(q, (0, 0, 0), 1, 0.36, 0.12, 26)
    _barrel(q)
    for k in range(5):
        a = k * math.tau / 5
        for d in (-0.16, 0.16):
            u = Vector((0, math.cos(a + d), math.sin(a + d)))
            v = Vector((0, math.cos(a + d * 0.55), math.sin(a + d * 0.55)))
            q.rod(Vector((0.082, 0, 0)) + v * 0.05, Vector((0.098, 0, 0)) + u * 0.214, 0.017, "rim", seg=8, r=0.0)
    q.lathe([(0.03, 0.074), (0.092, 0.070), (0.106, 0.052), (0.110, 0.0)], "rim", (0, 0, 0), 24)
    q.lathe([(0.10, 0.036), (0.117, 0.032), (0.119, 0.0)], "accent", (0, 0, 0), 20)


def _rim_disc(q):
    """Glatte Radkappe mit Zierring, wie bei Kleinwagen und Klassikern."""
    tire(q, (0, 0, 0), 1, 0.36, 0.12, 26)
    q.lathe([(-0.11, 0.228), (0.118, 0.236), (0.124, 0.222), (0.085, 0.205), (0.06, 0.19), (0.06, 0.0)], "rim", (0, 0, 0), 26)
    q.lathe([(0.05, 0.176), (0.082, 0.172), (0.106, 0.140), (0.122, 0.080), (0.127, 0.0)], "rim", (0, 0, 0), 26)
    q.lathe([(0.10, 0.116), (0.1185, 0.112), (0.122, 0.090), (0.10, 0.084)], "accent", (0, 0, 0), 26)
    q.lathe([(0.10, 0.04), (0.132, 0.036), (0.136, 0.0)], "steel", (0, 0, 0), 20)


def _rim_offroad(q):
    """Grobe Stollen, tiefe Felge mit sechs Löchern."""
    tire(q, (0, 0, 0), 1, 0.352, 0.125, 26)
    for k in range(20):
        a = k * math.tau / 20
        for x, turn in ((-0.085, 0.0), (0.085, 0.5)):
            b = a + turn * math.tau / 20
            q.box((x, 0.352 * math.cos(b), 0.352 * math.sin(b)), (0.075, 0.03, 0.062), "tire", 0.008, rot=(b, 0, 0), seg=1)
    q.lathe([(-0.11, 0.222), (0.118, 0.230), (0.128, 0.215), (0.06, 0.196), (0.035, 0.12), (0.075, 0.095), (0.085, 0.0)], "rim", (0, 0, 0), 26)
    for k in range(6):
        a = k * math.tau / 6
        q.cyl((0.052, 0.155 * math.cos(a), 0.155 * math.sin(a)), 0.026, 0.02, "ink", "x", seg=12, r=0.0)
        q.cyl((0.088, 0.065 * math.cos(a + 0.5), 0.065 * math.sin(a + 0.5)), 0.012, 0.016, "steel", "x", seg=6, r=0.0)
    q.lathe([(0.07, 0.042), (0.13, 0.038), (0.138, 0.0)], "accent", (0, 0, 0), 20)


def _rim_truck(q):
    """Lkw- und Busfelge: tiefe Schüssel, acht Muttern, Ringlöcher."""
    tire(q, (0, 0, 0), 1, 0.36, 0.12, 26)
    q.lathe([(-0.11, 0.228), (0.116, 0.238), (0.126, 0.224), (0.10, 0.205), (0.02, 0.185), (0.02, 0.115), (0.075, 0.098), (0.075, 0.0)], "rim", (0, 0, 0), 26)
    for k in range(8):
        a = k * math.tau / 8
        q.cyl((0.024, 0.150 * math.cos(a), 0.150 * math.sin(a)), 0.020, 0.014, "ink", "x", seg=10, r=0.0)
        q.cyl((0.080, 0.076 * math.cos(a + 0.4), 0.076 * math.sin(a + 0.4)), 0.011, 0.02, "steel", "x", seg=6, r=0.0)
    q.lathe([(0.07, 0.048), (0.108, 0.044), (0.115, 0.0)], "accent", (0, 0, 0), 20)


def _rim_whitewall(q):
    """Weißwandreifen mit gewölbter Chromkappe."""
    tire(q, (0, 0, 0), 1, 0.36, 0.12, 26)
    q.lathe([(0.10, 0.318), (0.1285, 0.314), (0.1300, 0.262), (0.10, 0.256)], "white", (0, 0, 0), 26)
    q.lathe([(-0.11, 0.228), (0.118, 0.240), (0.126, 0.226), (0.090, 0.205), (0.075, 0.185), (0.075, 0.0)], "rim", (0, 0, 0), 26)
    q.lathe([(0.06, 0.160), (0.098, 0.156), (0.126, 0.118), (0.136, 0.060), (0.139, 0.0)], "chrome", (0, 0, 0), 26)
    q.lathe([(0.12, 0.052), (0.143, 0.046), (0.147, 0.0)], "accent", (0, 0, 0), 20)


def _rim_aero(q):
    """Fast geschlossene Scheibe mit fünf Schlitzen und Leuchtring."""
    tire(q, (0, 0, 0), 1, 0.36, 0.12, 26)
    q.lathe([(-0.11, 0.232), (0.116, 0.244), (0.124, 0.232), (0.114, 0.214), (0.112, 0.0)], "rim", (0, 0, 0), 26)
    q.lathe([(0.10, 0.206), (0.1165, 0.204), (0.1165, 0.192), (0.10, 0.190)], "led", (0, 0, 0), 26)
    for k in range(5):
        a = k * math.tau / 5
        q.box((0.110, 0.125 * math.cos(a), 0.125 * math.sin(a)), (0.012, 0.034, 0.105), "ink", 0.005, rot=(a + 0.5, 0, 0), seg=1)
    q.lathe([(0.10, 0.044), (0.121, 0.040), (0.124, 0.0)], "accent", (0, 0, 0), 20)


RIMS = {"steel": _rim_steel, "spoke": _rim_spoke, "disc": _rim_disc, "offroad": _rim_offroad, "truck": _rim_truck,
        "whitewall": _rim_whitewall, "aero": _rim_aero}
