"""Sektionaltor für Garage und Halle (Blender 4.2+/5.x, über das Blender-MCP oder blender -b -P).

Exportiert nach assets/models/door.glb. Teile je Tor (Garage 3,4 × 2,3 m, Hall 5 × 4 m):
- <Tor>Section, <Tor>Glazed: eine Sektion (mit Fenstern), Ursprung = Mitte der Unterkante, außen = +Z
- <Tor>Track: Laufschienen, Federwelle und Antrieb; Ursprung = Mitte der Öffnung am Boden, innen = -Z
- Switch: Wandschalter, Ursprung = Mitte des Gehäuses, Vorderseite nach -Z
Die Bahn der Sektionen rechnet world/door_track.gd; Radius und Abstände müssen dazu passen.
"""

import importlib
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import swf_house as h

importlib.reload(lib)
importlib.reload(h)
from swf_house import SOFT, at, facade, frame, plain, plate, put, rect, sheet, soft, turned

THICK = 0.044        # Stärke einer Sektion
RADIUS = 0.24        # Bogen der Laufschiene (DoorTrack.RADIUS)
BEND = 0.03          # Bogen beginnt so weit über der Öffnung (DoorTrack.BEND)
DEPTH = -0.1         # Lage der Bahn hinter der Wand (DoorTrack.DEPTH)


def section(name, w, t, fields, glazed=False):
    """Sektion w × t mit eingeprägten Kassetten, innen Scharniere und Laufrollen."""
    p = lib.Part(name)
    z = THICK * 0.5
    gap = 0.09
    fw = (w - gap * (fields + 1)) / fields
    spans = [(-w * 0.5 + gap + i * (fw + gap), -w * 0.5 + gap + i * (fw + gap) + fw) for i in range(fields)]
    y0, y1 = 0.1, t - 0.1
    if glazed:
        holes = [(a, b, y0, y1) for a, b in spans]
        for yaw in (0.0, math.pi):
            put(p, at(0, 0, 0, yaw), facade, -w * 0.5, w * 0.5, 0.004, t - 0.004, holes, "gate", 0.0, None, z)
        for a, b in spans:
            frame_c = ((a + b) * 0.5, (b - a) * 0.5)
            for yaw in (0.0, math.pi):
                c = frame_c[0] if yaw == 0.0 else -frame_c[0]
                put(p, at(0, 0, 0, yaw), frame, c - frame_c[1], c + frame_c[1], y0, y1,
                    [(-0.022, 0.0), (-0.022, z + 0.004), (-0.014, z + 0.012), (0.012, z + 0.012), (0.018, z)], "trim")
            plain(p, (frame_c[0], (y0 + y1) * 0.5, 0), (b - a, y1 - y0, 0.006), "glass", "zZ")
    else:
        plate(p, rect(-w * 0.5, w * 0.5, 0.004, t - 0.004), -z, z, "gate", bevel=0.007)
        for a, b in spans:
            frame(p, a, b, y0, y1, [(-0.03, z), (-0.022, z + 0.009), (-0.008, z + 0.009), (0.0, z)], "gate")
    # Dunkle Fuge zur nächsten Sektion
    plain(p, (0, t, 0), (w - 0.02, 0.02, THICK * 0.55), "groove", "zZ")
    # Innenseite: Scharniere und Rollen an den Enden
    for i in range(1, fields):
        x = -w * 0.5 + gap * 0.5 + i * (fw + gap)
        soft(p, (x, t - 0.035, -z - 0.006), (0.05, 0.12, 0.012), "steel", 0.004)
        p.cyl((x, t, -z - 0.01), 0.011, 0.06, "steel", "x", seg=8, r=0.0)
    for m in (-1, 1):
        soft(p, (m * (w * 0.5 - 0.04), t * 0.5, -z - 0.006), (0.06, t - 0.03, 0.012), "steel", 0.004)
        p.rod((m * (w * 0.5 - 0.05), t - 0.02, 0), (m * (w * 0.5 + 0.045), t - 0.02, 0), 0.007, "steel", seg=6, r=0.0)
        p.cyl((m * (w * 0.5 + 0.04), t - 0.02, 0), 0.022, 0.016, "ink", "x", seg=10, r=0.004)
    p.build(SOFT)


