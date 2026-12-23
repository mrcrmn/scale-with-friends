"""Café „Bean There“ und „Mesa Diner“: Terrasse, Kaffeetheke, Lastenrad, Lichterkette; Leuchtreklame,
Dachburger, Sitzecke, Jukebox, Zapfsäulen und Steppenläufer."""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from shops_parts import M, arc, at, band, bulb, carton, circle, cup, ellipse, rect, star, wheel
from tech_parts import soften


# --- Gebäck -----------------------------------------------------------------------------------

def cake(p, c, r, layers, gap=0.0, turn=0.0, seg=14):
    """Torte aus Schichten [(Höhe, Material)]; gap: fehlendes Stück im Bogenmaß."""
    x, y, z = c
    for h, mat in layers:
        if gap:
            pts = [(0.0, 0.0)] + arc(0, 0, r, turn + gap, turn + math.tau, seg)
        else:
            pts = circle(0, 0, r, seg)
        with p.on("+y", (x, y, z)) as q:
            q.plate(pts, mat, 0.0, h)
        y += h
    return y


def donut(p, c, r, glaze, seg=14):
    x, y, z = c
    t = r * 0.42
    p.torus((x, y + t * 0.8, z), r - t, t * 0.9, "shop_bun", "y", seg=seg, sides=6)
    prof = [(t * 0.72 + t * 0.95 * math.sin(a), r - t + t * 0.95 * math.cos(a)) for a in (0.0, 0.8, math.pi / 2, 2.34, math.pi)]
    p.up(prof, glaze, (x, y + t * 0.15, z), seg=seg)


def croissant(p, c, s, yaw=0.0):
    with p.placed(at(*c, yaw)) as q:
        for k in range(5):
            a = (k - 2) * 0.62
            f = 1.0 - 0.27 * abs(k - 2)
            q.blob((math.sin(a) * s * 0.8, s * 0.30 * f, -math.cos(a) * s * 0.55 + s * 0.4), s * 0.36, "shop_bun", 6, 4, (0.95, 0.85 * f, 1.15 * f), (0, -a, 0))


# --- Terrasse ----------------------------------------------------------------------------------

def _bistro(p, h, r):
    """Runder Tisch mit gusseisernem Fuß."""
    p.up([(h, 0.0), (h, r - 0.012), (h - 0.012, r), (h - 0.030, r), (h - 0.036, r - 0.02), (h - 0.036, 0.0)][::-1], "white", seg=28)
    p.up([(h - 0.052, 0.0), (h - 0.052, r - 0.012), (h - 0.028, r + 0.008), (h - 0.012, r + 0.008), (h - 0.012, r - 0.004)], "shop_chrome", seg=28)
    p.up([(0.06, 0.0), (0.06, 0.05), (0.12, 0.034), (h * 0.5, 0.026), (h - 0.12, 0.030), (h - 0.05, 0.10), (h - 0.05, 0.0)], "ink", seg=12)
    for k in range(3):
        a = math.tau * k / 3 + 0.3
        c, s = math.cos(a), math.sin(a)
        p.tube([(c * 0.03, 0.13, s * 0.03), (c * 0.14, 0.09, s * 0.14), (c * 0.25, 0.025, s * 0.25), (c * 0.31, 0.022, s * 0.31)], 0.020, "ink", seg=6)


def bistro_table():
    """Tisch mit zwei Tassen, Kuchenteller und aufgeklapptem Laptop: jemand gründet hier gerade etwas."""
    p = M("bistro_table")
    h = 0.76
    _bistro(p, h, 0.38)
    cup(p, 0.22, h, -0.12, drink="shop_choco")
    with p.placed(at(-0.07, h, 0.02, 0.5)) as q:
        q.b((0, 0.010, 0), (0.33, 0.016, 0.23), "steel", 0.004)
        q.quads_xz([(-0.13 + k * 0.029, -0.02 + r * 0.032, 0.024, 0.026) for r in range(3) for k in range(10)], "ink", 0.0186)
        q.b((0, 0.115, 0.150), (0.33, 0.215, 0.010), "steel", 0.004, rot=(0.28, 0, 0))
        q.b((0, 0.115, 0.1436), (0.305, 0.190, 0.002), "shop_screen", 0.0, rot=(0.28, 0, 0))
        with q.placed(at(0, 0.115, 0.1424, 0, 0.28)) as f:
            with f.on("-z", (0, 0, 0)) as g:
                g.ink(band([(-0.12, -0.06), (-0.03, -0.045), (0.03, -0.01), (0.07, 0.035), (0.10, 0.075)], 0.010), "led", 2)
                g.quads([(-0.08, 0.055, 0.09, 0.012), (-0.095, 0.03, 0.06, 0.010)], "white", 0.0012)
        with q.placed(at(0, 0.115, 0.1552, 0, 0.28)) as f:
            with f.on("+z", (0, 0, 0)) as g:
                g.ink(circle(-0.09, 0.03, 0.026, 12), "shop_yellow", 1)
                g.ink(rect(0.05, 0.04, 0.09, 0.035), "shop_red", 1, r=0.006)
                g.ink(rect(0.04, -0.04, 0.05, 0.05), "shop_teal", 1, r=0.006)
    p.up([(0.0, 0.0), (0.004, 0.06), (0.012, 0.085), (0.016, 0.085), (0.008, 0.058), (0.008, 0.0)], "white", (0.13, h, 0.20), seg=14)
    croissant(p, (0.13, h + 0.008, 0.195), 0.055, 0.7)
    p.build()


def high_table():
    """Stehtisch mit Bechern, Muffin und Serviettenbox."""
    p = M("high_table")
    h = 1.08
    _bistro(p, h, 0.34)
    for x, z, m in ((0.17, -0.10, "white"), (-0.16, 0.09, "white")):
        p.up([(0.0, 0.0), (0.0, 0.032), (0.105, 0.042), (0.105, 0.0)], m, (x, h, z), seg=12)
        p.up([(0.030, 0.034), (0.030, 0.0365), (0.075, 0.0412), (0.075, 0.038)], "card", (x, h, z), seg=12)
        p.up([(0.105, 0.0), (0.105, 0.045), (0.114, 0.045), (0.120, 0.038), (0.120, 0.0)], "ink", (x, h, z), seg=12)
    p.b((-0.10, h + 0.035, -0.15), (0.12, 0.07, 0.08), "shop_chrome", 0.010)
    p.b((-0.10, h + 0.080, -0.15), (0.09, 0.03, 0.02), "white", 0.0)
    p.up([(0.0, 0.0), (0.0, 0.026), (0.045, 0.036), (0.045, 0.0)], "shop_red", (0.12, h, 0.14), seg=10)
    p.blob((0.12, h + 0.052, 0.14), 0.042, "shop_choco", 10, 6, (1, 0.75, 1))
    p.build()


def cafe_chair():
    """Bistrostuhl: Bügel aus Bugholz, Sitz und Geflecht in der Farbe. Sitzhöhe 0,46, Lehne hinten (+Z)."""
    p = M("cafe_chair")
    r = 0.21
    p.up([(0.445, 0.0), (0.445, r), (0.460, r + 0.012), (0.472, r), (0.472, r - 0.03), (0.462, 0.0)], "tint", seg=22)
    p.torus((0, 0.452, 0), r + 0.004, 0.014, "wood", "y", seg=22, sides=6)
    for sx in (-1, 1):
        p.tube([(sx * 0.145, 0.45, -0.145), (sx * 0.16, 0.22, -0.165), (sx * 0.185, 0.0, -0.195)], 0.015, "wood", seg=6)
        p.tube([(sx * 0.135, 0.45, 0.15), (sx * 0.15, 0.22, 0.185), (sx * 0.175, 0.0, 0.235)], 0.015, "wood", seg=6)
    p.torus((0, 0.20, 0.01), 0.170, 0.009, "wood", "y", seg=18, sides=5)

    def bow(w, top, n=12):
        out = []
        for k in range(n + 1):
            a = math.pi * k / n
            y = 0.46 + (top - 0.46) * (math.sin(a) ** 0.55 if 0 < k < n else 0.0)
            x = math.cos(a) * w * (0.74 + 0.26 * math.sin(a))
            out.append((x, y, math.sqrt(r * r - (w * 0.74) ** 2) + (y - 0.46) * 0.17))
        return out
    p.tube(bow(0.20, 0.92), 0.0155, "wood", seg=6)
    p.tube(bow(0.115, 0.80), 0.0115, "wood", seg=6)
    p.build()


