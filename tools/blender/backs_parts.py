"""Bausteine für build_backs.py: Tafeln, Bleche, Kartons und Kleinkram der Hinterhöfe.

Gebaut wird aus der Sicht des Betrachters: x rechts, y oben, z von der Wand weg; die Wand liegt bei z = 0,
der Boden bei y = 0. seen() dreht das fertige Modell so, dass vorn im Spiel -Z ist.
"""

import math
from contextlib import contextmanager

import bmesh
import bpy
from mathutils import Matrix, Vector

import swf_house as h
import swf_lib as lib
import yard_parts as yard
from tech_parts import Model, circle, rect

SOFT = 50.0
LIFT = 0.005                  # Aufgemaltes liegt so weit vor seinem Grund, sonst flimmert es von fern


@contextmanager
def seen(name, angle=SOFT):
    """Ein Modell aus der Sicht des Betrachters bauen."""
    p = Model(name)
    with p.on("-z", (0, 0, 0)) as q:
        yield q
    p.build(angle)


def at(x=0.0, y=0.0, z=0.0, turn=0.0, lean=0.0, roll=0.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Y") @ Matrix.Rotation(lean, 4, "X") @ Matrix.Rotation(roll, 4, "Z")


def soft(q, c, s, mat, r=0.012, rot=(0, 0, 0)):
    """Quader mit einfacher Fase (44 Dreiecke)."""
    return q.box(c, s, mat, r, rot, 1)


def plain(q, c, s, mat, sides="xXyYzZ"):
    return h.plain(q, c, s, mat, sides)


def flat(q, pts, z, mat):
    """Flache Form mit Blick zum Betrachter."""
    return h.poly(q, pts, z, mat)


def panel(q, x, y, w, hh, face, edge="white", back=-0.004, r=0.03):
    """Blechtafel: Rand, 6 mm davor die Fläche, vier Schrauben. Die Schrift sitzt bei z = back + 0.034."""
    q.plate(rect(x, y, w, hh), edge, back, back + 0.022, r, 2)
    q.plate(rect(x, y, w - 0.05, hh - 0.05), face, back + 0.016, back + 0.028, max(0.0, r - 0.012), 2)
    for sx in (-1, 1):
        for sy in (-1, 1):
            q.cyl((x + sx * (w * 0.5 - 0.055), y + sy * (hh * 0.5 - 0.055), back + 0.030), 0.011, 0.012, "steel", "z", seg=6, r=0.0)


def arrow(x, y, s, turn=0.0):
    """Umriss eines Pfeils, s lang; turn = 0 zeigt nach oben."""
    pts = [(-0.13, -0.5), (0.13, -0.5), (0.13, 0.04), (0.36, 0.04), (0.0, 0.5), (-0.36, 0.04), (-0.13, 0.04)]
    c, si = math.cos(turn), math.sin(turn)
    return [(x + (a * c - b * si) * s, y + (a * si + b * c) * s) for a, b in pts]


def corrugated(q, x0, x1, length, mat, under, pitch=0.24, deep=0.035):
    """Wellblech in der x-y-Ebene, von y = 0 bis -length, von beiden Seiten zu sehen."""
    line = h.rib_line(x0, x1, pitch, deep)
    h.sheet(q, line, -length, 0.0, mat, "y", (0, 0, 1))
    h.sheet(q, [(x, z - 0.008) for x, z in line], -length, 0.0, under, "y", (0, 0, -1))


def lean_to(q, x0, x1, top, drop, depth, mat, under, pitch=0.24):
    """Pultdach aus Wellblech: von der Wand auf Höhe top nach vorn um drop fallend."""
    a = -math.atan2(depth, drop)
    with q.placed(Matrix.Translation((0, top, 0)) @ Matrix.Rotation(a, 4, "X")) as s:
        corrugated(s, x0, x1, math.hypot(depth, drop), mat, under, pitch)


def gpu_print(q, x, y, s, z, ink="ink", back="card"):
    """Grafikkarte als Aufdruck: Karte, zwei Lüfter, Blech."""
    flat(q, rect(x, y, s * 1.5, s * 0.72), z, ink)
    for d in (-0.36, 0.36):
        flat(q, circle(x + d * s, y, s * 0.26, 10), z + LIFT, back)
        flat(q, circle(x + d * s, y, s * 0.09, 6), z + LIFT * 2, ink)
    flat(q, rect(x - s * 0.84, y - s * 0.08, s * 0.08, s * 1.0), z, ink)


def carton(q, w, hh, d, mat="card", tape="tape", mark=None, stripe=None, r=0.008):
    """Karton, Boden bei y = 0, Mitte bei z = 0. mark druckt eine Grafikkarte auf die Vorderseite."""
    soft(q, (0, hh * 0.5, 0), (w, hh, d), mat, r)
    plain(q, (0, hh * 0.5, 0), (min(0.06, w * 0.16), hh + 2 * LIFT, d + 2 * LIFT), tape, "yYzZxX")
    if stripe:
        for side in (-1, 1):
            flat(q, rect(side * w * 0.31, hh * 0.16, w * 0.34, hh * 0.14), d * 0.5 + LIFT, stripe)
    if mark:
        gpu_print(q, w * 0.29, hh * 0.58, min(hh * 0.62, w * 0.22), d * 0.5 + LIFT, mark, mat)


def ticket(q, x, y, z, turn, lean, mat, w=0.13, d=0.07, roll=0.0):
    """Loser Schein, leicht gewölbt gedacht: eine dünne Platte."""
    with q.placed(at(x, y, z, turn, lean, roll)) as s:
        plain(s, (0, 0.002, 0), (w, 0.004, d), mat)
        flat_top(s, 0, 0, w * 0.55, d * 0.16, 0.0085, "ink")


def flat_top(q, x, z, w, d, y, mat):
    """Kleines Rechteck, liegend, von oben zu sehen."""
    return plain(q, (x, y - 0.001, z), (w, 0.002, d), mat, "Y")


def loop(q, pts, r, mat, sides=4):
    """Geschlossener Drahtzug."""
    return yard.wires(q, list(zip(pts, pts[1:] + pts[:1])), r, mat, sides)


def rail(q, pts, r, mat, sides=6, sub=4):
    """Rohr oder Kabel weich durch die Punkte."""
    return q.tube(yard.curve(pts, sub), r, mat, seg=sides)


def drape(q, w, d, top, hem, mat, waves=9, sway=0.035, n=40, seed=0.0):
    """Plane über einem Stapel: oben leicht gewölbt, die Kanten rund, unten wellig."""
    def ring(grow, y, amp, lift=0.0):
        out = []
        for k in range(n):
            a = math.tau * k / n
            # Superellipse: Rechteck mit runden Ecken
            c, s = math.cos(a), math.sin(a)
            e = 0.28
            x = math.copysign(abs(c) ** e, c) * (w * 0.5 + grow)
            z = math.copysign(abs(s) ** e, s) * (d * 0.5 + grow)
            wave = amp * math.sin(a * waves + seed) + amp * 0.5 * math.sin(a * (waves * 2 + 1) + seed * 2.0)
            u = Vector((c, 0, s))
            out.append(Vector((x, y + lift * math.sin(a * 3 + seed) + amp * 0.9 * math.cos(a * 5 + seed), z)) + u * wave)
        return out
    mid = (top + hem) * 0.5
    rings = [ring(-min(w, d) * 0.30, top + 0.030, 0.0, 0.012), ring(-0.05, top + 0.014, 0.0, 0.004), ring(0.004, top - 0.02, 0.0),
             ring(0.022, top - 0.10, sway * 0.3), ring(0.034, mid, sway * 0.7), ring(0.055, hem, sway)]
    bm = bmesh.new()
    vs = [[bm.verts.new(v) for v in r] for r in rings]
    bm.faces.new(vs[0])
    for a, b in zip(vs, vs[1:]):
        for k in range(n):
            j = (k + 1) % n
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.faces[:][0].normal.y < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return q.merge(bm, mat)


def strap(q, w, d, top, bottom, x, mat, gap=0.05, wide=0.05):
    """Spanngurt über den Stapel, quer zur Breite."""
    a, b = d * 0.5 + gap, top + 0.045
    path = [(x, bottom, a), (x, b - 0.10, a - 0.012), (x, b - 0.02, a - 0.06), (x, b, a - 0.16), (x, b + 0.01, 0), (x, b, -a + 0.16),
            (x, b - 0.02, -a + 0.06), (x, b - 0.10, -a + 0.012), (x, bottom, -a)]
    lib.ribbon(q, path, wide, 0.008, mat)
    soft(q, (x, top - 0.34, a + 0.004), (wide * 1.5, 0.11, 0.035), "steel", 0.008)


def measure(text, size, font="Fredoka.ttf"):
    """Kante links und rechts der Schrift, linksbündig gesetzt."""
    cu = bpy.data.curves.new("mass", "FONT")
    cu.body, cu.size = text, size
    cu.font = bpy.data.fonts.load(lib.os.path.join(lib.ROOT, "assets", "fonts", font), check_existing=True)
    ob = bpy.data.objects.new("mass", cu)
    lib.STAGE.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    xs = [v.co.x for v in me.vertices]
    out = (min(xs), max(xs))
    bpy.data.objects.remove(ob)
    bpy.data.curves.remove(cu)
    bpy.data.meshes.remove(me)
    return out


def spell(text, size):
    """Mitte jedes Buchstabens, das Wort um x = 0: [(Zeichen, x)]."""
    lo, hi = measure(text, size)
    out = []
    for i, ch in enumerate(text):
        if ch == " ":
            continue
        a, b = measure(ch, size)
        right = measure(text[:i + 1], size)[1]
        out.append((ch, right - (b - a) * 0.5 - (lo + hi) * 0.5))
    return out


def bulkhead(q, s=1.0):
    """Ovale Kellerleuchte mit Gitter, Mitte bei (0, 0), Rücken an der Wand."""
    q.plate(circle(0, 0, 0.13 * s, 14), "dark", 0.0, 0.035 * s, 0.0)
    h.turned(q, [(0.105 * s, 0.03 * s), (0.10 * s, 0.075 * s), (0.06 * s, 0.105 * s), (0.0, 0.112 * s)], "light", seg=14, axis="z")
    for k in range(2):
        a = math.pi * 0.5 * k + math.pi * 0.25
        c, si = math.cos(a), math.sin(a)
        q.tube([Vector((c * u, si * u, w)) * s for u, w in ((-0.125, 0.03), (-0.112, 0.09), (-0.06, 0.122), (0.06, 0.122), (0.112, 0.09), (0.125, 0.03))],
               0.007 * s, "dark", seg=4)
