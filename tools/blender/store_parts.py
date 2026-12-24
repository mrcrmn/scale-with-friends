"""Ladeneinrichtung zum Wiederverwenden: Schiebetür, Warensicherung, Regale, Kasse, Schilder, Kleinkram.
Benutzt von store_blitzbyte.py, store_racklord.py, store_bliss.py und store_frostbyte.py.

Jede Funktion zeichnet in ein lib.Part, Ursprung am Boden, Vorderseite nach +Z. Einsetzen mit h.put().
Farben sind die Namen aus swf_lib. Flächen verschiedener Farbe liegen nie in derselben Ebene.
"""

import math

from mathutils import Matrix, Vector

import swf_house as h
import swf_lib as lib
from swf_house import at, disc, frame, plain, plate, poly, put, quad, rect, sheet, soft, turned


# --- Raum -----------------------------------------------------------------------------------------

DOOR = (-0.85, 0.85, 0.0, 2.35)         # lichte Öffnung, in allen Läden gleich: die Flügel stehen im store_kit.glb
FLOOR = 0.05
TEXTS = {}                              # id -> [x, y, z, Drehung, Neigung, Breite, Höhe], im Spiel ein Label3D


PLAN = {}                               # was das Spiel sonst noch über den Raum wissen muss (StorePlan)


def start():
    """Vor jedem Laden: alte Texte und Plätze vergessen."""
    TEXTS.clear()
    PLAN.clear()
    PLAN.update({"solids": {}, "rounds": {}, "bays": {}, "spots": {}, "decals": {}})


def finish(p):
    """Einrichtung bauen; Texte und Plätze reisen als Extras in der .glb mit."""
    ob = p.build(h.SOFT)
    ob["texts"] = dict(TEXTS)
    ob["plan"] = {k: dict(v) for k, v in PLAN.items()}
    return ob


def note(key, x, y, z, yaw, w, high, pitch=0.0):
    """Platz für einen Text; yaw 0 = zu lesen von +Z her."""
    TEXTS[key] = [x, y, z, yaw, pitch, w, high]


def _add(kind, values):
    PLAN[kind]["%02d" % len(PLAN[kind])] = [float(v) for v in values]


def solid(x, y0, z, w, high, deep, yaw=0.0):
    """Kasten, durch den niemand geht: Mitte x/z, Unterkante y0 über dem Boden des Ladens."""
    _add("solids", (x, FLOOR + y0 + high * 0.5, z, w, high, deep, yaw))


def round_solid(x, y0, z, radius, high):
    _add("rounds", (x, FLOOR + y0 + high * 0.5, z, radius, high))


def bay(x, z, yaw, w, y, room, z0, z1, top=2.3, show=None):
    """Regalfach für eine Ware. Ursprung am Boden an der Rückwand, +Z zur Kundschaft: Breite w, Ablage in Höhe y
    mit room Metern Luft darüber, Ware von z0 bis z1, angefasst wird die Front bis zur Höhe top.
    show: (y, z) des Ausstellungsstücks, ohne Angabe gibt es keines."""
    _add("bays", (x, FLOOR, z, yaw, w, y, room, z0, z1, top, *(show or (-1.0, 0.0))))


def spot(key, x, y, z, yaw=0.0, *more):
    """Ein Punkt für das Spiel, z. B. till, clerk, lamp_0; Höhe über dem Boden des Ladens."""
    PLAN["spots"][key] = [float(v) for v in (x, FLOOR + y, z, yaw, *more)]


def decal(key, x, y, z, normal, w, high, turn=0.0, alpha=1.0):
    """Abziehbild aus assets/decals; y über dem Boden des Ladens, normal zeigt aus der Fläche heraus.
    Auf dem Boden zeigt die Oberkante nach −Z, also vom Eingang weg."""
    PLAN["decals"]["%02d" % len(PLAN["decals"])] = {"id": key, "at": [float(v) for v in (x, FLOOR + y, z, *normal, w, high, turn, alpha)]}


def on_floor(key, x, z, w, high, turn=0.0, alpha=1.0, y=0.0):
    decal(key, x, y, z, (0, 1, 0), w, high, turn, alpha)


def on_wall(key, x, y, z, yaw, w, high, turn=0.0, alpha=1.0):
    """yaw wie bei note(): 0 = zu sehen von +Z her."""
    decal(key, x, y, z, (math.sin(yaw), 0, math.cos(yaw)), w, high, turn, alpha)


def hull(hx, z0, z1, ceil, out_hx, out_deep, out_high):
    """Raum innen (halbe Breite, Fassade, Rückwand, Decke) und das Haus darum herum."""
    PLAN["spots"]["hull"] = [float(v) for v in (hx, z0, z1, ceil, out_hx, out_deep, out_high)]


