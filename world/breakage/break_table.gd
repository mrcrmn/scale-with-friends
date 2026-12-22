class_name BreakTable
extends RefCounted
## Schlägt nach, zu welcher Art (BreakKind) ein Modell gehört. Ohne Nodes.
##
##     BreakTable.find("signals.glb", &"cabinet").mode      # BreakKind.Mode.BREAKS
##     BreakTable.of_piece(&"mailbox")                      # Teil aus dem Bausatz (Kit), Datei egal

const DIR := "res://data/breakage/"
## Dateien, aus denen Kit seine Teile nimmt, spätere gehen vor
const KIT: Array[String] = ["variants.glb", "street.glb", "nature.glb", "kit.glb"]

static var _by := {}                     ## Datei → {Modell → BreakKind}
static var _kinds: Array[BreakKind] = []


static func kinds() -> Array[BreakKind]:
	if _kinds.is_empty():
		for f in ResourceLoader.list_directory(DIR):
			if f.ends_with(".tres"):
				var kind := load(DIR + f) as BreakKind
				_kinds.append(kind)
				for file: String in kind.models:
					var row: Dictionary = _by.get_or_add(file, {})
					for model in kind.models[file]:
						row[StringName(model)] = kind
	return _kinds


## Art eines Modells; null, wenn es in keiner Datei steht.
static func find(file: String, model: StringName) -> BreakKind:
	kinds()
	return (_by.get(file, {}) as Dictionary).get(model)


static func of_piece(piece: StringName) -> BreakKind:
	for file in KIT:
		var kind := find(file, piece)
		if kind:
			return kind
	return null
