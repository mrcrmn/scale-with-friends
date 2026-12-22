"""Gerüst der Verkehrsautos: Maße und Handgriffe, die alle Typen teilen (Car), und das
Zusammenfassen zum Verkehrsmodell (finish, bake). Die Typen stehen in build_cars.py und
cars_special.py, Zubehör in car_extras.py.

Im Verkehrsmodell steht die Farbe nicht als Material, sondern in der UV-Koordinate: u = Platz der
Farbe (SLOTS), v = Zone (in Godot (Zone + 0,5) / 16): 0 nichts Besonderes, 1–6 Türen und Klappen,
die auch einmal eine fremde Farbe tragen (PANEL_ZONES), 8–15 Zubehör, das nicht jedes Auto hat.
"""

import math
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

import car_parts as car
import swf_lib as lib
from car_parts import BODY, CABIN, CHASSIS, FLOOR, PANELS, SUSPENSION, WHEELS, CarPart, Shell, scaled, shift, stamp
from swf_lib import MATS, X, Y


class Car:
    """Maße eines Fahrzeugs und die Handgriffe, die alle Typen teilen."""

    def __init__(self, **kw):
        self.wheel_h, self.engine_k, self.rear = 0.11, 0.85, "coil"
        self.extras = []                  # Namen des Zubehörs; ihre Reihenfolge steht auch in data/cars/*.tres
        self.__dict__.update(kw)

    def part(self, name, layer, explode, origin=(0, 0, 0), **kw):
        """Bauteil; der Explosionsweg ist für die Höhe des Vans angegeben und wächst mit dem Auto."""
        p = CarPart(name, layer, (explode[0], explode[1] * self.lift, explode[2]), origin, body=self.shell, **kw)
        p.zone = PANEL_ZONES.get(name, 0)
        return p

    def extra(self, name, explode, origin=(0, 0, 0)):
        """Zubehör, das nur manche Autos im Verkehr tragen (Taxischild, Gepäck …), höchstens acht."""
        p = self.part(name, PANELS, explode, origin)
        p.zone = EXTRA + len(self.extras)
        self.extras.append(name)
        return p

    # --- Fahrwerk

    def underbody(self, frame_x=0.36, frame_y=0.30, z0=None, z1=None, rungs=None, engine_z=None, engine_y=None, muffler=0.95, tail=(0.45, None), electric=False):
        s = self.shell
        z0 = s.z0 + 0.25 if z0 is None else z0
        z1 = s.z1 - 0.20 if z1 is None else z1
        self.axles = car.Axles(self.front_z, self.rear_z, self.wheel_x, self.wheel_r, self.strut)
        self.axles.coil = (10, 6)
        f = self.part("Frame", CHASSIS, (0, 0.55, 0))
        car.ladder(f, frame_x, frame_y, z0, z1, rungs or [(z0 + 0.04, 0.08), (self.front_z + 0.42, 0.07), (0.0, 0.07), (self.rear_z - 0.42, 0.07), (z1 - 0.04, 0.08)])
        car.strut_towers(f, self.axles)
        f.build()
        if electric:
            self.battery(frame_x, frame_y)
        else:
            self.engine(frame_y, engine_z, engine_y, muffler, tail)
        car.front_axle(self.axles)
        if self.rear == "leaf":
            car.leaf_axle(self.axles)
        else:
            car.coil_axle(self.axles, self.spring_top)
        car.wheels(self, self.rim)

    def battery(self, x, y):
        """Elektroantrieb: flache Batterie zwischen den Achsen und ein Motor je Achse."""
        b = self.part("Battery", CHASSIS, (0, 0.80, 0), (0, y, 0))
        z0, z1 = self.front_z + 0.52, self.rear_z - 0.52
        b.box((0, y + 0.01, (z0 + z1) * 0.5), (x * 2 + 0.34, 0.13, z1 - z0), "steel", 0.03)
        for i in range(6):
            b.box((0, y + 0.085, z0 + (z1 - z0) * (i + 0.5) / 6), (x * 2 + 0.22, 0.03, (z1 - z0) / 6 - 0.03), "led" if i % 3 == 1 else "engine", 0.01, seg=1)
        for z in (self.front_z + 0.02, self.rear_z - 0.02):
            b.cyl((0, y + 0.05, z), 0.13, 0.34, "engine", "x", seg=20, r=0.03)
            b.cyl((0, y + 0.05, z), 0.135, 0.05, "accent", "x", seg=20, r=0.0)
        b.build()

    def engine(self, frame_y, engine_z=None, engine_y=None, muffler=0.95, tail=(0.45, None)):
        """Motor, Auspuff und Tank."""
        s, zr = self.shell, self.rear_z
        ez = self.front_z - 0.08 if engine_z is None else engine_z
        ey = self.wheel_r + 0.26 if engine_y is None else engine_y
        e = self.part("Engine", CHASSIS, (0, 0.75, -1.35), (0, ey, ez))
        xf = shift(0, ey, ez) @ scaled(self.engine_k) @ shift(0, -0.68, 1.70)
        stamp(e, car.engine_block, xf)
        stamp(e, car.radiator, xf)
        e.build()
        x = self.part("Exhaust", CHASSIS, (0, 0.10, 1.05))
        y = self.wheel_r - 0.06
        tx, tz = tail[0], tail[1] or s.z1 + 0.02
        x.tube([(0.10, ey - 0.14, ez + 0.18), (0.13, y + 0.02, ez + 0.36), (0.16, y, ez + 0.6), (0.16, y, zr - muffler), (0.16, y + 0.03, zr - 0.42),
                (0.18, y + 0.10, zr - 0.10), (0.24, y + 0.06, zr + 0.26), (tx, y + 0.02, zr + 0.40), (tx, y + 0.02, tz)], 0.025, "steel")
        x.box((0.16, y, zr - muffler - 0.05), (0.22, 0.11, 0.40), "steel", 0.05, seg=3)
        x.rod((tx, y + 0.02, tz - 0.12), (tx, y + 0.02, tz + 0.03), 0.034, "chrome", seg=16)
        x.build()
        t = self.part("Tank", CHASSIS, (-1.15, 0.35, 0))
        t.box((-0.14, frame_y - 0.02, zr - 0.72), (0.36, 0.15, 0.50), "ink", 0.05, seg=3)
        for dz in (-0.14, 0.14):
            t.box((-0.14, frame_y - 0.02, zr - 0.72 + dz), (0.375, 0.165, 0.04), "steel", 0.05, seg=3)
        t.build()

    def floor(self, z0, z1, mat="ink", low=0.20):
        """Bodenblech mit Matte und Radkästen. z0/z1: Spritzwand und Heck."""
        s = self.shell
        y = self.floor_y
        w = s.hw - 0.09
        p = self.part("Floor", FLOOR, (0, 1.35, 0))
        p.box((0, y - 0.045, (z0 + z1) * 0.5), (w * 2, 0.05, z1 - z0), "lining", 0.01)
        p.box((0, y - 0.013, (z0 + z1) * 0.5 - 0.1), (w * 2 - 0.10, 0.025, z1 - z0 - 0.4), mat, 0.008)
        for sd in (-1, 1):
            car.arch_box(p, sd, self.rear_z, self.wheel_x - self.wheel_h - 0.05, self.tunnel(self.rear_z), self.wheel_r, rad=self.arch_r + 0.01, low=y - 0.05)
            car.arch_box(p, sd, self.front_z, self.wheel_x - self.wheel_h - 0.02, self.tunnel(self.front_z), self.wheel_r, "dark", rad=self.arch_r + 0.01, closed=False, low=low)
        p.box((0, (y + self.cowl) * 0.5 - 0.02, z0 + 0.015), (w * 2 - 0.12, self.cowl - y - 0.04, 0.03), "dark", 0.01)   # Spritzwand
        return p

    def tunnel(self, z):
        """Außenkante des Radkastens: bleibt überall hinter dem Blech, auch wo der Bug schmaler wird."""
        s = self.shell
        return min(s.side_x(self.wheel_r + dy, z + dz * self.arch_r) for dy, dz in ((0.05, -1.05), (0.05, 1.05), (self.arch_r, 0.0))) - car.SKIN - 0.012

    def cockpit(self, dash_z, wheel_x=-0.38, wide=None):
        """Instrumente, Lenkrad und Pedale; dash_z = Mitte der Instrumententafel, wide = ihre halbe Breite."""
        k = (wide or self.shell.hw - 0.12) / 0.86
        xf = shift(0, self.cowl - 0.02 - 1.115, dash_z + 1.26) @ scaled(k, 1.0, 1.0)
        d = self.part("Dashboard", CABIN, (0, 1.95, -0.45))
        stamp(d, car.dash_top, xf)
        dx = wheel_x + 0.42
        gx = shift(dx, self.cowl - 0.02 - 1.115, dash_z + 1.26)
        stamp(d, car.gauges, gx)
        stamp(d, car.pedals, shift(dx, self.floor_y - 0.60, dash_z + 1.26))
        d.build()
        car.speed_needle((0, 1.95 * self.lift, -0.35), gx)
        self.hub = gx @ Vector((-0.42, 1.225, -0.94))
        car.steering_wheel(self.hub, (0, 2.05 * self.lift, 0.05), boss="accent")

    def seat(self, name, x, z, y=None, mat="seat", w=0.50, back=0.66, explode=(0.25, 1.95, 0.10)):
        y = self.floor_y if y is None else y
        sgn = 0 if abs(x) < 0.01 else math.copysign(1, x)
        p = self.part(name, CABIN, (sgn * explode[0], explode[1], explode[2]), (x, y, z))
        car.seat(p, x, y, z, w, mat, back)
        p.build()

    def bench(self, name, z, w, y=None, mat="seat", back=0.62, rest=True, explode=(0, 1.95, 0.35)):
        """Rückbank über die Wagenbreite."""
        y = self.floor_y if y is None else y
        p = self.part(name, CABIN, explode, (0, y, z))
        p.box((0, y + 0.10, z - 0.02), (w, 0.20, 0.50), mat, 0.06, seg=3)
        p.box((0, y + 0.18 + back * 0.5, z + 0.29), (w, back, 0.14), mat, 0.06, rot=(0.18, 0, 0), seg=3)
        if rest:
            for sd in (-1, 1):
                p.box((sd * w * 0.27, y + 0.26 + back, z + 0.375), (0.26, 0.14, 0.09), mat, 0.04, rot=(0.18, 0, 0), seg=3)
        p.build()

    # --- Karosserie

    def body(self, skin, lip=0.022):
        b = self.part("Body", BODY, (0, 2.95, 0)).skin(skin["Body"])
        for z in (self.front_z, self.rear_z):
            for sd in (-1, 1):
                car.arch_lip(b, self.shell.warp, self.shell.hw, z, self.wheel_r, self.arch_r + 0.004, sd, lip)
        return b

    def door(self, name, sd, skin, hinge, y, z0, z1, handle, open_=1.05, mirror=None, strip=None, trim=0.40, explode=(1.25, 2.95, 0)):
        """Tür mit Verkleidung, Armlehne, Griff und Scheibe. y: Mitte der Verkleidung, trim: ihre Höhe,
        handle: (z, y), strip: Zierleiste (y, Höhe, Material)."""
        s = self.shell
        at = (sd * s.side_x(hinge[1], hinge[0]), hinge[1], hinge[0])
        d = self.part(name, PANELS, (sd * explode[0], explode[1], explode[2]), at, opens=(Y, sd * open_)).skin(skin[name])
        x = sd * (s.side_x(y, (z0 + z1) * 0.5) - 0.072)
        w = z1 - z0
        d.box((x, y, (z0 + z1) * 0.5), (0.05, trim, w), "seat", 0.02)
        d.box((x - sd * 0.035, y + trim * 0.33, z0 + w * 0.56), (0.07, 0.05, w * 0.55), "dark", 0.02)
        d.box((x - sd * 0.03, y + trim * 0.45, z0 + w * 0.2), (0.03, 0.025, 0.10), "steel", 0.008)
        s.pad(d, "right" if sd > 0 else "left", handle, (0.16, 0.034), self.handle_mat, d=0.030, sink=0.0, r=0.013)
        if mirror:
            m = s.at("right", *mirror)[0]
            car.mirror(d, sd, m)
        if strip:
            s.pad(d, "right" if sd > 0 else "left", ((z0 + z1) * 0.5, strip[0]), (w - 0.01, strip[1]), strip[2], d=0.016, r=0.008, cuts=(4, 1), seg=1)
        d.build()
        if "Glass" + name in skin:
            CarPart("Glass" + name, PANELS, (sd * 0.35, 0, 0), at, parent=name).skin(skin["Glass" + name]).build()

    handle_mat = "chrome"

    def screen(self, name, skin, explode, wipers=()):
        w = self.part(name, PANELS, explode).skin(skin[name])
        for a, b in wipers:
            car.wiper(w, a, b)
        w.build()

    def windscreen(self, skin, a, spread=(-0.42, 0.10), reach=0.36, explode=(0, 3.35, -0.95)):
        """Frontscheibe mit zwei Wischern; a = Fuß der Scheibe (z, y)."""
        s = self.shell
        rows = []
        for x in spread:
            p0 = s.at("top", x, a[0] - 0.02)[0] + Vector((0, 0.012, 0))
            p1 = s.at("top", x + reach, a[0] + 0.07)[0] + Vector((0, 0.014, 0))
            rows.append((p0, p1))
        self.screen("Windscreen", skin, explode, rows)

    def steep_screen(self, skin, spread, y, reach, explode):
        """Steile Frontscheibe (Transporter, Bus): Wischer liegen von vorn auf. y: Höhe unten und oben."""
        s = self.shell
        lift = Vector((0, 0, -0.016))
        self.screen("Windscreen", skin, explode, [(s.at("front", x, y[0])[0] + lift, s.at("front", x + reach, y[1])[0] + lift) for x in spread])

    def bumper(self, name, y, h, d, mat="trim", reach=0.35, front=True, strip="dark", explode=None):
        """Stoßstange; endet vor dem Radausschnitt."""
        s = self.shell
        free = self.front_z - self.arch_r - s.z0 if front else s.z1 - self.rear_z - self.arch_r
        reach = min(reach, free - 0.03)
        p = self.part(name, PANELS, explode or ((0, 2.05, -1.55) if front else (0, 2.05, 1.45)))
        s.belt_strip(p, y, h, mat, d, 0.04, h * 0.42, front, reach)
        if strip:
            s.belt_strip(p, y, h * 0.24, strip, d + 0.008, -d + 0.03, 0.006, front, reach * 0.55)
        return p

    def plate(self, p, side, y, d, w=0.46, x=0.0):
        """Kennzeichen auf Stoßstange, Haube oder Klappe; d = Abstand zur Haut."""
        s = self.shell
        hit, out = s.at(side, x, y)
        p.box(hit + out * d, (w, 0.115, 0.02), "plate", 0.008)


