extends Control
## Hauptmenü im Stil „Soft Toy Tech“: nächtliche Garage im Hintergrund, Navigation links,
## Blob-Karte (Name und Farbe) rechts. Vor dem Start erscheint der Ladebildschirm.
## Signale und set_status() bleiben wie gehabt, core/main.gd verdrahtet sie mit Net.

signal host_pressed(player_name: String, port: int)
signal join_pressed(player_name: String, ip: String, port: int)
signal offline_pressed(player_name: String)
signal host_steam_pressed(player_name: String)
signal join_steam_pressed(player_name: String, lobby_id: int)

const PROFILE := "user://profile.cfg"
const VERSION := "v0.2 · M2 prototype"
## Wie lange der Ladebildschirm mindestens zu sehen ist, bevor die Sitzung startet
const LOAD_DELAY := 0.9

var _name_edit: LineEdit
var _ip_edit: LineEdit
var _port_edit: LineEdit
var _join_panel: Control
var _continue_panel: Control
var _save := ""                 ## neuester Spielstand (leer: keiner da)
var _status_box: Control
var _you_face: UiKit.BlobFace
var _color_buttons: Array[Button] = []
var _color := 0
var _saved_name := ""
var _nav: VBoxContainer
var _loading: LoadingScreen
var _bg: MenuBackdrop


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	_load_profile()
	_bg = MenuBackdrop.new()
	add_child(_bg)
	_build_left()
	_build_card()
	var ver_text := VERSION
	if Net.steam_ready():
		ver_text += " · " + tr("Steam: %s") % Net.steam.persona
	var ver := UiKit.mono(ver_text, 12, UiKit.MUTE)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	ver.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(ver)
	_select_color(_color, false)
	_intro()


# --- Aufbau -------------------------------------------------------------------------

func _build_left() -> void:
	var col := UiKit.vbox(0)
	col.position = Vector2(72, 60)
	col.custom_minimum_size.x = 470
	add_child(col)

	var head := UiKit.hbox(20)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/icon/icon.svg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(84, 84)
	logo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(logo)
	var title := UiKit.label(tr("Scale with\nFriends"), 60, UiKit.PAPER, &"title")
	title.add_theme_constant_override("line_spacing", -16)
	head.add_child(title)
	col.add_child(head)
	col.add_child(UiKit.vspace(12))
	var tagline := UiKit.label(tr("Build an AI start-up in your garage. Together. Badly."), 18, UiKit.MUTE)
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.custom_minimum_size.x = 470
	col.add_child(tagline)
	col.add_child(UiKit.vspace(52))

	_nav = UiKit.vbox(12)
	col.add_child(_nav)
	# Gibt es einen Spielstand, steht „Weiterspielen“ ganz oben, neue Spiele rücken nach unten
	var saves := SaveGame.list()
	_save = saves[0] if not saves.is_empty() else ""
	var info := SaveGame.summary(_save) if _save != "" else {}
	var buttons: Array[Button] = []
	if not info.is_empty():
		var cont := UiKit.button(tr("Continue · Day %d · %s") % [info.day, Fmt.money(info.cash)], &"primary", "continue", 62)
		cont.add_theme_font_size_override("font_size", 22)
		cont.add_theme_font_override("font", UiKit.font(&"title"))
		cont.pressed.connect(_toggle_continue)
		_nav.add_child(cont)
		buttons.append(cont)
		_continue_panel = _build_continue_panel()
		_nav.add_child(_continue_panel)
	else:
		_save = ""
	var fresh := _save != ""
	var solo := UiKit.button(tr("New solo game") if fresh else tr("Play solo"), &"secondary" if fresh else &"primary", "continue", 56 if fresh else 62)
	if not fresh:
		solo.add_theme_font_size_override("font_size", 22)
		solo.add_theme_font_override("font", UiKit.font(&"title"))
	solo.pressed.connect(_on_solo)
	_nav.add_child(solo)
	var host_text := tr("Host new game") if fresh else tr("Host game")
	if Net.steam_ready():
		host_text = tr("Host new game on Steam") if fresh else tr("Host on Steam")
	var host := UiKit.button(host_text, &"secondary", "host", 56)
	host.pressed.connect(_on_host)
	_nav.add_child(host)
	var join := UiKit.button(tr("Join game"), &"secondary", "join", 56)
	join.pressed.connect(_toggle_join)
	_nav.add_child(join)
	_join_panel = _build_join_panel()
	_nav.add_child(_join_panel)
	var row := UiKit.hbox(12)
	var settings := UiKit.button(tr("Settings"), &"secondary", "settings", 52)
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.pressed.connect(func() -> void: _show_status(tr("Settings are coming soon. Until then, everything is on max."), &"info"))
	row.add_child(settings)
	var quit := UiKit.button(tr("Quit"), &"secondary", "quit", 52)
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(func() -> void: get_tree().quit())
	row.add_child(quit)
	_nav.add_child(row)
	buttons.append_array([solo, host, join, settings, quit])
	for b: Button in buttons:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_status_box = UiKit.vbox(0)
	_nav.add_child(_status_box)


