"""Sechs weitere Verkehrsautos: Kombi, Camper mit Hubdach, Heckflossen-Coupé, Robotaxi, Müllwagen und
Abschleppwagen. Bausteine und Konventionen wie in build_cars.py, das diese Typen mitbaut.
"""

import math

import bmesh
from mathutils import Matrix, Vector

import car_extras as ex
import car_parts as car
import swf_lib as lib
from car_kit import Car, finish, rows
from car_parts import (BODY, CABIN, CHASSIS, FLOOR, LAYERS, PANELS, CarPart, Shell, back_cut, pane_cut, rect, scaled, shift, side_cut,
                       stamp, top_cut)
from swf_lib import MATS, X, Y, Z, prism, rounded

SIDES = ((-1, "L"), (1, "R"))


def flank(sd):
    return "left" if sd < 0 else "right"


def repaint(parts, a, b):
    """Material a in den zugeschnittenen Blechen durch b ersetzen."""
    a, b = MATS.index(a), MATS.index(b)
    for obs in parts.values():
        for ob in obs:
            for q in ob.data.polygons:
                q.material_index = b if q.material_index == a else q.material_index


# --- 8. Kombi --------------------------------------------------------------------------------------

def wagon():
    """Familienkombi: lang und kantig, steiles Heck, Chromreling, Kindersitz. Zubehör: Dachbox, Fahrräder, Hund, Kupplung."""
    screen_a, screen_b = (-0.98, 0.97), (-0.50, 1.50)
    back_a, back_b = (2.27, 1.02), (2.05, 1.50)
    s = Shell(0.91, [(-2.26, 0.30), (-2.36, 0.52), (-2.33, 0.86), screen_a, screen_b, (0.10, 1.585), (1.95, 1.565), back_a, (2.36, 0.62), (2.27, 0.30)],
              [0, 0.11, 0.09, 0.12, 0.24, 1.0, 0.20, 0.10, 0.12, 0], belt=0.96, sill=0.39, tumble=0.125, shoulder=0.026, nose=0.045, tail=0.045,
              bow=(0.09, 0.07), bow_from=(-1.1, 1.7), flare=0.024, wheels=(-1.42, 1.38), wheel_r=0.335, decks=((-2.4, -1.0, 0.92),), rim=0.095, step=0.21, lines=(0.74,))
    c = Car(shell=s, wheel_r=0.335, wheel_x=0.765, wheel_h=0.105, front_z=-1.42, rear_z=1.38, arch_r=0.405, floor_y=0.34, cowl=0.93,
            strut=0.42, spring_top=0.60, rim="spoke", lift=0.88)
    c.stage = lib.Stage("SWF_Wagon", "cars/wagon.glb", "Wagon", LAYERS)

    c.underbody(frame_y=0.28, tail=(0.50, None))
    f = c.floor(-0.92, 2.20)
    f.box((0, 0.545, 1.72), (1.14, 0.03, 0.92), "lining", 0.01)                                             # Ladeboden
    f.build()
    c.cockpit(-0.72, -0.39)
    c.seat("SeatL", -0.39, 0.09)
    c.seat("SeatR", 0.39, 0.09)
    c.bench("SeatRear", 0.90, 1.34, back=0.50)
    k = c.part("ChildSeat", CABIN, (0.3, 2.3, 0.35), (0.40, 0.55, 0.90))
    k.box((0.40, 0.60, 0.86), (0.36, 0.12, 0.38), "accent", 0.05, seg=3)
    k.box((0.40, 0.84, 1.05), (0.36, 0.50, 0.11), "accent", 0.05, rot=(0.18, 0, 0), seg=3)
    for sd in (-1, 1):
        k.box((0.40 + sd * 0.17, 0.84, 0.98), (0.06, 0.34, 0.20), "ink", 0.028, rot=(0.18, 0, 0), seg=2)
    k.build()

    front = [(-0.72, 0.39), (-0.72, 0.99), (-0.42, 1.43), (0.265, 1.455), (0.265, 0.39)]
    rear = [(0.285, 0.39), (0.285, 1.455), (1.13, 1.45), (1.13, 0.80), (0.95, 0.52), (0.93, 0.39)]
    glass_f = [(-0.635, 1.01), (-0.375, 1.385), (0.205, 1.40), (0.205, 1.01)]
    glass_r = [(0.35, 1.01), (0.35, 1.40), (1.07, 1.395), (1.07, 1.01)]
    glass_s = [(1.21, 1.01), (1.21, 1.395), (1.86, 1.39), (2.03, 1.01)]
    panels = [("Hood", top_cut([(-0.70, -3), (0.70, -3), (0.70, -1.05), (-0.70, -1.05)], 0.80, 1.6, 0.07)),
              ("Tailgate", back_cut([(-0.72, 0.56), (0.72, 0.56), (0.66, 1.475), (-0.66, 1.475)], 1.75, 2.8, 0.08))]
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.76, 0.67, (0.06, 0.08), 0.09)),
               ("GlassTailgate", "Tailgate", pane_cut(back_a, back_b, 0.61, 0.56, (0.05, 0.08), 0.07))]
    for sd, side in SIDES:
        panels += [("Door" + side, side_cut(front, sd, 0.07)), ("DoorRear" + side, side_cut(rear, sd, 0.07))]
        windows += [("GlassDoor" + side, "Door" + side, side_cut(glass_f, sd, 0.05)), ("GlassDoorRear" + side, "DoorRear" + side, side_cut(glass_r, sd, 0.05)),
                    ("GlassSide" + side, "Body", side_cut(glass_s, sd, 0.06))]
    skin = s.carve((c.front_z, c.rear_z), panels, windows, arch_r=c.arch_r)
    b = c.body(skin)
    s.pad(b, "right", (1.96, 0.80), (0.14, 0.13), "paint", d=0.012, r=0.03, cuts=(2, 2))                   # Tankklappe
    for sd in (-1, 1):
        s.pad(b, flank(sd), (-0.875, 0.665), (0.21, 0.060), "dark", d=0.018, r=0.012, seg=1)
        s.pad(b, flank(sd), (2.02, 0.665), (0.42, 0.060), "dark", d=0.018, r=0.012, cuts=(2, 1), seg=1)
    b.build()
    for sd, side in SIDES:
        strip = (0.665, 0.060, "dark")
        c.door("Door" + side, sd, skin, (-0.70, 0.80), 0.66, -0.62, 0.22, (0.13, 0.865), mirror=(-0.53, 1.01), strip=strip)
        c.door("DoorRear" + side, sd, skin, (0.30, 0.80), 0.66, 0.34, 0.92, (1.01, 0.865), strip=strip, explode=(1.25, 2.95, 0.45))
        c.screen("GlassSide" + side, skin, (sd * 1.0, 2.95, 0.4))
    c.windscreen(skin, screen_a, (-0.48, 0.08), 0.38)

    h = c.part("Hood", PANELS, (0, 3.45, -0.95), (0, 0.96, -1.06), opens=(X, 0.9)).skin(skin["Hood"])
    for sd in (-1, 1):
        h.bead(sd * 0.44, -2.20, -1.16, 0.010, "paint", steps=8)
    s.pad(h, "top", (0, -1.17), (0.52, 0.055), "ink", d=0.008, r=0.012, cuts=(4, 1), seg=1)                # Lufteinlass vor der Scheibe
    h.build()
    g = c.part("Tailgate", PANELS, (0, 2.95, 1.20), (0, 1.50, 2.03), opens=(X, -1.35)).skin(skin["Tailgate"])
    s.pad(g, "rear", (0, 0.905), (0.62, 0.035), "chrome", d=0.024, r=0.012, cuts=(4, 1))
    c.plate(g, "rear", 0.80, 0.012)
    s.pad(g, "rear", (0, 1.445), (0.30, 0.022), "rear", d=0.018, r=0.008, cuts=(2, 1))
    hit = s.at("rear", 0.0, 1.035)[0]
    g.cyl(hit + Vector((0, 0, 0.012)), 0.020, 0.03, "ink", "z", seg=12, r=0.004)
    g.rod(hit + Vector((0, 0, 0.026)), s.at("rear", -0.36, 1.12)[0] + Vector((0, 0, 0.022)), 0.008, "ink", seg=8, r=0.0)
    g.build()
    CarPart("GlassTailgate", PANELS, (0, 0, 0.35), (0, 1.50, 2.03), parent="Tailgate").skin(skin["GlassTailgate"]).build()

    f = c.part("Front", PANELS, (0, 2.95, -1.0))
    s.pad(f, "front", (0, 0.685), (1.64, 0.215), "ink", d=0.012, r=0.03, cuts=(10, 1))
    rows(f, s, "front", 0, (0.615, 0.650, 0.685, 0.720, 0.755), (0.92, 0.012), "chrome", 0.024, 0.004)
    s.pad(f, "front", (0, 0.685), (0.12, 0.075), "accent", d=0.034, r=0.018)
    for sd in (-1, 1):
        s.pad(f, "front", (sd * 0.635, 0.690), (0.30, 0.165), "chrome", d=0.024, r=0.028, cuts=(3, 1))
        s.pad(f, "front", (sd * 0.635, 0.690), (0.26, 0.128), "light", d=0.042, r=0.024, cuts=(3, 1))
        s.pad(f, "front", (sd * 0.838, 0.690), (0.075, 0.165), "blink", d=0.030, r=0.018)
    f.build()
    l = c.part("LightsRear", PANELS, (0, 2.95, 1.0))
    for sd in (-1, 1):
        s.pad(l, "rear", (sd * 0.772, 0.86), (0.098, 0.44), "ink", d=0.010, r=0.026)
        s.pad(l, "rear", (sd * 0.772, 0.965), (0.078, 0.180), "rear", d=0.030, r=0.022)
        s.pad(l, "rear", (sd * 0.772, 0.815), (0.078, 0.080), "blink", d=0.030, r=0.018)
        s.pad(l, "rear", (sd * 0.772, 0.715), (0.078, 0.080), "white", d=0.030, r=0.018)
    l.build()
    p = c.bumper("BumperFront", 0.44, 0.15, 0.07, "dark", 0.42, strip="chrome")
    c.plate(p, "front", 0.44, 0.082, 0.40)
    p.build()
    c.bumper("BumperRear", 0.46, 0.15, 0.07, "dark", 0.42, front=False, strip="chrome").build()

    k = c.part("RoofRails", PANELS, (0, 4.0, 0))
    y = 1.640
    for sd in (-1, 1):
        x = sd * 0.655
        k.tube([(x, 1.515, -0.30), (x, y, -0.20), (x, y, 1.76), (x, 1.500, 1.88)], 0.017, "chrome", seg=8)
        for z in (0.45, 1.10):
            k.rod((x, 1.53, z), (x, y, z), 0.014, "chrome", seg=8, r=0.0)
    k.build()
    x = c.extra("RoofBox", (0, 4.6, 0), (0, y, 0.7))
    ex.bars(x, (0.10, 1.25), y + 0.015, 0.68, foot=0.03)
    ex.roof_box(x, -0.42, 1.72, y + 0.035, 0.80, 0.30, -0.10)
    x.build()
    x = c.extra("Bikes", (0, 4.7, 0), (0, y, 0.7))
    ex.bars(x, (0.10, 1.25), y + 0.015, 0.68, foot=0.03)
    for dx, mat, dz, k in ((-0.34, "accent", 0.62, 0.92), (0.24, "bench", 0.72, 0.70)):
        x.box((dx, y + 0.035, dz), (0.07, 0.025, 1.50 * k), "steel", 0.008, seg=1)
        ex.bicycle(x, shift(dx, y + 0.045, dz) @ scaled(k), mat)
    x.build()
    x = c.extra("Dog", (0, 2.6, 1.0), (0.26, 0.56, 1.78))
    ex.dog(x, (0.26, 0.56, 1.80), turn=math.pi - 0.35)
    x.build()
    x = c.extra("Hitch", (0, 1.9, 1.7), (0, 0.33, 2.36))
    ex.hitch(x, 0.33, 2.38)
    x.build()
    finish(c, "wagon")


