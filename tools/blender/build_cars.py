"""Die Fahrzeuge des Straßenverkehrs in Modulen (Blender 4.2+/5.x), Machart wie der Van.

Hier stehen Kleinwagen, Limousine, Geländewagen, Roadster, Pickup, Transporter und Stadtbus; Kombi, Camper,
Heckflossen-Coupé, Robotaxi, Müllwagen und Abschleppwagen stehen in cars_special.py. Je Typ entstehen zwei Dateien unter assets/models/cars/:
  <typ>.glb       alle Bauteile einzeln, Ursprung am Gelenk, Ebenen und Explosionsweg wie beim Van
                  (Regler „explosion“ am Wurzel-Empty)
  <typ>_lod.glb   für den Verkehr zusammengefasst: „Near“ (nur, was man von außen sieht; ein Material
                  plus Glas) und „Far“ (grob, samt Rädern, ein Material)
Dazu wheels.glb mit den Felgenarten. Im Verkehrsmodell steht die Farbe nicht als Material, sondern
als Platz in der UV-Koordinate (Liste „slots“ in den Extras); so bleibt ein Auto bei wenigen Draw
Calls, und den Lack mischt der Shader (vehicles/cars/car_paint.gdshader).

Aufruf: blender -b --factory-startup -P tools/blender/build_cars.py -- [--only typ,typ] [--preview <ordner>]

Konventionen (Godot-Koordinaten): Y oben, -Z vorne, Y = 0 ist der Boden in Ruhelage, Fahrer links.
"""

import importlib
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import car_parts as car

importlib.reload(car)
import car_kit

importlib.reload(car_kit)
import car_extras as ex

importlib.reload(ex)
import cars_special

importlib.reload(cars_special)
import cars_delivery

importlib.reload(cars_delivery)
from car_kit import Car, bed_shell, finish, rims, rows
from car_parts import (BODY, CABIN, CHASSIS, FLOOR, LAYERS, PANELS, SUSPENSION, WHEELS, CarPart, Shell, back_cut, pane_cut,
                       rect, scaled, shift, side_cut, stamp, top_cut)
from swf_lib import MATS, X, Y, Z, inset, mirror, prism, rounded, smooth

lib.SOLVER = "MANIFOLD"


# --- 1. Kleinwagen ---------------------------------------------------------------------------------

