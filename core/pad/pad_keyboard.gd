class_name PadKeyboard
extends CanvasLayer
## Bildschirmtastatur fürs Gamepad: geht auf, wenn man mit dem Pad ein Textfeld anklickt.
## ✕ tippt, □ löscht, △ setzt ein Leerzeichen, L1 schaltet groß, ○ oder Options schließt.

const KEY := Vector2(62, 56)
const GAP := 8.0
const PAD := 22.0
const FOOT := 40.0
const EDGE := 24.0
const HINTS := [[JOY_BUTTON_A, "Type"], [JOY_BUTTON_X, "Delete"], [JOY_BUTTON_Y, "Space"],
	[JOY_BUTTON_LEFT_SHOULDER, "Capitals"], [JOY_BUTTON_B, "Done"]]

var field: LineEdit
var keys := PadKeys.new()
var _repeat := PadRepeat.new()
var _erase := PadRepeat.new()
var _canvas: Control


func _init() -> void:
	layer = 124
	name = "PadKeyboard"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_paint)
	add_child(_canvas)
	visible = false


func is_open() -> bool:
	return field != null and is_instance_valid(field)


func open(edit: LineEdit) -> void:
	field = edit
	keys.start(edit.text)
	edit.deselect()   # „markiert“ hieße hier: der nächste Buchstabe löscht alles
	edit.caret_column = edit.text.length()
	visible = true
	_canvas.queue_redraw()


func close() -> void:
	if is_open():
		field.release_focus()
	field = null
	visible = false


## Knopf des Pads, solange die Tastatur offen ist
func button(b: InputEventJoypadButton) -> void:
	if not b.pressed:
		return
	match b.button_index:
		JOY_BUTTON_A:
			_put(keys.type())
		JOY_BUTTON_Y:
			_put(" ")
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_LEFT_STICK:
			keys.shift = not keys.shift
		JOY_BUTTON_B, JOY_BUTTON_START:
			close()
	_canvas.queue_redraw()


func _put(c: String) -> void:
	field.insert_text_at_caret(c)
	Sfx.play("ui_click", null, -14.0, 1.15)


## Jedes Bild: Steuerkreuz und Stick wählen, □ löscht, gehalten auch weiter.
func step(dir: Vector2i, erase: bool, delta: float) -> void:
	if not is_open() or not field.is_visible_in_tree():
		close()
		return
	var go := _repeat.step(dir, delta)
	if go != Vector2i.ZERO:
		keys.move(go)
		Sfx.play("ui_hover", null, -20.0)
		_canvas.queue_redraw()
	if _erase.step(Vector2i.LEFT if erase else Vector2i.ZERO, delta) != Vector2i.ZERO:
		field.delete_char_at_caret()
		Sfx.play("ui_click", null, -16.0, 0.8)


## Unten, außer das Feld liegt selbst dort
func _box() -> Rect2:
	var cols := PadKeys.ROWS[0].length()
	var size := Vector2(cols * KEY.x + (cols - 1) * GAP + PAD * 2.0,
		PadKeys.ROWS.size() * (KEY.y + GAP) + FOOT + PAD * 2.0)
	var view := _canvas.size
	var low := is_open() and field.get_viewport() == get_viewport() \
		and field.get_global_transform_with_canvas().origin.y > view.y - size.y - EDGE * 2.0
	return Rect2(Vector2((view.x - size.x) * 0.5, EDGE if low else view.y - size.y - EDGE), size)


func _paint() -> void:
	if not is_open():
		return
	var font := UiKit.font(&"bold")
	var box := _box()
	_canvas.draw_style_box(UiKit.box(UiKit.NIGHT, 22, 3, UiKit.INK, 6), box)
	for y in PadKeys.ROWS.size():
		for x in PadKeys.ROWS[y].length():
			var here := Vector2i(x, y)
			var r := Rect2(box.position + Vector2(PAD + x * (KEY.x + GAP), PAD + y * (KEY.y + GAP)), KEY)
			var on := here == keys.at
			_canvas.draw_style_box(UiKit.box(UiKit.BUTTER if on else UiKit.PAPER, 12, 3 if on else 2, UiKit.INK), r)
			var c := keys.letter(here)
			var w := font.get_string_size(c, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			_canvas.draw_string(font, r.position + Vector2((KEY.x - w) * 0.5, KEY.y * 0.5 + 9.0), c, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiKit.INK)
	var line := " · ".join(HINTS.map(func(h: Array) -> String:
		return "%s: %s" % [PadMap.sign_of_button(h[0], InputDevice.shared().brand), tr(h[1])]))
	line = KeyText.on_dark(line)
	var wide := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	_canvas.draw_string(font, Vector2(box.get_center().x - wide * 0.5, box.end.y - PAD - 4.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.PAPER)