def parasol():
    """Sonnenschirm mit Volant, Streben und Betonfuß; Bahnen abwechselnd Farbe und Weiß."""
    p = M("parasol")
    n, R, top, rim = 8, 1.45, 2.72, 2.22
    for k in range(n):
        a0, a1 = math.tau * k / n, math.tau * (k + 1) / n
        mat = "tint" if k % 2 == 0 else "white"
        rows = []
        for j in range(5):                                                        # Bahn hängt zwischen den Streben durch
            t = 0.05 + 0.95 * j / 4
            row = []
            for i in range(4):
                u = i / 3
                a = a0 + (a1 - a0) * u
                flat = math.cos(math.pi / n) / math.cos((u - 0.5) * math.tau / n)
                y = top - (top - rim) * t ** 1.15 - 0.05 * t * math.sin(math.pi * u) * t
                row.append((math.sin(a) * R * t * flat, y, math.cos(a) * R * t * flat))
            rows.append(row)
        p.sheet(rows, mat, 0.012)
        edge = rows[-1]
        hem = [[(x * 1.004, y - d - (0.045 * math.sin(math.pi * i / 3) if d else 0.0), z * 1.004) for i, (x, y, z) in enumerate(edge)] for d in (0.0, 0.13)]
        p.sheet(hem, "white" if k % 2 == 0 else "tint", 0.010)
        c, s = math.cos(a0), math.sin(a0)
        p.bar((s * 0.03, top - 0.05, c * 0.03), (s * (R - 0.02), rim + 0.005, c * (R - 0.02)), 0.010, "wood", 5)
        p.bar((s * 0.03, 1.95, c * 0.03), (s * R * 0.52, top - (top - rim) * 0.52 ** 1.15 - 0.02, c * R * 0.52), 0.009, "wood", 5)
    p.cyl((0, 1.38, 0), 0.026, 2.68, "wood", seg=10, r=0.0)
    p.cyl((0, 1.95, 0), 0.042, 0.07, "wood", seg=10, r=0.006)
    p.up([(top - 0.05, 0.0), (top - 0.05, 0.085), (top + 0.01, 0.06), (top + 0.05, 0.02), (top + 0.07, 0.034), (top + 0.10, 0.030), (top + 0.12, 0.0)], "wood", seg=12)
    p.up([(0.0, 0.0), (0.0, 0.27), (0.035, 0.285), (0.075, 0.26), (0.095, 0.07), (0.20, 0.055), (0.20, 0.0)], "concrete", seg=20)
    p.build()


# --- Kaffeetheke ------------------------------------------------------------------------------------