def compact():
    """Kugeliger Stadtflitzer: kurze Haube, rundes Dach, große Kulleraugen."""
    screen_a, screen_b = (-0.98, 0.98), (-0.42, 1.61)
    back_a, back_b = (1.60, 0.98), (1.14, 1.58)
    s = Shell(0.84, [(-1.64, 0.28), (-1.73, 0.56), (-1.58, 0.88), screen_a, screen_b, (0.35, 1.70), back_b, back_a, (1.72, 0.60), (1.64, 0.28)],
              [0, 0.20, 0.22, 0.12, 0.30, 1.0, 0.40, 0.22, 0.16, 0], belt=0.96, sill=0.37, tumble=0.17, shoulder=0.035, nose=0.12, tail=0.10,
              bow=(0.20, 0.14), flare=0.045, wheels=(-1.12, 1.14), wheel_r=0.31, decks=((-1.7, -0.95, 0.92),), rim=0.14)
    c = Car(shell=s, wheel_r=0.31, wheel_x=0.70, wheel_h=0.095, front_z=-1.12, rear_z=1.14, arch_r=0.385, floor_y=0.34, cowl=0.93,
            strut=0.42, spring_top=0.56, rim="disc", lift=0.86, engine_k=0.72)
    c.stage = lib.Stage("SWF_Compact", "cars/compact.glb", "Compact", LAYERS)

    c.underbody(frame_y=0.27, tail=(0.42, None), muffler=0.62)
    c.floor(-0.86, 1.42).build()
    c.cockpit(-0.70, -0.36)
    c.seat("SeatL", -0.36, 0.13)
    c.seat("SeatR", 0.36, 0.13)
    c.bench("SeatRear", 0.86, 1.10, 0.40, back=0.46)

    door = [(-0.66, 0.37), (-0.66, 1.00), (-0.30, 1.50), (0.40, 1.53), (0.40, 0.37)]
    glass = [(-0.575, 1.01), (-0.255, 1.445), (0.325, 1.465), (0.325, 1.01)]
    quarter = [(0.49, 1.01), (0.49, 1.465), (0.90, 1.435), (1.22, 1.01)]
    panels = [("Roof", top_cut(rect(0.47, -0.22, 0.86), 1.35, 2.2, 0.16)),
              ("Hood", top_cut([(-0.60, -3), (0.60, -3), (0.60, -1.02), (-0.60, -1.02)], 0.735, 1.6, 0.10)),
              ("Tailgate", back_cut([(-0.60, 0.62), (0.60, 0.62), (0.50, 1.50), (-0.50, 1.50)], 1.02, 2.5, 0.12))]
    windows = [("GlassTailgate", "Tailgate", pane_cut(back_a, back_b, 0.47, 0.41, (0.07, 0.10), 0.10))]
    for sd, side in ((-1, "L"), (1, "R")):
        panels.append(("Door" + side, side_cut(door, sd, 0.12)))
        windows += [("GlassDoor" + side, "Door" + side, side_cut(glass, sd, 0.09)), ("GlassSide" + side, "Body", side_cut(quarter, sd, 0.10))]
    windows.append(("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.68, 0.58, (0.07, 0.10), 0.12)))
    skin = s.carve((c.front_z, c.rear_z), panels, windows, arch_r=c.arch_r)

    b = c.body(skin)
    s.pad(b, "left", (0.72, 0.80), (0.15, 0.15), "paint", d=0.010, r=0.05, cuts=(3, 3))                   # Tankklappe
    b.build()
    for sd, side in ((-1, "L"), (1, "R")):
        c.door("Door" + side, sd, skin, (-0.64, 0.80), 0.66, -0.55, 0.34, (0.26, 0.855), mirror=(-0.46, 1.02))
        c.screen("GlassSide" + side, skin, (sd * 1.0, 2.95, 0.3))
    r = c.part("Roof", PANELS, (0, 3.95, 0)).skin(skin["Roof"])
    top = s.at("top", 0.0, 1.05)[0]
    r.build()
    a = c.part("Antenna", PANELS, (0, 4.4, 0.2), top)
    a.cyl(top + Vector((0, 0.01, 0)), 0.026, 0.03, "ink")
    a.rod(top, top + Vector((0, 0.26, 0.16)), 0.007, "ink", seg=8, r=0.0)
    a.rod(top + Vector((0, 0.248, 0.153)), top + Vector((0, 0.282, 0.174)), 0.020, "rear", seg=10, r=0.009)
    a.build()
    h = c.part("Hood", PANELS, (0, 3.45, -0.75), (0, 0.94, -1.03), opens=(X, 0.9)).skin(skin["Hood"])
    h.build()
    g = c.part("Tailgate", PANELS, (0, 2.95, 1.10), (0, 1.52, 1.12), opens=(X, -1.3)).skin(skin["Tailgate"])
    s.pad(g, "rear", (0, 0.885), (0.30, 0.045), "chrome", d=0.028, r=0.016)
    c.plate(g, "rear", 0.745, 0.012)
    s.pad(g, "rear", (0, 1.475), (0.22, 0.025), "rear", d=0.02, r=0.01)
    hit = s.at("rear", 0, 1.045)[0]
    g.cyl(hit + Vector((0, 0, 0.012)), 0.020, 0.03, "ink", "z", seg=12, r=0.004)
    g.rod(hit + Vector((0, 0, 0.026)), s.at("rear", 0.30, 1.10)[0] + Vector((0, 0, 0.02)), 0.008, "ink", seg=8, r=0.0)
    g.build()
    CarPart("GlassTailgate", PANELS, (0, 0, 0.35), (0, 1.52, 1.12), parent="Tailgate").skin(skin["GlassTailgate"]).build()
    c.windscreen(skin, screen_a, (-0.40, 0.08), 0.34)

    f = c.part("Front", PANELS, (0, 2.95, -0.95))
    s.pad(f, "front", (0, 0.565), (0.40, 0.085), "ink", d=0.012, r=0.03, cuts=(6, 1))
    s.pad(f, "front", (0, 0.565), (0.36, 0.018), "chrome", d=0.022, r=0.008, cuts=(6, 1))
    s.pad(f, "front", (0, 0.685), (0.085, 0.085), "accent", d=0.018, r=0.03)
    for sd in (-1, 1):
        q, out = s.at("front", sd * 0.515, 0.665)
        car.lens(f, q + Vector((0, 0, -0.008)), out, 0.140, "light", depth=0.075, seg=28)
        q, out = s.at("front", sd * 0.285, 0.565)
        car.lens(f, q, out, 0.040, "blink", depth=0.03)
    f.build()
    l = c.part("LightsRear", PANELS, (0, 2.95, 0.70))
    for sd in (-1, 1):
        for y, r_, mat in ((0.86, 0.075, "rear"), (0.71, 0.060, "blink")):
            q, out = s.at("rear", sd * 0.655, y)
            car.lens(l, q, out, r_, mat, "chrome", depth=0.035)
    l.build()
    p = c.bumper("BumperFront", 0.42, 0.12, 0.05, strip=None, reach=0.45)
    c.plate(p, "front", 0.42, 0.052, 0.34)
    p.build()
    p = c.bumper("BumperRear", 0.45, 0.12, 0.05, strip=None, front=False, reach=0.45)
    p.build()

    top = s.at("top", 0, 0.16)[0]
    x = c.extra("RoofSign", (0, 4.6, 0), top)                                                              # Lieferdienst oder Fahrschule
    ex.roof_sign(x, top + Vector((0, 0, 0)), 0.50, 0.20)
    x.build()
    x = c.extra("Surfboard", (0, 4.6, 0), (0, 1.72, 0.3))
    ex.bars(x, (0.02, 0.72), 1.765, 0.50, foot=0.09)
    ex.surfboard(x, (0.02, 1.785, 0.42), 1.90, 0.46, "white", "accent", 0.02)
    for z in (0.02, 0.72):
        x.box((0.02, 1.842, z), (0.50, 0.012, 0.035), "ink", 0.004, seg=1)
    x.build()
    x = c.extra("Wing", (0, 3.9, 1.4), (0, 1.55, 1.2))                                                     # Flügel, der mehr kostet als das Auto
    hit = s.at("top", 0, 1.06)[0]
    ex.wing(x, hit + Vector((0, -0.01, 0.06)), 1.24, 0.24)
    x.build()
    x = c.extra("Hitch", (0, 1.9, 1.7), (0, 0.32, 1.73))
    ex.hitch(x, 0.32, 1.74)
    x.build()
    finish(c, "compact")


# --- 2. Limousine ----------------------------------------------------------------------------------

def sedan():
    """Klassische Stufenheck-Limousine: vier Türen, Chromleisten, Doppelscheinwerfer. Taxischild als Zubehör."""
    screen_a, screen_b = (-1.06, 0.97), (-0.46, 1.54)
    back_a, back_b = (1.46, 1.02), (0.94, 1.53)
    s = Shell(0.90, [(-2.24, 0.30), (-2.35, 0.58), (-2.27, 0.84), screen_a, screen_b, (0.26, 1.62), back_b, back_a, (2.24, 0.97), (2.35, 0.66), (2.26, 0.30)],
              [0, 0.16, 0.15, 0.14, 0.28, 1.0, 0.30, 0.18, 0.13, 0.15, 0], belt=0.96, sill=0.39, tumble=0.16, shoulder=0.03, nose=0.08, tail=0.07,
              bow=(0.13, 0.10), bow_from=(-1.1, 1.5), flare=0.028, wheels=(-1.46, 1.40), wheel_r=0.335, decks=((-2.4, -1.0, 0.92), (1.5, 2.4, 0.98)), rim=0.11,
              step=0.21, lines=(0.76,))
    c = Car(shell=s, wheel_r=0.335, wheel_x=0.755, wheel_h=0.105, front_z=-1.46, rear_z=1.40, arch_r=0.405, floor_y=0.33, cowl=0.93,
            strut=0.42, spring_top=0.60, rim="spoke", lift=0.85)
    c.stage = lib.Stage("SWF_Sedan", "cars/sedan.glb", "Sedan", LAYERS)

    c.underbody(frame_y=0.28, tail=(0.48, None))
    c.floor(-0.98, 1.62).build()
    c.cockpit(-0.80, -0.38)
    c.seat("SeatL", -0.38, 0.02)
    c.seat("SeatR", 0.38, 0.02)
    c.bench("SeatRear", 0.86, 1.30, back=0.56)

    front = [(-0.80, 0.39), (-0.80, 0.99), (-0.42, 1.465), (0.215, 1.475), (0.215, 0.39)]
    rear = [(0.235, 0.39), (0.235, 1.475), (0.83, 1.455), (1.15, 1.01), (1.09, 0.78), (0.94, 0.39)]
    glass_f = [(-0.71, 1.015), (-0.385, 1.40), (0.155, 1.41), (0.155, 1.015)]
    glass_r = [(0.30, 1.015), (0.30, 1.41), (0.785, 1.39), (1.05, 1.015)]
    panels = [("Hood", top_cut([(-0.66, -3), (0.66, -3), (0.66, -1.13), (-0.66, -1.13)], 0.775, 1.6, 0.10)),
              ("Trunk", top_cut([(-0.62, 1.56), (0.62, 1.56), (0.62, 3), (-0.62, 3)], 0.70, 1.6, 0.10))]
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.73, 0.62, (0.06, 0.09), 0.10)),
               ("GlassRear", "Body", pane_cut(back_a, back_b, 0.68, 0.58, (0.06, 0.09), 0.10))]
    for sd, side in ((-1, "L"), (1, "R")):
        panels += [("Door" + side, side_cut(front, sd, 0.08)), ("DoorRear" + side, side_cut(rear, sd, 0.08))]
        windows += [("GlassDoor" + side, "Door" + side, side_cut(glass_f, sd, 0.06)), ("GlassDoorRear" + side, "DoorRear" + side, side_cut(glass_r, sd, 0.06))]
    skin = s.carve((c.front_z, c.rear_z), panels, windows, arch_r=c.arch_r)

    b = c.body(skin)
    for side in ("left", "right"):
        s.pad(b, side, (-0.935, 0.70), (0.235, 0.030), "chrome", d=0.016, r=0.008, seg=1)
        s.pad(b, side, (2.02, 0.70), (0.42, 0.030), "chrome", d=0.016, r=0.008, cuts=(2, 1), seg=1)
    s.pad(b, "right", (1.98, 0.82), (0.15, 0.12), "paint", d=0.012, r=0.04, cuts=(3, 3))                  # Tankklappe
    b.build()
    for sd, side in ((-1, "L"), (1, "R")):
        strip = (0.70, 0.030, "chrome")
        c.door("Door" + side, sd, skin, (-0.78, 0.80), 0.66, -0.70, 0.17, (0.08, 0.865), mirror=(-0.60, 1.01), strip=strip)
        c.door("DoorRear" + side, sd, skin, (0.25, 0.80), 0.66, 0.29, 0.98, (1.02, 0.865), strip=strip, explode=(1.25, 2.95, 0.45))
    c.windscreen(skin, screen_a, (-0.44, 0.08), 0.36)
    c.screen("GlassRear", skin, (0, 3.35, 0.95))

    h = c.part("Hood", PANELS, (0, 3.45, -0.95), (0, 0.96, -1.14), opens=(X, 0.9)).skin(skin["Hood"])
    for sd in (-1, 1):
        h.bead(sd * 0.30, -2.18, -1.24, 0.010, "paint", steps=8)
    s.pad(h, "top", (0, -1.72), (0.026, 0.86), "chrome", d=0.012, r=0.006, cuts=(1, 4), seg=1)
    q = s.at("top", 0, -2.17)[0]
    h.box(q + Vector((0, 0.03, 0)), (0.022, 0.06, 0.09), "chrome", 0.009)                                 # Kühlerfigur
    h.build()
    t = c.part("Trunk", PANELS, (0, 3.35, 1.25), (0, 1.03, 1.58), opens=(X, -0.95)).skin(skin["Trunk"])
    s.pad(t, "rear", (0, 0.915), (0.34, 0.035), "chrome", d=0.022, r=0.012)
    c.plate(t, "rear", 0.80, 0.012)
    t.build()

    f = c.part("Front", PANELS, (0, 2.95, -1.0))
    s.pad(f, "front", (0, 0.655), (0.70, 0.185), "chrome", d=0.022, r=0.03, cuts=(6, 1))
    s.pad(f, "front", (0, 0.655), (0.64, 0.135), "ink", d=0.026, r=0.02, cuts=(6, 1), seg=1)
    for k in range(3):
        s.pad(f, "front", (0, 0.615 + k * 0.040), (0.62, 0.013), "chrome", d=0.034, r=0.004, cuts=(6, 1), seg=1)
    for sd in (-1, 1):
        s.pad(f, "front", (sd * 0.585, 0.655), (0.42, 0.205), "chrome", d=0.016, r=0.05, cuts=(4, 1))
        for x, r_ in ((0.685, 0.088), (0.475, 0.082)):
            q, out = s.at("front", sd * x, 0.655)
            car.lens(f, q, out, r_, "light", "trim", depth=0.058, seg=20)
        s.pad(f, "front", (sd * 0.56, 0.525), (0.24, 0.036), "blink", d=0.022, r=0.014, cuts=(3, 1))
    f.build()
    l = c.part("LightsRear", PANELS, (0, 2.95, 1.0))
    for sd in (-1, 1):
        s.pad(l, "rear", (sd * 0.655, 0.80), (0.30, 0.175), "chrome", d=0.016, r=0.04, cuts=(3, 1))
        s.pad(l, "rear", (sd * 0.655, 0.823), (0.255, 0.085), "rear", d=0.036, r=0.025, cuts=(3, 1))
        s.pad(l, "rear", (sd * 0.655, 0.745), (0.255, 0.040), "blink", d=0.034, r=0.014, cuts=(3, 1))
    l.build()
    p = c.bumper("BumperFront", 0.43, 0.13, 0.07, "chrome", 0.40)
    c.plate(p, "front", 0.43, 0.082, 0.40)
    p.build()
    c.bumper("BumperRear", 0.46, 0.13, 0.07, "chrome", 0.40, front=False).build()

    top = s.at("top", 0, 0.08)[0]
    x = c.extra("TaxiSign", (0, 4.3, 0), top)
    x.box(top + Vector((0, 0.012, 0)), (0.44, 0.035, 0.17), "ink", 0.014)
    x.box(top + Vector((0, 0.105, 0)), (0.40, 0.16, 0.13), "sign", 0.045, seg=3)
    x.build()

    x = c.extra("Mattress", (0, 4.4, 0.2), (0, 1.66, 0.3))                                                 # Umzug in Eigenregie
    ex.mattress(x, (0, 1.645, 0.34), 1.14, 1.72)
    for z in (0.07, 0.75):
        for sd in (-1, 1):
            x.rod((sd * 0.575, 1.73, z), (sd * 0.72, 1.43, z), 0.011, "ink", seg=6, r=0.0)
    x.build()
    x = c.extra("Spoiler", (0, 3.6, 1.6), (0, 1.0, 2.1))
    a, b_ = s.at("top", 0.52, 2.12)[0], s.at("top", 0, 2.12)[0]
    foil = rounded([(-0.13, 0.085), (0.13, 0.125), (0.14, 0.150), (-0.11, 0.125)], [0.012, 0.004, 0.004, 0.02], 3)
    x.merge(prism(foil, Z, Y, X, -0.70, 0.70, (0, a.y, 2.12)), "paint")
    for sd in (-1, 1):
        x.box((sd * 0.52, a.y + 0.05, 2.12), (0.05, 0.13, 0.15), "ink", 0.014)
    x.build()
    x = c.extra("Hitch", (0, 1.9, 1.9), (0, 0.33, 2.35))
    ex.hitch(x, 0.33, 2.37)
    x.build()
    finish(c, "sedan")


# --- 3. Geländewagen -------------------------------------------------------------------------------

