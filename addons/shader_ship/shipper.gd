@tool
extends EditorExportPlugin
## Legt die übersetzten Shader eines Probelaufs ins Paket. Godot sucht sie dort, wenn der eigene
## Zwischenspeicher des Spielers noch leer ist (derselbe Ort, den auch der Shader-Baker füllt).
## Gefunden wird jeder Shader über die Prüfsumme seines Quelltexts: Veraltete Dateien schaden nicht,
## sie bleiben nur ungenutzt. Den Ordner füllt tools/export_windows.sh.

const FROM := "res://build/shader_cache"
const TO := "res://.godot/shader_cache"


func _get_name() -> String:
	return "ShaderShip"


func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
	if not features.has("windows"):
		return
	var count := _ship("")
	if count > 0:
		print("SHADER %d übersetzte Shader mitgeliefert" % count)


## Nimmt alle Dateien unter FROM/sub mit und sagt, wie viele es waren.
func _ship(sub: String) -> int:
	var dir := DirAccess.open(FROM.path_join(sub))
	if dir == null:
		return 0
	var count := 0
	for file in dir.get_files():
		if file.ends_with(".cache"):
			add_file(TO.path_join(sub).path_join(file), FileAccess.get_file_as_bytes(FROM.path_join(sub).path_join(file)), false)
			count += 1
	for next in dir.get_directories():
		count += _ship(sub.path_join(next))
	return count
