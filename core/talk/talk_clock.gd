class_name TalkClock
extends RefCounted
## Eigene Uhr für jeden, der gerade angesprochen wird. Bewohner folgen aus der Spieluhr; beim Gespräch
## bleibt ihre Uhr stehen, danach läuft sie schneller, bis sie die Spieluhr eingeholt hat. So springt
## niemand, und Host, Gast und Spätkommer sind sich kurz darauf wieder einig, ohne dass jemand etwas
## dazu schickt.

const HURRY := 3.5               ## so viel schneller holt er auf
const JUMP := 0.4                ## Uhr hat einen Satz gemacht (Schlafen, Uhrabgleich): sofort mitspringen (h)

var _held := {}                  ## Schlüssel → {"shown", "goal" (NAN = Spieluhr)}
var _now := NAN


## Uhr dieser Person bei „hours“ anhalten. Wer sie anderswo zeigt, gleitet dorthin.
func hold(key: String, hours: float) -> void:
	var shown := at(key, hours if is_nan(_now) else _now)
	_held[key] = {"shown": shown, "goal": hours}


func release(key: String) -> void:
	if _held.has(key):
		_held[key].goal = NAN


func busy(key: String) -> bool:
	return _held.has(key) and not is_nan(_held[key].goal)


## Uhrzeit, zu der diese Person gerade lebt.
func at(key: String, now: float) -> float:
	return float(_held[key].shown) if _held.has(key) else now


## Einmal je Bild mit der Spieluhr aufrufen.
func step(now: float) -> void:
	var passed := 0.0 if is_nan(_now) else gap(_now, now)
	_now = now
	for key: String in _held.keys():
		var h: Dictionary = _held[key]
		var free := is_nan(h.goal)
		var left := gap(h.shown, now if free else h.goal)
		if absf(passed) > JUMP or absf(left) > 6.0:
			h.shown = now if free else h.goal
			left = 0.0
		else:
			var reach := absf(passed) * HURRY
			h.shown = fposmod(float(h.shown) + clampf(left, -reach, reach), 24.0)
			left = 0.0 if absf(left) <= reach else left
		if free and is_zero_approx(left):
			_held.erase(key)


## Stunden von a nach b auf dem kürzeren Weg (−12 bis 12)
static func gap(a: float, b: float) -> float:
	return fposmod(b - a + 12.0, 24.0) - 12.0
