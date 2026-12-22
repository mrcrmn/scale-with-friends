"""Bausteine der KI-Racks (build_ai_racks.py): große weiche Hüllen, sparsame Einzelteile, Bögen, Schrift.

Acht dieser Schränke stehen gleichzeitig in der Halle. Deshalb haben kleine Teile hier keine
Rückseite („tile“, „stud“), und farbige Flächen liegen mindestens LIFT auseinander, damit aus der
Entfernung nichts flimmert. Koordinaten wie überall: Y oben, +Z vorn, Meter.
"""

import math
import os
from contextlib import contextmanager

import bmesh
import bpy
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from swf_lib import X, Y, inset, rounded, to_object
from tech_parts import circle, rect

SOFT = ("ai_fiber_", "ai_hose_")
LIFT = 0.004                  # Mindestabstand zweier Farben, die übereinanderliegen
UP = (-math.pi / 2, 0, 0)     # Drehung, mit der die z-Achse eines Lüfters nach oben zeigt
BACK = (0, math.pi, 0)        # ... nach hinten


def quarter(b, n=3):
    """Viertelkreis als Fase: [(Einzug, Höhe)], n = 3 bleibt unter dem Knickwinkel und wirkt rund."""
    return [(b * (1 - math.cos(k * math.pi / 2 / n)), b * math.sin(k * math.pi / 2 / n)) for k in range(n + 1)]


def ccw(poly):
    return list(poly) if lib.area(poly) > 0 else list(reversed(poly))


def hexagon(x, y, r):
    """Sechseck mit der Spitze nach oben."""
    return circle(x, y, r, 6, math.pi / 6)


def arch(h, y0, ys, c, n=8):
    """Spitzbogen: halbe Breite h, Kämpfer auf ys, Kreismitten bei ±c. Gleiches c ergibt parallele Bögen."""
    big, end = h + c, math.acos(c / (h + c))
    right = [(-c + big * math.cos(end * k / n), ys + big * math.sin(end * k / n)) for k in range(n + 1)]
    return [(h, y0)] + right + [(-x, y) for x, y in reversed(right[:-1])] + [(-h, y0)]


def apex(h, ys, c):
    return ys + math.sqrt((h + c) ** 2 - c ** 2)


