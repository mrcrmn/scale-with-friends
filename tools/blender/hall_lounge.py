"""Pausenecke der Halle: Küche, Kaffee, Snacks, Sitzsäcke, Kicker, Telefonzelle, Trophäen, Pflanzen."""

import math

import bmesh
from mathutils import Matrix, Vector

import hall_kit as k
import swf_lib as lib
from hall_kit import arrow, at, bent, blobby, book, can, dress, leaf, model, mug, pad, pot, quad_print, round_y, shell, soft, stroke
from swf_lib import X, Y, Z, cut
from tech_parts import block, circle, rect, slab, soften


# --- Küche --------------------------------------------------------------------------------------

def kitchen():
    """Küchenzeile 2,4 m: Schubladen, Spüle, Kühlschrank mit Zetteln, Fliesen, Regal mit Tassen."""
    with model("Kitchen") as p:
        d = 0.3                                                            # halbe Korpustiefe
        soft(p, (0, 0.05, -0.03), (2.36, 0.1, 0.5), "ink", 0.0)
        soft(p, (0, 0.48, -0.02), (2.4, 0.77, 0.54), "white", 0.004)
        top = block((2.44, 0.036, 0.64), "hall_oak", (0, 0.884, 0.0), 0.0)
        cut(top, block((0.5, 0.2, 0.36), "hall_oak", (0.3, 0.88, 0.02), 0.05, 2), "DIFFERENCE")
        soften(top, 0.006, 1)
        p.skin([top])
        # Spülbecken
        ring = lib.rounded(rect(0.3, 0.02, 0.52, 0.38), 0.06, 3)
        hole = lib.rounded(rect(0.3, 0.02, 0.48, 0.34), 0.05, 3)
        for a, b, y0, y1 in ((ring, hole, 0.905, 0.905), (hole, hole, 0.905, 0.76)):
            band(p, a, b, y0, y1, "steel")
        p.merge(lib.prism(hole, X, Z, Y, 0.755, 0.762), "steel")
        p.cyl((0.3, 0.764, 0.02), 0.025, 0.004, "ink", "y", seg=12, r=0.0)
        round_y(p, [(0.9, 0.0), (0.9, 0.028), (0.93, 0.024), (0.935, 0.0)], "steel", (0.3, 0.0, -0.21), 14)
        p.tube(bent([(0.3, 0.92, -0.21), (0.3, 1.12, -0.21), (0.3, 1.2, -0.15), (0.3, 1.18, -0.07), (0.3, 1.12, -0.045)], 3), 0.013, "steel", seg=7)
        p.rod((0.315, 0.95, -0.2), (0.38, 0.985, -0.19), 0.008, "steel", seg=7, r=0.0)
        # Fronten von links: Schubladen, Tür, Spülenschrank, Kühlschrank
        z = 0.253
        for j, (y, h) in enumerate(((0.79, 0.13), (0.62, 0.19), (0.31, 0.41))):
            soft(p, (-0.9, y, z), (0.585, h - 0.008, 0.02), "tint", 0.005)
            soft(p, (-0.9, y + h * 0.5 - 0.035, z + 0.022), (0.2, 0.013, 0.024), "hall_gold", 0.0)
        for x, s in ((-0.3, 1), (0.3, -1)):
            soft(p, (x, 0.48, z), (0.585, 0.75, 0.02), "tint", 0.005)
            soft(p, (x + s * 0.24, 0.72, z + 0.022), (0.013, 0.2, 0.024), "hall_gold", 0.0)
        soft(p, (0.9, 0.48, z + 0.008), (0.585, 0.755, 0.036), "steel", 0.014)
        soft(p, (0.66, 0.6, z + 0.045), (0.02, 0.34, 0.022), "ink", 0.006)
        for s in (0.42, 0.78):
            soft(p, (0.66, s, z + 0.03), (0.02, 0.02, 0.03), "ink", 0.0)
        for x, y, w, h, mat, roll in ((0.93, 0.66, 0.15, 0.19, "white", 0.05), (1.08, 0.72, 0.08, 0.08, "hall_ochre", -0.1), (0.8, 0.45, 0.11, 0.08, "hall_pink", 0.08), (1.04, 0.47, 0.13, 0.16, "paint", -0.04)):
            with p.placed(at(x, y, z + 0.0275, 0, 0, roll)) as q:
                q.quads([(0, 0, w, h)], mat, 0.0)
                q.quads([(0, h * 0.24 - i * h * 0.17, w * (0.74 - 0.14 * (i % 2)), 0.006) for i in range(4)], "ink", 0.0006)
                q.cyl((0, h * 0.42, 0.004), 0.011, 0.008, "hall_red", "z", seg=7, r=0.0)
        # Geschirrtuch an der Spüle
        p.rod((0.12, 0.825, z + 0.035), (0.44, 0.825, z + 0.035), 0.006, "steel", seg=6, r=0.0)
        towel = lambda u, v: (0.2 + u * 0.2, 0.835 - 0.3 * v, z + 0.045 + 0.006 * math.sin(u * 9.0 + v * 2.0))
        shell(p, towel, 5, 3, 0.006, "white")
        for v in (0.7, 0.8):
            shell(p, lambda u, w, v=v: (0.199 + u * 0.202, 0.835 - 0.3 * (v + w * 0.05), z + 0.0455 + 0.006 * math.sin(u * 9.0 + v * 2.0)), 5, 1, 0.009, "hall_red")
        # Fliesenspiegel
        soft(p, (0, 1.165, -0.31), (2.44, 0.53, 0.02), "lining", 0.0)
        tiles = []
        for j in range(5):
            off = 0.0 if j % 2 else 0.122
            for i in range(11):
                x0, x1 = max(-1.216, -1.216 + i * 0.2432 - off), min(1.216, -1.216 + (i + 1) * 0.2432 - off)
                if x1 - x0 > 0.02:
                    tiles.append(((x0 + x1) / 2, 0.957 + j * 0.105, x1 - x0 - 0.008, 0.097))
        for x, y, w, h in tiles:
            tile(p, x, y, w, h, -0.3, "white")
        # Regal mit Tassen, Gläsern und Hängepflanze
        soft(p, (-0.05, 1.62, -0.2), (2.0, 0.03, 0.22), "hall_oak", 0.007)
        for x in (-0.85, 0.75):
            p.tube([(x, 1.6, -0.11), (x, 1.6, -0.31), (x, 1.45, -0.31)], 0.008, "ink", seg=6)
        for i, mat in enumerate(("hall_red", "white", "hall_ochre", "hall_navy", "white")):
            mug(p, (-0.95 + i * 0.125, 1.635, -0.2 + 0.02 * (i % 2)), mat, 0.9 + 0.5 * (i % 3), "ink")
        for x, h, fill, lid in ((-0.2, 0.19, "bark", "hall_oak"), (-0.06, 0.15, "hall_ochre", "hall_oak"), (0.08, 0.22, "white", "hall_oak")):
            round_y(p, [(0.0, 0.0), (0.0, 0.048), (h * 0.75, 0.048), (h * 0.75, 0.0)], fill, (x, 1.637, -0.2), 10)
            round_y(p, [(h * 0.76, 0.05), (h, 0.05), (h, 0.0)], "enclosure", (x, 1.637, -0.2), 10)
            round_y(p, [(h, 0.0), (h, 0.053), (h + 0.02, 0.053), (h + 0.02, 0.0)], lid, (x, 1.637, -0.2), 10)
        with p.placed(at(0.68, 1.635, -0.19)) as q:
            y = pot(q, "white", 0.075, 0.12, seg=12)
            for i in range(6):
                t = -1.2 + i * 0.48
                pts = bent([(0, y, 0), (0.07 * math.sin(t), y + 0.03, 0.06 * math.cos(t)), (0.12 * math.sin(t) + 0.02 * i, y - 0.08, 0.1), (0.13 * math.sin(t) + 0.02 * i, y - 0.24 - 0.07 * (i % 3), 0.11)], 3)
                q.tube(pts, 0.004, "hall_leaf", seg=3)
                for n, v in enumerate(pts[2:]):
                    leaf(q, v, t + (1.3 if n % 2 else -1.3), 0.1, 0.1, 0.08, 1.1, "hall_leaf2" if n % 3 == 0 else "hall_leaf", 2, 0.15, 0.7)


