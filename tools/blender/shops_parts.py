"""Bausteine für build_shops_decor.py: Schrift, Kugeln, Kartons, Tassen, Räder und die Vorschau in Gruppen.

Koordinaten wie überall: Y oben, Meter, Vorderseite nach -Z, Ursprung am Boden in der Mitte.
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt

import swf_lib as lib
import tech_parts as tech
from tech_parts import circle, rect

FONT = "Fredoka.ttf"


class M(tech.Model):
    """Modell mit Kürzeln für Möbel und Schilder."""

    def placed(self, xf):
        return _Placed(self, xf)

    def b(self, c, s, mat, r=0.008, rot=(0, 0, 0)):
        """Kleiner Quader mit einfacher Fase."""
        return self.box(c, s, mat, r, rot=rot, seg=1)

    def ball(self, c, r, mat, scale=(1, 1, 1), sub=2, rot=None):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
        xf = Matrix.Translation(Vector(c)) @ (lib._rot(rot) if rot else Matrix.Identity(4))
        return self.merge(bm, mat, xf @ Matrix.Diagonal(Vector((*scale, 1.0))))

    def blob(self, c, r, mat, seg=8, rings=5, scale=(1, 1, 1), rot=None):
        """Billige Kugel (Obst, Streusel) mit einstellbarer Auflösung."""
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=r)
        xf = Matrix.Translation(Vector(c)) @ (lib._rot(rot) if rot else Matrix.Identity(4)) @ Matrix.Rotation(-math.pi / 2, 4, "X")
        return self.merge(bm, mat, xf @ Matrix.Diagonal(Vector((scale[0], scale[2], scale[1], 1.0))))

    def up(self, profile, mat, c=(0, 0, 0), seg=20):
        """Drehkörper um die Hochachse; profile: [(Höhe, Radius)]."""
        return self.turned(profile, mat, c, "y", seg)

    def bar(self, a, b, r, mat, seg=6):
        """Dünner Stab ohne Fase."""
        return self.rod(a, b, r, mat, seg=seg, r=0.0)

    def sheet(self, grid, mat, thick=0.0):
        """Fläche aus einem Punktgitter [Zeile][Spalte], beidseitig sichtbar (thick > 0) oder nur vorn."""
        bm = bmesh.new()
        vs = [[bm.verts.new(Vector(p)) for p in row] for row in grid]
        for a, b in zip(vs, vs[1:]):
            for k in range(len(a) - 1):
                bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
        bm.normal_update()
        if thick > 0.0:
            bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thick)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return self.merge(bm, mat)

    def text(self, body, size, mat, x=0.0, y=0.0, z=0.0, bold=0.02, depth=0.0, align="CENTER", res=2, turn=0.0, squeeze=1.0):
        """Schrift in der x-y-Ebene (für q aus on()); bold relativ zur Größe, depth in Metern nach vorn."""
        bm = _glyphs(body, size, bold, align, res)
        if depth > 0.0:
            rim = [e for e in bm.edges if e.is_boundary]
            wall = bmesh.ops.extrude_edge_only(bm, edges=rim)
            for v in wall["geom"]:
                if isinstance(v, bmesh.types.BMVert):
                    v.co.z -= depth
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            if sum(f.normal.z * f.calc_area() for f in bm.faces) < 0:
                bmesh.ops.reverse_faces(bm, faces=bm.faces)
        for v in bm.verts:
            v.co.x *= squeeze
        return self.merge(bm, mat, Matrix.Translation((x, y, z + depth)) @ Matrix.Rotation(turn, 4, "Z"))


def _glyphs(body, size, bold, align, res):
    """Schrift als flaches Netz ohne Überschneidungen: Umriss verbreitern und alles zu einer Fläche vereinen."""
    cu = bpy.data.curves.new("schrift", "FONT")
    cu.body = body
    cu.font = bpy.data.fonts.load(os.path.join(lib.ROOT, "assets", "fonts", FONT), check_existing=True)
    cu.size, cu.resolution_u = 1.0, res
    cu.space_character = 1.0 + bold * 2.4
    cu.align_x, cu.align_y = align, "CENTER"
    ob = bpy.data.objects.new("schrift", cu)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.objects.remove(ob)
    bpy.data.curves.remove(cu)
    bpy.data.meshes.remove(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
    if bold > 0.0:
        done = bmesh.new()
        todo = set(bm.faces)
        while todo:                                                            # jede Insel für sich, nah am Ursprung (Genauigkeit)
            island, open_ = set(), [todo.pop()]
            while open_:
                f = open_.pop()
                island.add(f)
                for e in f.edges:
                    for g in e.link_faces:
                        if g in todo:
                            todo.discard(g)
                            open_.append(g)
            _embolden(done, island, bold)
        bm.free()
        bm = done
    bmesh.ops.dissolve_limit(bm, angle_limit=0.05, verts=bm.verts, edges=bm.edges)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.normal_update()
    bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.normal.z < 0.0])
    for v in bm.verts:
        v.co *= size
    bm.normal_update()
    return bm


def _embolden(out_bm, island, bold):
    """Ein Buchstabe: Fläche, Streifen an jeder Kante und Achtecke an jeder Ecke zu einem Umriss vereinen."""
    verts = list({v for f in island for v in f.verts})
    zero = Vector((min(v.co.x for v in verts), min(v.co.y for v in verts)))
    pts = [v.co.to_2d() - zero for v in verts]
    index = {v: k for k, v in enumerate(verts)}
    faces = [[index[v] for v in f.verts] for f in island]
    rim = [e for e in {e for f in island for e in f.edges} if e.is_boundary]
    for e in rim:
        a, b = (pts[index[v]] for v in e.verts)
        d = b - a
        n = Vector((-d.y, d.x)).normalized() * bold
        m = len(pts)
        pts += [a - n, b - n, b + n, a + n]
        faces.append([m, m + 1, m + 2, m + 3])
    for v in {v for e in rim for v in e.verts}:
        m = len(pts)
        pts += [pts[index[v]] + Vector((math.cos(math.tau * k / 8 + 0.1), math.sin(math.tau * k / 8 + 0.1))) * bold for k in range(8)]
        faces.append(list(range(m, m + 8)))
    out = delaunay_2d_cdt(pts, [], faces, 1, 1e-5)
    bm = bmesh.new()
    vs = [bm.verts.new((v.x, v.y, 0.0)) for v in out[0]]
    for f, source in zip(out[2], out[5]):
        if source:                                                             # leere Liste = Loch
            bm.faces.new([vs[k] for k in f])
    _tidy(bm, 0.007)
    new = {v: out_bm.verts.new((v.co.x + zero.x, v.co.y + zero.y, 0.0)) for v in bm.verts}
    for f in bm.faces:
        out_bm.faces.new([new[v] for v in f.verts])
    bm.free()


def _tidy(bm, eps):
    """Umrisse auf die nötigen Punkte ausdünnen und die Fläche neu füllen."""
    follow = {}
    for e in bm.edges:
        if e.is_boundary:
            loop = e.link_loops[0]
            follow.setdefault(loop.vert, []).append(loop.link_loop_next.vert)
    loops = []
    while follow:
        start = next(iter(follow))
        ring, v = [], start
        while v in follow:
            ring.append(v.co.to_2d())
            nxt = follow[v].pop()
            if not follow[v]:
                del follow[v]
            v = nxt
            if v is start:
                break
        if len(ring) > 2 and abs(lib.area(ring)) > 2e-4:                       # Splitter überspringen
            half = max(range(len(ring)), key=lambda k: (ring[k] - ring[0]).length)
            ring = _thin(ring[:half + 1], eps)[:-1] + _thin(ring[half:] + ring[:1], eps)[:-1]
            if len(ring) > 2:
                loops.append(ring)
    pts, edges = [], []
    for ring in loops:
        m = len(pts)
        pts += ring
        edges += [(m + k, m + (k + 1) % len(ring)) for k in range(len(ring))]
    out = delaunay_2d_cdt(pts, edges, [], 0, 1e-5)
    bm.clear()
    vs = [bm.verts.new((v.x, v.y, 0.0)) for v in out[0]]
    for f in out[2]:
        c = sum((out[0][k] for k in f), Vector((0.0, 0.0))) / len(f)
        inside = False
        for ring in loops:
            for a, b in zip(ring, ring[1:] + ring[:1]):
                if (a.y > c.y) != (b.y > c.y) and c.x < a.x + (c.y - a.y) * (b.x - a.x) / (b.y - a.y):
                    inside = not inside
        if inside:
            bm.faces.new([vs[k] for k in f])


def _thin(pts, eps):
    """Ramer-Douglas-Peucker."""
    a, b = pts[0], pts[-1]
    d = b - a
    far, at_ = 0.0, 0
    for k in range(1, len(pts) - 1):
        w = pts[k] - a
        dist = abs(d.x * w.y - d.y * w.x) / d.length if d.length > 1e-9 else w.length
        if dist > far:
            far, at_ = dist, k
    if far <= eps:
        return [a, b]
    return _thin(pts[:at_ + 1], eps)[:-1] + _thin(pts[at_:], eps)


class _Placed:
    def __init__(self, owner, xf):
        self.owner, self.xf = owner, xf

    def __enter__(self):
        self.sub = M("tmp")
        return self.sub

    def __exit__(self, kind, *_):
        if kind is None:
            self.owner.merge(self.sub.bm, None, self.xf)
        return False


def at(x=0.0, y=0.0, z=0.0, yaw=0.0, pitch=0.0, roll=0.0, scale=1.0):
    return Matrix.Translation((x, y, z)) @ lib._rot((pitch, yaw, roll)) @ Matrix.Scale(scale, 4)


def ellipse(x, y, rx, ry, n=20):
    return [(x + rx * math.cos(math.tau * k / n), y + ry * math.sin(math.tau * k / n)) for k in range(n)]


def star(x, y, r, inner, n, turn=0.0):
    return [(x + (r if k % 2 == 0 else inner) * math.sin(math.pi * k / n + turn),
             y + (r if k % 2 == 0 else inner) * math.cos(math.pi * k / n + turn)) for k in range(2 * n)]


def arc(x, y, r, a0, a1, n=8):
    return [(x + r * math.cos(a0 + (a1 - a0) * k / n), y + r * math.sin(a0 + (a1 - a0) * k / n)) for k in range(n + 1)]


def band(points, width):
    """Umriss eines Strichs mit fester Breite entlang einer Linie (für gezeichnete Linien)."""
    left, right = [], []
    for i, p in enumerate(points):
        a, b = Vector(points[max(i - 1, 0)]), Vector(points[min(i + 1, len(points) - 1)])
        d = (b - a).normalized()
        w = (width[i] if isinstance(width, (list, tuple)) else width) * 0.5
        left.append((p[0] - d.y * w, p[1] + d.x * w))
        right.append((p[0] + d.y * w, p[1] - d.x * w))
    return left + right[::-1]


# --- Wiederkehrende Gegenstände -----------------------------------------------------------------

def carton(p, x, y, z, w, h, d, mat="card", yaw=0.0, tape=True, print_=None):
    """Geschlossener Karton mit Klebeband; print_: Funktion(q, s) zeichnet auf die Vorderseite."""
    with p.placed(at(x, y, z, yaw)) as q:
        q.b((0, h / 2, 0), (w, h, d), mat, 0.007)
        if tape:
            q.b((0, h - 0.0006, 0), (0.055, 0.004, d + 0.003), "tape", 0.0)
            q.b((0, h - 0.05, 0), (0.0552, 0.1, d + 0.004), "tape", 0.0)
        if print_:
            with q.on("-z", (0, h / 2, -d / 2 - 0.0005)) as f:
                print_(f, min(w, h))


def open_carton(p, x, y, z, w, h, d, mat="card", yaw=0.0):
    """Offener Karton mit vier Laschen."""
    t = 0.012
    with p.placed(at(x, y, z, yaw)) as q:
        q.b((0, t / 2 + 0.03, 0), (w - t, t, d - t), mat, 0.0)
        for s in (-1, 1):
            q.b((s * (w - t) / 2, h / 2, 0), (t, h, d), mat, 0.003)
            q.b((0, h / 2, s * (d - t) / 2), (w - t * 2, h, t), mat, 0.003)
            q.b((s * (w / 2 + 0.07), h - 0.045, 0), (0.17, 0.008, d - 0.02), mat, 0.0, rot=(0, 0, -s * 0.72))
            q.b((0, h - 0.035, s * (d / 2 + 0.065)), (w - 0.02, 0.008, 0.16), mat, 0.0, rot=(s * 0.62, 0, 0))


def cup(p, x, y, z, r=0.045, mat="white", drink="shop_choco", saucer=True, seg=14):
    """Kaffeetasse mit Henkel, Crema und Untertasse."""
    with p.placed(at(x, y, z, x * 7.0 + z * 5.0)) as q:
        lift = 0.0
        if saucer:
            q.up([(0.0, 0.0), (0.004, r * 1.1), (0.014, r * 1.75), (0.018, r * 1.75), (0.009, r * 1.05), (0.009, 0.0)], mat, seg=seg)
            lift = 0.009
        q.up([(lift, 0.0), (lift, r * 0.62), (lift + r * 0.5, r * 0.92), (lift + r * 1.35, r), (lift + r * 1.35, r * 0.88), (lift + r * 1.2, r * 0.86)],
             mat, seg=seg)
        q.up([(lift + r * 1.2, 0.0), (lift + r * 1.2, r * 0.87), (lift + r * 1.1, 0.0)], drink, seg=seg)
        q.tube([(r * 0.9, lift + r * 1.1, 0), (r * 1.4, lift + r * 1.05, 0), (r * 1.45, lift + r * 0.65, 0), (r * 0.85, lift + r * 0.4, 0)], r * 0.13, mat, seg=5)


def wheel(p, c, r, w, axis="x", rim="white", hub="steel", seg=20, spokes=0):
    """Kleines Rad: Reifen, Felge und Nabe."""
    with p.placed(Matrix.Translation(Vector(c)) @ (Matrix.Identity(4) if axis == "x" else Matrix.Rotation(math.pi / 2, 4, "Y"))) as q:
        h = w / 2
        q.lathe([(-h * 0.8, r * 0.7), (-h, r * 0.8), (-h, r * 0.93), (-h * 0.6, r), (h * 0.6, r), (h, r * 0.93), (h, r * 0.8), (h * 0.8, r * 0.7)],
                "tire", seg=seg)
        if spokes:
            q.lathe([(-h * 0.45, r * 0.68), (-h * 0.45, r * 0.74), (h * 0.45, r * 0.74), (h * 0.45, r * 0.68)], rim, seg=seg)
            for k in range(spokes):
                a = math.tau * k / spokes
                q.bar((h * (0.5 if k % 2 else -0.5), 0, 0), (0, math.cos(a) * r * 0.7, math.sin(a) * r * 0.7), 0.0035, rim, 4)
            q.cyl((0, 0, 0), r * 0.09, w * 1.3, hub, "x", seg=10, r=0.0)
        else:
            q.lathe([(-h * 0.7, 0.0), (-h * 0.7, r * 0.3), (-h * 0.45, r * 0.62), (-h * 0.75, r * 0.72), (h * 0.75, r * 0.72), (h * 0.45, r * 0.62),
                     (h * 0.7, r * 0.3), (h * 0.7, 0.0)], rim, seg=seg)
            q.cyl((0, 0, 0), r * 0.2, w * 1.02, hub, "x", seg=10, r=0.004)


def cable_coil(p, c, r, mat, turns=3, wire=0.009, face="z"):
    """Aufgewickeltes Kabel mit Bändchen."""
    turn = Matrix.Identity(4) if face == "z" else Matrix.Rotation(math.pi / 2, 4, "X" if face == "y" else "Y")
    with p.placed(Matrix.Translation(Vector(c)) @ turn) as q:
        for k in range(turns):
            q.torus((0, 0, (k - (turns - 1) / 2) * wire * 1.7), r * (1.0 - 0.07 * (k % 2)), wire, mat, "z", seg=14, sides=5)
        q.b((0, r * 0.97, 0), (wire * 3.0, wire * 3.4, wire * turns * 2.1), "ink", 0.0)


def bulb(p, c, r=0.045, mat="shop_bulb", cap="ink", down=True):
    """Glühbirne mit Fassung."""
    s = -1 if down else 1
    x, y, z = c
    p.up([(y, 0.0), (y, r * 0.5), (y + s * r * 0.7, r * 0.5), (y + s * r * 0.7, 0.0)] if s > 0
         else [(y - r * 0.7, 0.0), (y - r * 0.7, r * 0.5), (y, r * 0.5), (y, 0.0)], cap, (x, 0, z), seg=8)
    p.blob((x, y + s * r * 1.45, z), r, mat, seg=8, rings=6, scale=(1, 1.15, 1))


# --- Vorschau in Gruppen: --preview <ordner> [--only a,b] [--view dx,dy,dz] ------------------------

def preview(stage, folder, groups):
    """Ein Bild je Gruppe [(Name, [Modelle], Blickrichtung)]; die Modelle stehen nebeneinander."""
    parts = dict(lib.PARTS)
    kids = {}
    for k, v in parts.items():
        if v.parent:
            kids.setdefault(v.parent, []).append(k)
    home = {k: v.object.location.copy() for k, v in parts.items()}
    for name, names, direction in groups:
        lib.PARTS.clear()
        x = 0.0
        shown = set()
        for n in names:
            shown |= {n, *kids.get(n, [])}
        for k, v in parts.items():
            v.object.hide_render = k not in shown
            if k in shown:
                lib.PARTS[k] = v
        for n in names:
            ob = parts[n].object
            box = [Vector(c) for c in ob.bound_box]
            lo, hi = min(v.x for v in box), max(v.x for v in box)
            ob.location = (x + lo, 0, 0) if False else (x - hi, 0, 0)
            x -= hi - lo + 0.25
        stage.preview(folder, [(name, direction, 0.0)])
        for ob in [o for o in stage.scene.collection.objects if o.type in ("CAMERA", "LIGHT")]:
            bpy.data.objects.remove(ob)
    lib.PARTS.clear()
    lib.PARTS.update(parts)
    for k, v in parts.items():
        v.object.hide_render = False
        v.object.location = home[k]
