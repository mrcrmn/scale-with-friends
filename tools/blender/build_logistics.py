"""Fördertechnik für Etappe 3 und 4: Hubwagen, Sackkarre, Gabelstapler. Ergebnis: assets/models/logistics.glb.

Ursprung auf dem Boden, vorne ist -Z (Gabelspitzen). Alles, was sich bewegt, ist ein eigenes Teil mit dem
Ursprung am Gelenk; Sitzpunkt, Hub und Radgrößen stehen als „extras“ am Modell.

    blender -b --factory-startup -P tools/blender/build_logistics.py
"""

import importlib
import math
import os
import sys

from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import yard_parts as yard

importlib.reload(yard)
from swf_lib import X, Y, Z, cut, ribbon
from tech_parts import Model, circle, rect, slab, soften


def wheel(name, parent, at, r, w, rim, tread=0, bolts=5):
    """Rad um die x-Achse; tread = Zahl der Stollen."""
    p = Model(name, origin=at, parent=parent)
    h = w * 0.5
    p.turned([(-h * 0.72, r * 0.56), (-h, r * 0.66), (-h, r * 0.88), (-h * 0.72, r * (0.97 if tread else 1.0)), (h * 0.72, r * (0.97 if tread else 1.0)),
              (h, r * 0.88), (h, r * 0.66), (h * 0.72, r * 0.56)], "ink", at, "x", 16)
    out = 1 if at[0] > 0 else -1                                               # außen Felge mit Bolzen, innen nur eine Scheibe
    face_out = [(h * 0.80, 0.0), (h * 0.80, r * 0.20), (h * 0.50, r * 0.26), (h * 0.35, r * 0.46), (h * 0.78, r * 0.62)]
    profile = [(-h * 0.60, 0.0), (-h * 0.60, r * 0.62)] + face_out[::-1]
    p.turned(profile if out > 0 else [(-a, b) for a, b in reversed(profile)], rim, at, "x", 14)
    for k in range(tread):
        t = math.tau * k / tread
        for s in (-1, 1):
            a = t + s * 0.25 * math.tau / tread
            p.box((at[0] + s * h * 0.46, at[1] + math.cos(a) * r * 0.965, at[2] + math.sin(a) * r * 0.965), (h * 0.95, r * 0.07, r * 0.15), "ink", 0.0,
                  rot=(a, 0, s * 0.0))
    for s in (out,):
        for k in range(bolts):
            t = math.tau * k / bolts
            p.cyl((at[0] + s * h * 0.52, at[1] + math.cos(t) * r * 0.35, at[2] + math.sin(t) * r * 0.35), r * 0.055, h * 0.30, "steel", "x", seg=6, r=0.0)
    p.build()


def ton(q, text, x, y, h, z):
    """Traglast „2.5 t“, mittig um x."""
    w = h * 0.52
    x0 = x - w * 2.15
    end = yard.digits(q, text, x0, y, h, "white", z, 0.5) + w * 0.25
    t = h * 0.14
    q.quads([(end + t, y, t, h), (end + t, y + h * 0.20, w * 0.95, t), (end + t * 2.0, y - h * 0.5 + t * 0.5, t, t)], "white", z)


# --- Gabelstapler -----------------------------------------------------------------------------------

