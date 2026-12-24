"""Abziehbilder für die Läden (assets/decals/shop_*.svg): Bodenpfeile, Klebeband, Aufkleber, Mehl, Eis, Sägespäne.

    python3 tools/build_store_decals.py

Alles aus festen Startwerten, ein neuer Lauf ergibt dieselben Dateien. Danach einmal --import. Gesetzt werden sie
in tools/blender/store_*.py (store_parts.decal_floor, decal_wall), im Spiel zeichnet sie world/decor/wear.gd.
"""

import math
import os
import random

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "decals")
INK, PAPER, RED, YELLOW, BLUE, GREEN, ORANGE, LILAC = "#2b2a38", "#f4efe4", "#c9523f", "#f2b437", "#5b9fd0", "#58a87e", "#e08f5c", "#a695cc"


def save(name, body, w=256, h=256):
    with open(os.path.join(OUT, "shop_%s.svg" % name), "w") as f:
        f.write('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>\n' % (w, h, w, h, "".join(body)))


def path(d, fill="none", o=1.0, stroke=None, sw=0.0, extra=""):
    line = ' stroke="%s" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round"' % (stroke, sw) if stroke else ""
    return '<path d="%s" fill="%s" opacity="%.2f"%s%s/>' % (d, fill, o, line, extra)


def circle(x, y, r, fill, o=1.0, stroke=None, sw=0.0):
    line = ' stroke="%s" stroke-width="%.1f"' % (stroke, sw) if stroke else ""
    return '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s" opacity="%.2f"%s/>' % (x, y, r, fill, o, line)


def box(x, y, w, h, fill, r=0.0, o=1.0, turn=0.0):
    t = ' transform="rotate(%.1f %.1f %.1f)"' % (turn, x + w / 2, y + h / 2) if turn else ""
    return '<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%.1f" fill="%s" opacity="%.2f"%s/>' % (x, y, w, h, r, fill, o, t)


def blob(rng, x, y, r, n=12, wild=0.25):
    """Geschlossene, weiche Form um einen Punkt."""
    pts = [(x + r * (1 + rng.uniform(-wild, wild)) * math.cos(math.tau * k / n), y + r * (1 + rng.uniform(-wild, wild)) * math.sin(math.tau * k / n)) for k in range(n)]
    mid = [((a[0] + b[0]) / 2, (a[1] + b[1]) / 2) for a, b in zip(pts, pts[1:] + pts[:1])]
    d = "M%.1f %.1f" % mid[-1]
    for p, m in zip(pts, mid):
        d += "Q%.1f %.1f %.1f %.1f" % (*p, *m)
    return d + "Z"


def worn(rng, body, n=40, w=256, h=256, big=7.0):
    """Abgelaufen: kleine Löcher über eine Maske."""
    holes = "".join('<path d="%s" fill="#000" opacity="%.2f"/>' % (blob(rng, rng.uniform(0, w), rng.uniform(0, h), rng.uniform(1.5, big), 7, 0.5), rng.uniform(0.4, 1.0)) for _ in range(n))
    return ['<defs><mask id="m"><rect width="%d" height="%d" fill="#fff"/>%s</mask></defs><g mask="url(#m)">' % (w, h, holes), *body, "</g>"]


# --- Boden ----------------------------------------------------------------------------------------

