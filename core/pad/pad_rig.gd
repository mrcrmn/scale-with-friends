class_name PadRig
extends Node
## Verbindet das Gamepad mit dem Spiel. Sieht jedes Ereignis zuerst (letztes Kind der Wurzel), sagt
## InputDevice, womit gespielt wird, und macht aus dem Pad, was die Spiellogik schon kennt:
## - Steuert die Maus den Blick, schickt es, was an den Schultertasten hängt, und lässt das Rennen
##   einrasten; alles andere kommt direkt aus der InputMap (PadMap, KeyBinds).
## - Ist die Maus frei (Menüs, Laptop, Telefon), ist immer genau ein Knopf ausgewählt und trägt einen Rahmen.
##   Steuerkreuz und linker Stick wählen den nächsten, ✕ drückt ihn, ○ geht zurück, L1/R1 wechselt Reiter
##   und Apps, der rechte Stick rollt. Diese Knöpfe liegen fest, egal was im Spiel darauf liegt.
## Für die Oberfläche ist die Auswahl eine unsichtbare Maus, die auf dem Knopf steht.
## Knoten in der Gruppe AREA zeigen einen eigenen Viewport (Laptop), Knoten in BACK wollen ○ zuerst, Knoten
## in TABS haben Reiter. Ein Knopf mit dem Merkmal FIRST ist in einem neuen Fenster zuerst ausgewählt.

## pad_area() -> {} oder {view: Viewport, to_screen: Callable}
const AREA := &"pad_area"
## pad_back() -> bool: true, wenn der Knoten selbst einen Schritt zurückgegangen ist
const BACK := &"pad_back"
## pad_tab(richtung) -> bool: true, wenn der Knoten den Reiter gewechselt hat
const TABS := &"pad_tabs"
const FIRST := &"pad_first"

const ROLL := 1500.0         ## Rollen mit dem rechten Stick (Pixel je Sekunde)
const STRIDE := 170.0        ## so weit rollt das Steuerkreuz, wenn dort kein Knopf mehr kommt
const FIND_S := 0.15         ## so oft sucht er weiter, bis es etwas auszuwählen gibt
const SETTLE_S := 0.3        ## so lange richtet sich ein neues Fenster aus, bevor ein Knopf ausgewählt wird
const WATCH_S := 0.1         ## so oft schaut er, ob etwas die Auswahl verdeckt
const WALK_REST := 0.3       ## Stick so weit zurück beendet das Rennen
const WALK_REST_S := 0.12

## Aufnahme einer neuen Taste: bekommt jedes Ereignis außer Mausbewegungen, sonst niemand
static var catch := Callable()
## Ein Fenster nimmt die Knöpfe des Pads selbst (TriggerLab): Solange ruhen Auswahl und Übersetzung
static var raw := false

var at := Vector2(800, 450)          ## Stelle der unsichtbaren Maus in Layout-Pixeln
var keyboard := PadKeyboard.new()
var _dev := InputDevice.shared()
var _latch := {JOY_AXIS_TRIGGER_LEFT: PadLatch.new(), JOY_AXIS_TRIGGER_RIGHT: PadLatch.new()}
var _down := {}                      ## Eingaben, die eine Schultertaste gerade hält
static var can_run := true     ## im Van nicht: L3 hupt dort, und nach dem Aussteigen soll niemand losrennen
var _sprint := false
var _slack := 0.0
var _free := false                   ## Auswahl gerade aktiv?
var _held := false                   ## ✕ hält die linke Maustaste
var _cross := Vector2i.ZERO          ## gedrückte Richtung des Steuerkreuzes
var _erase := false
var _repeat := PadRepeat.new()
var _settle := 0.0
var _watch := 0.0
var _sel: Control                    ## ausgewählt
var _sel_in := {}                    ## und sein Viewport: {view, to_screen}
var _sel_layer := 0
var _over: Control                   ## liegt über der Auswahl, stört aber nicht
var _on_map := false                 ## die Auswahl ist eine Karte
var _last := {}                      ## Ebene → WeakRef: dort stand die Auswahl zuletzt
var _layer := CanvasLayer.new()
var _frame := PadFrame.new()


