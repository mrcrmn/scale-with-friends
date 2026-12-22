"""Altes Atomkraftwerk „Valley Atomic“ in allen Zuständen: Ruine, Baustelle, restauriert.

    blender -b --factory-startup -P tools/blender/build_power_station.py [-- --only shell,inside,ruin,site] [--blend <datei>]

→ assets/models/power_station.glb. Die Teile baut world/power_station.gd zusammen, Farben und Alterung stehen
in world/power_station_look.gd. Aufbau: power_station_parts.py (Bausteine), _shell (außen), _inside (Halle,
Leitstand, Reaktor), _ruin (Verfall), _site (Gerüst und Kran).
"""

import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import power_station_parts as parts

importlib.reload(parts)

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
only = args[args.index("--only") + 1].split(",") if "--only" in args else ["shell", "inside", "ruin", "site"]

stage = lib.Stage("SWF_PowerStation", "power_station.glb", "PowerStation")
if only != ["shell", "inside", "ruin", "site"]:
    stage.out = os.path.join(os.environ.get("TEMP", "/tmp"), "power_station_teil.glb")      # Teilbau nie ins Spiel
for name in only:
    module = importlib.import_module("power_station_" + name)
    importlib.reload(module)
    module.build()
if "--blend" in args:
    import bpy
    bpy.ops.wm.save_as_mainfile(filepath=args[args.index("--blend") + 1], copy=True)
parts.pack()
result = stage.finish()
for name, tris in sorted(result["tris"].items(), key=lambda e: -e[1]):
    print("  %-14s %6d" % (name, tris))
print("KRAFTWERK", result["total"], "Dreiecke,", result["size"] // 1024, "KB,", result["glb"])
