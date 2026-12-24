"""Angelzeug für „Gone Phishing“: Rute, Ständer, Preistafel mit Waage, Kescher, Pose und eine Möwe im Flug.

Ergebnis: assets/models/fishing.glb mit
    angelrute     Gegenstand, heißt wie die id in data/tools/; Ursprung in der Mitte, Spitze nach +Y, Rolle nach +Z.
                  Der Blank ist eine Kette „Seg1…Seg5“ (jedes Glied hängt am vorigen, Ursprung am Gelenk),
                  damit ihn das Spiel biegen kann; „Crank“ ist die Kurbel, sie dreht sich um x.
    rod_stand     Ständer für drei Ruten, Vorderseite −Z; „texts“ und „rods“ in den Extras
    price_board   Tafel mit Federwaage, Vorderseite −Z; „Needle_Scale“ ist ihr Zeiger, „texts“ in den Extras
    landing_net   Kescher, Ursprung am Griff, Reif nach −Z, Öffnung nach oben
    bobber        Pose, Ursprung auf der Wasserlinie
    seagull       Möwe im Flug, Kopf nach −Z; „Wing_L“ und „Wing_R“ mit dem Ursprung an der Schulter

    blender -b --factory-startup -P tools/blender/build_fishing.py -- --preview <ordner>
"""

import importlib
import math
import os
import random
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from swf_lib import X, Y, Z, ball, prism, rounded
from tech_parts import Model

AX = -0.040                   # Achse des Blanks (z)
JOINTS = [-0.200, 0.110, 0.370, 0.585, 0.755, 0.875]
RADII = [0.0088, 0.0072, 0.0056, 0.0042, 0.0031, 0.0021]


def cone(p, y0, y1, r0, r1, mat, x=0.0, z=0.0, seg=12):
    p.turned([(y0, 0.0), (y0, r0), (y1, r1), (y1, 0.0)], mat, (x, 0, z), "y", seg)


