class_name CardOverlay
extends CanvasLayer
## Karte über dem laufenden Spiel (Freunde einladen, Kleiderschrank): Kopf mit Icon, Titel und
## Unterzeile, darunter der Inhalt der Unterklasse. Solange sie offen ist, steht der eigene Blob
## still und die Maus ist frei.

signal closed

var blob: Blob
## Maus beim Schließen wieder einfangen?
var _recapture := true


func _init(who: Blob, node_name: String) -> void:
	blob = who
	layer = 6
	name = node_name


## Baut Karte und Kopf, gibt die Spalte für den Inhalt zurück. preset bestimmt, wo die Karte sitzt;
## sie wächst von ihrer Mitte aus nach oben und unten.
func _build_card(preset: Control.LayoutPreset, edge: int, width: int, icon: String, color: Color, title: String, sub: String) -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	var card := UiKit.panel(UiKit.PAPER, 26, 8, 22)
	card.custom_minimum_size.x = width
	card.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, edge)
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	if preset == Control.PRESET_CENTER:
		card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root.add_child(card)
	var v := UiKit.vbox(12, [
		UiKit.hbox(12, [UiKit.icon_tile(icon, color, 44),
			UiKit.expand(UiKit.vbox(2, [UiKit.title(title, 24), UiKit.para(sub, 14)]))]),
		UiKit.rule()])
	card.add_child(v)
	return v


## Kleine Zeile am Fuß, mit welcher Taste es zurückgeht
func _hint(text: String) -> Label:
	var l := KeyText.follow(UiKit.para("", 13), text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func open() -> void:
	if is_instance_valid(blob):
		blob.input_enabled = false
		blob.capture_mouse(false)
	Sfx.play("ui_open", null, -6.0)


func close() -> void:
	if is_queued_for_deletion():
		return
	Sfx.play("ui_close", null, -6.0)
	if is_instance_valid(blob):
		blob.input_enabled = true
		if _recapture:
			blob.capture_mouse(true)
	closed.emit()
	queue_free()


## Schließt dieses Ereignis die Karte?
func _closes(event: InputEvent) -> bool:
	return event.is_action_pressed("pause")


func _input(event: InputEvent) -> void:
	if _closes(event):
		close()
		get_viewport().set_input_as_handled()


## Hinweis im HUD der laufenden Welt
func _toast(text: String) -> void:
	var w := blob.get_tree().get_first_node_in_group("world") if is_instance_valid(blob) else null
	if w and w.get("hud"):
		w.hud.toast(text, Palette.WHITE)
