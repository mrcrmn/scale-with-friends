"""Bausteine für Boote: Rümpfe aus Spanten, Reling, Außenborder, Schrauben, Beschläge, Lampen, Leinen.

Koordinaten wie überall: Y oben, −Z voraus, Meter. y = 0 ist die Wasserlinie, der Ursprung liegt mittschiffs.
Benutzt von build_boats.py (fahrbare Boote), build_boat_fleet.py (Bootsverkehr) und build_docks.py (Stege).
"""

import math
import os
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib  # noqa: E402
import tech_parts as tech  # noqa: E402
from outdoor_shapes import bow, limb, move, ring_arc, spline, text_mesh  # noqa: E402
from swf_lib import X, Y, Z  # noqa: E402
from tech_parts import Model, circle, rect  # noqa: E402

WATERLINE = 0.05                 # bis hier reicht der dunkle Unterwasseranstrich


def curve(keys, n):
    """Weiche Kurve (Catmull-Rom) durch Zahlenreihen: n + 1 Werte, gleichmäßig über den ersten Wert (z) verteilt."""
    keys = [tuple(map(float, k)) for k in keys]
    out = []
    a, b = keys[0][0], keys[-1][0]
    for i in range(n + 1):
        z = a + (b - a) * i / n
        j = 0
        while j < len(keys) - 2 and (z - keys[j + 1][0]) * (1 if b > a else -1) > 0:
            j += 1
        p1, p2 = keys[j], keys[j + 1]
        p0 = keys[j - 1] if j > 0 else tuple(2 * u - v for u, v in zip(p1, p2))
        p3 = keys[j + 2] if j + 2 < len(keys) else tuple(2 * u - v for u, v in zip(p2, p1))
        t = (z - p1[0]) / (p2[0] - p1[0])
        m = []
        for q0, q1, q2, q3 in zip(p0, p1, p2, p3):
            m.append(0.5 * (2 * q1 + (q2 - q0) * t + (2 * q0 - 5 * q1 + 4 * q2 - q3) * t * t + (3 * q1 - q0 - 3 * q2 + q3) * t ** 3))
        m[0] = z
        out.append(tuple(m))
    return out


def side_x(st, y):
    """Halbe Breite der Bordwand auf der Höhe y (Spant st)."""
    z, deck, chine, keel, chine_y, sheer = st
    if y <= chine_y:
        return chine * max(0.0, (y - keel) / max(chine_y - keel, 1e-4))
    t = min((y - chine_y) / max(sheer - chine_y, 1e-4), 1.0)
    return chine + (deck - chine) * (1.0 - (1.0 - t) ** 1.35)