def band(p, a, b, y0, y1, mat):
    """Streifen zwischen zwei Umrissen (x, z), nach innen bzw. oben sichtbar."""
    bm = bmesh.new()
    lo = [bm.verts.new((v[0], y0, v[1])) for v in a]
    hi = [bm.verts.new((v[0], y1, v[1])) for v in b]
    n = len(a)
    mid = Vector((sum(v[0] for v in b) / n, y0 + 1.0 if y0 == y1 else (y0 + y1) / 2, sum(v[1] for v in b) / n))
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
        f.normal_update()
        if f.normal.dot(mid - f.calc_center_median()) < 0:
            f.normal_flip()
    p.merge(bm, mat)


def tile(p, x, y, w, h, z, mat, t=0.006, e=0.006):
    """Fliese: Fläche mit vier schrägen Rändern (10 Dreiecke)."""
    bm = bmesh.new()
    lo = [bm.verts.new((*v, z)) for v in rect(x, y, w, h)]
    hi = [bm.verts.new((*v, z + t)) for v in rect(x, y, w - e * 2, h - e * 2)]
    bm.faces.new(hi)
    for i in range(4):
        bm.faces.new((lo[i], lo[(i + 1) % 4], hi[(i + 1) % 4], hi[i]))
    p.merge(bm, mat)


def coffee_machine():
    """Kaffeevollautomat mit Bohnenbehälter, Anzeige und Tasse. 0,36 × 0,45 × 0,46 m."""
    with model("CoffeeMachine") as p:
        # Gehäuse mit Ausgabenische
        body = slab([(-0.21, 0.0), (0.2, 0.0), (0.2, 0.05), (0.07, 0.06), (0.07, 0.235), (0.19, 0.25), (0.19, 0.37), (-0.21, 0.37)], "ink", Z, Y, X, -0.17, 0.17, 0.018, 3)
        soften(body, 0.009, 1)
        p.skin([body])
        for s in (-1, 1):
            soft(p, (s * 0.174, 0.2, -0.05), (0.012, 0.33, 0.28), "steel", 0.004)
        soft(p, (0, 0.058, 0.13), (0.28, 0.012, 0.13), "steel", 0.004)
        p.quads_xz([(-0.12 + i * 0.03, 0.13, 0.016, 0.1) for i in range(9)], "ink", 0.0645)
        soft(p, (0, 0.205, 0.125), (0.07, 0.07, 0.075), "steel", 0.012)
        for x in (-0.018, 0.018):
            p.cyl((x, 0.16, 0.135), 0.008, 0.03, "ink", "y", seg=8, r=0.0)
        mug(p, (0, 0.064, 0.13), "white", 1.9)
        # Anzeige (Bild setzt das Spiel), Drehregler, Dampfrohr
        soft(p, (-0.035, 0.31, 0.19), (0.19, 0.095, 0.012), "steel", 0.004)
        quad_print(p, -0.035, 0.31, 0.172, 0.077, 0.1965, "hall_screen")
        p.cyl((0.115, 0.31, 0.198), 0.028, 0.03, "steel", "z", seg=14, r=0.004)
        p.cyl((0.115, 0.31, 0.2145), 0.014, 0.004, "led", "z", seg=12, r=0.0)
        p.tube([(0.13, 0.24, 0.12), (0.145, 0.2, 0.16), (0.15, 0.1, 0.175)], 0.007, "steel", seg=7)
        # Bohnen
        round_y(p, [(0.37, 0.0), (0.37, 0.085), (0.4, 0.1), (0.4, 0.0)], "ink", (0, 0, -0.06), 18)
        for i in range(12):
            t = i * 2.4
            r = 0.024 * math.sqrt(i)
            blobby(p, (r * math.sin(t), 0.412 + 0.018 * (i % 3 == 0), -0.06 + r * math.cos(t)), (0.034, 0.02, 0.024), "bark", 1.0, 6, 3, rot=(0, t, 0.3))
        round_y(p, [(0.395, 0.103), (0.5, 0.118), (0.505, 0.112), (0.4, 0.097)], "hall_glass", (0, 0, -0.06), 20)
        round_y(p, [(0.5, 0.0), (0.5, 0.122), (0.512, 0.122), (0.52, 0.11), (0.522, 0.03), (0.545, 0.022), (0.55, 0.0)], "steel", (0, 0, -0.06), 18)


