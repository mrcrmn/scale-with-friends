"""„Beehive Pod 32“: Einstieg in die KI-Racks. Bienenkorb mit 32 Wabenzellen und Glasfaser wie in einem TPU-Pod."""

import math
import random

from mathutils import Matrix, Vector

import swf_lib as lib
from airack_parts import (BACK, LIFT, Model, circle, coupling, display, duct, guard, hexagon, inset, move, rect, rotor, rounded,
                          type_plate)

ID = "airack_hive"
PITCH, R = 0.165, 0.165 / math.sqrt(3)
ROWS = ["CPGC", "PCC", "GCFP", "CPC", "PCCG", "CFP", "CGCP", "PCC", "CWPF"]       # oben beginnend: 32 Zellen
Y0 = 0.985                                                                       # Mitte der Wabe
FRONT = 0.500                                                                    # Vorderseite des Gehäuses
W, CORNER = 0.800, 0.056                                                         # die Wabe braucht vorn 0,686 ebene Breite
CREST = FRONT + 0.016                                                            # Grat der Wabenwände
FIBERS = ("ai_fiber_a", "ai_fiber_b", "ai_fiber_c", "ai_fiber_d", "ai_fiber_e")
DISPLAY = [0.205, 1.795, FRONT + 0.016, 0.0, 0.0, 0.215, 0.120]
PLATE = [0.0, 0.205, FRONT + 0.005, 0.0, 0.0, 0.200, 0.095]


def cells():
    """[(Art, x, y)] aller Zellen."""
    out = []
    for i, row in enumerate(ROWS):
        y = Y0 + (4 - i) * 1.5 * R
        out += [(kind, (k - (len(row) - 1) / 2) * PITCH, y) for k, kind in enumerate(row)]
    return out


def outline():
    """Umriss der ganzen Wabe, gegen den Uhrzeiger ab unten rechts."""
    half = PITCH / 2
    right = []
    for i in range(9):
        y, x = Y0 + (i - 4) * 1.5 * R, (2 if i % 2 == 0 else 1.5) * PITCH
        right += [(x, y - R / 2), (x, y + R / 2)]
    top = Y0 + 6 * R
    crown = [(1.5 * PITCH - k * half, top + (R if k % 2 == 0 else R / 2)) for k in range(7)]
    bottom = [(-x, 2 * Y0 - y) for x, y in crown]
    return right + crown + [(-x, y) for x, y in reversed(right)] + bottom


def body(p):
    p.shell(0.70, 0.90, 0.028, 0.10, 0.08, "ink", 0.0, 0.0)
    for x in (-0.29, 0.29):
        for z in (-0.39, 0.39):
            p.cyl((x, 0.016, z), 0.042, 0.032, "ink", seg=14, r=0.006)
    p.shell(0.82, 1.02, 0.055, 0.125, 0.065, "ai_drip", 0.02, 0.02)               # Honigsockel
    p.case(rounded([(-W / 2, 0.118), (W / 2, 0.118), (W / 2, 1.945), (-W / 2, 1.945)], CORNER + 0.016, 5), "ai_enamel", -FRONT, FRONT, CORNER, CORNER,
           rounded(inset(outline(), -0.013), 0.018, 2), 0.36, "ai_drip")


def chip(q, seed):
    """Beschleuniger: Platine, Rahmen, Kühler mit Honigtropfen-Logo."""
    q.tile(inset(hexagon(0, 0, 0.074), 0.003), "pcb", -0.005, 0.004, 0.0015)
    q.tile(rect(0, 0, 0.072, 0.072), "ai_black", 0.004, 0.014, 0.002, r=0.008, seg=1)
    q.tile(rect(0, 0, 0.056, 0.056), "ai_copper" if seed % 3 else "steel", 0.014, 0.025, 0.004, 2, r=0.007, seg=1)
    q.tile(hexagon(0, 0, 0.016), "ai_black", 0.025, 0.029, 0.001)
    for a in (math.pi / 2, -math.pi / 2):
        q.box((0, 0.053 * math.sin(a), 0.008), (0.034, 0.010, 0.008), "ai_honey", 0.0)


