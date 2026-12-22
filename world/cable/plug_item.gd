class_name PlugItem
extends RefCounted
## Der Stecker eines Rack-Kabels, solange ihn jemand in der Hand hält. Er ist kein Gegenstand
## im Inventar, sieht in der Hand aber aus wie einer: Griff und Finger kommen aus derselben
## Rechnung wie bei allen anderen.

const FILE := PowerStripVisual.MODELS
const ID := &"Plug"
const SIZE := Vector3(0.036, 0.025, 0.058)

static var _item: ItemInstance


static func item() -> ItemInstance:
	if _item == null:
		var grip := GripData.new()
		grip.style = GripData.Style.FIST
		# Kontakte zeigen nach vorn, das Kabel läuft unten aus der Faust
		grip.at = Vector3(0, 0.012, 0.004)
		grip.thumb = Vector3.FORWARD
		grip.palm = Vector3.RIGHT
		var data := ItemData.new()
		data.id = ID
		data.display_name = "Power plug"
		data.size = SIZE
		data.weight_kg = 0.1
		data.grip = grip
		_item = ItemInstance.new(data)
	return _item