def floor_marks():
    rng = random.Random(11)
    save("arrow", worn(rng, [path("M128 18L214 112H164V238H92V112H42Z", LILAC, 0.95)], 60))
    # „Hier warten“: Kreis mit zwei Schuhsohlen
    feet = []
    for m in (-1, 1):
        x = 128 + m * 30
        feet += [path("M%.1f 66c18 0 22 22 19 46c-2 14-6 20-6 32h-26c0-12-4-18-6-32c-3-24 1-46 19-46Z" % x, PAPER), path("M%.1f 152h24c4 20-1 34-12 34s-16-14-12-34Z" % (x - 12), PAPER)]
    save("wait", worn(rng, [circle(128, 128, 120, RED), circle(128, 128, 106, "none", 1, PAPER, 5), *feet], 50))
    save("wait_blue", worn(rng, [circle(128, 128, 120, BLUE), circle(128, 128, 106, "none", 1, PAPER, 5), *feet], 50))
    # Klebeband: Kreuz und Winkel, etwas schief abgerissen
    save("tape_x", worn(rng, [box(112, 10, 34, 236, YELLOW, 2, 0.95, 44), box(110, 8, 34, 240, YELLOW, 2, 0.95, -47)], 26, big=5))
    save("tape_corner", worn(rng, [path("M20 20H232L228 52H54V230L22 234Z", YELLOW, 0.95)], 26, big=5))
    stripes = [box(0, 0, 512, 64, YELLOW)] + [path("M%d 64L%d 0H%dL%d 64Z" % (x, x + 40, x + 74, x + 34), INK) for x in range(-40, 512, 74)]
    save("hazard", worn(rng, stripes, 90, 512, 64, 5), 512, 64)
    # Kabelbrücke aus Panzerband
    tape = [box(0, 10 + rng.uniform(-3, 3), 512, 44, "#8d93a3", 2)]
    tape += [path("M%d 8q%d 24 %d 50" % (x, rng.randint(-8, 8), rng.randint(-6, 6)), "none", 0.35, INK, 2) for x in range(30, 512, 58)]
    save("duct", tape, 512, 64)
    # Kaugummi und Kaffeeringe
    gum = []
    for x, y, r, c in ((70, 80, 26, "#d9a2b4"), (170, 150, 20, "#8f8a92"), (110, 200, 15, "#7b7680"), (196, 62, 13, "#9fc4b0")):
        gum += [path(blob(rng, x + 3, y + 3, r, 9, 0.16), INK, 0.25), path(blob(rng, x, y, r, 9, 0.16), c, 0.95), circle(x - r * 0.3, y - r * 0.3, r * 0.22, "#fff", 0.35)]
    save("gum", gum)
    rings = []
    for x, y, r in ((96, 104, 66), (164, 158, 60)):
        rings += [circle(x, y, r, "none", 0.55, "#7a4a2a", 7), circle(x + 2, y + 1, r - 5, "none", 0.25, "#7a4a2a", 3)]
        rings += [circle(x + (r + 14) * math.cos(a), y + (r + 14) * math.sin(a), rng.uniform(2, 6), "#7a4a2a", 0.5) for a in (0.5, 0.8, 4.0)]
    save("coffee", rings)
    # Sohlenabdrücke hintereinander: Mehl, Farbe, Schnee färbt das Spiel nicht um, deshalb je eine Datei
    for name, col in (("steps_flour", "#fbf6ea"), ("steps_paint", BLUE), ("steps_snow", "#e8f4fb")):
        out = []
        for k in range(5):
            m = -1 if k % 2 else 1
            y = 460 - k * 98
            fade = 1.0 - k * 0.16
            out += [path("M%.1f %.1fc15 0 18 16 15 34c-2 12-5 16-5 24h-20c0-8-3-12-5-24c-3-18 0-34 15-34Z" % (64 + m * 24, y - 40), col, fade), path("M%.1f %.1fh18c3 15-1 25-9 25s-12-10-9-25Z" % (55 + m * 24, y + 26), col, fade)]
        save(name, out, 128, 512)


# --- Schmutz --------------------------------------------------------------------------------------

