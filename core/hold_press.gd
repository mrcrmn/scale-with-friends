class_name HoldPress
extends RefCounted
## Eine Taste mit zwei Bedeutungen: antippen oder halten.

enum { NOTHING, TAP, HELD }

const TAP_S := 0.3

var need: float               ## so lange halten
var _t := 0.0
var _done := false


func _init(seconds: float) -> void:
	need = seconds


func step(dt: float, down: bool) -> int:
	if not down:
		var was := _t
		_t = 0.0
		_done = false
		return TAP if was > 0.0 and was <= TAP_S else NOTHING
	if _done:
		return NOTHING
	_t += dt
	if _t >= need:
		_t = 0.0
		_done = true
		return HELD
	return NOTHING


## Loslassen ohne Wirkung, etwa weil ein Fenster aufgeht.
func cancel() -> void:
	_t = 0.0
	_done = true


## 0–1 für den Balken; beim Antippen noch leer
func progress() -> float:
	return clampf((_t - TAP_S) / (need - TAP_S), 0.0, 1.0)