def bottom(name, w):
    """Gummilippe und Griff an der untersten Sektion."""
    p = lib.Part(name)
    z = THICK * 0.5
    soft(p, (0, 0.012, 0), (w - 0.01, 0.028, THICK + 0.012), "ink", 0.008)
    for side in (1, -1):
        for x in (-0.13, 0.13):
            soft(p, (x, 0.055, side * (z + 0.018)), (0.03, 0.035, 0.036), "frame", 0.006)
        p.rod((-0.16, 0.055, side * (z + 0.036)), (0.16, 0.055, side * (z + 0.036)), 0.012, "frame", seg=8, r=0.004)
    p.build(SOFT)


def path(height, run):
    """Bahn als [(z, y)] vom Boden über den Bogen bis unter die Decke."""
    top = height + BEND
    pts = [(DEPTH, 0.0), (DEPTH, top)]
    for k in range(1, 7):
        a = k * math.pi / 12
        pts.append((DEPTH - RADIUS * (1 - math.cos(a)), top + RADIUS * math.sin(a)))
    return pts + [(DEPTH - RADIUS - run, top + RADIUS)]


def rail(p, x, m, pts, d=0.022):
    """C-Schiene entlang der Bahn, offen zur Mitte (m = Seite)."""
    import bmesh
    from mathutils import Vector
    # Querschnitt (quer zur Bahn, nach außen)
    prof = [(-d, 0.0), (-d, 0.03), (d, 0.03), (d, 0.0), (d - 0.005, 0.0), (d - 0.005, 0.025), (-d + 0.005, 0.025), (-d + 0.005, 0.0)]
    rows = []
    bm = bmesh.new()
    for i, q in enumerate(pts):
        a, b = Vector(pts[max(i - 1, 0)]), Vector(pts[min(i + 1, len(pts) - 1)])
        t = (b - a).normalized()
        n = Vector((-t.y, t.x))
        rows.append([bm.verts.new((x + m * e, q[1] + n.y * c, q[0] + n.x * c)) for c, e in prof])
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(len(prof)):
            j = (k + 1) % len(prof)
            bm.faces.new((r0[k], r0[j], r1[j], r1[k]))
    for r in (rows[0], rows[-1]):
        bm.faces.new(r)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "steel")


