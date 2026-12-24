class_name SettingsPanel
extends CanvasLayer
## Einstellungen mit drei Reitern: Grafik, Klang, Steuerung. Im Hauptmenü unter „Settings“, im Spiel im
## Pausenmenü und mit F10. Alles wirkt sofort und gibt eine Kostprobe; gespeichert wird beim Schließen.

enum Tab { GRAPHICS, SOUND, CONTROLS }

const TABS := [["Graphics", "graphics"], ["Sound", "audio"], ["Controls", "controls"]]      ## Reihenfolge wie Tab
const EFFECTS := [
	[&"particles", "Particles", ""],
	[&"shake", "Camera shake", ""],
	[&"flash", "Flashes and speed lines", ""],
	[&"lightning", "Lightning in storms", ""],
	[&"sway", "Drunk camera", ""],
]
const VOLUMES := [
	[&"master", "Overall volume", "coin"],
	[&"world", "World sounds", "set_heavy"],
	[&"ui", "Interface and fanfares", "sparkle"],
	[&"music", "Music", ""],
]
const LOOKING := [
	[&"mouse_look", "Mouse speed", ""],
	[&"pad_look", "Controller look speed", ""],
	[&"rumble", "Controller vibration", ""],
]
const TRIGGERS := [[&"triggers", "Adaptive triggers", ""]]             ## nur, wo es das Modul gibt
const REFLECTIONS: Array[String] = ["Off", "Simple", "Raytraced"]      ## Reihenfolge wie ReflectChoice.Mode
const QUALITY: Array[String] = ["Fast", "Balanced", "Sharp"]            ## Reihenfolge wie RenderQuality.Level
const QUALITY_HINTS: Array[String] = ["Fewest pixels, no soft shadows in corners. For older machines.",
	"Saves pixels on very large screens. Windows look the same as with Sharp.", "Every pixel your screen has. Costs a lot on 4K and Retina screens."]
const FULL := {&"particles": 1.0, &"shake": 1.0, &"flash": 1.0, &"lightning": 1.0, &"sway": 1.0}
const WIDTH := 860.0
const PAGE_H := 500.0
const NAME_W := 260.0

static var _tab := Tab.GRAPHICS      ## zuletzt offen

var world: Node          ## null im Hauptmenü
var keys: KeyTable
var _root: Control
var _tabs: HBoxContainer
var _pages: Array[Control] = []
var _note: Label
var _news: Label         ## statt _note unter der Tastentabelle: was sie gerade zu sagen hat
var _sliders := {}       ## Schlüssel → HSlider
var _choices := {}       ## ReflectChoice.Mode → Button
var _had_mouse := false
var _had_input := true   ## vorher frei? Aus dem Pausenmenü heraus bleibt der Blob gesperrt


func _init(game_world: Node = null) -> void:
	world = game_world
	layer = 60 if world == null else 8   # im Menü über allem, im Spiel über HUD und Listen
	name = "SettingsPanel"
	process_mode = Node.PROCESS_MODE_ALWAYS   # auch über dem Pausenmenü


func _ready() -> void:
	add_to_group(PadRig.TABS)
	if world == null:
		open()


func is_open() -> bool:
	return _root != null


func open(at := -1) -> void:
	if is_open():
		return
	if at >= 0:
		_tab = at as Tab
	_build()
	_had_mouse = InputDevice.grabbed()
	var b := _blob()
	if b:
		_had_input = b.input_enabled
		b.input_enabled = false
		b.capture_mouse(false)
	Sfx.play("ui_open", null, -6.0)


func close() -> void:
	if not is_open():
		return
	keys.stop()
	FxSettings.shared().write()
	KeyBinds.write()
	Sfx.play("ui_close", null, -6.0)
	_root.queue_free()
	_root = null
	keys = null
	_pages.clear()
	_sliders.clear()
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


# --- Reiter ---------------------------------------------------------------------------------

