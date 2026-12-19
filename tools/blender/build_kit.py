"""Gebäude-Bausatz für Valley County (Blender 4.x/5.x, über das Blender-MCP oder blender -b -P).

Baut in einer eigenen Szene „SWF_Kit“ alle Bauteile und exportiert sie nach
assets/models/kit.glb. Die Szene des Nutzers bleibt unberührt.

Konventionen (in Godot-Koordinaten, Y oben, Vorderseite +Z):
- Rastermaß 3 m. Wandteile reichen von x -1.5 bis 1.5, y 0 bis 3, Außenfläche bei z = 0,
  Wand nach innen bis z = -0.25. Hallenwände sind 6 m hoch.
- Ursprung jedes Teils unten in der Mitte seiner Außenfläche (Dächer: Mitte der Traufhöhe).
- Materialnamen bestimmen in Godot die Farbe: tint (Farbe je Gebäude), trim, glass, door,
  metal, base, accent, fence, wood. Kit.gd ordnet sie der Palette zu.
"""

import math
import random
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))) if "__file__" in globals() else "D:/Godot/scale-with-friends"
OUT = os.path.join(ROOT, "assets", "models", "kit.glb")
SCENE = "SWF_Kit"
MATS = ["tint", "trim", "glass", "door", "metal", "base", "accent", "fence", "wood"]
PREVIEW = {
    "tint": (0.95, 0.89, 0.78, 1), "trim": (0.98, 0.97, 0.95, 1), "glass": (1.0, 0.9, 0.66, 1),
    "door": (0.6, 0.65, 0.78, 1), "metal": (0.66, 0.68, 0.76, 1), "base": (0.85, 0.82, 0.77, 1),
    "accent": (1.0, 0.6, 0.64, 1), "fence": (0.66, 0.68, 0.76, 0.35), "wood": (0.7, 0.53, 0.4, 1),
}

# Godot (x, y, z) -> Blender (x, -z, y)
G2B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def material(name):
    m = bpy.data.materials.get("kit_" + name) or bpy.data.materials.new("kit_" + name)
    m.diffuse_color = PREVIEW[name]
    return m


