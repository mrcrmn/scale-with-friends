"""Der Van in Modulen (Blender 4.2+/5.x, über das Blender-MCP oder blender -b -P).

Baut in einer eigenen Szene „SWF_Van“ alle Bauteile und exportiert sie nach
assets/models/van.glb. Die Szene des Nutzers bleibt unberührt.

Aufbau in Ebenen (LAYERS): Fahrwerk → Federung → Räder → Boden → Innenraum → Karosserie →
Anbauteile (Türen, Haube, Klappe, Dach, Scheiben). Jedes Bauteil ist ein eigenes Objekt, sein
Ursprung liegt am Scharnier bzw. an der Aufhängung.

Explosionsansicht: Am Empty „Van“ den Regler „explosion“ (0–1) ziehen. Jedes Bauteil trägt
seine Verschiebung als Eigenschaft „explode“ (Godot-Koordinaten, Meter) und seine Ebene als
„layer“; beides landet als Extras in der .glb und steuert dieselbe Ansicht im Spiel.

Konventionen (Godot-Koordinaten): Y oben, -Z vorne, Y = 0 ist der Boden in Ruhelage.
Materialnamen („swf_paint“ usw.) bestimmen in Godot die Farbe, siehe core/model_lib.gd.
"""

import importlib
import math
import os
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
from swf_lib import (MATS, X, Y, Z, ball, copy, cut, drop, fill, inset, mirror, prism, ribbon, rounded, slice_at,
                     smooth, soften, to_object, vol_back, vol_side, vol_top)

LAYERS = ["Fahrwerk", "Federung", "Räder", "Boden", "Innenraum", "Karosserie", "Anbauteile"]
CHASSIS, SUSPENSION, WHEELS, FLOOR, CABIN, BODY, PANELS = range(7)

# --- Maße (müssen zu vehicles/van/van_body.gd passen) ---------------------------------------
HW = 0.98                     # halbe Breite
WHEEL_R = 0.36
WHEEL_X = 0.84
FRONT_Z = -1.62
REAR_Z = 1.50
FLOOR_Y = 0.60                # Oberkante Ladeboden
SKIN = 0.045                  # Blechdicke
GAP = 0.011                   # Fugen zwischen Karosserie und Anbauteilen
RUBBER = 0.022                # Gummirahmen der Scheiben
GATE_HINGE = (0.0, 1.94, 2.30)
HOOD_HINGE = (0.0, 1.08, -1.56)
DOOR_HINGE = (0.95, 0.9, -1.12)


def warp(p):
    """Weiche Wölbung der Außenhaut: oben schmaler, Bug und Heck in der Draufsicht gebogen."""
    x, y, z = p
    n = x / HW
    f = 1.0
    if y > 1.1:
        f -= 0.075 * ((y - 1.1) / 1.0) ** 1.4
    if y < 0.62:
        f -= 0.03 * min((0.62 - y) / 0.2, 1.0) ** 2
    if z < -1.8:
        f -= 0.07 * min((-1.8 - z) / 0.55, 1.0) ** 2
    if z > 1.9:
        f -= 0.03 * min((z - 1.9) / 0.46, 1.0) ** 2
    dz = 0.12 * n * n * smooth((-0.7 - z) / 0.8) - 0.05 * n * n * smooth((z - 1.6) / 0.7)
    dy = -0.035 * n * n * smooth((y - 1.9) / 0.2)
    dy -= 0.04 * n * n * smooth((-1.45 - z) / 0.3) * smooth((y - 0.85) / 0.1)
    return Vector((x * f, y + dy, z + dz))


class VanPart(lib.Part):
    """Bauteil, dessen Körper auf Wunsch (warped=True) der Wölbung der Außenhaut folgen."""

    def __init__(self, *args, **kw):
        super().__init__(*args, **kw)
        self.warp = warp


def side_x(y, z):
    """Halbe Breite der Außenhaut an dieser Stelle."""
    return warp((HW, y, z)).x


# --- Außenhaut --------------------------------------------------------------------------------

# Seitenansicht als (z, y): Bug, Haube, Frontscheibe, Dach, Heck
PROFILE = [(-2.33, 0.42), (-2.36, 0.97), (-1.54, 1.10), (-0.86, 2.03), (0.7, 2.13), (2.31, 2.07), (2.36, 1.10), (2.34, 0.42)]
RADII = [0.0, 0.17, 0.10, 0.30, 0.6, 0.12, 0.3, 0.0]
STRIPE = (1.01, 1.10)
SILL = 0.50


def shell(t, mat):
    """Vollkörper der Karosserie, um t nach innen versetzt."""
    poly = inset(PROFILE, t)
    if t > 0.0:   # Innenkörper nach unten offen lassen
        poly[0] = (poly[0][0], 0.1)
        poly[-1] = (poly[-1][0], 0.1)
    bm = prism(rounded(poly, [max(0.0, r - t) for r in RADII], 6), Z, Y, X, -HW + t, HW - t)
    hw = HW - t
    rims = [e for e in bm.edges if abs(abs(e.verts[0].co.x) - hw) < 1e-5 and abs(e.verts[0].co.x - e.verts[1].co.x) < 1e-5]
    bmesh.ops.bevel(bm, geom=rims, offset=0.10 - t, segments=5, profile=0.5, affect="EDGES", clamp_overlap=True)
    for y in [SILL, *STRIPE, 1.25, 1.4, 1.55, 1.7, 1.85, 1.95]:
        slice_at(bm, Y, y)
    for z in [-2.25, -2.1, -1.95, -1.8, -1.65, -1.5, -1.35, -1.2, -1.05, -0.9, -0.75, 1.75, 1.95, 2.15, 2.25]:
        slice_at(bm, Z, z)
    for x in [-0.75, -0.5, -0.25, 0.0, 0.25, 0.5, 0.75]:
        slice_at(bm, X, x)
    for v in bm.verts:
        v.co = warp(v.co)
    return to_object(bm, mat, "haut")


