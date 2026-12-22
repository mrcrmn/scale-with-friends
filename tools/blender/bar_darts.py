"""Dartscheibe und Pfeil der Bar (build_bar.py). Die Maße sind dieselben wie in
minigames/darts/dart_board.gd; test_bar_models.gd vergleicht sie.

Dartboard: Mitte auf (0, 0, 0), Vorderseite nach +Z, hängt an der Wand bei z = −0.055.
Dart: Ursprung am Griffstück, Spitze nach −Z; der Flug in der Farbe des Spielers („tint“).
"""

import math

from mathutils import Matrix

from casino_house import words
from tech_parts import Model, circle

NUMBERS = (20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5)
BULL_R, OUTER_R = 0.013, 0.031
TRIPLE = (0.134, 0.156)
DOUBLE = (0.216, 0.238)
EDGE = 0.310
THICK = 0.055
TIP, TAIL = 0.112, 0.118                                                       # vor und hinter dem Griff


def board():
    p = Model("Dartboard")
    p.turned([(-THICK, 0.0), (-THICK, EDGE), (-0.010, EDGE), (0.0, EDGE - 0.006), (0.0, DOUBLE[1])], "bar_dart_black", (0, 0, 0), "z", 48)
    step = math.tau / 20
    for i in range(20):
        mid = math.pi / 2 - i * step
        even = i % 2 == 0
        for r0, r1, mat in ((OUTER_R, TRIPLE[0], "bar_dart_black" if even else "bar_dart_sisal"),
                            (TRIPLE[0], TRIPLE[1], "bar_dart_red" if even else "bar_dart_green"),
                            (TRIPLE[1], DOUBLE[0], "bar_dart_black" if even else "bar_dart_sisal"),
                            (DOUBLE[0], DOUBLE[1], "bar_dart_red" if even else "bar_dart_green")):
            ring(p, r0, r1, mid - step / 2, mid + step / 2, mat)
    ring_full(p, BULL_R, OUTER_R, "bar_dart_green")
    p.ink(circle(0, 0, BULL_R, 20), "bar_dart_red", 0)
    for r in (BULL_R, OUTER_R, *TRIPLE, *DOUBLE):                              # Drähte
        ring_full(p, r - 0.0011, r + 0.0011, "bar_steel", 0.0016, 40)
    for i in range(20):
        a = math.pi / 2 - (i + 0.5) * step
        with p.placed(Matrix.Rotation(a, 4, "Z")) as q:
            q.quads([((OUTER_R + DOUBLE[1]) / 2, 0.0, DOUBLE[1] - OUTER_R, 0.0020)], "bar_steel", 0.0015)
    for i, n in enumerate(NUMBERS):                                            # Zahlen stehen alle aufrecht
        a = math.pi / 2 - i * step
        r = (DOUBLE[1] + EDGE) / 2
        size = 0.046
        # Zehnfach groß bauen und verkleinern: words() verschmilzt Ecken unter 0,4 mm
        with p.placed(Matrix.Translation((r * math.cos(a), r * math.sin(a) - size * 0.34, -0.001)) @ Matrix.Scale(0.1, 4)) as q:
            words(q, str(n), size * 10.0, 0.04, "bar_dart_sisal", "bar_dart_sisal", 0.0, res=2, melt=1.0)
    p.build(30)


def ring(p, r0, r1, a0, a1, mat, n=3):
    """Feld zwischen zwei Radien, in Stücken: Die Kanten passen lückenlos aneinander."""
    for k in range(n):
        b0, b1 = a0 + (a1 - a0) * k / n, a0 + (a1 - a0) * (k + 1) / n
        p.ink([(r0 * math.cos(b0), r0 * math.sin(b0)), (r1 * math.cos(b0), r1 * math.sin(b0)), (r1 * math.cos(b1), r1 * math.sin(b1)), (r0 * math.cos(b1), r0 * math.sin(b1))], mat, 0)


def ring_full(p, r0, r1, mat, z=0.0, n=20):
    with p.placed(Matrix.Translation((0, 0, z))) as q:
        ring(q, r0, r1, 0.0, math.tau, mat, n)


def dart():
    p = Model("Dart")
    p.turned([(-TIP, 0.0), (-TIP + 0.004, 0.0012), (-0.040, 0.0022), (-0.036, 0.0040), (-0.030, 0.0066)], "bar_steel", (0, 0, 0), "z", 8)
    rim = [(-0.030, 0.0066)]
    for k in range(6):                                                         # Rillen im Griffstück
        z = -0.026 + k * 0.0095
        rim += [(z, 0.0082), (z + 0.0045, 0.0082), (z + 0.0060, 0.0070), (z + 0.0080, 0.0070)]
    rim += [(0.034, 0.0062)]
    p.turned(rim, "bar_brass", (0, 0, 0), "z", 10)
    p.turned([(0.034, 0.0062), (0.036, 0.0046), (0.088, 0.0036), (TAIL, 0.0030), (TAIL, 0.0)], "ink", (0, 0, 0), "z", 8)
    for k in range(4):                                                         # Flug aus vier Flügeln
        with p.placed(Matrix.Rotation(math.tau * k / 4 + math.pi / 4, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X")) as q:
            # x radial, y wird zur Längsachse z: hinten am Schaft, die Spitze zeigt nach −z
            q.plate([(0.0, 0.066), (0.012, 0.070), (0.028, 0.084), (0.030, TAIL - 0.004), (0.026, TAIL + 0.004), (0.0, TAIL + 0.004)], "tint" if k % 2 else "tint_dark", -0.0009, 0.0009)
    p.build(40)
