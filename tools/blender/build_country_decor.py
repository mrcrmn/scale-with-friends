"""Land und Landstraße: Weiden mit Tieren, Hofladen, Gewächshaus, Reben, Rastplatz, Kilometersteine
und kleine Geschichten am Weg (Friedhof der Start-ups, Krypto-Schuppen, Funkmast, Gründerbus …).

Ergebnis: assets/models/country_decor.glb, zusammengestellt von world/decor/country_plan.gd und gezeichnet
von world/decor/country_decor.gd. Ursprung ist die Mitte der Standfläche, die Vorderseite zeigt nach -Z.
Bewegliche Teile sind eigene Modelle mit dem Ursprung im Gelenk (Lage: CountryPlan.JOINTS).

    blender -b --factory-startup -P tools/blender/build_country_decor.py [-- --preview <ordner> [--only name,name]]
"""

import importlib
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import swf_lib as lib
import tech_parts as tech
import homes_parts
import country_shapes
import country_farm

MODULES = [lib, tech, homes_parts, country_shapes, country_farm]
for name in ("country_road", "country_tales"):
    if os.path.exists(os.path.join(HERE, name + ".py")):
        MODULES.append(importlib.import_module(name))
for module in MODULES:
    importlib.reload(module)
BUILDERS = [b for m in MODULES for key in ("FARM", "ROAD", "TALES") for b in getattr(m, key, [])]


def option(name):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else ""


def portraits(folder, size=(640, 480)):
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
    glass = bpy.data.materials.get("swf_land_glass")
    if glass:
        next(n for n in glass.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Alpha"].default_value = 0.22
    os.makedirs(folder, exist_ok=True)
    obs = {name: part.object for name, part in lib.PARTS.items()}
    turn = math.radians(float(option("--turn") or 0.0))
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
        cam.location = center + to * radius * 4.5
        cam.rotation_euler = (-to).to_track_quat("-Z", "Y").to_euler()
        cam.data.clip_start, cam.data.clip_end = radius * 0.02, radius * 20.0
        scene.render.filepath = os.path.join(folder, name + ".png")
        bpy.ops.render.render(write_still=True, scene=scene.name)


stage = lib.Stage("SWF_CountryDecor", "country_decor.glb", "CountryDecor")
only = [n for n in option("--only").split(",") if n]
for build in BUILDERS:
    if not only or build.__name__ in only:
        build()
tech.shelve()
if only:                                                                       # Probe: nur ansehen, nichts exportieren
    for name, part in lib.PARTS.items():
        part.object.data.calc_loop_triangles()
        print("TRIS %5d %s" % (len(part.object.data.loop_triangles), name))
    portraits(option("--preview"))
else:
    folder = option("--preview")
    if folder:
        sys.argv.remove("--preview")
    result = stage.finish()
    for name, count in result["tris"].items():
        print("TRIS %5d %s" % (count, name))
    print("COUNTRY", {k: v for k, v in result.items() if k not in ("parts", "tris")}, len(result["tris"]))
    if folder:
        portraits(folder)
