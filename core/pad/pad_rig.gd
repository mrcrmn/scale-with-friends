class_name PadRig
extends Node
## Verbindet das Gamepad mit dem Spiel. Sieht jedes Ereignis zuerst (letztes Kind der Wurzel), sagt
## InputDevice, womit gespielt wird, und macht aus dem Pad, was die Spiellogik schon kennt:
## - Steuert die Maus den Blick, werden R2 und L2 zu „use“ und „aim“, L3 lässt das Rennen einrasten;
##   alles andere kommt direkt aus der InputMap (PadMap).
## - Ist die Maus frei (Menüs, Laptop, Telefon), führt der linke Stick einen Zeiger, ✕ klickt, der rechte
##   Stick rollt, das Steuerkreuz springt zum nächsten Knopf, ○ geht zurück.
## Knoten in der Gruppe AREA zeigen einen eigenen Viewport (Laptop), Knoten in BACK wollen ○ zuerst.

## pad_area() -> {} oder {view: Viewport, to_screen: Callable}; optional pad_tab(richtung)
const AREA := &"pad_area"
## pad_back() -> bool: true, wenn der Knoten selbst einen Schritt zurückgegangen ist
const BACK := &"pad_back"

const POINTER := 1050.0      ## Tempo des Zeigers bei vollem Ausschlag (Layout-Pixel je Sekunde)
const OVER_TARGET := 0.5     ## über einem Knopf langsamer, damit man ihn trifft
const ROLL := 1150.0         ## Rollen mit dem rechten Stick
const FIND_S := 0.15         ## … und so oft sucht er danach weiter, bis es dort etwas anzuklicken gibt
const SETTLE_S := 0.4        ## so lange richtet sich ein neues Fenster aus, bevor der Zeiger hineinspringt
const WALK_REST := 0.3       ## Stick so weit zurück beendet das Rennen
const WALK_REST_S := 0.12

var at := Vector2(800, 450)          ## Zeiger in Layout-Pixeln
var keyboard := PadKeyboard.new()
var _dev := InputDevice.shared()
var _use := PadLatch.new()
var _aim := PadLatch.new()
var _sprint := false
var _slack := 0.0
var _free := false                   ## Zeiger gerade aktiv?
var _held := false                   ## ✕ hält die linke Maustaste
var _cross := Vector2i.ZERO          ## gedrückte Richtung des Steuerkreuzes
var _erase := false
var _repeat := PadRepeat.new()
var _settle := 0.0
var _layer := CanvasLayer.new()
var _pointer := Control.new()


## Einmal je Programm, hinter allen anderen Kindern der Wurzel.
static func start(tree: SceneTree) -> void:
	if tree.root.get_node_or_null("PadRig") == null:
		tree.root.add_child.call_deferred(PadRig.new())


func _init() -> void:
	name = "PadRig"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -50   # Zeiger und Tasten stehen, bevor andere sie abfragen
	_layer.layer = 125
	_layer.visible = false
	_pointer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pointer.draw.connect(_draw_pointer)
	_layer.add_child(_pointer)
	add_child(_layer)
	add_child(keyboard)


func _ready() -> void:
	Input.joy_connection_changed.connect(_plugged)
	_dev.changed.connect(_switched)


func _exit_tree() -> void:
	if _dev.changed.is_connected(_switched):
		_dev.changed.disconnect(_switched)


# --- Ereignisse -----------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	_dev.note(event, Time.get_ticks_msec() / 1000.0)
	var button := event as InputEventJoypadButton
	var axis := event as InputEventJoypadMotion
	if button == null and axis == null:
		return
	if InputDevice.grabbed():
		if axis:
			_trigger(axis)
		elif button.button_index == PadMap.SPRINT and button.pressed:
			_run(not _sprint)
		return
	# Zeiger: Nur Telefon, Pause und Benutzen (schließt Laptop und Karten wie E) gehen roh weiter
	if axis:
		get_viewport().set_input_as_handled()
	elif keyboard.is_open():
		keyboard.button(button)
		_track(button)
		get_viewport().set_input_as_handled()
	elif not (button.is_action("phone") or button.is_action("pause") or button.is_action("interact")):
		_track(button)
		_menu_button(button)
		get_viewport().set_input_as_handled()


func _trigger(axis: InputEventJoypadMotion) -> void:
	if axis.axis == PadMap.TRIGGERS["use"] and _use.feed(axis.axis_value):
		_act("use", _use.down)
	elif axis.axis == PadMap.TRIGGERS["aim"] and _aim.feed(axis.axis_value):
		_act("aim", _aim.down)