def room_shell(p, hx, z0, z1, ceil, holes, wall="wall", band="shop", band_y=1.05, floor="seat", cover="ceiling", rail="white", foot="engine"):
    """Innenseiten der Wände mit Sockelleiste und Farbband; holes: Öffnungen der Fassade (x0, x1, y0, y1).
    floor oder cover None: Boden bzw. Decke zeichnet der Laden selbst."""
    zc, half = (z0 + z1) * 0.5, (z0 - z1) * 0.5
    inner = [(-b, -a, max(c, FLOOR), d) for a, b, c, d in holes]
    put(p, at(0, 0, z0, math.pi), h.facade, -hx, hx, FLOOR, ceil, inner, wall, 0.0)
    for xf, w in ((at(-hx, 0, zc, math.pi * 0.5), half), (at(hx, 0, zc, -math.pi * 0.5), half), (at(0, 0, z1), hx)):
        put(p, xf, quad, -w, w, band_y, ceil, 0.0, wall)
        put(p, xf, quad, -w, w, FLOOR, band_y, 0.0, band)
        put(p, xf, sheet, [(0.0, band_y + 0.03), (0.018, band_y + 0.025), (0.018, band_y - 0.025), (0.0, band_y - 0.03)], -w, w, rail)
        put(p, xf, sheet, [(0.0, FLOOR + 0.13), (0.022, FLOOR + 0.115), (0.022, FLOOR)], -w, w, foot)
    if floor:
        sheet(p, [(z0, FLOOR), (z1, FLOOR)], -hx, hx, floor, "x", (0, 1, 0))
    if cover:
        sheet(p, [(z0, ceil), (z1, ceil)], -hx, hx, cover, "x", (0, -1, 0))


def tiles(p, x0, x1, z0, z1, step, mats, y=FLOOR):
    """Fliesenboden im Schachbrett; jede Fliese ist eine eigene Fläche, keine liegt auf einer anderen."""
    nx, nz = max(1, round((x1 - x0) / step)), max(1, round((z1 - z0) / step))
    dx, dz = (x1 - x0) / nx, (z1 - z0) / nz
    for i in range(nx):
        for k in range(nz):
            a, b = x0 + i * dx, z0 + k * dz
            sheet(p, [(b, y), (b + dz, y)], a, a + dx, mats[(i + k) % len(mats)], "x", (0, 1, 0))


def ceiling_grid(p, hx, z0, z1, ceil, step=1.2):
    """Tragschienen der Rasterdecke."""
    n = int(hx * 2 / step)
    for i in range(n + 1):
        plain(p, (-n * step * 0.5 + i * step, ceil - 0.006, (z0 + z1) * 0.5), (0.035, 0.012, z0 - z1), "gate", "xXy")
    m = int((z0 - z1) / step)
    for k in range(1, m + 1):
        plain(p, (0, ceil - 0.0045, z0 - k * step), (hx * 2, 0.009, 0.035), "gate", "yzZ")


def light_panel(p, x, z, w, deep, ceil):
    soft(p, (x, ceil - 0.022, z), (w + 0.06, 0.036, deep + 0.06), "white", 0.008)
    plain(p, (x, ceil - 0.043, z), (w, 0.008, deep), "lamp", "xXyzZ")


# --- Schiebetür -----------------------------------------------------------------------------------

def sliding_leaf(p, w, high, side):
    """Glasflügel der Schiebetür, Ursprung unten in der Mitte; side: Seite der Schließkante (-1 oder 1)."""
    hw = w * 0.5
    frame(p, -hw + 0.055, hw - 0.055, 0.12, high - 0.07,
          [(-0.006, -0.02), (-0.006, 0.02), (0.0, 0.026), (0.047, 0.026), (0.055, 0.018), (0.055, -0.018), (0.047, -0.026), (0.0, -0.026), (-0.006, -0.02)],
          "engine")
    plain(p, (0, 0.06, 0), (w - 0.004, 0.10, 0.046), "engine")
    soft(p, (side * (hw - 0.004), high * 0.5 + 0.02, 0), (0.016, high - 0.10, 0.03), "ink", 0.005)         # Gummilippe
    # Warnstreifen auf Augenhöhe, von beiden Seiten zu sehen
    for y in (1.02, 1.46):
        for k in range(5):
            x = -hw + 0.14 + (w - 0.28) * k / 4
            for z, back in ((0.0075, False), (-0.0075, True)):
                poly(p, [(x - 0.055, y - 0.022), (x + 0.025, y - 0.022), (x + 0.055, y + 0.022), (x - 0.025, y + 0.022)], z, "yellow", back)


def sliding_glass(p, w, high):
    """Scheibe des Flügels; eigenes Teil, damit sie durchsichtig bleibt."""
    plain(p, (0, high * 0.5 + 0.025, 0), (w - 0.12, high - 0.20, 0.010), "glass", "zZ")


def door_track(p, w, high, travel):
    """Antriebskasten über der Öffnung (innen) mit Sensor, dazu die Laufschiene im Boden."""
    span = w + travel * 2.0
    soft(p, (0, high + 0.11, 0), (span, 0.22, 0.17), "gate", 0.02)
    soft(p, (0, high - 0.004, 0), (span - 0.06, 0.02, 0.10), "ink", 0.0)
    for m in (-1, 1):
        soft(p, (m * (span * 0.5 - 0.012), high + 0.11, 0), (0.03, 0.235, 0.185), "engine", 0.01)
        plain(p, (m * span * 0.29, high + 0.11, -0.0875), (0.42, 0.035, 0.006), "ink", "xXyYz")            # Lüftungsschlitz
    soft(p, (0, high + 0.10, -0.105), (0.30, 0.10, 0.06), "ink", 0.022)                                    # Sensor nach innen
    put(p, at(0.06, high + 0.10, -0.134, math.pi), turned, [(0.030, 0.0), (0.030, 0.012), (0.022, 0.018), (0.0, 0.018)], "gpu_neon_red", (0, 0, 0), 12, "z")
    plain(p, (0, 0.0225, 0), (span, 0.005, 0.05), "steel", "xXYzZ")