func _build_join_panel() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(UiKit.NIGHT2, 16, 2, UiKit.NIGHT3, 0, 14))
	var v := UiKit.vbox(10)
	var row := UiKit.hbox(10)
	var ipv := UiKit.vbox(4, [UiKit.caps(tr("Host address"), UiKit.MUTE)])
	ipv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_edit = _field("127.0.0.1")
	ipv.add_child(_ip_edit)
	row.add_child(ipv)
	var pv := UiKit.vbox(4, [UiKit.caps(tr("Port"), UiKit.MUTE)])
	_port_edit = _field(str(Args.port))
	_port_edit.custom_minimum_size.x = 110
	pv.add_child(_port_edit)
	row.add_child(pv)
	v.add_child(row)
	var go := UiKit.button(tr("Connect"), &"ok", "join", 48)
	go.pressed.connect(_on_join)
	v.add_child(go)
	if Net.steam_ready():
		var hint := UiKit.label(tr("Steam friends: accept their invite, or pick Join Game in your friends list."), 14, UiKit.MUTE)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size.x = 380
		v.add_child(hint)
	_ip_edit.text_submitted.connect(func(_t: String) -> void: _on_join())
	p.add_child(v)
	p.visible = false
	return p


## Weiterspielen allein oder als Host (Gäste treten dem gespeicherten Spiel bei).
func _build_continue_panel() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(UiKit.NIGHT2, 16, 2, UiKit.NIGHT3, 0, 14))
	var row := UiKit.hbox(10)
	var solo := UiKit.button(tr("Solo"), &"ok", "continue", 48)
	solo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	solo.pressed.connect(_on_continue.bind(false))
	row.add_child(solo)
	var host := UiKit.button(tr("Host"), &"secondary", "host", 48)
	host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.pressed.connect(_on_continue.bind(true))
	row.add_child(host)
	p.add_child(row)
	p.visible = false
	return p


func _toggle_continue() -> void:
	_continue_panel.visible = not _continue_panel.visible
	if _continue_panel.visible:
		_continue_panel.modulate.a = 0.0
		create_tween().tween_property(_continue_panel, "modulate:a", 1.0, 0.18)


