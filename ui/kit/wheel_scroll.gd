class_name WheelScroll
extends ScrollContainer
## Rollbereich mit gleichmäßigem Mausrad und Trackpad. Godot rollt je Raste um ein Achtel der Seite, mal der
## Beschleunigung des Systems ohne Grenze: Schnell gedreht war eine App mit wenigen Rasten durch.
## Hier zählt eine feste Strecke, und ein einzelnes Ereignis bringt nie mehr als eine Raste.
## Trackpads unter Windows und Werkzeuge für weiches Rollen (z. B. Mos) schicken je Raste viele kleine
## Ereignisse; deren Bruchteile werden aufgehoben, damit nichts verloren geht. Auf dem Mac kommen Trackpads
## als Geste (InputEventPanGesture): Der Inhalt folgt den Fingern gedämpft, und schnelle Wische rollen weich
## begrenzt, denn die Beschleunigung und das Auslaufen des Macs stecken schon in den Ereignissen.
## Waagerecht geht dasselbe, sobald horizontal_scroll_mode es erlaubt (auch Umschalt und Mausrad).

const NOTCH := 40.0        ## Strecke je Raste in Layout-Pixeln (etwa zwei Textzeilen)
## Strecke je Einheit einer Geste: Der Mac meldet 0,03 je Punkt Fingerweg, der Inhalt läuft also etwa halb so
## weit wie in anderen Programmen. 36 wäre 1 : 1, das war auf dem Laptop im Spiel viel zu schnell.
## Godot 4.8 stellt jede Geste des Systems zweimal zu, das ist hier schon eingerechnet.
const GESTURE := 18.0

var _rest := Vector2.ZERO


## Strecke für ein Mausrad-Ereignis; factor ist die Stärke, die das System meldet.
static func way(factor: float) -> float:
	return NOTCH * clampf(factor, 0.0, 1.0)


## Strecke für eine Geste: Langsam geführt folgt sie den Fingern, je schneller, desto stärker gebremst.
## Ein einzelnes Ereignis bleibt immer unter einer Raste.
static func glide(delta: Vector2) -> Vector2:
	var move := delta * GESTURE
	return move / (1.0 + move.length() / NOTCH)


## Strecke, um die ein Ereignis rollt (x nach rechts, y nach unten); ZERO = kein Rollen.
static func move_of(event: InputEvent) -> Vector2:
	var pan := event as InputEventPanGesture
	if pan:
		return pan.delta if pan.device == InputDevice.OWN else glide(pan.delta)   # vom Stick: schon in Pixeln
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.ctrl_pressed:
		return Vector2.ZERO
	var w := way(mb.factor)
	match mb.button_index:
		MOUSE_BUTTON_WHEEL_DOWN:
			return Vector2(w, 0.0) if mb.shift_pressed else Vector2(0.0, w)
		MOUSE_BUTTON_WHEEL_UP:
			return Vector2(-w, 0.0) if mb.shift_pressed else Vector2(0.0, -w)
		MOUSE_BUTTON_WHEEL_RIGHT:
			return Vector2(w, 0.0)
		MOUSE_BUTTON_WHEEL_LEFT:
			return Vector2(-w, 0.0)
	return Vector2.ZERO


func _gui_input(event: InputEvent) -> void:
	var move := move_of(event)
	if horizontal_scroll_mode == SCROLL_MODE_DISABLED:
		move.x = 0.0
	if vertical_scroll_mode == SCROLL_MODE_DISABLED:
		move.y = 0.0
	if move == Vector2.ZERO:
		return
	# Nie mehr als eine Seite auf einmal, und eine neue Richtung wirkt sofort
	move = move.clamp(-size, size)
	for i in 2:
		if move[i] != 0.0 and signf(_rest[i]) != signf(move[i]):
			_rest[i] = 0.0
	_rest += move
	var whole := Vector2i(_rest)
	_rest -= Vector2(whole)
	scroll_horizontal += whole.x
	scroll_vertical += whole.y
	accept_event()
