extends SceneTree
## Prüfbilder für die Griffe: geht alle Gegenstände aus ItemDB durch und speichert Übersichten
## (gezeichnet von grip_sheet.gd). „hand“: Ich-Ansicht, Außenansicht von zwei Seiten, Nahaufnahme
## der Finger; „load“: große Lasten; „pose“: Laufen, Springen, Sitzen, Maske … Braucht ein Fenster:
##   $GODOT --path . -s tools/grip_review.gd -- <ordner> [hand|load|pose] [id,id,…]


func _initialize() -> void:
	root.get_node("Args").no_steam = true   # läuft vor dem Start der Autoloads: Steam bleibt aus
	_start.call_deferred()


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("Ordner fehlt: … -- <ordner> [hand|load|pose] [id,id,…]")
		quit(1)
		return
	# Erst jetzt laden, vorher kennt Godot die Autoloads nicht
	var sheet: Node = load("res://tools/grip_sheet.gd").new()
	sheet.folder = args[0]
	sheet.what = args[1] if args.size() > 1 else "hand"
	sheet.only = args[2].split(",") if args.size() > 2 else PackedStringArray()
	root.add_child(sheet)
