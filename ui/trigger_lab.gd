class_name TriggerLab
extends Control
## Die adaptiven Trigger zum Fühlen, ohne Spielwelt: über das Hauptmenü oder gleich mit --trigger-lab. Steuerkreuz
## oder Pfeiltasten wählen Modus und Stärke, L1/R1 (Q/E) den Druckpunkt, △ (Tab) die Seite, □ (V) vibriert dazu,
## ○ (Leertaste) macht alles aus, Options (Esc) schließt. Darunter steht, was der Controller selbst meldet.

signal closed

const SIDES := ["Both", "L2", "R2"]
const STEP := 0.1
const WIDE := 920.0

var from_menu := false      ## liegt über dem Hauptmenü und führt dorthin zurück
var mode := 0
var strength := 0.7
var point := -1.0
var side := 0
var _was_ready := false
var _rows: Array[PanelContainer] = []
var _feel := UiKit.para("", 17, UiKit.INK)
var _use := UiKit.para("", 15)
var _level := UiKit.mono("", 16)
var _spot := UiKit.mono("", 16)
var _which := UiKit.mono("", 16)
var _state := UiKit.para("", 15)
var _graph := Graph.new()


## Widerstand über dem Weg des Triggers, dazu wo L2 und R2 gerade stehen
class Graph extends Control:
	var lab: TriggerLab

	func _draw() -> void:
		var r := Rect2(Vector2(8, 26), size - Vector2(16, 52))   # oben steht R2, unten L2
		draw_style_box(UiKit.box(UiKit.CREAM, 4, 0, UiKit.INK, 0, 0), r)
		var id: StringName = TriggerModes.LIST[lab.mode][0]
		var line := PackedVector2Array()
		for i in int(r.size.x) + 1:
			var x := i / r.size.x
			var f := TriggerModes.force(id, lab.strength, lab.point, x)
			if id == &"vibrate" and f > 0.0:
				f *= 0.6 + 0.4 * sin(x * 190.0)
			line.append(Vector2(r.position.x + i, r.end.y - 6.0 - f * (r.size.y - 18.0)))
		for i in line.size() - 1:
			draw_line(line[i], Vector2(line[i].x, r.end.y - 3.0), UiKit.CORAL_BG, 1.5)
		draw_polyline(line, UiKit.CORAL, 4.0, true)
		draw_rect(r, UiKit.INK, false, 2.0)
		var font := UiKit.font(&"bold")
		for right: bool in [false, true]:
			var x := r.position.x + lab.pressed(right) * r.size.x
			var c := UiKit.BLUE if right else UiKit.GREEN
			draw_line(Vector2(x, r.position.y + 2.0), Vector2(x, r.end.y - 2.0), c, 3.0)
			draw_string(font, Vector2(clampf(x - 10.0, r.position.x, r.end.x - 22.0), r.position.y - 8.0 if right else r.end.y + 18.0),
				"R2" if right else "L2", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c)


func _ready() -> void:
	theme = UiKit.theme()
	PadRig.raw = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = UiKit.SAND
	back.set_anchors_preset(PRESET_FULL_RECT)
	add_child(back)
	var list := UiKit.vbox(6)
	for m in TriggerModes.LIST:
		var row := UiKit.framed(UiKit.box(UiKit.PAPER, 12, 2, UiKit.INK, 0, 10), UiKit.label(tr(m[1]), 17, UiKit.INK, &"bold"))
		_rows.append(row)
		list.add_child(row)
	list.custom_minimum_size.x = 250
	_graph.lab = self
	_graph.custom_minimum_size = Vector2(0, 250)
	var values := UiKit.vbox(4, [_level, _spot, _which])
	var right := UiKit.expand(UiKit.vbox(10, [_feel, _use, _graph, values, UiKit.rule(), _state]))
	var keys := UiKit.flow(16)
	for k: Array in [[JOY_BUTTON_DPAD_UP, "↑↓", "Mode"], [JOY_BUTTON_DPAD_LEFT, "←→", "Strength"], [JOY_BUTTON_LEFT_SHOULDER, "Q/E", "Pressure point"],
			[JOY_BUTTON_Y, "Tab", "L2, R2 or both"], [JOY_BUTTON_X, "V", "Rumble too"], [JOY_BUTTON_B, "Space", "All off"], [JOY_BUTTON_START, "Esc", "Back to menu" if from_menu else "Quit"]]:
		keys.add_child(UiKit.hbox(6, [KeyCap.new(PadMap.sign_of_button(k[0], PadMap.PLAYSTATION), 13, false), KeyCap.new(k[1], 13, false),
			UiKit.label(tr(k[2]), 14, UiKit.SOFT)]))
	var card := UiKit.panel(UiKit.PAPER, 22, 8, 24)
	card.custom_minimum_size.x = WIDE
	var head := UiKit.hbox(12, [UiKit.expand(UiKit.title(tr("Trigger lab"), 28)),
		UiKit.button(tr("Back to menu") if from_menu else tr("Quit"), &"secondary", "quit", 44, _leave)])
	card.add_child(UiKit.vbox(16, [head, UiKit.hbox(24, [list, right]), keys]))
	var mid := CenterContainer.new()
	mid.set_anchors_preset(PRESET_FULL_RECT)
	mid.add_child(card)
	add_child(mid)
	choose(1)


