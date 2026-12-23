"""Kneipenmusik für „The Stand-up“: zwei Stücke für Klavier, Kontrabass und Besen, ganz gerechnet.

Nichts davon ist eine Aufnahme oder eine bekannte Melodie. Themen und Akkordfolgen stehen unten als Noten,
Soli, Begleitung und Bassläufe würfelt das Skript mit festem Startwert, die Instrumente entstehen aus
Teiltönen und Rauschen. Alles landet in einem Ring von genau der Länge des Stücks: Was am Ende noch
nachklingt, klingt am Anfang weiter, die Schleife hat also keine Naht.

    blender -b --factory-startup -P tools/build_pub_music.py                 alles neu erzeugen
    blender -b --factory-startup -P tools/build_pub_music.py -- --check      nur messen
    … -- --wav <ordner>                                                      zusätzlich als .wav ablegen

Ergebnis: assets/audio/music/pub_*.ogg, Einträge dazu in data/music/pub_*.tres.
"""

import math
import os
import sys
import wave

import numpy as np

import aud

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio", "music")
RATE = 44100
LOUDNESS = -16.0       # integrierte Lautheit (LUFS)
PEAK = -1.5            # höchster Spitzenwert zwischen den Abtastwerten (dBTP)
BITRATE = 112000
LEAD = 0.04            # s Luft vor der ersten Note, sonst rutscht ihr Anschlag ans Ende des Rings


# ---------------------------------------------------------------------------------------------
# Ring
# ---------------------------------------------------------------------------------------------

class Ring:
    """Stereospur, an deren Ende es vorn weitergeht."""

    def __init__(self, seconds):
        self.n = int(round(seconds * RATE))
        self.x = np.zeros((2, self.n), np.float64)

    def add(self, at, grain, gain=1.0, pan=0.0):
        """grain ab Sekunde at dazugeben; pan −1 links bis 1 rechts, gleich laut."""
        i = int(round(at * RATE)) % self.n
        a = (pan + 1.0) * math.pi * 0.25
        side = (math.cos(a) * gain, math.sin(a) * gain)
        done = 0
        while done < len(grain):
            m = min(self.n - i, len(grain) - done)
            for c in (0, 1):
                self.x[c, i:i + m] += grain[done:done + m] * side[c]
            done += m
            i = 0

    def filter(self, response):
        """Mit einer Funktion der Frequenz gewichten, rundherum."""
        f = np.fft.rfftfreq(self.n, 1.0 / RATE)
        g = response(f)
        for c in (0, 1):
            self.x[c] = np.fft.irfft(np.fft.rfft(self.x[c]) * g, self.n)


def low(f, fc, order=2):
    return 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order))


def high(f, fc, order=2):
    g = (np.maximum(f, 1e-6) / fc) ** order
    return g / np.sqrt(1.0 + g * g)


def bump(f, f0, octaves, gain):
    """Glocke um f0, gain als Faktor in der Mitte."""
    return 1.0 + (gain - 1.0) * np.exp(-(np.log2(np.maximum(f, 1.0) / f0) / octaves) ** 2)


def noise(rng, n, response):
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    x = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * response(f), n)
    return x / np.sqrt(np.mean(x * x))


def hz(note):
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


# ---------------------------------------------------------------------------------------------
# Instrumente
# ---------------------------------------------------------------------------------------------

class Piano:
    """Altes Kneipenklavier: steife Saiten (gespreizte Teiltöne), zwei leicht verstimmte Saiten je Ton,
    weicher Filzhammer, der bei kräftigem Anschlag heller klingt."""

    LAYERS = 5

    def __init__(self, rng):
        self.rng = rng
        self.cache = {}
        self.off = {}          # Verstimmung je Taste

    def tone(self, note, layer):
        key = (note, layer)
        if key in self.cache:
            return self.cache[key]
        f0 = hz(note)
        hard = (layer + 0.5) / self.LAYERS
        long = float(np.clip(9.0 * 2.0 ** (-(note - 48) / 20.0), 1.4, 9.0))      # s bis −60 dB
        n = int(min(long * 0.85, 4.2) * RATE)
        t = np.arange(n) / RATE
        stiff = 0.00022 * 2.0 ** ((note - 48) / 9.0)
        if note not in self.off:
            self.off[note] = (self.rng.normal(0.0, 1.6), self.rng.uniform(1.6, 3.4))   # Cent: Taste, zweite Saite
        base, split = self.off[note]
        out = np.zeros(n)
        fc = 520.0 + 2300.0 * hard ** 1.5 + 0.9 * f0
        for k in range(1, 49):
            f = k * f0 * math.sqrt(1.0 + stiff * k * k)
            if f > 9500.0:
                break
            strike = abs(math.sin(k * math.pi * 0.121)) + 0.06                   # Hammer bei einem Achtel
            amp = strike * math.exp(-f / fc) / k ** 0.35
            if amp < 2e-4:
                continue
            tau = long / 6.9 / (1.0 + (f / 2100.0) ** 1.15 + 0.05 * k)
            env = 0.72 * np.exp(-t / (tau * 0.55)) + 0.28 * np.exp(-t / (tau * 2.0))   # erst schnell, dann lange
            for cents, share in ((base, 0.56), (base + split, 0.44)):
                w = math.tau * f * 2.0 ** (cents / 1200.0)
                out += amp * share * env * np.sin(w * t + self.rng.uniform(0, math.tau) * (0.25 if k < 3 else 1.0))
        rise = int((0.0042 - 0.0026 * hard) * RATE)
        out[:rise] *= np.sin(np.linspace(0, math.pi / 2, rise)) ** 2
        # Klopfen von Hammer und Taste
        m = int(0.055 * RATE)
        knock = noise(self.rng, m, lambda f: high(f, 90) * low(f, 420 + 900 * hard)) * np.exp(-np.arange(m) / (0.011 * RATE))
        out /= np.sqrt(np.mean(out[:int(0.25 * RATE)] ** 2))
        out[:m] += knock * (0.20 + 0.25 * hard)
        self.cache[key] = out
        return out

    def play(self, ring, at, note, seconds, vel, pan=None):
        layer = int(np.clip(vel * self.LAYERS, 0, self.LAYERS - 1))
        x = self.tone(note, layer)
        fall = 0.055 + 0.10 * max(0.0, (60 - note) / 36.0)                       # Dämpfer: tiefe Saiten länger
        n = min(len(x), int((seconds + fall * 5.0) * RATE))
        x = x[:n].copy()
        i = int(seconds * RATE)
        if i < n:
            x[i:] *= np.exp(-np.arange(n - i) / (fall * RATE))
        tail = min(n, 400)
        x[-tail:] *= np.linspace(1.0, 0.0, tail)
        place = np.clip((note - 60) / 40.0, -0.5, 0.5) if pan is None else pan
        ring.add(at, x, vel ** 1.35 * 2.0 ** (-(note - 60) / 60.0), place)


