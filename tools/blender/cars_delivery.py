"""Der Postvan von Parcel Panda: rundlicher Kastenwagen mit Panda-Gesicht, Schiebetür rechts und Paketregal.
Die Schiebetür ist im Verkehrsmodell ein eigenes Netz („Door“), damit der Bote sie öffnen kann."""

import math

import car_extras as ex
import car_parts as car
import swf_lib as lib
from car_kit import Car, finish, rows
from car_parts import (BODY, CABIN, FLOOR, LAYERS, PANELS, CarPart, Shell, back_cut, pane_cut, side_cut)
from swf_lib import X, Y

SIDES = ((-1, "L"), (1, "R"))


def flank(sd):
    return "left" if sd < 0 else "right"


def carton(p, at, size, turn=0.0, tape="tape"):
    """Päckchen mit Klebeband und Adresszettel, at = Mitte der Unterseite."""
    x, y, z = at
    w, h, d = size
    p.box((x, y + h * 0.5, z), size, "card", 0.012, rot=(0, turn, 0))
    p.box((x, y + h * 0.5, z), (w * 0.16, h + 0.006, d + 0.006), tape, 0.003, rot=(0, turn, 0), seg=1)
    side = 1.0 if x < 0 else -1.0
    c, s = math.cos(turn), math.sin(turn)
    off = (side * (w * 0.5 + 0.002), d * 0.26)
    p.box((x + off[0] * c + off[1] * s, y + h * 0.55, z - off[0] * s + off[1] * c), (0.004, h * 0.32, d * 0.26), "white", 0.001, rot=(0, turn, 0), seg=1)


