"""Wände und Technik der Halle: Garderobe, Poster, Warnschilder, Löschanlage, Absperrung; dazu der
Kram des Vormieters, solange die Halle leer steht. Wandstücke haben ihre Rückseite bei z = 0.
"""

import math

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
from hall_kit import arrow, at, bent, bent2, blobby, dress, leaf, model, pad, pot, quad_print, round_y, shell, soft, stroke
from hall_lounge import ringed
from swf_lib import X, Y, Z
from tech_parts import circle, rect

FLAT = Matrix.Diagonal((1.0, 1.0, 2.5, 1.0))     # Druckschichten weiter auseinander, sonst flimmern sie in der Ferne


# --- Garderobe ------------------------------------------------------------------------------------

def width_at(prof, y):
    """Halbe Breite und Tiefe eines Kleidungsstücks auf der Höhe y."""
    for a, b in zip(prof, prof[1:]):
        if b[0] <= y <= a[0]:
            t = (a[0] - y) / (a[0] - b[0])
            return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
    return prof[-1][1:]


def garment(p, x, prof, mat, n=16):
    """Hängender Stoff: ovale Ringe (Höhe, halbe Breite, halbe Tiefe), oben und unten geschlossen."""
    rings = []
    for y, w, d in prof:
        rings.append([(x + math.copysign(abs(math.cos(t)) ** 0.8, math.cos(t)) * w, y, 0.115 + math.copysign(abs(math.sin(t)) ** 0.8, math.sin(t)) * d)
                      for t in (math.tau * i / n for i in range(n))])
    p.loft(rings, mat)


def coat_rail():
    """Hakenleiste mit Jacke, Warnweste, Helm und Schlüsselbändern. 1,1 m breit, Ursprung auf Hakenhöhe."""
    with model("CoatRail") as p:
        soft(p, (0, 0, 0.012), (1.1, 0.14, 0.024), "hall_oak", 0.006)
        soft(p, (0, 0.17, 0.12), (1.1, 0.022, 0.24), "hall_oak", 0.006)
        for x in (-0.5, 0.5):
            p.merge(lib.prism([(0.0, 0.16), (0.2, 0.16), (0.0, 0.02)], Z, Y, X, x - 0.01, x + 0.01), "ink")
        for i in range(5):
            x = -0.42 + i * 0.21
            p.tube(bent([(x, 0.0, 0.02), (x, -0.005, 0.06), (x, -0.045, 0.075), (x, -0.05, 0.1), (x, -0.01, 0.115)], 2), 0.008, "ink", seg=4)

        # Kapuzenpulli und Warnweste auf Bügeln
        hoodie = [(-0.055, 0.05, 0.04), (-0.085, 0.09, 0.055), (-0.13, 0.185, 0.07), (-0.2, 0.2, 0.08), (-0.42, 0.195, 0.085), (-0.6, 0.205, 0.09), (-0.64, 0.19, 0.08)]
        garment(p, -0.4, hoodie, "hall_navy")
        for m in (-1, 1):
            p.tube(bent([(-0.4 + m * 0.15, -0.135, 0.11), (-0.4 + m * 0.225, -0.21, 0.115), (-0.4 + m * 0.25, -0.4, 0.125), (-0.4 + m * 0.245, -0.55, 0.14)], 2), 0.047, "hall_navy", seg=8, flat=0.85)
            p.cyl((-0.4 + m * 0.245, -0.568, 0.142), 0.04, 0.035, "ink", "y", seg=10, r=0.0)
            p.rod((-0.4 + m * 0.025, -0.1, 0.182), (-0.4 + m * 0.03, -0.24, 0.202), 0.004, "white", seg=5, r=0.0)
        p.tube([(-0.4 + 0.1 * math.cos(math.pi * i / 8 + math.pi), -0.075 - 0.045 * math.sin(math.pi * i / 8), 0.115 + 0.055 * math.sin(math.pi * i / 8)) for i in range(9)], 0.032, "hall_navy", seg=7)
        with p.placed(at(-0.4, -0.45, 0.2)) as q:
            q.merge(lib.prism(lib.rounded([(-0.12, -0.07), (0.12, -0.07), (0.07, 0.06), (-0.07, 0.06)], 0.015, 2), X, Y, Z, -0.02, 0.006), "hall_navy")
        vest = [(-0.05, 0.05, 0.03), (-0.08, 0.1, 0.05), (-0.12, 0.165, 0.062), (-0.25, 0.165, 0.075), (-0.45, 0.185, 0.085), (-0.56, 0.19, 0.088)]
        garment(p, 0.24, vest, "blink")
        for y in (-0.33, -0.45):
            garment(p, 0.24, [(y, *(1.03 * v for v in width_at(vest, y))), (y - 0.045, *(1.03 * v for v in width_at(vest, y - 0.045)))], "plate")
        for m in (-1, 1):
            p.tube([(0.24 + m * 0.075, -0.075, 0.125), (0.24 + m * 0.088, -0.12, 0.16), (0.24 + m * 0.095, -0.25, 0.172), (0.24 + m * 0.1, -0.34, 0.178)], 0.019, "plate", seg=6, flat=0.4)
        with p.placed(at(0.24, 0, 0.0)) as q:                                # Ausschnitt und Reißverschluss
            stroke(q, [(0.0, -0.17), (0.0, -0.555)], 0.012, "ink", 0.196)
            dress(q, [(-0.05, -0.06), (0.05, -0.06), (0.0, -0.19)], "ink", 0.172)
        for i, mat in enumerate(("hall_red", "hall_teal", "hall_ochre")):    # Schlüsselbänder mit Ausweis
            x = -0.01 + 0.012 * i
            p.tube([(x, -0.03, 0.098), (x - 0.04 + 0.03 * i, -0.3 - 0.04 * i, 0.075), (x - 0.01 + 0.03 * i, -0.33 - 0.04 * i, 0.075), (x + 0.012, -0.03, 0.098)], 0.005, mat, seg=4)
            with p.placed(at(x - 0.024 + 0.03 * i, -0.38 - 0.04 * i, 0.072 + 0.006 * i, 0, 0, 0.06 * (i - 1))) as q:
                soft(q, (0, 0, 0), (0.062, 0.09, 0.004), "white", 0.0)
                q.quads([(0, 0.012, 0.03, 0.034)], mat, 0.0024)
                q.quads([(0, -0.024, 0.042, 0.006)], "ink", 0.0024)
        # Helm auf der Ablage, daneben eine Kiste mit der Aufschrift „Fundsachen“ (Text setzt das Spiel)
        with p.placed(at(-0.3, 0.182, 0.13, 0.3)) as q:
            round_y(q, [(0.0, 0.128), (0.012, 0.13), (0.02, 0.112), (0.06, 0.11), (0.1, 0.088), (0.125, 0.045), (0.13, 0.0)], "hall_ochre", seg=16)
            soft(q, (0, 0.01, 0.115), (0.16, 0.012, 0.07), "hall_ochre", 0.004)
            for x in (-0.03, 0.03):
                q.tube([(x, 0.03, 0.108), (x, 0.09, 0.09), (x, 0.128, 0.04), (x, 0.135, -0.02), (x, 0.11, -0.08)], 0.009, "hall_ochre", seg=4)
        soft(p, (0.22, 0.27, 0.125), (0.36, 0.17, 0.2), "card", 0.006)
        p.tube(bent([(0.12, 0.34, 0.14), (0.14, 0.4, 0.17), (0.2, 0.39, 0.2), (0.22, 0.3, 0.24)], 3), 0.014, "hall_red", seg=6)   # Schal


