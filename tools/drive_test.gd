extends SceneTree
## Startet die Messfahrt (tools/drive_run.gd, dort steht auch der Aufruf). Der Umweg ist nötig, weil
## Van und Gegenstände die Autoloads brauchen, und die gibt es erst nach dem Start-Skript.


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	root.add_child((load("res://tools/drive_run.gd") as GDScript).new())