class Bass:
    """Gezupfter Kontrabass: runder Grundton, kurzer hölzerner Anschlag, singt nach dem Zupfen etwas nach."""

    def __init__(self, rng):
        self.rng = rng
        self.cache = {}

    def tone(self, note):
        if note in self.cache:
            return self.cache[note]
        f0 = hz(note)
        n = int(1.9 * RATE)
        t = np.arange(n) / RATE
        glide = 1.0 + 0.006 * np.exp(-t / 0.030)                                 # die gezogene Saite ist erst straffer
        phase = np.cumsum(glide) / RATE
        out = np.zeros(n)
        for k in range(1, 22):
            f = k * f0 * math.sqrt(1.0 + 0.00006 * k * k)
            if f > 2600.0:
                break
            pluck = abs(math.sin(k * math.pi * 0.19)) / k ** 1.15
            body = bump(np.array([f]), 105.0, 0.55, 1.7)[0] * bump(np.array([f]), 230.0, 0.45, 1.35)[0] * low(np.array([f]), 900.0, 1)[0]
            tau = 0.62 / (1.0 + (f / 300.0) ** 1.1)
            swell = 1.0 - 0.45 * np.exp(-t / 0.045) if k <= 2 else 1.0           # „mwah“: Grundton kommt nach
            out += pluck * body * swell * np.exp(-t / tau) * np.sin(math.tau * f * phase + k * 0.7)
        rise = int(0.005 * RATE)
        out[:rise] *= np.sin(np.linspace(0, math.pi / 2, rise)) ** 2
        out /= np.sqrt(np.mean(out[:int(0.3 * RATE)] ** 2))
        m = int(0.045 * RATE)
        thump = noise(self.rng, m, lambda f: high(f, 60) * low(f, 520)) * np.exp(-np.arange(m) / (0.008 * RATE))
        out[:m] += thump * 0.42
        self.cache[note] = out
        return out

    def play(self, ring, at, note, seconds, vel):
        x = self.tone(note)
        n = min(len(x), int((seconds + 0.18) * RATE))
        x = x[:n].copy()
        i = int(seconds * RATE)
        if i < n:
            x[i:] *= np.exp(-np.arange(n - i) / (0.035 * RATE))
        tail = min(n, 600)
        x[-tail:] *= np.linspace(1.0, 0.0, tail)
        ring.add(at, x, vel, 0.06)


class Brushes:
    """Besen auf der kleinen Trommel, getretenes Hi-Hat, selten ein Becken."""

    def __init__(self, rng):
        self.rng = rng
        n = int(0.16 * RATE)
        t = np.arange(n) / RATE
        self.taps = []
        for i in range(6):
            wire = noise(rng, n, lambda f: high(f, 900, 1) * low(f, 5200, 1)) * np.exp(-t / rng.uniform(0.020, 0.030))
            skin = np.sin(math.tau * rng.uniform(186, 204) * t) * np.exp(-t / 0.030) * 0.55
            x = wire + skin
            x[:60] *= np.linspace(0, 1, 60)
            self.taps.append(x / np.max(np.abs(x)))
        self.hats = []
        for i in range(5):
            x = noise(rng, n, lambda f: high(f, 5200) * low(f, 11000, 1)) * np.exp(-t / rng.uniform(0.014, 0.020))
            x[:90] *= np.linspace(0, 1, 90)
            self.hats.append(x / np.max(np.abs(x)))
        n = int(1.5 * RATE)
        t = np.arange(n) / RATE
        ping = np.zeros(n)
        for f in np.sort(rng.uniform(900, 8800, 46)):                            # Becken: viele schräge Teiltöne
            ping += np.sin(math.tau * f * t + rng.uniform(0, math.tau)) * np.exp(-t / rng.uniform(0.14, 0.5)) * low(np.array([f]), 5200, 1)[0]
        ping[:50] *= np.linspace(0, 1, 50)
        self.ping = ping / np.max(np.abs(ping))

    def tap(self, ring, at, vel):
        ring.add(at, self.taps[self.rng.integers(len(self.taps))], vel, 0.16)

    def hat(self, ring, at, vel):
        ring.add(at, self.hats[self.rng.integers(len(self.hats))], vel, -0.22)

    def ride(self, ring, at, vel):
        ring.add(at, self.ping, vel, 0.34)

    def stir(self, ring, sweeps):
        """Rührende Besen: sweeps = [(Beginn, Dauer, Stärke)], je Strich ein An- und Abschwellen."""
        hiss = noise(self.rng, ring.n, lambda f: high(f, 1500, 1) * low(f, 6000, 1))
        env = np.zeros(ring.n)
        for at, long, vel in sweeps:
            m = int(long * RATE)
            s = np.linspace(0, 1, m)
            i = (int(at * RATE) + np.arange(m)) % ring.n
            env[i] += vel * np.sin(math.pi * s ** 0.72) ** 1.6
        for c, g in ((0, 0.62), (1, 0.78)):
            ring.x[c] += hiss * env * g


# ---------------------------------------------------------------------------------------------
# Harmonik
# ---------------------------------------------------------------------------------------------