func _build_card() -> void:
	var card := UiKit.panel(UiKit.PAPER, 26, 8, 24)
	card.custom_minimum_size.x = 360
	card.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 44)
	card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(card)
	var v := UiKit.vbox(14)
	card.add_child(v)

	var head := UiKit.hbox(14)
	_you_face = UiKit.BlobFace.new(UiKit.BLOBS[_color], 60)
	head.add_child(_you_face)
	var hv := UiKit.vbox(2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(UiKit.label(tr("Your blob"), 24, UiKit.INK, &"title"))
	var sub := UiKit.para(tr("Others see this name and color."), 14)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(sub)
	head.add_child(hv)
	v.add_child(head)
	v.add_child(UiKit.rule())

	v.add_child(UiKit.caps(tr("Name")))
	_name_edit = _field(_saved_name, true)
	_name_edit.max_length = 16
	_name_edit.text_submitted.connect(func(_t: String) -> void: _on_solo())
	v.add_child(_name_edit)

	v.add_child(UiKit.caps(tr("Color")))
	var colors := UiKit.hbox(8)
	for i in UiKit.BLOBS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(70, 70)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var face := UiKit.BlobFace.new(UiKit.BLOBS[i], 52)
		face.position = Vector2(9, 9)
		b.add_child(face)
		UiKit.juice(b, &"ui_toggle", 1.08)
		b.pressed.connect(_select_color.bind(i))
		_color_buttons.append(b)
		colors.add_child(b)
	v.add_child(colors)


## Eingabefeld im Kit-Stil: Papier, Tintenrand, beim Fokus Korallenrand.
func _field(text: String, big := false) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.custom_minimum_size.y = 52 if big else 46
	e.add_theme_font_override("font", UiKit.font(&"bold"))
	e.add_theme_font_size_override("font_size", 19 if big else 17)
	e.add_theme_color_override("font_color", UiKit.INK)
	e.add_theme_color_override("caret_color", UiKit.CORAL)
	e.add_theme_color_override("selection_color", Color(UiKit.BUTTER, 0.7))
	var bg := UiKit.PAPER if big else UiKit.CREAM
	e.add_theme_stylebox_override("normal", UiKit.box(bg, 12, 2, UiKit.INK, 0, 12))
	e.add_theme_stylebox_override("focus", UiKit.box(Color(0, 0, 0, 0), 12, 3, UiKit.CORAL, 0, 12))
	e.focus_entered.connect(func() -> void: Sfx.play("ui_tab", null, -18.0))
	return e


# --- Verhalten ----------------------------------------------------------------------

func set_status(text: String) -> void:
	modulate.a = 1.0
	if _loading:
		_loading.queue_free()
		_loading = null
	if text == "":
		_clear_status()
	else:
		_show_status(text, &"alarm")


## Sitzung läuft: Ladebalken füllen, dann das Menü ausblenden.
func session_ready() -> void:
	if _loading == null:
		visible = false
		return
	_loading.set_target(1.0, tr("Ready · say hi to your friends"))
	_loading.finish()
	await _loading.finished
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	await tw.finished
	visible = false
	if _loading:
		_loading.queue_free()
		_loading = null
	modulate.a = 1.0


func _player_name() -> String:
	var n := _name_edit.text.strip_edges()
	if n == "":
		n = "Blob %d" % (randi() % 90 + 10)
		_name_edit.text = n
	return n


func _on_continue(as_host: bool) -> void:
	Game.load_name = _save
	Game.save_name = _save
	if as_host and Net.steam_ready():
		_begin(tr("Opening your garage on Steam · press I to invite"), func(n: String) -> void: host_steam_pressed.emit(n))
	elif as_host:
		var port := _port()
		_begin(tr("Opening your garage on port %d") % port, func(n: String) -> void: host_pressed.emit(n, port))
	else:
		_begin(tr("Opening your garage · offline"), func(n: String) -> void: offline_pressed.emit(n))


## Neues Spiel: nichts laden, beim ersten Speichern einen neuen Namen vergeben.
func _new_game() -> void:
	Game.load_name = ""
	Game.save_name = Args.save_name


func _on_solo() -> void:
	_new_game()
	_begin(tr("Starting your garage · offline"), func(n: String) -> void: offline_pressed.emit(n))


func _on_host() -> void:
	_new_game()
	if Net.steam_ready():
		_begin(tr("Opening a Steam lobby · press I to invite"), func(n: String) -> void: host_steam_pressed.emit(n))
		return
	var port := _port()
	_begin(tr("Hosting on port %d · waiting for friends") % port, func(n: String) -> void: host_pressed.emit(n, port))


func _on_join() -> void:
	var ip := _ip_edit.text.strip_edges()
	if ip == "":
		UiKit.deny(_ip_edit)
		return
	var port := _port()
	_begin(tr("Joining %s · syncing world") % ip, func(n: String) -> void: join_pressed.emit(n, ip, port), 0.55)


## Einer Steam-Lobby beitreten (Einladung angenommen, Freundesliste, --lobby).
func join_lobby(lobby_id: int) -> void:
	_begin(tr("Joining your friend via Steam · syncing world"), func(n: String) -> void: join_steam_pressed.emit(n, lobby_id), 0.55)


func _port() -> int:
	var p := _port_edit.text.strip_edges()
	return int(p) if p.is_valid_int() else Args.port


## Speichert das Profil, zeigt den Ladebildschirm und startet nach kurzer Zeit die Sitzung.
func _begin(detail: String, start: Callable, target := 0.85) -> void:
	if _loading:
		return
	var n := _player_name()
	Net.preferred_color = _color
	_save_profile(n)
	_clear_status()
	Sfx.play("ui_open", null, -8.0)
	_loading = LoadingScreen.new(UiKit.BLOBS[_color])
	_loading.set_target(target, detail)
	_loading.modulate.a = 0.0
	add_child(_loading)
	create_tween().tween_property(_loading, "modulate:a", 1.0, 0.25)
	var ls := _loading
	get_tree().create_timer(LOAD_DELAY).timeout.connect(func() -> void:
		if _loading == ls:
			start.call(n))


func _toggle_join() -> void:
	_join_panel.visible = not _join_panel.visible
	if _join_panel.visible:
		_join_panel.modulate.a = 0.0
		create_tween().tween_property(_join_panel, "modulate:a", 1.0, 0.18)
		_ip_edit.grab_focus()
		_ip_edit.select_all()


func _select_color(i: int, sound := true) -> void:
	_color = i
	for k in _color_buttons.size():
		var on := k == i
		var normal := UiKit.box(UiKit.BUTTER_BG if on else Color(0, 0, 0, 0), 16, 3 if on else 2, UiKit.INK if on else Color(UiKit.INK, 0.0), 0, 0)
		var hover := UiKit.box(UiKit.BUTTER_BG if on else UiKit.CREAM, 16, 3 if on else 2, UiKit.INK if on else UiKit.SAND, 0, 0)
		for st: String in ["normal", "pressed", "disabled", "focus"]:
			_color_buttons[k].add_theme_stylebox_override(st, normal)
		_color_buttons[k].add_theme_stylebox_override("hover", hover)
	_you_face.color = UiKit.BLOBS[i]
	_you_face.queue_redraw()
	_bg.player_color = UiKit.BLOBS[i]
	if sound:
		_you_face.pivot_offset = _you_face.size * Vector2(0.5, 1.0)
		_you_face.scale = Vector2(1.2, 0.8)
		create_tween().tween_property(_you_face, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _show_status(text: String, tone: StringName) -> void:
	_clear_status()
	var icon := "status-alarm" if tone == &"alarm" else "status-info"
	_status_box.add_child(UiKit.vspace(6))
	_status_box.add_child(UiKit.callout(icon, "", text, tone))
	if tone == &"alarm":
		Sfx.play("ui_deny", null, -10.0)
	else:
		Sfx.play("ui_notify", null, -12.0)


func _clear_status() -> void:
	for c in _status_box.get_children():
		c.queue_free()


## Kleiner Auftritt: die Buttons blenden nacheinander ein.
func _intro() -> void:
	var i := 0
	for c in _nav.get_children():
		if c is Control and (c as Control).visible:
			var cc := c as Control
			cc.modulate.a = 0.0
			var tw := create_tween()
			tw.tween_interval(0.08 * i + 0.1)
			tw.tween_property(cc, "modulate:a", 1.0, 0.25)
			i += 1


# --- Profil -------------------------------------------------------------------------

func _load_profile() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PROFILE) == OK:
		_saved_name = str(cfg.get_value("player", "name", ""))
		_color = clampi(int(cfg.get_value("player", "color", 0)), 0, UiKit.BLOBS.size() - 1)
		if Args.hat == "":
			Net.preferred_hat = str(cfg.get_value("player", "hat", ""))
	else:
		_color = randi() % UiKit.BLOBS.size()
	if _saved_name == "" and Args.player_name != "":
		_saved_name = Args.player_name
	if _saved_name == "" and Net.steam_ready():
		_saved_name = Net.steam.persona.substr(0, 16)
	if _saved_name == "":
		_saved_name = "Blob %d" % (randi() % 90 + 10)


func _save_profile(n: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PROFILE)   # Hut und andere Werte behalten
	cfg.set_value("player", "name", n)
	cfg.set_value("player", "color", _color)
	cfg.save(PROFILE)


# --- Hintergrund --------------------------------------------------------------------

## Nachtszene mit Garage, gezeichnet auf einer 1280×720-Bühne, die den Bildschirm füllt
## (rechts unten verankert, damit die Garage immer sichtbar bleibt).
class MenuBackdrop extends Control:
	const BASE := Vector2(1280, 720)
	var player_color := UiKit.BLOBS[1]
	var _stars: Array[Vector3] = []
	var _t := 0.0

	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 90:
			_stars.append(Vector3(rng.randf(), rng.randf() * 0.7, rng.randf() * TAU))

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UiKit.NIGHT)
		for s in _stars:
			var tw := 0.55 + 0.45 * sin(_t * 1.7 + s.z)
			draw_circle(Vector2(s.x * size.x, s.y * size.y), 1.2 + tw * 0.9, Color(UiKit.MUTE, 0.35 + 0.5 * tw))
		var k := maxf(size.x / BASE.x, size.y / BASE.y)
		var off := size - BASE * k
		# Boden bis an den linken Rand verlängern
		var gy := off.y + 560.0 * k
		draw_rect(Rect2(0, gy, size.x, size.y - gy), UiKit.NIGHT2)
		draw_set_transform(off, 0.0, Vector2(k, k))
		_draw_scene()
		draw_set_transform(Vector2.ZERO)

	func _draw_scene() -> void:
		# Mond
		draw_circle(Vector2(1130, 110), 38, UiKit.CREAM)
		draw_circle(Vector2(1146, 100), 36, UiKit.NIGHT)
		# Boden mit Kante
		draw_rect(Rect2(-2000, 560, 3280, 160), UiKit.NIGHT2)
		draw_rect(Rect2(-2000, 558.5, 3280, 3), UiKit.NIGHT3)
		# Straßenlaterne mit Lichtkegel
		var glow := 0.85 + 0.15 * sin(_t * 3.1)
		draw_colored_polygon(PackedVector2Array([Vector2(552, 404), Vector2(568, 404), Vector2(640, 560), Vector2(480, 560)]), Color(UiKit.BUTTER, 0.08 * glow))
		draw_rect(Rect2(556, 400, 8, 160), UiKit.NIGHT3)
		draw_rect(Rect2(540, 392, 40, 10), UiKit.NIGHT3)
		for r: float in [44.0, 28.0, 16.0]:
			draw_circle(Vector2(560, 404), r, Color(UiKit.BUTTER, 0.07 * glow))
		draw_circle(Vector2(560, 404), 8, UiKit.BUTTER)
		# Garage
		draw_colored_polygon(PackedVector2Array([Vector2(690, 330), Vector2(930, 210), Vector2(1180, 330)]), UiKit.NIGHT3)
		draw_rect(Rect2(710, 328, 450, 232), Color("33365c"))
		draw_rect(Rect2(710, 328, 450, 232), UiKit.INK, false, 3.0)
		# Offenes Tor mit warmem Licht und hochgerolltem Rolltor
		draw_rect(Rect2(760, 390, 300, 170), UiKit.BUTTER)
		draw_rect(Rect2(760, 390, 300, 170), Color(UiKit.CORAL, 0.18 + 0.04 * sin(_t * 2.0)))
		for i in 3:
			draw_rect(Rect2(760, 390 + i * 8, 300, 6), UiKit.SAND)
		draw_rect(Rect2(760, 390, 300, 170), UiKit.INK, false, 3.0)
		# Rack mit blinkenden LEDs
		draw_rect(Rect2(950, 410, 70, 150), UiKit.INK)
		var leds: Array[Color] = [UiKit.NEON, UiKit.BUTTER, UiKit.ALARM]
		for row in 6:
			var y := 424.0 + row * 22.0
			draw_rect(Rect2(958, y - 6, 54, 14), Color("38354a"))
			var c: Color = leds[(row + int(_t * 2.0)) % 3] if row % 2 == 0 else UiKit.NEON
			var on := sin(_t * (5.0 + row) + row) > -0.3
			draw_circle(Vector2(1002, y + 1), 3, c if on else Color(c, 0.25))
		# Fenster
		draw_rect(Rect2(1090, 380, 46, 40), UiKit.BUTTER_BG)
		draw_line(Vector2(1113, 380), Vector2(1113, 420), Color("33365c"), 3.0)
		draw_rect(Rect2(1090, 380, 46, 40), UiKit.INK, false, 3.0)
		# Kombi vor der Garage
		_draw_car(Vector2(600, 560))
		# Blobs im Torlicht, einer in der gewählten Farbe
		_draw_blob(Vector2(830, 560), 54, player_color, 0.0)
		_draw_blob(Vector2(892, 560), 42, UiKit.BLOBS[3] if player_color != UiKit.BLOBS[3] else UiKit.BLOBS[0], 1.7)

	func _draw_car(base: Vector2) -> void:
		var cab := PackedVector2Array([base + Vector2(14, -42), base + Vector2(30, -70), base + Vector2(116, -70), base + Vector2(132, -42)])
		draw_colored_polygon(cab, UiKit.SKY)
		draw_polyline(cab, UiKit.INK, 3.0, true)
		draw_rect(Rect2(base + Vector2(36, -64), Vector2(34, 16)), UiKit.NIGHT2)
		draw_rect(Rect2(base + Vector2(76, -64), Vector2(36, 16)), UiKit.NIGHT2)
		draw_style_box(UiKit.box(UiKit.SKY, 10, 3, UiKit.INK, 0, 0), Rect2(base + Vector2(0, -44), Vector2(140, 30)))
		draw_circle(base + Vector2(134, -32), 4, UiKit.BUTTER)
		for x: float in [32.0, 108.0]:
			draw_circle(base + Vector2(x, -10), 12, UiKit.INK)
			draw_circle(base + Vector2(x, -10), 5, UiKit.MUTE)

	func _draw_blob(base: Vector2, s: float, c: Color, phase: float) -> void:
		var hop := absf(sin(_t * 2.4 + phase))
		var sq := 1.0 + (1.0 - hop) * 0.06
		var w := s * sq
		var h := s / sq
		var o := base + Vector2(-w * 0.5, -h - hop * 6.0)
		var pts := PackedVector2Array()
		for i in 25:
			var a := PI + i * PI / 24.0
			pts.append(o + Vector2(w * 0.5 + cos(a) * w * 0.45, h * 0.5 + sin(a) * h * 0.5))
		pts.append(o + Vector2(w * 0.96, h))
		pts.append(o + Vector2(w * 0.04, h))
		draw_colored_polygon(pts, c)
		pts.append(pts[0])
		draw_polyline(pts, UiKit.INK, 2.5, true)
		var blink := 0.15 if fmod(_t + phase, 3.6) < 0.12 else 1.0
		for ex: float in [0.38, 0.62]:
			draw_rect(Rect2(o + Vector2(w * ex - 2.5, h * 0.48 - 3.0 * blink), Vector2(5, 6.0 * blink)), UiKit.INK)
		draw_arc(o + Vector2(w * 0.5, h * 0.62), w * 0.08, 0.2, PI - 0.2, 10, UiKit.INK, 2.0, true)