def cereal():
    """Drei Müsli-Spender mit Drehgriff auf einem Gestell. 0,62 × 0,28 × 0,55 m."""
    with model("Cereal") as p:
        soft(p, (0, 0.012, 0), (0.64, 0.024, 0.26), "hall_oak", 0.006)
        soft(p, (0, 0.28, -0.1), (0.62, 0.5, 0.02), "white", 0.006)
        for i, (mat, shape) in enumerate((("hall_ochre", "ring"), ("hall_red", "ball"), ("bark", "flake"))):
            x = -0.205 + i * 0.205
            round_y(p, [(0.25, 0.082), (0.5, 0.082)], "hall_glass", (x, 0, 0), 14)
            # Füllung: Hügel aus Flocken
            level = 0.12 + 0.05 * i
            round_y(p, [(0.255, 0.0), (0.255, 0.075), (0.255 + level, 0.075), (0.27 + level, 0.04), (0.275 + level, 0.0)], mat, (x, 0, 0), 12)
            for j in range(7):
                t = j * 2.4
                r = 0.025 * math.sqrt(j)
                c = (x + r * math.sin(t), 0.27 + level + 0.006 * (j % 3), r * math.cos(t))
                blobby(p, c, (0.026, 0.02, 0.026) if shape == "ball" else (0.034, 0.012, 0.028), mat, 0.9, 5, 3, rot=(t, t, 0.3))
            round_y(p, [(0.5, 0.0), (0.5, 0.088), (0.52, 0.088), (0.53, 0.07), (0.53, 0.0)], "white", (x, 0, 0), 14)
            round_y(p, [(0.17, 0.03), (0.2, 0.034), (0.235, 0.078), (0.255, 0.086), (0.255, 0.0)], "white", (x, 0, 0), 14)
            p.cyl((x, 0.215, 0.07), 0.013, 0.05, "steel", "z", seg=8, r=0.0)
            for t in (0.4, 0.4 + math.pi / 2):
                p.box((x, 0.215, 0.1), (0.07, 0.016, 0.018), mat, 0.0, rot=(0, 0, t))
            round_y(p, [(0.0, 0.0), (0.0, 0.03), (0.012, 0.034), (0.055, 0.062), (0.055, 0.056), (0.02, 0.03), (0.02, 0.0)], "white", (x, 0.024, 0.045), 11)


def fruit():
    """Obstschale: „Unlimited PTO“ aus Birnen, Mandarinen und Orangen; Schild beschriftet das Spiel."""
    with model("FruitBowl") as p:
        round_y(p, [(0.0, 0.0), (0.0, 0.07), (0.01, 0.075), (0.035, 0.1), (0.095, 0.165), (0.1, 0.165), (0.1, 0.157), (0.045, 0.09), (0.035, 0.0)], "hall_teal", seg=18)
        for i, (r, t, y) in enumerate(((0.075, 0.2, 0.085), (0.08, 1.8, 0.09), (0.075, 3.3, 0.085), (0.08, 4.9, 0.088), (0.01, 0, 0.15))):
            c = (r * math.sin(t), y, r * math.cos(t))
            if i % 2 == 0:
                blobby(p, c, (0.085, 0.08, 0.085), "blink", 1.0, 10, 6)
                p.cyl((c[0], c[1] + 0.041, c[2]), 0.006, 0.006, "hall_leaf", "y", seg=6, r=0.0)
            else:
                def pear(v):
                    f = 1.0 - 0.38 * lib.smooth((v.y + 0.02) / 0.06)
                    return Vector((v.x * f, v.y, v.z * f))
                with p.placed(at(*c, t, 0.75)) as q:
                    blobby(q, (0, 0, 0), (0.08, 0.12, 0.08), "hall_lime", 1.0, 10, 7, pear)
                    q.rod((0, 0.055, 0), (0.006, 0.078, 0.004), 0.0035, "bark", seg=5, r=0.0)
        for i in range(3):                                                  # Bananen für den Maßstab
            def bow(v):
                return Vector((v.x, v.y + 5.2 * v.x * v.x, v.z))
            with p.placed(at(0.01, 0.145 + 0.008 * i, 0.045 - 0.03 * i, 0.3 + 0.12 * i, 0, 0.12)) as q:
                blobby(q, (0, 0, 0), (0.2, 0.034, 0.034), "damper", 0.8, 6, 8, lambda v: bow(Vector((v.x, v.y, v.z))))
                q.rod((-0.092, 0.042, 0), (-0.108, 0.064, 0), 0.006, "bark", seg=5, r=0.0)
        with p.placed(at(-0.04, 0.0, 0.215, 0.12, -0.28)) as q:              # Aufsteller
            soft(q, (0, 0.04, 0), (0.17, 0.08, 0.006), "white", 0.0)


def water_cooler():
    """Wasserspender mit umgedrehter Flasche. 0,34 × 0,34 × 1,32 m."""
    with model("WaterCooler") as p:
        soft(p, (0, 0.48, 0), (0.34, 0.92, 0.33), "white", 0.03)
        soft(p, (0, 0.025, 0), (0.3, 0.05, 0.29), "ink", 0.0)
        soft(p, (0, 0.75, 0.155), (0.25, 0.24, 0.03), "hall_navy", 0.012)
        for x, mat in ((-0.06, "paint"), (0.06, "hall_red")):
            soft(p, (x, 0.815, 0.19), (0.03, 0.035, 0.05), "white", 0.008)
            soft(p, (x, 0.842, 0.2), (0.034, 0.014, 0.03), mat, 0.004)
        soft(p, (0, 0.645, 0.19), (0.22, 0.02, 0.09), "engine", 0.006)
        p.quads_xz([(-0.08 + i * 0.02, 0.195, 0.01, 0.06) for i in range(9)], "ink", 0.6555)
        soft(p, (0, 0.33, 0.166), (0.27, 0.46, 0.012), "lining", 0.005)
        round_y(p, [(0.935, 0.0), (0.935, 0.12), (0.955, 0.11), (0.965, 0.05), (0.965, 0.0)], "ink", seg=16)
        # Flasche: Wasser innen, Hülle darum
        round_y(p, [(0.96, 0.0), (0.96, 0.03), (1.0, 0.035), (1.04, 0.12), (1.06, 0.128), (1.25, 0.128), (1.251, 0.0)], "hall_water", seg=16)
        round_y(p, [(0.965, 0.034), (1.0, 0.04), (1.035, 0.126), (1.06, 0.135), (1.12, 0.135), (1.13, 0.129), (1.15, 0.129), (1.16, 0.135), (1.24, 0.135), (1.25, 0.129),
                    (1.27, 0.129), (1.28, 0.135), (1.34, 0.135), (1.37, 0.115), (1.375, 0.0)], "hall_glass", seg=16)
        p.cyl((0.205, 0.72, 0.02), 0.036, 0.3, "white", "y", seg=12, r=0.0)     # Becherspender
        for i in range(3):
            p.cyl((0.205, 0.565 - i * 0.014, 0.02), 0.032 - 0.002 * i, 0.012, "enclosure", "y", seg=10, r=0.0)


