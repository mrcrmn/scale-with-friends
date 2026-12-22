"""Bausteine der Grafikkarten: Platine, Kontakte, Slotblech, Kanal, Kartons.

Gebraucht von build_gpus.py (Gaming) und gpu_enterprise.py (Rechenzentrum). Lage wie bei der T40:
Schauseite nach +Y, Slotblech bei -X, Goldkontakte bei +Z.
"""

import math

import bmesh
import bpy
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from swf_lib import X, Y, Z, cut, ribbon
from tech_parts import PRINT, Model, block, rect, slab, soften

BOARD = -0.0145               # Mitte der Platine über dem Ursprung, wie bei der T40


# --- Gemeinsame Teile der Karten ----------------------------------------------------------------

def board(p, x0, x1, z0, z1, mat, y=BOARD, th=0.0042):
    p.box(((x0 + x1) / 2, y, (z0 + z1) / 2), (x1 - x0, th, z1 - z0), mat, 0.0015, seg=1)


def fingers(p, x, z, n, mat, y=BOARD, reach=0.0105):
    """Goldene Kontaktleiste an der Längsseite der Platine; z ist die Platinenkante."""
    w = n * 0.0080 + 0.0060
    p.box((x, y, z + reach / 2 - 0.0005), (w, 0.0030, reach + 0.0010), mat, 0.0)
    for side in (-1, 1):
        p.quads_xz([(x - w / 2 + 0.0070 + k * 0.0080, z + reach / 2, 0.0052, reach * 0.86) for k in range(n) if k != 4],
                   "tape", y + side * 0.0017, side)


def bracket(p, x, h, z0, z1, mat="steel", y=0.0, screens=4, slots=9):
    """Slotblech; screens Bildschirmanschlüsse unten, slots Luftschlitze oben."""
    p.box((x, y, (z0 + z1) / 2), (0.0024, h, z1 - z0), mat, 0.0008, seg=1)
    with p.on("-x", (x - 0.0012, y, (z0 + z1) / 2)) as q:
        w = z1 - z0
        if screens:
            q.quads([((k - (screens - 1) / 2) * 0.022, -h * 0.21, 0.0150, 0.0060) for k in range(screens)], "ink", 0.0001)
        if slots:
            pitch = w * 0.80 / slots
            q.quads([((k - (slots - 1) / 2) * pitch, h * 0.20 if screens else 0.0, pitch * 0.55, h * (0.29 if screens else 0.62))
                     for k in range(slots)], "ink", 0.0001)


def fins(p, x0, x1, n, y, h, z, d, mat="steel", th=0.0022):
    """Lamellen quer zur Karte, an beiden Längsseiten zu sehen."""
    for k in range(n):
        p.box((x0 + (x1 - x0) * k / (n - 1), y, z), (th, h, d), mat, 0.0)