def suv():
    """Kantiger Geländewagen: steile Scheibe, Dachträger, dicke Kotflügel, Ersatzrad an der Hecktür."""
    screen_a, screen_b = (-1.10, 1.19), (-0.80, 1.80)
    back_a, back_b = (2.09, 1.24), (2.02, 1.86)
    s = Shell(0.94, [(-2.04, 0.50), (-2.11, 0.72), (-2.09, 1.10), screen_a, screen_b, (0.2, 1.95), (1.99, 1.92), back_a, (2.12, 0.50)],
              [0, 0.08, 0.14, 0.10, 0.20, 0.8, 0.17, 0.3, 0], belt=1.17, sill=0.60, tumble=0.075, shoulder=0.022, nose=0.035, tail=0.03,
              bow=(0.07, 0.05), bow_from=(-1.0, 1.4), flare=0.035, wheels=(-1.38, 1.34), wheel_r=0.39, decks=((-2.1, -1.05, 1.15),), rim=0.085, step=0.23)
    c = Car(shell=s, wheel_r=0.39, wheel_x=0.80, wheel_h=0.125, front_z=-1.38, rear_z=1.34, arch_r=0.475, floor_y=0.54, cowl=1.15,
            strut=0.50, spring_top=0.76, rim="offroad", lift=1.0, handle_mat="dark")
    c.stage = lib.Stage("SWF_Suv", "cars/suv.glb", "Suv", LAYERS)

    c.underbody(frame_y=0.42, tail=(0.50, None))
    f = c.floor(-0.98, 2.03, low=0.42)
    f.build()
    c.cockpit(-0.84, -0.42)
    c.seat("SeatL", -0.42, -0.04, back=0.72)
    c.seat("SeatR", 0.42, -0.04, back=0.72)
    c.bench("SeatRear", 0.86, 1.34, back=0.60)

    front = [(-0.84, 0.60), (-0.84, 1.20), (-0.655, 1.765), (0.09, 1.785), (0.09, 0.60)]
    rear = [(0.115, 0.60), (0.115, 1.785), (0.98, 1.785), (1.02, 1.10), (0.875, 0.74), (0.835, 0.60)]
    glass_f = [(-0.745, 1.225), (-0.60, 1.695), (0.03, 1.71), (0.03, 1.225)]
    glass_r = [(0.18, 1.225), (0.18, 1.71), (0.915, 1.71), (0.95, 1.225)]
    glass_s = [(1.10, 1.225), (1.10, 1.71), (1.80, 1.70), (1.86, 1.225)]
    panels = [("Hood", top_cut([(-0.74, -2.06), (0.74, -2.06), (0.74, -1.155), (-0.74, -1.155)], 0.98, 1.7, 0.08)),
              ("Tailgate", back_cut([(-0.73, 0.62), (0.73, 0.62), (0.68, 1.80), (-0.68, 1.80)], 1.7, 2.6, 0.08))]
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.80, 0.74, (0.06, 0.08), 0.07)),
               ("GlassTailgate", "Tailgate", pane_cut(back_a, back_b, 0.60, 0.57, (0.03, 0.14), 0.07))]
    for sd, side in ((-1, "L"), (1, "R")):
        panels += [("Door" + side, side_cut(front, sd, 0.07)), ("DoorRear" + side, side_cut(rear, sd, 0.07))]
        windows += [("GlassDoor" + side, "Door" + side, side_cut(glass_f, sd, 0.05)), ("GlassDoorRear" + side, "DoorRear" + side, side_cut(glass_r, sd, 0.05)),
                    ("GlassSide" + side, "Body", side_cut(glass_s, sd, 0.06))]
    skin = s.carve((c.front_z, c.rear_z), panels, windows, arch_r=c.arch_r)

    b = c.body(skin, 0.042)
    s.pad(b, "right", (1.60, 1.02), (0.17, 0.15), "dark", d=0.012, r=0.05, cuts=(2, 2))                   # Tankdeckel
    for sd in (-1, 1):                                                                                      # Trittbretter
        b.tube([(sd * 0.86, 0.50, -0.80), (sd * 0.98, 0.46, -0.72), (sd * 0.98, 0.46, 0.70), (sd * 0.86, 0.50, 0.78)], 0.035, "dark", seg=10)
    b.build()
    for sd, side in ((-1, "L"), (1, "R")):
        strip = (0.74, 0.075, "dark")
        c.door("Door" + side, sd, skin, (-0.82, 0.90), 0.92, -0.74, 0.03, (-0.05, 1.10), mirror=(-0.70, 1.21), strip=strip)
        c.door("DoorRear" + side, sd, skin, (0.13, 0.90), 0.92, 0.17, 0.84, (0.90, 1.10), strip=strip, explode=(1.25, 2.95, 0.45))
        c.screen("GlassSide" + side, skin, (sd * 1.0, 2.95, 0.4))
    c.windscreen(skin, screen_a, (-0.50, 0.10), 0.38)

    h = c.part("Hood", PANELS, (0, 3.45, -0.95), (0, 1.18, -1.16), opens=(X, 0.9)).skin(skin["Hood"])
    s.pad(h, "top", (0, -1.56), (0.52, 0.62), "paint", d=0.035, r=0.022, cuts=(3, 3))                     # Hutze
    for sd in (-1, 1):
        s.pad(h, "top", (sd * 0.62, -2.00), (0.05, 0.05), "dark", d=0.022, r=0.012, seg=1)
    h.build()

    g = c.part("Tailgate", PANELS, (0, 2.95, 1.20), (-0.73, 1.2, 2.06), opens=(Y, -1.5)).skin(skin["Tailgate"])
    g.box((0.10, 0.95, 2.13), (0.16, 0.16, 0.10), "dark", 0.03)
    turn = Matrix.Rotation(-math.pi * 0.5, 4, "Y")
    stamp(g, car.RIMS["offroad"], shift(0.10, 0.95, 2.245) @ turn @ scaled(0.92, 0.94, 0.94))              # Ersatzrad
    s.pad(g, "rear", (0.60, 1.10), (0.05, 0.16), "dark", d=0.035, r=0.014)
    s.pad(g, "rear", (0, 1.845), (0.24, 0.03), "rear", d=0.02, r=0.010)
    g.build()
    CarPart("GlassTailgate", PANELS, (0, 0, 0.35), (-0.73, 1.2, 2.06), parent="Tailgate").skin(skin["GlassTailgate"]).build()

    f = c.part("Front", PANELS, (0, 2.95, -1.0))
    s.pad(f, "front", (0, 0.905), (1.62, 0.27), "dark", d=0.016, r=0.05, cuts=(8, 1))
    s.pad(f, "front", (0, 0.905), (0.86, 0.19), "ink", d=0.022, r=0.03, cuts=(4, 1), seg=1)
    rows(f, s, "front", 0, (0.855, 0.905, 0.955), (0.82, 0.024), "trim", 0.040, 0.008)
    s.pad(f, "front", (0, 0.905), (0.16, 0.085), "accent", d=0.052, r=0.018)
    for sd in (-1, 1):
        q, out = s.at("front", sd * 0.635, 0.905)
        car.lens(f, q, out, 0.118, "light", depth=0.075, seg=24)
        q, out = s.at("front", sd * 0.845, 1.075)
        s.pad(f, "front", (sd * 0.80, 0.735), (0.15, 0.048), "blink", d=0.026, r=0.016)
    f.build()
    l = c.part("LightsRear", PANELS, (0, 2.95, 1.0))
    for sd in (-1, 1):
        s.pad(l, "rear", (sd * 0.825, 0.99), (0.125, 0.34), "dark", d=0.016, r=0.03)
        s.pad(l, "rear", (sd * 0.825, 1.06), (0.09, 0.165), "rear", d=0.038, r=0.022)
        s.pad(l, "rear", (sd * 0.825, 0.91), (0.09, 0.085), "blink", d=0.038, r=0.022)
    l.build()
    p = c.bumper("BumperFront", 0.60, 0.19, 0.12, "dark", 0.30, strip=None)
    c.plate(p, "front", 0.60, 0.125, 0.40)
    for sd in (-1, 1):
        p.cyl((sd * 0.46, 0.60, s.z0 - 0.105), 0.055, 0.06, "light", "z", seg=16)
        p.box((sd * 0.62, 0.60, s.z0 - 0.09), (0.07, 0.07, 0.09), "rear", 0.02)                           # Abschleppösen
    p.build()
    p = c.bumper("BumperRear", 0.60, 0.18, 0.11, "dark", 0.30, front=False, strip=None)
    c.plate(p, "rear", 0.60, 0.115, 0.40, x=-0.45)
    p.build()

    k = c.part("RoofRack", PANELS, (0, 4.05, 0))
    top = 2.045
    for sd in (-1, 1):
        k.tube([(sd * 0.62, 1.93, -0.52), (sd * 0.64, top, -0.44), (sd * 0.64, top, 1.66), (sd * 0.62, 1.93, 1.74)], 0.022, "dark")
        for z in (0.24, 0.96):
            k.rod((sd * 0.64, 1.91, z), (sd * 0.64, top, z), 0.018, "dark", seg=8, r=0.0)
    for i in range(6):
        k.box((0, top, -0.40 + i * 0.41), (1.28, 0.022, 0.05), "dark", 0.008, seg=1)
    k.build()
    x = c.extra("Luggage", (0, 4.6, 0), (0, top, 0.6))
    x.box((-0.24, top + 0.155, 0.30), (0.62, 0.28, 0.46), "wood", 0.05)
    for z in (0.18, 0.42):
        x.box((-0.24, top + 0.155, z), (0.635, 0.295, 0.035), "cream", 0.05, seg=1)
    x.box((0.32, top + 0.115, 0.36), (0.36, 0.20, 0.56), "bench", 0.06)
    x.cyl((0.05, top + 0.13, 1.12), 0.115, 0.92, "accent", "x", seg=16, r=0.03)
    for dx in (-0.26, 0.30):
        x.cyl((0.05 + dx, top + 0.13, 1.12), 0.120, 0.035, "ink", "x", seg=16, r=0.0)
    x.build()

    x = c.extra("Canoe", (0, 4.7, 0), (0, top, 0.6))
    ex.canoe(x, (0, top + 0.125, 0.52), 3.35, 0.78)
    for z in (0.0, 1.06):
        x.box((0, top + 0.06, z), (1.10, 0.03, 0.05), "steel", 0.010, seg=1)
        x.tube([(-0.50, top + 0.07, z), (-0.40, top + 0.33, z), (0, top + 0.475, z), (0.40, top + 0.33, z), (0.50, top + 0.07, z)], 0.014, "ink", seg=6)
    x.build()
    x = c.extra("Spots", (0, 4.4, -0.6), (0, top, -0.5))
    ex.spots(x, (-0.45, -0.15, 0.15, 0.45), top + 0.085, -0.50, 0.075, 0.08)
    x.build()
    x = c.extra("Snorkel", (1.3, 3.2, -0.8), (0.9, 1.5, -0.9))
    hit = s.at("right", -1.10, 1.08)[0]
    post = s.at("right", -0.62, 1.70)[0]
    x.tube([hit - Vector((0.05, 0, 0)), hit + Vector((0.045, 0.02, 0)), hit + Vector((0.050, 0.10, 0.06)), post + Vector((0.055, 0, 0)), post + Vector((0.04, 0.38, 0.09))], 0.036, "ink", seg=10)
    x.box(post + Vector((0.04, 0.42, 0.07)), (0.10, 0.12, 0.14), "ink", 0.030)
    x.build()
    finish(c, "suv")


