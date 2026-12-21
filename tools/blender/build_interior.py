"""Einrichtung der Garage (Blender 4.2+/5.x, über das Blender-MCP oder blender -b -P).

Drei Dateien nach assets/models/:
- interior.glb: Werkbank, Lochwand mit Pinnwand, Regal, Whiteboard, Wandschmuck, Teppich, Pizza.
  Koordinaten = Garage (world/garage.gd); die Abstellflächen liegen genau über den Kollisionen.
- laptop.glb: Unterteil und Deckel (Ursprung des Deckels = Scharnier, aufrecht modelliert);
  das Bild selbst ist ein eigenes Quad in world/laptop.gd.
- mirror.glb: Wandspiegel mit Hutablage, Vorderseite nach -Z (world/wardrobe_mirror.gd).
"""

import importlib
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import swf_house as h

importlib.reload(lib)
importlib.reload(h)
from swf_house import SOFT, at, disc, frame, plain, plate, poly, put, quad, rect, sheet, soft, turned

HX, HZ = 3.5, 4.0


def left(z):
    """Wandsystem an der linken Wand: x zeigt nach -Z, z in den Raum."""
    return at(-HX, 0, z, math.pi * 0.5)


def right(z):
    """Wandsystem an der rechten Wand: x zeigt nach +Z, z in den Raum."""
    return at(HX, 0, z, -math.pi * 0.5)


FRONT = at(0, 0, HZ, math.pi)      # Torwand von innen: x zeigt nach -X


# --- Kleinkram ----------------------------------------------------------------------------------

def mug(p, mat="spring", pens=False):
    turned(p, [(0.0, 0.0), (0.036, 0.0), (0.04, 0.008), (0.04, 0.09), (0.033, 0.092), (0.031, 0.078), (0.0, 0.078)], mat, seg=16)
    p.tube([(0.038, 0.074, 0), (0.062, 0.068, 0), (0.064, 0.036, 0), (0.038, 0.022, 0)], 0.007, mat, seg=6)
    if pens:
        for i, (m, a) in enumerate((("damper", 0.2), ("pcb", 2.3), ("ink", 4.2))):
            q = Vector((math.cos(a), 0, math.sin(a)))
            p.rod(q * 0.012 + Vector((0, 0.07, 0)), q * 0.034 + Vector((0, 0.17 + 0.012 * i, 0)), 0.005, m, seg=6, r=0.0)


def leaf(p, a, b, w, mat="pcb", lift=0.25):
    """Blatt von a nach b, in der Mitte geknickt, von beiden Seiten sichtbar."""
    import bmesh
    a, b = Vector(a), Vector(b)
    d = b - a
    side = d.cross(Vector((0, 1, 0)))
    side = (side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))) * w * 0.5
    mid = a + d * 0.45 + Vector((0, d.length * lift, 0))
    for flip in (False, True):
        bm = bmesh.new()
        va, vb, vm = bm.verts.new(a), bm.verts.new(b), bm.verts.new(mid)
        l, r = bm.verts.new(mid + side + Vector((0, 0.012, 0))), bm.verts.new(mid - side + Vector((0, 0.012, 0)))
        for f in ((va, vm, l), (vm, vb, l), (va, r, vm), (vm, r, vb)):
            bm.faces.new(f[::-1] if flip else f)
        p.merge(bm, mat)


def plant(p, r=0.07, n=9, tall=0.26, pot="spring", mat="pcb"):
    """Topfpflanze mit langen Blättern."""
    turned(p, [(0.0, 0.0), (r * 0.72, 0.0), (r * 0.95, r * 1.35), (r * 1.08, r * 1.36), (r * 1.08, r * 1.7), (r * 0.92, r * 1.7), (r * 0.9, r * 1.5), (0.0, r * 1.5)], pot, seg=16)
    base = Vector((0, r * 1.45, 0))
    for i in range(n):
        a = i * 2.4
        out = 0.35 + 0.65 * (i / n)
        tip = base + Vector((math.cos(a) * tall * out * 0.8, tall * (1.05 - out * 0.45), math.sin(a) * tall * out * 0.8))
        leaf(p, base, tip, r * 0.75, mat, 0.18)


def trailing(p, length=0.42, seed=0):
    """Hängepflanze: Topf, Büschel und zwei Ranken über die Kante nach vorn (+z)."""
    turned(p, [(0.0, 0.0), (0.06, 0.0), (0.082, 0.1), (0.09, 0.1), (0.09, 0.125), (0.0, 0.12)], "gate", seg=16)
    for i in range(7):
        a = i * 2.4 + seed
        h.puff(p, (math.cos(a) * 0.055, 0.145 + 0.02 * (i % 3), math.sin(a) * 0.055), 0.048, "pcb")
    for m, k in ((-1, 1.0), (1, 0.7), (0.25, 0.5)):
        pts = [(m * 0.05, 0.14, 0.05), (m * 0.075, 0.12, 0.125), (m * 0.085, 0.0, 0.15), (m * 0.095, -length * k * 0.5, 0.14), (m * 0.08, -length * k, 0.15)]
        p.tube(pts, 0.004, "grass", seg=4)
        for i in range(int(7 * k) + 1):
            t = i / 7 / k
            y = 0.08 - (length * k + 0.06) * t
            s = 1 if i % 2 else -1
            leaf(p, (m * 0.085, y, 0.148), (m * 0.085 + s * 0.05, y - 0.018, 0.168), 0.04, "pcb", 0.1)


def carton(p, w, t, d, mat="card", tape="tape"):
    """Karton mit Klebeband, Deckelfuge und Etikett; Ursprung unten Mitte."""
    soft(p, (0, t * 0.5, 0), (w, t, d), mat, 0.012)
    plain(p, (0, t * 0.5, 0), (0.05, t + 0.003, d + 0.003), tape, "Y")
    plain(p, (0, t - 0.045, 0), (0.05, 0.09, d + 0.004), tape, "zZ")
    quad(p, w * 0.12, w * 0.4, t * 0.16, t * 0.42, d * 0.5 + 0.002, "white")
    for i in range(2):
        quad(p, w * 0.15, w * (0.36 - i * 0.08), t * (0.34 - i * 0.08), t * (0.37 - i * 0.08), d * 0.5 + 0.004, "ink")


def crate(p, w, t, d, mat, lid=None):
    """Kunststoffbox mit Rippen, Griffmulden und Deckel."""
    pts = lambda k: rect(-w * 0.5 + k, w * 0.5 - k, -d * 0.5 + k, d * 0.5 - k)
    plate(p, pts(0.016), 0.0, t - 0.03, mat, 0.03, "xz", 0.008)
    plate(p, pts(0.0), t - 0.055, t - 0.03, mat, 0.035, "xz", 0.006)
    if lid:
        plate(p, pts(0.004), t - 0.03, t, lid, 0.035, "xz", 0.01)
        plate(p, pts(0.045), t, t + 0.006, lid, 0.02, "xz")
    for m in (-1, 1):
        soft(p, (m * w * 0.5, t * 0.62, 0), (0.02, 0.05, 0.12), lid or mat, 0.008)
        for k in (-1, 1):
            soft(p, (k * w * 0.28, t * 0.4, m * (d * 0.5 - 0.012)), (0.02, t * 0.62, 0.014), mat, 0.005)


def toolbox(p, w=0.38, t=0.2, d=0.2, mat="blink"):
    """Werkzeugkasten mit Giebeldeckel, Bügel und zwei Schnappern."""
    soft(p, (0, t * 0.36, 0), (w, t * 0.72, d), mat, 0.012)
    plate(p, [(-d * 0.5 - 0.005, t * 0.72), (d * 0.5 + 0.005, t * 0.72), (d * 0.5 + 0.005, t * 0.8), (d * 0.24, t), (-d * 0.24, t), (-d * 0.5 - 0.005, t * 0.8)],
          -w * 0.5 - 0.005, w * 0.5 + 0.005, "ink", plane="zy", bevel=0.006)
    for m in (-1, 1):
        soft(p, (m * w * 0.28, t * 0.68, d * 0.5 + 0.008), (0.045, 0.06, 0.016), "steel", 0.005)
        p.rod((m * w * 0.24, t, 0), (m * w * 0.24, t + 0.055, 0), 0.008, "steel", seg=6, r=0.0)
    p.rod((-w * 0.27, t + 0.055, 0), (w * 0.27, t + 0.055, 0), 0.013, "ink", seg=8, r=0.004)


