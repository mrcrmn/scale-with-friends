"""Klänge der Boote, selbst gerechnet (keine fremden Aufnahmen).

Aufruf (Blender liefert Python mit numpy):
  blender -b --factory-startup -P tools/build_boat_sound.py

Schleifen nach assets/audio/boats/ (spielt BoatSound): Außenborder (Zweizylinder-Zweitakter: zwei Zündungen je
Umdrehung, dünn und heiser) und Diesel (Vierzylinder-Viertakter, dumpf, mit Nageln) bei je zwei Drehzahlen,
dazu Wasserrauschen am Rumpf. Sie sind im Frequenzbereich gerechnet und damit nahtlos. Drehzahlen stehen auch in
vehicles/boats/boat_sound.gd. Einzelne Geräusche (Platschen, Klatschen am Rumpf, Signalhorn, Leine) nach
assets/audio/, dort findet sie core/sfx.gd.
"""
import os
import wave

import numpy as np

RATE = 44100
ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
rng = np.random.default_rng(4)


def save(path, x, peak=0.8):
    x = x / max(np.max(np.abs(x)), 1e-9) * peak
    with wave.open(os.path.join(ROOT, path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32767).astype("<i2").tobytes())
    print("KLANG", path, "%.2f s" % (len(x) / RATE), "rms %.1f dB" % (20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9)))


def shape(x, curve):
    """Frequenzgang anwenden, periodisch (Schleifen bleiben nahtlos)."""
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / RATE)
    return np.fft.irfft(np.fft.rfft(x) * curve(np.maximum(f, 1.0)), n)


def bump(f, f0, q, gain):
    return gain / np.sqrt(1 + (q * (f / f0 - f0 / f)) ** 2)


def low(f, f0, order=2):
    return 1 / np.sqrt(1 + (f / f0) ** (2 * order))


def high(f, f0, order=2):
    return low(f0 * f0 / f, f0, order)


def pulses(rpm, per_turn, turns, uneven, jitter, width):
    """Druckstöße der Zündungen: scharfer Anstieg, kurzer Unterdruck danach."""
    n = int(round(RATE * 60.0 / rpm * turns))
    out = np.zeros(n)
    count = int(per_turn * turns)
    t = np.arange(n) / n * turns
    for k in range(count):
        gain = uneven[k % len(uneven)] * (1 + rng.normal(0, jitter))
        at = (k + rng.normal(0, jitter * 0.12)) / per_turn
        d = (t - at + turns * 0.5) % turns - turns * 0.5
        out += gain * (np.exp(-(d / width) ** 2) - 0.45 * np.exp(-((d - width * 2.2) / (width * 1.9)) ** 2))
    return out


def noise(n):
    return rng.normal(0, 1, n)


def outboard(rpm, turns, load):
    x = pulses(rpm, 2, turns, [1.0, 0.84], 0.10 if load < 0.5 else 0.05, 0.055)
    n = len(x)
    gate = np.clip(x, 0, None)
    y = shape(x, lambda f: bump(f, 165, 1.2, 1.0) + bump(f, 420, 1.6, 0.9) + bump(f, 980, 2.0, 0.55 + 0.4 * load) + bump(f, 2300, 2.2, 0.22 * load + 0.05))
    hiss = shape(noise(n) * (0.25 + gate), lambda f: bump(f, 1700, 0.8, 1.0) * low(f, 5200))
    y = y / np.std(y) + hiss / np.std(hiss) * (0.16 + 0.20 * load)
    gurgle = shape(noise(n), lambda f: bump(f, 210, 1.1, 1.0) * low(f, 700))              # Auspuff unter Wasser
    y += gurgle / np.std(gurgle) * (0.55 - 0.25 * load)
    return np.tanh(y * (0.7 + 0.5 * load))


def diesel(rpm, turns, load):
    x = pulses(rpm, 2, turns, [1.0, 0.78, 0.9, 0.7], 0.09, 0.045)
    n = len(x)
    y = shape(x, lambda f: bump(f, 62, 1.0, 1.2) + bump(f, 130, 1.4, 1.0) + bump(f, 330, 1.8, 0.35 + 0.2 * load) + 0.03 * low(f, 2500))
    knock = shape(np.clip(np.roll(x, int(n * 0.01)), 0, None) ** 3 * noise(n), lambda f: bump(f, 1500, 1.8, 1.0) + bump(f, 2700, 2.4, 0.5))
    y = y / np.std(y) + knock / np.std(knock) * (0.28 - 0.10 * load)
    wash = shape(noise(n), lambda f: bump(f, 120, 0.9, 1.0) * low(f, 420))
    y += wash / np.std(wash) * 0.35
    return np.tanh(y * 0.75)


