"""Klänge des Wetters: rechnet Regen, Dachtrommeln, Wind und Donner nach assets/audio/weather/.

Aufruf (Blender liefert Python mit numpy), --check misst nur die vorhandenen Dateien:
  blender -b --factory-startup -P tools/build_weather_sound.py [-- --check]

Die Schleifen entstehen im Frequenzbereich über genau eine Schleifenlänge und sind deshalb ohne Naht
periodisch; Tropfen, die über das Ende hinausklingen, laufen am Anfang weiter. Hinter dem Ende liegen
TAIL Werte vom Anfang (für Godots Interpolation, siehe world/weather/weather_sound.gd).
"""
import os
import sys
import wave

import numpy as np

RATE = 44100
TAIL = 64
CEILING = 0.89
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "weather")
TAU = 2.0 * np.pi
LOOPS = ("rain", "roof", "wind")
# Zielwerte: Lautheit der Schleifen (RMS in dBFS), Spitze des Donners
LOUD = {"rain": -21.0, "roof": -21.0, "wind": -20.0}


def ring_noise(rng, n, response):
    """Rauschen mit dem Frequenzgang response(f), periodisch über n Werte."""
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    spec = (rng.standard_normal(len(f)) + 1j * rng.standard_normal(len(f))) * response(np.maximum(f, 1.0))
    spec[0] = 0.0
    x = np.fft.irfft(spec, n)
    return x / np.sqrt(np.mean(x * x))


def hill(f, lo, hi, order=2):
    """Bandpass mit sanften Flanken."""
    return 1.0 / np.sqrt((1.0 + (lo / f) ** (2 * order)) * (1.0 + (f / hi) ** (2 * order)))


def ring_envelope(rng, n, parts, depth):
    """Langsames, periodisches Auf und Ab um 1 (parts = höchste Zahl von Wellen je Schleife)."""
    t = np.arange(n) / n
    e = np.zeros(n)
    for k in range(1, parts + 1):
        e += np.sin(TAU * (k * t + rng.random())) * rng.uniform(0.5, 1.0) / k ** 0.6
    return 1.0 + depth * e / np.max(np.abs(e))


def ring_add(x, at, grain):
    """Korn addieren; was über das Ende hinausgeht, kommt am Anfang wieder."""
    i = (at + np.arange(len(grain))) % len(x)
    np.add.at(x, i, grain)


def drop(rng, lo, hi, tau, chirp):
    """Ein Tropfen: kurzer Ton, der nach oben (Pfütze) oder unten (Dach) zieht."""
    n = int(tau * 7 * RATE)
    t = np.arange(n) / RATE
    f = np.exp(rng.uniform(np.log(lo), np.log(hi)))
    phase = TAU * f * (t + chirp * t * t / (2 * tau * 7))
    return np.sin(phase) * np.exp(-t / tau) * np.minimum(t / 0.0006, 1.0)


def rain(rng):
    n = int(7.0 * RATE)
    x = ring_noise(rng, n, lambda f: hill(f, 500.0, 7000.0, 1) * f ** -0.35)
    x *= ring_envelope(rng, n, 6, 0.1)
    drops = np.zeros(n)
    for _ in range(2600):
        ring_add(drops, rng.integers(n), drop(rng, 1400.0, 6500.0, rng.uniform(0.002, 0.007), 0.35) * rng.random() ** 3)
    return x * 0.8 + drops / np.sqrt(np.mean(drops ** 2)) * 0.55


def roof(rng):
    n = int(7.0 * RATE)
    x = ring_noise(rng, n, lambda f: hill(f, 160.0, 1500.0, 1) * f ** -0.5)
    x *= ring_envelope(rng, n, 6, 0.12)
    drops = np.zeros(n)
    for _ in range(1500):
        ring_add(drops, rng.integers(n), drop(rng, 210.0, 1100.0, rng.uniform(0.006, 0.02), -0.25) * rng.random() ** 2.5)
    return x * 0.7 + drops / np.sqrt(np.mean(drops ** 2)) * 0.8


def wind(rng):
    n = int(12.0 * RATE)
    x = ring_noise(rng, n, lambda f: hill(f, 70.0, 420.0, 1) * f ** -0.5) * ring_envelope(rng, n, 5, 0.45) * 0.8
    # Pfeifen um Ecken: schmale Bänder, die nacheinander anschwellen
    for f0, gain in ((260.0, 0.34), (390.0, 0.3), (610.0, 0.17)):
        x += ring_noise(rng, n, lambda f: np.exp(-((np.log(f / f0)) / 0.11) ** 2)) * np.maximum(ring_envelope(rng, n, 4, 1.0) - 0.4, 0.0) ** 2 * gain
    return x