def paint_can(p, mat):
    turned(p, [(0.0, 0.0), (0.07, 0.0), (0.07, 0.02), (0.066, 0.025), (0.066, 0.15), (0.071, 0.153), (0.071, 0.17), (0.06, 0.172), (0.058, 0.162), (0.0, 0.162)], "steel", seg=18)
    turned(p, [(0.0675, 0.035), (0.0675, 0.13)], mat, seg=18)
    pts = [(0.07 * math.cos(a), 0.15 - 0.06 * math.sin(a), 0.074) for a in [k * math.pi / 6 for k in range(7)]]
    p.tube([(x * 1.02, y, z * (0.15 + 0.85 * math.sin(k * math.pi / 6))) for k, (x, y, z) in enumerate(pts)], 0.003, "steel", seg=4)


def books(p, spec):
    """Bücherreihe: [(Dicke, Höhe, Farbe)], steht auf y = 0, Rücken nach +z."""
    x = 0.0
    for w, t, mat in spec:
        soft(p, (x + w * 0.5, t * 0.5, 0.0), (w - 0.003, t, 0.15), mat, 0.006)
        plain(p, (x + w * 0.5, t * 0.78, 0.0), (w - 0.002, 0.014, 0.153), "trim", "Z")
        x += w


# --- Werkbank --------------------------------------------------------------------------------------

BX, BZ = -HX + 0.42, -1.2          # Mitte der Werkbank


def workbench():
    p = lib.Part("Workbench")
    # Platte aus vier Bohlen, vordere Kante dicker gerundet (Oberkante 0,935 wie die Kollision)
    n = 4
    for i in range(n):
        w = 0.8 / n
        soft(p, (BX - 0.4 + w * (i + 0.5), 0.9, BZ), (w - 0.004, 0.07, 2.4), "wood", 0.012 if i < n - 1 else 0.022)
    for m in (-1, 1):
        soft(p, (BX, 0.9, BZ + m * 1.16), (0.78, 0.05, 0.06), "timber", 0.01)
    for sx in (-1, 1):
        for sz in (-1, 1):
            soft(p, (BX + sx * 0.32, 0.432, BZ + sz * 1.1), (0.09, 0.864, 0.09), "timber", 0.016)
        soft(p, (BX + sx * 0.32, 0.8, BZ), (0.045, 0.11, 2.12), "timber", 0.01)
        soft(p, (BX + sx * 0.3, 0.2, BZ), (0.045, 0.09, 2.12), "timber", 0.01)
    for sz in (-1, 1):
        soft(p, (BX, 0.8, BZ + sz * 1.1), (0.56, 0.11, 0.045), "timber", 0.01)
        soft(p, (BX, 0.2, BZ + sz * 1.1), (0.56, 0.09, 0.045), "timber", 0.01)
    for i in range(4):
        soft(p, (BX - 0.225 + i * 0.15, 0.255, BZ), (0.142, 0.04, 2.19), "wood", 0.008)
    # Metallbolzen an den Beinen
    for sz in (-1, 1):
        for y in (0.8, 0.2):
            p.cyl((BX + 0.368, y, BZ + sz * 1.1), 0.014, 0.012, "steel", "x", seg=8, r=0.003)
    # Schubladen rechts unter der Platte
    z0 = BZ - 0.72
    soft(p, (BX + 0.02, 0.69, z0), (0.6, 0.31, 0.62), "engine", 0.012)
    for i in range(2):
        y = 0.765 - i * 0.145
        soft(p, (BX + 0.325, y, z0), (0.022, 0.132, 0.58), "paint", 0.008)
        soft(p, (BX + 0.352, y + 0.02, z0), (0.016, 0.018, 0.2), "steel", 0.006)
        for m in (-1, 1):
            soft(p, (BX + 0.34, y + 0.02, z0 + m * 0.085), (0.03, 0.018, 0.016), "steel", 0.004)
    vise(p, BX + 0.33, BZ + 1.0)
    # Unterm Tisch: Kabelkiste, Farbdosen
    put(p, at(BX, 0.275, BZ + 0.62, math.pi * 0.5), crate, 0.52, 0.26, 0.36, "shop", None)
    for k in range(3):
        pts = [(BX + (0.1 + 0.012 * k) * math.cos(a) + (k - 1) * 0.05, 0.515 + 0.02 * k + 0.012 * math.sin(a * 2), BZ + 0.55 + k * 0.08 + (0.13 + 0.012 * k) * math.sin(a))
               for a in [i * math.tau / 12 for i in range(13)]]
        p.tube(pts, 0.012, ("ink", "paint", "blink")[k], seg=6)
    for z, x, m in ((0.18, 0.12, "spring"), (0.02, 0.02, "pcb"), (0.18, -0.09, "damper")):
        put(p, at(BX + x, 0.275, BZ + z), paint_can, m)
    # Hinten auf der Platte: Stiftebecher, Radio, Pflanze, Lampe
    put(p, at(BX - 0.3, 0.935, BZ + 0.2), mug, "spring", True)
    put(p, at(BX - 0.31, 0.935, BZ + 0.62, math.pi * 0.5 + 0.12), radio)
    put(p, at(BX - 0.32, 0.935, BZ + 0.98), plant, 0.05, 8, 0.2, "gate")
    put(p, at(BX - 0.31, 0.935, BZ - 0.98, math.pi * 0.5), desk_lamp)
    put(p, at(BX + 0.05, 0.935, BZ + 0.02, math.pi * 0.5 + 0.2), newspaper)
    p.build(SOFT)


def newspaper(p):
    """Gefaltete Zeitung, liest sich mit der Oberkante zur Wand; Schlagzeilen setzt world/garage.gd."""
    plate(p, rect(-0.17, 0.17, -0.13, 0.13), 0.0, 0.003, "cream", plane="xz")
    plate(p, rect(-0.168, 0.17, -0.128, 0.127), 0.0034, 0.006, "white", plane="xz")
    up = at(0, 0.0062, 0, 0.0, -math.pi * 0.5)
    put(p, up, quad, -0.155, -0.025, -0.115, -0.02, 0.0, "groove")
    put(p, up, poly, [(-0.15, -0.11), (-0.03, -0.11), (-0.03, -0.075), (-0.07, -0.05), (-0.1, -0.08), (-0.15, -0.06)], 0.0004, "engine")
    for i in range(6):
        put(p, up, quad, 0.0, 0.15 - 0.05 * (i % 3 == 2), -0.028 - i * 0.0155, -0.022 - i * 0.0155, 0.0, "steel")
    put(p, up, quad, -0.155, 0.155, 0.074, 0.0765, 0.0, "ink")


def vise(p, x, z):
    """Schraubstock an der vorderen Ecke."""
    soft(p, (x, 0.95, z), (0.15, 0.03, 0.13), "frame", 0.008)
    turned(p, [(0.055, 0.96), (0.045, 0.985), (0.04, 1.0)], "frame", (x, 0, z), 14)
    soft(p, (x - 0.02, 1.02, z), (0.14, 0.05, 0.075), "steel", 0.012)
    for dx, w in ((-0.01, 0.035), (0.075, 0.035)):
        soft(p, (x + dx, 1.06, z), (w, 0.085, 0.14), "steel", 0.01)
        plain(p, (x + dx + (0.019 if dx < 0 else -0.019), 1.08, z), (0.006, 0.04, 0.13), "ink", "xXyYzZ")
    p.rod((x - 0.03, 1.02, z), (x + 0.16, 1.02, z), 0.013, "steel", seg=8, r=0.0)
    p.rod((x + 0.15, 1.02, z - 0.065), (x + 0.15, 1.02, z + 0.065), 0.007, "steel", seg=6, r=0.0)
    for m in (-1, 1):
        p.merge(lib.ball(0.012), "steel", Matrix.Translation((x + 0.15, 1.02, z + m * 0.065)))


def radio(p):
    """Kofferradio mit Lautsprecher, Skala, Knöpfen und Antenne."""
    plate(p, rect(-0.14, 0.14, 0.012, 0.172), -0.04, 0.04, "pcb", 0.028, bevel=0.008)
    turned(p, [(0.056, 0.0), (0.056, 0.008), (0.05, 0.01), (0.046, 0.004), (0.0, 0.004)], "trim", (-0.064, 0.092, 0.04), 18, "z")
    for k in range(4):
        plain(p, (-0.064, 0.062 + k * 0.02, 0.047), (0.07 - abs(k - 1.5) * 0.012, 0.007, 0.004), "ink", "Z")
    plate(p, rect(0.015, 0.12, 0.112, 0.146), 0.038, 0.045, "trim", 0.006)
    plain(p, (0.08, 0.129, 0.046), (0.004, 0.026, 0.004), "red", "Z")
    for x in (0.04, 0.095):
        turned(p, [(0.019, 0.0), (0.017, 0.014), (0.0, 0.015)], "trim", (x, 0.066, 0.04), 12, "z")
    p.tube([(-0.1, 0.168, 0), (-0.09, 0.205, 0), (0.09, 0.205, 0), (0.1, 0.168, 0)], 0.007, "timber", seg=6)
    p.rod((0.115, 0.165, -0.025), (0.19, 0.38, -0.05), 0.003, "steel", seg=5, r=0.0)
    for x in (-0.09, 0.09):
        plain(p, (x, 0.006, 0), (0.03, 0.012, 0.06), "ink")