def finish(c, name, doors=()):
    """Einzelteile und Verkehrsmodell exportieren. doors: Türen, die sich im Verkehr bewegen („Door“)."""
    result = c.stage.finish()
    print("CAR", name, {k: v for k, v in result.items() if k != "tris"})
    bake(name, c.extras, doors)


# --- Verkehrsmodell --------------------------------------------------------------------------------

ZONE = 1024                   # Materialnummer im Rohnetz = Platz in MATS + ZONE × Zone
EXTRA = 8                     # erste Zone für Zubehör
PANEL_ZONES = {"DoorL": 1, "DoorR": 2, "Hood": 3, "Flap": 3, "Tailgate": 4, "Trunk": 4, "BedGate": 4, "DoorRearL": 5, "DoorRearR": 6}
FAR_MAX = 2800                # Dreiecke des Fernmodells

# Plätze der Materialien im Verkehrsmodell (u-Koordinate); dieselbe Liste steht in vehicles/cars/car_paint.gd
SLOTS = ["paint", "paint2", "rim", "accent", "light", "rear", "blink", "sign", "trim", "dark", "ink", "tire", "steel", "chrome",
         "frame", "engine", "lining", "seat", "bench", "wood", "led", "plate", "card", "tape", "glass", "car_orange", "damper", "cream",
         "car_beacon", "grass", "car_cloth", "white"]


