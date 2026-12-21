extends Button
## Farbknopf mit Blob-Gesicht (Menü und Kleiderschrank; UiKit.BlobButton).


func _init(color: Color, side: int, face_side: int, on_press: Callable) -> void:
	custom_minimum_size = Vector2(side, side)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var face := UiKit.BlobFace.new(color, face_side)
	face.position = Vector2.ONE * (side - face_side) / 2.0
	add_child(face)
	UiKit.juice(self, &"ui_toggle", 1.08)
	pressed.connect(on_press)


## Die gewählte Farbe liegt auf Butter mit dickem Rand, die anderen zeigen ihn nur unter der Maus.
func mark(on: bool) -> void:
	var normal := UiKit.box(UiKit.BUTTER_BG, 16, 3, UiKit.INK, 0, 0) if on \
		else UiKit.box(Color(0, 0, 0, 0), 16, 2, Color(UiKit.INK, 0.0), 0, 0)
	for st: String in ["normal", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, normal)
	add_theme_stylebox_override("hover", normal if on else UiKit.box(UiKit.CREAM, 16, 2, UiKit.SAND, 0, 0))