def hull(p, stations, paint="boat_hull", stripe="boat_stripe", bottom="boat_anti", band=0.11, wl=WATERLINE, floor=None,
         thick=0.05, liner="boat_liner", deck="boat_deck", cap="boat_teak", cap_r=0.032, until=None, n=26):
    """Rumpf aus Spanten (z, halbe Breite am Deck, an der Kimm, Kielhöhe, Kimmhöhe, Oberkante), vom Heck zum Bug.
    Unterwasserschiff, Bordwand und Streifen sind eigene Farben. floor: Höhe des Bodens innen (None = zu, mit Deck
    knapp unter der Oberkante). until: der offene Teil reicht vom Heck bis zu diesem z."""
    rows = curve(stations, n)
    bm = bmesh.new()
    mats = [lib.MATS.index(m) for m in (stripe, paint, bottom)]

    def ring(st):
        z, dk, ch, kl, cy, sh = st
        w = min(max(wl, cy + 0.004), sh - band - 0.02)
        ys = [sh, sh - band, (sh - band + w) * 0.5, w, cy]
        pts = [(-side_x(st, y), y) for y in ys] + [(-ch * 0.5, kl + (cy - kl) * 0.46), (0.0, kl)]
        pts += [(-x, y) for x, y in pts[-2::-1]]
        return [bm.verts.new((x, y, z)) for x, y in pts]

    vs = [ring(st) for st in rows]
    kinds = [0, 1, 1, 2, 2, 2]
    kinds = kinds + kinds[::-1]
    for a, b in zip(vs, vs[1:]):
        for k in range(12):
            f = bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
            f.material_index = mats[kinds[k]]
    for k in range(3):                                                         # Spiegel am Heck, Farben laufen durch
        a = vs[0]
        for u, v, w, x in ((a[k], a[k + 1], a[11 - k], a[12 - k]),):
            f = bm.faces.new((u, v, w, x))
            f.material_index = mats[kinds[k]]
    f = bm.faces.new([vs[0][k] for k in range(3, 10)])
    f.material_index = mats[2]
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm)
    if floor is None:
        inner = [[(-max(st[1] - 0.004, 0.001), st[5] - 0.012, st[0]), (0, st[5] - 0.012 + 0.03 * min(1.0, st[1]), st[0]), (max(st[1] - 0.004, 0.001), st[5] - 0.012, st[0])] for st in rows]
        strip(p, inner, deck)
    else:
        well = [st for st in rows if until is None or st[0] >= until]
        walls, base = [], []
        for st in well:
            z = st[0] - (thick if st is rows[0] else 0.0)
            top, low = max(st[1] - thick, 0.004), max(side_x(st, max(floor, st[4])) - thick, 0.003)
            fl = max(floor, st[3] + 0.06)
            walls.append(((-top, st[5], z), (-low, fl, z), (low, fl, z), (top, st[5], z)))
        strip(p, [(w[0], w[1]) for w in walls], liner, up=1)
        strip(p, [(w[2], w[3]) for w in walls], liner, up=1)
        strip(p, [(w[1], w[2]) for w in walls], deck)
        for w, sg in ((walls[0], -1), (walls[-1], 1)):                          # Innenseite von Heck und Schott
            face(p, w, liner, (0, 0, sg))
        top = [st for st in rows if until is not None and st[0] <= until + 1e-6]
        if top:                                                                 # Vordeck
            last = well[-1]
            rows2 = [last] + [t for t in top if t[0] < last[0]]
            strip(p, [((-max(t[1] - 0.004, 0.001), t[5] - 0.012, t[0]), (0, t[5] - 0.012 + 0.05 * min(1.0, t[1]), t[0]), (max(t[1] - 0.004, 0.001), t[5] - 0.012, t[0])) for t in rows2], deck)
    if cap:
        for sg in (-1, 1):
            p.tube([(sg * max(st[1] - thick * 0.35, 0.0), st[5] + 0.002, st[0]) for st in rows], cap_r, cap, 7, 1.0)
        st = rows[0]
        p.tube([(-(st[1] - thick * 0.35), st[5] + 0.002, st[0] - 0.01), (st[1] - thick * 0.35, st[5] + 0.002, st[0] - 0.01)], cap_r, cap, 7)
    return rows


def strip(p, rows, mat, up=1):
    """Offenes Band aus Punktreihen; die Normalen zeigen nach oben (oder innen)."""
    bm = bmesh.new()
    vs = [[bm.verts.new(Vector(q)) for q in r] for r in rows]
    for a, b in zip(vs, vs[1:]):
        for k in range(len(a) - 1):
            try:
                bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
            except ValueError:
                pass
    bm.normal_update()
    center = sum((v.co for v in bm.verts), Vector()) / len(bm.verts) + Vector((0, 0.6, 0))
    turn = sum(f.normal.dot(center - f.calc_center_median()) for f in bm.faces)
    if turn < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return p.merge(bm, mat)


def face(p, pts, mat, normal):
    bm = bmesh.new()
    bm.faces.new([bm.verts.new(Vector(q)) for q in pts])
    bm.normal_update()
    if bm.faces[:][0].normal.dot(Vector(normal)) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return p.merge(bm, mat)


def lid(name, rows, y=None, inset=0.05, z0=None, z1=None):
    """Unsichtbarer Deckel über der Öffnung: Das Spiel zeichnet ihn vor dem Wasser, dadurch steht innen keins."""
    p = Model(name)
    use = [st for st in rows if (z0 is None or st[0] <= z0) and (z1 is None or st[0] >= z1)]
    strip(p, [((-max(st[1] - inset, 0.002), (y if y is not None else st[5]) - 0.02, st[0]), (max(st[1] - inset, 0.002), (y if y is not None else st[5]) - 0.02, st[0])) for st in use], "ink")
    return p.build(80)


