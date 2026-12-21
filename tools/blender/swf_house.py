"""Bauteile für Gebäude und Einrichtung, aufbauend auf swf_lib.py (Koordinaten wie dort: Godot).

Alle Funktionen zeichnen in ein lib.Part. Gezeichnet wird meist in einem eigenen kleinen System
(z = 0 ist die Außenfläche der Wand, +z zeigt nach außen); put() setzt es an seinen Platz:

    h.put(p, h.at(1.2, 0.9, 4.2), h.window, 1.1, 1.2)

Sparsam gebaut, weil der Bausatz hundertfach gezeichnet wird: offene Flächen ohne unsichtbare
Rückseiten, einfache Fasen. Dafür die Teile mit p.build(SOFT) bauen: Bis zu diesem Winkel laufen
die Normalen weich über die Fasen, so wirken 45°-Fasen wie runde Kanten.
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

import swf_lib as lib
from swf_lib import MATS

SOFT = 50.0


# --- Platzieren -------------------------------------------------------------------------------

def at(x=0.0, y=0.0, z=0.0, yaw=0.0, pitch=0.0, roll=0.0):
    return Matrix.Translation(Vector((x, y, z))) @ lib._rot((pitch, yaw, roll))


def put(p, xf, fn, *args, **kw):
    """fn(teil, …) in einem eigenen System zeichnen und mit xf in p einsetzen."""
    s = lib.Part("tmp")
    fn(s, *args, **kw)
    bmesh.ops.transform(s.bm, matrix=xf, verts=s.bm.verts)
    _absorb(p, s.bm)
    return p


def _absorb(p, bm):
    me = bpy.data.meshes.new("tmp")
    bm.to_mesh(me)
    bm.free()
    p.bm.from_mesh(me)
    bpy.data.meshes.remove(me)


# --- Flächen ----------------------------------------------------------------------------------

AXES = {
    "x": lambda u, v, t: (t, v, u),     # Linie als (z, y), ausgezogen entlang x
    "y": lambda u, v, t: (u, t, v),     # Linie als (x, z), ausgezogen entlang y
    "z": lambda u, v, t: (u, v, t),     # Linie als (x, y), ausgezogen entlang z
}


def sheet(p, line, a, b, mat, along="x", out=(0, 0, 1)):
    """Offener Linienzug, von a bis b ausgezogen (Wellblech, Sockel, Dachziegel). out: grob außen."""
    place = AXES[along]
    bm = bmesh.new()
    lo = [bm.verts.new(place(u, v, a)) for u, v in line]
    hi = [bm.verts.new(place(u, v, b)) for u, v in line]
    faces = [bm.faces.new((lo[i], lo[i + 1], hi[i + 1], hi[i])) for i in range(len(line) - 1)]
    bm.normal_update()
    if sum(f.normal.dot(Vector(out)) * f.calc_area() for f in faces) < 0.0:
        bmesh.ops.reverse_faces(bm, faces=faces)
    return p.merge(bm, mat)


def poly(p, pts, z, mat, back=False):
    """Flache Fläche mit Blick nach +z (back: nach -z), Umriss als (x, y)."""
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new((x, y, z)) for x, y in pts])
    f.normal_update()
    if (f.normal.z < 0.0) != back:
        f.normal_flip()
    return p.merge(bm, mat)


def quad(p, x0, x1, y0, y1, z, mat):
    return poly(p, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], z, mat)


def facade(p, x0, x1, y0, y1, holes, mat, depth=0.12, reveal=None, z=0.0):
    """Wandfläche nach +z mit rechteckigen Öffnungen (x0, x1, y0, y1) und Laibungen nach innen."""
    xs = sorted({x0, x1, *[v for h in holes for v in h[:2]]})
    ys = sorted({y0, y1, *[v for h in holes for v in h[2:]]})
    bm = bmesh.new()
    grid = {(x, y): bm.verts.new((x, y, z)) for x in xs for y in ys}
    for xa, xb in zip(xs, xs[1:]):
        for ya, yb in zip(ys, ys[1:]):
            cx, cy = (xa + xb) * 0.5, (ya + yb) * 0.5
            if any(h[0] < cx < h[1] and h[2] < cy < h[3] for h in holes):
                continue
            bm.faces.new((grid[xa, ya], grid[xb, ya], grid[xb, yb], grid[xa, yb]))
    for v in [v for v in bm.verts if not v.link_faces]:
        bm.verts.remove(v)
    p.merge(bm, mat)
    if depth > 0.0:
        e = 0.002      # knapp hinter der Kante, damit Zargen in derselben Ebene davor liegen
        for ha, hb, hc, hd in holes:
            loop = [(ha - e, hc - e), (ha - e, hd + e), (hb + e, hd + e), (hb + e, hc - e)]
            if hc > y0 + 1e-4:
                loop.append(loop[0])     # Türen haben unten keine Laibung
            jamb(p, loop, z - depth, z, reveal or mat)
    return p


def jamb(p, loop, z0, z1, mat):
    """Innenseiten einer Öffnung von hinten (z0) nach vorn (z1), loop läuft links hoch, oben, rechts runter."""
    bm = bmesh.new()
    a = [bm.verts.new((x, y, z0)) for x, y in loop]
    b = [bm.verts.new((x, y, z1)) for x, y in loop]
    for i in range(len(loop) - 1):
        bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    return p.merge(bm, mat)


def groove_line(x0, x1, pitch=0.25, z=0.016, deep=0.009, w=0.012):
    """Senkrechte Bretter mit V-Fugen in der Draufsicht (x, z), für sheet(…, "y")."""
    n = max(1, round((x1 - x0) / pitch))
    line = [(x0, z)]
    for i in range(1, n):
        x = x0 + (x1 - x0) * i / n
        line += [(x - w, z), (x, z - deep), (x + w, z)]
    return line + [(x1, z)]


def rib_line(x0, x1, pitch=0.5, depth=0.06):
    """Trapezblech in der Draufsicht (x, z), beginnt und endet in der Sicke: Module stoßen nahtlos an."""
    n = round((x1 - x0) / pitch)
    w = (x1 - x0) / n
    line = [(x0, 0.0)]
    for i in range(n):
        x = x0 + w * i
        line += [(x + w * 0.28, 0.0), (x + w * 0.36, depth), (x + w * 0.64, depth), (x + w * 0.72, 0.0)]
    return line + [(x1, 0.0)]


# --- Leisten und Rahmen ------------------------------------------------------------------------

def frame(p, x0, x1, y0, y1, profile, mat, bottom=True):
    """Profil [(Abstand nach außen, z), …] mit Gehrung um ein Rechteck führen; ohne bottom als
    Türrahmen mit offenen Enden am Boden."""
    bm = bmesh.new()
    rings = []
    for u, z in profile:
        low = y0 - u if bottom else y0
        pts = [(x0 - u, low), (x0 - u, y1 + u), (x1 + u, y1 + u), (x1 + u, low)]
        rings.append([bm.verts.new((x, y, z)) for x, y in pts])
    n = 4 if bottom else 3
    faces = []
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            j = (k + 1) % 4
            faces.append(bm.faces.new((a[k], a[j], b[j], b[k])))
    bm.normal_update()
    if sum(f.normal.z * f.calc_area() for f in faces) < 0.0:
        bmesh.ops.reverse_faces(bm, faces=faces)
    return p.merge(bm, mat)


def casing(t=0.09, z=0.045, c=0.014, back=-0.03):
    """Profil einer gefasten Zarge: Breite t, steht z vor der Wand."""
    return [(0.0, back), (0.0, z - c), (c, z), (t - c, z), (t, z - c), (t, -0.01)]


def soft(p, c, s, mat, r=0.014, rot=(0, 0, 0), seg=1):
    """Quader mit einfacher Fase (44 Dreiecke), weich durch p.build(SOFT)."""
    return p.box(c, s, mat, r, rot, seg)


def plain(p, c, s, mat, sides="xXyYzZ"):
    """Quader ohne Fase; sides wählt die Seiten (kleine Achse = negative Seite)."""
    x, y, z = c
    hx, hy, hz = s[0] * 0.5, s[1] * 0.5, s[2] * 0.5
    bm = bmesh.new()
    v = {(i, j, k): bm.verts.new((x + i * hx, y + j * hy, z + k * hz)) for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)}
    quads = {
        "x": ((-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)), "X": ((1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)),
        "y": ((-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)), "Y": ((-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)),
        "z": ((-1, -1, -1), (-1, 1, -1), (1, 1, -1), (1, -1, -1)), "Z": ((-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)),
    }
    for k in sides:
        bm.faces.new([v[c] for c in quads[k]])
    for u in [u for u in bm.verts if not u.link_faces]:
        bm.verts.remove(u)
    return p.merge(bm, mat)


def turned(p, profile, mat, c=(0, 0, 0), seg=16, axis="y"):
    """Drehkörper um die y-Achse (oder x, z); profile: [(Radius, Höhe)], außen liegt rechts vom Weg,
    also außen hoch und oben zur Mitte. Offene Enden bleiben offen."""
    turn = {"y": Matrix.Identity(4), "x": Matrix.Rotation(-math.pi * 0.5, 4, "Z"), "z": Matrix.Rotation(math.pi * 0.5, 4, "X")}[axis]
    bm = bmesh.new()
    rings = []
    for r, y in profile:
        n = seg if r > 1e-5 else 1
        rings.append([bm.verts.new((r * math.cos(k * math.tau / seg), y, r * math.sin(k * math.tau / seg))) for k in range(n)])
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            if len(a) == 1:
                bm.faces.new((a[0], b[k], b[j]))
            elif len(b) == 1:
                bm.faces.new((a[k], b[0], a[j]))
            else:
                bm.faces.new((a[k], b[k], b[j], a[j]))
    return p.merge(bm, mat, Matrix.Translation(Vector(c)) @ turn)


def plate(p, outline, w0, w1, mat, r=0.0, plane="xy", bevel=0.0, seg=3):
    """Flacher Körper aus einem Umriss: „xy“ ausgezogen entlang z, „xz“ entlang y, „zy“ entlang x."""
    pts = lib.rounded(outline, r, seg) if r > 0.0 else outline
    u, v, w = {"xy": (lib.X, lib.Y, lib.Z), "xz": (lib.X, lib.Z, lib.Y), "zy": (lib.Z, lib.Y, lib.X)}[plane]
    bm = lib.prism(pts, u, v, w, w0, w1)
    if bevel > 0.0:
        axis = Vector(w)
        rim = [e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co).normalized().dot(axis)) < 0.01]
        bmesh.ops.bevel(bm, geom=rim, offset=bevel, segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
    return p.merge(bm, mat)


def disc(n, r, cx=0.0, cy=0.0, a0=0.0, a1=math.tau):
    """Kreis oder Bogen als Punktliste."""
    full = abs(a1 - a0 - math.tau) < 1e-6
    k = n if full else n - 1
    return [(cx + r * math.cos(a0 + (a1 - a0) * i / k), cy + r * math.sin(a0 + (a1 - a0) * i / k)) for i in range(n)]


def rect(x0, x1, y0, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


# --- Fenster und Türen --------------------------------------------------------------------------

def window(p, w, h, glass="window", trim="trim", cols=2, rows=2, curtain=None, sill=True, deep=0.11, t=0.09):
    """Fenster mit Zarge, Flügelrahmen, Sprossen und Fensterbank; Mitte unten der Öffnung = Ursprung."""
    hw = w * 0.5
    frame(p, -hw, hw, 0.0, h, casing(t), trim)
    s = 0.055
    frame(p, -hw, hw, 0.0, h, [(0.0, -deep + 0.045), (-s, -deep + 0.045), (-s - 0.008, -deep)], trim)
    quad(p, -hw + s, hw - s, s, h - s, -deep, glass)
    if curtain:
        for m in (-1, 1):
            q = [(m * (hw - s), h - s), (m * 0.06, h - s), (m * hw * 0.34, h * 0.72), (m * hw * 0.66, h * 0.42),
                 (m * hw * 0.62, s), (m * (hw - s), s)]
            poly(p, q, -deep + 0.012, curtain)
    for i in range(1, cols):
        x = -hw + w * i / cols
        plain(p, (x, h * 0.5, -deep + 0.02), (0.04, h - s * 2, 0.036), trim, "xXZ")
    for i in range(1, rows):
        y = h * i / rows if rows != 2 else h * 0.64
        plain(p, (0.0, y, -deep + 0.018), (w - s * 2, 0.036, 0.032), trim, "yYZ")
    if sill:
        soft(p, (0.0, -0.045, 0.06), (w + t * 2 + 0.1, 0.075, 0.18), trim, 0.02)


def shutters(p, w, h, mat, gap=0.1, sw=None):
    """Zwei offene Klappläden neben der Öffnung, je zwei glatte Füllungen (feine Lamellen flimmern
    auf die Entfernung)."""
    sw = sw or w * 0.42
    for m in (-1, 1):
        x = m * (w * 0.5 + gap + sw * 0.5)
        soft(p, (x, h * 0.5, 0.025), (sw, h + 0.04, 0.05), mat, 0.012)
        for y0, y1 in ((0.07, h * 0.46), (h * 0.54, h - 0.07)):
            plate(p, rect(x - sw * 0.5 + 0.07, x + sw * 0.5 - 0.07, y0, y1), 0.045, 0.068, mat, bevel=0.018)


def flower_box(p, w, wood="wood", leaf="grass", blooms=("spring", "damper")):
    """Blumenkasten unter einem Fenster."""
    soft(p, (0.0, -0.17, 0.15), (w, 0.17, 0.2), wood, 0.02)
    n = max(4, int(w / 0.17))
    for i in range(n):
        x = -w * 0.5 + w * (i + 0.5) / n
        puff(p, (x, -0.06 + 0.02 * (i % 2), 0.14 + 0.03 * ((i * 2) % 3 - 1)), 0.085, leaf)
        puff(p, (x + 0.02, 0.03 + 0.02 * ((i + 1) % 2), 0.17), 0.04, blooms[i % len(blooms)], 1)


def puff(p, c, r, mat, subdiv=1, squash=0.85):
    """Kleiner Busch oder Blüte."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=r)
    return p.merge(bm, mat, Matrix.Translation(Vector(c)) @ Matrix.Diagonal(Vector((1.0, squash, 1.0, 1.0))))