def desk_lamp(p):
    """Gelenklampe; Fuß hinten, Kopf schaut schräg nach vorn links zum Laptop."""
    turned(p, [(0.0, 0.0), (0.07, 0.0), (0.072, 0.012), (0.05, 0.022), (0.0, 0.026)], "blink", seg=18)
    a, b, c = Vector((0, 0.02, 0)), Vector((0.06, 0.24, -0.05)), Vector((-0.08, 0.44, 0.06))
    for m in (-0.012, 0.012):
        o = Vector((0, 0, m))
        p.rod(a + o, b + o, 0.005, "steel", seg=6, r=0.0)
        p.rod(b + o, c + o, 0.005, "steel", seg=6, r=0.0)
    for q in (b, c):
        p.cyl(q, 0.016, 0.044, "ink", "z", seg=10, r=0.004)
    put(p, Matrix.Translation(c) @ lib._rot((0.35, 0, -0.45)), lamp_head)


def lamp_head(p):
    turned(p, [(0.066, -0.1), (0.03, -0.02), (0.024, 0.012), (0.0, 0.016)], "blink", seg=16)
    turned(p, [(0.0, -0.03), (0.026, -0.03), (0.062, -0.1), (0.066, -0.1)], "trim", seg=16)
    turned(p, [(0.0, -0.092), (0.02, -0.085), (0.026, -0.065), (0.014, -0.035)], "light", seg=10)


# --- Lochwand und Pinnwand (linke Wand über der Werkbank) ----------------------------------------------

def pegboard():
    p = lib.Part("Pegboard")
    put(p, left(BZ) @ Matrix.Translation((0, 1.05, 0)), tools_wall)
    put(p, left(BZ) @ Matrix.Translation((0, 1.05, 0)), cork)
    p.build(SOFT)


def tools_wall(p):
    x0, x1, t = -1.15, 0.33, 0.9
    z = 0.032
    plate(p, rect(x0, x1, 0.0, t), 0.008, z, "peg", 0.02, bevel=0.004)
    for i in range(14):
        for j in range(8):
            x, y = x0 + 0.09 + i * 0.1, 0.1 + j * 0.1
            poly(p, disc(6, 0.0085, x, y), z + 0.0015, "groove")
    hook = lambda x, y: p.tube([(x, y, z), (x, y, z + 0.04), (x, y + 0.014, z + 0.046)], 0.004, "steel", seg=5)
    # Hammer
    for dx in (-0.022, 0.022):
        hook(-1.0 + dx, 0.71)
    soft(p, (-1.0, 0.56, z + 0.028), (0.03, 0.33, 0.024), "wood", 0.009)
    soft(p, (-1.0, 0.735, z + 0.03), (0.055, 0.05, 0.042), "steel", 0.009)
    p.cyl((-1.052, 0.735, z + 0.03), 0.024, 0.05, "steel", "x", seg=12, r=0.006)
    plate(p, [(-0.975, 0.755), (-0.975, 0.715), (-0.91, 0.70)], z + 0.012, z + 0.046, "steel")
    # Säge
    hook(-0.62, 0.77)
    plate(p, [(-0.7, 0.70), (-0.3, 0.755), (-0.28, 0.72), (-0.3, 0.70), (-0.7, 0.595)], z + 0.016, z + 0.022, "steel")
    saw = [(-0.80, 0.80), (-0.71, 0.81), (-0.68, 0.76), (-0.695, 0.58), (-0.76, 0.555), (-0.82, 0.60), (-0.83, 0.72)]
    plate(p, saw, z + 0.006, z + 0.032, "spring", 0.02, bevel=0.006)
    plate(p, [(-0.775, 0.75), (-0.725, 0.755), (-0.73, 0.64), (-0.77, 0.63)], z + 0.0325, z + 0.0335, "peg", 0.012)
    # Schraubendreher im Halter
    soft(p, (0.12, 0.735, z + 0.03), (0.3, 0.02, 0.05), "timber", 0.005)
    for i, m in enumerate(("red", "damper", "pcb", "paint")):
        x = 0.02 + i * 0.066
        turned(p, [(0.0, 0.745), (0.013, 0.748), (0.015, 0.77), (0.012, 0.79), (0.016, 0.83), (0.01, 0.85), (0.0, 0.852)], m, (x, 0, z + 0.032), 10)
        p.rod((x, 0.735, z + 0.032), (x, 0.62 - 0.018 * i, z + 0.032), 0.0045, "steel", seg=6, r=0.0)
    # Zwei Schraubenschlüssel, Zange
    for i, (x, l) in enumerate(((-0.46, 0.2), (-0.37, 0.16))):
        hook(x, 0.47)
        wrench(p, x, 0.47, l, z + 0.012)
    hook(-0.19, 0.5)
    for m in (-1, 1):
        plate(p, [(-0.19 + m * 0.004, 0.52), (-0.19 + m * 0.026, 0.47), (-0.19 + m * 0.02, 0.43), (-0.19 - m * 0.004, 0.44)], z + 0.012, z + 0.026, "steel")
        p.tube([(-0.19 + m * 0.008, 0.445, z + 0.02), (-0.19 + m * 0.034, 0.4, z + 0.02), (-0.19 + m * 0.028, 0.3, z + 0.02)], 0.01, "red", seg=6)
    # Klebebandrollen und Kabelrolle
    hook(0.0, 0.42)
    ring(p, 0.0, 0.385, z + 0.004, 0.034, 0.056, 0.045, "tape")
    hook(0.17, 0.42)
    for k in range(3):
        ring(p, 0.17, 0.35, z + 0.004 + k * 0.014, 0.066 - 0.003 * k, 0.09, 0.013, "blink")
    soft(p, (0.17, 0.44, z + 0.026), (0.03, 0.05, 0.05), "ink", 0.006)
    # Wasserwaage
    for x in (-1.0, -0.72):
        hook(x, 0.305)
    soft(p, (-0.86, 0.335, z + 0.022), (0.5, 0.055, 0.024), "yellow", 0.006)
    for x, w in ((-0.86, 0.07), (-1.05, 0.036), (-0.67, 0.036)):
        plain(p, (x, 0.335, z + 0.035), (w, 0.028, 0.004), "led", "xXyYZ")


def ring(p, x, y, z, r0, r1, d, mat):
    """Rolle an der Wand, Achse nach vorn."""
    turned(p, [(r1 - 0.003, 0.0), (r1, 0.003), (r1, d - 0.003), (r1 - 0.003, d), (r0 + 0.002, d), (r0, d - 0.002), (r0, 0.0)], mat, (x, y, z), 18, "z")


def wrench(p, x, y, l, z):
    """Ringmaulschlüssel, hängt am Ring."""
    turned(p, [(0.024, 0.0), (0.024, 0.012), (0.013, 0.012), (0.013, 0.0)], "steel", (x, y - 0.008, z), 12, "z")
    plain(p, (x, y - 0.03 - l * 0.5, z + 0.006), (0.018, l, 0.01), "steel")
    b = y - 0.03 - l
    plate(p, [(x - 0.012, b + 0.012), (x + 0.012, b + 0.012), (x + 0.028, b - 0.012), (x + 0.022, b - 0.04), (x + 0.011, b - 0.042), (x + 0.01, b - 0.018),
              (x - 0.01, b - 0.018), (x - 0.011, b - 0.042), (x - 0.022, b - 0.04), (x - 0.028, b - 0.012)], z, z + 0.012, "steel")


# Klebezettel auf der Pinnwand: (x, y, Neigung, Farbe). Die Texte setzt world/garage.gd (NOTES).
NOTES = [(0.53, 0.68, 0.06, "note"), (0.78, 0.6, -0.05, "blush"), (1.02, 0.69, 0.08, "mint")]


def note(p, mat):
    """Zettel, dessen untere Kante sich leicht von der Wand löst."""
    sheet(p, [(0.0, 0.1), (0.0008, 0.0), (0.003, -0.05), (0.009, -0.095)], -0.1, 0.1, mat)
    pin(p, 0.0, 0.088, "paint" if mat == "note" else "red")


