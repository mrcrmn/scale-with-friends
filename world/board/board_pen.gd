class_name BoardPen
extends RefCounted
## Macht aus dem Blickpunkt auf dem Board einen Strich: glättet die Bewegung, setzt Punkte nur dort,
## wo sie etwas bringen, und wählt die Breite nach dem Tempo wie bei einem Filzstift (langsam satt
## und breit, schnell schmal). Alles in Rasterpunkten von BoardLog.

const FOLLOW := 26.0               ## 1/s; wie schnell der Stift dem Blick folgt
const GAP := 6.0                   ## Rasterpunkte zwischen zwei Punkten (3 mm) …
const WIPE_GAP := 20.0             ## … beim Schwamm reicht jeder Zentimeter
const REST := 0.05                 ## s; danach zählt auch eine kleinere Bewegung
const SLOW_WIDTH := 6.2            ## mm
const FAST_WIDTH := 4.1
const FAST := 1.1                  ## m/s, ab hier ist der Strich am schmalsten

var tool := -1                     ## -1 = gerade kein Strich
var at := Vector2.ZERO             ## wo der Stift gerade aufsetzt
var speed := 0.0                   ## m/s, geglättet (Klang, Breite)

var _fresh := PackedVector2Array()
var _wide := PackedByteArray()
var _flags := 0
var _last := Vector2.ZERO
var _wait := 0.0


func drawing() -> bool:
	return tool >= 0


func start(p: Vector2, with_tool: int) -> void:
	tool = with_tool
	at = p
	speed = 0.0
	_flags = BoardLog.BEGIN
	_put(p)


func move(p: Vector2, delta: float) -> void:
	if tool < 0 or delta <= 0.0:
		return
	var before := at
	at = at.lerp(p, 1.0 - exp(-FOLLOW * delta))
	var now := before.distance_to(at) * BoardLog.STEP / delta
	speed = lerpf(speed, now, 1.0 - exp(-14.0 * delta))
	_wait += delta
	var gap := WIPE_GAP if tool == BoardLog.WIPE else GAP
	var far := at.distance_to(_last)
	if far >= gap or (_wait >= REST and far >= gap * 0.34):
		_put(at)


## Strich absetzen, auf Wunsch an einer bestimmten Stelle (Rand des Boards).
func finish(p := Vector2.INF) -> void:
	if tool < 0:
		return
	if p.is_finite():
		at = p
	if at.distance_to(_last) >= 1.0:
		_put(at)
	_flags |= BoardLog.END
	speed = 0.0


## Alles seit dem letzten Aufruf, null, wenn es nichts Neues gibt.
func take() -> BoardLog.Piece:
	if tool < 0 or (_fresh.is_empty() and _flags & BoardLog.END == 0):
		return null
	var p := BoardLog.Piece.new()
	p.tool = tool
	p.flags = _flags
	p.at = _fresh
	p.wide = _wide
	_fresh = PackedVector2Array()
	_wide = PackedByteArray()
	if _flags & BoardLog.END:
		tool = -1
	_flags = 0
	return p


static func width(at_speed: float) -> float:
	return lerpf(SLOW_WIDTH, FAST_WIDTH, sqrt(clampf(at_speed / FAST, 0.0, 1.0)))


func _put(p: Vector2) -> void:
	_last = p.round().clamp(Vector2.ZERO, Vector2(BoardLog.SIZE))
	_wait = 0.0
	_fresh.append(_last)
	if tool != BoardLog.WIPE:
		_wide.append(roundi(width(speed) * 10.0))
