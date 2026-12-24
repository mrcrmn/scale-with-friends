"""Rund um den Elektronikhändler „Blitzbyte“: Auslage vor dem Schaufenster, Aufsteller, Maskottchen,
Einkaufswagen, Fahnen, Schlauchmann, Automaten und die Warteschlange für den nächsten Kartenverkauf."""

import math

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from shops_parts import M, arc, at, band, cable_coil, carton, circle, ellipse, open_carton, rect, star, wheel
from tech_parts import soften


def bolt_print(q, s):
    tech.bolt(q, 0, 0, s * 0.62)


# --- Auslage ----------------------------------------------------------------------------------

def podium(p, w):
    p.b((0, 0.05, 0.01), (w - 0.08, 0.10, 0.36), "frame", 0.01)
    p.b((0, 0.145, 0), (w, 0.09, 0.42), "wood", 0.016)


def gpu_box(p, x, y, mat, z=-0.05, yaw=0.0, w=0.47, h=0.285):
    """Verkaufsschachtel einer Grafikkarte: farbiger Karton, weißes Feld, Karte als Zeichnung."""
    with p.placed(at(x, y, z, yaw)) as q:
        q.b((0, h / 2, 0), (w, h, 0.25), mat, 0.008)
        with q.on("-z", (0, h / 2, -0.1252)) as f:
            f.ink([(-w * 0.44, -h * 0.40), (w * 0.44, -h * 0.40), (w * 0.44, h * 0.10), (-w * 0.44, h * 0.34)], "white")
            f.ink(rect(0.01, -0.035, 0.30, 0.13), "ink", 2, r=0.02)
            for d in (-0.075, 0.075):
                f.ink(circle(0.01 + d, -0.035, 0.052, 14), "steel", 3)
                f.ink(circle(0.01 + d, -0.035, 0.016, 8), "ink", 4)
                for k in range(5):
                    a = math.tau * k / 5
                    f.ink([(0.01 + d + math.cos(a + e) * r, -0.035 + math.sin(a + e) * r) for r, e in ((0.016, 0), (0.048, 0.25), (0.046, 0.62), (0.016, 0.5))], "ink", 4)
            tech.bolt(f, w * 0.34, h * 0.34, 0.075, "white", 2)


def price_card(p, x, y, z, w=0.24, h=0.17, stick=0.0, tilt=0.18, mat="shop_yellow"):
    """Preiskarte; mit stick steht sie auf einem Stab."""
    if stick:
        p.bar((x, y, z + 0.006), (x, y + stick, z + 0.006), 0.007, "steel")
        y += stick
    with p.placed(at(x, y + h / 2, z, 0, tilt)) as q:
        q.b((0, 0, 0), (w, h, 0.012), mat, 0.004)


def display_boxes():
    """Podest mit Schachtelpyramide, Wühlkiste voller Kabel und Preiskarten."""
    p = M("display_boxes")
    podium(p, 3.4)
    y = 0.19
    for x, lvl, mat, yaw in ((1.42, 0, "shop_teal", 0.03), (0.94, 0, "spring", -0.02), (0.46, 0, "shop_yellow", 0.0),
                             (1.18, 1, "shop_yellow", -0.04), (0.70, 1, "shop_teal", 0.03), (0.94, 2, "spring", 0.05)):
        gpu_box(p, x, y + lvl * 0.286, mat, yaw=yaw)
    price_card(p, 0.0, y, -0.10, stick=0.42, w=0.34, h=0.22, tilt=0.0)
    # Wühlkiste
    x, z = -0.62, -0.02
    open_carton(p, x, y, z, 0.66, 0.34, 0.34)
    for k, (dx, dy, dz, mat) in enumerate(((-0.18, 0.30, -0.02, "ink"), (0.02, 0.33, 0.03, "paint"), (0.19, 0.31, -0.03, "shop_red"),
                                           (-0.06, 0.38, -0.05, "shop_yellow"), (0.12, 0.37, 0.05, "ink"))):
        with p.placed(at(x + dx, y + dy, z + dz, k * 1.3, 1.1 + 0.3 * math.sin(k * 2.0))) as q:
            cable_coil(q, (0, 0, 0), 0.092, mat, 2, 0.011)
    p.b((x, y + 0.21, z - 0.21), (0.34, 0.20, 0.010), "shop_red", 0.004, rot=(0.10, 0, 0))
    # Zwei schlichte Versandkartons
    carton(p, -1.30, y, -0.02, 0.50, 0.40, 0.36, print_=bolt_print, yaw=-0.05)
    carton(p, -1.27, y + 0.40, -0.02, 0.38, 0.28, 0.30, print_=bolt_print, yaw=0.12)
    p.build()


