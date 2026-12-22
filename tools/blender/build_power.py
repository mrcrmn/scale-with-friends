"""Strom in Garage und Halle: Steckdosenleiste, Stecker, Wandsteckdose und Sicherungskasten.

Ergebnis: assets/models/power.glb. Die Leiste stellt world/power_strip_visual.gd auf, der Kasten
entsteht in world/breaker_box.gd aus Scheiben: links und rechts ein Abschluss, dazwischen je
Stromkreis ein Feld von PITCH Breite. So passt er zu jeder Zahl von Stromkreisen.

    blender -b --factory-startup -P tools/blender/build_power.py
"""

import importlib
import math
import os
import sys

import bmesh
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from swf_lib import cut
from tech_parts import Model, block, circle, rect

PITCH = 0.09                  # Breite eines Felds, wie BreakerBox.PITCH
CAP = 0.03                    # Breite der Abschlüsse
BOX_H, BOX_D = 0.50, 0.10     # Höhe und Tiefe des Kastens
SOCKETS = [-0.100, -0.035, 0.030, 0.095]   # Steckplätze der Leiste, wie PowerStripVisual.SOCKETS


# --- Leiste und Stecker -------------------------------------------------------------------------

def socket(q, x, y, r=0.0200):
    """Schutzkontakt-Steckdose: Topf mit zwei Löchern und den Erdungsklammern."""
    q.cyl((x, y, 0.0002), r, 0.0012, "lining", "z", seg=20, r=0.0)
    q.torus((x, y, 0.0006), r, 0.0016, "white", seg=20, sides=6)
    q.ink(circle(x - r * 0.46, y, r * 0.15, 8), "ink", 2.0)
    q.ink(circle(x + r * 0.46, y, r * 0.15, 8), "ink", 2.0)
    q.quads([(x, y + s * r * 0.84, r * 0.34, r * 0.16) for s in (-1, 1)], "steel", 0.0013)


def strip():
    """Vierfach-Leiste, 0,40 × 0,05 × 0,10; Ursprung in der Mitte, das Kabel geht bei +x hinaus."""
    p = Model("PowerStrip")
    body = block((0.400, 0.043, 0.096), "white", (0, -0.0035, 0), 0.016, 3)
    p.skin([body])
    for s in (-1, 1):
        p.box((s * 0.1905, -0.0035, 0), (0.0200, 0.0450, 0.0980), "engine", 0.0085, seg=2)
    for x in (-0.13, 0.13):
        p.box((x, -0.0235, 0), (0.05, 0.004, 0.07), "ink", 0.0)
    with p.on("+y", (0, 0.0180, 0)) as q:
        q.plate(rect(0.000, 0, 0.268, 0.062), "bezel", -0.001, 0.0010, r=0.012)
        with q.placed(Matrix.Translation((0, 0, 0.0010))) as f:
            for x in SOCKETS:
                socket(f, x, 0)
        q.plate(rect(-0.156, 0, 0.030, 0.046), "ink", -0.001, 0.0016, r=0.006)
        q.box((-0.156, 0.0075, 0.0030), (0.0200, 0.0240, 0.0060), "rear", 0.0025, rot=(0.16, 0, 0), seg=1)   # Wippschalter
    p.rod((0.196, -0.004, 0), (0.224, -0.006, 0), 0.0105, "ink", seg=12, r=0.004)
    p.build()

    led = Model("StripLed")
    led.box((0, 0, 0), (0.0200, 0.0040, 0.0100), "led", 0.0018, seg=1)
    led.build()


def plug():
    """Winkelstecker. Ursprung auf der Steckdose, sie liegt in der x-z-Ebene; das Kabel geht nach +z."""
    p = Model("Plug")
    p.turned([(0.0, 0.0), (0.0, 0.0165), (0.003, 0.0180), (0.016, 0.0180), (0.0225, 0.0140), (0.024, 0.0)], "ink", axis="y", seg=20)
    p.box((0, 0.0125, 0.016), (0.020, 0.019, 0.026), "ink", 0.006)
    p.rod((0, 0.0125, 0.024), (0, 0.0125, 0.040), 0.0072, "dark", seg=10, r=0.002)
    for k in range(3):
        p.cyl((0, 0.0125, 0.030 + k * 0.0036), 0.0080, 0.0016, "ink", "z", seg=10, r=0.0)
    p.box((0, 0.0238, 0.0), (0.014, 0.0016, 0.004), "dark", 0.0)
    p.build()


def wall_socket():
    """Wandsteckdose; Ursprung auf der Wand, zeigt nach +z."""
    p = Model("WallSocket")
    p.box((0, 0, 0.005), (0.084, 0.084, 0.012), "white", 0.0045, seg=2)
    with p.on("+z", (0, 0, 0.011)) as q:
        socket(q, 0, 0, 0.0235)
    p.build()


# --- Sicherungskasten ---------------------------------------------------------------------------

def sliced(ob, *planes):
    """An den Ebenen (x, Richtung) abschneiden; die Schnittflächen bleiben offen und passen nahtlos aneinander."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    for x, side in planes:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=(x, 0, 0), plane_no=(side, 0, 0), clear_inner=True)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def breaker_field():
    """Ein Feld: Vertiefung mit Automat, Leuchtenfassung und Schildstreifen. Hebel und Leuchte sind eigene Teile."""
    p = Model("BreakerField")
    case = block((1.0, BOX_H, BOX_D), "enclosure", (0, 0, 0), 0.026, 3)
    cut(case, block((2.0, 0.176, 0.044), "bezel", (0, -0.02, -BOX_D / 2), 0.008), "DIFFERENCE")
    p.skin([sliced(case, (-PITCH / 2, 1), (PITCH / 2, -1))])
    back = -BOX_D / 2 + 0.022
    p.box((0, -0.02, back - 0.008), (0.066, 0.140, 0.022), "white", 0.005, seg=1)
    p.box((0, -0.02, back - 0.021), (0.066, 0.062, 0.014), "white", 0.005, seg=1)
    with p.on("-z", (0, -0.02, back - 0.028)) as q:
        q.ink(rect(0, 0, 0.026, 0.050), "ink", r=0.005)
    with p.on("-z", (0, -0.02, back - 0.019)) as q:
        for y in (-0.052, 0.052):
            q.screw(0, y, 0.0080, "steel", 0.0, 0.0016)
        q.quads([(0, 0.0395, 0.040, 0.0040)], "paint", 0.0005)
    with p.on("-z", (0, 0.1, -BOX_D / 2)) as q:
        q.torus((0, 0, 0.0004), 0.0135, 0.0026, "ink", seg=14, sides=4)
    with p.on("-z", (0, 0.150, -BOX_D / 2)) as q:
        q.ink(rect(0, 0, PITCH - 0.012, 0.040), "white", r=0.005)
    p.build()

    lever = Model("BreakerLever")                                              # Drehpunkt in der Achse, zeigt nach -z
    lever.box((0, 0, -0.012), (0.0215, 0.0170, 0.0340), "tint", 0.0050, seg=1)
    lever.cyl((0, 0, 0.002), 0.0110, 0.0235, "tint_dark", "x", seg=12, r=0.0)   # Achse steht über: gleich breit wie der Griff flimmert die Stirn
    lever.build()

    led = Model("BreakerLed")
    led.turned([(0.002, 0.0), (0.002, 0.0120), (-0.003, 0.0112), (-0.0065, 0.0070), (-0.0075, 0.0)], "led", seg=12)
    led.build()


def breaker_ends():
    for name, s in (("BreakerEndLeft", 1), ("BreakerEndRight", -1)):           # links vom Betrachter liegt bei +x
        p = Model(name)
        ob = block((1.0, BOX_H, BOX_D), "enclosure", (s * (CAP - 0.5), 0, 0), 0.026, 3)
        p.skin([sliced(ob, (0, s))])
        # Wangen der Vertiefung
        p.box((s * 0.0010, -0.02, -BOX_D / 2 + 0.0115), (0.0020, 0.176, 0.0215), "bezel", 0.0)
        if s < 0:                                                              # Drehverschluss rechts
            with p.on("-z", (-0.012, -0.02, -BOX_D / 2)) as q:
                q.cyl((0, 0, 0.001), 0.0090, 0.0060, "steel", "z", seg=14, r=0.001)
                q.quads([(0, 0, 0.0030, 0.0110)], "ink", 0.0043)
        p.build()


def breaker_trim():
    """Was in der Mitte sitzt: Rückplatte zur Wand, Leerrohr nach oben und das Warnschild."""
    p = Model("BreakerTrim")
    p.box((0, 0, 0.053), (0.300, 0.440, 0.018), "engine", 0.0)
    with p.on("-z", (0, -0.180, -BOX_D / 2)) as q:
        tri = [(-0.044, -0.034), (0.044, -0.034), (0.0, 0.042)]
        q.plate(tri, "ink", -0.001, 0.0010, r=0.009)
        q.plate(lib.inset(tri, 0.0055), "tape", 0.0, 0.0016, r=0.005)
        with q.placed(Matrix.Translation((0, -0.0095, 0.0016))) as f:
            tech.bolt(f, 0, 0, 0.040)
    for x in (-0.055, 0.055):
        p.cyl((x, 0.254, 0.012), 0.0210, 0.016, "engine", "y", seg=8, r=0.0)
        p.tube([(x, 0.250, 0.012), (x, 0.330, 0.012), (x, 0.352, 0.018), (x, 0.366, 0.034), (x, 0.372, 0.066)], 0.0135, "steel", seg=10)
        p.turned([(0.052, 0.0), (0.052, 0.024), (0.060, 0.026), (0.060, 0.0)], "engine", (x, 0.372, 0), seg=14)
    p.build()


stage = lib.Stage("SWF_Power", "power.glb", "Power")
strip()
plug()
wall_socket()
breaker_field()
breaker_ends()
breaker_trim()
tech.shelve()
result = stage.finish()
print("POWER", {k: v for k, v in result.items() if k != "parts"})
