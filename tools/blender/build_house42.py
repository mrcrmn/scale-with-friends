"""WG im Erdgeschoss von Nr. 42 (Blender 4.2+/5.x, blender -b --factory-startup -P …).

Baut in einer eigenen Szene „SWF_House42“ und exportiert nach assets/models/house42.glb:
- Sashes, Glass: Fensterflügel und Scheiben im Erdgeschoss (Zargen außen: build_garage.py)
- DoorFront, DoorRoom, DoorDoris: Türblätter mit Ursprung unten an der Angel, Blatt nach +X
- Shell: Böden, Wände, Decke, Leisten, Fenster und Türrahmen innen
- Hall, Living, Kitchen, Bath, Guest, Kids: Einrichtung (house42_rooms.py)
- LampHall …: Lampen je Zimmer; „wg_shade“ schaltet world/house42.gd um
- Plug: dunkle Fläche hinter der Haustür, solange innen nichts gezeichnet wird

Ursprung = Boden in der Mitte des Hauses, +X zur Garage, +Z zur Straße. Die Maße gehören zu
world/house_plan.gd; test_house42.gd vergleicht sie. Plätze für Texte stehen als Extras „texts“ an
den Teilen: Name -> [x, y, z, Drehung, Neigung, Breite, Höhe].
"""

import importlib
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import swf_house as h
import tech_parts as tech
import hall_kit as kit

for m in (lib, h, tech, kit):
    importlib.reload(m)
import house42_kit as hk
importlib.reload(hk)
import house42_rooms as rooms
importlib.reload(rooms)
from house42_kit import CEIL, DOORS, FLOOR, OPENINGS, ROOMS, SOFT, WINDOWS, Model, at, boards, soft

from swf_house import facade, frame, plain, sheet

OUT_X, OUT_Z = 4.5, 5.0            # Außenflächen
IN_X, IN_Z = 4.3, 4.8              # Innenflächen der Außenwände
SASH = 0.11                        # Tiefe der Fensterflügel hinter der Fassade
THIN = 0.12
SKIRT = [(0.0, 0.12), (0.012, 0.115), (0.02, 0.1), (0.02, 0.0)]
CORNICE = [(0.0, -0.09), (0.02, -0.085), (0.05, -0.05), (0.075, -0.015), (0.08, 0.0)]


# --- Wände ------------------------------------------------------------------------------------------

# Seite -> (Lage der Wand im Zimmer, Drehung, Vorzeichen: Weltkoordinate entlang der Wand -> lokal)
SIDES = {"back": ("z0", 0.0, 1), "front": ("z1", math.pi, -1), "left": ("x0", math.pi / 2, -1), "right": ("x1", -math.pi / 2, 1)}


def side_of(room, side):
    """Lage und Spanne einer Zimmerwand: (Matrix, von, bis, Vorzeichen); z = 0 ist die Wand, +z der Raum."""
    x0, x1, z0, z1 = ROOMS[room]
    key, yaw, sign = SIDES[side]
    place = {"z0": (0, z0), "z1": (0, z1), "x0": (x0, 0), "x1": (x1, 0)}[key]
    a, b = (x0, x1) if side in ("back", "front") else (z0, z1)
    a, b = sorted((a * sign, b * sign))
    return at(place[0], FLOOR, place[1], yaw), a, b, sign


def holes_of(room, side):
    """Fenster und Durchgänge dieser Wand: [(a, b, y0, y1, Art)] in Wandkoordinaten, y ab Fußboden."""
    out = []
    _xf, _a, _b, sign = side_of(room, side)
    for r, s, a, b, top in OPENINGS:
        if (r, s) == (room, side):
            lo, hi = sorted((a * sign, b * sign))
            out.append((lo, hi, 0.0, top - FLOOR, "door"))
    for r, s, c, y, w, t in WINDOWS:
        if (r, s) == (room, side):
            out.append((c * sign - w / 2, c * sign + w / 2, y - FLOOR, y + t - FLOOR, "window"))
    return sorted(out)


def spans(a, b, holes, pad=0.0, kinds=("door",)):
    """Abschnitte zwischen den Öffnungen (für Leisten und Täfelung)."""
    out = []
    for q in holes:
        if q[4] in kinds:
            if q[0] - pad > a + 0.01:
                out.append((a, q[0] - pad))
            a = q[1] + pad
    if b > a + 0.01:
        out.append((a, b))
    return out


