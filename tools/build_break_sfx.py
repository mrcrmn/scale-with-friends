"""Klänge zum Umfahren (data/breakage/, Feld „sound“): Holz, Blech, Kunststoff, Stein, Glas, Laub, Stoff,
ein verbogener Mast und der sprudelnde Hydrant. Nutzt die Bausteine aus build_sfx.py.

  blender -b --factory-startup -P tools/build_break_sfx.py -- [--only break_wood] [--check <ordner>]
"""
import os

BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "build_sfx.py")
with open(BASE, encoding="utf-8") as f:
    exec(compile(f.read().rsplit("\nmain()\n", 1)[0], BASE, "exec"))


def early(rng, count):
    """Splitter: die meisten gleich nach dem Schlag."""
    return np.clip(rng.exponential(0.2, count), 0.0, 0.98)


def fade(p):
    return (1.0 - p) ** 1.5


def wood(rng, v):
    t = clock(0.75)
    x = 1.1 * thump(t, 190.0, 80.0, 0.07)
    # Zwei, drei Brüche kurz nacheinander, jeder ein trockener Knacks mit eigenem Ton
    for i, at in enumerate([0.0, 0.035 + 0.02 * v, 0.095]):
        f = rng.uniform(420.0, 760.0)
        crack = modes(t - at, [f, f * 1.83, f * 2.9, f * 4.4], [0.035, 0.022, 0.014, 0.008], [1.0, 0.7, 0.5, 0.3], rng, 0.05)
        crack += 1.4 * band(noise(rng, len(t)), 900.0, 7000.0) * decay(t - at, 0.011)
        x += crack * [1.0, 0.8, 0.55][i]
    return room(rng, x + 0.75 * grains(rng, len(t), 60, 0.012, 700.0, 6000.0, early, fade), 0.18, 0.08)


def metal(rng, v):
    t = clock(0.95)
    f = [310.0, 262.0, 355.0][v]
    x = 1.0 * thump(t, 170.0, 72.0, 0.07)
    x += modes(t, [f, f * 1.51, f * 2.37, f * 3.16, f * 4.63, f * 6.1], [0.16, 0.13, 0.1, 0.07, 0.05, 0.03], [0.8, 0.7, 0.6, 0.5, 0.35, 0.2], rng, 0.03)
    x += 1.1 * band(noise(rng, len(t)), 500.0, 5000.0) * decay(t, 0.03)
    for k in range(4):                       # klappert nach
        at = 0.16 + 0.13 * k + rng.uniform(0.0, 0.05)
        g = rng.uniform(1.6, 2.4) * f
        x += 0.32 * 0.72 ** k * modes(t - at, [g, g * 1.7, g * 2.6], [0.05, 0.03, 0.02], [1.0, 0.6, 0.4], rng, 0.04)
    return room(rng, drive(x, 1.5), 0.2, 0.1)


def plastic(rng, v):
    t = clock(0.6)
    f = [230.0, 275.0][v]
    x = 1.1 * thump(t, f, f * 0.55, 0.07, 0.03)
    x += 0.7 * modes(t, [f * 2.1, f * 3.4, f * 5.2], [0.045, 0.03, 0.018], [1.0, 0.6, 0.4], rng, 0.05)
    x += 0.8 * band(noise(rng, len(t)), 700.0, 4500.0) * decay(t, 0.016)
    for at in (0.17, 0.29, 0.37):            # hüpft davon
        x += 0.35 * (0.5 - at) * 2.0 * thump(t - at, f * 1.5, f * 0.9, 0.035)
    return room(rng, x, 0.15, 0.07)


def stone(rng, v):
    t = clock(0.9)
    x = 1.5 * thump(t, 130.0, 46.0, 0.12, 0.03)
    x += 1.0 * band(noise(rng, len(t)), 200.0, 2600.0) * decay(t, 0.05)
    x += 1.1 * grains(rng, len(t), 90, 0.022, 250.0, 3200.0, early, fade)
    return room(rng, drive(x, 1.6), 0.22, 0.1, 3000.0)


def glass(rng, v):
    t = clock(1.1)
    x = 0.7 * thump(t, 210.0, 95.0, 0.05) + 1.2 * highpass(noise(rng, len(t)), 2500.0) * decay(t, 0.03)
    for at in np.clip(rng.exponential(0.17, 46), 0.0, 0.9):
        f = rng.uniform(2300.0, 7800.0)
        x += rng.uniform(0.08, 0.3) * modes(t - at, [f, f * 1.62], [0.05, 0.022], [1.0, 0.5])
    return room(rng, x + 0.4 * grains(rng, len(t), 70, 0.006, 3500.0, 12000.0, early, fade), 0.25, 0.1, 9000.0)


def leaves(rng, v):
    t = clock(0.8)
    x = 0.7 * thump(t, 120.0, 60.0, 0.06)
    x += 0.9 * band(noise(rng, len(t)), 1200.0, 7000.0) * decay(t, 0.09, 0.012)
    return x + 1.3 * grains(rng, len(t), 220, 0.014, 1500.0, 9000.0, early, fade)


def cloth(rng, v):
    t = clock(0.55)
    x = 0.8 * thump(t, 140.0, 65.0, 0.06)
    for at in (0.0, 0.07, 0.15, 0.24):       # Bahn schlägt im Wind
        x += (1.0 - at * 2.6) * band(noise(rng, len(t)), 180.0, 1900.0) * decay(t - at, 0.028, 0.006)
    return x


def pole(rng, v):
    """Schlag an ein Rohr, dann nachfederndes Wobbeln."""
    t = clock(1.5)
    f = [148.0, 172.0][v]
    sway = 1.0 + 0.05 * np.exp(-t * 2.4) * np.sin(TAU * (7.5 + v) * t)
    x = 1.3 * thump(t, 150.0, 60.0, 0.08) + 0.9 * band(noise(rng, len(t)), 500.0, 5000.0) * decay(t, 0.02)
    for k, (m, tau, g) in enumerate([(1.0, 0.5, 0.8), (2.76, 0.38, 0.6), (5.4, 0.22, 0.4), (8.9, 0.11, 0.22)]):
        x += g * np.sin(TAU * np.cumsum(f * m * sway) / RATE + k) * decay(t, tau)
    return room(rng, x * np.clip((1.5 - t) / 0.2, 0.0, 1.0), 0.25, 0.1)


def spray(rng, v):
    t = clock(5.0)
    x = band(noise(rng, len(t)), 700.0, 9000.0) * (0.75 + 0.25 * lowpass(noise(rng, len(t)), 6.0) * 40.0).clip(0.4, 1.2)
    x += 0.5 * band(noise(rng, len(t)), 150.0, 700.0)
    return x * np.clip(t / 0.05, 0.0, 1.0) * np.clip((5.0 - t) / 3.4, 0.0, 1.0) ** 1.3


SOUNDS = {
    "break_wood": (wood, 3, -13.0, False),
    "break_metal": (metal, 3, -13.0, False),
    "break_plastic": (plastic, 2, -14.0, False),
    "break_stone": (stone, 2, -12.0, False),
    "break_glass": (glass, 2, -14.0, False),
    "break_leaves": (leaves, 2, -15.0, False),
    "break_cloth": (cloth, 2, -15.0, False),
    "bend_metal": (pole, 2, -13.0, False),
    "hydrant_spray": (spray, 1, -20.0, False),
}
main()
sys.stdout.flush()