# --- Warensicherung -------------------------------------------------------------------------------

def gate(p):
    """Eine Antenne der Warensicherung; Durchgang entlang z, Lampe oben als eigenes Teil."""
    plate(p, rect(-0.24, 0.24, 0.0, 0.05), -0.13, 0.13, "engine", 0.03, bevel=0.012)
    for m in (-1, 1):
        p.tube([(m * 0.20, 0.04, 0), (m * 0.20, 1.30, 0), (m * 0.17, 1.42, 0), (m * 0.08, 1.47, 0), (0, 1.475, 0)], 0.022, "white", seg=8)
    p.tube([(-0.20, 0.52, 0), (0.0, 0.60, 0), (0.20, 0.52, 0)], 0.014, "white", seg=6)
    p.tube([(-0.20, 1.02, 0), (0.0, 0.94, 0), (0.20, 1.02, 0)], 0.014, "white", seg=6)
    plate(p, rect(-0.19, 0.19, 0.60, 0.94), -0.007, 0.007, "shop", 0.03)
    plain(p, (0, 0.30, 0), (0.37, 0.40, 0.008), "glass", "zZ")


def gate_lamp(p):
    turned(p, [(0.055, 0.0), (0.055, 0.045), (0.035, 0.075), (0.0, 0.082)], "red", (0, 1.49, 0), 14)


# --- Regale ---------------------------------------------------------------------------------------

def price_rail(p, w, y, z):
    """Preisschiene an der Brettkante."""
    soft(p, (0, y, z + 0.006), (w, 0.055, 0.012), "white", 0.003)
    plain(p, (0, y - 0.031, z + 0.008), (w, 0.007, 0.018), "steel", "yYZ")


def price_card(p, key, x, z, yaw, y, out, w=0.54, high=0.17, mat="yellow"):
    """Große Preiskarte unter der Regalkante, leicht nach oben geneigt; x, z, yaw wie beim Fach, y über dem
    Boden, out = Abstand von der Rückwand. Den Text (Preis, Bestand) schreibt das Spiel."""
    tilt = -0.24
    base = at(x, FLOOR, z, yaw)
    put(p, base @ at(0, y, out, 0, tilt), plate, rect(-w * 0.5, w * 0.5, -high * 0.5, high * 0.5), 0.0, 0.010, mat, 0.018, bevel=0.003)
    for m in (-1, 1):
        put(p, base @ at(m * w * 0.36, y + high * 0.5, out - 0.004), plain, (0, 0, 0), (0.035, 0.05, 0.012), "ink")
    c = base @ at(0, y, out, 0, tilt) @ Vector((0, 0, 0.0118))
    note(key, c.x, c.y, c.z, yaw, w - 0.05, high - 0.03, tilt)


def soon_box(p):
    """Verhüllte Neuheit für Fächer, deren Ware es noch nicht gibt: Karton mit Fragezeichen, Ursprung unten."""
    soft(p, (0, 0.15, 0), (0.46, 0.30, 0.32), "card", 0.010)
    plain(p, (0, 0.15, 0), (0.064, 0.304, 0.324), "tape", "YzZ")
    plain(p, (0.0, 0.055, 0), (0.464, 0.040, 0.326), "sig_yellow", "xXzZ")
    for k in range(9):                                                     # Schrägstreifen auf dem Absperrband
        x = -0.205 + k * 0.05
        poly(p, [(x - 0.018, 0.036), (x + 0.002, 0.036), (x + 0.018, 0.074), (x - 0.002, 0.074)], 0.1642, "ink")
    poly(p, disc(20, 0.085, 0.0, 0.185), 0.1645, "white")
    h.letters(p, "?", 0.16, 0.010, "red", at(0.0, 0.187, 0.169), bold=0.004, bevel=0.002)


def cabinet_bay(p, w):
    """Feld einer Kartenwand: Schrank unten, Ablage für die Ware, beleuchtete Rückwand, Bord fürs Ausstellungsstück."""
    hw = w * 0.5
    plain(p, (0, 0.05, 0.21), (w, 0.10, 0.40), "ink", "xXZ")
    soft(p, (0, 0.42, 0.225), (w - 0.006, 0.64, 0.45), "frame", 0.012)
    for m in (-1, 1):
        plate(p, rect(min(0, m) * (hw - 0.03) + 0.012, max(0, m) * (hw - 0.03) - 0.012, 0.13, 0.71), 0.448, 0.466, "engine", 0.012, bevel=0.006)
        p.rod((m * 0.055, 0.50, 0.485), (m * 0.055, 0.64, 0.485), 0.009, "steel", seg=6, r=0.0)
    soft(p, (0, 0.77, 0.26), (w, 0.05, 0.52), "wood", 0.010)
    price_rail(p, w - 0.03, 0.768, 0.52)
    quad(p, -hw, hw, 0.79, 2.26, 0.012, "ink")
    for k in range(3):                                                     # Rückwand als Platine
        y = 0.98 + k * 0.42
        p.tube([(-hw + 0.05, y, 0.014), (-hw * 0.5, y, 0.014), (-hw * 0.5 + 0.08, y + 0.08, 0.014), (hw - 0.14, y + 0.08, 0.014)], 0.004, "gpu_neon_cyan", seg=4)
        turned(p, [(0.016, 0.0), (0.016, 0.005), (0.0, 0.005)], "gpu_neon_cyan", (hw - 0.13, y + 0.08, 0.012), 8, "z")
    for m in (-1, 1):
        soft(p, (m * (hw - 0.012), 1.53, 0.19), (0.022, 1.48, 0.36), "engine", 0.004)
    soft(p, (0, 1.535, 0.17), (w - 0.05, 0.03, 0.30), "white", 0.006)
    plain(p, (0, 1.514, 0.30), (w - 0.10, 0.010, 0.025), "lamp", "xXyzZ")
    price_rail(p, w - 0.06, 1.533, 0.32)
    for m in (-1, 1):                                                      # Klammer fürs Ausstellungsstück
        p.tube([(m * 0.11, 1.552, 0.24), (m * 0.11, 1.60, 0.24), (m * 0.11, 1.68, 0.13)], 0.006, "steel", seg=5)
    soft(p, (0, 2.34, 0.20), (w, 0.17, 0.40), "shop", 0.012)
    plain(p, (0, 2.252, 0.33), (w - 0.10, 0.010, 0.03), "lamp", "xXyzZ")