def paint_bands(ob):
    """Zierstreifen und Schweller auf der Außenseite einfärben."""
    paint, trim, dark = MATS.index("paint"), MATS.index("trim"), MATS.index("dark")
    for p in ob.data.polygons:
        if p.material_index != paint:
            continue
        ys = [ob.data.vertices[v].co.y for v in p.vertices]
        zs = [ob.data.vertices[v].co.z for v in p.vertices]
        if max(ys) < SILL + 0.004:
            p.material_index = dark
        elif abs(p.normal.x) > 0.7 and min(zs) > DOOR[0][0] - 0.004 and min(ys) > STRIPE[0] - 0.004 and max(ys) < STRIPE[1] + 0.004:
            p.material_index = trim


# Schnittkanten der Anbauteile, Seitenansicht als (z, y)
DOOR = [(-1.13, 0.50), (-1.13, 1.12), (-0.68, 1.91), (-0.01, 1.91), (-0.01, 0.50)]
DOOR_WINDOW = [(-1.035, 1.17), (-0.645, 1.835), (-0.10, 1.835), (-0.10, 1.17)]
SLIDE = [(0.03, 0.50), (0.03, 1.91), (0.985, 1.91), (0.985, 0.50)]
# Heck als (x, y), Haube als (x, z)
GATE = [(-0.82, 0.57), (0.82, 0.57), (0.78, 1.94), (-0.78, 1.94)]
GATE_WINDOW = [(-0.62, 1.26), (0.62, 1.26), (0.59, 1.80), (-0.59, 1.80)]
HOOD = [(-0.80, -2.7), (0.80, -2.7), (0.80, -1.585), (-0.80, -1.585)]
ROOF_Y = 1.985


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


def cut_panels():
    """Schneidet die Karosserie in Bleche. Liefert {Name: [Objekte]}."""
    skin = shell(0.0, "paint")
    cut(skin, shell(SKIN, "lining"), "DIFFERENCE")
    inner = shell(SKIN + 0.001, "ink")
    cut(inner, shell(SKIN + 0.014, "ink"), "DIFFERENCE")
    for z in (FRONT_Z, REAR_Z):
        for s in (-1, 1):
            arch = [(z + 0.455 * math.cos(a), WHEEL_R + 0.455 * math.sin(a)) for a in [k * math.tau / 36 for k in range(36)]]
            cut(skin, to_object(prism(arch, Z, Y, X, 0.6 if s > 0 else -1.3, 1.3 if s > 0 else -0.6), "dark"), "DIFFERENCE")

    out, rubber = {}, {"Body": [], "DoorL": [], "DoorR": [], "Tailgate": []}

    def roof(t):
        return vol_top([(-1.3, -3), (1.3, -3), (1.3, 3), (-1.3, 3)], ROOF_Y + t, 2.6)

    def gate(t):
        return vol_back(GATE, 2.1, 2.7, 0.10, t)

    def hood(t):
        return vol_top(HOOD, 0.88 + t, 1.6, 0.06, t)

    def slide(t):
        return vol_side(SLIDE, 0.45, 1.3, 0.10, t)

    for make, name in ((roof, "Roof"), (gate, "Tailgate"), (hood, "Hood"), (slide, "SlideDoor")):
        # Das Dach ist fast flach und wird nach Höhe geschnitten: ein breiter Ring läge über dem Himmel
        rubber["Body"].append(seal(inner, make, 0.004 if name == "Roof" else 0.034))
        out[name] = take(skin, make, name)
    out["GlassTailgate"] = window(out["Tailgate"], lambda t: vol_back(GATE_WINDOW, 2.1, 2.7, 0.09, t), "GlassTailgate", rubber["Tailgate"])
    for s, side in ((-1, "L"), (1, "R")):
        x0, x1 = (0.45, 1.3) if s > 0 else (-1.3, -0.45)
        rubber["Body"].append(seal(inner, lambda t: vol_side(DOOR, x0, x1, 0.10, t)))
        door = take(skin, lambda t: vol_side(DOOR, x0, x1, 0.10, t), "Door" + side)
        out["GlassDoor" + side] = window(door, lambda t: vol_side(DOOR_WINDOW, x0, x1, 0.07, t), "GlassDoor" + side, rubber["Door" + side])
        out["Door" + side] = door
    # Frontscheibe: Schnitt senkrecht zur Scheibe, Ecken rund
    a, b = Vector((0, PROFILE[2][1], PROFILE[2][0])), Vector((0, PROFILE[3][1], PROFILE[3][0]))
    up = (b - a).normalized()
    out_dir = Vector(X).cross(up)
    n = (b - a).length
    pane = [(-0.82, 0.085), (0.82, 0.085), (0.765, n - 0.14), (-0.765, n - 0.14)]
    out["Windscreen"] = window(skin, lambda t: prism(rounded(inset(pane, t), 0.09 - t), X, up, out_dir, -0.25, 0.25, a), "Windscreen", rubber["Body"])
    # Rückleuchten: Stücke der gewölbten Heckecken
    lamp = [(0.85, 0.80), (1.1, 0.80), (1.1, 1.24), (0.85, 1.24)]
    lamps = [take(skin, lambda t: vol_back(q, 2.21, 2.7, 0.03, t * 0.6), "LightsRear") for q in (lamp, mirror(lamp))]
    out["Body"] = skin
    for name, ob in out.items():
        if name == "Roof":
            for p in ob.data.polygons:
                if p.material_index == MATS.index("paint"):
                    p.material_index = MATS.index("trim")
        elif name in ("Body", "Hood", "SlideDoor", "Tailgate", "DoorL", "DoorR"):
            paint_bands(ob)
        else:
            continue   # Scheiben sitzen bündig im Rahmen und bleiben scharfkantig
        soften(ob)
    for ob in lamps:
        fill(ob, "rear")
        soften(ob)
    for obs in rubber.values():
        for ob in obs:
            if ob.name.startswith("Glass") or ob.name.startswith("Wind"):
                soften(ob, 0.005)
    drop(inner)
    parts = {name: [ob] + rubber.get(name, []) for name, ob in out.items()}
    parts["LightsRear"] = lamps
    return parts


