"""Schneidet Geräusche aus echten Aufnahmen: Schritte, Türen, Bruch, Wasser, Reifen, Regen, Donner.

Aufruf: blender -b --factory-startup -P tools/cut_sfx.py -- <ordner> [--only drill,skid] [--check <ordner>]

Der Ordner enthält die Aufnahmen als <nummer>.wav (eine Spur, 44,1 kHz). Sie stammen aus dem Datensatz
FSD50K (freesound.org), alle CC0; Nummern und Urheber stehen in assets/audio/CREDITS.md. Im Projekt
liegen sie nicht.

SHOTS werden assets/audio/<name>.ogg und gehen damit den gerechneten .wav aus build_sfx.py vor.
LOOPS sind nahtlose .wav mit Schleifenpunkten, SKY die Klänge für world/weather/weather_sound.gd.
Die Lautheit gleicht der der gerechneten Klänge, damit im Spiel alle Pegel stimmen (Sfx.MEASURED).
"""
import os
import sys
import wave

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_sfx import OUT, RATE, finish, highpass, loudness, lowpass, save, sheet   # noqa: E402

TAIL = 64             # Werte vom Anfang hinter dem Schleifenende, siehe weather_sound.gd
LEAD = 0.002          # so viel Luft vor dem Schlag (s)


def p(number, at, length, low=60, gain=1.0, start=0.0, **more):
    """Ein Stück: Aufnahme, Schlag bei s, Länge s, tiefste Frequenz, Anteil, Beginn im Klang.
    more: high höchste Frequenz, hush=(von, bis) Stelle mit reinem Hintergrund, der abgezogen wird,
    raw=True nicht nach dem Schlag suchen, fade Anteil des Ausklangs, rise s Einblenden, speed Tempo."""
    return dict(more, number=number, at=at, length=length, low=low, gain=gain, start=start)


LINO = {"hush": (0.05, 0.27)}
LAWN = {"hush": (0.1, 1.0)}
SOIL = {"hush": (0.0, 0.25)}
GULLS = {"raw": True, "rise": 0.05, "fade": 0.35}