def heavy_rack(p, w, bays, deep=0.92, high=2.62):
    """Schwerlastregal mit so vielen Feldern der Breite w: Böden bei 0,36, 1,46 und 2,32 m."""
    span = w * bays
    for i in range(bays + 1):
        x = -span * 0.5 + w * i
        for z in (0.06, deep):
            plain(p, (x, high * 0.5, z), (0.055, high, 0.055), "spring", "xXYzZ")
            plain(p, (x, 0.008, z), (0.11, 0.016, 0.11), "steel", "xXYzZ")
            for k in range(6):                                             # Lochung
                plain(p, (x, 0.22 + k * 0.40, z + (0.0285 if z > 0.1 else -0.0285)), (0.014, 0.05, 0.002), "ink", "Z" if z > 0.1 else "z")
        for k in range(4):
            y = 0.25 + k * 0.58
            p.rod((x, y, 0.07), (x, y + 0.50, deep - 0.01), 0.010, "spring", seg=5, r=0.0)
    for y in (0.30, 1.40, 2.26):
        for z in (0.06, deep):
            plain(p, (0, y, z + (0.004 if z > 0.1 else -0.004)), (span - 0.05, 0.10, 0.045), "damper")
        plain(p, (0, y + 0.055, (0.06 + deep) * 0.5), (span - 0.07, 0.020, deep - 0.12), "wood")


def gondola(p, length, deep, high, seed=0):
    """Mittelregal mit zwei Seiten, längs x, voll mit Kleinkram."""
    soft(p, (0, 0.06, 0), (length, 0.12, deep), "engine", 0.012)
    plain(p, (0, high * 0.5 + 0.06, 0), (length - 0.02, high - 0.12, 0.03), "peg", "xXYzZ")
    for m in (-1, 1):
        soft(p, (m * (length * 0.5 - 0.012), high * 0.5 + 0.04, 0), (0.026, high - 0.06, deep * 0.62), "shop", 0.010)
    soft(p, (0, high + 0.02, 0), (length + 0.01, 0.035, 0.12), "shop", 0.010)
    for s, yaw in ((1, 0.0), (-1, math.pi)):
        for r, y in enumerate((0.125, 0.50, 0.86, 1.18)):
            d = deep * 0.5 - (0.0 if r == 0 else 0.04 + 0.035 * r)
            side = lib.Part("tmp")
            if r:
                soft(side, (0, y - 0.012, d * 0.5 + 0.01), (length - 0.05, 0.022, d - 0.02), "white", 0.005)
                price_rail(side, length - 0.06, y - 0.018, d)
            goods(side, -length * 0.5 + 0.06, length * 0.5 - 0.06, y, 0.03, d - 0.03, (1.18 - y if r == 3 else (0.50, 0.86, 1.18)[r] - y) - 0.05 if r < 3 else 0.19,
                  seed + r * 5 + (17 if s < 0 else 0))
            h._absorb(p, _turn(side.bm, yaw))


def _turn(bm, yaw):
    import bmesh
    bmesh.ops.transform(bm, matrix=Matrix.Rotation(yaw, 4, "Y"), verts=bm.verts)
    return bm


BOX_MATS = ("spring", "paint", "pcb", "damper", "shop", "cream", "blink", "gate", "yellow", "red")