# --- Beschläge ---------------------------------------------------------------------------------

def cleat(p, at, yaw=0.0, s=1.0, mat="boat_alu"):
    """Klampe."""
    with p.placed(move(at, yaw)) as q:
        q.box((0, 0.006 * s, 0), (0.045 * s, 0.012 * s, 0.13 * s), mat, 0.004, seg=1)
        for z in (-0.032, 0.032):
            q.cyl((0, 0.026 * s, z * s), 0.011 * s, 0.035 * s, mat, seg=8, r=0.0)
        q.tube([(0, 0.046 * s, -0.10 * s), (0, 0.050 * s, -0.05 * s), (0, 0.050 * s, 0.05 * s), (0, 0.046 * s, 0.10 * s)], 0.012 * s, mat, 7)
    return p


def coil(p, at, r=0.13, turns=4, mat="ind_rope", yaw=0.0, thick=0.013):
    """Aufgeschossene Leine, flach an Deck."""
    pts = []
    for k in range(turns * 14 + 1):
        a = math.tau * k / 14.0
        rr = r * (0.52 + 0.48 * k / (turns * 14.0))
        pts.append((math.cos(a) * rr, thick + 0.006 * math.sin(a * 0.37 + k), math.sin(a) * rr))
    pts += [(r * 1.25, thick, r * 0.4), (r * 1.7, thick, r * 0.1)]
    with p.placed(move(at, yaw)) as q:
        q.tube(pts, thick, mat, 6)
    return p


def fender(p, top, length=0.42, r=0.075, mat="boat_fender"):
    """Fender an seiner Leine; top ist der Knoten oben."""
    x, y, z = top
    p.rod((x, y, z), (x, y - 0.10, z), 0.007, "ind_rope", 6, 0.0)
    p.turned([(-length * 0.5, 0.0), (-length * 0.5 + 0.012, r * 0.42), (-length * 0.32, r), (length * 0.32, r), (length * 0.5 - 0.012, r * 0.42), (length * 0.5, 0.0)],
             mat, (x, y - 0.12 - length * 0.5, z), "y", 12)
    for s in (-1, 1):
        p.torus((x, y - 0.12 - length * 0.5 + s * length * 0.30, z), r * 0.99, 0.006, "boat_stripe", "y", 12, 5)
    return p


def tyre(p, at, yaw=0.0, r=0.24, mat="boat_rubber"):
    """Alter Reifen als Fender, hängt flach an der Bordwand (Außenseite nach +x)."""
    with p.placed(move(at, yaw)) as q:
        q.torus((0.05, 0, 0), r * 0.70, r * 0.31, mat, "x", 20, 9)
        for k in range(12):
            a = math.tau * k / 12
            q.box((0.05, math.cos(a) * r * 0.985, math.sin(a) * r * 0.985), (0.10, 0.02, 0.035), mat, 0.004, rot=(a, 0, 0), seg=1)
        q.tube([(0.05, r * 0.55, 0.0), (0.02, r * 1.2, 0.02), (-0.02, r * 1.7, 0.0)], 0.011, "ind_rope", 6)
    return p


def rail(p, pts, r=0.016, mat="boat_alu", posts=(), foot=0.0):
    """Reling: Rohr durch pts, Stützen an den genannten Stellen hinunter bis foot."""
    p.tube(spline([Vector(q) for q in pts], 3), r, mat, 8)
    for q in posts:
        x, y, z = q[:3]
        low = q[3] if len(q) > 3 else foot
        p.rod((x, low, z), (x, y, z), r * 0.9, mat, 8, 0.0)
        p.cyl((x, low + 0.006, z), r * 2.0, 0.012, mat, seg=10, r=0.0)
    return p


