"""Schneidet die Klänge am Billardtisch aus echten Aufnahmen → assets/audio/pool_*.ogg.

Aufruf: blender -b --factory-startup -P tools/cut_pool_sfx.py -- <ordner mit den Aufnahmen> [--check <ordner>]

Die acht Aufnahmen stammen von freesound.org, alle CC0; Nummern und Urheber stehen in
assets/audio/CREDITS.md, die Dateinamen beginnen mit der Nummer. Sie liegen nicht im Projekt.
Lautheit wie bei den gerechneten Klängen aus build_pool_sfx.py; liegt eine .ogg da, gilt sie.
"""
import glob
import os
import sys

import aud
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_sfx import OUT, RATE, finish, highpass, loudness, sheet   # noqa: E402

# Klang: Lautheit und je Variante die Stücke (Aufnahme, Schlag bei s, Länge s, tiefste Frequenz, Anteil, Beginn s)
CUTS = {
    "pool_click": (-17.0, [[(539854, 0.0, 0.20, 90, 1.0, 0.0)], [(350918, 4.226, 0.20, 150, 1.0, 0.0)],
                           [(350918, 7.618, 0.20, 150, 1.0, 0.0)], [(204187, 1.620, 0.18, 150, 1.0, 0.0)]]),
    "pool_crack": (-12.0, [[(350918, 0.414, 0.24, 70, 1.0, 0.0)], [(204187, 0.822, 0.34, 70, 1.0, 0.0)],
                           [(350918, 0.264, 0.146, 70, 1.0, 0.0)]]),
    "pool_cue": (-15.0, [[(886454, 0.104, 0.24, 60, 1.0, 0.0)], [(886454, 2.584, 0.26, 60, 1.0, 0.0)],
                         [(886454, 4.190, 0.26, 60, 1.0, 0.0)]]),
    # Die Tischplatte brummt bei 114 Hz lange nach, das klänge bei jeder Bande gleich
    "pool_rail": (-15.0, [[(350918, 11.562, 0.24, 130, 1.0, 0.0)], [(350918, 7.934, 0.24, 190, 1.0, 0.0)],
                          [(42364, 0.386, 0.24, 50, 1.0, 0.0)]]),
    # Die Kugel schlägt in die Tasche, landet nach 0,3 s und rollt dann durch die Rinne (DROP_S in pool_view.gd)
    "pool_drop": (-15.0, [[(441857, 0.010, 0.70, 60, 1.0, 0.0), (732675, 9.010, 0.72, 90, 0.7, 0.50)],
                          [(732675, 8.568, 1.20, 90, 1.0, 0.0)]]),
    "pool_chalk": (-21.0, [[(365477, 3.640, 0.62, 350, 1.0, 0.0)]]),
}
LEAD = 0.002          # so viel Luft vor dem Schlag (s)

_takes = {}


def take(folder, number):
    """Ganze Aufnahme, eine Spur, 44,1 kHz."""
    if number not in _takes:
        path = glob.glob(os.path.join(folder, "%d__*" % number))[0]
        x = aud.Sound(path).rechannel(1).resample(RATE, 3).data()
        _takes[number] = np.asarray(x, dtype=np.float64).reshape(-1)
    return _takes[number]


def cut(folder, number, at, length, low, *_):
    """Ein Schlag: Beginn auf 0,1 ms genau gesucht, zum Ende hin weich ausgeblendet."""
    x = take(folder, number)
    a = max(0, int((at - 0.012) * RATE))
    near = np.abs(x[a:a + int(0.03 * RATE)])
    a += int(np.nonzero(near > 0.18 * near.max())[0][0])
    a = max(0, a - int(LEAD * RATE))
    y = highpass(x[a:a + int(length * RATE)].copy(), low, 2)
    n = len(y)
    fade = np.clip(np.arange(n)[::-1] / (0.45 * n), 0.0, 1.0)
    y *= np.sin(fade * np.pi / 2) ** 2
    return y / np.abs(y).max()


def build(folder, parts):
    end = max(int((p[5] + p[2]) * RATE) for p in parts) + 8
    out = np.zeros(end)
    for p in parts:
        y = cut(folder, *p) * p[4]
        a = int(p[5] * RATE)
        out[a:a + len(y)] += y[:end - a]
    return out


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    folder = argv[0]
    made, names = [], []
    for name, (target, variants) in CUTS.items():
        for v, parts in enumerate(variants):
            x = finish(build(folder, parts), target, False)
            file = name if v == 0 else "%s_%d" % (name, v + 1)
            path = os.path.join(OUT, file + ".ogg")
            aud.Sound.buffer(x.astype(np.float32).reshape(-1, 1), RATE).write(
                path, RATE, 1, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 160000)
            back = np.asarray(aud.Sound(path).data(), dtype=np.float64).reshape(-1)
            first = int(np.argmax(np.abs(back) > 0.1 * np.abs(back).max()))
            print("%-13s %.2f s  Lautheit %6.1f  Spitze %.2f  Schlag nach %4.1f ms  %5.1f KB" % (
                file, len(back) / RATE, loudness(back), np.abs(back).max(), first * 1000.0 / RATE, os.path.getsize(path) / 1024))
            made.append(back)
            names.append(file)
    if "--check" in argv:
        check = argv[argv.index("--check") + 1]
        os.makedirs(check, exist_ok=True)
        sheet(os.path.join(check, "pool.png"), made)
        print("Blatt: " + ", ".join(names))


if __name__ == "__main__":
    main()
    sys.stdout.flush()