# --- Fahrwerk ---------------------------------------------------------------------------------

def chassis():
    f = VanPart("Frame", CHASSIS, (0, 0.55, 0))
    for s in (-1, 1):
        f.box((s * 0.42, 0.47, 0.05), (0.08, 0.10, 4.3), "frame", 0.015)
        # Federbeindome vorn
        f.box((s * 0.485, 0.70, FRONT_Z + 0.02), (0.05, 0.46, 0.30), "frame", 0.02)
        f.box((s * 0.575, 0.955, FRONT_Z + 0.02), (0.23, 0.05, 0.30), "frame", 0.02)
        # Lagerböcke der Blattfedern und Querlenker
        for z in (0.92, 2.10):
            f.box((s * 0.50, 0.46, z), (0.12, 0.09, 0.07), "steel", 0.015)
        for z in (-1.82, -1.42):
            f.box((s * 0.42, 0.38, z), (0.07, 0.12, 0.08), "steel", 0.015)
    for z, h in ((-2.06, 0.09), (-1.12, 0.07), (-0.30, 0.07), (0.62, 0.07), (1.02, 0.08), (2.14, 0.09)):
        f.box((0, 0.47, z), (0.88, h, 0.08), "frame", 0.015)
    f.box((0, 0.36, FRONT_Z), (0.72, 0.07, 0.52), "frame", 0.025)            # Hilfsrahmen
    f.box((0, 0.41, FRONT_Z + 0.36), (0.62, 0.05, 0.05), "steel", 0.02)      # Zahnstange der Lenkung
    f.build()

    e = VanPart("Engine", CHASSIS, (0, 0.75, -1.75))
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
    e.box((0, 0.68, -2.14), (0.74, 0.36, 0.05), "steel", 0.015)              # Kühler
    for i in range(9):
        e.box((0, 0.54 + i * 0.035, -2.168), (0.68, 0.012, 0.01), "ink", 0.0)
    e.build()

    x = VanPart("Exhaust", CHASSIS, (0.0, 0.10, 1.25))
    x.tube([(0.10, 0.46, -1.52), (0.12, 0.34, -1.36), (0.16, 0.31, -1.1), (0.18, 0.31, 0.2), (0.18, 0.33, 0.9),
            (0.24, 0.30, 1.05)], 0.028, "steel")
    x.cyl((0.17, 0.32, -0.55), 0.06, 0.34, "steel", "z", r=0.03)             # Katalysator
    x.tube([(0.24, 0.30, 1.0), (0.24, 0.27, 1.5), (0.24, 0.31, 1.85), (0.30, 0.33, 2.0), (0.62, 0.34, 2.06),
            (0.66, 0.34, 2.12), (0.66, 0.34, 2.38)], 0.026, "steel")
    x.box((0.18, 0.33, 0.55), (0.24, 0.12, 0.44), "steel", 0.055, seg=3)     # Schalldämpfer
    x.build()

    t = VanPart("Tank", CHASSIS, (-1.15, 0.35, 0))
    t.box((-0.17, 0.36, 0.10), (0.38, 0.17, 0.80), "ink", 0.05, seg=3)
    for z in (-0.12, 0.32):
        t.box((-0.17, 0.36, z), (0.395, 0.185, 0.04), "steel", 0.05, seg=3)
    t.tube([(-0.34, 0.40, 0.30), (-0.55, 0.47, 0.40), (-0.80, 0.56, 0.62)], 0.025, "ink")
    t.build()


# --- Federung ---------------------------------------------------------------------------------

