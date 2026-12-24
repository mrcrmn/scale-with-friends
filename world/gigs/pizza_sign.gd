class_name PizzaSign
extends Node3D
## Leuchtendes Dachschild auf dem Van, solange eine Tour läuft. Reißt niemand ab: Es ist nur mit Magneten fest.

const AT := Vector3(0.0, 2.10, 0.05)     ## auf dem Dach, im Raum des Vans
const POP := 0.35

var _van: Van
var _grown := 0.0


func _init(van: Van) -> void:
	_van = van
	name = "Pizzaschild"
	position = AT
	visible = false
	var topper := ModelShelf.take(PizzaStack.FILE, &"pizza_topper")
	Store.shadeless(topper.find_child("pizza_glow", true, false))
	add_child(topper)
	for side in 2:
		var l := PizzaStack.text("SLICE AS A SERVICE", 72, Color("a8392b"))
		l.position = Vector3(0, 0.150, 0.1085 * (1.0 - 2.0 * side))
		l.rotation.y = PI * side
		l.visibility_range_end = 60.0
		add_child(l)


func _process(delta: float) -> void:
	var on := PizzaStack.run() != null and not _van.exploded
	_grown = move_toward(_grown, 1.0 if on else 0.0, delta / POP)
	visible = _grown > 0.0
	if visible:
		scale = Vector3.ONE * maxf(ease(_grown, 0.4), 0.01)
