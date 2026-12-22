"""Klang des Kraftwerks: rechnet fünf Schleifen nach assets/audio/power_station/.

Aufruf (Blender liefert Python mit numpy):
  blender -b --factory-startup -P tools/build_power_station_sound.py

Alles ist periodisch gerechnet (Rauschen im Frequenzbereich, Töne mit ganzen Perioden, Nachhall über das
Schleifenende hinweg), Anfang und Ende passen nahtlos zusammen.
"""
import os
import wave

import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "power_station")
rng = np.random.default_rng(7)


def noise(n, shape):
    """Periodisches Rauschen; shape(f) = Verstärkung je Frequenz."""
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec = shape(np.maximum(f, 1.0)) * np.exp(2j * np.pi * rng.random(f.size))
    spec[0] = 0
    x = np.fft.irfft(spec, n)
    return x / np.abs(x).max()


def tone(n, hz, phase=0.0):
    cycles = max(1, round(hz * n / RATE))
    return np.sin(2 * np.pi * cycles * np.arange(n) / n + phase)


def band(lo, hi, slope=1.0):
    return lambda f: 1 / (1 + (lo / f) ** 4) / (1 + (f / hi) ** 4) / f ** (slope * 0.5)


def room(x, seconds, gain, dark=2500.0):
    """Nachhall als zyklische Faltung mit abklingendem Rauschen."""
    n = x.size
    t = np.arange(n) / RATE
    tail = rng.standard_normal(n) * np.exp(-t * 6.9 / seconds)
    f = np.fft.rfftfreq(n, 1 / RATE)
    wet = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(tail) / (1 + (f / dark) ** 2), n)
    return x + wet / (np.abs(wet).max() + 1e-9) * gain * np.abs(x).max()


def put(x, at, piece):
    i = (int(at * RATE) + np.arange(piece.size)) % x.size
    np.add.at(x, i, piece)


def turbine(n):
    x = np.zeros(n)
    for k, a in ((1, 1.0), (2, 0.8), (3, 0.35), (4, 0.4), (6, 0.22), (8, 0.12), (12, 0.06)):
        x += a * tone(n, 50 * k, rng.random() * 6) * (1 + 0.16 * tone(n, 0.5 * (1 + k % 3), k))
    x += 0.10 * tone(n, 742) * (1 + 0.4 * tone(n, 0.33)) + 0.05 * tone(n, 1187)
    return x / np.abs(x).max() + 0.5 * noise(n, band(90, 900)) + 0.12 * noise(n, band(1500, 5000, 0.4))


def cascade(n):
    a = noise(n, band(250, 3800, 0.7)) * (1 + 0.18 * tone(n, 0.5) + 0.1 * tone(n, 1.17, 1.0))
    return a + 0.5 * noise(n, band(60, 260))


def siren(n):
    """Gutmütige Hupe: zwei Mal „huup“ je Schleife, kein Fliegeralarm."""
    t = np.arange(n) / RATE
    half = n / RATE / 2
    u = (t % half) / half
    f = 285 + 95 * np.clip(u / 0.35, 0, 1) ** 0.7
    env = np.clip(u / 0.06, 0, 1) * np.clip((0.66 - u) / 0.08, 0, 1)
    ph = 2 * np.pi * np.cumsum(f) / RATE
    x = sum(np.sin(ph * k) * a for k, a in ((1, 1.0), (2, 0.55), (3, 0.42), (4, 0.16), (5, 0.14)))
    return room(x * env, 0.9, 0.3, 1800)


def ruin(n):
    x = np.zeros(n)
    for at, hz, a in ((0.6, 1250, 1.0), (2.9, 980, 0.7), (3.25, 1420, 0.35), (5.8, 1130, 0.9), (8.1, 1530, 0.5), (9.0, 1010, 0.6)):
        t = np.arange(int(0.12 * RATE)) / RATE
        put(x, at, a * np.sin(2 * np.pi * (hz * t + hz * 2.2 * t * t)) * np.exp(-t * 42) * np.clip(t / 0.002, 0, 1))
    t = np.arange(int(1.1 * RATE)) / RATE                                  # Blech arbeitet
    put(x, 6.6, 0.22 * np.sin(2 * np.pi * (118 * t + 9 * np.sin(2 * np.pi * 1.7 * t))) * np.sin(np.pi * t / 1.1) ** 2 * (1 + 0.6 * np.sin(2 * np.pi * 31 * t)))
    x = room(x, 2.6, 0.55)
    return x / np.abs(x).max() + 0.22 * noise(n, band(120, 520)) * (1 + 0.5 * tone(n, 0.2) + 0.25 * tone(n, 0.3, 2.0))


def site(n):
    x = np.zeros(n)
    t = np.arange(int(0.16 * RATE)) / RATE
    hit = (np.sin(2 * np.pi * 640 * t) + 0.7 * np.sin(2 * np.pi * 1730 * t) + 0.4 * np.sin(2 * np.pi * 2890 * t)) * np.exp(-t * 34)
    for at, a in ((0.3, 1.0), (0.82, 0.8), (1.36, 0.95), (1.9, 0.7), (5.2, 0.6), (5.66, 0.75), (6.1, 0.65)):
        put(x, at, a * hit * (0.9 + 0.2 * rng.random()))
    m = int(1.5 * RATE)                                                    # Akkuschrauber
    t = np.arange(m) / RATE
    f = 150 + 190 * np.clip(t / 0.25, 0, 1) - 80 * np.clip((t - 1.1) / 0.3, 0, 1)
    ph = 2 * np.pi * np.cumsum(f) / RATE
    put(x, 3.0, 0.24 * (np.sign(np.sin(ph)) * 0.4 + np.sin(2 * ph) + 0.5 * np.sin(5 * ph)) * np.clip(t / 0.05, 0, 1) * np.clip((1.5 - t) / 0.12, 0, 1))
    for i in range(3):                                                     # Rückfahrpiepser des Baggers
        t = np.arange(int(0.22 * RATE)) / RATE
        put(x, 6.7 + i * 0.42, 0.16 * np.sin(2 * np.pi * 1180 * t) * np.sin(np.pi * t / 0.22) ** 0.4)
    x = room(x, 0.7, 0.25)
    return x / np.abs(x).max() + 0.10 * noise(n, band(70, 400))


os.makedirs(OUT, exist_ok=True)
for name, seconds, make, level in (("turbine", 6.0, turbine, 0.20), ("cascade", 6.0, cascade, 0.17), ("siren", 4.0, siren, 0.20), ("ruin", 10.0, ruin, 0.10), ("site", 8.0, site, 0.09)):
    n = int(seconds * RATE)
    x = make(n)
    x = x - x.mean()
    x = np.tanh(x / np.sqrt((x ** 2).mean()) * level * 1.02) if name != "ruin" else x / np.sqrt((x ** 2).mean()) * level
    x = np.clip(x, -0.98, 0.98)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print("KLANG %-8s %4.1f s  rms %.3f  spitze %.2f  naht %.4f" % (name, seconds, np.sqrt((x ** 2).mean()), np.abs(x).max(), abs(x[0] - x[-1])))