def display_pc():
    """Vorführ-PC mit Glasseite, Bildschirm, Tastatur und Kopfhörer."""
    p = M("display_pc")
    podium(p, 3.4)
    y = 0.19
    p.b((0.35, y + 0.17, 0.0), (1.90, 0.34, 0.36), "white", 0.02)                  # Tisch
    p.b((0.35, y + 0.05, -0.178), (1.80, 0.012, 0.006), "shop_neon_b", 0.0)
    t = y + 0.34
    # Rechner, Glasseite nach vorn
    x = 0.98
    p.b((x, t + 0.24, 0.045), (0.46, 0.46, 0.20), "ink", 0.018)
    with p.on("-z", (x, t + 0.24, -0.058)) as q:
        q.plate(rect(0, 0, 0.42, 0.42), "rack_dark", 0.0, 0.002, r=0.02)
        q.plate(rect(-0.03, 0.04, 0.27, 0.27), "pcb", 0.0, 0.006, r=0.01)
        q.plate(rect(0.01, -0.055, 0.30, 0.085), "steel", 0.006, 0.030, r=0.012)      # Grafikkarte
        for d in (-0.085, 0.0, 0.085):
            with q.placed(at(0.01 + d, -0.055, 0.030)) as f:
                f.cyl((0, 0, 0.001), 0.037, 0.003, "ink", "z", seg=14, r=0.0)
                f.rotor(0.034, 0.010, 6, "engine", "shop_neon_b", 0.002, 0.005)
        for r, m in ((0.050, "ink"), (0.044, "shop_neon_b"), (0.036, "ink")):         # Kühlerpumpe
            q.cyl((-0.03, 0.10, 0.010 + (0.050 - r) * 0.5), r, 0.016, m, "z", seg=18, r=0.0)
        for k in range(4):
            q.b((0.055 + k * 0.016, 0.105, 0.014), (0.007, 0.105, 0.020), "shop_neon" if k % 2 else "white", 0.0)
        q.plate(rect(0, -0.165, 0.40, 0.075), "ink", 0.0, 0.012, r=0.008)             # Netzteilabdeckung
        tech.bolt(q, 0.14, -0.165, 0.05, "shop_yellow", 22)
        for k in range(2):                                                            # Lüfter hinten
            with q.placed(at(-0.175, 0.13 - k * 0.12, 0.004)) as f:
                f.torus((0, 0, 0.004), 0.040, 0.006, "shop_neon", "z", seg=16, sides=5)
        for k, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
            q.cyl((sx * 0.196, sy * 0.196, 0.004), 0.008, 0.008, "steel", "z", seg=8, r=0.0)
    for s in (-1, 1):
        p.b((x + s * 0.17, t + 0.006, 0.045), (0.06, 0.012, 0.22), "steel", 0.003)
    # Bildschirm
    x = 0.12
    p.b((x, t + 0.010, 0.05), (0.30, 0.018, 0.20), "frame", 0.006)
    p.b((x, t + 0.16, 0.10), (0.05, 0.30, 0.03), "frame", 0.008)
    p.b((x, t + 0.36, 0.055), (0.86, 0.52, 0.035), "ink", 0.014)
    with p.on("-z", (x, t + 0.36, 0.0370)) as q:
        q.ink(rect(0, 0.004, 0.82, 0.47), "shop_screen", 1)
        q.ink(rect(-0.25, 0.03, 0.26, 0.30), "white", 2, r=0.015)
        for k, h in enumerate((0.05, 0.08, 0.07, 0.13, 0.19)):
            q.ink(rect(-0.34 + k * 0.045, -0.09 + h / 2, 0.032, h), ("shop_teal", "shop_red")[k == 4], 3)
        q.ink(band([(-0.03, 0.14), (0.05, 0.02), (0.13, -0.04), (0.24, -0.07), (0.37, -0.075)], 0.014), "shop_yellow", 2)
        q.ink(rect(0.17, -0.10, 0.42, 0.006), "white", 2)
        q.ink(rect(-0.03, 0.03, 0.006, 0.26), "white", 2)
        q.ink(rect(0.0, -0.185, 0.80, 0.045), "ink", 2)
        for k in range(5):
            q.ink(rect(-0.12 + k * 0.06, -0.185, 0.032, 0.028), ("shop_red", "shop_yellow", "led", "paint", "white")[k], 3, r=0.006)
    p.b((x + 0.02, t + 0.010, -0.115), (0.46, 0.020, 0.14), "ink", 0.006)             # Tastatur
    for r in range(4):
        p.quads_xz([(x + 0.02 - 0.20 + k * 0.0308, -0.163 + r * 0.032, 0.026, 0.026) for k in range(14)], "bezel" if r else "shop_neon_b", t + 0.0205)
    p.ball((x - 0.30, t + 0.006, -0.11), 0.034, "ink", (0.85, 0.75, 1.35), 1)         # Maus
    p.b((x - 0.30, t + 0.004, -0.11), (0.20, 0.004, 0.15), "frame", 0.0)
    # Kopfhörer auf Ständer
    x = -0.42
    p.cyl((x, t + 0.008, 0.03), 0.07, 0.016, "steel", seg=16, r=0.004)
    p.bar((x, t, 0.03), (x, t + 0.27, 0.03), 0.010, "steel", 8)
    p.tube([(x + 0.085 * math.cos(a), t + 0.20 + 0.085 * math.sin(a), 0.03) for a in [math.pi * k / 10 for k in range(11)]], 0.013, "ink", seg=6)
    for s in (-1, 1):
        p.cyl((x + s * 0.083, t + 0.165, 0.03), 0.048, 0.040, "shop_red", "x", seg=14, r=0.010)
        p.cyl((x + s * 0.058, t + 0.165, 0.03), 0.040, 0.020, "ink", "x", seg=14, r=0.006)
    # Rechts davon Schachteln, Preiskarte am Rechner
    gpu_box(p, -1.05, y, "shop_teal", yaw=0.05)
    gpu_box(p, -1.42, y, "spring", yaw=-0.25, z=0.02)
    gpu_box(p, -1.18, y + 0.286, "shop_yellow", yaw=-0.06)
    price_card(p, 0.35, y + 0.08, -0.205, w=0.62, h=0.17, tilt=0.0)
    p.build()


def sale_star():
    """Aktionsstern an zwei Schnüren, hängt an einem Wandhaken; Ursprung = Haken an der Wand, Wand bei z = 0."""
    p = M("sale_star")
    p.b((0, 0, -0.008), (0.10, 0.06, 0.016), "steel", 0.004)
    p.bar((0, 0, 0), (0, 0.0, -0.13), 0.008, "steel")
    p.b((0, -0.01, -0.13), (0.34, 0.016, 0.016), "steel", 0.0)
    for s in (-1, 1):
        p.bar((s * 0.15, -0.01, -0.13), (s * 0.15, -0.20, -0.13), 0.003, "ink", 4)
    with p.on("-z", (0, -0.50, -0.13)) as q:
        q.plate(star(0, 0, 0.44, 0.355, 14), "tint", -0.010, 0.010)
        q.ink(circle(0, 0, 0.315, 28), "white", 18)
        q.ink(circle(0, 0, 0.295, 28), "tint", 20)
    with p.on("+z", (0, -0.50, -0.13)) as q:
        q.ink(circle(0, 0, 0.315, 24), "white", 18)
    p.build()


# --- Aufsteller --------------------------------------------------------------------------------

def _easel(p, frame, face, w=0.66, h=1.02):
    """Klappständer: zwei Tafeln, oben mit Scharnier, unten mit Kette. Tafelfläche 0,56 × 0,80."""
    lean = 0.20
    for s in (-1, 1):
        with p.placed(at(0, 1.06, s * 0.02, 0 if s < 0 else math.pi, lean)) as q:
            for e in (-1, 1):
                q.b((e * (w - 0.05) / 2, -h / 2, 0), (0.05, h + 0.06, 0.035), frame, 0.010)
            q.b((0, -0.025, 0), (w - 0.08, 0.05, 0.035), frame, 0.008)
            q.b((0, -0.87, 0), (w - 0.08, 0.05, 0.035), frame, 0.008)
            q.b((0, -0.45, 0.004), (w - 0.09, 0.81, 0.014), face, 0.0)
    for s in (-1, 1):
        p.b((s * 0.21, 1.075, 0), (0.05, 0.022, 0.07), "steel", 0.004)
    p.tube([(0.29, 0.36, -0.15), (0.29, 0.30, -0.06), (0.29, 0.29, 0.0), (0.29, 0.30, 0.06), (0.29, 0.36, 0.15)], 0.006, "steel", seg=4)
    return lean


