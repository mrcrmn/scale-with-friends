class_name DoorTrack
extends RefCounted
## Bahn eines Sektionaltors: senkrecht hinter der Wand hoch, im Bogen unter die Decke, dann
## waagerecht nach innen. Weg s in Metern ab dem Boden. Die Schienen dazu baut
## tools/blender/build_door.py mit denselben Maßen.

const DEPTH := -0.1        ## Lage der Bahn hinter der Wandfläche
const RADIUS := 0.24       ## Bogen der Schiene
const BEND := 0.03         ## Bogen beginnt so weit über der Öffnung

var height := 2.3          ## lichte Höhe der Öffnung


func _init(opening_height := 2.3) -> void:
	height = opening_height


## Weg, um den das Tor hochfährt, bis die Öffnung ganz frei ist.
func travel() -> float:
	return height + BEND + 0.01


## Punkt der Bahn als (z, y) im System des Tors.
func point(s: float) -> Vector2:
	var straight := height + BEND
	if s <= straight:
		return Vector2(DEPTH, s)
	var arc := RADIUS * PI * 0.5
	if s < straight + arc:
		var a := (s - straight) / RADIUS
		return Vector2(DEPTH - RADIUS * (1.0 - cos(a)), straight + RADIUS * sin(a))
	return Vector2(DEPTH - RADIUS - (s - straight - arc), straight + RADIUS)


## Lage einer Sektion, deren Unterkante bei s steht; ihre Oberkante läuft auf derselben Bahn.
func pose(s: float, length: float) -> Transform3D:
	var a := point(s)
	var b := point(s + length)
	var up := Vector3(0.0, b.y - a.y, b.x - a.x).normalized()
	return Transform3D(Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)), Vector3(0.0, a.y, a.x))
