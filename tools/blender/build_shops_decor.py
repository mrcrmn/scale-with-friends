"""Läden und Gastronomie: alles rund um Händler, Café, Diner, Stände und Werbung.

Ergebnis: assets/models/shops_decor.glb. world/decor/shops_decor.gd stellt die Modelle auf; Vorderseite
nach -Z, Ursprung am Boden in der Mitte (Ausnahmen stehen am Modell). Flächen mit „tint“ nehmen im Spiel
die Farbe aus DecorSet.put() an. Namen der Welt sind Schrift aus Blender, ganze Sätze Label3D mit tr().

    blender -b --factory-startup -P tools/blender/build_shops_decor.py [-- --preview <ordner> --only wind,cart]

Mit --only entstehen nur die genannten Modelle oder Gruppen und nur Bilder, keine .glb.
"""

import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import tech_parts as tech
import shops_parts as parts
import shops_store
import shops_food
import shops_stands

for module in (lib, tech, parts, shops_store, shops_food, shops_stands):
    importlib.reload(module)

MODULES = [shops_store, shops_food, shops_stands]


def option(name):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else ""


groups = [g for m in MODULES for g in m.GROUPS]
only = set(option("--only").split(",")) - {""}
if only:
    groups = [(name, [n for n in names if name in only or n in only], view) for name, names, view in groups]
    groups = [g for g in groups if g[1]]
wanted = {n for g in groups for n in g[1]} if only else None

stage = lib.Stage("SWF_Shops", "shops_decor.glb", "Shops")
for m in MODULES:
    for build in m.BUILD:
        if wanted is None or build.__name__ in wanted:
            build()
if option("--preview"):
    parts.preview(stage, option("--preview"), groups)
    sys.argv.remove("--preview")
if only:
    for name, part in lib.PARTS.items():
        print("TRIS", name, sum(len(p.vertices) - 2 for p in part.object.data.polygons), [m.name for m in part.object.data.materials])
else:
    tech.shelve()
    result = stage.finish()
    print("SHOPS", {k: v for k, v in result.items() if k != "parts"})