# Gelenkpunkte rechts (links gespiegelt). Dieselben Punkte stehen in vehicles/van/suspension_model.gd.
ARM_IN, ARM_OUT = (0.40, 0.31, FRONT_Z), (0.70, 0.28, FRONT_Z)
STRUT_TOP, STRUT_LOW = (0.60, 0.94, FRONT_Z + 0.02), (0.635, 0.33, FRONT_Z)
STRUT_SEAT = 0.30             # Federteller über dem unteren Lager
SHAFT_IN, SHAFT_OUT = (0.27, 0.44, FRONT_Z + 0.02), (0.74, WHEEL_R, FRONT_Z)
LEAF_X = 0.52
LEAF_FRONT, LEAF_REAR, LEAF_SEAT = (LEAF_X, 0.44, 0.92), (LEAF_X, 0.45, 2.10), (LEAF_X, 0.415, REAR_Z)
SHOCK_TOP, SHOCK_LOW = (0.30, 0.50, 1.04), (0.36, 0.33, REAR_Z - 0.04)


def sided(p, s):
    return (p[0] * s, p[1], p[2])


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


def suspension():
    for s, side in ((-1, "L"), (1, "R")):
        # Vorn: Dreieckslenker, Federbein (Rohr, Stange, Feder), Radträger, Antriebswelle
        a, b = sided(ARM_IN, s), sided(ARM_OUT, s)
        p = VanPart("Arm" + side, SUSPENSION, (s * 0.35, 0.05, 0), a)
        for z in (-0.17, 0.17):
            p.rod((a[0], a[1], a[2] + z), b, 0.022, "steel")
            p.cyl((a[0], a[1], a[2] + z), 0.035, 0.07, "ink", "z")
        p.cyl(b, 0.032, 0.05, "ink")
        p.build()

        top, low = Vector(sided(STRUT_TOP, s)), Vector(sided(STRUT_LOW, s))
        up = (top - low).normalized()
        p = VanPart("StrutTube" + side, SUSPENSION, (s * 0.65, 0.10, 0), low)
        p.rod(low, low + up * 0.36, 0.036, "damper", seg=16)
        p.rod(low + up * (STRUT_SEAT - 0.015), low + up * STRUT_SEAT, 0.088, "steel", seg=20)
        p.build()
        p = VanPart("StrutRod" + side, SUSPENSION, (s * 0.65, 0.95, 0), top)
        p.rod(top, low + up * 0.13, 0.014, "steel")
        p.rod(top - up * 0.03, top, 0.085, "ink", seg=20)
        p.build()
        p = VanPart("Spring" + side, SUSPENSION, (s * 0.65, 0.52, 0), top - up * 0.03)
        p.tube(spring_points(top - up * 0.035, low + up * (STRUT_SEAT + 0.005), 0.064, 5.5), 0.0125, "spring", seg=8)
        p.build()

        p = VanPart("Knuckle" + side, SUSPENSION, (s * 0.95, 0.0, 0), (s * WHEEL_X, WHEEL_R, FRONT_Z))
        p.box((s * 0.685, WHEEL_R, FRONT_Z), (0.05, 0.20, 0.11), "frame", 0.02)
        p.cyl((s * 0.715, WHEEL_R, FRONT_Z), 0.055, 0.05, "frame", "x")
        p.box((s * 0.735, WHEEL_R + 0.035, FRONT_Z + 0.125), (0.08, 0.14, 0.07), "rear", 0.02)   # Bremssattel
        p.build()

        i, o = sided(SHAFT_IN, s), sided(SHAFT_OUT, s)
        p = VanPart("Shaft" + side, SUSPENSION, (s * 0.20, 0.32, 0), i)
        p.rod(i, o, 0.018, "steel")
        d = (Vector(o) - Vector(i)).normalized()
        p.rod(Vector(i), Vector(i) + d * 0.09, 0.042, "ink")
        p.rod(Vector(o) - d * 0.11, Vector(o) - d * 0.03, 0.042, "ink")
        p.build()

        # Hinten: Blattfeder in zwei Hälften, Dämpfer aus Rohr und Stange
        seat = Vector(sided(LEAF_SEAT, s))
        for name, eye, reach in (("LeafFront", LEAF_FRONT, 1), ("LeafRear", LEAF_REAR, -1)):
            e = Vector(sided(eye, s))
            p = VanPart(name + side, SUSPENSION, (s * 0.10, 0.30, -0.35 * reach), e)
            for k, part in enumerate((1.0, 0.72, 0.45)):
                pts = []
                for q in range(9):
                    t = 1.0 - part + part * q / 8.0
                    c = e.lerp(seat, t)
                    pts.append((c.x, c.y - 0.05 * math.sin(t * math.pi * 0.5) * (1.0 - t) - 0.016 * k, c.z))
                ribbon(p, pts, 0.062, 0.013)
            p.cyl(e, 0.028, 0.075, "ink", "x")
            p.build()
        top, low = Vector(sided(SHOCK_TOP, s)), Vector(sided(SHOCK_LOW, s))
        up = (top - low).normalized()
        n = (top - low).length
        p = VanPart("ShockTube" + side, SUSPENSION, (s * 0.12, -0.02, 0.45), low)
        p.rod(low, low + up * n * 0.62, 0.032, "damper", seg=16)
        p.cyl(low, 0.022, 0.07, "ink", "x")
        p.build()
        p = VanPart("ShockRod" + side, SUSPENSION, (s * 0.12, 0.28, -0.25), top)
        p.rod(top, low + up * n * 0.30, 0.013, "steel")
        p.rod(top - up * 0.13, top - up * 0.02, 0.040, "ink", seg=16)
        p.cyl(top, 0.022, 0.07, "ink", "x")
        p.build()

    p = VanPart("AxleRear", SUSPENSION, (0, 0.0, 0), (0, WHEEL_R, REAR_Z))
    p.tube([(-0.72, WHEEL_R, REAR_Z), (-0.60, WHEEL_R, REAR_Z), (-0.42, WHEEL_R - 0.05, REAR_Z), (-0.2, WHEEL_R - 0.07, REAR_Z),
            (0.2, WHEEL_R - 0.07, REAR_Z), (0.42, WHEEL_R - 0.05, REAR_Z), (0.60, WHEEL_R, REAR_Z), (0.72, WHEEL_R, REAR_Z)],
           0.036, "frame", seg=12)
    for s in (-1, 1):
        p.box((s * LEAF_X, WHEEL_R + 0.005, REAR_Z), (0.09, 0.10, 0.12), "steel", 0.02)
    p.build()