## Was gehalten eine Wirkung hat
func _track(b: InputEventJoypadButton) -> void:
	var way := Vector2i.ZERO
	match b.button_index:
		JOY_BUTTON_DPAD_LEFT: way = Vector2i.LEFT
		JOY_BUTTON_DPAD_RIGHT: way = Vector2i.RIGHT
		JOY_BUTTON_DPAD_UP: way = Vector2i.UP
		JOY_BUTTON_DPAD_DOWN: way = Vector2i.DOWN
		JOY_BUTTON_X: _erase = b.pressed
	if b.pressed and way != Vector2i.ZERO:
		_cross = way
	elif way == _cross:
		_cross = Vector2i.ZERO


func _menu_button(b: InputEventJoypadButton) -> void:
	match b.button_index:
		JOY_BUTTON_A:
			_click(b.pressed)
		JOY_BUTTON_B:
			if b.pressed:
				_back()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if b.pressed:
				for n in get_tree().get_nodes_in_group(AREA):
					if n.has_method(&"pad_tab") and not (n.call(&"pad_area") as Dictionary).is_empty():
						n.call(&"pad_tab", 1 if b.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)


func _back() -> void:
	for n in get_tree().get_nodes_in_group(BACK):
		if bool(n.call(&"pad_back")):
			return
	_act("pause", true)
	_act("pause", false)


