class_name BarCounter
extends Area3D
## Tresen im Casino und in der Bar: E kauft das gewählte Getränk, X blättert in der Karte. Jeder wählt
## für sich, die Rechnung geht an die Firma (BarTab). Die Fläche liegt knapp um Tresen und Barkeeper und
## hält niemanden auf; was auf der Platte steht, bleibt darüber frei und lässt sich weiter nehmen.

const MIDDLE := Vector3(-3.62, 0.55, 3.97)   ## Tresen in den Koordinaten des Casinos
const SKIN := 0.03
const GROUP := &"bar_counters"

var world: Node
var choice := 0
var middle := MIDDLE                          ## Mitte der Theke: hier misst der Host den Abstand, hier klirrt es


## boxes: Theke und Platz des Barkeepers in den Koordinaten des Gebäudes, leer = Casino.
func _init(w: Node, boxes: Array[AABB] = []) -> void:
	world = w
	name = "BarCounter"
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	add_to_group(GROUP)
	if not boxes.is_empty():
		middle = boxes[0].get_center()
		for b in boxes:
			_box(b.get_center(), b.size)
		return
	_box(MIDDLE, Vector3(0.68, 1.06, 4.26))
	_box(Vector3(-4.56, 1.3, 4.30), Vector3(1.18, 1.7, 3.56))   # Barkeeper


## Tresen, an dem ein Gast an dieser Stelle bedient wird: der nächste in Reichweite, sonst null.
static func serving(counters: Array[Node], guest: Vector3, reach: float) -> BarCounter:
	var best: BarCounter = null
	for n in counters:
		var c := n as BarCounter
		var d := c.to_global(c.middle).distance_to(guest) if c else INF
		if d <= reach:
			best = c
			reach = d
	return best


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