NAMES = {"C": 0, "Db": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "Gb": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}
TONES = {"6": (0, 4, 7, 9), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "o": (0, 3, 6, 9)}
SCALES = {"6": (0, 2, 4, 5, 7, 9, 11), "7": (0, 2, 4, 5, 7, 9, 10), "m7": (0, 2, 3, 5, 7, 9, 10), "o": (0, 2, 3, 5, 6, 8, 9, 11)}
SHELLS = {"6": (4, 7, 9, 14), "7": (4, 9, 10, 14), "m7": (3, 7, 10, 14), "o": (0, 3, 6, 9)}      # linke Hand ohne Grundton


def chord(name):
    root = name[:2] if name[1:2] == "b" else name[:1]
    return NAMES[root], name[len(root):]


def voicing(name, before, center=57.0):
    """Lage der linken Hand, die der vorigen am nächsten liegt."""
    root, kind = chord(name)
    pcs = sorted({(root + i) % 12 for i in SHELLS[kind]})
    best, cost = None, 1e9
    for i in range(len(pcs)):
        turn = pcs[i:] + [p + 12 for p in pcs[:i]]
        for octave in (36, 48, 60):
            v = [p + octave for p in turn]
            if v[0] < 49 or v[-1] > 69:
                continue
            mean = sum(v) / len(v)
            c = abs(mean - center) * 0.8 + (abs(mean - sum(before) / len(before)) if before else 0.0)
            c += sum(3.0 for a, b in zip(v, v[1:]) if b - a == 1 and a < 54)     # tiefe Sekunden brummen
            if c < cost:
                best, cost = v, c
    return best


def near(pcs, pitch, lo, hi, avoid=None):
    """Nächster Ton aus pcs zu pitch, möglichst nicht avoid."""
    options = [n for n in range(lo, hi + 1) if n % 12 in pcs]
    return min(options, key=lambda n: abs(n - pitch) + (1.8 if n == avoid else 0.0))


# ---------------------------------------------------------------------------------------------
# Band: aus Akkorden und Noten wird Klang
# ---------------------------------------------------------------------------------------------