def cork(p):
    """Pinnwand aus Kork mit Klebezetteln, Foto und Ausdruck."""
    x0, x1, t = 0.4, 1.15, 0.9
    plate(p, rect(x0 + 0.02, x1 - 0.02, 0.02, t - 0.02), 0.005, 0.02, "card")
    frame(p, x0 + 0.035, x1 - 0.035, 0.035, t - 0.035, [(0.0, 0.018), (0.0, 0.03), (0.006, 0.036), (0.028, 0.036), (0.035, 0.03), (0.035, 0.0)], "timber")
    for x, y, roll, mat in NOTES:
        put(p, at(x, y, 0.021, 0, 0, roll), note, mat)
    # Foto vom Van und ein Ausdruck mit Kurve
    put(p, at(0.58, 0.17, 0.021, 0, 0, 0.09), photo)
    put(p, at(0.93, 0.16, 0.021, 0, 0, -0.05), chart_print)


def photo(p):
    plate(p, rect(-0.09, 0.09, -0.08, 0.1), 0.0, 0.002, "white")
    quad(p, -0.075, 0.075, -0.045, 0.085, 0.0035, "peg")
    quad(p, -0.075, 0.075, -0.045, -0.005, 0.0045, "grass")
    plate(p, [(-0.05, -0.02), (0.052, -0.02), (0.052, 0.035), (-0.012, 0.035), (-0.03, 0.01), (-0.05, 0.005)], 0.0046, 0.006, "paint")
    for x in (-0.028, 0.03):
        poly(p, disc(10, 0.013, x, -0.02), 0.0072, "ink")
    pin(p, 0.0, 0.088, "red")


def chart_print(p):
    plate(p, rect(-0.1, 0.1, -0.1, 0.12), 0.0, 0.002, "white")
    for i, t in enumerate((0.03, 0.045, 0.075, 0.13)):
        quad(p, -0.075 + i * 0.04, -0.048 + i * 0.04, -0.075, -0.075 + t, 0.0035, ("paint", "shop", "spring", "pcb")[i])
    quad(p, -0.08, 0.08, -0.08, -0.076, 0.004, "ink")
    pin(p, 0.0, 0.105, "damper")


def pin(p, x, y, mat):
    turned(p, [(0.003, 0.0), (0.003, 0.008), (0.009, 0.01), (0.009, 0.02), (0.0, 0.022)], mat, (x, y, 0.002), 8, "z")


# --- Regal --------------------------------------------------------------------------------------------------

SX, SZ = -1.6, -HZ + 0.25


def shelf():
    """Steckregal; Böden bei 0,35 / 0,95 / 1,55 m genau über den Kollisionen."""
    p = lib.Part("Shelf")
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = SX + sx * 0.79, SZ + sz * 0.195
            # Winkelprofil mit Lochreihe
            plate(p, [(x, z), (x - sx * 0.04, z), (x - sx * 0.04, z - sz * 0.006), (x - sx * 0.006, z - sz * 0.006), (x - sx * 0.006, z - sz * 0.04), (x, z - sz * 0.04)],
                  0.02, 1.74, "engine", plane="xz")
            soft(p, (x - sx * 0.015, 0.012, z - sz * 0.015), (0.06, 0.024, 0.06), "ink", 0.006)
            if sz > 0:
                for k in range(16):
                    plain(p, (x - sx * 0.022, 0.12 + k * 0.1, z + 0.001), (0.01, 0.03, 0.002), "ink", "Z")
        for a, b in ((0.4, 0.9), (1.0, 1.5)):
            p.rod((SX + sx * 0.785, a, SZ - 0.18), (SX + sx * 0.785, b, SZ + 0.18), 0.006, "engine", seg=5, r=0.0)
    for y in (0.35, 0.95, 1.55):
        soft(p, (SX, y + 0.002, SZ), (1.6, 0.036, 0.42), "engine", 0.006)
        plain(p, (SX, y + 0.0202, SZ), (1.5, 0.001, 0.34), "steel", "Y")
        for sx in (-1, 1):
            p.cyl((SX + sx * 0.765, y, SZ + 0.213), 0.009, 0.008, "steel", "z", seg=8, r=0.0)
    # Inhalt: dieselben fünf Kisten wie immer, dazu etwas Kleinkram
    put(p, at(SX - 0.5, 0.37, SZ, 0.12), carton, 0.38, 0.27, 0.32)
    put(p, at(SX + 0.1, 0.37, SZ + 0.01, -0.06), crate, 0.42, 0.25, 0.32, "shop", "trim")
    put(p, at(SX + 0.55, 0.97, SZ, -0.1), crate, 0.36, 0.26, 0.3, "pcb", "trim")
    put(p, at(SX - 0.3, 0.97, SZ, 0.08), carton, 0.36, 0.26, 0.3, "cream", "engine")
    put(p, at(SX + 0.3, 1.57, SZ, 0.1), toolbox, 0.4, 0.21, 0.21)
    put(p, at(SX - 0.32, 1.57, SZ - 0.02), plant, 0.075, 10, 0.3, "spring")
    put(p, at(SX - 0.68, 1.57, SZ - 0.05), books, [(0.035, 0.2, "paint"), (0.045, 0.23, "red"), (0.03, 0.19, "damper"), (0.04, 0.22, "shop")])
    put(p, at(SX + 0.6, 0.37, SZ - 0.04), paint_can, "paint")
    put(p, at(SX + 0.13, 0.97, SZ + 0.06, 0.4), paint_can, "blink")
    p.build(SOFT)


# --- Whiteboard (rechte Wand) ------------------------------------------------------------------------------

def whiteboard():
    p = lib.Part("Whiteboard")
    put(p, right(0.4), board_face)
    p.build(SOFT)


def board_face(p):
    y0, y1, w = 1.05, 2.05, 0.8
    plate(p, rect(-w, w, y0, y1), 0.01, 0.034, "white")
    frame(p, -w, w, y0, y1, [(-0.012, 0.03), (-0.008, 0.046), (0.0, 0.052), (0.03, 0.052), (0.036, 0.046), (0.036, 0.0)], "engine")
    for x in (-1, 1):
        for y in (y0 - 0.012, y1 + 0.012):
            soft(p, (x * (w + 0.012), y, 0.03), (0.075, 0.075, 0.054), "frame", 0.016)
    # Ablage mit Stiften und Schwamm
    sheet(p, [(0.0, y0 - 0.02), (0.11, y0 - 0.034), (0.125, y0 - 0.02), (0.13, y0 - 0.03), (0.11, y0 - 0.05), (0.0, y0 - 0.05)], -0.45, 0.45, "engine", "x", (0, 1, 1))
    for i, (x, m) in enumerate(((-0.32, "red"), (-0.16, "paint"), (0.02, "pcb"))):
        p.cyl((x, y0 - 0.017, 0.075 + 0.014 * (i % 2)), 0.0095, 0.1, "white", "x", seg=10, r=0.003)
        p.cyl((x + 0.05, y0 - 0.017, 0.075 + 0.014 * (i % 2)), 0.0105, 0.04, m, "x", seg=10, r=0.003)
    soft(p, (0.28, y0 - 0.006, 0.075), (0.13, 0.04, 0.05), "timber", 0.008)
    soft(p, (0.28, y0 - 0.026, 0.075), (0.125, 0.014, 0.046), "ink", 0.004)
    # Skizze rechts: Achsen und die Kurve, die jeder Investor sehen will
    z = 0.0365
    stroke(p, [(0.16, 1.86), (0.16, 1.24), (0.7, 1.24)], 0.009, z, "ink")
    stroke(p, [(0.19, 1.3), (0.34, 1.32), (0.45, 1.37), (0.53, 1.48), (0.59, 1.65), (0.63, 1.82)], 0.013, z + 0.0015, "red")
    stroke(p, [(0.585, 1.78), (0.633, 1.84), (0.665, 1.77)], 0.013, z + 0.0015, "red")
    for i in range(4):
        quad(p, 0.21 + i * 0.12, 0.26 + i * 0.12, 1.246, 1.265 + 0.012 * i * i, z, "paint")
    # Magnete
    for x, y, m in ((-0.7, 1.96, "damper"), (0.7, 1.96, "spring"), (0.62, 1.96, "pcb")):
        turned(p, [(0.02, 0.0), (0.02, 0.008), (0.015, 0.012), (0.0, 0.012)], m, (x, y, 0.034), 12, "z")


