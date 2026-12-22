"""Klänge am Billardtisch → assets/audio/pool_*.wav. Bausteine und Pegel wie in build_sfx.py.

Aufruf: blender -b --factory-startup -P tools/build_pool_sfx.py -- [--only pool_click] [--check <ordner>]

pool_click  zwei Kugeln, sacht bis kräftig   pool_crack  harter Treffer und Anstoß
pool_cue    Leder auf der Weißen             pool_rail   Gummi unter dem Tuch
pool_drop   in die Tasche und durch die Rinne   pool_chalk  Kreide auf der Spitze
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_sfx as sfx   # noqa: E402
from build_sfx import RATE, add, band, clock, decay, drive, grains, highpass, modes, noise, room, thump, unit   # noqa: E402


def ball(rng, length, hard):
    """Phenolharz auf Phenolharz: sehr kurze, hohe Eigenschwingungen, dazu ein kleiner Bauch von der Platte."""
    t = clock(length)
    up = rng.uniform(0.95, 1.06)
    x = modes(t, [2650 * up, 4150 * up, 6300 * up, 8900 * up], [0.0085, 0.006, 0.0035, 0.002],
              [1.0, 0.8, 0.45 + 0.4 * hard, 0.2 + 0.5 * hard], rng, 0.02)
    x = add(x, highpass(noise(rng, len(t)), 3000) * decay(t, 0.0012, 0.0002), 0.0, 0.25 + 0.3 * hard)
    return x + 0.35 * modes(t, [410 * up, 780 * up], [0.018, 0.011], [1.0, 0.6], rng, 0.05)


def pool_click(rng, v):
    return room(rng, ball(rng, 0.16, 0.2), 0.18, 0.10, 4500, 0.06)


def pool_crack(rng, v):
    x = drive(ball(rng, 0.32, 1.0), 2.2)
    # Beim Anstoß geben mehrere Kugeln den Schlag weiter
    for k in range(3 if v == 0 else 2):
        x = add(x, unit(ball(rng, 0.14, 0.5)), 0.008 + 0.013 * k + rng.uniform(0.0, 0.006), 0.42 - 0.1 * k)
    t = clock(0.32)
    x += 0.5 * thump(t, 190, 105, 0.035)
    return room(rng, x, 0.3, 0.16, 5000, 0.1)


def pool_cue(rng, v):
    t = clock(0.2)
    x = modes(t, [620, 1180, 1950, 3300], [0.016, 0.010, 0.006, 0.003], [1.0, 0.7, 0.5, 0.25], rng, 0.04)
    x += 0.7 * thump(t, 260, 150, 0.022, 0.008)
    x = add(x, band(noise(rng, len(t)), 900, 5200) * decay(t, 0.003, 0.0003), 0.0, 0.5)
    return room(rng, x, 0.16, 0.08, 4000, 0.05)


def pool_rail(rng, v):
    t = clock(0.28)
    x = thump(t, 175, 82, 0.05, 0.018) + 0.35 * modes(t, [240, 395], [0.03, 0.018], [1.0, 0.5], rng, 0.06)
    x = add(x, band(noise(rng, len(t)), 250, 1700) * decay(t, 0.014, 0.001), 0.0, 0.28)
    return room(rng, x, 0.2, 0.08, 2500, 0.05)


def pool_drop(rng, v):
    """Leder fängt die Kugel, sie poltert durch die Holzrinne und stößt am Ende an."""
    n = int(1.15 * RATE)
    t = np.arange(n) / RATE
    x = 1.0 * thump(t, 210, 95, 0.05, 0.02) + 0.4 * band(noise(rng, n), 300, 2200) * decay(t, 0.022, 0.001)
    for at, g in ((0.085, 0.4), (0.15, 0.22)):
        x += g * modes(t - at, [330, 610, 1240], [0.03, 0.02, 0.01], [1.0, 0.7, 0.4], rng, 0.08)
    roll = band(noise(rng, n), 140, 900, 2) * (0.65 + 0.35 * np.sin(2 * np.pi * (13 + 5 * t) * t))
    x += 0.09 * unit(roll) * np.clip((t - 0.17) * 9.0, 0.0, 1.0) * np.clip((0.86 - t) * 7.0, 0.0, 1.0) * 3.0
    at = 0.84 + 0.03 * v
    x += 0.34 * modes(t - at, [540, 1150, 2700, 4200], [0.02, 0.012, 0.007, 0.005], [1.0, 0.7, 0.6, 0.4], rng, 0.05)
    return room(rng, x, 0.22, 0.10, 3200, 0.05)


def pool_chalk(rng, v):
    n = int(0.62 * RATE)
    t = np.arange(n) / RATE
    x = np.zeros(n)
    for k in range(3):
        u = np.clip((t - 0.02 - k * 0.2) / 0.15, 0.0, 1.0)
        x += band(noise(rng, n), 1700, 6200) * np.sin(np.pi * u) ** 1.5 * (0.8 + 0.2 * k)
    x += 0.5 * grains(rng, n, 90, 0.004, 2500, 9000)
    return room(rng, x, 0.12, 0.06, 5000)


sfx.SOUNDS = {
    "pool_click": (pool_click, 4, -17.0, False),
    "pool_crack": (pool_crack, 2, -12.0, False),
    "pool_cue": (pool_cue, 3, -15.0, False),
    "pool_rail": (pool_rail, 3, -15.0, False),
    "pool_drop": (pool_drop, 2, -15.0, False),
    "pool_chalk": (pool_chalk, 1, -21.0, False),
}

if __name__ == "__main__":
    sfx.main()
    sys.stdout.flush()
