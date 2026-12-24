@tool
extends EditorPlugin

const Shipper := preload("res://addons/shader_ship/shipper.gd")
const TriggerShipper := preload("res://addons/shader_ship/trigger_shipper.gd")

var _shipper: Shipper
var _triggers: TriggerShipper


func _enter_tree() -> void:
	_shipper = Shipper.new()
	add_export_plugin(_shipper)
	_triggers = TriggerShipper.new()
	add_export_plugin(_triggers)


func _exit_tree() -> void:
	remove_export_plugin(_shipper)
	remove_export_plugin(_triggers)
	_shipper = null
	_triggers = null
