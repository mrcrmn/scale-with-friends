class_name Combo
extends RefCounted
## Serie gleicher Erfolge (Schrauben, Münzen, Teile am Rack): Jeder Treffer innerhalb des
## Zeitfensters klingt eine Stufe höher. Fünftonleiter, darin gibt es keine schiefen Töne.

const SCALE: Array[int] = [0, 2, 4, 7, 9]   ## Halbtöne der Dur-Pentatonik

var window := 2.0      ## s bis zum nächsten Treffer, danach fängt die Serie neu an
var top := 10          ## höchste Stufe; weitere Treffer bleiben oben
var count := 0         ## Treffer der laufenden Serie
var _last := -INF


func _init(seconds := 2.0, highest := 10) -> void:
	window = seconds
	top = highest


## Treffer zur Zeit now (s). Gibt die Stufe zurück, 0 beim ersten der Serie.
func hit(now: float) -> int:
	count = count + 1 if now - _last <= window else 1
	_last = now
	return mini(count - 1, top)


func reset() -> void:
	count = 0
	_last = -INF


## Tonhöhenfaktor einer Stufe.
static func pitch(step: int) -> float:
	step = maxi(step, 0)
	var semis := SCALE[step % SCALE.size()] + 12 * (step / SCALE.size())
	return pow(2.0, semis / 12.0)
