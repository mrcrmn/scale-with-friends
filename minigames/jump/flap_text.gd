class_name FlapText
extends RefCounted
## Eine Zeile einer Fallblatt-Anzeige: feste Zahl von Klappen, die sich Buchstabe für Buchstabe zum
## neuen Text drehen. Ohne Szene; die Tafel zeichnet nur, was text() sagt.

const DRUM := " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,:+-!?'&"   ## Reihenfolge der Blätter
const RATE := 26.0                ## Blätter je Sekunde
const LONGEST := 11               ## mehr Blätter fallen nie, sonst dauert ein Wechsel zu lange

var cells := 0
var _shown: PackedStringArray = []
var _goal: PackedStringArray = []
var _t := 0.0


func _init(count: int) -> void:
	cells = count
	for i in count:
		_shown.append(" ")
		_goal.append(" ")


## Neuer Text, links bündig, zu lange Texte werden abgeschnitten. instant: ohne Blättern.
func set_text(line: String, instant := false) -> void:
	for i in cells:
		var letter := line[i] if i < line.length() else " "
		_goal[i] = letter
		if instant or not DRUM.contains(letter):
			_shown[i] = letter
		elif _shown[i] != letter and _way(_shown[i], letter) > LONGEST:
			# Näher am Ziel einsteigen, jede Klappe etwas anders: Sie kommen nacheinander zur Ruhe
			_shown[i] = DRUM[posmod(DRUM.find(letter) - LONGEST + i % 5, DRUM.length())]


## Gibt zurück, ob sich eine Klappe bewegt hat.
func step(dt: float) -> bool:
	if not busy():
		_t = 0.0
		return false
	_t += dt * RATE
	var moved := false
	while _t >= 1.0:
		_t -= 1.0
		for i in cells:
			if _shown[i] != _goal[i]:
				_shown[i] = DRUM[(DRUM.find(_shown[i]) + 1) % DRUM.length()]
				moved = true
	return moved


func busy() -> bool:
	return _shown != _goal


func text() -> String:
	return "".join(_shown)


## Blätter vom einen zum anderen Zeichen; es geht nur vorwärts.
static func _way(from: String, to: String) -> int:
	return posmod(DRUM.find(to) - DRUM.find(from), DRUM.length())
