class_name ModelShelf
extends RefCounted
## Regal für .glb-Dateien mit vielen einzelnen Modellen (items.glb, rack.glb, power.glb): packt jedes
## Modell einmal ein und gibt danach Kopien davon heraus. Netze und Materialien teilen sich alle.

static var _packed := {}        ## Datei → {Name → PackedScene}


## Neues Exemplar eines Modells, mit dem Ursprung aus Blender auf (0, 0, 0). null, wenn es fehlt.
static func take(file: String, model: StringName) -> MeshInstance3D:
	var scene: PackedScene = _shelf(file).get(model)
	return scene.instantiate() as MeshInstance3D if scene else null


static func has(file: String, model: StringName) -> bool:
	return _shelf(file).has(model)


static func names(file: String) -> Array:
	return _shelf(file).keys()


static func _shelf(file: String) -> Dictionary:
	if _packed.has(file):
		return _packed[file]
	var shelf := {}
	var root := ModelLib.scene(file) if ResourceLoader.exists(ModelLib.DIR + file) else null
	if root:
		# Nur ganze Modelle: Bewegliche Teile (Head, Led) hängen an ihrem Modell und kommen mit ihm
		var models := ModelLib.meshes(root).filter(func(mi: MeshInstance3D) -> bool: return not (mi.get_parent() is MeshInstance3D))
		for model: MeshInstance3D in models:
			model.owner = null
			model.get_parent().remove_child(model)
			model.position = Vector3.ZERO
			for part in ModelLib.meshes(model):
				part.owner = model if part != model else null
			var scene := PackedScene.new()
			scene.pack(model)
			shelf[StringName(model.name)] = scene
			model.free()
		root.free()
	_packed[file] = shelf
	return shelf
