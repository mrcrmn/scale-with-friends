@tool
extends EditorPlugin

const Shipper := preload("res://addons/shader_ship/shipper.gd")

var _shipper: Shipper


func _enter_tree() -> void:
	_shipper = Shipper.new()
	add_export_plugin(_shipper)


func _exit_tree() -> void:
	remove_export_plugin(_shipper)
	_shipper = null