def a_board():
    """Aufsteller mit heller Tafel und Blitz; der Rahmen nimmt die Farbe an."""
    p = M("a_board")
    lean = _easel(p, "tint", "white")
    for yaw in (0.0, math.pi):
        with p.placed(at(0, 1.06, 0, yaw) @ at(0, 0, -0.02, 0, lean)) as q:
            with q.on("-z", (0, -0.45, -0.0036)) as f:
                f.ink([(-0.28, -0.40), (0.28, -0.40), (0.28, -0.22), (-0.28, -0.29)], "tint", 2)
                tech.bolt(f, 0.19, -0.305, 0.13, "white", 4)
    p.build()


def chalk_board():
    """Kreidetafel im Holzrahmen; unten eine gezeichnete Tasse, auf der Leiste Kreide."""
    p = M("chalk_board")
    lean = _easel(p, "wood", "shop_board")
    for yaw in (0.0, math.pi):
        with p.placed(at(0, 1.06, 0, yaw) @ at(0, 0, -0.02, 0, lean)) as q:
            with q.on("-z", (0, -0.45, -0.0036)) as f:
                c = (-0.155, -0.30)
                f.ink(band(arc(*c, 0.075, math.pi * 1.02, math.pi * 1.98, 8), 0.010), "white", 2)
                f.ink(band([(c[0] - 0.082, c[1]), (c[0] + 0.082, c[1])], 0.010), "white", 2)
                f.ink(band(arc(c[0] + 0.085, c[1] - 0.030, 0.026, -1.4, 1.5, 6), 0.009), "white", 2)
                for d in (-0.03, 0.01, 0.05):
                    f.ink(band([(c[0] + d + 0.012 * math.sin(k * 1.4), c[1] + 0.022 + k * 0.014) for k in range(6)], 0.007), "white", 2)
                f.ink(band([(0.02, -0.335), (0.08, -0.325), (0.15, -0.34), (0.23, -0.328)], 0.009), "shop_yellow", 2)
                f.ink(band([(0.05, -0.30), (0.12, -0.292), (0.20, -0.302)], 0.007), "spring", 2)
            q.b((0, -0.838, -0.030), (0.50, 0.014, 0.05), "wood", 0.004)
            for k, m in enumerate(("white", "shop_yellow", "spring")):
                q.cyl((-0.10 + k * 0.09, -0.826, -0.034), 0.007, 0.05, m, "x", seg=6, r=0.0)
    p.build()


def mascot():
    """Pappaufsteller: grinsende Grafikkarte mit Turnschuhen und Daumen hoch."""
    p = M("mascot")
    T = 0.004
    with p.placed(at(0, 0.02, 0, 0, 0.05)) as body:
        with body.on("-z", (0, 0, 0)) as q:
            def cut(poly, layers, r=0.0):
                """Umriss auf die weiße Pappe, Farbflächen darüber."""
                poly = lib.rounded(poly, r, 4) if r else poly
                q.plate(lib.inset(poly, -0.035), "white", -0.022, 0.0)
                for lay, (mat, t) in enumerate(layers):
                    q.plate(lib.inset(poly, t), mat, 0.0, T * (lay + 1))

            def limb(pts, w, mat):
                poly = band(pts, w)
                q.plate(band(pts, w + 0.07), "white", -0.022, 0.0)
                q.plate(poly, mat, 0.0, T * 0.5)                               # hinter der Karte, sonst flimmern die Ansätze

            # Beine, Socken, Schuhe
            for s in (-1, 1):
                limb([(s * 0.20, 0.62), (s * 0.22, 0.40), (s * 0.21, 0.16)], 0.085, "ink")
                q.plate(rect(s * 0.21, 0.185, 0.10, 0.07), "white", 0.0, T * 2)
                shoe = [(s * 0.13, 0.04), (s * 0.13, 0.15), (s * 0.22, 0.165), (s * 0.30, 0.12), (s * 0.43, 0.095), (s * 0.45, 0.04)]
                shoe = shoe if s > 0 else shoe[::-1]
                cut(shoe, [("shop_red", 0.0)], 0.03)
                q.plate([(s * 0.12, 0.02), (s * 0.455, 0.02), (s * 0.455, 0.055), (s * 0.12, 0.055)], "white", 0.0, T * 2)
                for k in range(2):
                    q.plate(rect(s * (0.235 + k * 0.05), 0.130 - k * 0.012, 0.018, 0.05), "white", 0.0, T * 2)
            # Arme: links Daumen hoch, rechts in die Hüfte
            limb([(0.48, 0.98), (0.66, 0.93), (0.76, 1.06), (0.78, 1.20)], 0.085, "ink")
            limb([(-0.48, 1.00), (-0.72, 0.92), (-0.70, 0.76), (-0.52, 0.72)], 0.085, "ink")
            fist = [(0.68, 1.20), (0.68, 1.38), (0.88, 1.38), (0.88, 1.20)]
            q.plate(lib.rounded(lib.inset(rect(0.78, 1.58, 0.085, 0.24), -0.035), 0.05, 4), "white", -0.022, 0.0)
            cut(fist[::-1], [("white", 0.0)], 0.05)
            q.plate(lib.rounded(rect(0.755, 1.44, 0.075, 0.24), 0.036, 4), "white", 0.0, T * 2)
            for k in range(3):
                q.ink(band([(0.76, 1.245 + k * 0.045), (0.87, 1.245 + k * 0.045)], 0.008), "ink", int(T * 3 / tech.PRINT))
            q.ink(band([(0.70, 1.39), (0.72, 1.33), (0.79, 1.33), (0.795, 1.39)], 0.008), "ink", int(T * 3 / tech.PRINT))
            # Karte
            cut(rect(0, 0.98, 1.06, 0.74), [("shop_blue", 0.0), ("paint", 0.028)], 0.09)
            q.plate(rect(0.02, 0.585, 0.72, 0.055), "shop_yellow", 0.0, T * 1.3)             # Kontaktleiste
            for k in range(12):
                q.plate(rect(-0.32 + k * 0.062, 0.578, 0.012, 0.046), "shop_blue", 0.0, T * 1.6)
            q.plate(rect(-0.575, 0.99, 0.05, 0.84), "steel", -0.022, T)                      # Slotblech
            # Lüfteraugen
            for s in (-1, 1):
                x, y = s * 0.245, 1.12
                q.cyl((x, y, T * 2.6), 0.205, T * 2.2, "ink", "z", seg=28, r=0.0)
                for outline in tech.blades(0.19, 0.10, 9, 0.45, x, y, 2):
                    q.plate(outline, "engine", T * 3, T * 4.2)
                q.cyl((x, y, T * 4.4), 0.128, T * 1.6, "white", "z", seg=24, r=0.0)
                q.cyl((x + 0.022, y - 0.012, T * 5.4), 0.068, T * 1.2, "ink", "z", seg=18, r=0.0)
                q.cyl((x + 0.045, y + 0.018, T * 6.2), 0.020, T * 1.0, "white", "z", seg=10, r=0.0)
                brow = [(x - 0.12, 1.355 + (0.02 if s > 0 else 0.0)), (x, 1.385), (x + 0.12, 1.355 + (0.0 if s > 0 else 0.02))]
                q.plate(band(brow, [0.012, 0.034, 0.012]), "ink", 0.0, T * 4)
            # Grinsen
            top = [(-0.27, 0.855), (-0.13, 0.825), (0.0, 0.818), (0.13, 0.825), (0.27, 0.855)]
            low = [(0.235, 0.74), (0.15, 0.665), (0.0, 0.635), (-0.15, 0.665), (-0.235, 0.74)]
            q.plate(lib.inset((top + low)[::-1], -0.014), "ink", 0.0, T * 3)
            q.plate((top + low)[::-1], "white", 0.0, T * 4)
            for k in range(-2, 3):
                q.ink(band([(k * 0.082, 0.835 + abs(k) * 0.004), (k * 0.076, 0.65 + abs(k) * 0.022)], 0.007), "ink", int(T * 4.6 / tech.PRINT))
            for s in (-1, 1):
                q.plate(ellipse(s * 0.40, 0.87, 0.055, 0.036, 14), "spring", 0.0, T * 3)
            # Sprechblase
            bub = lib.rounded(rect(-0.30, 1.66, 0.94, 0.30), 0.12, 5)
            q.plate(lib.inset(bub, -0.022), "ink", -0.022, 0.0)
            q.plate(bub, "white", -0.020, T)
            q.plate([(-0.02, 1.52), (0.12, 1.42), (0.14, 1.53)], "ink", -0.022, 0.0)
            q.text("BUY TWO!", 0.205, "shop_red", -0.30, 1.655, T * 1.5, bold=0.035)
        # Rückseite: Pappe mit Klappstütze
        body.b((0, 0.98, 0.0245), (1.0, 0.66, 0.004), "card", 0.0)
    p.b((0, 0.40, 0.212), (0.30, 0.80, 0.012), "card", 0.0, rot=(-0.36, 0, 0))
    p.b((0, 0.012, 0.12), (0.62, 0.024, 0.46), "card", 0.004)
    p.build()