def forklift():
    """Elektrostapler 1,16 breit, 2,16 hoch, mit Gabeln 3,3 lang."""
    me = "gabelstapler"
    p = Model(me)
    # Rahmen: Armaturenbrett, Trittblech und Sitzkasten in einem Zug
    side = [(-0.60, 0.24), (-0.60, 0.84), (-0.52, 0.98), (-0.42, 0.98), (-0.34, 0.44), (0.02, 0.44), (0.08, 0.86), (0.16, 0.92), (0.74, 0.92), (0.74, 0.24)]
    body = slab(side, "ind_yellow", Z, Y, X, -0.36, 0.36, 0.05, 3)
    soften(body, 0.018, 1)
    p.skin([body])
    p.box((0, 0.446, -0.155), (0.60, 0.016, 0.33), "ink", 0.0)                 # Riffelgummi im Fußraum
    for k in range(5):
        p.box((0, 0.458, -0.275 + k * 0.060), (0.54, 0.010, 0.022), "dark", 0.0)
    for s in (-1, 1):                                                          # Schweller mit Trittstufe
        p.box((s * 0.43, 0.30, 0.02), (0.18, 0.12, 0.46), "rack_dark", 0.03, seg=1)
        p.box((s * 0.45, 0.365, -0.04), (0.14, 0.014, 0.28), "steel", 0.0)
        # Kotflügel über den Vorderrädern
        arc = [(-0.64 + 0.375 * math.cos(math.radians(a)), 0.29 + 0.375 * math.sin(math.radians(a))) for a in range(12, 151, 23)]
        inner = [(-0.64 + 0.335 * math.cos(math.radians(a)), 0.29 + 0.335 * math.sin(math.radians(a))) for a in range(150, 11, -23)]
        x0, x1 = sorted((s * 0.35, s * 0.57))
        fender = slab(arc + inner, "ind_yellow", Z, Y, X, x0, x1)
        soften(fender, 0.010, 1)
        p.skin([fender])
    # Gegengewicht: schwerer runder Guss mit Radläufen, Griffmulde und Warnstreifen
    cw = slab([(-0.50, 0.56), (0.50, 0.56), (0.50, 0.98), (0.36, 1.18), (-0.36, 1.18), (-0.50, 0.98)], "rack_dark", X, Z, Y, 0.20, 0.99, 0.09, 4)
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.27, s * 0.70))
        cut(cw, slab(circle(0.72, 0.235, 0.285, 18), "ink", Z, Y, X, x0, x1), "DIFFERENCE")
    cut(cw, slab(rect(0, 0.80, 0.34, 0.12), "ink", X, Y, Z, 1.13, 1.40, 0.03, 3), "DIFFERENCE")
    soften(cw, 0.022, 1)
    p.skin([cw])
    with p.on("+z", (0, 0, 1.1805)) as q:
        q.quads([(0, 0.46, 0.66, 0.15)], "ind_yellow", 0.0004)
        yard.stripes(q, 0, 0.46, 0.66, 0.15, 6, "ink", 0.0016, 0.9)
        ton(q, "2.0", 0.0, 0.655, 0.085, 0.0016)
        for s in (-1, 1):
            q.box((s * 0.29, 0.655, 0.006), (0.085, 0.060, 0.022), "rear", 0.008, seg=1)
    # Batteriehaube mit Verschluss und Ladebuchse
    p.box((0, 0.925, 0.44), (0.62, 0.030, 0.56), "rack_dark", 0.012, seg=1)
    for s in (-1, 1):
        with p.on("+x" if s > 0 else "-x", (s * 0.3605, 0.64, 0.38)) as q:
            for k in range(5):
                q.quads([(0, -0.09 + k * 0.036, 0.36, 0.016)], "ink", 0.0006)
            tech.bolt(q, -0.27 * s, 0.03, 0.12, "ink", 4)
    # Sitz mit Lehne, Wangen und Gurt
    p.box((0, 0.985, 0.36), (0.44, 0.10, 0.44), "ink", 0.040, seg=2)
    p.box((0, 1.035, 0.34), (0.30, 0.035, 0.34), "dark", 0.016, seg=1)
    p.box((0, 1.235, 0.600), (0.42, 0.50, 0.10), "ink", 0.044, rot=(0.16, 0, 0), seg=2)
    p.box((0, 1.240, 0.550), (0.28, 0.36, 0.035), "dark", 0.016, rot=(0.16, 0, 0), seg=1)
    for s in (-1, 1):
        p.box((s * 0.255, 1.13, 0.42), (0.055, 0.050, 0.28), "ink", 0.020, seg=1)
    p.box((0.20, 1.02, 0.52), (0.030, 0.050, 0.050), "ind_red", 0.010, seg=1)
    # Armaturen: Lenksäule, drei Hebel mit farbigen Knöpfen, Anzeige
    p.rod((0, 0.90, -0.46), (0, 1.095, -0.300), 0.030, "rack_dark", seg=12, r=0.0)
    p.box((-0.18, 1.02, -0.455), (0.20, 0.12, 0.05), "rack_dark", 0.016, rot=(-0.5, 0, 0), seg=1)
    with p.placed(Matrix.Translation((-0.18, 1.02, -0.455)) @ Matrix.Rotation(-0.5, 4, "X")) as q:
        q.box((0, 0, 0.0255), (0.17, 0.09, 0.002), "led", 0.0)
    for k, mat in enumerate(("ind_red", "ind_yellow", "ind_blue")):
        x = 0.17 + k * 0.060
        p.rod((x, 0.95, -0.455), (x, 1.085, -0.395), 0.008, "steel", seg=6, r=0.0)
        p.box((x, 1.098, -0.389), (0.034, 0.040, 0.034), mat, 0.014, seg=1)
    # Fahrerschutzdach: vier Holme, Rahmen, Querstäbe
    for s in (-1, 1):
        p.tube([(s * 0.40, 0.86, -0.50), (s * 0.40, 1.02, -0.49), (s * 0.40, 1.96, -0.27), (s * 0.40, 2.05, -0.20), (s * 0.40, 2.08, -0.10), (s * 0.40, 2.08, 0.50),
                (s * 0.40, 2.05, 0.60), (s * 0.40, 1.96, 0.66), (s * 0.41, 0.93, 0.80)], 0.034, "rack_dark", seg=8)
        p.box((s * 0.385, 0.87, -0.51), (0.10, 0.06, 0.08), "rack_dark", 0.014, seg=1)
        p.rod((s * 0.43, 1.82, -0.335), (s * 0.43, 1.82, -0.400), 0.052, "ink", seg=12, r=0.0)      # Scheinwerfer
        p.cyl((s * 0.43, 1.82, -0.402), 0.040, 0.010, "light", "z", seg=12, r=0.0)
    for z in (-0.10, 0.50):
        p.box((0, 2.08, z), (0.80, 0.045, 0.045), "rack_dark", 0.0)
    for k in range(6):
        p.box((-0.30 + k * 0.12, 2.085, 0.20), (0.026, 0.030, 0.62), "rack_dark", 0.0)
    ob = p.build()
    ob["seat"] = [0.0, 1.06, 0.36]
    ob["lift"] = [0.0, 1.5]
    ob["tilt_deg"] = [-6.0, 6.0]
    ob["wheel_radius"] = [0.29, 0.235]

    for name, x, z, r, w, t in (("WheelFL", -0.465, -0.64, 0.29, 0.20, 9), ("WheelFR", 0.465, -0.64, 0.29, 0.20, 9),
                                ("WheelRL", -0.395, 0.72, 0.235, 0.17, 8), ("WheelRR", 0.395, 0.72, 0.235, 0.17, 8)):
        wheel(name, me, (x, r, z), r, w, "ind_zinc", t)

    # Lenkrad mit Drehknauf, Achse entlang der Säule
    at = Vector((0, 1.100, -0.295))
    q0 = Model("SteeringWheel", origin=at, parent=me)
    with q0.placed(Matrix.Translation(at) @ Matrix.Rotation(-math.radians(50), 4, "X")) as q:
        q.torus((0, 0, 0.0), 0.150, 0.0145, "ink", seg=22, sides=6)
        q.cyl((0, 0, -0.004), 0.042, 0.030, "rack_dark", "z", seg=14, r=0.0)
        for k in range(3):
            a = math.tau * k / 3 + math.pi / 2
            q.box((math.cos(a) * 0.090, math.sin(a) * 0.090, -0.004), (0.120, 0.024, 0.010), "steel", 0.0, rot=(0, 0, a))
        q.rod((-0.115, 0.095, 0.0), (-0.115, 0.095, 0.055), 0.020, "ind_red", seg=10, r=0.006)
    q0.build()

    b = Model("Beacon", origin=(0.28, 2.10, 0.50), parent=me)
    b.cyl((0.28, 2.115, 0.50), 0.055, 0.035, "ink", seg=14, r=0.0)
    b.turned([(2.130, 0.0), (2.130, 0.045), (2.185, 0.043), (2.205, 0.030), (2.212, 0.0)], "ind_lamp", (0.28, 0, 0.50), "y", 14)
    b.build()

    # Hubgerüst: außen U-Profile, innen der zweite Mast, davor der Gabelträger
    pivot = (0, 0.29, -0.70)
    m = Model("Mast", origin=pivot, parent=me)
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.245, s * 0.325))
        rail = slab([(x0, -0.80), (x1, -0.80), (x1, -0.70), (x0, -0.70)], "rack_dark", X, Z, Y, 0.10, 2.02)
        m.skin([rail])
        m.box((s * 0.243, 1.06, -0.75), (0.010, 1.84, 0.060), "ink", 0.0)
        m.rod((s * 0.285, 0.90, -0.70), (s * 0.285, 0.72, -0.50), 0.030, "steel", seg=10, r=0.0)       # Neigezylinder
        m.rod((s * 0.205, 0.16, -0.725), (s * 0.205, 1.12, -0.725), 0.026, "ind_zinc", seg=10, r=0.0)  # Hubzylinder
        m.rod((s * 0.205, 1.12, -0.725), (s * 0.205, 1.90, -0.725), 0.016, "steel", seg=8, r=0.0)
        m.cyl((s * 0.205, 1.12, -0.725), 0.034, 0.05, "ind_yellow", "y", seg=10, r=0.0)
    for y, h in ((1.98, 0.08), (1.02, 0.07), (0.18, 0.12)):
        m.box((0, y, -0.692), (0.66, h, 0.030), "rack_dark", 0.008, seg=1)
    m.build()
    n = Model("MastInner", origin=(0, 0.10, -0.75), parent="Mast")
    for s in (-1, 1):
        n.box((s * 0.212, 1.04, -0.785), (0.050, 1.88, 0.080), "engine", 0.0)
    n.box((0, 1.95, -0.785), (0.42, 0.070, 0.060), "engine", 0.008, seg=1)
    n.box((0, 0.17, -0.775), (0.40, 0.090, 0.040), "engine", 0.0)
    for s in (-1, 1):                                                          # Ketten über Rollen
        n.cyl((s * 0.10, 1.95, -0.790), 0.055, 0.030, "ind_yellow", "x", seg=14, r=0.0)
        n.box((s * 0.10, 1.16, -0.843), (0.022, 1.58, 0.010), "ink", 0.0)
        for k in range(12):
            n.box((s * 0.10, 0.42 + k * 0.132, -0.846), (0.028, 0.050, 0.010), "steel", 0.0)
    n.build()
    f = Model("Fork", origin=(0, 0.05, -0.86), parent="MastInner")
    for y in (0.22, 0.52):
        f.box((0, y, -0.880), (0.98, 0.090, 0.040), "rack_dark", 0.010, seg=1)
    for s in (-1, 1):
        f.box((s * 0.16, 0.37, -0.868), (0.060, 0.40, 0.030), "rack_dark", 0.0)
        f.box((s * 0.475, 0.72, -0.880), (0.040, 0.44, 0.036), "rack_dark", 0.0)
        x0, x1 = sorted((s * 0.215, s * 0.335))
        fork = [(-0.900, 0.60), (-0.900, 0.040), (-1.98, 0.050), (-2.02, 0.062), (-1.99, 0.072), (-1.05, 0.088), (-0.962, 0.115), (-0.945, 0.160), (-0.940, 0.60)]
        prong = slab(fork, "engine", Z, Y, X, x0, x1)
        soften(prong, 0.006, 1)
        f.skin([prong])
        f.box((s * 0.275, 0.585, -0.905), (0.10, 0.030, 0.075), "ind_yellow", 0.006, seg=1)
        f.box((s * 0.275, 0.0700, -1.94), (0.100, 0.012, 0.060), "ind_yellow", 0.0)                  # helle Spitzen
    f.box((0, 0.94, -0.880), (0.99, 0.040, 0.036), "rack_dark", 0.0)
    for k in range(7):
        f.box((-0.36 + k * 0.12, 0.74, -0.880), (0.020, 0.38, 0.022), "rack_dark", 0.0)
    f.build()