class Band:
    def __init__(self, bpm, bars, swing, seed):
        self.rng = np.random.default_rng(seed)
        self.beat = 60.0 / bpm
        self.swing = swing                          # Lage der Off-Achtel im Schlag
        self.bars = bars                            # je Takt ein oder zwei Akkorde
        seconds = len(bars) * 4 * self.beat
        self.keys, self.low, self.kit = Ring(seconds), Ring(seconds), Ring(seconds)
        self.piano, self.bass, self.brushes = Piano(self.rng), Bass(self.rng), Brushes(self.rng)
        self.sweeps = []

    def when(self, bar, pos, late=0.0, loose=0.004):
        """Sekunde zu Takt und Schlag; Achtel werden geswingt, feine Werte dazwischen gestreckt."""
        whole = math.floor(pos + 1e-6)
        part = pos - whole
        s = self.swing
        part = part / 0.5 * s if part <= 0.5 else s + (part - 0.5) / 0.5 * (1.0 - s)
        return LEAD + (bar * 4 + whole + part) * self.beat + late + float(np.clip(self.rng.normal(0, loose), -2.5 * loose, 2.5 * loose))

    def at(self, bar, pos):
        """Akkord an dieser Stelle."""
        names = self.bars[bar % len(self.bars)]
        return names[min(int(pos * len(names) / 4.0), len(names) - 1)]

    # --- Klavier -------------------------------------------------------------------------------

    def melody(self, first, notes, vel=0.66, thirds=False, up=0):
        """notes: (Takt, Schlag, Tonhöhe, Dauer in Schlägen[, "g" = Vorschlag])"""
        for note in notes:
            bar, pos, pitch, long = note[:4]
            t = self.when(first + bar, pos, 0.012)
            v = vel * (1.10 if pos % 1.0 >= 0.5 else 1.0) * self.rng.uniform(0.92, 1.06)
            p = pitch + up
            hold = max(0.10, long * self.beat * (0.92 if long >= 1 else 0.80))
            if len(note) > 4:
                self.piano.play(self.keys, t - 0.062, p - 1, 0.075, v * 0.62)
            self.piano.play(self.keys, t, p, hold, v)
            if thirds:                               # zweite Stimme aus dem Akkord darunter
                root, kind = chord(self.at(first + bar, pos))
                q = near({(root + i) % 12 for i in TONES[kind]}, p - 4, p - 9, p - 3)
                self.piano.play(self.keys, t + 0.004, q, hold, v * 0.74)

    def comp(self, first, count, patterns, vel=0.42, thin=False):
        """Linke Hand: je Takt ein Rhythmus aus patterns [(Schlag, Dauer), …]"""
        before = None
        for bar in range(first, first + count):
            for pos, long in patterns[self.rng.integers(len(patterns))]:
                name = self.at(bar, pos) if pos < 3.5 or len(self.bars[(bar + 1) % len(self.bars)]) == 0 else self.at(bar + 1, 0.0)
                v = voicing(name, before)
                before = v
                t = self.when(bar, pos, 0.006)
                loud = vel * self.rng.uniform(0.82, 1.08)
                for i, p in enumerate(v[1:] if thin else v):
                    self.piano.play(self.keys, t + i * self.rng.uniform(0.001, 0.005), p, long * self.beat * 0.82, loud)

    def solo(self, first, count, blues=None, busy=0.75, center=74.0, vel=0.62):
        """Improvisierte rechte Hand: Phrasen von zwei Takten, deren Rhythmus als Antwort wiederkehrt.
        Auf den Schlägen Akkordtöne, dazwischen Tonleiter oder ein Halbton Anlauf."""
        cells = [
            [(0.5, .5), (1, .5), (1.5, .5), (2, .5), (2.5, .5), (3, .5), (3.5, .5), (4, 1.0), (5.5, .5), (6, 1.0)],
            [(0, .5), (.5, .5), (1, 1.0), (2.5, .5), (3, .5), (3.5, .5), (4, .5), (4.5, .5), (5, 1.5)],
            [(1, .5), (1.5, 1.0), (3, .5), (3.5, 1.0), (5, .5), (5.5, .5), (6, .5), (6.5, .5)],
            [(0.5, .5), (1, .5), (1.5, 1.5), (3.5, .5), (4, .5), (4.5, .5), (5, .5), (5.5, 1.5)],
            [(0, 1.5), (1.5, .5), (2, .5), (2.5, .5), (3, .5), (3.5, .5), (4, .5), (4.5, .5), (5, .5), (5.5, .5), (6, 1.0)],
            [(2, .333), (2.333, .333), (2.667, .333), (3, .5), (3.5, .5), (4, 1.5), (5.5, .5), (6, 1.5)],
        ]
        if blues is not None:
            cells += [
                [(0.5, .5), (1, 1.0), (2, .333), (2.333, .333), (2.667, .333), (3, 2.0)],
                [(0, .333), (.333, .333), (.667, .333), (1, 1.5), (3.5, .5), (4, 2.5)],
            ]
        rng = self.rng
        pitch, up, bar, cell = center, 1, first, None
        while bar < first + count:
            if cell is None or rng.random() < 0.45:
                cell = cells[rng.integers(len(cells))]
            line = [c for c in cell if rng.random() < 0.55 + busy * 0.6]
            arc = rng.uniform(0.92, 1.08)
            for i, (pos, long) in enumerate(line):
                b, p = bar + int(pos // 4), pos % 4
                if b >= first + count:
                    break
                root, kind = chord(self.at(b, p))
                tones = {(root + k) % 12 for k in TONES[kind]}
                scale = {(root + k) % 12 for k in SCALES[kind]}
                if blues is not None and rng.random() < 0.42:
                    scale = {(blues + k) % 12 for k in (0, 3, 5, 6, 7, 10)}
                strong = p % 1.0 < 0.01 or long >= 1.0
                step = up * (rng.integers(1, 4) if strong else rng.integers(1, 3))
                goal = near(tones if strong else scale, pitch + step, 66, 88, pitch)
                if not strong and i + 1 < len(line) and rng.random() < 0.28:      # Halbton Anlauf zum nächsten Schlag
                    nb, np_ = bar + int(line[i + 1][0] // 4), line[i + 1][0] % 4
                    r2, k2 = chord(self.at(nb, np_))
                    goal = near({(r2 + k) % 12 for k in TONES[k2]}, goal, 66, 88) - 1
                pitch = goal
                if abs(pitch - center) > 6 and rng.random() < 0.7:                 # nicht nach oben oder unten davonlaufen
                    up = 1 if pitch < center else -1
                elif rng.random() < 0.22:
                    up = -up
                v = vel * arc * (1.12 if p % 1.0 >= 0.5 else 0.96) * rng.uniform(0.86, 1.08)
                t = self.when(b, p, 0.014) if abs(p * 2 % 1.0) < 0.01 else LEAD + (b * 4 + p) * self.beat + 0.012
                hold = max(0.09, long * self.beat * (0.90 if long >= 1.0 else 0.84))
                if strong and long >= 1.0 and rng.random() < 0.35:
                    self.piano.play(self.keys, t - 0.058, pitch - 1, 0.07, v * 0.6)
                self.piano.play(self.keys, t, pitch, hold, v)
                if long >= 1.0 and rng.random() < 0.40:
                    q = near(tones, pitch - 4, pitch - 9, pitch - 3)
                    self.piano.play(self.keys, t + 0.005, q, hold, v * 0.70)
            bar += 2

    def button(self, bar, pos, name, long=0.8, vel=0.62):
        """Schlussakkord mit beiden Händen."""
        root, kind = chord(name)
        t = self.when(bar, pos, 0.0, 0.002)
        for i, p in enumerate(voicing(name, None) + [near({(root + 7) % 12}, 74, 68, 82), near({root}, 79, 72, 86)]):
            self.piano.play(self.keys, t + i * 0.004, p, long * self.beat, vel)

    # --- Bass -----------------------------------------------------------------------------------

    def walk(self, first, count, vel=0.80):
        """Viertelläufe: Grundton auf dem Akkordwechsel, davor ein Schritt Anlauf."""
        rng = self.rng
        here = 36.0
        for bar in range(first, first + count):
            names = self.bars[bar % len(self.bars)]
            span = 4 // len(names)
            for beat in range(4):
                root, kind = chord(self.at(bar, beat))
                tones = {(root + k) % 12 for k in TONES[kind]}
                slot = beat % span
                if slot == 0:
                    note = near({root}, here, 28, 47)
                elif slot == span - 1:                                             # Anlauf in den nächsten Grundton
                    nbar, nbeat = (bar, beat + 1) if beat < 3 else (bar + 1, 0)
                    r2, _ = chord(self.at(nbar, nbeat))
                    goal = near({r2}, here, 28, 47)
                    note = goal + int(rng.choice([-1, 1, 1, -2, 7 if goal < 36 else -5]))
                    note = int(np.clip(note, 28, 48))
                else:
                    note = near(tones - {int(here) % 12}, here + rng.choice([-4, -3, 3, 4]), 28, 47)
                here = float(note)
                v = vel * (1.06 if beat in (1, 3) else 1.0) * rng.uniform(0.92, 1.06)
                self.bass.play(self.low, self.when(bar, beat, -0.004, 0.003), note, self.beat * 0.90, v)
                if rng.random() < 0.07 and beat < 3:                                # toter Ton als Schubs
                    self.bass.play(self.low, self.when(bar, beat + 0.5, 0.0, 0.003), note, 0.05, v * 0.55)

    def two(self, first, count, vel=0.80):
        """Halbe: Grundton und Quinte, ab und zu ein Auftakt."""
        rng = self.rng
        here = 34.0
        for bar in range(first, first + count):
            for beat in (0, 2):
                root, kind = chord(self.at(bar, beat))
                fifth = (root + (6 if kind == "o" else 7)) % 12
                same = beat == 2 and len(self.bars[bar % len(self.bars)]) == 1
                note = near({fifth if same else root}, here, 28, 45)
                here = float(note)
                self.bass.play(self.low, self.when(bar, beat, -0.003, 0.003), note, self.beat * 1.55, vel * rng.uniform(0.95, 1.05))
                if rng.random() < 0.22:
                    r2, _ = chord(self.at(bar + (beat + 2) // 4, (beat + 2) % 4))
                    self.bass.play(self.low, self.when(bar, beat + 1.5, 0.0, 0.003), int(np.clip(near({r2}, here, 28, 45) - 1, 28, 47)), self.beat * 0.36, vel * 0.72)

    def bass_solo(self, first, notes, vel=0.98):
        for bar, pos, pitch, long in notes:
            self.bass.play(self.low, self.when(first + bar, pos, 0.004), pitch, long * self.beat * 0.92, vel * self.rng.uniform(0.92, 1.06))

    # --- Besen ----------------------------------------------------------------------------------

    def brush(self, first, count, level=1.0, ride=False, stop=()):
        """Rühren in Halben, Akzent auf 2 und 4, Hi-Hat dazu. stop: Takte ohne Schlagzeug."""
        rng = self.rng
        for bar in range(first, first + count):
            if bar - first in stop:
                continue
            for beat in range(4):
                t = self.when(bar, beat, 0.0, 0.002)
                back = beat % 2 == 1
                self.sweeps.append((t - 0.05 * self.beat, self.beat * 1.02, level * (0.052 if back else 0.036) * rng.uniform(0.9, 1.1)))
                self.brushes.tap(self.kit, t, level * (0.150 if back else 0.055) * rng.uniform(0.85, 1.1))
                if back:
                    self.brushes.hat(self.kit, t, level * 0.115 * rng.uniform(0.9, 1.1))
                    self.brushes.tap(self.kit, self.when(bar, beat + 0.5, 0.0, 0.003), level * 0.070 * rng.uniform(0.7, 1.1))
                elif rng.random() < 0.16:
                    self.brushes.tap(self.kit, self.when(bar, beat + 0.5, 0.0, 0.003), level * 0.052)
                if ride:
                    self.brushes.ride(self.kit, t, level * 0.026 * rng.uniform(0.85, 1.1))
                    if back:
                        self.brushes.ride(self.kit, self.when(bar, beat + 0.5, 0.0, 0.003), level * 0.017)
            if bar - first in (7, 15, 23, 31) and rng.random() < 0.8:              # kleine Überleitung
                for k, pos in enumerate((2.5, 3.0, 3.333, 3.667)):
                    self.brushes.tap(self.kit, LEAD + (bar * 4 + pos) * self.beat, level * (0.07 + 0.025 * k))

    # --- Mischung --------------------------------------------------------------------------------

    def mix(self):
        self.brushes.stir(self.kit, self.sweeps)
        self.keys.filter(lambda f: high(f, 70) * bump(f, 210, 0.9, 1.18) * bump(f, 750, 0.6, 0.86) * bump(f, 2300, 0.8, 1.12) * low(f, 7600, 1))
        self.low.filter(lambda f: high(f, 34) * bump(f, 330, 0.8, 0.80) * bump(f, 760, 0.7, 1.35) * low(f, 3000, 1))
        self.kit.filter(lambda f: high(f, 130) * low(f, 11500, 1))
        for ring, target in ((self.keys, 0.100), (self.low, 0.088), (self.kit, 0.0175)):
            ring.x *= target / np.sqrt(np.mean(ring.x ** 2))
        out = Ring(self.keys.n / RATE)
        out.x = self.keys.x + self.low.x + self.kit.x
        wet = room(self.keys.x * 1.0 + self.low.x * 0.35 + self.kit.x * 1.1, self.rng)
        out.x += wet
        return master(out.x)


def room(x, rng):
    """Kleiner Gastraum aus Holz: ein paar frühe Rückwürfe, danach knapp eine halbe Sekunde Nachhall."""
    n = x.shape[1]
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    m = int(0.75 * RATE)
    t = np.arange(m) / RATE
    dry = np.fft.rfft(x.mean(axis=0))
    out = np.zeros_like(x)
    for c in (0, 1):
        ir = np.zeros(m)
        for d, g in ((0.0091, 0.55), (0.0137, 0.46), (0.0193, 0.40), (0.0262, 0.32), (0.0341, 0.27), (0.0455, 0.20)):
            ir[int((d + rng.uniform(-0.0012, 0.0012)) * RATE)] += g * (1 if rng.random() < 0.6 else -1)
        for lo, hi, t60 in ((90, 500, 0.62), (500, 2000, 0.48), (2000, 7000, 0.30)):   # Höhen verschwinden zuerst
            tail = noise(rng, m, lambda q: high(q, lo) * low(q, hi)) * np.exp(-6.9 * t / t60)
            tail *= np.clip((t - 0.012) / 0.03, 0, 1)
            ir += tail * 0.020
        h = np.fft.rfft(ir, n)
        out[c] = np.fft.irfft(dry * h * high(f, 160, 1) * low(f, 5200, 1), n) * 0.30
    return out


# ---------------------------------------------------------------------------------------------
# Pegel
# ---------------------------------------------------------------------------------------------

def k_weighted(x):
    """K-Bewertung nach ITU-R BS.1770, als Betragsgang im Ring."""
    n = x.shape[1]
    w = 2j * np.pi * np.fft.rfftfreq(n, 1.0 / RATE)
    s = w / (2 * np.pi * 1681.974)
    vh, vb, q = 10 ** (3.99984 / 20), 10 ** (3.99984 / 20 * 0.4996667741545416), 0.7071752369554196
    shelf = (vh * s * s + vb / q * s + 1.0) / (s * s + s / q + 1.0)
    s = w / (2 * np.pi * 38.13547)
    cut = s * s / (s * s + s / 0.5003270373238773 + 1.0)
    return np.stack([np.fft.irfft(np.fft.rfft(c) * np.abs(shelf * cut), n) for c in x])


def loudness(x):
    """Integrierte Lautheit in LUFS mit beiden Schwellen, dazu der Verlauf über je 3 s."""
    y = k_weighted(x) ** 2
    size, hop = int(0.4 * RATE), int(0.1 * RATE)
    total = np.concatenate([[0.0], np.cumsum(y.sum(axis=0))])
    starts = np.arange(0, x.shape[1] - size, hop)
    power = (total[starts + size] - total[starts]) / size
    level = -0.691 + 10 * np.log10(np.maximum(power, 1e-12))
    keep = power[level > -70.0]
    gate = -0.691 + 10 * np.log10(keep.mean()) - 10.0
    value = -0.691 + 10 * np.log10(power[level > gate].mean())
    size3 = 3 * RATE
    starts = np.arange(0, x.shape[1] - size3, RATE)
    short = -0.691 + 10 * np.log10(np.maximum((total[starts + size3] - total[starts]) / size3, 1e-12))
    return value, short


def true_peak(x):
    """Höchster Wert bei vierfacher Abtastung (dBTP)."""
    top = 0.0
    step = 1 << 18
    for c in x:
        for i in range(0, len(c), step):
            part = np.take(c, range(i - 256, i + step + 256), mode="wrap")
            spec = np.fft.rfft(part)
            up = np.fft.irfft(np.concatenate([spec, np.zeros(len(part) * 2 + 1 - len(spec))]), len(part) * 4) * 4
            top = max(top, float(np.max(np.abs(up[1024:-1024]))))
    return 20 * math.log10(max(top, 1e-9))


def master(x):
    """Auf Lautheit bringen; Spitzen fängt ein vorausschauender Begrenzer, der im Ring rechnet."""
    for i in range(4):
        x = x * 10 ** ((LOUDNESS - loudness(x)[0]) / 20)
        ceiling = 10 ** ((PEAK - 0.4) / 20)
        need = np.minimum(1.0, ceiling / np.maximum(np.max(np.abs(x), axis=0), 1e-9))
        hold = int(0.004 * RATE)
        low_ = need.copy()
        for s in range(0, 9):                        # laufendes Minimum über ±hold
            d = min(1 << s, hold)
            low_ = np.minimum(low_, np.minimum(np.roll(low_, d), np.roll(low_, -d)))
        width = hold * 2 + 1
        c = np.concatenate([low_[-hold - 1:], low_, low_[:hold]])
        smooth = np.cumsum(c)
        gain = ((smooth[width:] - smooth[:-width]) / width)[:x.shape[1]]
        if i == 0:
            print("PUB Begrenzer: höchstens %.1f dB, %.2f %% der Zeit über 1 dB" % (-20 * math.log10(gain.min()), 100.0 * np.mean(gain < 0.891)))
        x = x * gain
    return x


# ---------------------------------------------------------------------------------------------
# Stücke
# ---------------------------------------------------------------------------------------------

def fifteen_minutes():
    """„Fifteen Minute Stand-up“: mittelschneller Swing in F, 32 Takte AABA, dreimal, dazu vier Takte Schluss."""
    a1 = [["F6", "D7"], ["Gm7", "C7"], ["Am7", "D7"], ["Gm7", "C7"], ["F7"], ["Bb6", "Bo"], ["F6", "D7"], ["Gm7", "C7"]]
    a2 = a1[:6] + [["Gm7", "C7"], ["F6"]]
    b = [["A7"], ["A7"], ["D7"], ["D7"], ["G7"], ["G7"], ["Gm7"], ["C7"]]
    form = a1 + a2 + b + a2
    end = [["F6", "D7"], ["Gm7", "C7"], ["F6", "C7"], ["F6"]]
    g = Band(122.0, form * 3 + end, 0.63, 4242)

    theme = [
        (0, 0.5, 72, .5), (0, 1, 74, .5), (0, 1.5, 77, 1.5), (0, 3, 74, .5), (0, 3.5, 72, .5),
        (1, 0, 70, 1.0), (1, 1.5, 67, .5), (1, 2, 70, .5), (1, 2.5, 69, 1.0),
        (2, 0.5, 72, .5), (2, 1, 74, .5), (2, 1.5, 76, 1.5), (2, 3, 75, .5), (2, 3.5, 72, .5),
        (3, 0, 74, 1.0), (3, 1.5, 70, .5), (3, 2, 67, .5), (3, 2.5, 64, 1.0),
        (4, 0.5, 65, .5), (4, 1, 69, .5), (4, 1.5, 72, .5), (4, 2, 75, 1.5, "g"),
        (5, 0, 74, 1.0), (5, 1.5, 70, .5), (5, 2, 74, .5), (5, 2.5, 77, 1.0), (5, 3.5, 74, .5),
    ]
    turn = theme + [(6, 0, 72, 1.0), (6, 1.5, 69, .5), (6, 2, 66, .5), (6, 2.5, 69, .5), (6, 3, 72, .5), (6, 3.5, 75, .5),
                    (7, 0, 74, .5), (7, .5, 70, .5), (7, 1, 67, .5), (7, 1.5, 70, .5), (7, 2, 69, .5), (7, 2.5, 67, .5), (7, 3, 64, .5)]
    close = theme + [(6, 0.5, 70, .5), (6, 1, 74, .5), (6, 1.5, 77, .5), (6, 2, 76, .5), (6, 2.5, 74, .5), (6, 3, 70, .5), (6, 3.5, 67, .5),
                     (7, 0, 69, .5), (7, .5, 65, 1.0), (7, 2.5, 65, .4)]
    bridge = [
        (0, 0, 73, 1.5), (0, 1.5, 76, .5), (0, 2, 79, 1.5), (0, 3.5, 76, .5), (1, 0, 76, 1.0), (1, 1.5, 73, .5), (1, 2, 69, 1.5),
        (2, 0, 72, 1.5), (2, 1.5, 74, .5), (2, 2, 78, 1.5), (2, 3.5, 74, .5), (3, 0, 76, 1.0), (3, 1.5, 72, .5), (3, 2, 69, 1.5),
        (4, 0, 71, 1.5), (4, 1.5, 74, .5), (4, 2, 77, 1.5), (4, 3.5, 74, .5), (5, 0, 76, 1.0), (5, 1.5, 71, .5), (5, 2, 67, 1.5),
        (6, 0, 70, .5), (6, .5, 74, .5), (6, 1, 77, .5), (6, 1.5, 79, .5), (6, 2, 82, 1.0, "g"), (6, 3, 81, .5), (6, 3.5, 79, .5),
        (7, 0, 76, .5), (7, .5, 72, .5), (7, 1, 70, .5), (7, 1.5, 67, .5), (7, 2, 69, .5), (7, 2.5, 70, .5), (7, 3, 71, .5),
    ]
    charleston = [[(0, 1.2), (1.5, .5)], [(0.5, .4), (2, 1.0)], [(0, .5), (1.5, 1.4)], [(1, .4), (2.5, 1.0)], [(0, 2.4)]]
    push = charleston + [[(1.5, .4), (3.5, .6)], [(0.5, .4), (1.5, .4), (3, .5)]]

    # 1. Durchgang: Thema, der Bass in Halben, im Mittelteil läuft er
    g.melody(0, turn)
    g.melody(8, close)
    g.melody(16, bridge, 0.62)
    g.melody(24, close, 0.70)
    g.comp(0, 32, charleston, 0.36)
    g.two(0, 16)
    g.walk(16, 16)
    g.brush(0, 32)
    # 2. Durchgang: Klaviersolo über laufendem Bass
    g.solo(32, 16, None, 0.62, 74.0, 0.60)
    g.solo(48, 16, None, 0.85, 77.0, 0.66)
    g.comp(32, 32, push, 0.33)
    g.walk(32, 32)
    g.brush(32, 32, 1.0, True)
    # 3. Durchgang: Bass und Klavier wechseln sich ab, dann das Thema zweistimmig
    talk = [(0, 0.5, 41, .5), (0, 1, 45, .5), (0, 1.5, 48, 1.0), (0, 3, 50, .5), (0, 3.5, 48, .5), (1, 0, 46, 1.0), (1, 1.5, 43, .5), (1, 2, 40, .5), (1, 2.5, 43, 1.0),
            (2, 0, 45, .5), (2, .5, 48, .5), (2, 1, 52, 1.0), (2, 2.5, 50, .5), (2, 3, 48, .5), (2, 3.5, 45, .5), (3, 0, 43, .5), (3, .5, 46, .5), (3, 1, 50, 1.0), (3, 2, 48, 1.5)]
    g.bass_solo(64, talk)
    g.solo(68, 4, None, 0.80, 76.0, 0.62)
    g.walk(68, 4)
    g.bass_solo(72, [(b, p, n + (0 if b != 3 else -2), d) for b, p, n, d in talk])
    g.solo(76, 4, None, 0.80, 78.0, 0.64)
    g.walk(76, 4)
    g.comp(64, 16, [[(0, .5)], [(1.5, .5)], [(0, .4), (2.5, .5)]], 0.32, True)
    g.solo(80, 8, None, 0.70, 76.0, 0.62)
    g.comp(80, 8, push, 0.34)
    g.walk(80, 8)
    g.melody(88, close, 0.72, True)
    g.comp(88, 8, charleston, 0.34)
    g.walk(88, 8)
    g.brush(64, 16, 0.86)
    g.brush(80, 16, 1.04, True)
    # Schluss: dreimal dieselbe Wendung, Knopf auf die Eins, dann Luft bis zum Anfang
    g.melody(96, [(0, 0.5, 72, .5), (0, 1, 74, .5), (0, 1.5, 77, .5), (0, 2.5, 74, .5), (0, 3, 72, .5),
                  (1, 0.5, 70, .5), (1, 1, 74, .5), (1, 1.5, 77, .5), (1, 2.5, 76, .5), (1, 3, 72, .5),
                  (2, 0.5, 72, .5), (2, 1, 74, .5), (2, 1.5, 77, .5), (2, 2, 76, .5), (2, 2.5, 74, .5), (2, 3, 72, .5), (2, 3.5, 76, .5)], 0.66)
    g.comp(96, 3, [[(0, .5), (1.5, .5)]], 0.36)
    g.walk(96, 3)
    g.button(99, 0.0, "F6")
    g.bass.play(g.low, g.when(99, 0.0), 41, g.beat * 0.8, 0.9)
    g.brush(96, 3)
    g.brushes.tap(g.kit, g.when(99, 0.0), 0.18)
    return g.mix()


def round_on_the_intern():
    """„This Round's on the Intern“: langsamer Blues in B, zwölf Takte, sechsmal."""
    blues = [["Bb7"], ["Eb7"], ["Bb7"], ["Bb7"], ["Eb7"], ["Eo"], ["Bb7"], ["G7"], ["Cm7"], ["F7"], ["Bb7", "G7"], ["Cm7", "F7"]]
    g = Band(88.0, blues * 5 + blues[:10] + [["Bb7", "F7"], ["Bb7"]], 0.667, 1977)
    call = [(0, 1.5, 65, .5), (0, 2, 67, .5), (0, 2.5, 70, .5), (0, 3, 74, 1.0, "g"),
            (1, 0, 73, 1.0), (1, 1.5, 70, .5), (1, 2, 67, 1.0), (1, 3.5, 65, .5),
            (2, 0, 70, 1.5), (2, 1.5, 65, .5), (2, 2, 67, .5), (2, 2.5, 70, .5), (2, 3, 74, .5, "g"), (2, 3.5, 77, 1.5)]
    answer = [(4, 1.5, 65, .5), (4, 2, 67, .5), (4, 2.5, 70, .5), (4, 3, 73, 1.0),
              (5, 0, 73, .5), (5, .5, 70, .5), (5, 1, 67, 1.0), (5, 2.5, 64, .5), (5, 3, 67, .5), (5, 3.5, 68, .5),
              (6, 0, 74, 1.5, "g"), (6, 1.5, 70, .5), (6, 2, 67, .5), (6, 2.5, 65, 1.5),
              (7, 1.5, 71, .5), (7, 2, 74, .5), (7, 2.5, 77, .5), (7, 3, 80, .5), (7, 3.5, 79, .5)]
    home = [(8, 0, 75, 1.5), (8, 1.5, 72, .5), (8, 2, 70, .5), (8, 2.5, 67, 1.5),
            (9, 0, 69, .5), (9, .5, 72, .5), (9, 1, 75, 1.0), (9, 2.5, 74, .5), (9, 3, 72, .5), (9, 3.5, 69, .5)]
    around = home + [(10, 0, 70, 1.0), (10, 2, 74, .333, "g"), (10, 2.333, 71, .333), (10, 2.667, 67, .333), (10, 3, 65, 1.0),
                     (11, 0, 67, .5), (11, .5, 70, .5), (11, 1, 72, 1.0), (11, 2, 69, 1.5)]
    # Liegende Akkorde mit kleinem Schubs, später der wiegende Shuffle
    lay = [[(0, 1.4), (2, 1.4)], [(1, .5), (3, .5)], [(0, 2.6)], [(1.5, 1.2), (3, .5)]]
    shuffle = [[(0, .5), (1, .4), (1.5, .4), (2, .5), (3, .4), (3.5, .4)], [(1, .4), (1.5, .4), (3, .4), (3.5, .4)], [(0, .8), (1.5, .4), (3, .5)]]
    root = NAMES["Bb"]

    g.melody(0, call + answer + around, 0.60)
    g.comp(0, 12, lay, 0.33)
    g.two(0, 12)
    g.brush(0, 12, 0.92)

    g.solo(12, 12, root, 0.45, 72.0, 0.58)
    g.comp(12, 12, lay, 0.33)
    g.walk(12, 12, 0.78)
    g.brush(12, 12)

    g.solo(24, 12, root, 0.80, 77.0, 0.66)
    g.comp(24, 12, shuffle, 0.34)
    g.walk(24, 12, 0.82)
    g.brush(24, 12, 1.06, True)

    # Der Bass erzählt, das Klavier tupft nur
    g.bass_solo(36, [(0, 0, 46, 1.0), (0, 1.5, 41, .5), (0, 2, 43, .5), (0, 2.5, 46, 1.5), (1, 0.5, 51, .5), (1, 1, 49, 1.0), (1, 2, 46, .5), (1, 2.5, 43, 1.0),
                     (2, 0, 46, .5), (2, .5, 50, .5), (2, 1, 53, 1.5), (2, 3, 50, .5), (2, 3.5, 46, .5), (3, 0, 44, 2.0), (3, 2.5, 41, .5), (3, 3, 43, .5), (3, 3.5, 44, .5),
                     (4, 0, 51, 1.0), (4, 1.5, 49, .5), (4, 2, 46, .5), (4, 2.5, 43, 1.0), (5, 0, 40, 1.0), (5, 1, 43, 1.0), (5, 2, 46, .5), (5, 2.5, 49, 1.0),
                     (6, 0, 50, 1.5), (6, 1.5, 46, .5), (6, 2, 43, .5), (6, 2.5, 41, 1.0), (7, 0, 43, .5), (7, .5, 47, .5), (7, 1, 50, 1.0), (7, 2.5, 47, .5), (7, 3, 43, 1.0)])
    g.walk(44, 4, 0.82)
    g.solo(44, 4, root, 0.55, 74.0, 0.58)
    g.comp(36, 12, [[(1, .4), (3, .4)], [(1, .4)], [(3, .4), (3.5, .4)]], 0.30, True)
    g.brush(36, 12, 0.80)

    g.solo(48, 12, root, 0.95, 78.0, 0.68)
    g.comp(48, 12, shuffle, 0.35)
    g.walk(48, 12, 0.84)
    g.brush(48, 12, 1.10, True)

    g.melody(60, call + answer + home, 0.68, True)
    g.melody(70, [(0, 0, 70, 1.0), (0, 2, 74, .333, "g"), (0, 2.333, 72, .333), (0, 2.667, 69, .333), (0, 3, 65, .5), (0, 3.5, 69, .5)], 0.64)
    g.comp(60, 10, lay, 0.34)
    g.comp(70, 1, [[(0, .8), (2, .8)]], 0.36)
    g.walk(60, 11, 0.82)
    g.brush(60, 11)
    g.button(71, 0.0, "Bb7", 1.2, 0.56)
    g.bass.play(g.low, g.when(71, 0.0), 34, g.beat * 1.2, 0.9)
    g.brushes.tap(g.kit, g.when(71, 0.0), 0.16)
    return g.mix()


PIECES = {"pub_fifteen_minute_standup": fifteen_minutes, "pub_round_on_the_intern": round_on_the_intern}


# ---------------------------------------------------------------------------------------------
# Schreiben und Messen
# ---------------------------------------------------------------------------------------------

def save(name, x):
    os.makedirs(OUT, exist_ok=True)
    sound = aud.Sound.buffer(np.ascontiguousarray(x.T.astype(np.float32)), RATE)
    sound.write(os.path.join(OUT, name + ".ogg"), RATE, aud.CHANNELS_STEREO, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, BITRATE, 16384)


def read(path):
    return np.asarray(aud.Sound.file(path).data(), np.float64).T


def measure(name, x):
    value, short = loudness(x)
    n = x.shape[1]
    ring = x[:, -2205:]
    jump = float(np.max(np.abs(x[:, 0] - x[:, -1])))
    usual = float(np.percentile(np.abs(np.diff(x, axis=1)), 99))
    quiet = 20 * math.log10(max(float(np.sqrt(np.mean(ring ** 2))), 1e-9))
    left, right = x
    wide = float(np.corrcoef(left, right)[0, 1])
    print("PUB %s: %.2f s, %.2f LUFS (je 3 s: %.1f bis %.1f), Spitze %.2f dBTP, Naht: Sprung %.5f (99 %% aller Schritte < %.5f), Pegel davor %.1f dBFS, links/rechts %.2f, Mittelwert %.5f" % (
        name, n / RATE, value, np.percentile(short, 5), np.percentile(short, 95), true_peak(x), jump, usual, quiet, wide, float(x.mean())))


def main(args):
    for piece, build in PIECES.items():
        file = os.path.join(OUT, piece + ".ogg")
        if "--check" not in args:
            made = build()
            measure(piece + " (gerechnet)", made)
            save(piece, made)
            if "--wav" in args:
                with wave.open(os.path.join(args[args.index("--wav") + 1], piece + ".wav"), "wb") as w:
                    w.setnchannels(2)
                    w.setsampwidth(2)
                    w.setframerate(RATE)
                    w.writeframes((np.clip(made.T, -1, 1) * 32767).astype("<i2").tobytes())
        measure(piece + " (.ogg)", read(file))
        print("PUB %s: %d kB" % (piece, os.path.getsize(file) // 1024))


if __name__ == "__main__":
    main(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