def rod():
    p = Model("angelrute")
    p.turned([(-0.875, 0.0), (-0.875, 0.0115), (-0.868, 0.0135), (-0.850, 0.0135), (-0.846, 0.0125), (-0.846, 0.0)], "fi_pupil", (0, 0, AX), "y", 16)
    p.turned([(-0.846, 0.0), (-0.846, 0.0120), (-0.800, 0.0130), (-0.700, 0.0118), (-0.600, 0.0122), (-0.480, 0.0136), (-0.470, 0.0125), (-0.470, 0.0)], "fi_cork", (0, 0, AX), "y", 16)
    for y in (-0.790, -0.735, -0.655, -0.560):                                  # Kork hat Poren und Fugen
        p.torus((0, y, AX), 0.0121, 0.0008, "fi_cork_dark", "y", 16, 5)
    p.turned([(-0.470, 0.0), (-0.470, 0.0112), (-0.455, 0.0126), (-0.448, 0.0112), (-0.305, 0.0112), (-0.298, 0.0126), (-0.286, 0.0112), (-0.286, 0.0)], "fi_pupil", (0, 0, AX), "y", 16)
    p.turned([(-0.286, 0.0), (-0.286, 0.0122), (-0.270, 0.0134), (-0.215, 0.0110), (-0.205, 0.0098), (-0.205, 0.0)], "fi_cork", (0, 0, AX), "y", 16)
    for y, m in ((-0.462, "fi_gold"), (-0.292, "fi_gold")):
        p.torus((0, y, AX), 0.0122, 0.0018, m, "y", 16, 6)
    # Stationärrolle: Fuß, Gehäuse, Spule mit Schnur, Bügel
    p.box((0, -0.375, AX + 0.0125), (0.012, 0.090, 0.006), "fi_reel", 0.0025)
    p.box((0, -0.385, AX + 0.030), (0.010, 0.022, 0.034), "fi_reel", 0.004)
    p.box((0, -0.398, AX + 0.063), (0.030, 0.048, 0.036), "fi_reel", 0.012, seg=3)
    p.cyl((0, -0.372, AX + 0.064), 0.0205, 0.012, "fi_reel_dark", "y", seg=18, r=0.003)
    p.turned([(-0.366, 0.0), (-0.366, 0.0215), (-0.361, 0.0225), (-0.357, 0.0165), (-0.336, 0.0165), (-0.332, 0.0205), (-0.326, 0.0195), (-0.326, 0.0)], "fi_gold", (0, 0, AX + 0.064), "y", 20)
    p.turned([(-0.357, 0.0), (-0.357, 0.0182), (-0.336, 0.0182), (-0.336, 0.0)], "fi_line", (0, 0, AX + 0.064), "y", 20)
    p.cyl((0, -0.323, AX + 0.064), 0.0075, 0.008, "fi_reel_dark", "y", seg=12, r=0.002)
    p.tube([(-0.0225, -0.368, AX + 0.064), (-0.0250, -0.345, AX + 0.060), (-0.0180, -0.326, AX + 0.048), (0.0, -0.318, AX + 0.042), (0.0180, -0.326, AX + 0.048), (0.0230, -0.345, AX + 0.060), (0.0225, -0.368, AX + 0.064)], 0.0014, "silver", seg=6)
    p.cyl((-0.0350, -0.398, AX + 0.063), 0.0090, 0.040, "fi_reel_dark", "x", seg=14, r=0.003)                       # Rücklaufsperre, hält das Maß im Lot
    p.build(40)
    c = Model("Crank", origin=(0.015, -0.398, AX + 0.063), parent="angelrute")
    c.cyl((0.0205, -0.398, AX + 0.063), 0.0070, 0.013, "fi_reel_dark", "x", seg=12, r=0.002)
    c.tube([(0.0260, -0.398, AX + 0.063), (0.0290, -0.412, AX + 0.063), (0.0320, -0.436, AX + 0.063)], 0.0032, "silver", seg=8)
    c.turned([(0.0300, 0.0), (0.0300, 0.0055), (0.0360, 0.0085), (0.0500, 0.0085), (0.0550, 0.0060), (0.0550, 0.0)], "fi_cork", (0, -0.438, AX + 0.063), "x", 14)
    c.build(40)
    up = "angelrute"
    for k in range(5):
        a, b, r0, r1 = JOINTS[k], JOINTS[k + 1], RADII[k], RADII[k + 1]
        s = Model("Seg%d" % (k + 1), origin=(0, a, AX), parent=up)
        cone(s, a - 0.004, b, r0, r1, ("fi_rod", "fi_rod", "fi_rod", "fi_rod_light", "fi_rod_light")[k], z=AX, seg=10)
        g = b - 0.014 if k < 4 else b - 0.003                                    # Ringe unter dem Blank, umwickelt
        ring = (0.0150, 0.0110, 0.0080, 0.0062, 0.0046)[k]
        s.torus((0, g, AX + r1 + ring + 0.001), ring, 0.0013, "silver", "y", 14, 6)
        s.rod((0, g - 0.012, AX + r1 * 0.6), (0, g, AX + r1 + 0.002), 0.0013, "silver", seg=6, r=0.0)
        for d, m in ((-0.018, "fi_badge"), (-0.010, "fi_gold")):
            if k < 4:
                s.cyl((0, g + d, AX), r1 + 0.0013, 0.007, m, "y", seg=10, r=0.0006)
        s.build(40)
        up = "Seg%d" % (k + 1)