def vending():
    """Snack-Automat mit Glasfront, fünf Etagen und Tastenfeld. 0,95 × 0,78 × 1,85 m."""
    with model("Vending") as p:
        case = block((0.95, 1.79, 0.76), "tint", (0, 0.955, 0), 0.0)
        cut(case, block((0.62, 1.12, 0.5), "ink", (-0.12, 1.08, 0.2), 0.0), "DIFFERENCE")
        cut(case, block((0.56, 0.17, 0.3), "ink", (-0.12, 0.3, 0.3), 0.02, 1), "DIFFERENCE")
        soften(case, 0.016, 1)
        p.skin([case])
        for x in (-0.38, 0.38):
            for z in (-0.28, 0.28):
                p.cyl((x, 0.03, z), 0.035, 0.06, "ink", "y", seg=10, r=0.0)
        # Leuchtblende oben, Text setzt das Spiel
        soft(p, (0, 1.75, 0.372), (0.86, 0.14, 0.03), "light", 0.008)
        soft(p, (-0.12, 1.62, 0.02), (0.6, 0.015, 0.06), "light", 0.0)
        kinds = (("hall_red", "bag"), ("hall_ochre", "bar"), ("hall_teal", "can"), ("hall_pink", "bag"), ("hall_lime", "can"), ("hall_navy", "bar"), ("blink", "bag"))
        for j in range(5):
            y = 0.545 + j * 0.214
            soft(p, (-0.12, y, 0.14), (0.61, 0.014, 0.36), "enclosure", 0.0)
            soft(p, (-0.12, y - 0.004, 0.325), (0.61, 0.03, 0.01), "white", 0.0)
            for i in range(5):
                x = -0.36 + i * 0.12
                mat, kind = kinds[(i * 3 + j * 2) % 7]
                p.quads([(x, y - 0.004, 0.035, 0.018)], "ink", 0.3305)
                for n in range(2):
                    z = 0.27 - n * 0.1
                    if (i + j * 2) % 9 == 4 and n == 0:
                        continue                                            # hier war schon jemand
                    if n and kind != "can":                                 # hintere Reihe: nur ein Klotz
                        p.box((x, y + 0.07, z), (0.085, 0.12, 0.035), mat, 0.0)
                    elif kind == "bag":
                        with p.placed(at(x, y + 0.075, z)) as q:
                            blobby(q, (0, 0, 0), (0.1, 0.13, 0.05), mat, 0.55, 8, 4)
                            q.quads([(0, 0.0, 0.05, 0.035)], "white", 0.0255)
                    elif kind == "bar":
                        soft(p, (x, y + 0.055, z), (0.075, 0.1, 0.03), mat, 0.006)
                        p.quads([(x, y + 0.055, 0.05, 0.02)], "white", z + 0.0156)
                    elif n == 0:
                        can(p, (x, y + 0.007, z), mat)
                    else:
                        p.cyl((x, y + 0.07, z), 0.03, 0.125, mat, "y", seg=6, r=0.0)
        frame = lib.rounded(rect(-0.12, 1.08, 0.66, 1.16), 0.02, 2)
        ringed(p, frame, lib.inset(frame, 0.032), 0.372, 0.392, "ink")
        p.quads([(-0.12, 1.08, 0.61, 1.11)], "hall_glass", 0.383)
        # Tastenfeld, Münzschlitz, Kartenleser
        soft(p, (0.345, 1.18, 0.385), (0.17, 0.56, 0.02), "ink", 0.008)
        quad_print(p, 0.345, 1.395, 0.13, 0.055, 0.3956, "hall_screen")
        p.quads([(0.3 + i * 0.045, 1.3 - j * 0.045, 0.034, 0.034) for i in range(3) for j in range(4)], "enclosure", 0.3956)
        soft(p, (0.345, 1.065, 0.4), (0.09, 0.05, 0.02), "steel", 0.005)
        p.quads([(0.345, 1.065, 0.05, 0.006)], "ink", 0.4106)
        soft(p, (0.345, 0.965, 0.402), (0.1, 0.075, 0.02), "hall_navy", 0.006)
        p.quads([(0.345, 0.965, 0.06, 0.008)], "led", 0.4126)
        # Klappe unten
        with p.placed(at(-0.12, 0.385, 0.372, 0, 0.16)) as q:
            soft(q, (0, -0.075, 0), (0.53, 0.14, 0.012), "engine", 0.004)
            soft(q, (0, -0.125, 0.012), (0.24, 0.016, 0.016), "steel", 0.004)


def ringed(p, outer, inner, z0, z1, mat):
    """Flacher Rahmen zwischen zwei Umrissen in der x-y-Ebene."""
    bm = bmesh.new()
    n = len(outer)
    a0 = [bm.verts.new((*v, z0)) for v in outer]
    a1 = [bm.verts.new((*v, z1)) for v in outer]
    b0 = [bm.verts.new((*v, z0)) for v in inner]
    b1 = [bm.verts.new((*v, z1)) for v in inner]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a1[i], a1[j], b1[j], b1[i]))
        bm.faces.new((a0[i], a0[j], a1[j], a1[i]))
        bm.faces.new((b1[i], b1[j], b0[j], b0[i]))
    p.merge(bm, mat)


# --- Sitzecke -----------------------------------------------------------------------------------