def dirt():
    rng = random.Random(23)
    # Mehl: heller Hof, Klumpen, Fingerspuren
    out = [path(blob(rng, 128, 128, r, 16, 0.2), "#fffaf0", o) for r, o in ((104, 0.25), (80, 0.35), (52, 0.55))]
    out += [circle(128 + rng.gauss(0, 52), 128 + rng.gauss(0, 52), rng.uniform(1, 4.5), "#fffaf0", rng.uniform(0.5, 1)) for _ in range(150)]
    save("flour", out)
    # Tomatensauce mit Basilikum
    out = [path(blob(rng, 118, 124, 62, 14, 0.24), "#a83a28", 0.95), path(blob(rng, 112, 118, 48, 12, 0.2), RED, 1)]
    for a in (0.3, 0.9, 2.2, 3.4, 4.6, 5.4):
        d = rng.uniform(78, 108)
        out.append(path(blob(rng, 118 + d * math.cos(a), 124 + d * math.sin(a), rng.uniform(4, 13), 8, 0.2), "#a83a28", 0.95))
    out += [circle(96, 100, 9, "#fff", 0.28), path("M130 128c18-20 40-16 46-8c-8 16-30 20-46 8Z", GREEN), path("M130 128c16-4 32-8 46-8", "none", 0.6, "#2f6b4a", 2)]
    save("sauce", out)
    # Brandfleck
    out = [path(blob(rng, 128, 128, r, 14, 0.16), "#241c1a", o) for r, o in ((112, 0.16), (92, 0.22), (70, 0.32), (44, 0.5))]
    out += [path("M%.1f %.1fL%.1f %.1f" % (128 + 60 * math.cos(a), 128 + 60 * math.sin(a), 128 + 118 * math.cos(a + 0.05), 128 + 118 * math.sin(a + 0.05)), "none", 0.25, "#241c1a", rng.uniform(2, 6)) for a in [k * 0.52 for k in range(12)]]
    save("scorch", out)
    # Sägespäne
    out = [path(blob(rng, 128, 134, r, 16, 0.22), "#d9b27c", o) for r, o in ((96, 0.3), (66, 0.45))]
    for _ in range(170):
        x, y, a, n = 128 + rng.gauss(0, 48), 134 + rng.gauss(0, 44), rng.uniform(0, math.tau), rng.uniform(3, 9)
        out.append(path("M%.1f %.1fq%.1f %.1f %.1f %.1f" % (x, y, n * math.cos(a + 0.7), n * math.sin(a + 0.7), n * 1.6 * math.cos(a), n * 1.6 * math.sin(a)), "none", 0.95, rng.choice(("#e8c894", "#c99a5e", "#f0d9b0", "#a87b45")), rng.uniform(1.6, 3.4)))
    save("sawdust", out)
    # Farbkleckse, vom Umfallen des Eimers
    for name, col, dark in (("paint_blue", BLUE, "#3f7fae"), ("paint_yellow", YELLOW, "#cf9320")):
        out = [path(blob(rng, 120, 130, 70, 13, 0.3), dark, 1), path(blob(rng, 117, 126, 64, 13, 0.28), col, 1)]
        for k in range(14):
            a, d = rng.uniform(0, math.tau), rng.uniform(80, 120)
            r = rng.uniform(3, 12)
            out.append(path(blob(rng, 120 + d * math.cos(a), 130 + d * math.sin(a), r, 8, 0.16), col, 1))
        out.append(path("M84 96q14-20 40-22", "none", 0.5, "#fff", 6))
        save(name, out)
    # Schmelzwasser
    out = [path(blob(rng, 128, 132, 98, 14, 0.2), "#7fb4d4", 0.45), path(blob(rng, 124, 128, 82, 14, 0.18), "#b9dcef", 0.45), path("M74 104q22-34 64-34", "none", 0.8, "#fff", 7), path("M160 74q12 4 18 12", "none", 0.8, "#fff", 6)]
    out += [path(blob(rng, x, y, r, 8, 0.15), "#a5d0e8", 0.5) for x, y, r in ((226, 60, 14), (34, 40, 10), (232, 214, 11))]
    save("meltwater", out)
    # Hände an der Scheibe
    out = []
    for x, y, m in ((90, 150, 1), (182, 96, -1)):
        out.append(path(blob(rng, x, y, 26, 10, 0.08), "#fff", 0.5))
        for k in range(4):
            a = -math.pi / 2 + (k - 1.5) * 0.3 * m
            out.append(path("M%.1f %.1fL%.1f %.1f" % (x + 28 * math.cos(a), y + 28 * math.sin(a), x + 54 * math.cos(a), y + 54 * math.sin(a)), "none", 0.5, "#fff", 13))
        out.append(path("M%.1f %.1fl%.1f -8" % (x - 24 * m, y + 4, -20 * m), "none", 0.5, "#fff", 13))
    save("hands", out)


# --- Eis ------------------------------------------------------------------------------------------

