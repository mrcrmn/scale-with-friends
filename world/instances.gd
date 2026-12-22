class_name Instances
## Zeichnet viele gleiche Bauteile aus nature.glb, street.glb und variants.glb mit einem Draw Call: eine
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


## Gemeinsames Material; sway, calm und flutter sagen, wie es im Wind geht (PlantWind.material_args).
static func material(sway := 0.0, calm := 0.0, flutter := 0.0) -> ShaderMaterial:
	var key := Vector3(sway, calm, flutter)
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("fixed_colors", PackedColorArray(FIXED.map(
			func(id: String) -> Color: return ModelLib.material(id).albedo_color)))
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("calm", calm)
		m.set_shader_parameter("flutter", flutter)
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
	for i in items.size():
		var xf := place(items[i])
		xf.origin -= origin
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, _in_game(piece, items[i].color))
		if items[i].has("mark"):
			BreakMark.instance(items[i].mark, mm, i, xf, Transform3D(Basis(), origin), mat)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "%s_%d_%d" % [piece, int(origin.x), int(origin.z)]
	mmi.multimesh = mm
	mmi.material_override = mat       # null: gemeinsames Material aus Kit
	mmi.position = origin
	return mmi


## Verschiedene Teile zu einem einzigen Netz verschmolzen, die Farben in den Eckpunkten: für Straßenmöbel,
## von denen es viele Ausführungen, aber je Kachel nur wenige Stücke gibt. Was wächst, trägt seinen Wind im UV2.
static func merged(items: Array, origin: Vector3, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var painted := {}                # [Teil, Farbe] → ArrayMesh
	for it: Dictionary in items:
		var key := [it.piece, it.color]
		if not painted.has(key):
			painted[key] = _painted(it.piece, it.color)
		if painted[key]:
			var xf := place(it)
			xf.origin -= origin
			BreakMark.append(st, painted[key], 0, xf, it.mark if it.has("mark") else BreakMark.kit(it.piece, place(it)))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	BreakMark.seal(st, mi.mesh, Transform3D(Basis(), origin), mat)
	mi.material_override = mat
	mi.position = origin
	return mi


## Teil in einer Farbe: Instanzfarbe mal Schattierung, wie es der Shader bei einer MultiMesh rechnet.
static func _painted(piece: StringName, color: Color) -> ArrayMesh:
	var mesh := Kit.mesh(piece)
	if mesh == null:
		push_warning("Teil fehlt im Bausatz: %s" % piece)
		return null
	var from := mesh.surface_get_arrays(0)
	var tint := _in_game(piece, color)
	var colors: PackedColorArray = from[Mesh.ARRAY_COLOR]
	for i in colors.size():
		colors[i] *= tint
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		arrays[slot] = from[slot]
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = _wind(piece, from)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## UV2 für den Wind (PlantWind); null, wenn das Teil still steht. Das Material je Ecke steckt im UV.
static func _wind(piece: StringName, from: Array) -> Variant:
	if not PlantWind.moves(piece):
		return null
	var points: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = from[Mesh.ARRAY_TEX_UV]
	var by := {}                     # Nummer der Farbe → UV2 aller Ecken in dieser Farbe
	var out := PackedVector2Array()
	out.resize(points.size())
	for i in points.size():
		var code := int(uv[i].x * 16.0)
		if not by.has(code):
			by[code] = PlantWind.weights(piece, "", FIXED[code], points)
		if not by[code].is_empty():
			out[i] = by[code][i]
	return out


## Farbe, wie sie im Spiel aussieht: Laub wärmer, alles andere natürlich.
static func _in_game(piece: StringName, color: Color) -> Color:
	var leafy := LEAFY.any(func(p: String) -> bool: return String(piece).begins_with(p))
	return foliage(color) if leafy else Palette.natural(color)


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