# --- Hubwagen ---------------------------------------------------------------------------------------

def pallet_jack():
    """Handhubwagen 0,56 × 1,24 × 1,62. „Forks“ hebt 0,11, „Steer“ lenkt um y, „Handle“ kippt um x."""
    me = "hubwagen"
    p = Model(me)
    p.box((0, 0.105, 0.575), (0.20, 0.05, 0.16), "rack_dark", 0.012, seg=1)    # Pumpenbock
    p.cyl((0, 0.235, 0.575), 0.050, 0.23, "steel", seg=18, r=0.006)
    p.cyl((0, 0.355, 0.575), 0.034, 0.05, "ind_zinc", seg=14, r=0.004)
    p.cyl((0.075, 0.19, 0.600), 0.026, 0.13, "ink", seg=12, r=0.004)
    ob = p.build()
    ob["lift"] = [0.0, 0.115]

    f = Model("Forks", origin=(0, 0.0, 0.45), parent=me)
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.120, s * 0.275))
        fork = [(0.46, 0.082), (0.46, 0.040), (0.40, 0.040), (-0.60, 0.040), (-0.72, 0.052), (-0.735, 0.066), (-0.70, 0.082)]
        prong = slab([(z, y) for z, y in fork], "ind_orange", Z, Y, X, x0, x1)
        for v in prong.data.vertices:                                          # Spitze läuft zu, damit sie in die Palette findet
            if v.co.z < -0.65:
                mid = s * 0.1975
                v.co.x = mid + (v.co.x - mid) * 0.62
        soften(prong, 0.007, 1)
        f.skin([prong])
        with f.placed(Matrix.Translation((s * 0.1975, 0.0826, -0.30))) as q:  # Aufkleber und Schlitz für die Rolle
            q.quads_xz([(0, 0.12, 0.070, 0.20)], "ink", 0.0004)
            q.quads_xz([(0, -0.30, 0.085, 0.13)], "rack_dark", 0.0004)
        with f.on("+x" if s > 0 else "-x", (s * 0.2755, 0.061, 0.10)) as q:
            yard.stripes(q, 0, 0, 0.60, 0.030, 12, "ink", 0.0006, 0.9)
    bridge = slab([(-0.275, 0.040), (0.275, 0.040), (0.275, 0.16), (0.17, 0.335), (-0.17, 0.335), (-0.275, 0.16)], "ind_orange", X, Y, Z, 0.425, 0.500, 0.030, 3)
    soften(bridge, 0.010, 1)
    f.skin([bridge])
    f.box((0, 0.360, 0.530), (0.16, 0.045, 0.21), "ind_orange", 0.014, seg=1)
    with f.on("-z", (0, 0.205, 0.4245)) as q:                                  # Typenschild: der Hund trägt „2.5 t“
        q.plate(rect(0, 0, 0.24, 0.10), "ink", -0.002, 0.0008, r=0.018)
        ton(q, "2.5", 0.0, 0.0, 0.060, 0.0014)
    f.build()
    for s, name in ((-1, "RollerL"), (1, "RollerR")):
        r = Model(name, origin=(s * 0.1975, 0.040, -0.575), parent=me)
        for dz in (-0.045, 0.045):
            r.cyl((s * 0.1975, 0.040, -0.575 + dz), 0.040, 0.075, "ind_yellow", "x", seg=16, r=0.006)
            r.cyl((s * 0.1975, 0.040, -0.575 + dz), 0.014, 0.090, "steel", "x", seg=8, r=0.0)
        r.build()

    t = Model("Steer", origin=(0, 0.095, 0.645), parent=me)
    t.box((0, 0.165, 0.640), (0.13, 0.055, 0.12), "rack_dark", 0.014, seg=1)
    t.rod((-0.115, 0.095, 0.645), (0.115, 0.095, 0.645), 0.016, "steel", seg=10, r=0.0)
    for s in (-1, 1):
        t.box((s * 0.022, 0.125, 0.645), (0.012, 0.09, 0.060), "rack_dark", 0.0)
        t.turned([(s * 0.075 - 0.027, 0.0), (s * 0.075 - 0.027, 0.055), (s * 0.075 - 0.027, 0.080), (s * 0.075 - 0.020, 0.092), (s * 0.075 + 0.020, 0.092),
                  (s * 0.075 + 0.027, 0.080), (s * 0.075 + 0.027, 0.0)], "ink", (0, 0.095, 0.645), "x", 22)
        t.cyl((s * 0.104, 0.095, 0.645), 0.046, 0.006, "ind_zinc", "x", seg=16, r=0.0)
    t.build()
    h = Model("Handle", origin=(0, 0.205, 0.680), parent="Steer")
    h.rod((-0.055, 0.205, 0.680), (0.055, 0.205, 0.680), 0.022, "steel", seg=12, r=0.0)
    h.box((0, 0.225, 0.690), (0.060, 0.080, 0.060), "rack_dark", 0.012, seg=1)
    a, b = Vector((0, 0.235, 0.690)), Vector((0, 0.985, 0.835))
    h.tube([a, b], 0.021, "ind_orange", seg=10)
    loop = [(0, 0.965, 0.831), (-0.065, 1.010, 0.840), (-0.120, 1.075, 0.853), (-0.120, 1.165, 0.870), (-0.085, 1.205, 0.878), (0.085, 1.205, 0.878), (0.120, 1.165, 0.870),
            (0.120, 1.075, 0.853), (0.065, 1.010, 0.840), (0, 0.965, 0.831)]
    h.tube(yard.curve(loop, 2), 0.0165, "ink", seg=8)
    h.box((0, 1.075, 0.853), (0.026, 0.190, 0.012), "ind_red", 0.004, rot=(0.19, 0, 0), seg=1)     # Ablasshebel
    h.box((0, 1.175, 0.873), (0.090, 0.016, 0.014), "ind_red", 0.004, seg=1)
    h.build()


