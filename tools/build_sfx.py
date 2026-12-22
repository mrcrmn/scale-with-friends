"""Geräusche des Spiels: rechnet kurze WAV-Dateien nach assets/audio/ (Namen wie in core/sfx.gd).

Aufruf (Blender liefert Python mit numpy), --only für einzelne Namen, --check für die Messwerte:
  blender -b --factory-startup -P tools/build_sfx.py -- [--only boing,coin] [--check <ordner>]

Bausteine: angeschlagene Körper als Summe gedämpfter Eigenschwingungen (Metall, Holz, Münzen, Glocken),
gefiltertes Rauschen für Luft und Reibung, viele kleine Körner für Pappe, Kies und Konfetti, dazu
gleitende Töne für alles Gummiartige. Jede Variante hat ihren eigenen Startwert und etwas andere Maße.
--check schreibt Lautheit, Spitze, Anfang und Ende jeder Datei sowie Spektrogramme als PNG.
"""
import os
import struct
import sys
import zlib

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
CEILING = 0.89        # höchster Ausschlag (−1 dBFS)
WINDOW = 0.05         # s, Fenster für die Lautheit kurzer Geräusche
TAU = 2.0 * np.pi


# ---------------------------------------------------------------------------
# Bausteine
# ---------------------------------------------------------------------------

def clock(length):
    return np.arange(int(length * RATE)) / RATE


def noise(rng, n):
    return rng.standard_normal(n)


def shape(x, response):
    """Filtert im Frequenzbereich (mit Auslauf, damit nichts vom Ende an den Anfang rutscht)."""
    n = len(x)
    size = 2 * n
    f = np.fft.rfftfreq(size, 1.0 / RATE)
    return np.fft.irfft(np.fft.rfft(x, size) * response(f), size)[:n]


def lowpass(x, fc, order=2):
    return shape(x, lambda f: 1.0 / (1.0 + 1j * f / fc) ** order)


def highpass(x, fc, order=2):
    return shape(x, lambda f: ((1j * f / fc) / (1.0 + 1j * f / fc)) ** order)


def band(x, lo, hi, order=2):
    return highpass(lowpass(x, hi, order), lo, order)


def unit(x):
    return x / (np.max(np.abs(x)) + 1e-12)


def rms(x):
    return x / (np.sqrt(np.mean(x ** 2)) + 1e-12)


def decay(t, tau, attack=0.0008):
    return np.exp(-np.maximum(t, 0.0) / tau) * np.clip(t / attack, 0.0, 1.0) * (t >= 0.0)


def tone(freq, phase=0.0):
    """Sinus mit gleitender Frequenz (Hz je Abtastwert)."""
    return np.sin(TAU * np.cumsum(freq) / RATE + phase)


def modes(t, freqs, taus, gains, rng=None, spread=0.0):
    """Angeschlagener Körper: Summe gedämpfter Eigenschwingungen."""
    x = np.zeros(len(t))
    for i, f in enumerate(freqs):
        g = gains[i % len(gains)]
        tau = taus[i % len(taus)]
        if rng is not None and spread > 0.0:
            f = f * (1.0 + rng.uniform(-spread, spread))
            g = g * rng.uniform(0.7, 1.3)
        phase = 0.0 if rng is None else rng.uniform(0.0, 0.6)
        x += g * np.sin(TAU * f * np.maximum(t, 0.0) + phase) * decay(t, tau)
    return x


def thump(t, f0, f1, tau, drop=0.02):
    """Dumpfer Schlag, dessen Ton in drop Sekunden von f0 auf f1 fällt."""
    u = np.maximum(t, 0.0)
    f = f1 + (f0 - f1) * np.exp(-u / drop)
    return tone(np.where(t >= 0.0, f, 0.0)) * decay(t, tau, 0.0015)