def wall(p, room, side, mat, skirt="wg_trim", low=None):
    """Eine Zimmerwand mit Laibungen, Zargen, Sockelleiste und Deckenprofil. low: (Höhe, Material) unten."""
    xf, a, b, _sign = side_of(room, side)
    holes = holes_of(room, side)
    top = CEIL - FLOOR
    outside = {"back": room in ("guest", "kids"), "front": room in ("hall", "living", "kitchen"),
               "left": room in ("living", "guest"), "right": room in ("kitchen", "bath", "kids")}[side]
    with p.placed(xf) as q:
        deep = 0.2 - SASH if outside else THIN / 2
        plainholes = [o[:4] for o in holes]
        if low:
            y = low[0]
            for y0, y1, m in ((0.0, y, low[1]), (y, top, mat)):
                part = [(o[0], o[1], max(o[2], y0), min(o[3], y1)) for o in plainholes if o[2] < y1 and o[3] > y0]
                facade(q, a, b, y0, y1, part, m, 0.0)
        else:
            facade(q, a, b, 0.0, top, plainholes, mat, 0.0)
        for o in holes:
            e = 0.001
            loop = [(o[0] - e, o[2] - e), (o[0] - e, o[3] + e), (o[1] + e, o[3] + e), (o[1] + e, o[2] - e)]
            if o[4] == "window":
                loop.append(loop[0])
            h.jamb(q, loop, -(deep if o[4] == "window" or not outside else 0.2), 0.0, "wg_trim")
            frame(q, o[0], o[1], o[2], o[3], h.casing(0.085, 0.026, 0.008, -0.004), "wg_trim", bottom=False)
            if o[4] == "window":
                soft(q, ((o[0] + o[1]) / 2, o[2] - 0.018, 0.045), (o[1] - o[0] + 0.24, 0.04, 0.27), "wg_oak", 0.012)
        for u, v in spans(a, b, holes, 0.085):
            sheet(q, SKIRT, u, v, skirt)
        sheet(q, [(z, top + y) for z, y in CORNICE], a, b, "wg_trim", "x", (0, -1, 1))
    return xf, a, b, holes


def panelling(p, room, side, height, mat, rail="wg_trim"):
    """Senkrechte Bretter mit Abschlussleiste, läuft um Türen und unter Fenstern durch."""
    xf, a, b, _s = side_of(room, side)
    with p.placed(xf) as q:
        for u, v in spans(a, b, holes_of(room, side), 0.085):
            n = max(2, round((v - u) / 0.11))
            line = [(u, 0.013)]
            for i in range(1, n):
                x = u + (v - u) * i / n
                line += [(x - 0.007, 0.013), (x, 0.006), (x + 0.007, 0.013)]
            sheet(q, line + [(v, 0.013)], 0.1, height - 0.02, mat, "y")
            sheet(q, [(0.0, height), (0.034, height - 0.004), (0.036, height - 0.018), (0.026, height - 0.032), (0.013, height - 0.04)], u, v, rail, "x", (0, 1, 1))


def tiled(p, room, side, y0, y1, mats, size=(0.15, 0.15), gap=0.005, seed=1, brick=False, span=None):
    """Wandfliesen: kleine Platten knapp vor der Wand, ein paar andersfarbig, eine fehlt."""
    xf, a, b, _s = side_of(room, side)
    if span:
        a, b = span
    holes = holes_of(room, side)
    rng = random.Random(seed)
    lists = {m: [] for m in mats}
    nx, ny = max(1, round((b - a) / size[0])), max(1, round((y1 - y0) / size[1]))
    w, t = (b - a) / nx, (y1 - y0) / ny
    for j in range(ny):
        shift = w / 2 if brick and j % 2 else 0.0
        for i in range(nx + (1 if shift else 0)):
            u0, u1 = max(a, a + i * w - shift), min(b, a + (i + 1) * w - shift)
            v0, v1 = y0 + j * t, y0 + (j + 1) * t
            pieces = [(u0, u1, v0, v1)]
            for o in holes:
                pieces = [c for r in pieces for c in clip(r, (o[0] - 0.085, o[1] + 0.085, o[2] - (0.04 if o[4] == "window" else 0.0), o[3] + 0.085))]
            for u0, u1, v0, v1 in pieces:
                if u1 - u0 > 0.02 and v1 - v0 > 0.02:
                    m = mats[0] if rng.random() < 0.72 else rng.choice(mats)
                    lists[m].append(((u0 + u1) / 2, (v0 + v1) / 2, u1 - u0 - gap, v1 - v0 - gap))
    with p.placed(xf) as q:
        for m, rects in lists.items():
            if rects:
                q.quads(rects, m, 0.008)
        for u, v in spans(a, b, [o for o in holes if o[2] < y1 < o[3]], 0.085, ("door", "window")):
            sheet(q, [(0.0, y1 + 0.02), (0.014, y1 + 0.016), (0.014, y1 - 0.004), (0.0, y1 - 0.004)], u, v, mats[-1], "x", (0, 1, 1))


