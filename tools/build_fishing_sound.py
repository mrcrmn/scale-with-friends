"""Klänge fürs Angeln, selbst gerechnet (keine fremden Aufnahmen).

Aufruf (Blender liefert Python mit numpy):
  blender -b --factory-startup -P tools/build_fishing_sound.py

Rute und Wasser: Wurf, Rolle (einzelnes Klicken, Einholen, durchgehende Bremse beim Ausreißen), Pose, Biss, Anschlag,
knarrende und reißende Schnur, Zappeln, Möwen. Dazu fünf Fangklänge, je Stufe einer (FishRarity): Sie bauen
aufeinander auf, von zwei Tönen auf Holz bis zur Fanfare mit Chor. Der große Schlag bei Epic und Legendary liegt
dort, wo der Fisch in der Luft stehen bleibt (FishShow: OUT mal FLY_S), PEAK unten muss dazu passen.
Alles nach assets/audio/, dort findet es core/sfx.gd.
"""
import os
import wave

import numpy as np

RATE = 44100
ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
PEAK = {"epic": 0.34 * 1.7, "legendary": 0.24 * 2.8}
rng = np.random.default_rng(11)


def save(name, x, peak=0.8):
    x = x / max(np.max(np.abs(x)), 1e-9) * peak
    fade = min(len(x) // 4, int(RATE * 0.02))
    x[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(os.path.join(ROOT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32767).astype("<i2").tobytes())
    print("KLANG", name, "%.2f s" % (len(x) / RATE), "rms %.1f dB" % (20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9)))


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def band(x, lo, hi, order=2):
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / RATE), 1.0)
    curve = 1 / np.sqrt(1 + (f / hi) ** (2 * order)) / np.sqrt(1 + (lo / f) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x) * curve, len(x))


def noise(n):
    return rng.normal(0, 1, n)


def put(out, x, at, gain=1.0):
    i = int(at * RATE)
    n = min(len(x), len(out) - i)
    if n > 0:
        out[i:i + n] += x[:n] * gain


def hz(note):
    """MIDI-Nummer → Frequenz"""
    return 440.0 * 2 ** ((note - 69) / 12)


# --- Rute und Wasser ------------------------------------------------------------------------------

def bubble(f0, f1, seconds, q=26.0):
    """Eine Luftblase: Ton, der nach oben rutscht und schnell abklingt."""
    t = time(seconds)
    f = f0 + (f1 - f0) * (t / seconds) ** 1.6
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * q) * np.minimum(t / 0.002, 1)


def plop():
    out = np.zeros(int(RATE * 0.5))
    put(out, band(noise(int(RATE * 0.1)), 900, 5000) * np.exp(-time(0.1) * 60), 0, 0.10)
    put(out, bubble(260, 780, 0.16, 20), 0.015, 1.0)
    put(out, bubble(520, 1250, 0.10, 34), 0.10, 0.35)
    put(out, bubble(700, 1500, 0.08, 40), 0.17, 0.18)
    return out


def nibble():
    out = np.zeros(int(RATE * 0.32))
    put(out, bubble(420, 760, 0.09, 40), 0, 0.8)
    put(out, bubble(480, 880, 0.08, 44), 0.12, 0.55)
    return out


def bite():
    """Pose wird weggerissen: tiefer Schluck, darüber zwei helle Glocken, die man nicht überhört."""
    out = np.zeros(int(RATE * 0.9))
    put(out, bubble(150, 520, 0.24, 12), 0, 1.0)
    n = int(RATE * 0.4)
    put(out, band(noise(n), 500, 4200) * np.exp(-time(0.4) * 11), 0.01, 0.16)
    for i, note in enumerate((86, 93)):
        put(out, bell(hz(note), 0.5, 9.0), 0.05 + 0.085 * i, 0.55)
    return out