## L1 und R1 (PadRig)
func pad_tab(dir: int) -> bool:
	if not is_open():
		return false
	show_tab(posmod(_tab + dir, TABS.size()) as Tab)
	return true


func show_tab(t: Tab) -> void:
	keys.stop()
	_tab = t
	for i in _pages.size():
		_pages[i].visible = i == t
	_note.visible = t != Tab.CONTROLS
	_news.visible = t == Tab.CONTROLS
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	for i in TABS.size():
		var b := UiKit.button(tr(TABS[i][0]), &"primary" if i == t else &"secondary", TABS[i][1], 50, show_tab.bind(i))
		if i == t:
			b.set_meta(PadRig.FIRST, true)
		_tabs.add_child(UiKit.expand(b))


# --- Aufbau ---------------------------------------------------------------------------------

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
	card.custom_minimum_size.x = WIDTH
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(card)
	_tabs = UiKit.hbox(10)
	keys = KeyTable.new()
	_pages = [_page([
			_row(tr("Display"), _window()), _row(tr("Picture"), _quality()), _row(tr("Reflections"), _reflections()), UiKit.rule(), _caps(tr("Effects"))]
			+ _slider_rows(EFFECTS) + [_row("", _presets())]),
		_page(_slider_rows(VOLUMES)),
		_page([_caps(tr("Looking around"))] + _slider_rows(LOOKING + (TRIGGERS if TriggerFeel.offered() else [])) + [_row(tr("Up and down"), _invert()), UiKit.rule(), keys])]
	var pages := Control.new()
	pages.custom_minimum_size.y = PAGE_H
	for p in _pages:
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pages.add_child(p)
	_note = KeyText.follow(UiKit.para("", 14), tr("Press F10 in the game to get back here."))
	_news = UiKit.para("", 16, UiKit.INK, &"bold")
	keys.said.connect(func(text: String, color: Color) -> void:
		_news.text = text
		_news.add_theme_color_override("font_color", color))
	for l: Label in [_note, _news]:
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	card.add_child(UiKit.vbox(16, [
		UiKit.hbox(12, [UiKit.icon_tile("settings", UiKit.BUTTER, 44), UiKit.title(tr("Settings"), 26)]),
		_tabs, pages, UiKit.rule(),
		UiKit.hbox(10, [UiKit.expand(_note), UiKit.expand(_news), UiKit.button(tr("Done"), &"primary", "", 48, close)])]))
	show_tab(_tab)
	keys.greet()


## Eine Seite, die rollt, wenn sie zu lang ist; rechts bleibt Platz für die Rollleiste
func _page(rows: Array) -> Control:
	return UiKit.scroll(UiKit.margin(4, 4, 18, 8, UiKit.vbox(14, rows)))


static func _caps(text: String) -> Label:
	return UiKit.caps(text, UiKit.SOFT, 13)


func _row(text: String, what: Control) -> Control:
	var l := UiKit.label(text, 16, UiKit.INK, &"bold")
	l.custom_minimum_size.x = NAME_W
	return UiKit.hbox(12, [l, UiKit.expand(what)])


func _slider_rows(list: Array) -> Array:
	return list.map(func(r: Array) -> Control: return _row(tr(r[1]), _slider(r[0], r[2])))


func _slider(key: StringName, sample: String) -> Control:
	var s := UiKit.slider(FxSettings.amount(key) * 100.0, 0.0, 100.0, 5.0, UiKit.MINT if sample != "" else UiKit.CORAL)
	var number := UiKit.mono("%d %%" % roundi(s.value), 15)
	number.custom_minimum_size.x = 58
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(value: float) -> void:
		number.text = "%d %%" % roundi(value)
		FxSettings.shared().put(key, value / 100.0)
		FxSettings.shared().apply_volume()
		_taste(key, sample))
	_sliders[key] = s
	return UiKit.hbox(12, [UiKit.expand(s), number])