## Wie weit der Trigger gedrückt ist, 0–1
func pressed(right: bool) -> float:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return 0.0
	return clampf(Input.get_joy_axis(pads[0], JOY_AXIS_TRIGGER_RIGHT if right else JOY_AXIS_TRIGGER_LEFT), 0.0, 1.0)


func choose(i: int) -> void:
	mode = wrapi(i, 0, TriggerModes.LIST.size())
	point = TriggerModes.LIST[mode][4]
	apply()


## Schickt den gewählten Effekt an die gewählten Trigger, der andere wird frei.
func apply() -> void:
	var m: Array = TriggerModes.LIST[mode]
	var none := TriggerModes.effect(&"off", 0.0, 0.0)
	var now := TriggerModes.effect(m[0], strength, point)
	TriggerFeel.put(false, now if side != 2 else none)
	TriggerFeel.put(true, now if side != 1 else none)
	for i in _rows.size():
		_rows[i].add_theme_stylebox_override("panel", UiKit.box(UiKit.BUTTER if i == mode else UiKit.CREAM, 12, 2, UiKit.INK, 0, 10))
	_feel.text = tr(m[2])
	_use.text = tr("In the game: %s") % tr(m[3])
	_level.text = tr("Strength        %d %%") % roundi(strength * 100.0)
	_spot.text = tr("Pressure point  %s") % ("–" if point < 0.0 else "%d %%" % roundi(point * 100.0))
	_which.text = tr("Trigger         %s") % tr(SIDES[side])


func _process(_dt: float) -> void:
	var here := TriggerFeel.ready()
	if here and not _was_ready:
		apply()                # gerade erst verbunden
	_was_ready = here
	if here:
		_state.text = tr("The controller reports   L2: %s   ·   R2: %s") % [TriggerFeel.report(false), TriggerFeel.report(true)]
	elif not TriggerFeel.loaded():
		_state.text = tr("The trigger module is missing here. It runs on a Mac, started from the project folder.")
	else:
		_state.text = tr("No DualSense yet. Press its PS button.")
	_graph.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventKey:
		get_viewport().set_input_as_handled()      # sonst tippt man dahinter im Hauptmenü weiter
	if event is InputEventJoypadButton and event.pressed:
		_do((event as InputEventJoypadButton).button_index)
	elif event is InputEventKey and event.pressed:
		const KEYS := {KEY_UP: JOY_BUTTON_DPAD_UP, KEY_DOWN: JOY_BUTTON_DPAD_DOWN, KEY_LEFT: JOY_BUTTON_DPAD_LEFT, KEY_RIGHT: JOY_BUTTON_DPAD_RIGHT,
			KEY_Q: JOY_BUTTON_LEFT_SHOULDER, KEY_E: JOY_BUTTON_RIGHT_SHOULDER, KEY_TAB: JOY_BUTTON_Y, KEY_V: JOY_BUTTON_X,
			KEY_SPACE: JOY_BUTTON_B, KEY_ESCAPE: JOY_BUTTON_START}
		_do(KEYS.get((event as InputEventKey).physical_keycode, -1))


func _do(button: int) -> void:
	match button:
		JOY_BUTTON_DPAD_UP:
			choose(mode - 1)
		JOY_BUTTON_DPAD_DOWN:
			choose(mode + 1)
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT:
			strength = clampf(snappedf(strength + (STEP if button == JOY_BUTTON_DPAD_RIGHT else -STEP), STEP), STEP, 1.0)
			apply()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if point >= 0.0:
				point = clampf(snappedf(point + (STEP if button == JOY_BUTTON_RIGHT_SHOULDER else -STEP), STEP), 0.0, 0.8)
				apply()
		JOY_BUTTON_Y:
			side = wrapi(side + 1, 0, SIDES.size())
			apply()
		JOY_BUTTON_X:
			for id in Input.get_connected_joypads():
				Input.start_joy_vibration(id, 0.4, 0.5, 0.6)
		JOY_BUTTON_B:
			choose(0)
		JOY_BUTTON_START:
			_leave()


func _leave() -> void:
	TriggerFeel.off()
	closed.emit()


## Beim Schließen werden die Trigger wieder leicht. Liegt ein anderes Programm vorn, löst macOS sie selbst.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			TriggerFeel.off()
		NOTIFICATION_EXIT_TREE:
			TriggerFeel.off()
			PadRig.raw = false
		NOTIFICATION_APPLICATION_FOCUS_IN:
			if is_node_ready():
				apply()