# --- Einkaufswagen -----------------------------------------------------------------------------

def _grid(p, a, b, c, d, nu, nv, r, mat):
    """Drahtgitter über das Viereck a-b-c-d: nu Drähte von ab nach dc, nv quer dazu."""
    a, b, c, d = (Vector(v) for v in (a, b, c, d))
    for k in range(nu + 1):
        t = k / nu
        p.bar(a.lerp(b, t), d.lerp(c, t), r, mat, 4)
    for k in range(1, nv):
        t = k / nv
        p.bar(a.lerp(d, t), b.lerp(c, t), r, mat, 4)


def cart():
    """Einkaufswagen aus Draht; Griff und Klappe in der Farbe. Schiebt nach -Z."""
    p = M("cart")
    top = [(-0.25, 0.92, -0.46), (0.25, 0.92, -0.46), (0.30, 1.00, 0.40), (-0.30, 1.00, 0.40)]
    low = [(-0.19, 0.58, -0.38), (0.19, 0.58, -0.38), (0.23, 0.52, 0.34), (-0.23, 0.52, 0.34)]
    w = 0.0042
    _grid(p, low[0], low[1], top[1], top[0], 7, 3, w, "steel")
    _grid(p, low[1], low[2], top[2], top[1], 11, 3, w, "steel")
    _grid(p, low[2], low[3], top[3], top[2], 7, 3, w, "steel")
    _grid(p, low[3], low[0], top[0], top[3], 11, 3, w, "steel")
    _grid(p, low[0], low[1], low[2], low[3], 7, 6, w, "steel")
    p.tube([*top, top[0]], 0.0115, "steel", seg=6)
    p.tube([*low, low[0]], 0.0085, "steel", seg=6)
    # Kindersitzklappe und Griff
    p.b((0, 0.79, 0.385), (0.42, 0.26, 0.012), "tint", 0.004, rot=(0.08, 0, 0))
    for s in (-1, 1):
        p.tube([(s * 0.30, 1.00, 0.38), (s * 0.30, 1.05, 0.50), (s * 0.29, 1.06, 0.55)], 0.012, "steel", seg=6)
    p.cyl((0, 1.06, 0.55), 0.021, 0.58, "tint", "x", seg=12, r=0.005)
    for s in (-1, 1):
        p.cyl((s * 0.285, 1.06, 0.55), 0.026, 0.035, "ink", "x", seg=10, r=0.005)
    # Fahrgestell
    for s in (-1, 1):
        p.tube([(s * 0.29, 0.98, 0.39), (s * 0.25, 0.44, 0.44), (s * 0.24, 0.20, 0.44), (s * 0.23, 0.155, 0.38), (s * 0.18, 0.155, -0.40), (s * 0.18, 0.21, -0.46)],
               0.013, "steel", seg=6)
        p.bar((s * 0.21, 0.55, -0.02), (s * 0.205, 0.16, -0.02), 0.010, "steel")
        for z, x in ((0.40, 0.23), (-0.40, 0.18)):
            p.b((s * x, 0.115, z), (0.045, 0.06, 0.04), "steel", 0.004)
            p.cyl((s * x, 0.055, z + 0.012), 0.055, 0.028, "ink", "x", seg=12, r=0.006)
            p.cyl((s * x, 0.055, z + 0.012), 0.020, 0.034, "steel", "x", seg=8, r=0.0)
    p.bar((-0.18, 0.155, -0.36), (0.18, 0.155, -0.36), 0.009, "steel")
    for k in range(5):
        p.bar((-0.21 + 0.0, 0.158, -0.24 + k * 0.14), (0.21, 0.158, -0.24 + k * 0.14), w, "steel", 4)
    p.build()


def cart_bay():
    """Sammelbox für Einkaufswagen: zwei Bügel und ein Schild. Öffnung nach -Z."""
    p = M("cart_bay")
    for s in (-1, 1):
        x = s * 0.44
        p.tube([(x, 0.0, -1.25), (x, 0.66, -1.25), (x, 0.80, -1.20), (x, 0.86, -1.08), (x, 0.86, 1.08), (x, 0.80, 1.20), (x, 0.66, 1.25), (x, 0.0, 1.25)], 0.024, "tint", seg=8)
        p.bar((x, 0.46, -1.25), (x, 0.46, 1.25), 0.017, "tint", 8)
        for z in (-1.25, 0.0, 1.25):
            p.cyl((x, 0.008, z), 0.06, 0.016, "steel", seg=12, r=0.004)
        p.bar((x, 0.0, 0.0), (x, 0.86, 0.0), 0.017, "tint", 8)
    p.bar((-0.44, 0.86, 1.22), (0.44, 0.86, 1.22), 0.020, "tint", 8)
    p.bar((0, 0.86, 1.22), (0, 1.62, 1.22), 0.018, "steel", 8)
    p.b((0, 1.72, 1.215), (0.70, 0.40, 0.030), "tint", 0.014)
    with p.on("-z", (0, 1.72, 1.2)) as q:
        q.ink(rect(0, 0, 0.63, 0.33), "white", 1, r=0.03)
        # Wagen als Piktogramm
        q.ink(band([(-0.24, 0.08), (-0.19, 0.08), (-0.155, -0.06), (0.0, -0.06)], 0.018), "ink", 2)
        q.ink([(-0.175, 0.055), (-0.145, -0.03), (0.0, -0.03), (0.03, 0.055)][::-1], "ink", 2)
        for x in (-0.13, -0.02):
            q.ink(circle(x, -0.095, 0.019, 10), "ink", 2)
    p.build()


