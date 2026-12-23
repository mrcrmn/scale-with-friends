class_name MirrorRoom
extends RefCounted
## Der Raum vor einem Spiegel (ohne Nodes): Steckt der Spiegel in vier Wänden, reicht seine Kamera nur bis
## zur gegenüberliegenden, solange kein Tor und kein Fenster im Spiegelbild liegt. Ohne diese Grenze
## zeichnet sie Nachbarhaus und halbe Stadt hinter der Wand mit.

const BEHIND := 0.35             ## so weit hinter der letzten Wand ist Schluss (m)
const EDGE := 0.04               ## Öffnungen zählen schon, wenn sie knapp neben dem Glas liegen (m)

var box: AABB                    ## lichte Maße in der Welt
var _holes: Array[AABB] = []
var _shut: Array[Callable] = []


func _init(inner: AABB) -> void:
	box = inner


## Tor, Tür oder Fenster in der Wand. shut: gibt true zurück, solange man nicht hindurchsieht.
func hole(at: AABB, shut := Callable()) -> MirrorRoom:
	_holes.append(at)
	_shut.append(shut)
	return self


## Sichtweite ab dem Glas; far, sobald eine Öffnung zu sehen ist.
func sight(plane: Transform3D, size: Vector2, eye: Vector3, far: float) -> float:
	for i in _holes.size():
		if (not _shut[i].is_valid() or not _shut[i].call()) and MirrorRoom.shows(plane, size, eye, _holes[i]):
			return far
	return minf(MirrorRoom.deep(plane, box) + BEHIND, far)


## Kommt von draußen gerade kein Licht herein, weil alle Öffnungen zu sind?
func closed() -> bool:
	return _shut.all(func(shut: Callable) -> bool: return shut.is_valid() and shut.call())


## Abstand der hintersten Ecke eines Quaders von der Ebene des Glases.
static func deep(plane: Transform3D, of: AABB) -> float:
	var out := 0.0
	for i in 8:
		out = maxf(out, MirrorView.depth(plane, of.get_endpoint(i)))
	return out


## Kann dieser Quader im Spiegel zu sehen sein? Rechnet großzügig mit dem Rechteck um seine Ecken.
static func shows(plane: Transform3D, size: Vector2, eye: Vector3, of: AABB) -> bool:
	var into := plane.affine_inverse()
	var e := into * eye
	var d := maxf(e.z, MirrorView.NEAR)
	var low := Vector2.INF
	var high := -Vector2.INF
	var front := false
	for i in 8:
		var p := into * of.get_endpoint(i)
		front = front or p.z > 0.0
		# Weg vom Auge über das Glas zur Ecke: trifft es im Verhältnis der beiden Abstände
		var k := d / (d + maxf(p.z, 0.0))
		var on := Vector2(lerpf(e.x, p.x, k), lerpf(e.y, p.y, k))
		low = low.min(on)
		high = high.max(on)
	return front and Rect2(low, high - low).intersects(Rect2(size * -0.5, size).grow(EDGE))