def beanbag():
    """Sitzsack mit Mulde, Nähten und Griff."""
    nu, nv, e = 20, 10, 0.82

    def form(v):
        t = v.y / 0.72 + 0.5                                                 # 0 unten, 1 oben
        back = max(0.0, -v.z / 0.45)
        f = 1.0 + 0.1 * math.sin(t * 9.0) * (1 - t)
        dent = math.exp(-((v.x / 0.27) ** 2 + ((v.z - 0.1) / 0.26) ** 2))
        y = v.y + 0.12 * back * t - (0.27 * dent if t > 0.45 else 0.0)
        return Vector((v.x * f, max(-0.31, y), v.z * f - 0.06 * t))
    with model("Beanbag") as p:
        blobby(p, (0, 0.31, 0), (0.98, 0.72, 0.98), "tint", e, nu, nv, form)

        def on_skin(i, j):                                                  # Eckpunkt des Netzes: Längsbahn i, Höhe j
            sp = lambda v: math.copysign(abs(v) ** e, v)
            t, a = -math.pi / 2 + math.pi * j / nv, math.tau * i / nu
            return form(Vector((sp(math.cos(t)) * sp(math.cos(a)) * 0.49, sp(math.sin(t)) * 0.36, sp(math.cos(t)) * sp(math.sin(a)) * 0.49))) + Vector((0, 0.31, 0))
        for i in (3, 7, 13, 17):                                    # Keder entlang der Bahnen
            p.tube([on_skin(i, j) for j in range(2, nv)] + [on_skin(0, nv)], 0.009, "hall_felt", seg=4)
        a, b = on_skin(14, nv - 2), on_skin(16, nv - 2)                      # Griff oben hinten
        up = Vector((0, 0.075, -0.03))
        p.tube(bent([a, a + up, b + up, b], 2), 0.013, "hall_felt", seg=5)


def drum():
    """Kabeltrommel als Couchtisch."""
    with model("CableDrum") as p:
        planks(p, 0.44, 0.018, 0.062, 6, "wood", 0.0)
        planks(p, 0.44, 0.438, 0.482, 6, "hall_oak", 0.005)
        round_y(p, [(0.418, 0.0), (0.418, 0.36), (0.438, 0.36)], "wood", seg=16)
        prof = [(0.06, 0.0), (0.06, 0.2)]
        for i in range(6):
            y = 0.075 + i * 0.058
            prof += [(y, 0.232), (y + 0.017, 0.255), (y + 0.041, 0.255)]
        round_y(p, prof + [(0.425, 0.23), (0.425, 0.0)], "hall_navy", seg=18)
        p.tube(bent([(0.1, 0.4, 0.23), (0.2, 0.39, 0.2), (0.26, 0.3, 0.16), (0.3, 0.1, 0.22), (0.38, 0.018, 0.3), (0.5, 0.018, 0.28)], 3), 0.018, "hall_navy", seg=6)
        round_y(p, [(0.482, 0.0), (0.482, 0.055), (0.486, 0.05), (0.486, 0.03), (0.478, 0.028), (0.478, 0.0)], "steel", seg=16)
        for i in range(4):
            t = math.tau * i / 4 + 0.5
            p.cyl((0.2 * math.sin(t), 0.486, 0.2 * math.cos(t)), 0.015, 0.01, "steel", "y", seg=6, r=0.0)


def planks(p, r, y0, y1, n, mat, edge, gap=0.006):
    """Runde Holzscheibe aus n Brettern."""
    w = 2 * r / n
    for i in range(n):
        x0, x1 = -r + i * w + gap / 2, -r + (i + 1) * w - gap / 2
        pts = []
        for m in range(4):
            x = x0 + (x1 - x0) * m / 3
            pts.append((x, math.sqrt(max(0.0, r * r - x * x))))
        shape = [(a, b) for a, b in pts] + [(a, -b) for a, b in reversed(pts)]
        ob = slab(shape, mat, X, Z, Y, y0, y1)
        if edge:
            soften(ob, edge, 1)
        p.skin([ob])


def rug():
    """Runder Teppich mit Ringen, Fransenkante und einem Loch in der Strategie."""
    with model("Rug") as p:
        rings = [(1.3, 1.22, "hall_oak"), (1.22, 0.92, "seat"), (0.92, 0.78, "hall_red"), (0.78, 0.42, "seat"), (0.42, 0.28, "hall_teal"), (0.28, 0.0, "seat")]
        n = 32
        round_y(p, [(0.0, 1.3), (0.01, 1.295)], "hall_oak", seg=n)
        for a, b, mat in rings:
            disc(p, min(a, 1.295), b, 0.01, mat, n)


def disc(p, a, b, y, mat, n):
    bm = bmesh.new()
    ra = [bm.verts.new((a * math.cos(math.tau * i / n), y, a * math.sin(math.tau * i / n))) for i in range(n)]
    rb = [bm.verts.new((b * math.cos(math.tau * i / n), y, b * math.sin(math.tau * i / n))) for i in range(n)]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((ra[j], ra[i], rb[i], rb[j]))
    bm.normal_update()
    if bm.faces[:][0].normal.y < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm, mat)


def floor_lamp():
    """Bogenlampe mit leuchtendem Schirm."""
    with model("FloorLamp") as p:
        round_y(p, [(0.0, 0.0), (0.0, 0.17), (0.02, 0.17), (0.035, 0.15), (0.04, 0.0)], "ink", (0, 0, -0.35), 22)
        arc = bent([(0, 0.03, -0.35), (0, 0.9, -0.38), (0, 1.5, -0.3), (0, 1.86, -0.02), (0, 1.9, 0.3), (0, 1.8, 0.5)], 5)
        p.tube(arc, 0.014, "hall_gold", seg=8)
        with p.placed(at(0, 1.68, 0.52)) as q:
            round_y(q, [(0.13, 0.0), (0.128, 0.035), (0.11, 0.075), (0.075, 0.12), (0.025, 0.16), (-0.045, 0.19), (-0.047, 0.185), (0.02, 0.153), (0.085, 0.09), (0.11, 0.0)], "hall_gold", seg=20)
            round_y(q, [(-0.02, 0.0), (-0.005, 0.09), (0.02, 0.105), (0.05, 0.085), (0.075, 0.0)], "hall_lamp", seg=16)


# --- Pflanzen -------------------------------------------------------------------------------------

def plant_big():
    """Große Zimmerpflanze mit breiten Blättern im Tontopf."""
    with model("PlantBig") as p:
        y = pot(p, "hall_clay", 0.23, 0.36, seg=24)
        n = 12
        for i in range(n):
            t = i * 2.39996
            tier = i / (n - 1)
            top = 0.35 + 0.85 * tier
            r = 0.34 - 0.2 * tier + 0.05 * math.sin(i * 1.7)
            d = Vector((math.sin(t), 0, math.cos(t)))
            tipv = Vector((0, y + top, 0)) + d * r
            pts = bent([(0.03 * d.x, y - 0.02, 0.03 * d.z), Vector((0, y + top * 0.55, 0)) + d * r * 0.35, tipv], 3)
            p.tube(pts, 0.009, "hall_leaf2", seg=4)
            leaf(p, tipv - d * 0.015, t, 0.55 - 0.25 * (1 - tier), 0.42 - 0.09 * tier, 0.3 - 0.06 * tier, 1.35, "hall_leaf" if i % 3 else "hall_leaf2", 4, 0.2, 0.62)