def panel_door(p, w, h, mat, trim="trim", glass="window", knob="steel", panels=2, light=True, deep=0.09, t=0.1):
    """Haustür in der Laibung: Zarge, Blatt mit Kassetten, Lichtausschnitt und Griff."""
    hw = w * 0.5
    frame(p, -hw, hw, 0.0, h, casing(t), trim, bottom=False)
    z = -deep
    holes = []
    top = h - 0.14
    if light:
        holes.append((-hw + 0.17, hw - 0.17, h * 0.60, top))
        top = h * 0.60 - 0.13
    gap = 0.1
    ph = (top - 0.16 - gap * (panels - 1)) / panels
    for i in range(panels):
        y = 0.16 + i * (ph + gap)
        holes.append((-hw + 0.17, hw - 0.17, y, y + ph))
    facade(p, -hw, hw, 0.0, h, holes, mat, depth=0.0, z=z)
    for i, q in enumerate(holes):
        frame(p, q[0], q[1], q[2], q[3], [(0.0, z), (-0.03, z - 0.025), (-0.045, z - 0.025), (-0.06, z - 0.008)] if i or not light
              else [(0.035, z), (0.03, z + 0.018), (0.0, z + 0.018), (0.0, z - 0.02)], mat if i or not light else trim)
        if i or not light:
            quad(p, q[0] + 0.06, q[1] - 0.06, q[2] + 0.06, q[3] - 0.06, z - 0.008, mat)
        else:
            quad(p, *q, z - 0.02, glass)
            plain(p, ((q[0] + q[1]) * 0.5, (q[2] + q[3]) * 0.5, z - 0.008), (0.03, q[3] - q[2], 0.03), trim, "xXZ")
    p.cyl((hw - 0.085, 1.02, z + 0.012), 0.032, 0.024, knob, "z", seg=12, r=0.006)
    p.rod((hw - 0.085, 1.02, z + 0.02), (hw - 0.085, 1.02, z + 0.065), 0.012, knob, seg=8, r=0.0)
    soft(p, (hw - 0.135, 1.02, z + 0.07), (0.13, 0.026, 0.024), knob, 0.009)