def stroke(p, pts, w, z, mat):
    """Filzstiftlinie als flaches Band."""
    import bmesh
    bm = bmesh.new()
    rows = []
    for i, q in enumerate(pts):
        a, b = Vector(pts[max(i - 1, 0)]), Vector(pts[min(i + 1, len(pts) - 1)])
        d = (b - a).normalized()
        n = Vector((-d.y, d.x)) * w * 0.5
        rows.append((bm.verts.new((q[0] + n.x, q[1] + n.y, z)), bm.verts.new((q[0] - n.x, q[1] - n.y, z))))
    for (a, b), (c, d) in zip(rows, rows[1:]):
        f = bm.faces.new((a, b, d, c))
        f.normal_update()
        if f.normal.z < 0.0:
            f.normal_flip()
    p.merge(bm, mat)


# --- Wandschmuck ------------------------------------------------------------------------------------------------

def wall_deco():
    p = lib.Part("WallDeco")
    # Bord über der Lochwand
    put(p, left(BZ) @ Matrix.Translation((0, 2.2, 0)), plank)
    # Fahrrad an der linken Wand
    put(p, left(1.85) @ Matrix.Translation((0, 1.78, 0.13)), bicycle)
    # Torwand: Garderobe und Skateboard
    put(p, FRONT @ Matrix.Translation((2.62, 1.8, 0)), coat_rack)
    put(p, FRONT @ Matrix.Translation((3.28, 1.72, 0.02)), skateboard)
    put(p, FRONT @ Matrix.Translation((-2.9, 1.72, 0)), dartboard)
    # Tote Ecke hinten links: Boiler, Klappleiter, Besen
    put(p, at(-2.98, 0, -HZ), boiler)
    put(p, left(-3.02) @ lib._rot((-0.045, 0, 0)), ladder)
    put(p, left(-2.62) @ lib._rot((-0.06, 0, 0.02)), broom)
    # Rechte Wand zwischen Whiteboard und Sicherungskasten
    put(p, right(1.78) @ Matrix.Translation((0, 1.72, 0)), poster)
    # Pflanze auf der Fensterbank
    put(p, at(1.0, 1.183, -HZ + 0.07), plant, 0.05, 8, 0.17, "paint")
    put(p, at(0.22, 1.183, -HZ + 0.07), plant, 0.04, 6, 0.12, "damper", "grass")
    p.build(SOFT)


def boiler(p):
    """Warmwasserboiler an der Rückwand mit Rohren, Thermometer und Ventil."""
    z = 0.3
    turned(p, [(0.0, 1.42), (0.17, 1.43), (0.225, 1.46), (0.24, 1.52), (0.24, 2.2), (0.225, 2.26), (0.17, 2.29), (0.0, 2.3)], "gate", (0, 0, z), 24)
    for y in (1.6, 2.12):
        turned(p, [(0.24, y - 0.022), (0.247, y - 0.018), (0.247, y + 0.018), (0.24, y + 0.022)], "steel", (0, 0, z), 24)
        soft(p, (0, y, 0.035), (0.3, 0.05, 0.07), "steel", 0.008)
    soft(p, (0, 1.72, z + 0.232), (0.15, 0.13, 0.03), "engine", 0.014)
    turned(p, [(0.036, 0.0), (0.036, 0.006), (0.03, 0.008), (0.028, 0.004), (0.0, 0.004)], "white", (-0.028, 1.725, z + 0.247), 14, "z")
    plain(p, (-0.021, 1.733, z + 0.252), (0.024, 0.005, 0.002), "red", "Z")
    p.merge(lib.ball(0.009), "led", Matrix.Translation((0.043, 1.745, z + 0.25)))
    for x, mat in ((-0.09, "blink"), (0.09, "steel")):
        p.tube([(x, 1.45, z), (x, 1.3, z), (x, 1.24, z - 0.05), (x, 1.22, 0.1), (x, 1.17, 0.06), (x, 0.12, 0.06)], 0.015, mat, seg=8)
        for y in (0.35, 0.9):
            soft(p, (x, y, 0.035), (0.05, 0.022, 0.07), "engine", 0.005)
        turned(p, [(0.03, 0.115), (0.03, 0.125), (0.015, 0.13)], mat, (x, 0, 0.06), 10)
    turned(p, [(0.02, 0.0), (0.02, 0.02), (0.008, 0.022), (0.008, 0.035)], "steel", (0.09, 1.02, 0.07), 10, "z")
    turned(p, [(0.034, 0.035), (0.034, 0.046), (0.022, 0.048), (0.0, 0.046)], "red", (0.09, 1.02, 0.07), 8, "z")


def ladder(p):
    """Zusammengeklappte Stehleiter, lehnt an der Wand."""
    t = 1.75
    for m in (-1, 1):
        soft(p, (m * (0.21 - 0.0), t * 0.5, 0.15), (0.03, t, 0.05), "engine", 0.007)
        soft(p, (m * 0.17, t * 0.48, 0.1), (0.026, t * 0.94, 0.035), "steel", 0.006)
        soft(p, (m * 0.21, 0.02, 0.15), (0.042, 0.05, 0.064), "ink", 0.008)
    for i in range(5):
        soft(p, (0, 0.28 + i * 0.29, 0.152), (0.4, 0.026, 0.07), "engine", 0.006)
    for y in (0.4, 1.0):
        soft(p, (0, y, 0.1), (0.32, 0.03, 0.02), "steel", 0.005)
    soft(p, (0, t + 0.01, 0.135), (0.46, 0.035, 0.13), "yellow", 0.012)


def broom(p):
    p.rod((0, 0.17, 0.11), (0, 1.55, 0.11), 0.013, "wood", seg=8, r=0.004)
    soft(p, (0, 0.16, 0.11), (0.3, 0.045, 0.06), "red", 0.012)
    plate(p, [(-0.14, 0.14), (0.14, 0.14), (0.155, 0.01), (0.08, 0.004), (0.0, 0.008), (-0.08, 0.004), (-0.155, 0.01)], 0.088, 0.132, "tape", bevel=0.006)


def dartboard(p):
    """Dartscheibe mit drei Pfeilen (einer daneben)."""
    turned(p, [(0.23, 0.0), (0.23, 0.026), (0.222, 0.032), (0.19, 0.032)], "ink", seg=32, axis="z")
    n = 20
    for i in range(n):
        a0 = (i - 0.5) * math.tau / n
        a1 = a0 + math.tau / n
        dark = i % 2 == 0
        for r0, r1, mat in ((0.03, 0.105, "ink" if dark else "cream"), (0.105, 0.12, "red" if dark else "pcb"),
                            (0.12, 0.175, "ink" if dark else "cream"), (0.175, 0.19, "red" if dark else "pcb")):
            poly(p, [(r0 * math.cos(a0), r0 * math.sin(a0)), (r1 * math.cos(a0), r1 * math.sin(a0)), (r1 * math.cos(a1), r1 * math.sin(a1)), (r0 * math.cos(a1), r0 * math.sin(a1))], 0.032, mat)
    poly(p, disc(14, 0.03), 0.032, "pcb")
    poly(p, disc(10, 0.013), 0.0325, "red")
    for x, y, m in ((0.045, 0.03, "spring"), (-0.06, 0.1, "paint"), (0.29, -0.1, "damper")):
        z = 0.032 if math.hypot(x, y) < 0.23 else 0.0
        q = Vector((x, y, z))
        d = Vector((0.05, 0.16, 1.0)).normalized()
        p.rod(q, q + d * 0.045, 0.002, "steel", seg=5, r=0.0)
        p.rod(q + d * 0.04, q + d * 0.095, 0.006, "steel", seg=7, r=0.0)
        for a in (0.4, 0.4 + math.pi * 0.5):
            put(p, Matrix.Translation(q + d * 0.115) @ lib._rot((-0.16, 0.05, a)), plain, (0, 0, 0), (0.042, 0.0015, 0.045), m, "yY")


def plank(p):
    soft(p, (0, 0, 0.13), (2.1, 0.035, 0.25), "wood", 0.01)
    for x in (-0.8, 0.8):
        soft(p, (x, -0.1, 0.012), (0.035, 0.19, 0.02), "frame", 0.005)
        soft(p, (x, -0.025, 0.11), (0.035, 0.018, 0.2), "frame", 0.005)
        p.tube([(x, -0.17, 0.02), (x, -0.13, 0.06), (x, -0.07, 0.13), (x, -0.03, 0.19)], 0.009, "frame", seg=6)
    y = 0.018
    put(p, at(-0.92, y, 0.13), trailing, 0.5)
    put(p, at(-0.7, y, 0.12), books, [(0.04, 0.24, "spring"), (0.03, 0.21, "cream"), (0.05, 0.25, "paint"), (0.035, 0.2, "pcb"), (0.03, 0.23, "shop"), (0.045, 0.22, "red")])
    put(p, at(-0.27, y, 0.13), trophy)
    put(p, at(0.05, y, 0.13, 0.1), old_computer)
    put(p, at(0.45, y, 0.12, -0.08), carton, 0.26, 0.17, 0.2)
    put(p, at(0.86, y, 0.13), trailing, 0.36, 1)