def plant_snake():
    """Bogenhanf: steife Blätter im weißen Übertopf auf Holzfüßen."""
    with model("PlantSnake") as p:
        for i in range(3):
            t = math.tau * i / 3
            p.rod((0.17 * math.sin(t), 0.0, 0.17 * math.cos(t)), (0.11 * math.sin(t), 0.18, 0.11 * math.cos(t)), 0.014, "hall_oak", seg=8, r=0.0)
        y = pot(p, "tint", 0.18, 0.3, 0.8, (0, 0.14, 0), 22)
        for i in range(13):
            t = i * 2.4
            r = 0.028 * math.sqrt(i)
            base = (r * math.sin(t), y - 0.01, r * math.cos(t))
            h = 0.72 - 0.035 * i + 0.09 * math.sin(i * 2.0)
            leaf(p, base, t + 0.6, 1.5 - 0.03 * i, h, 0.085, 0.12, "hall_leaf2" if i % 3 == 1 else "hall_leaf", 4, 0.3, 0.45)


# --- Spaß und Ruhm ----------------------------------------------------------------------------------

def foosball():
    """Kicker mit Blob-Figuren. 1,5 × 1,05 m mit Stangen, 0,92 m hoch."""
    with model("Foosball") as p:
        case = block((1.4, 0.28, 0.76), "hall_oak", (0, 0.74, 0), 0.0)
        cut(case, block((1.24, 0.3, 0.62), "hall_oak", (0, 0.84, 0), 0.0), "DIFFERENCE")
        soften(case, 0.014, 1)
        p.skin([case])
        soft(p, (0, 0.89, 0.348), (1.4, 0.025, 0.075), "ink", 0.008)
        soft(p, (0, 0.89, -0.348), (1.4, 0.025, 0.075), "ink", 0.008)
        for s in (-1, 1):
            soft(p, (s * 0.665, 0.89, 0), (0.075, 0.025, 0.63), "ink", 0.008)
            for z in (-1, 1):
                with p.placed(at(s * 0.57, 0.0, z * 0.28)) as q:
                    q.merge(lib.prism(lib.rounded([(-0.045, 0.02), (0.045, 0.02), (0.075, 0.62), (-0.075, 0.62)], 0.012, 2), X, Y, Z, -0.035, 0.035), "ink")
                    q.cyl((0, 0.015, 0), 0.04, 0.03, "hall_red", "y", seg=10, r=0.0)
        soft(p, (0, 0.52, 0), (1.05, 0.06, 0.05), "ink", 0.01)
        # Spielfeld
        y = 0.692
        p.quads_xz([(0, 0, 1.236, 0.616)], "hall_leaf", y)
        p.quads_xz([(0, 0, 0.012, 0.616), (-0.5, 0, 0.01, 0.3), (0.5, 0, 0.01, 0.3)], "white", y + 0.0008)
        p.quads_xz([(s * 0.559, z * 0.15, 0.118, 0.01) for s in (-1, 1) for z in (-1, 1)], "white", y + 0.0008)
        with p.on("+y", (0, y + 0.0008, 0)) as q:
            ring = circle(0, 0, 0.1, 18)
            stroke(q, ring + [ring[0]], 0.012, "white", 0.0)
        for s in (-1, 1):                                                   # Tore
            with p.placed(at(s * 0.6195, 0, 0, -s * math.pi / 2)) as q:
                q.quads([(0, y + 0.05, 0.22, 0.1)], "ink", 0.0006)
                stroke(q, [(-0.115, y + 0.002), (-0.115, y + 0.106), (0.115, y + 0.106), (0.115, y + 0.002)], 0.012, "white", 0.0012)
            for i in range(10):                                             # Zählperlen
                q_x = -0.2 + i * 0.03 + (0.13 if i > 6 - 3 * (s > 0) else 0.0)
                p.cyl((s * 0.665, 0.925, q_x), 0.012, 0.022, "hall_red" if s < 0 else "paint", "z", seg=6, r=0.0)
            p.rod((s * 0.665, 0.925, -0.25), (s * 0.665, 0.925, 0.25), 0.004, "steel", seg=5, r=0.0)
            for z in (-0.25, 0.25):
                soft(p, (s * 0.665, 0.912, z), (0.02, 0.035, 0.012), "ink", 0.0)
        # Stangen: 1-2-5-3 je Seite, wechselnd besetzt
        rods = [(-0.54, 1, 0), (-0.386, 2, 0), (-0.232, 3, 1), (-0.078, 5, 0), (0.078, 5, 1), (0.232, 3, 0), (0.386, 2, 1), (0.54, 1, 1)]
        turn = (0.12, -0.25, 0.5, -0.1, 0.18, -0.4, 0.08, -0.2)
        for i, (x, n, team) in enumerate(rods):
            s = 1 if team == 0 else -1
            yr = 0.8
            p.rod((x, yr, -0.47), (x, yr, 0.47), 0.008, "steel", seg=6, r=0.0)
            p.rod((x, yr, s * 0.45), (x, yr, s * 0.56), 0.018, "ink", seg=8, r=0.0)
            p.cyl((x, yr, -s * 0.47), 0.013, 0.02, "ink", "z", seg=6, r=0.0)
            for z in (-1, 1):
                p.cyl((x, yr, z * 0.384), 0.02, 0.012, "steel", "z", seg=8, r=0.0)
            gap = {1: 0.0, 2: 0.24, 3: 0.19, 5: 0.112}[n]
            mat = "hall_red" if team == 0 else "paint"
            for j in range(n):
                with p.placed(at(x, yr, (j - (n - 1) / 2) * gap + 0.02 * math.sin(i * 2.0), 0, 0, turn[i])) as q:
                    round_y(q, [(-0.076, 0.0), (-0.07, 0.02), (-0.01, 0.031), (0.036, 0.027), (0.056, 0.015), (0.061, 0.0)], mat, seg=7)
                    q.box((s * 0.008, -0.086, 0), (0.04, 0.02, 0.03), "ink", 0.0)
                    with q.placed(at(s * 0.031, 0.02, 0, s * math.pi / 2)) as f:
                        f.quads([(-0.0105, 0, 0.01, 0.016), (0.0105, 0, 0.01, 0.016)], "white", 0.0)
                        f.quads([(-0.0095, -0.001, 0.005, 0.009), (0.0095, -0.001, 0.005, 0.009)], "ink", 0.0006)
        blobby(p, (0.03, y + 0.017, 0.08), (0.034, 0.034, 0.034), "white", 1.0, 8, 5)