def wall_lamp(p, metal="ink", glow="light", s=1.0):
    """Außenleuchte: Wandplatte, Bogen, Schirm und Glaskugel."""
    p.cyl((0, 0, 0.012), 0.055 * s, 0.024, metal, "z", seg=12, r=0.006)
    p.tube([(0, 0, 0.02), (0, 0.05 * s, 0.09 * s), (0, 0.05 * s, 0.17 * s), (0, 0.0, 0.2 * s)], 0.012 * s, metal, seg=6)
    turned(p, [(0.0, 0.045 * s), (0.03 * s, 0.04 * s), (0.11 * s, -0.03 * s), (0.112 * s, -0.04 * s), (0.1 * s, -0.04 * s), (0.0, -0.02 * s)],
           metal, (0, -0.02 * s, 0.2 * s), seg=16)
    turned(p, [(0.0, -0.07 * s), (0.035 * s, -0.06 * s), (0.05 * s, -0.025 * s), (0.04 * s, 0.01 * s), (0.0, 0.015 * s)], glow,
           (0, -0.045 * s, 0.2 * s), seg=12)


# --- Dach ------------------------------------------------------------------------------------------

def courses(length, n, lip=0.034):
    """Ziegelreihen entlang der Dachneigung: [(s, Höhe über der Dachfläche)] von der Traufe (s = 0)
    zum First. Weich gewölbt statt mit harter Kante: Kanten unter Pixelgröße würden flimmern."""
    out = []
    for i in range(n):
        out += [(length * (i + t) / n, lip * q) for t, q in ((0.0, 0.0), (0.09, 0.72), (0.26, 1.0))]
    out.append((length, 0.0))
    return out