# Klang: Lautheit (lauteste 50 ms) und je Variante die Stücke
SHOTS = {
    "step_hard": (-21.0, [[p(272540, at, 0.20, 70, **LINO)] for at in (1.06, 2.04, 2.38, 2.70, 3.04, 3.375)]),
    "step_grass": (-22.0, [[p(429802, at, 0.27, 110, **LAWN)] for at in (2.05, 3.40, 4.13, 4.83, 5.57, 6.26)]),
    "step_sand": (-21.0, [[p(319225, at, 0.26, 90, **SOIL)] for at in (1.16, 1.51, 2.19, 2.59, 2.91)]
                  + [[p(319224, at, 0.26, 90, hush=(0.0, 0.3))] for at in (1.55, 2.255)]),
    # Zwei Drücker am Akkuschrauber; blob.gd reiht die Stücke alle 0,42 s aneinander, daher die kurzen Blenden
    "drill": (-16.0, [[p(345073, 0.27, 0.48, 120, raw=True, rise=0.05, fade=0.12)],
                      [p(345073, 0.99, 0.48, 120, raw=True, rise=0.05, fade=0.12)]]),
    "cut": (-17.0, [[p(405664, 0.10, 0.33, 200, raw=True, rise=0.02, fade=0.2)], [p(422727, 0.62, 0.36, 120, fade=0.3)],
                    [p(405386, 3.10, 0.30, 120, hush=(1.0, 1.9))]]),
    "crate_open": (-12.5, [[p(422737, 2.24, 0.46, 70)], [p(422727, 0.50, 0.50, 90, raw=True, rise=0.03), p(336487, 0.0, 0.30, 60, 0.5, 0.40)],
                           [p(405386, 0.33, 0.50, 120, raw=True, rise=0.03, hush=(1.0, 1.9)), p(422737, 2.26, 0.30, 70, 0.7, 0.30)]]),
    "set_light": (-15.0, [[p(164585, 0.15, 0.24, 90), p(422737, 2.42, 0.18, 300, 0.25, 0.01)], [p(389665, 0.53, 0.24, 110, speed=1.25)],
                          [p(164585, 0.15, 0.24, 90, speed=1.15), p(398894, 5.82, 0.16, 300, 0.2, 0.01)]]),
    "set_heavy": (-13.0, [[p(389665, 0.53, 0.50, 45)], [p(401198, 1.98, 0.42, 45), p(389665, 0.53, 0.40, 60, 0.5, 0.01)],
                          [p(336487, 0.0, 0.42, 45), p(164585, 0.15, 0.30, 60, 0.9)]]),
    "flop": (-13.0, [[p(346692, 0.47, 0.42, 50)], [p(405705, 0.0, 0.34, 55), p(346692, 0.72, 0.30, 90, 0.5, 0.08)]]),
    # Blechtüren des Vans und der Autos: zuschlagen, Schloss auf, Schiebetür
    "car_door": (-13.0, [[p(404300, 1.08, 0.50, 45)], [p(404300, 4.74, 0.50, 45)], [p(387983, 2.815, 0.50, 45, hush=(1.9, 2.5))]]),
    "car_open": (-17.0, [[p(387983, 0.43, 0.28, 70, hush=(1.9, 2.5))], [p(404300, 0.28, 0.24, 70)]]),
    "van_slide": (-15.0, [[p(398460, 0.72, 0.62, 70, raw=True, rise=0.004, fade=0.3), p(398460, 6.60, 0.45, 60, 0.9, 0.50)]]),
    "honk": (-13.0, [[p(125520, 4.55, 0.42, 200, raw=True, rise=0.012, fade=0.25)]]),
    "door_roll": (-16.0, [[p(403546, 0.52, 1.84, 60, raw=True, rise=0.06, fade=0.12)]]),
    "door_stop": (-13.0, [[p(334683, 0.79, 0.75, 50)]]),
    "crash": (-11.5, [[p(426021, 1.39, 0.95, 45)], [p(340494, 1.16, 0.55, 60), p(401198, 0.13, 0.45, 45, 0.9), p(389793, 1.39, 0.6, 400, 0.35, 0.05)]]),
    "bump": (-14.0, [[p(401198, 5.67, 0.45, 50)], [p(401198, 9.36, 0.45, 50)], [p(401198, 3.82, 0.45, 50)]]),
    "break_glass": (-14.0, [[p(389804, 0.30, 0.68, 200)], [p(389793, 1.39, 0.84, 200)], [p(208696, 2.54, 0.70, 200)]]),
    "break_wood": (-13.0, [[p(183453, 1.00, 0.45, 80), p(349268, 0.335, 0.90, 80, 0.7, 0.05)],
                           [p(144890, 1.09, 0.40, 110), p(349267, 0.49, 1.05, 80, 0.7, 0.04)],
                           [p(386222, 3.00, 0.55, 70), p(378292, 1.05, 0.50, 150, 0.6, 0.03)]]),
    "break_metal": (-13.0, [[p(414848, 0.02, 0.95, 60)], [p(340494, 1.16, 0.55, 80), p(401198, 7.51, 0.40, 60, 0.6)],
                            [p(340494, 0.10, 0.38, 80), p(405647, 0.02, 0.38, 300, 0.5, 0.05), p(401198, 11.22, 0.40, 60, 0.6)]]),
    "break_plastic": (-14.0, [[p(427390, 0.18, 0.55, 90)], [p(91040, 0.65, 0.29, 90), p(217390, 0.17, 0.30, 200, 0.6, 0.03)],
                              [p(369106, 0.02, 0.50, 100), p(217390, 0.17, 0.30, 200, 0.5, 0.05)]]),
    "break_stone": (-12.0, [[p(430702, 0.45, 1.00, 90), p(369109, 0.02, 0.35, 60, 0.6)], [p(369073, 0.02, 0.40, 60), p(430702, 1.15, 0.75, 120, 0.8, 0.02)]]),
    "break_leaves": (-15.0, [[p(411070, 1.47, 0.75, 350, raw=True, rise=0.01), p(354095, 0.05, 0.35, 150, 0.6)],
                             [p(411070, 4.42, 0.75, 350, raw=True, rise=0.01), p(354097, 0.56, 0.30, 150, 0.6, 0.02)]]),
    "splash": (-12.0, [[p(212143, 0.0, 1.60, 60)], [p(404829, 0.03, 0.80, 60)], [p(398032, 0.165, 1.10, 60)]]),
    "slosh": (-12.5, [[p(316579, 0.0, 0.60, 90)], [p(316580, 0.0, 0.62, 90)], [p(316586, 0.0, 0.58, 90)], [p(316579, 0.68, 0.60, 90, raw=True, rise=0.02)]]),
    "gull": (-10.5, [[p(174899, 5.25, 1.45, 900, hush=(1.0, 3.0), **GULLS)], [p(174892, 3.55, 1.05, 900, hush=(2.6, 3.2), **GULLS)],
                    [p(331685, 9.6, 1.75, 1000, hush=(4.6, 4.95), **GULLS)], [p(174902, 3.25, 0.62, 700, hush=(1.0, 2.4), **GULLS)]]),
}
# Schleife: Lautheit, s Überblendung, tiefste Frequenz und die Stücke (Aufnahme, von, Länge), die sich ablösen
LOOPS = {
    "skid": (-19.0, 0.30, 260, [(178889, 4.45, 1.75)]),
    "gravel": (-19.0, 0.30, 220, [(97605, 1.2, 2.2), (97605, 9.0, 2.2)]),
    # Fünf Autos, jeweils im Moment der größten Nähe
    "car": (-13.0, 0.35, 70, [(237339, 7.75, 1.2), (241721, 6.1, 1.2), (237338, 9.6, 1.2), (237337, 7.85, 1.2), (237338, 18.6, 1.2)]),
}
# Wetter: Lautheit als Effektivwert (Schleifen) bzw. Spitze (Donner), Bereich in Hz, Aufnahme, von, Länge
SKY = {
    "rain": (-21.0, 60, 16000, 323427, 0.6, 9.5),
    "roof": (-21.0, 60, 6000, 415236, 0.2, 9.5),
    "thunder_near": (0.89, 25, 12000, 361772, 8.55, 5.4),
    "thunder_near_2": (0.89, 25, 12000, 253953, 0.80, 7.0),
    "thunder_far": (0.70, 25, 2600, 394071, 1.70, 7.5),
    "thunder_far_2": (0.70, 25, 2200, 399326, 5.10, 8.0),
}

