class_name WheelScroll
extends ScrollContainer
## Rollbereich mit gleichmäßigem Mausrad. Godot rollt je Raste um ein Achtel der Seite, mal der
## Beschleunigung des Systems ohne Grenze: Schnell gedreht war eine App mit wenigen Rasten durch.
## Hier zählt eine feste Strecke, und ein einzelnes Ereignis bringt nie mehr als eine Raste.
## Werkzeuge für weiches Rollen (z. B. Mos) schicken je Raste viele kleine Ereignisse; deren
## Bruchteile werden aufgehoben, damit nichts verloren geht.

const NOTCH := 40.0        ## Strecke je Raste in Layout-Pixeln (etwa zwei Textzeilen)

var _rest := 0.0


## Strecke für ein Mausrad-Ereignis; factor ist die Stärke, die das System meldet.
static func way(factor: float) -> float:
	return NOTCH * clampf(factor, 0.0, 1.0)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or vertical_scroll_mode == SCROLL_MODE_DISABLED:
		return
	var dir := 0.0
	if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		dir = 1.0
	elif mb.button_index == MOUSE_BUTTON_WHEEL_UP:
		dir = -1.0
	if dir == 0.0 or mb.shift_pressed or mb.ctrl_pressed:
		return
	if signf(_rest) != dir:
		_rest = 0.0
	_rest += dir * way(mb.factor)
	var whole := int(_rest)
	_rest -= whole
	scroll_vertical += whole
	accept_event()