# --- 9. Camper -------------------------------------------------------------------------------------

def camper():
    """Rundlicher Camper mit Hubdach: Frontlenker, Vorhänge, Küche, Markise. Zubehör: Surfbretter, Fahrrad, Kakteen."""
    screen_a, screen_b = (-2.33, 1.22), (-2.05, 1.86)
    back_a, back_b = (2.42, 1.22), (2.30, 1.84)
    s = Shell(0.98, [(-2.26, 0.44), (-2.40, 0.74), screen_a, screen_b, (-1.68, 2.06), (2.10, 2.06), back_b, back_a, (2.45, 0.78), (2.36, 0.44)],
              [0, 0.20, 0.45, 0.36, 0.34, 0.24, 0.30, 0.4, 0.18, 0], belt=1.16, sill=0.52, tumble=0.095, shoulder=0.020, nose=0.085, tail=0.06,
              bow=(0.24, 0.12), bow_from=(-1.6, 1.7), crown=0.045, flare=0.022, wheels=(-1.36, 1.44), wheel_r=0.36, rim=0.17, step=0.24, lines=(1.10,))
    c = Car(shell=s, wheel_r=0.36, wheel_x=0.82, wheel_h=0.11, front_z=-1.36, rear_z=1.44, arch_r=0.435, floor_y=0.56, cowl=1.17,
            strut=0.40, spring_top=0.72, rim="steel", lift=1.02, engine_k=0.80)
    c.stage = lib.Stage("SWF_Camper", "cars/camper.glb", "Camper", LAYERS)

    c.underbody(frame_y=0.40, engine_z=1.95, engine_y=0.60, muffler=0.5, tail=(0.55, None))
    f = c.floor(-2.06, 2.24, "wood", low=0.42)
    f.build()
    c.cockpit(-1.98, -0.44, 0.76)
    c.seat("SeatL", -0.44, -1.18, back=0.70)
    c.seat("SeatR", 0.44, -1.18, back=0.70)
    k = c.part("Kitchen", CABIN, (-0.45, 1.95, 0.0), (-0.62, c.floor_y, 0.35))
    k.box((-0.64, 0.94, 0.45), (0.46, 0.74, 1.20), "cream", 0.025)
    k.box((-0.63, 1.325, 0.45), (0.50, 0.035, 1.24), "wood", 0.012)
    k.box((-0.62, 1.345, 0.12), (0.30, 0.02, 0.34), "steel", 0.008)                                         # Spüle und Kocher
    k.tube([(-0.80, 1.34, 0.12), (-0.80, 1.52, 0.12), (-0.70, 1.55, 0.12), (-0.68, 1.49, 0.12)], 0.012, "chrome", seg=6)
    for z in (0.50, 0.74):
        k.cyl((-0.62, 1.352, z), 0.085, 0.018, "ink", seg=18, r=0.004)
    k.cyl((-0.62, 1.42, 0.74), 0.085, 0.11, "accent", seg=18, r=0.02)                                       # Kochtopf
    k.rod((-0.54, 1.44, 0.74), (-0.38, 1.46, 0.70), 0.012, "ink", seg=8)
    for z in (0.18, 0.72):
        k.box((-0.405, 0.98, z), (0.015, 0.50, 0.48), "white", 0.010)
        k.box((-0.392, 1.17, z), (0.02, 0.02, 0.12), "steel", 0.006, seg=1)
    k.build()
    c.bench("SeatRear", 1.42, 1.50, y=0.62, mat="bench", back=0.52, rest=False, explode=(0, 1.95, 0.55))
    t = c.part("Table", CABIN, (0.35, 2.15, 0.1), (0.42, c.floor_y, 0.55))
    t.rod((0.42, c.floor_y, 0.55), (0.42, 1.10, 0.55), 0.024, "steel")
    t.box((0.42, 1.11, 0.55), (0.52, 0.03, 0.64), "wood", 0.02)
    t.cyl((0.36, 1.165, 0.46), 0.038, 0.085, "accent", seg=14, r=0.006)
    t.build()

    door = [(-1.90, 0.52), (-1.90, 1.24), (-1.74, 1.80), (-0.84, 1.84), (-0.84, 0.52)]
    slide = [(-0.80, 0.52), (-0.80, 1.84), (0.22, 1.84), (0.22, 0.52)]
    glass_d = [(-1.815, 1.21), (-1.67, 1.725), (-0.905, 1.745), (-0.905, 1.21)]
    bay = {"A": [(-0.72, 1.21), (-0.72, 1.745), (0.14, 1.745), (0.14, 1.21)],
           "B": [(0.32, 1.21), (0.32, 1.745), (1.16, 1.745), (1.16, 1.21)],
           "C": [(1.28, 1.21), (1.28, 1.745), (2.04, 1.735), (2.12, 1.21)]}
    panels = [("Tailgate", back_cut([(-0.74, 0.92), (0.74, 0.92), (0.70, 1.88), (-0.70, 1.88)], 1.95, 3.0, 0.14)),
              ("DoorSlide", side_cut(slide, 1, 0.09))]
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.86, 0.78, (0.05, 0.04), 0.15, depth=0.35)),
               ("GlassTailgate", "Tailgate", pane_cut(back_a, back_b, 0.62, 0.58, (0.04, 0.09), 0.10))]
    for sd, side in SIDES:
        panels.append(("Door" + side, side_cut(door, sd, 0.12)))
        windows.append(("GlassDoor" + side, "Door" + side, side_cut(glass_d, sd, 0.09)))
        for tag, poly in bay.items():
            name = "DoorSlide" if tag == "A" and sd > 0 else "Body"
            windows.append(("GlassSide" + side + tag, name, side_cut(poly, sd, 0.10)))
    skin = s.carve((c.front_z, c.rear_z), panels, windows, arch_r=c.arch_r, openings=[top_cut(rect(0.52, -0.95, 1.10), 1.9, 2.5, 0.12)])
    b = c.body(skin)
    for z in (0.62, 0.72, 0.82):                                                                             # Motorlüftung hinten seitlich
        for sd in (-1, 1):
            s.pad(b, flank(sd), (2.04, z + 0.28), (0.24, 0.035), "ink", d=0.008, r=0.010, seg=1)
    s.pad(b, "left", (-0.10, 0.82), (0.17, 0.17), "trim", d=0.012, r=0.04, cuts=(2, 2))                    # Wasser und Strom
    s.pad(b, "left", (0.14, 0.82), (0.17, 0.17), "trim", d=0.012, r=0.04, cuts=(2, 2))
    b.build()
    for sd, side in SIDES:
        c.door("Door" + side, sd, skin, (-1.87, 0.98), 0.90, -1.78, -0.92, (-0.98, 1.08), mirror=None)
        m = c.part("Mirror" + side, PANELS, (sd * 1.0, 2.8, -0.9))
        q = s.at("right", -1.90, 1.26)[0]
        m.tube([(sd * (q.x - 0.03), 1.24, -1.90), (sd * (q.x + 0.12), 1.30, -1.99), (sd * (q.x + 0.15), 1.42, -2.02)], 0.013, "chrome", seg=8)
        m.cyl((sd * (q.x + 0.15), 1.52, -2.02), 0.12, 0.055, "chrome", "z", seg=22, r=0.02)
        m.cyl((sd * (q.x + 0.15), 1.52, -1.990), 0.100, 0.008, "steel", "z", seg=22, r=0.0)
        m.build()
        for tag in bay:
            if sd > 0 and tag == "A":
                continue
            c.screen("GlassSide" + side + tag, skin, (sd * 1.0, 2.95, 0.2))
    d = c.part("DoorSlide", PANELS, (1.25, 2.95, 0.35), (s.side_x(1.0, 0.2), 1.0, 0.2), opens=(Y, -0.9)).skin(skin["DoorSlide"])
    s.pad(d, "right", (-0.68, 1.08), (0.16, 0.034), "chrome", d=0.030, sink=0.0, r=0.013)
    d.build()
    CarPart("GlassSideRA", PANELS, (0.35, 0, 0), (s.side_x(1.0, 0.2), 1.0, 0.2), parent="DoorSlide").skin(skin["GlassSideRA"]).build()
    s.pad(b := c.part("Rail", PANELS, (1.0, 2.95, 0.6)), "right", (0.98, 1.08), (1.44, 0.030), "chrome", d=0.012, r=0.008, cuts=(4, 1), seg=1)
    b.build()
    c.steep_screen(skin, (-0.60, 0.12), (1.235, 1.47), 0.40, (0, 3.05, -1.3))

    v = c.part("Curtains", CABIN, (0, 2.45, 0.2))
    for sd in (-1, 1):
        for tag, z0, z1 in (("A", -0.70, 0.12), ("B", 0.34, 1.14), ("C", 1.30, 2.05)):
            x = sd * (s.side_x(1.48, (z0 + z1) * 0.5) - 0.085)
            lean = (s.side_x(1.24, z0 + 0.3) - s.side_x(1.72, z0 + 0.3)) * 0.5
            v.rod((x - sd * lean, 1.775, z0 - 0.02), (x - sd * lean, 1.775, z1 + 0.02), 0.010, "chrome", seg=6, r=0.0)
            w = (z1 - z0) * 0.30
            for a0, a1 in ((z0, z0 + w), (z1 - w, z1)):
                ex.curtain(v, x - sd * lean, 1.24, 1.77, a0, a1)
    for sd in (-1, 1):                                                                                        # Heckfenster
        n = 18
        line = [(sd * (0.30 + 0.26 * k / n), 2.20 + 0.012 * math.sin(k * 2.1)) for k in range(n + 1)]
        v.merge(prism([(a, z - 0.005) for a, z in line] + [(a, z + 0.005) for a, z in reversed(line)], X, Z, Y, 1.26, 1.76), "car_cloth")
    v.build()

    g = c.part("Tailgate", PANELS, (0, 2.95, 1.20), (0, 1.90, 2.22), opens=(X, -1.3)).skin(skin["Tailgate"])
    s.pad(g, "rear", (0, 1.115), (0.24, 0.035), "chrome", d=0.024, r=0.012)
    c.plate(g, "rear", 0.995, 0.012)
    g.build()
    CarPart("GlassTailgate", PANELS, (0, 0, 0.35), (0, 1.90, 2.22), parent="Tailgate").skin(skin["GlassTailgate"]).build()

    f = c.part("Front", PANELS, (0, 2.95, -1.0))
    ex.panel(f, s, "front", (0, 0.930), (1.60, 0.27), 0.13, "trim", 0.012, cuts=(12, 2))                    # helle Maske
    ex.panel(f, s, "front", (0, 0.930), (0.70, 0.150), 0.07, "ink", 0.020, cuts=(6, 1))
    rows(f, s, "front", 0, (0.900, 0.930, 0.960), (0.60, 0.012), "chrome", 0.030, 0.004)
    s.pad(f, "front", (0, 1.105), (0.15, 0.060), "accent", d=0.018, r=0.024)
    for sd in (-1, 1):
        q, out = s.at("front", sd * 0.560, 0.930)
        car.lens(f, q, out, 0.118, "light", "chrome", depth=0.070, seg=26)
        s.pad(f, "front", (sd * 0.770, 0.930), (0.070, 0.115), "blink", d=0.026, r=0.028)
    f.build()
    l = c.part("LightsRear", PANELS, (0, 2.95, 1.0))
    for sd in (-1, 1):
        s.pad(l, "rear", (sd * 0.850, 1.02), (0.105, 0.36), "chrome", d=0.012, r=0.045, cuts=(1, 3))
        s.pad(l, "rear", (sd * 0.850, 1.085), (0.078, 0.175), "rear", d=0.030, r=0.034, cuts=(1, 2))
        s.pad(l, "rear", (sd * 0.850, 0.925), (0.078, 0.110), "blink", d=0.030, r=0.034)
    l.build()
    p = c.bumper("BumperFront", 0.60, 0.15, 0.08, "trim", 0.42, strip=None)
    c.plate(p, "front", 0.60, 0.086, 0.42)
    p.build()
    c.bumper("BumperRear", 0.62, 0.15, 0.08, "trim", 0.42, front=False, strip=None).build()

    # Hubdach: Haube mit Lüftungsfenster vorn, darunter das Bett
    r = c.part("PopTop", PANELS, (0, 4.05, 0), (0, 2.08, 1.36), opens=(X, -0.42))
    side = rounded([(-1.52, 2.035), (1.42, 2.035), (1.42, 2.20), (1.30, 2.27), (-0.90, 2.33), (-1.38, 2.25)], [0.02, 0.02, 0.07, 0.3, 0.5, 0.14], 5)
    ex.soft_prism(r, side, Z, Y, X, -0.70, 0.70, "trim", 0.085, seg=4)
    r.box((0, 2.290, 1.08), (0.40, 0.09, 0.40), "dark", 0.035, seg=3)                                      # Dachlüfter
    r.box((0, 2.175, -1.475), (0.86, 0.085, 0.03), "ink", 0.02, rot=(-0.55, 0, 0))
    for sd in (-1, 1):
        r.box((sd * 0.712, 2.115, 0.0), (0.02, 0.05, 2.5), "ink", 0.006, seg=1)
    r.build()
    q = c.part("Bunk", CABIN, (0, 3.35, 0), (0, 1.95, 0.08))
    q.box((0, 1.955, 0.08), (1.02, 0.07, 2.02), "bench", 0.03)
    q.box((0, 1.992, -0.72), (0.72, 0.06, 0.32), "white", 0.028, seg=3)
    q.build()
    w = c.part("Awning", PANELS, (1.0, 3.5, 0.2), (0.90, 2.00, 0.62))
    for i in range(9):
        w.cyl((0.905, 1.985, -0.55 + i * 0.27), 0.055, 0.27, "accent" if i % 2 else "white", "z", seg=14, r=0.0)
    for z in (-0.69, 1.74):
        w.cyl((0.905, 1.985, z), 0.066, 0.05, "ink", "z", seg=14, r=0.012)
        w.box((0.870, 1.955, z), (0.10, 0.06, 0.05), "ink", 0.012)
    w.build()

    x = c.extra("Surfboards", (0, 4.75, 0), (0, 2.33, 0))
    ex.bars(x, (-0.55, 0.75), 2.365, 0.56, foot=0.06, mat="steel")
    ex.surfboard(x, (-0.27, 2.385, 0.05), 2.30, 0.48, "white", "accent", 0.03)
    ex.surfboard(x, (0.27, 2.385, 0.16), 1.95, 0.46, "car_cloth", "cream", -0.05)
    for z in (-0.55, 0.75):
        x.box((0, 2.445, z), (1.08, 0.012, 0.035), "ink", 0.004, seg=1)
    x.build()
    x = c.extra("Bikes", (0, 3.0, 2.2), (0, 0.8, 2.6))
    for sd in (-1, 1):
        x.tube([(sd * 0.36, 1.62, 2.40), (sd * 0.36, 1.58, 2.52), (sd * 0.36, 0.86, 2.56), (sd * 0.36, 0.82, 2.84)], 0.018, "steel", seg=8)
    x.box((0, 0.83, 2.70), (1.60, 0.03, 0.09), "steel", 0.010)
    ex.bicycle(x, shift(0, 0.845, 2.70) @ Matrix.Rotation(math.pi * 0.5, 4, "Y"), "bench")
    x.build()
    x = c.extra("Cacti", (0, 2.8, -1.0), (0.45, 1.16, -1.92))
    for dx, h_, r_ in ((0.30, 0.17, 0.045), (0.43, 0.11, 0.040), (0.56, 0.20, 0.036)):
        z = -1.995
        x.cyl((dx, 1.185, z), 0.040, 0.07, "car_cloth", r2=0.052, seg=14, r=0.005)
        x.cyl((dx, 1.215 + h_ * 0.5, z), r_ * 0.72, h_, "grass", seg=12, r=r_ * 0.6)
        x.merge(lib.ball(0.014), "accent", shift(dx, 1.222 + h_, z))
    x.build()
    finish(c, "camper")