# --- Sicherheit an der Technik ------------------------------------------------------------------------

def ear_dispenser():
    """Spender für Ohrstöpsel mit Gebotsschild darüber."""
    with model("EarDispenser") as p:
        soft(p, (0, 0, 0.012), (0.24, 0.42, 0.024), "white", 0.006)
        for s in (-1, 1):
            soft(p, (s * 0.07, 0.0, 0.03), (0.02, 0.2, 0.05), "steel", 0.0)
        p.cyl((0, 0.05, 0.11), 0.085, 0.2, "hall_glass", "y", seg=20, r=0.0)
        round_y(p, [(0.15, 0.0), (0.15, 0.092), (0.17, 0.092), (0.185, 0.06), (0.185, 0.0)], "hall_navy", (0, 0, 0.11), 18)
        round_y(p, [(-0.12, 0.0), (-0.12, 0.05), (-0.1, 0.055), (-0.07, 0.092), (-0.05, 0.092), (-0.05, 0.0)], "hall_navy", (0, 0, 0.11), 18)
        p.cyl((0, -0.135, 0.11), 0.03, 0.03, "steel", "y", seg=12, r=0.004)
        p.rod((0.03, -0.135, 0.11), (0.075, -0.135, 0.14), 0.007, "steel", seg=6, r=0.0)
        colors = ("hall_lime", "blink", "hall_pink")
        for i in range(16):
            t = i * 2.4
            r = 0.02 + 0.045 * ((i * 7) % 5) / 4
            c = (r * math.sin(t), -0.035 + 0.0065 * i, 0.11 + r * math.cos(t))
            p.cyl(c, 0.011, 0.028, colors[i % 3], "y", r2=0.008, seg=5, r=0.0, rot=(t, t * 0.7, 0.6 + 0.3 * i))
        # Gebotsschild: Kopf mit Kapselgehörschutz
        p.cyl((0, 0.42, 0.012), 0.15, 0.012, "hall_blue", "z", seg=28, r=0.0)
        with p.placed(at(0, 0.42, 0.0185)) as q:
            ring = circle(0, 0, 0.138, 32)
            stroke(q, ring + [ring[0]], 0.007, "white", 0.0)
            dress(q, circle(0, -0.012, 0.062, 24), "white", 0.0)
            dress(q, rect(0, -0.09, 0.05, 0.04), "white", 0.0)
            stroke(q, [(0.076 * math.cos(math.pi * i / 12), -0.002 + 0.08 * math.sin(math.pi * i / 12)) for i in range(13)], 0.012, "white", 0.0002)
            for s in (-1, 1):
                dress(q, lib.rounded(rect(s * 0.072, -0.016, 0.034, 0.06), 0.012, 3), "white", 0.0004)
                stroke(q, [(s * 0.053, -0.05), (s * 0.053, 0.02)], 0.005, "hall_blue", 0.0008)