def trophy(p):
    """Pokal: erster Platz im Kabelsortieren."""
    soft(p, (0, 0.022, 0), (0.09, 0.044, 0.09), "timber", 0.006)
    turned(p, [(0.032, 0.044), (0.03, 0.054), (0.01, 0.07), (0.01, 0.1), (0.032, 0.125), (0.052, 0.17), (0.055, 0.215), (0.048, 0.215), (0.044, 0.18), (0.0, 0.14)], "yellow", seg=18)
    for m in (-1, 1):
        p.tube([(m * 0.05, 0.2, 0), (m * 0.085, 0.195, 0), (m * 0.08, 0.155, 0), (m * 0.044, 0.145, 0)], 0.006, "yellow", seg=6)


def old_computer(p):
    """Alter Heimcomputer mit Röhre und Diskettenschlitz."""
    plate(p, rect(-0.12, 0.12, 0.0, 0.26), -0.07, 0.085, "cream", 0.025, bevel=0.01)
    plate(p, rect(-0.08, 0.08, 0.02, 0.22), -0.1, -0.06, "cream", 0.02, bevel=0.01)
    frame(p, -0.085, 0.085, 0.105, 0.23, [(0.0, 0.074), (-0.004, 0.07), (0.0, 0.086), (0.012, 0.088), (0.016, 0.084)], "seat")
    plate(p, rect(-0.085, 0.085, 0.105, 0.23), 0.083, 0.0865, "ink", 0.02)
    poly(p, [(-0.045, 0.19), (-0.028, 0.18), (-0.045, 0.17)], 0.0875, "led")
    quad(p, -0.018, 0.012, 0.168, 0.174, 0.0875, "led")
    plain(p, (0.045, 0.06, 0.086), (0.08, 0.008, 0.002), "ink", "Z")
    plain(p, (-0.075, 0.06, 0.086), (0.025, 0.012, 0.002), "red", "Z")


def bicycle(p):
    """Fahrrad an zwei Wandhaken, Räder in der x-y-Ebene; Ursprung zwischen den Naben."""
    R = 0.33
    ax, bx = -0.52, 0.5
    for x in (ax, bx):
        pts = [(x + R * math.cos(k * math.tau / 24), R * math.sin(k * math.tau / 24), 0) for k in range(26)]
        p.tube(pts, 0.022, "tire", seg=7)
        rim = [(x + (R - 0.026) * math.cos(k * math.tau / 24), (R - 0.026) * math.sin(k * math.tau / 24), 0) for k in range(26)]
        p.tube(rim, 0.011, "cream", seg=5)
        p.cyl((x, 0, 0), 0.022, 0.09, "steel", "z", seg=10, r=0.004)
        for k in range(8):
            a = k * math.tau / 8 + 0.2
            p.rod((x, 0, 0), (x + (R - 0.03) * math.cos(a), (R - 0.03) * math.sin(a), 0), 0.003, "steel", seg=4, r=0.0)
    crank, seat, head, low = (-0.08, -0.05), (-0.2, 0.36), (0.33, 0.38), (0.36, 0.28)
    v = lambda q, z=0.0: (q[0], q[1], z)
    for a, b, r in ((seat, head, 0.018), (crank, low, 0.02), (crank, seat, 0.018), (head, low, 0.02)):
        p.rod(v(a), v(b), r, "spring", seg=10, r=0.0)
    for m in (-0.045, 0.045):
        p.rod(v(crank, m * 0.5), (ax, 0, m), 0.011, "spring", seg=8, r=0.0)
        p.rod(v(seat, m * 0.4), (ax, 0, m), 0.01, "spring", seg=8, r=0.0)
        p.tube([v(low, m * 0.5), (0.43, 0.14, m), (bx, 0, m)], 0.012, "spring", seg=6)
    # Sattel, Lenker, Kurbel
    p.rod(v(seat), (-0.225, 0.45, 0), 0.012, "steel", seg=8, r=0.0)
    plate(p, [(-0.35, 0.05), (-0.33, 0.075), (-0.24, 0.03), (-0.1, 0.014), (-0.1, -0.014), (-0.24, -0.03), (-0.33, -0.075), (-0.35, -0.05)], 0.445, 0.485, "timber", 0.02, "xz", 0.012)
    p.rod(v(head), (0.3, 0.48, 0), 0.013, "steel", seg=8, r=0.0)
    p.tube([(0.3, 0.48, -0.1), (0.32, 0.485, -0.04), (0.32, 0.485, 0.06), (0.24, 0.49, 0.2)], 0.012, "steel", seg=7)
    p.rod((0.3, 0.485, 0.11), (0.23, 0.49, 0.215), 0.017, "timber", seg=8, r=0.004)
    turned(p, [(0.07, -0.004), (0.07, 0.004), (0.05, 0.006), (0.05, -0.006)], "steel", (crank[0], crank[1], 0.05), 16, "z")
    p.cyl((crank[0], crank[1], 0.03), 0.022, 0.1, "steel", "z", seg=10, r=0.004)
    for m in (-1, 1):
        q = (crank[0] + m * 0.1, crank[1] - m * 0.11)
        p.rod(v(crank, 0.03 + m * 0.045), v(q, 0.03 + m * 0.045), 0.008, "steel", seg=6, r=0.0)
        soft(p, (q[0], q[1], 0.03 + m * 0.075), (0.07, 0.02, 0.05), "ink", 0.006)
    for y in (0.055, -0.055):
        p.rod((crank[0], crank[1] + y, 0.05), (ax, y * 0.4, 0.05), 0.005, "ink", seg=5, r=0.0)
    # Korb vorn, Rücklicht, zwei Haken in der Wand
    soft(p, (-0.86, 0.16, 0), (0.02, 0.035, 0.035), "red", 0.006)
    for x in (-0.13, 0.22):
        p.tube([(x, 0.38, -0.13), (x, 0.352, -0.05), (x, 0.352, 0.02), (x, 0.4, 0.045)], 0.012, "ink", seg=6)
        p.cyl((x, 0.38, -0.12), 0.034, 0.02, "ink", "z", seg=12, r=0.004)


def coat_rack(p):
    """Hakenleiste mit Kapuzenpulli, Mütze und Schlüsselband."""
    soft(p, (0, 0, 0.014), (0.86, 0.1, 0.028), "wood", 0.01)
    for x in (-0.3, -0.1, 0.1, 0.3):
        p.tube([(x, 0.0, 0.02), (x, -0.005, 0.06), (x, 0.03, 0.085)], 0.009, "timber", seg=6)
        p.merge(lib.ball(0.015), "timber", Matrix.Translation((x, 0.035, 0.088)))
    # Pulli: Körper, Ärmel, Kapuze, Bauchtasche
    body = [(-0.33, -0.09), (-0.27, -0.03), (-0.13, -0.03), (-0.07, -0.09), (-0.08, -0.6), (-0.32, -0.6)]
    plate(p, body, 0.025, 0.105, "paint", 0.03, bevel=0.022)
    for m, x in ((-1, -0.31), (1, -0.09)):
        plate(p, [(x + m * 0.0, -0.07), (x + m * 0.055, -0.13), (x + m * 0.075, -0.5), (x + m * 0.01, -0.5), (x - m * 0.03, -0.2)], 0.035, 0.1, "paint", 0.02, bevel=0.018)
        plate(p, rect(x + m * 0.042 - 0.036, x + m * 0.042 + 0.036, -0.535, -0.49), 0.04, 0.095, "peg", 0.012, bevel=0.012)
    plate(p, rect(-0.325, -0.075, -0.64, -0.59), 0.03, 0.1, "peg", 0.015, bevel=0.014)
    plate(p, [(-0.29, -0.02), (-0.27, 0.05), (-0.2, 0.075), (-0.13, 0.05), (-0.11, -0.02), (-0.2, -0.11)], 0.05, 0.118, "paint", 0.03, bevel=0.02)
    plate(p, [(-0.25, 0.0), (-0.235, 0.035), (-0.165, 0.035), (-0.15, 0.0), (-0.2, -0.07)], 0.117, 0.12, "engine", 0.02)
    plate(p, [(-0.27, -0.5), (-0.24, -0.38), (-0.16, -0.38), (-0.13, -0.5)], 0.1, 0.115, "paint", 0.012, bevel=0.008)
    # Schirmmütze
    turned(p, [(0.082, -0.03), (0.086, 0.0), (0.075, 0.045), (0.045, 0.075), (0.0, 0.084)], "spring", (0.1, -0.035, 0.09), 14)
    plate(p, [(0.03, 0.15), (0.05, 0.215), (0.1, 0.235), (0.15, 0.215), (0.17, 0.15), (0.1, 0.13)], -0.066, -0.052, "red", 0.03, "xz")
    # Schlüsselband mit Ausweis
    p.tube([(0.3, 0.02, 0.09), (0.265, -0.12, 0.05), (0.3, -0.3, 0.035)], 0.005, "shop", seg=5)
    p.tube([(0.3, 0.02, 0.09), (0.335, -0.12, 0.05), (0.3, -0.3, 0.035)], 0.005, "shop", seg=5)
    plate(p, rect(0.262, 0.338, -0.41, -0.3), 0.03, 0.036, "white", 0.01)
    quad(p, 0.272, 0.302, -0.355, -0.315, 0.0375, "paint")


