class_name BarCounter
extends Area3D
## Tresen im Casino: E kauft das gewählte Getränk, X blättert in der Karte. Jeder wählt für sich, die
## Rechnung geht an die Firma (BarTab). Die Fläche liegt knapp um Tresen und Barkeeper und hält niemanden
## auf; was auf der Platte steht, bleibt darüber frei und lässt sich weiter nehmen.

const MIDDLE := Vector3(-3.62, 0.55, 3.97)   ## Tresen in den Koordinaten des Casinos
const SKIN := 0.03

var world: Node
var choice := 0


func _init(w: Node) -> void:
	world = w
	name = "BarCounter"
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	_box(MIDDLE, Vector3(0.68, 1.06, 4.26))
	_box(Vector3(-4.56, 1.3, 4.30), Vector3(1.18, 1.7, 3.56))   # Barkeeper


func _box(at: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size + Vector3(SKIN, 0.0, SKIN) * 2.0
	col.shape = shape
	col.position = at
	add_child(col)


func drink() -> DrinkData:
	return BarTab.drink(BarTab.MENU[choice])


func interaction_prompt(blob: Node) -> String:
	if blob.get("carried") != null or blob.get("plug") != null:
		return tr("Hands full")
	var d := drink()
	return tr("E: %s for %s · X: Next drink") % [tr(d.display_name), Fmt.money(d.price)]


## X: nächstes Getränk auf der Karte.
func inspect(_blob: Node) -> void:
	choice = (choice + 1) % BarTab.MENU.size()
	Sfx.play("ui_toggle", null, -6.0, 0.9 + choice * 0.1)


func interact(blob: Node) -> void:
	if blob.get("carried") != null or blob.get("plug") != null:
		return
	if not (blob as Blob).inventory.can_add(drink()):
		Sfx.play("ui_deny", null, -4.0)
		world.hud.toast(tr("No free slot for another glass"), Palette.ZONE)
		return
	world.fun.order_drink(BarTab.MENU[choice])
