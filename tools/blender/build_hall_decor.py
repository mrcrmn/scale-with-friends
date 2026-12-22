"""Einrichtung der Gewerbehalle: erstes Büro mit Küche, Sitzecke und Kram des Vormieters.

Ergebnis: assets/models/hall_decor.glb, aufgestellt von world/decor/hall_decor.gd nach dem Plan in
world/decor/hall_plan.gd. Jedes Modell steht auf y = 0 (Wandstücke: Rückseite bei z = 0) und schaut
nach -Z. Material „tint“ nimmt die Farbe aus dem Plan an. Bildschirmbilder und Texte setzt das Spiel.

    blender -b --factory-startup -P tools/blender/build_hall_decor.py -- --preview <ordner> [Modell …]
"""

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
import tech_parts

importlib.reload(tech_parts)
import hall_kit

importlib.reload(hall_kit)
import hall_lounge
import hall_office
import hall_walls

for part in (hall_office, hall_lounge, hall_walls):
    importlib.reload(part)

CELL = (420, 420)
COLS = 4


def sheets(stage, folder, only=()):
    """Kontaktbögen: jedes Modell einzeln schräg von vorn, zwölf je Bild."""
    scene = stage.scene
    cam = bpy.data.objects.new("Vorschau", bpy.data.cameras.new("Vorschau"))
    sun = bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", "SUN"))
    sun.data.energy, sun.data.angle = 3.0, 0.2
    sun.rotation_euler = (math.radians(42), 0, math.radians(150))
    world = bpy.data.worlds.new("Vorschau")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.55, 0.58, 0.62, 1), 0.8
    for ob in (cam, sun):
        scene.collection.objects.link(ob)
    scene.world, scene.camera = world, cam
    scene.render.engine = "BLENDER_EEVEE"
    size = (1000, 800) if only else CELL
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.view_settings.view_transform = "Standard"
    cam.data.lens = 60
    os.makedirs(folder, exist_ok=True)
    names = [n for n in hall_kit.NAMES if not only or n in only]
    tiles = []
    for name in names:
        for other in lib.PARTS.values():
            other.object.hide_render = other.name != name
        ob = lib.PARTS[name].object
        pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        lo, hi = Vector(map(min, zip(*pts))), Vector(map(max, zip(*pts)))
        center, radius = (lo + hi) * 0.5, (hi - lo).length * 0.5
        for i, direction in enumerate(((-0.55, 0.42, -0.85), (0.75, 0.5, 0.75)) if only else ((-0.55, 0.42, -0.85),)):
            to = (lib.G2B @ Vector((*direction, 0.0))).to_3d().normalized()
            cam.location = center + to * radius * 3.7
            cam.rotation_euler = (-to).to_track_quat("-Z", "Y").to_euler()
            cam.data.clip_start, cam.data.clip_end = 0.01, 100.0
            path = os.path.join(folder, "%s%s.png" % (name if only else "_tile", "_hinten" if i else ""))
            scene.render.filepath = path
            bpy.ops.render.render(write_still=True, scene=scene.name)
            if not only:
                img = bpy.data.images.load(path)
                buf = np.empty(CELL[0] * CELL[1] * 4, dtype=np.float32)
                img.pixels.foreach_get(buf)
                tiles.append(buf.reshape(CELL[1], CELL[0], 4))
                bpy.data.images.remove(img)
    for s in range(0, len(tiles), COLS * 3):
        part = tiles[s:s + COLS * 3]
        rows = math.ceil(len(part) / COLS)
        out = np.ones((rows * CELL[1], COLS * CELL[0], 4), dtype=np.float32)
        for i, t in enumerate(part):
            r, c = rows - 1 - i // COLS, i % COLS
            out[r * CELL[1]:(r + 1) * CELL[1], c * CELL[0]:(c + 1) * CELL[0]] = t
        img = bpy.data.images.new("Bogen", COLS * CELL[0], rows * CELL[1])
        img.pixels.foreach_set(out.ravel())
        img.filepath_raw = os.path.join(folder, "bogen_%d.png" % (s // (COLS * 3) + 1))
        img.file_format = "PNG"
        img.save()


hall_kit.NAMES.clear()
lib.GLOWING = (*lib.GLOWING, "hall_lamp")
args = sys.argv[sys.argv.index("--preview") + 1:] if "--preview" in sys.argv else []
sys.argv = [a for a in sys.argv if a != "--preview"]
stage = lib.Stage("SWF_HallDecor", "hall_decor.glb", "HallDecor")
for build in hall_office.ALL + hall_lounge.ALL + hall_walls.ALL:
    build()
result = stage.finish()
print("HALL_DECOR %d Modelle, %d Dreiecke, %d kB" % (result["parts"], result["total"], result["size"] // 1024))
for name, count in result["tris"].items():
    print("  %-16s %5d" % (name, count))
if args:
    clear = bpy.data.materials.get("swf_hall_glass")
    if clear:                                               # Vorschau: klares Glas wie im Spiel
        bsdf = next(n for n in clear.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Alpha"].default_value = 0.2
        clear.surface_render_method = "BLENDED"
    sheets(stage, args[0], args[1:])
