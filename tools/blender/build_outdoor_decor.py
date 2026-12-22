"""Freizeit und Natur: See, Wald, Wüste, Küste und versteckte Fundstücke → assets/models/outdoor_decor.glb.

Jedes Modell steht mit dem Ursprung auf dem Boden (Schwimmendes auf der Wasserlinie) und schaut
nach -Z. Pfosten reichen ein Stück in die Erde, damit am Hang nichts schwebt. Aufgestellt wird
alles von world/decor/outdoor_decor.gd, die Plätze sucht world/decor/outdoor_plan.gd.
„tint“ nimmt die Farbe je Exemplar an.

    blender -b --factory-startup -P tools/blender/build_outdoor_decor.py
"""

import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import outdoor_shapes

importlib.reload(outdoor_shapes)

stage = lib.Stage("SWF_Outdoor", "outdoor_decor.glb", "Outdoor")
for name in ("outdoor_lake", "outdoor_land", "outdoor_desert", "outdoor_finds"):
    importlib.reload(importlib.import_module(name)).build()
tech.shelve(0.6)
result = stage.finish()
print("OUTDOOR", {k: v for k, v in result.items() if k != "parts"})