def clip(poly, window):
    """Vieleck auf ein konvexes Fenster (gegen den Uhrzeiger) zuschneiden."""
    out = list(poly)
    for a, b in zip(window, window[1:] + window[:1]):
        side = lambda p: (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
        src, out = out, []
        for p, q in zip(src, src[1:] + src[:1]):
            sp, sq = side(p), side(q)
            if sp >= 0:
                out.append(p)
            if (sp >= 0) != (sq >= 0):
                t = sp / (sp - sq)
                out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
        if not out:
            return []
    clean = [p for i, p in enumerate(out) if math.dist(p, out[i - 1]) > 1e-4]
    return clean if len(clean) >= 3 else []


def move(x=0.0, y=0.0, z=0.0, turn=0.0):
    """Verschieben und in der Fläche drehen."""
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z")


class Model(tech.Model):
    """tech.Model mit sparsamen Zylindern, Platten ohne Rückseite und lesbarer Schrift."""

    @contextmanager
    def placed(self, xf):
        sub = Model("tmp")
        yield sub
        self.merge(sub.bm, None, xf)

    def build(self, angle=32.0):
        """Schläuche und Fasern haben wenige Kanten: Ihre Mantelflächen bleiben trotzdem rund schattiert."""
        ob = super().build(angle)
        me = ob.data
        soft = {i for i, m in enumerate(me.materials) if m.name.removeprefix("swf_").startswith(SOFT)}
        if soft:
            owner = {}
            for f in me.polygons:
                if len(f.vertices) == 4 and f.material_index in soft:
                    for key in f.edge_keys:
                        owner[key] = owner.get(key, 0) + 1
            for e in me.edges:
                if owner.get(e.key, 0) == 2:
                    e.use_edge_sharp = False
        return ob

    def spent(self, label):
        """Zwischenstand für das Budget."""
        now = sum(len(f.verts) - 2 for f in self.bm.faces)
        print("  %-14s %6d" % (label, now - getattr(self, "last", 0)))
        self.last = now

    def cyl(self, c, radius, h, mat, axis="y", r2=None, seg=20, r=0.01, rot=None):
        if r <= 0.001 or r2 is not None or rot:
            return super().cyl(c, radius, h, mat, axis, r2, seg, r, rot)
        e = min(r, h * 0.45, radius * 0.45)
        return self.turned([(-h / 2, 0.0), (-h / 2, radius - e), (e - h / 2, radius), (h / 2 - e, radius), (h / 2, radius - e), (h / 2, 0.0)],
                           mat, c, axis, seg)

    def hoop(self, rings, mat, cap0=False, cap1=False, loop=False):
        """Haut über gleich lange geschlossene Punktringe; Deckel nur auf Wunsch."""
        bm = bmesh.new()
        vs = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
        n = len(rings[0])
        for a, b in list(zip(vs, vs[1:])) + ([(vs[-1], vs[0])] if loop else []):
            for k in range(n):
                bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
        if cap0:
            bm.faces.new(list(reversed(vs[0])))
        if cap1:
            bm.faces.new(vs[-1])
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.00005)
        return self.merge(bm, mat)

    def tile(self, poly, mat, z0, z1, b=0.002, steps=1, r=0.0, seg=3):
        """Erhabene Fläche in der x-y-Ebene von z0 bis z1, vorn gefast, hinten offen."""
        poly = ccw(rounded(poly, r, seg) if r else poly)
        rings = [[(*p, z0) for p in poly]]
        if b > 0 and z1 - z0 > b * 1.02:
            rings.append([(*p, z1 - b) for p in poly])
        for t, up in quarter(b, steps)[1:] if b > 0 else [(0.0, 0.0)]:
            rings.append([(*p, z1 - b + up) for p in inset(poly, t)] if t else [(*p, z1) for p in poly])
        return self.hoop(rings, mat, cap1=True)

    def flat(self, poly, mat, z=0.0):
        """Aufgeklebte Fläche ohne Ränder, LIFT vor der Fläche z."""
        bm = bmesh.new()
        bm.faces.new([bm.verts.new((*p, z + LIFT)) for p in ccw(poly)])
        return self.merge(bm, mat)

    def frame(self, outer, inner, mat, z0, z1, b=0.004, steps=2, z0i=None):
        """Rahmen zwischen zwei gleich langen Umrissen, vorn weich; z0i: Tiefe der Innenseite."""
        outer, inner = ccw(outer), ccw(inner)
        q = quarter(b, steps)
        rings = [[(*p, z0) for p in outer]]
        rings += [[(*p, z1 - b + up) for p in (inset(outer, t) if t else outer)] for t, up in q]
        rings += [[(*p, z1 - b + up) for p in (inset(inner, -t) if t else inner)] for t, up in reversed(q)]
        rings += [[(*p, z0 if z0i is None else z0i) for p in inner]]
        return self.hoop(rings, mat)

    def shell(self, w, d, y0, y1, r, mat, b0=0.02, b1=0.02, c=(0, 0), seg=6, steps=3, top=None):
        """Gerundeter Körper von y0 bis y1; b0 und b1 runden unten und oben, top = (Breite, Tiefe) verjüngt ihn."""
        def at(t, y, w=w, d=d):
            return [(x, y, z) for x, z in rounded(rect(c[0], c[1], w - 2 * t, d - 2 * t), max(r - t, 0.0015), seg)]
        tw, td = top or (w, d)
        rings = [at(t, y0 + b0 - up) for t, up in reversed(quarter(b0, steps))] if b0 else [at(0, y0)]
        rings += [at(t, y1 - b1 + up, tw, td) for t, up in quarter(b1, steps)] if b1 else [at(0, y1, tw, td)]
        return self.loft(rings, mat)

    def case(self, outline, mat, z0, z1, b0=0.02, b1=0.02, hole=None, floor=None, hole_mat=None, bh=0.006, steps=4, back=True):
        """Gehäuse als Umriss in der x-y-Ebene von z0 bis z1, rundum weich. hole: Ausschnitt in der
        Vorderseite bis zur Tiefe floor (der Boden der Nische gehört nicht dazu). Ohne Boolesche Schnitte."""
        outline = ccw(outline)
        ring = lambda t, z, poly=outline: [(*q, z) for q in (inset(poly, t) if t else poly)]
        rings = [ring(t, z0 + b0 - up) for t, up in reversed(quarter(b0, steps))] if b0 else [ring(0, z0)]
        rings += [ring(t, z1 - b1 + up) for t, up in quarter(b1, steps)] if b1 else [ring(0, z1)]
        if back and b0:                                                            # schmaler Rand in der Fläche: hält den Deckel eben schattiert
            rings.insert(0, ring(b0 + 0.003, z0))
        if b1:
            rings.append(ring(b1 + 0.003, z1))
        if not hole:
            return self.hoop(rings, mat, cap0=back, cap1=True)
        hole = ccw(hole)
        self.hoop(rings, mat, cap0=back)
        lip = [ring(-t, z1 - bh + up, hole) for t, up in reversed(quarter(bh, 2))]
        self.hoop(lip, mat)
        self.hoop([lip[-1], ring(0, floor, hole)], hole_mat or mat)
        bm = bmesh.new()
        edges = []
        for loop in (rings[-1], lip[0]):
            vs = [bm.verts.new(v) for v in loop]
            edges += [bm.edges.new((a, b)) for a, b in zip(vs, vs[1:] + vs[:1])]
        bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=edges, normal=(0, 0, 1))
        flip = [q for q in bm.faces if q.normal.z < 0]
        bmesh.ops.reverse_faces(bm, faces=flip)
        self.merge(bm, mat)
        return self.weld()

    def weld(self, dist=0.00002):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=dist)
        return self

    def stud(self, x, y, r, mat, z=0.0, h=0.004, seg=8):
        """Niete oder Schraubenkopf."""
        return self.turned([(z, r), (z + h * 0.55, r), (z + h, r * 0.68), (z + h, 0.0)], mat, (x, y, 0), "z", seg)

    def orb(self, at, r, mat, seg=8, k=4):
        """Kugel mit wenigen Flächen, für Knäufe und Perlen."""
        return self.turned([(-r * math.cos(math.pi * i / k), r * math.sin(math.pi * i / k)) for i in range(k + 1)], mat, at, "y", seg)

    def lens(self, poly, mat, z0, z1, bulge=0.45, k=3):
        """Gewölbte Fläche (Honig, Bonbon) über einem Umriss."""
        poly = ccw(poly)
        cx, cy = sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)
        rings = []
        for i in range(k + 1):
            a = i / k * math.pi / 2 * 0.93
            f = 1 - (1 - bulge) * (1 - math.cos(a)) if i else 1.0
            f = math.cos(a) if bulge >= 1 else f
            rings.append([(cx + (x - cx) * f, cy + (y - cy) * f, z0 + (z1 - z0) * math.sin(a) / math.sin(math.pi / 2 * 0.93)) for x, y in poly])
        return self.hoop(rings, mat, cap1=True)

    def words(self, text, size, depth, mat, xf=None, bold=0.012, bevel=0.0, res=2, font="Fredoka.ttf", align="CENTER"):
        """Erhabene Schrift, Rückseite offen; Rückseite liegt auf z = 0, Vorderseite auf depth."""
        bm, _w = glyphs(text, size, depth, bold, bevel, res, font, align)
        return self.merge(bm, mat, xf)

    def label(self, text, size, mat, xf=None, z=0.0, bold=0.012, res=1, align="CENTER"):
        """Aufgedruckte Schrift: nur die Vorderseite, LIFT vor der Fläche z."""
        bm, _w = glyphs(text, size, 0.0, bold, 0.0, res, align=align)
        bmesh.ops.translate(bm, vec=(0, 0, z + LIFT), verts=bm.verts)
        return self.merge(bm, mat, xf)

    def arc_words(self, text, size, depth, mat, radius, mid=math.pi / 2, gap=0.12, bold=0.012, bevel=0.0, res=2, inward=False):
        """Schrift auf einem Kreisbogen um den Ursprung; mid: Winkel der Mitte, inward: unten lesbar."""
        made = []
        for ch in text:
            if ch == " ":
                made.append((None, size * 0.24))
            else:
                bm, w = glyphs(ch, size, depth, bold, bevel, res)
                made.append((bm, w))
        total = sum(w for _bm, w in made) + size * gap * (len(made) - 1)
        s = 1 if inward else -1
        a = mid - s * total / 2 / radius
        for bm, w in made:
            a += s * w / 2 / radius
            if bm:
                self.merge(bm, mat, Matrix.Rotation(a + (math.pi / 2 if inward else -math.pi / 2), 4, "Z") @ Matrix.Translation((0, -radius if inward else radius, 0)))
            a += s * (w / 2 + size * gap) / radius
        return self


