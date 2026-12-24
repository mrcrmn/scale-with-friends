"""Motorklang des Vans: schneidet Schleifen und Einzelgeräusche aus echten Aufnahmen → assets/audio/engine/.

Aufruf (Blender liefert Python mit numpy):
  blender -b --factory-startup -P tools/cut_engine_sound.py -- <ordner mit den Aufnahmen> [ausgabe]

Die Aufnahmen (<nummer>.wav) stammen aus dem Datensatz FSD50K, alle CC0; Nummern, Urheber und Bezug
stehen in assets/audio/CREDITS.md. Sie liegen nicht im Projekt. Der Motor ist ein echter Vierzylinder
auf dem Rollenprüfstand, mit einem Mikrofon am Auspuff und einem im Motorraum.

So wird daraus eine Schleife: Die Zündfrequenz wird über die Aufnahme verfolgt und daraus der
Kurbelwinkel gerechnet. Danach wird nach Winkel statt nach Zeit abgetastet, jedes Arbeitsspiel (720°)
hat dann genau CYCLE_FRAMES Werte, auch wenn der Motor gerade hochdreht. Spielt man alle Schleifen mit
derselben Rate, sitzen die Zündungen aller Schichten aufeinander. Kurze Stücke eines Drehzahllaufs
werden zu langen Schleifen, indem der Weg durch die Arbeitsspiele springt; jeder Sprung blendet über
ein ganzes Arbeitsspiel. So wiederholt sich nichts hörbar, und jede Zündung bleibt echt.
Namen, Drehzahlen und CYCLE_FRAMES stehen auch in vehicles/van/engine_mix.gd.
"""
import os
import sys
import wave

import numpy as np

CYCLE_FRAMES = 3072
RATE = 44100
GUARD = 8             # Werte hinter dem Schleifenende: Godots Interpolation liest dort weiter
LOUDNESS = -17.0      # K-bewertete Lautheit aller Schleifen (dBFS)
OVER = 4              # Überabtastung vor dem Lesen nach Winkel
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "engine")

# Aufnahme: Nummer, Beginn und Ende (s), Stützstellen der Drehzahl (s, U/min). Die Stützstellen
# führen nur grob, genau rechnet follow() die Zündfrequenz nach.
TAKES = {
    # Auspuff
    "pull_ex": (162501, 0.0, 2.37, [(0.08, 1715), (0.28, 2089), (0.48, 2563), (0.68, 3038), (0.88, 3522), (1.08, 4057),
                                    (1.28, 4582), (1.48, 5188), (1.68, 5733), (1.88, 6258), (2.08, 6661), (2.28, 7025)]),
    "idle_ex": (162515, 0.0, 8.25, [(0.08, 1069), (1.28, 1005), (2.48, 1019), (3.68, 1016), (4.88, 1021), (6.08, 1069), (7.28, 1080)]),
    "free_ex_2400": (162518, 0.0, 4.0, [(0.0, 2428), (4.0, 2425)]),
    "free_ex_6300": (162521, 0.0, 1.91, [(0.0, 6288), (0.68, 6288), (1.28, 6308), (1.9, 6310)]),
    "fall_ex": (162525, 1.95, 4.4, [(1.88, 3341), (2.33, 2745), (2.78, 2008), (3.23, 1604), (3.68, 1433), (4.13, 1342), (4.58, 1261)]),
    # Motorraum
    "pull_en": (162499, 0.95, 4.26, [(0.98, 1736), (1.28, 2069), (1.58, 2624), (1.88, 3169), (2.18, 3633), (2.48, 4289),
                                     (2.78, 4844), (3.08, 5470), (3.38, 6025), (3.68, 6530), (3.98, 7005), (4.2, 7230)]),
    "load_en_1300": (162507, 0.0, 1.85, [(0.0, 1302), (0.58, 1291), (1.85, 1297)]),
    "load_en_2550": (162510, 0.0, 4.75, [(0.0, 2570), (4.75, 2570)]),
    "load_en_6200": (162513, 0.0, 1.62, [(0.0, 6227), (0.58, 6227), (1.08, 6187), (1.6, 6240)]),
    "fall_en": (162502, 0.0, 6.6, [(0.08, 6833), (0.43, 6268), (0.78, 5692), (1.13, 5087), (1.48, 4491), (1.83, 4017),
                                   (2.18, 3532), (2.53, 3098), (2.88, 2765), (3.23, 2210), (3.58, 1837), (3.93, 1544),
                                   (4.28, 1342), (4.98, 1312), (5.33, 1281), (5.68, 1342), (6.38, 1372), (6.6, 1385)]),
}

