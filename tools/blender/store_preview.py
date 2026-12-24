"""Vorschaubilder eines Verkaufsraums aus Augenhöhe, mit --preview <ordner> [bild …]."""

import math
import os
import sys

import bpy
from mathutils import Vector

import swf_lib as lib


def run(stage, room, name, folder=None, names=()):
    if folder is None:
        if "--preview" not in sys.argv:
            return
        args = sys.argv[sys.argv.index("--preview") + 1:]
        folder, names = args[0], args[1:]
    scene = stage.scene
    cam = bpy.data.objects.new("Vorschau", bpy.data.cameras.new("Vorschau"))
    scene.collection.objects.link(cam)
    for x, z in room.PANELS:
        lamp = bpy.data.objects.new("Lampe", bpy.data.lights.new("Lampe", "AREA"))
        lamp.data.energy, lamp.data.color, lamp.data.size = 38, (1.0, 0.95, 0.88), 1.0
        lamp.location = (lib.G2B @ Vector((x, room.CEIL - 0.08, z, 1.0))).to_3d()
        scene.collection.objects.link(lamp)
    world = bpy.data.worlds.new("Vorschau")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value, bg.inputs[1].default_value = (0.80, 0.84, 0.90, 1), 0.55
    scene.world, scene.camera = world, cam
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    scene.view_settings.view_transform = "Standard"
    os.makedirs(folder, exist_ok=True)
    for key in names or room.VIEWS:
        eye, target, lens = room.VIEWS[key]
        a, b = ((lib.G2B @ Vector((*v, 1.0))).to_3d() for v in (eye, target))
        cam.location, cam.data.lens, cam.data.clip_start = a, lens, 0.03
        cam.rotation_euler = (b - a).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(folder, "%s_%s.png" % (name, key))
        bpy.ops.render.render(write_still=True, scene=scene.name)
