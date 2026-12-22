class_name CarPaint
extends RefCounted
## Materialien der Verkehrsautos. Alle Autos teilen sich ein Material (car_paint.gdshader), der
## Lack steckt in Instanzwerten je Netz: Ein neues Auto kostet weder Material noch Textur.

## Plätze der Farben im Verkehrsmodell; dieselbe Liste steht in tools/blender/car_kit.py
const SLOTS: Array[StringName] = [&"paint", &"paint2", &"rim", &"accent", &"light", &"rear", &"blink", &"sign", &"trim", &"dark",
	&"ink", &"tire", &"steel", &"chrome", &"frame", &"engine", &"lining", &"seat", &"bench", &"wood", &"led", &"plate", &"card",
	&"tape", &"glass", &"car_orange", &"damper", &"cream", &"car_beacon", &"grass", &"car_cloth", &"white"]
const GLASS := 24
## Zonen 1–4: diese Bleche tragen manchmal eine fremde Farbe (Namen wie PANEL_ZONES in tools/blender/car_kit.py)
const PANELS: Array[Array] = [[&"DoorL"], [&"DoorR"], [&"Hood", &"Flap"], [&"Tailgate", &"Trunk", &"BedGate"]]

static var _base: ShaderMaterial
static var _by_slot := {}


## Gemeinsames Material des zusammengefassten Netzes.
static func material() -> ShaderMaterial:
	if _base == null:
		var colors := PackedColorArray()
		for i in SLOTS.size():
			# Scheiben sind in der Ferne dunkel und dicht
			colors.append(Color("7f95ab") if i == GLASS else ModelLib.material(SLOTS[i]).albedo_color)
		_base = ShaderMaterial.new()
		_base.shader = load("res://vehicles/cars/car_paint.gdshader")
		_base.set_shader_parameter("slots", colors)
	return _base


## Material eines einzelnen Bauteils (CarModel): immer derselbe Farbplatz.
static func slot_material(slot: StringName) -> Material:
	var i := SLOTS.find(slot)
	if i < 0 or slot == &"glass":
		return ModelLib.material(slot)
	if not _by_slot.has(slot):
		var m := material().duplicate() as ShaderMaterial
		m.set_shader_parameter("slot_fixed", i)
		_by_slot[slot] = m
	return _by_slot[slot]


## Lack auf ein Netz legen.
static func apply(mi: GeometryInstance3D, car: CarData, look: CarLook) -> void:
	mi.set_instance_shader_parameter(&"color_a", look.main)
	mi.set_instance_shader_parameter(&"color_b", look.second)
	mi.set_instance_shader_parameter(&"color_c", look.accent)
	mi.set_instance_shader_parameter(&"rim_color", look.rim_color)
	mi.set_instance_shader_parameter(&"zones", car.zones)
	mi.set_instance_shader_parameter(&"style", Vector4(look.pattern, look.gloss, look.extras, car.length() * 0.5))
	mi.set_instance_shader_parameter(&"wear", Vector4(look.dirt, look.dent, look.odd_panel, look.scatter))
	mi.set_instance_shader_parameter(&"odd_color", look.odd_color)


## Zone eines einzelnen Bauteils (0 = keine besondere).
static func panel_zone(part_name: StringName) -> int:
	for i in PANELS.size():
		if part_name in PANELS[i]:
			return i + 1
	return 0


static func set_lamps(mi: GeometryInstance3D, lamps: Vector4) -> void:
	mi.set_instance_shader_parameter(&"lamps", lamps)