def ice():
    rng = random.Random(5)

    def fern(x, y, a, n, w, depth):
        out = [path("M%.1f %.1fL%.1f %.1f" % (x, y, x + n * math.cos(a), y + n * math.sin(a)), "none", 0.85, "#f4fbff", w)]
        if depth:
            for k in range(1, 6):
                t = k / 6
                for m in (-1, 1):
                    out += fern(x + n * t * math.cos(a), y + n * t * math.sin(a), a + m * rng.uniform(0.8, 1.05), n * (1 - t) * 0.5, w * 0.6, depth - 1)
        return out
    # Eisblumen, wachsen aus der linken unteren Ecke
    out = ['<radialGradient id="g" cx="0" cy="1" r="1"><stop offset="0" stop-color="#e6f5fd" stop-opacity="0.95"/><stop offset="0.6" stop-color="#d4ecf8" stop-opacity="0.4"/><stop offset="1" stop-color="#d4ecf8" stop-opacity="0"/></radialGradient><rect width="256" height="256" fill="url(#g)"/>']
    for a, n in ((-0.12, 190), (-0.48, 215), (-0.82, 235), (-1.16, 205), (-1.48, 180)):
        out += fern(4, 252, a, n, 4.2, 2)
    save("frost", out)
    # Schneeflocke als Bodenaufkleber
    flake = []
    for k in range(6):
        a = k * math.pi / 3
        flake.append(path("M128 128L%.1f %.1f" % (128 + 96 * math.cos(a), 128 + 96 * math.sin(a)), "none", 1, PAPER, 12))
        for t in (0.5, 0.75):
            for m in (-1, 1):
                x, y = 128 + 96 * t * math.cos(a), 128 + 96 * t * math.sin(a)
                flake.append(path("M%.1f %.1fL%.1f %.1f" % (x, y, x + 24 * math.cos(a + m * 0.9), y + 24 * math.sin(a + m * 0.9)), "none", 1, PAPER, 9))
    save("flake", worn(rng, [circle(128, 128, 122, BLUE), *flake], 45))
    # Pinguin war hier
    out = []
    for k in range(6):
        m = -1 if k % 2 else 1
        x, y = 64 + m * 20, 470 - k * 84
        out.append(path("M%.1f %.1fL%.1f %.1fM%.1f %.1fL%.1f %.1fM%.1f %.1fL%.1f %.1f" % (x, y, x - 17, y - 30, x, y, x, y - 36, x, y, x + 17, y - 30), "none", 0.9 - k * 0.1, "#5d7f9c", 9))
    save("penguin", out, 128, 512)
    # Raureif, rundum weich
    out = [path(blob(rng, 128, 128, r, 16, 0.14), "#eef8fd", o) for r, o in ((112, 0.22), (88, 0.3), (58, 0.35))]
    out += [path("M%.1f %.1fl%.1f %.1f" % (128 + rng.gauss(0, 52), 128 + rng.gauss(0, 52), rng.uniform(-8, 8), rng.uniform(-8, 8)), "none", 0.9, "#ffffff", rng.uniform(1.2, 2.6)) for _ in range(130)]
    save("rime", out)
    # Eisblumen für den Boden: wachsen aus der Mitte nach allen Seiten und laufen weich aus
    out = ['<radialGradient id="g"><stop offset="0" stop-color="#e6f5fd" stop-opacity="0.9"/><stop offset="0.55" stop-color="#d4ecf8" stop-opacity="0.4"/><stop offset="1" stop-color="#d4ecf8" stop-opacity="0"/></radialGradient><circle cx="128" cy="128" r="122" fill="url(#g)"/>']
    for k in range(9):
        out += fern(128, 128, k * math.tau / 9 + rng.uniform(-0.12, 0.12), rng.uniform(84, 120), 3.6, 2)
    save("bloom", out)


# --- Aufkleber ------------------------------------------------------------------------------------

def sticker(body, col, r=42, w=192, h=192):
    return [box(8, 8, w - 16, h - 16, PAPER, r), box(18, 18, w - 36, h - 36, col, max(r - 10, 2)), *body]


def burst(n, r0, r1, col, c=128):
    return path("M" + "L".join("%.1f %.1f" % (c + (r1 if k % 2 else r0) * math.cos(math.pi * k / n), c + (r1 if k % 2 else r0) * math.sin(math.pi * k / n)) for k in range(n * 2)) + "Z", col)