def suppression():
    """Löschanlage: zwei Gasflaschen am Halter, Sammelrohr zur Decke. 0,75 m breit, Rohr bis 3,1 m."""
    with model("Suppression") as p:
        for s in (-1, 1):
            x = s * 0.18
            round_y(p, [(0.02, 0.0), (0.02, 0.12), (0.05, 0.14), (1.2, 0.14), (1.3, 0.115), (1.36, 0.06), (1.38, 0.045), (1.42, 0.045), (1.42, 0.0)], "hall_red", (x, 0, 0.19), 16)
            round_y(p, [(0.86, 0.1406), (0.98, 0.1406)], "white", (x, 0, 0.19), 16)
            round_y(p, [(0.0, 0.0), (0.0, 0.15), (0.04, 0.152), (0.04, 0.0)], "ink", (x, 0, 0.19), 16)
            soft(p, (x, 1.46, 0.19), (0.07, 0.09, 0.07), "hall_gold", 0.01)
            p.cyl((x, 1.53, 0.19), 0.045, 0.02, "ink", "y", seg=12, r=0.0)
            p.cyl((x, 1.46, 0.24), 0.028, 0.02, "white", "z", seg=12, r=0.0)
            p.box((x + 0.004, 1.466, 0.251), (0.004, 0.02, 0.002), "hall_red", 0.0, rot=(0, 0, -0.7))
            p.tube(bent([(x, 1.47, 0.15), (x, 1.56, 0.1), (x * 0.9, 1.68, 0.09), (x * 0.6, 1.76, 0.09)], 2), 0.016, "ink", seg=5)
        for y in (0.42, 1.08):
            soft(p, (0, y, 0.03), (0.72, 0.05, 0.05), "steel", 0.008)
            for s in (-1, 1):
                arc = [(s * 0.18 + 0.146 * math.cos(math.pi * i / 8), y, 0.19 + 0.146 * math.sin(math.pi * i / 8)) for i in range(0, 9, 2)]
                p.tube([(arc[0][0], y, 0.05), *arc, (arc[-1][0], y, 0.05)], 0.011, "steel", seg=4)
        soft(p, (0, 1.76, 0.09), (0.36, 0.06, 0.06), "hall_red", 0.012)
        p.tube([(0, 1.78, 0.09), (0, 3.0, 0.09), (0, 3.08, 0.12), (0, 3.1, 0.2), (0, 3.1, 0.42)], 0.028, "hall_red", seg=8)
        for y in (2.0, 2.75):
            soft(p, (0, y, 0.045), (0.12, 0.03, 0.09), "steel", 0.006)
        p.turned([(0.0, 0.0), (0.0, 0.03), (0.03, 0.034), (0.1, 0.075), (0.1, 0.066), (0.04, 0.0)], "ink", (0, 3.1, 0.41), "z", 12)
        soft(p, (0, 0.75, 0.337), (0.3, 0.17, 0.006), "white", 0.0)          # Hinweisschild, Text setzt das Spiel


def sign_volt():
    """Warndreieck Hochspannung mit Textfeld darunter."""
    with model("SignVolt") as p:
        tri = lib.rounded([(-0.2, -0.05), (0.2, -0.05), (0.0, 0.3)], 0.035, 4)
        p.merge(lib.prism(tri, X, Y, Z, 0.0, 0.01), "ink")
        dress(p, lib.inset(tri, 0.022), "damper", 0.0104)
        s, x, y = 0.19, 0.0, 0.07
        dress(p, [(x + a * s, y + b * s) for a, b in ((0.12, 0.5), (-0.26, -0.06), (-0.03, -0.06), (-0.12, -0.5), (0.26, 0.1), (0.03, 0.1))], "ink", 0.0108)
        soft(p, (0, -0.16, 0.005), (0.4, 0.14, 0.01), "damper", 0.0)


def sign_incident():
    """Tafel „Tage ohne Ausfall“ mit Klappziffer; Texte setzt das Spiel."""
    with model("SignIncident") as p:
        soft(p, (0, 0, 0.015), (0.62, 0.66, 0.03), "hall_leaf", 0.008)
        ringed(p, lib.rounded(rect(0, 0, 0.58, 0.62), 0.03, 3), lib.rounded(rect(0, 0, 0.556, 0.596), 0.02, 3), 0.029, 0.0312, "white")
        soft(p, (0, -0.045, 0.035), (0.2, 0.24, 0.02), "ink", 0.01)
        for s in (-1, 1):
            soft(p, (0, -0.045 + s * 0.0585, 0.0445), (0.176, 0.112, 0.008), "white", 0.004)
            p.cyl((s * 0.094, -0.045, 0.046), 0.008, 0.014, "steel", "x", seg=8, r=0.0)
        for x in (-0.27, 0.27):
            for y in (-0.29, 0.29):
                p.cyl((x, y, 0.031), 0.009, 0.004, "steel", "z", seg=8, r=0.0)