def propeller(name, r, blades=3, mat="boat_brass", hub=0.26, parent=None, origin=(0, 0, 0), pitch=0.55):
    """Schraube um die z-Achse, Schub nach −Z."""
    p = Model(name, origin=origin, parent=parent)
    with p.placed(Matrix.Translation(Vector(origin))) as w:
        for k in range(blades):
            with w.placed(Matrix.Rotation(math.tau * k / blades, 4, "Z")) as q:
                rows = []
                for i in range(7):
                    t = i / 6.0
                    y = r * (hub * 0.7 + (1.0 - hub * 0.7) * t)
                    chord = r * 0.52 * math.sin(math.pi * (0.20 + 0.74 * t)) ** 0.7
                    a = pitch * (1.25 - 0.75 * t)
                    rake = -0.10 * r * t
                    dx, dz = math.cos(a) * chord, math.sin(a) * chord
                    th = r * 0.028 * (1.2 - t)
                    sweep = r * 0.16 * t * t
                    rows.append([(-dx + sweep, y, -dz + rake), (sweep, y, rake + th), (dx + sweep, y, dz + rake), (sweep, y, rake - th)])
                q.loft(rows, mat)
        w.turned([(-r * 0.42, 0.0), (-r * 0.40, r * hub * 0.8), (r * 0.30, r * hub), (r * 0.42, r * hub * 0.55), (r * 0.46, 0.0)], mat, (0, 0, 0), "z", 14)
    return p.build(40)


