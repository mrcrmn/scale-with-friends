"""Ganze Rack-Reihen für das Rechenzentrum und ihre Transportkiste. Ergebnis: assets/models/ai_rows.glb

    airow_colony        Beehive Colony        (airow_colony.py)
    airow_pizzeria      The Full Pizzeria     (airow_pizzeria.py)
    airow_superpodcast  Verdia SuperPodcast   (airow_superpodcast.py)
    airow_monolith      The Monolith          (airow_monolith.py)
    airow_crate_base    Transportkiste        (airow_crate.py)

Aufbau, Namen der Kinder und Extras wie bei den einzelnen Schränken (build_ai_racks.py): <id>_fan_<n>,
<id>_leds, <id>_glow; „display“ und „plate“ als [x, y, z, Drehung um y, Neigung um x, Breite, Höhe].
Eine Reihe ist etwa 5,2 m breit, 1,2 m tief und höchstens 2,75 m hoch, Vorderseite nach +Z. Im
Rechenzentrum stehen bis zu 24 davon, deshalb höchstens so viele Dreiecke wie ein einzelner Schrank (35.000).

    blender -b --factory-startup -P tools/blender/build_ai_rows.py -- --preview <ordner>

Zum Arbeiten an einem Modell: zusätzlich „--only colony“ (exportiert dann nur in den Vorschauordner).
"""

import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import tech_parts as tech
import airack_parts as parts

for module in (lib, tech, parts):
    importlib.reload(module)
importlib.reload(importlib.import_module("airack_crate"))

NAMES = ["colony", "pizzeria", "superpodcast", "monolith", "crate"]
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def option(name):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else None


only = option("--only").split(",") if option("--only") else NAMES
folder = option("--preview")
wanted = option("--shots").split(",") if option("--shots") else None

stage = lib.Stage("SWF_AIRows", "ai_rows.glb", "AIRows")
if only != NAMES:
    stage.out = os.path.join(folder or "/tmp", "teil.glb")
modules = {}
for name in only:
    modules[name] = importlib.reload(importlib.import_module("airow_" + name))
    modules[name].build()
tech.shelve(0.6)

if "--preview" in sys.argv:
    sys.argv.remove("--preview")                                                   # eigene Bilder statt der Übersicht der Bibliothek
result = stage.finish()
for name in only:
    own = {k: v for k, v in result["tris"].items() if k.startswith("airow_" + name)}
    lo, hi = [1e9] * 3, [-1e9] * 3
    for part in own:
        ob = lib.PARTS[part].object
        root = lib.PARTS["airow_" + name + ("_base" if name == "crate" else "")].object
        for c in ob.bound_box:
            v = lib.B2G @ (root.matrix_world.inverted() @ (ob.matrix_world @ lib.Vector(c)))
            lo, hi = [min(a, b) for a, b in zip(lo, v)], [max(a, b) for a, b in zip(hi, v)]
    print("SUMME airow_%s: %d Dreiecke in %d Teilen, x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f" % (name, sum(own.values()), len(own), lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
print("GLB", result["glb"], result["size"])

SHOTS = [("front", (0, 1.45, 8.2), (0, 1.32, 0), 40), ("schraeg", (4.6, 2.3, 5.6), (0, 1.15, 0), 38),
         ("hinten", (-4.2, 2.2, -5.8), (0, 1.15, 0), 38), ("nah", (0.9, 1.75, 2.6), (0.2, 1.45, 0.2), 32)]
if folder:
    for name in only:
        own = [k for k in lib.PARTS if k.startswith("airow_" + name)]
        shots = getattr(modules[name], "SHOTS", SHOTS)
        parts.shoot(folder, name, [s for s in shots if not wanted or s[0] in wanted], own, (1400, 900))