def coffee_bar():
    """Straßentheke: links (vom Gast aus) Kuchenvitrine, rechts Siebträger und Mühle. 2,7 × 0,72 m."""
    p = M("coffee_bar")
    w, d, h = 2.7, 0.72, 1.02
    p.b((0, 0.05, 0.02), (w - 0.12, 0.10, d - 0.12), "ink", 0.006)
    p.b((0, 0.52, 0.02), (w - 0.04, 0.86, d - 0.06), "shop_choco", 0.010)
    n = 24
    for k in range(n):                                                             # Lattenfront
        x = -w / 2 + 0.06 + (w - 0.12) * k / (n - 1)
        p.b((x, 0.52, -d / 2 + 0.035), (0.075, 0.86, 0.030), "wood", 0.0)
    p.b((0, h - 0.03, 0), (w, 0.06, d), "white", 0.016)
    p.b((0, h - 0.075, -0.005), (w - 0.03, 0.035, d - 0.01), "wood", 0.006)
    # Wappen auf den Latten
    with p.on("-z", (0.0, 0.54, -d / 2 + 0.019)) as q:
        q.cyl((0, 0, 0.012), 0.265, 0.024, "shop_yellow", "z", seg=32, r=0.006)
        for s in (-1, 1):                                                          # Kaffeebohne
            half = [(s * 0.020 + 0.0 * k, 0.17 * math.cos(math.pi * k / 10)) for k in (0,)]
            curve = [(s * 0.012 + 0.030 * math.sin(math.tau * k / 10), 0.17 - 0.034 * k) for k in range(11)]
            rim = [(s * 0.13 * math.sin(math.pi * k / 10) + s * 0.012, 0.17 - 0.034 * k) for k in range(11)]
            q.plate(curve + rim[::-1] if s > 0 else rim + curve[::-1], "shop_choco", 0.020, 0.036)
    # Vitrine
    x0, vw, vh, y = -0.78, 1.02, 0.50, h
    p.b((x0, y + 0.025, 0.03), (vw, 0.05, 0.50), "wood", 0.008)
    p.b((x0, y + vh, 0.06), (vw, 0.030, 0.44), "wood", 0.008)
    for s in (-1, 1):
        p.b((x0 + s * (vw / 2 - 0.012), y + vh / 2, 0.255), (0.024, vh, 0.03), "wood", 0.004)
        p.bar((x0 + s * (vw / 2 - 0.012), y + 0.05, -0.205), (x0 + s * (vw / 2 - 0.012), y + vh, -0.150), 0.007, "shop_chrome", 6)
    p.b((x0, y + 0.27, 0.075), (vw - 0.05, 0.010, 0.32), "shop_chrome", 0.0)
    p.b((x0, y + vh - 0.022, -0.11), (vw - 0.08, 0.014, 0.03), "light", 0.004)
    glass = [[(x0 - vw / 2 + 0.01, y + 0.05, -0.205), (x0 + vw / 2 - 0.01, y + 0.05, -0.205)], [(x0 - vw / 2 + 0.01, y + vh - 0.01, -0.150), (x0 + vw / 2 - 0.01, y + vh - 0.01, -0.150)]]
    p.sheet(glass, "glass")
    for s in (-1, 1):
        x = x0 + s * (vw / 2 - 0.012)                                           # mittig in der Strebe
        side = [[(x, y + 0.05, -0.20), (x, y + 0.05, 0.25)], [(x, y + vh - 0.01, -0.15), (x, y + vh - 0.01, 0.25)]]
        p.sheet(side if s < 0 else [r[::-1] for r in side], "glass")

    def plate_(x, yy, z, r):
        p.up([(0.0, 0.0), (0.0, r * 0.45), (0.018, r), (0.024, r), (0.012, 0.0)], "white", (x, yy, z), seg=14)
        return yy + 0.016
    b, t = y + 0.05, y + 0.276
    yy = plate_(x0 + 0.32, b, 0.03, 0.155)                                         # Schokotorte, ein Stück fehlt
    cake(p, (x0 + 0.32, yy, 0.03), 0.125, [(0.035, "shop_choco"), (0.012, "white"), (0.035, "shop_choco"), (0.012, "white"), (0.030, "shop_choco")], 0.75, 0.85)
    for k in range(6):
        a = 1.95 + k * 0.82
        p.blob((x0 + 0.32 + math.cos(a) * 0.09, yy + 0.132, 0.03 - math.sin(a) * 0.09), 0.018, "shop_red", 6, 4)
    yy = plate_(x0 - 0.01, b, 0.03, 0.145)                                         # Erdbeertorte
    cake(p, (x0 - 0.01, yy, 0.03), 0.118, [(0.030, "shop_bun"), (0.016, "shop_pink"), (0.030, "shop_bun"), (0.022, "white")], 0.6, 2.2)
    for k in range(7):
        a = 2.9 + k * 0.78
        p.blob((x0 - 0.01 + math.cos(a) * 0.080, yy + 0.108, 0.03 - math.sin(a) * 0.080), 0.021, "shop_red", 6, 4, (1, 1.2, 1))
    for r in range(2):                                                             # Donuts
        for k in range(2):
            donut(p, (x0 - 0.25 - k * 0.135, b + r * 0.055, 0.07 - r * 0.012 - k * 0.01), 0.062, ("shop_pink", "shop_choco", "white", "shop_yellow")[r * 2 + k], 10)
    for k in range(4):
        croissant(p, (x0 + 0.38 - k * 0.135, t, 0.06), 0.072, 0.3)
    for k in range(3):                                                             # Muffins
        x = x0 - 0.17 - k * 0.115
        p.up([(0.0, 0.0), (0.0, 0.030), (0.050, 0.042), (0.050, 0.0)], ("shop_teal", "shop_yellow", "shop_red")[k], (x, t, 0.05), seg=10)
        p.blob((x, t + 0.058, 0.05), 0.048, ("shop_choco", "shop_bun", "shop_choco")[k], 8, 5, (1, 0.75, 1))
        p.blob((x, t + 0.096, 0.05), 0.014, "shop_red", 6, 4)
    for k, x in enumerate((0.32, 0.0, -0.32)):                                     # Preisfähnchen
        p.b((x0 + x, b + 0.028, -0.150), (0.085, 0.050, 0.004), "white", 0.0, rot=(0.25, 0, 0))
    # Siebträger, Gruppen zum Gast
    x1 = 0.70
    for s in (-1, 1):
        poly = [(-0.21, 0.05), (0.21, 0.05), (0.23, 0.40), (0.16, 0.46), (-0.17, 0.46), (-0.23, 0.38), (-0.20, 0.30), (-0.05, 0.27), (-0.05, 0.12), (-0.21, 0.10)]
        ob = [(z, yy) for z, yy in poly]
        with p.placed(at(x1 + s * 0.36, h, 0.02)) as q:
            q.merge(lib.vol_side([(z, yy) for z, yy in ob], -0.020, 0.020, 0.02, 0.006), "shop_red")
        for z in (-0.16, 0.17):
            p.cyl((x1 + s * 0.36, h + 0.025, 0.02 + z), 0.024, 0.05, "ink", seg=10, r=0.004)
    p.b((x1, h + 0.345, 0.03), (0.70, 0.22, 0.40), "shop_chrome", 0.020)            # Kessel
    p.b((x1, h + 0.19, 0.13), (0.70, 0.18, 0.18), "shop_chrome", 0.010)
    p.b((x1, h + 0.075, -0.04), (0.70, 0.050, 0.34), "ink", 0.008)                  # Abtropfblech
    p.quads_xz([(x1 - 0.30 + k * 0.05, -0.08, 0.028, 0.20) for k in range(13)], "shop_chrome", h + 0.1006)
    with p.on("-z", (x1, h + 0.36, -0.172)) as q:
        q.cyl((0, 0.02, 0.003), 0.045, 0.014, "ink", "z", seg=18, r=0.003)          # Manometer
        q.cyl((0, 0.02, 0.009), 0.037, 0.006, "white", "z", seg=18, r=0.0)
        q.b((0.010, 0.030, 0.0126), (0.030, 0.004, 0.002), "shop_red", 0.0, rot=(0, 0, 0.8))
        for s in (-1, 1):
            for k in range(3):
                q.cyl((s * (0.13 + k * 0.055), 0.02, 0.004), 0.014, 0.012, "led" if (s, k) == (1, 0) else "ink", "z", seg=8, r=0.0)
    for s in (-1, 1):                                                              # Brühgruppen
        gx = x1 + s * 0.17
        p.cyl((gx, h + 0.255, -0.09), 0.052, 0.085, "shop_chrome", seg=14, r=0.0)
        p.cyl((gx, h + 0.200, -0.09), 0.044, 0.035, "shop_chrome", seg=14, r=0.0)
        p.tube([(gx, h + 0.200, -0.13), (gx, h + 0.198, -0.175)], 0.010, "shop_chrome", seg=6)
        p.cyl((gx, h + 0.190, -0.235), 0.018, 0.13, "shop_choco", "z", seg=10, r=0.006)
        for e in (-1, 1):
            p.bar((gx + e * 0.012, h + 0.185, -0.09), (gx + e * 0.016, h + 0.158, -0.09), 0.006, "shop_chrome", 6)
        p.up([(0.0, 0.0), (0.0, 0.020), (0.045, 0.030), (0.045, 0.0)], "white", (gx, h + 0.1008, -0.09), seg=12)
        p.tube([(x1 + s * 0.31, h + 0.25, -0.14), (x1 + s * 0.325, h + 0.22, -0.19), (x1 + s * 0.325, h + 0.12, -0.20)], 0.007, "shop_chrome", seg=6)
    for z in (-0.13, 0.19):                                                        # Tassen auf dem Kessel
        p.bar((x1 - 0.34, h + 0.485, z), (x1 + 0.34, h + 0.485, z), 0.006, "shop_chrome", 5)
    for k in range(6):
        for z in (-0.06, 0.09):
            if (k, z) == (2, -0.06):
                continue
            p.up([(0.0, 0.0), (0.0, 0.034), (0.055, 0.040), (0.055, 0.0)], ("white", "shop_teal", "white")[k % 3], (x1 - 0.28 + k * 0.112, h + 0.456, z), seg=7)
    # Mühle
    xg = 0.11
    p.b((xg, h + 0.16, 0.05), (0.15, 0.32, 0.20), "ink", 0.014)
    p.b((xg, h + 0.012, -0.03), (0.17, 0.024, 0.32), "ink", 0.006)
    p.b((xg, h + 0.235, -0.075), (0.07, 0.06, 0.06), "shop_chrome", 0.010)
    p.up([(0.32, 0.0), (0.32, 0.045), (0.36, 0.050), (0.50, 0.095), (0.50, 0.0)], "shop_choco", (xg, h, 0.05), seg=14)
    p.up([(0.50, 0.0), (0.50, 0.100), (0.525, 0.092), (0.535, 0.0)], "ink", (xg, h, 0.05), seg=14)
    # Trinkgeldglas und Becherstapel
    p.up([(0.0, 0.0), (0.0, 0.050), (0.045, 0.053), (0.045, 0.0)], "shop_yellow", (-0.13, h, -0.20), seg=12)
    p.up([(0.0, 0.056), (0.13, 0.058), (0.14, 0.050), (0.14, 0.046)], "glass", (-0.13, h, -0.20), seg=14)
    for k in range(5):
        p.up([(0.0, 0.034), (0.085, 0.044), (0.090, 0.046), (0.090, 0.0)], "white", (1.23, h + k * 0.028, -0.10), seg=8)
        p.up([(0.0, 0.034), (0.085, 0.044), (0.090, 0.046), (0.090, 0.0)], "white", (1.23, h + k * 0.028, 0.05), seg=8)
    p.build()


