"""Stände und Werbung: Foodtruck, Eiswagen, Marktstand, Flohmarkttisch, Zeitungskasten und die Plakatwand
mit wechselnden Motiven. Die Motive sind eigene Zeichnungen aus Flächen, ein Modell je Plakat."""

import math
import random

import bmesh
from mathutils import Matrix, Vector

import swf_lib as lib
import tech_parts as tech
from shops_parts import M, arc, at, band, cable_coil, carton, circle, ellipse, open_carton, rect, star, wheel
from tech_parts import soften


# --- Foodtruck -------------------------------------------------------------------------------------

def food_truck():
    """Imbissanhänger „BYTE ME“: innen hohl, Klappe offen (Vorderseite −Z), Boden innen auf 0,46 m.
    Auf dem Dach eine Pommestüte voller Chips. Deichsel nach +X."""
    p = M("food_truck")
    L, D, y0, y1 = 3.9, 2.0, 0.42, 2.72
    # Karosserie: gerundeter Kasten, innen ausgehöhlt, Verkaufsöffnung herausgeschnitten
    side = [(-L / 2, y0), (L / 2, y0), (L / 2, y1), (-L / 2, y1)]
    body = lib.to_object(lib.vol_back(lib.rounded(side, [0.10, 0.10, 0.42, 0.42], 7), -D / 2, D / 2, 0, 0.0), "tint")
    hollow = lib.to_object(lib.vol_back(lib.rounded(lib.inset(side, 0.07), [0.04, 0.04, 0.35, 0.35], 7), -D / 2 + 0.07, D / 2 - 0.07, 0, 0.0), "white")
    lib.cut(body, hollow, "DIFFERENCE")
    lib.cut(body, tech.block((2.36, 1.14, 0.5), "white", (0.28, 1.76, -D / 2), 0.03), "DIFFERENCE")
    soften(body, 0.018, 1)
    p.skin([body])
    # Zierstreifen und Zickzack unten
    f = -D / 2
    for z, sd in ((f, "-z"), (D / 2, "+z")):
        with p.on(sd, (0, 0, z)) as q:
            q.plate(rect(0, 0.60, L - 0.10, 0.30), "white", -0.01, 0.006)
            n = 15
            w = (L - 0.10) / n
            for k in range(n):
                x = -(L - 0.10) / 2 + w * (k + 0.5)
                q.ink([(x - w / 2, 0.745), (x, 0.50), (x + w / 2, 0.745)], "shop_red", 14)
    p.b((0, y0 + 0.01, 0), (L - 0.02, 0.07, D + 0.03), "steel", 0.010)
    # Rahmen der Öffnung, Tresen, Stützen
    ox, ow, ob, ot = 0.28, 2.36, 1.19, 2.33
    for s in (-1, 1):
        p.b((ox + s * ow / 2, (ob + ot) / 2, f + 0.02), (0.05, ot - ob, 0.10), "steel", 0.008)
    p.b((ox, ot, f + 0.02), (ow + 0.05, 0.05, 0.10), "steel", 0.008)
    p.b((ox, ob - 0.005, f - 0.12), (ow + 0.24, 0.045, 0.42), "steel", 0.012)
    for x in (-0.75, 0.75):
        p.bar((ox + x, ob - 0.02, f - 0.28), (ox + x, ob - 0.30, f), 0.012, "steel")
    # Klappe als Markise mit Streifen, von zwei Dämpfern gehalten
    n = 9
    for k in range(n):
        w = (ow + 0.10) / n
        x = ox - (ow + 0.10) / 2 + w * (k + 0.5)
        mat = "shop_red" if k % 2 == 0 else "white"
        with p.placed(at(x, ot + 0.06, f - 0.01, 0, 0.30)) as q:
            q.b((0, 0, -0.46), (w, 0.035, 0.94), mat, 0.0)
            with q.on("-z", (0, 0, -0.935)) as g:
                g.plate([(-w / 2, 0.016), (-w / 2, -0.09)] + [(-w / 2 * math.cos(math.pi * i / 6), -0.09 - 0.07 * math.sin(math.pi * i / 6)) for i in range(1, 6)] + [(w / 2, -0.09), (w / 2, 0.016)], mat, 0.0, 0.014)
    for s in (-1, 1):
        x = ox + s * (ow / 2 - 0.02)
        p.bar((x, ob + 0.75, f - 0.02), (x, ot + 0.20, f - 0.62), 0.016, "ink")
        p.bar((x, ob + 0.75, f - 0.02), (x, ot + 0.02, f - 0.30), 0.024, "steel")
    # Auf dem Tresen: Soßen, Servietten, Glocke
    t = ob + 0.018
    for k, m in enumerate(("shop_red", "shop_yellow", "white")):
        p.up([(0.0, 0.0), (0.0, 0.034), (0.13, 0.034), (0.15, 0.024), (0.165, 0.026), (0.18, 0.022), (0.225, 0.006), (0.23, 0.0)], m, (ox - 1.02 + k * 0.085, t, f - 0.18), seg=8)
    p.b((ox - 0.70, t + 0.06, f - 0.17), (0.16, 0.12, 0.12), "shop_chrome", 0.012)
    p.b((ox - 0.70, t + 0.125, f - 0.17), (0.12, 0.03, 0.02), "white", 0.0)
    p.up([(0.0, 0.0), (0.0, 0.060), (0.012, 0.062), (0.020, 0.052), (0.045, 0.040), (0.058, 0.012), (0.075, 0.010), (0.078, 0.0)], "shop_yellow", (ox + 1.00, t, f - 0.18), seg=10)
    # Innen: Rückwand mit Regal, Fritteuse, Haube, Kühlschrank
    zb = D / 2 - 0.09
    p.b((ox - 0.1, 0.92, zb - 0.26), (2.60, 0.90, 0.50), "steel", 0.010)
    p.b((ox - 0.1, 1.385, zb - 0.27), (2.64, 0.035, 0.54), "shop_chrome", 0.006)
    for k in range(2):
        x = ox + 0.62 + k * 0.42
        p.b((x, 1.42, zb - 0.27), (0.34, 0.07, 0.36), "ink", 0.006)
        p.b((x, 1.452, zb - 0.27), (0.28, 0.02, 0.30), "shop_yellow", 0.0)
        p.tube([(x, 1.47, zb - 0.38), (x, 1.56, zb - 0.55)], 0.012, "ink", seg=6)
    p.b((ox + 0.83, 2.28, zb - 0.26), (0.98, 0.24, 0.48), "shop_chrome", 0.03)
    p.b((ox - 0.72, 2.00, zb - 0.13), (1.30, 0.03, 0.26), "wood", 0.0)
    p.b((ox - 0.72, 1.68, zb - 0.13), (1.30, 0.03, 0.26), "wood", 0.0)
    for k in range(6):
        m = ("shop_red", "shop_yellow", "shop_green", "white", "shop_teal", "shop_red")[k]
        p.up([(0.0, 0.0), (0.0, 0.065), (0.17, 0.065), (0.17, 0.0)], m, (ox - 1.24 + k * 0.205, 2.016, zb - 0.13), seg=8)
        p.up([(0.17, 0.0), (0.17, 0.068), (0.19, 0.066), (0.19, 0.0)], "steel", (ox - 1.24 + k * 0.205, 2.016, zb - 0.13), seg=6)
    for k in range(5):
        tall = 0.15 + 0.03 * (k % 2)
        p.b((ox - 1.22 + k * 0.24, 1.696 + tall / 2, zb - 0.13), (0.19, tall, 0.19), "card" if k % 2 else "white", 0.0)
    p.b((ox, 2.545, 0.0), (1.6, 0.03, 0.10), "light", 0.006)
    # Speisekarte neben der Öffnung (Schrift kommt im Spiel darauf) und Schild vorn
    p.b((-1.46, 1.72, f - 0.012), (0.74, 1.02, 0.030), "wood", 0.010)
    p.b((-1.46, 1.72, f - 0.020), (0.66, 0.94, 0.026), "shop_board", 0.0)
    # Dachschild
    p.b((-0.35, y1 + 0.34, f + 0.34), (2.60, 0.62, 0.10), "ink", 0.04)
    for x in (-1.2, 0.5):
        p.bar((x, y1 - 0.02, f + 0.36), (x, y1 + 0.10, f + 0.36), 0.03, "steel")
        p.bar((x, y1 - 0.02, f + 0.75), (x, y1 + 0.45, f + 0.38), 0.016, "steel")
    with p.on("-z", (-0.35, y1 + 0.34, f + 0.29)) as q:
        q.text("BYTE ME", 0.50, "shop_glow", 0, 0, -0.005, bold=0.045, depth=0.035, res=1)
        edge = lib.rounded(rect(0, 0, 2.48, 0.52), 0.05, 3)
        q.tube([(x, y, 0.004) for x, y in [*edge, edge[0]]], 0.012, "shop_neon", seg=4)
    # Pommestüte mit Chips
    with p.placed(at(1.36, y1 - 0.02, -0.30, 0.25, 0, -0.06)) as q:
        front = [(-0.24, 0.0), (0.24, 0.0), (0.36, 0.62), (0.18, 0.55), (0.0, 0.53), (-0.18, 0.55), (-0.36, 0.62)]
        back = [(-0.24, 0.0), (0.24, 0.0), (0.36, 0.74), (0.18, 0.84), (0.0, 0.87), (-0.18, 0.84), (-0.36, 0.74)]
        with q.on("-z", (0, 0, 0)) as g:
            g.plate(front, "shop_red", 0.14, 0.165)
            g.plate(back, "shop_red", -0.165, -0.14)
            tech.bolt(g, 0, 0.27, 0.34, "shop_yellow", 280)
        for s in (-1, 1):
            q.sheet([[(s * 0.24, 0.0, -0.15), (s * 0.24, 0.0, 0.15)], [(s * 0.36, 0.62, -0.15), (s * 0.36, 0.74, 0.15)]], "shop_red", 0.02)
        q.b((0, 0.42, 0), (0.56, 0.02, 0.28), "shop_choco", 0.0)
        rng = random.Random(5)
        for k in range(15):
            x, z = -0.25 + 0.125 * (k % 5), -0.085 + 0.085 * (k // 5)
            top = rng.uniform(0.78, 1.10)
            lean = rng.uniform(-0.16, 0.16) + x * 0.4
            with q.placed(at(x, 0.42, z, 0, rng.uniform(-0.1, 0.1), -lean)) as g:
                if k in (2, 6, 13):                                                # Siliziumchips statt Kartoffeln
                    g.b((0, top - 0.44, 0), (0.24, 0.24, 0.045), "ink", 0.0)
                    g.b((0, top - 0.44, 0), (0.12, 0.12, 0.055), "steel", 0.0)
                    for e in (-1, 1):
                        for i in range(3):
                            g.b((e * 0.135, top - 0.497 + i * 0.056, 0), (0.035, 0.022, 0.02), "shop_yellow", 0.0)
                            g.b((-0.056 + i * 0.056, top - 0.44 + e * 0.135, 0), (0.022, 0.035, 0.02), "shop_yellow", 0.0)
                else:
                    g.b((0, (top - 0.42) / 2, 0), (0.075, top - 0.42, 0.075), "shop_yellow", 0.0)
    # Räder mit Radlauf, Deichsel, Stützrad, Gasflaschen, Rücklichter
    for s in (-1, 1):
        for x in (-0.36, 0.36):
            wheel(p, (x, 0.30, s * (D / 2 - 0.06)), 0.30, 0.20, "z", "white", "steel", 12)
        for x in (-0.36, 0.36):
            arch = [(x + 0.36 * math.cos(math.pi * k / 8), 0.30 + 0.36 * math.sin(math.pi * k / 8)) for k in range(9)]
            p.sheet([[(a, b, s * (D / 2 - 0.16 + e)) for a, b in arch] for e in ((0.0, 0.22) if s > 0 else (0.0, 0.22))], "ink", 0.02)
    for s in (-1, 1):
        p.bar((L / 2 - 0.10, 0.44, s * 0.55), (L / 2 + 0.95, 0.46, 0.0), 0.035, "ink", 8)
    p.b((L / 2 + 0.98, 0.48, 0), (0.22, 0.10, 0.12), "steel", 0.02)
    p.cyl((L / 2 + 0.62, 0.42, 0), 0.030, 0.62, "steel", seg=8, r=0.004)
    wheel(p, (L / 2 + 0.62, 0.10, 0.0), 0.10, 0.06, "z", "steel", "steel", 12)
    p.bar((L / 2 + 0.62, 0.74, 0), (L / 2 + 0.62, 0.74, 0.12), 0.010, "ink")
    for k in range(2):
        z = -0.17 + k * 0.34
        p.up([(0.0, 0.0), (0.0, 0.14), (0.42, 0.14), (0.52, 0.09), (0.54, 0.05), (0.60, 0.05), (0.60, 0.0)], ("shop_teal", "shop_yellow")[k], (L / 2 + 0.17, 0.46, z), seg=10)
    for z in (-0.72, 0.72):
        p.cyl((-L / 2 - 0.005, 0.86, z), 0.075, 0.03, "rear", "x", seg=14, r=0.006)
        p.b((-L / 2 + 0.14, 0.20, z), (0.05, 0.42, 0.05), "steel", 0.006)
        p.b((-L / 2 + 0.14, 0.012, z), (0.16, 0.024, 0.16), "steel", 0.004)
    # Tür hinten mit Tritt
    with p.on("-x", (-L / 2, 1.42, 0.0)) as q:
        q.plate(lib.rounded(rect(0, 0, 0.78, 1.72), 0.08, 4), "white", -0.02, 0.012)
        q.plate(lib.rounded(rect(0, 0.42, 0.50, 0.52), 0.06, 4), "ink", 0.0, 0.016)
        q.b((0.30, -0.12, 0.03), (0.04, 0.16, 0.04), "steel", 0.008)
    p.b((-L / 2 - 0.20, 0.24, 0), (0.30, 0.04, 0.60), "steel", 0.008)
    for z in (-0.22, 0.22):
        p.tube([(-L / 2 + 0.05, 0.40, z), (-L / 2 - 0.06, 0.24, z), (-L / 2 - 0.34, 0.225, z)], 0.014, "steel", seg=6)
    # Lüfterhaube auf dem Dach
    p.up([(y1 - 0.03, 0.0), (y1 - 0.03, 0.13), (y1 + 0.18, 0.13), (y1 + 0.18, 0.21), (y1 + 0.22, 0.21), (y1 + 0.30, 0.0)], "steel", (0.40, 0, 0.45), seg=16)
    p.build()


# --- Eiswagen ---------------------------------------------------------------------------------------

def _softserve(p, c, r, mat, turns=3):
    """Softeis: nach oben kleiner werdende Wulste."""
    x, y, z = c
    for k in range(turns):
        f = 1.0 - 0.27 * k
        p.torus((x, y + r * 0.42 * k, z), r * 0.62 * f, r * 0.36 * f, mat, "y", seg=14, sides=7)
        p.up([(y + r * 0.42 * k - r * 0.2, 0.0), (y + r * 0.42 * k - r * 0.2, r * 0.62 * f), (y + r * 0.42 * k + r * 0.2, r * 0.62 * f), (y + r * 0.42 * k + r * 0.2, 0.0)], mat, (x, 0, z), seg=10)
    top = y + r * 0.42 * (turns - 1) + r * 0.10
    p.up([(top, 0.0), (top, r * 0.30), (top + r * 0.28, r * 0.17), (top + r * 0.56, 0.0)], mat, (x, 0, z), seg=10)


def cone(p, c, r, h, mat, seg=14):
    """Waffel mit Rillen und Softeis."""
    x, y, z = c
    p.up([(0.0, 0.0), (0.0, r * 0.12), (h * 0.80, r * 0.80), (h * 0.82, r * 0.98), (h, r), (h, 0.0)], "shop_bun", (x, y, z), seg=seg)
    _softserve(p, (x, y + h + r * 0.16, z), r * 1.02, mat)


def ice_cart():
    """Eiswagen „COLD START“ mit gestreiftem Schirm, Behältern unter Glas und einer Riesenwaffel vorn."""
    p = M("ice_cart")
    w, d, y0, y1 = 1.70, 0.86, 0.34, 1.06
    p.box((0, (y0 + y1) / 2, 0), (w, y1 - y0, d), "tint", 0.07, seg=3)
    p.b((0, y0 + 0.09, 0), (w + 0.012, 0.035, d + 0.012), "white", 0.008)
    p.b((0, y1 + 0.005, 0), (w + 0.07, 0.05, d + 0.07), "white", 0.018)
    # Räder: zwei große hinten außen, ein kleines vorn
    for s in (-1, 1):
        wheel(p, (0.42, 0.34, s * (d / 2 + 0.065)), 0.34, 0.055, "z", "shop_yellow", "shop_chrome", 24, 10)
    p.tube([(-0.62, y0 + 0.02, 0), (-0.62, 0.22, 0)], 0.030, "steel", seg=8)
    for s in (-1, 1):
        p.tube([(-0.62, 0.24, 0), (-0.62, 0.22, s * 0.05), (-0.62, 0.12, s * 0.05)], 0.014, "steel", seg=6)
    wheel(p, (-0.62, 0.12, 0), 0.12, 0.05, "z", "steel", "steel", 14)
    # Schiebegriff
    p.tube([(w / 2 - 0.02, 0.92, -0.30), (w / 2 + 0.24, 0.98, -0.30), (w / 2 + 0.28, 0.99, -0.24), (w / 2 + 0.28, 0.99, 0.24), (w / 2 + 0.24, 0.98, 0.30), (w / 2 - 0.02, 0.92, 0.30)], 0.018, "shop_chrome", seg=8)
    p.cyl((w / 2 + 0.28, 0.99, 0), 0.027, 0.36, "shop_red", "z", seg=12, r=0.006)
    # Behälter
    t = y1 + 0.03
    p.b((0.02, t - 0.012, 0.02), (1.36, 0.03, 0.56), "shop_chrome", 0.006)
    flavors = ["shop_pink", "shop_choco", "white", "shop_teal", "shop_yellow", "shop_blue"]
    for k in range(6):
        x, z = -0.42 + (k % 3) * 0.44, -0.11 + (k // 3) * 0.27
        p.b((x, t + 0.004, z), (0.40, 0.010, 0.235), "ink", 0.0)
        p.ball((x, t + 0.010, z), 0.17, flavors[k], (1.08, 0.36, 0.62), 2)
        if k in (1, 3):
            p.tube([(x + 0.05, t + 0.05, z), (x + 0.12, t + 0.17, z + 0.05)], 0.010, "shop_chrome", seg=6)
    for s in (-1, 1):                                                              # Spuckschutz
        p.bar((s * 0.72, t, -0.33), (s * 0.72, t + 0.30, -0.24), 0.010, "shop_chrome")
    p.bar((-0.72, t + 0.30, -0.24), (0.72, t + 0.30, -0.24), 0.010, "shop_chrome")
    p.sheet([[(-0.71, t, -0.33), (0.71, t, -0.33)], [(-0.71, t + 0.30, -0.24), (0.71, t + 0.30, -0.24)]], "glass")
    for k in range(3):                                                             # Waffelstapel
        for i in range(4 - k):
            p.up([(0.0, 0.0), (0.0, 0.010), (0.12, 0.040), (0.12, 0.0)], "shop_bun", (0.62 - 0.0 * i, t + 0.0 + k * 0.03 + i * 0.026, 0.36 - k * 0.085), seg=8)
    # Name und Schneeflocke vorn
    with p.on("-z", (0, 0, -d / 2)) as q:
        q.text("COLD START", 0.235, "white", 0.10, 0.76, -0.004, bold=0.045, depth=0.014)
        with q.placed(at(-0.66, 0.76, 0.0012)) as g:
            for i in range(6):
                with g.placed(Matrix.Rotation(i * math.pi / 3, 4, "Z")) as h:
                    h.ink(rect(0, 0.055, 0.016, 0.11), "white", 1)
                    for e in (-1, 1):
                        h.ink([(0, 0.052), (e * 0.034, 0.084), (e * 0.025, 0.095), (0, 0.073)], "white", 1)
        q.text("please wait 45 s", 0.085, "white", 0.10, 0.575, 0.0008, bold=0.02, res=1)
    # Riesenwaffel vorn und Schirm
    p.b((-w / 2 - 0.02, 0.86, 0), (0.10, 0.06, 0.20), "steel", 0.01)
    with p.placed(at(-w / 2 - 0.19, 0.60, 0, 0, 0, 0.14)) as q:
        cone(q, (0, 0, 0), 0.20, 0.52, "shop_pink", 18)
        r = 0.20 * 1.02
        for k in range(14):
            a, ring, up = k * 2.4, (0, 0, 0, 1, 1, 2)[k % 6], 0.35 + 0.25 * (k % 3)
            f = 1.0 - 0.27 * ring
            out = r * (0.62 + 0.36 * math.cos(up)) * f
            q.b((math.cos(a) * out, 0.52 + 0.20 * 0.16 + r * 0.42 * ring + r * 0.36 * f * math.sin(up), math.sin(a) * out), (0.044, 0.013, 0.013),
                ("shop_yellow", "shop_blue", "white", "shop_red")[k % 4], 0.0, rot=(0.5 * k, -a + math.pi / 2, 0.0))
    p.cyl((0.30, 1.72, 0.36), 0.022, 1.34, "white", seg=10, r=0.0)
    n, R = 8, 1.12
    for k in range(n):
        a0, a1 = math.tau * k / n, math.tau * (k + 1) / n
        mat = "white" if k % 2 else "tint"
        rows = [[(0.30 + math.sin(a0 + (a1 - a0) * i / 3) * R * r_, 2.62 - 0.40 * r_ ** 1.5, 0.36 - 0.18 + math.cos(a0 + (a1 - a0) * i / 3) * R * r_ + 0.18) for i in range(4)] for r_ in (0.03, 0.35, 0.7, 1.0)]
        p.sheet(rows, mat, 0.012)
        hem = [[(x, y - e - (0.035 * math.sin(math.pi * i / 3) if e else 0), z) for i, (x, y, z) in enumerate(rows[-1])] for e in (0.0, 0.10)]
        p.sheet(hem, mat, 0.010)
    p.ball((0.30, 2.66, 0.36), 0.05, "shop_red", sub=1)
    p.build()


# --- Marktstand --------------------------------------------------------------------------------------

def _crate(q, w, d, h=0.17):
    """Obstkiste aus Latten."""
    for s in (-1, 1):
        for k in range(2):
            q.b((0, 0.045 + k * 0.085, s * d / 2), (w, 0.062, 0.014), "wood", 0.0)
            q.b((s * w / 2, 0.045 + k * 0.085, 0), (0.014, 0.062, d), "wood", 0.0)
        for e in (-1, 1):
            q.b((s * (w / 2 - 0.018), h / 2, e * (d / 2 - 0.018)), (0.026, h, 0.026), "wood", 0.0)
    q.b((0, 0.012, 0), (w, 0.014, d), "shop_choco", 0.0)


def step_crate():
    """Umgedrehte Holzkiste, 0,40 m hoch: Darauf steht, wer am Marktstand verkauft."""
    p = M("step_crate")
    w, d, h = 1.05, 0.80, 0.40
    for s in (-1, 1):
        for k in range(3):
            y = 0.066 + k * 0.128
            p.b((0, y, s * (d / 2 - 0.010)), (w, 0.112, 0.020), "wood", 0.004)
            p.b((s * (w / 2 - 0.010), y, 0), (0.020, 0.112, d - 0.042), "wood", 0.004)
        for e in (-1, 1):
            p.b((s * (w / 2 - 0.045), h / 2 - 0.012, e * (d / 2 - 0.045)), (0.05, h - 0.026, 0.05), "shop_choco", 0.0)
    for k in range(5):
        p.b((0, h - 0.011, -d / 2 + 0.08 + k * (d - 0.16) / 4), (w, 0.022, 0.148), "wood", 0.004)
    p.build()


def market_stall():
    """Marktstand mit gestreiftem Dach und sechs schrägen Obstkisten."""
    p = M("market_stall")
    w, d = 2.6, 1.15
    for sx in (-1, 1):
        p.b((sx * (w / 2 - 0.04), 1.05, -d / 2 + 0.05), (0.07, 2.10, 0.07), "wood", 0.008)
        p.b((sx * (w / 2 - 0.04), 1.175, d / 2 - 0.05), (0.07, 2.35, 0.07), "wood", 0.008)
        p.bar((sx * (w / 2 - 0.04), 0.35, -d / 2 + 0.08), (sx * (w / 2 - 0.04), 0.80, d / 2 - 0.08), 0.022, "wood", 6)
    p.b((0, 0.80, 0.10), (w - 0.06, 0.05, d - 0.26), "wood", 0.008, rot=(-0.10, 0, 0))
    p.b((0, 0.62, -d / 2 + 0.075), (w - 0.10, 0.22, 0.030), "tint", 0.010)
    p.b((0, 0.30, 0.0), (w - 0.12, 0.035, d - 0.20), "wood", 0.006)
    # Dach: Streifen mit Durchhang, vorn Bogenkante
    n = 13
    sw = (w + 0.36) / n
    for k in range(n):
        x = -(w + 0.36) / 2 + sw * (k + 0.5)
        mat = "tint" if k % 2 == 0 else "white"
        rows = []
        for i in range(5):
            t = i / 4
            z = d / 2 + 0.10 - t * (d + 0.62)
            y = 2.44 - 0.40 * t - 0.05 * math.sin(math.pi * t)
            rows.append([(x - sw / 2, y, z), (x + sw / 2, y, z)])
        p.sheet(rows, mat, 0.012)
        y, z = rows[-1][0][1], rows[-1][0][2]
        with p.on("-z", (x, y, z)) as q:
            q.plate([(-sw / 2, 0.006), (-sw / 2, -0.12)] + [(-sw / 2 * math.cos(math.pi * i / 6), -0.12 - 0.07 * math.sin(math.pi * i / 6)) for i in range(1, 6)] + [(sw / 2, -0.12), (sw / 2, 0.006)], mat, 0.0, 0.012)
    p.bar((-(w + 0.30) / 2, 2.010, -d / 2 - 0.42), ((w + 0.30) / 2, 2.010, -d / 2 - 0.42), 0.016, "wood", 6)
    for sx in (-1, 1):
        p.bar((sx * (w / 2 - 0.04), 2.08, -d / 2 + 0.05), (sx * (w / 2 - 0.04), 2.010, -d / 2 - 0.42), 0.016, "wood", 6)
    # Kisten
    rng = random.Random(3)
    goods = ["shop_red", "spring", "shop_green", "shop_yellow", "blink", "shop_green"]
    for k in range(6):
        c, r = k % 3, k // 3
        x, z = 0.80 - c * 0.80, -0.30 + r * 0.44
        with p.placed(at(x, 0.865 + r * 0.15, z, 0, -0.42)) as q:
            _crate(q, 0.74, 0.42)
            mat = goods[k]
            if k == 3:                                                             # Bananen
                for i in range(7):
                    pts = [(-0.27 + i * 0.09 + 0.02 * math.sin(a), 0.20 + 0.05 * math.sin(a * 1.2 + 0.4), -0.13 + 0.26 * a / 3) for a in (0, 0.75, 1.5, 2.25, 3.0)]
                    q.tube(pts, 0.032, mat, seg=5)
                q.b((0, 0.13, 0), (0.70, 0.05, 0.38), "shop_choco", 0.0)
            elif k == 2:                                                           # Melonen, eine angeschnitten
                for i in range(3):
                    q.blob((-0.23 + i * 0.23, 0.20, 0.02), 0.125, mat, 10, 7, (1.0, 0.95, 1.05))
                with q.placed(at(0.02, 0.33, -0.10, 0.2, 0.5)) as g:
                    g.up([(0.0, 0.0), (0.0, 0.112), (-0.05, 0.10), (-0.09, 0.06), (-0.112, 0.0)][::-1], mat, seg=14)
                    g.up([(0.0015, 0.0), (0.0015, 0.102), (0.0, 0.102)][::1] + [(0.0, 0.0)], "shop_red", seg=14)
                    for j in range(7):
                        a = j * 0.9
                        g.b((math.cos(a) * 0.055, 0.003, math.sin(a) * 0.055), (0.010, 0.004, 0.016), "ink", 0.0, rot=(0, -a, 0))
            else:
                size = 0.058 if k != 5 else 0.050
                q.b((0, 0.10, 0), (0.70, 0.05, 0.38), "shop_choco", 0.0)
                for i in range(6):
                    for j in range(3):
                        if j == 1 and 0 < i < 5:
                            continue                                               # liegt unter der oberen Lage
                        off = 0.055 if j % 2 else 0.0
                        q.blob((-0.29 + i * 0.112 + off * 0.6, 0.155 + rng.uniform(0, 0.02), -0.125 + j * 0.122), size, mat, 6, 4, (1.05, 0.95, 1.05))
                for i in range(5):
                    for j in range(2):
                        q.blob((-0.22 + i * 0.112, 0.235, -0.06 + j * 0.122), size, mat, 6, 4, (1.05, 0.95, 1.05))
                if k in (0, 5):
                    for i in range(5):
                        q.b((-0.22 + i * 0.112, 0.292, -0.06), (0.006, 0.03, 0.006), "shop_choco", 0.0)
            q.bar((0.30, 0.10, -0.20), (0.30, 0.36, -0.20), 0.006, "wood", 4)       # Preisschild
            q.b((0.30, 0.40, -0.205), (0.17, 0.115, 0.010), "shop_board", 0.0)
            with q.on("-z", (0.30, 0.40, -0.2105)) as g:
                g.text(("$3", "$5", "$9", "$2", "$4", "$3")[k], 0.085, "white", 0, 0, 0.0008, bold=0.03, res=1)
    # Waage und Tüten
    p.b((-1.02, 1.23, 0.40), (0.26, 0.14, 0.20), "shop_teal", 0.02)
    p.up([(1.30, 0.0), (1.30, 0.04), (1.335, 0.04), (1.345, 0.14), (1.365, 0.15), (1.365, 0.0)], "shop_chrome", (-1.02, 0, 0.40), seg=14)
    with p.on("-z", (-1.02, 1.23, 0.299)) as q:
        q.cyl((0, 0, 0.002), 0.055, 0.008, "white", "z", seg=16, r=0.0)
        q.b((0.012, 0.016, 0.007), (0.045, 0.005, 0.002), "shop_red", 0.0, rot=(0, 0, 0.9))
    carton(p, 0.70, 0.318, 0.05, 0.60, 0.24, 0.50, yaw=0.08)
    open_carton(p, -0.55, 0.318, 0.02, 0.55, 0.22, 0.46, yaw=-0.06)
    p.build()


# --- Flohmarkt ----------------------------------------------------------------------------------------

def flea_table():
    """Klapptisch mit gebrauchten Computerteilen: Röhrenmonitor, Tower, Disketten, Mäuse, alte Karten."""
    p = M("flea_table")
    w, d, h = 2.3, 0.86, 0.80
    p.b((0, h - 0.02, 0), (w, 0.04, d), "white", 0.010)
    for s in (-1, 1):
        for z in (-0.34, 0.34):
            p.bar((s * 0.95, h - 0.04, z), (s * 0.62, 0.0, z), 0.015, "steel", 6)
        p.bar((s * 0.62, 0.02, -0.34), (s * 0.62, 0.02, 0.34), 0.015, "steel", 6)
    # Decke: hängt vorn über
    cols = 24
    rows = [[(-0.86 + 1.72 * i / cols, h + 0.004, 0.30) for i in range(cols + 1)], [(-0.86 + 1.72 * i / cols, h + 0.004, -d / 2 - 0.004) for i in range(cols + 1)]]
    for e, y in ((0.02, h - 0.03), (0.035, h - 0.22), (0.05, h - 0.40)):
        rows.append([(-0.86 + 1.72 * i / cols, y, -d / 2 - 0.012 - e * (0.5 + 0.5 * math.sin(i * 1.45))) for i in range(cols + 1)])
    p.sheet(rows, "tint", 0.008)
    t = h + 0.010
    # Röhrenmonitor
    with p.placed(at(0.72, t, 0.05, 0.18)) as q:
        q.b((0, 0.035, 0.04), (0.28, 0.05, 0.26), "cream", 0.012)
        body = lib.to_object(_taper([(0.25, 0.21, -0.17), (0.25, 0.21, -0.02), (0.16, 0.14, 0.24)], 0.27), "cream")
        soften(body, 0.018, 2)
        q.skin([body])
        with q.on("-z", (0, 0.27, -0.17)) as g:
            g.plate(rect(0, 0.015, 0.40, 0.31), "ink", -0.01, 0.002, r=0.03)
            g.ball((0, 0.015, -0.115), 0.24, "shop_board", (0.78, 0.60, 0.52), 3)
            g.text("404", 0.12, "led", 0, 0.02, 0.0135, bold=0.03, res=1)
            for k in range(3):
                g.cyl((0.09 + k * 0.035, -0.175, 0.002), 0.010, 0.008, "steel", "z", seg=8, r=0.0)
        q.b((-0.12, 0.47, -0.12), (0.16, 0.012, 0.10), "shop_yellow", 0.0, rot=(0, 0.3, 0))
    # Tower mit Diskettenlaufwerk
    with p.placed(at(0.26, t, 0.10, -0.12)) as q:
        q.b((0, 0.24, 0), (0.20, 0.48, 0.44), "cream", 0.012)
        with q.on("-z", (0, 0.24, -0.22)) as g:
            g.plate(rect(0, 0.165, 0.165, 0.055), "lining", 0.0, 0.004, r=0.004)
            g.ink(rect(0, 0.165, 0.13, 0.007), "ink", 9)
            g.plate(rect(0, 0.085, 0.165, 0.045), "lining", 0.0, 0.004, r=0.004)
            g.ink(rect(0, 0.092, 0.105, 0.005), "ink", 9)
            g.cyl((0.0, -0.03, 0.002), 0.017, 0.010, "steel", "z", seg=12, r=0.0)
            g.quads([(-0.045 + k * 0.018, -0.16, 0.008, 0.09) for k in range(6)], "ink", 0.001)
            g.b((0.055, -0.03, 0.002), (0.014, 0.008, 0.006), "led", 0.0)
            g.ink(rect(0.0, 0.028, 0.10, 0.025), "shop_blue", 2)
    # Disketten: Stapel und Fächer
    def floppy(q, mat):
        q.b((0, 0.004, 0), (0.115, 0.007, 0.115), mat, 0.0)
        q.b((0.008, 0.0045, -0.040), (0.060, 0.0085, 0.034), "steel", 0.0)
        q.b((0, 0.0045, 0.026), (0.088, 0.0085, 0.052), "white", 0.0)
    for k in range(6):
        with p.placed(at(-0.02, t + k * 0.0085, 0.13, 0.35 * math.sin(k * 2.1))) as q:
            floppy(q, ("ink", "shop_blue", "shop_red", "ink", "shop_teal", "shop_yellow")[k])
    for k in range(3):
        with p.placed(at(-0.06 + k * 0.10, t + 0.003 * k, -0.26 - 0.02 * k, 0.3 - k * 0.35)) as q:
            floppy(q, ("shop_blue", "ink", "shop_red")[k])
    # Kiste mit Mäusen und Kabeln
    with p.placed(at(-0.40, t, -0.02, 0.10)) as q:
        q.b((0, 0.010, 0), (0.42, 0.015, 0.40), "shop_teal", 0.0)
        for s in (-1, 1):
            q.b((s * 0.21, 0.075, 0), (0.014, 0.15, 0.42), "shop_teal", 0.004)
            q.b((0, 0.075, s * 0.205), (0.42, 0.15, 0.014), "shop_teal", 0.004)
        for k in range(7):
            x, z = -0.12 + 0.12 * (k % 3), -0.11 + 0.11 * (k // 3)
            q.blob((x, 0.095 + 0.018 * (k % 2), z), 0.050, "cream" if k % 3 else "lining", 9, 6, (0.75, 0.50, 1.20), (0.15 * (k % 3), k * 1.1, 0))
        cable_coil(q, (0.10, 0.12, 0.10), 0.075, "ink", 2, 0.008, "y")
        q.tube([(-0.12, 0.13, -0.10), (-0.16, 0.18, -0.19), (-0.14, 0.12, -0.24), (-0.12, 0.02, -0.27), (-0.05, 0.004, -0.31)], 0.006, "cream", seg=5)
    # Alte Grafikkarten im Ständer
    for k in range(3):
        with p.placed(at(-0.92, t + 0.10, -0.20 + k * 0.17, math.pi / 2 - 0.05, 0.12)) as q:
            q.b((0, 0, 0), (0.012, 0.17, 0.02), "steel", 0.0)
        with p.placed(at(-0.90, t, -0.22 + k * 0.17, 0.08)) as q:
            q.b((0, 0.095, 0), (0.32, 0.15, 0.008), "pcb", 0.002)
            q.b((0.01, 0.10, -0.018), (0.26, 0.11, 0.030), ("shop_red", "shop_yellow", "shop_blue")[k], 0.006)
            q.cyl((0.01, 0.10, -0.036), 0.045, 0.008, "ink", "z", seg=14, r=0.0)
            with q.on("-z", (0.01, 0.10, -0.040)) as g:
                g.rotor(0.040, 0.012, 7, "steel", "steel", 0.0, 0.004)
            q.b((0.03, 0.013, 0), (0.18, 0.022, 0.006), "shop_yellow", 0.0)
            q.b((0.168, 0.10, -0.01), (0.008, 0.18, 0.05), "steel", 0.0)
    # Kassettenspieler und Tastatur
    with p.placed(at(-0.36, t + 0.012, 0.31, 0.04)) as q:
        q.b((0, 0.010, 0), (0.46, 0.028, 0.16), "cream", 0.006)
        q.quads_xz([(-0.20 + k * 0.0308, -0.052 + r * 0.033, 0.026, 0.027) for r in range(4) for k in range(14) if (r * 14 + k) not in (17, 33)], "lining", 0.0246)
    # Unter dem Tisch
    carton(p, -0.40, 0, 0.12, 0.52, 0.36, 0.44, yaw=0.1)
    open_carton(p, 0.32, 0, 0.10, 0.54, 0.34, 0.44, yaw=-0.08)
    for k in range(3):
        p.b((0.18 + k * 0.13, 0.32, 0.10), (0.022, 0.34, 0.30), ("pcb", "cream", "pcb")[k], 0.0, rot=(0.05, 0.05, 0.10 - 0.09 * k))
    p.build()


def _taper(stations, y):
    """Körper mit rechteckigem Querschnitt aus [(halbe Breite, halbe Höhe, z)]."""
    bm = bmesh.new()
    rings = [[bm.verts.new((sx * a, y + sy * b, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for a, b, z in stations]
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((r0[k], r0[(k + 1) % 4], r1[(k + 1) % 4], r1[k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def news_box():
    """Zeitungskasten; hinter dem Fenster liegt die Zeitung, die Schlagzeile setzt das Spiel darauf."""
    p = M("news_box")
    for s in (-1, 1):
        for z in (-0.14, 0.14):
            p.b((s * 0.19, 0.17, z), (0.04, 0.34, 0.04), "ink", 0.006)
    p.b((0, 0.02, 0), (0.48, 0.04, 0.40), "ink", 0.008)
    prof = [(-0.23, 0.34), (0.21, 0.34), (0.21, 1.20), (-0.12, 1.26), (-0.23, 1.14)]
    body = lib.to_object(lib.vol_side(prof, -0.27, 0.27, 0.03, 0.0), "tint")
    soften(body, 0.012, 2)
    p.skin([body])
    with p.on("-z", (0, 0.86, -0.23)) as q:
        q.plate(lib.rounded(rect(0, 0, 0.47, 0.50), 0.03, 3), "steel", -0.005, 0.012)
        q.plate(rect(0, 0, 0.415, 0.445), "white", 0.0, 0.014)
        q.ink(rect(0, -0.075, 0.375, 0.004), "ink", 25)
        q.quads([(-0.095, -0.12 - k * 0.022, 0.17, 0.008) for k in range(4)], "steel", 0.0152)
        q.ink(rect(0.095, -0.150, 0.175, 0.105), "paint", 25)
        q.ink(band([(0.015, -0.19), (0.06, -0.165), (0.10, -0.17), (0.135, -0.13), (0.175, -0.108)], 0.010), "shop_red", 27)
        q.b((0, -0.30, 0.020), (0.22, 0.030, 0.035), "steel", 0.008)
        q.plate(rect(0, -0.415, 0.40, 0.11), "white", -0.002, 0.004, r=0.02)
    p.b((0.16, 1.265, 0.05), (0.11, 0.10, 0.13), "steel", 0.012)
    p.b((0.16, 1.28, -0.017), (0.045, 0.006, 0.004), "ink", 0.0)
    p.build()


# --- Plakatwand ---------------------------------------------------------------------------------------

W, H, MID = 6.0, 3.0, 4.15                      # Plakatfläche und Höhe der Mitte; auch in shops_decor.gd


def billboard():
    """Plakatwand ohne Motiv: Stahlträger, Rahmen, Laufsteg und drei Strahler. Rückseite mit Streben."""
    p = M("billboard")
    for s in (-1, 1):
        x = s * 1.75
        for z in (-0.02, 0.18):
            p.b((x, 2.70, z + 0.12), (0.20, 5.40, 0.024), "steel", 0.0)
        p.b((x, 2.70, 0.20), (0.024, 5.40, 0.19), "steel", 0.0)
        p.b((x, 0.08, 0.20), (0.62, 0.50, 0.62), "concrete", 0.03)
        p.bar((x, 0.12, 1.45), (x, 3.40, 0.30), 0.045, "steel", 6)
        p.b((x, 0.05, 1.45), (0.40, 0.34, 0.40), "concrete", 0.03)
    p.b((0, MID, 0.045), (W + 0.04, H + 0.04, 0.05), "bezel", 0.0)
    for s in (-1, 1):
        p.b((s * (W / 2 + 0.07), MID, 0.02), (0.14, H + 0.28, 0.15), "wood", 0.015)
        p.b((0, MID + s * (H / 2 + 0.07), 0.02), (W + 0.28, 0.14, 0.15), "wood", 0.015)
    for y in (3.0, 4.15, 5.3):
        p.b((0, y, 0.10), (W, 0.09, 0.06), "steel", 0.0)
    # Laufsteg
    y = MID - H / 2 - 0.26
    for z in (-0.18, -0.36, -0.54, -0.72):
        p.b((0, y, z), (W, 0.03, 0.10), "steel", 0.0)
    for x in (-2.7, -1.75, 0.0, 1.75, 2.7):
        p.b((x, y - 0.04, -0.33), (0.05, 0.05, 0.86), "steel", 0.0)
        p.b((x, y + 0.10, 0.075), (0.05, 0.33, 0.05), "steel", 0.0)
    for x in (-1.75, 1.75):
        p.bar((x, y - 0.06, -0.70), (x, y - 0.62, 0.10), 0.020, "steel", 5)
    # Strahler
    for x in (-2.0, 0.0, 2.0):
        p.tube([(x, y + 0.02, -0.72), (x, y + 0.10, -1.05), (x, y + 0.20, -1.12)], 0.020, "ink", seg=6)
        with p.placed(at(x, y + 0.26, -1.10, 0, 0.95)) as q:
            q.b((0, 0, 0), (0.34, 0.16, 0.15), "ink", 0.02)
            q.b((0, 0.0, 0.078), (0.28, 0.11, 0.01), "shop_bulb", 0.0)
    p.build()


class Ad:
    """Zeichenfläche 6 × 3 m, Mitte im Ursprung, Lagen je 6 mm."""

    def __init__(self, name, ground):
        self.p = M(name)
        self.q = M("tmp")
        self.q.quads([(0, 0, W, H)], ground, 0.0)

    def f(self, poly, mat, layer=1, r=0.0):
        self.q.ink(poly, mat, layer * 10, r=r, seg=4)

    def t(self, body, size, mat, x, y, layer=4, **kw):
        self.q.text(body, size, mat, x, y, 0.006 * layer, **kw)

    def done(self):
        self.p.merge(self.q.bm, None, tech.face("-z", (0, 0, 0)))
        self.p.build()


def ad_omen():
    """ClosedAI „OMEN 5“: eine Sonnenfinsternis über dem Horizont."""
    a = Ad("ad_omen", "ink")
    c = (1.62, 0.30)
    for k in range(18):
        t = math.tau * k / 18
        L = 1.34 if k % 2 == 0 else 1.10
        a.f([(c[0] + 0.7 * math.cos(t - 0.10), c[1] + 0.7 * math.sin(t - 0.10)), (c[0] + L * math.cos(t), c[1] + min(L * math.sin(t), 1.19)), (c[0] + 0.7 * math.cos(t + 0.10), c[1] + 0.7 * math.sin(t + 0.10))], "shop_yellow", 1)
    a.f(circle(*c, 0.92, 36), "blink", 2)
    a.f(circle(*c, 0.80, 36), "shop_yellow", 3)
    a.f(circle(c[0] - 0.05, c[1] + 0.03, 0.72, 36), "ink", 4)
    a.f([(-0.4, -1.5), (0.3, -0.92), (0.8, -1.12), (1.5, -0.78), (2.2, -1.08), (2.7, -0.86), (3.0, -1.0), (3.0, -1.5)], "shop_blue", 5)
    for k in range(7):                                                             # winzige Leute, die hochschauen
        x = 0.75 + k * 0.26
        y = -1.00 + 0.10 * math.sin(k * 2.0)
        a.f(ellipse(x, y, 0.06, 0.085, 10), "ink", 6)
    a.t("OMEN 5", 0.80, "shop_yellow", -2.78, 0.62, align="LEFT", bold=0.05)
    a.t("The end of history.", 0.36, "white", -2.74, -0.12, align="LEFT")
    a.t("Again.", 0.36, "white", -2.74, -0.52, align="LEFT")
    a.f(rect(-2.60, -1.14, 0.22, 0.18), "white", 4, 0.03)                          # Schloss von ClosedAI
    a.f(band(arc(-2.60, -1.06, 0.075, 0, math.pi, 8), 0.035), "white", 4)
    a.t("ClosedAI", 0.26, "white", -2.38, -1.13, align="LEFT", bold=0.03)
    a.done()


def ad_ode():
    """Misanthropic „ODE“: ein Roboter mit Helm, Schwimmring und Warnweste."""
    a = Ad("ad_ode", "cream")
    c = (1.65, -0.10)
    a.f(circle(*c, 1.28, 36), "shop_teal", 1)
    def oval(rx, ry, y, t):
        return (c[0] + rx * math.cos(t), y + ry * math.sin(t))

    a.f(rect(c[0], -0.49, 0.34, 0.14), "bezel", 1.5)
    a.f(ellipse(c[0], -1.04, 0.86, 0.33, 28), "shop_red", 2)                      # Schwimmring, hinterer Teil
    a.f([(c[0] - 0.46, -1.10), (c[0] - 0.44, -0.54), (c[0] + 0.44, -0.54), (c[0] + 0.46, -1.10)], "steel", 3, 0.08)
    for s in (-1, 1):                                                              # Warnweste
        a.f([(c[0] + s * 0.45, -1.10), (c[0] + s * 0.43, -0.56), (c[0] + s * 0.15, -0.56), (c[0] + s * 0.05, -1.10)], "blink", 4)
        a.f([(c[0] + s * 0.455, -0.88), (c[0] + s * 0.45, -0.78), (c[0] + s * 0.105, -0.78), (c[0] + s * 0.085, -0.88)], "shop_yellow", 5)
    turn = [math.pi * (1.0 + k / 16) for k in range(17)]
    a.f([oval(0.86, 0.33, -1.04, t) for t in turn] + [oval(0.50, 0.10, -1.00, t) for t in turn[::-1]], "shop_red", 6)
    for k in range(4):
        t = math.pi * (1.07 + 0.24 * k)
        part = [t + 0.11 * math.pi * i / 4 for i in range(5)]
        a.f([oval(0.86, 0.33, -1.04, v) for v in part] + [oval(0.50, 0.10, -1.00, v) for v in part[::-1]], "white", 7)
    a.f(rect(c[0], 0.02, 1.30, 0.92), "steel", 4, 0.20)
    a.f(rect(c[0], -0.02, 1.06, 0.62), "ink", 5, 0.14)
    for s in (-1, 1):
        a.f(circle(c[0] + s * 0.25, 0.04, 0.125, 18), "shop_neon_b", 6)
        a.f(band([(c[0] + s * 0.13, 0.27 + 0.03), (c[0] + s * 0.36, 0.22)], 0.035), "shop_neon_b", 6)                  # besorgte Brauen
        a.f(rect(c[0] + s * 0.70, 0.0, 0.12, 0.30), "bezel", 3, 0.04)
    a.f(band([(c[0] - 0.12, -0.20), (c[0] - 0.04, -0.17), (c[0] + 0.04, -0.21), (c[0] + 0.12, -0.18)], 0.032), "shop_neon_b", 6)
    a.f([(c[0] - 0.68, 0.40)] + [(c[0] + 0.58 * math.cos(math.pi * (1 - k / 14)), 0.44 + 0.50 * math.sin(math.pi * k / 14)) for k in range(15)] + [(c[0] + 0.68, 0.40)], "shop_yellow", 7)   # Helm
    a.f(band([(c[0] - 0.02, 0.44), (c[0] - 0.02, 0.92)], 0.13), "blink", 8)
    a.t("ODE", 1.02, "shop_choco", -2.78, 0.70, align="LEFT", bold=0.045)
    a.t("We'd rather not.", 0.40, "ink", -2.74, -0.08, align="LEFT")
    a.t("(Safely.)", 0.32, "shop_choco", -2.74, -0.50, align="LEFT")
    a.t("Misanthropic", 0.26, "ink", -2.74, -1.13, align="LEFT", bold=0.03)
    a.done()


def ad_thrift():
    """CheapSeek „THRIFT 2“: ein Sparschwein mit Chip im Schlitz."""
    a = Ad("ad_thrift", "shop_yellow")
    c = (1.45, -0.15)
    for x in (-0.55, -0.22, 0.30, 0.62):
        a.f(rect(c[0] + x, c[1] - 0.72, 0.20, 0.42), "shop_pink" if x in (-0.55, 0.62) else "spring", 2 if x in (-0.55, 0.62) else 1, 0.05)
    a.f(ellipse(*c, 1.02, 0.72, 32), "shop_pink", 3)
    a.f([(c[0] - 0.80, c[1] + 0.34), (c[0] - 0.62, c[1] + 0.84), (c[0] - 0.36, c[1] + 0.56)], "spring", 4, 0.06)
    a.f(ellipse(c[0] - 0.96, c[1] - 0.04, 0.20, 0.25, 18), "spring", 4)
    for d in (-0.06, 0.06):
        a.f(ellipse(c[0] - 0.96 + d, c[1] - 0.04, 0.032, 0.07, 10), "shop_choco", 5)
    a.f(circle(c[0] - 0.56, c[1] + 0.18, 0.075, 14), "ink", 5)
    a.f(circle(c[0] - 0.54, c[1] + 0.205, 0.024, 8), "white", 6)
    a.f(band(arc(c[0] - 0.62, c[1] - 0.22, 0.17, math.pi * 1.15, math.pi * 1.85, 7), 0.030), "shop_choco", 5)
    a.f(band([(c[0] + 0.96, c[1] + 0.10), (c[0] + 1.10, c[1] + 0.20), (c[0] + 1.06, c[1] + 0.34), (c[0] + 0.98, c[1] + 0.26), (c[0] + 1.14, c[1] + 0.40)], 0.045), "spring", 2)
    a.f(rect(c[0] + 0.15, c[1] + 0.66, 0.62, 0.05), "shop_choco", 5, 0.02)
    a.f(rect(c[0] + 0.15, c[1] + 0.95, 0.44, 0.52), "ink", 4, 0.03)                # Chip fällt hinein
    a.f(rect(c[0] + 0.15, c[1] + 1.02, 0.22, 0.22), "steel", 5, 0.02)
    for k in range(3):
        for s in (-1, 1):
            a.f(rect(c[0] + 0.15 + s * 0.26, c[1] + 0.86 + k * 0.13, 0.09, 0.05), "white", 3)
    a.t("THRIFT 2", 0.80, "shop_red", -2.80, 0.72, align="LEFT", bold=0.05)
    a.t("97% as smart.", 0.36, "ink", -2.76, 0.02, align="LEFT", bold=0.03)
    a.t("3% of the price.", 0.36, "ink", -2.76, -0.40, align="LEFT", bold=0.03)
    a.t("CheapSeek - loose change accepted", 0.19, "ink", -2.76, -1.17, align="LEFT", bold=0.02, res=1)
    a.done()


def ad_grokk():
    """Grokk Industries: ein Megafon, das alles übertönt."""
    a = Ad("ad_grokk", "shop_red")
    c = (1.42, 0.05)
    for k in range(5):                                                             # Schallstrahlen
        t = math.pi * 0.72 + k * math.pi * 0.14
        a.f([(c[0] - 0.75 + 0.55 * math.cos(t - 0.07), c[1] + 0.9 * math.sin(t - 0.07)), (c[0] - 0.75 + 0.98 * math.cos(t), c[1] + 1.50 * math.sin(t) * 0.8), (c[0] - 0.75 + 0.55 * math.cos(t + 0.07), c[1] + 0.9 * math.sin(t + 0.07))], "shop_yellow", 1)
    a.f([(c[0] - 0.75, c[1] - 0.92), (c[0] - 0.75, c[1] + 0.92), (c[0] + 0.62, c[1] + 0.32), (c[0] + 0.62, c[1] - 0.32)], "white", 3)
    a.f(ellipse(c[0] - 0.75, c[1], 0.22, 0.94, 24), "ink", 4)
    a.f(ellipse(c[0] - 0.72, c[1], 0.10, 0.52, 20), "shop_yellow", 5)
    a.f(rect(c[0] + 0.92, c[1], 0.62, 0.66), "ink", 4, 0.10)
    a.f([(c[0] + 0.42, c[1] - 0.36), (c[0] + 0.74, c[1] - 0.30), (c[0] + 0.62, c[1] - 1.05), (c[0] + 0.32, c[1] - 1.05)], "ink", 2, 0.06)
    a.f(rect(c[0] + 1.26, c[1], 0.40, 0.44), "ink", 2, 0.08)
    a.f([(c[0] - 0.30, c[1] - 0.60), (c[0] - 0.30, c[1] + 0.725 - 0.0), (c[0] - 0.14, c[1] + 0.655), (c[0] - 0.14, c[1] - 0.655), (c[0] - 0.30, c[1] - 0.725)], "ink", 4)
    a.t("GROKK", 0.80, "white", -2.84, 0.78, align="LEFT", bold=0.055)
    a.t("Now with", 0.38, "ink", -2.80, 0.08, align="LEFT", bold=0.035)
    a.t("MORE OPINIONS", 0.33, "ink", -2.80, -0.32, align="LEFT", bold=0.035)
    a.t("Nobody asked.", 0.28, "white", -2.80, -1.12, align="LEFT")
    a.done()


def ad_verdia():
    """Verdia: eine Karte, aus der Geldscheine kommen."""
    a = Ad("ad_verdia", "shop_green")
    c = (1.45, 0.02)
    for k, (x, y, r) in enumerate(((-0.95, 0.72, 0.3), (-0.35, 0.98, -0.15), (0.30, 0.92, 0.2), (0.95, 0.74, -0.3))):
        co, si = math.cos(r), math.sin(r)
        quad = [(c[0] + x + a_ * co - b_ * si, c[1] + y + a_ * si + b_ * co) for a_, b_ in ((-0.36, -0.18), (0.36, -0.18), (0.36, 0.18), (-0.36, 0.18))]
        a.f(quad, "white", 1 + k % 2)
        a.f(circle(c[0] + x, c[1] + y, 0.115, 14), "shop_teal", 3)
        a.t("$", 0.17, "white", c[0] + x, c[1] + y, 4, bold=0.03, turn=r)
    a.f(rect(c[0], c[1] - 0.22, 2.40, 1.02), "ink", 5, 0.12)
    a.f(rect(c[0], c[1] - 0.22, 2.26, 0.88), "bezel", 6, 0.08)
    for d in (-0.72, 0.0, 0.72):
        a.f(circle(c[0] + d, c[1] - 0.22, 0.335, 26), "ink", 7)
        for outline in tech.blades(0.30, 0.09, 7, 0.55, c[0] + d, c[1] - 0.22, 2):
            a.f(outline, "steel", 8)
        a.f(circle(c[0] + d, c[1] - 0.22, 0.105, 14), "shop_yellow", 9)
    a.f(rect(c[0] - 0.12, c[1] - 0.80, 1.45, 0.14), "shop_yellow", 4)
    for k in range(16):
        a.f(rect(c[0] - 0.79 + k * 0.089, c[1] - 0.80, 0.018, 0.14), "shop_green", 5)
    a.f(rect(c[0] + 1.25, c[1] - 0.24, 0.10, 1.36), "steel", 6)
    a.t("The more you buy,", 0.37, "white", -2.82, 0.86, align="LEFT", bold=0.035)
    a.t("the more", 0.60, "white", -2.84, 0.24, align="LEFT", bold=0.045)
    a.t("you buy.", 0.60, "shop_yellow", -2.84, -0.38, align="LEFT", bold=0.045)
    a.t("VERDIA", 0.30, "ink", -2.80, -1.13, align="LEFT", bold=0.05)
    a.done()


def ad_here():
    """Leere Fläche mit Kleinanzeige: „YOUR AGI HERE“, ein angeklebter Zettel, eine Leiter und ein Eimer."""
    a = Ad("ad_here", "white")
    a.f([(-3.0, 1.5), (-3.0, 0.75), (-2.6, 1.5)], "lining", 1)
    a.f([(3.0, -1.5), (2.2, -1.5), (3.0, -0.95)], "lining", 1)
    a.f([(3.0, 1.5), (2.45, 1.5), (2.62, 1.22), (3.0, 1.05)], "shop_teal", 1)       # Rest des alten Plakats
    a.t("YOUR AGI HERE", 0.70, "shop_red", 0, 0.52, bold=0.05)
    a.t("Prime location. Space available since 1987.", 0.215, "ink", 0, -0.12, bold=0.02, res=1)
    a.f(rect(0, -0.86, 2.70, 0.62), "shop_yellow", 1, 0.08)
    a.t("CALL 555-0142", 0.32, "ink", 0, -0.86, bold=0.04)
    a.f(rect(2.05, -0.70, 0.62, 0.46), "lining", 2)
    a.f(rect(2.05, -0.44, 0.24, 0.09), "tape", 3)
    a.t("(ask for Gary)", 0.085, "ink", 2.05, -0.70, 4, bold=0.02, res=1)
    a.done()


BUILD = [food_truck, ice_cart, step_crate, market_stall, flea_table, news_box, billboard, ad_omen, ad_ode, ad_thrift, ad_grokk, ad_verdia, ad_here]
GROUPS = [
    ("truck", ["food_truck"], (-0.5, 0.25, -1.0)),
    ("eis", ["ice_cart"], (-0.45, 0.35, -1.0)),
    ("markt", ["market_stall", "step_crate"], (-0.35, 0.3, -1.0)),
    ("floh", ["flea_table"], (-0.3, 0.55, -1.0)),
    ("zeitung", ["news_box"], (-0.5, 0.3, -1.0)),
    ("wand", ["billboard"], (-0.6, 0.0, -1.0)),
    ("ads1", ["ad_omen", "ad_ode"], (0, 0, -1.0)),
    ("ads2", ["ad_thrift", "ad_grokk"], (0, 0, -1.0)),
    ("ads3", ["ad_verdia", "ad_here"], (0, 0, -1.0)),
]