def hook():
    out = np.zeros(int(RATE * 0.55))
    t = time(0.4)
    f = 190 + 420 * np.exp(-t * 16)
    put(out, np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 13), 0, 0.8)       # die Schnur strafft sich
    put(out, pluck(330, 0.45, 0.994), 0.01, 0.7)
    put(out, band(noise(int(RATE * 0.25)), 1200, 6500) * np.exp(-time(0.25) * 22), 0.02, 0.25)
    return out


def calm():
    out = np.zeros(int(RATE * 0.5))
    for i, note in enumerate((81, 88)):
        put(out, bell(hz(note), 0.4, 12.0), 0.07 * i, 0.7)
    return out


def pluck(f0, seconds, decay):
    """Karplus-Strong: gezupfte Schnur"""
    n = int(RATE * seconds)
    m = int(RATE / f0)
    buf = noise(m) * 0.6
    out = np.empty(n)
    for i in range(n):
        out[i] = buf[i % m]
        buf[i % m] = decay * 0.5 * (buf[i % m] + buf[(i + 1) % m])
    return out


def click(f0, seconds=0.03):
    t = time(seconds)
    return (np.sin(2 * np.pi * f0 * t) * 0.6 + np.sin(2 * np.pi * f0 * 2.43 * t) * 0.35 + band(noise(len(t)), 2500, 9000) * 0.25) * np.exp(-t * 260)


def tick(f0):
    out = np.zeros(int(RATE * 0.07))
    put(out, click(f0), 0.0)
    put(out, click(f0 * 0.82), 0.018, 0.5)
    return out


def ratchet(seconds, rate_from, rate_to, f0, swell):
    """Rolle: dichte Klicks, deren Tempo wandert"""
    out = np.zeros(int(RATE * (seconds + 0.08)))
    at = 0.0
    while at < seconds:
        k = at / seconds
        put(out, click(f0 * rng.uniform(0.96, 1.04)), at, swell(k) * rng.uniform(0.75, 1.0))
        at += 1.0 / (rate_from + (rate_to - rate_from) * k)
    return out


def cast():
    """Rute peitscht, dann läuft die Schnur ab"""
    out = np.zeros(int(RATE * 1.0))
    t = time(0.28)
    x = noise(len(t))
    whip = band(x, 700, 2400) * np.exp(-((t - 0.11) / 0.045) ** 2) + band(x, 2000, 7000) * np.exp(-((t - 0.14) / 0.03) ** 2) * 0.7
    put(out, whip, 0, 1.4)
    t = time(0.8)
    zing = band(noise(len(t)), 2600, 6200) * (0.6 + 0.4 * np.sin(2 * np.pi * (62 - 30 * t) * t)) * np.exp(-t * 4.2) * np.minimum(t / 0.05, 1)
    put(out, zing, 0.15, 0.35)
    return out


def snap():
    out = np.zeros(int(RATE * 0.7))
    put(out, band(noise(int(RATE * 0.05)), 1500, 12000) * np.exp(-time(0.05) * 130), 0, 1.2)
    put(out, pluck(210, 0.6, 0.985), 0.004, 1.0)
    t = time(0.5)
    f = 900 * np.exp(-t * 7) + 120
    put(out, np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 9) * (0.6 + 0.4 * np.sin(2 * np.pi * 34 * t)), 0.01, 0.45)
    return out


def creak(f0):
    """Schnur unter Zug: ruckweise Reibung, höher als das Tauwerk der Boote"""
    out = np.zeros(int(RATE * 0.34))
    at = 0.0
    while at < 0.28:
        k = at / 0.28
        t = time(0.02)
        put(out, np.sin(2 * np.pi * f0 * (1 + 0.35 * k) * rng.uniform(0.97, 1.03) * t) * np.exp(-t * 240), at, rng.uniform(0.6, 1.0))
        at += rng.uniform(0.005, 0.011)
    return out * np.sin(np.pi * np.arange(len(out)) / len(out)) ** 0.6