def rope_post():
    """Absperrpfosten in Messing."""
    with model("RopePost") as p:
        round_y(p, [(0.0, 0.0), (0.0, 0.16), (0.018, 0.16), (0.032, 0.13), (0.05, 0.035), (0.07, 0.022), (0.84, 0.022), (0.85, 0.034), (0.9, 0.034), (0.91, 0.022), (0.925, 0.02),
                    (0.935, 0.036), (0.96, 0.044), (0.985, 0.036), (1.0, 0.0)], "hall_gold", seg=13)


def rope():
    """Samtkordel zwischen zwei Pfosten, 1,7 m Abstand."""
    with model("Rope") as p:
        w = 1.7
        pts = []
        for i in range(15):
            t = i / 14
            x = -w / 2 + 0.06 + (w - 0.12) * t
            pts.append((x, 0.6 + 0.26 * (2 * t - 1) ** 2, 0))
        p.tube(pts, 0.024, "hall_red", seg=8)
        for s in (-1, 1):
            p.rod((s * (w / 2 - 0.09), 0.85, 0), (s * (w / 2 - 0.028), 0.875, 0), 0.028, "hall_gold", seg=10, r=0.006)


def vip_sign():
    """Aufsteller für den Absperrpfosten; Text setzt das Spiel."""
    with model("VipSign") as p:
        p.rod((0, 0.96, 0), (0, 1.06, 0), 0.01, "hall_gold", seg=8, r=0.0)
        soft(p, (0, 1.2, 0), (0.44, 0.3, 0.02), "hall_gold", 0.006)
        for turn in (0.0, math.pi):
            with p.placed(at(0, 1.2, 0, turn)) as q:
                quad_print(q, 0, 0, 0.4, 0.26, 0.0106, "ink")


# --- Poster ---------------------------------------------------------------------------------------------

def poster(name, field, draw):
    """Gerahmtes Motivationsposter 0,56 × 0,76 m: Bildfeld oben, Platz für Wort und Spruch darunter."""
    with model(name) as p:
        ringed(p, rect(0, 0, 0.56, 0.76), rect(0, 0, 0.525, 0.725), 0.0, 0.022, "hall_oak")
        quad_print(p, 0, 0, 0.53, 0.73, 0.012, "ink")
        quad_print(p, 0, 0.1, 0.45, 0.42, 0.0126, "white")
        quad_print(p, 0, 0.1, 0.438, 0.408, 0.0132, field)
        with p.placed(at(0, 0.1, 0.0138) @ FLAT) as q:
            draw(q)


def draw_growth(q):
    """Hockeyschläger-Kurve: die Zukunft ist gestrichelt."""
    for i in range(5):
        q.quads([(0, -0.13 + i * 0.06, 0.38, 0.003)], "engine", 0.0)
    stroke(q, bent2([(-0.18, -0.13), (-0.08, -0.14), (0.0, -0.12), (0.05, -0.07)]), 0.016, "white", 0.0006)
    pts = [(0.05, -0.07), (0.085, -0.01), (0.115, 0.055), (0.14, 0.12)]
    for a, b in zip(pts, pts[1:]):
        m = (a[0] + (b[0] - a[0]) * 0.72, a[1] + (b[1] - a[1]) * 0.72)
        stroke(q, [a, m], 0.016, "hall_ochre", 0.0008)
    arrow(q, (0.142, 0.125), (0.168, 0.19), 0.014, "hall_ochre", 0.001)
    dress(q, circle(0.05, -0.07, 0.016, 14), "hall_red", 0.0014)


def draw_pivot(q):
    """Pfeil, der fünfmal umdreht."""
    pts = [(-0.17, -0.165)]
    for i in range(4):
        y = -0.165 + i * 0.085
        s = 1 if i % 2 == 0 else -1
        pts += [(s * 0.12, y)]
        pts += [(s * (0.12 + 0.0425 * math.sin(math.pi * j / 6)), y + 0.0425 - 0.0425 * math.cos(math.pi * j / 6)) for j in range(1, 6)]
        pts += [(s * 0.12, y + 0.085)]
    stroke(q, pts, 0.022, "white", 0.0004)
    stroke(q, [(-0.12, 0.175), (0.02, 0.175)], 0.022, "white", 0.0004)
    arrow(q, (0.0, 0.175), (0.17, 0.175), 0.0225, "hall_ochre", 0.0008)