# --- Fahnen und Schlauchmann -------------------------------------------------------------------

def _pole_x(y):
    t = max(0.0, (y - 2.75) / 1.05)
    return 0.52 * t ** 2.2


def flag_pole():
    """Gebogener Mast mit Kreuzfuß und Wassersack."""
    p = M("flag_pole")
    for a in (0.0, math.pi / 2):
        p.b((0, 0.022, 0), (1.0, 0.028, 0.05), "steel", 0.006, rot=(0, a + math.pi / 4, 0))
    p.up([(0.03, 0.0), (0.03, 0.30), (0.055, 0.345), (0.10, 0.345), (0.13, 0.30), (0.13, 0.12), (0.10, 0.10), (0.10, 0.0)], "shop_blue", seg=22)
    p.cyl((0, 0.20, 0), 0.032, 0.34, "ink", seg=12, r=0.006)
    pts = [(0, 0.10, 0), (0, 1.4, 0)] + [(_pole_x(y), y, 0) for y in (2.75, 2.95, 3.15, 3.35, 3.55, 3.70, 3.80)]
    p.tube(pts, 0.016, "steel", seg=6)
    p.build()


def flag_cloth():
    """Fahnentuch für flag_pole; weht im Shader (world/decor/flag.gdshader), quer zur Mitte beschriftet."""
    p = M("flag_cloth")
    rows, cols = 38, 9

    def edge(y):
        """Rechter Rand: oben rund in die Mastspitze, unten schräg."""
        return 0.72 if y < 3.35 else 0.72 - 0.20 * ((y - 3.35) / 0.45) ** 2

    grid = []
    for i in range(rows + 1):
        row = []
        for k in range(cols + 1):
            u = k / cols
            y0 = 0.74 + 0.22 * u
            y = y0 + (3.80 - y0) * i / rows
            x0 = _pole_x(y) + 0.012
            row.append((x0 + (max(edge(y), x0 + 0.004) - x0) * u, y, 0.0))
        grid.append(row)
    p.sheet(grid, "tint")

    def lay(q):
        """Kleine Flächen etwas vor das Tuch, vorn und hinten."""
        q.text("SALE", 0.60, "white", 0.0, 0.0, 0.0, bold=0.03, turn=math.pi / 2)

    for side in ("-z", "+z"):
        z = -0.006 if side == "-z" else 0.006
        with p.on(side, (0.36, 1.78, z)) as q:
            lay(q)
        with p.on(side, (0.42, 2.98, z)) as q:
            q.ink(circle(0, 0, 0.20, 24), "white", 1)
            tech.bolt(q, 0, 0, 0.30, "ink", 4)
    # Aufdruck so fein zerlegen wie das Tuch, sonst schneidet er im Wind durch die Falten
    print_mats = {lib.MATS.index("white"), lib.MATS.index("ink")}
    for axis, count in ((0, 10), (1, 40)):
        for i in range(1, count):
            faces = [f for f in p.bm.faces if f.material_index in print_mats]
            geom = faces + list({e for f in faces for e in f.edges}) + list({v for f in faces for v in f.verts})
            co, no = Vector((0, 0, 0)), Vector((0, 0, 0))
            co[axis], no[axis] = 0.09 * i, 1.0
            bmesh.ops.bisect_plane(p.bm, geom=geom, plane_co=co, plane_no=no, dist=0.0005)
    p.build()


def tube_fan():
    """Gebläse des Schlauchmanns: Kasten mit Lüftergitter, Kragen und Kabel."""
    p = M("tube_fan")
    p.box((0, 0.36, 0), (0.86, 0.62, 0.86), "tint", 0.05, seg=2)
    for s in (-1, 1):
        for z in (-0.3, 0.3):
            p.b((s * 0.32, 0.025, z), (0.12, 0.05, 0.12), "ink", 0.008)
    for side in ("-z", "+z"):
        with p.on(side, (0, 0.36, -0.43 if side == "-z" else 0.43)) as q:
            q.cyl((0, 0, 0.001), 0.25, 0.012, "ink", "z", seg=28, r=0.0)
            for outline in tech.blades(0.22, 0.05, 5, 0.6, 0, 0, 3):
                q.plate(outline, "engine", 0.006, 0.012)
            for r in (0.09, 0.17, 0.25):
                q.torus((0, 0, 0.022), r, 0.007, "steel", "z", seg=24, sides=4)
            for k in range(3):
                q.b((0, 0, 0.024), (0.50, 0.012, 0.010), "steel", 0.0, rot=(0, 0, math.pi * k / 3))
    p.up([(0.66, 0.31), (0.74, 0.33), (0.80, 0.32), (0.80, 0.28), (0.66, 0.28)], "ink", seg=24)
    p.tube([(0.43, 0.14, 0.2), (0.52, 0.06, 0.24), (0.70, 0.015, 0.30), (0.95, 0.015, 0.22), (1.15, 0.015, 0.34)], 0.014, "ink", seg=5)
    p.build()


TUBE_H, TUBE_R, TUBE_ARM = 4.9, 0.27, 3.45       # auch in world/decor/tube_man.gdshader