def underside(p, y, z=-0.0040, plate="", s=1.0):
    """Unterseite: nackte Platine mit Halterahmen und Bauteilen oder Rückplatte (plate: Farbe der Schlitze)."""
    with p.on("-y", (0.0, y, z)) as q:
        if plate:
            for k in range(5):
                x = 0.030 + k * 0.0130
                q.ink([(x, -0.026), (x + 0.0060, -0.026), (x + 0.0190, 0.026), (x + 0.0130, 0.026)], plate, 0.2)
            for x in (-0.118, 0.112):
                for t in (-1, 1):
                    q.screw(x, t * 0.040, 0.0030, "engine", z=-0.0004, h=0.0008)
            return
        q.ink(rect(0, 0, 0.050 * s, 0.050 * s), "engine", 0.2, 0.006 * s)
        q.ink(rect(0, 0, 0.034 * s, 0.034 * s), "ink", 0.4, 0.003 * s)
        for a in (-1, 1):
            for b in (-1, 1):
                q.screw(a * 0.0205 * s, b * 0.0205 * s, 0.0026 * s, "steel", h=0.0008)
        q.quads([(d * (0.046 + (k % 3) * 0.022) * s, (k // 3 - 0.5) * 0.034 * s, 0.013 * s, 0.009 * s) for k in range(6) for d in (-1, 1)], "ink", 0.0002)
        q.quads([(d * (0.040 + k * 0.009) * s, 0.0, 0.0050 * s, 0.0026 * s) for k in range(7) for d in (-1, 1)], "steel", 0.0002)


def plug_socket(p, x, y, z, w=0.0290, cols=4):
    """Stromanschluss an der freien Stirnseite (Rand bei x)."""
    p.box((x - 0.0075, y, z), (0.0150, 0.0130, w), "ink", 0.0020, seg=1)
    with p.on("+x", (x, y, z)) as q:
        q.quads([((k % cols - (cols - 1) / 2) * 0.0060, -0.0028 + (k // cols) * 0.0056, 0.0036, 0.0036) for k in range(cols * 2)],
                "tape", 0.0002)



def words(q, body, x, y, h, mat="ink", layer=1.0, turn=0.0, bold=0.014):
    """Schrift als flache Form, mittig um (x, y); h ist die Höhe eines Großbuchstabens."""
    font = bpy.data.curves.new("schrift", "FONT")
    font.body, font.size = body, 1.0 / 0.70                                    # groß bauen: winzige Schrift füllt Blender falsch
    font.align_x, font.align_y = "CENTER", "CENTER"
    font.resolution_u, font.offset = 2, bold
    ob = bpy.data.objects.new("schrift", font)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.curves.remove(font)
    bpy.data.meshes.remove(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
    q.merge(bm, mat, Matrix.Translation((x, y, PRINT * layer)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Diagonal((h, h, 1.0, 1.0)))


# --- Kartons --------------------------------------------------------------------------------------

BAND = 0.0014                 # Dicke des Klebebands
EDGE = 0.0028                 # Luft zwischen Karton und Außenmaß für Band und Aufdruck


class Carton(Model):
    """Karton im Außenmaß size, gebaut wie die Kartons in build_items.py."""

    def __init__(self, name, size, tape=0.045, flap=0.008, r=0.009, tape_mat="tape"):
        super().__init__(name)
        w, h, d = (v - 2 * EDGE for v in size)
        self.w, self.h, self.d, self.labels = w, h, d, []
        body = block((w, h - flap, d), "tint", (0, -flap / 2, 0), r, 2)
        grip = (0.062, 0.020)
        gy = h * 0.5 - max(0.030, h * 0.24)
        for s in (-1, 1):
            x0, x1 = sorted((s * (w / 2 - 0.016), s * w))
            cut(body, slab(rect(0, gy, *grip), "tint_dark", Z, Y, X, x0, x1, grip[1] * 0.499, 3), "DIFFERENCE")
        soften(body, 0.0025)
        self.skin([body])
        self.box((0, h / 2 - flap, 0), (w - 0.012, 0.008, d - 0.012), "tint_dark", 0.0)
        for s in (-1, 1):
            half = w / 2 - 0.0015
            lid = slab(rect(s * (half / 2 + 0.0015), 0, half, d), "tint", X, Z, Y, h / 2 - flap * 0.72, h / 2,
                       [r if (c > 0) == (s > 0) else 0.0 for c in (-1, 1, 1, -1)], 2)
            soften(lid, 0.0022)
            self.skin([lid])
        if tape:
            self.band(tape, min(0.12, h * 0.42), tape_mat)

    def band(self, width, drop, mat, x=0.0, teeth=6):
        """Klebeband längs über den Deckel und an beiden Seiten herunter; teeth Zacken am Ende (0: Banderole)."""
        y, z, k = self.h / 2 + BAND / 2, self.d / 2 + BAND / 2, 0.004
        path = [(0, y - drop, -z), (0, y - k, -z), (0, y - k * 0.3, -z + k * 0.3), (0, y, -z + k)]
        path += [(0, b, -c) for _x, b, c in reversed(path)]
        edge = [(width * (0.5 - (i + 0.5 * j) / teeth), -0.006 * j) for i in range(teeth) for j in (0, 1)] + [(-width / 2, 0)]
        with self.placed(Matrix.Translation((x, 0, 0))) as t:
            ribbon(t, path, width, BAND, mat)
            for name, at in (("-z", -self.d / 2), ("+z", self.d / 2)) if teeth else ():
                with t.on(name, (0, y - drop, at)) as q:
                    q.plate(edge + [(-width / 2, 0.004), (width / 2, 0.004)], mat, 0.0, BAND)

    def name_at(self, name, x, y, width, plate=0.0):
        """Platz für den Namen (druckt items/item_visual.gd); plate: helles Schild dieser Höhe dahinter."""
        if plate:
            with self.side(name) as q:
                q.ink(rect(x, y, width + 0.016, plate), "white", 1, 0.004)
        at = tech.face(name, self._middle(name)) @ Vector((x, y, PRINT * 3))
        n = Vector(tech.FACES[name][0]).cross(Vector(tech.FACES[name][1]))
        self.labels += [*at, math.atan2(n.x, n.z), width]

    def build(self, angle=32.0):
        ob = super().build(angle)
        if self.labels:
            ob["labels"] = self.labels
        return ob

    def _middle(self, name):
        at = {"x": (self.w / 2, 0, 0), "y": (0, self.h / 2, 0), "z": (0, 0, self.d / 2)}[name[1]]
        return [v if name[0] == "+" else -v for v in at]

    def side(self, name):
        return self.on(name, self._middle(name))