def stickers():
    rng = random.Random(3)
    percent = [circle(98, 98, 20, "none", 1, PAPER, 13), circle(158, 158, 20, "none", 1, PAPER, 13), path("M166 88L90 168", "none", 1, PAPER, 14)]
    save("sale", [burst(16, 122, 100, PAPER), burst(16, 112, 92, RED), *percent])
    save("sale_floor", worn(rng, [burst(16, 122, 100, YELLOW), circle(98, 98, 20, "none", 1, INK, 13), circle(158, 158, 20, "none", 1, INK, 13), path("M166 88L90 168", "none", 1, INK, 14)], 55))
    # Nicht ablecken: Zunge an der Karte, durchgestrichen
    tongue = [box(40, 104, 66, 44, "#3a3f55", 6), circle(60, 126, 13, "#59607c"), circle(87, 126, 13, "#59607c"), path("M112 86c24-20 62-10 62 26s-34 38-62 22Z", "#e6b08e"), path("M120 118c-22-6-34 0-34 10s18 14 38 4Z", "#d8607a"), circle(150, 96, 5, INK)]
    save("no_lick", [circle(128, 128, 118, PAPER), '<g transform="translate(12 4)">', *tongue, "</g>", circle(128, 128, 104, "none", 1, RED, 17), path("M56 56L200 200", "none", 1, RED, 17)])
    save("bolt_floor", worn(rng, [circle(128, 128, 122, LILAC), circle(128, 128, 104, "none", 1, PAPER, 5), path("M150 38L74 142H120L104 218L184 108H136Z", YELLOW)], 60))
    save("smile", sticker([circle(96, 96, 52, YELLOW), circle(78, 84, 7, INK), circle(114, 84, 7, INK), path("M68 104q28 34 56 0", "none", 1, INK, 7)], BLUE))
    save("fragile", sticker([path("M66 44H126L116 92Q96 110 76 92ZM96 104V140M72 146H120", "none", 1, PAPER, 9), path("M100 46l-10 18 14 8-8 18", "none", 1, PAPER, 5)], RED, 14))
    save("this_way_up", sticker([path("M66 128V64M44 86L66 58L88 86M126 128V64M104 86L126 58L148 86M44 146H148", "none", 1, INK, 10)], "#dcc39a", 14))
    code, x = [], 26
    while x < 226:
        w = rng.choice((3, 3, 5, 8))
        code.append(box(x, 22, w, 76, INK))
        x += w + rng.choice((3, 4, 7))
    save("barcode", [box(4, 4, 248, 120, "#fdfbf5", 8), *code, *[box(40 + k * 22, 104, 13, 8, INK, 2) for k in range(8)]], 256, 128)
    cells = [box(20 + 8 * i, 20 + 8 * k, 8.4, 8.4, INK) for i in range(19) for k in range(19) if rng.random() < 0.48 and not ((i < 7 or i > 11) and k < 7) and not (i < 7 and k > 11)]
    eyes = [x for a, b in ((20, 20), (116, 20), (20, 116)) for x in (box(a, b, 56, 56, INK), box(a + 8, b + 8, 40, 40, PAPER), box(a + 16, b + 16, 24, 24, INK))]
    save("qr", [box(4, 4, 184, 184, PAPER, 10), *cells, *eyes], 192, 192)
    save("pizza", [path("M96 176L22 44Q96 10 170 44Z", PAPER), path("M96 158L38 54Q96 28 154 54Z", YELLOW), path("M34 56Q96 24 158 56L152 70Q96 42 40 70Z", "#c58a4a"), circle(80, 84, 12, RED), circle(118, 90, 11, RED), circle(96, 122, 10, RED), path("M98 70c10-10 22-6 24-2c-6 8-16 10-24 2Z", GREEN)], 192, 192)
    save("chef", sticker([path("M62 92c-26-4-22-44 6-40c8-24 48-24 56 0c28-4 32 36 6 40v26H62Z", PAPER), box(62, 122, 68, 14, PAPER, 3), path("M76 96v14M96 92v18M116 96v14", "none", 1, "#c9bfa8", 5)], RED))
    save("cold", sticker([box(86, 40, 20, 84, PAPER, 10), circle(96, 132, 22, PAPER), box(92, 92, 8, 38, BLUE, 4), circle(96, 132, 14, BLUE), path("M122 56h18M122 76h12M122 96h18", "none", 1, PAPER, 7)], "#4d86b5"))
    save("tools", sticker([path("M60 132L112 80", "none", 1, PAPER, 14), path("M104 56a28 28 0 1 0 36 36l-18 4-16-16Z", PAPER), path("M70 60L132 126", "none", 1, YELLOW, 11), path("M58 48l22 6-10 16Z", PAPER)], GREEN))
    save("wet_floor", sticker([path("M96 36L162 142H30Z", YELLOW), path("M96 60L140 132H52Z", INK), path("M80 122q8-10 16 0t16 0M88 108l12-20 10 8", "none", 1, YELLOW, 6), circle(104, 82, 6, YELLOW)], "#e9e3d4", 14))
    # Kreide auf dem Hallenboden: Umriss einer Kiste, die hier mal stand
    save("chalk_box", [path("M36 60L214 52L222 196L44 206Z", "none", 0.8, "#f6f1e6", 6), path("M34 66L218 200M212 58L42 200", "none", 0.45, "#f6f1e6", 4)])
    # Pfotenabdrücke der Ladenkatze
    out = []
    for k, (x, y) in enumerate(((70, 206), (120, 168), (104, 110), (158, 74), (146, 22))):
        out += [path(blob(rng, x, y, 13, 9, 0.1), "#6b5a4c", 0.65)] + [circle(x + 19 * math.cos(a), y + 19 * math.sin(a), 5.2, "#6b5a4c", 0.65) for a in (-2.5, -1.9, -1.25, -0.65)]
    save("paws", out)


floor_marks()
dirt()
ice()
stickers()
print("DECALS", len([f for f in os.listdir(OUT) if f.startswith("shop_") and f.endswith(".svg")]))