def flap(f0, hits):
    """Nasser Fisch schlägt auf Holz"""
    out = np.zeros(int(RATE * 0.62))
    at = 0.0
    for i in range(hits):
        t = time(0.14)
        slap = band(noise(len(t)), 350, 3000) * np.exp(-t * 55) * 0.8 + np.sin(2 * np.pi * (f0 + 90 * np.exp(-t * 60)) * t) * np.exp(-t * 34)
        put(out, slap, at, 1.0 - 0.16 * i)
        at += rng.uniform(0.07, 0.13)
    return out


def gull(base, calls):
    """Möwe: rutschender Ruf mit starken Obertönen, jeder kürzer als der davor"""
    out = np.zeros(int(RATE * (0.30 * calls + 0.5)))
    at = 0.0
    for i in range(calls):
        s = 0.42 * 0.86 ** i
        t = time(s)
        k = t / s
        f = base * (1 + 0.32 * np.sin(np.pi * np.minimum(k * 1.5, 1)) - 0.22 * k)
        ph = 2 * np.pi * np.cumsum(f * (1 + 0.012 * np.sin(2 * np.pi * 31 * t))) / RATE
        voice = sum(np.sin(ph * h) * g for h, g in ((1, 0.5), (2, 1.0), (3, 0.7), (4, 0.35), (5, 0.18)))
        put(out, np.tanh(voice * 0.7) * np.minimum(t / 0.03, 1) * np.minimum((s - t) / 0.10, 1), at, 0.9 ** i)
        at += s * 0.78
    return band(out + room(out, 0.5) * 0.35, 500, 6500)


# --- Fangklänge -----------------------------------------------------------------------------------

def bell(f0, seconds, damp):
    t = time(seconds)
    return (np.sin(2 * np.pi * f0 * t + 1.1 * np.exp(-t * damp * 1.5) * np.sin(2 * np.pi * f0 * 3.01 * t)) * np.exp(-t * damp)
            + 0.22 * np.sin(2 * np.pi * f0 * 2.76 * t) * np.exp(-t * damp * 2.2)) * np.minimum(t / 0.002, 1)


def wood(f0, seconds=0.5):
    t = time(seconds)
    return (np.sin(2 * np.pi * f0 * t) * np.exp(-t * 11) + 0.4 * np.sin(2 * np.pi * f0 * 3.93 * t) * np.exp(-t * 38) + 0.1 * band(noise(len(t)), 600, 3000) * np.exp(-t * 120)) * np.minimum(t / 0.001, 1)


def room(x, seconds, bright=5000):
    """Hall: Faltung mit abklingendem Rauschen"""
    t = time(seconds)
    ir = band(noise(len(t)), 250, bright) * np.exp(-t * 5.5 / seconds)
    n = len(x) + len(ir)
    y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)[:len(x)]
    return y / max(np.max(np.abs(y)), 1e-9) * np.max(np.abs(x))


def saws(f0, seconds, bright, attack, release, voices=5, spread=0.006):
    """Satter Akkordton aus verstimmten Sägezähnen, gefiltert; bright (Hz) öffnet mit dem Einsatz"""
    t = time(seconds)
    out = np.zeros(len(t))
    env = np.minimum(t / attack, 1) * np.minimum(np.maximum(seconds - t, 0) / release, 1)
    for v in range(voices):
        f = f0 * (1 + spread * (v / max(voices - 1, 1) - 0.5) * 2)
        ph = 2 * np.pi * f * t + rng.uniform(0, 6.28)
        k = 1
        while f * k < min(bright * 2.6, 15000):
            out += np.sin(ph * k) / k / np.sqrt(1 + (f * k / bright) ** 4)
            k += 1
    return out / voices * env