def world_mesh(part):
    """Netz eines Bauteils in Fahrzeugkoordinaten mit Materialnummern aus MATS."""
    ob = part.object
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.transform(bm, matrix=lib.B2G @ ob.matrix_world, verts=bm.verts)
    names = [MATS.index(m.name.removeprefix("swf_").split(".")[0]) for m in ob.data.materials]
    for f in bm.faces:
        f.material_index = names[f.material_index] + ZONE * part.zone
    return bm


def join(meshes):
    out = bmesh.new()
    for bm in meshes:
        me = bpy.data.meshes.new("tmp")
        bm.to_mesh(me)
        bm.free()
        out.from_mesh(me)
        bpy.data.meshes.remove(me)
    return out


def sphere(n, low):
    """n Richtungen gleichmäßig verteilt, von senkrecht oben bis y = low."""
    out = []
    for i in range(n):
        y = 1.0 - (i + 0.5) / n * (1.0 - low)
        r = math.sqrt(max(0.0, 1.0 - y * y))
        a = i * math.pi * (3.0 - math.sqrt(5.0))
        out.append(Vector((r * math.cos(a), y, r * math.sin(a))))
    return out


def outside(bm, rays, clear=True):
    """Nur behalten, was man von außen sehen kann; clear: auch durch die Scheiben."""
    solid = bm.copy()
    glass = MATS.index("glass") if clear else -1
    bmesh.ops.delete(solid, geom=[f for f in solid.faces if f.material_index == glass or f.material_index >= ZONE * EXTRA], context="FACES")
    tree = BVHTree.FromBMesh(solid)
    solid.free()
    # Große Vielecke (Seitenwand um den Radlauf) sind nicht konvex: erst Dreiecke, dann viele Proben
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])

    def seen(f):
        mid = f.calc_center_median()
        spots = [mid] + [mid.lerp(v.co, 0.75) for v in f.verts]
        if f.calc_area() > 0.004:
            spots += [mid.lerp(v.co, k) for v in f.verts for k in (0.4, 0.93)]
            spots += [mid.lerp((e.verts[0].co + e.verts[1].co) * 0.5, 0.85) for e in f.edges]
        for d in rays:
            if d.dot(f.normal) > 0.06 and any(tree.ray_cast(q + f.normal * 0.003, d)[0] is None for q in spots):
                return True
        return False
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not seen(f)], context="FACES")
    return bm


