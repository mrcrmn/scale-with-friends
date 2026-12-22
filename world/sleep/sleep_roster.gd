class_name SleepRoster
extends RefCounted
## Wer schläft wo? Regeln ohne Nodes, geführt vom Host: Ab 20 Uhr darf man sich hinlegen, los geht es
## erst, wenn alle in der Lobby liegen, und um 7 Uhr ist die Nacht vorbei. Wer die Verbindung verliert,
## zählt nicht mehr mit, wer dazukommt, zählt sofort mit und hält eine laufende Nacht an.

const FROM := 20.0             ## ab dieser Uhrzeit geht man ins Bett …
const UNTIL := 7.0             ## … und um diese steht man auf
const SETTLE := 1.6            ## s, die alle liegen müssen, bevor die Augen zufallen

## Ereignisse der Simulation, bei denen der Wecker klingelt
const ALARMS: Array[StringName] = [&"overheat", &"breaker_tripped"]

var beds := {}                 ## Bett → Spieler
var _awake := {}               ## Spieler, die noch im Bett liegen, aber schon wach sind
var _calm := 0.0               ## s, seit alle liegen
var _day := false             ## war es zuletzt Tag?


static func is_bedtime(hour: float) -> bool:
	return hour >= FROM or hour < UNTIL


## Spielstunden von dieser Uhrzeit bis zum Aufstehen.
static func hours_left(hour: float) -> float:
	return fposmod(UNTIL - hour, DayClock.HOURS)


static func wakes(event: Dictionary) -> bool:
	return ALARMS.has(event.get("type", &""))


# --- Hinlegen und aufstehen ---------------------------------------------------------------------

func bed_of(peer: int) -> StringName:
	for bed: StringName in beds:
		if beds[bed] == peer:
			return bed
	return &""


func is_taken(bed: StringName) -> bool:
	return beds.has(bed)


## In dieses Bett legen. Wer schon in einem anderen liegt, bleibt dort.
func lie(peer: int, bed: StringName, hour: float) -> bool:
	if bed == &"" or is_taken(bed) or bed_of(peer) != &"" or not is_bedtime(hour):
		return false
	beds[bed] = peer
	_awake.erase(peer)
	_calm = 0.0
	return true


## Aufstehen, jederzeit. Gibt das Bett zurück, das dadurch frei wird.
func rise(peer: int) -> StringName:
	var bed := bed_of(peer)
	beds.erase(bed)
	_awake.erase(peer)
	return bed


## Der Wecker klingelt oder es ist Morgen: Niemand schläft mehr, aber alle liegen noch.
func wake_all() -> void:
	for peer: int in beds.values():
		_awake[peer] = true
	_calm = 0.0


## Bei jedem Bild: Wer morgens liegen geblieben ist, schläft abends wieder ein. true, wenn das gerade geschah.
func dusk(hour: float) -> bool:
	var evening := _day and is_bedtime(hour)
	_day = not is_bedtime(hour)
	if not evening or _awake.is_empty():
		return false
	_awake.clear()
	return true


func is_asleep(peer: int) -> bool:
	return bed_of(peer) != &"" and not _awake.has(peer)


# --- Wer zählt ----------------------------------------------------------------------------------

## Schläfer und alle, die mitzählen: (2, 3) heißt „2 von 3 im Bett“.
func count(players: Array) -> Vector2i:
	return Vector2i(players.filter(is_asleep).size(), players.size())


func all_in_bed(players: Array) -> bool:
	return not players.is_empty() and players.all(is_asleep)


## Läuft bei jedem Bild mit. true, sobald alle eine Weile liegen und es Schlafenszeit ist.
func ready_after(delta: float, players: Array, hour: float) -> bool:
	if not all_in_bed(players) or not is_bedtime(hour):
		_calm = 0.0
		return false
	_calm += delta
	return _calm >= SETTLE