_takes = {}


def take(folder, number):
    if number not in _takes:
        with wave.open(os.path.join(folder, "%d.wav" % number)) as w:
            assert w.getframerate() == RATE and w.getnchannels() == 1, number
            _takes[number] = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768.0
    return _takes[number]


def without(x, hush, size=1024, strength=1.6, floor=0.06):
    """Hintergrund abziehen: Was nicht deutlich über dem Spektrum der ruhigen Stelle liegt, wird leise."""
    hop = size // 4
    win = np.hanning(size + 1)[:-1]
    noise = np.mean([np.abs(np.fft.rfft(hush[i:i + size] * win)) ** 2 for i in range(0, len(hush) - size, hop)], axis=0)
    noise = np.convolve(np.pad(noise, 2, "edge"), np.ones(5) / 5, "valid")
    pad = np.concatenate([np.zeros(size), x, np.zeros(size)])
    out, before = np.zeros(len(pad)), None
    for i in range(0, len(pad) - size, hop):
        spec = np.fft.rfft(pad[i:i + size] * win)
        keep = np.clip(1.0 - strength * noise / (np.abs(spec) ** 2 + 1e-12), floor ** 2, 1.0) ** 0.5
        keep = np.convolve(np.pad(keep, 1, "edge"), (0.25, 0.5, 0.25), "valid")
        if before is not None:
            keep = np.maximum(keep, 0.55 * before)       # langsam schließen, sonst zwitschert der Rest
        before = keep
        out[i:i + size] += np.fft.irfft(spec * keep, size) * win
    return (out / 1.5)[size:size + len(x)]