def glyphs(text, size, depth, bold=0.012, bevel=0.0, res=2, font="Fredoka.ttf", align="CENTER"):
    """Schrift als Netz (ohne Rückseite) und ihre Breite; mittig um x = 0 und die Versalhöhe."""
    cu = bpy.data.curves.new("schrift", "FONT")
    cu.body = text
    cu.font = bpy.data.fonts.load(os.path.join(lib.ROOT, "assets", "fonts", font), check_existing=True)
    cu.size, cu.extrude, cu.offset = size, depth * 0.5 - bevel, bold * size
    cu.bevel_depth, cu.bevel_resolution = bevel, 0
    cu.resolution_u = res
    cu.align_x = align
    ob = bpy.data.objects.new("schrift", cu)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=size * 0.004)
    if depth > 0:
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.z < -0.9], context="FACES")
    else:
        bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.z < 0])
    bmesh.ops.dissolve_limit(bm, angle_limit=0.09, verts=bm.verts, edges=bm.edges)
    bpy.data.objects.remove(ob)
    bpy.data.curves.remove(cu)
    bpy.data.meshes.remove(me)
    xs = [v.co.x for v in bm.verts]
    shift = -(min(xs) + max(xs)) / 2 if align == "CENTER" else -min(xs)
    bmesh.ops.translate(bm, vec=(shift, -size * 0.35, depth * 0.5), verts=bm.verts)
    return bm, max(xs) - min(xs)


