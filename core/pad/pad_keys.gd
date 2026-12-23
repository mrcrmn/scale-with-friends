class_name PadKeys
extends RefCounted
## Tasten der Bildschirmtastatur, ohne Nodes: welche gerade gewählt ist und welches Zeichen sie gibt.

const ROWS: Array[String] = ["1234567890", "qwertyuiop", "asdfghjkl-", "zxcvbnm._:"]

var at := Vector2i(4, 1)
var shift := false


func move(dir: Vector2i) -> void:
	at = Vector2i(posmod(at.x + dir.x, ROWS[0].length()), posmod(at.y + dir.y, ROWS.size()))


## Zeichen an dieser Stelle (ohne Angabe: das gewählte)
func letter(where := at) -> String:
	var c := ROWS[where.y][where.x]
	return c.to_upper() if shift else c


## Gewähltes Zeichen tippen; ein großer Anfangsbuchstabe gilt nur einmal.
func type() -> String:
	var c := letter()
	if c != c.to_lower():
		shift = false
	return c


## Neues Feld: Ziffern für Adressen und Ports, sonst groß anfangen, wenn es leer ist.
func start(text: String) -> void:
	var numeric := text != "" and text.replace(".", "").is_valid_int()
	at = Vector2i(0, 0) if numeric else Vector2i(4, 1)
	shift = text == ""
