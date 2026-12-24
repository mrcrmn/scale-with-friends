"""Abziehbilder rund um die wartenden Robotaxis (assets/decals/taxi_*.svg): Bannkreis aus Kreide und eine Pfütze Wischwasser.

    python3 tools/build_taxi_decals.py

Feste Startwerte, ein neuer Lauf ergibt dieselben Dateien. Danach einmal --import. Gesetzt werden sie in
world/gigs/taxi_stage.gd.
"""

import math
import os
import random

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "decals")
CHALK, PINK, MINT = "#f6f2e8", "#f3a9bf", "#a8e3cb"


def save(name, body, w, h):
    with open(os.path.join(OUT, "taxi_%s.svg" % name), "w") as f:
        f.write('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>\n' % (w, h, w, h, "".join(body)))


def chalk(rng, pts, color=CHALK, w=6.0, o=0.9):
    """Kreidestrich: zwei zittrige Linien übereinander, mit Lücken"""
    out = []
    for k in range(2):
        d = "M" + "L".join("%.1f %.1f" % (x + rng.uniform(-1.3, 1.3), y + rng.uniform(-1.3, 1.3)) for x, y in pts)
        dash = ' stroke-dasharray="%d %d %d %d"' % (rng.randint(26, 60), rng.randint(2, 5), rng.randint(12, 30), rng.randint(1, 4)) if k else ""
        out.append('<path d="%s" fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round" opacity="%.2f"%s/>' % (d, color, w * (1.0 if k else 0.62), o * (0.55 if k else 0.8), dash))
    return out


def oval(cx, cy, rx, ry, a0=0.0, a1=math.tau, n=72):
    return [(cx + rx * math.cos(a0 + (a1 - a0) * k / n), cy + ry * math.sin(a0 + (a1 - a0) * k / n)) for k in range(n + 1)]


def circle():
    """Bannkreis ums Auto, Oberkante vorn. Zwischen den Ringen stehen Verkehrszeichen als Runen."""
    rng = random.Random(7)
    w, h = 640, 1024
    cx, cy = w / 2, h / 2
    body = chalk(rng, oval(cx, cy, 304, 496, 0.1, 0.1 + math.tau), w=8)
    body += chalk(rng, oval(cx, cy, 250, 442, 2.0, 2.0 + math.tau), w=6)
    for k in range(12):
        a = math.tau * (k + 0.5) / 12
        x, y = cx + 277 * math.cos(a), cy + 469 * math.sin(a)
        c, s = math.cos(a + math.pi / 2), math.sin(a + math.pi / 2)
        at = lambda pts: [(x + u * c - v * s, y + u * s + v * c) for u, v in pts]
        color = (CHALK, PINK, MINT)[k % 3]
        rune = k % 6
        if rune == 0:                                       # Stoppschild
            body += chalk(rng, at([(15 * math.cos(math.pi / 8 + math.pi / 4 * i), 15 * math.sin(math.pi / 8 + math.pi / 4 * i)) for i in range(9)]), color, 4.5)
            body += chalk(rng, at([(-8, 0), (8, 0)]), color, 4.5)
        elif rune == 1:                                     # Vorfahrt achten
            body += chalk(rng, at([(-15, -11), (15, -11), (0, 14), (-15, -11)]), color, 4.5)
        elif rune == 2:                                     # Einbahnstraße im Kreis
            body += chalk(rng, at(oval(0, 0, 12, 12, 0.5, 5.6, 18)), color, 4.5)
            body += chalk(rng, at([(4, -12), (12, -7), (15, -16)]), color, 4.5)
        elif rune == 3:                                     # Ampel
            for v in (-11, 0, 11):
                body += chalk(rng, at(oval(0, v, 4, 4, 0, math.tau, 10)), color, 4)
        elif rune == 4:                                     # Pylon
            body += chalk(rng, at([(-14, 12), (14, 12)]), color, 4.5)
            body += chalk(rng, at([(-8, 12), (0, -14), (8, 12)]), color, 4.5)
        else:                                               # Auge der Kamera
            body += chalk(rng, at([(-16, 0), (-7, -8), (7, -8), (16, 0), (7, 8), (-7, 8), (-16, 0)]), color, 4.5)
            body += chalk(rng, at(oval(0, 0, 3, 3, 0, math.tau, 8)), color, 4.5)
    # Stern vorn und hinten, damit es auch wirkt
    for v in (-1, 1):
        star = [(cx + 34 * math.cos(-math.pi / 2 + math.tau * 2 * i / 5), cy + v * 380 + 34 * math.sin(-math.pi / 2 + math.tau * 2 * i / 5)) for i in range(6)]
        body += chalk(rng, star, PINK if v < 0 else MINT, 5)
    save("circle", body, w, h)


def tears():
    """Wischwasser unter der Nase: Es hat ein bisschen geweint."""
    rng = random.Random(3)
    body = []
    def puddle(x, y, rx, ry, n=16, wild=0.16):
        pts = [(x + rx * (1 + rng.uniform(-wild, wild)) * math.cos(math.tau * k / n), y + ry * (1 + rng.uniform(-wild, wild)) * math.sin(math.tau * k / n)) for k in range(n)]
        mid = [((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) for a, b in zip(pts, pts[1:] + pts[:1])]
        return "M%.1f %.1f" % mid[-1] + "".join("Q%.1f %.1f %.1f %.1f" % (*p, *m) for p, m in zip(pts, mid)) + "Z"
    for x, y, rx, ry in ((92, 122, 62, 42), (176, 134, 52, 46), (132, 176, 44, 30)):
        d = puddle(x, y, rx, ry)
        body.append('<path d="%s" fill="#3d6f93" opacity="0.42"/>' % d)
        body.append('<path d="%s" fill="#9fd4f2" opacity="0.40" transform="translate(%.1f %.1f) scale(0.8)"/>' % (d, x * 0.2, y * 0.2 - 2))
    for x, y, r in ((40, 60, 7), (70, 44, 5), (190, 58, 8), (222, 84, 5), (214, 196, 6), (60, 192, 5)):
        body.append('<circle cx="%d" cy="%d" r="%d" fill="#6fb3da" opacity="0.6"/>' % (x, y, r))
    for x, y in ((78, 106), (166, 116)):
        body.append('<path d="M%d %dq14 -12 32 -8" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" opacity="0.7"/>' % (x, y))
    save("tears", body, 256, 256)


circle()
tears()
