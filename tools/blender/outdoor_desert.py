"""Wüste und Himmel: Wohnwagen, versunkener Serverschrank, Krater mit UFO, Satellitenschüssel, Solar-Pilot,
Rinderskelett, Geier, Fernrohr, Heißluftballon."""

from outdoor_shapes import *
from swf_lib import cut
from tech_parts import block, slab, soften


# --- Wohnwagen --------------------------------------------------------------------------------

def caravan():
    """Verlassener Wohnwagen, 4,2 m Aufbau, Deichsel nach vorn (-Z), Tür rechts (+X)."""
    p = Model("caravan")
    w, floor, roof = 1.04, 0.52, 2.46
    side = [(-1.88, floor), (-2.06, 1.10), (-1.80, 2.10), (-1.20, roof), (1.30, roof), (1.92, 2.12), (2.08, 1.15), (1.96, floor)]
    radii = [0.10, 0.45, 0.45, 0.40, 0.40, 0.45, 0.45, 0.10]
    outline = lib.rounded(side, radii, 5)
    body = lib.to_object(lib.prism(outline, Z, Y, X, -w, w), "cream")
    soften(body, 0.075, 3)
    # Radlauf, Fenster und Tür als Vertiefung
    cut(body, slab([(0.10, 0.30), (0.10, 0.72), (0.24, 0.90), (0.76, 0.90), (0.90, 0.72), (0.90, 0.30)], "ink", Z, Y, X, -1.2, 1.2, 0.10, 3), "DIFFERENCE")
    p.skin([body])
    low = lib.to_object(lib.prism(lib.inset(outline, -0.006), Z, Y, X, -w - 0.006, w + 0.006), "tint")   # Farbband unten
    soften(low, 0.075, 3)
    cut(low, block((3.0, 0.60, 5.0), "tint", (0, 0.94, 0), 0.0), "INTERSECT")
    cut(low, slab([(0.10, 0.30), (0.10, 0.72), (0.24, 0.90), (0.76, 0.90), (0.90, 0.72), (0.90, 0.30)], "ink", Z, Y, X, -1.2, 1.2, 0.10, 3), "DIFFERENCE")
    p.skin([low])
    for s in (-1, 1):                                                          # Zierleiste
        p.box((s * (w + 0.006), 1.245, 0.0), (0.022, 0.045, 3.86), "steel", 0.008, seg=1)
    # Fenster: rechts vorn, links zwei, Stirn und Heck
    def window(face, at, sx, sy, glass="ink"):
        with p.on(face, at) as q:
            q.plate(rect(0, 0, sx + 0.10, sy + 0.10), "steel", -0.03, 0.022, r=0.10, seg=3)
            q.plate(rect(0, 0, sx, sy), glass, 0.0, 0.028, r=0.07, seg=3)
    window("+x", (w, 1.68, -1.00), 0.86, 0.52)
    window("-x", (-w, 1.68, -1.00), 0.86, 0.52)
    window("-x", (-w, 1.68, 0.85), 0.86, 0.52)
    with p.on("-x", (-w - 0.03, 1.68, 0.85)) as q:                             # mit Brettern vernagelt
        q.box((0, 0.10, 0.0), (1.16, 0.15, 0.03), "od_plank", 0.008, rot=(0, 0, 0.14), seg=1)
        q.box((0.02, -0.12, 0.012), (1.12, 0.14, 0.03), "wood", 0.008, rot=(0, 0, -0.10), seg=1)
    for z, tilt, y in ((-1.95, -0.30, 1.66), (2.00, 0.27, 1.68)):
        with p.placed(move((0, y, z), pitch=-tilt)) as q:
            q.box((0, 0, 0), (1.42, 0.58, 0.05), "steel", 0.022, seg=1)
            q.box((0, 0, -0.012 if z < 0 else 0.012), (1.32, 0.48, 0.05), "ink", 0.018, seg=1)
    # Tür: steht einen Spalt offen, Stufe davor
    p.box((w - 0.004, 1.32, -0.18), (0.03, 1.42, 0.66), "ink", 0.01, seg=1)
    with p.placed(move((w + 0.02, 1.32, 0.15), yaw=-0.75)) as q:
        q.box((0, 0, -0.33), (0.045, 1.40, 0.64), "cream", 0.016)
        q.box((0.026, 0.36, -0.33), (0.012, 0.34, 0.40), "ink", 0.004, seg=1)
        q.box((0.034, -0.08, -0.56), (0.03, 0.035, 0.10), "steel", 0.010, seg=1)
        q.box((0.026, -0.42, -0.33), (0.010, 0.42, 0.60), "tint", 0.004, seg=1)
    p.box((w + 0.36, 0.17, -0.18), (0.42, 0.045, 0.62), "steel", 0.012, seg=1)
    for z in (-0.44, 0.08):
        p.rod((w + 0.36, 0.17, z), (w + 0.34, -0.10, z), 0.018, "steel", 6, 0.0)
    # Räder: rechts platt, links auf Hohlblockstein
    for s in (-1, 1):
        if s > 0:
            p.turned([(-0.10, 0.0), (-0.10, 0.27), (-0.085, 0.345), (-0.045, 0.375), (0.045, 0.375), (0.085, 0.345), (0.10, 0.27), (0.085, 0.20), (0.07, 0.0)], "tire", (w - 0.10, 0.365, 0.50), "x", 22)
            p.box((w - 0.10, 0.040, 0.50), (0.25, 0.10, 0.60), "tire", 0.045, seg=2)      # Platten
            p.cyl((w - 0.03, 0.365, 0.50), 0.195, 0.05, "steel", "x", seg=16, r=0.014)
            egg(p, (w + 0.002, 0.365, 0.50), (0.022, 0.062, 0.062), "od_rust", 9, 6)
        else:
            for y in (0.09, 0.28):
                p.box((-w + 0.14, y, 0.50 + 0.03 * (y > 0.2)), (0.22, 0.18, 0.42), "concrete", 0.018, rot=(0, 0.1 * (y > 0.2), 0), seg=1)
            p.cyl((-w + 0.14, 0.44, 0.50), 0.10, 0.10, "od_rust", "x", seg=12, r=0.01)
    # Deichsel
    for s in (-1, 1):
        p.rod((s * 0.52, 0.52, -1.70), (0, 0.50, -2.86), 0.038, "ink", 8, 0.0)
    p.box((0, 0.50, -2.92), (0.10, 0.09, 0.26), "steel", 0.02, seg=1)
    p.rod((0.10, 0.62, -2.60), (0.10, 0.02, -2.60), 0.028, "steel", 8, 0.0)
    p.cyl((0.10, 0.06, -2.60), 0.075, 0.05, "tire", "x", seg=12, r=0.01)
    lathe_y(p, [(0.0, 0.0), (0.0, 0.14), (0.42, 0.14), (0.47, 0.10), (0.48, 0.045), (0.54, 0.04), (0.54, 0.0)], "od_rust", (0, 0.50, -2.36), 14)
    for x, z in ((-0.90, 1.80), (0.90, 1.80), (-0.90, -1.72)):                 # Stützen
        p.rod((x, 0.56, z), (x, -0.12, z), 0.028, "steel", 6, 0.0)
        p.box((x, 0.01, z), (0.17, 0.03, 0.17), "steel", 0.008, seg=1)
    # Dach: Luke, Antenne aus Kleiderbügel, Rostflecken
    p.box((0.20, roof + 0.03, 0.30), (0.56, 0.09, 0.56), "white", 0.03)
    p.rod((-0.55, roof - 0.04, 0.95), (-0.55, roof + 0.95, 0.95), 0.016, "steel", 6, 0.0)
    for k, y in enumerate((0.62, 0.76, 0.90)):
        p.rod((-0.55 - 0.34 + k * 0.07, roof + y, 0.95), (-0.55 + 0.34 - k * 0.07, roof + y, 0.95), 0.011, "steel", 5, 0.0)
    # Vorzelt-Rest: zwei Stangen, zerrissene Plane an der Türseite
    x0, x1 = w - 0.02, w + 1.75
    for z, h in ((-1.15, 2.02), (1.02, 1.62)):
        p.rod((x1, h, z), (x1 + 0.03, -0.15, z), 0.022, "steel", 7, 0.0)
    rows = []
    for i in range(9):
        t = i / 8
        z = -1.18 + t * 2.24
        reach = [1.0, 1.0, 0.96, 1.0, 0.72, 0.55, 0.62, 0.90, 1.0][i]
        row = []
        for j in range(5):
            u = j / 4 * reach
            y = 2.28 + (2.02 - 0.40 * t - 2.28) * u - 0.16 * math.sin(math.pi * u) * (0.6 + 0.4 * t)
            row.append((x0 + (x1 - x0) * u, y, z))
        rows.append(row)
    sheet(p, rows, 0.016, "tint", mats=lambda i, j: "tint" if i % 2 else "white")
    p.build()