def stand():
    p = Model("rod_stand")
    rng = random.Random(4)
    for s in (-1, 1):
        p.box((s * 0.43, 0.70, 0.06), (0.070, 1.40, 0.070), "boat_teak_dark", 0.012, rot=(0, 0, s * 0.010))
        p.box((s * 0.43, 0.035, -0.02), (0.075, 0.070, 0.34), "boat_teak_dark", 0.012)
        p.merge(ball(0.045), "fi_badge", Matrix.Translation(Vector((s * 0.437, 1.42, 0.06))) @ Matrix.Diagonal(Vector((1, 0.62, 1, 1))))
    p.box((0, 0.090, -0.075), (0.92, 0.045, 0.15), "boat_teak", 0.010)                       # unten stehen die Griffe, oben lehnt der Blank
    p.box((0, 0.128, -0.150), (0.92, 0.060, 0.020), "boat_teak_dark", 0.006)
    p.box((0, 0.90, 0.050), (0.92, 0.075, 0.035), "boat_teak", 0.010)
    for k in range(4):
        p.rod((-0.42 + 0.28 * k, 0.915, 0.04), (-0.42 + 0.28 * k, 0.935, -0.050), 0.013, "boat_teak_dark", 8, 0.004)
    for k in range(3):                                                                        # Kerben mit Filz
        p.cyl((-0.28 + 0.28 * k, 0.114, -0.075), 0.026, 0.006, "fi_reel_dark", "y", seg=16, r=0.0015)
    for k, (y, h) in enumerate(((1.285, 0.150), (1.130, 0.115))):                              # Schild vor den Ruten, auf Klötzen
        p.box((0, y, -0.064), (0.98 - 0.06 * k, h, 0.026), "boat_stripe", 0.008, rot=(0, 0, 0.012 if k else -0.008))
        for s in (-1, 1):
            p.box((s * 0.43, y, -0.013), (0.050, 0.055, 0.082), "boat_teak_dark", 0.006)
    for x, y in ((-0.43, 1.285), (0.43, 1.285), (-0.40, 1.13), (0.40, 1.13)):
        p.cyl((x, y, -0.079), 0.0085, 0.006, "fi_boot_brass", "z", seg=8, r=0.002)
    p.turned([(0.0, 0.0), (0.0, 0.058), (0.085, 0.062), (0.088, 0.066), (0.092, 0.060), (0.075, 0.054), (0.075, 0.0)], "fi_badge", (0.560, 0.0, -0.07), "y", 20)      # Köderdose
    p.turned([(0.072, 0.0), (0.072, 0.0535), (0.080, 0.030), (0.083, 0.0)], "fi_boot", (0.560, 0.0, -0.07), "y", 18)
    for k in range(5):                                                                        # Würmer. Sie wissen noch nichts
        a = k * 1.35
        x, z = 0.560 + 0.026 * math.cos(a), -0.07 + 0.026 * math.sin(a)
        h = 0.022 + 0.016 * rng.random()
        p.tube([(x, 0.076, z), (x + 0.006, 0.084 + h * 0.6, z + 0.004), (x - 0.004, 0.084 + h, z + 0.010), (x - 0.010, 0.080 + h * 0.8, z + 0.014)], 0.0050, "fi_badge_soft", seg=7)
    p.torus((-0.485, 0.62, 0.01), 0.085, 0.010, "boat_rubber", "x", 24, 7)                      # Seilrolle am Pfosten
    p.torus((-0.488, 0.61, 0.012), 0.070, 0.009, "boat_sail", "x", 24, 7)
    ob = p.build(40)
    ob["texts"] = {"head": [0.0, 1.285, -0.0810, 0.76, 0.105], "line": [0.0, 1.130, -0.0810, 0.72, 0.062]}
    ob["rods"] = [[-0.28 + 0.28 * k, 0.992, -0.030] for k in range(3)]