def goods(p, x0, x1, y, z0, z1, room, seed=0):
    """Reihe Verpackungen auf einem Brett von x0 bis x1; room = freie Höhe darüber."""
    x, i = x0, seed
    while x < x1 - 0.10:
        kind = (i * 7 + seed) % 6
        mat = BOX_MATS[(i * 3 + seed) % len(BOX_MATS)]
        left = x1 - x
        if kind == 0:                                                      # flache lange Schachtel: Tastatur
            w, t = min(0.42, left), 0.055
            for k in range(min(3, int(room / 0.06))):
                m = BOX_MATS[(i * 3 + seed + k) % len(BOX_MATS)]
                plain(p, (x + w * 0.5, y + 0.0285 + k * 0.058, (z0 + z1) * 0.5), (w - 0.01, t, (z1 - z0) * 0.8), m, "xXYZ")
                quad(p, x + 0.04, x + w * 0.6, y + 0.012 + k * 0.058, y + 0.042 + k * 0.058, (z0 + z1) * 0.5 + (z1 - z0) * 0.4 + 0.002, "white")
        elif kind == 1:                                                    # Kabelrollen, stehend
            w = min(0.26, left)
            r = min(room * 0.42, 0.095)
            for k in range(3):
                zz = z1 - 0.04 - k * 0.055
                if zz - 0.03 > z0:
                    turned(p, [(r * 0.55, -0.018), (r, -0.018), (r, 0.018), (r * 0.55, 0.018), (r * 0.55, -0.018)], ("ink", "blink", "paint")[(k + i) % 3],
                           (x + w * 0.5, y + r + 0.002, zz), 14, "z")
        elif kind == 2:                                                    # Dosen: Druckluft, Wärmeleitpaste
            w = min(0.27, left)
            r, t = 0.036, min(room * 0.85, 0.20)
            for k in range(int(w / 0.085)):
                xx = x + 0.045 + k * 0.085
                turned(p, [(r, 0.0), (r, t * 0.8), (r * 0.45, t * 0.9), (r * 0.45, t), (0.0, t)], mat, (xx, y, z1 - 0.05), 10)
                turned(p, [(r + 0.001, t * 0.25), (r + 0.001, t * 0.6)], "white", (xx, y, z1 - 0.05), 10)
        else:                                                              # Schachteln verschiedener Größe, manchmal zwei übereinander
            w = min((0.20, 0.15, 0.24)[kind - 3], left)
            t = min(room * (0.9, 0.55, 0.75)[kind - 3], 0.27)
            for k in range(2 if t * 2.0 < room else 1):
                plain(p, (x + w * 0.5, y + t * 0.5 + k * (t + 0.003), (z0 + z1) * 0.5), (w - 0.012, t, (z1 - z0) * 0.86), mat, "xXYZ")
                zf = (z0 + z1) * 0.5 + (z1 - z0) * 0.43 + 0.002
                yy = y + t * 0.5 + k * (t + 0.003)
                if (i + k) % 3:
                    poly(p, disc(9, min(w, t) * 0.28, x + w * 0.5, yy), zf, "white")
                    poly(p, disc(9, min(w, t) * 0.13, x + w * 0.5, yy), zf + 0.0015, "ink")
                else:
                    quad(p, x + w * 0.18, x + w * 0.82, yy - t * 0.22, yy + t * 0.05, zf, "white")
                    quad(p, x + w * 0.18, x + w * 0.60, yy + t * 0.16, yy + t * 0.26, zf, "yellow")
        x += w + 0.018
        i += 1


def hook_wall(p, w, high):
    """Lochwand mit Haken, Stirnseite eines Mittelregals: links und rechts je ein Feld mit Blisterkarten."""
    hw = w * 0.5
    soft(p, (0, 0.06, 0.13), (w, 0.12, 0.30), "engine", 0.012)
    soft(p, (0, high * 0.5 + 0.06, 0.018), (w, high - 0.10, 0.036), "peg", 0.010)
    for i in range(7):
        for k in range(8):
            x, y = -hw + 0.09 + i * (w - 0.18) / 6, 0.30 + k * 0.145
            plain(p, (x, y, 0.0365), (0.012, 0.012, 0.002), "engine", "Z")
    for m, card, band in ((-1, "white", "paint"), (1, "ink", "gpu_gold")):
        for r in range(3):
            for c in range(2):
                x = m * hw * 0.5 + (c - 0.5) * 0.19
                y = 0.52 + r * 0.30
                p.rod((x, y + 0.105, 0.03), (x, y + 0.115, 0.23), 0.005, "steel", seg=5, r=0.0)
                for k in range(3):
                    z = 0.20 - k * 0.045
                    plate(p, rect(x - 0.07, x + 0.07, y - 0.11, y + 0.13), z, z + 0.004, card, 0.012)
                quad(p, x - 0.07, x + 0.07, y + 0.045, y + 0.085, 0.2065, band)
                turned(p, [(0.044, -0.011), (0.052, -0.011), (0.052, 0.011), (0.044, 0.011), (0.044, -0.011)], band if m > 0 else "gate", (x, y - 0.035, 0.217), 14, "z")
                soft(p, (x + 0.048, y - 0.035, 0.217), (0.022, 0.030, 0.026), "ink" if m < 0 else "white", 0.004)
        price_rail_at(p, m * hw * 0.5, hw - 0.06, 0.285, 0.285)


def price_rail_at(p, x, w, y, z):
    s = lib.Part("tmp")
    price_rail(s, w, y, z)
    for v in s.bm.verts:
        v.co.x += x
    h._absorb(p, s.bm)


# --- Kasse ----------------------------------------------------------------------------------------

