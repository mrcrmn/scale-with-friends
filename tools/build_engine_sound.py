"""Motorklang des Vans: rechnet die Schleifen und Einzelgeräusche nach assets/audio/engine/.

Aufruf (Blender liefert Python mit numpy):
  blender -b --factory-startup -P tools/build_engine_sound.py

Modell: Vierzylinder-Viertakter, vier Zündungen je Arbeitsspiel (720° Kurbelwinkel). Jede Zündung
schickt einen Druckstoß in den Auspuff; Resonanzen und Schalldämpfer formen daraus das Brummen.
Unter Last kommt das Ansauggeräusch dazu, dazu immer etwas Ventiltrieb. Zylinder sind leicht
ungleich und jede Zündung streut etwas, sonst klingt es nach Synthesizer.

Alle Schleifen haben CYCLE_FRAMES Werte je Arbeitsspiel, egal bei welcher Drehzahl sie gerechnet
sind. Spielt man sie mit derselben Rate, laufen sie auf den Abtastwert genau im selben Kurbelwinkel,
und Überblenden erzeugt keine Schwebung. Jede Schleife hat ganze Arbeitsspiele, und alles wird im
Frequenzbereich (also periodisch) gerechnet: Anfang und Ende passen nahtlos zusammen.
Namen, Drehzahlen und CYCLE_FRAMES stehen auch in vehicles/van/engine_mix.gd.
"""
import os
import sys
import wave

import numpy as np

CYCLE_FRAMES = 2048
RATE = 44100          # nur Nennwert der Schleifen; die wahre Rate ergibt sich aus der Drehzahl
GUARD = 8             # Werte hinter dem Schleifenende: Godots Interpolation liest dort weiter
LOUDNESS = -17.0      # K-bewertete Lautheit aller Schleifen (dBFS)
PHASE_RPM = 2400.0    # Phasenlage der Filter: für alle Schichten gleich, siehe filter_response()
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "engine")

# Name, Drehzahl, Arbeitsspiele, Last. Ungleiche Längen: die Muster wiederholen sich nie gemeinsam.
LOOPS = [
    ("idle", 850, 17, "idle"),
    ("load_1500", 1500, 16, "load"),
    ("load_2400", 2400, 21, "load"),
    ("load_3500", 3500, 25, "load"),
    ("load_4900", 4900, 31, "load"),
    ("coast_1500", 1500, 15, "coast"),
    ("coast_2400", 2400, 19, "coast"),
    ("coast_3500", 3500, 23, "coast"),
    ("coast_4900", 4900, 29, "coast"),
]

# Ungleiche Zylinder (Zündfolge): Stärke und Versatz in Grad, macht den Klang kernig.
# Jeder zweite hängt an einem längeren Krümmerrohr (siehe exhaust_response).
CYLINDER_GAIN = np.array([1.0, 0.80, 0.86, 0.68])
CYLINDER_SHIFT = np.array([0.0, 7.0, -7.0, 11.0])

# Je Betriebsart: Streuung der Zündungen, Auspuff, Ansaugung, Ventiltrieb, Rauschen, Verzerrung
VOICES = {
    "idle": dict(gain_jitter=0.13, angle_jitter=1.8, low=0.75, mid=0.75, thin=38.0, dark=850.0, intake=0.12,
                 valves=0.060, hiss=0.07, drive=0.9),
    "load": dict(gain_jitter=0.06, angle_jitter=0.9, low=0.60, mid=1.0, thin=42.0, dark=1300.0, intake=0.60,
                 valves=0.022, hiss=0.17, drive=1.6),
    "coast": dict(gain_jitter=0.20, angle_jitter=1.8, low=0.15, mid=0.85, thin=130.0, dark=900.0, intake=0.05,
                  valves=0.060, hiss=0.10, drive=0.6),
}


def resonance(f, f0, q, gain):
    """Glockenförmige Anhebung um f0 (analoge Übertragungsfunktion eines Resonators)."""
    s = 1j * f / f0
    return gain * (s / q) / (s * s + s / q + 1.0)


def lowpass(f, fc, order=1):
    return 1.0 / (1.0 + 1j * f / fc) ** order


def highpass(f, fc, order=1):
    s = 1j * f / fc
    return (s / (1.0 + s)) ** order