def cargo_bike():
    """Lastenrad des Cafés, fährt nach -Z: Holzkiste mit Kaffeesäcken zwischen den Rädern."""
    p = M("cargo_bike")
    rz, fz, R, r = 0.92, -1.20, 0.34, 0.25
    wheel(p, (0, R, rz), R, 0.050, "x", "shop_chrome", "steel", 26, 12)
    wheel(p, (0, r, fz), r, 0.050, "x", "shop_chrome", "steel", 22, 10)
    bb = (0, 0.29, 0.42)
    p.tube([(0, 0.36, fz + 0.36), (0, 0.24, fz + 0.52), (0, 0.22, -0.40), (0, 0.23, 0.18), bb], 0.028, "tint", seg=8)
    p.tube([bb, (0, 0.86, 0.60)], 0.022, "tint", seg=8)                              # Sattelrohr
    p.tube([(0, 0.24, 0.10), (0, 0.98, -0.02)], 0.024, "tint", seg=8)                # Steuerrohr hinten
    p.tube([(0, 0.62, 0.045), (0, 0.70, 0.555)], 0.020, "tint", seg=8)
    for s in (-1, 1):
        p.tube([(0.0, 0.72, 0.56), (s * 0.055, 0.52, 0.74), (s * 0.055, R, rz)], 0.011, "tint", seg=6)
        p.tube([(s * 0.02, 0.29, 0.42), (s * 0.055, 0.31, 0.66), (s * 0.055, R, rz)], 0.012, "tint", seg=6)
        p.tube([(s * 0.03, 0.40, fz + 0.30), (s * 0.055, 0.42, fz + 0.12), (s * 0.055, r, fz)], 0.013, "tint", seg=6)
        p.tube([(s * 0.055, R, rz), (s * 0.10, 0.70, rz + 0.04)], 0.007, "ink", seg=5)
    p.tube([(0, 0.42, fz + 0.16), (0, 0.54, fz + 0.16)], 0.020, "tint", seg=8)
    p.tube([(0, 0.40, fz + 0.18), (0, 0.42, fz + 0.36)], 0.022, "tint", seg=8)
    p.tube([(0.05, 0.36, fz + 0.12), (0.07, 0.19, -0.7), (0.07, 0.19, 0.06), (0.03, 0.30, 0.10)], 0.008, "steel", seg=5)   # Lenkstange
    # Lenker, Sattel, Lampe, Klingel
    p.tube([(0, 0.98, -0.02), (0, 1.10, -0.04)], 0.016, "shop_chrome", seg=8)
    p.tube([(-0.29, 1.12, 0.18), (-0.25, 1.13, 0.02), (-0.10, 1.10, -0.05), (0.10, 1.10, -0.05), (0.25, 1.13, 0.02), (0.29, 1.12, 0.18)], 0.012, "shop_chrome", seg=6)
    for s in (-1, 1):
        p.tube([(s * 0.265, 1.128, 0.08), (s * 0.292, 1.12, 0.19)], 0.018, "shop_choco", seg=8)
    p.blob((0.13, 1.135, -0.03), 0.026, "shop_chrome", 10, 5, (1, 0.7, 1))
    p.ball((0, 0.955, 0.63), 0.12, "shop_choco", (0.85, 0.32, 1.15), 2)
    p.ball((0, 0.950, 0.50), 0.06, "shop_choco", (0.75, 0.45, 1.5), 1)
    p.bar((0, 0.84, 0.595), (0, 0.93, 0.615), 0.014, "shop_chrome", 8)
    # Antrieb
    p.cyl((0.050, 0.29, 0.42), 0.085, 0.006, "steel", "x", seg=20, r=0.0)
    for s in (-1, 1):
        a = 0.9 if s > 0 else 0.9 + math.pi
        end = (s * 0.085, 0.29 + math.sin(a) * 0.16, 0.42 + math.cos(a) * 0.16)
        p.bar((s * 0.075, 0.29, 0.42), end, 0.010, "steel", 6)
        p.b((s * 0.125, end[1], end[2]), (0.08, 0.022, 0.07), "ink", 0.004)
    for y in (0.375, 0.215):
        p.bar((0.052, 0.29 + (y - 0.295) * 1.0, 0.42), (0.052, R + (y - 0.295) * 0.5, rz), 0.004, "ink", 4)
    # Schutzbleche und Gepäckträger
    for z, rr, a0, a1 in ((rz, R + 0.035, -0.35, 2.5), (fz, r + 0.035, 0.3, 2.9)):
        ring = [(z + rr * math.cos(a0 + (a1 - a0) * k / 10), (R if z == rz else r) + rr * math.sin(a0 + (a1 - a0) * k / 10)) for k in range(11)]
        p.sheet([[(x, y, zz) for zz, y in ring] for x in (-0.036, 0.036)], "tint", 0.006)
    p.b((0, 0.735, rz + 0.02), (0.20, 0.020, 0.36), "wood", 0.006)
    p.b((0, 0.62, rz + 0.262), (0.06, 0.06, 0.03), "rear", 0.006, rot=(-0.75, 0, 0))
    p.b((0, 0.555, fz + 0.13), (0.03, 0.05, 0.08), "ink", 0.006)
    p.cyl((0, 0.60, fz + 0.10), 0.040, 0.06, "ink", "z", seg=12, r=0.008)
    p.cyl((0, 0.60, fz + 0.066), 0.033, 0.010, "light", "z", seg=12, r=0.0)
    # Kiste: Boden, vier Wände mit Neigung
    zc, y0, y1 = -0.40, 0.27, 0.70
    p.b((0, y0 + 0.012, zc), (0.50, 0.024, 0.72), "wood", 0.004)
    for s in (-1, 1):
        p.b((s * 0.275, (y0 + y1) / 2, zc), (0.022, y1 - y0 + 0.02, 0.80), "wood", 0.006, rot=(0, 0, -s * 0.12))
        p.b((0, (y0 + y1) / 2, zc + s * 0.390), (0.58, y1 - y0 + 0.01, 0.022), "wood", 0.006, rot=(s * 0.09, 0, 0))
        p.b((s * 0.302, y1 - 0.01, zc), (0.030, 0.040, 0.84), "shop_choco", 0.008)
        p.b((0, y1 - 0.01, zc + s * 0.410), (0.63, 0.040, 0.030), "shop_choco", 0.008)
        with p.placed(at(s * 0.289, 0.485, zc, 0, 0, -s * 0.12)) as q:
            with q.on("+x" if s > 0 else "-x", (0, 0, 0)) as f:
                f.ink(circle(0, 0, 0.145, 24), "shop_yellow", 2)
                f.ink(band(arc(-0.012, 0.030, 0.075, math.pi * 1.03, math.pi * 1.97, 8), 0.016), "shop_choco", 4)
                f.ink(rect(-0.012, 0.030, 0.168, 0.016), "shop_choco", 4)
                f.ink(band(arc(0.073, 0.002, 0.026, -1.4, 1.5, 6), 0.012), "shop_choco", 4)
                for d in (-0.045, -0.005, 0.035):
                    f.ink(band([(d + 0.010 * math.sin(k * 1.5), 0.052 + k * 0.013) for k in range(5)], 0.010), "shop_choco", 4)
    for x, z, s, yaw in ((-0.10, -0.58, 1.0, 0.2), (0.11, -0.38, 0.95, -0.4), (-0.09, -0.18, 1.05, 0.5)):      # Säcke
        p.ball((x, 0.55, z), 0.17, "card", (0.95 * s, 1.35 * s, 0.75 * s), 2, (0.1, yaw, 0.08))
        p.ball((x, 0.55 + 0.17 * 1.35 * s + 0.012, z), 0.060, "card", (1.4, 0.8, 1.0), 1, (0, yaw, 0.1))
        p.torus((x, 0.55 + 0.17 * 1.35 * s - 0.022, z), 0.050, 0.013, "shop_red", "y", seg=10, sides=5)
    # Ständer
    for s in (-1, 1):
        p.tube([(s * 0.05, 0.22, -0.02), (s * 0.18, 0.012, 0.06), (s * 0.24, 0.012, 0.05)], 0.011, "steel", seg=6)
    p.build()