# --- 10. Heckflossen-Coupé ---------------------------------------------------------------------------

def finback():
    """Straßenkreuzer von früher: flach, endlose Haube, Heckflossen mit Raketenleuchten, viel Chrom.
    Zubehör: Plüschwürfel, Sonnenblende, Blechdosen („frisch aufgekauft“)."""
    screen_a, screen_b = (-0.74, 0.92), (-0.28, 1.335)
    back_a, back_b = (1.38, 0.945), (0.80, 1.335)
    s = Shell(0.97, [(-2.50, 0.28), (-2.64, 0.50), (-2.60, 0.80), screen_a, screen_b, (0.24, 1.405), back_b, back_a, (2.46, 0.86), (2.58, 0.56), (2.46, 0.28)],
              [0, 0.14, 0.14, 0.14, 0.26, 1.0, 0.34, 0.24, 0.14, 0.16, 0], belt=0.90, sill=0.36, tumble=0.19, shoulder=0.045, nose=0.06, tail=0.07,
              bow=(0.12, 0.10), bow_from=(-1.6, 1.8), crown=0.028, flare=0.018, wheels=(-1.66, 1.52), wheel_r=0.345, decks=((-2.7, -0.8, 0.86), (1.45, 2.7, 0.90)),
              rim=0.12, step=0.22, lines=(0.70,))
    c = Car(shell=s, wheel_r=0.345, wheel_x=0.80, wheel_h=0.105, front_z=-1.66, rear_z=1.52, arch_r=0.405, floor_y=0.29, cowl=0.90,
            strut=0.38, spring_top=0.58, rim="whitewall", lift=0.80, engine_k=0.80)
    c.stage = lib.Stage("SWF_Finback", "cars/finback.glb", "Finback", LAYERS)

    c.underbody(frame_y=0.26, tail=(0.55, None), engine_y=0.54)
    c.floor(-0.66, 1.62).build()
    c.cockpit(-0.46, -0.40)
    c.bench("SeatBench", 0.42, 1.48, mat="car_cloth", back=0.48, rest=False, explode=(0, 1.95, 0.05))
    c.bench("SeatRear", 1.10, 1.34, mat="car_cloth", back=0.44, rest=False)

    door = [(-0.50, 0.36), (-0.50, 0.94), (-0.24, 1.265), (0.62, 1.295), (0.62, 0.36)]
    glass = [(-0.425, 0.955), (-0.195, 1.215), (0.565, 1.240), (0.565, 0.955)]
    quarter = [(0.70, 0.955), (0.70, 1.235), (0.86, 1.205), (1.16, 0.955)]
    panels = [("Hood", top_cut([(-0.70, -3), (0.70, -3), (0.70, -0.82), (-0.70, -0.82)], 0.72, 1.6, 0.12)),
              ("Trunk", top_cut([(-0.62, 1.50), (0.62, 1.50), (0.62, 3), (-0.62, 3)], 0.68, 1.6, 0.10))]
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.80, 0.66, (0.055, 0.06), 0.11)),
               ("GlassRear", "Body", pane_cut(back_a, back_b, 0.74, 0.62, (0.07, 0.08), 0.12))]
    for sd, side in SIDES:
        panels.append(("Door" + side, side_cut(door, sd, 0.08)))
        windows += [("GlassDoor" + side, "Door" + side, side_cut(glass, sd, 0.05)), ("GlassSide" + side, "Body", side_cut(quarter, sd, 0.05))]
    skin = s.carve((c.front_z, c.rear_z), panels, windows, arch_r=c.arch_r)
    b = c.body(skin, 0.018)
    for sd in (-1, 1):
        s.pad(b, flank(sd), (-0.875, 0.665), (0.70, 0.032), "chrome", d=0.018, r=0.010, cuts=(4, 1), seg=1)
        s.pad(b, flank(sd), (1.52, 0.700), (1.74, 0.032), "chrome", d=0.018, r=0.010, cuts=(8, 1), seg=1, turn=0.045)
    b.build()
    for sd, side in SIDES:
        c.door("Door" + side, sd, skin, (-0.48, 0.75), 0.60, -0.40, 0.56, (0.47, 0.80), strip=(0.665, 0.032, "chrome"), trim=0.36)
        m = s.at("right", -0.36, 0.925)[0]
        q = c.part("Mirror" + side, PANELS, (sd * 1.2, 2.95, -0.3))
        q.rod((sd * (m.x - 0.05), 0.915, -0.36), (sd * (m.x + 0.02), 1.00, -0.38), 0.011, "chrome", seg=8)
        q.cyl((sd * (m.x + 0.05), 1.045, -0.385), 0.070, 0.060, "chrome", "z", seg=20, r=0.022)
        q.cyl((sd * (m.x + 0.05), 1.045, -0.353), 0.056, 0.006, "steel", "z", seg=20, r=0.0)
        q.build()
        c.screen("GlassSide" + side, skin, (sd * 1.0, 2.95, 0.3))
    c.windscreen(skin, screen_a, (-0.48, 0.10), 0.40)
    c.screen("GlassRear", skin, (0, 3.35, 0.95))

    h = c.part("Hood", PANELS, (0, 3.45, -0.95), (0, 0.92, -0.83), opens=(X, 0.8)).skin(skin["Hood"])
    s.pad(h, "top", (0, -1.72), (0.30, 1.50), "paint", d=0.030, r=0.024, cuts=(2, 7))                       # Hutze bis zur Scheibe
    s.pad(h, "top", (0, -2.43), (0.20, 0.035), "ink", d=0.026, r=0.010)
    q = s.at("top", 0, -2.33)[0] + Vector((0, 0.035, 0))                                                    # Kühlerfigur: kleine Rakete
    h.rod(q + Vector((0, 0.02, -0.12)), q + Vector((0, 0.035, 0.16)), 0.020, "chrome", seg=10, r=0.016)
    for sd in (-1, 1):
        ex.soft_prism(h, [(0.02, 0.0), (0.16, 0.0), (0.19, 0.055), (0.13, 0.055)], Z, X if sd > 0 else (-1, 0, 0), Y, -0.004, 0.004, "chrome", 0.002, q + Vector((0, 0.03, 0)), seg=1)
    h.build()
    t = c.part("Trunk", PANELS, (0, 3.35, 1.25), (0, 0.94, 1.52), opens=(X, -0.9)).skin(skin["Trunk"])
    s.pad(t, "top", (0, 1.98), (0.024, 0.80), "chrome", d=0.012, r=0.006, cuts=(1, 4), seg=1)
    s.pad(t, "rear", (0, 0.775), (0.26, 0.055), "chrome", d=0.024, r=0.018, cuts=(2, 1))
    t.build()

    # Heckflossen: dünne Bleche, wachsen aus dem Kotflügel und enden über den Raketenleuchten
    f = c.part("Fins", BODY, (0, 3.05, 0.55))

    def fin_x(y, z):
        return s.side_x(0.80, min(z, 2.40)) - 0.055 - 0.05 * lib.smooth((z - 2.3) / 0.4) + 0.10 * max(0.0, y - 0.90)

    blade = rounded([(0.86, 0.80), (1.10, 0.895), (1.80, 0.985), (2.40, 1.135), (2.80, 1.275), (2.635, 1.02), (2.57, 0.80), (2.50, 0.64), (1.20, 0.66)],
                    [0.02, 0.3, 0.8, 0.8, 0.018, 0.12, 0.10, 0.06, 0.05], 5)
    for sd in (-1, 1):
        bm = prism(blade, Z, Y, X, -1.0, 1.0)
        rim = [e for e in bm.edges if abs(e.verts[0].co.x - e.verts[1].co.x) < 1e-5]
        bmesh.ops.bevel(bm, geom=rim, offset=0.010, segments=2, profile=0.5, affect="EDGES", clamp_overlap=True)
        for z in (1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.2, 2.4, 2.55):
            lib.slice_at(bm, Z, z)
        lib.slice_at(bm, Y, 0.90)
        lib.slice_at(bm, Y, 1.05)
        for v in bm.verts:
            x_, y_, z_ = v.co
            thick = 0.060 - 0.040 * lib.smooth((y_ - 0.72) / 0.42)
            v.co = Vector((sd * (fin_x(y_, z_) + x_ * thick), y_, z_))
        if sd < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
        f.merge(bm, "paint")
        f.tube([(sd * fin_x(y_, z_), y_ + 0.003, z_) for z_, y_ in ((1.15, 0.905), (1.45, 0.940), (1.80, 0.988), (2.10, 1.055), (2.40, 1.140), (2.76, 1.262))], 0.011, "chrome", seg=6)
    f.build()
    l = c.part("LightsRear", PANELS, (0, 2.95, 1.35))
    for sd in (-1, 1):
        for y, z in ((0.755, 2.565), (0.885, 2.610)):
            x = sd * fin_x(y, 2.60)
            l.cyl((x, y, z), 0.060, 0.17, "chrome", "z", seg=20, r=0.016)
            l.cyl((x, y, z + 0.135), 0.046, 0.12, "rear", "z", r2=0.010, seg=18, r=0.008)
        s.pad(l, "rear", (sd * 0.60, 0.600), (0.26, 0.085), "chrome", d=0.014, r=0.035, cuts=(3, 1))
        s.pad(l, "rear", (sd * 0.655, 0.600), (0.115, 0.055), "blink", d=0.030, r=0.022, cuts=(2, 1))
        s.pad(l, "rear", (sd * 0.535, 0.600), (0.100, 0.055), "white", d=0.030, r=0.022, cuts=(2, 1))
    s.pad(l, "rear", (0, 0.600), (0.90, 0.110), "chrome", d=0.012, r=0.030, cuts=(6, 1))
    c.plate(l, "rear", 0.600, 0.026, 0.40)
    l.build()

    f = c.part("Front", PANELS, (0, 2.95, -1.0))
    ex.panel(f, s, "front", (0, 0.610), (1.66, 0.240), 0.11, "chrome", 0.014, cuts=(12, 2))
    ex.panel(f, s, "front", (0, 0.610), (0.94, 0.175), 0.04, "ink", 0.020, cuts=(8, 1))
    rows(f, s, "front", 0, (0.560, 0.610, 0.660), (0.92, 0.014), "chrome", 0.036, 0.005)
    for i in range(11):
        s.pad(f, "front", (-0.40 + i * 0.08, 0.610), (0.012, 0.165), "chrome", d=0.032, r=0.004, seg=1)
    for sd in (-1, 1):
        for x_, r_ in ((0.750, 0.090), (0.565, 0.086)):
            q, out = s.at("front", sd * x_, 0.620)
            car.lens(f, q, out, r_, "light", "chrome", depth=0.070, seg=22)
        s.pad(f, "front", (sd * 0.655, 0.775), (0.42, 0.040), "paint", d=0.075, sink=0.03, r=0.018, cuts=(4, 1))   # Augenbraue
    f.build()
    p = c.bumper("BumperFront", 0.395, 0.15, 0.085, "chrome", 0.50, strip=None)
    for sd in (-1, 1):                                                                                       # Stoßhörner
        q = s.at("front", sd * 0.46, 0.40)[0]
        p.rod(q + Vector((0, 0.03, -0.06)), q + Vector((0, 0.045, -0.16)), 0.058, "chrome", seg=18, r=0.026)
    c.plate(p, "front", 0.395, 0.094, 0.38)
    p.build()
    c.bumper("BumperRear", 0.42, 0.15, 0.085, "chrome", 0.50, front=False, strip=None).build()

    x = c.extra("Dice", (0, 3.6, -0.3), (0, 1.25, -0.24))
    x.box((0, 1.265, -0.235), (0.22, 0.055, 0.02), "chrome", 0.010)
    for dx, dy, r_ in ((-0.045, 1.045, 0.4), (0.055, 1.085, -0.5)):
        x.rod((0, 1.25, -0.24), (dx, dy + 0.03, -0.27), 0.004, "white", seg=5, r=0.0)
        x.box((dx, dy, -0.27), (0.075, 0.075, 0.075), "white", 0.016, rot=(0.2, r_, 0.1))
        for a, b_ in ((-0.018, -0.018), (0.018, 0.018), (0, 0)):
            x.box(Vector((dx, dy, -0.27)) + lib._rot((0.2, r_, 0.1)).to_3x3() @ Vector((a, b_, -0.038)), (0.014, 0.014, 0.004), "ink", 0.0, rot=(0.2, r_, 0.1))
    x.build()
    x = c.extra("Visor", (0, 3.9, -0.8), (0, 1.33, -0.30))
    rings = []
    for i in range(11):
        t = -1.0 + 0.2 * i
        q = s.at("top", t * 0.70, -0.20)[0]
        out_z, dy = -0.30 + 0.10 * t * t, -0.055
        rings.append([q + Vector((0, 0.004, 0)), q + Vector((0, 0.012 + dy * 0.5, out_z * 0.6)), q + Vector((0, dy, out_z)), q + Vector((0, dy + 0.016, out_z)),
                      q + Vector((0, 0.030 + dy * 0.4, out_z * 0.6)), q + Vector((0, 0.022, 0.02))])
    ex.loft(x, rings, "paint")
    x.build()
    x = c.extra("Cans", (0, 1.8, 2.3), (0, 0.4, 2.7))
    for i, (dx, n_) in enumerate(((-0.34, 0.62), (-0.12, 0.95), (0.10, 0.70), (0.30, 1.05))):
        a, e = Vector((dx, 0.36, 2.60)), Vector((dx * 1.25, 0.055, 2.66 + n_))
        x.tube([a, a.lerp(e, 0.4) + Vector((0, -0.12, 0)), e + Vector((0, 0.0, -0.10)), e], 0.006, "cream", seg=5)
        for k in range(2):
            x.cyl(e + Vector((0.03 * (-1) ** k, 0.0, 0.05 + k * 0.17)), 0.050, 0.13, ("steel", "accent", "chrome", "car_cloth")[(i + k) % 4], "z", seg=14, r=0.008, rot=(0, 0.35 * (-1) ** (i + k), 0))
    s.pad(x, "top", (0, 2.33), (0.98, 0.018), "ink", d=0.010, r=0.004, seg=1)                                # Schild auf dem Kofferraum
    x.box((0, 0.985, 2.36), (1.00, 0.24, 0.018), "white", 0.006, rot=(0.28, 0, 0))
    x.build()
    finish(c, "finback")