def grains(rng, n, count, length, lo, hi, density=None, gain=None):
    """Viele kurze Rauschkörner. density: Lage 0..1 je Korn, gain: Stärke nach der Lage."""
    x = np.zeros(n)
    src = band(noise(rng, n + RATE // 10), lo, hi)
    where = rng.uniform(0.0, 1.0, count) if density is None else density(rng, count)
    for p in where:
        size = max(int(length * RATE * rng.uniform(0.4, 1.6)), 24)
        at = int(p * (n - size - 1))
        if at < 0:
            continue
        s = rng.integers(0, len(src) - size)
        g = rng.uniform(0.25, 1.0) * (1.0 if gain is None else gain(p))
        u = np.arange(size) / size
        x[at:at + size] += g * src[s:s + size] * np.exp(-u * 5.0) * np.clip(u * 12.0, 0.0, 1.0)
    return x


def sweep_noise(rng, n, centre, width=0.55, bands=28):
    """Rauschen, dessen Schwerpunkt wandert (centre: Hz je Abtastwert, width in Oktaven)."""
    x = np.zeros(n)
    c = np.log2(centre)
    for f0 in np.geomspace(90.0, 14000.0, bands):
        w = np.exp(-0.5 * ((np.log2(f0) - c) / width) ** 2)
        if np.max(w) < 0.01:
            continue
        x += rms(band(noise(rng, n), f0 / 1.12, f0 * 1.12, 2)) * w
    return x


def room(rng, x, length=0.25, wet=0.12, bright=5000.0, extra=0.0):
    """Kleiner Raum: Faltung mit abklingendem Rauschen. extra: Sekunden Nachhall anhängen."""
    pad = np.concatenate([x, np.zeros(int(extra * RATE))])
    m = int(length * RATE)
    u = np.arange(m) / RATE
    ir = lowpass(noise(rng, m), bright, 1) * np.exp(-u * 6.9 / length)
    ir[:int(0.004 * RATE)] = 0.0
    ir /= np.sqrt(np.sum(ir ** 2))
    size = len(pad) + m
    y = np.fft.irfft(np.fft.rfft(pad, size) * np.fft.rfft(ir, size), size)[:len(pad)]
    return pad + wet * y


def drive(x, amount):
    """Weiche Sättigung: mehr Obertöne und Druck."""
    return np.tanh(unit(x) * amount) / np.tanh(amount)


def add(x, y, at=0.0, gain=1.0):
    """y ab Sekunde at in x einmischen."""
    i = int(at * RATE)
    m = min(len(y), len(x) - i)
    if m > 0:
        x[i:i + m] += gain * y[:m]
    return x


NOTES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(name):
    """„C5“, „F#4“ → Frequenz."""
    step = NOTES[name[0]] + (1 if "#" in name else 0) - (1 if name[1:2] == "b" else 0)
    return 440.0 * 2.0 ** ((step - 9) / 12.0 + int(name[-1]) - 4)


# ---------------------------------------------------------------------------
# Instrumente der Fanfaren: Spielzeugbläser, Glockenspiel, Pauke, Becken
# ---------------------------------------------------------------------------

def brass(rng, f, length, power=1.0):
    t = clock(length)
    vib = 1.0 + 0.004 * np.sin(TAU * 5.4 * t) * np.clip(t * 5.0 - 0.6, 0.0, 1.0)
    scoop = 1.0 - 0.03 * np.exp(-t * 45.0)
    x = np.zeros(len(t))
    for det, g in ((1.0, 1.0), (1.004, 0.6), (0.9965, 0.6)):
        ph = np.cumsum(f * det * vib * scoop) / RATE
        for k in range(1, 13):
            if f * k > 9000.0:
                break
            # Obertöne kommen erst mit dem Druck: das macht den Ansatz blechern
            bloom = np.clip(t / (0.008 + 0.004 * k), 0.0, 1.0) * np.exp(-0.16 * k * (1.2 - power * 0.5))
            x += g * bloom / k ** 0.55 * np.sin(TAU * k * ph + k * 0.7)
    end = np.clip((length - t) / 0.06, 0.0, 1.0)
    return rms(x) * (0.75 + 0.25 * np.exp(-t * 9.0)) * end * np.clip(t / 0.007, 0.0, 1.0)


def ring_out(x, length=0.12):
    """Ausklingende Note weich beenden, sonst knackst es dort, wo ihr Puffer aufhört."""
    b = min(int(length * RATE), len(x))
    x[-b:] *= 0.5 + 0.5 * np.cos(np.linspace(0.0, np.pi, b))
    return x


def glock(f, length=0.9):
    t = clock(length)
    return ring_out(modes(t, [f, f * 2.756, f * 5.404], [0.34, 0.11, 0.035], [1.0, 0.32, 0.16]), 0.45 * length)


def marimba(f, length=0.45):
    t = clock(length)
    return ring_out(modes(t, [f, f * 3.93, f * 9.2], [0.13, 0.035, 0.012], [1.0, 0.35, 0.12]))


def toy(f, shine=0.5):
    """Marimba mit einem Hauch Glockenspiel eine Oktave darüber."""
    x = marimba(f, 0.5)
    return add(x, glock(f * 2.0, 0.45), 0.0, shine)


def timpani(rng, f, length=0.8):
    t = clock(length)
    x = thump(t, f * 1.35, f, 0.26, 0.03) + 0.4 * modes(t, [f * 1.5, f * 1.98, f * 2.44], [0.16, 0.12, 0.08], [1.0, 0.7, 0.5])
    return ring_out(x + 0.25 * band(noise(rng, len(t)), 200.0, 1800.0) * decay(t, 0.012), 0.3 * length)


def cymbal(rng, length=1.4, tau=0.42):
    t = clock(length)
    x = band(noise(rng, len(t)), 3500.0, 12000.0) * decay(t, tau, 0.002)
    x += 0.35 * modes(t, rng.uniform(2400.0, 9000.0, 24), [tau * 0.7], [0.25])
    return ring_out(rms(x) * 0.5, 0.4 * length)


def score(rng, length, parts):
    """Noten zusammensetzen: [(Sekunde, Klang, Stärke)]."""
    x = np.zeros(int(length * RATE))
    for at, y, g in parts:
        add(x, y, at, g)
    return x


# ---------------------------------------------------------------------------
# Geräusche. Jede Funktion bekommt den Zufall und die Nummer der Variante.
# ---------------------------------------------------------------------------

def step_hard(rng, v):
    """Gummifuß auf Beton: kurzer dumpfer Tapp mit leichtem Quietschen."""
    t = clock(0.11)
    k = rng.uniform(0.92, 1.1)
    x = thump(t, 210.0 * k, 105.0 * k, 0.022, 0.01)
    x += 0.5 * band(noise(rng, len(t)), 700.0, 3200.0) * decay(t, 0.007)
    x += 0.18 * tone((620.0 + 500.0 * t / 0.11) * k) * decay(t - 0.008, 0.012)
    return room(rng, x, 0.09, 0.15)


def step_grass(rng, v):
    """Gras: weicher Druck, darüber raschelnde Halme."""
    t = clock(0.16)
    x = 0.55 * thump(t, 130.0, 80.0, 0.02)
    x += 0.8 * grains(rng, len(t), 46, 0.012, 1500.0, 7500.0, lambda r, n: r.beta(1.6, 3.2, n))
    return x


def step_sand(rng, v):
    """Kies und Sand: knirschende Körner."""
    t = clock(0.17)
    x = 0.45 * thump(t, 140.0, 85.0, 0.018)
    x += grains(rng, len(t), 34, 0.006, 900.0, 5200.0, lambda r, n: r.beta(1.4, 2.6, n))
    x += 0.35 * grains(rng, len(t), 9, 0.004, 2500.0, 8000.0, lambda r, n: r.beta(1.4, 2.6, n))
    return x


def boing(rng, v):
    """Sprungfeder aus Gummi: Ton schnellt hoch und wabbelt aus."""
    t = clock(0.34)
    k = [1.0, 1.09, 0.93][v]
    f = 165.0 * k * (1.0 + 1.0 * (1.0 - np.exp(-t * 16.0))) * (1.0 + 0.16 * np.sin(TAU * 21.0 * t) * np.exp(-t * 7.0))
    x = tone(f) + 0.45 * tone(f * 2.0, 0.4) + 0.22 * tone(f * 3.0, 1.1) + 0.1 * tone(f * 5.0)
    x *= decay(t, 0.095, 0.003) * (1.0 + 0.35 * np.sin(TAU * 21.0 * t + 0.8) * np.exp(-t * 5.0))
    x += 0.2 * thump(t, 190.0, 90.0, 0.02)
    return drive(x, 1.4)


def squeak(rng, v):
    """Quietscheente: hoher, leicht heiserer Ton, der überschnappt."""
    t = clock(0.27)
    k = [1.0, 1.16, 0.88][v]
    u = t / t[-1]
    f = 720.0 * k * (1.0 + 0.55 * np.sin(np.pi * u ** 0.7)) * (1.0 + 0.012 * np.cumsum(noise(rng, len(t))) / 60.0)
    x = sum(tone(f * n, n * 0.6) / n ** 0.8 for n in range(1, 9))
    x = shape(x, lambda q: 0.25 + 1.6 / (1.0 + ((q - 1700.0 * k) / 620.0) ** 2) + 0.7 / (1.0 + ((q - 3400.0) / 800.0) ** 2))
    x += 0.35 * rms(x) * band(noise(rng, len(t)), 1500.0, 6000.0) * 0.5
    x *= np.clip(t / 0.008, 0.0, 1.0) * np.clip((t[-1] - t) / 0.09, 0.0, 1.0) ** 1.3
    return lowpass(x, 7500.0)


def whoosh(rng, v):
    """Etwas fliegt vorbei: Rauschen steigt an und fällt wieder."""
    t = clock([0.3, 0.26, 0.36][v])
    u = t / t[-1]
    centre = [420.0, 560.0, 340.0][v] * 2.0 ** (2.3 * np.sin(np.pi * u ** 0.8))
    return sweep_noise(rng, len(t), centre, 0.6) * np.sin(np.pi * u ** 0.75) ** 1.7


def drill(rng, v):
    """Akkuschrauber: Motor läuft hoch, das Getriebe singt, am Ende ratscht die Kupplung."""
    length = [0.52, 0.46][v]
    t = clock(length)
    speed = (1.0 - np.exp(-t * 26.0)) * (1.0 - 0.18 * np.clip((t - length + 0.17) / 0.1, 0.0, 1.0))
    f = 235.0 * [1.0, 1.08][v] * speed + 12.0
    motor = sum(tone(f * n, n * 1.3) / n ** 0.9 for n in range(1, 11))
    whine = tone(f * 9.27) * 0.5 + tone(f * 13.9) * 0.28
    x = rms(motor) * 0.6 + rms(whine) * 0.3 * speed + 0.22 * rms(band(noise(rng, len(t)), 1200.0, 7000.0)) * speed
    x *= 1.0 + 0.16 * np.sin(TAU * 27.0 * t)
    x *= np.clip(t / 0.012, 0.0, 1.0) * np.clip((length - 0.02 - t) / 0.05, 0.0, 1.0)
    for i in range(6):
        u = t - (length - 0.15 + i * 0.021)
        x += 1.5 * modes(u, [1350.0, 2480.0, 3900.0], [0.004, 0.003, 0.002], [1.0, 0.7, 0.5]) + 1.0 * thump(u, 320.0, 210.0, 0.005)
    return lowpass(x, 9000.0, 1)


def cut(rng, v):
    """Messer durchs Klebeband: ruckelndes Reißen, das heller wird."""
    t = clock([0.24, 0.21, 0.27][v])
    u = t / t[-1]
    rate = [82.0, 96.0, 74.0][v] * (1.0 + 0.7 * u)
    saw = (np.cumsum(rate) / RATE) % 1.0
    x = sweep_noise(rng, len(t), 2400.0 + 3600.0 * u, 0.7) * (0.25 + 0.75 * (1.0 - saw) ** 2.2)
    x += 0.4 * band(noise(rng, len(t)), 500.0, 1400.0) * (1.0 - saw) ** 4
    return x * np.clip(t / 0.01, 0.0, 1.0) * np.clip((t[-1] - t) / 0.05, 0.0, 1.0)


def honk(rng, v):
    """Zweiklang-Hupe eines braven Lieferwagens."""
    t = clock(0.46)
    x = np.zeros(len(t))
    for f0, g in ((415.0, 1.0), (523.0, 0.9)):
        f = f0 * (1.0 - 0.05 * np.exp(-t * 60.0)) * (1.0 + 0.0015 * np.sin(TAU * 33.0 * t))
        x += g * sum(tone(f * n, n * n * 0.35) / n ** 0.75 for n in range(1, 16))
    x = shape(x, lambda q: 0.35 + 1.3 / (1.0 + ((q - 1500.0) / 900.0) ** 2) + 0.8 / (1.0 + ((q - 2900.0) / 700.0) ** 2))
    x = drive(x, 1.8) * np.clip(t / 0.012, 0.0, 1.0) * np.clip((0.4 - t) / 0.03, 0.0, 1.0)
    return room(rng, x, 0.22, 0.18)


def bell(rng, v):
    """Türklingel: zwei Klangstäbe, Ding-Dong."""
    x = np.zeros(int(1.05 * RATE))
    t = clock(1.05)
    for at, f in ((0.0, hz("E5")), (0.36, hz("C5"))):
        u = t - at
        x += modes(u, [f, f * 2.756, f * 5.404, f * 1.003], [0.3, 0.1, 0.03, 0.3], [1.0, 0.3, 0.14, 0.5])
        x += 0.12 * band(noise(rng, len(t)), 1800.0, 6000.0) * decay(u, 0.004)
    return room(rng, x, 0.4, 0.12)


def hum(rng, v):
    """Serverlüfter als nahtlose Schleife: Luftrauschen, Schaufelton und etwas Netzbrummen."""
    n = int(1.2 * RATE)
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    spec = (rng.standard_normal(len(f)) + 1j * rng.standard_normal(len(f))) \
        / (1.0 + (f / 520.0) ** 1.6) * (f / (f + 90.0)) / (1.0 + (f / 7000.0) ** 6)
    x = rms(np.fft.irfft(spec, n))
    t = np.arange(n) / RATE
    # Ganze Schwingungen je Schleife, sonst knackt die Naht
    for f0, g in ((100.0, 0.16), (200.0, 0.1), (315.0, 0.26), (320.0, 0.2), (630.0, 0.12), (945.0, 0.05)):
        k = round(f0 * n / RATE)
        x += g * np.sin(TAU * k * t * RATE / n + rng.uniform(0, TAU))
    return x


def set_light(rng, v):
    """Karton abgesetzt: hohler, papierner Plopp."""
    t = clock(0.2)
    k = [1.0, 1.14, 0.9][v]
    x = thump(t, 260.0 * k, 165.0 * k, 0.03, 0.012)
    x += 0.4 * modes(t, [236.0 * k, 412.0 * k, 655.0 * k], [0.035, 0.022, 0.014], [1.0, 0.6, 0.4])
    x += 0.5 * band(noise(rng, len(t)), 500.0, 2600.0) * decay(t, 0.012)
    x += 0.25 * grains(rng, len(t), 12, 0.006, 1500.0, 5000.0, lambda r, n: r.beta(1.2, 4.0, n))
    return x


def set_heavy(rng, v):
    """Schwere Kiste abgesetzt: tiefer Schlag, Boden und Inhalt klappern nach."""
    t = clock(0.36)
    k = [1.0, 0.9, 1.1][v]
    x = 1.25 * thump(t, 135.0 * k, 52.0 * k, 0.075, 0.022)
    x += 0.5 * band(noise(rng, len(t)), 250.0, 1700.0) * decay(t, 0.02)
    x += 0.32 * modes(t, [178.0 * k, 296.0 * k, 503.0 * k, 742.0 * k], [0.05, 0.035, 0.02, 0.014], [1.0, 0.8, 0.5, 0.35], rng, 0.05)
    for at in (0.055 + 0.01 * v, 0.1 + 0.013 * v):
        u = t - at
        x += 0.16 * modes(u, [1150.0, 1980.0, 3120.0], [0.012, 0.009, 0.006], [1.0, 0.7, 0.5], rng, 0.08)
        x += 0.22 * thump(u, 160.0, 90.0, 0.018)
    return drive(room(rng, x, 0.2, 0.14, 2500.0), 1.7)


def screw(rng, v):
    """Schraube sitzt: Kupplung knackt dreimal, dann ein helles, sattes Ping."""
    t = clock(0.4)
    x = np.zeros(len(t))
    for i, at in enumerate((0.0, 0.024, 0.048)):
        u = t - at
        x += (0.5 + 0.25 * i) * (modes(u, [1500.0, 2650.0, 4300.0], [0.005, 0.004, 0.003], [1.0, 0.7, 0.5], rng, 0.04)
                                 + 0.8 * thump(u, 330.0, 190.0, 0.008))
    u = t - 0.07
    x += 0.9 * thump(u, 240.0, 130.0, 0.03, 0.01)
    f = hz("C6")
    x += 0.62 * modes(u, [f, f * 2.0, f * 3.01, f * 5.4], [0.11, 0.07, 0.035, 0.012], [1.0, 0.45, 0.25, 0.2])
    x += 0.2 * band(noise(rng, len(t)), 2500.0, 9000.0) * decay(u, 0.006)
    return x


def latch(rng, v):
    """Server rastet ein: Schienen gleiten, dann ein zweistufiges Ka-Tschack."""
    t = clock(0.44)
    slide = np.clip(t / 0.09, 0.0, 1.0) * (t < 0.1)
    x = 0.22 * rms(sweep_noise(rng, len(t), 1500.0 + 12000.0 * np.minimum(t, 0.11), 0.5)) * slide
    for at, g, k in ((0.1, 0.65, 1.12), (0.165, 1.0, 0.94 + 0.05 * v)):
        u = t - at
        x += g * (1.1 * thump(u, 230.0 * k, 88.0 * k, 0.045, 0.014)
                  + 0.55 * modes(u, [415.0 * k, 690.0 * k, 1130.0 * k, 1840.0 * k, 2790.0 * k], [0.04, 0.035, 0.026, 0.016, 0.01],
                                 [1.0, 0.8, 0.7, 0.5, 0.4], rng, 0.03)
                  + 0.5 * band(noise(rng, len(t)), 900.0, 5500.0) * decay(u, 0.007))
    return drive(room(rng, x, 0.2, 0.13), 1.6)


def gpu_in(rng, v):
    """Karte klickt in den Steckplatz: Druck, dann der helle Riegel."""
    t = clock(0.26)
    x = np.zeros(len(t))
    for at, g, k in ((0.0, 0.6, 0.8), (0.062, 1.0, 1.0 + 0.06 * v)):
        u = t - at
        x += g * (0.8 * thump(u, 420.0 * k, 260.0 * k, 0.016, 0.006)
                  + 0.8 * modes(u, [1720.0 * k, 2680.0 * k, 4100.0 * k], [0.011, 0.008, 0.005], [1.0, 0.7, 0.5], rng, 0.03)
                  + 0.35 * band(noise(rng, len(t)), 2000.0, 9000.0) * decay(u, 0.004))
    return room(rng, x, 0.1, 0.12)


def spin_up(rng, v):
    """Hochfahren: Relais, Lüfter ziehen an, am Ende zwei freundliche Töne."""
    t = clock(1.25)
    u = np.clip(t / 0.95, 0.0, 1.0)
    f = 55.0 + 640.0 * u ** 1.7
    fan = tone(f) + 0.5 * tone(f * 2.0) + 0.25 * tone(f * 3.02)
    x = 0.42 * rms(fan) * np.sin(np.pi * np.clip(t / 1.2, 0.0, 1.0)) ** 0.8
    x += 0.4 * rms(sweep_noise(rng, len(t), 260.0 + 2300.0 * u ** 1.4, 0.7)) * np.sin(np.pi * np.clip(t / 1.22, 0.0, 1.0))
    x += 1.6 * modes(t, [980.0, 1730.0], [0.008, 0.006], [1.0, 0.7]) + 1.4 * thump(t, 260.0, 120.0, 0.02)
    add(x, toy(hz("E5")), 0.66, 1.1)
    add(x, toy(hz("B5")), 0.78, 1.3)
    return x


def rack_part(rng, v):
    """Metallstrebe schlägt an: klares Klonk, passt in Tonleitern (Tonhöhe kommt aus dem Spiel)."""
    t = clock(0.26)
    f = 392.0
    ratios = [1.0, 2.756, 5.404, 8.933]
    x = modes(t, [f * r for r in ratios], [0.09, 0.055, 0.028, 0.012], [1.0, 0.75, 0.45, 0.25], rng, 0.012 * (v + 1))
    x += 1.1 * thump(t, 260.0, 110.0, 0.03, 0.012)
    x += 0.35 * band(noise(rng, len(t)), 1200.0, 6000.0) * decay(t, 0.006)
    return room(rng, x, 0.18, 0.12)


def crate_open(rng, v):
    """Kiste platzt auf: Pappe reißt, dann Plopp und ein Schwall Luft."""
    t = clock([0.54, 0.5, 0.58][v])
    rip = 0.2
    n = int(rip * RATE)
    x = np.zeros(len(t))
    u = np.arange(n) / n
    tear = grains(rng, n, 90, 0.005, 900.0, 7000.0, lambda r, c: r.beta(2.4, 1.4, c)) \
        + 0.5 * sweep_noise(rng, n, 700.0 * 2.0 ** (2.4 * u), 0.6) * u
    add(x, unit(tear) * np.clip(u * 4.0, 0.0, 1.0), 0.0, 0.62)
    at = rip - 0.012
    w = np.maximum(t - at, 0.0)
    plop = tone(np.where(t >= at, 250.0 + 820.0 * np.clip(w / 0.045, 0.0, 1.0) ** 1.3, 0.0)) * decay(t - at, 0.032, 0.002)
    x += 1.25 * plop + 1.0 * thump(t - at, 190.0, 72.0, 0.055, 0.02)
    x += 0.4 * band(noise(rng, len(t)), 500.0, 4000.0) * decay(t - at, 0.03)
    x += 0.35 * grains(rng, len(t), 26, 0.009, 1200.0, 6000.0, lambda r, c: 0.4 + 0.6 * r.beta(1.0, 2.6, c), lambda p: 1.2 - p)
    return room(rng, x, 0.2, 0.12)


def coin(rng, v):
    """Münze: zwei kurze Anschläge, süßer Klingelton (Grundton B6, für Tonleitern)."""
    t = clock(0.32)
    f = hz("B6") * [1.0, 1.003, 0.997, 1.0][v]
    x = np.zeros(len(t))
    for at, g, k in ((0.0, 0.55, 1.0), (0.042 + 0.006 * v, 1.0, 1.3348)):
        u = t - at
        x += g * modes(u, [f * k, f * k * 1.51, f * k * 2.42, f * k * 3.33], [0.085, 0.05, 0.03, 0.016], [1.0, 0.4, 0.35, 0.2], rng, 0.006)
        x += g * 0.18 * band(noise(rng, len(t)), 4000.0, 12000.0) * decay(u, 0.003)
    return x


def cash_big(rng, v):
    """Registrierkasse: Hebel, Schublade, zwei Glocken und klimpernde Münzen."""
    t = clock(1.0)
    x = np.zeros(len(t))
    for at, g in ((0.0, 0.7), (0.075, 1.0)):
        u = t - at
        x += g * (0.9 * thump(u, 230.0, 120.0, 0.03) + 0.5 * modes(u, [820.0, 1490.0, 2350.0], [0.018, 0.012, 0.008], [1.0, 0.8, 0.5], rng, 0.05)
                  + 0.5 * band(noise(rng, len(t)), 800.0, 5000.0) * decay(u, 0.014))
    for f, at, g in ((hz("E6"), 0.13, 1.0), (hz("A6"), 0.17, 0.85)):
        add(x, glock(f, 0.8), at, 0.75 * g)
    for i in range(11):
        at = 0.22 + 0.4 * (i / 11.0) ** 1.2 + rng.uniform(-0.012, 0.012)
        f = rng.choice([hz("B6"), hz("E7"), hz("C#7"), hz("F#7")]) * rng.uniform(0.99, 1.01)
        x += rng.uniform(0.12, 0.3) * modes(t - at, [f, f * 1.51, f * 2.42], [0.05, 0.03, 0.018], [1.0, 0.45, 0.35])
    return x


def stamp(rng, v):
    """Stempel: satter Schlag auf Papier und Tisch."""
    t = clock(0.26)
    k = [1.0, 0.92][v]
    x = 1.2 * thump(t, 200.0 * k, 78.0 * k, 0.045, 0.014)
    x += 0.6 * band(noise(rng, len(t)), 400.0, 3500.0) * decay(t, 0.011)
    x += 0.3 * modes(t, [318.0 * k, 540.0 * k, 905.0 * k], [0.03, 0.02, 0.012], [1.0, 0.7, 0.4])
    x += 0.16 * grains(rng, len(t), 10, 0.01, 2500.0, 9000.0, lambda r, n: 0.3 + 0.5 * r.beta(1.2, 2.0, n))
    return drive(x, 1.6)


def fanfare(rng, v):
    """Kleiner Erfolg: vier Töne hinauf, Spielzeugbläser und Glockenspiel."""
    parts = []
    for i, n in enumerate(("G4", "C5", "E5", "G5")):
        at = i * 0.085
        long = 0.55 if i == 3 else 0.11
        parts += [(at, brass(rng, hz(n), long, 0.8), 0.5), (at, marimba(hz(n) * 2.0), 0.7), (at, glock(hz(n) * 2.0, 0.7), 0.4)]
    for n in ("C5", "E5"):
        parts.append((0.255, brass(rng, hz(n), 0.55, 0.6), 0.28))
    return room(rng, score(rng, 0.98, parts), 0.4, 0.14)


def fanfare_big(rng, v):
    """Meilenstein: Ta-ta-ta-taaa mit Pauke und Becken."""
    parts = []
    for i, at in enumerate((0.0, 0.13, 0.26)):
        parts += [(at, brass(rng, hz("G4"), 0.12), 0.55), (at, brass(rng, hz("C4"), 0.12), 0.4), (at, timpani(rng, hz("G2"), 0.3), 0.7)]
    for n, g in (("C4", 0.45), ("G4", 0.42), ("C5", 0.5), ("E5", 0.5), ("G5", 0.42)):
        parts.append((0.42, brass(rng, hz(n), 1.05), g))
    parts += [(0.42, timpani(rng, hz("C2") * 1.5, 0.9), 1.0), (0.42, cymbal(rng, 1.35, 0.36), 0.55)]
    for i, n in enumerate(("C6", "E6", "G6", "C7")):
        parts.append((0.5 + i * 0.075, glock(hz(n), 0.8), 0.34))
    return drive(room(rng, score(rng, 1.8, parts), 0.6, 0.16), 1.25)


def fanfare_huge(rng, v):
    """Ganz großer Moment: Trommelwirbel, F–G–C in Bläsern, Becken, Glockenlauf, zweiter Schlag."""
    parts = []
    for i in range(9):
        parts.append((i * 0.042, timpani(rng, hz("G2"), 0.2), 0.22 + 0.06 * i))
    chords = [(0.4, 0.26, ("F3", "C4", "A4", "C5", "F5")), (0.68, 0.26, ("G3", "D4", "B4", "D5", "G5")),
              (0.97, 1.75, ("C3", "G3", "E4", "G4", "C5", "E5", "G5", "C6"))]
    for at, length, names in chords:
        for i, n in enumerate(names):
            parts.append((at, brass(rng, hz(n), length), 0.46 - 0.02 * i))
        parts.append((at, timpani(rng, hz(names[0]) * (1.0 if hz(names[0]) < 170 else 0.5), 0.8), 1.0))
    parts += [(0.97, cymbal(rng, 1.8, 0.5), 0.75), (1.75, timpani(rng, hz("G2"), 0.4), 0.5), (1.88, timpani(rng, hz("G2"), 0.4), 0.6),
              (2.02, timpani(rng, hz("C3") * 0.5, 0.9), 1.0), (2.02, cymbal(rng, 0.95, 0.3), 0.55)]
    for i, n in enumerate(("G5", "C6", "E6", "G6", "C7", "E7", "G7")):
        parts.append((1.08 + i * 0.066, glock(hz(n), 0.9), 0.32))
    return drive(room(rng, score(rng, 2.8, parts), 0.8, 0.18), 1.3)


def confetti(rng, v):
    """Konfettikanone: Knall, Schwall Luft, dann rieselt Papier."""
    t = clock(0.62)
    x = 1.3 * thump(t, 340.0, 85.0, 0.035, 0.012) + 1.1 * band(noise(rng, len(t)), 300.0, 6000.0) * decay(t, 0.016)
    x += 0.5 * band(noise(rng, len(t)), 700.0, 3500.0) * decay(t - 0.01, 0.07, 0.01)
    x += 0.42 * grains(rng, len(t), 85, 0.012, 2500.0, 10000.0, lambda r, n: 0.06 + 0.9 * r.beta(1.2, 2.4, n), lambda p: 1.1 - p)
    return drive(room(rng, x, 0.25, 0.12), 1.5)


def zap(rng, v):
    """Funkenschlag: harter Knacks, dann reißt der Lichtbogen immer wieder ab."""
    t = clock([0.46, 0.4][v])
    x = 1.6 * band(noise(rng, len(t)), 700.0, 11000.0) * decay(t, 0.007) + 1.1 * thump(t, 260.0, 60.0, 0.05, 0.02)
    gate = np.repeat(rng.uniform(0.0, 1.0, 64) > 0.5, len(t) // 64 + 1)[:len(t)]
    gate = np.convolve(gate.astype(float), np.ones(40) / 40.0, "same")
    buzz = sum(tone(np.full(len(t), 100.0 * n), n * 0.9) / n ** 0.35 for n in range(1, 40))
    x += 0.62 * rms(highpass(buzz, 900.0)) * gate * np.exp(-t * 8.0)
    x += 0.5 * rms(band(noise(rng, len(t)), 2500.0, 12000.0)) * gate * np.exp(-t * 9.0)
    return drive(x, 1.4)


def power_down(rng, v):
    """Alles geht aus: Ton und Lüfter sacken ab."""
    t = clock(0.85)
    f = 34.0 + 300.0 * np.exp(-t * 4.2)
    x = rms(sum(tone(f * n, n * 0.5) / n for n in range(1, 9))) * np.exp(-t * 2.6)
    x += 0.4 * rms(sweep_noise(rng, len(t), 160.0 + 2600.0 * np.exp(-t * 4.5), 0.6)) * np.exp(-t * 3.6)
    x += 1.0 * thump(t, 200.0, 70.0, 0.05)
    return x * np.clip((0.85 - t) / 0.2, 0.0, 1.0)


def power_up(rng, v):
    """Strom ist wieder da: Hebel rastet, Ton zieht hoch, Akkord."""
    t = clock(0.8)
    x = 1.3 * thump(t, 260.0, 100.0, 0.035) + 0.8 * modes(t, [640.0, 1190.0, 2050.0], [0.02, 0.014, 0.009], [1.0, 0.7, 0.5])
    f = 90.0 + 520.0 * np.clip(t / 0.3, 0.0, 1.0) ** 1.6
    x += 0.42 * rms(tone(f) + 0.4 * tone(f * 2.0)) * np.clip(t / 0.03, 0.0, 1.0) * np.clip((0.36 - t) / 0.1, 0.0, 1.0)
    for i, n in enumerate(("C5", "G5", "C6")):
        add(x, toy(hz(n), 0.4), 0.3 + i * 0.05, 0.8)
    return x


def crash(rng, v):
    """Blech trifft Wand: Wucht, knüllendes Blech, Kleinteile."""
    t = clock([0.62, 0.54][v])
    x = 1.4 * thump(t, 150.0, 44.0, 0.085, 0.025)
    sheet = rng.uniform(170.0, 3600.0, 34)
    x += 0.5 * unit(modes(t, sheet, 0.02 + 0.09 * (300.0 / (sheet + 300.0)), 1.0 / np.sqrt(sheet / 170.0), rng, 0.02))
    x += 0.8 * band(noise(rng, len(t)), 300.0, 5000.0) * decay(t, 0.03)
    for i in range(7):
        at = 0.02 + 0.24 * rng.beta(1.0, 2.0)
        k = rng.uniform(0.7, 1.5)
        x += rng.uniform(0.14, 0.4) * modes(t - at, [520.0 * k, 1240.0 * k, 2210.0 * k, 3650.0 * k], [0.028, 0.02, 0.013, 0.009], [1.0, 0.8, 0.6, 0.4])
    x += 0.2 * grains(rng, len(t), 22, 0.007, 3000.0, 10000.0, lambda r, n: 0.1 + 0.8 * r.beta(1.2, 2.2, n), lambda p: 1.0 - p)
    return drive(room(rng, x, 0.28, 0.14), 2.1)


def bump(rng, v):
    """Leichter Rempler: dumpfes Karosserie-Klonk."""
    t = clock(0.28)
    k = [1.0, 1.12][v]
    x = 1.1 * thump(t, 170.0 * k, 78.0 * k, 0.045, 0.015)
    x += 0.4 * modes(t, [262.0 * k, 431.0 * k, 727.0 * k, 1180.0 * k], [0.045, 0.03, 0.018, 0.012], [1.0, 0.8, 0.5, 0.35], rng, 0.04)
    x += 0.3 * band(noise(rng, len(t)), 400.0, 2400.0) * decay(t, 0.012)
    return drive(x, 1.4)


def loop_noise(rng, n, response):
    """Rauschen, das nahtlos in sich übergeht."""
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    return rms(np.fft.irfft((rng.standard_normal(len(f)) + 1j * rng.standard_normal(len(f))) * response(f), n))


def skid(rng, v):
    """Reifen quietschen, nahtlose Schleife: enge, zitternde Rauschbänder."""
    n = int(0.95 * RATE)
    t = np.arange(n) / RATE
    x = 0.25 * loop_noise(rng, n, lambda f: 1.0 / (1.0 + ((f - 900.0) / 700.0) ** 2))
    for f0, w, g in ((870.0, 13.0, 1.0), (1310.0, 17.0, 0.7), (1745.0, 26.0, 0.45), (2620.0, 40.0, 0.22)):
        y = loop_noise(rng, n, lambda f: np.exp(-0.5 * ((f - f0) / w) ** 2))
        wob = 1.0 + 0.25 * np.sin(TAU * round(9.0 * n / RATE) * t * RATE / n + f0)
        x += g * y * wob
    return x


def gravel(rng, v):
    """Reifen auf Kies und Gras, nahtlose Schleife."""
    n = int(0.95 * RATE)
    x = np.zeros(n)
    src = band(noise(rng, RATE), 700.0, 5500.0)
    for _ in range(210):
        size = int(rng.uniform(0.003, 0.013) * RATE)
        s = rng.integers(0, len(src) - size)
        u = np.arange(size) / size
        g = rng.uniform(0.1, 1.0) ** 2
        idx = (rng.integers(0, n) + np.arange(size)) % n
        x[idx] += g * src[s:s + size] * np.exp(-u * 4.0) * np.clip(u * 10.0, 0.0, 1.0)
    return rms(x) + 0.7 * loop_noise(rng, n, lambda f: (f / (f + 60.0)) / (1.0 + (f / 330.0) ** 2))


def door_roll(rng, v):
    """Rolltor: Lamellen rattern über die Rolle, der Motor brummt."""
    t = clock(1.55)
    x = np.zeros(len(t))
    at = 0.03
    i = 0
    while at < 1.45:
        k = rng.uniform(0.93, 1.08)
        g = (0.55 + 0.45 * rng.uniform()) * (1.0 if i % 2 == 0 else 0.7)
        m = clock(0.12)
        hit = 0.7 * modes(m, [345.0 * k, 612.0 * k, 1080.0 * k, 1890.0 * k, 3010.0 * k], [0.02, 0.018, 0.013, 0.009, 0.006], [1.0, 0.9, 0.7, 0.5, 0.35], rng, 0.05)
        hit += 0.5 * thump(m, 170.0, 95.0, 0.018) + 0.3 * band(noise(rng, len(m)), 900.0, 5000.0) * decay(m, 0.009)
        add(x, hit, at, g)
        at += rng.uniform(0.052, 0.064)
        i += 1
    motor = sum(tone(np.full(len(t), 98.0 * n) * (1.0 - 0.3 * np.exp(-t * 14.0)), n) / n for n in range(1, 7))
    x = rms(x) + 0.35 * rms(motor) + 0.3 * rms(band(noise(rng, len(t)), 90.0, 500.0))
    return x * np.clip(t / 0.05, 0.0, 1.0) * np.clip((1.55 - t) / 0.2, 0.0, 1.0)


def door_stop(rng, v):
    """Tor schlägt an: schweres Wumm, die Lamellen scheppern nach."""
    t = clock(0.5)
    x = 1.3 * thump(t, 125.0, 50.0, 0.09, 0.02) + 0.5 * band(noise(rng, len(t)), 200.0, 2500.0) * decay(t, 0.02)
    for i, at in enumerate((0.0, 0.045, 0.082, 0.112, 0.137)):
        x += 0.5 * 0.68 ** i * modes(t - at, [345.0, 612.0, 1080.0, 1890.0], [0.035, 0.028, 0.02, 0.012], [1.0, 0.9, 0.6, 0.4], rng, 0.06)
    return drive(room(rng, x, 0.35, 0.18, 2800.0), 1.6)


def flap(rng, v):
    """Autotür fällt ins Schloss: Klick, dichter Schlag, Luft."""
    t = clock(0.32)
    k = [1.0, 0.92][v]
    x = 0.45 * modes(t, [1420.0, 2310.0, 3600.0], [0.007, 0.005, 0.003], [1.0, 0.7, 0.4])
    u = t - 0.014
    x += 1.3 * thump(u, 175.0 * k, 68.0 * k, 0.05, 0.014) + 0.4 * modes(u, [212.0 * k, 388.0 * k, 610.0 * k], [0.04, 0.025, 0.015], [1.0, 0.6, 0.4])
    x += 0.42 * band(noise(rng, len(t)), 250.0, 2000.0) * decay(u, 0.018)
    return drive(x, 1.5)


def flop(rng, v):
    """Bauchklatscher: nasses Platsch, danach wabbelt der Bauch."""
    t = clock(0.4)
    k = [1.0, 1.12, 0.9][v]
    x = 1.1 * thump(t, 210.0 * k, 82.0 * k, 0.05, 0.018) + 0.9 * band(noise(rng, len(t)), 350.0, 2600.0) * decay(t, 0.016)
    u = np.maximum(t - 0.03, 0.0)
    f = (118.0 + 60.0 * np.exp(-u * 9.0)) * k * (1.0 + 0.2 * np.sin(TAU * 15.0 * u))
    x += 0.7 * (tone(f) + 0.5 * tone(f * 2.0) + 0.3 * tone(f * 3.0)) * decay(t - 0.03, 0.085, 0.01) * (0.6 + 0.4 * np.sin(TAU * 15.0 * u))
    return drive(x, 1.5)


def sparkle(rng, v):
    """Glitzern: schneller Glockenlauf nach oben."""
    x = np.zeros(int(0.72 * RATE))
    runs = [("G6", "C7", "E7", "G7", "C8"), ("E6", "A6", "C7", "E7", "A7")]
    for i, n in enumerate(runs[v]):
        add(x, glock(hz(n), 0.5), 0.038 * i, 0.6 + 0.08 * i)
    return room(rng, x, 0.35, 0.16, 9000.0)


def alarm(rng, v):
    """Zu heiß: zwei weiche, aber dringende Pieptöne."""
    t = clock(0.5)
    x = np.zeros(len(t))
    for at, f in ((0.0, hz("A5")), (0.2, hz("F5"))):
        u = t - at
        env = np.clip(u / 0.006, 0.0, 1.0) * np.clip((0.16 - u) / 0.03, 0.0, 1.0) * (u >= 0.0)
        x += env * sum(np.sin(TAU * f * n * u) / n ** 1.3 for n in (1, 2, 3, 5))
    return room(rng, x, 0.2, 0.1)


def fizzle(rng, v):
    """Hardware stirbt: Knacks, Ton rutscht ab, es zischt."""
    t = clock(0.62)
    x = 1.2 * band(noise(rng, len(t)), 800.0, 8000.0) * decay(t, 0.008) + 0.8 * thump(t, 220.0, 80.0, 0.04)
    f = 180.0 + 900.0 * np.exp(-t * 7.0) * (1.0 + 0.1 * np.sin(TAU * 34.0 * t))
    x += 0.6 * (tone(f) + 0.35 * tone(f * 2.0)) * decay(t - 0.02, 0.13, 0.01)
    x += 0.32 * rms(band(noise(rng, len(t)), 3000.0, 10000.0)) * np.clip(t / 0.1, 0.0, 1.0) * np.exp(-t * 5.0)
    return x


# Name → (Funktion, Varianten, Lautheit der lautesten 50 ms in dB, Schleife)
SOUNDS = {
    "step_hard": (step_hard, 4, -21.0, False),
    "step_grass": (step_grass, 4, -22.0, False),
    "step_sand": (step_sand, 4, -21.0, False),
    "boing": (boing, 3, -15.0, False),
    "squeak": (squeak, 2, -16.0, False),
    "whoosh": (whoosh, 3, -17.0, False),
    "drill": (drill, 2, -16.0, False),
    "cut": (cut, 2, -17.0, False),
    "honk": (honk, 1, -13.0, False),
    "bell": (bell, 1, -14.0, False),
    "hum": (hum, 1, -18.0, True),
    "set_light": (set_light, 3, -15.0, False),
    "set_heavy": (set_heavy, 2, -13.0, False),
    "screw": (screw, 2, -13.5, False),
    "latch": (latch, 2, -13.0, False),
    "gpu_in": (gpu_in, 2, -14.0, False),
    "spin_up": (spin_up, 1, -14.0, False),
    "rack_part": (rack_part, 2, -14.0, False),
    "crate_open": (crate_open, 3, -12.5, False),
    "coin": (coin, 3, -16.0, False),
    "cash_big": (cash_big, 1, -13.0, False),
    "stamp": (stamp, 2, -13.0, False),
    "fanfare": (fanfare, 1, -14.0, False),
    "fanfare_big": (fanfare_big, 1, -13.0, False),
    "fanfare_huge": (fanfare_huge, 1, -12.0, False),
    "confetti": (confetti, 2, -13.0, False),
    "zap": (zap, 2, -12.5, False),
    "power_down": (power_down, 1, -14.0, False),
    "power_up": (power_up, 1, -14.0, False),
    "crash": (crash, 2, -11.5, False),
    "bump": (bump, 2, -14.0, False),
    "skid": (skid, 1, -17.0, True),
    "gravel": (gravel, 1, -18.0, True),
    "door_roll": (door_roll, 1, -16.0, False),
    "door_stop": (door_stop, 1, -13.0, False),
    "flap": (flap, 2, -14.0, False),
    "flop": (flop, 2, -13.0, False),
    "sparkle": (sparkle, 2, -16.0, False),
    "alarm": (alarm, 1, -15.0, False),
    "fizzle": (fizzle, 1, -14.0, False),
}


# ---------------------------------------------------------------------------
# Ausgabe und Prüfung
# ---------------------------------------------------------------------------

def k_weight(f):
    """Betrag der K-Bewertung (ITU-R BS.1770), damit „gleich laut“ auch so klingt."""
    z = np.exp(-2j * np.pi * np.minimum(f, 23900.0) / 48000.0)
    a = (1.53512485958697 - 2.69169619938640 * z + 1.19839281085285 * z * z) \
        / (1.0 - 1.69065929318241 * z + 0.73248077421585 * z * z)
    b = (1.0 - 2.0 * z + z * z) / (1.0 - 1.99004745483398 * z + 0.99007225036621 * z * z)
    return np.abs(a * b)


def loudness(x):
    """Lauteste 50 ms, K-bewertet (dBFS): passt besser zu kurzen Geräuschen als ein Mittelwert."""
    y = np.concatenate([x, np.zeros(int(WINDOW * RATE))])
    y = np.fft.irfft(np.fft.rfft(y) * k_weight(np.fft.rfftfreq(len(y), 1.0 / RATE)), len(y))
    m = int(WINDOW * RATE)
    power = np.convolve(y ** 2, np.ones(m) / m, "valid")
    return 10.0 * np.log10(np.max(power) + 1e-20) - 0.691


def finish(x, target, looped):
    """Gleichanteil weg, Lautheit einstellen, Spitzen weich begrenzen, Ende kürzen und ausblenden."""
    if looped:
        x = x - np.mean(x)
    else:
        x = highpass(np.concatenate([np.zeros(32), x]), 28.0, 2)
    for _ in range(6):
        x = x * 10.0 ** ((target - loudness(x)) / 20.0)
        over = np.abs(x) > 0.6
        x = np.where(over, np.sign(x) * (0.6 + (CEILING - 0.6) * np.tanh((np.abs(x) - 0.6) / (CEILING - 0.6))), x)
    if looped:
        return x
    # Ab hier ist es unhörbar: abschneiden
    level = np.max(np.abs(x)) * 10.0 ** (-46.0 / 20.0)
    last = np.nonzero(np.abs(x) > level)[0][-1]
    x = x[:min(len(x), last + int(0.02 * RATE))].copy()
    a, b = int(0.0007 * RATE), int(0.03 * RATE)
    x[:a] *= 0.5 - 0.5 * np.cos(np.linspace(0.0, np.pi, a))
    x[-b:] *= 0.5 + 0.5 * np.cos(np.linspace(0.0, np.pi, b))
    return x


def save(path, x, looped):
    """WAV, mono, 16 Bit. Schleifen tragen ihre Schleifenpunkte in der Datei (Block „smpl“)."""
    data = np.round(np.clip(x, -1.0, 1.0) * 32767.0).astype("<i2").tobytes()
    chunks = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, RATE, RATE * 2, 2, 16)
    if looped:
        chunks += b"smpl" + struct.pack("<I9I6I", 60, 0, 0, 1000000000 // RATE, 60, 0, 0, 0, 1, 0, 0, 0, 0, len(x) - 1, 0, 0)
    chunks += b"data" + struct.pack("<I", len(data)) + data
    with open(path, "wb") as w:
        w.write(b"RIFF" + struct.pack("<I", 4 + len(chunks)) + b"WAVE" + chunks)
    return len(chunks) + 12


def spectrogram(x, width, height):
    """Bild 0..1: Zeit nach rechts, 40 Hz bis 16 kHz logarithmisch nach oben, 80 dB Umfang."""
    win = 1024
    pad = np.concatenate([np.zeros(win // 2), x, np.zeros(win)])
    at = np.linspace(0, len(x), width).astype(int)
    w = np.hanning(win)
    mag = np.array([np.abs(np.fft.rfft(pad[i:i + win] * w)) for i in at]).T
    f = np.geomspace(40.0, 16000.0, height)[::-1]
    rows = np.clip((f / (RATE / win)).astype(int), 0, mag.shape[0] - 1)
    db = 20.0 * np.log10(mag[rows] / (win * 0.25) + 1e-9)
    return np.clip((db + 90.0) / 80.0, 0.0, 1.0)


def png(path, img):
    h, w, _ = img.shape
    raw = b"".join(b"\0" + img[y].tobytes() for y in range(h))

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body))
    with open(path, "wb") as o:
        o.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def heat(v):
    """Dunkelblau über Orange nach Weiß."""
    stops = np.array([[18, 16, 40], [70, 40, 120], [200, 70, 90], [250, 170, 70], [255, 250, 220]], float)
    p = np.clip(v, 0.0, 1.0) * (len(stops) - 1)
    i = np.minimum(p.astype(int), len(stops) - 2)
    return (stops[i] + (stops[i + 1] - stops[i]) * (p - i)[..., None]).astype(np.uint8)


def sheet(path, sounds, columns=8):
    """Übersicht: je Klang Wellenform über dem Spektrogramm."""
    cw, wave_h, spec_h, gap = 190, 44, 120, 8
    rows = (len(sounds) + columns - 1) // columns
    img = np.full((rows * (wave_h + spec_h + gap) + gap, columns * (cw + gap) + gap, 3), 245, np.uint8)
    for k, x in enumerate(sounds):
        y0 = gap + (k // columns) * (wave_h + spec_h + gap)
        x0 = gap + (k % columns) * (cw + gap)
        block = np.full((wave_h, cw, 3), 255, np.uint8)
        edges = np.linspace(0, len(x), cw + 1).astype(int)
        for c in range(cw):
            part = x[edges[c]:max(edges[c + 1], edges[c] + 1)]
            top = int((1.0 - np.max(part)) * 0.5 * (wave_h - 1))
            low = int((1.0 - np.min(part)) * 0.5 * (wave_h - 1))
            block[max(top, 0):low + 1, c] = (60, 60, 90)
        img[y0:y0 + wave_h, x0:x0 + cw] = block
        img[y0 + wave_h:y0 + wave_h + spec_h, x0:x0 + cw] = heat(spectrogram(x, cw, spec_h))
    png(path, img)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = argv[argv.index("--only") + 1].split(",") if "--only" in argv else list(SOUNDS)
    check = argv[argv.index("--check") + 1] if "--check" in argv else ""
    total, names, made = 0, [], []
    for name in only:
        fn, count, target, looped = SOUNDS[name]
        for v in range(count):
            rng = np.random.default_rng(zlib.crc32(("%s_%d" % (name, v)).encode()))
            x = finish(fn(rng, v), target, looped)
            file = name if v == 0 else "%s_%d" % (name, v + 1)
            total += save(os.path.join(OUT, file + ".wav"), x, looped)
            names.append(file)
            made.append(x)
            seam = abs(x[0] - x[-1]) if looped else max(abs(x[0]), abs(x[-1]))
            print("%-14s %.2f s  Lautheit %6.1f  Spitze %.2f  Rand %.4f  Gleichanteil %+.4f" % (
                file, len(x) / RATE, loudness(x), np.max(np.abs(x)), seam, np.mean(x)))
    print("%d Dateien, zusammen %.2f MB, %.1f s" % (len(names), total / 1e6, sum(len(x) for x in made) / RATE))
    if check:
        os.makedirs(check, exist_ok=True)
        for page in range(0, len(made), 32):
            sheet(os.path.join(check, "sfx_%d.png" % (page // 32 + 1)), made[page:page + 32])
            print("Blatt %d: %s" % (page // 32 + 1, ", ".join(names[page:page + 32])))


if __name__ == "__main__":
    main()
    sys.stdout.flush()