## Knöpfe nebeneinander, der laufende ist hervorgehoben: [[Text, gewählt?, Aktion], …]
func _choice(options: Array) -> HBoxContainer:
	return UiKit.hbox(8, options.map(func(o: Array) -> Control:
		return UiKit.expand(UiKit.button(o[0], &"primary" if o[1] else &"secondary", "", 38, o[2]))))


func _window() -> Control:
	var full := FxSettings.is_fullscreen()
	var h := _choice([[tr("Window"), not full, Callable()], [tr("Full screen"), full, Callable()]])
	for i in 2:
		(h.get_child(i) as Button).pressed.connect(func() -> void:
			FxSettings.shared().put(&"fullscreen", i)
			FxSettings.shared().apply_window()
			_mark(h, i))
	return h


func _invert() -> Control:
	var on := FxSettings.amount(&"invert_y") > 0.5
	var h := _choice([[tr("Normal"), not on, Callable()], [tr("Inverted"), on, Callable()]])
	for i in 2:
		(h.get_child(i) as Button).pressed.connect(func() -> void:
			FxSettings.shared().put(&"invert_y", i)
			_mark(h, i))
	return h


func _presets() -> Control:
	return UiKit.hbox(8, [UiKit.expand(UiKit.button(tr("Calm"), &"secondary", "", 38, _preset.bind(FxSettings.CALM))),
		UiKit.expand(UiKit.button(tr("Everything on max"), &"secondary", "", 38, _preset.bind(FULL)))])


## Hebt in einer Auswahl den Knopf mit dieser Nummer hervor.
func _mark(h: HBoxContainer, chosen: int) -> void:
	for i in h.get_child_count():
		UiKit.recolor(h.get_child(i) as Button, &"primary" if i == chosen else &"secondary")


## Wie viele Bildpunkte die 3D-Ansicht rechnet, wirkt sofort.
func _quality() -> Control:
	var h := _choice(QUALITY.map(func(text: String) -> Array: return [tr(text), QUALITY.find(text) == FxSettings.shared().quality, Callable()]))
	for i in QUALITY.size():
		(h.get_child(i) as Button).tooltip_text = tr(QUALITY_HINTS[i])
		(h.get_child(i) as Button).pressed.connect(func() -> void:
			FxSettings.shared().quality = i as RenderQuality.Level
			RenderQuality.apply(get_tree().root)
			if world and world.get("day_night"):
				world.day_night.sky.environment.ssao_enabled = RenderQuality.corners(i as RenderQuality.Level)
			_mark(h, i))
	return h


## Spiegelungen: drei Knöpfe, wirkt sofort.
func _reflections() -> Control:
	var can := Reflections.can_trace()
	var now := ReflectChoice.effective(FxSettings.shared().reflections, can)
	_choices.clear()
	var h := _choice([ReflectChoice.Mode.OFF, ReflectChoice.Mode.SIMPLE, ReflectChoice.Mode.RAYTRACED].map(
		func(m: ReflectChoice.Mode) -> Array: return [tr(REFLECTIONS[m]), m == now, _reflect.bind(m)]))
	for m in h.get_child_count():
		_choices[m] = UiKit.gate(h.get_child(m) as Button, ReflectChoice.allowed(m, can), tr("Needs a ray tracing card and the Vulkan driver."))
	return h


func _reflect(m: ReflectChoice.Mode) -> void:
	FxSettings.shared().reflections = m
	_mark((_choices[m] as Button).get_parent(), m)
	var node := world.get_node_or_null("Reflections") as Reflections if world else null
	if node:
		node.set_mode(m)


## Kostprobe: Klang bei den Lautstärken, sonst der passende Effekt (nur im Spiel sichtbar).
func _taste(key: StringName, sample: String) -> void:
	if sample != "":
		var b := _blob()
		Sfx.play(sample, b.global_position if key == &"world" and b else null, -4.0)
	elif key == &"rumble":
		Rumble.thump()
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
