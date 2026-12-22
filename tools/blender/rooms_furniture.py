"""Möbel für die Zimmer hinter den Fenstern (build_rooms.py). Koordinaten wie überall: Y oben, Meter.

Ein Zimmer ist 3 m breit (x -1,5 bis 1,5), 2,7 m hoch und 3 m tief (z 0 am Fenster bis -3 an der
Rückwand). Gerendert wird es als Bild, deshalb darf hier alles fein gerundet sein.
"""

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

W, H, D = 1.5, 2.7, 3.0
GLOW = {}                    # Material -> Leuchtstärke bei eingeschaltetem Licht


def paint(name, rgb, glow=0.0):
    """Material anlegen oder umfärben; rgb als Hex wie im Spiel."""
    rgb = rgb.lstrip("#")
    lib.PREVIEW[name] = tuple(int(rgb[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    if name not in lib.MATS:
        lib.MATS.append(name)
    if glow:
        GLOW[name] = glow
    return name


for _name, _rgb in {
    "r_white": "e9e4d8", "r_cream": "e2d2b0", "r_wood": "a8744a", "r_wood_dark": "70492f", "r_wood_light": "c99e6c", "r_black": "2c2b33",
    "r_grey": "8d8f98", "r_steel": "b4b8c2", "r_red": "c4483c", "r_orange": "db7f35", "r_yellow": "e3b443", "r_green": "5f8f4e", "r_leaf": "6fa553",
    "r_leaf2": "3f7a45", "r_teal": "3f8f8b", "r_blue": "3f72b0", "r_sky": "8fbcd8", "r_navy": "2f3f66", "r_purple": "7a5496", "r_pink": "d9839b",
    "r_brown": "5d4436", "r_card": "bf935f", "r_tape": "ddc074", "r_terra": "bb6643", "r_foam": "4a4a57", "r_skin": "d8a988", "r_paper": "efe9da",
}.items():
    paint(_name, _rgb)
paint("r_screen", "9fd4ff", 2.2)
paint("r_led_blue", "4aa8ff", 9.0)
paint("r_led_green", "59ff9a", 7.0)
paint("r_led_pink", "ff58b8", 7.0)
paint("r_bulb", "ffd9a0", 26.0)
paint("r_tube", "f3f6ff", 9.0)
paint("r_shade", "f0c98a", 3.2)
paint("r_shade_red", "e0674e", 3.0)
paint("r_fire", "ff9a3c", 12.0)


def box(p, c, s, mat, r=0.02, rot=(0, 0, 0)):
    return p.box(c, s, mat, r, rot, seg=2)


def cyl(p, c, radius, h, mat, axis="y", r=0.01, seg=24, r2=None, rot=None):
    return p.cyl(c, radius, h, mat, axis, r2, seg, r, rot)


def ball(p, c, r, mat, s=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=r)
    return p.merge(bm, mat, Matrix.Translation(Vector(c)) @ Matrix.Diagonal(Vector((*s, 1.0))))


def shell(p, wall, floor, back=None, skirting="r_white", ceiling="r_white"):
    """Wände, Boden, Decke; vorn offen. back: eigene Farbe für die Rückwand."""
    t = 0.1
    e = 0.02
    box(p, (-W - t * 0.5, H * 0.5, -D * 0.5), (t, H + 0.2, D + e), wall, 0)
    box(p, (W + t * 0.5, H * 0.5, -D * 0.5), (t, H + 0.2, D + e), wall, 0)
    box(p, (0, H * 0.5, -D - t * 0.5), (2 * W + 0.2, H + 0.2, t), back or wall, 0)
    box(p, (0, -t * 0.5, -D * 0.5), (2 * W + 0.2, t, D + e), floor, 0)
    box(p, (0, H + t * 0.5, -D * 0.5), (2 * W + 0.2, t, D + e), ceiling, 0)
    if skirting:
        for s in (-1, 1):
            box(p, (s * (W - 0.012), 0.06, -D * 0.5), (0.025, 0.12, D), skirting, 0.004)
        box(p, (0, 0.06, -D + 0.012), (2 * W, 0.12, 0.025), skirting, 0.004)


def boards(p, mat, n=10):
    """Dielen: dünne dunkle Fugen auf dem Boden."""
    for i in range(1, n):
        box(p, (-W + 2 * W * i / n, 0.001, -D * 0.5), (0.012, 0.004, D), mat, 0)


def rug(p, c, w, d, mat, edge):
    box(p, (c[0], 0.008, c[1]), (w, 0.016, d), edge, 0.006)
    box(p, (c[0], 0.014, c[1]), (w - 0.16, 0.016, d - 0.16), mat, 0.006)


def books(p, x0, x1, y, z, depth, seed, face=1.0, tall=0.24, mats=("r_red", "r_blue", "r_yellow", "r_green", "r_cream", "r_navy", "r_teal", "r_orange", "r_purple")):
    rnd = random.Random(seed)
    x = x0
    while x < x1 - 0.02:
        w = min(rnd.uniform(0.025, 0.06), x1 - x)
        h = tall * rnd.uniform(0.72, 1.0)
        if rnd.random() < 0.08:
            x += rnd.uniform(0.04, 0.1)
            continue
        box(p, (x + w * 0.5, y + h * 0.5, z), (w - 0.004, h, depth), rnd.choice(mats), 0.004)
        x += w


def bookcase(p, c, w, h, d=0.3, rows=5, wood="r_wood", seed=1, fill=1.0, yaw=0.0):
    """Regal voller Bücher, Rücken an der Wand hinter c (z = Rückseite)."""
    q = lib.Part("tmp")
    box(q, (0, h * 0.5, 0.012), (w, h, 0.02), wood, 0.004)
    for s in (-1, 1):
        box(q, (s * (w * 0.5 - 0.015), h * 0.5, d * 0.5), (0.03, h, d), wood, 0.006)
    for k in range(rows + 1):
        y = 0.04 + (h - 0.06) * k / rows
        box(q, (0, y, d * 0.5), (w, 0.028, d), wood, 0.006)
        if k < rows:
            gap = (h - 0.06) / rows
            books(q, -w * 0.5 + 0.04, -w * 0.5 + 0.04 + (w - 0.08) * fill, y + 0.014, d * 0.5 + 0.02, d * 0.62, seed * 31 + k, tall=gap * 0.86)
    place(p, q, c, yaw)


def place(p, q, c, yaw=0.0):
    bmesh.ops.transform(q.bm, matrix=Matrix.Translation(Vector(c)) @ Matrix.Rotation(yaw, 4, "Y"), verts=q.bm.verts)
    me = bpy.data.meshes.new("tmp")
    q.bm.to_mesh(me)
    q.bm.free()
    p.bm.from_mesh(me)
    bpy.data.meshes.remove(me)


def sofa(p, c, w, mat, cushions=("r_yellow", "r_teal"), yaw=0.0):
    q = lib.Part("tmp")
    box(q, (0, 0.24, 0), (w, 0.3, 0.82), mat, 0.07)
    box(q, (0, 0.56, -0.32), (w, 0.6, 0.24), mat, 0.09)
    for s in (-1, 1):
        box(q, (s * (w * 0.5 - 0.09), 0.44, 0.02), (0.2, 0.42, 0.84), mat, 0.08)
    n = 2
    for i in range(n):
        ww = (w - 0.4) / n
        box(q, (-w * 0.5 + 0.2 + ww * (i + 0.5), 0.44, 0.06), (ww - 0.02, 0.16, 0.66), mat, 0.06)
    for i, m in enumerate(cushions):
        box(q, ((-1 if i % 2 == 0 else 1) * (w * 0.5 - 0.36), 0.66, -0.12), (0.36, 0.34, 0.14), m, 0.06, (-0.3, 0, 0.15 * (-1) ** i))
    place(p, q, c, yaw)


def frame(p, c, w, h, mat, inner, yaw=0.0, art=()):
    """Bild an der Wand; art: Flecken [(x, y, w, h, Material)]."""
    q = lib.Part("tmp")
    box(q, (0, 0, 0.015), (w, h, 0.03), mat, 0.008)
    box(q, (0, 0, 0.026), (w - 0.07, h - 0.07, 0.02), inner, 0.002)
    for x, y, ww, hh, m in art:
        box(q, (x, y, 0.036), (ww, hh, 0.012), m, 0.004)
    place(p, q, c, yaw)


def floor_lamp(p, c, h=1.6, shade="r_shade"):
    cyl(p, (c[0], 0.015, c[1]), 0.15, 0.03, "r_black")
    cyl(p, (c[0], h * 0.5, c[1]), 0.014, h, "r_black", seg=10)
    cyl(p, (c[0], h, c[1]), 0.2, 0.28, shade, r2=0.13, r=0.0)
    return (c[0], h - 0.02, c[1])


def pendant(p, x, z, y=2.1, shade="r_shade", r=0.24):
    cyl(p, (x, (y + H) * 0.5, z), 0.008, H - y, "r_black", seg=8, r=0)
    cyl(p, (x, y, z), r, 0.18, shade, r2=0.07, r=0.0)
    ball(p, (x, y - 0.08, z), 0.055, "r_bulb")
    return (x, y - 0.16, z)


def bare_bulb(p, x, z, y=2.05):
    cyl(p, (x, (y + H) * 0.5, z), 0.01, H - y, "r_black", seg=8, r=0)
    cyl(p, (x, y, z), 0.03, 0.08, "r_black", seg=12)
    ball(p, (x, y - 0.09, z), 0.06, "r_bulb")
    return (x, y - 0.12, z)


def tubes(p, z=-1.4, w=1.6):
    box(p, (0, H - 0.05, z), (w, 0.06, 0.24), "r_white", 0.01)
    box(p, (0, H - 0.085, z), (w - 0.08, 0.02, 0.16), "r_tube", 0.004)
    return (0, H - 0.2, z)


def plant(p, c, h, pot="r_terra", leaves=14, seed=1, leaf=("r_leaf", "r_leaf2"), spread=0.5, r=0.13):
    """Topfpflanze mit großen Blättern."""
    rnd = random.Random(seed)
    cyl(p, (c[0], c[1] + r * 0.9, c[2]), r * 0.78, r * 1.8, pot, r2=r, r=0.012)
    base = Vector((c[0], c[1] + r * 1.8, c[2]))
    for i in range(leaves):
        a = i * 2.39996
        up = rnd.uniform(0.35, 1.0)
        tip = base + Vector((math.cos(a) * spread * h * (1.15 - up * 0.6), h * up, math.sin(a) * spread * h * (1.15 - up * 0.6)))
        mid = base.lerp(tip, 0.55) + Vector((0, h * 0.1, 0))
        p.tube([base, mid], 0.008, "r_leaf2", seg=5)
        blade(p, mid, tip, h * 0.2, leaf[i % len(leaf)])


def blade(p, a, b, w, mat):
    a, b = Vector(a), Vector(b)
    d = b - a
    side = d.cross(Vector((0, 1, 0)))
    side = (side.normalized() if side.length > 1e-4 else Vector((1, 0, 0))) * w * 0.5
    bm = bmesh.new()
    pts = [a, a.lerp(b, 0.35) - side, a.lerp(b, 0.7) - side * 0.75, b + Vector((0, -w * 0.25, 0)), a.lerp(b, 0.7) + side * 0.75, a.lerp(b, 0.35) + side]
    ridge = [a + Vector((0, 0.002, 0)), a.lerp(b, 0.35) + Vector((0, w * 0.16, 0)), a.lerp(b, 0.7) + Vector((0, w * 0.14, 0))]
    v = [bm.verts.new(q) for q in pts]
    m = [bm.verts.new(q) for q in ridge]
    for f in ((v[0], v[1], m[1]), (v[1], v[2], m[2], m[1]), (v[2], v[3], m[2]), (v[3], v[4], m[2]), (v[4], v[5], m[1], m[2]), (v[5], v[0], m[1])):
        bm.faces.new(f)
    return p.merge(bm, mat)


def screen(p, c, w, h, yaw=0.0, stand=True, mat="r_screen"):
    q = lib.Part("tmp")
    box(q, (0, 0, 0), (w, h, 0.035), "r_black", 0.01)
    box(q, (0, 0, 0.016), (w - 0.035, h - 0.035, 0.008), mat, 0.002)
    if stand:
        box(q, (0, -h * 0.5 - 0.07, -0.02), (0.04, 0.16, 0.03), "r_black", 0.006)
        box(q, (0, -h * 0.5 - 0.145, 0.0), (0.24, 0.015, 0.16), "r_black", 0.006)
    place(p, q, c, yaw)


def desk(p, c, w, d=0.62, top="r_wood_light", leg="r_black", h=0.74):
    box(p, (c[0], h, c[1]), (w, 0.04, d), top, 0.01)
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(p, (c[0] + sx * (w * 0.5 - 0.05), h * 0.5, c[1] + sz * (d * 0.5 - 0.05)), (0.045, h, 0.045), leg, 0.006)


def office_chair(p, c, mat="r_navy", yaw=0.0):
    q = lib.Part("tmp")
    box(q, (0, 0.48, 0), (0.46, 0.09, 0.44), mat, 0.035)
    box(q, (0, 0.82, 0.21), (0.42, 0.54, 0.07), mat, 0.03, (0.12, 0, 0))
    cyl(q, (0, 0.28, 0), 0.025, 0.34, "r_black")
    for k in range(5):
        a = k * math.tau / 5
        q.rod((0, 0.09, 0), (0.24 * math.cos(a), 0.05, 0.24 * math.sin(a)), 0.016, "r_black")
    place(p, q, c, yaw)


def carton(p, c, s, yaw=0.0, tape=True, mark=None):
    q = lib.Part("tmp")
    box(q, (0, s[1] * 0.5, 0), s, "r_card", 0.01)
    if tape:
        box(q, (0, s[1] * 0.5, 0), (0.07, s[1] + 0.006, s[2] + 0.006), "r_tape", 0.002)
    if mark:
        box(q, (s[0] * 0.24, s[1] * 0.6, s[2] * 0.5), (s[0] * 0.3, s[1] * 0.24, 0.008), mark, 0.002)
    place(p, q, c, yaw)


def bed(p, x, z0, z1, w, sheet, blanket, wood="r_wood"):
    """Bett entlang z, Kopfende hinten (z0 < z1)."""
    d = z1 - z0
    zc = (z0 + z1) * 0.5
    box(p, (x, 0.2, zc), (w, 0.24, d), wood, 0.03)
    box(p, (x, 0.4, zc), (w - 0.06, 0.2, d - 0.06), sheet, 0.07)
    box(p, (x, 0.47, zc + d * 0.14), (w - 0.02, 0.16, d * 0.7), blanket, 0.07)
    box(p, (x, 0.6, z0 + 0.03), (w + 0.04, 0.8, 0.06), wood, 0.03)
    n = 2 if w > 1.2 else 1
    for i in range(n):
        box(p, (x + (i - (n - 1) * 0.5) * w * 0.46, 0.56, z0 + 0.32), (w / n - 0.16, 0.15, 0.36), "r_white", 0.06, (0.2, 0, 0))