def clip(r, o):
    """Rechteck r (a, b, y0, y1) ohne die Öffnung o."""
    if r[1] <= o[0] or r[0] >= o[1] or r[3] <= o[2] or r[2] >= o[3]:
        return [r]
    out = []
    if r[0] < o[0]:
        out.append((r[0], o[0], r[2], r[3]))
    if r[1] > o[1]:
        out.append((o[1], r[1], r[2], r[3]))
    lo, hi = max(r[0], o[0]), min(r[1], o[1])
    if r[2] < o[2]:
        out.append((lo, hi, r[2], o[2]))
    if r[3] > o[3]:
        out.append((lo, hi, o[3], r[3]))
    return out


def flowers(p, room, side):
    """Blümchentapete im Gästezimmer: Streifen und versetzte Blüten."""
    xf, a, b, _s = side_of(room, side)
    holes = holes_of(room, side)
    top = CEIL - FLOOR - 0.09

    def free(x, y, r):
        return all(x + r < o[0] - 0.085 or x - r > o[1] + 0.085 or y + r < o[2] - 0.06 or y - r > o[3] + 0.085 for o in holes)
    with p.placed(xf) as q:
        n = round((b - a) / 0.42)
        w = (b - a) / n
        for i in range(n):
            x = a + w * (i + 0.5)
            for j in range(6):
                y = 0.32 + j * 0.42 + (0.21 if i % 2 else 0.0)
                if y > top - 0.08 or not free(x, y, 0.07):
                    continue
                turn = (i * 7 + j * 3) % 5 * 0.5
                q.ink([(x + 0.052 * (0.72 + 0.28 * math.cos(5 * t)) * math.cos(t + turn), y + 0.052 * (0.72 + 0.28 * math.cos(5 * t)) * math.sin(t + turn))
                       for t in (math.tau * k / 20 for k in range(20))], "wg_paper", 3)
                q.ink(tech.circle(x, y, 0.015, 7), "wg_yellow", 5)
                for s in (-1, 1):
                    d = s * 0.055
                    q.ink([(x + d * 0.5, y - 0.055), (x + d * 1.2, y - 0.06), (x + d * 1.5, y - 0.095), (x + d * 0.8, y - 0.085)], "wg_leaf2", 3)


def starry(p, room, side, low):
    """Sterne auf der nachtblauen unteren Hälfte im Kinderzimmer."""
    xf, a, b, _s = side_of(room, side)
    holes = holes_of(room, side)
    rng = random.Random(len(side) * 13)
    with p.placed(xf) as q:
        for _ in range(int((b - a) * 7)):
            x, y, r = rng.uniform(a + 0.08, b - 0.08), rng.uniform(0.2, low - 0.1), rng.uniform(0.012, 0.034)
            if all(x + r < o[0] - 0.09 or x - r > o[1] + 0.09 or y + r < o[2] - 0.06 for o in holes):
                turn = rng.random()
                q.ink([(x + r * (1.0 if k % 2 == 0 else 0.42) * math.cos(turn + math.pi * k / 5), y + r * (1.0 if k % 2 == 0 else 0.42) * math.sin(turn + math.pi * k / 5)) for k in range(10)], "wg_star", 3)
        for u, v in spans(a, b, holes, 0.085, ("door", "window")):
            sheet(q, [(0.0, low + 0.03), (0.016, low + 0.026), (0.016, low - 0.026), (0.0, low - 0.03)], u, v, "wg_pine", "x", (0, 1, 1))