def cut(folder, part):
    """Ein Stück: Beginn genau gesucht, zum Ende hin weich ausgeblendet, größter Ausschlag 1."""
    x = take(folder, part["number"])
    a = max(0, int(part["at"] * RATE))
    if not part.get("raw"):
        a = max(0, a - int(0.012 * RATE))
        near = np.abs(x[a:a + int(0.045 * RATE)])
        a += int(np.nonzero(near > 0.18 * near.max())[0][0])
        a = max(0, a - int(LEAD * RATE))
    speed = part.get("speed", 1.0)
    y = x[a:a + int(part["length"] * speed * RATE)].copy()
    if "hush" in part:
        u, v = part["hush"]
        y = without(y, x[int(u * RATE):int(v * RATE)])
    y = highpass(y, part["low"], 2)
    if "high" in part:
        y = lowpass(y, part["high"], 2)
    if speed != 1.0:
        y = np.interp(np.arange(int(len(y) / speed)) * speed, np.arange(len(y)), y)
    n = len(y)
    y *= np.sin(np.clip(np.arange(n)[::-1] / (part.get("fade", 0.45) * n), 0.0, 1.0) * np.pi / 2) ** 2
    if "rise" in part:
        y *= np.sin(np.clip(np.arange(n) / (part["rise"] * RATE), 0.0, 1.0) * np.pi / 2) ** 2
    return y / np.abs(y).max()


def build(folder, parts):
    pieces = [(int(q["start"] * RATE), cut(folder, q) * q["gain"]) for q in parts]
    out = np.zeros(max(a + len(y) for a, y in pieces) + 8)
    for a, y in pieces:
        out[a:a + len(y)] += y
    return out