def checkout(p, w, body="shop", front="white", top="wood"):
    """Kassentisch, Kundschaft vor +Z: links Band, rechts Scanner, Kasse und Kundendisplay."""
    hw = w * 0.5
    plain(p, (0, 0.05, 0), (w - 0.10, 0.10, 0.54), "ink", "xXzZ")
    soft(p, (0, 0.52, 0), (w, 0.84, 0.62), body, 0.035)
    for i in range(3):                                                     # Blenden vorn
        x = -hw + w * (i + 0.5) / 3
        plate(p, rect(x - w / 6 + 0.04, x + w / 6 - 0.04, 0.18, 0.84), 0.305, 0.322, front, 0.03, bevel=0.006)
    soft(p, (0, 0.965, 0.02), (w + 0.10, 0.05, 0.76), top, 0.016)
    # Warenband
    x0, x1 = -hw + 0.06, -0.02
    soft(p, ((x0 + x1) * 0.5, 0.994, 0.0), (x1 - x0, 0.022, 0.46), "ink", 0.008)
    for m, x in ((-1, x0 + 0.012), (1, x1 - 0.012)):
        p.cyl((x, 0.996, 0), 0.016, 0.47, "steel", "z", seg=10, r=0.003)
    for k in range(7):
        plain(p, (x0 + 0.10 + k * (x1 - x0 - 0.2) / 6, 1.0062, 0), (0.012, 0.0015, 0.44), "frame", "Y")
    p.box((x0 + 0.42, 1.028, 0.0), (0.045, 0.040, 0.42), "yellow", 0.010, seg=1)                           # Warentrenner
    # Scannerglas mit Laserkreuz
    soft(p, (0.17, 0.994, 0.0), (0.27, 0.020, 0.34), "steel", 0.006)
    plain(p, (0.17, 1.005, 0.0), (0.21, 0.003, 0.27), "ink", "xXYzZ")
    for rot in (0.6, -0.6):
        p.box((0.17, 1.0073, 0.0), (0.18, 0.0016, 0.006), "gpu_neon_red", 0.0, rot=(0, rot, 0))
    # Kasse: Lade, Bildschirm zur Kassiererin, Kundendisplay auf einem Mast
    soft(p, (0.66, 1.035, -0.10), (0.46, 0.09, 0.40), "ink", 0.014)
    plain(p, (0.66, 1.035, -0.302), (0.38, 0.050, 0.006), "frame", "xXyYz")
    p.rod((0.66, 1.07, -0.10), (0.66, 1.22, -0.12), 0.020, "steel", seg=8, r=0.0)
    soft(p, (0.66, 1.32, -0.13), (0.40, 0.26, 0.030), "ink", 0.012, (0.22, math.pi, 0))
    p.rod((0.98, 0.99, -0.16), (0.98, 1.40, -0.16), 0.016, "steel", seg=8, r=0.0)
    soft(p, (0.98, 1.50, -0.14), (0.44, 0.235, 0.05), "ink", 0.016)
    # Kartenleser, Klingel, Trinkgeldglas, Bonrolle
    soft(p, (0.40, 1.03, 0.27), (0.09, 0.035, 0.15), "frame", 0.010, (-0.35, 0, 0))
    soft(p, (0.40, 1.052, 0.245), (0.066, 0.006, 0.05), "led", 0.0, (-0.35, 0, 0))
    turned(p, [(0.055, 0.0), (0.055, 0.010), (0.048, 0.014), (0.045, 0.030), (0.022, 0.050), (0.0, 0.052)], "gpu_gold", (0.62, 0.99, 0.28), 14)
    turned(p, [(0.008, 0.048), (0.008, 0.064), (0.0, 0.066)], "ink", (0.62, 0.99, 0.28), 8)
    turned(p, [(0.052, 0.0), (0.058, 0.02), (0.058, 0.13), (0.050, 0.15), (0.050, 0.16)], "glass", (0.98, 0.99, 0.24), 14)
    turned(p, [(0.050, 0.004), (0.050, 0.030), (0.0, 0.030)], "gpu_gold", (0.98, 0.99, 0.24), 12)
    for k in range(4):
        p.box((0.98 + 0.012 * k - 0.02, 1.035 + 0.012 * k, 0.24), (0.055, 0.003, 0.03), "pcb", 0.0, rot=(0.5 * k, 0.9 * k, 0.3))
    # Quengelware vor der Kasse
    soft(p, (hw - 0.33, 0.90, 0.43), (0.56, 0.02, 0.18), "white", 0.004)
    for k in range(6):
        plain(p, (hw - 0.56 + k * 0.093, 0.955, 0.44), (0.080, 0.090, 0.13), BOX_MATS[(k * 3) % 10], "xXYZ")
        poly(p, disc(8, 0.024, hw - 0.56 + k * 0.093, 0.955), 0.507, "white")


def queue_post(p, tape=None):
    """Absperrpfosten; tape = Vektor zum nächsten Pfosten."""
    turned(p, [(0.0, 0.0), (0.15, 0.0), (0.15, 0.018), (0.05, 0.035), (0.0, 0.035)], "ink", (0, 0, 0), 18)
    p.rod((0, 0.03, 0), (0, 0.94, 0), 0.022, "steel", seg=10, r=0.004)
    p.cyl((0, 0.93, 0), 0.034, 0.09, "ink", "y", seg=12, r=0.008)
    if tape:
        dx, dz = tape
        n = math.hypot(dx, dz)
        p.box((dx * 0.5, 0.93, dz * 0.5), (n - 0.06, 0.05, 0.004), "spring", 0.0, rot=(0, -math.atan2(dz, dx), 0))


# --- Schilder und Kleinkram -----------------------------------------------------------------------

def hanging_sign(p, w, high, drop, mat="shop"):
    """Hängeschild, Ursprung in der Mitte der Tafel; drop = Abstand bis zur Decke. Beschriftet beide Seiten."""
    plate(p, rect(-w * 0.5, w * 0.5, -high * 0.5, high * 0.5), -0.022, 0.022, mat, 0.05, bevel=0.008)
    for m in (-1, 1):
        p.rod((m * w * 0.38, high * 0.5 - 0.01, 0), (m * w * 0.38, high * 0.5 + drop, 0), 0.006, "steel", seg=5, r=0.0)