## Einmal je Programm, hinter allen anderen Kindern der Wurzel.
static func start(tree: SceneTree) -> void:
	if tree.root.get_node_or_null("PadRig") == null:
		tree.root.add_child.call_deferred(PadRig.new())


func _init() -> void:
	name = "PadRig"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -50   # Auswahl und Tasten stehen, bevor andere sie abfragen
	_layer.layer = 123       # unter der Bildschirmtastatur
	_layer.visible = false
	_layer.add_child(_frame)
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
	if catch.is_valid() and not event is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		catch.call(event)
		return
	var button := event as InputEventJoypadButton
	var axis := event as InputEventJoypadMotion
	if raw or button == null and axis == null:
		return
	if InputDevice.grabbed():
		if axis:
			_trigger(axis)
		elif button.pressed and can_run and "b%d" % button.button_index in PadMap.inputs_of("sprint"):
			_run(not _sprint)
		return
	if axis:
		get_viewport().set_input_as_handled()
	elif keyboard.is_open():
		keyboard.button(button)
		_track(button)
		get_viewport().set_input_as_handled()
	elif _menu_button(button):
		get_viewport().set_input_as_handled()


func _trigger(axis: InputEventJoypadMotion) -> void:
	var latch: PadLatch = _latch.get(axis.axis)
	if latch == null or not latch.feed(axis.axis_value):
		return
	for action in PadMap.on_trigger(axis.axis):
		if action == "sprint":
			if latch.down and can_run:
				_run(not _sprint)
			continue
		if latch.down:
			_down[action] = true
		else:
			_down.erase(action)
		_act(action, latch.down)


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


