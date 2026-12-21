class_name Instances
## Zeichnet viele gleiche Bauteile aus nature.glb und street.glb mit einem Draw Call: eine
## MultiMesh je Teil und Kachel, Farbe je Instanz, ein gemeinsamer Shader für alle Farben.
##
## Eintrag: {"piece", "color", dazu "xf" (Transform3D) oder "pos", "yaw" und "scale"}

const SHADER := preload("res://world/instanced.gdshader")
## Feste Farben der Teile, Reihenfolge wie PACKED in tools/blender/swf_lib.py
const FIXED: Array[String] = ["tint", "bark", "birch", "leaf", "ink", "wood", "pollen", "blossom",
	"steel", "dark", "white", "light", "concrete", "tire", "red", "pole"]

## Diese Teile sind Laub und Gras: Mint rückt zum warmen Grün hin (Palette.leaf)
const LEAFY := ["tree", "bush", "hedge", "reed", "grass", "cactus"]

static var _mats := {}


## Gemeinsames Material: sway = Ausschlag im Wind je Meter Höhe über calm.
static func material(sway := 0.0, calm := 0.0) -> ShaderMaterial:
	var key := Vector2(sway, calm)
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("fixed_colors", PackedColorArray(FIXED.map(
			func(id: String) -> Color: return ModelLib.material(id).albedo_color)))
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("calm", calm)
		_mats[key] = m
	return _mats[key]


## Laubfarbe im Spiel: Aus der Nähe wirken Kronen durch ihren eigenen Schatten dunkel und zu satt.
static func foliage(color: Color) -> Color:
	var c := Palette.leaf(color)
	return Color.from_hsv(c.h, c.s * 0.82, minf(c.v * 1.22, 1.0))


static func place(it: Dictionary) -> Transform3D:
	if it.has("xf"):
		return it.xf
	return Transform3D(Basis(Vector3.UP, float(it.yaw)).scaled(Vector3.ONE * float(it.scale)), it.pos)


## Nach Kacheln und Teilen sortieren: Vector2i → {Teil → Array der Einträge}.
static func tiles(items: Array[Dictionary], tile: float) -> Dictionary:
	var out := {}
	for it in items:
		var p := place(it).origin
		var key := Vector2i(floori(p.x / tile), floori(p.z / tile))
		if not out.has(key):
			out[key] = {}
		var by_piece: Dictionary = out[key]
		if not by_piece.has(it.piece):
			by_piece[it.piece] = []
		by_piece[it.piece].append(it)
	return out


static func center(key: Vector2i, tile: float) -> Vector3:
	return Vector3((key.x + 0.5) * tile, 0.0, (key.y + 0.5) * tile)


## Eine MultiMesh aus gleichen Teilen (null, wenn das Teil im Bausatz fehlt).
static func batch(piece: StringName, items: Array, origin: Vector3, mat: Material = null) -> MultiMeshInstance3D:
	var mesh := Kit.mesh(piece)
	if mesh == null:
		push_warning("Teil fehlt im Bausatz: %s" % piece)
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	var leafy := LEAFY.any(func(p: String) -> bool: return String(piece).begins_with(p))
	for i in items.size():
		var xf := place(items[i])
		xf.origin -= origin
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, foliage(items[i].color) if leafy else Palette.natural(items[i].color))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "%s_%d_%d" % [piece, int(origin.x), int(origin.z)]
	mmi.multimesh = mm
	mmi.material_override = mat       # null: gemeinsames Material aus Kit
	mmi.position = origin
	return mmi


## Einzelnes Teil, z. B. ein Schild, das sich bewegt.
static func single(piece: StringName, color := Color.WHITE) -> MultiMeshInstance3D:
	var mmi := batch(piece, [{"xf": Transform3D(), "color": color}], Vector3.ZERO)
	if mmi:
		mmi.name = String(piece)
	return mmi


## Sichtweite mit weichem Ausblenden (gemessen bis zur Mitte der Kachel).
static func limit(node: GeometryInstance3D, distance: float, fade := 0.0) -> void:
	node.visibility_range_end = distance
	node.visibility_range_end_margin = fade
	if fade > 0.0:
		node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
