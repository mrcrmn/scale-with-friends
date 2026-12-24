"""Klänge des Wetters: rechnet den Wind nach assets/audio/weather/ (Regen und Donner: cut_sfx.py).

Aufruf (Blender liefert Python mit numpy), --check misst nur die vorhandenen Dateien:
  blender -b --factory-startup -P tools/build_weather_sound.py [-- --check]

Die Schleifen entstehen im Frequenzbereich über genau eine Schleifenlänge und sind deshalb ohne Naht
periodisch. Hinter dem Ende liegen TAIL Werte vom Anfang (für Godots Interpolation, siehe world/weather/weather_sound.gd).
"""
import os
import sys
import wave

import numpy as np

RATE = 44100
TAIL = 64
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "weather")
TAU = 2.0 * np.pi
LOUD = {"wind": -20.0}   # Effektivwert (dBFS)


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


def wind(rng):
    n = int(12.0 * RATE)
    x = ring_noise(rng, n, lambda f: hill(f, 70.0, 420.0, 1) * f ** -0.5) * ring_envelope(rng, n, 5, 0.45) * 0.8
    # Pfeifen um Ecken: schmale Bänder, die nacheinander anschwellen
    for f0, gain in ((260.0, 0.34), (390.0, 0.3), (610.0, 0.17)):
        x += ring_noise(rng, n, lambda f: np.exp(-((np.log(f / f0)) / 0.11) ** 2)) * np.maximum(ring_envelope(rng, n, 4, 1.0) - 0.4, 0.0) ** 2 * gain
    return x


SOUNDS = {"wind": (wind, 23)}


def finish(name, x):
    """Pegel setzen, Spitzen weich begrenzen."""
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
    loop, tail = x[:-TAIL], x[-TAIL:]
    step = np.abs(np.diff(loop))
    # Naht: Sprung vom letzten zum ersten Wert im Vergleich zu allen anderen Schritten
    seam = abs(loop[0] - loop[-1])
    w = RATE // 10
    ends = db(np.sqrt(np.mean(loop[-w:] ** 2))) - db(np.sqrt(np.mean(loop[:w] ** 2)))
    line += "  Naht %.4f (99,9 %% der Schritte < %.4f)  Lautheit Ende/Anfang %+.1f dB  Überhang %s" % (
        seam, np.quantile(step, 0.999), ends, "ok" if np.array_equal(tail, loop[:TAIL]) else "FALSCH")
    print(line)


args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for sound, (make, start) in SOUNDS.items():
    if "--check" not in args:
        write(sound, finish(sound, make(np.random.default_rng(start))))
    check(sound)
