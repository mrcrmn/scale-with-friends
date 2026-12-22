class_name DartBoard
extends RefCounted
## Die Dartscheibe als Zahlenwerk: welches Feld ein Pfeil trifft und was es zählt. Punkte in Metern um
## die Mitte, x nach rechts und y nach oben, wie der Werfer sie sieht. Die Maße sind die einer echten
## Scheibe, um SCALE größer und mit breiteren Ringen, damit man sie aus drei Metern noch trifft.
## Dieselben Zahlen stehen in tools/blender/bar_darts.py (test_bar_models vergleicht).

enum Ring { MISS, SINGLE, DOUBLE, TRIPLE, OUTER_BULL, BULL }

## Zahlen im Uhrzeigersinn, oben beginnt es mit der 20
const NUMBERS: Array[int] = [20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5]
const SLICE := TAU / 20.0

const BULL_R := 0.013
const OUTER_R := 0.031
const TRIPLE_IN := 0.134
const TRIPLE_OUT := 0.156
const DOUBLE_IN := 0.216
const DOUBLE_OUT := 0.238                 ## Rand des Spielfelds
const EDGE := 0.310                       ## Rand der Scheibe mit den Zahlen
const REACH := 1.6                        ## weiter daneben geht kein Wurf


## Feld an einer Stelle: {"ring", "number", "points"}
static func field(at: Vector2) -> Dictionary:
	var r := at.length()
	if r > DOUBLE_OUT:
		return {"ring": Ring.MISS, "number": 0, "points": 0}
	if r <= BULL_R:
		return {"ring": Ring.BULL, "number": 25, "points": 50}
	if r <= OUTER_R:
		return {"ring": Ring.OUTER_BULL, "number": 25, "points": 25}
	var n := number_at(at)
	if r > TRIPLE_IN and r <= TRIPLE_OUT:
		return {"ring": Ring.TRIPLE, "number": n, "points": n * 3}
	if r > DOUBLE_IN:
		return {"ring": Ring.DOUBLE, "number": n, "points": n * 2}
	return {"ring": Ring.SINGLE, "number": n, "points": n}


static func points(at: Vector2) -> int:
	return field(at).points


## Zahl des Kuchenstücks in dieser Richtung
static func number_at(at: Vector2) -> int:
	var clockwise := fposmod(PI * 0.5 - at.angle() + SLICE * 0.5, TAU)
	return NUMBERS[int(clockwise / SLICE) % NUMBERS.size()]


## Mitte eines Felds, dorthin zielt man für diese Zahl.
static func spot(number: int, ring := Ring.SINGLE) -> Vector2:
	match ring:
		Ring.BULL, Ring.OUTER_BULL:
			return Vector2.ZERO if ring == Ring.BULL else Vector2(0, (BULL_R + OUTER_R) * 0.5)
		Ring.MISS:
			return Vector2(0, (DOUBLE_OUT + EDGE) * 0.5)
	var angle := PI * 0.5 - NUMBERS.find(number) * SLICE
	var r := (TRIPLE_OUT + DOUBLE_IN) * 0.5
	if ring == Ring.TRIPLE:
		r = (TRIPLE_IN + TRIPLE_OUT) * 0.5
	elif ring == Ring.DOUBLE:
		r = (DOUBLE_IN + DOUBLE_OUT) * 0.5
	return Vector2.from_angle(angle) * r


## Kurzname wie auf der Tafel: „T20“, „D8“, „19“, „BULL“, „–“
static func short(f: Dictionary) -> String:
	match int(f.ring):
		Ring.BULL:
			return "BULL"
		Ring.OUTER_BULL:
			return "25"
		Ring.TRIPLE:
			return "T%d" % f.number
		Ring.DOUBLE:
			return "D%d" % f.number
		Ring.SINGLE:
			return str(f.number)
	return "–"


## Wohin man bei diesem Stand am besten zielt: runter mit der dreifachen 20, am Ende genau passend.
static func advice(left: int) -> Vector2:
	if left >= 61 or left <= 0:
		return spot(20, Ring.TRIPLE)
	if left == 50:
		return spot(25, Ring.BULL)
	if left <= 20:
		return spot(left)
	if left % 3 == 0:
		return spot(left / 3, Ring.TRIPLE)
	if left % 2 == 0 and left <= 40:
		return spot(left / 2, Ring.DOUBLE)
	return spot(clampi(left - 20, 1, 20))
