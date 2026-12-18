class_name PowerStrips
extends RefCounted
## Steckdosenleisten der Garage: welche Leiste (und damit welcher Stromkreis)
## ist einem abgestellten Gerät am nächsten? Ohne Szene testbar.

## Wie weit ein Gerät von der Leiste stehen darf, damit das Kabel reicht (m)
const REACH := 1.6


## strips: Array von {"pos": Vector3, "circuit": int}. Höhe zählt nicht.
## Gibt den Stromkreis der nächsten Leiste in Reichweite zurück, sonst -1.
static func nearest_circuit(pos: Vector3, strips: Array, reach := REACH) -> int:
	var best := -1
	var best_d := reach
	for s: Dictionary in strips:
		var p: Vector3 = s.pos
		var d := Vector2(pos.x - p.x, pos.z - p.z).length()
		if d <= best_d:
			best_d = d
			best = int(s.circuit)
	return best


## Wie nearest_circuit, gibt aber die ganze Leiste zurück ({} ohne Treffer).
## So kommt auch der Standort ("site") mit, wenn es Leisten in Garage und Halle gibt.
static func nearest(pos: Vector3, strips: Array, reach := REACH) -> Dictionary:
	var best := {}
	var best_d := reach
	for s: Dictionary in strips:
		var p: Vector3 = s.pos
		var d := Vector2(pos.x - p.x, pos.z - p.z).length()
		if d <= best_d:
			best_d = d
			best = s
	return best


## Ein Gerät gilt als aufgestellt, wenn es ruht, aufrecht steht und nicht getragen wird.
static func is_set_up(up: Vector3, speed: float, carried: bool) -> bool:
	return not carried and speed < 0.4 and up.dot(Vector3.UP) > 0.8
