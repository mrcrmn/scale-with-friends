"""Bewegliche Teile aller Läden (Schiebetür, Warensicherung, Schild „unbezahlt“) → store_kit.glb

    blender -b --factory-startup -P tools/blender/build_store_kit.py

Jedes Teil hat seinen Ursprung am Boden bzw. am Gelenk; benutzt von world/stores/.
"""

import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import swf_house as h

importlib.reload(h)
import store_parts as s

importlib.reload(s)

LEAF_W, LEAF_H = 0.88, 2.33


def part(name, fn, *args):
    p = lib.Part(name)
    fn(p, *args)
    p.build(h.SOFT)


def unpaid_tag(p):
    """Anhänger an einer Schnur, Loch oben im Ursprung."""
    outline = [(-0.045, -0.135), (0.045, -0.135), (0.045, -0.035), (0.022, -0.012), (-0.022, -0.012), (-0.045, -0.035)]
    h.plate(p, outline, -0.003, 0.003, "red", 0.006)
    for z, back in ((0.0042, False), (-0.0042, True)):
        h.poly(p, h.rect(-0.034, 0.034, -0.118, -0.062), z, "white", back)
    p.tube([(0, -0.022, 0), (0.006, 0.02, 0), (0, 0.05, 0)], 0.0022, "ink", seg=5)


stage = lib.Stage("SWF_StoreKit", "store_kit.glb", "StoreKit")
part("LeafL", s.sliding_leaf, LEAF_W, LEAF_H, 1)
part("LeafR", s.sliding_leaf, LEAF_W, LEAF_H, -1)
part("LeafGlass", s.sliding_glass, LEAF_W, LEAF_H)
part("Track", s.door_track, 1.70, 2.35, 0.90)
part("Gate", s.gate)
part("GateLamp", s.gate_lamp)
part("Unpaid", unpaid_tag)
part("Soon", s.soon_box)
result = stage.finish()
print("STORE_KIT", result["total"], result["tris"])