# --- 11. Robotaxi ----------------------------------------------------------------------------------

def robotaxi():
    """Fahrerlose Kapsel, vorn und hinten gleich: große Scheiben, Sensorkuppel, Lichtband, Anzeige, zwei Bänke
    gegenüber, kein Lenkrad. Zubehör: Pylon auf der Nase, Fliege, Zylinder für die Kuppel."""
    screen_a, screen_b = (-1.80, 1.00), (-1.36, 1.68)
    back_a, back_b = (1.80, 1.00), (1.36, 1.68)
    s = Shell(0.92, [(-1.70, 0.27), (-1.84, 0.50), screen_a, screen_b, (-0.92, 1.88), (0.92, 1.88), back_b, back_a, (1.84, 0.50), (1.70, 0.27)],
              [0, 0.20, 0.55, 0.45, 0.42, 0.42, 0.45, 0.55, 0.20, 0], belt=0.94, sill=0.36, tumble=0.12, shoulder=0.012, nose=0.09, tail=0.09,
              bow=(0.24, 0.24), bow_from=(-0.9, 0.95), crown=0.05, flare=0.012, wheels=(-1.22, 1.22), wheel_r=0.33, rim=0.20, step=0.22)
    c = Car(shell=s, wheel_r=0.33, wheel_x=0.765, wheel_h=0.10, front_z=-1.22, rear_z=1.22, arch_r=0.385, floor_y=0.38, cowl=0.92,
            strut=0.40, spring_top=0.56, rim="aero", lift=0.92, handle_mat="led")
    c.stage = lib.Stage("SWF_Robotaxi", "cars/robotaxi.glb", "Robotaxi", LAYERS)

    c.underbody(frame_y=0.28, electric=True)
    c.floor(-1.56, 1.56, "bench").build()
    # Zwei Bänke gegenüber, dazwischen eine Konsole mit Notrufknopf und Wasserflaschen
    c.bench("SeatRear", 0.86, 1.30, mat="bench", back=0.50)
    f = c.part("SeatFront", CABIN, (0, 1.95, -0.35), (0, c.floor_y, -0.86))
    turned = Matrix.Rotation(math.pi, 4, "Y")

    def facing(q):
        q.box((0, c.floor_y + 0.10, 0.84), (1.30, 0.20, 0.50), "bench", 0.06, seg=3)
        q.box((0, c.floor_y + 0.43, 1.15), (1.30, 0.50, 0.14), "bench", 0.06, rot=(0.18, 0, 0), seg=3)
        for sd in (-1, 1):
            q.box((sd * 0.35, c.floor_y + 0.76, 1.235), (0.26, 0.14, 0.09), "bench", 0.04, rot=(0.18, 0, 0), seg=3)
    stamp(f, facing, turned)
    f.build()
    k = c.part("Console", CABIN, (0, 2.2, 0), (0, c.floor_y, 0))
    k.box((0, c.floor_y + 0.19, 0), (0.26, 0.38, 0.40), "trim", 0.05, seg=3)
    k.cyl((0, c.floor_y + 0.395, 0.06), 0.045, 0.03, "rear", seg=16, r=0.012)
    k.box((0, c.floor_y + 0.385, 0.06), (0.13, 0.012, 0.13), "sign", 0.01, seg=1)
    for sd in (-1, 1):
        k.cyl((sd * 0.055, c.floor_y + 0.45, -0.10), 0.030, 0.15, "led", seg=12, r=0.010)
        k.cyl((sd * 0.055, c.floor_y + 0.535, -0.10), 0.014, 0.03, "white", seg=10, r=0.0)
    k.build()

    door = [(-0.70, 0.36), (-0.70, 1.02), (-0.60, 1.72), (0.60, 1.72), (0.70, 1.02), (0.70, 0.36)]
    glass = [(-0.615, 0.80), (-0.53, 1.645), (0.53, 1.645), (0.615, 0.80)]
    corner = {"F": [(-1.46, 1.05), (-1.17, 1.56), (-0.73, 1.645), (-0.80, 1.05)], "R": [(0.80, 1.05), (0.73, 1.645), (1.17, 1.56), (1.46, 1.05)]}
    panels = []
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.72, 0.62, (0.05, 0.05), 0.16, depth=0.40)),
               ("GlassRear", "Body", pane_cut(back_a, back_b, 0.72, 0.62, (0.05, 0.05), 0.16, depth=0.40))]
    for sd, side in SIDES:
        panels.append(("Door" + side, side_cut(door, sd, 0.12)))
        windows.append(("GlassDoor" + side, "Door" + side, side_cut(glass, sd, 0.12)))
        for tag, poly in corner.items():
            windows.append(("GlassSide" + side + tag, "Body", side_cut(poly, sd, 0.09)))
    skin = s.carve((c.front_z, c.rear_z), panels, windows, arch_r=c.arch_r)
    c.body(skin, 0.016).build()
    for sd, side in SIDES:
        at = (sd * s.side_x(0.8, -0.68), 0.80, -0.68)
        d = c.part("Door" + side, PANELS, (sd * 1.25, 2.95, 0), at, opens=(Y, sd * 1.05)).skin(skin["Door" + side])
        s.pad(d, flank(sd), (0.0, 0.70), (1.10, 0.024), "led", d=0.010, r=0.008, cuts=(4, 1), seg=1)
        s.pad(d, flank(sd), (0.44, 0.61), (0.17, 0.045), "ink", d=0.012, r=0.018)
        d.build()
        CarPart("GlassDoor" + side, PANELS, (sd * 0.35, 0, 0), at, parent="Door" + side).skin(skin["GlassDoor" + side]).build()
        for tag in corner:
            c.screen("GlassSide" + side + tag, skin, (sd * 1.0, 2.95, -0.3 if tag == "F" else 0.3))
    c.screen("Windscreen", skin, (0, 3.0, -1.2))
    c.screen("GlassRear", skin, (0, 3.0, 1.2))

    # Gesicht: dunkle Maske mit Lichtband und Augen; hinten dieselbe Form in Rot
    for name, side, glow, z in (("Front", "front", "light", -1.0), ("LightsRear", "rear", "rear", 1.0)):
        f = c.part(name, PANELS, (0, 2.5, z * 1.35))
        ex.panel(f, s, side, (0, 0.735), (1.44, 0.28), 0.13, "ink", 0.012, cuts=(12, 2))
        s.pad(f, side, (0, 0.655), (1.16, 0.022), "led", d=0.026, r=0.008, cuts=(10, 1), seg=1)
        for sd in (-1, 1):
            ex.panel(f, s, side, (sd * 0.475, 0.757), (0.19, 0.120), 0.058, glow, 0.030, cuts=(3, 1))
            s.pad(f, side, (sd * 0.625, 0.745), (0.045, 0.12), "blink", d=0.026, r=0.018)
        ex.panel(f, s, side, (0, 0.768), (0.64, 0.145), 0.035, "engine", 0.020, cuts=(6, 1))                  # Anzeige für höfliche Sätze
        f.build()
        p = c.bumper("Bumper" + ("Front" if side == "front" else "Rear"), 0.42, 0.17, 0.045, "dark", 0.40, front=side == "front", strip=None)
        c.plate(p, side, 0.42, 0.052, 0.38)
        p.build()

    r = c.part("Sensors", PANELS, (0, 4.2, 0), (0, 1.88, 0))
    top = s.at("top", 0, 0)[0].y
    r.box((0, top + 0.015, 0), (0.74, 0.07, 0.62), "trim", 0.032, seg=3)
    r.cyl((0, top + 0.085, 0), 0.20, 0.09, "ink", seg=32, r=0.012)
    r.cyl((0, top + 0.135, 0), 0.205, 0.022, "led", seg=32, r=0.006)
    dome = lib.ball(0.195)
    bmesh.ops.bisect_plane(dome, geom=dome.verts[:] + dome.edges[:] + dome.faces[:], plane_co=(0, 0, 0), plane_no=(0, 1, 0), clear_inner=True)
    r.merge(dome, "engine", shift(0, top + 0.145, 0) @ Matrix.Diagonal((1.0, 0.92, 1.0, 1.0)))
    for sd in (-1, 1):
        for z in (-0.20, 0.20):                                                                             # Kameras an den Ecken des Sockels
            r.cyl((sd * 0.29, top + 0.075, z), 0.045, 0.07, "ink", seg=16, r=0.012)
            r.cyl((sd * 0.29, top + 0.080, z + math.copysign(0.045, z)), 0.020, 0.015, "led", "z", seg=12, r=0.0)
    r.build()
    q = c.part("Whiskers", PANELS, (0, 2.2, 0))                                                             # Seitliche Fühler an den vier Ecken
    for sd in (-1, 1):
        for z in (-1.52, 1.52):
            hit = s.at("right" if sd > 0 else "left", z, 0.94)[0]
            q.rod(hit - Vector((sd * 0.03, 0, 0)), hit + Vector((sd * 0.07, 0.02, 0)), 0.018, "trim", seg=10)
            q.cyl(hit + Vector((sd * 0.10, 0.03, 0)), 0.045, 0.10, "ink", seg=18, r=0.016)
            q.cyl(hit + Vector((sd * 0.10, 0.03, 0)), 0.047, 0.016, "led", seg=18, r=0.0)
    q.build()

    x = c.extra("Cone", (0, 3.4, -1.7), (0, 1.0, -1.72))
    hit = s.at("top", 0.34, -1.755)[0]
    ex.cone(x, hit + Vector((0, -0.012, 0.0)), 0.40)
    x.build()
    x = c.extra("BowTie", (0, 1.6, -2.1), (0, 0.55, -1.9))
    hit = s.at("front", 0, 0.555)[0] + Vector((0, 0, -0.05))
    for sd in (-1, 1):
        wing = rounded([(sd * 0.03, -0.022), (sd * 0.20, -0.085), (sd * 0.215, 0.0), (sd * 0.20, 0.085), (sd * 0.03, 0.022)], [0.01, 0.03, 0.03, 0.03, 0.01], 3)
        ex.soft_prism(x, wing, X, Y, Z, -0.035, 0.035, "rear", 0.022, hit)
    x.box(hit, (0.075, 0.075, 0.09), "rear", 0.028, seg=3)
    x.build()
    x = c.extra("TopHat", (0, 5.0, 0), (0, top + 0.3, 0))
    y = top + 0.285
    x.cyl((0, y, 0), 0.235, 0.022, "ink", seg=32, r=0.010)
    x.cyl((0, y + 0.13, 0), 0.142, 0.25, "ink", r2=0.158, seg=32, r=0.014)
    x.cyl((0, y + 0.045, 0), 0.148, 0.055, "rear", seg=32, r=0.004)
    x.build()
    finish(c, "robotaxi")