def shell():
    p = Model("Shell")
    floors(p)
    h.sheet(p, [(-IN_Z, CEIL), (IN_Z, CEIL)], -IN_X, IN_X, "wg_ceiling", "x", (0, -1, 0))
    every = ("back", "front", "left", "right")
    for s in every:
        wall(p, "hall", s, "wg_plaster")
        panelling(p, "hall", s, 1.02, "wg_sage")
        wall(p, "living", s, "wg_ochre")
        wall(p, "kitchen", s, "wg_plaster")
        wall(p, "bath", s, "wg_plaster", "wg_petrol")
        wall(p, "guest", s, "wg_rose", "wg_walnut")
        wall(p, "kids", s, "wg_sky", low=(1.18, "wg_night"))
        tiled(p, "bath", s, 0.13, 1.45, ["wg_petrol", "wg_petrol2", "wg_tile"], (0.147, 0.147), seed=ord(s[0]))
        flowers(p, "guest", s)
        starry(p, "kids", s, 1.18)
    # Fliesenspiegel über den Küchenzeilen: rechts ganz, vorn unter dem Fenster nur ein Streifen
    tiled(p, "kitchen", "right", 0.85, 1.42, ["wg_tile", "wg_tile", "wg_yellow"], (0.19, 0.095), seed=5, brick=True, span=(2.2, 4.8))
    tiled(p, "kitchen", "front", 0.85, 1.42, ["wg_tile", "wg_tile", "wg_yellow"], (0.19, 0.095), seed=9, brick=True, span=(-4.3, -1.75))
    # Balken unter der Decke im Wohnzimmer
    x0, x1, _z0, _z1 = ROOMS["living"]
    for z in (0.75, 2.25, 3.75):
        h.plate(p, [(z - 0.07, CEIL + 0.01), (z - 0.07, CEIL - 0.09), (z - 0.055, CEIL - 0.105), (z + 0.055, CEIL - 0.105), (z + 0.07, CEIL - 0.09), (z + 0.07, CEIL + 0.01)],
                x0 - 0.02, x1 + 0.02, "wg_walnut", plane="zy")
    front_frame(p)
    p.build(SOFT)


def floors(p):
    h.sheet(p, [(-IN_Z - 0.02, FLOOR - 0.012), (IN_Z + 0.2, FLOOR - 0.012)], -IN_X - 0.02, IN_X + 0.02, "wg_gap", "x", (0, 1, 0))
    e = THIN / 2
    woods = ["wg_plank_a", "wg_plank_b", "wg_plank_c"]
    x0, x1, z0, z1 = ROOMS["hall"]
    boards(p, x0 - e, x1 + e, z0, z1, FLOOR, woods, 0.14, 3)
    for i, room in enumerate(("living", "guest", "kids")):
        x0, x1, z0, z1 = ROOMS[room]
        inner = x0 - e if room == "kids" else x0
        outer = x1 if room == "kids" else x1 + e
        boards(p, inner, outer, z0, z1, FLOOR, woods, 0.14, 11 + i)
    # Küche: Linoleum im Schachbrett, zwei Platten sind schon ersetzt
    x0, x1, z0, z1 = ROOMS["kitchen"]
    checker(p, x0 - e, x1, z0, z1, 0.3, ("wg_tile", "wg_lino"), "wg_card", 4)
    x0, x1, z0, z1 = ROOMS["bath"]
    checker(p, x0 - e, x1, z0, z1, 0.147, ("wg_tile", "wg_tile", "wg_petrol"), None, 7)
    # Schwelle der Haustür: Messing auf Eiche, von der Stufe bis in den Flur
    soft(p, (0, FLOOR - 0.006, 4.905), (1.4, 0.03, 0.21), "wg_oak", 0.006)
    soft(p, (0, FLOOR + 0.009, 4.83), (1.4, 0.008, 0.035), "wg_brass", 0.003)