def port(q):
    """Glasfaser-Anschluss mit vier Buchsen."""
    q.tile(inset(hexagon(0, 0, 0.074), 0.003), "ink", -0.005, 0.010, 0.002)
    q.tile(rect(0, 0, 0.066, 0.066), "steel", 0.010, 0.018, 0.003, r=0.012, seg=1)
    for x, y in ((-0.016, 0.016), (0.016, 0.016), (-0.016, -0.016), (0.016, -0.016)):
        q.tile(rect(x, y, 0.022, 0.022), "ai_black", 0.018, 0.028, 0.002)


def comb(p):
    """Wabenwände: Sechseckrahmen Kante an Kante mit rundem Grat, dahinter ein gemeinsamer Boden."""
    p.hoop([[(*v, 0.4005) for v in inset(outline(), -0.022)]], "ai_drip", cap1=True)
    for _kind, x, y in cells():
        big, small = rounded(hexagon(x, y, R - 0.0002), 0.0015, 1), rounded(hexagon(x, y, 0.0815), 0.010, 1)
        mid = [tuple((a + b) / 2 for a, b in zip(u, v)) for u, v in zip(big, small)]
        p.hoop([[(*v, 0.440) for v in big], [(*v, CREST - 0.006) for v in big], [(*v, CREST) for v in mid],
                [(*v, CREST - 0.007) for v in small], [(*v, 0.401) for v in small]], "ai_honey")


def fibers(p, rng):
    """Bunte Bögen von Buchse zu Buchse, je Bündel vier Fasern nebeneinander."""
    ports = [(x, y) for kind, x, y in cells() if kind == "P"]
    links = [(0, 1, 3), (0, 3, 3), (2, 5, 3), (3, 4, 3), (4, 7, 2), (4, 6, 3), (6, 8, 3), (2, 6, 2), (7, 8, 3)]
    slots = [(x + d, y) for d in (-0.0056, 0.0056) for x, y in ((-0.016, 0.016), (0.016, 0.016), (-0.016, -0.016), (0.016, -0.016))]
    use = [0] * len(ports)                                                         # jede Faser hat ihren eigenen Platz in der Buchse
    for n, (a, b, count) in enumerate(links):
        if a >= len(ports) or b >= len(ports):
            continue
        for k in range(count):
            pa, pb = (Vector((ports[i][0] + slots[use[i] % 8][0], ports[i][1] + slots[use[i] % 8][1], CREST + 0.004)) for i in (a, b))
            use[a] += 1
            use[b] += 1
            far = min(1.0, (pa - pb).length / 0.34)                                # kurze Wege hängen kaum durch
            sag = far * (0.030 + 0.15 * (pa - pb).length * rng.uniform(0.7, 1.3) + 0.014 * k)
            out = 0.030 + far * (0.022 + 0.011 * (n % 4)) + 0.012 * k
            path = [Vector((pa.x, pa.y, 0.426))]                                   # gerade aus der Zelle heraus, erst davor durchhängen
            for i in range(11):
                t = i / 10
                t -= 0.6 * math.sin(math.tau * t) / math.tau
                rise = 3 * t * (1 - t)
                path.append(pa.lerp(pb, t * t * (3 - 2 * t)) + Vector((0.012 * (k - 1) * rise, -sag * 16 * (t * (1 - t)) ** 2, out * min(1.0, rise * 1.5))))
            path.append(Vector((pb.x, pb.y, 0.426)))
            p.tube(path, 0.0042, FIBERS[(n * 2 + k) % 5], seg=5)