# Schicht: Drehzahl, Arbeitsspiele, dann je Mikrofon (Aufnahme, dB, größter Abstand der Drehzahl)
LOOPS = {
    "idle": (850, 26, [("idle_ex", 0.0, 0.30), ("fall_en", -7.0, 0.62)]),
    "load_1300": (1300, 30, [("fall_ex", 0.0, 0.25), ("load_en_1300", -1.0, 0.1)]),
    "load_1900": (1900, 36, [("pull_ex", 0.0, 0.16), ("pull_en", -4.0, 0.16)]),
    "load_2700": (2700, 44, [("pull_ex", 0.0, 0.14), ("load_en_2550", -4.0, 0.1)]),
    "load_3700": (3700, 52, [("pull_ex", 0.0, 0.13), ("pull_en", -3.0, 0.13)]),
    "load_4900": (4900, 62, [("pull_ex", 0.0, 0.12), ("pull_en", -3.0, 0.12)]),
    "load_6200": (6200, 74, [("pull_ex", 0.0, 0.11), ("load_en_6200", -3.0, 0.1)]),
    "coast_1300": (1300, 29, [("fall_ex", 0.0, 0.20), ("fall_en", -4.0, 0.10)]),
    "coast_1900": (1900, 35, [("fall_ex", 0.0, 0.25), ("fall_en", -4.0, 0.22)]),
    "coast_2700": (2700, 43, [("free_ex_2400", 0.0, 0.13), ("fall_en", -4.0, 0.15)]),
    "coast_3700": (3700, 51, [("fall_ex", 0.0, 0.42), ("fall_en", -2.0, 0.14)]),
    "coast_4900": (4900, 61, [("free_ex_6300", 0.0, 0.30), ("fall_en", -2.0, 0.13)]),
    "coast_6200": (6200, 73, [("free_ex_6300", 0.0, 0.10), ("fall_en", -2.0, 0.12)]),
}

# Klangfarbe: Terzpegel gegen die Lautheit (dB), gemessen an denselben Fahrten aus 9 m Abstand (162500,
# 162517) und an einem Transit im Leerlauf (332386). Das Mikrofon am Auspuff ist eins für Trommeln, ihm
# fehlen die Mitten. Tiefer als COLOUR_HZ[0] bleibt alles, wie es ist, nur der Grundton etwas leiser.
COLOUR_HZ = [400, 630, 1000, 1600, 2500, 4000, 6300, 10000]
COLOUR = {
    "idle": [-12, -12, -13, -16, -18, -20, -23, -27],
    "load": [-9, -11, -13, -15, -17, -19, -22, -26],
    "coast": [-12, -13, -14, -15, -17, -19, -22, -26],
}
GROUND = -4.0         # dB für die Zündfrequenz selbst


def read(folder, number):
    """Aufnahme als eine Spur, 44,1 kHz."""
    with wave.open(os.path.join(folder, "%d.wav" % number)) as w:
        assert w.getframerate() == RATE and w.getsampwidth() == 2, number
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").reshape(-1, w.getnchannels())
    return x.mean(axis=1) / 32768.0