def choir(f0, seconds, attack, release):
    """„Aah“: Sägezahn durch drei Formanten"""
    x = saws(f0 * (1.0), seconds, 6000, attack, release, 6, 0.008)
    f = np.maximum(np.fft.rfftfreq(len(x), 1 / RATE), 1.0)
    curve = sum(g / np.sqrt(1 + (q * (f / c - c / f)) ** 2) for c, q, g in ((730, 6, 1.0), (1150, 8, 0.6), (2650, 9, 0.28)))
    return np.fft.irfft(np.fft.rfft(x) * curve, len(x))


def riser(seconds):
    t = time(seconds)
    k = t / seconds
    x = noise(len(t))
    low, high = band(x, 400, 1800), band(x, 2500, 9000)
    return (low * (1 - k) + high * k) * k ** 2.2


def boom(seconds, f0):
    t = time(seconds)
    f = f0 + 130 * np.exp(-t * 26)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 3.6 / seconds * 1.4) + 0.25 * band(noise(len(t)), 60, 900) * np.exp(-t * 18)


def shimmer(seconds, notes, density, start=0.0):
    """Glitzern: viele winzige Glocken aus dem Akkord"""
    out = np.zeros(int(RATE * seconds))
    at = start
    while at < seconds - 0.5:
        put(out, bell(hz(notes[rng.integers(len(notes))]), 0.5, 11.0), at, rng.uniform(0.25, 0.8) * (1 - at / seconds))
        at += rng.uniform(0.4, 1.6) / density
    return out


def catch_common():
    out = np.zeros(int(RATE * 0.9))
    put(out, plop(), 0, 0.5)
    put(out, wood(hz(74)), 0.05, 0.8)
    put(out, wood(hz(81)), 0.16, 0.8)
    return out + room(out, 0.4) * 0.15


def catch_uncommon():
    out = np.zeros(int(RATE * 1.4))
    put(out, plop(), 0, 0.4)
    for i, n in enumerate((74, 78, 81, 86)):
        put(out, wood(hz(n)), 0.05 + 0.085 * i, 0.6)
        put(out, bell(hz(n + 12), 0.8, 6.0), 0.05 + 0.085 * i, 0.35)
    put(out, shimmer(1.2, (98, 102, 105), 9, 0.3), 0, 0.12)
    return out + room(out, 0.7) * 0.22


def catch_rare():
    out = np.zeros(int(RATE * 2.1))
    put(out, riser(0.22), 0, 0.10)
    put(out, boom(0.6, 74), 0.20, 0.45)
    for i, n in enumerate((74, 81, 86, 90, 93)):
        put(out, bell(hz(n), 1.3, 3.6), 0.20 + 0.075 * i, 0.55)
        put(out, wood(hz(n)), 0.20 + 0.075 * i, 0.3)
    for n in (62, 69, 74, 78):
        put(out, saws(hz(n), 1.3, 1500, 0.05, 0.8, 4), 0.24, 0.22)
    put(out, shimmer(1.9, (98, 102, 105, 110), 14, 0.5), 0, 0.14)
    return out + room(out, 1.1) * 0.28


def catch_epic():
    hit = PEAK["epic"]
    out = np.zeros(int(RATE * 3.3))
    put(out, riser(hit), 0, 0.26)
    for i, n in enumerate((62, 66, 69, 74, 78)):                                       # Anlauf
        put(out, bell(hz(n + 12), 0.6, 6.0), hit * (0.15 + 0.17 * i), 0.3)
    put(out, boom(1.5, 46), hit, 0.95)
    for n in (50, 57, 62, 66, 69, 76):                                                 # Dur mit None
        put(out, saws(hz(n), 2.2, 2300, 0.02, 1.5, 6), hit, 0.24)
        put(out, choir(hz(n + 12), 2.3, 0.12, 1.4), hit, 0.16)
    for i, n in enumerate((86, 90, 93, 98, 102)):
        put(out, bell(hz(n), 1.8, 2.4), hit + 0.05 + 0.07 * i, 0.42)
    put(out, shimmer(3.1, (98, 102, 105, 110, 112), 18, hit), 0, 0.15)
    return np.tanh((out + room(out, 1.6) * 0.32) * 0.75)


