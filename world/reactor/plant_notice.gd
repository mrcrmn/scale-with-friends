class_name PlantNotice
extends StaticBody3D
## Aushang am Tor des Kraftwerks: Holzpfosten mit Tafel, auf der steht, was gerade gilt. E öffnet die
## Karte zum Kaufen, Restaurieren und Abschalten.

const SIZE := Vector2(1.5, 1.0)

var sync: Node
var _head: Label3D
var _sub: Label3D
var _shown := &"?"


func _init(owner_sync: Node) -> void:
	sync = owner_sync
	name = "Aushang"
	collision_layer = 1
	collision_mask = 0
	var wood := Color("6b4a33")
	for x: float in [-0.55, 0.55]:
		add_child(Shapes.at(Shapes.box(Vector3(0.09, 1.9, 0.09), wood, 0.02), Vector3(x, 0.95, -0.06), Vector3(0, 0, 0.03 * signf(x))))
	add_child(Shapes.at(Shapes.box(Vector3(SIZE.x + 0.1, SIZE.y + 0.1, 0.05), wood, 0.03), Vector3(0, 1.45, 0), Vector3(0, 0, -0.025)))
	add_child(Shapes.at(Shapes.box(Vector3(SIZE.x, SIZE.y, 0.03), Color("e6d9b8"), 0.02), Vector3(0, 1.45, 0.025), Vector3(0, 0, -0.025)))
	# Krumm angeklebter Zettel und zwei Nägel, damit es nicht wie frisch gedruckt aussieht
	for x: float in [-0.68, 0.68]:
		add_child(Shapes.at(Shapes.sphere(0.018, Color("8a8f98")), Vector3(x, 1.88 - x * 0.025, 0.045)))
	_head = _text(Vector3(0, 1.72, 0.05), 50, 1.4, &"title")
	_sub = _text(Vector3(0, 1.54, 0.05), 27, 1.24, &"bold")
	_sub.vertical_alignment = VERTICAL_ALIGNMENT_TOP          # wächst nach unten, nie in die Überschrift
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(SIZE.x + 0.1, 1.95, 0.16)
	col.shape = shape
	col.position = Vector3(0, 0.98, 0)
	add_child(col)


func _text(at: Vector3, size: int, width: float, font: StringName) -> Label3D:
	var l := Shapes.label("", size, Color("3a2f2a"))
	l.position = at
	l.rotation.z = -0.025
	l.font = UiKit.font(font)
	l.outline_size = 0
	l.double_sided = false
	l.width = width / l.pixel_size
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)
	return l


## Zustand des Werks oder PlantView.SALE / LOCKED
func show_state(state: StringName) -> void:
	if state == _shown:
		return
	_shown = state
	match state:
		PlantView.LOCKED:
			_write("KEEP OUT", "Property of the town. Nothing to see here since 1987.")
		PlantView.SALE:
			_write("FOR SALE", "One nuclear plant, hardly used. Ask within.")
		PlantSource.RUIN:
			_write("SOLD", "Restoration pending. Mind the moss.")
		PlantSource.BUILDING:
			_write("UNDER REPAIR", "Hard hats on. The sandwich is evidence.")
		_:
			_write("VALLEY ATOMIC", "Visitors: please don't press anything.")


func _write(head: String, sub: String) -> void:
	_head.text = tr(head)
	_sub.text = tr(sub)


func interaction_prompt(_blob: Node) -> String:
	return tr("E: Read the notice")


func interact(blob: Node) -> void:
	sync.open_card(blob)
