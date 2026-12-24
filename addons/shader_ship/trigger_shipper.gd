@tool
extends EditorExportPlugin
## Nimmt das Modul für die adaptiven Trigger (addons/dualsense_triggers) in Mac-Builds mit. Sein Ordner trägt eine
## .gdignore, damit Godot es nicht von selbst lädt; deshalb sieht der Export es sonst nicht.

const HOME := "res://addons/dualsense_triggers"
const MODULE := HOME + "/dualsense_triggers.gdextension"
const LIBRARY := HOME + "/bin/libdualsense_triggers.macos.universal.dylib"


func _get_name() -> String:
	return "TriggerShip"


func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
	if not features.has("macos") or not FileAccess.file_exists(LIBRARY):
		return
	add_file(MODULE, FileAccess.get_file_as_bytes(MODULE), false)
	add_shared_object(LIBRARY, PackedStringArray(), "")
	print("TRIGGER Modul für den DualSense mitgeliefert")
