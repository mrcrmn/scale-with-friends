"""Stadt-Deko: alles, was auf Plätzen und am Straßenrand steht → assets/models/city_decor.glb.

Drei Module: city_street.py (Straßenraum), city_square.py (Plätze), city_play.py (Spielplatz, Baustelle).
Ursprung jedes Modells ist der Boden in der Mitte, die Vorderseite zeigt nach -Z; Fundamente reichen
FOOT tief in den Boden. „tint“ nimmt die Farbe aus DecorSet.put(). Eigene Modelle haben auch Teile, die
sich bewegen oder leuchten (schaukel_sitz, wippe_balken, ampel_licht, taube_fluegel, fahne, brunnen_wasser).

    blender -b --factory-startup -P tools/blender/build_city_decor.py -- --preview <ordner> [modell …]
"""

import colorsys
import importlib
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import city_parts
import city_play
import city_square
import city_street

for module in (city_parts, city_street, city_square, city_play):
    importlib.reload(module)


# --- Vorschau ------------------------------------------------------------------------------------

def natural(c):
    """Wie Palette.natural() im Spiel."""
    def ramp(a, b, x):
        return lib.smooth((x - a) / (b - a))
    h, s, v = colorsys.rgb_to_hsv(*c)
    tone, bright = ramp(0.03, 0.16, s), ramp(0.3, 0.75, v)
    return colorsys.hsv_to_rgb(h, min(s * (1 + 0.28 * tone), 0.85), v * (1 + ((0.9 - 0.04 * tone) - 1) * bright))


def contact_sheets(folder, only=(), cols=4, rows=3, tile=(480, 400)):
    """Jedes Modell einzeln, je zwölf auf einem Bild."""
    scene = lib.STAGE.scene
    for name in lib.PREVIEW:
        m = bpy.data.materials.get("swf_" + name)
        if m and name not in lib.GLOWING:
            node = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            node.inputs["Base Color"].default_value = (*lib.srgb(natural(lib.PREVIEW[name])), 1)
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera"))
    sun = bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", "SUN"))
    sun.data.energy, sun.data.angle = 3.4, 0.05
    sun.rotation_euler = (math.radians(50), 0, math.radians(150))
    floor = bpy.data.objects.new("Boden", bpy.data.meshes.new("Boden"))
    floor.data.from_pydata([(-900, -900, 0), (900, -900, 0), (900, 900, 0), (-900, 900, 0)], [], [(0, 1, 2, 3)])
    ground = bpy.data.materials.new("Boden")
    ground.use_nodes = True
    next(n for n in ground.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.30, 0.40, 0.17, 1)
    floor.data.materials.append(ground)
    world = bpy.data.worlds.new("Vorschau")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.55, 0.68, 0.85, 1), 0.75
    for ob in (cam, sun, floor):
        scene.collection.objects.link(ob)
    scene.world, scene.camera = world, cam
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = tile
    scene.view_settings.view_transform = "Standard"
    cam.data.lens = 55
    cam.data.clip_end = 2000
    os.makedirs(folder, exist_ok=True)
    parts = [p for p in lib.PARTS.values() if p.parent is None and (not only or p.name in only)]
    shots = []
    for part in parts:
        ob = part.object
        pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        lo, hi = Vector(map(min, zip(*pts))), Vector(map(max, zip(*pts)))
        lo.z = max(lo.z, -0.02)
        center, radius = (lo + hi) * 0.5, max((hi - lo).length * 0.5, 0.05)
        floor.location = (0, 0, 0 if min(p.z for p in pts) > -0.26 and max(p.z for p in pts) > 0.30 or min(p.z for p in pts) > -0.02 else min(p.z for p in pts) - 0.3)
        for k, d in enumerate([(-0.55, 0.34, -0.9)] if not only else [(-0.55, 0.34, -0.9), (0.75, 0.5, 0.75), (0.0, 0.12, -1.0), (-1.0, 0.15, 0.05)]):
            to = (lib.G2B @ Vector((*d, 0))).to_3d().normalized()
            cam.location = center + to * radius * 3.9
            cam.rotation_euler = (-to).to_track_quat("-Z", "Y").to_euler()
            for other in lib.PARTS.values():
                other.object.hide_render = other is not part
            path = os.path.join(folder, "_%s_%d.png" % (part.name, k))
            scene.render.filepath = path
            bpy.ops.render.render(write_still=True, scene=scene.name)
            shots.append((part.name, path))
    if only:
        cols, rows = 4, max(1, min(4, len(parts)))
    step = cols * rows
    for i in range(0, len(shots), step):
        out = np.ones((rows * tile[1], cols * tile[0], 4), dtype=np.float32)
        for j, (_name, path) in enumerate(shots[i:i + step]):
            im = bpy.data.images.load(path)
            px = np.empty(tile[0] * tile[1] * 4, dtype=np.float32)
            im.pixels.foreach_get(px)
            r, c = rows - 1 - j // cols, j % cols
            out[r * tile[1]:(r + 1) * tile[1], c * tile[0]:(c + 1) * tile[0]] = px.reshape(tile[1], tile[0], 4)
            bpy.data.images.remove(im)
            os.remove(path)
        img = bpy.data.images.new("Bogen", cols * tile[0], rows * tile[1])
        img.pixels.foreach_set(out.ravel())
        img.filepath_raw = os.path.join(folder, ("%s_%d.png" % ("detail" if only else "bogen", i // step + 1)))
        img.file_format = "PNG"
        img.save()
        print("BOGEN", img.filepath_raw, [n for n, _p in shots[i:i + step]])


stage = lib.Stage("SWF_City", "city_decor.glb", "CityDecor")
city_street.build()
city_square.build()
city_play.build()
tech.shelve(0.6)
args = sys.argv[sys.argv.index("--preview") + 1:] if "--preview" in sys.argv else []
sys.argv = [a for a in sys.argv if a != "--preview"]
result = stage.finish()
for name, tris in result["tris"].items():
    print("CITY %-22s %5d Dreiecke, %d Materialien" % (name, tris, len(lib.PARTS[name].object.data.materials)))
print("CITY gesamt", result["total"], "Größe", result["size"])
if args:
    contact_sheets(args[0], args[1:])