def draw_focus(q):
    """Zielscheibe; alle Pfeile stecken daneben."""
    for r, mat, z in ((0.13, "hall_red", 0.0002), (0.1, "white", 0.0004), (0.07, "hall_red", 0.0006), (0.04, "white", 0.0008), (0.016, "hall_red", 0.001)):
        dress(q, circle(-0.02, 0.0, r, 32), mat, z)
    for x, y, a in ((0.16, 0.13, 0.6), (0.17, -0.12, -0.5), (-0.18, 0.15, 2.4), (-0.17, -0.16, 3.6), (0.13, 0.17, 1.0)):
        d = Vector((math.cos(a), math.sin(a)))
        c = Vector((x, y))
        stroke(q, [c - d * 0.03, c + d * 0.04], 0.007, "ink", 0.0014)
        n = Vector((-d.y, d.x))
        dress(q, [tuple(c + d * 0.012), tuple(c + d * 0.03 + n * 0.017), tuple(c + d * 0.055 + n * 0.017), tuple(c + d * 0.04), tuple(c + d * 0.055 - n * 0.017), tuple(c + d * 0.03 - n * 0.017)], "hall_ochre", 0.0018)


def draw_scale(q):
    """Turm aus Grafikkarten bis zu den Wolken."""
    for i in range(9):
        w, y = 0.2, -0.185 + i * 0.036
        x = 0.012 * math.sin(i * 1.9)
        dress(q, lib.rounded(rect(x, y, w, 0.03), 0.005, 2), "ink", 0.0004)
        for s in (-1, 1):
            dress(q, circle(x + s * 0.05, y, 0.011, 12), "steel", 0.0008)
        dress(q, rect(x - 0.092, y, 0.006, 0.02), "led", 0.0008)
    for x, y, s in ((-0.13, 0.135, 1.0), (0.12, 0.09, 0.8), (0.03, 0.165, 0.7)):
        for dx, dy, r in ((-0.035, 0, 0.028), (0.0, 0.014, 0.036), (0.038, 0.0, 0.026)):
            dress(q, circle(x + dx * s, y + dy * s, r * s, 18), "white", 0.0012 + r * 0.004)
        dress(q, lib.rounded(rect(x, y - 0.014 * s, 0.12 * s, 0.028 * s), 0.013 * s, 3), "white", 0.0014)


def draw_team(q):
    """Vier Blobs schieben ein Rack den Berg hinauf."""
    dress(q, [(-0.219, -0.204), (0.219, -0.204), (0.219, 0.06), (-0.219, -0.15)], "hall_leaf", 0.0002)
    g = 0.21 / 0.438
    with q.placed(at(0.09, 0.004, 0.0006, 0, 0, math.atan(g))) as r:
        dress(r, lib.rounded(rect(0.03, 0.078, 0.09, 0.156), 0.008, 2), "ink", 0.0)
        for i in range(5):
            dress(r, rect(0.03, 0.025 + i * 0.027, 0.07, 0.017), "engine", 0.0004)
            dress(r, circle(0.055, 0.025 + i * 0.027, 0.004, 8), "led", 0.0008)
    for i, mat in enumerate(("hall_red", "hall_teal", "hall_ochre", "hall_pink")):
        x = 0.028 - i * 0.062
        y = -0.15 + (x + 0.219) * g
        pts = [(x + 0.028 * math.cos(math.tau * j / 20), y + 0.038 + 0.04 * math.sin(math.tau * j / 20)) for j in range(20)]
        dress(q, pts, mat, 0.0006 + i * 0.0003)
        for s in (0.0, 0.014):
            dress(q, circle(x + s + 0.004, y + 0.05, 0.005, 10), "white", 0.002)
            dress(q, circle(x + s + 0.006, y + 0.05, 0.0025, 8), "ink", 0.0024)
        stroke(q, [(x + 0.014, y + 0.034), (x + 0.036, y + 0.05)], 0.01, mat, 0.0018)


def posters():
    poster("PosterGrowth", "hall_navy", draw_growth)
    poster("PosterPivot", "hall_teal", draw_pivot)
    poster("PosterFocus", "seat", draw_focus)
    poster("PosterScale", "paint", draw_scale)
    poster("PosterTeam", "seat", draw_team)


def logo_panel():
    """Holzlamellen mit Lichtkante als Träger für den Firmennamen. 6,0 × 1,15 m."""
    with model("LogoPanel") as p:
        soft(p, (0, 0, 0.045), (5.92, 1.18, 0.03), "ink", 0.0)
        for x, y, w, h in ((0, 0.6, 5.96, 0.025), (0, -0.6, 5.96, 0.025), (-2.97, 0, 0.025, 1.18), (2.97, 0, 0.025, 1.18)):
            soft(p, (x, y, 0.049), (w, h, 0.03), "hall_lamp", 0.0)          # steht vor dem Träger, nicht bündig
        n = 29
        for i in range(n):
            x = -2.9 + 5.8 * (i + 0.5) / n
            soft(p, (x, 0, 0.08), (5.8 / n - 0.03, 1.15, 0.035), "hall_oak", 0.0)