def light_post():
    """Holzpfosten im Betonkübel mit Haken für die Lichterkette in 2,75 m Höhe."""
    p = M("light_post")
    p.up([(0.0, 0.0), (0.0, 0.17), (0.02, 0.185), (0.30, 0.215), (0.32, 0.205), (0.32, 0.18), (0.27, 0.17), (0.27, 0.0)], "concrete", seg=18)
    p.up([(0.265, 0.172), (0.29, 0.10), (0.30, 0.0)], "bark", seg=14)
    p.cyl((0, 1.50, 0), 0.042, 2.60, "wood", seg=10, r=0.008)
    p.up([(2.79, 0.0), (2.79, 0.060), (2.82, 0.060), (2.86, 0.0)], "ink", seg=10)
    p.torus((0, 2.75, 0), 0.050, 0.008, "steel", "y", seg=12, sides=5)
    p.build()


def light_string():
    """4 m Lichterkette entlang +X, Enden auf der Höhe 0; drei Birnenfarben für das Lauflicht."""
    p = M("light_string")
    L, sag = 4.0, 0.32

    def y(x):
        return -sag * 4.0 * (x / L) * (1.0 - x / L)
    p.tube([(L * k / 16, y(L * k / 16), 0) for k in range(17)], 0.008, "ink", seg=4)
    for k in range(8):
        x = L * (k + 0.5) / 8
        bulb(p, (x, y(x) - 0.02, 0), 0.042, ("shop_bulb", "shop_bulb_b", "shop_bulb_c")[k % 3])
    p.build()


# --- Diner ---------------------------------------------------------------------------------------------

def _oval_text(q, body, size, mat, x, y, z, **kw):
    q.text(body, size, mat, x, y, z, **kw)


def diner_sign():
    """Leuchtreklame an zwei Masten, 7,6 m hoch: Tafel „MESA“, fünf gekippte Kacheln „DINER“, ein Pfeil mit
    Lauflicht, der nach +X (vom Betrachter aus nach links) unten zeigt, und ein Atomstern."""
    p = M("diner_sign")
    for x, top in ((-0.95, 6.9), (0.95, 6.9)):
        p.cyl((x, top / 2, 0), 0.10, top, "shop_chrome", seg=14, r=0.01)
        p.up([(0.0, 0.0), (0.0, 0.26), (0.05, 0.26), (0.08, 0.14), (0.16, 0.12), (0.16, 0.0)], "steel", (x, 0, 0), seg=14)
    p.b((0, 0.10, 0), (2.9, 0.20, 0.95), "concrete", 0.03)
    T = 0.20                                                                       # halbe Dicke der Kästen
    # Pfeil (von der Rückseite gespiegelt gezeichnet, deshalb alles im Vorderbild −Z)
    path = [(-1.55, 6.72), (0.2, 7.02), (1.75, 7.12), (2.42, 6.78), (2.62, 6.10), (2.62, 4.70), (2.40, 3.72), (1.70, 3.10), (0.80, 2.86)]
    width = [0.16, 0.36, 0.50, 0.56, 0.58, 0.58, 0.58, 0.58, 0.56]
    fine, wide = _smooth(path, width, 4)
    body = band(fine, wide)
    head = [(0.86, 3.44), (-0.60, 2.72), (0.86, 2.22)]
    with p.on("-z", (0, 0, 0)) as q:
        q.plate(body, "shop_yellow", -T * 0.8, T * 0.8)
        q.plate(head, "shop_yellow", -T * 0.8, T * 0.8)
        q.plate(lib.rounded([(-2.15, 4.66), (2.00, 4.86), (2.20, 6.30), (-1.95, 6.44)], 0.22, 5), "shop_red", -T, T)
        for k in range(5):
            with q.placed(at(-1.62 + k * 0.81, 4.02 + (0.05 if k % 2 else -0.04), 0, 0, 0, (0.10, -0.08, 0.06, -0.11, 0.07)[k])) as f:
                f.plate(rect(0, 0, 0.74, 0.78), "white" if k % 2 == 0 else "shop_teal", -T * 0.9, T * 0.9, r=0.10)
        # Verbindungen zu den Masten
        for y in (5.0, 6.2):
            q.b((0, y, 0), (2.2, 0.08, 0.10), "steel", 0.0)
    for side, m in (("-z", 1), ("+z", -1)):
        with p.on(side, (0, 0, 0)) as q:
            z = T
            tilt = m * 0.040
            q.text("MESA", 1.42, "shop_glow", m * 0.02, 5.48, z, bold=0.045, depth=0.05, turn=tilt)
            q.tube([(m * a, b, z + 0.05) for a, b in _closed(lib.inset(lib.rounded([(-2.15, 4.66), (2.00, 4.86), (2.20, 6.30), (-1.95, 6.44)], 0.22, 4), 0.10))], 0.026, "shop_neon", seg=5)
            letters = "DINER"
            for k in range(5):
                j = k if m > 0 else 4 - k                                         # Kachel j steht bei x = −1,62 + j·0,81 im Vorderbild
                jx, jy = -1.62 + j * 0.81, 4.02 + (0.05 if j % 2 else -0.04)
                q.text(letters[k], 0.68, "shop_red" if j % 2 == 0 else "white", m * jx, jy, z * 0.9, bold=0.04, depth=0.04, turn=m * (0.10, -0.08, 0.06, -0.11, 0.07)[j])
            # Birnen auf dem Pfeil
            pts = _spread(fine, 0.30)
            for i, (x, y) in enumerate(pts[1:]):
                mat = ("shop_bulb", "shop_bulb_b", "shop_bulb_c")[i % 3]
                q.blob((m * x, y, z * 0.8 + 0.03), 0.062, mat, 7, 4, (1, 1, 0.9))
            for i, (x, y) in enumerate(((0.62, 2.80), (0.34, 2.76), (0.06, 2.74), (-0.22, 2.73), (0.66, 3.10), (0.66, 2.48))):
                q.blob((m * x, y, z * 0.8 + 0.03), 0.062, ("shop_bulb", "shop_bulb_b", "shop_bulb_c")[i % 3], 7, 4, (1, 1, 0.9))
    # Atomstern
    c = Vector((0.95, 7.62, 0))
    p.ball(c, 0.20, "shop_neon_b", sub=2)
    dirs = [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, 0, 1), (0, 0, -1), (0.6, 0.6, 0.5), (-0.6, 0.6, 0.5), (0.6, 0.6, -0.5), (-0.6, 0.6, -0.5), (0.7, -0.5, 0.5), (-0.7, -0.5, -0.5), (0.7, -0.5, -0.5), (-0.7, -0.5, 0.5)]
    for k, d in enumerate(dirs):
        d = Vector(d).normalized()
        L = 0.62 if k < 5 else 0.44
        p.bar(c + d * 0.15, c + d * L, 0.016, "shop_chrome", 5)
        p.blob(c + d * L, 0.055, ("shop_bulb", "shop_bulb_b", "shop_bulb_c")[k % 3], 6, 4)
    p.cyl((0.95, 7.1, 0), 0.05, 0.9, "shop_chrome", seg=10, r=0.0)
    # Zusatzschild mit Platz für Schrift
    p.b((0, 1.72, 0), (1.76, 0.74, 0.14), "ink", 0.03)
    p.b((0, 1.72, 0), (1.66, 0.64, 0.156), "white", 0.02)
    p.build()


def _closed(poly):
    return [*poly, poly[0]]


def _smooth(path, width, n):
    """Catmull-Rom über die Stützpunkte, Breite mitgeführt."""
    out, wid = [], []
    P = [Vector(v) for v in path]
    for i in range(len(P) - 1):
        a, b, c, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
        for k in range(n):
            t = k / n
            v = 0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
            out.append((v.x, v.y))
            wid.append(width[i] + (width[i + 1] - width[i]) * t)
    out.append(tuple(path[-1]))
    wid.append(width[-1])
    return out, wid