# --- Versunkener Rechnerschrank ---------------------------------------------------------------

def sunk_rack():
    """Serverschrank aus der letzten Blase, schief im Sand. Vergilbte Geräte, offene Tür, Röhrenmonitor."""
    p = Model("sunk_rack")
    with p.placed(move((0, -0.55, 0.15), yaw=0.0, pitch=-0.20, roll=0.27)) as q:
        w, h, d = 0.86, 2.55, 0.94
        case = block((w, h, d), "frame", (0, h / 2, 0), 0.035)
        cut(case, block((w - 0.12, h - 0.16, d), "ink", (0, h / 2, -0.10), 0.01), "DIFFERENCE")
        soften(case, 0.012, 1)
        q.skin([case])
        for k, (hh, kind) in enumerate(((0.30, "disk"), (0.22, "unit"), (0.0, ""), (0.22, "unit"), (0.36, "disk"), (0.16, "lcd"), (0.22, "unit"))):
            y = 0.52 + sum((0.32, 0.24, 0.20, 0.24, 0.38, 0.18, 0.24)[:k]) + hh / 2
            if not kind:
                continue
            z = -0.36 - (0.07 if k == 3 else 0.0)                              # einer steht heraus
            q.box((0, y, z + 0.28), (0.72, hh, 0.60), "cream", 0.016, seg=1)
            f = z - 0.023
            if kind == "disk":
                for i in range(3):
                    q.box((-0.215 + i * 0.215, y, f - 0.008), (0.185, hh - 0.07, 0.016), "card", 0.006, seg=1)
                    q.box((-0.215 + i * 0.215, y + hh * 0.14, f - 0.018), (0.12, 0.018, 0.006), "ink", 0.0)
            elif kind == "lcd":
                q.box((-0.12, y, f - 0.004), (0.36, 0.085, 0.008), "od_green", 0.0)
                q.box((0.22, y, f - 0.006), (0.055, 0.055, 0.012), "od_red", 0.004, seg=1)
            else:
                for i in range(6):
                    q.box((-0.28 + i * 0.062, y, f - 0.003), (0.030, hh - 0.09, 0.006), "ink", 0.0)
                q.box((0.215, y, f - 0.006), (0.20, 0.09, 0.012), "card", 0.004, seg=1)
                q.cyl((0.30, y - 0.065, f - 0.004), 0.013, 0.010, "od_red" if k != 3 else "led", "z", seg=8, r=0.0)
        with q.placed(move((-0.43, 1.42, -0.46), yaw=1.95, roll=0.05)) as t:   # Glastür hängt schief
            t.box((0.41, 0, 0), (0.82, 2.02, 0.030), "frame", 0.012, seg=1)
            t.box((0.41, 0.02, -0.004), (0.62, 1.76, 0.034), "rack_dark", 0.006, seg=1)
            t.box((0.75, 0.0, -0.028), (0.030, 0.20, 0.030), "steel", 0.010, seg=1)
        q.box((0, h - 0.055, -0.475), (0.62, 0.075, 0.010), "od_red", 0.003, seg=1)      # Firmenschild
        with q.on("-z", (0, h - 0.055, -0.4802)) as t:
            t.merge(text_mesh("DOT.BOMB", 0.034), "white")
        for a, b, c in (((0.20, 1.35, -0.40), (0.34, 1.05, -0.62), (0.30, 0.62, -0.52)), ((0.05, 1.30, -0.42), (0.12, 0.95, -0.70), (0.02, 0.60, -0.58))):
            q.tube(spline([a, b, c], 5), 0.014, "od_blue", 5)
    # Röhrenmonitor daneben
    with p.placed(move((1.12, 0.12, -0.55), yaw=0.45, pitch=0.34, roll=-0.16)) as q:
        q.loft([[(x * 0.27 * s, y * 0.235 * s + 0.20, z) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z, s in ((-0.20, 0.96), (-0.17, 1.0), (0.02, 1.0), (0.24, 0.62), (0.26, 0.56))], "cream")
        q.box((0, 0.215, -0.205), (0.43, 0.345, 0.030), "ink", 0.030, seg=2)
        q.box((-0.10, 0.27, -0.222), (0.12, 0.020, 0.003), "led", 0.0)
        q.box((-0.055, 0.23, -0.222), (0.21, 0.016, 0.003), "led", 0.0)
        q.box((0.20, 0.035, -0.203), (0.035, 0.022, 0.012), "led", 0.0)
    # Tastatur, halb verweht
    p.box((0.42, 0.035, -1.08), (0.50, 0.05, 0.19), "cream", 0.014, rot=(0.12, -0.35, 0.10), seg=1)
    p.box((0.42, 0.062, -1.08), (0.44, 0.016, 0.13), "card", 0.004, rot=(0.12, -0.35, 0.10), seg=1)
    p.build()


def sand_drift():
    """Sandwehe: flacher Hügel mit Rand unter der Erde, Farbe des Bodens. 3,4 × 2,6 m."""
    p = Model("sand_drift")
    rows = []
    n = 26
    for r, y in ((1.0, -0.16), (0.86, -0.015), (0.66, 0.10), (0.44, 0.235), (0.22, 0.325), (0.06, 0.345)):
        rows.append([(math.cos(k * math.tau / n) * r * 1.70 * (1 + 0.10 * math.sin(k * 0.72 + 1)), y * (1.0 + 0.18 * math.sin(k * 0.48)) if y > 0 else y,
                      math.sin(k * math.tau / n) * r * 1.30 * (1 + 0.12 * math.cos(k * 0.97)) + 0.16 * (1 - r)) for k in range(n)])
    p.loft(rows, "tint")
    p.build(80)


# --- Krater und UFO ---------------------------------------------------------------------------

def crater():
    """Einschlag: aufgeworfener Wall in Bodenfarbe, verbrannte Mulde, Brocken. Außen 10,6 m."""
    p = Model("crater")
    n = 44
    wob = [1.0 + 0.045 * math.sin(k * 0.9) + 0.035 * math.sin(k * 2.3 + 1) for k in range(n)]
    high = [1.0 + 0.22 * math.sin(k * 1.3 + 2) + 0.14 * math.sin(k * 3.1) for k in range(n)]

    def ring(r, y, k):
        a = k * math.tau / n
        return Vector((math.cos(a) * r * wob[k], y * (high[k] if y > 0.12 else 1.0), math.sin(a) * r * wob[k]))

    def band(rows, mat, close=False):
        bm = bmesh.new()
        vs = [[bm.verts.new(ring(r, y, k)) for k in range(n)] for r, y in rows]
        for a, b in zip(vs, vs[1:]):
            for k in range(n):
                bm.faces.new((a[k], b[k], b[(k + 1) % n], a[(k + 1) % n]))
        if close:
            tip = bm.verts.new((0, rows[-1][1], 0))
            for k in range(n):
                bm.faces.new((vs[-1][k], tip, vs[-1][(k + 1) % n]))
        bm.normal_update()
        if sum(f.normal.y for f in bm.faces) < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        p.merge(bm, mat)

    band([(5.30, -0.20), (4.85, 0.00), (4.30, 0.20), (3.75, 0.58), (3.45, 0.74), (3.20, 0.70)], "tint")
    band([(3.20, 0.70), (2.90, 0.48), (2.50, 0.22), (1.90, 0.10), (1.00, 0.075)], "od_scorch", True)
    rng = random.Random(6)
    for k in range(15):
        a, r = rng.uniform(0, math.tau), rng.uniform(3.6, 5.4)
        s = rng.uniform(0.09, 0.25)
        stone(p, (math.cos(a) * r, 0.04 + max(0.0, 4.6 - r) * 0.42, math.sin(a) * r), (s, s * 0.7, s * 0.9), "tint" if k % 3 else "od_scorch", k, 1, 0.2)
    p.build(60)


def ufo():
    """Kleine fliegende Untertasse, 3,9 m, etwas ramponiert. Ursprung unten in der Mitte, waagerecht."""
    p = Model("ufo")
    hull = [(0.02, 0.0), (0.02, 0.62), (0.10, 0.86), (0.30, 1.42), (0.47, 1.86), (0.53, 1.95), (0.60, 1.95), (0.66, 1.86), (0.78, 1.42), (0.92, 1.02), (0.99, 0.86)]
    lathe_y(p, hull + [(0.99, 0.0)], "steel", (0, 0, 0), 40)
    lathe_y(p, [(0.515, 1.925), (0.52, 1.985), (0.565, 2.005), (0.61, 1.985), (0.615, 1.925)], "ink", (0, 0, 0), 40)
    lathe_y(p, [(-0.06, 0.0), (-0.06, 0.40), (0.03, 0.56), (0.03, 0.0)], "ink", (0, 0, 0), 24)          # Triebwerk
    lathe_y(p, [(-0.065, 0.0), (-0.065, 0.30), (-0.05, 0.32)], "led", (0, 0, 0), 20)
    lathe_y(p, [(0.955, 0.90), (1.03, 0.905), (1.06, 0.86), (1.06, 0.78), (0.98, 0.78)], "od_blue", (0, 0, 0), 32)   # Ring der Kuppel
    for k in range(6):                                                         # Lüftungsgitter, in der Schräge
        a = k * math.tau / 6 + 0.5
        n = Vector((math.cos(a) * 0.30, 0.95, math.sin(a) * 0.30)).normalized()
        c = Vector((math.cos(a) * 1.36, 0.80, math.sin(a) * 1.36))
        p.rod(c - n * 0.02, c + n * 0.014, 0.115, "bezel", 14, 0.004)
        p.rod(c - n * 0.02, c + n * 0.020, 0.075, "ink", 12, 0.0)
    # Cockpit
    lathe_y(p, [(0.99, 0.0), (0.99, 0.80), (1.00, 0.0)], "ink", (0, 0, 0), 20)
    p.box((0, 1.10, -0.42), (0.62, 0.22, 0.20), "bezel", 0.05)
    for k in range(5):
        p.box((-0.20 + k * 0.10, 1.215, -0.40), (0.055, 0.020, 0.055), ("led", "od_red", "tape", "led", "od_red")[k], 0.006, seg=1)
    p.box((0, 1.13, 0.24), (0.42, 0.18, 0.38), "od_red", 0.06)
    p.box((0, 1.42, 0.40), (0.42, 0.50, 0.12), "od_red", 0.055, rot=(0.12, 0, 0))
    p.rod((0.0, 1.02, -0.10), (0.0, 1.32, -0.16), 0.018, "steel", 7, 0.0)
    egg(p, (0, 1.345, -0.165), (0.045, 0.045, 0.045), "od_red", 9, 6)
    # Glaskuppel
    dome = [(1.02 + 0.80 * math.sin(t * math.pi / 14) ** 0.95, 0.80 * math.cos(t * math.pi / 14)) for t in range(8)]
    lathe_y(p, [(y, max(r, 0.0) if i < 7 else 0.0) for i, (y, r) in enumerate(dome)], "glass", (0, 0, 0), 28)
    p.rod((0.18, 1.80, 0.12), (0.30, 2.36, 0.20), 0.016, "steel", 6, 0.0)       # Antenne, verbogen
    p.rod((0.30, 2.36, 0.20), (0.52, 2.50, 0.20), 0.014, "steel", 6, 0.0)
    egg(p, (0.54, 2.51, 0.20), (0.055, 0.055, 0.055), "od_red", 9, 6)
    # Fahrschule
    with p.placed(move((0, 0.74, -1.63), pitch=0.36)) as q:
        q.box((0, 0, 0), (0.44, 0.30, 0.020), "white", 0.010, rot=(0, 0, 0.07), seg=1)
        with q.placed(move((0, 0, -0.0125), roll=0.07) @ tech.face("-z", (0, 0, 0))) as t:
            t.merge(text_mesh("L", 0.19, 2), "od_red")
    p.build(40)
    for name, phase in (("ufo_lights_a", 0), ("ufo_lights_b", 1)):              # Lauflicht: zwei Gruppen im Wechsel
        q = Model(name, parent="ufo")
        for k in range(phase, 16, 2):
            a = k * math.tau / 16
            egg(q, (math.cos(a) * 1.985, 0.565, math.sin(a) * 1.985), (0.052, 0.046, 0.052), "od_flame" if phase else "led", 8, 5)
        q.build()


def cordon():
    """Absperrpfosten mit Band zum nächsten Pfosten: neun davon ergeben einen Kreis mit 7 m Radius."""
    p = Model("cordon")
    chord = 2 * 7.0 * math.sin(math.pi / 9)
    p.box((0, 0.045, 0), (0.42, 0.09, 0.42), "ink", 0.03, seg=1)
    p.cyl((0, 0.55, 0), 0.034, 1.00, "white", "y", seg=9, r=0.0)
    for y in (0.36, 0.74):
        p.cyl((0, y, 0), 0.0355, 0.17, "od_red", "y", seg=9, r=0.0)
    egg(p, (0, 1.07, 0), (0.055, 0.05, 0.055), "od_red", 9, 6)
    n = 18
    pts = bow((0, 0.93, 0), (chord, 0.93, 0), 0.10, n)
    grid = [[Vector(q) + Vector((0, dy, 0.03 * math.sin(k * 0.8) * (dy > 0))) for dy in (-0.045, 0.045)] for k, q in enumerate(pts)]
    sheet(p, grid, 0.006, "white", mats=lambda i, j: "od_red" if i % 2 else "white")
    p.build()


# --- Technik in der Wüste ---------------------------------------------------------------------

def dish():
    """Satellitenschüssel, 4,4 m, auf Betonsockel. Dreht sich nicht mehr; im Reflektor wohnt jemand."""
    p = Model("dish")
    p.box((0, 0.10, 0), (2.1, 0.90, 2.1), "concrete", 0.06)
    lathe_y(p, [(0.55, 0.0), (0.55, 0.46), (0.62, 0.46), (0.68, 0.30), (2.05, 0.24), (2.12, 0.34), (2.25, 0.34), (2.25, 0.0)], "enclosure", (0, 0, 0), 20)
    p.box((0.0, 0.98, 0.42), (0.42, 0.62, 0.26), "bezel", 0.03)                # Schaltkasten
    p.box((0.0, 1.02, 0.555), (0.32, 0.44, 0.012), "steel", 0.004, seg=1)
    p.box((0.0, 2.42, 0.10), (0.62, 0.44, 0.60), "steel", 0.06)                # Gabel
    tilt = math.radians(52)
    with p.placed(move((0, 2.62, 0.02), pitch=tilt)) as q:                     # Schüssel schaut entlang -Z, nach oben gekippt
        q.rod((0, 0, 0.35), (0, 0, 0.75), 0.24, "ink", 14, 0.02)
        prof_out, prof_in = [], []
        for k in range(10):
            r = 2.2 * k / 9
            z = -0.62 * (r / 2.2) ** 2 + 0.05
            prof_out.append((z + 0.055, r))
            prof_in.append((z, r))
        ringed = prof_out + [(prof_out[-1][0] - 0.03, 2.27), (prof_in[-1][0] - 0.03, 2.27)] + prof_in[::-1]
        q.turned(ringed, "white", (0, 0, 0), "z", 40)
        for k in range(8):                                                     # Rippen hinten
            a = k * math.tau / 8
            pts = [(math.cos(a) * r, math.sin(a) * r, -0.62 * (r / 2.2) ** 2 + 0.15) for r in (0.22, 0.8, 1.4, 2.0)]
            q.tube(pts, 0.045, "steel", 6)
        for k in range(3):
            a = k * math.tau / 3 + math.pi / 2
            q.rod((math.cos(a) * 1.85, math.sin(a) * 1.85, -0.40), (math.cos(a) * 0.10, math.sin(a) * 0.10, -1.72), 0.030, "steel", 7, 0.0)
        q.turned([(-1.92, 0.0), (-1.92, 0.10), (-1.66, 0.13), (-1.60, 0.20), (-1.55, 0.20), (-1.55, 0.0)], "ink", (0, 0, 0), "z", 16)
        # Nest im unteren Rand
        with q.placed(move((0, -1.62, -0.37), pitch=-tilt)) as t:
            for k in range(3):
                t.torus((0, -0.03 + k * 0.045, 0), 0.24 + k * 0.03, 0.045, "bark" if k % 2 else "od_straw", "y", 14, 5)
            for x, z in ((-0.08, 0.02), (0.08, 0.05), (0.01, -0.09)):
                egg(t, (x, 0.05, z), (0.055, 0.070, 0.055), "od_bone", 8, 6)
    for a, x, z, s in ((0, -0.55, 1.052, 0.20), (1, 0.40, 1.052, 0.14)):       # Rostfahnen am Sockel
        p.box((x, 0.36, z), (s, 0.30, 0.006), "od_rust", 0.0)
    for k in range(5):                                                         # Leiter
        p.box((-0.34, 0.75 + k * 0.28, 0), (0.12, 0.035, 0.34), "steel", 0.010, seg=1)
    p.build()


def solar_test():
    """Solar-Pilotprojekt: ein Modul auf Holzgestell. Das Kabel kommt vom Dieselgenerator."""
    p = Model("solar_test")
    tilt = 0.62
    with p.placed(move((0, 1.02, 0), pitch=tilt)) as q:                        # Fläche schaut nach -Z und oben
        q.box((0, 0, 0.02), (2.10, 1.34, 0.05), "steel", 0.014, seg=1)
        q.box((0, 0, -0.010), (2.02, 1.26, 0.020), "od_solar", 0.0)
        rects = [(-1.0 + 0.336 * k, 0, 0.012, 1.26) for k in range(1, 6)] + [(0, -0.63 + 0.315 * k, 2.02, 0.012) for k in range(1, 4)]
        with q.on("-z", (0, 0, -0.0205)) as t:
            t.quads(rects, "bezel", 0.0)
    for s in (-1, 1):
        p.box((s * 0.80, 0.70, 0.34), (0.08, 1.75, 0.08), "wood", 0.014, rot=(0.10, 0, 0), seg=1)
        p.box((s * 0.80, 0.26, -0.44), (0.08, 0.92, 0.08), "wood", 0.014, seg=1)
        p.rod((s * 0.80, 0.18, -0.46), (s * 0.80, 0.30, 0.42), 0.030, "od_plank", 7, 0.0)
    p.box((0, 0.24, 0.40), (1.70, 0.08, 0.07), "od_plank", 0.012, seg=1)
    # Generator
    with p.placed(move((2.05, 0, 0.45), yaw=-0.35)) as q:
        for s in (-1, 1):
            q.tube(spline([(-0.42, 0.04, s * 0.26), (-0.42, 0.50, s * 0.26), (-0.36, 0.60, s * 0.26), (0.36, 0.60, s * 0.26), (0.42, 0.50, s * 0.26), (0.42, 0.04, s * 0.26), (-0.42, 0.04, s * 0.26)], 2), 0.024, "ink", 7)
        q.box((0.16, 0.24, 0), (0.42, 0.34, 0.40), "engine", 0.05)
        q.cyl((-0.20, 0.22, 0), 0.165, 0.30, "steel", "x", seg=18, r=0.02)
        q.box((0, 0.49, 0), (0.66, 0.17, 0.42), "od_red", 0.055)
        q.cyl((0.14, 0.585, 0.06), 0.045, 0.03, "ink", "y", seg=12, r=0.006)
        q.tube(spline([(0.34, 0.30, 0.14), (0.50, 0.32, 0.14), (0.54, 0.46, 0.14), (0.54, 0.80, 0.14)], 3), 0.036, "od_rust", 8)
        q.box((-0.20, 0.22, -0.200), (0.17, 0.14, 0.02), "ink", 0.006, seg=1)
        q.box((-0.20, 0.24, -0.213), (0.05, 0.05, 0.012), "led", 0.0)
    cable = [(1.86, 0.20, 0.22), (1.62, 0.02, 0.05), (1.45, 0.022, -0.35), (1.18, 0.022, -0.55), (0.98, 0.022, -0.15), (0.90, 0.05, 0.22), (0.78, 0.60, 0.40), (0.50, 0.92, 0.22)]
    p.tube(spline(cable, 5), 0.022, "od_red", 6)
    # Schild
    p.box((-1.62, 0.52, -0.30), (0.075, 1.60, 0.06), "wood", 0.012, seg=1)
    p.box((-1.62, 1.12, -0.345), (1.02, 0.60, 0.030), "white", 0.014, seg=1)
    p.box((-1.62, 0.865, -0.3625), (1.00, 0.085, 0.004), "od_moss", 0.0)
    p.build()


def cow_bones():
    """Rinderskelett, halb im Sand: Schädel mit Hörnern, Wirbel, Rippen."""
    p = Model("cow_bones")
    # Schädel
    with p.placed(move((0.05, 0.10, -1.42), yaw=0.30, pitch=0.22, roll=0.10)) as q:
        limb(q, [(0, 0.17, 0.16), (0, 0.17, 0.0), (0, 0.12, -0.22), (0, 0.085, -0.42)], [(0.135, 0.115), (0.165, 0.125), (0.098, 0.085), (0.090, 0.052)], "od_bone", 12, 3)
        for s in (-1, 1):
            egg(q, (s * 0.118, 0.205, -0.055), (0.050, 0.052, 0.058), "od_scorch", 9, 6)
            egg(q, (s * 0.040, 0.105, -0.455), (0.026, 0.028, 0.030), "od_scorch", 7, 5)
            limb(q, [(s * 0.13, 0.24, 0.10), (s * 0.33, 0.27, 0.10), (s * 0.49, 0.38, 0.04), (s * 0.53, 0.54, -0.04)], [0.048, 0.044, 0.030, 0.008], "od_plank", 9, 3)
        for k in range(5):
            q.box((-0.05 + k * 0.025, 0.030, -0.46), (0.018, 0.035, 0.025), "white", 0.004, seg=1)
    spine = [(0.0, 0.16, -1.02), (0.02, 0.42, -0.62), (0.0, 0.60, -0.05), (-0.03, 0.56, 0.55), (-0.05, 0.36, 1.05), (-0.04, 0.10, 1.45)]
    path = spline(spine, 3)
    for k in range(len(path)):                                                 # Wirbel mit Dornfortsatz
        c = path[k]
        d = (path[min(k + 1, len(path) - 1)] - path[max(k - 1, 0)]).normalized()
        with p.placed(Matrix.Translation(c) @ Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()) as q:
            q.box((0, 0, 0), (0.105, 0.095, 0.085), "od_bone", 0.022, seg=1)
            q.box((0, 0.085, 0.01), (0.026, 0.12, 0.050), "od_bone", 0.0)
    for k in range(6):                                                         # Rippen
        t = k / 5
        c = path[4 + int(round(t * 6))]
        big = 0.46 + 0.16 * math.sin(math.pi * (0.15 + 0.75 * t))
        for s in (-1, 1):
            cutoff = 0.62 if (k == 4 and s > 0) else 1.0                        # eine ist gebrochen
            pts = []
            for m in range(6):
                a = 0.25 + m / 5 * 2.35 * cutoff
                pts.append((c.x + s * math.sin(a) * big, c.y + big * 0.62 * (math.cos(a) - 0.95) - 0.02, c.z + 0.09 * m / 5 + 0.03 * math.sin(k * 2.0)))
            limb(p, pts, [(0.030, 0.034), (0.028, 0.040), (0.026, 0.042), (0.024, 0.040), (0.022, 0.034), (0.014, 0.020)], "od_bone", 5, 1, cap=0)
    limb(p, [(-0.30, 0.02, 1.15), (-0.10, 0.26, 1.02), (0.16, 0.24, 1.05), (0.30, -0.02, 1.22)], [(0.05, 0.10), (0.06, 0.12), (0.06, 0.12), (0.05, 0.10)], "od_bone", 8, 2)
    limb(p, [(0.62, 0.05, -0.55), (0.80, 0.06, 0.0)], [0.045, 0.045], "od_bone", 8, 1)
    for z, x in ((-0.57, 0.612), (0.02, 0.807)):
        for s in (-1, 1):
            egg(p, (x + s * 0.035, 0.055, z), (0.055, 0.050, 0.050), "od_bone", 7, 5)
    p.build(60)


def old_post():
    """Verwitterter Weidepfosten mit Drahtresten: Sitzplatz des Geiers."""
    p = Model("old_post")
    limb(p, [(0, -0.35, 0), (0.02, 0.40, 0.01), (0.05, 1.12, 0.0), (0.055, 1.50, 0.0)], [0.105, 0.095, 0.085, 0.080], "od_plank", 9, 2, cap=0, wobble=0.05, seed=5)
    for y in (0.62, 1.08):
        p.torus((0.035, y, 0), 0.096, 0.010, "steel", "y", 12, 4)
    p.tube(spline([(0.13, 1.08, 0), (0.42, 0.90, 0.10), (0.62, 0.52, 0.06), (0.78, 0.16, 0.18), (0.92, 0.04, 0.12)], 3), 0.008, "steel", 4)
    p.build()


def vulture():
    """Geier: hängende Schultern, Halskrause, kahler Kopf (eigener Knoten, dreht sich). Steht auf y = 0."""
    p = Model("vulture")
    limb(p, [(0, 0.06, 0.20), (0, 0.20, 0.10), (0, 0.42, 0.02), (0, 0.60, -0.03)], [(0.085, 0.060), (0.155, 0.140), (0.185, 0.165), (0.120, 0.110)], "od_feather", 14, 3)
    for s in (-1, 1):                                                          # Flügel wie ein Umhang
        limb(p, [(s * 0.105, 0.64, -0.01), (s * 0.205, 0.46, 0.0), (s * 0.185, 0.22, 0.10), (s * 0.095, -0.06, 0.27)], [(0.085, 0.080), (0.075, 0.150), (0.055, 0.130), (0.018, 0.040)], "od_feather", 10, 3, ref=X)
        limb(p, [(s * 0.055, 0.12, -0.02), (s * 0.055, 0.0, -0.04)], [0.040, 0.022], "od_bone", 7, 1)
        for d in (-1, 0, 1):
            limb(p, [(s * 0.055, 0.012, -0.04), (s * 0.055 + d * 0.035, 0.008, -0.115)], [0.016, 0.009], "steel", 5, 1, cap=1)
    limb(p, [(0, 0.04, 0.24), (0, -0.10, 0.32)], [(0.085, 0.022), (0.075, 0.014)], "ink", 8, 1)
    for k in range(11):                                                        # Halskrause
        a = k * math.tau / 11
        egg(p, (math.cos(a) * 0.105, 0.665 + 0.012 * math.sin(k * 2), -0.05 + math.sin(a) * 0.095), (0.050, 0.040, 0.050), "white", 7, 5)
    p.build(70)
    h = Model("vulture_head", origin=(0, 0.66, -0.05), parent="vulture")
    limb(h, [(0, 0.66, -0.05), (0, 0.76, -0.14), (0, 0.83, -0.20)], [0.058, 0.044, 0.048], "spring", 9, 3)
    egg(h, (0, 0.850, -0.225), (0.066, 0.062, 0.080), "spring", 11, 8)
    limb(h, [(0, 0.848, -0.285), (0, 0.838, -0.355), (0, 0.785, -0.385)], [(0.032, 0.034), (0.025, 0.026), (0.006, 0.008)], "od_bone", 8, 3)
    for s in (-1, 1):
        egg(h, (s * 0.052, 0.868, -0.265), (0.015, 0.018, 0.018), "white", 7, 5)
        egg(h, (s * 0.0625, 0.868, -0.272), (0.007, 0.010, 0.010), "ink", 6, 4)
        h.box((s * 0.052, 0.890, -0.265), (0.030, 0.010, 0.046), "spring", 0.004, rot=(0.25, 0, -s * 0.25), seg=1)     # schwere Lider
    h.build(70)


def stargazer():
    """Hobby-Fernrohr auf Holzstativ mit Hocker und Sternkarte."""
    p = Model("stargazer")
    top = Vector((0, 1.22, 0))
    for k in range(3):
        a = k * math.tau / 3 + math.pi / 6
        foot = Vector((math.cos(a) * 0.55, -0.10, math.sin(a) * 0.55))
        p.rod(foot, top, 0.026, "wood", 7, 0.0)
        p.rod(foot.lerp(top, 0.45), Vector((0, 0.62, 0)), 0.012, "steel", 5, 0.0)
    lathe_y(p, [(1.16, 0.0), (1.16, 0.075), (1.24, 0.075), (1.30, 0.045), (1.36, 0.045), (1.36, 0.0)], "ink", (0, 0, 0), 14)
    with p.placed(move((0, 1.42, 0), pitch=0.48)) as q:                        # Rohr zeigt nach vorn oben
        q.turned([(-0.78, 0.0), (-0.78, 0.070), (-0.80, 0.082), (-0.80, 0.094), (-0.62, 0.094), (-0.60, 0.080), (-0.10, 0.078), (-0.08, 0.086), (0.0, 0.086), (0.02, 0.066),
                  (0.38, 0.062), (0.40, 0.050), (0.56, 0.048), (0.58, 0.056), (0.64, 0.056), (0.64, 0.0)], "tint", (0, 0, 0), "z", 18)
        q.turned([(-0.785, 0.0), (-0.785, 0.068)], "od_solar", (0, 0, 0), "z", 16)
        for z in (-0.70, -0.04, 0.48):
            q.turned([(z - 0.030, 0.070), (z - 0.030, 0.099 - 0.030 * (z > 0.3)), (z + 0.030, 0.099 - 0.030 * (z > 0.3)), (z + 0.030, 0.040)], "od_gold", (0, 0, 0), "z", 18)
        q.rod((0.0, 0.125, -0.22), (0.0, 0.125, 0.12), 0.020, "ink", 9, 0.004)  # Sucher
        q.box((0, 0.095, -0.05), (0.02, 0.05, 0.05), "ink", 0.004, seg=1)
    p.cyl((0.12, 0.47, 0.95), 0.185, 0.06, "od_red", "y", seg=16, r=0.018)     # Hocker
    for k in range(3):
        a = k * math.tau / 3
        p.rod((0.12 + math.cos(a) * 0.12, 0.45, 0.95 + math.sin(a) * 0.12), (0.12 + math.cos(a) * 0.21, -0.06, 0.95 + math.sin(a) * 0.21), 0.017, "wood", 6, 0.0)
    p.box((-0.62, 0.025, 0.62), (0.50, 0.016, 0.38), "od_solar", 0.003, rot=(0, 0.4, 0), seg=1)
    for x, z in ((-0.72, 0.58), (-0.60, 0.72), (-0.52, 0.55), (-0.66, 0.66), (-0.48, 0.66)):
        p.box((x, 0.035, z), (0.020, 0.003, 0.020), "white", 0.0, rot=(0, 0.78, 0))
    p.build()


# --- Himmel -----------------------------------------------------------------------------------

def balloon():
    """Heißluftballon mit Werbung eines Mitbewerbers, 19 m hoch. Ursprung am Korbboden."""
    p = Model("balloon")
    gores = 14
    prof = [(3.35, 0.95), (4.10, 1.55), (5.40, 2.85), (7.00, 4.45), (8.80, 5.75), (10.80, 6.45), (12.80, 6.35), (14.60, 5.45), (16.20, 3.85), (17.30, 2.00), (17.75, 0.0)]
    fine = spline([Vector((y, r, 0)) for y, r in prof], 2)
    steps = 3

    def at(a, y, out=0.0):
        """Punkt auf der Hülle; der Stoff wölbt sich zwischen den Nähten."""
        for u, v in zip(fine, fine[1:]):
            if y <= v.x or v is fine[-1]:
                t = min(max((y - u.x) / max(v.x - u.x, 1e-6), 0.0), 1.0)
                r = u.y + (v.y - u.y) * t
                break
        s = (a * gores / math.tau) % 1.0
        r *= 1.0 + 0.030 * math.sin(math.pi * s)
        return Vector((math.sin(a) * (r + out), y, -math.cos(a) * (r + out)))

    bm = bmesh.new()
    count = gores * steps
    rows = [[bm.verts.new(at(k * math.tau / count, q.x)) for k in range(count)] for q in fine[:-1]]
    tip = bm.verts.new((0, fine[-1].x, 0))
    names = {n: lib.MATS.index(n) for n in ("tint", "white", "ink")}
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        mid = (fine[i].x + fine[i + 1].x) / 2
        for k in range(count):
            band = 8.9 < mid < 12.9                                            # ruhiges Band für die Schrift
            f = bm.faces.new((a[k], a[(k + 1) % count], b[(k + 1) % count], b[k]))
            f.material_index = names["white" if band else ("tint" if (k // steps) % 2 else "ink")]
    for k in range(count):
        bm.faces.new((rows[-1][k], rows[-1][(k + 1) % count], tip)).material_index = names["tint" if (k // steps) % 2 else "ink"]
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.dot(f.calc_center_median() - Vector((0, 10, 0))) for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    p.merge(bm)
    # Schrift zweimal um den Bauch
    for turn in (0.0, math.pi):
        t = bend(text_mesh("ClosedAI", 1.62, 2), lambda v: v, cuts=3)
        for v in t.verts:
            v.co = at(v.co.x / 6.5 * -1.0 + turn, 10.9 + v.co.y, 0.05)
        t.normal_update()
        if sum(f.normal.dot(f.calc_center_median() - Vector((0, 10.9, 0))) for f in t.faces) < 0:
            bmesh.ops.reverse_faces(t, faces=t.faces)
        p.merge(t, "ink")
    # Schürze, Seile, Brenner, Korb
    lathe_y(p, [(2.55, 0.86), (2.55, 0.83), (3.38, 0.93), (3.38, 0.96)], "tint", (0, 0, 0), 20)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.rod((sx * 0.62, 1.15, sz * 0.62), (sx * 0.60, 2.60, sz * 0.60), 0.022, "ink", 5, 0.0)
    p.box((0, 1.98, 0), (0.30, 0.16, 0.30), "steel", 0.04, seg=1)
    for s in (-1, 1):
        p.rod((s * 0.62, 1.86, s * 0.62), (0, 1.92, 0), 0.020, "steel", 5, 0.0)
        p.rod((s * 0.62, 1.86, -s * 0.62), (0, 1.92, 0), 0.020, "steel", 5, 0.0)
        p.turned([(2.05, 0.0), (2.05, 0.055), (2.18, 0.075), (2.18, 0.0)], "ink", (s * 0.08, 0, 0), "y", 10)
    box = [[(math.copysign(1, math.cos(a)) * abs(math.cos(a)) ** 0.35 * s, y, math.copysign(1, math.sin(a)) * abs(math.sin(a)) ** 0.35 * s) for a in [k * math.tau / 24 for k in range(24)]]
           for y, s in ((0.0, 0.60), (0.04, 0.64), (1.10, 0.70), (1.10, 0.62), (0.98, 0.60))]
    p.loft(box, "wood")
    for y in (0.28, 0.55, 0.82):
        s = 0.655 + 0.055 * y
        p.tube([(math.copysign(1, math.cos(a)) * abs(math.cos(a)) ** 0.35 * s, y, math.copysign(1, math.sin(a)) * abs(math.sin(a)) ** 0.35 * s) for a in [k * math.tau / 24 for k in range(25)]], 0.022, "bark", 4)
    p.tube([(math.copysign(1, math.cos(a)) * abs(math.cos(a)) ** 0.35 * 0.67, 1.12, math.copysign(1, math.sin(a)) * abs(math.sin(a)) ** 0.35 * 0.67) for a in [k * math.tau / 24 for k in range(25)]], 0.055, "od_scorch", 6)
    for a in (0.7, 2.3, 3.9, 5.4):                                             # Sandsäcke
        egg(p, (math.cos(a) * 0.80, 0.72, math.sin(a) * 0.80), (0.12, 0.19, 0.12), "od_bone", 8, 6)
    # Zwei Fahrgäste
    for x, mat, z in ((-0.24, "spring", -0.12), (0.26, "od_blue", 0.10)):
        egg(p, (x, 1.18, z), (0.21, 0.36, 0.21), mat, 12, 8)
        for s in (-1, 1):
            egg(p, (x + s * 0.075, 1.34, z - 0.180), (0.040, 0.052, 0.022), "white", 7, 5)
            egg(p, (x + s * 0.075, 1.34, z - 0.198), (0.018, 0.026, 0.012), "ink", 6, 4)
    p.build(60)
    q = Model("balloon_flame", origin=(0, 2.15, 0), parent="balloon")
    for s in (-1, 1):
        limb(q, [(s * 0.08, 2.16, 0), (s * 0.08, 2.38, 0), (s * 0.05, 2.80, 0)], [0.055, 0.085, 0.012], "od_ember" if s > 0 else "od_flame", 7, 2, cap=1)
    q.build()


def banner():
    """Werbebanner unter dem Ballonkorb, 7 × 1,5 m; Schrift kommt im Spiel dazu. Ursprung oben in der Mitte."""
    p = Model("banner")
    p.rod((-3.6, 0, 0), (3.6, 0, 0), 0.055, "wood", 8, 0.0)
    rows = [[(-3.5 + 7.0 * i / 14, -0.02 - 1.5 * j / 3, 0.06 * math.sin(i * 0.9 + j * 0.5) * (j / 3)) for j in range(4)] for i in range(15)]
    sheet(p, rows, 0.02, "white", mats=lambda i, j: "white")
    p.box((0, -1.54, 0.0), (7.04, 0.07, 0.07), "tint", 0.0)
    for s in (-1, 1):
        p.rod((s * 3.4, 0, 0), (s * 0.5, 1.7, 0), 0.020, "ink", 4, 0.0)
    p.build()


def build():
    caravan()
    sunk_rack()
    sand_drift()
    crater()
    ufo()
    cordon()
    dish()
    solar_test()
    lean(0.85, cow_bones)
    old_post()
    lean(0.8, vulture)
    stargazer()
    balloon()
    banner()
