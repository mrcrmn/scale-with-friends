"""Fertig bestückte KI-Racks für die Halle und ihre Transportkiste. Ergebnis: assets/models/ai_racks.glb

    airack_hive        Beehive Pod 32        (airack_hive.py)
    airack_cathedral   Verdia Cathedral 36   (airack_cathedral.py)
    airack_wafer       Cerebrum Big Pizza    (airack_wafer.py)
    airack_colossus    Verdia Colossus 72    (airack_colossus.py)
    airack_crate_base  Transportkiste        (airack_crate.py)

Jeder Schrank steht mit dem Ursprung mittig am Boden, die Vorderseite zeigt nach +Z. Kinder des Schranks:

    <id>_fan_<n>   Lüfterrad, dreht um seine eigene z-Achse; Extra „spin“ in rad/s
    <id>_leds      Statuslichter, Material „ai_led“
    <id>_glow      große Leuchtflächen, Material „ai_glow_<name>“ (Kathedrale zusätzlich „ai_stain_…“)

Extras am Schrank: „plate“ (Typenschild) und „display“ (Bediendisplay), beide als
[x, y, z, Drehung um y, Neigung um x, Breite, Höhe]; der Punkt liegt mittig auf der Fläche.

Die Kiste: „airack_crate_base“ ist die Palette, die Wände sind ihre Kinder mit dem Ursprung an der
Unterkante (vorn und hinten um x klappen, links und rechts um z), der Deckel hat ihn in seiner Mitte.
„airack_crate_straps“ sind die Gurte. Extra „floor“: Höhe, auf der der Schrank in der Kiste steht.

    blender -b --factory-startup -P tools/blender/build_ai_racks.py -- --preview <ordner>

Zum Arbeiten an einem Modell: zusätzlich „--only hive“ (exportiert dann nur in den Vorschauordner).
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

NAMES = ["hive", "cathedral", "wafer", "colossus", "crate"]
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def option(name):
    return ARGS[ARGS.index(name) + 1] if name in ARGS else None


only = option("--only").split(",") if option("--only") else NAMES
folder = option("--preview")
wanted = option("--shots").split(",") if option("--shots") else None

stage = lib.Stage("SWF_AIRacks", "ai_racks.glb", "AIRacks")
if only != NAMES:
    stage.out = os.path.join(folder or "/tmp", "teil.glb")
modules = {}
for name in only:
    modules[name] = importlib.reload(importlib.import_module("airack_" + name))
    modules[name].build()
tech.shelve(0.4)

if "--preview" in sys.argv:
    sys.argv.remove("--preview")                                                   # eigene Bilder statt der Übersicht der Bibliothek
result = stage.finish()
for part, tris in result["tris"].items():
    box = [lib.B2G @ lib.Vector(c) for c in lib.PARTS[part].object.bound_box]
    lo, hi = [min(v[i] for v in box) for i in range(3)], [max(v[i] for v in box) for i in range(3)]
    print("TEIL %-26s %6d  x %.3f..%.3f  y %.3f..%.3f  z %.3f..%.3f" % (part, tris, lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
for name in only:
    own = {k: v for k, v in result["tris"].items() if k.startswith("airack_" + name)}
    print("SUMME airack_%s: %d Dreiecke in %d Teilen, Materialien %s" % (name, sum(own.values()), len(own), {
        k: len(lib.PARTS[k].object.data.materials) for k in own}))
print("GLB", result["glb"], result["size"])

SHOTS = [("front", (0, 1.35, 5.4), (0, 1.27, 0), 40), ("schraeg", (2.7, 1.75, 4.3), (0, 1.22, 0), 40),
         ("hinten", (-2.4, 1.7, -4.4), (0, 1.22, 0), 40), ("nah", (0.55, 1.75, 1.75), (0.02, 1.55, 0.3), 38),
         ("unten", (-0.5, 0.9, 1.9), (0.0, 0.45, 0.3), 38), ("oben", (0.9, 2.75, 1.7), (0.0, 2.05, 0.0), 40), ("seite", (5.4, 1.5, 0.5), (0, 1.25, 0.0), 40), ("fern", (3.5, 1.4, 9.0), (0, 1.25, 0), 50)]
if folder:
    for name in only:
        own = [k for k in lib.PARTS if k.startswith("airack_" + name)]
        shots = getattr(modules[name], "SHOTS", SHOTS)
        parts.shoot(folder, name, [s for s in shots if not wanted or s[0] in wanted], own)
