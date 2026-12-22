class_name CargoLoad
extends RefCounted
## Was die Ladung mit dem Van macht, ohne Nodes: Die Kisten drücken schon mit ihrem echten Gewicht
## auf den Ladeboden. Dazu kommt ein gefühlter Zuschlag (VanTuning.load_feel), der als zusätzliche
## Masse am Schwerpunkt der Ladung sitzt.

const STEP := 4.0                  ## kg: kleinere Änderungen ändern die Masse des Vans nicht
const LIMIT := 900.0               ## kg Zuschlag höchstens

var kg := 0.0                      ## echtes Gewicht im Laderaum
var count := 0
var center := Vector3.ZERO         ## Schwerpunkt der Ladung (lokal im Van)
var extra := 0.0                   ## Zuschlag, der gerade gilt


## Ladung neu zählen. items: [[Masse, Ort lokal im Van], …]. true, wenn sich der Zuschlag ändert.
func weigh(items: Array, feel: float) -> bool:
	kg = 0.0
	count = items.size()
	var sum := Vector3.ZERO
	for e: Array in items:
		kg += e[0]
		sum += (e[1] as Vector3) * float(e[0])
	center = sum / kg if kg > 0.0 else Vector3.ZERO
	var goal := clampf(kg * (feel - 1.0), 0.0, LIMIT)
	if absf(goal - extra) < STEP and not (goal == 0.0 and extra > 0.0):
		return false
	extra = goal
	return true


## Schwerpunkt von Van und Zuschlag zusammen (lokal im Van).
func balance(car_mass: float, com: Vector3) -> Vector3:
	return (com * car_mass + center * extra) / (car_mass + extra)


## 0 leer bis 1 voll beladen (250 kg), für Klappern und Klang.
func fullness() -> float:
	return clampf(kg / 250.0, 0.0, 1.0)
