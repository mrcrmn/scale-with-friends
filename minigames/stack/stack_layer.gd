class_name StackLayer
extends Resource
## Eine Lage im Turm von „Full Stack“ (data/stack/*.tres). Die id heißt wie das Modell in stack.glb.

@export var id: StringName
@export var title := ""                ## englisch, übersetzt bei der Anzeige
@export var note := ""                 ## ein Satz dazu
@export var radius := 0.42             ## m
@export var height := 0.08
@export var mass := 1.0
@export var calm := 1.0                ## so viel vom Schwanken bleibt nach dem Auflegen (Sirup klebt)
@export var weight := 10               ## wie oft sie vorkommt
@export var from_layer := 1            ## frühestens als so vielte Lage

static var _all: Array[StackLayer] = []


## Alle Lagen, nach id sortiert (auf jedem Rechner dieselbe Reihenfolge).
static func all() -> Array[StackLayer]:
	if _all.is_empty():
		for file in ResourceLoader.list_directory("res://data/stack"):
			if file.ends_with(".tres"):
				_all.append(load("res://data/stack/" + file))
		_all.sort_custom(func(a: StackLayer, b: StackLayer) -> bool: return String(a.id) < String(b.id))
	return _all


static func of(which: StringName) -> StackLayer:
	for l in all():
		if l.id == which:
			return l
	return all()[0]


static func has(which: StringName) -> bool:
	return all().any(func(l: StackLayer) -> bool: return l.id == which)


## Welche Lage in dieser Partie als n-te kommt (ab 1), auf jedem Rechner dieselbe.
static func pick(salt: int, n: int) -> StackLayer:
	var pool := all().filter(func(l: StackLayer) -> bool: return n >= l.from_layer)
	var sum := 0
	for l: StackLayer in pool:
		sum += l.weight
	var at := posmod(hash(Vector2i(salt, n * 104729)), sum)
	for l: StackLayer in pool:
		at -= l.weight
		if at < 0:
			return l
	return pool.back()