def _spread(path, step):
    """Punkte in gleichem Abstand entlang eines Linienzugs."""
    out, left = [path[0]], step
    for a, b in zip(path, path[1:]):
        a, b = Vector(a), Vector(b)
        d = (b - a).length
        s = left
        while s <= d:
            v = a.lerp(b, s / d)
            out.append((v.x, v.y))
            s += step
        left = s - d
    return out


def roof_burger():
    """Riesenburger auf Stahlbeinen: statt Speck liegt eine Grafikkarte darin. Ursprung = Dachfläche."""
    p = M("roof_burger")
    n = 36
    y0 = 0.42
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        p.bar((math.cos(a) * 0.95, 0, math.sin(a) * 0.95), (math.cos(a) * 0.70, y0 + 0.06, math.sin(a) * 0.70), 0.045, "steel", 8)
        p.b((math.cos(a) * 0.95, 0.015, math.sin(a) * 0.95), (0.24, 0.03, 0.24), "steel", 0.006)
    p.up([(y0, 0.0), (y0, 0.95), (y0 + 0.05, 1.16), (y0 + 0.20, 1.26), (y0 + 0.30, 1.22), (y0 + 0.31, 0.0)], "shop_bun", seg=n)

    def ruffle(y, r, amp, waves, thick, mat, droop=0.05):
        """Gewellter Rand (Salat)."""
        m = waves * 4
        rows = []
        for rad, dy, a in ((r * 0.80, 0.02, 0.0), (r * 0.94, 0.01, 0.5), (r, -droop, 1.0)):
            rows.append([(math.sin(math.tau * k / m) * rad * (1 + 0.02 * a * math.sin(math.tau * k * 3 / m)), y + dy + a * amp * math.sin(math.tau * waves * k / m), math.cos(math.tau * k / m) * rad)
                         for k in range(m + 1)])
        p.sheet(rows[::-1], mat, thick)
    ruffle(y0 + 0.33, 1.42, 0.055, 13, 0.035, "shop_green")
    p.up([(y0 + 0.33, 0.0), (y0 + 0.33, 1.20), (y0 + 0.38, 1.27), (y0 + 0.52, 1.28), (y0 + 0.58, 1.22), (y0 + 0.58, 0.0)], "shop_choco", seg=n)
    # Käse: Quadrat, Ecken hängen herunter
    s = 1.17
    g = 8
    grid = []
    for i in range(g + 1):
        row = []
        for k in range(g + 1):
            x, z = (k / g * 2 - 1) * s, (i / g * 2 - 1) * s
            c, sn = math.cos(0.42), math.sin(0.42)
            X, Z = x * c - z * sn, x * sn + z * c
            over = max(0.0, math.hypot(X, Z) - 1.18)
            pull = 1.0 - 0.35 * over
            row.append((X * pull, y0 + 0.60 - over * 0.85, Z * pull))
        grid.append(row)
    p.sheet(grid, "shop_yellow", 0.035)
    # Grafikkarte als Einlage, ragt nach vorn heraus
    with p.placed(at(0.10, y0 + 0.675, -0.62, 0.16)) as q:
        q.b((0, 0, 0), (1.70, 0.035, 1.25), "pcb", 0.006)
        q.b((0, 0.052, -0.02), (1.60, 0.08, 1.10), "ink", 0.02)
        q.b((0, -0.002, -0.655), (0.95, 0.024, 0.07), "shop_yellow", 0.0)
        for k in range(12):
            q.b((-0.42 + k * 0.0765, -0.002, -0.656), (0.014, 0.027, 0.072), "ink", 0.0)
        for s_ in (-1, 1):
            q.cyl((s_ * 0.42, 0.096, -0.28), 0.27, 0.018, "steel", seg=22, r=0.0)
            q.cyl((s_ * 0.42, 0.108, -0.28), 0.08, 0.020, "shop_red", seg=12, r=0.0)
            with q.on("+y", (s_ * 0.42, 0.106, -0.28)) as f:
                for outline in tech.blades(0.25, 0.07, 7, 0.5, 0, 0, 2):
                    f.plate(outline, "ink", 0.0, 0.010)
    for k in range(4):                                                             # Tomaten
        a = 0.6 + k * 1.45
        p.cyl((math.cos(a) * 0.74, y0 + 0.80, math.sin(a) * 0.74 + 0.05), 0.56, 0.07, "shop_red", seg=20, r=0.02)
    ruffle(y0 + 0.86, 1.30, 0.045, 11, 0.030, "shop_green", 0.04)
    dome = [(y0 + 0.88, 0.0), (y0 + 0.88, 1.18), (y0 + 0.96, 1.28), (y0 + 1.10, 1.28), (y0 + 1.30, 1.16), (y0 + 1.48, 0.92), (y0 + 1.60, 0.58), (y0 + 1.65, 0.24), (y0 + 1.66, 0.0)]
    p.up(dome, "shop_bun", seg=n)
    rng = random.Random(7)
    for k in range(38):                                                            # Sesam
        t = 0.08 + 0.72 * ((k + 0.5) / 38) ** 0.62
        a = k * 2.39996 + rng.uniform(-0.1, 0.1)
        rad = 1.17 * t ** 0.9
        prev = dome[-1]
        yy = y0 + 1.66
        for (ya, ra), (yb, rb) in zip(dome[3:], dome[4:]):
            if rb <= rad <= ra:
                yy = yb + (ya - yb) * (rad - rb) / max(ra - rb, 1e-6)
        nrm = Vector((math.sin(a) * rad, (yy - y0 - 0.55) * 1.0, math.cos(a) * rad)).normalized()
        p.blob((math.sin(a) * rad, yy, math.cos(a) * rad), 0.052, "white", 6, 4, (0.75, 0.42, 1.25), (nrm.z * 0.9, 0, -nrm.x * 0.9))
    # Zahnstocher mit Fahne
    p.cyl((0, y0 + 2.05, 0), 0.028, 0.95, "wood", seg=8, r=0.0)
    p.ball((0, y0 + 2.55, 0), 0.075, "shop_red", sub=2)
    p.sheet([[(0.02 + 0.70 * k / 6, y0 + y + 0.04 * math.sin(k * 1.1), 0.05 * math.sin(k * 1.2)) for k in range(7)] for y in (2.06, 2.46)], "shop_red", 0.016)
    for side in ("-z", "+z"):
        with p.on(side, (0.33, y0 + 2.28, -0.075 if side == "-z" else 0.075)) as q:
            tech.bolt(q, 0, 0, 0.27, "white")
    p.build()


