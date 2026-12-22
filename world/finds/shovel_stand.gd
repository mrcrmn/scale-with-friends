class_name ShovelStand
extends Node3D
## Schaufelständer neben der Einfahrt: E nimmt eine Schaufel, mit der Schaufel in der Hand stellt man sie
## zurück. Das Schild darüber erzählt, wozu man sie braucht. Vorderseite zeigt nach −Z.

## Rechts neben der Einfahrt, auf dem Weg vom Tor zum Van (Garage steht am Ursprung, Tor nach +Z)
const PLACE := Vector2(Garage.INNER.x * 0.5 + 1.75, Garage.INNER.z * 0.5 + 2.5)
const TURN := 2.45

var world: Node
var _model: Node3D
var _shovels: Array[Node3D] = []


func _init(w: Node) -> void:
	world = w
	name = "Schaufelstaender"


func _ready() -> void:
	_model = ModelShelf.take(FindSpot.FILE, &"schaufelstand")
	add_child(_model)
	FindSpot.print_on(_model, "head", tr("COMMUNITY SHOVELS"), Color("b03a2e"))
	FindSpot.print_on(_model, "line", tr("Bring one back. Eventually."), Palette.INK)
	var places: Array = (_model.get_meta("extras", {}) as Dictionary).get("shovels", [])
	for i in places.size():
		var s := ModelShelf.take(FindSpot.FILE, &"schaufel")
		add_child(s)
		var p: Array = places[i]
		s.transform = Transform3D(Basis.from_euler(Vector3(-0.055, PI + 0.12 * sin(i * 2.3), 0.03 * cos(i * 1.7))), Vector3(p[0], p[1], p[2]))
		_shovels.append(s)
	var body := FindSpot._body()
	FindSpot._box(body, Vector3(1.6, 1.5, 0.45), Transform3D(Basis(), Vector3(0, 0.75, -0.05)))
	FindSpot._box(body, Vector3(0.46, 0.34, 0.46), Transform3D(Basis(), Vector3(0.98, 0.17, -0.10)))
	add_child(body)


## Zettel mit dem ersten Hinweis; kommt erst, wenn die Stellen bekannt sind.
func set_note(text: String) -> void:
	var old := _model.get_node_or_null("Zettel")
	if old:
		old.free()
	var l := FindSpot.print_on(_model, "note", FindSpot.wrapped(text), Palette.INK)
	if l:
		l.name = "Zettel"


func show_count(n: int) -> void:
	for i in _shovels.size():
		_shovels[i].visible = i < n


func interaction_prompt(blob: Node) -> String:
	if blob.get("carried"):
		return ""
	var inv: Inventory = blob.inventory
	if inv.best_tool(&"shovel", true) and world.finds.log.shovels < FindLog.SHOVELS:
		return tr("E: Put the shovel back")
	if world.finds.log.shovels <= 0:
		return tr("All out. Someone is digging.")
	if inv.has_tool(&"shovel"):
		return tr("One shovel per blob, please.")
	return tr("E: Take a shovel") if inv.can_add(ItemDB.get_item(&"schaufel")) else tr("Hotbar full")


func interact(blob: Node) -> void:
	if not (blob is Blob) or not (blob as Blob).local:
		return
	var b := blob as Blob
	if b.inventory.best_tool(&"shovel", true):
		world.finds.put_back(b)
	elif world.finds.log.shovels > 0 and not b.inventory.has_tool(&"shovel") and b.inventory.can_add(ItemDB.get_item(&"schaufel")):
		world.finds.request_shovel()
