class_name Kit
## Bausatz für Gebäude, Natur und Straße aus Blender (tools/blender/build_kit.py, build_nature.py,
## build_street.py). Liefert die Meshes der Bauteile mit Materialien im Stil „Soft Toy Tech“: Flächen
## mit dem Material „tint“ nehmen die Farbe aus der MultiMesh-Instanz, der Rest ist fest. Teile aus
## nature.glb und street.glb tragen alle Farben in einem Material (Instances.material).

## Spätere Dateien ersetzen gleichnamige Teile: Gebäude aus kit.glb, Natur aus nature.glb
const PATHS: Array[String] = ["res://assets/models/kit.glb", "res://assets/models/nature.glb", "res://assets/models/street.glb"]
const GLASS := Color("ffe6a8")

static var _meshes := {}


## Mesh eines Bauteils (z. B. &"wall_window"); null, wenn es das Teil nicht gibt.
static func mesh(piece: StringName) -> Mesh:
	if _meshes.is_empty():
		_load()
	return _meshes.get(piece)


static func pieces() -> Array:
	if _meshes.is_empty():
		_load()
	return _meshes.keys()


static func _load() -> void:
	for path in PATHS:
		if ResourceLoader.exists(path):
			_load_file(path)
	if _meshes.is_empty():
		push_error("Bausatz fehlt: %s" % PATHS[0])


static func _load_file(path: String) -> void:
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Bausatz lädt nicht: %s" % path)
		return
	var root := scene.instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi.mesh
		if m == null:
			continue
		for i in m.get_surface_count():
			var src := m.surface_get_material(i)
			var mat: Material = material(src.resource_name if src else "") if path == PATHS[0] else Instances.material()
			m.surface_set_material(i, mat)
		_meshes[StringName(mi.name)] = m
	root.free()


static var _mats := {}


## Material je Name aus Blender („kit_tint“ usw.).
static func material(blender_name: String) -> Material:
	var key := blender_name.trim_prefix("kit_")
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D
	match key:
		"tint":
			m = (Palette.mat(Palette.WHITE) as StandardMaterial3D).duplicate()
			m.albedo_color = Color.WHITE   # die Instanzfarbe bringt schon Palette.natural() mit
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true   # Instanzfarben sind Palettenfarben (sRGB)
		"trim":
			m = Palette.mat(Palette.WHITE)
		"glass":
			m = Palette.mat(GLASS, 0.25)
		"door":
			m = Palette.mat(Palette.SERVER_FRONT)
		"metal":
			m = Palette.mat(Color("a9adc2"))
		"base":
			m = Palette.mat(Palette.CONCRETE)
		"accent":
			m = Palette.mat(Palette.SHOP_SIGN)
		"wood":
			m = Palette.mat(Palette.WOOD.darkened(0.2))
		"fence":
			m = Palette.mat(Color(0.66, 0.68, 0.76, 0.35))
		_:
			m = Palette.mat(Palette.WHITE)
	_mats[key] = m
	return m