def tube_man():
    """Schlauchmann in Ruhelage: Stoffschlauch mit Armen, Gesicht und Haarbüscheln; tanzt im Shader."""
    p = M("tube_man")
    n = 16
    rings = [[(TUBE_R * math.sin(math.tau * k / n), 0.72 + (TUBE_H - 0.72) * i / 42, TUBE_R * math.cos(math.tau * k / n)) for k in range(n)] for i in range(43)]
    bm = bmesh.new()
    vs = [[bm.verts.new(v) for v in r] for r in rings]
    for a, b in zip(vs, vs[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, "tint")
    # Bauchbinde
    for i in (14, 15):
        a, b = rings[i], rings[i + 1]
        k1 = 1.018
        p.sheet([[(v[0] * k1, v[1], v[2] * k1) for v in r + r[:1]] for r in (a, b)], "white")
    for s in (-1, 1):
        pts = [(s * (TUBE_R * 0.8 + 1.45 * i / 14), TUBE_ARM, 0.0) for i in range(15)]
        p.tube(pts, 0.13, "tint", seg=10)
        for k in range(5):                                                       # Finger
            a = (k - 2) * 0.34
            p.tube([(s * (TUBE_R * 0.8 + 1.45), TUBE_ARM + math.sin(a) * 0.05, math.cos(a) * 0.02),
                    (s * (TUBE_R * 0.8 + 1.62), TUBE_ARM + math.sin(a) * 0.17, 0.0),
                    (s * (TUBE_R * 0.8 + 1.80), TUBE_ARM + math.sin(a) * 0.30, 0.0)], 0.030, "white", seg=5)
    for k in range(9):                                                           # Haare
        a = math.tau * k / 9
        x, z = math.sin(a), math.cos(a)
        p.tube([(x * 0.23, TUBE_H - 0.04, z * 0.23), (x * 0.27, TUBE_H + 0.22, z * 0.27), (x * 0.40, TUBE_H + 0.42, z * 0.40), (x * 0.58, TUBE_H + 0.50, z * 0.58)],
               0.045, "white" if k % 2 else "tint", seg=5)

    def on_skin(x, y, lift):
        a = x / TUBE_R
        return Vector((-math.sin(a) * (TUBE_R + lift), y, -math.cos(a) * (TUBE_R + lift)))

    def patch(cx, cy, rx, ry, mat, lift):
        """Fläche, die sich um den Schlauch legt."""
        bm = bmesh.new()
        mid = bm.verts.new(on_skin(cx, cy, lift))
        ring = [bm.verts.new(on_skin(cx + rx * math.cos(math.tau * k / 16), cy + ry * math.sin(math.tau * k / 16), lift)) for k in range(16)]
        for k in range(16):
            bm.faces.new((mid, ring[k], ring[(k + 1) % 16]))
        bm.normal_update()
        for f in bm.faces:
            if f.normal.dot(Vector((f.calc_center_median().x, 0, f.calc_center_median().z))) < 0:
                f.normal_flip()
        p.merge(bm, mat)

    face = 4.18
    for s in (-1, 1):
        patch(s * 0.125, face + 0.16, 0.085, 0.120, "white", 0.012)
        patch(s * 0.115, face + 0.14, 0.042, 0.062, "ink", 0.020)
    smile = [on_skin(0.17 * math.cos(a), face - 0.06 + 0.13 * math.sin(a), 0.010) for a in [math.pi * (1.05 + 0.9 * k / 10) for k in range(11)]]
    p.tube(smile, 0.020, "ink", seg=5)
    p.build()


# --- Warteschlange --------------------------------------------------------------------------------

def queue_post():
    """Absperrpfosten mit Gurtkassette."""
    p = M("queue_post")
    p.up([(0.0, 0.0), (0.0, 0.17), (0.018, 0.175), (0.040, 0.14), (0.055, 0.05), (0.055, 0.0)], "shop_chrome", seg=20)
    p.cyl((0, 0.50, 0), 0.027, 0.92, "shop_chrome", seg=12, r=0.0)
    p.cyl((0, 0.965, 0), 0.036, 0.10, "ink", seg=14, r=0.006)
    p.up([(1.015, 0.036), (1.030, 0.034), (1.036, 0.0)], "shop_chrome", seg=14)
    p.build()


def queue_belt():
    """Gurt von einem Pfosten zum nächsten: 1,5 m entlang +X, hängt leicht durch."""
    p = M("queue_belt")
    pts = [(1.5 * k / 8, 0.965 - 0.055 * math.sin(math.pi * k / 8), 0) for k in range(9)]
    p.sheet([[(x, y + d, 0) for x, y, _z in pts] for d in (-0.024, 0.024)], "tint", 0.005)
    p.build()


def queue_sign():
    """Schild auf einem Absperrpfosten."""
    p = M("queue_sign")
    p.up([(0.0, 0.0), (0.0, 0.19), (0.018, 0.195), (0.040, 0.15), (0.055, 0.05), (0.055, 0.0)], "shop_chrome", seg=20)
    p.cyl((0, 0.62, 0), 0.024, 1.16, "shop_chrome", seg=12, r=0.0)
    p.b((0, 1.46, 0), (0.80, 0.58, 0.030), "ink", 0.014)
    p.b((0, 1.46, -0.008), (0.74, 0.52, 0.024), "shop_yellow", 0.006)
    p.build()


def tent():
    """Kuppelzelt mit offenem Eingang, Isomatte und Schlafsack: campt für den Verkaufsstart."""
    p = M("tent")
    a, b, h = 1.02, 0.82, 1.12
    n, m = 24, 8

    def pt(u, v, k=1.0):
        c, s = math.cos(v), math.sin(v)
        return (math.sin(u) * a * k * c ** 0.8, h * k * s ** 0.92, -math.cos(u) * b * k * c ** 0.8)

    door = 3.6                                                                    # Eingang: so viele Spalten breit
    bm = bmesh.new()
    grid = [[bm.verts.new(pt(math.tau * i / n, math.pi / 2 * j / m)) for i in range(n)] for j in range(m)]
    top = bm.verts.new((0, h, 0))
    for j in range(m):
        for i in range(n):
            open_ = min(i, n - 1 - i) + 0.5 < door * 0.5 * (1.0 - (j / 6.0) ** 2) if j < 6 else False
            if open_:
                continue
            q = (grid[j][i], grid[j][(i + 1) % n])
            f = bm.faces.new((*q, top)) if j == m - 1 else bm.faces.new((*q, grid[j + 1][(i + 1) % n], grid[j + 1][i]))
            f.material_index = lib.MATS.index("tint" if (i // 3) % 2 == 0 else "white")
    bm.normal_update()
    for f in bm.faces:
        if f.normal.dot(f.calc_center_median() - Vector((0, 0.2, 0))) < 0:
            f.normal_flip()
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.02)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p.merge(bm, None)
    for s in (-1, 1):                                                             # Gestänge über Kreuz
        pts = [Vector(pt(s * math.pi / 4 + (math.pi if k > 8 else 0), math.pi / 2 * ((k if k <= 8 else 16 - k) / 8), 1.02)) for k in range(17)]
        p.tube(pts, 0.012, "ink", seg=5)
    p.b((0, 0.02, 0.0), (1.80, 0.04, 1.40), "ink", 0.01)
    p.b((-0.30, 0.065, -0.10), (0.56, 0.05, 1.30), "shop_teal", 0.02)
    p.ball((-0.30, 0.16, -0.05), 0.30, "shop_red", (0.85, 0.40, 1.85), 2)
    p.ball((-0.30, 0.17, -0.62), 0.16, "white", (1.5, 0.5, 0.8), 1)
    for s in (-1, 1):                                                             # Abspannleinen
        p.bar((s * 0.80, 0.60, -0.62), (s * 1.18, 0.02, -1.02), 0.005, "shop_yellow", 4)
        p.b((s * 1.19, 0.03, -1.03), (0.02, 0.09, 0.02), "steel", 0.0, rot=(0.4, 0, s * 0.4))
    p.build()


def camp_chair():
    """Faltstuhl mit Getränkehalter."""
    p = M("camp_chair")
    w, d = 0.33, 0.27
    for s in (-1, 1):
        p.bar((s * w, 0.02, -d), (s * w, 0.62, d * 0.2), 0.013, "ink", 6)
        p.bar((s * w, 0.02, d), (s * w, 0.62, -d), 0.013, "ink", 6)
        p.bar((s * w, 0.02, d), (s * (w + 0.02), 1.02, d + 0.13), 0.013, "ink", 6)
        p.b((s * w, 0.632, -0.03), (0.075, 0.018, 0.50), "tint", 0.006)
        for z in (-d, d):
            p.cyl((s * w, 0.015, z), 0.026, 0.03, "ink", seg=8, r=0.004)
    p.bar((-w, 0.03, d), (w, 0.40, d * 0.9), 0.011, "ink", 6)
    p.bar((w, 0.03, d), (-w, 0.40, d * 0.9), 0.011, "ink", 6)
    p.bar((-w, 0.03, -d), (w, 0.40, -d * 0.9), 0.011, "ink", 6)
    p.bar((w, 0.03, -d), (-w, 0.40, -d * 0.9), 0.011, "ink", 6)
    seat = [[(x, 0.415 - 0.05 * (1 - (x / w) ** 2), z) for x in (-w, -w / 2, 0, w / 2, w)] for z in (-d, 0.0, d)]
    p.sheet(seat[::-1], "tint", 0.012)
    back = [[(x, y, d + 0.02 + (y - 0.42) * 0.20 + 0.05 * (1 - (x / w) ** 2)) for x in (-w, -w / 2, 0, w / 2, w)] for y in (0.42, 0.72, 1.02)]
    p.sheet(back, "tint", 0.012)
    p.up([(0.55, 0.0), (0.55, 0.042), (0.655, 0.046), (0.655, 0.040), (0.56, 0.036), (0.56, 0.0)], "ink", (w + 0.075, 0, -0.14), seg=12)
    p.up([(0.56, 0.0), (0.56, 0.032), (0.68, 0.032), (0.69, 0.026), (0.69, 0.0)], "shop_red", (w + 0.075, 0, -0.14), seg=12)
    p.build()


# --- Automaten -----------------------------------------------------------------------------------------

def _machine(p, title, title_mat):
    """Gehäuse eines Automaten: 0,98 × 1,95 × 0,82, Warenfach links (von vorn), Bedienfeld rechts.
    Gibt die Mitte des Warenfachs zurück."""
    w, h, d = 0.98, 1.95, 0.82
    body = tech.block((w, h - 0.08, d), "tint", (0, h / 2 + 0.04, 0), 0.035)
    lib.cut(body, tech.block((0.60, 1.18, 0.34), "ink", (0.125, 1.02, -0.40), 0.018), "DIFFERENCE")
    lib.cut(body, tech.block((0.46, 0.17, 0.30), "ink", (0.125, 0.27, -0.40), 0.018), "DIFFERENCE")
    soften(body, 0.008)
    p.skin([body])
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.cyl((sx * 0.40, 0.045, sz * 0.32), 0.045, 0.09, "ink", seg=10, r=0.008)
    f = -d / 2
    p.b((0, 1.79, f - 0.012), (0.90, 0.235, 0.035), "light", 0.012)                       # Leuchtblende
    with p.on("-z", (0, 1.79, f - 0.0297)) as q:
        size = min(0.150, 1.45 / len(title))
        q.text(title, size, title_mat, 0, 0, 0.001, bold=0.035)
    p.b((0.125, 0.29, f + 0.05), (0.43, 0.14, 0.012), "ink", 0.004, rot=(-0.25, 0, 0))       # Klappe
    p.b((0.125, 0.335, f + 0.022), (0.20, 0.022, 0.02), "steel", 0.004)
    with p.on("-z", (-0.335, 1.12, f)) as q:                                                 # Bedienfeld
        q.plate(rect(0, 0, 0.235, 0.92), "ink", -0.005, 0.012, r=0.02)
        q.ink(rect(0, 0.355, 0.17, 0.09), "shop_screen", 22, r=0.01)
        q.quads([(-0.03, 0.365, 0.08, 0.012), (-0.02, 0.343, 0.10, 0.012)], "white", 0.0144)
        for r in range(4):
            for c in range(3):
                q.b(((c - 1) * 0.055, 0.225 - r * 0.052, 0.014), (0.040, 0.036, 0.012), "white" if (r, c) != (3, 2) else "led", 0.004)
        q.b((0, -0.055, 0.014), (0.13, 0.05, 0.014), "steel", 0.005)
        q.ink(rect(0, -0.055, 0.075, 0.009), "ink", 38)
        q.b((0, -0.165, 0.016), (0.15, 0.085, 0.018), "shop_blue", 0.006)                    # Kontaktlos zahlen
        for k in range(3):
            q.ink(band(arc(-0.03, -0.165, 0.018 + k * 0.014, -0.8, 0.8, 5), 0.006), "white", 44)
        q.b((0, -0.335, 0.012), (0.14, 0.10, 0.010), "steel", 0.004)
        q.ink(rect(0, -0.342, 0.10, 0.05), "ink", 30, r=0.01)
    p.b((-0.27, 1.02, f + 0.10), (0.008, 1.12, 0.18), "ink", 0.0)
    # Glasscheibe bündig, damit Waren dahinter sichtbar bleiben
    with p.on("-z", (0.125, 1.02, f + 0.012)) as q:
        q.quads([(0, 0, 0.60, 1.18)], "glass", 0.0)
    p.b((0.125, 1.585, f + 0.06), (0.56, 0.022, 0.03), "light", 0.004)                       # Licht im Fach
    return 0.125, f


def _shelves(p, x, f, rows, y0=0.52, step=0.27, mat="steel"):
    for r in range(rows):
        y = y0 + r * step
        p.b((x, y - 0.008, f + 0.17), (0.585, 0.014, 0.26), mat, 0.003)
        p.b((x, y + 0.004, f + 0.045), (0.585, 0.034, 0.008), "white", 0.0)
        for k in range(4):
            p.b((x - 0.21 + k * 0.14, y + 0.004, f + 0.0405), (0.05, 0.018, 0.004), "ink", 0.0)


def vending_cables():
    """Automat für Kabel und Adapter."""
    p = M("vending_cables")
    x, f = _machine(p, "CABLE-O-MAT", "shop_red")
    for r in range(2):                                                               # Kabelringe an Haken
        for k in range(4):
            cx, cy = x - 0.215 + k * 0.143, 1.41 - r * 0.30
            p.bar((cx, cy + 0.085, f + 0.30), (cx, cy + 0.090, f + 0.09), 0.005, "steel", 5)
            cable_coil(p, (cx, cy, f + 0.11), 0.058, ("shop_yellow", "white", "shop_red", "paint", "spring", "pcb", "white", "shop_yellow")[r * 4 + k], 2, 0.009)
            cable_coil(p, (cx, cy, f + 0.20), 0.058, "ink", 1, 0.009)
    for r in range(2):                                                               # Adapter in Schachteln
        y = 0.47 + r * 0.24
        p.b((x, y - 0.008, f + 0.17), (0.585, 0.014, 0.26), "steel", 0.003)
        p.b((x, y + 0.002, f + 0.045), (0.585, 0.030, 0.008), "white", 0.0)
        for k in range(5):
            cx = x - 0.225 + k * 0.1125
            mat = ("spring", "paint", "shop_yellow", "pcb", "shop_red")[(k + r * 2) % 5]
            p.b((cx, y + 0.075, f + 0.13), (0.085, 0.13, 0.10), mat, 0.004)
            with p.on("-z", (cx, y + 0.080, f + 0.0795)) as q:
                q.ink(rect(0, 0, 0.060, 0.075), "white", 1, r=0.006)
                q.ink(rect(0, -0.004, 0.026, 0.036), "ink", 2, r=0.005)
                q.quads([(-0.007, 0.021, 0.006, 0.016), (0.007, 0.021, 0.006, 0.016)], "ink", 0.0013)
    p.build()


def _can(p, c, mat, r=0.031, h=0.115):
    x, y, z = c
    p.up([(0.0, r * 0.8), (h * 0.06, r), (h * 0.90, r), (h, r * 0.8), (h, 0.0)], mat, (x, y, z), seg=10)
    p.up([(h + 0.0005, 0.0), (h + 0.0005, r * 0.7), (h - 0.004, r * 0.8)][::-1], "steel", (x, y, z), seg=10)
    p.up([(h * 0.36, r * 0.9), (h * 0.36, r * 1.012), (h * 0.62, r * 1.012), (h * 0.62, r * 0.9)], "white", (x, y, z), seg=10)


def vending_drinks():
    """Getränkeautomat mit Dosen und Flaschen, seitlich eine große Dose."""
    p = M("vending_drinks")
    x, f = _machine(p, "HYDR8.EXE", "shop_blue")
    _shelves(p, x, f, 4)
    kinds = ("shop_red", "shop_blue", "shop_yellow", "pcb")
    for r in range(4):
        for k in range(7):
            cx = x - 0.243 + k * 0.081
            y = 0.52 + r * 0.27
            if r == 1:                                                               # Flaschen
                p.up([(0.0, 0.0), (0.0, 0.028), (0.12, 0.028), (0.155, 0.012), (0.18, 0.012), (0.18, 0.0)], kinds[(k // 2) % 4], (cx, y, f + 0.10), seg=8)
                p.up([(0.18, 0.0), (0.18, 0.015), (0.197, 0.015), (0.197, 0.0)], "white", (cx, y, f + 0.10), seg=8)
            else:
                _can(p, (cx, y, f + 0.10), kinds[(k // 2 + r) % 4])
    for side, s in (("+x", 1), ("-x", -1)):                                          # Seitenbild
        with p.on(side, (s * 0.4905, 1.05, 0.0)) as q:
            q.ink(lib.rounded(rect(0, 0, 0.36, 0.86), 0.05, 4), "white", 2)
            q.ink(lib.rounded(rect(0, 0, 0.32, 0.82), 0.04, 4), "shop_red", 4)
            q.ink(ellipse(0, 0, 0.15, 0.15, 24), "white", 6)
            q.ink(star(0, 0, 0.115, 0.05, 5), "shop_yellow", 8)
            q.quads([(0, 0.38, 0.22, 0.035), (0, -0.38, 0.22, 0.035)], "steel", 0.0040)
    p.build()


def vending_snacks():
    """Snackautomat mit Tüten und Riegeln in Spiralen."""
    p = M("vending_snacks")
    x, f = _machine(p, "SNACK OVERFLOW", "shop_red")
    _shelves(p, x, f, 4)
    mats = ("shop_yellow", "shop_red", "paint", "spring", "pcb", "shop_blue")
    for r in range(4):
        y = 0.52 + r * 0.27
        if r % 2 == 0:                                                               # Riegel
            for k in range(6):
                cx = x - 0.235 + k * 0.094
                mat = mats[(k // 2 + r) % 6]
                p.b((cx, y + 0.075, f + 0.10), (0.052, 0.14, 0.020), mat, 0.006)
                p.b((cx, y + 0.075, f + 0.10), (0.053, 0.045, 0.021), "white", 0.0)
        else:                                                                        # Tüten
            for k in range(4):
                cx = x - 0.215 + k * 0.143
                mat = mats[(k + r) % 6]
                p.ball((cx, y + 0.095, f + 0.115), 0.060, mat, (0.98, 1.35, 0.55), 1)
                for e in (-1, 1):
                    p.b((cx, y + 0.095 + e * 0.080, f + 0.115), (0.105, 0.022, 0.008), mat, 0.0)
                with p.on("-z", (cx, y + 0.095, f + 0.079)) as q:
                    q.ink(circle(0, 0, 0.030, 12), "white", 1)
        for k in range(4):                                                           # Spiralen
            cx = x - 0.215 + k * 0.143
            p.torus((cx, y + 0.05, f + 0.06), 0.044, 0.0035, "steel", "z", seg=12, sides=4)
    p.build()


BUILD = [display_boxes, display_pc, sale_star, a_board, chalk_board, mascot, cart, cart_bay, flag_pole, flag_cloth, tube_fan, tube_man,
         queue_post, queue_belt, queue_sign, tent, camp_chair, vending_cables, vending_drinks, vending_snacks]
GROUPS = [
    ("auslage", ["display_boxes", "display_pc"], (-0.15, 0.25, -1.0)),
    ("aufsteller", ["a_board", "chalk_board", "mascot", "sale_star", "queue_sign"], (-0.3, 0.2, -1.0)),
    ("wagen", ["cart", "cart_bay", "camp_chair", "tent", "queue_post", "queue_belt"], (-0.6, 0.45, -0.9)),
    ("wind", ["flag_pole", "flag_cloth", "tube_fan", "tube_man"], (-0.3, 0.1, -1.0)),
    ("automaten", ["vending_cables", "vending_drinks", "vending_snacks"], (-0.45, 0.2, -1.0)),
]