# --- Kram des Vormieters --------------------------------------------------------------------------------------

def old_chair():
    """Vergessener Drehstuhl: eine Rolle fehlt, Klebeband auf dem Sitz, nur noch eine Armlehne."""
    with model("OldChair") as p:
        with p.placed(at(0, 0.0, 0, 0, 0.05, 0.09)) as q:
            for i in range(5):
                t = math.tau * i / 5
                d = Vector((math.sin(t), 0, math.cos(t)))
                q.rod(Vector((0, 0.115, 0)) + d * 0.03, Vector((0, 0.08, 0)) + d * 0.28, 0.018, "engine", seg=7, r=0.0)
                if i != 1:
                    q.cyl(tuple(d * 0.28 + Vector((0, 0.035, 0))), 0.032, 0.035, "ink", "x", seg=10, r=0.006)
            round_y(q, [(0.08, 0.0), (0.08, 0.045), (0.14, 0.03), (0.4, 0.024), (0.4, 0.0)], "engine", seg=12)
            pad(q, (0, 0.45, 0), (0.46, 0.085, 0.44), "hall_mud", 0.035)
            soft(q, (0.06, 0.4945, 0.05), (0.26, 0.003, 0.05), "steel", 0.0, (0, 0.5, 0))
            soft(q, (0.06, 0.4955, 0.05), (0.22, 0.003, 0.05), "steel", 0.0, (0, -0.4, 0))
            q.tube(bent([(0, 0.42, -0.12), (0, 0.42, -0.26), (0, 0.56, -0.29), (0, 0.78, -0.27)], 3), 0.018, "engine", seg=7)
            pad(q, (0, 0.8, -0.235), (0.4, 0.32, 0.075), "hall_mud", 0.034, (-0.12, 0, 0.03))
            q.tube(bent([(0.2, 0.42, -0.02), (0.27, 0.44, -0.02), (0.27, 0.62, -0.02)], 3), 0.012, "engine", seg=6)
            soft(q, (0.27, 0.635, 0.0), (0.055, 0.025, 0.22), "ink", 0.01)


def kettle():
    """Der Wasserkocher, der die Sicherung wirft, auf einem Hocker mit Mehrfachstecker."""
    with model("Kettle") as p:
        round_y(p, [(0.0, 0.0), (0.0, 0.082), (0.018, 0.085), (0.022, 0.0)], "ink", seg=16)
        round_y(p, [(0.022, 0.0), (0.022, 0.08), (0.05, 0.083), (0.15, 0.068), (0.19, 0.058), (0.2, 0.05), (0.205, 0.0)], "steel", seg=16)
        round_y(p, [(0.2, 0.052), (0.215, 0.046), (0.222, 0.012), (0.24, 0.012), (0.245, 0.0)], "ink", seg=12)
        p.tube(bent([(0, 0.19, -0.05), (0, 0.205, -0.1), (0, 0.15, -0.135), (0, 0.07, -0.115), (0, 0.045, -0.075)], 3), 0.012, "ink", seg=6, flat=1.3)
        p.loft([[(-0.012, 0.13, 0.06), (0.012, 0.13, 0.06), (0.0, 0.13, 0.07)], [(-0.028, 0.196, 0.045), (0.028, 0.196, 0.045), (0.0, 0.2, 0.098)]], "steel")
        soft(p, (0, 0.03, -0.095), (0.025, 0.012, 0.03), "hall_red", 0.003)


def stool():
    """Wackliger Holzhocker."""
    with model("Stool") as p:
        round_y(p, [(0.42, 0.0), (0.42, 0.15), (0.43, 0.165), (0.45, 0.165), (0.455, 0.158), (0.455, 0.0)], "wood", seg=20)
        for i in range(3):
            t = math.tau * i / 3 + 0.4
            p.rod((0.2 * math.sin(t), 0.0, 0.2 * math.cos(t)), (0.1 * math.sin(t), 0.425, 0.1 * math.cos(t)), 0.017, "wood", seg=8, r=0.0)
            u = t + math.tau / 3
            p.rod((0.155 * math.sin(t), 0.19, 0.155 * math.cos(t)), (0.155 * math.sin(u), 0.19, 0.155 * math.cos(u)), 0.01, "wood", seg=6, r=0.0)