def coarse(bm, ratio):
    """Grobe Fassung eines Bauteils für die Ferne."""
    ob = lib.to_object(bm, None, "grob")
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.to_mesh(ob.data)
    bm.free()
    ob.modifiers.new("Grob", "DECIMATE").ratio = ratio
    bpy.context.view_layer.update()
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    out = bmesh.new()
    out.from_mesh(ev.to_mesh())
    ev.to_mesh_clear()
    lib.drop(ob)
    return out


def slotted(label, bm, angle, dense):
    """Ein Netz mit einem Material: die u-Koordinate nennt den Platz der Farbe, v die Zone (glTF dreht v um)."""
    uv = bm.loops.layers.uv.verify()
    glass, one = MATS.index("glass"), MATS.index("car")
    for f in bm.faces:
        zone, k = divmod(f.material_index, ZONE)
        at = ((SLOTS.index(MATS[k]) + 0.5) / 32.0, 1.0 - (zone + 0.5) / 16.0)
        for loop in f.loops:
            loop[uv].uv = at
        f.material_index = glass if k == glass and not dense else one
    p = lib.Part(label)
    p.bm.free()
    p.bm = bm
    return p.build(angle)


def triangles(bm):
    return sum(len(f.verts) - 2 for f in bm.faces)


def bake(name, extras, doors=()):
    """Verkehrsmodell aus den Bauteilen: „Near“ ohne Räder, „Far“ mit groben Rädern in einem Stück,
    „Door“ mit den beweglichen Türen (samt ihren Scheiben) in Fahrzeugkoordinaten."""
    if bpy.context.window:
        bpy.context.window.scene = lib.STAGE.scene     # nur dort wirken Modifikatoren
    parts = list(lib.PARTS.values())
    loose = [p for p in parts if p.name in doors or getattr(p, "parent", None) in doors]
    near = outside(join([world_mesh(p) for p in parts if p not in loose and (p.layer not in (CHASSIS, SUSPENSION, WHEELS) or p.name == "Exhaust")]), sphere(90, -0.28))
    least, small = 0.075, 40
    while True:
        far = []
        for p in parts:
            if p.layer in (BODY, PANELS) or p.name.startswith("Wheel") or p.name in FAR_ALSO:
                bm = world_mesh(p)
                far.append(coarse(bm, max(least, min(1.0, small / triangles(bm)))))
        far = outside(join(far), sphere(40, -0.1), False)
        if triangles(far) <= FAR_MAX:
            break
        least, small = least * 0.88, small * 0.92
    stage = lib.Stage("SWF_%sLod" % name.capitalize(), "cars/%s_lod.glb" % name, name.capitalize() + "Lod")
    slotted("Near", near, 32.0, False)["accessories"] = ",".join(extras)
    slotted("Far", far, 40.0, True)
    if loose:
        slotted("Door", join([world_mesh(p) for p in loose]), 32.0, False)
    lod(stage, name)