# --- Räder ------------------------------------------------------------------------------------

def wheels():
    for front, z in ((True, FRONT_Z), (False, REAR_Z)):
        for s, side in ((-1, "L"), (1, "R")):
            tag = ("F" if front else "R") + side
            c = (s * WHEEL_X, WHEEL_R, z)
            p = VanPart("Disc" + tag, WHEELS, (s * 1.15, 0, 0), c)
            if front:
                p.cyl((s * 0.755, WHEEL_R, z), 0.155, 0.022, "steel", "x", seg=28, r=0.005)
                p.cyl((s * 0.78, WHEEL_R, z), 0.075, 0.06, "frame", "x")
            else:
                p.cyl((s * 0.77, WHEEL_R, z), 0.145, 0.10, "frame", "x", seg=28, r=0.02)
            p.build()
            p = VanPart("Wheel" + tag, WHEELS, (s * 1.60, 0, 0), c)
            h = 0.12
            tire = [(-h, 0.225), (-h - 0.006, 0.27), (-h + 0.004, 0.325), (-h + 0.03, 0.352), (-0.05, WHEEL_R), (0.05, WHEEL_R),
                    (h - 0.03, 0.352), (h - 0.004, 0.325), (h + 0.006, 0.27), (h, 0.225)]
            p.lathe([(x * s, r) for x, r in tire], "tire", c, 32)
            for x in (-0.04, 0.04):                                    # Profilrillen
                p.lathe([(x - 0.008, 0.352), (x - 0.008, WHEEL_R + 0.0015), (x + 0.008, WHEEL_R + 0.0015), (x + 0.008, 0.352)], "ink", c, 32)
            rim = [(-h + 0.01, 0.228), (h - 0.002, 0.236), (h + 0.004, 0.222), (h - 0.03, 0.205), (0.045, 0.19),
                   (0.055, 0.12), (0.085, 0.10), (0.085, 0.0)]
            p.lathe([(x * s, r) for x, r in rim], "trim", c, 32)
            p.lathe([(x * s, r) for x, r in ((0.08, 0.078), (0.108, 0.070), (0.122, 0.045), (0.126, 0.0))], "paint", c, 24)
            for k in range(8):
                a = k * math.tau / 8
                p.cyl((c[0] + s * 0.052, c[1] + 0.153 * math.cos(a), c[2] + 0.153 * math.sin(a)), 0.02, 0.012, "ink", "x", seg=10, r=0.0)
            p.build()


# --- Boden und Innenraum ----------------------------------------------------------------------

def arch_box(p, s, z, y1, x_in, x_out, mat="lining", rad=0.47, closed=True):
    """Radkasten: halbrunder Tunnel über dem Rad; vorn innen offen, dort arbeitet das Federbein."""
    pts = [(z + rad * math.cos(a), max(0.52, WHEEL_R + rad * math.sin(a))) for a in [math.pi * k / 16 for k in range(17)]]
    outer = [(z + (rad + 0.03) * math.cos(a), max(0.52, WHEEL_R + (rad + 0.03) * math.sin(a))) for a in [math.pi * k / 16 for k in range(17)]]
    pts = [q for q in pts if q[1] <= y1 + 1.0]
    x0, x1 = sorted((s * x_in, s * x_out))
    ring = outer + list(reversed(pts))
    p.merge(prism(ring, Z, Y, X, x0, x1), mat)
    if not closed:
        return
    x0, x1 = sorted((s * x_in, s * (x_in + 0.025)))
    p.merge(prism(outer, Z, Y, X, x0, x1), mat)


def floor():
    p = VanPart("Floor", FLOOR, (0, 1.35, 0))
    p.box((0, 0.555, 0.545), (1.84, 0.05, 3.39), "lining", 0.01)                # Bodenblech
    p.box((0, 0.585, -0.56), (1.78, 0.03, 1.10), "ink", 0.008)                # Gummimatte vorn
    n = 9
    for i in range(n):                                                         # Holzdielen im Laderaum
        w = 1.36 / n
        p.box((-0.68 + w * (i + 0.5), 0.588, 1.11), (w - 0.008, 0.026, 2.16), "wood", 0.006)
    for s in (-1, 1):
        p.box((s * 0.80, 0.588, 0.52), (0.22, 0.026, 0.98), "wood", 0.006)
        p.box((s * 0.80, 0.588, 2.09), (0.22, 0.026, 0.20), "wood", 0.006)
        arch_box(p, s, REAR_Z, 0.9, 0.70, 0.93)
        arch_box(p, s, FRONT_Z, 0.9, 0.72, 0.90, "dark", closed=False)
        for z in (0.35, 0.98, 2.05):                                          # Zurrösen
            p.tube([(s * 0.655 + 0.028 * math.cos(a), 0.606 + 0.028 * math.sin(a), z) for a in [math.pi * k / 8 for k in range(9)]], 0.006, "steel", seg=6)
    p.box((0, 0.82, -1.145), (1.24, 0.54, 0.03), "dark", 0.01)                 # Spritzwand
    p.box((0, 0.568, 2.225), (1.50, 0.06, 0.06), "steel", 0.015)                # Ladekante
    p.build()