## Schickt eine Eingabe, als wäre ihre Taste gedrückt oder losgelassen worden.
func _act(action: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	e.strength = 1.0 if down else 0.0
	Input.parse_input_event(e)


func _run(on: bool) -> void:
	if on == _sprint:
		return
	_sprint = on
	_slack = 0.0
	_act("sprint", on)


## Alles loslassen, was das Pad gerade hält.
func _let_go() -> void:
	if _use.down:
		_use.down = false
		_act("use", false)
	if _aim.down:
		_aim.down = false
		_act("aim", false)
	_run(false)
	_cross = Vector2i.ZERO
	_erase = false


# --- Jedes Bild -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	var free := _dev.pad and not InputDevice.grabbed()
	if free != _free:
		_set_free(free)
	if not free:
		if _sprint:
			_slack = _slack + delta if _dev.left_stick().length() < WALK_REST else 0.0
			if _slack > WALK_REST_S:
				_run(false)
		return
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and Args.screenshot_path == "":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if keyboard.is_open():
		var way := _cross if _cross != Vector2i.ZERO else PadRepeat.of_stick(_dev.left_stick())
		keyboard.step(way, _erase, delta)
		return
	if _settle > 0.0:
		_settle -= delta
		if _settle <= 0.0 and not _first_target():
			_settle = FIND_S      # die Kamera fährt noch zum Laptop
	var move := PadLook.shape(_dev.left_stick())
	if move != Vector2.ZERO:
		_settle = 0.0
		var slow := OVER_TARGET if not _held and PadTargets.clickable(_hovered()) else 1.0
		_move(at + move * POINTER * slow * delta)
	var roll := PadLook.shape(_dev.right_stick())
	if roll != Vector2.ZERO:
		var pan := InputEventPanGesture.new()
		pan.delta = roll * ROLL * delta
		_send(pan)
	for z: Array in [[_use, JOY_AXIS_TRIGGER_RIGHT, 2.0], [_aim, JOY_AXIS_TRIGGER_LEFT, 0.5]]:
		if (z[0] as PadLatch).feed(_dev.trigger(z[1])) and z[0].down:
			var pinch := InputEventMagnifyGesture.new()
			pinch.factor = z[2]
			_send(pinch)
	var go := _repeat.step(_cross, delta)
	if go != Vector2i.ZERO:
		_jump(go)
	_pointer.queue_redraw()


func _set_free(on: bool) -> void:
	_free = on
	_layer.visible = on
	if on:
		_let_go()
		_settle = SETTLE_S
		get_tree().root.notification(NOTIFICATION_VP_MOUSE_ENTER)   # auch wenn die echte Maus woanders steht
		_move(at)
		return
	if _held:
		_click(false)
	keyboard.close()
	_use.down = false
	_aim.down = false
	_cross = Vector2i.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Zeiger ---------------------------------------------------------------------------------

func _move(to: Vector2) -> void:
	var view := get_tree().root.get_visible_rect()
	to = to.clamp(view.position, view.end - Vector2.ONE)
	var m := InputEventMouseMotion.new()
	m.relative = get_tree().root.get_final_transform().basis_xform(to - at)
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if _held else 0
	at = to
	_send(m)


func _click(down: bool) -> void:
	if down == _held:
		return
	_settle = 0.0
	_held = down
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.factor = 1.0
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	_send(e)
	if not down:
		_maybe_type.call_deferred()


## Schickt ein Ereignis an die Stelle des Zeigers, in Fensterpixeln wie von der echten Maus.
func _send(e: InputEventWithModifiers) -> void:
	var p := get_tree().root.get_final_transform() * at
	e.device = InputDevice.OWN
	e.set(&"position", p)
	if e is InputEventMouse:
		(e as InputEventMouse).global_position = p
	Input.parse_input_event(e)


## Hat der Klick ein Textfeld getroffen? Dann die Bildschirmtastatur zeigen.
func _maybe_type() -> void:
	await get_tree().process_frame
	if not _free or keyboard.is_open():
		return
	for v in _views():
		var edit := (v.view as Viewport).gui_get_focus_owner() as LineEdit
		if edit and edit.editable:
			keyboard.open(edit)
			return


## Bildschirm und alles, was gerade einen eigenen zeigt
func _views() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n in get_tree().get_nodes_in_group(AREA):
		var a: Dictionary = n.call(&"pad_area")
		if not a.is_empty():
			out.append(a)
	out.append({"view": get_tree().root, "to_screen": Callable()})
	return out


func _hovered() -> Control:
	for v in _views():
		var c := (v.view as Viewport).gui_get_hovered_control()
		if c:
			return c
	return null


func _targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v in _views():
		out.append_array(PadTargets.collect(v.view, v.to_screen))
	return out


## Neues Fenster: Zeiger auf den größten Knopf der obersten Ebene, unter gleich großen auf den ersten.
func _first_target() -> bool:
	var best: Dictionary = {}
	for t in _targets():
		if t.seen and (best.is_empty() or t.layer > best.layer
				or t.layer == best.layer and (t.rect as Rect2).get_area() > (best.rect as Rect2).get_area() * 1.1):
			best = t
	if not best.is_empty():
		_move(best.spot)
	return not best.is_empty()


func _jump(dir: Vector2i) -> void:
	if _settle > 0.0 and not PadTargets.clickable(_hovered()):
		_settle = 0.0
		_first_target()   # der erste Druck zeigt nur, wo man ist
		return
	_settle = 0.0
	var list := _targets()
	var from := Rect2(at - Vector2.ONE, Vector2.ONE * 2.0)
	var here: Control = null
	for t in list:
		# Das kleinste Ziel unter dem Zeiger: ein Knopf in einer anklickbaren Karte geht vor
		if t.seen and (t.rect as Rect2).has_point(at) and (here == null or (t.rect as Rect2).get_area() < from.get_area()):
			from = t.rect
			here = t.control
	if here is Slider and dir.y == 0:
		_slide(here as Slider, dir.x)
		return
	var others := list.filter(func(t: Dictionary) -> bool: return t.control != here)
	var rects: Array[Rect2] = []
	for t: Dictionary in others:
		rects.append(t.rect)
	var i := PadNav.pick(from, dir, rects)
	if i < 0:
		return
	var goal: Dictionary = others[i]
	var c: Control = goal.control
	if not goal.seen:
		PadTargets.reveal(c)
		await get_tree().process_frame
		if not is_instance_valid(c):
			return
		for t in _targets():
			if t.control == c:
				goal = t
	_move(goal.spot)


## Regler mit dem Steuerkreuz verstellen, in Schritten von mindestens einem Zwanzigstel
func _slide(s: Slider, dir: int) -> void:
	var step := maxf(s.step, (s.max_value - s.min_value) / 20.0)
	s.drag_started.emit()
	s.value += step * dir
	s.drag_ended.emit(true)
	for t in _targets():
		if t.control == s:
			_move(t.spot)   # der Zeiger bleibt am Griff


func _draw_pointer() -> void:
	if keyboard.is_open():
		return
	var over := PadTargets.clickable(_hovered())
	var r := 8.0 if _held else 11.0
	_pointer.draw_circle(at + Vector2(0, 2), r + 2.0, Color(UiKit.INK, 0.35))
	_pointer.draw_circle(at, r + 1.5, UiKit.INK)
	_pointer.draw_circle(at, r - 1.5, UiKit.BUTTER if over else UiKit.PAPER)
	_pointer.draw_circle(at, 3.0, UiKit.INK)


# --- Gerät ----------------------------------------------------------------------------------

func _switched() -> void:
	if not _dev.pad:
		_let_go()
	KeyText.refresh(get_tree())


func _plugged(device: int, on: bool) -> void:
	if on:
		_toast(tr("Controller connected"))
	elif _dev.unplug(device):
		_toast(tr("Controller disconnected"))
		var w := _world()
		# Wer gerade läuft oder fährt, bekommt eine Pause statt eines Blobs, der weiterrennt
		if w and w.has_method(&"open_pause") and InputDevice.grabbed() and is_instance_valid(w.local_blob) and w.local_blob.input_enabled:
			w.open_pause()


func _world() -> Node:
	return get_tree().get_first_node_in_group("world")


func _toast(text: String) -> void:
	var w := _world()
	if w and w.get("hud"):
		w.hud.toast(text, UiKit.MINT)
