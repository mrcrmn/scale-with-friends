class_name Surfaces
extends RefCounted
## Alle Bodenbeläge aus data/surfaces/. Die Reihenfolge in IDS ist die Nummer, unter der der Shader
## einen Belag kennt: neue Beläge hinten anhängen.

const DIR := "res://data/surfaces/%s.tres"
const IDS: Array[StringName] = [&"asphalt_new", &"asphalt_old", &"asphalt_patched", &"concrete", &"slabs", &"curb",
	&"pavers", &"brick", &"cobble", &"flagstone", &"gravel", &"earth", &"grass", &"sand"]

static var _all: Array[GroundSurface] = []


static func all() -> Array[GroundSurface]:
	if _all.is_empty():
		for id in IDS:
			_all.append(load(DIR % id))
	return _all


static func index(id: StringName) -> int:
	return IDS.find(id)


static func by_id(id: StringName) -> GroundSurface:
	return all()[index(id)]


## Gibt alle Beläge als Tabellen an einen Shader (Aufbau siehe ground.gdshaderinc).
static func upload(mat: ShaderMaterial) -> void:
	var tables := {"s_color": [], "s_accent": [], "s_aged": [], "s_joint": [], "s_cell": [], "s_wear": []}
	for s in all():
		tables.s_color.append(_tone(s.color, s.roughness))
		tables.s_accent.append(_tone(s.accent, s.relief))
		tables.s_aged.append(_tone(s.aged, s.cracks))
		tables.s_joint.append(_tone(s.joint, s.moss))
		tables.s_cell.append(Vector4(s.cell.x, s.cell.y, s.stagger, s.joint_width))
		tables.s_wear.append(Vector4(s.fray, float(s.pattern), 0.0, 0.0))
	for key: String in tables:
		mat.set_shader_parameter(key, tables[key])


## Farbe für den Shader (linear), im vierten Wert ein Maß.
static func _tone(c: Color, w: float) -> Vector4:
	var n := Palette.natural(c).srgb_to_linear()
	return Vector4(n.r, n.g, n.b, w)
