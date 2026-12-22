"""Server-Gehäuse mit ihren Kisten, Netzwerktechnik für die Racks und die Stromtechnik der Halle.

Ergebnis: assets/models/servers.glb.

Gegenstände (Server und Kisten) folgen denselben Regeln wie build_items.py: Name = id in data/**/*.tres,
Ursprung in der Mitte, Vorderseite nach -Z, alles innerhalb von „size“. Die Blende sitzt immer gleich weit
hinter der Vorderkante, damit die Ohren im Rack auf den Lochschienen liegen (building/rack/rack.gd).
Jeder Server trägt als „leds“ die Stellen seiner GPU-Leuchten (x, y, z je Platz) in Modellkoordinaten.

Alles andere steht mit dem Ursprung unten in der Mitte und zeigt nach +Z: der Aufsatz auf dem Rack
(building/rack/rack_top.gd) und die Schränke, Leitungen und das Aggregat (world/decor/tech_decor.gd).

    blender -b --factory-startup -P tools/blender/build_servers.py -- --preview <ordner>
"""

import importlib
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
from swf_lib import X, Y, Z, cut, prism, ribbon, rounded
from tech_parts import PRINT, Model, block, circle, rect, slab, soften

UNIT = 0.04445                # eine Höheneinheit


# --- Gemeinsame Bausteine ------------------------------------------------------------------------

def text(q, words, x, y, height, mat="ink", layer=1, turn=0.0):
    """Schrift als flache Form; height ist die Höhe eines Großbuchstabens."""
    curve = bpy.data.curves.new("Schrift", "FONT")
    curve.body, curve.size = words, 1.0 / 0.70                                 # groß bauen: Blender füllt winzige Schrift falsch
    curve.resolution_u, curve.offset = 2, 0.012
    curve.align_x, curve.align_y = "CENTER", "CENTER"
    ob = bpy.data.objects.new("Schrift", curve)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new()
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.curves.remove(curve)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
    q.merge(bm, mat, Matrix.Translation((x, y, PRINT * layer)) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Diagonal((height, height, 1.0, 1.0)))


def hexes(cols, rows, pitch, r):
    """Mittelpunkte eines Wabenmusters um (0, 0)."""
    out = []
    for j in range(rows):
        odd = j % 2
        for i in range(cols - odd):
            out.append(((i - (cols - 1 - odd) / 2) * pitch, (j - (rows - 1) / 2) * pitch * 0.866))
    return [circle(x, y, r, 6, math.pi / 6) for x, y in out]


def case(p, h, depth, mat="tint", w=0.436):
    """Gehäusekörper hinter der Blende; liefert das Objekt zum Ausschneiden."""
    z0, z1 = -depth / 2 + 0.037, depth / 2 - 0.008
    return block((w, h - 0.002, z1 - z0), mat, (0, 0, (z0 + z1) / 2), min(0.007, h * 0.16))


def ears(p, h, front, rows, mat="engine", screw="white"):
    """Rack-Ohren mit Schrauben. front = Vorderkante des Gegenstands (-Tiefe/2)."""
    for s in (-1, 1):
        p.box((s * 0.2250, 0, front + 0.033), (0.030, h - 0.002, 0.008), mat, 0.003, seg=1)
    with p.on("-z", (0, 0, front + 0.0238)) as q:
        for s in (-1, 1):
            for y in rows:
                q.screw(s * 0.2315, y, 0.0062, screw, z=-0.0052, h=0.0022)


def grip(p, x, y0, y1, front, mat="white", r=0.0060):
    """Bügelgriff vor der Blende."""
    a, b = front + 0.026, front + r + 0.0002
    p.tube([(x, y0 + 0.001, a), (x, y0, b + 0.007), (x, y0 + 0.005, b), (x, y1 - 0.005, b), (x, y1, b + 0.007), (x, y1 - 0.001, a)], r, mat, seg=8)