def calendar():
    """Wandkalender des Vormieters: Gabelstapler des Monats, die Zeit blieb stehen. Texte setzt das Spiel."""
    with model("Calendar") as p:
        soft(p, (0, 0.15, 0.004), (0.36, 0.3, 0.008), "hall_ochre", 0.0)
        soft(p, (0, -0.15, 0.003), (0.36, 0.29, 0.006), "white", 0.0)
        for i in range(12):
            x = -0.154 + i * 0.028
            p.torus((x, 0.0, 0.006), 0.009, 0.0016, "ink", "x", 8, 4)
        with p.placed(at(-0.02, 0.13, 0.0086) @ FLAT) as q:                  # Gabelstapler
            dress(q, lib.rounded([(-0.09, -0.03), (0.05, -0.03), (0.05, 0.035), (-0.02, 0.035), (-0.09, 0.02)], 0.012, 3), "hall_red", 0.0002)
            stroke(q, [(-0.05, 0.02), (-0.045, 0.09), (0.03, 0.09), (0.045, 0.03)], 0.007, "ink", 0.0004)
            stroke(q, [(0.066, -0.05), (0.066, 0.105)], 0.009, "ink", 0.0004)
            stroke(q, [(0.066, -0.045), (0.13, -0.045)], 0.007, "ink", 0.0006)
            dress(q, rect(0.1, -0.012, 0.055, 0.055), "hall_oak", 0.0004)
            for x in (-0.058, 0.03):
                dress(q, circle(x, -0.036, 0.021, 16), "ink", 0.0006)
                dress(q, circle(x, -0.036, 0.009, 12), "steel", 0.0008)
        for r in range(5):
            p.quads([(-0.135 + i * 0.045, -0.115 - r * 0.036, 0.036, 0.028) for i in range(7) if not (r == 4 and i > 2)], "lining", 0.0064)
        with p.placed(at(0, -0.15, 0.0068) @ FLAT) as q:                           # durchgestrichene Tage, ein Kreis
            for i in range(9):
                x, y = -0.135 + (i % 7) * 0.045, 0.035 - (i // 7) * 0.036
                stroke(q, [(x - 0.012, y - 0.01), (x + 0.012, y + 0.01)], 0.004, "hall_red", 0.0)
            ring = [(-0.045 + 0.024 * math.cos(math.tau * i / 16), -0.001 + 0.02 * math.sin(math.tau * i / 16)) for i in range(17)]
            stroke(q, ring, 0.005, "hall_red", 0.0002)


def dead_plant():
    """Vertrocknete Büropflanze."""
    with model("DeadPlant") as p:
        y = pot(p, "white", 0.14, 0.22, seg=18)
        for i in range(8):
            t = i * 2.4
            d = Vector((math.sin(t), 0, math.cos(t)))
            h = 0.3 + 0.06 * (i % 3)
            tipv = Vector((0, y + h, 0)) + d * 0.1
            p.tube(bent([(0.02 * d.x, y, 0.02 * d.z), Vector((0, y + h * 0.7, 0)) + d * 0.03, tipv], 3), 0.005, "hall_mud", seg=4)
            leaf(p, tipv, t, -0.4, 0.24, 0.07, 1.0, "hall_mud", 3, 0.5, 0.7)
        for x, z, yaw in ((0.22, 0.08, 0.6), (-0.2, 0.15, 2.6), (0.05, 0.27, 4.2)):
            leaf(p, (x, 0.012, z), yaw, 0.12, 0.15, 0.06, 0.2, "hall_mud", 3, 0.3, 0.7)


def old_phone():
    """Telefon auf dem Boden, Hörer daneben: Der Makler ist noch dran."""
    with model("OldPhone") as p:
        p.merge(lib.prism([(-0.1, 0.0), (0.1, 0.0), (0.095, 0.03), (-0.06, 0.09), (-0.1, 0.09)], Z, Y, X, -0.1, 0.1), "seat")
        with p.placed(at(0, 0.0595, 0.0175, 0, 0.369)) as q:
            q.quads_xz([(-0.04 + i * 0.04, -0.03 + j * 0.028, 0.026, 0.018) for i in range(3) for j in range(4)], "ink", 0.0012)
        with p.placed(at(0.26, 0.022, 0.05, 0.7)) as q:
            q.tube(bent([(-0.1, 0.0, 0), (-0.06, 0.028, 0), (0.06, 0.028, 0), (0.1, 0.0, 0)], 4), 0.016, "seat", seg=8)
            for x in (-0.1, 0.1):
                q.cyl((x, 0.0, 0), 0.03, 0.03, "seat", "y", seg=12, r=0.006)
        coil = [(0.1, 0.02, 0.0)]
        for i in range(60):
            t = i / 60
            coil.append((0.1 + 0.09 * t, 0.016 + 0.01 * math.cos(i * 1.4), 0.09 * math.sin(t * 3.0) + 0.01 * math.sin(i * 1.4)))
        p.tube(coil, 0.0035, "ink", seg=4)


def cartons():
    """Umzugskartons, einer offen mit Kabelsalat und Schreibtischlampe."""
    with model("Cartons") as p:
        def box(xf, s, open_=False):
            with p.placed(xf) as q:
                if not open_:
                    soft(q, (0, s[1] / 2, 0), s, "card", 0.006)
                    q.box((0, s[1] / 2, 0), (0.055, s[1] + 0.002, s[2] + 0.002), "tape", 0.0)
                else:
                    t = 0.008
                    for a, sx, sz in (((0, s[2] / 2), s[0], t), ((0, -s[2] / 2), s[0], t), ((s[0] / 2, 0), t, s[2]), ((-s[0] / 2, 0), t, s[2])):
                        q.box((a[0], s[1] / 2, a[1]), (sx, s[1], sz), "card", 0.0)
                    q.box((0, s[1] * 0.6, 0), (s[0] - t, 0.01, s[2] - t), "wood", 0.0)
                    for turn, w, off in ((0, s[0], s[2]), (math.pi, s[0], s[2]), (math.pi / 2, s[2], s[0]), (-math.pi / 2, s[2], s[0])):
                        with q.placed(at(0, s[1], 0, turn)) as f, f.placed(at(0, 0, off / 2, 0, 0.9)) as g:
                            g.box((0, 0.002, 0.085), (w - 0.01, 0.006, 0.17), "card", 0.0)
                    q.quads([(0.0, s[1] * 0.5, 0.16, 0.05)], "white", s[2] / 2 + 0.0046)
        box(at(-0.24, 0, 0, 0.08), (0.56, 0.42, 0.42))
        box(at(-0.22, 0.42, 0.01, -0.14), (0.5, 0.34, 0.38))
        box(at(0.34, 0, 0.06, -0.2), (0.46, 0.4, 0.4), True)
        with p.placed(at(0.34, 0.24, 0.06, -0.2)) as q:
            for i, mat in enumerate(("hall_navy", "blink", "ink")):
                ring = bent([(0.13 * math.cos(t + i) - 0.05, 0.06 + 0.03 * i + 0.03 * math.sin(3 * t), 0.1 * math.sin(t + i)) for t in [math.tau * j / 8 for j in range(9)]], 2)
                q.tube(ring, 0.011, mat, seg=5)
            q.tube(bent([(0.12, 0.0, -0.06), (0.13, 0.24, -0.08), (0.1, 0.42, -0.05), (0.02, 0.5, 0.02)], 3), 0.009, "steel", seg=6)
            with q.placed(at(0.0, 0.49, 0.03, 0.5, 0.9)) as l:
                l.turned([(-0.05, 0.02), (0.0, 0.03), (0.07, 0.075), (0.07, 0.068), (0.0, 0.02), (-0.05, 0.0)], "hall_teal", (0, 0, 0), "z", 14)


def folding_table():
    """Klapptisch der ersten Wochen mit Filterkaffeemaschine und Pappbechern. 1,2 × 0,6 m."""
    with model("FoldingTable") as p:
        soft(p, (0, 0.725, 0), (1.22, 0.04, 0.62), "white", 0.014)
        for s in (-1, 1):
            for z in (-0.25, 0.25):
                p.rod((s * 0.52, 0.0, z), (s * 0.44, 0.705, z), 0.014, "engine", seg=8, r=0.0)
            p.rod((s * 0.5, 0.18, -0.25), (s * 0.5, 0.18, 0.25), 0.011, "engine", seg=6, r=0.0)
            p.rod((s * 0.47, 0.45, 0.0), (0.0, 0.7, 0.0), 0.009, "engine", seg=6, r=0.0)
        with p.placed(at(-0.34, 0.745, -0.06)) as q:                         # Filtermaschine
            soft(q, (0, 0.02, 0), (0.2, 0.04, 0.26), "ink", 0.01)
            soft(q, (0, 0.17, -0.085), (0.19, 0.3, 0.09), "ink", 0.012)
            soft(q, (0, 0.29, 0.02), (0.19, 0.09, 0.24), "ink", 0.014)
            round_y(q, [(0.045, 0.0), (0.045, 0.06), (0.1, 0.072), (0.14, 0.055), (0.14, 0.0)], "bark", (0, 0, 0.045), 16)
            round_y(q, [(0.042, 0.063), (0.1, 0.077), (0.17, 0.058), (0.185, 0.064)], "hall_glass", (0, 0, 0.045), 18)
            q.tube([(0.066, 0.15, 0.06), (0.11, 0.15, 0.075), (0.11, 0.07, 0.075), (0.075, 0.065, 0.06)], 0.007, "ink", seg=6)
            q.box((0.05, 0.02, 0.131), (0.03, 0.016, 0.004), "rear", 0.0)
        round_y(p, [(0.0, 0.0), (0.0, 0.034), (0.1, 0.028), (0.1, 0.0)], "card", (0.0, 0.745, -0.12), 12)       # Becherstapel, kopfüber
        for i in range(4):
            round_y(p, [(0.0, 0.0), (0.0, 0.0375), (0.008, 0.0375), (0.008, 0.0)], "white", (0.0, 0.747 + i * 0.016, -0.12), 12)
        for x, z in ((0.1, 0.08), (0.02, 0.17)):
            round_y(p, [(0.0, 0.0), (0.0, 0.028), (0.085, 0.036), (0.088, 0.036), (0.085, 0.032), (0.07, 0.031), (0.07, 0.0)], "card", (x, 0.745, z), 12)


ALL = [coat_rail, ear_dispenser, suppression, sign_volt, sign_incident, rope_post, rope, vip_sign, posters, logo_panel,
       old_chair, kettle, stool, calendar, dead_plant, old_phone, cartons, folding_table]
