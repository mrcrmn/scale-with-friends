class_name VanRest
extends RefCounted
## Wann ein geparkter Van ruhen darf (ohne Nodes). Die Federn halten ihn nie ganz still: Er zittert um Bruchteile
## eines Millimeters, und jedes Zittern lässt die Schatten aller Lampen in seiner Nähe neu malen.

const CALM_S := 1.0          ## so lange muss er stehen
const SLOW := 0.05           ## m/s
const TURN := 0.05           ## rad/s

var _calm := 0.0


## busy: Es sitzt jemand drin, er zieht etwas, steht nicht auf allen vier Rädern oder die Ladung rutscht noch.
## true = jetzt ruhen
func step(dt: float, busy: bool, pace: float, turning: float) -> bool:
	_calm = _calm + dt if not busy and still(pace, turning) else 0.0
	return _calm >= CALM_S


func still(pace: float, turning: float) -> bool:
	return pace <= SLOW and turning <= TURN


func reset() -> void:
	_calm = 0.0