def board():
    p = Model("price_board")
    p.box((0, 0.95, 0.045), (0.070, 1.90, 0.070), "boat_teak_dark", 0.012)
    p.box((0, 0.030, 0.045), (0.34, 0.060, 0.30), "boat_teak_dark", 0.014)
    p.box((0, 1.150, 0.000), (0.60, 0.660, 0.030), "boat_teak", 0.010)                       # Tafel im Rahmen
    p.box((0, 1.150, -0.0145), (0.545, 0.605, 0.010), "fi_slate", 0.004)
    p.box((0, 0.835, -0.030), (0.58, 0.018, 0.040), "boat_teak_dark", 0.005)
    for x, m in ((-0.18, "white"), (-0.13, "fi_badge_soft"), (0.20, "fi_perch_fin")):
        p.rod((x, 0.849, -0.036), (x + 0.045, 0.849, -0.032), 0.0050, m, 8, 0.001)
    p.box((0, 1.560, 0.000), (0.66, 0.125, 0.030), "boat_stripe", 0.010, rot=(0, 0, 0.012))
    p.tube([(0, 1.840, 0.045), (0.12, 1.875, 0.045), (0.36, 1.860, 0.045), (0.44, 1.800, 0.045)], 0.012, "fi_reel_dark", seg=10)       # Galgen mit Federwaage
    p.torus((0.44, 1.785, 0.045), 0.014, 0.0035, "silver", "z", 16, 6)
    p.cyl((0.44, 1.680, 0.045), 0.092, 0.046, "fi_badge", "z", seg=32, r=0.010)
    p.cyl((0.44, 1.680, 0.0205), 0.078, 0.004, "fi_eye", "z", seg=32, r=0.0)
    for k in range(13):
        a = math.radians(220 - k * 260 / 12)
        r0, r1 = (0.058, 0.072) if k % 3 == 0 else (0.064, 0.072)
        p.rod((0.44 - math.cos(a) * r0, 1.680 + math.sin(a) * r0, 0.0180), (0.44 - math.cos(a) * r1, 1.680 + math.sin(a) * r1, 0.0180), 0.0016, "fi_pupil", seg=5, r=0.0)
    p.rod((0.44, 1.590, 0.045), (0.44, 1.520, 0.045), 0.0045, "silver", 8, 0.001)
    p.tube([(0.44, 1.522, 0.045), (0.44, 1.490, 0.045), (0.452, 1.468, 0.045), (0.470, 1.476, 0.045), (0.472, 1.494, 0.045)], 0.0050, "silver", seg=8)
    ob = p.build(40)
    ob["texts"] = {"head": [0.0, 1.560, -0.0165, 0.60, 0.085], "chalk": [0.0, 1.150, -0.0205, 0.50, 0.560]}
    n = Model("Needle_Scale", origin=(0.44, 1.680, 0.0160), parent="price_board")
    n.merge(prism([(-0.0045, -0.014), (0.0045, -0.014), (0.0012, 0.060), (-0.0012, 0.060)], X, Y, Z, -0.0012, 0.0012), "fi_pupil", Matrix.Translation(Vector((0.44, 1.680, 0.0160))))
    n.cyl((0.44, 1.680, 0.0145), 0.0095, 0.005, "fi_gold", "z", seg=14, r=0.001)
    n.build(40)


def net():
    p = Model("landing_net")
    p.rod((0, 0, 0.14), (0, 0, -0.62), 0.0135, "boat_teak", 12, 0.004)
    p.rod((0, 0, 0.17), (0, 0, -0.06), 0.0175, "fi_cork", 14, 0.006)
    p.torus((0, 0, 0.165), 0.0160, 0.0040, "fi_gold", "z", 14, 6)
    c, rx, rz = Vector((0, 0, -0.90)), 0.235, 0.290
    hoop = [(c.x + rx * math.sin(a), 0.0, c.z + rz * math.cos(a)) for a in [math.tau * k / 36 for k in range(37)]]
    p.tube(hoop, 0.0105, "boat_teak_dark", seg=8)
    p.box((0, 0, -0.615), (0.034, 0.030, 0.060), "fi_boot_brass", 0.008)
    deep = 0.26
    def point(a, t):                                                             # Beutel: oben am Reif, unten rund
        k = math.cos(t * math.pi / 2) ** 0.6
        return (c.x + rx * k * math.sin(a), -deep * math.sin(t * math.pi / 2), c.z + rz * k * math.cos(a))
    n = 16
    for k in range(n):                                                           # zwei Scharen schräger Fäden ergeben Maschen
        for turn in (-1, 1):
            pts = [point(math.tau * k / n + turn * t * 1.1, t) for t in [i / 8 for i in range(9)]]
            p.tube(pts, 0.0022, "fi_net", seg=4)
    p.build(40)


def bobber():
    p = Model("bobber")
    p.turned([(-0.030, 0.0), (-0.030, 0.006), (-0.018, 0.024), (0.0, 0.0290), (0.0, 0.0)], "fi_eye", (0, 0, 0), "y", 20)
    p.turned([(0.0, 0.0), (0.0, 0.0290), (0.018, 0.0240), (0.031, 0.0080), (0.031, 0.0)], "fi_badge", (0, 0, 0), "y", 20)
    p.torus((0, 0, 0), 0.0288, 0.0016, "fi_pupil", "y", 22, 6)
    p.cyl((0, 0.052, 0), 0.0038, 0.046, "fi_eye", "y", seg=8, r=0.001)
    p.cyl((0, 0.086, 0), 0.0056, 0.024, "fi_perch_fin", "y", seg=10, r=0.002)
    p.cyl((0, -0.040, 0), 0.0034, 0.024, "fi_pupil", "y", seg=8, r=0.001)
    p.build(40)