# --- 4. Roadster -----------------------------------------------------------------------------------

def roadster():
    """Offener Zweisitzer: lange Haube, kurzes Heck, kleine Scheibe, zwei Überrollbügel."""
    s = Shell(0.86, [(-1.84, 0.25), (-1.98, 0.45), (-1.88, 0.71), (-1.0, 0.895), (-0.40, 0.925), (0.80, 0.93), (1.58, 0.885), (1.86, 0.64), (1.80, 0.25)],
              [0, 0.17, 0.26, 0.8, 0.6, 0.6, 0.30, 0.22, 0], belt=0.70, sill=0.35, tumble=0.13, shoulder=0.01, nose=0.16, tail=0.15,
              bow=(0.30, 0.22), bow_from=(-0.9, 1.0), crown=0.035, flare=0.075, wheels=(-1.22, 1.14), wheel_r=0.31, rim=0.15)
    c = Car(shell=s, wheel_r=0.31, wheel_x=0.72, wheel_h=0.11, front_z=-1.22, rear_z=1.14, arch_r=0.365, floor_y=0.28, cowl=0.84,
            strut=0.26, spring_top=0.50, rim="spoke", lift=0.72, engine_k=0.62)
    c.stage = lib.Stage("SWF_Roadster", "cars/roadster.glb", "Roadster", LAYERS)

    c.underbody(frame_y=0.25, tail=(0.40, None), engine_y=0.46)
    c.floor(-0.60, 1.40).build()
    c.cockpit(-0.44, -0.33, 0.62)
    for sd, side in ((-1, "L"), (1, "R")):
        p = c.part("Seat" + side, CABIN, (sd * 0.25, 2.1, 0.1), (sd * 0.33, c.floor_y, 0.22))
        car.seat(p, sd * 0.33, c.floor_y, 0.22, 0.46, "bench", 0.50, rest=False)
        for dx in (-0.09, 0.0, 0.09):
            p.box((sd * 0.33 + dx, c.floor_y + 0.40, 0.435), (0.014, 0.34, 0.012), "seat", 0.004, rot=(0.14, 0, 0), seg=1)
        p.build()

    door = [(-0.33, 0.36), (-0.33, 1.3), (0.44, 1.3), (0.44, 0.36)]
    opening = [(-0.60, -0.36), (0.60, -0.36), (0.62, 0.62), (-0.62, 0.62)]
    panels = [("Hood", top_cut([(-0.52, -3), (0.52, -3), (0.58, -0.56), (-0.58, -0.56)], 0.60, 1.6, 0.14)),
              ("Trunk", top_cut([(-0.46, 0.92), (0.46, 0.92), (0.40, 1.58), (-0.40, 1.58)], 0.62, 1.6, 0.12)),
              ("DoorL", side_cut(door, -1, 0.09)), ("DoorR", side_cut(door, 1, 0.09))]
    skin = s.carve((c.front_z, c.rear_z), panels, (), arch_r=c.arch_r, openings=[top_cut(opening, 0.45, 2.0, 0.14)])

    b = c.body(skin, 0.018)
    rim = [(x, z) for x, z in rounded(opening, 0.14, 4) if z > 0.45]                                       # Polsterkante hinter den Sitzen
    b.tube([s.at("top", x, z + 0.012)[0] + Vector((0, 0.004, 0)) for x, z in rim], 0.026, "bench", seg=8)
    for sd in (-1, 1):
        for k in range(3):
            s.pad(b, "left" if sd < 0 else "right", (-0.62 + k * 0.075, 0.60), (0.034, 0.12), "ink", d=0.006, r=0.010, turn=0.25, seg=1)
    b.build()
    for sd, side in ((-1, "L"), (1, "R")):
        c.door("Door" + side, sd, skin, (-0.31, 0.60), 0.56, -0.24, 0.36, (0.32, 0.72), trim=0.30, explode=(1.15, 2.95, 0))

    h = c.part("Hood", PANELS, (0, 3.45, -0.85), (0, 0.90, -0.58), opens=(X, 0.9)).skin(skin["Hood"])
    s.pad(h, "top", (0, -1.05), (0.34, 0.60), "paint", d=0.040, r=0.026, cuts=(3, 4))
    s.pad(h, "top", (0, -1.352), (0.24, 0.03), "ink", d=0.030, r=0.010)
    h.build()
    t = c.part("Trunk", PANELS, (0, 3.35, 0.95), (0, 0.92, 0.94), opens=(X, -0.95)).skin(skin["Trunk"])
    q = s.at("top", 0.0, 1.50)[0]
    t.box(q + Vector((0, 0.012, 0)), (0.12, 0.022, 0.035), "chrome", 0.009)
    q = s.at("top", 0.28, 1.05)[0]
    t.rod(q - Vector((0, 0.01, 0)), q + Vector((0, 0.022, 0)), 0.055, "chrome", seg=20)                   # Tankdeckel
    t.build()

    # Windschutzscheibe: gebogener Rahmen, dahinter das Glas
    def bent(x, v):
        """Punkt auf der Scheibe: x quer, v von 0 (unten) bis 1 (oben)."""
        return Vector((x * (1.0 - 0.13 * v), 0.885 + 0.37 * v - 0.05 * (x / 0.6) ** 2 * (1.0 - v), -0.56 + 0.22 * v + 0.16 * (x / 0.6) ** 2))
    w = c.part("Windscreen", PANELS, (0, 3.5, -0.55), (0, 0.90, -0.52))
    edge = rounded([(-0.62, 0.0), (0.62, 0.0), (0.62, 1.0), (-0.62, 1.0)], [0.01, 0.01, 0.16, 0.16], 4)
    way = []
    for (x0, v0), (x1, v1) in zip(edge, edge[1:] + edge[:1]):
        n = max(1, round(abs(x1 - x0) / 0.16))
        way += [bent(x0 + (x1 - x0) * k / n, v0 + (v1 - v0) * k / n) for k in range(n)]
    w.tube(way + [way[0], way[1]], 0.019, "chrome", seg=8)
    bm = bmesh.new()
    n = 8
    for off in (0.0, 0.008):
        grid = [[bm.verts.new(bent(-0.61 + 1.22 * i / n, 0.02 + 0.96 * j / 3) + Vector((0, 0, off))) for i in range(n + 1)] for j in range(4)]
        for j in range(3):
            for i in range(n):
                q = (grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i])
                bm.faces.new(q if off > 0 else tuple(reversed(q)))
    w.merge(bm, "glass")
    for x in (-0.36, 0.06):
        car.wiper(w, bent(x, 0.02) + Vector((0, 0, -0.024)), bent(x + 0.30, 0.22) + Vector((0, 0, -0.024)))
    for sd in (-1, 1):                                                                                      # Spiegel am Scheibenrahmen
        q = bent(sd * 0.62, 0.30)
        w.rod(q, q + Vector((sd * 0.12, 0.03, 0.0)), 0.011, "chrome", seg=8, r=0.0)
        w.cyl(q + Vector((sd * 0.17, 0.045, 0.0)), 0.075, 0.05, "chrome", "z", seg=18, r=0.02)
        w.cyl(q + Vector((sd * 0.17, 0.045, 0.024)), 0.060, 0.008, "steel", "z", seg=18, r=0.0)
    w.build()

    k = c.part("RollHoops", PANELS, (0, 3.35, 0.45), (0, 0.9, 0.70))
    for sd in (-1, 1):
        arc = [(sd * 0.33 + 0.17 * math.cos(a), 1.03 + 0.17 * math.sin(a), 0.74 - 0.02 * math.sin(a)) for a in [math.pi * i / 10 for i in range(11)]]
        k.tube([(sd * 0.33 + 0.17, 0.82, 0.76)] + arc + [(sd * 0.33 - 0.17, 0.82, 0.76)], 0.024, "chrome", seg=10)
        k.box((sd * 0.33, 1.04, 0.725), (0.27, 0.13, 0.06), "bench", 0.028)
    k.build()

    f = c.part("Front", PANELS, (0, 2.95, -0.95))
    s.pad(f, "front", (0, 0.42), (0.66, 0.155), "chrome", d=0.014, r=0.06, cuts=(6, 1))
    s.pad(f, "front", (0, 0.42), (0.60, 0.110), "ink", d=0.018, r=0.045, cuts=(6, 1), seg=1)
    rows(f, s, "front", 0, (0.40, 0.44), (0.56, 0.012), "chrome", 0.026, 0.004)
    s.pad(f, "front", (0, 0.565), (0.075, 0.075), "accent", d=0.014, r=0.03)
    for sd in (-1, 1):
        q = s.at("top", sd * 0.60, -1.60)[0] + Vector((0, 0.035, 0))
        out = Vector((0, 0.10, -1)).normalized()
        car.lens(f, q + Vector((0, -0.045, -0.075)), out, 0.112, "light", "paint", depth=0.055, seg=24)
        car.lens(f, q + Vector((0, -0.045, -0.075)), out, 0.100, "light", "chrome", depth=0.062, seg=24)
        q, out = s.at("front", sd * 0.52, 0.42)
        car.lens(f, q, out, 0.042, "blink", depth=0.022, seg=16)
    f.build()
    l = c.part("LightsRear", PANELS, (0, 2.95, 0.85))
    for sd in (-1, 1):
        for x, r_, mat in ((0.60, 0.066, "rear"), (0.445, 0.050, "blink")):
            q, out = s.at("rear", sd * x, 0.60)
            car.lens(l, q, out, r_, mat, "chrome", depth=0.030, seg=18)
    q, out = s.at("rear", 0, 0.50)
    l.box(q + out * 0.012, (0.44, 0.115, 0.02), "plate", 0.008)
    l.build()
    c.bumper("BumperFront", 0.305, 0.07, 0.04, "chrome", 0.30, strip=None).build()
    c.bumper("BumperRear", 0.36, 0.08, 0.045, "chrome", 0.30, front=False, strip=None).build()

    x = c.extra("Suitcase", (0, 3.4, 1.3), (0, 0.9, 1.3))
    hit = s.at("top", 0, 1.24)[0]
    for dx in (-0.24, 0.0, 0.24):
        x.box((dx, hit.y + 0.018, 1.24), (0.03, 0.03, 0.52), "chrome", 0.008, seg=1)
    ex.suitcase(x, (0, hit.y + 0.032, 1.24), (0.62, 0.20, 0.42), "wood")
    x.build()
    x = c.extra("PlantBuddy", (0.4, 3.0, 0), (0.33, 0.45, 0.2))                                          # Beifahrer: Topfpflanze, angeschnallt
    ex.potted(x, (0.33, c.floor_y + 0.17, 0.18), 0.62)
    x.rod((0.52, 0.86, 0.36), (0.16, 0.50, 0.06), 0.013, "ink", seg=6, r=0.0)
    x.build()
    x = c.extra("Spots", (0, 3.6, -0.8), (0, 0.9, -1.2))                                                  # Zusatzscheinwerfer auf der Haube
    for sd in (-1, 1):
        q, out = s.at("top", sd * 0.20, -1.60)
        x.rod(q - Vector((0, 0.02, 0)), q + Vector((0, 0.07, 0)), 0.014, "chrome", seg=8)
        x.cyl(q + Vector((0, 0.115, 0.0)), 0.072, 0.075, "chrome", "z", seg=20, r=0.024)
        x.cyl(q + Vector((0, 0.115, -0.034)), 0.058, 0.02, "light", "z", seg=20, r=0.006)
    x.build()
    finish(c, "roadster")