def outboard(prefix, at, s=1.0, cowl="boat_cowl", trim="boat_stripe", leg=0.62, tiller=True, prop_r=0.115, name="GPT 25"):
    """Außenborder: Halterung (kippt um die x-Achse), Motor (schwenkt um y), Schraube. at: Kippachse am Spiegel."""
    ax, ay, az = at
    m = Model(prefix + "Mount", origin=at)
    with m.placed(Matrix.Translation(Vector(at))) as q:
        for sx in (-1, 1):
            q.box((sx * 0.075 * s, -0.05 * s, 0.0), (0.022 * s, 0.26 * s, 0.10 * s), "boat_alu", 0.008, seg=1)
            q.box((sx * 0.075 * s, 0.055 * s, -0.055 * s), (0.022 * s, 0.04 * s, 0.16 * s), "boat_alu", 0.006, seg=1)
            q.rod((sx * 0.075 * s, -0.01 * s, -0.12 * s), (sx * 0.075 * s, -0.01 * s, -0.05 * s), 0.010 * s, "steel", 8, 0.0)
            q.box((sx * 0.075 * s, -0.01 * s, -0.125 * s), (0.014 * s, 0.07 * s, 0.014 * s), "steel", 0.004, seg=1)
        q.cyl((0, 0, 0.03 * s), 0.026 * s, 0.20 * s, "steel", "x", seg=12)
        q.cyl((0, -0.04 * s, 0.09 * s), 0.038 * s, 0.28 * s, "boat_alu", "y", seg=14)
    m.build()
    o = (ax, ay, az + 0.09 * s)
    p = Model(prefix + "Motor", origin=o, parent=prefix + "Mount")
    with p.placed(Matrix.Translation(Vector(o)) @ Matrix.Scale(s, 4)) as q:
        # Haube: rund, nach hinten schräg, mit Streifen und Lufteinlass
        rows = []
        for y, w, f, b in ((0.10, 0.115, -0.135, 0.20), (0.13, 0.135, -0.155, 0.225), (0.24, 0.140, -0.160, 0.240), (0.34, 0.134, -0.145, 0.245),
                           (0.42, 0.112, -0.110, 0.225), (0.465, 0.070, -0.055, 0.175), (0.48, 0.02, 0.0, 0.10)):
            pts = []
            for k in range(20):
                a = math.tau * k / 20
                c, d = math.cos(a), math.sin(a)
                ex = 0.62
                x = math.copysign(abs(c) ** ex, c) * w
                z = (f + b) / 2 + math.copysign(abs(d) ** ex, d) * (b - f) / 2
                pts.append((x, y - 0.03 * (z + 0.1) * (y - 0.1) * 4.0, z))
            rows.append(pts)
        q.loft(rows, cowl)
        q.box((0, 0.105, 0.03), (0.262, 0.022, 0.375), "boat_rubber", 0.008, seg=1)
        q.box((0, 0.045, 0.03), (0.20, 0.11, 0.27), "boat_alu", 0.03, seg=2)
        for sx in (-1, 1):
            q.box((sx * 0.139, 0.245, 0.03), (0.008, 0.055, 0.30), trim, 0.003, seg=1)
            q.box((sx * 0.131, 0.345, 0.055), (0.012, 0.018, 0.20), "boat_needle", 0.003, seg=1)
            for k in range(4):
                q.box((sx * 0.108, 0.405, 0.12 + 0.028 * k), (0.03, 0.022, 0.012), "ink", 0.002, rot=(0, 0, sx * -0.5), seg=1)
        q.box((0, 0.395, -0.128), (0.09, 0.022, 0.02), "ink", 0.006, seg=1)     # Starterzug
        q.box((0, 0.395, -0.146), (0.10, 0.020, 0.022), "boat_needle", 0.008, seg=1)
        # Schaft, Platte über der Schraube, Getriebe, Finne
        d = -leg
        q.loft([[(math.cos(a) * w, y, zc + math.sin(a) * dz) for a in [math.tau * k / 12 for k in range(12)]] for y, w, zc, dz in
                ((0.03, 0.050, 0.05, 0.085), (d * 0.45, 0.036, 0.055, 0.072), (d * 0.80, 0.030, 0.060, 0.070), (d - 0.02, 0.026, 0.065, 0.065))], cowl)
        q.box((0, d * 0.74, 0.12), (0.17, 0.010, 0.30), cowl, 0.004, seg=1)
        q.turned([(-0.17, 0.0), (-0.14, 0.022), (-0.06, 0.042), (0.10, 0.044), (0.16, 0.036), (0.165, 0.0)], cowl, (0, d, 0.06), "z", 14)
        q.loft([[(-0.008, d, -0.05), (0.008, d, -0.05), (0.008, d, 0.12), (-0.008, d, 0.12)], [(-0.004, d - 0.15, 0.03), (0.004, d - 0.15, 0.03), (0.004, d - 0.15, 0.13), (-0.004, d - 0.15, 0.13)]], cowl)
        q.box((0, d * 0.66, 0.178), (0.022, 0.05, 0.05), "steel", 0.008, seg=1)   # Opferanode
        if tiller:                                                              # Pinne mit Drehgriff
            q.tube([(0.02, 0.075, -0.10), (0.03, 0.105, -0.22), (0.035, 0.125, -0.36)], 0.017, "boat_alu", 8)
            q.rod((0.035, 0.125, -0.36), (0.037, 0.135, -0.52), 0.022, "boat_rubber", 10, 0.004)
            for k in range(5):
                q.torus((0.0355 + 0.0004 * k, 0.127 + 0.002 * k, -0.385 - 0.03 * k), 0.0215, 0.003, "ink", "z", 10, 5)
            q.tube([(0.03, 0.10, -0.20), (0.06, 0.03, -0.23), (0.075, -0.03, -0.20)], 0.005, "boat_needle", 5)   # Quickstopp
    p.build(38)
    propeller(prefix + "Prop", prop_r * s, 3, "boat_alu", parent=prefix + "Motor", origin=(o[0], o[1] - leg * s, o[2] + 0.27 * s))
    return o


# --- Lampen, Schilder und Geräte ------------------------------------------------------------------

def nav_light(name, at, mat, yaw=0.0, parent=None, r=0.032):
    """Positionslicht als eigenes Teil, damit das Spiel es ein- und ausschalten kann."""
    p = Model(name, origin=at, parent=parent)
    with p.placed(move(at, yaw)) as q:
        q.turned([(0.0, 0.0), (0.0, r * 0.92), (r * 1.3, r * 0.92), (r * 1.7, r * 0.5), (r * 1.75, 0.0)], mat, (0, 0, 0), "y", 12)
    return p.build(50)


def lamp_foot(p, at, r=0.032, mat="ink"):
    p.cyl((at[0], at[1] - 0.008, at[2]), r * 1.15, 0.016, mat, seg=12, r=0.0)
    p.cyl((at[0], at[1] + r * 1.95, at[2]), r * 0.85, 0.016, mat, seg=12, r=0.004)


