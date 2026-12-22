class_name GroundLook
extends RefCounted
## Materialien des Bodens: Gelände (terrain.gdshader über Terrain3D), Beläge (paved.gdshader) und
## Markierungen (marks.gdshader). Alle drei bekommen dieselben Rauschbilder, dieselbe Farbkarte des
## Geländes und dieselbe Maske; nur so passen sie an den Rändern zusammen.

const TEXTURES := "res://assets/ground/%s.res"
const SOIL := Color("7a6b5b")
const PEBBLE := Color("b3aa9b")
const YARD := Color("b1ada5")       ## Beton der Höfe
const PLAZA := Color("cbc1b0")      ## Platten der Plätze

var paved := ShaderMaterial.new()
var marks := ShaderMaterial.new()
var _shared := {}


func _init() -> void:
	paved.shader = load("res://world/ground/paved.gdshader")
	marks.shader = load("res://world/ground/marks.gdshader")
	marks.render_priority = -10          # vor Glas und Wasser zeichnen, sonst lägen Linien davor
	Surfaces.upload(paved)
	marks.set_shader_parameter("paint_color", _linear(Palette.ROAD_LINE))
	marks.set_shader_parameter("yellow_color", _linear(Palette.LED_YELLOW))
	marks.set_shader_parameter("patch_color", _linear(Surfaces.by_id(&"asphalt_new").color) * 1.1)
	marks.set_shader_parameter("tar_color", _linear(Color("2c2c31")))
	var gravel := Surfaces.by_id(&"gravel")
	marks.set_shader_parameter("gravel_color", _linear(gravel.color))
	marks.set_shader_parameter("gravel_accent", _linear(gravel.accent))
	marks.set_shader_parameter("gravel_joint", _linear(gravel.joint))
	marks.set_shader_parameter("gravel_relief", gravel.relief)
	marks.set_shader_parameter("stone_color", _linear(Surfaces.by_id(&"asphalt_old").aged))
	for id: String in ["noise", "stone", "litter"]:
		_shared[id + "_tex"] = load(TEXTURES % ("stones" if id == "stone" else id))
	_shared.soil = _linear(SOIL)
	_shared.pebble = _linear(PEBBLE)
	_shared.yard = _linear(YARD)
	_shared.plaza = _linear(PLAZA)
	_apply()


## Verbindet Gelände und Beläge: Farbkarte aus Terrain3D, dazu die Maske.
func dress(terrain: Terrain3D, mask: Image) -> void:
	_shared.valley_color = ImageTexture.create_from_image(terrain.data.layered_to_image(Terrain3DRegion.TYPE_COLOR))
	_shared.valley_mask = ImageTexture.create_from_image(mask)
	_apply()
	var m := terrain.material
	m.shader_override = load("res://world/ground/terrain.gdshader")
	m.shader_override_enabled = true
	for key: String in _shared:
		m.set_shader_param(key, _shared[key])


func _apply() -> void:
	for key: String in _shared:
		paved.set_shader_parameter(key, _shared[key])
		marks.set_shader_parameter(key, _shared[key])


static func _linear(c: Color) -> Vector3:
	var n := Palette.natural(c).srgb_to_linear()
	return Vector3(n.r, n.g, n.b)