def led_row(q, front, x0, y, step, n, per_row=0, drop=0.0, face=0.0025):
    """Dunkle Fenster für die GPU-Leuchten auf der Blende; liefert ihre Lage in Modellkoordinaten."""
    out = []
    per_row = per_row or n
    for i in range(n):
        x, yy = x0 + (i % per_row) * step, y - (i // per_row) * drop
        q.box((x, yy, face), (0.0115, 0.0125, 0.0014), "ink", 0.0)
        out += [-x, yy, front + 0.0238 - face - 0.0022]
    return out


def rails(p, h, depth):
    for s in (-1, 1):
        p.box((s * 0.2195, 0, 0.02), (0.006, min(0.024, h * 0.45), depth - 0.11), "steel", 0.002, seg=1)


def fan_hole(q, x, y, r, z=0.0, blade="bezel", ring="engine", seg=22):
    """Lüfter hinter einer runden Öffnung mit Kreuzgitter."""
    q.cyl((x, y, z + 0.0004), r, 0.0012, "ink", "z", seg=seg, r=0.0)
    with q.placed(Matrix.Translation((x, y, z + 0.0010))) as f:
        f.rotor(r * 0.90, r * 0.26, 7, blade, "white", 0.0, 0.0014)
    q.torus((x, y, z + 0.0012), r * 1.02, r * 0.075, ring, seg=seg, sides=6)


def fan_rear(q, x, y, r, z=0.0015, blade="bezel", ring="engine"):
    """Lüfter an der Rückseite: flach und sparsam, man sieht ihn selten."""
    with q.placed(Matrix.Translation((x, y, z))) as f:
        f.ink(circle(0, 0, r, 14), "ink")
        for outline in tech.blades(r * 0.88, r * 0.24, 6, 0.6, steps=2):
            f.ink(outline, blade, 2)
        f.ink(circle(0, 0, r * 0.28, 8), "white", 3)
    q.torus((x, y, z), r * 1.02, r * 0.07, ring, seg=16, sides=4, start=math.pi / 4)


def psu(q, x, y, w, h):
    """Netzteil-Einschub mit Kaltgerätebuchse, Griff und Leuchte."""
    q.box((x, y, 0.0025), (w, h, 0.0060), "steel", 0.0025, seg=1)
    q.box((x - w * 0.20, y, 0.0056), (0.0270, 0.0215, 0.0014), "ink", 0.0)
    q.quads([(x - w * 0.20 + d * 0.0070, y + (0.003 if d == 0 else -0.003), 0.0028, 0.0070) for d in (-1, 0, 1)], "steel", 0.0066)
    q.box((x + w * 0.24, y, 0.0062), (0.0060, min(0.027, h * 0.7), 0.0030), "tint", 0.0012, seg=1)
    q.quads([(x + w * 0.40, y + h * 0.26, 0.0050, 0.0050)], "led", 0.0060)


def slot_plates(q, xs, y, h):
    """Slotbleche der GPU-Plätze."""
    for x in xs:
        q.box((x, y, 0.0022), (0.0260, h, 0.0040), "steel", 0.0010, seg=1)
        n = max(2, int(h / 0.0125))
        q.quads([(x, y + (k - (n - 1) / 2) * 0.0110, 0.0160, 0.0050) for k in range(n)], "ink", 0.0044)


def drive(q, x, y, w, h, mat="tint", lit=True):
    """Laufwerk mit Lüftungsschlitzen, Riegel und Leuchte."""
    q.box((x, y, 0.0010), (w, h, 0.0055), mat, 0.0022, seg=1)
    q.box((x + w * 0.36, y, 0.0046), (w * 0.17, h * 0.70, 0.0040), "engine", 0.0014, seg=1)
    q.quads([(x - w * 0.10, y + k * h * 0.22, w * 0.58, h * 0.09) for k in (-1, 0, 1)], "ink", 0.0040)
    if lit:
        q.quads([(x - w * 0.44, y - h * 0.25, 0.0040, 0.0050)], "led", 0.0040)


def lid_screws(p, y, places):
    for x, z in places:
        with p.on("+y", (x, y, z)) as q:
            q.screw(0, 0, 0.006, "engine", h=0.0009)


# --- Server: schlanke 1 HE („Margherita“) ----------------------------------------------------------

def slim():
    """1-HE-Server mit zwei liegenden GPU-Plätzen, kommt im Pizzakarton. 0,48 × 0,044 × 0,66."""
    h, d = 0.043, 0.66
    f = -d / 2
    p = Model("server_margherita_1u")
    body = case(p, h, d)
    cut(body, block((0.396, 0.06, 0.200), "frame", (0, 0.022, 0.130), 0.010), "DIFFERENCE")
    soften(body, 0.0025)
    p.skin([body])
    p.box((0, -0.0070, 0.130), (0.390, 0.004, 0.194), "pcb", 0.0)
    for s in (-1, 1):                                                          # zwei Riser mit liegendem Steckplatz
        x = s * 0.100
        p.box((s * 0.010 + s * 0.004, 0.0030, 0.130), (0.006, 0.018, 0.170), "pcb", 0.0)
        p.box((s * 0.022, 0.0035, 0.130), (0.012, 0.010, 0.150), "ink", 0.003, seg=1)
        p.box((s * 0.0285, 0.0035, 0.130), (0.0012, 0.0036, 0.136), "tape", 0.0)
        p.box((x + s * 0.082, 0.0000, 0.060), (0.020, 0.012, 0.018), "ink", 0.002, seg=1)
        p.box((x + s * 0.082, 0.0000, 0.190), (0.016, 0.010, 0.024), "white", 0.003, seg=1)
    p.box((0, 0.0040, 0.130), (0.0035, 0.024, 0.194), "steel", 0.0)
    p.box((0, h / 2 - 0.0009, -0.110), (0.430, 0.0006, 0.0030), "tint_dark", 0.0)
    with p.on("+y", (0, h / 2 - 0.0015, -0.200)) as q:                          # große Pizza auf dem Deckel
        pizza(q, 0, 0, 0.066)
    lid_screws(p, h / 2 - 0.0012, [(x, z) for x in (-0.200, 0.200) for z in (-0.260, 0.300)])
    rails(p, h, d)
    ears(p, h, f, (0.0,))
    p.box((0, 0, f + 0.032), (0.432, h - 0.004, 0.016), "enclosure", 0.005)
    for s in (-1, 1):                                                          # Zuglaschen statt Bügel
        p.box((s * 0.2030, 0, f + 0.0150), (0.0130, 0.0260, 0.0220), "tint", 0.0045)
        p.box((s * 0.2030, 0, f + 0.0060), (0.0170, 0.0300, 0.0100), "tint", 0.0045)
    with p.on("-z", (0, 0, f + 0.0238)) as q:
        q.box((-0.1530, 0, 0.0005), (0.070, 0.030, 0.004), "frame", 0.0018, seg=1)
        q.cyl((-0.1760, 0, 0.0030), 0.0095, 0.004, "white", "z", seg=16, r=0.001)
        q.torus((-0.1760, 0, 0.0050), 0.0050, 0.0010, "led", seg=12, sides=4)
        leds = led_row(q, f, -0.1520, 0.0, 0.0155, 2)
        for k, mat in enumerate(("grass", "white", "signal_red")):              # Tricolore
            q.box((-0.1080 + k * 0.0075, 0, 0.0010), (0.0065, 0.0290, 0.0036), mat, 0.0010, seg=1)
        for k in range(3):
            drive(q, -0.0480 + k * 0.0690, 0, 0.0650, 0.0290)
        for k in range(5):
            q.box((0.1350 + k * 0.0075, 0, 0.0006), (0.0040, 0.0280, 0.0016), "ink", 0.0, seg=1)
        with q.placed(Matrix.Translation((0.1800, 0, 0.0008))) as e:
            e.cyl((0, 0, 0.0006), 0.0130, 0.0030, "enclosure", "z", seg=18, r=0.0008)
            with e.placed(Matrix.Translation((0, 0, 0.0021))) as g:
                pizza(g, 0, 0, 0.0120, 8)
    with p.on("+z", (0, 0, d / 2 - 0.008)) as q:
        q.box((0, 0, 0.0005), (0.428, h - 0.006, 0.002), "tint_dark", 0.0)
        for x in (-0.010, 0.026, 0.062, 0.098):
            fan_rear(q, x, 0, 0.0150)
        psu(q, 0.168, 0, 0.080, 0.0350)
        for s in (-1, 1):                                                      # liegende Slotbleche
            q.box((-0.110 + s * 0.048, 0.006, 0.0022), (0.088, 0.0170, 0.0040), "steel", 0.0010, seg=1)
            q.quads([(-0.110 + s * 0.048 + k * 0.0120, 0.006, 0.0060, 0.0100) for k in range(-3, 4)], "ink", 0.0044)
        for k, mat in enumerate(("paint", "ink", "ink")):
            q.quads([(-0.190 + k * 0.022, -0.0110, 0.0150, 0.0080)], mat, 0.0020)
    p.build()["leds"] = leds


def pizza(q, x, y, r, slices=12):
    """Pizza von oben: Belag aus Salami, Mozzarella, Basilikum und einer sehr kleinen Grafikkarte."""
    q.ink(circle(x, y, r, slices * 2), "bark")
    q.ink(circle(x, y, r * 0.95, slices * 2), "tape", 2)
    q.ink(circle(x, y, r * 0.82, slices * 2), "signal_red", 3)
    for k, (a, t) in enumerate(((0.3, 0.50), (1.6, 0.58), (2.9, 0.48), (4.1, 0.60), (5.3, 0.52), (0.9, 0.12))):
        cx, cy = x + math.cos(a) * r * t, y + math.sin(a) * r * t
        q.ink(circle(cx, cy, r * (0.17 if k % 2 else 0.20), 9), "white", 4)
    for a, t in ((0.95, 0.55), (2.25, 0.62), (3.5, 0.40), (4.75, 0.36)):
        cx, cy = x + math.cos(a) * r * t, y + math.sin(a) * r * t
        leaf = [(cx + r * 0.17 * math.cos(a), cy + r * 0.17 * math.sin(a)), (cx - r * 0.08 * math.sin(a), cy + r * 0.08 * math.cos(a)),
                (cx - r * 0.17 * math.cos(a), cy - r * 0.17 * math.sin(a)), (cx + r * 0.08 * math.sin(a), cy - r * 0.08 * math.cos(a))]
        q.ink(leaf, "grass", 5)


# --- Server: Bürorechner auf der Seite („DeskJockey“) ------------------------------------------------

def tower():
    """Büro-Tower, auf die Seite gelegt und mit Regalwinkeln rackfähig gemacht. 0,48 × 0,177 × 0,50."""
    h, d = 0.177, 0.50
    f = -d / 2
    p = Model("server_deskjockey_4u")
    z0, z1 = f + 0.044, d / 2 - 0.008
    body = block((0.400, 0.158, z1 - z0), "lining", (0, 0.002, (z0 + z1) / 2), 0.006)
    cut(body, block((0.330, 0.10, 0.250), "frame", (-0.012, 0.075, 0.085), 0.008), "DIFFERENCE")   # Seitenblech fehlt
    soften(body, 0.0025)
    p.skin([body])
    p.box((-0.012, 0.028, 0.085), (0.324, 0.005, 0.244), "pcb", 0.0)
    for i in range(3):                                                         # drei Steckplätze, etwas schief
        x = -0.105 + i * 0.092
        p.box((x, 0.0345, 0.100), (0.014, 0.011, 0.170), "ink", 0.003, rot=(0, 0.03 * (i - 1), 0), seg=1)
        p.box((x, 0.0403, 0.100), (0.004, 0.0012, 0.156), "tape", 0.0, rot=(0, 0.03 * (i - 1), 0))
        p.box((x + 0.026, 0.0360, 0.000), (0.020, 0.012, 0.014), "ink", 0.002, seg=1)
    p.tube([(0.120, 0.034, 0.180), (0.128, 0.062, 0.150), (0.112, 0.072, 0.090), (0.124, 0.060, 0.030), (0.090, 0.040, 0.004)], 0.0050, "signal_red", seg=6)
    p.tube([(0.132, 0.034, 0.185), (0.140, 0.056, 0.140), (0.128, 0.066, 0.080), (0.134, 0.052, 0.020), (0.000, 0.040, 0.004)], 0.0050, "tape", seg=6)
    # Front des Towers: bauchige Kunststoffblende, Laufwerke hochkant
    face = slab([(-0.200, z0 + 0.004), (0.200, z0 + 0.004), (0.200, f + 0.026), (0.150, f + 0.017), (-0.150, f + 0.017), (-0.200, f + 0.026)],
                "tint", X, Z, Y, -0.0785, 0.0825, [0, 0, 0.012, 0.03, 0.03, 0.012], 4)
    for x, w in ((-0.036, 0.040), (0.014, 0.040)):                              # zwei Schächte für CD-Laufwerke
        cut(face, block((w + 0.004, 0.150, 0.010), "tint_dark", (-x, 0.002, f + 0.017), 0.002), "DIFFERENCE")
    soften(face, 0.0035)
    p.skin([face])
    with p.on("-z", (0, 0.002, f + 0.017)) as q:
        for x, eject in ((-0.036, True), (0.014, False)):                       # Laufwerke, um 90° gedreht
            q.box((x, 0, -0.0010), (0.039, 0.146, 0.0050), "tint_light", 0.0020, seg=1)
            if eject:
                q.box((x - 0.004, 0, 0.0018), (0.013, 0.128, 0.0020), "tint", 0.0008, seg=1)
                q.quads([(x - 0.004, 0, 0.0014, 0.128)], "ink", 0.0032)
                q.box((x + 0.0120, -0.058, 0.0022), (0.0060, 0.012, 0.0030), "tint_dark", 0.0010, seg=1)
                q.quads([(x + 0.0120, -0.040, 0.0030, 0.0070)], "led", 0.0018)
            else:                                                              # leerer Schacht: Kaffeefleck und Klebezettel
                q.torus((x, 0.030, 0.0014), 0.0140, 0.0011, "bark", seg=16, sides=4)
                q.plate(rect(x + 0.001, -0.032, 0.034, 0.036), "tape", 0.0016, 0.0024)
                with q.placed(Matrix.Translation((x + 0.001, -0.032, 0.0026)) @ Matrix.Rotation(0.06, 4, "Z")) as n:
                    text(n, "DO NOT", 0, 0.007, 0.0052)
                    text(n, "UNPLUG", 0, -0.004, 0.0052)
        q.box((0.0570, 0, 0.0006), (0.022, 0.104, 0.0030), "tint_dark", 0.0020, seg=1)          # Diskettenschlitz
        q.quads([(0.0550, 0, 0.0038, 0.094)], "ink", 0.0024)
        q.box((0.0640, -0.034, 0.0030), (0.0060, 0.016, 0.0040), "tint_light", 0.0014, seg=1)
        # Netzschalter, Turbo-Taste und die stolze 66
        q.cyl((0.0930, 0.052, 0.0020), 0.0130, 0.0060, "tint_light", "z", seg=18, r=0.0016)
        q.torus((0.0930, 0.052, 0.0036), 0.0145, 0.0014, "tint_dark", seg=18, sides=5)
        q.box((0.0930, 0.026, 0.0016), (0.013, 0.013, 0.0044), "signal_red", 0.0020, seg=1)
        q.box((0.0930, -0.008, 0.0008), (0.026, 0.036, 0.0030), "ink", 0.0020, seg=1)
        with q.placed(Matrix.Translation((0.0930, -0.008, 0.0025)) @ Matrix.Rotation(math.pi / 2, 4, "Z")) as n:
            text(n, "66", 0, 0, 0.0170, "led")
        for k in range(7):
            q.quads([(0.0930, -0.040 - k * 0.0060, 0.024, 0.0028)], "ink", 0.0008)
        # Inventaraufkleber, quer wie der ganze Rechner
        with q.placed(Matrix.Translation((-0.0860, 0.030, 0.0004)) @ Matrix.Rotation(math.pi / 2, 4, "Z")) as n:
            n.ink(rect(0, 0, 0.074, 0.030), "white", 1, 0.003)
            text(n, "PROPERTY OF", 0, 0.0085, 0.0046, "ink", 2)
            text(n, "ACCOUNTING", 0, 0.0005, 0.0066, "signal_red", 2)
            n.quads([(-0.024 + k * 0.0053, -0.0092, 0.0014 + 0.0012 * (k % 3 == 0), 0.0062) for k in range(10)], "ink", PRINT * 2)
        # aufgeklebte Lochrasterplatine mit den GPU-Leuchten, dazu Drähte
        with q.placed(Matrix.Translation((0.0, 0.0, 0.0))) as n:
            n.box((-0.0950, -0.050, 0.0018), (0.060, 0.026, 0.0026), "pcb", 0.0008, seg=1)
            leds = []
            for i in range(3):
                x = -0.1110 + i * 0.0160
                n.box((x, -0.050, 0.0034), (0.0118, 0.0128, 0.0012), "ink", 0.0)
                leds += [-x, -0.048, f + 0.017 - 0.0062]
            for k, mat in enumerate(("signal_red", "ink", "tape")):
                n.tube([(-0.0700 + k * 0.004, -0.060 + k * 0.006, 0.0040), (-0.0660 + k * 0.002, -0.066 + k * 0.008, 0.0060), (-0.0600, -0.072 + k * 0.010, 0.0010)], 0.0011, mat, seg=5)
            for x, y in ((-0.1235, -0.0375), (-0.0670, -0.0375)):               # Heißkleber
                n.cyl((x, y, 0.0024), 0.0045, 0.0036, "enclosure", "z", seg=8, r=0.0012)
    # Regalwinkel statt Schienen: Lochband unten, seitlich und als Ohren, jede Schraube anders
    for s in (-1, 1):
        p.box((s * 0.2080, -0.0840, 0.012), (0.044, 0.004, d - 0.090), "engine", 0.0012, seg=1)
        p.box((s * 0.2150, -0.0480, 0.012), (0.004, 0.074, d - 0.090), "engine", 0.0012, seg=1)
        p.box((s * 0.2205, 0, f + 0.033), (0.039, h - 0.002, 0.006), "engine", 0.0020, seg=1)
        with p.on("+x" if s > 0 else "-x", (s * 0.2170, -0.0440, 0.012)) as q:
            q.quads([(k * 0.032, 0, 0.018, 0.0070) for k in range(-6, 7)], "ink", 0.0004)
    with p.on("-z", (0, 0, f + 0.030)) as q:
        for s in (-1, 1):
            q.quads([(s * 0.2230, y, 0.0080, 0.0150) for y in (-0.048, -0.016, 0.016, 0.048)], "ink", 0.0004)
        for x, y, r, mat in ((-0.2230, 0.074, 0.0075, "tape"), (0.2230, 0.074, 0.0062, "white"), (0.2230, -0.074, 0.0080, "steel")):
            q.screw(x, y, r, mat, h=0.0030)
        q.tube([(-0.2300, -0.070, 0.0000), (-0.2300, -0.070, 0.0040), (-0.2160, -0.078, 0.0040), (-0.2160, -0.078, 0.0000)], 0.0018, "signal_red", seg=5)   # Kabelbinder
    # Panzerband rundherum
    tape_loop(p, (0.202, 0.0826, -0.0776), -0.128, 0.034)
    tape_loop(p, (0.202, 0.0826, -0.0776), 0.224, 0.026)
    with p.on("+z", (0, 0.002, d / 2 - 0.0085)) as q:
        q.box((0, 0, 0.0004), (0.392, 0.150, 0.002), "tint_dark", 0.0)
        fan_rear(q, 0.140, 0.026, 0.038)
        psu(q, 0.130, -0.046, 0.110, 0.050)
        for i in range(3):
            q.box((-0.060 - i * 0.030, 0.0, 0.0022), (0.0240, 0.140, 0.0040), "steel", 0.0010, seg=1)
            q.quads([(-0.060 - i * 0.030, -0.050 + k * 0.012, 0.0150, 0.0050) for k in range(9)], "ink", 0.0044)
        for y, mat in ((0.052, "paint"), (0.030, "ink"), (0.008, "lining"), (-0.014, "grass"), (-0.036, "ink")):
            q.box((0.030, y, 0.0022), (0.0300, 0.0170, 0.0036), "engine", 0.0010, seg=1)
            q.quads([(0.030, y, 0.0200, 0.0095)], mat, 0.0042)
    p.build()["leds"] = leds


def tape_loop(p, box, z, width, mat="steel"):
    """Klebeband einmal quer um ein Gehäuse; box = (halbe Breite, oben, unten)."""
    a, top, low = box
    t, k = 0.0014, 0.006
    loop = [(a - k, top), (a - k * 0.3, top - k * 0.3), (a, top - k), (a, low + k), (a - k * 0.3, low + k * 0.3), (a - k, low)]
    loop += [(-x, y) for x, y in reversed(loop)]
    loop.append(loop[0])
    with p.placed(Matrix.Translation((0, 0, z)) @ Matrix.Rotation(math.pi / 2, 4, "Y")) as q:
        ribbon(q, [(0, y, x) for x, y in loop], width, t, mat)


# --- Server: 4 HE mit acht Plätzen („Octet“) ---------------------------------------------------------

def octet():
    """4-HE-Server mit acht GPU-Plätzen und drei großen Lüftern in der Front. 0,48 × 0,177 × 0,74."""
    h, d = 0.177, 0.74
    f = -d / 2
    p = Model("server_octet_4u")
    body = case(p, h, d)
    cut(body, block((0.396, 0.16, 0.250), "frame", (0, 0.090, 0.130), 0.012), "DIFFERENCE")
    soften(body, 0.0035)
    p.skin([body])
    p.box((0, 0.014, 0.130), (0.390, 0.006, 0.244), "pcb", 0.0)
    for i in range(8):
        x = -0.1680 + i * 0.0480
        p.box((x, 0.0215, 0.145), (0.013, 0.011, 0.170), "ink", 0.003, seg=1)
        p.box((x, 0.0273, 0.145), (0.004, 0.0012, 0.156), "tape", 0.0)
        p.box((x, 0.0240, 0.052), (0.016, 0.018, 0.013), "white", 0.003, seg=1)
        if i:
            p.box((x - 0.0240, 0.036, 0.130), (0.0030, 0.042, 0.244), "steel", 0.0)
    p.box((0, 0.050, 0.020), (0.390, 0.050, 0.016), "engine", 0.003, seg=1)     # Lüftergalgen vor den Karten
    with p.on("+z", (0, 0.050, 0.028)) as q:
        for k in range(5):
            q.cyl((-0.152 + k * 0.076, 0, 0.0004), 0.0205, 0.0010, "ink", "z", seg=14, r=0.0)
    y = h / 2 - 0.0012
    p.box((0, y + 0.0002, -0.165), (0.430, 0.0006, 0.0030), "tint_dark", 0.0)
    for s in (-1, 1):                                                          # Griffmulden für zwei Träger
        p.box((s * 0.120, y + 0.0004, -0.080), (0.120, 0.0014, 0.040), "tint_dark", 0.0005, seg=1)
    with p.on("+y", (0, y + 0.0006, -0.235)) as q:                              # Warnaufkleber „zu zweit tragen“
        q.ink(rect(0, 0, 0.150, 0.078), "tape", 1, 0.006)
        icon_two(q, -0.036, 0.0, 0.058, 2)
        text(q, "2 PEOPLE", 0.036, 0.012, 0.0115, layer=2)
        text(q, "1 SPINE EACH", 0.036, -0.010, 0.0068, layer=2)
    lid_screws(p, y - 0.0002, [(x, z) for x in (-0.200, 0.200) for z in (-0.300, -0.145, 0.345)])
    rails(p, h, d)
    ears(p, h, f, (-0.070, 0.070))
    p.box((0, 0, f + 0.032), (0.432, h - 0.004, 0.016), "bezel", 0.007)
    for s in (-1, 1):
        grip(p, s * 0.2030, -0.066, 0.066, f, r=0.0068)
    with p.on("-z", (0, 0, f + 0.0238)) as q:
        # Bedienfeld links mit zwei Reihen GPU-Leuchten
        q.box((-0.1530, 0, 0.0005), (0.074, 0.156, 0.004), "frame", 0.0030, seg=1)
        q.cyl((-0.1530, 0.052, 0.0030), 0.0150, 0.004, "white", "z", seg=20, r=0.001)
        q.torus((-0.1530, 0.052, 0.0050), 0.0080, 0.0013, "led", seg=16, sides=4)
        q.box((-0.1530, 0.014, 0.0026), (0.056, 0.026, 0.0016), "ink", 0.0)     # Anzeige: acht Balken wie ein Notenblatt
        q.quads([(-0.1530, 0.014 + k * 0.0045, 0.050, 0.0006) for k in range(-2, 3)], "bezel", 0.0036)
        q.quads([(-0.1740 + k * 0.0060, 0.014 + (0.0068, 0.0023, -0.0023, 0.0045, 0.0, -0.0045, 0.0023, 0.0068)[k], 0.0040, 0.0036) for k in range(8)], "led", 0.0038)
        leds = led_row(q, f, -0.1755, -0.022, 0.0150, 8, 4, 0.0165)
        text(shift(q, 0.0026), "OCTET", -0.1530, -0.062, 0.0110, "white")
        # drei Lüfter oben, acht Laufwerke darunter
        for k in range(3):
            fan_hole(q, -0.0640 + k * 0.0970, 0.0350, 0.0420, 0.0004, "tint_light", "tint", 26)
            for a in (0.785, 2.356):
                q.box((-0.0640 + k * 0.0970, 0.0350, 0.0044), (0.084, 0.0024, 0.0016), "tint", 0.0, rot=(0, 0, a))
        for row in range(2):
            for col in range(4):
                drive(q, -0.0755 + col * 0.0730, -0.0330 - row * 0.0325, 0.0690, 0.0295)
    with p.on("+z", (0, 0, d / 2 - 0.008)) as q:
        q.box((0, 0, 0.0005), (0.428, h - 0.008, 0.002), "tint_dark", 0.0)
        slot_plates(q, [-0.186 + i * 0.0320 for i in range(8)], 0.036, 0.082)
        for k in range(4):
            psu(q, -0.160 + k * 0.086, -0.052, 0.080, 0.044)
        for x in (0.110, 0.172):
            fan_rear(q, x, 0.040, 0.0280)
        for yy, mat in ((-0.030, "paint"), (-0.052, "ink"), (-0.074, "ink")):
            q.box((0.196, yy, 0.0022), (0.0230, 0.0150, 0.0036), "engine", 0.0010, seg=1)
            q.quads([(0.196, yy, 0.0150, 0.0085)], mat, 0.0042)
    p.build()["leds"] = leds


class shift:
    """Hilfe für Aufdrucke auf einer höheren Ebene: verschiebt nur in z."""

    def __init__(self, q, z):
        self.q, self.z = q, z

    def merge(self, bm, mat=None, xf=None):
        return self.q.merge(bm, mat, Matrix.Translation((0, 0, self.z)) @ (xf if xf is not None else Matrix.Identity(4)))


def icon_two(q, x, y, s, layer=1, mat="ink"):
    """Zwei Blobs tragen eine Kiste."""
    q.ink(rect(x, y + s * 0.10, s * 0.52, s * 0.34), mat, layer, s * 0.03)
    for d in (-1, 1):
        q.ink(circle(x + d * s * 0.46, y + s * 0.30, s * 0.15, 12), mat, layer)
        q.ink(rect(x + d * s * 0.46, y - s * 0.12, s * 0.24, s * 0.50), mat, layer, s * 0.08)
        q.ink(rect(x + d * s * 0.33, y - s * 0.02, s * 0.24, s * 0.09), mat, layer)
        for k in (-1, 1):
            q.ink(rect(x + d * s * 0.46 + k * s * 0.07, y - s * 0.44, s * 0.08, s * 0.18), mat, layer)


# --- Server: 8 HE mit sechzehn Plätzen („Monolith“) ----------------------------------------------------

def monolith():
    """8-HE-KI-System mit gewölbter Wabenfront. 0,48 × 0,354 × 0,82."""
    h, d = 0.354, 0.82
    f = -d / 2
    p = Model("server_monolith_8u")
    body = case(p, h, d, "rack_dark")
    cut(body, block((0.30, 0.012, 0.34), "ink", (0, h / 2, 0.060), 0.005), "DIFFERENCE")
    soften(body, 0.004)
    p.skin([body])
    with p.on("+y", (0, h / 2 - 0.0062, 0.060)) as q:                            # Wabengitter im Deckel
        for hx in hexes(10, 12, 0.0280, 0.0110):
            q.ink(hx, "engine", 2)
    with p.on("+y", (0, h / 2 - 0.0010, -0.230)) as q:
        q.ink(rect(0, 0, 0.300, 0.060), "tint", 1, 0.006)
        text(q, "THE MONOLITH", 0, 0.006, 0.0170, layer=2)
        text(q, "APE NOT INCLUDED", 0, -0.017, 0.0080, layer=2)
    for x in (-0.195, 0.195):
        for z in (-0.340, 0.0, 0.340):
            with p.on("+y", (x, h / 2 - 0.0012, z)) as q:
                q.screw(0, 0, 0.007, "tint", h=0.0010)
    for s in (-1, 1):                                                          # vier Tragegriffe an den Seiten
        for y in (-0.090, 0.090):
            p.box((s * 0.2195, y, 0.02), (0.006, 0.024, d - 0.110), "steel", 0.002, seg=1)
    ears(p, h, f, (-0.155, -0.060, 0.060, 0.155), "rack_dark", "tint")
    p.box((0, 0, f + 0.0335), (0.432, h - 0.004, 0.013), "ink", 0.006)
    # gewölbte Frontschale
    half, y0, y1 = 0.186, -h / 2 + 0.010, h / 2 - 0.058
    bow = lambda x: f + 0.0125 + 0.0105 * (abs(x) / half) ** 2.4
    prof = [(half * (k / 10 - 1), bow(half * (k / 10 - 1))) for k in range(21)]
    shell = slab(prof + [(half, f + 0.028), (-half, f + 0.028)], "tint", X, Z, Y, y0, y1)
    cut(shell, block((0.030, 0.150, 0.030), "ink", (0, (y0 + y1) / 2, f + 0.012), 0.012, 3), "DIFFERENCE")
    soften(shell, 0.0025)
    p.skin([shell])
    p.box((0, (y0 + y1) / 2, f + 0.0225), (0.0050, 0.118, 0.0040), "led", 0.0018, seg=1)          # Lichtschlitz
    waves = bmesh.new()
    mid = (y0 + y1) / 2
    for hx in hexes(19, 16, 0.0186, 0.0074):
        cx = sum(a for a, _b in hx) / 6
        cy = sum(b for _a, b in hx) / 6
        if abs(cx) < 0.0235 and abs(cy) < 0.0840 or abs(cx) > half - 0.012 or abs(cy) > (y1 - y0) / 2 - 0.010:
            continue
        waves.faces.new([waves.verts.new((a, mid + b, bow(a) - 0.0005)) for a, b in reversed(hx)])
    waves.normal_update()
    for face in waves.faces:
        if face.normal.z > 0:
            face.normal_flip()
    p.merge(waves, "ink")
    for s in (-1, 1):                                                          # durchgehende Griffstangen
        x = s * 0.2030
        p.rod((x, -0.150, f + 0.0080), (x, 0.150, f + 0.0080), 0.0074, "steel", seg=12)
        for y in (-0.130, 0.0, 0.130):
            p.cyl((x, y, f + 0.0190), 0.0062, 0.0200, "engine", "z", seg=10, r=0.0)
            p.cyl((x, y, f + 0.0080), 0.0084, 0.0160, "tint", "y", seg=12, r=0.002)
    with p.on("-z", (0, 0, f + 0.0270)) as q:
        # Leiste oben: Name, 16 GPU-Leuchten in einer Reihe, Taster
        top = h / 2 - 0.030
        q.box((0, top, 0.0010), (0.372, 0.044, 0.0060), "frame", 0.0040, seg=1)
        leds = []
        for i in range(16):
            x = -0.1200 + i * 0.0150
            q.box((x, top - 0.007, 0.0044), (0.0115, 0.0125, 0.0014), "ink", 0.0)
            leds += [-x, top - 0.007, f + 0.0270 - 0.0066]
        text(shift(q, 0.0042), "VERDIA  MONOLITH", 0, top + 0.0105, 0.0085, "tint")
        q.cyl((-0.1610, top, 0.0050), 0.0120, 0.0050, "tint", "z", seg=18, r=0.0012)
        q.torus((-0.1610, top, 0.0074), 0.0062, 0.0012, "led", seg=14, sides=4)
        q.quads([(0.1560 + k * 0.0100, top, 0.0050, 0.0220) for k in range(3)], "ink", 0.0044)
    with p.on("+z", (0, 0, d / 2 - 0.008)) as q:
        q.box((0, 0, 0.0005), (0.428, h - 0.008, 0.002), "ink", 0.0)
        for row in range(2):
            for k in range(4):
                fan_rear(q, -0.156 + k * 0.104, 0.120 - row * 0.090, 0.0400, 0.0015, "engine", "tint")
        for k in range(4):
            psu(q, -0.156 + k * 0.104, -0.070, 0.098, 0.054)
        slot_plates(q, [-0.186 + i * 0.0320 for i in range(8)], -0.134, 0.056)
        for x, mat in ((0.090, "paint"), (0.120, "paint"), (0.150, "ink"), (0.180, "ink")):
            q.box((x, -0.134, 0.0022), (0.0230, 0.0180, 0.0036), "engine", 0.0010, seg=1)
            q.quads([(x, -0.134, 0.0150, 0.0085)], mat, 0.0042)
    p.build()["leds"] = leds


# --- Kisten ---------------------------------------------------------------------------------------------

BAND, EDGE = 0.0014, 0.0030   # Dicke des Klebebands, Luft bis zum Außenmaß


class Crate(Model):
    """Karton im Außenmaß size. foot: Höhe der Palettenkufen darunter."""

    def __init__(self, name, size, tape=0.07, grips=(0.10, 0.034), foot=0.0, mat="tint", band="tape", r=0.012):
        super().__init__(name)
        self.w, self.d = size[0] - 2 * EDGE, size[2] - 2 * EDGE
        self.top, self.low = size[1] / 2 - EDGE, -size[1] / 2 + EDGE + foot
        self.h, self.mid = self.top - self.low, (self.top + self.low) / 2
        self.labels, self.band_mat = [], band
        flap = 0.010
        body = block((self.w, self.h - flap, self.d), mat, (0, self.mid - flap / 2, 0), r)
        if grips:
            gy = self.top - max(0.045, self.h * 0.20)
            for s in (-1, 1):
                x0, x1 = sorted((s * (self.w / 2 - 0.018), s * self.w))
                cut(body, slab(rect(0, gy, *grips), mat + "_dark" if mat == "tint" else "ink", Z, Y, X, x0, x1, grips[1] * 0.499, 3), "DIFFERENCE")
            soften(body, 0.0025)
        self.skin([body])
        self.box((0, self.top - flap, 0), (self.w - 0.012, 0.008, self.d - 0.012), "tint_dark" if mat == "tint" else "ink", 0.0)
        for s in (-1, 1):
            half = self.w / 2 - 0.0015
            lid = slab(rect(s * (half / 2 + 0.0015), 0, half, self.d), mat, X, Z, Y, self.top - flap * 0.72, self.top,
                       [r if (c > 0) == (s > 0) else 0.0 for c in (-1, 1, 1, -1)], 2)
            soften(lid, 0.0022)
            self.skin([lid])
        if tape:
            self.tape_down(0.0, tape, min(0.12, self.h * 0.42))
        if foot:
            for x in (-1, 0, 1):
                self.box((x * (self.w / 2 - 0.050), self.low - foot / 2 + 0.002, 0), (0.090, foot - 0.002, self.d - 0.004), "wood", 0.005, seg=1)
            for z in (-1, 0, 1):
                self.box((0, self.low - 0.0060, z * (self.d / 2 - 0.060)), (self.w - 0.004, 0.0100, 0.100), "wood", 0.003, seg=1)

    def tape_down(self, x, width, drop, mat=None):
        """Klebeband längs über den Deckel, an beiden Stirnseiten herunter."""
        y, z, k = self.top + BAND / 2, self.d / 2 + BAND / 2, 0.004
        path = [(0, y - drop, -z), (0, y - k, -z), (0, y - k * 0.3, -z + k * 0.3), (0, y, -z + k)]
        path += [(0, b, -c) for _x, b, c in reversed(path)]
        with self.placed(Matrix.Translation((x, 0, 0))) as q:
            ribbon(q, path, width, BAND, mat or self.band_mat)

    def strapped(self, places, width=0.026, mat="dark"):
        """Umreifungsbänder quer um den Karton (samt Kufen) an den Stellen z."""
        a, t, k = self.w / 2, EDGE - 0.0006, 0.010
        top, low = self.top + t / 2, self.low - t / 2
        side = [(a - k, top), (a - k * 0.3, top - k * 0.3), (a + t / 2, top - k), (a + t / 2, low + k), (a - k * 0.3, low + k * 0.3), (a - k, low)]
        loop = side + [(-x, y) for x, y in reversed(side)]
        loop.append(loop[0])
        for z in places:
            with self.placed(Matrix.Translation((0, 0, z)) @ Matrix.Rotation(math.pi / 2, 4, "Y")) as q:
                ribbon(q, [(0, y, x) for x, y in loop], width, t, mat)
            self.box((a * 0.62, self.top + EDGE * 0.5, z), (0.034, EDGE * 0.9, width * 1.25), "steel", 0.0)

    def corners(self, mat, w=0.045):
        """Kantenschutz an den vier senkrechten Kanten."""
        t = EDGE - 0.0006
        for sx in (-1, 1):
            for sz in (-1, 1):
                self.box((sx * (self.w / 2 - w / 2 + t), self.mid, sz * (self.d / 2 + t / 2 - 0.0002)), (w, self.h - 0.012, t), mat, 0.0)
                self.box((sx * (self.w / 2 + t / 2 - 0.0002), self.mid, sz * (self.d / 2 - w / 2 + t)), (t, self.h - 0.012, w), mat, 0.0)

    def side(self, name):
        """Zeichenfläche auf einer Seite des Kartons."""
        return self.on(name, self._middle(name))

    def name_at(self, name, x, y, width):
        """Platz für den Namen; das Spiel druckt ihn dort auf (items/item_visual.gd)."""
        at = tech.face(name, self._middle(name)) @ Vector((x, y, PRINT * 4))
        n = Vector(tech.FACES[name][0]).cross(Vector(tech.FACES[name][1]))
        self.labels += [*at, math.atan2(n.x, n.z), width]

    def build(self, angle=32.0):
        ob = super().build(angle)
        if self.labels:
            ob["labels"] = self.labels
        return ob

    def _middle(self, name):
        s = 1 if name[0] == "+" else -1
        return {"x": (s * self.w / 2, self.mid, 0), "y": (0, self.top if s > 0 else self.low, 0), "z": (0, self.mid, s * self.d / 2)}[name[1]]


def crates():
    # Umzugskarton aus dritter Hand: alter Inhalt durchgestrichen, viel zu viel Klebeband
    c = Crate("kiste_deskjockey", (0.60, 0.32, 0.64), 0.06, (0.11, 0.036))
    c.tape_down(-0.150, 0.040, 0.200, "steel")
    c.tape_down(0.205, 0.040, 0.090, "steel")
    for name in ("+x", "-x"):
        with c.side(name) as q:
            text(q, "KITCHEN", -0.115, -0.010, 0.042)
            q.ink([(-0.235, -0.022), (0.000, 0.004), (0.000, 0.010), (-0.235, -0.014)], "signal_red", 2)
            text(q, "SERVER", 0.145, -0.012, 0.042, "signal_red")
        c.name_at(name, 0, -0.095, 0.40)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            tech.icon_fragile(q, 0.085, -0.070, 0.090)
            for dx in (0.170, 0.225):                                          # Pfeile zeigen in verschiedene Richtungen
                with q.placed(Matrix.Translation((dx, -0.070, 0)) @ Matrix.Rotation(math.pi if dx > 0.2 else 0.0, 4, "Z")) as r:
                    tech.arrow_up(r, 0, 0, 0.085)
    with c.side("+y") as q:
        tech.sticker(q, 0.108, 0.090, 0.135, 0.100)
        with q.placed(Matrix.Translation((0.108, -0.130, 0)) @ Matrix.Rotation(-0.08, 4, "Z")) as r:
            r.ink(rect(0, 0, 0.136, 0.062), "white", 1, 0.004)
            text(r, "WORKED WHEN", 0, 0.011, 0.0102, layer=2)
            text(r, "WE LOST IT", 0, -0.012, 0.0102, layer=2)
    c.build()

    # Pizzakarton für die 1 HE
    w, h, d = 0.58, 0.088, 0.78
    c = Model("kiste_margherita")
    base = block((w - 0.014, h - 0.030, d - 0.014), "tint", (0, -0.014, 0), 0.006)
    c.skin([base])
    lid = block((w - 0.002, 0.040, d - 0.002), "tint", (0, h / 2 - 0.025, 0), 0.007)
    soften(lid, 0.002)
    c.skin([lid])
    c.box((0, h / 2 - 0.046, 0), (w - 0.010, 0.004, d - 0.010), "tint_dark", 0.0)
    for x in (-0.110, 0.110):                                                  # Lasche und Dampflöcher vorn
        c.box((x, -0.008, -d / 2 + 0.0040), (0.070, 0.050, 0.0050), "tint", 0.002, seg=1)
    top = h / 2 - 0.0053
    with c.on("+y", (0, top, 0)) as q:
        q.ink(rect(0, 0, w - 0.040, d - 0.040), "signal_red", 1, 0.020)
        q.ink(rect(0, 0, w - 0.056, d - 0.056), "tint", 2, 0.014)
        with q.placed(Matrix.Translation((0, -0.030, PRINT * 2))) as z:
            pizza(z, 0, 0, 0.205, 16)
            for a in (0.62, 1.95, 3.18, 4.42, 5.72):                           # Belag: Grafikkarten
                with z.placed(Matrix.Translation((math.cos(a) * 0.095, math.sin(a) * 0.095, PRINT * 5)) @ Matrix.Rotation(a, 4, "Z")) as g:
                    g.ink(rect(0, 0, 0.074, 0.034), "frame", 1, 0.004)
                    for s in (-1, 1):
                        g.ink(circle(s * 0.018, 0, 0.0125, 10), "bezel", 2)
                        g.ink(circle(s * 0.018, 0, 0.0040, 6), "ink", 3)
        text(q, "MARGHERITA", 0, 0.245, 0.046, "signal_red", 3)
        text(q, "WOOD-FIRED COMPUTE", 0, 0.200, 0.0150, "ink", 3)
        for s in (-1, 1):
            text(q, "HOT!", s * 0.200, -0.300, 0.030, "signal_red", 3, s * 0.35)
    for name, at in (("+x", w / 2 - 0.001), ("-x", -w / 2 + 0.001)):
        with c.on(name, (at, h / 2 - 0.025, 0)) as q:
            q.quads([(-0.300 + k * 0.020, 0, 0.0100, 0.0340) for k in range(8)] + [(0.160 + k * 0.020, 0, 0.0100, 0.0340) for k in range(8)], "signal_red", PRINT)
    labels = []
    for s in (-1, 1):
        labels += [s * (w / 2 - 0.0002), h / 2 - 0.025, 0, s * math.pi / 2, 0.24]
    c.build()["labels"] = labels

    # Schwerer Doppelwellkarton auf Kufen für die 4 HE
    c = Crate("kiste_octet", (0.66, 0.40, 0.92), 0.08, (0.13, 0.040), 0.055)
    c.corners("wood")
    c.strapped((-0.250, 0.250))
    for name in ("+x", "-x"):
        s = 1 if name == "+x" else -1
        with c.side(name) as q:
            tech.icon_server(q, s * 0.360, -0.045, 0.085)
            q.ink(rect(0, -0.140, 0.400, 0.030), "tape")
            text(q, "TWO-PERSON LIFT", 0, -0.140, 0.0170, layer=2)
        c.name_at(name, 0, -0.040, 0.40)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            icon_two(q, -0.180, -0.050, 0.150)
            tech.icon_this_way_up(q, 0.130, -0.050, 0.090)
            tech.icon_fragile(q, 0.225, -0.050, 0.090)
    with c.side("+y") as q:
        tech.sticker(q, 0.190, 0.0, 0.17, 0.13)
        icon_two(q, -0.190, 0.0, 0.170)
    c.build()

    # Schwarze Designerkiste mit Goldband für die 8 HE
    c = Crate("kiste_monolith", (0.68, 0.58, 1.00), 0.07, (0.14, 0.042), 0.070, "ink", "tint")
    c.corners("tint", 0.055)
    c.strapped((-0.300, 0.300), 0.034, "tint")
    for name in ("+x", "-x"):
        with c.side(name) as q:
            q.ink(rect(0, -0.030, 0.420, 0.110), "white", 1, 0.008)
            text(q, "SOME ASSEMBLY REGRETTED", 0, -0.155, 0.0190, "tint")
        c.name_at(name, 0, -0.030, 0.37)
    for name in ("+z", "-z"):
        with c.side(name) as q:
            q.ink(rect(0, -0.080, 0.150, 0.300), "tint", 3, 0.006)               # der Monolith selbst
            q.ink(rect(0, -0.080, 0.134, 0.284), "ink", 4, 0.004)
            q.ink(rect(0, -0.080, 0.010, 0.130), "tint", 5, 0.004)
            icon_two(q, -0.205, -0.120, 0.130, 1, "tint")
            for dx in (0.180, 0.230):
                with q.placed(Matrix.Translation((dx, -0.120, 0))) as r:
                    r.ink([(-0.012, -0.055), (0.012, -0.055), (0.012, 0.005), (0.028, 0.005), (0, 0.055), (-0.028, 0.005), (-0.012, 0.005)], "tint")
    with c.side("+y") as q:
        tech.sticker(q, 0.190, 0.0, 0.17, 0.13)
    c.build()


# --- Aufsatz auf dem Rack (Vorderseite +Z, Ursprung unten in der Mitte der Vorderkante) -------------------

CROWN_UNITS, CROWN_LOW = 3, 0.022      # drei Einschübe; Unterkante des ersten (building/rack/rack_top.gd)


def crown():
    """Offener Rahmen für drei flache Netzwerkgeräte, steht vor den Dachlüftern."""
    p = Model("RackCrown")
    h, d, w = CROWN_LOW + CROWN_UNITS * UNIT + 0.012, 0.262, 0.532
    for s in (-1, 1):
        cheek = [(0.0, 0.004), (0.0, h - 0.014), (-0.030, h - 0.002), (-d + 0.050, h - 0.002), (-d, h * 0.42), (-d, 0.004)]
        side = slab(cheek, "frame", Z, Y, X, s * (w / 2 - 0.006), s * (w / 2), [0.004, 0.010, 0.016, 0.050, 0.030, 0.004], 4)
        cut(side, slab([(-0.045, 0.034), (-0.045, h - 0.036), (-d + 0.090, h - 0.036), (-d + 0.040, 0.060), (-d + 0.040, 0.034)], "frame", Z, Y, X,
                       s * (w / 2 - 0.02), s * (w / 2 + 0.02), 0.012, 3), "DIFFERENCE")
        soften(side, 0.0016)
        p.skin([side])
        p.box((s * 0.2440, h / 2, -0.0035), (0.040, h - 0.010, 0.007), "engine", 0.002, seg=1)
        with p.on("+z", (0, CROWN_LOW, 0.0)) as q:
            q.quads([(s * 0.2325, (u + k) * UNIT, 0.0070, 0.0070) for u in range(CROWN_UNITS) for k in (0.17, 0.5, 0.83)], "ink", 0.0004)
        for z in (-0.030, -d + 0.030):
            p.cyl((s * (w / 2 - 0.018), 0.004, z), 0.014, 0.008, "ink", "y", seg=12, r=0.002)
    p.box((0, h - 0.004, -d * 0.44), (w - 0.012, 0.006, 0.120), "frame", 0.002, seg=1)
    p.box((0, 0.010, -d + 0.012), (w - 0.012, 0.014, 0.012), "frame", 0.003, seg=1)
    with p.on("+y", (0, h - 0.001, -d * 0.44)) as q:
        q.quads([(x * 0.040, y, 0.026, 0.0060) for x in range(-5, 6) for y in (-0.036, -0.018, 0.0, 0.018, 0.036)], "ink", 0.0003)
    p.build()


def panel_ears(p, mat):
    for s in (-1, 1):
        p.box((s * 0.2280, 0, 0.0035), (0.027, UNIT - 0.003, 0.007), mat, 0.002, seg=1)
        with p.on("+z", (0, 0, 0.007)) as q:
            q.screw(s * 0.2320, 0, 0.0052, "white", h=0.0016)


def port(q, x, y, w=0.0150, h=0.0125):
    """Netzwerkbuchse: Metallrahmen, dunkle Öffnung mit Nase, Kontakte."""
    q.quads([(x, y, w, h)], "steel", 0.0004)
    q.quads([(x, y + h * 0.05, w * 0.78, h * 0.62), (x, y - h * 0.34, w * 0.40, h * 0.18)], "ink", 0.0008)
    q.quads([(x, y + h * 0.26, w * 0.52, h * 0.10)], "tape", 0.0011)


def switch():
    """24-Port-Switch. Ursprung ist die Mitte der Frontplatte; die Leuchten blinken als zwei eigene Teile."""
    p = Model("RackSwitch")
    p.box((0, 0, -0.098), (0.436, UNIT - 0.004, 0.196), "dark", 0.004)
    p.box((0, 0, 0.0025), (0.434, UNIT - 0.004, 0.007), "frame", 0.0025)
    panel_ears(p, "frame")
    lamps = {"SwitchLedsA": [], "SwitchLedsB": []}
    with p.on("+z", (0, 0, 0.006)) as q:
        for i in range(24):
            x = -0.1420 + (i // 2) * 0.0186 + (i // 8) * 0.0060
            y = 0.0072 if i % 2 == 0 else -0.0085
            port(q, x, y, 0.0160, 0.0130)
            lamps["SwitchLedsA" if (i * 7) % 5 < 3 else "SwitchLedsB"].append((x - 0.0040 + 0.0080 * (i % 3 == 0), y + (0.0088 if i % 2 == 0 else -0.0086), 0.0044, 0.0026))
        for k in range(4):                                                     # vier Glasfaser-Käfige
            x = 0.1200 + (k // 2) * 0.0200
            q.box((x, 0.0072 - (k % 2) * 0.0157, 0.0006), (0.0170, 0.0125, 0.0030), "steel", 0.0008, seg=1)
            q.quads([(x, 0.0072 - (k % 2) * 0.0157, 0.0130, 0.0080)], "ink", 0.0024)
        q.quads([(0.1850, -0.0120 + k * 0.0060, 0.044, 0.0024) for k in range(3)], "ink", 0.0006)
        text(q, "BLITZSWITCH", 0.1850, 0.0125, 0.0050, "white")
        q.box((-0.1850, 0, 0.0005), (0.050, 0.030, 0.0020), "paint", 0.0015, seg=1)
        text(shift(q, 0.0016), "24", -0.1850, 0, 0.0170, "white")
    p.build()
    for name, spots in lamps.items():
        led = Model(name, parent="RackSwitch")
        with led.on("+z", (0, 0, 0.006)) as q:
            q.quads(spots, "led", 0.0014)
        led.build()


def patch_panel():
    """Patchfeld mit 24 Buchsen und farbigen Nummernfeldern."""
    p = Model("PatchPanel")
    p.box((0, 0, 0.0020), (0.434, UNIT - 0.003, 0.006), "ink", 0.002)
    p.box((0, -0.006, -0.030), (0.400, 0.026, 0.058), "dark", 0.004, seg=1)
    p.tube([(-0.200, -0.004, -0.050), (-0.200, 0.006, -0.110), (0.200, 0.006, -0.110), (0.200, -0.004, -0.050)], 0.0035, "steel", seg=6)
    panel_ears(p, "ink")
    with p.on("+z", (0, 0, 0.005)) as q:
        for i in range(24):
            x = -0.1955 + i * 0.0164 + (i // 6) * 0.0048
            port(q, x, -0.0045, 0.0136, 0.0125)
        for k, mat in enumerate(("paint", "tape", "spring", "grass")):
            q.quads([(-0.1545 + k * 0.1032, 0.0135, 0.0930, 0.0085)], "white", 0.0006)
            q.quads([(-0.1965 + k * 0.1032, 0.0135, 0.0080, 0.0085)], mat, 0.0010)
            q.quads([(-0.1790 + k * 0.1032 + i * 0.0160, 0.0135, 0.0060 + 0.0025 * ((i * 3 + k) % 2), 0.0016) for i in range(5)], "ink", 0.0010)
    p.build()


CORDS = ("signal_red", "tape", "paint", "blink", "white", "grass", "spring", "paint")


def patch_cords():
    """Patchkabel vom Patchfeld zum Switch darunter; Ursprung ist die Frontmitte des Patchfelds."""
    p = Model("PatchCords")
    for k, mat in enumerate(CORDS):
        a = (0, 2, 5, 8, 11, 14, 18, 21)[k]
        b = (1, 4, 3, 9, 8, 14, 17, 22)[k]
        x0 = -0.1955 + a * 0.0164 + (a // 6) * 0.0048
        x1 = -0.1420 + (b // 2) * 0.0186 + (b // 8) * 0.0060
        y0, y1 = -0.0045, -UNIT + (0.0072 if b % 2 == 0 else -0.0085)
        for x, y in ((x0, y0), (x1, y1)):                                      # Knickschutz
            p.box((x, y, 0.0140), (0.0098, 0.0080, 0.0170), mat, 0.0020, seg=1)
        out = 0.040 + 0.006 * (k % 3)
        sag = -0.010 - 0.008 * (k % 2)
        pts = [(x0, y0, 0.020), (x0, y0 + sag * 0.3, out), (x0 * 0.7 + x1 * 0.3, (y0 + y1) / 2 + sag, out + 0.012),
               (x0 * 0.3 + x1 * 0.7, y1 + sag, out + 0.010), (x1, y1 + sag * 0.4, out - 0.004), (x1, y1, 0.020)]
        p.tube(bend(pts, 3), 0.0029, mat, seg=6)
    p.build()


def bend(pts, steps=4):
    """Weiche Kurve durch die Punkte (Catmull-Rom)."""
    pts = [Vector(v) for v in pts]
    out = [pts[0]]
    for i in range(len(pts) - 1):
        a, b, c, d = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(1, steps + 1):
            t = k / steps
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out


def blank_panels():
    """Blindblenden: eine mit Lüftungsschlitzen, eine mit einer Bemerkung."""
    for name in ("BlankPanel", "BlankPanelNote"):
        p = Model(name)
        p.box((0, 0, 0.0025), (0.434, UNIT - 0.003, 0.007), "frame", 0.0025)
        panel_ears(p, "frame")
        with p.on("+z", (0, 0, 0.006)) as q:
            if name == "BlankPanel":
                q.quads([(-0.180 + k * 0.024, y, 0.017, 0.0036) for k in range(16) for y in (-0.010, 0.0, 0.010)], "rack_dark", 0.0004)
            else:
                q.plate(rect(0, 0, 0.250, 0.024), "white", 0.0, 0.0012, 0.003)
                text(shift(q, 0.0012), "THIS SPACE INTENTIONALLY LEFT BLANK", 0, 0, 0.0088)
        p.build()


def router():
    """Heimrouter mit zu vielen Antennen, mit Klebeband aufs Rack gepappt. Für den Anfang reicht das."""
    p = Model("HomeRouter")
    body = slab([(-0.125, -0.080), (0.125, -0.080), (0.138, 0.0), (0.125, 0.080), (-0.125, 0.080), (-0.138, 0.0)], "enclosure", X, Z, Y, 0.006, 0.040, 0.030, 4)
    soften(body, 0.006)
    p.skin([body])
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.cyl((sx * 0.090, 0.004, sz * 0.050), 0.010, 0.008, "ink", "y", seg=10, r=0.002)
    with p.on("+y", (0, 0.040, 0)) as q:
        q.quads([(k * 0.016 - 0.080, 0.030, 0.0090, 0.040) for k in range(11)], "lining", 0.0004)
        bolt = [(0.12, 0.5), (-0.26, -0.06), (-0.03, -0.06), (-0.12, -0.5), (0.26, 0.1), (0.03, 0.1)]
        q.ink([(a * 0.044, -0.034 + b * 0.044) for a, b in bolt], "blink")
    for k, (x, lean, tilt) in enumerate(((-0.112, 0.34, 0.10), (-0.044, 0.07, -0.05), (0.044, -0.16, 0.06), (0.112, -0.62, -0.12))):
        a = Vector((x, 0.034, -0.072))
        up = Vector((-math.sin(lean), math.cos(lean), math.sin(tilt)))
        p.cyl(tuple(a), 0.0095, 0.018, "ink", "x", seg=10, r=0.002)
        p.rod(tuple(a), tuple(a + up * 0.030), 0.0070, "ink", seg=8, r=0.0)
        p.rod(tuple(a + up * 0.026), tuple(a + up * 0.170), 0.0062, "dark", seg=8, r=0.003)
    # Klebeband quer über das Gehäuse bis aufs Rack
    path = [(-0.196, 0.0012), (-0.146, 0.0012), (-0.108, 0.0412), (0.066, 0.0412)]
    with p.placed(Matrix.Translation((0.030, 0, 0.034)) @ Matrix.Rotation(math.pi / 2 + 0.12, 4, "Y")) as q:
        ribbon(q, [(0, y, z) for z, y in [(-0.150, 0.0012), (-0.108, 0.0012), (-0.078, 0.0414), (0.040, 0.0414)]], 0.044, 0.0014, "steel")
    # Kabel nach hinten zum Durchlass
    for k, mat in enumerate(("tape", "paint")):
        x = -0.020 + k * 0.034
        p.box((x, 0.018, -0.084), (0.012, 0.010, 0.016), mat, 0.002, seg=1)
        p.tube(bend([(x, 0.018, -0.090), (x * 0.6, 0.010, -0.150), (-0.010 + k * 0.020, 0.005, -0.300), (-0.012 + k * 0.024, 0.005, -0.560), (-0.020 + k * 0.040, -0.020, -0.668)], 4), 0.0036, mat, seg=6)
    p.build()
    led = Model("RouterLeds", parent="HomeRouter")
    with led.on("+z", (0, 0.022, 0.0803)) as q:
        q.quads([(-0.040 + k * 0.016, 0, 0.0080, 0.0050) for k in range(6)], "led", 0.0010)
    led.build()


def loom(name, top):
    """Kabelbündel vom Aufsatz zum Durchlass im Rackdach; mit top > 0 dazu hinauf zur Kabeltrasse."""
    p = Model(name)
    mats = ("paint", "tape", "ink", "signal_red", "paint")
    for k, mat in enumerate(mats):
        x = (k - 2) * 0.0088
        pts = [(x * 3.0, 0.084 + 0.010 * (k % 2), -0.190), (x * 2.4, 0.072, -0.226), (x * 1.4, 0.026, -0.256), (x, 0.0062, -0.300), (x, 0.0052, -0.500), (x * 1.6, 0.0052, -0.720), (x * 2.2, -0.010, -0.785)]
        p.tube(bend(pts, 3), 0.0042, mat, seg=6)
    if top > 0:
        for k, mat in enumerate(("ink", "tape", "paint", "ink", "signal_red", "paint")):
            a = math.tau * k / 6
            x, z = 0.090 + 0.0110 * math.cos(a), -0.788 + 0.0110 * math.sin(a)
            pts = [(x, -0.020, z), (x, 0.060, z), (x * 0.94, top * 0.5, z + 0.010), (x, top - 0.060, z), (x + 0.020 * math.cos(a), top + 0.010, z + 0.030 * math.sin(a))]
            p.tube(bend(pts, 3), 0.0058, mat, seg=6)
        for y in (0.080, top * 0.62):
            p.torus((0.088, y, -0.784), 0.0165, 0.0034, "ink", "y", seg=14, sides=5)
    p.build()


# --- Stromtechnik der Halle ----------------------------------------------------------------------------------

def cabinet(p, w, h, d, mat, plinth=0.09):
    """Schrankkorpus mit Sockel und umlaufender Fuge der Tür."""
    p.box((0, plinth / 2, 0), (w - 0.04, plinth, d - 0.05), "ink", 0.006, seg=1)
    p.box((0, plinth + (h - plinth) / 2, 0), (w, h - plinth, d), mat, 0.018, seg=3)
    with p.on("+z", (0, plinth + (h - plinth) / 2, d / 2)) as q:
        q.quads([(s * (w / 2 - 0.030), 0, 0.005, h - plinth - 0.060) for s in (-1, 1)] + [(0, s * ((h - plinth) / 2 - 0.030), w - 0.060, 0.005) for s in (-1, 1)], "lining", 0.0006)


def warning(q, x, y, s):
    """Warndreieck mit Blitz."""
    tri = [(x + s * 0.58 * math.cos(a), y + s * 0.58 * math.sin(a)) for a in (math.pi / 2, math.pi * 7 / 6, math.pi * 11 / 6)]
    q.plate(tri, "ink", 0.0, 0.0024, s * 0.10)
    q.ink(lib.inset(tri, s * 0.075), "tape", 5, s * 0.05)
    tech.bolt(q, x, y - s * 0.01, s * 0.46, "ink", 6)


def ups():
    """USV-Schrank: Anzeige mit Batteriestand, Lamellen, Griff. 0,80 × 2,00 × 0,70."""
    p = Model("UpsCabinet")
    w, h, d = 0.80, 2.00, 0.70
    cabinet(p, w, h, d, "enclosure")
    with p.on("+z", (0, 0, d / 2)) as q:
        q.box((0, 1.500, 0.004), (0.620, 0.560, 0.012), "frame", 0.014)
        q.box((-0.090, 1.560, 0.010), (0.340, 0.250, 0.008), "ink", 0.008, seg=1)
        with q.placed(Matrix.Translation((-0.090, 1.560, 0.0142))) as n:         # Batterie auf dem Bildschirm
            n.ink(rect(-0.075, 0.030, 0.130, 0.070), "led", 1, 0.008)
            n.ink(rect(-0.075, 0.030, 0.116, 0.056), "ink", 2, 0.005)
            n.quads([(-0.116 + k * 0.0205, 0.030, 0.015, 0.042) for k in range(4)], "led", PRINT * 3)
            n.quads([(-0.002, 0.030, 0.012, 0.028)], "led", PRINT)
            text(n, "OK", 0.085, 0.030, 0.034, "led")
            n.quads([(-0.110 + k * 0.0244, -0.070 + 0.018 * h2 / 2, 0.016, 0.018 * h2) for k, h2 in enumerate((1.2, 1.5, 1.4, 2.1, 1.9, 2.6, 2.3, 2.9, 2.8, 3.1))], "paint", PRINT)
        for k, mat in enumerate(("grass", "tape", "signal_red")):
            q.cyl((0.170, 1.640 - k * 0.062, 0.012), 0.017, 0.012, mat, "z", seg=14, r=0.003)
            q.torus((0.170, 1.640 - k * 0.062, 0.012), 0.021, 0.0030, "steel", seg=16, sides=5)
            q.quads([(0.235, 1.640 - k * 0.062, 0.060, 0.010)], "bezel", 0.0105)
        text(shift(q, 0.0100), "UPS", -0.205, 1.335, 0.066, "white")
        text(shift(q, 0.0100), "UNINTERRUPTIBLE", 0.080, 1.352, 0.0230, "white")
        text(shift(q, 0.0100), "(TERMS APPLY)", 0.080, 1.316, 0.0170, "bezel")
        for k in range(13):                                                    # Lamellen
            q.box((0, 0.300 + k * 0.060, 0.004), (0.600, 0.036, 0.014), "lining", 0.005, rot=(0.35, 0, 0), seg=1)
        q.box((0.330, 1.120, 0.016), (0.022, 0.180, 0.026), "steel", 0.008)
        q.box((0.330, 1.120, 0.002), (0.040, 0.220, 0.006), "engine", 0.004, seg=1)
        warning(q, -0.230, 1.130, 0.110)
    with p.on("+y", (0, h, 0)) as q:
        for x in (-0.180, 0.180):
            fan_rear(q, x, 0, 0.130, 0.004, "engine", "engine")
    for s in (-1, 1):
        with p.on("+x" if s > 0 else "-x", (s * w / 2, 0, 0)) as q:
            q.quads([(-0.200 + k * 0.040, y, 0.016, 0.180) for k in range(11) for y in (0.340, 1.760)], "lining", 0.0006)
    p.build()


def battery_cabinet():
    """Offener Batterieschrank mit fünf Böden; die Batterien kommen einzeln dazu (BatteryRow)."""
    p = Model("BatteryRack")
    w, h, d = 0.80, 2.00, 0.70
    p.box((0, 0.045, 0), (w - 0.04, 0.09, d - 0.05), "ink", 0.006, seg=1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((sx * (w / 2 - 0.025), 0.09 + (h - 0.09) / 2, sz * (d / 2 - 0.025)), (0.050, h - 0.09, 0.050), "frame", 0.010, seg=1)
        p.box((sx * (w / 2 - 0.016), 1.045, 0), (0.008, h - 0.12, d - 0.09), "frame", 0.002, seg=1)
        with p.on("+x" if sx > 0 else "-x", (sx * (w / 2 - 0.012), 0, 0)) as q:
            q.quads([(x * 0.090, 0.300 + y * 0.300, 0.060, 0.200) for x in range(-2, 3) for y in range(6)], "rack_dark", 0.0004)
    p.box((0, 1.045, -d / 2 + 0.014), (w - 0.09, h - 0.12, 0.008), "frame", 0.002, seg=1)
    p.box((0, h - 0.060, 0), (w, 0.120, d), "frame", 0.016, seg=3)
    for k in range(5):
        p.box((0, BATTERY_LOW + k * BATTERY_STEP - 0.012, 0), (w - 0.070, 0.024, d - 0.040), "engine", 0.004, seg=1)
        with p.on("+z", (0, BATTERY_LOW + k * BATTERY_STEP - 0.012, d / 2 - 0.020)) as q:
            q.quads([(-0.300 + n * 0.060, 0, 0.034, 0.008) for n in range(11)], "tape", 0.0005)
    with p.on("+z", (0, h - 0.060, d / 2)) as q:
        q.plate(rect(0.050, 0, 0.500, 0.074), "white", 0.0, 0.002, 0.010)
        text(shift(q, 0.0022), "BATTERIES", -0.055, 0, 0.034)
        text(shift(q, 0.0022), "DO NOT LICK", 0.205, 0, 0.0180, "signal_red")
        warning(q, -0.290, 0.002, 0.082)
    p.build()


BATTERY_LOW, BATTERY_STEP = 0.130, 0.350   # Oberkante des ersten Bodens, Abstand (world/decor/tech_decor.gd)


def battery_row():
    """Vier Bleiklötze nebeneinander mit Polen, Brücken und Leuchte. 0,66 × 0,25 × 0,50."""
    p = Model("BatteryRow")
    for k in range(4):
        x = -0.2475 + k * 0.165
        p.box((x, 0.098, 0), (0.152, 0.196, 0.480), "dark", 0.010, seg=1)
        p.box((x, 0.200, 0), (0.144, 0.022, 0.470), "ink", 0.0)
        for z, mat in ((0.170, "signal_red"), (-0.170, "ink")):
            p.cyl((x + 0.036 * (1 if k % 2 else -1), 0.217, z), 0.013, 0.018, "steel", "y", seg=8, r=0.0)
            p.box((x - 0.030 * (1 if k % 2 else -1), 0.214, z), (0.040, 0.010, 0.040), mat, 0.0)
        with p.on("+z", (x, 0.098, 0.240)) as q:
            q.plate(rect(0, 0.010, 0.112, 0.092), "tape", 0.0, 0.0016, 0.006)
            tech.bolt(q, -0.030, 0.010, 0.060, "ink", 4)
            q.quads([(0.022, 0.032 - n * 0.020, 0.046, 0.008) for n in range(3)], "ink", 0.0022)
            q.quads([(0.0, -0.066, 0.070, 0.007)], "led", 0.0008)
    for k in range(3):                                                         # Kupferbrücken von Klotz zu Klotz
        x = -0.165 + k * 0.165
        p.tube([(x - 0.050, 0.224, 0.170 - 0.34 * (k % 2)), (x - 0.030, 0.238, 0.170 - 0.34 * (k % 2)), (x + 0.030, 0.238, 0.170 - 0.34 * (k % 2)), (x + 0.050, 0.224, 0.170 - 0.34 * (k % 2))],
               0.0085, "blink", seg=5)
    p.build()


def main_board():
    """Hauptverteilung: Zeigerinstrumente, Sicherungsreihen hinter Fenstern, großer Drehschalter. 1,00 × 2,00 × 0,36."""
    p = Model("MainBoard")
    w, h, d = 1.00, 2.00, 0.36
    cabinet(p, w, h, d, "enclosure")
    with p.on("+z", (0, 0, d / 2)) as q:
        q.quads([(0.140, 1.045, 0.005, 1.850)], "lining", 0.0006)                 # zwei Türen
        for k, needle in enumerate((0.55, -0.15, 0.30)):                          # Zeigerinstrumente
            x = -0.330 + k * 0.165
            q.box((x, 1.740, 0.006), (0.140, 0.140, 0.014), "ink", 0.010, seg=1)
            q.plate(rect(x, 1.740, 0.118, 0.118), "white", 0.013, 0.0142, 0.006)
            with q.placed(Matrix.Translation((x, 1.712, 0.0142))) as n:
                for t in range(7):
                    a = math.pi * (0.20 + 0.60 * t / 6)
                    n.ink([(math.cos(a + e) * r, math.sin(a + e) * r) for r, e in ((0.058, -0.03), (0.070, -0.025), (0.070, 0.025), (0.058, 0.03))], "signal_red" if t == 0 else "ink")
                n.ink([(-0.004, 0.0), (0.004, 0.0), (math.sin(needle) * 0.060, math.cos(needle) * 0.060)], "signal_red", 2)
                n.ink(circle(0, 0, 0.010, 10), "ink", 3)
        for row in range(3):                                                   # Sicherungsreihen
            y = 1.480 - row * 0.200
            q.box((-0.165, y, 0.004), (0.520, 0.150, 0.012), "frame", 0.010, seg=1)
            q.box((-0.165, y, 0.0085), (0.470, 0.074, 0.008), "lining", 0.003, seg=1)
            for k in range(12):
                off = (row, k) in ((1, 7), (2, 3))
                x = -0.375 + k * 0.0382
                q.box((x, y, 0.0140), (0.034, 0.064, 0.008), "white", 0.003, seg=1)
                q.box((x, y + (-0.012 if off else 0.012), 0.0205), (0.014, 0.022, 0.012), "signal_red" if off else "frame", 0.003, seg=1)
        # Hauptschalter: roter Drehgriff auf gelber Platte
        q.plate(rect(0.320, 1.560, 0.230, 0.270), "tape", 0.0, 0.004, 0.016)
        q.cyl((0.320, 1.575, 0.012), 0.082, 0.018, "ink", "z", seg=24, r=0.004)
        q.box((0.320, 1.575, 0.034), (0.046, 0.150, 0.032), "signal_red", 0.014)
        text(shift(q, 0.0042), "MAIN", 0.320, 1.450, 0.030)
        q.plate(rect(0.320, 1.300, 0.230, 0.100), "white", 0.0, 0.002, 0.008)
        text(shift(q, 0.0022), "250 kW", 0.320, 1.318, 0.026)
        text(shift(q, 0.0022), "PLEASE BE GENTLE", 0.320, 1.278, 0.0120)
        warning(q, 0.320, 1.120, 0.140)
        for s, x in ((-1, 0.095), (1, 0.185)):
            q.box((x, 0.900, 0.014), (0.022, 0.150, 0.026), "steel", 0.008)
        for k in range(6):
            q.box((-0.165, 0.260 + k * 0.045, 0.003), (0.460, 0.026, 0.010), "lining", 0.004, rot=(0.3, 0, 0), seg=1)
        # Klebezettel der Hausverwaltung
        with q.placed(Matrix.Translation((-0.330, 0.760, 0.0006)) @ Matrix.Rotation(0.05, 4, "Z")) as n:
            n.plate(rect(0, 0, 0.150, 0.150), "tape", 0.0, 0.0012)
            for k, line in enumerate(("#7 IS THE", "COFFEE", "MACHINE.", "NEVER #7.")):
                text(shift(n, 0.0012), line, 0, 0.045 - k * 0.030, 0.0165)
    p.build()


def transfer_switch():
    """Netzumschalter: Wandkasten mit Hebel zwischen GRID und GENSET (eigenes Teil). 0,46 × 0,66 × 0,20."""
    p = Model("TransferSwitch")
    p.box((0, 0.330, 0.085), (0.460, 0.660, 0.170), "enclosure", 0.016, seg=3)
    with p.on("+z", (0, 0.330, 0.170)) as q:
        q.box((0, 0.020, 0.003), (0.360, 0.420, 0.010), "frame", 0.012, seg=1)
        q.cyl((0, -0.040, 0.012), 0.070, 0.014, "engine", "z", seg=24, r=0.004)
        q.torus((0, -0.040, 0.014), 0.105, 0.0050, "bezel", seg=28, sides=5)
        text(shift(q, 0.0082), "GRID", -0.105, 0.190, 0.030, "white")
        text(shift(q, 0.0082), "GENSET", 0.090, 0.190, 0.030, "white")
        q.plate(rect(0, -0.265, 0.360, 0.066), "white", 0.0, 0.002, 0.008)
        text(shift(q, 0.0022), "PLAN B", 0, -0.265, 0.034)
        for s in (-1, 1):
            q.cyl((s * 0.105, 0.142, 0.010), 0.0170, 0.008, "ink", "z", seg=14, r=0.002)
    p.build()
    lever = Model("Lever", origin=(0, 0.290, 0.190), parent="TransferSwitch")
    lever.cyl((0, 0.290, 0.196), 0.046, 0.030, "signal_red", "z", seg=20, r=0.006)
    lever.rod((0, 0.290, 0.204), (0, 0.420, 0.214), 0.0140, "signal_red", seg=10)
    lever.merge(lib.ball(0.0270), "ink", Matrix.Translation((0, 0.430, 0.215)))
    lever.build()
    for name, s in (("LampGrid", -1), ("LampGenset", 1)):
        lamp = Model(name, origin=(s * 0.105, 0.472, 0.186), parent="TransferSwitch")
        lamp.merge(lib.ball(0.0130), "led", Matrix.Translation((s * 0.105, 0.472, 0.186)))
        lamp.build()


def pipes():
    """Leerrohr als Baukasten: gerades Stück (1 m entlang +Y), Bogen und Schelle; dazu Kabelleiter (1 m entlang +X)."""
    p = Model("Pipe")
    p.cyl((0, 0.5, 0), 0.020, 1.0, "steel", "y", seg=10, r=0.0)
    p.build()
    p = Model("PipeBend")                                                      # von -Y kommend nach +X, Radius 0,08
    arc = [(0.08 - 0.08 * math.cos(a), 0.08 * math.sin(a) - 0.08, 0) for a in [k * math.pi / 2 / 6 for k in range(7)]]
    p.tube(arc, 0.020, "steel", seg=10)
    for at, axis in ((arc[0], "y"), (arc[-1], "x")):
        p.torus(at, 0.0205, 0.0045, "engine", axis, seg=12, sides=5)
    p.build()
    p = Model("PipeClamp")                                                     # um ein Rohr entlang Y, Wand bei z = -0,035
    p.torus((0, 0, 0), 0.0215, 0.0045, "engine", "y", seg=14, sides=5)
    p.box((0, 0, -0.027), (0.070, 0.022, 0.016), "engine", 0.003, seg=1)
    p.build()
    p = Model("CableLadder")
    for z in (-0.150, 0.150):
        p.box((0.5, 0.025, z), (1.0, 0.050, 0.012), "engine", 0.0)
    for k in range(4):
        p.box((0.125 + k * 0.250, 0.010, 0), (0.030, 0.014, 0.300), "engine", 0.003, seg=1)
    for k, (z, r, mat) in enumerate(((-0.105, 0.015, "ink"), (-0.072, 0.015, "ink"), (-0.030, 0.011, "blink"), (-0.004, 0.011, "blink"), (0.040, 0.012, "ink"), (0.070, 0.008, "paint"), (0.088, 0.008, "tape"), (0.108, 0.008, "paint"))):
        p.rod((0.0, 0.017 + r, z), (1.0, 0.017 + r, z), r, mat, seg=7, r=0.0)
    p.build()
    p = Model("LadderBracket")                                                 # Wandhalter unter der Leiter, Wand bei z = -0,2
    p.box((0, -0.010, 0), (0.040, 0.020, 0.400), "steel", 0.003, seg=1)
    p.box((0, -0.070, -0.192), (0.040, 0.140, 0.016), "steel", 0.003, seg=1)
    p.rod((0, -0.125, -0.186), (0, -0.018, 0.090), 0.009, "steel", seg=8, r=0.0)
    p.build()
    p = Model("CableDrop")                                                     # Kabel von der Leiter hinunter in einen Schrank, 0,45 hoch
    for k, (z, mat) in enumerate(((-0.105, "ink"), (-0.072, "ink"), (-0.030, "blink"), (-0.004, "blink"), (0.040, "ink"))):
        x = 0.020 + 0.006 * (k % 2)
        p.tube(bend([(-0.120, 0.482, z), (-0.040, 0.482, z), (x, 0.420, z * 0.9), (x + 0.010, 0.200, z * 0.7), (x, -0.020, z * 0.7)], 3), 0.012, mat, seg=7)
    p.box((0.022, 0.012, -0.022), (0.110, 0.028, 0.240), "ink", 0.008, seg=1)
    p.build()


# --- Notstromaggregat -------------------------------------------------------------------------------------------

def generator():
    """Schallgedämmtes Dieselaggregat: Tankwanne, Türen, Kühlergrill, Auspuff mit Klappe. 2,60 × 1,60 × 1,10."""
    p = Model("Generator")
    hx, hz = 1.30, 0.55
    # Tankwanne mit Staplertaschen
    base = block((2.60, 0.260, 1.100), "frame", (0, 0.150, 0), 0.020)
    for x in (-0.420, 0.420):
        cut(base, block((0.240, 0.100, 1.300), "ink", (x, 0.110, 0), 0.010), "DIFFERENCE")
    soften(base, 0.004)
    p.skin([base])
    for x in (-1.120, 1.120):
        for z in (-0.420, 0.420):
            p.cyl((x, 0.012, z), 0.060, 0.024, "ink", "y", seg=14, r=0.004)
    # Haube mit abgeschrägten Oberkanten
    prof = [(-0.525, 0.270), (0.525, 0.270), (0.525, 1.220), (0.400, 1.360), (-0.400, 1.360), (-0.525, 1.220)]
    hood = lib.to_object(prism(rounded(prof, [0.01, 0.01, 0.05, 0.05, 0.05, 0.05], 4), Z, Y, X, -1.265, 1.265), "tint")
    cut(hood, block((0.300, 0.300, 0.760), "ink", (1.200, 0.780, 0), 0.030), "DIFFERENCE")           # Schacht für den Kühlergrill
    soften(hood, 0.010)
    p.skin([hood])
    p.box((0, 0.285, 0), (2.560, 0.020, 1.070), "tint_dark", 0.004, seg=1)
    # Kühlergrill an der Stirnseite
    fan = Matrix.Translation((1.075, 0.780, 0)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
    with p.placed(fan) as q:
        q.torus((0, 0, 0), 0.140, 0.010, "engine", seg=24, sides=5)
        q.rotor(0.130, 0.036, 7, "bezel", "steel", 0.0, 0.010)
    for k in range(6):
        p.box((1.255, 0.660 + k * 0.048, 0), (0.022, 0.030, 0.760), "steel", 0.006, rot=(0, 0, 0.55), seg=1)
    p.box((1.268, 0.780, 0), (0.012, 0.330, 0.030), "frame", 0.003, seg=1)
    # beide Längsseiten: Türen mit Lamellen, Griffen und Scharnieren
    for s in (1, -1):
        with p.on("+z" if s > 0 else "-z", (0, 0, s * 0.525)) as q:
            for x in (-0.800, 0.0, 0.640) if s > 0 else (-0.700, 0.050, 0.800):
                w = 0.700 if x < 0.5 else 0.520
                q.box((x, 0.750, 0.004), (w, 0.830, 0.014), "tint", 0.012)
                for k in range(6):
                    q.box((x, 0.440 + k * 0.052, 0.012), (w - 0.160, 0.030, 0.012), "tint_dark", 0.0, rot=(0.45, 0, 0))
                q.box((x + w / 2 - 0.060, 0.860, 0.014), (0.036, 0.110, 0.012), "ink", 0.006, seg=1)
                q.box((x + w / 2 - 0.060, 0.866, 0.024), (0.018, 0.076, 0.012), "steel", 0.005, seg=1)
                for y in (0.480, 1.020):
                    q.cyl((x - w / 2 - 0.002, y, 0.012), 0.012, 0.090, "steel", "y", seg=8, r=0.0)
    with p.on("+z", (0, 0, 0.5410)) as q:
        # Bedienfeld hinter einem Fenster (rechte Tür)
        q.box((0.620, 0.985, 0.000), (0.330, 0.240, 0.014), "ink", 0.014, seg=1)
        q.plate(rect(0.545, 0.985, 0.120, 0.120), "white", 0.006, 0.0085, 0.012)
        with q.placed(Matrix.Translation((0.545, 0.962, 0.0086))) as n:
            for t in range(7):
                a = math.pi * (0.15 + 0.70 * t / 6)
                n.ink([(math.cos(a + e) * r, math.sin(a + e) * r) for r, e in ((0.040, -0.05), (0.052, -0.04), (0.052, 0.04), (0.040, 0.05))], "signal_red" if t == 6 else "ink")
            n.ink([(0.003, -0.003), (0.0, 0.005), (-0.034, 0.030)], "signal_red", 2)
            n.ink(circle(0, 0, 0.007, 8), "ink", 3)
        for k, mat in enumerate(("led", "tape", "signal_red")):
            q.cyl((0.655 + k * 0.040, 1.030, 0.010), 0.012, 0.008, mat, "z", seg=10, r=0.002)
        q.quads([(0.695, 0.985 - k * 0.026, 0.100, 0.012) for k in range(3)], "bezel", 0.0078)
        # Aufdruck auf der linken Tür
        text(shift(q, 0.0014), "DIESELGEIST", -0.800, 1.070, 0.080, "white")
        q.plate(rect(-0.830, 0.955, 0.500, 0.062), "white", 0.0, 0.0022, 0.010)
        text(shift(q, 0.0024), "100% GREEN*", -0.910, 0.955, 0.032, "tint_dark")
        text(shift(q, 0.0024), "*THE PAINT", -0.675, 0.952, 0.020, "ink")
        warning(q, 0.0, 1.010, 0.170)
        # Not-Aus
        q.plate(circle(0.250, 1.000, 0.048, 20), "tape", 0.0, 0.006)
        q.cyl((0.250, 1.000, 0.018), 0.030, 0.026, "signal_red", "z", seg=18, r=0.007)
    # Dach: Auspuff, Hebeösen, Tankdeckel
    p.cyl((-0.900, 1.372, 0), 0.090, 0.024, "steel", "y", seg=18, r=0.004)
    p.rod((-0.900, 1.360, 0), (-0.900, 1.580, 0), 0.050, "engine", seg=16)
    p.cyl((-0.900, 1.470, 0), 0.066, 0.130, "steel", "y", seg=16, r=0.010)
    for x in (-0.350, 0.550):
        p.turned([(math.sin(a) * 0.012, 0.050 + math.cos(a) * 0.012) for a in [math.tau * k / 6 for k in range(6)]], "tape", (x, 1.385, 0), "z", 16)
        p.box((x, 1.362, 0), (0.110, 0.012, 0.060), "tape", 0.004, seg=1)
    p.cyl((0.950, 1.376, 0.180), 0.055, 0.034, "signal_red", "y", seg=16, r=0.008)
    p.box((0.950, 1.398, 0.180), (0.085, 0.016, 0.020), "ink", 0.005, seg=1)
    text_top = tech.face("+y", (0.660, 1.360, 0.180))
    with p.placed(text_top) as q:
        text(q, "OAT MILK", 0.0, 0.026, 0.040, "white")
        text(q, "DOES NOT GO HERE", 0.0, -0.026, 0.020, "white")
    p.build()
    flap = Model("Flap", origin=(-0.952, 1.586, 0), parent="Generator")            # Regenklappe, kippt um ihr Scharnier
    flap.cyl((-0.900, 1.588, 0), 0.058, 0.010, "steel", "y", seg=16, r=0.002)
    flap.box((-0.968, 1.600, 0), (0.050, 0.014, 0.026), "ink", 0.004, seg=1)
    flap.build()
    lamp = Model("Beacon", origin=(1.050, 1.360, -0.250), parent="Generator")
    lamp.cyl((1.050, 1.372, -0.250), 0.048, 0.024, "ink", "y", seg=16, r=0.004)
    lamp.build()
    glow = Model("BeaconGlow", origin=(1.050, 1.384, -0.250), parent="Generator")
    glow.turned([(0.0, 0.0), (0.0, 0.038), (0.050, 0.036), (0.072, 0.022), (0.078, 0.0)], "blink", (1.050, 1.384, -0.250), "y", 16)
    glow.build()


def pad():
    """Betonsockel, der bei schrägem Boden tief genug reicht. Oberkante bei 0,14."""
    p = Model("GeneratorPad")
    p.box((0, -0.330, 0), (3.10, 0.940, 1.60), "concrete", 0.030)
    with p.on("+y", (0, 0.140, 0)) as q:
        q.quads([(s * 1.46, 0, 0.060, 1.44) for s in (-1, 1)] + [(0, s * 0.71, 2.98, 0.060) for s in (-1, 1)], "tape", 0.0010)
        q.quads([(-1.40 + k * 0.28, s * 0.71, 0.120, 0.060) for k in range(11) for s in (-1, 1)], "ink", 0.0016)
    p.build()


def bollard():
    """Anfahrschutz. 1,00 hoch, dazu 0,5 im Boden."""
    p = Model("Bollard")
    p.cyl((0, 0.240, 0), 0.070, 1.480, "tape", "y", seg=18, r=0.030)
    for y in (0.420, 0.720):
        p.turned([(-0.050, 0.0700), (-0.050, 0.0715), (0.050, 0.0715), (0.050, 0.0700)], "ink", (0, y, 0), "y", 18)
    p.cyl((0, 0.010, 0), 0.120, 0.030, "ink", "y", seg=18, r=0.006)
    p.build()


def wall_box():
    """Anschlusskasten an der Außenwand mit Flanschsteckdose. 0,40 × 0,50 × 0,16, Rückseite bei z = 0."""
    p = Model("WallBox")
    p.box((0, 0, 0.070), (0.400, 0.500, 0.140), "lining", 0.018, seg=3)
    p.box((0, 0.262, 0.085), (0.440, 0.022, 0.190), "engine", 0.006, rot=(0.12, 0, 0), seg=1)
    with p.on("+z", (0, 0, 0.140)) as q:
        warning(q, 0, 0.120, 0.130)
        q.cyl((0, -0.090, 0.010), 0.080, 0.030, "signal_red", "z", seg=22, r=0.006)
        q.cyl((0, -0.090, 0.026), 0.058, 0.006, "ink", "z", seg=20, r=0.002)
        for x in (-0.170, 0.170):
            for y in (-0.220, 0.220):
                q.screw(x, y, 0.010, "steel")
    p.build()


def feed():
    """Dicke Gummileitung mit Stecker vom Aggregat zum Kasten: Ursprung am Aggregat, Kasten 0,62 weiter in +Z auf Höhe 0,88."""
    p = Model("GeneratorFeed")
    plug = Vector((0, 0.880, 0.440))
    p.tube(bend([(0, 0.420, -0.020), (0, 0.400, 0.120), (0.030, 0.130, 0.260), (0.020, 0.240, 0.360), (0.0, 0.640, 0.330), (0, 0.860, 0.360), tuple(plug)], 4), 0.030, "ink", seg=9)
    p.cyl((0, 0.880, 0.440), 0.050, 0.100, "signal_red", "z", seg=16, r=0.010)
    p.cyl((0, 0.420, 0.0), 0.052, 0.030, "steel", "z", seg=16, r=0.004)
    p.build()


def jerrycan():
    """Reservekanister. 0,34 × 0,46 × 0,16."""
    p = Model("JerryCan")
    body = lib.to_object(prism(rounded([(-0.170, 0), (0.170, 0), (0.170, 0.330), (0.110, 0.400), (-0.170, 0.400)], [0.04, 0.04, 0.04, 0.03, 0.04], 4), X, Y, Z, -0.080, 0.080), "signal_red")
    soften(body, 0.012)
    p.skin([body])
    for z in (-0.040, 0.0, 0.040):
        p.tube([(-0.120, 0.390, z), (-0.110, 0.440, z), (0.040, 0.440, z), (0.050, 0.390, z)], 0.0095, "signal_red", seg=7)
    p.rod((0.138, 0.360, 0), (0.176, 0.405, 0), 0.024, "ink", seg=12)
    for s in (1, -1):
        with p.on("+z" if s > 0 else "-z", (0, 0.200, s * 0.080)) as q:
            for a in (0.72, -0.72):
                q.box((0, 0, 0.000), (0.340, 0.020, 0.012), "signal_red", 0.005, rot=(0, 0, a), seg=1)
            q.plate(rect(0, 0, 0.170, 0.076), "white", 0.004, 0.0085, 0.008)
            text(shift(q, 0.0088), "PLAN C", 0, 0, 0.032)
    p.build()


stage = lib.Stage("SWF_Servers", "servers.glb", "Servers")
slim()
tower()
octet()
monolith()
crates()
crown()
switch()
patch_panel()
patch_cords()
blank_panels()
router()
loom("CrownLoom", 0.0)
loom("CrownLoomHall", 0.42)
ups()
battery_cabinet()
battery_row()
main_board()
transfer_switch()
pipes()
generator()
pad()
bollard()
wall_box()
feed()
jerrycan()
tech.shelve()
result = stage.finish()
print("SERVERS", {k: v for k, v in result.items() if k != "parts"})