def postvan():
    screen_a, screen_b = (-2.40, 1.26), (-2.06, 2.00)
    s = Shell(1.0, [(-2.34, 0.44), (-2.48, 0.76), screen_a, screen_b, (-1.62, 2.38), (2.34, 2.42), (2.50, 2.24), (2.54, 0.78), (2.46, 0.44)],
              [0, 0.22, 0.46, 0.40, 0.42, 0.20, 0.16, 0.14, 0], belt=1.20, sill=0.52, tumble=0.075, shoulder=0.020, nose=0.085, tail=0.030,
              bow=(0.24, 0.06), bow_from=(-1.6, 2.0), crown=0.045, flare=0.022, wheels=(-1.42, 1.56), wheel_r=0.36, rim=0.15, step=0.24, lines=(1.14,))
    c = Car(shell=s, wheel_r=0.36, wheel_x=0.84, wheel_h=0.11, front_z=-1.42, rear_z=1.56, arch_r=0.435, floor_y=0.56, cowl=1.21,
            strut=0.40, spring_top=0.72, rim="steel", lift=1.02, engine_k=0.80)
    c.stage = lib.Stage("SWF_Postvan", "cars/postvan.glb", "Postvan", LAYERS)

    c.underbody(frame_y=0.40, engine_z=-1.95, engine_y=0.60, muffler=0.5, tail=(0.55, None))
    f = c.floor(-2.12, 2.40, "ink", low=0.42)
    f.build()
    c.cockpit(-2.04, -0.44, 0.76)
    c.seat("SeatL", -0.44, -1.20, back=0.70)

    # Laderaum: Regal links voller Päckchen, Stapel hinten rechts, Sackkarre an der Trennwand
    k = c.part("Shelves", CABIN, (-0.45, 1.95, 0.0), (-0.62, c.floor_y, 0.6))
    for y in (0.62, 1.10, 1.58):
        k.box((-0.64, y, 0.86), (0.42, 0.025, 2.72), "wood", 0.006, seg=1)
        k.box((-0.435, y + 0.025, 0.86), (0.018, 0.07, 2.72), "steel", 0.005, seg=1)
    for z in (-0.48, 0.42, 1.32, 2.20):
        for x in (-0.44, -0.80):
            k.box((x, 1.24, z), (0.03, 1.34, 0.03), "steel", 0.006, seg=1)
    k.build()
    k = c.part("Parcels", CABIN, (0.1, 2.55, 0.5), (0, c.floor_y, 0.9))
    rowsets = (
        (0.635, ((-0.24, 0.30, 0.26, 0.34, 0.05), (0.13, 0.26, 0.20, 0.28, -0.08), (0.66, 0.32, 0.30, 0.36, 0.0), (1.08, 0.28, 0.22, 0.30, 0.10), (1.62, 0.32, 0.34, 0.40, 0.0), (2.0, 0.26, 0.20, 0.22, 0.0))),
        (1.115, ((-0.20, 0.28, 0.22, 0.40, 0.0), (0.22, 0.24, 0.30, 0.26, 0.12), (0.62, 0.30, 0.18, 0.26, 0.0), (1.02, 0.32, 0.30, 0.38, -0.05), (1.54, 0.26, 0.24, 0.26, 0.0), (1.92, 0.30, 0.28, 0.34, 0.08))),
        (1.595, ((-0.26, 0.24, 0.18, 0.24, 0.0), (0.12, 0.30, 0.26, 0.34, 0.06), (0.74, 0.28, 0.32, 0.36, 0.0), (1.12, 0.22, 0.16, 0.22, 0.1), (1.70, 0.30, 0.24, 0.46, 0.0))),
    )
    for y, row in rowsets:
        for i, (z, w, h, d, turn) in enumerate(row):
            carton(k, (-0.63, y, z), (w, h, d), turn, "accent" if i % 3 == 1 else "tape")
    for at, size, turn in (((0.52, 0.575, 1.96), (0.56, 0.44, 0.52), 0.0), ((0.50, 1.017, 1.94), (0.46, 0.34, 0.42), 0.14), ((0.55, 1.36, 1.99), (0.32, 0.22, 0.30), -0.1),
                           ((0.60, 0.575, 1.34), (0.42, 0.36, 0.46), 0.06), ((0.62, 0.937, 1.36), (0.34, 0.24, 0.32), -0.12)):
        carton(k, at, size, turn)
    k.build()
    t = c.part("HandTruck", CABIN, (0.5, 2.3, -0.4), (0.1, c.floor_y, -0.62))                              # Sackkarre
    for sd in (-1, 1):
        t.tube([(0.02 + sd * 0.15, 0.66, -0.70), (0.02 + sd * 0.15, 1.62, -0.74), (0.02 + sd * 0.09, 1.74, -0.70)], 0.014, "car_orange", seg=8)
        t.cyl((0.02 + sd * 0.20, 0.655, -0.74), 0.085, 0.045, "tire", "x", seg=18, r=0.012)
    for y in (0.86, 1.14, 1.42):
        t.rod((-0.13, y, -0.71), (0.17, y, -0.71), 0.010, "car_orange", seg=8, r=0.0)
    t.box((0.02, 0.60, -0.60), (0.36, 0.014, 0.22), "steel", 0.005, seg=1)
    t.build()

    door = [(-1.96, 0.52), (-1.96, 1.28), (-1.78, 1.94), (-0.90, 1.98), (-0.90, 0.52)]
    slide = [(-0.84, 0.52), (-0.84, 2.12), (0.34, 2.12), (0.34, 0.52)]
    glass_d = [(-1.875, 1.25), (-1.71, 1.865), (-0.965, 1.885), (-0.965, 1.25)]
    panels = [("DoorSlide", side_cut(slide, 1, 0.17))]
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.87, 0.78, (0.05, 0.05), 0.16, depth=0.36))]
    for sd, side in SIDES:
        panels.append(("Door" + side, side_cut(door, sd, 0.12)))
        windows.append(("GlassDoor" + side, "Door" + side, side_cut(glass_d, sd, 0.10)))
        a, b = sorted((sd * 0.012, sd * 0.800))
        panels.append(("DoorBack" + side, back_cut([(a, 0.70), (b, 0.70), (b, 2.18), (a, 2.18)], 2.1, 3.1, 0.07)))
        a, b = sorted((sd * 0.13, sd * 0.68))
        windows.append(("GlassBack" + side, "DoorBack" + side, back_cut([(a, 1.46), (b, 1.46), (b, 1.98), (a, 1.98)], 2.1, 3.1, 0.11)))
    skin = s.carve((c.front_z, c.rear_z), panels, windows, arch_r=c.arch_r, openings=[])
    b = c.body(skin)
    s.pad(b, "left", (2.10, 0.98), (0.17, 0.17), "trim", d=0.012, r=0.05, cuts=(2, 2))                     # Tankklappe
    b.build()
    for sd, side in SIDES:
        c.door("Door" + side, sd, skin, (-1.93, 0.98), 0.90, -1.84, -0.98, (-1.04, 1.12), mirror=None)
        m = c.part("Mirror" + side, PANELS, (sd * 1.0, 2.8, -0.9))
        q = s.at("right", -1.94, 1.32)[0]
        m.tube([(sd * (q.x - 0.03), 1.30, -1.96), (sd * (q.x + 0.12), 1.38, -2.06), (sd * (q.x + 0.15), 1.50, -2.09)], 0.015, "ink", seg=8)
        m.box((sd * (q.x + 0.15), 1.64, -2.09), (0.15, 0.27, 0.075), "ink", 0.035, seg=3)
        m.box((sd * (q.x + 0.15), 1.64, -2.048), (0.115, 0.22, 0.008), "steel", 0.003, seg=1)
        m.build()
        g = c.part("DoorBack" + side, PANELS, (sd * 0.75, 2.95, 1.30), (sd * 0.80, 1.4, 2.50), opens=(Y, -sd * 1.7)).skin(skin["DoorBack" + side])
        s.pad(g, "rear", (sd * 0.105, 1.24), (0.045, 0.24), "ink", d=0.026, r=0.014)
        for y in (0.86, 1.30, 2.08):
            s.pad(g, "rear", (sd * 0.775, y), (0.045, 0.09), "ink", d=0.020, r=0.010, seg=1)
        if sd > 0:
            c.plate(g, "rear", 0.90, 0.012, x=0.40)
        g.build()
        CarPart("GlassBack" + side, PANELS, (0, 0, 0.35), (sd * 0.80, 1.4, 2.50), parent="DoorBack" + side).skin(skin["GlassBack" + side]).build()
    d = c.part("DoorSlide", PANELS, (1.25, 2.95, 0.35), (s.side_x(1.0, 0.3), 1.0, 0.3), opens=(Y, -0.9)).skin(skin["DoorSlide"])
    s.pad(d, "right", (-0.70, 1.12), (0.17, 0.036), "ink", d=0.032, sink=0.0, r=0.013)
    d.box((s.side_x(1.0, -0.25) - 0.075, 0.98, -0.25), (0.024, 0.62, 0.98), "lining", 0.012)                # Innenverkleidung
    d.build()
    r = c.part("Rail", PANELS, (1.0, 2.95, 0.6))
    s.pad(r, "right", (1.10, 1.22), (1.40, 0.034), "ink", d=0.012, r=0.008, cuts=(4, 1), seg=1)
    for sd in (-1, 1):                                                                                       # Rammleiste und Trittstufe
        s.pad(r, flank(sd), (0.42 if sd < 0 else 1.02, 0.80), (1.36 if sd < 0 else 0.26, 0.075), "trim", d=0.018, r=0.020, cuts=(4, 1))
    r.box((0.90, 0.40, -0.26), (0.22, 0.035, 0.86), "steel", 0.010)
    r.build()
    c.steep_screen(skin, (-0.60, 0.12), (1.275, 1.52), 0.42, (0, 3.05, -1.3))

    # Panda-Gesicht: dunkle Augenflecken um die Scheinwerfer, Nase, Ohren auf dem Dach
    f = c.part("Front", PANELS, (0, 2.95, -1.0))
    for sd in (-1, 1):
        ex.panel(f, s, "front", (sd * 0.585, 0.925), (0.40, 0.33), 0.16, "ink", 0.014, cuts=(5, 4))
        q, out = s.at("front", sd * 0.575, 0.930)
        car.lens(f, q, out, 0.112, "light", "chrome", depth=0.075, seg=26)
        s.pad(f, "front", (sd * 0.840, 0.930), (0.058, 0.130), "blink", d=0.026, r=0.026)
    ex.panel(f, s, "front", (0, 0.975), (0.210, 0.125), 0.055, "ink", 0.030, cuts=(3, 2))                     # Nase
    s.pad(f, "front", (0, 0.875), (0.020, 0.075), "ink", d=0.012, r=0.008, seg=1)
    rows(f, s, "front", 0, (0.790, 0.760), (0.46, 0.012), "ink", 0.016, 0.004)
    f.build()
    e = c.part("Ears", PANELS, (0, 3.7, -0.5), (0, 2.36, -1.45))
    for sd in (-1, 1):
        e.cyl((sd * 0.62, 2.420, -1.42), 0.205, 0.12, "ink", "z", seg=26, r=0.055)
        e.cyl((sd * 0.62, 2.425, -1.488), 0.115, 0.020, "paint2", "z", seg=22, r=0.008)
    e.build()
    r = c.part("Roof", PANELS, (0, 3.9, 0.3))
    r.box((0, 2.460, 0.95), (0.44, 0.075, 0.44), "trim", 0.035, seg=3)                                      # Dachlüfter
    for z in (-0.40, 1.75):
        r.box((0, 2.440, z), (1.30, 0.022, 0.05), "trim", 0.010, seg=1)
    r.build()
    l = c.part("LightsRear", PANELS, (0, 2.95, 1.0))
    for sd in (-1, 1):
        s.pad(l, "rear", (sd * 0.895, 1.10), (0.100, 0.46), "ink", d=0.012, r=0.045, cuts=(1, 3))
        s.pad(l, "rear", (sd * 0.895, 1.195), (0.074, 0.210), "rear", d=0.030, r=0.034, cuts=(1, 2))
        s.pad(l, "rear", (sd * 0.895, 0.985), (0.074, 0.130), "blink", d=0.030, r=0.034)
        s.pad(l, "rear", (sd * 0.55, 2.300), (0.16, 0.035), "rear", d=0.016, r=0.012, seg=1)
    l.build()
    p = c.bumper("BumperFront", 0.60, 0.17, 0.08, "ink", 0.42, strip=None)
    c.plate(p, "front", 0.60, 0.086, 0.42)
    p.build()
    p = c.bumper("BumperRear", 0.58, 0.17, 0.08, "ink", 0.42, front=False, strip=None)
    p.box((0, 0.675, 2.60), (1.20, 0.014, 0.11), "steel", 0.005, seg=1)
    p.build()
    finish(c, "postvan", ("DoorSlide",))


BUILDERS = {"postvan": postvan}