def exhaust_response(f, voice, bright=1.0, long_pipe=False):
    """Rohr, Schalldämpfer und Endrohr eines braven Lieferwagens. Kurzes und langes Krümmerrohr
    haben ihre Resonanzen an verschiedenen Stellen. bright: oben offener bei hoher Drehzahl."""
    k = 0.86 if long_pipe else 1.0
    h = voice["low"] * (0.55 + resonance(f, 92.0, 1.2, 0.8))
    h = h + voice["mid"] * (resonance(f, 178.0 * k, 1.8, 0.9) + resonance(f, 300.0 * k, 2.2, 1.15)
                            + resonance(f, 455.0 * k, 2.6, 1.0) + resonance(f, 690.0 * k, 2.8, 0.75)
                            + resonance(f, 1150.0 * k, 2.5, 0.45))
    return h * lowpass(f, voice["dark"] * bright, 2) * highpass(f, voice["thin"], 2)


def intake_response(f):
    """Luftfilterkasten und Ansaugrohr: hohles Röhren in der Mitte."""
    h = resonance(f, 265.0, 2.6, 1.0) + resonance(f, 480.0, 3.2, 0.75) + resonance(f, 820.0, 3.0, 0.4)
    return h * lowpass(f, 2600.0, 2)


def filter_response(f, rpm, response):
    """Betrag des Filters bei der echten Frequenz, Phase aber wie bei PHASE_RPM. So liegen gleiche
    Motorordnungen in allen Schichten gleich, und beim Überblenden löscht sich nichts aus."""
    return np.abs(response(f)) * np.exp(1j * np.angle(response(f * PHASE_RPM / rpm)))


def pulse(f, rise, fall):
    """Spektrum eines Druckstoßes: steigt in rise, fällt in fall Sekunden (Fläche 1)."""
    return 1.0 / ((1.0 + 2j * np.pi * f * rise) * (1.0 + 2j * np.pi * f * fall))


def impulses(freqs, times, gains):
    """Spektrum einzelner Stöße an beliebigen Zeitpunkten (genauer als ein Wert im Raster)."""
    out = np.zeros(len(freqs), complex)
    for t, g in zip(times, gains):
        out += g * np.exp(-2j * np.pi * freqs * t)
    return out


def noise(rng, freqs):
    n = len(freqs)
    return (rng.standard_normal(n) + 1j * rng.standard_normal(n)) / np.sqrt(2.0)


def k_weight(f):
    """Betrag der K-Bewertung (ITU-R BS.1770), damit „gleich laut“ auch so klingt."""
    z = np.exp(-2j * np.pi * np.minimum(f, 23900.0) / 48000.0)
    a = (1.53512485958697 - 2.69169618940638 * z + 1.19839281085285 * z * z) \
        / (1.0 - 1.69065929318241 * z + 0.73248077421585 * z * z)
    b = (1.0 - 2.0 * z + z * z) / (1.0 - 1.99004745483398 * z + 0.99007225036621 * z * z)
    return np.abs(a * b)


def loudness(x, rate):
    spec = np.fft.rfft(x) * k_weight(np.fft.rfftfreq(len(x), 1.0 / rate))
    power = 2.0 * np.sum(np.abs(spec) ** 2) / len(x) ** 2
    return 10.0 * np.log10(power + 1e-20) - 0.691


def normalize(x, rate, target, ceiling=0.89):
    y = x * 10.0 ** ((target - loudness(x, rate)) / 20.0)
    peak = np.max(np.abs(y))
    return y if peak <= ceiling else ceiling * np.tanh(y / ceiling * 1.0)