def smooth(z, n):
    """Gleitendes Mittel mit weichem Fenster, am Rand mit dem gemittelt, was da ist."""
    w = np.hanning(n + 2)[1:-1]
    size = 1 << int(np.ceil(np.log2(len(z) + n)))
    spec = np.fft.fft(w, size)
    out = np.fft.ifft(np.fft.fft(z, size) * spec)[n // 2:n // 2 + len(z)]
    weight = np.fft.ifft(np.fft.fft(np.ones(len(z)), size) * spec)[n // 2:n // 2 + len(z)].real
    return out / np.maximum(weight, 1e-6)


def follow(x, start, knots):
    """Zündungen über der Zeit (fortlaufend, 4 je Arbeitsspiel): grob aus den Stützstellen, dann
    zweimal an der Phase der Zündfrequenz und ihres ersten Obertons nachgeführt."""
    t = np.arange(len(x)) / RATE + start
    fire = np.exp(np.interp(t, [k[0] for k in knots], np.log([k[1] for k in knots]))) / 30.0
    phase = np.cumsum(fire) / RATE
    for width in (0.11, 0.07, 0.05):
        z = smooth(x * np.exp(-2j * np.pi * phase), int(width * RATE))
        phase = phase + np.unwrap(np.angle(z)) / (2 * np.pi)
        phase = np.maximum.accumulate(smooth(phase, int(0.02 * RATE)).real)
    return phase


def by_angle(x, phase):
    """Liest die Aufnahme nach Kurbelwinkel: CYCLE_FRAMES Werte je Arbeitsspiel, dazu die Drehzahl."""
    n = len(x)
    # Was schneller schwingt als das Winkelraster fassen kann, muss vorher weg (tiefe Drehzahlen)
    slowest = np.percentile(np.gradient(phase) * RATE / 4.0, 5)
    top = min(0.46 * CYCLE_FRAMES * slowest, 0.49 * RATE)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    spec *= 1.0 / (1.0 + (f / top) ** 16)
    big = np.zeros(n * OVER // 2 + 1, dtype=complex)
    big[:len(spec)] = spec
    fine = np.fft.irfft(big, n * OVER) * OVER
    cycle = phase / 4.0
    grid = np.arange(np.ceil(cycle[0] * CYCLE_FRAMES) + 1, np.floor(cycle[-1] * CYCLE_FRAMES) - 1) / CYCLE_FRAMES
    at = np.interp(grid, cycle, np.arange(n)) * OVER
    i = np.clip(at.astype(int), 1, len(fine) - 3)
    u = at - i
    a, b, c, d = fine[i - 1], fine[i], fine[i + 1], fine[i + 2]
    y = b + 0.5 * u * (c - a + u * (2 * a - 5 * b + 4 * c - d + u * (3 * (b - c) + d - a)))
    rpm = np.interp(at / OVER, np.arange(n), smooth(np.gradient(phase) * RATE * 30.0, int(0.06 * RATE)).real)
    return y, rpm


def level(y):
    """Lautstärke über der Zeit, geglättet über drei Arbeitsspiele."""
    return np.sqrt(np.maximum(smooth(y * y, 3 * CYCLE_FRAMES).real, 1e-12))


def mean_cycle(y, rpm, want):
    """Durchschnittliches Arbeitsspiel nahe einer Drehzahl, auf den Grundklang gefiltert."""
    n = len(y) // CYCLE_FRAMES
    c = y[:n * CYCLE_FRAMES].reshape(n, CYCLE_FRAMES)
    r = rpm[:n * CYCLE_FRAMES].reshape(n, CYCLE_FRAMES).mean(axis=1)
    near = np.argsort(np.abs(np.log(r / want)))[:max(6, n // 12)]
    spec = np.fft.rfft(c[near].mean(axis=0))
    spec[0] = 0.0
    spec[25:] = 0.0                              # bis zur sechsten Harmonischen der Zündung
    return spec / np.sqrt(np.sum(np.abs(spec) ** 2))


def turn(spec, reference):
    """Um wie viele Werte muss man drehen, damit das Arbeitsspiel auf das andere passt?"""
    fit = np.fft.irfft(reference * np.conj(spec), CYCLE_FRAMES)
    return int(fit.argmax())


def walk(rng, rpm, want, reach, cycles):
    """Weg durch die Arbeitsspiele einer Aufnahme: Stücke am Block, dazwischen Sprünge."""
    ok = np.nonzero(np.abs(np.log(rpm / want)) < np.log(1.0 + reach))[0]
    ok = ok[(ok > 0) & (ok < len(rpm) - 1)]
    assert len(ok) >= 5, "zu wenige Arbeitsspiele bei %d" % want
    low, high = ok[0], ok[-1]
    if high - low + 1 >= cycles + 1:             # lang genug am Stück: nur die Naht blendet
        mid = ok[np.argmin(np.abs(np.log(rpm[ok] / want)))]
        first = int(np.clip(mid - cycles // 2, low, high - cycles))
        return np.arange(first, first + cycles)
    path = []
    at = int(rng.integers(low, high))
    while len(path) < cycles:
        run = int(rng.integers(3, 7))
        while run > 0 and at <= high and len(path) < cycles:
            path.append(at)
            at += 1
            run -= 1
        choices = [j for j in range(low + 1, high - 1) if abs(j - at) > 1]
        at = int(rng.choice(choices)) if choices else low + 1
    return np.array(path)


def play(y, path):
    """Setzt die Arbeitsspiele des Wegs aneinander, im Kreis. Vor einem Sprung blendet das ganze
    Arbeitsspiel in dasjenige über, das vor dem Ziel liegt; danach geht es ohne Naht weiter."""
    out = np.empty(len(path) * CYCLE_FRAMES)
    w = 0.5 - 0.5 * np.cos(np.pi * (np.arange(CYCLE_FRAMES) + 0.5) / CYCLE_FRAMES)
    for k, i in enumerate(path):
        here = y[i * CYCLE_FRAMES:(i + 1) * CYCLE_FRAMES]
        after = path[(k + 1) % len(path)]
        if after != i + 1:
            there = y[(after - 1) * CYCLE_FRAMES:after * CYCLE_FRAMES]
            # Töne im Takt addieren sich, Rauschen nicht: dazwischen liegt die passende Kurve
            here = here * (1.0 - w) ** 0.72 + there * w ** 0.72
        out[k * CYCLE_FRAMES:(k + 1) * CYCLE_FRAMES] = here
    return out


def k_weight(f):
    """Betrag der K-Bewertung (ITU-R BS.1770), damit „gleich laut“ auch so klingt."""
    z = np.exp(-2j * np.pi * np.minimum(f, 23900.0) / 48000.0)
    a = (1.53512485958697 - 2.69169618940638 * z + 1.19839281085285 * z * z) \
        / (1.0 - 1.69065929318241 * z + 0.73248077421585 * z * z)
    b = (1.0 - 2.0 * z + z * z) / (1.0 - 1.99004745483398 * z + 0.99007225036621 * z * z)
    return np.abs(a * b)


def loudness(x, rate):
    spec = np.fft.rfft(x) * k_weight(np.fft.rfftfreq(len(x), 1.0 / rate))
    return 10.0 * np.log10(2.0 * np.sum(np.abs(spec) ** 2) / len(x) ** 2 + 1e-20) - 0.691


def limit(x, ceiling):
    """Spitzen weich begrenzen, darunter unverändert."""
    knee = 0.7 * ceiling
    over = np.abs(x) > knee
    y = x.copy()
    y[over] = np.sign(x[over]) * (knee + (ceiling - knee) * np.tanh((np.abs(x[over]) - knee) / (ceiling - knee)))
    return y


def normalize(x, rate, target, ceiling=0.89):
    for _ in range(3):
        x = limit(x * 10.0 ** ((target - loudness(x, rate)) / 20.0), ceiling)
    return x


def highpass_loop(x, rate, fc):
    """Rumpeln unter der Zündung wegnehmen; im Kreis gerechnet, die Naht bleibt heil."""
    f = np.fft.rfftfreq(len(x), 1.0 / rate)
    return np.fft.irfft(np.fft.rfft(x) * (f / fc) ** 2 / np.sqrt(1.0 + (f / fc) ** 4), len(x))


def colour(x, rate, fire, target):
    """Terzweise an die Zielfarbe angleichen, höchstens 16 dB; im Kreis gerechnet."""
    f = np.fft.rfftfreq(len(x), 1.0 / rate)
    ground = 10.0 ** (GROUND / 20.0 * (1.0 / (1.0 + (f / (1.45 * fire)) ** 12)))
    spec = np.fft.rfft(x) * ground
    gain = np.zeros(len(COLOUR_HZ))
    where = np.log(np.maximum(f, 1.0))
    edge = [COLOUR_HZ[0] / 1.6] + COLOUR_HZ
    for _ in range(6):
        shaped = spec * 10.0 ** (np.interp(where, np.log(edge), np.concatenate([[0.0], gain])) / 20.0)
        total = loudness(np.fft.irfft(shaped, len(x)), rate) + 0.691
        for i, c in enumerate(COLOUR_HZ):
            near = (f > c / 1.26) & (f < c * 1.26)
            if near.any():
                now = 10.0 * np.log10(2.0 * np.sum(np.abs(shaped[near]) ** 2) / len(x) ** 2 + 1e-20) - total
                gain[i] = np.clip(gain[i] + 0.7 * (target[i] - now), -16.0, 16.0)
    return np.fft.irfft(shaped, len(x))


def band(x, lo, hi):
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    spec = np.fft.rfft(x) * (f / lo) ** 2 / np.sqrt(1.0 + (f / lo) ** 4) / np.sqrt(1.0 + (f / hi) ** 8)
    return np.fft.irfft(spec, len(x))


def fade(x, start=0.002, end=0.05):
    a, b = int(start * RATE), int(end * RATE)
    x = x.copy()
    x[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return x


def save(name, x):
    data = np.clip(np.round(x * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def load_takes(folder):
    """Alle Aufnahmen nach Kurbelwinkel, gleich laut über die Drehzahl und zueinander ausgerichtet."""
    takes = {}
    for name, (number, a, b, knots) in TAKES.items():
        x = band(read(folder, number), 22.0, 21000.0)[int(a * RATE):int(b * RATE)]
        y, rpm = by_angle(x, follow(x, a, knots))
        takes[name] = [y / level(y), rpm]
    # Die Zündungen liegen schon aufeinander, aber nicht unbedingt dieselben Zylinder und nicht
    # dieselbe Stelle im Druckstoß: jede Aufnahme an eine schon ausgerichtete anpassen.
    order = [("idle_ex", "pull_ex", 1500), ("fall_ex", "pull_ex", 2000), ("free_ex_2400", "pull_ex", 2430),
             ("free_ex_6300", "pull_ex", 6300), ("pull_en", "pull_ex", 2600), ("load_en_1300", "pull_en", 1700),
             ("load_en_2550", "pull_en", 2570), ("load_en_6200", "pull_en", 6220), ("fall_en", "pull_en", 2600)]
    for name, to, rpm in order:
        y, r = takes[name]
        by = turn(mean_cycle(y, r, rpm), mean_cycle(*takes[to], rpm))
        cut = (CYCLE_FRAMES - by) % CYCLE_FRAMES
        takes[name] = [y[cut:], r[cut:]]
    return takes


def make_loop(takes, name, seed):
    want, cycles, mics = LOOPS[name]
    rate = CYCLE_FRAMES * want / 120.0           # wahre Abtastrate bei dieser Drehzahl
    total = np.zeros(cycles * CYCLE_FRAMES)
    for m, (take, db, reach) in enumerate(mics):
        y, rpm = takes[take]
        n = len(y) // CYCLE_FRAMES
        r = rpm[:n * CYCLE_FRAMES].reshape(n, CYCLE_FRAMES).mean(axis=1)
        x = play(y, walk(np.random.default_rng(seed * 10 + m), r, want, reach, cycles))
        x = highpass_loop(x, rate, 0.55 * want / 30.0)
        total += x * 10.0 ** ((db - loudness(x, rate)) / 20.0)
    total = colour(total, rate, want / 30.0, COLOUR[name.split("_")[0]])
    x = normalize(total, rate, LOUDNESS)
    return np.concatenate([x, x[:GUARD]]), rate


def shots(folder):
    """Anlasser, Abstellen, Gangwechsel, Nachzünder: (Nummer, Beginn s, Länge s, tiefste, höchste Frequenz)."""
    def cut(number, at, length, lo=40.0, hi=16000.0, end=0.08):
        x = band(read(folder, number), lo, hi)
        return fade(x[int(at * RATE):int((at + length) * RATE)], 0.002, end)
    yield "start", cut(162523, 1.255, 0.95, 60.0, 16000.0, 0.30), -17.0
    yield "stop", cut(162526, 6.78, 1.05, 45.0, 16000.0, 0.45), -21.0
    yield "shift", cut(344574, 3.60, 0.30, 150.0, 12000.0, 0.16), -20.0
    yield "overrun", cut(385935, 0.202, 0.26, 60.0, 9000.0, 0.10), -18.0


def main():
    global OUT
    args = sys.argv[sys.argv.index("--") + 1:]
    folder = args[0]
    OUT = args[1] if len(args) > 1 else OUT      # zum Ausprobieren in einen anderen Ordner
    os.makedirs(OUT, exist_ok=True)
    takes = load_takes(folder)
    for seed, name in enumerate(LOOPS):
        x, rate = make_loop(takes, name, seed + 1)
        save(name, x)
        print("ENGINE %-11s %2d Spiele  %.2f s  %6.1f dB  Spitze %.2f" % (
            name, LOOPS[name][1], (len(x) - GUARD) / rate, loudness(x[:-GUARD], rate), np.abs(x).max()))
    for name, x, target in shots(folder):
        save(name, normalize(x, RATE, target))
        print("ENGINE %-11s %.2f s" % (name, len(x) / RATE))


if __name__ == "__main__":
    main()