def skateboard(p):
    """Skateboard hochkant, Rollen zum Raum."""
    pts = []
    for k in range(24):
        a = k * math.tau / 24
        x, y = 0.1 * math.cos(a), math.sin(a)
        pts.append((x, math.copysign(0.3 + 0.1 * abs(y), y) if abs(y) > 0.02 else 0.0))
    plate(p, pts, 0.0, 0.02, "shop", bevel=0.005)
    plate(p, [(x * 0.55, y * 0.45) for x, y in pts], 0.02, 0.0215, "yellow")
    for y in (-0.22, 0.22):
        soft(p, (0, y, 0.035), (0.05, 0.075, 0.03), "steel", 0.008)
        p.rod((-0.085, y, 0.052), (0.085, y, 0.052), 0.008, "steel", seg=6, r=0.0)
        for m in (-1, 1):
            p.cyl((m * 0.075, y, 0.052), 0.03, 0.036, "spring", "x", seg=14, r=0.008)


def poster(p):
    """Gerahmtes Plakat: Rakete über Hügeln."""
    w, t = 0.27, 0.36
    plate(p, rect(-w, w, -t, t), 0.0, 0.012, "frame")
    frame(p, -w, w, -t, t, [(-0.004, 0.012), (0.0, 0.026), (0.022, 0.026), (0.026, 0.02), (0.026, 0.0)], "timber")
    z = 0.0135
    quad(p, -w + 0.03, w - 0.03, -t + 0.03, t - 0.03, z, "peg")
    hills = [(-w + 0.03, -t + 0.03), (w - 0.03, -t + 0.03), (w - 0.03, -0.17), (0.12, -0.13), (0.0, -0.18), (-0.1, -0.15), (-w + 0.03, -0.2)]
    poly(p, hills, z + 0.0015, "pcb")
    poly(p, disc(18, 0.055, 0.14, 0.22), z + 0.0015, "yellow")
    put(p, at(-0.02, 0.0, z + 0.002, 0, 0, -0.3), rocket)


def rocket(p):
    for m in (-1, 1):
        plate(p, [(m * 0.045, -0.03), (m * 0.1, -0.1), (m * 0.095, -0.14), (m * 0.04, -0.105)], 0.0, 0.006, "red")
    plate(p, [(-0.03, -0.12), (0.03, -0.12), (0.022, -0.17), (0.0, -0.215), (-0.022, -0.17)], 0.0, 0.004, "blink")
    plate(p, [(-0.012, -0.12), (0.012, -0.12), (0.0, -0.17)], 0.004, 0.006, "yellow")
    hull = [(-0.05, -0.12), (0.05, -0.12), (0.062, -0.03), (0.058, 0.06), (0.036, 0.14), (0.0, 0.19), (-0.036, 0.14), (-0.058, 0.06), (-0.062, -0.03)]
    plate(p, hull, 0.0, 0.01, "white", bevel=0.004)
    plate(p, [(-0.036, 0.14), (0.036, 0.14), (0.0, 0.19)], 0.009, 0.0115, "red")
    turned(p, [(0.03, 0.0), (0.03, 0.006), (0.022, 0.006), (0.02, 0.002), (0.0, 0.002)], "paint", (0, 0.05, 0.01), 16, "z")


# --- Teppich und Pizza ------------------------------------------------------------------------------------------------

def rug():
    """Flacher Streifenteppich vor der Werkbank (1 cm hoch, keine Kollision)."""
    p = lib.Part("Rug")
    x0, x1 = -2.45, -1.05
    z, end = -2.35, -0.05
    bands = [(0.12, "cream"), (0.16, "spring"), (0.07, "cream"), (0.28, "peg"), (0.07, "cream"), (0.16, "damper"), (0.58, "cream")]
    bands += [b for b in reversed(bands[:-1])]
    scale = (end - z) / sum(b[0] for b in bands)
    for w, mat in bands:
        w *= scale
        sheet(p, [(x0, 0.008), (x0 + 0.012, 0.02), (x1 - 0.012, 0.02), (x1, 0.008)], z, z + w, mat, "z", (0, 1, 0))
        z += w
    # Rauten auf dem breiten Mittelstreifen
    for i in range(5):
        x = x0 + (x1 - x0) * (i + 0.5) / 5
        put(p, at(x, 0.0213, -1.2, 0.0, -math.pi * 0.5), poly, [(-0.1, 0.0), (0.0, -0.17), (0.1, 0.0), (0.0, 0.17)], 0.0, "paint" if i % 2 else "spring")
    for zz, m in ((-2.35, -1), (-0.05, 1)):
        for i in range(24):
            x = x0 + 0.03 + (x1 - x0 - 0.06) * i / 23
            plain(p, (x, 0.0125, zz + m * 0.03), (0.018, 0.006, 0.06), "cream", "xXY" + ("Z" if m > 0 else "z"))
    p.build(SOFT)


def pizza():
    """Stapel Pizzakartons in der Ecke, der oberste ist offen (Garagenromantik)."""
    p = lib.Part("Pizza")
    x, z = -HX + 0.4, HZ - 0.5
    for i in range(5):
        put(p, at(x, 0.012 + i * 0.052, z, i * 0.17), pizza_box, i % 2 == 1)
    put(p, at(x, 0.012 + 5 * 0.052, z, 2.6), open_box)
    p.build(SOFT)


def pizza_box(p, light):
    soft(p, (0, 0.025, 0), (0.42, 0.049, 0.42), "cream" if light else "card", 0.006)
    plain(p, (0, 0.03, 0), (0.424, 0.003, 0.424), "timber", "xXzZ")
    for a in range(4):
        put(p, at(0, 0, 0, a * math.pi * 0.5), quad, -0.07, 0.07, 0.008, 0.024, 0.2115, "red")


def open_box(p):
    s = 0.21
    plate(p, rect(-s, s, -s, s), 0.0, 0.006, "card", plane="xz")
    for a in range(4):
        put(p, at(0, 0, 0, a * math.pi * 0.5), plain, (0, 0.022, s - 0.004), (s * 2, 0.044, 0.006), "card")
    # Deckel steht hinten offen
    put(p, at(0, 0.044, -s) @ lib._rot((-0.28, 0, 0)), plate, rect(-s, s, 0.0, s * 2), -0.006, 0.0, "card")
    put(p, at(0, 0.044, -s) @ lib._rot((-0.28, 0, 0)), poly, disc(20, 0.13, 0.0, s), 0.0015, "red")
    # Pizza mit fehlendem Stück
    a0, a1 = 0.5, math.tau - 0.35
    n = 22
    rim = [(0.18 * math.cos(a0 + (a1 - a0) * k / n), 0.18 * math.sin(a0 + (a1 - a0) * k / n)) for k in range(n + 1)]
    plate(p, [(0, 0), *rim], 0.006, 0.018, "damper", plane="xz")
    p.tube([(x, 0.018, z) for x, z in rim], 0.014, "wood", seg=6)
    for k, (r, a) in enumerate(((0.1, 1.0), (0.12, 2.0), (0.06, 2.9), (0.125, 3.3), (0.1, 4.3), (0.12, 5.2), (0.05, 5.0))):
        turned(p, [(0.026, 0.018), (0.024, 0.024), (0.0, 0.025)], "red", (r * math.cos(a), 0, r * math.sin(a)), 10)


def interior():
    stage = lib.Stage("SWF_Interior", "interior.glb", "Interior")
    workbench()
    pegboard()
    shelf()
    whiteboard()
    wall_deco()
    rug()
    pizza()
    return stage.finish()


