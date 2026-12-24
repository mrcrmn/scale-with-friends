class_name BoatLoad
extends RefCounted
## Gewichte an Bord, ohne Nodes: Leute und Ladung drücken das Boot tiefer und verschieben den Schwerpunkt.
## Sitzen alle auf einer Seite, liegt es schief; Ladung am Heck hebt den Bug.

const BODY := 0.28               ## Schwerpunkt eines Blobs über der Sitzfläche (m)

var people := 0
var cargo_kg := 0.0
var mass := 1.0
var com := Vector3.ZERO


## taken: Plätze mit jemandem darauf, cargo: [[kg, Ort im Boot], …].
func weigh(t: BoatTuning, taken: Array, cargo: Array = []) -> void:
	people = taken.size()
	cargo_kg = 0.0
	mass = t.mass
	var sum := t.com * t.mass
	for i: int in taken:
		var at: Vector3 = t.seats[clampi(i, 0, t.seats.size() - 1)]
		mass += t.person
		sum += (at + Vector3(0, BODY, 0)) * t.person
	for e: Array in cargo:
		cargo_kg += float(e[0])
		mass += float(e[0])
		sum += (e[1] as Vector3) * float(e[0])
	com = sum / mass


## 0 leer bis 1 am Limit, darüber überladen.
func fullness(t: BoatTuning) -> float:
	return cargo_kg / maxf(t.max_load, 1.0)
