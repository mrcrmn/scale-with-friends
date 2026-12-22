class_name CotPlan
extends RefCounted
## Wo die Feldbetten der Garage lehnen und wo man sie aufklappt, ohne Nodes. Koordinaten wie im Raum
## (Garage steht im Ursprung, das Tor bei +Z). Aufgeklappt stehen sie nur, solange jemand darin liegt.

const SIZE := Vector3(0.92, 0.5, 1.92)     ## Platzbedarf: Breite, Höhe, Länge
const TOP := 0.42                          ## Höhe der Liegefläche
const COLORS: Array[Color] = [Color("c9694f"), Color("4f8f86"), Color("d9a441")]

## Zusammengeklappt in der Ecke links neben dem Tor, an Torwand und linke Wand gelehnt: [Stelle, Drehung,
## Neigung zur Wand]. Die Trageseite schaut in den Raum.
const LEANS: Array[Array] = [
	[Vector3(-3.27, 0.009, 3.795), PI + 0.06, 0.10],
	[Vector3(-2.90, 0.010, 3.785), PI - 0.05, 0.11],
	[Vector3(-3.285, 0.009, 3.19), PI * 0.5 + 0.07, 0.10],
]
## Fläche zum Zugreifen um die drei Bündel
const CORNER := AABB(Vector3(-3.47, 0.0, 3.00), Vector3(0.78, 1.06, 0.97))

## Stellplätze in dieser Reihenfolge, das Kopfkissen zeigt zum Tor: Wer liegt, schaut zum Fenster. Die
## ersten drei lassen ringsum Platz zum Laufen; die anderen nur, wenn dort etwas im Weg steht.
const PLACES: Array[Vector3] = [
	Vector3(0.425, TOP, 0.0), Vector3(-0.58, TOP, 0.0), Vector3(1.43, TOP, 0.0),
	Vector3(0.425, TOP, 2.05), Vector3(-0.58, TOP, 2.05), Vector3(1.43, TOP, 2.05),
]
const ROOMY := 3                           ## so viele davon stehen niemandem im Weg


## Bündel i in der Ecke
static func leaning(i: int) -> Transform3D:
	var l := LEANS[i]
	return Transform3D(Basis(Vector3.UP, l[1]) * Basis(Vector3.RIGHT, -float(l[2])), l[0])


## Liegefläche auf diesem Stellplatz (−Z zeigt zum Kopfkissen, also zum Tor).
static func bed(i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), PLACES[i])


## Grundfläche eines aufgeklappten Betts
static func area(i: int) -> Rect2:
	return Rect2(PLACES[i].x - SIZE.x * 0.5, PLACES[i].z - SIZE.z * 0.5, SIZE.x, SIZE.z)