def drips(p):
    """Honig läuft vom Dach: eine Schürze rund um die Oberkante mit unterschiedlich langen, runden Nasen."""
    y1 = 1.945
    pts = rounded(rect(0, 0, W, 2 * FRONT), CORNER, 8)
    pts = pts + pts[:1]
    run = [0.0]
    for a, b in zip(pts, pts[1:]):
        run.append(run[-1] + math.dist(a, b))

    def at(s):
        s %= run[-1]
        k = max(i for i in range(len(run) - 1) if run[i] <= s + 1e-9)
        t = (s - run[k]) / max(1e-9, run[k + 1] - run[k])
        return pts[k][0] + (pts[k + 1][0] - pts[k][0]) * t, pts[k][1] + (pts[k + 1][1] - pts[k][1]) * t

    # Nase: (Lage zur Mitte in Halbbreiten, Länge) - oben ausgerundet, unten halbrund
    shape = ((-1.45, 0.0), (-1.08, 0.10), (-0.90, 0.45), (-0.70, 0.78), (-0.38, 0.95), (0.0, 1.0), (0.38, 0.95), (0.70, 0.78), (0.90, 0.45), (1.08, 0.10))
    rng = random.Random(5)
    lengths = (0.030, 0.090, 0.048, 0.140, 0.036, 0.070)
    even, hem, s, i = [], [], 0.0, 0
    count = 22
    for i in range(count):
        mid = run[-1] * (i + 0.5 + rng.uniform(-0.12, 0.12)) / count
        half, drop = rng.uniform(0.034, 0.046), lengths[(i * 5 + i // 6) % 6] * rng.uniform(0.85, 1.1)
        x, z = at(mid)
        if z > 0.42 and abs(x) < 0.36:                                             # über Schrift und Bildschirm nur ein schmaler Rand
            drop = min(drop, 0.024)
        for u, f in shape:
            even.append(at(mid + u * half))
            hem.append(y1 - 0.036 - drop * f)
    out = lambda t: inset(even, -t)
    rings = [[(x, h, z) for (x, z), h in zip(out(-0.004), hem)],
             [(x, h + 0.001, z) for (x, z), h in zip(out(0.009), hem)],
             [(x, h + 0.012, z) for (x, z), h in zip(out(0.015), hem)],
             [(x, y1 - 0.016, z) for x, z in out(0.013)], [(x, y1 + 0.006, z) for x, z in out(0.004)],
             [(x, y1 + 0.015, z) for x, z in out(-0.018)], [(x, y1 + 0.017, z) for x, z in out(-0.040)]]
    p.hoop([ring[::-1] for ring in rings], "ai_drip", cap1=True)                  # Umlauf gedreht: Vorderseiten nach außen


def crown(p):
    """Strohkorb: vier Wülste, darauf die Biene."""
    y = 1.950
    for w, d, r in ((0.745, 0.930, 0.20), (0.655, 0.800, 0.23), (0.520, 0.620, 0.23), (0.330, 0.390, 0.16)):
        p.shell(w, d, y, y + 0.100, r, "ai_wax", 0.049, 0.049, seg=6, steps=4)
        y += 0.088
    # Flugloch vorn im untersten Wulst mit Landebrett
    with p.on("+z", (0, 2.010, 0.455)) as q:
        q.turned([(0.0, 0.052), (0.016, 0.052), (0.022, 0.046), (0.022, 0.038), (0.012, 0.034)], "ai_honey", seg=20)
        q.turned([(0.012, 0.035), (0.012, 0.0)], "ink", seg=20)
    return y


def bee(p, at, s=1.0, yaw=0.0):
    """Biene mit Sonnenbrille, schaut nach vorn."""
    xf = Matrix.Translation(Vector(at)) @ Matrix.Rotation(yaw, 4, "Y") @ Matrix.Scale(s, 4)
    with p.placed(xf) as q:
        prof = [(-0.082, 0.0), (-0.078, 0.014), (-0.060, 0.036), (-0.032, 0.050), (0.0, 0.054), (0.030, 0.050), (0.052, 0.040)]
        mats = ("ai_black", "ai_honey", "ai_black", "ai_honey", "ai_black", "ai_honey")
        with q.placed(Matrix.Translation((0, 0.054, -0.01)) @ Matrix.Rotation(0.18, 4, "X")) as b:
            for i, mat in enumerate(mats):
                bm_prof = prof[i:i + 2]
                rings = []
                for z, r in bm_prof:
                    rings.append([(max(r, 0.0005) * math.cos(math.tau * k / 16), max(r, 0.0005) * math.sin(math.tau * k / 16), z) for k in range(16)])
                b.hoop(rings, mat, cap1=i == len(mats) - 1)
        q.merge(lib.ball(0.044), "ai_honey", Matrix.Translation((0, 0.072, 0.060)))
        for x in (-0.019, 0.019):                                                  # Sonnenbrille und Fühler
            q.cyl((x, 0.078, 0.101), 0.0165, 0.010, "ai_black", "z", seg=14, r=0.003)
            q.tube([(x * 0.7, 0.110, 0.066), (x * 1.1, 0.136, 0.074), (x * 1.7, 0.148, 0.092)], 0.0032, "ink", seg=5)
            q.merge(lib.ball(0.0075), "ink", Matrix.Translation((x * 1.75, 0.149, 0.094)))
        q.box((0, 0.081, 0.103), (0.020, 0.005, 0.006), "ai_black", 0.0)
        for s2 in (-1, 1):                                                         # Flügel
            wing = [(0.0, 0.0), (0.030, 0.030), (0.036, 0.075), (0.010, 0.098), (-0.018, 0.074), (-0.016, 0.028)]
            m = Matrix.Translation((s2 * 0.014, 0.104, 0.004)) @ Matrix.Rotation(-s2 * 0.85, 4, "Z") @ Matrix.Rotation(-0.75, 4, "X")
            with q.placed(m) as w:
                w.plate(wing, "white", -0.002, 0.002, r=0.016, seg=3)


def rear(p):
    with p.on("-z", (0, 0, -FRONT)) as q:
        for y in (1.545, 1.085):
            with q.placed(move(0, y)) as f:
                f.tile(rect(0, 0, 0.420, 0.420), "ai_wax", 0.0, 0.010, 0.006, 3, r=0.060, seg=4)
                duct(f, 0.170, "ai_honey", "ink", 0.014, 0.0, z=0.010)
                with f.placed(move(0, 0, 0.030)) as g:
                    guard(g, 0.178, "steel", 3, 8, 0.016, 0.0030)
        # Lüftungswaben unter den Lüftern
        for row in range(3):
            for k in range(7 - row % 2):
                q.tile(hexagon((k - (6 - row % 2) / 2) * 0.062, 0.780 - row * 0.0537, 0.0270), "ink", 0.0, 0.004, 0.0)
        q.tile(rect(0, 0.420, 0.560, 0.290), "ai_wax", 0.0, 0.008, 0.004, 2, r=0.026)
        for x, mat in ((-0.205, "ai_fiber_d"), (-0.105, "ai_fiber_c")):
            coupling(q, x, 0.470, 0.027, mat, 0.008)
        q.label("IN", 0.032, "ink", move(-0.205, 0.402), 0.008)
        q.label("OUT", 0.032, "ink", move(-0.105, 0.402), 0.008)
        for k in range(4):                                                         # Steckdosen und Netzwerk
            x = 0.010 + k * 0.066
            q.tile(rect(x, 0.490, 0.050, 0.060), "ink", 0.008, 0.016, 0.003, r=0.008, seg=2)
            for dx in (-0.010, 0.010):
                q.box((x + dx, 0.490, 0.018), (0.005, 0.018, 0.005), "steel", 0.0)
            q.tile(rect(x, 0.420, 0.040, 0.030), "ink", 0.008, 0.014, 0.002)
            q.tile(rect(x, 0.420, 0.026, 0.014), FIBERS[k], 0.014, 0.020, 0.002)
        q.label("HONEY INSIDE", 0.044, "ink", move(0, 0.325), 0.008)


def sides(p):
    """Wabenrelief an den Seiten: zieht vom Sockel vorn nach oben hinten."""
    spots = {(-3, -4): "r", (-2, -4): "f", (-3, -3): "f", (-2, -3): "h", (-1, -3): "r", (-1, -2): "f", (-2, -2): "r", (0, -2): "r", (0, -1): "f", (-1, -1): "h",
             (1, -1): "r", (1, 0): "f", (0, 0): "r", (2, 1): "h", (1, 1): "r", (2, 2): "r", (3, 2): "f", (2, 0): "r"}
    r = 0.074
    for name, x, way in (("+x", W / 2, 1), ("-x", -W / 2, -1)):
        with p.on(name, (x, 1.06, 0)) as q:
            for (a, b), kind in spots.items():
                cx, cy = way * a * r * 1.62, (b + (0.5 if a % 2 else 0.0)) * r * 1.86
                poly = circle(cx, cy, r, 6)
                if kind == "h":
                    q.lens(rounded(poly, 0.016, 1), "ai_drip", 0.0, 0.016, 0.45, 2)
                elif kind == "f":
                    q.tile(poly, "ai_wax", 0.0, 0.010, 0.006, 2, r=0.016, seg=1)
                else:
                    q.frame(rounded(poly, 0.016, 1), rounded(inset(poly, 0.017), 0.010, 1), "ai_wax", 0.0, 0.010, 0.004, 1)


def build():
    rng = random.Random(32)
    p = Model(ID)
    body(p)
    p.spent("Gehäuse")
    comb(p)
    p.spent("Wabe")
    glow, leds = Model(ID + "_glow", parent=ID), Model(ID + "_leds", parent=ID)
    fans = []
    for i, (kind, x, y) in enumerate(cells()):
        with p.placed(move(x, y, 0.405)) as q:
            if kind == "C":
                chip(q, i)
            elif kind == "P":
                port(q)
            elif kind == "F":
                q.tile(inset(hexagon(0, 0, 0.0812), 0.0006), "ink", -0.005, 0.0, 0.0)
                fans.append((x, y, 0.452))
                for a in range(3):
                    t = math.tau * a / 3 + math.pi / 6
                    q.rod((0.018 * math.cos(t), 0.018 * math.sin(t), 0.022), (0.070 * math.cos(t), 0.070 * math.sin(t), 0.022), 0.004, "ai_black", 5, 0.0)
                q.turned([(0.0, 0.020), (0.030, 0.020), (0.030, 0.0)], "ai_black", seg=12)
            elif kind == "W":
                q.lens(rounded(hexagon(0, 0, 0.0805), 0.012, 2), "ai_wax", 0.055, 0.092, 0.35)
        if kind == "G":
            glow.lens(rounded(hexagon(x, y, 0.0805), 0.012, 2), "ai_glow_hive", 0.455, 0.500, 0.35)
        if kind == "C":
            for k in range(2):
                leds.tile(rect(x + 0.047 * (1 if k else -1), y, 0.007, 0.030), "ai_led", 0.405, 0.415, 0.0015)
    p.spent("Zellen")
    fibers(p, rng)
    p.spent("Fasern")
    # Kopf: Name links, Bildschirm rechts
    with p.on("+z", (0, 0, FRONT)) as q:
        q.words("BEEHIVE", 0.098, 0.012, "ai_black", move(-0.135, 1.835), bevel=0.0015, res=1)
        q.words("POD 32", 0.072, 0.012, "ai_drip", move(-0.135, 1.752), bevel=0.0015, res=1)
        display(q, DISPLAY[0], DISPLAY[1], DISPLAY[5], DISPLAY[6])
        type_plate(q, *PLATE[:2], *PLATE[5:], "HIVE-32", "32x TPU-ISH / 8.4 kW", base="ai_wax")
        for s in (-1, 1):                                                          # Zuluft neben dem Typenschild
            for k in range(3):
                for row in range(2):
                    q.tile(hexagon(s * (0.155 + 0.062 * k + 0.031 * row), 0.232 - 0.054 * row, 0.027), "ink", 0.0, 0.004, 0.0)
    for x in (-0.028, -0.010, 0.008, 0.026):
        leds.stud(DISPLAY[0] + x, 1.7000, 0.0060, "ai_led", FRONT, 0.007, 8)
    p.spent("Kopf")
    drips(p)
    p.spent("Honig")
    top = crown(p)
    p.spent("Krone")
    bee(p, (0, top + 0.006, 0.02), 1.15, 0.35)
    bee(p, (0.265, 2.036, 0.255), 0.72, 0.6)
    p.spent("Bienen")
    rear(p)
    p.spent("Rückseite")
    sides(p)
    p.spent("Seiten")
    ob = p.build()
    ob["plate"], ob["display"] = PLATE, DISPLAY
    leds.build()
    glow.build()
    for i, at in enumerate(fans):
        rotor("%s_fan_%d" % (ID, i + 1), ID, at, 0.066, 0.020, ("ai_wax", "ai_black"), 7, 16.0, small=True)
    for i, y in enumerate((1.545, 1.085)):
        rotor("%s_fan_%d" % (ID, len(fans) + i + 1), ID, (0, y, -FRONT - 0.026), 0.160, 0.045, ("ai_wax", "ai_black"), 7, 12.0, rot=BACK, cap="ai_honey", depth=0.45)
