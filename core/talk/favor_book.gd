class_name FavorBook
extends RefCounted
## Stand aller Gefallen, ohne Nodes: Der Host führt das Buch und speichert es, Gäste bekommen Kopien.

enum State { NEW, OPEN, READY, DONE }   ## READY: erledigt, der Dank steht noch aus

## Feste Liste, damit es auch im Export ohne Verzeichnis-Scan geht (Reihenfolge = Anzeige im Telefon)
const FILES := ["res://data/favors/landlock_door.tres", "res://data/favors/cat_eleven.tres", "res://data/favors/grumbel_peace.tres",
	"res://data/favors/kai_beer.tres", "res://data/favors/edna_cake.tres"]

var favors: Array[FavorData] = []
var _at := {}      ## id → {"state", "by" (Name des Spielers), "day"}


func _init(list: Array[FavorData] = []) -> void:
	favors = list
	if favors.is_empty():
		for path: String in FILES:
			favors.append(load(path) as FavorData)


func find(id: StringName) -> FavorData:
	for f in favors:
		if f.id == id:
			return f
	return null


func state(id: StringName) -> State:
	return int((_at.get(id, {}) as Dictionary).get("state", State.NEW)) as State


## Wer den Gefallen zuletzt vorangebracht hat.
func helper(id: StringName) -> String:
	return String((_at.get(id, {}) as Dictionary).get("by", ""))


## Bitte dieser Person; Offenes geht vor Neuem, Erledigtes kommt zuletzt.
func asked_by(dialog: StringName, who: int) -> FavorData:
	var best: FavorData = null
	for f in favors:
		if f.giver == dialog and f.person == who and (best == null or _rank(f) < _rank(best)):
			best = f
	return best


func _rank(f: FavorData) -> int:
	return {State.READY: 0, State.OPEN: 1, State.NEW: 2, State.DONE: 3}[state(f.id)]


## Offene Bitte, wegen der man mit dieser Person reden soll.
func message_for(dialog: StringName) -> FavorData:
	for f in favors:
		if f.goal == FavorData.Goal.TELL and f.target == dialog and state(f.id) == State.OPEN:
			return f
	return null


func accept(id: StringName, by := "", day := 1) -> bool:
	return _move(id, State.NEW, State.OPEN, by, day)


## Ausgerichtet oder gefunden: Jetzt fehlt nur noch der Weg zurück.
func ready(id: StringName, by := "", day := 1) -> bool:
	return _move(id, State.OPEN, State.READY, by, day)


## Abgeschlossen. Klappt nur einmal, deshalb gibt es auch den Dank nur einmal.
func finish(id: StringName, by := "", day := 1) -> bool:
	var f := find(id)
	if f == null:
		return false
	var direct := f.goal in [FavorData.Goal.BRING, FavorData.Goal.LEND]
	return _move(id, State.OPEN if direct else State.READY, State.DONE, by, day)


func _move(id: StringName, from: State, to: State, by: String, day: int) -> bool:
	if find(id) == null or state(id) != from:
		return false
	_at[id] = {"state": to, "by": by, "day": day}
	return true


func in_state(which: Array) -> Array[FavorData]:
	return favors.filter(func(f: FavorData) -> bool: return state(f.id) in which)


## Angenommen und noch nicht belohnt.
func open_list() -> Array[FavorData]:
	return in_state([State.OPEN, State.READY])


func to_dict() -> Dictionary:
	return _at.duplicate(true)


## Ersetzt den Stand. Gefallen, die es nicht mehr gibt, fallen weg.
func load_dict(d: Variant) -> void:
	_at.clear()
	if not (d is Dictionary):
		return
	for id: Variant in d:
		var e: Variant = d[id]
		if find(StringName(id)) == null or not (e is Dictionary):
			continue
		_at[StringName(id)] = {"state": clampi(int(e.get("state", 0)), State.NEW, State.DONE), "by": String(e.get("by", "")),
			"day": int(e.get("day", 1))}