def checker(p, x0, x1, z0, z1, size, mats, odd, seed):
    rng = random.Random(seed)
    nx, nz = round((x1 - x0) / size), round((z1 - z0) / size)
    w, d = (x1 - x0) / nx, (z1 - z0) / nz
    lists = {}
    for i in range(nx):
        for j in range(nz):
            m = mats[(i + j) % 2] if len(mats) == 2 else (mats[2] if i % 3 == 1 and j % 3 == 1 else mats[0])
            if odd and rng.random() < 0.025:
                m = odd
            lists.setdefault(m, []).append((x0 + (i + 0.5) * w, z0 + (j + 0.5) * d, w - 0.004, d - 0.004))
    for m, rects in lists.items():
        p.quads_xz(rects, m, FLOOR)
    h.sheet(p, [(z0, FLOOR - 0.004), (z1, FLOOR - 0.004)], x0, x1, "wg_grout", "x", (0, 1, 0))


def front_frame(p):
    """Rahmen der Haustür in der Laibung (Falz hinter dem Blatt)."""
    for s in (-1, 1):
        soft(p, (s * 0.69, (FLOOR + 2.15) / 2, 4.875), (0.03, 2.05, 0.03), "wg_trim", 0.006)
    soft(p, (0, 2.135, 4.875), (1.38, 0.03, 0.03), "wg_trim", 0.006)
    h.quad(p, -0.56, 0.56, FLOOR, 2.21, -2.664, "wg_gap")                      # dunkles Treppenhaus hinter Doris' Tür


# --- Fenster ----------------------------------------------------------------------------------------

def windows():
    p = Model("Sashes")
    g = Model("Glass")
    for room, side, c, y, w, t in WINDOWS:
        x0, x1, z0, z1 = ROOMS[room]
        yaw = {"front": 0.0, "back": math.pi, "left": -math.pi / 2}[side]
        place = {"front": (c, OUT_Z - SASH), "back": (c, -OUT_Z + SASH), "left": (-OUT_X + SASH, c)}[side]
        xf = at(place[0], y, place[1], yaw)
        with p.placed(xf) as q:                                                # von außen gesehen
            for turn in (0.0, math.pi):
                with q.placed(at(0, 0, 0.0, turn)) as r:
                    frame(r, -w / 2, w / 2, 0.0, t, [(0.0, 0.022), (-0.05, 0.022), (-0.058, 0.004)], "trim")
            for sx, sy, sw, sh in ((0.0, t / 2, 0.036, t - 0.11), (-w / 4 - 0.012, t * 0.64, w / 2 - 0.075, 0.03), (w / 4 + 0.012, t * 0.64, w / 2 - 0.075, 0.03)):
                soft(q, (sx, sy, 0.0), (sw, sh, 0.034), "trim", 0.006)
            soft(q, (0.0, t * 0.5, -0.028), (0.022, 0.09, 0.02), "wg_brass", 0.005)
            q.cyl((0.0, t * 0.5, -0.02), 0.014, 0.012, "wg_brass", "z", seg=10, r=0.0)
        with g.placed(xf) as q:
            h.quad(q, -w / 2 + 0.05, w / 2 - 0.05, 0.05, t - 0.05, 0.002, "wg_glass")
            with q.placed(at(0, 0, 0, math.pi)) as r:
                h.quad(r, -w / 2 + 0.05, w / 2 - 0.05, 0.05, t - 0.05, 0.002, "wg_glass")
    p.build(SOFT)
    g.build(SOFT)


# --- Türen --------------------------------------------------------------------------------------------