# --- 5. Pickup -------------------------------------------------------------------------------------

def pickup():
    """Arbeitstier: bullige Front, kurze Kabine, offene Ladefläche mit Holzboden und Heckklappe."""
    screen_a, screen_b = (-1.30, 1.15), (-0.92, 1.75)
    back_a, back_b = (0.34, 1.16), (0.27, 1.80)
    s = Shell(0.95, [(-2.44, 0.48), (-2.53, 0.70), (-2.50, 1.05), screen_a, screen_b, (-0.25, 1.90), (0.24, 1.86), back_a, (0.34, 0.48)],
              [0, 0.10, 0.16, 0.12, 0.24, 0.8, 0.16, 0.3, 0], belt=1.13, sill=0.57, tumble=0.10, shoulder=0.024, nose=0.05, tail=0,
              bow=(0.10, 0), bow_from=(-1.2, 9), flare=0.032, wheels=(-1.62, 1.50), wheel_r=0.40, decks=((-2.5, -1.25, 1.10),), rim=0.10, step=0.22)
    c = Car(shell=s, wheel_r=0.40, wheel_x=0.80, wheel_h=0.125, front_z=-1.62, rear_z=1.50, arch_r=0.485, floor_y=0.56, cowl=1.11,
            strut=0.46, spring_top=0.8, rim="steel", lift=0.98, rear="leaf", handle_mat="dark")
    c.stage = lib.Stage("SWF_Pickup", "cars/pickup.glb", "Pickup", LAYERS)

    c.underbody(frame_y=0.44, z1=2.40, tail=(0.62, 2.50))
    p = c.part("Floor", FLOOR, (0, 1.35, 0))
    p.box((0, c.floor_y - 0.045, -0.36), (1.70, 0.05, 1.36), "lining", 0.01)
    p.box((0, c.floor_y - 0.013, -0.34), (1.58, 0.025, 1.24), "ink", 0.008)
    p.box((0, 0.82, -1.06), (1.64, 0.54, 0.03), "dark", 0.01)
    for sd in (-1, 1):
        car.arch_box(p, sd, c.front_z, 0.66, c.tunnel(c.front_z), c.wheel_r, "dark", rad=c.arch_r + 0.01, closed=False, low=0.42)
    p.build()
    c.cockpit(-0.98, -0.42)
    c.bench("SeatBench", -0.22, 1.46, back=0.62, explode=(0, 1.95, 0.10))

    door = [(-1.02, 0.57), (-1.02, 1.17), (-0.775, 1.70), (0.14, 1.735), (0.14, 0.57)]
    glass = [(-0.925, 1.19), (-0.715, 1.635), (0.07, 1.66), (0.07, 1.19)]
    panels = [("Hood", top_cut([(-0.72, -2.46), (0.72, -2.46), (0.72, -1.36), (-0.72, -1.36)], 0.95, 1.7, 0.09))]
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.80, 0.71, (0.06, 0.09), 0.08)),
               ("GlassRear", "Body", pane_cut(back_a, back_b, 0.62, 0.56, (0.07, 0.10), 0.08, depth=0.12))]
    for sd, side in ((-1, "L"), (1, "R")):
        panels.append(("Door" + side, side_cut(door, sd, 0.08)))
        windows.append(("GlassDoor" + side, "Door" + side, side_cut(glass, sd, 0.06)))
    skin = s.carve((c.front_z,), panels, windows, arch_r=c.arch_r)
    b = c.part("Body", BODY, (0, 2.95, 0)).skin(skin["Body"])
    for sd in (-1, 1):
        car.arch_lip(b, s.warp, s.hw, c.front_z, c.wheel_r, c.arch_r + 0.004, sd, 0.034)
    b.build()
    for sd, side in ((-1, "L"), (1, "R")):
        c.door("Door" + side, sd, skin, (-1.0, 0.85), 0.88, -0.92, 0.08, (-0.02, 1.05), mirror=(-0.84, 1.18))
    c.windscreen(skin, screen_a, (-0.50, 0.10), 0.38)
    c.screen("GlassRear", skin, (0, 3.35, 0.35))

    h = c.part("Hood", PANELS, (0, 3.45, -0.95), (0, 1.14, -1.37), opens=(X, 0.9)).skin(skin["Hood"])
    for sd in (-1, 1):
        s.pad(h, "top", (sd * 0.36, -1.90), (0.20, 0.80), "paint", d=0.030, r=0.026, cuts=(2, 4))
    h.build()

    # Ladefläche: Wanne, Boden, Klappe
    w = bed_shell(0.95, 0.40, 2.52, 0.55, 1.15, sill=0.57, flare=0.034, wheels=(1.50,), wheel_r=0.40, step=0.24)
    gate = back_cut([(-0.80, 0.60), (0.80, 0.60), (0.80, 1.6), (-0.80, 1.6)], 2.3, 2.9, 0.03)
    tub = w.carve((c.rear_z,), [("BedGate", gate)], (), arch_r=c.arch_r, openings=[top_cut(rect(0.89, 0.46, 2.46), 0.9, 1.6, 0.05)])
    k = c.part("Bed", BODY, (0, 2.45, 0.95)).skin(tub["Body"])
    for sd in (-1, 1):
        car.arch_lip(k, w.warp, w.hw, c.rear_z, c.wheel_r, c.arch_r + 0.004, sd, 0.034)
        k.box((sd * 0.925, 1.163, 1.43), (0.095, 0.045, 2.02), "dark", 0.018)                             # Kantenschutz
        for z in (0.62, 1.44, 2.26):
            k.cyl((sd * 0.855, 1.10, z), 0.022, 0.03, "steel", "x", seg=10, r=0.004)                      # Zurrösen
    k.box((0, 1.163, 0.43), (1.86, 0.045, 0.085), "dark", 0.018)
    k.tube([(-0.80, 1.17, 0.47), (-0.76, 1.70, 0.44), (-0.60, 1.83, 0.43), (0.60, 1.83, 0.43), (0.76, 1.70, 0.44), (0.80, 1.17, 0.47)], 0.030, "dark", seg=10)
    k.build()
    f = c.part("BedFloor", FLOOR, (0, 1.65, 0.75))
    f.box((0, 0.640, 1.46), (1.74, 0.04, 1.98), "dark", 0.01)
    for i in range(7):
        f.box((-0.72 + i * 0.24, 0.672, 1.46), (0.225, 0.028, 1.95), "wood", 0.008, seg=1)
    for sd in (-1, 1):
        car.arch_box(f, sd, c.rear_z, 0.62, 0.89, c.wheel_r, "dark", rad=c.arch_r + 0.01, low=0.62)
    f.build()
    g = c.part("BedGate", PANELS, (0, 2.45, 1.75), (0, 0.61, 2.50), opens=(X, 1.55)).skin(tub["BedGate"])
    w.pad(g, "rear", (0, 0.93), (1.10, 0.20), "paint", d=0.014, r=0.03, cuts=(4, 1))
    w.pad(g, "rear", (0, 1.07), (0.24, 0.045), "dark", d=0.022, r=0.014)
    g.box((0, 0.88, 2.445), (1.40, 0.42, 0.02), "lining", 0.006)
    g.build()

    f = c.part("Front", PANELS, (0, 2.95, -1.0))
    s.pad(f, "front", (0, 0.90), (1.10, 0.26), "trim", d=0.030, r=0.05, cuts=(6, 1))
    s.pad(f, "front", (0, 0.90), (1.00, 0.17), "ink", d=0.036, r=0.03, cuts=(6, 1), seg=1)
    rows(f, s, "front", 0, (0.90,), (1.02, 0.048), "trim", 0.052, 0.012)
    s.pad(f, "front", (0, 0.90), (0.20, 0.10), "accent", d=0.068, r=0.022)
    for sd in (-1, 1):
        s.pad(f, "front", (sd * 0.735, 0.90), (0.31, 0.26), "trim", d=0.026, r=0.045, cuts=(3, 1))
        s.pad(f, "front", (sd * 0.735, 0.935), (0.24, 0.135), "light", d=0.050, r=0.030, cuts=(3, 1))
        s.pad(f, "front", (sd * 0.735, 0.822), (0.24, 0.048), "blink", d=0.046, r=0.016, cuts=(3, 1))
    f.build()
    l = c.part("LightsRear", PANELS, (0, 2.45, 1.55))
    for sd in (-1, 1):
        w.pad(l, "rear", (sd * 0.872, 1.00), (0.085, 0.17), "rear", d=0.030, r=0.020)
        w.pad(l, "rear", (sd * 0.872, 0.855), (0.085, 0.085), "blink", d=0.030, r=0.020)
        w.pad(l, "rear", (sd * 0.872, 0.765), (0.085, 0.06), "trim", d=0.028, r=0.016)
    l.build()
    p = c.bumper("BumperFront", 0.60, 0.20, 0.12, "chrome", 0.40)
    c.plate(p, "front", 0.60, 0.135, 0.42)
    p.build()
    p = c.part("BumperRear", PANELS, (0, 1.85, 1.85))
    p.box((0, 0.50, 2.60), (1.84, 0.15, 0.14), "chrome", 0.045, seg=3)
    p.box((0, 0.579, 2.60), (0.80, 0.012, 0.09), "dark", 0.004, seg=1)
    p.box((0, 0.50, 2.675), (0.42, 0.105, 0.012), "plate", 0.005, seg=1)
    p.rod((0, 0.44, 2.44), (0, 0.44, 2.72), 0.026, "frame")
    p.rod((0, 0.44, 2.70), (0, 0.51, 2.72), 0.028, "steel", r=0.012)                                       # Anhängerkupplung
    p.build()

    x = c.extra("Cargo", (0, 3.6, 0.9), (0, 0.69, 1.2))
    x.box((-0.38, 0.97, 0.92), (0.70, 0.56, 0.70), "card", 0.02)
    x.box((-0.38, 0.97, 0.92), (0.71, 0.565, 0.09), "tape", 0.02, seg=1)
    x.box((0.40, 0.90, 0.86), (0.60, 0.42, 0.58), "wood", 0.025)
    for y in (0.78, 0.92, 1.06):
        x.box((0.40, y, 0.86), (0.62, 0.028, 0.60), "dark", 0.008, seg=1)
    x.box((0.42, 1.24, 0.88), (0.42, 0.26, 0.42), "card", 0.018, rot=(0, 0.3, 0))
    x.cyl((0.30, 0.90, 1.72), 0.24, 0.43, "accent", seg=20, r=0.03)
    x.build()

    x = c.extra("Servers", (0, 3.7, 0.9), (0, 0.69, 1.2))                                                  # Ausgemusterte Server auf dem Weg zum Bastler
    ex.server(x, (-0.44, 0.69, 0.86), 0.98, 0.0)
    ex.server(x, (0.22, 0.69, 0.84), 0.98, math.pi)
    y = 0.69 + 0.26
    for i, (mat, turn) in enumerate((("frame", 0.1), ("steel", -0.06), ("frame", 0.03))):
        x.box((0.10, 0.72 + i * 0.095, 1.86), (0.62, 0.085, 0.72), mat, 0.012, rot=(0, turn, 0))
        for k in range(3):
            x.box((-0.08 + k * 0.10, 0.72 + i * 0.095, 1.494), (0.04, 0.03, 0.012), "led", 0.0, rot=(0, turn, 0))
    x.tube([(-0.30, 0.80, 2.05), (-0.42, 0.86, 1.90), (-0.36, 0.78, 1.70), (-0.52, 0.74, 1.62), (-0.62, 0.80, 1.85)], 0.018, "led", seg=6)
    for z in (0.86,):
        x.box((-0.11, 1.68, z), (1.30, 0.018, 0.045), "car_orange", 0.006, seg=1)
    x.build()
    x = c.extra("Trees", (0, 3.7, 0.9), (0, 0.69, 1.2))                                                    # Gärtnerei
    for px, pz, h_ in ((-0.45, 0.90, 0.82), (0.42, 1.00, 0.66), (-0.30, 1.75, 0.60), (0.40, 1.86, 0.86)):
        ex.potted(x, (px, 0.69, pz), h_)
    x.box((0.0, 0.76, 2.28), (1.30, 0.14, 0.26), "wood", 0.03)
    x.build()
    x = c.extra("LightBar", (0, 4.1, -0.2), (0, 1.9, -0.3))
    hit = s.at("top", 0, -0.30)[0]
    ex.light_bar(x, (0, hit.y - 0.004, -0.30), 0.96)
    x.build()
    x = c.extra("Spots", (0, 4.0, 0.6), (0, 1.86, 0.43))
    ex.spots(x, (-0.42, -0.14, 0.14, 0.42), 1.915, 0.42, 0.072, 0.09)
    x.build()
    finish(c, "pickup")