# --- Laptop ---------------------------------------------------------------------------------------------------------------

def laptop():
    stage = lib.Stage("SWF_Laptop", "laptop.glb", "Laptop")
    p = lib.Part("Base")
    w, d = 0.38, 0.26
    # Gehäuse mit Keilform, Mulde für die Tastatur
    plate(p, rect(-w * 0.5, w * 0.5, -d * 0.5, d * 0.5), 0.0045, 0.022, "silver", 0.016, "xz", 0.0035, 4)
    plate(p, rect(-0.165, 0.165, -0.098, 0.028), 0.0215, 0.0224, "pewter", 0.005, "xz")
    # Tasten: vier Reihen plus Funktionsreihe und Leertaste
    rows = [(-0.0905, 0.011, [1.0] * 13), (-0.0745, 0.017, [1.0] * 12 + [1.7]), (-0.0545, 0.017, [1.4] + [1.0] * 12),
            (-0.0345, 0.017, [1.7] + [1.0] * 10 + [1.8]), (-0.0145, 0.017, [2.1] + [1.0] * 9 + [2.3]), (0.0055, 0.017, [1.1, 1.1, 1.1, 1.3, 5.4, 1.2, 1.1, 1.1, 1.1])]
    x0, x1, gap = -0.161, 0.161, 0.0032
    for i, (z, kd, keys) in enumerate(rows):
        unit = (x1 - x0 - gap * (len(keys) - 1)) / sum(keys)
        x = x0
        for k, n in enumerate(keys):
            kw = unit * n
            accent = (i == 0 and k == 0) or (i == 3 and k == len(keys) - 1)
            key(p, x, x + kw, z, z + kd, "spring" if accent else "ink")
            x += kw + gap
    # Touchpad, Lautsprecher, Anschlüsse, Füße, Scharnier
    plate(p, rect(-0.058, 0.058, 0.04, 0.112), 0.0215, 0.0226, "pewter", 0.006, "xz")
    for m in (-1, 1):
        for i in range(9):
            plain(p, (m * 0.177, 0.0222, -0.09 + i * 0.0125), (0.005, 0.0008, 0.006), "ink", "Y")
        for i, (z, l) in enumerate(((-0.07, 0.016), (-0.04, 0.011), (-0.018, 0.011))):
            plain(p, (m * w * 0.5, 0.013, z), (0.0012, 0.006, l), "ink", "xXyYzZ")
        for z in (-0.1, 0.1):
            p.cyl((m * 0.16, 0.0025, z), 0.012, 0.005, "ink", "y", seg=10, r=0.001)
    for x in (-0.12, 0.12):
        p.cyl((x, 0.022, -0.1255), 0.0065, 0.07, "ink", "x", seg=10, r=0.0015)
    p.build(SOFT)
    # Deckel im eigenen System: y = 0 am Scharnier, Bildfläche bei z = 0 (0,36 × 0,225 m, Mitte y = 0,13)
    p = lib.Part("Lid")
    plate(p, rect(-w * 0.5, w * 0.5, 0.004, 0.25), -0.0125, -0.0005, "silver", 0.014, bevel=0.003, seg=4)
    # Rahmen ums Bild: innen knapp außerhalb der Bildfläche
    hw, y0, y1 = 0.1803, 0.0172, 0.2428
    frame(p, -hw, hw, y0, y1, [(0.0, -0.0006), (0.0, 0.0012), (0.0062, 0.0012), (0.0072, 0.0)], "ink")
    quad(p, -hw - 0.007, hw + 0.007, y0 - 0.007, y1 + 0.006, -0.0004, "ink")
    turned(p, [(0.0016, 0.0), (0.0, 0.0002)], "paint", (0.0, 0.2465, 0.0013), 8, "z")
    # Rückseite: Aufkleber mit Rakete
    put(p, at(0.0, 0.13, -0.0126, math.pi), lid_sticker)
    p.build(SOFT)
    return stage.finish()


def key(p, x0, x1, z0, z1, mat, y0=0.0222, y1=0.0252, c=0.0016):
    """Taste mit leicht schrägen Flanken."""
    import bmesh
    bm = bmesh.new()
    lo = [bm.verts.new((x, y0, z)) for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))]
    hi = [bm.verts.new((x, y1, z)) for x, z in ((x0 + c, z0 + c), (x1 - c, z0 + c), (x1 - c, z1 - c), (x0 + c, z1 - c))]
    bm.faces.new(hi[::-1])
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((lo[j], lo[i], hi[i], hi[j]))
    p.merge(bm, mat)


def lid_sticker(p):
    turned(p, [(0.034, 0.0), (0.034, 0.0012), (0.0, 0.0012)], "spring", seg=24, axis="z")
    turned(p, [(0.028, 0.0012), (0.0, 0.0018)], "white", seg=24, axis="z")
    put(p, at(0.0, -0.001, 0.0018, 0, 0, -0.6) @ Matrix.Diagonal(Vector((0.13, 0.13, 0.13, 1.0))), rocket)


# --- Spiegel ----------------------------------------------------------------------------------------------------------------

def mirror():
    """Wandspiegel 0,62 × 1,36 m mit Hutablage; Rückseite an der Wand, Glas und Ablage nach -Z."""
    stage = lib.Stage("SWF_Mirror", "mirror.glb", "Mirror")
    p = lib.Part("Mirror")
    put(p, at(0, 0, 0, math.pi), mirror_face)
    p.build(SOFT)
    return stage.finish()


def mirror_face(p):
    w, t = 0.31, 0.68
    n = 5
    outer = lib.rounded(rect(-w, w, -t, t), 0.07, n)
    plate(p, outer, -0.03, 0.018, "wood", bevel=0.006)
    # Gerundeter Rahmen in zwei Stufen, innen eine helle Leiste
    ring_strip(p, w, t, [(0.0, 0.016), (0.004, 0.03), (0.016, 0.037), (0.034, 0.037), (0.044, 0.03), (0.046, 0.0225)], "wood")
    ring_strip(p, w, t, [(0.046, 0.0265), (0.049, 0.0285), (0.056, 0.0285), (0.058, 0.0225)], "trim")
    poly(p, lib.rounded(rect(-w + 0.056, w - 0.056, -t + 0.056, t - 0.056), 0.05, n), 0.0235, "mirror")
    # Glanzstreifen auf dem Glas
    for i in range(2):
        x, y, a, b = -0.12 + i * 0.09, 0.3 + i * 0.05, 0.025 - i * 0.01, 0.25 - i * 0.09
        poly(p, [(x - a - b * 0.5, y - b), (x + a - b * 0.5, y - b), (x + a + b * 0.5, y + b), (x - a + b * 0.5, y + b)], 0.0245, "white")
    # Hutablage auf zwei Konsolen, darunter Hakenleiste
    y = t + 0.04
    soft(p, (0, y, 0.07), (0.7, 0.035, 0.2), "wood", 0.012)
    p.rod((-0.33, y + 0.045, 0.155), (0.33, y + 0.045, 0.155), 0.008, "steel", seg=8, r=0.003)
    for m in (-1, 1):
        p.rod((m * 0.33, y + 0.01, 0.155), (m * 0.33, y + 0.045, 0.155), 0.008, "steel", seg=8, r=0.003)
        plate(p, [(-0.03, y - 0.015), (0.13, y - 0.015), (0.125, y - 0.035), (0.05, y - 0.06), (0.018, y - 0.12), (-0.03, y - 0.12)], m * 0.27 - 0.014, m * 0.27 + 0.014, "timber", 0.012, "zy", 0.004)


def ring_strip(p, w, t, profile, mat, r=0.07, n=5):
    """Profil um ein gerundetes Rechteck; profile: [(Einrückung, z)]."""
    import bmesh
    bm = bmesh.new()
    loops = [[bm.verts.new((x, y, z)) for x, y in lib.rounded(rect(-w + u, w - u, -t + u, t - u), max(0.012, r - u * 0.6), n)] for u, z in profile]
    faces = []
    for a, b in zip(loops, loops[1:]):
        for k in range(len(a)):
            j = (k + 1) % len(a)
            faces.append(bm.faces.new((a[k], a[j], b[j], b[k])))
    bm.normal_update()
    if sum(f.normal.z * f.calc_area() for f in faces) < 0.0:
        bmesh.ops.reverse_faces(bm, faces=faces)
    p.merge(bm, mat)


for result in (laptop(), mirror(), interior()):
    print("INTERIOR", os.path.basename(result["glb"]), result["total"], result["tris"])
