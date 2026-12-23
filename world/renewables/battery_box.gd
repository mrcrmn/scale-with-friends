class_name BatteryBox
extends StaticBody3D
## Ein Batterie-Container auf seinem Stellplatz: Kollision und was man beim Hinschauen erfährt.

var index := 0
var place: StringName            ## Ort aus Renewables.BATTERIES
var _shape: CollisionShape3D


func _init(i: int, where := Renewables.BATTERY) -> void:
	index = i
	place = where
	name = "Container%d" % (i + 1)
	collision_layer = SolidBuilder.LAYER
	collision_mask = 0
	_shape = CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(6.1, 2.9, 2.5)
	_shape.shape = s
	_shape.position.y = 1.45
	add_child(_shape)


## Nummer auf der Tür
func number() -> int:
	return Renewables.first_battery(place) + index


func set_there(on: bool) -> void:
	if visible != on or _shape.disabled == on:
		visible = on
		_shape.set_deferred("disabled", not on)


func interaction_prompt(_blob: Node) -> String:
	var b := BatteryYard.source(place)
	if b == null or index >= b.units:
		return ""
	var line := tr("Battery %d · %s full") % [number(), Fmt.percent(b.level())]
	var kw := absf(b.output_kw) / b.units
	if kw < 0.5:
		return line + " · " + tr("waiting for the evening")
	return line + " · " + (tr("charging with %s") if b.output_kw < 0.0 else tr("supplying %s")) % Fmt.kw(kw)