FAR_ALSO = ("BedFloor", "BoxFloor")


def lod(stage, name):
    argv, sys.argv = sys.argv, [a for a in sys.argv if a != "--preview"]
    result = stage.finish()
    sys.argv = argv
    print("LOD", name, result["tris"], result["size"])


def rims():
    """Alle Felgenarten als Einzelnetze: Radius 1, halbe Breite 1, Außenseite nach +x."""
    stage = lib.Stage("SWF_Wheels", "cars/wheels.glb", "Wheels")
    for style, build in car.RIMS.items():
        q = lib.Part("tmp")
        build(q)
        bmesh.ops.transform(q.bm, matrix=Matrix.Diagonal(Vector((1 / 0.12, 1 / 0.36, 1 / 0.36, 1.0))), verts=q.bm.verts)
        slotted(style, q.bm, 32.0, False)
    lod(stage, "wheels")


# --- Handgriffe für einzelne Typen ------------------------------------------------------------------

def rows(p, s, side, x, ys, size, mat, d, r=0.006):
    """Waagerechte Lamellen auf der Haut."""
    for y in ys:
        s.pad(p, side, (x, y), size, mat, d=d, r=r, cuts=(4, 1), seg=1)


def bed_shell(hw, z0, z1, y0, y1, **kw):
    """Wanne der Ladefläche als eigene Außenhaut."""
    return Shell(hw, [(z0, y0), (z0, y1), (z1, y1), (z1, y0)], [0, 0.03, 0.04, 0], belt=y1 + 0.2, tumble=0, shoulder=0, nose=0, tail=0.02,
                 bow=(0, 0.04), crown=0, rim=0.04, **kw)
