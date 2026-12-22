"""Casino „The Lucky Token“: Spielautomat, Gebäude mit Fassade und Einrichtung.

    blender -b --factory-startup -P tools/blender/build_casino.py
"""

import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import casino_slot

importlib.reload(casino_slot)
import casino_house

importlib.reload(casino_house)

stage = lib.Stage("SWF_Casino", "casino.glb", "Casino")
casino_slot.machine()
casino_house.house()
result = stage.finish()
print("CASINO", {k: v for k, v in result.items() if k != "parts"})