# --- 12. Müllwagen ---------------------------------------------------------------------------------

def strip_poly(line, thick):
    """Offener Linienzug [(z, y)] als Blech: Umriss mit der Dicke thick zur rechten Seite."""
    pts = [Vector((a, b)) for a, b in line]
    back = []
    for i, q in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        d = (b - a).normalized()
        back.append(q + Vector((d.y, -d.x)) * thick)
    return [tuple(q) for q in pts] + [tuple(q) for q in reversed(back)]


def garbage():
    """Müllwagen: Frontlenker, gerippte Presse, offene Ladewanne mit Säcken und Trittbrettern, Rundumleuchten, Teddy am Grill.
    Zubehör: Tonne am Lifter, Sperrmüll auf dem Dach, Besen."""
    screen_a, screen_b = (-3.56, 1.46), (-3.38, 2.36)
    s = Shell(1.03, [(-3.48, 0.52), (-3.60, 0.82), screen_a, screen_b, (-3.02, 2.64), (-1.96, 2.62), (-1.88, 1.7), (-1.88, 0.62)],
              [0, 0.12, 0.22, 0.30, 0.34, 0.14, 0.4, 0], belt=1.42, sill=0.72, tumble=0.055, shoulder=0.014, nose=0.045, tail=0,
              bow=(0.13, 0), bow_from=(-2.7, 9), flare=0.012, wheels=(-2.70,), wheel_r=0.46, rim=0.12, step=0.24)
    c = Car(shell=s, wheel_r=0.46, wheel_x=0.88, wheel_h=0.145, front_z=-2.70, rear_z=1.42, arch_r=0.545, floor_y=1.06, cowl=1.54,
            strut=0.42, spring_top=0.8, rim="truck", lift=1.32, rear="leaf", engine_k=0.95, handle_mat="dark")
    c.stage = lib.Stage("SWF_Garbage", "cars/garbage.glb", "Garbage", LAYERS)

    c.underbody(frame_x=0.42, frame_y=0.70, z0=-3.30, z1=2.90, engine_z=-2.50, engine_y=0.68, muffler=1.5, tail=(0.66, 2.35),
                rungs=[(-3.26, 0.08), (-1.95, 0.07), (-0.9, 0.07), (0.2, 0.07), (0.85, 0.07), (2.86, 0.08)])
    p = c.part("Floor", FLOOR, (0, 1.35, 0))
    p.box((0, c.floor_y - 0.045, -2.70), (1.86, 0.05, 1.48), "lining", 0.01)
    p.box((0, c.floor_y - 0.013, -2.70), (1.74, 0.025, 1.38), "ink", 0.008)
    p.box((0, 1.29, -3.40), (1.72, 0.48, 0.03), "dark", 0.01)
    for sd in (-1, 1):
        car.arch_box(p, sd, c.front_z, 0.68, c.tunnel(c.front_z), c.wheel_r, "dark", rad=c.arch_r + 0.01, closed=False, low=0.56)
    p.build()
    c.cockpit(-3.16, -0.48, 0.84)
    c.seat("SeatL", -0.48, -2.42, back=0.72)
    c.bench("SeatCrew", -2.42, 0.94, back=0.66, explode=(0.25, 1.95, 0.10))

    door = [(-3.27, 1.06), (-3.27, 1.48), (-3.14, 2.34), (-2.03, 2.39), (-2.03, 0.74), (-2.14, 0.74), (-2.24, 1.06)]
    glass = [(-3.185, 1.50), (-3.075, 2.26), (-2.105, 2.305), (-2.105, 1.50)]
    panels = [("Flap", back_cut([(-0.66, 0.92), (0.66, 0.92), (0.66, 1.37), (-0.66, 1.37)], -4.0, -3.2, 0.05))]
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.90, 0.86, (0.05, 0.05), 0.09, depth=0.30))]
    for sd, side in SIDES:
        panels.append(("Door" + side, side_cut(door, sd, 0.06)))
        windows.append(("GlassDoor" + side, "Door" + side, side_cut(glass, sd, 0.06)))
    skin = s.carve((c.front_z,), panels, windows, arch_r=c.arch_r)
    b = c.part("Body", BODY, (0, 2.6, -0.65)).skin(skin["Body"])
    for sd in (-1, 1):
        car.arch_lip(b, s.warp, s.hw, c.front_z, c.wheel_r, c.arch_r + 0.004, sd, 0.032)
        b.box((sd * 0.92, 0.60, -2.06), (0.20, 0.05, 0.28), "dark", 0.015)                                # Trittstufe
    b.box((0, 2.665, -2.46), (1.10, 0.045, 0.24), "dark", 0.018)                                           # Sockel der Leuchten
    for sd in (-1, 1):
        ex.beacon(b, (sd * 0.46, 2.680, -2.46), 0.080)
    b.build()
    for sd, side in SIDES:
        c.door("Door" + side, sd, skin, (-3.24, 1.30), 1.27, -3.16, -2.09, (-2.16, 1.36), mirror=None, explode=(1.25, 2.6, -0.65))
        m = c.part("Mirror" + side, PANELS, (sd * 1.0, 2.6, -1.1))
        q = s.at("right", -3.12, 1.55)[0]
        m.tube([(sd * (q.x - 0.02), 1.54, -3.15), (sd * (q.x + 0.13), 1.58, -3.24), (sd * (q.x + 0.13), 2.16, -3.22), (sd * (q.x - 0.03), 2.20, -3.04)], 0.014, "ink", seg=8)
        m.box((sd * (q.x + 0.13), 1.88, -3.22), (0.16, 0.42, 0.08), "trim", 0.035)
        m.box((sd * (q.x + 0.13), 1.88, -3.177), (0.125, 0.37, 0.006), "steel", 0.0)
        m.build()
    c.steep_screen(skin, (-0.66, 0.10), (1.50, 1.76), 0.44, (0, 2.9, -1.4))
    h = c.part("Flap", PANELS, (0, 2.2, -1.75), (0, 1.38, -3.6), opens=(X, 1.3)).skin(skin["Flap"])
    s.pad(h, "front", (0, 1.13), (1.06, 0.30), "ink", d=0.012, r=0.04, cuts=(6, 1), seg=1)
    rows(h, s, "front", 0, (1.02, 1.075, 1.13, 1.185, 1.24), (1.00, 0.020), "trim", 0.024, 0.007)
    h.build()
    t = c.part("Teddy", PANELS, (0.3, 1.9, -2.2), (0.30, 1.0, -3.7))                                      # Fundstück, mit Draht am Grill
    hit = s.at("front", 0.30, 1.13)[0]
    ex.plush(t, (0.30, 0.985, hit.z - 0.105), 0.80)
    t.box((0.30, 1.115, hit.z - 0.11), (0.23, 0.018, 0.235), "steel", 0.008, seg=1)
    t.build()

    f = c.part("Front", PANELS, (0, 2.2, -1.45))
    for sd in (-1, 1):
        s.pad(f, "front", (sd * 0.80, 0.905), (0.27, 0.24), "dark", d=0.016, r=0.04, cuts=(3, 1))
        q, out = s.at("front", sd * 0.775, 0.915)
        car.lens(f, q, out, 0.092, "light", depth=0.055, seg=22)
        s.pad(f, "front", (sd * 0.905, 0.915), (0.050, 0.16), "blink", d=0.034, r=0.016)
    s.pad(f, "front", (0, 2.49), (1.02, 0.145), "ink", d=0.018, r=0.03, cuts=(8, 2), seg=1)               # Schild über der Scheibe
    f.build()
    p = c.bumper("BumperFront", 0.62, 0.22, 0.07, "paint2", 0.40, strip="dark", explode=(0, 1.7, -1.95))
    c.plate(p, "front", 0.62, 0.085, 0.42)
    p.build()

    # Presse: Kasten mit Rippen
    w = Shell(1.09, [(-1.70, 1.00), (-1.70, 2.94), (1.98, 2.94), (1.98, 1.00)], [0, 0.22, 0.10, 0], belt=3.6, sill=0.96, tumble=0, shoulder=0,
              nose=0, tail=0, bow=(0, 0), crown=0.030, flare=0, rim=0.16, step=0.6)
    tin = w.carve((), (), ())
    repaint(tin, "paint", "paint2")
    k = c.part("Hopper", BODY, (0, 2.6, 0.35)).skin(tin["Body"])
    for sd in (-1, 1):
        for z in (-1.52, -1.02, 1.28, 1.80):
            k.box((sd * 1.095, 1.93, z), (0.055, 1.66, 0.075), "paint2", 0.020)
        for y in (1.14, 2.70):
            k.box((sd * 1.092, y, 0.14), (0.045, 0.075, 3.44), "paint2", 0.016)
        k.box((sd * 1.03, 1.03, 1.42), (0.16, 0.035, 1.22), "dark", 0.012)                                # Kotflügel
        for z in (-1.35, -0.45, 0.45):                                                                      # Seitenschutz
            k.rod((sd * 0.97, 1.00, z), (sd * 0.97, 0.56, z), 0.022, "frame", seg=8, r=0.0)
        for y in (0.62, 0.82):
            k.rod((sd * 0.98, y, -1.50), (sd * 0.98, y, 0.62), 0.028, "frame", seg=10)
        for z in (-1.45, -0.4, 0.65, 1.75):
            k.box((sd * 1.118, 2.78, z), (0.012, 0.035, 0.09), "blink", 0.005, seg=1)
    for z in (-1.10, 0.10, 1.30):
        k.box((0, 2.935, z), (1.70, 0.05, 0.08), "paint2", 0.018)
    k.box((0, 1.03, 0.14), (2.00, 0.06, 3.60), "dark", 0.012)
    k.rod((-0.66, 1.05, -1.80), (-0.66, 2.98, -1.80), 0.050, "steel", seg=14, r=0.010)                     # Auspuff hinter der Kabine
    k.rod((-0.66, 2.96, -1.80), (-0.66, 3.06, -1.74), 0.050, "ink", seg=14, r=0.010)
    k.build()

    # Ladewanne: Seitenwangen, Rückwand mit Maul, Trog, Pressschild, Müllsäcke
    g = c.part("Scoop", BODY, (0, 2.6, 1.55), (0, 2.9, 2.0), opens=(X, -0.7))
    cheek = rounded([(2.00, 0.74), (2.00, 2.92), (2.52, 2.92), (3.12, 2.34), (3.30, 1.62), (3.46, 1.18), (3.46, 0.92), (3.18, 0.66), (2.40, 0.60)],
                    [0.04, 0.08, 0.22, 0.24, 0.10, 0.08, 0.10, 0.22, 0.12], 4)
    for sd in (-1, 1):
        ex.soft_prism(g, cheek, Z, Y, X, sd * 1.055 - 0.045, sd * 1.055 + 0.045, "paint2", 0.022, seg=2)
        g.box((sd * 1.105, 1.95, 2.56), (0.05, 1.25, 0.09), "paint2", 0.020, rot=(0.20, 0, 0))
        g.rod((sd * 1.13, 1.30, 2.22), (sd * 1.13, 2.35, 2.42), 0.045, "steel", seg=14)                    # Hubzylinder
        g.rod((sd * 1.13, 2.30, 2.41), (sd * 1.13, 2.70, 2.49), 0.026, "chrome", seg=12)
        g.cyl((sd * 1.13, 2.72, 2.495), 0.055, 0.07, "ink", "x", seg=14)
        g.tube([(sd * 1.12, 1.25, 3.18), (sd * 1.20, 1.28, 3.22), (sd * 1.20, 1.98, 3.12), (sd * 1.12, 2.02, 3.06)], 0.016, "accent", seg=8)   # Haltegriff
        g.box((sd * 0.93, 0.47, 3.36), (0.34, 0.035, 0.40), "steel", 0.010)                               # Trittbrett
        g.box((sd * 0.98, 0.62, 3.20), (0.05, 0.34, 0.07), "frame", 0.012)
    lid = rounded(strip_poly([(2.00, 2.925), (2.52, 2.925), (3.13, 2.34), (3.21, 1.98)], 0.06), [0.0, 0.18, 0.2, 0.02, 0.02, 0.16, 0.14, 0.0], 3)
    g.merge(prism(lid, Z, Y, X, -1.03, 1.03), "paint2")
    g.merge(prism(rounded(strip_poly([(3.475, 1.17), (3.475, 0.92), (3.18, 0.645), (2.40, 0.585), (2.00, 0.72)], 0.055), 0.02, 2), Z, Y, X, -1.03, 1.03), "paint2")
    g.box((0, 1.185, 3.445), (2.10, 0.07, 0.10), "accent", 0.025)                                          # Ladekante
    trough = [(3.41, 1.17), (3.30, 0.92), (3.02, 0.76), (2.64, 0.78), (2.36, 1.02), (2.30, 1.40)]
    g.merge(prism(rounded(strip_poly(list(reversed(trough)), 0.03), 0.012, 2), Z, Y, X, -1.01, 1.01), "steel")
    g.box((0, 1.92, 2.44), (2.00, 1.25, 0.06), "dark", 0.015, rot=(-0.22, 0, 0))                          # Pressschild
    for x in (-0.6, 0.0, 0.6):
        g.box((x, 1.92, 2.49), (0.07, 1.15, 0.06), "frame", 0.012, rot=(-0.22, 0, 0))
    for sd in (-1, 1):
        ex.beacon(g, (sd * 0.84, 2.925, 2.26), 0.075)
    for x, y, z, r_, mat in ((-0.62, 0.84, 2.98, 0.24, "ink"), (-0.16, 0.80, 2.90, 0.27, "accent"), (0.34, 0.82, 3.00, 0.24, "ink"), (0.74, 0.86, 2.86, 0.21, "cream"), (0.06, 1.10, 2.72, 0.21, "ink")):
        ex.bag(g, (x, y, z), r_, mat)
    g.box((-0.70, 1.28, 2.74), (0.34, 0.26, 0.30), "card", 0.02, rot=(0.3, 0.4, 0.25))
    g.build()
    l = c.part("LightsRear", PANELS, (0, 1.7, 2.6))
    for sd in (-1, 1):
        l.box((sd * 0.62, 0.72, 3.46), (0.42, 0.15, 0.07), "ink", 0.02)
        l.box((sd * 0.71, 0.72, 3.498), (0.19, 0.105, 0.025), "rear", 0.010)
        l.box((sd * 0.52, 0.72, 3.498), (0.13, 0.105, 0.025), "blink", 0.010)
        q = 2.62
        l.box((sd * 0.86, q - 0.02, 2.915), (0.17, 0.10, 0.05), "rear", 0.015, rot=(-0.75, 0, 0))
    l.box((0, 0.72, 3.475), (0.46, 0.115, 0.02), "plate", 0.008)
    l.build()
    r = c.part("BinLift", PANELS, (0, 1.9, 2.9), (0, 1.0, 3.5))                                             # Kamm für die Tonnen
    r.box((0, 1.02, 3.535), (1.30, 0.10, 0.05), "steel", 0.012)
    for i in range(9):
        r.box((-0.56 + i * 0.14, 1.095, 3.55), (0.045, 0.08, 0.03), "steel", 0.008, seg=1)
    for sd in (-1, 1):
        r.box((sd * 0.50, 0.92, 3.515), (0.07, 0.32, 0.06), "frame", 0.014)
    r.build()

    x = c.extra("Bin", (0, 1.9, 3.5), (0, 0.4, 3.9))
    turned = shift(-0.32, 0.33, 3.92) @ Matrix.Rotation(math.pi, 4, "Y")

    def tub(q):
        ex.barrow(q, (0, 0, 0), "grass")
    stamp(x, tub, turned)
    x.build()
    x = c.extra("Sofa", (0, 4.2, 0.2), (0, 2.97, 0.1))
    y = 2.955
    x.box((0.10, y + 0.17, 0.05), (0.80, 0.24, 1.60), "car_cloth", 0.07, seg=3)
    x.box((-0.24, y + 0.40, 0.05), (0.18, 0.52, 1.60), "car_cloth", 0.08, seg=3)
    for z in (-0.74, 0.84):
        x.box((0.10, y + 0.30, z), (0.80, 0.34, 0.18), "car_cloth", 0.08, seg=3)
    x.box((0.14, y + 0.31, -0.30), (0.62, 0.13, 0.64), "accent", 0.055, rot=(0, 0.06, 0.03), seg=3)
    x.box((0.14, y + 0.31, 0.38), (0.62, 0.13, 0.64), "cream", 0.055, seg=3)
    for z in (-0.45, 0.55):
        x.box((0.05, y + 0.31, z), (1.02, 0.02, 0.035), "ink", 0.006, seg=1)
        for sd in (-1, 1):
            x.rod((0.05 + sd * 0.51, y + 0.31, z), (sd * 0.82, y + 0.0, z), 0.012, "ink", seg=6, r=0.0)
    x.build()
    x = c.extra("Broom", (1.4, 2.4, 0.4), (1.1, 1.2, 0.2))
    x.rod((1.150, 1.30, -0.72), (1.150, 1.30, 0.66), 0.017, "wood", seg=8)
    x.box((1.150, 1.30, 0.70), (0.06, 0.34, 0.07), "wood", 0.016)
    x.box((1.150, 1.30, 0.80), (0.05, 0.32, 0.14), "car_orange", 0.018)
    x.rod((1.150, 1.42, -0.62), (1.150, 1.42, 0.50), 0.016, "accent", seg=8)
    x.box((1.150, 1.42, -0.76), (0.05, 0.22, 0.30), "steel", 0.022)
    for z in (-0.40, 0.32):
        x.box((1.130, 1.36, z), (0.06, 0.20, 0.04), "ink", 0.012)
    x.build()
    finish(c, "garbage")