SPEEDO = (-0.495, 1.215)       # Mitte des Tachos auf der Instrumententafel


def cabin():
    d = VanPart("Dashboard", CABIN, (0, 1.95, -0.55))
    d.box((0, 0.985, -1.26), (1.70, 0.24, 0.40), "dark", 0.07, seg=3)
    d.box((0, 1.095, -1.29), (1.44, 0.04, 0.28), "ink", 0.018)
    d.box((-0.42, 1.19, -1.17), (0.36, 0.17, 0.20), "ink", 0.05, seg=3)         # Tachohaube, schaut über die Nabe
    for x, marks in ((SPEEDO[0], 9), (SPEEDO[0] + 0.15, 5)):                    # Tacho und Tank
        d.cyl((x, SPEEDO[1], -1.068), 0.062, 0.012, "steel", "z", r=0.003, seg=32)
        d.cyl((x, SPEEDO[1], -1.063), 0.056, 0.012, "trim", "z", r=0.002, seg=32)
        for k in range(marks):
            a = math.radians(225 - 270 * k / (marks - 1))
            d.box((x + 0.044 * math.cos(a), SPEEDO[1] + 0.044 * math.sin(a), -1.057), (0.013, 0.005, 0.003),
                  "rear" if k == marks - 1 else "ink", 0.0, rot=(0, 0, a))
    d.rod((SPEEDO[0] + 0.15, SPEEDO[1], -1.054), (SPEEDO[0] + 0.176, SPEEDO[1] + 0.026, -1.054), 0.0035, "rear", seg=8, r=0.0)
    d.box((0.02, 1.02, -1.062), (0.26, 0.12, 0.02), "ink", 0.01)                # Radio
    d.box((0.02, 1.035, -1.050), (0.18, 0.035, 0.01), "led", 0.0)
    for x in (-0.07, 0.11):
        d.cyl((x, 0.985, -1.048), 0.014, 0.02, "steel", "z", seg=12, r=0.003)
    d.box((0.48, 0.98, -1.062), (0.46, 0.13, 0.02), "lining", 0.01)             # Handschuhfach
    d.box((0.48, 1.02, -1.048), (0.10, 0.018, 0.014), "steel", 0.005)
    for x in (-0.78, 0.78):
        d.cyl((x, 1.04, -1.060), 0.045, 0.014, "ink", "z", r=0.004)
    d.rod((-0.42, 1.21, -0.955), (-0.42, 1.03, -1.14), 0.035, "ink")            # Lenksäule
    d.tube([(0.10, 0.62, -0.92), (0.12, 0.76, -0.96), (0.12, 0.86, -0.92)], 0.012, "steel")   # Schalthebel
    d.merge(ball(0.032), "ink", Matrix.Translation((0.12, 0.88, -0.915)))
    for x, y in ((-0.54, 0.70), (-0.42, 0.70), (-0.30, 0.68)):                  # Pedale
        d.box((x, y, -1.08), (0.07, 0.10, 0.02), "steel", 0.008, rot=(-0.4, 0, 0))
    d.build()

    # Tachonadel: Ursprung auf der Achse, zeigt in Ruhe auf 0 (links unten)
    n = VanPart("SpeedNeedle", CABIN, (0, 1.95, -0.45), (*SPEEDO, -1.054))
    a = math.radians(225)
    n.rod((*SPEEDO, -1.054), (SPEEDO[0] + 0.043 * math.cos(a), SPEEDO[1] + 0.043 * math.sin(a), -1.054), 0.0035, "rear", seg=8, r=0.0)
    n.cyl((*SPEEDO, -1.052), 0.010, 0.010, "ink", "z", seg=16, r=0.002)
    n.build()

    # Lenkrad: Ursprung in der Nabe, lokale y-Achse = Lenksäule
    tilt = math.atan2(0.185, 0.18)
    hub = (-0.42, 1.225, -0.94)
    w = VanPart("SteeringWheel", CABIN, (0, 2.05, 0.05), hub, (math.pi * 0.5 - tilt, 0, 0))
    ring = [(0.17 * math.cos(a), 0, 0.17 * math.sin(a)) for a in [k * math.tau / 32 for k in range(33)]]
    bm_xf = Matrix.Translation(Vector(hub)) @ lib._rot((math.pi * 0.5 - tilt, 0, 0))
    w.tube([bm_xf @ Vector(q) for q in ring], 0.018, "ink", seg=10)
    for a in (0.0, math.pi, math.pi * 0.5):
        q = bm_xf @ Vector((0.16 * math.cos(a), 0, 0.16 * math.sin(a)))
        w.rod(bm_xf @ Vector((0, -0.015, 0)), q, 0.013, "ink")
    w.rod(bm_xf @ Vector((0, -0.05, 0)), bm_xf @ Vector((0, 0.012, 0)), 0.05, "paint", seg=20, r=0.012)
    w.build()

    for s, side in ((-1, "L"), (1, "R")):
        p = VanPart("Seat" + side, CABIN, (s * 0.25, 1.95, 0.10), (s * 0.42, FLOOR_Y, -0.38))
        p.box((s * 0.42, 0.635, -0.38), (0.34, 0.08, 0.40), "ink", 0.02)
        p.box((s * 0.42, 0.715, -0.40), (0.52, 0.13, 0.52), "seat", 0.055, seg=3)
        p.box((s * 0.42, 1.10, -0.09), (0.50, 0.74, 0.14), "seat", 0.06, rot=(0.14, 0, 0), seg=3)
        p.box((s * 0.42, 1.56, -0.02), (0.27, 0.17, 0.10), "seat", 0.045, rot=(0.14, 0, 0), seg=3)
        for x in (-0.07, 0.07):
            p.rod((s * 0.42 + x, 1.42, -0.045), (s * 0.42 + x, 1.52, -0.03), 0.009, "steel", seg=8, r=0.0)
        p.build()

    # Trennwand: unten zu, oben Gitter, damit man die Ladung im Blick hat
    b = VanPart("Bulkhead", CABIN, (0, 1.95, 0.75))
    b.box((0, 0.88, 0.09), (1.70, 0.56, 0.03), "lining", 0.012)
    b.box((0, 1.175, 0.09), (1.74, 0.04, 0.045), "steel", 0.015)
    b.box((0, 1.94, 0.09), (1.62, 0.04, 0.045), "steel", 0.015)
    for i in range(9):
        t = -1.0 + i * 0.25
        b.rod((t * 0.84, 1.17, 0.09), (t * 0.79, 1.94, 0.09), 0.010, "steel", seg=8, r=0.0)
    b.build()


