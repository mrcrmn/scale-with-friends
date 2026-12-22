class_name CarModel
extends Node3D
## Ein Fahrzeug des Verkehrs als Baukasten wie VanModel: jedes Bauteil einzeln, Türen und Klappen
## am Gelenk drehbar, Explosionsansicht. Im Straßenverkehr fährt das zusammengefasste Modell
## (TrafficVisual); dieses hier ist für den Stand vor der Garage und für spätere Spielerautos.

var data: CarData
var parts := {}                 ## Name → MeshInstance3D
var _rest := {}                 ## Name → Ruhelage (im Elternteil)
var _turn := {}                 ## Name → Drehung am Gelenk
var _vec := {}                  ## Name → Verschiebung bei voller Explosionsansicht
var _layer := {}
var _hinge := {}                ## Name → Plane(Achse, Winkel) für Türen und Klappen

## Stand der Explosionsansicht: 0 zusammengebaut, 1 ganz auseinander
var explosion := 0.0:
	set(value):
		explosion = value
		for part_name: StringName in parts:
			_place(part_name)
		_text.visible = value < 0.01       # Schriftzüge gehören zu keinem Bauteil

var _text: CarText


func _init(car: CarData, look: CarLook) -> void:
	data = car
	name = String(car.id).capitalize()
	var root := (load(ModelLib.DIR + car.file()) as PackedScene).instantiate() as Node3D
	for mi in ModelLib.meshes(root):
		var part_name := StringName(mi.name)
		var extras: Dictionary = mi.get_meta("extras", {})
		var v: Array = extras.get("explode", [0.0, 0.0, 0.0])
		parts[part_name] = mi
		_rest[part_name] = mi.transform
		_turn[part_name] = Basis()
		_vec[part_name] = Vector3(v[0], v[1], v[2])
		_layer[part_name] = int(extras.get("layer", VanModel.Layer.BODY))
		if extras.has("open"):
			var o: Array = extras.open
			_hinge[part_name] = Plane(Vector3(o[0], o[1], o[2]), o[3])
		var at := mi.position if mi.get_parent() == root else mi.position + (mi.get_parent() as Node3D).position
		for i in mi.mesh.get_surface_count():
			var slot := StringName(mi.mesh.surface_get_material(i).resource_name.trim_prefix("swf_"))
			mi.set_surface_override_material(i, CarPaint.slot_material(slot))
		mi.set_instance_shader_parameter(&"part", Vector4(at.x, at.y, at.z, CarPaint.panel_zone(part_name)))
		CarPaint.apply(mi, car, look)
	for part_name: StringName in parts:
		var mi: MeshInstance3D = parts[part_name]
		if not mi.get_parent() is MeshInstance3D:   # Scheiben bleiben an ihrer Tür
			mi.owner = null
			mi.reparent(self, false)
	root.free()
	for part_name: StringName in car.extras:
		(parts[part_name] as Node3D).visible = look.wears(car, part_name)
	_text = CarText.new(car, look)
	add_child(_text)


func part(part_name: StringName) -> MeshInstance3D:
	return parts.get(part_name)


func layer_of(part_name: StringName) -> int:
	return _layer.get(part_name, VanModel.Layer.BODY)


func explode_vector(part_name: StringName) -> Vector3:
	return _vec.get(part_name, Vector3.ZERO)


## Türen, Hauben und Klappen dieses Autos.
func hinged() -> Array:
	return _hinge.keys()


## Tür oder Klappe auf Stand t bringen (0 zu, 1 offen).
func open_part(part_name: StringName, t: float) -> void:
	if _hinge.has(part_name):
		var h: Plane = _hinge[part_name]
		_turn[part_name] = Basis(h.normal, h.d * t)
		_place(part_name)


func _place(part_name: StringName) -> void:
	var xf: Transform3D = (_rest[part_name] as Transform3D) * Transform3D(_turn[part_name], Vector3.ZERO)
	xf.origin += ExplodedView.offset(_vec[part_name], _layer[part_name], VanModel.Layer.size(), explosion)
	(parts[part_name] as MeshInstance3D).transform = xf