# --- 6. Transporter --------------------------------------------------------------------------------

def truck():
    """Transporter mit Kofferaufbau: Frontlenker-Kabine mit Windabweiser, hoher Koffer mit zwei Hecktüren."""
    screen_a, screen_b = (-2.93, 1.36), (-2.58, 2.16)
    s = Shell(0.98, [(-2.86, 0.48), (-2.98, 0.78), screen_a, screen_b, (-2.0, 2.36), (-1.40, 2.32), (-1.30, 1.5), (-1.30, 0.52)],
              [0, 0.14, 0.14, 0.30, 0.6, 0.18, 0.4, 0], belt=1.34, sill=0.60, tumble=0.075, shoulder=0.02, nose=0.055, tail=0,
              bow=(0.14, 0), bow_from=(-1.9, 9), flare=0.02, wheels=(-2.15,), wheel_r=0.40, rim=0.13, step=0.21)
    c = Car(shell=s, wheel_r=0.40, wheel_x=0.84, wheel_h=0.125, front_z=-2.15, rear_z=1.75, arch_r=0.475, floor_y=0.94, cowl=1.46,
            strut=0.40, spring_top=0.8, rim="truck", lift=1.25, rear="leaf", engine_k=0.9, handle_mat="dark")
    c.stage = lib.Stage("SWF_Truck", "cars/truck.glb", "Truck", LAYERS)

    c.underbody(frame_x=0.40, frame_y=0.62, z0=-2.70, z1=2.95, engine_z=-1.95, engine_y=0.60, muffler=1.6, tail=(0.62, 2.70),
                rungs=[(-2.66, 0.08), (-1.45, 0.07), (-0.4, 0.07), (0.6, 0.07), (1.2, 0.07), (2.91, 0.08)])
    p = c.part("Floor", FLOOR, (0, 1.35, 0))
    p.box((0, c.floor_y - 0.045, -2.10), (1.74, 0.05, 1.44), "lining", 0.01)
    p.box((0, c.floor_y - 0.013, -2.10), (1.62, 0.025, 1.34), "ink", 0.008)
    p.box((0, 1.18, -2.77), (1.60, 0.50, 0.03), "dark", 0.01)
    for sd in (-1, 1):
        car.arch_box(p, sd, c.front_z, 0.66, c.tunnel(c.front_z), c.wheel_r, "dark", rad=c.arch_r + 0.01, closed=False, low=0.50)
    p.build()
    c.cockpit(-2.54, -0.44, 0.78)
    c.seat("SeatL", -0.44, -1.80, back=0.72)
    c.seat("SeatR", 0.44, -1.80, back=0.72)

    door = [(-2.66, 0.94), (-2.66, 1.38), (-2.44, 2.04), (-1.47, 2.10), (-1.47, 0.62), (-1.62, 0.62), (-1.76, 0.94)]
    glass = [(-2.575, 1.40), (-2.385, 1.96), (-1.545, 2.015), (-1.545, 1.40)]
    panels = [("Flap", back_cut([(-0.62, 0.86), (0.62, 0.86), (0.62, 1.27), (-0.62, 1.27)], -3.4, -2.6, 0.06))]
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 0.84, 0.77, (0.06, 0.08), 0.10))]
    for sd, side in ((-1, "L"), (1, "R")):
        panels.append(("Door" + side, side_cut(door, sd, 0.07)))
        windows.append(("GlassDoor" + side, "Door" + side, side_cut(glass, sd, 0.07)))
    skin = s.carve((c.front_z,), panels, windows, arch_r=c.arch_r)
    b = c.part("Body", BODY, (0, 2.6, -0.65)).skin(skin["Body"])
    for sd in (-1, 1):
        car.arch_lip(b, s.warp, s.hw, c.front_z, c.wheel_r, c.arch_r + 0.004, sd, 0.030)
        b.box((sd * 0.86, 0.55, -1.52), (0.20, 0.05, 0.34), "dark", 0.015)                                # Trittstufe
    b.build()
    for sd, side in ((-1, "L"), (1, "R")):
        c.door("Door" + side, sd, skin, (-2.63, 1.15), 1.16, -2.55, -1.53, (-1.60, 1.24), mirror=None, explode=(1.25, 2.6, -0.65))
        m = c.part("Mirror" + side, PANELS, (sd * 1.0, 2.6, -1.1))
        q = s.at("right", -2.52, 1.40)[0]
        m.tube([(sd * (q.x - 0.02), 1.42, -2.55), (sd * (q.x + 0.16), 1.46, -2.62), (sd * (q.x + 0.16), 1.92, -2.60), (sd * (q.x - 0.03), 1.96, -2.42)], 0.013, "ink", seg=8)
        m.box((sd * (q.x + 0.17), 1.70, -2.60), (0.16, 0.36, 0.08), "trim", 0.035)
        m.box((sd * (q.x + 0.17), 1.70, -2.557), (0.125, 0.31, 0.006), "steel", 0.0)
        m.build()
    c.steep_screen(skin, (-0.62, 0.10), (1.39, 1.62), 0.42, (0, 2.9, -1.4))
    h = c.part("Flap", PANELS, (0, 2.2, -1.75), (0, 1.28, -2.97), opens=(X, 1.3)).skin(skin["Flap"])
    s.pad(h, "front", (0, 1.10), (0.86, 0.15), "ink", d=0.012, r=0.03, cuts=(6, 1), seg=1)
    rows(h, s, "front", 0, (1.065, 1.10, 1.135), (0.82, 0.014), "trim", 0.022, 0.005)
    s.pad(h, "front", (0, 0.965), (0.10, 0.075), "accent", d=0.016, r=0.022)
    h.build()
    v = c.part("Spoiler", PANELS, (0, 3.4, -0.9))
    side = [(-2.30, 2.26), (-1.42, 2.26), (-1.42, 2.78), (-1.66, 2.76), (-2.10, 2.42)]
    bm = prism(rounded(side, [0.02, 0.02, 0.05, 0.25, 0.3], 4), Z, Y, X, -0.80, 0.80)
    edge = [e for e in bm.edges if abs(abs(e.verts[0].co.x) - 0.80) < 1e-5 and abs(e.verts[0].co.x - e.verts[1].co.x) < 1e-5]
    bmesh.ops.bevel(bm, geom=edge, offset=0.06, segments=3, profile=0.5, affect="EDGES", clamp_overlap=True)
    v.merge(bm, "paint")
    v.build()

    # Koffer
    w = Shell(1.08, [(-1.18, 0.95), (-1.18, 2.92), (3.12, 2.92), (3.12, 0.95)], [0, 0.05, 0.05, 0], belt=3.4, sill=0.90, tumble=0, shoulder=0,
              nose=0, tail=0, bow=(0, 0), crown=0.012, flare=0, rim=0.045, step=0.6)
    doors = [("BoxDoor" + side, back_cut([(sd * 0.012, 1.06), (sd * 0.985, 1.06), (sd * 0.985, 2.80), (sd * 0.012, 2.80)], 2.9, 3.5, 0.02)) for sd, side in ((-1, "L"), (1, "R"))]
    tin = w.carve((), doors, ())
    paint, second = MATS.index("paint"), MATS.index("paint2")
    for obs in tin.values():
        for ob in obs:
            for q in ob.data.polygons:
                q.material_index = second if q.material_index == paint else q.material_index
    k = c.part("Box", BODY, (0, 2.6, 0.45)).skin(tin["Body"])
    for sd in (-1, 1):
        for z in (-1.165, 3.105):
            k.box((sd * 1.065, 1.93, z), (0.05, 1.94, 0.05), "steel", 0.014)                              # Eckprofile
        for y in (0.985, 2.885):
            k.box((sd * 1.072, y, 0.97), (0.035, 0.07, 4.24), "steel", 0.012)
        k.box((sd * 1.03, 0.80, 1.75), (0.14, 0.03, 1.10), "dark", 0.012)                                 # Kotflügel hinten
        for z in (-0.55, 0.35):                                                                             # Seitenschutz
            k.rod((sd * 0.96, 0.92, z), (sd * 0.96, 0.52, z), 0.022, "frame", seg=8, r=0.0)
        for y in (0.56, 0.74):
            k.rod((sd * 0.97, y, -0.95), (sd * 0.97, y, 0.95), 0.028, "frame", seg=10)
        for z in (-1.0, 0.0, 1.0, 2.0, 2.95):
            k.box((sd * 1.092, 2.84, z), (0.012, 0.035, 0.08), "blink", 0.005, seg=1)
    k.build()
    f = c.part("BoxFloor", FLOOR, (0, 1.65, 0.45))
    f.box((0, 0.965, 0.97), (2.04, 0.05, 4.18), "dark", 0.01)
    for i in range(8):
        f.box((-0.875 + i * 0.25, 1.00, 0.97), (0.235, 0.026, 4.14), "wood", 0.006, seg=1)
    for sd in (-1, 1):                                                                                      # Zurrschienen
        for y in (1.45, 2.05):
            f.box((sd * 1.022, y, 0.97), (0.018, 0.06, 4.0), "steel", 0.006, seg=1)
    f.build()
    for sd, side in ((-1, "L"), (1, "R")):
        d = c.part("BoxDoor" + side, PANELS, (sd * 0.55, 2.6, 1.85), (sd * 1.0, 1.9, 3.11), opens=(Y, -sd * 1.9)).skin(tin["BoxDoor" + side])
        d.rod((sd * 0.16, 1.10, 3.145), (sd * 0.16, 2.76, 3.145), 0.016, "steel", seg=10)                 # Drehstange
        for y in (1.14, 1.93, 2.72):
            d.box((sd * 0.16, y, 3.135), (0.07, 0.05, 0.035), "steel", 0.010)
            d.box((sd * 0.99, y, 3.128), (0.12, 0.07, 0.03), "steel", 0.010)
        d.box((sd * 0.26, 1.42, 3.155), (0.22, 0.035, 0.02), "ink", 0.008)
        d.build()

    f = c.part("Front", PANELS, (0, 2.2, -1.45))
    for sd in (-1, 1):
        s.pad(f, "front", (sd * 0.745, 0.82), (0.30, 0.24), "dark", d=0.016, r=0.05, cuts=(3, 1))
        q, out = s.at("front", sd * 0.715, 0.835)
        car.lens(f, q, out, 0.092, "light", depth=0.055, seg=22)
        s.pad(f, "front", (sd * 0.855, 0.835), (0.055, 0.15), "blink", d=0.034, r=0.018)
    s.pad(f, "front", (0, 2.235), (0.90, 0.03), "ink", d=0.02, r=0.010, cuts=(6, 1), seg=1)
    f.build()
    l = c.part("LightsRear", PANELS, (0, 1.7, 2.2))
    for sd in (-1, 1):
        l.box((sd * 0.80, 0.80, 3.07), (0.36, 0.14, 0.07), "ink", 0.02)
        l.box((sd * 0.87, 0.80, 3.108), (0.17, 0.10, 0.025), "rear", 0.010)
        l.box((sd * 0.72, 0.80, 3.108), (0.10, 0.10, 0.025), "blink", 0.010)
    l.box((0, 0.80, 3.09), (0.46, 0.115, 0.02), "plate", 0.008)
    l.build()
    p = c.bumper("BumperFront", 0.58, 0.20, 0.07, "dark", 0.40, strip="trim", explode=(0, 1.7, -1.95))
    c.plate(p, "front", 0.58, 0.085, 0.42)
    p.build()
    p = c.part("BumperRear", PANELS, (0, 1.2, 2.0))
    p.box((0, 0.50, 3.05), (1.90, 0.12, 0.10), "dark", 0.03)
    for sd in (-1, 1):
        p.box((sd * 0.42, 0.62, 2.98), (0.06, 0.28, 0.06), "frame", 0.012)
    p.build()

    x = c.extra("RoofRack", (0, 3.6, 0.6), (0, 2.93, 1.0))                                                 # Leiter und Rohre auf dem Koffer
    ex.bars(x, (-0.55, 1.0, 2.55), 2.990, 0.94, foot=0.07, mat="steel")
    for sd in (-1, 1):
        x.box((-0.45 + sd * 0.20, 3.040, 1.0), (0.05, 0.075, 3.70), "accent", 0.014)
    for i in range(12):
        x.rod((-0.65, 3.040, -0.70 + i * 0.31), (-0.25, 3.040, -0.70 + i * 0.31), 0.016, "accent", seg=8, r=0.0)
    for i in range(3):
        x.rod((0.30 + i * 0.13, 3.045, -0.50), (0.30 + i * 0.13, 3.045, 2.85), 0.050, ("steel", "wood", "steel")[i], seg=12)
    x.build()
    x = c.extra("TailLift", (0, 1.7, 2.7), (0, 1.0, 3.2))                                                  # Ladebordwand, hochgeklappt
    x.box((0, 1.66, 3.245), (1.96, 1.36, 0.055), "steel", 0.014)
    for i in range(5):
        x.box((0, 1.16 + i * 0.25, 3.277), (1.84, 0.030, 0.012), "frame", 0.004, seg=1)
    for sd in (-1, 1):
        x.box((sd * 0.62, 0.82, 3.14), (0.08, 0.42, 0.20), "frame", 0.018)
        x.box((sd * 0.86, 2.27, 3.279), (0.18, 0.055, 0.014), "rear", 0.005, seg=1)
    x.build()
    x = c.extra("LightBar", (0, 3.4, -0.4), (0, 2.36, -1.75))
    ex.beacon(x, (-0.86, 2.92, -1.02), 0.075)
    ex.beacon(x, (0.86, 2.92, -1.02), 0.075)
    x.build()
    finish(c, "truck")


