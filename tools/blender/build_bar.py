"""Bar „The Stand-up“ an der Birch Road: Gebäude, Einrichtung, Dartscheibe und Pfeil → bar.glb

    blender -b --factory-startup -P tools/blender/build_bar.py [-- --preview <ordner> [bild …]]
"""

import importlib
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib

importlib.reload(lib)
import tech_parts as tech

importlib.reload(tech)
import swf_house

importlib.reload(swf_house)
import casino_house

importlib.reload(casino_house)
import bar_house

importlib.reload(bar_house)
import bar_room

importlib.reload(bar_room)
import bar_darts

importlib.reload(bar_darts)

# Vorschau: Bild -> Auge, Ziel (Koordinaten des Hauses), Brennweite
VIEWS = {
    "strasse": ((9.5, 3.2, -15.0), (0.6, 2.6, 2.0), 32),
    "seite": ((-15.0, 4.5, -9.0), (-1.5, 2.4, 3.0), 32),
    "giebel": ((2.3, 3.2, -9.0), (2.3, 3.7, 0.0), 34),
    "terrasse": ((-4.2, 1.9, -5.2), (2.4, 1.3, 0.0), 26),
    "tuer": ((2.2, 1.5, 0.6), (1.4, 1.35, 9.0), 20),
    "tresen": ((1.2, 1.55, 5.6), (4.1, 1.45, 9.8), 24),
    "dart": ((-2.9, 1.5, 3.4), (-6.8, 1.5, 3.2), 22),
    "scheibe": ((-5.6, 1.5, 3.2), (-6.8, 1.46, 3.2), 32),
    "ofen": ((1.6, 1.6, 3.2), (6.6, 1.2, 6.0), 22),
    "vorn": ((0.6, 1.6, 7.6), (-0.4, 1.4, 0.2), 18),
    "pool": ((-0.6, 1.7, 4.6), (-5.4, 1.1, 9.8), 20),
    "decke": ((4.0, 9.0, -9.0), (0.0, 0.0, 5.0), 26),
}


def preview(folder, names):
    """Innen und außen aus Augenhöhe; Lampen nur für die Bilder."""
    scene = stage.scene
    board, dart = lib.PARTS["Dartboard"].object, lib.PARTS["Dart"].object
    x, y, z = bar_room.DART
    board.matrix_basis = lib.G2B @ Matrix.Translation((x + 0.115, y, z)) @ Matrix.Rotation(math.pi / 2, 4, "Y") @ lib.B2G
    dart.matrix_basis = lib.G2B @ Matrix.Translation((x + 0.21, y + 0.17, z + 0.02)) @ Matrix.Rotation(math.pi / 2, 4, "Y") @ lib.B2G
    for name in ("Apron", "Cap", "Glow"):
        lib.PARTS[name].object.hide_render = True
    cam = bpy.data.objects.new("Vorschau", bpy.data.cameras.new("Vorschau"))
    scene.collection.objects.link(cam)
    sun = bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", "SUN"))
    sun.data.energy, sun.data.angle = 3.0, 0.1
    sun.rotation_euler = (math.radians(50), 0, math.radians(150))
    scene.collection.objects.link(sun)
    for at, power in [((a, 2.2, b), 45) for a, b in (*bar_room.LAMPS, *bar_room.SHADES)] + [((-5.9, 2.4, 3.2), 25), ((-4.0, 2.3, 8.6), 60)]:
        lamp = bpy.data.objects.new("Lampe", bpy.data.lights.new("Lampe", "POINT"))
        lamp.data.energy, lamp.data.color, lamp.data.shadow_soft_size = power, (1.0, 0.80, 0.55), 0.15
        lamp.location = (lib.G2B @ Vector((*at, 1.0))).to_3d()
        scene.collection.objects.link(lamp)
    world = bpy.data.worlds.new("Vorschau")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.62, 0.72, 0.82, 1), 0.7
    scene.world, scene.camera = world, cam
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    scene.view_settings.view_transform = "Standard"
    os.makedirs(folder, exist_ok=True)
    for name in names or VIEWS:
        eye, target, lens = VIEWS[name]
        a, b = ((lib.G2B @ Vector((*v, 1.0))).to_3d() for v in (eye, target))
        cam.location, cam.data.lens, cam.data.clip_start = a, lens, 0.03
        cam.rotation_euler = (b - a).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(folder, "bar_%s.png" % name)
        bpy.ops.render.render(write_still=True, scene=scene.name)


args = sys.argv[sys.argv.index("--preview") + 1:] if "--preview" in sys.argv else []
if args:
    del sys.argv[sys.argv.index("--preview"):]
stage = lib.Stage("SWF_Bar", "bar.glb", "Bar")
bar_house.house()
bar_room.room()
bar_darts.board()
bar_darts.dart()
result = stage.finish()
if args:
    preview(args[0], args[1:])
print("BAR", {k: v for k, v in result.items() if k != "parts"})