def poster(p, w, high, paper, border="ink"):
    """Gerahmtes Plakat, Ursprung in der Mitte, Rückseite an der Wand."""
    frame(p, -w * 0.5, w * 0.5, -high * 0.5, high * 0.5, [(-0.004, 0.006), (0.0, 0.020), (0.020, 0.020), (0.024, 0.0)], border)
    quad(p, -w * 0.5, w * 0.5, -high * 0.5, high * 0.5, 0.008, paper)


def bargain_bin(p, w, deep):
    """Wühltisch aus Draht voller Kabel, Netzteile und Telefone von gestern."""
    hw, hd = w * 0.5, deep * 0.5
    for x in (-hw, hw):
        for z in (-hd, hd):
            p.rod((x, 0.0, z), (x, 0.82, z), 0.014, "steel", seg=6, r=0.0)
    for y in (0.40, 0.54, 0.68, 0.82):
        r = 0.012 if y > 0.8 else 0.005
        for a, b in (((-hw, -hd), (hw, -hd)), ((hw, -hd), (hw, hd)), ((hw, hd), (-hw, hd)), ((-hw, hd), (-hw, -hd))):
            p.rod((a[0], y, a[1]), (b[0], y, b[1]), r, "steel", seg=5, r=0.0)
    for k in range(1, 9):
        x = -hw + w * k / 9
        for z in (-hd, hd):
            p.rod((x, 0.40, z), (x, 0.82, z), 0.004, "steel", seg=4, r=0.0)
    for k in range(1, 7):
        z = -hd + deep * k / 7
        for x in (-hw, hw):
            p.rod((x, 0.40, z), (x, 0.82, z), 0.004, "steel", seg=4, r=0.0)
    plain(p, (0, 0.41, 0), (w - 0.02, 0.02, deep - 0.02), "gate")
    plain(p, (0, 0.55, 0), (w - 0.05, 0.26, deep - 0.05), "engine", "xXYzZ")
    mats = ("ink", "blink", "paint", "spring", "yellow", "gate", "pcb", "cream")
    for i in range(26):
        x = (hw - 0.13) * math.sin(i * 2.4) * (0.35 + 0.65 * ((i * 7) % 10) / 10)
        z = (hd - 0.12) * math.cos(i * 1.7) * (0.35 + 0.65 * ((i * 3) % 10) / 10)
        y = 0.70 + 0.022 * (i % 5)
        tilt = (0.5 * math.sin(i * 1.3), i * 0.9, 0.5 * math.cos(i * 2.1))
        kind = i % 4
        if kind < 2:
            with_ring(p, (x, y, z), tilt, 0.085 + 0.012 * (i % 3), 0.013, mats[i % 8])
        elif kind == 2:
            p.box((x, y, z), (0.13, 0.05, 0.08), mats[(i * 3) % 8], 0.010, rot=tilt, seg=1)
        else:
            p.box((x, y + 0.01, z), (0.075, 0.018, 0.15), "ink", 0.006, rot=tilt, seg=1)
            p.box((x, y + 0.02, z), (0.055, 0.003, 0.09), "led", 0.0, rot=tilt)


def with_ring(p, c, rot, ring, tube, mat):
    s = lib.Part("tmp")
    prof = [(ring + tube * math.cos(math.tau * k / 6), tube * math.sin(math.tau * k / 6)) for k in range(7)]
    turned(s, prof, mat, (0, 0, 0), 16)
    import bmesh
    bmesh.ops.transform(s.bm, matrix=Matrix.Translation(c) @ lib._rot(rot), verts=s.bm.verts)
    h._absorb(p, s.bm)


def basket_stack(p, n=6):
    """Einkaufskörbe, ineinander gestapelt."""
    for i in range(n):
        y = 0.02 + i * 0.055
        plate(p, rect(-0.21, 0.21, -0.14, 0.14), y, y + (0.20 if i == n - 1 else 0.05), "spring" if i % 2 else "red", 0.04, "xz", 0.008)
    y = 0.02 + (n - 1) * 0.055 + 0.202
    plate(p, rect(-0.18, 0.18, -0.11, 0.11), y - 0.004, y, "ink", 0.03, "xz")
    p.tube([(-0.17, y - 0.02, 0.0), (-0.15, y + 0.10, 0.03), (0.15, y + 0.10, 0.03), (0.17, y - 0.02, 0.0)], 0.009, "ink", seg=6)


def camera_dome(p):
    """Überwachungskuppel an der Decke, Ursprung an der Decke."""
    turned(p, [(0.0, -0.045), (0.085, -0.045), (0.095, -0.03), (0.095, 0.0)], "gate", (0, 0, 0), 18)
    turned(p, [(0.0, -0.115), (0.040, -0.107), (0.066, -0.080), (0.074, -0.046)], "ink", (0, 0, 0), 16)
    turned(p, [(0.007, 0.0), (0.007, 0.004), (0.0, 0.005)], "gpu_neon_red", (0.05, -0.052, 0.062), 8, "z")