def seagull():
    p = Model("seagull")
    rows = [(-0.215, 0.028, 0.004, 0.004, 0.004), (-0.190, 0.026, 0.024, 0.022, 0.022), (-0.150, 0.022, 0.034, 0.032, 0.032), (-0.095, 0.006, 0.038, 0.044, 0.042), (0.0, 0.0, 0.042, 0.050, 0.052), (0.110, 0.004, 0.028, 0.032, 0.036), (0.180, 0.010, 0.010, 0.010, 0.020)]
    rings = []
    for z, y, up, down, w in rows:
        rings.append([(math.cos(math.tau * k / 14) * w, y + math.sin(math.tau * k / 14) * (up if math.sin(math.tau * k / 14) > 0 else down), z) for k in range(14)])
    p.loft(rings, "white")
    p.turned([(-0.048, 0.0), (-0.048, 0.0030), (-0.030, 0.0085), (0.0, 0.0110), (0.0, 0.0)], "fi_duck_bill", (0, 0.024, -0.205), "z", 10)
    for s in (-1, 1):
        p.merge(ball(0.0062), "fi_pupil", Matrix.Translation(Vector((s * 0.0235, 0.034, -0.178))))
        p.rod((s * 0.014, -0.036, 0.070), (s * 0.014, -0.030, 0.170), 0.0042, "fi_duck_bill", 6, 0.001)
    p.merge(prism(rounded([(-0.020, 0.150), (-0.052, 0.250), (0.0, 0.262), (0.052, 0.250), (0.020, 0.150)], 0.008, 2), X, Z, Y, 0.006, 0.013), "white")
    p.build(50)
    for s, name in ((-1, "Wing_L"), (1, "Wing_R")):
        w = Model(name, origin=(s * 0.040, 0.022, -0.030), parent="seagull")
        poly = [(0.0, -0.075), (0.170, -0.105), (0.330, -0.060), (0.440, 0.010), (0.300, 0.020), (0.150, 0.050), (0.0, 0.070)]
        w.merge(prism(rounded([(s * a, b - 0.030) for a, b in poly], 0.012, 2), X, Z, Y, 0.018, 0.027), "fi_gull")
        w.merge(prism(rounded([(s * a, b - 0.030) for a, b in [(0.315, -0.066), (0.446, 0.011), (0.300, 0.022)]], 0.004, 2), X, Z, Y, 0.0165, 0.0285), "fi_pupil")
        w.build(50)


stage = lib.Stage("SWF_Fishing", "fishing.glb", "Fishing")
rod()
stand()
board()
net()
bobber()
seagull()
tech.shelve()
preview = sys.argv.index("--preview") if "--preview" in sys.argv else -1
folder = sys.argv[preview + 1] if preview >= 0 else ""
if preview >= 0:
    del sys.argv[preview:preview + 2]
result = stage.finish()
print("FISHING", result["total"], result["tris"])
if folder:
    import bpy
    stage.preview(folder, [("all", (0.0, 0.3, 1.0), 0.0)], (200, 120))
    bpy.context.window.scene = stage.scene
    cam = stage.scene.camera
    stage.scene.render.resolution_x, stage.scene.render.resolution_y = 1000, 800
    segs = ["Seg%d" % k for k in range(1, 6)]
    for name, picks, mid, dist in (("rod", ["angelrute", "Crank"] + segs, (0, -0.33, 0), 0.75), ("stand", ["rod_stand"], (0.05, 0.72, 0), 3.4), ("board", ["price_board", "Needle_Scale"], (0.1, 1.2, 0), 2.6),
                                   ("net", ["landing_net"], (0, -0.08, -0.55), 2.1), ("bobber", ["bobber"], (0, 0.03, 0), 0.40), ("gull", ["seagull", "Wing_L", "Wing_R"], (0, 0, 0), 1.6)):
        for key, part in lib.PARTS.items():
            part.object.hide_render = key not in picks
        top = lib.PARTS[picks[0]].object
        top.animation_data_clear()
        c = top.matrix_world @ (lib.G2B @ Vector(mid))
        d = (lib.G2B @ Vector((0.55, 0.42, -0.85 if name != "rod" else 0.85))).normalized()
        cam.location = c + d * dist
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        stage.scene.render.filepath = os.path.join(folder, "fishing_%s.png" % name)
        bpy.ops.render.render(write_still=True, scene=stage.scene.name)