def loop(rpm, cycles, kind, seed):
    """Eine Schleife mit ganzen Arbeitsspielen bei fester Drehzahl."""
    voice = VOICES[kind]
    rng = np.random.default_rng(seed)
    n = cycles * CYCLE_FRAMES
    length = cycles * 120.0 / rpm            # Sekunden
    rate = n / length                        # echte Rate bei dieser Drehzahl
    f = np.fft.rfftfreq(n, 1.0 / rate)
    scale = n                                # Spektren stehen auf „Amplitude je Zündung“
    fires = cycles * 4
    cyl = np.arange(fires) % 4
    angle = np.arange(fires) * 180.0 + CYLINDER_SHIFT[cyl] + rng.normal(0.0, voice["angle_jitter"], fires)
    gain = CYLINDER_GAIN[cyl] * (1.0 + rng.normal(0.0, voice["gain_jitter"], fires))
    if kind == "idle":
        # Leichter Unrundlauf: jedes vierte bis sechste Arbeitsspiel zündet ein Zylinder schwach
        gain[rng.choice(fires, cycles // 5, replace=False)] *= 0.55
    times = angle / (6.0 * rpm)
    slow = (1500.0 / rpm) ** 0.5
    bright = (rpm / 2400.0) ** 0.5
    fire_time = 30.0 / rpm

    # Auspuff: kurzer Stoß plus Ausschieben, bei hoher Drehzahl steiler
    shape = 0.85 * pulse(f, 0.0003 * slow, 0.0011 * slow) + 0.15 * pulse(f, 0.0025 * slow, 0.007 * slow)
    out = np.zeros(len(f), complex)
    for long_pipe in (False, True):
        own = (cyl % 2 == 1) == long_pipe
        out += impulses(f, times[own], gain[own]) * scale / rate / fire_time * shape \
            * filter_response(f, rpm, lambda x: exhaust_response(x, voice, bright, long_pipe))

    # Ansaugung: Gegenstoß eine halbe Umdrehung später und Rauschen, das mit den Ventilen atmet
    sucked = impulses(f, times + 0.45 * fire_time, gain) * scale / rate
    out += voice["intake"] * 0.8 * sucked * pulse(f, 0.0011 * slow, 0.0022 * slow) \
        * filter_response(f, rpm, intake_response) / fire_time
    phase = 2.0 * np.pi * np.arange(n) / CYCLE_FRAMES * 4.0
    breath = 0.35 + 0.65 * np.clip(np.sin(phase - 0.6), 0.0, 1.0) ** 1.5
    band = np.abs(resonance(f, 420.0, 0.8, 1.0) + resonance(f, 1250.0, 0.9, 0.6)) * np.abs(lowpass(f, 2600.0, 2))
    air = np.fft.irfft(noise(rng, f) * band * np.sqrt(n) * np.sqrt(rate / 22050.0), n) * breath

    # Ventiltrieb: acht leise Ticks je Arbeitsspiel
    ticks = cycles * 8
    tick_t = (np.arange(ticks) * 90.0 + 31.0 + rng.normal(0.0, 1.5, ticks)) / (6.0 * rpm)
    tick_g = rng.uniform(0.5, 1.0, ticks) * np.tile([1.0, 0.6], ticks // 2)
    tick = np.abs(resonance(f, 1900.0, 2.0, 1.0) + resonance(f, 3100.0, 2.5, 0.7)) * np.abs(lowpass(f, 4200.0, 2))
    metal = np.fft.irfft(impulses(f, tick_t, tick_g) * tick * scale / rate, n)

    x = np.fft.irfft(out, n)
    x = x / np.sqrt(np.mean(x ** 2))
    air = air / np.sqrt(np.mean(air ** 2))
    metal = metal / np.sqrt(np.mean(metal ** 2))
    # Sanfte Sättigung gibt Körper; danach Obertöne über 7 kHz weg (kein Aliasing beim Hochspielen)
    x = np.tanh(x * 0.55 * voice["drive"]) / (0.55 * voice["drive"])
    x = x + voice["hiss"] * air + voice["valves"] * metal
    spec = np.fft.rfft(x) * np.abs(lowpass(f, 6000.0, 2)) / (1.0 + (f / 8500.0) ** 16)
    spec[0] = 0.0
    x = np.fft.irfft(spec, n)
    return normalize(x, rate, LOUDNESS), rate


# ---------------------------------------------------------------------------
# Einzelgeräusche
# ---------------------------------------------------------------------------

def band_noise(rng, n, lo, hi):
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    x = np.fft.irfft(noise(rng, f) * np.abs(highpass(f, lo, 2) * lowpass(f, hi, 2)) * np.sqrt(n), n)
    return x / np.max(np.abs(x))


def fade(x, start=0.002, end=0.02):
    a, b = int(start * RATE), int(end * RATE)
    x = x.copy()
    x[:a] *= np.linspace(0.0, 1.0, a) ** 2
    x[-b:] *= np.linspace(1.0, 0.0, b) ** 2
    return x


def starter():
    """Anlasser: surrt, wird bei jeder Verdichtung kurz langsamer; am Ende springt der Motor an."""
    rng = np.random.default_rng(11)
    n = int(0.62 * RATE)
    t = np.arange(n) / RATE
    squeeze = 0.5 - 0.5 * np.cos(2.0 * np.pi * 7.6 * t)          # Verdichtung bei rund 230 U/min
    speed = (1.0 - 0.6 * np.exp(-t * 22.0)) * (1.0 - 0.17 * squeeze) * (1.0 + 0.12 * t)
    turn = 2.0 * np.pi * np.cumsum(speed) / RATE
    whirr = np.sin(turn * 178.0) + 0.5 * np.sin(turn * 356.0 + 0.7) + 0.32 * np.sin(turn * 534.0) \
        + 0.18 * np.sin(turn * 890.0 + 0.3)
    thump = np.sin(2.0 * np.pi * 62.0 * t) * squeeze ** 3
    x = whirr * (0.42 + 0.34 * squeeze) + 0.8 * thump + band_noise(rng, n, 500.0, 2400.0) * (0.12 + 0.3 * squeeze)
    click = np.exp(-t * 130.0) * np.sin(2.0 * np.pi * 640.0 * t)  # Magnetschalter
    x = x * np.clip((0.60 - t) / 0.16, 0.0, 1.0) + 0.9 * click
    return fade(normalize(x, RATE, -20.0, 0.8))


def shutdown():
    """Abstellen: drei letzte, langsamer werdende Rucke."""
    rng = np.random.default_rng(12)
    n = int(0.62 * RATE)
    t = np.arange(n) / RATE
    x = np.zeros(n)
    for at, gain in ((0.05, 0.75), (0.15, 0.9), (0.29, 0.55)):
        u = np.clip(t - at, 0.0, None)
        on = t >= at
        x += on * gain * np.exp(-u * 24.0) * (np.sin(2.0 * np.pi * 58.0 * u) + 0.5 * np.sin(2.0 * np.pi * 131.0 * u))
        x += on * gain * 0.10 * np.exp(-u * 60.0) * band_noise(rng, n, 300.0, 1500.0)
    return fade(normalize(x, RATE, -24.0, 0.8), end=0.1)


def shift():
    """Gangwechsel: zwei weiche Klacks der Schaltmuffe, dann der dumpfe Lastschlag im Antrieb."""
    rng = np.random.default_rng(13)
    n = int(0.24 * RATE)
    t = np.arange(n) / RATE
    x = np.zeros(n)
    for at, gain, tone in ((0.004, 0.45, 760.0), (0.034, 0.8, 540.0)):
        u = np.clip(t - at, 0.0, None)
        on = t >= at
        x += on * gain * np.exp(-u * 95.0) * (np.sin(2.0 * np.pi * tone * u) + 0.45 * np.sin(2.0 * np.pi * tone * 2.31 * u))
        x += on * gain * 0.35 * np.exp(-u * 170.0) * band_noise(rng, n, 700.0, 2600.0)
    u = np.clip(t - 0.042, 0.0, None)
    x += (t >= 0.042) * 1.1 * np.exp(-u * 32.0) * np.sin(2.0 * np.pi * (92.0 - 120.0 * u) * u)
    return fade(normalize(x, RATE, -22.0, 0.8), end=0.05)


def overrun():
    """Ein weicher Nachzünder im Auspuff, wenn man vom Gas geht."""
    rng = np.random.default_rng(14)
    n = int(0.2 * RATE)
    t = np.arange(n) / RATE
    rise = np.clip(t / 0.004, 0.0, 1.0)
    x = rise * np.exp(-t * 34.0) * (np.sin(2.0 * np.pi * 104.0 * t) + 0.6 * np.sin(2.0 * np.pi * 211.0 * t + 0.4))
    x += rise * 0.55 * np.exp(-t * 48.0) * band_noise(rng, n, 150.0, 800.0)
    return fade(normalize(x, RATE, -22.0, 0.8), end=0.04)


def save(name, x):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(np.round(np.clip(x, -1.0, 1.0) * 32767.0).astype("<i2").tobytes())
    return os.path.getsize(path)


def main():
    total = 0
    for i, (name, rpm, cycles, kind) in enumerate(LOOPS):
        x, rate = loop(float(rpm), cycles, kind, 100 + i)
        total += save(name, np.concatenate([x, x[:GUARD]]))
        print("%-11s %4d U/min %2d Spiele %.2f s  Lautheit %6.1f  Spitze %.2f" % (
            name, rpm, cycles, len(x) / rate, loudness(x, rate), np.max(np.abs(x))))
    for name, x in (("start", starter()), ("stop", shutdown()), ("shift", shift()), ("overrun", overrun())):
        total += save(name, x)
        print("%-11s %.2f s  Lautheit %6.1f  Spitze %.2f" % (name, len(x) / RATE, loudness(x, RATE), np.max(np.abs(x))))
    print("zusammen %.0f kB" % (total / 1000.0))


main()
sys.stdout.flush()