def phone_booth():
    """Telefonzelle für Videocalls: gerundeter Rahmen, Filz innen, Glastür, Hocker und Pult. 1,06 × 1,0 × 2,2 m."""
    with model("PhoneBooth") as p:
        out = lib.rounded(rect(0, 1.12, 1.06, 2.16), 0.16, 5)
        inn = lib.rounded(rect(0, 1.13, 0.9, 2.0), 0.09, 4)
        hull = slab(out, "tint", X, Y, Z, -0.48, 0.48)
        cut(hull, slab(inn, "hall_felt", X, Y, Z, -0.43, 0.6), "DIFFERENCE")
        soften(hull, 0.02, 1)
        p.skin([hull])
        for x in (-0.4, 0.4):
            for z in (-0.36, 0.36):
                p.cyl((x, 0.022, z), 0.04, 0.045, "ink", "y", seg=12, r=0.0)
        # Akustikfilz mit Rippen an der Rückwand
        for i in range(8):
            soft(p, (-0.371 + i * 0.106, 1.2, -0.42), (0.086, 1.5, 0.03), "hall_felt", 0.0)
        # Sitzbank, Pult mit Laptop-Ablage, Lampe
        soft(p, (0, 0.52, -0.27), (0.86, 0.1, 0.3), "hall_ochre", 0.03)
        soft(p, (0, 0.31, -0.29), (0.86, 0.34, 0.24), "white", 0.01)
        soft(p, (0.22, 0.86, 0.12), (0.44, 0.03, 0.3), "hall_oak", 0.012)
        p.cyl((0.0, 2.115, 0.0), 0.12, 0.02, "hall_lamp", "y", seg=16, r=0.0)
        p.cyl((0.0, 2.122, 0.0), 0.14, 0.012, "white", "y", seg=16, r=0.0)
        # Glastür mit Holzrahmen und Griff
        frame = lib.rounded(rect(0, 1.13, 0.9, 2.0), 0.09, 5)
        hole = lib.inset(frame, 0.05)
        ringed(p, frame, hole, 0.42, 0.455, "hall_oak")
        bmglass(p, hole, 0.437)
        p.rod((0.345, 0.95, 0.485), (0.345, 1.4, 0.485), 0.013, "hall_gold", seg=10, r=0.0)
        for y in (0.98, 1.37):
            p.rod((0.345, y, 0.45), (0.345, y, 0.485), 0.009, "hall_gold", seg=8, r=0.0)
        # Milchglasstreifen, Türschild und Besetztleuchte
        p.quads([(0, 1.36, 0.795, 0.05), (0, 1.27, 0.795, 0.02)], "white", 0.4385)
        soft(p, (0, 2.155, 0.482), (0.5, 0.055, 0.012), "ink", 0.004)
        p.quads([(0.215, 2.155, 0.022, 0.022)], "rear", 0.4885)
        # Lüfter auf dem Dach
        soft(p, (0, 2.215, -0.05), (0.5, 0.05, 0.42), "ink", 0.014)
        for x in (-0.12, 0.12):
            p.cyl((x, 2.243, -0.05), 0.09, 0.01, "engine", "y", seg=14, r=0.0)
            with p.on("+y", (x, 2.249, -0.05)) as q:
                q.rotor(0.075, 0.02, 5, "ink", "ink", 0.0, 0.002)


def bmglass(p, poly, z):
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((*v, z)) for v in poly])
    bm.normal_update()
    if bm.faces[:][0].normal.z < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm, "hall_glass")


