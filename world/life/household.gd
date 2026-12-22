class_name Household
extends RefCounted
## Wer in einem Gebäude wohnt und wann dort was passiert, ohne Nodes: Geschichte aus Stories, ein wenig
## gestreut mit dem Seed der Parzelle. Licht, Fernseher und Bewohner sind reine Funktionen der Spieluhr,
## deshalb sehen Host und Gäste dasselbe, ohne dass etwas übertragen wird.

const R := Stories.Room
const NEVER := Vector4.ZERO

var story: StringName
var data: Dictionary
var number := 0                  ## Hausnummer
var seed_value := 0
var shift := 0.0                 ## persönliche Verspätung in Stunden
var wall := Color.WHITE
var roof := Color.WHITE
var style := 0
var door := Color.WHITE
var upset := false               ## nah genug an der Garage und empfindlich genug, um sich zu beschweren


func _init(id: StringName, home_seed: int) -> void:
	story = id
	data = Stories.get_story(id)
	seed_value = home_seed
	var rng := _rng(1)
	shift = rng.randf_range(-0.35, 0.35) if id != &"holiday" else 0.0
	if data.has("walls"):
		wall = data.walls[rng.randi() % data.walls.size()]
		roof = data.roof
		style = data.style
	door = data.door


func title() -> String:
	return data.name


func line() -> String:
	return data.line


## Eigener Zufall je Zweck, damit eine Änderung nicht alles andere verschiebt.
func _rng(what: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, what])
	return rng


## Wohnt zu dieser Stunde jemand wach im Haus?
func is_up(hours: float) -> bool:
	return data.people.size() > 0 and within(hours, _at(0), _at(3)) and not (_away() and within(hours, _at(1), _at(2)))


## Lampe in einem Zimmer: zwei Zeiträume [an, aus, an, aus]; gleiche Zeiten heißen nie.
func lamp(room: int, index: int) -> Vector4:
	if story == &"holiday":                                 # Zeitschaltuhr, auf die Sekunde
		return Vector4(19.0, 23.0, 0.0, 0.0) if room == R.LIVING else NEVER
	var rng := _rng(100 + index)
	var j := rng.randf_range(-0.25, 0.25)
	var wake := _at(0)
	var bed := _at(3)
	var evening := maxf(18.6, data.day[2]) + shift + j if _away() else 18.9 + shift + j
	match room:
		R.LIVING, R.LIBRARY, R.MEETING:
			return _times(evening + 0.4, bed - 0.4 + j * 0.5)
		R.KITCHEN:
			return _times(evening - 0.7, evening + 1.6, wake + 0.1, wake + 1.0)
		R.BEDROOM:
			return _times(bed - 0.6 + j * 0.4, bed, wake - 0.1, wake + 0.35)
		R.KIDS:
			return _times(17.6 + j, 20.6 + j, 6.4, 7.3)
		R.STUDY:
			return _times(evening + 0.2, bed - 0.8 + j)
		R.JUNGLE:                                           # Pflanzenlicht nach Plan
			return _times(17.0, 23.5, 5.0, 9.0)
		R.MUSIC:
			return _times(16.5, bed - 0.6)
		R.MOVING:
			return _times(evening - 0.3, bed - 0.7)
		R.RENO, R.WORKSHOP:
			return _times(evening - 1.2, bed - 0.3 + j, wake, wake + 1.6)
		R.RIG:
			return Vector4(0.0, 24.0, 0.0, 0.0)
		R.SIGNALS:
			return _times(20.0 + j, 4.6 + j)
		R.CATS:
			return _times(evening - 0.4, bed - 0.2 + j)
		R.OFFICE:
			return _times(evening - 1.5, bed - 0.5 + j)
		R.ATTIC:
			return _times(20.6 + j, 21.4 + j) if rng.randf() < 0.5 else NEVER
		R.HALL:
			return _times(evening - 0.9, bed + 0.1, wake + 0.2, wake + 0.9)
	return _times(evening, bed)


## Fernseher: nur im Wohnzimmer, bis kurz vor dem Schlafen (manche schlafen davor ein).
func television(room: int, index: int) -> Vector2:
	if room != R.LIVING or story == &"holiday":
		return Vector2.ZERO
	var rng := _rng(200 + index)
	var bed := _at(3)
	return Vector2(_wrap(19.8 + shift + rng.randf_range(-0.3, 0.6)), _wrap(bed - 0.35 + (0.9 if rng.randf() < 0.3 else 0.0)))


## Wann Vorhang, Rollo oder Laden zu sind.
func drawn(style_id: int, room: int, index: int) -> Vector2:
	var rng := _rng(300 + index)
	var bed := _at(3)
	if story == &"holiday":
		return Vector2(0.0, 24.0) if index % 2 == 0 else Vector2.ZERO
	match style_id:
		Stories.Drape.SHUTTER:                              # Nachtschicht: zu, solange er schläft
			return Vector2(_wrap(bed - 0.1 + index * 0.02), _wrap(_at(0) + 0.1 + index * 0.02))
		Stories.Drape.CURTAINS, Stories.Drape.BLIND, Stories.Drape.SLATS, Stories.Drape.LACE:
			if room == R.BEDROOM or room == R.KIDS:
				return Vector2(_wrap(minf(bed, 24.0) - 0.8), _wrap(_at(0) + 0.3)) if bed > 12.0 else Vector2(_wrap(bed - 0.5), _wrap(_at(0) + 0.3))
			if rng.randf() < 0.3:
				return Vector2(_wrap(20.8 + rng.randf()), _wrap(_at(0) + 0.6))
	return Vector2.ZERO


## Außenlicht an der Haustür.
func porch_light() -> Vector2:
	if story == &"holiday":
		return Vector2(19.0, 23.0)
	if story == &"nightshift":
		return Vector2(20.0, 6.6)
	return Vector2(_wrap(20.2 + shift), _wrap(maxf(_at(3), 22.5) + 0.3) if _at(3) > 12.0 else _wrap(_at(3)))


## Schornstein: Es wird geheizt, wenn jemand da ist und es draußen kühl ist.
func has_fire() -> bool:
	return data.people.size() > 0 and story not in [&"miner", &"startup"]


func _away() -> bool:
	return data.day[1] != data.day[2]


func _at(i: int) -> float:
	return _wrap(float(data.day[i]) + (shift if i in [0, 3] else 0.0))


static func _wrap(h: float) -> float:
	return fposmod(h, 24.0)


static func _times(a: float, b: float, c := 0.0, d := 0.0) -> Vector4:
	return Vector4(_wrap(a), _wrap(b), _wrap(c) if c != d else 0.0, _wrap(d) if c != d else 0.0)


## Liegt h zwischen a und b, auch über Mitternacht? Wie between() im Shader.
static func within(h: float, a: float, b: float) -> bool:
	if b - a >= 24.0:
		return true
	return a != b and fposmod(h - a, 24.0) < fposmod(b - a, 24.0)
