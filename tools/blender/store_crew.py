"""Kleidung der Verkäufer (Teile „Hat“ und „Apron“ in der .glb des Ladens): Schürzen, Mützen, Schnurrbart.

Koordinaten des Blob-Körpers wie in build_blob.py: Ursprung am Boden, das Gesicht schaut nach −Z.
body_r() und belly() sind dieselbe Form wie dort, damit der Stoff überall gleich weit vor der Haut liegt.
"""

import math

import bmesh
from mathutils import Matrix, Vector

import swf_house as h
import swf_lib as lib
from swf_house import plain, turned

MID, HALF, RAD, TOP = 0.6, 0.624, 0.42, 1.224


def skin(a, y, gap):
    """Punkt gap vor der Haut; a = Winkel von vorn (−Z) zur Seite (+X)."""
    u = max(-0.999, min(0.999, (y - MID) / HALF))
    r = RAD * (1.0 - abs(u) ** 2.25) ** (1.0 / 2.25) * (1.0 - 0.055 * u) * (1.0 - 0.035 * math.exp(-((u - 0.06) / 0.24) ** 2))
    r += 0.022 * math.exp(-((y - 0.38) / 0.2) ** 2) * max(0.0, math.cos(a)) ** 2 + gap
    return Vector((r * math.sin(a), y, -r * math.cos(a)))


def patch(p, y0, y1, wide, mat, gap=0.012, ny=10, na=14, both=False):
    """Stoffbahn am Körper von y0 bis y1; wide(t) = halber Winkel auf Höhe t (0 unten, 1 oben)."""
    bm = bmesh.new()
    rows = []
    for i in range(ny + 1):
        t = i / ny
        y, w = y0 + (y1 - y0) * t, wide(t)
        rows.append([bm.verts.new(skin(-w + 2.0 * w * k / na, y, gap)) for k in range(na + 1)])
    for a, b in zip(rows, rows[1:]):
        for k in range(na):
            f = bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
            f.normal_update()
            c = f.calc_center_median()
            if f.normal.dot(Vector((c.x, 0, c.z))) < 0:
                f.normal_flip()
    p.merge(bm, mat)


def band(p, y, high, mat, gap=0.014, n=28, lift=0.0):
    """Gurt rund um den Körper; lift: hinten so viel höher als vorn."""
    bm = bmesh.new()
    rings = []
    for dy, g in ((0.0, 0.0), (0.004, gap), (high - 0.004, gap), (high, 0.0)):
        rings.append([bm.verts.new(skin(math.tau * k / n, y + dy + lift * 0.5 * (1.0 - math.cos(math.tau * k / n)), g)) for k in range(n)])
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            f = bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
            f.normal_update()
            c = f.calc_center_median()
            if f.normal.dot(Vector((c.x, 0, c.z))) < 0:
                f.normal_flip()
    p.merge(bm, mat)


def pocket(p, y, a, w, high, mat, gap=0.026):
    c = skin(a, y, gap)
    p.box(tuple(c), (w, high, 0.012), mat, 0.004, rot=(0, -a, 0), seg=1)


def apron(p, mat, trim, y0=0.12, y1=0.60):
    """Latzschürze mit Saum und Bändern."""
    patch(p, y0, y1, lambda t: 1.15 - 0.62 * max(0.0, (t - 0.62) / 0.38) ** 0.7, mat)
    patch(p, y0 - 0.004, y0 + 0.028, lambda t: 1.17, trim, 0.0145, 2)
    patch(p, y1 - 0.03, y1 + 0.004, lambda t: 0.545, trim, 0.0145, 2)
    band(p, 0.405, 0.030, trim, 0.0165)


def chef(p, mats=("wg_red", "wg_white", "od_green")):
    """Weiße Schürze, Halstuch in den Farben des Hauses und ein Schnurrbart mit Ambitionen."""
    apron(p, "wg_white", "wg_red")
    pocket(p, 0.27, 0.30, 0.13, 0.10, "wg_paper")
    c = skin(0.30, 0.345, 0.030)
    for k in range(2):                                                      # Kochlöffel und Schraubendreher
        p.rod((c.x - 0.025 + 0.05 * k, 0.29, c.z), (c.x - 0.035 + 0.07 * k, 0.40, c.z - 0.012), 0.008, ("wg_pine", "wg_red")[k], seg=6, r=0.0)
    p.merge(lib.ball(0.020), "wg_pine", Matrix.Translation((c.x - 0.035, 0.41, c.z - 0.012)) @ Matrix.Diagonal((1, 1.4, 0.5, 1)))
    for m in (-1, 1):
        pts = [skin(m * a, y, 0.022) for a, y in ((0.02, 0.752), (0.14, 0.742), (0.27, 0.748), (0.37, 0.775), (0.42, 0.800))]
        for k, (q, r) in enumerate(zip(pts, (0.026, 0.030, 0.025, 0.017, 0.010))):
            p.merge(lib.ball(r), "wg_walnut", Matrix.Translation(q) @ Matrix.Diagonal((1.35, 0.85, 0.8, 1)))
        for a, b in zip(pts, pts[1:]):
            p.rod(tuple(a), tuple(b), 0.012, "wg_walnut", seg=6, r=0.0)