def water():
    n = RATE * 5
    slow = shape(noise(n), lambda f: low(f, 3.0, 3))
    slow = 1 + 0.35 * slow / np.max(np.abs(slow))
    a = shape(noise(n), lambda f: bump(f, 520, 0.45, 1.0) * low(f, 4200) * high(f, 130))
    b = shape(noise(n), lambda f: bump(f, 3400, 0.8, 0.35) * low(f, 9000))
    return (a / np.std(a) + b / np.std(b) * 0.28) * slow


def splash(seconds, body, bright):
    n = int(RATE * seconds)
    t = np.arange(n) / RATE
    hit = shape(np.pad(noise(n), (0, n)), lambda f: bump(f, body, 0.6, 1.0) * low(f, bright))[:n] * np.exp(-t * 7.5) * np.minimum(t / 0.004, 1)
    rain = shape(np.pad(noise(n), (0, n)), lambda f: bump(f, 4200, 0.7, 1.0) * high(f, 1400))[:n] * np.exp(-((t - 0.20) / 0.26) ** 2)
    out = hit / np.max(np.abs(hit)) + rain / np.max(np.abs(rain)) * 0.24
    for _ in range(26):                                             # Tropfen und Blasen
        at, f0 = rng.uniform(0.08, seconds * 0.75), rng.uniform(420, 1500)
        d = np.maximum(t - at, 0)
        out += (t > at) * np.sin(2 * np.pi * (f0 * d + f0 * 3.2 * d * d)) * np.exp(-d * rng.uniform(38, 80)) * rng.uniform(0.04, 0.15)
    return out * np.minimum((seconds - t) / 0.08, 1)


def slap(f0, seconds=0.5):
    n = int(RATE * seconds)
    t = np.arange(n) / RATE
    thud = np.sin(2 * np.pi * (f0 * t - f0 * 0.5 * t * t)) * np.exp(-t * 17)
    wet = shape(np.pad(noise(n), (0, n)), lambda f: bump(f, 900, 0.7, 1.0) * low(f, 5000))[:n] * np.exp(-t * 13) * np.minimum(t / 0.006, 1)
    return (thud + wet / np.max(np.abs(wet)) * 0.62) * np.minimum((seconds - t) / 0.06, 1)


def horn():
    n = int(RATE * 1.1)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for f0, g in ((233.1, 1.0), (293.7, 0.8)):                       # zwei Trichter, eine kleine Terz auseinander
        wob = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t)
        ph = 2 * np.pi * f0 * np.cumsum(wob) / RATE
        for k in range(1, 15):
            out += g * np.sin(ph * k) / k ** 0.75 * np.exp(-((k - 3) / 6.0) ** 2)
    env = np.minimum(t / 0.045, 1) * np.minimum(np.maximum(1.1 - t, 0) / 0.16, 1)
    return np.tanh(out * 0.5) * env


def rope():
    n = int(RATE * 0.55)
    t = np.arange(n) / RATE
    x = np.zeros(n)
    at = 0.0
    while at < 0.5:                                                  # Knarzen: ruckweise Reibung
        i = int(at * RATE)
        m = min(n - i, 900)
        s = np.arange(m) / RATE
        x[i:i + m] += np.sin(2 * np.pi * rng.uniform(520, 760) * s) * np.exp(-s * 170) * rng.uniform(0.5, 1)
        at += rng.uniform(0.008, 0.026)
    return x * np.sin(np.pi * t / 0.55) ** 0.7


os.makedirs(os.path.join(ROOT, "boats"), exist_ok=True)
save("boats/outboard_low.wav", outboard(1500, 26, 0.15), 0.7)
save("boats/outboard_high.wav", outboard(4600, 84, 1.0), 0.7)
save("boats/diesel_low.wav", diesel(700, 16, 0.2), 0.7)
save("boats/diesel_high.wav", diesel(2300, 44, 1.0), 0.7)
save("boats/water.wav", water(), 0.7)
for i, (s, b, br) in enumerate(((1.1, 340, 5200), (1.3, 240, 4200), (0.9, 460, 6400))):
    save("splash%s.wav" % ("" if i == 0 else "_%d" % (i + 1)), splash(s, b, br), 0.85)
for i, f0 in enumerate((95, 120, 78)):
    save("slosh%s.wav" % ("" if i == 0 else "_%d" % (i + 1)), slap(f0), 0.85)
save("boat_horn.wav", horn(), 0.7)
save("rope.wav", rope(), 0.6)
