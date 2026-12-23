class_name ParkingPlan
extends RefCounted
## Stellplätze am Rand der befestigten Höfe (ValleyLayout.PAVED), ohne Nodes und damit testbar: je Hof
## die längste freie Reihe, gemalte Linien, ein paar geparkte Autos und beschriftete Plätze. Tore, Zufahrten,
## Straßen, Bauplätze und alles, was schon steht, bleiben frei; auf einer neuen Karte rücken die Reihen mit.
##
## rows: {"at" (hintere linke Ecke), "side" (entlang der Reihe), "out" (zur Fahrgasse), "count"}
## cars: {"type", "seed", "xf", "data"}, notes: {"text", "xf"}

const BAY := Vector2(2.7, 5.2)            ## Breite, Tiefe
const AISLE := 5.0                        ## davor muss man rangieren können
const EDGE := 0.7                         ## Abstand zum Rand des Belags
const ROAD_GAP := 1.6
const LOT_GAP := 0.5
const LEVEL := 0.07                       ## so eben muss ein Platz sein
const STEP := 0.9                         ## in diesen Schritten rückt eine Reihe am Rand entlang
const FEWEST := 3
const MOST := 9
const FULL := 0.55                        ## so viele Plätze sind belegt
const LONGEST := 5.7                      ## Bus, Laster und Müllwagen parken woanders
const NOTES := ["CEO", "RESERVED\nFOR AGI", "INTERNS\n(SHARED)", "GPUs WILL\nBE TOWED", "INVESTORS\nONLY", "VISITORS\n(HUMAN)", "BRING YOUR\nOWN CORD", "OUT OF\nMEMORY"]

var rows: Array[Dictionary] = []
var cars: Array[Dictionary] = []
var notes: Array[Dictionary] = []
var spots: DecorSpots
var _rng := RandomNumberGenerator.new()
var _keep: Array[Rect2] = []
var _recent: Array = []


func _init(free_spots: DecorSpots, seed_value := 404) -> void:
	spots = free_spots
	_rng.seed = seed_value
	WorldBake.plan("parking", self, [&"rows", &"cars", &"notes"], _place_all, spots)


func _place_all() -> void:
	_keep = IndustryPlan.keep_clear(spots.town)
	for e: Array in ValleyLayout.PAVED:
		if e[1] == ValleyLayout.SLAB or e[1] == ValleyLayout.CONCRETE:
			var row := _longest(_behind_quay(e[0]))
			if not row.is_empty():
				rows.append(row)
				_fill(row)


## Mitte des Platzes i einer Reihe.
static func bay(row: Dictionary, i: int) -> Vector2:
	return Vector2(row.at) + Vector2(row.side) * (i + 0.5) * BAY.x + Vector2(row.out) * BAY.y * 0.5


## Der Belag am Hafen reicht bis unter die Kaimauer (Scenery._quay); parken kann man erst dahinter.
static func _behind_quay(area: Rect2) -> Rect2:
	var b: Dictionary = ValleyLayout.BASIN
	var quay := Rect2(b.center - b.half, b.half * 2.0).grow(float(b.edge) + 0.05)
	if not quay.intersects(area) or quay.end.y >= area.end.y:
		return area
	return Rect2(area.position.x, quay.end.y, area.size.x, area.end.y - quay.end.y)


## Längste freie Reihe an einem der vier Ränder, leer unter FEWEST Plätzen.
func _longest(area: Rect2) -> Dictionary:
	var best := {}
	var inner := area.grow(-EDGE)
	for out: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.RIGHT, Vector2.LEFT]:
		var side := Vector2(absf(out.y), absf(out.x))
		var long := inner.size.dot(side)
		if inner.size.dot(out.abs()) < BAY.y + AISLE:
			continue
		var from := inner.position if out.x + out.y > 0.0 else inner.end - inner.size * side
		for shift in ceili(BAY.x / STEP):
			var count := floori((long - shift * STEP) / BAY.x)
			if count <= int(best.get("free", 0)):
				continue                     # kann keine längere Reihe mehr werden
			var row := {"at": from + side * shift * STEP, "side": side, "out": out, "count": count}
			var run := 0
			for i in count + 1:
				if i < count and _bay_free(row, i):
					run += 1
					continue
				if run >= FEWEST and run > int(best.get("free", 0)):
					var n := mini(run, MOST)
					var first := i - run + (run - n) / 2
					best = {"at": Vector2(row.at) + side * first * BAY.x, "side": side, "out": out, "count": n, "free": run}
				run = 0
	return best


func _bay_free(row: Dictionary, i: int) -> bool:
	var mid := bay(row, i)
	var out: Vector2 = row.out
	var box := Rect2(mid - BAY * 0.5, BAY) if out.x == 0.0 else Rect2(mid - Vector2(BAY.y, BAY.x) * 0.5, Vector2(BAY.y, BAY.x))
	var lane := box
	lane.position += out * AISLE
	for r in _keep:
		if r.intersects(box):
			return false
	# Die Gasse davor: kein Haus und nichts, was herumsteht
	for foot in spots.feet:
		if foot.intersects(lane):
			return false
	var step := out * (BAY.y - BAY.x) * 0.5
	for p: Vector2 in [mid - step, mid, mid + step]:
		if spots.is_taken(p + out * AISLE, BAY.x * 0.4) or not spots.is_free(p, BAY.x * 0.5, ROAD_GAP, LOT_GAP):
			return false
	var base := spots.layout.height(mid.x, mid.y)
	for p: Vector2 in [mid - step, mid + step]:
		if absf(spots.layout.height(p.x, p.y) - base) > LEVEL:
			return false
	return true


func _fill(row: Dictionary) -> void:
	var noted := _rng.randi() % int(row.count)
	for i: int in row.count:
		var mid := bay(row, i)
		var out: Vector2 = row.out
		for v: float in [-1.0, 0.0, 1.0]:
			spots.claim(mid + out * v * (BAY.y - BAY.x) * 0.5, BAY.x * 0.5)
		if i == noted:
			# Schrift liest man von der Gasse aus
			var up := Vector3(-out.x, 0.0, -out.y)
			var xf := Transform3D(Basis(up.cross(Vector3.UP), up, Vector3.UP), Vector3(mid.x, spots.layout.height(mid.x, mid.y), mid.y))
			notes.append({"text": NOTES[(rows.size() - 1) % NOTES.size()], "xf": xf})
		elif _rng.randf() < FULL:
			_park(mid, out)


## Ein Auto steht nie ganz gerade, und jedes vierte hat rückwärts eingeparkt.
func _park(mid: Vector2, out: Vector2) -> void:
	var type := -1
	while type < 0 or CarLooks.car(type).length() > LONGEST:
		type = CarLooks.pick_car(_rng, 20.0, 11.0, _recent)
	var look_seed := CarLooks.pick_seed(_rng, type, _recent)
	_recent = [type]
	var data := CarLooks.car(type)
	var back := out if _rng.randf() < 0.75 else -out
	var turn := Basis(Vector3.UP, atan2(back.x, back.y) + _rng.randf_range(-0.03, 0.03))
	var p := mid + Vector2(-out.y, out.x) * _rng.randf_range(-0.14, 0.14) + out * _rng.randf_range(-0.1, 0.15)
	var at := Vector3(p.x, 0.0, p.y) - turn.z * (data.span.x + data.span.y) * 0.5
	at.y = spots.layout.height(p.x, p.y)
	cars.append({"type": type, "seed": look_seed, "xf": Transform3D(turn, at), "data": data})
