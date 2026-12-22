"""Klang der Gasturbine: rechnet zwei nahtlose Schleifen nach assets/audio/turbine/.

Aufruf (Blender liefert Python mit numpy):
  blender -b --factory-startup -P tools/build_turbine_sound.py

rumble: Abgasstrahl und Haube, tiefes Rauschen mit langsamem Wummern. whine: das Singen der Schaufeln,
ein Bündel leicht verstimmter Teiltöne mit etwas Zischen. Beide werden im Frequenzbereich gerechnet, also
periodisch: Anfang und Ende passen genau zusammen. vehicles/trailer/turbine_sound.gd mischt sie nach Last.
"""
import os
import wave

import numpy as np

RATE = 32000
SECONDS = 4.0
GUARD = 8             # Werte hinter dem Schleifenende: Godots Interpolation liest dort weiter
N = int(RATE * SECONDS)
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "turbine")
rng = np.random.default_rng(19)
F = np.fft.rfftfreq(N, 1.0 / RATE)
T = np.arange(N) / RATE


def noise(shape):
    """Rauschen mit dem gewünschten Spektrum, periodisch über die ganze Schleife."""
    phase = rng.uniform(0, 2 * np.pi, len(F))
    spec = shape(np.maximum(F, 1.0)) * np.exp(1j * phase)
    spec[0] = 0
    x = np.fft.irfft(spec, N)
    return x / np.sqrt(np.mean(x ** 2))


def bell(f, f0, width):
    return np.exp(-0.5 * (np.log2(f / f0) / width) ** 2)


def tone(f0, n=1.0, wobble=0.0, turns=1):
    """Ton mit ganzer Periodenzahl, dessen Tonhöhe turns-mal je Schleife leicht schwankt."""
    cycles = round(f0 * SECONDS)
    return n * np.sin(2 * np.pi * cycles * T / SECONDS + wobble * np.sin(2 * np.pi * turns * T / SECONDS) + rng.uniform(0, 6.28))


def save(name, x, loud):
    x = x / np.sqrt(np.mean(x ** 2)) * 10 ** (loud / 20)
    x = np.tanh(x * 1.1) / 1.1
    x = np.concatenate([x, x[:GUARD]])
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print("KLANG %s %.1f s Spitze %.2f" % (name, SECONDS, np.max(np.abs(x))))


rumble = noise(lambda f: bell(f, 95, 0.9) + 0.35 * bell(f, 320, 0.9) + 0.10 * bell(f, 1100, 1.0))
throb = 1.0 + 0.16 * np.sin(2 * np.pi * 9 * T / SECONDS) + 0.10 * np.sin(2 * np.pi * 23 * T / SECONDS + 1.0)
rumble = rumble * throb + tone(50, 0.55) + tone(100, 0.42, 0.3, 3) + tone(150, 0.16)
save("rumble", rumble, -17.0)

whine = np.zeros(N)
for f0, a in ((612, 0.55), (918, 0.30), (1224, 0.42), (1836, 0.16), (2448, 0.11), (3672, 0.04)):
    for k in range(3):
        whine += tone(f0 * (1 + 0.0021 * (k - 1)), a / 3 ** 0.5, 0.8 * f0 / 612, k + 1)
whine += 0.30 * noise(lambda f: bell(f, 2600, 0.6) + 0.4 * bell(f, 5200, 0.5))
save("whine", whine, -21.0)
