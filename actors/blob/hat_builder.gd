class_name HatBuilder
extends RefCounted
## Hüte aus assets/models/ (hats.glb aus tools/blender/build_blob.py), eingefärbt nach HatData.
## Koordinaten im Körperraum des Blobs (vor SIZE): Scheitel bei TOP, vorn ist -z.

const SHAPES: Array[StringName] = [&"cap", &"beanie", &"party", &"crown", &"headset", &"propeller", &"cone_hat"]
const TOP := BlobVisual.BODY_Y + BlobVisual.BODY_R * 1.2   ## Scheitel (SHAPE.y = 1.2)


static func build(hat: HatData) -> Node3D:
	var root := Node3D.new()
	root.name = "Hut_%s" % hat.id
	var src := ModelLib.scene(hat.file)
	if src == null:
		return root
	var n := src.find_child(hat.shape, true, false) as MeshInstance3D
	if n:
		var skins := {
			"hat": Palette.mat(hat.color),
			"hat_dark": Palette.mat(hat.color.darkened(0.16)),
			"hat_accent": Palette.mat(hat.accent, 0.35 if hat.shape in [&"headset", &"crown"] else 0.0),
		}
		for mi in ModelLib.meshes(n):
			ModelLib.paint(mi, skins)
			mi.owner = null
		n.get_parent().remove_child(n)
		root.add_child(n)
		var blades := n.find_child("Blades", true, false) as Node3D
		if blades:
			var spin := Spinner.new()
			spin.blades = blades
			root.add_child(spin)
		if hat.shape == InternHat.SHAPE:
			InternHat.dress(n)
	src.free()
	return root


## Höchster Punkt eines gebauten Huts im Körperraum.
static func top_of(hat: Node3D) -> float:
	var y := 0.0
	for mi in ModelLib.meshes(hat):
		var up := mi.position.y
		if mi.get_parent() is MeshInstance3D:
			up += (mi.get_parent() as Node3D).position.y
		y = maxf(y, up + mi.get_aabb().end.y)
	return y


## Dreht den Propeller.
class Spinner extends Node:
	var blades: Node3D

	func _process(delta: float) -> void:
		blades.rotation.y += delta * 9.0