# --- 7. Stadtbus -----------------------------------------------------------------------------------

def bus():
    """Runder Stadtbus: große Scheiben, Zielanzeige, zwei Türen rechts, Sitzreihen und Haltestangen."""
    screen_a, screen_b = (-4.13, 1.10), (-3.99, 2.30)
    back_a, back_b = (4.12, 1.36), (4.04, 2.34)
    s = Shell(1.16, [(-4.04, 0.34), (-4.14, 0.66), screen_a, screen_b, (-3.72, 2.88), (3.70, 2.88), back_b, back_a, (4.13, 0.80), (4.06, 0.34)],
              [0, 0.16, 0.5, 0.5, 0.42, 0.42, 0.4, 0.5, 0.2, 0], belt=1.16, sill=0.44, tumble=0.05, shoulder=0.012, nose=0.05, tail=0.04,
              bow=(0.20, 0.10), bow_from=(-3.3, 3.3), crown=0.05, flare=0.0, wheels=(), wheel_r=0.45, rim=0.20, step=0.36)
    c = Car(shell=s, wheel_r=0.45, wheel_x=0.98, wheel_h=0.14, front_z=-2.45, rear_z=2.30, arch_r=0.525, floor_y=0.66, cowl=1.20,
            strut=0.38, spring_top=0.8, rim="truck", lift=1.35, rear="leaf", handle_mat="dark")
    c.stage = lib.Stage("SWF_Bus", "cars/bus.glb", "Bus", LAYERS)

    c.axles = car.Axles(c.front_z, c.rear_z, c.wheel_x, c.wheel_r, c.strut)
    c.axles.coil = (10, 6)
    f = c.part("Frame", CHASSIS, (0, 0.55, 0))
    car.ladder(f, 0.42, 0.50, -3.85, 3.85, [(z, 0.08) for z in (-3.8, -1.9, -0.6, 0.7, 1.7, 3.0, 3.8)], 0.12)
    car.strut_towers(f, c.axles)
    f.build()
    e = c.part("Engine", CHASSIS, (0, 0.75, 1.6), (0, 0.72, 3.45))                                         # Heckmotor
    xf = shift(0, 0.74, 3.40) @ Matrix.Rotation(math.pi, 4, "Y") @ shift(0, -0.68, 1.70)
    stamp(e, car.engine_block, xf)
    stamp(e, car.radiator, xf)
    e.build()
    x = c.part("Exhaust", CHASSIS, (0, 0.10, 1.05))
    x.tube([(-0.2, 0.55, 3.5), (-0.4, 0.42, 3.6), (-0.7, 0.42, 3.75), (-0.7, 0.42, 4.16)], 0.032, "steel")
    x.box((-0.55, 0.42, 3.60), (0.30, 0.16, 0.36), "steel", 0.05, seg=3)
    x.build()
    t = c.part("Tank", CHASSIS, (-1.35, 0.35, 0))
    t.box((-0.78, 0.46, -0.6), (0.50, 0.26, 0.90), "ink", 0.06, seg=3)
    for dz in (-0.28, 0.28):
        t.box((-0.78, 0.46, -0.6 + dz), (0.515, 0.275, 0.05), "steel", 0.06, seg=3)
    t.build()
    car.front_axle(c.axles, driven=False)
    car.leaf_axle(c.axles)
    car.wheels(c, c.rim)

    p = c.part("Floor", FLOOR, (0, 1.35, 0))
    p.box((0, c.floor_y - 0.045, 0), (2.10, 0.05, 7.80), "lining", 0.01)
    p.box((0, c.floor_y - 0.013, 0), (0.80, 0.025, 7.3), "dark", 0.008)
    p.box((0, 0.93, -3.74), (1.90, 0.50, 0.03), "dark", 0.01)
    for sd in (-1, 1):
        car.arch_box(p, sd, c.rear_z, 0.80, c.tunnel(c.rear_z), c.wheel_r, rad=c.arch_r + 0.01, low=0.62)
        car.arch_box(p, sd, c.front_z, 0.80, c.tunnel(c.front_z), c.wheel_r, "lining", rad=c.arch_r + 0.01, low=0.50)
        p.box((sd * 0.92, 1.03, c.front_z), (0.26, 0.10, 1.10), "lining", 0.03)
    p.box((0, 0.98, 3.52), (2.06, 0.64, 0.70), "lining", 0.04)                                             # Motorkasten unter der Rückbank
    p.build()
    c.cockpit(-3.46, -0.62, 0.98)
    c.seat("SeatL", -0.62, -2.66, back=0.72)
    d = c.part("DriverWall", CABIN, (0, 1.95, 0))
    d.box((-0.62, 1.20, -2.16), (0.84, 1.06, 0.035), "lining", 0.012)
    d.rod((-0.20, 0.66, -2.16), (-0.20, 2.76, -2.16), 0.020, "accent", seg=10)
    d.build()
    n = 0
    for z in (-1.36, -0.48, 0.40, 1.28):                                                                    # Doppelsitze
        for sd in (-1, 1):
            if sd > 0 and -0.9 < z < 0.9:
                continue                                                                                    # Platz an der Mitteltür
            n += 1
            q = c.part("Seats%d" % n, CABIN, (sd * 0.30, 1.95, 0.10), (sd * 0.70, c.floor_y, z))
            for dx in (-0.225, 0.225):
                car.seat(q, sd * 0.70 + dx, c.floor_y, z, 0.43, "bench", 0.52, rest=False)
            q.tube([(sd * 0.50, 1.24, z + 0.36), (sd * 0.50, 1.38, z + 0.385), (sd * 0.90, 1.38, z + 0.385), (sd * 0.90, 1.24, z + 0.36)], 0.016, "accent", seg=6)
            q.build()
    c.bench("SeatRear", 3.46, 1.96, y=1.24, mat="bench", back=0.46, rest=False, explode=(0, 1.95, 0.55))
    r = c.part("Poles", CABIN, (0, 2.3, 0))
    for sd in (-1, 1):
        r.tube([(sd * 0.40, 2.36, -1.9), (sd * 0.40, 2.36, 2.8)], 0.018, "accent", seg=8)
        for z in (-0.92, 0.84, 2.7):
            r.rod((sd * 0.40, 0.66, z), (sd * 0.40, 2.72, z), 0.018, "accent", seg=8, r=0.0)
        for z in (-1.5, -0.4, 0.4, 1.3, 2.2):
            r.box((sd * 0.40, 2.27, z), (0.02, 0.16, 0.10), "trim", 0.008, seg=1)
    r.build()

    # Scheiben: links durchgehend, rechts um die Türen herum
    lo, hi = 1.20, 2.30

    def bay(z0, z1):
        return [(z0, lo), (z0, hi), (z1, hi), (z1, lo)]
    windows = [("Windscreen", "Body", pane_cut(screen_a, screen_b, 1.00, 0.95, (0.05, 0.02), 0.18, depth=0.45)),
               ("GlassRear", "Body", pane_cut(back_a, back_b, 0.86, 0.82, (0.04, 0.04), 0.14))]
    for i, (z0, z1) in enumerate(((-3.70, -2.92), (-2.80, -1.72), (-1.60, -0.52), (-0.40, 0.68), (0.80, 1.88), (2.00, 3.08), (3.20, 3.74))):
        windows.append(("GlassSideL%d" % (i + 1), "Body", side_cut(bay(z0, z1), -1, 0.11, 0.6, 1.6)))
    for i, (z0, z1) in enumerate(((-2.80, -1.72), (-1.60, -0.68), (0.96, 1.92), (2.04, 3.08), (3.20, 3.74))):
        windows.append(("GlassSideR%d" % (i + 1), "Body", side_cut(bay(z0, z1), 1, 0.11, 0.6, 1.6)))
    leaves = [("DoorFront", -3.70, -2.98), ("DoorMidA", -0.52, 0.125), ("DoorMidB", 0.14, 0.785)]
    panels = []
    for name, z0, z1 in leaves:
        panels.append((name, side_cut([(z0, 0.46), (z0, 2.42), (z1, 2.42), (z1, 0.46)], 1, 0.06, 0.6, 1.6)))
        windows.append(("Glass" + name, name, side_cut([(z0 + 0.09, 0.66), (z0 + 0.09, 2.32), (z1 - 0.09, 2.32), (z1 - 0.09, 0.66)], 1, 0.09, 0.6, 1.6)))
    skin = s.carve((c.front_z, c.rear_z), panels, windows, arch_r=c.arch_r)
    b = c.body(skin, 0.026)
    b.build()
    for name, z0, z1 in leaves:
        front = name != "DoorMidB"
        at = (s.side_x(1.4, z0 if front else z1), 1.4, z0 + 0.02 if front else z1 - 0.02)
        d = c.part(name, PANELS, (1.25, 2.95, -0.2 if front else 0.2), at, opens=(Y, 1.35 if front else -1.35)).skin(skin[name])
        hz = z1 - 0.05 if front else z0 + 0.05
        hx = s.side_x(1.4, hz)
        d.rod((hx + 0.018, 1.20, hz), (hx + 0.018, 1.75, hz), 0.012, "accent", seg=8)
        d.build()
        CarPart("Glass" + name, PANELS, (0.35, 0, 0), at, parent=name).skin(skin["Glass" + name]).build()
    for name in [w[0] for w in windows if w[0].startswith("GlassSide")]:
        c.screen(name, skin, (-1.0 if "L" in name[9:] else 1.0, 2.95, 0))
    c.screen("GlassRear", skin, (0, 2.95, 1.0))
    c.steep_screen(skin, (-0.72, 0.16), (1.13, 1.42), 0.42, (0, 2.95, -1.4))

    f = c.part("Front", PANELS, (0, 2.95, -1.0))
    s.pad(f, "front", (0, 2.505), (1.36, 0.23), "ink", d=0.030, r=0.06, cuts=(10, 2))                     # Zielanzeige
    s.pad(f, "front", (0, 0.86), (0.30, 0.11), "accent", d=0.018, r=0.04)
    for sd in (-1, 1):
        s.pad(f, "front", (sd * 0.76, 0.79), (0.46, 0.21), "trim", d=0.014, r=0.08, cuts=(4, 1))
        for x, r_ in ((0.855, 0.075), (0.665, 0.068)):
            q, out = s.at("front", sd * x, 0.79)
            car.lens(f, q, out, r_, "light", "chrome", depth=0.050, seg=20)
        s.pad(f, "front", (sd * 0.98, 0.95), (0.075, 0.075), "blink", d=0.022, r=0.025)
    for sd in (-1, 1):                                                                                      # Hängende Außenspiegel
        f.tube([(sd * 1.00, 2.42, -3.72), (sd * 1.16, 2.44, -4.02), (sd * 1.24, 2.36, -4.12), (sd * 1.24, 2.20, -4.13)], 0.022, "ink", seg=8)
        f.box((sd * 1.24, 2.02, -4.13), (0.17, 0.36, 0.09), "trim", 0.04, seg=3)
        f.box((sd * 1.24, 2.02, -4.083), (0.135, 0.31, 0.006), "steel", 0.0)
    f.build()
    v = c.part("SideSign", PANELS, (1.2, 2.95, 0))
    s.pad(v, "right", (-2.26, 2.505), (0.86, 0.19), "ink", d=0.016, r=0.05, cuts=(2, 2))
    v.build()
    l = c.part("LightsRear", PANELS, (0, 2.95, 1.0))
    for sd in (-1, 1):
        for y, r_, mat in ((1.13, 0.072, "rear"), (0.95, 0.060, "blink"), (0.80, 0.050, "rear")):
            q, out = s.at("rear", sd * 0.90, y)
            car.lens(l, q, out, r_, mat, "chrome", depth=0.030, seg=18)
    s.pad(l, "rear", (0, 0.93), (1.10, 0.30), "dark", d=0.012, r=0.06, cuts=(6, 1))
    rows(l, s, "rear", 0, (0.85, 0.91, 0.97, 1.03), (1.00, 0.018), "ink", 0.022, 0.006)
    s.pad(l, "rear", (0, 2.50), (0.50, 0.19), "ink", d=0.022, r=0.05, cuts=(4, 2))
    l.build()
    p = c.bumper("BumperFront", 0.50, 0.22, 0.05, "dark", 0.60, strip=None)
    c.plate(p, "front", 0.50, 0.055, 0.42)
    p.build()
    p = c.bumper("BumperRear", 0.52, 0.22, 0.05, "dark", 0.60, front=False, strip=None)
    c.plate(p, "rear", 0.52, 0.055, 0.42)
    p.build()
    u = c.part("RoofUnits", PANELS, (0, 4.0, 0))
    for z, w in ((-1.9, 1.5), (1.7, 1.9)):
        u.box((0, 2.93, z), (1.30, 0.17, w), "trim", 0.07, seg=3)
        for i in range(5):
            u.box((0, 3.016, z - 0.36 + i * 0.18), (0.90, 0.012, 0.05), "dark", 0.004, seg=1)
    u.box((0, 2.90, 0.0), (0.70, 0.08, 0.70), "dark", 0.03)                                                # Dachluke
    u.build()

    x = c.extra("BikeRack", (0, 1.9, -2.2), (0, 0.7, -4.3))                                               # Fahrräder vor der Front
    for sd in (-1, 1):
        x.tube([(sd * 0.34, 0.50, -4.10), (sd * 0.34, 0.50, -4.62), (sd * 0.34, 0.64, -4.66)], 0.022, "ink", seg=8)
    x.box((0, 0.535, -4.44), (1.46, 0.025, 0.09), "ink", 0.008)
    ex.bicycle(x, shift(0, 0.55, -4.44) @ Matrix.Rotation(math.pi * 0.5, 4, "Y"), "accent")
    x.build()
    x = c.extra("RoofAd", (0, 4.6, 0), (0, 2.95, 0))                                                      # Werbeaufsteller auf dem Dach
    for sd in (-1, 1):
        x.box((sd * 0.62, 3.14, 0.0), (0.045, 0.40, 2.96), "sign", 0.018)
        x.box((sd * 0.62, 2.93, 0.0), (0.07, 0.05, 3.02), "steel", 0.012)
    for z in (-1.30, 0.0, 1.30):
        x.box((0, 2.97, z), (1.20, 0.05, 0.06), "steel", 0.012)
    x.build()
    finish(c, "bus")


BUILDERS = {"compact": compact, "sedan": sedan, "suv": suv, "roadster": roadster, "pickup": pickup, "truck": truck, "bus": bus,
            **cars_special.BUILDERS, **cars_delivery.BUILDERS, "wheels": rims}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = args[args.index("--only") + 1].split(",") if "--only" in args else list(BUILDERS)
    for name in only:
        # Szenen der vorigen Typen weg, sonst hängt Blender „.001“ an gleiche Bauteilnamen
        for scene in [s for s in bpy.data.scenes if s.name.removeprefix("SWF_").removesuffix("Lod").lower() in BUILDERS]:
            for ob in list(scene.collection.all_objects):
                bpy.data.objects.remove(ob, do_unlink=True)
            bpy.data.scenes.remove(scene)
        BUILDERS[name]()


main()