def track(name, w, height, run, ceiling):
    """Schienen links und rechts, Federwelle über dem Sturz, Antrieb unter der Decke."""
    p = lib.Part(name)
    pts = path(height, run)
    x = w * 0.5 + 0.03
    end_z, top = pts[-1]
    for m in (-1, 1):
        rail(p, m * x, m, pts)
        # Halter an der Wand und Abhängung an der Decke
        for y in [0.25 + i * (height - 0.4) / 3 for i in range(4)]:
            soft(p, (m * (x + 0.036), y, DEPTH * 0.5 + 0.004), (0.012, 0.06, -DEPTH + 0.02), "steel", 0.003)
        for z in (DEPTH - RADIUS - 0.15, end_z + 0.12):
            soft(p, (m * (x + 0.036), (top + ceiling) * 0.5, z), (0.012, ceiling - top + 0.05, 0.035), "steel", 0.003)
        # Seiltrommel
        turned(p, [(0.02, -0.03), (0.055, -0.03), (0.055, -0.022), (0.042, -0.018), (0.042, 0.018), (0.055, 0.022), (0.055, 0.03), (0.02, 0.03)],
               "steel", (m * (x - 0.12), height + 0.37, -0.075), 14, "x")
        soft(p, (m * (x + 0.02), height + 0.37, -0.06), (0.012, 0.14, 0.12), "steel", 0.003)
    y = height + 0.37
    p.rod((-x - 0.03, y, -0.075), (x + 0.03, y, -0.075), 0.013, "steel", seg=8, r=0.0)
    # Torsionsfedern links und rechts vom Mittellager
    for m in (-1, 1):
        a, b = m * 0.12, m * (x - 0.35)
        n = 18
        prof = []
        for k in range(n):
            t0, t1 = k / n, (k + 0.5) / n
            prof += [(0.031, (b - a) * t0), (0.037, (b - a) * (t0 + t1) * 0.5), (0.031, (b - a) * t1)]
        if m < 0:
            prof = prof[::-1]
        turned(p, prof, "frame", (a, y, -0.075), 10, "x")
        turned(p, [(0.0, -0.025), (0.043, -0.025), (0.043, 0.025), (0.0, 0.025)], "red", (b, y, -0.075), 12, "x")
    soft(p, (0, y, -0.05), (0.05, 0.15, 0.1), "steel", 0.006)
    # Antrieb: Mittelschiene und Motorkasten mit Licht
    my = top + 0.055
    soft(p, (0, my, (DEPTH - 0.02 + end_z) * 0.5), (0.05, 0.03, abs(end_z - DEPTH) - 0.04), "steel", 0.006)
    mz = end_z - 0.16
    soft(p, (0, my - 0.012, mz), (0.26, 0.13, 0.36), "gate", 0.03, seg=2)
    soft(p, (0, my - 0.075, mz - 0.02), (0.18, 0.03, 0.2), "light", 0.012)
    soft(p, (0, my - 0.02, mz + 0.185), (0.12, 0.05, 0.012), "ink", 0.004)
    for m in (-1, 1):
        soft(p, (m * 0.12, (my + ceiling) * 0.5, mz), (0.02, ceiling - my, 0.03), "steel", 0.004)
    # Notentriegelung: rote Schnur
    p.rod((0, my - 0.01, DEPTH - RADIUS - 0.35), (0, my - 0.26, DEPTH - RADIUS - 0.35), 0.004, "red", seg=5, r=0.0)
    turned(p, [(0.0, -0.05), (0.014, -0.045), (0.018, -0.02), (0.01, 0.0), (0.0, 0.0)], "red", (0, my - 0.26, DEPTH - RADIUS - 0.35), 8)
    p.build(SOFT)


def switch():
    """Tasten nach -Z: großer Taster, darunter der Platz für die Leuchte (setzt das Spiel)."""
    p = lib.Part("Switch")
    put(p, at(0, 0, 0, math.pi), plate, rect(-0.06, 0.06, -0.1, 0.1), -0.03, 0.018, "trim", 0.02, "xy", 0.006)
    put(p, at(0, 0.035, -0.018, math.pi), turned, [(0.034, 0.0), (0.034, 0.005), (0.027, 0.007), (0.027, 0.013), (0.023, 0.016), (0.0, 0.016)], "shop", (0, 0, 0), 18, "z")
    # Leerrohr zur Decke
    p.rod((0, 0.1, 0.018), (0, 1.36, 0.018), 0.011, "engine", seg=8, r=0.0)
    for y in (0.45, 0.95):
        soft(p, (0, y, 0.022), (0.05, 0.02, 0.018), "engine", 0.004)
    p.build(SOFT)


stage = lib.Stage("SWF_Door", "door.glb", "Door")
section("GarageSection", 3.5, 0.47, 4)
section("GarageGlazed", 3.5, 0.47, 4, True)
bottom("GarageBottom", 3.5)
track("GarageTrack", 3.5, 2.3, 2.15, 2.785)
section("HallSection", 5.1, 0.505, 6)
section("HallGlazed", 5.1, 0.505, 6, True)
bottom("HallBottom", 5.1)
track("HallTrack", 5.1, 4.0, 3.85, 4.97)
switch()
result = stage.finish()
print("DOOR", result["total"], result["tris"])