def catch_legendary():
    hit = PEAK["legendary"]
    out = np.zeros(int(RATE * 5.6))
    put(out, riser(hit), 0, 0.40)
    put(out, band(noise(int(RATE * hit)), 60, 420) * (time(hit)[:int(RATE * hit)] / hit) ** 2, 0, 0.5)      # das Wasser grollt
    for i in range(7):
        put(out, bell(hz((62, 66, 69, 74, 78, 81, 86)[i] + 12), 0.5, 7.0), hit * (0.1 + 0.125 * i), 0.3)
    # Fanfare: drei Stöße, dann der breite Schluss
    steps = ((0.0, 0.17, (57, 62, 66, 69)), (0.20, 0.13, (57, 62, 66, 69)), (0.36, 0.20, (59, 62, 67, 71)), (0.62, 3.6, (50, 57, 62, 66, 69, 74, 78)))
    for at, length, chord in steps:
        for n in chord:
            put(out, saws(hz(n), length + 0.25, 3000, 0.018, min(length * 0.7, 2.2) + 0.1, 6), hit + at, 0.27)
            put(out, saws(hz(n + 12), length + 0.25, 3600, 0.012, min(length * 0.7, 2.2) + 0.1, 3), hit + at, 0.12)
    put(out, boom(1.0, 52), hit, 0.7)
    put(out, boom(2.6, 37), hit + 0.62, 1.15)
    crash = time(3.2)
    put(out, band(noise(len(crash)), 3200, 13000) * np.exp(-crash * 1.7), hit + 0.62, 0.20)
    for n in (62, 69, 74, 78, 81):
        put(out, choir(hz(n), 3.7, 0.25, 2.2), hit + 0.62, 0.22)
    for i, n in enumerate((74, 78, 81, 86, 90, 93, 98, 102, 105)):                      # Glockenlauf
        put(out, bell(hz(n), 2.2, 2.0), hit + 0.72 + 0.075 * i, 0.40)
    put(out, shimmer(5.4, (98, 102, 105, 110, 114, 117), 26, hit + 0.8), 0, 0.17)
    return np.tanh((out + room(out, 2.2) * 0.34) * 0.72)


save("fish_plop", plop(), 0.8)
save("fish_nibble", nibble(), 0.6)
save("fish_bite", bite(), 0.85)
save("fish_hook", hook(), 0.8)
save("fish_calm", calm(), 0.6)
for i, (f0, hits) in enumerate(((95, 3), (120, 2), (82, 4))):
    save("fish_flap%s" % ("" if i == 0 else "_%d" % (i + 1)), flap(f0, hits), 0.8)
for i, f0 in enumerate((2100, 1900)):
    save("reel_tick%s" % ("" if i == 0 else "_%d" % (i + 1)), tick(f0), 0.6)
save("reel_in", ratchet(0.75, 26, 48, 1950, lambda k: 0.6 + 0.4 * k), 0.6)
save("reel_run", ratchet(1.15, 120, 52, 2350, lambda k: (1 - k) ** 0.6 * min(k * 14, 1)), 0.75)
save("rod_cast", cast(), 0.75)
save("line_snap", snap(), 0.85)
for i, f0 in enumerate((980, 1160)):
    save("line_creak%s" % ("" if i == 0 else "_%d" % (i + 1)), creak(f0), 0.6)
for i, (f0, calls) in enumerate(((820, 3), (930, 2), (760, 4))):
    save("gull%s" % ("" if i == 0 else "_%d" % (i + 1)), gull(f0, calls), 0.6)
save("catch_common", catch_common(), 0.7)
save("catch_uncommon", catch_uncommon(), 0.75)
save("catch_rare", catch_rare(), 0.8)
save("catch_epic", catch_epic(), 0.85)
save("catch_legendary", catch_legendary(), 0.88)