class Piece:
    """Sammelt Klötze, Zylinder und Prismen (in Godot-Koordinaten) zu einem Mesh."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()

    def _add(self, geom_verts, mat, xf):
        verts = [v for v in geom_verts if isinstance(v, bmesh.types.BMVert)]
        bmesh.ops.transform(self.bm, matrix=G2B @ xf, verts=verts)
        faces = {f for v in verts for f in v.link_faces}
        for f in faces:
            f.material_index = MATS.index(mat)

    def box(self, center, size, mat="tint", rot=(0, 0, 0)):
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        xf = (Matrix.Translation(Vector(center)) @ _rot(rot) @ Matrix.Diagonal(Vector((*size, 1.0))))
        self._add(r["verts"], mat, xf)

    def cyl(self, center, radius, height, mat="metal", seg=12, radius2=None, rot=(0, 0, 0)):
        r = bmesh.ops.create_cone(self.bm, cap_ends=True, segments=seg, radius1=radius,
                                  radius2=radius if radius2 is None else radius2, depth=height)
        # Kegel steht in Blender entlang Z, in Godot-Koordinaten also entlang Y: zurückdrehen
        xf = Matrix.Translation(Vector(center)) @ _rot(rot) @ G2B.inverted()
        self._add(r["verts"], mat, xf)

    def ball(self, center, radius, mat="tint", scale=(1, 1, 1), subdiv=2, jitter=0.0, seed=1):
        """Kugel (Ikosaeder), optional gestaucht und unregelmäßig (Steine, Laub)."""
        r = bmesh.ops.create_icosphere(self.bm, subdivisions=subdiv, radius=radius)
        verts = [v for v in r["verts"] if isinstance(v, bmesh.types.BMVert)]
        if jitter > 0.0:
            rnd = random.Random(seed)
            for v in verts:
                v.co *= 1.0 + rnd.uniform(-jitter, jitter)
        xf = Matrix.Translation(Vector(center)) @ Matrix.Diagonal(Vector((*scale, 1.0))) @ G2B.inverted()
        self._add(verts, mat, xf)

    def prism(self, pts, depth, mat="tint", z0=0.0):
        """Senkrechtes Prisma aus einem Umriss in der x-y-Ebene, von z0 nach z0 - depth."""
        front = [self.bm.verts.new((p[0], p[1], z0)) for p in pts]
        back = [self.bm.verts.new((p[0], p[1], z0 - depth)) for p in pts]
        faces = [self.bm.faces.new(front), self.bm.faces.new(list(reversed(back)))]
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            faces.append(self.bm.faces.new((front[i], back[i], back[j], front[j])))
        self._add(front + back, mat, Matrix.Identity(4))

    def build(self, bevel=0.035, at=(0, 0, 0)):
        bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.0001)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for m in MATS:
            me.materials.append(material(m))
        for p in me.polygons:
            p.use_smooth = True
        ob = bpy.data.objects.new(self.name, me)
        bpy.data.scenes[SCENE].collection.objects.link(ob)
        ob.location = at
        if bevel > 0:
            mod = ob.modifiers.new("Weich", "BEVEL")
            mod.width = bevel
            mod.segments = 2
            mod.limit_method = "ANGLE"
            mod.angle_limit = math.radians(35)
            mod.harden_normals = True
        return ob


def _rot(rot):
    return Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X") @ Matrix.Rotation(rot[2], 4, "Z")


# --- Wohnhäuser ---------------------------------------------------------------------------

def plinth_and_band(p, width=3.0, height=3.0):
    p.box((0, 0.15, 0.02), (width, 0.3, 0.06), "base")
    p.box((0, height - 0.06, 0.02), (width, 0.12, 0.05), "trim")


def wall(at):
    p = Piece("wall")
    p.box((0, 1.5, -0.125), (3.0, 3.0, 0.25))
    plinth_and_band(p)
    p.build(at=at)


def hole_wall(p, x0, x1, y0, y1, height=3.0, width=3.0, depth=0.25):
    """Wand mit rechteckiger Öffnung von (x0, y0) bis (x1, y1)."""
    hw = width * 0.5
    z = -depth * 0.5
    if x0 > -hw:
        p.box(((x0 - hw) * 0.5, height * 0.5, z), (x0 + hw, height, depth))
    if x1 < hw:
        p.box(((x1 + hw) * 0.5, height * 0.5, z), (hw - x1, height, depth))
    if y0 > 0:
        p.box(((x0 + x1) * 0.5, y0 * 0.5, z), (x1 - x0, y0, depth))
    if y1 < height:
        p.box(((x0 + x1) * 0.5, (y1 + height) * 0.5, z), (x1 - x0, height - y1, depth))


def frame(p, x0, x1, y0, y1, t=0.09, sill=True):
    cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
    w, h = x1 - x0, y1 - y0
    p.box((x0 - t * 0.5 + 0.02, cy, 0.0), (t, h + t * 2 - 0.04, 0.12), "trim")
    p.box((x1 + t * 0.5 - 0.02, cy, 0.0), (t, h + t * 2 - 0.04, 0.12), "trim")
    p.box((cx, y1 + t * 0.5 - 0.02, 0.0), (w + t * 2, t, 0.12), "trim")
    if sill:
        p.box((cx, y0 - 0.04, 0.07), (w + 0.3, 0.09, 0.2), "trim")
    elif y0 > 0.01:
        p.box((cx, y0 - t * 0.5 + 0.02, 0.0), (w + t * 2, t, 0.12), "trim")


def wall_window(at):
    p = Piece("wall_window")
    x0, x1, y0, y1 = -0.65, 0.65, 0.95, 2.35
    hole_wall(p, x0, x1, y0, y1)
    frame(p, x0, x1, y0, y1)
    p.box((0, (y0 + y1) * 0.5, -0.14), (x1 - x0, y1 - y0, 0.04), "glass")
    p.box((0, (y0 + y1) * 0.5, -0.12), (0.05, y1 - y0, 0.05), "trim")   # Sprosse
    plinth_and_band(p)
    p.build(at=at)


def wall_door(at):
    p = Piece("wall_door")
    x0, x1, y0, y1 = -0.55, 0.55, 0.0, 2.2
    hole_wall(p, x0, x1, y0, y1)
    frame(p, x0, x1, y0, y1, sill=False)
    p.box((0, 1.1, -0.1), (1.1, 2.2, 0.06), "door")
    p.box((0, 1.65, -0.06), (0.5, 0.5, 0.03), "glass")
    p.box((0.38, 1.05, -0.04), (0.12, 0.05, 0.06), "trim")
    p.box((0, 2.52, 0.35), (1.6, 0.1, 0.75), "trim")                     # Vordach
    p.box((0, 0.05, 0.4), (1.5, 0.1, 0.8), "base")                       # Stufe
    p.box((-1.05, 0.15, 0.02), (0.9, 0.3, 0.06), "base")
    p.box((1.05, 0.15, 0.02), (0.9, 0.3, 0.06), "base")
    p.box((0, 2.94, 0.02), (3.0, 0.12, 0.05), "trim")
    p.build(at=at)


def wall_shop(at):
    p = Piece("wall_shop")
    x0, x1, y0, y1 = -1.25, 1.25, 0.4, 2.6
    hole_wall(p, x0, x1, y0, y1)
    frame(p, x0, x1, y0, y1, sill=False)
    p.box((0, (y0 + y1) * 0.5, -0.14), (x1 - x0, y1 - y0, 0.04), "glass")
    p.box((0, 0.2, 0.02), (3.0, 0.4, 0.06), "base")
    p.box((0, 2.94, 0.02), (3.0, 0.12, 0.05), "trim")
    p.build(at=at)


def corner(at):
    p = Piece("corner")
    p.box((0, 1.5, 0), (0.34, 3.0, 0.34), "trim")
    p.build(at=at)


SPAN = 9.0          # Haustiefe unter dem Satteldach
RISE = 2.6
EAVE = 0.5


def roof_gable(at):
    """3 m langes Stück Satteldach über 9 m Tiefe, First entlang X, Ursprung = Traufhöhe Mitte."""
    p = Piece("roof_gable")
    half = SPAN * 0.5 + EAVE
    a = math.atan2(RISE, SPAN * 0.5)
    t = 0.24
    length = half / math.cos(a)
    for s in (-1, 1):
        cz = s * half * 0.5
        cy = RISE - half * 0.5 * math.tan(a) + t * 0.5 / math.cos(a)
        p.box((0, cy, cz), (3.0, t, length), "tint", rot=(s * a, 0, 0))
    p.box((0, RISE + 0.3, 0), (3.0, 0.16, 0.4), "trim")                  # Firstkappe
    p.build(bevel=0.03, at=at)


def gable_end(at):
    """Dreieckige Giebelwand über einer 9 m tiefen Seite (Außenfläche z = 0)."""
    p = Piece("gable_end")
    h = SPAN * 0.5
    p.prism([(-h, 0.0), (h, 0.0), (0.0, RISE)], 0.25, "tint")
    p.box((0, 1.0, 0.02), (0.6, 0.6, 0.06), "trim")                     # Rundfenster-Ersatz
    p.box((0, 1.0, 0.04), (0.42, 0.42, 0.05), "glass")
    p.build(bevel=0.02, at=at)


def chimney(at):
    p = Piece("chimney")
    p.box((0, 1.0, 0), (0.7, 2.0, 0.7), "base")
    p.box((0, 2.05, 0), (0.86, 0.14, 0.86), "trim")
    p.build(at=at)


def awning(at):
    """Markise über 3 m Breite, Streifen in Gebäudefarbe und Weiß."""
    p = Piece("awning")
    a = math.radians(24)
    for i in range(6):
        x = -1.5 + 0.25 + i * 0.5
        p.box((x, 2.75, 0.65), (0.5, 0.06, 1.4), "tint" if i % 2 == 0 else "trim", rot=(a, 0, 0))
        p.box((x, 2.38, 1.33), (0.5, 0.22, 0.05), "tint" if i % 2 == 0 else "trim")
    p.build(bevel=0.015, at=at)


# --- Hallen und Gewerbe ------------------------------------------------------------------

HALL_H = 6.0


def hall_ribs(p, width, height, y0=0.5):
    n = int(width / 0.5)
    for i in range(n):
        x = -width * 0.5 + 0.25 + i * 0.5
        p.box((x, (height + y0) * 0.5, 0.03), (0.16, height - y0, 0.06), "tint")


def hall_wall(at):
    p = Piece("hall_wall")
    p.box((0, HALL_H * 0.5, -0.15), (3.0, HALL_H, 0.3))
    hall_ribs(p, 3.0, HALL_H - 0.2)
    p.box((0, 0.25, 0.04), (3.0, 0.5, 0.12), "base")
    p.box((0, HALL_H - 0.1, 0.06), (3.0, 0.2, 0.14), "trim")
    p.build(bevel=0.02, at=at)


def hall_window(at):
    p = Piece("hall_window")
    y0, y1 = 3.8, 4.9
    hole_wall(p, -1.5, 1.5, y0, y1, height=HALL_H, depth=0.3)
    p.box((0, (y0 + y1) * 0.5, -0.16), (3.0, y1 - y0, 0.04), "glass")
    p.box((0, y0 - 0.05, 0.03), (3.0, 0.1, 0.12), "trim")
    p.box((0, y1 + 0.05, 0.03), (3.0, 0.1, 0.12), "trim")
    p.box((0, 0.25, 0.04), (3.0, 0.5, 0.12), "base")
    p.box((0, HALL_H - 0.1, 0.06), (3.0, 0.2, 0.14), "trim")
    for i in range(6):
        x = -1.25 + i * 0.5
        p.box((x, 2.15, 0.03), (0.16, 3.3, 0.06), "tint")
    p.build(bevel=0.02, at=at)


def hall_door(at):
    """6 m breites Wandstück mit Rolltor (4,6 × 4,6 m)."""
    p = Piece("hall_door")
    x0, x1, y1 = -2.3, 2.3, 4.6
    hole_wall(p, x0, x1, 0.0, y1, height=HALL_H, width=6.0, depth=0.3)
    for i in range(int(y1 / 0.3)):
        p.box((0, 0.15 + i * 0.3, -0.2), (x1 - x0, 0.26, 0.05), "metal")
    p.box((0, y1 + 0.2, 0.05), (x1 - x0 + 0.5, 0.4, 0.2), "trim")
    for s in (-1, 1):
        p.box((s * (x1 + 0.12), y1 * 0.5, 0.03), (0.24, y1, 0.12), "accent")
        p.box((s * (x1 + 0.45), 0.6, 0.35), (0.3, 1.2, 0.3), "accent")     # Rammschutz
    p.box((0, HALL_H - 0.1, 0.06), (6.0, 0.2, 0.14), "trim")
    p.build(bevel=0.02, at=at)


def container(at):
    """ISO-Container 6 × 2,6 × 2,4 m, Ursprung unten Mitte, Türen nach +X."""
    p = Piece("container")
    L, H, D = 6.06, 2.59, 2.44
    p.box((0, H * 0.5, 0), (L - 0.1, H - 0.1, D - 0.1))
    for i in range(int(L / 0.4)):
        x = -L * 0.5 + 0.3 + i * 0.4
        for s in (-1, 1):
            p.box((x, H * 0.5, s * (D * 0.5 - 0.02)), (0.18, H - 0.3, 0.06), "tint")
    for x in (-L * 0.5, L * 0.5):
        for z in (-D * 0.5, D * 0.5):
            p.box((x - math.copysign(0.08, x), H * 0.5, z - math.copysign(0.08, z)), (0.16, H, 0.16), "trim")
    for s in (-1, 1):
        p.box((L * 0.5 - 0.02, H * 0.5, s * 0.3), (0.05, H - 0.4, 0.06), "trim")
    p.build(bevel=0.02, at=at)


def crane(at):
    """Containerbrücke: Portal 16 × 12 m, Ausleger nach +Z übers Wasser."""
    p = Piece("crane")
    W, D, H = 16.0, 12.0, 22.0
    for x in (-W * 0.5, W * 0.5):
        for z in (-D * 0.5, D * 0.5):
            p.box((x, H * 0.5, z), (0.9, H, 0.9))
            p.box((x, 0.4, z), (1.6, 0.8, 2.4), "metal")                 # Fahrwerk
        p.box((x, H, 0), (1.1, 1.1, D + 1.0))
        p.box((x, 8.0, 0), (0.6, 0.6, D))
        p.box((x, 11.0, 0), (0.5, 0.5, math.hypot(D, 14.0)), rot=(math.atan2(14.0, D), 0, 0))
    for z in (-D * 0.5, D * 0.5):
        p.box((0, H, z), (W + 0.9, 1.4, 1.1))
    # Ausleger und Gegengewicht
    p.box((0, H + 2.2, 9.0), (W - 2.0, 1.6, 40.0))
    for s in (-1, 1):
        p.box((s * (W * 0.5 - 1.5), H + 2.2, 9.0), (0.4, 2.6, 40.0), "trim")
    p.box((0, H + 6.5, -4.0), (3.0, 8.0, 3.0))                             # Mast
    for s in (-1, 1):
        a = math.atan2(6.0, 30.0)
        p.box((s * 1.2, H + 6.5 - 3.0, 12.0), (0.12, 0.12, 31.5), "metal", rot=(a, 0, 0))
    p.box((0, H + 4.0, -7.5), (8.0, 3.2, 5.0), "trim")                      # Maschinenhaus
    p.box((0, H + 0.2, 6.5 + 3.0), (2.2, 2.0, 2.0), "glass")                 # Kanzel
    p.box((0, H - 5.0, 18.0), (4.0, 0.8, 2.6), "metal")                     # Spreader
    for s in (-1, 1):
        p.box((s * 1.4, H - 1.6, 18.0), (0.06, 6.4, 0.06), "metal")
    p.build(bevel=0.05, at=at)


def transformer(at):
    p = Piece("transformer")
    p.box((0, 0.2, 0), (3.6, 0.4, 2.8), "base")
    p.box((0, 1.7, 0), (3.0, 2.6, 2.0), "metal")
    for i in range(9):
        x = -1.4 + i * 0.35
        for s in (-1, 1):
            p.box((x, 1.6, s * 1.18), (0.08, 2.0, 0.36), "metal")
    for i in range(3):
        x = -0.9 + i * 0.9
        p.cyl((x, 3.55, 0.4), 0.14, 1.1, "trim", seg=10)
        for k in range(4):
            p.cyl((x, 3.15 + k * 0.25, 0.4), 0.22, 0.08, "trim", seg=10)
    p.cyl((0.0, 3.4, -0.5), 0.35, 2.6, "metal", seg=12, rot=(0, 0, math.pi * 0.5))
    p.box((1.2, 1.4, 1.05), (0.4, 0.5, 0.06), "accent")                    # Warnschild
    p.build(bevel=0.03, at=at)


def pylon(at):
    """Strommast 26 m, Leitungen quer zur Blickrichtung (entlang X)."""
    p = Piece("pylon")
    H = 26.0
    base, top = 3.2, 0.9
    lean = math.atan2(base - top, H)
    for sx in (-1, 1):
        for sz in (-1, 1):
            mid = (base + top) * 0.25
            p.box((sx * mid, H * 0.5, sz * mid), (0.22, H / math.cos(lean), 0.22), "metal",
                  rot=(-sz * lean, 0, sx * lean))
    for k in range(6):
        y = 2.0 + k * 4.0
        w = base - (base - top) * (y / H)
        for s in (-1, 1):
            p.box((0, y, s * w * 0.5), (w, 0.14, 0.14), "metal")
            p.box((s * w * 0.5, y, 0), (0.14, 0.14, w), "metal")
            p.box((0, y + 2.0, s * w * 0.5), (math.hypot(w, 4.0), 0.1, 0.1), "metal", rot=(0, 0, s * math.atan2(4.0, w)))
    for y, w in ((H - 6.0, 9.0), (H - 1.5, 6.0)):
        p.box((0, y, 0), (w, 0.35, 0.5), "metal")
        for s in (-1, 1):
            p.cyl((s * (w * 0.5 - 0.3), y - 0.7, 0), 0.12, 1.2, "trim", seg=8)
    p.build(bevel=0.0, at=at)


def fence(at):
    p = Piece("fence")
    for x in (-1.5, 1.5):
        p.cyl((x, 1.0, 0), 0.05, 2.0, "metal", seg=8)
    for y in (0.1, 1.95):
        p.box((0, y, 0), (3.0, 0.05, 0.05), "metal")
    p.box((0, 1.02, 0), (3.0, 1.8, 0.02), "fence")
    p.build(bevel=0.0, at=at)


def water_tower(at):
    p = Piece("water_tower")
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * 2.0, 5.0, sz * 2.0), (0.3, 10.0, 0.3), "metal")
        p.box((sx * 2.0, 5.0, 0), (0.1, 0.1, math.hypot(4.0, 4.0)), "metal", rot=(math.atan2(4.0, 4.0), 0, 0))
        p.box((0, 5.0, sx * 2.0), (math.hypot(4.0, 4.0), 0.1, 0.1), "metal", rot=(0, 0, math.atan2(4.0, 4.0)))
    p.cyl((0, 12.0, 0), 3.2, 4.0, "tint", seg=24)
    p.cyl((0, 14.9, 0), 3.4, 1.8, "trim", seg=24, radius2=0.3)
    p.cyl((0, 10.05, 0), 3.35, 0.12, "trim", seg=24)
    p.box((3.25, 7.0, 0), (0.1, 10.0, 0.6), "metal")                     # Leiter
    p.build(bevel=0.03, at=at)


def smokestack(at):
    p = Piece("smokestack")
    p.cyl((0, 15.0, 0), 2.1, 30.0, "base", seg=20, radius2=1.4)
    for y, r in ((24.0, 1.62), (27.5, 1.52)):
        p.cyl((0, y, 0), r, 1.4, "accent", seg=20)
    p.cyl((0, 30.1, 0), 1.55, 0.4, "metal", seg=20)
    p.build(bevel=0.04, at=at)


# --- Natur (Laub und Steine nehmen die Farbe je Instanz) ----------------------------------

def tree_round(at):
    """Laubbaum: Stamm und drei weiche Kronen-Kugeln, etwa 5 m hoch."""
    p = Piece("tree_round")
    p.cyl((0, 1.3, 0), 0.2, 2.6, "wood", seg=10, radius2=0.14)
    p.cyl((0.35, 2.4, 0.1), 0.08, 1.0, "wood", seg=8, rot=(0, 0, -0.7))
    p.ball((0, 3.6, 0), 1.5, scale=(1, 0.92, 1), jitter=0.05, seed=3)
    p.ball((0.75, 3.1, 0.35), 1.05, jitter=0.05, seed=4)
    p.ball((-0.6, 3.0, -0.45), 1.0, jitter=0.05, seed=5)
    p.ball((0.1, 4.6, -0.2), 0.85, jitter=0.05, seed=6)
    p.build(bevel=0.0, at=at)


def tree_pine(at):
    """Nadelbaum aus drei weichen Kegeln, etwa 7 m hoch."""
    p = Piece("tree_pine")
    p.cyl((0, 0.8, 0), 0.22, 1.6, "wood", seg=10, radius2=0.16)
    for y, r, h in ((2.4, 1.9, 2.6), (4.0, 1.45, 2.3), (5.5, 0.95, 2.0)):
        p.cyl((0, y, 0), r, h, "tint", seg=14, radius2=0.12)
    p.build(bevel=0.12, at=at)


def bush(at):
    p = Piece("bush")
    p.ball((0, 0.45, 0), 0.8, scale=(1.1, 0.8, 1.0), jitter=0.06, seed=7)
    p.ball((0.65, 0.35, 0.2), 0.55, jitter=0.06, seed=8)
    p.ball((-0.55, 0.32, -0.25), 0.5, jitter=0.06, seed=9)
    p.build(bevel=0.0, at=at)


def rock(at):
    p = Piece("rock")
    p.ball((0, 0.35, 0), 1.0, scale=(1.25, 0.75, 1.0), subdiv=1, jitter=0.18, seed=11)
    p.ball((0.9, 0.15, 0.5), 0.45, scale=(1.1, 0.8, 1.0), subdiv=1, jitter=0.2, seed=12)
    p.build(bevel=0.08, at=at)


def cactus(at):
    """Säulenkaktus mit zwei Armen, etwa 3 m hoch."""
    p = Piece("cactus")
    p.cyl((0, 1.4, 0), 0.32, 2.8, seg=12)
    p.ball((0, 2.8, 0), 0.32, subdiv=2)
    for s, y, h in ((1, 1.2, 1.0), (-1, 1.6, 0.8)):
        p.cyl((s * 0.45, y, 0), 0.2, 0.5, seg=10, rot=(0, 0, math.pi * 0.5))
        p.cyl((s * 0.68, y + h * 0.5, 0), 0.2, h, seg=10)
        p.ball((s * 0.68, y + h, 0), 0.2, subdiv=2)
    p.build(bevel=0.0, at=at)


BUILDERS = [wall, wall_window, wall_door, wall_shop, corner, roof_gable, gable_end, chimney, awning,
            hall_wall, hall_window, hall_door, container, crane, transformer, pylon, fence,
            water_tower, smokestack, tree_round, tree_pine, bush, rock, cactus]


def build():
    old = bpy.data.scenes.get(SCENE)
    if old:
        for ob in list(old.collection.all_objects):
            bpy.data.objects.remove(ob, do_unlink=True)
        bpy.data.scenes.remove(old)
    for me in [m for m in bpy.data.meshes if m.users == 0]:
        bpy.data.meshes.remove(me)
    bpy.data.scenes.new(SCENE)
    names = []
    for i, fn in enumerate(BUILDERS):
        fn(((i % 6) * 40.0, (i // 6) * 50.0, 0.0))
        names.append(fn.__name__)
    return names


def export():
    scene = bpy.data.scenes[SCENE]
    window = bpy.context.window
    previous = window.scene if window else None
    if window:
        window.scene = scene
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_active_scene=True,
                              export_apply=True, export_yup=True, export_materials="EXPORT",
                              export_cameras=False, export_lights=False, export_extras=False)
    if window and previous:
        window.scene = previous
    return OUT


names = build()
path = export()
tris = 0
dg = bpy.context.evaluated_depsgraph_get()
counts = {}
for ob in bpy.data.scenes[SCENE].collection.all_objects:
    me = ob.evaluated_get(dg).to_mesh()
    me.calc_loop_triangles()
    counts[ob.name] = len(me.loop_triangles)
    ob.evaluated_get(dg).to_mesh_clear()
result = {"pieces": names, "glb": path, "tris": counts, "size": os.path.getsize(path)}