def diner_booth():
    """Sitzecke im Freien: zwei gepolsterte Bänke quer zu einem Tisch mit Chromrand, gedeckt."""
    p = M("diner_booth")
    for s in (-1, 1):
        x = s * 0.92
        p.b((x, 0.08, 0), (0.46, 0.14, 1.22), "shop_chrome", 0.012)
        p.b((x, 0.26, 0), (0.54, 0.24, 1.30), "white", 0.020)
        p.box((x - s * 0.01, 0.42, 0), (0.56, 0.14, 1.30), "shop_red", 0.045, seg=2)
        for z in (-0.652, 0.652):
            p.b((x + s * 0.225, 0.64, z), (0.20, 1.02, 0.026), "white", 0.012)
            p.b((x, 0.352, z), (0.55, 0.022, 0.020), "shop_chrome", 0.004)
            p.b((x + s * 0.128, 0.80, z), (0.016, 0.70, 0.032), "shop_chrome", 0.004)
        for k in range(5):                                                         # Polsterrollen
            p.box((x + s * 0.215, 0.80, -0.504 + k * 0.252), (0.16, 0.70, 0.250), "shop_red" if k % 2 == 0 else "white", 0.045, seg=2)
        p.b((x + s * 0.29, 0.62, 0), (0.05, 1.08, 1.28), "white", 0.010)
        p.box((x + s * 0.225, 1.175, 0), (0.20, 0.09, 1.28), "shop_red", 0.035, seg=2)
    h = 0.78
    p.b((0, h - 0.02, 0), (0.80, 0.045, 1.22), "shop_chrome", 0.012)
    p.b((0, h - 0.0, 0), (0.75, 0.016, 1.17), "shop_teal", 0.0)
    p.up([(0.0, 0.0), (0.0, 0.27), (0.02, 0.275), (0.05, 0.14), (0.09, 0.05), (h - 0.08, 0.045), (h - 0.04, 0.18), (h - 0.04, 0.0)], "shop_chrome", seg=18)
    t = h + 0.008
    # Halter mit Ketchup, Senf, Servietten und Karte
    z = 0.38
    p.b((0, t + 0.012, z), (0.36, 0.022, 0.15), "ink", 0.005)
    for x, m in ((0.13, "shop_red"), (0.055, "shop_yellow")):
        p.up([(0.0, 0.0), (0.0, 0.030), (0.12, 0.030), (0.135, 0.022), (0.14, 0.024), (0.155, 0.022), (0.20, 0.006), (0.205, 0.0)], m, (x, t + 0.02, z), seg=12)
    p.b((-0.09, t + 0.095, z), (0.15, 0.15, 0.11), "shop_chrome", 0.012)
    for s in (-1, 1):
        p.b((-0.09, t + 0.095, z + s * 0.056), (0.09, 0.10, 0.006), "white", 0.0)
    p.b((0.02, t + 0.13, z + 0.085), (0.22, 0.24, 0.006), "shop_yellow", 0.0, rot=(0.12, 0, 0))
    # Milchshake, Burgerkorb, Kaffee
    p.up([(0.0, 0.0), (0.0, 0.045), (0.015, 0.045), (0.025, 0.015), (0.045, 0.018), (0.075, 0.036), (0.19, 0.052), (0.19, 0.0)], "shop_pink", (0.22, t, -0.05), seg=14)
    p.blob((0.22, t + 0.205, -0.05), 0.050, "white", 10, 6, (1, 0.8, 1))
    p.blob((0.22, t + 0.250, -0.05), 0.018, "shop_red", 6, 4)
    p.bar((0.235, t + 0.15, -0.04), (0.275, t + 0.32, -0.02), 0.006, "shop_red", 5)
    cup(p, -0.24, t, 0.10, 0.042)
    with p.placed(at(-0.20, t, -0.30, 0.3)) as q:
        q.box((0, 0.025, 0), (0.30, 0.05, 0.20), "shop_red", 0.020, seg=2)
        q.b((0, 0.050, 0), (0.27, 0.006, 0.17), "white", 0.0)
        q.up([(0.05, 0.0), (0.05, 0.055), (0.075, 0.058), (0.075, 0.066), (0.088, 0.066), (0.088, 0.058), (0.115, 0.052), (0.135, 0.030), (0.140, 0.0)], "shop_bun", (0.07, 0, 0), seg=14)
        q.up([(0.074, 0.0), (0.074, 0.064), (0.089, 0.064), (0.089, 0.0)], "shop_choco", (0.07, 0, 0), seg=14)
        for k in range(9):
            q.b((-0.07 + 0.012 * (k % 3), 0.062 + 0.011 * (k // 3), -0.05 + 0.013 * k), (0.095, 0.011, 0.011), "shop_yellow", 0.0, rot=(0, k * 1.1, 0.1 * (k % 2)))
    p.build()


def jukebox():
    """Musikbox mit Leuchtbögen, Schallplatten hinter Glas, Tasten und Chromgrill."""
    p = M("jukebox")
    w, h, d = 0.98, 1.60, 0.62
    r = w / 2

    def arch(t, base=0.10, n=14):
        return [(-r + t, base)] + [(-(r - t) * math.cos(math.pi * k / n), h - r + (r - t) * math.sin(math.pi * k / n)) for k in range(n + 1)][0:] + [(r - t, base)]
    with p.on("-z", (0, 0, 0)) as q:
        q.plate(arch(0.0)[::-1], "shop_choco", -d / 2, d / 2 - 0.05)
        q.plate(arch(0.02)[::-1], "shop_red", d / 2 - 0.05, d / 2 - 0.01)
        q.plate(arch(0.215, 0.80)[::-1], "ink", d / 2 - 0.01, d / 2 + 0.002)        # Fenster
        z = d / 2 + 0.004
        for t, mat, rr in ((0.060, "shop_neon", 0.026), (0.118, "shop_neon_b", 0.022), (0.168, "shop_bulb", 0.020)):
            q.tube([(x, y, z) for x, y in arch(t, 0.16, 12)], rr, mat, seg=6)
            for s in (-1, 1):
                q.cyl((s * (r - t), 0.16, z), rr * 1.35, 0.07, "shop_chrome", "y", seg=8, r=0.004)
                q.cyl((s * (r - t), 0.80, z), rr * 1.35, 0.05, "shop_chrome", "y", seg=8, r=0.004)
        # Platten
        for k in range(5):
            x = -0.16 + k * 0.080
            q.cyl((x, 1.10, z + 0.0035 + k * 0.004), 0.117, 0.004, "steel", "z", seg=20, r=0.0)
            q.cyl((x, 1.10, z + 0.0050 + k * 0.004), 0.111, 0.004, "ink", "z", seg=20, r=0.0)
            q.cyl((x, 1.10, z + 0.007 + k * 0.004), 0.042, 0.004, ("shop_yellow", "shop_red", "shop_teal", "shop_pink", "shop_yellow")[k], "z", seg=14, r=0.0)
            q.cyl((x, 1.10, z + 0.0085 + k * 0.004), 0.008, 0.004, "ink", "z", seg=6, r=0.0)
        q.plate(rect(0, 0.93, 0.50, 0.018), "shop_chrome", z - 0.004, z + 0.030)
        q.text("BITS & BEATS", 0.072, "shop_yellow", 0, 1.285, z, bold=0.03)
        # Tastenreihe und Titelstreifen
        q.b((0, 0.755, z + 0.03), (0.60, 0.13, 0.09), "shop_chrome", 0.014)
        q.quads([(-0.225 + k * 0.09, 0.790, 0.080, 0.026) for k in range(6)], "white", z + 0.0755)
        for k in range(12):
            q.b((-0.2475 + k * 0.045, 0.735, z + 0.078), (0.034, 0.040, 0.016), "shop_red" if k % 4 == 0 else "white", 0.004)
        # Grill
        q.plate(rect(0, 0.42, 0.56, 0.50), "ink", z - 0.008, z + 0.002, r=0.03)
        for k in range(7):
            q.b((-0.225 + k * 0.075, 0.42, z + 0.010), (0.016, 0.47, 0.018), "shop_chrome", 0.0)
        q.cyl((0, 0.43, z + 0.018), 0.125, 0.026, "shop_chrome", "z", seg=24, r=0.006)
        q.cyl((0, 0.43, z + 0.030), 0.098, 0.012, "shop_red", "z", seg=24, r=0.0)
        q.ink([(x + 0.0, y + 0.43) for x, y in star(0, 0, 0.078, 0.034, 5)], "white", int((z + 0.0375) / tech.PRINT))
        q.b((0.27, 0.66, z + 0.015), (0.05, 0.075, 0.04), "steel", 0.006)
        q.b((0.27, 0.665, z + 0.0355), (0.005, 0.040, 0.003), "ink", 0.0)
    p.b((0, 0.06, 0), (w + 0.03, 0.12, d + 0.01), "ink", 0.014)
    p.b((0, 0.125, -0.002), (w + 0.015, 0.022, d + 0.008), "shop_chrome", 0.004)
    p.build()


def gas_pump():
    """Alte Zapfsäule mit Leuchtkugel, Zählwerk und Schlauch."""
    p = M("gas_pump")
    p.b((0, 0.06, 0), (0.66, 0.12, 0.52), "ink", 0.012)
    body = tech.block((0.60, 1.50, 0.46), "tint", (0, 0.87, 0), 0.0)
    soften(body, 0.05, 3)
    p.skin([body])
    p.b((0, 0.845, 0), (0.614, 0.030, 0.474), "shop_chrome", 0.008)
    p.b((0, 0.790, 0), (0.612, 0.018, 0.472), "shop_chrome", 0.006)
    for side in ("-z", "+z"):
        with p.on(side, (0, 1.20, -0.23 if side == "-z" else 0.23)) as q:
            q.plate(lib.rounded(rect(0, 0.0, 0.48, 0.60), 0.08, 5), "shop_chrome", -0.01, 0.014)
            q.plate(lib.rounded(rect(0, 0.0, 0.44, 0.56), 0.065, 5), "white", 0.0, 0.017)
            for y, n in ((0.17, 5), (0.045, 4)):
                q.plate(rect(0.0, y, 0.34, 0.085), "ink", 0.010, 0.020, r=0.01)
                for k in range(n):
                    q.quads([(-0.12 + k * 0.24 / (n - 1), y, 0.048, 0.066)], "white", 0.0206)
                    q.text("9" if (k + n) % 3 else "0", 0.060, "ink", -0.12 + k * 0.24 / (n - 1), y, 0.0212, res=1)
            q.cyl((0, -0.15, 0.020), 0.095, 0.010, "shop_red", "z", seg=24, r=0.0)
            tech.bolt(q, 0, -0.15, 0.13, "white", 44)
            q.plate(rect(0, -0.60, 0.34, 0.24), "white", -0.01, 0.006, r=0.02)
    # Kugel
    p.up([(1.60, 0.0), (1.60, 0.15), (1.64, 0.15), (1.67, 0.09), (1.72, 0.09), (1.72, 0.0)], "shop_chrome", seg=16)
    p.cyl((0, 1.93, 0), 0.225, 0.15, "light", "z", seg=26, r=0.045)
    for side in ("-z", "+z"):
        with p.on(side, (0, 1.93, -0.0755 if side == "-z" else 0.0755)) as q:
            q.ink(circle(0, 0, 0.172, 26), "shop_red", 2)
            q.text("GAS", 0.145, "white", 0, 0, 0.0030, bold=0.05)
    # Schlauch und Zapfpistole an der Seite
    p.b((0.315, 1.18, 0), (0.05, 0.20, 0.14), "steel", 0.010)
    p.tube([(0.30, 0.78, 0.06), (0.40, 0.70, 0.08), (0.47, 0.42, 0.06), (0.48, 0.20, 0.00), (0.46, 0.30, -0.07), (0.42, 0.72, -0.06), (0.40, 1.02, -0.01), (0.385, 1.10, 0.0)], 0.022, "ink", seg=7)
    p.b((0.385, 1.17, 0), (0.05, 0.17, 0.045), "shop_red", 0.012)
    p.tube([(0.385, 1.24, 0), (0.39, 1.30, -0.02), (0.39, 1.33, -0.09), (0.39, 1.30, -0.17)], 0.015, "shop_chrome", seg=7)
    p.build()


def pump_island():
    """Betoninsel mit runden Enden, Rammschutz, Eimer und Abzieher; Platz für zwei Zapfsäulen bei x = ±0,75."""
    p = M("pump_island")
    n = 8
    L, r = 1.45, 0.42
    poly = [(L * s + r * math.cos(a), r * math.sin(a)) for s, off in ((1, -math.pi / 2), (-1, math.pi / 2)) for a in [off + math.pi * k / n for k in range(n + 1)]]
    with p.on("+y", (0, 0, 0)) as q:
        q.plate(poly, "concrete", -0.25, 0.15)
        q.plate(lib.inset(poly, 0.03), "concrete", 0.14, 0.165)
    for s in (-1, 1):
        x = s * 1.62
        p.cyl((x, 0.55, 0), 0.075, 0.90, "shop_yellow", seg=14, r=0.03)
        for y in (0.45, 0.72):
            p.cyl((x, y, 0), 0.077, 0.10, "ink", seg=14, r=0.0)
    p.up([(0.165, 0.0), (0.165, 0.10), (0.40, 0.13), (0.41, 0.135), (0.41, 0.12), (0.36, 0.115), (0.36, 0.0)], "shop_blue", (0.05, 0, 0.12), seg=16)
    p.tube([(0.05, 0.22, 0.12), (0.10, 0.62, 0.05)], 0.011, "wood", seg=6)
    p.b((0.105, 0.64, 0.045), (0.26, 0.035, 0.03), "ink", 0.006, rot=(0, 0.3, 0))
    p.build()


def tumbleweed():
    """Steppenläufer: ein Knäuel aus gebogenen Zweigen, Ursprung in der Mitte (rollt im Spiel)."""
    p = M("tumbleweed")
    rng = random.Random(11)
    for k in range(26):
        axis = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
        u = axis.orthogonal().normalized()
        v = axis.cross(u)
        r = rng.uniform(0.26, 0.40)
        off = axis * rng.uniform(-0.18, 0.18)
        a0, span = rng.uniform(0, math.tau), rng.uniform(2.4, 4.4)
        pts = []
        for i in range(8):
            a = a0 + span * i / 7
            q = r * (1.0 - 0.35 * (i / 7) ** 2)
            pts.append(off + u * math.cos(a) * q + v * math.sin(a) * q + axis * 0.05 * math.sin(i * 1.3))
        p.tube(pts, 0.009, "shop_bun" if k % 3 else "wood", seg=3)
        for i in (2, 4, 6):
            d = (pts[i].normalized() + Vector((rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6), rng.uniform(-0.6, 0.6)))).normalized()
            p.bar(pts[i], pts[i] + d * 0.09, 0.005, "wood", 3)
    p.build()


def patio():
    """Zwei mal zwei Meter Terrassenplatten, knapp über dem Rasen; lassen sich nahtlos aneinanderlegen."""
    p = M("patio")
    p.box((0, -0.03, 0), (2.0, 0.07, 2.0), "concrete", 0.0)
    tone = random.Random(4)
    for i in range(4):
        for k in range(8):
            x = -0.875 + k * 0.25
            z = -0.75 + i * 0.5
            mat = tone.choice(("tint", "tint", "tint", "tint", "cream"))
            p.box((x, 0.0, z), (0.238, 0.024, 0.488), mat, 0.0)
    p.build()


BUILD = [patio, bistro_table, high_table, cafe_chair, parasol, coffee_bar, cargo_bike, light_post, light_string,
         diner_sign, roof_burger, diner_booth, jukebox, gas_pump, pump_island, tumbleweed]
GROUPS = [
    ("terrasse", ["patio", "bistro_table", "cafe_chair", "high_table"], (-0.5, 0.45, -1.0)),
    ("schirm", ["parasol", "light_post", "light_string"], (-0.3, 0.1, -1.0)),
    ("theke", ["coffee_bar"], (-0.35, 0.35, -1.0)),
    ("rad", ["cargo_bike"], (1.0, 0.35, -0.6)),
    ("reklame", ["diner_sign"], (-0.25, 0.05, -1.0)),
    ("burger", ["roof_burger"], (-0.3, 0.2, -1.0)),
    ("sitzecke", ["diner_booth", "jukebox"], (-0.4, 0.4, -1.0)),
    ("tanke", ["gas_pump", "pump_island", "tumbleweed"], (-0.5, 0.3, -1.0)),
]