def envelope(x, window=0.16):
    """Lautstärke über die Zeit, größter Wert 1."""
    m = int(window * RATE)
    win = np.hanning(m)
    y = np.pad(x ** 2, m, "reflect")
    size = len(y) + m
    power = np.fft.irfft(np.fft.rfft(y, size) * np.fft.rfft(win / win.sum(), size), size)[m // 2:][m:m + len(x)]
    level = np.sqrt(np.maximum(power, 0.0))
    return level / level.max()


def even(x):
    """Lautstärke ausgleichen, damit ein Stück als Schleife nicht pumpt."""
    y = x / (envelope(x) + 1e-4)
    return y / np.sqrt(np.mean(y ** 2))


def ring(pieces, fade):
    """Stücke im Kreis überblenden (gleiche Leistung), das letzte geht ins erste über."""
    m = int(fade * RATE)
    up = np.sin(np.linspace(0.0, np.pi / 2, m, endpoint=False))
    total = sum(len(y) - m for y in pieces)
    out, at = np.zeros(total), 0
    for y in pieces:
        y = y.copy()
        y[:m] *= up
        y[-m:] *= up[::-1]
        np.add.at(out, (at + np.arange(len(y))) % total, y)
        at += len(y) - m
    return out


def alike(pieces):
    """Klangfarbe der Stücke aneinander angleichen (grob, in breiten Bändern)."""
    if len(pieces) < 2:
        return pieces
    size = max(len(y) for y in pieces) * 2
    f = np.fft.rfftfreq(size, 1.0 / RATE)
    edges = np.geomspace(50.0, 18000.0, 13)
    mid = np.sqrt(edges[1:] * edges[:-1])
    specs = [np.fft.rfft(y, size) for y in pieces]
    level = np.array([[np.log(np.mean(np.abs(s[(f >= a) & (f < b)]) ** 2) + 1e-12) for a, b in zip(edges, edges[1:])] for s in specs])
    goal = level.mean(axis=0)
    return [np.fft.irfft(s * np.exp(0.5 * np.interp(np.log(np.maximum(f, 1.0)), np.log(mid), goal - own)), size)[:len(y)]
            for s, own, y in zip(specs, level, pieces)]


def loop(folder, fade, low, parts):
    cuts = [highpass(take(folder, n)[int(a * RATE):int((a + d) * RATE)].copy(), low, 2) for n, a, d in parts]
    return ring([even(y) for y in alike([y / np.sqrt(np.mean(y ** 2)) for y in cuts])], fade)


def sky(folder, name):
    level, low, high, number, at, length = SKY[name]
    x = take(folder, number)[int(at * RATE):int((at + length) * RATE)].copy()
    if name.startswith("thunder"):
        x = lowpass(highpass(x, low, 1), high, 4)
        n = len(x)
        x /= (envelope(x) + 0.02) ** 0.45                # das Grollen nach dem Schlag anheben
        x *= np.clip(np.arange(n) / (0.01 * RATE), 0.0, 1.0) * np.sin(np.clip(np.arange(n)[::-1] / (0.45 * n), 0.0, 1.0) * np.pi / 2) ** 2
        return x * level / np.abs(x).max()
    x = ring([lowpass(highpass(x, low, 1), high, 2)], 0.6)
    for _ in range(4):                                   # einzelne laute Tropfen weich begrenzen
        x *= 10.0 ** (level / 20.0) / np.sqrt(np.mean(x ** 2))
        x = np.where(np.abs(x) > 0.5, np.sign(x) * (0.5 + 0.39 * np.tanh((np.abs(x) - 0.5) / 0.39)), x)
    return np.concatenate([x, x[:TAIL]])


def write(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(np.round(x * 32767).astype("<i2").tobytes())


def report(name, x):
    print("%-16s %5.2f s  Lautheit %6.1f  Effektivwert %6.1f  Spitze %.2f" % (
        name, len(x) / RATE, loudness(x), 10 * np.log10(np.mean(x ** 2) + 1e-12), np.abs(x).max()))


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    folder, made = argv[0], {}
    only = argv[argv.index("--only") + 1].split(",") if "--only" in argv else None
    for name, (target, variants) in SHOTS.items():
        if only and name not in only:
            continue
        import aud
        for v, parts in enumerate(variants):
            x = finish(build(folder, parts), target, False)
            file = name if v == 0 else "%s_%d" % (name, v + 1)
            path = os.path.join(OUT, file + ".ogg")
            aud.Sound.buffer(x.astype(np.float32).reshape(-1, 1), RATE).write(
                path, RATE, 1, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 128000)
            made[file] = np.asarray(aud.Sound(path).data(), dtype=np.float64).reshape(-1)
    for name, (target, fade, low, parts) in LOOPS.items():
        if not only or name in only:
            made[name] = finish(loop(folder, fade, low, parts), target, True)
            save(os.path.join(OUT, name + ".wav"), made[name], True)
    for name in SKY:
        if not only or name in only:
            made[name] = sky(folder, name)
            write(os.path.join(OUT, "weather", name + ".wav"), made[name])
    for name, x in made.items():
        report(name, x)
    if "--check" in argv:
        check = argv[argv.index("--check") + 1]
        os.makedirs(check, exist_ok=True)
        sheet(os.path.join(check, "sfx.png"), list(made.values()), 10)


if __name__ == "__main__":
    main()
    sys.stdout.flush()
