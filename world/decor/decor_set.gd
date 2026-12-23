class_name DecorSet
extends Node3D
## Basis für eine Gruppe Deko (world/decor/*_decor.gd): stellt Modelle aus einer .glb auf. Gleiche
## Modelle zeichnet commit() je Kachel gebündelt als MultiMesh mit Sichtweite; die Kollision sammelt
## ein Körper je Kachel. Flächen mit dem Material „tint“ nehmen die Farbe aus put().

const TILE := 128.0
const FADE := 15.0

var file := ""                   ## .glb in assets/models/
var sight := 140.0               ## ab hier unsichtbar (m); 0 = immer sichtbar
var shadows := true
var _batches := {}               ## Vector2i → {Modell → Array[{"xf", "color"}]}
var _solids := {}                ## Vector2i → StaticBody3D

static var _parts := {}          ## "Datei/Modell" → Array[{"mesh", "xf"}]


## Ein Modell aufstellen (Koordinaten dieses Knotens). Sichtbar wird es erst mit commit().
## solid: Maße einer Kollisionsbox, die auf dem Ursprung des Modells steht.
func put(model: StringName, xf: Transform3D, solid := Vector3.ZERO, color := Color.WHITE) -> void:
	var key := _tile(xf.origin)
	if not _batches.has(key):
		_batches[key] = {}
	var tile: Dictionary = _batches[key]
	if not tile.has(model):
		tile[model] = []
	tile[model].append({"xf": xf, "color": Palette.natural(color) if color != Color.WHITE else color, "mark": BreakMark.piece(file, model, xf)})
	if solid != Vector3.ZERO:
		block(xf * Transform3D(Basis(), Vector3.UP * solid.y * 0.5), solid)


## Unsichtbare Kollisionsbox um xf, z. B. für Teile, die eine Box auf dem Boden nicht trifft.
func block(xf: Transform3D, size: Vector3) -> void:
	var key := _tile(xf.origin)
	if not _solids.has(key):
		var body := StaticBody3D.new()
		add_child(body)
		_solids[key] = body
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size * xf.basis.get_scale()
	col.shape = shape
	col.transform = Transform3D(xf.basis.orthonormalized(), xf.origin)
	_solids[key].add_child(col)


## Ein einzelnes Exemplar als eigener Knoten, für Dinge, die sich bewegen oder leuchten.
func single(model: StringName, xf: Transform3D) -> MeshInstance3D:
	var mi := ModelShelf.take(file, model)
	mi.transform = xf
	mi.visibility_range_end = sight
	add_child(mi)
	return mi


## Alles mit put() Gesammelte zeichnen.
func commit() -> void:
	for key: Vector2i in _batches:
		var center := Vector3((key.x + 0.5) * TILE, 0.0, (key.y + 0.5) * TILE)
		for model: StringName in _batches[key]:
			for part: Dictionary in _model_parts(file, model):
				_draw_batch(part, _batches[key][model], center)
	_batches.clear()


func _draw_batch(part: Dictionary, list: Array, center: Vector3) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = MeshSource.drawable(part.mesh)
	mm.instance_count = list.size()
	for i in list.size():
		var xf: Transform3D = list[i].xf * part.xf
		xf.origin -= center
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, list[i].color)
		BreakMark.instance(list[i].get("mark"), mm, i, xf, Transform3D(Basis(), center), null, part.get("shadow", false))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.position = center
	if sight > 0.0:
		# Die Sichtweite zählt ab der Mitte der Kachel
		mmi.visibility_range_end = sight + TILE * 0.7
		mmi.visibility_range_end_margin = FADE
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Netze eines Modells samt Unterteilen, mit den Farben der Palette am Netz selbst. „mesh“ ist eine Vorlage
## (MeshSource); zum Zeichnen MeshSource.drawable() nehmen.
static func _model_parts(from: String, model: StringName) -> Array:
	var key := "%s/%s" % [from, model]
	if _parts.has(key):
		return _parts[key]
	var out := []
	var root := ModelShelf.take(from, model)
	if root == null:
		push_error("Deko fehlt: %s" % key)
		_parts[key] = out
		return out
	for mi in ModelLib.meshes(root):
		var mats: Array[Material] = []
		var names := PackedStringArray()     # Material je Fläche, für PlantWind
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var mat := src.resource_name.trim_prefix("swf_") if src else ""
			mats.append(Kit.material("tint") if mat == "tint" else ModelLib.material(mat))
			names.append(mat)
		var xf := Transform3D()
		var n: Node3D = mi
		while n != root:
			xf = n.transform * xf
			n = n.get_parent()
		out.append({"mesh": MeshSource.of(mi.mesh).painted(mats), "xf": xf, "names": names})
	root.free()
	_parts[key] = out
	return out


static func _tile(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / TILE), floori(at.z / TILE))
