"""Gärten im Wohngebiet: was Familien, Gartenfreunde, Grillfans, Bastler, Technikfans und
Ruhesuchende vor und neben ihr Haus stellen.

Ergebnis: assets/models/homes_decor.glb, zusammengestellt von world/decor/garden_plan.gd und gezeichnet
von world/decor/homes_decor.gd. Ursprung ist die Mitte der Standfläche, die Vorderseite zeigt nach -Z.
„tint“, „tint_dark“ und „tint_light“ nehmen im Spiel die Farbe des Gartens an.

    blender -b --factory-startup -P tools/blender/build_homes_decor.py [-- --preview <ordner> [--only name,name]]
"""

import importlib
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import swf_lib as lib
import tech_parts as tech
import homes_parts
import homes_play
import homes_garden
import homes_maker

for module in (lib, tech, homes_parts, homes_play, homes_garden, homes_maker):
    importlib.reload(module)

ALPHA = {"home_glass": 0.22, "home_net": 0.28}                                 # nur für die Vorschau
BUILDERS = [*homes_play.FAMILY, *homes_play.GRILL, *homes_garden.GARDENER, *homes_garden.QUIET, *homes_garden.COMMON,
            *homes_maker.TINKER, *homes_maker.TECHIE, *homes_maker.SPECIAL]


def option(name):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else ""


def portraits(folder, size=(560, 440)):
    """Ein Bild je Modell, schräg von vorn."""
    scene = lib.STAGE.scene
    cam = bpy.data.objects.new("Vorschau", bpy.data.cameras.new("Vorschau"))
    sun = bpy.data.objects.new("Sonne", bpy.data.lights.new("Sonne", "SUN"))
    sun.data.energy, sun.data.angle = 3.0, 0.1
    sun.rotation_euler = (math.radians(48), 0, math.radians(-35))
    world = bpy.data.worlds.new("Vorschau")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.42, 0.50, 0.42, 1), 0.9
    for ob in (cam, sun):
        scene.collection.objects.link(ob)
    scene.world, scene.camera = world, cam
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.view_settings.view_transform = "Standard"
    cam.data.lens = 60
    for name, alpha in ALPHA.items():
        mat = bpy.data.materials.get("swf_" + name)
        if mat:
            bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            bsdf.inputs["Alpha"].default_value = alpha
    os.makedirs(folder, exist_ok=True)
    obs = {name: part.object for name, part in lib.PARTS.items()}
    turn = float(option("--turn") or 0.0)
    for name, ob in obs.items():
        for other in obs.values():
            other.hide_render = other is not ob
        scene.view_layers[0].update()
        pts = [ob.matrix_world @ Vector(c) for c in ob.bound_box]
        lo, hi = Vector(map(min, zip(*pts))), Vector(map(max, zip(*pts)))
        center, radius = (lo + hi) * 0.5, (hi - lo).length * 0.5
        d = Vector((-0.55, 0.42, -0.85))
        d = Vector((d.x * math.cos(turn) + d.z * math.sin(turn), d.y, d.z * math.cos(turn) - d.x * math.sin(turn)))
        to = (lib.G2B @ d.to_4d()).to_3d().normalized()
        cam.location = center + to * radius * 3.8
        cam.rotation_euler = (-to).to_track_quat("-Z", "Y").to_euler()
        cam.data.clip_start, cam.data.clip_end = radius * 0.02, radius * 20.0
        scene.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True, scene=scene.name)


stage = lib.Stage("SWF_HomesDecor", "homes_decor.glb", "HomesDecor")
only = [n for n in option("--only").split(",") if n]
for build in BUILDERS:
    if not only or build.__name__ in only:
        build()
tech.shelve()
if only:                                                                       # Probe: nur ansehen, nichts exportieren
    portraits(option("--preview"))
else:
    folder = option("--preview")
    if folder:
        sys.argv.remove("--preview")
    result = stage.finish()
    for name, count in result["tris"].items():
        print("TRIS %5d %s" % (count, name))
    print("HOMES", {k: v for k, v in result.items() if k not in ("parts", "tris")}, len(result["tris"]))
    if folder:
        portraits(folder)
