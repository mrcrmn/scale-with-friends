class_name BoatModel
extends Node3D
## Aussehen eines Boots aus assets/models/boats/: einzelne Bauteile mit Gelenken wie beim Van. Nah alle Teile,
## in der Ferne das eine Teil „Far“. „Lid“ ist ein unsichtbarer Deckel über dem Innenraum: Er wird vor dem
## Wasser gezeichnet, dadurch steht im Boot keins.
##
## Die Flotte teilt sich eine Datei (fleet.glb), prefix wählt daraus ein Boot („Tour“, „Skiff“ …).

const DIR := "boats/"
const FAR_FROM := 58.0           ## m: ab hier genügt die einfache Fassung
const GONE := 620.0
const SMALL := 34.0              ## m: Instrumente, Schrauben und Lampen sieht man nur aus der Nähe
const FINE: Array[String] = ["Needle", "Compass", "Lever", "Column", "Screen", "Crank"]

static var _files := {}          ## Datei → {Name → [Mesh, Lage, Name des Elternteils]}
static var _lid_mat: StandardMaterial3D

var parts := {}                  ## Name ohne prefix → MeshInstance3D
var _rest := {}


## more: weitere Teile, deren Name nicht mit prefix beginnt (Segel, Riemen).
func _init(file: String, prefix := "", more := PackedStringArray()) -> void:
	name = "Modell"
	var list := load_file(file)
	var short := {}                       ## Name in der Datei → Name hier
	for part: String in list:
		if part in more:
			short[part] = part
		elif part.begins_with(prefix):
			var rest := part.trim_prefix(prefix)
			if rest == "":
				short[part] = "Body"
			elif prefix == "" or rest[0] == rest[0].to_upper():      # „Sail“ soll nicht „Sailor“ mitnehmen
				short[part] = rest
	for part: String in short:
		var mi := MeshInstance3D.new()
		mi.name = short[part]
		mi.mesh = list[part][0]
		mi.transform = list[part][1]
		ModelLib.paint(mi)
		parts[StringName(mi.name)] = mi
	for part: String in short:
		var mi: MeshInstance3D = parts[StringName(short[part])]
		var up: String = list[part][2]
		(parts[StringName(short[up])] if short.has(up) else self).add_child(mi)
		_rest[StringName(mi.name)] = mi.transform
		_range(mi)


## Alle Teile einer Datei, einmal gelesen.
static func load_file(file: String) -> Dictionary:
	if _files.has(file):
		return _files[file]
	var out := {}
	var root := ModelLib.scene(DIR + file) if ResourceLoader.exists(ModelLib.DIR + DIR + file) else null
	if root:
		for mi in ModelLib.meshes(root):
			var up := mi.get_parent()
			out[_plain(mi.name)] = [mi.mesh, mi.transform, _plain(up.name) if up is MeshInstance3D else ""]
		root.free()
	_files[file] = out
	return out


## Blender hängt gleichnamigen Teilen verschiedener Boote eine Nummer an (Hull_001).
static func _plain(part: String) -> String:
	var cut := part.rfind("_")
	return part.left(cut) if cut > 0 and part.length() - cut == 4 and part.right(3).is_valid_int() else part


func _range(mi: MeshInstance3D) -> void:
	var id := str(mi.name)
	if id == "Lid":
		mi.material_override = lid_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = FAR_FROM + 4.0
		return
	if id == "Far":
		mi.visibility_range_begin = FAR_FROM
		mi.visibility_range_begin_margin = 3.0
		mi.visibility_range_end = GONE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	var fine := FINE.any(func(f: String) -> bool: return id.begins_with(f))
	mi.visibility_range_end = SMALL if fine else FAR_FROM
	mi.visibility_range_end_margin = 3.0
	if fine:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func lid_material() -> StandardMaterial3D:
	if _lid_mat == null:
		_lid_mat = StandardMaterial3D.new()
		_lid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lid_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_lid_mat.albedo_color = Color(0, 0, 0, 0)
		_lid_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		_lid_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_lid_mat.disable_receive_shadows = true
		_lid_mat.render_priority = -8
	return _lid_mat


func has(part: StringName) -> bool:
	return parts.has(part)


func part(part_name: StringName) -> MeshInstance3D:
	return parts.get(part_name)


func rest(part_name: StringName) -> Transform3D:
	return _rest.get(part_name, Transform3D())


## Teil um seinen Ursprung drehen, gerechnet ab der Ruhelage.
func turn(part_name: StringName, by: Basis) -> void:
	var mi: MeshInstance3D = parts.get(part_name)
	if mi:
		var r: Transform3D = _rest[part_name]
		mi.transform = Transform3D(r.basis * by, r.origin)


## Farbe je Instanz tauschen, z. B. {"boat_hull": Color("4d7ea8")}.
func repaint(colors: Dictionary) -> void:
	var mats := {}
	for key: String in colors:
		mats[key] = Palette.mat(colors[key])
	for mi: MeshInstance3D in parts.values():
		ModelLib.paint(mi, mats)


## Schrift auf dem Rumpf. at liegt knapp über der Fläche, normal zeigt aus ihr heraus.
func letter(text: String, at: Vector3, normal: Vector3, height: float, color := Palette.WHITE, on: StringName = &"", seen := 45.0) -> Label3D:
	var l := Shapes.label(text, 64, color)
	l.pixel_size = height / 64.0
	l.outline_size = 0
	l.double_sided = false
	l.shaded = true                          # gemalt: nachts leuchtet kein Name
	l.visibility_range_end = seen
	var up := Vector3.UP if absf(normal.y) < 0.8 else Vector3.FORWARD
	l.transform = Transform3D(Basis.looking_at(-normal, up), at + normal * 0.006)
	var host: Node3D = parts.get(on) if on != &"" else null
	if host:
		l.transform = _to_part(on).affine_inverse() * l.transform
	(host if host else self).add_child(l)
	return l


func _to_part(part_name: StringName) -> Transform3D:
	var xf := Transform3D()
	var n: Node = parts.get(part_name)
	while n is MeshInstance3D:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf
