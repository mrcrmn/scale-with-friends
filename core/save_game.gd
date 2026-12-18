class_name SaveGame
extends RefCounted
## Spielstände als JSON-Text unter user://saves. JSON.from_native hält alle Godot-Typen
## (StringName, int-Schlüssel, Transform3D …) ohne Verlust, der Text bleibt lesbar.

const VERSION := 1
const DIR := "user://saves"
const EXT := ".json"
const AUTO_PREFIX := "garage_"


static func encode(d: Dictionary) -> String:
	return JSON.stringify(JSON.from_native(d), "\t", true, true)


## Leeres Dictionary, wenn der Text kein gültiger Spielstand ist.
static func decode(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var raw: Variant = json.data
	# to_native meldet Fehler bei Daten ohne Typangabe, also vorher prüfen
	if not (raw is Dictionary) or (raw as Dictionary).get("type") != "Dictionary":
		return {}
	var d: Variant = JSON.to_native(raw)
	if not (d is Dictionary) or not (d as Dictionary).has("version"):
		return {}
	return d


## Erlaubt nur einfache Namen (Buchstaben, Ziffern, - und _), damit kein Pfad entsteht.
static func clean_name(n: String) -> String:
	var out := ""
	for ch in n.strip_edges():
		if ch.is_valid_identifier() or ch.is_valid_int() or ch == "-" or ch == "_":
			out += ch
	return out if out != "" else "autosave"


static func path(n: String) -> String:
	return DIR.path_join(clean_name(n) + EXT)


static func exists(n: String) -> bool:
	return FileAccess.file_exists(path(n))


static func write(n: String, d: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var data := d.duplicate()
	data.version = VERSION
	data.saved_at = Time.get_unix_time_from_system()
	# Erst in eine Hilfsdatei schreiben, damit ein Absturz den alten Stand nicht zerstört
	var tmp := path(n) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Spielstand nicht schreibbar: " + tmp)
		return false
	f.store_string(encode(data))
	f.close()
	return DirAccess.rename_absolute(tmp, path(n)) == OK


static func read(n: String) -> Dictionary:
	if not exists(n):
		return {}
	return decode(FileAccess.get_file_as_string(path(n)))


## Namen aller Spielstände, der neueste zuerst. Namen mit „_“ vorn sind Prüfstände
## (z. B. aus tools/check.sh) und tauchen hier nicht auf.
static func list() -> PackedStringArray:
	var found: Array = []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return PackedStringArray()
	for f in dir.get_files():
		if f.ends_with(EXT) and not f.begins_with("_"):
			found.append([FileAccess.get_modified_time(DIR.path_join(f)), f.trim_suffix(EXT)])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out := PackedStringArray()
	for e: Array in found:
		out.append(e[1])
	return out


## Name für einen neuen Spielstand, z. B. garage_2026-12-18_14-03-09
static func new_name() -> String:
	return AUTO_PREFIX + Time.get_datetime_string_from_system().replace("T", "_").replace(":", "-")


## Behält nur die neuesten keep automatisch benannten Spielstände (Namen mit prefix).
static func prune(keep: int, prefix := AUTO_PREFIX) -> void:
	var n := 0
	for name in list():
		if not name.begins_with(prefix):
			continue
		n += 1
		if n > keep:
			remove(name)


## Kurzinfo für das Menü: {"day", "cash", "saved_at"}; leer, wenn es den Stand nicht gibt.
static func summary(n: String) -> Dictionary:
	var d := read(n)
	if d.is_empty():
		return {}
	var s: Dictionary = d.get("summary", {})
	return {"day": int(s.get("day", 1)), "cash": float(s.get("cash", 0.0)), "saved_at": float(d.get("saved_at", 0.0))}


static func remove(n: String) -> void:
	if exists(n):
		DirAccess.remove_absolute(path(n))