# --- Technik --------------------------------------------------------------------------------------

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


def pipe(p, pts, r, mat, bend=0.08, seg=12, k=4):
    """Rohr mit gerundeten Ecken durch die Punkte pts."""
    pts = [Vector(v) for v in pts]
    path = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        d = min(bend, (a - b).length * 0.49, (c - b).length * 0.49)
        t0, t1 = b + (a - b).normalized() * d, b + (c - b).normalized() * d
        path += [t0 * (1 - u) ** 2 + b * (2 * u * (1 - u)) + t1 * u ** 2 for u in [i / k for i in range(k + 1)]]
    p.tube(path + [pts[-1]], r, mat, seg=seg)


TURN = {"z": Matrix.Identity(4), "y": Matrix.Rotation(-math.pi / 2, 4, "X"), "x": Matrix.Rotation(math.pi / 2, 4, "Y")}


def flange(p, c, r, axis, mat="steel", bolts=6, t=0.016, bolt_mat="ink", seg=20):
    """Rohrflansch mit durchgesteckten Schrauben."""
    p.cyl(c, r, t, mat, axis, seg=seg, r=0.003)
    with p.placed(Matrix.Translation(Vector(c)) @ TURN[axis]) as q:
        for i in range(bolts):
            a = math.tau * (i + 0.5) / bolts
            q.cyl((r * 0.80 * math.cos(a), r * 0.80 * math.sin(a), 0), r * 0.10, t + 0.012, bolt_mat, "z", seg=6, r=0.0)


def rotor(name, parent, at, r, hub, mats=("tint_light", "ink"), n=5, spin=14.0, rot=(0, 0, 0), thick=0.0022, depth=1.0, small=False, cap=None):
    """Lüfterrad als eigener Knoten: gedrehte Schaufeln um eine Nabe; dreht um seine z-Achse."""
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
        q.turned([(-h, 0.0), (-h, hub), (h * 0.3, hub), (h * 0.8, hub * 0.9), (h * 1.1, hub * 0.55), (h * 1.15, 0.0)], mats[1], seg=12 if small else 18)
        if cap:
            q.stud(0, 0, hub * 0.42, cap, h * 1.12, hub * 0.10, 10)
    ob = b.build()
    ob["spin"] = spin
    return ob


def guard(p, r, mat="steel", rings=3, spokes=12, dome=0.02, wire=0.003, seg=28):
    """Schutzgitter in der x-y-Ebene, wölbt sich zum Betrachter."""
    bulge = lambda q: dome * (1 - (q / r) ** 2)
    for k in range(rings):
        q = r * (k + 1) / (rings + 0.6)
        p.torus((0, 0, bulge(q)), q, wire, mat, seg=max(12, round(seg * (0.35 + 0.65 * q / r))), sides=3)
    inner = r / (rings + 0.6)
    for i in range(spokes):
        a = math.tau * (i + 0.5) / spokes
        at = lambda q: (q * math.cos(a), q * math.sin(a), bulge(q))
        p.tube([at(inner), at((inner + r) / 2), at(r * 1.01)], wire, mat, seg=3)


def duct(p, r, mat, deep="ink", lip=0.012, depth=0.05, seg=28, z=0.0):
    """Lüftertopf: dunkler Boden hinter der Fläche z, davor ein runder Kragen."""
    p.turned([(z + 0.002, r), (z + lip * 0.6, r + lip * 0.05), (z + lip, r + lip * 0.45), (z + lip * 0.8, r + lip * 1.1), (z - 0.002, r + lip * 1.35)], mat, seg=seg)
    p.turned([(z + LIFT, 0.0), (z + LIFT, r + 0.002), (z - depth, r + 0.002), (z - depth, 0.0)], deep, seg=seg)