def chef_hat(p):
    turned(p, [(0.268, 1.075), (0.282, 1.080), (0.290, 1.24), (0.278, 1.25)], "wg_white", (0, 0, 0), 24)
    for k in range(8):
        a = k * math.tau / 8
        h.puff(p, (0.19 * math.cos(a), 1.335, 0.19 * math.sin(a)), 0.150, "wg_white", 2, 0.80)
    h.puff(p, (0, 1.41, 0), 0.20, "wg_white", 2, 0.72)


def builder(p):
    """Orange Schürze mit Werkzeuggürtel."""
    apron(p, "ind_orange", "hall_navy")
    band(p, 0.300, 0.060, "wg_walnut", 0.022)
    c = skin(0.0, 0.330, 0.026)
    p.box(tuple(c), (0.075, 0.055, 0.012), "wg_brass", 0.005, seg=1)
    for a, mat in ((0.62, "wg_card"), (-0.62, "wg_card"), (1.35, "wg_walnut")):
        pocket(p, 0.265, a, 0.13, 0.13, mat, 0.040)
    q = skin(0.62, 0.36, 0.045)                                             # Hammer, Zollstock, Bleistift am Ohr
    p.rod((q.x, 0.27, q.z), (q.x + 0.01, 0.42, q.z), 0.011, "wg_pine", seg=6, r=0.0)
    p.box((q.x + 0.01, 0.43, q.z), (0.10, 0.034, 0.034), "steel", 0.006, seg=1)
    q = skin(-0.62, 0.36, 0.045)
    for k in range(3):
        p.box((q.x - 0.018 + 0.018 * k, 0.35, q.z), (0.012, 0.13, 0.022), "wg_yellow", 0.0)
    q = skin(1.45, 0.93, 0.010)
    p.rod((q.x, q.y, q.z + 0.07), (q.x, q.y + 0.03, q.z - 0.10), 0.009, "wg_yellow", seg=6, r=0.0)


def hard_hat(p):
    """Bauhelm, gelb, mit Rippen und Aufkleber."""
    prof = [(0.345, 1.040), (0.350, 1.052), (0.318, 1.066), (0.316, 1.10), (0.295, 1.19), (0.235, 1.275), (0.140, 1.325), (0.0, 1.342)]
    turned(p, prof, "wg_yellow", (0, 0, 0), 28)
    turned(p, [(0.300, 1.048), (0.345, 1.040)], "wg_iron", (0, 0, 0), 28)
    p.box((0, 1.052, -0.355), (0.30, 0.014, 0.12), "wg_yellow", 0.006, rot=(0.12, 0, 0), seg=1)
    for m in (-1, 0, 1):
        p.tube([(m * 0.085, 1.10 + 0.02 * abs(m) * 0, -0.312 + 0.012 * abs(m)), (m * 0.085, 1.215, -0.265 + 0.01 * abs(m)), (m * 0.085, 1.330 - 0.014 * abs(m), -0.10), (m * 0.085, 1.342 - 0.014 * abs(m), 0.05), (m * 0.085, 1.24, 0.24)],
               0.014, "wg_yellow", seg=6)


def polar(p):
    """Dicker Schal mit Enden vorn und ein Eiszapfen an der Stelle, wo andere eine Nase haben."""
    for k, m in enumerate(("wg_red", "wg_white", "wg_red")):
        band(p, 0.560 + k * 0.026, 0.028, m, 0.034, 28, 0.045)
    for m, t in ((-1, 0.24), (1, 0.31)):
        for k in range(5):
            c = skin(0.16 * m + 0.05, 0.56 - (k + 0.5) * t / 5, 0.030)
            p.box(tuple(c), (0.085, t / 5, 0.022), ("wg_red", "wg_white")[k % 2], 0.004, rot=(0, -0.16 * m, 0), seg=1)
        for k in range(4):
            c = skin(0.16 * m + 0.05, 0.56 - t, 0.030)
            p.rod((c.x - 0.032 + 0.021 * k, c.y, c.z), (c.x - 0.034 + 0.022 * k, c.y - 0.035, c.z), 0.006, "wg_red", seg=5, r=0.0)


def ushanka(p):
    """Fellmütze mit Ohrenklappen und Schneeflocke."""
    turned(p, [(0.285, 1.035), (0.318, 1.050), (0.322, 1.140), (0.300, 1.155)], "wg_linen", (0, 0, 0), 26)
    turned(p, [(0.300, 1.13), (0.290, 1.22), (0.230, 1.290), (0.120, 1.325), (0.0, 1.332)], "hall_navy", (0, 0, 0), 26)
    for k in range(20):                                                     # Fell rundherum
        a = k * math.tau / 20
        h.puff(p, (0.308 * math.cos(a), 1.095 + 0.008 * (k % 2), 0.308 * math.sin(a)), 0.062, "wg_linen", 1, 0.95)
    for m in (-1, 1):
        for k in range(4):
            q = skin(m * 1.62, 1.03 - k * 0.075, 0.022)
            h.puff(p, tuple(q), 0.078 - 0.006 * k, "wg_linen", 1, 0.95)
    for k in range(3):
        a = k * math.pi / 3
        p.rod((0.055 * math.cos(a), 1.215 + 0.055 * math.sin(a), -0.300), (-0.055 * math.cos(a), 1.215 - 0.055 * math.sin(a), -0.300), 0.007, "wg_white", seg=5, r=0.0)
