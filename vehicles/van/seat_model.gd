class_name SeatModel
extends RefCounted
## Sitzbelegung eines Fahrzeugs ohne Nodes (testbar). Platz 0 ist der Fahrersitz.
## Einträge sind Peer-IDs, 0 = frei. Der Host entscheidet, alle anderen übernehmen den Stand.

signal changed

var seats := PackedInt32Array()


func _init(count := 2) -> void:
	seats.resize(count)
	seats.fill(0)


func size() -> int:
	return seats.size()


func seat_of(peer: int) -> int:
	return seats.find(peer) if peer != 0 else -1


func is_free(i: int) -> bool:
	return i >= 0 and i < seats.size() and seats[i] == 0


func driver() -> int:
	return seats[0]


## Wer das Fahrzeug simuliert: der Fahrer, ohne Fahrer der Host (1).
func authority() -> int:
	return seats[0] if seats[0] != 0 else 1


func is_empty() -> bool:
	for p in seats:
		if p != 0:
			return false
	return true


## Gewünschter Platz, sonst der erste freie, sonst -1.
func pick(preferred: int) -> int:
	if is_free(preferred):
		return preferred
	for i in seats.size():
		if seats[i] == 0:
			return i
	return -1


## Setzt peer auf Platz i (wechselt ggf. den Platz). false, wenn besetzt.
func sit(peer: int, i: int) -> bool:
	if peer == 0 or not is_free(i):
		return false
	var old := seat_of(peer)
	if old >= 0:
		seats[old] = 0
	seats[i] = peer
	changed.emit()
	return true


## Peer steigt aus. Gibt den alten Platz zurück oder -1.
func leave(peer: int) -> int:
	var old := seat_of(peer)
	if old < 0:
		return -1
	seats[old] = 0
	changed.emit()
	return old


## Kompletten Stand übernehmen (vom Host). true, wenn sich etwas geändert hat.
func set_all(list: PackedInt32Array) -> bool:
	if list == seats or list.size() != seats.size():
		return false
	seats = list.duplicate()
	changed.emit()
	return true
