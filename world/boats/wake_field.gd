class_name WakeField
## Heckwellen aller fahrenden Boote, ohne Nodes: Jedes legt eine Spur aus Punkten, von denen eine Welle nach
## beiden Seiten wegläuft und dabei schwächer wird. Wer hindurchfährt oder daneben liegt, schaukelt. Jeder
## Rechner führt sie für sich aus den Bewegungen, die er ohnehin sieht; übers Netz läuft dafür nichts.

const STEP := 2.2                ## m zwischen zwei Punkten
const LIFE := 16.0               ## s
const RUN := 1.7                 ## m/s: so schnell läuft die Welle zur Seite
const LONG := 3.4                ## m von Berg zu Berg
const WIDTH := 2.6               ## m: so breit ist das Wellenpaket
const MOST := 0.34               ## m, höchste Heckwelle

class Trail:
	var points := PackedVector3Array()       ## x, z, Zeitpunkt
	var strength := PackedFloat32Array()     ## m Wellenhöhe
	var low := Vector2.INF                   ## Kasten um die Spur
	var high := -Vector2.INF

static var now := 0.0
static var trails := {}                      ## Besitzer (Instanz-id) → Trail


## Einmal je Physikschritt (Water).
static func advance(dt: float) -> void:
	now += dt
	for id: int in trails.keys():
		var t: Trail = trails[id]
		var old := t.points.size()
		while not t.points.is_empty() and now - t.points[0].z > LIFE:
			t.points.remove_at(0)
			t.strength.remove_at(0)
		if t.points.is_empty():
			trails.erase(id)
		elif t.points.size() < old:
			_box(t)


## Punkt anlegen, wenn das Boot weit genug gekommen ist. height: Welle am Heck (m).
static func lay(id: int, x: float, z: float, height: float) -> bool:
	var t: Trail = trails.get(id)
	if t and not t.points.is_empty():
		var last := t.points[-1]
		var gap := Vector2(last.x - x, last.y - z).length()
		if gap < STEP:
			return false
		if gap > 25.0:
			t.points.clear()                 # versetzt
			t.strength.clear()
	if height < 0.015:
		return false
	if t == null:
		t = Trail.new()
		trails[id] = t
	t.points.append(Vector3(x, z, now))
	t.strength.append(minf(height, MOST))
	_box(t)
	return true


static func drop(id: int) -> void:
	trails.erase(id)


static func _box(t: Trail) -> void:
	t.low = Vector2.INF
	t.high = -Vector2.INF
	for p in t.points:
		t.low = t.low.min(Vector2(p.x, p.y))
		t.high = t.high.max(Vector2(p.x, p.y))


## Höhe aller Heckwellen an diesem Ort (m). skip: eigene Spur weglassen.
static func here(x: float, z: float, skip := 0) -> float:
	var sum := 0.0
	var reach := RUN * LIFE + WIDTH
	for id: int in trails:
		if id == skip:
			continue
		var t: Trail = trails[id]
		if x < t.low.x - reach or x > t.high.x + reach or z < t.low.y - reach or z > t.high.y + reach:
			continue
		var best := INF
		var k := -1
		for i in t.points.size():
			var p := t.points[i]
			var d := (p.x - x) * (p.x - x) + (p.y - z) * (p.y - z)
			if d < best:
				best = d
				k = i
		sum += _wave(sqrt(best), now - t.points[k].z, t.strength[k])
	return clampf(sum, -MOST, MOST)


## Welle in diesem Abstand von der Spur, age Sekunden nachdem das Boot vorbei war.
static func _wave(away: float, age: float, height: float) -> float:
	var front := away - RUN * age - 0.6
	if absf(front) > WIDTH * 2.0:
		return 0.0
	var fade := 1.0 / sqrt(1.0 + age * 0.55) * (1.0 - smoothstep(LIFE * 0.6, LIFE, age))
	return 0.5 * height * fade * exp(-(front * front) / (WIDTH * WIDTH)) * cos(TAU * front / LONG)


## Höhe der Heckwelle: am größten kurz vor dem Gleiten, danach wieder kleiner; wächst mit dem Gewicht.
static func height_of(speed: float, length: float, mass: float) -> float:
	var fn := absf(speed) / sqrt(9.81 * length)
	var hump := smoothstep(0.12, 0.5, fn) * (1.0 - 0.45 * smoothstep(0.6, 1.3, fn))
	return hump * clampf(0.09 * pow(mass / 200.0, 0.42), 0.02, MOST)


static func reset() -> void:
	trails.clear()
