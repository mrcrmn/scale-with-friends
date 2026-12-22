class_name LineItem
extends RefCounted
## Stecker und Zapfpistole, solange sie jemand in der Hand hält. Wie PlugItem kein Gegenstand im
## Inventar, sieht in der Hand aber aus wie einer.

const PLUG := &"mega_plug"
const NOZZLE := &"fuel_nozzle"

static var _items := {}


## Exemplar nur zum Anzeigen; null, wenn die id etwas anderes ist.
static func find(id: StringName) -> ItemInstance:
	if id != PLUG and id != NOZZLE:
		return null
	if not _items.has(id):
		var data := ItemData.new()
		data.id = id
		data.display_name = "Power plug" if id == PLUG else "Fuel nozzle"
		data.size = Vector3(0.12, 0.13, 0.28) if id == PLUG else Vector3(0.05, 0.11, 0.37)
		data.weight_kg = 1.0
		data.grip = _grip(id)
		_items[id] = ItemInstance.new(data)
	return _items[id]


static func _grip(id: StringName) -> GripData:
	var g := GripData.new()
	g.style = GripData.Style.FIST
	g.thumb = Vector3.FORWARD
	g.palm = Vector3.RIGHT
	g.at = Vector3(0.0, 0.036, 0.03) if id == PLUG else Vector3(0.0, 0.036, 0.02)
	return g