# --- Sackkarre --------------------------------------------------------------------------------------

def hand_truck():
    """Sackkarre 0,56 × 1,24 × 0,52, steht aufrecht auf Schaufel und Rädern."""
    me = "sackkarre"
    p = Model(me)
    for s in (-1, 1):
        p.tube(yard.curve([(s * 0.165, 0.035, 0.0), (s * 0.165, 0.30, 0.0), (s * 0.165, 0.80, 0.0), (s * 0.165, 1.02, 0.025), (s * 0.165, 1.13, 0.085), (s * 0.165, 1.175, 0.175)], 2),
               0.0165, "ind_blue", seg=10)
        p.rod((s * 0.165, 1.150, 0.115), (s * 0.165, 1.192, 0.255), 0.0225, "ink", seg=12, r=0.006)
        for k in range(4):
            c = Vector((s * 0.165, 1.160 + k * 0.0085, 0.148 + k * 0.028))
            d = Vector((0, 0.042, 0.140)).normalized() * 0.004
            p.rod(c - d, c + d, 0.0245, "dark", seg=12, r=0.0)
        p.tube([(s * 0.165, 0.42, 0.012), (s * 0.150, 0.150, 0.165)], 0.012, "ind_blue", seg=8)     # Streben zur Achse
        p.tube([(s * 0.165, 0.10, 0.010), (s * 0.150, 0.150, 0.165)], 0.012, "ind_blue", seg=8)
    for y in (0.34, 0.60, 0.86):
        p.tube(yard.curve([(-0.165, y, 0.0), (-0.09, y, 0.030), (0.09, y, 0.030), (0.165, y, 0.0)], 3), 0.0125, "ind_blue", seg=8)
    p.tube([(0, 0.34, 0.034), (0, 0.86, 0.034)], 0.0125, "ind_blue", seg=8)
    p.rod((-0.165, 1.03, 0.030), (0.165, 1.03, 0.030), 0.013, "ind_blue", seg=8, r=0.0)
    # Schaufel mit hochgezogenem Blech und abgenutzter Vorderkante
    blade = slab([(0.012, 0.0), (0.012, 0.155), (0.004, 0.155), (0.004, 0.010), (-0.245, 0.004), (-0.245, 0.0)], "ind_zinc", Z, Y, X, -0.215, 0.215)
    soften(blade, 0.0014, 1)
    p.skin([blade])
    for x in (-0.12, 0.0, 0.12):
        p.box((x, 0.040, -0.030), (0.010, 0.060, 0.050), "ind_zinc", 0.0)
    p.rod((-0.255, 0.150, 0.170), (0.255, 0.150, 0.170), 0.012, "steel", seg=10, r=0.0)
    # Schild am Rahmen und ein Gummiseil mit Haken
    p.box((0, 0.725, 0.012), (0.20, 0.13, 0.010), "ink", 0.004, seg=1)
    with p.on("-z", (0, 0.725, 0.0068)) as q:
        q.quads([(0, 0.0, 0.180, 0.110)], "ind_yellow", 0.0004)
        yard.digits(q, "200", -0.049, 0.008, 0.052, "ink", 0.0010)
        q.quads([(0, -0.038, 0.12, 0.008)], "ink", 0.0010)
    p.tube(yard.curve([(-0.172, 0.86, -0.012), (-0.06, 0.825, -0.026), (0.07, 0.875, -0.026), (0.172, 0.60, -0.012)], 4), 0.0070, "ind_red", seg=6)
    p.build()
    w = Model("Wheels", origin=(0, 0.150, 0.170), parent=me)
    for s in (-1, 1):
        x = s * 0.235
        w.turned([(x - 0.018, 0.080), (x - 0.034, 0.098), (x - 0.034, 0.128), (x - 0.020, 0.150), (x + 0.020, 0.150), (x + 0.034, 0.128), (x + 0.034, 0.098), (x + 0.018, 0.080)],
                 "ink", (0, 0.150, 0.170), "x", 20)
        w.turned([(x - 0.026, 0.0), (x - 0.026, 0.028), (x - 0.010, 0.040), (x - 0.010, 0.066), (x - 0.024, 0.090), (x + 0.024, 0.090), (x + 0.010, 0.066), (x + 0.010, 0.040),
                  (x + 0.026, 0.028), (x + 0.026, 0.0)], "ind_yellow", (0, 0.150, 0.170), "x", 20)
    w.build()


stage = lib.Stage("SWF_Logistics", "logistics.glb", "Logistics")
forklift()
pallet_jack()
hand_truck()
tech.shelve()
result = stage.finish()
print("LOGISTICS", {k: v for k, v in result.items() if k != "parts"})