## Knopf in einem Menü. false = geht roh weiter: Telefon, Pause und Benutzen (schließt Laptop und Karten wie E).
## Alles Übrige hat hier nichts zu tun, auch wenn im Spiel etwas darauf liegt.
func _menu_button(b: InputEventJoypadButton) -> bool:
	match b.button_index:
		JOY_BUTTON_A:
			_click(b.pressed)
		JOY_BUTTON_B:
			if b.pressed:
				_back()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if b.pressed:
				_tab(1 if b.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN:
			_track(b)
		_:
			var fixed: String = PadMap.MENU_ACTIONS.get(b.button_index, "")
			if fixed != "" and b.is_action(fixed):
				return false
			if fixed != "":
				_act(fixed, b.pressed)   # im Spiel umgelegt, im Menü nicht
	return true


func _tab(dir: int) -> void:
	var was := selected()
	var on_bar := was != null and was.has_meta(FIRST)
	for n in get_tree().get_nodes_in_group(TABS):
		if bool(n.call(&"pad_tab", dir)):
			break
	# Stand die Auswahl im Inhalt, sucht _follow() den nächsten Knopf der neuen Seite; stand sie auf der
	# Leiste, wandert sie mit.
	await get_tree().process_frame
	await get_tree().process_frame
	if _free and (on_bar or is_instance_valid(was) and was == selected()):
		for t in _targets():
			if t.seen and t.layer == _sel_layer and (t.control as Control).has_meta(FIRST):
				_choose(t)
				return


func _back() -> void:
	for n in get_tree().get_nodes_in_group(BACK):
		if bool(n.call(&"pad_back")):
			return
	_act("pause", true)
	_act("pause", false)


## Schickt eine Eingabe, als wäre ihre Taste gedrückt oder losgelassen worden.
func _act(action: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.device = InputDevice.OWN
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
	for latch: PadLatch in _latch.values():
		latch.down = false
	for action: String in _down:
		_act(action, false)
	_down.clear()
	_run(false)
	_cross = Vector2i.ZERO
	_erase = false


# --- Jedes Bild -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	if raw:
		TriggerFeel.forget()     # die Demo schickt selbst
	else:
		TriggerFeel.flush(_dev.pad and _dev.brand == PadMap.PLAYSTATION and InputDevice.grabbed(), Time.get_ticks_msec())
	var free := _dev.pad and not InputDevice.grabbed()
	if free != _free:
		_set_free(free)
	if not free:
		if _sprint:
			_slack = _slack + delta if _dev.left_stick().length() < WALK_REST else 0.0
			if _slack > WALK_REST_S or not can_run:
				_run(false)
		return
	if Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and Args.screenshot_path == "":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_layer.visible = not raw
	if raw or catch.is_valid():
		_cross = Vector2i.ZERO
		return
	var way := _cross if _cross != Vector2i.ZERO else PadRepeat.of_stick(_dev.left_stick())
	if keyboard.is_open():
		keyboard.step(way, _erase, delta)
		_frame.visible = false
		return
	if _settle > 0.0:
		_settle -= delta
		if _settle <= 0.0 and not _first_target():
			_settle = FIND_S      # die Kamera fährt noch zum Laptop
	else:
		_follow(delta)
	var roll := PadLook.shape(_dev.right_stick())
	if roll != Vector2.ZERO:
		_roll(roll * ROLL * delta, Vector2i.ZERO, _page_spot(roll))
	for z: Array in [[JOY_AXIS_TRIGGER_RIGHT, 2.0], [JOY_AXIS_TRIGGER_LEFT, 0.5]]:
		var latch: PadLatch = _latch[z[0]]
		if latch.feed(_dev.trigger(z[0])) and latch.down:
			var pinch := InputEventMagnifyGesture.new()
			pinch.factor = z[1]
			_send(pinch, _roll_spot())
	var go := _repeat.step(way, delta)
	if go != Vector2i.ZERO:
		_jump(go)
	_frame.pressed = _held
	_frame.step(delta)


func _set_free(on: bool) -> void:
	_free = on
	_layer.visible = on
	_sel = null
	_last.clear()
	_frame.visible = false
	if on:
		_let_go()
		_settle = SETTLE_S
		get_tree().root.notification(NOTIFICATION_VP_MOUSE_ENTER)   # auch wenn die echte Maus woanders steht
		_move(at)
		return
	if _held:
		_click(false)
	keyboard.close()
	for latch: PadLatch in _latch.values():
		latch.down = false
	_cross = Vector2i.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Auswahl --------------------------------------------------------------------------------

## Wählt dieses Element aus. false, wenn es gerade nicht zu sehen oder gesperrt ist.
func select(c: Control) -> bool:
	for t in _targets():
		if t.control == c:
			_choose(t)
			return true
	return false


func selected() -> Control:
	return _sel if is_instance_valid(_sel) else null


func _choose(t: Dictionary) -> void:
	_settle = 0.0
	_watch = 0.0
	_over = null
	_sel = t.control
	_sel_in = {"view": t.view, "to_screen": t.to_screen}
	_sel_layer = t.layer
	_on_map = _sel.has_method(&"pan")
	_last[_sel_layer] = weakref(_sel)
	_frame.show_at(t.rect)
	_move(t.spot)


## Die Auswahl bleibt an ihrem Knopf, auch wenn er rollt oder die Seite sich neu ordnet. Ist er weg oder
## verdeckt, wird neu gewählt.
func _follow(delta: float) -> void:
	if not is_instance_valid(_sel) or not _sel.is_inside_tree() or not PadTargets.clickable(_sel) or not is_instance_valid(_sel_in.view):
		_choose_again()
		return
	var now := PadTargets.locate(_sel, _sel_in.view, _sel_in.to_screen)
	if not now.seen:
		# Herausgerollt: Der Rahmen verschwindet, das Steuerkreuz findet wieder hinein (_rejoin)
		if _sel.is_visible_in_tree() and PadTargets.scroller_of(_sel):
			_frame.visible = false
		else:
			_choose_again()
		return
	_frame.show_at(now.rect)
	_watch += delta
	if (now.spot as Vector2).distance_to(at) > 1.0:
		_move(now.spot)
	elif _watch > WATCH_S:
		_watch = 0.0
		var h := _hovered()
		if h and h != _over and h != _sel and not _sel.is_ancestor_of(h) and not h.is_ancestor_of(_sel):
			var was := _sel
			_choose_again()
			if _sel == was:
				_over = h
		_move(at)      # die Oberfläche merkt erst an einer Bewegung, dass etwas darüberliegt


## Neue Auswahl: in einem neuen Fenster sein erster Knopf, nach dem Schließen der von vorher, sonst der
## nächste an der alten Stelle.
func _choose_again() -> void:
	var list := _targets().filter(func(t: Dictionary) -> bool: return t.seen)
	if list.is_empty():
		_sel = null
		_frame.visible = false
		_settle = FIND_S
		return
	var top: int = list.map(func(t: Dictionary) -> int: return t.layer).max()
	list = list.filter(func(t: Dictionary) -> bool: return t.layer == top)
	if top != _sel_layer or _sel_in.is_empty():
		var before: Variant = (_last[top] as WeakRef).get_ref() if _last.has(top) else null
		for t: Dictionary in list:
			if before and t.control == before:
				_choose(t)
				return
		_first_target()
		return
	if _on_map:              # Karte neu gebaut oder kleiner geworden: Der Stick soll weiter sie bewegen
		for t: Dictionary in list:
			if (t.control as Control).has_method(&"pan"):
				_choose(t)
				return
	var best: Dictionary = list[0]
	for t: Dictionary in list:
		if _away(t.rect) < _away(best.rect):
			best = t
	_choose(best)


## Abstand der alten Stelle von diesem Rechteck
func _away(r: Rect2) -> float:
	return at.distance_to(at.clamp(r.position, r.end)) + at.distance_to(r.get_center()) * 0.01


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
		for t in PadTargets.collect(v.view, v.to_screen):
			t.merge(v)
			out.append(t)
	return out


## Neues Fenster: in der obersten Ebene der Knopf mit FIRST, sonst der größte, unter gleich großen der erste.
func _first_target() -> bool:
	var best: Dictionary = {}
	for t in _targets():
		if t.seen and (best.is_empty() or _before(t, best)):
			best = t
	if not best.is_empty():
		_choose(best)
	return not best.is_empty()


static func _before(a: Dictionary, b: Dictionary) -> bool:
	if a.layer != b.layer:
		return a.layer > b.layer
	var first := (a.control as Control).has_meta(FIRST)
	if first != (b.control as Control).has_meta(FIRST):
		return first
	return (a.rect as Rect2).get_area() > (b.rect as Rect2).get_area() * 1.1


func _jump(dir: Vector2i) -> void:
	if selected() == null:
		_settle = 0.0
		_first_target()   # der erste Druck zeigt nur, wo man ist
		return
	if not _frame.visible:
		_rejoin(dir)
		return
	if _sel is Slider and dir.y == 0:
		_slide(_sel as Slider, dir.x)
		return
	var list := _targets()
	var from := _frame.goal
	var others := list.filter(func(t: Dictionary) -> bool: return t.control != _sel)
	var rects: Array[Rect2] = []
	for t: Dictionary in others:
		rects.append(t.rect)
	var i := PadNav.pick(from, dir, rects)
	# In dieser Richtung kein Knopf mehr auf der Seite, aber noch Text: erst weiterrollen
	var page := PadTargets.scroller_of(_sel) as ScrollContainer
	var more := dir.y != 0 and page != null and PadTargets.can_scroll(page, dir)
	if i < 0 or more and not page.is_ancestor_of(others[i].control):
		_roll(Vector2(dir) * STRIDE, dir)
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
	Sfx.play("ui_tab", null, -20.0)
	_choose(goal)


## Die Auswahl ist aus dem Bild gerollt: Abwärts geht es beim obersten sichtbaren Knopf der Seite weiter,
## aufwärts beim untersten. Steht dort nur Text, rollt es weiter.
func _rejoin(dir: Vector2i) -> void:
	var page := PadTargets.scroller_of(_sel)
	var best: Dictionary = {}
	for t in _targets():
		if not t.seen or page == null or not page.is_ancestor_of(t.control):
			continue
		var y: float = (t.rect as Rect2).position.y * (dir.y if dir.y != 0 else 1)
		if best.is_empty() or y < (best.rect as Rect2).position.y * (dir.y if dir.y != 0 else 1):
			best = t
	if not best.is_empty():
		_choose(best)
	elif dir.y != 0 and page and PadTargets.can_scroll(page, dir):
		_roll(Vector2(dir) * STRIDE, dir)
	else:
		_choose_again()


## Regler mit dem Steuerkreuz verstellen, in Schritten von mindestens einem Zwanzigstel
func _slide(s: Slider, dir: int) -> void:
	var step := maxf(s.step, (s.max_value - s.min_value) / 20.0)
	s.drag_started.emit()
	s.value += step * dir
	s.drag_ended.emit(true)


func _roll(by: Vector2, dir := Vector2i.ZERO, spot := Vector2.INF) -> void:
	var pan := InputEventPanGesture.new()
	pan.delta = by
	_send(pan, spot if spot.is_finite() else _roll_spot(dir))


## Der rechte Stick rollt die Seite, in der die Auswahl steht. Steht sie auf einer Leiste (Apps im Laptop,
## Reiter) oder in etwas, das nur quer rollt, ist der größte Rollbereich gemeint.
func _page_spot(roll: Vector2) -> Vector2:
	var across := absf(roll.x) > absf(roll.y)
	var page := PadTargets.page_of(selected(), across)
	if page:
		return at
	for v in _views():
		for c in PadTargets.scrollers(v.view):
			if PadTargets.is_page(c, across):
				return _middle(c, v.to_screen)
	return _roll_spot()


## Wo gerollt wird: um die Auswahl herum, sonst im größten Rollbereich oder in der größten Karte davor.
func _roll_spot(dir := Vector2i.ZERO) -> Vector2:
	var around := PadTargets.scroller_of(_sel) if selected() else null
	if around and PadTargets.can_scroll(around, dir):
		return at
	for v in _views():
		var found := PadTargets.scrollers(v.view, dir)
		if not found.is_empty():
			return _middle(found[0], v.to_screen)
	return at


static func _middle(c: Control, to_screen: Callable) -> Vector2:
	var mid := c.get_global_transform_with_canvas() * (c.size * 0.5)
	return to_screen.call(mid) if to_screen.is_valid() else mid


# --- Unsichtbare Maus -----------------------------------------------------------------------

func _move(to: Vector2) -> void:
	var view := get_tree().root.get_visible_rect()
	to = to.clamp(view.position, view.end - Vector2.ONE)
	var m := InputEventMouseMotion.new()
	m.relative = get_tree().root.get_final_transform().basis_xform(to - at)
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if _held else 0
	at = to
	_send(m, at)


func _click(down: bool) -> void:
	if down == _held:
		return
	if down and selected() == null:
		_first_target()
		return
	if down and not _frame.visible:
		_rejoin(Vector2i.ZERO)
		return
	_held = down
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.factor = 1.0
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	_send(e, at)
	if not down:
		_maybe_type.call_deferred()


## Schickt ein Ereignis an diese Stelle, in Fensterpixeln wie von der echten Maus.
func _send(e: InputEventWithModifiers, to: Vector2) -> void:
	var p := get_tree().root.get_final_transform() * to
	e.device = InputDevice.OWN
	e.set(&"position", p)
	if e is InputEventMouse:
		(e as InputEventMouse).global_position = p
	if e is InputEventGesture:
		get_tree().root.push_input(e)      # über Input kommt eine Geste zweimal an (Godot 4.8)
	else:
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


# --- Gerät ----------------------------------------------------------------------------------

func _switched() -> void:
	if not _dev.pad:
		_let_go()
	KeyText.refresh(get_tree())


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		TriggerFeel.forget()


func _plugged(device: int, on: bool) -> void:
	TriggerFeel.forget()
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
