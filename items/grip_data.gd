class_name GripData
extends Resource
## So hält ein Blob einen Gegenstand in der rechten Hand: Griffart, Stelle am Gegenstand und Drehung.
## Die Finger schließt danach GripSolver bis an die Oberfläche. Gesucht wird der Griff in dieser
## Reihenfolge: „grip“ am Gegenstand, data/grips/<id>.tres, data/grips/<Art>.tres (tool_kind oder
## hardware_kind, so erben bessere Stufen den Griff), sonst passend zu Form und Größe.
##
## Handmaß: Finger nach −z, Handfläche nach −y, Daumen nach −x.

enum Style {
	FIST,     ## Faust um Stiel, Griff oder Flasche
	PISTOL,   ## Pistolengriff: Zeigefinger am Abzug
	EDGE,     ## flache Karte am Rand: Finger dahinter, Daumen davor
	PINCH,    ## Fingerspitzen gegen Daumen (Band, Kleinteil)
}

const DIR := "res://data/grips/"

@export var style := Style.FIST
## Stelle am Gegenstand (m, wie im Modell), die in der Hand liegt
@export var at := Vector3.ZERO
## Richtung am Gegenstand, die zur Daumenseite zeigt (bei einem Stiel: sein oberes Ende)
@export var thumb := Vector3.UP
## Seite des Gegenstands, die am Handteller anliegt
@export var palm := Vector3.RIGHT
## Größe im Verhältnis zur Hand, 1 = echtes Maß
@export_range(0.3, 2.0) var scale := 1.0
## Abstand zum Handteller (m), wenn der Gegenstand nur vorn in den Fingern liegen soll
@export var gap := 0.0
## So weit gebeugt (Grad, je Finger ab dem Zeigefinger) fangen sie an sich zu schließen, z. B. um
## hinter einen Handschutz zu greifen
@export var curl := Vector3.ZERO
## Zusätzliche Drehung der Hand vor dem Körper (Grad): x kippt nach vorn (negativ), y dreht nach
## links, z rollt
@export var wrist := Vector3.ZERO

static var _found := {}


## Griff eines Gegenstands (gemerkt je id).
static func of(data: ItemData) -> GripData:
	if not _found.has(data.id):
		var own := entry(data)
		_found[data.id] = own if own else for_shape(data.size)
	return _found[data.id]


## Eingetragener Griff oder null, wenn der Gegenstand nur den Standard nach Form bekäme.
static func entry(data: ItemData) -> GripData:
	if data.grip:
		return data.grip
	for file: StringName in [data.id, data.kind()]:
		var path := "%s%s.tres" % [DIR, file]
		if file != &"" and ResourceLoader.exists(path):
			return load(path)
	return null


## Drehung der Hand vor dem Körper.
func turned() -> Basis:
	return Basis.from_euler(wrist * (PI / 180.0))


## Ohne Eintrag: Stiele in die Faust, Flaches an den Rand, Kleines zwischen die Fingerspitzen.
static func for_shape(size: Vector3) -> GripData:
	var g := GripData.new()
	var axes: Array = [0, 1, 2]
	axes.sort_custom(func(a: int, b: int) -> bool: return size[a] < size[b])
	var unit := func(i: int) -> Vector3: return [Vector3.RIGHT, Vector3.UP, Vector3.BACK][i]
	var thin: Vector3 = unit.call(axes[0])
	var middle: Vector3 = unit.call(axes[1])
	var long: Vector3 = unit.call(axes[2])
	var depth := size[axes[0]]
	var width := size[axes[1]]
	if width < 0.05:
		g.style = Style.PINCH if size[axes[2]] < 0.07 else Style.FIST
		g.thumb = Vector3.FORWARD if long == Vector3.BACK else long
		g.palm = middle
	elif depth < 0.06:
		g.style = Style.EDGE
		g.thumb = long
		g.palm = middle
		g.at = middle * width * 0.5
		g.gap = 0.02
	else:
		g.thumb = Vector3.UP if thin != Vector3.UP else long
		g.palm = thin if thin != Vector3.UP else middle
	# Was für die Faust zu dick ist, wird in der Hand etwas kleiner gezeigt
	if g.style == Style.FIST:
		g.scale = clampf(0.07 / absf(size.dot(g.palm)), 0.45, 1.0)
	return g
