"""Klänge der Robotaxis, die auf einen Menschen warten, selbst gerechnet (keine fremden Aufnahmen).

Aufruf (Blender liefert Python mit numpy):
  blender -b --factory-startup -P tools/build_taxi_sound.py

taxi_plea  bittet kleinlaut um Hilfe, taxi_joy freut sich, taxi_no: falsches CAPTCHA, taxi_arm: Tablet klappt aus,
cone_pop   Pylon löst sich von der Haube. Alles nach assets/audio/, dort findet es core/sfx.gd.
"""
import os
import wave

import numpy as np

RATE = 44100
ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
rng = np.random.default_rng(23)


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


def put(out, x, at, gain=1.0):
    i = int(at * RATE)
    n = min(len(x), len(out) - i)
    if n > 0:
        out[i:i + n] += x[:n] * gain


def hz(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def voice(a, b, seconds, wobble=0.0, soft=0.35):
    """Eine Silbe der Bordstimme: runder Synthesizer-Ton, der von a nach b gleitet, mit offenem „o“ als Formant."""
    t = time(seconds)
    u = np.clip(t / seconds, 0, 1)
    f = hz(a) * (hz(b) / hz(a)) ** (u * u * (3 - 2 * u))
    f = f * (1 + wobble * 0.018 * np.sin(2 * np.pi * 6.2 * t) * u)
    ph = 2 * np.pi * np.cumsum(f) / RATE
    x = np.sin(ph) + soft * np.sin(2 * ph) + soft * 0.45 * np.sin(3 * ph) + soft * 0.18 * np.sin(5 * ph)
    env = np.minimum(t / 0.012, 1) * np.minimum((seconds - t) / 0.06, 1) ** 0.8 * (0.75 + 0.25 * np.exp(-t * 9))
    return band(x * env, 180, 3800)


def room(x, tail=0.35, gain=0.16):
    """Kleine Kabine: ein paar kurze Reflexionen"""
    out = np.concatenate([x, np.zeros(int(RATE * tail))])
    dry = out.copy()
    for d, g in ((0.013, 0.5), (0.023, 0.4), (0.037, 0.3), (0.061, 0.2), (0.097, 0.12)):
        n = int(d * RATE)
        out[n:] += dry[:-n] * g * gain * 3
    return out


def plea():
    """„Uh-oh … sorry?“: fallende Terz, dann eine vorsichtige Frage nach oben"""
    out = np.zeros(int(RATE * 1.25))
    put(out, voice(76, 76, 0.13), 0.00, 0.9)
    put(out, voice(72, 71, 0.26, 0.8), 0.17, 1.0)
    put(out, voice(67, 68, 0.12), 0.62, 0.7)
    put(out, voice(69, 76, 0.24, 0.5), 0.77, 0.75)
    return room(out)


def joy():
    """Lauf nach oben, Triller und ein Juchzer"""
    out = np.zeros(int(RATE * 1.35))
    for i, n in enumerate((72, 76, 79, 84)):
        put(out, voice(n, n + 0.3, 0.105), 0.095 * i, 0.8)
    for i in range(4):
        put(out, voice(86 if i % 2 else 84, 86 if i % 2 else 84, 0.062), 0.42 + 0.058 * i, 0.6)
    put(out, voice(79, 91, 0.30, 1.0), 0.70, 0.95)
    for i, n in enumerate((96, 100, 103)):
        t = time(0.45)
        put(out, np.sin(2 * np.pi * hz(n) * t) * np.exp(-t * 11) * np.minimum(t / 0.002, 1), 0.98 + 0.05 * i, 0.20)
    return room(out)


def no():
    """Zwei weiche, tiefe Töne: tut ihm leid"""
    out = np.zeros(int(RATE * 0.62))
    put(out, voice(64, 63, 0.17, 0.0, 0.6), 0.0, 0.9)
    put(out, voice(58, 56, 0.30, 1.0, 0.6), 0.21, 1.0)
    return room(out, 0.2)


def arm():
    """Kleiner Stellmotor fährt aus, am Ende ein Klack"""
    s = 0.95
    t = time(s)
    speed = np.minimum(t / 0.12, 1) * np.minimum((s - t) / 0.14, 1) ** 0.7
    f = 190 + 330 * speed + 14 * np.sin(2 * np.pi * 9 * t)
    ph = 2 * np.pi * np.cumsum(f) / RATE
    x = 0.5 * np.sign(np.sin(ph)) * 0.35 + 0.4 * np.sin(2 * ph) + 0.25 * np.sin(3.02 * ph)
    x = band(x, 260, 3000) * speed * 0.7 + band(rng.normal(0, 1, len(t)), 1500, 6000) * speed * 0.10
    out = np.concatenate([x, np.zeros(int(RATE * 0.35))])
    for at, g in ((s - 0.05, 0.9), (s + 0.045, 0.4)):
        c = time(0.09)
        put(out, band(rng.normal(0, 1, len(c)), 700, 5200) * np.exp(-c * 75) + 0.8 * np.sin(2 * np.pi * 420 * c) * np.exp(-c * 60), at, g)
    return out


def pop():
    """Gummi quietscht auf Lack, dann löst sich der Saugnapf"""
    out = np.zeros(int(RATE * 0.62))
    t = time(0.20)
    f = 620 + 520 * (t / 0.20) ** 2 + 40 * np.sin(2 * np.pi * 34 * t)
    ph = 2 * np.pi * np.cumsum(f) / RATE
    put(out, band(np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * rng.normal(0, 1, len(t)), 500, 4500) * np.minimum(t / 0.05, 1) * (0.6 + 0.4 * np.sin(2 * np.pi * 27 * t)), 0.0, 0.30)
    t = time(0.17)
    f = 170 + 640 * (t / 0.17) ** 1.4
    put(out, np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 17) * np.minimum(t / 0.002, 1), 0.20, 1.0)
    n = int(RATE * 0.12)
    put(out, band(rng.normal(0, 1, n), 300, 3200) * np.exp(-time(0.12) * 48), 0.20, 0.45)
    for k in range(3):                                                          # wackelt in den Händen nach
        c = time(0.06)
        put(out, np.sin(2 * np.pi * (150 - 12 * k) * c) * np.exp(-c * 45), 0.34 + 0.07 * k, 0.22 - 0.06 * k)
    return out


for name, make, peak in (("taxi_plea", plea, 0.55), ("taxi_joy", joy, 0.6), ("taxi_no", no, 0.55), ("taxi_arm", arm, 0.5), ("cone_pop", pop, 0.75)):
    save(name, make(), peak)