# --- Karosserie und Anbauteile ----------------------------------------------------------------

def bodywork():
    skin = cut_panels()

    b = VanPart("Body", BODY, (0, 2.95, 0)).skin(skin["Body"])
    for z in (FRONT_Z, REAR_Z):
        for s in (-1, 1):                                                     # Radlaufkanten
            arc = []
            for k in range(25):
                a = math.radians(13) + math.radians(154) * k / 24
                y, zz = WHEEL_R + 0.460 * math.sin(a), z + 0.460 * math.cos(a)
                # Der Ausschnitt ist gerade geschnitten: nur die Breite kommt aus der Wölbung
                q = warp((HW, y, zz - warp((HW, y, zz)).z + zz))
                arc.append((s * (q.x - 0.004), y, zz))
            b.tube(arc, 0.024, "dark", seg=8)
    rail = [warp((HW, 1.055, z)) for z in (1.0, 1.4, 1.8, 2.12)]              # Laufschiene der Schiebetür
    b.tube([(q.x + 0.002, q.y, q.z) for q in rail], 0.016, "ink", seg=6, flat=0.6)
    q = warp((HW, 0.80, 0.55))                                                # Tankklappe links
    b.cyl((-q.x + 0.004, 0.80, 0.55), 0.088, 0.016, "dark", "x", r=0.004, seg=32)     # Fuge, Deckel, Griffmulde
    b.cyl((-q.x - 0.002, 0.80, 0.55), 0.080, 0.018, "paint", "x", r=0.006, seg=32)
    b.box((-q.x - 0.012, 0.80, 0.60), (0.008, 0.05, 0.018), "trim", 0.003)
    b.build()

    r = VanPart("Roof", PANELS, (0, 4.05, 0)).skin(skin["Roof"])
    for x in (-0.48, -0.24, 0.0, 0.24, 0.48):
        r.bead(x, -0.45, 2.05, 0.012, "trim")
    for s in (-1, 1):
        r.tube([(s * 0.70, 2.07, -0.10), (s * 0.70, 2.145, -0.04), (s * 0.70, 2.16, 0.10), (s * 0.70, 2.16, 1.90),
                (s * 0.70, 2.13, 2.05), (s * 0.70, 2.05, 2.12)], 0.02, "ink", seg=8)
        for z in (0.55, 1.25):
            r.rod((s * 0.70, 2.07, z), (s * 0.70, 2.16, z), 0.016, "ink", seg=8, r=0.0)
    r.build()

    for s, side in ((-1, "L"), (1, "R")):
        hinge = (s * DOOR_HINGE[0], DOOR_HINGE[1], DOOR_HINGE[2])
        d = VanPart("Door" + side, PANELS, (s * 1.25, 2.95, 0), hinge).skin(skin["Door" + side])
        x = s * (side_x(0.8, -0.5) - 0.075)
        d.box((x, 0.82, -0.56), (0.05, 0.48, 0.96), "seat", 0.02)               # Innenverkleidung
        d.box((x - s * 0.035, 0.96, -0.50), (0.07, 0.05, 0.50), "dark", 0.02)   # Armlehne
        d.box((x - s * 0.03, 1.05, -0.86), (0.03, 0.025, 0.12), "steel", 0.008)
        d.box((s * (side_x(0.93, -0.13) + 0.012), 0.935, -0.15), (0.03, 0.04, 0.17), "trim", 0.014)
        m = warp((HW, 1.22, -1.04))                                            # Spiegel
        d.rod((s * (m.x - 0.02), 1.20, m.z), (s * (m.x + 0.10), 1.24, m.z - 0.02), 0.014, "ink", seg=10)
        d.box((s * (m.x + 0.15), 1.30, m.z - 0.02), (0.17, 0.25, 0.09), "trim", 0.04, seg=3)
        d.box((s * (m.x + 0.15), 1.30, m.z + 0.026), (0.135, 0.205, 0.006), "steel", 0.0)
        d.build()
        VanPart("GlassDoor" + side, PANELS, (s * 0.35, 0, 0), hinge, parent="Door" + side).skin(skin["GlassDoor" + side]).build()

    c = (0.95, 1.2, 0.51)
    d = VanPart("SlideDoor", PANELS, (1.25, 2.95, 0.35), c).skin(skin["SlideDoor"])
    d.box((side_x(0.8, 0.5) - 0.07, 0.80, 0.51), (0.04, 0.42, 0.74), "seat", 0.02)
    d.box((side_x(0.93, 0.15) + 0.012, 0.935, 0.16), (0.03, 0.04, 0.17), "trim", 0.014)
    d.build()

    g = VanPart("Tailgate", PANELS, (0, 2.95, 1.35), GATE_HINGE).skin(skin["Tailgate"])
    g.box((0, 0.90, 2.265), (1.40, 0.50, 0.04), "seat", 0.018)
    g.box((0, 0.98, 2.372), (0.34, 0.05, 0.035), "trim", 0.014)                 # Griffleiste
    g.box((0, 0.76, 2.362), (0.54, 0.14, 0.02), "plate", 0.008)                 # Kennzeichen
    g.box((0, 1.875, 2.335), (0.30, 0.03, 0.03), "rear", 0.012)                 # dritte Bremsleuchte
    g.cyl((0.0, 1.20, 2.375), 0.022, 0.03, "ink", "z", seg=12, r=0.004)
    g.rod((0, 1.20, 2.39), (0.36, 1.30, 2.378), 0.008, "ink", seg=8, r=0.0)     # Wischer
    g.build()
    VanPart("GlassTailgate", PANELS, (0, 0, 0.40), GATE_HINGE, parent="Tailgate").skin(skin["GlassTailgate"]).build()

    h = VanPart("Hood", PANELS, (0, 3.55, -0.85), HOOD_HINGE).skin(skin["Hood"])
    for x in (-0.36, 0.36):
        h.bead(x, -2.18, -1.68, 0.014, "paint")
    h.build()

    w = VanPart("Windscreen", PANELS, (0, 3.35, -1.05)).skin(skin["Windscreen"])
    for x in (-0.50, 0.12):                                                    # Scheibenwischer
        w.rod((x, 1.135, -1.565), (x + 0.42, 1.245, -1.465), 0.009, "ink", seg=8, r=0.0)
    w.build()

    f = VanPart("Front", PANELS, (0, 2.95, -1.05))
    f.box((0, 0.72, -2.355), (0.86, 0.20, 0.05), "ink", 0.022, warped=True, cuts=8)
    for i in range(3):
        f.box((0, 0.665 + i * 0.055, -2.385), (0.78, 0.018, 0.016), "trim", 0.006, warped=True, cuts=8)
    for s in (-1, 1):
        q = warp((s * 0.68, 0.72, -2.35))
        f.cyl((q.x, 0.72, q.z), 0.135, 0.07, "trim", "z", seg=28, r=0.02)
        f.cyl((q.x, 0.72, q.z - 0.030), 0.108, 0.05, "light", "z", seg=28, r=0.02)
        q = warp((s * 0.865, 0.72, -2.33))
        f.box((q.x, 0.72, q.z - 0.004), (0.05, 0.17, 0.05), "blink", 0.02)
    f.build()

    l = VanPart("LightsRear", PANELS, (0, 2.95, 0.70))
    l.skin(skin["LightsRear"])
    for s in (-1, 1):
        q = warp((s * 0.93, 1.0, 2.33))
        l.box((q.x, 0.895, q.z + 0.012), (0.075, 0.07, 0.03), "plate", 0.012)
        l.box((q.x, 1.145, q.z + 0.012), (0.075, 0.07, 0.03), "blink", 0.012)
    l.build()

    for name, z, sign, off in (("BumperFront", -2.40, -1, (0, 2.05, -1.75)), ("BumperRear", 2.40, 1, (0, 2.05, 1.60))):
        p = VanPart(name, PANELS, off)
        p.box((0, 0.475, z), (1.98, 0.19, 0.16), "trim", 0.065, seg=3, warped=True, cuts=12)
        p.box((0, 0.475, z + sign * 0.078), (1.70, 0.05, 0.02), "dark", 0.009, warped=True, cuts=12)
        if sign < 0:
            for s in (-1, 1):
                q = warp((s * 0.60, 0.475, z - 0.08))
                p.cyl((q.x, 0.475, q.z), 0.052, 0.03, "light", "z", seg=20, r=0.01)
            p.box((0, 0.475, z - 0.092), (0.54, 0.13, 0.02), "plate", 0.008)
        p.build()


stage = lib.Stage("SWF_Van", "van.glb", "Van", LAYERS)
chassis()
suspension()
wheels()
floor()
cabin()
bodywork()
result = stage.finish()
print("VAN", {k: v for k, v in result.items() if k != "tris"})
