class_name FxPanel
extends CanvasLayer
## Einstellungen für Grafik-Look, Klang und Effekte: im Hauptmenü unter „Settings“, im Spiel mit F10.
## Jeder Regler wirkt sofort und gibt eine Kostprobe; gespeichert wird beim Schließen.

const ROWS := [
	[&"master", "Overall volume", "coin"],
	[&"world", "World sounds", "set_heavy"],
	[&"ui", "Interface and fanfares", "sparkle"],
	[&"music", "Music", ""],
	[&"particles", "Particles", ""],
	[&"shake", "Camera shake", ""],
	[&"flash", "Flashes and speed lines", ""],
	[&"sway", "Drunk camera", ""],
]

var world: Node          ## null im Hauptmenü
var _root: Control
var _sliders := {}       ## Schlüssel → HSlider
var _looks := {}         ## Look → Button
var _blurb: Label
var _had_mouse := false
var _had_input := true   ## vorher frei? Aus dem Pausenmenü heraus bleibt der Blob gesperrt


func _init(game_world: Node = null) -> void:
	world = game_world
	layer = 60 if world == null else 8   # im Menü über allem, im Spiel über HUD und Listen
	name = "FxPanel"
	process_mode = Node.PROCESS_MODE_ALWAYS   # auch über dem Pausenmenü


func _ready() -> void:
	if world == null:
		open()


func is_open() -> bool:
	return _root != null


func open() -> void:
	if is_open():
		return
	_build()
	_had_mouse = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var b := _blob()
	if b:
		_had_input = b.input_enabled
		b.input_enabled = false
		b.capture_mouse(false)
	Sfx.play("ui_open", null, -6.0)


func close() -> void:
	if not is_open():
		return
	FxSettings.shared().write()
	Sfx.play("ui_close", null, -6.0)
	_root.queue_free()
	_root = null
	_sliders.clear()
	_looks.clear()
	var b := _blob()
	if b:
		b.input_enabled = _had_input
		if _had_mouse:
			b.capture_mouse(true)
	if world == null:
		queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_F10:
		if is_open():
			close()
		elif _free_to_open():
			open()
		get_viewport().set_input_as_handled()
	elif is_open() and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


## Nicht über Laptop, Telefon, Minigame oder andere offene Listen legen: Die halten die Eingabe.
func _free_to_open() -> bool:
	var b := _blob()
	return b == null or b.input_enabled and not b.phone_open


func _blob() -> Blob:
	var b: Variant = world.get("local_blob") if world and is_instance_valid(world) else null
	return b as Blob if is_instance_valid(b) else null


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiKit.theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(UiKit.NIGHT, 0.45 if world == null else 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var card := UiKit.panel(UiKit.PAPER, 26, 8, 22)
	card.custom_minimum_size.x = 520
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(card)
	var v := UiKit.vbox(12)
	card.add_child(v)
	var head := UiKit.hbox(12)
	head.add_child(UiKit.icon_tile("settings", UiKit.BUTTER, 44))
	var hv := UiKit.vbox(2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(UiKit.title(tr("Sound and effects"), 24))
	var note := UiKit.para(tr("Press F10 in the game to get back here."), 14)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(note)
	head.add_child(hv)
	v.add_child(head)
	v.add_child(UiKit.rule())
	v.add_child(_look_row())
	v.add_child(UiKit.rule())
	for row: Array in ROWS:
		v.add_child(_row(row[0], tr(row[1]), row[2]))
	v.add_child(UiKit.rule())
	var foot := UiKit.hbox(10)
	var calm := UiKit.button(tr("Calm"), &"secondary")
	calm.pressed.connect(_preset.bind(FxSettings.CALM))
	foot.add_child(calm)
	var full := UiKit.button(tr("Everything on max"), &"secondary")
	full.pressed.connect(_preset.bind({&"particles": 1.0, &"shake": 1.0, &"flash": 1.0, &"sway": 1.0}))
	foot.add_child(full)
	var gap := UiKit.hspace()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	var done := UiKit.button(tr("Done"), &"primary")
	done.pressed.connect(close)
	foot.add_child(done)
	v.add_child(foot)


## Ein Knopf je Look; gewählt wirkt er sofort (im Hauptmenü beim nächsten Spielstart).
func _look_row() -> Control:
	var box := UiKit.vbox(8)
	var head := UiKit.hbox(12)
	head.add_child(UiKit.expand(UiKit.label(tr("Graphics look"), 16, UiKit.INK, &"bold")))
	head.add_child(UiKit.mono("F9", 14, UiKit.SOFT))
	box.add_child(head)
	var row := UiKit.hbox(8)
	for id in LookSwitch.IDS:
		var b := UiKit.button(tr(LookSwitch.load_data(id).display_name), &"secondary", "", 38, _pick_look.bind(id))
		b.toggle_mode = true
		b.add_theme_stylebox_override("pressed", UiKit.button_box("normal", UiKit.BUTTER, 10))
		b.add_theme_stylebox_override("hover_pressed", UiKit.button_box("hover", UiKit.BUTTER, 10))
		row.add_child(UiKit.expand(b))
		_looks[id] = b
	box.add_child(row)
	_blurb = UiKit.para("", 14)
	box.add_child(_blurb)
	_mark_look(_look())
	return box


func _look() -> StringName:
	return world.looks.data.id if world and world.get("looks") else FxSettings.shared().look


func _pick_look(id: StringName) -> void:
	if world and world.get("looks"):
		world.looks.use(id, false)
	FxSettings.shared().look = id
	_mark_look(id)


func _mark_look(id: StringName) -> void:
	for key: StringName in _looks:
		(_looks[key] as Button).set_pressed_no_signal(key == id)
	_blurb.text = tr(LookSwitch.load_data(id).blurb) if LookSwitch.IDS.has(id) else ""


func _row(key: StringName, text: String, sample: String) -> Control:
	var h := UiKit.hbox(12)
	var l := UiKit.label(text, 16, UiKit.INK, &"bold")
	l.custom_minimum_size.x = 210
	h.add_child(l)
	var s := UiKit.slider(FxSettings.amount(key) * 100.0, 0.0, 100.0, 5.0, UiKit.MINT if sample != "" else UiKit.CORAL)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(s)
	var number := UiKit.mono("%d %%" % roundi(s.value), 15)
	number.custom_minimum_size.x = 58
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(number)
	s.value_changed.connect(func(value: float) -> void:
		number.text = "%d %%" % roundi(value)
		FxSettings.shared().put(key, value / 100.0)
		FxSettings.shared().apply_volume()
		_taste(key, sample))
	_sliders[key] = s
	return h


## Kostprobe: Klang bei den Lautstärken, sonst der passende Effekt (nur im Spiel sichtbar).
func _taste(key: StringName, sample: String) -> void:
	if sample != "":
		var b := _blob()
		Sfx.play(sample, b.global_position if key == &"world" and b else null, -4.0)
	elif Fx.stage and is_instance_valid(Fx.stage):
		match key:
			&"shake":
				Fx.stage.trauma.level = 0.0
				Fx.stage.shake(0.7)
			&"flash":
				Fx.stage.overlay.glow(UiKit.BUTTER, 0.5)
			&"particles":
				Fx.step_done(_blob().global_position if _blob() else Vector3.ZERO)


func _preset(values: Dictionary) -> void:
	for key: StringName in values:
		(_sliders[key] as HSlider).value = float(values[key]) * 100.0