def coupling(p, x, y, r, mat, z=0.0, body="steel"):
    """Schnellkupplung für Kühlmittel an einer Fläche, der Ring zeigt warm oder kalt."""
    p.turned([(z, r * 1.5), (z + 0.010, r * 1.5), (z + 0.013, r * 1.35), (z + 0.013, 0.0)], body, (x, y, 0), seg=14)
    p.turned([(z + 0.012, r), (z + 0.036, r), (z + 0.036, 0.0)], mat, (x, y, 0), seg=14)
    p.turned([(z + 0.034, r * 0.8), (z + 0.050, r * 0.8), (z + 0.054, r * 0.62), (z + 0.054, 0.0)], body, (x, y, 0), seg=12)


def type_plate(p, x, y, w, h, title, sub, z=0.0, base="ai_champagne", ink="ink"):
    """Typenschild mit vier Nieten, erhabener Zeile und Strichcode; das Spiel darf darüber schreiben."""
    p.tile(rect(x, y, w, h), base, z, z + 0.005, 0.0015, r=min(w, h) * 0.12)
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.stud(x + sx * (w / 2 - h * 0.11), y + sy * (h / 2 - h * 0.11), h * 0.045, "steel", z + 0.005, 0.002, 6)
    p.words(title, h * 0.30, 0.004, ink, move(x, y + h * 0.19, z + 0.005), res=1)
    p.label(sub, h * 0.15, ink, move(x, y - h * 0.09), z + 0.005)
    at = x - w * 0.36
    for i, n in enumerate((1, 2, 1, 3, 1, 1, 2, 1, 3, 2, 1, 1, 2, 3, 1, 2, 1, 1)):
        bw = n * w * 0.0135
        p.quads([(at + bw / 2, y - h * 0.32, bw, h * 0.17)], ink, z + 0.005 + LIFT * 0.9)
        at += bw + w * 0.0165


def display(p, x, y, w, h, z=0.0, bezel="ai_black", tilt=0.0):
    """Bedienbildschirm: weicher Rahmen, dunkle Scheibe 3 mm vertieft. Text setzt das Spiel davor."""
    outer, inner = rounded(rect(x, y, w + 0.036, h + 0.036), 0.020, 4), rounded(rect(x, y, w, h), 0.008, 4)
    p.frame(outer, inner, bezel, z, z + 0.018, 0.006, 3, z + 0.010)
    p.hoop([[(*q, z + 0.013) for q in inner]] * 1 + [[(*q, z + 0.0131) for q in inset(inner, 0.001)]], "ai_screen", cap1=True)


# --- Vorschaubilder -------------------------------------------------------------------------------

def shoot(folder, name, shots, keep, size=(900, 1200)):
    """Bilder nur mit den Teilen aus keep; shots: [(Bildname, Blickpunkt, Zielpunkt, Brennweite)] in Koordinaten des Modells."""
    scene = lib.STAGE.scene
    home = lib.PARTS[keep[0]].object
    offset = home.matrix_world.translation.copy()
    for part in lib.PARTS.values():
        part.object.hide_render = part.name not in keep
    extra = []
    def add(ob):
        scene.collection.objects.link(ob)
        extra.append(ob)
        return ob
    cam = add(bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera")))
    for energy, angle, rot in ((2.6, 0.25, (52, 0, 32)), (0.9, 0.6, (60, 0, -58))):
        sun = add(bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", "SUN")))
        sun.data.energy, sun.data.angle = energy, angle
        sun.rotation_euler = tuple(math.radians(a) for a in rot)
    if home.matrix_world.translation.length < 1e6:
        floor = bpy.data.meshes.new("Boden")
        floor.from_pydata([(-6, -6, -0.001), (6, -6, -0.001), (6, 6, -0.001), (-6, 6, -0.001)], [], [(0, 1, 2, 3)])
        floor.materials.append(lib.material("concrete"))
        add(bpy.data.objects.new("Boden", floor)).location = offset
    world = bpy.data.worlds.new("Vorschau")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.78, 0.80, 0.86, 1), 0.75
    scene.world, scene.camera = world, cam
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 24
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.view_settings.view_transform = "Standard"
    os.makedirs(folder, exist_ok=True)
    for shot, eye, target, lens in shots:
        eye, target = (offset + (lib.G2B @ Vector((*v, 1.0))).to_3d() for v in (eye, target))
        cam.location = eye
        cam.rotation_euler = (target - eye).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        cam.data.sensor_fit = "VERTICAL"
        scene.render.filepath = os.path.join(folder, "%s_%s.png" % (name, shot))
        bpy.ops.render.render(write_still=True, scene=scene.name)
    for ob in extra:
        bpy.data.objects.remove(ob, do_unlink=True)
    for part in lib.PARTS.values():
        part.object.hide_render = False
