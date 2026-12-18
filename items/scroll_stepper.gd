class_name ScrollStepper
extends RefCounted
## Macht aus Mausrad-Ereignissen ruhige Hotbar-Schritte. Trackpads und Magic Mouse
## schicken pro Geste Dutzende kleine Ereignisse; ohne Glättung springt die Auswahl
## dann quer durch die Hotbar. Ereignisse werden aufsummiert, und nach jedem Schritt
## folgt eine kurze Sperre, in der weitere Ereignisse verworfen werden (auch das
## Nachlaufen einer Trackpad-Geste).

## Summe der Rad-Faktoren für einen Schritt (eine Rasterstufe am Mausrad ist etwa 1)
const STEP := 1.0
## Sperre nach einem Schritt in Sekunden
const COOLDOWN := 0.16
## Nach so langer Pause fängt die Summe von vorn an
const IDLE_RESET := 0.3

var _acc := 0.0
var _last_step := -INF
var _last_input := -INF


## dir: +1 oder -1, amount: Faktor des Ereignisses (0 = unbekannt, zählt als 1),
## now: Zeit in Sekunden. Gibt den auszuführenden Schritt zurück (-1, 0 oder +1).
func feed(dir: int, amount: float, now: float) -> int:
	if dir == 0:
		return 0
	if amount <= 0.0:
		amount = 1.0
	var idle := now - _last_input
	_last_input = now
	if now - _last_step < COOLDOWN:
		_acc = 0.0
		return 0
	if idle > IDLE_RESET or signf(_acc) != float(dir):
		_acc = 0.0
	_acc += dir * amount
	if absf(_acc) < STEP - 0.001:
		return 0
	_acc = 0.0
	_last_step = now
	return dir