def extinguisher(p):
    """Feuerlöscher an der Wand mit Schild darüber."""
    turned(p, [(0.0, 0.62), (0.075, 0.63), (0.082, 0.66), (0.082, 1.02), (0.055, 1.09), (0.022, 1.11), (0.022, 1.15), (0.0, 1.15)], "red", (0, 0, 0.11), 16)
    turned(p, [(0.0835, 0.78), (0.0835, 0.92)], "white", (0, 0, 0.11), 16)
    soft(p, (0.02, 1.165, 0.12), (0.13, 0.025, 0.035), "ink", 0.006)
    p.tube([(0.02, 1.13, 0.13), (0.09, 1.10, 0.16), (0.105, 0.95, 0.15), (0.095, 0.80, 0.14)], 0.009, "ink", seg=6)
    plain(p, (0, 0.90, 0.015), (0.06, 0.32, 0.03), "steel", "xXyYZ")
    plate(p, rect(-0.09, 0.09, 1.32, 1.50), 0.0, 0.008, "red", 0.012)
    poly(p, [(-0.03, 1.35), (0.03, 1.35), (0.03, 1.43), (0.0, 1.47), (-0.03, 1.43)], 0.0095, "white")


def water_cooler(p):
    """Wasserspender: „Liquid cooling“."""
    soft(p, (0, 0.50, 0), (0.32, 1.0, 0.32), "gate", 0.03, seg=2)
    plain(p, (0, 0.78, 0.161), (0.22, 0.22, 0.004), "frame", "xXyYZ")
    for m, mat in ((-1, "paint"), (1, "red")):
        soft(p, (m * 0.055, 0.83, 0.175), (0.030, 0.045, 0.040), mat, 0.006)
    soft(p, (0, 0.685, 0.185), (0.20, 0.015, 0.06), "steel", 0.004)
    turned(p, [(0.045, 1.0), (0.05, 1.04), (0.125, 1.10), (0.13, 1.16), (0.122, 1.22), (0.13, 1.28), (0.13, 1.36), (0.10, 1.41), (0.0, 1.42)], "paint", (0, 0, 0), 20)
    for k in range(5):
        turned(p, [(0.030, 0.0), (0.036, 0.08), (0.032, 0.08)], "white", (0.19, 0.42 + k * 0.03, 0.10), 10)


def fake_plant(p):
    """Kunstpflanze im Topf, garantiert pflegefrei."""
    turned(p, [(0.0, 0.0), (0.15, 0.0), (0.19, 0.34), (0.20, 0.36), (0.18, 0.36), (0.17, 0.32), (0.0, 0.32)], "white", (0, 0, 0), 18)
    turned(p, [(0.168, 0.322), (0.0, 0.330)], "bark", (0, 0, 0), 14)
    for i in range(11):
        a = i * 2.4
        reach = 0.20 + 0.10 * ((i * 5) % 7) / 7
        top = 0.78 + 0.62 * ((i * 3) % 11) / 11
        p.tube([(0.02 * math.cos(a), 0.32, 0.02 * math.sin(a)), (reach * 0.35 * math.cos(a), top * 0.75, reach * 0.35 * math.sin(a)), (reach * math.cos(a), top, reach * math.sin(a))],
               0.008, "pcb", seg=5)
        with_leaf(p, (reach * math.cos(a), top, reach * math.sin(a)), a)


def with_leaf(p, c, a):
    s = lib.Part("tmp")
    pts = [(0.0, 0.0), (0.07, 0.10), (0.085, 0.20), (0.05, 0.30), (0.0, 0.36), (-0.05, 0.30), (-0.085, 0.20), (-0.07, 0.10)]
    plate(s, pts, -0.003, 0.003, "grass")
    import bmesh
    bmesh.ops.transform(s.bm, matrix=Matrix.Translation(c) @ Matrix.Rotation(math.pi * 0.5 - a, 4, "Y") @ Matrix.Rotation(1.15, 4, "X") @ Matrix.Translation((0, -0.08, 0)), verts=s.bm.verts)
    h._absorb(p, s.bm)


def pallet(p):
    """Europalette 1,2 × 0,8."""
    for z in (-0.35, 0.0, 0.35):
        for x in (-0.53, 0.0, 0.53):
            plain(p, (x, 0.06, z), (0.14, 0.09, 0.10), "timber", "xXzZ")
        plain(p, (0, 0.011, z), (1.2, 0.022, 0.10), "timber")
    for k in range(5):
        plain(p, (0, 0.117, -0.35 + k * 0.175), (1.2, 0.022, 0.12), "timber")


def hand_truck(p):
    """Sackkarre, angelehnt gezeichnet: steht aufrecht, Schaufel nach +z."""
    for m in (-1, 1):
        p.tube([(m * 0.17, 0.10, 0.0), (m * 0.17, 1.10, -0.04), (m * 0.17, 1.24, -0.14)], 0.016, "red", seg=6)
        turned(p, [(0.0, -0.03), (0.09, -0.03), (0.11, -0.018), (0.11, 0.018), (0.09, 0.03), (0.0, 0.03)], "ink", (m * 0.23, 0.11, -0.10), 16, "x")
    p.rod((-0.17, 1.24, -0.14), (0.17, 1.24, -0.14), 0.016, "red", seg=6, r=0.0)
    for y in (0.30, 0.62, 0.94):
        p.rod((-0.17, y, -0.012), (0.17, y, -0.012), 0.012, "red", seg=6, r=0.0)
    p.rod((-0.23, 0.11, -0.10), (0.23, 0.11, -0.10), 0.010, "steel", seg=6, r=0.0)
    plain(p, (0, 0.012, 0.13), (0.42, 0.012, 0.26), "steel")