# --- 13. Abschleppwagen ----------------------------------------------------------------------------

def tow():
    """Abschleppwagen: Langhauber mit runden Kotflügeln, Werkzeugkästen, Ausleger mit Seil und Haken, Lichtbalken, Hubbrille.
    Zubehör: Einkaufswagen am Haken, Reifenstapel, Pylonen, Zusatzscheinwerfer."""
    screen_a, screen_b = (-1.16, 1.40), (-0.88, 2.02)
    back_a, back_b = (0.42, 1.42), (0.34, 2.02)
    s = Shell(0.97, [(-2.82, 0.52), (-2.96, 0.78), (-2.90, 1.22), screen_a, screen_b, (-0.36, 2.15), (0.28, 2.10), back_a, (0.42, 0.56)],
              [0, 0.16, 0.26, 0.14, 0.26, 0.9, 0.22, 0.3, 0], belt=1.36, sill=0.64, tumble=0.11, shoulder=0.030, nose=0.15, tail=0,
              bow=(0.24, 0), bow_from=(-1.9, 9), crown=0.055, flare=0.045, wheels=(-2.02,), wheel_r=0.43, decks=((-2.95, -1.1, 1.30),), rim=0.15, step=0.23)
    c = Car(shell=s, wheel_r=0.43, wheel_x=0.84, wheel_h=0.135, front_z=-2.02, rear_z=1.62, arch_r=0.52, floor_y=0.66, cowl=1.34,
            strut=0.46, spring_top=0.8, rim="truck", lift=1.10, rear="leaf", engine_k=0.95, handle_mat="chrome")
    c.stage = lib.Stage("SWF_Tow", "cars/tow.glb", "Tow", LAYERS)

    c.underbody(frame_x=0.38, frame_y=0.54, z1=2.86, muffler=1.3, tail=(0.62, 2.72),
                rungs=[(-2.60, 0.08), (-1.45, 0.07), (-0.4, 0.07), (0.55, 0.07), (1.05, 0.07), (2.82, 0.08)])
    p = c.part("Floor", FLOOR, (0, 1.35, 0))
    p.box((0, c.floor_y - 0.045, -0.32), (1.74, 0.05, 1.42), "lining", 0.01)
    p.box((0, c.floor_y - 0.013, -0.30), (1.62, 0.025, 1.30), "ink", 0.008)
    p.box((0, 0.98, -1.04), (1.70, 0.62, 0.03), "dark", 0.01)
    for sd in (-1, 1):
        car.arch_box(p, sd, c.front_z, 0.66, c.tunnel(c.front_z), c.wheel_r, "dark", rad=c.arch_r + 0.01, closed=False, low=0.50)
    p.build()
    c.cockpit(-0.90, -0.42)
    c.bench("SeatBench", -0.14, 1.50, back=0.66, explode=(0, 1.95, 0.10))

    door = [(-0.94, 0.64), (-0.94, 1.42), (-0.735, 1.945), (0.18, 1.975), (0.18, 0.64)]
    glass = [(-0.865, 1.44), (-0.680, 1.875), (0.105, 1.900), (0.105, 1.44)]
    panels = [("Hood", top_cut([(-0.50, -2.84), (0.50, -2.84), (0.60, -1.22), (-0.60, -1.22)], 1.12, 1.9, 0.10))]
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.80, 0.72, (0.06, 0.09), 0.08)),
               ("GlassRear", "Body", pane_cut(back_a, back_b, 0.60, 0.56, (0.07, 0.10), 0.08, depth=0.14))]
    for sd, side in SIDES:
        panels.append(("Door" + side, side_cut(door, sd, 0.08)))
        windows.append(("GlassDoor" + side, "Door" + side, side_cut(glass, sd, 0.06)))
    skin = s.carve((c.front_z,), panels, windows, arch_r=c.arch_r)
    b = c.part("Body", BODY, (0, 2.95, -0.3)).skin(skin["Body"])
    for sd in (-1, 1):
        car.arch_lip(b, s.warp, s.hw, c.front_z, c.wheel_r, c.arch_r + 0.004, sd, 0.040, "paint")          # Wulst in Wagenfarbe
        b.box((sd * 0.93, 0.56, -0.60), (0.26, 0.05, 1.42), "chrome", 0.018)                              # Trittbrett
        b.rod((sd * 0.80, 0.58, 0.46), (sd * 0.80, 2.28, 0.46), 0.052, "chrome", seg=16, r=0.012)         # Auspuffrohre hinter der Kabine
        b.rod((sd * 0.80, 2.26, 0.46), (sd * 0.80, 2.36, 0.52), 0.052, "ink", seg=16, r=0.012)
    b.build()
    for sd, side in SIDES:
        c.door("Door" + side, sd, skin, (-0.92, 1.05), 1.06, -0.84, 0.12, (0.02, 1.24), mirror=(-0.78, 1.44))
    c.windscreen(skin, screen_a, (-0.50, 0.10), 0.38)
    c.screen("GlassRear", skin, (0, 3.35, 0.35))
    h = c.part("Hood", PANELS, (0, 3.45, -0.95), (0, 1.38, -1.23), opens=(X, 0.9)).skin(skin["Hood"])
    s.pad(h, "top", (0, -2.00), (0.040, 1.42), "chrome", d=0.022, r=0.014, cuts=(1, 7))
    hit = s.at("top", 0, -2.62)[0]                                                                          # Kühlerfigur: Rückgängig-Pfeil
    ring = [hit + Vector((0, 0.13 + 0.075 * math.sin(a), 0.075 * math.cos(a))) for a in [math.radians(-60 + 270 * k / 14) for k in range(15)]]
    h.tube(ring, 0.016, "chrome", seg=8)
    h.rod(hit, hit + Vector((0, 0.07, 0)), 0.016, "chrome", seg=8)
    h.cyl(ring[-1] + Vector((0, -0.03, 0.0)), 0.040, 0.06, "chrome", r2=0.004, seg=12, r=0.0, rot=(math.pi, 0, 0))
    h.build()

    f = c.part("Front", PANELS, (0, 2.95, -1.0))
    shell_ = [(-0.31, 0.72), (0.31, 0.72), (0.32, 1.12), (0.22, 1.285), (-0.22, 1.285), (-0.32, 1.12)]                 # hoher Kühler aus Chrom
    ex.soft_prism(f, rounded(shell_, [0.05, 0.05, 0.12, 0.10, 0.10, 0.12], 4), X, Y, Z, -3.035, -2.72, "chrome", 0.028)
    f.merge(prism(rounded(lib.inset(shell_, 0.045), [0.03, 0.03, 0.09, 0.07, 0.07, 0.09], 4), X, Y, Z, -3.041, -3.0), "ink")
    for i in range(7):
        x_ = -0.216 + i * 0.072
        f.box((x_, 0.985 - 0.35 * abs(x_) * 0.18, -3.046), (0.024, 0.44 - 0.35 * abs(x_), 0.022), "chrome", 0.008, seg=1)
    for sd in (-1, 1):
        q, out = s.at("front", sd * 0.625, 1.035)
        car.lens(f, q, out, 0.118, "light", "chrome", depth=0.085, seg=26)
        s.pad(f, "front", (sd * 0.655, 0.845), (0.155, 0.065), "blink", d=0.035, r=0.026)
    f.build()
    p = c.bumper("BumperFront", 0.62, 0.20, 0.11, "chrome", 0.36, strip=None)
    c.plate(p, "front", 0.62, 0.125, 0.42)
    p.build()
    r = c.part("LightBar", PANELS, (0, 4.1, -0.1), (0, 2.15, -0.34))
    ex.light_bar(r, (0, s.at("top", 0, -0.34)[0].y - 0.005, -0.34), 1.10)
    r.build()

    # Aufbau: Riffelblech, Werkzeugkästen, Kotflügel
    w = Shell(1.02, [(0.56, 0.58), (0.56, 1.24), (2.78, 1.24), (2.78, 0.58)], [0, 0.05, 0.06, 0], belt=1.8, sill=0.62, tumble=0, shoulder=0, nose=0, tail=0.02,
              bow=(0, 0.05), crown=0, rim=0.05, flare=0.02, wheels=(1.62,), wheel_r=0.43, step=0.26)
    locker = []
    for sd, side in SIDES:
        for tag, z0, z1 in (("A", 0.62, 1.04), ("B", 2.20, 2.72)):
            locker.append(("Locker" + side + tag, side_cut([(z0, 0.68), (z0, 1.17), (z1, 1.17), (z1, 0.68)], sd, 0.03)))
    tin = w.carve((c.rear_z,), locker, (), arch_r=c.arch_r)
    repaint(tin, "paint", "paint2")
    k = c.part("Bed", BODY, (0, 2.45, 0.75)).skin(tin["Body"])
    k.box((0, 1.252, 1.67), (1.94, 0.030, 2.12), "steel", 0.010)
    for i in range(9):
        k.box((0, 1.270, 0.75 + i * 0.23), (1.80, 0.012, 0.045), "frame", 0.005, seg=1)
    for sd in (-1, 1):
        car.arch_lip(k, w.warp, w.hw, c.rear_z, c.wheel_r, c.arch_r + 0.004, sd, 0.036)
        car.arch_box(k, sd, c.rear_z, 0.66, 0.96, c.wheel_r, "dark", rad=c.arch_r + 0.01, low=0.60)
        k.tube([(sd * 0.95, 1.25, 0.66), (sd * 0.95, 1.44, 0.68), (sd * 0.95, 1.44, 2.40), (sd * 0.95, 1.25, 2.44)], 0.022, "steel", seg=8)
    k.build()
    for sd, side in SIDES:
        for tag, z in (("A", 0.83), ("B", 2.46)):
            name = "Locker" + side + tag
            d = c.part(name, PANELS, (sd * 1.15, 2.45, 0.75), (sd * 1.02, 1.17, z), opens=(X, 0.0)).skin(tin[name])
            w.pad(d, flank(sd), (z, 1.09), (0.13, 0.035), "chrome", d=0.022, r=0.012)
            w.pad(d, flank(sd), (z, 0.90), (0.26, 0.20), "paint2", d=0.010, r=0.03, cuts=(2, 1))
            d.build()

    # Kran: Bock, Ausleger mit Schere, Winde, Seil und Haken
    y0 = 1.265
    m = c.part("Mast", BODY, (0, 2.9, 0.75), (0, y0, 1.0))
    for sd in (-1, 1):
        m.rod((sd * 0.46, y0, 0.80), (sd * 0.13, y0 + 0.66, 1.18), 0.045, "accent", seg=12)
        m.rod((sd * 0.46, y0, 1.72), (sd * 0.13, y0 + 0.66, 1.18), 0.038, "accent", seg=12)
        m.box((sd * 0.46, y0 + 0.02, 0.80), (0.16, 0.045, 0.18), "frame", 0.012)
        m.box((sd * 0.46, y0 + 0.02, 1.72), (0.16, 0.045, 0.18), "frame", 0.012)
    m.cyl((0, y0 + 0.18, 0.92), 0.115, 0.46, "wood", "x", seg=20, r=0.0)                                    # Winde
    for sd in (-1, 1):
        m.cyl((sd * 0.24, y0 + 0.18, 0.92), 0.165, 0.035, "steel", "x", seg=24, r=0.008)
        m.box((sd * 0.29, y0 + 0.12, 0.92), (0.05, 0.24, 0.20), "frame", 0.014)
    m.cyl((0, y0 + 0.66, 1.18), 0.055, 0.42, "steel", "x", seg=16, r=0.010)
    m.build()
    tip = Vector((0, 2.56, 3.10))
    foot = Vector((0, y0 + 0.40, 0.96))
    j = c.part("Boom", PANELS, (0, 3.6, 1.05), foot, opens=(X, 0.5))
    d = (tip - foot).normalized()
    up = d.cross(Vector(X)).normalized()
    up = up if up.y > 0 else -up
    for sd in (-1, 1):
        a, e = foot + Vector((sd * 0.19, 0, 0)), tip + Vector((sd * 0.075, 0, 0))
        j.rod(a, e, 0.050, "accent", seg=12, r=0.012)
    for t in (0.22, 0.44, 0.66, 0.86):
        q = foot.lerp(tip, t)
        j.rod(q - Vector((0.19 - 0.115 * t, 0, 0)), q + Vector((0.19 - 0.115 * t, 0, 0)), 0.026, "accent", seg=10, r=0.0)
    j.cyl(tip + d * 0.02, 0.100, 0.055, "steel", "x", seg=22, r=0.012)                                      # Seilrolle
    j.cyl(tip + d * 0.02, 0.030, 0.24, "ink", "x", seg=12)
    for sd in (-1, 1):
        j.box(tip + Vector((sd * 0.075, 0, 0)), (0.022, 0.20, 0.24), "accent", 0.010, rot=(-0.55, 0, 0))
    j.box(tip + Vector((0, 0.12, -0.08)), (0.26, 0.05, 0.05), "rear", 0.014)
    j.build()
    e = c.part("Hook", PANELS, (0, 2.8, 2.1), tip)
    hang = tip + d * 0.02 + Vector((0, 0, 0.098))
    e.rod(Vector((0, y0 + 0.29, 0.94)), tip + d * 0.02 + up * 0.098, 0.011, "ink", seg=6, r=0.0)            # Seil von der Winde zur Rolle
    e.rod(hang, (0, 1.52, hang.z), 0.011, "ink", seg=6, r=0.0)
    e.box((0, 1.46, hang.z), (0.10, 0.17, 0.09), "car_orange", 0.030, seg=3)
    e.tube([(0, 1.40, hang.z)] + [(0, 1.265 + 0.075 * math.sin(a), hang.z + 0.075 * math.cos(a)) for a in [math.radians(90 - 250 * k / 12) for k in range(13)]], 0.024, "steel", seg=8)
    e.build()
    v = c.part("WheelLift", PANELS, (0, 1.6, 2.1), (0, 0.50, 2.8))                                          # Hubbrille, hochgeklappt
    v.box((0, 0.50, 2.72), (0.18, 0.14, 0.46), "frame", 0.025)
    v.box((0, 0.68, 2.98), (0.15, 0.50, 0.10), "accent", 0.025)
    v.box((0, 0.96, 3.00), (1.24, 0.10, 0.09), "accent", 0.025)
    for sd in (-1, 1):
        v.box((sd * 0.57, 1.12, 3.00), (0.10, 0.26, 0.09), "frame", 0.022)
        v.box((sd * 0.30, 0.96, 3.05), (0.13, 0.055, 0.012), "rear", 0.006, seg=1)
    v.build()
    l = c.part("LightsRear", PANELS, (0, 2.0, 1.75))
    for sd in (-1, 1):
        w.pad(l, "rear", (sd * 0.80, 1.06), (0.26, 0.14), "ink", d=0.012, r=0.02, cuts=(2, 1))
        w.pad(l, "rear", (sd * 0.865, 1.06), (0.105, 0.10), "rear", d=0.032, r=0.018)
        w.pad(l, "rear", (sd * 0.745, 1.06), (0.095, 0.10), "blink", d=0.032, r=0.018)
    l.box((-0.56, 0.80, 2.80), (0.44, 0.115, 0.03), "plate", 0.008)
    l.build()
    p = c.part("BumperRear", PANELS, (0, 1.6, 1.85))
    p.box((0, 0.56, 2.76), (1.86, 0.14, 0.13), "chrome", 0.040, seg=3)
    p.build()

    x = c.extra("Trolley", (0, 2.4, 3.0), (0, 1.2, 3.5))                                                  # Einkaufswagen am Haken
    q = shift(0, 0.36, hang.z - 0.09) @ Matrix.Rotation(0.60, 4, "X")

    def basket(p_):
        lo, hi = 0.40, 0.80
        ring_ = [(-0.24, -0.38), (0.24, -0.38), (0.27, 0.36), (-0.27, 0.36)]
        for y_, k_ in ((lo, 0.84), (lo + 0.13, 0.89), (lo + 0.27, 0.95), (hi, 1.0)):
            pts = [(a * k_, y_, b_ * k_) for a, b_ in ring_]
            p_.tube(pts + [pts[0]], 0.009, "steel", seg=5)
        for a, b_ in ((0, 1), (1, 2), (2, 3), (3, 0)):
            for t in (0.0, 0.2, 0.4, 0.6, 0.8):
                u_, v_ = ring_[a], ring_[b_]
                x_, z_ = u_[0] + (v_[0] - u_[0]) * t, u_[1] + (v_[1] - u_[1]) * t
                p_.rod((x_ * 0.84, lo, z_ * 0.84), (x_, hi, z_), 0.006, "steel", seg=4, r=0.0)
        for i in range(6):
            p_.rod((-0.20 + i * 0.08, lo, -0.32), (-0.20 + i * 0.08, lo, 0.30), 0.006, "steel", seg=4, r=0.0)
        for sd in (-1, 1):
            p_.tube([(sd * 0.21, 0.11, -0.30), (sd * 0.21, 0.13, 0.28), (sd * 0.22, 0.40, 0.33), (sd * 0.25, 0.92, 0.44)], 0.014, "steel", seg=6)
            for z_ in (-0.30, 0.26):
                p_.cyl((sd * 0.21, 0.055, z_), 0.055, 0.03, "tire", "x", seg=14, r=0.008)
        p_.rod((-0.27, 0.92, 0.44), (0.27, 0.92, 0.44), 0.022, "rear", seg=10)
    stamp(x, basket, q)
    x.build()
    x = c.extra("Tires", (0, 3.4, 0.6), (0, y0, 2.2))
    for i in range(3):
        o = Vector((-0.62 + 0.02 * i, y0 + 0.095 + i * 0.185, 2.12 + 0.015 * (-1) ** i))
        stamp(x, lambda p_: car.tire(p_, (0, 0, 0), 1, 0.30, 0.09, 22), Matrix.Translation(o) @ Matrix.Rotation(math.pi * 0.5, 4, "Z"))
    x.build()
    x = c.extra("Cones", (0, 3.4, 0.6), (0.6, y0, 2.2))
    for i in range(3):
        ex.cone(x, (0.62, y0 + 0.015 + i * 0.105, 2.10), 0.44)
    ex.cone(x, (0.66, y0 + 0.015, 0.98), 0.44)
    x.build()
    x = c.extra("Spots", (0, 3.8, -0.9), (0, 2.2, -0.66))
    top = s.at("top", 0, -0.66)[0].y
    ex.spots(x, (-0.42, -0.14, 0.14, 0.42), top + 0.045, -0.70, 0.066, 0.07)
    x.build()
    finish(c, "tow")


BUILDERS = {"wagon": wagon, "camper": camper, "finback": finback, "robotaxi": robotaxi, "garbage": garbage, "tow": tow}
