class_name ItemDB
## Lädt alle Gegenstände aus data/tools, data/hardware, data/items und data/devices nach ihrer id.

const DIRS := ["res://data/tools", "res://data/hardware", "res://data/items", "res://data/devices", "res://data/fish"]

static var _items := {}


static func get_item(id: StringName) -> ItemData:
	_ensure()
	return _items.get(StringName(id))


static func all() -> Array:
	_ensure()
	return _items.values()


static func _ensure() -> void:
	if not _items.is_empty():
		return
	for dir: String in DIRS:
		for f in DirAccess.get_files_at(dir):
			var file := f.trim_suffix(".remap")
			if not file.ends_with(".tres"):
				continue
			var res := load(dir.path_join(file)) as ItemData
			if res and res.id != &"":
				_items[res.id] = res
