class_name JumpArrows
extends RefCounted
## Leuchtpfeile auf der Rampe der Park & Fly Open, ohne Szene: Wer mittig über einen Pfeil fährt,
## bekommt einen kurzen Schub. Jeder Pfeil zündet einmal je Anlauf. Läuft auf jedem Rechner mit,
## damit alle die Pfeile leuchten sehen; schieben darf nur, wer den Van simuliert.

const SPOTS: Array[float] = [3.6, 7.2, 10.8, 14.4]   ## m ab Rampenfuß
const REACH := 1.1                ## m neben der Mitte zählen noch
const LEAD := 1.6                 ## m vor der Mitte des Vans: Die Vorderräder lösen aus
const PUSH := 2.4                 ## m/s je Pfeil
const TIME := 0.12                ## s, auf die sich der Schub verteilt
const MIN_SPEED := 3.0            ## m/s vorwärts, sonst schiebt er niemanden an
const FORGET := 4.0               ## s nach dem letzten Kontakt mit der Rampe gehen die Pfeile aus

var ramp: Rect2                   ## Rampe in der Karte (x, z)
var lane := Vector2(0, -1)        ## Richtung des Absprungs
var hits := 0                     ## gezündete Pfeile in diesem Anlauf
var lit: Array[bool] = [false, false, false, false]
var fresh := -1                   ## Pfeil, der in diesem Schritt gezündet hat, sonst -1
var _was := INF                   ## Strecke ab Rampenfuß im letzten Schritt
var _left := 0.0                  ## s Schub, die noch kommen
var _away := 0.0


func _init(ramp_rect := Rect2(), direction := Vector2(0, -1)) -> void:
	ramp = ramp_rect
	lane = direction.normalized()


## Strecke ab Rampenfuß und Abstand zur Mitte.
func along(p: Vector2) -> Vector2:
	var mid := ramp.get_center()
	var half := absf(ramp.size.dot(lane)) * 0.5
	var d := p - mid
	return Vector2(d.dot(lane) + half, d.dot(Vector2(-lane.y, lane.x)))


## Ein Physikschritt: Lage und Tempo vorwärts. Gibt die Beschleunigung nach vorn zurück (m/s²).
func step(dt: float, pos: Vector3, speed: float, wheels: int) -> float:
	fresh = -1
	var at := along(Vector2(pos.x, pos.z))
	var s := at.x + LEAD
	var length := absf(ramp.size.dot(lane))
	var on := wheels > 0 and at.x > -LEAD and at.x < length and absf(at.y) < ramp.size.dot(Vector2(absf(lane.y), absf(lane.x))) * 0.5
	if on:
		_away = 0.0
		if absf(at.y) <= REACH and speed >= MIN_SPEED and _was < INF:
			for i in SPOTS.size():
				if not lit[i] and _was < SPOTS[i] and s >= SPOTS[i]:
					lit[i] = true
					hits += 1
					fresh = i
					_left += TIME
	else:
		_away += dt
		if at.x < -LEAD or _away > FORGET:
			reset()
	_was = s if on or at.x <= -LEAD else INF
	if _left <= 0.0 or wheels == 0:
		_left = 0.0
		return 0.0
	var part := minf(_left, dt)
	_left -= part
	return PUSH / TIME * part / dt


func perfect() -> bool:
	return hits == SPOTS.size()


func reset() -> void:
	hits = 0
	lit.fill(false)
	_left = 0.0
	_away = 0.0
