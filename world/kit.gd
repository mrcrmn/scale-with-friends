class_name Kit
## Bausatz für Gebäude, Natur und Straße aus Blender (tools/blender/build_kit.py, build_nature.py,
## build_street.py, build_variants.py). Liefert die Meshes der Bauteile mit Materialien im Stil
## „Soft Toy Tech“: Flächen mit dem Material „tint“ nehmen die Farbe aus der MultiMesh-Instanz, der Rest ist fest. Teile aus
## nature.glb, street.glb und variants.glb tragen alle Farben in einem Material (Instances.material).
## Wände, Türen, Lampen und Scheiben der Gebäude haben eigene Shader in world/life/, die Farben,
## Zimmer und Uhrzeiten je Instanz lesen (StoryPlan, WindowTable).

## Spätere Dateien ersetzen gleichnamige Teile: Gebäude aus kit.glb, Natur aus nature.glb
const PATHS: Array[String] = ["res://assets/models/kit.glb", "res://assets/models/nature.glb", "res://assets/models/street.glb",
	"res://assets/models/variants.glb"]
const GLASS := Color("ffe6a8")
const LIFE := {"wall": "house_wall", "room": "room_window", "lamp": "house_lamp", "door": "house_paint"}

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


## Hat das Teil Flächen, die Zusatzdaten je Instanz lesen (Fenster, Lampen, Türen, Wände)?
static func is_lived_in(piece: StringName) -> bool:
	var m := mesh(piece)
	for i in m.get_surface_count() if m else 0:
		if m.surface_get_material(i) is ShaderMaterial and m.surface_get_material(i) in _life:
			return true
	return false


## Werte für alle Shader aus world/life/ setzen, z. B. die Uhrzeit.
static func set_life(parameter: StringName, value: Variant) -> void:
	for key: String in LIFE:
		(material(key) as ShaderMaterial).set_shader_parameter(parameter, value)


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
			var mat: Material = facade(src.resource_name if src else "") if path == PATHS[0] else Instances.material()
			m.surface_set_material(i, mat)
		_meshes[StringName(mi.name)] = m
	root.free()


## Struktur der Gebäude je Material; sie läuft über die Wandmodule hinweg durch
const SURFACES := {"tint": &"plaster", "base": &"concrete", "wood": &"wood", "metal": &"metal"}

static var _mats := {}
static var _facades := {}
static var _life: Array[ShaderMaterial] = []


## Material je Name aus Blender („kit_tint“ usw.).
static func material(blender_name: String) -> Material:
	var key := blender_name.trim_prefix("kit_")
	if _mats.has(key):
		return _mats[key]
	if LIFE.has(key):
		_mats[key] = _life_material(key)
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


## Dasselbe Material mit Putz, Beton, Holz oder Metall: nur für die Bauteile der Gebäude. Deko teilt
## sich „tint“ für alle matten Farben und bliebe sonst nicht glatt.
static func facade(blender_name: String) -> Material:
	var key := blender_name.trim_prefix("kit_")
	if not SURFACES.has(key):
		return material(key)
	if not _facades.has(key):
		_facades[key] = ModelLib.surface(material(key), SURFACES[key], true, 5.0)
	return _facades[key]


static func _life_material(key: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://world/life/%s.gdshader" % LIFE[key])
	m.set_shader_parameter("window_table", WindowTable.new().texture())
	if key == "room":
		for state: String in ["day", "lit", "cast"]:
			m.set_shader_parameter("rooms_" + state, load("res://assets/rooms/rooms_%s.webp" % state))
	if key == "wall" and not ModelLib.is_plain():
		var plaster := load("res://data/finishes/plaster.tres") as SurfaceData
		m.set_shader_parameter("plaster", plaster.albedo)
		m.set_shader_parameter("plaster_lift", 1.0 / plaster.mean)
	_life.append(m)
	return m