def tiled_slope(p, eave, ridge, a, b, n, mat, under, along="x", thick=0.16, lip=0.034):
    """Geneigte Dachfläche mit Ziegelreihen und Untersicht (under); eave und ridge als (u, y) der
    Unterkante, along = Firstrichtung. Die unterste Reihe ragt erst über dem Traufbrett vor."""
    e, r = Vector(eave), Vector(ridge)
    d = r - e
    length = d.length
    d.normalize()
    up = Vector((-d.y, d.x)) if d.x > 0 else Vector((d.y, -d.x))
    top = [tuple(e + d * s + up * (thick + q)) for s, q in courses(length, n, lip)]
    line = [tuple(e), (e.x, e.y + thick * 0.66), *top]
    sheet(p, line, a, b, mat, along, (0, 1, 0))
    sheet(p, [tuple(e), tuple(r)], a, b, under, along, (0, -1, 0))
    return line


def gutter(p, a, b, u, y, mat, along="x", side=1.0, r=0.075, caps=True):
    """Halbrunde Regenrinne von a bis b, offen nach oben, mit Wulst außen und (caps) Endkappen."""
    arc = [(u + side * (r + r * math.cos(k * math.pi / 6)), y - r * math.sin(k * math.pi / 6)) for k in range(7)]
    inner = [(u + side * (r + (r - 0.012) * math.cos(k * math.pi / 6)), y - (r - 0.012) * math.sin(k * math.pi / 6)) for k in range(7)]
    sheet(p, arc, a, b, mat, along, (0, -1, 0))
    sheet(p, inner, a, b, mat, along, (0, 1, 0))
    place = AXES[along]
    for t in (a, b) if caps else ():
        bm = bmesh.new()
        f = bm.faces.new([bm.verts.new(place(q[0], q[1], t)) for q in arc])
        f.normal_update()
        want = Vector(place(0, 0, 1.0 if t > (a + b) * 0.5 else -1.0))
        if f.normal.dot(want) < 0.0:
            f.normal_flip()
        p.merge(bm, mat)
    # Wulst als offenes Rohr, damit an Modulstößen keine Stirnflächen stehen
    lip = u + side * r * 2.0
    bm = bmesh.new()
    ring = [(0.013 * math.cos(k * math.pi / 3), 0.013 * math.sin(k * math.pi / 3)) for k in range(6)]
    rows = [[bm.verts.new(place(lip + c, y + d, t)) for c, d in ring] for t in (a, b)]
    for k in range(6):
        j = (k + 1) % 6
        f = bm.faces.new((rows[0][k], rows[0][j], rows[1][j], rows[1][k]))
        f.normal_update()
        if f.normal.dot(Vector(place(ring[k][0] + ring[j][0], ring[k][1] + ring[j][1], 0.0))) < 0.0:
            f.normal_flip()
    p.merge(bm, mat)