def thunder(rng, near):
    n = int((5.5 if near else 7.0) * RATE)
    t = np.arange(n) / RATE
    x = np.zeros(n)
    rumble = ring_noise(rng, n, lambda f: hill(f, 28.0, 85.0 if not near else 120.0, 2))
    e = np.zeros(n)
    # Der Schall kommt von vielen Stellen des Strahls: mehrere Wellen hintereinander
    for i in range(9 if near else 7):
        at = (i * 0.33 + rng.uniform(0.0, 0.25)) if near else (0.3 + i * 0.6 + rng.uniform(0.0, 0.35))
        rise = 0.03 if near else 0.28
        d = np.maximum(t - at, 0.0)
        e += (1.0 - np.exp(-d / rise)) * np.exp(-d / rng.uniform(0.5, 1.1)) * rng.uniform(0.4, 1.0) * np.exp(-i * 0.22)
    x += rumble * e
    if near:
        # Krachen am Anfang: weich, kein Knall zum Erschrecken
        for i in range(5):
            at = 0.02 + i * rng.uniform(0.05, 0.11)
            d = np.maximum(t - at, 0.0)
            c = ring_noise(rng, n, lambda f: hill(f, 120.0, 1500.0 / (1 + i * 0.5), 1) * f ** -0.6)
            x += c * (1.0 - np.exp(-d / 0.012)) * np.exp(-d / 0.16) * 0.55 * 0.8 ** i
    x *= np.minimum(t / 0.01, 1.0) * np.clip((t[-1] - t) / 1.6, 0.0, 1.0) ** 1.5
    return x


SOUNDS = {
    "rain": (rain, 21), "roof": (roof, 22), "wind": (wind, 23),
    "thunder_near": (lambda r: thunder(r, True), 31), "thunder_near_2": (lambda r: thunder(r, True), 32),
    "thunder_far": (lambda r: thunder(r, False), 41), "thunder_far_2": (lambda r: thunder(r, False), 42),
}


def finish(name, x):
    """Pegel setzen: Schleifen nach Lautheit (weich begrenzt), Donner nach Spitze."""
    if name not in LOOPS:
        return x / np.max(np.abs(x)) * CEILING
    x = x - np.mean(x)
    x = x / np.sqrt(np.mean(x * x)) * 10 ** (LOUD[name] / 20)
    x = np.where(np.abs(x) > 0.6, np.sign(x) * (0.6 + 0.29 * np.tanh((np.abs(x) - 0.6) / 0.29)), x)
    return np.concatenate([x, x[:TAIL]])


def write(name, x):
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(np.round(x * 32767).astype("<i2").tobytes())


def check(name):
    with wave.open(os.path.join(OUT, name + ".wav"), "rb") as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32767.0
    db = lambda v: 20 * np.log10(max(v, 1e-9))
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    p = np.abs(np.fft.rfft(x)) ** 2
    centre = f[np.searchsorted(np.cumsum(p), p.sum() * 0.5)]
    line = "%-15s %5.2f s  Spitze %6.2f dB  RMS %6.2f dB  übersteuert %d  Gleichanteil %.5f  Mitte %5.0f Hz" % (
        name, len(x) / RATE, db(np.max(np.abs(x))), db(np.sqrt(np.mean(x * x))), int(np.sum(np.abs(x) >= 0.999)), np.mean(x), centre)
    if name in LOOPS:
        loop, tail = x[:-TAIL], x[-TAIL:]
        step = np.abs(np.diff(loop))
        # Naht: Sprung vom letzten zum ersten Wert im Vergleich zu allen anderen Schritten
        seam = abs(loop[0] - loop[-1])
        w = RATE // 10
        ends = db(np.sqrt(np.mean(loop[-w:] ** 2))) - db(np.sqrt(np.mean(loop[:w] ** 2)))
        line += "  Naht %.4f (99,9 %% der Schritte < %.4f)  Lautheit Ende/Anfang %+.1f dB  Überhang %s" % (
            seam, np.quantile(step, 0.999), ends, "ok" if np.array_equal(tail, loop[:TAIL]) else "FALSCH")
    else:
        line += "  Anfang %.4f  Ende %.4f" % (abs(x[0]), np.max(np.abs(x[-200:])))
    print(line)


args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for sound, (make, start) in SOUNDS.items():
    if "--check" not in args:
        write(sound, finish(sound, make(np.random.default_rng(start))))
    check(sound)
