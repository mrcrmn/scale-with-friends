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
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import car_parts as car

importlib.reload(car)
from car_parts import BODY, CABIN, CHASSIS, FLOOR, GAP, LAYERS, PANELS, SKIN, SUSPENSION, WHEELS, seal, take, window
from swf_lib import (MATS, X, Y, Z, cut, drop, fill, inset, mirror, prism, rounded, slice_at,
                     smooth, soften, to_object, vol_back, vol_side, vol_top)

# --- Maße (müssen zu vehicles/van/van_body.gd passen) ---------------------------------------
HW = 0.98                     # halbe Breite
WHEEL_R = 0.36
WHEEL_X = 0.84
FRONT_Z = -1.62
REAR_Z = 1.50
FLOOR_Y = 0.60                # Oberkante Ladeboden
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


class VanPart(car.CarPart):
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


def cut_panels():
    """Schneidet die Karosserie in Bleche. Liefert {Name: [Objekte]}."""
    skin = shell(0.0, "paint")
    cut(skin, shell(SKIN, "lining"), "DIFFERENCE")
    inner = shell(SKIN + 0.001, "ink")
    cut(inner, shell(SKIN + 0.014, "ink"), "DIFFERENCE")
    for z in (FRONT_Z, REAR_Z):
        for s in (-1, 1):
            car.cut_arch(skin, z, WHEEL_R, 0.455, s)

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
    car.engine_block(e)
    car.radiator(e)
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
AXLES = car.Axles(FRONT_Z, REAR_Z, WHEEL_X, WHEEL_R)
AXLES.arm_in, AXLES.arm_out = (0.40, 0.31, FRONT_Z), (0.70, 0.28, FRONT_Z)
AXLES.strut_top, AXLES.strut_low = (0.60, 0.94, FRONT_Z + 0.02), (0.635, 0.33, FRONT_Z)
AXLES.strut_seat = 0.30       # Federteller über dem unteren Lager
AXLES.shaft_in, AXLES.shaft_out = (0.27, 0.44, FRONT_Z + 0.02), (0.74, WHEEL_R, FRONT_Z)
AXLES.leaf_x = 0.52
AXLES.leaf_front, AXLES.leaf_rear, AXLES.leaf_seat = (0.52, 0.44, 0.92), (0.52, 0.45, 2.10), (0.52, 0.415, REAR_Z)
AXLES.shock_top, AXLES.shock_low = (0.30, 0.50, 1.04), (0.36, 0.33, REAR_Z - 0.04)


def suspension():
    car.front_axle(AXLES)
    car.leaf_axle(AXLES)


# --- Räder ------------------------------------------------------------------------------------

def wheels():
    for front, z in ((True, FRONT_Z), (False, REAR_Z)):
        for s, side in ((-1, "L"), (1, "R")):
            tag = ("F" if front else "R") + side
            c = (s * WHEEL_X, WHEEL_R, z)
            p = VanPart("Disc" + tag, WHEELS, (s * 1.15, 0, 0), c)
            car.brake(p, c, s, front)
            p.build()
            p = VanPart("Wheel" + tag, WHEELS, (s * 1.60, 0, 0), c)
            car.tire(p, c, s, WHEEL_R, 0.12)
            car.steel_rim(p, c, s, 0.12)
            p.build()


# --- Boden und Innenraum ----------------------------------------------------------------------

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
        car.arch_box(p, s, REAR_Z, 0.70, 0.93, WHEEL_R)
        car.arch_box(p, s, FRONT_Z, 0.72, 0.90, WHEEL_R, "dark", closed=False)
        for z in (0.35, 0.98, 2.05):                                          # Zurrösen
            p.tube([(s * 0.655 + 0.028 * math.cos(a), 0.606 + 0.028 * math.sin(a), z) for a in [math.pi * k / 8 for k in range(9)]], 0.006, "steel", seg=6)
    p.box((0, 0.82, -1.145), (1.24, 0.54, 0.03), "dark", 0.01)                 # Spritzwand
    p.box((0, 0.568, 2.225), (1.50, 0.06, 0.06), "steel", 0.015)                # Ladekante
    p.build()


def cabin():
    d = VanPart("Dashboard", CABIN, (0, 1.95, -0.55))
    car.dash_top(d)
    car.gauges(d)
    car.pedals(d)
    d.build()
    car.speed_needle((0, 1.95, -0.45))
    car.steering_wheel((-0.42, 1.225, -0.94), (0, 2.05, 0.05))

    for s, side in ((-1, "L"), (1, "R")):
        p = VanPart("Seat" + side, CABIN, (s * 0.25, 1.95, 0.10), (s * 0.42, FLOOR_Y, -0.38))
        car.seat(p, s * 0.42, FLOOR_Y, -0.38)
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
            car.arch_lip(b, warp, HW, z, WHEEL_R, 0.460, s)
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
        car.mirror(d, s, m)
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
    w.build()
    for name, x in (("WiperL", -0.50), ("WiperR", 0.12)):                      # Scheibenwischer, Ursprung in der Achse; Länge auch in windscreen.gdshader
        w = VanPart(name, PANELS, (0, 3.35, -1.05), (x, 1.135, -1.565))
        car.wiper(w, (x, 1.135, -1.565), (x + 0.60, 1.292, -1.422))
        w.build()

    f = VanPart("Front", PANELS, (0, 2.95, -1.05))
    f.box((0, 0.72, -2.355), (0.86, 0.20, 0.05), "ink", 0.022, warped=True, cuts=8)
    for i in range(3):
        f.box((0, 0.665 + i * 0.055, -2.385), (0.78, 0.018, 0.016), "trim", 0.006, warped=True, cuts=8)
    for s in (-1, 1):
        q = warp((s * 0.68, 0.72, -2.35))
        car.round_light(f, q.x, 0.72, q.z)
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