def downpipe(p, top, wall, foot, mat, r=0.04, clamps=2):
    """Fallrohr: von der Rinne (top) schräg zur Wand, dann hinunter bis kurz über den Boden, mit Auslauf."""
    t, w = Vector(top), Vector(wall)
    out = Vector((t.x - w.x, 0.0, t.z - w.z)).normalized()
    pts = [t, t + Vector((0, -0.1, 0)), w + Vector((0, 0.06, 0)), w + Vector((0, -0.08, 0)),
           Vector((w.x, foot + 0.14, w.z)), Vector((w.x, foot + 0.05, w.z)) + out * 0.04, Vector((w.x, foot + 0.02, w.z)) + out * 0.16]
    p.tube(pts, r, mat, seg=8)
    for i in range(clamps):
        y = foot + 0.5 + (w.y - foot - 0.8) * i / max(1, clamps - 1)
        p.cyl((w.x, y, w.z), r * 1.28, 0.05, mat, "y", seg=8, r=0.0)


# --- Schrift ------------------------------------------------------------------------------------------

def letters(p, text, size, depth, mat, xf=None, bold=0.012, bevel=0.008, font="Fredoka.ttf", res=2):
    """Erhabene Schrift (nur feste Eigennamen; übersetzbare Texte sind Label3D im Spiel)."""
    cu = bpy.data.curves.new("schrift", "FONT")
    cu.body = text
    cu.font = bpy.data.fonts.load(os.path.join(lib.ROOT, "assets", "fonts", font), check_existing=True)
    cu.size, cu.extrude, cu.offset = size, depth * 0.5 - bevel, bold
    cu.bevel_depth, cu.bevel_resolution = bevel, 0
    cu.resolution_u = res
    cu.align_x, cu.align_y = "CENTER", "CENTER"
    ob = bpy.data.objects.new("schrift", cu)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
    # Rückseite liegt an der Wand an und fällt weg
    back = [f for f in bm.faces if f.normal.z < -0.9]
    bmesh.ops.delete(bm, geom=back, context="FACES")
    bpy.data.objects.remove(ob)
    bpy.data.curves.remove(cu)
    bpy.data.meshes.remove(me)
    return p.merge(bm, mat, xf)