def leaf(name, w, t, mat, inner, panels, glass=None, glass_mat="wg_frost", knob="wg_brass"):
    """Türblatt von beiden Seiten: Kassetten (panels: x0, x1, y0, y1), Lichtausschnitt, Klinke am freien Ende."""
    p = Model(name)
    gap, half = 0.006, 0.022
    for side, m in ((1, mat), (-1, inner)):
        with p.placed(at(w / 2, 0.0, 0.0, 0.0 if side > 0 else math.pi)) as q:
            hw = w / 2 - gap
            all_ = [*panels, *([glass] if glass else [])]
            facade(q, -hw, hw, 0.012, t - gap, all_, m, 0.0, z=half)
            for o in panels:
                frame(q, *o, [(0.0, half), (-0.012, half + 0.006), (-0.026, half + 0.002), (-0.04, half - 0.009)], m)
                h.quad(q, o[0] + 0.04, o[1] - 0.04, o[2] + 0.04, o[3] - 0.04, half - 0.009, m)
            if glass:
                frame(q, *glass, [(0.03, half), (0.026, half + 0.012), (0.004, half + 0.012), (-0.004, 0.006)], m)
                h.quad(q, glass[0] + 0.004, glass[1] - 0.004, glass[2] + 0.004, glass[3] - 0.004, 0.006, glass_mat)
                n = 3 if glass[1] - glass[0] > 0.6 else 2
                for i in range(1, n):
                    x = glass[0] + (glass[1] - glass[0]) * i / n
                    plain(q, (x, (glass[2] + glass[3]) / 2, 0.013), (0.026, glass[3] - glass[2], 0.018), m, "xXZ")
    plain(p, (w / 2, t / 2 + 0.003, 0), (w - gap * 2, t - 0.018, half * 2), mat, "xXyY")
    for side in (1, -1):                                                       # Klinke mit Schild, zeigt zur Angel
        with p.placed(at(w - 0.075, 1.0, side * half, 0.0 if side > 0 else math.pi)) as q:
            q.plate(tech.rect(0, -0.03, 0.046, 0.2), knob, 0.0, 0.006, 0.02)
            q.cyl((0, 0, 0.022), 0.011, 0.036, knob, "z", seg=10, r=0.0)
            q.tube([(0, 0, 0.038), (-side * 0.03, 0.002, 0.044), (-side * 0.085, 0.0, 0.044), (-side * 0.115, -0.006, 0.041)], 0.0095, knob, seg=8)
            q.cyl((0, -0.085, 0.007), 0.009, 0.004, "wg_black", "z", seg=8, r=0.0)
    for y in (0.24, t - 0.24):                                                 # Bänder
        p.cyl((0.004, y, -half - 0.004), 0.011, 0.09, knob, "y", seg=8, r=0.002)
    return p


def doors():
    w, t = DOORS["front"]
    p = leaf("DoorFront", w, t, "paint", "paint", [(-0.56, -0.05, 0.16, 0.98), (0.05, 0.56, 0.16, 0.98)], (-0.5, 0.5, 1.2, 1.88))
    with p.on("+z", (w / 2, 1.09, 0.022)) as q:                                # Briefschlitz und Klopfer
        q.plate(tech.rect(0, 0, 0.30, 0.075), "wg_brass", 0.0, 0.007, 0.012)
        q.ink([(x, y + 0.0) for x, y in tech.rect(0, 0, 0.22, 0.03)], "wg_black", 13)
    p.build(SOFT)
    w, t = DOORS["guest"]
    p = leaf("DoorRoom", w, t, "wg_trim", "wg_trim", [(-0.47, -0.05, 0.16, 0.92), (0.05, 0.47, 0.16, 0.92), (-0.47, 0.47, 1.12, 1.94)])
    p.build(SOFT)
    p = leaf("DoorDoris", 1.08, 2.08, "wg_walnut", "wg_walnut", [(-0.4, 0.4, 0.42, 0.98)], (-0.4, 0.4, 1.16, 1.92))
    with p.on("+z", (0.80, 0.19, 0.022)) as q:                                 # Katzenklappe
        q.plate(tech.rect(0, 0, 0.26, 0.27), "wg_brass", 0.0, 0.012, 0.05)
        q.plate(tech.rect(0, -0.004, 0.2, 0.205), "wg_walnut", 0.0, 0.02, 0.04)
        q.ink([(0.0 + x, 0.0 + y) for x, y in hk.paw(0.05)[0]], "wg_brass", 35)
        for c in hk.paw(0.05)[1:]:
            q.ink(c, "wg_brass", 35)
    p.build(SOFT)


def plug():
    p = Model("Plug")
    with p.placed(at(0, 0, 4.77)) as q:
        h.quad(q, -0.72, 0.72, FLOOR, 2.16, 0.0, "wg_gap")
    p.build(SOFT)


stage = lib.Stage("SWF_House42", "house42.glb", "House42")
shell()
windows()
doors()
plug()
rooms.furnish()
for part, notes in hk.TEXTS.items():
    lib.PARTS[part].object["texts"] = notes
lib.PARTS["Shell"].object["beds"] = [v for b in hk.BEDS for v in b]
result = stage.finish()
print("HOUSE42", result["total"], result["tris"])