def trophies():
    """Vitrine: Pokal der Series A, Teilnehmerurkunde, erster Euro, GPU am Kissen. 0,95 × 0,42 × 1,75 m."""
    with model("TrophyCase") as p:
        soft(p, (0, 0.04, 0), (0.87, 0.08, 0.34), "ink", 0.0)
        soft(p, (0, 0.33, 0), (0.95, 0.5, 0.42), "hall_oak", 0.014)
        for s in (-1, 1):
            soft(p, (s * 0.232, 0.33, 0.212), (0.45, 0.45, 0.016), "hall_oak", 0.006)
            p.cyl((s * 0.045, 0.36, 0.226), 0.014, 0.02, "hall_gold", "z", seg=12, r=0.004)
        for x in (-0.455, 0.455):
            for z in (-0.19, 0.19):
                soft(p, (x, 1.13, z), (0.026, 1.12, 0.026), "ink", 0.0)
        soft(p, (0, 1.71, 0), (0.95, 0.07, 0.42), "hall_oak", 0.012)
        p.quads_xz([(0, 0.12, 0.8, 0.03)], "hall_lamp", 1.6735, -1)
        soft(p, (0, 1.12, 0), (0.89, 0.014, 0.37), "enclosure", 0.0)
        p.quads([(0, 1.13, 0.88, 1.09)], "hall_glass", 0.197)
        for s in (-1, 1):
            with p.placed(at(s * 0.4615, 0, 0, s * math.pi / 2)) as q:
                q.quads([(0, 1.13, 0.352, 1.09)], "hall_glass", 0.002)
        soft(p, (0, 1.13, -0.196), (0.89, 1.1, 0.012), "hall_navy", 0.0)
        # Pokal: Kelch mit Henkeln, darauf ein Blob
        with p.placed(at(0, 1.127, 0.0)) as q:
            soft(q, (0, 0.03, 0), (0.17, 0.06, 0.15), "ink", 0.008)
            q.quads([(0, 0.03, 0.1, 0.03)], "hall_gold", 0.0755)
            round_y(q, [(0.06, 0.0), (0.06, 0.05), (0.07, 0.045), (0.085, 0.018), (0.115, 0.014), (0.13, 0.02), (0.15, 0.055), (0.2, 0.09), (0.27, 0.1), (0.275, 0.106), (0.282, 0.1), (0.275, 0.088), (0.22, 0.06), (0.21, 0.0)], "hall_gold", seg=16)
            for s in (-1, 1):
                q.tube(bent([(s * 0.095, 0.255, 0), (s * 0.145, 0.265, 0), (s * 0.155, 0.215, 0), (s * 0.115, 0.17, 0), (s * 0.07, 0.165, 0)], 3), 0.009, "hall_gold", seg=5)
            blobby(q, (0, 0.335, 0), (0.1, 0.13, 0.1), "hall_gold", 0.95, 12, 7)
            for s in (-1, 1):
                blobby(q, (s * 0.02, 0.35, 0.045), (0.014, 0.02, 0.01), "ink", 1.0, 6, 4)
            q.rod((-0.05, 0.34, 0.0), (-0.085, 0.395, 0.01), 0.012, "hall_gold", seg=6, r=0.004)
            q.rod((0.05, 0.34, 0.0), (0.085, 0.395, 0.01), 0.012, "hall_gold", seg=6, r=0.004)
        for x, h, mat in ((-0.3, 0.17, "steel"), (0.3, 0.13, "blink")):      # kleine Preise
            with p.placed(at(x, 1.127, 0.02)) as q:
                soft(q, (0, 0.02, 0), (0.1, 0.04, 0.08), "ink", 0.004)
                pts = []
                for i in range(10):
                    r = (0.055 if i % 2 == 0 else 0.024)
                    pts.append((r * math.sin(math.tau * i / 10), 0.04 + h * 0.55 + r * math.cos(math.tau * i / 10)))
                q.merge(lib.prism(pts, X, Y, Z, -0.01, 0.01), mat)
                q.rod((0, 0.04, 0), (0, 0.04 + h * 0.35, 0), 0.009, mat, seg=6, r=0.0)
        # Unten: Teilnehmerurkunde, gerahmter erster Euro, die allererste GPU auf dem Samtkissen
        for x, w, h in ((-0.27, 0.26, 0.34), (0.3, 0.2, 0.24)):
            with p.placed(at(x, 0.59 + h * 0.5 + 0.01, -0.12, 0, -0.16)) as q:
                soft(q, (0, 0, 0), (w, h, 0.018), "hall_gold", 0.004)
                q.quads([(0, 0, w - 0.04, h - 0.04)], "white", 0.0096)
                if x < 0:
                    q.quads([(0, h * 0.27, w * 0.5, 0.02), *[(0, h * 0.1 - i * 0.03, w * (0.6 - 0.1 * (i % 2)), 0.006) for i in range(4)]], "ink", 0.0102)
                    dress(q, circle(0.05, -h * 0.28, 0.026, 14), "hall_red", 0.0103)
                else:
                    dress(q, circle(0, 0.01, 0.052, 16), "hall_gold", 0.0103)
                    dress(q, circle(0, 0.01, 0.036, 16), "steel", 0.0108)
        with p.placed(at(0.02, 0.585, 0.06)) as q:
            blobby(q, (0, 0.04, 0), (0.24, 0.08, 0.17), "hall_red", 0.5, 12, 5)
            with q.placed(at(0, 0.09, 0, 0.3, 0, 0.06)) as g:
                soft(g, (0, 0, 0), (0.17, 0.028, 0.075), "frame", 0.006)
                for s in (-1, 1):
                    g.cyl((s * 0.04, 0.0145, 0), 0.028, 0.004, "ink", "y", seg=14, r=0.0)
                    g.cyl((s * 0.04, 0.017, 0), 0.008, 0.003, "engine", "y", seg=8, r=0.0)


def gong():
    """Umsatz-Gong mit Schlägel."""
    with model("Gong") as p:
        for s in (-1, 1):
            soft(p, (s * 0.36, 0.035, 0), (0.07, 0.07, 0.42), "hall_oak", 0.016)
            soft(p, (s * 0.36, 0.63, 0), (0.05, 1.14, 0.05), "hall_oak", 0.01)
        soft(p, (0, 1.2, 0), (0.92, 0.055, 0.065), "hall_oak", 0.016)
        soft(p, (0, 0.2, 0), (0.7, 0.035, 0.035), "hall_oak", 0.008)
        p.turned([(-0.02, 0.245), (-0.02, 0.255), (0.004, 0.262), (0.014, 0.25), (0.018, 0.21), (0.02, 0.1), (0.032, 0.078), (0.042, 0.04), (0.045, 0.0)], "hall_gold", (0, 0.74, 0), "z", 24)
        p.turned([(0.03, 0.0), (0.028, 0.07), (0.01, 0.1), (0.006, 0.21), (-0.02, 0.245)], "hall_gold", (0, 0.74, 0), "z", 24)
        for s in (-1, 1):
            p.rod((s * 0.12, 0.965, 0), (s * 0.15, 1.18, 0), 0.006, "hall_red", seg=6, r=0.0)
        with p.placed(at(0.42, 0.98, 0.02, 0, 0, 0.0)) as q:                # Schlägel am Haken
            q.rod((0, -0.3, 0), (0, 0.16, 0), 0.011, "hall_oak", seg=8, r=0.0)
            blobby(q, (0, -0.33, 0), (0.09, 0.09, 0.09), "hall_red", 0.85, 12, 7)
            q.tube(bent([(0, 0.15, 0), (-0.02, 0.19, 0), (-0.035, 0.17, 0)], 3), 0.004, "hall_red", seg=5)
        soft(p, (0, 0.33, 0.012), (0.46, 0.16, 0.014), "ink", 0.006)        # Schild, Text setzt das Spiel
        for s in (-1, 1):
            p.rod((s * 0.17, 0.4, 0.0), (s * 0.17, 0.53, 0.0), 0.003, "steel", seg=5, r=0.0)


def cheque():
    """Übergroßer Scheck an der Wand; Beschriftung setzt das Spiel."""
    with model("BigCheque") as p:
        soft(p, (0, 0, 0.02), (1.7, 0.78, 0.03), "white", 0.006)
        z = 0.0356
        outer = rect(0, 0, 1.62, 0.7)
        stroke(p, outer + [outer[0]], 0.014, "hall_teal", z)
        p.quads([(0, 0.262, 1.58, 0.15)], "hall_teal", z)
        p.quads([(-0.12, -0.025, 1.2, 0.008), (0.48, -0.24, 0.5, 0.008), (-0.52, -0.24, 0.42, 0.008)], "ink", z)
        ringed(p, rect(0.6, 0.06, 0.36, 0.13), rect(0.6, 0.06, 0.34, 0.11), z, z + 0.002, "hall_teal")
        sig = [(0.3 + i * 0.022, -0.2 + 0.035 * math.sin(i * 1.25) * (1 - i / 22) + 0.01 * math.cos(i * 2.3)) for i in range(18)]
        stroke(p, sig, 0.008, "hall_navy", z + 0.0006)


ALL = [kitchen, coffee_machine, cereal, fruit, water_cooler, vending, beanbag, drum, rug, floor_lamp, plant_big, plant_snake, foosball, phone_booth, trophies, gong, cheque]
