class_name StoreTill
extends Area3D
## Kasse: E bezahlt alles, was die Gruppe in diesem Laden genommen hat, egal wer es trägt und wo es liegt.

const HIGH := 1.02
const SKIN := 0.05

var store: Store


func _init(s: Store, at: Transform3D, size: Vector2) -> void:
	store = s
	name = "Kasse"
	transform = at
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x + SKIN, HIGH, size.y + SKIN * 2.0)
	col.shape = shape
	col.position.y = HIGH * 0.5
	add_child(col)


func bill() -> Dictionary:
	return Game.sim.shelves.bill(store.id) if Game.sim else {"count": 0, "total": 0.0, "lines": []}


func interaction_prompt(_blob: Node) -> String:
	var b := bill()
	if int(b.count) == 0:
		return tr("Register: take something from the shelf first")
	return tr("E: Pay %s (%d items)") % [Fmt.money(b.total), b.count] if int(b.count) > 1 else tr("E: Pay %s") % Fmt.money(b.total)


func interact(_blob: Node) -> void:
	if int(bill().count) > 0:
		store.sync().pay(store.id)