def dial(p, at, r, face="boat_dial", rim="boat_alu", ticks=9, tilt=0.0, span=2.2, red=2):
    """Rundes Instrument, Blick nach +z (zum Fahrer), um tilt nach oben geneigt."""
    with p.placed(Matrix.Translation(Vector(at)) @ Matrix.Rotation(-tilt, 4, "X")) as q:
        q.turned([(-0.03, 0.0), (-0.03, r * 1.02), (0.004, r * 1.08), (0.008, r * 1.02), (0.004, r * 0.95), (0.002, r * 0.94)], rim, (0, 0, 0), "z", 22)
        q.cyl((0, 0, 0.0), r * 0.96, 0.004, face, "z", seg=22, r=0.0)
        for k in range(ticks):
            a = math.pi / 2 + span * (1 - 2 * k / (ticks - 1))
            w = r * (0.05 if k % 2 else 0.075)
            with q.placed(Matrix.Rotation(a, 4, "Z")) as t:
                t.quads([(r * 0.74, 0, r * 0.22, w)], "boat_needle" if k >= ticks - red else "ink", 0.0038)
    return p


def needle(name, at, r, tilt=0.0, parent=None):
    """Zeiger: dreht im Spiel um z, zeigt in Ruhe nach oben. Eigene Achse steht schräg wie das Instrument."""
    p = Model(name, origin=at, rot=(-tilt, 0, 0), parent=parent)
    with p.placed(Matrix.Translation(Vector(at)) @ Matrix.Rotation(-tilt, 4, "X")) as q:
        q.plate([(-r * 0.05, -r * 0.18), (r * 0.05, -r * 0.18), (r * 0.02, r * 0.80), (-r * 0.02, r * 0.80)], "boat_needle", 0.0045, 0.0065)
        q.cyl((0, 0, 0.006), r * 0.13, 0.007, "ink", "z", seg=10, r=0.0)
    return p.build(40)


def lifebuoy(p, at, axis="x", r=0.29, mat="boat_buoy"):
    """Rettungsring mit Leine und weißen Feldern."""
    p.torus(at, r * 0.76, r * 0.235, "boat_stripe", axis, 28, 9)
    for k in range(4):
        a = math.tau * k / 4 + 0.4
        ring_arc(p, at, r * 0.76, r * 0.252, mat, a, a + math.tau / 8 * 1.15, axis, 5, 9)
    pts = []
    for k in range(25):
        a = math.tau * k / 24
        rr = r * (1.04 + 0.06 * abs(math.sin(2 * a + 0.8)))
        u, v = math.cos(a) * rr, math.sin(a) * rr
        pts.append(Vector(at) + Vector({"z": (u, v, 0), "y": (u, 0, v), "x": (0, u, v)}[axis]))
    p.tube(pts, 0.008, "ind_rope", 5)
    return p


def anchor(p, at, s=1.0, yaw=0.0, pitch=0.0, mat="boat_alu"):
    """Kleiner Pfluganker."""
    with p.placed(move(at, yaw, pitch) @ Matrix.Scale(s, 4)) as q:
        q.box((0, 0, 0), (0.022, 0.03, 0.40), mat, 0.006, seg=1)
        q.loft([[(0, -0.01, -0.30), (0.004, 0.0, -0.30), (0, 0.01, -0.30)], [(-0.10, -0.07, -0.12), (0, -0.02, -0.14), (0.10, -0.07, -0.12)], [(-0.12, -0.10, -0.03), (0, -0.05, -0.03), (0.12, -0.10, -0.03)]], mat)
        q.torus((0, 0, 0.22), 0.026, 0.007, "steel", "x", 12, 6)
    return p


def letters(p, body, height, at, side, mat="boat_stripe", tilt=0.0, yaw=0.0):
    """Schrift am Rumpf. side: 1 = Steuerbord (+x), -1 = Backbord, 0 = am Heck (+z)."""
    bm = text_mesh(body, height)
    turn = {1: math.pi / 2, -1: -math.pi / 2, 0: 0.0}[side]
    p.merge(bm, mat, Matrix.Translation(Vector(at)) @ Matrix.Rotation(turn + yaw, 4, "Y") @ Matrix.Rotation(tilt, 4, "X"))
    return p
